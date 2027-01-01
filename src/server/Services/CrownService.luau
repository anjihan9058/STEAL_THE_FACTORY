--!strict
-- Crowns for repeat winners and research-dust bounties for breaking them. Robots and private servers are excluded.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalogs = require(Shared.Catalogs)
local GrowthOps = require(script.Parent.Parent.Domain.GrowthOps)

local K = Config.Crown

local CrownService = {}
CrownService.__index = CrownService

function CrownService.new(ctx: any)
	return setmetatable({
		ctx = ctx,
		recent = {} :: { number }, -- winner userIds of recent valid rounds; 0 when nobody won
		crowns = {} :: { [number]: number },
		broken = nil :: { owner: number, by: number, at: number }?,
		paid = {} :: { [string]: boolean },
		signals = {} :: { [string]: number },
	}, CrownService)
end

function CrownService.level(self: any, userId: number?): number
	return if userId then self.crowns[userId] or 0 else 0
end

function CrownService.enabled(self: any): boolean
	return not self.ctx.env.private or self.ctx.flags:get("PrivateCompetitive")
end

function CrownService.roundEnded(self: any, winner: number?, ranking: { number }, round: any)
	self.broken = nil
	self.paid = {}
	if #ranking < K.MinHumans or not self:enabled() then
		return
	end
	local counted = if winner and not round.recovery then winner else 0
	if counted ~= 0 and self:level(counted) > 0 then
		local actor = self.ctx.actors["p:" .. string.format("%d", counted)]
		local session = self.ctx.sessions:get(counted)
		if actor and session then
			local title = "title_crown_" .. Catalogs.Seats[actor.seatId].key
			if not session.profile.cosmetics[title] then
				session.profile.cosmetics[title] = true
				self.ctx.sessions:touch(session)
				self.ctx.net:presentTo(counted, "toast", { key = "Crown.Title", tone = "good" })
			end
		end
	end
	table.insert(self.recent, counted)
	while #self.recent > K.Window do
		table.remove(self.recent, 1)
	end
	self.crowns = {}
	local wins: { [number]: number } = {}
	for _, userId in self.recent do
		if userId ~= 0 then
			wins[userId] = (wins[userId] or 0) + 1
		end
	end
	for userId, count in wins do
		if count >= 3 then
			self.crowns[userId] = math.min(count, 5) - 2
		end
	end
	self:watchPatterns(winner)
end

-- Two accounts swapping wins is logged and pauses bounties for that pair. It never bans anyone.
function CrownService.watchPatterns(self: any, winner: number?)
	if not winner or #self.recent < 4 then
		return
	end
	local a, b = self.recent[#self.recent], self.recent[#self.recent - 1]
	if a ~= 0 and b ~= 0 and a ~= b and self.recent[#self.recent - 2] == a and self.recent[#self.recent - 3] == b then
		local key = math.min(a, b) .. ":" .. math.max(a, b)
		self.signals[key] = (self.signals[key] or 0) + 1
		if self.signals[key] >= 3 then
			self.ctx.analytics:signal("alternating_wins", self.signals[key])
		end
	end
end

-- `cause` is how the owner lost the lever; `by` is the last person who hit or unseated them.
function CrownService.ownerLost(self: any, owner: any, by: any, now: number)
	if owner.kind == "human" and by and by.kind == "human" and self:level(owner.userId) > 0 then
		self.broken = { owner = owner.userId, by = by.userId, at = now }
	else
		self.broken = nil
	end
end

function CrownService.captured(self: any, actor: any, now: number)
	local broken = self.broken
	if not broken or actor.kind ~= "human" or actor.userId ~= broken.by or now - broken.at > K.StealWindowMs then
		return
	end
	self.broken = nil
	local owner = broken.owner
	local round = self.ctx.round.round
	local session = self.ctx.sessions:get(actor.userId)
	if not session or not round or round.recovery or not self:enabled() then
		return
	end
	local roundKey = round.id .. ":" .. actor.userId
	local pairKey = string.format("%d", owner)
	local utc = self.ctx.clock.utc()
	local last = session.profile.bountyPairs[pairKey]
	local low, high = math.min(owner, actor.userId), math.max(owner, actor.userId)
	if self.paid[roundKey] or (last and utc - last < K.PairCooldownSec) or (self.signals[low .. ":" .. high] or 0) >= 3 or not self.ctx.patterns:bountyAllowed(low, high) then
		return
	end
	local humans = 0
	for id, _ in self.ctx.capture.tallies do
		local other = self.ctx.actors[id]
		if other and other.kind == "human" then
			humans += 1
		end
	end
	if humans < K.MinHumans then
		return
	end
	local amount = (K.Bounty :: { [number]: number })[self:level(owner) + 2] or 0
	self.paid[roundKey] = true
	self.ctx.sessions:transact(session, function(profile: any): (boolean, string?)
		local take = GrowthOps.useWindow(profile, "bounty", GrowthOps.dayKey(utc), amount, K.DailyCap)
		for key, at in profile.bountyPairs do
			if utc - at >= K.PairCooldownSec then
				profile.bountyPairs[key] = nil
			end
		end
		profile.bountyPairs[pairKey] = utc
		profile.dust += take
		amount = take
		return true, nil
	end, true)
	if amount > 0 then
		self.ctx.net:presentTo(actor.userId, "toast", { key = "Crown.Bounty", args = { amount = amount }, tone = "good" })
		self.ctx.analytics:economy(actor.userId, "source", "dust", amount, "bounty", session.profile.dust)
	end
end

function CrownService.forget(self: any, userId: number)
	self.crowns[userId] = nil
end

return CrownService
