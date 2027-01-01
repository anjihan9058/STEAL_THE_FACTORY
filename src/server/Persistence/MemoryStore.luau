--!strict
-- Local stand-in for a data store. Values are copied like JSON, and failures can be injected for tests.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Table = require(Shared.Table)

export type Store = {
	get: (self: Store, key: string) -> (boolean, any),
	-- `transform` may run more than once, so it must not have side effects beyond assigning locals.
	-- Returning nil from it leaves the record untouched.
	update: (self: Store, key: string, transform: (any) -> any) -> (boolean, any),
	remove: (self: Store, key: string) -> boolean,
	budget: (self: Store) -> number,
}

export type MemoryStore = Store & {
	data: { [string]: any },
	failBefore: number, -- next n writes fail without writing
	failAfter: number, -- next n writes succeed but report failure
	failReads: number,
	offline: boolean,
	latency: number, -- seconds
	writes: number,
	reads: number,
	snapshot: (self: MemoryStore) -> { [string]: any },
}

local MemoryStore = {}
MemoryStore.__index = MemoryStore

function MemoryStore.new(data: { [string]: any }?): MemoryStore
	return setmetatable({
		data = data or {},
		failBefore = 0,
		failAfter = 0,
		failReads = 0,
		offline = false,
		latency = 0,
		writes = 0,
		reads = 0,
	}, MemoryStore) :: any
end

-- Mirrors what a real data store would refuse to serialise.
local function assertStorable(value: any, path: string, depth: number)
	assert(depth < 40, "too deep at " .. path)
	local kind = type(value)
	if kind == "table" then
		local hasString, hasNumber, count = false, false, 0
		for key, entry in value do
			if type(key) == "string" then
				hasString = true
			elseif type(key) == "number" then
				hasNumber = true
				count += 1
			else
				error("bad key type at " .. path)
			end
			assertStorable(entry, path .. "." .. tostring(key), depth + 1)
		end
		assert(not (hasString and hasNumber), "mixed keys at " .. path)
		assert(not hasNumber or count == #value, "sparse array at " .. path)
	elseif kind == "number" then
		assert(value == value and value < math.huge and value > -math.huge, "non-finite number at " .. path)
	else
		assert(kind == "string" or kind == "boolean" or kind == "nil", "cannot store " .. kind .. " at " .. path)
	end
end
MemoryStore.assertStorable = assertStorable

local function pause(self: any)
	if self.latency > 0 then
		task.wait(self.latency)
	end
end

function MemoryStore.get(self: any, key: string): (boolean, any)
	pause(self)
	self.reads += 1
	if self.offline then
		return false, "offline"
	end
	if self.failReads > 0 then
		self.failReads -= 1
		return false, "read_failed"
	end
	return true, Table.deepCopy(self.data[key])
end

function MemoryStore.update(self: any, key: string, transform: (any) -> any): (boolean, any)
	pause(self)
	if self.offline then
		return false, "offline"
	end
	if self.failBefore > 0 then
		self.failBefore -= 1
		return false, "write_failed"
	end
	-- Run twice on purpose: a live store may retry the callback.
	transform(Table.deepCopy(self.data[key]))
	local value = transform(Table.deepCopy(self.data[key]))
	if value == nil then
		return true, nil
	end
	assertStorable(value, key, 0)
	self.writes += 1
	self.data[key] = Table.deepCopy(value)
	if self.failAfter > 0 then
		self.failAfter -= 1
		return false, "timeout_after_write"
	end
	return true, Table.deepCopy(value)
end

function MemoryStore.remove(self: any, key: string): boolean
	pause(self)
	if self.offline then
		return false
	end
	self.data[key] = nil
	return true
end

function MemoryStore.budget(self: any): number
	return if self.offline then 0 else 1_000
end

function MemoryStore.snapshot(self: any): { [string]: any }
	return Table.deepCopy(self.data)
end

-- Practice servers read live records but keep every write in memory.
function MemoryStore.overlay(base: Store): Store
	local top = MemoryStore.new()
	local touched: { [string]: boolean } = {}
	local overlay = {}
	function overlay.get(_self: any, key: string): (boolean, any)
		if touched[key] then
			return top:get(key)
		end
		local ok, value = base:get(key)
		if ok and type(value) == "table" and type(value.lease) == "table" then
			value.lease = nil
		end
		return ok, value
	end
	function overlay.update(self: any, key: string, transform: (any) -> any): (boolean, any)
		if not touched[key] then
			local ok, value = self:get(key)
			if not ok then
				return false, value
			end
			top.data[key] = value
			touched[key] = true
		end
		return top:update(key, transform)
	end
	function overlay.remove(_self: any, key: string): boolean
		touched[key] = true
		return top:remove(key)
	end
	function overlay.budget(_self: any): number
		return base:budget()
	end
	return overlay :: any
end

return MemoryStore
