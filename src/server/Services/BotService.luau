--!strict
-- Practice robots: how many, which role, and how their decisions become ordinary actor inputs.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalogs = require(Shared.Catalogs)
local Weapons = require(Shared.Catalogs.Weapons)
local WorldLayout = require(Shared.WorldLayout)
local Rng = require(Shared.Rng)
local Actor = require(script.Parent.Parent.Actors.Actor)
local BotBody = require(script.Parent.Parent.Actors.BotBody)
local BotBrain = require(script.Parent.Parent.Actors.BotBrain)

type Actor = Actor.Actor
local B = Config.Bots

export type Role = "central" | "aux" | "factory"
export type Bot = {
	actor: Actor,
	body: BotBody.Body,
	mind: BotBrain.Mind,
	role: Role,
	nextRole: Role?,
	departAt: number,
	nextThinkAt: number,
	rng: Rng.Rng,
	wanderAt: number,
	goingHome: boolean,
	turn: number, -- lower means it has waited longer for a central turn
}

local BotService = {}
BotService.__index = BotService

function BotService.new(ctx: any)
	return setmetatable({
		ctx = ctx,
		bots = {} :: { [string]: Bot },
		lastControl = {} :: { [string]: { by: string, at: number } },
		turnCounter = 0,
	}, BotService)
end

function BotService.count(self: any): number
	local total = 0
	for _ in self.bots do
		total += 1
	end
	return total
end

function BotService.roleOf(self: any, actorId: string): Role?
	local bot: Bot? = self.bots[actorId]
	return if bot then bot.role else nil
end

local function limits(self: any): { number }
	local humans = self.ctx.plots:humans()
	local row = (B.Roles :: { [number]: { number } })[humans]
	local central, aux = row[1], row[2]
	if self.ctx.round.counters.rounds < Config.Round.FirstRounds and humans == 1 then
		central = math.min(central, B.FirstRoundsCentral)
	end
	return { central, aux }
end

-- Spawning and removal ------------------------------------------------------

local function demoFactory(rng: Rng.Rng): { any }
	local demo = {}
	for _ = 1, rng:int(3, 5) do
		table.insert(demo, { c = Catalogs.Producers[rng:int(1, 24)].id, s = 1, m = "normal" })
	end
	return demo
end

function BotService.spawn(self: any, seat: any)
	local generation = seat.generation + 1
	local names = if self.ctx.env.language == "en" then B.NamesEn else B.Names
	local used = {}
	for _, bot in self.bots do
		used[bot.actor.name] = true
	end
	local name = names[1]
	for _, candidate in names do
		if not used[candidate] then
			name = candidate
			break
		end
	end
	local actor = Actor.new(Actor.botId(seat.index, generation), "bot", seat.index, generation, name, nil)
	local rng = self.ctx.rng:fork(seat.index * 977 + generation)
	local bot: Bot = {
		actor = actor,
		body = BotBody.new(),
		mind = BotBrain.new(rng),
		role = "factory",
		nextRole = nil,
		departAt = 0,
		nextThinkAt = 0,
		rng = rng,
		wanderAt = 0,
		goingHome = false,
		turn = self.turnCounter,
	}
	self.turnCounter += 1
	self.bots[actor.actorId] = bot
	self.ctx.plots:seatBot(seat, actor, demoFactory(rng))
	actor.ready = true
	self.ctx.world:spawnBot(actor)
	self.ctx.combat:respawn(actor, self.ctx.clock.now(), true)
end

-- Cancels every trace of one robot: hold, lever, shots, traps, weapon and score.
function BotService.retire(self: any, seat: any, cause: string)
	local bot: Bot? = if seat.actorId then self.bots[seat.actorId] else nil
	if not bot then
		return
	end
	local actor = bot.actor
	self.bots[actor.actorId] = nil
	self.ctx.round:actorLeft(actor, self.ctx.clock.now())
	self.ctx.nodes:remove(actor.actorId)
	self.ctx.combat:purge(actor.actorId)
	actor.alive = false
	actor.ready = false
	self.ctx.world:removeBot(actor)
	self.ctx.hooks.botRetired(actor, bot.role, cause)
	self.ctx.plots:clearBot(seat)
end

function BotService.removeAll(self: any)
	for _, seat in self.ctx.plots.seats do
		if seat.kind == "bot" then
			self:retire(seat, "sleep")
		end
		seat.botAt = nil
	end
end

-- Lower limits apply at once; new central roles wait for the next round edge.
function BotService.rebalance(self: any)
	local cap = limits(self)
	local counts = { central = 0, aux = 0 }
	for _, bot in self.bots do
		if bot.role == "central" or bot.role == "aux" then
			local index = if bot.role == "central" then 1 else 2
			if counts[bot.role] >= cap[index] then
				bot.role = "factory"
				bot.goingHome = true
				self.ctx.capture:interrupt(bot.actor, "recalled")
				local machine = self.ctx.capture.machine
				if machine then
					machine:release(bot.actor.actorId, "recalled")
				end
			else
				counts[bot.role] += 1
			end
		end
	end
