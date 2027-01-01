--!strict
-- The central contest judge. Pure state: no instances, no services, one caller-driven clock.
--
-- Order inside one step is part of the contract:
--   credit the previous valid span -> goal reached -> time limit -> deaths and exits -> new capture.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local HoldTracker = require(script.Parent.HoldTracker)

export type Mode = "single" | "everyone" | "recovery"

export type Entry = {
	id: string,
	isHuman: boolean,
	priority: number,
	charge: number,
	reachedAt: number,
	castMs: number,
	done: boolean,
	left: boolean,
	captures: number,
}

export type Env = {
	canHold: (id: string) -> boolean,
	inRing: (id: string) -> boolean,
	active: (id: string) -> boolean, -- present and alive
}

export type Event = {
	kind: "captured" | "lost" | "holdStart" | "holdCancel" | "completed" | "finished",
	id: string?,
	from: string?,
	first: boolean?,
	cause: string?,
	at: number,
}

export type Outcome = {
	kind: "complete" | "timeout" | "none" | "everyone" | "recovered" | "recoveryFailed",
	winner: string?,
	completions: { string },
	endedAt: number,
}

export type Options = {
	mode: Mode?,
	goalMs: number?,
	durationMs: number?,
	holdMs: number?,
	seatPriority: { [string]: number }?,
	eligible: { [string]: boolean }?, -- recovery only
	prior: { [string]: number }?, -- recovery tie-break: charge before the recovery started
}

export type CaptureMachine = {
	mode: Mode,
	goalMs: number,
	t: number,
	remaining: number,
	owner: string?,
	ownerSince: number,
	protectUntil: number,
	entries: { [string]: Entry },
	outcome: Outcome?,
	revision: number,
	holds: HoldTracker.HoldTracker,
	join: (self: CaptureMachine, id: string, isHuman: boolean, priority: number) -> Entry,
	leave: (self: CaptureMachine, id: string) -> (),
	rejoin: (self: CaptureMachine, id: string) -> boolean,
	discard: (self: CaptureMachine, id: string) -> (),
	startHold: (self: CaptureMachine, id: string, pad: number, now: number, env: Env) -> (boolean, string?),
	keepHold: (self: CaptureMachine, id: string, now: number) -> boolean,
	stopHold: (self: CaptureMachine, id: string, cause: string?) -> boolean,
	release: (self: CaptureMachine, id: string, cause: string) -> boolean,
	step: (self: CaptureMachine, now: number, env: Env) -> { Event },
	ranking: (self: CaptureMachine, filter: ((Entry) -> boolean)?) -> { Entry },
	isLocked: (self: CaptureMachine) -> boolean,
}

local CaptureMachine = {}
CaptureMachine.__index = CaptureMachine

local C = Config.Capture

function CaptureMachine.new(now: number, options: Options?): CaptureMachine
	local o: Options = options or {}
	local mode: Mode = o.mode or "single"
	local duration = o.durationMs or (if mode == "recovery" then Config.Round.RecoveryMs else Config.Round.ContestMs)
	local self = {
		mode = mode,
		goalMs = o.goalMs or C.GoalMs,
		t = 0,
		last = now,
		remaining = duration,
		owner = nil,
		ownerSince = 0,
		protectUntil = 0,
		outSince = nil,
		entries = {},
		outcome = nil,
		revision = 0,
		holds = HoldTracker.new(o.holdMs or C.HoldMs, C.KeepAliveTimeoutMs),
		events = {},
		eligible = o.eligible,
		prior = o.prior or {},
		completions = {},
	}
	return setmetatable(self, CaptureMachine) :: any
end

local function push(self: any, event: Event)
	table.insert(self.events, event)
	self.revision += 1
end

function CaptureMachine.join(self: any, id: string, isHuman: boolean, priority: number): Entry
	local entry = self.entries[id]
	if entry then
		return entry
	end
	entry = {
		id = id,
		isHuman = isHuman,
		priority = priority,
		charge = 0,
		reachedAt = 0,
		castMs = 0,
		done = false,
		left = false,
		captures = 0,
	}
	self.entries[id] = entry
	return entry
end

