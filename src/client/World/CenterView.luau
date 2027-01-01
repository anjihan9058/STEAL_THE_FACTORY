--!strict
-- The crane, the prize inside it, the shared levers, the ring lights, prize delivery and the raid.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Prefabs = game:GetService("ReplicatedStorage"):WaitForChild("Prefabs")
local Config = require(Shared.Config)
local Catalogs = require(Shared.Catalogs)
local WorldLayout = require(Shared.WorldLayout)
local AssetAdapters = require(Prefabs.AssetAdapters)
local Factory = require(Prefabs.ProceduralFactory)
local Models = require(Prefabs.Models)
local Palette = require(Prefabs.Palette)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Victory = require(script.Parent.Parent.Effects.Victory)

local Theme = Ui.Theme
local CenterView = {}
CenterView.__index = CenterView

local HANG = Vector3.new(0, 15.5, 0)
local LEVER_TURN = math.rad(-55)
local RESET_SECONDS = 0.15

function CenterView.new(app: any, root: Instance)
	local altar = root:WaitForChild("Altar")
	local ground = root:WaitForChild("Ground")
	local folder = Instance.new("Folder")
	folder.Name = "CenterView"
	folder.Parent = app.worldFolder
	local self = setmetatable({
		app = app,
		folder = folder,
		root = root,
		lights = {} :: { BasePart },
		ringOuter = ground:WaitForChild("RingOuter") :: BasePart,
		holdEdge = ground:WaitForChild("HoldEdge") :: BasePart,
		levers = {} :: { any },
		leverTurn = { 0, 0, 0, 0 },
		hub = nil :: any,
		prizes = {} :: { any },
		prizeKey = "",
		craneLook = "",
		flights = {} :: { any },
		boss = nil :: any,
		example = nil :: any,
		beam = nil :: any,
		shownCells = -1,
		shownSeat = -1,
		stepAt = 0,
		nextPulse = {} :: { number },
	}, CenterView)
	for index = 1, 10 do
		self.lights[index] = altar:WaitForChild("Lights"):WaitForChild("Light" .. index) :: BasePart
	end
	for pad = 1, 4 do
		local anchor = altar:WaitForChild("Pad" .. pad) :: BasePart
		local rig = AssetAdapters.build("landmark", "Lever01", nil, anchor.CFrame)
		app.animator:add(rig, folder, { always = true })
		self.levers[pad] = rig
	end
	self:paintCrane("crane_classic")
	local state = app.state
	state:on("present:resolved", function(a: any)
		self:deliver(a)
	end)
	state:on("present:bossStart", function()
		self:bossOn()
	end)
	state:on("present:bossEnd", function(a: any)
		self:bossOff(a.won)
	end)
	state:on("present:bossBeam", function(a: any)
		self:bossBeam(a)
	end)
	state:on("present:bossCore", function(a: any)
		app.fx:ring(Vector3.new(0, 0.3, 0), 12, Theme.Brass, 0.8)
		if self.boss then
			Factory.produce(self.boss.rig, os.clock(), a.ms / 1_000)
		end
	end)
	state:on("present:captured", function(a: any)
		app.fx:ring(Vector3.new(0, 0.4, 0), Config.World.RingRadius, Ui.seatColor(a.seat), 0.45)
		Factory.produce(self.hub.rig, os.clock(), 0.5)
		app.sound:play("connect")
	end)
	state:on("present:lost", function(a: any)
		app.fx:ring(Vector3.new(0, 0.4, 0), Config.Capture.HoldRadius, Theme.Muted, 0.35)
		if a.seat == state.seat then
			app.sound:play("lost")
		end
	end)
	app.animator:onStep(function(now: number, dt: number)
		self:step(now, dt)
	end)
	return self
end

-- Crane ----------------------------------------------------------------------------------------------

