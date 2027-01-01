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

-- A second and a third visit: what happens around the centre, and what happens between people and in menus.
function Scenes.events(Play, device, language, shot, only)
	return Scenes.special(Play, device, language, shot, only, "centre")
end

function Scenes.deals(Play, device, language, shot, only)
	return Scenes.special(Play, device, language, shot, only, "deals")
end

function Scenes.special(Play, device, language, shot, only, part)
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
	local traded
	play.engine.onClientMessage = function(_player, name, message)
		if name == "Presentation" and message.effectId == "trade" then
			traded = message.anchors
		end
	end
	local me = play:join(101, "지한", true)
	assert(play:until_(function()
		return play.app and play.app.state.ready
	end, 20), "the client never became ready")
	local other = play:join(202, "Mina", false)
	local app, state, net = play.app, play.app.state, play.app.net
	play:run(2)
	app.tutorial:close("skip")
	net:manage("setting", { key = "reducedVfx", value = "off" })
	local ctx = play.kernel.ctx
	local layout = play:shared("WorldLayout")
	local function qa(key, value, amount)
		net:manage("qa", { key = key, value = value, amount = amount })
		play:run(0.4)
	end
	local function phase(name, limit)
		assert(play:until_(function()
			return state.round and state.round.state == name
		end, limit or 120), "never reached " .. name)
	end
	local function walkTo(x, z, limit)
		play:walk(me, x, z)
		play:until_(function()
			return play.walkers[me] == nil
		end, limit or 20)
	end
	-- Robots stand still so that the visit always goes the same way.
	local think = ctx.bots.step
	local function robots(on)
		ctx.bots.step = if on then think else function() end
	end
	local px, pz = layout.pad(1)
	local function win()
		phase("Contest")
		walkTo(px * 1.35, pz * 1.35)
		local ticks = 0
		play:until_(function()
			ticks += 1
			if ticks % 10 == 0 then
				app.input:start("hold")
			end
			return state.round.state ~= "Contest"
		end, 60)
		app.input:stop("hold")
	end
	local function confirmScreen(name, id, args, label)
		if wants(name) then
			app.screens:close()
			app.screens:open(id, args)
			play:run(0.5)
			play:tap(label)
			play:run(0.3)
			shot(name, play)
			app.screens:close()
			play:run(0.3)
		end
	end
	if part == "deals" then
		Scenes.dealsPart(play, take, wants, qa, confirmScreen, me, other, function()
			return traded
		end)
		return play
	end
	robots(false)
	win()
	play:run(0.8)
	take("win")
	play:run(1.4)
	take("winparade")
	phase("Delivery")
	play:run(4)
	take("wincard")
	app.result:close()

	-- Things around the centre.
	qa("coinRain")
	qa("event", "coinRain")
	phase("Contest")
	play:run(3)
	take("coinrain")
	local nx, nz
	for index, node in state.nodes do
		if node.kind == "gear" then
			nx, nz = ctx.nodes:position(index)
		end
	end
	walkTo(nx, nz + 2)
	play:run(0.2)
	take("node")
	app.input:start("hold")
	local opened = play:until_(function()
		return app.hud.choice.root.Visible
	end, 12)
	assert(opened, "the gear post never offered weapons")
	app.input:stop("hold")
	play:run(0.3)
	take("gearchoice")
	qa("weapon", "W15")
	play:run(0.3)
	take("weapon")
	app.input:start("weapon")
	play:run(0.2)
	app.input:stop("weapon")
	play:run(0.15)
	take("weaponfire")

	for _, event in { "rainbow", "everyone", "jackpot", "chaos" } do
		qa("event", event)
		robots(event ~= "rainbow")
		phase(if event == "jackpot" then "Resolve" else "Preview")
		phase("Contest")
		walkTo(px * 1.6, pz * 1.6)
		play:run(4)
		take(event)
		app.input:start("hold")
		play:run(1.4)
		app.input:stop("hold")
		phase("Resolve")
		play:run(0.8)
		take(event .. "_end")
		app.result:close()
	end
	robots(true)
	qa("event", "boss")
	assert(play:until_(function()
		return state.events.boss ~= nil
	end, 120), "the raid never started")
	play:run(2)
	walkTo(px * 2.6, pz * 2.6)
	take("boss")
	local beam = false
	play.app.state:on("present:bossBeam", function()
		beam = true
	end)
	play:until_(function()
		app.input:start("attack")
		return beam
	end, 15)
	play:run(1.2)
	take("bossbeam")
	local core = false
	play.app.state:on("present:bossCore", function()
		core = true
	end)
	play:until_(function()
		app.input:start("attack")
		return core
	end, 30)
	play:run(0.6)
	take("bosscore")
	app.input:stop("attack")
	if ctx.events.boss then
		ctx.events.boss.hp = 1
	end
	app.input:start("attack")
	play:until_(function()
		app.input:start("attack")
		return state.events.boss == nil
	end, 60)
	app.input:stop("attack")
	play:run(0.6)
	take("bosswon")

	return play
end

