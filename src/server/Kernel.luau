--!strict
-- Wires every service to injected ports and runs the fixed server step. Knows nothing about Roblox instances,
-- so the same object runs in Studio, on live servers and in the command-line tests.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalogs = require(Shared.Catalogs)
local WorldLayout = require(Shared.WorldLayout)
local Remotes = require(Shared.Remotes)
local RateLimiter = require(Shared.RateLimiter)
local Rng = require(Shared.Rng)

local Actor = require(script.Parent.Actors.Actor)
local Bodies = require(script.Parent.Actors.Bodies)
local RoundJournal = require(script.Parent.Persistence.RoundJournal)
local TradeJournal = require(script.Parent.Persistence.TradeJournal)
local MemoryStore = require(script.Parent.Persistence.MemoryStore)
local Services = script.Parent.Services
local AnalyticsService = require(script.Parent.Metrics.AnalyticsService)
local FlagService = require(Services.FlagService)
local OpsService = require(Services.OpsService)
local SessionService = require(Services.SessionService)
local PlotService = require(Services.PlotService)
local EconomyService = require(Services.EconomyService)
local InventoryService = require(Services.InventoryService)
local ResearchService = require(Services.ResearchService)
local CollectionService = require(Services.CollectionService)
local StatusService = require(Services.StatusService)
local CombatService = require(Services.CombatService)
local MovementService = require(Services.MovementService)
local CaptureService = require(Services.CaptureService)
local RoundService = require(Services.RoundService)
local RewardService = require(Services.RewardService)
local StreakService = require(Services.StreakService)
local CrownService = require(Services.CrownService)
local PatternService = require(Services.PatternService)
local BotService = require(Services.BotService)
local NodeService = require(Services.NodeService)
local EventService = require(Services.EventService)
local ArenaService = require(Services.ArenaService)
local TradeService = require(Services.TradeService)
local CommerceService = require(Services.CommerceService)
local SeasonService = require(Services.SeasonService)
local BroadcastService = require(Services.BroadcastService)
local QaService = require(Services.QaService)

type Actor = Actor.Actor

export type Env = {
	name: string, -- dev | stage | live
	private: boolean, -- private practice server: nothing is saved
	testTools: boolean,
	language: string,
	skuOverride: { [string]: number }?,
}

export type Ports = {
	env: Env,
	job: string,
	seed: number,
	clock: { now: () -> number, utc: () -> number },
	store: MemoryStore.Store,
	opsStore: MemoryStore.Store,
	boards: any,
	platform: any,
	world: any,
	net: { send: (self: any, userId: number?, name: string, payload: any) -> () },
	commerce: any,
	analytics: any,
	encode: (any) -> string,
	uid: () -> string,
}

local Kernel = {}
Kernel.__index = Kernel

local function makeNet(port: any): any
	local net = { eventId = 0, sent = 0 }
	function net.to(self: any, userId: number, name: string, payload: any)
		self.sent += 1
		port:send(userId, name, payload)
	end
	function net.all(self: any, name: string, payload: any)
		self.sent += 1
		port:send(nil, name, payload)
	end
	function net.present(self: any, effectId: string, anchors: any)
		self.eventId += 1
		port:send(nil, "Presentation", { eventId = self.eventId, effectId = effectId, anchors = anchors })
	end
	function net.presentTo(self: any, userId: number, effectId: string, anchors: any)
		self.eventId += 1
		port:send(userId, "Presentation", { eventId = self.eventId, effectId = effectId, anchors = anchors })
	end
	return net
end

