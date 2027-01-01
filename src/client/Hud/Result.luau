--!strict
-- What I got from the last round: a card that never blocks play and folds itself away.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalogs = require(Shared.Catalogs)
local Balance = require(Shared.Balance)
local WorldLayout = require(Shared.WorldLayout)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Cards = require(script.Parent.Parent.Ui.Cards)

local Theme = Ui.Theme
local Result = {}
Result.__index = Result

local WIN_DELAY = 1.2 -- the delivery itself is the first part of the celebration
local OPEN_SECONDS = 9
local NEAR_CENTRE = 48

function Result.new(app: any)
	local self = setmetatable({
		app = app,
		root = Ui.panel(app.stage.hud, UDim2.fromOffset(262, 188), nil, Theme.Ink, 0.06, 14),
		data = nil :: any,
		openUntil = 0,
		folded = false,
		token = 0,
	}, Result)
	self.root.Name = "Result"
	self.root.Visible = false
	self.root.AnchorPoint = Vector2.new(1, 0)
	self.edge = Ui.stroke(self.root, Theme.Brass, 3)
	app.stage:onLayout(function()
		self:layout()
	end)
	app.state:on("present:rewarded", function(a: any)
		self:show(a)
	end)
	app.state:on("screens", function(id: string?)
		if id then
			self:close()
		end
	end)
	app.animator:onStep(function(now: number)
		if self.data and not self.folded and now > self.openUntil then
			self:fold()
		end
	end)
	return self
end

function Result.layout(self: any)
	local stage = self.app.stage
	if stage.portrait then
		self.root.AnchorPoint = Vector2.new(0.5, 1)
		self.root.Position = UDim2.new(0.5, 0, 1, -316)
	else
		self.root.AnchorPoint = Vector2.new(1, 0)
		self.root.Position = UDim2.new(1, -8, 0, 72)
	end
end

-- The most valuable line first: a producer, then shards, then powder.
local function best(rewards: { any }): any
	for _, kind in { "product", "shards", "dust", "coins" } do
		for _, row in rewards do
			if row.kind == kind then
				return row
			end
		end
	end
	return rewards[1]
end

function Result.show(self: any, a: any)
	local row = best(a.rewards)
	if not row then
		return
	end
	self.token += 1
	local token = self.token
	local won = row.kind == "product"
	task.delay(if won then WIN_DELAY else 0.2, function()
		if self.token ~= token then
			return
		end
		self.data = { row = row, all = a.rewards, recovery = a.recovery, kind = a.kind }
		self.folded = false
		self.openUntil = os.clock() + OPEN_SECONDS
		self:draw()
		-- Someone still fighting at the centre gets the small version at once.
		local feet: Vector3? = self.app.body:position()
		if feet and WorldLayout.radius(feet.X, feet.Z) < NEAR_CENTRE and not won and not self.app.tutorialOpen then
			self:fold()
		end
	end)
end

local function textOf(row: any): string
	if row.kind == "product" then
		return Cards.title({ catalogId = row.catalogId, stars = 1, mutation = row.mutation or "normal" })
	elseif row.kind == "shards" then
		return Locale.t("Result.Shards", { name = Cards.name(row.catalogId), n = row.amount })
	elseif row.kind == "dust" then
		return "+" .. row.amount .. "D"
	end
	return "+" .. row.amount .. "C"
end
Result.textOf = textOf

