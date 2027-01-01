--!strict
-- Crafted only: each one joins the signature parts of its parents around a new core.

local Kit = require(script.Parent.Parent.Kit)
local bob, spin, rock, press, kick = Kit.bob, Kit.spin, Kit.rock, Kit.press, Kit.kick

local Specials: { [string]: (k: any) -> () } = {}

-- Sun dragon: volcano throne, sun in the chest, wings of flame
function Specials.X01(k: any)
	k:cyl(0, 0.9, 0.3, 4.1, 0.7, "basalt"):cyl(0, 1.5, 0.3, 3.1, 0.6, "rock"):cyl(0, 1.84, 0.3, 2.3, 0.16, "lava", { m = "neon" }):box(0, 1.2, -1.6, 0.9, 0.9, 0.3, "lava", { r = { -30, 0, 0 }, m = "neon" })
	k:on("body", 0, 2.4, 0.4, { bob(0.1, 2.4) })
	k:ball(0, 2.9, 0.5, 2, 2.3, 2, "crimson"):ball(0, 2.9, -0.35, 1.5, 1.5, 1, "yellow", { m = "neon", k = true })
	k:on("halo", 0, 2.9, -0.55, { spin("z", 40), kick("z", 90) }, "body")
	for ray = 0, 5 do
		local a = math.rad(ray * 60)
		k:wedge(math.sin(a) * 0.95, 2.9 + math.cos(a) * 0.95, -0.5, 0.2, 0.55, 0.45, "orange", { r = { 0, 90, -ray * 60 }, m = "neon" })
	end
	k:on("head", 0, 4, 0, { rock("x", 7, 2.4), rock("y", 8, 4) }, "body")
	k:cyl(0, 4, 0.15, 0.95, 0.8, "crimson"):ball(0, 4.65, -0.2, 1.5, 1.25, 1.4, "crimson"):ball(0, 4.4, -0.95, 1.05, 0.7, 0.9, "orange"):eyes(4.85, -0.8, 0.85, 0.3, "navy")
	k:pair(function(s: number)
		k:cone(s * 0.5, 5.45, 0.2, 0.34, 0.9, "gold", { r = { 24, 0, s * -16 } }, 3)
		k:on("wing" .. s, s * 0.9, 3.6, 0.8, { rock("z", s * 14, 1.2), kick("z", s * 30) }, "body")
		for index, color in { "lava", "orange", "amber" } do
			local lean = 24 + index * 24
			local a = math.rad(lean)
			k:ball(s * (0.72 + math.sin(a) * 1), 3.6 + math.cos(a) * 1, 0.9 + index * 0.1, 0.65, 1.9, 0.24, color, { r = { 0, 0, -s * lean }, m = if index == 2 then "plastic" else "neon" })
		end
		k:on("body"):ball(s * 0.85, 1.95, 0.1, 0.8, 0.9, 1.1, "crimson")
	end)
	k:on("tail", 0, 2.1, 1.4, { rock("y", 15, 2.1) }, "body"):cone(0, 2.1, 1.95, 0.9, 1.5, "crimson", { r = { 100, 0, 0 } }, 3):cone(0, 1.95, 2.5, 0.6, 0.5, "amber", { r = { 96, 0, 0 }, m = "neon" }, 2)
	k:root():canister(1.75, 1.2, 1.4, 0.65, 1.1, "mint")
end

