--!strict
-- One-to-one exchanges of freely earned producers. The journal decides; both profiles follow it exactly once.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Types = require(Shared.Types)
local Config = require(Shared.Config)
local Balance = require(Shared.Balance)
local Table = require(Shared.Table)
local ItemOps = require(script.Parent.Parent.Domain.ItemOps)
local GrowthOps = require(script.Parent.Parent.Domain.GrowthOps)
local TradeJournal = require(script.Parent.Parent.Persistence.TradeJournal)

local T = Config.Trade

type Deal = {
	id: string,
	users: { number },
	offers: { [number]: { string } },
	revision: number,
	confirmed: { [number]: boolean },
	final: { [number]: boolean },
	state: "asked" | "open" | "review" | "settling",
	reviewUntil: number,
	expiresAt: number,
}

local TradeService = {}
TradeService.__index = TradeService

function TradeService.new(ctx: any)
	return setmetatable({
		ctx = ctx,
		deals = {} :: { [string]: Deal },
		byUser = {} :: { [number]: string },
		blocked = {} :: { [string]: boolean },
		asked = {} :: { [string]: number },
		settling = {} :: { [string]: boolean },
		waiting = {} :: { [string]: number },
		failpoint = nil :: ((string) -> ())?, -- crash injection for tests
	}, TradeService)
end

local function mark(self: any, stage: string)
	local hook: ((string) -> ())? = self.failpoint
	if hook then
		hook(stage)
	end
end

-- Rules ------------------------------------------------------------------------

function TradeService.tradeable(profile: Types.Profile, item: Types.Item): boolean
	return (item.source == "central" or item.source == "node")
		and not item.bound
		and not item.favorite
		and not item.noDust
		and item.tradeHold == nil
		and ItemOps.slotOf(profile, item.uid) == nil
end

function TradeService.allowed(self: any, userId: number): (boolean, string?)
	if not self.ctx.flags:get("TradeEnabled") or self.ctx.env.private then
		return false, "trade_off"
	end
	if self.ctx.ops:tradesClosed() then
		return false, "maintenance"
	end
	local session = self.ctx.sessions:get(userId)
	if not session or session.status ~= "ready" then
		return false, "saving_paused"
	end
	if self.ctx.platform:tradePolicy(userId) ~= true then
		return false, "trade_policy"
	end
	local profile: Types.Profile = session.profile
	if not profile.settings.tradeOptIn then
		return false, "trade_opt_in"
	end
	if Balance.uniqueCount(profile) < T.MinUnique then
		return false, "trade_collection"
	end
	if (profile.counters.activeSec or 0) < T.MinActiveSec then
		return false, "trade_playtime"
	end
	if GrowthOps.windowUsed(profile, "trades", GrowthOps.dayKey(self.ctx.clock.utc())) >= T.DailyLimit then
		return false, "daily_limit"
	end
	if ItemOps.inboxBlocked(profile) then
		return false, "inbox_crowded"
	end
	return true, nil
end

-- View ---------------------------------------------------------------------------

local function sheet(self: any, userId: number, uids: { string }): { any }
	local session = self.ctx.sessions:get(userId)
	local rows = {}
	if session then
		for _, uid in uids do
			local item = session.profile.inventory[uid]
			if item then
				table.insert(rows, {
					uid = uid,
					catalogId = item.catalogId,
					stars = item.stars,
					mutation = item.mutation,
					source = item.source,
					bound = item.bound,
					rate = Balance.itemRateMilli(item.catalogId, item.stars, item.mutation),
				})
			end
		end
	end
	return rows
end

local function push(self: any, deal: Deal)
	for side, userId in deal.users do
		local other = deal.users[3 - side]
		local seat = self.ctx.plots:seatOf(other)
		self.ctx.net:presentTo(userId, "trade", {
			id = deal.id,
			state = deal.state,
			revision = deal.revision,
			asker = side == 1,
			other = if seat then self.ctx.actors[seat.actorId].name else "",
			mine = sheet(self, userId, deal.offers[userId] or {}),
			theirs = sheet(self, other, deal.offers[other] or {}),
			iConfirmed = deal.confirmed[userId] == true,
			theyConfirmed = deal.confirmed[other] == true,
			iFinal = deal.final[userId] == true,
			reviewMs = math.max(0, deal.reviewUntil - self.ctx.clock.now()),
		})
	end
end

