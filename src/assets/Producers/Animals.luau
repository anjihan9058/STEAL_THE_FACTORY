--!strict
-- Family A: round heads, ears, snouts and tails, each with a factory bottle on its back.

local Kit = require(script.Parent.Parent.Kit)
local bob, spin, rock, press, kick = Kit.bob, Kit.spin, Kit.rock, Kit.press, Kit.kick

local Animals: { [string]: (k: any) -> () } = {}

-- Chick under an egg press, wearing half an egg shell
function Animals.F01(k: any)
	k:on("body", 0, 0.6, 0.2, { rock("z", 2.5, 1.6) })
	k:ball(0, 1.9, 0.2, 2.7, 2.6, 2.6, "yellow")
	k:ball(0, 3.35, -0.25, 2, 1.9, 1.9, "yellow")
	k:eyes(3.45, -1.12, 0.95, 0.34)
	k:wedge(0, 3.1, -1.4, 0.55, 0.3, 0.6, "orange", { r = { 180, 0, 0 } })
	k:cyl(-0.45, 0.72, -0.5, 0.5, 0.3, "orange", { d = true }):cyl(0.45, 0.72, -0.5, 0.5, 0.3, "orange", { d = true })
	k:ball(0, 4.15, -0.2, 1.75, 1.1, 1.75, "white")
	k:wedge(-0.5, 3.72, -0.72, 0.45, 0.4, 0.3, "white", { d = true }):wedge(0.3, 3.72, -0.9, 0.45, 0.4, 0.3, "white", { d = true })
	k:pair(function(s: number)
		k:on("wing" .. s, s * 1.2, 2.3, 0.2, { rock("z", 9, 0.8) }, "body")
		k:ball(s * 1.35, 1.95, 0.25, 0.45, 1.3, 1.5, "amber")
	end)
	k:root()
	k:pair(function(s: number)
		k:cyl(s * 1.75, 2.9, 1.5, 0.32, 4.8, "steel")
	end)
	k:box(0, 5.3, 1.5, 4, 0.5, 0.7, "orange")
	k:on("press", 0, 4.9, 1.5, { press("y", -1.4) })
	k:cyl(0, 4.3, 1.5, 0.4, 1.7, "steel"):cyl(0, 3.5, 1.55, 1.3, 0.3, "slate")
	k:root():canister(0, 1.5, 1.85, 0.9, 1.5, "mint")
	k:cyl(0, 0.68, -1.75, 1.1, 0.2, "wood"):ball(0, 0.95, -1.75, 0.6, 0.75, 0.6, "white")
end

-- Beaver with buck teeth, cross-hatched tail, a log in its arms and a saw on its back
function Animals.F02(k: any)
	k:on("body", 0, 0.6, 0.3, { bob(0.07, 1.8) })
	k:ball(0, 2, 0.35, 2.7, 3, 2.5, "brown"):ball(0, 1.9, -0.45, 1.9, 2.2, 1.3, "tan")
	k:ball(0, 3.85, -0.2, 2.1, 1.8, 2, "brown")
	k:ball(0, 3.5, -1.05, 1.2, 0.8, 0.8, "tan"):ball(0, 3.75, -1.4, 0.42, 0.3, 0.3, "umber")
	k:box(-0.14, 3.02, -1.25, 0.26, 0.5, 0.14, "white"):box(0.14, 3.02, -1.25, 0.26, 0.5, 0.14, "white")
	k:eyes(4.1, -1.02, 1, 0.32)
	k:pair(function(s: number)
		k:ball(s * 0.85, 4.65, 0, 0.6, 0.6, 0.35, "umber")
		k:ball(s * 0.7, 0.75, -0.6, 0.85, 0.45, 1.1, "umber")
		k:cyl(s * 1.15, 2.1, -0.9, 0.45, 1.4, "brown", { r = { 60, 0, 0 } })
	end)
	k:on("log", 0, 2, -1.5, { rock("x", 8, 1.8) }, "body")
	k:cyl(0, 2, -1.55, 0.95, 3.6, "wood", { r = { 0, 0, 90 } })
	k:cyl(-1.84, 2, -1.55, 0.72, 0.08, "cream", { r = { 0, 0, 90 } }):cyl(1.84, 2, -1.55, 0.72, 0.08, "cream", { r = { 0, 0, 90 } })
	k:on("tail", 0, 1, 1.4, { rock("x", 12, 1.2), kick("x", -35) })
	k:box(0, 1.05, 2.05, 1.5, 0.28, 1.7, "umber", { r = { -18, 0, 0 } })
	k:box(0, 1.24, 2.05, 0.14, 0.1, 1.6, "bronze", { r = { -18, 0, 0 }, d = true }):box(0, 1.24, 2.05, 1.4, 0.1, 0.14, "bronze", { r = { -18, 0, 0 }, d = true })
	k:on("saw", 0, 3.3, 1.75, { spin("z", 200) })
	k:cyl(0, 3.3, 1.75, 1.9, 0.12, "silver", { r = { 90, 0, 0 }, m = "metal" })
	k:box(0, 3.3, 1.75, 2.15, 0.32, 0.1, "steel", { d = true }):box(0, 3.3, 1.75, 0.32, 2.15, 0.1, "steel", { d = true })
	k:cyl(0, 3.3, 1.7, 0.5, 0.3, "orange", { r = { 90, 0, 0 } })
