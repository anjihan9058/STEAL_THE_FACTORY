--!strict
-- Every appearance option. `via` says how it is unlocked; nothing here changes play.

export type Cosmetic = {
	id: string,
	slot: string, -- rail | railDecor | dock | victory | env | stage | crest | plate | crane | pose | statue | badge | sticker | dust | seller | light | trophy | title
	via: string, -- free | coins | pass | season | stage | rebirth | crown
	nameKo: string,
	nameEn: string,
	price: number?,
	sku: string?,
	step: number?,
	a: { number }, -- main colour
	b: { number }, -- accent colour
}

local list: { Cosmetic } = {}
local function add(id: string, slot: string, via: string, nameKo: string, nameEn: string, a: { number }, b: { number }, extra: { price: number?, sku: string?, step: number? }?)
	local more: { price: number?, sku: string?, step: number? } = extra or {}
	table.insert(list, { id = id, slot = slot, via = via, nameKo = nameKo, nameEn = nameEn, a = a, b = b, price = more.price, sku = more.sku, step = more.step })
end

-- Free defaults
add("rail_classic", "rail", "free", "기본 레일", "Classic Rail", { 104, 233, 255 }, { 255, 211, 106 })
add("dock_classic", "dock", "free", "주황 도착대", "Orange Dock", { 255, 152, 59 }, { 23, 40, 59 })
add("win_confetti", "victory", "free", "색종이", "Confetti", { 134, 216, 194 }, { 255, 211, 106 })
add("env_harbor", "env", "free", "민트 항구", "Mint Harbor", { 230, 241, 232 }, { 134, 216, 194 })
add("crest_none", "crest", "free", "기본 문장", "Plain Crest", { 134, 216, 194 }, { 23, 40, 59 })
add("plate_plain", "plate", "free", "기본 명찰", "Plain Nameplate", { 230, 241, 232 }, { 23, 40, 59 })
add("crane_classic", "crane", "free", "기본 크레인", "Classic Crane", { 230, 241, 232 }, { 255, 152, 59 })
add("pose_wave", "pose", "free", "손 흔들기", "Wave", { 134, 216, 194 }, { 255, 211, 106 })
add("railDecor_none", "railDecor", "free", "장식 없음", "No Decor", { 54, 81, 106 }, { 104, 233, 255 })

-- Passes
add("rail_bubble", "rail", "pass", "비눗방울 레일", "Bubble Rail", { 190, 236, 255 }, { 255, 190, 230 }, { sku = "P01" })
add("rail_stardust", "rail", "pass", "별먼지 레일", "Stardust Rail", { 186, 145, 255 }, { 255, 240, 170 }, { sku = "P01" })
add("rail_pixel", "rail", "pass", "픽셀 레일", "Pixel Rail", { 90, 230, 140 }, { 30, 40, 60 }, { sku = "P01" })
add("dock_gear", "dock", "pass", "톱니 도착대", "Gear Dock", { 196, 140, 70 }, { 90, 66, 40 }, { sku = "P02" })
add("dock_ship", "dock", "pass", "우주선 도착대", "Starship Dock", { 200, 210, 226 }, { 104, 233, 255 }, { sku = "P02" })
add("dock_cloud", "dock", "pass", "구름 도착대", "Cloud Dock", { 250, 250, 255 }, { 190, 220, 245 }, { sku = "P02" })
add("win_whale", "victory", "pass", "고래 꼬리 분수", "Whale Fountain", { 104, 190, 255 }, { 230, 241, 232 }, { sku = "P03" })
add("win_brass", "victory", "pass", "황동 폭죽", "Brass Fireworks", { 255, 200, 90 }, { 200, 130, 50 }, { sku = "P03" })
add("win_paper", "victory", "pass", "종이별", "Paper Stars", { 255, 240, 200 }, { 240, 120, 180 }, { sku = "P03" })
add("env_observatory", "env", "pass", "천문대", "Observatory", { 44, 52, 92 }, { 255, 211, 106 }, { sku = "P05" })
add("crest_foundry", "crest", "pass", "파운드리 문장", "Foundry Crest", { 196, 120, 60 }, { 255, 211, 106 }, { sku = "P06" })
add("plate_copper", "plate", "pass", "동판 명찰", "Copper Nameplate", { 196, 120, 60 }, { 255, 230, 190 }, { sku = "P06" })
add("crane_foundry", "crane", "pass", "파운드리 크레인", "Foundry Crane", { 70, 74, 90 }, { 196, 120, 60 }, { sku = "P06" })
add("pose_salute", "pose", "pass", "경례", "Salute", { 196, 120, 60 }, { 255, 211, 106 }, { sku = "P06" })
add("pose_lever", "pose", "pass", "레버 당기기", "Lever Pull", { 196, 120, 60 }, { 255, 211, 106 }, { sku = "P06" })

