-- A stand-in for the Roblox engine, strict on purpose: unknown properties, wrong value types and unsupported calls
-- fail loudly, so the real server and client start scripts can run outside Studio.
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Layout = require("./Layout")

local database = roblox.getReflectionDatabase()
local Vector3, Vector2, CFrame, Color3, UDim2, UDim, Enum = roblox.Vector3, roblox.Vector2, roblox.CFrame, roblox.Color3, roblox.UDim2, roblox.UDim, roblox.Enum

local Engine = {}
Engine.__index = Engine

-- Signals -----------------------------------------------------------------------------------------
local Connection = { __tag = "RBXScriptConnection" }
Connection.__index = Connection
function Connection:Disconnect()
	self.Connected = false
	local list = self.signal.list
	local index = table.find(list, self)
	if index then
		table.remove(list, index)
	end
end

local Signal = { __tag = "RBXScriptSignal" }
Signal.__index = Signal
function Signal:Connect(handler)
	assert(type(handler) == "function", "Connect needs a function")
	local connection = setmetatable({ Connected = true, signal = self, handler = handler }, Connection)
	table.insert(self.list, connection)
	return connection
end
function Signal:Once(handler)
	local connection
	connection = self:Connect(function(...)
		connection:Disconnect()
		handler(...)
	end)
	return connection
end
function Signal:Wait()
	local thread = coroutine.running()
	self:Once(function(...)
		self.engine.rt.task.spawn(thread, ...)
	end)
	return coroutine.yield()
end
function Signal:fire(...)
	if #self.list == 0 then
		return
	end
	for _, connection in table.clone(self.list) do
		if connection.Connected then
			self.engine.rt.task.spawn(connection.handler, ...)
		end
	end
end
local function newSignal(engine)
	return setmetatable({ list = {}, engine = engine }, Signal)
end

-- Class data --------------------------------------------------------------------------------------
local EVENTS = {
	Instance = { "ChildAdded", "ChildRemoved", "DescendantAdded", "DescendantRemoving", "AncestryChanged", "AttributeChanged", "Destroying", "Changed" },
	GuiObject = { "InputBegan", "InputEnded", "InputChanged", "MouseEnter", "MouseLeave", "MouseMoved", "TouchTap", "SelectionGained", "SelectionLost" },
	GuiButton = { "Activated", "MouseButton1Click", "MouseButton1Down", "MouseButton1Up", "MouseButton2Click" },
	BasePart = { "Touched", "TouchEnded" },
	RunService = { "RenderStepped", "Heartbeat", "Stepped", "PreRender", "PreSimulation", "PostSimulation" },
	Players = { "PlayerAdded", "PlayerRemoving" },
	Player = { "CharacterAdded", "CharacterRemoving", "Chatted", "Idled", "CharacterAppearanceLoaded" },
	UserInputService = { "InputBegan", "InputEnded", "InputChanged", "LastInputTypeChanged", "WindowFocusReleased", "WindowFocused", "JumpRequest", "TouchStarted", "TouchEnded", "TouchTapInWorld", "GamepadConnected" },
	RemoteEvent = { "OnClientEvent", "OnServerEvent" },
	MarketplaceService = { "PromptGamePassPurchaseFinished", "PromptProductPurchaseFinished", "PromptPurchaseFinished" },
	Humanoid = { "Died", "StateChanged", "Jumping", "Running" },
	Sound = { "Ended", "Loaded" },
	Tween = { "Completed" },
	TweenBase = { "Completed" },
}

local DEFAULTS = {
	Bool = false,
	String = "",
	Float32 = 0,
	Float64 = 0,
	Int32 = 0,
	Int64 = 0,
	Content = "",
	ContentId = "",
	Vector3 = Vector3.zero,
	Vector2 = Vector2.zero,
	CFrame = CFrame.new(),
	UDim2 = UDim2.new(),
	Color3 = Color3.new(),
	UDim = UDim.new(),
}

-- Enum defaults that the class database leaves out.
local ENUM_DEFAULTS = { Material = Enum.Material.Plastic, Shape = Enum.PartType.Block, CameraType = Enum.CameraType.Custom, VerticalAlignment = Enum.VerticalAlignment.Top, HorizontalAlignment = Enum.HorizontalAlignment.Left, SortOrder = Enum.SortOrder.LayoutOrder }
local function enumDefault(key, kind)
	if ENUM_DEFAULTS[key] then
		return ENUM_DEFAULTS[key]
	end
	local best
	for _, item in Enum[string.sub(kind, 6)]:GetEnumItems() do
		if not best or item.Value < best.Value then
			best = item
		end
	end
	return best
end

local classes = {}
local function classOf(name)
	local info = classes[name]
	if info then
		return info
	end
	local raw = database:GetClass(name)
	assert(raw, name .. " is not a Roblox class")
	info = { name = name, supers = { [name] = true }, props = {}, defaults = {}, events = {} }
	local at = raw
	while at do
		info.supers[at.Name] = true
		for key, property in at.Properties do
			if not info.props[key] then
				info.props[key] = { kind = property.Datatype, script = property.Scriptability }
			end
		end
		for key, value in at.DefaultProperties do
			if info.defaults[key] == nil then
				info.defaults[key] = value
			end
		end
		for _, event in EVENTS[at.Name] or {} do
			info.events[event] = true
		end
		at = if at.Superclass then database:GetClass(at.Superclass) else nil
	end
	classes[name] = info
	return info
