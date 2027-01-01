--!strict
-- Cover while the first data arrives, and a clear message when a save could not be opened.

local TeleportService = game:GetService("TeleportService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)

local Theme = Ui.Theme
local Loading = {}
Loading.__index = Loading

function Loading.new(stage: any, player: Player)
	local root = Ui.make("Frame", { Name = "Loading", BackgroundColor3 = Theme.Ink, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 40, Active = true }, stage.top)
	local self = setmetatable({
		root = root,
		player = player,
		title = Ui.text(root, "STEAL THE FACTORY", UDim2.new(1, -40, 0, 44), UDim2.new(0, 20, 0.5, -96), { px = 38, bold = true, align = "center", color = Theme.Brass }),
		picture = Ui.picture(root, "producer", "F57", nil, UDim2.fromOffset(150, 110), UDim2.new(0.5, -75, 0.5, -52)),
		text = Ui.text(root, Locale.t("Load.Wait"), UDim2.new(1, -40, 0, 30), UDim2.new(0, 20, 0.5, 62), { px = 17, align = "center", color = Theme.Mint }),
		set = nil :: any,
		failed = false,
	}, Loading)
	local _, set = Ui.meter(root, UDim2.fromOffset(240, 12), UDim2.new(0.5, -120, 0.5, 98), Theme.Mint, Theme.Slate)
	self.set = set
	return self
end

function Loading.progress(self: any, value: number)
	if self.root then
		self.set(value)
	end
end

-- The server refused to open this profile. Nothing was lost; rejoining is the only useful action.
function Loading.fail(self: any, code: string?)
	self.failed = true
	if not self.root then
		return
	end
	local root = self.root
	Ui.setText(self.text, Locale.code(code) .. " " .. Locale.t("Load.Safe"), Theme.Orange)
	self.text.Size = UDim2.new(1, -40, 0, 46)
	self.set(0)
	Ui.button(root, Locale.t("Load.Again"), UDim2.fromOffset(240, 54), UDim2.new(0.5, -120, 0.5, 124), {
		style = "primary",
		glyph = "play",
		onTap = function()
			local ok = pcall(function()
				TeleportService:Teleport(game.PlaceId, self.player)
			end)
			if not ok then
				Ui.setText(self.text, Locale.t("Load.Leave"))
			end
		end,
	}).Name = "Again"
end

function Loading.finish(self: any)
	if self.root and not self.failed then
		self.root:Destroy()
		self.root = nil
	end
end

return Loading
