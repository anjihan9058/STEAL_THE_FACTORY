--!strict
-- One factory as everyone sees it: machines in slots, belts, dock, seller, sign, statue and decorations.
-- It is rebuilt from the plot's public display and never reads private data.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Prefabs = game:GetService("ReplicatedStorage"):WaitForChild("Prefabs")
local Catalogs = require(Shared.Catalogs)
local Balance = require(Shared.Balance)
local Config = require(Shared.Config)
local WorldLayout = require(Shared.WorldLayout)
local Locale = require(Shared.Locale)
local AssetAdapters = require(Prefabs.AssetAdapters)
local Factory = require(Prefabs.ProceduralFactory)
local Models = require(Prefabs.Models)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Prefs = require(script.Parent.Parent.Accessibility.Prefs)

local Theme = Ui.Theme
local PlotView = {}
PlotView.__index = PlotView

local TURN = CFrame.Angles(0, math.pi, 0)

local function color(values: { number }): Color3
	return Color3.fromRGB(values[1], values[2], values[3])
end

function PlotView.new(app: any, root: Instance, seat: number)
	local plot = root:WaitForChild("Plots"):WaitForChild("Plot" .. seat)
	local folder = Instance.new("Folder")
	folder.Name = "PlotView" .. seat
	folder.Parent = app.worldFolder
	local cx, cz = WorldLayout.plotCenter(seat)
	local angle = WorldLayout.angle(seat)
	local ox, oz = WorldLayout.outward(angle)
	local self = setmetatable({
		app = app,
		seat = seat,
		plot = plot,
		rail = root:WaitForChild("Rails"):WaitForChild("Rail" .. seat),
		folder = folder,
		center = Vector3.new(cx, 0, cz),
		origin = CFrame.lookAt(Vector3.new(cx, 0, cz), Vector3.new(cx + ox, 0, cz + oz)),
		display = nil :: any,
		slots = {} :: { [number]: any },
		extras = {} :: { [string]: any }, -- dock, seller, stage and other single pieces
		rocks = {} :: { any },
		practice = nil :: any,
		shown = {} :: { [string]: string },
		preview = nil :: { [string]: string }?,
		sendAt = {} :: { [number]: number },
		sky = nil :: any,
		skyWatch = nil :: (() -> ())?,
		sign = nil :: any,
		coins = 0,
	}, PlotView)
	self:buildFixed()
	return self
end

function PlotView.at(self: any, right: number, out: number, y: number): CFrame
	return self.origin * CFrame.new(right, y, -out)
end

local function anchorFrame(self: any, name: string): CFrame
	local part = self.plot:WaitForChild(name) :: BasePart
	return part.CFrame
end

function PlotView.buildFixed(self: any)
	for rock = 1, Config.World.MineralCount do
		local rig = AssetAdapters.build("landmark", "Rock01", nil, anchorFrame(self, "Mine" .. rock) * TURN)
		self.rocks[rock] = { entry = self.app.animator:add(rig, self.folder), rig = rig, emptyUntil = 0 }
	end
	local practice = AssetAdapters.build("landmark", "Practice01", nil, anchorFrame(self, "Practice"))
	self.practice = practice
	self.app.animator:add(practice, self.folder)
	self:buildSign()
end

-- Sign ------------------------------------------------------------------------------------------------

