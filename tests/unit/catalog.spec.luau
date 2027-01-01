-- T10: content tables, published odds, prices and money formats.
local Runtime = require("../harness/Runtime")

return function(t)
	local rt = Runtime.new()
	local Config = rt:shared("Config")
	local Catalogs = rt:shared("Catalogs")
	local Balance = rt:shared("Balance")
	local Format = rt:shared("Format")
	local Rng = rt:shared("Rng")
	local PrizeRules = rt:server("Domain/PrizeRules")
	local Weapons = rt:shared("Catalogs/Weapons")

	t.test("T10 sixty producers, seven specials, unique ids, names and products", function()
		local ids, names, products, counts = {}, {}, {}, {}
		for _, producer in Catalogs.Producers do
			t.no(ids[producer.id], producer.id .. " duplicate id")
			t.no(names[producer.nameKo] or names[producer.nameEn], producer.id .. " duplicate name")
			ids[producer.id], names[producer.nameKo], names[producer.nameEn] = true, true, true
			t.no(products[producer.productKo], producer.id .. " duplicate product " .. producer.productKo)
			products[producer.productKo] = true
			counts[producer.tier] = (counts[producer.tier] or 0) + 1
			t.ok(producer.baseCps > 0 and Config.Arena.Families[producer.family], producer.id .. " numbers")
		end
		for tier, count in { common = 10, uncommon = 10, rare = 12, epic = 10, legendary = 9, mythic = 6, secret = 3, special = 7 } do
			t.eq(counts[tier], count, tier)
		end
		for _, recipe in Catalogs.Recipes do
			t.ok(ids[recipe.id], "recipe result")
			t.eq(#recipe.materials, 3, recipe.id .. " materials")
			for _, id in recipe.materials do
				t.ok(ids[id], recipe.id .. " needs unknown " .. id)
			end
		end
	end)

	t.test("T10 every published table adds up to exactly 10000 and mutations to 1000", function()
		for _, name in { "central", "economy", "first", "legendaryPity", "mythicPity" } do
			local sum = 0
			for _, weight in Config.Odds[name] do
				sum += weight
			end
			t.eq(sum, 10_000, name)
			local percent = 0
			for _, producer in Catalogs.Producers do
				percent += Balance.producerPercent(name, producer.id)
			end
			t.near(percent, 100, 1e-9, name .. " per producer")
		end
		for _, rainbow in { false, true } do
			local sum = 0
			for _, row in Balance.mutationWeights(rainbow) do
				sum += row.weight
			end
			t.eq(sum, 1_000, "mutations")
		end
		for _, row in Balance.mutationWeights(true) do
			if row.id == "rainbow" then
				t.eq(row.weight, 997, "rainbow event share")
			end
		end
		t.near(Balance.producerPercent("central", "F57"), 3.5 / 6, 1e-9, "F57")
		t.near(Balance.producerPercent("central", "F60"), 0.5 / 3, 1e-9, "F60")
	end)

	t.test("T10 draws follow the table and both waiting limits", function()
		local rng = Rng.new(5108)
		local counters = { rounds = 0, legendaryDry = 0, mythicDry = 0 }
		local seen = {}
		local dryHigh, dryTop = 0, 0
		for index = 1, 60_000 do
			local prize, name = PrizeRules.regular(counters, rng, false)
			if index <= 2 then
				t.eq(name, "first", "opening table")
				t.ok(prize.tier == "rare" or prize.tier == "epic", "opening tier")
			else
				local high = prize.tier == "legendary" or prize.tier == "mythic" or prize.tier == "secret"
				local top = prize.tier == "mythic" or prize.tier == "secret"
				if dryTop >= 24 then
					t.eq(name, "mythicPity", "mythic limit")
					t.ok(top, "mythic limit result")
				elseif dryHigh >= 6 then
					t.eq(name, "legendaryPity", "legendary limit")
					t.ok(high, "legendary limit result")
				else
					t.eq(name, "central", "normal table")
				end
				dryHigh = if high then 0 else dryHigh + 1
				dryTop = if top then 0 else dryTop + 1
			end
			seen[prize.catalogId] = true
		end
		for _, producer in Catalogs.Producers do
			local central = producer.tier ~= "common" and producer.tier ~= "uncommon" and producer.tier ~= "special"
			t.eq(seen[producer.id] == true, central, producer.id .. " reachable from the centre")
		end
		local share = {}
		for _ = 1, 100_000 do
			local tier = PrizeRules.tier("central", rng)
			share[tier] = (share[tier] or 0) + 1
		end
		t.near(share.rare / 1_000, 55, 1, "rare share")
		t.near(share.epic / 1_000, 29, 1, "epic share")
		t.near(share.legendary / 1_000, 12, 0.6, "legendary share")
		t.near(share.mythic / 1_000, 3.5, 0.4, "mythic share")
		t.near(share.secret / 1_000, 0.5, 0.15, "secret share")
	end)

	t.test("weapon table: twenty weapons, tier sizes and lottery shares", function()
		t.eq(#Weapons.List, 21, "bat plus twenty")
		t.eq(#Catalogs.weaponTier("common"), 5, "common")
		t.eq(#Catalogs.weaponTier("special"), 8, "special")
		t.eq(#Catalogs.weaponTier("ultra"), 7, "ultra")
		t.eq(Config.Combat.WeaponOdds.common + Config.Combat.WeaponOdds.special + Config.Combat.WeaponOdds.ultra, 100, "odds")
	end)

	t.test("price tables match the document", function()
		t.eq(Balance.slotPrice(6), 300)
		t.eq(Balance.slotPrice(12), 8_000_000)
		t.eq(Balance.slotPrice(13), nil)
		t.eq(Balance.storagePrice(1), 2_000)
		t.eq(Balance.storagePrice(8), 2_000 * 3 ^ 7)
		t.eq(Balance.storagePrice(9), nil)
		t.eq(Balance.directPrice("F01"), 600)
		t.eq(Balance.directPrice("F03"), 840)
		t.eq(Balance.directPrice("F21"), nil, "rare cannot be bought")
		local unique, coins = Balance.rebirthNeed(1)
		t.eq(unique, 10)
		t.eq(coins, 1_000_000)
		unique, coins = Balance.rebirthNeed(10)
		t.eq(unique, 46)
		t.eq(coins, 512_000_000)
		for need, stage in { [1] = 1, [3] = 1, [4] = 2, [8] = 3, [15] = 4, [25] = 5, [40] = 6, [55] = 7, [66] = 7, [67] = 8 } do
			t.eq(Balance.stageFor(need), stage, "stage for " .. need)
		end
		t.eq(Balance.overflowShards("F43"), 10, "legendary overflow")
		t.eq(Balance.overflowShards("F58"), 20, "secret overflow")
	end)

	t.test("money text rounds down in both languages", function()
		t.eq(Format.short(1_234, "en"), "1,234")
		t.eq(Format.short(12_999, "en"), "12.99K")
		t.eq(Format.short(1_999_999, "en"), "1.99M")
		t.eq(Format.short(99_999, "ko"), "99,999")
		t.eq(Format.short(1_239_999, "ko"), "123만")
		t.eq(Format.short(150_000_000, "ko"), "1.5억")
		t.eq(Format.short(10_000_000_000_000, "ko"), "10조")
		t.eq(Format.short(10_000_000_000_000, "en"), "10T")
	end)

	t.test("the same seed gives the same draws", function()
		local a, b, c = Rng.new(5108), Rng.new(5108), Rng.new(7)
		local same, other = true, false
		for _ = 1, 500 do
			local x = a:int(1, 1_000_000)
			same = same and x == b:int(1, 1_000_000)
			other = other or x ~= c:int(1, 1_000_000)
		end
		t.ok(same, "repeatable")
		t.ok(other, "seed matters")
	end)
end
