--!strict
-- Bridges live actors to the capture judge: reach, ring, first-capture weapons and participation counters.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local WorldLayout = require(Shared.WorldLayout)
local Actor = require(script.Parent.Parent.Actors.Actor)
local CaptureMachine = require(script.Parent.Parent.StateMachines.CaptureMachine)

type Actor = Actor.Actor

export type Tally = { activityMs: number, captureMs: number, castMs: number, dealt: boolean, entered: boolean }

local CaptureService = {}
CaptureService.__index = CaptureService

function CaptureService.new(ctx: any)
	local self = setmetatable({
		ctx = ctx,
		machine = nil :: CaptureMachine.CaptureMachine?,
		tallies = {} :: { [string]: Tally },
		priority = {} :: { [string]: number },
		lotteryOn = true,
		lotteryDone = {} :: { [string]: boolean },
		lastCast = {} :: { [string]: number },
		env = nil :: any,
	}, CaptureService)
	self.env = {
		canHold = function(id: string): boolean
			return self:canHold(ctx.actors[id])
		end,
		inRing = function(id: string): boolean
			return self:inRing(ctx.actors[id])
		end,
		active = function(id: string): boolean
			local actor = ctx.actors[id]
			return actor ~= nil and actor.alive and actor.ready
		end,
	}
	return self
end

function CaptureService.canHold(self: any, actor: Actor?): boolean
	if not actor or not Actor.canAct(actor, self.ctx.clock.now()) or actor.recallUntil then
		return false
	end
	return WorldLayout.radius(actor.pos.X, actor.pos.Z) <= Config.Capture.HoldRadius and math.abs(actor.pos.Y) <= Config.Capture.HoldHeight
end

function CaptureService.inRing(_self: any, actor: Actor?): boolean
	if not actor then
		return false
	end
	return WorldLayout.radius(actor.pos.X, actor.pos.Z) <= Config.World.RingRadius and math.abs(actor.pos.Y) <= Config.World.RingHeight
end

function CaptureService.begin(self: any, now: number, options: CaptureMachine.Options, lottery: boolean)
	self.machine = CaptureMachine.new(now, options)
	self.lotteryOn = lottery
	self.lotteryDone = {}
	self.lastCast = {}
	if options.mode ~= "recovery" then
		self.tallies = {}
		self.priority = {}
		local seats = {}
		for seat = 1, Config.Session.Seats do
			table.insert(seats, seat)
		end
		self.ctx.rng:shuffle(seats)
		self.seatPriority = seats
	end
end

function CaptureService.finish(self: any)
	self.machine = nil
end

local function tallyOf(self: any, id: string): Tally
	local tally = self.tallies[id]
	if not tally then
		tally = { activityMs = 0, captureMs = 0, castMs = 0, dealt = false, entered = false }
		self.tallies[id] = tally
	end
	return tally
end
CaptureService.tallyOf = tallyOf

function CaptureService.enter(self: any, actor: Actor): CaptureMachine.Entry?
	local machine = self.machine
	if not machine then
		return nil
	end
	local existing = machine.entries[actor.actorId]
	if existing then
		if existing.left then
			machine:rejoin(actor.actorId)
		end
		return existing
	end
	return machine:join(actor.actorId, actor.kind == "human", table.find(self.seatPriority or {}, actor.seatId) or actor.seatId)
end

-- Input --------------------------------------------------------------------

function CaptureService.request(self: any, actor: Actor, op: string, pad: number, now: number): (boolean, string?)
	local machine: CaptureMachine.CaptureMachine? = self.machine
	if not machine then
		return false, "no_contest"
	end
	if op == "start" then
		local round = self.ctx.round
		if not round:mayContest(actor) then
			return false, "not_allowed"
		end
		if self.ctx.nodes:isOwner(actor.actorId) then
			return false, "node_owner"
		end
		self:enter(actor)
		self.ctx.combat:endProtection(actor, now)
		self.ctx.combat:cancelRecall(actor)
		local ok, reason = machine:startHold(actor.actorId, pad, now, self.env)
		if ok then
			actor.lastActionAt = now
			actor.action = "hold"
			self.ctx.hooks.holdAttempt(actor)
		end
		return ok, reason
	elseif op == "keep" then
		return machine:keepHold(actor.actorId, now), nil
	elseif op == "stop" then
		actor.action = "idle"
		return machine:stopHold(actor.actorId, "released"), nil
	elseif op == "release" then
		return machine:release(actor.actorId, "given_up"), nil
	end
	return false, "bad_op"
end

function CaptureService.interrupt(self: any, actor: Actor, cause: string)
	local machine = self.machine
	if machine then
		machine:stopHold(actor.actorId, cause)
	end
end

function CaptureService.isOwner(self: any, actorId: string): boolean
	local machine = self.machine
	return machine ~= nil and machine.owner == actorId
end

function CaptureService.isBusy(self: any, actorId: string): boolean
	local machine = self.machine
	return machine ~= nil and (machine.owner == actorId or machine.holds.holds[actorId] ~= nil)
end

-- Step ---------------------------------------------------------------------

local function countActivity(self: any, now: number, dt: number)
	local machine = self.machine
	if not machine or machine.mode == "recovery" then
		return
	end
	for id, actor in self.ctx.actors do
		if actor.alive and actor.ready and WorldLayout.radius(actor.pos.X, actor.pos.Z) <= Config.World.ArenaRadius then
			if self.ctx.round:mayContest(actor) then
				local tally = tallyOf(self, id)
				tally.entered = true
				self:enter(actor)
				local busy = actor.speed >= Config.Participation.MoveSpeed
					or machine.holds.holds[id] ~= nil
					or machine.owner == id
					or now - actor.lastActionAt <= Config.Participation.ActionLingerMs
				if busy then
					tally.activityMs += dt
				end
			end
		end
	end
end

function CaptureService.step(self: any, now: number, dt: number): { CaptureMachine.Event }
	local machine: CaptureMachine.CaptureMachine? = self.machine
	if not machine then
		return {}
	end
	countActivity(self, now, dt)
	local events = machine:step(now, self.env)
	if machine.mode ~= "recovery" then
		for id, entry in machine.entries do
			local tally = tallyOf(self, id)
			tally.captureMs = entry.charge
			tally.castMs = entry.castMs
		end
	end
	for _, event in events do
		if event.kind == "captured" and event.id then
			local actor: Actor? = self.ctx.actors[event.id]
			if actor then
				actor.action = "own"
				if self.lotteryOn and not self.lotteryDone[event.id] then
					self.lotteryDone[event.id] = true
					local weaponId = self.ctx.combat:rollWeapon(self.ctx.rng)
					self.ctx.combat:giveWeapon(actor, weaponId, (self.ctx.catalogs.weapon(weaponId)).uses, "capture")
				end
			end
		elseif (event.kind == "lost" or event.kind == "holdCancel") and event.id then
			local actor: Actor? = self.ctx.actors[event.id]
			if actor and actor.action ~= "idle" then
				actor.action = "idle"
			end
		end
	end
	return events
end

-- Enough real play to be ranked and paid.
function CaptureService.isValid(self: any, id: string): boolean
	local tally: Tally? = self.tallies[id]
	if not tally then
		return false
	end
	local P = Config.Participation
	if tally.captureMs >= P.CaptureMs then
		return true
	end
	return tally.activityMs >= P.ActivityMs and (tally.castMs >= P.CastMs or tally.dealt)
end

return CaptureService
