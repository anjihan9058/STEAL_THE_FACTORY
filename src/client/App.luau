--!strict
-- Builds every client module in order and connects them. The start script and the automatic screen tests both use it.

local LocalizationService = game:GetService("LocalizationService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalogs = require(Shared.Catalogs)
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Locale = require(Shared.Locale)
local WorldLayout = require(Shared.WorldLayout)
local Prefs = require(script.Parent.Accessibility.Prefs)
local Ui = require(script.Parent.Ui.Ui)
local State = require(script.Parent.Controllers.State)
local Network = require(script.Parent.Controllers.Network)
local Body = require(script.Parent.Controllers.Body)
local CameraController = require(script.Parent.Controllers.CameraController)
local SoundController = require(script.Parent.Controllers.SoundController)
local Names = require(script.Parent.Controllers.Names)
local Rankings = require(script.Parent.Controllers.Rankings)
local Feed = require(script.Parent.Controllers.Feed)
local HoldController = require(script.Parent.Input.HoldController)
local InputController = require(script.Parent.Input.InputController)
local Animator = require(script.Parent.World.Animator)
local ActorView = require(script.Parent.World.ActorView)
local WorldView = require(script.Parent.World.WorldView)
local Inspect = require(script.Parent.World.Inspect)
local Fx = require(script.Parent.Effects.Fx)
local Products = require(script.Parent.Effects.Products)
local CombatView = require(script.Parent.Effects.CombatView)
local Special = require(script.Parent.Effects.Special)
local Victory = require(script.Parent.Effects.Victory)
local Stage = require(script.Parent.Hud.Stage)
local Hud = require(script.Parent.Hud.Hud)
local Notices = require(script.Parent.Hud.Notices)
local Result = require(script.Parent.Hud.Result)
local Tutorial = require(script.Parent.Hud.Tutorial)
local Asks = require(script.Parent.Hud.Asks)
local Loading = require(script.Parent.Hud.Loading)
local Manager = require(script.Parent.Screens.Manager)

local App = {}

local PREVIEW_SECONDS = 6

local function deviceLanguage(): string
	local ok, id = pcall(function(): string
		return LocalizationService.RobloxLocaleId
	end)
	return if ok and string.sub(string.lower(id), 1, 2) == "ko" then "ko" else "en"
end

-- Engine panels that would cover ours or share a key with them.
local function quietCoreGui()
	for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu } do
		pcall(function()
			StarterGui:SetCoreGuiEnabled(kind, false)
		end)
	end
	-- "Reset character" would only confuse: coming back is handled by the round.
	task.spawn(function()
		for _ = 1, 10 do
			local ok = pcall(function()
				StarterGui:SetCore("ResetButtonCallback", false)
			end)
			if ok then
				return
			end
			task.wait(1)
		end
	end)
end

local botNames: { [string]: number } = {}
for index, name in Config.Bots.Names do
	botNames[name] = index
end

local function addPreviews(app: any)
	local ending: (() -> ())? = nil
	local function away(from: Vector3, at: Vector3, seconds: number)
		if ending then
			ending()
		end
		local stop = app.camera:look(from, at, seconds)
		app.stage.windowGui.Enabled = false
		app.stage.hudGui.Enabled = false
		local live = true
		local function finish()
			if live then
				live = false
				ending = nil
				stop()
				app.stage.windowGui.Enabled = true
				app.stage.hudGui.Enabled = true
			end
		end
		ending = finish
		task.delay(seconds, finish)
	end

	-- My own plot and crane for six seconds, on this screen only.
	function app.preview(ids: { string })
		local seat = app.state.seat
		local plot = app.world and app.world.plots[seat]
		if not plot then
			return
		end
		local looks: { [string]: string } = {}
		local victory: string? = nil
		for _, id in ids do
			local cosmetic = Catalogs.Cosmetics.get(id)
			if cosmetic then
				looks[cosmetic.slot] = id
				if cosmetic.slot == "victory" then
					victory = victory or id
				end
			end
		end
		plot:previewLook(looks, PREVIEW_SECONDS)
		local hx, hz = WorldLayout.plotPoint(seat, 0, -34)
		local cx, cz = WorldLayout.plotCenter(seat)
		if looks.crane then
			local before = app.world.center.craneLook
			app.world.center:paintCrane(looks.crane)
			task.delay(PREVIEW_SECONDS, function()
				app.world.center:paintCrane(before)
			end)
			away(Vector3.new(hx * 0.3, 20, hz * 0.3), Vector3.new(0, 10, 0), PREVIEW_SECONDS)
		else
			away(Vector3.new(hx, 22, hz), Vector3.new(cx, 3, cz), PREVIEW_SECONDS)
		end
		if victory then
			local all = {}
			for _, id in ids do
				table.insert(all, id)
			end
			for index, id in all do
				task.delay(0.3 + (index - 1) * 1.9, function()
					Victory.play(app, id, plot:dockPoint() + Vector3.new(0, 2, 0), seat, 1)
				end)
			end
		end
		app.toast.show(Locale.t("Look.Previewing", { s = PREVIEW_SECONDS }), "plain")
	end

	-- One-time shows, without spending a ticket and without anyone else seeing them.
	function app.previewShow(key: string, picks: { string })
		local seat = math.max(1, app.state.seat)
		local cx, cz = WorldLayout.home(seat)
		away(Vector3.new(cx, 14, cz), Vector3.new(0, 26, 0), PREVIEW_SECONDS)
		if key == "D01" then
			Special.skyShow(app, seat, PREVIEW_SECONDS * 1_000)
		else
			local shown = if #picks == 3 then picks else { "F01", "F23", "F57" }
			Special.parade(app, seat, shown, PREVIEW_SECONDS * 1_000)
		end
		app.toast.show(Locale.t("Look.Previewing", { s = PREVIEW_SECONDS }), "plain")
	end