end

-- Mole bursting out of a gravel heap with a pink star nose, big claws and a miner's lamp
function Animals.F03(k: any)
	k:cyl(0, 0.85, 0.2, 4.2, 0.6, "rock"):cyl(0, 1.3, 0.3, 3.3, 0.5, "stone")
	for index, at in { { -1.6, -1.1, 0.8 }, { 1.5, -1.3, 0.65 }, { -1.9, 0.9, 0.7 }, { 1.9, 0.8, 0.9 }, { 0.3, 2, 0.8 } } do
		k:box(at[1], 1.1, at[2], at[3], at[3] * 0.8, at[3], if index % 2 == 0 then "stone" else "iron", { r = { 20 * index, 40 * index, 15 }, d = index > 3 })
	end
	k:on("body", 0, 1.2, 0.3, { bob(0.16, 2.2), press("y", -0.5) })
	k:ball(0, 2.5, 0.35, 2.7, 3.3, 2.5, "slate"):ball(0, 2.1, -0.35, 1.8, 2, 1.5, "stone")
	k:ball(0, 3.15, -0.95, 1.05, 0.8, 1, "blush")
	k:on("nose", 0, 3.25, -1.5, { spin("z", 60) }, "body")
	for petal = 0, 2 do
		k:box(0, 3.25, -1.5, 0.2, 0.9, 0.16, "rose", { r = { 0, 0, petal * 60 } })
	end
	k:on("body"):eyes(3.75, -0.85, 1.1, 0.22)
	k:ball(0, 4.25, 0.15, 2.4, 1.2, 2.3, "orange"):cyl(0, 4, 0, 2.75, 0.16, "amber")
	k:cyl(0, 4.4, -1.02, 0.7, 0.4, "navy", { r = { 78, 0, 0 } }):cyl(0, 4.42, -1.2, 0.5, 0.16, "yellow", { r = { 78, 0, 0 }, m = "neon", k = true })
	k:pair(function(s: number)
		k:on("claw" .. s, s * 1.2, 2.2, -0.6, { rock("x", 14, 1.1, s * 0.25), kick("x", 40) }, "body")
		k:ball(s * 1.45, 2.05, -0.95, 1, 0.55, 1.1, "slate", { r = { 20, 0, 0 } })
		for finger = -1, 1 do
			k:wedge(s * 1.45 + finger * 0.28, 1.95, -1.65, 0.2, 0.32, 0.75, "ivory", { r = { 200, 0, 180 } })
		end
	end)
	k:root():canister(0, 2.6, 1.85, 0.85, 1.3, "mint", { r = { 14, 0, 0 } })
end

-- Sheep made of cloud, with a puff drifting above and a wool spindle on its side
function Animals.F05(k: any)
	k:legs(1.5, 1.6, 1.1, 0.5, "slate", "navy")
	k:on("body", 0, 1.6, 0.2, { bob(0.1, 2.4) })
	k:ball(0, 2.45, 0.35, 2.9, 2.1, 3, "white")
	for index, at in { { -0.95, 3.1, 0.95, 1.5 }, { 0.95, 3.1, 0.95, 1.5 }, { -1.05, 3, -0.3, 1.5 }, { 1.05, 3, -0.3, 1.5 }, { 0, 3.45, 0.4, 1.7 }, { 0, 2.3, 1.7, 1.6 } } do
		k:ball(at[1], at[2], at[3], at[4], at[4], at[4], if index % 2 == 0 then "silver" else "white", { d = index == 2 or index == 4 })
	end
	k:on("head", 0, 2.8, -1.1, { rock("x", 6, 2.4), kick("x", 22) }, "body")
	k:ball(0, 2.75, -1.5, 1.35, 1.6, 1.3, "slate"):ball(0, 2.25, -1.9, 0.9, 0.65, 0.6, "stone")
	k:ball(0, 3.5, -1.35, 1.2, 0.8, 1, "white"):eyes(2.95, -2.05, 0.75, 0.28, "white")
	k:pair(function(s: number)
		k:ball(s * 0.95, 2.95, -1.35, 0.95, 0.4, 0.5, "slate", { r = { 0, 0, s * -22 } })
	end)
	k:on("puff", 0, 5.1, 0.3, { spin("y", 40), bob(0.12, 1.7) })
	k:ball(-0.4, 5.2, 0.3, 0.9, 0.7, 0.8, "white"):ball(0.35, 5.25, 0.3, 1.1, 0.85, 0.9, "sky"):ball(0, 5.05, 0.75, 0.7, 0.55, 0.6, "white", { d = true })
	k:on("spindle", 1.9, 1.7, 0.6, { spin("x", 120) })
	k:cyl(1.9, 1.7, 0.6, 1.2, 0.5, "ivory", { r = { 0, 0, 90 } }):cyl(2.05, 1.7, 0.6, 0.45, 0.9, "orange", { r = { 0, 0, 90 } })
	k:root():canister(-1.85, 1.75, 0.6, 0.75, 1.2, "mint")
