--!strict
-- A small modelling language. Producers, weapons, machines and products are described as plain data
-- (parts, joints and motions), which the client turns into Parts, the tests inspect and Blender can rebuild.
--
-- Axes: +Y up, the front of every model looks toward -Z. Units are studs.

export type Shape = "box" | "ball" | "cyl" | "wedge"
export type Part = {
	shape: Shape,
	size: Vector3,
	cf: CFrame, -- relative to the joint
	color: string,
	mat: string, -- plastic | neon | glass | metal | ice | rock | fabric | wood
	alpha: number,
	joint: number,
	detail: boolean, -- left out on low detail
	keep: boolean, -- eyes, screens and lights keep their own colour in every mutation
	from: number?, -- imported meshes only: first and last distance level that shows this mesh
	to: number?,
}
export type Motion = {
	kind: string, -- bob | spin | rock | sway | press | kick
	axis: string,
	amount: number,
	period: number,
	phase: number,
}
export type Joint = { name: string, parent: number, pivot: CFrame, motions: { Motion } }
export type Blueprint = { id: string, parts: { Part }, joints: { Joint }, low: Vector3, high: Vector3 }

export type Options = {
	r: { number }?, -- rotation in degrees, XYZ order
	m: string?, -- material
	t: number?, -- transparency
	d: boolean?, -- detail only
	k: boolean?, -- keeps its colour in mutations
}

local Kit = {}
Kit.__index = Kit

local function rotation(r: { number }?): CFrame
	if not r then
		return CFrame.new()
	end
	return CFrame.fromEulerAnglesYXZ(math.rad(r[1] or 0), math.rad(r[2] or 0), math.rad(r[3] or 0))
end

function Kit.new(id: string)
	local root: Joint = { name = "root", parent = 0, pivot = CFrame.new(), motions = {} }
	return setmetatable({
		id = id,
		parts = {} :: { Part },
		joints = { root } :: { Joint },
		world = { CFrame.new() } :: { CFrame },
		names = { root = 1 } :: { [string]: number },
		current = 1,
	}, Kit)
end

-- Motions -------------------------------------------------------------------

function Kit.bob(amount: number, period: number, phase: number?): Motion
	return { kind = "bob", axis = "y", amount = amount, period = period, phase = phase or 0 }
end
function Kit.spin(axis: string, degreesPerSecond: number): Motion
	return { kind = "spin", axis = axis, amount = degreesPerSecond, period = 1, phase = 0 }
end
function Kit.rock(axis: string, degrees: number, period: number, phase: number?): Motion
	return { kind = "rock", axis = axis, amount = degrees, period = period, phase = phase or 0 }
end
-- Moves along an axis when something is produced.
function Kit.press(axis: string, distance: number): Motion
	return { kind = "press", axis = axis, amount = distance, period = 1, phase = 0 }
end
-- Turns around an axis when something is produced.
function Kit.kick(axis: string, degrees: number): Motion
	return { kind = "kick", axis = axis, amount = degrees, period = 1, phase = 0 }
end

-- Joints --------------------------------------------------------------------

-- Starts (or returns to) a moving group that turns around the given point.
function Kit.on(self: any, name: string, x: number?, y: number?, z: number?, motions: { Motion }?, parent: string?): any
	local index = self.names[name]
	if not index then
		local parentIndex = self.names[parent or "root"]
		if not parentIndex then
			error("unknown joint " .. tostring(parent), 2)
		end
		local at = CFrame.new(x or 0, y or 0, z or 0)
		index = #self.joints + 1
		self.joints[index] = { name = name, parent = parentIndex, pivot = self.world[parentIndex]:Inverse() * at, motions = motions or {} }
		self.world[index] = at
		self.names[name] = index
	end
	self.current = index
	return self
end

function Kit.root(self: any): any
	self.current = 1
	return self
end

-- Shapes: positions are always in model space ---------------------------------

local function add(self: any, shape: Shape, cf: CFrame, size: Vector3, color: string, options: Options?)
	local o: Options = options or {}
	table.insert(self.parts, {
		shape = shape,
		size = size,
		cf = self.world[self.current]:Inverse() * cf,
		color = color,
		mat = o.m or "plastic",
		alpha = o.t or 0,
		joint = self.current,
		detail = o.d == true,
		keep = o.k == true,
	} :: Part)
	return self
end

function Kit.box(self: any, x: number, y: number, z: number, sx: number, sy: number, sz: number, color: string, options: Options?): any
	return add(self, "box", CFrame.new(x, y, z) * rotation(options and options.r), Vector3.new(sx, sy, sz), color, options)
