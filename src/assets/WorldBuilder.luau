--!strict
-- Builds the whole map from WorldLayout under Workspace.STF. Running it again replaces only that folder's own
-- contents, never anything else in the place, so a second start still leaves eight plots and one altar.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local WorldLayout = require(Shared.WorldLayout)
local Factory = require(script.Parent.ProceduralFactory)
local Models = require(script.Parent.Models)
local Palette = require(script.Parent.Palette)

local W = Config.World
local WorldBuilder = {}

WorldBuilder.Name = "STF"
WorldBuilder.Version = 1

local function folder(name: string, parent: Instance): Folder
	local made = Instance.new("Folder")
	made.Name = name
	made.Parent = parent
	return made
end

local function slab(name: string, parent: Instance, size: Vector3, cf: CFrame, color: Color3, solid: boolean, shape: Enum.PartType?, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = solid
	part.CanTouch = false
	part.CanQuery = solid
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = material or Enum.Material.SmoothPlastic
	if shape then
		part.Shape = shape
	end
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Parent = parent
	return part
end

local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)
-- Flat disc whose top is at the given height.
local function disc(name: string, parent: Instance, radius: number, top: number, thick: number, color: Color3, solid: boolean, material: Enum.Material?): Part
	return slab(name, parent, Vector3.new(thick, radius * 2, radius * 2), CFrame.new(0, top - thick / 2, 0) * UPRIGHT, color, solid, Enum.PartType.Cylinder, material)
end

-- Invisible point that clients attach animated models to.
local function anchor(name: string, parent: Instance, cf: CFrame, kind: string): Part
	local part = slab(name, parent, Vector3.new(1, 1, 1), cf, Palette.color("white"), false)
	part.Transparency = 1
	part:SetAttribute("Kind", kind)
	return part
end

-- Frame at a radius that looks away from the centre.
local function outward(angle: number, radius: number, y: number): CFrame
	local x, z = WorldLayout.polar(angle, radius)
	local ox, oz = WorldLayout.outward(angle)
	local at = Vector3.new(x, y, z)
	return CFrame.lookAt(at, at + Vector3.new(ox, 0, oz))
end

local function tone(model: Model, blueprint: any)
	for index, child in model:GetChildren() do
		local entry = blueprint.parts[index]
		if entry and (entry.color == "env:a" or entry.color == "env:b") then
			child:SetAttribute("Tone", string.sub(entry.color, 5))
		end
	end
end

local function buildGround(root: Folder)
	local ground = folder("Ground", root)
	disc("Floor", ground, 152, 0, 6, Palette.color("slate"):Lerp(Palette.color("mint"), 0.45), true)
	disc("Meadow", ground, 150, 0.03, 0.1, Color3.fromRGB(176, 214, 196), false)
	disc("Walk", ground, W.PlotRadius - W.PlotDepth / 2 - 2, 0.06, 0.1, Color3.fromRGB(206, 222, 214), false)
	disc("Buffer", ground, W.BufferRadius, 0.09, 0.1, Color3.fromRGB(120, 146, 160), false)
	disc("Arena", ground, W.ArenaRadius, 0.12, 0.1, Color3.fromRGB(70, 96, 118), false)
	disc("RingOuter", ground, W.RingRadius + 0.6, 0.15, 0.1, Palette.color("brass"), false)
	disc("RingFloor", ground, W.RingRadius, 0.18, 0.1, Color3.fromRGB(52, 74, 96), false)
	disc("HoldEdge", ground, Config.Capture.HoldRadius + 0.3, 0.2, 0.1, Palette.color("cyan"), false, Enum.Material.Neon)
	disc("HoldFloor", ground, Config.Capture.HoldRadius, 0.22, 0.1, Color3.fromRGB(40, 60, 82), false)
	disc("Sea", ground, 900, -7, 2, Color3.fromRGB(88, 176, 190), false)
	-- Ring of low walls so nobody walks into the sea
	local walls = folder("Bounds", root)
	for index = 1, 24 do
		local cf = outward(math.rad(index * 15), 150.5, 15)
		local wall = slab("Wall", walls, Vector3.new(40, 42, 2), cf, Palette.color("white"), true)
		wall.Transparency = 1
		wall.CanQuery = false
		slab("Rail", walls, Vector3.new(39.6, 0.5, 0.5), cf * CFrame.new(0, -12.4, 0), Palette.color("orange"), false)
	end