end

-- Crab carrying a cupcake with frosting and a cherry
function Animals.F07(k: any)
	k:on("body", 0, 1.4, 0, { bob(0.08, 1.2) })
	k:ball(0, 1.75, 0, 3.5, 1.5, 2.7, "red"):ball(0, 1.45, -0.15, 3, 1, 2.5, "blush")
	k:pair(function(s: number)
		k:cyl(s * 0.55, 2.55, -1, 0.18, 0.9, "red"):ball(s * 0.55, 3.05, -1, 0.5, 0.5, 0.5, "white", { k = true })
		k:ball(s * 0.55, 3.05, -1.2, 0.26, 0.3, 0.2, "navy", { k = true })
		for leg = -1, 1 do
			k:box(s * 1.95, 1.1, 0.25 + leg * 0.7, 0.9, 0.24, 0.26, "crimson", { r = { 0, leg * -18 * s, s * -38 }, d = leg == 0 })
		end
		k:on("arm" .. s, s * 1.5, 1.8, -0.8, { rock("y", 10, 1.2, 0.2 * s), kick("x", 35) }, "body")
		k:cyl(s * 1.75, 1.95, -1.15, 0.36, 0.9, "red", { r = { 60, 0, 0 } })
		k:ball(s * 1.8, 2.3, -1.7, 1.15, 0.8, 1, "red")
		k:wedge(s * 1.55, 2.65, -2.1, 0.32, 0.5, 0.9, "crimson", { r = { 0, 180, 0 } }):wedge(s * 2.05, 2.65, -2.1, 0.32, 0.5, 0.9, "crimson", { r = { 0, 180, 0 } })
		k:on("body")
	end)
	k:on("cake", 0, 2.3, 0.35, { rock("z", 3, 1.2), press("y", 0.35) }, "body")
	k:cyl(0, 2.65, 0.35, 1.7, 0.8, "orange"):cyl(0, 2.95, 0.35, 2, 0.24, "amber")
	k:cyl(0, 3.3, 0.35, 2.2, 0.55, "pink"):cyl(0, 3.75, 0.35, 1.6, 0.5, "blush"):cyl(0, 4.15, 0.35, 0.95, 0.45, "pink")
	k:ball(0, 4.65, 0.35, 0.7, 0.7, 0.7, "crimson"):cyl(0.12, 5.1, 0.35, 0.08, 0.5, "forest", { r = { 0, 0, -18 }, d = true })
	k:box(0.7, 3.55, -0.35, 0.3, 0.1, 0.1, "cyan", { r = { 0, 30, 30 }, d = true }):box(-0.6, 3.9, -0.15, 0.3, 0.1, 0.1, "yellow", { r = { 0, -30, -30 }, d = true })
	k:root():canister(0, 1.6, 1.95, 0.8, 1.2, "mint", { r = { 20, 0, 0 } })
end

-- Rubber duck in a tub that blows soap bubbles through a hoop
function Animals.F08(k: any)
	k:cyl(0, 1.05, 0.1, 4.3, 0.9, "white"):cyl(0, 1.55, 0.1, 4.55, 0.22, "porcelain"):cyl(0, 1.6, 0.1, 3.9, 0.2, "sky")
	k:around(5, 1.65, function(x: number, z: number, _: number, index: number)
		k:ball(x, 1.75, z + 0.1, 0.7, 0.45, 0.7, "white", { d = index % 2 == 0 })
	end, 20)
	k:on("duck", 0, 1.7, 0.1, { rock("z", 5, 1.9), bob(0.1, 1.4) })
	k:ball(0, 2.35, 0.3, 2.3, 1.7, 2.8, "yellow"):wedge(0, 2.95, 1.55, 0.9, 0.8, 0.8, "amber")
	k:ball(0, 3.75, -0.4, 1.75, 1.7, 1.7, "yellow"):eyes(3.95, -1.15, 0.9, 0.32)
	k:box(0, 3.5, -1.4, 0.85, 0.16, 0.8, "orange"):box(0, 3.34, -1.3, 0.7, 0.12, 0.6, "danger")
	k:pair(function(s: number)
		k:ball(s * 1.05, 2.5, 0.4, 0.4, 1, 1.5, "amber", { r = { 14, 0, 0 } })
	end)
	k:cyl(0, 4.55, -0.3, 0.9, 0.3, "navy"):cyl(0, 4.45, -0.3, 1.3, 0.1, "navy")
	k:on("wand", 1.75, 1.7, -0.9, { rock("x", 10, 1.4), kick("x", 28) })
	k:cyl(1.75, 2.4, -0.9, 0.16, 1.8, "violet"):ring(1.75, 3.75, -0.9, 1.1, 0.14, "violet", { r = { 90, 0, 0 } }, 8)
	k:ball(1.75, 3.75, -0.9, 0.8, 0.8, 0.8, "cyan", { m = "glass", t = 0.5 })
	k:root():canister(-1.75, 2.3, 0.9, 0.75, 1.3, "mint")
