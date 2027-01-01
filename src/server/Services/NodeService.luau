--!strict
-- Three auxiliary nodes with separate purposes, plus each player's mine, practice lever and coin pickups.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalogs = require(Shared.Catalogs)
local Balance = require(Shared.Balance)
local WorldLayout = require(Shared.WorldLayout)
local Actor = require(script.Parent.Parent.Actors.Actor)
local NodeMachine = require(script.Parent.Parent.StateMachines.NodeMachine)
local PrizeRules = require(script.Parent.Parent.Domain.PrizeRules)
local GrowthOps = require(script.Parent.Parent.Domain.GrowthOps)
local ItemOps = require(script.Parent.Parent.Domain.ItemOps)

type Actor = Actor.Actor
local N = Config.Nodes

type Node = {
	index: number,
	kind: "economy" | "gear" | "research",
	machine: NodeMachine.NodeMachine?,
	opensAt: number,
	serial: number,
	pending: { actorId: string, userId: number, until_: number }?,
}

type Dig = { rock: number, startedAt: number, keptAt: number }

local NodeService = {}
NodeService.__index = NodeService

local KINDS = { "economy", "gear", "research" }

function NodeService.new(ctx: any)
	local nodes: { Node } = {}
	for index, kind in KINDS do
		table.insert(nodes, { index = index, kind = kind :: any, machine = nil, opensAt = 0, serial = 0, pending = nil })
	end
	return setmetatable({
		ctx = ctx,
		nodes = nodes,
		rotation = 0,
		pendingTurns = 0,
		paused = false,
		digs = {} :: { [string]: Dig },
		rocks = {} :: { [string]: { [number]: number } },
		practice = {} :: { [string]: { startedAt: number, keptAt: number } },
		revision = 0,
	}, NodeService)
end

function NodeService.position(self: any, index: number): (number, number)
	return WorldLayout.node(index, self.rotation)
end

-- Robots and fights only care about a node while it is open.
function NodeService.zoneAt(self: any, x: number, z: number): number?
	for _, node in self.nodes do
		if node.machine and node.machine.phase ~= "done" then
			local nx, nz = self:position(node.index)
			if (x - nx) ^ 2 + (z - nz) ^ 2 <= N.KeepRadius ^ 2 then
				return node.index
			end
		end
	end
	return nil
end

-- The outpost nearest to where this person comes back, for the "earn somewhere calmer" hint.
function NodeService.calmSpot(self: any, actor: Actor): (number?, number?)
	if self.paused then
		return nil, nil
	end
	local fromX, fromZ = WorldLayout.respawn(actor.seatId)
	local bestX: number?, bestZ: number?, best = nil, nil, math.huge
	for _, node in self.nodes do
		if node.machine and node.machine.phase ~= "done" then
			local x, z = self:position(node.index)
			local gap = (x - fromX) ^ 2 + (z - fromZ) ^ 2
			if gap < best then
				bestX, bestZ, best = x, z, gap
			end
		end
	end
	return bestX, bestZ
end

function NodeService.isOwner(self: any, actorId: string): boolean
	for _, node in self.nodes do
		if node.machine and node.machine.owner == actorId then
			return true
		end
	end
	return false
end

function NodeService.queueTurn(self: any)
	self.pendingTurns += 1
end

-- The whole layout turns between rounds, and only while no node is being fought over.
function NodeService.roundEdge(self: any)
	if self.pendingTurns == 0 then
		return
	end
	for _, node in self.nodes do
		if node.machine and node.machine.phase == "contest" then
			return
		end
	end
	self.rotation = (self.rotation + Config.World.NodeRotateStep * self.pendingTurns) % 360
	self.pendingTurns = 0
	self.revision += 1
	self.ctx.world:placeNodes(self.rotation)
end

function NodeService.setPaused(self: any, paused: boolean)
	self.paused = paused
	if paused then
		for _, node in self.nodes do
			if node.machine and node.machine.phase ~= "done" then
				node.machine = nil
				node.opensAt = 0
			end
		end
	end
	self.revision += 1
end

