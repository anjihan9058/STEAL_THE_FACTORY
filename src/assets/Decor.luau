--!strict
-- Appearance pieces: factory stages, docks, rail decorations, sellers, lights, trophies, star upgrades and seat badges.
-- Colours "a" and "b" come from the chosen cosmetic.

local Kit = require(script.Parent.Kit)
local bob, spin, rock, kick = Kit.bob, Kit.spin, Kit.rock, Kit.kick

local Decor: { [string]: (k: any) -> () } = {}

-- Factory stages add height and a new outline behind the shed (origin: shed centre, roof at 10)
function Decor.stage_1(k: any)
	k:box(-8, 11.4, 0.5, 5, 1.6, 3, "b"):box(6, 11.1, 0.4, 3.4, 1, 2.6, "a")
end
function Decor.stage_2(k: any)
	k:cyl(7, 14, 0, 2.6, 7, "a"):cyl(7, 17.8, 0, 3.2, 0.8, "b"):on("gear", -6, 13.5, 0, { spin("z", 30) })
	k:cyl(-6, 13.5, 0, 5, 0.9, "b", { r = { 90, 0, 0 } })
	for tooth = 0, 5 do
		local a = math.rad(tooth * 60)
		k:box(-6 + math.sin(a) * 2.7, 13.5 + math.cos(a) * 2.7, 0, 1.2, 1.2, 0.9, "b", { r = { 0, 0, -tooth * 60 } })
	end
	k:cyl(-6, 13.5, -0.3, 1.8, 0.9, "navy", { r = { 90, 0, 0 } })
end
function Decor.stage_3(k: any)
	k:box(0, 13.5, 0.4, 22, 6.4, 4.4, "a"):box(0, 16.9, 0.4, 23, 0.6, 5, "b")
	for window = -2, 2 do
		k:box(window * 4.2, 13.6, -1.85, 2.6, 2.6, 0.2, "sky", { k = true })
	end
	k:pair(function(s: number)
		k:cyl(s * 9, 20, 0.6, 2, 6, "b"):cyl(s * 9, 23.2, 0.6, 2.6, 0.7, "orange")
	end)
end
function Decor.stage_4(k: any)
	k:cyl(0, 11.6, 0, 11, 2.4, "a"):ball(0, 13, 0, 10.5, 9, 10.5, "b", { m = "glass", t = 0.35 }):ball(0, 14, 0, 4, 4, 4, "violet", { m = "neon", k = true })
	k:on("atom", 0, 14, 0, { spin("y", 40) }):ring(0, 14, 0, 8, 0.35, "cyan", { r = { 30, 0, 0 }, m = "neon", k = true }, 14)
	k:root():pair(function(s: number)
		k:cyl(s * 10, 13, 0, 2.4, 5, "a"):ball(s * 10, 15.6, 0, 2.6, 2.6, 2.6, "b")
	end)
end
function Decor.stage_5(k: any)
	for index, at in { { -9, 17, 1 }, { 0, 21, 0 }, { 9, 18, 1 } } do
		k:on("isle" .. index, at[1], at[2], at[3], { bob(0.5, 4, index * 0.3) })
		k:cyl(at[1], at[2], at[3], 7, 1.2, "a"):cyl(at[1], at[2] - 1, at[3], 5, 1, "umber"):cyl(at[1], at[2] - 1.9, at[3], 2.6, 1, "umber"):cyl(at[1], at[2] + 2, at[3], 0.8, 3, "wood"):ball(at[1], at[2] + 4.2, at[3], 4.4, 3.4, 4.4, "b"):ball(at[1] + 1.6, at[2] + 0.9, at[3] - 1.8, 1, 1, 1, "pink")
		k:root()
	end
	k:pair(function(s: number)
		k:box(s * 5, 14, 0.5, 0.5, 8, 0.5, "b", { r = { 0, 0, s * 28 } })
	end)
