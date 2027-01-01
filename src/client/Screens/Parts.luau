--!strict
-- Layout helpers shared by the screens.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalogs = require(Shared.Catalogs)
local Balance = require(Shared.Balance)
local Recipes = require(Shared.Recipes)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Cards = require(script.Parent.Parent.Ui.Cards)

local Theme = Ui.Theme
local Parts = {}

-- Two panes: side by side in landscape, stacked in portrait.
function Parts.split(body: Frame, window: any, top: number, share: number?): (Frame, Frame)
	local part = share or 0.58
	local height = window.height - top
	local first, second
	if window.portrait then
		local upper = math.floor(height * 0.5)
		first = Ui.box(body, UDim2.new(1, 0, 0, upper - 4), UDim2.fromOffset(0, top))
		second = Ui.panel(body, UDim2.new(1, 0, 0, height - upper - 4), UDim2.fromOffset(0, top + upper + 4), Theme.InkSoft, 0, 12)
	else
		first = Ui.box(body, UDim2.new(part, -4, 0, height), UDim2.fromOffset(0, top))
		second = Ui.panel(body, UDim2.new(1 - part, -4, 0, height), UDim2.new(part, 4, 0, top), Theme.InkSoft, 0, 12)
	end
	first.Name, second.Name = "Left", "Right"
	second:SetAttribute("Low", not window.portrait and height < 300)
	return first, second
end

