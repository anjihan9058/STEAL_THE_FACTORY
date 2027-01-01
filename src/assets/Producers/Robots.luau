--!strict
-- Family R: a head, jointed limbs and a tool that matches the name.

local Kit = require(script.Parent.Parent.Kit)
local bob, spin, rock, press, kick = Kit.bob, Kit.spin, Kit.rock, Kit.press, Kit.kick

local Robots: { [string]: (k: any) -> () } = {}

-- Bean robot: tin-can body, kidney-bean head, leaf antenna and a ladle
function Robots.F06(k: any)
	k:cyl(-0.6, 0.85, 0, 0.75, 0.6, "navy"):cyl(0.6, 0.85, 0, 0.75, 0.6, "navy")
	k:on("body", 0, 1.1, 0, { rock("z", 3, 1.3) })
	k:cyl(0, 2, 0, 2.3, 1.9, "steel"):cyl(0, 2, 0, 2.36, 1.1, "green"):cyl(0, 1.05, 0, 2.45, 0.2, "silver"):cyl(0, 2.98, 0, 2.45, 0.2, "silver")
	k:ball(-0.25, 2, -1.12, 0.6, 0.8, 0.2, "cream", { r = { 0, 0, 30 } }):ball(0.25, 1.85, -1.12, 0.6, 0.8, 0.2, "cream", { r = { 0, 0, -30 }, d = true })
	k:on("head", 0, 3.1, 0, { rock("z", 7, 1.9) }, "body")
	k:ball(-0.3, 3.9, 0, 1.5, 1.7, 1.4, "lime", { r = { 0, 0, 24 } }):ball(0.5, 4.05, 0, 1.4, 1.5, 1.35, "lime", { r = { 0, 0, -18 } })
	k:eyes(4.05, -0.62, 0.95, 0.36):box(0.05, 3.55, -0.68, 0.6, 0.12, 0.1, "navy", { k = true, d = true })
	k:on("leaf", 0.1, 4.7, 0, { rock("z", 12, 1.1) }, "head")
	k:cyl(0.1, 4.95, 0, 0.12, 0.6, "leaf"):ball(-0.3, 5.3, 0, 0.9, 0.2, 0.5, "leaf", { r = { 0, 0, -20 } }):ball(0.5, 5.3, 0, 0.9, 0.2, 0.5, "green", { r = { 0, 0, 20 } })
	k:on("armR", 1.15, 2.6, 0, { rock("x", 12, 1.3), kick("x", 65) }, "body")
	k:cyl(1.5, 2.3, -0.2, 0.34, 1.2, "iron", { r = { 30, 0, 20 } }):cyl(1.7, 2.1, -1, 0.14, 1.5, "wood", { r = { 80, 0, 0 } }):ball(1.7, 2, -1.8, 0.75, 0.5, 0.75, "steel")
	k:on("armL", -1.15, 2.6, 0, { rock("x", -12, 1.3) }, "body"):cyl(-1.5, 2.2, -0.1, 0.34, 1.2, "iron", { r = { 18, 0, -20 } }):ball(-1.7, 1.6, -0.25, 0.55, 0.55, 0.55, "orange")
	k:root():canister(0, 2.1, 1.45, 0.8, 1.4, "mint")
end

