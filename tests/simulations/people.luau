-- Virtual people with separate entry delay, hold abandonment, target switching, aim and return time.
-- They only use the same messages a real client can send.
local People = {}

People.Skills = {
	novice = { react = 1.1, entryMin = 1.5, entryMax = 6, aim = 16, abort = 0.10, switch = 0.35, back = 1.4, economy = 0.5 },
	average = { react = 0.7, entryMin = 0.5, entryMax = 3.5, aim = 9, abort = 0.04, switch = 0.2, back = 0.7, economy = 0.8 },
	expert = { react = 0.4, entryMin = 0, entryMax = 1.5, aim = 4, abort = 0.01, switch = 0.1, back = 0.3, economy = 1 },
}

local function angleTo(ax, az, bx, bz)
	return math.atan2(bz - az, bx - ax)
end

function People.attach(g, list, rng)
	local agents = {}
	for _, row in list do
		agents[row.userId] = {
			userId = row.userId,
			skill = People.Skills[row.skill],
			skillName = row.skill,
			thinkAt = 0,
			departAt = 0,
			keepAt = 0,
			round = "",
			targetId = nil,
			wasDead = false,
			holding = false,
			pad = (row.userId % 4) + 1,
		}
	end
	local Layout = g.Layout
	local Catalogs = g.rt:shared("Catalogs")

	local function shoot(agent, actor, target, slot)
		local angle = angleTo(actor.pos.X, actor.pos.Z, target.pos.X, target.pos.Z) + math.rad((rng:float() * 2 - 1) * agent.skill.aim)
		g:attack(agent.userId, slot, math.cos(angle), math.sin(angle))
	end

	local function reach(actor)
		local now = g.rt:now()
		local held = actor.weapon
		if held and now >= (actor.readyAt.weapon or 0) then
			local weapon = Catalogs.weapon(held.id)
			if weapon.shape == "self" then
				return "weapon", 14
			elseif weapon.shape == "circle" then
				return "weapon", (weapon.radius or 6) - 1
			end
			return "weapon", math.min(weapon.range, 24) - 1
		end
		if now >= (actor.readyAt.bat or 0) then
			return "bat", 5.6
		end
		return nil, 5
	end

	local function think(agent, now)
		local actor = g:actor(agent.userId)
		if not actor or not actor.ready then
			return
		end
		local skill = agent.skill
		local round = g.ctx.round
		local state = round.state
		if not actor.alive then
			agent.wasDead = true
			agent.holding = false
			return
		end
		if agent.wasDead then
			agent.wasDead = false
			agent.thinkAt = now + skill.back * 1000
			return
		end
		local id = round:roundId()
		if id ~= agent.round then
			agent.round = id
			agent.departAt = now + rng:int(skill.entryMin * 1000, skill.entryMax * 1000)
			agent.targetId = nil
			agent.holding = false
		end
		local machine = g.ctx.capture.machine
		local hold = machine and machine.holds.holds[actor.actorId]
		if hold and now >= agent.keepAt then
			agent.keepAt = now + 200
			g:capture(agent.userId, "keep", agent.pad)
			if rng:chance(skill.abort * 0.2) then
				g:capture(agent.userId, "stop", agent.pad)
				agent.thinkAt = now + 300
			end
		end
		if now < agent.thinkAt then
			return
		end
		agent.thinkAt = now + math.floor(skill.react * 1000 * (0.35 + rng:float() * 0.3))
		if state == "Boss" then
			local x, z = Layout.polar(agent.userId, 20)
			if Layout.radius(actor.pos.X, actor.pos.Z) > 24 then
				g:walk(agent.userId, x, z)
			else
				g:attack(agent.userId, "tool", -actor.pos.X, -actor.pos.Z)
				agent.thinkAt = now + 200
			end
			return
		end
		if state == "Preview" then
			if now >= agent.departAt then
				local x, z = Layout.polar(Layout.angle(actor.seatId), 12)
				g:walk(agent.userId, x, z)
			end
			return
		end
		if (state ~= "Contest" and state ~= "Recovery") or not machine or now < agent.departAt then
			return
		end
		local px, pz = Layout.pad(agent.pad)
		local distance = Layout.radius(actor.pos.X, actor.pos.Z)
		if state == "Recovery" then
			if distance > 5 then
				g:walk(agent.userId, px, pz)
			elseif not hold then
				g:stand(agent.userId)
				g:capture(agent.userId, "start", agent.pad)
			end
			return
		end
		local entry = machine.entries[actor.actorId]
		if entry and entry.done then
			return
		end
		local owner = machine.owner and g.ctx.actors[machine.owner]
		local locked = machine:isLocked()
		local lockLeft = machine.protectUntil - machine.t
		local slot, range = reach(actor)
		-- Whoever matters most: the owner, somebody pressing the lever, or the closest person in the way.
		local target
		if owner == actor then
			local best = 16
			for otherId, other in g.ctx.actors do
				if other ~= actor and other.alive and other.ready and now >= other.spawnProtectUntil then
					local gap = math.sqrt((other.pos.X - actor.pos.X) ^ 2 + (other.pos.Z - actor.pos.Z) ^ 2)
					if machine.holds.holds[otherId] then
						gap -= 8
					end
					if gap < best then
						best = gap
						target = other
					end
				end
			end
		elseif owner and owner.alive then
			target = owner
			if rng:chance(skill.switch) then
				for otherId in machine.holds.holds do
					local other = g.ctx.actors[otherId]
					if other and other ~= actor then
						target = other
						break
					end
				end
			end
		else
			for otherId in machine.holds.holds do
				local other = g.ctx.actors[otherId]
				if other and other ~= actor then
					target = other
					break
				end
			end
		end
		if target and slot then
			local gap = math.sqrt((target.pos.X - actor.pos.X) ^ 2 + (target.pos.Z - actor.pos.Z) ^ 2)
			if gap <= range and not Layout.blocked(actor.pos.X, 1.5, actor.pos.Z, target.pos.X, 2.5, target.pos.Z) then
				shoot(agent, actor, target, slot)
			end
		end
		if owner == actor then
			local x, z = Layout.polar(rng:float() * math.pi * 2, rng:int(1, 7))
			g:walk(agent.userId, x, z)
			return
		end
		if hold then
			return
		end
		if not locked or lockLeft < skill.react * 1000 then
			if distance > 5 then
				g:walk(agent.userId, px, pz)
			elseif not locked then
				g:stand(agent.userId)
				g:capture(agent.userId, "start", agent.pad)
				agent.keepAt = now + 200
			end
		elseif owner and distance < 40 then
			local gap = math.sqrt((owner.pos.X - actor.pos.X) ^ 2 + (owner.pos.Z - actor.pos.Z) ^ 2)
			if gap > 4.5 then
				g:walk(agent.userId, owner.pos.X, owner.pos.Z)
			end
		else
			g:walk(agent.userId, px, pz)
		end
	end

	local previous = g.think
	g.think = function(now)
		if previous then
			previous(now)
		end
		for _, agent in agents do
			think(agent, now)
		end
	end
	return agents
