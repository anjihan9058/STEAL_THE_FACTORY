--!strict
-- My own character: where it is, where it looks, and how pushes from the server are carried out.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Knock = require(Shared.Knock)

local Body = {}
Body.__index = Body

function Body.new(state: any)
	local player = Players.LocalPlayer :: Player
	local self = setmetatable({
		state = state,
		player = player,
		character = nil :: Model?,
		root = nil :: BasePart?,
		humanoid = nil :: Humanoid?,
		pushX = 0,
		pushZ = 0,
		push = nil :: LinearVelocity?,
		lift = nil :: LinearVelocity?,
		liftUntil = 0,
		liftHeight = 0,
		lastForce = 0,
	}, Body)
	player.CharacterAdded:Connect(function(character: Model)
		self:adopt(character)
	end)
	if player.Character then
		task.spawn(function()
			self:adopt(player.Character :: Model)
		end)
	end
	state:on("present:force", function(a: any)
		self:force(a)
	end)
	state:on("present:float", function(a: any)
		self:float(a)
	end)
	RunService.Stepped:Connect(function(_time: number, dt: number)
		self:step(dt)
	end)
	return self
end

function Body.adopt(self: any, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 15)
	local humanoid = character:WaitForChild("Humanoid", 15)
	if not root or not humanoid or not root:IsA("BasePart") or not humanoid:IsA("Humanoid") then
		return
	end
	self.character, self.root, self.humanoid = character, root, humanoid
	self.pushX, self.pushZ, self.liftUntil = 0, 0, 0
	humanoid.BreakJointsOnDeath = false
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local attachment = Instance.new("Attachment")
	attachment.Name = "STFKnock"
	attachment.Parent = root
	local push = Instance.new("LinearVelocity")
	push.Name = "STFPush"
	push.Attachment0 = attachment
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	push.PrimaryTangentAxis = Vector3.xAxis
	push.SecondaryTangentAxis = Vector3.zAxis
	push.MaxForce = math.huge
	push.Enabled = false
	push.Parent = root
	local lift = Instance.new("LinearVelocity")
	lift.Name = "STFLift"
	lift.Attachment0 = attachment
	lift.RelativeTo = Enum.ActuatorRelativeTo.World
	lift.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	lift.LineDirection = Vector3.yAxis
	lift.MaxForce = math.huge
	lift.Enabled = false
	lift.Parent = root
	self.push, self.lift = push, lift
	self.state:fire("body", character)
end

function Body.alive(self: any): boolean
	local me = self.state:me()
	return self.root ~= nil and self.root.Parent ~= nil and me ~= nil and me.alive == true
end

-- Feet position, like the server uses.
function Body.position(self: any): Vector3?
	local root, humanoid = self.root, self.humanoid
	if not root or not humanoid or not root.Parent then
		return nil
	end
	return root.Position - Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
end

function Body.facing(self: any): Vector3
	local root = self.root
	if not root then
		return Vector3.new(0, 0, -1)
	end
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
end

-- Pushes ---------------------------------------------------------------------------------------

function Body.force(self: any, a: any)
	self.pushX += a.x
	self.pushZ += a.z
	local root, humanoid = self.root, self.humanoid
	if root and humanoid and a.up and a.up > 0 then
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		local velocity = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(velocity.X, a.up, velocity.Z)
	end
end

function Body.float(self: any, a: any)
	local at = self:position()
	if at then
		self.liftUntil = os.clock() + a.ms / 1_000
		self.liftHeight = at.Y + a.height
		if self.humanoid then
			self.humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		end
	end
end

-- The push uses the same fading speed as robots on the server, so both travel the same distance.
function Body.step(self: any, dt: number)
	local root, humanoid, push, lift = self.root, self.humanoid, self.push, self.lift
	if not root or not humanoid or not push or not lift or not root.Parent then
		return
	end
	if self.pushX ~= 0 or self.pushZ ~= 0 then
		local walk = humanoid.MoveDirection * humanoid.WalkSpeed
		push.PlaneVelocity = Vector2.new(self.pushX + walk.X, self.pushZ + walk.Z)
		push.Enabled = true
		self.pushX, self.pushZ = Knock.decay(self.pushX, self.pushZ, math.min(dt, 0.1))
	elseif push.Enabled then
		push.Enabled = false
	end
	if os.clock() < self.liftUntil then
		local feet = root.Position.Y - humanoid.HipHeight - root.Size.Y / 2
		lift.LineVelocity = math.clamp((self.liftHeight - feet) * 8, -25, 40)
		lift.Enabled = true
	elseif lift.Enabled then
		lift.Enabled = false
	end
end

return Body
