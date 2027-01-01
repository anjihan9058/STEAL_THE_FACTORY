--!strict
-- Family O: a core that floats, with two different orbits around it.

local Kit = require(script.Parent.Parent.Kit)
local bob, spin, rock, press, kick = Kit.bob, Kit.spin, Kit.rock, Kit.press, Kit.kick

local Orbs: { [string]: (k: any) -> () } = {}

-- Golden egg on a velvet nest between two foil rollers
function Orbs.F20(k: any)
	k:cyl(0, 0.9, 0, 2.9, 0.6, "crimson"):cyl(0, 1.25, 0, 2.6, 0.24, "gold"):around(6, 1.15, function(x: number, z: number, d: number, index: number)
		k:ball(x, 1.45, z, 1, 0.5, 0.45, if index % 2 == 0 then "cream" else "sand", { r = { 0, d, 0 }, d = index % 3 == 0 })
	end)
	k:on("egg", 0, 1.6, 0, { rock("z", 5, 1.7), kick("x", 18) })
	k:ball(0, 2.95, 0, 2.3, 3, 2.3, "gold", { m = "metal" }):ball(-0.45, 3.6, -0.8, 0.5, 0.8, 0.3, "ivory", { r = { -18, 24, 16 }, k = true })
	for zig = -2, 2 do
		k:box(zig * 0.4, 2.85 + (zig % 2) * 0.24, -1.13 + math.abs(zig) * 0.12, 0.5, 0.12, 0.12, "bronze", { r = { 0, zig * -16, if zig % 2 == 0 then 30 else -30 }, d = true })
	end
	k:on("orbitA", 0, 3, 0, { spin("y", 40) }):ring(0, 3, 0, 3.9, 0.16, "brass", { r = { 18, 0, 0 } }, 12):ball(1.95, 3, 0, 0.5, 0.5, 0.5, "orange")
	k:on("orbitB", 0, 3, 0, { spin("y", -65) }):ring(0, 3, 0, 3.3, 0.12, "silver", { r = { -58, 0, 0 } }, 10)
	k:root()
	k:pair(function(s: number)
		k:on("roller" .. s, s * 1.75, 1.5, -1.3, { spin("x", 90) }):cyl(s * 0.75, 1.1, -1.8, 0.55, 1.3, if s < 0 then "brass" else "steel", { r = { 0, 0, 90 } })
		k:root()
	end)
	k:box(0, 1.1, -2.1, 1.6, 0.05, 0.7, "gold", { m = "metal", k = true }):canister(0, 1.4, 1.85, 0.7, 1.1, "mint")
end

-- Cut diamond held by three polishing arms
function Orbs.F21(k: any)
	k:cyl(0, 0.9, 0, 2, 0.6, "slate"):cyl(0, 1.25, 0, 1.4, 0.24, "silver")
	k:on("gem", 0, 3.2, 0, { spin("y", 30), bob(0.16, 2.2) })
	for side = 0, 3 do
		local d = side * 90
		local a = math.rad(d)
		local fx, fz = -math.sin(a), -math.cos(a)
		k:wedge(fx * 0.72, 2.45, fz * 0.72, 1.9, 1.9, 1.45, if side % 2 == 0 then "sky" else "cyan", { r = { 180, d + 180, 0 }, m = "glass", t = 0.08 })
		k:wedge(fx * 0.98, 3.72, fz * 0.98, 1.9, 0.65, 0.8, if side % 2 == 0 then "ice" else "sky", { r = { 0, d, 0 }, m = "glass", t = 0.05 })
	end
	k:box(0, 3.74, 0, 1.3, 0.68, 1.3, "white", { r = { 0, 45, 0 }, m = "glass", t = 0.1 })
	k:on("sparkle", 0, 3.6, 0, { spin("y", -90), press("y", 0.4) }):crystal(1.7, 4.5, 0, 0.35, 0.7, "white", { m = "neon", k = true }):crystal(-1.5, 2.4, 0.5, 0.28, 0.55, "cyan", { m = "neon", k = true })
	k:on("orbit", 0, 3.2, 0, { spin("y", 55) }):ring(0, 3.2, 0, 3.9, 0.14, "violet", { r = { 24, 0, 10 } }, 12)
	k:root()
	k:around(3, 1.9, function(x: number, z: number, degrees: number, index: number)
		k:on("arm" .. index, x, 0.9, z, { rock("y", 8, 1.6, index * 0.3) })
		k:cyl(x, 1.5, z, 0.35, 1.7, "orange"):cyl(x * 0.8, 2.3, z * 0.8, 0.28, 0.9, "steel", { r = { -60, degrees, 0 } }):cyl(x * 0.62, 2.42, z * 0.62, 0.45, 0.16, "navy", { r = { -60, degrees, 0 }, d = true })
		k:root()
	end, 60)
	k:canister(0, 1.4, 2.1, 0.65, 1.1, "mint")
end

