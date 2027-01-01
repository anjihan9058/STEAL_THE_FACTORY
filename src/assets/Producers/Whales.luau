--!strict
-- Family W, full size. The two whales share nothing but the family: different tails, foreheads and motion.

local Kit = require(script.Parent.Parent.Kit)
local bob, spin, rock, press, kick = Kit.bob, Kit.spin, Kit.rock, Kit.press, Kit.kick

local Whales: { [string]: (k: any) -> () } = {}

-- Space whale: ink forehead, three brass cargo hoops, five hanging stars and a constellation tail
function Whales.F57(k: any)
	k:on("body", 0, 3, 0, { bob(0.28, 4), rock("x", 2.5, 4) })
	k:ball(0, 3.2, -3, 6.6, 5.2, 8.4, "indigo"):ball(0, 3, 1, 5.6, 4.4, 9.4, "ink"):ball(0, 2.3, -1.9, 5.7, 3.6, 8.8, "ivory"):ball(0, 4.1, -5.2, 4.6, 3.2, 3.6, "indigo")
	for groove = -2, 2 do
		k:box(groove * 0.8, 1.05 + math.abs(groove) * 0.28, -3.4, 0.14, 0.14, 4.6, "sand", { r = { 6, 0, 0 }, d = true })
	end
	k:pair(function(s: number)
		k:ball(s * 2.95, 3.1, -4.5, 0.5, 0.8, 0.8, "navy", { k = true }):ball(s * 3.16, 3.35, -4.65, 0.2, 0.28, 0.28, "white", { k = true }):ball(s * 2.95, 2.45, -4.9, 0.4, 0.35, 0.8, "pink", { d = true })
		k:on("fin" .. s, s * 2.7, 2.2, -1.6, { rock("z", s * 14, 4, 0.15), kick("z", s * -16) }, "body")
		k:ball(s * 4.2, 1.8, -1.2, 3.6, 0.5, 1.9, "indigo", { r = { 0, s * -24, s * -14 } }):ball(s * 4.3, 1.62, -1.15, 2.8, 0.34, 1.3, "cyan", { r = { 0, s * -24, s * -14 } })
		k:on("body")
	end)
	for index, z in { -1.9, 0.5, 2.7 } do
		local width = 6.5 - index * 0.62
		k:cyl(0, 3.1 - index * 0.04, z, width, 0.42, "brass", { r = { 90, 0, 0 }, m = "metal" }):box(0, 3.1 + width / 2, z, 0.8, 0.55, 0.8, "orange")
	end
	for index, at in { { -1.2, -3.6 }, { 1.2, -2.6 }, { -1, -0.8 }, { 1, 0.9 }, { 0, 2.5 } } do
		k:on("star" .. index, at[1], 1, at[2], { rock("x", 12, 2, index * 0.2), rock("z", 9, 2.7, index * 0.3) }, "body")
		k:cyl(at[1], 0.75, at[2], 0.08, 0.9, "brass", { d = true }):crystal(at[1], 0.1, at[2], 0.9, 1.1, "yellow", { m = "neon", k = true })
	end
	k:on("tail1", 0, 3.1, 5, { rock("y", 9, 4), rock("x", 5, 4, 0.2) }, "body"):cyl(0, 3.1, 5.9, 2, 2, "ink", { r = { 90, 0, 0 } }):ball(0.5, 3.4, 5.6, 0.34, 0.34, 0.34, "cyan", { m = "neon", k = true })
	k:on("tail2", 0, 3.1, 6.8, { rock("y", 13, 4, 0.12) }, "tail1"):cyl(0, 3.15, 7.3, 1.2, 1.4, "indigo", { r = { 90, 0, 0 } })
	local nodes = { { -3.1, 3.9, 9.2 }, { -1.5, 3.3, 8.5 }, { 0, 3.15, 8 }, { 1.2, 3.7, 8.7 }, { 2.3, 3.4, 9.4 }, { 3.4, 4.6, 9 } }
	for index, at in nodes do
		k:ball(at[1], at[2], at[3], 0.6, 0.6, 0.6, if index % 2 == 0 then "cyan" else "yellow", { m = "neon", k = true })
		local other = nodes[index + 1]
		if other then
			local from, to = Vector3.new(at[1], at[2], at[3]), Vector3.new(other[1], other[2], other[3])
			local middle = (from + to) / 2
			local delta = to - from
			local yaw = math.deg(math.atan2(-delta.X, -delta.Z))
			local pitch = math.deg(math.asin(delta.Y / delta.Magnitude))
			k:box(middle.X, middle.Y, middle.Z, 0.3, 0.3, delta.Magnitude, "violet", { r = { pitch, yaw, 0 } })
		end
	end
	k:on("spout", 0, 5.9, -3.6, { press("y", 1.6), rock("z", 6, 1.2) }, "body"):cyl(0, 5.75, -3.6, 0.7, 0.3, "navy"):cone(0, 6.3, -3.6, 0.7, 0.9, "sky", { r = { 180, 0, 0 } }, 2):crystal(0, 7, -3.6, 0.6, 0.7, "yellow", { m = "neon", k = true })
	k:on("body"):canister(1.5, 5.4, -0.7, 1, 1.9, "mint", { r = { 90, 0, 0 } })
