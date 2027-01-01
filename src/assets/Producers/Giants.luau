--!strict
-- Family D: a big head, horns or tusks and a working pack on the back.

local Kit = require(script.Parent.Parent.Kit)
local bob, spin, rock, press, kick = Kit.bob, Kit.spin, Kit.rock, Kit.press, Kit.kick

local Giants: { [string]: (k: any) -> () } = {}

-- Dinosaur: big jaw, tiny arms, back plates and a fossil drill
function Giants.F34(k: any)
	k:pair(function(s: number)
		k:ball(s * 0.75, 1.6, 0.5, 1, 1.7, 1.3, "leaf"):cyl(s * 0.75, 0.95, 0.35, 0.5, 0.8, "leaf"):box(s * 0.75, 0.72, 0.05, 0.75, 0.3, 1.2, "forest")
	end)
	k:on("body", 0, 2.2, 0.6, { rock("x", 3, 2) })
	k:ball(0, 2.5, 0.5, 2, 2.2, 2.6, "green"):ball(0, 2.3, -0.1, 1.5, 1.8, 1.9, "lime")
	k:on("tail", 0, 2, 1.5, { rock("y", 12, 2) }, "body"):cone(0, 1.9, 2.05, 1.2, 1.4, "green", { r = { 100, 0, 0 } }, 3)
	k:on("neck", 0, 3.3, -0.2, { rock("x", 5, 2, 0.2), kick("x", 12) }, "body")
	k:cyl(0, 3.5, -0.2, 1.2, 1.3, "green", { r = { -24, 0, 0 } }):ball(0, 4.45, -0.6, 1.7, 1.4, 1.7, "green"):box(0, 4.4, -1.6, 1.35, 0.65, 1.3, "green"):ball(-0.35, 4.75, -2.15, 0.26, 0.2, 0.26, "forest", { d = true }):ball(0.35, 4.75, -2.15, 0.26, 0.2, 0.26, "forest", { d = true })
	k:eyes(4.85, -1.25, 1.35, 0.34)
	k:pair(function(s: number)
		k:wedge(s * 0.5, 3.98, -1.95, 0.22, 0.3, 0.26, "ivory", { r = { 180, 0, 0 } }):wedge(s * 0.5, 3.98, -1.45, 0.22, 0.3, 0.26, "ivory", { r = { 180, 0, 0 }, d = true }):box(s * 0.62, 4.98, -1, 0.5, 0.16, 0.7, "forest", { r = { -14, 0, 0 } })
	end)
	k:on("jaw", 0, 4, -0.8, { rock("x", 6, 2), kick("x", -28) }, "neck"):box(0, 3.72, -1.5, 1.15, 0.3, 1.25, "leaf"):box(0, 3.88, -1.45, 0.8, 0.1, 0.9, "rose", { d = true })
	k:on("body")
	k:pair(function(s: number)
		k:on("arm" .. s, s * 0.8, 2.9, -0.6, { rock("x", 16, 1, 0.25 * s) }, "body"):cyl(s * 0.9, 2.65, -0.95, 0.28, 0.8, "green", { r = { 60, 0, 0 } }):box(s * 0.9, 2.45, -1.35, 0.3, 0.2, 0.2, "ivory", { d = true })
	end)
	k:on("body")
	for index, at in { { 4.9, 0.25, 0.7 }, { 4.1, 0.9, 0.9 }, { 3.4, 1.6, 0.7 } } do
		k:wedge(0, at[1], at[2], 0.24, at[3], at[3], if index == 2 then "amber" else "orange")
	end
	k:canister(0.75, 3.3, 1.2, 0.7, 1.3, "mint", { r = { 24, 0, 0 } })
	k:root():ring(-1.55, 1, -1.35, 0.9, 0.16, "ivory", { r = { 90, 0, 0 } }, 7):ball(1.5, 0.9, -1.35, 0.9, 0.7, 0.8, "ivory"):box(1.35, 0.95, -1.75, 0.2, 0.2, 0.1, "navy", { d = true })
