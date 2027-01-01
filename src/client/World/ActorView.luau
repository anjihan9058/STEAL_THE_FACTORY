--!strict
-- Everyone in the match: practice robots, name tags, held weapons, poses and status visuals.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Prefabs = game:GetService("ReplicatedStorage"):WaitForChild("Prefabs")
local Config = require(Shared.Config)
local AssetAdapters = require(Prefabs.AssetAdapters)
local Factory = require(Prefabs.ProceduralFactory)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Prefs = require(script.Parent.Parent.Accessibility.Prefs)

local Theme = Ui.Theme
local ActorView = {}
ActorView.__index = ActorView

export type Spot = { seat: number, at: Vector3, look: Vector3, alive: boolean, bot: boolean }

local GRIP = CFrame.Angles(-math.pi / 2, 0, 0)
local AWAY = CFrame.new(0, -400, 0)

type View = {
	seat: number,
	bot: boolean,
	proxy: BasePart?,
	rig: any,
	entry: any,
	shown: CFrame?,
	speed: number,
	walk: number,
	character: Model?,
	shoulder: any,
	tag: any,
	weapon: any,
	weaponId: string,
	swingAt: number,
	swingBat: number,
	poseId: string?,
	poseUntil: number,
	hidden: boolean,
	trail: Trail?,
}