end
function Decor.stage_6(k: any)
	k:cyl(0, 16, 0, 3.4, 11, "a"):on("wheel", 0, 20, 0, { spin("y", 14) }):ring(0, 20, 0, 17, 1.6, "a", nil, 16)
	for spoke = 0, 1 do
		k:box(0, 20, 0, 15, 0.9, 0.9, "b", { r = { 0, spoke * 90, 0 } })
	end
	k:around(8, 8.6, function(x: number, z: number, d: number)
		k:box(x * 1.02, 20, z * 1.02, 1.6, 0.6, 1.8, "cyan", { r = { 0, d, 0 }, m = "neon", k = true })
	end)
	k:root():cyl(0, 22.4, 0, 5, 2, "b"):cyl(0, 25, 0, 0.4, 4, "steel"):ball(0, 27.2, 0, 0.9, 0.9, 0.9, "danger", { m = "neon", k = true })
end
function Decor.stage_7(k: any)
	k:cyl(0, 11.2, 0, 8, 1.8, "b"):on("world", 0, 20, 0, { spin("y", 10), bob(0.4, 5) })
	k:ball(0, 20, 0, 12, 12, 12, "a"):ball(2.6, 22, -3.6, 6, 4.6, 4, "b"):ball(-3.4, 18.4, -3, 5, 4, 4, "b"):ball(0, 17, 4, 6, 3.6, 4, "b"):ring(0, 20, 0, 17.5, 0.8, "amber", { r = { 18, 0, 8 } }, 18)
	k:on("moon", 0, 20, 0, { spin("y", -22) }):ball(10.5, 22, 0, 2.4, 2.4, 2.4, "moon")
end
function Decor.stage_8(k: any)
	k:cyl(0, 11.2, 0, 8, 1.8, "a"):on("galaxy", 0, 22, 0, { spin("y", 12), rock("x", 6, 9) }):ball(0, 22, 0, 5, 4, 5, "b", { m = "neon" })
	for arm = 0, 2 do
		for step = 0, 5 do
			local a = math.rad(arm * 120 + step * 26)
			local radius = 3.4 + step * 1.15
			k:ball(math.cos(a) * radius, 22 + math.sin(step) * 0.3, math.sin(a) * radius, 3 - step * 0.26, 0.9, 2.2 - step * 0.16, if step % 2 == 0 then "violet" else "b", { r = { 0, 90 - math.deg(a), 0 }, m = "neon" })
		end
	end
	k:on("stars", 0, 22, 0, { spin("y", -8) }):around(8, 11, function(x: number, z: number, _: number, index: number)
		k:crystal(x, 22 + (index % 3 - 1) * 2.4, z, 0.8, 1.2, if index % 2 == 0 then "cyan" else "yellow", { m = "neon", k = true })
	end)
end

-- Arrival docks (footprint 6 x 6, outlet toward -Z)
function Decor.dock_classic(k: any)
	k:cyl(0, 0.2, 0, 5.8, 0.4, "b"):cyl(0, 0.5, 0, 5, 0.3, "porcelain"):ring(0, 0.68, 0, 5.3, 0.55, "a", nil, 12):box(0, 0.55, -2.8, 1.8, 0.5, 0.9, "slate"):box(0, 0.62, -3.05, 1.2, 0.3, 0.4, "cyan", { m = "neon", k = true })
	k:around(4, 2.55, function(x: number, z: number, d: number, index: number)
		k:on("tooth" .. index, x, 0.9, z, { kick("x", 38) }):box(x, 1.1, z, 0.9, 1, 0.5, "a", { r = { -18, d, 0 } })
		k:root()
	end, 45)
end
function Decor.dock_gear(k: any)
	k:cyl(0, 0.2, 0, 5.4, 0.4, "b"):on("gear", 0, 0.5, 0, { spin("y", 18), kick("y", 60) }):cyl(0, 0.5, 0, 4.8, 0.5, "a")
	k:around(8, 2.6, function(x: number, z: number, d: number)
		k:box(x, 0.5, z, 1, 0.5, 0.9, "a", { r = { 0, d, 0 } })
	end):cyl(0, 0.78, 0, 2.6, 0.2, "brass"):root():box(0, 0.5, -3, 1.6, 0.5, 0.7, "b")
