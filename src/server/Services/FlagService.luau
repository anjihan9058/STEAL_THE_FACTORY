--!strict
-- Validated operation switches. Anything that changes a contest waits for the next round edge.

local ServerConfig = require(script.Parent.Parent.ServerConfig)

local FlagService = {}
FlagService.__index = FlagService

local AT_ROUND_EDGE = { GoalSeconds = true, CentralEnabled = true, BotsEnabled = false } :: { [string]: boolean }

function FlagService.new(ctx: any)
	local values: { [string]: boolean | number } = table.clone(ServerConfig.Flags)
	local experiment = ServerConfig.Experiments.captureGoal
	if experiment.enabled and not ctx.env.private then
		values.GoalSeconds = experiment.values[ctx.rng:int(1, #experiment.values)]
	end
	return setmetatable({ ctx = ctx, values = values, pending = {} :: { [string]: boolean | number }, version = 0 }, FlagService)
end

function FlagService.get(self: any, name: string): any
	return self.values[name]
end

function FlagService.goalMs(self: any): number
	return self.values.GoalSeconds * 1_000
end

local function valid(name: string, value: any): boolean
	local default = ServerConfig.Flags[name]
	if default == nil or type(value) ~= type(default) then
		return false
	end
	if type(value) == "number" then
		local range = ServerConfig.FlagRange[name]
		return value == value and range ~= nil and value >= range[1] and value <= range[2] and value == math.floor(value)
	end
	return true
end
FlagService.valid = valid

function FlagService.set(self: any, name: string, value: any): boolean
	if not valid(name, value) then
		self.ctx.analytics:saveError("flags", 0, "rejected_" .. string.sub(tostring(name), 1, 30))
		return false
	end
	if AT_ROUND_EDGE[name] and self.ctx.round and self.ctx.round.round then
		self.pending[name] = value
	else
		self.values[name] = value
	end
	return true
end

function FlagService.applyAtRoundEdge(self: any)
	for name, value in self.pending do
		self.values[name] = value
	end
	table.clear(self.pending)
end

-- A remote record carries { version, values }. Bad or older records keep the current, checked values.
function FlagService.applyRecord(self: any, record: any): boolean
	if type(record) ~= "table" or type(record.version) ~= "number" or type(record.values) ~= "table" then
		return false
	end
	if record.version <= self.version then
		return false
	end
	for name, value in record.values do
		if type(name) ~= "string" or not valid(name, value) then
			self.ctx.analytics:saveError("flags", 0, "bad_record")
			return false
		end
	end
	self.version = record.version
	for name, value in record.values do
		self:set(name, value)
	end
	return true
end

function FlagService.poll(self: any)
	local ok, record = self.ctx.opsStore:get(ServerConfig.OpsKey)
	if ok and record ~= nil then
		self:applyRecord(record)
	end
end

return FlagService
