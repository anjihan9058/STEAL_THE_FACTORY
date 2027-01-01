--!strict
-- Connects the server-built map to the animated models and spreads building work over many frames.

local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Prefs = require(script.Parent.Parent.Accessibility.Prefs)
local PlotView = require(script.Parent.PlotView)
local CenterView = require(script.Parent.CenterView)
local NodeView = require(script.Parent.NodeView)
local BoardView = require(script.Parent.BoardView)
local Special = require(script.Parent.Parent.Effects.Special)
local Factory = require(game:GetService("ReplicatedStorage"):WaitForChild("Prefabs").ProceduralFactory)

local WorldView = {}
WorldView.__index = WorldView

local BUILD_BUDGET = 0.004 -- seconds per frame

function WorldView.new(app: any, root: Instance)
	local self = setmetatable({
		app = app,
		root = root,
		plots = {} :: { [number]: any },
		jobs = {} :: { () -> () },
		first = 1,
		center = nil :: any,
		nodes = nil :: any,
		boards = nil :: any,
		practiceTurn = 0,
	}, WorldView)
	app.world = self
	app.queue = function(job: () -> ())
		table.insert(self.jobs, job)
	end
	for seat = 1, Config.Session.Seats do
		self.plots[seat] = PlotView.new(app, root, seat)
		local plot = root:WaitForChild("Plots"):WaitForChild("Plot" .. seat)
		local function read()
			local text = plot:GetAttribute("Display")
			if type(text) == "string" then
				local ok, display = pcall(function(): any
					return HttpService:JSONDecode(text)
				end)
				if ok then
					app.state:applyPlot(seat, display)
				end
			end
		end
		plot:GetAttributeChangedSignal("Display"):Connect(read)
		app.state:on("plot", function(changed: number, display: any)
			if changed == seat then
				self.plots[seat]:set(display)
			end
		end)
		read()
	end
	self.center = CenterView.new(app, root)
	self.nodes = NodeView.new(app, root)
	self.boards = BoardView.new(app, root)
	local state = app.state
	state:on("present:specialMade", function(a: any)
		Special.craft(app, a.seat, a.id)
	end)
	state:on("present:skyShow", function(a: any)
		Special.skyShow(app, a.seat, a.ms or 20_000)
	end)
	state:on("present:parade", function(a: any)
		Special.parade(app, a.seat, a.picks or {}, a.ms or 20_000)
	end)
	state:on("present:mined", function(a: any)
		local plot = self.plots[state.seat]
		if plot then
			plot:emptyRock(a.rock, a.ms / 1_000)
		end
	end)
	Prefs.Changed:Connect(function()
		for _, plot in self.plots do
			plot:dress()
		end
	end)
	Prefs.LanguageChanged:Connect(function()
		for _, plot in self.plots do
			plot:dress()
		end
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		self:step(dt)
	end)
	return self
end

function WorldView.step(self: any, dt: number)
	local now = os.clock()
	local started = now
	while self.first <= #self.jobs and os.clock() - started < BUILD_BUDGET do
		local job = self.jobs[self.first]
		self.first += 1
		job()
	end
	if self.first > #self.jobs and self.first > 1 then
		table.clear(self.jobs)
		self.first = 1
	end
	local eye = Workspace.CurrentCamera.CFrame.Position
	for _, plot in self.plots do
		plot:step(now, eye)
	end
	self.app.state:fire("worldTick", now)
	-- My practice lever follows my own hold.
	local plot = self.plots[self.app.state.seat]
	if plot and plot.practice then
		local active = self.app.hold.active
		local pull = if active and active.kind == "practice" then (self.app.hold:progress() or 0) else math.max(0, self.practiceTurn - dt / 0.15)
		if pull ~= self.practiceTurn then
			self.practiceTurn = pull
			Factory.bend(plot.practice, "handle", if pull > 0 then CFrame.Angles(0, 0, math.rad(-55) * pull) else nil)
		end
	end
end

-- How many build jobs are still waiting; the loading screen uses it.
function WorldView.waiting(self: any): number
	return #self.jobs - self.first + 1
end

return WorldView
