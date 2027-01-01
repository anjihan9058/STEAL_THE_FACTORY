--!strict
-- The play screen: prize and timer, my ten cells, leaders, wallet, action buttons and event status.

local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalogs = require(Shared.Catalogs)
local Balance = require(Shared.Balance)
local Format = require(Shared.Format)
local Locale = require(Shared.Locale)
local Prefs = require(script.Parent.Parent.Accessibility.Prefs)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Cards = require(script.Parent.Parent.Ui.Cards)

local Theme = Ui.Theme
local Glyph = Ui.Glyph
local Hud = {}
Hud.__index = Hud

local CELLS = Config.Capture.Cells

function Hud.new(app: any)
	local self = setmetatable({
		app = app,
		root = app.stage.hud,
		expanded = false,
		rotateSeen = 0,
		rotateAt = 0,
		stepAt = 0,
		recallReady = 0,
		actions = {} :: { [string]: any },
		pressed = {} :: { [string]: any },
		hitUntil = 0,
	}, Hud)
	self:buildPrize()
	self:buildWallet()
	self:buildCells()
	self:buildActions()
	self:buildBoss()
	self:buildChoice()
	self:buildStatus()
	app.stage:onLayout(function()
		self:layout()
	end)
	local state = app.state
	state:on("round", function()
		self:refreshRound()
	end)
	state:on("wallet", function()
		self:refreshWallet()
	end)
	state:on("private", function()
		self:refreshWallet()
	end)
	state:on("roundState", function(round: any)
		self:announceState(round)
	end)
	state:on("present:gearChoice", function(a: any)
		self:openChoice(a)
	end)
	state:on("present:recallDone", function(a: any)
		if a.seat == state.seat then
			self.recallReady = os.clock() + Config.Recall.CooldownMs / 1_000
		end
	end)
	state:on("present:youDown", function(a: any)
		app.toast.show(Locale.t("Hud.Down", { name = app.botName(a.by or ""), seat = a.seat or 0 }), "bad")
	end)
	state:on("present:eventAnnounced", function(a: any)
		app.toast.banner(Locale.t("Event." .. a.name) .. " · " .. Locale.t("EventInfo." .. a.name), 4, "plain")
		app.sound:play("warning", 0.6)
	end)
	state:on("present:weapon", function(a: any)
		if a.seat == state.seat then
			local weapon = Catalogs.weapon(a.weapon)
			if weapon then
				app.toast.show(Locale.t("Hud.Weapon", { name = Locale.pick(weapon.nameKo, weapon.nameEn), n = a.uses }), "good")
			end
		end
	end)
	state:on("present:chaosSwap", function()
		app.toast.show(Locale.t("Hud.ChaosSwap"), "plain")
	end)
	state:on("present:aidUsed", function(a: any)
		if a.seat == state.seat then
			app.toast.show(Locale.t("Hud.AidUsed"), "good")
		end
	end)
	state:on("present:pvpWarning", function(a: any)
		app.toast.banner(Locale.t("Hud.PvpSoon", { s = math.ceil(a.ms / 1_000) }), a.ms / 1_000, "warn")
	end)
	state:on("present:bossCore", function(a: any)
		app.toast.banner(Locale.t("Boss.Core", { s = math.ceil(a.ms / 1_000) }), a.ms / 1_000, "good")
	end)
	state:on("present:bossEnd", function(a: any)
		app.toast.banner(Locale.t(if a.won then "Boss.Won" else "Boss.Lost"), 4, if a.won then "good" else "warn")
	end)
	state:on("holdTarget", function()
		self:refreshHold()
	end)
	state:on("holdEnd", function(_target: any, success: boolean, code: string?)
		if not success and code and code ~= "released" then
			self.hitUntil = os.clock() + 0.8
		end
		self:refreshHold()
	end)
	state:on("inputKind", function()
		self:refreshHints()
	end)
	Prefs.LanguageChanged:Connect(function()
		self:refreshHints()
		self:refreshRound()
		self:refreshWallet()
	end)
	app.animator:onStep(function(now: number)
		self:step(now)
	end)
	self:refreshHints()
	self:replaceJump()
	return self
end

-- Prize --------------------------------------------------------------------------------------------------------

