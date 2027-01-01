--!strict
-- Family M: an intake, a pressing part and an outlet, always in that order from back to front.

local Kit = require(script.Parent.Parent.Kit)
local bob, spin, rock, press, kick = Kit.bob, Kit.spin, Kit.rock, Kit.press, Kit.kick

local Machines: { [string]: (k: any) -> () } = {}

-- Honey pump: hive tank, hand pump and a dripping spout
function Machines.F04(k: any)
	k:cyl(0, 1.2, 0.5, 3.2, 1.2, "honey"):cyl(0, 2.1, 0.5, 2.9, 0.8, "amber"):cyl(0, 2.8, 0.5, 2.4, 0.75, "honey"):cyl(0, 3.45, 0.5, 1.7, 0.65, "amber"):cyl(0, 3.95, 0.5, 0.9, 0.45, "honey")
	k:cyl(0, 1.35, -1, 1, 0.6, "umber", { r = { 90, 0, 0 } }):cyl(0, 1.35, -1.25, 0.7, 0.3, "black", { r = { 90, 0, 0 } })
	k:cyl(-1.5, 2.6, -0.5, 0.6, 3.6, "steel"):cyl(-1.5, 4.5, -0.5, 0.9, 0.35, "orange"):cyl(-1.5, 3.2, -1.1, 0.4, 1.2, "steel", { r = { 90, 0, 0 } }):cyl(-1.5, 2.95, -1.65, 0.45, 0.5, "orange")
	k:on("drip", -1.5, 2.6, -1.65, { bob(0.14, 1.1), press("y", -1) }):ball(-1.5, 2.5, -1.65, 0.4, 0.65, 0.4, "amber", { m = "glass", t = 0.15 })
	k:on("handle", -1.5, 4.6, -0.5, { rock("x", 12, 1.6), kick("x", 36) }):box(-1.5, 4.95, 0.3, 0.26, 0.26, 2.2, "danger", { r = { -14, 0, 0 } }):ball(-1.5, 5.25, 1.35, 0.5, 0.5, 0.5, "navy")
	k:root():cyl(-1.5, 0.95, -1.65, 1, 0.7, "sky", { m = "glass", t = 0.35 }):cyl(-1.5, 0.8, -1.65, 0.85, 0.4, "amber")
	k:on("bee", 0, 4.6, 0.5, { spin("y", 90), bob(0.18, 0.8) })
	k:ball(1, 4.75, 0.5, 0.6, 0.5, 0.8, "yellow"):cyl(1, 4.75, 0.55, 0.54, 0.14, "navy", { r = { 90, 0, 0 } }):ball(1, 5.02, 0.5, 1, 0.1, 0.45, "white", { t = 0.25 })
	k:root():canister(1.75, 1.4, -0.6, 0.75, 1.5, "mint"):box(0, 3.1, -0.82, 0.5, 0.5, 0.14, "porcelain", { r = { 20, 0, 0 }, d = true })
end

-- Soda vending machine: can window, chute and a giant bent straw
function Machines.F10(k: any)
	k:box(0, 2.75, 0.4, 3, 4.3, 2.1, "danger"):box(0, 4.95, 0.4, 3.2, 0.3, 2.3, "white"):box(0, 2.75, 1.5, 2.6, 4, 0.2, "crimson")
	k:box(-0.3, 3.35, -0.7, 2.1, 2.3, 0.16, "sky", { m = "glass", t = 0.45 })
	for row = 0, 2 do
		for column = -1, 1 do
			k:cyl(-0.3 + column * 0.62, 2.65 + row * 0.75, -0.5, 0.42, 0.58, ({ "lime", "cyan", "orange" })[(row + column) % 3 + 1], { d = row == 1, k = true })
		end
	end
	k:box(1.1, 3.6, -0.72, 0.5, 0.9, 0.16, "navy"):box(1.1, 3.85, -0.82, 0.3, 0.2, 0.06, "cyan", { m = "neon", k = true }):cyl(1.1, 3.35, -0.82, 0.24, 0.08, "yellow", { r = { 90, 0, 0 }, k = true })
	k:box(0, 1.35, -0.75, 1.9, 0.8, 0.3, "navy")
	k:on("can", -0.2, 1.3, -1, { press("z", -0.9) }):cyl(-0.2, 1.3, -1, 0.5, 0.85, "lime", { r = { 0, 0, 90 } })
	k:on("straw", 0.6, 5, 0.6, { rock("z", 4, 2.2) })
	k:cyl(0.6, 5.3, 0.6, 0.42, 0.9, "white"):cyl(0.95, 5.75, 0.6, 0.42, 1, "danger", { r = { 0, 0, -62 } })
	k:on("fizz", -0.8, 5.2, 0.4, { bob(0.2, 1.1) }):ball(-0.9, 5.35, 0.4, 0.55, 0.55, 0.55, "white", { m = "glass", t = 0.4 }):ball(-0.4, 5.6, 0.2, 0.36, 0.36, 0.36, "sky", { m = "glass", t = 0.4 })
	k:root():canister(1.9, 1.5, 0.7, 0.75, 1.7, "mint")
