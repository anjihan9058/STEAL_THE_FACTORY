--!strict
-- What attacks look like. Direction and danger areas come first; there are no damage numbers and no blood.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Prefabs = game:GetService("ReplicatedStorage"):WaitForChild("Prefabs")
local Catalogs = require(Shared.Catalogs)
local Config = require(Shared.Config)
local AssetAdapters = require(Prefabs.AssetAdapters)
local Ui = require(script.Parent.Parent.Ui.Ui)

local Theme = Ui.Theme
local CombatView = {}
CombatView.__index = CombatView

local CHEST = Vector3.new(0, 1.9, 0)

local function tint(weapon: any): Color3
	return Theme.list(weapon.color)
end

local function flat(aim: Vector3): Vector3
	local level = Vector3.new(aim.X, 0, aim.Z)
	return if level.Magnitude > 1e-3 then level.Unit else Vector3.new(0, 0, -1)
end

type Shot = (any, any, Vector3, Vector3, number, Color3) -> ()
local Shots: { [string]: Shot } = {}

-- app, weapon, muzzle, aim, reach, colour
Shots.W00 = function(app, _weapon, from, aim, reach, color)
	app.fx:fan(from, aim, reach, 100, color)
end
Shots.W01 = function(app, _weapon, from, aim, reach, color)
	app.fx:dart(from + aim, from + aim * reach, color, 0.7, 130)
	app.fx:puff(from + aim * 1.5, Theme.White, 3, "smoke")
end
Shots.W02 = function(app, _weapon, from, aim, reach, color)
	app.fx:fan(from, aim, reach, 55, color)
	app.fx:puff(from + aim * 1.5, Theme.White, 8, "smoke")
end
Shots.W05 = function(app, _weapon, from, aim, reach, color)
	for index = 1, 3 do
		app.fx:dart(from + aim, from + aim * reach + Vector3.new(0, -1, 0), color, 0.9 - index * 0.2, 46 + index * 8, 0.6)
	end
end
Shots.W06 = function(app, _weapon, from, aim, reach, color)
	app.fx:tracer(from, from + aim * reach, color, 0.7, 0.3)
	app.fx:puff(from + aim * reach, color, 10, "sparkle")
end
Shots.W07 = function(app, _weapon, from, aim, reach, color)
	app.fx:tracer(from, from + aim * reach, color, 0.5, 0.35)
	app.fx:ring(from + aim * reach - CHEST, 3.4, color, 0.5)
end
-- Magnet lines run toward the user
Shots.W08 = function(app, _weapon, from, aim, reach, color)
	for side = -1, 1 do
		local direction = CFrame.Angles(0, math.rad(side * 15), 0):VectorToWorldSpace(aim)
		app.fx:dart(from + direction * reach, from + direction, color, 0.6, 80)
	end
end
Shots.W10 = function(app, _weapon, from, aim, reach, color)
	app.fx:tracer(from, from + aim * reach, color, 1.4, 0.18)
	app.fx:ring(from + aim * reach - CHEST, 3, color, 0.3)
end
Shots.W11 = function(app: any, _weapon: any, from: Vector3, aim: Vector3, reach: number, color: Color3)
	app.fx:tracer(from, from + aim * reach, color, 0.35, 0.3)
	app.fx:ring(from - CHEST, 3.6, color, 0.5)
	app.fx:ring(from + aim * reach - CHEST, 3.6, color, 0.5)
end
Shots.W12 = function(app, _weapon, from, aim, reach, color)
	app.fx:dart(from + aim, from + aim * reach + Vector3.new(0, 1, 0), color, 1.6, 55, 1)
end
Shots.W20 = function(app, _weapon, from, aim, reach, color)
	app.fx:fan(from, aim, reach, 80, color)
	app.fx:fan(from + Vector3.new(0, 1, 0), aim, reach * 0.8, 80, Theme.White)
	app.fx:ring(from - CHEST, 5, color, 0.35)
end