-- Lightning bolt captured between two coils
function Orbs.F23(k: any)
	k:pair(function(s: number)
		k:cyl(s * 1.65, 1.1, 0.2, 1, 1, "navy"):cyl(s * 1.65, 2.3, 0.2, 0.45, 1.8, "steel")
		for turn = 0, 2 do
			k:cyl(s * 1.65, 1.8 + turn * 0.5, 0.2, 0.9, 0.24, "copper", { m = "metal", d = turn == 1 })
		end
		k:ball(s * 1.65, 3.45, 0.2, 0.95, 0.95, 0.95, "violet", { m = "neon", k = true })
	end)
	k:on("bolt", 0, 3.2, 0, { bob(0.14, 0.9), rock("y", 14, 1.3), kick("y", 180) })
	k:box(0.3, 4.55, 0, 0.95, 1.7, 0.5, "yellow", { r = { 0, 0, -22 }, m = "neon" }):box(0, 3.55, 0, 1.9, 0.5, 0.5, "amber", { r = { 0, 0, 8 }, m = "neon" }):box(-0.1, 2.7, 0, 0.8, 1.5, 0.46, "yellow", { r = { 0, 0, -22 }, m = "neon" }):wedge(-0.5, 1.75, 0, 0.42, 0.9, 0.65, "amber", { r = { 180, 90, -8 }, m = "neon" })
	k:on("orbitA", 0, 3.3, 0, { spin("y", 140) }):ring(0, 3.3, 0, 3.1, 0.12, "cyan", { r = { 66, 0, 0 }, m = "neon" }, 10)
	k:on("orbitB", 0, 2, 0, { spin("y", -80) }):ring(0, 2, 0, 2.2, 0.16, "brass", { r = { 8, 0, 0 } }, 10)
	k:root():cyl(0, 0.95, 0, 1.3, 0.7, "slate"):cyl(0, 1.35, 0, 0.9, 0.14, "cyan", { m = "neon", k = true }):canister(0, 1.5, 1.9, 0.75, 1.5, "mint")
end

-- Rain cloud with a smile, a collecting funnel and a weather vane
function Orbs.F24(k: any)
	k:on("cloud", 0, 4, 0, { bob(0.18, 2.6), press("y", -0.25) })
	k:ball(0, 4.05, 0.1, 2.9, 1.9, 2, "white"):ball(-1.2, 3.85, 0.1, 1.7, 1.3, 1.6, "silver"):ball(1.25, 3.85, 0.1, 1.8, 1.35, 1.6, "silver"):ball(-0.5, 4.75, 0.2, 1.5, 1.3, 1.4, "white"):ball(0.65, 4.65, 0.2, 1.3, 1.15, 1.3, "white")
	k:eyes(4.05, -0.95, 0.95, 0.3):ball(-0.85, 3.78, -0.82, 0.4, 0.22, 0.16, "pink", { d = true }):ball(0.85, 3.78, -0.82, 0.4, 0.22, 0.16, "pink", { d = true }):box(0, 3.78, -0.98, 0.35, 0.1, 0.1, "navy", { k = true })
	for index, at in { { -0.9, -0.3 }, { 0, 0.3 }, { 0.85, -0.2 }, { -0.3, -0.6 } } do
		k:on("drop" .. index, at[1], 2.9, at[2], { bob(0.35, 0.9, index * 0.27), press("y", -0.8) })
		k:ball(at[1], 2.75, at[2], 0.32, 0.55, 0.32, "blue", { m = "glass", t = 0.1, k = true })
	end
	k:root():cyl(0, 1.95, 0, 2.7, 0.3, "orange"):cyl(0, 1.65, 0, 2.1, 0.35, "amber"):cyl(0, 1.3, 0, 1.3, 0.4, "orange"):cyl(0, 0.9, 0, 0.8, 0.6, "slate"):cyl(0, 2.06, 0, 2.4, 0.12, "sky", { k = true })
	k:on("orbit", 0, 3.3, 0, { spin("y", 35) }):ring(0, 3.3, 0, 4.2, 0.12, "sky", { r = { 14, 0, 0 } }, 12):ball(2.1, 3.3, 0, 0.45, 0.45, 0.45, "yellow", { m = "neon", k = true })
	k:root():cyl(-1.85, 1.9, 1, 0.14, 2.6, "steel")
	k:on("vane", -1.85, 3.3, 1, { rock("y", 60, 3.7) }):box(-1.85, 3.3, 1, 0.1, 0.16, 1.2, "danger"):wedge(-1.85, 3.3, 0.4, 0.12, 0.45, 0.4, "danger")
	k:root():canister(1.75, 1.3, 1.1, 0.65, 1.3, "mint")
end