-- Robot dog: cog collar, cog ears and a whirling tail
function Robots.F17(k: any)
	k:on("body", 0, 1.8, 0, { bob(0.08, 0.9) })
	k:box(0, 2, 0.35, 1.5, 1.2, 2.5, "steel"):box(0, 2.66, 0.35, 1.2, 0.16, 2.1, "orange"):box(0, 2, 1.64, 1, 0.8, 0.12, "navy", { d = true })
	k:pair(function(s: number)
		for index, z in { -0.55, 1.25 } do
			k:on("leg" .. s .. index, s * 0.65, 1.7, z, { rock("x", 10, 0.9, if (index == 1) == (s > 0) then 0 else 0.5) })
			k:cyl(s * 0.72, 1.35, z, 0.36, 1.3, "iron"):box(s * 0.72, 0.75, z - 0.1, 0.52, 0.35, 0.75, "navy"):cyl(s * 0.72, 1.8, z, 0.6, 0.3, "orange", { r = { 0, 0, 90 } })
		end
	end)
	k:on("collar", 0, 2.7, -0.95, { spin("z", 60) }, "body")
	for tooth = 0, 3 do
		k:box(0, 2.7, -0.95, 0.42, 1.9, 0.3, "brass", { r = { 0, 0, tooth * 45 }, m = "metal" })
	end
	k:on("head", 0, 3, -1.1, { rock("z", 9, 1.8), kick("x", -18) }, "body")
	k:box(0, 3.45, -1.35, 1.7, 1.35, 1.4, "silver"):box(0, 3.1, -2.2, 1, 0.7, 0.7, "steel"):ball(0, 3.35, -2.58, 0.42, 0.34, 0.26, "navy"):box(0, 3.65, -2.07, 1.4, 0.55, 0.1, "navy"):box(-0.36, 3.65, -2.14, 0.34, 0.34, 0.06, "cyan", { m = "neon", k = true }):box(0.36, 3.65, -2.14, 0.34, 0.34, 0.06, "cyan", { m = "neon", k = true })
	k:box(0, 2.72, -2.25, 0.45, 0.14, 0.6, "rose", { d = true })
	k:pair(function(s: number)
		k:on("ear" .. s, s * 0.9, 4, -1.2, { spin("x", 70 * s) }, "head")
		k:cyl(s * 1, 4.05, -1.2, 0.95, 0.24, "orange", { r = { 0, 0, 90 } }):box(s * 1, 4.05, -1.2, 0.22, 1.25, 0.3, "orange"):box(s * 1, 4.05, -1.2, 0.22, 0.3, 1.25, "orange")
	end)
	k:on("tail", 0, 2.5, 1.6, { rock("z", 26, 0.5) }, "body"):cyl(0, 3, 1.95, 0.18, 1.3, "iron", { r = { 30, 0, 0 } })
	k:on("tailgear", 0, 3.6, 2.3, { spin("z", 180) }, "tail"):cyl(0, 3.6, 2.3, 0.7, 0.22, "brass", { r = { 90, 0, 0 }, m = "metal" }):box(0, 3.6, 2.3, 0.95, 0.24, 0.2, "brass"):box(0, 3.6, 2.3, 0.24, 0.95, 0.2, "brass")
	k:root():canister(1.35, 1.3, 1.7, 0.6, 1, "mint")
end

-- Octopus welder with a mask, six working arms and a torch
function Robots.F29(k: any)
	k:on("body", 0, 2.2, 0.1, { bob(0.14, 2) })
	k:ball(0, 3.55, 0.3, 2.9, 2.9, 2.7, "purple"):ball(0, 2.35, 0.1, 2.3, 1, 2.1, "violet")
	k:on("mask", 0, 4.3, -0.6, { rock("x", 2, 2), kick("x", 46) }, "body")
	k:box(0, 3.5, -1.15, 1.9, 1.6, 0.35, "slate", { r = { 4, 0, 0 } }):box(0, 3.75, -1.36, 1.3, 0.55, 0.12, "lime", { r = { 4, 0, 0 }, m = "neon", k = true }):cyl(0, 4.35, 0.05, 2.5, 0.2, "orange", { r = { 12, 0, 0 } })
	k:around(6, 1.25, function(x: number, z: number, degrees: number, index: number)
		k:on("arm" .. index, x * 0.6, 2.2, z * 0.6 + 0.1, { rock("x", 7, 1.6, index * 0.17), rock("z", 6, 1.9, index * 0.13) }, "body")
		k:cyl(x * 1.05, 1.65, z * 1.05 + 0.1, 0.55, 1.5, "purple", { r = { 38, degrees, 0 } }):ball(x * 1.5, 1, z * 1.5 + 0.1, 0.62, 0.5, 0.62, if index % 2 == 0 then "orange" else "violet")
	end, 30)
	k:on("torch", 1.5, 2.6, -0.7, { rock("x", 9, 1.3), kick("x", 32) }, "body")
	k:cyl(1.6, 2.3, -1.1, 0.45, 1.6, "purple", { r = { 64, 0, -10 } }):cyl(1.72, 1.9, -1.95, 0.3, 0.8, "brass", { r = { 110, 0, 0 } })
	k:on("flame", 1.74, 1.7, -2.3, { rock("z", 30, 0.16) }, "torch"):cone(1.74, 1.6, -2.45, 0.34, 0.6, "cyan", { r = { -120, 0, 0 }, m = "neon", k = true }, 2)
	k:root():box(0.4, 1.05, -1.95, 1.9, 0.18, 0.9, "steel"):box(0.4, 1.17, -1.95, 1.9, 0.08, 0.12, "amber", { m = "neon", k = true }):box(0.4, 0.8, -1.95, 1.3, 0.4, 0.6, "navy", { d = true })
	k:canister(-1.7, 1.6, 1.3, 0.75, 1.8, "mint"):canister(-1, 1.5, 1.85, 0.6, 1.5, "danger", { d = true })
