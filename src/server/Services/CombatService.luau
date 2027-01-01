--!strict
-- Health, hits, weapons, projectiles and returns. Clients only send a direction; everything else is decided here.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Types = require(Shared.Types)
local Config = require(Shared.Config)
local Catalogs = require(Shared.Catalogs)
local Weapons = require(Shared.Catalogs.Weapons)
local WorldLayout = require(Shared.WorldLayout)
local Knock = require(Shared.Knock)
local Actor = require(script.Parent.Parent.Actors.Actor)

type Actor = Actor.Actor
local C = Config.Combat

export type Projectile = {
	id: number,
	kind: "boomerang" | "lob" | "trap" | "well",
	owner: string,
	generation: number,
	weapon: Types.Weapon,
	x: number,
	z: number,
	y: number,
	dx: number,
	dz: number,
	bornAt: number,
	endAt: number,
	armed: boolean,
	back: boolean,
	hits: { [string]: number },
	distance: number,
}

local CombatService = {}
CombatService.__index = CombatService

function CombatService.new(ctx: any)
	return setmetatable({
		ctx = ctx,
		projectiles = {} :: { [number]: Projectile },
		windups = {} :: { any },
		nextId = 1,
		peace = false, -- raid: no damage between actors
	}, CombatService)
end

-- Zones ----------------------------------------------------------------

function CombatService.zone(self: any, pos: Vector3): string
	if WorldLayout.radius(pos.X, pos.Z) <= Config.World.ArenaRadius then
		return "arena"
	end
	local index = self.ctx.nodes:zoneAt(pos.X, pos.Z)
	return if index then "node" .. index else "safe"
end

local function chest(actor: Actor): Vector3
	return actor.pos + Vector3.new(0, 2.5, 0)
end

local function clear(from: Vector3, to: Vector3): boolean
	return not WorldLayout.blocked(from.X, from.Y, from.Z, to.X, to.Y, to.Z)
end

function CombatService.hittable(self: any, attacker: Actor, target: Actor, zone: string, now: number): boolean
	return target ~= attacker
		and target.alive
		and target.ready
		and now >= target.spawnProtectUntil
		and self:zone(target.pos) == zone
end

-- Damage ---------------------------------------------------------------

function CombatService.damage(self: any, attacker: Actor?, target: Actor, amount: number, now: number, source: string): number
	if not target.alive or now < target.spawnProtectUntil or now < target.shieldUntil then
		return 0
	end
	local dealt = amount
	if dealt > 0 and target.halfNextHit then
		target.halfNextHit = false
		dealt = math.ceil(dealt / 2)
		self.ctx.net:present("aidUsed", { seat = target.seatId })
	end
	dealt = math.min(dealt, target.hp)
	if amount > 0 then
		target.hp -= dealt
		target.lastHurtAt = now
		target.regenCarry = 0
	end
	if attacker then
		attacker.lastHostileAt = now
		target.lastHostileAt = now
		self.ctx.hooks.hurt(attacker, target, dealt)
	end
	self:cancelRecall(target)
	if target.hp <= 0 then
		self:knockOut(target, attacker, now, source)
	end
	return dealt
end

function CombatService.knockOut(self: any, actor: Actor, by: Actor?, now: number, source: string)
	if not actor.alive then
		return
	end
	actor.alive = false
	actor.hp = 0
	actor.weapon = nil
	actor.recallUntil = nil
	actor.respawnAt = now + C.RespawnMs
	Actor.clearEffects(actor)
	self.ctx.status:refreshMobility(actor, now)
	self.ctx.bodies:setVisible(actor, false)
	self.ctx.hooks.interrupted(actor, "down")
	self.ctx.hooks.down(actor, by)
	self.ctx.net:present("down", { seat = actor.seatId, x = actor.pos.X, y = actor.pos.Y, z = actor.pos.Z, source = source })
end

function CombatService.respawn(self: any, actor: Actor, now: number, home: boolean?)
	local x, z
	if home then
		x, z = WorldLayout.home(actor.seatId)
	else
		x, z = WorldLayout.respawn(actor.seatId)
	end
	actor.alive = true
	actor.hp = C.MaxHp
	actor.respawnAt = nil
	actor.regenCarry = 0
	actor.lastHurtAt = now
	Actor.clearEffects(actor)
	actor.spawnProtectUntil = now + C.SpawnProtectMs
	self.ctx.bodies:teleport(actor, x, 0, z, -x, -z)
	self.ctx.bodies:setVisible(actor, true)
	self.ctx.status:refreshMobility(actor, now)
