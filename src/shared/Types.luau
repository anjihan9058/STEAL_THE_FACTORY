--!strict
-- Shared type vocabulary. No runtime behaviour lives here.

export type Tier = "common" | "uncommon" | "rare" | "epic" | "legendary" | "mythic" | "secret" | "special"
export type Family = "A" | "M" | "R" | "D" | "O" | "W"
export type WeaponTier = "common" | "special" | "ultra" | "bat"

export type Producer = {
	id: string,
	tier: Tier,
	nameKo: string,
	nameEn: string,
	productKo: string,
	productEn: string,
	baseCps: number,
	family: Family,
	index: number,
}

export type Recipe = {
	id: string,
	materials: { string },
	stageKo: string,
}

export type Mutation = {
	id: string,
	weight: number, -- out of 1000
	mult100: number, -- multiplier in hundredths
	researchCost: number,
	rank: number,
}

export type Weapon = {
	id: string,
	tier: WeaponTier,
	nameKo: string,
	nameEn: string,
	uses: number,
	cooldownMs: number,
	shape: "line" | "cone" | "circle" | "self" | "boomerang" | "trap" | "lob" | "well",
	range: number,
	angle: number?,
	radius: number?,
	damage: number,
	push: number,
	windupMs: number?,
	effect: string?,
	effectMs: number?,
	color: { number },
}

export type Item = {
	uid: string,
	catalogId: string,
	stars: number,
	mutation: string,
	source: string,
	bound: boolean,
	favorite: boolean,
	createdAt: number,
	tradeHold: string?,
	noDust: boolean?,
}

export type InboxBundle = {
	id: string,
	catalogId: string,
	stars: number,
	mutation: string,
	source: string,
	bound: boolean,
	noDust: boolean?,
	count: number,
	createdAt: number,
}

export type Lease = { job: string, epoch: number, untilUtc: number }

export type SeasonState = {
	id: number,
	stars: number,
	claimed: number,
	dayKey: number,
	weekKey: number,
	daily: { [string]: number },
	weekly: { [string]: number },
	weeklyKinds: { [string]: boolean },
	dailyDone: { [string]: boolean },
	weeklyDone: { [string]: boolean },
}

export type Settings = {
	language: string, -- auto | ko | en
	tapHold: boolean,
	shake: boolean,
	reducedLight: boolean,
	bigText: boolean,
	captions: boolean,
	reduceOthers: boolean,
	reducedVfx: string, -- auto | on | off
	volumeUi: number,
	volumeFx: number,
	volumeEnv: number,
	tradeOptIn: boolean,
}

export type Loadout = { [string]: string }

export type Profile = {
	schema: number,
	revision: number,
	userId: number,
	coins: number, -- whole coins, exact up to the 10T cap
	coinsMilli: number, -- 0..999 thousandths
	dust: number,
	shards: { [string]: number },
	inventory: { [string]: Item },
	slots: { [string]: string },
	inbox: { InboxBundle },
	upgrades: { [string]: number },
	collection: { [string]: boolean },
	flags: { [string]: boolean },
	cosmetics: { [string]: boolean },
	equipped: { [string]: string },
	counters: { [string]: number },
	windows: { [string]: { key: number, used: number } },
	season: SeasonState,
	settings: Settings,
	arena: { string },
	tracked: string?,
	craftGoal: string?,
	lastSettledUtc: number,
	offlineRateMilli: number,
	pendingTrades: { [string]: string },
	appliedTrades: { [string]: number },
	appliedRewards: { [string]: number },
	roundRefs: { [string]: number },
	legendaryWins: { number },
	lossStreak: number,
	bountyPairs: { [string]: number },
	receipts: { [string]: boolean },
	tickets: { [string]: number },
	pendingUses: { [string]: { sku: string, atUtc: number } },
	useSeq: number,
	entitlements: { [string]: boolean },
	lease: Lease?,
}

export type Prize = {
	catalogId: string,
	tier: Tier,
	mutation: string,
}

export type RewardEntry = {
	rewardId: string,
	userId: number,
	kind: "product" | "shards" | "dust" | "coins",
	catalogId: string?,
	mutation: string?,
	amount: number,
	place: number,
	reason: string,
}

export type Result = { ok: boolean, code: string?, retry: boolean?, data: any? }

return {}