end

-- Rotates roles between rounds so the same robots are not always in the middle.
function BotService.roundEdge(self: any)
	local cap = limits(self)
	local order: { Bot } = {}
	for _, bot in self.bots do
		table.insert(order, bot)
	end
	table.sort(order, function(a: Bot, b: Bot): boolean
		if a.turn ~= b.turn then
			return a.turn < b.turn
		end
		return a.actor.seatId < b.actor.seatId
	end)
	local now = self.ctx.clock.now()
	for index, bot in order do
		if index <= cap[1] then
			bot.role = "central"
			bot.turn = self.turnCounter
			self.turnCounter += 1
		elseif index <= cap[1] + cap[2] then
			bot.role = "aux"
		else
			bot.role = "factory"
		end
		-- Counted from the start of the round, so they are waiting at the edge when the contest opens.
		bot.departAt = now + bot.rng:int(B.DepartMinMs, B.DepartMaxMs)
		bot.goingHome = bot.role ~= "aux"
		bot.mind.attacked = {}
		bot.mind.noticed = {}
		BotBody.stop(bot.body)
	end
end

-- Thinking ------------------------------------------------------------------

local function wander(self: any, bot: Bot, now: number)
	if now < bot.wanderAt then
		return
	end
	bot.wanderAt = now + bot.rng:int(2_500, 6_000)
	local actor = bot.actor
	local x, z
	if bot.role == "aux" then
		local node = actor.seatId % 3 + 1
		x, z = self.ctx.nodes:position(node)
		x += bot.rng:int(-6, 6)
		z += bot.rng:int(-6, 6)
	else
		x, z = WorldLayout.plotPoint(actor.seatId, bot.rng:int(-20, 20), bot.rng:int(-18, 8))
	end
	BotBody.goTo(actor, bot.body, x, z)
end

local function buildView(self: any, bot: Bot, now: number): BotBrain.View
	local actor = bot.actor
	local machine = self.ctx.capture.machine
	local weapon = actor.weapon
	local others: { BotBrain.Seen } = {}
	for id, other in self.ctx.actors do
		if other ~= actor and other.alive and other.ready and now >= other.spawnProtectUntil then
			local dx, dz = other.pos.X - actor.pos.X, other.pos.Z - actor.pos.Z
			local distance = math.sqrt(dx * dx + dz * dz)
			if distance <= B.SightStuds and WorldLayout.radius(other.pos.X, other.pos.Z) <= Config.World.ArenaRadius then
				local entry = if machine then machine.entries[id] else nil
				table.insert(others, {
					id = id,
					human = other.kind == "human",
					x = other.pos.X,
					z = other.pos.Z,
					distance = distance,
					hp = other.hp,
					visible = not WorldLayout.blocked(actor.pos.X, 2, actor.pos.Z, other.pos.X, 2, other.pos.Z),
					owner = machine ~= nil and machine.owner == id,
					holding = machine ~= nil and machine.holds.holds[id] ~= nil,
					charge = if entry then entry.charge else 0,
				})
			end
		end
	end
	table.sort(others, function(a: BotBrain.Seen, b: BotBrain.Seen): boolean
		return a.id < b.id
	end)
	return {
		now = now,
		x = actor.pos.X,
		z = actor.pos.Z,
		hp = actor.hp,
		isOwner = machine ~= nil and machine.owner == actor.actorId,
		holding = machine ~= nil and machine.holds.holds[actor.actorId] ~= nil,
		hasOwner = machine ~= nil and machine.owner ~= nil,
		locked = machine ~= nil and machine:isLocked(),
		canContest = self.ctx.round:mayContest(actor),
		weapon = if weapon then weapon.id else nil,
		weaponReady = weapon ~= nil and now >= (actor.readyAt.weapon or 0),
		batReady = now >= (actor.readyAt.bat or 0),
		others = others,
		mayControl = function(id: string): boolean
			local last = self.lastControl[id]
			return last == nil or last.by == actor.actorId or now - last.at >= B.ControlGapMs
		end,
	}
end

local function attack(self: any, bot: Bot, intent: BotBrain.Intent, now: number)
	local actor = bot.actor
	local target: Actor? = if intent.targetId then self.ctx.actors[intent.targetId] else nil
	if not target or not intent.slot then
		return
	end
	local dx, dz = target.pos.X - actor.pos.X, target.pos.Z - actor.pos.Z
	local angle = math.atan2(dz, dx) + math.rad((bot.rng:float() * 2 - 1) * B.AimErrorDegrees)
	local distance = math.max(1, math.sqrt(dx * dx + dz * dz))
	local aim = Vector3.new(math.cos(angle), -Config.Combat.MuzzleHeight / distance, math.sin(angle)).Unit
	local weaponId = if intent.slot == "weapon" and actor.weapon then actor.weapon.id else "W00"
	local ok = self.ctx.combat:attack(actor, intent.slot, aim, now)
	if ok then
		BotBrain.noteAttack(bot.mind, target.actorId, now)
		local weapon = Catalogs.weapon(weaponId)
		if weapon and weapon.effect and Weapons.Control[weapon.effect] then
			self.lastControl[target.actorId] = { by = actor.actorId, at = now }
		end
	end