-- A ball of sea with a cresting wave, a little whale tail and a pearl clam
function Orbs.F25(k: any)
	k:cyl(0, 0.95, 0.1, 2.2, 0.7, "sand"):cyl(0, 1.3, 0.1, 1.5, 0.2, "orange")
	k:on("sea", 0, 3.2, 0.1, { rock("z", 5, 2.4), bob(0.1, 2.4) })
	k:ball(0, 3.15, 0.1, 3.3, 3.3, 3.3, "sky", { m = "glass", t = 0.62 }):ball(0, 2.8, 0.1, 3, 2.4, 3, "blue")
	k:on("wave", 0, 3.7, 0.1, { rock("z", 10, 1.6), kick("z", 20) }, "sea")
	k:ball(0, 3.75, 0.1, 2.6, 0.6, 2.6, "teal"):ball(-0.6, 4.1, 0.1, 1.1, 0.8, 1.9, "blue", { r = { 0, 0, 24 } }):ball(-0.25, 4.45, 0.1, 0.9, 0.35, 1.7, "white", { r = { 0, 0, -18 } })
	k:on("tail", 0.7, 4, 0.2, { rock("x", 12, 1.2) }, "sea"):cyl(0.7, 4.3, 0.2, 0.3, 0.8, "indigo"):ball(0.45, 4.75, 0.2, 0.7, 0.22, 0.4, "indigo", { r = { 0, 0, -26 } }):ball(0.95, 4.75, 0.2, 0.7, 0.22, 0.4, "indigo", { r = { 0, 0, 26 } })
	k:on("fish", 0, 2.8, 0.1, { spin("y", -50) }, "sea"):ball(1.45, 2.7, 0.1, 0.24, 0.4, 0.65, "orange", { k = true }):wedge(1.45, 2.7, 0.55, 0.12, 0.4, 0.3, "amber", { k = true, d = true }):ball(-1.4, 3, -0.1, 0.24, 0.34, 0.55, "yellow", { k = true, d = true })
	k:on("orbit", 0, 3.1, 0.1, { spin("y", 28) }):ring(0, 3.1, 0.1, 4.3, 0.16, "brass", { r = { 20, 0, 0 } }, 12)
	k:root():ball(0, 0.85, -1.85, 1.5, 0.4, 1.1, "pink")
	k:on("clam", 0, 0.9, -1.4, { rock("x", 8, 2), kick("x", 40) }):ball(0, 1.25, -1.75, 1.5, 0.4, 1.1, "rose", { r = { 26, 0, 0 } })
	k:root():ball(0, 1.08, -1.95, 0.5, 0.5, 0.5, "white", { k = true }):canister(1.75, 1.2, 1.1, 0.65, 1.1, "mint"):box(-1.7, 1, 0.9, 0.3, 0.8, 0.3, "pink", { r = { 0, 0, 14 }, d = true })
end

-- Donut satellite with sprinkles, solar panels and a dish
function Orbs.F27(k: any)
	k:cyl(0, 0.9, 0, 1.6, 0.6, "navy"):cyl(0, 1.5, 0, 0.45, 0.8, "steel")
	k:on("donut", 0, 3.3, 0, { rock("x", 7, 2.8), bob(0.14, 2.2), kick("x", 22) })
	for index = 0, 9 do
		local a = math.rad(index * 36)
		local x, y = math.sin(a) * 1.1, math.cos(a) * 1.1
		k:ball(x, 3.3 + y, 0.12, 1.15, 1.15, 1.15, "tan"):ball(x, 3.3 + y, -0.14, 1.08, 1.08, 0.95, "pink")
	end
	for index = 0, 6 do
		local a = math.rad(index * 51 + 10)
		k:box(math.sin(a) * 1.1, 3.3 + math.cos(a) * 1.1, -0.64, 0.12, 0.36, 0.1, ({ "cyan", "yellow", "white", "violet" })[index % 4 + 1], { r = { 0, 0, index * 70 }, k = true, d = index % 2 == 1 })
	end
	k:on("core", 0, 3.3, 0, { spin("y", 60) }, "donut"):ball(0, 3.3, 0, 0.85, 0.85, 0.85, "silver"):ball(0, 3.3, -0.4, 0.34, 0.34, 0.24, "danger", { m = "neon", k = true })
	k:pair(function(s: number)
		k:on("panel" .. s, s * 1.6, 3.3, 0.2, { rock("x", 18, 3.2, 0.25 * s) }, "donut")
		k:cyl(s * 1.85, 3.3, 0.2, 0.16, 0.5, "steel", { r = { 0, 0, 90 } }):box(s * 2.25, 3.3, 0.2, 0.75, 1.9, 0.12, "deep"):box(s * 2.25, 3.3, 0.12, 0.06, 1.9, 0.06, "cyan", { d = true }):box(s * 2.25, 3.3, 0.12, 0.75, 0.06, 0.06, "cyan", { d = true })
	end)
	k:on("dish", 0, 5.1, 0.2, { spin("y", -45) }, "donut"):cyl(0, 5.05, 0.2, 0.16, 0.5, "steel"):cyl(0, 5.4, 0.1, 1.1, 0.16, "white", { r = { -34, 0, 0 } }):ball(0, 5.55, -0.12, 0.24, 0.24, 0.24, "danger", { m = "neon", k = true })
	k:on("orbit", 0, 3.3, 0, { spin("y", 32) }):ring(0, 2.1, 0, 3.6, 0.12, "brass", nil, 10)
	k:root():canister(0, 1.4, 1.75, 0.65, 1.2, "mint")
end