end

-- Time-eating whale: an hourglass in the forehead, two pendulums instead of a tail, stars flowing into its mouth
function Whales.F60(k: any)
	k:on("body", 0, 3.6, 0, { bob(0.34, 5), rock("z", 2.5, 5) })
	k:ball(0, 3.8, -2.4, 7.6, 6, 9.4, "purple"):ball(0, 3.6, 2.4, 6, 4.8, 9.6, "ink"):ball(0, 2.5, -1.4, 6.4, 3.6, 9, "silver")
	k:on("jaw", 0, 2.4, -3.2, { rock("x", 6, 2.5), kick("x", -14) }, "body"):ball(0, 1.5, -4.8, 5.6, 1.7, 5.4, "silver"):ball(0, 2.05, -5, 4.6, 0.8, 4.6, "black", { k = true })
	k:on("body"):ball(0, 2.9, -5.8, 4.8, 1.3, 2.9, "purple")
	k:on("stars", 0, 2.4, -7.6, { spin("z", 60), press("z", 2.4) }, "body"):crystal(1.3, 2.4, -8.1, 0.55, 0.7, "yellow", { m = "neon", k = true }):crystal(-1.1, 3, -7.6, 0.45, 0.6, "cyan", { m = "neon", k = true }):crystal(0.2, 1.3, -8.7, 0.4, 0.5, "white", { m = "neon", k = true })
	k:on("glass", 0, 6.4, -4.2, { rock("z", 8, 5), kick("z", 180) }, "body")
	k:cyl(0, 5.3, -4.2, 2, 0.3, "gold", { m = "metal" }):cyl(0, 8.1, -4.2, 2, 0.3, "gold", { m = "metal" }):ball(0, 6, -4.2, 1.6, 1.35, 1.6, "sky", { m = "glass", t = 0.45 }):ball(0, 7.4, -4.2, 1.6, 1.35, 1.6, "sky", { m = "glass", t = 0.45 }):ball(0, 5.85, -4.2, 1.15, 0.8, 1.15, "amber", { m = "neon", k = true }):ball(0, 7.3, -4.2, 0.8, 0.6, 0.8, "amber", { m = "neon", k = true })
	k:pair(function(s: number)
		k:cyl(s * 3.5, 4, -4, 1.5, 0.35, "gold", { r = { 0, s * 24, 90 }, m = "metal" }):ball(s * 3.62, 4, -4.05, 0.4, 1, 1, "navy", { k = true }):box(s * 3.84, 4.1, -4.1, 0.08, 0.5, 0.12, "amber", { r = { 0, 0, 0 }, m = "neon", k = true })
		k:on("fin" .. s, s * 3, 2.7, -0.6, { rock("z", s * 12, 5, 0.2) }, "body")
		k:ball(s * 4.9, 2.2, 0, 4, 0.55, 2.2, "purple", { r = { 0, s * -30, s * -16 } }):cyl(s * 5.4, 2.25, 0.2, 1.3, 0.3, "gold", { r = { 0, 0, s * -16 }, m = "metal" })
		k:on("swing" .. s, s * 1, 4.3, 6.4, { rock("y", s * 20, 2.5), rock("x", 12, 2.5, 0.25) }, "body")
		k:box(s * 1.6, 4.1, 8, 0.4, 0.4, 3.6, "gold", { r = { 0, s * 20, 0 }, m = "metal" }):cyl(s * 2.2, 4, 9.6, 1.9, 0.4, "gold", { r = { 90, s * 20, 0 }, m = "metal" }):cyl(s * 2.2, 4, 9.48, 1.1, 0.5, "violet", { r = { 90, s * 20, 0 }, m = "neon", k = true })
		k:on("body")
	end)
	for plate = 0, 3 do
		k:on("dial" .. plate, 0, 5.9, -0.8 + plate * 1.9, { spin("y", if plate % 2 == 0 then 40 else -40) }, "body")
		k:cyl(0, 6.3 - plate * 0.32, -0.8 + plate * 1.9, 1.7 - plate * 0.2, 0.3, if plate % 2 == 0 then "brass" else "violet", { m = "metal" }):box(0, 6.3 - plate * 0.32, -0.8 + plate * 1.9, 2 - plate * 0.2, 0.26, 0.4, "brass"):box(0, 6.3 - plate * 0.32, -0.8 + plate * 1.9, 0.4, 0.26, 2 - plate * 0.2, "brass", { d = true })
	end
	k:on("body"):canister(-1.9, 5.5, 1, 1, 2, "mint", { r = { 90, 0, 0 } })
end

return Whales
