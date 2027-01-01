--!strict
-- The rules in short cards, plus a way to see the first steps again.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)

local Theme = Ui.Theme
local TOPICS = {
	{ "capture", "hold" },
	{ "safe", "home" },
	{ "shards", "hammer" },
	{ "weapons", "bat" },
	{ "nodes", "pin" },
	{ "events", "clock" },
	{ "bots", "robot" },
	{ "grow", "chart" },
	{ "stars", "star" },
	{ "mine", "dust" },
	{ "arena", "swords" },
	{ "crown", "crown" },
}

return function(app: any, body: Frame, window: any)
	local list = Ui.scroll(body, UDim2.new(1, 0, 1, -58))
	local columns = if window.portrait then 1 else 2
	local height = 92
	for index, topic in TOPICS do
		local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
		local card = Ui.panel(list, UDim2.new(1 / columns, -10, 0, height - 6), UDim2.new(column / columns, 2, 0, row * height), Theme.InkSoft, 0, 12)
		Ui.Glyph.draw(topic[2], Theme.Brass, { Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(12, 12), Parent = card })
		Ui.text(card, Locale.t("Help." .. topic[1]), UDim2.new(1, -64, 0, 22), UDim2.fromOffset(54, 7), { px = 16, bold = true })
		Ui.text(card, Locale.t("HelpText." .. topic[1], { s = Config.Capture.GoalMs / 1_000, lock = Config.Capture.ProtectMs / 1_000 }), UDim2.new(1, -66, 1, -34), UDim2.fromOffset(54, 30), { px = 14, color = Theme.Muted, body = true, valign = "top" })
	end
	Ui.button(body, Locale.t("Help.Again"), UDim2.new(1, -4, 0, 52), UDim2.new(0, 2, 1, -54), {
		glyph = "play",
		style = "primary",
		onTap = function()
			app.screens:close()
			app.net:manage("tutorial", { key = "open" })
			app.tutorial:open()
		end,
	})
	return {}
end