end

local function buildAltar(root: Folder)
	local altar = folder("Altar", root)
	disc("Base", altar, W.AltarRadius, W.AltarHeight, W.AltarHeight + 0.5, Palette.color("porcelain"), true)
	disc("Trim", altar, W.AltarRadius + 0.25, W.AltarHeight - 0.18, 0.3, Palette.color("orange"), false)
	disc("Glow", altar, 1.4, W.AltarHeight + 0.04, 0.1, Palette.color("cyan"), false, Enum.Material.Neon)
	for pad = 1, 4 do
		local x, z = WorldLayout.pad(pad)
		local at = Vector3.new(x, W.AltarHeight, z)
		local part = anchor("Pad" .. pad, altar, CFrame.lookAt(at, at + Vector3.new(x, 0, z)), "Lever01")
		part:SetAttribute("Pad", pad)
	end
	local lights = folder("Lights", altar)
	for index = 1, 10 do
		local cf = outward(math.rad((index - 1) * 36), W.RingRadius, 0.5)
		local post = slab("Light" .. index, lights, Vector3.new(1.8, 0.7, 0.9), cf, Palette.color("slate"), false)
		post:SetAttribute("Index", index)
	end
	anchor("Hub", altar, CFrame.new(0, 0, 0), "Hub01")
	anchor("Prize", altar, CFrame.new(0, 11.5, 0), "Prize")
end

local function buildCovers(root: Folder)
	local covers = folder("Covers", root)
	local blueprint = Models.landmark("Cover01")
	for index, box in WorldLayout.Covers do
		local cf = outward(box.angle, W.CoverRadius, 0)
		local solid = slab("Cover" .. index, covers, Vector3.new(W.CoverWidth, W.CoverHeight, W.CoverDepth), cf * CFrame.new(0, W.CoverHeight / 2, 0), Palette.color("porcelain"), true)
		solid.Transparency = 1
		Factory.still(blueprint, nil, cf, covers).Name = "CoverModel" .. index
	end
end

local function buildRails(root: Folder)
	local rails = folder("Rails", root)
	local blueprint = Models.landmark("Rail01")
	local length = (W.RailEnd - W.RailStart) / 10
	for seat = 1, 8 do
		local rail = folder("Rail" .. seat, rails)
		rail:SetAttribute("Seat", seat)
		local angle = WorldLayout.angle(seat)
		for segment = 1, 10 do
			-- The segment's arrow points along +Z, so it is turned to face outward.
			local cf = outward(angle, W.RailStart + length * (segment - 0.5), 0.2) * CFrame.Angles(0, math.pi, 0)
			local piece = Factory.still(blueprint, { seat = Palette.Seats[seat].color }, cf, rail)
			piece.Name = "Segment" .. segment
			piece:SetAttribute("Segment", segment)
		end
	end
end

local function buildNodes(root: Folder)
	local nodes = folder("Nodes", root)
	for index = 1, 3 do
		local x, z = WorldLayout.node(index, 0)
		local part = anchor("Node" .. index, nodes, CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(0, 0, 0)), "Node" .. index)
		part:SetAttribute("Node", index)
	end
end

