--!strict
-- Server events on a clock that only runs while people are here: coin rain, rainbow, everyone, raid, chaos, jackpot.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Balance = require(Shared.Balance)
local WorldLayout = require(Shared.WorldLayout)
local Actor = require(script.Parent.Parent.Actors.Actor)
local BossMachine = require(script.Parent.Parent.StateMachines.BossMachine)

type Actor = Actor.Actor
local V = Config.Events
local B = Config.Boss

type Coin = { id: number, x: number, z: number }

local EventService = {}
EventService.__index = EventService

function EventService.new(ctx: any)
	return setmetatable({
		ctx = ctx,
		clockMs = 0,
		slot = 0,
		queue = {} :: { string },
		rainUntil = 0,
		rain = {} :: { [number]: { nextAt: number, left: number, coins: { Coin } } },
		coinId = 0,
		boss = nil :: BossMachine.BossMachine?,
		bossNo = 0,
		result = nil :: string?,
		arenaSlot = 0,
		toolReadyAt = {} :: { [string]: number },
	}, EventService)
end

-- Central events wait for the next round; coin rain runs beside whatever is happening.
function EventService.trigger(self: any, name: string, now: number)
	if name == "coinRain" then
		self.rainUntil = now + V.CoinRain.DurationMs
		self.rain = {}
		self.ctx.net:present("coinRain", { ms = V.CoinRain.DurationMs })
	else
		table.insert(self.queue, name)
	end
	self.ctx.net:present("eventAnnounced", { name = name })
end

function EventService.takeCentral(self: any): string?
	return table.remove(self.queue, 1)
end

function EventService.nextEvent(self: any): (string, number)
	local index = self.slot % #V.Order + 1
	local due = (self.slot + 1) * V.IntervalSec * 1_000
	return V.Order[index], math.max(0, due - self.clockMs)
end

-- Raid -------------------------------------------------------------------------

function EventService.startBoss(self: any, now: number)
	self.bossNo += 1
	self.result = nil
	self.toolReadyAt = {}
	self.boss = BossMachine.new(now, math.max(1, self.ctx.plots:readyHumans()), self.ctx.rng:fork(self.bossNo))
	self.ctx.combat:clearWeapons()
	self.ctx.combat.peace = true
	self.ctx.nodes:setPaused(true)
	self.ctx.net:present("bossStart", { hp = self.boss.maxHp, ms = B.DurationMs })
end

local function closeBoss(self: any)
	self.boss = nil
	self.ctx.combat.peace = false
	self.ctx.nodes:setPaused(false)
end

function EventService.abortBoss(self: any)
	if self.boss then
		closeBoss(self)
		self.result = "aborted"
	end
end

function EventService.bossResult(self: any): string?
	return self.result
end

local function finishBoss(self: any, boss: BossMachine.BossMachine)
	local won = boss.result == "win"
	for actorId, dealt in boss.contribution do
		local actor: Actor? = self.ctx.actors[actorId]
		if actor and actor.userId then
			self.ctx.sessions:progress(actor.userId, "weekly", "raid", 1)
			if dealt >= B.MinContribution then
				local given = self.ctx.rewards:grantOnce(
					actor.userId,
					string.format("%s/boss%d/%d", self.ctx.job, self.bossNo, actor.userId),
					{ kind = "dust", amount = if won then B.WinDust else B.LoseDust },
					"raid"
				)
				if given then
					self.ctx.net:presentTo(actor.userId, "gained", { rewards = given })
				end
			end
		end
	end
	self.ctx.net:present("bossEnd", { won = won })
	self.result = if won then "win" else "lose"
	closeBoss(self)
end

-- Ten damage a second in range, doubled while the core is open. Robots only pretend.
function EventService.toolAttack(self: any, actor: Actor, aim: Vector3, now: number): (boolean, string?)
	local boss: BossMachine.BossMachine? = self.boss
	if not boss then
		return false, "no_raid"
	end
	if not Actor.canAct(actor, now) then
		return false, "cannot_act"
	end
	if now < (self.toolReadyAt[actor.actorId] or 0) then
		return false, "cooldown"
	end
	local distance = WorldLayout.radius(actor.pos.X, actor.pos.Z)
	if distance > B.ToolRange then
		return false, "out_of_reach"
	end
	if distance > 1 then
		local length = math.max(1e-3, math.sqrt(aim.X * aim.X + aim.Z * aim.Z))
		local toward = -(aim.X * actor.pos.X + aim.Z * actor.pos.Z) / (length * distance)
		if toward < math.cos(math.rad(B.ToolAimDegrees)) then
			return false, "no_target"
		end
	end
	if self.ctx.layout.blocked(actor.pos.X, actor.pos.Y + 1.5, actor.pos.Z, 0, 8, 0) then
		return false, "no_target"
	end
	self.toolReadyAt[actor.actorId] = now + B.ToolTickMs
	actor.lastActionAt = now
	self.ctx.combat:endProtection(actor, now)
	if actor.kind == "human" then
		boss:damage(actor.actorId, now, B.ToolDps * B.ToolTickMs / 1_000)
	end
	self.ctx.net:present("tool", { seat = actor.seatId })
	return true, nil
