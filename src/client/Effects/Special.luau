--!strict
-- Seven stage scenes for the special recipes, plus the sky show and the producer parade.
-- Each scene is built from the three ingredients and ends with the finished producer.

local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Prefabs = game:GetService("ReplicatedStorage"):WaitForChild("Prefabs")
local Catalogs = require(Shared.Catalogs)
local Config = require(Shared.Config)
local WorldLayout = require(Shared.WorldLayout)
local Factory = require(Prefabs.ProceduralFactory)
local Models = require(Prefabs.Models)
local Prefs = require(script.Parent.Parent.Accessibility.Prefs)
local Ui = require(script.Parent.Parent.Ui.Ui)

local Theme = Ui.Theme
local Special = {}

local LENGTH = 4.2 -- seconds until the result stands still

local function rigFor(id: string, space: number, ghost: number?): any
	local body = Models.body(id)
	local size = body.high - body.low
	local scale = space / math.max(size.X, size.Y, size.Z)
	local middle = (body.high + body.low) / 2
	return Factory.build(Models.scaled(body, scale, -middle * scale), { ghost = ghost }, CFrame.new(0, -400, 0))
end

local function smooth(u: number): number
	local v = math.clamp(u, 0, 1)
	return v * v * (3 - 2 * v)
end

type Path = (number, CFrame) -> CFrame -- progress 0..1 and the stage centre
type Scene = { paths: { Path }, rise: Path, extra: (any, CFrame) -> () }

local function orbit(center: CFrame, angle: number, radius: number, height: number): CFrame
	return center * CFrame.new(math.cos(angle) * radius, height, math.sin(angle) * radius) * CFrame.Angles(0, -angle, 0)
end

local function plainRise(u: number, center: CFrame): CFrame
	return center * CFrame.new(0, 2 + smooth(u) * 4, 0) * CFrame.Angles(0, (1 - smooth(u)) * 6, 0)
end

