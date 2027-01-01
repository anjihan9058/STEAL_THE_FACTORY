--!strict
-- Network contract: names, directions and payload schemas. Validation is shared so tests can attack it directly.

local Config = require(script.Parent.Config)

local Remotes = {}

Remotes.Folder = "STFRemotes"
Remotes.ClientToServer = { "Capture", "Attack", "Manage", "Trade", "Interact", "Snapshot" } :: { string }
Remotes.ServerToClient = { "RoundDelta", "PrivateDelta", "Presentation" } :: { string }

type Rule = { kind: string, optional: boolean?, min: number?, max: number?, len: number?, oneOf: { [string]: boolean }?, each: Rule?, whole: boolean? }

local function set(list: { string }): { [string]: boolean }
	local out = {}
	for _, key in list do
		out[key] = true
	end
	return out
end

Remotes.ManageOps = {
	"place", "unplace", "buySlot", "buyEfficiency", "buyStorage", "directCraft", "shardCraft", "recipeCraft", "evolve", "mutate",
	"recycle", "recycleInbox", "claimInbox", "favorite", "buyShards", "rebirth", "track", "craftGoal", "buyCosmetic", "equip",
	"setting", "practice", "recall", "recallCancel", "arenaLoadout", "arenaJoin", "arenaLeave", "arenaWatch", "ticketUse",
	"promptSku", "shopOpen", "shopPreview", "sortPreset", "ranking", "gearChoice", "tutorial", "ready", "qa",
} :: { string }

local Schemas: { [string]: { [string]: Rule } } = {
	Capture = {
		op = { kind = "string", oneOf = set({ "start", "keep", "stop", "release" }) },
		roundId = { kind = "string", len = 64 },
		padId = { kind = "number", min = 1, max = 4, whole = true },
		seq = { kind = "number", min = 0, max = 2 ^ 40, whole = true },
	},
	Attack = {
		slot = { kind = "string", oneOf = set({ "bat", "weapon", "tool" }) },
		aimUnit = { kind = "Vector3" },
		seq = { kind = "number", min = 0, max = 2 ^ 40, whole = true },
		roundId = { kind = "string", len = 64 },
	},
	Manage = {
		requestId = { kind = "string", len = 40 },
		op = { kind = "string", oneOf = set(Remotes.ManageOps) },
		uidList = { kind = "list", optional = true, max = Config.Net.MaxUids, each = { kind = "string", len = 64 } },
		slot = { kind = "number", optional = true, min = 1, max = Config.Economy.MaxSlots, whole = true },
		recipeId = { kind = "string", optional = true, len = 40 },
		inventoryRev = { kind = "number", optional = true, min = 0, max = 2 ^ 40, whole = true },
		key = { kind = "string", optional = true, len = 40 },
		value = { kind = "scalar", optional = true, len = 40 },
		amount = { kind = "number", optional = true, min = 1, max = 1_000, whole = true },
	},
	Trade = {
		tradeId = { kind = "string", optional = true, len = 64 },
		revision = { kind = "number", optional = true, min = 0, max = 1e9, whole = true },
		op = { kind = "string", oneOf = set({ "request", "accept", "decline", "offer", "confirm", "finalize", "cancel", "block", "unblock" }) },
		uids = { kind = "list", optional = true, max = Config.Trade.MaxItems, each = { kind = "string", len = 64 } },
		target = { kind = "number", optional = true, min = -1e9, max = 2 ^ 50, whole = true },
	},
	Interact = {
		nodeId = { kind = "string", len = 24 },
		action = { kind = "string", oneOf = set({ "start", "keep", "stop", "pick" }) },
		seq = { kind = "number", min = 0, max = 2 ^ 40, whole = true },
	},
	Snapshot = {
		lastRev = { kind = "number", min = 0, max = 2 ^ 40, whole = true },
	},
}
Remotes.Schemas = Schemas

local function finite(value: number): boolean
	return value == value and value > -math.huge and value < math.huge
end

local check: (rule: Rule, value: any) -> boolean
function check(rule: Rule, value: any): boolean
	if value == nil then
		return rule.optional == true
	end
	local kind = rule.kind
	if kind == "string" then
		if type(value) ~= "string" or #value > (rule.len or Config.Net.MaxString) then
			return false
		end
		return rule.oneOf == nil or rule.oneOf[value] == true
	elseif kind == "number" then
		if type(value) ~= "number" or not finite(value) then
			return false
		end
		if rule.whole and value ~= math.floor(value) then
			return false
		end
		return value >= (rule.min or -math.huge) and value <= (rule.max or math.huge)
	elseif kind == "scalar" then
		if type(value) == "boolean" then
			return true
		end
		if type(value) == "number" then
			return finite(value)
		end
		return type(value) == "string" and #value <= (rule.len or Config.Net.MaxString)
	elseif kind == "Vector3" then
		if typeof(value) ~= "Vector3" then
			return false
		end
		local v = value :: Vector3
		if not (finite(v.X) and finite(v.Y) and finite(v.Z)) then
			return false
		end
		local magnitude = v.Magnitude
		return magnitude > 0.5 and magnitude < 1.5
	elseif kind == "list" then
		if type(value) ~= "table" then
			return false
		end
		local count = 0
		for key, entry in value do
			count += 1
			if type(key) ~= "number" or count > (rule.max or 1) or not check(rule.each :: Rule, entry) then
				return false
			end
		end
		return count == #value
	end
	return false
end

-- Returns a clean copy holding only known fields, or nil with the first bad field name.
function Remotes.validate(name: string, payload: any): ({ [string]: any }?, string?)
	local schema = Schemas[name]
	if not schema then
		return nil, "unknown_message"
	end
	if type(payload) ~= "table" then
		return nil, "not_a_table"
	end
	local seen = 0
	for key in payload do
		seen += 1
		if seen > 16 or type(key) ~= "string" or schema[key] == nil then
			return nil, "unknown_field"
		end
	end
	local clean: { [string]: any } = {}
	for field, rule in schema do
		local value = payload[field]
		if not check(rule, value) then
			return nil, field
		end
		clean[field] = value
	end
	return clean, nil
end

return Remotes
