--!strict
-- Runs once in a real Studio play session and prints one line per check: "STF_CHECK PASS|FAIL <name> <measured>".
-- Covers what the stand-in engine cannot prove. Never part of a normal build: only studio-tests.project.json mounts it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

if not RunService:IsStudio() then
	script.Enabled = false
	return
end

local function report(name: string, ok: boolean, measured: any)
	print(string.format("STF_CHECK %s %s: %s", if ok then "PASS" else "FAIL", name, tostring(measured)))
end

local Prefabs = ReplicatedStorage:WaitForChild("Prefabs")
local WorldBuilder = require(Prefabs:WaitForChild("WorldBuilder")) :: any
local root = Workspace:WaitForChild("STF", 30)
if not root then
	report("T01 map", false, "no Workspace.STF after 30 s")
	return
end

type Census = { plots: number, rails: number, altars: number, nodes: number, parts: number }
local function census(parent: Instance): Census
	local found: Census = { plots = 0, rails = 0, altars = 0, nodes = 0, parts = 0 }
	for _, item in parent:GetDescendants() do
		local above = if item.Parent then item.Parent.Name else ""
		if item:IsA("BasePart") then
			found.parts += 1
		end
		if above == "Plots" and string.match(item.Name, "^Plot%d$") then
			found.plots += 1
		elseif above == "Rails" and string.match(item.Name, "^Rail%d$") then
			found.rails += 1
		elseif above == "Nodes" then
			found.nodes += 1
		elseif above == "STF" and item.Name == "Altar" then
			found.altars += 1
		end
	end
	return found
end
local function right(found: Census): boolean
	return found.plots == 8 and found.rails == 8 and found.altars == 1 and found.nodes == 3
end
local function text(found: Census): string
	return string.format("%d plots, %d rails, %d altar, %d outposts, %d parts", found.plots, found.rails, found.altars, found.nodes, found.parts)
end

report("T01 map of this session", right(census(Workspace)), text(census(Workspace)))
-- Building twice happens in a spare folder, so the running game keeps its own map.
local spare = Instance.new("Folder")
WorldBuilder.build(spare)
local once = census(spare)
WorldBuilder.build(spare)
local twice = census(spare)
report("T01 built twice", right(twice) and once.parts == twice.parts, text(twice))
spare:Destroy()

-- The floor must really hold a character at every lever and at every home.
local cast = RaycastParams.new()
cast.FilterType = Enum.RaycastFilterType.Include
cast.FilterDescendantsInstances = { root }
local WorldLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WorldLayout")) :: any
local holes = 0
local function solid(x: number, z: number)
	if not Workspace:Raycast(Vector3.new(x, 20, z), Vector3.new(0, -40, 0), cast) then
		holes += 1
	end
end
for index = 1, 8 do
	solid(WorldLayout.home(index))
	solid(WorldLayout.respawn(index))
end
for index = 1, 4 do
	solid(WorldLayout.pad(index))
end
report("floor under levers and homes", holes == 0, holes .. " holes")

local function watch(player: Player)
	local began = os.clock()
	local character = player.Character or player.CharacterAdded:Wait()
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	report("character of " .. player.Name, humanoid ~= nil and humanoid.Health > 0, string.format("%.1f s after joining", os.clock() - began))
	task.wait(3)
	local part = character.PrimaryPart
	report("standing " .. player.Name, part ~= nil and part.Position.Y > -2 and part.Position.Y < 20, if part then part.Position else "no body")
end
Players.PlayerAdded:Connect(watch)
for _, player in Players:GetPlayers() do
	task.spawn(watch, player)
end
