--!strict
-- One set of body commands for combat. Robots are moved here; people are moved through the platform adapter.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Knock = require(Shared.Knock)
local Actor = require(script.Parent.Actor)
local BotBody = require(script.Parent.BotBody)

type Actor = Actor.Actor

local Bodies = {}
Bodies.__index = Bodies

function Bodies.new(ctx: any)
	return setmetatable({ ctx = ctx }, Bodies)
end

local function botBody(self: any, actor: Actor): BotBody.Body?
	return if actor.kind == "bot" then self.ctx.bots:bodyOf(actor) else nil
end

function Bodies.setMobility(self: any, actor: Actor, factor: number)
	local body = botBody(self, actor)
	if body then
		body.factor = factor
	elseif actor.kind == "human" then
		self.ctx.movement:setMobility(actor, factor)
	end
end

function Bodies.impulse(self: any, actor: Actor, vx: number, vz: number, up: number)
	local body = botBody(self, actor)
	if body then
		body.kx += vx
		body.kz += vz
		if up > 0 then
			body.vy = math.max(body.vy, up)
		end
	elseif actor.kind == "human" then
		self.ctx.movement:force(actor, vx, vz, up)
	end
end

-- Exact displacement over one step, used by steady pulls.
function Bodies.drag(self: any, actor: Actor, dx: number, dz: number, dtMs: number)
	local body = botBody(self, actor)
	if body then
		actor.pos += Vector3.new(dx, 0, dz)
	elseif actor.kind == "human" then
		local seconds = dtMs / 1_000
		local keep = 1 - math.exp(-seconds / Knock.Tau)
		self.ctx.movement:force(actor, dx / seconds * keep, dz / seconds * keep, 0)
	end
end

function Bodies.float(self: any, actor: Actor, ms: number, height: number)
	local body = botBody(self, actor)
	if body then
		body.floatUntil = self.ctx.clock.now() + ms
		body.floatHeight = height
	elseif actor.kind == "human" then
		self.ctx.movement:float(actor, ms, height)
	end
end

function Bodies.teleport(self: any, actor: Actor, x: number, y: number, z: number, lookX: number, lookZ: number)
	local body = botBody(self, actor)
	if body then
		BotBody.stop(body)
		body.kx, body.kz, body.vy = 0, 0, 0
		body.stuckMs, body.stuckTotal = 0, 0
	elseif actor.kind == "human" then
		self.ctx.movement:teleport(actor, x, y, z, lookX, lookZ)
	end
	actor.pos = Vector3.new(x, y, z)
	actor.lastPos = actor.pos
	actor.safePos = actor.pos
	local length = math.sqrt(lookX * lookX + lookZ * lookZ)
	if length > 1e-3 then
		actor.facing = Vector3.new(lookX / length, 0, lookZ / length)
	end
end

function Bodies.setVisible(self: any, actor: Actor, visible: boolean)
	self.ctx.world:setVisible(actor, visible)
end

return Bodies
