--!strict
-- Live entry point: picks the environment, builds the map and connects the kernel to Roblox.

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Prefabs = ReplicatedStorage:WaitForChild("Prefabs")
local Remotes = require(Shared.Remotes)
local WorldBuilder = require(Prefabs.WorldBuilder)
local ServerConfig = require(script.Parent.ServerConfig)
local Kernel = require(script.Parent.Kernel)
local MemoryStore = require(script.Parent.Persistence.MemoryStore)
local DataStoreAdapter = require(script.Parent.Adapters.DataStoreAdapter)
local MemoryBoards = require(script.Parent.Adapters.MemoryBoards)
local RobloxCommerce = require(script.Parent.Adapters.RobloxCommerce)
local MockCommerce = require(script.Parent.Adapters.MockCommerce)
local RobloxAnalytics = require(script.Parent.Adapters.RobloxAnalytics)
local RobloxPlatform = require(script.Parent.Adapters.RobloxPlatform)
local RobloxWorld = require(script.Parent.Adapters.RobloxWorld)

local isStudio = RunService:IsStudio()
local envName = ServerConfig.environment(isStudio, game.PlaceId)
local isPrivate = game.PrivateServerId ~= "" and game.PrivateServerOwnerId ~= 0

local root = WorldBuilder.build(Workspace)

-- Remotes ------------------------------------------------------------------------------

local folder = ReplicatedStorage:FindFirstChild(Remotes.Folder)
if folder then
	folder:Destroy()
end
local remoteFolder = Instance.new("Folder")
remoteFolder.Name = Remotes.Folder
local events: { [string]: RemoteEvent } = {}
for _, list in { Remotes.ClientToServer, Remotes.ServerToClient } do
	for _, name in list do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = remoteFolder
		events[name] = remote
	end
end
remoteFolder.Parent = ReplicatedStorage

local net = {}
function net.send(_self: any, userId: number?, name: string, payload: any)
	local remote = events[name]
	if userId == nil then
		remote:FireAllClients(payload)
		return
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		remote:FireClient(player, payload)
	end
end

-- Storage ------------------------------------------------------------------------------

local storeName = ServerConfig.Stores[envName]
local store: MemoryStore.Store
local opsStore: MemoryStore.Store
local boards: any
local opened, problem = pcall(function()
	store = DataStoreAdapter.new(storeName)
	opsStore = DataStoreAdapter.new(storeName .. "_ops")
	boards = DataStoreAdapter.boards(storeName)
	if isStudio then
		-- Studio without API access would fail every load, so it gets a temporary in-memory store.
		local ok = opsStore:get("studio_probe")
		assert(ok, "Studio API access is off")
	end
end)
if not opened then
	if not isStudio then
		error("[STF] data stores are unavailable: " .. tostring(problem))
	end
	warn("[STF] Using temporary in-memory saves for this Studio session: " .. tostring(problem))
	store = MemoryStore.new()
	opsStore = MemoryStore.new()
	boards = MemoryBoards.new()
end

-- Kernel --------------------------------------------------------------------------------

local platform = RobloxPlatform.new()
local mock = if envName == "dev" then MockCommerce.new(envName) else nil
local kernel = Kernel.new({
	env = {
		name = envName,
		private = isPrivate,
		testTools = envName ~= "live",
		language = "ko",
		skuOverride = if mock then MockCommerce.ids() else nil,
	},
	job = if game.JobId ~= "" then game.JobId else "studio-" .. HttpService:GenerateGUID(false):sub(1, 8),
	seed = Random.new():NextInteger(1, 2 ^ 31 - 1),
	clock = {
		now = function(): number
			return math.floor(os.clock() * 1_000)
		end,
		utc = function(): number
			return os.time()
		end,
	},
	store = store,
	opsStore = opsStore,
	boards = boards,
	platform = platform,
	world = RobloxWorld.new(root),
	net = net,
	commerce = mock or RobloxCommerce.new(),
	analytics = RobloxAnalytics.new(isStudio),
	encode = function(value: any): string
		return HttpService:JSONEncode(value)
	end,
	uid = function(): string
		return (string.gsub(HttpService:GenerateGUID(false), "-", ""))
	end,
})

if mock then
	mock.onPass = function(userId: number, passId: number)
		kernel.ctx.commerce:passPromptFinished(userId, passId, true)
	end
	mock.onReceipt = function(receipt: any): boolean
		return kernel.ctx.commerce:processReceipt(receipt)
	end
end

for _, name in Remotes.ClientToServer do
	events[name].OnServerEvent:Connect(function(player: Player, payload: any)
		kernel:message(player.UserId, name, payload)
	end)
end

-- The only receipt handler in the experience.
MarketplaceService.ProcessReceipt = function(info: { [string]: any }): Enum.ProductPurchaseDecision
	local ok, granted = pcall(function(): boolean
		return kernel.ctx.commerce:processReceipt(info :: any)
	end)
	return if ok and granted then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
end
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
	kernel.ctx.commerce:passPromptFinished(player.UserId, passId, purchased)
end)

local function added(player: Player)
	platform:playerJoined(player)
	kernel:playerAdded(player.UserId, player.DisplayName)
end
Players.PlayerAdded:Connect(added)
Players.PlayerRemoving:Connect(function(player: Player)
	kernel:playerRemoving(player.UserId)
	platform:playerLeft(player.UserId)
end)
kernel:start()
for _, player in Players:GetPlayers() do
	task.spawn(added, player)
end

RunService.Heartbeat:Connect(function()
	kernel:step()
end)
task.spawn(function()
	while true do
		task.wait(3)
		platform:revive()
	end
end)
game:BindToClose(function()
	kernel:shutdown()
end)
