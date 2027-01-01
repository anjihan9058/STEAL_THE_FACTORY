--!strict
-- Sends allowed event fields to the platform analytics service. Calls are buffered so spikes cannot flood it.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")

local RobloxAnalytics = {}

local PER_SECOND = 8

function RobloxAnalytics.new(isStudio: boolean): any
	local queue: { () -> () } = {}
	local port = { dropped = 0 }

	local function push(job: () -> ())
		if isStudio then
			return
		end
		if #queue >= 400 then
			table.remove(queue, 1)
			port.dropped += 1
		end
		table.insert(queue, job)
	end

	local function customFields(fields: { [string]: any }): { [string]: any }
		local keys = {}
		for key in fields do
			table.insert(keys, key)
		end
		table.sort(keys)
		local names = { "CustomField01", "CustomField02", "CustomField03" }
		local out = {}
		for index, key in keys do
			if index > #names then
				break
			end
			out[names[index]] = key .. "=" .. string.sub(tostring(fields[key]), 1, 40)
		end
		return out
	end

	function port.record(_self: any, userId: number, name: string, fields: { [string]: any })
		push(function()
			local player = Players:GetPlayerByUserId(userId) or Players:GetPlayers()[1]
			if player then
				AnalyticsService:LogCustomEvent(player, name, 1, customFields(fields))
			end
		end)
	end

	function port.funnel(_self: any, userId: number, step: number, name: string)
		push(function()
			local player = Players:GetPlayerByUserId(userId)
			if player then
				AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
			end
		end)
	end

	function port.economy(_self: any, userId: number, flow: string, currency: string, amount: number, category: string, balance: number)
		push(function()
			local player = Players:GetPlayerByUserId(userId)
			if player then
				AnalyticsService:LogEconomyEvent(
					player,
					if flow == "source" then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink,
					currency,
					amount,
					balance,
					category
				)
			end
		end)
	end

	task.spawn(function()
		while true do
			for _ = 1, PER_SECOND do
				local job = table.remove(queue, 1)
				if not job then
					break
				end
				pcall(job)
			end
			task.wait(1)
		end
	end)
	return port
end

return RobloxAnalytics