end

-- Burger press: bun, patty and lettuce squeezed by a piston
function Machines.F12(k: any)
	k:cyl(0, 0.95, 0, 3.6, 0.7, "iron"):cyl(0, 1.35, 0, 3.2, 0.14, "danger", { m = "neon" })
	k:cyl(0, 1.7, 0, 2.9, 0.55, "tan"):cyl(0, 2.1, 0, 3.2, 0.2, "lime"):cyl(0, 2.35, 0, 2.9, 0.35, "umber"):box(0, 2.58, 0, 2.5, 0.12, 2.5, "yellow", { r = { 0, 20, 0 } }):cyl(0, 2.75, 0, 2.7, 0.2, "red")
	k:on("top", 0, 3, 0, { bob(0.1, 1.5), press("y", -0.55) })
	k:ball(0, 3.15, 0, 3.1, 1.9, 3.1, "tan"):box(0, 2.95, 0, 0.1, 0.1, 0.1, "tan", { d = true })
	for index, at in { { -0.6, -0.7 }, { 0.5, -0.9 }, { 0.1, -0.2 }, { -0.9, 0.3 }, { 0.8, 0.2 } } do
		k:ball(at[1], 4.02 - (at[1] ^ 2 + at[2] ^ 2) * 0.2, at[2], 0.28, 0.16, 0.2, "ivory", { r = { 0, index * 50, 0 }, d = index > 3 })
	end
	k:eyes(3.35, -1.42, 1, 0.34)
	k:cyl(0, 4.3, 0, 0.5, 0.9, "steel"):cyl(0, 4.15, 0, 1.2, 0.2, "slate")
	k:root()
	k:pair(function(s: number)
		k:box(s * 1.95, 2.85, 0.4, 0.45, 4.4, 0.7, "orange")
	end)
	k:box(0, 5.1, 0.4, 4.3, 0.6, 0.9, "orange"):cyl(0, 5.45, 0.4, 1, 0.3, "navy")
	k:on("spatula", 1.9, 1.4, -1.4, { rock("x", 9, 1.5), kick("x", 50) })
	k:cyl(1.9, 1.9, -1.4, 0.16, 1.5, "navy"):box(1.9, 2.9, -1.4, 0.8, 0.9, 0.1, "silver")
	k:root():canister(-1.7, 1.35, 1.6, 0.7, 1.3, "mint")
end

-- Candy gear: a giant swirled lollipop gear turning over a hopper
function Machines.F15(k: any)
	k:box(0, 1.15, 0.6, 2.6, 1.2, 2, "porcelain"):box(0, 1.85, 0.6, 2.9, 0.25, 2.2, "pink"):wedge(0, 1, -0.9, 1.3, 0.8, 1.3, "violet"):box(0, 0.75, -1.7, 1.6, 0.2, 0.9, "rose")
	k:on("wheel", 0, 3.6, 0.5, { spin("z", 40), kick("z", 45) })
	k:cyl(0, 3.6, 0.5, 3.1, 0.6, "pink", { r = { 90, 0, 0 } }):cyl(0, 3.6, 0.42, 2.3, 0.6, "white", { r = { 90, 0, 0 } }):cyl(0, 3.6, 0.34, 1.5, 0.6, "rose", { r = { 90, 0, 0 } }):cyl(0, 3.6, 0.26, 0.7, 0.6, "white", { r = { 90, 0, 0 } })
	for tooth = 0, 7 do
		local a = math.rad(tooth * 45)
		k:box(math.sin(a) * 1.65, 3.6 + math.cos(a) * 1.65, 0.5, 0.6, 0.6, 0.55, if tooth % 2 == 0 then "danger" else "white", { r = { 0, 0, -tooth * 45 } })
	end
	for arm = 0, 3 do
		k:box(0, 3.6, 0.02, 0.14, 2.1, 0.06, "danger", { r = { 0, 0, arm * 45 + 20 }, d = true })
	end
	k:root()
	k:pair(function(s: number)
		k:cyl(s * 1.75, 2.4, 0.6, 0.3, 3.4, "white"):ball(s * 1.75, 4.2, 0.6, 0.85, 0.85, 0.5, if s < 0 then "lime" else "cyan"):cyl(s * 1.75, 2.1, 0.6, 0.34, 0.3, "danger", { d = true }):cyl(s * 1.75, 3, 0.6, 0.34, 0.3, "danger", { d = true })
	end)
	k:on("sweet", 0, 1.1, -1.5, { press("z", -0.5), bob(0.05, 0.9) }):ball(0, 1.1, -1.55, 0.7, 0.55, 0.55, "cyan"):wedge(-0.5, 1.1, -1.55, 0.3, 0.5, 0.4, "sky", { r = { 0, 90, 0 } }):wedge(0.5, 1.1, -1.55, 0.3, 0.5, 0.4, "sky", { r = { 0, -90, 0 } })
	k:root():canister(1.7, 1.2, -0.6, 0.65, 1.1, "mint")
