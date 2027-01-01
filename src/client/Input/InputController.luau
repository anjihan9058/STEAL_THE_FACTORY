--!strict
-- Maps keyboard, mouse, gamepad and touch buttons to the same handful of actions.

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalogs = require(Shared.Catalogs)
local WorldLayout = require(Shared.WorldLayout)

local InputController = {}
InputController.__index = InputController

InputController.Keys = {
	[Enum.KeyCode.Q] = "weapon",
	[Enum.KeyCode.E] = "hold",
	[Enum.KeyCode.H] = "recall",
	[Enum.KeyCode.Tab] = "menu",
	[Enum.KeyCode.Escape] = "back",
	[Enum.KeyCode.Backspace] = "back",
	[Enum.KeyCode.ButtonR2] = "attack",
	[Enum.KeyCode.ButtonR1] = "weapon",
	[Enum.KeyCode.ButtonX] = "hold",
	[Enum.KeyCode.DPadDown] = "recall",
	[Enum.KeyCode.ButtonY] = "menu",
	[Enum.KeyCode.ButtonB] = "back",
} :: { [Enum.KeyCode]: string }

InputController.Hints = {
	keyboard = { attack = "LMB", weapon = "Q", hold = "E", recall = "H", menu = "Tab", jump = "Space" },
	gamepad = { attack = "RT", weapon = "RB", hold = "X", recall = "▼", menu = "Y", jump = "A" },
	touch = {},
} :: { [string]: { [string]: string } }

function InputController.new(app: any)
	local self = setmetatable({
		app = app,
		kind = "touch",
		firing = {} :: { [string]: boolean },
		nextFire = {} :: { [string]: number },
	}, InputController)
	self:detect(UserInputService:GetLastInputType())
	UserInputService.LastInputTypeChanged:Connect(function(inputType: Enum.UserInputType)
		self:detect(inputType)
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, handled: boolean)
		self:began(input, handled)
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		self:ended(input)
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		self:reset()
	end)
	game:GetService("RunService").Heartbeat:Connect(function()
		self:step()
	end)
	return self
end

function InputController.detect(self: any, inputType: Enum.UserInputType)
	local kind = self.kind
	if inputType == Enum.UserInputType.Touch then
		kind = "touch"
	elseif string.sub(inputType.Name, 1, 7) == "Gamepad" then
		kind = "gamepad"
	elseif inputType == Enum.UserInputType.Keyboard or string.sub(inputType.Name, 1, 5) == "Mouse" then
		kind = "keyboard"
	elseif inputType == Enum.UserInputType.None then
		kind = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "touch" elseif UserInputService.KeyboardEnabled then "keyboard" else kind
	end
	if kind ~= self.kind then
		self.kind = kind
		self.app.state:fire("inputKind", kind)
	end
end

function InputController.hint(self: any, action: string): string
	return (InputController.Hints[self.kind] or {})[action] or ""
end

local function playing(self: any): boolean
	return not self.app.screens:isOpen()
end

function InputController.began(self: any, input: InputObject, handled: boolean)
	local action = InputController.Keys[input.KeyCode]
	if input.UserInputType == Enum.UserInputType.MouseButton1 and not handled then
		self:start("attack")
		return
	end
	if not action then
		return
	end
	if action == "back" then
		self.app.screens:back()
		return
	end
	if UserInputService:GetFocusedTextBox() or (handled and input.UserInputType == Enum.UserInputType.Keyboard) then
		return
	end
	if action == "menu" then
		self.app.screens:toggleHome()
	elseif playing(self) and GuiService.SelectedObject == nil then
		self:start(action)
	end
end