end

-- Spends like a player who opens the factory menu between rounds.
function People.manageFactory(g, userId, rng)
	local session = g:session(userId)
	if not session then
		return
	end
	local Balance = g.rt:shared("Balance")
	local ItemOps = g.rt:server("Domain/ItemOps")
	local GrowthOps = g.rt:server("Domain/GrowthOps")
	local CraftOps = g.rt:server("Domain/CraftOps")
	local sessions = g.ctx.sessions
	local deps = { uid = g.ctx.uid, utc = g.rt:utc() }
	local spent = {}
	local function buy(name, change)
		local before = session.profile.coins
		local ok = sessions:transact(session, change, true)
		if ok then
			spent[name] = (spent[name] or 0) + before - session.profile.coins
		end
		return ok
	end
	for _ = 1, 4 do
		if not buy("slot", GrowthOps.buySlot) then
			break
		end
	end
	local profile = session.profile
	if ItemOps.firstEmptySlot(profile) and profile.coins > 1_500 then
		for index = 20, 1, -1 do
			local id = string.format("F%02d", index)
			if profile.coins >= (Balance.directPrice(id) or math.huge) * 1.5 then
				buy("direct", function(draft)
					return CraftOps.direct(draft, id, deps)
				end)
				break
			end
		end
	end
	buy("efficiency", GrowthOps.buyEfficiency)
	for id, count in table.clone(session.profile.shards) do
		if count >= (Balance.shardCost(id) or math.huge) then
			sessions:transact(session, function(draft)
				return CraftOps.fromShards(draft, id, deps)
			end, true)
		end
	end
	-- Best producers go to work.
	sessions:transact(session, function(draft)
		local items = {}
		for _, item in draft.inventory do
			table.insert(items, item)
		end
		table.sort(items, function(a, b)
			local ra, rb = Balance.itemRateMilli(a.catalogId, a.stars, a.mutation), Balance.itemRateMilli(b.catalogId, b.stars, b.mutation)
			if ra ~= rb then
				return ra > rb
			end
			return a.uid < b.uid
		end)
		draft.slots = {}
		for slot = 1, Balance.slotCount(draft) do
			if items[slot] then
				draft.slots[tostring(slot)] = items[slot].uid
			end
		end
		return true, nil
	end, true)
	buy("rebirth", GrowthOps.rebirth)
	local _ = rng
	return spent
end

return People
