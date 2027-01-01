--!strict
-- Crafting, evolution, recipes, mutation research, shards and recipes as player requests.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Types = require(Shared.Types)
local Catalogs = require(Shared.Catalogs)
local CraftOps = require(script.Parent.Parent.Domain.CraftOps)
local GrowthOps = require(script.Parent.Parent.Domain.GrowthOps)
local InventoryService = require(script.Parent.InventoryService)
local ProfileStore = require(script.Parent.Parent.Persistence.ProfileStore)

type Session = ProfileStore.Session

local ResearchService = {}
ResearchService.__index = ResearchService

function ResearchService.new(ctx: any)
	return setmetatable({ ctx = ctx }, ResearchService)
end

local Handlers = InventoryService.Handlers

local function craft(
	self: any,
	session: Session,
	p: any,
	change: (Types.Profile) -> (boolean, string?, any),
	sink: string?,
	category: string
): (boolean, string?, any)
	if not self:spendGuard(session, p) then
		return false, "stale", nil
	end
	local ok, code, data = self.ctx.sessions:transact(session, change)
	if not ok then
		return false, code, nil
	end
	local results = if data.results then data.results else { data }
	for _, made in results do
		if made.catalogId then
			self.ctx.analytics:log(session.userId, "crafted", { catalogId = made.catalogId, source = category })
			self.ctx.hooks.discovered(session.userId, made.catalogId)
		end
	end
	if sink and data.cost then
		local balance = if sink == "coins" then session.profile.coins elseif sink == "dust" then session.profile.dust else 0
		self.ctx.analytics:economy(session.userId, "sink", sink, data.cost, category, balance)
	end
	self.ctx.season:noteUnique(session)
	-- Anything that destroys items is saved straight away.
	self.ctx.sessions:saveSoon(session)
	return true, nil, data
end

Handlers.directCraft = function(self: any, session: Session, p: any): (boolean, string?, any)
	return craft(self, session, p, function(profile: Types.Profile)
		return CraftOps.direct(profile, p.recipeId, self:deps())
	end, "coins", "direct_craft")
end

Handlers.shardCraft = function(self: any, session: Session, p: any): (boolean, string?, any)
	return craft(self, session, p, function(profile: Types.Profile)
		return CraftOps.fromShards(profile, p.recipeId, self:deps())
	end, "shards", "shard_craft")
end

Handlers.evolve = function(self: any, session: Session, p: any): (boolean, string?, any)
	return craft(self, session, p, function(profile: Types.Profile)
		return CraftOps.evolve(profile, p.uidList, self:deps())
	end, nil, "evolve")
end

Handlers.recipeCraft = function(self: any, session: Session, p: any): (boolean, string?, any)
	local ok, code, data = craft(self, session, p, function(profile: Types.Profile)
		return CraftOps.recipe(profile, p.recipeId, p.uidList, self:deps())
	end, nil, "recipe")
	if ok then
		local seat = self.ctx.plots:seatOf(session.userId)
		self.ctx.net:present("specialMade", { seat = if seat then seat.index else 0, id = p.recipeId })
	end
	return ok, code, data
end

Handlers.mutate = function(self: any, session: Session, p: any): (boolean, string?, any)
	local ok, code, data = craft(self, session, p, function(profile: Types.Profile)
		return CraftOps.mutate(profile, if p.uidList then p.uidList[1] else nil, p.key)
	end, "dust", "mutation")
	if ok then
		self.ctx.plots:publishUser(session.userId)
	end
	return ok, code, data
end

Handlers.buyShards = function(self: any, session: Session, p: any): (boolean, string?, any)
	return craft(self, session, p, function(profile: Types.Profile)
		local ok, code, data = GrowthOps.buyShards(profile, p.recipeId, p.amount or 1, self.ctx.clock.utc())
		if data then
			data.catalogId = nil
		end
		return ok, code, data
	end, "dust", "shard_shop")
end

ResearchService.Catalogs = Catalogs

return ResearchService
