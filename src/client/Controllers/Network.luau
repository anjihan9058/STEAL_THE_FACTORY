--!strict
-- Sends intentions and keeps track of answers. A request keeps its id while it is retried, so the server never does
-- the same thing twice.

local HttpService = game:GetService("HttpService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local Network = {}
Network.__index = Network

local ANSWER_WAIT = 4
local MAX_TRIES = 3

type Pending = { payload: any, tries: number, sentAt: number, done: ((boolean, string?, any) -> ())?, op: string }

function Network.new(state: any, remotes: { [string]: any })
	local self = setmetatable({
		state = state,
		remotes = remotes,
		seq = 0,
		pending = {} :: { [string]: Pending },
		queue = {} :: { string },
		tokens = {} :: { [string]: { left: number, at: number } },
		prefix = string.sub((string.gsub(HttpService:GenerateGUID(false), "-", "")), 1, 12),
		serial = 0,
		askedAt = 0,
		onDropped = nil :: ((string) -> ())?,
	}, Network)
	remotes.RoundDelta.OnClientEvent:Connect(function(delta: any)
		state:applyRound(delta)
	end)
	remotes.PrivateDelta.OnClientEvent:Connect(function(delta: any)
		state:applyPrivate(delta)
	end)
	remotes.Presentation.OnClientEvent:Connect(function(message: any)
		state:applyPresentation(message)
	end)
	state:on("reply", function(reply: any)
		self:answered(reply)
	end)
	return self
end

-- Mirrors the server's allowance so a fast clicker is slowed here instead of being dropped there.
local function take(self: any, name: string): boolean
	local rate = (Config.Net.PerSecond :: { [string]: number })[name] or 4
	local full = rate * Config.Net.BurstSeconds * 0.9
	local now = os.clock()
	local bucket = self.tokens[name]
	if not bucket then
		bucket = { left = full, at = now }
		self.tokens[name] = bucket
	end
	bucket.left = math.min(full, bucket.left + (now - bucket.at) * rate * 0.95)
	bucket.at = now
	if bucket.left < 1 then
		return false
	end
	bucket.left -= 1
	return true
end

function Network.nextSeq(self: any): number
	self.seq += 1
	return self.seq
end

local function send(self: any, name: string, payload: any): boolean
	if not take(self, name) then
		return false
	end
	self.remotes[name]:FireServer(payload)
	return true
end

-- Contest input ------------------------------------------------------------------------------

function Network.capture(self: any, op: string, pad: number): boolean
	local round = self.state.round
	return send(self, "Capture", { op = op, roundId = if round then round.roundId else "", padId = pad, seq = self:nextSeq() })
end

function Network.attack(self: any, slot: string, aim: Vector3): boolean
	local round = self.state.round
	return send(self, "Attack", { slot = slot, aimUnit = aim, seq = self:nextSeq(), roundId = if round then round.roundId else "" })
end

function Network.interact(self: any, nodeId: string, action: string): boolean
	return send(self, "Interact", { nodeId = nodeId, action = action, seq = self:nextSeq() })
end

function Network.trade(self: any, op: string, fields: { [string]: any }?): boolean
	local payload: { [string]: any } = { op = op }
	for key, value in fields or {} do
		payload[key] = value
	end
	return send(self, "Trade", payload)
end

function Network.snapshot(self: any)
	local now = os.clock()
	if now - self.askedAt >= 2 then
		self.askedAt = now
		send(self, "Snapshot", { lastRev = 0 })
	end
end

-- Management requests ----------------------------------------------------------------------------

function Network.manage(self: any, op: string, fields: { [string]: any }?, done: ((boolean, string?, any) -> ())?): string
	self.serial += 1
	local id = self.prefix .. "-" .. self.serial
	local payload: { [string]: any } = { requestId = id, op = op }
	for key, value in fields or {} do
		payload[key] = value
	end
	self.pending[id] = { payload = payload, tries = 0, sentAt = 0, done = done, op = op }
	table.insert(self.queue, id)
	self:step()
	return id
end

function Network.waiting(self: any, op: string): boolean
	for _, entry in self.pending do
		if entry.op == op then
			return true
		end
	end
	return false
end

function Network.answered(self: any, reply: any)
	local entry = self.pending[reply.requestId]
	if not entry then
		return
	end
	self.pending[reply.requestId] = nil
	self.state:fire("answered", entry.op, reply.ok, reply.code)
	if entry.done then
		entry.done(reply.ok, reply.code, reply.data)
	end
end

-- Sends queued requests and repeats unanswered ones. Called every frame.
function Network.step(self: any)
	local now = os.clock()
	while #self.queue > 0 do
		local id = self.queue[1]
		local entry = self.pending[id]
		if entry then
			if not send(self, "Manage", entry.payload) then
				break
			end
			entry.tries += 1
			entry.sentAt = now
		end
		table.remove(self.queue, 1)
	end
	for id, entry in self.pending do
		if entry.sentAt > 0 and now - entry.sentAt > ANSWER_WAIT * entry.tries and not table.find(self.queue, id) then
			if entry.tries >= MAX_TRIES then
				self.pending[id] = nil
				local dropped = self.onDropped :: ((string) -> ())?
				if dropped then
					dropped(entry.op)
				end
				local done = entry.done :: ((boolean, string?, any) -> ())?
				if done then
					done(false, "no_answer", nil)
				end
			else
				table.insert(self.queue, id)
			end
		end
	end
	if not self.state.ready and now - self.askedAt > 5 then
		self:snapshot()
	end
end

-- Connects to the folder the server creates.
function Network.find(parent: Instance): { [string]: any }
	local folder = parent:WaitForChild(Remotes.Folder)
	local found: { [string]: any } = {}
	for _, list in { Remotes.ClientToServer, Remotes.ServerToClient } do
		for _, name in list do
			found[name] = folder:WaitForChild(name)
		end
	end
	return found
end

return Network
