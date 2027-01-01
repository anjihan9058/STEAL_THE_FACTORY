--!strict
-- Win effects. All of them stay above the fight and none change who holds the lever.

local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalogs = require(Shared.Catalogs)
local Prefs = require(script.Parent.Parent.Accessibility.Prefs)
local Ui = require(script.Parent.Parent.Ui.Ui)

local Victory = {}

local function colors(id: string): (Color3, Color3)
	local cosmetic = Catalogs.Cosmetics.get(id)
	if not cosmetic then
		return Ui.Theme.Mint, Ui.Theme.Brass
	end
	return Ui.Theme.list(cosmetic.a), Ui.Theme.list(cosmetic.b)
end

local Styles: { [string]: (any, Vector3, Color3, Color3, Color3, number) -> () } = {}

Styles.win_confetti = function(app: any, at: Vector3, a: Color3, b: Color3, seat: Color3, scale: number)
	app.fx:burst(at, { a, b, seat }, math.floor(28 * scale), 11, 1.2)
end

-- A column of water with a tail on top
Styles.win_whale = function(app: any, at: Vector3, a: Color3, b: Color3, seat: Color3, scale: number)
	for index = 1, Prefs.amount(5) do
		app.fx:spawn({ shape = Enum.PartType.Cylinder, size = Vector3.new(1, 1.4, 1.4), color = if index % 2 == 0 then a else b, material = Enum.Material.Glass, alpha = 0.35 }, 1.1 + index * 0.08, function(part: Part, u: number): CFrame?
			local height = math.sin(math.min(1, u * 1.3) * math.pi) * 14 * scale
			part.Size = Vector3.new(math.max(0.5, height), 1.6 - index * 0.2, 1.6 - index * 0.2)
			return CFrame.new(at + Vector3.new(math.cos(index * 1.3) * 0.6, height / 2, math.sin(index * 1.3) * 0.6)) * CFrame.Angles(0, 0, math.pi / 2)
		end)
	end
	for _, side in { -1, 1 } do
		app.fx:spawn({ shape = Enum.PartType.Ball, size = Vector3.new(3, 3, 3) * scale, color = a, material = Enum.Material.SmoothPlastic }, 1.3, function(part: Part, u: number): CFrame?
			part.Transparency = math.max(0, u * 3 - 2)
			local height = math.sin(math.min(1, u * 1.2) * math.pi) * 15 * scale
			return CFrame.new(at + Vector3.new(side * 2.2 * scale, height, 0))
		end)
	end
	app.fx:burst(at, { a, b, seat }, math.floor(14 * scale), 9, 1, Enum.PartType.Ball)
end

-- Three brass rockets that bloom into rings
Styles.win_brass = function(app: any, at: Vector3, a: Color3, b: Color3, seat: Color3, scale: number)
	for index = 1, 3 do
		local lean = Vector3.new((index - 2) * 4, 0, if index == 2 then 2 else -1) * scale
		app.fx:dart(at, at + lean + Vector3.new(0, 12 * scale, 0), a, 0.7, 26)
		task.delay(0.35 + index * 0.16, function()
			local top = at + lean + Vector3.new(0, 12 * scale, 0)
			app.fx:burst(top, { a, b, seat }, math.floor(14 * scale), 10, 0.9)
			app.fx:puff(top, a, 8, "sparkle")
		end)
	end
end

-- Paper stars that drift instead of flying
Styles.win_paper = function(app: any, at: Vector3, a: Color3, b: Color3, seat: Color3, scale: number)
	local tints = { a, b, seat }
	for index = 1, Prefs.amount(math.floor(22 * scale)) do
		local angle = index * 2.4
		local reach = (1 + index % 5) * 1.3 * scale
		app.fx:spawn({ size = Vector3.new(0.9, 0.12, 0.9), color = tints[index % 3 + 1], material = Enum.Material.SmoothPlastic }, 2 + index % 4 * 0.2, function(part: Part, u: number, t: number): CFrame?
			part.Transparency = math.max(0, u * 4 - 3)
			local sway = math.sin(t * 3 + index) * 0.8
			return CFrame.new(at + Vector3.new(math.cos(angle) * reach + sway, 9 * scale - u * 10 * scale, math.sin(angle) * reach)) * CFrame.Angles(t * 2, t * 3 + index, math.pi / 4)
		end)
	end
end

Styles.season_firework = function(app: any, at: Vector3, a: Color3, b: Color3, seat: Color3, scale: number)
	app.fx:ring(at, 9 * scale, a, 0.7)
	app.fx:burst(at, { a, b, seat }, math.floor(30 * scale), 13, 1.1, Enum.PartType.Ball)
	app.fx:puff(at + Vector3.new(0, 3, 0), a, 14, "sparkle")
end

Victory.Styles = Styles

-- `scale` below 1 is used at the dock, full size at the crane.
function Victory.play(app: any, id: string, at: Vector3, seat: number, scale: number)
	local style = Styles[id] or Styles.win_confetti
	if Prefs.Values.reduceOthers and seat ~= app.state.seat then
		style = Styles.win_confetti
		scale *= 0.5
	end
	if (Workspace.CurrentCamera.CFrame.Position - at).Magnitude > 180 then
		return
	end
	local a, b = colors(id)
	style(app, at, a, b, Ui.seatColor(seat), scale)
end

return Victory
