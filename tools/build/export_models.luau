-- Writes every blueprint as plain numbers: lune run tools/build/export_models [output.json]
-- Used by the picture check, by tools/blender and by the triangle report.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Runtime = require("../../tests/harness/Runtime")

local rt = Runtime.new()
local Models = rt:assets("Models")
local Palette = rt:assets("Palette")
local Kit = rt:assets("Kit")
local Catalogs = rt:shared("Catalogs")
local Landmarks = rt:assets("Landmarks")
local WeaponModels = rt:assets("WeaponModels")
local Decor = rt:assets("Decor")
local Cosmetics = rt:shared("Catalogs").Cosmetics or rt:shared("Catalogs/Cosmetics")
local tint = {}

local function color(name)
	if tint[name] then
		return tint[name]
	end
	local tier = string.match(name, "^tier:(.+)")
	local value = if tier then Palette.Tiers[tier] elseif name == "env:a" then Palette.color("porcelain") elseif name == "env:b" then Palette.color("mint") else Palette.color(name)
	return { math.floor(value.R * 255 + 0.5), math.floor(value.G * 255 + 0.5), math.floor(value.B * 255 + 0.5) }
end
local function round(value)
	return math.floor(value * 10_000 + 0.5) / 10_000
end
local function export(blueprint)
	local frames = Kit.pose(blueprint, 0, 0, 1)
	local parts = {}
	for index, part in blueprint.parts do
		local frame = frames[part.joint] * part.cf
		local m = { frame:GetComponents() }
		for at, value in m do
			m[at] = round(value)
		end
		parts[index] = { s = part.shape, z = { round(part.size.X), round(part.size.Y), round(part.size.Z) }, m = m, c = color(part.color), t = part.mat, a = part.alpha, j = part.joint, d = part.detail, n = part.color }
	end
	local joints = {}
	for index, joint in blueprint.joints do
		local p = frames[index].Position
		joints[index] = { name = joint.name, parent = joint.parent, at = { round(p.X), round(p.Y), round(p.Z) } }
	end
	return { id = blueprint.id, parts = parts, joints = joints, low = { blueprint.low.X, blueprint.low.Y, blueprint.low.Z }, high = { blueprint.high.X, blueprint.high.Y, blueprint.high.Z } }
end

local out = { producers = {}, bodies = {}, products = {}, weapons = {}, landmarks = {}, decor = {} }
for _, producer in Catalogs.Producers do
	table.insert(out.producers, export(Models.producer(producer.id)))
	table.insert(out.products, export(Models.product(producer.id)))
	if Models.Large[producer.id] then
		table.insert(out.bodies, export(Models.body(producer.id)))
	end
end
local function sorted(source)
	local keys = {}
	for key in source do
		table.insert(keys, key)
	end
	table.sort(keys)
	return keys
end
for _, id in sorted(WeaponModels) do
	table.insert(out.weapons, export(Models.weapon(id)))
end
for _, id in sorted(Landmarks) do
	table.insert(out.landmarks, export(Models.landmark(id)))
end
for _, id in sorted(Decor) do
	local cosmetic = Cosmetics.get(id)
	local badge = string.match(id, "^badge_(.+)")
	tint = { a = cosmetic and cosmetic.a or { 230, 241, 232 }, b = cosmetic and cosmetic.b or { 134, 216, 194 } }
	for _, seat in Palette.Seats do
		if seat.shape == badge then
			tint.seat = { math.floor(seat.color.R * 255), math.floor(seat.color.G * 255), math.floor(seat.color.B * 255) }
		end
	end
	table.insert(out.decor, export(Models.decor(id)))
end
local path = process.args[1] or "build/models.json"
if not fs.isDir("build") then
	fs.writeDir("build")
end
fs.writeFile(path, serde.encode("json", out))
local count = 0
for _, group in out do
	count += #group
end
print(`{count} models -> {path}`)