end

-- Crocodile robot with snapping jaws and a horseshoe magnet on its back
function Robots.F32(k: any)
	k:on("body", 0, 1.4, 0.4, { bob(0.06, 1.7) })
	k:box(0, 1.65, 0.7, 1.9, 1.1, 2.6, "leaf"):box(0, 1.2, 0.7, 1.6, 0.4, 2.5, "lime"):box(0, 2.3, 0.7, 0.5, 0.35, 2.4, "forest")
	k:pair(function(s: number)
		for _, z in { -0.2, 1.6 } do
			k:box(s * 1.15, 1, z, 0.6, 0.9, 0.7, "forest"):box(s * 1.25, 0.7, z - 0.2, 0.7, 0.26, 0.9, "navy", { d = true })
		end
		k:ball(s * 0.6, 2.55, -0.75, 0.6, 0.6, 0.55, "lime"):ball(s * 0.6, 2.62, -0.98, 0.34, 0.4, 0.24, "danger", { m = "neon", k = true })
	end)
	k:on("jaw", 0, 1.9, -0.5, { rock("x", 7, 1.7, 0.1), kick("x", 24) }, "body")
	k:box(0, 2.05, -1.55, 1.45, 0.5, 2.2, "leaf"):ball(-0.35, 2.4, -2.45, 0.4, 0.3, 0.4, "forest", { d = true }):ball(0.35, 2.4, -2.45, 0.4, 0.3, 0.4, "forest", { d = true })
	for tooth = 0, 3 do
		k:pair(function(s: number)
			k:wedge(s * 0.62, 1.68, -0.85 - tooth * 0.5, 0.18, 0.34, 0.3, "ivory", { r = { 180, 0, 0 }, d = tooth % 2 == 1 })
		end)
	end
	k:on("body"):box(0, 1.35, -1.5, 1.35, 0.35, 2, "green")
	k:on("tail", 0, 1.6, 2, { rock("y", 16, 1.7) }, "body"):box(0, 1.5, 2.2, 1, 0.7, 0.7, "leaf"):wedge(0, 1.75, 2.45, 0.3, 0.6, 0.5, "forest", { r = { 0, 180, 0 } })
	k:on("magnet", 0, 2.6, 0.9, { rock("z", 9, 2.2), press("y", 0.5) }, "body")
	k:cyl(0, 2.75, 0.9, 0.5, 0.6, "iron")
	for step = 0, 4 do
		local a = math.rad(-180 + step * 45)
		k:box(math.cos(a) * 1.15, 4.3 + math.sin(a) * 1.15, 0.9, 0.95, 0.62, 0.7, "danger", { r = { 0, 0, -180 + step * 45 + 90 } })
	end
	k:pair(function(s: number)
		k:box(s * 1.15, 4.85, 0.9, 0.62, 0.9, 0.7, "danger"):box(s * 1.15, 5.45, 0.9, 0.64, 0.5, 0.72, "silver")
	end)
	k:on("scrap", 0, 5.2, 0.9, { spin("y", 110), bob(0.15, 1) }, "magnet"):box(0.2, 5.3, 0.9, 0.5, 0.2, 0.5, "iron", { r = { 20, 0, 30 } }):cyl(-0.25, 5.5, 1, 0.35, 0.3, "copper", { r = { 50, 0, 0 }, d = true })
	k:root():canister(-1.65, 1.2, 1.9, 0.6, 1, "mint")
end

