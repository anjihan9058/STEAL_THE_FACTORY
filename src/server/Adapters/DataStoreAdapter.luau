--!strict
-- Store port backed by Roblox data stores. Errors are reported as failures and never turned into empty data.

local DataStoreService = game:GetService("DataStoreService")
local MemoryStore = require(script.Parent.Parent.Persistence.MemoryStore)

local DataStoreAdapter = {}

local function budgetFor(kind: Enum.DataStoreRequestType): number
	local ok, value = pcall(function()
		return DataStoreService:GetRequestBudgetForRequestType(kind)
	end)
	return if ok then value else 0
end

-- Waits briefly for request budget instead of piling up queued calls.
local function waitBudget(kind: Enum.DataStoreRequestType)
	local waited = 0
	while budgetFor(kind) < 1 and waited < 6 do
		waited += task.wait(0.5)
	end
end

function DataStoreAdapter.new(name: string): MemoryStore.Store
	local store = DataStoreService:GetDataStore(name)
	local adapter = {}

	function adapter.get(_self: any, key: string): (boolean, any)
		waitBudget(Enum.DataStoreRequestType.GetAsync)
		local ok, value = pcall(function()
			return (store:GetAsync(key))
		end)
		return ok, value
	end

	function adapter.update(_self: any, key: string, transform: (any) -> any): (boolean, any)
		waitBudget(Enum.DataStoreRequestType.UpdateAsync)
		local owner = tonumber(string.match(key, "^u:(%d+)$") or "")
		local ok, value = pcall(function()
			return (
				store:UpdateAsync(key, function(current: any): (any, { number }?, {}?)
					local result = transform(current)
					-- Tagging the record with its owner supports data-removal requests.
					return result, if owner then { owner } else nil, nil
				end)
			)
		end)
		return ok, value
	end

	function adapter.remove(_self: any, key: string): boolean
		waitBudget(Enum.DataStoreRequestType.UpdateAsync)
		return (pcall(function()
			store:RemoveAsync(key)
		end))
	end

	function adapter.budget(_self: any): number
		return budgetFor(Enum.DataStoreRequestType.UpdateAsync)
	end

	return adapter :: any
end

-- Monthly ranking boards.
function DataStoreAdapter.boards(prefix: string): any
	local boards = {}
	local function board(name: string): OrderedDataStore
		return DataStoreService:GetOrderedDataStore(string.sub(prefix .. "_rank_" .. name, 1, 50))
	end
	function boards.add(_self: any, name: string, userId: number, amount: number, absolute: boolean): boolean
		return (pcall(function()
			if absolute then
				board(name):SetAsync(tostring(userId), amount)
			else
				board(name):IncrementAsync(tostring(userId), amount)
			end
		end))
	end
	function boards.top(_self: any, name: string, count: number): { any }?
		local ok, rows = pcall(function()
			local result = {}
			local pages = board(name):GetSortedAsync(false, math.min(100, count))
			for _, entry in pages:GetCurrentPage() :: { any } do
				table.insert(result, { userId = tonumber(entry.key) or 0, score = entry.value })
			end
			return result
		end)
		return if ok then rows else nil
	end
	return boards
end

return DataStoreAdapter
