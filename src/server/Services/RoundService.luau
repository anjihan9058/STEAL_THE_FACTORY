--!strict
-- Owns the central lifecycle: Sleep -> Preview -> Contest -> (Recovery) -> Resolve -> Delivery -> Reset.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Types = require(Shared.Types)
local Config = require(Shared.Config)
local Balance = require(Shared.Balance)
local WorldLayout = require(Shared.WorldLayout)
local Actor = require(script.Parent.Parent.Actors.Actor)
local CaptureMachine = require(script.Parent.Parent.StateMachines.CaptureMachine)
local PrizeRules = require(script.Parent.Parent.Domain.PrizeRules)
local RewardRules = require(script.Parent.Parent.Domain.RewardRules)

type Actor = Actor.Actor

export type State = "Sleep" | "Preview" | "Contest" | "Recovery" | "Resolve" | "Delivery" | "Reset" | "Boss" | "BossWarning" | "Stopped"
export type RoundKind = "regular" | "rainbow" | "everyone" | "bossPrize" | "chaos" | "jackpot"

export type Round = {
	id: string,
	no: number,
	kind: RoundKind,
	prizes: { Types.Prize },
	shardPrize: string,
	oddsTable: string,
	goalMs: number,
	rulesVersion: number,
	humansEntered: boolean,
	nextChaosAt: number,
	recovery: boolean,
	priorCharge: { [string]: number },
	priorRank: { number },
	result: any,
}

local RoundService = {}
RoundService.__index = RoundService

local R = Config.Round

function RoundService.new(ctx: any)
	return setmetatable({
		ctx = ctx,
		state = "Sleep" :: State,
		stateEndsAt = 0,
		round = nil :: Round?,
		counters = { rounds = 0, legendaryDry = 0, mythicDry = 0 } :: PrizeRules.Counters,
		roundNo = 0,
		revision = 0,
		rejoin = {} :: { [number]: { roundId: string, until_: number } },
		history = {} :: { { id: string, kind: string } },
	}, RoundService)
end

function RoundService.setState(self: any, state: State, now: number, durationMs: number)
	self.state = state
	self.stateEndsAt = now + durationMs
	self.revision += 1
	self.ctx.broadcast:urgent()
	self.ctx.hooks.roundState(state)
end

function RoundService.roundId(self: any): string
	return if self.round then self.round.id else ""
end

-- Robots stand aside in free-for-all prizes, and only real participants may recover a prize.
function RoundService.mayContest(self: any, actor: Actor): boolean
	local round: Round? = self.round
	if not round or not actor.ready then
		return false
	end
	if self.state == "Recovery" then
		return actor.kind == "human" and self.ctx.capture:isValid(actor.actorId)
	end
	if self.state ~= "Contest" then
		return false
	end
	if actor.kind == "bot" then
		return round.kind ~= "everyone" and round.humansEntered
	end
	return true
end

-- Preview ----------------------------------------------------------------

local function choosePrizes(self: any, kind: RoundKind): ({ Types.Prize }, string, string)
	local rng = self.ctx.prizeRng
	if kind == "jackpot" then
		local prizes = { PrizeRules.ofTier("rare", rng, false), PrizeRules.ofTier("epic", rng, false), PrizeRules.ofTier("legendary", rng, false) }
		return prizes, prizes[3].catalogId, "jackpot"
	elseif kind == "bossPrize" then
		local prize: Types.Prize = { catalogId = Config.Events.BossProducer, tier = "mythic", mutation = PrizeRules.mutation(false, rng) }
		return { prize }, prize.catalogId, "boss"
	elseif kind == "regular" then
		local prize, tableName = PrizeRules.regular(self.counters, rng, false)
		return { prize }, prize.catalogId, tableName
	end
	-- Event rounds use the published regular table and leave the pity counters alone.
	local tier = PrizeRules.tier("central", rng)
	local prize = PrizeRules.ofTier(tier, rng, kind == "rainbow")
	return { prize }, prize.catalogId, "central"
end

function RoundService.startPreview(self: any, now: number)
	self.ctx.flags:applyAtRoundEdge()
	if not self.ctx.flags:get("CentralEnabled") or self.ctx.ops:roundsClosed() then
		self.round = nil
		self:setState("Stopped", now, 1_000)
		return
	end
	self.ctx.bots:roundEdge()
	self.ctx.nodes:roundEdge()
	local event = self.ctx.events:takeCentral()
	if event == "boss" then
		self.round = nil
		self.ctx.events:startBoss(now)
		self:setState("Boss", now, Config.Boss.DurationMs)
		return
	end
	local kind: RoundKind = (event or "regular") :: any
	self:openRound(kind, now)
end

