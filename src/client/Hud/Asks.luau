--!strict
-- Small cards that wait for one answer: a trade request and the offline summary. They never cover the action buttons.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)

local Theme = Ui.Theme
local Asks = {}

function Asks.new(app: any): any
	local holder: Frame? = nil
	local token = 0
	local asks: any = {}

	function asks.close()
		token += 1
		if holder then
			holder:Destroy()
			holder = nil
		end
	end

	function asks.isOpen(): boolean
		return holder ~= nil
	end

	local function card(height: number, color: Color3, seconds: number?): Frame
		asks.close()
		local mine = token
		local stage = app.stage
		local frame = Ui.panel(stage.top, UDim2.fromOffset(math.min(330, stage.width - 24), height), UDim2.new(0.5, 0, 0, if stage.portrait then 236 else 98), Theme.Ink, 0.04, 14)
		frame.Name = "Ask"
		frame.AnchorPoint = Vector2.new(0.5, 0)
		Ui.stroke(frame, color, 3)
		holder = frame
		if seconds then
			task.delay(seconds, function()
				if token == mine then
					asks.close()
				end
			end)
		end
		return frame
	end

	function asks.trade(deal: any)
		local frame = card(112, Theme.Orange, Config.Trade.RequestMs / 1_000)
		Ui.text(frame, Locale.t("Trade.TheyAsk", { name = deal.other }), UDim2.new(1, -24, 0, 36), UDim2.fromOffset(12, 8), { px = 17, align = "center", bold = true })
		Ui.button(frame, Locale.t("Trade.Decline"), UDim2.new(0.5, -14, 0, 50), UDim2.new(0, 10, 1, -58), {
			onTap = function()
				app.net:trade("decline", { tradeId = deal.id })
				asks.close()
			end,
		})
		Ui.button(frame, Locale.t("Trade.Look"), UDim2.new(0.5, -14, 0, 50), UDim2.new(0.5, 4, 1, -58), {
			style = "primary",
			onTap = function()
				app.net:trade("accept", { tradeId = deal.id })
				asks.close()
			end,
		})
	end

	-- The coins were already added by the server; this only tells how many.
	function asks.offline(a: any)
		local frame = card(132, Theme.Brass, 20)
		local hours, minutes = math.floor(a.seconds / 3_600), math.floor(a.seconds % 3_600 / 60)
		Ui.text(frame, Locale.t("Offline.Title"), UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 8), { px = 17, align = "center", bold = true })
		Ui.text(frame, Locale.t("Offline.Text", { h = hours, m = minutes, coins = Format.short(a.coins, Locale.Language) }), UDim2.new(1, -24, 0, 34), UDim2.fromOffset(12, 34), { px = 15, align = "center", color = Theme.Brass })
		Ui.button(frame, Locale.t("Common.Ok"), UDim2.new(1, -20, 0, 48), UDim2.new(0, 10, 1, -56), { style = "primary", onTap = asks.close })
	end

	app.stage:onLayout(function()
		if holder then
			holder.Position = UDim2.new(0.5, 0, 0, if app.stage.portrait then 236 else 98)
		end
	end)
	return asks
end

return Asks
