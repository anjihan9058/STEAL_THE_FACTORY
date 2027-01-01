-- Statistical play simulation: lune run tests/simulations/rounds <seed> <people> <rounds> <output.json>
-- Real server kernel, virtual clock, virtual people. This is not a measurement of a live Roblox server.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Game = require("../harness/Game")
local Runtime = require("../harness/Runtime")
local People = require("./people")

local seed = tonumber(process.args[1]) or 5108
local people = tonumber(process.args[2]) or 1
local rounds = tonumber(process.args[3]) or 200
local output = if process.args[4] and process.args[4] ~= "-" then process.args[4] else nil
local forced = if process.args[5] and process.args[5] ~= "mix" then process.args[5] else nil
-- 48 rounds are about one hour of play before new accounts replace the old ones; 3 studies first visits only.
local SESSION_ROUNDS = tonumber(process.args[6]) or 48

local MIX = { "average", "novice", "expert", "average", "novice", "average", "expert", "average" }
local rt = Runtime.new()
local rng = rt:shared("Rng").new(seed)
local stats = {
	seed = seed,
	people = people,
	rounds = 0,
	regular = 0,
	humanWins = 0,
	directHumanWins = 0,
	botWins = 0,
	recoveries = 0,
	recovered = 0,
	noScore = 0,
	noScoreActive = 0,
	timeouts = 0,
	completes = 0,
	validPeople = 0,
	uniqueWinnersPer20 = {},
	topWinnerPer20 = {},
	streaks = {},
	products = {},
	shardsPaid = 0,
	bySkill = {},
	firstThree = { rounds = 0, wins = 0, recoveries = 0 },
	hours = 0,
	hourTiers = {},
	hourRate = {},
	hourCoins = {},
	sinks = {},
	slotAt = {},
	captures = 0,
	knockouts = 0,
}
for _, name in { "novice", "average", "expert" } do
	stats.bySkill[name] = { played = 0, wins = 0 }
end