function NodeService.remove(self: any, actorId: string)
	for _, node in self.nodes do
		if node.machine then
			node.machine:remove(actorId)
		end
		if node.pending and node.pending.actorId == actorId then
			node.pending = nil
		end
	end
	self.digs[actorId] = nil
	self.rocks[actorId] = nil
	self.practice[actorId] = nil
end

function NodeService.interrupt(self: any, actor: Actor)
	for _, node in self.nodes do
		if node.machine then
			node.machine:stopHold(actor.actorId)
		end
	end
	self.digs[actor.actorId] = nil
	self.practice[actor.actorId] = nil
end

-- Reach ---------------------------------------------------------------------

local function within(actor: Actor?, x: number, z: number, radius: number): boolean
	return actor ~= nil and (actor.pos.X - x) ^ 2 + (actor.pos.Z - z) ^ 2 <= radius * radius and math.abs(actor.pos.Y) <= 6
end

local function canUse(self: any, actorId: string, node: Node, radius: number): boolean
	local actor: Actor? = self.ctx.actors[actorId]
	if not actor or not Actor.canAct(actor, self.ctx.clock.now()) or self.ctx.capture:isOwner(actorId) then
		return false
	end
	local x, z = self:position(node.index)
	return within(actor, x, z, radius)
end

-- Input ---------------------------------------------------------------------

local function useNode(self: any, actor: Actor, node: Node, action: string, now: number): (boolean, string?)
	local machine = node.machine
	if self.paused or not machine or actor.kind ~= "human" then
		return false, "node_closed"
	end
	if action == "start" then
		if self.ctx.capture:isBusy(actor.actorId) then
			return false, "capturing"
		end
		self.ctx.combat:endProtection(actor, now)
		self.ctx.combat:cancelRecall(actor)
		actor.lastActionAt = now
		return machine:startHold(actor.actorId, now, canUse(self, actor.actorId, node, N.HoldRadius))
	elseif action == "keep" then
		return machine:keepHold(actor.actorId, now), nil
	end
	return machine:stopHold(actor.actorId), nil
end

local function useMine(self: any, actor: Actor, rock: number, action: string, now: number): (boolean, string?)
	local x, z = WorldLayout.minePosition(actor.seatId, rock)
	if action == "start" then
		local rocks = self.rocks[actor.actorId] or {}
		if now < (rocks[rock] or 0) then
			return false, "rock_empty"
		end
		if not within(actor, x, z, Config.Mine.Radius) then
			return false, "out_of_reach"
		end
		self.digs[actor.actorId] = { rock = rock, startedAt = now, keptAt = now }
		return true, nil
	elseif action == "keep" then
		local dig: Dig? = self.digs[actor.actorId]
		if dig and dig.rock == rock then
			dig.keptAt = now
			return true, nil
		end
		return false, "no_hold"
	end
	self.digs[actor.actorId] = nil
	return true, nil
end

local function usePractice(self: any, actor: Actor, action: string, now: number): (boolean, string?)
	local x, z = WorldLayout.practiceLever(actor.seatId)
	if action == "start" then
		if not within(actor, x, z, Config.Capture.HoldRadius) then
			return false, "out_of_reach"
		end
		self.practice[actor.actorId] = { startedAt = now, keptAt = now }
	elseif action == "keep" then
		local hold = self.practice[actor.actorId]
		if hold then
			hold.keptAt = now
		end
	else
		self.practice[actor.actorId] = nil
	end
	return true, nil
end

function NodeService.interact(self: any, actor: Actor, nodeId: string, action: string, now: number): (boolean, string?)
	if action ~= "stop" and not Actor.canAct(actor, now) then
		return false, "cannot_act"
	end
	local kind, number = string.match(nodeId, "^(%a+):?(%d*)$")
	local index = tonumber(number) or 0
	if kind == "node" and self.nodes[index] then
		return useNode(self, actor, self.nodes[index], action, now)
	elseif kind == "mine" and index >= 1 and index <= Config.World.MineralCount then
		return useMine(self, actor, index, action, now)
	elseif kind == "practice" then
		return usePractice(self, actor, action, now)
	end
	return false, "unknown_node"
end

-- Rewards --------------------------------------------------------------------