end

-- Ice mammoth: shaggy coat, curling ice tusks, trunk and a crystal pack
function Giants.F39(k: any)
	k:legs(1.7, 2, 1.3, 0.85, "umber", "ivory")
	k:on("body", 0, 2, 0.4, { bob(0.07, 2.7) })
	k:ball(0, 2.75, 0.55, 2.9, 2.6, 3.2, "brown"):ball(0, 2.1, 0.5, 3, 1.5, 3, "umber"):ball(0, 3.75, 0.9, 1.9, 1.1, 1.9, "bronze")
	k:crystal(0, 4.9, 0.9, 1.1, 1.9, "frost", { m = "ice" }):crystal(-0.85, 4.35, 1.3, 0.75, 1.3, "ice", { r = { 0, 20, 22 }, m = "ice" }):crystal(0.85, 4.4, 0.7, 0.7, 1.3, "ice", { r = { 0, -20, -22 }, m = "ice" })
	k:on("head", 0, 3.4, -0.9, { rock("x", 5, 2.7), kick("x", 12) }, "body")
	k:ball(0, 3.6, -1.15, 2, 1.9, 1.7, "brown"):ball(0, 4.55, -1, 1.3, 0.9, 1.2, "umber"):eyes(3.75, -1.85, 1.05, 0.26)
	k:pair(function(s: number)
		k:on("ear" .. s, s * 0.95, 3.9, -0.8, { rock("y", 14, 2, 0.2 * s) }, "head"):ball(s * 1.35, 3.6, -0.75, 1, 1.3, 0.3, "bronze", { r = { 0, s * 20, 0 } })
		k:on("head")
		k:cyl(s * 0.62, 2.65, -1.75, 0.34, 1.1, "ice", { r = { 30, 0, 0 }, m = "ice" }):cyl(s * 0.72, 2.1, -2.2, 0.3, 0.7, "ice", { r = { 78, 0, s * 8 }, m = "ice" }):cone(s * 0.66, 2.3, -2.6, 0.26, 0.6, "white", { r = { -24, 0, 0 } }, 2)
	end)
	k:on("trunk", 0, 3.1, -1.9, { rock("x", 8, 1.9), kick("x", -34) }, "head")
	k:cyl(0, 2.75, -1.95, 0.65, 1, "brown"):cyl(0, 2, -2.05, 0.55, 0.9, "umber", { r = { 10, 0, 0 } }):cyl(0, 1.4, -2.3, 0.46, 0.7, "brown", { r = { 46, 0, 0 } })
	k:root():canister(0, 1.7, 2.3, 0.8, 1.2, "mint"):crystal(1.8, 0.95, -1.5, 0.5, 0.9, "frost", { m = "ice", d = true })
end

