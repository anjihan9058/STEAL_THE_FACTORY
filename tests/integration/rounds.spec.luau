-- T02, T03, T05, T06, T07: seats, robots, full rounds and recovery on the running server.
local Game = require("../harness/Game")

return function(t)
	local function bots(g)
		return g.ctx.bots:count()
	end
	-- Parks every robot so a test controls the centre alone.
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
	local function rewards(g, userId)
		local list = {}
		for _, message in g.messages do
			if message.userId == userId and message.name == "Presentation" and message.payload.effectId == "rewarded" then
				for _, row in message.payload.anchors.rewards do
					table.insert(list, row)
				end
			end
		end
		return list
	end

	t.test("T02 one person, eight, two, then nobody: 7, 0, 6, 0 robots", function()
		local g = Game.new()
		g:join(101)
		g:run(1)
		t.eq(bots(g), 7)
		for id = 102, 108 do
			g:join(id)
		end
		g:run(1)
		t.eq(bots(g), 0)
		t.eq(g.round.humans, 8)
		t.eq(g.round.bots, 0)
		g:join(109)
		t.eq(g.disconnected[109], "Load.Full", "ninth person is turned away")
		for id = 103, 108 do
			g:leave(id)
		end
		g:run(4.5)
		t.eq(bots(g), 0, "robots wait five seconds")
		g:run(1)
		t.eq(bots(g), 6)
		t.eq(g.round.humans, 2)
		for id = 101, 102 do
			g:leave(id)
		end
		g:run(1)
		t.eq(bots(g), 0)
		t.eq(g:state(), "Sleep")
		for name in g.boards.data do
			for userId in g.boards.data[name] do
				t.ok(userId >= 101, "only people in rankings")
			end
		end
	end)

	t.test("sleep: nothing advances while nobody is here", function()
		local g = Game.new()
		g:join(101)
		g:run(20)
		g:leave(101)
		g:run(1)
		local clock, rounds = g.ctx.events.clockMs, g.ctx.round.roundNo
		local state = { g.ctx.prizeRng.a, g.ctx.prizeRng.b }
		g:run(120)
		t.eq(g.ctx.events.clockMs, clock)
		t.eq(g.ctx.round.roundNo, rounds)
		t.eq(g.ctx.prizeRng.a, state[1])
		t.eq(g.ctx.prizeRng.b, state[2])
	end)

	t.test("T03 replacing a robot that owns the lever frees it and keeps everyone else's cells", function()
		local g = Game.new()
		g:join(101)
		t.ok(g:untilState("Contest", 30))
		quiet(g)
		own(g, 101, 3)
		g:capture(101, "release")
		g:run(0.1)
		local charge = g.ctx.capture.machine.entries["p:101"].charge
		t.ok(charge > 2_900)
		local victim
		for _, bot in g.ctx.bots.bots do
			bot.role = if victim == nil then "central" else "factory"
			victim = victim or bot
		end
		-- Only the central robot is left to replace.
		for index = 2, 8 do
			local seat = g.ctx.plots.seats[index]
			if seat.actorId and seat.actorId ~= victim.actor.actorId and seat.kind == "bot" then
				g.ctx.bots:retire(seat, "test")
				seat.kind = "human"
			end
		end
		victim.actor.ready = true
		victim.actor.alive = true
		g.ctx.round.round.humansEntered = true
		local V = g.rt.env.Vector3
		victim.actor.pos = V.new(0, 0, -4)
		g.ctx.capture:request(victim.actor, "start", 1, g.rt:now())
		g:run(1.05, function()
			g.ctx.capture:request(victim.actor, "keep", 1, g.rt:now())
		end)
		t.ok(g.ctx.capture:isOwner(victim.actor.actorId), "robot owns the lever")
		g.ctx.combat:giveWeapon(victim.actor, "W09", 3, "test")
		victim.actor.spawnProtectUntil = 0
		g.ctx.combat:attack(victim.actor, "weapon", V.new(0, -0.3, -1).Unit, g.rt:now())
		t.ok(next(g.ctx.combat.projectiles), "robot trap is live")
		local generation = victim.actor.generation
		g:join(102)
		g:run(0.1)
		t.eq(g.ctx.capture.machine.owner, nil, "lever is neutral")
		t.eq(next(g.ctx.combat.projectiles), nil, "its trap is gone")
		t.eq(g.ctx.capture.machine.entries[victim.actor.actorId], nil, "its score is gone")
		t.eq(g.ctx.capture.machine.entries["p:101"].charge, charge, "human cells stay")
		t.ok(g:actor(102).generation > generation, "generation moved on")
		t.eq(g.ctx.capture.machine.entries["p:102"], nil, "nothing is inherited")
	end)

	t.test("T05 a full human win pays one product exactly once", function()
		local g = Game.new()
		g:join(101)
		g:join(102)
		t.ok(g:untilState("Contest", 30))
		quiet(g)
		own(g, 101, 8.6)
		-- A rival hits at the last moment.
		g:put(102, 0, 8)
		g:actor(102).spawnProtectUntil = 0
		g:attack(102, "bat", 0, -1)
		g:run(2)
		t.eq(g:state(), "Resolve", "ten seconds end the round")
		local prize = g.ctx.round.round.prizes[1]
		g:run(6)
		local list = rewards(g, 101)
		t.eq(#list, 1)
		t.eq(list[1].kind, "product")
		t.eq(list[1].catalogId, prize.catalogId)
		local owned = 0
		for _, item in g:profile(101).inventory do
			if item.source == "central" then
				owned += 1
				t.eq(item.mutation, prize.mutation)
			end
		end
		t.eq(owned, 1)
		t.eq(next(g:profile(101).roundRefs), nil, "reference cleared")
		t.eq(g.store.data["round:" .. "test-job:1"], nil, "journal closed")
	end)

	t.test("shards: second place five, and an idle visitor gets nothing", function()
		local g = Game.new()
		for id = 101, 103 do
			g:join(id)
		end
		t.ok(g:untilState("Contest", 30))
		quiet(g)
		g:put(103, 0, 30)
		own(g, 102, 2)
		g:capture(102, "release")
		g:run(0.1)
		own(g, 101, 9)
		t.ok(g:untilState("Reset", 20))
		g:run(1)
		local second = rewards(g, 102)
		t.eq(#second, 1)
		t.eq(second[1].kind, "shards")
		t.eq(second[1].amount, 5)
		t.eq(second[1].place, 2)
		t.eq(#rewards(g, 103), 0, "standing still is not playing")
	end)

	t.test("T06 timeout with no score ends without a product", function()
		local g = Game.new()
		g:join(101)
		t.ok(g:untilState("Contest", 30))
		quiet(g)
		t.ok(g:untilState("Resolve", 50))
		t.eq(g.ctx.round.round.result.winnerSeat, 0)
		g:run(7)
		t.eq(#rewards(g, 101), 0)
	end)

	local function botWin(g)
		t.ok(g:untilState("Contest", 30))
		quiet(g)
		own(g, 101, 1)
		g:capture(101, "release")
		g:run(0.1)
		own(g, 102, 2)
		g:capture(102, "release")
		g:run(0.1)
		local robot
		for _, bot in g.ctx.bots.bots do
			robot = bot.actor
			break
		end
		robot.ready, robot.alive = true, true
		robot.pos = g.rt.env.Vector3.new(0, 0, -4)
		t.ok(g.ctx.capture:request(robot, "start", 1, g.rt:now()))
		g:run(1.05, function()
			g.ctx.capture:request(robot, "keep", 1, g.rt:now())
		end)
		t.ok(g:untilState("Recovery", 15), "robot win opens recovery")
		return robot
	end

	t.test("T07 recovery success: one product, no outsiders, robots stop", function()
		local g = Game.new()
		for id = 101, 103 do
			g:join(id)
		end
		local robot = botWin(g)
		g:put(103, 0, 4)
		g:capture(103, "start")
		t.eq(g.ctx.capture.machine.holds.holds["p:103"], nil, "a spectator cannot recover")
		local ok = g.ctx.capture:request(robot, "start", 1, g.rt:now())
		t.no(ok, "robots cannot recover")
		g:put(101, 0, 4)
		g:put(102, 0, -4)
		g:capture(101, "start")
		g:capture(102, "start")
		g:run(1.1, function()
			g:capture(101, "keep")
			g:capture(102, "keep")
		end)
		t.eq(g:state(), "Resolve")
		g:run(7)
		local first, second = rewards(g, 101), rewards(g, 102)
		t.eq(second[1].kind, "product", "higher earlier score wins the tie")
		t.eq(first[1].kind, "shards")
		t.eq(#rewards(g, 103), 0)
	end)

	t.test("T07 recovery failure: shards only, five for the best human", function()
		local g = Game.new()
		for id = 101, 102 do
			g:join(id)
		end
		botWin(g)
		g:put(101, 0, 60)
		g:put(102, 0, 60)
		t.ok(g:untilState("Resolve", 12))
		g:run(7)
		local best, next_ = rewards(g, 102), rewards(g, 101)
		t.eq(best[1].kind, "shards")
		t.eq(best[1].amount, 5)
		t.eq(next_[1].amount, 3)
	end)

	t.test("T14 leaving during delivery still pays, and only once", function()
		local g = Game.new()
		g:join(101)
		g:join(102)
		t.ok(g:untilState("Contest", 30))
		quiet(g)
		own(g, 101, 10)
		t.eq(g:state(), "Resolve")
		g:leave(101)
		g:run(12)
		g:join(101)
		g:run(3)
		local owned = 0
		for _, item in g:profile(101).inventory do
			if item.source == "central" then
				owned += 1
			end
		end
		t.eq(owned, 1)
		g:leave(101)
		g:run(3)
		g:join(101)
		g:run(3)
		owned = 0
		for _, item in g:profile(101).inventory do
			if item.source == "central" then
				owned += 1
			end
		end
		t.eq(owned, 1, "no second copy")
	end)

	t.test("a quick return keeps the player's own cells", function()
		local g = Game.new()
		g:join(101)
		g:join(102)
		t.ok(g:untilState("Contest", 30))
		quiet(g)
		own(g, 101, 4)
		local charge = g.ctx.capture.machine.entries["p:101"].charge
		g:leave(101)
		g:run(3)
		t.eq(g.ctx.capture.machine.owner, nil)
		g:join(101)
		g:run(1)
		t.near(g.ctx.capture.machine.entries["p:101"].charge, charge, 60)
		t.eq(g.ctx.capture.machine.owner, nil)
	end)

	t.test("maintenance and switches stop the centre at the round edge only", function()
		local g = Game.new()
		g:join(101)
		t.ok(g:untilState("Contest", 30))
		g.ctx.flags:set("CentralEnabled", false)
		g:run(1)
		t.eq(g:state(), "Contest", "a running round is never cut")
		t.ok(g:untilState("Stopped", 90))
		g.ctx.flags:set("CentralEnabled", true)
		t.ok(g:untilState("Preview", 5))
	end)

	t.test("robots fill the centre by the published table", function()
		for humans, expected in { [1] = 1, [2] = 2, [3] = 2, [4] = 1, [5] = 1, [6] = 0, [7] = 0 } do
			local g = Game.new()
			for id = 1, humans do
				g:join(200 + id)
			end
			g:untilState("Contest", 30)
			g:run(1)
			local central = 0
			for _, bot in g.ctx.bots.bots do
				if bot.role == "central" then
					central += 1
				end
			end
			t.eq(central, expected, humans .. " people")
			t.eq(bots(g), 8 - humans)
		end
	end)

	t.test("robots never start before a person has entered the arena", function()
		local g = Game.new()
		g:join(101)
		t.ok(g:untilState("Contest", 30))
		g:run(44)
		t.eq(g.ctx.capture.machine.owner, nil)
		for id, entry in g.ctx.capture.machine.entries do
			t.eq(entry.charge, 0, id)
		end
	end)
end
