--!strict
-- One lookup for every blueprint. Results are cached because blueprints never change.

local Kit = require(script.Parent.Kit)
local Products = require(script.Parent.Products)
local WeaponModels = require(script.Parent.WeaponModels)
local Landmarks = require(script.Parent.Landmarks)
local Decor = require(script.Parent.Decor)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalogs = require(Shared.Catalogs)

type Blueprint = Kit.Blueprint

local Models = {}

-- Bodies that do not fit a slot: shown small on the pedestal and once at full size above the factory.
Models.Large = { F43 = true, F57 = true, F58 = true, F60 = true } :: { [string]: boolean }
Models.SlotSize = Vector3.new(5.5, 6, 5.5)

local builders: { [string]: (k: any) -> () } = {}
for _, family in
	{
		require(script.Parent.Producers.Animals),
		require(script.Parent.Producers.Machines),
		require(script.Parent.Producers.Robots),
		require(script.Parent.Producers.Giants),
		require(script.Parent.Producers.Orbs),
		require(script.Parent.Producers.Whales),
		require(script.Parent.Producers.Specials),
	}
do
	for id, build in family do
		builders[id] = build
	end
end
Models.Producers = builders

local cache: { [string]: Blueprint } = {}
local function cached(key: string, make: () -> Blueprint): Blueprint
	local found = cache[key]
	if not found then
		found = make()
		cache[key] = found
	end
	return found
end

-- Uniform copy of a blueprint, for holograms and icons.
function Models.scaled(blueprint: Blueprint, scale: number, offset: Vector3): Blueprint
	local joints = {}
	for index, joint in blueprint.joints do
		local motions = {}
		for _, motion in joint.motions do
			local copy = table.clone(motion)
			if copy.kind == "bob" or copy.kind == "press" then
				copy.amount *= scale
			end
			table.insert(motions, copy)
		end
		local pivot = CFrame.new(joint.pivot.Position * scale) * joint.pivot.Rotation
		if index == 1 then
			pivot = CFrame.new(offset) * pivot
		end
		joints[index] = { name = joint.name, parent = joint.parent, pivot = pivot, motions = motions }
	end
	local parts = {}
	for index, part in blueprint.parts do
		local copy = table.clone(part)
		copy.size = part.size * scale
		copy.cf = CFrame.new(part.cf.Position * scale) * part.cf.Rotation
		parts[index] = copy
	end
	return { id = blueprint.id, parts = parts, joints = joints, low = blueprint.low * scale + offset, high = blueprint.high * scale + offset }
end

-- The body alone, at its authored size.
function Models.body(id: string): Blueprint
	return cached("body:" .. id, function()
		local k = Kit.new(id)
		local build = builders[id]
		if not build then
			error("no model for " .. id)
		end
		build(k)
		return Kit.finish(k)
	end)
end

-- What stands in a slot: pedestal plus a body that fits.
function Models.producer(id: string): Blueprint
	return cached("slot:" .. id, function()
		local producer = Catalogs.producer(id)
		local tier = if producer then producer.tier else "common"
		local k = Kit.new(id)
		k:base(tier)
		if not Models.Large[id] then
			builders[id](k)
			return Kit.finish(k)
		end
		local pedestal = Kit.finish(k)
		local body = Models.body(id)
		local size = body.high - body.low
		local scale = math.min(4.9 / size.X, 4.6 / size.Y, 5.1 / size.Z)
		local middle = (body.high + body.low) / 2
		local small = Models.scaled(body, scale, Vector3.new(-middle.X * scale, 0.95 - body.low.Y * scale, -middle.Z * scale))
		local joints = table.clone(pedestal.joints)
		local parts = table.clone(pedestal.parts)
		local shift = #joints
		for _, joint in small.joints do
			table.insert(joints, { name = "b:" .. joint.name, parent = if joint.parent > 0 then joint.parent + shift else 1, pivot = joint.pivot, motions = joint.motions })
		end
		for _, part in small.parts do
			local copy = table.clone(part)
			copy.joint += shift
			table.insert(parts, copy)
		end
		return {
			id = id,
			parts = parts,
			joints = joints,
			low = Vector3.new(math.min(small.low.X, pedestal.low.X), 0, math.min(small.low.Z, pedestal.low.Z)),
			high = Vector3.new(math.max(small.high.X, pedestal.high.X), small.high.Y, math.max(small.high.Z, pedestal.high.Z)),
		}
	end)
end

local function simple(prefix: string, source: { [string]: (k: any) -> () }): (id: string) -> Blueprint
	return function(id: string): Blueprint
		return cached(prefix .. id, function()
			local k = Kit.new(id)
			local build = source[id]
			if not build then
				error("no model for " .. prefix .. id)
			end
			build(k)
			return Kit.finish(k)
		end)
	end
end

Models.product = simple("product:", Products)
Models.weapon = simple("weapon:", WeaponModels)
Models.landmark = simple("landmark:", Landmarks)
Models.decor = simple("decor:", Decor)

return Models
