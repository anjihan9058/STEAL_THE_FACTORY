--!strict
-- The first ninety seconds: five short steps with an arrow on the ground. Closing it never loses the free producer.

local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local WorldLayout = require(Shared.WorldLayout)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)

local Theme = Ui.Theme
local Tutorial = {}
Tutorial.__index = Tutorial

local ARROWS = 6
type Step = { id: string, target: ((any) -> Vector3?)?, done: (any, number) -> boolean, button: string?, tap: ((any) -> ())? }

local function near(self: any, at: Vector3, reach: number): boolean
	local feet: Vector3? = self.app.body:position()
	return feet ~= nil and (Vector3.new(feet.X, 0, feet.Z) - Vector3.new(at.X, 0, at.Z)).Magnitude <= reach
end

local function lever(self: any): Vector3?
	local seat = self.app.state.seat
	if seat == 0 then
		return nil
	end
	local x, z = WorldLayout.practiceLever(seat)
	return Vector3.new(x, 0, z)
end

local function centre(_self: any): Vector3?
	return Vector3.zero
end

local STEPS: { Step } = {
	{
		id = "income",
		done = function(_self: any, seconds: number): boolean
			return seconds > 5
		end,
	},
	{
		id = "practice",
		target = lever,
		done = function(self: any): boolean
			local flags = self.app.state.parts.flags
			return flags ~= nil and flags.practiceClaimed == true
		end,
	},
	{
		id = "walk",
		target = centre,
		done = function(self: any): boolean
			return near(self, Vector3.zero, Config.World.AltarRadius + 7)
		end,
	},
	{
		id = "capture",
		target = centre,
		done = function(self: any): boolean
			return self.rewarded == true
		end,
	},
	{
		id = "reward",
		done = function(self: any, seconds: number): boolean
			return (self.rewarded == true and seconds > 6) or (self.app.state.parts.upgrades or {}).slots == Config.Economy.StartSlots + 1
		end,
		button = "Tutorial.BuySlot",
		tap = function(self: any)
			self.app.screens:open("upgrade")
		end,
	},
}

function Tutorial.new(app: any)
	local self = setmetatable({
		app = app,
		index = 0,
		since = 0,
		captured = false,
		rewarded = false,
		arrows = {} :: { Part },
		leadTo = nil :: Vector3?,
		leadUntil = 0,
	}, Tutorial)
	local card = Ui.panel(app.stage.hud, UDim2.fromOffset(300, 74), nil, Theme.Ink, 0.06, 14)
	card.Name = "Tutorial"
	card.Visible = false
	Ui.stroke(card, Theme.Mint, 3)
	self.card = card
	self.count = Ui.text(card, "", UDim2.fromOffset(44, 18), UDim2.fromOffset(12, 7), { px = 13, color = Theme.Mint, bold = true })
	self.text = Ui.text(card, "", UDim2.new(1, -96, 1, -30), UDim2.fromOffset(12, 25), { px = 16, bold = true, valign = "top" })
	self.skip = Ui.button(card, "", UDim2.fromOffset(72, 48), UDim2.new(1, -6, 0, 6), {
		px = 14,
		anchor = Vector2.new(1, 0),
		onTap = function()
			self:close("skip")
		end,
	})
	self.skip.Name = "Skip"
	self.act = Ui.button(card, "", UDim2.new(1, -20, 0, 48), UDim2.new(0, 10, 1, -54), {
		style = "primary",
		px = 15,
		onTap = function()
			local step = STEPS[self.index]
			if step and step.tap then
				step.tap(self)
			end
		end,
	})
	app.stage:onLayout(function()
		self:layout()
	end)
	app.state:on("present:captured", function(a: any)
		if a.seat == app.state.seat then
			self.captured = true
		end
	end)
	app.state:on("present:rewarded", function()
		self.rewarded = true
	end)
	app.animator:onStep(function(now: number)
		self:step(now)
	end)
	return self
end

function Tutorial.layout(self: any)
	local stage = self.app.stage
	if stage.portrait then
		self.card.Position = UDim2.new(0.5, -math.min(stage.width - 24, 340) / 2, 0, stage.topInset + 172)
		self.card.Size = UDim2.fromOffset(math.min(stage.width - 24, 340), self.card.Size.Y.Offset)
	else
		self.card.Position = UDim2.fromOffset(8, stage.topInset + 84)
		self.card.Size = UDim2.fromOffset(290, self.card.Size.Y.Offset)
	end
