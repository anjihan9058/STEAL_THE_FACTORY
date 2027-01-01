--!strict
-- Factory upgrades and rebirth. Prices, next effect and the reason a button is off are always visible.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Balance = require(Shared.Balance)
local Format = require(Shared.Format)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Parts = require(script.Parent.Parts)

local Theme = Ui.Theme
local E = Config.Economy

return function(app: any, body: Frame, _window: any)
	local state = app.state
	local list = Ui.scroll(body, UDim2.fromScale(1, 1))
	Ui.column(list, 8)
	local rows: { [string]: any } = {}
	local function row(order: number, id: string, glyph: string, op: string, done: (any) -> ())
		local panel = Ui.panel(list, UDim2.new(1, -10, 0, 82), nil, Theme.InkSoft, 0, 12)
		panel.LayoutOrder = order
		local icon = Ui.panel(panel, UDim2.fromOffset(54, 54), UDim2.fromOffset(12, 14), Theme.Slate, 0, 12)
		Ui.Glyph.draw(glyph, Theme.Brass, { Size = UDim2.fromOffset(32, 32), Position = UDim2.fromOffset(11, 11), Parent = icon })
		local entry: any = {
			title = Ui.text(panel, Locale.t("Upgrade." .. id), UDim2.new(1, -248, 0, 24), UDim2.fromOffset(78, 10), { px = 17, bold = true }),
			info = Ui.text(panel, "", UDim2.new(1, -248, 0, 36), UDim2.fromOffset(78, 36), { px = 14, color = Theme.Muted, body = true, valign = "top" }),
		}
		entry.button = Ui.button(panel, " ", UDim2.fromOffset(150, 56), UDim2.new(1, -12, 0, 13), {
			style = "primary",
			glyph = "coin",
			anchor = Vector2.new(1, 0),
			px = 15,
			onTap = function()
				if id == "rebirth" then
					local level = (state.parts.upgrades.rebirth or 0) + 1
					app.screens:confirm({
						title = Locale.t("Upgrade.RebirthAsk"),
						lines = {
							{ Locale.t("Upgrade.RebirthKeeps"), "good" },
							{ Locale.t("Upgrade.RebirthCost", { price = Format.short(select(2, Balance.rebirthNeed(level)), Locale.Language) }), "warn" },
							{ Locale.t("Upgrade.RebirthGain", { n = E.RebirthPercent }), "good" },
						},
						yes = Locale.t("Upgrade.rebirth"),
						onYes = function()
							Parts.ask(app, entry.button, op, nil, done)
						end,
					})
				else
					Parts.ask(app, entry.button, op, nil, done)
				end
			end,
		})
		rows[id] = entry
	end
	local function told(key: string): (any) -> ()
		return function(data: any)
			app.sound:play("connect")
			app.toast.show(Locale.t(key, { n = data.slot or data.level or data.step or 0 }), "good")
		end
	end
	row(1, "slot", "plus", "buySlot", told("Upgrade.SlotDone"))
	row(2, "efficiency", "bolt", "buyEfficiency", told("Upgrade.EfficiencyDone"))
	row(3, "storage", "box", "buyStorage", told("Upgrade.StorageDone"))
	row(4, "rebirth", "crown", "rebirth", told("Upgrade.RebirthDone"))
	local stage = Ui.panel(list, UDim2.new(1, -10, 0, 82), nil, Theme.InkSoft, 0, 12)
	stage.LayoutOrder = 5
	Ui.text(stage, Locale.t("Upgrade.Stage"), UDim2.new(0.5, -16, 0, 24), UDim2.fromOffset(16, 8), { px = 16, bold = true })
	local stageText = Ui.text(stage, "", UDim2.new(0.5, -16, 0, 24), UDim2.new(0.5, 0, 0, 8), { px = 15, align = "right", color = Theme.Brass, bold = true })
	local _, setStage = Ui.meter(stage, UDim2.new(1, -32, 0, 14), UDim2.fromOffset(16, 38), Theme.Brass, Theme.Slate)
	local stageNext = Ui.text(stage, "", UDim2.new(1, -32, 0, 20), UDim2.fromOffset(16, 56), { px = 13, color = Theme.Muted, body = true })

	local function price(entry: any, amount: number?, blocked: string?)
		if not amount then
			Ui.enable(entry.button, false, Locale.t("Code.maxed"))
		elseif blocked then
			Ui.enable(entry.button, false, blocked)
		else
			Ui.enable(entry.button, state:coins() >= amount, Format.short(amount, Locale.Language))
		end
	end
	local function refresh()
		local upgrades = state.parts.upgrades or {}
		local slots = state:slotCount()
		Ui.setText(rows.slot.info, Locale.t("Upgrade.SlotInfo", { now = slots, max = E.MaxSlots }))
		price(rows.slot, Balance.slotPrice(slots + 1))
		local efficiency = upgrades.efficiency or 0
		Ui.setText(rows.efficiency.info, Locale.t("Upgrade.EfficiencyInfo", { now = efficiency * E.EfficiencyPercent, max = #E.EfficiencyPrices * E.EfficiencyPercent }))
		price(rows.efficiency, Balance.efficiencyPrice(efficiency + 1))
		local limits = state.parts.limits
		Ui.setText(rows.storage.info, Locale.t("Upgrade.StorageInfo", { now = if limits then limits.capacity else E.StorageStart, step = E.StorageStep }))
		price(rows.storage, Balance.storagePrice((upgrades.storage or 0) + 1))
		local level = upgrades.rebirth or 0
		local unique = state:unique()
		if level >= E.RebirthMax then
			Ui.setText(rows.rebirth.info, Locale.t("Upgrade.RebirthMax", { n = level * E.RebirthPercent }))
			price(rows.rebirth, nil)
		else
			local need, coins = Balance.rebirthNeed(level + 1)
			Ui.setText(rows.rebirth.info, Locale.t("Upgrade.RebirthInfo", { now = level * E.RebirthPercent, have = unique, need = need }))
			price(rows.rebirth, coins, if unique < need then Locale.t("Upgrade.NeedKinds", { n = need - unique }) else nil)
		end
		local current = Balance.stageFor(unique)
		Ui.setText(stageText, Locale.t("Stage." .. current))
		local from, to = E.StageUnique[current], E.StageUnique[current + 1]
		if to then
			setStage((unique - from) / (to - from))
			Ui.setText(stageNext, Locale.t("Upgrade.StageNext", { name = Locale.t("Stage." .. current + 1), n = to - unique }))
		else
			setStage(1)
			Ui.setText(stageNext, Locale.t("Upgrade.StageMax"))
		end
	end
	return { refresh = refresh, tick = refresh }
end
