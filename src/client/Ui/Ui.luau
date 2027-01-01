--!strict
-- Small building blocks shared by the HUD and every screen. All text fits its box: it shrinks, it never spills.

local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Prefabs = game:GetService("ReplicatedStorage"):WaitForChild("Prefabs")
local Catalogs = require(Shared.Catalogs)
local AssetAdapters = require(Prefabs.AssetAdapters)
local Theme = require(script.Parent.Theme)
local Glyph = require(script.Parent.Glyph)

local Ui = {}
Ui.Theme = Theme
Ui.Glyph = Glyph

-- Set by the accessibility module.
Ui.TextScale = 1
-- Extra factor for the size cap of texts on the screen; see Stage.probe.
Ui.CapFactor = 1
Ui.Motion = true
Ui.onPress = nil :: (() -> ())?

type Props = { [string]: any }

function Ui.make(class: string, props: Props, parent: Instance?): any
	local made: any = Instance.new(class)
	for key, value in props do
		made[key] = value
	end
	if parent then
		made.Parent = parent
	end
	return made
end

function Ui.corner(target: Instance, radius: number?): UICorner
	return Ui.make("UICorner", { CornerRadius = UDim.new(0, radius or Theme.Corner) }, target)
end

function Ui.stroke(target: Instance, color: Color3, thickness: number?): UIStroke
	return Ui.make("UIStroke", { Color = color, Thickness = thickness or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, target)
end

function Ui.pad(target: Instance, x: number, y: number?): UIPadding
	local vertical = y or x
	return Ui.make("UIPadding", {
		PaddingLeft = UDim.new(0, x),
		PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, vertical),
		PaddingBottom = UDim.new(0, vertical),
	}, target)
end

-- Transparent container.
function Ui.box(parent: Instance?, size: UDim2, position: UDim2?, anchor: Vector2?): Frame
	return Ui.make("Frame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = size,
		Position = position or UDim2.new(),
		AnchorPoint = anchor or Vector2.zero,
	}, parent)
end

function Ui.panel(parent: Instance?, size: UDim2, position: UDim2?, color: Color3?, transparency: number?, radius: number?): Frame
	local frame = Ui.make("Frame", {
		BackgroundColor3 = color or Theme.Ink,
		BackgroundTransparency = transparency or 0,
		BorderSizePixel = 0,
		Size = size,
		Position = position or UDim2.new(),
	}, parent)
	Ui.corner(frame, radius)
	return frame
end

function Ui.row(parent: Instance, gap: number, align: Enum.HorizontalAlignment?, vertical: Enum.VerticalAlignment?): UIListLayout
	return Ui.make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, gap),
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
		VerticalAlignment = vertical or Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, parent)
end

function Ui.column(parent: Instance, gap: number, align: Enum.HorizontalAlignment?): UIListLayout
	return Ui.make("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap),
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
		VerticalAlignment = Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, parent)
end

-- Text -----------------------------------------------------------------------------------

export type TextOptions = {
	px: number?, -- largest size
	color: Color3?,
	align: string?, -- left | center | right
	valign: string?, -- top | center | bottom
	bold: boolean?,
	body: boolean?,
	anchor: Vector2?,
	order: number?,
	stroke: boolean?,
	z: number?,
}

local ALIGN = { left = Enum.TextXAlignment.Left, center = Enum.TextXAlignment.Center, right = Enum.TextXAlignment.Right }
local VALIGN = { top = Enum.TextYAlignment.Top, center = Enum.TextYAlignment.Center, bottom = Enum.TextYAlignment.Bottom }

function Ui.limit(target: Instance, px: number)
	local factor = Ui.CapFactor
	if factor ~= 1 then
		local layer = target:FindFirstAncestorWhichIsA("LayerCollector")
		if layer and not layer:IsA("ScreenGui") then
			factor = 1 -- signs and name tags are never scaled
		end
	end
	local size = math.floor(px * Ui.TextScale * factor + 0.5)
	local constraint = target:FindFirstChildOfClass("UITextSizeConstraint")
	if not constraint then
		constraint = Ui.make("UITextSizeConstraint", { MinTextSize = 8 }, target)
	end
	(constraint :: UITextSizeConstraint).MaxTextSize = size
	target:SetAttribute("Px", px)
end

