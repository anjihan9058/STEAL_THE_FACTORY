--!strict
-- Player management requests and the private state stream. Each request id is answered once and only once.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Types = require(Shared.Types)
local Config = require(Shared.Config)
local Balance = require(Shared.Balance)
local ItemOps = require(script.Parent.Parent.Domain.ItemOps)
local GrowthOps = require(script.Parent.Parent.Domain.GrowthOps)
local ProfileStore = require(script.Parent.Parent.Persistence.ProfileStore)

type Session = ProfileStore.Session
type Handler = (self: any, session: Session, p: { [string]: any }) -> (boolean, string?, any)

local InventoryService = {}
InventoryService.__index = InventoryService

local Handlers: { [string]: Handler } = {}
InventoryService.Handlers = Handlers

function InventoryService.new(ctx: any)
	return setmetatable({
		ctx = ctx,
		dirty = {} :: { [number]: boolean },
		sent = {} :: { [number]: { items: { [string]: string }, sections: { [string]: string } } },
		revs = {} :: { [number]: number },
		answers = {} :: { [number]: { order: { string }, byId: { [string]: any } } },
	}, InventoryService)
end

function InventoryService.deps(self: any): ItemOps.Deps
	return { uid = self.ctx.uid, utc = self.ctx.clock.utc() }
end

function InventoryService.changed(self: any, userId: number)
	self.dirty[userId] = true
end

function InventoryService.forget(self: any, userId: number)
	self.dirty[userId] = nil
	self.sent[userId] = nil
	self.answers[userId] = nil
	self.revs[userId] = nil
end

-- Private stream -------------------------------------------------------------------

local function signature(item: Types.Item): string
	return table.concat({
		item.catalogId,
		tostring(item.stars),
		item.mutation,
		item.source,
		if item.bound then "1" else "0",
		if item.favorite then "1" else "0",
		item.tradeHold or "",
		if item.noDust then "1" else "0",
	}, "|")
end

local function sections(self: any, session: Session): { [string]: any }
	local profile = session.profile
	local utc = self.ctx.clock.utc()
	local collection = {}
	for key in profile.collection do
		table.insert(collection, key)
	end
	table.sort(collection)
	return {
		slots = profile.slots,
		inbox = profile.inbox,
		upgrades = profile.upgrades,
		shards = profile.shards,
		collection = collection,
		cosmetics = profile.cosmetics,
		equipped = profile.equipped,
		settings = profile.settings,
		arena = profile.arena,
		season = profile.season,
		tickets = profile.tickets,
		entitlements = profile.entitlements,
		flags = profile.flags,
		goals = { tracked = profile.tracked, craftGoal = profile.craftGoal },
		limits = {
			capacity = Balance.storageCapacity(profile),
			slotCount = Balance.slotCount(profile),
			shardShop = GrowthOps.windowUsed(profile, "shardShop", GrowthOps.dayKey(utc)),
			arenaRewards = GrowthOps.windowUsed(profile, "arenaRewards", GrowthOps.dayKey(utc)),
			mineDust = GrowthOps.windowUsed(profile, "mineDust", GrowthOps.hourKey(utc)),
			trades = GrowthOps.windowUsed(profile, "trades", GrowthOps.dayKey(utc)),
			bounty = GrowthOps.windowUsed(profile, "bounty", GrowthOps.dayKey(utc)),
			activeMin = math.floor((profile.counters.activeSec or 0) / 60),
			lossStreak = profile.lossStreak,
			legendary = profile.legendaryWins,
			seasonEnds = GrowthOps.seasonEndsAt(utc),
		},
	}
end

function InventoryService.wallet(self: any, session: Session): { [string]: any }
	return {
		coins = session.profile.coins,
		milli = session.profile.coinsMilli,
		dust = session.profile.dust,
		rate = self.ctx.economy:rate(session.userId),
	}
end

