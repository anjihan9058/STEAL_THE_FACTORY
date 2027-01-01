-- T17: deterministic automatic battles that never touch real characters.
local Runtime = require("../harness/Runtime")
local Game = require("../harness/Game")

return function(t)
	local rt = Runtime.new()
	local ArenaSim = rt:shared("ArenaSim")
	local Config = rt:shared("Config")

	local function text(battle)
		local parts = { battle.winner, battle.ticks, battle.reason }
		for _, event in battle.events do
			table.insert(parts, event.t .. event.kind .. event.from .. ">" .. event.to .. ":" .. event.amount)
		end
		for _, frame in battle.frames do
			table.insert(parts, buffer.tostring(frame))
		end
		return table.concat(parts, "|")
	end

	t.test("T17 the same loadouts and seed give the same log", function()
		local left, right = { "A", "A", "M", "R", "F43" }, { "F57", "F58", "R" }
		local first = ArenaSim.fight(left, right, 5108)
		for _ = 1, 5 do
			t.eq(text(ArenaSim.fight(left, right, 5108)), text(first))
		end
	end)

	t.test("loadout rules: five cards, 100 cost, two copies, owned only", function()
		t.ok((ArenaSim.validate(Config.Arena.Training, {})))
		t.eq(ArenaSim.cost(Config.Arena.Training), 90)
		local _, reason = ArenaSim.validate({ "A", "A", "A" }, {})
		t.eq(reason, "arena_copies")
		_, reason = ArenaSim.validate({ "F57" }, {})
		t.eq(reason, "arena_not_owned")
		_, reason = ArenaSim.validate({ "F57", "F57", "F60" }, { F57 = 2, F60 = 1 })
		t.eq(reason, "arena_cost")
		_, reason = ArenaSim.validate({ "D" }, {})
		t.eq(reason, "arena_unknown")
		_, reason = ArenaSim.validate({}, {})
		t.eq(reason, "arena_size")
		local families = {}
		for index = 1, 7 do
			families[index] = ArenaSim.familyOf("X0" .. index)
		end
		t.eq(table.concat(families), "DROMROW")
	end)

	t.test("family bonuses: animals beat orbs, orbs beat robots, robots beat machines", function()
		local function share(left, right)
			local wins = 0
			for seed = 1, 20 do
				if ArenaSim.fight(left, right, seed).winner == 1 then
					wins += 1
				end
			end
			return wins
		end
		t.ok(share({ "A", "A" }, { "F20" }) == 20)
		local battle = ArenaSim.fight({ "A" }, { "F20" }, 1)
		for _, event in battle.events do
			if event.kind == "hit" and event.from <= 5 then
				t.eq(event.amount, 7)
			end
		end
	end)

	t.test("battles end within 45 seconds and both damage and ratio are consistent", function()
		local rng = rt:shared("Rng").new(3)
		local cards = { "A", "M", "R" }
		for _ = 1, 200 do
			local function pick()
				local list = {}
				for index = 1, rng:int(1, 5) do
					list[index] = cards[rng:int(1, 3)]
				end
				return list
			end
			local battle = ArenaSim.fight(pick(), pick(), rng:int(1, 1e6))
			t.ok(battle.ticks <= 450)
			t.ok(battle.winner == 1 or battle.winner == 2)
			if battle.reason == "wipe" then
				t.eq(battle.hpRatio[3 - battle.winner], 0)
			end
		end
	end)

	t.test("T17 tournaments run only when somebody joins, pay once and hurt nobody", function()
		local g = Game.new()
		for id = 101, 103 do
			g:join(id)
		end
		g:run(1)
		g.ctx.arena:run()
		t.eq(g.ctx.arena.last, nil, "nobody joined")
		t.good(g:manage(101, "arenaJoin"))
		t.good(g:manage(102, "arenaJoin"))
		local health = {}
		for id, actor in g.ctx.actors do
			health[id] = actor.hp
		end
		g.ctx.arena:run()
		for id, actor in g.ctx.actors do
			t.eq(actor.hp, health[id])
		end
		local summary = g.ctx.arena:summary()
		t.eq(#summary.matches, 7, "eight seat single elimination")
		t.ok(g:profile(101).dust >= 4)
		t.ok(g:profile(102).dust >= 4)
		t.eq(g:profile(103).dust, 0)
		t.good(g:manage(103, "arenaWatch", { amount = 1 }))
		local log = g:last("arenaLog")
		t.ok(#log.frames > 1 and #log.units > 0)
		for _ = 1, 7 do
			g:manage(101, "arenaJoin")
			g.ctx.arena:run()
		end
		t.eq(g:profile(101).windows.arenaRewards.used, 6, "six paid runs a day")
	end)

	t.test("the arena starts 150 seconds away from central events", function()
		local g = Game.new()
		g:join(101)
		local runs = {}
		g.ctx.arena.run = function()
			table.insert(runs, g.ctx.events.clockMs)
		end
		g:run(760)
		t.eq(#runs, 3)
		for index, at in runs do
			t.near(at, 150_000 + (index - 1) * 300_000, 60)
		end
	end)
end
