--!strict
-- The server half of acceptance test T23: step time, memory and instances once per minute for 30 minutes.

local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats") :: any

local function stat(read: () -> number): number
	local ok, value = pcall(read)
	return if ok then value else -1
end

local longest, steps, total = 0, 0, 0
RunService.Heartbeat:Connect(function(dt: number)
	steps += 1
	total += dt
	longest = math.max(longest, dt)
end)
print("STF_PERF server minute,steps_per_second,longest_step_ms,heartbeat_work_ms,memory_mb,instances")
for minute = 1, 30 do
	task.wait(60)
	print(string.format(
		"STF_PERF server %d,%.1f,%.1f,%.2f,%.0f,%d",
		minute,
		steps / math.max(total, 0.001),
		longest * 1_000,
		stat(function(): number
			return Stats.HeartbeatTime * 1_000
		end),
		stat(function(): number
			return Stats:GetTotalMemoryUsageMb()
		end),
		stat(function(): number
			return Stats.InstanceCount
		end)
	))
	longest, steps, total = 0, 0, 0
end