function Ui.text(parent: Instance?, text: string, size: UDim2, position: UDim2?, options: TextOptions?): TextLabel
	local o: TextOptions = options or {}
	local label = Ui.make("TextLabel", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = size,
		Position = position or UDim2.new(),
		AnchorPoint = o.anchor or Vector2.zero,
		Text = text,
		TextColor3 = o.color or Theme.Text,
		TextXAlignment = ALIGN[o.align or "left"],
		TextYAlignment = VALIGN[o.valign or "center"],
		Font = if o.bold then Theme.Bold elseif o.body then Theme.Body else Theme.Medium,
		TextScaled = true,
		TextWrapped = true,
		LayoutOrder = o.order or 0,
		ZIndex = o.z or 1,
	}, parent)
	if o.stroke then
		label.TextStrokeColor3 = Theme.Ink
		label.TextStrokeTransparency = 0.35
	end
	Ui.limit(label, o.px or 16)
	return label
end

-- Updates only when something changed, so a five-times-a-second refresh stays cheap.
function Ui.setText(label: any, text: string, color: Color3?)
	if label.Text ~= text then
		label.Text = text
	end
	if color and label.TextColor3 ~= color then
		label.TextColor3 = color
	end
end

function Ui.show(target: any, visible: boolean)
	if target.Visible ~= visible then
		target.Visible = visible
	end
end

-- Buttons --------------------------------------------------------------------------------

export type ButtonOptions = {
	style: string?,
	glyph: string?,
	px: number?,
	anchor: Vector2?,
	order: number?,
	radius: number?,
	glyphSize: number?,
	stack: boolean?, -- icon above the text
	key: string?, -- keyboard hint
	align: string?,
	onTap: (() -> ())?,
}

local LIP = 4

-- A button is one TextButton with a face, a lip and optional icon. `Face` moves down while it is pressed.
function Ui.button(parent: Instance?, text: string, size: UDim2, position: UDim2?, options: ButtonOptions?): TextButton
	local o: ButtonOptions = options or {}
	local style = Theme.Buttons[o.style or "plain"]
	local button = Ui.make("TextButton", {
		Name = "Button",
		BackgroundColor3 = style.lip,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Size = size,
		Position = position or UDim2.new(),
		AnchorPoint = o.anchor or Vector2.zero,
		LayoutOrder = o.order or 0,
		Selectable = true,
	}, parent)
	local radius = o.radius or Theme.Corner
	Ui.corner(button, radius)
	local face = Ui.make("Frame", {
		Name = "Face",
		BackgroundColor3 = style.face,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, -LIP),
	}, button)
	Ui.corner(face, radius)
	local glyphSize = o.glyphSize or 22
	local hasText = text ~= ""
	if o.glyph then
		local at, anchor
		if not hasText then
			at, anchor = UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5)
		elseif o.stack then
			at, anchor = UDim2.new(0.5, 0, 0, 7), Vector2.new(0.5, 0)
		else
			at, anchor = UDim2.new(0, 10, 0.5, 0), Vector2.new(0, 0.5)
		end
		Glyph.draw(o.glyph, style.text, { Size = UDim2.fromOffset(glyphSize, glyphSize), Position = at, AnchorPoint = anchor, Parent = face })
	end
	local label: TextLabel
	if o.stack and o.glyph then
		label = Ui.text(face, text, UDim2.new(1, -6, 1, -(glyphSize + 12)), UDim2.fromOffset(3, glyphSize + 9), { px = o.px or 13, color = style.text, align = "center", bold = true })
	else
		local left = if o.glyph then glyphSize + 15 else 8
		label = Ui.text(face, text, UDim2.new(1, -left - 8, 1, -8), UDim2.fromOffset(left, 4), { px = o.px or 16, color = style.text, align = o.align or (if o.glyph then "left" else "center"), bold = true })
	end
	label.Name = "Label"
	button:SetAttribute("Style", o.style or "plain")
	button:SetAttribute("On", true)
	local function down(pressed: boolean)
		local offset = if pressed and button:GetAttribute("On") == true then LIP - 1 else 0
		face.Position = UDim2.fromOffset(0, offset)
	end
	button.MouseButton1Down:Connect(function()
		down(true)
	end)
	button.MouseButton1Up:Connect(function()
		down(false)
	end)
	button.MouseLeave:Connect(function()
		down(false)
	end)
	if o.onTap then
		local tap = o.onTap
		button.Activated:Connect(function()
			if button:GetAttribute("On") == true then
				if Ui.onPress then
					Ui.onPress()
				end
				tap()
			end
		end)
	end
	return button
end

function Ui.restyle(button: any, styleName: string)
	local style = Theme.Buttons[styleName]
	button.BackgroundColor3 = style.lip
	local face = button:FindFirstChild("Face")
	if face then
		face.BackgroundColor3 = style.face
		local label = face:FindFirstChild("Label")
		if label then
			label.TextColor3 = style.text
		end
		local glyph = face:FindFirstChild("Glyph")
		if glyph then
			Glyph.tint(glyph, style.text)
		end
	end
end

