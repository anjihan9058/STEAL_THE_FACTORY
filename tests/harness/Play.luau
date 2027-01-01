-- Runs the real start scripts of the server and of one client inside the stand-in engine, like a local test session.
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Runtime = require("./Runtime")
local Engine = require("./Engine")

local Vector3, Vector2, CFrame, Enum = roblox.Vector3, roblox.Vector2, roblox.CFrame, roblox.Enum

local Play = {}
Play.__index = Play

function Play.new(options)
	options = options or {}
	local rt = Runtime.new({ strict = options.strict ~= false, utc = options.utc })
	local engine = Engine.new(rt, options)
	local self = setmetatable({
		rt = rt,
		engine = engine,
		options = options,
		caches = { server = {}, client = {} },
		walkers = {},
		lastSpot = {},
		fps = options.fps or 20,
	}, Play)
	local replicated = engine:service("ReplicatedStorage")
	for name, node in rt.tree.__children.ReplicatedStorage.__children do
		local folder = Engine.create(engine, "Folder")
		folder.Name = name
		rawset(folder, "_node", node)
		folder.Parent = replicated
		engine:mountModules(folder, node)
	end
	local server = Engine.create(engine, "Folder")
	server.Name = "STFServer"
	server.Parent = engine:service("ServerScriptService")
	engine:mountModules(server, rt.tree.__children.ServerScriptService.__children.STFServer)
	self.serverFolder = server
	-- The start script keeps its kernel to itself; checks that need to look inside get it here.
	local Kernel = self:require("server", server:FindFirstChild("Kernel"))
	local create = Kernel.new
	Kernel.new = function(ports)
		self.kernel = create(ports)
		return self.kernel
	end
	if options.beforeServer then
		options.beforeServer(self)
	end
	if options.server ~= false then
		self:script("server", server:FindFirstChild("Bootstrap"))
	end
	return self
end

-- Each side keeps its own copies of shared modules, as in Roblox.
function Play:require(side, target)
	assert(Engine.typeof(target) == "Instance" and target:IsA("ModuleScript"), "require needs a ModuleScript")
	local cache = self.caches[side]
	if cache[target] then
		return cache[target].value
	end
	local node = rawget(target, "_node")
	cache[target] = { value = self:load(side, target, rawget(node, "__path")) }
	return cache[target].value
end

function Play:load(side, script, path)
	local env = self.engine:globals()
	env.script = script
	env.print = self.onPrint or (if self.options.print then print else function() end)
	env.warn = function(...)
		local words = {}
		for index = 1, select("#", ...) do
			table.insert(words, tostring((select(index, ...))))
		end
		table.insert(self.rt.warnings, table.concat(words, " "))
	end
	env.require = function(target)
		return self:require(side, target)
	end
	local chunk = luau.load(Runtime.source(path), { debugName = path, environment = env, injectGlobals = true, codegenEnabled = true })
	return chunk()
end

function Play:script(side, instance)
	local node = rawget(instance, "_node")
	local path = rawget(node, "__path")
	self.rt.task.spawn(function()
		self:load(side, instance, path)
	end)
end

-- Runs a script that is not part of the normal build, such as the Studio checks.
function Play:extra(side, path)
	Runtime.source(path) -- read now: reading inside a virtual thread would leave virtual time
	self.rt.task.spawn(function()
		self:load(side, self.serverFolder, path)
	end)
end

-- Joins one person. The local one also runs the client start script.
function Play:join(userId, name, isLocal)
	local player = self.engine:addPlayer(userId, name, isLocal)
	if isLocal then
		local scripts = Engine.create(self.engine, "PlayerScripts")
		scripts.Name = "PlayerScripts"
		scripts.Parent = player
		local folder = Engine.create(self.engine, "Folder")
		folder.Name = "STFClient"
		folder.Parent = scripts
		self.engine:mountModules(folder, self.rt:clientTree())
		self.clientFolder = folder
		-- App is started here instead of by Bootstrap.client so that checks can look inside it.
		self.rt.task.spawn(function()
			local App = self:require("client", folder:FindFirstChild("App"))
			self.app = App.start()
		end)
	end
	return player
end