-- Fusion dinosaur: armour plates, a reactor in the belly and thruster shoulders
function Specials.X02(k: any)
	k:pair(function(s: number)
		k:box(s * 0.85, 1.25, 0.5, 0.85, 1.4, 1.1, "steel"):box(s * 0.85, 0.75, 0.1, 0.95, 0.4, 1.6, "navy"):cyl(s * 0.85, 1.75, 0.5, 0.9, 0.95, "orange", { r = { 0, 0, 90 } })
	end)
	k:on("body", 0, 2.3, 0.5, { rock("x", 3, 1.8) })
	k:ball(0, 2.75, 0.5, 2.1, 2.3, 2.5, "green"):box(0, 3.3, 0.9, 2.2, 1.2, 1.5, "blue"):cyl(0, 2.6, -0.6, 1.6, 0.5, "silver", { r = { 90, 0, 0 } }):cyl(0, 2.6, -0.72, 1.15, 0.5, "cyan", { r = { 90, 0, 0 }, m = "neon", k = true })
	k:on("core", 0, 2.6, -0.95, { spin("z", 120), kick("z", 180) }, "body"):box(0, 2.6, -1, 1.3, 0.2, 0.16, "lime", { m = "neon", k = true }):box(0, 2.6, -1, 0.2, 1.3, 0.16, "lime", { m = "neon", k = true })
	k:on("head", 0, 3.7, -0.2, { rock("x", 6, 1.8, 0.2) }, "body")
	k:cyl(0, 3.75, -0.1, 1.1, 1.1, "iron", { r = { -20, 0, 0 } }):ball(0, 4.55, -0.5, 1.6, 1.3, 1.6, "green"):box(0, 4.45, -1.45, 1.25, 0.55, 1.2, "green"):box(0, 4.95, -0.75, 1.75, 0.5, 1, "blue"):box(0, 4.9, -1.28, 1.3, 0.3, 0.12, "danger", { m = "neon", k = true })
	k:on("jaw", 0, 4.15, -0.7, { rock("x", 7, 1.8), kick("x", -26) }, "head"):box(0, 3.92, -1.35, 1.15, 0.32, 1.25, "steel"):wedge(-0.4, 4.14, -1.8, 0.2, 0.26, 0.24, "ivory", { d = true }):wedge(0.4, 4.14, -1.8, 0.2, 0.26, 0.24, "ivory", { d = true })
	k:pair(function(s: number)
		k:on("pod" .. s, s * 1.4, 3.5, 0.8, { rock("x", 5, 1.3) }, "body"):cyl(s * 1.5, 3.6, 0.8, 0.95, 1.7, "slate", { r = { 90, 0, 0 } }):cyl(s * 1.5, 3.6, 1.7, 0.7, 0.3, "cyan", { r = { 90, 0, 0 }, m = "neon", k = true }):cyl(s * 1.5, 3.6, -0.1, 1, 0.24, "orange", { r = { 90, 0, 0 } })
		k:on("arm" .. s, s * 1, 2.9, -0.5, { rock("x", 14, 1, 0.25 * s), kick("x", 30) }, "body"):cyl(s * 1.15, 2.5, -0.95, 0.36, 1, "steel", { r = { 58, 0, 0 } }):box(s * 1.15, 2.2, -1.5, 0.5, 0.34, 0.4, "orange")
	end)
	k:on("tail", 0, 2.3, 1.6, { rock("y", 12, 1.8) }, "body"):box(0, 2.2, 1.95, 0.9, 0.9, 0.8, "green"):box(0, 2.1, 2.45, 0.6, 0.6, 0.5, "steel")
	k:root():canister(-1.75, 1.2, 1.7, 0.6, 1.1, "mint")
end