-- The classic robot: visor head, glowing chest, tracks, wrench and claw
function Robots.F33(k: any)
	k:pair(function(s: number)
		k:box(s * 0.95, 0.95, 0.1, 0.8, 0.8, 2.9, "navy"):cyl(s * 0.95, 0.95, -1.35, 0.8, 0.84, "iron", { r = { 0, 0, 90 } }):cyl(s * 0.95, 0.95, 1.55, 0.8, 0.84, "iron", { r = { 0, 0, 90 } })
	end)
	k:on("body", 0, 1.4, 0.1, { rock("y", 4, 2.6) })
	k:box(0, 2.45, 0.1, 2.6, 2, 1.8, "blue"):box(0, 1.45, 0.1, 1.8, 0.35, 1.5, "slate"):cyl(0, 2.55, -0.85, 1.2, 0.3, "orange", { r = { 90, 0, 0 } }):cyl(0, 2.55, -0.95, 0.8, 0.3, "cyan", { r = { 90, 0, 0 }, m = "neon", k = true })
	k:box(-0.9, 1.9, -0.85, 0.5, 0.14, 0.1, "yellow", { d = true }):box(0.9, 1.9, -0.85, 0.5, 0.14, 0.1, "danger", { d = true })
	k:on("head", 0, 3.6, 0, { rock("y", 16, 3.3) }, "body")
	k:cyl(0, 3.6, 0.05, 0.7, 0.4, "iron"):box(0, 4.4, 0, 1.9, 1.3, 1.5, "silver"):box(0, 4.45, -0.78, 1.5, 0.55, 0.14, "navy"):box(-0.36, 4.47, -0.87, 0.36, 0.3, 0.06, "cyan", { m = "neon", k = true }):box(0.36, 4.47, -0.87, 0.36, 0.3, 0.06, "cyan", { m = "neon", k = true })
	k:cyl(-1.05, 4.4, 0, 0.6, 0.25, "orange", { r = { 0, 0, 90 } }):cyl(1.05, 4.4, 0, 0.6, 0.25, "orange", { r = { 0, 0, 90 } }):cyl(0, 5.3, 0, 0.1, 0.6, "iron"):ball(0, 5.7, 0, 0.35, 0.35, 0.35, "danger", { m = "neon", k = true })
	k:pair(function(s: number)
		k:on("arm" .. s, s * 1.5, 3, 0.1, { rock("x", 14, 2.6, 0.25 * s), kick("x", if s > 0 then 75 else 20) }, "body")
		k:ball(s * 1.65, 3.05, 0.1, 0.95, 0.95, 0.95, "orange"):cyl(s * 1.8, 2.3, -0.05, 0.5, 1.2, "steel"):ball(s * 1.8, 1.65, -0.15, 0.6, 0.6, 0.6, "navy"):cyl(s * 1.8, 1.55, -0.7, 0.45, 1, "blue", { r = { 90, 0, 0 } })
		if s > 0 then
			k:cyl(1.8, 1.55, -1.5, 0.22, 1, "silver", { r = { 90, 0, 0 } }):box(1.56, 1.55, -2.1, 0.24, 0.3, 0.6, "silver"):box(2.04, 1.55, -2.1, 0.24, 0.3, 0.6, "silver"):box(1.8, 1.55, -1.85, 0.7, 0.3, 0.3, "silver")
		else
			k:wedge(-2.02, 1.55, -1.5, 0.24, 0.34, 0.8, "orange", { r = { 0, 180, 90 } }):wedge(-1.58, 1.55, -1.5, 0.24, 0.34, 0.8, "orange", { r = { 0, 180, -90 } })
		end
	end)
	k:root():canister(0, 2.5, 1.35, 0.9, 1.6, "mint")
end

-- Vault giant: a safe door for a chest, huge fists and a stack of bullion
function Robots.F49(k: any)
	k:pair(function(s: number)
		k:box(s * 0.8, 1, 0.2, 0.95, 0.95, 1.2, "iron"):box(s * 0.8, 0.68, 0, 1.1, 0.3, 1.6, "navy")
	end)
	k:on("body", 0, 1.5, 0.2, { bob(0.07, 2.6) })
	k:box(0, 2.95, 0.3, 3.1, 2.9, 1.9, "steel"):box(0, 2.95, 0.3, 3.3, 0.35, 2, "iron"):box(0, 4.35, 0.3, 3.3, 0.25, 2.1, "gold")
	k:on("door", -1.1, 3, -0.7, { rock("y", 2, 2.6), kick("y", 38) }, "body")
	k:cyl(0, 3, -0.8, 2.4, 0.4, "silver", { r = { 90, 0, 0 }, m = "metal" }):cyl(0, 3, -0.95, 1.9, 0.3, "slate", { r = { 90, 0, 0 } })
	k:around(6, 0, function(_: number, _: number, degrees: number)
		local a = math.rad(degrees)
		k:cyl(math.sin(a) * 1.02, 3 + math.cos(a) * 1.02, -1.02, 0.26, 0.16, "gold", { r = { 90, 0, 0 }, d = true })
	end)
	k:on("wheel", 0, 3, -1.2, { spin("z", 30), kick("z", 180) }, "door")
	for spoke = 0, 2 do
		k:box(0, 3, -1.25, 0.18, 1.5, 0.16, "gold", { r = { 0, 0, spoke * 60 }, m = "metal" })
	end
	k:cyl(0, 3, -1.3, 0.5, 0.3, "orange", { r = { 90, 0, 0 } })
	k:on("body"):box(0, 4.95, 0.15, 1.3, 1, 1.2, "iron"):box(0, 5.02, -0.5, 1, 0.34, 0.1, "amber", { m = "neon", k = true }):box(0, 5.5, 0.15, 1.5, 0.2, 1.4, "gold")
	k:pair(function(s: number)
		k:on("arm" .. s, s * 1.7, 4, 0.3, { rock("x", 7, 2.6, 0.25 * s), kick("x", 22) }, "body")
		k:ball(s * 1.95, 3.9, 0.3, 1.1, 1.2, 1.2, "gold"):cyl(s * 2.1, 2.9, 0.2, 0.6, 1.3, "iron"):box(s * 2.1, 1.85, 0, 1.05, 1.1, 1.2, "steel"):box(s * 2.1, 1.5, -0.65, 0.95, 0.35, 0.2, "navy", { d = true })
	end)
	k:root()
	for index, at in { { -0.5, 0.8, -1.7 }, { 0.5, 0.8, -1.7 }, { 0, 1.15, -1.7 } } do
		k:box(at[1], at[2], at[3], 0.9, 0.34, 0.5, "gold", { m = "metal", d = index == 2, k = true })
	end
	k:canister(0, 2.8, 1.7, 0.9, 1.7, "mint")
