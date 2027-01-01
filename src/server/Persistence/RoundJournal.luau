--!strict
-- One record per finished round. Written before anything is granted, removed once everyone listed has applied it.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Types = require(Shared.Types)
local MemoryStore = require(script.Parent.MemoryStore)

export type Record = {
	roundId: string,
	at: number,
	entries: { Types.RewardEntry },
	users: { [string]: boolean }, -- false until applied
}

export type RoundJournal = {
	write: (self: RoundJournal, roundId: string, utc: number, entries: { Types.RewardEntry }) -> boolean,
	read: (self: RoundJournal, roundId: string) -> (boolean, Record?),
	ack: (self: RoundJournal, roundId: string, userIds: { number }) -> boolean,
}

local RoundJournal = {}
RoundJournal.__index = RoundJournal

function RoundJournal.new(store: MemoryStore.Store): RoundJournal
	return setmetatable({ store = store }, RoundJournal) :: any
end

local function keyFor(roundId: string): string
	return "round:" .. roundId
end
RoundJournal.keyFor = keyFor

function RoundJournal.write(self: any, roundId: string, utc: number, entries: { Types.RewardEntry }): boolean
	local users: { [string]: boolean } = {}
	for _, entry in entries do
		users[tostring(entry.userId)] = false
	end
	local record: Record = { roundId = roundId, at = utc, entries = entries, users = users }
	local ok = self.store:update(keyFor(roundId), function(raw: any): any
		-- The first committed result is final, so a retried write cannot change it.
		return if raw == nil then record else raw
	end)
	return ok
end

function RoundJournal.read(self: any, roundId: string): (boolean, Record?)
	local ok, value = self.store:get(keyFor(roundId))
	if not ok then
		return false, nil
	end
	return true, value
end

function RoundJournal.ack(self: any, roundId: string, userIds: { number }): boolean
	local complete = false
	local ok = self.store:update(keyFor(roundId), function(raw: any): any
		complete = false
		if type(raw) ~= "table" then
			return nil
		end
		for _, userId in userIds do
			if raw.users[tostring(userId)] ~= nil then
				raw.users[tostring(userId)] = true
			end
		end
		complete = true
		for _, applied in raw.users do
			if not applied then
				complete = false
			end
		end
		return raw
	end)
	if ok and complete then
		self.store:remove(keyFor(roundId))
	end
	return ok
end

return RoundJournal
