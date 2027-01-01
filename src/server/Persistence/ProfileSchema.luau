--!strict
-- Fresh profiles, ordered migrations and structural checks. A record that fails here is never overwritten.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Types = require(Shared.Types)
local Config = require(Shared.Config)

local ProfileSchema = {}

ProfileSchema.Version = 3

local E = Config.Economy

function ProfileSchema.defaultSettings(): Types.Settings
	return {
		language = "auto",
		tapHold = false,
		shake = true,
		reducedLight = false,
		bigText = false,
		captions = false,
		reduceOthers = false,
		reducedVfx = "auto",
		volumeUi = 0.7,
		volumeFx = 0.8,
		volumeEnv = 0.5,
		tradeOptIn = false,
	}
end

function ProfileSchema.defaultSeason(): Types.SeasonState
	return {
		id = 0,
		stars = 0,
		claimed = 0,
		dayKey = 0,
		weekKey = 0,
		daily = {},
		weekly = {},
		weeklyKinds = {},
		dailyDone = {},
		weeklyDone = {},
	}
end

function ProfileSchema.fresh(userId: number, utc: number, uid: () -> string): Types.Profile
	local starter = uid()
	return {
		schema = ProfileSchema.Version,
		revision = 0,
		userId = userId,
		coins = E.StartCoins,
		coinsMilli = 0,
		dust = 0,
		shards = {},
		inventory = {
			[starter] = {
				uid = starter,
				catalogId = E.StartProducer,
				stars = 1,
				mutation = "normal",
				source = "starter",
				bound = true,
				favorite = false,
				createdAt = utc,
				noDust = true,
			},
		},
		slots = { ["1"] = starter },
		inbox = {},
		upgrades = { slots = E.StartSlots, efficiency = 0, storage = 0, rebirth = 0, statue = 0 },
		collection = { ["got:" .. E.StartProducer] = true, ["placed:" .. E.StartProducer] = true },
		flags = {},
		cosmetics = {},
		equipped = {},
		counters = {},
		windows = {},
		season = ProfileSchema.defaultSeason(),
		settings = ProfileSchema.defaultSettings(),
		arena = {},
		tracked = nil,
		craftGoal = nil,
		lastSettledUtc = utc,
		offlineRateMilli = 0,
		pendingTrades = {},
		appliedTrades = {},
		appliedRewards = {},
		roundRefs = {},
		legendaryWins = {},
		lossStreak = 0,
		bountyPairs = {},
		receipts = {},
		tickets = {},
		pendingUses = {},
		useSeq = 0,
		entitlements = {},
		lease = nil,
	}
end

-- Each step takes version n to n + 1 and must accept everything version n could have stored.
local Steps: { [number]: (any) -> () } = {
	-- v1 kept one fixed-point balance. v2 splits it so the 10T cap stays exact.
	[1] = function(data: any)
		local total = data.coinsMilli or 0
		data.coins = math.floor(total / 1000)
		data.coinsMilli = total - data.coins * 1000
		data.windows = data.windows or {}
		data.appliedTrades = data.appliedTrades or {}
	end,
	-- v3 adds settings, arena loadouts, product tickets and round references.
	[2] = function(data: any)
		local settings: any = ProfileSchema.defaultSettings()
		for key, value in data.settings or {} do
			if settings[key] ~= nil and type(settings[key]) == type(value) then
				settings[key] = value
			end
		end
		data.settings = settings
		data.arena = data.arena or {}
		data.tickets = data.tickets or {}
		data.pendingUses = data.pendingUses or {}
		data.useSeq = data.useSeq or 0
		data.roundRefs = data.roundRefs or {}
		data.legendaryWins = data.legendaryWins or {}
		data.lossStreak = data.lossStreak or 0
		data.bountyPairs = data.bountyPairs or {}
		data.equipped = data.equipped or {}
		data.entitlements = data.entitlements or {}
		local season: any = ProfileSchema.defaultSeason()
		for key, value in data.season or {} do
			if season[key] ~= nil then
				season[key] = value
			end
		end
		data.season = season
	end,
}

local TableFields = {
	"shards", "inventory", "slots", "inbox", "upgrades", "collection", "flags", "cosmetics", "equipped", "counters", "windows",
	"season", "settings", "arena", "pendingTrades", "appliedTrades", "appliedRewards", "roundRefs", "legendaryWins", "bountyPairs",
	"receipts", "tickets", "pendingUses", "entitlements",
}

local function wholeAtLeastZero(value: any): boolean
	return type(value) == "number" and value == value and value >= 0 and value < math.huge and value == math.floor(value)
end

-- Structural sanity only. Gameplay limits are enforced by the operations themselves.
function ProfileSchema.check(data: any): (boolean, string?)
	if type(data) ~= "table" then
		return false, "not_a_table"
	end
	for _, field in TableFields do
		if type(data[field]) ~= "table" then
			return false, "missing_" .. field
		end
	end
	if not (wholeAtLeastZero(data.coins) and wholeAtLeastZero(data.coinsMilli) and wholeAtLeastZero(data.dust)) then
		return false, "bad_wallet"
	end
	for uid, item in data.inventory do
		if type(item) ~= "table" or item.uid ~= uid or type(item.catalogId) ~= "string" or type(item.stars) ~= "number" then
			return false, "bad_item"
		end
	end
	local used = {}
	for _, uid in data.slots do
		if data.inventory[uid] == nil or used[uid] then
			return false, "bad_slot"
		end
		used[uid] = true
	end
	return true, nil
end

-- Returns an upgraded record or a reason the caller must treat as "do not touch".
function ProfileSchema.migrate(raw: any): (Types.Profile?, string?)
	if type(raw) ~= "table" or type(raw.schema) ~= "number" then
		return nil, "corrupt"
	end
	if raw.schema > ProfileSchema.Version then
		return nil, "newer_schema"
	end
	if raw.schema < 1 or raw.schema ~= math.floor(raw.schema) then
		return nil, "corrupt"
	end
	while raw.schema < ProfileSchema.Version do
		local step = Steps[raw.schema]
		if not step then
			return nil, "no_migration"
		end
		local ok = pcall(step, raw)
		if not ok then
			return nil, "corrupt"
		end
		raw.schema += 1
	end
	local valid, reason = ProfileSchema.check(raw)
	if not valid then
		return nil, "corrupt:" .. tostring(reason)
	end
	return raw :: Types.Profile, nil
end

return ProfileSchema
