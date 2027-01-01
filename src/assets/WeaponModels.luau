--!strict
-- Held models for the foam bat and the twenty special weapons. The grip is at the origin and the front is -Z.

local Kit = require(script.Parent.Kit)
local spin, rock = Kit.spin, Kit.rock

local WeaponModels: { [string]: (k: any) -> () } = {
	W00 = function(k: any)
		k:cyl(0, 0.1, 0, 0.3, 0.9, "navy"):cyl(0, 0.62, 0, 0.55, 0.2, "orange"):cyl(0, 1.7, 0, 0.75, 2, "danger"):ball(0, 2.7, 0, 0.75, 0.6, 0.75, "danger"):cyl(0, 1.35, 0, 0.78, 0.24, "white"):cyl(0, 2.05, 0, 0.78, 0.24, "white")
	end,
	W01 = function(k: any)
		k:box(0, 0, 0, 0.3, 0.9, 0.4, "navy", { r = { -14, 0, 0 } }):cyl(0, 0.55, -0.6, 0.5, 1.8, "orange", { r = { 90, 0, 0 } }):cyl(0, 0.55, -1.5, 0.7, 0.35, "brass", { r = { 90, 0, 0 } }):ball(0, 0.55, -1.7, 0.45, 0.45, 0.45, "wood"):box(0, 0.95, -0.2, 0.2, 0.3, 0.5, "mint")
	end,
	W02 = function(k: any)
		k:box(0, 0, 0.1, 0.34, 0.9, 0.5, "wood", { r = { -18, 0, 0 } })
		k:pair(function(s: number)
			k:cyl(s * 0.28, 0.55, -0.7, 0.45, 2, "blue", { r = { 90, 0, 0 } }):cyl(s * 0.28, 0.55, -1.7, 0.55, 0.3, "yellow", { r = { 90, 0, 0 } }):ball(s * 0.28, 0.55, -1.8, 0.36, 0.36, 0.36, "pink")
		end)
		k:box(0, 0.55, 0.2, 0.9, 0.5, 0.5, "navy")
	end,
	W03 = function(k: any)
		k:cyl(0, 0.9, 0, 0.3, 3, "wood"):cyl(0, 2.6, 0, 1.3, 2, "danger", { r = { 90, 0, 0 } }):cyl(0, 2.6, -1, 1.45, 0.35, "amber", { r = { 90, 0, 0 } }):cyl(0, 2.6, 1, 1.45, 0.35, "amber", { r = { 90, 0, 0 } })
	end,
	W04 = function(k: any)
		k:on("blade", 0, 1, 0, { rock("z", 8, 1.2) }):box(-0.55, 1.1, 0, 1.6, 0.5, 0.18, "green", { r = { 0, 0, 38 } }):box(0.55, 1.1, 0, 1.6, 0.5, 0.18, "green", { r = { 0, 0, -38 } }):box(-1, 0.75, -0.02, 0.35, 0.52, 0.2, "yellow", { r = { 0, 0, 38 } }):box(1, 0.75, -0.02, 0.35, 0.52, 0.2, "yellow", { r = { 0, 0, -38 } })
	end,
	W05 = function(k: any)
		k:box(0, 0, 0.1, 0.32, 0.9, 0.42, "navy", { r = { -14, 0, 0 } }):cyl(0, 0.6, -0.4, 0.7, 1.5, "blue", { r = { 90, 0, 0 } }):cyl(0, 0.6, -1.35, 0.35, 0.6, "silver", { r = { 90, 0, 0 } }):ball(0, 1.25, 0, 0.9, 0.8, 1.2, "sky", { m = "glass", t = 0.2 }):cyl(0, 1.7, 0, 0.3, 0.16, "orange")
	end,
	W06 = function(k: any)
		k:box(0, 0, 0.1, 0.32, 0.9, 0.42, "deep", { r = { -14, 0, 0 } }):box(0, 0.6, -0.4, 0.55, 0.6, 1.5, "ice"):cyl(0, 0.6, -1.3, 0.34, 0.5, "frost", { r = { 90, 0, 0 } }):crystal(0, 0.6, -1.8, 0.5, 0.8, "cyan", { r = { 90, 0, 0 }, m = "ice" }):crystal(0, 1.15, -0.2, 0.34, 0.6, "white", { m = "ice" })
	end,
	W07 = function(k: any)
		k:box(0, 0, 0.1, 0.32, 0.9, 0.42, "navy", { r = { -14, 0, 0 } }):cyl(0, 0.6, -0.3, 0.7, 1.1, "violet", { r = { 90, 0, 0 } })
		k:on("ring", 0, 0.6, -1.2, { spin("z", 160) }):ring(0, 0.6, -1.2, 1.2, 0.16, "cyan", { r = { 90, 0, 0 }, m = "neon" }, 8)
		k:root():ball(0, 0.6, -1.2, 0.5, 0.5, 0.5, "magenta", { m = "neon", k = true })
	end,
	W08 = function(k: any)
		k:cyl(0, 0.1, 0, 0.3, 1, "navy"):cyl(0, 0.9, 0, 0.5, 0.6, "danger")
		k:pair(function(s: number)
			k:box(s * 0.45, 1.25, -0.1, 0.5, 0.5, 0.5, "danger", { r = { 0, 0, s * 34 } }):box(s * 0.62, 1.8, -0.1, 0.42, 0.8, 0.5, "danger"):box(s * 0.62, 2.35, -0.1, 0.44, 0.35, 0.52, "silver")
		end)
		k:box(0, 2.3, -0.1, 0.5, 0.1, 0.1, "cyan", { m = "neon", k = true })
	end,
	W09 = function(k: any)
		k:box(0, 0.25, 0, 0.5, 0.8, 0.5, "yellow", { r = { 0, 0, 16 } }):box(0.16, 0.95, 0, 0.5, 0.9, 0.5, "yellow", { r = { 0, 0, -6 } }):box(0.05, 1.6, 0, 0.42, 0.7, 0.42, "amber", { r = { 0, 0, -30 } }):cyl(-0.15, 1.98, 0, 0.18, 0.3, "umber", { r = { 0, 0, -30 } })
	end,
	W10 = function(k: any)
		k:box(0, 0, 0.1, 0.34, 0.9, 0.42, "navy", { r = { -14, 0, 0 } }):box(0, 0.6, 0, 0.7, 0.7, 0.8, "orange")
		k:cyl(0, 0.6, -0.55, 0.7, 0.12, "steel", { r = { 90, 0, 0 } }):cyl(0, 0.6, -0.8, 0.7, 0.12, "steel", { r = { 90, 0, 0 } }):cyl(0, 0.6, -1.05, 0.7, 0.12, "steel", { r = { 90, 0, 0 } }):cyl(0, 0.6, -1.3, 0.7, 0.12, "steel", { r = { 90, 0, 0 } }):cyl(0, 0.6, -1.5, 1.1, 0.3, "danger", { r = { 90, 0, 0 } })
	end,
	W11 = function(k: any)
		k:cyl(0, 0.3, 0, 0.3, 1.3, "navy"):ball(0, 1.5, 0, 1, 1, 1, "purple", { m = "glass", t = 0.1 })
		k:on("arrows", 0, 1.5, 0, { spin("y", 130) }):box(0.75, 1.5, 0, 0.2, 0.3, 0.9, "cyan", { m = "neon", k = true }):box(-0.75, 1.5, 0, 0.2, 0.3, 0.9, "orange", { m = "neon", k = true }):wedge(0.75, 1.5, -0.6, 0.3, 0.5, 0.4, "cyan", { m = "neon", k = true }):wedge(-0.75, 1.5, 0.6, 0.3, 0.5, 0.4, "orange", { r = { 0, 180, 0 }, m = "neon", k = true })
	end,
	W12 = function(k: any)
		k:cyl(0, 0.2, 0, 0.26, 1, "wood"):cyl(0, 1.1, 0, 0.06, 1.1, "white")
		k:on("balloon", 0, 1.5, 0, { rock("z", 8, 1.6) }):ball(0, 2.3, 0, 1.3, 1.5, 1.3, "danger"):ball(-0.3, 2.65, -0.4, 0.3, 0.4, 0.2, "white", { k = true }):cone(0, 1.5, 0, 0.3, 0.3, "crimson", nil, 2)
	end,
	W13 = function(k: any)
		k:box(0, 0, 0.1, 0.32, 0.9, 0.42, "navy", { r = { -14, 0, 0 } }):cyl(0, 0.6, -0.5, 0.5, 1.6, "porcelain", { r = { 90, 0, 0 } }):ball(0, 1.2, 0.1, 0.95, 0.95, 0.95, "magenta", { k = true }):ball(0, 0.6, -1.4, 0.55, 0.55, 0.4, "lime", { k = true }):ball(0.2, 0.45, -1.1, 0.3, 0.3, 0.3, "yellow", { k = true })
	end,
	W14 = function(k: any)
		k:cyl(0, 0.1, 0, 0.5, 0.9, "navy"):cyl(0, 0.6, 0, 0.8, 0.2, "brass")
		k:on("wind", 0, 0.9, 0, { spin("y", 300) }):cyl(0.05, 1, 0, 0.6, 0.24, "silver"):cyl(-0.06, 1.4, 0, 0.95, 0.24, "sky"):cyl(0.08, 1.8, 0, 1.3, 0.24, "silver"):cyl(0, 2.2, 0, 1.7, 0.24, "sky"):box(0.7, 2.2, 0, 0.5, 0.26, 0.4, "white")
	end,
	W15 = function(k: any)
		k:cyl(0, 0.1, 0, 0.28, 1, "navy"):cyl(0, 1.5, 0, 1.7, 0.4, "gold", { r = { 90, 0, 0 }, m = "metal" }):cyl(0, 1.5, -0.1, 1.35, 0.3, "ivory", { r = { 90, 0, 0 } }):cyl(0, 2.5, 0, 0.3, 0.3, "gold")
		k:on("hand", 0, 1.5, -0.3, { spin("z", -200) }):box(0, 1.75, -0.3, 0.12, 0.55, 0.08, "danger", { k = true })
		k:root():box(0.14, 1.5, -0.28, 0.35, 0.12, 0.08, "navy", { k = true })
	end,
	W16 = function(k: any)
		k:cyl(0, 0.1, 0, 0.3, 1, "indigo"):cyl(0, 0.7, 0, 0.7, 0.24, "orange"):ball(0, 1.6, 0, 0.95, 0.95, 0.95, "black", { k = true })
		k:on("disc", 0, 1.6, 0, { spin("y", 140) }):ring(0, 1.6, 0, 1.6, 0.18, "violet", { r = { 22, 0, 0 }, m = "neon" }, 10)
	end,
	W17 = function(k: any)
		k:box(0, 0.3, 0.1, 0.3, 0.3, 0.7, "navy"):cyl(0, 0.9, -0.4, 2.4, 0.24, "cyan", { r = { 90, 0, 0 }, m = "glass", t = 0.2 }):ring(0, 0.9, -0.4, 2.4, 0.26, "brass", { r = { 90, 0, 0 } }, 12):cyl(0, 0.9, -0.55, 0.7, 0.24, "orange", { r = { 90, 0, 0 } })
	end,
	W18 = function(k: any)
		k:cyl(0, 0.9, 0, 0.3, 1, "white"):ball(0, 1.5, 0, 1.9, 1.2, 1.9, "danger"):ball(-0.45, 1.85, -0.5, 0.5, 0.3, 0.5, "white"):ball(0.5, 1.75, -0.35, 0.4, 0.26, 0.4, "white"):cyl(0, 1.2, 0, 1.6, 0.16, "cream"):box(0, 2.35, 0, 0.3, 0.6, 0.3, "lime", { m = "neon", k = true })
	end,
	W19 = function(k: any)
		k:cyl(0, 0.4, 0, 0.28, 1.6, "brass", { m = "metal" }):box(0.14, 1.75, 0, 0.45, 1, 0.3, "yellow", { r = { 0, 0, -24 }, m = "neon", k = true }):box(0, 1.3, 0, 0.85, 0.24, 0.3, "amber", { m = "neon", k = true }):box(-0.2, 2.3, 0, 0.7, 0.24, 0.3, "amber", { m = "neon", k = true }):ball(0, 0.95, 0, 0.5, 0.5, 0.5, "violet", { m = "neon", k = true })
	end,
	W20 = function(k: any)
		k:box(0, 0, 0.1, 0.34, 0.9, 0.42, "navy", { r = { -14, 0, 0 } }):box(0, 0.65, 0.1, 0.8, 0.8, 0.9, "slate"):cyl(0, 0.65, -0.6, 0.9, 0.5, "orange", { r = { 90, 0, 0 } }):cyl(0, 0.65, -0.95, 1.3, 0.3, "amber", { r = { 90, 0, 0 } }):cyl(0, 0.65, -1.15, 1.7, 0.24, "brass", { r = { 90, 0, 0 } }):cyl(0, 0.65, -1.2, 1.1, 0.24, "cyan", { r = { 90, 0, 0 }, m = "neon", k = true })
	end,
	-- Temporary beam tool for the rescue raid
	TOOL = function(k: any)
		k:box(0, 0, 0.1, 0.34, 0.9, 0.42, "navy", { r = { -14, 0, 0 } }):cyl(0, 0.6, -0.5, 0.55, 1.7, "mint", { r = { 90, 0, 0 } }):cyl(0, 0.6, -1.4, 0.4, 0.4, "cyan", { r = { 90, 0, 0 }, m = "neon", k = true }):box(0, 1, -0.3, 0.24, 0.4, 0.6, "orange")
	end,
}

return WeaponModels
