--!strict
-- Book of producers: the base sixty, the seven special ones, variants and the published odds.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalogs = require(Shared.Catalogs)
local Config = require(Shared.Config)
local Balance = require(Shared.Balance)
local Format = require(Shared.Format)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Cards = require(script.Parent.Parent.Ui.Cards)
local Parts = require(script.Parent.Parts)

local Theme = Ui.Theme
local TABS = { "base", "special", "variants", "odds" }
local TABLES = { "central", "first", "legendaryPity", "mythicPity", "economy" }

return function(app: any, body: Frame, window: any)
	local state = app.state
	local args = window.args
	local chosen: string? = args.id
	local first = if chosen then Catalogs.producer(chosen) else nil
	local tab: string = args.tab or (if first and first.tier == "special" then "special" else "base")
	local entries: { any } = {}
	local redraw: () -> ()
	local function remember()
		app.screens:remember({ tab = tab, id = chosen })
	end
	local names = {}
	for _, id in TABS do
		table.insert(names, { id, Locale.t("Dex." .. id) })
	end
	local used, mark = Parts.tabs(body, window, names, tab, function(id: string)
		tab = id
		remember()
		redraw()
	end)
	local left, right = Parts.split(body, window, used, 0.55)
	local sheet = Parts.sheet(right, 0)

	local grid = Ui.grid(left, UDim2.fromScale(1, 1), nil, Vector2.new(96, 124), 6, function()
		return Cards.item(function(card: any)
			chosen = card.key
			remember()
			redraw()
		end)
	end, function(card: any, index: number)
		local producer = entries[index]
		card.key = producer.id
		local known = state:has("got:" .. producer.id)
		local best = 1
		for star = 2, Config.Economy.MaxStars do
			if state:has("star:" .. producer.id .. ":" .. star) then
				best = star
			end
		end
		local found = 0
		for _, mutation in Catalogs.Mutations do
			if state:has("mut:" .. producer.id .. ":" .. mutation.id) then
				found += 1
			end
		end
		Cards.fill(card, { catalogId = producer.id, stars = if known then best else 0, mutation = "normal" }, {
			selected = chosen == producer.id,
			faded = not known,
			mark = if known then "check" else nil,
			rateText = if tab == "variants" then found .. "/8" else producer.id .. " · " .. Cards.rate(producer.baseCps * 1_000),
		})
	end)

	local oddsList = Ui.scroll(left, UDim2.fromScale(1, 1))
	oddsList.Name = "Odds"
	Ui.column(oddsList, 6)

	local function flag(order: number, label: string, on: boolean)
		Cards.fact(sheet, order, label, Locale.t(if on then "Dex.Done" else "Dex.NotYet"), if on then Theme.Mint else Theme.Muted)
	end

	local function whereFrom(producer: any): string
		if producer.tier == "special" then
			return Locale.t("Dex.FromRecipe")
		end
		local parts = {}
		if (Config.Odds.central[producer.tier] or 0) > 0 then
			table.insert(parts, Locale.t("Dex.FromCentral", { p = Format.percent(Balance.producerPercent("central", producer.id)) }))
		end
		if (Config.Odds.economy[producer.tier] or 0) > 0 then
			table.insert(parts, Locale.t("Dex.FromEconomy", { p = Format.percent(Balance.producerPercent("economy", producer.id)) }))
		end
		if Balance.directPrice(producer.id) then
			table.insert(parts, Locale.t("Dex.FromCoins", { price = Format.short(Balance.directPrice(producer.id) :: number, Locale.Language) }))
		end
		return table.concat(parts, " · ")
	end

	local function drawOne(producer: any)
		local id = producer.id
		Parts.hero(sheet, 1, { catalogId = id, stars = 1, mutation = "normal" })
		Cards.fact(sheet, 2, Locale.t("Compare.Income"), Cards.rate(producer.baseCps * 1_000), Theme.Brass)
		Cards.fact(sheet, 3, Locale.t("Item.Product"), Cards.product(id))
		Cards.fact(sheet, 4, Locale.t("Dex.Family"), Locale.t("Family." .. producer.family))
		Parts.note(sheet, 5, whereFrom(producer), nil, 50)
		flag(6, Locale.t("Dex.Got"), state:has("got:" .. id))
		flag(7, Locale.t("Dex.Placed"), state:has("placed:" .. id))
		flag(8, Locale.t("Dex.Crafted"), state:has("crafted:" .. id))
		flag(9, Locale.t("Dex.Traded"), state:has("traded:" .. id))
		local stars = Ui.box(sheet, UDim2.new(1, -8, 0, 40))
		stars.LayoutOrder = 10
		for star = 1, Config.Economy.MaxStars do
			local known = state:has("star:" .. id .. ":" .. star)
			local chip = Ui.panel(stars, UDim2.new(0.2, -4, 1, -4), UDim2.new((star - 1) * 0.2, 0, 0, 0), if known then Theme.Slate else Theme.Ink, 0, 8)
			Ui.text(chip, star .. "★", UDim2.fromScale(1, 1), nil, { px = 15, align = "center", bold = true, color = if known then Theme.Brass else Theme.Muted })
		end
		local kinds = Ui.box(sheet, UDim2.new(1, -8, 0, 108))
		kinds.LayoutOrder = 11
		for index, mutation in Catalogs.Mutations do
			local known = state:has("mut:" .. id .. ":" .. mutation.id)
			local column, row = (index - 1) % 4, math.floor((index - 1) / 4)
			local chip = Ui.panel(kinds, UDim2.new(0.25, -4, 0, 50), UDim2.new(column * 0.25, 0, 0, row * 54), if known then Theme.Slate else Theme.Ink, 0, 8)
			if known then
				Ui.picture(chip, "producer", id, mutation.id, UDim2.fromOffset(32, 32), UDim2.new(0.5, -16, 0, 0))
			else
				Ui.text(chip, "?", UDim2.new(1, 0, 0, 30), nil, { px = 20, align = "center", color = Theme.Muted })
			end
			Ui.text(chip, Locale.t("Mutation." .. mutation.id), UDim2.new(1, -4, 0, 16), UDim2.new(0, 2, 1, -18), { px = 11, align = "center", color = if known then Theme.Text else Theme.Muted })
		end
		local cost = Balance.shardCost(id)
		local goals = state.parts.goals or {}
		if cost then
			Cards.fact(sheet, 12, Locale.t("Research.Shards"), state:shards(id) .. " / " .. cost, Theme.Cyan)
			local isGoal = goals.craftGoal == id
			Ui.button(sheet, Locale.t(if isGoal then "Research.GoalOff" else "Research.GoalOn"), UDim2.new(1, -8, 0, 50), nil, {
				order = 13,
				glyph = "pin",
				style = if isGoal then "good" else "plain",
				onTap = function()
					Parts.ask(app, nil, "craftGoal", { recipeId = if isGoal then nil else id })
				end,
			})
			Ui.button(sheet, Locale.t("Dex.OpenShards"), UDim2.new(1, -8, 0, 50), nil, {
				order = 14,
				glyph = "hammer",
				style = "good",
				onTap = function()
					app.screens:open("research", { tab = "shards", key = id })
				end,
			})
		else
			Ui.button(sheet, Locale.t("Dex.OpenRecipe"), UDim2.new(1, -8, 0, 50), nil, {
				order = 14,
				glyph = "flask",
				style = "good",
				onTap = function()
					app.screens:open("research", { tab = "recipe", key = id })
				end,
			})
		end
		Parts.note(sheet, 15, Parts.recipeLine(app, id), nil, 36)
	end

	-- Every table the server draws from, in plain percentages.
	local function drawOdds()
		grid:set(0)
		Ui.clear(sheet)
		local round = state.round
		local current = if round then round.oddsTable else "central"
		local list = oddsList
		Ui.clear(list)
		for index, name in TABLES do
			local weights = Config.Odds[name]
			local panel = Ui.panel(list, UDim2.new(1, -10, 0, 64), nil, if name == current then Theme.Slate else Theme.InkSoft, 0, 10)
			panel.LayoutOrder = index
			Ui.text(panel, Locale.t("Odds." .. name) .. (if name == current then " · " .. Locale.t("Odds.Now") else ""), UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 5), { px = 15, bold = true, color = if name == current then Theme.Brass else Theme.Text })
			local parts = {}
			for _, tier in Catalogs.TierOrder do
				if weights[tier] then
					table.insert(parts, Locale.t("Tier." .. tier) .. " " .. Format.percent(weights[tier] / Config.Odds.Denominator * 100))
				end
			end
			Ui.text(panel, table.concat(parts, "  "), UDim2.new(1, -20, 0, 30), UDim2.fromOffset(10, 29), { px = 14, color = Theme.Muted, body = true })
		end
		Cards.heading(sheet, 1, Locale.t("Odds.Mutations"))
		for index, mutation in Catalogs.Mutations do
			Cards.fact(sheet, 1 + index, Locale.t("Mutation." .. mutation.id) .. " ×" .. string.format("%.2f", mutation.mult100 / 100), Format.percent(mutation.weight / 10))
		end
		Parts.note(sheet, 20, Locale.t("Odds.Rainbow"), nil, 34)
		Parts.note(sheet, 21, Locale.t("Odds.Pity", { l = Config.Odds.LegendaryPityAfter, m = Config.Odds.MythicPityAfter, a = if round then round.legendaryDry or 0 else 0, b = if round then round.mythicDry or 0 else 0 }), nil, 66)
		Parts.note(sheet, 22, Locale.t("Odds.Fair"), nil, 50)
	end

	function redraw()
		mark(tab)
		Ui.show(grid.root, tab ~= "odds")
		Ui.show(oddsList, tab == "odds")
		if tab == "odds" then
			drawOdds()
			return
		end
		entries = {}
		for _, producer in Catalogs.Producers do
			if tab == "variants" or (producer.tier == "special") == (tab == "special") then
				table.insert(entries, producer)
			end
		end
		grid:set(#entries)
		Ui.clear(sheet)
		local producer = if chosen then Catalogs.producer(chosen) else nil
		if producer then
			drawOne(producer)
		else
			local stars, kinds = 0, 0
			for key in state.owned do
				if string.sub(key, 1, 5) == "star:" then
					stars += 1
				elseif string.sub(key, 1, 4) == "mut:" then
					kinds += 1
				end
			end
			Cards.heading(sheet, 1, Locale.t("Dex.Progress"))
			Cards.fact(sheet, 2, Locale.t("Home.Found"), state:unique() .. " / " .. #Catalogs.Producers, Theme.Brass)
			Cards.fact(sheet, 3, Locale.t("Dex.Stars"), stars .. " / " .. #Catalogs.Producers * Config.Economy.MaxStars)
			Cards.fact(sheet, 4, Locale.t("Dex.Mutations"), kinds .. " / " .. #Catalogs.Producers * #Catalogs.Mutations)
			Parts.note(sheet, 5, Locale.t("Dex.Help"), nil, 60)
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