-- Striped hot-air balloon dripping paint into pots
function Orbs.F31(k: any)
	k:on("balloon", 0, 3.6, 0, { bob(0.16, 2.7), rock("z", 4, 3.3) })
	for index, color in { "violet", "blue", "green", "yellow", "orange", "danger" } do
		local y = -1.05 + (index - 1) * 0.42
		k:cyl(0, 3.95 + y, 0, 2 * math.sqrt(math.max(0.2, 1.62 ^ 2 - (y * 1.15) ^ 2)), 0.43, color, { k = index % 2 == 0 })
	end
	k:cyl(0, 5.42, 0, 1, 0.24, "white"):ball(0, 5.58, 0, 0.4, 0.3, 0.4, "brass")
	k:around(4, 0.62, function(x: number, z: number)
		k:cyl(x * 0.95, 2.45, z * 0.95, 0.07, 0.9, "ivory", { d = true })
	end, 45)
	k:box(0, 1.8, 0, 1.15, 0.8, 1.15, "wood"):box(0, 2.2, 0, 1.3, 0.16, 1.3, "umber"):cone(0, 2.5, 0, 0.5, 0.6, "amber", { m = "neon", k = true }, 2)
	k:on("ribbon", 0, 3.9, 0, { spin("y", 45) }):ring(0, 3.9, 0, 4, 0.14, "white", { r = { 16, 0, 0 } }, 12)
	k:on("star", 0, 3.4, 0, { spin("y", -80) }):crystal(2.15, 3.2, 0, 0.45, 0.6, "yellow", { m = "neon", k = true })
	k:root():around(4, 1.75, function(x: number, z: number, _: number, index: number)
		local color = ({ "danger", "yellow", "blue", "green" })[index]
		k:cyl(x, 0.95, z, 0.8, 0.7, "steel"):cyl(x, 1.3, z, 0.68, 0.1, color, { k = true })
		k:on("drip" .. index, x, 1.8, z, { bob(0.2, 1.1, index * 0.25), press("y", -0.4) }):ball(x, 1.75, z, 0.24, 0.4, 0.24, color, { k = true, d = index > 2 })
		k:root()
	end, 25)
	k:canister(0, 1.1, 1.95, 0.5, 0.8, "mint")
end

-- Crown on a cushion with jewels that circle it
function Orbs.F36(k: any)
	k:ball(0, 1.05, 0, 3.4, 1.1, 3.4, "crimson"):pair(function(s: number)
		k:ball(s * 1.4, 1.05, -1.2, 0.45, 0.45, 0.45, "gold"):ball(s * 1.4, 1.05, 1.2, 0.45, 0.45, 0.45, "gold", { d = true })
	end)
	k:on("crown", 0, 1.9, 0, { bob(0.14, 2.3), rock("y", 14, 4), kick("y", 60) })
	k:cyl(0, 2.05, 0, 3, 0.5, "gold", { m = "metal" }):cyl(0, 2.35, 0, 2.8, 0.2, "ivory"):ball(0, 2.85, 0, 2.3, 1.9, 2.3, "crimson")
	k:around(8, 1.35, function(x: number, z: number, d: number, index: number)
		local tall = index % 2 == 1
		k:box(x, 2.75, z, 0.8, if tall then 1.1 else 0.7, 0.2, "gold", { r = { 0, d, 0 }, m = "metal" })
		if tall then
			k:wedge(x, 3.55, z, 0.2, 0.7, 0.4, "gold", { r = { 0, d + 90, 0 }, m = "metal" }):ball(x * 1.02, 4, z * 1.02, 0.42, 0.42, 0.42, ({ "cyan", "danger", "lime", "violet" })[(index + 1) / 2], { m = "neon", k = true })
		else
			k:ball(x * 1.08, 2.05, z * 1.08, 0.32, 0.32, 0.32, if index % 4 == 0 then "cyan" else "danger", { k = true, d = true })
		end
	end)
	k:box(0, 4.15, 0, 0.26, 0.9, 0.26, "gold"):box(0, 4.25, 0, 0.75, 0.24, 0.26, "gold")
	k:on("orbitA", 0, 3.2, 0, { spin("y", 42) }):crystal(2.1, 3.3, 0, 0.5, 0.75, "cyan", { m = "glass" }):crystal(-2.1, 3, 0, 0.5, 0.75, "danger", { m = "glass" })
	k:on("orbitB", 0, 4.6, 0, { spin("y", -60) }):ring(0, 4.75, 0, 2.3, 0.12, "brass", { r = { 8, 0, 0 } }, 10)
	k:root():canister(0, 1.5, 2.15, 0.6, 1.1, "mint")
end

