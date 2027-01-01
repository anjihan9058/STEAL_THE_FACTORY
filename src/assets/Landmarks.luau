--!strict
-- Shared structures: the orbital crane, lever, rail segment, dock, practice robot, raid frame and smaller props.

local Kit = require(script.Parent.Kit)
local bob, spin, rock, kick = Kit.bob, Kit.spin, Kit.rock, Kit.kick

local Landmarks: { [string]: (k: any) -> () } = {}

local function arc(k: any, side: number, color: string, radius: number, cy: number, from: number, to: number, count: number, thick: number, depth: number)
	for index = 0, count - 1 do
		local a = math.rad(from + (to - from) * (index + 0.5) / count)
		local length = math.rad(math.abs(to - from)) * radius / count + thick * 0.3
		k:box(side * math.sin(a) * radius, cy + math.cos(a) * radius, 0, length, thick, depth, color, { r = { 0, 0, -side * math.deg(a) } })
	end
end

-- Floating claw: nothing stands on the floor, so the fight below stays visible from every side.
function Landmarks.Hub01(k: any)
	k:cyl(0, 25.2, 0, 11, 2.6, "porcelain"):cyl(0, 23.7, 0, 12.4, 0.7, "navy"):cyl(0, 26.8, 0, 8, 1.2, "mint"):cyl(0, 27.6, 0, 4, 0.8, "orange"):cyl(0, 22.9, 0, 7, 1.2, "porcelain"):cyl(0, 22.1, 0, 4, 0.7, "orange")
	k:around(8, 11, function(x: number, z: number, d: number, index: number)
		k:box(x * 0.72, 24.9, z * 0.72, 1.7, 1.2, 5.6, "porcelain", { r = { 0, d, 0 } }):box(x, 24.5, z, 2.6, 2, 2, "orange", { r = { 0, d, 0 } }):cyl(x * 1.11, 24.4, z * 1.11, 1.3, 0.8, "cyan", { r = { 90, d, 0 }, m = "neon", k = true, d = index % 2 == 0 })
	end)
	-- Broken octagon ring that hangs around the prize
	k:on("ring", 0, 11, 0, { spin("y", 9), bob(0.3, 5) })
	k:around(8, 11.6, function(x: number, z: number, d: number)
		k:box(x, 11, z, 6.4, 0.9, 1.5, "porcelain", { r = { 0, d, 0 } }):box(x, 11.5, z, 6.4, 0.2, 1.1, "mint", { r = { 0, d, 0 } }):box(x, 10.5, z, 5, 0.24, 0.5, "cyan", { r = { 0, d, 0 }, m = "neon", k = true })
	end)
	-- Two C jaws
	for _, side in { -1, 1 } do
		k:on("jaw" .. side, side * 1.5, 22.2, 0, { rock("z", side * 5, 4), kick("z", side * 24) })
		k:ball(side * 1.5, 22, 0, 3, 3, 3, "orange")
		arc(k, side, "porcelain", 6.6, 15.5, 14, 158, 7, 1.5, 3.4)
		arc(k, side, "orange", 5.9, 15.5, 20, 150, 5, 0.35, 2)
		k:wedge(side * 1.7, 8.7, 0, 2.4, 1.6, 3, "orange", { r = { 180, side * -90, 0 } })
	end
	k:on("sphere", 0, 15.5, 0, { bob(0.2, 4) }):ball(0, 15.5, 0, 9.6, 9.6, 9.6, "sky", { m = "glass", t = 0.82, k = true })
	k:root()
	k:around(4, 3.6, function(x: number, z: number, d: number)
		k:box(x, 21.4, z, 0.6, 1.8, 0.6, "slate", { r = { 0, d, 0 }, d = true })
	end, 45)
end