local function makeHooks(ctx: any): any
	local hooks = { ownerHit = nil :: { by: string, at: number }?, lastRound = {} :: { [number]: boolean } }

	function hooks.actorOf(userId: number): Actor?
		return ctx.actors[Actor.humanId(userId)]
	end

	function hooks.interrupted(actor: Actor, cause: string)
		ctx.capture:interrupt(actor, cause)
		ctx.nodes:interrupt(actor)
		ctx.combat:cancelRecall(actor)
	end

	function hooks.isCapturing(actor: Actor): boolean
		return ctx.capture:isBusy(actor.actorId)
	end

	function hooks.hurt(attacker: Actor, target: Actor, _dealt: number)
		ctx.patterns:hurt(attacker, target)
		if ctx.capture.machine and ctx.capture.machine.mode ~= "recovery" then
			ctx.capture:tallyOf(attacker.actorId).dealt = true
		end
		if ctx.capture:isOwner(target.actorId) then
			hooks.ownerHit = { by = attacker.actorId, at = ctx.clock.now() }
		end
	end

	function hooks.down(actor: Actor, by: Actor?)
		ctx.patterns:down(actor, by)
		if actor.userId and by then
			ctx.net:presentTo(actor.userId, "youDown", { by = by.name, seat = by.seatId })
		end
	end

	function hooks.roundState(_state: string) end

	function hooks.centerSeen(actor: Actor)
		if actor.userId then
			local round = ctx.round.round
			ctx.analytics:funnel(actor.userId, "center_seen", { roundType = if round then round.kind else "none" })
		end
	end

	function hooks.holdAttempt(actor: Actor)
		if actor.userId then
			local round = ctx.round.round
			ctx.analytics:funnel(actor.userId, "hold_attempt", { roundType = if round then round.kind else "none" })
			if hooks.lastRound[actor.userId] then
				ctx.analytics:funnel(actor.userId, "join_next", {})
			end
		end
	end

	function hooks.captureEvent(event: any)
		local now = ctx.clock.now()
		local actor: Actor? = if event.id then ctx.actors[event.id] else nil
		if event.kind == "captured" and actor then
			hooks.ownerHit = nil
			ctx.crowns:captured(actor, now)
			ctx.net:present("captured", { seat = actor.seatId, first = event.first })
			if actor.userId then
				ctx.analytics:funnel(actor.userId, "capture_ok", { source = "lever" })
			end
		elseif event.kind == "lost" and actor then
			local by: Actor? = nil
			if event.from then
				by = ctx.actors[event.from]
			elseif hooks.ownerHit and now - hooks.ownerHit.at <= 2_000 then
				by = ctx.actors[hooks.ownerHit.by]
			end
			ctx.crowns:ownerLost(actor, by, now)
			ctx.net:present("lost", { seat = actor.seatId, cause = event.cause })
			if actor.userId then
				local tally = ctx.capture.tallies[actor.actorId]
				ctx.analytics:log(actor.userId, "capture_lost", { ownMs = if tally then tally.captureMs else 0, cause = event.cause })
			end
		elseif event.kind == "completed" and actor then
			ctx.net:present("copyWon", { seat = actor.seatId })
		end
	end

	function hooks.roundEnded(round: any, winners: { number }, ranking: { number }, outcome: string)
		for _, userId in ranking do
			ctx.sessions:progress(userId, "daily", "rounds", 1)
			hooks.lastRound[userId] = true
		end
		if winners[1] and not round.recovery and #ranking >= Config.Crown.MinHumans then
			for _, userId in winners do
				ctx.season:score(userId, "wins", 1)
			end
		end
		if round.recovery then
			ctx.analytics:log(0, "bot_recovery", { humanCount = #ranking, result = outcome })
		end
	end

	function hooks.discovered(userId: number, catalogId: string)
		ctx.sessions:progress(userId, "weekly", "kinds", 1, catalogId)
		ctx.plots:publishUser(userId)
	end

	function hooks.rewarded(userId: number, given: { any }, meta: any)
		local session = ctx.sessions:get(userId)
		for _, row in given do
			local producer = if row.catalogId then Catalogs.producer(row.catalogId) else nil
			ctx.analytics:log(userId, "reward_committed", {
				tier = if producer then producer.tier else "none",
				place = row.place,
				mode = meta.kind,
				recovery = meta.recovery,
				humanCount = meta.humans,
			})
			if row.kind == "product" and row.catalogId then
				hooks.discovered(userId, row.catalogId)
			end
		end
		ctx.analytics:funnel(userId, "reward_committed", { place = if given[1] then given[1].place else 0 })
		if session then
			ctx.season:noteUnique(session)
		end
	end

	function hooks.sourceGain(userId: number, given: { any }, source: string)
		local session = ctx.sessions:get(userId)
		if not session then
			return
		end
		for _, row in given do
			if row.kind == "product" then
				hooks.discovered(userId, row.catalogId)
				ctx.season:noteUnique(session)
			elseif row.kind == "dust" then
				ctx.analytics:economy(userId, "source", "dust", row.amount, source, session.profile.dust)
			elseif row.kind == "coins" then
				ctx.analytics:economy(userId, "source", "coins", row.amount, source, session.profile.coins)
			end
		end
	end

	function hooks.tutorialClaimed(userId: number)
		ctx.analytics:log(userId, "tutorial_claim", { elapsed = ctx.analytics:elapsed(userId), skipped = false })
	end

	function hooks.clientReady(userId: number, input: string?)
		local session = ctx.sessions:get(userId)
		ctx.analytics:funnel(userId, "join_ready", {
			loadMs = ctx.analytics:elapsed(userId) * 1_000,
			humans = ctx.plots:humans(),
			bots = ctx.bots:count(),
			input = input,
		})
		if session then
			ctx.inventory:push(session, true)
		end
	end

	function hooks.botRetired(_actor: Actor, role: string, cause: string)
		ctx.analytics:log(0, "bot_replaced", { role = role, humanCount = ctx.plots:humans(), result = cause })
	end

	return hooks
end

function Kernel.new(ports: Ports)
	local ctx: any = {
		env = ports.env,
		job = ports.job,
		clock = ports.clock,
		rng = Rng.new(ports.seed),
		prizeRng = Rng.new(ports.seed + 104_729),
		jitterRng = Rng.new(ports.seed + 15_485_863),
		uid = ports.uid,
		encode = ports.encode,
		store = if ports.env.private then MemoryStore.overlay(ports.store) else ports.store,
		opsStore = ports.opsStore,
		boards = ports.boards,
		platform = ports.platform,
		world = ports.world,
		commercePort = ports.commerce,
		analyticsPort = ports.analytics,
		net = makeNet(ports.net),
		catalogs = Catalogs,
		layout = WorldLayout,
		actors = {} :: { [string]: Actor },
	}
	ctx.hooks = makeHooks(ctx)
	ctx.analytics = AnalyticsService.new(ctx)
	ctx.flags = FlagService.new(ctx)
	ctx.ops = OpsService.new(ctx)
	ctx.roundJournal = RoundJournal.new(ctx.store)
	ctx.tradeJournal = TradeJournal.new(ctx.store)
	ctx.bodies = Bodies.new(ctx)
	ctx.sessions = SessionService.new(ctx)
	ctx.plots = PlotService.new(ctx)
	ctx.economy = EconomyService.new(ctx)
	ctx.inventory = InventoryService.new(ctx)
	ctx.research = ResearchService.new(ctx)
	ctx.collection = CollectionService.new(ctx)
	ctx.status = StatusService.new(ctx)
	ctx.combat = CombatService.new(ctx)
	ctx.movement = MovementService.new(ctx)
	ctx.capture = CaptureService.new(ctx)
	ctx.round = RoundService.new(ctx)
	ctx.rewards = RewardService.new(ctx)
	ctx.streaks = StreakService.new(ctx)
	ctx.crowns = CrownService.new(ctx)
	ctx.patterns = PatternService.new(ctx)
	ctx.bots = BotService.new(ctx)
	ctx.nodes = NodeService.new(ctx)
	ctx.events = EventService.new(ctx)
	ctx.arena = ArenaService.new(ctx)
	ctx.trade = TradeService.new(ctx)
	ctx.commerce = CommerceService.new(ctx)
	ctx.season = SeasonService.new(ctx)
	ctx.broadcast = BroadcastService.new(ctx)
	if ctx.env.testTools and ctx.env.name ~= "live" then
		ctx.qa = QaService.new(ctx)
	end
	return setmetatable({
		ctx = ctx,
		last = ports.clock.now(),
		limits = {} :: { [number]: { [string]: RateLimiter.RateLimiter } },
		nextSecond = 0,
		nextHalfMinute = 0,
		nextMinute = 0,
		nextFlush = 0,
		closing = false,
		rejected = 0,
	}, Kernel)
end

function Kernel.start(self: any)
	self.ctx.world:placeNodes(self.ctx.nodes.rotation)
	self.ctx.plots:publishAll()
	task.spawn(function()
		self.ctx.flags:poll()
	end)
end

-- Players ------------------------------------------------------------------------------

function Kernel.playerAdded(self: any, userId: number, name: string)
	local ctx = self.ctx
	if self.closing or ctx.plots:seatOf(userId) then
		return
	end
	local actor: Actor? = ctx.plots:seatHuman(userId, name)
	if not actor then
		ctx.platform:disconnect(userId, "Load.Full")
		return
	end
	local limits = {}
	for message, rate in Config.Net.PerSecond :: { [string]: number } do
		limits[message] = RateLimiter.new(rate, Config.Net.BurstSeconds)
	end
	self.limits[userId] = limits
	ctx.analytics.joinedAt[userId] = ctx.clock.now()
	ctx.sessions:open(userId, function(session: any, reason: string?)
		if ctx.actors[actor.actorId] ~= actor then
			return -- left while loading; SessionService already released the record
		end
		if not session then
			-- The stored record stays untouched and the player keeps watching.
			ctx.net:presentTo(userId, "loadFailed", { code = reason })
			return
		end
		local offline, seconds = 0, 0
		ctx.sessions:transact(session, function(profile: any): (boolean, string?)
			offline, seconds = ctx.economy:payOffline(profile, ctx.clock.utc())
			return true, nil
		end, true)
		ctx.economy:open(session)
		ctx.commerce:restoreUses(session)
		ctx.season:roll(session)
		actor.ready = true
		ctx.platform:spawn(userId, actor.seatId)
		ctx.round:actorJoined(actor, ctx.clock.now())
		ctx.combat:respawn(actor, ctx.clock.now(), true)
		ctx.plots:publishUser(userId)
		ctx.inventory:push(session, true)
		if offline > 0 then
			ctx.net:presentTo(userId, "offline", { coins = offline, seconds = seconds })
		end
		ctx.net:presentTo(userId, "ready", { seat = actor.seatId, practice = ctx.env.private, isNew = session.isNew })
		ctx.broadcast:urgent()
		ctx.sessions:saveSoon(session)
		task.spawn(function()
			ctx.commerce:refreshPasses(session)
		end)
		task.spawn(function()
			ctx.trade:recover(session)
			ctx.rewards:recover(session)
		end)
	end)
end

function Kernel.playerRemoving(self: any, userId: number): boolean
	local ctx = self.ctx
	local actor: Actor? = ctx.actors[Actor.humanId(userId)]
	local now = ctx.clock.now()
	if actor then
		ctx.round:actorLeft(actor, now)
		ctx.nodes:remove(actor.actorId)
		ctx.combat:purge(actor.actorId)
		ctx.movement:forget(actor.actorId)
	end
	ctx.trade:playerLeft(userId)
	ctx.arena:leave(userId)
	ctx.crowns:forget(userId)
	ctx.patterns:forget(userId)
	ctx.plots:vacate(userId, now)
	self.limits[userId] = nil
	local session = ctx.sessions:get(userId)
	if session then
		ctx.economy:close(session)
	end
	ctx.inventory:forget(userId)
	ctx.commerce:forget(userId)
	ctx.analytics:forget(userId)
	ctx.hooks.lastRound[userId] = nil
	return ctx.sessions:close(userId)
end

-- Messages ------------------------------------------------------------------------------

local function refuse(self: any, userId: number, name: string, code: string, seq: any)
	self.ctx.net:presentTo(userId, "refused", {
		message = name,
		code = code,
		seq = if type(seq) == "number" then seq else nil,
		retry = code == "locked" or code == "cooldown" or code == "no_contest" or code == "rate",
	})
end

function Kernel.message(self: any, userId: number, name: string, payload: any)
	local ctx = self.ctx
	local limits = self.limits[userId]
	if not limits or not limits[name] then
		return
	end
	local now = ctx.clock.now()
	if not limits[name]:allow(now) then
		self.rejected += 1
		return
	end
	local p, bad = Remotes.validate(name, payload)
	if not p then
		self.rejected += 1
		refuse(self, userId, name, "bad_" .. tostring(bad), nil)
		return
	end
	if name == "Manage" then
		-- Storage calls may wait, so each request gets its own thread.
		task.spawn(function()
			ctx.inventory:manage(userId, p)
		end)
		return
	elseif name == "Trade" then
		local ok, code = ctx.trade:handle(userId, p)
		if not ok then
			refuse(self, userId, name, code or "trade_gone", nil)
		end
		return
	elseif name == "Snapshot" then
		local session = ctx.sessions:get(userId)
		if session then
			ctx.inventory:push(session, true)
		end
		ctx.net:to(userId, "RoundDelta", ctx.broadcast:build(now))
		return
	end
	local actor: Actor? = ctx.actors[Actor.humanId(userId)]
	if not actor or not actor.ready or not Actor.acceptSeq(actor, name, p.seq) then
		return
	end
	local ok, code = true, nil :: string?
	if name == "Capture" then
		if p.roundId ~= ctx.round:roundId() then
			ok, code = false, "old_round"
		else
			ok, code = ctx.capture:request(actor, p.op, p.padId, now)
			if p.op ~= "start" then
				ok = true
			end
		end
	elseif name == "Attack" then
		if p.slot == "tool" then
			ok, code = ctx.events:toolAttack(actor, p.aimUnit, now)
		else
			ok, code = ctx.combat:attack(actor, p.slot, p.aimUnit, now)
		end
	elseif name == "Interact" then
		ok, code = ctx.nodes:interact(actor, p.nodeId, p.action, now)
		if p.action ~= "start" then
			ok = true
		end
	end
	if not ok and code then
		refuse(self, userId, name, code, p.seq)
	end
end

-- Step --------------------------------------------------------------------------------------

local function everySecond(self: any)
	local ctx = self.ctx
	ctx.economy:step()
	ctx.sessions:tick()
	ctx.trade:step(ctx.clock.now())
	ctx.ops:step()
	for userId, session in ctx.sessions:all() do
		local actor = ctx.hooks.actorOf(userId)
		if actor and (actor.speed > 1 or ctx.clock.now() - actor.lastActionAt < 15_000) then
			session.profile.counters.activeSec = (session.profile.counters.activeSec or 0) + 1
		end
		ctx.inventory:changed(userId)
	end
end

local function everyHalfMinute(self: any)
	local ctx = self.ctx
	for _, session in ctx.sessions:all() do
		if next(session.profile.pendingTrades) then
			task.spawn(function()
				ctx.trade:recover(session)
			end)
		end
		if next(session.profile.roundRefs) then
			task.spawn(function()
				ctx.rewards:recover(session)
			end)
		end
		ctx.season:roll(session)
	end
end

function Kernel.step(self: any)
	local ctx = self.ctx
	local now = ctx.clock.now()
	local dt = now - self.last
	if dt < 1_000 / Config.Session.TickHz - 1 then
		return
	end
	self.last = now
	dt = math.min(dt, Config.Capture.MaxGapMs)
	ctx.movement:step(now, dt)
	ctx.bots:step(now, dt)
	ctx.round:step(now, dt)
	ctx.status:step(now)
	ctx.combat:step(now, dt)
	ctx.nodes:step(now)
	ctx.events:step(now, dt)
	ctx.world:syncBots(ctx.actors)
	ctx.broadcast:step(now)
	if now >= self.nextFlush then
		self.nextFlush = now + 200
		ctx.inventory:flush()
	end
	if now >= self.nextSecond then
		self.nextSecond = now + 1_000
		everySecond(self)
	end
	if now >= self.nextHalfMinute then
		self.nextHalfMinute = now + 30_000
		everyHalfMinute(self)
	end
	if now >= self.nextMinute then
		self.nextMinute = now + 60_000
		ctx.economy:flushIncome()
		ctx.season:flush()
		task.spawn(function()
			ctx.flags:poll()
		end)
	end
end

-- Finishes confirmed rewards first, then writes every profile side by side within the time limit.
function Kernel.shutdown(self: any)
	local ctx = self.ctx
	self.closing = true
	ctx.ops.shutting = true
	ctx.season.pausedWrites = true
	local waited = 0
	while ctx.rewards.committing > 0 and waited < 8 do
		waited += task.wait(0.1)
	end
	local pending = 0
	local users = {}
	for userId in ctx.sessions:all() do
		table.insert(users, userId)
	end
	for _, userId in users do
		pending += 1
		task.spawn(function()
			self:playerRemoving(userId)
			pending -= 1
		end)
	end
	waited = 0
	while pending > 0 and waited < Config.Save.CloseBudgetSec - 8 do
		waited += task.wait(0.1)
	end
end

return Kernel