-- Dragon, full size: short snout, copper wings, a round belly window and an egg it rolls forward
function Giants.F43(k: any)
	k:pair(function(s: number)
		k:ball(s * 2, 1.6, 1, 2.1, 2.6, 2.6, "danger"):box(s * 2.1, 0.5, 0, 1.6, 0.9, 2.4, "crimson"):wedge(s * 2.1, 0.4, -1.5, 0.35, 0.5, 0.7, "ivory", { r = { 0, 0, 0 } })
	end)
	k:on("body", 0, 3, 1, { bob(0.14, 3) })
	k:ball(0, 3.6, 1, 4.4, 5, 4.4, "danger"):ball(0, 3.3, -0.4, 3.2, 3.9, 2.4, "cream")
	k:cyl(0, 3.4, -1.5, 2.2, 0.4, "brass", { r = { 90, 0, 0 }, m = "metal" }):cyl(0, 3.4, -1.62, 1.7, 0.35, "amber", { r = { 90, 0, 0 }, m = "neon", k = true })
	k:on("tail", 0, 1.6, 2.8, { rock("y", 13, 2.6) }, "body"):cone(0, 1.5, 3.7, 1.9, 2.4, "danger", { r = { 96, 0, 0 } }, 4):crystal(0, 1.9, 4.7, 0.9, 1, "copper", { r = { 90, 0, 0 } })
	k:on("head", 0, 5.9, 0, { rock("x", 5, 3, 0.2), rock("y", 9, 5), kick("x", -14) }, "body")
	k:cyl(0, 5.9, 0.2, 1.9, 1.6, "danger"):ball(0, 7, -0.5, 2.9, 2.4, 2.7, "danger"):ball(0, 6.5, -1.9, 2, 1.3, 1.6, "danger"):ball(0, 6.15, -1.8, 1.7, 0.7, 1.4, "cream")
	k:ball(-0.45, 6.85, -2.55, 0.35, 0.3, 0.3, "crimson"):ball(0.45, 6.85, -2.55, 0.35, 0.3, 0.3, "crimson"):eyes(7.45, -1.7, 1.7, 0.62)
	k:pair(function(s: number)
		k:cone(s * 0.95, 8.4, 0.3, 0.6, 1.6, "ivory", { r = { 26, 0, s * -18 } }, 3):wedge(s * 1.5, 6.9, 0.3, 0.3, 1.1, 1.3, "copper", { r = { 0, s * 40, s * 20 } })
		k:on("wing" .. s, s * 1.5, 4.9, 1.8, { rock("z", 12, 1.5), kick("z", s * 34) }, "body")
k:cyl(s * 2.6, 6, 2.1, 0.45, 3, "bronze", { r = { 0, 0, s * -52 }, m = "metal" }):ball(s * 3.75, 6.9, 2.1, 0.55, 0.55, 0.55, "brass")
		for index, lean in { 62, 88, 116 } do
			local a = math.rad(lean)
			k:ball(s * (1.6 + math.sin(a) * 1.45), 5 + math.cos(a) * 1.45, 2.2 + index * 0.14, 1.2, 2.9 - index * 0.2, 0.3, if index == 2 then "amber" else "copper", { r = { 0, 0, -s * lean } })
		end
		k:on("body"):ball(s * 1.9, 3.7, -0.7, 0.9, 1.5, 1, "danger", { r = { 40, 0, 0 } })
	end)
	k:on("body")
	for index = 0, 3 do
		k:wedge(0, 6.3 - index * 1.15, 2.3 + index * 0.35, 0.3, 0.9, 0.9, "copper")
	end
	k:on("egg", 0, 1, -2.5, { rock("x", 20, 2), press("z", -1.4) }):ball(0, 1.1, -2.7, 1.5, 1.9, 1.5, "gold", { m = "metal", k = true }):cyl(0, 1, -2.7, 1.52, 0.24, "brass", { d = true })
	k:root():canister(0, 4.2, 3.4, 1.1, 2, "mint")
end