-- U-shaped handle over a half-round scale; turns 55 degrees while it is held
function Landmarks.Lever01(k: any)
	k:cyl(0, 0.12, 0, 2, 0.24, "navy"):cyl(0, 0.28, 0, 1.7, 0.16, "orange")
	for mark = 0, 4 do
		local a = math.rad(-70 + mark * 35)
		k:box(math.sin(a) * 0.82, 0.28 + math.cos(a) * 0.82, 0.55, 0.16, 0.24, 0.12, if mark == 4 then "cyan" else "ivory", { r = { 0, 0, -math.deg(a) }, k = true, d = true })
	end
	k:on("handle", 0, 0.35, 0, { kick("z", -55) })
	k:cyl(-0.5, 0.75, 0, 0.26, 0.9, "orange", { r = { 0, 0, 0 } }):cyl(0.5, 0.75, 0, 0.26, 0.9, "orange"):cyl(0, 1.2, 0, 0.42, 1.5, "danger", { r = { 0, 0, 90 } }):ball(-0.5, 0.35, 0, 0.5, 0.5, 0.5, "brass"):ball(0.5, 0.35, 0, 0.5, 0.5, 0.5, "brass")
end

-- One of ten identical segments; the arrow always points away from the centre (toward +Z of the segment)
function Landmarks.Rail01(k: any)
	k:box(0, 0.08, 0, 5, 0.16, 8.4, "navy")
	k:pair(function(s: number)
		k:box(s * 2.3, 0.18, 0, 0.3, 0.22, 8.4, "porcelain"):box(s * 1.7, 0.2, 0, 0.24, 0.08, 8.4, "cyan", { m = "neon", k = true })
		k:box(s * 0.55, 0.19, 0.3, 0.34, 0.06, 1.9, "brass", { r = { 0, s * -42, 0 }, k = true })
	end)
	k:box(0, 0.17, -3.4, 2.8, 0.06, 0.4, "slate", { d = true })
end

-- Arrival dock with a locking hoop and one outlet
function Landmarks.Dock01(k: any)
	k:cyl(0, 0.2, 0, 5.8, 0.4, "navy"):cyl(0, 0.5, 0, 5, 0.3, "porcelain"):ring(0, 0.68, 0, 5.3, 0.55, "orange", nil, 12)
	k:around(4, 2.55, function(x: number, z: number, d: number, index: number)
		k:on("tooth" .. index, x, 0.9, z, { kick("x", 38) }):box(x, 1.1, z, 0.9, 1, 0.5, "orange", { r = { -18, d, 0 } })
		k:root()
	end, 45)
	k:box(0, 0.55, -2.8, 1.8, 0.5, 0.9, "slate"):box(0, 0.62, -3.05, 1.2, 0.3, 0.4, "cyan", { m = "neon", k = true })
end

-- Practice robot: gear eyes, orange antenna, a BOT plate and a number on the back
function Landmarks.Bot01(k: any)
	k:on("legL", -0.5, 1.5, 0, {}):cyl(-0.5, 0.95, 0, 0.5, 1.1, "slate"):box(-0.5, 0.25, -0.15, 0.75, 0.5, 1.1, "navy")
	k:on("legR", 0.5, 1.5, 0, {}):cyl(0.5, 0.95, 0, 0.5, 1.1, "slate"):box(0.5, 0.25, -0.15, 0.75, 0.5, 1.1, "navy")
	k:on("body", 0, 1.5, 0, { bob(0.05, 1.6) }):box(0, 2.25, 0, 1.7, 1.45, 1.1, "porcelain"):box(0, 1.55, 0, 1.3, 0.3, 0.95, "navy"):box(0, 2.3, -0.58, 1, 0.5, 0.1, "navy", { k = true })
	k:on("head", 0, 3, 0, { rock("y", 6, 2.7) }, "body"):box(0, 3.65, 0, 1.6, 1.15, 1.25, "porcelain"):box(0, 3.7, -0.64, 1.35, 0.7, 0.1, "navy", { k = true })
	k:pair(function(s: number)
		k:on("eye" .. s, s * 0.34, 3.7, -0.72, { spin("z", s * 50) }, "head")
		k:cyl(s * 0.34, 3.7, -0.72, 0.42, 0.1, "orange", { r = { 90, 0, 0 }, k = true }):box(s * 0.34, 3.7, -0.72, 0.56, 0.15, 0.1, "orange", { k = true }):box(s * 0.34, 3.7, -0.72, 0.15, 0.56, 0.1, "orange", { k = true })
	end)
	k:on("head"):cyl(0, 4.45, 0.1, 0.12, 0.5, "orange"):ball(0, 4.8, 0.1, 0.38, 0.38, 0.38, "orange", { m = "neon", k = true })
	k:on("armL", -1.05, 2.75, 0, {}, "body"):ball(-1.1, 2.75, 0, 0.6, 0.6, 0.6, "orange"):cyl(-1.15, 2.05, 0, 0.4, 1.1, "slate"):ball(-1.15, 1.45, 0, 0.5, 0.5, 0.5, "porcelain")
	k:on("armR", 1.05, 2.75, 0, {}, "body"):ball(1.1, 2.75, 0, 0.6, 0.6, 0.6, "orange"):cyl(1.15, 2.05, 0, 0.4, 1.1, "slate"):ball(1.15, 1.45, 0, 0.5, 0.5, 0.5, "porcelain")