-- Disabled buttons stay readable and keep saying why through their own text.
function Ui.enable(button: any, on: boolean, text: string?)
	if button:GetAttribute("On") ~= on then
		button:SetAttribute("On", on)
		Ui.restyle(button, if on then button:GetAttribute("Style") else "off")
	end
	if text then
		local face = button:FindFirstChild("Face")
		local label = if face then face:FindFirstChild("Label") else nil
		if label then
			Ui.setText(label, text)
		end
	end
end

function Ui.setStyle(button: any, style: string)
	if button:GetAttribute("Style") ~= style then
		button:SetAttribute("Style", style)
		if button:GetAttribute("On") == true then
			Ui.restyle(button, style)
		end
	end
end

-- Meters and badges --------------------------------------------------------------------------

function Ui.meter(parent: Instance?, size: UDim2, position: UDim2?, color: Color3, back: Color3?): (Frame, (number, Color3?) -> ())
	local frame = Ui.panel(parent, size, position, back or Theme.InkSoft, 0, 6)
	frame.ClipsDescendants = true
	local fill = Ui.make("Frame", { Name = "Fill", BackgroundColor3 = color, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1) }, frame)
	Ui.corner(fill, 6)
	local last = -1
	return frame, function(value: number, tint: Color3?)
		local clamped = math.clamp(value, 0, 1)
		if math.abs(clamped - last) > 0.002 then
			last = clamped
			fill.Size = UDim2.fromScale(clamped, 1)
		end
		if tint and fill.BackgroundColor3 ~= tint then
			fill.BackgroundColor3 = tint
		end
	end
end

local SHAPES = { "triangle", "diamond", "leaf", "star", "moon", "bolt", "heart", "flake" }
Ui.SeatShapes = SHAPES

function Ui.seatColor(seat: number): Color3
	local data = Catalogs.Seats[seat]
	return if data then Theme.list(data.color) else Theme.Muted
end

-- Colour, shape and number together, so none of them is the only signal.
function Ui.badge(parent: Instance?, seat: number, px: number, position: UDim2?, anchor: Vector2?): Frame
	local holder = Ui.panel(parent, UDim2.fromOffset(px, px), position, Ui.seatColor(seat), 0, math.floor(px / 4))
	holder.Name = "Badge"
	holder.AnchorPoint = anchor or Vector2.zero
	Glyph.draw(SHAPES[seat] or "robot", Theme.Ink, { Size = UDim2.fromScale(0.58, 0.58), Position = UDim2.fromScale(0.08, 0.08), Parent = holder })
	local number = Ui.text(holder, tostring(seat), UDim2.fromScale(0.46, 0.56), UDim2.fromScale(0.98, 1), { px = px * 0.56, color = Theme.Ink, align = "right", bold = true, anchor = Vector2.new(1, 1) })
	number.Name = "Number"
	holder:SetAttribute("Seat", seat)
	return holder
end

function Ui.setBadge(holder: any, seat: number)
	if holder:GetAttribute("Seat") == seat then
		return
	end
	holder:SetAttribute("Seat", seat)
	holder.BackgroundColor3 = Ui.seatColor(seat)
	local glyph = holder:FindFirstChild("Glyph")
	if glyph then
		Glyph.set(glyph, SHAPES[seat] or "robot", Theme.Ink)
	end
	local number = holder:FindFirstChild("Number")
	if number then
		Ui.setText(number, if seat > 0 then tostring(seat) else "")
	end
end

-- Pictures of models ----------------------------------------------------------------------------

-- Renders the actual in-game model. The picture is static, so it is drawn once and then cached by the engine.
function Ui.picture(parent: Instance?, group: string, id: string, mutation: string?, size: UDim2, position: UDim2?, turn: number?): ViewportFrame
	local view = Ui.make("ViewportFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = size,
		Position = position or UDim2.new(),
		Ambient = Color3.fromRGB(190, 200, 210),
		LightColor = Color3.fromRGB(255, 250, 240),
		LightDirection = Vector3.new(-0.6, -1, 0.7),
	}, parent)
	Ui.setPicture(view, group, id, mutation, turn)
	return view
end

function Ui.setPicture(view: any, group: string, id: string, mutation: string?, turn: number?)
	local key = group .. "/" .. id .. "/" .. (mutation or "normal")
	if view:GetAttribute("Model") == key then
		return
	end
	view:SetAttribute("Model", key)
	view:ClearAllChildren()
	local rig = AssetAdapters.build(group :: any, id, { mutation = if mutation ~= "normal" then mutation else nil })
	local blueprint = rig.blueprint
	local middle = (blueprint.low + blueprint.high) / 2
	local reach = (blueprint.high - blueprint.low).Magnitude / 2
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local angle = math.rad(turn or 28)
	local away = Vector3.new(math.sin(angle), 0.42, -math.cos(angle)).Unit
	camera.CFrame = CFrame.lookAt(middle + away * (reach / math.tan(math.rad(15)) * 0.94), middle)
	camera.Parent = view
	view.CurrentCamera = camera
	rig.model.Parent = view
