-- Computes AbsolutePosition and AbsoluteSize the way Roblox does, for the layout objects this game uses.
local roblox = require("@lune/roblox")
local Vector2, Vector3, Enum = roblox.Vector2, roblox.Vector3, roblox.Enum

local Layout = {}

local function isA(object, name)
	return rawget(object, "_class").supers[name] == true
end
local function find(object, class)
	for _, child in rawget(object, "_children") do
		if rawget(child, "_class").name == class then
			return child
		end
	end
	return nil
end

-- Depth, then screen point, for the current camera.
function Layout.project(engine, camera, point)
	local size = engine.viewport
	local at = camera.CFrame:PointToObjectSpace(point)
	local depth = -at.Z
	local tangent = math.tan(math.rad(camera.FieldOfView) / 2)
	local x = size.X / 2 + at.X / (math.max(depth, 1e-3) * tangent) * size.Y / 2
	local y = size.Y / 2 - at.Y / (math.max(depth, 1e-3) * tangent) * size.Y / 2
	return Vector3.new(x, y, depth), depth > 0 and x >= 0 and y >= 0 and x <= size.X and y <= size.Y
end

local place

local function children(object)
	local list = {}
	for index, child in rawget(object, "_children") do
		if isA(child, "GuiObject") then
			table.insert(list, { child, index })
		end
	end
	return list
end

-- Box of one object from its parent's content area.
local function measure(object, width, height, scale)
	local own = find(object, "UIScale")
	local factor = if own then own.Scale else 1
	local size = object.Size
	return (width * size.X.Scale + size.X.Offset * scale) * factor, (height * size.Y.Scale + size.Y.Offset * scale) * factor, scale * factor
end

local function arrange(object, x, y, width, height, scale, stamp)
	local pad = find(object, "UIPadding")
	if pad then
		local left = pad.PaddingLeft.Offset * scale + pad.PaddingLeft.Scale * width
		local right = pad.PaddingRight.Offset * scale + pad.PaddingRight.Scale * width
		local top = pad.PaddingTop.Offset * scale + pad.PaddingTop.Scale * height
		local bottom = pad.PaddingBottom.Offset * scale + pad.PaddingBottom.Scale * height
		x, y, width, height = x + left, y + top, width - left - right, height - top - bottom
	end
	for _, class in { "UIGridLayout", "UITableLayout", "UIPageLayout", "UIAspectRatioConstraint", "UISizeConstraint", "UIFlexItem" } do
		if find(object, class) then
			error("the layout check does not know " .. class)
		end
	end
	local list = find(object, "UIListLayout")
	local endX, endY = x, y
	if list then
		local items = {}
		for _, entry in children(object) do
			if entry[1].Visible then
				table.insert(items, entry)
			end
		end
		table.sort(items, function(a, b)
			if a[1].LayoutOrder ~= b[1].LayoutOrder then
				return a[1].LayoutOrder < b[1].LayoutOrder
			end
			return a[2] < b[2]
		end)
		local sideways = list.FillDirection == Enum.FillDirection.Horizontal
		local gap = list.Padding.Offset * scale + list.Padding.Scale * (if sideways then width else height)
		local sizes, total = {}, 0
		for index, entry in items do
			local w, h, s = measure(entry[1], width, height, scale)
			sizes[index] = { w, h, s }
			total += (if sideways then w else h) + (if index > 1 then gap else 0)
		end
		local at = 0
		if sideways then
			at = if list.HorizontalAlignment == Enum.HorizontalAlignment.Center then (width - total) / 2 elseif list.HorizontalAlignment == Enum.HorizontalAlignment.Right then width - total else 0
		else
			at = if list.VerticalAlignment == Enum.VerticalAlignment.Center then (height - total) / 2 elseif list.VerticalAlignment == Enum.VerticalAlignment.Bottom then height - total else 0
		end
		for index, entry in items do
			local w, h, s = sizes[index][1], sizes[index][2], sizes[index][3]
			local cx, cy
			if sideways then
				cx = at
				cy = if list.VerticalAlignment == Enum.VerticalAlignment.Center then (height - h) / 2 elseif list.VerticalAlignment == Enum.VerticalAlignment.Bottom then height - h else 0
				at += w + gap
			else
				cy = at
				cx = if list.HorizontalAlignment == Enum.HorizontalAlignment.Center then (width - w) / 2 elseif list.HorizontalAlignment == Enum.HorizontalAlignment.Right then width - w else 0
				at += h + gap
			end
			place(entry[1], x + cx, y + cy, w, h, s, stamp)
			endX, endY = math.max(endX, x + cx + w), math.max(endY, y + cy + h)
		end
		local length = total
		rawset(list, "_box", { stamp = stamp, content = if sideways then Vector2.new(length, endY - y) else Vector2.new(endX - x, length) })
		for _, entry in children(object) do
			if not entry[1].Visible then
				local w, h, s = measure(entry[1], width, height, scale)
				place(entry[1], x, y, w, h, s, stamp)
			end
		end
	else
		for _, entry in children(object) do
			local child = entry[1]
			local w, h, s = measure(child, width, height, scale)
			local position, anchor = child.Position, child.AnchorPoint
			local cx = x + width * position.X.Scale + position.X.Offset * scale - anchor.X * w
			local cy = y + height * position.Y.Scale + position.Y.Offset * scale - anchor.Y * h
			place(child, cx, cy, w, h, s, stamp)
			if child.Visible then
				endX, endY = math.max(endX, cx + w), math.max(endY, cy + h)
			end
		end
	end
	return endX, endY
end