-- The crane wears the last winner's crane look until the next winner.
function CenterView.paintCrane(self: any, id: string)
	if self.craneLook == id then
		return
	end
	self.craneLook = id
	self.app.animator:remove(self.hub)
	local stopWatch = self.hubWatch :: (() -> ())?
	if stopWatch then
		stopWatch()
	end
	local cosmetic = Catalogs.Cosmetics.get(id) or Catalogs.Cosmetics.get("crane_classic")
	local rig = AssetAdapters.build("landmark", "Hub01", nil, CFrame.new())
	if cosmetic and id ~= "crane_classic" then
		for index, part in rig.parts do
			local name = rig.blueprint.parts[index].color
			if name == "porcelain" then
				part.Color = Theme.list(cosmetic.a)
			elseif name == "orange" or name == "mint" then
				part.Color = Theme.list(cosmetic.b)
			end
			rig.base[index] = part.Color
		end
	end
	self.hub = self.app.animator:add(rig, self.folder, { reach = 30 })
	self.hubWatch = self.app.camera:watch(Vector3.new(0, 19, 0), 12, function(amount: number)
		Factory.fade(rig, amount)
		for _, entry in self.prizes do
			Factory.fade(entry.rig, amount * 0.7)
		end
	end)
end

-- Prize -------------------------------------------------------------------------------------------------

-- A model scaled to fit a box and centred on its own middle.
local function fitted(catalogId: string, mutation: string, space: number, at: CFrame, ghost: number?): any
	local body = Models.body(catalogId)
	local size = body.high - body.low
	local scale = math.min(if ghost then 2 else 1, space / math.max(size.X, size.Y, size.Z))
	local middle = (body.high + body.low) / 2
	return Factory.build(Models.scaled(body, scale, -middle * scale), { mutation = if mutation ~= "normal" then mutation else nil, ghost = ghost }, at)
end

local function clearPrizes(self: any)
	for _, entry in self.prizes do
		self.app.animator:remove(entry)
	end
	self.prizes = {}
end

local function prizeSpot(index: number, count: number): CFrame
	if count == 1 then
		return CFrame.new(HANG)
	end
	local angle = math.rad(360 / count * (index - 1))
	return CFrame.new(HANG + Vector3.new(math.sin(angle) * 2.4, (index - 2) * 0.5, math.cos(angle) * 2.4))
end

function CenterView.showPrizes(self: any, round: any)
	local visible = round.state == "Preview" or round.state == "Contest" or round.state == "Recovery" or round.state == "Resolve"
	local key = ""
	if visible then
		for _, prize in round.prizes do
			key ..= prize.catalogId .. prize.mutation .. ";"
		end
		key ..= round.roundId
	end
	if key == self.prizeKey then
		return
	end
	self.prizeKey = key
	clearPrizes(self)
	if not visible then
		return
	end
	local count = #round.prizes
	for index, prize in round.prizes do
		local rig = fitted(prize.catalogId, prize.mutation, if count == 1 then 7.4 else 3.9, prizeSpot(index, count))
		Factory.arrive(rig, os.clock())
		self.prizes[index] = self.app.animator:add(rig, self.folder, { reach = 30, always = true })
	end
	self.app.sound:play("travel", 0.5)
end

-- Delivery: out of the claw, down to the winner's belt, along it and onto the dock.
function CenterView.deliver(self: any, a: any)
	local round = self.app.state.round
	if not round then
		return
	end
	local seats: { number } = if a.seats and #a.seats > 0 then a.seats elseif a.seat and a.seat > 0 then { a.seat } else {}
	Factory.produce(self.hub.rig, os.clock(), 1)
	if #seats == 0 then
		self.app.fx:puff(HANG, Theme.Muted, 10, "smoke")
		return
	end
	for _, seat in seats do
		local plot = self.app.world.plots[seat]
		local looks = if plot and plot.display then plot.display.cosmetics else {}
		if seat == seats[1] then
			self:paintCrane(looks.crane or "crane_classic")
		end
		Victory.play(self.app, looks.victory or "win_confetti", HANG - Vector3.new(0, 5, 0), seat, 1)
		for index, prize in round.prizes do
			task.delay(0.9 + (index - 1) * 0.5, function()
				self:fly(prize, seat)
			end)
		end
	end
	self.app.camera:shake(0.25, 0.35)
end

function CenterView.fly(self: any, prize: any, seat: number)
	local rig = fitted(prize.catalogId, prize.mutation, 5, CFrame.new(HANG))
	local entry = self.app.animator:add(rig, self.folder, { always = true })
	table.insert(self.flights, { entry = entry, rig = rig, seat = seat, born = os.clock(), life = 3.2 })
	self.app.sound:play("travel")