-- Coin sinks: 8 environment skins, 12 rail decorations, 10 statue steps
local envs: { { any } } = {
	{ "env_sakura", "벚꽃 정원", "Blossom Garden", { 255, 214, 226 }, { 180, 110, 130 } },
	{ "env_desert", "사막 시장", "Desert Market", { 240, 214, 160 }, { 200, 110, 60 } },
	{ "env_glacier", "빙하 기지", "Glacier Base", { 214, 240, 250 }, { 110, 170, 210 } },
	{ "env_jungle", "정글 온실", "Jungle Glasshouse", { 190, 226, 180 }, { 70, 120, 80 } },
	{ "env_candy", "사탕 공방", "Candy Workshop", { 255, 224, 236 }, { 250, 130, 160 } },
	{ "env_deepsea", "심해 연구실", "Deep Sea Lab", { 60, 110, 150 }, { 104, 233, 255 } },
	{ "env_brass", "황동 작업장", "Brass Workshop", { 214, 180, 120 }, { 120, 84, 50 } },
	{ "env_moonbase", "달 기지", "Moon Base", { 206, 208, 220 }, { 110, 116, 140 } },
}
for _, row in envs do
	add(row[1], "env", "coins", row[2], row[3], row[4], row[5], { price = 2_500_000 })
end
local decors: { { any } } = {
	{ "lantern", "등불", "Lanterns", { 255, 190, 90 }, { 90, 60, 50 } },
	{ "flags", "깃발", "Flags", { 235, 87, 87 }, { 255, 240, 220 } },
	{ "flowers", "꽃길", "Flower Path", { 255, 160, 190 }, { 110, 180, 110 } },
	{ "crystals", "수정", "Crystals", { 150, 220, 255 }, { 186, 145, 255 } },
	{ "gears", "톱니", "Gears", { 200, 150, 80 }, { 110, 80, 50 } },
	{ "mushrooms", "버섯", "Mushrooms", { 235, 90, 80 }, { 255, 245, 230 } },
	{ "shells", "조개", "Shells", { 255, 220, 200 }, { 240, 160, 150 } },
	{ "planets", "행성", "Planets", { 240, 170, 90 }, { 120, 110, 190 } },
	{ "candycanes", "지팡이 사탕", "Candy Canes", { 250, 90, 110 }, { 255, 255, 255 } },
	{ "fireflies", "반딧불", "Fireflies", { 220, 255, 140 }, { 60, 90, 60 } },
	{ "ducks", "오리 행렬", "Duck Parade", { 255, 220, 80 }, { 255, 150, 60 } },
	{ "stars", "별 기둥", "Star Posts", { 255, 236, 150 }, { 70, 80, 130 } },
}
for _, row in decors do
	add("railDecor_" .. row[1], "railDecor", "coins", row[2], row[3], row[4], row[5], { price = 5_000_000 })
end
for step = 1, 10 do
	add("statue_" .. step, "statue", "coins", "명예 동상 " .. step .. "단", "Honor Statue " .. step, { 200, 160, 90 }, { 110 + step * 10, 90, 60 }, { price = step * 10_000_000, step = step })
end