function place(object, x, y, width, height, scale, stamp)
	local box = { stamp = stamp, x = x, y = y, w = width, h = height, scale = scale }
	rawset(object, "_box", box)
	if isA(object, "ScrollingFrame") then
		local canvas = object.CanvasSize
		local automatic = object.AutomaticCanvasSize
		local cw = math.max(width, width * canvas.X.Scale + canvas.X.Offset * scale)
		local ch = math.max(height, height * canvas.Y.Scale + canvas.Y.Offset * scale)
		local offset = object.CanvasPosition
		-- Scrolling content is laid out against the window size, then the canvas grows to hold it.
		local endX, endY = arrange(object, x - offset.X, y - offset.Y, width, height, scale, stamp)
		if automatic == Enum.AutomaticSize.Y or automatic == Enum.AutomaticSize.XY then
			ch = math.max(ch, endY - y + offset.Y)
		end
		if automatic == Enum.AutomaticSize.X or automatic == Enum.AutomaticSize.XY then
			cw = math.max(cw, endX - x + offset.X)
		end
		box.canvas = Vector2.new(cw, ch)
	else
		arrange(object, x, y, width, height, scale, stamp)
	end
end

-- Screen rectangle of a whole interface layer.
local function rootBox(engine, layer)
	local view = engine.viewport
	if isA(layer, "ScreenGui") then
		local insets = engine.insets
		if layer.ScreenInsets == Enum.ScreenInsets.None then
			return 0, 0, view.X, view.Y
		end
		return insets.left, insets.top, view.X - insets.left - insets.right, view.Y - insets.top - insets.bottom
	elseif isA(layer, "SurfaceGui") then
		local size = layer.CanvasSize
		if layer.SizingMode == Enum.SurfaceGuiSizingMode.PixelsPerStud then
			local part = layer.Adornee or layer.Parent
			local face, s = layer.Face, part.Size
			local wide = if face == Enum.NormalId.Left or face == Enum.NormalId.Right then s.Z else s.X
			local high = if face == Enum.NormalId.Top or face == Enum.NormalId.Bottom then s.Z else s.Y
			size = Vector2.new(wide, high) * layer.PixelsPerStud
		end
		return 0, 0, size.X, size.Y
	end
	local adornee = layer.Adornee or layer.Parent
	if not adornee or not isA(adornee, "BasePart") then
		return 0, 0, 0, 0
	end
	local camera = engine:service("Workspace").CurrentCamera
	local point = adornee.Position + layer.StudsOffsetWorldSpace + camera.CFrame:VectorToWorldSpace(layer.StudsOffset)
	local at = Layout.project(engine, camera, point)
	local perStud = engine.viewport.Y / (2 * math.max(at.Z, 1e-3) * math.tan(math.rad(camera.FieldOfView) / 2))
	local size = layer.Size
	local w, h = size.X.Scale * perStud + size.X.Offset, size.Y.Scale * perStud + size.Y.Offset
	local visible = at.Z > 0.5 and at.Z <= (if layer.MaxDistance > 0 then layer.MaxDistance else math.huge)
	rawset(layer, "_depth", if visible then at.Z else -1)
	return at.X - w / 2, at.Y - h / 2, w, h
end

function Layout.run(engine, layer)
	local stamp = engine.layoutVersion
	local x, y, w, h = rootBox(engine, layer)
	rawset(layer, "_box", { stamp = stamp, x = x, y = y, w = w, h = h, scale = 1 })
	arrange(layer, x, y, w, h, 1, stamp)
end

local function boxOf(engine, object)
	local layer = object
	while layer and not isA(layer, "LayerCollector") do
		layer = rawget(layer, "_parent")
	end
	if not layer then
		return nil
	end
	-- Positions only matter once the layer is part of the game.
	local top = layer
	while rawget(top, "_parent") do
		top = rawget(top, "_parent")
	end
	if rawget(top, "_class").name ~= "DataModel" then
		return nil
	end
	local box = rawget(layer, "_box")
	if not box or box.stamp ~= engine.layoutVersion then
		Layout.run(engine, layer)
	end
	return rawget(object, "_box")
end
Layout.boxOf = boxOf

function Layout.read(engine, object, key)
	local box = boxOf(engine, object)
	if not box then
		return if key == "AbsoluteRotation" then 0 else Vector2.zero
	end
	if key == "AbsoluteSize" or key == "AbsoluteWindowSize" then
		return Vector2.new(box.w, box.h)
	elseif key == "AbsolutePosition" then
		return Vector2.new(box.x, box.y)
	elseif key == "AbsoluteCanvasSize" then
		return box.canvas or Vector2.new(box.w, box.h)
	elseif key == "AbsoluteContentSize" then
		return box.content or Vector2.zero
	end
	return object.Rotation
end

-- Largest text size allowed in real pixels. Roblox has applied the cap both before and after UIScale over the years.
function Layout.textCap(engine, object)
	local box = boxOf(engine, object)
	local limit = find(object, "UITextSizeConstraint")
	local scale = if box then box.scale else 1
	if not object.TextScaled then
		return object.TextSize * scale
	end
	local cap = if limit then limit.MaxTextSize else 100
	return if engine.capFollowsScale then cap * scale else cap
end

-- A rough width model is enough for the one place that reads TextBounds; real fitting happens in the browser check.
function Layout.textBounds(engine, object)
	local box = boxOf(engine, object)
	local text = object.Text
	if not box or text == "" then
		return Vector2.zero
	end
	local size = math.min(Layout.textCap(engine, object), box.h)
	return Vector2.new(math.min(box.w, utf8.len(text) * size * 0.55), size)
end

return Layout