function Hud.buildPrize(self: any)
	local card = Ui.make("TextButton", { Name = "Prize", BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.08, BorderSizePixel = 0, AutoButtonColor = false, Text = "", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(310, 62) }, self.root)
	Ui.corner(card, 14)
	local edge = Ui.stroke(card, Theme.Slate, 3)
	local prize: any = { card = card, edge = edge }
	prize.view = Ui.picture(card, "producer", "F01", nil, UDim2.fromOffset(54, 54), UDim2.fromOffset(5, 4))
	prize.name = Ui.text(card, "", UDim2.new(1, -150, 0, 22), UDim2.fromOffset(64, 5), { px = 16, bold = true })
	prize.tier = Cards.tierChip(card, "common", UDim2.fromOffset(62, 17), UDim2.fromOffset(64, 29))
	prize.sub = Ui.text(card, "", UDim2.new(1, -216, 0, 17), UDim2.fromOffset(131, 29), { px = 12, color = Theme.Muted })
	prize.time = Ui.text(card, "", UDim2.fromOffset(74, 30), UDim2.new(1, -8, 0, 3), { px = 27, align = "right", bold = true, anchor = Vector2.new(1, 0) })
	prize.badge = Ui.badge(card, 1, 22, UDim2.new(1, -8, 0, 33), Vector2.new(1, 0))
	prize.owner = Ui.text(card, "", UDim2.fromOffset(64, 18), UDim2.new(1, -33, 0, 35), { px = 13, align = "right", bold = true, anchor = Vector2.new(1, 0) })
	local track, setTime = Ui.meter(card, UDim2.new(1, -128, 0, 5), UDim2.new(0, 64, 1, -9), Theme.Cyan)
	prize.track, prize.setTime = track, setTime
	card.Activated:Connect(function()
		local round = self.app.state.round
		if round and round.prizes[1] then
			self.app.screens:open("dex", { id = round.prizes[1].catalogId })
		end
	end)
	self.prize = prize
end

local STATE_COLORS: { [string]: Color3 } = { Contest = Theme.Mint, Recovery = Theme.Orange, Preview = Theme.Cyan, Boss = Theme.Danger }

