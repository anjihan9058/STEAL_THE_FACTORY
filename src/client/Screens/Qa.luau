--!strict
-- Test panel. The server creates these commands only where test tools are allowed, never on a live place.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalogs = require(Shared.Catalogs)
local Config = require(Shared.Config)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Cards = require(script.Parent.Parent.Ui.Cards)
local Parts = require(script.Parent.Parts)

return function(app: any, body: Frame, window: any)
	local list = Ui.scroll(body, UDim2.fromScale(1, 1))
	Ui.column(list, 5)
	local order = 0
	local columns = if window.portrait then 3 else 6
	local function group(title: string, buttons: { { any } })
		order += 1
		Cards.heading(list, order, title)
		local rows = math.ceil(#buttons / columns)
		local box = Ui.box(list, UDim2.new(1, -10, 0, rows * 54))
		order += 1
		box.LayoutOrder = order
		for index, entry in buttons do
			local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
			local button
			button = Ui.button(box, entry[1], UDim2.new(1 / columns, -5, 0, 50), UDim2.new(column / columns, 2, 0, row * 54), {
				px = 13,
				onTap = function()
					Parts.ask(app, button, "qa", entry[2], function()
						app.toast.show(Locale.t("Qa.Done"), "good")
					end)
				end,
			})
		end
	end
	Parts.note(list, 0, Locale.t("Qa.Info"), Ui.Theme.Orange, 40)
	local events = {}
	for _, name in Config.Events.Order do
		table.insert(events, { Locale.t("Event." .. name), { key = "event", value = name } })
	end
	group(Locale.t("Qa.Events"), events)
	group(Locale.t("Qa.Wallet"), {
		{ "+10K C", { key = "coins", value = 1e4 } },
		{ "+10M C", { key = "coins", value = 1e7 } },
		{ "+1T C", { key = "coins", value = 1e12 } },
		{ "+500 D", { key = "dust", value = 500 } },
		{ "+5000 D", { key = "dust", value = 5_000 } },
		{ Locale.t("Screen.arena"), { key = "arena", value = true } },
		{ Locale.t("Qa.Fill"), { key = "fill", value = true } },
	})
	local weapons = {}
	for _, weapon in Catalogs.Weapons do
		if weapon.tier ~= "base" and weapon.id ~= "W00" then
			table.insert(weapons, { weapon.id .. " " .. Locale.pick(weapon.nameKo, weapon.nameEn), { key = "weapon", value = weapon.id } })
		end
	end
	group(Locale.t("Qa.Weapons"), weapons)
	group(Locale.t("Qa.Receipts"), { { "D01", { key = "receipt", value = "D01" } }, { "D02", { key = "receipt", value = "D02" } }, { "P01", { key = "receipt", value = "P01" } }, { "P05", { key = "receipt", value = "P05" } } })
	local flags = {}
	for _, name in { "CentralEnabled", "BotsEnabled", "TradeEnabled", "StoreEnabled", "ArenaEnabled", "EventsEnabled" } do
		table.insert(flags, { name, { key = "flag", value = name } })
	end
	group(Locale.t("Qa.Flags"), flags)
	local producers = {}
	for _, producer in Catalogs.Producers do
		table.insert(producers, { producer.id .. " ×3", { key = "give", value = producer.id, amount = 3 } })
	end
	group(Locale.t("Qa.Producers"), producers)
	return {}
end
