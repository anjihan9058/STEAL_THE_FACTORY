-- The full statistics run from the design document: two seeds, 1/2/4/8 people, 10,000 rounds each.
--   lune run tests/simulations/run [roundsPerCase] [workers]
-- Finished chunks stay in build/simulation, so an interrupted run continues where it stopped.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")

local TOTAL = tonumber(process.args[1]) or 10_000
local WORKERS = tonumber(process.args[2]) or 4
local CHUNK = 480
local SEEDS = { 5108, 90210 }
local PEOPLE = { 1, 2, 4, 8 }
local ROOT = "build/simulation"
if not fs.isDir("build") then
	fs.writeDir("build")
end
if not fs.isDir(ROOT) then
	fs.writeDir(ROOT)
end

local jobs = {}
for _, seed in SEEDS do
	for _, people in PEOPLE do
		local left, part = TOTAL, 0
		while left > 0 do
			part += 1
			local count = math.min(CHUNK, left)
			left -= count
			table.insert(jobs, {
				seed = seed,
				people = people,
				count = count,
				from = seed * 1_000 + part,
				path = `{ROOT}/s{seed}-p{people}-{part}-{count}.json`,
				mix = "mix",
				visit = "48",
			})
		end
	end
	-- First visits only: three rounds on a fresh server, one person, each skill on its own.
	for _, skill in { "novice", "average", "expert" } do
		table.insert(jobs, {
			seed = seed,
			people = 1,
			count = 600,
			from = seed * 1_000 + 7,
			path = `{ROOT}/first-{seed}-{skill}.json`,
			mix = skill,
			visit = "3",
			first = skill,
		})
	end
end

local nextJob, running, failed = 1, 0, 0
local began = os.clock()
for _ = 1, WORKERS do
	running += 1
	task.spawn(function()
		while nextJob <= #jobs do
			local job = jobs[nextJob]
			nextJob += 1
			if not fs.isFile(job.path) then
				local result = process.exec("lune", {
					"run",
					"tests/simulations/rounds",
					tostring(job.from),
					tostring(job.people),
					tostring(job.count),
					job.path,
					job.mix,
					job.visit,
				})
				if not result.ok then
					failed += 1
					print("FAILED", job.path, string.sub(result.stderr, 1, 600))
				end
			end
		end
		running -= 1
	end)
end
while running > 0 do
	task.wait(0.5)
end

local function merge(into, from)
	for key, value in from do
		if key ~= "seed" and key ~= "people" then
			if type(value) == "number" then
				into[key] = (into[key] or 0) + value
			elseif type(value) == "table" then
				into[key] = into[key] or {}
				if #value > 0 then
					table.move(value, 1, #value, #into[key] + 1, into[key])
				else
					merge(into[key], value)
				end
			end
		end
	end
end

local function percent(a, b)
	return if b and b > 0 then string.format("%.2f", (a or 0) / b * 100) else ""
end
local function median(list)
	if not list or #list == 0 then
		return ""
	end
	table.sort(list)
	return tostring(list[math.ceil(#list / 2)])
end
local function csv(path, header, rows)
	local lines = { table.concat(header, ",") }
	for _, row in rows do
		local cells = {}
		for index = 1, #header do
			cells[index] = tostring(row[index] or "")
		end
		table.insert(lines, table.concat(cells, ","))
	end
	fs.writeFile(path, table.concat(lines, "\n") .. "\n")
end

local summary, tiers, sinks, streaks, spread, first = {}, {}, {}, {}, {}, {}
local function read(job)
	return serde.decode("json", fs.readFile(job.path))
end
for _, seed in SEEDS do
	for _, people in PEOPLE do
		local total = {}
		for _, job in jobs do
			if job.seed == seed and job.people == people and not job.first and fs.isFile(job.path) then
				merge(total, read(job))
			end
		end
		if total.rounds then
			local key = { seed, people }
			table.insert(summary, {
				seed,
				people,
				total.rounds,
				total.regular,
				percent(total.directHumanWins, total.regular),
				percent(total.recoveries, total.regular),
				percent(total.recovered, total.recoveries),
				percent(total.noScore, total.regular),
				percent(total.noScoreActive, total.regular),
				percent(total.timeouts, total.regular),
				percent(total.validPeople, total.rounds * people),
				percent(total.bySkill.novice.wins, total.bySkill.novice.played),
				percent(total.bySkill.average.wins, total.bySkill.average.played),
				percent(total.bySkill.expert.wins, total.bySkill.expert.played),
				string.format("%.2f", total.knockouts / total.rounds),
				median(total.hourRate),
				median(total.hourCoins),
				median(total.slotAt),
				string.format("%.1f", total.hours),
			})
			local slots = 0
			for _, count in total.hourTiers do
				slots += count
			end
			local Order = { "common", "uncommon", "rare", "epic", "legendary", "mythic", "secret", "special" }
			for _, tier in Order do
				table.insert(tiers, { key[1], key[2], tier, total.products[tier] or 0, total.hourTiers[tier] or 0, percent(total.hourTiers[tier], slots) })
			end
			for _, name in { "slot", "direct", "efficiency", "rebirth" } do
				table.insert(sinks, { key[1], key[2], name, total.sinks[name] or 0, string.format("%.0f", (total.sinks[name] or 0) / (total.hours * people)) })
			end
			for length = 1, 10 do
				table.insert(streaks, { key[1], key[2], length, total.streaks[tostring(length)] or 0 })
			end
			for count = 0, 20 do
				table.insert(spread, { key[1], key[2], count, total.uniqueWinnersPer20[tostring(count)] or 0, total.topWinnerPer20[tostring(count)] or 0 })
			end
		end
	end
	for _, job in jobs do
		if job.seed == seed and job.first and fs.isFile(job.path) then
			local row = read(job).firstThree
			table.insert(first, { seed, job.first, row.rounds, row.wins, row.recoveries, percent(row.wins, row.rounds) })
		end
	end
end
if not fs.isDir("docs/simulation") then
	fs.writeDir("docs/simulation")
end
csv("docs/simulation/summary.csv", {
	"seed", "people", "rounds", "regular_rounds", "direct_human_win_pct", "robot_win_to_recovery_pct", "recovery_success_pct", "no_score_pct",
	"no_score_with_activity_pct", "time_limit_win_pct", "valid_participation_pct", "novice_win_pct", "average_win_pct", "expert_win_pct",
	"knockouts_per_round", "median_coins_per_second_after_48_rounds", "median_coins_after_48_rounds", "median_first_slot_seconds", "simulated_hours",
}, summary)
csv("docs/simulation/tiers.csv", { "seed", "people", "tier", "whole_producers_won", "working_after_48_rounds", "working_share_pct" }, tiers)
csv("docs/simulation/sinks.csv", { "seed", "people", "sink", "coins_spent", "coins_per_person_hour" }, sinks)
csv("docs/simulation/streaks.csv", { "seed", "people", "streak_length_10_is_10_or_more", "count" }, streaks)
csv("docs/simulation/winners_per_20_rounds.csv", { "seed", "people", "count", "windows_with_this_many_winners", "windows_where_top_person_won_this_many" }, spread)
csv("docs/simulation/first_three_rounds.csv", { "seed", "skill", "rounds", "direct_wins", "recoveries", "direct_win_pct" }, first)
print(`{#jobs} parts, {failed} failed, {math.floor(os.clock() - began)} s`)
if failed > 0 then
	process.exit(1)
end
