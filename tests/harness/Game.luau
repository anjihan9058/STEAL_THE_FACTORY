-- A complete server running in memory: real kernel, mock platform, mock network, virtual people.
local Runtime = require("./Runtime")

local Game = {}
Game.__index = Game

local STEP = 0.05

function Game.new(options)
	options = options or {}
	local rt = options.runtime or Runtime.new({ utc = options.utc, strict = options.strict })
	local self = setmetatable({
		rt = rt,
		people = {},
		messages = {},
		keepMessages = options.keepMessages ~= false,
		world = { bots = {}, plots = {}, turns = {}, hidden = {} },
		events = {},
		disconnected = {},
		onSend = nil,
	}, Game)
	local MemoryStore = rt:server("Persistence/MemoryStore")
	local MemoryBoards = rt:server("Adapters/MemoryBoards")
	local MockCommerce = rt:server("Adapters/MockCommerce")
	self.BotBody = rt:server("Actors/BotBody")
	self.Actor = rt:server("Actors/Actor")
	self.Config = rt:shared("Config")
	self.Layout = rt:shared("WorldLayout")
	self.Knock = rt:shared("Knock")
	self.store = options.store or MemoryStore.new()
	self.ops = options.ops or MemoryStore.new()
	self.boards = options.boards or MemoryBoards.new()
	self.commerce = options.commerce or MockCommerce.new("dev")
	local serial = 0
	local job = options.job or "test-job"
	self.policy = {}
	local platform = {}
	function platform.spawn() end
	function platform.position(_, userId)
		local person = self.people[userId]
		if not person then
			return nil
		end
		return person.pos.X, person.pos.Y, person.pos.Z
	end
	function platform.teleport(_, userId, x, y, z, lookX, lookZ)
		local person = self.people[userId]
		if person then
			person.pos = rt.env.Vector3.new(x, y, z)
			person.teleports += 1
			person.body.kx, person.body.kz, person.body.vy = 0, 0, 0
			self.BotBody.stop(person.body)
			local _ = lookX, lookZ
		end
	end
	function platform.setMobility(_, userId, factor)
		local person = self.people[userId]
		if person then
			person.body.factor = factor
		end
	end
	function platform.disconnect(_, userId, key)
		self.disconnected[userId] = key
	end
	function platform.tradePolicy(_, userId)
		if self.policy[userId] == nil then
			return true
		end
		return self.policy[userId]
	end
	local world = {}
	function world.publishPlot(_, seat, display)
		self.world.plots[seat] = display
	end
	function world.spawnBot(_, actor)
		self.world.bots[actor.actorId] = true
	end
	function world.removeBot(_, actor)
		self.world.bots[actor.actorId] = nil
	end
	function world.syncBots() end
	function world.setVisible(_, actor, visible)
		self.world.hidden[actor.actorId] = not visible
	end
	function world.placeNodes(_, turn)
		table.insert(self.world.turns, turn)
	end
	local net = {}
	function net.send(_, userId, name, payload)
		self:deliver(userId, name, payload)
	end
	local analytics = {}
	function analytics.record(_, userId, name, fields)
		table.insert(self.events, { kind = "event", userId = userId, name = name, fields = fields })
	end
	function analytics.funnel(_, userId, index, step)
		table.insert(self.events, { kind = "funnel", userId = userId, index = index, name = step })
	end
	function analytics.economy(_, userId, flow, currency, amount, category, balance)
		table.insert(self.events, { kind = "economy", userId = userId, flow = flow, currency = currency, amount = amount, category = category, balance = balance })
	end
	local Kernel = rt:server("Kernel")
	self.kernel = Kernel.new({
		env = {
			name = options.env or "dev",
			private = options.private == true,
			testTools = if options.testTools == nil then true else options.testTools,
			language = options.language or "ko",
			skuOverride = if options.noSkus then nil else MockCommerce.ids(),
		},
		job = job,
		seed = options.seed or 5108,
		clock = {
			now = function()
				return rt:now()
			end,
			utc = function()
				return rt:utc()
			end,
		},
		store = self.store,
		opsStore = self.ops,
		boards = self.boards,
		platform = platform,
		world = world,
		net = net,
		commerce = self.commerce,
		analytics = analytics,
		encode = options.encode or Runtime.encode,
		uid = function()
			serial += 1
			return job .. "-" .. serial
		end,
	})
	self.ctx = self.kernel.ctx
	self.commerce.onPass = function(userId, passId)
		self.ctx.commerce:passPromptFinished(userId, passId, true)
	end
	self.commerce.onReceipt = function(receipt)
		return self.ctx.commerce:processReceipt(receipt)
	end
	self.kernel:start()
	return self
end

function Game:deliver(userId, name, payload)
	if name == "Presentation" and (payload.effectId == "force" or payload.effectId == "float") then
		local person = self.people[userId]
		if person then
			local a = payload.anchors
			if payload.effectId == "force" then
				person.body.kx += a.x
				person.body.kz += a.z
				if a.up > 0 then
					person.body.vy = math.max(person.body.vy, a.up)
				end
			else
				person.body.floatUntil = self.rt:now() + a.ms
				person.body.floatHeight = a.height
			end
		end
	end
	if self.onSend then
		self.onSend(userId, name, payload)
	end
	if self.keepMessages and name ~= "RoundDelta" then
		table.insert(self.messages, { userId = userId, name = name, payload = payload, at = self.rt:now() })
	elseif name == "RoundDelta" then
		self.round = payload
	end