end

function Tutorial.open(self: any)
	self.index = 0
	self.captured, self.rewarded = false, false
	self.app.tutorialOpen = true
	self:advance()
end

function Tutorial.advance(self: any)
	self.index += 1
	self.since = os.clock()
	local step = STEPS[self.index]
	if not step then
		self:close("done")
		return
	end
	self:paint()
end

function Tutorial.paint(self: any)
	local step = STEPS[self.index]
	if not step then
		return
	end
	self.card.Visible = true
	Ui.setText(self.count, self.index .. "/" .. #STEPS)
	Ui.setText(self.text, Locale.t("Tutorial." .. step.id))
	Ui.enable(self.skip, true, Locale.t("Tutorial.Skip"))
	self.act.Visible = step.button ~= nil
	if step.button then
		Ui.enable(self.act, true, Locale.t(step.button))
	end
	self.card.Size = UDim2.fromOffset(self.card.Size.X.Offset, if step.button then 132 else 84)
	self.text.Size = UDim2.new(1, -96, 0, 52)
end

function Tutorial.close(self: any, how: string)
	if self.index == 0 and not self.app.tutorialOpen then
		return
	end
	self.index = 0
	self.app.tutorialOpen = false
	self.card.Visible = false
	for _, arrow in self.arrows do
		arrow.Transparency = 1
	end
	self.app.net:manage("tutorial", { key = how })
	self.app.toast.show(Locale.t(if how == "skip" then "Tutorial.Skipped" else "Tutorial.Done"), "good")
end

-- Chevrons on the floor from my feet towards the goal, in my colour.
local function guide(self: any, goal: Vector3?, now: number)
	local feet: Vector3? = self.app.body:position()
	local shown = goal ~= nil and feet ~= nil
	if shown and #self.arrows == 0 then
		for _ = 1, ARROWS do
			local part = Instance.new("WedgePart")
			part.Name = "GuideArrow"
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
			part.Size = Vector3.new(1.8, 0.16, 1.5)
			part.Material = Enum.Material.Neon
			part.Parent = self.app.worldFolder or Workspace
			table.insert(self.arrows, part :: any)
		end
	end
	local tint = Ui.seatColor(self.app.state.seat)
	for index, arrow in self.arrows do
		if shown and goal and feet then
			local line = Vector3.new(goal.X - feet.X, 0, goal.Z - feet.Z)
			local length = line.Magnitude
			local along = 4 + ((index - 1) + now * 1.4 % 1) * 2.6
			if along < length - 2 then
				local at = Vector3.new(feet.X, 0.35, feet.Z) + line.Unit * along
				arrow.CFrame = CFrame.lookAt(at, at - line.Unit)
				arrow.Color = tint
				arrow.Transparency = 0.15 + (index / ARROWS) * 0.5
			else
				arrow.Transparency = 1
			end
		else
			arrow.Transparency = 1
		end
	end
end

-- Shows the way to one place for a while, outside the first steps.
function Tutorial.lead(self: any, goal: Vector3, seconds: number)
	if self.index == 0 then
		self.leadTo, self.leadUntil = goal, os.clock() + seconds
	end
end

function Tutorial.step(self: any, now: number)
	local step = STEPS[self.index]
	if not step then
		local goal: Vector3? = self.leadTo
		if goal then
			if os.clock() > self.leadUntil or near(self, goal, 8) then
				self.leadTo = nil
			end
			guide(self, if self.app.screens:isOpen() then nil else self.leadTo, now)
		end
		return
	end
	if step.done(self, now - self.since) then
		if step.id ~= "income" then
			self.app.sound:play("connect")
		end
		self:advance()
		step = STEPS[self.index]
		if not step then
			return
		end
	end
	-- Windows cover the card, so it waits behind them.
	local covered = self.app.screens:isOpen()
	Ui.show(self.card, not covered and not (self.app.hud and self.app.hud.expanded))
	guide(self, if step.target and not covered then step.target(self) else nil, now)
end

return Tutorial
