-- T11, T12, T13, T14: income, offline pay, crafting, evolution, recipes and a full storage room.
local Runtime = require("../harness/Runtime")

return function(t)
	local rt = Runtime.new()
	local Balance = rt:shared("Balance")
	local Config = rt:shared("Config")
	local Catalogs = rt:shared("Catalogs")
	local ItemOps = rt:server("Domain/ItemOps")
	local CraftOps = rt:server("Domain/CraftOps")
	local GrowthOps = rt:server("Domain/GrowthOps")
	local ProfileSchema = rt:server("Persistence/ProfileSchema")
	local EconomyService = rt:server("Services/EconomyService")
	local MemoryStore = rt:server("Persistence/MemoryStore")

	local serial = 0
	local deps = {
		uid = function()
			serial += 1
			return "u" .. serial
		end,
		utc = 1_800_000_000,
	}
	local function fresh()
		return ProfileSchema.fresh(1, deps.utc, deps.uid)
	end
	local function give(profile, catalogId, attrs)
		attrs = table.clone(attrs or {})
		attrs.catalogId = catalogId
		attrs.source = attrs.source or "central"
		local item = ItemOps.make(attrs, deps)
		profile.inventory[item.uid] = item
		ItemOps.discover(profile, item)
		return item
	end
	local function same(a, b)
		return Runtime.encode(a) == Runtime.encode(b)
	end
	local function snapshot(profile)
		local copy = rt:shared("Table").deepCopy(profile)
		return copy
	end
	local function equal(a, b)
		if type(a) ~= type(b) then
			return false
		end
		if type(a) ~= "table" then
			return a == b
		end
		for key, value in a do
			if not equal(value, b[key]) then
				return false
			end
		end
		for key in b do
			if a[key] == nil then
				return false
			end
		end
		return true
	end

	t.test("document income example: 22, then 36, then 43.2 per second", function()
		local profile = fresh()
		local beaver = give(profile, "F02")
		t.ok(ItemOps.place(profile, beaver.uid, 2))
		t.eq(Balance.placedRateMilli(profile), 22_000)
		Balance.addMilli(profile, Balance.accruedMilli(22_000, 60_000))
		t.eq(profile.coins, 1_820)
		local ok, _, made = CraftOps.direct(profile, "F03", deps)
		t.ok(ok)
		t.eq(profile.coins, 1_820 - 840)
		t.ok(ItemOps.place(profile, made.uid, 3))
		t.eq(Balance.placedRateMilli(profile), 36_000)
		profile.upgrades.efficiency = 1
		profile.upgrades.rebirth = 2
		t.eq(Balance.placedRateMilli(profile), 43_200)
	end)

	t.test("star and mutation multipliers", function()
		t.eq(Balance.itemRateMilli("F01", 1, "normal"), 10_000)
		t.eq(Balance.itemRateMilli("F01", 2, "normal"), 33_000)
		t.eq(Balance.itemRateMilli("F01", 5, "normal"), 1_190_000)
		t.eq(Balance.itemRateMilli("F60", 5, "glitch"), 850 * 1_190 * 225)
		t.eq(Balance.itemRateMilli("F01", 1, "gold"), 11_500)
	end)

	t.test("the coin cap is exact and never overflows", function()
		local profile = fresh()
		profile.coins = Config.Economy.CoinCap - 1
		profile.coinsMilli = 999
		local added, capped = Balance.addMilli(profile, 5_000)
		t.eq(added, 1)
		t.ok(capped)
		t.eq(profile.coins, 10_000_000_000_000)
		t.eq(profile.coinsMilli, 0)
		local twelve = 0
		for _ = 1, 12 do
			twelve += Balance.itemRateMilli("X07", 5, "glitch")
		end
		t.ok(Balance.accruedMilli(twelve * 2, 3_600_000) < 2 ^ 53, "an hour of the best factory stays exact")
	end)

	t.test("T12 offline: 8 h, 20 h, clock going backwards, and an instant return", function()
		local profile = fresh()
		profile.coins = 0
		profile.offlineRateMilli = 1_000_000
		local base = profile.lastSettledUtc
		local paid = EconomyService.payOffline(nil, profile, base + 8 * 3_600)
		t.eq(paid, 2_880_000)
		profile.offlineRateMilli = 1_000_000
		t.eq(EconomyService.payOffline(nil, profile, base + 8 * 3_600), 0, "same moment pays nothing")
		profile.offlineRateMilli = 1_000_000
		t.eq(EconomyService.payOffline(nil, profile, base + 28 * 3_600), 2_880_000, "twenty hours is capped")
		profile.offlineRateMilli = 1_000_000
		local settled = profile.lastSettledUtc
		t.eq(EconomyService.payOffline(nil, profile, base), 0, "backwards pays nothing")
		t.eq(profile.lastSettledUtc, settled, "the mark never moves back")
	end)

	t.test("T13 refused requests leave the profile untouched", function()
		local profile = fresh()
		local a, b, c = give(profile, "F21"), give(profile, "F21"), give(profile, "F21")
		local other = give(profile, "F22")
		local placed = give(profile, "F21")
		ItemOps.place(profile, placed.uid, 2)
		local locked = give(profile, "F21")
		locked.favorite = true
		local held = give(profile, "F21")
		held.tradeHold = "x"
		local before = snapshot(profile)
		for name, uids in {
			duplicate = { a.uid, a.uid, b.uid },
			two = { a.uid, b.uid },
			mixed = { a.uid, b.uid, other.uid },
			placed = { a.uid, b.uid, placed.uid },
			favourite = { a.uid, b.uid, locked.uid },
			held = { a.uid, b.uid, held.uid },
			unknown = { a.uid, b.uid, "nope" },
			empty = {},
		} do
			t.no((CraftOps.evolve(profile, uids, deps)), name)
			t.ok(equal(profile, before), name .. " changed the profile")
		end
		t.no((CraftOps.recipe(profile, "X06", { a.uid, b.uid, c.uid }, deps)))
		t.no((CraftOps.recipe(profile, "X99", { a.uid, b.uid, c.uid }, deps)))
		t.no((ItemOps.recycle(profile, { placed.uid })))
		t.no((ItemOps.recycle(profile, { locked.uid })))
		t.no((CraftOps.direct(profile, "F21", deps)))
		t.no((CraftOps.mutate(profile, a.uid, "gold")), "no dust")
		t.ok(equal(profile, before), "still unchanged")
	end)

	t.test("T13 three become one: best mutation, bound if any is bound, up to five stars", function()
		local profile = fresh()
		local a = give(profile, "F21", { mutation = "gold" })
		local b = give(profile, "F21", { mutation = "ice", bound = true })
		local c = give(profile, "F21")
		local ok, _, data = CraftOps.evolve(profile, { a.uid, b.uid, c.uid }, deps)
		t.ok(ok)
		local made = profile.inventory[data.results[1].uid]
		t.eq(made.stars, 2)
		t.eq(made.mutation, "ice")
		t.eq(made.bound, true)
		t.eq(profile.inventory[a.uid], nil)
		local five = {}
		for _ = 1, 3 do
			table.insert(five, give(profile, "F21", { stars = 5 }).uid)
		end
		local good, reason = CraftOps.evolve(profile, five, deps)
		t.no(good)
		t.eq(reason, "max_stars")
		-- Eighty-one base copies make one five-star producer.
		local pile = {}
		for _ = 1, 81 do
			table.insert(pile, give(profile, "F22").uid)
		end
		profile.upgrades.storage = 8
		for _ = 1, 4 do
			local nextPile = {}
			for index = 1, #pile, 3 do
				local _, _, step = CraftOps.evolve(profile, { pile[index], pile[index + 1], pile[index + 2] }, deps)
				table.insert(nextPile, step.results[1].uid)
			end
			pile = nextPile
		end
		t.eq(#pile, 1)
		t.eq(profile.inventory[pile[1]].stars, 5)
	end)

	t.test("T13 every recipe works with exactly its three one-star parts", function()
		for _, recipe in Catalogs.Recipes do
			local profile = fresh()
			local uids = {}
			for _, id in recipe.materials do
				table.insert(uids, give(profile, id, { mutation = "gold" }).uid)
			end
			local extra = give(profile, recipe.materials[1], { stars = 2 })
			local bad = { extra.uid, uids[2], uids[3] }
			local ok, reason = CraftOps.recipe(profile, recipe.id, bad, deps)
			t.no(ok)
			t.eq(reason, "only_one_star")
			local good, _, made = CraftOps.recipe(profile, recipe.id, uids, deps)
			t.ok(good, recipe.id)
			local item = profile.inventory[made.uid]
			t.eq(item.catalogId, recipe.id)
			t.eq(item.mutation, "normal")
			t.eq(item.bound, true)
			for _, uid in uids do
				t.eq(profile.inventory[uid], nil)
			end
		end
		t.eq(Catalogs.mustProducer("X06").baseCps, 230)
	end)

	t.test("mutation research is certain, only upward, at full price", function()
		local profile = fresh()
		local item = give(profile, "F21")
		profile.dust = 1_000
		t.ok((CraftOps.mutate(profile, item.uid, "gold")))
		t.eq(profile.dust, 970)
		t.ok((CraftOps.mutate(profile, item.uid, "lava")))
		t.eq(profile.dust, 830)
		local ok, reason = CraftOps.mutate(profile, item.uid, "diamond")
		t.no(ok)
		t.eq(reason, "only_higher")
		t.eq(profile.dust, 830)
	end)

	t.test("recycling pays by tier and never for starter, practice or direct items", function()
		local profile = fresh()
		for tier, dust in Config.Economy.RecycleDust do
			local producer = Catalogs.tier(tier)[1]
			local before = profile.dust
			local item = give(profile, producer.id, { stars = 3, mutation = "glitch" })
			t.ok((ItemOps.recycle(profile, { item.uid })))
			t.eq(profile.dust - before, dust, tier)
		end
		local before = profile.dust
		profile.coins = 5_000
		local _, _, made = CraftOps.direct(profile, "F01", deps)
		t.ok((ItemOps.recycle(profile, { made.uid })))
		t.eq(profile.dust, before)
	end)

	t.test("the last producer can never be lost", function()
		local profile = fresh()
		local only = next(profile.inventory)
		t.no((ItemOps.unplace(profile, 1)))
		profile.slots = {}
		t.no((ItemOps.recycle(profile, { only })))
	end)

	t.test("T11 replacing in full slots with a full storage is one swap", function()
		local profile = fresh()
		for slot = 2, 5 do
			ItemOps.place(profile, give(profile, "F02").uid, slot)
		end
		local better
		for _ = 1, 20 do
			better = give(profile, "F21")
		end
		t.eq(ItemOps.storedCount(profile), 20)
		local old = profile.slots["3"]
		t.ok((ItemOps.place(profile, better.uid, 3)))
		t.eq(profile.slots["3"], better.uid)
		t.ok(profile.inventory[old], "old item returned to storage")
		t.eq(ItemOps.storedCount(profile), 20)
	end)

	t.test("T14 a full storage sends everything to the unlimited inbox", function()
		local profile = fresh()
		for _ = 1, 20 do
			give(profile, "F02")
		end
		for _ = 1, 60 do
			t.eq((ItemOps.grant(profile, { catalogId = "F57", source = "central" }, deps)), "inbox")
		end
		t.eq(#profile.inbox, 1, "identical items share one bundle")
		t.eq(profile.inbox[1].count, 60)
		local ok, reason = ItemOps.claimInbox(profile, profile.inbox[1].id, 1, deps)
		t.no(ok)
		t.eq(reason, "storage_full")
		profile.upgrades.storage = 1
		local good, _, took = ItemOps.claimInbox(profile, profile.inbox[1].id, 60, deps)
		t.ok(good)
		t.eq(took, 10)
		t.eq(profile.inbox[1].count, 50)
	end)

	t.test("150 inbox bundles pause crafting but never rewards", function()
		local profile = fresh()
		profile.coins = 1e6
		for index = 1, 150 do
			table.insert(profile.inbox, { id = "b" .. index, catalogId = "F21", stars = 1, mutation = "normal", source = "s" .. index, bound = false, count = 1, createdAt = 0 })
		end
		local ok, reason = CraftOps.direct(profile, "F01", deps)
		t.no(ok)
		t.eq(reason, "inbox_crowded")
		for _ = 1, 30 do
			ItemOps.grant(profile, { catalogId = "F30", source = "central" }, deps)
		end
		t.eq(ItemOps.owned(profile).F30, 30)
	end)

	t.test("rebirth spends only the shown coins and keeps the factory", function()
		local profile = fresh()
		for index = 1, 9 do
			ItemOps.discover(profile, { catalogId = Catalogs.Producers[index + 1].id, stars = 1, mutation = "normal" })
		end
		profile.coins = 1_500_000
		profile.upgrades.efficiency = 3
		profile.upgrades.slots = 9
		local ok = GrowthOps.rebirth(profile)
		t.ok(ok)
		t.eq(profile.coins, 500_000)
		t.eq(profile.upgrades.efficiency, 3)
		t.eq(profile.upgrades.slots, 9)
		t.ok(profile.cosmetics.rebirth_1)
		local again, reason = GrowthOps.rebirth(profile)
		t.no(again)
		t.eq(reason, "need_collection")
	end)

	t.test("shard shop: ten a day for the whole account", function()
		local profile = fresh()
		profile.dust = 10_000
		t.ok((GrowthOps.buyShards(profile, "F43", 6, deps.utc)))
		t.eq(profile.dust, 10_000 - 180)
		local ok, reason = GrowthOps.buyShards(profile, "F21", 5, deps.utc)
		t.no(ok)
		t.eq(reason, "daily_limit")
		t.ok((GrowthOps.buyShards(profile, "F21", 4, deps.utc)))
		t.ok((GrowthOps.buyShards(profile, "F21", 10, deps.utc + 86_400)))
		t.no((GrowthOps.buyShards(profile, "X01", 1, deps.utc + 2 * 86_400)), "no special shards")
	end)

	t.test("every saved profile shape is storable", function()
		local profile = fresh()
		profile.legendaryWins = { 1, 2 }
		MemoryStore.assertStorable(profile, "profile", 0)
		t.ok(same(profile, profile))
	end)
end