-- Galaxy: black core, star-filled spiral arms, sun and moon riding opposite arms
function Specials.X03(k: any)
	k:cyl(0, 0.9, 0, 2, 0.7, "ink"):cyl(0, 1.3, 0, 1.3, 0.2, "violet", { m = "neon", k = true })
	k:on("galaxy", 0, 3.3, 0, { spin("y", 36), bob(0.1, 3) })
	k:ball(0, 3.3, 0, 1.5, 1.5, 1.5, "black", { k = true }):ring(0, 3.3, 0, 1.9, 0.2, "amber", { r = { 10, 0, 0 }, m = "neon" }, 10)
	for arm = 0, 1 do
		for step = 0, 5 do
			local a = math.rad(arm * 180 + step * 30)
			local radius = 1 + step * 0.28
			k:ball(math.cos(a) * radius, 3.3 + math.sin(step * 0.5) * 0.14, math.sin(a) * radius, 1 - step * 0.09, 0.32, 0.75 - step * 0.05, ({ "violet", "magenta", "purple", "blue", "cyan", "sky" })[step + 1], { r = { 0, -math.deg(a) + 90, 0 }, m = "neon" })
			if step % 2 == 1 then
				k:ball(math.cos(a) * (radius + 0.25), 3.62, math.sin(a) * (radius + 0.1), 0.2, 0.2, 0.2, "white", { m = "neon", k = true, d = true })
			end
		end
	end
	k:on("sun", 0, 3.3, 0, { spin("y", -52) }):ball(1.95, 3.9, 0, 0.95, 0.95, 0.95, "yellow", { m = "neon", k = true }):around(4, 0.62, function(x: number, z: number, d: number)
		k:box(x + 1.9, 3.9, z, 0.2, 0.2, 0.5, "orange", { r = { 0, d, 0 }, m = "neon", d = true })
	end)
	k:on("moon", 0, 3.3, 0, { spin("y", -52) }):ball(-1.95, 2.7, 0, 0.85, 0.85, 0.85, "moon", { k = true }):ball(-2.15, 2.85, -0.34, 0.28, 0.28, 0.16, "sand", { d = true })
	k:on("jet", 0, 3.3, 0, { rock("x", 8, 3.1), press("y", 0.5) }):cyl(0, 4.7, 0, 0.3, 1.5, "cyan", { m = "neon", t = 0.2, k = true }):cyl(0, 2.1, 0, 0.3, 1.2, "cyan", { m = "neon", t = 0.2, k = true }):crystal(0, 5.6, 0, 0.4, 0.6, "white", { m = "neon", k = true })
	k:root():canister(0, 1.4, 1.9, 0.65, 1.2, "mint")
end

-- Golden kingdom: castle walls, a diamond keep, an egg dome and a crown on top
function Specials.X04(k: any)
	k:box(0, 1.2, 0.1, 4, 1.2, 3.6, "gold", { m = "metal" }):box(0, 1.15, -1.75, 1.1, 1, 0.2, "umber"):cyl(0, 1.6, -1.75, 1.1, 0.22, "umber", { r = { 90, 0, 0 } })
	k:pair(function(s: number)
		for _, z in { -1.5, 1.6 } do
			k:cyl(s * 1.85, 1.9, z, 1.1, 2.6, "amber"):cyl(s * 1.85, 3.25, z, 1.35, 0.3, "gold"):cone(s * 1.85, 3.9, z, 1.2, 1.1, "crimson", nil, 3)
			k:on("flag" .. s .. z, s * 1.85, 4.5, z, { rock("y", 20, 1.4, z * 0.2) }):box(s * 1.85, 4.75, z, 0.07, 0.7, 0.07, "ivory", { d = true }):box(s * 1.85 + 0.25, 4.95, z, 0.45, 0.3, 0.06, "danger", { d = true })
			k:root()
		end
		k:box(s * 0.9, 1.95, -1.65, 0.4, 0.4, 0.3, "gold"):box(s * 0.35, 1.95, -1.65, 0.3, 0.4, 0.3, "gold", { d = true })
	end)
	k:on("keep", 0, 2, 0.2, { press("y", 0.35), bob(0.05, 2) })
	k:ball(0, 2.6, 0.2, 2.3, 2.4, 2.3, "gold", { m = "metal" }):cyl(0, 2.2, 0.2, 2.45, 0.3, "ivory")
	k:on("gem", 0, 4.4, 0.2, { spin("y", 45), bob(0.1, 1.8) }, "keep"):crystal(0, 4.25, 0.2, 1, 1.4, "cyan", { m = "glass" })
	k:on("crown", 0, 5.2, 0.2, { spin("y", -30), bob(0.08, 1.8) }, "keep"):cyl(0, 5.15, 0.2, 1.3, 0.26, "gold", { m = "metal" }):around(5, 0.55, function(x: number, z: number, d: number)
		k:wedge(x, 5.5, z + 0.2, 0.14, 0.5, 0.34, "gold", { r = { 0, d + 90, 0 }, m = "metal" })
	end)
	k:root():canister(0, 1.5, 2.1, 0.7, 1.2, "mint")
end

