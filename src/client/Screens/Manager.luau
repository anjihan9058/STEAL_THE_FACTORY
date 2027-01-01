--!strict
-- Opens, stacks and closes windows. Every screen is a function that fills a body frame and returns a refresh function.

local GuiService = game:GetService("GuiService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Format = require(Shared.Format)
local Locale = require(Shared.Locale)
local Prefs = require(script.Parent.Parent.Accessibility.Prefs)
local Ui = require(script.Parent.Parent.Ui.Ui)

local Theme = Ui.Theme
local Manager = {}
Manager.__index = Manager

export type Window = { width: number, height: number, portrait: boolean, args: any, title: (string) -> () }
export type Screen = (app: any, body: Frame, window: Window) -> { refresh: (() -> ())?, close: (() -> ())?, tick: (() -> ())? }

local HEADER = 54

-- Screen ids and the module that draws them.
Manager.Modules = {
	home = script.Parent.Home,
	place = script.Parent.Place,
	storage = script.Parent.Storage,
	upgrade = script.Parent.Upgrade,
	research = script.Parent.Research,
	dex = script.Parent.Dex,
	trade = script.Parent.Trade,
	look = script.Parent.Look,
	arena = script.Parent.Arena,
	shop = script.Parent.Shop,
	season = script.Parent.Season,
	settings = script.Parent.Settings,
	income = script.Parent.Income,
	help = script.Parent.Help,
	credits = script.Parent.Credits,
	qa = script.Parent.Qa,
} :: { [string]: any }

function Manager.new(app: any)
	local self = setmetatable({
		app = app,
		stack = {} :: { { id: string, args: any } },
		window = nil :: any,
		current = nil :: any,
		dirty = false,
		dialog = nil :: any,
		tickAt = 0,
		openedAt = 0,
		spot = { width = 0, top = 0 },
	}, Manager)
	local function mark()
		self.dirty = true
	end
	for _, topic in { "items", "private", "trade", "shop", "arena", "names", "plot", "answered" } do
		app.state:on(topic, mark)
	end
	Prefs.LanguageChanged:Connect(function()
		self:rebuild()
	end)
	app.stage:onLayout(function()
		self:rebuild()
	end)
	app.animator:onStep(function(now: number)
		if self.current then
			if self.dirty and self.current.refresh then
				self.dirty = false
				self:headline()
				local refresh = self.current.refresh :: () -> ()
				refresh()
			end
			if now >= self.tickAt then
				self.tickAt = now + 0.25
				self:headline()
				if self.current.tick then
					self.current.tick()
				end
			end
		end
	end)
	return self
end

function Manager.isOpen(self: any): boolean
	return self.window ~= nil
end

-- Where the window stands right now, for messages shown in its title bar.
function Manager.frame(self: any): { width: number, top: number }
	return self.spot
end

function Manager.top(self: any): string?
	local entry = self.stack[#self.stack]
	return if entry then entry.id else nil
end

local function tear(self: any)
	local close = (if self.current then self.current.close else nil) :: (() -> ())?
	if close then
		close()
	end
	self.current = nil
	if self.window then
		self.window.root:Destroy()
		self.window = nil
	end
	if self.dialog then
		self.dialog:Destroy()
		self.dialog = nil
	end
	GuiService.SelectedObject = nil
end

local function build(self: any)
	local entry = self.stack[#self.stack]
	tear(self)
	if not entry then
		self.app.state:fire("screens", nil)
		return
	end
	local stage = self.app.stage
	local portrait = stage.portrait
	local width = math.min(stage.width - 12, 880)
	local height = math.min(stage.height - (if portrait then stage.topInset + 20 else 12), if portrait then 760 else 500)
	self.spot = { width = width, top = if portrait then stage.height - 8 - height else (stage.height - height) / 2 }
	local shade = Ui.make("TextButton", { Name = "Shade", BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.55, BorderSizePixel = 0, AutoButtonColor = false, Text = "", Size = UDim2.fromScale(1, 1), Selectable = false }, stage.windows)
	local root = Ui.panel(shade, UDim2.fromOffset(width, height), UDim2.new(0.5, 0, if portrait then 1 else 0.5, if portrait then -8 else 0), Theme.Ink, 0, 18)
	root.AnchorPoint = Vector2.new(0.5, if portrait then 1 else 0.5)
	root.Name = "Window"
	Ui.stroke(root, Theme.Mint, 3)
	-- Header
	local header = Ui.box(root, UDim2.new(1, 0, 0, HEADER))
	header.Name = "Header"
	if #self.stack > 1 then
		Ui.button(header, "", UDim2.fromOffset(48, 48), UDim2.fromOffset(5, 3), {
			glyph = "back",
			onTap = function()
				self:back()
			end,
		}).Name = "Back"
	end
	local left = if #self.stack > 1 then 60 else 16
	local title = Ui.text(header, Locale.t("Screen." .. entry.id), UDim2.new(1, -left - 236, 1, -14), UDim2.fromOffset(left, 7), { px = 22, bold = true })
	title.Name = "Title"
	local purse = Ui.panel(header, UDim2.fromOffset(170, 34), UDim2.new(1, -62, 0, 10), Theme.InkSoft, 0, 10)
	purse.AnchorPoint = Vector2.new(1, 0)
	Ui.Glyph.draw("coin", Theme.Brass, { Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(7, 8), Parent = purse })
	local coins = Ui.text(purse, "", UDim2.fromOffset(70, 24), UDim2.fromOffset(29, 5), { px = 15, bold = true })
	Ui.Glyph.draw("dust", Theme.Violet, { Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(104, 9), Parent = purse })
	local dust = Ui.text(purse, "", UDim2.fromOffset(46, 24), UDim2.fromOffset(123, 5), { px = 13, bold = true })
	Ui.button(header, "", UDim2.fromOffset(48, 48), UDim2.new(1, -6, 0, 3), {
		glyph = "close",
		glyphSize = 18,
		style = "danger",
		anchor = Vector2.new(1, 0),
		onTap = function()
			self:close()
		end,
	}).Name = "Close"
	local body = Ui.box(root, UDim2.new(1, -16, 1, -HEADER - 10), UDim2.fromOffset(8, HEADER))
	body.Name = "Body"
	self.window = { root = shade, body = body, coins = coins, dust = dust }
	self:headline()
	local window: Window = {
		width = width - 16,
		height = height - HEADER - 10,
		portrait = portrait,
		args = entry.args or {},
		title = function(text: string)
			Ui.setText(title, text)
		end,
	}
	local draw = require(Manager.Modules[entry.id]) :: any
	self.current = draw(self.app, body, window)
	self.dirty = false
	self.openedAt = os.clock()
	local refresh = self.current.refresh :: (() -> ())?
	if refresh then
		refresh()
	end
	if self.app.input and self.app.input.kind == "gamepad" then
		Ui.focus(body)
	end
	self.app.state:fire("screens", entry.id)
end

function Manager.headline(self: any)
	if self.window then
		Ui.setText(self.window.coins, Format.short(self.app.state:coins(), Locale.Language))
		Ui.setText(self.window.dust, Format.short(self.app.state.wallet.dust, Locale.Language))
	end
end

function Manager.open(self: any, id: string, args: any)
	local top = self.stack[#self.stack]
	if top and top.id == id then
		top.args = args
	else
		table.insert(self.stack, { id = id, args = args })
		if #self.stack > 8 then
			table.remove(self.stack, 1)
		end
	end
	build(self)
end

-- Replaces the arguments of the current screen, so Back and a rotation return to the same tab.
function Manager.remember(self: any, args: any)
	local top = self.stack[#self.stack]
	if top then
		top.args = args
	end
end

function Manager.back(self: any)
	if self.dialog then
		self.dialog:Destroy()
		self.dialog = nil
		return
	end
	if #self.stack == 0 then
		return
	end
	table.remove(self.stack)
	build(self)
end

function Manager.close(self: any)
	self.stack = {}
	tear(self)
	self.app.state:fire("screens", nil)
end

function Manager.toggleHome(self: any)
	if self:isOpen() then
		self:close()
	else
		self:open("home")
	end
end

function Manager.rebuild(self: any)
	if #self.stack > 0 then
		build(self)
	end
end

-- Confirmation with plain facts. `lines` are { text, tone } rows.
function Manager.confirm(self: any, options: { title: string, lines: { { any } }, yes: string, tone: string?, onYes: () -> () })
	if self.dialog then
		self.dialog:Destroy()
	end
	local stage = self.app.stage
	local width = math.min(440, stage.width - 24)
	local height = math.min(stage.height - 20, 128 + math.min(8, #options.lines) * 26)
	local shade = Ui.make("TextButton", { Name = "Confirm", BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.35, BorderSizePixel = 0, AutoButtonColor = false, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 50, Selectable = false }, stage.windows)
	local panel = Ui.panel(shade, UDim2.fromOffset(width, height), UDim2.fromScale(0.5, 0.5), Theme.InkSoft, 0, 16)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	Ui.stroke(panel, if options.tone == "danger" then Theme.Danger else Theme.Brass, 3)
	Ui.text(panel, options.title, UDim2.new(1, -28, 0, 30), UDim2.fromOffset(14, 10), { px = 19, bold = true })
	local list = Ui.scroll(panel, UDim2.new(1, -28, 1, -112), UDim2.fromOffset(14, 44))
	Ui.column(list, 2)
	local tones = { warn = Theme.Brass, bad = Theme.Danger, good = Theme.Mint, muted = Theme.Muted }
	for index, line in options.lines do
		Ui.text(list, line[1], UDim2.new(1, -8, 0, 24), nil, { px = 15, color = tones[line[2] or ""] or Theme.Text, order = index })
	end
	local function shut()
		if self.dialog == shade then
			self.dialog = nil
		end
		shade:Destroy()
	end
	Ui.button(panel, Locale.t("Common.Cancel"), UDim2.new(0.5, -18, 0, 50), UDim2.new(0, 14, 1, -60), { onTap = shut })
	local yes = Ui.button(panel, options.yes, UDim2.new(0.5, -18, 0, 50), UDim2.new(0.5, 4, 1, -60), {
		style = if options.tone == "danger" then "danger" else "primary",
		onTap = function()
			shut()
			options.onYes()
		end,
	})
	yes.Name = "Yes"
	self.dialog = shade
	if self.app.input and self.app.input.kind == "gamepad" then
		Ui.focus(panel)
	end
end

return Manager
