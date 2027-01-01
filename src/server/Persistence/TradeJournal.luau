--!strict
-- Permanent trade decisions. A trade is decided by one write to one record; both profiles only follow it.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Types = require(Shared.Types)
local MemoryStore = require(script.Parent.MemoryStore)

export type State = "intent" | "commit" | "abort" | "closed"

export type Record = {
	tradeId: string,
	state: State,
	createdAt: number,
	decidedAt: number,
	users: { number },
	items: { { Types.Item } }, -- items[1] leaves users[1] and goes to users[2], and the reverse
	prepared: { boolean },
	applied: { boolean },
}

export type TradeJournal = {
	open: (self: TradeJournal, record: Record) -> boolean,
	read: (self: TradeJournal, tradeId: string) -> (boolean, Record?),
	prepare: (self: TradeJournal, tradeId: string, side: number) -> boolean,
	decide: (self: TradeJournal, tradeId: string, want: "commit" | "abort", utc: number) -> State?,
	markApplied: (self: TradeJournal, tradeId: string, side: number) -> boolean,
}

local TradeJournal = {}
TradeJournal.__index = TradeJournal

function TradeJournal.new(store: MemoryStore.Store): TradeJournal
	return setmetatable({ store = store }, TradeJournal) :: any
end

local function keyFor(tradeId: string): string
	return "trade:" .. tradeId
end
TradeJournal.keyFor = keyFor

function TradeJournal.open(self: any, record: Record): boolean
	local ok = self.store:update(keyFor(record.tradeId), function(raw: any): any
		return if raw == nil then record else raw
	end)
	return ok
end

function TradeJournal.read(self: any, tradeId: string): (boolean, Record?)
	return self.store:get(keyFor(tradeId))
end

function TradeJournal.prepare(self: any, tradeId: string, side: number): boolean
	local good = false
	local ok = self.store:update(keyFor(tradeId), function(raw: any): any
		good = false
		if type(raw) ~= "table" or raw.state ~= "intent" then
			return nil
		end
		raw.prepared[side] = true
		good = true
		return raw
	end)
	return ok and good
end

-- The single decision point. Returns whatever the record now says, or nil when the outcome is unknown.
function TradeJournal.decide(self: any, tradeId: string, want: "commit" | "abort", utc: number): State?
	local state: State? = nil
	local ok = self.store:update(keyFor(tradeId), function(raw: any): any
		state = nil
		if type(raw) ~= "table" then
			return nil
		end
		if raw.state ~= "intent" then
			state = raw.state
			return nil
		end
		if want == "commit" and not (raw.prepared[1] and raw.prepared[2]) then
			state = "intent"
			return nil
		end
		raw.state = want
		raw.decidedAt = utc
		state = want
		return raw
	end)
	return if ok then state else nil
end

function TradeJournal.markApplied(self: any, tradeId: string, side: number): boolean
	local ok = self.store:update(keyFor(tradeId), function(raw: any): any
		if type(raw) ~= "table" or (raw.state ~= "commit" and raw.state ~= "closed") then
			return nil
		end
		raw.applied[side] = true
		if raw.applied[1] and raw.applied[2] then
			raw.state = "closed"
		end
		return raw
	end)
	return ok
end

return TradeJournal