end

-- White rabbit whose back carries a four-sail windmill and a flour sack
function Animals.F09(k: any)
	k:on("body", 0, 0.6, 0, { bob(0.07, 1.4) })
	k:ball(0, 1.85, 0, 2.2, 2.5, 2.1, "white"):ball(0, 1.7, -0.65, 1.4, 1.6, 0.9, "ivory")
	k:ball(0, 3.25, -0.35, 1.75, 1.6, 1.6, "white"):eyes(3.4, -1.05, 0.9, 0.3)
	k:ball(0, 3.05, -1.15, 0.3, 0.22, 0.2, "rose"):ball(-0.3, 2.85, -1, 0.5, 0.35, 0.35, "ivory", { d = true }):ball(0.3, 2.85, -1, 0.5, 0.35, 0.35, "ivory", { d = true })
	k:pair(function(s: number)
		k:ball(s * 0.7, 0.8, -0.75, 0.75, 0.5, 1.2, "ivory")
		k:on("ear" .. s, s * 0.45, 3.9, -0.3, { rock("z", 6, 1.4, 0.15 * s), kick("x", -24) }, "body")
		k:ball(s * 0.5, 4.75, -0.25, 0.55, 2, 0.4, "white", { r = { 0, 0, s * -8 } }):ball(s * 0.5, 4.75, -0.4, 0.3, 1.5, 0.2, "blush", { r = { 0, 0, s * -8 } })
		k:on("body")
	end)
	k:root():box(0, 2.6, 1.55, 1, 4, 0.9, "wood"):wedge(0, 4.85, 1.3, 1.2, 0.6, 0.6, "red"):wedge(0, 4.85, 1.85, 1.2, 0.6, 0.6, "red", { r = { 0, 180, 0 } })
	k:on("sails", 0, 4.2, 2.1, { spin("z", 70) })
	for blade = 0, 3 do
		local a = math.rad(blade * 90)
		k:box(math.sin(a) * 0.95, 4.2 + math.cos(a) * 0.95, 2.15, 0.2, 1.7, 0.12, "umber", { r = { 0, 0, -blade * 90 } })
		k:box(math.sin(a + 0.28) * 1.1, 4.2 + math.cos(a + 0.28) * 1.1, 2.2, 0.55, 1.2, 0.08, "cream", { r = { 0, 0, -blade * 90 } })
	end
	k:cyl(0, 4.2, 2.2, 0.5, 0.35, "orange", { r = { 90, 0, 0 } })
	k:root():ball(1.65, 1.15, -0.9, 1.15, 1.2, 1, "cream"):cyl(1.65, 1.8, -0.9, 0.5, 0.3, "ivory")
	k:canister(-1.65, 1.3, 0.3, 0.75, 1.3, "mint")
end

-- Copper turtle with plated shell, rivets and a boiler chimney
function Animals.F11(k: any)
	k:on("body", 0, 1.1, 0.2, { bob(0.06, 2.8) })
	k:ball(0, 2, 0.35, 3.9, 2.7, 3.7, "copper", { m = "metal" }):cyl(0, 1.6, 0.35, 4, 0.35, "bronze")
	k:cyl(0, 3.22, 0.35, 1.5, 0.35, "amber")
	k:around(5, 1.25, function(x: number, z: number, degrees: number)
		k:cyl(x, 2.75, z + 0.35, 0.95, 0.5, "amber", { r = { 34, degrees, 0 } })
	end, 36)
	k:on("neck", 0, 1.7, -1.4, { rock("x", 7, 2.8), press("z", -0.35) }, "body")
	k:cyl(0, 1.85, -1.7, 0.75, 1, "teal", { r = { 65, 0, 0 } }):ball(0, 2.25, -2.05, 1.25, 1.1, 1.1, "teal")
	k:eyes(2.45, -2.5, 0.75, 0.26)
	k:pair(function(s: number)
		for _, z in { -0.8, 1.5 } do
			k:on("leg" .. s .. z, s * 1.3, 1.3, z, { rock("y", 9, 2.8, if z > 0 then 0.5 else 0) }, "body")
			k:ball(s * 1.7, 1, z, 1.1, 0.8, 0.9, "teal")
		end
		k:on("body")
	end)
	k:root():cyl(0.9, 4, 1.1, 0.7, 1.6, "bronze"):cyl(0.9, 4.85, 1.1, 0.95, 0.3, "orange")
	k:on("smoke", 0.9, 5.2, 1.1, { bob(0.2, 1.3) })
	k:ball(0.9, 5.35, 1.1, 0.6, 0.5, 0.6, "silver", { t = 0.2 }):ball(1.15, 5.7, 1.15, 0.4, 0.35, 0.4, "white", { t = 0.3, d = true })
	k:root():canister(-0.9, 3.7, 1.2, 0.65, 1.1, "mint")