local function dropOwner(self: any, cause: string)
	local owner = self.owner
	if owner then
		self.owner = nil
		self.protectUntil = 0
		self.outSince = nil
		push(self, { kind = "lost", id = owner, cause = cause, at = self.t })
	end
end

-- A player who left keeps the saved charge for a possible return, but is out of every ranking meanwhile.
function CaptureMachine.leave(self: any, id: string)
	local entry = self.entries[id]
	if not entry then
		return
	end
	entry.left = true
	self.holds:stop(id)
	if self.owner == id then
		dropOwner(self, "left")
	end
end

function CaptureMachine.rejoin(self: any, id: string): boolean
	local entry = self.entries[id]
	if not entry or not entry.left then
		return false
	end
	entry.left = false
	return true
end

-- Used for replaced robots: the charge must never be seen again.
function CaptureMachine.discard(self: any, id: string)
	self.holds:stop(id)
	if self.owner == id then
		dropOwner(self, "replaced")
	end
	self.entries[id] = nil
end

function CaptureMachine.isLocked(self: any): boolean
	return self.owner ~= nil and self.t < self.protectUntil
end

-- Inputs arrive between steps, so they are stamped with their own receive time.
local function stamp(self: any, now: number): number
	return self.t + math.clamp(now - self.last, 0, C.MaxGapMs)
end

function CaptureMachine.startHold(self: any, id: string, pad: number, now: number, env: Env): (boolean, string?)
	local entry = self.entries[id]
	if self.outcome then
		return false, "round_over"
	end
	if not entry or entry.left then
		return false, "not_in_round"
	end
	if entry.done then
		return false, "already_done"
	end
	if self.owner == id then
		return false, "already_owner"
	end
	if self.eligible and not self.eligible[id] then
		return false, "not_eligible"
	end
	if self.owner ~= nil and stamp(self, now) < self.protectUntil then
		return false, "locked"
	end
	if not env.active(id) or not env.canHold(id) then
		return false, "out_of_reach"
	end
	-- A new press always starts a new second, so a lost release can never be turned into hold time.
	local pressed = self.holds.holds[id] ~= nil
	self.holds:start(id, pad, stamp(self, now))
	if not pressed then
		push(self, { kind = "holdStart", id = id, at = self.t })
	end
	return true, nil
end

function CaptureMachine.keepHold(self: any, id: string, now: number): boolean
	return self.holds:keep(id, stamp(self, now))
end

function CaptureMachine.stopHold(self: any, id: string, cause: string?): boolean
	if self.holds:stop(id) then
		push(self, { kind = "holdCancel", id = id, cause = cause or "released", at = self.t })
		return true
	end
	return false
end

function CaptureMachine.release(self: any, id: string, cause: string): boolean
	if self.owner == id then
		dropOwner(self, cause)
		return true
	end
	return false
end

-- Higher charge, then whoever reached that charge first, then cast time for zero scores, then the seeded seat order.
local function better(a: Entry, b: Entry): boolean
	if a.charge ~= b.charge then
		return a.charge > b.charge
	end
	if a.charge > 0 and a.reachedAt ~= b.reachedAt then
		return a.reachedAt < b.reachedAt
	end
	if a.charge == 0 and a.castMs ~= b.castMs then
		return a.castMs > b.castMs
	end
	return a.priority < b.priority
end

function CaptureMachine.ranking(self: any, filter: ((Entry) -> boolean)?): { Entry }
	local list = {}
	for _, entry in self.entries do
		if not entry.left and (filter == nil or filter(entry)) then
			table.insert(list, entry)
		end
	end
	table.sort(list, better)
	return list
end

local function finish(self: any, kind: string, winner: string?, at: number)
	self.outcome = { kind = kind, winner = winner, completions = table.clone(self.completions), endedAt = at }
	self.holds:clear()
	push(self, { kind = "finished", id = winner, cause = kind, at = at })
end

local function othersRemain(self: any): boolean
	for _, entry in self.entries do
		if entry.isHuman and not entry.left and not entry.done then
			return true
		end
	end
	return false
end