function Result.draw(self: any)
	local data = self.data
	local row = data.row
	local app = self.app
	local root = self.root
	-- Low landscape screens get a flatter card, so it never covers the hold button.
	local stage = app.stage
	local low = not stage.portrait and stage.height < 420
	local side = if low then 46 else 66
	local textLeft = side + 16
	Ui.clear(root)
	root.Size = UDim2.fromOffset(262, if low then 132 else 188)
	root.Visible = true
	local won = row.kind == "product"
	self.edge.Color = if won then Theme.Brass else Theme.Mint
	Ui.text(root, if won then Locale.t(if data.recovery then "Result.Recovered" else "Result.Won") else Locale.t("Result.Place", { n = row.place or 0 }), UDim2.new(1, -60, 0, 24), UDim2.fromOffset(12, 7), { px = 18, bold = true, color = if won then Theme.Brass else Theme.Mint })
	Ui.button(root, "", UDim2.fromOffset(48, 44), UDim2.new(1, -4, 0, 3), {
		glyph = "close",
		glyphSize = 14,
		anchor = Vector2.new(1, 0),
		onTap = function()
			self:close()
		end,
	}).Name = "CloseResult"
	if row.catalogId then
		Ui.picture(root, "producer", row.catalogId, row.mutation, UDim2.fromOffset(side, side), UDim2.fromOffset(8, if low then 29 else 36))
	end
	Ui.text(root, textOf(row), UDim2.new(1, -textLeft - (if low then 56 else 12), 0, if low then 22 else 34), UDim2.fromOffset(textLeft, if low then 31 else 48), { px = 15, bold = true })
	local line = ""
	if won then
		line = if row.where == "inbox" then Locale.t("Storage.Full") else Cards.rate(app.state:rateOf({ catalogId = row.catalogId, stars = 1, mutation = row.mutation or "normal" }))
	elseif row.kind == "shards" then
		line = Locale.t("Result.Have", { have = app.state:shards(row.catalogId), need = Balance.shardCost(row.catalogId) or 0 })
	end
	if #data.all > 1 then
		line ..= (if line ~= "" then " · " else "") .. Locale.t("Result.More", { n = #data.all - 1 })
	end
	Ui.text(root, line, UDim2.new(1, -textLeft - 12, 0, if low then 17 else 18), UDim2.fromOffset(textLeft, if low then 54 else 84), { px = 13, color = Theme.Muted })
	local function main(text: string, glyph: string, style: string, x: number, width: number, onTap: () -> ())
		Ui.button(root, text, UDim2.new(width, -10, 0, if low then 48 else 50), UDim2.new(x, 7, 1, if low then -54 else -76), { glyph = glyph, style = style, px = 14, glyphSize = 18, onTap = onTap })
	end
	if won then
		main(Locale.t("Result.PlaceIt"), "pin", "primary", 0, if low then 0.5 else 0.56, function()
			-- The newest copy of this producer that is not on the floor yet.
			local placed = app.state:placed()
			local uid: string? = nil
			for _, item in app.state:list("new", function(item: any): boolean
				return item.catalogId == row.catalogId and not placed[item.uid] and item.tradeHold == nil
			end) do
				uid = item.uid
				break
			end
			if uid then
				app.screens:open("place", { uid = uid })
			else
				app.screens:open("storage", { inbox = true })
			end
		end)
		-- Small, and only after a win: free and paid looks together.
		local function decorate()
			app.screens:open("look", { slot = "victory" })
		end
		if low then
			main(Locale.t("Result.Decorate"), "sparkle", "plain", 0.5, 0.5, decorate)
			return
		end
		main(Locale.t("Result.Close"), "check", "plain", 0.56, 0.44, function()
			self:close()
		end)
		local link = Ui.make("TextButton", { BackgroundTransparency = 1, AutoButtonColor = false, Text = "", Size = UDim2.new(1, -20, 0, 26), Position = UDim2.new(0, 10, 1, -26) }, root)
		Ui.text(link, Locale.t("Result.Decorate"), UDim2.fromScale(1, 1), nil, { px = 13, align = "center", color = Theme.Cyan })
		link.Activated:Connect(decorate)
	elseif row.kind == "shards" then
		local goals = app.state.parts.goals or {}
		local already = goals.craftGoal == row.catalogId
		main(Locale.t(if already then "Result.Craft" else "Result.Goal"), if already then "hammer" else "pin", "good", 0, 0.56, function()
			if already then
				app.screens:open("research", { tab = "shards", key = row.catalogId })
			else
				app.net:manage("craftGoal", { recipeId = row.catalogId }, function(ok: boolean, code: string?)
					if ok then
						app.toast.show(Locale.t("Result.GoalSet", { name = Cards.name(row.catalogId) }), "good")
						if self.data == data then
							self:close()
						end
					else
						app.toast.code(code)
					end
				end)
			end
		end)
		main(Locale.t("Result.Close"), "check", "plain", 0.56, 0.44, function()
			self:close()
		end)
	else
		main(Locale.t("Result.Close"), "check", "plain", 0, 1, function()
			self:close()
		end)
	end
end

-- Small strip that can be opened again.
function Result.fold(self: any)
	local data = self.data
	if not data then
		return
	end
	self.folded = true
	local root = self.root
	Ui.clear(root)
	root.Size = UDim2.fromOffset(206, 48)
	local open = Ui.make("TextButton", { BackgroundTransparency = 1, AutoButtonColor = false, Text = "", Size = UDim2.fromScale(1, 1) }, root)
	if data.row.catalogId then
		Ui.picture(open, "producer", data.row.catalogId, data.row.mutation, UDim2.fromOffset(40, 40), UDim2.fromOffset(4, 4))
	end
	Ui.text(open, textOf(data.row), UDim2.new(1, -58, 1, -10), UDim2.fromOffset(50, 5), { px = 14, bold = true })
	open.Activated:Connect(function()
		self.folded = false
		self.openUntil = os.clock() + OPEN_SECONDS
		self:draw()
	end)
	local token = self.token
	task.delay(10, function()
		if self.token == token and self.folded then
			self:close()
		end
	end)
end

function Result.close(self: any)
	self.data = nil
	self.folded = false
	self.root.Visible = false
	Ui.clear(self.root)
end

-- Used by the sound and history modules.
function Result.tier(row: any): string?
	local producer = if row.catalogId then Catalogs.producer(row.catalogId) else nil
	return if producer then producer.tier else nil
end

return Result
