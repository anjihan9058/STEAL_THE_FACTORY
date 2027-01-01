--!strict
-- Income accrual, offline pay and balance limits. Rates are settled before anything that changes them.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Balance = require(Shared.Balance)
local Types = require(Shared.Types)

local E = Config.Economy

local EconomyService = {}
EconomyService.__index = EconomyService

type Meter = { rate: number, at: number, carry: number, earned: number, warned: boolean, capped: boolean }

function EconomyService.new(ctx: any)
	return setmetatable({ ctx = ctx, meters = {} :: { [number]: Meter } }, EconomyService)
end

-- Runs inside the first change after loading, together with the new settlement time, so it can only pay once.
function EconomyService.payOffline(_self: any, profile: Types.Profile, utc: number): (number, number)
	local elapsed = utc - profile.lastSettledUtc
	local milli = if elapsed > 0 then Balance.offlineMilli(profile.offlineRateMilli, elapsed) else 0
	local paid = Balance.addMilli(profile, milli)
	profile.lastSettledUtc = math.max(profile.lastSettledUtc, utc)
	profile.offlineRateMilli = Balance.placedRateMilli(profile)
	return paid, math.clamp(elapsed, 0, E.OfflineMaxSec)
end

function EconomyService.open(self: any, session: any)
	local now = self.ctx.clock.now()
	self.meters[session.userId] = {
		rate = Balance.placedRateMilli(session.profile),
		at = now,
		carry = 0,
		earned = 0,
		warned = false,
		capped = false,
	}
end

function EconomyService.close(self: any, session: any)
	self:settle(session)
	self.meters[session.userId] = nil
end

function EconomyService.rate(self: any, userId: number): number
	local meter = self.meters[userId]
	return if meter then meter.rate else 0
end

-- Pays the time since the last settlement at the old rate.
function EconomyService.settle(self: any, session: any)
	local meter: Meter? = self.meters[session.userId]
	if not meter then
		return
	end
	local now = self.ctx.clock.now()
	local elapsed = now - meter.at
	meter.at = now
	if elapsed <= 0 then
		return
	end
	local profile: Types.Profile = session.profile
	if self.ctx.flags:get("EconomyReadOnly") or session.status ~= "ready" then
		return
	end
	local milli = Balance.accruedMilli(meter.rate, elapsed)
	local added, capped = Balance.addMilli(profile, milli)
	meter.earned += added
	profile.lastSettledUtc = self.ctx.clock.utc()
	profile.offlineRateMilli = meter.rate
	if milli > 0 then
		profile.revision += 1
	end
	if capped and not meter.capped then
		meter.capped = true
		self.ctx.net:presentTo(session.userId, "toast", { key = "Economy.Capped", tone = "warn" })
	elseif not capped then
		meter.capped = false
	end
	if profile.coins >= E.CoinWarn and not meter.warned then
		meter.warned = true
		self.ctx.net:presentTo(session.userId, "toast", { key = "Economy.NearCap", tone = "warn" })
	end
end

-- Called right after a profile change.
function EconomyService.refresh(self: any, session: any)
	local meter: Meter? = self.meters[session.userId]
	if meter then
		meter.rate = Balance.placedRateMilli(session.profile)
		session.profile.offlineRateMilli = meter.rate
	end
end

function EconomyService.step(self: any)
	for _, session in self.ctx.sessions:all() do
		self:settle(session)
	end
end

-- What stands between this factory and its next rebirth: money, discoveries, both, or nothing.
function EconomyService.growthWall(_self: any, profile: Types.Profile): (string, number)
	local level = profile.upgrades.rebirth or 0
	if level >= E.RebirthMax then
		return "done", level
	end
	local unique, coins = Balance.rebirthNeed(level + 1)
	local shortCoins, shortKinds = profile.coins < coins, Balance.uniqueCount(profile) < unique
	return if shortCoins and shortKinds then "both" elseif shortCoins then "coins" elseif shortKinds then "collection" else "ready", level
end

-- Batches passive income into one analytics record per minute, and logs what holds growth back.
function EconomyService.flushIncome(self: any)
	for userId, meter in self.meters do
		if meter.earned > 0 then
			local session = self.ctx.sessions:get(userId)
			if session then
				self.ctx.analytics:economy(userId, "source", "coins", meter.earned, "production", session.profile.coins)
				local cause, level = self:growthWall(session.profile)
				self.ctx.analytics:log(userId, "growth_wall", { cause = cause, level = level })
			end
			meter.earned = 0
		end
	end
end

return EconomyService
