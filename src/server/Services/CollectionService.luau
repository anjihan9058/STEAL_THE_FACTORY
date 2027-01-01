--!strict
-- Factory growth, rebirth and appearance as player requests.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Types = require(Shared.Types)
local GrowthOps = require(script.Parent.Parent.Domain.GrowthOps)
local InventoryService = require(script.Parent.InventoryService)
local ProfileStore = require(script.Parent.Parent.Persistence.ProfileStore)

type Session = ProfileStore.Session

local CollectionService = {}
CollectionService.__index = CollectionService

function CollectionService.new(ctx: any)
	return setmetatable({ ctx = ctx }, CollectionService)
end

local Handlers = InventoryService.Handlers

local function buy(self: any, session: Session, category: string, change: (Types.Profile) -> (boolean, string?, any)): (boolean, string?, any)
	local ok, code, data = self.ctx.sessions:transact(session, change)
	if not ok then
		return false, code, nil
	end
	if data and data.cost then
		self.ctx.analytics:economy(session.userId, "sink", "coins", data.cost, category, session.profile.coins)
	end
	self.ctx.plots:publishUser(session.userId)
	self.ctx.sessions:saveSoon(session)
	return true, nil, data
end

Handlers.buySlot = function(self: any, session: Session, _p: any): (boolean, string?, any)
	return buy(self, session, "slot", GrowthOps.buySlot)
end

Handlers.buyEfficiency = function(self: any, session: Session, _p: any): (boolean, string?, any)
	return buy(self, session, "efficiency", GrowthOps.buyEfficiency)
end

Handlers.buyStorage = function(self: any, session: Session, _p: any): (boolean, string?, any)
	return buy(self, session, "storage", GrowthOps.buyStorage)
end

Handlers.rebirth = function(self: any, session: Session, _p: any): (boolean, string?, any)
	return buy(self, session, "rebirth", GrowthOps.rebirth)
end

Handlers.buyCosmetic = function(self: any, session: Session, p: any): (boolean, string?, any)
	return buy(self, session, "appearance", function(profile: Types.Profile)
		return GrowthOps.buyCosmetic(profile, p.key)
	end)
end

Handlers.equip = function(self: any, session: Session, p: any): (boolean, string?, any)
	local ok, code, data = self.ctx.sessions:transact(session, function(profile: Types.Profile)
		return GrowthOps.equip(profile, p.key)
	end)
	if ok then
		self.ctx.plots:publishUser(session.userId)
	end
	return ok, code, data
end

return CollectionService