-- Alien civilisation: a mothership carrying a city, a lab dome and a robot watchman
function Specials.X05(k: any)
	k:cyl(0, 0.8, 0, 2.4, 0.4, "ink"):cyl(0, 1.3, 0, 1.3, 0.7, "lime", { m = "glass", t = 0.6 }):cyl(0, 1.85, 0, 0.9, 0.6, "lime", { m = "glass", t = 0.65 })
	k:on("ship", 0, 2.7, 0, { bob(0.16, 2.8), rock("x", 2.5, 3.6) })
	k:ball(0, 2.65, 0, 5.1, 1.2, 5.1, "slate"):cyl(0, 2.75, 0, 5.2, 0.24, "mint"):cyl(0, 2.15, 0, 2, 0.4, "navy"):cyl(0, 3.15, 0, 3.7, 0.24, "porcelain")
	k:on("lights", 0, 2.6, 0, { spin("y", 90) }, "ship"):around(6, 2.3, function(x: number, z: number, _: number, index: number)
		k:ball(x, 2.5, z, 0.36, 0.3, 0.36, if index % 2 == 0 then "magenta" else "cyan", { m = "neon", k = true })
	end)
	k:on("city", 0, 3.2, 0, { press("y", 0.2) }, "ship")
	for index, at in { { -1.1, 0.3, 1.7, "violet" }, { -0.45, 0.8, 2.3, "deep" }, { 0.35, 0.9, 1.5, "blue" }, { 1.15, 0.5, 1.9, "indigo" }, { -1.2, -0.7, 0.9, "teal" } } do
		k:box(at[1] :: number, 3.2 + (at[3] :: number) / 2, at[2] :: number, 0.6, at[3] :: number, 0.6, at[4] :: string):box(at[1] :: number, 3.3 + (at[3] :: number) / 2, (at[2] :: number) - 0.32, 0.34, (at[3] :: number) * 0.7, 0.04, "yellow", { m = "neon", k = true, d = index > 3 })
	end
	k:ball(0.15, 3.35, -0.75, 1.4, 1.5, 1.4, "sky", { m = "glass", t = 0.5 }):ball(0.15, 3.5, -0.75, 0.7, 0.7, 0.7, "violet", { m = "neon", k = true })
	k:on("guard", 1.35, 3.3, -0.75, { rock("y", 40, 3) }, "ship"):box(1.35, 3.65, -0.75, 0.6, 0.7, 0.5, "steel"):box(1.35, 4.2, -0.75, 0.6, 0.45, 0.5, "silver"):box(1.35, 4.22, -1.02, 0.44, 0.16, 0.06, "danger", { m = "neon", k = true })
	k:on("orbit", 0, 3.6, 0, { spin("y", -40) }):ring(0, 4.4, 0, 4.3, 0.1, "cyan", { r = { 12, 0, 0 }, m = "neon" }, 12):ball(2.15, 4.4, 0, 0.4, 0.3, 0.5, "silver")
	k:root():canister(1.7, 1.2, 1.4, 0.6, 1.1, "mint")
end