end

-- Paper airfield: runway, folded planes on a ramp, control tower and windsock
function Machines.F18(k: any)
	k:box(0, 0.75, -0.1, 2, 0.3, 4.6, "slate"):box(0, 0.92, -1.5, 0.2, 0.04, 0.7, "white"):box(0, 0.92, -0.3, 0.2, 0.04, 0.7, "white"):box(0, 0.92, 0.9, 0.2, 0.04, 0.7, "white", { d = true })
	k:wedge(0, 1.5, 1.35, 1.7, 1.2, 1.9, "porcelain"):box(0, 1.55, 1.3, 0.2, 0.1, 2.1, "orange", { r = { -32, 0, 0 } })
	local function plane(x: number, y: number, z: number, scale: number, color: string, tilt: number)
		k:wedge(x - 0.42 * scale, y, z, 0.14 * scale, 0.85 * scale, 1.9 * scale, color, { r = { tilt, 0, 76 } })
		k:wedge(x + 0.42 * scale, y, z, 0.14 * scale, 0.85 * scale, 1.9 * scale, color, { r = { tilt, 0, -76 } })
		k:wedge(x, y - 0.18 * scale, z, 0.1 * scale, 0.5 * scale, 1.9 * scale, "ivory", { r = { tilt, 0, 180 } })
	end
	k:on("launch", 0, 1.6, 0.4, { press("z", -2.2), bob(0.05, 1.1) })
	plane(0, 1.75, 0.1, 1.05, "white", -8)
	k:on("loop", 0, 4.6, 0.2, { spin("y", -55) })
	plane(1.75, 4.55, 0.2, 0.8, "sky", 0)
	plane(-1.75, 5, 0.2, 0.7, "pink", 0)
	k:root():box(-1.75, 1.95, 0.9, 0.9, 2.7, 0.9, "ivory"):box(-1.75, 3.55, 0.9, 1.4, 0.7, 1.4, "sky", { m = "glass", t = 0.2 }):wedge(-1.75, 4.1, 0.55, 1.6, 0.45, 0.75, "danger"):wedge(-1.75, 4.1, 1.25, 1.6, 0.45, 0.75, "danger", { r = { 0, 180, 0 } })
	k:box(-1.75, 1.3, 0.43, 0.45, 0.8, 0.06, "navy", { d = true })
	k:cyl(1.8, 2.3, 1.2, 0.14, 3.4, "steel")
	k:on("sock", 1.8, 3.8, 1.2, { rock("y", 20, 2.4), rock("x", 6, 1.1) }):cone(1.8, 3.8, 0.55, 0.65, 1.3, "orange", { r = { -90, 0, 0 } }, 3)
	k:root():canister(1.85, 1.15, -0.8, 0.65, 1.1, "mint")
end