end

-- Cat grown from cactus with ribs, spines, a flower and a juice tap
function Animals.F13(k: any)
	k:cyl(0, 0.95, 0.2, 2.9, 0.8, "copper"):cyl(0, 1.35, 0.2, 3.2, 0.25, "orange"):cyl(0, 1.45, 0.2, 2.8, 0.14, "umber")
	k:on("body", 0, 1.5, 0.2, { rock("z", 3, 2.2) })
	k:ball(0, 2.4, 0.25, 2, 2.4, 1.9, "green")
	for rib = 0, 3 do
		k:ball(0, 2.4, 0.25, 0.3, 2.5, 2, "leaf", { r = { 0, rib * 45, 0 }, d = rib % 2 == 1 })
	end
	k:on("head", 0, 3.5, 0, { rock("x", 5, 2.2, 0.2) }, "body")
	k:ball(0, 4.05, -0.1, 2.2, 1.75, 1.9, "green"):ball(0, 3.75, -0.95, 0.95, 0.6, 0.5, "lime"):ball(0, 3.92, -1.2, 0.24, 0.18, 0.15, "rose")
	k:eyes(4.2, -0.95, 1.1, 0.32, "navy")
	k:pair(function(s: number)
		k:wedge(s * 0.72, 5, 0, 0.3, 0.75, 0.8, "green", { r = { 0, s * 90, 0 } })
		k:box(s * 1.05, 3.8, -0.75, 0.7, 0.05, 0.05, "ivory", { r = { 0, s * 20, s * 6 }, d = true })
		k:box(s * 1.12, 4.3, 0.1, 0.35, 0.06, 0.06, "ivory", { r = { 0, 0, s * 20 }, d = true })
	end)
	k:cyl(0.85, 5.15, -0.3, 0.8, 0.12, "pink", { r = { 50, 20, 0 } }):ball(0.88, 5.2, -0.42, 0.34, 0.34, 0.3, "yellow")
	k:on("tail", 0.6, 1.9, 1, { rock("x", 12, 1.7) }, "body")
	k:cyl(0.7, 2.3, 1.45, 0.55, 1.3, "green", { r = { 50, 0, 0 } }):ball(0.7, 3.05, 1.9, 0.7, 1.1, 0.7, "green"):ball(0.7, 3.7, 1.95, 0.4, 0.3, 0.4, "pink")
	k:on("arm", -1, 2.6, 0.1, { rock("z", 10, 1.9), kick("z", 30) }, "body")
	k:cyl(-1.3, 2.6, 0.1, 0.55, 0.9, "green", { r = { 0, 0, 90 } }):ball(-1.7, 3, 0.1, 0.65, 1.3, 0.65, "green")
	k:root():cyl(1.55, 1.15, -1.25, 1.1, 1.1, "wood", { r = { 90, 0, 0 } }):cyl(1.55, 1.05, -1.95, 0.2, 0.5, "steel", { r = { 90, 0, 0 } }):box(1.55, 1.35, -2.1, 0.5, 0.14, 0.14, "danger")
	k:canister(-1.6, 1.35, 1.2, 0.7, 1.3, "mint")
end

-- Penguin postman: peaked cap, envelope satchel and a red mail flag
function Animals.F14(k: any)
	k:on("body", 0, 0.6, 0.1, { rock("z", 4, 1.5) })
	k:ball(0, 2.3, 0.15, 2.5, 3.5, 2.3, "ink"):ball(0, 2.1, -0.4, 1.9, 2.9, 1.5, "white")
	k:ball(0, 4.1, 0, 1.9, 1.6, 1.8, "ink"):ball(0, 3.95, -0.5, 1.35, 1.1, 0.9, "white")
	k:eyes(4.2, -0.92, 0.8, 0.28):wedge(0, 3.82, -1.25, 0.5, 0.3, 0.6, "orange", { r = { 180, 0, 0 } })
	k:cyl(0, 4.95, 0.05, 1.7, 0.5, "deep"):box(0, 4.75, -0.95, 1.2, 0.12, 0.6, "navy"):box(0, 4.98, -0.84, 0.5, 0.35, 0.1, "brass", { d = true })
	k:pair(function(s: number)
		k:ball(s * 0.6, 0.72, -0.65, 0.85, 0.3, 1.1, "orange")
		k:on("wing" .. s, s * 1.15, 3.1, 0.1, { rock("z", 9, 1.5, 0.25 * s), kick("z", s * 45) }, "body")
		k:ball(s * 1.4, 2.35, 0.1, 0.35, 1.9, 1, "ink", { r = { 0, 0, s * 12 } })
		k:on("body")
	end)
	k:box(0.2, 2.9, -0.95, 2, 0.16, 0.16, "bronze", { r = { 0, 0, 38 }, d = true })
	k:on("bag", 1.1, 1.9, -0.9, { rock("z", 5, 1.5, 0.3) }, "body")
	k:box(1.05, 1.65, -1.2, 1.5, 1.05, 0.5, "ivory"):box(0.72, 1.95, -1.48, 0.95, 0.1, 0.06, "danger", { r = { 0, 0, -32 } }):box(1.38, 1.95, -1.48, 0.95, 0.1, 0.06, "danger", { r = { 0, 0, 32 } })
	k:cyl(1.05, 1.72, -1.5, 0.3, 0.1, "crimson", { r = { 90, 0, 0 } })
	k:root():cyl(-1.75, 2.2, 0.9, 0.24, 3.2, "steel"):box(-1.75, 3.6, 0.9, 0.9, 0.7, 1.2, "danger"):cyl(-1.75, 3.95, 0.9, 0.9, 1.2, "danger", { r = { 90, 0, 0 } })
	k:on("flag", -2.25, 3.4, 0.6, { kick("x", 80) })
	k:box(-2.3, 3.8, 0.6, 0.1, 0.9, 0.16, "brass"):box(-2.3, 4.15, 0.35, 0.1, 0.35, 0.6, "brass")
	k:root():canister(0.2, 2.4, 1.6, 0.8, 1.4, "mint")
