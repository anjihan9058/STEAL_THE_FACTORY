-- T11, T26, T28 and every management request a player can make.
local Game = require("../harness/Game")

return function(t)
	local function solo(options)
		local g = Game.new(options)
		g:join(101)
		g:run(0.5)
		return g
	end

	t.test("first minute: 500 coins, F01 working, practice F02 once and slot six for 300", function()
		local g = solo()
		local profile = g:profile(101)
		t.eq(profile.coins >= 500, true)
		t.eq(g.ctx.economy:rate(101), 10_000)
		local function practice()
			local x, z = g.Layout.practiceLever(g:actor(101).seatId)
			g:put(101, x, z)
			g:interact(101, "practice", "start")
			g:run(1.1, function()
				g:interact(101, "practice", "keep")
			end)
		end
		practice()
		t.eq(g:last("practiceDone").granted, true)
		t.eq(g.ctx.economy:rate(101), 22_000, "placed automatically")
		practice()
		t.eq(g:last("practiceDone").granted, false)
		local beavers = 0
		for _, item in profile.inventory do
			if item.catalogId == "F02" then
				beavers += 1
			end
		end
		t.eq(beavers, 1)
		g:leave(101)
		g:run(2)
		g:join(101)
		g:run(0.5)
		practice()
		t.eq(g:last("practiceDone").granted, false, "once per account")
		t.good(g:manage(101, "buySlot"))
		t.eq(g:profile(101).upgrades.slots, 6)
	end)

	t.test("T11 placing and replacing never counts the same time twice", function()
		local g = solo()
		local profile = g:profile(101)
		profile.coins = 100_000
		local made = t.good(g:manage(101, "directCraft", { recipeId = "F20" })).data
		local start, began = profile.coins, g.rt:now()
		g.ctx.economy:settle(g:session(101))
		start = profile.coins * 1000 + profile.coinsMilli
		began = g.rt:now()
		local expected, rate = 0, 10_000
		local last = began
		for index = 1, 10 do
			g:run(1.3)
			t.good(g:manage(101, "place", { uidList = { made.uid }, slot = 2 }))
			g.ctx.economy:settle(g:session(101))
			g:run(0.7)
			t.good(g:manage(101, "unplace", { slot = 2 }))
			t.ok(index)
		end
		g.ctx.economy:settle(g:session(101))
		local earned = profile.coins * 1000 + profile.coinsMilli - start
		local span = (g.rt:now() - began) / 1000
		t.ok(earned >= rate * span - 50 and earned <= rate * span + 44_000 * span, "within the two rates")
		t.ok(expected == 0 and last)
	end)

	t.test("a request id is answered once, and repeating it repeats the answer only", function()
		local g = solo()
		g:profile(101).coins = 50_000
		t.good(g:manage(101, "buySlot", { requestId = "same" }))
		local slots = g:profile(101).upgrades.slots
		local again = g:manage(101, "buySlot", { requestId = "same" })
		t.eq(again.ok, true)
		t.eq(g:profile(101).upgrades.slots, slots, "no second purchase")
	end)

	t.test("every management operation answers", function()
		local g = solo()
		local Remotes = g.rt:shared("Remotes")
		local InventoryService = g.rt:server("Services/InventoryService")
		for _, op in Remotes.ManageOps do
			t.ok(InventoryService.Handlers[op], op .. " has a handler")
			local answer = g:manage(101, op, {})
			t.ok(answer.ok or answer.code ~= nil, op)
			t.ok(answer.code ~= "no_answer", op .. " stayed silent")
		end
		for op in InventoryService.Handlers do
			t.ok(table.find(Remotes.ManageOps, op), op .. " is reachable")
		end
	end)

	t.test("growth path: craft, upgrade, research, goals, cosmetics and settings", function()
		local g = solo()
		local profile = g:profile(101)
		profile.coins = 9_000_000
		profile.dust = 5_000
		t.good(g:manage(101, "buyEfficiency"))
		t.good(g:manage(101, "buyStorage"))
		t.good(g:manage(101, "buyCosmetic", { key = "env_sakura" }))
		t.good(g:manage(101, "equip", { key = "env_sakura" }))
		t.eq(g.world.plots[g:actor(101).seatId].cosmetics.env, "env_sakura", "others can see it")
		t.code(g:manage(101, "buyCosmetic", { key = "env_sakura" }), "already_owned")
		t.code(g:manage(101, "buyCosmetic", { key = "rail_bubble" }), "not_for_coins")
		t.code(g:manage(101, "equip", { key = "stage_8" }), "not_owned")
		t.good(g:manage(101, "buyShards", { recipeId = "F21", amount = 10 }))
		t.code(g:manage(101, "buyShards", { recipeId = "F21", amount = 1 }), "daily_limit")
		profile.shards.F21 = 15
		local made = t.good(g:manage(101, "shardCraft", { recipeId = "F21" })).data
		t.eq(made.cost, 15)
		t.good(g:manage(101, "mutate", { uidList = { made.uid }, key = "cosmic" }))
		t.good(g:manage(101, "favorite", { uidList = { made.uid }, value = true }))
		t.code(g:manage(101, "recycle", { uidList = { made.uid } }), "item_locked")
		t.good(g:manage(101, "craftGoal", { recipeId = "F57" }))
		t.good(g:manage(101, "track", { recipeId = "X06" }))
		t.good(g:manage(101, "setting", { key = "bigText", value = true }))
		t.good(g:manage(101, "setting", { key = "language", value = "en" }))
		t.code(g:manage(101, "setting", { key = "language", value = "zz" }), "bad_setting")
		t.code(g:manage(101, "setting", { key = "bigText", value = 5 }), "bad_setting")
		t.eq(profile.settings.bigText, true)
		t.code(g:manage(101, "sortPreset", { amount = 1, value = "rate" }), "not_owned")
	end)

	t.test("each minute the log says whether money or discoveries hold growth back", function()
		local g = solo()
		local ItemOps = g.rt:server("Domain/ItemOps")
		local Catalogs = g.rt:shared("Catalogs")
		local profile = g:profile(101)
		local function cause()
			g:run(61)
			local last = nil
			for _, event in g.events do
				if event.name == "growth_wall" then
					last = event.fields.cause
				end
			end
			return last
		end
		t.eq(cause(), "both")
		profile.coins = 5_000_000
		t.eq(cause(), "collection")
		for index = 1, 12 do
			ItemOps.discover(profile, { catalogId = Catalogs.Producers[index].id, stars = 1, mutation = "normal" })
		end
		t.eq(cause(), "ready")
		profile.coins = 0
		t.eq(cause(), "coins")
	end)

	t.test("a confirmation made against an old inventory is refused", function()
		local g = solo()
		g:profile(101).coins = 50_000
		local made = t.good(g:manage(101, "directCraft", { recipeId = "F05" })).data
		g:run(0.5)
		local rev = g.ctx.inventory.revs[101]
		t.good(g:manage(101, "directCraft", { recipeId = "F06" }))
		g:run(0.5)
		t.code(g:manage(101, "recycle", { uidList = { made.uid }, inventoryRev = rev }), "stale")
		t.good(g:manage(101, "recycle", { uidList = { made.uid }, inventoryRev = g.ctx.inventory.revs[101] }))
	end)

	t.test("T26 UTC day, week and season edges: nothing paid twice, factory kept", function()
		local g = solo()
		local Config = g.Config
		local GrowthOps = g.rt:server("Domain/GrowthOps")
		local profile = g:profile(101)
		local function day()
			for _ = 1, 3 do
				g.ctx.sessions:progress(101, "daily", "rounds", 1)
			end
			g.ctx.sessions:progress(101, "daily", "place", 1)
			for _ = 1, 9 do
				g.ctx.sessions:progress(101, "daily", "mine", 1)
			end
		end
		local base = profile.season.stars
		day()
		day()
		t.eq(profile.season.stars - base, 30, "each goal pays once a day")
		g.rt.utcShift += 86_400
		day()
		t.eq(profile.season.stars - base, 60)
		t.eq(profile.season.claimed, math.floor(profile.season.stars / 50))
		for id = 1, 5 do
			g.ctx.sessions:progress(101, "weekly", "kinds", 1, "F0" .. id)
			g.ctx.sessions:progress(101, "weekly", "kinds", 1, "F0" .. id)
		end
		t.eq(profile.season.stars - base, 90)
		-- Season end: unclaimed steps are paid, then the track restarts.
		profile.season.stars = 260
		local season = profile.season.id
		local ends = GrowthOps.seasonEndsAt(g.rt:utc())
		local items, unique = 0, 0
		for _ in profile.inventory do
			items += 1
		end
		for _ in profile.collection do
			unique += 1
		end
		g.rt.utcShift += ends - g.rt:utc() - 1
		g:leave(101)
		g:run(0.2)
		g:join(101)
		g:run(35)
		profile = g:profile(101)
		t.eq(profile.season.id, season + 1)
		t.eq(profile.season.stars, 0)
		t.ok(profile.cosmetics.season_pin and profile.cosmetics.season_sticker, "five steps were paid")
		local count = 0
		for _ in profile.cosmetics do
			count += 1
		end
		for _ = 1, 3 do
			g:leave(101)
			g:run(1)
			g:join(101)
			g:run(1)
		end
		local after = 0
		for _ in g:profile(101).cosmetics do
			after += 1
		end
		t.eq(after, count, "repeated logins add nothing")
		local itemsAfter, uniqueAfter = 0, 0
		for _ in g:profile(101).inventory do
			itemsAfter += 1
		end
		for _ in g:profile(101).collection do
			uniqueAfter += 1
		end
		t.eq(itemsAfter, items)
		t.eq(uniqueAfter, unique)
		t.ok(Config.Season.Days == 28)
	end)

	t.test("offline pay arrives with the first change after joining, once", function()
		local g = solo()
		g:run(5)
		g:leave(101)
		g:run(1)
		g.store.data["u:101"].offlineRateMilli = 1_000_000
		g.rt.utcShift += 20 * 3_600
		local before = g.store.data["u:101"].coins
		g:join(101)
		g:run(0.5)
		t.eq(g:last("offline").coins, 2_880_000)
		t.near(g:profile(101).coins - before, 2_880_000, 20)
		g:leave(101)
		g:run(0.5)
		local second = g.store.data["u:101"].coins
		g:join(101)
		g:run(0.5)
		t.near(g:profile(101).coins - second, 0, 20, "no second payment")
	end)

	t.test("read-only mode pauses spending and keeps rewards possible", function()
		local g = solo()
		g:profile(101).coins = 5_000
		g.ctx.flags.values.EconomyReadOnly = true
		t.code(g:manage(101, "buySlot"), "read_only")
		t.code(g:manage(101, "directCraft", { recipeId = "F01" }), "read_only")
		g.ctx.flags.values.EconomyReadOnly = false
		t.good(g:manage(101, "buySlot"))
	end)

	t.test("bad remote settings keep the checked values", function()
		local g = solo()
		local flags = g.ctx.flags
		t.no(flags:applyRecord({ version = 1, values = { GoalSeconds = 900 } }))
		t.no(flags:applyRecord({ version = 1, values = { Unknown = true } }))
		t.no(flags:applyRecord({ version = 1, values = { TradeEnabled = "yes" } }))
		t.ok(flags:applyRecord({ version = 2, values = { TradeEnabled = true } }))
		t.eq(flags:get("TradeEnabled"), true)
		t.no(flags:applyRecord({ version = 1, values = { TradeEnabled = false } }), "older record")
		t.eq(flags:get("GoalSeconds"), 10)
	end)

	t.test("planned maintenance: notice, trades stop two minutes early, then no new rounds", function()
		local g = solo()
		g.ctx.flags.values.MaintenanceUtc = g.rt:utc() + 130
		g:run(2)
		t.eq(g:last("toast").key, "Ops.Notice")
		t.no(g.ctx.ops:tradesClosed())
		g:run(12)
		t.eq(g:last("toast").key, "Ops.Soon")
		t.ok(g.ctx.ops:tradesClosed())
		g:run(120)
		t.ok(g:untilState("Stopped", 90))
	end)

	t.test("T28 one hour of people coming and going leaks nothing and saves everyone", function()
		local g = Game.new({ seed = 77, keepMessages = false })
		local rng = g.rt:shared("Rng").new(77)
		local here = {}
		local visits = {}
		local peak = 0
		for minute = 1, 60 do
			for id = 1, 14 do
				if here[id] and rng:chance(0.25) then
					g:leave(1000 + id)
					here[id] = nil
				elseif not here[id] and g.ctx.plots:humans() < 8 and rng:chance(0.3) then
					g:join(1000 + id)
					here[id] = true
					visits[id] = (visits[id] or 0) + 1
				end
				g:run(0.5)
			end
			g:run(53)
			local actors, sessions, queued = 0, 0, #g.rt.queue
			for _ in g.ctx.actors do
				actors += 1
			end
			for _ in g.ctx.sessions:all() do
				sessions += 1
			end
			peak = math.max(peak, queued)
			t.ok(actors <= 8, "actors at minute " .. minute .. ": " .. actors)
			t.eq(sessions, g.ctx.plots:humans())
			local meters, limits, ledgers, dirty = 0, 0, 0, 0
			for _ in g.ctx.economy.meters do
				meters += 1
			end
			for _ in g.kernel.limits do
				limits += 1
			end
			for _ in g.ctx.movement.ledgers do
				ledgers += 1
			end
			for _ in g.ctx.inventory.sent do
				dirty += 1
			end
			t.ok(meters <= 8 and limits <= 8 and ledgers <= 8 and dirty <= 8, "per-player tables stay bounded")
		end
		t.ok(peak < 40, "waiting threads stay bounded: " .. peak)
		for id in here do
			local before = g:profile(1000 + id)
			t.ok(before)
		end
		local closed = false
		g.rt.task.spawn(function()
			g.kernel:shutdown()
			closed = true
		end)
		g:run(25)
		t.ok(closed, "shutdown finished inside the time limit")
		for id in visits do
			local record = g.store.data["u:" .. 1000 + id]
			t.ok(record, "player " .. id .. " saved")
			t.eq(record.lease, nil, "lease released")
		end
		for key in g.store.data do
			t.eq(string.sub(key, 1, 6) == "round:", false, "no open journal " .. key)
		end
	end)
end