function PlotView.buildSign(self: any)
	local frame = anchorFrame(self, "Sign")
	local function slab(size: Vector3, cf: CFrame, tint: Color3): Part
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Size = size
		part.CFrame = cf
		part.Color = tint
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = self.folder
		return part
	end
	slab(Vector3.new(0.5, 5, 0.5), frame * CFrame.new(-3.6, 2.5, 0), Theme.Ink)
	slab(Vector3.new(0.5, 5, 0.5), frame * CFrame.new(3.6, 2.5, 0), Theme.Ink)
	local edge = slab(Vector3.new(9.6, 4.6, 0.35), frame * CFrame.new(0, 6.2, 0.06), Ui.seatColor(self.seat))
	local board = slab(Vector3.new(9, 4, 0.5), frame * CFrame.new(0, 6.2, 0), Theme.Paper)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sign"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.3
	gui.MaxDistance = 130
	gui.Parent = board
	local back = Ui.panel(gui, UDim2.fromScale(1, 1), nil, Theme.Paper, 0, 0)
	local sign = {
		board = board,
		edge = edge,
		back = back,
		badge = Ui.badge(back, self.seat, 92, UDim2.fromOffset(12, 34)),
		name = Ui.text(back, "", UDim2.fromOffset(236, 50), UDim2.fromOffset(114, 12), { px = 38, color = Theme.Ink, bold = true }),
		line = Ui.text(back, "", UDim2.fromOffset(236, 30), UDim2.fromOffset(114, 66), { px = 24, color = Theme.Ink }),
		title = Ui.text(back, "", UDim2.fromOffset(236, 28), UDim2.fromOffset(114, 100), { px = 22, color = Theme.OrangeDeep, bold = true }),
		marks = Ui.box(back, UDim2.fromOffset(110, 26), UDim2.fromOffset(12, 130)),
	}
	self.sign = sign
end

function PlotView.fillSign(self: any, display: any, cosmetics: { [string]: string })
	local sign = self.sign
	local plate = Catalogs.Cosmetics.get(cosmetics.plate or "plate_plain")
	local crest = Catalogs.Cosmetics.get(cosmetics.crest or "crest_none")
	local face = if plate then color(plate.a) else Theme.Paper
	local ink = if plate then color(plate.b) else Theme.Ink
	sign.board.Color = face
	sign.back.BackgroundColor3 = face
	local name = display.name
	if display.kind == "empty" then
		name = Locale.t("Sign.Empty")
	elseif display.kind == "bot" then
		name = self.app.botName(name)
	end
	Ui.setText(sign.name, name, ink)
	local line = ""
	if display.kind == "human" then
		line = Locale.t("Sign.Collection", { n = display.unique })
		if display.rebirth > 0 then
			line ..= " · " .. Locale.t("Sign.Rebirth", { n = display.rebirth })
		end
	elseif display.kind == "bot" then
		line = Locale.t("Sign.Bot")
	end
	Ui.setText(sign.line, line, ink)
	local title = Catalogs.Cosmetics.get(cosmetics.title or "")
	Ui.setText(sign.title, if title then Locale.pick(title.nameKo, title.nameEn) else "", ink)
	Ui.clear(sign.marks)
	local marks: { { glyph: string, tint: Color3 } } = {}
	if display.crown > 0 then
		for _ = 1, display.crown do
			table.insert(marks, { glyph = "crown", tint = Theme.Brass })
		end
	end
	if crest and crest.id ~= "crest_none" then
		table.insert(marks, { glyph = "sparkle", tint = color(crest.b) })
	end
	if cosmetics.badge then
		table.insert(marks, { glyph = "pin", tint = Theme.Cyan })
	end
	if cosmetics.sticker then
		table.insert(marks, { glyph = "star", tint = Theme.Violet })
	end
	for index, mark in marks do
		Ui.Glyph.draw(mark.glyph, mark.tint, { Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset((index - 1) * 22, 2), Parent = sign.marks })
	end
end

-- Single pieces -------------------------------------------------------------------------------------------

local function setExtra(self: any, key: string, want: string?, build: (string) -> Factory.Rig, reach: number?)
	if self.shown[key] == (want or "") then
		return
	end
	self.shown[key] = want or ""
	self.app.animator:remove(self.extras[key])
	self.extras[key] = nil
	if want then
		self.extras[key] = self.app.animator:add(build(want), self.folder, { reach = reach })
	end
end

local function decorate(self: any, id: string, frame: CFrame): Factory.Rig
	local cosmetic = Catalogs.Cosmetics.get(id)
	return AssetAdapters.build("decor", id, {
		seat = Ui.seatColor(self.seat),
		a = if cosmetic then color(cosmetic.a) else nil,
		b = if cosmetic then color(cosmetic.b) else nil,
	}, frame)
end