-- Sends only what changed since the last message. `full` starts over for a client that missed something.
function InventoryService.push(self: any, session: Session, full: boolean)
	local previous = self.sent[session.userId]
	if full or not previous then
		previous = { items = {}, sections = {} }
		full = true
	end
	local items: { [string]: string } = {}
	local changed: { [string]: any } = {}
	local removed: { string } = {}
	for uid, item in session.profile.inventory do
		local text = signature(item)
		items[uid] = text
		if previous.items[uid] ~= text then
			changed[uid] = item
		end
	end
	for uid in previous.items do
		if not items[uid] then
			table.insert(removed, uid)
		end
	end
	local parts: { [string]: any } = {}
	local encoded: { [string]: string } = {}
	for name, value in sections(self, session) do
		encoded[name] = self.ctx.encode(value)
		if previous.sections[name] ~= encoded[name] then
			parts[name] = value
		end
	end
	self.sent[session.userId] = { items = items, sections = encoded }
	if next(changed) or #removed > 0 then
		self.revs[session.userId] = (self.revs[session.userId] or 0) + 1
	end
	self.ctx.net:to(session.userId, "PrivateDelta", {
		full = full,
		revision = session.profile.revision,
		inventoryRev = self.revs[session.userId] or 0,
		wallet = self:wallet(session),
		items = changed,
		removed = removed,
		parts = parts,
		status = session.status,
		utc = self.ctx.clock.utc(),
	})
end

function InventoryService.flush(self: any)
	for userId in self.dirty do
		local session = self.ctx.sessions:get(userId)
		if session then
			self:push(session, false)
		end
		self.dirty[userId] = nil
	end
end

-- Requests --------------------------------------------------------------------------

local KEEP_ANSWERS = 40

function InventoryService.manage(self: any, userId: number, p: { [string]: any })
	local session: Session? = self.ctx.sessions:get(userId)
	if not session then
		self.ctx.net:to(userId, "PrivateDelta", { reply = { requestId = p.requestId, ok = false, code = "loading", retry = true } })
		return
	end
	local answers = self.answers[userId]
	if not answers then
		answers = { order = {}, byId = {} }
		self.answers[userId] = answers
	end
	local known = answers.byId[p.requestId]
	if known then
		if known ~= true then
			self.ctx.net:to(userId, "PrivateDelta", { reply = known })
		end
		return
	end
	answers.byId[p.requestId] = true
	table.insert(answers.order, p.requestId)
	if #answers.order > KEEP_ANSWERS then
		answers.byId[table.remove(answers.order, 1) :: string] = nil
	end
	local handler = Handlers[p.op]
	local ok, code, data = false, "bad_op" :: string?, nil :: any
	if handler then
		ok, code, data = handler(self, session, p)
	end
	local reply = {
		requestId = p.requestId,
		op = p.op,
		ok = ok,
		code = code,
		retry = code == "saving_paused" or code == "save_failed" or code == "loading",
		data = data,
	}
	answers.byId[p.requestId] = reply
	self.ctx.net:to(userId, "PrivateDelta", { reply = reply })
end

-- A stale inventory revision means the player confirmed something other than what would now happen.
function InventoryService.spendGuard(self: any, session: Session, p: { [string]: any }): boolean
	return p.inventoryRev == nil or p.inventoryRev == (self.revs[session.userId] or 0)
end

Handlers.place = function(self: any, session: Session, p: any): (boolean, string?, any)
	local uid = if p.uidList then p.uidList[1] else nil
	if not uid or not p.slot then
		return false, "item_missing", nil
	end
	local ok, code = self.ctx.sessions:transact(session, function(profile: Types.Profile): (boolean, string?)
		return ItemOps.place(profile, uid, p.slot)
	end)
	if ok then
		local item = session.profile.inventory[uid]
		self.ctx.plots:publishUser(session.userId)
		self.ctx.sessions:progress(session.userId, "daily", "place", 1)
		self.ctx.analytics:funnel(session.userId, "placed", {
			catalogId = item.catalogId,
			source = item.source,
			cpsBand = self.ctx.analytics.band(self.ctx.economy:rate(session.userId) / 1_000),
		})
	end
	return ok, code, nil
end

