--!strict
-- Crowd control, immunity windows, slows, shields and the forced-push cap.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Weapons = require(Shared.Catalogs.Weapons)
local Actor = require(script.Parent.Parent.Actors.Actor)

type Actor = Actor.Actor

local StatusService = {}
StatusService.__index = StatusService

-- Kinds that stop the target's hands as well as their feet.
local FREEZES_BODY = { freeze = true, trip = true, chain = true, lift = true, float = true }

function StatusService.new(ctx: any)
	return setmetatable({ ctx = ctx }, StatusService)
end

function StatusService.isControlled(_self: any, actor: Actor, now: number): boolean
	return actor.control ~= nil and now < actor.controlUntil
end

function StatusService.canControl(_self: any, actor: Actor, now: number): boolean
	return actor.alive and now >= actor.controlImmuneUntil and now >= actor.shieldUntil and now >= actor.spawnProtectUntil
end

-- Applies one hard control. The immunity window starts when this control ends.
function StatusService.control(self: any, actor: Actor, kind: string, durationMs: number, now: number): boolean
	if Weapons.Control[kind] and not self:canControl(actor, now) then
		return false
	end
	actor.control = kind
	actor.controlUntil = now + durationMs
	actor.controlImmuneUntil = now + durationMs + Config.Combat.ControlImmuneMs
	if kind ~= "well" then
		actor.stunUntil = math.max(actor.stunUntil, now + durationMs)
		self.ctx.hooks.interrupted(actor, kind)
	end
	self:refreshMobility(actor, now)
	self.ctx.net:present("status", { seat = actor.seatId, kind = kind, ms = durationMs })
	return true
end

function StatusService.slow(self: any, actor: Actor, durationMs: number, now: number): boolean
	if now < actor.shieldUntil or now < actor.spawnProtectUntil then
		return false
	end
	actor.slowUntil = now + durationMs
	self:refreshMobility(actor, now)
	self.ctx.net:present("status", { seat = actor.seatId, kind = "slow", ms = durationMs })
	return true
end

function StatusService.refreshMobility(self: any, actor: Actor, now: number)
	local factor = 1
	if now < actor.slowUntil then
		factor = Weapons.SlowFactor
	end
	if actor.control and now < actor.controlUntil and FREEZES_BODY[actor.control] then
		factor = 0
	end
	if not actor.alive then
		factor = 0
	end
	self.ctx.bodies:setMobility(actor, factor)
end

-- Clamps a horizontal push so that no second ever adds more than the cap. Returns the speed actually applied.
function StatusService.push(self: any, actor: Actor, dx: number, dz: number, speed: number, now: number, up: number?): number
	if not actor.alive or now < actor.shieldUntil or now < actor.spawnProtectUntil then
		return 0
	end
	local total = 0
	for index = #actor.pushes, 1, -1 do
		if now - actor.pushes[index].at >= Config.Combat.PushWindowMs then
			table.remove(actor.pushes, index)
		else
			total += actor.pushes[index].amount
		end
	end
	local allowed = math.clamp(speed, 0, math.max(0, Config.Combat.PushCap - total))
	local length = math.sqrt(dx * dx + dz * dz)
	if length < 1e-4 then
		dx, dz, length = actor.facing.X, actor.facing.Z, 1
	end
	if allowed > 0 then
		table.insert(actor.pushes, { at = now, amount = allowed })
	end
	if allowed > 0 or (up or 0) > 0 then
		self.ctx.bodies:impulse(actor, dx / length * allowed, dz / length * allowed, up or 0)
	end
	return allowed
end

function StatusService.step(self: any, now: number)
	for _, actor in self.ctx.actors do
		if actor.control and now >= actor.controlUntil then
			actor.control = nil
			self:refreshMobility(actor, now)
		end
		if actor.slowUntil > 0 and now >= actor.slowUntil then
			actor.slowUntil = 0
			self:refreshMobility(actor, now)
		end
	end
end

return StatusService
