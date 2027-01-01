--!strict
-- The on-screen canvas: one scaled root for the HUD and one for windows, with portrait and safe-area handling.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Prefs = require(script.Parent.Parent.Accessibility.Prefs)
local Ui = require(script.Parent.Parent.Ui.Ui)

local Stage = {}
Stage.__index = Stage

-- Interface units per design pixel. Never below 1, so a 48-unit button is at least 48 device-independent pixels.
function Stage.scaleFor(width: number, height: number): number
	local short, long = math.min(width, height), math.max(width, height)
	local scale = math.min(short / 430, long / 900)
	return math.clamp(math.floor(scale * 20) / 20, 1, 2)
end

local function screen(name: string, order: number, parent: Instance): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = order
	gui.Parent = parent
	return gui
end

function Stage.new(app: any)
	local player = Players.LocalPlayer :: Player
	local playerGui = player:WaitForChild("PlayerGui")
	local self = setmetatable({
		app = app,
		hudGui = screen("STFHud", 5, playerGui),
		windowGui = screen("STFWindows", 20, playerGui),
		topGui = screen("STFTop", 30, playerGui),
		tagGui = nil :: any,
		width = 900,
		height = 430,
		scale = 1,
		portrait = false,
		topInset = 44,
		capIsAbsolute = false,
		handlers = {} :: { () -> () },
	}, Stage)
	local tags = Instance.new("Folder")
	tags.Name = "STFTags"
	tags.Parent = playerGui
	self.tagGui = tags
	app.tagGui = tags
	self.hud = Ui.box(self.hudGui, UDim2.fromScale(1, 1))
	self.hud.Name = "Hud"
	self.hudScale = Ui.make("UIScale", { Scale = 1 }, self.hud)
	self.windows = Ui.box(self.windowGui, UDim2.fromScale(1, 1))
	self.windows.Name = "Windows"
	self.windowScale = Ui.make("UIScale", { Scale = 1 }, self.windows)
	-- Short messages and small questions stay readable above an open window.
	self.top = Ui.box(self.topGui, UDim2.fromScale(1, 1))
	self.top.Name = "Top"
	self.topScale = Ui.make("UIScale", { Scale = 1 }, self.top)
	Prefs.watchText(self.hud)
	Prefs.watchText(self.windows)
	Prefs.watchText(self.top)
	Prefs.watchText(tags)
	self.hudGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:measure()
	end)
	local camera = Workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		self:measure()
	end)
	self:measure()
	task.spawn(function()
		self:probe(playerGui)
	end)
	return self
end

-- UITextSizeConstraint has limited the text before UIScale in some engine versions and after it in others. Two invisible
-- labels at double scale show which one runs here: one capped at ten, one simply ten high.
function Stage.probe(self: any, playerGui: Instance)
	local gui = screen("STFProbe", 0, playerGui)
	local box = Ui.box(gui, UDim2.fromOffset(200, 100))
	Ui.make("UIScale", { Scale = 2 }, box)
	local props = { BackgroundTransparency = 1, TextTransparency = 1, Text = "Hg", Font = Ui.Theme.Body, Size = UDim2.fromOffset(200, 60) }
	local capped = Ui.make("TextLabel", props, box) :: TextLabel
	capped.TextScaled = true
	Ui.make("UITextSizeConstraint", { MaxTextSize = 10 }, capped)
	local plain = Ui.make("TextLabel", props, box) :: TextLabel
	plain.TextSize = 10
	for _ = 1, 60 do
		RunService.Heartbeat:Wait()
		local a, b = capped.TextBounds.Y, plain.TextBounds.Y
		if a > 0 and b > 0 then
			self.capIsAbsolute = a / b < 0.75
			break
		end
	end
	gui:Destroy()
	Prefs.setCapFactor(if self.capIsAbsolute then self.scale else 1)
end

function Stage.measure(self: any)
	local size: Vector2 = self.hudGui.AbsoluteSize
	if size.X < 10 or size.Y < 10 then
		size = Workspace.CurrentCamera.ViewportSize
	end
	local scale = Stage.scaleFor(size.X, size.Y)
	local inset = GuiService:GetGuiInset()
	self.scale = scale
	self.width, self.height = size.X / scale, size.Y / scale
	self.portrait = size.Y > size.X
	self.topInset = math.max(36, inset.Y) / scale
	for _, target in { self.hud, self.windows, self.top } do
		target.Size = UDim2.fromScale(1 / scale, 1 / scale)
	end
	self.hudScale.Scale = scale
	self.windowScale.Scale = scale
	self.topScale.Scale = scale
	Prefs.setCapFactor(if self.capIsAbsolute then scale else 1)
	for _, handler in self.handlers do
		handler()
	end
end

function Stage.onLayout(self: any, handler: () -> ())
	table.insert(self.handlers, handler)
	handler()
end

return Stage