end
function Decor.dock_ship(k: any)
	k:box(0, 0.3, 0, 5.4, 0.6, 5.4, "a"):cyl(0, 0.7, 0, 4.6, 0.3, "slate"):ring(0, 0.9, 0, 4.4, 0.2, "b", { m = "neon", k = true }, 12):box(0, 0.5, -3, 2, 0.6, 0.7, "slate")
	k:pair(function(s: number)
		k:wedge(s * 2.9, 1, 1.4, 0.5, 2, 2.6, "a"):cyl(s * 2.4, 0.7, 2.9, 1, 0.8, "b", { r = { 90, 0, 0 }, m = "neon", k = true })
		k:on("clamp" .. s, s * 2.5, 0.8, -1, { kick("z", s * -40) }):box(s * 2.5, 1.5, -1, 0.5, 1.6, 0.9, "orange")
		k:root()
	end)
end
function Decor.dock_cloud(k: any)
	k:on("puffs", 0, 0.5, 0, { bob(0.12, 2.6) }):cyl(0, 0.6, 0, 4.6, 0.4, "a"):around(8, 2.3, function(x: number, z: number, _: number, index: number)
		k:ball(x, 0.6, z, 2, 1.3, 1.8, if index % 2 == 0 then "a" else "b")
	end):root():box(0, 0.5, -3.1, 1.6, 0.4, 0.7, "sky")
end

-- Rail decorations, repeated along both edges
Decor.railDecor_lantern = function(k: any)
	k:cyl(0, 1.2, 0, 0.24, 2.4, "b"):box(0, 2.9, 0, 0.9, 1.1, 0.9, "a", { m = "neon" }):box(0, 3.55, 0, 1.2, 0.24, 1.2, "b"):box(0, 2.3, 0, 1.1, 0.16, 1.1, "b")
end
Decor.railDecor_flags = function(k: any)
	k:cyl(0, 2, 0, 0.2, 4, "b"):on("flag", 0, 3.4, 0, { rock("y", 18, 1.6) }):wedge(0, 3.4, 0.9, 0.1, 1.2, 1.7, "a", { r = { 0, 180, 0 } })
end
Decor.railDecor_flowers = function(k: any)
	k:cyl(0, 0.5, 0, 0.16, 1, "b"):around(5, 0.45, function(x: number, z: number, d: number)
		k:ball(x, 1.15, z, 0.55, 0.24, 0.7, "a", { r = { 24, d, 0 } })
	end):ball(0, 1.2, 0, 0.45, 0.35, 0.45, "yellow"):ball(0.4, 0.3, 0.2, 0.8, 0.2, 0.4, "b")
end
Decor.railDecor_crystals = function(k: any)
	k:crystal(0, 1.1, 0, 0.9, 2, "a", { m = "glass" }):crystal(0.6, 0.7, 0.3, 0.6, 1.2, "b", { r = { 0, 0, -24 }, m = "glass" }):crystal(-0.5, 0.6, 0.2, 0.5, 1, "a", { r = { 0, 0, 24 }, m = "glass" })
end
Decor.railDecor_gears = function(k: any)
	k:box(0, 0.5, 0, 0.5, 1, 0.5, "b"):on("gear", 0, 1.7, 0, { spin("x", 60) }):cyl(0, 1.7, 0, 1.7, 0.4, "a", { r = { 0, 0, 90 } }):box(0, 1.7, 0, 0.4, 2.2, 0.5, "a"):box(0, 1.7, 0, 0.4, 0.5, 2.2, "a"):cyl(0, 1.7, 0, 0.6, 0.5, "b", { r = { 0, 0, 90 } })
end
Decor.railDecor_mushrooms = function(k: any)
	k:cyl(0, 0.6, 0, 0.6, 1.2, "b"):ball(0, 1.3, 0, 1.7, 1, 1.7, "a"):ball(0.3, 1.7, -0.3, 0.35, 0.2, 0.35, "b"):ball(-0.4, 1.6, 0.2, 0.3, 0.2, 0.3, "b"):cyl(0.9, 0.35, 0.5, 0.35, 0.7, "b"):ball(0.9, 0.8, 0.5, 0.9, 0.5, 0.9, "a")
end
Decor.railDecor_shells = function(k: any)
	for rib = -2, 2 do
		k:ball(rib * 0.3, 0.9 - math.abs(rib) * 0.1, 0, 0.45, 1.7 - math.abs(rib) * 0.25, 0.4, if rib % 2 == 0 then "a" else "b", { r = { 0, 0, rib * -14 } })
	end
	k:ball(0, 0.2, -0.3, 0.5, 0.5, 0.5, "white", { k = true })