-- Sleeping island in a nightcap with a palm, coral and a door
function Orbs.F41(k: any)
	k:on("isle", 0, 3, 0, { bob(0.2, 3.6), rock("z", 3, 3.6) })
	k:cyl(0, 3.05, 0, 3.9, 0.6, "green"):cyl(0, 2.65, 0, 3.6, 0.5, "sand"):cyl(0, 2.2, 0, 2.9, 0.5, "rock"):cyl(0, 1.75, 0, 2, 0.5, "stone"):cyl(0, 1.3, 0, 1.1, 0.5, "rock")
	k:ball(0, 3.65, 0.3, 2.6, 1.4, 2.2, "lime"):box(-0.5, 3.75, -0.72, 0.5, 0.1, 0.12, "navy", { r = { 0, 0, -8 }, k = true }):box(0.5, 3.75, -0.72, 0.5, 0.1, 0.12, "navy", { r = { 0, 0, 8 }, k = true }):ball(0, 3.5, -0.82, 0.3, 0.22, 0.16, "rose", { k = true })
	k:on("cap", 0.2, 4.2, 0.3, { rock("z", 7, 3.6) }, "isle"):cyl(0.15, 4.35, 0.3, 1.7, 0.35, "white"):cone(0.4, 4.95, 0.35, 1.5, 1, "indigo", { r = { 0, 0, -22 } }, 3):ball(0.85, 5.4, 0.35, 0.4, 0.4, 0.4, "white")
	k:on("palm", -1.4, 3.3, 0.4, { rock("z", 6, 2.6) }, "isle"):cyl(-1.45, 3.95, 0.4, 0.24, 1.4, "wood", { r = { 0, 0, 8 } }):around(4, 0.45, function(x: number, z: number, d: number)
		k:ball(x * 1.2 - 1.55, 4.65, z * 1.2 + 0.4, 0.4, 0.14, 1.1, "leaf", { r = { 22, d, 0 } })
	end, 20)
	k:on("isle"):box(1.45, 3.6, -0.7, 0.2, 0.7, 0.2, "pink"):box(1.65, 3.8, -0.7, 0.16, 0.5, 0.16, "rose", { r = { 0, 0, -36 } }):box(1.25, 3.75, -0.7, 0.16, 0.4, 0.16, "rose", { r = { 0, 0, 36 }, d = true })
	k:on("orbitA", 0, 2.3, 0, { spin("y", 26) }):ring(0, 2.3, 0, 4.4, 0.14, "sky", { r = { 10, 0, 0 } }, 12):ball(-2.2, 2.3, 0, 0.6, 0.4, 0.5, "white")
	k:on("dream", 1.6, 4.6, 0, { bob(0.25, 2), press("y", 0.4) }):box(1.75, 4.5, -0.2, 0.34, 0.08, 0.1, "violet", { k = true }):box(1.75, 4.25, -0.2, 0.34, 0.08, 0.1, "violet", { k = true }):box(1.75, 4.38, -0.2, 0.4, 0.08, 0.1, "violet", { r = { 0, 0, 40 }, k = true })
	k:root():cyl(0, 0.75, 0, 1.6, 0.3, "sky", { k = true }):canister(1.6, 1.15, 1.3, 0.65, 1.1, "mint")
end

-- Sun with two counter-turning ray wheels, sunglasses and light collectors
function Orbs.F44(k: any)
	k:cyl(0, 0.95, 0, 1.7, 0.7, "navy"):cyl(0, 1.35, 0, 1.1, 0.2, "amber", { m = "neon", k = true })
	k:on("sun", 0, 3.4, 0, { bob(0.1, 2.4) })
	k:ball(0, 3.4, 0, 2.5, 2.5, 2.5, "yellow", { m = "neon" }):box(-0.48, 3.65, -1.16, 0.8, 0.5, 0.2, "navy", { k = true }):box(0.48, 3.65, -1.16, 0.8, 0.5, 0.2, "navy", { k = true }):box(0, 3.78, -1.18, 0.5, 0.12, 0.14, "navy", { k = true }):box(0, 2.95, -1.16, 0.6, 0.12, 0.14, "orange", { k = true })
	k:on("raysA", 0, 3.4, 0.1, { spin("z", 22), kick("z", 45) }, "sun")
	for ray = 0, 5 do
		local a = math.rad(ray * 60)
		k:cone(math.sin(a) * 1.75, 3.4 + math.cos(a) * 1.75, 0.1, 0.75, 1.1, "orange", { r = { 0, 0, -ray * 60 }, m = "neon" }, 3)
	end
	k:on("raysB", 0, 3.4, 0.35, { spin("z", -34) }, "sun")
	for ray = 0, 5 do
		local a = math.rad(ray * 60 + 30)
		k:box(math.sin(a) * 1.6, 3.4 + math.cos(a) * 1.6, 0.35, 0.3, 0.8, 0.2, "amber", { r = { 0, 0, -ray * 60 - 30 }, m = "neon" })
	end
	k:on("orbit", 0, 3.4, 0, { spin("y", 36) }):ring(0, 3.4, 0, 4.3, 0.14, "brass", { r = { 14, 0, 6 } }, 14):ball(2.15, 3.4, 0, 0.45, 0.45, 0.45, "danger")
	k:root()
	k:pair(function(s: number)
		k:cyl(s * 1.8, 1.2, 1.2, 0.2, 1.2, "steel"):box(s * 1.8, 1.9, 1.15, 1.1, 0.12, 0.9, "deep", { r = { 30, s * -26, 0 } })
	end)
	k:canister(0, 1.5, 1.9, 0.65, 1.3, "mint")
end

