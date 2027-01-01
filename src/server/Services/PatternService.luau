--!strict
-- Watches three habits between two people: falling on purpose, and passing items back and forth in a short time.
-- A habit is logged and pauses only what it concerns, for that pair and for a while. Nobody is ever banned here.
-- It also notices when somebody keeps getting beaten and shows them calmer ways to earn.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local WorldLayout = require(Shared.WorldLayout)

local P = Config.Patterns

local PatternService = {}
PatternService.__index = PatternService

function PatternService.new(ctx: any)
	return setmetatable({
		ctx = ctx,
		falls = {} :: { [string]: { number } }, -- "loser>winner": times without fighting back
		trades = {} :: { [string]: { { at: number, gift: boolean } } },
		pausedBounty = {} :: { [string]: number },
		pausedTrade = {} :: { [string]: number },
		beaten = {} :: { [number]: { number } },
		hintAt = {} :: { [number]: number },
	}, PatternService)
end

local function pair(a: number, b: number): string
	return string.format("%d:%d", math.min(a, b), math.max(a, b))
end

local function recent(list: { number }, now: number, window: number): { number }
	local kept = {}
	for _, at in list do
		if now - at <= window then
			table.insert(kept, at)
		end
	end
	return kept
end

function PatternService.bountyAllowed(self: any, a: number, b: number): boolean
	return self.ctx.clock.now() >= (self.pausedBounty[pair(a, b)] or 0)
end

function PatternService.tradeAllowed(self: any, a: number, b: number): boolean
	return self.ctx.clock.now() >= (self.pausedTrade[pair(a, b)] or 0)
end

-- Any hit back means it was a real fight.
function PatternService.hurt(self: any, attacker: any, target: any)
	if attacker.userId and target.userId then
		self.falls[string.format("%d>%d", attacker.userId, target.userId)] = nil
	end
end

function PatternService.down(self: any, actor: any, by: any)
	if not actor.userId then
		return
	end
	local now = self.ctx.clock.now()
	if by and by.userId and by.userId ~= actor.userId then
		local key = string.format("%d>%d", actor.userId, by.userId)
		local list = recent(self.falls[key] or {}, now, P.FallWindowMs)
		table.insert(list, now)
		self.falls[key] = list
		if #list >= P.Falls then
			self.falls[key] = nil
			self.pausedBounty[pair(actor.userId, by.userId)] = now + P.PauseMs
			self.ctx.analytics:signal("falls_without_fight", #list)
		end
	end
	local beaten = recent(self.beaten[actor.userId] or {}, now, P.BeatenWindowMs)
	table.insert(beaten, now)
	self.beaten[actor.userId] = beaten
	if #beaten >= P.Beaten and now >= (self.hintAt[actor.userId] or 0) then
		self.hintAt[actor.userId] = now + P.HintGapMs
		self.beaten[actor.userId] = nil
		local x, z = self.ctx.nodes:calmSpot(actor)
		if not x then
			x, z = WorldLayout.minePosition(actor.seatId, 1)
		end
		self.ctx.net:presentTo(actor.userId, "calmHint", { x = x, z = z })
	end
end

function PatternService.traded(self: any, a: number, b: number, gift: boolean)
	local key, now = pair(a, b), self.ctx.clock.now()
	local kept, gifts = {}, 0
	for _, row in self.trades[key] or {} do
		if now - row.at <= P.TradeWindowMs then
			table.insert(kept, row)
		end
	end
	table.insert(kept, { at = now, gift = gift })
	for _, row in kept do
		gifts += if row.gift then 1 else 0
	end
	self.trades[key] = kept
	if #kept >= P.Trades or gifts >= P.Gifts then
		self.trades[key] = nil
		self.pausedTrade[key] = now + P.PauseMs
		self.ctx.analytics:signal("rapid_transfers", #kept)
	end
end

function PatternService.forget(self: any, userId: number)
	self.beaten[userId] = nil
	self.hintAt[userId] = nil
	local id = string.format("%d", userId)
	for key in self.falls do
		local one, two = string.match(key, "^(%d+)>(%d+)$")
		if one == id or two == id then
			self.falls[key] = nil
		end
	end
	-- Pauses outlive a reconnect, but finished ones are dropped so the tables stay small.
	local now = self.ctx.clock.now()
	for _, list in { self.pausedBounty, self.pausedTrade } :: { { [string]: number } } do
		for key, till in list do
			if till <= now then
				list[key] = nil
			end
		end
	end
	for key, rows in self.trades do
		if now - rows[#rows].at > P.TradeWindowMs then
			self.trades[key] = nil
		end
	end
end

return PatternService
