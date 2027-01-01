--!strict
-- Comfort and accessibility switches. Each one works at once and is saved on the server.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Locale = require(Shared.Locale)
local Prefs = require(script.Parent.Parent.Accessibility.Prefs)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Cards = require(script.Parent.Parent.Ui.Cards)
local Parts = require(script.Parent.Parts)

local Theme = Ui.Theme
local SWITCHES = { "tapHold", "captions", "bigText", "shake", "reducedLight", "reduceOthers", "tradeOptIn" }
local VOLUMES = { "volumeUi", "volumeFx", "volumeEnv" }

return function(app: any, body: Frame, _window: any)
	local list = Ui.scroll(body, UDim2.fromScale(1, 1))
	Ui.column(list, 6)
	local sent = false
	local function change(key: string, value: any)
		sent = true
		-- Applied here first so a slow network never makes a switch feel stuck.
		local copy = table.clone(app.state.parts.settings or Prefs.Values)
		copy[key] = value
		app.state.parts.settings = copy
		Prefs.apply(copy)
		app.net:manage("setting", { key = key, value = value }, function(ok: boolean, code: string?)
			if not ok then
				app.toast.code(code)
			end
		end)
		app.state:fire("answered")
	end
	local function choices(order: number, key: string, options: { string })
		local row = Ui.panel(list, UDim2.new(1, -10, 0, 64), nil, Theme.InkSoft, 0, 10)
		row.LayoutOrder = order
		Ui.text(row, Locale.t("Set." .. key), UDim2.new(0.4, -12, 1, -12), UDim2.fromOffset(12, 6), { px = 16, bold = true })
		for index, option in options do
			Ui.button(row, Locale.t("Set." .. key .. "." .. option), UDim2.new(0.2, -6, 0, 50), UDim2.new(0.4 + (index - 1) * 0.2, 0, 0, 7), {
				px = 14,
				style = if Prefs.Values[key] == option then "good" else "plain",
				onTap = function()
					change(key, option)
				end,
			})
		end
	end
	local function draw()
		Ui.clear(list)
		choices(1, "language", { "auto", "ko", "en" })
		for index, key in SWITCHES do
			local row = Ui.panel(list, UDim2.new(1, -10, 0, 60), nil, Theme.InkSoft, 0, 10)
			row.LayoutOrder = 1 + index
			Ui.text(row, Locale.t("Set." .. key), UDim2.new(1, -140, 0, 24), UDim2.fromOffset(12, 5), { px = 16, bold = true })
			Ui.text(row, Locale.t("SetInfo." .. key), UDim2.new(1, -140, 0, 26), UDim2.fromOffset(12, 29), { px = 13, color = Theme.Muted, body = true })
			local on = Prefs.Values[key] == true
			Ui.button(row, Locale.t(if on then "Common.On" else "Common.Off"), UDim2.fromOffset(104, 50), UDim2.new(1, -8, 0, 5), {
				anchor = Vector2.new(1, 0),
				style = if on then "good" else "plain",
				glyph = if on then "check" else nil,
				onTap = function()
					change(key, not on)
				end,
			}).Name = "Set_" .. key
		end
		choices(20, "reducedVfx", { "auto", "on", "off" })
		for index, key in VOLUMES do
			local row = Ui.panel(list, UDim2.new(1, -10, 0, 60), nil, Theme.InkSoft, 0, 10)
			row.LayoutOrder = 20 + index
			Ui.text(row, Locale.t("Set." .. key), UDim2.new(0.4, -12, 1, -12), UDim2.fromOffset(12, 6), { px = 16, bold = true })
			local value = Prefs.Values[key]
			local function step(amount: number)
				change(key, math.clamp(math.floor((value + amount) * 10 + 0.5) / 10, 0, 1))
			end
			Ui.button(row, "−", UDim2.fromOffset(50, 50), UDim2.new(0.4, 0, 0, 5), {
				px = 24,
				onTap = function()
					step(-0.1)
				end,
			})
			local _, set = Ui.meter(row, UDim2.new(0.6, -184, 0, 18), UDim2.new(0.4, 60, 0, 21), Theme.Mint, Theme.Slate)
			set(value)
			Ui.button(row, "+", UDim2.fromOffset(50, 50), UDim2.new(1, -66, 0, 5), {
				px = 24,
				anchor = Vector2.new(1, 0),
				onTap = function()
					step(0.1)
				end,
			})
			Ui.text(row, math.floor(value * 100 + 0.5) .. "%", UDim2.fromOffset(54, 24), UDim2.new(1, -8, 0, 18), { px = 15, align = "right", bold = true, anchor = Vector2.new(1, 0) })
		end
		local links = Ui.box(list, UDim2.new(1, -10, 0, 54))
		links.LayoutOrder = 30
		Ui.button(links, Locale.t("Screen.help"), UDim2.new(0.5, -4, 1, 0), nil, {
			glyph = "help",
			onTap = function()
				app.screens:open("help")
			end,
		})
		Ui.button(links, Locale.t("Screen.credits"), UDim2.new(0.5, -4, 1, 0), UDim2.new(0.5, 4, 0, 0), {
			glyph = "book",
			onTap = function()
				app.screens:open("credits")
			end,
		})
		if app.state.switches.qa then
			Ui.button(list, Locale.t("Screen.qa"), UDim2.new(1, -10, 0, 54), nil, {
				order = 31,
				glyph = "hammer",
				style = "danger",
				onTap = function()
					app.screens:open("qa")
				end,
			})
		end
		Parts.note(list, 32, Locale.t("Set.Saved"), nil, 34)
		Cards.fact(list, 33, Locale.t("Set.Version"), "1." .. tostring(require(Shared.Config).Version))
	end
	local last = ""
	return {
		refresh = function()
			local key = ""
			for _, name in { "language", "reducedVfx", table.unpack(SWITCHES) } do
				key ..= tostring(Prefs.Values[name]) .. ","
			end
			for _, name in VOLUMES do
				key ..= tostring(Prefs.Values[name]) .. ","
			end
			if key ~= last or sent == false and last == "" then
				last = key
				draw()
			end
		end,
	}
end