local function paintRail(self: any, id: string)
	if self.shown.rail == id then
		return
	end
	self.shown.rail = id
	local cosmetic = Catalogs.Cosmetics.get(id)
	if not cosmetic then
		return
	end
	local blueprint = Models.landmark("Rail01")
	for index = 1, 10 do
		local segment = self.rail:FindFirstChild("Segment" .. index)
		if segment then
			for order, part in segment:GetChildren() do
				local entry = blueprint.parts[order]
				if entry and part:IsA("BasePart") then
					if entry.color == "cyan" then
						part.Color = color(cosmetic.a)
					elseif entry.color == "brass" then
						part.Color = color(cosmetic.b)
					elseif entry.color == "porcelain" and id == "rail_pixel" then
						part.Color = if index % 2 == 0 then color(cosmetic.a) else color(cosmetic.b)
					elseif entry.color == "porcelain" then
						part.Color = Ui.seatColor(self.seat):Lerp(Theme.Paper, 0.35)
					end
				end
			end
		end
	end
end

local ROUGH: { [string]: Enum.Material } = {
	env_desert = Enum.Material.Sand,
	env_glacier = Enum.Material.Ice,
	env_jungle = Enum.Material.Grass,
	env_brass = Enum.Material.Metal,
	env_moonbase = Enum.Material.Concrete,
	env_sakura = Enum.Material.WoodPlanks,
	env_deepsea = Enum.Material.Glacier,
	env_candy = Enum.Material.SmoothPlastic,
	env_observatory = Enum.Material.Slate,
}

local function paintPlot(self: any, id: string)
	if self.shown.env == id then
		return
	end
	self.shown.env = id
	local cosmetic = Catalogs.Cosmetics.get(id)
	if not cosmetic then
		return
	end
	local a, b = color(cosmetic.a), color(cosmetic.b)
	for _, part in self.plot:GetDescendants() do
		local tone = part:GetAttribute("Tone")
		if tone and part:IsA("BasePart") then
			part.Color = if tone == "a" then a else b
			if part.Name == "Floor" then
				part.Material = ROUGH[id] or Enum.Material.SmoothPlastic
			end
		end
	end
end

local function decorateRail(self: any, id: string)
	if self.shown.railDecor == id then
		return
	end
	self.shown.railDecor = id
	for index = 1, 8 do
		local key = "railDecor" .. index
		self.app.animator:remove(self.extras[key])
		self.extras[key] = nil
	end
	if id == "railDecor_none" then
		return
	end
	local angle = WorldLayout.angle(self.seat)
	local ox, oz = WorldLayout.outward(angle)
	for index = 1, 8 do
		local side = if index % 2 == 0 then 1 else -1
		-- Only outside the arena, so decorations never hide a fight.
		local radius = 56 + math.floor((index - 1) / 2) * 10
		local x, z = WorldLayout.polar(angle, radius)
		local frame = CFrame.lookAt(Vector3.new(x, 0.1, z), Vector3.new(x + ox, 0.1, z + oz)) * CFrame.new(side * 7.6, 0, 0)
		self.extras["railDecor" .. index] = self.app.animator:add(decorate(self, id, frame), self.folder)
	end
end

-- Slots ------------------------------------------------------------------------------------------------------

local function slotFrame(self: any, slot: number): CFrame
	local right, out = WorldLayout.slotOffset(slot)
	return self:at(right, out, 0.32) * TURN
end

local function clearSlot(self: any, slot: number)
	local held = self.slots[slot]
	if held then
		self.app.animator:remove(held.entry)
		for _, extra in held.stars do
			self.app.animator:remove(extra)
		end
		self.slots[slot] = nil
	end
end