end

-- Raid frame bolted around the crane housing
function Landmarks.Boss01(k: any)
	k:cyl(0, 20, 0, 15, 1.6, "navy"):ring(0, 20.2, 0, 19, 1.5, "danger", nil, 16)
	k:around(4, 12.4, function(x: number, z: number, d: number, index: number)
		k:on("arm" .. index, x * 0.75, 20, z * 0.75, { rock("x", 7, 2.6, index * 0.25), kick("x", 26) })
		k:box(x * 1.1, 19.4, z * 1.1, 2.6, 1.8, 7, "iron", { r = { 18, d, 0 } }):ball(x * 1.38, 17.6, z * 1.38, 3, 3, 3, "danger"):box(x * 1.4, 11.6, z * 1.4, 1.9, 11, 1.9, "iron", { r = { -6, d, 0 } }):box(x * 1.28, 5.4, z * 1.28, 1.5, 3.8, 1.5, "orange", { r = { -34, d, 0 } }):wedge(x * 1.05, 3.2, z * 1.05, 1.6, 1.4, 2.8, "danger", { r = { 200, d, 0 } })
	end, 45)
	k:around(3, 7.6, function(x: number, z: number, d: number, index: number)
		k:on("panel" .. index, x, 20.5, z, {}):box(x, 20.6, z, 6.2, 3.6, 0.7, "porcelain", { r = { 0, d, 0 } }):box(x * 1.06, 20.6, z * 1.06, 4.4, 0.5, 0.4, "danger", { r = { 0, d, 0 }, m = "neon", k = true })
	end, 20)
	k:on("core", 0, 15.5, 0, { spin("y", 60), bob(0.3, 1.6) }):crystal(0, 15.5, 0, 5, 7, "danger", { m = "neon", k = true })
	k:on("beams", 0, 3, 0, {}):pair(function(s: number)
		k:cyl(s * 4.4, 19, 0, 1.8, 2.4, "slate"):cyl(s * 4.4, 17.6, 0, 1.2, 0.6, "danger", { m = "neon", k = true })
	end)
end

-- Arena cover: a cargo crate wall, 6 wide and 4 high
function Landmarks.Cover01(k: any)
	k:box(0, 2, 0, 6, 4, 2, "porcelain"):box(0, 0.35, 0, 6.2, 0.7, 2.2, "navy"):box(0, 3.85, 0, 6.2, 0.4, 2.2, "orange")
	k:pair(function(s: number)
		k:box(s * 2.9, 2, 0, 0.45, 4, 2.25, "mint"):box(s * 1.2, 2.1, -1.04, 1.6, 1.6, 0.12, "mint", { d = true }):box(s * 1.2, 2.1, 1.04, 1.6, 1.6, 0.12, "mint", { d = true })
	end)
end

-- Practice lever with its own little platform and a sign arrow
function Landmarks.Practice01(k: any)
	k:cyl(0, 0.2, 0, 5, 0.4, "porcelain"):cyl(0, 0.34, 0, 4.2, 0.24, "mint"):cyl(0, 0.55, 0, 2, 0.3, "navy")
	k:on("handle", 0, 0.9, 0, { kick("z", -55) })
	k:cyl(-0.6, 1.5, 0, 0.32, 1.4, "orange"):cyl(0.6, 1.5, 0, 0.32, 1.4, "orange"):cyl(0, 2.2, 0, 0.5, 1.9, "danger", { r = { 0, 0, 90 } })
	k:on("arrow", 0, 4.6, 0, { bob(0.3, 1.2) }):box(0, 5, 0, 0.5, 1.2, 0.3, "brass", { m = "neon", k = true }):wedge(-0.35, 4.15, 0, 0.3, 0.7, 0.7, "brass", { r = { 180, 90, 0 }, m = "neon", k = true }):wedge(0.35, 4.15, 0, 0.3, 0.7, 0.7, "brass", { r = { 180, -90, 0 }, m = "neon", k = true })
