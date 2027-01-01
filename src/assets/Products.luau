--!strict
-- What each producer sells. Every product is its own little object, about one stud across.


local Products: { [string]: (k: any) -> () } = {
	F01 = function(k: any)
		k:ball(0, 0, 0, 0.75, 0.95, 0.75, "ivory"):ball(0.12, 0.15, -0.3, 0.16, 0.2, 0.1, "tan")
	end,
	F02 = function(k: any)
		k:box(0, -0.15, 0, 1.3, 0.28, 0.4, "wood"):box(0, 0.14, 0.05, 1.3, 0.28, 0.4, "tan"):box(0, 0, 0, 0.14, 0.64, 0.5, "orange")
	end,
	F03 = function(k: any)
		k:box(0, 0, 0, 0.6, 0.5, 0.55, "stone", { r = { 20, 30, 10 } }):box(0.42, -0.1, 0.1, 0.36, 0.3, 0.36, "iron", { r = { 0, 50, 24 } }):box(-0.36, -0.12, 0.2, 0.34, 0.28, 0.3, "rock", { r = { 30, 0, 0 } })
	end,
	F04 = function(k: any)
		k:cyl(0, 0, 0, 0.72, 0.8, "amber", { m = "glass", t = 0.1 }):cyl(0, 0.48, 0, 0.78, 0.2, "umber"):box(0, 0, -0.36, 0.4, 0.34, 0.04, "white")
	end,
	F05 = function(k: any)
		k:ball(0, 0, 0, 0.75, 0.7, 0.7, "white"):ball(0.35, 0.08, 0, 0.5, 0.5, 0.5, "white"):ball(-0.35, 0.05, 0, 0.5, 0.5, 0.5, "silver")
	end,
	F06 = function(k: any)
		k:cyl(0, 0, 0, 0.66, 0.85, "silver"):cyl(0, 0, 0, 0.7, 0.5, "green"):ball(0, 0, -0.35, 0.24, 0.34, 0.08, "cream")
	end,
	F07 = function(k: any)
		k:cyl(0, -0.2, 0, 0.8, 0.4, "tan"):cyl(0, 0.1, 0, 0.86, 0.26, "pink"):ball(0, 0.36, 0, 0.26, 0.26, 0.26, "crimson")
	end,
	F08 = function(k: any)
		k:ball(0, 0, 0, 0.95, 0.95, 0.95, "sky", { m = "glass", t = 0.45 }):ball(-0.2, 0.22, -0.3, 0.2, 0.2, 0.1, "white", { k = true })
	end,
	F09 = function(k: any)
		k:ball(0, -0.05, 0, 0.85, 0.85, 0.7, "cream"):cyl(0, 0.44, 0, 0.4, 0.22, "ivory"):box(0, 0, -0.36, 0.3, 0.34, 0.04, "amber")
	end,
	F10 = function(k: any)
		k:cyl(0, 0, 0, 0.56, 0.95, "danger"):cyl(0, 0.5, 0, 0.48, 0.08, "silver"):box(0, 0, -0.28, 0.24, 0.7, 0.04, "white", { r = { 0, 0, 24 } })
	end,
	F11 = function(k: any)
		k:box(0, -0.1, 0, 1.05, 0.1, 0.8, "copper", { m = "metal" }):box(0.06, 0.04, 0.03, 1.05, 0.1, 0.8, "bronze", { m = "metal" }):box(0.02, 0.18, 0, 1.05, 0.1, 0.8, "copper", { m = "metal" })
	end,
	F12 = function(k: any)
		k:cyl(0, -0.25, 0, 0.9, 0.2, "tan"):cyl(0, -0.08, 0, 1, 0.1, "lime"):cyl(0, 0.05, 0, 0.9, 0.16, "umber"):ball(0, 0.2, 0, 0.95, 0.55, 0.95, "tan")
	end,
	F13 = function(k: any)
		k:cyl(0, 0, 0, 0.6, 0.8, "lime", { m = "glass", t = 0.1 }):cyl(0.1, 0.55, 0, 0.1, 0.6, "danger", { r = { 0, 0, -16 } }):cyl(0.28, 0.4, 0, 0.44, 0.1, "amber", { r = { 90, 0, 0 } })
	end,
	F14 = function(k: any)
		k:box(0, 0, 0, 0.95, 0.7, 0.75, "tan"):box(0, 0.01, 0, 0.16, 0.74, 0.79, "danger"):box(0, 0.01, 0, 0.99, 0.74, 0.16, "danger"):ball(0, 0.42, 0, 0.34, 0.2, 0.2, "crimson")
	end,
	F15 = function(k: any)
		k:ball(0, 0, 0, 0.6, 0.5, 0.5, "magenta"):wedge(-0.45, 0, 0, 0.3, 0.45, 0.35, "pink", { r = { 0, 90, 0 } }):wedge(0.45, 0, 0, 0.3, 0.45, 0.35, "pink", { r = { 0, -90, 0 } })
	end,
	F16 = function(k: any)
		k:ball(0, 0, 0, 0.7, 0.7, 0.7, "cyan", { m = "neon", k = true }):ring(0, 0, 0, 0.95, 0.1, "magenta", { r = { 24, 0, 0 } }, 8)
	end,
	F17 = function(k: any)
		k:cyl(0, 0, 0, 0.8, 0.26, "brass", { m = "metal" }):box(0, 0, 0, 1.08, 0.24, 0.24, "brass", { m = "metal" }):box(0, 0, 0, 0.24, 0.24, 1.08, "brass", { m = "metal" }):cyl(0, 0, 0, 0.34, 0.32, "navy")
	end,
	F18 = function(k: any)
		k:wedge(-0.26, 0, 0, 0.08, 0.5, 1.1, "white", { r = { 0, 0, 74 } }):wedge(0.26, 0, 0, 0.08, 0.5, 1.1, "white", { r = { 0, 0, -74 } }):wedge(0, -0.1, 0, 0.06, 0.32, 1.1, "sky", { r = { 0, 0, 180 } })
	end,
	F19 = function(k: any)
		k:cyl(0, -0.02, 0, 0.5, 0.95, "navy"):cyl(0, 0.3, 0, 0.53, 0.34, "orange"):cyl(0, 0.52, 0, 0.2, 0.14, "silver")
	end,
	F20 = function(k: any)
		k:box(0, 0, 0, 0.9, 0.04, 0.9, "gold", { r = { 12, 20, 0 }, m = "metal" }):box(0.1, 0.16, 0.05, 0.75, 0.04, 0.75, "brass", { r = { -10, 50, 8 }, m = "metal" })
	end,
	F21 = function(k: any)
		k:crystal(0, 0, 0, 0.75, 1.05, "sky", { m = "glass" }):crystal(0.38, -0.2, 0.1, 0.4, 0.55, "cyan", { r = { 0, 0, -24 }, m = "glass" })
	end,
	F22 = function(k: any)
		k:box(0, 0, 0, 0.5, 0.24, 1, "blue"):box(0, 0.2, 0.05, 0.42, 0.22, 0.5, "sky"):cyl(0, -0.14, -0.32, 0.26, 0.56, "black", { r = { 0, 0, 90 } }):cyl(0, -0.14, 0.32, 0.26, 0.56, "black", { r = { 0, 0, 90 } })
	end,
	F23 = function(k: any)
		k:cyl(0, 0, 0, 0.9, 0.28, "silver"):cyl(0, 0.05, 0, 0.7, 0.28, "yellow", { m = "neon", k = true }):box(0, 0.22, 0, 0.4, 0.06, 0.12, "navy")
	end,
	F24 = function(k: any)
		k:ball(0, -0.1, 0, 0.6, 0.65, 0.6, "blue", { m = "glass", t = 0.1 }):cone(0, 0.32, 0, 0.42, 0.45, "sky", { m = "glass", t = 0.1 }, 2)
	end,
	F25 = function(k: any)
		k:ball(0, 0.05, 0, 0.6, 0.6, 0.6, "white", { k = true }):ball(0, -0.2, 0.05, 1, 0.3, 0.8, "pink")
	end,
	F26 = function(k: any)
		k:crystal(0, 0, 0, 0.6, 0.7, "pink"):crystal(0, 0, 0, 0.6, 0.7, "yellow", { r = { 0, 0, 90 } })
	end,
	F27 = function(k: any)
		k:ring(0, 0, 0, 0.7, 0.34, "tan", nil, 8):ring(0, 0.1, 0, 0.7, 0.3, "pink", nil, 8)
	end,
	F28 = function(k: any)
		k:cyl(0, 0, 0, 0.5, 0.95, "cyan"):cyl(0, 0.5, 0, 0.26, 0.2, "orange"):cyl(0, 0, 0, 0.54, 0.16, "white")
	end,
	F29 = function(k: any)
		k:box(0, 0, 0, 1.05, 0.16, 0.75, "steel", { m = "metal" }):box(0, 0.1, 0, 1.05, 0.06, 0.1, "amber", { m = "neon", k = true })
	end,
	F30 = function(k: any)
		k:crystal(0, 0.05, 0, 0.55, 1.2, "violet", { r = { 0, 0, 20 }, m = "glass" }):cyl(-0.18, -0.5, 0, 0.32, 0.3, "orange", { r = { 0, 0, 20 } })
	end,
	F31 = function(k: any)
		k:cyl(0, -0.05, 0, 0.7, 0.7, "steel"):cyl(0, 0.3, 0, 0.62, 0.08, "magenta", { k = true }):box(0.3, 0.05, 0, 0.2, 0.5, 0.2, "magenta", { k = true })
	end,
	F32 = function(k: any)
		k:box(0, -0.05, 0, 0.7, 0.3, 0.6, "iron", { r = { 10, 20, 12 } }):cyl(0.25, 0.2, 0, 0.34, 0.4, "copper", { r = { 60, 0, 20 } }):box(-0.3, 0.2, 0.1, 0.1, 0.6, 0.16, "bronze", { r = { 0, 0, 34 } })
	end,
	F33 = function(k: any)
		k:box(0, 0, 0, 0.7, 0.5, 0.5, "blue"):cyl(0, 0, -0.3, 0.34, 0.16, "cyan", { r = { 90, 0, 0 }, m = "neon", k = true }):cyl(0.45, 0, 0, 0.24, 0.3, "steel", { r = { 0, 0, 90 } })
	end,
	F34 = function(k: any)
		k:box(0, 0, 0, 0.9, 0.2, 0.2, "ivory", { r = { 0, 0, 28 } }):ball(-0.42, -0.24, 0, 0.34, 0.34, 0.3, "ivory"):ball(0.42, 0.24, 0, 0.34, 0.34, 0.3, "ivory")
	end,
	F35 = function(k: any)
		k:ball(0, 0, 0, 0.85, 0.75, 0.8, "basalt"):box(0, 0.05, 0, 0.9, 0.12, 0.3, "lava", { r = { 0, 30, 16 }, m = "neon", k = true }):box(0, 0, 0, 0.3, 0.8, 0.12, "amber", { r = { 0, 50, 10 }, m = "neon", k = true })
	end,
	F36 = function(k: any)
		k:crystal(0, 0, 0, 0.7, 0.8, "danger", { m = "glass" }):ring(0, 0.05, 0, 0.8, 0.12, "gold", nil, 8)
	end,
	F37 = function(k: any)
		k:ball(0, -0.15, 0, 0.75, 0.7, 0.75, "violet", { m = "glass", t = 0.1 }):cyl(0, 0.35, 0, 0.26, 0.5, "sky", { m = "glass", t = 0.2 }):cyl(0, 0.62, 0, 0.3, 0.14, "wood")
	end,
	F38 = function(k: any)
		k:ring(0, 0, 0, 0.9, 0.12, "brass", { m = "metal" }, 9):ring(0, 0.02, 0, 0.5, 0.12, "brass", { m = "metal" }, 7):cyl(0, 0, 0, 0.2, 0.24, "navy")
	end,
	F39 = function(k: any)
		k:crystal(0, 0, 0, 0.5, 1, "ice", { m = "ice" }):crystal(0, 0, 0, 0.5, 1, "frost", { r = { 0, 0, 90 }, m = "ice" })
	end,
	F40 = function(k: any)
		k:box(0, -0.05, 0, 0.55, 0.22, 1.2, "red"):wedge(0, 0.14, -0.1, 0.48, 0.24, 0.6, "red"):box(0, 0.16, 0.38, 0.5, 0.2, 0.36, "navy")
	end,
	F41 = function(k: any)
		k:box(0, -0.05, 0, 0.18, 0.8, 0.18, "pink"):box(0.2, 0.14, 0, 0.16, 0.55, 0.16, "rose", { r = { 0, 0, -42 } }):box(-0.2, 0.06, 0, 0.16, 0.5, 0.16, "rose", { r = { 0, 0, 42 } })
	end,
	F42 = function(k: any)
		k:ball(0, 0, -0.1, 0.65, 0.65, 0.65, "slate"):cone(0, 0, 0.45, 0.55, 0.6, "cyan", { r = { 90, 0, 0 }, m = "neon", k = true }, 2)
	end,
	F43 = function(k: any)
		k:ball(0, 0, 0, 0.8, 1.05, 0.8, "gold", { m = "metal" }):box(0, 0, -0.38, 0.5, 0.1, 0.06, "crimson"):box(0, 0.22, -0.34, 0.3, 0.1, 0.06, "crimson")
	end,
	F44 = function(k: any)
		k:ball(0, 0, 0, 0.5, 0.5, 0.5, "yellow", { m = "neon", k = true }):box(0, 0, 0, 1.1, 0.1, 0.1, "amber", { m = "neon", k = true }):box(0, 0, 0, 0.1, 1.1, 0.1, "amber", { m = "neon", k = true }):box(0, 0, 0, 0.1, 0.1, 1.1, "amber", { m = "neon", k = true })
	end,
	F45 = function(k: any)
		k:ball(0, 0, 0, 0.8, 0.7, 0.75, "moon"):cyl(0.1, 0.2, -0.28, 0.26, 0.1, "sand", { r = { -50, 0, 0 } }):box(0, -0.28, 0, 0.5, 0.2, 0.5, "silver")
	end,
	F46 = function(k: any)
		k:cyl(0, 0, 0, 0.34, 1.1, "lime", { m = "neon", k = true }):cyl(0, 0.55, 0, 0.44, 0.16, "iron"):cyl(0, -0.55, 0, 0.44, 0.16, "iron")
	end,
	F47 = function(k: any)
		k:ball(0, 0, 0, 0.7, 0.7, 0.7, "cyan", { m = "neon", k = true }):box(0, 0, 0, 1, 0.12, 0.12, "yellow", { r = { 0, 20, 34 }, m = "neon", k = true })
	end,
	F48 = function(k: any)
		k:crystal(0, 0, 0, 0.5, 0.95, "yellow", { m = "neon", k = true }):crystal(0, 0, 0, 0.5, 0.95, "yellow", { r = { 0, 0, 60 }, m = "neon", k = true })
	end,
	F49 = function(k: any)
		k:box(0, 0, 0, 1, 0.3, 0.5, "gold", { m = "metal" }):box(0, 0.12, 0, 0.84, 0.16, 0.38, "brass", { m = "metal" })
	end,
	F50 = function(k: any)
		k:cyl(0, -0.35, 0, 0.3, 0.18, "silver"):cyl(0.05, -0.1, 0, 0.55, 0.18, "sky"):cyl(-0.05, 0.15, 0, 0.8, 0.18, "silver"):cyl(0, 0.4, 0, 1, 0.18, "sky")
	end,
	F51 = function(k: any)
		k:ball(0, 0, 0, 0.9, 0.16, 0.55, "pink", { r = { 20, 0, 14 } }):ball(0.1, 0.14, 0.1, 0.7, 0.14, 0.45, "blush", { r = { -14, 50, 0 } })
	end,
	F52 = function(k: any)
		k:box(0, 0, 0, 0.6, 0.55, 0.6, "ink", { r = { 20, 30, 10 } }):crystal(0.1, 0.3, 0, 0.36, 0.6, "lime", { m = "neon", k = true }):crystal(-0.24, 0.1, -0.2, 0.26, 0.45, "violet", { r = { 0, 0, 40 }, m = "neon", k = true })
	end,
	F53 = function(k: any)
		k:cyl(0, 0.48, 0, 0.65, 0.12, "gold"):cyl(0, -0.48, 0, 0.65, 0.12, "gold"):ball(0, 0.22, 0, 0.45, 0.45, 0.45, "sky", { m = "glass", t = 0.2 }):ball(0, -0.22, 0, 0.45, 0.45, 0.45, "amber", { k = true })
	end,
	F54 = function(k: any)
		k:box(0, 0, 0, 0.55, 0.55, 0.55, "purple", { r = { 35, 45, 0 }, m = "neon" }):box(0, 0, 0, 0.85, 0.06, 0.85, "cyan", { r = { 20, 20, 0 } })
	end,
	F55 = function(k: any)
		k:ball(0, 0, 0, 0.36, 1.15, 0.12, "magenta", { r = { 0, 0, 24 } }):box(0, 0, -0.04, 0.06, 1.2, 0.08, "gold", { r = { 0, 0, 24 } }):ball(0.14, 0.34, 0, 0.3, 0.45, 0.14, "cyan", { r = { 0, 0, 24 }, k = true })
	end,
	F56 = function(k: any)
		k:ball(0, 0, 0, 0.7, 0.7, 0.7, "teal"):ball(0.15, 0.15, -0.2, 0.4, 0.3, 0.36, "lime"):ring(0, 0, 0, 1.1, 0.1, "amber", { r = { 18, 0, 10 } }, 9)
	end,
	F57 = function(k: any)
		k:crystal(0, 0, 0, 0.5, 0.65, "yellow", { m = "neon", k = true }):crystal(0.45, 0.25, 0.1, 0.3, 0.4, "cyan", { m = "neon", k = true }):crystal(-0.4, -0.15, -0.1, 0.34, 0.45, "violet", { m = "neon", k = true })
	end,
	F58 = function(k: any)
		k:ball(0, 0, 0, 0.65, 0.65, 0.65, "black", { k = true }):ring(0, 0, 0, 0.95, 0.1, "violet", { r = { 26, 0, 12 }, m = "neon" }, 9)
	end,
	F59 = function(k: any)
		k:ball(0, -0.05, 0, 0.65, 0.65, 0.65, "ice", { m = "glass", t = 0.1 }):crystal(0, -0.05, 0, 0.34, 0.44, "yellow", { m = "neon", k = true }):ball(0.16, 0.38, 0, 0.4, 0.12, 0.2, "silver", { r = { 0, 0, 26 } })
	end,
	F60 = function(k: any)
		k:crystal(0, 0, 0, 0.6, 1.1, "amber", { m = "glass" }):cyl(0, 0.05, 0, 0.75, 0.1, "gold", { m = "metal" }):box(0, 0.05, -0.36, 0.05, 0.3, 0.05, "navy", { k = true })
	end,
	X01 = function(k: any)
		k:ball(0, 0, 0, 0.6, 0.8, 0.6, "lava", { m = "neon", k = true }):cone(0, 0.5, 0, 0.45, 0.5, "amber", { m = "neon", k = true }, 2)
	end,
	X02 = function(k: any)
		k:box(0, 0, 0, 0.75, 0.75, 0.75, "slate"):ball(0, 0, -0.3, 0.5, 0.5, 0.4, "cyan", { m = "neon", k = true }):box(0, 0.42, 0, 0.3, 0.12, 0.3, "orange")
	end,
	X03 = function(k: any)
		k:cyl(0, 0, 0, 1, 0.08, "purple", { m = "neon" }):ball(0, 0, 0, 0.4, 0.4, 0.4, "white", { m = "neon", k = true }):box(0.3, 0.05, 0.2, 0.4, 0.1, 0.14, "cyan", { r = { 0, 30, 0 }, k = true })
	end,
	X04 = function(k: any)
		k:cyl(0, 0, 0, 0.9, 0.16, "gold", { m = "metal", r = { 70, 0, 0 } }):box(0, 0.02, -0.1, 0.4, 0.3, 0.1, "crimson", { r = { -20, 0, 0 } })
	end,
	X05 = function(k: any)
		k:box(0, 0, 0, 0.5, 0.9, 0.5, "navy"):box(0, 0.1, -0.26, 0.34, 0.5, 0.04, "lime", { m = "neon", k = true }):ball(0, 0.55, 0, 0.35, 0.3, 0.35, "sky", { m = "glass", t = 0.2 })
	end,
	X06 = function(k: any)
		k:ball(0, 0.15, 0, 0.9, 0.5, 0.6, "slate"):box(0, -0.25, 0, 0.16, 0.55, 0.12, "yellow", { r = { 0, 0, -24 }, m = "neon", k = true })
	end,
	X07 = function(k: any)
		k:ring(0, 0, 0, 0.9, 0.16, "gold", { r = { 90, 0, 0 }, m = "metal" }, 9):ball(0, 0, 0, 0.45, 0.45, 0.45, "violet", { m = "neon", k = true }):box(0, 0.14, -0.26, 0.06, 0.34, 0.06, "white", { k = true })
	end,
}

return Products