end

local function stepBoss(self: any, now: number)
	local boss: BossMachine.BossMachine? = self.boss
	if not boss then
		return
	end
	if boss.result then
		finishBoss(self, boss)
		return
	end
	for _, event in boss:step(now) do
		if event.kind == "beam" and event.beam then
			self.ctx.net:present("bossBeam", {
				angle = event.beam.startAngle,
				direction = event.beam.direction,
				warn = B.BeamWarnMs,
				sweep = B.BeamSweepMs,
			})
		elseif event.kind == "core" then
			self.ctx.net:present("bossCore", { ms = B.CoreMs })
		end
	end
	if boss.beam and boss:beamAngle(now) then
		for id, actor in self.ctx.actors do
			if actor.alive and actor.ready and actor.pos.Y < 4 and not boss.beam.hit[id] and boss:beamHits(now, actor.pos.X, actor.pos.Z) then
				boss.beam.hit[id] = true
				self.ctx.combat:damage(nil, actor, B.BeamDamage, now, "beam")
			end
		end
	end
	if boss.result then
		finishBoss(self, boss)
	end
end

-- Coin rain ---------------------------------------------------------------------

local function stepRain(self: any, now: number)
	local R = V.CoinRain
	if self.rainUntil == 0 then
		return
	end
	local every = math.floor((R.DurationMs - 5_000) / R.PerPlayer)
	for _, actor in self.ctx.actors do
		if actor.kind == "human" and actor.ready and now < self.rainUntil then
			local rain = self.rain[actor.userId]
			if not rain then
				rain = { nextAt = now, left = R.PerPlayer, coins = {} }
				self.rain[actor.userId] = rain
			end
			if rain.left > 0 and now >= rain.nextAt then
				rain.left -= 1
				rain.nextAt += every
				self.coinId += 1
				local angle = self.ctx.rng:float() * math.pi * 2
				local reach = self.ctx.rng:int(6, 20)
				local x, z = actor.pos.X + math.cos(angle) * reach, actor.pos.Z + math.sin(angle) * reach
				if self.ctx.layout.insideCover(x, z, 1) then
					x, z = actor.pos.X + math.cos(angle) * 5, actor.pos.Z + math.sin(angle) * 5
				end
				local coin: Coin = { id = self.coinId, x = x, z = z }
				table.insert(rain.coins, coin)
				-- Each person only ever sees and collects their own coins.
				self.ctx.net:presentTo(actor.userId, "coinDrop", coin)
			end
			if actor.alive then
				for index = #rain.coins, 1, -1 do
					local coin: Coin = rain.coins[index]
					if (coin.x - actor.pos.X) ^ 2 + (coin.z - actor.pos.Z) ^ 2 <= R.PickRadius ^ 2 then
						table.remove(rain.coins, index)
						local session = self.ctx.sessions:get(actor.userId)
						if session then
							Balance.addMilli(session.profile, R.Coins * 1_000)
							self.ctx.sessions:touch(session)
							self.ctx.net:presentTo(actor.userId, "coinTaken", { id = coin.id, coins = R.Coins })
							self.ctx.analytics:economy(actor.userId, "source", "coins", R.Coins, "coin_rain", session.profile.coins)
						end
					end
				end
			end
		end
	end
	if now >= self.rainUntil then
		self.rainUntil = 0
		self.rain = {}
		self.ctx.net:present("coinRainEnd", {})
	end
end

-- Step ---------------------------------------------------------------------------

function EventService.step(self: any, now: number, dt: number)
	stepBoss(self, now)
	stepRain(self, now)
	if self.ctx.plots:readyHumans() == 0 then
		return
	end
	self.clockMs += dt
	local interval = V.IntervalSec * 1_000
	while self.clockMs >= (self.slot + 1) * interval do
		local name = V.Order[self.slot % #V.Order + 1]
		self.slot += 1
		self.ctx.nodes:queueTurn()
		if self.ctx.flags:get("EventsEnabled") then
			self:trigger(name, now)
		end
	end
	if self.clockMs >= self.arenaSlot * interval + V.ArenaOffsetSec * 1_000 then
		self.arenaSlot += 1
		if self.ctx.flags:get("ArenaEnabled") then
			self.ctx.arena:run()
		end
	end
end

function EventService.publicView(self: any, now: number): { [string]: any }
	local name, left = self:nextEvent()
	local boss: BossMachine.BossMachine? = self.boss
	return {
		next = name,
		nextIn = math.floor(left / 1_000),
		queued = self.queue[1],
		rain = math.max(0, self.rainUntil - now),
		arenaIn = math.max(0, math.floor((self.arenaSlot * V.IntervalSec * 1_000 + V.ArenaOffsetSec * 1_000 - self.clockMs) / 1_000)),
		boss = if boss
			then {
				hp = math.ceil(boss.hp),
				maxHp = boss.maxHp,
				left = math.max(0, boss.endsAt - now),
				core = math.max(0, boss.coreUntil - now),
				panels = boss:panels(),
			}
			else nil,
	}
end

return EventService