-- A row of tabs. Returns the height it uses and a function that marks one as chosen.
function Parts.tabs(body: Frame, window: any, names: { { string } }, chosen: string, onPick: (string) -> ()): (number, (string) -> ())
	local perRow = if window.portrait and #names > 3 then 3 else #names
	local rows = math.ceil(#names / perRow)
	local buttons: { [string]: any } = {}
	for index, entry in names do
		local column, row = (index - 1) % perRow, math.floor((index - 1) / perRow)
		buttons[entry[1]] = Ui.button(body, entry[2], UDim2.new(1 / perRow, -5, 0, 48), UDim2.new(column / perRow, 2, 0, row * 50), {
			px = 15,
			radius = 10,
			style = if entry[1] == chosen then "good" else "plain",
			onTap = function()
				onPick(entry[1])
			end,
		})
	end
	return rows * 50 + 4, function(id: string)
		for key, button in buttons do
			Ui.setStyle(button, if key == id then "good" else "plain")
		end
	end
end

-- Scrolling fact sheet. `fill(list)` is called again on each redraw.
function Parts.sheet(parent: Frame, bottom: number): ScrollingFrame
	local list = Ui.scroll(parent, UDim2.new(1, -16, 1, -12 - bottom), UDim2.fromOffset(10, 8))
	Ui.column(list, 3)
	list:SetAttribute("Low", parent:GetAttribute("Low"))
	return list
end

-- A redraw that, the first time only, also scrolls the grid to the card the window was opened on.
function Parts.opening(redraw: () -> (), grid: Ui.Grid, entries: () -> { any }, chosen: () -> string?): () -> ()
	local first = true
	return function()
		redraw()
		if first then
			first = false
			local wanted = chosen()
			for index, entry in entries() do
				if wanted and (entry == wanted or (type(entry) == "table" and (entry.id == wanted or entry.key == wanted))) then
					grid:reveal(index)
					return
				end
			end
		end
	end
end

function Parts.note(parent: Instance, order: number, text: string, color: Color3?, height: number?): TextLabel
	return Ui.text(parent, text, UDim2.new(1, -8, 0, height or 34), nil, { px = 14, body = true, color = color or Theme.Muted, order = order, valign = "top" })
end

-- Picture, name, tier and stars at the top of a sheet.
function Parts.hero(parent: Instance, order: number, item: Cards.Shown): Frame
	local producer = Catalogs.producer(item.catalogId)
	local low = parent:GetAttribute("Low") == true
	local box = Ui.box(parent, UDim2.new(1, -4, 0, if low then 58 else 92))
	box.LayoutOrder = order
	if low then
		Ui.picture(box, "producer", item.catalogId, item.mutation, UDim2.fromOffset(58, 58))
		Ui.text(box, Cards.title({ catalogId = item.catalogId, stars = 1, mutation = item.mutation }), UDim2.new(1, -68, 0, 32), UDim2.fromOffset(64, 0), { px = 16, bold = true })
		Cards.tierChip(box, if producer then producer.tier else "common", UDim2.fromOffset(64, 19), UDim2.fromOffset(64, 35))
		Cards.stars(box, item.stars, 13, UDim2.fromOffset(136, 38))
		return box
	end
	Ui.picture(box, "producer", item.catalogId, item.mutation, UDim2.fromOffset(92, 92))
	Ui.text(box, Cards.title({ catalogId = item.catalogId, stars = 1, mutation = item.mutation }), UDim2.new(1, -102, 0, 40), UDim2.fromOffset(98, 2), { px = 18, bold = true })
	Cards.tierChip(box, if producer then producer.tier else "common", UDim2.fromOffset(74, 20), UDim2.fromOffset(98, 46))
	Cards.stars(box, item.stars, 13, UDim2.fromOffset(98, 72))
	return box
end

-- "X06 재료" style lines: what this producer is used for and how many usable copies are at hand.
function Parts.recipeLine(app: any, catalogId: string): string
	local recipes = Recipes.using(catalogId)
	if #recipes == 0 then
		return Locale.t("Compare.NoRecipe")
	end
	local names = {}
	for _, recipe in recipes do
		table.insert(names, Cards.name(recipe.id))
	end
	local have = 0
	local placed = app.state:placed()
	for uid, item in app.state.items do
		if item.catalogId == catalogId and item.stars == 1 and not placed[uid] then
			have += 1
		end
	end
	return Locale.t("Compare.Recipe", { names = table.concat(names, ", "), have = have })
end

function Parts.sourceName(source: string): string
	return if Locale.has("Source." .. source) then Locale.t("Source." .. source) else source
end

function Parts.boundText(item: any): string
	if item.tradeHold then
		return Locale.t("Item.Held")
	elseif item.bound then
		return Locale.t("Item.Bound")
	elseif item.source == "central" or item.source == "node" then
		return Locale.t("Item.Tradeable")
	end
	return Locale.t("Item.NotTradeable")
end

-- Old and new producer side by side, with everything that changes.
function Parts.compare(app: any, parent: Instance, order: number, before: any, after: any)
	local state = app.state
	local oldRate = if before then state:rateOf(before) else 0
	local newRate = state:rateOf(after)
	local function row(index: number, label: string, left: string, right: string, color: Color3?)
		local line = Ui.box(parent, UDim2.new(1, -6, 0, 26))
		line.LayoutOrder = order + index
		Ui.text(line, label, UDim2.new(0.28, 0, 1, 0), nil, { px = 13, color = Theme.Muted, body = true })
		Ui.text(line, left, UDim2.new(0.34, 0, 1, 0), UDim2.fromScale(0.28, 0), { px = 14, align = "center" })
		Ui.text(line, right, UDim2.new(0.36, 0, 1, 0), UDim2.fromScale(0.64, 0), { px = 14, align = "center", bold = true, color = color })
	end
	local none = "—"
	row(1, "", if before then Cards.name(before.catalogId) else Locale.t("Compare.Empty"), Cards.name(after.catalogId), Theme.Mint)
	row(2, Locale.t("Compare.Income"), if before then Cards.rate(oldRate) else none, Cards.rate(newRate), if newRate >= oldRate then Theme.Mint else Theme.Brass)
	row(3, Locale.t("Compare.Stars"), if before then before.stars .. "★" else none, after.stars .. "★")
	row(4, Locale.t("Compare.Mutation"), if before then Locale.t("Mutation." .. before.mutation) else none, Locale.t("Mutation." .. after.mutation))
	row(5, Locale.t("Compare.Bound"), if before then Parts.boundText(before) else none, Parts.boundText(after))
	row(6, Locale.t("Compare.Favorite"), if before then Locale.t(if before.favorite then "Common.Yes" else "Common.No") else none, Locale.t(if after.favorite then "Common.Yes" else "Common.No"))
	local difference = newRate - oldRate
	local line = Ui.text(parent, Locale.t(if difference >= 0 then "Compare.Gain" else "Compare.Drop", { rate = Cards.rate(math.abs(difference)) }), UDim2.new(1, -6, 0, 28), nil, {
		px = 16,
		bold = true,
		align = "center",
		color = if difference >= 0 then Theme.Mint else Theme.Brass,
		order = order + 7,
	})
	line.Name = "Difference"
	if before then
		Parts.note(parent, order + 8, Parts.recipeLine(app, before.catalogId), Theme.Muted, 32)
	end
end

-- Copies that can be spent: not placed, not favourite, not held.
function Parts.usable(app: any): (any) -> boolean
	local placed = app.state:placed()
	return function(item: any): boolean
		return not placed[item.uid] and not item.favorite and item.tradeHold == nil
	end
end

function Parts.dustFor(item: any): number
	return Balance.recycleDust(item)
end

-- Sends one request and reports refusals. `button` is greyed out until the answer arrives.
function Parts.ask(app: any, button: any, op: string, fields: any, done: ((any) -> ())?)
	if button then
		Ui.enable(button, false)
	end
	app.net:manage(op, fields, function(ok: boolean, code: string?, data: any)
		if button and button.Parent then
			Ui.enable(button, true)
		end
		if ok then
			if done then
				done(data)
			end
		else
			app.toast.code(code)
		end
		app.state:fire("answered")
	end)
end

return Parts