end

-- Weapons --------------------------------------------------------------

function CombatService.giveWeapon(self: any, actor: Actor, weaponId: string, uses: number, source: string, expiresAt: number?)
	actor.weapon = { id = weaponId, uses = uses, source = source, expiresAt = expiresAt }
	actor.readyAt.weapon = 0
	self.ctx.net:present("weapon", { seat = actor.seatId, weapon = weaponId, uses = uses, source = source })
end

function CombatService.rollWeapon(_self: any, rng: any): string
	local roll = rng:int(1, 100)
	local odds = C.WeaponOdds
	local tier = if roll <= odds.common then "common" elseif roll <= odds.common + odds.special then "special" else "ultra"
	return rng:pick(Catalogs.weaponTier(tier)).id
end

function CombatService.clearWeapons(self: any)
	for _, actor in self.ctx.actors do
		actor.weapon = nil
	end
	self:clearProjectiles()
end

function CombatService.clearProjectiles(self: any)
	for id in self.projectiles do
		self.ctx.net:present("projectileEnd", { id = id })
	end
	table.clear(self.projectiles)
	table.clear(self.windups)
end

-- Removes everything an old robot left behind.
function CombatService.purge(self: any, actorId: string)
	for id, projectile in self.projectiles do
		if projectile.owner == actorId then
			self.projectiles[id] = nil
		end
	end
	for index = #self.windups, 1, -1 do
		if self.windups[index].actorId == actorId then
			table.remove(self.windups, index)
		end
	end
end

-- Hit shapes -----------------------------------------------------------

local function flat(aim: Vector3): (number, number)
	local length = math.sqrt(aim.X * aim.X + aim.Z * aim.Z)
	if length < 1e-3 then
		return 0, -1
	end
	return aim.X / length, aim.Z / length
end

function CombatService.lineTarget(self: any, actor: Actor, aim: Vector3, range: number, now: number): (Actor?, number)
	local zone = self:zone(actor.pos)
	local origin = actor.pos + Vector3.new(0, C.MuzzleHeight, 0)
	local dx, dz = flat(aim)
	local flatLength = math.max(1e-3, math.sqrt(aim.X * aim.X + aim.Z * aim.Z))
	local slope = aim.Y / flatLength
	local best: Actor? = nil
	local bestAlong = math.huge
	for _, target in self.ctx.actors do
		if self:hittable(actor, target, zone, now) then
			local rx, rz = target.pos.X - origin.X, target.pos.Z - origin.Z
			local along = rx * dx + rz * dz
			local across = math.abs(rx * dz - rz * dx)
			local distance = math.sqrt(rx * rx + rz * rz)
			if along > 0 and distance <= range and across <= C.LineTolerance and along < bestAlong then
				local rayY = origin.Y + slope * along
				if rayY >= target.pos.Y - 2.5 and rayY <= target.pos.Y + 7.5 and clear(origin, chest(target)) then
					best = target
					bestAlong = along
				end
			end
		end
	end
	return best, bestAlong
end

function CombatService.coneTargets(self: any, actor: Actor, aim: Vector3, range: number, angle: number, now: number): { Actor }
	local zone = self:zone(actor.pos)
	local origin = actor.pos + Vector3.new(0, C.MuzzleHeight, 0)
	local dx, dz = flat(aim)
	local limit = math.cos(math.rad(angle / 2))
	local found = {}
	for _, target in self.ctx.actors do
		if self:hittable(actor, target, zone, now) then
			local rx, rz = target.pos.X - origin.X, target.pos.Z - origin.Z
			local distance = math.sqrt(rx * rx + rz * rz)
			if distance <= range and math.abs(target.pos.Y - actor.pos.Y) <= 7 then
				local facing = if distance < 0.5 then 1 else (rx * dx + rz * dz) / distance
				if facing >= limit - 1e-6 and clear(origin, chest(target)) then
					table.insert(found, target)
				end
			end
		end
	end
	table.sort(found, function(a: Actor, b: Actor): boolean
		return (a.pos - actor.pos).Magnitude < (b.pos - actor.pos).Magnitude
	end)
	return found
end

