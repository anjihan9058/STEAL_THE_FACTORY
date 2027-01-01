--!strict
-- Movement for people. Their own client moves the character; this service keeps an allowance ledger and
-- corrects positions that the ledger cannot explain. A single violation is corrected, never punished.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Knock = require(Shared.Knock)
local Actor = require(script.Parent.Parent.Actors.Actor)

type Actor = Actor.Actor
local M = Config.Movement

type Ledger = {
	factor: number,
	budget: number,
	graceUntil: number,
	airUntil: number,
	pushes: { { at: number, x: number, z: number, dx: number, dz: number, need: number } },
	corrections: number,
	validX: number,
	validZ: number,
}

local MovementService = {}
MovementService.__index = MovementService

function MovementService.new(ctx: any)
	return setmetatable({ ctx = ctx, ledgers = {} :: { [string]: Ledger }, forceId = 0 }, MovementService)
end

local function ledgerOf(self: any, actor: Actor): Ledger
	local ledger = self.ledgers[actor.actorId]
	if not ledger then
		ledger = {
			factor = 1,
			budget = M.SlackStuds,
			graceUntil = 0,
			airUntil = 0,
			pushes = {},
			corrections = 0,
			validX = actor.pos.X,
			validZ = actor.pos.Z,
		}
		self.ledgers[actor.actorId] = ledger
	end
	return ledger
end

function MovementService.forget(self: any, actorId: string)
	self.ledgers[actorId] = nil
end

function MovementService.setMobility(self: any, actor: Actor, factor: number)
	ledgerOf(self, actor).factor = factor
	self.ctx.platform:setMobility(actor.userId, factor)
end

function MovementService.force(self: any, actor: Actor, vx: number, vz: number, up: number)
	local ledger = ledgerOf(self, actor)
	local now = self.ctx.clock.now()
	local speed = math.sqrt(vx * vx + vz * vz)
	ledger.budget += Knock.travel(speed) * 1.25
	if up > 0 then
		ledger.airUntil = now + 2_500
	end
	self.forceId += 1
	self.ctx.net:presentTo(actor.userId, "force", { id = self.forceId, x = vx, z = vz, up = up })
	if speed > 30 then
		table.insert(ledger.pushes, {
			at = now + 600,
			x = actor.pos.X,
			z = actor.pos.Z,
			dx = vx / speed,
			dz = vz / speed,
			-- Walking straight back is allowed, so only a clearly missing push is enforced.
			need = Knock.travel(speed) - M.WalkSpeed * 0.6 - 2,
		})
	end
end

function MovementService.float(self: any, actor: Actor, ms: number, height: number)
	ledgerOf(self, actor).airUntil = self.ctx.clock.now() + ms + 2_500
	self.forceId += 1
	self.ctx.net:presentTo(actor.userId, "float", { id = self.forceId, ms = ms, height = height })
end

function MovementService.teleport(self: any, actor: Actor, x: number, y: number, z: number, lookX: number, lookZ: number)
	local ledger = ledgerOf(self, actor)
	ledger.graceUntil = self.ctx.clock.now() + 700
	ledger.budget = M.SlackStuds
	ledger.validX, ledger.validZ = x, z
	table.clear(ledger.pushes)
	self.ctx.platform:teleport(actor.userId, x, y, z, lookX, lookZ)
end

local function correct(self: any, actor: Actor, ledger: Ledger, x: number, z: number)
	ledger.corrections += 1
	self:teleport(actor, x, 0, z, actor.facing.X, actor.facing.Z)
	actor.pos = Vector3.new(x, 0, z)
	actor.lastPos = actor.pos
end

function MovementService.step(self: any, now: number, dtMs: number)
	local dt = dtMs / 1_000
	for _, actor in self.ctx.actors do
		if actor.kind == "human" and actor.ready then
			local ledger = ledgerOf(self, actor)
			local x, y, z = self.ctx.platform:position(actor.userId)
			if x and y and z and x == x and y == y and z == z then
				local moved = math.sqrt((x - actor.pos.X) ^ 2 + (z - actor.pos.Z) ^ 2)
				if now < ledger.graceUntil then
					-- The character may still be arriving from a server teleport.
					if math.sqrt((x - ledger.validX) ^ 2 + (z - ledger.validZ) ^ 2) <= 12 then
						actor.lastPos = actor.pos
						actor.pos = Vector3.new(x, y, z)
						actor.speed = 0
					end
				else
					ledger.budget = math.min(M.SlackStuds + 20, ledger.budget + M.WalkSpeed * math.max(ledger.factor, 0.05) * 1.2 * dt)
					ledger.budget -= moved
					if y < -20 then
						correct(self, actor, ledger, actor.safePos.X, actor.safePos.Z)
					elseif ledger.budget < 0 or (y > 14 and now > ledger.airUntil and actor.pos.Y > 14) then
						correct(self, actor, ledger, ledger.validX, ledger.validZ)
						ledger.budget = M.SlackStuds / 2
					else
						actor.lastPos = actor.pos
						actor.pos = Vector3.new(x, y, z)
						actor.speed = moved / math.max(dt, 1e-3)
						ledger.validX, ledger.validZ = x, z
						if moved > 0.05 then
							actor.facing = Vector3.new((x - actor.lastPos.X) / moved, 0, (z - actor.lastPos.Z) / moved)
						end
						if y > -1 and y < 1 then
							actor.safePos = actor.pos
						end
						for index = #ledger.pushes, 1, -1 do
							local push = ledger.pushes[index]
							if now >= push.at then
								table.remove(ledger.pushes, index)
								local along = (x - push.x) * push.dx + (z - push.z) * push.dz
								if push.need > 0 and along < push.need and actor.alive then
									ledger.corrections += 1
									local missing = push.need - along
									local nx, nz = x + push.dx * missing, z + push.dz * missing
									if not self.ctx.layout.blocked(x, 1, z, nx, 1, nz, 1) then
										self:teleport(actor, nx, 0, nz, actor.facing.X, actor.facing.Z)
									end
								end
							end
						end
					end
				end
			end
		end
	end
end

return MovementService
