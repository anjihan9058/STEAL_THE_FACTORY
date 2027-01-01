--!strict
-- Registers participants, writes the round journal first, then applies each entry exactly once per profile.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Types = require(Shared.Types)
local Config = require(Shared.Config)
local Balance = require(Shared.Balance)
local ItemOps = require(script.Parent.Parent.Domain.ItemOps)

type Entry = Types.RewardEntry

local RewardService = {}
RewardService.__index = RewardService

function RewardService.new(ctx: any)
	return setmetatable({
		ctx = ctx,
		registered = {} :: { [string]: { [number]: "saving" | "ready" | "failed" } },
		committing = 0,
	}, RewardService)
end

-- Saves a reference to this round before the player can be paid by it.
function RewardService.register(self: any, userId: number, roundId: string)
	local round = self.registered[roundId]
	if not round then
		round = {}
		self.registered[roundId] = round
	end
	if round[userId] and round[userId] ~= "failed" then
		return
	end
	local session = self.ctx.sessions:get(userId)
	if not session then
		return
	end
	round[userId] = "saving"
	session.profile.roundRefs[roundId] = self.ctx.clock.utc()
	self.ctx.sessions:touch(session)
	task.spawn(function()
		local ok = self.ctx.sessions:saveNow(session)
		round[userId] = if ok then "ready" else "failed"
	end)
end

local function waitRegistered(self: any, roundId: string, userId: number): boolean
	local round = self.registered[roundId] or {}
	local waited = 0
	while round[userId] == "saving" and waited < 20 do
		waited += task.wait(0.1)
	end
	return round[userId] == "ready"
end

-- Applies every unapplied entry and its marks in one profile change.
function RewardService.applyTo(self: any, profile: Types.Profile, entries: { Entry }, utc: number): { any }
	local given = {}
	for _, entry in entries do
		if profile.appliedRewards[entry.rewardId] == nil then
			profile.appliedRewards[entry.rewardId] = utc
			local where = "wallet"
			if entry.kind == "product" and entry.catalogId then
				where = ItemOps.grant(profile, {
					catalogId = entry.catalogId,
					mutation = entry.mutation,
					source = "central",
				}, { uid = self.ctx.uid, utc = utc })
				local producer = self.ctx.catalogs.producer(entry.catalogId)
				if producer and (producer.tier == "legendary" or producer.tier == "mythic" or producer.tier == "secret") then
					table.insert(profile.legendaryWins, utc)
					while #profile.legendaryWins > 12 do
						table.remove(profile.legendaryWins, 1)
					end
				end
				profile.counters.centralWins = (profile.counters.centralWins or 0) + 1
			elseif entry.kind == "shards" and entry.catalogId then
				profile.shards[entry.catalogId] = (profile.shards[entry.catalogId] or 0) + entry.amount
			elseif entry.kind == "dust" then
				profile.dust += entry.amount
			elseif entry.kind == "coins" then
				Balance.addMilli(profile, entry.amount * 1_000)
			end
			table.insert(given, {
				kind = entry.kind,
				catalogId = entry.catalogId,
				mutation = entry.mutation,
				amount = entry.amount,
				place = entry.place,
				reason = entry.reason,
				where = where,
			})
		end
	end
	return given
end

local function entriesFor(entries: { Entry }, userId: number): { Entry }
	local mine = {}
	for _, entry in entries do
		if entry.userId == userId then
			table.insert(mine, entry)
		end
	end
	return mine
end

local function settle(self: any, roundId: string, userId: number, mine: { Entry }, meta: any): boolean
	local session = self.ctx.sessions:get(userId)
	if not session or session.status == "released" or session.status == "lost" then
		return false -- the journal and the saved reference pay this out on the next join
	end
	local utc = self.ctx.clock.utc()
	local given: { any } = {}
	local ok = self.ctx.sessions:transact(session, function(profile: Types.Profile): (boolean, string?)
		given = self:applyTo(profile, mine, utc)
		profile.roundRefs[roundId] = nil :: any
		profile.counters.rounds = (profile.counters.rounds or 0) + 1
		return true, nil
	end, true)
	if not ok then
		return false
	end
	self.ctx.net:presentTo(userId, "rewardPending", { roundId = roundId })
	local saved = self.ctx.sessions:saveNow(session)
	while not saved and session.status ~= "released" and session.status ~= "lost" do
		task.wait(5)
		saved = self.ctx.sessions:saveNow(session)
	end
	if saved and #given > 0 then
		self.ctx.net:presentTo(userId, "rewarded", {
			roundId = roundId,
			rewards = given,
			recovery = meta.recovery,
			kind = meta.kind,
		})
		self.ctx.hooks.rewarded(userId, given, meta)
	end
	return saved
end

