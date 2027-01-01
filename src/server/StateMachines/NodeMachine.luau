--!strict
-- Small contest used by the three auxiliary nodes: 0.8 s hold, 3 s unbroken control wins, longest streak wins at 12 s.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local HoldTracker = require(script.Parent.HoldTracker)

local N = Config.Nodes

export type NodeMachine = {
	phase: "cooldown" | "open" | "contest" | "done",
	t: number,
	startedAt: number,
	owner: string?,
	ownerSince: number,
	best: { [string]: { ms: number, at: number } },
	winner: string?,
	holds: HoldTracker.HoldTracker,
	revision: number,
	startHold: (self: NodeMachine, id: string, now: number, can: boolean) -> (boolean, string?),
	keepHold: (self: NodeMachine, id: string, now: number) -> boolean,
	stopHold: (self: NodeMachine, id: string) -> boolean,
	remove: (self: NodeMachine, id: string) -> (),
	step: (self: NodeMachine, now: number, canHold: (string) -> boolean, inZone: (string) -> boolean) -> string?,
}

local NodeMachine = {}
NodeMachine.__index = NodeMachine

function NodeMachine.new(now: number): NodeMachine
	return setmetatable({
		phase = "open",
		t = 0,
		last = now,
		startedAt = 0,
		owner = nil,
		ownerSince = 0,
		best = {},
		winner = nil,
		holds = HoldTracker.new(N.HoldMs, Config.Capture.KeepAliveTimeoutMs),
		revision = 0,
	}, NodeMachine) :: any
end

local function stamp(self: any, now: number): number
	return self.t + math.clamp(now - self.last, 0, Config.Capture.MaxGapMs)
end

function NodeMachine.startHold(self: any, id: string, now: number, can: boolean): (boolean, string?)
	if self.phase == "done" then
		return false, "node_closed"
	end
	if self.owner == id then
		return false, "already_owner"
	end
	if not can then
		return false, "out_of_reach"
	end
	if self.holds.holds[id] then
		self.holds:keep(id, stamp(self, now))
		return true, nil
	end
	if self.phase == "open" then
		self.phase = "contest"
		self.startedAt = self.t
		self.revision += 1
	end
	self.holds:start(id, 1, stamp(self, now))
	return true, nil
end

function NodeMachine.keepHold(self: any, id: string, now: number): boolean
	return self.holds:keep(id, stamp(self, now))
end

function NodeMachine.stopHold(self: any, id: string): boolean
	return self.holds:stop(id)
end

local function record(self: any)
	local owner = self.owner
	if not owner then
		return
	end
	local streak = self.t - self.ownerSince
	local best = self.best[owner]
	if not best or streak > best.ms then
		self.best[owner] = { ms = streak, at = self.t }
	end
end

function NodeMachine.remove(self: any, id: string)
	self.holds:stop(id)
	if self.owner == id then
		self.owner = nil
		self.revision += 1
	end
	self.best[id] = nil
end

-- Returns the winner once, on the step the contest ends.
function NodeMachine.step(self: any, now: number, canHold: (string) -> boolean, inZone: (string) -> boolean): string?
	local dt = math.clamp(now - self.last, 0, Config.Capture.MaxGapMs)
	self.last = now
	self.t += dt
	if self.phase ~= "contest" then
		return nil
	end
	record(self)
	local owner = self.owner
	if owner and self.best[owner] and self.best[owner].ms >= N.WinMs then
		self.phase = "done"
		self.winner = owner
		self.revision += 1
		return owner
	end
	if self.t - self.startedAt >= N.ContestMs then
		local winner: string? = nil
		local top = { ms = 0, at = math.huge }
		for id, best in self.best do
			if best.ms > top.ms or (best.ms == top.ms and best.ms > 0 and best.at < top.at) then
				winner = id
				top = best
			end
		end
		self.revision += 1
		self.owner = nil
		self.holds:clear()
		if winner then
			self.phase = "done"
			self.winner = winner
			return winner
		end
		-- Nobody connected, so the node simply waits for the next attempt.
		self.phase = "open"
		self.best = {}
		return nil
	end
	if owner and not inZone(owner) then
		self.owner = nil
		self.revision += 1
	end
	self.holds:expire(self.t, canHold)
	local ready = self.holds:ready(self.t)
	if #ready > 0 then
		table.sort(ready, function(a: string, b: string): boolean
			local sa, sb = self.holds.holds[a].startedAt, self.holds.holds[b].startedAt
			if sa ~= sb then
				return sa < sb
			end
			return a < b
		end)
		self.owner = ready[1]
		self.ownerSince = self.t
		self.holds:clear()
		self.revision += 1
	end
	return nil
end

return NodeMachine
