--!strict
-- Tracks "press and keep pressing" inputs on a caller-supplied millisecond clock.

export type Hold = { startedAt: number, keptAt: number, pad: number, accountedTo: number }

export type HoldTracker = {
	holds: { [string]: Hold },
	needMs: number,
	timeoutMs: number,
	start: (self: HoldTracker, id: string, pad: number, at: number) -> (),
	keep: (self: HoldTracker, id: string, at: number) -> boolean,
	stop: (self: HoldTracker, id: string) -> boolean,
	clear: (self: HoldTracker) -> { string },
	expire: (self: HoldTracker, at: number, valid: (string) -> boolean) -> { string },
	ready: (self: HoldTracker, at: number) -> { string },
}

local HoldTracker = {}
HoldTracker.__index = HoldTracker

function HoldTracker.new(needMs: number, timeoutMs: number): HoldTracker
	return setmetatable({ holds = {}, needMs = needMs, timeoutMs = timeoutMs }, HoldTracker) :: any
end

function HoldTracker.start(self: any, id: string, pad: number, at: number)
	self.holds[id] = { startedAt = at, keptAt = at, pad = pad, accountedTo = at }
end

function HoldTracker.keep(self: any, id: string, at: number): boolean
	local hold = self.holds[id]
	if not hold then
		return false
	end
	hold.keptAt = at
	return true
end

function HoldTracker.stop(self: any, id: string): boolean
	if self.holds[id] then
		self.holds[id] = nil
		return true
	end
	return false
end

function HoldTracker.clear(self: any): { string }
	local ids = {}
	for id in self.holds do
		table.insert(ids, id)
	end
	table.clear(self.holds)
	return ids
end

-- Drops holds whose input signal went quiet or whose owner is no longer allowed to hold.
function HoldTracker.expire(self: any, at: number, valid: (string) -> boolean): { string }
	local dropped = {}
	for id, hold in self.holds do
		if at - hold.keptAt > self.timeoutMs or not valid(id) then
			table.insert(dropped, id)
		end
	end
	for _, id in dropped do
		self.holds[id] = nil
	end
	return dropped
end

function HoldTracker.ready(self: any, at: number): { string }
	local ids = {}
	for id, hold in self.holds do
		if at - hold.startedAt >= self.needMs then
			table.insert(ids, id)
		end
	end
	return ids
end

return HoldTracker
