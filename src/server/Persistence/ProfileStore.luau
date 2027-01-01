--!strict
-- Leased profile sessions with one serial save queue per player.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Types = require(Shared.Types)
local Config = require(Shared.Config)
local Table = require(Shared.Table)
local ProfileSchema = require(script.Parent.ProfileSchema)
local MemoryStore = require(script.Parent.MemoryStore)

local S = Config.Save

export type Session = {
	userId: number,
	profile: Types.Profile,
	epoch: number,
	status: "ready" | "frozen" | "released" | "lost",
	savedRevision: number,
	lastSaveUtc: number,
	lastLeaseUtc: number,
	nextAutosaveUtc: number,
	busy: boolean,
	waiters: { { revision: number, resume: (boolean) -> () } },
	isNew: boolean,
	failures: number,
	size: number,
}

export type LoadFailure = "leased" | "store_error" | "corrupt" | "newer_schema" | "cancelled"

export type ProfileStore = {
	load: (self: ProfileStore, userId: number, cancelled: (() -> boolean)?) -> (Session?, string?),
	tryLoad: (self: ProfileStore, userId: number) -> (Session?, string?),
	markDirty: (self: ProfileStore, session: Session) -> (),
	saveNow: (self: ProfileStore, session: Session) -> boolean,
	release: (self: ProfileStore, session: Session) -> boolean,
	tick: (self: ProfileStore) -> (),
	sessions: { [number]: Session },
	onError: ((module: string, code: string, retry: number) -> ())?,
	onStatus: ((session: Session) -> ())?,
}

export type Deps = {
	store: MemoryStore.Store,
	job: string,
	utc: () -> number,
	uid: () -> string,
	jitter: () -> number, -- 0..1
	encode: ((any) -> string)?,
}

local ProfileStore = {}
ProfileStore.__index = ProfileStore

local function keyFor(userId: number): string
	return "u:" .. string.format("%d", userId)
end
ProfileStore.keyFor = keyFor

function ProfileStore.new(deps: Deps): ProfileStore
	return setmetatable({ deps = deps, sessions = {}, onError = nil, onStatus = nil }, ProfileStore) :: any
end

local function report(self: any, code: string, retry: number)
	local handler: ((string, string, number) -> ())? = self.onError
	if handler then
		handler("profile", code, retry)
	end
end

local function setStatus(self: any, session: Session, status: any)
	if session.status ~= status then
		session.status = status
		local handler: ((Session) -> ())? = self.onStatus
		if handler then
			handler(session)
		end
	end
end

-- One attempt. Anything unexpected leaves the stored record exactly as it was.
function ProfileStore.tryLoad(self: any, userId: number): (Session?, string?)
	local deps: Deps = self.deps
	local utc = deps.utc()
	local fresh = ProfileSchema.fresh(userId, utc, deps.uid)
	local reason: string? = nil
	local created = false
	local ok, stored = deps.store:update(keyFor(userId), function(raw: any): any
		reason = nil
		created = false
		local profile: any
		if raw == nil then
			profile = Table.deepCopy(fresh)
			created = true
		else
			local lease = if type(raw) == "table" then raw.lease else nil
			if type(lease) == "table" and lease.job ~= deps.job and lease.untilUtc > utc then
				reason = "leased"
				return nil
			end
			local migrated, problem = ProfileSchema.migrate(raw)
			if not migrated then
				reason = problem
				return nil
			end
			profile = migrated
		end
		local epoch = if type(profile.lease) == "table" then profile.lease.epoch else (profile.counters.leaseEpoch or 0)
		profile.lease = { job = deps.job, epoch = epoch + 1, untilUtc = utc + S.LeaseSec }
		profile.counters.leaseEpoch = epoch + 1
		return profile
	end)
	if not ok then
		report(self, "load_failed", 0)
		return nil, "store_error"
	end
	if reason then
		if reason ~= "leased" then
			report(self, reason, 0)
		end
		return nil, reason
	end
	if type(stored) ~= "table" or type(stored.lease) ~= "table" then
		return nil, "store_error"
	end
	local session: Session = {
		userId = userId,
		profile = stored,
		epoch = stored.lease.epoch,
		status = "ready",
		savedRevision = stored.revision,
		lastSaveUtc = utc,
		lastLeaseUtc = utc,
		nextAutosaveUtc = utc + S.AutosaveMinSec + deps.jitter() * (S.AutosaveMaxSec - S.AutosaveMinSec),
		busy = false,
		waiters = {},
		isNew = created,
		failures = 0,
		size = 0,
	}
	self.sessions[userId] = session
	return session, nil
end

function ProfileStore.load(self: any, userId: number, cancelled: (() -> boolean)?): (Session?, string?)
	local attempt = 0
	while true do
		if cancelled and cancelled() then
			return nil, "cancelled"
		end
		local session, reason = self:tryLoad(userId)
		if session then
			if cancelled and cancelled() then
				self:release(session)
				return nil, "cancelled"
			end
			return session, nil
		end
		if reason ~= "leased" and reason ~= "store_error" then
			return nil, reason -- needs a person; never loops into an overwrite
		end
		attempt += 1
		task.wait(math.min(S.LoadRetrySec, attempt) + self.deps.jitter())
	end
