--!strict
-- Short-lived shapes: shock rings, warning circles, tracers, sparks, confetti and floating numbers.
-- Everything comes from a fixed pool, so heavy fights reuse parts instead of creating them.

local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Prefs = require(script.Parent.Parent.Accessibility.Prefs)
local Ui = require(script.Parent.Parent.Ui.Ui)

local Fx = {}
Fx.__index = Fx

local POOL = 96
local HIDDEN = CFrame.new(0, -500, 0)
local FLAT = CFrame.Angles(0, 0, math.pi / 2)

type Live = { part: Part, born: number, life: number, update: (Part, number, number) -> CFrame?, done: (() -> ())? }

function Fx.new(app: any)
	local folder = Instance.new("Folder")
	folder.Name = "STFEffects"
	folder.Parent = Workspace
	local self = setmetatable({
		app = app,
		folder = folder,
		free = {} :: { Part },
		made = 0,
		live = {} :: { Live },
		emitters = {} :: { [string]: { at: Attachment, emitter: ParticleEmitter } },
		popups = {} :: { any },
	}, Fx)
	app.animator:onStep(function(now: number, _dt: number, parts: { BasePart }, frames: { CFrame })
		self:step(now, parts, frames)
	end)
	return self
end

local function fresh(self: any): Part?
	local part = table.remove(self.free)
	if part then
		return part
	end
	if self.made >= (if Prefs.lowFx() then POOL / 2 else POOL) then
		return nil
	end
	self.made += 1
	local made = Instance.new("Part")
	made.Anchored = true
	made.CanCollide = false
	made.CanTouch = false
	made.CanQuery = false
	made.CastShadow = false
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.CFrame = HIDDEN
	made.Parent = self.folder
	return made
end

export type Look = { shape: Enum.PartType?, size: Vector3, color: Color3, material: Enum.Material?, alpha: number? }

-- `update` returns the frame for progress 0..1 and may change size or transparency. Returns false when the pool is empty.
function Fx.spawn(self: any, look: Look, life: number, update: (Part, number, number) -> CFrame?, done: (() -> ())?): boolean
	local part = fresh(self)
	if not part then
		if done then
			done()
		end
		return false
	end
	part.Shape = look.shape or Enum.PartType.Block
	part.Size = look.size
	part.Color = look.color
	part.Material = look.material or Enum.Material.Neon
	part.Transparency = look.alpha or 0
	table.insert(self.live, { part = part, born = os.clock(), life = life, update = update, done = done })
	return true
end

