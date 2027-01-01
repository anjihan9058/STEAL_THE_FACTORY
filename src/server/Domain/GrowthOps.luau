--!strict
-- Upgrades, rebirth, shards for dust, appearance purchases and the season track.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Types = require(Shared.Types)
local Config = require(Shared.Config)
local Balance = require(Shared.Balance)
local Catalogs = require(Shared.Catalogs)
local ProfileSchema = require(script.Parent.Parent.Persistence.ProfileSchema)

type Profile = Types.Profile

local GrowthOps = {}
local E = Config.Economy
local DAY = 86_400

local function pay(profile: Profile, price: number): boolean
	if profile.coins < price then
		return false
	end
	profile.coins -= price
	return true
end

function GrowthOps.buySlot(profile: Profile): (boolean, string?, any)
	local nextSlot = Balance.slotCount(profile) + 1
	local price = Balance.slotPrice(nextSlot)
	if not price then
		return false, "maxed", nil
	end
	if not pay(profile, price) then
		return false, "not_enough_coins", nil
	end
	profile.upgrades.slots = nextSlot
	return true, nil, { cost = price, slot = nextSlot }
end

function GrowthOps.buyEfficiency(profile: Profile): (boolean, string?, any)
	local level = (profile.upgrades.efficiency or 0) + 1
	local price = Balance.efficiencyPrice(level)
	if not price then
		return false, "maxed", nil
	end
	if not pay(profile, price) then
		return false, "not_enough_coins", nil
	end
	profile.upgrades.efficiency = level
	return true, nil, { cost = price, level = level }
end

function GrowthOps.buyStorage(profile: Profile): (boolean, string?, any)
	local step = (profile.upgrades.storage or 0) + 1
	local price = Balance.storagePrice(step)
	if not price then
		return false, "maxed", nil
	end
	if not pay(profile, price) then
		return false, "not_enough_coins", nil
	end
	profile.upgrades.storage = step
	return true, nil, { cost = price, step = step }
end

function GrowthOps.rebirth(profile: Profile): (boolean, string?, any)
	local level = (profile.upgrades.rebirth or 0) + 1
	if level > E.RebirthMax then
		return false, "maxed", nil
	end
	local unique, coins = Balance.rebirthNeed(level)
	if Balance.uniqueCount(profile) < unique then
		return false, "need_collection", nil
	end
	if not pay(profile, coins) then
		return false, "not_enough_coins", nil
	end
	profile.upgrades.rebirth = level
	profile.cosmetics["rebirth_" .. level] = true
	return true, nil, { cost = coins, level = level }
end

-- Rolling windows keyed by hour or day. They live in the profile, so changing servers never resets them.
function GrowthOps.windowUsed(profile: Profile, name: string, key: number): number
	local window = profile.windows[name]
	return if window and window.key == key then window.used else 0
end

function GrowthOps.useWindow(profile: Profile, name: string, key: number, amount: number, limit: number): number
	local used = GrowthOps.windowUsed(profile, name, key)
	local take = math.clamp(limit - used, 0, amount)
	profile.windows[name] = { key = key, used = used + take }
	return take
end

function GrowthOps.dayKey(utc: number): number
	return math.floor(utc / DAY)
end

function GrowthOps.hourKey(utc: number): number
	return math.floor(utc / 3600)
end

function GrowthOps.buyShards(profile: Profile, catalogId: string?, amount: number, utc: number): (boolean, string?, any)
	local price = if catalogId then Balance.shardPrice(catalogId) else nil
	if not catalogId or not price then
		return false, "not_craftable", nil
	end
	local day = GrowthOps.dayKey(utc)
	if GrowthOps.windowUsed(profile, "shardShop", day) + amount > E.ShardDailyLimit then
		return false, "daily_limit", nil
	end
	local cost = price * amount
	if profile.dust < cost then
		return false, "not_enough_dust", nil
	end
	profile.dust -= cost
	GrowthOps.useWindow(profile, "shardShop", day, amount, E.ShardDailyLimit)
	profile.shards[catalogId] = (profile.shards[catalogId] or 0) + amount
	return true, nil, { cost = cost, catalogId = catalogId, amount = amount }
end

-- Appearance -----------------------------------------------------------

function GrowthOps.ownsCosmetic(profile: Profile, id: string): boolean
	local cosmetic = Catalogs.Cosmetics.get(id)
	if not cosmetic then
		return false
	end
	if cosmetic.via == "free" then
		return true
	end
	if cosmetic.via == "pass" then
		return cosmetic.sku ~= nil and profile.entitlements[cosmetic.sku] == true
	end
	if cosmetic.via == "stage" then
		return Balance.stageFor(Balance.uniqueCount(profile)) >= (cosmetic.step or 1)
	end
	return profile.cosmetics[id] == true
end

