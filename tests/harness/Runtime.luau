-- Loads the real source tree outside Roblox: virtual time, a module tree that mirrors default.project.json,
-- and lightweight stand-ins for the engine globals that server logic touches.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local process = require("@lune/process")

local Runtime = {}
Runtime.__index = Runtime

-- Virtual scheduler ------------------------------------------------------------
local function makeTask(rt)
	local task = {}
	local function resume(thread, ...)
		local ok, message = coroutine.resume(thread, ...)
		if not ok then
			local trace = debug.traceback(thread, tostring(message))
			table.insert(rt.errors, trace)
			if rt.strict then
				error("thread failed: " .. trace, 0)
			end
		end
	end
	rt.resume = resume
	function task.spawn(f, ...)
		local thread = if type(f) == "thread" then f else coroutine.create(f)
		resume(thread, ...)
		return thread
	end
	function task.defer(f, ...)
		local thread = if type(f) == "thread" then f else coroutine.create(f)
		table.insert(rt.queue, { at = rt.time, thread = thread, args = table.pack(...), n = rt:serial() })
		return thread
	end
	function task.delay(seconds, f, ...)
		local thread = if type(f) == "thread" then f else coroutine.create(f)
		table.insert(rt.queue, { at = rt.time + (seconds or 0), thread = thread, args = table.pack(...), n = rt:serial() })
		return thread
	end
	function task.wait(seconds)
		local start = rt.time
		local thread = coroutine.running()
		table.insert(rt.queue, { at = rt.time + math.max(seconds or 0, 1 / 60), thread = thread, args = table.pack(), n = rt:serial() })
		coroutine.yield()
		return rt.time - start
	end
	function task.cancel(thread)
		for index = #rt.queue, 1, -1 do
			if rt.queue[index].thread == thread then
				table.remove(rt.queue, index)
			end
		end
		pcall(coroutine.close, thread)
	end
	return task
end

function Runtime.new(options)
	options = options or {}
	local rt = setmetatable({
		time = 0,
		queue = {},
		errors = {},
		warnings = {},
		strict = if options.strict == nil then true else options.strict,
		count = 0,
		modules = {},
		utcBase = options.utc or 1_800_000_000,
		utcShift = 0,
	}, Runtime)
	rt.task = makeTask(rt)
	rt.tree = rt:buildTree()
	return rt
end

function Runtime:serial()
	self.count += 1
	return self.count
end

-- Runs every queued thread due before the new time, in order.
function Runtime:advance(seconds)
	local target = self.time + seconds
	while true do
		local best, bestIndex = nil, 0
		for index, job in self.queue do
			if job.at <= target + 1e-9 and (best == nil or job.at < best.at or (job.at == best.at and job.n < best.n)) then
				best = job
				bestIndex = index
			end
		end
		if not best then
			break
		end
		table.remove(self.queue, bestIndex)
		self.time = math.max(self.time, best.at)
		self.resume(best.thread, table.unpack(best.args, 1, best.args.n))
	end
	self.time = target
end

function Runtime:now()
	return math.floor(self.time * 1000 + 0.5)
end

function Runtime:utc()
	return self.utcBase + math.floor(self.time) + self.utcShift
end

-- Module tree -------------------------------------------------------------------
-- Files are read while the tree is mounted: lune's file calls yield, which must not happen inside virtual threads.
local sources = {}
function Runtime.source(path)
	local text = sources[path]
	if not text then
		text = fs.readFile(path)
		sources[path] = text
	end
	return text
end

local Node = {}
local function makeNode(name, parent)
	return setmetatable({ __name = name, __children = {}, __parent = parent }, Node)
end
Node.__index = function(self, key)
	if key == "Parent" then
		return rawget(self, "__parent")
	elseif key == "Name" then
		return rawget(self, "__name")
	elseif key == "WaitForChild" or key == "FindFirstChild" then
		return function(_, child)
			return rawget(self, "__children")[child]
		end
	end
	local child = rawget(self, "__children")[key]
	if child == nil then
		error("no child named " .. tostring(key) .. " in " .. rawget(self, "__name"), 2)
	end
	return child