local Scenes: { [string]: Scene } = {
	-- The dragon rises from the volcano, swallows the sun and opens its wings
	X01 = {
		paths = {
			function(u, c)
				return c * CFrame.new(0, -4 + smooth(u * 1.6) * 11, 0)
			end,
			function(_u, c)
				return c * CFrame.new(0, 0, 0)
			end,
			function(u, c)
				return c * CFrame.new(0, 17 - smooth(u) * 10, -3 * (1 - smooth(u)))
			end,
		},
		rise = function(u, c)
			return c * CFrame.new(0, 7 + math.sin(u * math.pi) * 2, 0)
		end,
		extra = function(app, c)
			for step = 0, 3 do
				task.delay(1 + step * 0.6, function()
					app.fx:burst((c * CFrame.new(0, 3, 0)).Position, { Theme.Danger, Theme.Orange, Theme.Brass }, 16, 12, 1.1)
				end)
			end
		end,
	},
	-- The armour stands still, the glowing core drops into its chest
	X02 = {
		paths = {
			function(u, c)
				return c * CFrame.new(-7 * (1 - smooth(u)), 3, 0)
			end,
			function(u, c)
				return c * CFrame.new(7 * (1 - smooth(u)), 3, 0)
			end,
			function(u, c)
				return c * CFrame.new(0, 15 - smooth(u * u) * 12, 0) * CFrame.Angles(0, u * 14, 0)
			end,
		},
		rise = plainRise,
		extra = function(app, c)
			task.delay(2.2, function()
				app.fx:ring(c.Position, 8, Theme.Cyan, 0.7)
				app.fx:burst((c * CFrame.new(0, 3, 0)).Position, { Theme.Cyan, Theme.White }, 20, 9)
			end)
		end,
	},
	-- Sun and moon spiral into orbit around the dark core
	X03 = {
		paths = {
			function(_u, c)
				return c * CFrame.new(0, 6, 0)
			end,
			function(u, c)
				return orbit(c, u * 16, 9 - smooth(u) * 6, 6 + math.sin(u * 9) * 1.5)
			end,
			function(u, c)
				return orbit(c, u * 16 + math.pi, 9 - smooth(u) * 6, 6 - math.sin(u * 9) * 1.5)
			end,
		},
		rise = function(u, c)
			return c * CFrame.new(0, 6, 0) * CFrame.Angles(0, u * 5, 0.2)
		end,
		extra = function(app, c)
			for step = 0, 4 do
				task.delay(step * 0.5, function()
					app.fx:ring((c * CFrame.new(0, 5, 0)).Position, 11 - step * 1.8, if step % 2 == 0 then Theme.Violet else Theme.Brass, 0.9)
				end)
			end
		end,
	},
	-- Golden walls climb around the treasure
	X04 = {
		paths = {
			function(u, c)
				return orbit(c, math.pi / 2 + u, 4, 1.5)
			end,
			function(u, c)
				return orbit(c, math.pi * 7 / 6 + u, 4, 1.5)
			end,
			function(u, c)
				return orbit(c, math.pi * 11 / 6 + u, 4, 1.5)
			end,
		},
		rise = function(u, c)
			return c * CFrame.new(0, -3 + smooth(u) * 6, 0)
		end,
		extra = function(app, c)
			for side = 0, 7 do
				local at = c * CFrame.Angles(0, side * math.pi / 4, 0) * CFrame.new(0, 0, -6.4)
				app.fx:spawn({ size = Vector3.new(5.2, 7, 0.8), color = Theme.Brass, material = Enum.Material.Metal }, LENGTH, function(part: Part, u: number): CFrame?
					part.Transparency = math.max(0, u * 5 - 4)
					return at * CFrame.new(0, -3.6 + smooth(u * 2) * 7, 0)
				end)
			end
		end,
	},
	-- A small city lifts off and docks with the mothership
	X05 = {
		paths = {
			function(u, c)
				return c * CFrame.new(0, 14 - smooth(u) * 3, 0) * CFrame.Angles(0, u * 2, 0)
			end,
			function(u, c)
				return c * CFrame.new(-3 * (1 - u), smooth(u) * 8, 0)
			end,
			function(u, c)
				return c * CFrame.new(3 * (1 - u), smooth(u) * 8, 0)
			end,
		},
		rise = function(u, c)
			return c * CFrame.new(0, 11 - smooth(u) * 5, 0) * CFrame.Angles(0, u * 3, 0)
		end,
		extra = function(app, c)
			app.fx:spawn({ shape = Enum.PartType.Cylinder, size = Vector3.new(13, 6, 6), color = Theme.Mint, alpha = 0.7 }, 3, function(part: Part, u: number): CFrame?
				part.Transparency = 0.6 + 0.3 * math.abs(math.sin(u * 12))
				return c * CFrame.new(0, 6.5, 0) * CFrame.Angles(0, 0, math.pi / 2)
			end)
		end,
	},
	-- Cloud and wave drift together until lightning joins them
	X06 = {
		paths = {
			function(u, c)
				return c * CFrame.new(-8 + smooth(u) * 6, 8, 0)
			end,
			function(u, c)
				return c * CFrame.new(8 - smooth(u) * 6, 2 + math.sin(u * 14) * 0.8, 0)
			end,
			function(u, c)
				return c * CFrame.new(0, 12 - smooth(u) * 6, 2)
			end,
		},
		rise = plainRise,
		extra = function(app, c)
			for step = 0, 3 do
				task.delay(1.2 + step * 0.45, function()
					local top = (c * CFrame.new(-3 + step, 9, 0)).Position
					local knee = (c * CFrame.new(1 - step * 0.5, 6, 1)).Position
					local low = (c * CFrame.new(3 - step, 2, 0)).Position
					app.fx:tracer(top, knee, Theme.Brass, 0.5, 0.35)
					app.fx:tracer(knee, low, Theme.Brass, 0.5, 0.35)
				end)
			end
		end,
	},
	-- Two gates face each other while clock rings turn between them
	X07 = {
		paths = {
			function(u, c)
				return c * CFrame.new(-8 + u * 2, 5, 0) * CFrame.Angles(0, math.pi / 2, 0)
			end,
			function(u, c)
				return c * CFrame.new(8 - u * 2, 5, 0) * CFrame.Angles(0, -math.pi / 2, 0)
			end,
			function(u, c)
				return c * CFrame.new(0, 5, 0) * CFrame.Angles(u * 9, u * 12, 0)
			end,
		},
		rise = function(u, c)
			return c * CFrame.new(0, 5, 0) * CFrame.Angles(0, (1 - smooth(u)) * 10, 0)
		end,
		extra = function(app, c)
			for ring = 1, 3 do
				app.fx:spawn({ shape = Enum.PartType.Cylinder, size = Vector3.new(0.3, 5 + ring * 2.6, 5 + ring * 2.6), color = if ring == 2 then Theme.Violet else Theme.Brass, alpha = 0.55 }, LENGTH, function(part: Part, u: number, t: number): CFrame?
					part.Transparency = 0.5 + u * 0.5
					return c * CFrame.new(0, 5, 0) * CFrame.Angles(t * ring * 0.9, t * (4 - ring), 0)
				end)
			end
		end,
	},
}
Special.Scenes = Scenes
Special.Length = LENGTH