local function fillSlot(self: any, slot: number, item: any, arriving: boolean)
	clearSlot(self, slot)
	local frame = slotFrame(self, slot)
	local rig = AssetAdapters.build("producer", item.c, { mutation = if item.m ~= "normal" then item.m else nil, seat = Ui.seatColor(self.seat) }, frame)
	local stars: { any } = {}
	local held = { item = item, rig = rig, entry = self.app.animator:add(rig, self.folder), stars = stars }
	for star = 2, item.s do
		local entry = self.app.animator:add(AssetAdapters.build("decor", "star_" .. star, nil, frame), self.folder)
		table.insert(stars, entry)
	end
	if arriving then
		Factory.arrive(rig, os.clock())
		self.app.fx:ring(frame.Position, 4, Ui.seatColor(self.seat), 0.5)
		self.app.sound:play("arrive", if self.app.state.seat == self.seat then 1 else 0.3)
	end
	self.slots[slot] = held
	self.sendAt[slot] = os.clock() + 1 + (slot * 0.37) % 2
end

-- One full-size body above the factory stands for everything too big for a slot.
local function paintSky(self: any)
	local best, bestRate
	for _, held in self.slots do
		if Models.Large[held.item.c] then
			local rate = Balance.itemRateMilli(held.item.c, held.item.s, held.item.m)
			if not bestRate or rate > bestRate then
				best, bestRate = held.item, rate
			end
		end
	end
	local key = if best then best.c .. best.m else ""
	if self.shown.sky == key then
		return
	end
	self.shown.sky = key
	self.app.animator:remove(self.sky)
	self.sky = nil
	local stopWatch = self.skyWatch :: (() -> ())?
	if stopWatch then
		stopWatch()
		self.skyWatch = nil
	end
	if best then
		local frame = anchorFrame(self, "Sky") * CFrame.new(0, 10, 0)
		local rig = AssetAdapters.build("body", best.c, { mutation = if best.m ~= "normal" then best.m else nil }, frame)
		self.sky = self.app.animator:add(rig, self.folder, { reach = 40 })
		local size = rig.blueprint.high - rig.blueprint.low
		self.skyWatch = self.app.camera:watch((frame * CFrame.new(0, (rig.blueprint.high.Y + rig.blueprint.low.Y) / 2, 0)).Position, size.Magnitude / 2, function(amount: number)
			Factory.fade(rig, amount)
		end)
	end
end

local function padColor(self: any, slot: number, count: number): Color3
	if slot > count then
		return Theme.Slate
	end
	return Ui.seatColor(self.seat):Lerp(Theme.Paper, 0.6)
end

function PlotView.set(self: any, display: any)
	local before = self.display
	self.display = display
	local sameOwner = before ~= nil and before.generation == display.generation
	for slot = 1, Config.Economy.MaxSlots do
		local item = display.slots[tostring(slot)]
		local held = self.slots[slot]
		local same = held and item and held.item.c == item.c and held.item.s == item.s and held.item.m == item.m
		if not item then
			clearSlot(self, slot)
		elseif not same then
			self.app.queue(function()
				if self.display == display then
					fillSlot(self, slot, item, sameOwner)
					paintSky(self)
				end
			end)
		end
		local pad = self.plot:FindFirstChild("Slot" .. slot)
		if pad and pad:IsA("BasePart") then
			pad.Color = padColor(self, slot, display.slotCount)
		end
	end
	paintSky(self)
	self:dress()
end

