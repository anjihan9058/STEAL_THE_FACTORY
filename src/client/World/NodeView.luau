--!strict
-- The three outposts and the personal coins of the coin rain.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Prefabs = game:GetService("ReplicatedStorage"):WaitForChild("Prefabs")
local Config = require(Shared.Config)
local WorldLayout = require(Shared.WorldLayout)
local Format = require(Shared.Format)
local Locale = require(Shared.Locale)
local AssetAdapters = require(Prefabs.AssetAdapters)
local Factory = require(Prefabs.ProceduralFactory)
local Ui = require(script.Parent.Parent.Ui.Ui)

local Theme = Ui.Theme
local NodeView = {}
NodeView.__index = NodeView

local NAMES = { economy = "Node.Economy", gear = "Node.Gear", research = "Node.Research" }

local function frameFor(index: number, turn: number): CFrame
	local x, z = WorldLayout.node(index, turn)
	return CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(0, 0, 0))
end

function NodeView.new(app: any, root: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "NodeView"
	folder.Parent = app.worldFolder
	local turn: number = (root:GetAttribute("NodeTurn") :: number?) or 0
	local self = setmetatable({
		app = app,
		root = root,
		folder = folder,
		nodes = {} :: { any },
		turn = turn,
		coins = {} :: { [number]: { x: number, z: number, born: number } },
		stepAt = 0,
	}, NodeView)
	for index = 1, 3 do
		local rig = AssetAdapters.build("landmark", "Node" .. index, nil, frameFor(index, turn))
		local entry = app.animator:add(rig, folder, { reach = 20 })
		local gui = Instance.new("BillboardGui")
		gui.Name = "NodeLabel" .. index
		gui.Size = UDim2.fromOffset(150, 46)
		gui.StudsOffsetWorldSpace = Vector3.new(0, 11, 0)
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		gui.MaxDistance = 90
		gui.Adornee = rig.parts[1]
		gui.Parent = app.tagGui
		self.nodes[index] = {
			rig = rig,
			entry = entry,
			gui = gui,
			name = Ui.text(gui, "", UDim2.new(1, 0, 0, 20), nil, { px = 16, align = "center", bold = true, stroke = true }),
			line = Ui.text(gui, "", UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 21), { px = 15, align = "center", stroke = true }),
			turn = 0,
		}
	end
	root:GetAttributeChangedSignal("NodeTurn"):Connect(function()
		self:rotate((root:GetAttribute("NodeTurn") :: number?) or 0)
	end)
	local state = app.state
	state:on("present:coinDrop", function(a: any)
		self:drop(a)
	end)
	state:on("present:coinTaken", function(a: any)
		self:take(a)
	end)
	state:on("present:coinRainEnd", function()
		self.coins = {}
	end)
	state:on("present:nodeWon", function(a: any)
		local x, z = WorldLayout.node(a.node, self.turn :: number)
		app.fx:ring(Vector3.new(x, 0.3, z), Config.Nodes.KeepRadius, Ui.seatColor(a.seat), 0.7)
		app.fx:burst(Vector3.new(x, 4, z), { Ui.seatColor(a.seat), Theme.Brass }, 20, 9)
	end)
	app.animator:onStep(function(now: number)
		self:step(now)
	end)
	return self
end

function NodeView.rotate(self: any, turn: number)
	self.turn = turn
	for index, node in self.nodes do
		node.rig.origin = frameFor(index, turn)
		Factory.arrive(node.rig, os.clock())
	end
end

-- Coins only exist on the screen of the person they belong to.
function NodeView.drop(self: any, a: any)
	local born = os.clock()
	self.coins[a.id] = { x = a.x, z = a.z, born = born }
	self.app.fx:spawn({ shape = Enum.PartType.Cylinder, size = Vector3.new(0.3, 1.8, 1.8), color = Theme.Brass, material = Enum.Material.Metal }, 31, function(part: Part, _u: number, t: number): CFrame?
		if not self.coins[a.id] then
			part.Transparency = 1
			return CFrame.new(0, -500, 0)
		end
		part.Transparency = 0
		local height = math.max(1.4, 26 - t * 34)
		return CFrame.new(a.x, height + math.sin(t * 3) * 0.2, a.z) * CFrame.Angles(0, t * 3, 0)
	end)
end

function NodeView.take(self: any, a: any)
	local coin = self.coins[a.id]
	if coin then
		self.coins[a.id] = nil
		self.app.fx:popup(Vector3.new(coin.x, 3, coin.z), "+" .. Format.group(a.coins), Theme.Brass)
		self.app.sound:play("coin")
	end
end

function NodeView.step(self: any, now: number)
	if now < self.stepAt then
		return
	end
	self.stepAt = now + 0.1
	local state = self.app.state
	local at: Vector3? = self.app.body:position()
	for index, node in self.nodes do
		local data = state.nodes[index]
		if data then
			Ui.setText(node.name, Locale.t(NAMES[data.kind] or "Node.Economy"))
			local owner = data.owner or 0
			local line, tint
			if data.phase == "paused" then
				line, tint = Locale.t("Node.Paused"), Theme.Muted
			elseif data.phase == "cooldown" then
				line, tint = if data.left > 0 then Locale.t("Node.Cooldown", { s = math.ceil(data.left / 1_000) }) else Locale.t("Node.Soon"), Theme.Muted
			elseif owner > 0 then
				local left = math.max(0, Config.Nodes.WinMs - data.streak)
				line, tint = Locale.t("Node.Held", { seat = owner, s = Format.seconds(left) }), Ui.seatColor(owner)
			else
				line, tint = Locale.t("Node.Open"), Theme.Mint
			end
			Ui.setText(node.line, line, tint)
			-- From far away only the name, so the centre stays readable.
			local near = if at then (Vector3.new(at.X, 0, at.Z) - node.rig.origin.Position).Magnitude < 48 else false
			Ui.show(node.line, near)
			-- The outpost lever follows the local hold.
			local active = self.app.hold.active
			local pull = if active and active.kind == "node" and active.index == index then (self.app.hold:progress() or 0) elseif owner > 0 then 1 else 0
			if pull ~= node.turn then
				node.turn = pull
				Factory.bend(node.rig, "handle", if pull > 0 then CFrame.Angles(0, 0, math.rad(-55) * pull) else nil)
			end
		end
	end
end

return NodeView