end

-- Snail with a glowing spiral shell and glowing trail
function Animals.F16(k: any)
	k:ball(0, 0.95, 0, 1.5, 0.9, 4.4, "indigo"):box(0, 0.66, 0.4, 1.9, 0.14, 4, "magenta", { m = "neon" })
	k:on("neck", 0, 1.1, -1.5, { rock("x", 6, 2.6) })
	k:cyl(0, 1.75, -1.7, 1, 1.7, "indigo", { r = { 12, 0, 0 } }):ball(0, 2.65, -1.85, 1.35, 1.2, 1.2, "indigo"):ball(0, 2.45, -2.3, 0.7, 0.35, 0.3, "violet")
	k:pair(function(s: number)
		k:on("stalk" .. s, s * 0.35, 3, -1.9, { rock("z", 9, 1.7, 0.25 * s) }, "neck")
		k:cyl(s * 0.45, 3.55, -1.95, 0.16, 1.1, "indigo", { r = { 0, 0, s * -10 } }):ball(s * 0.55, 4.15, -1.95, 0.5, 0.5, 0.5, "white", { k = true }):ball(s * 0.55, 4.15, -2.16, 0.24, 0.26, 0.16, "navy", { k = true })
	end)
	k:on("shell", 0, 2.6, 0.6, { rock("x", 4, 2.6), kick("x", -16) })
	k:cyl(0, 2.75, 0.65, 3.7, 1.5, "deep", { r = { 0, 0, 90 } }):cyl(0, 2.85, 0.5, 2.9, 1.75, "cyan", { r = { 0, 0, 90 }, m = "neon" })
	k:cyl(0, 2.95, 0.4, 2.2, 1.95, "deep", { r = { 0, 0, 90 } }):cyl(0, 3.02, 0.3, 1.5, 2.15, "magenta", { r = { 0, 0, 90 }, m = "neon" }):cyl(0, 3.05, 0.22, 0.85, 2.35, "deep", { r = { 0, 0, 90 } })
	k:root():canister(0, 1.4, 2.2, 0.7, 1.1, "mint", { r = { -20, 0, 0 } })
	k:on("sparks", 0, 4.9, 0.6, { spin("y", 80), bob(0.15, 1.2) })
	k:ball(0.9, 4.95, 0.6, 0.3, 0.3, 0.3, "cyan", { m = "neon", k = true }):ball(-0.9, 4.85, 0.6, 0.3, 0.3, 0.3, "magenta", { m = "neon", k = true })
end

