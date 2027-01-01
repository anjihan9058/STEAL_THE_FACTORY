--!strict
-- Planned maintenance: ten minutes of notice, trades stop two minutes early, then no new rounds open.

local OpsService = {}
OpsService.__index = OpsService

function OpsService.new(ctx: any)
	return setmetatable({ ctx = ctx, noticed = 0, shutting = false }, OpsService)
end

function OpsService.secondsLeft(self: any): number?
	local at = self.ctx.flags:get("MaintenanceUtc")
	if at == 0 then
		return nil
	end
	return at - self.ctx.clock.utc()
end

function OpsService.roundsClosed(self: any): boolean
	local left = self:secondsLeft()
	return self.shutting or (left ~= nil and left <= 0 and left > -3_600)
end

function OpsService.tradesClosed(self: any): boolean
	local left = self:secondsLeft()
	return self.shutting or (left ~= nil and left <= 120 and left > -3_600)
end

function OpsService.step(self: any)
	local left = self:secondsLeft()
	if not left or left < -3_600 then
		self.noticed = 0
		return
	end
	local mark = if left <= 0 then 1 elseif left <= 120 then 2 elseif left <= 600 then 10 else 99
	if mark < 99 and mark ~= self.noticed then
		self.noticed = mark
		local key = if mark == 1 then "Ops.Now" elseif mark == 2 then "Ops.Soon" else "Ops.Notice"
		self.ctx.net:present("toast", { key = key, tone = "warn", args = { minutes = math.max(1, math.ceil(left / 60)) } })
	end
end

return OpsService
