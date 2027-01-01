--!strict
-- The factory floor: twelve slots, replacement candidates and a full before/after comparison.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Balance = require(Shared.Balance)
local Format = require(Shared.Format)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Cards = require(script.Parent.Parent.Ui.Cards)
local Parts = require(script.Parent.Parts)

local Theme = Ui.Theme

return function(app: any, body: Frame, window: any)
	local state = app.state
	local args = window.args
	-- `uid`: an item waiting for a slot. `slot`: a slot waiting for an item.
	local uid: string? = args.uid
	local slot: number? = args.slot
	local left, right = Parts.split(body, window, 30, 0.56)
	local guide = Ui.text(body, "", UDim2.new(1, -8, 0, 26), UDim2.fromOffset(4, 0), { px = 15, color = Theme.Mint })
	local sheet = Parts.sheet(right, 60)
	local foot = Ui.box(right, UDim2.new(1, -16, 0, 52), UDim2.new(0, 8, 1, -58))
	local cards: { any } = {}
	local order: { number } = {}
	local redraw: () -> ()

	local function remember()
		app.screens:remember({ uid = uid, slot = slot })
	end

	-- Slots: free ones first, then the lowest earners, whenever an item is waiting for a place.
	local function sortSlots()
		order = {}
		for index = 1, Config.Economy.MaxSlots do
			table.insert(order, index)
		end
		if not uid then
			return
		end
		local slots = state.parts.slots or {}
		local count = state:slotCount()
		local function weight(index: number): number
			if index > count then
				return math.huge
			end
			local placed = slots[tostring(index)]
			local item = if placed then state.items[placed] else nil
			return if item then state:rateOf(item) else -1
		end
		table.sort(order, function(a: number, b: number): boolean
			local wa, wb = weight(a), weight(b)
			return if wa ~= wb then wa < wb else a < b
		end)
	end

	local grid: any = nil
	grid = Ui.grid(left, UDim2.fromScale(1, 1), nil, Vector2.new(104, 126), 6, function()
		local card = Cards.item(function(card: any)
			local picked = card.slot
			if picked > state:slotCount() then
				app.screens:open("upgrade")
				return
			end
			slot = picked
			remember()
			redraw()
		end)
		card.empty = Ui.text(card.root, "", UDim2.new(1, -12, 0, 60), UDim2.new(0, 6, 0.5, -34), { px = 15, align = "center", color = Theme.Muted })
		card.number = Ui.text(card.root, "", UDim2.fromOffset(20, 18), UDim2.new(1, -24, 1, -22), { px = 13, align = "right", color = Theme.Muted })
		table.insert(cards, card)
		return card
	end, function(card: any, index: number)
		local number = order[index]
		card.slot = number
		local placed = (state.parts.slots or {})[tostring(number)]
		local item = if placed then state.items[placed] else nil
		local open = number <= state:slotCount()
		Ui.show(card.view, item ~= nil)
		Ui.show(card.name, item ~= nil)
		Ui.show(card.rate, item ~= nil)
		Ui.show(card.stars, item ~= nil)
		Ui.show(card.empty, item == nil)
		Ui.setText(card.number, tostring(number))
		if item then
			Cards.fill(card, item, { selected = slot == number, mark = if item.favorite then "heart" else nil, rateText = Cards.rate(state:rateOf(item)) })
		else
			Ui.show(card.mark, not open)
			Ui.setText(card.count, "")
			if not open then
				Ui.Glyph.set(card.markIcon, "lock", Theme.Muted)
			end
			card.edge.Color = if slot == number then Theme.White elseif open then Theme.Mint else Theme.Slate
			card.edge.Thickness = if slot == number then 4 else 2
			card.root.BackgroundColor3 = if open then Theme.InkSoft else Theme.Ink
			local price = Balance.slotPrice(number)
			Ui.setText(card.empty, if open then Locale.t("Place.Empty") elseif number == state:slotCount() + 1 and price then Locale.t("Place.Locked", { price = Format.short(price, Locale.Language) }) else Locale.t("Place.LockedLater"))
		end
	end)

	local function place(button: any, item: any, number: number)
		Parts.ask(app, button, "place", { uidList = { item.uid }, slot = number }, function()
			app.toast.show(Locale.t("Place.Done", { name = Cards.name(item.catalogId) }), "good")
			app.sound:play("connect")
			uid = nil
			slot = number
			remember()
			redraw()
		end)
	end

	function redraw()
		sortSlots()
		grid:set(Config.Economy.MaxSlots)
		Ui.clear(sheet)
		Ui.clear(foot)
		local waiting = if uid then state.items[uid] else nil
		if uid and not waiting then
			uid = nil
			remember()
		end
		local slots = state.parts.slots or {}
		local current = if slot and slots[tostring(slot)] then state.items[slots[tostring(slot)]] else nil
		if waiting then
			local free = state:freeSlot()
			Ui.setText(guide, Locale.t(if free then "Place.PickFree" else "Place.PickFull", { name = Cards.name(waiting.catalogId) }))
			local target = slot or free
			if target then
				local before = if slots[tostring(target)] then state.items[slots[tostring(target)]] else nil
				Cards.heading(sheet, 1, Locale.t("Place.SlotN", { n = target }))
				Parts.compare(app, sheet, 10, before, waiting)
				local button
				button = Ui.button(foot, Locale.t(if before then "Place.Replace" else "Place.Put"), UDim2.fromScale(1, 1), nil, {
					style = "primary",
					glyph = "check",
					onTap = function()
						place(button, waiting, target)
					end,
				})
			else
				Parts.note(sheet, 1, Locale.t("Place.ChooseSlot"), nil, 50)
			end
			return
		end
		Ui.setText(guide, Locale.t("Place.Guide"))
		if current then
			Parts.hero(sheet, 1, current)
			Cards.fact(sheet, 2, Locale.t("Compare.Income"), Cards.rate(state:rateOf(current)), Theme.Brass)
			Cards.fact(sheet, 3, Locale.t("Item.Product"), Cards.product(current.catalogId))
			Cards.fact(sheet, 4, Locale.t("Compare.Bound"), Parts.boundText(current))
		end
		if slot then
			Cards.heading(sheet, 10, Locale.t(if current then "Place.Swap" else "Place.Choose", { n = slot }))
			local placed = state:placed()
			local options = state:list("rate", function(item: any): boolean
				return not placed[item.uid] and item.tradeHold == nil
			end)
			if #options == 0 then
				Parts.note(sheet, 11, Locale.t("Place.Nothing"), nil, 44)
				Ui.button(sheet, Locale.t("Screen.research"), UDim2.new(1, -8, 0, 50), nil, {
					order = 12,
					glyph = "flask",
					style = "good",
					onTap = function()
						app.screens:open("research")
					end,
				})
			end
			for index = 1, math.min(#options, 20) do
				local item = options[index]
				local difference = state:rateOf(item) - (if current then state:rateOf(current) else 0)
				local row = Ui.button(sheet, "", UDim2.new(1, -8, 0, 54), nil, {
					order = 20 + index,
					onTap = function()
						uid = item.uid
						remember()
						redraw()
					end,
				})
				local face = row:FindFirstChild("Face") :: Frame
				Ui.picture(face, "producer", item.catalogId, item.mutation, UDim2.fromOffset(44, 44), UDim2.fromOffset(4, 3))
				Ui.text(face, Cards.title(item), UDim2.new(1, -150, 1, -10), UDim2.fromOffset(54, 5), { px = 14 })
				Ui.text(face, (if difference >= 0 then "+" else "−") .. Cards.rate(math.abs(difference)), UDim2.fromOffset(90, 30), UDim2.new(1, -96, 0, 10), { px = 14, align = "right", bold = true, color = if difference >= 0 then Theme.Mint else Theme.Brass })
			end
			if current then
				local button
				button = Ui.button(foot, Locale.t("Place.Remove"), UDim2.fromScale(1, 1), nil, {
					glyph = "box",
					onTap = function()
						Parts.ask(app, button, "unplace", { slot = slot }, function()
							redraw()
						end)
					end,
				})
			end
		else
			Parts.note(sheet, 1, Locale.t("Place.ChooseSlot"), nil, 50)
			Cards.fact(sheet, 2, Locale.t("Home.Income"), Cards.rate(state.wallet.rate), Theme.Brass)
			Cards.fact(sheet, 3, Locale.t("Income.Bonus"), "+" .. (state:bonus() - 100) .. "%")
		end
	end
	return {
		refresh = redraw,
		close = function()
			grid:close()
		end,
	}
end