end

local function mount(node, path)
	for _, entry in fs.readDir(path) do
		local full = path .. "/" .. entry
		if fs.isDir(full) then
			local child = makeNode(entry, node)
			node.__children[entry] = child
			mount(child, full)
			if fs.isFile(full .. "/init.luau") then
				rawset(child, "__path", full .. "/init.luau")
				Runtime.source(full .. "/init.luau")
			end
		else
			local name = string.match(entry, "^(.-)%.server%.luau$") or string.match(entry, "^(.-)%.client%.luau$") or string.match(entry, "^(.-)%.luau$")
			if name and name ~= "init" then
				local child = makeNode(name, node)
				rawset(child, "__path", full)
				Runtime.source(full)
				node.__children[name] = child
			end
		end
	end
end

function Runtime:buildTree()
	local root = makeNode("game", nil)
	local function service(name)
		local node = makeNode(name, root)
		root.__children[name] = node
		return node
	end
	local replicated = service("ReplicatedStorage")
	replicated.__children.Shared = makeNode("Shared", replicated)
	mount(replicated.__children.Shared, "src/shared")
	replicated.__children.Prefabs = makeNode("Prefabs", replicated)
	mount(replicated.__children.Prefabs, "src/assets")
	local server = service("ServerScriptService")
	server.__children.STFServer = makeNode("STFServer", server)
	mount(server.__children.STFServer, "src/server")
	return root
end

-- Client modules, mounted on request because only the full play session needs them.
function Runtime:clientTree()
	local node = makeNode("STFClient", nil)
	mount(node, "src/client")
	return node
end

function Runtime:globals()
	if self.env then
		return self.env
	end
	local rt = self
	local env = {
		task = self.task,
		Vector3 = roblox.Vector3,
		CFrame = roblox.CFrame,
		Color3 = roblox.Color3,
		UDim2 = roblox.UDim2,
		UDim = roblox.UDim,
		Vector2 = roblox.Vector2,
		Enum = roblox.Enum,
		typeof = function(value)
			local kind = typeof(value)
			return kind
		end,
		warn = function(...)
			local parts = {}
			for index = 1, select("#", ...) do
				table.insert(parts, tostring((select(index, ...))))
			end
			table.insert(rt.warnings, table.concat(parts, " "))
		end,
		print = print,
	}
	env.game = {
		GetService = function(_, name)
			return rt.tree.__children[name] or error("service not provided in logic tests: " .. name)
		end,
	}
	self.env = env
	return env
end

function Runtime:require(node)
	local path = rawget(node, "__path")
	assert(path, "not a module: " .. tostring(rawget(node, "__name")))
	local cached = self.modules[path]
	if cached then
		return cached.value
	end
	local env = table.clone(self:globals())
	env.script = node
	env.require = function(target)
		return self:require(target)
	end
	local chunk = luau.load(Runtime.source(path), { debugName = path, environment = env, injectGlobals = true, codegenEnabled = true })
	local value = chunk()
	self.modules[path] = { value = value }
	return value
end

-- Shortcut: rt:shared("Config"), rt:server("Services/RoundService")
local function walk(node, path)
	for part in string.gmatch(path, "[^/]+") do
		node = node.__children[part] or error("no module " .. path)
	end
	return node
end
function Runtime:shared(path)
	return self:require(walk(self.tree.__children.ReplicatedStorage.__children.Shared, path))
end
function Runtime:server(path)
	return self:require(walk(self.tree.__children.ServerScriptService.__children.STFServer, path))
end

function Runtime:assets(path)
	return self:require(walk(self.tree.__children.ReplicatedStorage.__children.Prefabs, path))
end

Runtime.encode = function(value)
	return serde.encode("json", value)
end
Runtime.process = process

return Runtime