function CombatService.circleTargets(self: any, owner: Actor, x: number, y: number, z: number, radius: number, now: number): { Actor }
	local origin = Vector3.new(x, y + C.MuzzleHeight, z)
	local zone = self:zone(Vector3.new(x, y, z))
	local found = {}
	for _, target in self.ctx.actors do
		if self:hittable(owner, target, zone, now) then
			local rx, rz = target.pos.X - x, target.pos.Z - z
			if rx * rx + rz * rz <= radius * radius and math.abs(target.pos.Y - y) <= 9 and clear(origin, chest(target)) then
				table.insert(found, target)
			end
		end
	end
	table.sort(found, function(a: Actor, b: Actor): boolean
		local da = (a.pos.X - x) ^ 2 + (a.pos.Z - z) ^ 2
		local db = (b.pos.X - x) ^ 2 + (b.pos.Z - z) ^ 2
		if da ~= db then
			return da < db
		end
		return a.seatId < b.seatId
	end)
	return found
end

-- Where a thrown item lands: aimed ground point, capped by range and stopped before a wall.
function CombatService.landing(_self: any, actor: Actor, aim: Vector3, range: number): (number, number, number)
	local dx, dz = flat(aim)
	local height = actor.pos.Y + C.MuzzleHeight
	local flatLength = math.max(1e-3, math.sqrt(aim.X * aim.X + aim.Z * aim.Z))
	local reach = range
	if aim.Y < -0.05 then
		reach = math.clamp(height / (-aim.Y / flatLength), 2, range)
	end
	local ox, oz = actor.pos.X, actor.pos.Z
	while reach > 1 and WorldLayout.blocked(ox, height, oz, ox + dx * reach, 0.5, oz + dz * reach) do
		reach -= 0.5
	end
	return ox + dx * reach, oz + dz * reach, reach
end

-- Effects on a target --------------------------------------------------

local function strike(self: any, actor: Actor, target: Actor, weapon: Types.Weapon, fromX: number, fromZ: number, now: number)
	local status = self.ctx.status
	local dx, dz = target.pos.X - fromX, target.pos.Z - fromZ
	if now < target.shieldUntil then
		self.ctx.net:present("blocked", { seat = target.seatId })
		return
	end
	local effect = weapon.effect
	if weapon.push > 0 then
		status:push(target, dx, dz, weapon.push, now, 6)
	end
	if effect == "freeze" or effect == "trip" or effect == "chain" then
		status:control(target, effect, weapon.effectMs or 500, now)
	elseif effect == "lift" then
		if status:control(target, "lift", weapon.effectMs or 500, now) then
			self.ctx.bodies:impulse(target, 0, 0, Weapons.LiftSpeed)
		end
	elseif effect == "float" then
		if status:control(target, "float", weapon.effectMs or 900, now) then
			self.ctx.bodies:float(target, weapon.effectMs or 900, Weapons.FloatHeight)
		end
	elseif effect == "slow" then
		status:slow(target, weapon.effectMs or 2_000, now)
	elseif effect == "pull" then
		if status:control(target, "pull", weapon.effectMs or 300, now) then
			local distance = math.max(0, math.sqrt(dx * dx + dz * dz) - 3)
			status:push(target, -dx, -dz, Knock.speedFor(math.min(Weapons.PullDistance, distance)), now)
		end
	end
	-- Zero-damage control still counts as contact for recall and participation.
	self:damage(actor, target, weapon.damage, now, weapon.id)
end

local function swapPlaces(self: any, actor: Actor, target: Actor, now: number): boolean
	local a, b = actor.pos, target.pos
	local grow = Config.Movement.BodyRadius
	if math.abs(a.Y) > 3 or math.abs(b.Y) > 3 or WorldLayout.insideCover(a.X, a.Z, grow) or WorldLayout.insideCover(b.X, b.Z, grow) then
		return false
	end
	if now < target.shieldUntil or not self.ctx.status:canControl(target, now) then
		return false
	end
	self.ctx.status:control(target, "swap", 1, now)
	self.ctx.hooks.interrupted(actor, "swap")
	self.ctx.bodies:teleport(actor, b.X, b.Y, b.Z, a.X - b.X, a.Z - b.Z)
	self.ctx.bodies:teleport(target, a.X, a.Y, a.Z, b.X - a.X, b.Z - a.Z)
	self:damage(actor, target, 0, now, "W11")
	return true
end

-- Attacks --------------------------------------------------------------

function CombatService.endProtection(self: any, actor: Actor, now: number)
	actor.spawnProtectUntil = math.min(actor.spawnProtectUntil, now)
	if actor.shieldUntil > now then
		actor.shieldUntil = now
		self.ctx.net:present("shieldEnd", { seat = actor.seatId })
	end