end
Decor.railDecor_planets = function(k: any)
	k:cyl(0, 0.9, 0, 0.14, 1.8, "steel"):on("planet", 0, 2.3, 0, { spin("y", 40), bob(0.12, 2) }):ball(0, 2.3, 0, 1.3, 1.3, 1.3, "a"):ring(0, 2.3, 0, 2.1, 0.16, "b", { r = { 20, 0, 0 } }, 10)
end
Decor.railDecor_candycanes = function(k: any)
	for step = 0, 4 do
		k:cyl(0, 0.3 + step * 0.55, 0, 0.45, 0.56, if step % 2 == 0 then "a" else "b")
	end
	k:cyl(0, 3, 0.25, 0.45, 0.6, "a", { r = { 45, 0, 0 } }):cyl(0, 3.25, 0.7, 0.45, 0.6, "b", { r = { 90, 0, 0 } }):cyl(0, 3, 1.1, 0.45, 0.6, "a", { r = { 140, 0, 0 } })
end
Decor.railDecor_fireflies = function(k: any)
	k:ball(0, 0.4, 0, 1.6, 0.9, 1.4, "b"):on("bugs", 0, 1.6, 0, { spin("y", 70), bob(0.25, 1.7) }):ball(0.7, 1.7, 0, 0.3, 0.3, 0.3, "a", { m = "neon" }):ball(-0.5, 2.1, 0.4, 0.26, 0.26, 0.26, "a", { m = "neon" }):ball(0, 1.3, -0.7, 0.24, 0.24, 0.24, "a", { m = "neon" })
end
Decor.railDecor_ducks = function(k: any)
	k:on("duck", 0, 0.2, 0, { rock("z", 9, 1), bob(0.08, 0.5) }):ball(0, 0.6, 0, 0.9, 0.8, 1.3, "a"):ball(0, 1.25, -0.4, 0.75, 0.75, 0.75, "a"):box(0, 1.15, -0.85, 0.4, 0.14, 0.35, "b"):ball(0.25, 1.4, -0.7, 0.14, 0.16, 0.1, "navy", { k = true }):ball(-0.25, 1.4, -0.7, 0.14, 0.16, 0.1, "navy", { k = true })
end
Decor.railDecor_stars = function(k: any)
	k:cyl(0, 1.3, 0, 0.3, 2.6, "b"):on("star", 0, 3.2, 0, { spin("y", 50) }):crystal(0, 3.2, 0, 0.8, 1.6, "a", { m = "neon" }):crystal(0, 3.2, 0, 0.8, 1.6, "a", { r = { 0, 0, 72 }, m = "neon" })
end

-- Small vending machine where products vanish with a coin
local function seller(k: any, shell: boolean)
	k:box(0, 1.3, 0, 2.6, 2.6, 2, "a"):box(0, 2.75, 0, 3, 0.35, 2.4, "b"):box(0, 1.4, -1.03, 1.7, 1, 0.12, "navy"):box(0, 2.1, -1.05, 1.9, 0.2, 0.14, "brass", { k = true })
	k:on("sign", 0, 3.7, 0, { spin("y", 60) }):cyl(0, 3.7, 0, 1.3, 0.3, "gold", { r = { 90, 0, 0 }, m = "metal", k = true }):box(0, 3.7, 0, 0.24, 0.7, 0.36, "navy", { k = true })
	k:root()
	if shell then
		for rib = -2, 2 do
			k:ball(rib * 0.55, 3.2 - math.abs(rib) * 0.14, 0.7, 0.8, 2 - math.abs(rib) * 0.3, 0.5, if rib % 2 == 0 then "a" else "b", { r = { 0, 0, rib * -16 } })
		end
	end
end
Decor.seller_classic = function(k: any)
	seller(k, false)
end
Decor.season_seller = function(k: any)
	seller(k, true)