-- Applies the chosen looks, or the ones being previewed on this screen only.
function PlotView.dress(self: any)
	local display = self.display
	if not display then
		return
	end
	local looks = table.clone(display.cosmetics)
	for slot, id in self.preview or {} do
		looks[slot] = id
	end
	-- "Reduce other players' effects" keeps their colours and signs but drops moving extras.
	local plain = Prefs.Values.reduceOthers and self.seat ~= self.app.state.seat
	paintRail(self, looks.rail or "rail_classic")
	paintPlot(self, looks.env or "env_harbor")
	decorateRail(self, if plain then "railDecor_none" else looks.railDecor or "railDecor_none")
	setExtra(self, "dock", looks.dock or "dock_classic", function(id: string): Factory.Rig
		return decorate(self, id, anchorFrame(self, "Dock"))
	end)
	setExtra(self, "seller", looks.seller or "seller_classic", function(id: string): Factory.Rig
		return decorate(self, id, anchorFrame(self, "Seller"))
	end)
	setExtra(self, "stage", looks.stage or "stage_1", function(id: string): Factory.Rig
		return decorate(self, id, anchorFrame(self, "Stage"))
	end, 30)
	setExtra(self, "observatory", if looks.env == "env_observatory" then "env_observatory" else nil, function(id: string): Factory.Rig
		return decorate(self, id, anchorFrame(self, "Stage"))
	end, 30)
	setExtra(self, "trophy", if plain then nil else looks.trophy, function(id: string): Factory.Rig
		return decorate(self, id, anchorFrame(self, "Trophy"))
	end)
	for side = 1, 2 do
		setExtra(self, "light" .. side, if plain then nil else looks.light, function(id: string): Factory.Rig
			return decorate(self, id, self:at(if side == 1 then -30.5 else 30.5, -21, 0.2))
		end)
	end
	local statue = Catalogs.Cosmetics.get(looks.statue or "")
	setExtra(self, "statue", if statue then statue.id else nil, function(): Factory.Rig
		-- Ten steps grow from half size to a little over full size.
		local scale = 0.55 + (statue and statue.step or 1) * 0.07
		local blueprint = Models.scaled(Models.landmark("Statue01"), scale, Vector3.zero)
		return Factory.build(blueprint, nil, anchorFrame(self, "Statue"))
	end)
	self:fillSign(display, looks)
end

-- Shows a look for a few seconds without telling anyone.
function PlotView.previewLook(self: any, looks: { [string]: string }, seconds: number)
	self.preview = looks
	self:dress()
	local token = looks
	task.delay(seconds, function()
		if self.preview == token then
			self.preview = nil
			self:dress()
		end
	end)
end

-- Running --------------------------------------------------------------------------------------------------------

function PlotView.emptyRock(self: any, rock: number, seconds: number)
	local held = self.rocks[rock]
	if held then
		held.emptyUntil = os.clock() + seconds
		Factory.fade(held.rig, 0.85)
		task.delay(seconds, function()
			if os.clock() >= held.emptyUntil - 0.1 then
				Factory.fade(held.rig, 0)
				Factory.arrive(held.rig, os.clock())
			end
		end)
	end
end

-- Products leave each machine at a steady pace. Far factories skip this completely.
function PlotView.step(self: any, now: number, eye: Vector3)
	local distance = (self.center - eye).Magnitude
	if distance > Config.Client.LodFar or self.app.state.readOnly then
		return
	end
	local gap = if distance < Config.Client.LodNear then 2.6 else 5.5
	if Prefs.lowFx() then
		gap *= 2.5
	end
	local mine = self.seat == self.app.state.seat
	for slot, held in self.slots do
		if now >= (self.sendAt[slot] or 0) then
			self.sendAt[slot] = now + gap * (0.85 + (slot * 0.13) % 0.3)
			local right, out = WorldLayout.slotOffset(slot)
			local from = self:at(right, out - 2.4, 1.6).Position
			local via = self:at(right, -17.2, 0.9).Position
			local to = self:at(13, -18, 1.4).Position
			Factory.produce(held.rig, now, 0.55)
			local item = held.item
			self.app.products:send(item.c, from, via, to, 2.4, function(at: Vector3)
				local seller = self.extras.seller
				if seller then
					Factory.produce(seller.rig, os.clock(), 0.3)
				end
				if mine then
					self.coins += 1
					if self.coins % 3 == 0 then
						self.app.fx:popup(at + Vector3.new(0, 3.4, 0), "+" .. self.app.short(math.floor(self.app.state:rateOf({ catalogId = item.c, stars = item.s, mutation = item.m }) / 1_000)), Theme.Brass)
					end
					self.app.sound:play("coin", 0.35)
				end
			end)
		end
	end
end

-- Where the delivered prize lands.
function PlotView.dockPoint(self: any): Vector3
	return anchorFrame(self, "Dock").Position + Vector3.new(0, 1, 0)
end

function PlotView.playDock(self: any)
	local dock = self.extras.dock
	if dock then
		Factory.produce(dock.rig, os.clock(), 0.8)
	end
end

return PlotView