-- Sends a request as any of the joined people.
function Play:fire(player, name, payload)
	for _, item in self.engine:service("ReplicatedStorage"):GetDescendants() do
		if item:IsA("RemoteEvent") and item.Name == name then
			self.engine:remote(item, "OnServerEvent", player, payload)
			return
		end
	end
	error("no remote named " .. name)
end

function Play:client(path)
	local at = self.clientFolder
	for part in string.gmatch(path, "[^/]+") do
		at = at:FindFirstChild(part)
	end
	return self:require("client", at)
end

function Play:shared(path)
	local at = self.engine:service("ReplicatedStorage"):FindFirstChild("Shared")
	for part in string.gmatch(path, "[^/]+") do
		at = at:FindFirstChild(part)
	end
	return self:require("client", at)
end

-- Movement ------------------------------------------------------------------------------------------
function Play:walk(player, x, z)
	self.walkers[player] = Vector2.new(x, z)
end

function Play:move(dt)
	for _, player in self.engine:service("Players"):GetPlayers() do
		local character = player.Character
		if not character then
			continue
		end
		local root = character:FindFirstChild("HumanoidRootPart")
		local humanoid = character:FindFirstChild("Humanoid")
		local target = self.walkers[player]
		local direction = Vector3.zero
		local before = root.Position
		local last = self.lastSpot[player] or before
		if target and humanoid.WalkSpeed > 0 then
			local way = Vector3.new(target.X - before.X, 0, target.Y - before.Z)
			if way.Magnitude < 0.5 then
				self.walkers[player] = nil
			else
				direction = way.Unit
				local step = math.min(way.Magnitude, humanoid.WalkSpeed * dt)
				local at = Vector3.new(before.X, 3, before.Z) + direction * step
				character:PivotTo(CFrame.lookAt(at, at + direction))
			end
		end
		local push = root:FindFirstChild("STFPush")
		if push and push.Enabled then
			local flat = push.PlaneVelocity
			character:PivotTo(root.CFrame + Vector3.new(flat.X * dt, 0, flat.Y * dt))
		end
		rawget(humanoid, "_props").MoveDirection = direction
		-- The engine's follow camera keeps its distance to the character.
		if player == self.engine.localPlayer then
			local camera = self.engine:service("Workspace").CurrentCamera
			local moved = root.Position - last
			if camera.CameraType == Enum.CameraType.Custom and moved.Magnitude > 1e-4 then
				camera.CFrame += moved
			end
		end
		self.lastSpot[player] = root.Position
	end
end

function Play:run(seconds, each)
	local dt = 1 / self.fps
	for _ = 1, math.max(1, math.floor(seconds * self.fps + 0.5)) do
		self.rt:advance(dt)
		self:move(dt)
		self.engine:step(dt)
		if each then
			each()
		end
	end
end

function Play:until_(condition, limit)
	local waited = 0
	while not condition() do
		self:run(1 / self.fps)
		waited += 1 / self.fps
		if waited > (limit or 60) then
			return false
		end
	end
	return true
end

-- Looking around ---------------------------------------------------------------------------------------
function Play:teleport(player, x, z)
	local character = player.Character
	local at = Vector3.new(x, 3, z)
	character:PivotTo(CFrame.lookAt(at, Vector3.new(0, 3, 0) + Vector3.new(0.001, 0, 0)))
end

-- Visible buttons whose label contains a text.
function Play:buttons(text)
	local found = {}
	for _, item in self.engine.localPlayer:FindFirstChild("PlayerGui"):GetDescendants() do
		if item:IsA("TextButton") and self:visible(item) then
			if not text then
				table.insert(found, item)
			else
				for _, label in item:GetDescendants() do
					if label:IsA("TextLabel") and string.find(label.Text, text, 1, true) then
						table.insert(found, item)
						break
					end
				end
			end
		end
	end
	return found
end

function Play:visible(item)
	local at = item
	while at do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		end
		if at:IsA("LayerCollector") then
			return at.Enabled
		end
		at = at.Parent
	end
	return false
end

function Play:tap(text)
	local list = self:buttons(text)
	assert(#list > 0, "no visible button with text " .. text)
	self.engine:tap(list[#list])
	self:run(0.3)
end

return Play
