-- Shows and changes the operation switches of running servers. Servers pick a change up within a minute.
--
--   lune run tools/ops/flags <universeId> <stage|live>                          show
--   lune run tools/ops/flags <universeId> <stage|live> TradeEnabled=false        show what would change
--   lune run tools/ops/flags <universeId> <stage|live> TradeEnabled=false --yes  change it
--   ... MaintenanceUtc=in:30        planned stop in 30 minutes, MaintenanceUtc=0 cancels it
--
-- The key is read from STF_OPEN_CLOUD_KEY and never printed. Create one that can only read, create and update
-- entries of the data store "stf_live_ops" or "stf_stage_ops". See docs/OWNER_SETUP.md.
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Runtime = require("../../tests/harness/Runtime")

local rt = Runtime.new()
local ServerConfig = rt:server("ServerConfig")
local FlagService = rt:server("Services/FlagService")

local function stop(text)
	print(text)
	process.exit(1)
end

local universe, envName = process.args[1], process.args[2]
if not universe or not string.match(universe, "^%d+$") or not (envName == "stage" or envName == "live") then
	stop("usage: lune run tools/ops/flags <universeId> <stage|live> [Name=value ...] [--yes]")
end
local key = process.env.STF_OPEN_CLOUD_KEY
if not key or key == "" then
	stop("Set STF_OPEN_CLOUD_KEY first.")
end
local base = process.env.STF_OPEN_CLOUD_URL or "https://apis.roblox.com"
local url = `{base}/cloud/v2/universes/{universe}/data-stores/{ServerConfig.Stores[envName]}_ops/entries/{ServerConfig.OpsKey}`

local function call(method, query, body)
	local ok, answer = pcall(net.request, {
		url = url,
		method = method,
		query = query,
		headers = { ["x-api-key"] = key, ["content-type"] = "application/json" },
		body = if body then serde.encode("json", body) else nil,
	})
	if not ok then
		stop("The request did not get through: " .. tostring(answer))
	end
	return answer
end

local answer = call("GET")
if answer.statusCode ~= 200 and answer.statusCode ~= 404 then
	stop(`Roblox answered {answer.statusCode}. 401 means a wrong key, 403 a key without permission for this data store.`)
end
local record = if answer.statusCode == 200 then serde.decode("json", answer.body).value else nil
if type(record) ~= "table" or type(record.version) ~= "number" or type(record.values) ~= "table" then
	record = { version = 0, values = {} }
end

local changes, send = {}, false
for index = 3, #process.args do
	local word = process.args[index]
	if word == "--yes" then
		send = true
	else
		local name, text = string.match(word, "^(%w+)=(.+)$")
		local minutes = text and string.match(text, "^in:(%d+)$")
		local value
		if text == "true" or text == "false" then
			value = text == "true"
		elseif minutes then
			value = os.time() + tonumber(minutes) * 60
		else
			value = tonumber(text)
		end
		if not name or not FlagService.valid(name, value) then
			stop("Not a known switch or not an allowed value: " .. word)
		end
		changes[name] = value
	end
end

local names = {}
for name in ServerConfig.Flags do
	table.insert(names, name)
end
table.sort(names)
print(`{envName}, record version {record.version}`)
for _, name in names do
	local now = record.values[name]
	local line = string.format("  %-20s %s", name, if now == nil then tostring(ServerConfig.Flags[name]) .. " (built in)" else tostring(now))
	print(if changes[name] ~= nil then line .. "  ->  " .. tostring(changes[name]) else line)
end
if next(changes) == nil then
	return
end
if not send then
	print("Nothing was changed. Add --yes to apply.")
	return
end
local values = table.clone(record.values)
for name, value in changes do
	values[name] = value
end
local result = call("PATCH", { allowMissing = "true" }, { value = { version = record.version + 1, values = values } })
if result.statusCode ~= 200 then
	stop(`Roblox answered {result.statusCode}. Nothing was changed.`)
end
print(`Saved as version {record.version + 1}.`)
