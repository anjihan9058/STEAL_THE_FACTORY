--!strict
-- W00 is the foam bat every actor always holds. W01–W20 are the lottery weapons.

local Types = require(script.Parent.Parent.Types)

local Weapons = {}

Weapons.List = {
	{ id = "W00", tier = "bat", nameKo = "폼 배트", nameEn = "Foam Bat", uses = -1, cooldownMs = 750, shape = "cone", range = 6, angle = 100, damage = 20, push = 24, color = { 255, 152, 59 } },
	{ id = "W01", tier = "common", nameKo = "팝건", nameEn = "Pop Gun", uses = 7, cooldownMs = 350, shape = "line", range = 38, damage = 15, push = 8, color = { 255, 211, 106 } },
	{ id = "W02", tier = "common", nameKo = "더블 폼건", nameEn = "Double Foam Gun", uses = 2, cooldownMs = 1_000, shape = "cone", range = 12, angle = 55, damage = 28, push = 42, color = { 255, 152, 59 } },
	{ id = "W03", tier = "common", nameKo = "고무망치", nameEn = "Rubber Mallet", uses = 3, cooldownMs = 1_300, shape = "circle", range = 0, radius = 7, damage = 20, push = 36, windupMs = 350, color = { 235, 87, 87 } },
	{ id = "W04", tier = "common", nameKo = "부메랑", nameEn = "Boomerang", uses = 3, cooldownMs = 1_200, shape = "boomerang", range = 24, damage = 12, push = 0, color = { 76, 187, 110 } },
	{ id = "W05", tier = "common", nameKo = "물대포", nameEn = "Water Cannon", uses = 10, cooldownMs = 180, shape = "line", range = 17, damage = 3, push = 11, color = { 104, 190, 255 } },
	{ id = "W06", tier = "special", nameKo = "얼음총", nameEn = "Freeze Gun", uses = 2, cooldownMs = 2_000, shape = "line", range = 25, damage = 8, push = 0, effect = "freeze", effectMs = 1_200, color = { 170, 232, 255 } },
	{ id = "W07", tier = "special", nameKo = "중력총", nameEn = "Gravity Gun", uses = 2, cooldownMs = 2_000, shape = "line", range = 22, damage = 0, push = 0, effect = "lift", effectMs = 500, color = { 186, 145, 255 } },
	{ id = "W08", tier = "special", nameKo = "자석", nameEn = "Magnet", uses = 2, cooldownMs = 1_500, shape = "cone", range = 24, angle = 35, damage = 0, push = 0, effect = "pull", effectMs = 300, color = { 255, 86, 111 } },
	{ id = "W09", tier = "special", nameKo = "바나나", nameEn = "Banana", uses = 3, cooldownMs = 1_000, shape = "trap", range = 15, radius = 3, damage = 0, push = 0, effect = "trip", effectMs = 700, color = { 255, 224, 90 } },
	{ id = "W10", tier = "special", nameKo = "스프링", nameEn = "Spring Glove", uses = 2, cooldownMs = 1_200, shape = "line", range = 10, damage = 15, push = 52, color = { 240, 120, 180 } },
	{ id = "W11", tier = "special", nameKo = "자리바꿈", nameEn = "Swapper", uses = 1, cooldownMs = 1_000, shape = "line", range = 22, damage = 0, push = 0, effect = "swap", color = { 104, 233, 255 } },
	{ id = "W12", tier = "special", nameKo = "풍선", nameEn = "Balloon", uses = 2, cooldownMs = 2_000, shape = "line", range = 20, damage = 0, push = 0, effect = "float", effectMs = 900, color = { 255, 140, 170 } },
	{ id = "W13", tier = "special", nameKo = "페인트", nameEn = "Paint Lobber", uses = 3, cooldownMs = 1_000, shape = "lob", range = 20, radius = 5, damage = 0, push = 0, effect = "slow", effectMs = 2_000, color = { 150, 220, 90 } },
	{ id = "W14", tier = "ultra", nameKo = "토네이도", nameEn = "Tornado", uses = 1, cooldownMs = 1_000, shape = "circle", range = 0, radius = 12, damage = 0, push = 48, windupMs = 500, color = { 200, 220, 230 } },
	{ id = "W15", tier = "ultra", nameKo = "시계", nameEn = "Stopwatch", uses = 1, cooldownMs = 1_000, shape = "circle", range = 0, radius = 10, damage = 0, push = 0, windupMs = 600, effect = "freeze", effectMs = 1_500, color = { 255, 211, 106 } },
	{ id = "W16", tier = "ultra", nameKo = "블랙홀", nameEn = "Black Hole", uses = 1, cooldownMs = 1_000, shape = "well", range = 20, radius = 9, damage = 0, push = 0, effect = "well", effectMs = 1_000, color = { 70, 40, 110 } },
	{ id = "W17", tier = "ultra", nameKo = "방패", nameEn = "Bubble Shield", uses = 1, cooldownMs = 1_000, shape = "self", range = 0, damage = 0, push = 0, effect = "shield", effectMs = 2_000, color = { 134, 216, 194 } },
	{ id = "W18", tier = "ultra", nameKo = "거대화", nameEn = "Giant Mode", uses = 1, cooldownMs = 1_000, shape = "self", range = 0, damage = 0, push = 0, effect = "giant", effectMs = 5_000, color = { 255, 152, 59 } },
	{ id = "W19", tier = "ultra", nameKo = "번개", nameEn = "Chain Lightning", uses = 1, cooldownMs = 1_000, shape = "circle", range = 0, radius = 14, damage = 20, push = 0, effect = "chain", effectMs = 500, color = { 255, 240, 120 } },
	{ id = "W20", tier = "ultra", nameKo = "충격파", nameEn = "Shockwave", uses = 1, cooldownMs = 1_000, shape = "cone", range = 18, angle = 80, damage = 0, push = 40, effect = "clear", color = { 104, 233, 255 } },
} :: { Types.Weapon }

-- Effects that count as hard control and share the immunity window.
Weapons.Control = { freeze = true, lift = true, pull = true, trip = true, swap = true, float = true, chain = true, well = true } :: { [string]: boolean }

Weapons.PullDistance = 8
Weapons.LiftSpeed = 35
Weapons.FloatHeight = 9
Weapons.SlowFactor = 0.75
Weapons.WellDistance = 7
Weapons.GiantFactor = 1.5
Weapons.ChainTargets = 3
Weapons.TrapLifeMs = 6_000

return Weapons
