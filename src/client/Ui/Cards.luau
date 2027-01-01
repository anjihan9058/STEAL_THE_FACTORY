--!strict
-- Item cards, tier chips and comparison rows used by several screens.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalogs = require(Shared.Catalogs)
local Balance = require(Shared.Balance)
local Format = require(Shared.Format)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Ui)
local Theme = Ui.Theme
local Glyph = Ui.Glyph

local Cards = {}

export type Shown = { catalogId: string, stars: number, mutation: string }

function Cards.tierColor(tier: string): Color3
	return Theme.list(Catalogs.TierColor[tier] or Catalogs.TierColor.common)
end

function Cards.name(catalogId: string): string
	local producer = Catalogs.producer(catalogId)
	if not producer then
		return catalogId
	end
	return Locale.pick(producer.nameKo, producer.nameEn)
end

function Cards.product(catalogId: string): string
	local producer = Catalogs.producer(catalogId)
	return if producer then Locale.pick(producer.productKo, producer.productEn) else ""
end

-- "3★ Gold Chick Press"
function Cards.title(item: Shown): string
	local parts = {}
	if item.stars > 1 then
		table.insert(parts, item.stars .. "★")
	end
	if item.mutation ~= "normal" then
		table.insert(parts, Locale.t("Mutation." .. item.mutation))
	end
	table.insert(parts, Cards.name(item.catalogId))
	return table.concat(parts, " ")
end

-- Coins per second with one decimal only where it matters.
function Cards.rate(milli: number): string
	local coins = milli / 1_000
	local text = if coins < 100 and coins % 1 ~= 0 then string.format("%.1f", math.floor(coins * 10) / 10) else Format.short(coins, Locale.Language)
	return Locale.t("Unit.PerSecond", { value = text })
end

function Cards.itemRate(item: Shown): number
	return Balance.itemRateMilli(item.catalogId, item.stars, item.mutation)
end

function Cards.tierChip(parent: Instance, tier: string, size: UDim2, position: UDim2?, anchor: Vector2?): Frame
	local chip = Ui.panel(parent, size, position, Cards.tierColor(tier), 0, 8)
	chip.Name = "TierChip"
	chip.AnchorPoint = anchor or Vector2.zero
	Ui.text(chip, Locale.t("Tier." .. tier), UDim2.new(1, -8, 1, -2), UDim2.fromOffset(4, 1), { px = 12, color = Theme.Ink, align = "center", bold = true }).Name = "Text"
	return chip
end

function Cards.setTier(chip: any, tier: string)
	local color = Cards.tierColor(tier)
	if chip.BackgroundColor3 ~= color then
		chip.BackgroundColor3 = color
	end
	Ui.setText(chip.Text, Locale.t("Tier." .. tier))
end

-- Five small stars; earned ones are brass.
function Cards.stars(parent: Instance, stars: number, px: number, position: UDim2, anchor: Vector2?): Frame
	local row = Ui.box(parent, UDim2.fromOffset(px * 5 + 8, px), position, anchor)
	row.Name = "Stars"
	for index = 1, 5 do
		Glyph.draw("star", if index <= stars then Theme.Brass else Theme.Slate, {
			Name = "Star" .. index,
			Size = UDim2.fromOffset(px, px),
			Position = UDim2.fromOffset((index - 1) * (px + 2), 0),
			Parent = row,
		})
	end
	return row
end

function Cards.setStars(row: any, stars: number)
	for index = 1, 5 do
		local star = row:FindFirstChild("Star" .. index)
		if star then
			Glyph.tint(star, if index <= stars then Theme.Brass else Theme.Slate)
		end
	end
end