function GrowthOps.buyCosmetic(profile: Profile, id: string?): (boolean, string?, any)
	local cosmetic = if id then Catalogs.Cosmetics.get(id) else nil
	if not cosmetic or cosmetic.via ~= "coins" or not cosmetic.price then
		return false, "not_for_coins", nil
	end
	if profile.cosmetics[cosmetic.id] then
		return false, "already_owned", nil
	end
	if cosmetic.slot == "statue" and (profile.upgrades.statue or 0) + 1 ~= cosmetic.step then
		return false, "statue_order", nil
	end
	if not pay(profile, cosmetic.price) then
		return false, "not_enough_coins", nil
	end
	profile.cosmetics[cosmetic.id] = true
	if cosmetic.slot == "statue" then
		profile.upgrades.statue = cosmetic.step :: number
		profile.equipped.statue = cosmetic.id
	end
	return true, nil, { cost = cosmetic.price, id = cosmetic.id }
end

function GrowthOps.equip(profile: Profile, id: string?): (boolean, string?, any)
	local cosmetic = if id then Catalogs.Cosmetics.get(id) else nil
	if not cosmetic then
		return false, "unknown_cosmetic", nil
	end
	if not GrowthOps.ownsCosmetic(profile, cosmetic.id) then
		return false, "not_owned", nil
	end
	if profile.equipped[cosmetic.slot] == cosmetic.id and Catalogs.Cosmetics.Defaults[cosmetic.slot] == nil then
		profile.equipped[cosmetic.slot] = nil :: any
	else
		profile.equipped[cosmetic.slot] = cosmetic.id
	end
	return true, nil, { slot = cosmetic.slot, id = profile.equipped[cosmetic.slot] }
end

-- What others see. Lost pass rights fall back to the default without deleting anything.
function GrowthOps.visibleCosmetics(profile: Profile): { [string]: string }
	local view = table.clone(Catalogs.Cosmetics.Defaults)
	view.stage = "stage_" .. Balance.stageFor(Balance.uniqueCount(profile))
	for slot, id in profile.equipped do
		if GrowthOps.ownsCosmetic(profile, id) then
			view[slot] = id
		end
	end
	return view
end

-- Season ---------------------------------------------------------------

function GrowthOps.seasonId(utc: number): number
	return math.floor((utc - Config.Season.EpochUtc) / (Config.Season.Days * DAY)) + 1
end

function GrowthOps.seasonEndsAt(utc: number): number
	return Config.Season.EpochUtc + GrowthOps.seasonId(utc) * Config.Season.Days * DAY
end

-- Grants every reached step that was not handed out yet. Returns the new cosmetic ids.
function GrowthOps.settleSeason(profile: Profile): { string }
	local season = profile.season
	local given = {}
	local reached = math.min(Config.Season.Steps, math.floor(season.stars / Config.Season.StarsPerStep))
	while season.claimed < reached do
		season.claimed += 1
		for _, cosmetic in Catalogs.Cosmetics.List do
			if cosmetic.via == "season" and cosmetic.step == season.claimed then
				if not profile.cosmetics[cosmetic.id] then
					profile.cosmetics[cosmetic.id] = true
					table.insert(given, cosmetic.id)
				end
			end
		end
	end
	return given
end

-- Rolls day, week and season boundaries. Safe to call at any time and any number of times.
function GrowthOps.rollSeason(profile: Profile, utc: number): { string }
	local season = profile.season
	local given: { string } = {}
	local id = GrowthOps.seasonId(utc)
	if id > season.id then
		given = GrowthOps.settleSeason(profile)
		local fresh = ProfileSchema.defaultSeason()
		fresh.id = id
		profile.season = fresh
		season = fresh
	end
	local day = GrowthOps.dayKey(utc)
	if day > season.dayKey then
		season.dayKey = day
		season.daily = {}
		season.dailyDone = {}
	end
	local week = math.floor((utc - Config.Season.EpochUtc) / (7 * DAY))
	if week > season.weekKey or (season.weekKey == 0 and next(season.weekly) == nil) then
		season.weekKey = math.max(week, season.weekKey)
		season.weekly = {}
		season.weeklyKinds = {}
		season.weeklyDone = {}
	end
	return given
end

function GrowthOps.progress(profile: Profile, utc: number, scope: "daily" | "weekly", goal: string, amount: number, kind: string?): { string }
	local given = GrowthOps.rollSeason(profile, utc)
	local season = profile.season
	local target = (Config.Season :: any)[if scope == "daily" then "Daily" else "Weekly"][goal]
	local counts = if scope == "daily" then season.daily else season.weekly
	local done = if scope == "daily" then season.dailyDone else season.weeklyDone
	if kind then
		if season.weeklyKinds[kind] then
			return given
		end
		season.weeklyKinds[kind] = true
	end
	counts[goal] = math.min(target, (counts[goal] or 0) + amount)
	if counts[goal] >= target and not done[goal] then
		done[goal] = true
		season.stars += if scope == "daily" then Config.Season.DailyStars else Config.Season.WeeklyStars
		for _, id in GrowthOps.settleSeason(profile) do
			table.insert(given, id)
		end
	end
	return given
end

return GrowthOps
