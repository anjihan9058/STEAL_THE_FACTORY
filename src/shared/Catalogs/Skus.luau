--!strict
-- Store copy only. Platform IDs live in the server-only ServerConfig and prices come from the platform.

export type Sku = {
	key: string,
	kind: "pass" | "product",
	suggested: number, -- operator reference price, never shown to players
	nameKo: string,
	nameEn: string,
	detailKo: string,
	detailEn: string,
	grants: { string }, -- cosmetic ids for passes
	icon: string,
}

local Skus = {}

Skus.List = {
	{ key = "P01", kind = "pass", suggested = 39, nameKo = "레일 묶음", nameEn = "Rail Trio", detailKo = "비눗방울·별먼지·픽셀 레일 3종", detailEn = "Bubble, stardust and pixel rails", grants = { "rail_bubble", "rail_stardust", "rail_pixel" }, icon = "≋" },
	{ key = "P02", kind = "pass", suggested = 79, nameKo = "도착대 묶음", nameEn = "Dock Trio", detailKo = "톱니·우주선·구름 도착대 3종", detailEn = "Gear, starship and cloud docks", grants = { "dock_gear", "dock_ship", "dock_cloud" }, icon = "⬡" },
	{ key = "P03", kind = "pass", suggested = 99, nameKo = "승리 연출 묶음", nameEn = "Victory Trio", detailKo = "고래 꼬리 분수·황동 폭죽·종이별 3종", detailEn = "Whale fountain, brass fireworks and paper stars", grants = { "win_whale", "win_brass", "win_paper" }, icon = "✺" },
	{ key = "P04", kind = "pass", suggested = 129, nameKo = "넓은 창고", nameEn = "Warehouse", detailKo = "창고 30칸과 정렬 프리셋 3개. 무료 수령함은 그대로예요", detailEn = "30 storage spaces and 3 sort presets. The free inbox stays the same", grants = {}, icon = "▦" },
	{ key = "P05", kind = "pass", suggested = 179, nameKo = "천문대 부지", nameEn = "Observatory", detailKo = "천문대 벽·바닥·창문·천장·야간 하늘", detailEn = "Observatory walls, floor, windows, ceiling and night sky", grants = { "env_observatory" }, icon = "☄" },
	{ key = "P06", kind = "pass", suggested = 249, nameKo = "파운드리 클럽", nameEn = "Foundry Club", detailKo = "전용 공장 문장·동판 명찰·크레인 스킨·포즈 2종. 다른 패스는 포함하지 않아요", detailEn = "Crest, copper nameplate, crane skin and 2 poses. Does not include other passes", grants = { "crest_foundry", "plate_copper", "crane_foundry", "pose_salute", "pose_lever" }, icon = "⚙" },
	{ key = "D01", kind = "product", suggested = 19, nameKo = "하늘 불꽃놀이", nameEn = "Sky Show", detailKo = "로비 상공 불꽃놀이. 받은 뒤 사용 버튼을 따로 눌러요", detailEn = "Fireworks above the lobby. Press Use when you are ready", grants = {}, icon = "✸" },
	{ key = "D02", kind = "product", suggested = 39, nameKo = "생산자 퍼레이드", nameEn = "Producer Parade", detailKo = "보유 생산자 3종의 20초 홀로그램 퍼레이드", detailEn = "A 20 second hologram parade of 3 producers you own", grants = {}, icon = "❖" },
} :: { Sku }

local byKey: { [string]: Sku } = {}
for _, sku in Skus.List do
	byKey[sku.key] = sku
end

function Skus.get(key: string): Sku?
	return byKey[key]
end

return Skus