-- Thunder gorilla: massive arms, a bolt on its chest and a coil on its back
function Giants.F47(k: any)
	k:pair(function(s: number)
		k:ball(s * 0.8, 1.2, 0.5, 1.1, 1.3, 1.4, "ink"):box(s * 0.85, 0.72, 0, 0.85, 0.32, 1.3, "slate")
	end)
	k:on("body", 0, 2, 0.4, { bob(0.1, 1.9) })
	k:ball(0, 3, 0.5, 3.1, 2.9, 2.4, "ink"):ball(0, 3.2, -0.35, 2.2, 1.7, 1.2, "slate")
	k:box(-0.16, 3.5, -1, 0.42, 0.9, 0.14, "yellow", { r = { 0, 0, -24 }, m = "neon", k = true }):box(0.16, 2.95, -1, 0.42, 0.9, 0.14, "yellow", { r = { 0, 0, -24 }, m = "neon", k = true }):box(0, 3.24, -1, 0.75, 0.2, 0.14, "yellow", { m = "neon", k = true })
	k:on("head", 0, 4.2, -0.2, { rock("y", 10, 2.6) }, "body")
	k:ball(0, 4.65, -0.25, 1.7, 1.6, 1.6, "ink"):ball(0, 4.4, -0.85, 1.25, 1, 0.8, "stone"):box(0, 4.98, -0.85, 1.3, 0.25, 0.4, "slate"):eyes(4.72, -1.05, 0.7, 0.24, "navy"):ball(0, 4.4, -1.25, 0.45, 0.28, 0.2, "navy", { d = true }):wedge(0, 5.5, -0.1, 0.4, 0.6, 1, "yellow")
	k:pair(function(s: number)
		k:on("arm" .. s, s * 1.5, 3.8, 0.3, { rock("x", 9, 1.9, 0.5 * s), kick("x", 55) }, "body")
		k:ball(s * 1.75, 3.6, 0.3, 1.3, 1.5, 1.4, "ink"):cyl(s * 2, 2.4, 0, 0.9, 1.7, "slate"):cyl(s * 2, 2.1, 0, 1, 0.3, "brass", { m = "metal" }):ball(s * 2, 1.3, -0.15, 1.3, 1.2, 1.3, "ink")
	end)
	k:on("body"):cyl(0, 3.4, 1.75, 0.5, 2.4, "iron"):cyl(0, 3.1, 1.75, 0.95, 0.25, "copper", { m = "metal" }):cyl(0, 3.6, 1.75, 0.95, 0.25, "copper", { m = "metal" }):cyl(0, 4.1, 1.75, 0.95, 0.25, "copper", { m = "metal", d = true })
	k:on("orb", 0, 5, 1.75, { bob(0.1, 0.8), spin("y", 120) }, "body"):ball(0, 5.05, 1.75, 1, 1, 1, "cyan", { m = "neon", k = true }):box(0.5, 5.2, 1.75, 0.6, 0.08, 0.08, "white", { r = { 0, 0, 30 }, m = "neon", k = true, d = true })
	k:root():canister(-1.1, 2.6, 1.9, 0.6, 1.2, "mint")
end

-- Storm ray gliding above its own whirlwind
function Giants.F50(k: any)
	k:on("funnel", 0, 0.6, 0.2, { spin("y", 220) })
	for index, width in { 0.9, 1.4, 1.9, 2.5 } do
		k:cyl(0.12 * (index % 2 * 2 - 1), 0.55 + index * 0.52, 0.2, width, 0.3, if index % 2 == 0 then "silver" else "sky", { t = 0.15 }):box(width * 0.45, 0.55 + index * 0.52, 0.2, 0.3, 0.16, 0.5, "white", { d = index < 3 })
	end
	k:on("body", 0, 3.9, 0, { bob(0.18, 2.4), rock("x", 4, 2.4) })
	k:ball(0, 3.95, 0, 2.2, 1.1, 3.1, "deep"):ball(0, 3.7, -0.1, 1.9, 0.8, 2.8, "white"):eyes(4.25, -1.2, 1.5, 0.36, "navy"):box(0, 3.65, -1.5, 0.7, 0.12, 0.2, "navy", { k = true })
	k:pair(function(s: number)
		k:ball(s * 0.55, 3.9, -1.65, 0.34, 0.3, 1, "deep", { r = { 0, s * 14, 0 } })
		k:on("wing" .. s, s * 0.7, 3.95, 0, { rock("z", s * 13, 1.5), kick("z", s * 24) }, "body")
		k:wedge(s * 1.5, 4, -0.1, 0.34, 1.9, 2.6, "deep", { r = { 0, 0, s * -90 } }):wedge(s * 2.25, 4.05, 0.35, 0.24, 0.8, 1.5, "blue", { r = { 0, 0, s * -90 } }):ball(s * 1.3, 4.22, 0, 0.5, 0.1, 0.7, "cyan", { m = "neon", k = true })
		k:on("body")
	end)
	k:on("tail", 0, 3.9, 1.4, { rock("y", 15, 1.8), rock("x", 6, 2.1) }, "body")
	k:cyl(0, 3.95, 1.95, 0.3, 1.2, "deep", { r = { 90, 0, 0 } }):crystal(0, 4, 2.45, 0.5, 0.7, "yellow", { r = { 90, 0, 0 }, m = "neon", k = true })
	k:on("storm", 0, 5.1, 0.3, { bob(0.1, 1.7), spin("y", -24) }):ball(-0.5, 5.25, 0.4, 1.3, 0.75, 1.1, "slate"):ball(0.45, 5.35, 0.3, 1.4, 0.85, 1.2, "iron"):ball(0, 5.15, -0.2, 1.1, 0.6, 0.9, "stone", { d = true })
	k:root():canister(1.7, 1.2, 1.3, 0.65, 1.2, "mint")
