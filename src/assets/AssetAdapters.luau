--!strict
-- Chooses between an approved imported mesh and the procedural model of the same id.
-- An imported model is one MeshPart per joint, so it moves with exactly the same motions.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetManifest = require(Shared.AssetManifest)
local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)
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

local function adopt(source: Instance, blueprint: Kit.Blueprint, look: Factory.Look, at: CFrame): Factory.Rig?
	local clone = source:Clone()
	strip(clone)
	local jointOf: { [string]: number } = {}
	for index, joint in blueprint.joints do
		jointOf[joint.name] = index
	end
	local rest = Kit.pose(blueprint, 0, 0, 0)
	local pivot = if clone:IsA("PVInstance") then clone:GetPivot() else CFrame.new()
	local model = Instance.new("Model")
	model.Name = blueprint.id
	local skin = if look.mutation then Palette.Skins[look.mutation] else nil
	local entries, parts, shown, base = {}, {}, {}, {}
	for _, child in clone:GetDescendants() do
		if child:IsA("BasePart") then
			local joint = jointOf[child.Name] or 1
			local index = #parts + 1
			child.Anchored = true
			child.CanCollide = false
			child.CanTouch = false
			child.CanQuery = false
			child.CastShadow = look.shadows == true
			child.Color = Palette.skinned(child.Color, skin, index)
			child.Transparency = math.clamp(child.Transparency + (look.ghost or 0), 0, 1)
			entries[index] = {
				shape = "box",
				size = child.Size,
				cf = rest[joint]:Inverse() * pivot:Inverse() * child.CFrame,
				color = "white",
				mat = "plastic",
				alpha = child.Transparency,
				joint = joint,
				detail = child:GetAttribute("Detail") == true,
				keep = false,
			}
			parts[index], shown[index], base[index] = child, true, child.Color
		end
	end
	if #parts == 0 then
		return nil
	end
	local shape: Kit.Blueprint = { id = blueprint.id, parts = entries :: any, joints = blueprint.joints, low = blueprint.low, high = blueprint.high }
	for index, part in parts do
		part.CFrame = at * rest[(entries[index] :: any).joint] * (entries[index] :: any).cf
		part.Parent = model
	end
	return Factory.wrap(shape, model, parts, shown, base, skin, at)
end

function AssetAdapters.build(group: Group, id: string, look: Factory.Look?, origin: CFrame?): Factory.Rig
	local blueprint = AssetAdapters.blueprint(group, id)
	local source = imported(group, id)
	if source then
		local rig = adopt(source, blueprint, look or {}, origin or CFrame.new())
		if rig then
			return rig
		end
	end
	return Factory.build(blueprint, look, origin)
end

return AssetAdapters