local function buildPlots(root: Folder)
	local plots = folder("Plots", root)
	local shed, desk, kiosk = Models.landmark("Shed01"), Models.landmark("Desk01"), Models.landmark("Kiosk01")
	for seat = 1, 8 do
		local style = Palette.Seats[seat]
		local plot = Instance.new("Model")
		plot.Name = "Plot" .. seat
		plot:SetAttribute("Seat", seat)
		plot:SetAttribute("Shape", style.shape)
		plot.Parent = plots
		-- Local axes: +right along the plot, -Z outward from the centre.
		local origin = outward(WorldLayout.angle(seat), W.PlotRadius, 0)
		local function at(right: number, out: number, y: number): CFrame
			return origin * CFrame.new(right, y, -out)
		end
		local floor = slab("Floor", plot, Vector3.new(W.PlotWidth, 0.3, W.PlotDepth), at(0, 0, 0.1), Palette.color("porcelain"), true)
		floor:SetAttribute("Tone", "a")
		slab("Lane", plot, Vector3.new(W.PlotWidth - 4, 0.1, 7), at(0, -19, 0.24), Palette.color("slate"), false)
		for _, side in { -1, 1 } do
			slab("Border", plot, Vector3.new(0.8, 0.6, W.PlotDepth), at(side * (W.PlotWidth / 2 - 0.4), 0, 0.4), style.color, false):SetAttribute("SeatColor", true)
			slab("Front", plot, Vector3.new(W.PlotWidth / 2 - 4, 0.6, 0.8), at(side * (W.PlotWidth / 4 + 2), -W.PlotDepth / 2 + 0.4, 0.4), style.color, false):SetAttribute("SeatColor", true)
		end
		for slot = 1, 12 do
			local right, out = WorldLayout.slotOffset(slot)
			local pad = slab("Slot" .. slot, plot, Vector3.new(0.12, 6.4, 6.4), at(right, out, 0.28) * UPRIGHT, Color3.fromRGB(196, 212, 206), false, Enum.PartType.Cylinder)
			pad:SetAttribute("Slot", slot)
		end
		for rock = 1, W.MineralCount do
			local x, z = WorldLayout.minePosition(seat, rock)
			anchor("Mine" .. rock, plot, CFrame.new(x, 0.25, z) * origin.Rotation, "Rock01"):SetAttribute("Rock", rock)
		end
		local px, pz = WorldLayout.practiceLever(seat)
		anchor("Practice", plot, CFrame.new(px, 0.25, pz) * origin.Rotation * CFrame.Angles(0, math.pi, 0), "Practice01")
		anchor("Dock", plot, at(0, -19, 0.25) * CFrame.Angles(0, math.pi, 0), "Dock01")
		anchor("Seller", plot, at(13, -19, 0.25) * CFrame.Angles(0, math.pi, 0), "Seller")
		anchor("Sign", plot, at(22, -20.5, 0) * CFrame.Angles(0, math.pi, 0), "Sign")
		anchor("Statue", plot, at(-27, -12, 0.25) * CFrame.Angles(0, math.pi, 0), "Statue01")
		anchor("Trophy", plot, at(-27, 0, 0.25) * CFrame.Angles(0, math.pi, 0), "Trophy")
		anchor("Sky", plot, at(0, 8, 27) * CFrame.Angles(0, math.pi, 0), "Sky")
		local shedFrame = at(0, 20.3, 0.2) * CFrame.Angles(0, math.pi, 0)
		local shedModel = Factory.still(shed, nil, shedFrame, plot)
		shedModel.Name = "Shed"
		tone(shedModel, shed)
		local block = slab("ShedBlock", plot, Vector3.new(30.6, 10, 5.4), shedFrame * CFrame.new(0, 5, 0), Palette.color("porcelain"), true)
		block.Transparency = 1
		anchor("Stage", plot, shedFrame, "Stage")
		Factory.still(desk, nil, at(-22, 19, 0.2) * CFrame.Angles(0, math.pi, 0), plot).Name = "Desk"
		Factory.still(kiosk, nil, at(22, 19, 0.2) * CFrame.Angles(0, math.pi, 0), plot).Name = "Kiosk"
	end
end

