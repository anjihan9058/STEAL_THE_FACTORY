--!strict
-- Moves every model on screen with one bulk call per frame and lowers the detail of far ones.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Prefabs = game:GetService("ReplicatedStorage"):WaitForChild("Prefabs")
local Config = require(Shared.Config)
local Factory = require(Prefabs.ProceduralFactory)
local Prefs = require(script.Parent.Parent.Accessibility.Prefs)

local Animator = {}
Animator.__index = Animator

export type Entry = {
	rig: Factory.Rig,
	reach: number, -- extra distance before detail drops, for big bodies
	always: boolean, -- moving things such as robots keep updating at any distance
	dead: boolean,
}

function Animator.new()
	local self = setmetatable({
		entries = {} :: { Entry },
		ticks = {} :: { (number, number, { BasePart }, { CFrame }) -> () },
		parts = {} :: { BasePart },
		frames = {} :: { CFrame },
		cursor = 1,
		frame = 0,
		shimmerAt = 0,
		active = 0,
	}, Animator)
	RunService.RenderStepped:Connect(function(dt: number)
		self:step(dt)
	end)
	return self
end

export type AddOptions = { reach: number?, always: boolean? }

function Animator.add(self: any, rig: Factory.Rig, parent: Instance?, options: AddOptions?): Entry
	local o: AddOptions = options or {}
	local entry: Entry = { rig = rig, reach = o.reach or 0, always = o.always == true, dead = false }
	table.insert(self.entries, entry)
	rig.model.Parent = parent
	return entry
end

function Animator.remove(self: any, entry: Entry?)
	if not entry or entry.dead then
		return
	end
	entry.dead = true
	local index = table.find(self.entries, entry)
	if index then
		self.entries[index] = self.entries[#self.entries]
		self.entries[#self.entries] = nil
	end
	Factory.destroy(entry.rig)
end

-- Extra movers add their own parts to the shared arrays: products on belts, projectiles, light pulses.
function Animator.onStep(self: any, tick: (number, number, { BasePart }, { CFrame }) -> ())
	table.insert(self.ticks, tick)
end

function Animator.levelFor(distance: number): number
	local near, far = Config.Client.LodNear, Config.Client.LodFar
	if Prefs.lowFx() then
		near, far = near * 0.6, far * 0.6
	end
	return if distance < near then 1 elseif distance < far then 2 else 3
end

function Animator.step(self: any, dt: number)
	local now = os.clock()
	self.frame += 1
	local parts, frames = self.parts, self.frames
	table.clear(parts)
	table.clear(frames)
	local eye = Workspace.CurrentCamera.CFrame.Position
	local entries = self.entries
	-- Detail is re-checked for a slice of the models each frame.
	for _ = 1, math.min(12, #entries) do
		if self.cursor > #entries then
			self.cursor = 1
		end
		local entry = entries[self.cursor]
		self.cursor += 1
		if entry then
			Factory.setLevel(entry.rig, Animator.levelFor(math.max(0, (entry.rig.origin.Position - eye).Magnitude - entry.reach)))
		end
	end
	local active = 0
	for index, entry in entries do
		local rig = entry.rig
		local level = rig.level
		if entry.always or level == 1 or (level == 2 and (self.frame + index) % 3 == 0) or now - rig.bornAt < 1.2 then
			active += 1
			Factory.pose(rig, now, parts, frames, entry.always)
		end
	end
	self.active = active
	for _, tick in self.ticks do
		tick(now, dt, parts, frames)
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if now >= self.shimmerAt then
		self.shimmerAt = now + (if Prefs.Values.reducedLight then 0.5 else 0.2)
		for _, entry in entries do
			Factory.shimmer(entry.rig, now)
		end
	end
end

return Animator