function RoundService.openRound(self: any, kind: RoundKind, now: number)
	self.roundNo += 1
	local prizes, shardPrize, tableName = choosePrizes(self, kind)
	self.round = {
		id = self.ctx.job .. ":" .. self.roundNo,
		no = self.roundNo,
		kind = kind,
		prizes = prizes,
		shardPrize = shardPrize,
		oddsTable = tableName,
		goalMs = self.ctx.flags:goalMs(),
		rulesVersion = Config.Version,
		humansEntered = false,
		nextChaosAt = 0,
		recovery = false,
		priorCharge = {},
		priorRank = {},
		result = nil,
	}
	for _, prize in prizes do
		table.insert(self.history, 1, { id = prize.catalogId, kind = kind })
	end
	while #self.history > 12 do
		table.remove(self.history)
	end
	self:setState("Preview", now, R.PreviewMs)
	self.ctx.net:present("preview", { roundId = (self.round :: Round).id })
end

-- Contest ----------------------------------------------------------------

function RoundService.startContest(self: any, now: number)
	local round: Round = self.round
	self.ctx.combat:clearProjectiles()
	self.ctx.capture:begin(now, {
		mode = if round.kind == "everyone" then "everyone" else "single",
		goalMs = round.goalMs,
	}, round.kind ~= "chaos")
	if round.kind == "everyone" then
		-- Listing everybody now keeps the contest open until the last person has had their chance.
		for _, actor in self.ctx.actors do
			if actor.kind == "human" and actor.ready then
				self.ctx.capture:enter(actor)
			end
		end
	end
	round.nextChaosAt = now
	self:setState("Contest", now, R.ContestMs)
	self.ctx.streaks:openingAid()
end

local function swapChaosWeapons(self: any, now: number)
	local round: Round = self.round
	if round.kind ~= "chaos" or now < round.nextChaosAt then
		return
	end
	round.nextChaosAt += Config.Events.ChaosSwapMs
	for _, actor in self.ctx.actors do
		local taking = self.ctx.capture.tallies[actor.actorId] ~= nil or self.ctx.combat:zone(actor.pos) == "arena"
		if actor.alive and actor.ready and taking then
			local weaponId = self.ctx.combat:rollWeapon(self.ctx.rng)
			self.ctx.combat:giveWeapon(actor, weaponId, self.ctx.catalogs.weapon(weaponId).uses, "chaos")
		end
	end
	self.ctx.net:present("chaosSwap", {})
end

-- A person who walks in mid-swap still gets a weapon for the current window.
local function armLateChaos(self: any, actor: Actor)
	local round: Round = self.round
	if round.kind == "chaos" and actor.weapon == nil and self.ctx.capture.tallies[actor.actorId] == nil then
		local weaponId = self.ctx.combat:rollWeapon(self.ctx.rng)
		self.ctx.combat:giveWeapon(actor, weaponId, self.ctx.catalogs.weapon(weaponId).uses, "chaos")
	end
end

local function noteHumans(self: any)
	local round: Round = self.round
	for _, actor in self.ctx.actors do
		if actor.kind == "human" and actor.ready and actor.alive then
			local radius = WorldLayout.radius(actor.pos.X, actor.pos.Z)
			if radius <= Config.World.BufferRadius then
				self.ctx.rewards:register(actor.userId, round.id)
			end
			if radius <= Config.World.ArenaRadius then
				armLateChaos(self, actor)
				if not round.humansEntered then
					round.humansEntered = true
				end
				self.ctx.hooks.centerSeen(actor)
			end
		end
	end
end

local function humanRanking(self: any): { number }
	local ids = {}
	local machine: CaptureMachine.CaptureMachine = self.ctx.capture.machine
	for _, entry in
		machine:ranking(function(entry: CaptureMachine.Entry): boolean
			return entry.isHuman and (self.ctx.capture:isValid(entry.id) or (machine.outcome ~= nil and machine.outcome.winner == entry.id))
		end)
	do
		local actor: Actor? = self.ctx.actors[entry.id]
		if actor and actor.userId then
			table.insert(ids, actor.userId)
		end
	end
	return ids
end

local function startRecovery(self: any, now: number, ranking: { number })
	local round: Round = self.round
	local machine: CaptureMachine.CaptureMachine = self.ctx.capture.machine
	local eligible: { [string]: boolean } = {}
	for _, userId in ranking do
		eligible[Actor.humanId(userId)] = true
	end
	for id, entry in machine.entries do
		round.priorCharge[id] = entry.charge
	end
	round.recovery = true
	round.priorRank = ranking
	self.ctx.capture:begin(now, { mode = "recovery", eligible = eligible, prior = round.priorCharge }, false)
	for _, actor in self.ctx.actors do
		if actor.kind == "human" and eligible[actor.actorId] then
			self.ctx.capture:enter(actor)
		end
	end
	self.ctx.combat:clearWeapons()
	self:setState("Recovery", now, R.RecoveryMs)
	self.ctx.net:present("recovery", { roundId = round.id, ms = R.RecoveryMs })