end

function Kit.ball(self: any, x: number, y: number, z: number, sx: number, sy: number, sz: number, color: string, options: Options?): any
	return add(self, "ball", CFrame.new(x, y, z) * rotation(options and options.r), Vector3.new(sx, sy, sz), color, options)
end

-- Slope rises from the front (-Z) bottom edge to the back (+Z) top edge.
function Kit.wedge(self: any, x: number, y: number, z: number, sx: number, sy: number, sz: number, color: string, options: Options?): any
	return add(self, "wedge", CFrame.new(x, y, z) * rotation(options and options.r), Vector3.new(sx, sy, sz), color, options)
end

local UP = CFrame.Angles(0, 0, math.pi / 2)
-- Upright cylinder unless turned by options.r.
function Kit.cyl(self: any, x: number, y: number, z: number, diameter: number, height: number, color: string, options: Options?): any
	return add(self, "cyl", CFrame.new(x, y, z) * rotation(options and options.r) * UP, Vector3.new(height, diameter, diameter), color, options)
end

-- Tapered stack of discs; points along its own +Y.
function Kit.cone(self: any, x: number, y: number, z: number, diameter: number, height: number, color: string, options: Options?, steps: number?): any
	local count = steps or 3
	local frame = CFrame.new(x, y, z) * rotation(options and options.r)
	for index = 1, count do
		local span = height / count
		local width = diameter * (1 - (index - 0.55) / count)
		add(self, "cyl", frame * CFrame.new(0, -height / 2 + span * (index - 0.5), 0) * UP, Vector3.new(span, width, width), color, options)
	end
	return self
end

-- A standing hoop made of short bars. Lies flat (around Y) unless turned.
function Kit.ring(self: any, x: number, y: number, z: number, diameter: number, thick: number, color: string, options: Options?, count: number?): any
	local n = count or 12
	local frame = CFrame.new(x, y, z) * rotation(options and options.r)
	local radius = diameter / 2
	local length = 2 * radius * math.tan(math.pi / n) + thick * 0.35
	for index = 1, n do
		local turn = CFrame.Angles(0, (index - 1) / n * math.pi * 2, 0)
		add(self, "box", frame * turn * CFrame.new(0, 0, -radius), Vector3.new(length, thick, thick), color, options)
	end
	return self
end

-- A four-sided gem: two steep pyramids read from any side.
function Kit.crystal(self: any, x: number, y: number, z: number, width: number, height: number, color: string, options: Options?): any
	local o: Options = options or {}
	local frame = CFrame.new(x, y, z) * rotation(o.r)
	local half = width / 2
	for side = 0, 1 do
		local turn = CFrame.Angles(0, side * math.pi, 0)
		add(self, "wedge", frame * turn * CFrame.new(0, height * 0.3, -half / 2), Vector3.new(width * 0.72, height * 0.4, half), color, options)
		add(self, "wedge", frame * turn * CFrame.new(0, -height * 0.2, -half / 2) * CFrame.Angles(0, 0, math.pi), Vector3.new(width * 0.72, height * 0.6, half), color, options)
	end
	return self
end

-- Calls back for the left and the right side.
function Kit.pair(self: any, build: (side: number) -> ()): any
	build(-1)
	build(1)
	return self
end

function Kit.around(self: any, count: number, radius: number, build: (x: number, z: number, degrees: number, index: number) -> (), offset: number?): any
	for index = 1, count do
		local degrees = (index - 1) / count * 360 + (offset or 0)
		local angle = math.rad(degrees)
		build(-math.sin(angle) * radius, -math.cos(angle) * radius, degrees, index)
	end
	return self
end

-- Shared features -------------------------------------------------------------

-- Two glossy eyes on the front of a head.
function Kit.eyes(self: any, y: number, z: number, gap: number, size: number, color: string?): any
	return self:pair(function(side: number)
		self:ball(side * gap / 2, y, z, size, size * 1.15, size * 0.55, color or "navy", { k = true })
		self:ball(side * gap / 2 - size * 0.16, y + size * 0.26, z - size * 0.24, size * 0.34, size * 0.34, size * 0.2, "white", { k = true, d = true })
	end)
end

function Kit.legs(self: any, width: number, depth: number, height: number, thick: number, color: string, foot: string?): any
	for _, side in { -1, 1 } do
		for _, face in { -1, 1 } do
			self:cyl(side * width / 2, 0.5 + height / 2, face * depth / 2, thick, height, color)
			if foot then
				self:box(side * width / 2, 0.62, face * depth / 2 - thick * 0.15, thick * 1.05, 0.24, thick * 1.2, foot, { d = true })
			end
		end
	end
	return self