function Fx.step(self: any, now: number, parts: { BasePart }, frames: { CFrame })
	local live = self.live
	local index = 1
	while index <= #live do
		local entry = live[index]
		local u = (now - entry.born) / entry.life
		if u >= 1 then
			live[index] = live[#live]
			live[#live] = nil
			table.insert(parts, entry.part)
			table.insert(frames, HIDDEN)
			table.insert(self.free, entry.part)
			local done = entry.done :: (() -> ())?
			if done then
				done()
			end
		else
			local frame = entry.update(entry.part, math.max(0, u), now - entry.born)
			if frame then
				table.insert(parts, entry.part)
				table.insert(frames, frame)
			end
			index += 1
		end
	end
end

-- Shapes --------------------------------------------------------------------------------------------

-- Expanding flat ring (a thin disc that fades).
function Fx.ring(self: any, at: Vector3, radius: number, color: Color3, seconds: number?)
	self:spawn({ shape = Enum.PartType.Cylinder, size = Vector3.new(0.2, 1, 1), color = color, alpha = 0.45 }, seconds or 0.4, function(part: Part, u: number): CFrame?
		local width = radius * 2 * (0.25 + 0.75 * math.sqrt(u))
		part.Size = Vector3.new(0.2, width, width)
		part.Transparency = 0.4 + 0.6 * u
		return CFrame.new(at.X, math.max(0.3, at.Y + 0.3), at.Z) * FLAT
	end)
end

-- Danger circle on the floor: the outline is there from the start and the fill shows the time left.
function Fx.warning(self: any, at: Vector3, radius: number, seconds: number, color: Color3?)
	local tint = color or Ui.Theme.Danger
	local base = CFrame.new(at.X, math.max(0.28, at.Y + 0.28), at.Z) * FLAT
	self:spawn({ shape = Enum.PartType.Cylinder, size = Vector3.new(0.12, radius * 2, radius * 2), color = tint, alpha = 0.72, material = Enum.Material.SmoothPlastic }, seconds, function(): CFrame?
		return base
	end)
	self:spawn({ shape = Enum.PartType.Cylinder, size = Vector3.new(0.16, 1, 1), color = tint, alpha = 0.5 }, seconds, function(part: Part, u: number): CFrame?
		local width = math.max(0.2, radius * 2 * u)
		part.Size = Vector3.new(0.16, width, width)
		return base
	end)
end

function Fx.tracer(self: any, from: Vector3, to: Vector3, color: Color3, thickness: number?, seconds: number?)
	local length = (to - from).Magnitude
	if length < 0.2 then
		return
	end
	local frame = CFrame.lookAt((from + to) / 2, to)
	local wide = thickness or 0.25
	self:spawn({ size = Vector3.new(wide, wide, length), color = color, alpha = 0.1 }, seconds or 0.16, function(part: Part, u: number): CFrame?
		part.Transparency = 0.1 + 0.9 * u
		return frame
	end)
end

-- A ball that travels from one point to another, for foam darts and water drops.
function Fx.dart(self: any, from: Vector3, to: Vector3, color: Color3, size: number, speed: number, arc: number?)
	local distance = (to - from).Magnitude
	local seconds = math.max(0.06, distance / speed)
	self:spawn({ shape = Enum.PartType.Ball, size = Vector3.new(size, size, size), color = color, material = Enum.Material.SmoothPlastic }, seconds, function(_part: Part, u: number): CFrame?
		return CFrame.new(from:Lerp(to, u) + Vector3.new(0, (arc or 0) * 4 * u * (1 - u), 0))
	end)
end

-- Fan of short streaks for cone weapons.
function Fx.fan(self: any, from: Vector3, aim: Vector3, range: number, degrees: number, color: Color3)
	local count = Prefs.amount(7)
	for index = 1, count do
		local spread = math.rad(degrees) * ((index - 0.5) / count - 0.5)
		local direction = CFrame.Angles(0, spread, 0):VectorToWorldSpace(aim)
		self:dart(from + direction, from + direction * range, color, 0.55, 70)
	end
end

-- Pieces that fly out and fall.
function Fx.burst(self: any, at: Vector3, colors: { Color3 }, count: number, power: number, seconds: number?, shape: Enum.PartType?)
	local life = seconds or 0.8
	for index = 1, Prefs.amount(count) do
		local angle = index * 2.399
		local lift = 0.5 + (index * 0.377) % 1
		local velocity = Vector3.new(math.cos(angle), lift * 1.6, math.sin(angle)) * power * (0.6 + (index * 0.731) % 0.6)
		local size = 0.3 + (index * 0.53) % 0.35
		self:spawn({
			shape = shape or Enum.PartType.Block,
			size = if shape == Enum.PartType.Ball then Vector3.new(size, size, size) else Vector3.new(size, size * 0.3, size * 1.4),
			color = colors[(index - 1) % #colors + 1],
			material = Enum.Material.SmoothPlastic,
		}, life * (0.75 + (index * 0.19) % 0.4), function(part: Part, u: number, t: number): CFrame?
			part.Transparency = math.max(0, u * 2 - 1)
			return CFrame.new(at + velocity * t + Vector3.new(0, -18 * t * t, 0)) * CFrame.Angles(t * 7 + index, t * 5, index)
		end)
	end
end

-- A round firework: bright balls fly out to a sphere, slow down, droop and fade.
function Fx.bloom(self: any, at: Vector3, colors: { Color3 }, count: number, radius: number, seconds: number)
	local total = Prefs.amount(count)
	for index = 1, total do
		-- Even spread over a sphere.
		local y = 1 - (index - 0.5) / total * 2
		local flat = math.sqrt(1 - y * y)
		local angle = index * 2.399963
		local outward = Vector3.new(math.cos(angle) * flat, y, math.sin(angle) * flat)
		local size = radius * (0.09 + (index * 0.53) % 0.05)
		self:spawn({
			shape = Enum.PartType.Ball,
			size = Vector3.new(size, size, size),
			color = colors[(index - 1) % #colors + 1],
			material = Enum.Material.Neon,
		}, seconds, function(part: Part, u: number): CFrame?
			part.Transparency = Prefs.light(1) < 1 and 0.4 + u * 0.6 or math.max(0, u * 1.7 - 0.7)
			return CFrame.new(at + outward * radius * (1 - (1 - u) ^ 3) + Vector3.new(0, -radius * 0.35 * u * u, 0))
		end)
	end
end

-- Engine particles for smoke and sparkle; one emitter per look.
function Fx.puff(self: any, at: Vector3, color: Color3, count: number, kind: string?)
	local name = kind or "smoke"
	local entry = self.emitters[name]
	if not entry then
		local holder = Instance.new("Part")
		holder.Name = "Emitter"
		holder.Anchored = true
		holder.CanCollide = false
		holder.CanTouch = false
		holder.CanQuery = false
		holder.Transparency = 1
		holder.Size = Vector3.new(1, 1, 1)
		holder.CFrame = CFrame.new()
		holder.Parent = self.folder
		local attachment = Instance.new("Attachment")
		attachment.Parent = holder
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Texture = if name == "smoke" then "rbxasset://textures/particles/smoke_main.dds" else "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Lifetime = NumberRange.new(0.5, 0.9)
		emitter.Speed = NumberRange.new(4, 9)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Drag = 3
		emitter.LightEmission = if name == "smoke" then 0.1 else 0.7
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, if name == "smoke" then 1.2 else 0.5), NumberSequenceKeypoint.new(1, if name == "smoke" then 3 else 0) })
		emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
		emitter.Parent = attachment
		entry = { at = attachment, emitter = emitter }
		self.emitters[name] = entry
	end
	entry.at.WorldPosition = at
	entry.emitter.Color = ColorSequence.new(color)
	entry.emitter:Emit(Prefs.amount(count))
end

-- Text that rises above a spot. Used for coins and rewards, never for damage numbers.
function Fx.popup(self: any, at: Vector3, text: string, color: Color3)
	local popup = table.remove(self.popups)
	if not popup then
		local anchor = Instance.new("Part")
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanTouch = false
		anchor.CanQuery = false
		anchor.Transparency = 1
		anchor.Size = Vector3.new(0.2, 0.2, 0.2)
		anchor.Parent = self.folder
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(160, 34)
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		gui.MaxDistance = 90
		gui.Adornee = anchor
		gui.Parent = anchor
		popup = { anchor = anchor, gui = gui, label = Ui.text(gui, "", UDim2.fromScale(1, 1), nil, { px = 24, align = "center", bold = true, stroke = true }) }
	end
	Ui.setText(popup.label, text, color)
	popup.gui.Enabled = true
	popup.anchor.CFrame = CFrame.new(at)
	local born = os.clock()
	task.spawn(function()
		while os.clock() - born < 1 do
			task.wait()
			popup.anchor.CFrame = CFrame.new(at + Vector3.new(0, (os.clock() - born) * 3, 0))
		end
		popup.gui.Enabled = false
		table.insert(self.popups, popup)
	end)
end

Fx.PoolSize = POOL
Fx.ProductLimit = Config.Client.ProductPool

return Fx
