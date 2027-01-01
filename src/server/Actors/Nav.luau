--!strict
-- Fixed waypoint graph: eight lanes with cross links outside the cover ring. No pathfinding service needed.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local WorldLayout = require(Shared.WorldLayout)

export type Point = { x: number, z: number }

local Nav = {}

local Radii = { 11, 31, 48, 92 }
local nodes: { Point } = {}
local links: { { number } } = {}

for _, radius in Radii do
	for lane = 1, 8 do
		local x, z = WorldLayout.polar(math.rad((lane - 1) * 45), radius)
		table.insert(nodes, { x = x, z = z })
		table.insert(links, {} :: { number })
	end
end

local function index(ring: number, lane: number): number
	return (ring - 1) * 8 + (lane - 1) % 8 + 1
end
for lane = 1, 8 do
	for ring = 1, #Radii do
		local here = index(ring, lane)
		if ring < #Radii then
			table.insert(links[here], index(ring + 1, lane))
			table.insert(links[index(ring + 1, lane)], here)
		end
		if ring <= 3 then
			table.insert(links[here], index(ring, lane + 1))
			table.insert(links[index(ring, lane + 1)], here)
		end
	end
end

local GROW = 1.8

local function open(ax: number, az: number, bx: number, bz: number): boolean
	return not WorldLayout.blocked(ax, 1, az, bx, 1, bz, GROW)
end
Nav.open = open

-- Shortest waypoint route, or the straight line when nothing is in the way.
function Nav.path(fromX: number, fromZ: number, toX: number, toZ: number): { Point }
	if open(fromX, fromZ, toX, toZ) then
		return { { x = toX, z = toZ } }
	end
	local cost: { number }, previous: { [number]: number }, done: { [number]: boolean } = {}, {}, {}
	local goalCost, goalFrom = math.huge, 0
	for id, node in nodes do
		cost[id] = math.huge
		if open(fromX, fromZ, node.x, node.z) then
			cost[id] = math.sqrt((node.x - fromX) ^ 2 + (node.z - fromZ) ^ 2)
		end
	end
	while true do
		local current, best = 0, math.huge
		for id, value in cost do
			if not done[id] and value < best then
				current = id
				best = value
			end
		end
		if current == 0 or best >= goalCost then
			break
		end
		done[current] = true
		local node = nodes[current]
		if open(node.x, node.z, toX, toZ) then
			local total = best + math.sqrt((node.x - toX) ^ 2 + (node.z - toZ) ^ 2)
			if total < goalCost then
				goalCost = total
				goalFrom = current
			end
		end
		for _, other in links[current] do
			local target = nodes[other]
			if open(node.x, node.z, target.x, target.z) then
				local total = best + math.sqrt((node.x - target.x) ^ 2 + (node.z - target.z) ^ 2)
				if total < cost[other] then
					cost[other] = total
					previous[other] = current
				end
			end
		end
	end
	if goalFrom == 0 then
		return { { x = toX, z = toZ } }
	end
	local path: { Point } = { { x = toX, z = toZ } }
	local at: number? = goalFrom
	while at do
		table.insert(path, 1, nodes[at])
		at = previous[at]
	end
	return path
end

return Nav