end
Decor.season_light = function(k: any)
	k:cyl(0, 3.5, 0, 0.5, 7, "navy"):cyl(0, 0.4, 0, 1.6, 0.8, "b"):box(0, 7.4, 0, 1.5, 1.4, 1.5, "a", { m = "neon" }):cone(0, 8.7, 0, 2.2, 1.2, "b", nil, 3)
end
Decor.season_trophy = function(k: any)
	k:cyl(0, 0.5, 0, 4, 1, "navy"):cyl(0, 1.4, 0, 3, 0.9, "b"):on("whale", 0, 4, 0, { rock("y", 12, 6), bob(0.15, 4) }):ball(0, 4, 0, 2.4, 2.1, 4.4, "a"):ball(0, 3.6, -0.5, 2, 1.4, 3.6, "ivory"):ball(0.8, 4.6, 2.5, 1.5, 0.3, 0.9, "a", { r = { 24, 30, 0 } }):ball(-0.8, 4.6, 2.5, 1.5, 0.3, 0.9, "a", { r = { 24, -30, 0 } }):crystal(0, 5.8, -0.6, 0.6, 0.9, "yellow", { m = "neon", k = true })
end

-- Observatory plot: half dome with ribs and an open slit, a night panel with stars, round windows and a telescope
Decor.env_observatory = function(k: any)
	k:box(0, 16.5, 2.4, 46, 13, 0.5, "ink"):box(0, 23.2, 2.2, 47, 0.7, 1.2, "brass"):box(0, 10, 2.2, 47, 0.7, 1.2, "brass")
	for star = 1, 14 do
		local x = -21 + (star * 37 % 43)
		local y = 11.4 + (star * 53 % 110) / 10
		k:crystal(x, y, 2, 0.35, 0.6 + (star % 3) * 0.2, if star % 3 == 0 then "cyan" else "yellow", { m = "neon", k = true, d = star % 2 == 0 })
	end
	k:ball(15, 19.6, 1.9, 3.4, 3.4, 0.7, "moon", { m = "neon", k = true }):ball(16, 20.2, 1.7, 2.8, 2.8, 0.7, "ink")
	k:pair(function(s: number)
		k:cyl(s * 19, 5, 1.6, 7, 9, "a"):ball(s * 19, 9.6, 1.6, 7.6, 6.4, 7.6, "b"):box(s * 19, 11.2, -1.2, 1.2, 4.4, 2.6, "navy"):cyl(s * 19, 5.4, -1.95, 2.6, 0.5, "brass", { r = { 90, 0, 0 } }):cyl(s * 19, 5.4, -2.15, 2, 0.5, "sky", { r = { 90, 0, 0 }, m = "neon", k = true })
	end)
	k:on("scope", 0, 12.4, 0, { rock("y", 18, 8) }):cyl(0, 11.6, 0, 3, 2.4, "navy"):cyl(0, 14, -1.6, 1.9, 6.4, "brass", { r = { -56, 0, 0 } }):cyl(0, 15.7, -4.1, 2.5, 0.8, "b", { r = { -56, 0, 0 } })
end

-- Additions that arrive with each star: ring, exhausts, crest, comet trail
Decor.star_2 = function(k: any)
	k:ring(0, 0.62, 0, 5, 0.22, "gold", { m = "metal", k = true }, 14)
end
Decor.star_3 = function(k: any)
	k:pair(function(s: number)
		k:cyl(s * 1.9, 1.5, 1.7, 0.5, 2, "steel", { r = { 14, 0, s * -10 } }):cyl(s * 2.05, 2.55, 1.96, 0.66, 0.3, "orange", { r = { 14, 0, s * -10 }, k = true })
		k:on("puff" .. s, s * 2.1, 3, 2.05, { bob(0.22, 1.1, 0.25 * s) }):ball(s * 2.1, 3.05, 2.05, 0.55, 0.45, 0.55, "white", { t = 0.25, k = true })
		k:root()
	end)
end
Decor.star_4 = function(k: any)
	k:on("crest", 0, 6.4, 0, { spin("y", 50), bob(0.12, 2) }):crystal(0, 6.5, 0, 0.6, 1.1, "yellow", { m = "neon", k = true }):crystal(0, 6.5, 0, 0.6, 1.1, "yellow", { r = { 0, 0, 72 }, m = "neon", k = true }):ring(0, 6.5, 0, 1.9, 0.14, "gold", { r = { 90, 0, 0 }, k = true }, 10)
