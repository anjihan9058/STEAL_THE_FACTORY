--!strict
-- Characters, positions and platform policy for real players.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local WorldLayout = require(Shared.WorldLayout)

local GROUP = "STFActors"

local RobloxPlatform = {}

type Rig = { character: Model, root: BasePart, humanoid: Humanoid, lift: number }

function RobloxPlatform.new(): any
	local rigs: { [number]: Rig } = {}
	local policies: { [number]: boolean } = {}
	local spawnSeat: { [number]: number } = {}
	local wanted: { [number]: CFrame } = {}
	local factors: { [number]: number } = {}

	pcall(function()
		PhysicsService:RegisterCollisionGroup(GROUP)
	end)
	pcall(function()
		-- People and robots never body-block each other.
		PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)
	end)

	local function configure(userId: number, character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		local root = character:WaitForChild("HumanoidRootPart", 10)
		if not humanoid or not root or not humanoid:IsA("Humanoid") or not root:IsA("BasePart") then
			return
		end
		local function group(part: Instance)
			if part:IsA("BasePart") then
				part.CollisionGroup = GROUP
			end
		end
		for _, part in character:GetDescendants() do
			group(part)
		end
		character.DescendantAdded:Connect(group)
		-- Health is the combat service's number. The engine humanoid never dies from play.
		humanoid.MaxHealth = 1e6
		humanoid.Health = 1e6
		humanoid.BreakJointsOnDeath = false
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.UseJumpPower = false
		humanoid.JumpHeight = Config.Movement.JumpHeight
		humanoid.WalkSpeed = Config.Movement.WalkSpeed * (factors[userId] or 1)
		local health = character:FindFirstChild("Health")
		if health then
			health:Destroy()
		end
		rigs[userId] = { character = character, root = root, humanoid = humanoid, lift = 3 }
		local target = wanted[userId]
		if target then
			character:PivotTo(target)
		end
	end

	local platform = {}

	function platform.playerJoined(_self: any, player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			configure(player.UserId, character)
		end)
		player.CharacterRemoving:Connect(function()
			rigs[player.UserId] = nil
		end)
		task.spawn(function()
			-- Any failure or restriction only turns trading off for this player.
			local ok, info = pcall(function(): any
				return PolicyService:GetPolicyInfoForPlayerAsync(player)
			end)
			policies[player.UserId] = ok
				and type(info) == "table"
				and info.IsPaidItemTradingAllowed == true
				and info.IsSubjectToChinaPolicies ~= true
		end)
	end

	function platform.playerLeft(_self: any, userId: number)
		rigs[userId] = nil
		policies[userId] = nil
		spawnSeat[userId] = nil
		wanted[userId] = nil
		factors[userId] = nil
	end

	function platform.tradePolicy(_self: any, userId: number): boolean?
		return policies[userId]
	end

	function platform.spawn(_self: any, userId: number, seat: number)
		spawnSeat[userId] = seat
		local player = Players:GetPlayerByUserId(userId)
		if not player then
			return
		end
		task.spawn(function()
			pcall(function()
				player:LoadCharacterAsync()
			end)
		end)
	end

	-- Brings a character back if something outside the game removed it.
	function platform.revive(self: any)
		for userId, seat in spawnSeat do
			local player = Players:GetPlayerByUserId(userId)
			if player and (player.Character == nil or player.Character.Parent == nil) then
				local x, z = WorldLayout.home(seat)
				wanted[userId] = CFrame.lookAt(Vector3.new(x, 3, z), Vector3.new(0, 3, 0))
				self:spawn(userId, seat)
			end
		end
	end

	function platform.position(_self: any, userId: number): (number?, number?, number?)
		local rig = rigs[userId]
		if not rig or not rig.root.Parent then
			return nil, nil, nil
		end
		local position = rig.root.Position
		-- Avatars differ in leg length, so feet height comes from the humanoid itself.
		local feet = rig.humanoid.HipHeight + rig.root.Size.Y / 2
		return position.X, position.Y - feet, position.Z
	end

	function platform.teleport(_self: any, userId: number, x: number, y: number, z: number, lookX: number, lookZ: number)
		local rig = rigs[userId]
		local feet = if rig then rig.humanoid.HipHeight + rig.root.Size.Y / 2 else 3
		local at = Vector3.new(x, y + feet + 0.1, z)
		local look = Vector3.new(lookX, 0, lookZ)
		local frame = if look.Magnitude > 1e-3 then CFrame.lookAt(at, at + look) else CFrame.new(at)
		wanted[userId] = frame
		if rig and rig.character.Parent then
			rig.root.AssemblyLinearVelocity = Vector3.zero
			rig.character:PivotTo(frame)
		end
	end

	function platform.setMobility(_self: any, userId: number, factor: number)
		factors[userId] = factor
		local rig = rigs[userId]
		if rig then
			rig.humanoid.WalkSpeed = Config.Movement.WalkSpeed * factor
			rig.humanoid.JumpHeight = if factor > 0 then Config.Movement.JumpHeight else 0
		end
	end

	function platform.disconnect(_self: any, userId: number, key: string)
		local player = Players:GetPlayerByUserId(userId)
		if player then
			player:Kick(
				if key == "Save.SessionMoved"
					then "다른 서버에서 접속되어 이 서버의 연결을 닫았어요. / This session moved to another server."
					else "서버가 가득 찼어요. 다시 접속해 주세요. / This server is full. Please rejoin."
			)
		end
	end

	return platform
end

return RobloxPlatform