-- Moon with craters, a rabbit at its mortar and a small flag
function Orbs.F45(k: any)
	k:cyl(0, 0.95, 0.1, 1.9, 0.7, "ink"):cyl(0, 1.35, 0.1, 1.3, 0.2, "silver")
	k:on("moon", 0, 3, 0.2, { rock("y", 14, 6), bob(0.1, 3) })
	k:ball(0, 3.05, 0.2, 3.1, 3.1, 3.1, "moon")
	for index, at in { { -0.7, 3.6, -1.05, 0.7 }, { 0.65, 2.7, -1.15, 0.9 }, { 0.95, 3.75, -0.7, 0.45 }, { -0.9, 2.5, -1, 0.5 }, { 1.4, 2.9, 0.6, 0.7 } } do
		local dx, dy, dz = at[1], at[2] - 3.05, at[3] - 0.2
		local yaw = math.deg(math.atan2(-dx, -dz))
		local pitch = math.deg(math.asin(dy / math.sqrt(dx * dx + dy * dy + dz * dz)))
		k:cyl(at[1] * 1.06, 3.05 + dy * 1.06, 0.2 + dz * 1.06, at[4], 0.14, "sand", { r = { pitch - 90, yaw, 0 }, d = index > 3 })
	end
	k:on("rabbit", -0.35, 4.6, -0.1, { bob(0.05, 0.9) }, "moon"):ball(-0.45, 4.85, -0.1, 0.6, 0.7, 0.6, "white"):ball(-0.4, 5.3, -0.2, 0.5, 0.45, 0.45, "white"):ball(-0.5, 5.65, -0.15, 0.14, 0.55, 0.12, "blush"):ball(-0.28, 5.65, -0.15, 0.14, 0.55, 0.12, "blush")
	k:on("pestle", 0.35, 5, -0.1, { bob(0.15, 0.9), press("y", -0.25) }, "moon"):cyl(0.35, 5.2, -0.1, 0.2, 1, "wood")
	k:on("moon"):cyl(0.35, 4.6, -0.1, 0.6, 0.5, "umber")
	k:on("orbitA", 0, 3, 0.2, { spin("y", 24) }):ring(0, 3, 0.2, 4.3, 0.12, "violet", { r = { 22, 0, 0 } }, 12):ball(2.15, 3, 0.2, 0.55, 0.55, 0.55, "sky")
	k:on("orbitB", 0, 3, 0.2, { spin("y", -40) }):ring(0, 3, 0.2, 3.6, 0.1, "brass", { r = { -50, 0, 0 } }, 10)
	k:root():cyl(1.75, 1.6, -0.9, 0.1, 1.9, "steel"):box(1.75, 2.35, -1.3, 0.06, 0.5, 0.75, "danger"):canister(-1.7, 1.2, 1.1, 0.65, 1.2, "mint")
end

-- Jellyfish bell full of stars with trailing arms
function Orbs.F48(k: any)
	k:on("bell", 0, 4, 0, { bob(0.24, 2.3), press("y", 0.3) })
	k:ball(0, 4.25, 0, 3.3, 2.5, 3.3, "violet", { m = "glass", t = 0.3 }):cyl(0, 3.75, 0, 3.4, 0.35, "pink"):ball(0, 4.3, 0, 2, 1.5, 2, "ink"):cyl(0, 3.55, 0, 2.9, 0.16, "cyan", { m = "neon" })
	k:crystal(0, 4.5, -0.9, 0.45, 0.55, "yellow", { m = "neon", k = true }):crystal(-0.7, 4.2, -0.75, 0.3, 0.4, "white", { m = "neon", k = true }):crystal(0.7, 4.3, -0.75, 0.34, 0.45, "cyan", { m = "neon", k = true }):eyes(3.85, -1.55, 0.9, 0.3)
	k:around(6, 1.1, function(x: number, z: number, _: number, index: number)
		k:on("arm" .. index, x, 3.5, z, { rock("x", 11, 2.3, index * 0.16), rock("z", 9, 2.8, index * 0.11) }, "bell")
		k:cyl(x, 2.9, z, 0.34, 1.1, if index % 2 == 0 then "pink" else "violet")
		k:on("tip" .. index, x, 2.35, z, { rock("x", 14, 2.3, index * 0.16 - 0.2) }, "arm" .. index)
		k:cyl(x, 1.9, z, 0.24, 1, "magenta"):ball(x, 1.35, z, 0.34, 0.34, 0.34, if index % 2 == 0 then "cyan" else "yellow", { m = "neon", k = true, d = index > 4 })
	end, 30)
	k:on("orbitA", 0, 4.1, 0, { spin("y", 30) }):ring(0, 4.1, 0, 4.3, 0.1, "cyan", { r = { 16, 0, 0 }, m = "neon" }, 12)
	k:on("orbitB", 0, 5.2, 0, { spin("y", -50) }):crystal(1.2, 5.45, 0, 0.36, 0.5, "yellow", { m = "neon", k = true }):crystal(-1.2, 5.3, 0, 0.3, 0.4, "white", { m = "neon", k = true })
	k:root():cyl(0, 0.75, 0, 2, 0.3, "ink"):canister(1.7, 1.2, 1.3, 0.65, 1.2, "mint")