-- Plays at the front of the maker's factory. Returns false when it is too far away to be worth drawing.
function Special.craft(app: any, seat: number, recipeId: string): boolean
	local recipe = Catalogs.recipe(recipeId)
	local scene = Scenes[recipeId]
	if not recipe or not scene or seat < 1 then
		return false
	end
	local x, z = WorldLayout.plotPoint(seat, 0, -2)
	local center = CFrame.lookAt(Vector3.new(x, 1, z), Vector3.new(0, 1, 0))
	if (Workspace.CurrentCamera.CFrame.Position - center.Position).Magnitude > 190 then
		return false
	end
	local born = os.clock()
	local entries = {}
	for index, id in recipe.materials do
		local rig = rigFor(id, 5)
		local path = scene.paths[index]
		entries[index] = app.animator:add(rig, app.worldFolder, { always = true })
		local link
		link = app.state:on("worldTick", function(now: number)
			local u = (now - born) / (LENGTH * 0.72)
			if u >= 1 then
				link:Disconnect()
				app.animator:remove(entries[index])
				return
			end
			rig.origin = path(math.max(0, u), center)
		end)
	end
	scene.extra(app, center)
	task.delay(LENGTH * 0.7, function()
		local rig = rigFor(recipeId, 7)
		Factory.arrive(rig, os.clock())
		local entry = app.animator:add(rig, app.worldFolder, { always = true })
		local start = os.clock()
		app.fx:ring(center.Position, 10, Theme.Brass, 0.8)
		app.fx:burst((center * CFrame.new(0, 5, 0)).Position, { Theme.Brass, Theme.Violet, Theme.Cyan }, 30, 12, 1.2)
		app.sound:play("arrive")
		local link
		link = app.state:on("worldTick", function(now: number)
			local u = (now - start) / 2.6
			if u >= 1 then
				link:Disconnect()
				app.animator:remove(entry)
				return
			end
			rig.origin = scene.rise(u, center)
		end)
	end)
	return true
end

-- Fireworks high above the lobby, outside the view of the fight.
function Special.skyShow(app: any, seat: number, ms: number)
	local count = Prefs.amount(math.floor(ms / 500))
	local tints = { Ui.seatColor(seat), Theme.Brass, Theme.Cyan, Theme.Violet, Theme.White }
	for index = 1, count do
		task.delay(index * ms / 1_000 / (count + 1), function()
			local angle = index * 2.399
			local at = Vector3.new(math.cos(angle) * (20 + index % 4 * 12), 62 + index % 3 * 9, math.sin(angle) * (20 + index % 4 * 12))
			app.fx:dart(at - Vector3.new(0, 30, 0), at, Theme.Brass, 0.9, 60)
			task.delay(0.5, function()
				app.fx:burst(at, { tints[index % 5 + 1], tints[(index + 2) % 5 + 1] }, 26, 20, 1.6, Enum.PartType.Ball)
				app.fx:puff(at, tints[index % 5 + 1], 12, "sparkle")
			end)
		end)
	end
end

-- Three holograms walk a circle above the buffer ring.
function Special.parade(app: any, _seat: number, picks: { string }, ms: number)
	local seconds = ms / 1_000
	local born = os.clock()
	for index, id in picks do
		if Catalogs.producer(id) then
			local rig = rigFor(id, 9, 0.35)
			local entry = app.animator:add(rig, app.worldFolder, { always = true })
			local link
			link = app.state:on("worldTick", function(now: number)
				local u = (now - born) / seconds
				if u >= 1 then
					link:Disconnect()
					app.animator:remove(entry)
					return
				end
				local angle = u * math.pi * 2 - index * 0.34
				local radius = Config.World.BufferRadius + 4
				local at = Vector3.new(math.sin(angle) * radius, 12 + math.sin(now * 2 + index) * 0.8, -math.cos(angle) * radius)
				local ahead = Vector3.new(math.cos(angle), 0, math.sin(angle))
				rig.origin = CFrame.lookAt(at, at + ahead)
			end)
		end
	end
end

return Special
