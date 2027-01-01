-- Checks one moment of the local player's screen: button sizes, things outside the screen, missing texts, overlapping controls.
local Layout = require("./Layout")

local Audit = {}

local MIN = 48 -- interface units, spec section 15
-- Whole-screen shades are not controls.
local IGNORE = { Shade = true, Confirm = true }

local function visible(item)
	local at = item
	while at do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		end
		if at:IsA("LayerCollector") then
			return at.Enabled
		end
		at = at.Parent
	end
	return false
end

-- The part of a box that its scrolling frames and clipping parents leave visible.
local function window(engine, item)
	local box = Layout.boxOf(engine, item)
	local x1, y1, x2, y2 = box.x, box.y, box.x + box.w, box.y + box.h
	local scrolled = false
	local at = item.Parent
	while at and at:IsA("GuiObject") do
		if at:IsA("ScrollingFrame") or at.ClipsDescendants then
			scrolled = scrolled or at:IsA("ScrollingFrame")
			local other = Layout.boxOf(engine, at)
			x1, y1 = math.max(x1, other.x), math.max(y1, other.y)
			x2, y2 = math.min(x2, other.x + other.w), math.min(y2, other.y + other.h)
		end
		at = at.Parent
	end
	return { x1 = x1, y1 = y1, x2 = x2, y2 = y2 }, scrolled, box
end

local function label(item)
	if item.Name ~= "Button" and item.Name ~= "TextButton" then
		return item.Name
	end
	for _, child in item:GetDescendants() do
		if child:IsA("TextLabel") and child.Text ~= "" then
			return item.Name .. " " .. string.format("%q", child.Text)
		end
	end
	return item.Name .. " in " .. item.Parent.Name
end

function Audit.check(play, scene)
	local engine = play.engine
	local problems = {}
	local function report(text)
		table.insert(problems, scene .. ": " .. text)
	end
	local insets = engine.insets
	local size = engine.viewport
	local left, top = insets.left, insets.top
	local right, bottom = size.X - insets.right, size.Y - insets.bottom
	local open = play.app and play.app.screens and play.app.screens:isOpen()
	local controls = {}
	local seen = { buttons = 0, texts = 0 }
	for _, item in engine.localPlayer:FindFirstChild("PlayerGui"):GetDescendants() do
		if item:IsA("TextLabel") and item.Text ~= "" and visible(item) then
			seen.texts += 1
			if string.match(item.Text, "^%u%a+%.[%w_%.]+$") then
				report("text key shown: " .. item.Text)
			end
			if string.find(item.Text, "{%a+}") then
				report("unfilled value: " .. item.Text)
			end
		elseif item:IsA("GuiButton") and not IGNORE[item.Name] and visible(item) then
			seen.buttons += 1
			local shown, scrolled, box = window(engine, item)
			local width, height = box.w / box.scale, box.h / box.scale
			if width < MIN - 0.01 or height < MIN - 0.01 then
				report(string.format("%s is %.0fx%.0f", label(item), width, height))
			end
			if not scrolled then
				if box.x < left - 1 or box.y < top - 1 or box.x + box.w > right + 1 or box.y + box.h > bottom + 1 then
					report(string.format("%s leaves the screen: %.0f,%.0f to %.0f,%.0f", label(item), box.x, box.y, box.x + box.w, box.y + box.h))
				end
			end
			local layer = item:FindFirstAncestorWhichIsA("LayerCollector")
			if shown.x2 - shown.x1 > 2 and shown.y2 - shown.y1 > 2 then
				table.insert(controls, { item = item, box = shown, layer = layer.Name })
			end
		end
	end
	-- Two controls of one layer may touch, never cover each other.
	for a = 1, #controls do
		for b = a + 1, #controls do
			local one, two = controls[a], controls[b]
			if one.layer == two.layer and not (open and one.layer == "STFHud") then
				local w = math.min(one.box.x2, two.box.x2) - math.max(one.box.x1, two.box.x1)
				local h = math.min(one.box.y2, two.box.y2) - math.max(one.box.y1, two.box.y1)
				if w > 3 and h > 3 and not one.item:IsDescendantOf(two.item) and not two.item:IsDescendantOf(one.item) then
					-- A question covers the window below it on purpose.
					local dialog = one.item:FindFirstAncestor("Confirm") or two.item:FindFirstAncestor("Confirm")
					if not dialog then
						report(string.format("%s and %s overlap by %.0fx%.0f", label(one.item), label(two.item), w, h))
					end
				end
			end
		end
	end
	return problems, seen
end

-- Runs a whole visit and collects every problem once.
function Audit.visit(Play, Scenes, device, language, part)
	local all, known, scenes, buttons = {}, {}, 0, 0
	local play = Scenes[part](Play, Scenes.Devices[device], language, function(name, current)
		local problems, seen = Audit.check(current, name)
		scenes += 1
		buttons += seen.buttons
		for _, text in problems do
			local short = string.gsub(text, "^[%w_]+: ", "")
			if not known[short] then
				known[short] = true
				table.insert(all, text)
			end
		end
	end)
	for key in play:shared("Locale").Missing do
		table.insert(all, "missing text " .. key)
	end
	for _, text in play.rt.warnings do
		table.insert(all, "warning " .. text)
	end
	return all, { scenes = scenes, buttons = buttons, play = play }
end

return Audit