end

-- Resolve ----------------------------------------------------------------

function RoundService.resolve(self: any, now: number, winners: { number }, ranking: { number }, outcome: string)
	local round: Round = self.round
	local utc = self.ctx.clock.utc()
	local winnerSet = {}
	for _, userId in winners do
		winnerSet[userId] = true
	end
	self.ctx.streaks:settle(ranking, winnerSet, round.recovery)
	local ranked: { RewardRules.Ranked } = {}
	for _, userId in ranking do
		local session = self.ctx.sessions:get(userId)
		if session then
			table.insert(ranked, {
				userId = userId,
				legendaryWins = RewardRules.recentLegendary(session.profile.legendaryWins, utc),
				lossGift = self.ctx.streaks:takeGift(userId),
			})
		end
	end
	local summary: RewardRules.Summary = {
		roundId = round.id,
		prizes = round.prizes,
		shardPrize = round.shardPrize,
		winners = winners,
		ranked = ranked,
		reason = if round.recovery then "recovery" else round.kind,
	}
	local entries = RewardRules.build(summary, self.ctx.flags:get("LegendaryCapEnabled"))
	local winnerActor: Actor? = if winners[1] then self.ctx.actors[Actor.humanId(winners[1])] else nil
	round.result = {
		outcome = outcome,
		winnerSeat = if winnerActor then winnerActor.seatId else 0,
		winnerSeats = (function()
			local seats = {}
			for _, userId in winners do
				local actor: Actor? = self.ctx.actors[Actor.humanId(userId)]
				if actor then
					table.insert(seats, actor.seatId)
				end
			end
			return seats
		end)(),
		ranking = ranking,
	}
	self.ctx.capture:finish()
	self.ctx.combat:clearWeapons()
	self.ctx.crowns:roundEnded(winners[1], ranking, round)
	-- Presentation timing never waits for storage, and storage retries never hold up the next round.
	self.ctx.rewards:commitRound(round.id, entries, {
		kind = round.kind,
		recovery = round.recovery,
		humans = #ranking,
		outcome = outcome,
	})
	self:setState("Resolve", now, R.ResolveMs)
	self.ctx.hooks.roundEnded(round, winners, ranking, outcome)
	self.ctx.net:present("resolved", { roundId = round.id, outcome = outcome, seat = (round.result :: any).winnerSeat, seats = round.result.winnerSeats })
end

local function endContest(self: any, now: number)
	local machine: CaptureMachine.CaptureMachine = self.ctx.capture.machine
	local outcome = machine.outcome :: CaptureMachine.Outcome
	local ranking = humanRanking(self)
	if machine.mode == "everyone" then
		local winners = {}
		for _, id in outcome.completions do
			local actor: Actor? = self.ctx.actors[id]
			if actor and actor.userId then
				table.insert(winners, actor.userId)
			end
		end
		self:resolve(now, winners, ranking, "everyone")
		return
	end
	local winner: Actor? = if outcome.winner then self.ctx.actors[outcome.winner] else nil
	if winner and winner.kind == "human" then
		self:resolve(now, { winner.userId :: number }, ranking, outcome.kind)
	elseif winner then
		-- A robot took it. Real participants get one chance to take it back.
		if #ranking > 0 then
			startRecovery(self, now, ranking)
		else
			self:resolve(now, {}, {}, "botOnly")
		end
	else
		self:resolve(now, {}, ranking, "none")
	end
end

local function endRecovery(self: any, now: number)
	local outcome = (self.ctx.capture.machine :: CaptureMachine.CaptureMachine).outcome :: CaptureMachine.Outcome
	local round: Round = self.round
	local present = {}
	for _, userId in round.priorRank do
		if self.ctx.actors[Actor.humanId(userId)] then
			table.insert(present, userId)
		end
	end
	local winner: Actor? = if outcome.winner then self.ctx.actors[outcome.winner] else nil
	if winner and winner.userId then
		self:resolve(now, { winner.userId }, present, "recovered")
	else
		self:resolve(now, {}, present, "recoveryFailed")
	end
end

-- People and robots leaving ----------------------------------------------

function RoundService.actorLeft(self: any, actor: Actor, now: number)
	local machine: CaptureMachine.CaptureMachine? = self.ctx.capture.machine
	if not machine then
		return
	end
	if actor.kind == "bot" then
		machine:discard(actor.actorId)
		self.ctx.capture.tallies[actor.actorId] = nil
	else
		machine:leave(actor.actorId)
		self.rejoin[actor.userId :: number] = { roundId = self:roundId(), until_ = now + Config.Session.RejoinWindowMs }
	end
end

