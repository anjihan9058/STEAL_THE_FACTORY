--!strict
-- Chooses between an approved imported mesh and the procedural model of the same id.
-- An imported model has its own MeshParts for every joint, so it moves with exactly the same motions.
-- tools/blender/build_meshes.py names them: joint[__seat|__a|__b][__neon|__glass][__L1|__L2].

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetManifest = require(Shared.AssetManifest)
local Kit = require(script.Parent.Kit)
local Models = require(script.Parent.Models)
local Factory = require(script.Parent.ProceduralFactory)

local AssetAdapters = {}

export type Group = "producer" | "body" | "product" | "weapon" | "landmark" | "decor"

-- "missing" lists approved rows whose model was not found. Low-quality mode is a separate setting and never counted here.
AssetAdapters.Report = { imported = 0, procedural = 0, missing = {} :: { string } }

local noted: { [string]: boolean } = {}
local function note(kind: string, key: string)
	if noted[key] then
		return
	end
	noted[key] = true
	if kind == "imported" then
		AssetAdapters.Report.imported += 1
	else
		AssetAdapters.Report.procedural += 1
		if kind == "missing" then
			table.insert(AssetAdapters.Report.missing, key)
			warn("[STF] approved model is not in the place, using the procedural one: " .. key)
		end
	end
end

function AssetAdapters.blueprint(group: Group, id: string): Kit.Blueprint
	return (Models :: any)[group](id)
end

local function imported(group: string, id: string): Instance?
	local key = group .. "/" .. id
	if not AssetManifest.usable(AssetManifest.Models[key]) then
		note("procedural", key)
		return nil
	end
	local root = ReplicatedStorage:FindFirstChild("STFImported")
	local folder = if root then root:FindFirstChild(group) else nil
	local model = if folder then folder:FindFirstChild(id) else nil
	if not model then
		note("missing", key)
		return nil
	end
	note("imported", key)
	return model
end

-- Scripts never travel with an outside model.
local function strip(model: Instance)
	for _, child in model:GetDescendants() do
		if child:IsA("LuaSourceContainer") then
			child:Destroy()
		end
	end
end

-- The same spelling as in tools/blender/build_meshes.py.
function AssetAdapters.meshName(joint: string): string
	return (string.gsub(string.gsub(joint, "-", "m"), "[^%w]", "_"))
end

local FINISH: { [string]: Enum.Material } = { neon = Enum.Material.Neon, glass = Enum.Material.Glass }

local function adopt(source: Instance, blueprint: Kit.Blueprint, look: Factory.Look, at: CFrame): Factory.Rig?
	local clone = source:Clone()
	strip(clone)
	local jointOf: { [string]: number } = {}
	for index, joint in blueprint.joints do
		jointOf[AssetAdapters.meshName(joint.name)] = index
	end
	-- Exported in the resting pose, so every mesh is stored relative to its resting joint.
	local rest = Kit.pose(blueprint, 0, 0, 1)
	local pivot = if clone:IsA("PVInstance") then clone:GetPivot() else CFrame.new()
	local model = Instance.new("Model")
	model.Name = blueprint.id
	local entries: { any }, parts: { BasePart }, shown: { boolean }, base: { Color3 } = {}, {}, {}, {}
	local last = 1
	for _, child in clone:GetDescendants() do
		if child:IsA("BasePart") then
			local words = string.split(child.Name, "__")
			local joint = jointOf[words[1]]
			if not joint then
				continue
			end
			local index = #parts + 1
			local level, tint, finish = 1, nil :: string?, nil :: string?
			for word = 2, #words do
				local text = words[word]
				if text == "L1" or text == "L2" then
					level = if text == "L1" then 2 else 3
				elseif FINISH[text] then
					finish = text
				else
					tint = text
				end
			end
			last = math.max(last, level)
			child.Anchored = true
			child.CanCollide = false
			child.CanTouch = false
			child.CanQuery = false
			child.CastShadow = look.shadows == true
			if finish then
				child.Material = FINISH[finish]
			end
			if tint then
				child.Color = Factory.resolve(tint, look)
				if child:IsA("MeshPart") then
					child.TextureID = ""
				end
			end
			child.Transparency = math.clamp((if finish == "glass" then 0.35 else child.Transparency) + (look.ghost or 0), 0, 1)
			entries[index] = {
				shape = "box",
				size = child.Size,
				cf = rest[joint]:Inverse() * pivot:Inverse() * child.CFrame,
				color = if tint == "a" or tint == "b" then "env:" .. tint else "white",
				mat = "plastic",
				alpha = child.Transparency,
				joint = joint,
				detail = false,
				keep = false,
				from = level,
			}
			parts[index], shown[index], base[index] = child, level == 1, child.Color
		end
	end
	if #parts == 0 then
		return nil
	end
	for index, entry in entries do
		-- A file without simpler meshes keeps showing what it has.
		entry.to = if entry.from == last then 3 else entry.from
		local part = parts[index]
		part.CFrame = at * rest[entry.joint] * entry.cf
		part.Parent = if shown[index] then model else nil
	end
	local shape: Kit.Blueprint = { id = blueprint.id, parts = entries, joints = blueprint.joints, low = blueprint.low, high = blueprint.high }
	return Factory.wrap(shape, model, parts, shown, base, nil, at)
end

function AssetAdapters.build(group: Group, id: string, look: Factory.Look?, origin: CFrame?): Factory.Rig
	local blueprint = AssetAdapters.blueprint(group, id)
	-- Mutations recolour and animate every small part, which one shared colour sheet cannot do.
	local source = if look and look.mutation then nil else imported(group, id)
	if source then
		local rig = adopt(source, blueprint, look or {}, origin or CFrame.new())
		if rig then
			return rig
		end
	end
	return Factory.build(blueprint, look, origin)
end

local TONES: { [string]: string } = { ["env:a"] = "a", ["env:b"] = "b" }

-- Scenery that never moves: one level of detail. Parts that follow the factory theme carry the "Tone" attribute.
function AssetAdapters.still(group: Group, id: string, look: Factory.Look?, origin: CFrame, parent: Instance): Model
	local rig = AssetAdapters.build(group, id, look, origin)
	local themed = false
	for _, entry in AssetAdapters.blueprint(group, id).parts do
		themed = themed or TONES[entry.color] ~= nil
	end
	for index, entry in rig.blueprint.parts do
		local part = rig.parts[index]
		if part.Parent == nil and (entry.from or 1) > 1 then
			part:Destroy()
		elseif themed then
			part:SetAttribute("Tone", TONES[entry.color])
		end
	end
	rig.model.Parent = parent
	return rig.model
end

return AssetAdapters
