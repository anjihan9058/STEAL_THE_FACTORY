--!strict
-- Factory menu. Everything is reachable from here in two taps.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Balance = require(Shared.Balance)
local Config = require(Shared.Config)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Cards = require(script.Parent.Parent.Ui.Cards)

local Theme = Ui.Theme

local TILES = {
	{ "place", "pin", "primary" },
	{ "upgrade", "hammer", "good" },
	{ "research", "flask", "good" },
	{ "storage", "box", "good" },
	{ "dex", "book", "plain" },
	{ "trade", "swap", "plain" },
	{ "look", "shirt", "plain" },
	{ "arena", "swords", "plain" },
	{ "shop", "bag", "plain" },
	{ "season", "flag", "plain" },
	{ "help", "help", "plain" },
	{ "settings", "gear", "plain" },
}

return function(app: any, body: Frame, window: any)
	local state = app.state
	local strip = Ui.panel(body, UDim2.new(1, 0, 0, 62), nil, Theme.InkSoft, 0, 12)
	-- On wide screens the weekly highlight shares the strip, so the tiles keep their height.
	local share = if window.portrait then 0.25 else 0.165
	local facts = {}
	for index, glyph in { "chart", "home", "book", "box" } do
		local cell = Ui.box(strip, UDim2.new(share, 0, 1, 0), UDim2.fromScale((index - 1) * share, 0))
		Ui.Glyph.draw(glyph, Theme.Mint, { Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(10, 9), Parent = cell })
		facts[index] = {
			name = Ui.text(cell, "", UDim2.new(1, -40, 0, 18), UDim2.fromOffset(34, 9), { px = 13, color = Theme.Muted }),
			value = Ui.text(cell, "", UDim2.new(1, -16, 0, 24), UDim2.fromOffset(10, 31), { px = 17, bold = true }),
		}
	end
	local columns = if window.portrait then 3 else 4
	local rows = math.ceil(#TILES / columns)
	local week = state:themeWeek()
	local theme = Config.Season.Themes[week]
	local banner = Ui.button(if window.portrait then body else strip, "", if window.portrait then UDim2.new(1, 0, 0, 54) else UDim2.new(1 - share * 4, -12, 1, -12), if window.portrait then UDim2.fromOffset(0, 68) else UDim2.new(share * 4, 6, 0, 6), {
		style = "primary",
		onTap = function()
			app.screens:open(theme.screen, table.clone(theme.args))
		end,
	})
	banner.Name = "WeekTheme"
	local ink = Theme.Buttons.primary.text
	Ui.Glyph.draw(theme.glyph, ink, { Size = UDim2.fromOffset(24, 24), Position = UDim2.new(0, 10, 0.5, -12), Parent = banner, ZIndex = 3 })
	Ui.text(banner, Locale.t("Home.Week"), UDim2.new(1, -52, 0, 16), UDim2.fromOffset(44, if window.portrait then 8 else 5), { px = 12, bold = true, color = ink, z = 3 })
	Ui.text(banner, Locale.t("Theme." .. week), UDim2.new(1, -52, 0, 20), UDim2.fromOffset(44, if window.portrait then 25 else 22), { px = 15, bold = true, color = ink, z = 3 })
	local top = if window.portrait then 128 else 70
	local cell = math.min(108, math.floor((window.height - top) / rows))
	local dots: { [string]: TextLabel } = {}
	for index, tile in TILES do
		local id = tile[1]
		local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
		local button = Ui.button(body, Locale.t("Screen." .. id), UDim2.new(1 / columns, -8, 0, cell - 8), UDim2.new(column / columns, 4, 0, top + row * cell), {
			glyph = tile[2],
			style = tile[3],
			stack = true,
			px = 16,
			glyphSize = 30,
			onTap = function()
				app.screens:open(id)
			end,
		})
		button.Name = "Tile_" .. id
		-- Narrow tiles carry the note under the name, wide ones in the corner.
		local under = window.portrait
		local note = Ui.text(button, "", if under then UDim2.new(1, -8, 0, 18) else UDim2.fromOffset(110, 20), if under then UDim2.new(0.5, 0, 1, -25) else UDim2.new(1, -8, 0, 6), { px = 13, align = if under then "center" else "right", bold = true, anchor = Vector2.new(if under then 0.5 else 1, 0), color = Theme.Buttons[tile[3]].text, z = 3 })
		dots[id] = note
	end
	return {
		refresh = function()
			local unique = state:unique()
			local stage = Balance.stageFor(unique)
			local placed = 0
			for _ in state.parts.slots or {} do
				placed += 1
			end
			local limits = state.parts.limits
			local capacity = if limits then limits.capacity else Config.Economy.StorageStart
			local values = {
				{ Locale.t("Home.Income"), Cards.rate(state.wallet.rate) },
				{ Locale.t("Home.Stage"), Locale.t("Stage." .. stage) },
				{ Locale.t("Home.Found"), unique .. "/67" },
				{ Locale.t("Home.Slots"), placed .. "/" .. state:slotCount() },
			}
			for index, row in values do
				Ui.setText(facts[index].name, row[1])
				Ui.setText(facts[index].value, row[2])
			end
			local inbox = #(state.parts.inbox or {})
			local stored = math.max(0, state.itemCount - placed)
			Ui.setText(dots.storage, if inbox > 0 then Locale.t("Home.Inbox", { n = inbox }) else stored .. "/" .. capacity)
			local free = state:freeSlot()
			Ui.setText(dots.place, if free and stored > 0 then Locale.t("Home.Free") else "")
			Ui.setText(dots.trade, if state.trade then Locale.t("Home.Now") else "")
			local events = state.events
			Ui.setText(dots.arena, if events and events.arenaIn then Locale.t("Home.In", { time = app.clock(events.arenaIn) }) else "")
			local season = state.parts.season
			Ui.setText(dots.season, if season then tostring(season.stars) .. "★" else "")
		end,
	}
end