-- Otter floating on a water wheel between two pylons
function Machines.F19(k: any)
	k:box(0, 1, 0.1, 3.6, 0.8, 3, "slate"):box(0, 1.42, 0.1, 3.2, 0.1, 2.6, "sky", { k = true })
	k:on("wheel", 0, 1.9, 1, { spin("x", 90) })
	k:cyl(0, 1.9, 1, 2.3, 1.4, "wood", { r = { 0, 0, 90 } })
	for paddle = 0, 3 do
		k:box(0, 1.9, 1, 1.9, 2.8, 0.22, "umber", { r = { paddle * 45, 0, 0 } })
	end
	k:on("otter", 0, 3.3, 0.1, { rock("z", 6, 1.8), bob(0.12, 1.5) })
	k:ball(0, 3.45, 0.35, 1.5, 1.2, 3, "brown"):ball(0, 3.7, 0.1, 1.05, 0.9, 2.1, "tan")
	k:ball(0, 3.95, -1.3, 1.5, 1.3, 1.3, "brown"):ball(0, 3.85, -1.8, 0.85, 0.6, 0.5, "cream"):ball(0, 4, -2.05, 0.3, 0.2, 0.2, "black"):eyes(4.2, -1.85, 0.85, 0.25)
	k:ball(-0.65, 4.45, -1.2, 0.4, 0.4, 0.3, "umber"):ball(0.65, 4.45, -1.2, 0.4, 0.4, 0.3, "umber"):ball(0, 3.35, 2.1, 0.6, 0.4, 1.3, "umber")
	k:on("cell", 0, 4.3, -0.2, { rock("x", 9, 1.5), press("y", 0.5) }, "otter")
	k:cyl(0, 4.5, 0, 0.75, 1.1, "navy"):cyl(0, 4.85, 0, 0.77, 0.4, "orange"):cyl(0, 5.12, 0, 0.3, 0.2, "silver")
	k:on("otter")
	k:pair(function(s: number)
		k:ball(s * 0.55, 4.25, -0.2, 0.4, 0.4, 0.8, "brown", { r = { -30, s * -18, 0 } })
	end)
	k:root()
	k:pair(function(s: number)
		k:box(s * 2, 3.1, 1.3, 0.28, 4.6, 0.28, "steel"):box(s * 2, 4.9, 1.3, 1, 0.16, 0.16, "steel"):cyl(s * 2.35, 5.15, 1.3, 0.26, 0.4, "cyan", { m = "neon", k = true }):cyl(s * 1.65, 5.15, 1.3, 0.26, 0.4, "cyan", { m = "neon", k = true })
	end)
	k:box(0, 5.2, 1.3, 3.2, 0.06, 0.06, "navy", { d = true }):canister(-1.6, 1.6, -1.1, 0.55, 0.9, "mint")
end

-- Toy car plant: saw-tooth roof, chimney, conveyor and a finished car rolling out
function Machines.F22(k: any)
	k:box(0, 1.9, 0.9, 4, 2.5, 2.3, "porcelain"):box(0, 1.1, -0.3, 2.2, 1.1, 0.2, "navy")
	for tooth = -1, 1 do
		k:wedge(tooth * 1.33, 3.6, 0.9, 2.3, 0.9, 1.3, "mint", { r = { 0, 90, 0 } }):box(tooth * 1.33 + 0.66, 3.55, 0.9, 0.08, 0.6, 1.9, "sky", { d = true })
	end
	k:cyl(1.45, 4.6, 1.5, 0.65, 2.1, "danger"):cyl(1.45, 5.2, 1.5, 0.7, 0.25, "white"):cyl(1.45, 5.65, 1.5, 0.7, 0.2, "navy")
	k:on("puff", 1.45, 5.7, 1.5, { bob(0.1, 1) }):ball(1.45, 5.85, 1.5, 0.45, 0.28, 0.45, "silver", { t = 0.2 })
	k:root():box(0, 0.75, -1.2, 1.9, 0.3, 2.3, "slate")
	for roller = 0, 3 do
		k:cyl(0, 0.92, -0.4 - roller * 0.5, 0.22, 1.7, "steel", { r = { 0, 0, 90 }, d = true })
	end
	k:on("car", 0, 1.1, -0.9, { press("z", -0.9), bob(0.03, 0.4) })
	k:box(0, 1.3, -0.95, 1.05, 0.4, 1.7, "blue"):box(0, 1.65, -0.85, 0.9, 0.4, 0.9, "sky"):box(0, 1.88, -0.85, 0.94, 0.1, 0.8, "blue")
	k:pair(function(s: number)
		k:cyl(s * 0.52, 1.12, -1.45, 0.42, 0.18, "black", { r = { 0, 0, 90 } }):cyl(s * 0.52, 1.12, -0.45, 0.42, 0.18, "black", { r = { 0, 0, 90 } }):ball(s * 0.32, 1.32, -1.82, 0.22, 0.2, 0.12, "yellow", { k = true, d = true })
	end)
	k:on("crane", -1.6, 3.1, -0.4, { rock("y", 16, 2), kick("x", 26) })
	k:box(-1.6, 2.6, -0.5, 0.35, 1.5, 0.35, "orange"):box(-1.25, 3.3, -0.95, 0.3, 0.3, 1.4, "orange", { r = { 0, -28, 0 } }):box(-0.95, 2.95, -1.55, 0.5, 0.5, 0.3, "navy", { r = { 0, -28, 0 } })
	k:root():ring(0, 2.75, -0.32, 1, 0.2, "navy", { r = { 90, 0, 0 } }, 10):canister(1.85, 1.2, -1, 0.65, 1.2, "mint")
