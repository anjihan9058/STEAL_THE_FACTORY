-- The real start scripts once more: the map itself, input devices, missing outside files, and a crowded server.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Play = require("../harness/Play")
local Scenes = require("../harness/Scenes")
local Vector2, Vector3, Enum, CFrame = roblox.Vector2, roblox.Vector3, roblox.Enum, roblox.CFrame

-- Read before any virtual thread runs.
local KIT = fs.readFile("art/exports/mesh/kit/report_kit.csv")

local function start(device)
	local play = Play.new(table.clone(Scenes.Devices[device or "phone"]))
	local me = play:join(101, "One", true)
	assert(play:until_(function()
		return play.app and play.app.state.ready
	end, 20), "the client never became ready")
	return play, me
end

local function count(root, test)
	local total = 0
	for _, item in root:GetDescendants() do
		if test(item) then
			total += 1
		end
	end
	return total
end

local function census(root)
	local plots, levers = 0, 0
	for _, plot in root:FindFirstChild("Plots"):GetChildren() do
		if string.match(plot.Name, "^Plot%d$") then
			plots += 1
		end
	end
	for _, item in root:GetDescendants() do
		if string.match(item.Name, "^Lever%d$") or string.match(item.Name, "^Pad%d$") then
			levers += 1
		end
	end
	return {
		plots = plots,
		rails = #root:FindFirstChild("Rails"):GetChildren(),
		altars = #root:FindFirstChild("Altar"):GetChildren() > 0 and 1 or 0,
		nodes = #root:FindFirstChild("Nodes"):GetChildren(),
		levers = levers,
		parts = count(root, function(item)
			return item:IsA("BasePart")
		end),
	}
end

