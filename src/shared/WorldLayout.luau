--!strict
-- World geometry as numbers. The map builder, hit tests, bots and the client all read the same layout.

local Config = require(script.Parent.Config)
local W = Config.World

local WorldLayout = {}

export type Box = { x: number, z: number, angle: number, halfWidth: number, halfDepth: number, height: number }

function WorldLayout.angle(seat: number): number
	return math.rad((seat - 1) * 45)
end

-- Outward direction (sin θ, 0, −cos θ). Seat 1 is north; seats go clockwise.
function WorldLayout.outward(angle: number): (number, number)
	return math.sin(angle), -math.cos(angle)
end

function WorldLayout.polar(angle: number, radius: number): (number, number)
	local x, z = WorldLayout.outward(angle)
	return x * radius, z * radius
end

function WorldLayout.plotCenter(seat: number): (number, number)
	return WorldLayout.polar(WorldLayout.angle(seat), W.PlotRadius)
end

function WorldLayout.home(seat: number): (number, number)
	return WorldLayout.polar(WorldLayout.angle(seat), W.HomeRadius)
end

function WorldLayout.respawn(seat: number): (number, number)
	return WorldLayout.polar(WorldLayout.angle(seat), W.RespawnRadius)
end

-- Converts plot-local offsets (right, outward) to world coordinates.
function WorldLayout.plotPoint(seat: number, right: number, outward: number): (number, number)
	local angle = WorldLayout.angle(seat)
	local ox, oz = WorldLayout.outward(angle)
	local rx, rz = -oz, ox
	local cx, cz = ox * W.PlotRadius, oz * W.PlotRadius
	return cx + rx * right + ox * outward, cz + rz * right + oz * outward
end

-- Twelve slots: four columns by three rows in the middle of the plot.
function WorldLayout.slotOffset(slot: number): (number, number)
	local column = (slot - 1) % W.SlotColumns
	local row = math.floor((slot - 1) / W.SlotColumns)
	return (column - 1.5) * 12, -8 + row * 11
end

function WorldLayout.slotPosition(seat: number, slot: number): (number, number)
	local right, out = WorldLayout.slotOffset(slot)
	return WorldLayout.plotPoint(seat, right, out)
end

function WorldLayout.minePosition(seat: number, rock: number): (number, number)
	return WorldLayout.plotPoint(seat, 27, -10 + rock * 6)
end

function WorldLayout.practiceLever(seat: number): (number, number)
	return WorldLayout.plotPoint(seat, -10, -19)
end

function WorldLayout.pad(index: number): (number, number)
	return WorldLayout.polar(math.rad((index - 1) * 90 + 45), W.LeverRadius)
end

function WorldLayout.node(index: number, rotation: number): (number, number)
	return WorldLayout.polar(math.rad(W.NodeAngles[index] + rotation), W.NodeRadius)
end

local covers: { Box } = {}
for index = 1, 8 do
	local angle = math.rad((index - 1) * 45 + 22.5)
	local x, z = WorldLayout.polar(angle, W.CoverRadius)
	table.insert(covers, {
		x = x,
		z = z,
		angle = angle,
		halfWidth = W.CoverWidth / 2,
		halfDepth = W.CoverDepth / 2,
		height = W.CoverHeight,
	})
end
WorldLayout.Covers = covers

-- Segment against an oriented box, in the box's own frame. `grow` widens the box for bodies.
local function segmentHitsBox(box: Box, ax: number, ay: number, az: number, bx: number, by: number, bz: number, grow: number): boolean
	local ox, oz = WorldLayout.outward(box.angle)
	local rx, rz = -oz, ox
	local function toLocal(x: number, z: number): (number, number)
		local dx, dz = x - box.x, z - box.z
		return dx * rx + dz * rz, dx * ox + dz * oz
	end
	local au, av = toLocal(ax, az)
	local bu, bv = toLocal(bx, bz)
	local enter, leave = 0, 1
	local function clip(start: number, delta: number, low: number, high: number): boolean
		if math.abs(delta) < 1e-9 then
			return start >= low and start <= high
		end
		local first, second = (low - start) / delta, (high - start) / delta
		if first > second then
			first, second = second, first
		end
		enter = math.max(enter, first)
		leave = math.min(leave, second)
		return enter <= leave
	end
	if not clip(au, bu - au, -box.halfWidth - grow, box.halfWidth + grow) then
		return false
	end
	if not clip(av, bv - av, -box.halfDepth - grow, box.halfDepth + grow) then
		return false
	end
	return clip(ay, by - ay, -1, box.height)
end

function WorldLayout.blocked(ax: number, ay: number, az: number, bx: number, by: number, bz: number, grow: number?): boolean
	for _, box in covers do
		if segmentHitsBox(box, ax, ay, az, bx, by, bz, grow or 0) then
			return true
		end
	end
	return false
end

-- True when a standing body would overlap a cover block.
function WorldLayout.insideCover(x: number, z: number, grow: number): boolean
	return WorldLayout.blocked(x, 1, z, x + 1e-6, 1, z, grow)
end

function WorldLayout.radius(x: number, z: number): number
	return math.sqrt(x * x + z * z)
end

return WorldLayout
