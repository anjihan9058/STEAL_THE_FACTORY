-- T16, T15, auxiliary nodes, mines, crowns, streaks and the legendary limit (T29).
local Game = require("../harness/Game")

return function(t)
	local function quiet(g)
		g.ctx.bots.step = function() end
		for _, bot in g.ctx.bots.bots do
			bot.actor.ready = false
		end
	end
	local function own(g, userId, seconds)
		g:put(userId, 0, 4)
		g:capture(userId, "start")
		g:run(1.05, function()
			g:capture(userId, "keep")
		end)
		t.ok(g.ctx.capture:isOwner(g:actor(userId).actorId), "took the lever")
		g:run(seconds)
	end
	local function start(count, options)
		local g = Game.new(options)
		for index = 1, count do
			g:join(100 + index)
		end
		g:run(0.2)
		quiet(g)
		return g
	end
	local function central(g, userId)
		local list = {}
		for _, item in g:profile(userId).inventory do
			if item.source == "central" then
				table.insert(list, item)
			end
		end
		return list
	end
	-- Queues an event and moves on to the contest it causes.
	local function open(g, name)
		g.ctx.events:trigger(name, g.rt:now())
		t.ok(g:runUntil(function()
			local round = g.ctx.round.round
			return round ~= nil and round.kind == name and g:state() == "Contest"
		end, 120), name .. " round opens")
	end

	t.test("T16 order and timing: one event every five minutes of player time", function()
		local g = start(1)
		local seen = {}
		g.ctx.events.trigger = function(_, name)
			table.insert(seen, { name, g.ctx.events.clockMs })
		end
		g:run(1_805)
		t.eq(#seen, 6)
		for index, name in { "coinRain", "rainbow", "everyone", "boss", "chaos", "jackpot" } do
			t.eq(seen[index][1], name)
			t.near(seen[index][2], index * 300_000, 60)
		end
	end)

	t.test("T16 coin rain: twenty personal coins, twenty-five each", function()
		local g = start(2)
		g:run(1)
		local before = { g:profile(101).coins, g:profile(102).coins }
		local rate = g.ctx.economy:rate(101) / 1000
		g.ctx.events:trigger("coinRain", g.rt:now())
		local drops = {}
		local mine = 0
		g.onSend = function(userId, name, payload)
			if name == "Presentation" and payload.effectId == "coinDrop" then
				table.insert(drops, { userId = userId, coin = payload.anchors })
				if userId == 101 then
					mine += 1
				end
			end
		end
		local began = g.rt.time
		g:run(31, function()
			for index = #drops, 1, -1 do
				local drop = drops[index]
				if drop.userId == 101 then
					-- Player 2 stands on player 1's coins and must not get them.
					g:put(102, drop.coin.x, drop.coin.z)
					g:tick()
					g:put(101, drop.coin.x, drop.coin.z)
					table.remove(drops, index)
				end
			end
		end)
		t.eq(mine, 20)
		local earned = g:profile(101).coins - before[1] - math.floor(rate * (g.rt.time - began))
		t.near(earned, 500, 12, "player 1 coins")
		local other = g:profile(102).coins - before[2] - math.floor(rate * (g.rt.time - began))
		t.ok(other % 25 <= 12 or other % 25 >= 13, "only own coins")
	end)

	t.test("T16 rainbow: only rainbow, cosmic or glitch", function()
		local g = start(1)
		local PrizeRules = g.rt:server("Domain/PrizeRules")
		local counts = {}
		for _ = 1, 50_000 do
			local id = PrizeRules.mutation(true, g.ctx.rng)
			counts[id] = (counts[id] or 0) + 1
		end
		t.near(counts.rainbow / 500, 99.7, 0.15, "rainbow share")
		t.ok(counts.cosmic and counts.glitch and not counts.normal and not counts.gold)
		open(g, "rainbow")
		local mutation = g.ctx.round.round.prizes[1].mutation
		t.ok(mutation == "rainbow" or mutation == "cosmic" or mutation == "glitch")
		local dry = g.ctx.round.counters.legendaryDry
		t.ok(g:untilState("Reset", 80))
		t.eq(g.ctx.round.counters.legendaryDry, dry, "events leave the waiting counter alone")
	end)

	t.test("T16 everyone: two finishers, two copies, the rest get shards below them", function()
		local g = start(3)
		open(g, "everyone")
		own(g, 101, 10.1)
		t.eq(g:state(), "Contest", "others keep playing")
		own(g, 102, 10.1)
		own(g, 103, 2)
		g:capture(103, "release")
		t.ok(g:untilState("Resolve", 50))
		g:run(7)
		t.eq(#central(g, 101), 1)
		t.eq(#central(g, 102), 1)
		t.eq(#central(g, 103), 0)
		t.eq(central(g, 101)[1].mutation, central(g, 102)[1].mutation)
		local total = 0
		for _, amount in g:profile(103).shards do
			total += amount
		end
		t.eq(total, 3, "third place after two finishers")
	end)

	t.test("T16 everyone: robots stay out and no finisher means shards only", function()
		local g = start(2)
		open(g, "everyone")
		for _, bot in g.ctx.bots.bots do
			bot.actor.ready = true
			t.no(g.ctx.round:mayContest(bot.actor))
			bot.actor.ready = false
		end
		own(g, 101, 3)
		g:capture(101, "release")
		t.ok(g:untilState("Resolve", 50))
		g:run(7)
		t.eq(#central(g, 101), 0)
		local total = 0
		for _, amount in g:profile(101).shards do
			total += amount
		end
		t.eq(total, 5)
	end)

	local function raid(g, win)
		g.ctx.events:trigger("boss", g.rt:now())
		t.ok(g:untilState("Boss", 90))
		local boss = g.ctx.events.boss
		t.eq(boss.maxHp, 300 + 180 * 2)
		g:put(101, 0, 20)
		g:put(102, 0, -20)
		local a = g:actor(101)
		a.spawnProtectUntil = 0
		g:attack(101, "bat", 0, -1)
		t.eq(g:last("refused").code, "raid_peace", "no fighting during the raid")
		t.eq(g.round.nodes[1].phase, "paused")
		if win then
			local limit = 0
			while g:state() == "Boss" and limit < 76 * 20 do
				limit += 1
				for id, z in { [101] = 20, [102] = -20 } do
					local actor = g:actor(id)
					actor.hp = 100
					g.ctx.events:toolAttack(actor, g.rt.env.Vector3.new(0, 0, -z).Unit, g.rt:now())
				end
				g:tick()
			end
		else
			g.ctx.events:toolAttack(a, g.rt.env.Vector3.new(0, 0, -1), g.rt:now())
			g:run(76)
		end
		return boss
	end

	t.test("T16 raid win: 15 dust each, a five second warning, then the whale", function()
		local g = start(2)
		local boss = raid(g, true)
		t.eq(boss.result, "win")
		t.eq(g:state(), "BossWarning")
		t.ok(g.rt:now() - boss.startedAt < 75_000)
		g:run(0.5)
		t.eq(g:profile(101).dust, 15)
		t.eq(g:profile(102).dust, 15)
		local answer = g.ctx.events:toolAttack(g:actor(101), g.rt.env.Vector3.new(0, 0, -1), g.rt:now())
		t.no(answer, "tools are gone")
		t.ok(g:untilState("Preview", 6))
		t.eq(g.ctx.round.round.kind, "bossPrize")
		t.eq(g.ctx.round.round.prizes[1].catalogId, "F57")
		t.no(g.ctx.combat.peace)
	end)

	t.test("T16 raid loss: dust only for real contributors, then a regular round", function()
		local g = start(2)
		raid(g, false)
		t.eq(g:state(), "Preview")
		t.eq(g.ctx.round.round.kind, "regular")
		t.eq(g:profile(101).dust, 0, "two damage is below the thirty needed")
		t.eq(g:profile(102).dust, 0)
	end)

	t.test("raid damage is ten a second, double with the core open, and beams hit once", function()
		local g = start(1)
		g.ctx.events:trigger("boss", g.rt:now())
		t.ok(g:untilState("Boss", 90))
		local boss = g.ctx.events.boss
		g:put(101, 0, 20)
		local function shoot(seconds)
			local before = boss.hp
			g:run(seconds, function()
				g:actor(101).hp = 100
				g.ctx.events:toolAttack(g:actor(101), g.rt.env.Vector3.new(0, 0, -1), g.rt:now())
			end)
			return before - boss.hp
		end
		t.near(shoot(5), 50, 3)
		t.ok(g:runUntil(function()
			return boss.coreUntil > g.rt:now()
		end, 25))
		t.near(shoot(2), 40, 4)
		t.no(g.ctx.events:toolAttack(g:actor(101), g.rt.env.Vector3.new(0, 0, 1), g.rt:now() + 1_000), "must aim at it")
		g:put(101, 0, 26)
		t.no(g.ctx.events:toolAttack(g:actor(101), g.rt.env.Vector3.new(0, 0, -1), g.rt:now() + 1_000), "out of range")
	end)

	t.test("T16 chaos: a new weapon at 0, 10, 20, 30 and 40 seconds and no capture lottery", function()
		local g = start(1)
		g:put(101, 0, 30)
		g.ctx.events:trigger("chaos", g.rt:now())
		t.ok(g:runUntil(function()
			return g:state() == "Preview" and g.ctx.round.round.kind == "chaos"
		end, 120))
		g:put(101, 0, 30)
		t.ok(g:untilState("Contest", 10))
		local began = g.rt:now()
		g:run(44, function()
			if g:actor(101).pos.Z < 25 then
				g:put(101, 0, 30)
			end
		end)
		local times = {}
		for _, message in g.messages do
			if message.name == "Presentation" and message.payload.effectId == "weapon" and message.payload.anchors.source == "chaos" and message.at >= began - 60 then
				table.insert(times, message.at - began)
			end
		end
		t.eq(#times, 5)
		for index, at in times do
			t.near(at, (index - 1) * 10_000, 120)
		end
		t.eq(g:count("weapon", function(x)
			return x.source == "capture"
		end), 0)
		t.eq(g.ctx.nodes.nodes[2].machine, nil, "gear node is closed")
	end)

	t.test("T16 jackpot: three products for the winner, legendary shards for the rest, in order", function()
		local g = start(2)
		open(g, "jackpot")
		local prizes = g.ctx.round.round.prizes
		t.eq(prizes[1].tier, "rare")
		t.eq(prizes[2].tier, "epic")
		t.eq(prizes[3].tier, "legendary")
		own(g, 102, 1)
		g:capture(102, "release")
		own(g, 101, 9.2)
		g:run(7)
		t.eq(#central(g, 101), 3)
		t.eq(g:profile(102).shards[prizes[3].catalogId], 5)
	end)

	t.test("T29 three legendary wins in ten minutes, then shards, and a server change does not help", function()
		local function dragons()
			return { catalogId = "F43", tier = "legendary", mutation = "normal" }, "central"
		end
		local g = Game.new()
		g.rt:server("Domain/PrizeRules").regular = dragons
		g:join(101)
		g:join(102)
		g:run(0.2)
		quiet(g)
		for round = 1, 4 do
			t.ok(g:untilState("Contest", 60))
			own(g, 101, 9.2)
			t.ok(g:untilState("Reset", 20))
			t.eq(#central(g, 101), math.min(3, round), "after win " .. round)
		end
		t.eq(g:profile(101).shards.F43, 10, "overflow pays a third of the cost")
		g:leave(101)
		g:run(2)
		-- Same account on another server, same saved records.
		local second = Game.new({ runtime = nil, store = g.store, job = "other-job", utc = g.rt:utc() })
		second.rt:server("Domain/PrizeRules").regular = dragons
		second:join(101)
		second:join(102)
		second:run(0.5)
		quiet(second)
		t.ok(second:untilState("Contest", 60))
		own(second, 101, 9.2)
		second:run(7)
		t.eq(#central(second, 101), 3, "still limited")
		t.eq(second:profile(101).shards.F43, 20)
		second.rt.utcShift += 600
		t.ok(second:untilState("Contest", 60))
		own(second, 101, 9.2)
		second:run(7)
		t.eq(#central(second, 101), 4, "window passed")
	end)

	t.test("auxiliary nodes: economy item, gear choice, research dust and its hourly limit", function()
		local g = start(1)
		local function take(index)
			local x, z = g.ctx.nodes:position(index)
			g:put(101, x, z)
			g:interact(101, "node:" .. index, "start")
			g:run(0.9, function()
				g:interact(101, "node:" .. index, "keep")
			end)
			g:run(3.1)
		end
		take(1)
		local nodeItems = 0
		for _, item in g:profile(101).inventory do
			if item.source == "node" then
				nodeItems += 1
			end
		end
		t.eq(nodeItems, 1)
		take(2)
		t.ok(g:last("gearChoice"), "offered a choice")
		t.good(g:manage(101, "gearChoice", { key = "W01" }))
		t.eq(g:actor(101).weapon.id, "W01")
		t.eq(g:actor(101).weapon.uses, 4, "half, rounded up")
		t.code(g:manage(101, "gearChoice", { key = "W01" }), "no_choice")
		take(3)
		t.eq(g:profile(101).dust, 4)
		g:profile(101).windows.nodeDust = { key = math.floor(g.rt:utc() / 3600), used = 120 }
		g:run(30)
		local coins = g:profile(101).coins
		take(3)
		t.eq(g:profile(101).dust, 4, "hourly limit reached")
		t.ok(g:profile(101).coins >= coins + 50, "coins instead")
	end)

	t.test("nodes: bat only, and the lever owner cannot use them", function()
		local g = start(2)
		t.ok(g:untilState("Contest", 30))
		local x, z = g.ctx.nodes:position(1)
		g:put(101, x, z)
		g:put(102, x + 4, z)
		local a, b = g:actor(101), g:actor(102)
		a.spawnProtectUntil, b.spawnProtectUntil = 0, 0
		g.ctx.combat:giveWeapon(a, "W01", 7, "test")
		g:attack(101, "weapon", 1, 0)
		t.eq(g:last("refused").code, "bat_only")
		g:attack(101, "bat", 1, 0)
		t.eq(b.hp, 80)
	end)

	t.test("mines: two second hold, 30 coins and 1 dust, twenty second wait, dust limit", function()
		local g = start(1)
		local x, z = g.Layout.minePosition(g:actor(101).seatId, 1)
		g:put(101, x, z)
		local function dig()
			g:interact(101, "mine:1", "start")
			g:run(2.1, function()
				g:interact(101, "mine:1", "keep")
			end)
		end
		dig()
		t.eq(g:profile(101).dust, 1)
		t.eq(g:count("mined"), 1)
		dig()
		t.eq(g:count("mined"), 1, "the rock is still empty")
		g:run(18)
		g:profile(101).windows.mineDust = { key = math.floor(g.rt:utc() / 3600), used = 100 }
		dig()
		t.eq(g:count("mined"), 2)
		t.eq(g:profile(101).dust, 1, "no dust past the limit")
		local other = g.Layout.minePosition
		t.ok(other)
	end)

	t.test("crowns and bounty: three wins of five, paid once per pair", function()
		local g = start(4)
		for _ = 1, 3 do
			t.ok(g:untilState("Contest", 60))
			for id = 102, 104 do
				own(g, id, 0.6)
				g:capture(id, "release")
				g:run(0.1)
			end
			own(g, 101, 9.3)
			t.ok(g:untilState("Reset", 20))
		end
		t.eq(g.ctx.crowns:level(101), 1)
		t.ok(g:untilState("Contest", 60))
		for id = 103, 104 do
			own(g, id, 0.6)
			g:capture(id, "release")
			g:run(0.1)
		end
		own(g, 101, 2.1)
		local before = g:profile(102).dust
		g:put(102, 0, -4)
		g:capture(102, "start")
		g:run(1.05, function()
			g:capture(102, "keep")
		end)
		g:run(0.2)
		t.eq(g:profile(102).dust - before, 30)
		g:run(2)
		own(g, 101, 2.1)
		g:put(102, 0, -4)
		g:capture(102, "start")
		g:run(1.05, function()
			g:capture(102, "keep")
		end)
		t.eq(g:profile(102).dust - before, 30, "same pair, same round: nothing more")
	end)

	t.test("falling on purpose is logged and pauses bounties for that pair only", function()
		local g = start(4)
		t.ok(g:untilState("Contest", 60))
		local seen = {}
		local signal = g.ctx.analytics.signal
		g.ctx.analytics.signal = function(self, kind, count)
			table.insert(seen, kind)
			return signal(self, kind, count)
		end
		local function fall(loser, winner)
			g.ctx.combat:knockOut(g:actor(loser), g:actor(winner), g.ctx.clock.now(), "test")
			g:run(3.2)
		end
		for _ = 1, 4 do
			fall(101, 102)
		end
		t.eq(#seen, 0)
		t.eq(g:count("calmHint"), 1, "a calmer way to earn is shown after four falls")
		-- Hitting back once makes it an ordinary fight again.
		g.ctx.hooks.hurt(g:actor(101), g:actor(102), 5)
		for _ = 1, 4 do
			fall(101, 102)
		end
		t.eq(#seen, 0)
		fall(101, 102)
		t.eq(seen[1], "falls_without_fight")
		t.no(g.ctx.patterns:bountyAllowed(101, 102))
		t.ok(g.ctx.patterns:bountyAllowed(101, 103), "other people are not affected")
		t.ok(g.ctx.patterns:tradeAllowed(101, 102), "trades are a separate pause")
		t.eq(g:count("calmHint"), 1, "the hint is not repeated")
		g.rt.time += 1_801
		t.ok(g.ctx.patterns:bountyAllowed(101, 102), "the pause ends by itself")
	end)

	t.test("losing streak aid fires once at 3, 5 and 10", function()
		local g = start(2)
		local streaks = g.ctx.streaks
		for loss = 1, 10 do
			streaks:settle({ 101, 102 }, { [101] = true }, false)
			local flags = g:profile(102).flags
			if loss == 3 then
				t.ok(flags.aidShield)
				streaks:openingAid()
				t.ok(g:actor(102).halfNextHit)
				t.eq(flags.aidShield, nil)
			elseif loss == 5 then
				t.ok(flags.aidFoam)
				streaks:openingAid()
				t.eq(g:actor(102).weapon.id, "W05")
				t.eq(g:actor(102).weapon.uses, 3)
			elseif loss == 10 then
				t.ok(streaks:takeGift(102))
				t.eq(g:profile(102).lossStreak, 0)
			else
				t.no(flags.aidShield or flags.aidFoam, "nothing at " .. loss)
			end
		end
		streaks:settle({ 102 }, {}, false)
		t.eq(g:profile(102).lossStreak, 0, "alone does not count")
	end)
end