end

-- Volcano furnace: black cone, lava falls and a ladle crane
function Machines.F35(k: any)
	k:cyl(0, 1, 0.2, 4.3, 0.9, "basalt"):cyl(0, 1.8, 0.2, 3.6, 0.8, "rock"):cyl(0, 2.55, 0.2, 2.9, 0.8, "basalt"):cyl(0, 3.25, 0.2, 2.2, 0.7, "rock"):cyl(0, 3.55, 0.2, 1.7, 0.24, "lava", { m = "neon" })
	k:box(0, 3, -0.95, 0.7, 1, 0.3, "lava", { r = { -16, 0, 0 }, m = "neon" }):box(0, 2.1, -1.5, 0.85, 1, 0.3, "amber", { r = { -18, 0, 0 }, m = "neon" }):box(0, 1.2, -1.95, 1.05, 1, 0.3, "lava", { r = { -16, 0, 0 }, m = "neon" })
	k:box(1.25, 2.4, -0.5, 0.35, 1.3, 0.3, "amber", { r = { -22, -60, 0 }, m = "neon", d = true })
	k:on("bombs", 0, 4, 0.2, { bob(0.3, 1.1), press("y", 0.8) })
	k:ball(-0.35, 4.2, 0.1, 0.65, 0.6, 0.6, "lava", { m = "neon" }):ball(0.4, 4.7, 0.35, 0.5, 0.5, 0.5, "basalt"):ball(0, 5, 0, 0.35, 0.35, 0.35, "amber", { m = "neon", d = true })
	k:on("smoke", 0, 5.2, 0.2, { spin("y", 30), bob(0.1, 2.3) }):ball(0.45, 5.4, 0.5, 0.95, 0.65, 0.9, "iron", { t = 0.15 }):ball(-0.4, 5.55, 0.1, 0.75, 0.55, 0.7, "stone", { t = 0.2 })
	k:root():box(-2, 2.5, 1, 0.35, 4, 0.35, "orange"):box(-1.25, 4.5, 0.8, 1.9, 0.3, 0.3, "orange", { r = { 0, 14, 0 } })
	k:on("ladle", -0.45, 4.4, 0.6, { rock("z", 10, 1.9), kick("z", -30) }):box(-0.45, 4.05, 0.6, 0.06, 0.7, 0.06, "navy", { d = true })
	k:root():canister(1.9, 1.35, 1.3, 0.75, 1.4, "mint"):box(-1.7, 0.95, -1.6, 0.8, 0.6, 0.7, "navy"):box(-1.7, 1.25, -1.6, 0.6, 0.1, 0.5, "lava", { m = "neon" })
end

-- Laboratory: round flask under a dome, test tubes and a bubbling coil
function Machines.F37(k: any)
	k:box(0, 1, 0.3, 3.9, 0.9, 2.7, "porcelain"):box(0, 1.5, 0.3, 4.1, 0.16, 2.9, "mint"):box(0, 1, -1.08, 3, 0.5, 0.1, "slate", { d = true })
	k:ball(-0.5, 2.9, 0.4, 2.5, 2.5, 2.5, "sky", { m = "glass", t = 0.55 }):ball(-0.5, 2.7, 0.4, 2.1, 1.9, 2.1, "violet"):cyl(-0.5, 4.45, 0.4, 0.8, 1.1, "sky", { m = "glass", t = 0.5 }):cyl(-0.5, 5.05, 0.4, 1.1, 0.2, "white")
	k:on("bubbles", -0.5, 3.1, 0.4, { bob(0.35, 1.2), spin("y", 50), press("y", 1.2) })
	k:ball(-0.2, 3.4, 0.2, 0.4, 0.4, 0.4, "magenta", { m = "neon", k = true }):ball(-0.85, 3.1, 0.6, 0.3, 0.3, 0.3, "pink", { m = "neon", k = true }):ball(-0.5, 4.2, 0.4, 0.26, 0.26, 0.26, "pink", { m = "neon", k = true })
	k:root():cyl(0.35, 4.9, 0.4, 0.3, 1.7, "steel", { r = { 0, 0, 90 } }):cyl(1.25, 4, 0.4, 0.3, 1.9, "steel")
	k:around(3, 0, function(_: number, _: number, _: number, index: number)
		k:cyl(1.25, 2.9 + index * 0.35, 0.4, 0.95, 0.16, "copper", { m = "metal" })
	end)
	k:box(1.1, 1.95, -0.7, 1.9, 0.16, 0.6, "wood"):box(1.1, 2.5, -0.7, 1.9, 0.12, 0.5, "wood", { d = true })
	for index, color in { "lime", "cyan", "danger" } do
		k:cyl(0.45 + index * 0.55 - 0.45, 2.35, -0.7, 0.32, 1.1, color, { m = "glass", t = 0.1, k = true })
	end
	k:on("scope", -1.5, 1.6, -0.8, { rock("x", 7, 2.1), kick("x", 18) }):box(-1.5, 1.75, -0.65, 0.8, 0.18, 0.7, "navy"):cyl(-1.5, 2.35, -0.75, 0.34, 1.2, "navy", { r = { 24, 0, 0 } }):cyl(-1.5, 2.9, -0.48, 0.44, 0.3, "orange", { r = { 24, 0, 0 } })
	k:root():canister(1.75, 2.2, 1.3, 0.65, 1.2, "mint"):cyl(0, 1.05, -1.5, 0.7, 0.7, "danger", { m = "glass", t = 0.2 })