Handlers.unplace = function(self: any, session: Session, p: any): (boolean, string?, any)
	local ok, code = self.ctx.sessions:transact(session, function(profile: Types.Profile): (boolean, string?)
		return ItemOps.unplace(profile, p.slot or 0)
	end)
	if ok then
		self.ctx.plots:publishUser(session.userId)
	end
	return ok, code, nil
end

Handlers.claimInbox = function(self: any, session: Session, p: any): (boolean, string?, any)
	local took = 0
	local ok, code = self.ctx.sessions:transact(session, function(profile: Types.Profile): (boolean, string?)
		local good, reason, count = ItemOps.claimInbox(profile, p.key or "", p.amount or 1, self:deps())
		took = count or 0
		return good, reason
	end)
	return ok, code, { count = took }
end

Handlers.recycle = function(self: any, session: Session, p: any): (boolean, string?, any)
	if not self:spendGuard(session, p) then
		return false, "stale", nil
	end
	local dust = 0
	local ok, code = self.ctx.sessions:transact(session, function(profile: Types.Profile): (boolean, string?)
		local good, reason, gained = ItemOps.recycle(profile, p.uidList)
		dust = gained or 0
		return good, reason
	end)
	if ok then
		self.ctx.analytics:economy(session.userId, "source", "dust", dust, "recycle", session.profile.dust)
		self.ctx.sessions:saveSoon(session)
	end
	return ok, code, { dust = dust }
end

Handlers.recycleInbox = function(self: any, session: Session, p: any): (boolean, string?, any)
	local dust = 0
	local ok, code = self.ctx.sessions:transact(session, function(profile: Types.Profile): (boolean, string?)
		local good, reason, gained = ItemOps.recycleInbox(profile, p.key or "", p.amount or 1)
		dust = gained or 0
		return good, reason
	end)
	if ok then
		self.ctx.analytics:economy(session.userId, "source", "dust", dust, "recycle", session.profile.dust)
		self.ctx.sessions:saveSoon(session)
	end
	return ok, code, { dust = dust }
end

Handlers.favorite = function(self: any, session: Session, p: any): (boolean, string?, any)
	local uid = if p.uidList then p.uidList[1] else ""
	return self.ctx.sessions:transact(session, function(profile: Types.Profile): (boolean, string?)
		return ItemOps.favorite(profile, uid, p.value == true)
	end)
end

Handlers.setting = function(self: any, session: Session, p: any): (boolean, string?, any)
	local defaults: any = session.profile.settings
	local current = defaults[p.key or ""]
	if current == nil or type(current) ~= type(p.value) then
		return false, "bad_setting", nil
	end
	local value = p.value
	if type(value) == "number" then
		value = math.clamp(value, 0, 1)
	elseif p.key == "language" and not (value == "auto" or value == "ko" or value == "en") then
		return false, "bad_setting", nil
	elseif p.key == "reducedVfx" and not (value == "auto" or value == "on" or value == "off") then
		return false, "bad_setting", nil
	end
	defaults[p.key] = value
	self.ctx.sessions:touch(session)
	return true, nil, nil
end

Handlers.track = function(self: any, session: Session, p: any): (boolean, string?, any)
	local id = p.recipeId
	if id ~= nil and not self.ctx.catalogs.producer(id) then
		return false, "not_craftable", nil
	end
	session.profile.tracked = id
	self.ctx.sessions:touch(session)
	return true, nil, nil
end

Handlers.craftGoal = function(self: any, session: Session, p: any): (boolean, string?, any)
	local id = p.recipeId
	if id ~= nil and Balance.shardCost(id) == nil then
		return false, "not_craftable", nil
	end
	session.profile.craftGoal = id
	self.ctx.sessions:touch(session)
	return true, nil, nil
end

Handlers.sortPreset = function(_self: any, session: Session, p: any): (boolean, string?, any)
	if not session.profile.entitlements.P04 then
		return false, "not_owned", nil
	end
	local index = p.amount or 1
	if index > 3 or type(p.value) ~= "string" then
		return false, "bad_setting", nil
	end
	session.profile.equipped["preset" .. index] = p.value
	return true, nil, nil
end