end

-- Scrolling ---------------------------------------------------------------------------------------

function Ui.scroll(parent: Instance?, size: UDim2, position: UDim2?): ScrollingFrame
	return Ui.make("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = size,
		Position = position or UDim2.new(),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Theme.Mint,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
		Selectable = false,
	}, parent)
end

export type Grid = { root: ScrollingFrame, set: (self: any, count: number) -> (), refresh: (self: any) -> (), reveal: (self: any, index: number) -> (), close: (self: any) -> () }

local EDGE = 3

-- A grid that only keeps the visible cards alive. `render(card, index)` fills a card that `create()` made.
function Ui.grid(parent: Instance, size: UDim2, position: UDim2?, cell: Vector2, gap: number, create: () -> any, render: (any, number) -> ()): Grid
	local scroll = Ui.scroll(parent, size, position)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.None
	local cards: { [number]: any } = {}
	local spare: { any } = {}
	local count = 0
	local grid: any = { root = scroll }
	local function layout(force: boolean)
		-- EDGE keeps the card outlines inside the clipped area.
		local width = scroll.AbsoluteSize.X / math.max(0.01, grid.scale or 1) - 8 - EDGE * 2
		local height = scroll.AbsoluteSize.Y / math.max(0.01, grid.scale or 1)
		if width <= 0 then
			width, height = 320, 240
		end
		local columns = math.max(1, math.floor((width + gap) / (cell.X + gap)))
		local cardWidth = math.floor((width - gap * (columns - 1)) / columns)
		local rows = math.ceil(count / columns)
		scroll.CanvasSize = UDim2.fromOffset(0, rows * (cell.Y + gap) - gap + EDGE * 2)
		grid.columns = columns
		local top = math.floor(scroll.CanvasPosition.Y / (grid.scale or 1) / (cell.Y + gap))
		local first = math.max(1, top * columns + 1)
		local last = math.min(count, (top + math.ceil(height / (cell.Y + gap)) + 1) * columns)
		for index, card in cards do
			if index < first or index > last then
				card.root.Visible = false
				table.insert(spare, card)
				cards[index] = nil
			end
		end
		for index = first, last do
			local card = cards[index]
			local fresh = false
			if not card then
				card = table.remove(spare) or create()
				cards[index] = card
				fresh = true
				card.root.Parent = scroll
				card.root.Visible = true
			end
			local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
			card.root.Position = UDim2.fromOffset(EDGE + column * (cardWidth + gap), EDGE + row * (cell.Y + gap))
			card.root.Size = UDim2.fromOffset(cardWidth, cell.Y)
			if fresh or force then
				render(card, index)
			end
		end
	end
	local links = {
		scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			layout(false)
		end),
		scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			layout(false)
		end),
	}
	function grid.set(_self: any, total: number)
		count = total
		layout(true)
	end
	function grid.refresh(_self: any)
		layout(true)
	end
	-- Scrolls so that one card is in view, used when a screen opens on a chosen item.
	function grid.reveal(_self: any, index: number)
		local row = math.floor((index - 1) / math.max(1, grid.columns or 1))
		local y = math.max(0, row * (cell.Y + gap) - cell.Y / 2) * (grid.scale or 1)
		scroll.CanvasPosition = Vector2.new(0, y)
	end
	function grid.close(_self: any)
		for _, link in links do
			link:Disconnect()
		end
	end
	grid.scale = Ui.scaleOf(parent)
	return grid
end

-- UIScale factor that applies to an instance.
function Ui.scaleOf(target: Instance): number
	local factor = 1
	local at: Instance? = target
	while at do
		local scale = at:FindFirstChildOfClass("UIScale")
		if scale then
			factor *= scale.Scale
		end
		at = at.Parent
	end
	return factor
end

-- Motion --------------------------------------------------------------------------------------------

function Ui.tween(target: Instance, seconds: number, goal: Props, style: Enum.EasingStyle?)
	if not Ui.Motion then
		for key, value in goal do
			(target :: any)[key] = value
		end
		return
	end
	TweenService:Create(target, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

function Ui.clear(parent: Instance)
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

-- Moves the gamepad selection to the first usable button of a screen.
function Ui.focus(parent: Instance)
	if not GuiService.MenuIsOpen then
		for _, child in parent:GetDescendants() do
			if child:IsA("GuiButton") and child.Visible and child.Selectable then
				GuiService.SelectedObject = child
				return
			end
		end
	end
end

return Ui