end

local function fire(self: any, actor: Actor, weapon: Types.Weapon, aim: Vector3, now: number): boolean
	local x, z = actor.pos.X, actor.pos.Z
	local shape = weapon.shape
	if shape == "line" then
		local target, along = self:lineTarget(actor, aim, weapon.range, now)
		if weapon.effect == "swap" then
			if not target or not swapPlaces(self, actor, target, now) then
				return false -- nothing valid to swap with, so the charge is kept
			end
		elseif target then
			strike(self, actor, target, weapon, x, z, now)
		end
		self.ctx.net:present("shot", { seat = actor.seatId, weapon = weapon.id, aim = aim, reach = if target then along else weapon.range })
		return true
	elseif shape == "cone" then
		local range, angle = weapon.range, weapon.angle or 60
		if weapon.id == "W00" and now < actor.giantUntil then
			range *= Weapons.GiantFactor
		end
		if weapon.effect == "clear" then
			local dx, dz = flat(aim)
			for id, projectile in self.projectiles do
				local rx, rz = projectile.x - x, projectile.z - z
				local distance = math.sqrt(rx * rx + rz * rz)
				if projectile.owner ~= actor.actorId and distance <= range and (rx * dx + rz * dz) >= distance * math.cos(math.rad(angle / 2)) then
					self.projectiles[id] = nil
					self.ctx.net:present("projectileEnd", { id = id })
				end
			end
		end
		for index, target in self:coneTargets(actor, aim, range, angle, now) do
			if weapon.effect == "pull" and index > 1 then
				break
			end
			strike(self, actor, target, weapon, x, z, now)
		end
		self.ctx.net:present("shot", { seat = actor.seatId, weapon = weapon.id, aim = aim, reach = range })
		return true
	elseif shape == "circle" then
		if weapon.windupMs then
			table.insert(self.windups, { at = now + weapon.windupMs, actorId = actor.actorId, generation = actor.generation, weapon = weapon })
			self.ctx.net:present("warn", { seat = actor.seatId, weapon = weapon.id, x = x, y = actor.pos.Y, z = z, radius = weapon.radius, ms = weapon.windupMs })
			return true
		end
		local targets = self:circleTargets(actor, x, actor.pos.Y, z, weapon.radius or 6, now)
		local seats = {}
		for index, target in targets do
			if weapon.effect == "chain" and index > Weapons.ChainTargets then
				break
			end
			table.insert(seats, target.seatId)
			strike(self, actor, target, weapon, x, z, now)
		end
		self.ctx.net:present("burst", { seat = actor.seatId, weapon = weapon.id, x = x, y = actor.pos.Y, z = z, radius = weapon.radius, seats = seats })
		return true
	elseif shape == "self" then
		if weapon.effect == "shield" then
			actor.shieldUntil = now + (weapon.effectMs or 2_000)
		elseif weapon.effect == "giant" then
			actor.giantUntil = now + (weapon.effectMs or 5_000)
		end
		self.ctx.net:present("status", { seat = actor.seatId, kind = weapon.effect, ms = weapon.effectMs })
		return true
	end
	-- Everything left is a projectile.
	local dx, dz = flat(aim)
	local id = self.nextId
	self.nextId += 1
	local landX, landZ, reach = x, z, weapon.range
	if shape ~= "boomerang" then
		landX, landZ, reach = self:landing(actor, aim, weapon.range)
	end
	local flight = math.floor(reach / C.ProjectileSpeed * 1_000)
	local life = if shape == "trap" then Weapons.TrapLifeMs else 0
	if shape == "well" then
		life = weapon.effectMs or 1_000
	elseif shape == "boomerang" then
		flight = 0
		life = math.floor(weapon.range * 2 / C.ProjectileSpeed * 1_000)
	end
	self.projectiles[id] = {
		id = id,
		kind = shape :: any,
		owner = actor.actorId,
		generation = actor.generation,
		weapon = weapon,
		x = if shape == "boomerang" then x else landX,
		z = if shape == "boomerang" then z else landZ,
		y = actor.pos.Y,
		dx = dx,
		dz = dz,
		bornAt = now + flight,
		endAt = now + flight + life,
		armed = false,
		back = false,
		hits = {},
		distance = 0,
	}
	self.ctx.net:present("projectile", {
		id = id,
		kind = shape,
		seat = actor.seatId,
		weapon = weapon.id,
		fromX = x,
		fromZ = z,
		x = landX,
		z = landZ,
		dx = dx,
		dz = dz,
		flight = flight,
		life = life,
		radius = weapon.radius,
	})
	return true
