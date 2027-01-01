-- T20, T21, T27, T30: receipts, passes, tickets, live protections and "paying changes nothing in play".
local Game = require("../harness/Game")

return function(t)
	local function shop(options)
		local g = Game.new(options)
		g:join(101)
		g:run(1)
		g.ctx.flags.values.StoreEnabled = true
		return g
	end
	local function receipt(g, purchaseId, key, userId)
		local result
		g.rt.task.spawn(function()
			result = g.ctx.commerce:processReceipt({
				PlayerId = userId or 101,
				ProductId = g.ctx.commerce.ids[key] or 123_456,
				PurchaseId = purchaseId,
			})
		end)
		g:run(20)
		return result
	end

	t.test("T20 the same purchase sent again never adds a second ticket", function()
		local g = shop()
		t.eq(receipt(g, "P-1", "D01"), true)
		t.eq(receipt(g, "P-1", "D01"), true)
		t.eq(g:profile(101).tickets.D01, 1)
		t.eq(receipt(g, "P-2", "D01"), true)
		t.eq(g:profile(101).tickets.D01, 2)
		t.eq(g.store.data["u:101"].tickets.D01, 2, "saved before it was approved")
	end)

	t.test("T20 unknown product, absent player and failed save stay unprocessed", function()
		local g = shop()
		t.eq(receipt(g, "P-1", "nope"), false)
		t.eq(receipt(g, "P-1", "D01", 999), false)
		g.store.offline = true
		t.eq(receipt(g, "P-9", "D01"), false)
		g.store.offline = false
		g:run(20)
		t.eq(receipt(g, "P-9", "D01"), true, "the retry is approved")
		t.eq(g:profile(101).tickets.D01, 1, "and pays once")
	end)

	t.test("T20 two servers and out-of-order retries: one ticket", function()
		local g = shop()
		t.eq(receipt(g, "P-1", "D02"), true)
		g:leave(101)
		g:run(2)
		local other = Game.new({ store = g.store, job = "B", utc = g.rt:utc() })
		other:join(101)
		other:run(2)
		t.eq(receipt(g, "P-1", "D02"), false, "the old server has no session")
		t.eq(receipt(other, "P-1", "D02"), true)
		t.eq(other:profile(101).tickets.D02, 1)
	end)

	t.test("T20 a retired product still pays, and a reconnect keeps the ticket", function()
		local g = shop()
		g.ctx.commerce.byProduct[777] = "D01"
		local result
		g.rt.task.spawn(function()
			result = g.ctx.commerce:processReceipt({ PlayerId = 101, ProductId = 777, PurchaseId = "old" })
		end)
		g:run(2)
		t.eq(result, true)
		g:leave(101)
		g:run(2)
		g:join(101)
		g:run(2)
		t.eq(g:profile(101).tickets.D01, 1)
	end)

	t.test("using a ticket is separate, blocked during fights, and comes back if the server dies", function()
		local g = shop()
		receipt(g, "P-1", "D01")
		t.ok(g:untilState("Contest", 90))
		t.code(g:manage(101, "ticketUse", { key = "D01" }), "show_later")
		t.eq(g:profile(101).tickets.D01, 1)
		t.ok(g:untilState("Delivery", 90) or g:untilState("Preview", 90))
		t.good(g:manage(101, "ticketUse", { key = "D01" }))
		t.eq(g:profile(101).tickets.D01, 0)
		t.eq(g:count("skyShow"), 1)
		g:untilState("Preview", 90)
		t.code(g:manage(101, "ticketUse", { key = "D01" }), "no_ticket")
		-- A use that never started is returned on the next join.
		g:profile(101).pendingUses.lost = { sku = "D01", atUtc = g.rt:utc() }
		g:leave(101)
		g:run(2)
		g:join(101)
		g:run(2)
		t.eq(g:profile(101).tickets.D01, 1)
		t.eq(next(g:profile(101).pendingUses), nil)
	end)

	t.test("the parade needs three producers the player has found", function()
		local g = shop()
		receipt(g, "P-1", "D02")
		g:untilState("Preview", 90)
		t.code(g:manage(101, "ticketUse", { key = "D02", uidList = { "F01", "F02", "F57" } }), "parade_three")
		local profile = g:profile(101)
		profile.collection["got:F02"] = true
		profile.collection["got:F57"] = true
		t.good(g:manage(101, "ticketUse", { key = "D02", uidList = { "F01", "F02", "F57" } }))
	end)

	t.test("T21 a cancelled prompt grants nothing", function()
		local g = shop()
		g.ctx.commerce:passPromptFinished(101, g.ctx.commerce.ids.P01, false)
		g:run(20)
		t.eq(g:profile(101).entitlements.P01, nil)
		g.ctx.commerce:passPromptFinished(101, g.ctx.commerce.ids.P01, true)
		g:run(45)
		t.eq(g:profile(101).entitlements.P01, nil, "the prompt result alone is not trusted")
		t.eq(g:last("purchase").state, "checking")
	end)

	t.test("T21 price lookup failure shows no number and blocks buying", function()
		local g = shop()
		g.commerce.failPrice = true
		for _, row in t.good(g:manage(101, "shopOpen")).data do
			t.eq(row.price, nil, row.key)
			t.eq(row.available, false)
		end
		t.code(g:manage(101, "promptSku", { key = "P01" }), "store_unavailable")
		t.eq(#g.commerce.prompts, 0)
		g.commerce.failPrice = false
		g:run(31)
		t.eq(t.good(g:manage(101, "shopOpen")).data[1].price, 39, "the platform's number appears once it answers")
	end)

	t.test("T21 an ownership outage keeps access; a definite no removes access but not items", function()
		local g = shop()
		g.commerce.owned["101:" .. g.ctx.commerce.ids.P04] = true
		g.ctx.commerce:refreshPasses(g:session(101))
		t.eq(g:profile(101).entitlements.P04, true)
		local ItemOps = g.rt:server("Domain/ItemOps")
		for _ = 1, 45 do
			ItemOps.grant(g:profile(101), { catalogId = "F21", source = "central" }, { uid = g.ctx.uid, utc = 0 })
		end
		local stored = ItemOps.storedCount(g:profile(101))
		t.eq(stored, 45)
		g.commerce.failOwnership = true
		g.ctx.commerce:refreshPasses(g:session(101))
		t.eq(g:profile(101).entitlements.P04, true, "outage changes nothing")
		g.commerce.failOwnership = false
		g.commerce.owned = {}
		g.ctx.commerce:refreshPasses(g:session(101))
		t.eq(g:profile(101).entitlements.P04, nil)
		t.eq(ItemOps.storedCount(g:profile(101)), stored, "nothing was deleted")
		t.no(ItemOps.hasRoom(g:profile(101)), "no new items beyond the base size")
	end)

	t.test("buying through the test adapter reaches ownership and the ticket", function()
		local g = shop()
		t.good(g:manage(101, "promptSku", { key = "P02" }))
		g:run(2)
		t.eq(g:profile(101).entitlements.P02, true)
		t.good(g:manage(101, "equip", { key = "dock_ship" }))
		t.code(g:manage(101, "promptSku", { key = "P02" }), "already_owned")
		t.good(g:manage(101, "promptSku", { key = "D01" }))
		g:run(2)
		t.eq(g:profile(101).tickets.D01, 1)
		t.code(g:manage(101, "equip", { key = "win_whale" }), "not_owned")
	end)

	t.test("T30 live settings have no test products, no test commands and no mock store", function()
		local g = Game.new({ env = "live", testTools = false, noSkus = true })
		g:join(101)
		g:run(1)
		t.eq(g.ctx.qa, nil)
		t.code(g:manage(101, "qa", { key = "coins", value = 1e9 }), "bad_op")
		t.eq(g:profile(101).coins < 1_000, true)
		t.code(g:manage(101, "promptSku", { key = "P01" }), "store_unavailable")
		for _, row in t.good(g:manage(101, "shopOpen")).data do
			t.eq(row.price, nil)
		end
		t.eq(receipt(g, "fake", "D01"), false, "unregistered id 0 is not a product")
		local Mock = g.rt:server("Adapters/MockCommerce")
		t.no((pcall(Mock.new, "live")))
		local Qa = g.rt:server("Services/QaService")
		t.no((pcall(Qa.new, g.ctx)))
		local ServerConfig = g.rt:server("ServerConfig")
		t.eq(ServerConfig.environment(false, 123), "live", "an unknown place is treated as live")
		t.eq(ServerConfig.environment(true, 123), "dev")
		t.eq(g.round.switches.qa, false)
		-- Robots never appear in analytics as people.
		g:run(120)
		for _, event in g.events do
			t.ok(event.userId == 0 or event.userId == 101)
		end
	end)

	t.test("practice servers keep nothing and never take a payment", function()
		local g = Game.new()
		g:join(101)
		g:run(1)
		g:profile(101).coins = 5_000
		g:leave(101)
		g:run(2)
		local saved = g.encode
		t.eq(saved, nil)
		local before = require("../harness/Runtime").encode(g.store.data["u:101"])
		local practice = Game.new({ store = g.store, private = true, job = "private", utc = g.rt:utc() })
		practice:join(101)
		practice:run(1)
		t.eq(practice:profile(101).coins >= 5_000, true, "reads the real record")
		t.good(practice:manage(101, "buySlot"))
		t.eq(receipt(practice, "P-1", "D01"), false)
		practice:run(60)
		practice:leave(101)
		practice:run(3)
		t.eq(require("../harness/Runtime").encode(g.store.data["u:101"]), before, "the saved record is untouched")
		t.eq(next(practice.boards.data), nil)
	end)

	t.test("T27 the same inputs give a payer and a free player identical play", function()
		local function play(paying)
			local g = Game.new({ seed = 5108 })
			g:join(101)
			g:join(102)
			if paying then
				for _, key in { "P01", "P02", "P03", "P04", "P05", "P06" } do
					g.commerce.owned["101:" .. g.ctx.commerce.ids[key]] = true
				end
			end
			g:run(0.5)
			if paying then
				g.ctx.commerce:refreshPasses(g:session(101))
				g:profile(101).tickets.D01 = 5
				g:profile(101).upgrades.rebirth = 10
				g:profile(101).upgrades.efficiency = 5
			end
			local trace = {}
			local script = { 0, 0 }
			g:run(150, function()
				script[1] += 1
				if g:state() == "Contest" then
					for id, x in { [101] = 3, [102] = -3 } do
						local actor = g:actor(id)
						if actor.alive and math.abs(actor.pos.X - x) + math.abs(actor.pos.Z) > 4 and script[1] % 40 == 0 then
							g:walk(id, x, 0)
						end
						if script[1] % 10 == 0 then
							g:capture(id, if script[1] % 200 < 10 then "start" else "keep")
						end
						if script[1] % 30 == 0 then
							g:attack(id, if script[1] % 60 == 0 then "weapon" else "bat", -x, 0)
						end
					end
				end
				if script[1] % 20 == 0 then
					local a, b = g:actor(101), g:actor(102)
					local machine = g.ctx.capture.machine
					table.insert(trace, string.format("%s %d %d %.3f %.3f %.3f %.3f %s %s", g:state(), a.hp, b.hp, a.pos.X, a.pos.Z, b.pos.X, b.pos.Z, tostring(machine and machine.owner), tostring(a.weapon and a.weapon.id)))
				end
			end)
			local c = g.ctx.round.counters
			table.insert(trace, c.rounds .. ":" .. c.legendaryDry .. ":" .. c.mythicDry)
			table.insert(trace, g.ctx.round.history[1].id)
			return table.concat(trace, "\n")
		end
		t.eq(play(true), play(false), "traces")
	end)
end
