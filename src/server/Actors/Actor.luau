--!strict
-- One shape for people and practice robots. Combat and capture code never asks which one it is handling.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)

export type Weapon = { id: string, uses: number, expiresAt: number?, source: string }

export type Actor = {
	actorId: string,
	kind: "human" | "bot",
	userId: number?,
	seatId: number,
	generation: number,
	name: string,
	alive: boolean,
	ready: boolean, -- false while a profile is loading
	hp: number,
	pos: Vector3, -- feet
	lastPos: Vector3,
	safePos: Vector3,
	facing: Vector3,
	speed: number,
	action: string,
	weapon: Weapon?,
	readyAt: { [string]: number },
	lastSeq: { [string]: number },
	spawnProtectUntil: number,
	shieldUntil: number,
	giantUntil: number,
	slowUntil: number,
	stunUntil: number,
	control: string?,
	controlUntil: number,
	controlImmuneUntil: number,
	pushes: { { at: number, amount: number } },
	halfNextHit: boolean,
	lastHurtAt: number,
	lastHostileAt: number,
	lastActionAt: number,
	respawnAt: number?,
	recallUntil: number?,
	recallReadyAt: number,
	regenCarry: number,
}

local Actor = {}

function Actor.new(actorId: string, kind: "human" | "bot", seatId: number, generation: number, name: string, userId: number?): Actor
	local zero = Vector3.new(0, 0, 0)
	return {
		actorId = actorId,
		kind = kind,
		userId = userId,
		seatId = seatId,
		generation = generation,
		name = name,
		alive = false,
		ready = false,
		hp = Config.Combat.MaxHp,
		pos = zero,
		lastPos = zero,
		safePos = zero,
		facing = Vector3.new(0, 0, -1),
		speed = 0,
		action = "idle",
		weapon = nil,
		readyAt = {},
		lastSeq = {},
		spawnProtectUntil = 0,
		shieldUntil = 0,
		giantUntil = 0,
		slowUntil = 0,
		stunUntil = 0,
		control = nil,
		controlUntil = 0,
		controlImmuneUntil = 0,
		pushes = {},
		halfNextHit = false,
		lastHurtAt = -1e9,
		lastHostileAt = -1e9,
		lastActionAt = -1e9,
		respawnAt = nil,
		recallUntil = nil,
		recallReadyAt = 0,
		regenCarry = 0,
	}
end

function Actor.humanId(userId: number): string
	return "p:" .. string.format("%d", userId)
end

function Actor.botId(seat: number, generation: number): string
	return "b:" .. seat .. ":" .. generation
end

function Actor.canAct(actor: Actor, now: number): boolean
	return actor.alive and actor.ready and now >= actor.stunUntil
end

-- New inputs must carry a higher sequence number than the last accepted one.
function Actor.acceptSeq(actor: Actor, channel: string, seq: number): boolean
	local last = actor.lastSeq[channel] or -1
	if seq <= last then
		return false
	end
	actor.lastSeq[channel] = seq
	return true
end

function Actor.clearEffects(actor: Actor)
	actor.shieldUntil = 0
	actor.giantUntil = 0
	actor.slowUntil = 0
	actor.stunUntil = 0
	actor.control = nil
	actor.controlUntil = 0
	actor.controlImmuneUntil = 0
	table.clear(actor.pushes)
end

return Actor
