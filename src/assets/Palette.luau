--!strict
-- Every colour used by a model. Blueprints name colours, so mutations and light levels can restyle them in one place.

local function hex(text: string): Color3
	return Color3.fromRGB(tonumber(string.sub(text, 1, 2), 16) :: number, tonumber(string.sub(text, 3, 4), 16) :: number, tonumber(string.sub(text, 5, 6), 16) :: number)
end

local Palette = {}

Palette.Colors = {
	-- House colours from the art direction
	porcelain = hex("E6F1E8"),
	mint = hex("86D8C2"),
	navy = hex("17283B"),
	slate = hex("36516A"),
	orange = hex("FF983B"),
	brass = hex("FFD36A"),
	cyan = hex("68E9FF"),
	violet = hex("BA91FF"),
	danger = hex("FF566F"),
	-- Materials and creatures
	white = hex("FBFBF6"),
	ivory = hex("F6EBD2"),
	black = hex("10151F"),
	steel = hex("A9B7C4"),
	iron = hex("6B7886"),
	gold = hex("FFC638"),
	copper = hex("CC7A45"),
	bronze = hex("A06A3A"),
	silver = hex("DDE6EE"),
	yellow = hex("FFDD55"),
	amber = hex("FFB02E"),
	honey = hex("F39A1E"),
	red = hex("E8504A"),
	crimson = hex("B8303C"),
	pink = hex("FF9EC0"),
	rose = hex("F06292"),
	blush = hex("FFC9D6"),
	brown = hex("8A5A38"),
	umber = hex("5B3A28"),
	tan = hex("D8A56B"),
	cream = hex("FFE9BF"),
	wood = hex("B57B47"),
	green = hex("6CBF5B"),
	leaf = hex("4C9A4E"),
	forest = hex("2F6B48"),
	lime = hex("B6E35A"),
	teal = hex("2FA7A0"),
	blue = hex("4C8DF0"),
	sky = hex("9AD4FF"),
	deep = hex("2C4F8F"),
	indigo = hex("3B3F86"),
	ink = hex("232A55"),
	purple = hex("7D55C7"),
	magenta = hex("E05BD0"),
	stone = hex("9A9AA0"),
	rock = hex("6A6470"),
	basalt = hex("3A3440"),
	lava = hex("FF6A2B"),
	ice = hex("CDEFFC"),
	frost = hex("8FD3F4"),
	moon = hex("E9E3CF"),
	sand = hex("EBD59A"),
} :: { [string]: Color3 }

-- Seat colours with the shape that goes with each, so colour is never the only signal.
Palette.Seats = {
	{ key = "red", color = hex("EB5757"), shape = "triangle" },
	{ key = "blue", color = hex("4B8DF8"), shape = "diamond" },
	{ key = "green", color = hex("45B86B"), shape = "leaf" },
	{ key = "yellow", color = hex("F2C84B"), shape = "star" },
	{ key = "purple", color = hex("9B6BE8"), shape = "moon" },
	{ key = "orange", color = hex("F2894B"), shape = "bolt" },
	{ key = "pink", color = hex("F27FB2"), shape = "heart" },
	{ key = "white", color = hex("EEF3F7"), shape = "flake" },
}

Palette.Tiers = {
	common = hex("B8C4CC"),
	uncommon = hex("74C98A"),
	rare = hex("5AA9F5"),
	epic = hex("A67BF2"),
	legendary = hex("FFB63D"),
	mythic = hex("FF6F91"),
	secret = hex("5B5BD6"),
	special = hex("3FD9C6"),
} :: { [string]: Color3 }

export type Skin = { light: Color3, mid: Color3, dark: Color3, glow: Color3, material: string?, reflect: number, strength: number, anim: string }

-- Each mutation changes colour, surface and movement.
Palette.Skins = {
	golden = { light = hex("FFE38A"), mid = hex("FFC02E"), dark = hex("B4741A"), glow = hex("FFF3B8"), material = "metal", reflect = 0.25, strength = 0.9, anim = "gleam" },
	diamond = { light = hex("D4F6FF"), mid = hex("A5E6FF"), dark = hex("5AA9D6"), glow = hex("FFFFFF"), material = "glass", reflect = 0.35, strength = 0.85, anim = "glint" },
	lava = { light = hex("FF9A3D"), mid = hex("5A3138"), dark = hex("2A1B22"), glow = hex("FF6A2B"), material = "rock", reflect = 0, strength = 0.88, anim = "ember" },
	ice = { light = hex("DDF6FF"), mid = hex("A9DFF7"), dark = hex("7FB8DA"), glow = hex("D8F8FF"), material = "ice", reflect = 0.15, strength = 0.85, anim = "shiver" },
	rainbow = { light = hex("FFF0C0"), mid = hex("FF8FB0"), dark = hex("7A6BE0"), glow = hex("FFF6C8"), material = nil, reflect = 0.05, strength = 0.75, anim = "rainbow" },
	cosmic = { light = hex("C9B8FF"), mid = hex("4A3D96"), dark = hex("1A1740"), glow = hex("8BF0FF"), material = "metal", reflect = 0.1, strength = 0.9, anim = "drift" },
	glitch = { light = hex("C4FFE4"), mid = hex("3CF0A8"), dark = hex("2A1250"), glow = hex("FF3CC8"), material = "neonedge", reflect = 0, strength = 0.85, anim = "glitch" },
} :: { [string]: Skin }

function Palette.color(name: string): Color3
	local color = Palette.Colors[name]
	if not color then
		error("unknown colour " .. name, 2)
	end
	return color
end

-- Restyles one part colour for a mutation while keeping light, middle and dark areas apart.
function Palette.skinned(color: Color3, skin: Skin?, order: number): Color3
	if not skin then
		return color
	end
	local light = color.R * 0.3 + color.G * 0.59 + color.B * 0.11
	local target: Color3
	if light > 0.72 then
		target = skin.light
	elseif light > 0.34 then
		target = skin.mid
	else
		target = skin.dark
	end
	if skin.anim == "rainbow" and light > 0.34 then
		target = Color3.fromHSV((order * 0.137) % 1, 0.45, 1)
	end
	return color:Lerp(target, skin.strength)
end

return Palette
