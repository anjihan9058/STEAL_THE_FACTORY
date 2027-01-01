--!strict
-- "The crane that caged the whale": shared health, rotating beams, core windows and contribution tracking.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)

local B = Config.Boss

export type Beam = { startAngle: number, direction: number, warnUntil: number, endAt: number, hit: { [string]: boolean }, index: number }

export type BossMachine = {
	hp: number,
	maxHp: number,
	startedAt: number,
	endsAt: number,
	contribution: { [string]: number },
	beam: Beam?,
	nextBeamAt: number,
	nextCoreAt: number,
	coreUntil: number,
	result: "win" | "lose" | nil,
	damage: (self: BossMachine, id: string, now: number, amount: number) -> number,
	step: (self: BossMachine, now: number) -> { { kind: string, beam: Beam? } },
	beamAngle: (self: BossMachine, now: number) -> number?,
	beamHits: (self: BossMachine, now: number, x: number, z: number) -> boolean,
	panels: (self: BossMachine) -> number,
}

local BossMachine = {}
BossMachine.__index = BossMachine

function BossMachine.new(now: number, humans: number, rng: any): BossMachine
	local hp = B.BaseHp + B.HpPerHuman * humans
	return setmetatable({
		hp = hp,
		maxHp = hp,
		startedAt = now,
		endsAt = now + B.DurationMs,
		contribution = {},
		beam = nil,
		nextBeamAt = now + B.BeamEveryMs,
		nextCoreAt = now + B.CoreEveryMs,
		coreUntil = 0,
		result = nil,
		rng = rng,
		beamIndex = 0,
	}, BossMachine) :: any
end

function BossMachine.damage(self: any, id: string, now: number, amount: number): number
	if self.result or now >= self.endsAt then
		return 0
	end
	local dealt = if now < self.coreUntil then amount * B.CoreMult else amount
	dealt = math.min(dealt, self.hp)
	self.hp -= dealt
	self.contribution[id] = (self.contribution[id] or 0) + dealt
	if self.hp <= 0 then
		self.hp = 0
		self.result = "win"
	end
	return dealt
end

function BossMachine.beamAngle(self: any, now: number): number?
	local beam = self.beam
	if not beam or now < beam.warnUntil or now > beam.endAt then
		return nil
	end
	local progress = (now - beam.warnUntil) / B.BeamSweepMs
	return beam.startAngle + beam.direction * math.rad(B.BeamSweepDegrees) * progress
end

-- Two opposite beams sweep a quarter turn each, so half of the floor always stays safe.
function BossMachine.beamHits(self: any, now: number, x: number, z: number): boolean
	local angle = self:beamAngle(now)
	if not angle then
		return false
	end
	local dx, dz = math.sin(angle), -math.cos(angle)
	local along = x * dx + z * dz
	local across = math.abs(x * dz - z * dx)
	return math.abs(along) <= B.BeamLength and across <= B.BeamHalfWidth + Config.Movement.BodyRadius
end

-- Broken panel stages for the model: 0 intact up to 3.
function BossMachine.panels(self: any): number
	return math.clamp(math.floor((1 - self.hp / self.maxHp) * 4), 0, 3)
end

function BossMachine.step(self: any, now: number): { { kind: string, beam: Beam? } }
	local events = {}
	if self.result then
		return events
	end
	if now >= self.endsAt then
		self.result = "lose"
		table.insert(events, { kind = "timeout" })
		return events
	end
	local beam = self.beam
	if beam and now > beam.endAt then
		self.beam = nil
	end
	if now >= self.nextBeamAt then
		self.nextBeamAt += B.BeamEveryMs
		self.beamIndex += 1
		local fresh: Beam = {
			startAngle = self.rng:float() * math.pi,
			direction = if self.rng:chance(0.5) then 1 else -1,
			warnUntil = now + B.BeamWarnMs,
			endAt = now + B.BeamWarnMs + B.BeamSweepMs,
			hit = {},
			index = self.beamIndex,
		}
		self.beam = fresh
		table.insert(events, { kind = "beam", beam = fresh })
	end
	if now >= self.nextCoreAt then
		self.nextCoreAt += B.CoreEveryMs
		self.coreUntil = now + B.CoreMs
		table.insert(events, { kind = "core" })
	end
	return events
end

return BossMachine