end

-- Supercar mould: a low red car between two halves of a die
function Machines.F40(k: any)
	k:box(0, 0.95, 0.2, 3.5, 0.7, 4.5, "slate"):box(0, 1.34, 0.2, 2.8, 0.1, 4, "orange", { m = "neon" })
	k:on("car", 0, 1.9, 0, { bob(0.05, 1.3) })
	k:box(0, 1.95, 0.2, 2.1, 0.5, 3.9, "red"):wedge(0, 2.4, -1, 1.9, 0.42, 1.7, "red"):box(0, 2.55, 0.5, 1.7, 0.65, 1.3, "navy"):wedge(0, 2.55, 1.55, 1.7, 0.65, 0.9, "red", { r = { 0, 180, 0 } })
	k:box(0, 2.95, 1.9, 2.3, 0.1, 0.5, "black"):box(-0.8, 2.7, 1.9, 0.1, 0.5, 0.3, "black", { d = true }):box(0.8, 2.7, 1.9, 0.1, 0.5, 0.3, "black", { d = true })
	k:pair(function(s: number)
		for _, z in { -1, 1.35 } do
			k:cyl(s * 1.05, 1.75, z, 0.85, 0.34, "black", { r = { 0, 0, 90 } }):cyl(s * 1.2, 1.75, z, 0.5, 0.1, "silver", { r = { 0, 0, 90 }, d = true })
		end
		k:box(s * 0.7, 2.05, -1.78, 0.5, 0.16, 0.1, "white", { m = "neon", k = true }):box(s * 0.35, 2.64, -0.6, 0.18, 0.04, 1.5, "white", { r = { -14, 0, 0 }, d = true })
	end)
	k:on("die", 0, 4, 0.3, { bob(0.12, 1.3), press("y", -1.1) })
	k:box(0, 4.6, 0.3, 3.3, 0.8, 3.6, "steel"):box(0, 4.1, 0.3, 2.6, 0.3, 3, "iron"):box(0, 5.05, 0.3, 1.6, 0.25, 1.6, "navy")
	k:root()
	k:pair(function(s: number)
		for _, z in { -1.1, 1.7 } do
			k:cyl(s * 2, 3.1, z, 0.34, 4.8, "brass", { m = "metal" })
		end
	end)
	k:canister(0, 5.4, 0.3, 0.8, 0.5, "mint", { r = { 0, 0, 90 } })
end

