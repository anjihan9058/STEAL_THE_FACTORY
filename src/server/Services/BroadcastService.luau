--!strict
-- Public state stream: five updates a second, plus an immediate one when the lever changes hands.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)

local BroadcastService = {}
BroadcastService.__index = BroadcastService

function BroadcastService.new(ctx: any)
	return setmetatable({ ctx = ctx, nextAt = 0, now_ = false, revision = 0 }, BroadcastService)
end

function BroadcastService.urgent(self: any)
	self.now_ = true
end

function BroadcastService.build(self: any, now: number): { [string]: any }
	local actors: { [string]: any } = {}
	for id, actor in self.ctx.actors do
		local weapon = actor.weapon
		actors[tostring(actor.seatId)] = {
			hp = actor.hp,
			alive = actor.alive,
			bot = actor.kind == "bot",
			weapon = if weapon then weapon.id else nil,
			uses = if weapon then weapon.uses else nil,
			control = if actor.control and now < actor.controlUntil then actor.control else nil,
			shield = now < actor.shieldUntil,
			giant = now < actor.giantUntil,
			slow = now < actor.slowUntil,
			safe = now < actor.spawnProtectUntil,
			crown = if actor.userId then self.ctx.crowns:level(actor.userId) else 0,
			own = self.ctx.capture:isOwner(id),
		}
	end
	local humans = self.ctx.plots:humans()
	return {
		revision = self.revision,
		clock = now,
		round = self.ctx.round:publicView(now),
		actors = actors,
		nodes = self.ctx.nodes:publicView(now),
		nodeTurn = self.ctx.nodes.rotation,
		events = self.ctx.events:publicView(now),
		humans = humans,
		bots = self.ctx.bots:count(),
		practice = self.ctx.env.private,
		readOnly = self.ctx.flags:get("EconomyReadOnly"),
		switches = {
			trade = self.ctx.flags:get("TradeEnabled") and not self.ctx.env.private,
			store = self.ctx.commerce:saleOpen(),
			arena = self.ctx.flags:get("ArenaEnabled"),
			central = self.ctx.flags:get("CentralEnabled"),
			qa = self.ctx.env.testTools,
		},
	}
end

function BroadcastService.step(self: any, now: number)
	if not self.now_ and now < self.nextAt then
		return
	end
	self.now_ = false
	self.nextAt = now + Config.Capture.BroadcastMs
	self.revision += 1
	if self.ctx.plots:humans() > 0 then
		self.ctx.net:all("RoundDelta", self:build(now))
	end
end

return BroadcastService
