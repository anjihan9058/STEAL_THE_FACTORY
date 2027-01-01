--!strict
-- Appearance: everything owned, everything that coins can buy, and passes, with a six-second look on my own plot.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalogs = require(Shared.Catalogs)
local Skus = require(Shared.Catalogs.Skus)
local Balance = require(Shared.Balance)
local Format = require(Shared.Format)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Cards = require(script.Parent.Parent.Ui.Cards)
local Parts = require(script.Parent.Parts)

local Theme = Ui.Theme
local Cosmetics = Catalogs.Cosmetics

return function(app: any, body: Frame, window: any)
	local state = app.state
	local args = window.args
	local slot: string = args.slot or "rail"
	local chosen: string? = args.id
	local entries: { any } = {}
	local redraw: () -> ()
	local function remember()
		app.screens:remember({ slot = slot, id = chosen })
	end
	local rail = Ui.scroll(body, if window.portrait then UDim2.new(1, 0, 0, 54) else UDim2.new(0, 132, 1, 0))
	local buttons: { [string]: any } = {}
	if window.portrait then
		rail.ScrollingDirection = Enum.ScrollingDirection.X
		rail.AutomaticCanvasSize = Enum.AutomaticSize.X
		Ui.row(rail, 4, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
	else
		Ui.column(rail, 4)
	end
	for index, name in Cosmetics.SlotOrder do
		buttons[name] = Ui.button(rail, Locale.t("Slot." .. name), if window.portrait then UDim2.fromOffset(104, 48) else UDim2.new(1, -10, 0, 48), nil, {
			order = index,
			px = 14,
			radius = 10,
			onTap = function()
				slot = name
				chosen = nil
				remember()
				redraw()
			end,
		})
	end
	local area = Ui.box(body, if window.portrait then UDim2.new(1, 0, 1, -58) else UDim2.new(1, -138, 1, 0), if window.portrait then UDim2.fromOffset(0, 58) else UDim2.fromOffset(138, 0))
	local left, right = Parts.split(area :: any, { portrait = window.portrait, height = if window.portrait then window.height - 58 else window.height }, 0, 0.5)
	local sheet = Parts.sheet(right, 0)

	local function owned(cosmetic: any): boolean
		if cosmetic.via == "free" then
			return true
		elseif cosmetic.via == "pass" then
			return (state.parts.entitlements or {})[cosmetic.sku] == true
		elseif cosmetic.via == "stage" then
			return Balance.stageFor(state:unique()) >= cosmetic.step
		end
		return (state.parts.cosmetics or {})[cosmetic.id] == true
	end

	local function wearing(cosmetic: any): boolean
		local equipped = state.parts.equipped or {}
		if cosmetic.slot == "stage" and equipped.stage == nil then
			return cosmetic.step == Balance.stageFor(state:unique())
		end
		return (equipped[cosmetic.slot] or Cosmetics.Defaults[cosmetic.slot]) == cosmetic.id
	end

	-- How to get it, in one short line.
	local function how(cosmetic: any): string
		if owned(cosmetic) then
			return Locale.t(if wearing(cosmetic) then "Look.Wearing" else "Look.Owned")
		elseif cosmetic.via == "coins" then
			return Format.short(cosmetic.price, Locale.Language) .. "C"
		elseif cosmetic.via == "pass" then
			local sku = Skus.get(cosmetic.sku)
			return if sku then Locale.pick(sku.nameKo, sku.nameEn) else ""
		elseif cosmetic.via == "season" then
			return Locale.t("Look.Season", { n = cosmetic.step })
		elseif cosmetic.via == "stage" then
			return Locale.t("Look.Stage", { n = cosmetic.step })
		elseif cosmetic.via == "rebirth" then
			return Locale.t("Look.Rebirth", { n = cosmetic.step })
		end
		return Locale.t("Look.Crown")
	end

	local grid = Ui.grid(left, UDim2.fromScale(1, 1), nil, Vector2.new(104, 112), 6, function()
		local root = Ui.make("TextButton", { Name = "Card", BackgroundColor3 = Theme.InkSoft, BorderSizePixel = 0, AutoButtonColor = false, Text = "", Size = UDim2.fromOffset(104, 112) })
		Ui.corner(root, 10)
		local card: any = { root = root, edge = Ui.stroke(root, Theme.Slate, 2) }
		-- Two colour chips and the slot icon say what it looks like; the preview shows the real thing.
		card.a = Ui.panel(root, UDim2.new(1, -16, 0, 44), UDim2.fromOffset(8, 8), Theme.Mint, 0, 8)
		card.b = Ui.panel(card.a, UDim2.fromOffset(26, 26), UDim2.new(1, -32, 0, 9), Theme.Brass, 0, 13)
		card.check = Ui.Glyph.draw("check", Theme.Ink, { Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(8, 13), Parent = card.a })
		card.name = Ui.text(root, "", UDim2.new(1, -10, 0, 30), UDim2.fromOffset(5, 55), { px = 13, align = "center" })
		card.note = Ui.text(root, "", UDim2.new(1, -10, 0, 18), UDim2.new(0, 5, 1, -22), { px = 12, align = "center", color = Theme.Muted })
		root.Activated:Connect(function()
			if Ui.onPress then
				Ui.onPress()
			end
			chosen = card.key
			remember()
			redraw()
		end)
		return card
	end, function(card: any, index: number)
		local cosmetic = entries[index]
		card.key = cosmetic.id
		local have = owned(cosmetic)
		card.a.BackgroundColor3 = Theme.list(cosmetic.a)
		card.b.BackgroundColor3 = Theme.list(cosmetic.b)
		card.a.BackgroundTransparency = if have then 0 else 0.45
		Ui.show(card.check, wearing(cosmetic))
		Ui.setText(card.name, Locale.pick(cosmetic.nameKo, cosmetic.nameEn), if have then Theme.Text else Theme.Muted)
		Ui.setText(card.note, how(cosmetic), if have then Theme.Mint else Theme.Brass)
		card.edge.Color = if chosen == cosmetic.id then Theme.White else Theme.Slate
		card.edge.Thickness = if chosen == cosmetic.id then 4 else 2
	end)

	local function drawOne(cosmetic: any)
		Ui.text(sheet, Locale.pick(cosmetic.nameKo, cosmetic.nameEn), UDim2.new(1, -8, 0, 30), nil, { px = 20, bold = true, order = 1 })
		local swatch = Ui.panel(sheet, UDim2.new(1, -8, 0, 26), nil, Theme.list(cosmetic.a), 0, 8)
		swatch.LayoutOrder = 2
		Ui.panel(swatch, UDim2.new(0.34, 0, 1, 0), UDim2.fromScale(0.66, 0), Theme.list(cosmetic.b), 0, 8)
		Cards.fact(sheet, 3, Locale.t("Slot." .. cosmetic.slot), how(cosmetic), if owned(cosmetic) then Theme.Mint else Theme.Brass)
		Parts.note(sheet, 4, Locale.t("SlotInfo." .. cosmetic.slot), nil, 40)
		Ui.button(sheet, Locale.t("Look.Preview"), UDim2.new(1, -8, 0, 50), nil, {
			order = 5,
			glyph = "play",
			style = "plain",
			onTap = function()
				app.preview({ cosmetic.id })
				if cosmetic.sku then
					app.net:manage("shopPreview", { key = cosmetic.sku })
				end
			end,
		})
		if owned(cosmetic) then
			local on = wearing(cosmetic)
			local removable = Cosmetics.Defaults[cosmetic.slot] == nil
			local button
			button = Ui.button(sheet, Locale.t(if on and removable then "Look.TakeOff" elseif on then "Look.Wearing" else "Look.Equip"), UDim2.new(1, -8, 0, 54), nil, {
				order = 6,
				glyph = "check",
				style = "primary",
				onTap = function()
					Parts.ask(app, button, "equip", { key = cosmetic.id }, function()
						app.sound:play("connect")
					end)
				end,
			})
			Ui.enable(button, not on or removable)
		elseif cosmetic.via == "coins" then
			local nextStatue = (state.parts.upgrades.statue or 0) + 1
			local ready = cosmetic.slot ~= "statue" or cosmetic.step == nextStatue
			local button
			button = Ui.button(sheet, if ready then Locale.t("Look.Buy", { price = Format.short(cosmetic.price, Locale.Language) }) else Locale.t("Code.statue_order"), UDim2.new(1, -8, 0, 54), nil, {
				order = 6,
				glyph = "coin",
				style = "primary",
				onTap = function()
					app.screens:confirm({
						title = Locale.pick(cosmetic.nameKo, cosmetic.nameEn),
						lines = { { Locale.t("Look.BuyAsk", { price = Format.short(cosmetic.price, Locale.Language) }), "warn" }, { Locale.t("Look.OnlyLooks"), "muted" } },
						yes = Locale.t("Look.BuyYes"),
						onYes = function()
							Parts.ask(app, button, "buyCosmetic", { key = cosmetic.id }, function()
								app.toast.show(Locale.t("Look.Bought", { name = Locale.pick(cosmetic.nameKo, cosmetic.nameEn) }), "good")
							end)
						end,
					})
				end,
			})
			Ui.enable(button, ready and state:coins() >= cosmetic.price)
		elseif cosmetic.via == "pass" then
			Ui.button(sheet, Locale.t("Look.OpenShop"), UDim2.new(1, -8, 0, 54), nil, {
				order = 6,
				glyph = "bag",
				style = "good",
				onTap = function()
					app.screens:open("shop", { entry = "look", key = cosmetic.sku })
				end,
			})
		elseif cosmetic.via == "season" then
			Ui.button(sheet, Locale.t("Screen.season"), UDim2.new(1, -8, 0, 54), nil, {
				order = 6,
				glyph = "flag",
				style = "good",
				onTap = function()
					app.screens:open("season")
				end,
			})
		end
		Parts.note(sheet, 9, Locale.t("Look.OnlyLooks"), nil, 34)
	end

	function redraw()
		for name, button in buttons do
			Ui.setStyle(button, if name == slot then "good" else "plain")
		end
		entries = table.clone(Cosmetics.inSlot(slot))
		table.sort(entries, function(a: any, b: any): boolean
			local oa, ob = owned(a), owned(b)
			if oa ~= ob then
				return oa
			end
			return (table.find(Cosmetics.List, a) or 0) < (table.find(Cosmetics.List, b) or 0)
		end)
		grid:set(#entries)
		Ui.clear(sheet)
		local cosmetic = if chosen then Cosmetics.get(chosen) else nil
		if cosmetic and cosmetic.slot == slot then
			drawOne(cosmetic)
		else
			Cards.heading(sheet, 1, Locale.t("Slot." .. slot))
			Parts.note(sheet, 2, Locale.t("SlotInfo." .. slot), nil, 50)
			Parts.note(sheet, 3, Locale.t("Look.Help"), nil, 50)
		end
	end
	return {
		refresh = Parts.opening(redraw, grid, function(): { any }
			return entries
		end, function(): string?
			return chosen
		end),
		close = function()
			grid:close()
		end,
	}
end
