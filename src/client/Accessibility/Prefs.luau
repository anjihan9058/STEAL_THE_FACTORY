--!strict
-- Player settings turned into plain switches that the rest of the client reads.

local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Locale = require(Shared.Locale)
local Signal = require(Shared.Signal)
local Ui = require(script.Parent.Parent.Ui.Ui)

local Prefs = {}

Prefs.Defaults = {
	language = "auto",
	tapHold = false,
	shake = true,
	reducedLight = false,
	bigText = false,
	captions = true,
	reduceOthers = false,
	reducedVfx = "auto",
	volumeUi = 0.8,
	volumeFx = 0.8,
	volumeEnv = 0.6,
	tradeOptIn = false,
} :: { [string]: any }

Prefs.Values = table.clone(Prefs.Defaults)
Prefs.Changed = Signal.new()
Prefs.LanguageChanged = Signal.new()
Prefs.DeviceLanguage = "ko"
-- True while the device cannot keep up; only used when the setting is "auto".
Prefs.Struggling = false

local texts: { [Instance]: boolean } = {}

-- Text roots get resized when the "large text" switch changes.
function Prefs.watchText(root: Instance)
	texts[root] = true
end

local function resizeText()
	Ui.TextScale = if Prefs.Values.bigText then 1.3 else 1
	for root in texts do
		if root.Parent == nil then
			texts[root] = nil
		else
			for _, child in root:GetDescendants() do
				local px = child:GetAttribute("Px")
				if type(px) == "number" then
					Ui.limit(child, px)
				end
			end
		end
	end
end

function Prefs.setCapFactor(factor: number)
	if math.abs(Ui.CapFactor - factor) > 1e-3 then
		Ui.CapFactor = factor
		resizeText()
	end
end

function Prefs.apply(settings: { [string]: any }?)
	local previous = Locale.Language
	local bigBefore = Prefs.Values.bigText
	for key, default in Prefs.Defaults do
		local value = if settings then settings[key] else nil
		Prefs.Values[key] = if value ~= nil then value else default
	end
	Locale.use(Locale.resolve(Prefs.Values.language, Prefs.DeviceLanguage))
	if Prefs.Values.bigText ~= bigBefore then
		resizeText()
	end
	if Locale.Language ~= previous then
		Prefs.LanguageChanged:Fire(Locale.Language)
	end
	Prefs.Changed:Fire()
end

function Prefs.lowFx(): boolean
	local mode = Prefs.Values.reducedVfx
	return mode == "on" or (mode == "auto" and Prefs.Struggling)
end

-- Particle counts: a third on weak devices.
function Prefs.amount(count: number): number
	return if Prefs.lowFx() then math.max(1, math.ceil(count / 3)) else count
end

function Prefs.light(value: number): number
	return if Prefs.Values.reducedLight then value * 0.35 else value
end

-- Watches the frame rate for the automatic setting: five slow seconds switch it on, twenty fast ones switch it off.
function Prefs.measure(): RBXScriptConnection
	local frames, since = 0, os.clock()
	local slow, fast = 0, 0
	return RunService.Heartbeat:Connect(function()
		frames += 1
		local now = os.clock()
		if now - since < 1 then
			return
		end
		local rate = frames / (now - since)
		frames, since = 0, now
		slow = if rate < 27 then slow + 1 else 0
		fast = if rate > 50 then fast + 1 else 0
		if not Prefs.Struggling and slow >= 5 then
			Prefs.Struggling = true
			Prefs.Changed:Fire()
		elseif Prefs.Struggling and fast >= 20 then
			Prefs.Struggling = false
			Prefs.Changed:Fire()
		end
	end)
end

return Prefs