-- The standard card: picture, name, rate, tier edge and small marks.
function Cards.item(onTap: (any) -> ()): any
	local root = Ui.make("TextButton", {
		Name = "Card",
		BackgroundColor3 = Theme.InkSoft,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Size = UDim2.fromOffset(112, 132),
	})
	Ui.corner(root, 10)
	local edge = Ui.stroke(root, Theme.Slate, 2)
	local card: any = { root = root, edge = edge }
	card.view = Ui.picture(root, "producer", "F01", nil, UDim2.new(1, -12, 0, 72), UDim2.fromOffset(6, 4))
	card.name = Ui.text(root, "", UDim2.new(1, -10, 0, 28), UDim2.fromOffset(5, 76), { px = 13, align = "center" })
	card.rate = Ui.text(root, "", UDim2.new(1, -10, 0, 16), UDim2.new(0, 5, 1, -22), { px = 13, align = "center", color = Theme.Brass, bold = true })
	card.stars = Cards.stars(root, 1, 9, UDim2.new(0, 5, 0, 5))
	card.mark = Ui.box(root, UDim2.fromOffset(18, 18), UDim2.new(1, -5, 0, 5), Vector2.new(1, 0))
	card.markIcon = Glyph.draw("heart", Theme.Danger, { Size = UDim2.fromScale(1, 1), Parent = card.mark })
	card.count = Ui.text(root, "", UDim2.fromOffset(44, 18), UDim2.new(1, -5, 0, 56), { px = 15, align = "right", anchor = Vector2.new(1, 0), bold = true, stroke = true })
	root.Activated:Connect(function()
		if Ui.onPress then
			Ui.onPress()
		end
		onTap(card)
	end)
	return card
end

export type Mark = "heart" | "lock" | "home" | "check" | "swap" | nil

export type FillOptions = { selected: boolean?, mark: Mark, count: number?, faded: boolean?, hideRate: boolean?, rateText: string? }

function Cards.fill(card: any, item: Shown, options: FillOptions?)
	local o: FillOptions = options or {}
	local producer = Catalogs.producer(item.catalogId)
	local tier = if producer then producer.tier else "common"
	Ui.setPicture(card.view, "producer", item.catalogId, item.mutation)
	card.view.ImageTransparency = if o.faded then 0.6 else 0
	Ui.setText(card.name, Cards.title({ catalogId = item.catalogId, stars = 1, mutation = item.mutation }), if o.faded then Theme.Muted else Theme.Text)
	Ui.setText(card.rate, if o.rateText then o.rateText elseif o.hideRate then "" else Cards.rate(Cards.itemRate(item)))
	Cards.setStars(card.stars, item.stars)
	card.edge.Color = if o.selected then Theme.White else Cards.tierColor(tier)
	card.edge.Thickness = if o.selected then 4 else 2
	card.root.BackgroundColor3 = if o.selected then Theme.Slate else Theme.InkSoft
	Ui.show(card.mark, o.mark ~= nil)
	if o.mark then
		Glyph.set(card.markIcon, o.mark, if o.mark == "heart" then Theme.Danger elseif o.mark == "check" then Theme.Mint else Theme.Brass)
	end
	Ui.setText(card.count, if o.count and o.count > 1 then "×" .. o.count else "")
end

-- Label on the left, value on the right.
function Cards.fact(parent: Instance, order: number, label: string, value: string, color: Color3?): Frame
	local row = Ui.box(parent, UDim2.new(1, 0, 0, 24))
	row.LayoutOrder = order
	Ui.text(row, label, UDim2.new(0.44, 0, 1, 0), nil, { px = 14, color = Theme.Muted, body = true })
	Ui.text(row, value, UDim2.new(0.56, 0, 1, 0), UDim2.fromScale(0.44, 0), { px = 15, align = "right", color = color, bold = true }).Name = "Value"
	return row
end

-- Small heading above a group of rows.
function Cards.heading(parent: Instance, order: number, text: string): TextLabel
	return Ui.text(parent, text, UDim2.new(1, -8, 0, 24), nil, { px = 16, color = Theme.Mint, bold = true, order = order })
end

return Cards
