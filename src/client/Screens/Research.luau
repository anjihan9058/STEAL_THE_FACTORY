--!strict
-- Craft bench: coins, shards, star evolution, special recipes, mutation research and the dust shop.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalogs = require(Shared.Catalogs)
local Config = require(Shared.Config)
local Balance = require(Shared.Balance)
local Format = require(Shared.Format)
local Recipes = require(Shared.Recipes)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Cards = require(script.Parent.Parent.Ui.Cards)
local Parts = require(script.Parent.Parts)

local Theme = Ui.Theme
local E = Config.Economy
local TABS = { "direct", "shards", "evolve", "recipe", "mutate" }

type Group = { key: string, catalogId: string, stars: number, uids: { string }, items: { any } }

return function(app: any, body: Frame, window: any)
	local state = app.state
	local args = window.args
	local tab: string = args.tab or "direct"
	local chosen: string? = args.key or args.uid or args.id
	local entries: { any } = {}
	local redraw: () -> ()
	local function remember()
		app.screens:remember({ tab = tab, key = chosen })
	end
	local names = {}
	for _, id in TABS do
		table.insert(names, { id, Locale.t("Research." .. id) })
	end
	local used, mark = Parts.tabs(body, window, names, tab, function(id: string)
		tab = id
		chosen = nil
		remember()
		redraw()
	end)
	local left, right = Parts.split(body, window, used, 0.52)
	local sheet = Parts.sheet(right, 62)
	local foot = Ui.box(right, UDim2.new(1, -16, 0, 54), UDim2.new(0, 8, 1, -60))

	-- Three equal copies make one; lists are built so the plainest copies are used first.
	local function groups(): { Group }
		local usable = Parts.usable(app)
		local found: { [string]: Group } = {}
		local list: { Group } = {}
		for _, item in state:list("rateUp") do
			if usable(item) and item.stars < E.MaxStars then
				local key = item.catalogId .. ":" .. item.stars
				local group = found[key]
				if not group then
					group = { key = key, catalogId = item.catalogId, stars = item.stars, uids = {}, items = {} }
					found[key] = group
					table.insert(list, group)
				end
				table.insert(group.uids, item.uid)
				table.insert(group.items, item)
			end
		end
		table.sort(list, function(a: Group, b: Group): boolean
			local readyA, readyB = #a.uids >= 3, #b.uids >= 3
			if readyA ~= readyB then
				return readyA
			end
			return if #a.uids ~= #b.uids then #a.uids > #b.uids else a.key < b.key
		end)
		return list
	end

	local function collect()
		entries = {}
		if tab == "direct" then
			for index = 1, E.DirectCraftLast do
				table.insert(entries, { id = Catalogs.Producers[index].id })
			end
		elseif tab == "shards" then
			for _, producer in Catalogs.Producers do
				if Balance.shardCost(producer.id) then
					table.insert(entries, { id = producer.id, have = state:shards(producer.id), need = Balance.shardCost(producer.id) })
				end
			end
			table.sort(entries, function(a: any, b: any): boolean
				local ra, rb = a.have / a.need, b.have / b.need
				return if ra ~= rb then ra > rb else a.id < b.id
			end)
		elseif tab == "evolve" then
			for _, group in groups() do
				table.insert(entries, { id = group.key, group = group })
			end
		elseif tab == "recipe" then
			for _, recipe in Recipes.List do
				table.insert(entries, { id = recipe.id, recipe = recipe })
			end
		else
			for _, item in state:list("rate", function(item: any): boolean
				return item.mutation ~= "glitch" and item.tradeHold == nil
			end) do
				table.insert(entries, { id = item.uid, item = item })
			end
		end
	end

	local grid = Ui.grid(left, UDim2.fromScale(1, 1), nil, Vector2.new(104, 128), 6, function()
		return Cards.item(function(card: any)
			chosen = card.key
			remember()
			redraw()
		end)
	end, function(card: any, index: number)
		local entry = entries[index]
		card.key = entry.id
		if tab == "direct" then
			local price = Balance.directPrice(entry.id) or 0
			Cards.fill(card, { catalogId = entry.id, stars = 1, mutation = "normal" }, { selected = chosen == entry.id, faded = state:coins() < price, rateText = Format.short(price, Locale.Language) .. "C" })
		elseif tab == "shards" then
			Cards.fill(card, { catalogId = entry.id, stars = 1, mutation = "normal" }, { selected = chosen == entry.id, faded = entry.have == 0, mark = if entry.have >= entry.need then "check" else nil, rateText = entry.have .. "/" .. entry.need })
		elseif tab == "evolve" then
			local group: Group = entry.group
			Cards.fill(card, { catalogId = group.catalogId, stars = group.stars, mutation = "normal" }, { selected = chosen == entry.id, faded = #group.uids < 3, count = #group.uids, mark = if #group.uids >= 3 then "check" else nil, rateText = math.min(#group.uids, 3) .. "/3" })
		elseif tab == "recipe" then
			local _, have = Recipes.pick(entry.recipe, state.items, Parts.usable(app))
			local ready = 0
			for _, id in entry.recipe.materials do
				ready += math.min(1, have[id] or 0)
			end
			Cards.fill(card, { catalogId = entry.id, stars = 1, mutation = "normal" }, { selected = chosen == entry.id, faded = ready < 3, mark = if ready == 3 then "check" else nil, rateText = ready .. "/3" })
		else
			Cards.fill(card, entry.item, { selected = chosen == entry.id, mark = if state:slotOf(entry.item.uid) then "home" elseif entry.item.favorite then "heart" else nil, rateText = Cards.rate(state:rateOf(entry.item)) })
		end
	end)

	local function made(data: any)
		if not data then
			return
		end
		app.sound:play("arrive")
		local item = { catalogId = data.catalogId, stars = data.stars or 1, mutation = data.mutation or "normal" }
		app.toast.show(Locale.t(if data.where == "inbox" then "Storage.Full" else "Research.Made", { name = Cards.title(item) }), "good")
	end

	local function footer(text: string, glyph: string, on: boolean, onTap: (any) -> ())
		local button
		button = Ui.button(foot, text, UDim2.fromScale(1, 1), nil, {
			style = "primary",
			glyph = glyph,
			onTap = function()
				onTap(button)
			end,
		})
		Ui.enable(button, on)
		return button
	end

	local function drawDirect(id: string)
		local price = Balance.directPrice(id) or 0
		local item = { catalogId = id, stars = 1, mutation = "normal" }
		Parts.hero(sheet, 1, item)
		Cards.fact(sheet, 2, Locale.t("Compare.Income"), Cards.rate(state:rateOf(item)), Theme.Brass)
		Cards.fact(sheet, 3, Locale.t("Item.Product"), Cards.product(id))
		Cards.fact(sheet, 4, Locale.t("Research.Price"), Format.short(price, Locale.Language) .. "C", if state:coins() >= price then Theme.Mint else Theme.Danger)
		Parts.note(sheet, 5, Locale.t("Research.DirectInfo"), nil, 50)
		footer(Locale.t("Research.Make"), "hammer", state:coins() >= price, function(button: any)
			Parts.ask(app, button, "directCraft", { recipeId = id }, made)
		end)
	end

	local function drawShards(entry: any)
		local item = { catalogId = entry.id, stars = 1, mutation = "normal" }
		local producer = Catalogs.mustProducer(entry.id)
		Parts.hero(sheet, 1, item)
		Cards.fact(sheet, 2, Locale.t("Compare.Income"), Cards.rate(state:rateOf(item)), Theme.Brass)
		Cards.fact(sheet, 3, Locale.t("Research.Shards"), entry.have .. " / " .. entry.need, if entry.have >= entry.need then Theme.Mint else Theme.Text)
		local goals = state.parts.goals or {}
		local isGoal = goals.craftGoal == entry.id
		Ui.button(sheet, Locale.t(if isGoal then "Research.GoalOff" else "Research.GoalOn"), UDim2.new(1, -8, 0, 48), nil, {
			order = 4,
			glyph = "pin",
			style = if isGoal then "good" else "plain",
			onTap = function()
				Parts.ask(app, nil, "craftGoal", { recipeId = if isGoal then nil else entry.id })
			end,
		})
		local limits = state.parts.limits
		local left = E.ShardDailyLimit - (if limits then limits.shardShop or 0 else 0)
		local price = Balance.shardPrice(entry.id) or 0
		Cards.heading(sheet, 5, Locale.t("Research.ShardShop"))
		Parts.note(sheet, 6, Locale.t("Research.ShardShopInfo", { price = price, left = left }), nil, 34)
		local buys = Ui.box(sheet, UDim2.new(1, -8, 0, 50))
		buys.LayoutOrder = 7
		for index, amount in { 1, 5, 10 } do
			local button
			button = Ui.button(buys, "+" .. amount .. " · " .. price * amount .. "D", UDim2.new(1 / 3, -4, 1, 0), UDim2.new((index - 1) / 3, 2, 0, 0), {
				px = 14,
				onTap = function()
					Parts.ask(app, button, "buyShards", { recipeId = entry.id, amount = amount }, function()
						app.toast.show(Locale.t("Research.ShardsBought", { name = Cards.name(entry.id), n = amount }), "good")
					end)
				end,
			})
			Ui.enable(button, amount <= left and state.wallet.dust >= price * amount)
		end
		Parts.note(sheet, 8, Locale.t("Research.ShardInfo", { tier = Locale.t("Tier." .. producer.tier) }), nil, 50)
		footer(Locale.t("Research.MakeShards"), "hammer", entry.have >= entry.need, function(button: any)
			Parts.ask(app, button, "shardCraft", { recipeId = entry.id }, made)
		end)
	end

	local function evolveLines(group: Group, sets: number): ({ { any } }, { string })
		local uids: { string } = {}
		local lines: { { any } } = {}
		for set = 1, sets do
			local trio: { any } = {}
			for offset = 1, 3 do
				local item = group.items[(set - 1) * 3 + offset]
				table.insert(trio, item)
				table.insert(uids, item.uid)
				table.insert(lines, { "− " .. Cards.title(item), "muted" })
			end
			local mutation, bound = Balance.evolveResult(trio)
			table.insert(lines, {
				"→ " .. Cards.title({ catalogId = group.catalogId, stars = group.stars + 1, mutation = mutation }) .. (if bound then " · " .. Locale.t("Item.Bound") else ""),
				"good",
			})
		end
		return lines, uids
	end

	local function drawEvolve(group: Group)
		local now = { catalogId = group.catalogId, stars = group.stars, mutation = "normal" }
		local after = { catalogId = group.catalogId, stars = group.stars + 1, mutation = "normal" }
		if #group.uids >= 3 then
			after.mutation = (Balance.evolveResult({ group.items[1], group.items[2], group.items[3] }))
		end
		Parts.hero(sheet, 1, after)
		Cards.fact(sheet, 2, Locale.t("Research.Before"), Cards.rate(state:rateOf(now)))
		Cards.fact(sheet, 3, Locale.t("Research.After"), Cards.rate(state:rateOf(after)), Theme.Brass)
		Cards.fact(sheet, 4, Locale.t("Research.Copies"), #group.uids .. " / 3", if #group.uids >= 3 then Theme.Mint else Theme.Danger)
		Parts.note(sheet, 5, Locale.t("Research.EvolveInfo"), nil, 50)
		local sets = math.min(math.floor(#group.uids / 3), math.floor(Config.Net.MaxUids / 3))
		local function run(count: number)
			local lines, uids = evolveLines(group, count)
			app.screens:confirm({
				title = Locale.t("Research.EvolveAsk", { n = count * 3 }),
				lines = lines,
				yes = Locale.t("Research.Evolve"),
				onYes = function()
					Parts.ask(app, nil, "evolve", { uidList = uids, inventoryRev = state.inventoryRev }, function(data: any)
						app.sound:play("arrive")
						app.toast.show(Locale.t("Research.Evolved", { n = #data.results }), "good")
						chosen = nil
						redraw()
					end)
				end,
			})
		end
		if sets > 1 then
			Ui.button(sheet, Locale.t("Research.EvolveAll", { n = sets }), UDim2.new(1, -8, 0, 50), nil, {
				order = 6,
				glyph = "star",
				style = "good",
				onTap = function()
					run(sets)
				end,
			})
		end
		footer(Locale.t("Research.Evolve"), "star", sets >= 1, function()
			run(1)
		end)
	end

	local function drawRecipe(recipe: any)
		local item = { catalogId = recipe.id, stars = 1, mutation = "normal" }
		Parts.hero(sheet, 1, item)
		local uids, have = Recipes.pick(recipe, state.items, Parts.usable(app))
		local sum = 0
		for index, id in recipe.materials do
			local row = Ui.box(sheet, UDim2.new(1, -8, 0, 40))
			row.LayoutOrder = 1 + index
			Ui.picture(row, "producer", id, nil, UDim2.fromOffset(38, 38))
			Ui.text(row, Cards.name(id), UDim2.new(1, -112, 1, -8), UDim2.fromOffset(44, 4), { px = 14 })
			Ui.text(row, (have[id] or 0) .. " / 1", UDim2.fromOffset(60, 24), UDim2.new(1, 0, 0, 8), { px = 15, align = "right", bold = true, anchor = Vector2.new(1, 0), color = if (have[id] or 0) > 0 then Theme.Mint else Theme.Danger })
		end
		local lostMutation = false
		for _, uid in uids do
			local material = state.items[uid]
			sum += state:rateOf(material)
			lostMutation = lostMutation or material.mutation ~= "normal"
		end
		local after = state:rateOf(item)
		Cards.fact(sheet, 6, Locale.t("Research.Before"), Cards.rate(sum))
		Cards.fact(sheet, 7, Locale.t("Research.After"), Cards.rate(after), if after >= sum then Theme.Mint else Theme.Brass)
		-- A drop in income is said plainly, in yellow, before anything is spent.
		if #uids == 3 and after < sum then
			Parts.note(sheet, 8, Locale.t("Research.RecipeDrop", { rate = Cards.rate(sum - after) }), Theme.Brass, 34)
		end
		if lostMutation then
			Parts.note(sheet, 9, Locale.t("Research.MutationLost"), Theme.Brass, 34)
		end
		Parts.note(sheet, 10, Locale.t("Research.RecipeInfo"), nil, 50)
		local goals = state.parts.goals or {}
		local tracked = goals.tracked == recipe.id
		Ui.button(sheet, Locale.t(if tracked then "Research.Untrack" else "Research.Track"), UDim2.new(1, -8, 0, 48), nil, {
			order = 11,
			glyph = "pin",
			style = if tracked then "good" else "plain",
			onTap = function()
				Parts.ask(app, nil, "track", { recipeId = if tracked then nil else recipe.id })
			end,
		})
		footer(Locale.t("Research.Combine"), "flask", #uids == 3, function()
			local lines: { { any } } = {}
			for _, uid in uids do
				table.insert(lines, { "− " .. Cards.title(state.items[uid]), "muted" })
			end
			table.insert(lines, { "→ " .. Cards.name(recipe.id) .. " · " .. Locale.t("Item.Bound"), "good" })
			table.insert(lines, { Locale.t("Research.MutationGone"), "warn" })
			if after < sum then
				table.insert(lines, { Locale.t("Research.RecipeDrop", { rate = Cards.rate(sum - after) }), "warn" })
			end
			app.screens:confirm({
				title = Locale.t("Research.CombineAsk"),
				lines = lines,
				yes = Locale.t("Research.Combine"),
				onYes = function()
					Parts.ask(app, nil, "recipeCraft", { recipeId = recipe.id, uidList = uids, inventoryRev = state.inventoryRev }, function(data: any)
						made(data)
						app.screens:close()
					end)
				end,
			})
		end)
	end

	local function drawMutate(item: any)
		Parts.hero(sheet, 1, item)
		Cards.fact(sheet, 2, Locale.t("Compare.Income"), Cards.rate(state:rateOf(item)), Theme.Brass)
		Parts.note(sheet, 3, Locale.t("Research.MutateInfo"), nil, 34)
		local rank = (Catalogs.mutation(item.mutation) :: any).rank
		for index, mutation in Catalogs.Mutations do
			if mutation.rank > rank then
				local after = { catalogId = item.catalogId, stars = item.stars, mutation = mutation.id }
				local row
				row = Ui.button(sheet, "", UDim2.new(1, -8, 0, 54), nil, {
					order = 10 + index,
					onTap = function()
						app.screens:confirm({
							title = Locale.t("Research.MutateAsk", { name = Locale.t("Mutation." .. mutation.id) }),
							lines = {
								{ Cards.title(item) .. " → " .. Cards.title(after) },
								{ Locale.t("Research.MutateGain", { rate = Cards.rate(state:rateOf(after) - state:rateOf(item)) }), "good" },
								{ Locale.t("Research.MutateCost", { n = mutation.researchCost }), "warn" },
								{ Locale.t("Research.Certain"), "muted" },
							},
							yes = Locale.t("Research.Start"),
							onYes = function()
								Parts.ask(app, row, "mutate", { uidList = { item.uid }, key = mutation.id }, function()
									app.sound:play("arrive")
									app.toast.show(Locale.t("Research.Mutated", { name = Cards.title(after) }), "good")
								end)
							end,
						})
					end,
				})
				local face = row:FindFirstChild("Face") :: Frame
				Ui.picture(face, "producer", item.catalogId, mutation.id, UDim2.fromOffset(44, 44), UDim2.fromOffset(4, 3))
				Ui.text(face, Locale.t("Mutation." .. mutation.id) .. " ×" .. string.format("%.2f", mutation.mult100 / 100), UDim2.new(0.5, -52, 1, -10), UDim2.fromOffset(54, 5), { px = 15, bold = true })
				Ui.text(face, mutation.researchCost .. "D", UDim2.new(0.5, -12, 1, -10), UDim2.new(0.5, 4, 0, 5), { px = 15, align = "right", bold = true, color = if state.wallet.dust >= mutation.researchCost then Theme.Violet else Theme.Muted })
				Ui.enable(row, state.wallet.dust >= mutation.researchCost)
			end
		end
	end

	function redraw()
		mark(tab)
		collect()
		grid:set(#entries)
		Ui.clear(sheet)
		Ui.clear(foot)
		for _, entry in entries do
			if entry.id == chosen then
				if tab == "direct" then
					drawDirect(entry.id)
				elseif tab == "shards" then
					drawShards(entry)
				elseif tab == "evolve" then
					drawEvolve(entry.group)
				elseif tab == "recipe" then
					drawRecipe(entry.recipe)
				else
					drawMutate(entry.item)
				end
				return
			end
		end
		Parts.note(sheet, 1, Locale.t(if #entries == 0 then "Research.Empty" else "Research." .. tab .. "Help"), nil, 90)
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
