-- One guided visit that opens every screen. Used for pictures (tools/build/screens) and for layout checks.
local roblox = require("@lune/roblox")
local Vector2, Enum = roblox.Vector2, roblox.Enum

local Scenes = {}

Scenes.Devices = {
	phone = { viewport = Vector2.new(844, 390), insets = { left = 47, right = 47, top = 0, bottom = 21 } },
	small = { viewport = Vector2.new(667, 375), insets = { left = 0, right = 0, top = 0, bottom = 0 } },
	tablet = { viewport = Vector2.new(1024, 768), insets = { left = 0, right = 0, top = 0, bottom = 0 } },
	desktop = { viewport = Vector2.new(1920, 1080), insets = { left = 0, right = 0, top = 0, bottom = 0 }, input = Enum.UserInputType.Keyboard },
	portrait = { viewport = Vector2.new(390, 844), insets = { left = 0, right = 0, top = 47, bottom = 34 } },
}

function Scenes.visit(Play, device, language, shot, only)
	local options = table.clone(device)
	options.locale = if language == "en" then "en-us" else "ko-kr"
	local play = Play.new(options)
	local function wants(name)
		return only == nil or next(only) == nil or only[name] == true
	end
	local function take(name)
		if wants(name) then
			shot(name, play)
		end
	end
	play:run(0.5)
	local me = play:join(101, "지한", true)
	play:run(0.15)
	take("loading")
	assert(play:until_(function()
		return play.app and play.app.state.ready
	end, 20), "the client never became ready")
	play:run(1.5)
	local app = play.app
	local engine = play.engine
	local state = app.state
	local net = app.net
	take("start")
	local function qa(key, value, amount)
		net:manage("qa", { key = key, value = value, amount = amount })
		play:run(0.4)
	end
	local function phase(name, limit)
		assert(play:until_(function()
			return state.round and state.round.state == name
		end, limit or 90), "never reached " .. name)
	end
	local function screen(name, id, args)
		if wants(name) then
			app.screens:close()
			app.screens:open(id, args)
			play:run(0.5)
			shot(name, play)
		end
	end
	local layout = play:shared("WorldLayout")
	local function walkTo(x, z, limit)
		play:walk(me, x, z)
		play:until_(function()
			return play.walkers[me] == nil
		end, limit or 20)
	end

	-- First the practice lever, then the real one.
	local lx, lz = layout.practiceLever(state.seat)
	local hx, hz = layout.home(state.seat)
	local way = Vector2.new(lx - hx, lz - hz)
	play:run(4)
	local stop = Vector2.new(lx, lz) - way.Unit * 2.5
	walkTo(stop.X, stop.Y)
	play:run(0.3)
	take("practice")
	app.input:start("hold")
	play:run(1.4)
	app.input:stop("hold")
	play:run(0.5)
	take("practicedone")
	local other = play:join(202, "Mina", false)
	local px, pz = layout.pad(1)
	walkTo(px * 1.35, pz * 1.35)
	phase("Contest", 40)
	play:run(0.4)
	take("atlever")
	app.input:start("hold")
	play:run(0.6)
	take("holding")
	play:run(1.5)
	take("owning")
	app.hud.expanded = true
	app.hud:refreshCells()
	play:run(0.3)
	take("standings")
	app.hud.expanded = false
	-- Keep taking the lever until somebody wins.
	local ticks = 0
	play:until_(function()
		ticks += 1
		if ticks % 20 == 0 then
			local feet = app.body:position()
			if feet and math.sqrt(feet.X * feet.X + feet.Z * feet.Z) > 13 and play.walkers[me] == nil then
				play:walk(me, px * 1.35, pz * 1.35)
			end
			app.input:start("hold")
		end
		return state.round.state == "Resolve" or state.round.state == "Recovery"
	end, 60)
	app.input:stop("hold")
	play:run(0.6)
	take("resolve")
	phase("Delivery", 30)
	play:run(1)
	take("delivery")
	play:run(3.5)
	take("result")
	if app.tutorialOpen then
		app.tutorial:close("skip")
	end

	-- Stock for the screens.
	qa("coins", 5_000_000)
	qa("dust", 20_000)
	for index, id in { "F01", "F05", "F12", "F23", "F31", "F44", "F57", "F60" } do
		qa("give", id, if index % 2 == 0 then 4 else 3)
	end
	for _ = 1, 5 do
		net:manage("buySlot")
		play:run(0.3)
	end
	local slot = 2
	for uid, item in state.items do
		if slot <= 6 and not item.slot then
			net:manage("place", { uidList = { uid }, slot = slot })
			slot += 1
			play:run(0.3)
		end
	end
	play:run(3)
	app.result:close()
	local home = layout
	walkTo(hx, hz)
	play:run(1)
	take("factory")
	if wants("factoryview") then
		local cx, cz = home.plotCenter(state.seat)
		local ox, oz = home.plotPoint(state.seat, 0, -34)
		local stop = app.camera:look(roblox.Vector3.new(ox, 22, oz), roblox.Vector3.new(cx, 3, cz), 5)
		play:run(0.5)
		take("factoryview")
		stop()
	end
	screen("home", "home")
	screen("place", "place")
	screen("placeslot", "place", { slot = 2 })
	screen("storage", "storage")
	if wants("storagepick") then
		local first
		for uid, item in state.items do
			if not item.slot then
				first = first or uid
			end
		end
		screen("storagepick", "storage", { key = first })
	end
	screen("inbox", "storage", { tab = "inbox" })
	screen("upgrade", "upgrade")
	for _, tab in { "direct", "shards", "evolve", "recipe", "mutate" } do
		screen("research_" .. tab, "research", { tab = tab })
	end
	screen("dex", "dex", { id = "F57" })
	screen("dex_special", "dex", { tab = "special" })
	screen("dex_variants", "dex", { tab = "variants" })
	screen("dex_odds", "dex", { tab = "odds" })
	screen("trade", "trade")
	screen("look", "look")
	screen("look_env", "look", { slot = "env" })
	screen("arena", "arena")
	screen("arena_results", "arena", { tab = "results" })
	screen("shop", "shop")
	screen("shop_item", "shop", { key = "P01" })
	screen("shop_show", "shop", { key = "D02" })
	screen("season", "season")
	screen("season_goals", "season", { tab = "goals" })
	screen("season_ranking", "season", { tab = "ranking" })
	screen("settings", "settings")
	screen("income", "income")
	screen("help", "help")
	screen("credits", "credits")
	screen("qa", "qa")
	app.screens:close()
	play:run(0.3)
	local _ = other
	local _ = engine
	return play
end

return Scenes