end

-- Returns a reason code when the request is refused.
function CombatService.attack(self: any, actor: Actor, slot: string, aim: Vector3, now: number): (boolean, string?)
	if not Actor.canAct(actor, now) then
		return false, "cannot_act"
	end
	local zone = self:zone(actor.pos)
	if zone == "safe" then
		return false, "safe_zone"
	end
	if self.peace then
		return false, "raid_peace"
	end
	local weapon: Types.Weapon
	if slot == "weapon" then
		local held = actor.weapon
		if not held then
			return false, "no_weapon"
		end
		if zone ~= "arena" then
			return false, "bat_only"
		end
		if held.expiresAt and now >= held.expiresAt then
			actor.weapon = nil
			return false, "no_weapon"
		end
		weapon = Catalogs.weapon(held.id) :: Types.Weapon
	else
		slot = "bat"
		weapon = Catalogs.weapon("W00") :: Types.Weapon
	end
	if now < (actor.readyAt[slot] or 0) then
		return false, "cooldown"
	end
	self:endProtection(actor, now)
	self:cancelRecall(actor)
	if aim.Magnitude > 1e-3 then
		local dx, dz = flat(aim)
		actor.facing = Vector3.new(dx, 0, dz)
	end
	if not fire(self, actor, weapon, aim, now) then
		return false, "no_target"
	end
	actor.readyAt[slot] = now + weapon.cooldownMs
	actor.lastActionAt = now
	actor.lastHostileAt = now
	if slot == "weapon" then
		local held = actor.weapon
		if held then
			held.uses -= 1
			if held.uses <= 0 then
				actor.weapon = nil
			end
		end
	end
	return true, nil
end

-- Recall ---------------------------------------------------------------

function CombatService.cancelRecall(self: any, actor: Actor)
	if actor.recallUntil then
		actor.recallUntil = nil
		self.ctx.net:present("recallEnd", { seat = actor.seatId })
	end
end

function CombatService.startRecall(self: any, actor: Actor, now: number): (boolean, string?)
	local R = Config.Recall
	if not Actor.canAct(actor, now) then
		return false, "cannot_act"
	end
	if self.ctx.hooks.isCapturing(actor) then
		return false, "capturing"
	end
	if now - actor.lastHostileAt < R.AfterCombatMs then
		return false, "in_combat"
	end
	if now < actor.recallReadyAt then
		return false, "cooldown"
	end
	actor.recallUntil = now + R.CastMs
	self.ctx.net:present("recall", { seat = actor.seatId, ms = R.CastMs })
	return true, nil
end

-- Step -----------------------------------------------------------------

local function stepWindups(self: any, now: number)
	for index = #self.windups, 1, -1 do
		local windup = self.windups[index]
		if now >= windup.at then
			table.remove(self.windups, index)
			local actor = self.ctx.actors[windup.actorId]
			if actor and actor.generation == windup.generation and actor.alive and now >= actor.stunUntil then
				local weapon: Types.Weapon = windup.weapon
				local x, z = actor.pos.X, actor.pos.Z
				for _, target in self:circleTargets(actor, x, actor.pos.Y, z, weapon.radius or 6, now) do
					strike(self, actor, target, weapon, x, z, now)
				end
				self.ctx.net:present("burst", { seat = actor.seatId, weapon = weapon.id, x = x, y = actor.pos.Y, z = z, radius = weapon.radius })
			end
		end
	end
end

