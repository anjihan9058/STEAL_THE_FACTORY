--!strict
-- Eight seats. People always come first; every change of occupant raises the seat's generation.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalogs = require(Shared.Catalogs)
local Balance = require(Shared.Balance)
local Actor = require(script.Parent.Parent.Actors.Actor)
local GrowthOps = require(script.Parent.Parent.Domain.GrowthOps)

export type Seat = {
	index: number,
	kind: "empty" | "human" | "bot",
	generation: number,
	userId: number?,
	actorId: string?,
	botAt: number?,
	demo: { { c: string, s: number, m: string } },
}

local PlotService = {}
PlotService.__index = PlotService

function PlotService.new(ctx: any)
	local seats: { Seat } = {}
	for index = 1, Config.Session.Seats do
		table.insert(seats, { index = index, kind = "empty" :: any, generation = 0, userId = nil, actorId = nil, botAt = nil, demo = {} })
	end
	return setmetatable({ ctx = ctx, seats = seats, byUser = {} :: { [number]: number } }, PlotService)
end

function PlotService.humans(self: any): number
	local count = 0
	for _, seat in self.seats do
		if seat.kind == "human" then
			count += 1
		end
	end
	return count
end

function PlotService.readyHumans(self: any): number
	local count = 0
	for _, actor in self.ctx.actors do
		if actor.kind == "human" and actor.ready then
			count += 1
		end
	end
	return count
end

function PlotService.seatOf(self: any, userId: number): Seat?
	local index = self.byUser[userId]
	return if index then self.seats[index] else nil
end

-- Empty seats first, then robots: factory demo, auxiliary, central, and the lever owner last.
local function chooseSeat(self: any): Seat?
	local best: Seat? = nil
	local bestRank = math.huge
	for _, seat in self.seats do
		local rank = math.huge
		if seat.kind == "empty" then
			rank = 0
		elseif seat.kind == "bot" and seat.actorId then
			if self.ctx.capture:isOwner(seat.actorId) then
				rank = 4
			else
				local role = self.ctx.bots:roleOf(seat.actorId)
				rank = if role == "factory" then 1 elseif role == "aux" then 2 else 3
			end
		end
		if rank < bestRank then
			best = seat
			bestRank = rank
		end
	end
	return best
end

function PlotService.seatHuman(self: any, userId: number, name: string): any
	assert(self.byUser[userId] == nil, "player already has a seat")
	local seat = chooseSeat(self)
	if not seat then
		return nil
	end
	if seat.kind == "bot" then
		self.ctx.bots:retire(seat, "replaced")
	end
	seat.generation += 1
	seat.kind = "human"
	seat.userId = userId
	seat.botAt = nil
	seat.demo = {}
	self.byUser[userId] = seat.index
	local actor = Actor.new(Actor.humanId(userId), "human", seat.index, seat.generation, name, userId)
	seat.actorId = actor.actorId
	self.ctx.actors[actor.actorId] = actor
	self.ctx.bots:rebalance()
	self:publish(seat)
	return actor
end

function PlotService.vacate(self: any, userId: number, now: number)
	local seat = self:seatOf(userId)
	self.byUser[userId] = nil
	if not seat then
		return
	end
	if seat.actorId then
		self.ctx.actors[seat.actorId] = nil
	end
	seat.generation += 1
	seat.kind = "empty"
	seat.userId = nil
	seat.actorId = nil
	seat.demo = {}
	seat.botAt = if self:humans() > 0 then now + Config.Session.BotReplaceDelayMs else nil
	self.ctx.bots:rebalance()
	self:publish(seat)
end

function PlotService.seatBot(self: any, seat: Seat, actor: any, demo: { any })
	seat.generation = actor.generation
	seat.kind = "bot"
	seat.actorId = actor.actorId
	seat.botAt = nil
	seat.demo = demo
	self.ctx.actors[actor.actorId] = actor
	self:publish(seat)
end

function PlotService.clearBot(self: any, seat: Seat)
	if seat.actorId then
		self.ctx.actors[seat.actorId] = nil
	end
	seat.generation += 1
	seat.kind = "empty"
	seat.actorId = nil
	seat.demo = {}
	self:publish(seat)
end

-- The public face of one plot. Contains nothing private.
function PlotService.display(self: any, seat: Seat): { [string]: any }
	local data = Catalogs.Seats[seat.index]
	local view: { [string]: any } = {
		seat = seat.index,
		kind = seat.kind,
		generation = seat.generation,
		userId = seat.userId or 0,
		name = "",
		slots = {},
		slotCount = Config.Economy.StartSlots,
		cosmetics = Catalogs.Cosmetics.Defaults,
		crown = self.ctx.crowns:level(seat.userId),
		rebirth = 0,
		unique = 0,
		emblem = data.emblem,
	}
	local actor = if seat.actorId then self.ctx.actors[seat.actorId] else nil
	if actor then
		view.name = actor.name
	end
	if seat.kind == "bot" then
		for index, item in seat.demo do
			view.slots[tostring(index)] = item
		end
	elseif seat.userId then
		local session = self.ctx.sessions:get(seat.userId)
		if session then
			local profile = session.profile
			view.slotCount = Balance.slotCount(profile)
			view.cosmetics = GrowthOps.visibleCosmetics(profile)
			view.rebirth = profile.upgrades.rebirth or 0
			view.unique = Balance.uniqueCount(profile)
			for slot, uid in profile.slots do
				local item = profile.inventory[uid]
				if item then
					view.slots[slot] = { c = item.catalogId, s = item.stars, m = item.mutation }
				end
			end
		end
	end
	return view
end

function PlotService.publish(self: any, seat: Seat)
	self.ctx.world:publishPlot(seat.index, self:display(seat))
end

function PlotService.publishUser(self: any, userId: number)
	local seat = self:seatOf(userId)
	if seat then
		self:publish(seat)
	end
end

function PlotService.publishAll(self: any)
	for _, seat in self.seats do
		self:publish(seat)
	end
end

return PlotService
