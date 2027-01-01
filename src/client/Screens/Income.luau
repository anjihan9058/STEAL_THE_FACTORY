--!strict
-- Where the money comes from, producer by producer, and what happened recently.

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
	local left, right = Parts.split(body, window, 0, 0.5)
	local list = Ui.scroll(left, UDim2.fromScale(1, 1))
	Ui.column(list, 4)
	local sheet = Parts.sheet(right, 0)
	local function refresh()
		Ui.clear(list)
		Ui.clear(sheet)
		local base = 0
		local rows = {}
		for slot, uid in state.parts.slots or {} do
			local item = state.items[uid]
			if item then
				local rate = if item.tradeHold then 0 else Balance.itemRateMilli(item.catalogId, item.stars, item.mutation)
				base += rate
				table.insert(rows, { slot = tonumber(slot) or 0, item = item, rate = rate })
			end
		end
		table.sort(rows, function(a: any, b: any): boolean
			return if a.rate ~= b.rate then a.rate > b.rate else a.slot < b.slot
		end)
		for index, row in rows do
			local line = Ui.panel(list, UDim2.new(1, -10, 0, 46), nil, Theme.InkSoft, 0, 8)
			line.LayoutOrder = index
			Ui.picture(line, "producer", row.item.catalogId, row.item.mutation, UDim2.fromOffset(42, 42), UDim2.fromOffset(4, 2))
			Ui.text(line, Cards.title(row.item), UDim2.new(1, -158, 1, -10), UDim2.fromOffset(52, 5), { px = 14 })
			Ui.text(line, Cards.rate(row.rate), UDim2.fromOffset(96, 30), UDim2.new(1, -8, 0, 8), { px = 15, align = "right", bold = true, color = Theme.Brass, anchor = Vector2.new(1, 0) })
		end
		local upgrades = state.parts.upgrades or {}
		Cards.heading(sheet, 1, Locale.t("Income.Sum"))
		Cards.fact(sheet, 2, Locale.t("Income.Base"), Cards.rate(base))
		Cards.fact(sheet, 3, Locale.t("Upgrade.efficiency"), "+" .. (upgrades.efficiency or 0) * Config.Economy.EfficiencyPercent .. "%")
		Cards.fact(sheet, 4, Locale.t("Upgrade.rebirth"), "+" .. (upgrades.rebirth or 0) * Config.Economy.RebirthPercent .. "%")
		Cards.fact(sheet, 5, Locale.t("Home.Income"), Cards.rate(state.wallet.rate), Theme.Brass)
		Cards.fact(sheet, 6, Locale.t("Income.PerMinute"), Format.short(math.floor(state.wallet.rate * 60 / 1_000), Locale.Language) .. "C")
		Parts.note(sheet, 7, Locale.t("Income.Offline"), nil, 34)
		local limits = state.parts.limits or {}
		Cards.heading(sheet, 8, Locale.t("Income.Limits"))
		Cards.fact(sheet, 9, Locale.t("Income.Mine"), (limits.mineDust or 0) .. " / " .. Config.Mine.DustPerHour .. "D")
		Cards.fact(sheet, 10, Locale.t("Income.Bounty"), (limits.bounty or 0) .. " / " .. Config.Crown.DailyCap .. "D")
		Cards.fact(sheet, 11, Locale.t("Income.Arena"), (limits.arenaRewards or 0) .. " / " .. Config.Arena.RewardsPerDay)
		Cards.heading(sheet, 12, Locale.t("Income.Recent"))
		if #app.history == 0 then
			Parts.note(sheet, 13, Locale.t("Income.NoRecent"), nil, 34)
		end
		for index = #app.history, math.max(1, #app.history - 14), -1 do
			local entry = app.history[index]
			Cards.fact(sheet, 100 - index + #app.history, Locale.t("Reason." .. entry.reason), entry.text, Theme.Mint)
		end
	end
	return { refresh = refresh }
end
