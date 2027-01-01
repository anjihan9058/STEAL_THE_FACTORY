--!strict
-- Appearance shop. Opens only when the player asks, shows only the price the platform returned, and never rushes anyone.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalogs = require(Shared.Catalogs)
local Config = require(Shared.Config)
local Skus = require(Shared.Catalogs.Skus)
local Format = require(Shared.Format)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Cards = require(script.Parent.Parent.Ui.Cards)
local Parts = require(script.Parent.Parts)

local Theme = Ui.Theme
-- Free looks first, then rail, victory, whole plot, and the rest.
local ORDER = { "P01", "P03", "P05", "P02", "P06", "P04", "D01", "D02" }
local GLYPHS = { P01 = "chart", P02 = "flag", P03 = "sparkle", P04 = "box", P05 = "moon", P06 = "gear", D01 = "star", D02 = "people" } :: { [string]: string }

return function(app: any, body: Frame, window: any)
	local state = app.state
	local args = window.args
	local chosen: string? = args.key
	local picks: { string } = args.picks or {}
	local weekly = Config.Season.Themes[state:themeWeek()].skus
	local rows: { [string]: any } = {}
	local loading = true
	local redraw: () -> ()
	local function remember()
		app.screens:remember({ key = chosen, entry = args.entry, picks = picks })
	end
	local left, right = Parts.split(body, window, 0, 0.54)
	local list = Ui.scroll(left, UDim2.fromScale(1, 1))
	Ui.column(list, 6)
	local sheet = Parts.sheet(right, 0)

	local function load()
		app.net:manage("shopOpen", { key = args.entry or "menu" }, function(ok: boolean, _code: string?, data: any)
			loading = false
			if ok and data then
				for _, row in data do
					rows[row.key] = row
				end
			end
			state:fire("shop")
		end)
	end

	local function owns(key: string): boolean
		return (state.parts.entitlements or {})[key] == true
	end
	local function tickets(key: string): number
		return (state.parts.tickets or {})[key] or 0
	end

	local function priceText(key: string): (string, boolean)
		local row = rows[key]
		if owns(key) then
			return Locale.t("Shop.Owned"), true
		elseif loading then
			return Locale.t("Shop.Checking"), false
		elseif row and row.price then
			return Format.group(row.price) .. " Robux", true
		end
		return Locale.t("Store.Unavailable"), false
	end

	local function pass(order: number, key: string)
		local sku = Skus.get(key) :: any
		local row = Ui.make("TextButton", { BackgroundColor3 = if chosen == key then Theme.Slate else Theme.InkSoft, BorderSizePixel = 0, AutoButtonColor = false, Text = "", Size = UDim2.new(1, -10, 0, 76), LayoutOrder = order }, list)
		Ui.corner(row, 12)
		if chosen == key then
			Ui.stroke(row, Theme.White, 3)
		end
		local icon = Ui.panel(row, UDim2.fromOffset(56, 56), UDim2.fromOffset(10, 10), Theme.Ink, 0, 12)
		Ui.Glyph.draw(GLYPHS[key], Theme.Mint, { Size = UDim2.fromOffset(32, 32), Position = UDim2.fromOffset(12, 12), Parent = icon })
		Ui.text(row, Locale.pick(sku.nameKo, sku.nameEn), UDim2.new(1, -196, 0, 22), UDim2.fromOffset(76, 8), { px = 16, bold = true })
		if sku.kind == "product" then
			-- Right under the name: this is used up once.
			Ui.text(row, Locale.t("Shop.OneUse") .. (if tickets(key) > 0 then " · " .. Locale.t("Shop.Have", { n = tickets(key) }) else ""), UDim2.new(1, -196, 0, 16), UDim2.fromOffset(76, 30), { px = 13, color = Theme.Brass, bold = true })
			Ui.text(row, Locale.pick(sku.detailKo, sku.detailEn), UDim2.new(1, -196, 0, 24), UDim2.fromOffset(76, 47), { px = 12, color = Theme.Muted, body = true, valign = "top" })
		else
			Ui.text(row, Locale.pick(sku.detailKo, sku.detailEn), UDim2.new(1, -196, 0, 38), UDim2.fromOffset(76, 31), { px = 13, color = Theme.Muted, body = true, valign = "top" })
		end
		if table.find(weekly, key) then
			Ui.text(row, Locale.t("Home.Week"), UDim2.fromOffset(104, 16), UDim2.new(1, -10, 0, 4), { px = 12, align = "right", bold = true, anchor = Vector2.new(1, 0), color = Theme.Mint })
		end
		local text, live = priceText(key)
		Ui.text(row, text, UDim2.fromOffset(104, 40), UDim2.new(1, -10, 0, 18), { px = 15, align = "right", bold = true, anchor = Vector2.new(1, 0), color = if owns(key) then Theme.Mint elseif live then Theme.Brass else Theme.Muted })
		row.Activated:Connect(function()
			if Ui.onPress then
				Ui.onPress()
			end
			chosen = key
			remember()
			redraw()
		end)
	end

	local function buyButton(order: number, key: string)
		local text, live = priceText(key)
		local button
		button = Ui.button(sheet, if live and not owns(key) then Locale.t("Shop.Buy", { price = text }) else text, UDim2.new(1, -8, 0, 54), nil, {
			order = order,
			glyph = "bag",
			style = "primary",
			onTap = function()
				Parts.ask(app, button, "promptSku", { key = key }, function() end)
			end,
		})
		Ui.enable(button, live and not owns(key))
	end

	local function parade(order: number)
		Cards.heading(sheet, order, Locale.t("Shop.PickThree", { n = #picks }))
		local holder = Ui.box(sheet, UDim2.new(1, -8, 0, 0))
		holder.LayoutOrder = order + 1
		local known = {}
		for _, producer in Catalogs.Producers do
			if state:has("got:" .. producer.id) then
				table.insert(known, producer.id)
			end
		end
		local perRow = 5
		holder.Size = UDim2.new(1, -8, 0, math.ceil(#known / perRow) * 58)
		for index, id in known do
			local column, row = (index - 1) % perRow, math.floor((index - 1) / perRow)
			local on = table.find(picks, id) ~= nil
			local tile = Ui.make("TextButton", { BackgroundColor3 = if on then Theme.Mint else Theme.Ink, BorderSizePixel = 0, AutoButtonColor = false, Text = "", Size = UDim2.new(1 / perRow, -5, 0, 52), Position = UDim2.new(column / perRow, 2, 0, row * 58) }, holder)
			Ui.corner(tile, 8)
			Ui.picture(tile, "producer", id, nil, UDim2.new(1, -4, 1, -4), UDim2.fromOffset(2, 2))
			tile.Activated:Connect(function()
				local at = table.find(picks, id)
				if at then
					table.remove(picks, at)
				elseif #picks < 3 then
					table.insert(picks, id)
				end
				remember()
				redraw()
			end)
		end
	end

	local function drawOne(key: string)
		local sku = Skus.get(key) :: any
		Ui.text(sheet, Locale.pick(sku.nameKo, sku.nameEn), UDim2.new(1, -8, 0, 28), nil, { px = 19, bold = true, order = 1 })
		if sku.kind == "product" then
			Ui.text(sheet, Locale.t("Shop.OneUse"), UDim2.new(1, -8, 0, 20), nil, { px = 15, color = Theme.Brass, bold = true, order = 2 })
		end
		Parts.note(sheet, 3, Locale.pick(sku.detailKo, sku.detailEn), Theme.Text, 46)
		for index, id in sku.grants do
			local cosmetic = Catalogs.Cosmetics.get(id)
			if cosmetic then
				Cards.fact(sheet, 3 + index, Locale.pick(cosmetic.nameKo, cosmetic.nameEn), Locale.t("Slot." .. cosmetic.slot))
			end
		end
		if sku.kind == "pass" then
			if #sku.grants > 0 then
				Ui.button(sheet, Locale.t("Look.Preview"), UDim2.new(1, -8, 0, 50), nil, {
					order = 20,
					glyph = "play",
					onTap = function()
						app.net:manage("shopPreview", { key = key })
						app.preview(sku.grants)
					end,
				})
			end
			if owns(key) then
				if #sku.grants > 0 then
					local first = Catalogs.Cosmetics.get(sku.grants[1])
					Ui.button(sheet, Locale.t("Shop.GoEquip"), UDim2.new(1, -8, 0, 54), nil, {
						order = 21,
						glyph = "shirt",
						style = "primary",
						onTap = function()
							app.screens:open("look", { slot = if first then first.slot else "rail", id = sku.grants[1] })
						end,
					})
				else
					Ui.button(sheet, Locale.t("Screen.storage"), UDim2.new(1, -8, 0, 54), nil, {
						order = 21,
						glyph = "box",
						style = "primary",
						onTap = function()
							app.screens:open("storage")
						end,
					})
				end
			else
				buyButton(21, key)
			end
			Parts.note(sheet, 30, Locale.t("Shop.Forever"), nil, 50)
		else
			local have = tickets(key)
			Cards.fact(sheet, 10, Locale.t("Shop.Tickets"), tostring(have), if have > 0 then Theme.Mint else Theme.Muted)
			Ui.button(sheet, Locale.t("Look.Preview"), UDim2.new(1, -8, 0, 50), nil, {
				order = 11,
				glyph = "play",
				onTap = function()
					app.net:manage("shopPreview", { key = key })
					app.previewShow(key, picks)
				end,
			})
			if key == "D02" then
				parade(12)
			end
			local round = state.round
			local quiet = round == nil or not (round.state == "Contest" or round.state == "Recovery" or round.state == "Boss" or round.state == "BossWarning")
			local use
			use = Ui.button(sheet, Locale.t(if have == 0 then "Shop.NoTicket" elseif not quiet then "Shop.Later" else "Shop.Use"), UDim2.new(1, -8, 0, 54), nil, {
				order = 20,
				glyph = "star",
				style = "good",
				onTap = function()
					Parts.ask(app, use, "ticketUse", { key = key, uidList = if key == "D02" then picks else nil }, function()
						app.screens:close()
					end)
				end,
			})
			Ui.enable(use, have > 0 and quiet and (key ~= "D02" or #picks == 3))
			buyButton(21, key)
			Parts.note(sheet, 30, Locale.t("Shop.UseLater"), nil, 50)
		end
		Parts.note(sheet, 31, Locale.t("Shop.NoPower"), nil, 50)
	end

	function redraw()
		Ui.clear(list)
		Ui.clear(sheet)
		local free = Ui.button(list, Locale.t("Shop.Free"), UDim2.new(1, -10, 0, 56), nil, {
			order = 1,
			glyph = "shirt",
			style = "good",
			onTap = function()
				app.screens:open("look")
			end,
		})
		free.Name = "Free"
		for index, key in ORDER do
			pass(1 + index, key)
		end
		Parts.note(list, 40, Locale.t("Shop.PriceNote"), nil, 40)
		if chosen and Skus.get(chosen) then
			drawOne(chosen)
		else
			Cards.heading(sheet, 1, Locale.t("Shop.Title"))
			Parts.note(sheet, 2, Locale.t("Shop.NoPower"), nil, 60)
			Parts.note(sheet, 3, Locale.t("Shop.Help"), nil, 60)
		end
	end
	load()
	local lastQuiet = ""
	return {
		refresh = redraw,
		tick = function()
			-- The use button follows the round; everything else waits for real changes.
			local now = if state.round then state.round.state else ""
			if now ~= lastQuiet and (chosen == "D01" or chosen == "D02") then
				lastQuiet = now
				redraw()
			end
		end,
	}
end
