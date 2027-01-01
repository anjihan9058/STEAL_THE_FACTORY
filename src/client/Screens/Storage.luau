--!strict
-- Storage and inbox: identical copies are stacked, and everything destructive asks first.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Cards = require(script.Parent.Parent.Ui.Cards)
local Parts = require(script.Parent.Parts)

local Theme = Ui.Theme
type Stack = { key: string, item: any, uids: { string }, placed: boolean }

local SORTS = { "rate", "rateUp", "new", "id" }

return function(app: any, body: Frame, window: any)
	local state = app.state
	local args = window.args
	local tab: string = args.tab or (if #(state.parts.inbox or {}) > 0 and args.tab == nil and args.inbox then "inbox" else "items")
	local order: string = args.order or "rate"
	local chosen: string? = args.key
	local picking = false
	local picked: { [string]: boolean } = {}
	local stacks: { Stack } = {}
	local bundles: { any } = {}
	local redraw: () -> ()
	local function remember()
		app.screens:remember({ tab = tab, order = order, key = chosen })
	end
	local used, mark = Parts.tabs(body, window, { { "items", Locale.t("Storage.Items") }, { "inbox", Locale.t("Storage.Inbox") } }, tab, function(id: string)
		tab = id
		chosen = nil
		picking = false
		picked = {}
		remember()
		redraw()
	end)
	-- Owners of the wide storage get a second row of buttons where the window is narrow.
	local owner = state.parts.entitlements ~= nil and state.parts.entitlements.P04 == true
	local barHeight = if owner and window.portrait then 102 else 50
	local left, right = Parts.split(body, window, used, 0.58)
	local bar = Ui.box(left, UDim2.new(1, 0, 0, barHeight))
	local sheet = Parts.sheet(right, 0)
	local count = Ui.text(bar, "", UDim2.fromOffset(112, 44), UDim2.fromOffset(6, 2), { px = 16, bold = true })

	local function collect()
		stacks = {}
		local placed = state:placed()
		local index: { [string]: Stack } = {}
		for _, item in state:list(order) do
			local isPlaced = placed[item.uid] ~= nil
			-- Placed items stay separate, the same plain copies share one card.
			local key = if isPlaced then item.uid else table.concat({ item.catalogId, item.stars, item.mutation, item.source, tostring(item.bound), tostring(item.favorite), tostring(item.noDust), item.tradeHold or "" }, "|")
			local stack = index[key]
			if not stack then
				stack = { key = key, item = item, uids = {}, placed = isPlaced }
				index[key] = stack
				table.insert(stacks, stack)
			end
			table.insert(stack.uids, item.uid)
		end
		bundles = state.parts.inbox or {}
	end

	local grid = Ui.grid(left, UDim2.new(1, 0, 1, -barHeight - 4), UDim2.fromOffset(0, barHeight + 4), Vector2.new(104, 128), 6, function()
		return Cards.item(function(card: any)
			if picking and card.stack then
				if Parts.usable(app)(card.stack.item) then
					picked[card.stack.key] = not picked[card.stack.key] or nil
				else
					app.toast.code(if card.stack.item.favorite then "item_locked" else "item_placed")
				end
			else
				chosen = card.key
				remember()
			end
			redraw()
		end)
	end, function(card: any, index: number)
		if tab == "items" then
			local stack = stacks[index]
			card.stack, card.key = stack, stack.key
			Cards.fill(card, stack.item, {
				selected = if picking then picked[stack.key] == true else chosen == stack.key,
				count = #stack.uids,
				mark = if picking and picked[stack.key] then "check" elseif stack.item.tradeHold then "swap" elseif stack.item.favorite then "heart" elseif stack.placed then "home" else nil,
				faded = picking and not Parts.usable(app)(stack.item),
				rateText = Cards.rate(state:rateOf(stack.item)),
			})
		else
			local bundle = bundles[index]
			card.stack, card.key = nil, bundle.id
			Cards.fill(card, bundle, { selected = chosen == bundle.id, count = bundle.count, rateText = Cards.rate(state:rateOf(bundle)) })
		end
	end)

	-- Tool bar: sorting, presets and multi-select recycling
	local function drawBar()
		for _, child in bar:GetChildren() do
			if child:IsA("GuiObject") and child ~= count then
				child:Destroy()
			end
		end
		if tab == "inbox" then
			Ui.show(count, true)
			Ui.setText(count, Locale.t("Storage.Bundles", { n = #bundles }))
			Ui.text(bar, Locale.t(if #bundles >= Config.Economy.InboxBlockBundles then "Storage.InboxFull" else "Storage.InboxInfo"), UDim2.new(1, -130, 0, 44), UDim2.fromOffset(122, 2), { px = 13, color = Theme.Muted, body = true })
			return
		end
		local placedCount = 0
		for _ in state.parts.slots or {} do
			placedCount += 1
		end
		local limits = state.parts.limits
		Ui.setText(count, Locale.t("Storage.Count", { n = state.itemCount - placedCount, max = if limits then limits.capacity else 20 }))
		Ui.show(count, not picking)
		if picking then
			local uids, dust = {}, 0
			for _, stack in stacks do
				if picked[stack.key] then
					for _, uid in stack.uids do
						table.insert(uids, uid)
						dust += Parts.dustFor(stack.item)
					end
				end
			end
			local go
			go = Ui.button(bar, Locale.t("Storage.RecycleN", { n = #uids, dust = dust }), UDim2.fromOffset(190, 48), UDim2.new(1, -2, 0, 0), {
				anchor = Vector2.new(1, 0),
				style = "danger",
				glyph = "recycle",
				px = 14,
				onTap = function()
					local lines = {}
					for _, stack in stacks do
						if picked[stack.key] then
							table.insert(lines, { Cards.title(stack.item) .. " ×" .. #stack.uids .. "  −" .. Cards.rate(state:rateOf(stack.item) * #stack.uids) })
						end
					end
					table.insert(lines, { Locale.t("Recycle.Result", { dust = dust, total = state.wallet.dust + dust }), "good" })
					table.insert(lines, { Locale.t("Recycle.NoUndo"), "warn" })
					app.screens:confirm({
						title = Locale.t("Recycle.Title", { n = #uids }),
						lines = lines,
						yes = Locale.t("Recycle.Yes"),
						tone = "danger",
						onYes = function()
							Parts.ask(app, nil, "recycle", { uidList = uids, inventoryRev = state.inventoryRev }, function(data: any)
								app.toast.show(Locale.t("Recycle.Done", { dust = data.dust }), "good")
								picking, picked = false, {}
								redraw()
							end)
						end,
					})
				end,
			})
			Ui.enable(go, #uids > 0 and #uids <= Config.Net.MaxUids)
			Ui.button(bar, Locale.t("Common.Cancel"), UDim2.fromOffset(90, 48), UDim2.new(1, -198, 0, 0), {
				anchor = Vector2.new(1, 0),
				px = 14,
				onTap = function()
					picking, picked = false, {}
					redraw()
				end,
			})
			return
		end
		Ui.button(bar, "", UDim2.fromOffset(52, 48), UDim2.new(1, -2, 0, 0), {
			anchor = Vector2.new(1, 0),
			glyph = "recycle",
			style = "plain",
			onTap = function()
				picking, chosen = true, nil
				redraw()
			end,
		}).Name = "PickMode"
		Ui.button(bar, Locale.t("Sort." .. order), UDim2.fromOffset(104, 48), UDim2.new(1, -60, 0, 0), {
			anchor = Vector2.new(1, 0),
			px = 14,
			onTap = function()
				local at = table.find(SORTS, order) or 1
				order = SORTS[at % #SORTS + 1]
				remember()
				redraw()
			end,
		}).Name = "Sort"
		-- Three saved orders for warehouse owners: a tap uses one, and the star stores the current order.
		if owner then
			for preset = 1, 3 do
				local saved = state.parts.equipped["preset" .. preset]
				Ui.button(bar, tostring(preset), UDim2.fromOffset(48, 48), if window.portrait then UDim2.new(1, -2 - (3 - preset) * 52, 0, 52) else UDim2.new(1, -170 - (3 - preset) * 52, 0, 0), {
					anchor = Vector2.new(1, 0),
					px = 16,
					style = if saved == order then "good" else "plain",
					onTap = function()
						if saved and saved ~= order then
							order = saved
							remember()
							redraw()
						else
							Parts.ask(app, nil, "sortPreset", { amount = preset, value = order }, function()
								app.toast.show(Locale.t("Sort.Saved", { n = preset, name = Locale.t("Sort." .. order) }), "good")
							end)
						end
					end,
				})
			end
		end
	end

	local function sheetButton(index: number, text: string, glyph: string, style: string, onTap: (any) -> ()): any
		local button
		button = Ui.button(sheet, text, UDim2.new(1, -8, 0, 50), nil, {
			order = index,
			glyph = glyph,
			style = style,
			onTap = function()
				onTap(button)
			end,
		})
		return button
	end

	local function drawItem(stack: Stack)
		local item = stack.item
		Parts.hero(sheet, 1, item)
		Cards.fact(sheet, 2, Locale.t("Compare.Income"), Cards.rate(state:rateOf(item)), Theme.Brass)
		Cards.fact(sheet, 3, Locale.t("Item.Product"), Cards.product(item.catalogId))
		Cards.fact(sheet, 4, Locale.t("Item.Source"), Parts.sourceName(item.source))
		Cards.fact(sheet, 5, Locale.t("Compare.Bound"), Parts.boundText(item))
		Parts.note(sheet, 6, Parts.recipeLine(app, item.catalogId), nil, 32)
		if not stack.placed then
			sheetButton(10, Locale.t("Storage.Place"), "pin", "primary", function()
				app.screens:open("place", { uid = item.uid })
			end)
		end
		sheetButton(11, Locale.t(if item.favorite then "Storage.Unfavorite" else "Storage.Favorite"), "heart", "plain", function(button: any)
			Parts.ask(app, button, "favorite", { uidList = { item.uid }, value = not item.favorite }, function()
				chosen = nil
				redraw()
			end)
		end)
		if item.stars < Config.Economy.MaxStars then
			sheetButton(12, Locale.t("Storage.Evolve"), "star", "good", function()
				app.screens:open("research", { tab = "evolve", key = item.catalogId .. ":" .. item.stars })
			end)
		end
		if item.mutation ~= "glitch" then
			sheetButton(13, Locale.t("Storage.Mutate"), "flask", "good", function()
				app.screens:open("research", { tab = "mutate", uid = item.uid })
			end)
		end
		sheetButton(14, Locale.t("Storage.Dex"), "book", "plain", function()
			app.screens:open("dex", { id = item.catalogId })
		end)
		if Parts.usable(app)(item) then
			local dust = Parts.dustFor(item)
			sheetButton(15, Locale.t("Storage.Recycle", { dust = dust }), "recycle", "danger", function()
				app.screens:confirm({
					title = Locale.t("Recycle.Title", { n = 1 }),
					lines = {
						{ Cards.title(item) },
						{ Locale.t("Recycle.Income", { rate = Cards.rate(state:rateOf(item)) }) },
						{ Locale.t("Recycle.Result", { dust = dust, total = state.wallet.dust + dust }), "good" },
						{ Locale.t("Recycle.NoUndo"), "warn" },
					},
					yes = Locale.t("Recycle.Yes"),
					tone = "danger",
					onYes = function()
						Parts.ask(app, nil, "recycle", { uidList = { item.uid }, inventoryRev = state.inventoryRev }, function(data: any)
							app.toast.show(Locale.t("Recycle.Done", { dust = data.dust }), "good")
						end)
					end,
				})
			end)
		end
	end

	local function drawBundle(bundle: any)
		Parts.hero(sheet, 1, bundle)
		Cards.fact(sheet, 2, Locale.t("Compare.Income"), Cards.rate(state:rateOf(bundle)), Theme.Brass)
		Cards.fact(sheet, 3, Locale.t("Inbox.Count"), "×" .. bundle.count)
		Cards.fact(sheet, 4, Locale.t("Item.Source"), Parts.sourceName(bundle.source))
		Parts.note(sheet, 5, Locale.t("Inbox.Safe"), nil, 32)
		sheetButton(10, Locale.t("Inbox.Take"), "box", "primary", function(button: any)
			Parts.ask(app, button, "claimInbox", { key = bundle.id, amount = 1 }, function() end)
		end)
		if bundle.count > 1 then
			sheetButton(11, Locale.t("Inbox.TakeAll", { n = bundle.count }), "box", "good", function(button: any)
				Parts.ask(app, button, "claimInbox", { key = bundle.id, amount = math.min(1_000, bundle.count) }, function(data: any)
					app.toast.show(Locale.t("Inbox.Took", { n = data.count }), "good")
				end)
			end)
		end
		local dust = Parts.dustFor(bundle)
		sheetButton(12, Locale.t("Inbox.Recycle", { n = bundle.count, dust = dust * bundle.count }), "recycle", "danger", function()
			app.screens:confirm({
				title = Locale.t("Recycle.Title", { n = bundle.count }),
				lines = {
					{ Cards.title(bundle) .. " ×" .. bundle.count },
					{ Locale.t("Recycle.Result", { dust = dust * bundle.count, total = state.wallet.dust + dust * bundle.count }), "good" },
					{ Locale.t("Recycle.NoUndo"), "warn" },
				},
				yes = Locale.t("Recycle.Yes"),
				tone = "danger",
				onYes = function()
					Parts.ask(app, nil, "recycleInbox", { key = bundle.id, amount = math.min(1_000, bundle.count) }, function(data: any)
						app.toast.show(Locale.t("Recycle.Done", { dust = data.dust }), "good")
					end)
				end,
			})
		end)
	end

	function redraw()
		mark(tab)
		collect()
		drawBar()
		grid:set(if tab == "items" then #stacks else #bundles)
		Ui.clear(sheet)
		if tab == "items" then
			for _, stack in stacks do
				if stack.key == chosen then
					drawItem(stack)
					return
				end
			end
			Parts.note(sheet, 1, Locale.t(if picking then "Storage.PickInfo" else "Storage.Choose"), nil, 60)
			if #stacks == 0 then
				Parts.note(sheet, 2, Locale.t("Place.Nothing"), nil, 44)
			end
		else
			for _, bundle in bundles do
				if bundle.id == chosen then
					drawBundle(bundle)
					return
				end
			end
			Parts.note(sheet, 1, Locale.t(if #bundles == 0 then "Inbox.Empty" else "Storage.Choose"), nil, 60)
		end
	end
	return {
		refresh = Parts.opening(redraw, grid, function(): { any }
			return if tab == "items" then stacks :: { any } else bundles
		end, function(): string?
			return chosen
		end),
		close = function()
			grid:close()
		end,
	}
end