local nextUser = 10_000
local began = os.clock()
while stats.rounds < rounds do
	local g = Game.new({ runtime = Runtime.new(), seed = rng:int(1, 2 ^ 30), keepMessages = false })
	-- Nothing reads these in a statistics run.
	g.ctx.broadcast.step = function() end
	g.ctx.inventory.flush = function() end
	g.ctx.inventory.push = function() end
	g.ctx.analytics.log = function() end
	local list = {}
	for index = 1, people do
		nextUser += 1
		table.insert(list, { userId = nextUser, skill = forced or MIX[index] })
		g:join(nextUser)
	end
	People.attach(g, list, rng)
	g:run(0.2)
	local skillOf = {}
	for _, row in list do
		skillOf[row.userId] = row.skill
	end
	local winners = {}
	local streakUser, streak = nil, 0
	local recovered = false
	local finished = {}
	g.ctx.hooks.roundEnded = function(round, won, ranking, outcome)
		stats.rounds += 1
		finished.done = true
		finished.count = (finished.count or 0) + 1
		stats.validPeople += #ranking
		local winner = won[1]
		if round.kind == "regular" then
			stats.regular += 1
			if round.recovery then
				stats.recoveries += 1
				stats.botWins += 1
				if winner then
					stats.recovered += 1
				end
			elseif winner then
				stats.directHumanWins += 1
			elseif outcome == "botOnly" then
				stats.botWins += 1
			end
			if outcome == "none" then
				stats.noScore += 1
				if #ranking > 0 then
					stats.noScoreActive += 1
				end
			elseif outcome == "timeout" then
				stats.timeouts += 1
			elseif outcome == "complete" then
				stats.completes += 1
			end
			if finished.count <= 3 then
				stats.firstThree.rounds += 1
				if round.recovery then
					stats.firstThree.recoveries += 1
				elseif winner then
					stats.firstThree.wins += 1
				end
			end
			for _, userId in ranking do
				stats.bySkill[skillOf[userId]].played += 1
			end
			if winner then
				stats.humanWins += 1
				stats.bySkill[skillOf[winner]].wins += 1
			end
			table.insert(winners, winner or 0)
			if winner and winner == streakUser then
				streak += 1
			else
				if streak > 0 then
					local key = tostring(math.min(streak, 10))
					stats.streaks[key] = (stats.streaks[key] or 0) + 1
				end
				streakUser, streak = winner, if winner then 1 else 0
			end
		end
		for _, prize in round.prizes do
			for _ in won do
				stats.products[prize.tier] = (stats.products[prize.tier] or 0) + 1
			end
		end
		if winner then
			stats.shardsPaid += math.max(0, #ranking - 1)
		end
		recovered = round.recovery
	end
	local knock = g.ctx.combat.knockOut
	g.ctx.combat.knockOut = function(...)
		stats.knockouts += 1
		return knock(...)
	end
	local startUtc = g.rt:now()
	local slotBought = {}
	for _ = 1, math.min(SESSION_ROUNDS, rounds - stats.rounds) do
		finished.done = false
		local ok = g:runUntil(function()
			return finished.done
		end, 400)
		assert(ok, "a round never finished")
		g:run(6)
		for _, row in list do
			local spent = People.manageFactory(g, row.userId, rng) or {}
			for name, amount in spent do
				stats.sinks[name] = (stats.sinks[name] or 0) + amount
			end
			if spent.slot and not slotBought[row.userId] then
				slotBought[row.userId] = true
				table.insert(stats.slotAt, math.floor((g.rt:now() - startUtc) / 1000))
			end
		end
	end
	assert(#g.rt.errors == 0, g.rt.errors[1])
	for index = 1, #winners - 19, 20 do
		local wins, unique, top = {}, 0, 0
		for offset = 0, 19 do
			local id = winners[index + offset]
			if id ~= 0 then
				if not wins[id] then
					unique += 1
				end
				wins[id] = (wins[id] or 0) + 1
				top = math.max(top, wins[id])
			end
		end
		stats.uniqueWinnersPer20[tostring(unique)] = (stats.uniqueWinnersPer20[tostring(unique)] or 0) + 1
		stats.topWinnerPer20[tostring(top)] = (stats.topWinnerPer20[tostring(top)] or 0) + 1
	end
	local hours = (g.rt:now() - startUtc) / 3_600_000
	stats.hours += hours
	local Catalogs = g.rt:shared("Catalogs")
	for _, row in list do
		local profile = g:profile(row.userId)
		for _, uid in profile.slots do
			local tier = Catalogs.producer(profile.inventory[uid].catalogId).tier
			stats.hourTiers[tier] = (stats.hourTiers[tier] or 0) + 1
		end
		table.insert(stats.hourRate, math.floor(g.ctx.economy:rate(row.userId) / 1000))
		table.insert(stats.hourCoins, profile.coins)
	end
	local _ = recovered
end
stats.cpuSeconds = os.clock() - began
if output then
	fs.writeFile(output, serde.encode("json", stats))
else
	local function pct(a, b)
		return string.format("%.1f%%", if b > 0 then a / b * 100 else 0)
	end
	print("rounds", stats.rounds, "regular", stats.regular, "cpu", stats.cpuSeconds, "hours", stats.hours)
	print("direct human win", pct(stats.directHumanWins, stats.regular), "bot took it", pct(stats.botWins, stats.regular), "recovered", pct(stats.recovered, stats.recoveries))
	print("first three, recovery excluded", pct(stats.firstThree.wins, stats.firstThree.rounds - stats.firstThree.recoveries), "share of all", pct(stats.firstThree.wins, stats.firstThree.rounds))
	print("no score", pct(stats.noScore, stats.regular), "timeouts", pct(stats.timeouts, stats.regular), "complete", pct(stats.completes, stats.regular))
	print("valid people per round", stats.validPeople / stats.rounds)
	for name, row in stats.bySkill do
		print(name, pct(row.wins, row.played))
	end
	print("top20", serde.encode("json", stats.topWinnerPer20), "unique", serde.encode("json", stats.uniqueWinnersPer20))
	print("knockouts per round", stats.knockouts / stats.rounds)
end