end

function ProfileStore.markDirty(_self: any, session: Session)
	session.profile.revision += 1
end

-- Writes one snapshot if, and only if, this server still holds the lease.
local function write(self: any, session: Session, final: boolean): (boolean, boolean)
	local deps: Deps = self.deps
	local utc = deps.utc()
	local snapshot: any = Table.deepCopy(session.profile)
	snapshot.lease = if final then nil else { job = deps.job, epoch = session.epoch, untilUtc = utc + S.LeaseSec }
	if deps.encode then
		session.size = #deps.encode(snapshot)
		if session.size > S.SoftSizeBytes then
			report(self, "profile_large", 0)
		end
	end
	local verdict = "ok"
	local ok = deps.store:update(keyFor(session.userId), function(raw: any): any
		verdict = "ok"
		local lease = if type(raw) == "table" then raw.lease else nil
		if type(lease) ~= "table" then
			-- A final save that reported failure may already have landed.
			if final and type(raw) == "table" and raw.revision == snapshot.revision then
				return raw
			end
			verdict = "lost"
			return nil
		end
		if lease.job ~= deps.job or lease.epoch ~= session.epoch then
			verdict = "lost"
			return nil
		end
		return snapshot
	end)
	if verdict == "lost" then
		setStatus(self, session, "lost")
		report(self, "lease_lost", 0)
		return false, true
	end
	if ok then
		session.savedRevision = math.max(session.savedRevision, snapshot.revision)
		session.lastSaveUtc = utc
		session.lastLeaseUtc = utc
		session.failures = 0
		if session.status == "frozen" then
			setStatus(self, session, "ready")
		end
	end
	return ok, false
end

local function settleWaiters(session: Session, success: boolean)
	local keep = {}
	for _, waiter in session.waiters do
		if success and waiter.revision > session.savedRevision then
			table.insert(keep, waiter)
		else
			task.spawn(waiter.resume, success)
		end
	end
	session.waiters = keep
end

local function pump(self: any, session: Session)
	if session.busy then
		return
	end
	session.busy = true
	task.spawn(function()
		while #session.waiters > 0 and session.status ~= "released" do
			local done = false
			for attempt = 0, #S.RetryDelaysSec do
				if attempt > 0 then
					task.wait(S.RetryDelaysSec[attempt] + self.deps.jitter())
				end
				local ok, lost = write(self, session, false)
				if ok then
					done = true
					break
				end
				if lost then
					break
				end
				session.failures += 1
				report(self, "save_failed", attempt)
				if self.deps.utc() - session.lastLeaseUtc >= S.FreezeAfterSec then
					setStatus(self, session, "frozen")
				end
			end
			settleWaiters(session, done)
			if not done then
				break
			end
		end
		session.busy = false
		if #session.waiters > 0 and session.status ~= "released" and session.status ~= "lost" then
			pump(self, session)
		end
	end)
end

-- Yields until a save covering the current revision is confirmed or finally fails.
function ProfileStore.saveNow(self: any, session: Session): boolean
	if session.status == "released" or session.status == "lost" then
		return false
	end
	local thread = coroutine.running()
	local finished, outcome = false, false
	local waiting = false
	table.insert(session.waiters, {
		revision = session.profile.revision,
		resume = function(success: boolean)
			finished = true
			outcome = success
			if waiting then
				task.spawn(thread)
			end
		end,
	})
	pump(self, session)
	if not finished then
		waiting = true
		coroutine.yield()
	end
	return outcome
end

function ProfileStore.release(self: any, session: Session): boolean
	if session.status == "released" then
		return true
	end
	while session.busy do
		task.wait(0.05)
	end
	if session.status == "lost" then
		self.sessions[session.userId] = nil
		return false
	end
	local ok = false
	for attempt = 0, #S.RetryDelaysSec do
		if attempt > 0 then
			task.wait(S.RetryDelaysSec[attempt])
		end
		local success, lost = write(self, session, true)
		ok = success
		if success or lost then
			break
		end
		report(self, "release_failed", attempt)
	end
	session.status = "released"
	settleWaiters(session, ok)
	if self.sessions[session.userId] == session then
		self.sessions[session.userId] = nil
	end
	return ok
end

-- Called about once a second: autosaves, lease renewal and freezing.
function ProfileStore.tick(self: any)
	local utc = self.deps.utc()
	for _, session in self.sessions do
		if session.status == "ready" or session.status == "frozen" then
			local dirty = session.profile.revision > session.savedRevision
			local autosave = dirty and utc >= session.nextAutosaveUtc
			local renew = utc - session.lastLeaseUtc >= S.LeaseRenewSec
			if (autosave or renew) and not session.busy and #session.waiters == 0 then
				session.nextAutosaveUtc = utc + S.AutosaveMinSec + self.deps.jitter() * (S.AutosaveMaxSec - S.AutosaveMinSec)
				table.insert(session.waiters, { revision = session.profile.revision, resume = function() end })
				pump(self, session)
			end
			if utc - session.lastLeaseUtc >= S.FreezeAfterSec then
				setStatus(self, session, "frozen")
			end
		end
	end
end

return ProfileStore