local function close(self: any, deal: Deal, code: string)
	self.deals[deal.id] = nil
	for _, userId in deal.users do
		if self.byUser[userId] == deal.id then
			self.byUser[userId] = nil
		end
		self.ctx.net:presentTo(userId, "trade", { id = deal.id, state = "closed", code = code })
	end
	self.ctx.analytics:log(0, "trade_state", { stage = "closed", errorCode = code })
end

-- Requests -------------------------------------------------------------------------

function TradeService.request(self: any, userId: number, target: number?): (boolean, string?)
	if not target or target == userId or not self.ctx.plots:seatOf(target) then
		return false, "no_target"
	end
	local ok, reason = self:allowed(userId)
	if not ok then
		return false, reason
	end
	if not self:allowed(target) then
		return false, "trade_target_off"
	end
	if self.blocked[target .. ">" .. userId] then
		return false, "trade_target_off"
	end
	if self.byUser[userId] or self.byUser[target] then
		return false, "trade_busy"
	end
	if not self.ctx.patterns:tradeAllowed(userId, target) then
		return false, "trade_pause"
	end
	local now = self.ctx.clock.now()
	local key = userId .. ">" .. target
	if now < (self.asked[key] or 0) then
		return false, "cooldown"
	end
	self.asked[key] = now + T.RequestMs * 2
	local deal: Deal = {
		id = self.ctx.uid(),
		users = { userId, target },
		offers = {},
		revision = 1,
		confirmed = {},
		final = {},
		state = "asked",
		reviewUntil = 0,
		expiresAt = now + T.RequestMs,
	}
	self.deals[deal.id] = deal
	self.byUser[userId] = deal.id
	self.byUser[target] = deal.id
	push(self, deal)
	self.ctx.analytics:log(0, "trade_state", { stage = "asked" })
	return true, nil
end

local function resetAgreement(deal: Deal)
	deal.confirmed = {}
	deal.final = {}
	deal.reviewUntil = 0
	deal.state = "open"
	deal.revision += 1
end