-- Islands, lighthouses and moored boxes between the plots give the harbour a horizon.
local function buildHarbor(root: Folder)
	local harbor = folder("Harbor", root)
	for index = 1, 8 do
		local angle = math.rad(index * 45 - 22.5)
		local cf = outward(angle, 128, 0)
		if index % 2 == 0 then
			slab("Tower", harbor, Vector3.new(20, 7, 7), cf * CFrame.new(0, 10, 0) * UPRIGHT, Palette.color("porcelain"), true, Enum.PartType.Cylinder)
			slab("Band", harbor, Vector3.new(2.4, 7.3, 7.3), cf * CFrame.new(0, 7, 0) * UPRIGHT, Palette.color("danger"), false, Enum.PartType.Cylinder)
			slab("Band", harbor, Vector3.new(2.4, 7.3, 7.3), cf * CFrame.new(0, 14, 0) * UPRIGHT, Palette.color("danger"), false, Enum.PartType.Cylinder)
			slab("Deck", harbor, Vector3.new(1, 10, 10), cf * CFrame.new(0, 20.4, 0) * UPRIGHT, Palette.color("navy"), false, Enum.PartType.Cylinder)
			slab("Lamp", harbor, Vector3.new(5, 5, 5), cf * CFrame.new(0, 23, 0), Palette.color("brass"), false, Enum.PartType.Ball, Enum.Material.Neon)
		else
			slab("Hall", harbor, Vector3.new(9, 12, 12), cf * CFrame.new(0, 4.5, 0) * UPRIGHT, Palette.color("porcelain"), true, Enum.PartType.Cylinder)
			slab("Dome", harbor, Vector3.new(12, 12, 12), cf * CFrame.new(0, 9, 0), Palette.color("mint"), false, Enum.PartType.Ball)
			slab("Slit", harbor, Vector3.new(1.6, 9, 9), cf * CFrame.new(0, 11.4, 2.4), Palette.color("navy"), false)
			slab("Lens", harbor, Vector3.new(8, 2.2, 2.2), cf * CFrame.new(0, 14.6, 3) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, math.rad(38)), Palette.color("brass"), false, Enum.PartType.Cylinder)
		end
		local crates = cf * CFrame.new(9, 0, 4)
		slab("Crate", harbor, Vector3.new(5, 5, 5), crates * CFrame.new(0, 2.5, 0), Palette.color("orange"), true)
		slab("Crate", harbor, Vector3.new(4, 4, 4), crates * CFrame.new(-0.4, 7, 0.3) * CFrame.Angles(0, 0.4, 0), Palette.color("mint"), true)
	end
	for index = 1, 10 do
		local cf = outward(math.rad(index * 36 + 9), 230 + (index % 3) * 46, -6)
		local width = 30 + (index % 4) * 12
		slab("Island", harbor, Vector3.new(7, width, width), cf * UPRIGHT, Palette.color("sand"), false, Enum.PartType.Cylinder)
		slab("Hill", harbor, Vector3.new(9, width * 0.7, width * 0.7), cf * CFrame.new(0, 5, 0) * UPRIGHT, Palette.color("leaf"), false, Enum.PartType.Cylinder)
		slab("Crane", harbor, Vector3.new(2, 34, 2), cf * CFrame.new(0, 20, 0), Palette.color("orange"), false)
		slab("Boom", harbor, Vector3.new(2, 2, 26), cf * CFrame.new(0, 36, 6), Palette.color("orange"), false)
	end
end

-- Display spots around the arena: next prize board, odds and ranking boards.
local function buildBoards(root: Folder)
	local boards = folder("Boards", root)
	for index, name in { "Prize", "Odds", "Ranking", "Event" } do
		local angle = math.rad((index - 1) * 90 + 22.5)
		local cf = outward(angle, 50, 0)
		slab("Post", boards, Vector3.new(0.8, 9, 0.8), cf * CFrame.new(-5, 4.5, 0), Palette.color("navy"), false)
		slab("Post", boards, Vector3.new(0.8, 9, 0.8), cf * CFrame.new(5, 4.5, 0), Palette.color("navy"), false)
		-- Front faces look at the arena and the back faces look at the plots.
		local face = slab("Board" .. name, boards, Vector3.new(13, 6.5, 0.6), cf * CFrame.new(0, 10.5, 0), Palette.color("navy"), false)
		face:SetAttribute("Board", name)
		slab("Frame", boards, Vector3.new(13.8, 7.3, 0.4), cf * CFrame.new(0, 10.5, 0), Palette.color("orange"), false)
	end
end

function WorldBuilder.build(parent: Instance): Folder
	-- Only a map made here is replaced. Anything else with the same name is kept and moved out of the way.
	local old = parent:FindFirstChild(WorldBuilder.Name)
	if old and old:GetAttribute("Version") ~= nil then
		old:Destroy()
	elseif old then
		old.Name = WorldBuilder.Name .. "_Original"
	end
	local root = folder(WorldBuilder.Name, parent)
	root:SetAttribute("Version", WorldBuilder.Version)
	buildGround(root)
	buildAltar(root)
	buildCovers(root)
	buildRails(root)
	buildNodes(root)
	buildPlots(root)
	buildHarbor(root)
	buildBoards(root)
	root:SetAttribute("Ready", true)
	return root
end

return WorldBuilder
