--!strict
-- Deterministic automatic battle on a 24 x 10 plane. Stars, mutations and income never enter the maths.

local Config = require(script.Parent.Config)
local Catalogs = require(script.Parent.Catalogs)
local Rng = require(script.Parent.Rng)

local A = Config.Arena

export type Unit = {
	id: number,
	side: number,
	slot: number,
	family: string,
	hp: number,
	maxHp: number,
	shield: number,
	x: number,
	y: number,
	readyAt: number,
}

export type LogEvent = { t: number, kind: "hit" | "down", from: number, to: number, amount: number }

export type Battle = {
	winner: number, -- 1 or 2
	ticks: number,
	reason: "wipe" | "hp" | "damage" | "seed",
	hpRatio: { number },
	damage: { number },
	events: { LogEvent },
	frames: { buffer }, -- one per FrameTicks; 4 bytes per unit: x*10, y*20, hp%, alive
	units: { { side: number, slot: number, family: string } },
}

local ArenaSim = {}

-- A card is either a producer id the player owns or a free family training card such as "A".
function ArenaSim.familyOf(card: string): string?
	if card == "A" or card == "M" or card == "R" then
		return card
	end
	local producer = Catalogs.producer(card)
	return if producer then producer.family else nil
end

function ArenaSim.cost(cards: { string }): number
	local total = 0
	for _, card in cards do
		local family = ArenaSim.familyOf(card)
		if family then
			total += A.Families[family].cost
		end
	end
	return total
end

-- `owned` maps producer id to how many copies the player holds.
function ArenaSim.validate(cards: { string }, owned: { [string]: number }): (boolean, string?)
	if #cards == 0 or #cards > A.Slots then
		return false, "arena_size"
	end
	local used: { [string]: number } = {}
	for _, card in cards do
		if not ArenaSim.familyOf(card) then
			return false, "arena_unknown"
		end
		used[card] = (used[card] or 0) + 1
		if used[card] > A.MaxCopies then
			return false, "arena_copies"
		end
		if Catalogs.producer(card) and used[card] > (owned[card] or 0) then
			return false, "arena_not_owned"
		end
	end
	if ArenaSim.cost(cards) > A.Budget then
		return false, "arena_cost"
	end
	return true, nil
end

local function spawnSide(units: { Unit }, side: number, cards: { string })
	for slot, card in cards do
		local family = ArenaSim.familyOf(card) :: string
		local stats = A.Families[family]
		for index = 1, stats.count do
			local spread = (index - (stats.count + 1) / 2) * 0.3
			table.insert(units, {
				id = #units + 1,
				side = side,
				slot = slot,
				family = family,
				hp = stats.hp,
				maxHp = stats.hp,
				shield = if family == "W" then A.WhaleShield else 0,
				x = if side == 1 then A.LeftX else A.RightX,
				y = A.Rows[slot] + spread,
				readyAt = 0,
			})
		end
	end
end

local function nearest(units: { Unit }, unit: Unit): (Unit?, number)
	local best: Unit? = nil
	local bestDistance = math.huge
	for _, other in units do
		if other.side ~= unit.side and other.hp > 0 then
			local dx, dy = other.x - unit.x, other.y - unit.y
			local distance = dx * dx + dy * dy
			if distance < bestDistance then
				best = other
				bestDistance = distance
			end
		end
	end
	return best, math.sqrt(bestDistance)
end