end
Decor.star_5 = function(k: any)
	k:on("comet", 0, 3.4, 0, { spin("y", 130), bob(0.5, 3) }):crystal(2.75, 3.4, 0, 0.5, 0.7, "cyan", { m = "neon", k = true })
	for step = 1, 5 do
		local a = math.rad(step * 13)
		k:ball(math.cos(a) * 2.75, 3.4 - step * 0.04, math.sin(a) * 2.75, 0.44 - step * 0.06, 0.3 - step * 0.04, 0.6, if step % 2 == 0 then "violet" else "cyan", { r = { 0, -math.deg(a), 0 }, m = "neon", k = true, t = step * 0.12 })
	end
end

-- Seat badges: colour and outline together (face toward -Z, about 2 studs)
local function badge(shape: string): (k: any) -> ()
	return function(k: any)
		if shape == "triangle" then
			k:wedge(-0.5, 0, 0, 0.3, 1.8, 1, "seat", { r = { 0, 90, 0 }, k = true }):wedge(0.5, 0, 0, 0.3, 1.8, 1, "seat", { r = { 0, -90, 0 }, k = true })
		elseif shape == "diamond" then
			k:box(0, 0, 0, 1.35, 1.35, 0.3, "seat", { r = { 0, 0, 45 }, k = true })
		elseif shape == "leaf" then
			k:ball(0, 0.1, 0, 1, 1.9, 0.35, "seat", { r = { 0, 0, -24 }, k = true }):box(-0.3, -0.75, 0, 0.16, 0.7, 0.2, "forest", { r = { 0, 0, -24 }, k = true })
		elseif shape == "star" then
			for point = 0, 4 do
				local a = math.rad(point * 72)
				k:wedge(math.sin(a) * 0.5 - math.cos(a) * 0.17, math.cos(a) * 0.5 + math.sin(a) * 0.17, 0, 0.3, 0.9, 0.36, "seat", { r = { 0, 90, 0 }, k = true, t = 1 })
				k:box(math.sin(a) * 0.45, math.cos(a) * 0.45, 0, 0.42, 0.95, 0.3, "seat", { r = { 0, 0, -point * 72 }, k = true })
			end
		elseif shape == "moon" then
			for step = 0, 5 do
				local a = math.rad(65 + step * 46)
				local thick = ({ 0.2, 0.42, 0.62, 0.62, 0.42, 0.2 })[step + 1]
				k:box(math.sin(-a) * (0.95 - thick / 2), math.cos(a) * (0.95 - thick / 2), 0, 0.72, thick, 0.3, "seat", { r = { 0, 0, math.deg(a) }, k = true })
			end
		elseif shape == "bolt" then
			k:box(-0.08, 0.5, 0, 0.5, 1.1, 0.3, "seat", { r = { 0, 0, -30 }, k = true }):box(0.08, -0.5, 0, 0.5, 1.1, 0.3, "seat", { r = { 0, 0, -30 }, k = true }):box(0, 0, 0, 1.1, 0.34, 0.3, "seat", { r = { 0, 0, 14 }, k = true })
		elseif shape == "heart" then
			k:ball(-0.4, 0.35, 0, 1, 1, 0.34, "seat", { k = true }):ball(0.4, 0.35, 0, 1, 1, 0.34, "seat", { k = true }):box(0, -0.1, 0, 0.98, 0.98, 0.3, "seat", { r = { 0, 0, 45 }, k = true })
		else
			for arm = 0, 2 do
				k:box(0, 0, 0, 0.3, 2, 0.3, "seat", { r = { 0, 0, arm * 60 }, k = true }):box(math.sin(math.rad(arm * 60)) * 0.6, math.cos(math.rad(arm * 60)) * 0.6, 0, 0.7, 0.2, 0.3, "seat", { r = { 0, 0, -arm * 60 }, k = true })
			end
		end
	end
end
for _, shape in { "triangle", "diamond", "leaf", "star", "moon", "bolt", "heart", "flake" } do
	Decor["badge_" .. shape] = badge(shape)
end

return Decor