end

-- Flying saucer with an alien pilot, chasing lights and a tractor beam
function Orbs.F52(k: any)
	k:cyl(0, 0.75, 0, 2.6, 0.3, "ink"):cyl(0, 0.92, 0, 2.1, 0.08, "lime", { m = "neon", k = true })
	k:cyl(0, 2.3, 0, 1.2, 1, "lime", { m = "glass", t = 0.72 }):cyl(0, 1.5, 0, 1.8, 0.9, "lime", { m = "glass", t = 0.76 })
	k:on("ore", 0, 1.7, 0, { spin("y", 80), bob(0.3, 1.6), press("y", 0.7) }):crystal(0, 1.7, 0, 0.8, 1, "violet", { m = "neon", k = true })
	k:on("ship", 0, 3.6, 0, { bob(0.16, 2), rock("z", 5, 3.1), rock("x", 4, 2.3) })
	k:ball(0, 3.5, 0, 4.9, 1.1, 4.9, "silver"):cyl(0, 3.55, 0, 5, 0.22, "slate"):cyl(0, 3.05, 0, 2.1, 0.4, "navy"):cyl(0, 3.95, 0, 2.7, 0.35, "mint")
	k:ball(0, 4.55, 0, 2.2, 2, 2.2, "sky", { m = "glass", t = 0.55 }):ball(0, 4.65, 0, 1.05, 1.05, 0.95, "lime", { k = true }):ball(0, 4.15, 0.1, 0.8, 0.6, 0.7, "indigo"):eyes(4.7, -0.44, 0.48, 0.34, "black")
	k:pair(function(s: number)
		k:cyl(s * 0.35, 5.25, 0, 0.07, 0.4, "lime", { d = true }):ball(s * 0.35, 5.48, 0, 0.18, 0.18, 0.18, "danger", { m = "neon", k = true, d = true })
	end)
	k:on("lights", 0, 3.5, 0, { spin("y", 120) }, "ship"):around(8, 2.25, function(x: number, z: number, _: number, index: number)
		k:ball(x, 3.38, z, 0.36, 0.3, 0.36, if index % 2 == 0 then "danger" else "yellow", { m = "neon", k = true, d = index % 4 == 0 })
	end)
	k:on("orbit", 0, 2.6, 0, { spin("y", -45) }):ring(0, 2.6, 0, 3.7, 0.1, "violet", { r = { 12, 0, 0 } }, 10)
	k:root():canister(1.8, 1.2, 1.1, 0.6, 1.1, "mint")
end

-- Standing gate with a turning spiral and floating shards of another place
function Orbs.F54(k: any)
	k:box(0, 0.8, -0.2, 2.4, 0.4, 2.2, "ink"):box(0, 1.1, 0.1, 1.9, 0.3, 1.5, "slate")
	k:ring(0, 3.45, 0.3, 4, 0.55, "indigo", { r = { 90, 0, 0 } }, 14)
	for bolt = 0, 5 do
		local a = math.rad(bolt * 60 + 30)
		k:box(math.sin(a) * 2, 3.45 + math.cos(a) * 2, 0.3, 0.55, 0.6, 0.85, if bolt % 2 == 0 then "orange" else "brass", { r = { 0, 0, -bolt * 60 - 30 } })
	end
	k:on("swirl", 0, 3.45, 0.3, { spin("z", 70), kick("z", 120) })
	k:cyl(0, 3.45, 0.35, 3.5, 0.12, "purple", { r = { 90, 0, 0 }, m = "neon" }):cyl(0, 3.45, 0.25, 1.2, 0.16, "white", { r = { 90, 0, 0 }, m = "neon", k = true })
	for arm = 0, 2 do
		local a = math.rad(arm * 120)
		k:ball(math.sin(a) * 0.95, 3.45 + math.cos(a) * 0.95, 0.24, 0.5, 1.5, 0.14, "magenta", { r = { 0, 0, -arm * 120 + 48 }, k = true }):ball(math.sin(a + 0.9) * 1.3, 3.45 + math.cos(a + 0.9) * 1.3, 0.24, 0.3, 0.9, 0.14, "cyan", { r = { 0, 0, -arm * 120 + 4 }, k = true })
	end
	k:on("shards", 0, 3.3, -0.6, { spin("y", 26), bob(0.15, 2.4) })
	k:crystal(1.5, 2.3, -1, 0.5, 0.9, "cyan", { m = "glass" }):crystal(-1.5, 3.9, -0.9, 0.42, 0.8, "magenta", { m = "glass" }):box(-1.5, 1.9, 0.8, 0.55, 0.55, 0.55, "lime", { r = { 30, 30, 0 }, d = true })
	k:on("orbit", 0, 3.45, 0.3, { spin("y", 50) }):ring(0, 3.45, 0.3, 4.7, 0.1, "cyan", { r = { 30, 0, 0 }, m = "neon" }, 12)
	k:root():canister(-1.7, 1.2, 1.4, 0.65, 1.3, "mint"):canister(1.7, 1.2, 1.4, 0.65, 1.3, "orange", { d = true })