end

function Game:join(userId, name)
	local V = self.rt.env.Vector3
	self.people[userId] = {
		userId = userId,
		name = name or ("P" .. userId),
		pos = V.new(0, 0, 200),
		lastPos = V.new(0, 0, 200),
		facing = V.new(0, 0, 1),
		alive = true,
		speed = 0,
		body = self.BotBody.new(),
		seq = 0,
		teleports = 0,
		requests = 0,
	}
	self.kernel:playerAdded(userId, name or ("P" .. userId))
	return self.people[userId]
end

function Game:leave(userId)
	local result
	self.rt.task.spawn(function()
		result = self.kernel:playerRemoving(userId)
	end)
	self.people[userId] = nil
	return result
end

function Game:actor(userId)
	return self.ctx.actors[self.Actor.humanId(userId)]
end

function Game:profile(userId)
	local session = self.ctx.sessions:get(userId)
	return session and session.profile
end

function Game:session(userId)
	return self.ctx.sessions:get(userId)
end

function Game:send(userId, name, payload)
	self.kernel:message(userId, name, payload)
end

function Game:nextSeq(userId)
	local person = self.people[userId]
	person.seq += 1
	return person.seq
end

function Game:capture(userId, op, pad)
	self:send(userId, "Capture", { op = op, roundId = self.ctx.round:roundId(), padId = pad or 1, seq = self:nextSeq(userId) })
end

function Game:attack(userId, slot, dx, dz, dy)
	local aim = self.rt.env.Vector3.new(dx, dy or 0, dz).Unit
	self:send(userId, "Attack", { slot = slot, aimUnit = aim, seq = self:nextSeq(userId), roundId = self.ctx.round:roundId() })
end

function Game:interact(userId, node, action)
	self:send(userId, "Interact", { nodeId = node, action = action, seq = self:nextSeq(userId) })
end

-- Sends a management request and returns its answer, advancing time while it is pending.
function Game:manage(userId, op, fields)
	local person = self.people[userId]
	person.requests += 1
	local id = "r" .. userId .. "-" .. person.requests
	local payload = table.clone(fields or {})
	payload.requestId = payload.requestId or id
	payload.op = op
	local answer
	local previous = self.onSend
	self.onSend = function(to, name, body)
		if previous then
			previous(to, name, body)
		end
		if to == userId and name == "PrivateDelta" and body.reply and body.reply.requestId == payload.requestId then
			answer = body.reply
		end
	end
	self:send(userId, "Manage", payload)
	local waited = 0
	while answer == nil and waited < 60 do
		self:run(0.25)
		waited += 0.25
	end
	self.onSend = previous
	-- Keeps test requests under the public rate limit.
	self:run(0.3)
	return answer or { ok = false, code = "no_answer" }
end

function Game:trade(userId, fields)
	self:send(userId, "Trade", fields)
end

-- Places a person without walking; the movement ledger is told, like any server teleport.
function Game:put(userId, x, z, y)
	local actor = self:actor(userId)
	self.ctx.bodies:teleport(actor, x, y or 0, z, 0, -1)
end

function Game:walk(userId, x, z)
	local person = self.people[userId]
	self.BotBody.goTo(person, person.body, x, z)
end

function Game:stand(userId)
	self.BotBody.stop(self.people[userId].body)
end

function Game:tick()
	self.rt:advance(STEP)
	local now = self.rt:now()
	for userId, person in self.people do
		local actor = self.ctx.actors[self.Actor.humanId(userId)]
		person.alive = actor ~= nil and actor.alive
		if actor and actor.ready then
			self.BotBody.step(person, person.body, now, STEP * 1000)
		end
	end
	if self.think then
		self.think(now)
	end
	self.kernel:step()
end

function Game:run(seconds, each)
	local steps = math.floor(seconds / STEP + 0.5)
	for _ = 1, steps do
		self:tick()
		if each then
			each()
		end
	end
end

function Game:runUntil(condition, limit)
	local waited = 0
	while not condition() do
		self:tick()
		waited += STEP
		if waited > (limit or 120) then
			return false
		end
	end
	return true
end

function Game:state()
	return self.ctx.round.state
end

function Game:untilState(state, limit)
	return self:runUntil(function()
		return self:state() == state
	end, limit)
end

-- Ends whatever phase is running so a test can start from a clean Preview.
function Game:count(effectId, filter)
	local total = 0
	for _, message in self.messages do
		if message.name == "Presentation" and message.payload.effectId == effectId and (not filter or filter(message.payload.anchors, message)) then
			total += 1
		end
	end
	return total
end

function Game:last(effectId)
	for index = #self.messages, 1, -1 do
		local message = self.messages[index]
		if message.name == "Presentation" and message.payload.effectId == effectId then
			return message.payload.anchors, message
		end
	end
	return nil
end

return Game