end

-- Aurora phoenix: layered wings and ribbon tail in aurora colours over a brazier
function Giants.F55(k: any)
	k:cyl(0, 0.95, 0.2, 1.9, 0.7, "indigo"):cyl(0, 1.35, 0.2, 2.5, 0.25, "gold", { m = "metal" })
	k:on("fire", 0, 1.4, 0.2, { rock("z", 9, 0.5), rock("x", 7, 0.37) }):cone(0, 1.85, 0.2, 1.3, 0.9, "cyan", { m = "neon", k = true }, 2):cone(0.35, 1.7, -0.1, 0.6, 0.7, "violet", { m = "neon", k = true, d = true }, 2)
	k:on("body", 0, 3.2, 0.1, { bob(0.2, 1.8) })
	k:ball(0, 3.3, 0.2, 1.5, 1.9, 1.7, "rose"):ball(0, 3.15, -0.3, 1.1, 1.4, 1, "amber")
	k:ball(0, 4.5, -0.25, 1.15, 1.15, 1.15, "rose"):wedge(0, 4.4, -0.95, 0.35, 0.35, 0.6, "gold", { r = { 180, 0, 0 } }):eyes(4.62, -0.66, 0.66, 0.24)
	for index, color in { "amber", "magenta", "cyan" } do
		k:ball((index - 2) * 0.28, 5.3 - math.abs(index - 2) * 0.15, 0.05, 0.22, 0.9, 0.3, color, { r = { 24, 0, (2 - index) * 22 }, k = true })
	end
	k:pair(function(s: number)
		k:on("wing" .. s, s * 0.6, 3.7, 0.2, { rock("z", s * 16, 1.1), kick("z", s * 26) }, "body")
		for index, color in { "rose", "magenta", "violet", "cyan" } do
			local lean = 22 + index * 20
			local reach = 1.9 - index * 0.12
			local a = math.rad(lean)
			k:ball(s * (0.45 + math.sin(a) * reach * 0.62), 3.75 + math.cos(a) * reach * 0.62, 0.25 + index * 0.1, 0.55, reach, 0.2, color, { r = { 0, 0, -s * lean } })
		end
		k:on("body")
	end)
	k:on("tail", 0, 2.5, 0.8, { rock("x", 10, 1.8) }, "body")
	for index, color in { "cyan", "magenta", "lime" } do
		k:on("ribbon" .. index, (index - 2) * 0.3, 2.5, 0.9, { rock("y", 14, 1.6, index * 0.21) }, "tail")
		k:ball((index - 2) * 0.65, 2, 1.6, 0.35, 0.16, 1.7, color, { r = { -36, (2 - index) * -20, 0 } }):ball((index - 2) * 0.95, 1.55, 2.2, 0.55, 0.14, 0.7, "gold", { r = { -30, 0, 0 } })
	end
	k:root():canister(-1.7, 1.2, -0.6, 0.65, 1.2, "mint")
end

return Giants
