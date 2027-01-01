--!strict
-- Recipe lookups used by both the craft screen and the server validator.

local Types = require(script.Parent.Types)
local Catalogs = require(script.Parent.Catalogs)

local Recipes = {}

Recipes.List = Catalogs.Recipes

-- Recipes that consume the given producer.
function Recipes.using(catalogId: string): { Types.Recipe }
	local found = {}
	for _, recipe in Catalogs.Recipes do
		if table.find(recipe.materials, catalogId) then
			table.insert(found, recipe)
		end
	end
	return found
end

-- Picks one usable one-star item for each material. `usable` filters placed, held and favourite items.
function Recipes.pick(
	recipe: Types.Recipe,
	inventory: { [string]: Types.Item },
	usable: (Types.Item) -> boolean
): ({ string }, { [string]: number })
	local have: { [string]: number } = {}
	local chosen: { [string]: Types.Item } = {}
	for _, item in inventory do
		if item.stars == 1 and table.find(recipe.materials, item.catalogId) and usable(item) then
			have[item.catalogId] = (have[item.catalogId] or 0) + 1
			local best = chosen[item.catalogId]
			local rank = (Catalogs.mutation(item.mutation) :: Types.Mutation).rank
			-- The mutation disappears, so spend the plainest copy first.
			if not best or rank < (Catalogs.mutation(best.mutation) :: Types.Mutation).rank then
				chosen[item.catalogId] = item
			end
		end
	end
	local uids = {}
	for _, id in recipe.materials do
		if chosen[id] then
			table.insert(uids, chosen[id].uid)
		end
	end
	return uids, have
end

return Recipes