end

-- Creates the whole client. `remotes` may be replaced by a test.
function App.start(remotes: { [string]: any }?): any
	local player = Players.LocalPlayer :: Player
	Prefs.DeviceLanguage = deviceLanguage()
	Prefs.apply(nil)
	quietCoreGui()

	local state: any = State.new(player.UserId)
	local app: any = { state = state, player = player, tutorialOpen = false, blocked = {}, arenaJoined = false, arenaLog = nil }
	function app.short(value: number): string
		return Format.short(value, Locale.Language)
	end
	function app.clock(seconds: number): string
		return Format.clock(seconds)
	end
	function app.botName(name: string): string
		local index = botNames[name]
		return if index and Locale.Language ~= "ko" then Config.Bots.NamesEn[index] else name
	end

	app.stage = Stage.new(app)
	local loading: any = Loading.new(app.stage, player)
	state:on("present:loadFailed", function(a: any)
		loading:fail(a.code)
	end)

	app.net = Network.new(state, remotes or Network.find(ReplicatedStorage))
	app.net.onDropped = function()
		app.toast.code("no_answer")
	end
	app.names = Names.new(app)
	app.rankings = Rankings.new(app)
	app.animator = Animator.new()
	app.animator:onStep(function()
		app.net:step()
	end)
	app.sound = SoundController.new(app)
	Ui.onPress = function()
		app.sound:play("coin", 0.25)
	end
	local notices: any = Notices.new(app)
	app.toast = {
		show = function(text: string, tone: string?)
			notices:show(text, tone)
		end,
		code = function(code: string?)
			notices:code(code)
		end,
		banner = function(text: string, seconds: number, tone: string?)
			notices:announce(text, seconds, tone)
		end,
	}
	app.body = Body.new(state)
	app.camera = CameraController.new(app)
	app.screens = Manager.new(app)
	app.hold = HoldController.new(app)
	app.input = InputController.new(app)
	app.fx = Fx.new(app)
	app.products = Products.new(app)

	local root = Workspace:WaitForChild("STF")
	app.worldFolder = Instance.new("Folder")
	app.worldFolder.Name = "STFLocal"
	app.worldFolder.Parent = Workspace
	app.actors = ActorView.new(app, root)
	app.combat = CombatView.new(app)
	app.world = WorldView.new(app, root)
	app.hud = Hud.new(app)
	app.result = Result.new(app)
	app.tutorial = Tutorial.new(app)
	app.asks = Asks.new(app)
	addPreviews(app)
	Feed.start(app)
	Inspect.start(app)
	Prefs.measure()

	state:on("settings", function(settings: any)
		Prefs.apply(settings)
	end)
	local function report()
		app.net:manage("ready", { key = app.input.kind })
	end
	state:on("present:ready", function(_a: any)
		report()
	end)
	state:on("ready", function()
		loading:finish()
		local flags = state.parts.flags or {}
		if not flags.tutorialClosed then
			app.tutorial:open()
		end
	end)
	-- The cover also shows how much of the map is still being built.
	app.animator:onStep(function()
		if not state.ready then
			loading:progress(1 - math.clamp(app.world:waiting() / 120, 0, 0.9) - 0.05)
		end
	end)
	app.loading = loading
	RunService.Heartbeat:Wait()
	if not state.ready then
		app.net:snapshot()
	end
	return app
end

return App