end

local function flightPoint(seat: number, u: number): (Vector3, Vector3)
	local angle = WorldLayout.angle(seat)
	local function along(radius: number, y: number): Vector3
		local x, z = WorldLayout.polar(angle, radius)
		return Vector3.new(x, y, z)
	end
	local gate = along(Config.World.RailStart + 2, 4)
	local stop = along(Config.World.PlotRadius - 19, 4)
	local ox, oz = WorldLayout.outward(angle)
	local out = Vector3.new(ox, 0, oz)
	if u < 0.22 then
		local v = u / 0.22
		return HANG:Lerp(gate, v) + Vector3.new(0, 4 * 2 * v * (1 - v), 0), out
	end
	local v = (u - 0.22) / 0.78
	local eased = v * v * (3 - 2 * v)
	return gate:Lerp(stop, eased), out
end

-- First visit ------------------------------------------------------------------------------------------------

-- During the first steps a hologram of the space whale floats over the crane, labelled as an example.
function CenterView.showExample(self: any, on: boolean)
	local example = self.example
	if on == (example ~= nil) then
		return
	end
	if example then
		self.example = nil
		self.app.animator:remove(example.entry)
		example.gui:Destroy()
		return
	end
	-- In the sky of the first view, beside the round panel (above it on a tall screen) and sideways to this
	-- person's factory, so the whole whale can be read at once.
	local angle = WorldLayout.angle(self.app.state.seat or 1)
	local right = Vector3.new(-math.cos(angle), 0, -math.sin(angle))
	local stage = self.app.stage
	local at = if stage.portrait
		then Vector3.new(0, 46, 0)
		elseif stage.height < 500 then right * 80 + Vector3.new(0, 42, 0)
		else right * 52 + Vector3.new(0, 42, 0)
	local rig = fitted("F57", "normal", 26, CFrame.new(at) * CFrame.Angles(0, math.rad(90) - angle, 0), 0.35)
	local gui = Instance.new("BillboardGui")
	gui.Name = "ExampleLabel"
	gui.Size = UDim2.fromOffset(200, 24)
	gui.StudsOffsetWorldSpace = Vector3.new(0, if stage.portrait then -7 else -9, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 260
	gui.Adornee = rig.parts[1]
	gui.Parent = self.app.tagGui
	Ui.text(gui, Locale.t("Tutorial.Example"), UDim2.fromScale(1, 1), nil, { px = 16, align = "center", bold = true, stroke = true })
	self.example = { entry = self.app.animator:add(rig, self.folder, { always = true, reach = 40 }), gui = gui }
end

-- Raid ------------------------------------------------------------------------------------------------------

function CenterView.bossOn(self: any)
	if self.boss then
		return
	end
	local rig = AssetAdapters.build("landmark", "Boss01", nil, CFrame.new())
	local whale = fitted("F57", "normal", 8.6, CFrame.new(HANG))
	self.boss = {
		rig = rig,
		entry = self.app.animator:add(rig, self.folder, { always = true, reach = 60 }),
		whale = self.app.animator:add(whale, self.folder, { always = true, reach = 60 }),
		panels = 0,
	}
	Factory.arrive(rig, os.clock())
	self.boss.unwatch = self.app.camera:watch(Vector3.new(0, 18, 0), 15, function(amount: number)
		Factory.fade(rig, amount)
	end)
	self.app.sound:play("warning")
	self.app.camera:shake(0.4, 0.5)
end

function CenterView.bossOff(self: any, won: boolean?)
	local boss = self.boss
	if not boss then
		return
	end
	self.boss = nil
	self.beam = nil
	boss.unwatch()
	self.app.animator:remove(boss.entry)
	if won then
		-- The freed whale rises and swims off.
		self.app.fx:burst(HANG, { Theme.Cyan, Theme.Brass, Theme.White }, 40, 14, 1.4)
		table.insert(self.flights, { entry = boss.whale, rig = boss.whale.rig, seat = 0, born = os.clock(), life = 5 })
	else
		self.app.animator:remove(boss.whale)
		self.app.fx:puff(HANG, Theme.Slate, 24, "smoke")
	end
end

-- The floor shows where the beam starts and which way it turns before it burns.
function CenterView.bossBeam(self: any, a: any)
	local born = os.clock()
	self.beam = { angle = a.angle, direction = a.direction, from = born + a.warn / 1_000, to = born + (a.warn + a.sweep) / 1_000 }
	self.app.sound:play("warning")
	local length = Config.Boss.BeamLength
	local wide = (Config.Boss.BeamHalfWidth + Config.Movement.BodyRadius) * 2
	local sweep = math.rad(Config.Boss.BeamSweepDegrees)
	local function axis(angle: number, y: number): CFrame
		return CFrame.lookAt(Vector3.new(0, y, 0), Vector3.new(math.sin(angle), y, -math.cos(angle)))
	end
	-- Start line, then three fading guides that point to where it will turn.
	for step = 0, 3 do
		local angle = a.angle + a.direction * sweep * step / 3
		self.app.fx:spawn({ size = Vector3.new(if step == 0 then wide else 0.8, 0.14, length * 2), color = Theme.Danger, alpha = 0.45 + step * 0.12, material = Enum.Material.SmoothPlastic }, a.warn / 1_000, function(): CFrame?
			return axis(angle, 0.32)
		end)
	end
	task.delay(a.warn / 1_000, function()
		for _, layer in { { wide = wide, y = 0.9, tint = Theme.Danger, alpha = 0.35 }, { wide = 1.1, y = 1.4, tint = Theme.White, alpha = 0.05 } } do
			self.app.fx:spawn({ size = Vector3.new(layer.wide, 1, length * 2), color = layer.tint, alpha = layer.alpha }, a.sweep / 1_000, function(_part: Part, u: number): CFrame?
				return axis(a.angle + a.direction * sweep * u, layer.y)
			end)
		end
	end)
end

-- Every frame ---------------------------------------------------------------------------------------------------

local function paintLights(self: any)
	local state = self.app.state
	local round = state.round
	local seat, cells = 0, 0
	if round and (round.state == "Contest" or round.state == "Recovery" or round.state == "Resolve") then
		seat = round.owner
		if seat == 0 then
			local top = state:standings()[1]
			if top and top.charge > 0 then
				seat = top.seat
			end
		end
		if seat > 0 then
			cells = state:cells(seat)
		end
	end
	if seat ~= self.shownSeat or cells ~= self.shownCells then
		if cells > self.shownCells and seat == self.shownSeat and round and round.owner == state.seat then
			self.app.sound:play("cell")
		end
		self.shownSeat, self.shownCells = seat, cells
		for index, light in self.lights do
			local lit = index <= cells
			light.Color = if lit then Ui.seatColor(seat) else Palette.color("slate")
			light.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
	local owner = if round and round.state ~= "Resolve" then round.owner else 0
	local rim = if owner > 0 then Ui.seatColor(owner) else Palette.color("brass")
	if self.ringOuter.Color ~= rim then
		self.ringOuter.Color = rim
	end
	local open = state:contested() and (round.lock or 0) <= 0
	local edge = if owner > 0 and not open then Ui.seatColor(owner) elseif open then Theme.Cyan else Palette.color("slate")
	if self.holdEdge.Color ~= edge then
		self.holdEdge.Color = edge
	end
end

local function turnLevers(self: any, dt: number)
	local state = self.app.state
	local want = { 0, 0, 0, 0 }
	local round = state.round
	if round then
		for seat, held in round.holds do
			local spot = self.app.actors:spot(tonumber(seat) or 0)
			if spot then
				local pad = CenterView.nearestPad(spot.at)
				want[pad] = math.max(want[pad], math.clamp(held / Config.Capture.HoldMs, 0, 1))
			end
		end
	end
	local active = self.app.hold.active
	if active and active.kind == "capture" then
		want[active.index] = math.max(want[active.index], self.app.hold:progress() or 0)
	end
	for pad, rig in self.levers do
		local turn = self.leverTurn[pad]
		if want[pad] > turn then
			turn = want[pad]
		else
			turn = math.max(want[pad], turn - dt / RESET_SECONDS)
		end
		if turn ~= self.leverTurn[pad] or turn > 0 then
			self.leverTurn[pad] = turn
			Factory.bend(rig, "handle", if turn > 0 then CFrame.Angles(0, 0, LEVER_TURN * turn) else nil)
		end
	end
end

function CenterView.nearestPad(at: Vector3): number
	local pad, best = 1, math.huge
	for index = 1, 4 do
		local x, z = WorldLayout.pad(index)
		local distance = (at.X - x) ^ 2 + (at.Z - z) ^ 2
		if distance < best then
			pad, best = index, distance
		end
	end
	return pad
end

-- A light runs outward along each belt, so the direction home is always clear.
local function pulseRails(self: any, now: number)
	local state = self.app.state
	for seat = 1, 8 do
		if now >= (self.nextPulse[seat] or 0) then
			local mine = seat == state.seat
			self.nextPulse[seat] = now + (if mine then 1.6 else 4) + seat * 0.05
			local plot = self.app.world.plots[seat]
			if mine or (plot and plot.display and plot.display.kind ~= "empty") then
				local angle = WorldLayout.angle(seat)
				local ox, oz = WorldLayout.outward(angle)
				local look = Vector3.new(ox, 0, oz)
				self.app.fx:spawn({ size = Vector3.new(3.2, 0.12, 2.4), color = Ui.seatColor(seat), alpha = 0.25 }, 2.4, function(_part: Part, u: number): CFrame?
					local radius = Config.World.RailStart + (Config.World.RailEnd - Config.World.RailStart) * u
					local at = look * radius + Vector3.new(0, 0.5, 0)
					return CFrame.lookAt(at, at + look)
				end)
			end
		end
	end
end

function CenterView.step(self: any, now: number, dt: number)
	local state = self.app.state
	turnLevers(self, dt)
	for index = #self.flights, 1, -1 do
		local flight = self.flights[index]
		local u = (now - flight.born) / flight.life
		if u >= 1 then
			table.remove(self.flights, index)
			self.app.animator:remove(flight.entry)
			if flight.seat > 0 then
				local plot = self.app.world.plots[flight.seat]
				if plot then
					plot:playDock()
					local looks = if plot.display then plot.display.cosmetics else {}
					Victory.play(self.app, looks.victory or "win_confetti", plot:dockPoint(), flight.seat, 0.6)
				end
				self.app.sound:play("arrive")
			end
		elseif flight.seat > 0 then
			local at, out = flightPoint(flight.seat, u)
			flight.rig.origin = CFrame.lookAt(at, at + out)
		else
			flight.rig.origin = CFrame.new(HANG + Vector3.new(math.sin(u * 4) * 14 * u, u * 46, -u * u * 120)) * CFrame.Angles(math.rad(18), math.sin(u * 5) * 0.3, 0)
		end
	end
	if now < self.stepAt then
		return
	end
	self.stepAt = now + 0.1
	local round = state.round
	if round then
		self:showPrizes(round)
	end
	self:showExample(self.app.tutorialOpen == true and not self.boss)
	paintLights(self)
	pulseRails(self, now)
	local boss = state.events.boss
	if boss and not self.boss then
		self:bossOn()
	elseif not boss and self.boss and round and round.state ~= "Boss" then
		self:bossOff(nil)
	end
	if boss and self.boss and self.boss.panels ~= boss.panels then
		self.boss.panels = boss.panels
		for index = 1, 3 do
			Factory.bend(self.boss.rig, "panel" .. index, if index <= boss.panels then CFrame.new(0, -1.4, 0) * CFrame.Angles(0.5, 0, 0.35) else nil)
		end
		self.app.fx:burst(HANG + Vector3.new(0, 5, 0), { Theme.Paper, Theme.Danger }, 18, 12, 1)
		self.app.camera:shake(0.3, 0.3)
	end
	-- The prize sphere only shows one thing at a time: the raid hides the normal prize.
	if self.boss and self.prizeKey ~= "" and round and round.state == "Boss" then
		self.prizeKey = ""
		clearPrizes(self)
	end
end

return CenterView