-- Comet locomotive with a burning blue tail on a curved rail
function Machines.F42(k: any)
	k:ring(0, 0.85, 0.2, 4.4, 0.2, "slate", nil, 12)
	k:on("train", 0, 2, 0, { bob(0.1, 1.1), rock("x", 2, 2.2) })
	k:cyl(0, 2.45, -0.5, 1.7, 2.4, "ink", { r = { 90, 0, 0 } }):cyl(0, 2.45, -1.75, 1.85, 0.3, "brass", { r = { 90, 0, 0 }, m = "metal" }):ball(0, 2.45, -1.95, 1, 1, 0.5, "yellow", { m = "neon", k = true })
	k:box(0, 2.95, 1.15, 1.9, 2.1, 1.3, "deep"):box(0, 4.1, 1.15, 2.2, 0.25, 1.7, "orange"):box(0, 3.3, 0.46, 1.2, 0.7, 0.1, "cyan", { k = true })
	k:wedge(0, 1.55, -1.95, 1.9, 0.7, 0.7, "orange"):box(0, 1.5, 0, 1.6, 0.35, 3.4, "navy")
	k:cyl(0, 3.6, -1.1, 0.6, 0.9, "brass"):cyl(0, 4.1, -1.1, 0.95, 0.3, "orange"):cyl(0, 3.35, -0.1, 0.5, 0.4, "brass", { d = true })
	k:pair(function(s: number)
		for index, z in { -1.2, -0.1, 1 } do
			k:on("wheel" .. s .. index, s * 0.95, 1.35, z, { spin("x", 200) }, "train")
			k:cyl(s * 0.95, 1.35, z, 0.95, 0.24, "danger", { r = { 0, 0, 90 } }):box(s * 1.08, 1.35, z, 0.1, 0.85, 0.16, "ivory", { d = true })
		end
		k:on("train")
	end)
	k:on("star", 0, 4.7, -1.1, { spin("y", 90), bob(0.14, 1), press("y", 0.5) }, "train"):crystal(0, 4.9, -1.1, 0.8, 1, "cyan", { m = "neon", k = true })
	k:on("tail", 0, 2.6, 1.8, { rock("y", 8, 0.7), rock("x", 5, 0.5) }, "train")
	k:ball(0, 2.7, 2.05, 1.5, 1.5, 0.9, "cyan", { t = 0.1 }):cone(-0.45, 2.95, 2.3, 0.7, 0.9, "sky", { r = { 90, 0, 0 } }, 2):cone(0.45, 2.55, 2.3, 0.7, 0.9, "violet", { r = { 90, 0, 0 } }, 2)
	k:root():canister(1.9, 1.3, -1, 0.6, 1.1, "mint")
end

-- Reactor: containment drum with glowing rods, two cooling towers and a warning ring
function Machines.F46(k: any)
	k:box(0, 0.95, 0.2, 4.2, 0.7, 3.8, "iron")
	k:cyl(0, 2.6, -0.2, 2.5, 2.7, "porcelain"):cyl(0, 2.6, -0.2, 2.62, 1.5, "sky", { m = "glass", t = 0.55 }):cyl(0, 4.1, -0.2, 2.8, 0.4, "orange"):ball(0, 4.3, -0.2, 2.3, 1.3, 2.3, "porcelain")
	k:on("rods", 0, 2.7, -0.2, { spin("y", 35), press("y", 1.3) })
	k:around(4, 1.36, function(x: number, z: number, _: number, index: number)
		k:cyl(x, 2.6, z - 0.2, 0.34, 1.7, if index % 2 == 0 then "lime" else "cyan", { m = "neon", k = true })
	end, 20)
	k:root()
	k:pair(function(s: number)
		k:cyl(s * 1.5, 2, 1.5, 1.3, 1.5, "silver"):cyl(s * 1.5, 3.1, 1.5, 1, 0.9, "white"):cyl(s * 1.5, 3.9, 1.5, 1.2, 0.8, "silver"):cyl(s * 1.5, 4.25, 1.5, 1.24, 0.2, "danger")
		k:on("steam" .. s, s * 1.5, 4.7, 1.5, { bob(0.2, 1.7, 0.25 * s) }):ball(s * 1.5, 4.8, 1.5, 0.95, 0.6, 0.9, "white", { t = 0.25 }):ball(s * 1.3, 5.3, 1.6, 0.65, 0.5, 0.65, "white", { t = 0.35, d = true })
		k:root()
	end)
	k:on("halo", 0, 4.9, -0.2, { spin("y", -60) }):ring(0, 5, -0.2, 2, 0.16, "brass", nil, 8):ball(0, 5, -1.2, 0.34, 0.34, 0.34, "danger", { m = "neon", k = true })
	k:root():box(0, 1.5, -1.9, 1.8, 0.7, 0.5, "navy", { r = { 24, 0, 0 } }):box(-0.45, 1.62, -2.1, 0.4, 0.2, 0.08, "lime", { r = { 24, 0, 0 }, m = "neon", k = true }):box(0.35, 1.62, -2.1, 0.6, 0.2, 0.08, "danger", { r = { 24, 0, 0 }, m = "neon", k = true })
	k:canister(-1.75, 1.75, -1, 0.6, 1, "mint")
end

