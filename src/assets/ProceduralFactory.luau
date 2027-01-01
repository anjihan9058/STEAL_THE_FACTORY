--!strict
-- Turns blueprints into anchored, collision-free Parts and animates them in bulk.

local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)
local Models = require(script.Parent.Models)

type Blueprint = Kit.Blueprint

export type Look = {
	mutation: string?,
	seat: Color3?,
	a: Color3?,
	b: Color3?,
	ghost: number?, -- extra transparency for holograms
	shadows: boolean?,
}

export type Rig = {
	model: Model,
	blueprint: Blueprint,
	parts: { BasePart },
	shown: { boolean },
	frames: { CFrame },
	moving: { boolean },
	bend: { [string]: CFrame },
	origin: CFrame,
	level: number, -- 1 near, 2 middle, 3 far
	skin: Palette.Skin?,
	base: { Color3 },
	seed: number,
	workAt: number,
	workFor: number,
	bornAt: number,
	hidden: number,
}

local Factory = {}

local MATERIALS: { [string]: Enum.Material } = {
	plastic = Enum.Material.SmoothPlastic,
	neon = Enum.Material.Neon,
	glass = Enum.Material.Glass,
	metal = Enum.Material.SmoothPlastic,
	ice = Enum.Material.Ice,
	rock = Enum.Material.Slate,
	fabric = Enum.Material.Fabric,
	wood = Enum.Material.Wood,
}
local SKIN_MATERIALS: { [string]: Enum.Material } = {
	metal = Enum.Material.Metal,
	glass = Enum.Material.Glass,
	rock = Enum.Material.CrackedLava,
	ice = Enum.Material.Ice,
	neonedge = Enum.Material.Plastic,
}

local function resolve(name: string, look: Look): Color3
	if name == "seat" then
		return look.seat or Palette.color("mint")
	elseif name == "a" or name == "env:a" then
		return look.a or Palette.color("porcelain")
	elseif name == "b" or name == "env:b" then
		return look.b or Palette.color("mint")
	end
	local tier = string.match(name, "^tier:(.+)")
	if tier then
		return Palette.Tiers[tier] or Palette.Tiers.common
	end
	return Palette.color(name)
end
Factory.resolve = resolve

-- One Part for one blueprint entry.
function Factory.part(entry: Kit.Part, look: Look, order: number): BasePart
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = look.shadows == true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = entry.size
	local stretched = false
	if entry.shape == "cyl" then
		part.Shape = Enum.PartType.Cylinder
	elseif entry.shape == "wedge" then
		part.Shape = Enum.PartType.Wedge
	elseif entry.shape == "ball" then
		local size = entry.size
		if math.abs(size.X - size.Y) < 0.01 and math.abs(size.X - size.Z) < 0.01 then
			part.Shape = Enum.PartType.Ball
		else
			-- Ball parts cannot be stretched, a sphere mesh can.
			stretched = true
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
	end
	local skin = if look.mutation and not entry.keep then Palette.Skins[look.mutation] else nil
	part.Color = Palette.skinned(resolve(entry.color, look), skin, order)
	local material = MATERIALS[entry.mat] or Enum.Material.SmoothPlastic
	local reflect = if entry.mat == "metal" then 0.12 else 0
	if skin then
		if entry.mat ~= "neon" and skin.material and not stretched then
			material = SKIN_MATERIALS[skin.material] or material
		end
		reflect = math.max(reflect, skin.reflect)
	end
	part.Material = material
	part.Reflectance = reflect
	part.Transparency = math.clamp(entry.alpha + (look.ghost or 0), 0, 1)
	return part
end

local function movingJoints(blueprint: Blueprint): { boolean }
	local moving = {}
	for index, joint in blueprint.joints do
		moving[index] = #joint.motions > 0 or (joint.parent > 0 and moving[joint.parent])
	end
	return moving
end

local serial = 0

-- Common record for procedural and imported bodies.
function Factory.wrap(blueprint: Blueprint, model: Model, parts: { BasePart }, shown: { boolean }, base: { Color3 }, skin: Palette.Skin?, origin: CFrame): Rig
	serial += 1
	return {
		model = model,
		blueprint = blueprint,
		parts = parts,
		shown = shown,
		frames = Kit.pose(blueprint, 0, 0, 1),
		moving = movingJoints(blueprint),
		bend = {},
		origin = origin,
		level = 1,
		skin = skin,
		base = base,
		seed = serial * 0.37,
		workAt = -10,
		workFor = 0.5,
		bornAt = -10,
		hidden = 0,
	}
end

function Factory.build(blueprint: Blueprint, look: Look?, origin: CFrame?): Rig
	local style: Look = look or {}
	local model = Instance.new("Model")
	model.Name = blueprint.id
	local parts, shown, base = {}, {}, {}
	local at = origin or CFrame.new()
	local frames = Kit.pose(blueprint, 0, 0, 1)
	for index, entry in blueprint.parts do
		local part = Factory.part(entry, style, index)
		part.CFrame = at * frames[entry.joint] * entry.cf
		part.Parent = model
		parts[index] = part
		shown[index] = true
		base[index] = part.Color
	end
	return Factory.wrap(blueprint, model, parts, shown, base, if style.mutation then Palette.Skins[style.mutation] else nil, at)
end

-- Extra rotation for a named joint, used for walking, swinging and lever pulls.
function Factory.bend(rig: Rig, joint: string, turn: CFrame?)
	rig.bend[joint] = turn
