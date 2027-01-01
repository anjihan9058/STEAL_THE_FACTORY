--!strict
-- Exchange between two people: request, offers, both confirm, five seconds to look again, both finish.

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Cards = require(script.Parent.Parent.Ui.Cards)
local Parts = require(script.Parent.Parts)

local Theme = Ui.Theme
local T = Config.Trade

-- The same rule the server applies; the screen only uses it to grey out cards.
local function tradeable(app: any, item: any): boolean
	return (item.source == "central" or item.source == "node")
		and not item.bound
		and not item.favorite
		and not item.noDust
		and item.tradeHold == nil
		and app.state:slotOf(item.uid) == nil
end

return function(app: any, body: Frame, window: any)
	local state = app.state
	local root = Ui.box(body, UDim2.fromScale(1, 1))
	local grid: any = nil
	local shownFor = ""
	local scrolled = 0 -- the card list keeps its place while offers change
	local timer: TextLabel? = nil
	local finishButton: any = nil
	local redraw: () -> ()

	local function requirement(list: Instance, order: number, text: string, met: boolean)
		local row = Ui.box(list, UDim2.new(1, -8, 0, 28))
		row.LayoutOrder = order
		Ui.Glyph.draw(if met then "check" else "close", if met then Theme.Mint else Theme.Danger, { Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(2, 6), Parent = row })
		Ui.text(row, text, UDim2.new(1, -28, 1, -4), UDim2.fromOffset(26, 2), { px = 14, color = if met then Theme.Text else Theme.Muted })
	end

	local function drawLobby()
		local left, right = Parts.split(root, window, 0, 0.5)
		local sheet = Parts.sheet(right, 0)
		local limits = state.parts.limits or {}
		local optIn = if state.parts.settings then state.parts.settings.tradeOptIn == true else false
		local open = state.switches.trade == true
		Cards.heading(sheet, 1, Locale.t("Trade.Rules"))
		requirement(sheet, 2, Locale.t("Trade.NeedOpen"), open)
		requirement(sheet, 3, Locale.t("Trade.NeedOptIn"), optIn)
		requirement(sheet, 4, Locale.t("Trade.NeedUnique", { have = state:unique(), need = T.MinUnique }), state:unique() >= T.MinUnique)
		requirement(sheet, 5, Locale.t("Trade.NeedTime", { have = limits.activeMin or 0, need = T.MinActiveSec / 60 }), (limits.activeMin or 0) >= T.MinActiveSec / 60)
		requirement(sheet, 6, Locale.t("Trade.NeedLeft", { used = limits.trades or 0, max = T.DailyLimit }), (limits.trades or 0) < T.DailyLimit)
		Ui.button(sheet, Locale.t(if optIn then "Trade.TurnOff" else "Trade.TurnOn"), UDim2.new(1, -8, 0, 50), nil, {
			order = 7,
			glyph = "swap",
			style = if optIn then "plain" else "good",
			onTap = function()
				Parts.ask(app, nil, "setting", { key = "tradeOptIn", value = not optIn })
			end,
		})
		Parts.note(sheet, 8, Locale.t("Trade.WhatMoves"), nil, 84)
		local list = Ui.scroll(left, UDim2.fromScale(1, 1))
		Ui.column(list, 5)
		Cards.heading(list, 1, Locale.t("Trade.People"))
		local count = 0
		for _, player in Players:GetPlayers() do
			if player.UserId ~= state.userId then
				count += 1
				local row = Ui.panel(list, UDim2.new(1, -10, 0, 58), nil, Theme.InkSoft, 0, 10)
				row.LayoutOrder = 1 + count
				local seat = 0
				for index, plot in state.plots do
					if plot.userId == player.UserId then
						seat = index
					end
				end
				Ui.badge(row, seat, 30, UDim2.fromOffset(8, 14))
				Ui.text(row, player.DisplayName, UDim2.new(1, -232, 1, -14), UDim2.fromOffset(46, 7), { px = 16, bold = true })
				local blocked = app.blocked[player.UserId] == true
				Ui.button(row, Locale.t(if blocked then "Trade.Unblock" else "Trade.Block"), UDim2.fromOffset(74, 48), UDim2.new(1, -106, 0, 5), {
					px = 13,
					anchor = Vector2.new(1, 0),
					onTap = function()
						app.blocked[player.UserId] = if blocked then nil else true
						app.net:trade(if blocked then "unblock" else "block", { target = player.UserId })
						redraw()
					end,
				})
				local ask = Ui.button(row, Locale.t("Trade.Ask"), UDim2.fromOffset(96, 48), UDim2.new(1, -6, 0, 5), {
					px = 14,
					style = "primary",
					anchor = Vector2.new(1, 0),
					onTap = function()
						app.net:trade("request", { target = player.UserId })
						app.toast.show(Locale.t("Trade.Asked", { name = player.DisplayName }), "plain")
					end,
				})
				Ui.enable(ask, open and optIn and not blocked)
			end
		end
		if count == 0 then
			Parts.note(list, 2, Locale.t("Trade.Nobody"), nil, 50)
		end
	end

	-- One side of the table: up to three goods with everything that matters written on them.
	local function side(parent: Frame, title: string, goods: { any }, confirmed: boolean, tint: Color3, flat: boolean)
		Ui.text(parent, title, UDim2.new(1, -110, 0, 22), UDim2.fromOffset(8, 4), { px = 15, bold = true })
		Ui.text(parent, Locale.t(if confirmed then "Trade.Ready" else "Trade.Waiting"), UDim2.fromOffset(96, 20), UDim2.new(1, -6, 0, 5), { px = 13, align = "right", anchor = Vector2.new(1, 0), color = if confirmed then Theme.Mint else Theme.Muted })
		Ui.stroke(parent, if confirmed then Theme.Mint else tint, 2)
		for index = 1, T.MaxItems do
			local good = goods[index]
			local spot = Ui.panel(parent, UDim2.new(1 / 3, -8, 1, -34), UDim2.new((index - 1) / 3, 4, 0, 28), Theme.Ink, 0, 8)
			if good and flat then
				Ui.picture(spot, "producer", good.catalogId, good.mutation, UDim2.new(0, 44, 1, -4), UDim2.fromOffset(2, 2))
				Ui.text(spot, Cards.title(good), UDim2.new(1, -50, 1, -32), UDim2.fromOffset(47, 1), { px = 12 })
				Ui.text(spot, Cards.rate(good.rate) .. " " .. good.stars .. "★", UDim2.new(1, -50, 0, 15), UDim2.new(0, 47, 1, -31), { px = 12, color = Theme.Brass, bold = true })
				Ui.text(spot, Parts.sourceName(good.source), UDim2.new(1, -50, 0, 14), UDim2.new(0, 47, 1, -16), { px = 11, color = Theme.Muted })
			elseif good then
				Ui.picture(spot, "producer", good.catalogId, good.mutation, UDim2.new(1, -8, 1, -62), UDim2.fromOffset(4, 2))
				Ui.text(spot, Cards.title(good), UDim2.new(1, -6, 0, 26), UDim2.new(0, 3, 1, -60), { px = 12, align = "center" })
				Ui.text(spot, Cards.rate(good.rate) .. " · " .. good.stars .. "★", UDim2.new(1, -6, 0, 15), UDim2.new(0, 3, 1, -33), { px = 12, align = "center", color = Theme.Brass, bold = true })
				Ui.text(spot, Parts.sourceName(good.source), UDim2.new(1, -6, 0, 14), UDim2.new(0, 3, 1, -17), { px = 11, align = "center", color = Theme.Muted })
			end
		end
	end

	local function drawAsked(deal: any)
		local box = Ui.panel(root, UDim2.new(1, -40, 0, 170), UDim2.fromScale(0.5, 0.42), Theme.InkSoft, 0, 14)
		box.AnchorPoint = Vector2.new(0.5, 0.5)
		Ui.text(box, Locale.t(if deal.asker then "Trade.YouAsked" else "Trade.TheyAsk", { name = deal.other }), UDim2.new(1, -32, 0, 60), UDim2.fromOffset(16, 14), { px = 19, align = "center", bold = true })
		if deal.asker then
			Ui.button(box, Locale.t("Common.Cancel"), UDim2.fromOffset(200, 54), UDim2.new(0.5, 0, 1, -18), {
				anchor = Vector2.new(0.5, 1),
				onTap = function()
					app.net:trade("cancel", { tradeId = deal.id })
				end,
			})
		else
			Ui.button(box, Locale.t("Trade.Decline"), UDim2.new(0.5, -24, 0, 54), UDim2.new(0, 16, 1, -70), {
				onTap = function()
					app.net:trade("decline", { tradeId = deal.id })
				end,
			})
			Ui.button(box, Locale.t("Trade.Accept"), UDim2.new(0.5, -24, 0, 54), UDim2.new(0.5, 8, 1, -70), {
				style = "primary",
				onTap = function()
					app.net:trade("accept", { tradeId = deal.id })
				end,
			})
		end
	end

	local function drawTable(deal: any)
		local portrait = window.portrait
		-- Low screens: the cards to choose from on the left, both offers under each other on the right.
		-- Portrait: both offers under each other on top. Otherwise side by side on top.
		local low = not portrait and window.height < 380
		local stacked = low or portrait
		local sideHeight = if low then math.floor((window.height - 62 - 30) / 2) elseif portrait then 88 else 168
		local cardsTop = if portrait then sideHeight * 2 + 34 else sideHeight + 28
		local mineBox = Ui.panel(root, UDim2.new(if low then 0.56 elseif portrait then 1 else 0.5, if stacked then 0 else -4, 0, sideHeight), if low then UDim2.fromScale(0.44, 0) else nil, Theme.InkSoft, 0, 10)
		local theirBox = Ui.panel(root, UDim2.new(if low then 0.56 elseif portrait then 1 else 0.5, if stacked then 0 else -4, 0, sideHeight), if stacked then UDim2.new(if low then 0.44 else 0, 0, 0, sideHeight + 6) else UDim2.new(0.5, 4, 0, 0), Theme.InkSoft, 0, 10)
		side(mineBox, Locale.t("Trade.Mine"), deal.mine, deal.iConfirmed, Theme.Orange, stacked)
		side(theirBox, deal.other, deal.theirs, deal.theyConfirmed, Theme.Slate, stacked)
		local bar = Ui.box(root, UDim2.new(1, 0, 0, 56), UDim2.new(0, 0, 1, -56))
		if deal.state == "settling" then
			Ui.text(bar, Locale.t("Trade.Settling"), UDim2.fromScale(1, 1), nil, { px = 17, align = "center", color = Theme.Brass, bold = true })
			return
		end
		Ui.button(bar, Locale.t("Trade.Leave"), UDim2.new(0.28, -4, 1, 0), nil, {
			px = 15,
			onTap = function()
				app.net:trade("cancel", { tradeId = deal.id })
			end,
		})
		local act
		if deal.state == "review" then
			act = Ui.button(bar, Locale.t("Trade.LookAgain"), UDim2.new(0.72, -4, 1, 0), UDim2.new(0.28, 4, 0, 0), {
				style = "primary",
				glyph = "check",
				onTap = function()
					app.net:trade("finalize", { tradeId = deal.id, revision = deal.revision })
				end,
			})
			finishButton = act
		else
			act = Ui.button(bar, Locale.t(if deal.iConfirmed then "Trade.Confirmed" else "Trade.Confirm"), UDim2.new(0.72, -4, 1, 0), UDim2.new(0.28, 4, 0, 0), {
				style = "good",
				glyph = "check",
				onTap = function()
					app.net:trade("confirm", { tradeId = deal.id, revision = deal.revision })
				end,
			})
			Ui.enable(act, not deal.iConfirmed and #deal.mine + #deal.theirs > 0)
		end
		timer = Ui.text(root, "", UDim2.new(if low then 0.56 else 1, 0, 0, 20), if stacked then UDim2.new(if low then 0.44 else 0, 0, 0, sideHeight * 2 + 9) else UDim2.fromOffset(0, sideHeight + 4), { px = 14, align = "center", color = Theme.Brass })
		-- My goods to choose from. A change cancels both confirmations.
		local offered: { [string]: boolean } = {}
		for _, good in deal.mine do
			offered[good.uid] = true
		end
		local goods = state:list("rate", function(item: any): boolean
			return tradeable(app, item)
		end)
		local cards = Ui.grid(root, if low then UDim2.new(0.44, -6, 1, -62) else UDim2.new(1, 0, 1, -(cardsTop + 62)), UDim2.fromOffset(0, if low then 0 else cardsTop), Vector2.new(100, 124), 6, function()
			return Cards.item(function(card: any)
				local now = state.trade
				if not now or now.state == "settling" then
					return
				end
				local uids = {}
				for _, good in now.mine do
					if good.uid ~= card.key then
						table.insert(uids, good.uid)
					end
				end
				if #uids == #now.mine then
					if #uids >= T.MaxItems then
						app.toast.code("trade_items")
						return
					end
					table.insert(uids, card.key)
				end
				app.net:trade("offer", { tradeId = now.id, revision = now.revision, uids = uids })
			end)
		end, function(card: any, index: number)
			local item = goods[index]
			card.key = item.uid
			Cards.fill(card, item, { selected = offered[item.uid], mark = if offered[item.uid] then "check" else nil })
		end)
		grid = cards
		cards:set(#goods)
		cards.root.CanvasPosition = Vector2.new(0, scrolled)
		if #goods == 0 then
			Parts.note(root, 1, Locale.t("Trade.NoGoods"), nil, 40).Position = UDim2.fromOffset(8, if low then 8 else cardsTop + 4)
		end
	end

	local function clock()
		local deal = state.trade
		if not deal or not timer or not timer.Parent then
			return
		end
		if deal.state == "review" then
			local left = math.max(0, deal.reviewMs / 1_000 - (os.clock() - deal.at))
			Ui.setText(timer, if left > 0 then Locale.t("Trade.Review", { s = math.ceil(left) }) else Locale.t("Trade.ReviewDone"))
			if finishButton and finishButton.Parent then
				Ui.enable(finishButton, left <= 0 and not deal.iFinal, Locale.t(if deal.iFinal then "Trade.Confirmed" elseif left > 0 then "Trade.LookAgain" else "Trade.Finish"))
			end
		else
			Ui.setText(timer, Locale.t("Trade.Hint"))
		end
	end

	function redraw()
		local deal = state.trade
		local key = if deal then deal.id .. ":" .. deal.revision .. ":" .. deal.state .. tostring(deal.iConfirmed) .. tostring(deal.theyConfirmed) .. tostring(deal.iFinal) .. state.inventoryRev else "lobby"
		-- The lobby follows settings and players; a deal is redrawn only when it changed.
		if deal and key == shownFor then
			return
		end
		shownFor = key
		if grid then
			scrolled = grid.root.CanvasPosition.Y
			grid:close()
			grid = nil
		end
		timer, finishButton = nil, nil
		Ui.clear(root)
		if not deal then
			drawLobby()
		elseif deal.state == "asked" then
			drawAsked(deal)
		else
			drawTable(deal)
		end
		clock()
	end
	return {
		refresh = redraw,
		tick = clock,
		close = function()
			if grid then
				grid:close()
			end
		end,
	}
end
