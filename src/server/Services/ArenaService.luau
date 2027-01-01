--!strict
-- Automatic battle tournaments. Only the log is computed here; clients draw it themselves.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local ArenaSim = require(Shared.ArenaSim)
local GrowthOps = require(script.Parent.Parent.Domain.GrowthOps)
local ItemOps = require(script.Parent.Parent.Domain.ItemOps)

local A = Config.Arena

type Entrant = { userId: number, name: string, seat: number, cards: { string }, bot: boolean }
type Match = { round: number, left: Entrant, right: Entrant, winner: number, battle: ArenaSim.Battle, seed: number }

local ArenaService = {}
ArenaService.__index = ArenaService

function ArenaService.new(ctx: any)
	return setmetatable({
		ctx = ctx,
		joined = {} :: { [number]: boolean },
		last = nil :: { id: number, matches: { Match }, champion: Entrant }?,
		tournamentNo = 0,
	}, ArenaService)
end

function ArenaService.setLoadout(self: any, userId: number, cards: { string }): (boolean, string?)
	local session = self.ctx.sessions:get(userId)
	if not session then
		return false, "session_closed"
	end
	local ok, reason = ArenaSim.validate(cards, ItemOps.owned(session.profile))
	if not ok then
		return false, reason
	end
	return self.ctx.sessions:transact(session, function(profile: any): (boolean, string?)
		profile.arena = table.clone(cards)
		return true, nil
	end)
end

function ArenaService.join(self: any, userId: number): (boolean, string?)
	local session = self.ctx.sessions:get(userId)
	if not session then
		return false, "session_closed"
	end
	local cards = if #session.profile.arena > 0 then session.profile.arena else A.Training
	local ok, reason = ArenaSim.validate(cards, ItemOps.owned(session.profile))
	if not ok then
		return false, reason
	end
	self.joined[userId] = true
	return true, nil
end

function ArenaService.leave(self: any, userId: number)
	self.joined[userId] = nil
end

-- Loadouts are read at this moment. Later inventory changes do not reach a running tournament.
local function entrants(self: any): { Entrant }
	local list: { Entrant } = {}
	for userId in self.joined do
		local session = self.ctx.sessions:get(userId)
		local seat = self.ctx.plots:seatOf(userId)
		if session and seat and #list < A.MaxEntrants then
			local cards = if #session.profile.arena > 0 then table.clone(session.profile.arena) else table.clone(A.Training)
			if not ArenaSim.validate(cards, ItemOps.owned(session.profile)) then
				cards = table.clone(A.Training)
			end
			table.insert(list, { userId = userId, name = self.ctx.actors[seat.actorId].name, seat = seat.index, cards = cards, bot = false })
		end
	end
	table.sort(list, function(a: Entrant, b: Entrant): boolean
		return a.seat < b.seat
	end)
	return list
end

function ArenaService.bracket(_self: any, people: { Entrant }, rng: any): ({ Match }, Entrant, { [number]: string })
	local field: { Entrant } = table.clone(people)
	local names = Config.Bots.Names
	while #field < A.MaxEntrants do
		table.insert(field, { userId = 0, name = names[(A.MaxEntrants - #field - 1) % #names + 1], seat = 0, cards = table.clone(A.Training), bot = true })
	end
	rng:shuffle(field)
	local matches: { Match } = {}
	local placing: { [number]: string } = {}
	local round = 1
	while #field > 1 do
		local advancing: { Entrant } = {}
		for index = 1, #field, 2 do
			local left, right = field[index], field[index + 1]
			local seed = rng:int(1, 2 ^ 31 - 1)
			local battle = ArenaSim.fight(left.cards, right.cards, seed)
			table.insert(matches, { round = round, left = left, right = right, winner = battle.winner, battle = battle, seed = seed })
			local winner, loser = left, right
			if battle.winner == 2 then
				winner, loser = right, left
			end
			if loser.userId ~= 0 then
				placing[loser.userId] = if #field == 2 then "runnerUp" elseif #field == 4 then "semi" else "other"
			end
			table.insert(advancing, winner)
		end
		field = advancing
		round += 1
	end
	if field[1].userId ~= 0 then
		placing[field[1].userId] = "champion"
	end
	return matches, field[1], placing
end

function ArenaService.run(self: any)
	local people = entrants(self)
	self.joined = {}
	if #people == 0 then
		return
	end
	self.tournamentNo += 1
	local id = self.tournamentNo
	local matches, champion, placing = self:bracket(people, self.ctx.rng:fork(7_919 + id))
	self.last = { id = id, matches = matches, champion = champion }
	local day = GrowthOps.dayKey(self.ctx.clock.utc())
	for _, person in people do
		local session = self.ctx.sessions:get(person.userId)
		if session then
			local place = placing[person.userId] or "other"
			local humanWins = 0
			for _, match in matches do
				local winner = if match.winner == 1 then match.left else match.right
				local loser = if match.winner == 1 then match.right else match.left
				if winner.userId == person.userId and not loser.bot then
					humanWins += 1
				end
			end
			local amount = (A.RewardDust :: { [string]: number })[place]
			local paid = false
			self.ctx.sessions:transact(session, function(profile: any): (boolean, string?)
				paid = GrowthOps.useWindow(profile, "arenaRewards", day, 1, A.RewardsPerDay) == 1
				profile.counters.arenaHumanWins = (profile.counters.arenaHumanWins or 0) + humanWins
				return true, nil
			end, true)
			if paid then
				local given = self.ctx.rewards:grantOnce(
					person.userId,
					string.format("%s/arena%d/%d", self.ctx.job, id, person.userId),
					{ kind = "dust", amount = amount },
					"arena"
				)
				if given then
					self.ctx.net:presentTo(person.userId, "gained", { rewards = given })
				end
			end
			if humanWins > 0 then
				self.ctx.season:score(person.userId, "arena", humanWins)
			end
			self.ctx.sessions:progress(person.userId, "weekly", "arena", 1)
			self.ctx.net:presentTo(person.userId, "arenaResult", { id = id, place = place, dust = if paid then amount else 0 })
		end
	end
	self.ctx.net:present("arenaReady", self:summary())
end

function ArenaService.summary(self: any): { [string]: any }?
	if not self.last then
		return nil
	end
	local rows = {}
	for index, match in self.last.matches do
		table.insert(rows, {
			index = index,
			round = match.round,
			left = match.left.name,
			right = match.right.name,
			leftSeat = match.left.seat,
			rightSeat = match.right.seat,
			winner = match.winner,
			reason = match.battle.reason,
			seconds = match.battle.ticks * A.TickMs / 1_000,
		})
	end
	return { id = self.last.id, champion = self.last.champion.name, championSeat = self.last.champion.seat, matches = rows }
end

-- One full battle log, sent only to the person who opens it.
function ArenaService.watch(self: any, userId: number, index: number?): (boolean, string?)
	local match: Match? = if self.last and index then self.last.matches[index] else nil
	if not match then
		return false, "no_match"
	end
	local events = {}
	for _, event in match.battle.events do
		if event.kind == "hit" then
			table.insert(events, { event.t, event.from, event.to, event.amount })
		end
	end
	self.ctx.net:presentTo(userId, "arenaLog", {
		left = match.left.name,
		right = match.right.name,
		leftSeat = match.left.seat,
		rightSeat = match.right.seat,
		winner = match.winner,
		units = match.battle.units,
		frames = match.battle.frames,
		events = events,
		frameMs = A.FrameTicks * A.TickMs,
	})
	return true, nil
end

return ArenaService