-- Hamster astronaut in an oxygen dome with two sunflower-seed thrusters
function Animals.F26(k: any)
	k:on("body", 0, 1.1, 0, { bob(0.16, 2) })
	k:ball(0, 2, 0.1, 2.6, 2.3, 2.3, "white"):cyl(0, 1.95, 0.1, 2.66, 0.35, "orange"):box(0, 2.1, -1.1, 0.95, 0.6, 0.25, "slate"):box(-0.2, 2.15, -1.25, 0.2, 0.2, 0.08, "cyan", { m = "neon", k = true }):box(0.2, 2.15, -1.25, 0.2, 0.2, 0.08, "danger", { m = "neon", k = true })
	k:ball(0, 3.75, 0, 1.95, 1.7, 1.75, "tan"):ball(-0.55, 3.45, -0.6, 0.85, 0.75, 0.6, "cream"):ball(0.55, 3.45, -0.6, 0.85, 0.75, 0.6, "cream"):ball(0, 3.62, -0.92, 0.26, 0.2, 0.2, "rose")
	k:eyes(3.95, -0.72, 0.85, 0.32)
	k:pair(function(s: number)
		k:ball(s * 0.72, 4.5, 0.05, 0.6, 0.6, 0.3, "brown"):ball(s * 0.72, 4.5, -0.08, 0.36, 0.36, 0.2, "blush", { d = true })
		k:ball(s * 0.65, 0.95, -0.35, 0.8, 0.5, 1, "silver")
		k:on("arm" .. s, s * 1.2, 2.5, -0.1, { rock("x", 14, 1.3, 0.25 * s), kick("x", 40) }, "body")
		k:ball(s * 1.45, 2.15, -0.4, 0.65, 1.1, 0.7, "white", { r = { 35, 0, s * 14 } })
		k:on("jet" .. s, s * 0.8, 2.2, 1.3, { rock("z", 3, 0.5) }, "body")
		k:ball(s * 0.8, 2.3, 1.5, 0.95, 2.2, 0.8, "umber"):ball(s * 0.8, 2.3, 1.62, 0.3, 2.1, 0.75, "ivory"):cone(s * 0.8, 0.95, 1.5, 0.6, 0.7, "cyan", { r = { 180, 0, 0 }, m = "neon", k = true }, 2)
		k:on("body")
	end)
	k:ball(0, 3.85, -0.02, 2.95, 2.9, 2.9, "sky", { m = "glass", t = 0.68 }):cyl(0, 2.85, 0, 2.2, 0.3, "brass", { m = "metal" })
	k:cyl(0.7, 5.5, 0.4, 0.1, 0.7, "steel", { d = true }):ball(0.7, 5.85, 0.4, 0.28, 0.28, 0.28, "danger", { m = "neon", k = true, d = true })
end

-- Spiny pufferfish submarine with porthole, periscope and propeller
function Animals.F28(k: any)
	k:on("body", 0, 2.7, 0, { bob(0.15, 2.6), rock("x", 3, 2.6), press("y", 0.35) })
	k:ball(0, 2.75, 0.1, 3.7, 3.3, 3.7, "yellow"):ball(0, 2.15, 0, 3.3, 2.3, 3.4, "ivory")
	k:eyes(3.2, -1.62, 1.9, 0.62):ball(0, 2.35, -1.82, 0.7, 0.45, 0.35, "rose")
	k:around(7, 1.75, function(x: number, z: number, degrees: number, index: number)
		if index ~= 1 then
			k:cone(x, 3.35, z + 0.1, 0.35, 0.65, "orange", { r = { -62, degrees, 0 }, d = index % 2 == 0 }, 2)
		end
	end)
	k:cyl(0, 4.35, 0.2, 1.3, 0.5, "orange"):cyl(0, 4.95, 0.2, 0.34, 1, "steel"):box(0, 5.45, 0, 0.42, 0.4, 0.75, "steel"):box(0, 5.45, -0.4, 0.3, 0.26, 0.08, "cyan", { m = "neon", k = true })
	k:pair(function(s: number)
		k:cyl(s * 1.72, 2.8, 0.1, 1.15, 0.3, "brass", { r = { 0, 0, 90 }, m = "metal" }):cyl(s * 1.8, 2.8, 0.1, 0.8, 0.3, "cyan", { r = { 0, 0, 90 }, k = true })
		k:on("fin" .. s, s * 1.5, 2, 0.7, { rock("z", 16, 0.9) }, "body")
		k:wedge(s * 2.05, 1.9, 0.75, 0.16, 1, 1, "amber", { r = { 0, 0, s * -60 } })
		k:on("body")
	end)
	k:cyl(0, 2.7, 2, 0.5, 0.6, "slate", { r = { 90, 0, 0 } })
	k:on("prop", 0, 2.7, 2.35, { spin("z", 260) }, "body")
	k:box(0, 2.7, 2.35, 2, 0.4, 0.12, "brass", { r = { 20, 0, 0 } }):box(0, 2.7, 2.35, 0.4, 2, 0.12, "brass", { r = { 0, 20, 0 } })
	k:root():canister(1.5, 1.15, 1.3, 0.65, 1, "mint"):cyl(0, 0.75, 0, 2.2, 0.4, "sky"):ball(-1.4, 0.8, -0.9, 0.5, 0.4, 0.5, "pink", { d = true })
end

