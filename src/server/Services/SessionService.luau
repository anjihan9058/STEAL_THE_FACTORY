--!strict
-- Profile sessions: loading, atomic in-memory changes, save requests and release.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Types = require(Shared.Types)
local Table = require(Shared.Table)
local ProfileStore = require(script.Parent.Parent.Persistence.ProfileStore)
local GrowthOps = require(script.Parent.Parent.Domain.GrowthOps)

type Session = ProfileStore.Session

local SessionService = {}
SessionService.__index = SessionService

function SessionService.new(ctx: any)
	local store = ProfileStore.new({
		store = ctx.store,
		job = ctx.job,
		utc = ctx.clock.utc,
		uid = ctx.uid,
		jitter = function(): number
			return ctx.jitterRng:float()
		end,
		encode = ctx.encode,
	})
	local self = setmetatable({
		ctx = ctx,
		store = store,
		loading = {} :: { [number]: { cancelled: boolean } },
		closing = {} :: { [number]: boolean },
		ready = {} :: { [number]: Session },
	}, SessionService)
	store.onError = function(module: string, code: string, retry: number)
		ctx.analytics:saveError(module, retry, code)
	end
	store.onStatus = function(session: Session)
		ctx.net:presentTo(session.userId, "saveStatus", { status = session.status })
		if session.status == "lost" then
			-- Another server owns this record now, so this one must stop touching it.
			self.ready[session.userId] = nil
			ctx.platform:disconnect(session.userId, "Save.SessionMoved")
		end
	end
	return self
end

function SessionService.get(self: any, userId: number): Session?
	return self.ready[userId]
end

function SessionService.all(self: any): { [number]: Session }
	return self.ready
end

-- Loads in the background and calls back once with a session or a reason.
function SessionService.open(self: any, userId: number, done: (Session?, string?) -> ())
	local ticket = { cancelled = false }
	self.loading[userId] = ticket
	task.spawn(function()
		-- A quick return to the same server waits for the earlier release to finish.
		while self.closing[userId] and not ticket.cancelled do
			task.wait(0.1)
		end
		local session, reason = self.store:load(userId, function(): boolean
			return ticket.cancelled
		end)
		if self.loading[userId] == ticket then
			self.loading[userId] = nil
		end
		if ticket.cancelled then
			if session then
				self.store:release(session)
			end
			return
		end
		if session then
			self.ready[userId] = session
		end
		done(session, reason)
	end)
end

function SessionService.close(self: any, userId: number): boolean
	local ticket = self.loading[userId]
	if ticket then
		ticket.cancelled = true
		self.loading[userId] = nil
	end
	local session: Session? = self.ready[userId]
	if not session then
		return true
	end
	self.ready[userId] = nil
	self.closing[userId] = true
	local ok = self.store:release(session)
	self.closing[userId] = nil
	return ok
end

-- Runs one change against a private copy and swaps it in only when the change succeeds.
-- `system` marks server-owned grants, which still land while player actions are paused.
function SessionService.transact(
	self: any,
	session: Session,
	change: (Types.Profile) -> (boolean, string?, any),
	system: boolean?
): (boolean, string?, any)
	if session.status == "released" or session.status == "lost" then
		return false, "session_closed", nil
	end
	if not system then
		if session.status ~= "ready" then
			return false, "saving_paused", nil
		end
		if self.ctx.flags:get("EconomyReadOnly") then
			return false, "read_only", nil
		end
	end
	self.ctx.economy:settle(session)
	local draft = Table.deepCopy(session.profile)
	local ok, code, data = change(draft)
	if not ok then
		return false, code, nil
	end
	draft.revision += 1
	Table.assign(session.profile :: any, draft :: any)
	self.ctx.economy:refresh(session)
	self.ctx.inventory:changed(session.userId)
	return true, nil, data
end

-- For direct field edits that do not affect income.
function SessionService.touch(self: any, session: Session)
	session.profile.revision += 1
	self.ctx.inventory:changed(session.userId)
end

function SessionService.saveNow(self: any, session: Session): boolean
	return self.store:saveNow(session)
end

function SessionService.saveSoon(self: any, session: Session)
	task.spawn(function()
		self.store:saveNow(session)
	end)
end

function SessionService.tick(self: any)
	self.store:tick()
end

-- Season progress with the granted cosmetics announced.
function SessionService.progress(self: any, userId: number, scope: "daily" | "weekly", goal: string, amount: number, kind: string?)
	local session = self:get(userId)
	if not session or self.ctx.env.private then
		return
	end
	local given = GrowthOps.progress(session.profile, self.ctx.clock.utc(), scope, goal, amount, kind)
	self:touch(session)
	for _, id in given do
		self.ctx.net:presentTo(userId, "seasonReward", { id = id })
	end
end

return SessionService
