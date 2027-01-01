--!strict
-- Prize draws and pity counters. Weights are the published tables; draws are whole numbers.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Types = require(Shared.Types)
local Config = require(Shared.Config)
local Balance = require(Shared.Balance)
local Catalogs = require(Shared.Catalogs)

local PrizeRules = {}

export type Counters = { rounds: number, legendaryDry: number, mythicDry: number }

local HIGH = { legendary = true, mythic = true, secret = true } :: { [string]: boolean }
local TOP = { mythic = true, secret = true } :: { [string]: boolean }

function PrizeRules.tier(tableName: string, rng: any): string
	local weights = Config.Odds[tableName]
	local roll = rng:int(1, Config.Odds.Denominator)
	local sum = 0
	for _, tier in Catalogs.TierOrder do
		sum += weights[tier] or 0
		if roll <= sum then
			return tier
		end
	end
	error("odds table does not reach the denominator: " .. tableName)
end

function PrizeRules.mutation(rainbow: boolean, rng: any): string
	local roll = rng:int(1, 1_000)
	local sum = 0
	for _, row in Balance.mutationWeights(rainbow) do
		sum += row.weight
		if roll <= sum then
			return row.id
		end
	end
	error("mutation weights do not reach 1000")
end

function PrizeRules.ofTier(tier: string, rng: any, rainbow: boolean): Types.Prize
	local producer = rng:pick(Catalogs.tier(tier))
	return { catalogId = producer.id, tier = producer.tier, mutation = PrizeRules.mutation(rainbow, rng) }
end

-- Draws the next regular prize and advances the counters. Event rounds never call this.
function PrizeRules.regular(counters: Counters, rng: any, rainbow: boolean): (Types.Prize, string)
	local tableName = Balance.centralTable(counters.rounds, counters.legendaryDry, counters.mythicDry)
	local tier = PrizeRules.tier(tableName, rng)
	local prize = PrizeRules.ofTier(tier, rng, rainbow)
	if tableName ~= "first" then
		counters.legendaryDry = if HIGH[tier] then 0 else counters.legendaryDry + 1
		counters.mythicDry = if TOP[tier] then 0 else counters.mythicDry + 1
	end
	counters.rounds += 1
	return prize, tableName
end

return PrizeRules