end

-- Planet smith: glowing forge belly, hammer arm and a small world on the anvil
function Robots.F56(k: any)
	k:cyl(-0.7, 1, 0.9, 0.9, 1, "iron"):cyl(0.7, 1, 0.9, 0.9, 1, "iron")
	k:on("body", 0, 1.5, 0.9, { bob(0.08, 1.8) })
	k:ball(0, 2.7, 0.9, 2.8, 2.7, 2.1, "indigo"):cyl(0, 2.65, 0.9, 2.84, 0.35, "brass", { m = "metal" }):box(0, 2.55, -0.1, 1.3, 1, 0.3, "navy"):box(0, 2.5, -0.24, 1, 0.65, 0.12, "lava", { m = "neon", k = true })
	k:on("head", 0, 4, 0.8, { rock("x", 6, 1.8) }, "body")
	k:ball(0, 4.5, 0.7, 1.6, 1.4, 1.5, "silver"):box(0, 4.55, 0, 1.15, 0.35, 0.2, "amber", { m = "neon", k = true }):ball(0, 4.0, 0.1, 1.3, 1, 0.7, "orange"):wedge(0, 5.3, 0.9, 0.3, 0.6, 1.2, "danger")
	k:on("hammer", 1.4, 3.5, 0.8, { rock("x", 10, 1.8), kick("x", -70) }, "body")
	k:ball(1.55, 3.5, 0.8, 1, 1, 1, "brass"):cyl(1.8, 3.9, 0.3, 0.5, 1.5, "indigo", { r = { -38, 0, -10 } }):cyl(1.85, 4.55, -0.3, 0.22, 1.6, "wood", { r = { -60, 0, 0 } }):box(1.85, 5, -1, 0.85, 1.1, 0.85, "iron"):box(1.85, 4.45, -1.02, 0.9, 0.2, 0.9, "orange")
	k:on("tongs", -1.4, 3.3, 0.7, { rock("x", 4, 1.8) }, "body")
	k:ball(-1.5, 3.3, 0.8, 0.95, 0.95, 0.95, "brass"):cyl(-1.45, 2.8, -0.1, 0.45, 1.5, "indigo", { r = { 62, 14, 0 } }):box(-1.05, 2.5, -1, 0.14, 0.3, 1, "steel", { r = { 0, 24, 0 } })
	k:root():box(0, 0.95, -1.35, 1.3, 0.8, 1, "navy"):box(0, 1.5, -1.35, 2.2, 0.4, 1.2, "iron"):wedge(-1.25, 1.5, -1.35, 0.8, 0.35, 0.5, "iron", { r = { 0, 90, 180 } })
	k:on("world", 0, 2.25, -1.35, { spin("y", 50), bob(0.05, 1.8) })
	k:ball(0, 2.3, -1.35, 1.15, 1.15, 1.15, "teal"):ball(0.28, 2.5, -1.65, 0.6, 0.5, 0.5, "lime"):ball(-0.3, 2.1, -1.1, 0.6, 0.4, 0.6, "sand", { d = true }):ring(0, 2.3, -1.35, 1.9, 0.14, "amber", { r = { 18, 0, 12 }, m = "neon" }, 10)
	k:root():canister(0, 2.6, 2.2, 0.8, 1.5, "mint")
end

return Robots
