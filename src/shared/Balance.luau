--!strict
-- Pure formulas. Everything here is integer arithmetic so the server, client preview and tests agree exactly.

local Types = require(script.Parent.Types)
local Config = require(script.Parent.Config)
local Catalogs = require(script.Parent.Catalogs)

local Balance = {}
local E = Config.Economy

-- Income ---------------------------------------------------------------

-- Base income of one item in thousandths of a coin per second, before factory bonuses.
function Balance.itemRateMilli(catalogId: string, stars: number, mutation: string): number
	local producer = Catalogs.mustProducer(catalogId)
	local mutationData = Catalogs.mutation(mutation)
	local star10 = E.StarMult10[stars]
	assert(mutationData and star10, "bad item attributes")
	-- base * 1000 * star/10 * mutation/100
	return producer.baseCps * star10 * mutationData.mult100
end

function Balance.bonusPercent(efficiency: number, rebirth: number): number
	return 100 + E.EfficiencyPercent * efficiency + E.RebirthPercent * rebirth
end

function Balance.placedRateMilli(profile: Types.Profile): number
	local sum = 0
	for _, uid in profile.slots do
		local item = profile.inventory[uid]
		if item and item.tradeHold == nil then
			sum += Balance.itemRateMilli(item.catalogId, item.stars, item.mutation)
		end
	end
	local percent = Balance.bonusPercent(profile.upgrades.efficiency or 0, profile.upgrades.rebirth or 0)
	return math.floor(sum * percent / 100)
end

-- Adds thousandths to the split balance. Returns whole coins actually added and whether the cap was hit.
function Balance.addMilli(profile: Types.Profile, milli: number): (number, boolean)
	assert(milli >= 0 and milli == math.floor(milli), "milli must be a whole non-negative number")
	local before = profile.coins
	local whole = math.floor(milli / 1000)
	local fraction = profile.coinsMilli + (milli - whole * 1000)
	if fraction >= 1000 then
		whole += 1
		fraction -= 1000
	end
	local total = before + whole
	if total >= E.CoinCap then
		profile.coins = E.CoinCap
		profile.coinsMilli = 0
		return E.CoinCap - before, true
	end
	profile.coins = total
	profile.coinsMilli = fraction
	return whole, false
end

function Balance.accruedMilli(rateMilli: number, elapsedMs: number): number
	-- Split so the product never leaves the exact integer range.
	local seconds = math.floor(elapsedMs / 1000)
	local rest = elapsedMs - seconds * 1000
	return rateMilli * seconds + math.floor(rateMilli * rest / 1000)
end

function Balance.offlineMilli(rateMilli: number, elapsedSec: number): number
	local seconds = math.clamp(math.floor(elapsedSec), 0, E.OfflineMaxSec)
	return math.floor(rateMilli * E.OfflinePercent / 100) * seconds
end

-- Prices ---------------------------------------------------------------

function Balance.slotPrice(slot: number): number?
	return (E.SlotPrices :: { [number]: number })[slot]
end

function Balance.efficiencyPrice(nextLevel: number): number?
	return E.EfficiencyPrices[nextLevel]
end

function Balance.storagePrice(nextStep: number): number?
	if nextStep < 1 or nextStep > E.StorageSteps then
		return nil
	end
	return E.StorageBasePrice * E.StorageGrowth ^ (nextStep - 1)
end

function Balance.storageCapacity(profile: Types.Profile): number
	local base = E.StorageStart + E.StorageStep * (profile.upgrades.storage or 0)
	if profile.entitlements.P04 then
		base += E.WarehousePassSlots
	end
	return base
end

function Balance.slotCount(profile: Types.Profile): number
	return profile.upgrades.slots or E.StartSlots
end

function Balance.directPrice(catalogId: string): number?
	local producer = Catalogs.producer(catalogId)
	if not producer or producer.tier == "special" or producer.index > E.DirectCraftLast then
		return nil
	end
	return producer.baseCps * E.DirectCraftSeconds