end

-- Three rocks: hold to mine
function Landmarks.Rock01(k: any)
	k:box(0, 0.9, 0, 2.5, 1.9, 2.3, "rock", { r = { 8, 20, 6 } }):box(0.9, 0.6, 0.6, 1.5, 1.3, 1.5, "stone", { r = { 0, 50, 14 } }):box(-0.9, 0.55, -0.4, 1.3, 1.1, 1.4, "stone", { r = { 12, -20, -10 } })
	k:crystal(0.2, 2.3, -0.3, 0.9, 1.7, "cyan", { r = { 0, 0, 14 }, m = "glass" }):crystal(-0.9, 1.5, -1, 0.7, 1.2, "violet", { r = { -12, 0, 24 }, m = "glass" }):crystal(1.4, 1.5, 0, 0.7, 1.2, "amber", { r = { 0, 0, -26 }, m = "glass" })
end

-- Three outposts, each with its own silhouette: coin press, tool rack, telescope
local function outpost(k: any, color: string)
	k:cyl(0, 0.12, 0, 18, 0.24, "slate"):cyl(0, 0.2, 0, 16.6, 0.2, "porcelain"):cyl(0, 0.26, 0, 9, 0.2, "navy")
	k:around(8, 8.6, function(x: number, z: number, d: number, index: number)
		k:box(x, 0.4, z, 2.6, 0.5, 0.5, color, { r = { 0, d, 0 }, d = index % 2 == 0 })
	end)
	k:cyl(0, 0.5, 0, 3.2, 0.5, "orange")
	k:on("handle", 0, 0.9, 0, { kick("z", -55) }):cyl(-0.7, 1.5, 0, 0.34, 1.4, "orange"):cyl(0.7, 1.5, 0, 0.34, 1.4, "orange"):cyl(0, 2.2, 0, 0.5, 2, "danger", { r = { 0, 0, 90 } })
	k:root()
end
function Landmarks.Node1(k: any)
	outpost(k, "gold")
	k:box(0, 2, 6, 5, 3.6, 2.6, "mint"):box(0, 4.1, 6, 5.4, 0.6, 3, "orange")
	k:on("coin", 0, 6.6, 6, { spin("y", 50), bob(0.2, 2) }):cyl(0, 6.6, 6, 3.2, 0.6, "gold", { r = { 90, 0, 0 }, m = "metal" }):cyl(0, 6.6, 6, 2.2, 0.7, "brass", { r = { 90, 0, 0 } }):box(0, 6.6, 6, 0.5, 1.3, 0.8, "navy", { k = true })
end
function Landmarks.Node2(k: any)
	outpost(k, "danger")
	k:box(0, 2.6, 6.2, 6, 4.6, 0.8, "slate"):box(0, 5.1, 6.2, 6.6, 0.5, 1.2, "danger")
	k:cyl(-1.9, 2.8, 5.5, 0.9, 2.8, "orange"):cyl(0, 2.9, 5.5, 0.35, 3.2, "wood"):cyl(0, 4.1, 5.5, 1.1, 1.9, "danger", { r = { 0, 0, 90 } }):box(1.9, 2.8, 5.5, 0.8, 2.4, 0.7, "blue"):cyl(1.9, 4.2, 5.5, 0.5, 0.9, "sky")
	k:on("target", 0, 7.2, 6.2, { spin("y", 40) }):cyl(0, 7.2, 6.2, 2.4, 0.4, "white", { r = { 90, 0, 0 } }):cyl(0, 7.2, 6.2, 1.6, 0.5, "danger", { r = { 90, 0, 0 } }):cyl(0, 7.2, 6.2, 0.7, 0.6, "white", { r = { 90, 0, 0 } })
