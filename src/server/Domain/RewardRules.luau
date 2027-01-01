--!strict
-- Turns one finished round into ledger entries. Pure: the same summary always gives the same entries.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Types = require(Shared.Types)
local Config = require(Shared.Config)
local Balance = require(Shared.Balance)
local Catalogs = require(Shared.Catalogs)

local RewardRules = {}
local R = Config.Rewards

export type Ranked = { userId: number, legendaryWins: number, lossGift: string? }

export type Summary = {
	roundId: string,
	prizes: { Types.Prize },
	shardPrize: string, -- base producer whose shards the others receive
	winners: { number }, -- everyone who takes the finished product, in order
	ranked: { Ranked }, -- valid humans in final order; winners may appear here too
	reason: string,
}

local HIGH = { legendary = true, mythic = true, secret = true } :: { [string]: boolean }

-- Direct legendary-or-better grants still inside the rolling window.
function RewardRules.recentLegendary(wins: { number }, utc: number): number
	local count = 0
	for _, at in wins do
		if utc - at < R.LegendaryWindowSec then
			count += 1
		end
	end
	return count
end

function RewardRules.placeShards(place: number): number
	return (R.PlaceShards :: { [number]: number })[place] or R.OtherShards
end

function RewardRules.build(summary: Summary, capEnabled: boolean): { Types.RewardEntry }
	local entries: { Types.RewardEntry } = {}
	local indexByUser: { [number]: number } = {}
	local function add(userId: number, kind: any, amount: number, place: number, catalogId: string?, mutation: string?, reason: string)
		local index = (indexByUser[userId] or 0) + 1
		indexByUser[userId] = index
		table.insert(entries, {
			rewardId = string.format("%s/%d/%d", summary.roundId, userId, index),
			userId = userId,
			kind = kind,
			catalogId = catalogId,
			mutation = mutation,
			amount = amount,
			place = place,
			reason = reason,
		})
	end
	local wins: { [number]: number } = {}
	for _, ranked in summary.ranked do
		wins[ranked.userId] = ranked.legendaryWins
	end
	local isWinner: { [number]: boolean } = {}
	for place, userId in summary.winners do
		isWinner[userId] = true
		for _, prize in summary.prizes do
			if capEnabled and HIGH[prize.tier] and (wins[userId] or 0) >= R.LegendaryCap then
				add(userId, "shards", Balance.overflowShards(prize.catalogId), place, prize.catalogId, nil, "legendary_cap")
			else
				if HIGH[prize.tier] then
					wins[userId] = (wins[userId] or 0) + 1
				end
				add(userId, "product", 1, place, prize.catalogId, prize.mutation, summary.reason)
			end
		end
	end
	-- Without a human winner everyone moves down one place, so the best result is five shards.
	local place = math.max(1, #summary.winners)
	for _, ranked in summary.ranked do
		if not isWinner[ranked.userId] then
			place += 1
			add(ranked.userId, "shards", RewardRules.placeShards(place), place, summary.shardPrize, nil, summary.reason)
			if ranked.lossGift then
				add(ranked.userId, "shards", Config.Streak.ShardGift, place, ranked.lossGift, nil, "loss_streak")
			end
		end
	end
	return entries
end

-- Rare base producer the player has the fewest shards of; ties go to the lower number.
function RewardRules.scarcestRare(profile: Types.Profile): string
	local best, bestCount = "F21", math.huge
	for _, producer in Catalogs.tier("rare") do
		local count = profile.shards[producer.id] or 0
		if count < bestCount then
			best = producer.id
			bestCount = count
		end
	end
	return best
end

return RewardRules