function TradeService.offer(self: any, deal: Deal, userId: number, uids: { string }?): (boolean, string?)
	local session = self.ctx.sessions:get(userId)
	local list = uids or {}
	if not session or #list > T.MaxItems then
		return false, "trade_items"
	end
	local seen = {}
	for _, uid in list do
		local item = session.profile.inventory[uid]
		if not item or seen[uid] or not TradeService.tradeable(session.profile, item) then
			return false, "trade_items"
		end
		seen[uid] = true
	end
	if not ItemOps.keepsOne(session.profile, #list) then
		return false, "last_producer"
	end
	deal.offers[userId] = table.clone(list)
	resetAgreement(deal)
	return true, nil
end

function TradeService.handle(self: any, userId: number, payload: { [string]: any }): (boolean, string?)
	local op = payload.op
	local now = self.ctx.clock.now()
	if op == "request" then
		return self:request(userId, payload.target)
	elseif op == "block" or op == "unblock" then
		if payload.target then
			self.blocked[userId .. ">" .. payload.target] = if op == "block" then true else nil
			local deal: Deal? = self.deals[self.byUser[userId] or ""]
			if op == "block" and deal and deal.state ~= "settling" and table.find(deal.users, payload.target) then
				close(self, deal, "cancelled")
			end
		end
		return true, nil
	end
	local deal: Deal? = self.deals[payload.tradeId or ""]
	if not deal or not table.find(deal.users, userId) then
		return false, "trade_gone"
	end
	if deal.state == "settling" then
		return false, "trade_settling"
	end
	if op == "cancel" or op == "decline" then
		close(self, deal, "cancelled")
		return true, nil
	elseif op == "accept" then
		if deal.state ~= "asked" or deal.users[2] ~= userId then
			return false, "trade_gone"
		end
		deal.state = "open"
		deal.expiresAt = now + T.IdleMs
		push(self, deal)
		return true, nil
	end
	if deal.state == "asked" then
		return false, "trade_gone"
	end
	if payload.revision ~= deal.revision then
		push(self, deal)
		return false, "trade_changed"
	end
	deal.expiresAt = now + T.IdleMs
	if op == "offer" then
		local ok, reason = self:offer(deal, userId, payload.uids)
		if not ok then
			return false, reason
		end
	elseif op == "confirm" then
		local a, b = deal.users[1], deal.users[2]
		if #(deal.offers[a] or {}) + #(deal.offers[b] or {}) == 0 then
			return false, "nothing_selected"
		end
		deal.confirmed[userId] = true
		if deal.confirmed[a] and deal.confirmed[b] and deal.state ~= "review" then
			deal.state = "review"
			deal.reviewUntil = now + T.ReviewMs
		end
	elseif op == "finalize" then
		if deal.state ~= "review" or now < deal.reviewUntil then
			return false, "trade_review"
		end
		deal.final[userId] = true
		if deal.final[deal.users[1]] and deal.final[deal.users[2]] then
			deal.state = "settling"
			push(self, deal)
			task.spawn(function()
				self:settle(deal)
			end)
			return true, nil
		end
	else
		return false, "bad_op"
	end
	push(self, deal)
	return true, nil
end

-- Settlement ---------------------------------------------------------------------------

local function unlock(profile: Types.Profile, tradeId: string)
	for _, item in profile.inventory do
		if item.tradeHold == tradeId then
			item.tradeHold = nil
		end
	end
	profile.pendingTrades[tradeId] = nil :: any
end

-- Outgoing and incoming items change in the same profile update, guarded by the applied mark.
function TradeService.applySide(self: any, record: TradeJournal.Record, side: number): boolean
	local userId = record.users[side]
	local session = self.ctx.sessions:get(userId)
	if not session then
		return false
	end
	local utc = self.ctx.clock.utc()
	local ok = self.ctx.sessions:transact(session, function(profile: Types.Profile): (boolean, string?)
		if profile.appliedTrades[record.tradeId] == nil then
			for _, item in record.items[side] do
				profile.inventory[item.uid] = nil
			end
			for _, item in record.items[3 - side] do
				local copy: Types.Item = Table.deepCopy(item)
				copy.tradeHold = nil
				copy.favorite = false
				ItemOps.discover(profile, copy)
				profile.collection["traded:" .. copy.catalogId] = true
				if ItemOps.hasRoom(profile) then
					profile.inventory[copy.uid] = copy
				else
					ItemOps.toInbox(profile, copy :: any, 1, { uid = self.ctx.uid, utc = utc })
				end
			end
			profile.appliedTrades[record.tradeId] = utc
			GrowthOps.useWindow(profile, "trades", GrowthOps.dayKey(utc), 1, T.DailyLimit)
		end
		unlock(profile, record.tradeId)
		-- Stays listed until the journal knows this side is done, so a lost reply is asked again later.
		profile.pendingTrades[record.tradeId] = "applied"
		return true, nil
	end, true)
	if not ok then
		return false
	end
	mark(self, "applied_memory_" .. side)
	if not self.ctx.sessions:saveNow(session) then
		return false
	end
	mark(self, "applied_saved_" .. side)
	self.ctx.plots:publishUser(userId)
	if not self.ctx.tradeJournal:markApplied(record.tradeId, side) then
		return false
	end
	session.profile.pendingTrades[record.tradeId] = nil :: any
	self.ctx.sessions:touch(session)
	return true
end

local function releaseSide(self: any, userId: number, tradeId: string): boolean
	local session = self.ctx.sessions:get(userId)
	if not session then
		return false
	end
	local ok = self.ctx.sessions:transact(session, function(profile: Types.Profile): (boolean, string?)
		unlock(profile, tradeId)
		return true, nil
	end, true)
	return ok and self.ctx.sessions:saveNow(session)
end

-- Keeps asking until storage gives a definite answer. An unknown answer never counts as either outcome.
local function decide(self: any, tradeId: string, want: "commit" | "abort"): TradeJournal.State?
	for attempt = 1, 30 do
		local state = self.ctx.tradeJournal:decide(tradeId, want, self.ctx.clock.utc())
		if state then
			return state
		end
		task.wait(math.min(8, attempt))
	end
	return nil
end

function TradeService.settle(self: any, deal: Deal)
	local a, b = deal.users[1], deal.users[2]
	local sessions = { self.ctx.sessions:get(a), self.ctx.sessions:get(b) }
	if not sessions[1] or not sessions[2] then
		close(self, deal, "cancelled")
		return
	end
	-- Everything is checked again with the live profiles before the first write.
	for side, userId in deal.users do
		local ok, reason = self:allowed(userId)
		if not ok then
			close(self, deal, reason or "cancelled")
			return
		end
		for _, uid in deal.offers[userId] or {} do
			local item = sessions[side].profile.inventory[uid]
			if not item or not TradeService.tradeable(sessions[side].profile, item) then
				close(self, deal, "trade_items")
				return
			end
		end
	end
	local record: TradeJournal.Record = {
		tradeId = deal.id,
		state = "intent",
		createdAt = self.ctx.clock.utc(),
		decidedAt = 0,
		users = { a, b },
		items = { {}, {} },
		prepared = { false, false },
		applied = { false, false },
	}
	for side, userId in deal.users do
		local uids = table.clone(deal.offers[userId] or {})
		table.sort(uids)
		for _, uid in uids do
			table.insert(record.items[side], Table.deepCopy(sessions[side].profile.inventory[uid]))
		end
	end
	self.settling[deal.id] = true
	local finished = false
	-- A crash in here is exactly what recovery is for, so the error is kept local.
	local good, problem = xpcall(function(): ...any
		if not self.ctx.tradeJournal:open(record) then
			close(self, deal, "save_failed")
			finished = true
			return
		end
		mark(self, "intent")
		local prepared = true
		local first = if a < b then 1 else 2
		for _, side in { first, 3 - first } do
			local session = sessions[side]
			local locked = self.ctx.sessions:transact(session, function(profile: Types.Profile): (boolean, string?)
				for _, item in record.items[side] do
					local live = profile.inventory[item.uid]
					if not live or not TradeService.tradeable(profile, live) then
						return false, "trade_items"
					end
				end
				for _, item in record.items[side] do
					(profile.inventory[item.uid] :: Types.Item).tradeHold = deal.id
				end
				profile.pendingTrades[deal.id] = "intent"
				return true, nil
			end)
			mark(self, "locked_" .. side)
			if not locked or not self.ctx.sessions:saveNow(session) or not self.ctx.tradeJournal:prepare(deal.id, side) then
				prepared = false
				break
			end
			mark(self, "prepared_" .. side)
		end
		local state = decide(self, deal.id, if prepared then "commit" else "abort")
		mark(self, "decided")
		if state == "commit" or state == "closed" then
			for side = 1, 2 do
				self:applySide(record, side)
			end
			self.ctx.patterns:traded(a, b, #record.items[1] == 0 or #record.items[2] == 0)
			close(self, deal, "done")
		elseif state == "abort" then
			for _, userId in deal.users do
				releaseSide(self, userId, deal.id)
			end
			close(self, deal, "aborted")
		else
			close(self, deal, "pending")
		end
		finished = true
		return
	end, debug.traceback)
	self.settling[deal.id] = nil
	if not good and not finished then
		self.ctx.analytics:saveError("trade", 0, "settle_interrupted")
		self.deals[deal.id] = nil
		for _, userId in deal.users do
			if self.byUser[userId] == deal.id then
				self.byUser[userId] = nil
			end
		end
		if not self.failpoint then
			warn("[STF] trade settlement stopped: " .. tostring(problem))
		end
	end
end

-- Resolves unfinished trades from the journal. Runs on join and every few seconds afterwards.
function TradeService.recover(self: any, session: any)
	for tradeId in table.clone(session.profile.pendingTrades) do
		if not self.settling[tradeId] then
			local ok, record = self.ctx.tradeJournal:read(tradeId)
			if ok and record == nil then
				releaseSide(self, session.userId, tradeId)
			elseif ok and record then
				local state: TradeJournal.State? = record.state
				if state == "intent" then
					state = self.ctx.tradeJournal:decide(tradeId, "abort", self.ctx.clock.utc())
				end
				local side = table.find(record.users, session.userId) or 1
				if state == "commit" or state == "closed" then
					self:applySide(record, side)
				elseif state == "abort" then
					releaseSide(self, session.userId, tradeId)
				end
				local key = tradeId .. ":" .. session.userId
				if session.profile.pendingTrades[tradeId] and self.ctx.clock.utc() - record.createdAt > T.StuckAlertSec and not self.waiting[key] then
					self.waiting[key] = 1
					self.ctx.analytics:saveError("trade", 0, "stuck")
				end
			end
		end
	end
end

function TradeService.step(self: any, now: number)
	for _, deal in self.deals do
		if deal.state ~= "settling" and now >= deal.expiresAt then
			close(self, deal, "expired")
		end
	end
end

function TradeService.playerLeft(self: any, userId: number)
	local deal: Deal? = self.deals[self.byUser[userId] or ""]
	if deal and deal.state ~= "settling" then
		close(self, deal, "cancelled")
	end
end

return TradeService