return function(t)
	t.test("T01 the map has 8 plots, 8 rails, one altar and 3 outposts, and building twice changes nothing", function()
		local play = start()
		local workspace = play.engine:service("Workspace")
		local root = workspace:FindFirstChild("STF")
		local first = census(root)
		t.eq(first.plots, 8, "plots")
		t.eq(first.rails, 8, "rails")
		t.eq(first.altars, 1, "altars")
		t.eq(first.nodes, 3, "outposts")
		-- A map of the owner with the same name must survive.
		local builder
		for _, item in play.engine:service("ReplicatedStorage"):GetDescendants() do
			if item.Name == "WorldBuilder" then
				builder = play:require("server", item)
			end
		end
		builder.build(workspace)
		builder.build(workspace)
		local maps = 0
		for _, item in workspace:GetChildren() do
			if item.Name == "STF" then
				maps += 1
			end
		end
		t.eq(maps, 1, "maps after building again")
		local again = census(workspace:FindFirstChild("STF"))
		for key, value in first do
			if key ~= "parts" then
				t.eq(again[key], value, key .. " after building again")
			end
		end
		workspace:FindFirstChild("STF"):SetAttribute("Version", nil)
		builder.build(workspace)
		t.ok(workspace:FindFirstChild("STF_Original"), "a foreign map was kept")
		-- One listener per remote, however often the map is built.
		local heard = 0
		for _, item in play.engine:service("ReplicatedStorage"):GetDescendants() do
			if item:IsA("RemoteEvent") then
				local signals = rawget(item, "_signals") or {}
				for name, signal in signals do
					local listeners = #signal.list
					heard += listeners
					t.ok(listeners <= 1, item.Name .. " " .. name .. " has " .. listeners .. " listeners")
				end
			end
		end
		t.ok(heard >= 8, "remotes are connected")
	end)

	t.test("T01 the checks for the real Studio run and agree with the stand-in engine", function()
		local play = start()
		local lines = {}
		play.onPrint = function(text)
			table.insert(lines, text)
		end
		play:extra("server", "tests/studio/EngineChecks.server.luau")
		play:run(8)
		t.eq(#lines, 5, "lines")
		for _, line in lines do
			t.ok(string.find(line, "STF_CHECK PASS", 1, true) == 1, line)
		end
	end)

	t.test("T24 keyboard, gamepad, touch and tap-to-hold all drive the same one second hold", function()
		local play, me = start()
		local app, state = play.app, play.app.state
		app.tutorial:close("skip")
		play.kernel.ctx.bots.step = function() end
		play:until_(function()
			return state.round and state.round.state == "Contest"
		end, 60)
		local px, pz = play:shared("WorldLayout").pad(1)
		play:walk(me, px * 1.35, pz * 1.35)
		play:until_(function()
			return play.walkers[me] == nil
		end, 20)
		local capture = play.kernel.ctx.capture
		local function lose()
			-- Somebody else's clean second would do the same.
			play.kernel.ctx.capture.machine.owner = nil
			play:run(0.5)
		end
		local function press(kind, key, down)
			local input = { UserInputType = kind, KeyCode = key }
			if down then
				app.input:began(input, false)
			else
				app.input:ended(input)
			end
		end
		for _, device in {
			{ Enum.UserInputType.Keyboard, Enum.KeyCode.E },
			{ Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonX },
		} do
			app.input:detect(device[1])
			press(device[1], device[2], true)
			play:run(0.5)
			t.eq(state.round.owner, 0, "half a second is not enough")
			press(device[1], device[2], false)
			play:run(1)
			t.eq(state.round.owner, 0, "letting go stops the hold")
			press(device[1], device[2], true)
			play:run(1.5)
			t.eq(state.round.owner, state.seat, device[1].Name .. " took the lever")
			press(device[1], device[2], false)
			lose()
		end
		-- Tap to start, tap to stop.
		app.net:manage("setting", { key = "tapHold", value = true })
		play:run(0.6)
		app.input:start("hold")
		app.input:stop("hold")
		play:run(0.4)
		app.input:start("hold")
		app.input:stop("hold")
		play:run(1.2)
		t.eq(state.round.owner, 0, "a second tap cancels")
		app.input:start("hold")
		app.input:stop("hold")
		play:run(1.5)
		t.eq(state.round.owner, state.seat, "one tap is enough")
		local _ = capture
	end)

	t.test("T24 every seat can be told apart without colour: its own shape and number", function()
		local play = start()
		local Ui = play:client("Ui/Ui")
		local seen = {}
		local holder = Ui.box(play.app.stage.hud, roblox.UDim2.fromOffset(100, 100))
		for seat = 1, 8 do
			local badge = Ui.badge(holder, seat, 30)
			t.eq(badge:FindFirstChild("Number").Text, tostring(seat), "number")
			local rows = {}
			for _, item in badge:FindFirstChild("Glyph"):GetDescendants() do
				if item:IsA("Frame") then
					table.insert(rows, tostring(item.Position) .. tostring(item.Size))
				end
			end
			table.sort(rows)
			local shape = table.concat(rows, "|")
			t.ok(#rows > 0, "seat " .. seat .. " has a shape")
			t.no(seen[shape], "seat " .. seat .. " repeats a shape")
			seen[shape] = seat
		end
	end)

	t.test("each week of the season puts its own theme first on the factory menu and in the shop", function()
		local want = { { "dex", "P01" }, { "research", "P02" }, { "arena", "P05" }, { "season", "D02" } }
		for week, expected in want do
			local options = table.clone(Scenes.Devices.phone)
			options.utc = 1_798_761_600 + (week - 1) * 7 * 86_400 + 3_600
			local play = Play.new(options)
			play:join(101, "One", true)
			play:until_(function()
				return play.app and play.app.state.ready
			end, 20)
			play.app.tutorial:close("skip")
			play:run(1)
			local Locale = play:shared("Locale")
			play.app.screens:open("home")
			play:run(0.3)
			play:tap(Locale.t("Theme." .. week))
			local stack = play.app.screens.stack
			t.eq(stack[#stack].id, expected[1], "week " .. week)
			t.ok(table.find(play:shared("Config").Season.Themes[play.app.state:themeWeek()].skus, expected[2]), "shop item of week " .. week)
		end
	end)

	t.test("the whale over the crane is labelled as an example during the first steps only, and a beaten player gets arrows", function()
		local play = start()
		local app = play.app
		local Locale = play:shared("Locale")
		play:run(0.5)
		local label = app.tagGui:FindFirstChild("ExampleLabel")
		t.ok(label and app.world.center.example, "the hologram is there while the first steps are open")
		t.eq(label:FindFirstChildWhichIsA("TextLabel").Text, Locale.t("Tutorial.Example"))
		app.tutorial:close("skip")
		play:run(0.5)
		t.eq(app.world.center.example, nil)
		t.eq(app.tagGui:FindFirstChild("ExampleLabel"), nil)
		local function arrows()
			local shown = 0
			for _, arrow in app.tutorial.arrows do
				shown += if arrow.Transparency < 1 then 1 else 0
			end
			return shown
		end
		t.eq(arrows(), 0)
		app.state:fire("present:calmHint", { x = 0, z = -61 })
		play:run(0.5)
		t.ok(arrows() > 0, "arrows point the way")
		play:run(21)
		t.eq(arrows(), 0, "and go away again")
	end)

	t.test("T25 an approved imported model moves like the procedural one, changes detail and loses its scripts", function()
		local play = start()
		local Manifest = play:shared("AssetManifest")
		local storage = play.engine:service("ReplicatedStorage")
		local adapters, kit
		for _, item in storage:GetDescendants() do
			if item.Name == "AssetAdapters" then
				adapters = play:require("client", item)
			elseif item.Name == "Kit" then
				kit = play:require("client", item)
			end
		end
		local function make(class, name, parent)
			local item = play.engine:globals().Instance.new(class)
			item.Name = name
			item.Parent = parent
			return item
		end
		local folder = make("Folder", "producer", make("Folder", "STFImported", storage))
		local model = make("Model", "F58", folder)
		local blueprint = adapters.blueprint("producer", "F58")
		local rest = kit.pose(blueprint, 0, 0, 1)
		-- The file was exported around its own origin, then dropped somewhere else in the place.
		local offset = CFrame.new(40, 3, -7)
		model.WorldPivot = offset
		for index, joint in blueprint.joints do
			for _, ending in { "", "__L1", "__L2" } do
				local part = make("MeshPart", adapters.meshName(joint.name) .. ending, model)
				part.Size = Vector3.new(1, 1, 1)
				part.CFrame = offset * rest[index] * CFrame.new(0, 0.5, 0)
			end
		end
		make("MeshPart", "root__seat__neon", model).CFrame = offset * rest[1]
		make("Script", "Surprise", model)
		make("MeshPart", "unknownname", model)
		Manifest.Models["producer/F58"] = { id = "F58", source = "internal", author = "project", license = "original", file = "F058_01_model.fbx", assetId = 1, status = "verified", fallback = "procedural" }
		local place = CFrame.new(10, 0, 20)
		local rig = adapters.build("producer", "F58", { seat = roblox.Color3.fromRGB(1, 2, 3) }, place)
		t.eq(adapters.Report.imported, 1, "imported")
		local joints = #blueprint.joints
		t.eq(#rig.parts, joints * 3 + 1, "known meshes only")
		t.eq(count(rig.model, function(item)
			return item:IsA("LuaSourceContainer")
		end), 0, "scripts")
		local function visible()
			return count(rig.model, function(item)
				return item:IsA("BasePart")
			end)
		end
		t.eq(visible(), joints + 1, "near meshes")
		for index, entry in rig.blueprint.parts do
			if rig.parts[index].Name == "root" then
				t.near((rig.parts[index].Position - (place * rest[1] * CFrame.new(0, 0.5, 0)).Position).Magnitude, 0, 0.001, "placed")
				t.eq(entry.joint, 1, "joint")
			end
		end
		local Factory
		for _, item in storage:GetDescendants() do
			if item.Name == "ProceduralFactory" then
				Factory = play:require("client", item)
			end
		end
		-- Same joint frames as the procedural body at the same moment.
		local twin = Factory.build(blueprint, nil, place)
		twin.seed = rig.seed
		local moved, frames = {}, {}
		Factory.pose(rig, 3.3, moved, frames, true)
		Factory.pose(twin, 3.3, {}, {}, true)
		for index, entry in rig.blueprint.parts do
			if rig.shown[index] and entry.joint == joints then
				local want = place * twin.frames[joints] * entry.cf
				local at = table.find(moved, rig.parts[index])
				t.near((frames[at].Position - want.Position).Magnitude, 0, 0.001, "same motion")
			end
		end
		Factory.setLevel(rig, 2)
		t.eq(visible(), joints, "middle meshes")
		Factory.setLevel(rig, 3)
		t.eq(visible(), joints, "far meshes")
		Factory.setLevel(rig, 1)
		t.eq(visible(), joints + 1, "near again")
		-- A mutation needs every small part, so it stays procedural.
		t.ok(#adapters.build("producer", "F58", { mutation = "gold" }, place).parts > joints * 3 + 1, "mutation")
		t.eq(adapters.Report.imported, 1, "not imported for a mutation")
	end)

	t.test("T25 the prepared CC0 models fit their joints, and the map uses them once they are approved", function()
		local play, me = start()
		local storage = play.engine:service("ReplicatedStorage")
		local function module(side, name)
			for _, item in storage:GetDescendants() do
				if item.Name == name then
					return play:require(side, item)
				end
			end
			error("no module " .. name)
		end
		local Manifest, adapters, kit = module("server", "AssetManifest"), module("server", "AssetAdapters"), module("server", "Kit")
		local function make(class, name, parent)
			local item = play.engine:globals().Instance.new(class)
			item.Name = name
			item.Parent = parent
			return item
		end
		local imported = make("Folder", "STFImported", storage)
		local groups = { landmark = make("Folder", "landmark", imported), decor = make("Folder", "decor", imported) }
		local seen = 0
		for _, row in string.split(KIT, "\n") do
			local cells = string.split(row, ",")
			local id, group = cells[1], if cells[2] == "landmarks" then "landmark" else "decor"
			if #cells < 10 or id == "id" then
				continue
			end
			seen += 1
			local entry = Manifest.Models[group .. "/" .. id]
			t.ok(entry and entry.license == "CC0-1.0" and entry.source ~= "internal", id .. " is registered")
			t.eq(entry.file, "art/exports/mesh/kit/" .. cells[3] .. "_model.fbx", id)
			t.ok(not Manifest.usable(entry), id .. " waits for approval")
			local blueprint = adapters.blueprint(group, id)
			local rest, jointOf = kit.pose(blueprint, 0, 0, 1), {}
			for index, joint in blueprint.joints do
				jointOf[adapters.meshName(joint.name)] = index
			end
			local model = make("Model", id, groups[group])
			for _, name in string.split(cells[9], " ") do
				local joint = jointOf[string.split(name, "__")[1]]
				t.ok(joint, id .. " has no joint for " .. name)
				make("MeshPart", name, model).CFrame = rest[joint]
			end
			entry.assetId, entry.status = 1, "verified"
			local rig = adapters.build(group, id, nil, CFrame.new())
			t.eq(#rig.parts, #string.split(cells[9], " "), id .. " uses every mesh")
		end
		t.eq(seen, 16, "models in the kit")
		t.eq(#adapters.Report.missing, 0, "missing")

		local spare = make("Folder", "Spare", play.engine:service("Workspace"))
		local root = module("server", "WorldBuilder").build(spare)
		local plot = root:FindFirstChild("Plots"):FindFirstChild("Plot1")
		local shed, tones = plot:FindFirstChild("Shed"), {}
		for _, part in shed:GetChildren() do
			t.eq(part.ClassName, "MeshPart", "imported shed")
			t.no(string.find(part.Name, "__L", 1, true), "only the near meshes stay")
			t.no(part.CanCollide, "the invisible block does the blocking")
			tones[part.Name] = part:GetAttribute("Tone") or "none"
		end
		for name, tone in { root = "none", root__a = "a", root__b = "b", root__neon = "none" } do
			t.eq(tones[name], tone, name .. " theme mark")
		end
		t.ok(plot:FindFirstChild("ShedBlock").CanCollide, "shed block")
		for _, name in { "Desk", "Kiosk" } do
			t.ok(plot:FindFirstChild(name):FindFirstChildWhichIsA("MeshPart"), name)
		end
		local covers = root:FindFirstChild("Covers")
		t.ok(covers:FindFirstChild("CoverModel1"):FindFirstChildWhichIsA("MeshPart"), "cover")
		t.ok(covers:FindFirstChild("Cover1").CanCollide, "cover block")

		-- The credits name a pack once, and only when the game really loads something from it.
		local function credited()
			play.app.screens:open("credits")
			play:run(0.5)
			local found = count(me:FindFirstChild("PlayerGui"), function(item)
				return item:IsA("TextLabel") and item.Text == "Quaternius · CC0-1.0"
			end)
			play.app.screens:close()
			return found
		end
		play.app.tutorial:close("skip")
		t.eq(credited(), 0, "nothing loaded yet")
		for _, entry in play:shared("AssetManifest").Models do
			entry.assetId, entry.status = 1, "verified"
		end
		t.eq(credited(), 1, "the pack is named")
	end)

	t.test("T25 without any outside file every model is the procedural one, and a lost approved file falls back", function()
		local play, me = start()
		local Manifest = play:shared("AssetManifest")
		local adapters
		for _, item in play.engine:service("ReplicatedStorage"):GetDescendants() do
			if item.Name == "AssetAdapters" then
				adapters = play:require("client", item)
			end
		end
		-- An approved row without its model in the place: one warning, same model as before.
		Manifest.Models["producer/F60"] = { id = "F60", source = "test", author = "test", license = "CC0", file = "x", assetId = 1, status = "verified", fallback = "procedural" }
		t.ok(#adapters.build("producer", "F60", nil, CFrame.new()).parts > 0, "fallback body")
		t.eq(adapters.Report.missing[1], "producer/F60", "reported")
		table.clear(adapters.Report.missing)
		Manifest.Models["producer/F60"] = nil
		local Catalogs = play:shared("Catalogs")
		for _, producer in Catalogs.Producers do
			for _, group in { "producer", "product" } do
				local rig = adapters.build(group, producer.id, nil, CFrame.new())
				t.ok(#rig.parts > 0, group .. " " .. producer.id)
			end
		end
		for _, weapon in Catalogs.Weapons do
			t.ok(#adapters.build("weapon", weapon.id, nil, CFrame.new()).parts > 0, weapon.id)
		end
		t.eq(adapters.Report.imported, 0, "imported models")
		t.eq(#adapters.Report.missing, 0, "missing files")
		for id in Manifest.Sounds do
			t.eq(Manifest.soundId(id), nil, "sound " .. id)
		end
		-- Fighting, earning and evolving do not care about files.
		local app, state, net = play.app, play.app.state, play.app.net
		app.tutorial:close("skip")
		local before = state:coins()
		play:run(5)
		t.ok(state:coins() > before, "income runs")
		net:manage("qa", { key = "give", value = "F09", amount = 3 })
		play:run(1)
		local uids = {}
		for uid, item in state.items do
			if item.catalogId == "F09" then
				table.insert(uids, uid)
			end
		end
		t.eq(#uids, 3, "three copies")
		net:manage("evolve", { uidList = uids })
		play:run(1)
		local star = 0
		for _, item in state.items do
			if item.catalogId == "F09" then
				star = item.stars
			end
		end
		t.eq(star, 2, "evolved")
		play:until_(function()
			return state.round and state.round.state == "Contest"
		end, 60)
		local other = play:join(202, "Two", false)
		play:run(1)
		local px, pz = play:shared("WorldLayout").pad(1)
		play:walk(me, px * 2, pz * 2)
		play:walk(other, px * 2 + 2, pz * 2)
		play:until_(function()
			return play.walkers[me] == nil and play.walkers[other] == nil
		end, 20)
		-- Step towards the other person so that the bat points the right way.
		play:walk(me, px * 2 + 0.6, pz * 2)
		play:run(0.3)
		local actor = play.kernel.ctx.actors["p:202"]
		local hp = actor.hp
		for _ = 1, 20 do
			app.input:start("attack")
			play:run(0.2)
			app.input:stop("attack")
		end
		t.ok(actor.hp < hp or not actor.alive, "the bat hits")
	end)

	t.test("T23 a crowded server: eight full factories, the raid and effects stay inside the instance budget", function()
		local play, me = start()
		local app, state, net = play.app, play.app.state, play.app.net
		app.tutorial:close("skip")
		for index = 2, 8 do
			play:join(100 + index, "P" .. index, false)
		end
		play:run(1)
		local ctx = play.kernel.ctx
		net:manage("qa", { key = "fill", value = true })
		play:run(3)
		local full = 0
		for index = 1, 8 do
			for _ in ctx.sessions:get(100 + index).profile.slots do
				full += 1
			end
		end
		t.eq(full, 96, "machines at work")
		net:manage("qa", { key = "event", value = "boss" })
		t.ok(play:until_(function()
			return state.events.boss ~= nil
		end, 120), "the raid began")
		play:run(3)
		local workspace = play.engine:service("Workspace")
		local function part(item)
			return item:IsA("BasePart")
		end
		local map, mine = count(workspace:FindFirstChild("STF"), part), count(app.worldFolder, part)
		local all = count(workspace, function()
			return true
		end)
		local gui = count(play.engine.localPlayer:FindFirstChild("PlayerGui"), function()
			return true
		end)
		print(string.format("        map parts %d, local parts %d, workspace instances %d, interface instances %d", map, mine, all, gui))
		t.ok(map + mine < 12_000, "parts: " .. map + mine)
		t.ok(gui < 4_000, "interface instances: " .. gui)
		local _ = me
	end)
	local _ = Vector2
	local _ = Vector3
end
