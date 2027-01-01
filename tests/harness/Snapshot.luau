-- Turns the current state of a play session into plain data that a browser can draw (tools/build/screens.mjs).
local roblox = require("@lune/roblox")
local Layout = require("./Layout")
local Enum = roblox.Enum

local Snapshot = {}

local function rgb(color)
	return { math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5) }
end
local function round(value)
	return math.floor(value * 1_000 + 0.5) / 1_000
end

local function shapeOf(part)
	local mesh = part:FindFirstChildOfClass("SpecialMesh")
	if mesh and mesh.MeshType == Enum.MeshType.Sphere then
		return "ball"
	end
	if part:IsA("WedgePart") then
		return "wedge"
	end
	local shape = if part:IsA("Part") then part.Shape else Enum.PartType.Block
	return if shape == Enum.PartType.Ball then "ball" elseif shape == Enum.PartType.Cylinder then "cyl" elseif shape == Enum.PartType.Wedge then "wedge" else "box"
end

local function partData(part)
	local alpha = 1 - (1 - part.Transparency) * (1 - part.LocalTransparencyModifier)
	if alpha >= 0.99 then
		return nil
	end
	local m = { part.CFrame:GetComponents() }
	for index, value in m do
		m[index] = round(value)
	end
	local size = part.Size
	return {
		s = shapeOf(part),
		z = { round(size.X), round(size.Y), round(size.Z) },
		m = m,
		c = rgb(part.Color),
		t = string.lower(part.Material.Name),
		a = round(alpha),
		r = round(part.Reflectance),
		k = part.CastShadow or nil,
	}
end

local function partsIn(root)
	local out = {}
	for _, item in root:GetDescendants() do
		if item:IsA("BasePart") then
			local data = partData(item)
			if data then
				table.insert(out, data)
			end
		end
	end
	return out
end

local function cameraData(camera)
	local m = { camera.CFrame:GetComponents() }
	return { m = m, fov = camera.FieldOfView }
end

