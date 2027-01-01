--!strict
-- Ten short effects. A sound without an approved upload stays silent, but its caption still appears.

local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AssetManifest = require(Shared.AssetManifest)
local Config = require(Shared.Config)
local Locale = require(Shared.Locale)
local Prefs = require(script.Parent.Parent.Accessibility.Prefs)

local SoundController = {}
SoundController.__index = SoundController

-- Which volume slider a sound belongs to and whether it is worth a caption.
local BUS: { [string]: { bus: string, caption: boolean } } = {
	ratchet = { bus = "volumeFx", caption = false },
	connect = { bus = "volumeFx", caption = true },
	cell = { bus = "volumeFx", caption = false },
	lost = { bus = "volumeFx", caption = true },
	impact = { bus = "volumeFx", caption = false },
	travel = { bus = "volumeEnv", caption = true },
	arrive = { bus = "volumeEnv", caption = true },
	coin = { bus = "volumeUi", caption = false },
	warning = { bus = "volumeUi", caption = true },
	recovery = { bus = "volumeUi", caption = true },
}

function SoundController.new(app: any)
	local self = setmetatable({
		app = app,
		last = {} :: { [string]: number },
		sounds = {} :: { [string]: Sound },
		played = {} :: { [string]: number }, -- counts requests, for tests and the settings screen
	}, SoundController)
	local group = Instance.new("SoundGroup")
	group.Name = "STFEffects"
	group.Parent = SoundService
	for name in BUS do
		local id = AssetManifest.soundId(name)
		if id then
			local sound = Instance.new("Sound")
			sound.Name = name
			sound.SoundId = id
			sound.SoundGroup = group
			sound.Parent = group
			self.sounds[name] = sound
		end
	end
	return self
end

-- `scale` lets far-away things be quieter.
function SoundController.play(self: any, name: string, scale: number?)
	local now = os.clock()
	if now - (self.last[name] or -1) < Config.Client.SoundGapSec then
		return
	end
	self.last[name] = now
	self.played[name] = (self.played[name] or 0) + 1
	local rule = BUS[name]
	local volume = Prefs.Values[rule.bus] * (scale or 1)
	local sound = self.sounds[name]
	if sound and volume > 0 then
		sound.Volume = volume
		sound.PlaybackSpeed = 1 + ((now * 7) % 1 - 0.5) * 0.06
		sound:Play()
	end
	if rule.caption and Prefs.Values.captions then
		self.app.state:fire("caption", Locale.t("Caption." .. name))
	end
end

return SoundController