end
function Landmarks.Node3(k: any)
	outpost(k, "violet")
	k:cyl(0, 2, 6.2, 4.6, 3.6, "porcelain"):ball(0, 3.9, 6.2, 4.6, 3.4, 4.6, "violet"):box(0, 4.6, 4.6, 1, 2.2, 1.6, "navy")
	k:on("scope", 0, 4.6, 6, { rock("y", 24, 7) }):cyl(0, 5.9, 4.4, 1.1, 4.2, "brass", { r = { -52, 0, 0 } }):cyl(0, 7.2, 2.7, 1.5, 0.6, "orange", { r = { -52, 0, 0 } })
	k:on("star", 0, 8.4, 6.2, { spin("y", 60), bob(0.2, 1.8) }):crystal(0, 8.4, 6.2, 1.2, 1.6, "cyan", { m = "neon", k = true })
end

-- Factory back wall, research desk and kiosk
function Landmarks.Shed01(k: any)
	k:box(0, 5, 0, 30, 10, 5, "env:a"):box(0, 0.5, -0.1, 30.6, 1, 5.4, "navy"):box(0, 10.2, 0, 31, 0.7, 5.8, "env:b"):box(0, 3.4, -2.55, 8, 6.4, 0.3, "navy"):box(0, 3.3, -2.7, 7, 5.8, 0.2, "slate")
	for slat = 0, 4 do
		k:box(0, 1 + slat * 1.15, -2.82, 7, 0.14, 0.1, "steel", { d = true })
	end
	k:pair(function(s: number)
		k:box(s * 9, 6, -2.6, 5, 3, 0.3, "env:b"):box(s * 9, 6, -2.72, 4.3, 2.3, 0.2, "sky", { k = true }):box(s * 9, 6, -2.84, 0.24, 2.3, 0.1, "env:b", { d = true }):box(s * 14.6, 5, -2.2, 1.2, 10, 1.4, "env:b"):cyl(s * 11, 12, 0.6, 2, 3.6, "env:b"):cyl(s * 11, 14, 0.6, 2.5, 0.6, "orange")
	end)
end
function Landmarks.Desk01(k: any)
	k:box(0, 1.5, 0, 5, 3, 2.2, "porcelain"):box(0, 3.1, 0, 5.4, 0.3, 2.6, "mint"):box(0, 4.3, 0.6, 3.4, 2, 0.3, "navy", { r = { -10, 0, 0 } }):box(0, 4.3, 0.42, 3, 1.6, 0.1, "violet", { r = { -10, 0, 0 }, m = "neon", k = true }):cyl(-1.9, 3.9, -0.3, 0.6, 1.3, "cyan", { m = "glass", t = 0.1 }):ball(1.8, 3.8, -0.3, 1, 1, 1, "magenta", { m = "glass", t = 0.1 })
end
function Landmarks.Kiosk01(k: any)
	k:box(0, 1.7, 0, 4, 3.4, 2, "orange"):box(0, 3.5, 0, 4.4, 0.3, 2.4, "navy"):box(0, 5, 0.3, 3.6, 2.6, 0.4, "navy"):box(0, 5, 0.06, 3.1, 2.1, 0.1, "cyan", { m = "neon", k = true }):cyl(-1.5, 3.8, -0.5, 0.5, 0.4, "danger"):cyl(0, 3.8, -0.5, 0.5, 0.4, "brass"):cyl(1.5, 3.8, -0.5, 0.5, 0.4, "mint")
end

-- Honour statue: a whale on a plinth that grows with every step
function Landmarks.Statue01(k: any)
	k:box(0, 0.6, 0, 4, 1.2, 4, "navy"):box(0, 1.8, 0, 3, 1.3, 3, "porcelain")
	k:ball(0, 4, 0, 2.2, 1.9, 4, "gold", { m = "metal" }):ball(0, 3.7, -0.5, 1.9, 1.3, 3.2, "brass"):cyl(0, 2.9, 0, 0.5, 1.4, "bronze")
	k:pair(function(s: number)
		k:ball(s * 1.3, 3.6, -0.4, 1.5, 0.25, 0.8, "gold", { r = { 0, s * -24, s * -14 } }):ball(s * 0.6, 4.6, 2.3, 1.3, 0.24, 0.8, "gold", { r = { 20, s * 24, 0 } })
	end)
end

return Landmarks