end

-- 1 keeps everything, 2 drops small details, 3 keeps the outline and stops moving.
function Factory.setLevel(rig: Rig, level: number)
	if rig.level == level then
		return
	end
	rig.level = level
	for index, entry in rig.blueprint.parts do
		local show = level == 1 or not entry.detail
		if entry.from and entry.to then
			show = level >= entry.from and level <= entry.to
		end
		if rig.shown[index] ~= show then
			rig.shown[index] = show
			rig.parts[index].Parent = if show then rig.model else nil
		end
	end
end

function Factory.produce(rig: Rig, now: number, seconds: number?)
	rig.workAt = now
	rig.workFor = seconds or 0.5
end

function Factory.arrive(rig: Rig, now: number)
	rig.bornAt = now
end

local ARRIVE = 0.9
-- Writes the current pose into two flat arrays for Workspace:BulkMoveTo.
function Factory.pose(rig: Rig, now: number, parts: { BasePart }, frames: { CFrame }, force: boolean?)
	local time = now + rig.seed
	local since = now - rig.workAt
	local work = if since >= 0 and since < rig.workFor then math.sin(since / rig.workFor * math.pi) else 0
	local age = now - rig.bornAt
	local origin = rig.origin
	local gain = 1
	if age >= 0 and age < ARRIVE then
		-- Arrive: drops in, turns once and overshoots a little.
		local u = age / ARRIVE
		local drop = (1 - u) ^ 2 * 7 * math.abs(math.cos(u * math.pi * 1.5))
		origin *= CFrame.new(0, drop, 0) * CFrame.Angles(0, (1 - u) ^ 2 * math.pi * 2, 0)
		gain = 1 + (1 - u) * 2
		force = true
		work = math.max(work, math.sin(u * math.pi))
	elseif age >= ARRIVE and age < ARRIVE + 0.2 then
		force = true
	end
	local skin = rig.skin
	if skin then
		if skin.anim == "shiver" then
			origin *= CFrame.new(math.sin(time * 37) * 0.015, 0, 0)
			force = true
		elseif skin.anim == "glitch" then
			local slot = math.floor(time * 6)
			if slot % 7 == 0 then
				origin *= CFrame.new((slot * 13 % 5 - 2) * 0.09, 0, (slot * 7 % 5 - 2) * 0.05)
			end
			force = true
		elseif skin.anim == "drift" then
			origin *= CFrame.new(0, math.sin(time * 0.9) * 0.12 + 0.1, 0) * CFrame.Angles(0, math.sin(time * 0.4) * 0.12, 0)
			force = true
		end
	end
	local moving = rig.moving
	local bend = if next(rig.bend) then rig.bend else nil
	if bend then
		force = true
	end
	local joints = Kit.pose(rig.blueprint, time, work, gain, rig.frames, bend)
	for index, entry in rig.blueprint.parts do
		if rig.shown[index] and (force or moving[entry.joint]) then
			local slot = #parts + 1
			parts[slot] = rig.parts[index]
			frames[slot] = origin * joints[entry.joint] * entry.cf
		end
	end
end

-- Surface animation for mutations, a few times per second.
function Factory.shimmer(rig: Rig, now: number)
	local skin = rig.skin
	if not skin or rig.level > 1 then
		return
	end
	local time = now + rig.seed
	for index, part in rig.parts do
		local entry = rig.blueprint.parts[index]
		if rig.shown[index] and not entry.keep then
			if skin.anim == "rainbow" then
				local _, _, value = rig.base[index]:ToHSV()
				if value > 0.35 then
					part.Color = Color3.fromHSV((index * 0.061 + time * 0.12) % 1, 0.5, 1)
				end
			elseif skin.anim == "ember" and index % 3 == 0 then
				part.Color = rig.base[index]:Lerp(skin.glow, 0.35 + 0.35 * math.sin(time * 2.4 + index))
			elseif skin.anim == "gleam" then
				part.Reflectance = skin.reflect + 0.15 * math.max(0, math.sin(time * 1.6 + part.Position.Y))
			elseif skin.anim == "glint" then
				part.Reflectance = skin.reflect + 0.25 * math.max(0, math.sin(time * 2.2 + index * 0.7))
			elseif skin.anim == "drift" and index % 4 == 0 then
				part.Color = rig.base[index]:Lerp(skin.glow, 0.3 + 0.3 * math.sin(time * 1.3 + index))
			elseif skin.anim == "glitch" and index % 5 == math.floor(time * 5) % 5 then
				part.Color = if part.Color == rig.base[index] then skin.glow else rig.base[index]
			end
		end
	end
end

-- Local see-through mode, used when a big model hides the lever.
function Factory.fade(rig: Rig, amount: number)
	if rig.hidden == amount then
		return
	end
	rig.hidden = amount
	for _, part in rig.parts do
		part.LocalTransparencyModifier = amount
	end
end

function Factory.destroy(rig: Rig)
	for _, part in rig.parts do
		part:Destroy()
	end
	rig.model:Destroy()
end

-- Static copy for map pieces and icons.
function Factory.still(blueprint: Blueprint, look: Look?, origin: CFrame, parent: Instance): Model
	local rig = Factory.build(blueprint, look, origin)
	rig.model.Parent = parent
	return rig.model
end

Factory.Models = Models

return Factory