function Scenes.dealsPart(play, take, wants, qa, confirmScreen, _me, other, latest)
	local app, state, net = play.app, play.app.state, play.app.net
	local ctx = play.kernel.ctx
	local T = play:shared("Locale").t
	-- Stock for the rest.
	qa("coins", 5_000_000_000)
	qa("dust", 90_000)
	local Catalogs = play:shared("Catalogs")
	for index, producer in Catalogs.Producers do
		if index <= 24 then
			qa("give", producer.id, 1)
		end
	end
	net:manage("qa", { key = "give", value = "F03", amount = 3 })
	play:run(1)
	app.screens:close()
	app.result:close()

	-- Trade between two people.
	qa("flag", "TradeEnabled")
	for _, id in { 101, 202 } do
		local session = ctx.sessions:get(id)
		ctx.sessions:transact(session, function(profile)
			profile.settings.tradeOptIn = true
			profile.counters.activeSec = 9_000
			if id == 202 then
				local ItemOps = play:require("server", play.serverFolder:FindFirstChild("Domain"):FindFirstChild("ItemOps"))
				for index, producer in Catalogs.Producers do
					if index <= 20 then
						ItemOps.grant(profile, { catalogId = producer.id, source = "central" }, { uid = ctx.uid, utc = ctx.clock.utc() })
					end
				end
			end
			return true, nil
		end, true)
	end
	play:run(1)
	play:fire(other, "Trade", { op = "request", target = 101 })
	play:run(1)
	take("tradeask")
	net:trade("accept", { tradeId = state.trade.id })
	play:run(1)
	take("tradeopen")
	local function uids(userId, wanted)
		local list = {}
		for uid, item in ctx.sessions:get(userId).profile.inventory do
			if table.find(wanted, item.catalogId) and item.source == "central" and #list < #wanted then
				table.insert(list, uid)
			end
		end
		return list
	end
	net:trade("offer", { tradeId = state.trade.id, revision = state.trade.revision, uids = uids(101, { "F12", "F20" }) })
	play:run(0.6)
	play:fire(other, "Trade", { op = "offer", tradeId = latest().id, revision = latest().revision, uids = uids(202, { "F15" }) })
	play:run(0.6)
	take("tradeoffers")
	net:trade("confirm", { tradeId = state.trade.id, revision = state.trade.revision })
	play:run(0.5)
	play:fire(other, "Trade", { op = "confirm", tradeId = latest().id, revision = latest().revision })
	play:run(1)
	take("tradereview")
	play:run(5)
	take("tradefinal")
	net:trade("finalize", { tradeId = state.trade.id, revision = state.trade.revision })
	play:fire(other, "Trade", { op = "finalize", tradeId = latest().id, revision = latest().revision })
	play:run(3)
	take("tradedone")
	app.screens:close()

	-- Arena.
	net:manage("arenaJoin")
	play:run(0.5)
	qa("arena")
	play:run(1)
	if wants("arenaresult") or wants("arenabattle") then
		app.screens:open("arena", { tab = "results" })
		play:run(1)
		take("arenaresult")
		play:tap("vs")
		play:run(5)
		take("arenabattle")
		app.screens:close()
	end

	-- Questions before anything that cannot be taken back, and the chosen cards.
	local spare
	for uid, item in state.items do
		if item.catalogId == "F03" and item.source == "central" then
			spare = table.concat({ item.catalogId, item.stars, item.mutation, item.source, tostring(item.bound), tostring(item.favorite), tostring(item.noDust), item.tradeHold or "" }, "|")
		end
	end
	if wants("storageitem") then
		app.screens:open("storage", { key = spare })
		play:run(0.5)
		take("storageitem")
	end
	confirmScreen("recycle", "storage", { key = spare }, string.match(T("Storage.Recycle"), "^%S+"))
	for name, args in {
		evolveitem = { tab = "evolve" },
		recipeitem = { tab = "recipe" },
		mutateitem = { tab = "mutate" },
		directitem = { tab = "direct" },
	} do
		if wants(name) then
			app.screens:open("research", args)
			play:run(0.5)
			local cards = play:buttons()
			for _, card in cards do
				if card.Name == "Card" then
					play.engine:tap(card)
					break
				end
			end
			play:run(0.5)
			take(name)
			app.screens:close()
			play:run(0.3)
		end
	end
	if wants("lookitem") then
		app.screens:open("look", { slot = "env" })
		play:run(0.4)
		local cards = play:buttons()
		for _, card in cards do
			if card.Name == "Card" then
				play.engine:tap(card)
			end
		end
		play:run(0.5)
		take("lookitem")
		app.screens:close()
	end
	qa("flag", "StoreEnabled")
	play:run(1)
	qa("receipt", "D01")
	qa("receipt", "D02")
	play:run(1)
	-- Shows only start between contests.
	local function pause()
		play:until_(function()
			return state.round.state == "Contest"
		end, 90)
		play:until_(function()
			return state.round.state == "Delivery" or state.round.state == "Preview"
		end, 90)
	end
	pause()
	net:manage("ticketUse", { key = "D01" })
	play:run(0.2)
	local Vector3 = roblox.Vector3
	local stop = app.camera:look(Vector3.new(0, 8, 110), Vector3.new(0, 52, 0), 6)
	play:run(4.4)
	take("skyshow")
	stop()
	play:run(14)
	pause()
	local picks = { "F12", "F20", "F05" }
	net:manage("ticketUse", { key = "D02", uidList = picks }, function(ok, code)
		assert(ok, code)
	end)
	play:run(0.2)
	stop = app.camera:look(Vector3.new(0, 26, 88), Vector3.new(0, 8, 0), 12)
	play:run(9.5)
	take("parade")
	stop()
	app.asks.offline({ seconds = 12_600, coins = 1_234_567 })
	play:run(0.3)
	take("offline")
	app.asks.close()
	net:manage("setting", { key = "bigText", value = true })
	play:run(1)
	for _, entry in { { "bighome", "home" }, { "bigshop", "shop" }, { "bigstorage", "storage" } } do
		if wants(entry[1]) then
			app.screens:open(entry[2])
			play:run(0.5)
			take(entry[1])
			app.screens:close()
			play:run(0.2)
		end
	end
	take("bighud")
end

return Scenes