end

function Balance.shardCost(catalogId: string): number?
	local producer = Catalogs.producer(catalogId)
	if not producer then
		return nil
	end
	return (Config.ShardCost :: { [string]: number })[producer.tier]
end

function Balance.shardPrice(catalogId: string): number?
	local producer = Catalogs.producer(catalogId)
	if not producer then
		return nil
	end
	return (E.ShardPrice :: { [string]: number })[producer.tier]
end

function Balance.recycleDust(item: { catalogId: string, source: string, noDust: boolean? }): number
	if item.noDust then
		return 0
	end
	local producer = Catalogs.mustProducer(item.catalogId)
	return (E.RecycleDust :: { [string]: number })[producer.tier]
end

function Balance.overflowShards(catalogId: string): number
	return math.ceil((Balance.shardCost(catalogId) or 0) / 3)
end

function Balance.rebirthNeed(nextLevel: number): (number, number)
	return E.RebirthBaseUnique + E.RebirthStepUnique * (nextLevel - 1), E.RebirthBaseCoins * 2 ^ (nextLevel - 1)
end

-- Collection -----------------------------------------------------------

function Balance.uniqueCount(profile: Types.Profile): number
	local count = 0
	for _, producer in Catalogs.Producers do
		if profile.collection["got:" .. producer.id] then
			count += 1
		end
	end
	return count
end

function Balance.stageFor(unique: number): number
	local stage = 1
	for index, need in E.StageUnique do
		if unique >= need then
			stage = index
		end
	end
	return stage
end

-- Evolution ------------------------------------------------------------

function Balance.evolveResult(items: { { mutation: string, bound: boolean, noDust: boolean? } }): (string, boolean, boolean)
	local best = "normal"
	local bestMult = 0
	local bound = false
	local noDust = false
	for _, item in items do
		local mutation = Catalogs.mutation(item.mutation)
		if mutation and mutation.mult100 > bestMult then
			best = mutation.id
			bestMult = mutation.mult100
		end
		bound = bound or item.bound
		noDust = noDust or item.noDust == true
	end
	return best, bound, noDust
end

-- Odds -----------------------------------------------------------------

-- Which published table applies to the next regular central round.
function Balance.centralTable(roundsPlayed: number, legendaryDry: number, mythicDry: number): string
	if roundsPlayed < Config.Round.FirstRounds then
		return "first"
	end
	if mythicDry >= Config.Odds.MythicPityAfter then
		return "mythicPity"
	end
	if legendaryDry >= Config.Odds.LegendaryPityAfter then
		return "legendaryPity"
	end
	return "central"
end

-- Chance of one specific producer under a table, as a percentage.
function Balance.producerPercent(tableName: string, catalogId: string): number
	local producer = Catalogs.producer(catalogId)
	local weights = Config.Odds[tableName]
	if not producer or not weights then
		return 0
	end
	local weight = weights[producer.tier] or 0
	return weight / #Catalogs.tier(producer.tier) / Config.Odds.Denominator * 100
end

-- Mutation weights out of 1000 for a round type.
function Balance.mutationWeights(rainbow: boolean): { { id: string, weight: number } }
	local rows = {}
	local folded = 0
	for _, mutation in Catalogs.Mutations do
		if rainbow and mutation.rank <= 5 then
			folded += mutation.weight
		else
			table.insert(rows, { id = mutation.id, weight = mutation.weight })
		end
	end
	if rainbow then
		for _, row in rows do
			if row.id == "rainbow" then
				row.weight += folded
			end
		end
	end
	return rows
end

-- Week 1 to 4 of the running season, from the seconds that are left.
function Balance.themeWeek(secondsLeft: number): number
	return math.clamp(5 - math.ceil(secondsLeft / (7 * 86_400)), 1, #Config.Season.Themes)
end

return Balance