function CombatView.new(app: any)
	local self = setmetatable({ app = app, projectiles = {} :: { [number]: any } }, CombatView)
	local state = app.state
	state:on("present:shot", function(a: any)
		self:shot(a)
	end)
	state:on("present:burst", function(a: any)
		self:burst(a)
	end)
	state:on("present:warn", function(a: any)
		app.fx:warning(Vector3.new(a.x, a.y, a.z), a.radius, a.ms / 1_000, Theme.Danger)
		app.sound:play("warning", 0.6)
	end)
	state:on("present:projectile", function(a: any)
		self:launch(a)
	end)
	state:on("present:projectileEnd", function(a: any)
		self:drop(a.id)
	end)
	state:on("present:down", function(a: any)
		-- Out of the round looks like a party popper.
		app.fx:burst(Vector3.new(a.x, a.y + 2, a.z), { Ui.seatColor(a.seat), Theme.Brass, Theme.White }, 24, 10, 1)
		app.fx:puff(Vector3.new(a.x, a.y + 2, a.z), Theme.White, 12, "smoke")
		app.sound:play("impact")
	end)
	state:on("present:status", function(a: any)
		self:status(a)
	end)
	state:on("present:blocked", function(a: any)
		local spot = app.actors:spot(a.seat)
		if spot then
			app.fx:ring(spot.at, 4, Theme.Mint, 0.3)
		end
	end)
	state:on("present:recall", function(a: any)
		self:recall(a)
	end)
	state:on("present:recallDone", function(a: any)
		local spot = app.actors:spot(a.seat)
		if spot then
			app.fx:ring(spot.at, 5, Theme.Cyan, 0.5)
		end
	end)
	state:on("present:tool", function(a: any)
		local spot = app.actors:spot(a.seat)
		if spot then
			app.fx:tracer(spot.at + CHEST + spot.look, Vector3.new(0, 13, 0), Theme.Cyan, 0.4, 0.22)
		end
	end)
	state:on("present:force", function(a: any)
		if (a.x or 0) ~= 0 or (a.z or 0) ~= 0 then
			local power = math.sqrt(a.x * a.x + a.z * a.z)
			app.camera:shake(math.clamp(power / 90, 0.08, 0.5), 0.25)
			app.sound:play("impact")
		end
	end)
	app.animator:onStep(function(now: number, _dt: number, parts: { BasePart }, frames: { CFrame })
		self:step(now, parts, frames)
	end)
	return self
end

function CombatView.shot(self: any, a: any)
	local spot = self.app.actors:spot(a.seat)
	local weapon = Catalogs.weapon(a.weapon)
	if not spot or not weapon then
		return
	end
	local aim = flat(a.aim)
	local draw = Shots[a.weapon] or Shots.W01
	draw(self.app, weapon, spot.at + CHEST, aim, math.max(2, a.reach), tint(weapon))
	if a.weapon ~= "W05" and a.weapon ~= "W00" then
		self.app.sound:play("impact", 0.4)
	end
end

function CombatView.burst(self: any, a: any)
	local weapon = Catalogs.weapon(a.weapon)
	if not weapon then
		return
	end
	local at = Vector3.new(a.x, a.y, a.z)
	local color = tint(weapon)
	self.app.fx:ring(at, a.radius or 5, color, 0.45)
	if a.weapon == "W19" then
		-- Lightning jumps to each person it reached.
		for _, seat in a.seats or {} do
			local spot = self.app.actors:spot(seat)
			if spot then
				local middle = (at + spot.at) / 2 + Vector3.new(0.8, 4.6, -0.8)
				self.app.fx:tracer(at + Vector3.new(0, 3, 0), middle, color, 0.4, 0.3)
				self.app.fx:tracer(middle, spot.at + CHEST, color, 0.4, 0.3)
			end
		end
	elseif a.weapon == "W14" then
		for index = 1, 4 do
			self.app.fx:spawn({ shape = Enum.PartType.Cylinder, size = Vector3.new(0.5, 2 + index * 2, 2 + index * 2), color = color, alpha = 0.55, material = Enum.Material.SmoothPlastic }, 0.9, function(part: Part, u: number, t: number): CFrame?
				part.Transparency = 0.5 + u * 0.5
				return CFrame.new(at + Vector3.new(math.sin(t * 14 + index) * 0.7, index * 2.1, math.cos(t * 14 + index) * 0.7)) * CFrame.Angles(0.1, t * 10, math.pi / 2)
			end)
		end
	elseif a.weapon == "W15" then
		self.app.fx:spawn({ shape = Enum.PartType.Cylinder, size = Vector3.new(0.3, 8, 8), color = color, alpha = 0.4 }, 0.9, function(part: Part, u: number): CFrame?
			part.Transparency = 0.4 + u * 0.6
			return CFrame.new(at + Vector3.new(0, 7, 0)) * CFrame.Angles(0, u * 2, math.pi / 2)
		end)
	else
		self.app.fx:burst(at + Vector3.new(0, 1, 0), { color, Theme.White }, 12, 8, 0.6)
	end
	self.app.sound:play("impact", 0.8)
	local mine = self.app.body:position()
	if mine and (mine - at).Magnitude < 20 then
		self.app.camera:shake(0.2, 0.25)
	end