Handlers.ready = function(self: any, session: Session, p: any): (boolean, string?, any)
	self.ctx.hooks.clientReady(session.userId, p.key)
	return true, nil, nil
end

Handlers.tutorial = function(self: any, session: Session, p: any): (boolean, string?, any)
	if p.key == "skip" or p.key == "done" then
		session.profile.flags.tutorialClosed = true
		self.ctx.sessions:touch(session)
		self.ctx.analytics:log(session.userId, "tutorial_claim", { elapsed = self.ctx.analytics:elapsed(session.userId), skipped = p.key == "skip" })
		return true, nil, nil
	elseif p.key == "open" then
		session.profile.flags.tutorialClosed = nil :: any
		self.ctx.sessions:touch(session)
		return true, nil, nil
	end
	return false, "bad_op", nil
end

Handlers.recall = function(self: any, session: Session, _p: any): (boolean, string?, any)
	local actor = self.ctx.hooks.actorOf(session.userId)
	if not actor then
		return false, "cannot_act", nil
	end
	return self.ctx.combat:startRecall(actor, self.ctx.clock.now())
end

Handlers.recallCancel = function(self: any, session: Session, _p: any): (boolean, string?, any)
	local actor = self.ctx.hooks.actorOf(session.userId)
	if actor then
		self.ctx.combat:cancelRecall(actor)
	end
	return true, nil, nil
end

Handlers.gearChoice = function(self: any, session: Session, p: any): (boolean, string?, any)
	local actor = self.ctx.hooks.actorOf(session.userId)
	if not actor then
		return false, "cannot_act", nil
	end
	return self.ctx.nodes:chooseGear(actor, p.key, self.ctx.clock.now())
end

Handlers.arenaLoadout = function(self: any, session: Session, p: any): (boolean, string?, any)
	return self.ctx.arena:setLoadout(session.userId, p.uidList or {})
end

Handlers.arenaJoin = function(self: any, session: Session, _p: any): (boolean, string?, any)
	if not self.ctx.flags:get("ArenaEnabled") then
		return false, "arena_off", nil
	end
	return self.ctx.arena:join(session.userId)
end

Handlers.arenaLeave = function(self: any, session: Session, _p: any): (boolean, string?, any)
	self.ctx.arena:leave(session.userId)
	return true, nil, nil
end

Handlers.arenaWatch = function(self: any, session: Session, p: any): (boolean, string?, any)
	if p.amount == nil then
		return true, nil, self.ctx.arena:summary()
	end
	return self.ctx.arena:watch(session.userId, p.amount)
end

Handlers.ranking = function(self: any, _session: Session, p: any): (boolean, string?, any)
	local rows = self.ctx.season:list(p.key or "")
	if not rows then
		return false, "bad_op", nil
	end
	return true, nil, { board = p.key, rows = rows }
end

Handlers.shopOpen = function(self: any, session: Session, p: any): (boolean, string?, any)
	self.ctx.analytics:log(session.userId, "shop_open", { entry = p.key })
	return true, nil, self.ctx.commerce:view(session.userId)
end

Handlers.shopPreview = function(self: any, session: Session, p: any): (boolean, string?, any)
	self.ctx.analytics:log(session.userId, "shop_preview", { sku = p.key })
	return true, nil, nil
end

Handlers.promptSku = function(self: any, session: Session, p: any): (boolean, string?, any)
	self.ctx.analytics:log(session.userId, "shop_prompt", { sku = p.key })
	return self.ctx.commerce:prompt(session.userId, p.key)
end

Handlers.ticketUse = function(self: any, session: Session, p: any): (boolean, string?, any)
	return self.ctx.commerce:useTicket(session.userId, p.key, p.requestId, p.uidList)
end

-- Test tools exist only where the environment explicitly allows them.
Handlers.qa = function(self: any, session: Session, p: any): (boolean, string?, any)
	if not self.ctx.env.testTools or not self.ctx.qa then
		return false, "bad_op", nil
	end
	return self.ctx.qa:run(session, p)
end

InventoryService.MaxUids = Config.Net.MaxUids

return InventoryService