-- Fox with three crystal tails and crystal ears
function Animals.F30(k: any)
	k:legs(1.2, 1.9, 1.2, 0.42, "umber", "black")
	k:on("body", 0, 1.8, 0, { bob(0.07, 2) })
	k:ball(0, 2.1, 0.15, 1.8, 1.6, 3, "orange"):ball(0, 1.95, -0.95, 1.3, 1.4, 1.1, "white")
	k:on("head", 0, 2.9, -1, { rock("y", 8, 3.1) }, "body")
	k:ball(0, 3.35, -1.2, 1.9, 1.5, 1.5, "orange"):ball(-0.5, 3.05, -1.6, 0.9, 0.7, 0.7, "white"):ball(0.5, 3.05, -1.6, 0.9, 0.7, 0.7, "white")
	k:cone(0, 3.05, -2.15, 0.7, 0.9, "white", { r = { -90, 0, 0 } }, 2):ball(0, 3.1, -2.55, 0.26, 0.22, 0.2, "black"):eyes(3.5, -1.85, 0.95, 0.28)
	k:pair(function(s: number)
		k:crystal(s * 0.62, 4.45, -1, 0.6, 1.3, "frost", { r = { 0, 0, s * -12 }, m = "glass" })
	end)
	k:on("tails", 0, 2.3, 1.4, { rock("x", 7, 2.3), kick("x", 18) })
	for index, lean in { -34, 0, 34 } do
		k:on("tail" .. index, 0, 2.2, 1.4, { rock("z", 5, 1.8, index * 0.2) }, "tails")
		local a = math.rad(lean)
		k:cyl(math.sin(a) * 0.55, 2.55, 1.6, 0.5, 0.9, "orange", { r = { 15, 0, -lean } })
		k:crystal(math.sin(a) * 1.5, 2.6 + math.cos(a) * 1.35, 1.85, 1.05, 2.4, if index == 2 then "cyan" else "violet", { r = { 12, 0, -lean }, m = "glass" })
	end
	k:root():canister(0, 1.25, 2.1, 0.6, 1, "mint"):crystal(-1.7, 1, -0.9, 0.55, 0.9, "violet", { r = { 0, 0, 20 }, d = true }):crystal(1.7, 0.95, 0.9, 0.5, 0.8, "cyan", { r = { 0, 30, -16 }, d = true })
end

-- Owl with a clock for a belly, a winding key and a swinging pendulum
function Animals.F38(k: any)
	k:on("body", 0, 0.7, 0, { rock("z", 2, 2) })
	k:ball(0, 2.35, 0.2, 2.9, 3.5, 2.5, "brown")
	k:cyl(0, 2.25, -0.95, 2.2, 0.35, "brass", { r = { 90, 0, 0 }, m = "metal" }):cyl(0, 2.25, -1.08, 1.85, 0.3, "ivory", { r = { 90, 0, 0 } })
	for mark = 0, 3 do
		local a = math.rad(mark * 90)
		k:box(math.sin(a) * 0.72, 2.25 + math.cos(a) * 0.72, -1.25, 0.12, 0.24, 0.06, "navy", { r = { 0, 0, -mark * 90 }, d = true })
	end
	k:on("hour", 0, 2.25, -1.28, { spin("z", -10) }, "body"):box(0, 2.45, -1.28, 0.16, 0.55, 0.06, "navy", { k = true })
	k:on("minute", 0, 2.25, -1.33, { spin("z", -60), kick("z", -90) }, "body"):box(0, 2.58, -1.33, 0.1, 0.8, 0.06, "danger", { k = true })
	k:on("head", 0, 3.7, 0, { rock("y", 22, 4) }, "body")
	k:ball(0, 4.2, 0, 2.6, 1.9, 2.1, "brown")
	k:pair(function(s: number)
		k:cyl(s * 0.6, 4.3, -0.9, 1.2, 0.25, "brass", { r = { 90, 0, 0 }, m = "metal" }):cyl(s * 0.6, 4.3, -1, 0.95, 0.25, "white", { r = { 90, 0, 0 }, k = true }):ball(s * 0.6, 4.3, -1.12, 0.5, 0.5, 0.25, "navy", { k = true })
		k:wedge(s * 0.95, 5.25, 0, 0.35, 0.9, 0.7, "umber", { r = { 0, s * 90, 0 } })
	end)
	k:wedge(0, 3.85, -1.15, 0.4, 0.45, 0.4, "orange", { r = { 180, 0, 0 } })
	k:pair(function(s: number)
		k:on("wing" .. s, s * 1.3, 3.2, 0.2, { rock("z", 5, 2, 0.2 * s), kick("z", s * 30) }, "body")
		k:ball(s * 1.55, 2.3, 0.3, 0.45, 2.3, 1.7, "umber", { r = { 0, 0, s * 8 } })
		k:on("body"):box(s * 0.55, 0.72, -0.6, 0.6, 0.25, 0.7, "orange")
	end)
	k:on("key", 0, 2.7, 1.5, { spin("z", 45) })
	k:cyl(0, 2.7, 1.6, 0.24, 0.8, "steel", { r = { 90, 0, 0 } }):ball(-0.45, 2.7, 2, 0.85, 0.85, 0.24, "brass"):ball(0.45, 2.7, 2, 0.85, 0.85, 0.24, "brass")
	k:on("pendulum", 1.9, 3.4, -0.4, { rock("z", 20, 1) })
	k:box(1.9, 2.4, -0.4, 0.1, 2, 0.1, "brass"):cyl(1.9, 1.4, -0.4, 0.7, 0.16, "gold", { r = { 90, 0, 0 } })
	k:root():canister(-1.75, 1.35, 1, 0.7, 1.3, "mint")
end

return Animals
