-- T18: every crash point of the trade journal, plus the rules around offering and confirming.
local Game = require("../harness/Game")

return function(t)
	local function ready(options)
		local g = Game.new(options)
		for id = 101, 102 do
			g:join(id)
		end
		g:run(1)
		g.ctx.bots.step = function() end
		g.ctx.flags.values.TradeEnabled = true
		local ItemOps = g.rt:server("Domain/ItemOps")
		local Catalogs = g.rt:shared("Catalogs")
		local uids = {}
		for id = 101, 102 do
			local profile = g:profile(id)
			for index = 1, 9 do
				ItemOps.discover(profile, { catalogId = Catalogs.Producers[index].id, stars = 1, mutation = "normal" })
			end
			profile.counters.activeSec = 4_000
			profile.settings.tradeOptIn = true
			uids[id] = {}
			for _, catalogId in if id == 101 then { "F43", "F21" } else { "F57" } do
				local item = ItemOps.make({ catalogId = catalogId, source = "central" }, { uid = g.ctx.uid, utc = g.rt:utc() })
				profile.inventory[item.uid] = item
				table.insert(uids[id], item.uid)
			end
		end
		return g, uids
	end
	local function deal(g)
		local id = g.ctx.trade.byUser[101]
		return id and g.ctx.trade.deals[id]
	end
	local function agree(g, uids)
		g:trade(101, { op = "request", target = 102 })
		g:run(0.6)
		t.ok(deal(g), "deal opened: " .. tostring((g:last("refused") or {}).code))
		g:trade(102, { op = "accept", tradeId = deal(g).id })
		g:run(0.6)
		g:trade(101, { op = "offer", tradeId = deal(g).id, revision = deal(g).revision, uids = uids[101] })
		g:run(0.6)
		g:trade(102, { op = "offer", tradeId = deal(g).id, revision = deal(g).revision, uids = uids[102] })
		g:run(0.6)
		for id = 101, 102 do
			g:trade(id, { op = "confirm", tradeId = deal(g).id, revision = deal(g).revision })
			g:run(0.6)
		end
		t.eq(deal(g).state, "review")
		g:run(5)
	end
	local function finalize(g)
		local id, revision = deal(g).id, deal(g).revision
		for user = 101, 102 do
			g:trade(user, { op = "finalize", tradeId = id, revision = revision })
			g:run(0.1)
		end
		return id
	end
	-- Counts one item across both saved profiles.
	local function copies(data, uid)
		local count, owner = 0, nil
		for key, record in data do
			if string.sub(key, 1, 2) == "u:" then
				if record.inventory[uid] then
					count += 1
					owner = tonumber(string.sub(key, 3))
				end
			end
		end
		return count, owner
	end

	t.test("a clean trade moves every item once and closes the journal", function()
		local g, uids = ready()
		agree(g, uids)
		local id = finalize(g)
		g:run(3)
		t.ok(g:profile(102).inventory[uids[101][1]])
		t.ok(g:profile(102).inventory[uids[101][2]])
		t.ok(g:profile(101).inventory[uids[102][1]])
		t.eq(g:profile(101).inventory[uids[101][1]], nil)
		t.eq(g.store.data["trade:" .. id].state, "closed")
		t.eq(next(g:profile(101).pendingTrades), nil)
		t.eq(g:profile(101).inventory[uids[102][1]].tradeHold, nil)
		t.eq(g:profile(101).windows.trades.used, 1)
	end)

	t.test("quick repeated transfers between two people pause trades for that pair only", function()
		local g = ready()
		local patterns = g.ctx.patterns
		for _ = 1, 3 do
			patterns:traded(101, 102, false)
		end
		t.ok(patterns:tradeAllowed(101, 102))
		patterns:traded(102, 101, false)
		t.no(patterns:tradeAllowed(101, 102))
		t.ok(patterns:bountyAllowed(101, 102), "bounties are a separate pause")
		t.ok(patterns:tradeAllowed(101, 103))
		g:trade(101, { op = "request", target = 102 })
		g:run(0.6)
		t.eq(g:last("refused").code, "trade_pause")
		g.rt.time += 1_801
		t.ok(patterns:tradeAllowed(101, 102), "the pause ends by itself")
		for _ = 1, 3 do
			patterns:traded(101, 102, true)
		end
		t.no(patterns:tradeAllowed(101, 102), "three gifts are enough")
	end)

	t.test("changing an offer cancels both confirmations, and review lasts five seconds", function()
		local g, uids = ready()
		g:trade(101, { op = "request", target = 102 })
		g:run(0.6)
		g:trade(102, { op = "accept", tradeId = deal(g).id })
		g:run(0.6)
		g:trade(101, { op = "offer", tradeId = deal(g).id, revision = deal(g).revision, uids = { uids[101][1] } })
		g:run(0.6)
		g:trade(102, { op = "confirm", tradeId = deal(g).id, revision = deal(g).revision })
		g:run(0.6)
		t.ok(deal(g).confirmed[102])
		local stale = deal(g).revision
		g:trade(101, { op = "offer", tradeId = deal(g).id, revision = stale, uids = {} })
		g:run(0.6)
		t.no(deal(g).confirmed[102], "confirmation withdrawn")
		g:trade(102, { op = "confirm", tradeId = deal(g).id, revision = stale })
		g:run(0.6)
		t.eq(g:last("refused").code, "trade_changed", "old revision is refused")
		g:trade(101, { op = "offer", tradeId = deal(g).id, revision = deal(g).revision, uids = { uids[101][1] } })
		g:run(0.6)
		for user = 101, 102 do
			g:trade(user, { op = "confirm", tradeId = deal(g).id, revision = deal(g).revision })
			g:run(0.6)
		end
		g:trade(101, { op = "finalize", tradeId = deal(g).id, revision = deal(g).revision })
		g:run(0.3)
		t.eq(g:last("refused").code, "trade_review")
		t.eq(deal(g).state, "review")
	end)

	t.test("rules: opt-in, collection, play time, policy, bound, placed, locked and off by default", function()
		local g, uids = ready()
		local function refusal()
			g.ctx.trade.asked = {}
			g:trade(101, { op = "request", target = 102 })
			g:run(0.6)
			local opened = deal(g)
			if opened then
				g:trade(101, { op = "cancel", tradeId = opened.id })
				g:run(0.6)
				return nil
			end
			return g:last("refused").code
		end
		t.eq(refusal(), nil)
		g:profile(101).settings.tradeOptIn = false
		t.eq(refusal(), "trade_opt_in")
		g:profile(101).settings.tradeOptIn = true
		g:profile(101).counters.activeSec = 100
		t.eq(refusal(), "trade_playtime")
		g:profile(101).counters.activeSec = 4_000
		g.policy[101] = false
		t.eq(refusal(), "trade_policy")
		g.policy[101] = nil
		g.policy[102] = false
		t.eq(refusal(), "trade_target_off")
		g.policy[102] = nil
		g:trade(102, { op = "block", target = 101 })
		g:run(0.6)
		t.eq(refusal(), "trade_target_off")
		g:trade(102, { op = "unblock", target = 101 })
		g:run(0.6)
		g.ctx.flags.values.TradeEnabled = false
		t.eq(refusal(), "trade_off")
		g.ctx.flags.values.TradeEnabled = true
		local Trade = g.rt:server("Services/TradeService")
		local profile = g:profile(101)
		local item = profile.inventory[uids[101][1]]
		t.ok(Trade.tradeable(profile, item))
		for field, value in { bound = true, favorite = true, source = "direct", noDust = true, tradeHold = "x" } do
			local before = item[field]
			item[field] = value
			t.no(Trade.tradeable(profile, item), field)
			item[field] = before
		end
		profile.slots["5"] = item.uid
		t.no(Trade.tradeable(profile, item), "placed")
		t.eq(require("../harness/Runtime").new():server("ServerConfig").Flags.TradeEnabled, false, "trading ships switched off")
	end)

	-- One scenario per crash point: the whole server dies there and both players reach new servers.
	local stages = { "intent", "locked_1", "locked_2", "prepared_1", "prepared_2", "decided", "applied_memory_1", "applied_saved_1", "applied_memory_2", "applied_saved_2" }
	for _, stage in stages do
		t.test("T18 server dies at " .. stage, function()
			local g, uids = ready()
			for id = 101, 102 do
				g.rt.task.spawn(function()
					g.ctx.sessions:saveNow(g:session(id))
				end)
			end
			agree(g, uids)
			local image
			g.ctx.trade.failpoint = function(at)
				if at == stage and not image then
					image = g.store:snapshot()
					error("server killed")
				end
			end
			finalize(g)
			g:run(3)
			t.ok(image, "crash point reached")
			-- Only what had been written survives.
			local MemoryStore = g.rt:server("Persistence/MemoryStore")
			local after = Game.new({ store = nil, utc = g.rt:utc() + 200, job = "job2" })
			after.store.data = MemoryStore.new(image).data
			after:join(101)
			after:run(8)
			after:join(102)
			after:run(40)
			for id = 101, 102 do
				after:leave(id)
			end
			after:run(5)
			local data = after.store.data
			local committed = nil
			for index, uid in { uids[101][1], uids[101][2], uids[102][1] } do
				local count, owner = copies(data, uid)
				t.eq(count, 1, "copies of item " .. index)
				local original = if index <= 2 then 101 else 102
				local moved = owner ~= original
				if committed == nil then
					committed = moved
				end
				t.eq(moved, committed, "all items follow one decision")
			end
			t.eq(committed, table.find({ "intent", "locked_1", "locked_2", "prepared_1", "prepared_2" }, stage) == nil, "decision")
			for id = 101, 102 do
				t.eq(next(data["u:" .. id].pendingTrades), nil, "nothing left pending")
				for _, item in data["u:" .. id].inventory do
					t.eq(item.tradeHold, nil)
				end
			end
		end)
	end

	t.test("T18 write failures during settlement never copy or lose an item", function()
		for failures = 1, 14 do
			for _, kind in { "failBefore", "failAfter" } do
				local g, uids = ready()
				agree(g, uids)
				local base = g.store.update
				local seen = 0
				-- Fails one write, counted from the start of the settlement.
				g.store.update = function(self, key, transform)
					seen += 1
					if seen == failures then
						self[kind] = 1
					end
					return base(self, key, transform)
				end
				finalize(g)
				g:run(90)
				g.store.update = base
				for id = 101, 102 do
					g:leave(id)
				end
				g:run(10)
				local moved
				for index, uid in { uids[101][1], uids[101][2], uids[102][1] } do
					local count, owner = copies(g.store.data, uid)
					t.eq(count, 1, kind .. " " .. failures .. " copies of " .. index)
					local now = owner ~= (if index <= 2 then 101 else 102)
					moved = if moved == nil then now else moved
					t.eq(now, moved, kind .. " " .. failures .. " split decision")
				end
			end
		end
	end)

	t.test("items in an unfinished trade cannot be placed, recycled, evolved or offered again", function()
		local g, uids = ready()
		local item = g:profile(101).inventory[uids[101][1]]
		item.tradeHold = "someone"
		t.code(g:manage(101, "place", { uidList = { item.uid }, slot = 2 }), "item_held")
		t.code(g:manage(101, "recycle", { uidList = { item.uid } }), "item_held")
		t.code(g:manage(101, "mutate", { uidList = { item.uid }, key = "gold" }), "item_held")
	end)

	t.test("leaving before the decision cancels, requests expire after twenty seconds", function()
		local g = ready()
		g:trade(101, { op = "request", target = 102 })
		g:run(21)
		t.eq(deal(g), nil)
		t.eq(g:last("trade").code, "expired")
		g.ctx.trade.asked = {}
		g:trade(101, { op = "request", target = 102 })
		g:run(0.6)
		g:leave(102)
		g:run(0.2)
		t.eq(deal(g), nil)
	end)
end