end

function CombatView.status(self: any, a: any)
	local spot = self.app.actors:spot(a.seat)
	if not spot then
		return
	end
	local colors: { [string]: Color3 } = { freeze = Color3.fromRGB(170, 232, 255), lift = Theme.Violet, pull = Theme.Danger, trip = Theme.Brass, slow = Color3.fromRGB(150, 220, 90), float = Color3.fromRGB(255, 140, 170), shield = Theme.Mint, giant = Theme.Orange, chain = Theme.Brass, swap = Theme.Cyan }
	self.app.fx:ring(spot.at, 3.6, colors[a.kind] or Theme.White, 0.4)
	if a.seat == self.app.state.seat then
		self.app.state:fire("myStatus", a.kind, a.ms)
	end
end

function CombatView.recall(self: any, a: any)
	local seconds = a.ms / 1_000
	local stopped = false
	local links: { any } = {}
	local function stop(b: any)
		if b.seat == a.seat then
			stopped = true
			for _, link in links do
				link:Disconnect()
			end
		end
	end
	links = { self.app.state:on("present:recallEnd", stop), self.app.state:on("present:recallDone", stop) }
	self.app.fx:spawn({ shape = Enum.PartType.Cylinder, size = Vector3.new(1, 5, 5), color = Theme.Cyan, alpha = 0.6 }, seconds, function(part: Part, u: number): CFrame?
		local spot = self.app.actors:spot(a.seat)
		if stopped or not spot then
			part.Transparency = 1
			return nil
		end
		local height = 1 + u * 11
		part.Size = Vector3.new(height, 5, 5)
		part.Transparency = 0.75 - u * 0.25
		return CFrame.new(spot.at + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	end)
end

-- Thrown things -----------------------------------------------------------------------------------------------

function CombatView.launch(self: any, a: any)
	self:drop(a.id)
	local weapon = Catalogs.weapon(a.weapon)
	if not weapon then
		return
	end
	local rig = AssetAdapters.build("weapon", a.weapon, nil, CFrame.new(a.fromX, 2, a.fromZ))
	self.projectiles[a.id] = {
		info = a,
		entry = self.app.animator:add(rig, self.app.worldFolder, { always = true }),
		rig = rig,
		born = os.clock(),
		landed = false,
		color = tint(weapon),
	}
end

function CombatView.drop(self: any, id: number)
	local shot = self.projectiles[id]
	if shot then
		self.projectiles[id] = nil
		self.app.animator:remove(shot.entry)
	end
end

function CombatView.step(self: any, now: number, _parts: { BasePart }, _frames: { CFrame })
	for id, shot in self.projectiles do
		local a = shot.info
		local passed = (now - shot.born) * 1_000
		local total = a.flight + a.life
		if passed > total + 250 then
			self:drop(id)
		elseif a.kind == "boomerang" then
			local u = math.clamp(passed / a.life, 0, 1)
			local out = (1 - math.abs(2 * u - 1)) * a.life / 2_000 * Config.Combat.ProjectileSpeed
			local side = math.sin(u * math.pi * 2) * 1.5
			shot.rig.origin = CFrame.new(a.fromX + a.dx * out - a.dz * side, 2.2, a.fromZ + a.dz * out + a.dx * side) * CFrame.Angles(0, now * 22, 0)
		elseif passed < a.flight then
			local u = passed / math.max(1, a.flight)
			local arc = 4 * u * (1 - u) * (if a.kind == "lob" then 5 else 3)
			shot.rig.origin = CFrame.new(a.fromX + (a.x - a.fromX) * u, 1.6 * (1 - u) + 0.6 + arc, a.fromZ + (a.z - a.fromZ) * u) * CFrame.Angles(now * 9, now * 5, 0)
		else
			if not shot.landed then
				shot.landed = true
				if a.kind == "well" then
					self.app.fx:warning(Vector3.new(a.x, 0, a.z), a.radius or 9, a.life / 1_000, shot.color)
				elseif a.kind == "trap" then
					self.app.fx:ring(Vector3.new(a.x, 0, a.z), a.radius or 3, shot.color, 0.5)
				end
			end
			shot.rig.origin = if a.kind == "well" then CFrame.new(a.x, 2.4, a.z) * CFrame.Angles(now * 3, now * 8, 0) else CFrame.new(a.x, 0.7, a.z) * CFrame.Angles(0, now * 0.8, 0)
		end
	end
end

return CombatView