-- Season track, in claim order
local season: { { any } } = {
	{ "season_pin", "badge", "고래 핀", "Whale Pin", { 104, 190, 255 }, { 255, 211, 106 } },
	{ "season_rail", "rail", "물결 레일", "Ripple Rail", { 120, 200, 240 }, { 230, 241, 232 } },
	{ "season_plate", "plate", "항구 문패", "Harbor Doorplate", { 134, 216, 194 }, { 23, 40, 59 } },
	{ "season_dust", "dust", "별 분진", "Star Dust Trail", { 255, 240, 170 }, { 186, 145, 255 } },
	{ "season_sticker", "sticker", "고래 스티커", "Whale Sticker", { 104, 190, 255 }, { 255, 255, 255 } },
	{ "season_crane", "crane", "산호 크레인", "Coral Crane", { 255, 150, 130 }, { 255, 230, 220 } },
	{ "season_firework", "victory", "물보라 폭죽", "Splash Fireworks", { 104, 233, 255 }, { 255, 255, 255 } },
	{ "season_title", "title", "별 항해사", "Star Navigator", { 255, 211, 106 }, { 23, 40, 59 } },
	{ "season_seller", "seller", "조개 판매기", "Shell Seller", { 255, 210, 200 }, { 240, 150, 150 } },
	{ "season_constellation", "sticker", "고래자리", "Whale Constellation", { 200, 210, 255 }, { 60, 70, 120 } },
	{ "season_light", "light", "항구 조명", "Harbor Lights", { 255, 220, 150 }, { 134, 216, 194 } },
	{ "season_trophy", "trophy", "고래 기념상", "Whale Monument", { 120, 150, 210 }, { 255, 211, 106 } },
}
for step, row in season do
	add(row[1], row[2], "season", row[3], row[4], row[5], row[6], { step = step })
end

local stages: { { any } } = {
	{ "창고", "Warehouse", { 214, 220, 214 }, { 134, 216, 194 } },
	{ "작업장", "Workshop", { 226, 226, 208 }, { 255, 152, 59 } },
	{ "대형 공장", "Grand Factory", { 210, 226, 232 }, { 84, 160, 240 } },
	{ "연구소", "Laboratory", { 236, 240, 248 }, { 104, 233, 255 } },
	{ "공중 정원", "Sky Garden", { 206, 236, 206 }, { 96, 180, 110 } },
	{ "우주 정거장", "Space Station", { 196, 204, 224 }, { 186, 145, 255 } },
	{ "행성", "Planet", { 236, 196, 150 }, { 214, 120, 90 } },
	{ "은하", "Galaxy", { 76, 66, 128 }, { 255, 190, 240 } },
}
for step, row in stages do
	add("stage_" .. step, "stage", "stage", row[1], row[2], row[3], row[4], { step = step })
end
for step = 1, 10 do
	add("rebirth_" .. step, "crest", "rebirth", "환생 문양 " .. step, "Rebirth Emblem " .. step, { 255, 211, 106 }, { 120 + step * 12, 90, 200 }, { step = step })
end
for _, seat in { { "red", "빨강", "Red" }, { "blue", "파랑", "Blue" }, { "green", "초록", "Green" }, { "yellow", "노랑", "Yellow" }, { "purple", "보라", "Purple" }, { "orange", "주황", "Orange" }, { "pink", "분홍", "Pink" }, { "white", "흰색", "White" } } do
	add("title_crown_" .. seat[1], "title", "crown", seat[2] .. " 왕관 수호자", seat[3] .. " Crown Keeper", { 255, 211, 106 }, { 120, 84, 50 })
end

local byId: { [string]: Cosmetic } = {}
local bySlot: { [string]: { Cosmetic } } = {}
for _, cosmetic in list do
	byId[cosmetic.id] = cosmetic
	local bucket = bySlot[cosmetic.slot]
	if not bucket then
		bucket = {}
		bySlot[cosmetic.slot] = bucket
	end
	table.insert(bucket, cosmetic)
end

local Cosmetics = {}
Cosmetics.List = list
Cosmetics.Defaults = {
	rail = "rail_classic",
	dock = "dock_classic",
	victory = "win_confetti",
	env = "env_harbor",
	crest = "crest_none",
	plate = "plate_plain",
	crane = "crane_classic",
	pose = "pose_wave",
	railDecor = "railDecor_none",
	stage = "stage_1",
} :: { [string]: string }
Cosmetics.SlotOrder = { "rail", "railDecor", "dock", "victory", "env", "stage", "crest", "plate", "crane", "pose", "badge", "sticker", "dust", "seller", "light", "trophy", "title", "statue" } :: { string }

function Cosmetics.get(id: string): Cosmetic?
	return byId[id]
end

function Cosmetics.inSlot(slot: string): { Cosmetic }
	return bySlot[slot] or {}
end

return Cosmetics