end

-- Black hole, full size: a hard black core, two tilted discs and cubes falling in
function Orbs.F58(k: any)
	k:on("core", 0, 4.6, 0, { bob(0.12, 3) }):ball(0, 4.6, 0, 3.6, 3.6, 3.6, "black", { k = true }):ring(0, 4.6, -0.2, 3.9, 0.22, "white", { r = { 90, 0, 0 }, m = "neon", k = true }, 16)
	k:on("discA", 0, 4.6, 0, { spin("y", 60) }, "core"):ring(0, 4.6, 0, 6.4, 0.7, "lava", { r = { 24, 0, 0 }, m = "neon" }, 16):ring(0, 4.6, 0, 7.8, 0.42, "amber", { r = { 24, 0, 0 } }, 16)
	k:on("discB", 0, 4.6, 0, { spin("y", -42) }, "core"):ring(0, 4.6, 0, 8.3, 0.3, "violet", { r = { -62, 20, 0 }, m = "neon" }, 16)
	for index = 1, 3 do
		k:on("fall" .. index, 0, 4.6, 0, { spin("y", 90 + index * 26), rock("z", 18, 2.2 + index * 0.4, index * 0.3) }, "core")
		k:box(1.9 + index * 0.55, 4.6 + index * 0.35, 0, 0.75, 0.75, 0.75, ({ "slate", "indigo", "steel" })[index], { r = { index * 34, index * 50, 0 } }):box(-2.3 - index * 0.35, 4.3, 0, 0.45, 0.45, 0.45, "violet", { r = { 20, index * 60, 0 }, d = true })
	end
	k:on("out", 0, 2.5, -2.4, { spin("z", 70), press("z", -2) }):crystal(0, 2.4, -2.8, 0.9, 1.3, "cyan", { r = { 90, 0, 0 }, m = "neon", k = true })
	k:root():cyl(0, 0.9, 0, 4.2, 0.8, "ink"):cyl(0, 1.4, 0, 3.2, 0.3, "orange"):around(4, 1.9, function(x: number, z: number, d: number)
		k:box(x, 1.9, z, 0.6, 1.5, 0.5, "slate", { r = { -18, d, 0 } })
	end, 45)
	k:canister(0, 1.9, 2.9, 0.9, 1.7, "mint")
end

-- Silver world tree: a whole small world in its crown and star fruit under the leaves
function Orbs.F59(k: any)
	k:ball(0, 0.95, 0, 3.5, 1, 3.5, "ink"):around(5, 1.2, function(x: number, z: number, d: number, index: number)
		k:cyl(x, 1.15, z, 0.45, 1.5, "silver", { r = { 62, d, 0 }, m = "metal", d = index > 3 })
	end, 15)
	k:cyl(0, 1.9, 0, 0.95, 1.5, "silver", { m = "metal" }):cyl(0.1, 2.9, 0, 0.7, 0.9, "silver", { r = { 0, 0, -8 }, m = "metal" })
	k:on("crown", 0, 3.3, 0, { rock("z", 3, 3.4), press("y", 0.2) })
	k:cyl(-0.65, 3.4, 0, 0.36, 1.3, "silver", { r = { 0, 0, 52 }, m = "metal" }):cyl(0.75, 3.45, 0.1, 0.36, 1.3, "silver", { r = { 0, 0, -50 }, m = "metal" })
	k:ball(0, 4.55, 0.1, 2.3, 1.7, 2.2, "ice"):ball(-1.25, 4.1, 0, 1.6, 1.2, 1.6, "frost"):ball(1.3, 4.15, 0.1, 1.6, 1.25, 1.6, "frost"):ball(0, 4.1, -0.9, 1.5, 1.05, 1.3, "silver"):ball(0, 5.25, 0.1, 1.3, 1, 1.2, "white")
	for index, at in { { -1.3, 3.2, -0.5 }, { 1.35, 3.25, -0.4 }, { 0.25, 3.2, -1.3 }, { -0.5, 3.35, 0.9 } } do
		k:on("fruit" .. index, at[1], at[2] + 0.5, at[3], { rock("z", 12, 2, index * 0.25) }, "crown"):cyl(at[1], at[2] + 0.25, at[3], 0.05, 0.5, "silver", { d = true }):crystal(at[1], at[2] - 0.15, at[3], 0.46, 0.6, "yellow", { m = "neon", k = true })
	end
	k:on("orbitA", 0, 4.3, 0, { spin("y", 22) }):ring(0, 4.3, 0, 4.7, 0.1, "violet", { r = { 14, 0, 0 }, m = "neon" }, 14):ball(2.35, 4.3, 0, 0.5, 0.5, 0.5, "teal")
	k:on("orbitB", 0, 2.3, 0, { spin("y", -38) }):ring(0, 2.3, 0, 2.7, 0.1, "brass", { r = { -12, 0, 0 } }, 10):ball(-1.35, 2.3, 0, 0.36, 0.36, 0.36, "moon")
	k:root():canister(1.6, 1.2, 1.4, 0.65, 1.1, "mint")
end

return Orbs