local function stepProjectile(self: any, projectile: Projectile, now: number, dt: number): boolean
	local owner: Actor? = self.ctx.actors[projectile.owner]
	if not owner or owner.generation ~= projectile.generation then
		return false
	end
	local weapon = projectile.weapon
	if projectile.kind == "boomerang" then
		local travel = C.ProjectileSpeed * dt / 1_000
		local fromX, fromZ = projectile.x, projectile.z
		if projectile.back then
			-- Comes home to wherever the thrower is now.
			local hx, hz = owner.pos.X - fromX, owner.pos.Z - fromZ
			local home = math.sqrt(hx * hx + hz * hz)
			if home <= travel then
				return false
			end
			projectile.dx, projectile.dz = hx / home, hz / home
		end
		local toX, toZ = fromX + projectile.dx * travel, fromZ + projectile.dz * travel
		local height = projectile.y + C.MuzzleHeight
		if WorldLayout.blocked(fromX, height, fromZ, toX, height, toZ) then
			if projectile.back then
				return false
			end
			projectile.back = true
			table.clear(projectile.hits)
			return now < projectile.endAt + 1_000
		end
		projectile.x, projectile.z = toX, toZ
		projectile.distance += travel
		local zone = self:zone(owner.pos)
		for _, target in self.ctx.actors do
			if self:hittable(owner, target, zone, now) and not projectile.hits[target.actorId] then
				local rx, rz = target.pos.X - toX, target.pos.Z - toZ
				local reach = (target.pos - owner.pos).Magnitude
				if rx * rx + rz * rz <= (C.LineTolerance + travel / 2) ^ 2 and reach <= weapon.range + 0.001 then
					projectile.hits[target.actorId] = now
					strike(self, owner, target, weapon, fromX, fromZ, now)
				end
			end
		end
		if not projectile.back and projectile.distance >= weapon.range then
			projectile.back = true
			table.clear(projectile.hits)
		end
		return now < projectile.endAt + 1_000
	end
	if now < projectile.bornAt then
		return true
	end
	if projectile.kind == "lob" then
		for _, target in self:circleTargets(owner, projectile.x, 0, projectile.z, weapon.radius or 5, now) do
			strike(self, owner, target, weapon, projectile.x, projectile.z, now)
		end
		self.ctx.net:present("burst", { seat = owner.seatId, weapon = weapon.id, x = projectile.x, y = 0, z = projectile.z, radius = weapon.radius })
		return false
	elseif projectile.kind == "trap" then
		local target = self:circleTargets(owner, projectile.x, 0, projectile.z, weapon.radius or 3, now)[1]
		if target and target.pos.Y < 2 then
			strike(self, owner, target, weapon, projectile.x, projectile.z, now)
			self.ctx.net:present("projectileEnd", { id = projectile.id })
			return false
		end
		return now < projectile.endAt
	end
	-- Well: a steady pull that never moves one target more than the limit.
	for _, target in self:circleTargets(owner, projectile.x, 0, projectile.z, weapon.radius or 9, now) do
		local moved = projectile.hits[target.actorId]
		if moved == nil then
			if self.ctx.status:control(target, "well", math.max(1, projectile.endAt - now), now) then
				projectile.hits[target.actorId] = 0
				moved = 0
				self:damage(owner, target, 0, now, weapon.id)
			end
		end
		if moved and moved < Weapons.WellDistance then
			local dx, dz = projectile.x - target.pos.X, projectile.z - target.pos.Z
			local distance = math.sqrt(dx * dx + dz * dz)
			local step = math.min(Weapons.WellDistance * dt / (weapon.effectMs or 1_000), Weapons.WellDistance - moved, distance)
			if step > 0.01 then
				projectile.hits[target.actorId] = moved + step
				self.ctx.bodies:drag(target, dx / distance * step, dz / distance * step, dt)
			end
		end
	end
	return now < projectile.endAt
end

function CombatService.step(self: any, now: number, dt: number)
	stepWindups(self, now)
	for id, projectile in self.projectiles do
		if not stepProjectile(self, projectile, now, dt) then
			self.projectiles[id] = nil
		end
	end
	for _, actor in self.ctx.actors do
		if actor.alive then
			if actor.hp < C.MaxHp and now - actor.lastHurtAt >= C.RegenDelayMs then
				actor.regenCarry += C.RegenPerSecond * dt / 1_000
				local whole = math.floor(actor.regenCarry)
				actor.regenCarry -= whole
				actor.hp = math.min(C.MaxHp, actor.hp + whole)
			end
			local weapon = actor.weapon
			if weapon and weapon.expiresAt and now >= weapon.expiresAt then
				actor.weapon = nil
			end
			if actor.recallUntil and now >= actor.recallUntil then
				actor.recallUntil = nil
				actor.recallReadyAt = now + Config.Recall.CooldownMs
				actor.weapon = nil
				Actor.clearEffects(actor)
				local x, z = WorldLayout.home(actor.seatId)
				self.ctx.bodies:teleport(actor, x, 0, z, -x, -z)
				self.ctx.status:refreshMobility(actor, now)
				self.ctx.net:present("recallDone", { seat = actor.seatId })
			end
		elseif actor.respawnAt and now >= actor.respawnAt then
			self:respawn(actor, now)
		end
	end
end

return CombatService
