--!strict
-- One hold button for everything: the central lever, outposts, rocks and the practice lever.
-- Keyboard, gamepad, touch and the tap-to-hold option all end up in press() and release().

local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local WorldLayout = require(Shared.WorldLayout)
local Prefs = require(script.Parent.Parent.Accessibility.Prefs)

local HoldController = {}
HoldController.__index = HoldController

export type Target = {
	kind: string, -- capture | node | mine | practice | desk | kiosk
	id: string,
	index: number,
	needMs: number,
	ready: boolean, -- false: in reach, but nothing to hold right now
	label: string,
}

local STATIONS: { [string]: Vector2 } = { desk = Vector2.new(-22, 19), kiosk = Vector2.new(22, 19) }
local STATION_REACH = 7

function HoldController.new(app: any)
	local self = setmetatable({
		app = app,
		target = nil :: Target?,
		active = nil :: Target?,
		startedAt = 0,
		sentAt = 0,
		held = false, -- the key or button is down
		checkAt = 0,
		retryAt = 0,
		rocks = {} :: { [number]: number }, -- when each rock is ready again
	}, HoldController)
	local state = app.state
	state:on("present:mined", function(a: any)
		self.rocks[a.rock] = os.clock() + a.ms / 1_000
		self:finish("mine", true)
	end)
	state:on("present:practiceDone", function()
		self:finish("practice", true)
	end)
	state:on("owner", function(owner: number)
		if owner == state.seat and owner ~= 0 then
			self:finish("capture", true)
		end
	end)
	state:on("present:refused", function(a: any)
		if a.message == "Capture" or a.message == "Interact" then
			self:cancel(a.code)
		end
	end)
	state:on("present:force", function()
		self:cancel("hit")
	end)
	state:on("present:youDown", function()
		self:cancel("down")
	end)
	RunService.Heartbeat:Connect(function()
		self:step()
	end)
	return self
end

-- What is in reach -----------------------------------------------------------------------------