-- Flowering citadel: three towers, a gate and a giant bloom that opens
function Machines.F51(k: any)
	k:cyl(0, 0.85, 0.2, 4.4, 0.5, "green"):box(0, 1.8, 0.3, 3, 1.6, 2.4, "ivory"):box(0, 1.5, -0.95, 1, 1.2, 0.16, "umber"):cyl(0, 2.05, -0.95, 1, 0.18, "umber", { r = { 90, 0, 0 } })
	k:pair(function(s: number)
		k:cyl(s * 1.6, 2.1, -0.6, 1.1, 2.4, "porcelain"):cyl(s * 1.6, 3.35, -0.6, 1.35, 0.3, "pink"):cone(s * 1.6, 4, -0.6, 1.4, 1.2, "rose", nil, 3)
		k:box(s * 1.6, 2.5, -1.14, 0.3, 0.5, 0.1, "navy", { d = true }):ball(s * 0.95, 1.05, -1.5, 0.5, 0.5, 0.5, if s < 0 then "pink" else "yellow", { d = true })
		k:ball(s * 1.05, 2.5, -0.85, 0.35, 1.4, 0.2, "leaf", { r = { 0, 0, s * 20 }, d = true })
	end)
	k:cyl(0, 3.2, 0.5, 1.7, 1.6, "porcelain"):cyl(0, 4, 0.5, 1.5, 0.3, "leaf")
	k:on("bloom", 0, 4.3, 0.5, { spin("y", 14) })
	k:ball(0, 4.65, 0.5, 0.95, 0.8, 0.95, "yellow")
	k:around(6, 0.55, function(x: number, z: number, degrees: number, index: number)
		k:on("petal" .. index, x, 4.3, z + 0.5, { rock("y", 3, 2), press("y", 0.25) }, "bloom")
		k:ball(x * 2, 4.75, z * 2 + 0.5, 1, 0.3, 1.5, if index % 2 == 0 then "pink" else "rose", { r = { 28, degrees, 0 } })
	end)
	k:on("fall", 0, 4, -1, { bob(0.5, 2.4), spin("y", 40) }):ball(0.9, 3.9, -1, 0.34, 0.1, 0.24, "blush", { r = { 20, 0, 30 }, d = true }):ball(-0.8, 3.4, -1.2, 0.34, 0.1, 0.24, "pink", { r = { -20, 40, 0 }, d = true })
	k:root():canister(0, 1.5, 1.95, 0.8, 1.3, "mint")
end

-- Time device: hourglass between three turning rings and a clock dial
function Machines.F53(k: any)
	k:cyl(0, 0.9, 0, 3, 0.6, "navy"):cyl(0, 1.3, 0, 2.3, 0.3, "brass", { m = "metal" })
	k:on("glass", 0, 3.3, 0, { rock("z", 5, 3), kick("z", 180) })
	k:cyl(0, 1.8, 0, 2, 0.28, "gold"):cyl(0, 4.8, 0, 2, 0.28, "gold")
	k:ball(0, 2.6, 0, 1.6, 1.5, 1.6, "sky", { m = "glass", t = 0.5 }):ball(0, 4, 0, 1.6, 1.5, 1.6, "sky", { m = "glass", t = 0.5 }):cyl(0, 3.3, 0, 0.4, 0.5, "brass")
	k:ball(0, 2.35, 0, 1.25, 0.85, 1.25, "amber", { m = "neon", k = true }):ball(0, 3.95, 0, 0.9, 0.7, 0.9, "amber", { m = "neon", k = true })
	k:around(3, 0.95, function(x: number, z: number)
		k:cyl(x, 3.3, z, 0.14, 2.8, "gold", { d = true })
	end, 30)
	k:on("ringA", 0, 3.3, 0, { spin("y", 45), rock("x", 8, 4) }):ring(0, 3.3, 0, 4.3, 0.22, "violet", { r = { 72, 0, 0 } }, 14)
	k:on("ringB", 0, 3.3, 0, { spin("y", -70), rock("z", 8, 5) }):ring(0, 3.3, 0, 3.6, 0.2, "cyan", { r = { 90, 60, 0 }, m = "neon" }, 12)
	k:root():cyl(0, 1.5, -1.75, 1.5, 0.24, "ivory", { r = { 58, 0, 0 } })
	k:on("hand", 0, 1.6, -1.85, { spin("y", 60) }):box(0, 1.66, -1.9, 0.12, 0.08, 0.95, "danger", { r = { -32, 0, 0 }, k = true })
	k:root():canister(1.7, 1.25, 1.3, 0.65, 1.2, "mint"):on("lever", -1.7, 0.9, 1.1, { rock("x", 7, 2), kick("x", 50) }):cyl(-1.7, 1.6, 1.1, 0.18, 1.5, "steel"):ball(-1.7, 2.45, 1.1, 0.5, 0.5, 0.5, "orange")
end

return Machines