local function commitHold(self: any, env: Env)
	local ready = self.holds:ready(self.t)
	if #ready == 0 then
		return
	end
	table.sort(ready, function(a: string, b: string): boolean
		local ea: Entry, eb: Entry = self.entries[a], self.entries[b]
		if self.mode == "recovery" then
			local pa, pb = self.prior[a] or 0, self.prior[b] or 0
			if pa ~= pb then
				return pa > pb
			end
			return ea.priority < eb.priority
		end
		local sa, sb = self.holds.holds[a].startedAt, self.holds.holds[b].startedAt
		if sa ~= sb then
			return sa < sb
		end
		return ea.priority < eb.priority
	end)
	local id = ready[1]
	local entry: Entry = self.entries[id]
	if self.mode == "recovery" then
		table.insert(self.completions, id)
		finish(self, "recovered", id, self.t)
		return
	end
	local previous = self.owner
	if previous then
		push(self, { kind = "lost", id = previous, cause = "captured", from = id, at = self.t })
	end
	self.holds:stop(id)
	for _, other in self.holds:clear() do
		push(self, { kind = "holdCancel", id = other, cause = "beaten", at = self.t })
	end
	self.owner = id
	self.ownerSince = self.t
	self.protectUntil = self.t + C.ProtectMs
	self.outSince = nil
	entry.captures += 1
	push(self, { kind = "captured", id = id, from = previous, first = entry.captures == 1, at = self.t })
end

function CaptureMachine.step(self: any, now: number, env: Env): { Event }
	self.events = {}
	if self.outcome then
		self.last = now
		return self.events
	end
	local dt = math.clamp(now - self.last, 0, C.MaxGapMs)
	self.last = now
	local active = math.min(dt, self.remaining)
	local before = self.t

	-- 1. Credit the span since the previous step.
	for id, hold in self.holds.holds do
		local entry = self.entries[id]
		if entry then
			entry.castMs += math.max(0, before + active - math.max(before, hold.startedAt))
		end
	end
	local owner = self.owner
	if owner and self.outSince == nil and self.mode ~= "recovery" then
		local entry: Entry = self.entries[owner]
		local need = self.goalMs - entry.charge
		local credit = math.min(active, need)
		entry.charge += credit
		if credit > 0 then
			entry.reachedAt = before + credit
		end
		-- 2. Goal. The exact moment is the old time plus what was still needed.
		if entry.charge >= self.goalMs then
			table.insert(self.completions, owner)
			if self.mode == "everyone" then
				entry.done = true
				push(self, { kind = "completed", id = owner, at = before + credit })
				dropOwner(self, "completed")
				if not othersRemain(self) then
					self.t = before + credit
					finish(self, "everyone", nil, self.t)
					return self.events
				end
			else
				self.t = before + credit
				finish(self, "complete", owner, self.t)
				return self.events
			end
		end
	end
	self.t = before + active
	self.remaining -= active

	-- 3. Time limit.
	if self.remaining <= 0 then
		if self.mode == "recovery" then
			finish(self, "recoveryFailed", nil, self.t)
		elseif self.mode == "everyone" then
			finish(self, "everyone", nil, self.t)
		else
			local top = self:ranking()[1]
			if top and top.charge > 0 then
				finish(self, "timeout", top.id, self.t)
			else
				finish(self, "none", nil, self.t)
			end
		end
		return self.events
	end

	-- 4. Deaths, exits and the ring.
	owner = self.owner
	if owner then
		if not env.active(owner) then
			dropOwner(self, "down")
		elseif env.inRing(owner) then
			self.outSince = nil
		else
			if self.outSince == nil then
				self.outSince = self.t
			elseif self.t - self.outSince >= C.LeaveGraceMs then
				dropOwner(self, "left_ring")
			end
		end
	end
	for _, id in
		self.holds:expire(self.t, function(id: string): boolean
			local entry = self.entries[id]
			return entry ~= nil and not entry.left and env.active(id) and env.canHold(id)
		end)
	do
		push(self, { kind = "holdCancel", id = id, cause = "interrupted", at = self.t })
	end

	-- 5. First completed hold.
	if not self:isLocked() then
		commitHold(self, env)
	end
	return self.events
end

return CaptureMachine
