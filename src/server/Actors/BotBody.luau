--!strict
-- Server-side body for practice robots: same walking speed, push model and cover collision as a player.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Knock = require(Shared.Knock)
local WorldLayout = require(Shared.WorldLayout)
local Nav = require(script.Parent.Nav)
local Actor = require(script.Parent.Actor)

type Actor = Actor.Actor

export type Body = {
	kx: number,
	kz: number,
	vy: number,
	factor: number,
	floatUntil: number,
	floatHeight: number,
	path: { Nav.Point },
	goalX: number,
	goalZ: number,
	moving: boolean,
	stuckMs: number,
	stuckTotal: number,
}

local BotBody = {}

local GRAVITY = 196.2

function BotBody.new(): Body
	return {
		kx = 0,
		kz = 0,
		vy = 0,
		factor = 1,
		floatUntil = 0,
		floatHeight = 0,
		path = {},
		goalX = 0,
		goalZ = 0,
		moving = false,
		stuckMs = 0,
		stuckTotal = 0,
	}
end

function BotBody.goTo(actor: Actor, body: Body, x: number, z: number)
	if body.moving and math.abs(body.goalX - x) < 1 and math.abs(body.goalZ - z) < 1 then
		return
	end
	body.goalX = x
	body.goalZ = z
	body.moving = true
	body.path = Nav.path(actor.pos.X, actor.pos.Z, x, z)
end

function BotBody.stop(body: Body)
	body.moving = false
	table.clear(body.path)
end

local function slide(x: number, z: number, nx: number, nz: number): (number, number)
	local grow = Config.Movement.BodyRadius
	if not WorldLayout.insideCover(nx, nz, grow) then
		return nx, nz
	end
	if not WorldLayout.insideCover(nx, z, grow) then
		return nx, z
	end
	if not WorldLayout.insideCover(x, nz, grow) then
		return x, nz
	end
	return x, z
end

function BotBody.step(actor: Actor, body: Body, now: number, dtMs: number)
	local dt = dtMs / 1_000
	local x, y, z = actor.pos.X, actor.pos.Y, actor.pos.Z
	local startX, startZ = x, z
	if actor.alive then
		local speed = Config.Movement.WalkSpeed * body.factor
		if body.moving and speed > 0 then
			local point = body.path[1]
			if point then
				local dx, dz = point.x - x, point.z - z
				local distance = math.sqrt(dx * dx + dz * dz)
				local step = speed * dt
				if distance <= math.max(step, 0.4) then
					x, z = slide(x, z, point.x, point.z)
					table.remove(body.path, 1)
				else
					x, z = slide(x, z, x + dx / distance * step, z + dz / distance * step)
					actor.facing = Vector3.new(dx / distance, 0, dz / distance)
				end
				-- Standing still while wanting to move counts as being stuck.
				local progressed = math.sqrt((x - startX) ^ 2 + (z - startZ) ^ 2)
				if progressed < step * 0.25 and distance > step then
					body.stuckMs += dtMs
					body.stuckTotal += dtMs
				else
					body.stuckMs = 0
					body.stuckTotal = 0
				end
				if body.stuckMs >= Config.Bots.RepathMs then
					body.stuckMs = 0
					body.path = Nav.path(x, z, body.goalX, body.goalZ)
				end
			else
				body.moving = false
			end
		end
	end
	if body.kx ~= 0 or body.kz ~= 0 then
		x, z = slide(x, z, x + body.kx * dt, z + body.kz * dt)
		body.kx, body.kz = Knock.decay(body.kx, body.kz, dt)
	end
	if now < body.floatUntil then
		y = math.min(body.floatHeight, y + body.floatHeight * 2.2 * dt)
		body.vy = 0
	elseif y > 0 or body.vy > 0 then
		body.vy -= GRAVITY * dt
		y = math.max(0, y + body.vy * dt)
		if y == 0 then
			body.vy = 0
		end
	end
	local limit = Config.World.PlotRadius + Config.World.PlotDepth / 2
	local radius = WorldLayout.radius(x, z)
	if radius > limit then
		x, z = x / radius * limit, z / radius * limit
	end
	actor.lastPos = actor.pos
	actor.pos = Vector3.new(x, y, z)
	actor.speed = math.sqrt((x - startX) ^ 2 + (z - startZ) ^ 2) / math.max(dt, 1e-3)
end

return BotBody
