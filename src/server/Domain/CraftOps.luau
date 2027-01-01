--!strict
-- Crafting, evolution, recipes and mutation research. All outcomes are certain; nothing here rolls dice.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Types = require(Shared.Types)
local Config = require(Shared.Config)
local Balance = require(Shared.Balance)
local Catalogs = require(Shared.Catalogs)
local ItemOps = require(script.Parent.ItemOps)

type Profile = Types.Profile
type Deps = ItemOps.Deps

local CraftOps = {}

-- Crafted results always fit: they use storage, or the inbox when storage is full.
local function deliver(profile: Profile, attrs: ItemOps.Attrs, deps: Deps): any
	local where, uid = ItemOps.grant(profile, attrs, deps)
	profile.collection["crafted:" .. attrs.catalogId] = true
	return { where = where, uid = uid, catalogId = attrs.catalogId, stars = attrs.stars or 1, mutation = attrs.mutation or "normal" }
end

function CraftOps.direct(profile: Profile, catalogId: string?, deps: Deps): (boolean, string?, any)
	local price = if catalogId then Balance.directPrice(catalogId) else nil
	if not catalogId or not price then
		return false, "not_craftable", nil
	end
	if ItemOps.inboxBlocked(profile) then
		return false, "inbox_crowded", nil
	end
	if profile.coins < price then
		return false, "not_enough_coins", nil
	end
	profile.coins -= price
	local made = deliver(profile, { catalogId = catalogId, source = "direct", bound = true, noDust = true }, deps)
	made.cost = price
	return true, nil, made
end

function CraftOps.fromShards(profile: Profile, catalogId: string?, deps: Deps): (boolean, string?, any)
	local cost = if catalogId then Balance.shardCost(catalogId) else nil
	if not catalogId or not cost then
		return false, "not_craftable", nil
	end
	if ItemOps.inboxBlocked(profile) then
		return false, "inbox_crowded", nil
	end
	local have = profile.shards[catalogId] or 0
	if have < cost then
		return false, "not_enough_shards", nil
	end
	local left = have - cost
	profile.shards[catalogId] = if left > 0 then left else nil :: any
	local made = deliver(profile, { catalogId = catalogId, source = "shards", bound = true }, deps)
	made.cost = cost
	return true, nil, made
end

-- `uids` may hold several groups of three in a row for a bulk evolution.
function CraftOps.evolve(profile: Profile, uids: { string }?, deps: Deps): (boolean, string?, any)
	local items, reason = ItemOps.spendList(profile, uids)
	if not items then
		return false, reason, nil
	end
	if #items % 3 ~= 0 then
		return false, "need_three", nil
	end
	if ItemOps.inboxBlocked(profile) then
		return false, "inbox_crowded", nil
	end
	for group = 1, #items, 3 do
		local first = items[group]
		if first.stars >= Config.Economy.MaxStars then
			return false, "max_stars", nil
		end
		for offset = 1, 2 do
			local other = items[group + offset]
			if other.catalogId ~= first.catalogId or other.stars ~= first.stars then
				return false, "mismatched", nil
			end
		end
	end
	local results = {}
	for group = 1, #items, 3 do
		local trio = { items[group], items[group + 1], items[group + 2] }
		local mutation, bound, noDust = Balance.evolveResult(trio :: any)
		for _, item in trio do
			profile.inventory[item.uid] = nil
		end
		table.insert(
			results,
			deliver(profile, {
				catalogId = trio[1].catalogId,
				stars = trio[1].stars + 1,
				mutation = mutation,
				source = "evolve",
				bound = bound,
				noDust = noDust,
			}, deps)
		)
	end
	return true, nil, { results = results, consumed = #items }
end

function CraftOps.recipe(profile: Profile, recipeId: string?, uids: { string }?, deps: Deps): (boolean, string?, any)
	local recipe = if recipeId then Catalogs.recipe(recipeId) else nil
	if not recipe then
		return false, "not_craftable", nil
	end
	local items, reason = ItemOps.spendList(profile, uids)
	if not items then
		return false, reason, nil
	end
	if #items ~= #recipe.materials then
		return false, "wrong_materials", nil
	end
	if ItemOps.inboxBlocked(profile) then
		return false, "inbox_crowded", nil
	end
	local need = table.clone(recipe.materials)
	local noDust = false
	for _, item in items do
		if item.stars ~= 1 then
			return false, "only_one_star", nil
		end
		local index = table.find(need, item.catalogId)
		if not index then
			return false, "wrong_materials", nil
		end
		table.remove(need, index)
		noDust = noDust or item.noDust == true
	end
	for _, item in items do
		profile.inventory[item.uid] = nil
	end
	local made = deliver(profile, { catalogId = recipe.id, source = "recipe", bound = true, noDust = noDust }, deps)
	made.consumed = #items
	return true, nil, made
end

function CraftOps.mutate(profile: Profile, uid: string?, target: string?): (boolean, string?, any)
	local item = if uid then profile.inventory[uid] else nil
	local mutation = if target then Catalogs.mutation(target) else nil
	if not item or not mutation then
		return false, "item_missing", nil
	end
	if item.tradeHold then
		return false, "item_held", nil
	end
	local current = Catalogs.mutation(item.mutation) :: Types.Mutation
	if mutation.rank <= current.rank then
		return false, "only_higher", nil
	end
	if profile.dust < mutation.researchCost then
		return false, "not_enough_dust", nil
	end
	profile.dust -= mutation.researchCost
	item.mutation = mutation.id
	ItemOps.discover(profile, item)
	return true, nil, { uid = item.uid, mutation = mutation.id, cost = mutation.researchCost }
end

return CraftOps