function Snapshot.take(play)
	local engine = play.engine
	local pictures = {}
	local function gui(object, parentBox)
		if object:IsA("GuiObject") and not object.Visible then
			return nil
		end
		local box = Layout.boxOf(engine, object)
		if not box then
			return nil
		end
		local node = { n = object.Name, x = round(box.x - parentBox.x), y = round(box.y - parentBox.y), w = round(box.w), h = round(box.h), z = object.ZIndex }
		if object.BackgroundTransparency < 1 then
			node.bg = rgb(object.BackgroundColor3)
			node.ba = round(1 - object.BackgroundTransparency)
		end
		if object.Rotation ~= 0 then
			node.rot = object.Rotation
		end
		local corner = object:FindFirstChildOfClass("UICorner")
		if corner then
			node.r = math.min(corner.CornerRadius.Offset * box.scale + corner.CornerRadius.Scale * math.min(box.w, box.h), math.min(box.w, box.h) / 2)
		end
		local stroke = object:FindFirstChildOfClass("UIStroke")
		if stroke and stroke.Enabled and stroke.Transparency < 1 then
			node.line = { c = rgb(stroke.Color), w = stroke.Thickness * box.scale, a = 1 - stroke.Transparency }
		end
		if object.ClipsDescendants then
			node.clip = true
		end
		if object:IsA("TextButton") then
			node.button = object:GetAttribute("On") ~= false
		end
		if (object:IsA("TextLabel") or object:IsA("TextButton")) and object.Text ~= "" and object.TextTransparency < 1 then
			node.text = {
				t = object.Text,
				cap = Layout.textCap(engine, object),
				scaled = object.TextScaled,
				wrap = object.TextWrapped,
				c = rgb(object.TextColor3),
				a = round(1 - object.TextTransparency),
				f = object.Font.Name,
				ax = object.TextXAlignment.Name,
				ay = object.TextYAlignment.Name,
				s = if object.TextStrokeTransparency < 1 then rgb(object.TextStrokeColor3) else nil,
				px = object:GetAttribute("Px"),
			}
		end
		if object:IsA("ViewportFrame") then
			local key = object:GetAttribute("Model") or object:GetFullName()
			if not pictures[key] and object.CurrentCamera then
				pictures[key] = { parts = partsIn(object), camera = cameraData(object.CurrentCamera), aspect = box.w / math.max(1, box.h) }
			end
			node.pic = key
			node.pa = round(1 - object.ImageTransparency)
		end
		if object:IsA("ScrollingFrame") then
			node.canvas = { object.AbsoluteCanvasSize.X, object.AbsoluteCanvasSize.Y }
			node.scroll = { object.CanvasPosition.X, object.CanvasPosition.Y }
		end
		local kids = {}
		for index, child in object:GetChildren() do
			if child:IsA("GuiObject") then
				local made = gui(child, box)
				if made then
					made.i = index
					table.insert(kids, made)
				end
			end
		end
		table.sort(kids, function(a, b)
			return if a.z ~= b.z then a.z < b.z else a.i < b.i
		end)
		if #kids > 0 then
			node.kids = kids
		end
		return node
	end

	local layers = {}
	local playerGui = engine.localPlayer:FindFirstChild("PlayerGui")
	local function layer(item)
		if not item.Enabled then
			return
		end
		Layout.run(engine, item)
		local box = rawget(item, "_box")
		local data = { name = item.Name, kind = item.ClassName, x = box.x, y = box.y, w = box.w, h = box.h, kids = {} }
		if item:IsA("ScreenGui") then
			data.order = item.DisplayOrder
		elseif item:IsA("BillboardGui") then
			data.depth = rawget(item, "_depth") or -1
			if data.depth < 0 then
				return
			end
			data.order = -1_000 - data.depth
		else
			local part = item.Adornee or item.Parent
			if not part or not part:IsA("BasePart") then
				return
			end
			local half = part.Size / 2
			local CF, V = roblox.CFrame, roblox.Vector3
			local faces = {
				Front = CF.new(0, 0, -half.Z),
				Back = CF.Angles(0, math.pi, 0) * CF.new(0, 0, -half.Z),
				Left = CF.Angles(0, math.pi / 2, 0) * CF.new(0, 0, -half.X),
				Right = CF.Angles(0, -math.pi / 2, 0) * CF.new(0, 0, -half.X),
				Top = CF.Angles(-math.pi / 2, 0, 0) * CF.new(0, 0, -half.Y) ,
				Bottom = CF.Angles(math.pi / 2, 0, 0) * CF.new(0, 0, -half.Y),
			}
			local face = item.Face.Name
			local wide = if face == "Left" or face == "Right" then half.Z else half.X
			local high = if face == "Top" or face == "Bottom" then half.Z else half.Y
			local frame = part.CFrame * faces[face]
			local camera = engine:service("Workspace").CurrentCamera
			-- Seen from outside, the left edge of a front face is +X in part space.
			local facing = (camera.CFrame.Position - frame.Position):Dot(frame.LookVector)
			if facing <= 0 or (camera.CFrame.Position - frame.Position).Magnitude > 400 then
				return
			end
			local corners = {}
			for _, c in { { 1, 1 }, { -1, 1 }, { -1, -1 }, { 1, -1 } } do
				local p = Layout.project(engine, camera, (frame * CF.new(V.new(c[1] * wide, c[2] * high, 0))).Position)
				if p.Z <= 0.1 then
					return
				end
				table.insert(corners, { round(p.X), round(p.Y) })
			end
			data.quad = corners
			data.depth = (camera.CFrame.Position - frame.Position).Magnitude
			data.order = -1_000 - data.depth
		end
		for index, child in item:GetChildren() do
			if child:IsA("GuiObject") then
				local made = gui(child, box)
				if made then
					made.i = index
					table.insert(data.kids, made)
				end
			end
		end
		table.sort(data.kids, function(a, b)
			return if a.z ~= b.z then a.z < b.z else a.i < b.i
		end)
		table.insert(layers, data)
	end
	for _, item in playerGui:GetDescendants() do
		if item:IsA("LayerCollector") then
			layer(item)
		end
	end
	for _, item in engine:service("Workspace"):GetDescendants() do
		if item:IsA("LayerCollector") then
			layer(item)
		end
	end
	table.sort(layers, function(a, b)
		return a.order < b.order
	end)
	local workspace = engine:service("Workspace")
	return {
		width = engine.viewport.X,
		height = engine.viewport.Y,
		insets = engine.insets,
		camera = cameraData(workspace.CurrentCamera),
		parts = partsIn(workspace),
		layers = layers,
		pictures = pictures,
	}
end

return Snapshot