local function giveGear(self: any, node: Node, weaponId: string, now: number)
	local pending = node.pending
	node.pending = nil
	local actor: Actor? = if pending then self.ctx.actors[pending.actorId] else nil
	if not actor or not actor.alive then
		return
	end
	local weapon = Catalogs.weapon(weaponId)
	if weapon then
		self.ctx.combat:giveWeapon(actor, weaponId, math.ceil(weapon.uses / 2), "gear", now + N.gear.LifeMs)
	end
end

function NodeService.chooseGear(self: any, actor: Actor, weaponId: string?, now: number): (boolean, string?)
	if not weaponId or not table.find(N.gear.Choices, weaponId) then
		return false, "bad_choice"
	end
	for _, node in self.nodes do
		if node.pending and node.pending.actorId == actor.actorId then
			giveGear(self, node, weaponId, now)
			return true, nil
		end
	end
	return false, "no_choice"
end

local function reward(self: any, node: Node, winnerId: string, now: number)
	local actor: Actor? = self.ctx.actors[winnerId]
	if not actor or not actor.userId then
		return
	end
	local userId = actor.userId :: number
	local rewardId = string.format("%s/node%d-%d/%d", self.ctx.job, node.index, node.serial, userId)
	if node.kind == "economy" then
		local tier = PrizeRules.tier("economy", self.ctx.prizeRng)
		local producer = self.ctx.prizeRng:pick(Catalogs.tier(tier))
		local given = self.ctx.rewards:grantOnce(userId, rewardId, { kind = "product", catalogId = producer.id }, "economy_node")
		if given then
			self.ctx.net:presentTo(userId, "gained", { rewards = given })
			self.ctx.sessions:saveSoon(self.ctx.sessions:get(userId))
		end
	elseif node.kind == "gear" then
		node.pending = { actorId = winnerId, userId = userId, until_ = now + N.gear.ChoiceMs }
		self.ctx.net:presentTo(userId, "gearChoice", { choices = N.gear.Choices, ms = N.gear.ChoiceMs })
	else
		local session = self.ctx.sessions:get(userId)
		if session then
			local take = 0
			self.ctx.sessions:transact(session, function(profile: any): (boolean, string?)
				take = GrowthOps.useWindow(profile, "nodeDust", GrowthOps.hourKey(self.ctx.clock.utc()), N.research.Dust, N.research.DustPerHour)
				return true, nil
			end, true)
			local entry = if take > 0 then { kind = "dust", amount = take } else { kind = "coins", amount = N.research.OverflowCoins }
			local given = self.ctx.rewards:grantOnce(userId, rewardId, entry, "research_node")
			if given then
				self.ctx.net:presentTo(userId, "gained", { rewards = given })
			end
		end
	end
	self.ctx.net:present("nodeWon", { node = node.index, seat = actor.seatId })
end

local function finishDig(self: any, actor: Actor, dig: Dig, now: number)
	local session = self.ctx.sessions:get(actor.userId)
	if not session then
		return
	end
	local rocks = self.rocks[actor.actorId] or {}
	self.rocks[actor.actorId] = rocks
	rocks[dig.rock] = now + Config.Mine.RespawnMs
	local dust = 0
	self.ctx.sessions:transact(session, function(profile: any): (boolean, string?)
		dust = GrowthOps.useWindow(profile, "mineDust", GrowthOps.hourKey(self.ctx.clock.utc()), Config.Mine.Dust, Config.Mine.DustPerHour)
		profile.dust += dust
		Balance.addMilli(profile, Config.Mine.Coins * 1_000)
		return true, nil
	end, true)
	self.ctx.net:presentTo(actor.userId, "mined", { rock = dig.rock, coins = Config.Mine.Coins, dust = dust, ms = Config.Mine.RespawnMs })
	self.ctx.sessions:progress(actor.userId, "daily", "mine", 1)
	self.ctx.analytics:economy(actor.userId, "source", "coins", Config.Mine.Coins, "mine", session.profile.coins)
	if dust > 0 then
		self.ctx.analytics:economy(actor.userId, "source", "dust", dust, "mine", session.profile.dust)
	end
end