-- Returning within thirty seconds restores the player's own charge, never the lever itself.
function RoundService.actorJoined(self: any, actor: Actor, now: number)
	local machine: CaptureMachine.CaptureMachine? = self.ctx.capture.machine
	local userId = actor.userId
	if not machine or not userId then
		return
	end
	local ticket = self.rejoin[userId]
	self.rejoin[userId] = nil
	if ticket and ticket.roundId == self:roundId() and now <= ticket.until_ then
		machine:rejoin(actor.actorId)
	else
		machine.entries[actor.actorId] = nil
		self.ctx.capture.tallies[actor.actorId] = nil
	end
end

function RoundService.sleep(self: any, now: number)
	if self.state == "Sleep" then
		return
	end
	self.ctx.capture:finish()
	self.ctx.combat:clearWeapons()
	self.ctx.events:abortBoss()
	self.round = nil
	self:setState("Sleep", now, 0)
end

-- Step --------------------------------------------------------------------

function RoundService.step(self: any, now: number, dt: number)
	local humans = self.ctx.plots:readyHumans()
	if humans == 0 then
		self:sleep(now)
		return
	end
	local state: State = self.state
	if state == "Sleep" then
		self:startPreview(now)
	elseif state == "Stopped" then
		if now >= self.stateEndsAt then
			self:startPreview(now)
		end
	elseif state == "Preview" then
		noteHumans(self)
		if now >= self.stateEndsAt then
			self:startContest(now)
		end
	elseif state == "Contest" or state == "Recovery" then
		if state == "Contest" then
			swapChaosWeapons(self, now)
			noteHumans(self)
		end
		local events = self.ctx.capture:step(now, dt)
		local machine: CaptureMachine.CaptureMachine = self.ctx.capture.machine
		-- The judge's clock can pause, so the visible deadline follows it.
		self.stateEndsAt = now + machine.remaining
		if #events > 0 then
			self.ctx.broadcast:urgent()
			for _, event in events do
				self.ctx.hooks.captureEvent(event)
			end
		end
		if machine.outcome then
			if state == "Contest" then
				endContest(self, now)
			else
				endRecovery(self, now)
			end
		end
	elseif state == "Resolve" then
		if now >= self.stateEndsAt then
			self:setState("Delivery", now, R.DeliveryMs)
		end
	elseif state == "Delivery" then
		if now >= self.stateEndsAt then
			self.ctx.combat:clearWeapons()
			self:setState("Reset", now, R.ResetMs)
		end
	elseif state == "Reset" then
		if now >= self.stateEndsAt then
			self:startPreview(now)
		end
	elseif state == "Boss" then
		local result = self.ctx.events:bossResult()
		if result == "win" then
			self:setState("BossWarning", now, R.BossWarningMs)
			self.ctx.net:present("pvpWarning", { ms = R.BossWarningMs })
		elseif result == "lose" then
			self:openRound("regular", now)
		end
	elseif state == "BossWarning" then
		if now >= self.stateEndsAt then
			self:openRound("bossPrize", now)
		end
	end
end

-- Everything a client needs to draw the centre, for late joiners too.
function RoundService.publicView(self: any, now: number): { [string]: any }
	local round: Round? = self.round
	local machine: CaptureMachine.CaptureMachine? = self.ctx.capture.machine
	local charges: { [string]: number } = {}
	local holds: { [string]: number } = {}
	local owner = 0
	if machine then
		for id, entry in machine.entries do
			local actor: Actor? = self.ctx.actors[id]
			if actor then
				charges[tostring(actor.seatId)] = if machine.mode == "recovery" then (round :: Round).priorCharge[id] or 0 else entry.charge
				local hold = machine.holds.holds[id]
				if hold then
					holds[tostring(actor.seatId)] = math.max(0, machine.t - hold.startedAt)
				end
				if machine.owner == id then
					owner = actor.seatId
				end
			end
		end
	end
	return {
		roundId = if round then round.id else "",
		no = if round then round.no else 0,
		kind = if round then round.kind else "none",
		state = self.state,
		remaining = math.max(0, self.stateEndsAt - now),
		prizes = if round then round.prizes else {},
		shardPrize = if round then round.shardPrize else nil,
		oddsTable = if round then round.oddsTable else Balance.centralTable(self.counters.rounds, self.counters.legendaryDry, self.counters.mythicDry),
		goal = if round then round.goalMs else Config.Capture.GoalMs,
		owner = owner,
		lock = if machine and machine.owner then math.max(0, machine.protectUntil - machine.t) else 0,
		charges = charges,
		holds = holds,
		recovery = if round then round.recovery else false,
		result = if round then round.result else nil,
		legendaryDry = self.counters.legendaryDry,
		mythicDry = self.counters.mythicDry,
	}
end

return RoundService