local function planar(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

function HoldController.find(self: any): Target?
	local app = self.app
	local state = app.state
	local at: Vector3? = app.body:position()
	if not at or not app.body:alive() then
		return nil
	end
	local round = state.round
	if WorldLayout.radius(at.X, at.Z) <= Config.Capture.HoldRadius then
		local pad, best = 1, math.huge
		for index = 1, 4 do
			local x, z = WorldLayout.pad(index)
			local distance = planar(at.X, at.Z, x, z)
			if distance < best then
				pad, best = index, distance
			end
		end
		local open = state:contested() and round.owner ~= state.seat
		return {
			kind = "capture",
			id = "capture",
			index = pad,
			needMs = Config.Capture.HoldMs,
			ready = open,
			label = if round and round.owner == state.seat and state:contested() then "Hold.Owning" elseif open then "Hold.Capture" else "Hold.Wait",
		}
	end
	for index = 1, 3 do
		local x, z = WorldLayout.node(index, state.nodeTurn or 0)
		if planar(at.X, at.Z, x, z) <= Config.Nodes.HoldRadius then
			local node = state.nodes[index]
			local open = node ~= nil and (node.phase == "open" or node.phase == "contest") and node.owner ~= state.seat
			return { kind = "node", id = "node:" .. index, index = index, needMs = Config.Nodes.HoldMs, ready = open, label = if open then "Hold.Node" elseif node and node.owner == state.seat then "Hold.NodeMine" else "Hold.NodeClosed" }
		end
	end
	local seat = state.seat
	if seat == 0 then
		return nil
	end
	local px, pz = WorldLayout.practiceLever(seat)
	if planar(at.X, at.Z, px, pz) <= Config.Capture.HoldRadius then
		return { kind = "practice", id = "practice", index = 1, needMs = Config.Capture.HoldMs, ready = true, label = "Hold.Practice" }
	end
	for rock = 1, Config.World.MineralCount do
		local x, z = WorldLayout.minePosition(seat, rock)
		if planar(at.X, at.Z, x, z) <= Config.Mine.Radius / 2 + 1 then
			local ready = os.clock() >= (self.rocks[rock] or 0)
			return { kind = "mine", id = "mine:" .. rock, index = rock, needMs = Config.Mine.HoldMs, ready = ready, label = if ready then "Hold.Mine" else "Hold.MineEmpty" }
		end
	end
	for kind, offset in STATIONS do
		local x, z = WorldLayout.plotPoint(seat, offset.X, offset.Y)
		if planar(at.X, at.Z, x, z) <= STATION_REACH then
			return { kind = kind, id = kind, index = 1, needMs = 0, ready = true, label = if kind == "desk" then "Hold.Desk" else "Hold.Kiosk" }
		end
	end
	return nil
end

-- Looks again and tells the screen whenever the answer changes, whoever asked.
local function look(self: any): Target?
	local before = self.target
	local target = self:find()
	self.target = target
	local key = if target then target.id .. target.label else ""
	if key ~= (if before then before.id .. before.label else "") then
		self.app.state:fire("holdTarget", target)
	end
	return target
end

-- Input --------------------------------------------------------------------------------------------

local function send(self: any, target: Target, op: string)
	local net = self.app.net
	if target.kind == "capture" then
		net:capture(op, target.index)
	else
		net:interact(target.id, op)
	end
end

-- Starts a hold on whatever is in reach. Also used to resume after a hit or a short lock while the button stays down.
function HoldController.begin(self: any)
	local target = look(self)
	if not target or target.needMs <= 0 or not target.ready then
		return
	end
	local round = self.app.state.round
	if target.kind == "capture" and round and round.lock - (os.clock() - self.app.state.roundAt) * 1_000 > 0 then
		self.retryAt = os.clock() + 0.05
		return
	end
	self.active = target
	self.startedAt = os.clock()
	self.sentAt = os.clock()
	send(self, target, "start")
	self.app.state:fire("holdStart", target)
end

function HoldController.press(self: any)
	if self.held and Prefs.Values.tapHold then
		-- A second tap cancels.
		self:release(true)
		return
	end
	if self.held and self.active then
		return
	end
	local target = look(self)
	if not target then
		return
	end
	if target.kind == "desk" or target.kind == "kiosk" then
		self.app.screens:open(if target.kind == "desk" then "research" else "home")
		return
	end
	self.held = true
	self.retryAt = 0
	self:begin()
	if not self.active then
		self.app.state:fire("holdIdle", target)
	end
end

function HoldController.release(self: any, forced: boolean?)
	if Prefs.Values.tapHold and not forced then
		return
	end
	self.held = false
	local active = self.active
	if active then
		self.active = nil
		send(self, active, "stop")
		self.app.state:fire("holdEnd", active, false, "released")
	end
end

function HoldController.finish(self: any, kind: string, success: boolean)
	local active = self.active
	if active and active.kind == kind then
		self.active = nil
		self.held = false
		self.app.state:fire("holdEnd", active, success, nil)
	end
end

-- The same rules for every input style: a hit ends this second, and the button may start a new one.
function HoldController.cancel(self: any, code: string)
	local active = self.active
	if active then
		self.active = nil
		self.retryAt = os.clock() + 0.25
		if code == "down" or code == "out_of_reach" or code == "timeout" then
			self.held = false
		end
		self.app.state:fire("holdEnd", active, false, code)
	end
end

-- 0..1 for the button, or nil when nothing is held.
function HoldController.progress(self: any): number?
	local active = self.active
	if not active or active.needMs <= 0 then
		return nil
	end
	return math.clamp((os.clock() - self.startedAt) * 1_000 / active.needMs, 0, 1)
end

function HoldController.step(self: any)
	local now = os.clock()
	if now >= self.checkAt then
		self.checkAt = now + 0.1
		local target = look(self)
		local active = self.active
		if active then
			if not target or target.kind ~= active.kind or (active.kind ~= "capture" and target.id ~= active.id) then
				-- Walked away: the server stops on its own, this keeps the button honest.
				send(self, active, "stop")
				self:cancel("out_of_reach")
			elseif (now - self.startedAt) * 1_000 > active.needMs + 1_200 then
				if active.kind == "node" then
					self:finish("node", true)
				else
					self:cancel("timeout")
				end
			end
		end
	end
	if self.held and not self.active and now >= self.retryAt then
		self.retryAt = now + 0.1
		self:begin()
	end
	local active = self.active
	if active and now - self.sentAt >= Config.Capture.KeepAliveMs / 1_000 then
		self.sentAt = now
		send(self, active, "keep")
	end
end

return HoldController