-- God of storms: cloud shoulders, lightning crown, wave skirt and a bolt trident
function Specials.X06(k: any)
	k:on("waves", 0, 1.2, 0.1, { spin("y", 30) }):cyl(0, 0.95, 0.1, 3.9, 0.7, "blue"):cyl(0, 1.5, 0.1, 3.1, 0.5, "teal"):around(6, 1.75, function(x: number, z: number, d: number, index: number)
		k:ball(x, 1.35, z + 0.1, 1, 0.6, 0.6, if index % 2 == 0 then "white" else "sky", { r = { 0, d, 0 } })
	end)
	k:on("body", 0, 2, 0.1, { bob(0.12, 2.1) })
	k:cyl(0, 2.15, 0.1, 1.9, 1, "deep"):ball(0, 3.1, 0.1, 2.3, 1.9, 1.7, "ice"):box(0.1, 3.15, -0.82, 0.3, 0.9, 0.1, "yellow", { r = { 0, 0, -26 }, m = "neon", k = true }):box(-0.1, 2.85, -0.82, 0.3, 0.7, 0.1, "yellow", { r = { 0, 0, -26 }, m = "neon", k = true, d = true })
	k:ball(0, 4.35, 0, 1.4, 1.3, 1.3, "ice"):ball(0, 3.85, -0.35, 1.3, 1, 0.9, "white"):eyes(4.5, -0.58, 0.66, 0.26, "deep")
	k:on("crown", 0, 5, 0, { spin("y", 50), kick("y", 180) }, "body"):around(5, 0.62, function(x: number, z: number, d: number)
		k:box(x, 5.2, z, 0.24, 0.8, 0.12, "yellow", { r = { 0, d, 18 }, m = "neon", k = true })
	end)
	k:pair(function(s: number)
		k:on("arm" .. s, s * 1.1, 3.6, 0.1, { rock("x", 9, 2.1, 0.25 * s), kick("x", if s > 0 then 40 else 10) }, "body")
		k:ball(s * 1.4, 3.7, 0.15, 1.4, 1.15, 1.3, "white"):ball(s * 1.75, 4.05, 0.3, 0.85, 0.7, 0.8, "silver", { d = true }):cyl(s * 1.75, 2.75, -0.1, 0.55, 1.2, "ice"):ball(s * 1.75, 2.15, -0.25, 0.7, 0.7, 0.7, "sky")
		if s > 0 then
			k:cyl(1.75, 2.9, -0.55, 0.2, 4, "gold", { m = "metal" })
			for prong = -1, 1 do
				k:box(1.75 + prong * 0.38, 5.1, -0.55, 0.18, 0.9, 0.18, "yellow", { m = "neon", k = true })
			end
			k:box(1.75, 4.65, -0.55, 0.95, 0.18, 0.18, "gold")
		end
	end)
	k:root():canister(0, 1.5, 2.15, 0.65, 1.2, "mint")
end

-- Ruler of space-time: two gates with a clock ring turning between them
function Specials.X07(k: any)
	k:box(0, 0.85, 0, 4.3, 0.5, 1.9, "ink"):box(0, 1.15, 0, 3.2, 0.2, 1.5, "slate")
	k:pair(function(s: number)
		k:ring(s * 1.65, 3.1, 0.1, 3.3, 0.42, if s < 0 then "indigo" else "orange", { r = { 90, s * 62, 0 } }, 12)
		k:on("veil" .. s, s * 1.65, 3.1, 0.1, { rock("z", 40, 3, 0.25 * s), kick("z", 90 * s) }):cyl(s * 1.65, 3.1, 0.1, 2.8, 0.1, if s < 0 then "purple" else "cyan", { r = { 90, s * 62, 0 }, m = "neon" })
		k:root()
	end)
	k:on("core", 0, 3.1, -0.2, { bob(0.1, 2.5) }):ball(0, 3.1, -0.2, 1.3, 1.3, 1.3, "black", { k = true }):ring(0, 3.1, -0.2, 1.7, 0.14, "white", { r = { 90, 0, 0 }, m = "neon", k = true }, 10)
	k:on("clock", 0, 3.1, -0.2, { spin("z", 30) }):ring(0, 3.1, -0.3, 2.9, 0.26, "gold", { r = { 90, 0, 0 }, m = "metal" }, 12)
	for mark = 0, 3 do
		local a = math.rad(mark * 90)
		k:box(math.sin(a) * 1.45, 3.1 + math.cos(a) * 1.45, -0.5, 0.3, 0.5, 0.2, "danger", { r = { 0, 0, -mark * 90 }, k = true })
	end
	k:on("hands", 0, 3.1, -0.95, { spin("z", -90), kick("z", -270) }):box(0, 3.6, -0.95, 0.16, 1.1, 0.1, "brass", { m = "metal", k = true }):box(0.4, 3.1, -0.95, 0.9, 0.16, 0.1, "brass", { m = "metal", k = true })
	k:on("top", 0, 5, -0.1, { spin("y", 60), bob(0.1, 1.7) }):crystal(0, 5.2, -0.1, 0.7, 1, "violet", { m = "neon", k = true }):ring(0, 5.1, -0.1, 1.5, 0.12, "cyan", { m = "neon" }, 8)
	k:root():canister(0, 1.6, 1.3, 0.7, 1.4, "mint")
end

return Specials