end
Engine.classOf = classOf

local function kindOf(value)
	local tag = type(value) == "table" and getmetatable(value)
	if tag and type(tag) == "table" and rawget(tag, "__tag") then
		return rawget(tag, "__tag")
	end
	return typeof(value)
end
Engine.typeof = kindOf

-- The database stores enum defaults as EnumItems; numbers and strings keep their type.
local function check(class, key, property, value)
	local kind = property.kind
	local have = kindOf(value)
	local good
	if kind == "Bool" then
		good = have == "boolean"
	elseif kind == "Float32" or kind == "Float64" or kind == "Int32" or kind == "Int64" then
		good = have == "number"
		if good and value ~= value then
			error(string.format("%s.%s was set to NaN", class.name, key), 3)
		end
	elseif kind == "String" or kind == "Content" or kind == "ContentId" then
		good = have == "string" or have == "number"
	elseif kind == "Ref" then
		good = value == nil or have == "Instance"
	elseif string.sub(kind, 1, 5) == "Enum." then
		good = have == "EnumItem" and string.sub(tostring(value), 1, #kind + 1) == kind .. "."
	elseif kind == "Font" or kind == "PhysicalProperties" or kind == "OptionalCFrame" then
		good = value == nil or have == kind or have == "CFrame"
	else
		good = have == kind
	end
	if not good then
		error(string.format("%s.%s needs %s, got %s (%s)", class.name, key, kind, have, tostring(value)), 3)
	end
end

-- Objects -----------------------------------------------------------------------------------------
local Object = { __tag = "Instance" }
local Methods = {}
local GETTERS, SETTERS = {}, {}

local function isA(self, name)
	return rawget(self, "_class").supers[name] == true
end

local function emit(self, name, ...)
	local signals = rawget(self, "_signals")
	local signal = signals and signals[name]
	if signal then
		signal:fire(...)
	end
end
Engine.emit = emit

local function signalOf(self, name)
	local signals = rawget(self, "_signals")
	if not signals then
		signals = {}
		rawset(self, "_signals", signals)
	end
	local signal = signals[name]
	if not signal then
		signal = newSignal(rawget(self, "_engine"))
		signals[name] = signal
	end
	return signal
end
Engine.signalOf = signalOf

local function methodOf(class, key)
	for group, list in Methods do
		if list[key] and class.supers[group] then
			return list[key]
		end
	end
	return nil
end

function Object.__index(self, key)
	local class = rawget(self, "_class")
	local cached = class.lookup and class.lookup[key]
	if cached == nil then
		class.lookup = class.lookup or {}
		if GETTERS[key] and (GETTERS[key].class == nil or class.supers[GETTERS[key].class]) then
			cached = { get = GETTERS[key].get }
		elseif class.events[key] then
			cached = { event = true }
		elseif methodOf(class, key) then
			cached = { method = methodOf(class, key) }
		elseif class.props[key] then
			cached = { property = class.props[key], default = class.defaults[key] }
			if cached.default == nil then
				local kind = class.props[key].kind
				cached.default = if string.sub(kind, 1, 5) == "Enum." then enumDefault(key, kind) else DEFAULTS[kind]
			end
		else
			cached = false
		end
		class.lookup[key] = cached
	end
	if cached then
		if cached.method then
			return cached.method
		elseif cached.get then
			return cached.get(self)
		elseif cached.event then
			return signalOf(self, key)
		end
		local value = rawget(self, "_props")[key]
		if value == nil then
			return cached.default
		end
		return value
	end
	for _, child in rawget(self, "_children") do
		if rawget(child, "_props").Name == key then
			return child
		end
	end
	error(string.format("%s is not a valid member of %s \"%s\"", tostring(key), class.name, tostring(rawget(self, "_props").Name)), 2)
end

local function changed(self, key)
	emit(self, "property:" .. key)
	if isA(self, "GuiBase2d") or isA(self, "UIComponent") or isA(self, "Camera") then
		rawget(self, "_engine").layoutVersion += 1
	end
end

function Object.__newindex(self, key, value)
	local class = rawget(self, "_class")
	local setter = SETTERS[key]
	if setter and (setter.class == nil or class.supers[setter.class]) then
		if setter.kind then
			check(class, key, { kind = setter.kind }, value)
		end
		setter.set(self, value)
		return
	end
	local property = class.props[key]
	if not property then
		error(string.format("%s is not a valid property of %s", tostring(key), class.name), 2)
	end
	if property.script ~= "ReadWrite" and property.script ~= "Write" then
		error(string.format("%s.%s cannot be written by scripts", class.name, key), 2)
	end
	check(class, key, property, value)
	local props = rawget(self, "_props")
	if rawequal(props[key], value) or props[key] == value and value ~= nil then
		return
	end
	props[key] = value
	changed(self, key)
end

function Object.__tostring(self)
	return rawget(self, "_props").Name
end

local serial = 0
local function create(engine, className)
	serial += 1
	local class = classOf(className)
	return setmetatable({
		_engine = engine,
		_class = class,
		_props = { Name = className },
		_children = {},
		_attributes = {},
		_serial = serial,
	}, Object)
end
Engine.create = create

local function descendants(self, out)
	for _, child in rawget(self, "_children") do
		table.insert(out, child)
		descendants(child, out)
	end
	return out
end

local function setParent(self, parent)
	local old = rawget(self, "_parent")
	if old == parent then
		return
	end
	if rawget(self, "_locked") then
		error("The Parent property of " .. tostring(self) .. " is locked", 3)
	end
	if parent ~= nil and kindOf(parent) ~= "Instance" then
		error("Parent needs an Instance, got " .. kindOf(parent), 3)
	end
	local at = parent
	while at do
		if at == self then
			error("circular parent for " .. tostring(self), 3)
		end
		at = rawget(at, "_parent")
	end
	if old then
		local list = rawget(old, "_children")
		local index = table.find(list, self)
		if index then
			table.remove(list, index)
		end
		emit(old, "ChildRemoved", self)
	end
	rawset(self, "_parent", parent)
	if parent then
		table.insert(rawget(parent, "_children"), self)
		emit(parent, "ChildAdded", self)
		local up = parent
		while up do
			local signals = rawget(up, "_signals")
			if signals and signals.DescendantAdded and #signals.DescendantAdded.list > 0 then
				signals.DescendantAdded:fire(self)
				for _, child in descendants(self, {}) do
					signals.DescendantAdded:fire(child)
				end
			end
			up = rawget(up, "_parent")
		end
	end
	emit(self, "AncestryChanged", self, parent)
	emit(self, "property:Parent")
	rawget(self, "_engine").layoutVersion += 1
end

GETTERS.Parent = { get = function(self)
	return rawget(self, "_parent")
end }
SETTERS.Parent = { set = setParent }
GETTERS.ClassName = { get = function(self)
	return rawget(self, "_class").name
end }

-- Callbacks are not properties in the class database.
SETTERS.ProcessReceipt = { class = "MarketplaceService", set = function(self, value)
	assert(type(value) == "function", "ProcessReceipt needs a function")
	rawget(self, "_engine").processReceipt = value
end }

-- Parts: CFrame is the stored truth.
GETTERS.Position = { class = "BasePart", get = function(self)
	return self.CFrame.Position
end }
SETTERS.Position = { class = "BasePart", kind = "Vector3", set = function(self, value)
	local cf = self.CFrame
	self.CFrame = (cf - cf.Position) + value
end }
GETTERS.Orientation = { class = "BasePart", get = function(self)
	local x, y, z = self.CFrame:ToOrientation()
	return Vector3.new(math.deg(x), math.deg(y), math.deg(z))
end }
SETTERS.Orientation = { class = "BasePart", kind = "Vector3", set = function(self, value)
	self.CFrame = CFrame.new(self.CFrame.Position) * CFrame.fromOrientation(math.rad(value.X), math.rad(value.Y), math.rad(value.Z))
end }

-- Interface geometry comes from the layout pass.
for _, key in { "AbsoluteSize", "AbsolutePosition", "AbsoluteRotation" } do
	GETTERS[key] = { class = "GuiBase2d", get = function(self)
		return Layout.read(rawget(self, "_engine"), self, key)
	end }
end
for _, key in { "AbsoluteCanvasSize", "AbsoluteWindowSize" } do
	GETTERS[key] = { class = "ScrollingFrame", get = function(self)
		return Layout.read(rawget(self, "_engine"), self, key)
	end }
end
for _, key in { "AbsoluteContentSize" } do
	GETTERS[key] = { class = "UIGridStyleLayout", get = function(self)
		return Layout.read(rawget(self, "_engine"), self, key)
	end }
end
GETTERS.TextBounds = { class = "GuiObject", get = function(self)
	return Layout.textBounds(rawget(self, "_engine"), self)
end }

-- Methods -----------------------------------------------------------------------------------------
Methods.Instance = {
	IsA = isA,
	GetChildren = function(self)
		return table.clone(rawget(self, "_children"))
	end,
	GetDescendants = function(self)
		return descendants(self, {})
	end,
	FindFirstChild = function(self, name, deep)
		for _, child in rawget(self, "_children") do
			if rawget(child, "_props").Name == name then
				return child
			end
		end
		if deep then
			for _, child in descendants(self, {}) do
				if rawget(child, "_props").Name == name then
					return child
				end
			end
		end
		return nil
	end,
	FindFirstChildOfClass = function(self, class)
		for _, child in rawget(self, "_children") do
			if rawget(child, "_class").name == class then
				return child
			end
		end
		return nil
	end,
	FindFirstChildWhichIsA = function(self, class)
		for _, child in rawget(self, "_children") do
			if isA(child, class) then
				return child
			end
		end
		return nil
	end,
	FindFirstAncestor = function(self, name)
		local at = rawget(self, "_parent")
		while at do
			if rawget(at, "_props").Name == name then
				return at
			end
			at = rawget(at, "_parent")
		end
		return nil
	end,
	FindFirstAncestorWhichIsA = function(self, class)
		local at = rawget(self, "_parent")
		while at do
			if isA(at, class) then
				return at
			end
			at = rawget(at, "_parent")
		end
		return nil
	end,
	FindFirstAncestorOfClass = function(self, class)
		local at = rawget(self, "_parent")
		while at do
			if rawget(at, "_class").name == class then
				return at
			end
			at = rawget(at, "_parent")
		end
		return nil
	end,
	IsDescendantOf = function(self, other)
		local at = rawget(self, "_parent")
		while at do
			if at == other then
				return true
			end
			at = rawget(at, "_parent")
		end
		return false
	end,
	WaitForChild = function(self, name, limit)
		local found = self:FindFirstChild(name)
		local waited = 0
		while not found do
			if waited >= (limit or 30) then
				if limit then
					return nil
				end
				error("infinite yield on " .. tostring(self) .. ":WaitForChild(\"" .. name .. "\")", 2)
			end
			waited += rawget(self, "_engine").rt.task.wait(1 / 30)
			found = self:FindFirstChild(name)
		end
		return found
	end,
	Destroy = function(self)
		for _, child in table.clone(rawget(self, "_children")) do
			child:Destroy()
		end
		emit(self, "Destroying")
		rawset(self, "_locked", nil)
		setParent(self, nil)
		rawset(self, "_locked", true)
		rawset(self, "_signals", nil)
	end,
	ClearAllChildren = function(self)
		for _, child in table.clone(rawget(self, "_children")) do
			child:Destroy()
		end
	end,
	Clone = function(self)
		local copy = create(rawget(self, "_engine"), rawget(self, "_class").name)
		for key, value in rawget(self, "_props") do
			rawget(copy, "_props")[key] = value
		end
		for key, value in rawget(self, "_attributes") do
			rawget(copy, "_attributes")[key] = value
		end
		for _, child in rawget(self, "_children") do
			child:Clone().Parent = copy
		end
		return copy
	end,
	GetAttribute = function(self, name)
		return rawget(self, "_attributes")[name]
	end,
	GetAttributes = function(self)
		return table.clone(rawget(self, "_attributes"))
	end,
	SetAttribute = function(self, name, value)
		local kind = kindOf(value)
		local allowed = { ["nil"] = true, string = true, number = true, boolean = true, Color3 = true, Vector3 = true, Vector2 = true, CFrame = true, UDim = true, UDim2 = true }
		assert(allowed[kind], "attribute " .. name .. " cannot hold " .. kind)
		local attributes = rawget(self, "_attributes")
		if attributes[name] == value then
			return
		end
		attributes[name] = value
		emit(self, "attribute:" .. name)
		emit(self, "AttributeChanged", name)
	end,
	GetAttributeChangedSignal = function(self, name)
		return signalOf(self, "attribute:" .. name)
	end,
	GetPropertyChangedSignal = function(self, name)
		local class = rawget(self, "_class")
		if not class.props[name] and name ~= "Parent" then
			error(name .. " is not a property of " .. class.name, 2)
		end
		if name == "AbsoluteSize" or name == "AbsolutePosition" then
			rawget(self, "_engine").watchedLayout[self] = rawget(self, "_engine").watchedLayout[self] or {}
			rawget(self, "_engine").watchedLayout[self][name] = true
		end
		return signalOf(self, "property:" .. name)
	end,
	GetFullName = function(self)
		local names = {}
		local at = self
		while at do
			table.insert(names, 1, rawget(at, "_props").Name)
			at = rawget(at, "_parent")
		end
		return table.concat(names, ".")
	end,
}
Methods.PVInstance = {
	GetPivot = function(self)
		if isA(self, "BasePart") then
			return self.CFrame
		end
		local own = rawget(self, "_props").WorldPivot
		if own and not self.PrimaryPart then
			return own
		end
		local main = self.PrimaryPart or self:FindFirstChildWhichIsA("BasePart")
		return if main then main.CFrame else CFrame.new()
	end,
	PivotTo = function(self, target)
		local from = self:GetPivot()
		local move = target * from:Inverse()
		if isA(self, "BasePart") then
			self.CFrame = target
		end
		for _, child in descendants(self, {}) do
			if isA(child, "BasePart") then
				child.CFrame = move * child.CFrame
			end
		end
	end,
}
Methods.DataModel = {
	GetService = function(self, name)
		return rawget(self, "_engine"):service(name)
	end,
	BindToClose = function(self, handler)
		table.insert(rawget(self, "_engine").closing, handler)
	end,
}
Methods.RunService = {
	IsStudio = function(self)
		return rawget(self, "_engine").studio
	end,
	IsServer = function()
		return true
	end,
	IsClient = function()
		return true
	end,
}
Methods.Players = {
	GetPlayers = function(self)
		local list = {}
		for _, child in rawget(self, "_children") do
			if isA(child, "Player") then
				table.insert(list, child)
			end
		end
		return list
	end,
	GetPlayerByUserId = function(self, userId)
		for _, child in rawget(self, "_children") do
			if isA(child, "Player") and child.UserId == userId then
				return child
			end
		end
		return nil
	end,
	GetNameFromUserIdAsync = function(self, userId)
		local engine = rawget(self, "_engine")
		engine.rt.task.wait(0.1)
		return engine.accountNames[userId] or ("Player" .. userId)
	end,
}
Methods.Player = {
	LoadCharacterAsync = function(self)
		rawget(self, "_engine"):loadCharacter(self)
	end,
	Kick = function(self, message)
		rawget(self, "_engine").kicked[self.UserId] = message
	end,
	IsFriendsWith = function()
		return false
	end,
}
Methods.Humanoid = {
	SetStateEnabled = function() end,
	ChangeState = function() end,
	GetState = function()
		return Enum.HumanoidStateType.Running
	end,
	Move = function() end,
}
Methods.Workspace = {
	BulkMoveTo = function(_self, parts, frames, mode)
		assert(#parts == #frames, "BulkMoveTo needs equally long lists")
		assert(kindOf(mode) == "EnumItem", "BulkMoveTo needs a mode")
		for index, part in parts do
			local props = rawget(part, "_props")
			assert(kindOf(frames[index]) == "CFrame", "BulkMoveTo needs CFrames")
			props.CFrame = frames[index]
		end
	end,
	GetServerTimeNow = function(self)
		return rawget(self, "_engine").rt.time
	end,
	-- Only "does something solid lie in this folder below the point": a ray against boxes and upright cylinders.
	Raycast = function(_, from, direction, params)
		if not params or params.FilterType ~= Enum.RaycastFilterType.Include then
			return nil
		end
		for _, folder in params.FilterDescendantsInstances or {} do
			for _, part in descendants(folder, {}) do
				if isA(part, "BasePart") and part.CanCollide then
					local a, d = part.CFrame:PointToObjectSpace(from), part.CFrame:VectorToObjectSpace(direction)
					local half = part.Size / 2
					local enter, leave = 0, 1
					for _, axis in { "X", "Y", "Z" } do
						if math.abs(d[axis]) < 1e-6 then
							if math.abs(a[axis]) > half[axis] then
								enter = 2
							end
						else
							local one, two = (-half[axis] - a[axis]) / d[axis], (half[axis] - a[axis]) / d[axis]
							enter = math.max(enter, math.min(one, two))
							leave = math.min(leave, math.max(one, two))
						end
					end
					if enter <= leave then
						return { Instance = part, Position = from + direction * enter }
					end
				end
			end
		end
		return nil
	end,
}
Methods.Camera = {
	WorldToViewportPoint = function(self, point)
		return Layout.project(rawget(self, "_engine"), self, point)
	end,
	ViewportPointToRay = function(self, x, y)
		local size = self.ViewportSize
		local tangent = math.tan(math.rad(self.FieldOfView) / 2)
		local direction = self.CFrame:VectorToWorldSpace(Vector3.new((x / size.X * 2 - 1) * tangent * size.X / size.Y, -(y / size.Y * 2 - 1) * tangent, -1))
		return { Origin = self.CFrame.Position, Direction = direction.Unit }
	end,
}
Methods.RemoteEvent = {
	FireServer = function(self, ...)
		local engine = rawget(self, "_engine")
		engine:remote(self, "OnServerEvent", engine.localPlayer, ...)
	end,
	FireClient = function(self, player, ...)
		local engine = rawget(self, "_engine")
		if player == engine.localPlayer then
			engine:remote(self, "OnClientEvent", nil, ...)
		elseif engine.onClientMessage then
			engine.onClientMessage(player, self.Name, (...))
		end
	end,
	FireAllClients = function(self, ...)
		local engine = rawget(self, "_engine")
		engine:remote(self, "OnClientEvent", nil, ...)
	end,
}
Methods.UserInputService = {
	GetLastInputType = function(self)
		return rawget(self, "_engine").inputType
	end,
	GetFocusedTextBox = function()
		return nil
	end,
	GetMouseLocation = function(self)
		return rawget(self, "_engine").mouse
	end,
}
Methods.GuiService = {
	GetGuiInset = function(self)
		return Vector2.new(0, rawget(self, "_engine").topInset), Vector2.zero
	end,
}
Methods.StarterGui = {
	SetCoreGuiEnabled = function(_, kind, on)
		assert(kindOf(kind) == "EnumItem" and type(on) == "boolean", "SetCoreGuiEnabled takes an item and a boolean")
	end,
	SetCore = function(_, name)
		assert(type(name) == "string", "SetCore takes a name")
	end,
}
Methods.Sound = {
	Play = function(self)
		local engine = rawget(self, "_engine")
		table.insert(engine.sounds, { name = self.Name, at = engine.rt.time })
	end,
	Stop = function() end,
}
Methods.ParticleEmitter = { Emit = function() end }
Methods.TweenService = {
	Create = function(self, target, info, goals)
		local engine = rawget(self, "_engine")
		assert(kindOf(target) == "Instance" and kindOf(info) == "TweenInfo", "TweenService:Create arguments")
		for key in goals do
			assert(rawget(target, "_class").props[key], key .. " cannot be tweened on " .. target.ClassName)
		end
		local tween = create(engine, "Tween")
		rawset(tween, "_goal", { target = target, info = info, goals = goals })
		return tween
	end,
}
local function playTween(self)
	local goal = rawget(self, "_goal")
	local engine = rawget(self, "_engine")
	rawset(self, "_running", true)
	engine.rt.task.delay(goal.info.Time + goal.info.DelayTime, function()
		if rawget(self, "_running") then
			for key, value in goal.goals do
				if not rawget(goal.target, "_locked") then
					goal.target[key] = value
				end
			end
			emit(self, "Completed", Enum.PlaybackState.Completed)
		end
	end)
end
Methods.TweenBase = {
	Play = playTween,
	Cancel = function(self)
		rawset(self, "_running", false)
	end,
}
Methods.HttpService = {
	GenerateGUID = function(self, braces)
		local engine = rawget(self, "_engine")
		engine.guids += 1
		local text = string.format("%08X-0000-4000-8000-%012X", 0xA0000000 + engine.guids, engine.guids)
		return if braces == false then text else "{" .. text .. "}"
	end,
	JSONEncode = function(_, value)
		return serde.encode("json", value)
	end,
	JSONDecode = function(_, text)
		return serde.decode("json", text)
	end,
}
Methods.PhysicsService = {
	RegisterCollisionGroup = function() end,
	CollisionGroupSetCollidable = function() end,
}
Methods.PolicyService = {
	GetPolicyInfoForPlayerAsync = function(self)
		rawget(self, "_engine").rt.task.wait(0.1)
		return { IsPaidItemTradingAllowed = true, IsSubjectToChinaPolicies = false, ArePaidRandomItemsRestricted = false }
	end,
}
Methods.AnalyticsService = {
	LogCustomEvent = function() end,
	LogEconomyEvent = function() end,
	LogOnboardingFunnelStepEvent = function() end,
	LogFunnelStepEvent = function() end,
}
Methods.MarketplaceService = {
	GetProductInfoAsync = function(self, id)
		rawget(self, "_engine").rt.task.wait(0.1)
		return { Name = "Product " .. id, PriceInRobux = 99, IsForSale = true }
	end,
	UserOwnsGamePassAsync = function()
		return false
	end,
	PromptProductPurchase = function(self, player, id)
		table.insert(rawget(self, "_engine").prompts, { kind = "product", userId = player.UserId, id = id })
	end,
	PromptGamePassPurchase = function(self, player, id)
		table.insert(rawget(self, "_engine").prompts, { kind = "pass", userId = player.UserId, id = id })
	end,
}
Methods.TeleportService = {
	Teleport = function(self, placeId)
		table.insert(rawget(self, "_engine").prompts, { kind = "teleport", id = placeId })
	end,
}

-- Data stores kept in memory; `engine.storeFails` makes every call fail.
local function dataStore(engine, name, ordered)
	local key = (if ordered then "ordered:" else "") .. name
	if not engine.stores[key] then
		local data = {}
		local store = {}
		local function guard(id)
			assert(type(id) == "string" and #id > 0 and #id <= 50, "data store keys have 1 to 50 characters")
			engine.rt.task.wait(0.03)
			if engine.storeFails then
				error("503: data store is unavailable", 0)
			end
		end
		local function copy(value)
			return if value == nil then nil else serde.decode("json", serde.encode("json", { v = value })).v
		end
		function store.GetAsync(_, id)
			guard(id)
			return copy(data[id])
		end
		function store.SetAsync(_, id, value)
			guard(id)
			assert(not ordered or (type(value) == "number" and value % 1 == 0), "ordered stores keep whole numbers")
			data[id] = copy(value)
		end
		function store.UpdateAsync(_, id, change)
			guard(id)
			local value = change(copy(data[id]), { Version = "1", CreatedTime = 0, UpdatedTime = 0 })
			if value == nil then
				return nil
			end
			data[id] = copy(value)
			return copy(data[id])
		end
		function store.IncrementAsync(_, id, by)
			guard(id)
			data[id] = (data[id] or 0) + (by or 1)
			return data[id]
		end
		function store.RemoveAsync(_, id)
			guard(id)
			local before = data[id]
			data[id] = nil
			return before
		end
		function store.GetSortedAsync(_, ascending, size)
			guard("sorted")
			local rows = {}
			for id, value in data do
				table.insert(rows, { key = id, value = value })
			end
			table.sort(rows, function(a, b)
				return if ascending then a.value < b.value else a.value > b.value
			end)
			while #rows > size do
				table.remove(rows)
			end
			return {
				IsFinished = true,
				GetCurrentPage = function()
					return rows
				end,
			}
		end
		store.data = data
		engine.stores[key] = store
	end
	return engine.stores[key]
end
Methods.DataStoreService = {
	GetDataStore = function(self, name)
		return dataStore(rawget(self, "_engine"), name, false)
	end,
	GetOrderedDataStore = function(self, name)
		return dataStore(rawget(self, "_engine"), name, true)
	end,
	GetRequestBudgetForRequestType = function()
		return 100
	end,
}

-- Only data that survives a RemoteEvent may cross it.
local function pack(value, path, depth)
	local kind = kindOf(value)
	assert(depth < 24, "remote payload is too deep at " .. path)
	if kind == "table" then
		local count, strings = 0, 0
		for key in value do
			count += 1
			if type(key) == "string" then
				strings += 1
			elseif type(key) ~= "number" then
				error("remote payload has a " .. type(key) .. " key at " .. path, 0)
			end
		end
		assert(strings == 0 or strings == count, "remote payload mixes list and named keys at " .. path)
		assert(strings > 0 or #value == count, "remote payload has a list with holes at " .. path)
		assert(getmetatable(value) == nil, "remote payload has a metatable at " .. path)
		local out = {}
		for key, entry in value do
			out[key] = pack(entry, path .. "." .. tostring(key), depth + 1)
		end
		return out
	end
	if kind == "number" and value ~= value then
		error("remote payload has NaN at " .. path, 0)
	end
	local allowed = { string = true, number = true, boolean = true, ["nil"] = true, Vector3 = true, Vector2 = true, CFrame = true, Color3 = true, Instance = true, EnumItem = true, buffer = true }
	assert(allowed[kind], "remote payload cannot carry " .. kind .. " at " .. path)
	return value
end
Engine.pack = pack

function Engine:remote(event, signal, player, payload)
	local copy = pack(payload, event.Name, 0)
	self.traffic[event.Name] = (self.traffic[event.Name] or 0) + 1
	self.rt.task.delay(self.latency, function()
		if signal == "OnServerEvent" then
			emit(event, signal, player, copy)
		else
			emit(event, signal, copy)
		end
	end)
end

-- Setup --------------------------------------------------------------------------------------------
function Engine.new(rt, options)
	options = options or {}
	local engine = setmetatable({
		rt = rt,
		studio = options.studio ~= false,
		viewport = options.viewport or Vector2.new(1334, 750),
		insets = options.insets or { left = 0, right = 0, top = 0, bottom = 0 },
		topInset = 58,
		inputType = options.input or Enum.UserInputType.Touch,
		mouse = Vector2.new(400, 300),
		latency = options.latency or 0.03,
		capFollowsScale = options.capFollowsScale == true,
		layoutVersion = 0,
		layoutSeen = -1,
		watchedLayout = {},
		services = {},
		stores = {},
		closing = {},
		sounds = {},
		prompts = {},
		kicked = {},
		traffic = {},
		guids = 0,
		accountNames = {},
		frame = 0,
		random = options.seed or 5108,
	}, Engine)
	engine.game = create(engine, "DataModel")
	rawget(engine.game, "_props").Name = "Game"
	rawget(engine.game, "_props").JobId = options.job or ""
	rawget(engine.game, "_props").PlaceId = options.placeId or 0
	rawget(engine.game, "_props").PrivateServerId = ""
	rawget(engine.game, "_props").PrivateServerOwnerId = 0
	local camera = create(engine, "Camera")
	camera.Name = "Camera"
	rawget(camera, "_props").ViewportSize = engine.viewport
	camera.CameraType = Enum.CameraType.Custom
	rawget(camera, "_props").CFrame = CFrame.new(0, 20, 60)
	camera.Parent = engine:service("Workspace")
	engine:service("Workspace").CurrentCamera = camera
	local input = engine:service("UserInputService")
	rawget(input, "_props").TouchEnabled = engine.inputType == Enum.UserInputType.Touch
	rawget(input, "_props").KeyboardEnabled = engine.inputType ~= Enum.UserInputType.Touch
	rawget(input, "_props").GamepadEnabled = false
	rawget(engine:service("LocalizationService"), "_props").RobloxLocaleId = options.locale or "ko-kr"
	return engine
end

local NAMES = { Workspace = "Workspace" }
function Engine:service(name)
	local found = self.services[name]
	if not found then
		found = create(self, name)
		rawget(found, "_props").Name = NAMES[name] or name
		self.services[name] = found
		rawset(found, "_parent", nil)
		found.Parent = self.game
	end
	return found
end

-- ModuleScripts are ordinary instances that remember their file.
function Engine:mountModules(parent, node)
	for name, child in rawget(node, "__children") do
		local path = rawget(child, "__path")
		local made = create(self, if path then "ModuleScript" else "Folder")
		rawget(made, "_props").Name = name
		rawset(made, "_node", child)
		made.Parent = parent
		self:mountModules(made, child)
	end
end

function Engine:addPlayer(userId, name, isLocal)
	local player = create(self, "Player")
	rawget(player, "_props").Name = name
	rawget(player, "_props").DisplayName = name
	rawget(player, "_props").UserId = userId
	self.accountNames[userId] = name
	local gui = create(self, "PlayerGui")
	gui.Name = "PlayerGui"
	gui.Parent = player
	if isLocal then
		self.localPlayer = player
		rawget(self:service("Players"), "_props").LocalPlayer = player
	end
	player.Parent = self:service("Players")
	emit(self:service("Players"), "PlayerAdded", player)
	return player
end

function Engine:removePlayer(player)
	emit(self:service("Players"), "PlayerRemoving", player)
	if player.Character then
		player.Character:Destroy()
	end
	player:Destroy()
end

local LIMBS = {
	{ "HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.zero, 1 },
	{ "LowerTorso", Vector3.new(2, 0.4, 1), Vector3.new(0, -0.8, 0), 0 },
	{ "UpperTorso", Vector3.new(2, 1.6, 1), Vector3.new(0, 0.2, 0), 0 },
	{ "Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 1.6, 0), 0 },
	{ "RightUpperArm", Vector3.new(0.9, 1.2, 0.9), Vector3.new(1.5, 0.4, 0), 0 },
	{ "RightHand", Vector3.new(0.9, 0.6, 0.9), Vector3.new(1.5, -0.7, 0), 0 },
	{ "LeftUpperArm", Vector3.new(0.9, 1.2, 0.9), Vector3.new(-1.5, 0.4, 0), 0 },
	{ "LeftHand", Vector3.new(0.9, 0.6, 0.9), Vector3.new(-1.5, -0.7, 0), 0 },
	{ "RightUpperLeg", Vector3.new(0.9, 2, 0.9), Vector3.new(0.5, -2, 0), 0 },
	{ "LeftUpperLeg", Vector3.new(0.9, 2, 0.9), Vector3.new(-0.5, -2, 0), 0 },
}
local SKINS = { Color3.fromRGB(246, 205, 170), Color3.fromRGB(126, 86, 62), Color3.fromRGB(222, 176, 140) }
function Engine:loadCharacter(player)
	if player.Character then
		emit(player, "CharacterRemoving", player.Character)
		player.Character:Destroy()
	end
	local character = create(self, "Model")
	character.Name = player.Name
	local at = CFrame.new(0, 3, 0)
	local skin = SKINS[player.UserId % 3 + 1]
	for _, limb in LIMBS do
		local part = create(self, "Part")
		part.Name = limb[1]
		part.Size = limb[2]
		part.CFrame = at * CFrame.new(limb[3])
		part.Transparency = limb[4]
		part.Color = if string.find(limb[1], "Leg") then Color3.fromRGB(70, 92, 140) elseif string.find(limb[1], "Torso") then Color3.fromHSV(player.UserId * 0.13 % 1, 0.5, 0.9) else skin
		part.Parent = character
		if limb[1] == "HumanoidRootPart" then
			character.PrimaryPart = part
		elseif limb[1] == "RightUpperArm" then
			local joint = create(self, "Motor6D")
			joint.Name = "RightShoulder"
			joint.Parent = part
		end
	end
	local humanoid = create(self, "Humanoid")
	humanoid.HipHeight = 2
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.Parent = character
	character.Parent = self:service("Workspace")
	player.Character = character
	emit(player, "CharacterAdded", character)
end

-- One rendered frame: Stepped, RenderStepped, Heartbeat, then layout signals.
function Engine:step(dt)
	self.frame += 1
	local run = self:service("RunService")
	emit(run, "RenderStepped", dt)
	emit(run, "Stepped", self.rt.time, dt)
	emit(run, "Heartbeat", dt)
	if self.layoutSeen ~= self.layoutVersion then
		self.layoutSeen = self.layoutVersion
		for object, keys in self.watchedLayout do
			if rawget(object, "_locked") then
				self.watchedLayout[object] = nil
				continue
			end
			for key in keys do
				local value = object[key]
				local seen = rawget(object, "_seen") or {}
				rawset(object, "_seen", seen)
				if seen[key] ~= value then
					local first = seen[key] == nil
					seen[key] = value
					if not first then
						emit(object, "property:" .. key)
					end
				end
			end
		end
	end
end

function Engine:resize(viewport, insets)
	self.viewport = viewport
	self.insets = insets or self.insets
	local camera = self:service("Workspace").CurrentCamera
	rawget(camera, "_props").ViewportSize = viewport
	self.layoutVersion += 1
	emit(camera, "property:ViewportSize")
end

-- A tap on a button, refused when the button is hidden.
function Engine:tap(button)
	local at = button
	while at and not isA(at, "LayerCollector") do
		if isA(at, "GuiObject") and not at.Visible then
			error("tapped a hidden button: " .. button:GetFullName(), 2)
		end
		at = at.Parent
	end
	assert(at and at.Enabled, "tapped a button that is not on screen: " .. button:GetFullName())
	emit(button, "MouseButton1Down", 0, 0)
	emit(button, "MouseButton1Up", 0, 0)
	emit(button, "Activated")
end

function Engine:key(code, pressed)
	local input = { KeyCode = code, UserInputType = Enum.UserInputType.Keyboard, UserInputState = if pressed then Enum.UserInputState.Begin else Enum.UserInputState.End }
	emit(self:service("UserInputService"), if pressed then "InputBegan" else "InputEnded", input, false)
end

-- Engine globals that the game code touches.
function Engine:globals()
	local engine = self
	local TweenInfo = {
		new = function(time, style, direction, count, reverses, delay)
			assert(style == nil or kindOf(style) == "EnumItem", "TweenInfo style")
			assert(direction == nil or kindOf(direction) == "EnumItem", "TweenInfo direction")
			return setmetatable({ Time = time or 1, RepeatCount = count or 0, Reverses = reverses == true, DelayTime = delay or 0 }, { __tag = "TweenInfo" })
		end,
	}
	local Random = {
		new = function(seed)
			local state = math.floor(seed or engine.random) % 2147483647
			if state <= 0 then
				state += 2147483646
			end
			local function next01()
				state = state * 48271 % 2147483647
				return state / 2147483647
			end
			return {
				NextNumber = function(_, low, high)
					return (low or 0) + next01() * ((high or 1) - (low or 0))
				end,
				NextInteger = function(_, low, high)
					return math.min(high, low + math.floor(next01() * (high - low + 1)))
				end,
			}
		end,
	}
	local fastOs = table.clone(os)
	fastOs.clock = function()
		return engine.rt.time
	end
	fastOs.time = function(at)
		return if at then os.time(at) else engine.rt:utc()
	end
	return {
		game = self.game,
		workspace = self:service("Workspace"),
		Instance = {
			new = function(className, parent)
				local made = create(engine, className)
				if parent then
					made.Parent = parent
				end
				return made
			end,
		},
		typeof = kindOf,
		os = fastOs,
		TweenInfo = TweenInfo,
		Random = Random,
		RaycastParams = { new = function()
			return {}
		end },
		NumberRange = roblox.NumberRange,
		NumberSequence = roblox.NumberSequence,
		NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
		ColorSequence = roblox.ColorSequence,
		ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
		Rect = roblox.Rect,
		BrickColor = roblox.BrickColor,
		Font = roblox.Font,
		UDim = roblox.UDim,
		UDim2 = roblox.UDim2,
		Vector2 = roblox.Vector2,
		Vector3 = roblox.Vector3,
		CFrame = roblox.CFrame,
		Color3 = roblox.Color3,
		Enum = roblox.Enum,
		task = self.rt.task,
	}
end

return Engine