end

local function thinkCentral(self: any, bot: Bot, now: number)
	local actor = bot.actor
	local state = self.ctx.round.state
	local view = buildView(self, bot, now)
	if state == "Contest" and bot.body.stuckTotal >= B.GiveUpMs then
		-- Walks away instead of jumping through anything.
		bot.body.stuckTotal = 0
		bot.goingHome = true
		bot.departAt = now + 6_000
		self.ctx.capture:interrupt(actor, "stuck")
	end
	if state ~= "Contest" or not view.canContest or now < bot.departAt then
		if (state == "Preview" or state == "Contest") and now >= bot.departAt then
			-- Waits at the edge until the contest is open and a person shows up in the arena.
			local x, z = WorldLayout.polar(WorldLayout.angle(actor.seatId), B.WaitRadius)
			BotBody.goTo(actor, bot.body, x, z)
			return
		end
		if state == "Recovery" or state == "Resolve" or state == "Delivery" or state == "Reset" or bot.goingHome then
			local x, z = WorldLayout.respawn(actor.seatId)
			BotBody.goTo(actor, bot.body, x, z)
		end
		return
	end
	bot.goingHome = false
	local intent = BotBrain.think(bot.mind, view, bot.rng)
	if view.holding and not intent.hold then
		self.ctx.capture:request(actor, "stop", 1, now)
	end
	if intent.kind == "hold" then
		local pad = (actor.seatId - 1) % 4 + 1
		local px, pz = WorldLayout.pad(pad)
		if WorldLayout.radius(actor.pos.X, actor.pos.Z) > Config.Capture.HoldRadius - 1.5 then
			BotBody.goTo(actor, bot.body, px, pz)
		else
			BotBody.stop(bot.body)
			if not view.holding then
				self.ctx.capture:request(actor, "start", pad, now)
			end
		end
	elseif intent.kind == "attack" then
		attack(self, bot, intent, now)
		if not intent.hold and not view.isOwner and intent.x and intent.z then
			BotBody.goTo(actor, bot.body, intent.x, intent.z)
		end
	elseif intent.kind == "approach" then
		if intent.x and intent.z then
			BotBody.goTo(actor, bot.body, intent.x, intent.z)
		end
	elseif intent.kind == "keep" then
		-- Small steps near the lever keep an owner from being an easy still target.
		if now >= bot.wanderAt then
			bot.wanderAt = now + bot.rng:int(700, 1_600)
			local x, z = WorldLayout.polar(bot.rng:float() * math.pi * 2, bot.rng:int(2, 7))
			BotBody.goTo(actor, bot.body, x, z)
		end
	elseif intent.kind == "retreat" then
		local bestX, bestZ, best = 0, 0, math.huge
		for _, cover in WorldLayout.Covers do
			local distance = (cover.x - actor.pos.X) ^ 2 + (cover.z - actor.pos.Z) ^ 2
			if distance < best then
				best = distance
				bestX, bestZ = WorldLayout.polar(cover.angle, Config.World.CoverRadius + 4)
			end
		end
		BotBody.goTo(actor, bot.body, bestX, bestZ)
	end
	if view.holding and (intent.hold or intent.kind == "hold") then
		self.ctx.capture:request(actor, "keep", 1, now)
	end
end

function BotService.step(self: any, now: number, dt: number)
	local humans = self.ctx.plots:humans()
	if humans == 0 or not self.ctx.flags:get("BotsEnabled") then
		if next(self.bots) then
			self:removeAll()
		end
		return
	end
	for _, seat in self.ctx.plots.seats do
		if seat.kind == "empty" and (seat.botAt == nil or now >= seat.botAt) then
			self:spawn(seat)
		end
	end
	for _, bot in self.bots do
		local actor = bot.actor
		BotBody.step(actor, bot.body, now, dt)
		if actor.alive and now >= actor.stunUntil then
			if now >= bot.nextThinkAt then
				bot.nextThinkAt = now + B.ThinkMs
				if bot.role == "central" then
					thinkCentral(self, bot, now)
				else
					wander(self, bot, now)
				end
			end
		end
	end
end

-- Body port used by combat ---------------------------------------------------

function BotService.bodyOf(self: any, actor: Actor): BotBody.Body?
	local bot: Bot? = self.bots[actor.actorId]
	return if bot then bot.body else nil
end

return BotService