function InputController.ended(self: any, input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		self:stop("attack")
		return
	end
	local action = InputController.Keys[input.KeyCode]
	if action then
		self:stop(action)
	end
end

-- Called by keys and by the touch buttons.
function InputController.start(self: any, action: string)
	if action == "hold" then
		self.app.hold:press()
	elseif action == "attack" or action == "weapon" then
		self.firing[action] = true
		self:fire(action)
	elseif action == "recall" then
		self.app.net:manage("recall", nil, function(ok: boolean, code: string?)
			if not ok then
				self.app.toast.code(code)
			end
		end)
	elseif action == "jump" then
		local humanoid = self.app.body.humanoid
		if humanoid then
			humanoid.Jump = true
		end
	end
end

function InputController.stop(self: any, action: string)
	self.firing[action] = nil
	if action == "hold" then
		self.app.hold:release()
	end
end

function InputController.reset(self: any)
	self.firing = {}
	self.app.hold:release(true)
end

-- Aiming ---------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3?
	local level = Vector3.new(v.X, 0, v.Z)
	return if level.Magnitude > 1e-3 then level.Unit else nil
end

-- With touch or a gamepad the shot leans up to eight degrees toward someone who is almost in line.
function InputController.assist(self: any, from: Vector3, aim: Vector3, range: number): Vector3
	local best, bestAngle = nil :: Vector3?, math.rad(Config.Combat.AimAssistDegrees)
	for _, spot in self.app.actors:positions() do
		if spot.seat ~= self.app.state.seat and spot.alive then
			local toward = flat(spot.at - from)
			local distance = (spot.at - from).Magnitude
			if toward and distance <= range then
				local angle = math.acos(math.clamp(toward:Dot(aim), -1, 1))
				if angle < bestAngle and not WorldLayout.blocked(from.X, from.Y + 1.5, from.Z, spot.at.X, spot.at.Y + 1.5, spot.at.Z) then
					best, bestAngle = toward, angle
				end
			end
		end
	end
	return best or aim
end

function InputController.aim(self: any, range: number): Vector3
	local body = self.app.body
	local from: Vector3? = body:position()
	local facing: Vector3 = body:facing()
	if not from then
		return facing
	end
	if self.kind == "keyboard" then
		local camera = Workspace.CurrentCamera
		local mouse = UserInputService:GetMouseLocation()
		local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
		local height = from.Y + Config.Combat.MuzzleHeight
		if math.abs(ray.Direction.Y) > 1e-3 then
			local along = (height - ray.Origin.Y) / ray.Direction.Y
			if along > 0 and along < 1_000 then
				local hit = ray.Origin + ray.Direction * along
				return flat(hit - from) or facing
			end
		end
		return flat(ray.Direction) or facing
	end
	return self:assist(from, facing, range)
end

function InputController.fire(self: any, action: string)
	local state = self.app.state
	local now = os.clock()
	if now < (self.nextFire[action] or 0) or not self.app.body:alive() or not state.round then
		return
	end
	local me = state:me()
	if action == "attack" and state.events and state.events.boss then
		self.nextFire.attack = now + Config.Boss.ToolTickMs / 1_000
		-- The crane stands on the whole hub, so touch and gamepad simply point the beam at it.
		local at: Vector3? = self.app.body:position()
		local toward = if at then flat(-at) else nil
		self.app.net:attack("tool", if self.kind ~= "keyboard" and toward then toward else self:aim(Config.Boss.ToolRange))
		self.app.state:fire("swing", "tool")
		return
	end
	local id = if action == "attack" then "W00" else (if me then me.weapon else nil)
	local weapon = if id then Catalogs.weapon(id) else nil
	if not weapon then
		if action == "weapon" then
			self.nextFire.weapon = now + 0.5
			self.app.toast.code("no_weapon")
		end
		return
	end
	self.nextFire[action] = now + weapon.cooldownMs / 1_000
	local range = math.max(weapon.range, weapon.radius or 0, 8)
	if self.app.net:attack(if action == "attack" then "bat" else "weapon", self:aim(range)) then
		self.app.state:fire("swing", weapon.id)
	end
end

-- Holding the button keeps attacking at the weapon's own pace.
function InputController.step(self: any)
	for action in self.firing do
		if playing(self) then
			self:fire(action)
		end
	end
end

function InputController.cooldown(self: any, action: string): number
	return math.max(0, (self.nextFire[action] or 0) - os.clock())
end

return InputController