function RewardService.commitRound(self: any, roundId: string, entries: { Entry }, meta: any)
	self.committing += 1
	task.spawn(function()
		local payable: { Entry } = {}
		local checked: { [number]: boolean } = {}
		for _, entry in entries do
			if checked[entry.userId] == nil then
				checked[entry.userId] = waitRegistered(self, roundId, entry.userId)
				if not checked[entry.userId] then
					self.ctx.analytics:saveError("reward", 0, "not_registered")
					self.ctx.net:presentTo(entry.userId, "toast", { key = "Save.RewardFailed", tone = "warn" })
				end
			end
			if checked[entry.userId] then
				table.insert(payable, entry)
			end
		end
		if #payable > 0 then
			local utc = self.ctx.clock.utc()
			local written = false
			for attempt = 0, #Config.Save.RetryDelaysSec do
				if attempt > 0 then
					task.wait(Config.Save.RetryDelaysSec[attempt])
				end
				written = self.ctx.roundJournal:write(roundId, utc, payable)
				if written then
					break
				end
				self.ctx.analytics:saveError("journal", attempt, "write_failed")
			end
			if written then
				local pending = 0
				local applied: { number } = {}
				for userId, good in checked do
					if good then
						pending += 1
						task.spawn(function()
							if settle(self, roundId, userId, entriesFor(payable, userId), meta) then
								table.insert(applied, userId)
							end
							pending -= 1
						end)
					end
				end
				while pending > 0 do
					task.wait(0.1)
				end
				if #applied > 0 then
					self.ctx.roundJournal:ack(roundId, applied)
				end
			else
				for userId in checked do
					self.ctx.net:presentTo(userId, "toast", { key = "Save.RewardFailed", tone = "warn" })
				end
			end
		end
		-- People who only registered drop the reference with their next save.
		for userId in self.registered[roundId] or {} do
			if not checked[userId] then
				local session = self.ctx.sessions:get(userId)
				if session and session.profile.roundRefs[roundId] then
					session.profile.roundRefs[roundId] = nil :: any
					self.ctx.sessions:touch(session)
				end
			end
		end
		self.registered[roundId] = nil
		self.committing -= 1
	end)
end

-- Finishes anything a previous server left behind. Only journalled results are paid; nothing is guessed.
function RewardService.recover(self: any, session: any)
	local utc = self.ctx.clock.utc()
	for roundId, savedAt in table.clone(session.profile.roundRefs) do
		if not self.registered[roundId] then
			local ok, record = self.ctx.roundJournal:read(roundId)
			if ok and record then
				local mine = entriesFor(record.entries, session.userId)
				if settle(self, roundId, session.userId, mine, { recovery = false, kind = "recovered", humans = 0 }) then
					self.ctx.roundJournal:ack(roundId, { session.userId })
				end
			elseif ok and utc - savedAt > Config.Rewards.StaleRefSec then
				session.profile.roundRefs[roundId] = nil
				self.ctx.sessions:touch(session)
				self.ctx.analytics:saveError("reward", 0, "unresolved_round_dropped")
			end
		end
	end
	-- Marks may go only once no reference can bring the same reward back.
	for rewardId, at in table.clone(session.profile.appliedRewards) do
		local roundId = string.match(rewardId, "^(.-)/") or ""
		if utc - at > Config.Rewards.AppliedKeepSec and session.profile.roundRefs[roundId] == nil then
			session.profile.appliedRewards[rewardId] = nil
		end
	end
end

-- Small non-central grants: one id, one mark, one profile change.
function RewardService.grantOnce(self: any, userId: number, rewardId: string, entry: any, source: string): { any }?
	local session = self.ctx.sessions:get(userId)
	if not session then
		return nil
	end
	local given: { any }? = nil
	self.ctx.sessions:transact(session, function(profile: Types.Profile): (boolean, string?)
		if profile.appliedRewards[rewardId] then
			return false, "already_applied"
		end
		profile.appliedRewards[rewardId] = self.ctx.clock.utc()
		if entry.kind == "product" then
			local where = ItemOps.grant(profile, { catalogId = entry.catalogId, mutation = "normal", source = "node" }, {
				uid = self.ctx.uid,
				utc = self.ctx.clock.utc(),
			})
			given = { { kind = "product", catalogId = entry.catalogId, mutation = "normal", amount = 1, where = where, place = 1, reason = source } }
		elseif entry.kind == "dust" then
			profile.dust += entry.amount
			given = { { kind = "dust", amount = entry.amount, where = "wallet", place = 1, reason = source } }
		elseif entry.kind == "coins" then
			Balance.addMilli(profile, entry.amount * 1_000)
			given = { { kind = "coins", amount = entry.amount, where = "wallet", place = 1, reason = source } }
		end
		return true, nil
	end, true)
	if given then
		self.ctx.hooks.sourceGain(userId, given, source)
	end
	return given
end

return RewardService
