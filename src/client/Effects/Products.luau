--!strict
-- Products riding from a producer to the seller. At most 48 at once per client; income never depends on them.

local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Prefabs = game:GetService("ReplicatedStorage"):WaitForChild("Prefabs")
local Config = require(Shared.Config)
local AssetAdapters = require(Prefabs.AssetAdapters)
local Kit = require(Prefabs.Kit)
local Prefs = require(script.Parent.Parent.Accessibility.Prefs)

local Products = {}
Products.__index = Products

local HIDDEN = CFrame.new(0, -520, 0)

type Path = { from: Vector3, via: Vector3, to: Vector3, born: number, life: number, spin: number, done: ((Vector3) -> ())? }

function Products.new(app: any)
	local folder = Instance.new("Folder")
	folder.Name = "STFProducts"
	folder.Parent = Workspace
	local self = setmetatable({
		app = app,
		folder = folder,
		spare = {} :: { [string]: { any } },
		moving = {} :: { { rig: any, path: Path, offsets: { CFrame } } },
		made = 0,
		order = {} :: { string },
	}, Products)
	app.animator:onStep(function(now: number, _dt: number, parts: { BasePart }, frames: { CFrame })
		self:step(now, parts, frames)
	end)
	return self
end

function Products.limit(): number
	return if Prefs.lowFx() then math.floor(Config.Client.ProductPool / 3) else Config.Client.ProductPool
end

local function offsetsOf(rig: any): { CFrame }
	local joints = Kit.pose(rig.blueprint, 0, 0, 0)
	local offsets = {}
	for index, entry in rig.blueprint.parts do
		offsets[index] = joints[entry.joint] * entry.cf
	end
	return offsets
end

-- Reuses a resting model of the same product, or trades in the oldest resting one of another kind.
local function borrow(self: any, productId: string): any
	local bucket = self.spare[productId]
	if bucket and #bucket > 0 then
		return table.remove(bucket)
	end
	if self.made >= Config.Client.ProductPool then
		for id, list in self.spare do
			if #list > 0 then
				local old = table.remove(list)
				old.rig.model:Destroy()
				self.made -= 1
				if #list == 0 then
					self.spare[id] = nil
				end
				break
			end
		end
	end
	if self.made >= Config.Client.ProductPool then
		return nil
	end
	local rig = AssetAdapters.build("product", productId)
	rig.model.Parent = self.folder
	self.made += 1
	return { rig = rig, offsets = offsetsOf(rig) }
end

function Products.send(self: any, productId: string, from: Vector3, via: Vector3, to: Vector3, seconds: number, done: ((Vector3) -> ())?): boolean
	if #self.moving >= Products.limit() then
		return false
	end
	local body = borrow(self, productId)
	if not body then
		return false
	end
	table.insert(self.moving, {
		rig = body.rig,
		offsets = body.offsets,
		path = { from = from, via = via, to = to, born = os.clock(), life = seconds, spin = (#self.moving * 0.9) % 6, done = done },
	})
	return true
end

function Products.step(self: any, now: number, parts: { BasePart }, frames: { CFrame })
	local moving = self.moving
	local index = 1
	while index <= #moving do
		local entry = moving[index]
		local path: Path = entry.path
		local u = (now - path.born) / path.life
		if u >= 1 then
			moving[index] = moving[#moving]
			moving[#moving] = nil
			for _, part in entry.rig.parts do
				table.insert(parts, part)
				table.insert(frames, HIDDEN)
			end
			local id = entry.rig.blueprint.id
			local bucket = self.spare[id] or {}
			self.spare[id] = bucket
			table.insert(bucket, { rig = entry.rig, offsets = entry.offsets })
			if path.done then
				path.done(path.to)
			end
		else
			-- First a hop out of the machine, then a level ride to the seller.
			local at: Vector3
			if u < 0.25 then
				local v = u / 0.25
				at = path.from:Lerp(path.via, v) + Vector3.new(0, 4 * 1.6 * v * (1 - v), 0)
			else
				at = path.via:Lerp(path.to, (u - 0.25) / 0.75)
			end
			local base = CFrame.new(at) * CFrame.Angles(0, path.spin + u * 2, 0)
			for part, offset in entry.offsets do
				table.insert(parts, entry.rig.parts[part])
				table.insert(frames, base * offset)
			end
			index += 1
		end
	end
end

return Products
