-- T22 and the network contract: bad payloads, floods, lag, lost packets and impossible movement.
local Game = require("../harness/Game")
local Runtime = require("../harness/Runtime")

return function(t)
	local function start(count)
		local g = Game.new()
		for index = 1, count or 1 do
			g:join(100 + index)
		end
		g:run(0.2)
		g.ctx.bots.step = function() end
		for _, bot in g.ctx.bots.bots do
			bot.actor.ready = false
		end
		return g
	end

	t.test("every malformed payload is refused before it reaches game code", function()
		local rt = Runtime.new()
		local Remotes = rt:shared("Remotes")
		local V = rt.env.Vector3
		local good = { slot = "bat", aimUnit = V.new(0, 0, -1), seq = 1, roundId = "a" }
		t.ok((Remotes.validate("Attack", good)))
		local nan = 0 / 0
		local bad = {
			{ slot = "sword" },
			{ aimUnit = V.new(nan, 0, 0) },
			{ aimUnit = V.new(0, 0, 0) },
			{ aimUnit = V.new(1e30, 0, 0) },
			{ aimUnit = "north" },
			{ seq = -1 },
			{ seq = nan },
			{ seq = math.huge },
			{ seq = 1.5 },
			{ roundId = string.rep("x", 100) },
			{ roundId = {} },
			{ extra = 1 },
		}
		for index, change in bad do
			local payload = table.clone(good)
			for key, value in change do
				payload[key] = value
			end
			t.eq(Remotes.validate("Attack", payload), nil, "case " .. index)
		end
		for _, payload in { nil :: any, 5, "x", true, {} } do
			t.eq(Remotes.validate("Attack", payload), nil)
		end
		local uids = {}
		for index = 1, 61 do
			uids[index] = "u" .. index
		end
		local base = { requestId = "r", op = "recycle" }
		base.uidList = uids
		t.eq(Remotes.validate("Manage", base), nil, "too many items")
		base.uidList = { [1] = "a", [3] = "b" }
		t.eq(Remotes.validate("Manage", base), nil, "holes")
		base.uidList = { "a", { "b" } }
		t.eq(Remotes.validate("Manage", base), nil, "nested")
		base.uidList = nil
		base.op = "giveMeCoins"
		t.eq(Remotes.validate("Manage", base), nil)
		base.op = "place"
		base.slot = 13
		t.eq(Remotes.validate("Manage", base), nil)
		t.eq(Remotes.validate("Nope", {}), nil)
	end)

	t.test("random garbage never raises an error or changes a wallet", function()
		local g = start(2)
		local rng = g.rt:shared("Rng").new(99)
		local V = g.rt.env.Vector3
		local values = { 0, -1, 1, 1e18, 0 / 0, math.huge, "", "start", "F57", "u:1", string.rep("z", 300), true, false, V.new(0, 1, 0), {}, { 1, 2 }, { a = { b = { c = 1 } } } }
		local names = { "Capture", "Attack", "Manage", "Trade", "Interact", "Snapshot", "RoundDelta", "Nope" }
		local fields = { "op", "roundId", "padId", "seq", "slot", "aimUnit", "requestId", "uidList", "recipeId", "inventoryRev", "key", "value", "amount", "tradeId", "revision", "uids", "target", "nodeId", "action", "lastRev" }
		local Remotes = g.rt:shared("Remotes")
		local before = g:profile(101).dust
		for index = 1, 6_000 do
			local payload = {}
			for _ = 1, rng:int(0, 6) do
				payload[fields[rng:int(1, #fields)]] = values[rng:int(1, #values)]
			end
			if rng:chance(0.5) then
				payload.op = Remotes.ManageOps[rng:int(1, #Remotes.ManageOps)]
				payload.requestId = "g" .. index
				if payload.op == "qa" then
					payload.op = "place"
				end
			end
			g:send(101, names[rng:int(1, #names)], if rng:chance(0.05) then values[rng:int(1, #values)] else payload)
			if index % 10 == 0 then
				g:run(0.05)
			end
		end
		t.eq(#g.rt.errors, 0)
		t.eq(g:profile(101).dust, before)
		t.eq(g:profile(102).coins >= 500, true)
	end)

	t.test("floods are cut to the published rate with a two second burst", function()
		local g = start(1)
		local handled = 0
		local original = g.ctx.capture.request
		g.ctx.capture.request = function(...)
			handled += 1
			return original(...)
		end
		t.ok(g:untilState("Contest", 30))
		g:run(3)
		for _ = 1, 500 do
			g:capture(101, "keep")
		end
		t.ok(handled <= 25, "burst " .. handled)
		handled = 0
		g:run(10, function()
			for _ = 1, 10 do
				g:capture(101, "keep")
			end
		end)
		t.ok(handled >= 110 and handled <= 150, "rate " .. handled)
	end)

	t.test("old sequence numbers and old rounds are ignored", function()
		local g = start(1)
		t.ok(g:untilState("Contest", 30))
		g:put(101, 0, 4)
		local seqs = { 50, 50, 49 }
		local started = 0
		for _, seq in seqs do
			g:send(101, "Capture", { op = "start", roundId = g.ctx.round:roundId(), padId = 1, seq = seq })
			if g.ctx.capture.machine.holds.holds["p:101"] then
				started += 1
				g.ctx.capture:request(g:actor(101), "stop", 1, g.rt:now())
			end
		end
		t.eq(started, 1)
		g:send(101, "Capture", { op = "start", roundId = "other", padId = 1, seq = 60 })
		t.eq(g.ctx.capture.machine.holds.holds["p:101"], nil)
		t.eq(g:last("refused").code, "old_round")
	end)

	-- Delivers inputs late, out of rhythm and sometimes not at all.
	local function laggy(g, userId, low, high, loss, rng)
		return function(op)
			if rng:chance(loss) then
				return
			end
			local seq = g:nextSeq(userId)
			local roundId = g.ctx.round:roundId()
			g.rt.task.delay(rng:int(low, high) / 1000, function()
				g:send(userId, "Capture", { op = op, roundId = roundId, padId = 1, seq = seq })
			end)
		end
	end

	t.test("T22 100 to 250 ms of lag with 10% loss still captures, and a lost release lets go by itself", function()
		local g = start(1)
		local rng = g.rt:shared("Rng").new(4)
		t.ok(g:untilState("Contest", 30))
		g:put(101, 0, 4)
		local send = laggy(g, 101, 100, 250, 0.1, rng)
		local tick = 0
		send("start")
		send("start")
		local captured = g:runUntil(function()
			tick += 1
			if tick % 4 == 0 then
				send("keep")
			end
			if not g.ctx.capture.machine.holds.holds["p:101"] and tick % 20 == 0 then
				send("start")
			end
			return g.ctx.capture:isOwner("p:101")
		end, 8)
		t.ok(captured, "captured through lag")
		g:capture(101, "release")
		g:run(2.5)
		g:capture(101, "start")
		g:run(0.4, function()
			g:capture(101, "keep")
		end)
		-- The release message is lost: nothing more is sent.
		g:run(0.6)
		t.eq(g.ctx.capture.machine.holds.holds["p:101"], nil, "hold ended by itself")
		t.eq(g.ctx.capture.machine.owner, nil)
	end)

	t.test("T22 mashing the button scores nothing extra", function()
		local g = start(1)
		t.ok(g:untilState("Contest", 30))
		g:put(101, 0, 4)
		g:run(5, function()
			g:capture(101, "start")
			g:capture(101, "stop")
		end)
		t.eq(g.ctx.capture.machine.entries["p:101"].charge, 0)
		t.eq(g.ctx.capture.machine.owner, nil)
	end)

	t.test("impossible movement is corrected, normal movement and pushes are not", function()
		local g = start(2)
		t.ok(g:untilState("Contest", 30))
		g:put(101, 0, 60)
		g:run(1)
		local before = g.people[101].teleports
		g:walk(101, 30, 35)
		g:run(3)
		t.eq(g.people[101].teleports, before, "walking is never corrected")
		g:put(101, 0, 20)
		g:run(1)
		before = g.people[101].teleports
		g:actor(101).spawnProtectUntil = 0
		g.ctx.status:push(g:actor(101), 0, 1, 52, g.rt:now(), 6)
		g:run(1.2)
		t.eq(g.people[101].teleports, before, "an honest push is accepted")
		t.near(g:actor(101).pos.Z, 20 + 52 * 0.28, 1.5)
		-- A client that jumps across the map goes back.
		g.people[101].pos = g.rt.env.Vector3.new(0, 0, -40)
		g:run(0.2)
		t.ok(g.people[101].teleports > before)
		t.ok(g:actor(101).pos.Z > 20)
		t.eq(g.disconnected[101], nil, "nobody is removed for one violation")
		-- A client that ignores a push is moved anyway.
		g:put(101, 0, 20)
		g:run(1)
		g.ctx.status:push(g:actor(101), 0, 1, 52, g.rt:now(), 6)
		g.people[101].body.kz = 0
		g:run(1)
		t.ok(g:actor(101).pos.Z > 21.5, "push enforced at " .. g:actor(101).pos.Z)
	end)

	t.test("a missed private update is repaired by one snapshot", function()
		local g = start(1)
		g:run(1)
		local full
		g.onSend = function(userId, name, payload)
			if userId == 101 and name == "PrivateDelta" and payload.full then
				full = payload
			end
		end
		g:send(101, "Snapshot", { lastRev = 3 })
		t.ok(full)
		t.eq(full.wallet.coins, g:profile(101).coins)
		t.ok(full.parts.settings and full.parts.slots and full.parts.collection)
		for key in full do
			t.ok(key ~= "receipts" and key ~= "lease")
		end
		t.eq(full.parts.receipts, nil)
	end)

	t.test("public messages never contain another player's private data", function()
		local g = start(2)
		local text = ""
		g.onSend = function(userId, name, payload)
			if name == "RoundDelta" then
				local copy = table.clone(payload)
				text ..= Runtime.encode(copy)
			elseif name == "PrivateDelta" then
				t.ok(userId ~= nil, "private messages always have one receiver")
			end
		end
		g:run(2)
		for _, word in { "coins", "dust", "receipts", "lease", "seed", "inventory" } do
			t.eq(string.find(text, word, 1, true), nil, word)
		end
		for _, display in g.world.plots do
			t.eq(display.coins, nil)
		end
	end)
end
