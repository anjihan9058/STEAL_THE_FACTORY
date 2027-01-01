--!strict
-- Opening shot, gentle shake and see-through for big bodies that cover the lever.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Prefs = require(script.Parent.Parent.Accessibility.Prefs)

local CameraController = {}
CameraController.__index = CameraController

CameraController.IntroHeight = 8

-- Studs moved between two checks that can only be a teleport; stricter just after a new body appears, because the
-- server moves it from the spawn point to its factory a moment later.
local JUMP, FRESH_JUMP, FRESH_SECONDS = 24, 6, 3

function CameraController.new(app: any)
	local self = setmetatable({
		app = app,
		shakeLeft = 0,
		shakePower = 0,
		checkAt = 0,
		lastFeet = nil :: Vector3?,
		bornAt = -10,
		looking = nil :: any,
		bulky = {} :: { { center: Vector3, radius: number, fade: (number) -> () } },
	}, CameraController)
	local camera = Workspace.CurrentCamera
	camera.FieldOfView = Config.Client.FieldOfView
	app.state:on("body", function()
		self.bornAt = os.clock()
		self:frameStart()
	end)
	RunService.RenderStepped:Connect(function(dt: number)
		self:step(dt)
	end)
	return self
end

-- Looks at the centre from just behind the character, eight studs up. The normal camera takes over at once, so
-- nobody waits for control.
function CameraController.frameStart(self: any)
	local root = self.app.body.root
	if not root then
		return
	end
	local camera = Workspace.CurrentCamera
	camera.FieldOfView = Config.Client.FieldOfView
	local feet = self.app.body:position() or root.Position
	self.lastFeet = feet
	local out = Vector3.new(feet.X, 0, feet.Z)
	local away = if out.Magnitude > 1 then out.Unit else Vector3.new(0, 0, 1)
	local eye = feet + away * 13 + Vector3.new(0, CameraController.IntroHeight, 0)
	camera.CFrame = CFrame.lookAt(eye, feet + Vector3.new(0, 4.5, 0) - away * 6)
end

-- Shows one place for a few seconds. Returns a function that ends it early.
function CameraController.look(self: any, from: Vector3, at: Vector3, seconds: number): () -> ()
	local camera = Workspace.CurrentCamera
	local token = {}
	self.looking = token
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(from, at)
	local function stop()
		if self.looking == token then
			self.looking = nil
			camera.CameraType = Enum.CameraType.Custom
		end
	end
	task.delay(seconds, stop)
	return stop
end

function CameraController.shake(self: any, power: number, seconds: number)
	if not Prefs.Values.shake or Prefs.lowFx() then
		return
	end
	self.shakePower = math.max(self.shakePower, math.min(power, 0.6))
	self.shakeLeft = math.max(self.shakeLeft, math.min(seconds, 0.5))
end

-- Large bodies register here. `fade(0.75)` makes them see-through on this screen only.
function CameraController.watch(self: any, center: Vector3, radius: number, fade: (number) -> ()): () -> ()
	local entry = { center = center, radius = radius, fade = fade }
	table.insert(self.bulky, entry)
	return function()
		local index = table.find(self.bulky, entry)
		if index then
			table.remove(self.bulky, index)
		end
	end
end

function CameraController.step(self: any, dt: number)
	local humanoid: Humanoid? = self.app.body.humanoid
	if self.shakeLeft > 0 and humanoid then
		self.shakeLeft -= dt
		local power = self.shakePower * math.clamp(self.shakeLeft * 4, 0, 1)
		local t = os.clock() * 43
		humanoid.CameraOffset = if self.shakeLeft > 0 then Vector3.new(math.sin(t) * power, math.cos(t * 1.3) * power, 0) else Vector3.zero
		if self.shakeLeft <= 0 then
			self.shakePower = 0
		end
	end
	local now = os.clock()
	if now < self.checkAt then
		return
	end
	self.checkAt = now + 0.15
	local feet: Vector3? = self.app.body:position()
	if not feet then
		return
	end
	-- A jump across the map (arrival, coming back after a knock-out, recall) gets a fresh view of the centre.
	local last: Vector3? = self.lastFeet
	self.lastFeet = feet
	if last and not self.looking and (feet - last).Magnitude > (if now - self.bornAt < FRESH_SECONDS then FRESH_JUMP else JUMP) then
		self:frameStart()
	end
	local eye = Workspace.CurrentCamera.CFrame.Position
	local target = feet + Vector3.new(0, 2, 0)
	local line = target - eye
	local length = line.Magnitude
	if length < 0.1 then
		return
	end
	local direction = line / length
	for _, entry in self.bulky do
		local along = math.clamp((entry.center - eye):Dot(direction), 0, length)
		local nearest = eye + direction * along
		local covered = (entry.center - nearest).Magnitude < entry.radius and along < length - 1
		entry.fade(if covered then 0.78 else 0)
	end
end

return CameraController