end

-- Pressure bottle that marks an animal as factory-born.
function Kit.canister(self: any, x: number, y: number, z: number, diameter: number, height: number, color: string, options: Options?): any
	self:cyl(x, y, z, diameter, height, color, options)
	local r = options and options.r
	local tip = CFrame.new(x, y, z) * rotation(r) * CFrame.new(0, height / 2 + 0.1, 0)
	add(self, "cyl", tip * UP, Vector3.new(0.22, diameter * 0.62, diameter * 0.62), "orange", nil)
	return self
end

-- Mint pedestal, navy seam, brass transport hoop, small gauge and a trim in the tier colour.
function Kit.base(self: any, tier: string): any
	self:root()
	self:cyl(0, 0.1, 0, 5.1, 0.2, "navy")
	self:cyl(0, 0.27, 0, 5.3, 0.16, "brass", { m = "metal" })
	self:cyl(0, 0.42, 0, 4.9, 0.16, "tier:" .. tier, { k = true })
	self:cyl(0, 0.5, 0, 4.5, 0.12, "porcelain")
	self:cyl(1.75, 0.55, -1.95, 0.72, 0.2, "slate", { r = { 62, -42, 0 }, d = true })
	self:cyl(1.79, 0.6, -2.0, 0.56, 0.2, "white", { r = { 62, -42, 0 }, d = true, k = true })
	self:box(1.83, 0.66, -2.05, 0.08, 0.22, 0.34, "danger", { r = { 28, -42, 20 }, d = true, k = true })
	return self
end

-- Finish ----------------------------------------------------------------------

function Kit.extent(part: Part, frame: CFrame): (Vector3, Vector3)
	local half = part.size / 2
	local r, u, l = frame.RightVector, frame.UpVector, frame.LookVector
	local reach = Vector3.new(
		math.abs(r.X) * half.X + math.abs(u.X) * half.Y + math.abs(l.X) * half.Z,
		math.abs(r.Y) * half.X + math.abs(u.Y) * half.Y + math.abs(l.Y) * half.Z,
		math.abs(r.Z) * half.X + math.abs(u.Z) * half.Y + math.abs(l.Z) * half.Z
	)
	return frame.Position - reach, frame.Position + reach
end

function Kit.finish(self: any): Blueprint
	local low = Vector3.new(math.huge, math.huge, math.huge)
	local high = -low
	for _, part: Part in self.parts do
		local a, b = Kit.extent(part, self.world[part.joint] * part.cf)
		low = Vector3.new(math.min(low.X, a.X), math.min(low.Y, a.Y), math.min(low.Z, a.Z))
		high = Vector3.new(math.max(high.X, b.X), math.max(high.Y, b.Y), math.max(high.Z, b.Z))
	end
	return { id = self.id, parts = self.parts, joints = self.joints, low = low, high = high }
end

-- Pose ------------------------------------------------------------------------

local TAU = math.pi * 2
local function turn(axis: string, angle: number): CFrame
	return CFrame.Angles(if axis == "x" then angle else 0, if axis == "y" then angle else 0, if axis == "z" then angle else 0)
end
local function slide(axis: string, distance: number): CFrame
	return CFrame.new(if axis == "x" then distance else 0, if axis == "y" then distance else 0, if axis == "z" then distance else 0)
end

-- Joint frames at a time. `work` is 0..1 while producing and `gain` exaggerates idle motion on arrival.
function Kit.pose(blueprint: Blueprint, time: number, work: number, gain: number, out: { CFrame }?, bend: { [string]: CFrame }?): { CFrame }
	local frames = out or {}
	for index, joint in blueprint.joints do
		local frame = if joint.parent > 0 then frames[joint.parent] * joint.pivot else joint.pivot
		for _, motion in joint.motions do
			local wave = math.sin((time / motion.period + motion.phase) * TAU)
			if motion.kind == "bob" then
				frame *= slide(motion.axis, motion.amount * wave * gain)
			elseif motion.kind == "spin" then
				frame *= turn(motion.axis, math.rad(motion.amount * time) % TAU)
			elseif motion.kind == "rock" then
				frame *= turn(motion.axis, math.rad(motion.amount * wave * gain))
			elseif motion.kind == "press" then
				frame *= slide(motion.axis, motion.amount * work)
			elseif motion.kind == "kick" then
				frame *= turn(motion.axis, math.rad(motion.amount * work))
			end
		end
		if bend and bend[joint.name] then
			frame *= bend[joint.name]
		end
		frames[index] = frame
	end
	return frames
end

return Kit