function Hud.refreshRound(self: any)
	local state = self.app.state
	local round = state.round
	if not round then
		return
	end
	local prize = self.prize
	local shown = round.prizes[1]
	Ui.show(prize.view, shown ~= nil)
	Ui.show(prize.tier, shown ~= nil)
	if shown then
		Ui.setPicture(prize.view, "producer", shown.catalogId, shown.mutation)
		local name = Cards.title({ catalogId = shown.catalogId, stars = 1, mutation = shown.mutation })
		if #round.prizes > 1 then
			name = Locale.t("Hud.Jackpot", { name = name, n = #round.prizes - 1 })
		end
		Ui.setText(prize.name, name)
		Cards.setTier(prize.tier, shown.tier)
		local sub = Cards.rate(Cards.itemRate({ catalogId = shown.catalogId, stars = 1, mutation = shown.mutation }))
		if self:legendaryCapped(shown.tier) then
			sub = Locale.t("Hud.CapShards", { n = Balance.overflowShards(shown.catalogId), s = Format.clock(self:legendaryLeft()) })
		end
		Ui.setText(prize.sub, sub)
	else
		Ui.setText(prize.name, Locale.t("Round." .. round.state))
		Ui.setText(prize.sub, "")
	end
	prize.edge.Color = if round.owner > 0 then Ui.seatColor(round.owner) else (STATE_COLORS[round.state] or Theme.Slate)
	Ui.show(prize.badge, round.owner > 0)
	if round.owner > 0 then
		Ui.setBadge(prize.badge, round.owner)
	end
	self:refreshCells()
	self:refreshBoss()
	self:refreshStatus()
	self:refreshActions()
end

-- Three legendary-or-better wins in ten minutes switch further ones to shards. Shown before anyone fights for it.
function Hud.legendaryLeft(self: any): number
	local limits = self.app.state.parts.limits
	local wins = if limits then limits.legendary or {} else {}
	local utc = self.app.state:utcNow()
	local recent = {}
	for _, at in wins do
		if utc - at < Config.Rewards.LegendaryWindowSec then
			table.insert(recent, at)
		end
	end
	table.sort(recent)
	if #recent < Config.Rewards.LegendaryCap then
		return 0
	end
	return math.max(0, recent[#recent - Config.Rewards.LegendaryCap + 1] + Config.Rewards.LegendaryWindowSec - utc)
end

function Hud.legendaryCapped(self: any, tier: string): boolean
	return (tier == "legendary" or tier == "mythic" or tier == "secret") and self:legendaryLeft() > 0
end

function Hud.announceState(self: any, round: any)
	local toast = self.app.toast
	if round.state == "Recovery" then
		toast.banner(Locale.t("Recovery.Open"), 4, "warn")
		self.app.sound:play("recovery")
	elseif round.state == "Contest" then
		local kind = round.kind
		if kind ~= "regular" and kind ~= "none" then
			toast.banner(Locale.t("Kind." .. kind), 3, "plain")
		end
	elseif round.state == "Stopped" then
		toast.banner(Locale.t("Round.Stopped"), 4, "warn")
	end
end

-- Wallet ---------------------------------------------------------------------------------------------------------

function Hud.buildWallet(self: any)
	local card = Ui.make("TextButton", { Name = "Wallet", BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.12, BorderSizePixel = 0, AutoButtonColor = false, Text = "", Size = UDim2.fromOffset(176, 52) }, self.root)
	Ui.corner(card, 12)
	Glyph.draw("coin", Theme.Brass, { Size = UDim2.fromOffset(22, 22), Position = UDim2.fromOffset(8, 5), Parent = card })
	local wallet: any = { card = card }
	wallet.coins = Ui.text(card, "0", UDim2.fromOffset(136, 24), UDim2.fromOffset(35, 4), { px = 20, bold = true })
	wallet.rate = Ui.text(card, "", UDim2.fromOffset(84, 18), UDim2.fromOffset(10, 30), { px = 13, color = Theme.Brass })
	Glyph.draw("dust", Theme.Violet, { Size = UDim2.fromOffset(15, 15), Position = UDim2.fromOffset(98, 31), Parent = card })
	wallet.dust = Ui.text(card, "0", UDim2.fromOffset(54, 18), UDim2.fromOffset(117, 30), { px = 14, bold = true })
	card.Activated:Connect(function()
		self.app.screens:open("income")
	end)
	self.wallet = wallet
	self.people = Ui.text(self.root, "", UDim2.fromOffset(176, 16), nil, { px = 12, color = Theme.Text, stroke = true })
	self.people.Name = "People"
	self.goal = Ui.make("TextButton", { Name = "Goal", BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.25, BorderSizePixel = 0, AutoButtonColor = false, Text = "", Size = UDim2.fromOffset(176, 48), Visible = false }, self.root)
	Ui.corner(self.goal, 9)
	Glyph.draw("pin", Theme.Cyan, { Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(7, 16), Parent = self.goal })
	self.goalText = Ui.text(self.goal, "", UDim2.new(1, -34, 1, -6), UDim2.fromOffset(28, 3), { px = 13 })
	self.goal.Activated:Connect(function()
		local goals = self.app.state.parts.goals
		local id = goals and (goals.craftGoal or goals.tracked)
		if id then
			self.app.screens:open("dex", { id = id })
		end
	end)
	self.menu = Ui.button(self.root, Locale.t("Menu.Title"), UDim2.fromOffset(64, 56), nil, {
		glyph = "home",
		stack = true,
		style = "primary",
		px = 12,
		glyphSize = 20,
		anchor = Vector2.new(1, 0),
		onTap = function()
			self.app.screens:toggleHome()
		end,
	})
	self.menu.Name = "Menu"
	local dot = Ui.panel(self.menu, UDim2.fromOffset(20, 20), UDim2.new(1, 4, 0, -6), Theme.Danger, 0, 10)
	dot.AnchorPoint = Vector2.new(1, 0)
	dot.ZIndex = 3
	self.menuDot = dot
	self.menuCount = Ui.text(dot, "", UDim2.fromScale(1, 1), nil, { px = 12, align = "center", bold = true, color = Theme.Ink })
end

function Hud.refreshWallet(self: any)
	local state = self.app.state
	local wallet = self.wallet
	Ui.setText(wallet.dust, Format.short(state.wallet.dust, Locale.Language))
	local paused = state.readOnly or state.status == "paused"
	Ui.setText(wallet.rate, if paused then Locale.t("Save.Pending") else "+" .. Cards.rate(state.wallet.rate), if paused then Theme.Orange else Theme.Brass)
	local waiting = #(state.parts.inbox or {})
	Ui.show(self.menuDot, waiting > 0)
	Ui.setText(self.menuCount, if waiting > 99 then "99" else tostring(waiting))
	local goals = state.parts.goals
	local id = goals and (goals.craftGoal or goals.tracked)
	local cost = if id then Balance.shardCost(id) else nil
	Ui.show(self.goal, id ~= nil and not self.app.stage.portrait and not self.app.tutorialOpen)
	if id then
		Ui.setText(self.goalText, if cost then Locale.t("Hud.Goal", { name = Cards.name(id), have = state:shards(id), need = cost }) else Cards.name(id))
	end
end

-- My cells and the leaders ----------------------------------------------------------------------------------------------

function Hud.buildCells(self: any)
	local board = Ui.box(self.root, UDim2.fromOffset(316, 62), nil, Vector2.new(0.5, 1))
	board.Name = "Cells"
	local cells: any = { board = board, cells = {}, chips = {} }
	local back = Ui.panel(board, UDim2.new(1, 0, 0, 30), UDim2.new(0, 0, 1, -30), Theme.Ink, 0.12, 10)
	cells.back = back
	cells.badge = Ui.badge(back, 1, 24, UDim2.fromOffset(4, 3))
	local strip = Ui.box(back, UDim2.new(1, -112, 0, 18), UDim2.fromOffset(34, 6))
	for index = 1, CELLS do
		local cell = Ui.panel(strip, UDim2.new(1 / CELLS, -3, 1, 0), UDim2.fromScale((index - 1) / CELLS, 0), Theme.Slate, 0, 4)
		local fill = Ui.panel(cell, UDim2.fromScale(0, 1), nil, Theme.Brass, 0, 4)
		fill.Name = "Fill"
		cells.cells[index] = fill
	end
	cells.value = Ui.text(back, "0.0", UDim2.fromOffset(72, 22), UDim2.new(1, -6, 0, 4), { px = 16, align = "right", bold = true, anchor = Vector2.new(1, 0) })
	-- Three leaders; the button opens all eight.
	for index = 1, 3 do
		local chip = Ui.panel(board, UDim2.fromOffset(78, 26), UDim2.fromOffset((index - 1) * 82, 2), Theme.Ink, 0.15, 8)
		cells.chips[index] = {
			root = chip,
			badge = Ui.badge(chip, 1, 20, UDim2.fromOffset(3, 3)),
			value = Ui.text(chip, "", UDim2.fromOffset(34, 20), UDim2.fromOffset(25, 3), { px = 14, bold = true }),
			bot = Glyph.draw("robot", Theme.Orange, { Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(60, 6), Parent = chip }),
		}
	end
	local more = Ui.button(board, Locale.t("Hud.All"), UDim2.fromOffset(66, 48), UDim2.new(1, 0, 0, -20), {
		px = 13,
		anchor = Vector2.new(1, 0),
		onTap = function()
			self.expanded = not self.expanded
			self:refreshCells()
		end,
	})
	cells.more = more
	self.cells = cells
	-- Everyone, with names and BOT marks
	local list = Ui.panel(self.root, UDim2.fromOffset(316, 226), nil, Theme.Ink, 0.06, 12)
	list.Name = "Standings"
	list.AnchorPoint = Vector2.new(0.5, 1)
	list.Visible = false
	self.rows = {}
	for index = 1, 8 do
		local row = Ui.box(list, UDim2.new(1, -16, 0, 25), UDim2.fromOffset(8, 8 + (index - 1) * 26))
		local _, set = Ui.meter(row, UDim2.fromOffset(84, 10), UDim2.new(1, -46, 0.5, -5), Theme.Mint)
		local meter = row:FindFirstChildOfClass("Frame")
		self.rows[index] = {
			root = row,
			badge = Ui.badge(row, index, 22, UDim2.fromOffset(0, 1)),
			name = Ui.text(row, "", UDim2.new(1, -168, 1, -4), UDim2.fromOffset(28, 2), { px = 14 }),
			set = set,
			meter = meter,
			value = Ui.text(row, "", UDim2.fromOffset(42, 20), UDim2.new(1, 0, 0, 2), { px = 14, align = "right", bold = true, anchor = Vector2.new(1, 0) }),
		}
	end
	for _, row in self.rows do
		local meter = row.root:GetChildren()[1]
		if meter and meter:IsA("Frame") then
			meter.Position = UDim2.new(1, -134, 0.5, -5)
		end
	end
	self.list = list
end

function Hud.refreshCells(self: any)
	local state = self.app.state
	local round = state.round
	local cells = self.cells
	if not round then
		return
	end
	local active = round.state == "Contest" or round.state == "Recovery" or round.state == "Resolve"
	Ui.show(cells.board, (active or self.expanded) and not self.choice.root.Visible)
	if state.seat > 0 then
		Ui.setBadge(cells.badge, state.seat)
	end
	local charge = state:charge(state.seat)
	local per = round.goal / CELLS
	local tint = Ui.seatColor(state.seat)
	for index, fill in cells.cells do
		local part = math.clamp((charge - (index - 1) * per) / per, 0, 1)
		fill.Size = UDim2.fromScale(part, 1)
		fill.BackgroundColor3 = tint
	end
	Ui.setText(cells.value, Format.seconds(charge) .. "/" .. math.floor(round.goal / 1_000))
	local standings = state:standings()
	for index, chip in cells.chips do
		local row = standings[index]
		Ui.show(chip.root, row ~= nil)
		if row then
			Ui.setBadge(chip.badge, row.seat)
			Ui.setText(chip.value, Format.seconds(row.charge))
			Ui.show(chip.bot, row.bot)
			chip.root.BackgroundColor3 = if row.seat == round.owner then Theme.Slate else Theme.Ink
		end
	end
	Ui.show(self.list, self.expanded)
	if self.expanded then
		for index, line in self.rows do
			local row = standings[index]
			Ui.show(line.root, row ~= nil)
			if row then
				Ui.setBadge(line.badge, row.seat)
				local name = state:nameOf(row.seat)
				Ui.setText(line.name, if row.bot then self.app.botName(name) .. " · BOT" else name, if row.seat == state.seat then Theme.Brass else Theme.Text)
				line.set(row.charge / round.goal, Ui.seatColor(row.seat))
				Ui.setText(line.value, Format.seconds(row.charge))
			end
		end
	end
end

-- Actions -----------------------------------------------------------------------------------------------------------------

local function actionButton(self: any, action: string, glyph: string, size: UDim2, style: string): any
	local button = Ui.button(self.root, "", size, nil, { style = style, anchor = Vector2.new(1, 1), radius = 18 })
	button.Name = "Action_" .. action
	button.Selectable = false
	local face = button:FindFirstChild("Face") :: Frame
	local entry: any = { root = button, face = face, size = size }
	local icon = if size.Y.Offset < 64 then 22 else 28
	-- The charge covers the face, the icon and the words stay above it.
	entry.icon = Glyph.draw(glyph, Theme.Buttons[style].text, { ZIndex = 3, Size = UDim2.fromOffset(icon, icon), Position = UDim2.new(0.5, 0, 0, if icon < 28 then 6 else 8), AnchorPoint = Vector2.new(0.5, 0), Parent = face })
	entry.text = Ui.text(face, "", UDim2.new(1, -8, 0, 16), UDim2.new(0, 4, 1, -20), { px = 13, align = "center", bold = true, color = Theme.Buttons[style].text, z = 3 })
	entry.hint = Ui.text(button, "", UDim2.fromOffset(34, 16), UDim2.fromOffset(6, -8), { px = 12, bold = true, stroke = true, color = Theme.Brass })
	entry.fill = Ui.make("Frame", { Name = "Charge", BackgroundColor3 = Theme.White, BackgroundTransparency = 0.55, BorderSizePixel = 0, Size = UDim2.fromScale(1, 0), Position = UDim2.fromScale(0, 1), AnchorPoint = Vector2.new(0, 1), ZIndex = 2 }, face)
	Ui.corner(entry.fill, 18)
	button.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			self.pressed[action] = input
			self.app.input:start(action)
		end
	end)
	self.actions[action] = entry
	return entry
end

function Hud.buildActions(self: any)
	actionButton(self, "attack", "bat", UDim2.fromOffset(78, 78), "primary")
	actionButton(self, "weapon", "sparkle", UDim2.fromOffset(66, 66), "plain")
	actionButton(self, "jump", "jump", UDim2.fromOffset(58, 58), "plain")
	local hold = actionButton(self, "hold", "hold", UDim2.fromOffset(112, 66), "good")
	hold.icon.Size = UDim2.fromOffset(24, 24)
	local recall = Ui.button(self.root, "", UDim2.fromOffset(48, 52), nil, {
		glyph = "recall",
		anchor = Vector2.new(0, 1),
		onTap = function()
			self.app.input:start("recall")
		end,
	})
	recall.Name = "Recall"
	self.recall = recall
	self.recallHint = Ui.text(recall, "", UDim2.fromOffset(40, 14), UDim2.new(0.5, 0, 0, -14), { px = 12, align = "center", bold = true, stroke = true, color = Theme.Brass, anchor = Vector2.new(0.5, 0) })
	self.weaponView = Ui.picture(self.actions.weapon.face, "weapon", "W01", nil, UDim2.fromOffset(44, 40), UDim2.new(0.5, -22, 0, 3))
	self.weaponView.Visible = false
	-- Large hold prompt in the middle
	local prompt = Ui.panel(self.root, UDim2.fromOffset(250, 40), nil, Theme.Ink, 0.12, 12)
	prompt.Name = "HoldPrompt"
	prompt.AnchorPoint = Vector2.new(0.5, 1)
	prompt.Visible = false
	self.promptText = Ui.text(prompt, "", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 4), { px = 17, align = "center", bold = true })
	local _, setPrompt = Ui.meter(prompt, UDim2.new(1, -20, 0, 7), UDim2.new(0, 10, 1, -12), Theme.Mint)
	self.setPrompt = setPrompt
	self.prompt = prompt
	-- A finger that slides off the button still releases it.
	UserInputService.InputEnded:Connect(function(input: InputObject)
		for action, began in self.pressed do
			if began == input then
				self.pressed[action] = nil
				self.app.input:stop(action)
			end
		end
	end)
end

function Hud.refreshHints(self: any)
	local input = self.app.input
	for action, entry in self.actions do
		Ui.setText(entry.hint, if input then input:hint(action) else "")
	end
	Ui.setText(self.recallHint, if input then input:hint("recall") else "")
	Ui.setText(self.actions.attack.text, Locale.t("Action.Attack"))
	Ui.setText(self.actions.jump.text, Locale.t("Action.Jump"))
	Ui.enable(self.menu, true, Locale.t("Menu.Title"))
	Ui.enable(self.cells.more, true, Locale.t("Hud.All"))
	self:refreshHold()
	self:refreshActions()
end

-- Our own jump button replaces the engine one, so nothing overlaps the hold button. The engine creates its button
-- late and shows it again after every respawn.
function Hud.replaceJump(self: any)
	local function hide(item: Instance)
		if item.Name == "JumpButton" and item:IsA("GuiObject") then
			item.Visible = false
			item:GetPropertyChangedSignal("Visible"):Connect(function()
				if item.Visible then
					item.Visible = false
				end
			end)
		end
	end
	local playerGui = self.app.player:WaitForChild("PlayerGui")
	for _, item in playerGui:GetDescendants() do
		hide(item)
	end
	playerGui.DescendantAdded:Connect(hide)
end

function Hud.refreshActions(self: any)
	local me = self.app.state:me()
	local entry = self.actions.weapon
	local weapon = if me and me.weapon then Catalogs.weapon(me.weapon) else nil
	Ui.show(self.weaponView, weapon ~= nil)
	Ui.show(entry.icon, weapon == nil)
	if weapon then
		Ui.setPicture(self.weaponView, "weapon", weapon.id, nil, 65)
		Ui.setText(entry.text, "×" .. tostring(me.uses))
	else
		Ui.setText(entry.text, Locale.t("Action.NoWeapon"))
	end
	Ui.enable(entry.root, weapon ~= nil)
	local boss = self.app.state.events.boss
	Ui.Glyph.set(self.actions.attack.icon, if boss then "bolt" else "bat", Theme.Buttons.primary.text)
	Ui.setText(self.actions.attack.text, Locale.t(if boss then "Action.Tool" else "Action.Attack"))
end

function Hud.refreshHold(self: any)
	local hold = self.app.hold
	if not hold then
		return
	end
	local target = hold.target
	local entry = self.actions.hold
	local label = if target then target.label else "Hold.None"
	Ui.setText(entry.text, Locale.t(label .. ".Short"))
	Ui.enable(entry.root, target ~= nil and target.ready)
	Ui.show(self.prompt, target ~= nil and not self.app.screens:isOpen())
	if target then
		local key = if self.app.input then self.app.input:hint("hold") else ""
		local text = Locale.t(label)
		if os.clock() < self.hitUntil then
			text = Locale.t("Hold.Broken")
		elseif key ~= "" and target.ready then
			text = "[" .. key .. "] " .. text
		end
		Ui.setText(self.promptText, text)
	end
end

-- Raid bar -----------------------------------------------------------------------------------------------------------------------

function Hud.buildBoss(self: any)
	local bar = Ui.panel(self.root, UDim2.fromOffset(360, 62), nil, Theme.Ink, 0.08, 14)
	bar.Name = "Boss"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Visible = false
	Ui.stroke(bar, Theme.Danger, 3)
	self.boss = {
		root = bar,
		name = Ui.text(bar, "", UDim2.new(1, -110, 0, 24), UDim2.fromOffset(12, 5), { px = 18, bold = true }),
		time = Ui.text(bar, "", UDim2.fromOffset(86, 24), UDim2.new(1, -12, 0, 5), { px = 20, align = "right", bold = true, anchor = Vector2.new(1, 0) }),
		value = nil :: any,
	}
	local _, set = Ui.meter(bar, UDim2.new(1, -24, 0, 18), UDim2.fromOffset(12, 34), Theme.Danger)
	self.boss.set = set
	self.boss.value = Ui.text(bar, "", UDim2.new(1, -24, 0, 18), UDim2.fromOffset(12, 34), { px = 14, align = "center", bold = true, z = 3 })
end

function Hud.refreshBoss(self: any)
	local boss = self.app.state.events.boss
	Ui.show(self.boss.root, boss ~= nil)
	Ui.show(self.prize.card, boss == nil)
	if boss then
		Ui.setText(self.boss.name, Locale.t("Boss.Name"))
		Ui.setText(self.boss.value, Format.group(math.max(0, boss.hp)) .. " / " .. Format.group(boss.maxHp))
		self.boss.set(boss.hp / boss.maxHp, if boss.core > 0 then Theme.Brass else Theme.Danger)
	end
end

-- Status line: event clock, coin rain, aid, save state ---------------------------------------------------------------------------------

function Hud.buildStatus(self: any)
	self.status = Ui.text(self.root, "", UDim2.fromOffset(310, 18), nil, { px = 13, align = "center", stroke = true, anchor = Vector2.new(0.5, 0) })
	self.status.Name = "Status"
	local tip = Ui.panel(self.root, UDim2.fromOffset(300, 52), nil, Theme.Ink, 0.1, 10)
	tip.Name = "RotateTip"
	tip.Visible = false
	self.rotateText = Ui.text(tip, "", UDim2.new(1, -68, 1, -8), UDim2.fromOffset(10, 4), { px = 14 })
	Ui.button(tip, "", UDim2.fromOffset(48, 48), UDim2.new(1, -2, 0, 2), {
		glyph = "close",
		glyphSize = 16,
		anchor = Vector2.new(1, 0),
		onTap = function()
			self.rotateClosed = true
			tip.Visible = false
		end,
	})
	self.rotateTip = tip
end

-- The hint to turn the phone stays for ten quiet seconds, then never comes back in this visit.
function Hud.stepRotateTip(self: any, now: number)
	local app = self.app
	local quiet = app.stage.portrait and not self.rotateClosed and not app.tutorialOpen and not app.screens:isOpen()
	quiet = quiet and not (app.result and app.result.root.Visible) and not (app.asks and app.asks.isOpen())
	if self.rotateTip.Visible then
		self.rotateSeen += now - self.rotateAt
		if self.rotateSeen > 10 then
			self.rotateClosed = true
			quiet = false
		end
	end
	self.rotateAt = now
	Ui.show(self.rotateTip, quiet == true)
end

function Hud.refreshStatus(self: any)
	local state = self.app.state
	local round = state.round
	local events = state.events
	local text, tint = "", Theme.Text
	local streak = if state.parts.limits then state.parts.limits.lossStreak or 0 else 0
	if state.status == "paused" then
		text, tint = Locale.t("Save.Paused"), Theme.Orange
	elseif (events.rain or 0) > 0 then
		text, tint = Locale.t("Hud.Rain", { s = math.ceil(events.rain / 1_000) }), Theme.Brass
	elseif round.state == "Recovery" then
		text, tint = Locale.t("Recovery.Info"), Theme.Orange
	elseif round.owner == state.seat and round.state == "Contest" and state.seat > 0 then
		text, tint = Locale.t("Capture.Remain", { s = Format.seconds(round.goal - state:charge(state.seat)) }), Theme.Brass
	elseif events.nextIn then
		text = Locale.t("Hud.NextEvent", { name = Locale.t("Event." .. (events.queued or events.next or "coinRain")), time = if events.queued then Locale.t("Hud.NextRound") else Format.clock(events.nextIn) })
		if streak >= 2 then
			text ..= " · " .. Locale.t("Hud.Streak", { n = streak })
		end
	end
	Ui.setText(self.status, text, tint)
	Ui.setText(self.people, Locale.t("Board.People", { humans = state.humans, bots = state.bots }) .. (if state.practice then " · " .. Locale.t("Hud.Private") else ""))
end

-- Gear choice ---------------------------------------------------------------------------------------------------------------------------

function Hud.buildChoice(self: any)
	local panel = Ui.panel(self.root, UDim2.fromOffset(330, 132), nil, Theme.Ink, 0.05, 14)
	panel.Name = "GearChoice"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Visible = false
	Ui.stroke(panel, Theme.Danger, 2)
	local choice: any = { root = panel, buttons = {} }
	choice.title = Ui.text(panel, "", UDim2.new(1, -24, 0, 22), UDim2.fromOffset(12, 6), { px = 16, align = "center", bold = true })
	for index, id in Config.Nodes.gear.Choices do
		local button = Ui.button(panel, "", UDim2.fromOffset(98, 92), UDim2.fromOffset(10 + (index - 1) * 106, 32), {
			onTap = function()
				self.app.net:manage("gearChoice", { key = id })
				panel.Visible = false
				self:refreshCells()
			end,
		})
		Ui.picture(button:FindFirstChild("Face"), "weapon", id, nil, UDim2.fromOffset(60, 46), UDim2.fromOffset(19, 4), 65)
		choice.buttons[index] = { root = button, id = id, name = Ui.text(button:FindFirstChild("Face"), "", UDim2.new(1, -8, 0, 30), UDim2.new(0, 4, 1, -34), { px = 13, align = "center", bold = true }) }
	end
	self.choice = choice
	self.choiceUntil = 0
end

function Hud.openChoice(self: any, a: any)
	self.choiceUntil = os.clock() + a.ms / 1_000
	for _, entry in self.choice.buttons do
		local weapon = Catalogs.weapon(entry.id)
		if weapon then
			Ui.setText(entry.name, Locale.pick(weapon.nameKo, weapon.nameEn) .. " ×" .. math.ceil(weapon.uses / 2))
		end
	end
	self.choice.root.Visible = true
	self:refreshHold()
	self:refreshCells()
end

-- Frame updates ---------------------------------------------------------------------------------------------------------------------------

function Hud.step(self: any, now: number)
	-- Bars that must feel immediate update every frame; the rest follows ten times a second.
	local hold = self.app.hold
	local progress = if hold then hold:progress() else nil
	local entry = self.actions.hold
	entry.fill.Size = UDim2.fromScale(1, progress or 0)
	self.setPrompt(progress or 0)
	if now < self.stepAt then
		return
	end
	self.stepAt = now + 0.1
	self:stepRotateTip(now)
	-- The first-steps card and the open standings need the place of this button.
	Ui.show(self.recall, not self.app.tutorialOpen and not (self.expanded and self.app.stage.portrait))
	local state = self.app.state
	local round = state.round
	Ui.setText(self.wallet.coins, Format.short(state:coins(), Locale.Language))
	if round then
		local left = state:remaining()
		Ui.setText(self.prize.time, if left > 0 then Format.seconds(left) else "", if left < 5_000 and round.state == "Contest" then Theme.Danger else Theme.Text)
		local full = if round.state == "Contest" then Config.Round.ContestMs elseif round.state == "Recovery" then Config.Round.RecoveryMs else Config.Round.PreviewMs
		self.prize.setTime(left / full, STATE_COLORS[round.state] or Theme.Slate)
		local lock = math.max(0, round.lock - (os.clock() - state.roundAt) * 1_000)
		Ui.setText(self.prize.owner, if round.owner == 0 then "" elseif lock > 0 then Locale.t("Hud.Lock", { s = Format.seconds(lock) }) else Locale.t("Hud.Open"), if lock > 0 then Theme.Muted else Theme.Mint)
		if round.owner == state.seat and state.seat > 0 then
			self:refreshCells()
			self:refreshStatus()
		end
	end
	local boss = state.events.boss
	if boss then
		Ui.setText(self.boss.time, Format.seconds(math.max(0, boss.left - (os.clock() - state.roundAt) * 1_000)))
	end
	for _, action in { "attack", "weapon" } do
		local wait = self.app.input:cooldown(action)
		local weaponId = if action == "attack" then "W00" else (if state:me() then state:me().weapon else nil)
		local weapon = if weaponId then Catalogs.weapon(weaponId) else nil
		local full = if weapon then weapon.cooldownMs / 1_000 else 1
		self.actions[action].fill.Size = UDim2.fromScale(1, math.clamp(wait / full, 0, 1))
	end
	local recallLeft = self.recallReady - now
	Ui.enable(self.recall, recallLeft <= 0)
	if recallLeft > 0 then
		Ui.setText(self.recallHint, tostring(math.ceil(recallLeft)))
	elseif self.recallWas then
		Ui.setText(self.recallHint, self.app.input:hint("recall"))
	end
	self.recallWas = recallLeft > 0
	if self.choice.root.Visible then
		local wait = self.choiceUntil - now
		if wait <= 0 then
			self.choice.root.Visible = false
			self:refreshCells()
		else
			Ui.setText(self.choice.title, Locale.t("Node.Choose", { s = math.ceil(wait) }))
		end
	end
	if hold and now > self.hitUntil and self.hitUntil > 0 then
		self.hitUntil = 0
		self:refreshHold()
	end
	Ui.show(self.prompt, hold ~= nil and hold.target ~= nil and not self.app.screens:isOpen() and not self.choice.root.Visible and not self.expanded)
end

-- Layout --------------------------------------------------------------------------------------------------------------------------------------

function Hud.layout(self: any)
	local stage = self.app.stage
	local tall = stage.portrait
	local top = stage.topInset
	local touch = self.app.input == nil or self.app.input.kind == "touch"
	local width = if tall then stage.width - 16 else math.min(330, stage.width - 400)
	width = math.clamp(width, 260, 380)
	local prizeTop = if tall then top + 4 else 6
	self.prize.card.Size = UDim2.fromOffset(width, 62)
	self.prize.card.Position = UDim2.new(0.5, 0, 0, prizeTop)
	self.boss.root.Size = UDim2.fromOffset(width, 62)
	self.boss.root.Position = UDim2.new(0.5, 0, 0, prizeTop)
	self.status.Size = UDim2.fromOffset(width, 18)
	self.status.Position = UDim2.new(0.5, 0, 0, prizeTop + 65)
	local walletTop = if tall then prizeTop + 88 else top + 4
	self.wallet.card.Position = UDim2.fromOffset(8, walletTop)
	self.people.Position = UDim2.fromOffset(12, walletTop + 55)
	self.goal.Position = UDim2.fromOffset(8, walletTop + 75)
	self.menu.Position = UDim2.new(1, -8, 0, if tall then walletTop else 8)
	-- Action cluster, bottom right
	local base = -10
	local function put(action: string, x: number, y: number)
		self.actions[action].root.Position = UDim2.new(1, x, 1, y)
	end
	put("attack", -10, base)
	put("weapon", -96, base)
	put("hold", -10, base - 86)
	put("jump", -130, base - 80)
	self.recall.Position = UDim2.new(0, 10, 1, if tall then -252 elseif touch then (if stage.height < 420 then -124 else -170) else -12)
	-- My cells: bottom centre in landscape, above the buttons in portrait
	local cellWidth = if tall then stage.width - 20 else math.clamp(stage.width - 470, 250, 340)
	self.cells.board.Size = UDim2.fromOffset(cellWidth, 62)
	self.cells.board.Position = UDim2.new(0.5, if tall then 0 else -16, 1, if tall then -178 else -10)
	-- All eight rows fit between the event line and the cells, also on the lowest phones.
	local room = stage.height - (if tall then 262 else 98) - (prizeTop + 86)
	local rowHeight = math.clamp(math.floor((room - 12) / 8), 20, 26)
	for index, row in self.rows do
		row.root.Size = UDim2.new(1, -16, 0, rowHeight - 1)
		row.root.Position = UDim2.fromOffset(8, 6 + (index - 1) * rowHeight)
		row.badge.Size = UDim2.fromOffset(rowHeight - 3, rowHeight - 3)
	end
	self.list.Size = UDim2.fromOffset(math.max(280, cellWidth), rowHeight * 8 + 11)
	self.list.Position = UDim2.new(0.5, if tall then 0 else -16, 1, if tall then -262 else -98)
	self.prompt.Position = UDim2.new(0.5, if tall then 0 else -16, 1, if tall then -268 else -100)
	self.choice.root.Position = UDim2.new(0.5, if tall then 0 else -16, 1, if tall then -268 else -8)
	Ui.setText(self.rotateText, Locale.t("Hud.Rotate"))
	self.rotateTip.Position = UDim2.fromOffset(8, walletTop + 78)
	self:refreshWallet()
end

return Hud
