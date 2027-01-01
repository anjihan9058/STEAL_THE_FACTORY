--!strict
-- Acceptance test T23: one line per minute with frame rate, memory and instances, for 30 minutes.
-- Copy the lines that start with STF_PERF from the output window or the F9 console into docs/QA_RESULTS.md.

local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats") :: any
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local MINUTES = 30

local function stat(read: () -> number): number
	local ok, value = pcall(read)
	return if ok then value else -1
end

local frames: { number } = {}
RunService.RenderStepped:Connect(function(dt: number)
	table.insert(frames, dt)
end)

print("STF_PERF device touch=" .. tostring(UserInputService.TouchEnabled) .. " view=" .. tostring((Workspace.CurrentCamera :: Camera).ViewportSize))
print("STF_PERF minute,fps_average,fps_slowest_1pct,longest_frame_ms,memory_mb,instances,heartbeat_work_ms,receive_kbps,draw_calls,triangles")
for minute = 1, MINUTES do
	task.wait(60)
	local taken = frames
	frames = {}
	table.sort(taken, function(a: number, b: number): boolean
		return a > b
	end)
	local total, slow = 0, 0
	local slowest = math.max(1, math.floor(#taken / 100))
	for index, dt in taken do
		total += dt
		if index <= slowest then
			slow += dt
		end
	end
	print(string.format(
		"STF_PERF %d,%.1f,%.1f,%.1f,%.0f,%d,%.2f,%.1f,%d,%d",
		minute,
		#taken / math.max(total, 0.001),
		slowest / math.max(slow, 0.001),
		(taken[1] or 0) * 1_000,
		stat(function(): number
			return Stats:GetTotalMemoryUsageMb()
		end),
		stat(function(): number
			return Stats.InstanceCount
		end),
		stat(function(): number
			return Stats.HeartbeatTime * 1_000
		end),
		stat(function(): number
			return Stats.DataReceiveKbps
		end),
		stat(function(): number
			return Stats.SceneDrawcallCount
		end),
		stat(function(): number
			return Stats.SceneTriangleCount
		end)
	))
end
print("STF_PERF done")
