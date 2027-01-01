--!strict
-- Short messages: toasts, big banners and sound captions.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)

local Theme = Ui.Theme
local Notices = {}
Notices.__index = Notices

local TONES = { good = Theme.Mint, warn = Theme.Orange, bad = Theme.Danger, plain = Theme.Cyan }
local MAX_TOASTS = 3

function Notices.new(app: any)
	local stage = app.stage
	local self = setmetatable({
		app = app,
		toasts = {} :: { any },
		list = Ui.box(stage.top, UDim2.fromOffset(340, 120), UDim2.new(0.5, 0, 0, 132), Vector2.new(0.5, 0)),
		banner = nil :: any,
		bannerToken = 0,
		caption = nil :: any,
		captionToken = 0,
		lastText = "",
		lastAt = 0,
	}, Notices)
	self.list.Name = "Toasts"
	self.list.ZIndex = 8
	local banner = Ui.panel(stage.hud, UDim2.fromOffset(420, 44), UDim2.new(0.5, 0, 0, 84), Theme.Ink, 0.15)
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Visible = false
	banner.ZIndex = 7
	self.bannerEdge = Ui.stroke(banner, Theme.Brass, 3)
	self.bannerText = Ui.text(banner, "", UDim2.new(1, -20, 1, -8), UDim2.fromOffset(10, 4), { px = 22, align = "center", bold = true })
	self.banner = banner
	local caption = Ui.panel(stage.hud, UDim2.fromOffset(190, 24), UDim2.new(0.5, 0, 1, -112), Theme.Ink, 0.3, 8)
	caption.Name = "Caption"
	caption.AnchorPoint = Vector2.new(0.5, 1)
	caption.Visible = false
	Ui.Glyph.draw("sound", Theme.Muted, { Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(7, 5), Parent = caption })
	self.captionText = Ui.text(caption, "", UDim2.new(1, -32, 1, -4), UDim2.fromOffset(26, 2), { px = 13 })
	self.caption = caption
	app.state:on("caption", function(text: string)
		self:showCaption(text)
	end)
	app.state:on("present:toast", function(a: any)
		local args = a.args
		self:show(Locale.t(a.key, args), a.tone)
	end)
	stage:onLayout(function()
		-- In landscape the banner stays between the wallet and the menu button.
		local width = math.min(420, stage.width - (if stage.portrait then 24 else 380))
		banner.Size = UDim2.fromOffset(width, 44)
		banner.Position = UDim2.new(0.5, 0, 0, if stage.portrait then 150 else 92)
		self:place()
		caption.Position = UDim2.new(0.5, 0, 1, if stage.portrait then -250 else -112)
	end)
	return self
end

-- Toasts sit under the banner. While the first-steps card is open in landscape they move to its right.
function Notices.place(self: any)
	local stage = self.app.stage
	local width = math.min(340, stage.width - 24)
	local top = (if stage.portrait then 150 else 92) + 50
	local shift = 0
	if self.app.tutorialOpen then
		if stage.portrait then
			top += 120
		else
			shift = math.max(0, 306 + width / 2 - stage.width / 2)
		end
	end
	self.list.Size = UDim2.fromOffset(width, 120)
	self.list.Position = UDim2.new(0.5, shift, 0, top)
end

local function restack(self: any)
	for index, toast in self.toasts do
		toast.Position = UDim2.fromOffset(0, (index - 1) * 38)
	end
end

function Notices.show(self: any, text: string, tone: string?)
	local now = os.clock()
	if text == self.lastText and now - self.lastAt < 1.5 then
		return
	end
	self.lastText, self.lastAt = text, now
	self:place()
	while #self.toasts >= MAX_TOASTS do
		(table.remove(self.toasts, 1) :: Instance):Destroy()
	end
	local toast = Ui.panel(self.list, UDim2.new(1, 0, 0, 34), nil, Theme.Ink, 0.12, 9)
	local color = TONES[tone or "plain"] or Theme.Cyan
	local bar = Ui.panel(toast, UDim2.new(0, 5, 1, -12), UDim2.fromOffset(6, 6), color, 0, 3)
	bar.Name = "Tone"
	Ui.text(toast, text, UDim2.new(1, -28, 1, -6), UDim2.fromOffset(18, 3), { px = 15 })
	table.insert(self.toasts, toast)
	restack(self)
	task.delay(3.4, function()
		local index = table.find(self.toasts, toast)
		if index then
			table.remove(self.toasts, index)
			toast:Destroy()
			restack(self)
		end
	end)
end

function Notices.code(self: any, code: string?)
	self:show(Locale.code(code), "warn")
end

function Notices.announce(self: any, text: string, seconds: number, tone: string?)
	self.bannerToken += 1
	local token = self.bannerToken
	Ui.setText(self.bannerText, text)
	self.bannerEdge.Color = TONES[tone or "plain"] or Theme.Brass
	self.banner.Visible = true
	task.delay(seconds, function()
		if self.bannerToken == token then
			self.banner.Visible = false
		end
	end)
end

function Notices.showCaption(self: any, text: string)
	self.captionToken += 1
	local token = self.captionToken
	Ui.setText(self.captionText, text)
	self.caption.Visible = true
	task.delay(1.4, function()
		if self.captionToken == token then
			self.caption.Visible = false
		end
	end)
end

return Notices