function ActorView.new(app: any, root: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "ActorView"
	folder.Parent = app.worldFolder
	local self = setmetatable({
		app = app,
		root = root,
		folder = folder,
		views = {} :: { [number]: View },
		checkAt = 0,
		auras = {} :: { [string]: number },
	}, ActorView)
	app.animator:onStep(function(now: number, dt: number, parts: { BasePart }, frames: { CFrame })
		self:step(now, dt, parts, frames)
	end)
	RunService.Stepped:Connect(function()
		self:poseArms()
	end)
	local state = app.state
	state:on("present:shot", function(a: any)
		self:swing(a.seat, a.weapon)
	end)
	state:on("present:burst", function(a: any)
		self:swing(a.seat, a.weapon)
	end)
	state:on("present:projectile", function(a: any)
		self:swing(a.seat, a.weapon)
	end)
	state:on("present:tool", function(a: any)
		self:swing(a.seat, "TOOL")
	end)
	state:on("present:resolved", function(a: any)
		for _, seat in a.seats or { a.seat } do
			local plot = app.world.plots[seat]
			if plot and plot.display then
				self:strike(seat, plot.display.cosmetics.pose or "pose_wave", 2.4)
			end
		end
	end)
	return self
end

-- Name tags --------------------------------------------------------------------------------------------------

local function buildTag(self: any, seat: number, bot: boolean): any
	local gui = Instance.new("BillboardGui")
	gui.Name = "Tag" .. seat
	gui.Size = UDim2.fromOffset(132, 40)
	gui.StudsOffsetWorldSpace = Vector3.new(0, if bot then 4.2 else 3.6, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 110
	gui.ResetOnSpawn = false
	gui.Parent = self.app.tagGui
	local badge = Ui.badge(gui, seat, 28, UDim2.fromOffset(2, 2))
	local name = Ui.text(gui, "", UDim2.fromOffset(98, 18), UDim2.fromOffset(34, 0), { px = 14, bold = true, stroke = true })
	local _, setHp = Ui.meter(gui, UDim2.fromOffset(92, 7), UDim2.fromOffset(34, 20), Theme.Mint)
	local crown = Ui.box(gui, UDim2.fromOffset(60, 12), UDim2.fromOffset(34, 28))
	for index = 1, 3 do
		Ui.Glyph.draw("crown", Theme.Brass, { Name = "Crown" .. index, Size = UDim2.fromOffset(12, 12), Position = UDim2.fromOffset((index - 1) * 15, 0), Visible = false, Parent = crown })
	end
	return { gui = gui, badge = badge, name = name, setHp = setHp, crown = crown, level = 0 }
end

local function refreshTag(self: any, view: View, actor: any)
	local tag = view.tag
	local seat = view.seat
	local mine = seat == self.app.state.seat
	local name = self.app.state:nameOf(seat)
	if view.bot then
		name = self.app.botName(name) .. " · BOT"
	end
	Ui.setText(tag.name, name, if mine then Theme.Brass else Theme.Text)
	local health = actor.hp / Config.Combat.MaxHp
	tag.setHp(health, if health < 0.35 then Theme.Danger else Theme.Mint)
	if tag.level ~= (actor.crown or 0) then
		tag.level = actor.crown or 0
		for index = 1, 3 do
			tag.crown["Crown" .. index].Visible = index <= tag.level
		end
	end
	tag.gui.Enabled = actor.alive == true and not view.hidden
end

-- Views -----------------------------------------------------------------------------------------------------------

local function drop(self: any, view: View)
	self.app.animator:remove(view.entry)
	self.app.animator:remove(view.weapon)
	view.tag.gui:Destroy()
	self.views[view.seat] = nil
end

local function make(self: any, seat: number, bot: boolean): View
	local view: View = {
		seat = seat,
		bot = bot,
		proxy = nil,
		rig = nil,
		entry = nil,
		shown = nil,
		speed = 0,
		walk = 0,
		character = nil,
		shoulder = nil,
		tag = buildTag(self, seat, bot),
		weapon = nil,
		weaponId = "",
		swingAt = -10,
		swingBat = -10,
		poseId = nil,
		poseUntil = 0,
		hidden = false,
		trail = nil,
	}
	if bot then
		local rig = AssetAdapters.build("landmark", "Bot01", { seat = Ui.seatColor(seat) }, AWAY)
		-- The robot's chest plate carries its seat colour; the antenna stays orange on every robot.
		for index, part in rig.parts do
			if rig.blueprint.parts[index].color == "slate" then
				part.Color = Ui.seatColor(seat):Lerp(Theme.Ink, 0.25)
				rig.base[index] = part.Color
			end
		end
		view.rig = rig
		view.entry = self.app.animator:add(rig, self.folder, { always = true })
		for index, entry in rig.blueprint.parts do
			if rig.blueprint.joints[entry.joint].name == "body" and entry.color == "porcelain" then
				-- Seat number on the back
				local plate = Instance.new("SurfaceGui")
				plate.Name = "Number"
				plate.Face = Enum.NormalId.Back
				plate.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				plate.PixelsPerStud = 40
				plate.MaxDistance = 60
				plate.Parent = rig.parts[index]
				Ui.text(plate, tostring(seat), UDim2.fromScale(1, 1), nil, { px = 44, color = Theme.Ink, align = "center", bold = true })
			end
		end
	end
	self.views[seat] = view
	return view
end

local function hide(view: View, hidden: boolean)
	if view.hidden == hidden then
		return
	end
	view.hidden = hidden
	local amount = if hidden then 1 else 0
	if view.rig then
		Factory.fade(view.rig, amount)
	end
	if view.character then
		for _, part in view.character:GetDescendants() do
			if part:IsA("BasePart") or part:IsA("Decal") then
				(part :: any).LocalTransparencyModifier = amount
			end
		end
	end
	if view.weapon then
		Factory.fade(view.weapon.rig, amount)
	end
end

local function findShoulder(character: Model): any
	local arm = character:FindFirstChild("RightUpperArm")
	local joint = if arm then arm:FindFirstChild("RightShoulder") else nil
	if joint and (joint:IsA("Motor6D") or joint.ClassName == "AnimationConstraint") then
		return joint
	end
	return nil
end

local function dustTrail(self: any, view: View, root: BasePart)
	local plot = self.app.state.plots[view.seat]
	local want = plot ~= nil and plot.cosmetics.dust == "season_dust" and not (Prefs.Values.reduceOthers and view.seat ~= self.app.state.seat)
	if want and not view.trail then
		local low = Instance.new("Attachment")
		low.Position = Vector3.new(0, -2.6, 0.4)
		low.Parent = root
		local high = Instance.new("Attachment")
		high.Position = Vector3.new(0, -1.4, 0.4)
		high.Parent = root
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = low, high
		trail.Lifetime = 0.7
		trail.LightEmission = 0.5
		trail.Color = ColorSequence.new(Color3.fromRGB(255, 240, 170), Color3.fromRGB(186, 145, 255))
		trail.Transparency = NumberSequence.new(0.3, 1)
		trail.Parent = root
		view.trail = trail
	elseif not want and view.trail then
		view.trail:Destroy()
		view.trail = nil
	end
end

-- Matches views to the people and robots that are really there, five times a second.
local function reconcile(self: any)
	local state = self.app.state
	local bots = self.root:FindFirstChild("Bots")
	for seat = 1, Config.Session.Seats do
		local actor = state.actors[tostring(seat)]
		local view: View? = self.views[seat]
		if view and (not actor or actor.bot ~= view.bot) then
			drop(self, view)
			view = nil
		end
		if actor then
			local current = view or make(self, seat, actor.bot == true)
			if current.bot then
				local proxy = if bots then bots:FindFirstChild("Bot" .. seat) else nil
				current.proxy = proxy :: BasePart?
				if proxy then
					current.tag.gui.Adornee = proxy
					hide(current, proxy:GetAttribute("Hidden") == true)
				end
			else
				local plot = state.plots[seat]
				local player = if plot then Players:GetPlayerByUserId(plot.userId) else nil
				local character = if player then player.Character else nil
				if current.character ~= character then
					current.character = character
					current.shoulder = nil
					current.trail = nil
					current.hidden = false
				end
				if character then
					local head = character:FindFirstChild("HumanoidRootPart")
					if head and head:IsA("BasePart") then
						current.tag.gui.Adornee = head
						dustTrail(self, current, head)
					end
					if not current.shoulder then
						current.shoulder = findShoulder(character)
					end
				end
				hide(current, player ~= nil and player:GetAttribute("Hidden") == true)
			end
			refreshTag(self, current, actor)
			self:equip(current, actor)
		end
	end
end

-- Weapons in hand ----------------------------------------------------------------------------------------------------

function ActorView.equip(self: any, view: View, actor: any)
	local now = os.clock()
	local id = actor.weapon or "W00"
	if self.app.state.events.boss then
		id = "TOOL"
	elseif now - view.swingBat < 0.6 then
		id = "W00"
	end
	if not actor.alive then
		id = ""
	end
	if view.weaponId == id then
		return
	end
	view.weaponId = id
	self.app.animator:remove(view.weapon)
	view.weapon = nil
	if id ~= "" then
		local rig = AssetAdapters.build("weapon", id, nil, AWAY)
		view.weapon = self.app.animator:add(rig, self.folder, { always = true })
	end
end

function ActorView.swing(self: any, seat: number, weaponId: string)
	local view: View? = self.views[seat]
	if view then
		view.swingAt = os.clock()
		if weaponId == "W00" then
			view.swingBat = os.clock()
		end
		if view.weapon then
			Factory.produce(view.weapon.rig, os.clock(), 0.3)
		end
	end
end

function ActorView.strike(self: any, seat: number, pose: string, seconds: number)
	local view: View? = self.views[seat]
	if view then
		view.poseId = pose
		view.poseUntil = os.clock() + seconds
	end
end

-- Raise of the right arm in radians (0 hangs down, about 1.5 points forward) and a sideways turn.
local function armAngle(self: any, view: View, now: number): (number, number)
	local state = self.app.state
	local since = now - view.swingAt
	if since < 0.28 then
		local u = since / 0.28
		return 2.5 - 1.7 * u, 0.5 - u
	end
	if view.poseId and now < view.poseUntil then
		if view.poseId == "pose_salute" then
			return 2.35, 0.55
		elseif view.poseId == "pose_lever" then
			return 1.4 + math.sin(now * 7) * 0.8, 0
		end
		return 2.7, math.sin(now * 11) * 0.5
	end
	local round = state.round
	local holding = round and round.holds[tostring(view.seat)]
	if holding then
		return 1.1 - math.clamp(holding / Config.Capture.HoldMs, 0, 1) * 0.5, 0
	end
	return if view.weaponId ~= "" then 1.05 else 0, 0
end

function ActorView.poseArms(self: any)
	local now = os.clock()
	for _, view in self.views do
		local shoulder = view.shoulder
		if shoulder and shoulder.Parent then
			local raise, turn = armAngle(self, view, now)
			if raise > 0 then
				shoulder.Transform = CFrame.Angles(raise, 0, turn)
			end
		end
	end
end

-- Positions --------------------------------------------------------------------------------------------------------------

function ActorView.spot(self: any, seat: number): Spot?
	local view: View? = self.views[seat]
	local actor = self.app.state.actors[tostring(seat)]
	if not view or not actor then
		return nil
	end
	local frame: CFrame?
	local lift = 2.5
	if view.bot then
		frame = view.shown
	elseif view.character then
		local root = view.character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			frame = root.CFrame
			lift = 3
		end
	end
	if not frame then
		return nil
	end
	return { seat = seat, at = frame.Position - Vector3.new(0, lift, 0), look = frame.LookVector, alive = actor.alive == true, bot = view.bot }
end

function ActorView.positions(self: any): { Spot }
	local list = {}
	for seat = 1, Config.Session.Seats do
		local spot = self:spot(seat)
		if spot then
			table.insert(list, spot)
		end
	end
	return list
end

local function moveBot(view: View, now: number, dt: number, actor: any)
	local proxy = view.proxy
	if not proxy then
		return
	end
	local target = proxy.CFrame
	local shown = view.shown
	local follow: CFrame
	if not shown or (shown.Position - target.Position).Magnitude > 14 then
		follow = target
	else
		follow = shown:Lerp(target, 1 - math.exp(-dt * 13))
		local moved = (follow.Position - shown.Position) * Vector3.new(1, 0, 1)
		view.speed += (moved.Magnitude / math.max(dt, 1 / 240) - view.speed) * math.min(1, dt * 8)
	end
	view.shown = follow
	local rig = view.rig
	rig.origin = follow * CFrame.new(0, -2.5, 0)
	local stride = math.min(1, view.speed / 12)
	view.walk += dt * (4 + view.speed * 0.55)
	local swing = math.sin(view.walk) * 0.75 * stride
	Factory.bend(rig, "legL", CFrame.Angles(swing, 0, 0))
	Factory.bend(rig, "legR", CFrame.Angles(-swing, 0, 0))
	Factory.bend(rig, "armL", CFrame.Angles(-swing * 0.8, 0, 0))
	local frozen = actor.control == "freeze" or actor.control == "trip"
	Factory.bend(rig, "body", if actor.control == "trip" then CFrame.Angles(1.2, 0, 0) elseif frozen then CFrame.new() else CFrame.Angles(-0.12 * stride, 0, 0))
end

local function placeWeapon(self: any, view: View)
	local weapon = view.weapon
	if not weapon then
		return
	end
	local hand: CFrame?
	if view.bot then
		local rig = view.rig
		if rig and view.shown then
			for index, joint in rig.blueprint.joints do
				if joint.name == "armR" then
					hand = rig.origin * rig.frames[index] * CFrame.new(0.1, -1.35, 0)
				end
			end
		end
	elseif view.character then
		local part = view.character:FindFirstChild("RightHand") or view.character:FindFirstChild("Right Arm")
		if part and part:IsA("BasePart") then
			hand = part.CFrame * CFrame.new(0, if part.Name == "RightHand" then -0.1 else -0.9, 0)
		end
	end
	local actor = self.app.state.actors[tostring(view.seat)]
	local scale = if actor and actor.giant then 1.4 else 1
	local held: CFrame = hand or AWAY
	weapon.rig.origin = if hand and not view.hidden then held * GRIP * CFrame.new(0, 0, -(scale - 1)) else AWAY
end

-- Bubbles, ice and similar shapes that follow someone for as long as the server says the state lasts.
local function auras(self: any, now: number)
	local state = self.app.state
	for seat, view in self.views do
		local actor = state.actors[tostring(seat)]
		if actor and actor.alive then
			local wants: { { key: string, look: any, offset: Vector3, spin: number } } = {}
			if actor.shield then
				table.insert(wants, { key = "shield", look = { shape = Enum.PartType.Ball, size = Vector3.new(7.4, 7.4, 7.4), color = Theme.Mint, material = Enum.Material.ForceField, alpha = 0.2 }, offset = Vector3.new(0, 2.6, 0), spin = 0 })
			end
			if actor.safe then
				table.insert(wants, { key = "safe", look = { shape = Enum.PartType.Ball, size = Vector3.new(7, 7, 7), color = Theme.White, material = Enum.Material.ForceField, alpha = 0.4 }, offset = Vector3.new(0, 2.6, 0), spin = 0 })
			end
			if actor.giant then
				-- Oversized foam mitts and helmet. The body itself stays the same size, because its hit box does.
				for side = -1, 1, 2 do
					table.insert(wants, { key = "giant" .. side, look = { shape = Enum.PartType.Ball, size = Vector3.new(2.8, 2.8, 2.8), color = Theme.Orange, material = Enum.Material.SmoothPlastic, alpha = 0 }, offset = Vector3.new(side * 2.5, 2.6, 0), spin = 1 })
				end
				table.insert(wants, { key = "giantHead", look = { shape = Enum.PartType.Ball, size = Vector3.new(4, 4, 4), color = Theme.Orange, material = Enum.Material.SmoothPlastic, alpha = 0.25 }, offset = Vector3.new(0, 5.4, 0), spin = 1 })
			end
			if actor.control == "freeze" then
				table.insert(wants, { key = "freeze", look = { size = Vector3.new(4, 6, 4), color = Color3.fromRGB(190, 236, 255), material = Enum.Material.Ice, alpha = 0.45 }, offset = Vector3.new(0, 2.8, 0), spin = 0 })
			elseif actor.control == "float" then
				table.insert(wants, { key = "float", look = { shape = Enum.PartType.Ball, size = Vector3.new(3.4, 3.4, 3.4), color = Color3.fromRGB(255, 140, 170), material = Enum.Material.SmoothPlastic, alpha = 0.1 }, offset = Vector3.new(0, 8.4, 0), spin = 0 })
			elseif actor.control then
				table.insert(wants, { key = "daze", look = { shape = Enum.PartType.Cylinder, size = Vector3.new(0.25, 3.2, 3.2), color = Theme.Brass, material = Enum.Material.Neon, alpha = 0.4 }, offset = Vector3.new(0, 6.2, 0), spin = 2 })
			end
			if actor.slow then
				table.insert(wants, { key = "slow", look = { shape = Enum.PartType.Cylinder, size = Vector3.new(0.2, 5, 5), color = Color3.fromRGB(150, 220, 90), material = Enum.Material.SmoothPlastic, alpha = 0.3 }, offset = Vector3.new(0, 0.35, 0), spin = 2 })
			end
			for _, want in wants do
				local id = seat .. want.key
				if now > (self.auras[id] or 0) then
					self.auras[id] = now + 0.22
					local flat = want.look.shape == Enum.PartType.Cylinder
					self.app.fx:spawn(want.look, 0.24, function(): CFrame?
						local spot = self:spot(seat)
						if not spot then
							return nil
						end
						local base = CFrame.lookAt(spot.at, spot.at + Vector3.new(spot.look.X, 0, spot.look.Z) + Vector3.new(1e-4, 0, 0))
						local frame = if want.spin == 1 then base * CFrame.new(want.offset) else CFrame.new(spot.at + want.offset)
						return if flat then frame * CFrame.Angles(0, 0, math.pi / 2) else frame
					end)
				end
			end
		end
	end
end

function ActorView.step(self: any, now: number, dt: number, _parts: { BasePart }, _frames: { CFrame })
	if now >= self.checkAt then
		self.checkAt = now + 0.2
		reconcile(self)
	end
	for _, view in self.views do
		if view.bot then
			local actor = self.app.state.actors[tostring(view.seat)] or {}
			moveBot(view, now, dt, actor)
			local raise, turn = armAngle(self, view, now)
			Factory.bend(view.rig, "armR", CFrame.Angles(raise, 0, turn))
		end
		placeWeapon(self, view)
	end
	auras(self, now)
end

return ActorView