local function snapshot(units: { Unit }): buffer
	local frame = buffer.create(#units * 4)
	for index, unit in units do
		local at = (index - 1) * 4
		buffer.writeu8(frame, at, math.clamp(math.floor(unit.x * 10 + 0.5), 0, 255))
		buffer.writeu8(frame, at + 1, math.clamp(math.floor(unit.y * 20 + 0.5), 0, 255))
		buffer.writeu8(frame, at + 2, math.clamp(math.ceil(unit.hp / unit.maxHp * 100), 0, 100))
		buffer.writeu8(frame, at + 3, if unit.hp > 0 then 1 else 0)
	end
	return frame
end

function ArenaSim.fight(left: { string }, right: { string }, seed: number): Battle
	local units: { Unit } = {}
	spawnSide(units, 1, left)
	spawnSide(units, 2, right)
	local events: { LogEvent } = {}
	local frames: { buffer } = { snapshot(units) }
	local damage = { 0, 0 }
	local maxTicks = A.MaxMs / A.TickMs
	local ticks = 0
	local winner = 0
	local reason: "wipe" | "hp" | "damage" | "seed" = "wipe"

	local function alive(side: number): boolean
		for _, unit in units do
			if unit.side == side and unit.hp > 0 then
				return true
			end
		end
		return false
	end

	for tick = 1, maxTicks do
		ticks = tick
		local now = tick * A.TickMs
		local pending: { { from: Unit, to: Unit, amount: number } } = {}
		-- Decide from one shared picture, then move, then apply every hit together.
		local moves: { { unit: Unit, x: number, y: number } } = {}
		for _, unit in units do
			if unit.hp > 0 then
				local target, distance = nearest(units, unit)
				if target then
					local stats = A.Families[unit.family]
					if distance <= stats.range + 1e-9 then
						if now >= unit.readyAt then
							unit.readyAt = now + stats.periodMs
							local row: { [string]: number }? = A.Bonus[unit.family]
							local bonus: number = if row then row[target.family] or 100 else 100
							table.insert(pending, { from = unit, to = target, amount = math.floor(stats.attack * bonus / 100 + 0.5) })
							if unit.family == "D" then
								local extra = 0
								for _, other in units do
									if extra < A.SplashTargets and other ~= target and other.side ~= unit.side and other.hp > 0 then
										local dx, dy = other.x - target.x, other.y - target.y
										if dx * dx + dy * dy <= A.SplashRadius * A.SplashRadius then
											extra += 1
											table.insert(pending, { from = unit, to = other, amount = math.floor(stats.attack / 2 + 0.5) })
										end
									end
								end
							end
						end
					else
						local step = math.min(stats.speed * A.TickMs / 1000, distance - stats.range)
						table.insert(moves, {
							unit = unit,
							x = unit.x + (target.x - unit.x) / distance * step,
							y = unit.y + (target.y - unit.y) / distance * step,
						})
					end
				end
			end
		end
		for _, move in moves do
			move.unit.x = math.clamp(move.x, 0, A.Width)
			move.unit.y = math.clamp(move.y, 0, A.Height)
		end
		for _, hit in pending do
			local target = hit.to
			local amount = hit.amount
			if target.shield > 0 then
				local absorbed = math.min(target.shield, amount)
				target.shield -= absorbed
				amount -= absorbed
			end
			local before = target.hp
			target.hp = math.max(0, target.hp - amount)
			damage[hit.from.side] += before - target.hp
			table.insert(events, { t = now, kind = "hit" :: "hit", from = hit.from.id, to = target.id, amount = hit.amount })
			if before > 0 and target.hp == 0 then
				table.insert(events, { t = now, kind = "down" :: "down", from = hit.from.id, to = target.id, amount = 0 })
			end
		end
		if tick % A.FrameTicks == 0 then
			table.insert(frames, snapshot(units))
		end
		local leftAlive, rightAlive = alive(1), alive(2)
		if not leftAlive or not rightAlive then
			if leftAlive then
				winner = 1
			elseif rightAlive then
				winner = 2
			end
			break
		end
	end

	local remaining, total = { 0, 0 }, { 0, 0 }
	for _, unit in units do
		remaining[unit.side] += unit.hp
		total[unit.side] += unit.maxHp
	end
	local ratio = { remaining[1] / total[1], remaining[2] / total[2] }
	if winner == 0 then
		if ratio[1] ~= ratio[2] then
			winner = if ratio[1] > ratio[2] then 1 else 2
			reason = "hp"
		elseif damage[1] ~= damage[2] then
			winner = if damage[1] > damage[2] then 1 else 2
			reason = "damage"
		else
			winner = Rng.new(seed):int(1, 2)
			reason = "seed"
		end
	end
	table.insert(frames, snapshot(units))
	local roster = {}
	for _, unit in units do
		table.insert(roster, { side = unit.side, slot = unit.slot, family = unit.family })
	end
	return { winner = winner, ticks = ticks, reason = reason, hpRatio = ratio, damage = damage, events = events, frames = frames, units = roster }
end

return ArenaSim
