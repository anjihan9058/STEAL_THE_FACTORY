--!strict
-- UTC days, 28-day seasons and three monthly rankings of people only.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GrowthOps = require(script.Parent.Parent.Domain.GrowthOps)
local Balance = require(Shared.Balance)

local SeasonService = {}
SeasonService.__index = SeasonService

local BOARDS = { "wins", "unique", "arena" }
local CACHE_SEC = 300

function SeasonService.new(ctx: any)
	return setmetatable({
		ctx = ctx,
		scores = {} :: { [string]: { [number]: number } },
		cache = {} :: { [string]: { at: number, rows: { any } } },
		pausedWrites = false,
	}, SeasonService)
end

function SeasonService.monthKey(_self: any, utc: number): string
	local date = os.date("!*t", utc) :: any
	return string.format("%04d%02d", date.year, date.month)
end

function SeasonService.score(self: any, userId: number, board: string, amount: number)
	if self.ctx.env.private then
		return
	end
	local pending = self.scores[board] or {}
	self.scores[board] = pending
	pending[userId] = (pending[userId] or 0) + amount
end

-- Ranking writes are the first thing to stop when the request budget runs low.
function SeasonService.flush(self: any)
	if self.ctx.env.private or self.pausedWrites or self.ctx.store:budget() < 20 then
		return
	end
	local month = self:monthKey(self.ctx.clock.utc())
	for _, board in BOARDS do
		local pending = self.scores[board]
		if pending then
			self.scores[board] = nil
			for userId, amount in pending do
				task.spawn(function()
					local ok = self.ctx.boards:add(board .. "_" .. month, userId, amount, board == "unique")
					if not ok then
						self:score(userId, board, amount)
					end
				end)
			end
		end
	end
end

function SeasonService.list(self: any, board: string): { any }?
	if not table.find(BOARDS, board) then
		return nil
	end
	local utc = self.ctx.clock.utc()
	local key = board .. "_" .. self:monthKey(utc)
	local cached = self.cache[key]
	if cached and utc - cached.at < CACHE_SEC then
		return cached.rows
	end
	local rows = self.ctx.boards:top(key, 50)
	if rows then
		self.cache[key] = { at = utc, rows = rows }
		return rows
	end
	return if cached then cached.rows else {}
end

-- Runs on join and at least once a minute for everyone, so crossing midnight while playing also works.
function SeasonService.roll(self: any, session: any)
	if self.ctx.env.private then
		return
	end
	local before = session.profile.season.id .. ":" .. session.profile.season.dayKey .. ":" .. session.profile.season.weekKey
	local given = GrowthOps.rollSeason(session.profile, self.ctx.clock.utc())
	for _, id in GrowthOps.settleSeason(session.profile) do
		table.insert(given, id)
	end
	local season = session.profile.season
	if #given > 0 or before ~= season.id .. ":" .. season.dayKey .. ":" .. season.weekKey then
		self.ctx.sessions:touch(session)
	end
	for _, id in given do
		self.ctx.net:presentTo(session.userId, "seasonReward", { id = id })
	end
end

function SeasonService.noteUnique(self: any, session: any)
	if self.ctx.env.private then
		return
	end
	local count = Balance.uniqueCount(session.profile)
	if count ~= (session.profile.counters.reportedUnique or 0) then
		session.profile.counters.reportedUnique = count
		local pending = self.scores.unique or {}
		self.scores.unique = pending
		pending[session.userId] = count
	end
end

return SeasonService