-- The practice producer is paid once per account, whatever else the player already owns.
function NodeService.finishPractice(self: any, actor: Actor)
	local session = self.ctx.sessions:get(actor.userId)
	if not session then
		return
	end
	if session.profile.flags.practiceClaimed then
		self.ctx.net:presentTo(actor.userId, "practiceDone", { granted = false })
		return
	end
	local placed: number? = nil
	local ok = self.ctx.sessions:transact(session, function(profile: any): (boolean, string?)
		if profile.flags.practiceClaimed then
			return false, "already_claimed"
		end
		profile.flags.practiceClaimed = true
		local where, uid = ItemOps.grant(profile, {
			catalogId = Config.Economy.PracticeProducer,
			source = "practice",
			bound = true,
			noDust = true,
		}, { uid = self.ctx.uid, utc = self.ctx.clock.utc() })
		local slot = ItemOps.firstEmptySlot(profile)
		if where == "storage" and uid and slot then
			ItemOps.place(profile, uid, slot)
			placed = slot
		end
		return true, nil
	end, true)
	if ok then
		self.ctx.plots:publishUser(actor.userId)
		self.ctx.sessions:saveSoon(session)
		self.ctx.net:presentTo(actor.userId, "practiceDone", { granted = true, slot = placed })
		self.ctx.hooks.tutorialClaimed(actor.userId)
	end
end

-- Step ------------------------------------------------------------------------

function NodeService.step(self: any, now: number)
	local live = self.ctx.plots:readyHumans() > 0 and not self.paused
	local chaos = self.ctx.round.round ~= nil and self.ctx.round.round.kind == "chaos"
	for _, node in self.nodes do
		if node.pending and now >= node.pending.until_ then
			giveGear(self, node, N.gear.Choices[1], now)
		end
		local machine: NodeMachine.NodeMachine? = node.machine
		if machine then
			local before = machine.revision
			local winner = machine:step(now, function(id: string): boolean
				return canUse(self, id, node, N.HoldRadius)
			end, function(id: string): boolean
				return canUse(self, id, node, N.KeepRadius)
			end)
			if machine.revision ~= before then
				self.revision += 1
			end
			if winner then
				reward(self, node, winner, now)
				node.machine = nil
				node.opensAt = now + (N :: any)[node.kind].RespawnMs
			elseif node.kind == "gear" and chaos then
				node.machine = nil
				node.opensAt = now
			end
		elseif live and now >= node.opensAt and not (node.kind == "gear" and chaos) then
			node.machine = NodeMachine.new(now)
			node.serial += 1
			self.revision += 1
		end
	end
	for actorId, dig in self.digs do
		local actor: Actor? = self.ctx.actors[actorId]
		local x, z = 0, 0
		if actor then
			x, z = WorldLayout.minePosition(actor.seatId, dig.rock)
		end
		if not actor or not Actor.canAct(actor, now) or now - dig.keptAt > Config.Capture.KeepAliveTimeoutMs or not within(actor, x, z, Config.Mine.Radius) then
			self.digs[actorId] = nil
		elseif now - dig.startedAt >= Config.Mine.HoldMs then
			self.digs[actorId] = nil
			finishDig(self, actor, dig, now)
		end
	end
	for actorId, hold in self.practice do
		local actor: Actor? = self.ctx.actors[actorId]
		if not actor or not Actor.canAct(actor, now) or now - hold.keptAt > Config.Capture.KeepAliveTimeoutMs then
			self.practice[actorId] = nil
		elseif now - hold.startedAt >= Config.Capture.HoldMs then
			self.practice[actorId] = nil
			self:finishPractice(actor)
		end
	end
end

function NodeService.publicView(self: any, now: number): { any }
	local view = {}
	for _, node in self.nodes do
		local machine: NodeMachine.NodeMachine? = node.machine
		local ownerActor: Actor? = if machine and machine.owner then self.ctx.actors[machine.owner] else nil
		table.insert(view, {
			kind = node.kind,
			phase = if self.paused then "paused" elseif machine then machine.phase else "cooldown",
			owner = if ownerActor then ownerActor.seatId else 0,
			streak = if machine and ownerActor then machine.t - machine.ownerSince else 0,
			left = if machine and machine.phase == "contest"
				then math.max(0, N.ContestMs - (machine.t - machine.startedAt))
				elseif machine then 0
				else math.max(0, node.opensAt - now),
		})
	end
	return view
end

return NodeService
