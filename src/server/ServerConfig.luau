--!strict
-- Server-only operations settings. Nothing in this file is replicated to clients.
-- Product IDs are 0 until the owner creates them in Creator Dashboard; 0 always means "not for sale".

local ServerConfig = {}

-- Place IDs per environment. Studio is always "dev". A published place that is not listed runs with live
-- protections, so a forgotten entry can never open the test tools.
ServerConfig.Places = {
	stage = {} :: { number },
	live = {} :: { number },
}

ServerConfig.Stores = {
	dev = "stf_dev",
	stage = "stf_stage",
	live = "stf_live",
} :: { [string]: string }

ServerConfig.Skus = {
	dev = { P01 = 0, P02 = 0, P03 = 0, P04 = 0, P05 = 0, P06 = 0, D01 = 0, D02 = 0 },
	stage = { P01 = 0, P02 = 0, P03 = 0, P04 = 0, P05 = 0, P06 = 0, D01 = 0, D02 = 0 },
	live = { P01 = 0, P02 = 0, P03 = 0, P04 = 0, P05 = 0, P06 = 0, D01 = 0, D02 = 0 },
} :: { [string]: { [string]: number } }

-- Products that were sold before and must still be honoured: [productId] = "D01".
ServerConfig.RetiredProducts = {} :: { [number]: string }

ServerConfig.Flags = {
	CentralEnabled = true,
	BotsEnabled = true,
	EventsEnabled = true,
	ArenaEnabled = true,
	TradeEnabled = false,
	StoreEnabled = false,
	PrivateCompetitive = false,
	EconomyReadOnly = false,
	LegendaryCapEnabled = true,
	GoalSeconds = 10, -- experiment A is 10, B is 8; assigned per server, never per player
	MaintenanceUtc = 0, -- start time of a planned stop, 0 for none
} :: { [string]: boolean | number }

ServerConfig.FlagRange = {
	GoalSeconds = { 5, 20 },
	MaintenanceUtc = { 0, 4_102_444_800 },
} :: { [string]: { number } }

-- Server-wide experiments stay off until the owner sets a sample size and a stop rule.
ServerConfig.Experiments = {
	captureGoal = { enabled = false, values = { 10, 8 } },
}

ServerConfig.OpsKey = "flags"
ServerConfig.OpsPollSec = 60

function ServerConfig.environment(isStudio: boolean, placeId: number): string
	if isStudio then
		return "dev"
	end
	if table.find(ServerConfig.Places.stage, placeId) then
		return "stage"
	end
	return "live"
end

return ServerConfig
