--!strict
-- Pretend store for Studio and tests. Refuses to exist on live servers.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Skus = require(Shared.Catalogs.Skus)

local MockCommerce = {}

function MockCommerce.ids(): { [string]: number }
	local ids = {}
	for index, sku in Skus.List do
		ids[sku.key] = 900_000 + index
	end
	return ids
end

function MockCommerce.new(envName: string): any
	assert(envName ~= "live", "mock purchases are never available on live servers")
	local ids = MockCommerce.ids()
	local port = {
		owned = {} :: { [string]: boolean },
		failOwnership = false,
		failPrice = false,
		prompts = {} :: { any },
		onPass = nil :: ((number, number) -> ())?,
		onReceipt = nil :: ((any) -> boolean)?,
		serial = 0,
	}
	function port.ownsPass(self: any, userId: number, passId: number): (boolean, boolean)
		if self.failOwnership then
			return false, false
		end
		return true, self.owned[userId .. ":" .. passId] == true
	end
	function port.price(self: any, id: number, _kind: string): (boolean, number?, boolean)
		if self.failPrice then
			return false, nil, false
		end
		for index, sku in Skus.List do
			if ids[sku.key] == id then
				return true, Skus.List[index].suggested, true
			end
		end
		return false, nil, false
	end
	function port.prompt(self: any, userId: number, id: number, kind: string)
		table.insert(self.prompts, { userId = userId, id = id, kind = kind })
		for _, sku in Skus.List do
			if ids[sku.key] == id then
				self:simulate(userId, sku.key)
			end
		end
	end
	function port.simulate(self: any, userId: number, key: string): boolean
		local sku = Skus.get(key)
		if not sku then
			return false
		end
		if sku.kind == "pass" then
			self.owned[userId .. ":" .. ids[key]] = true
			local onPass: ((number, number) -> ())? = self.onPass
			if onPass then
				onPass(userId, ids[key])
			end
			return true
		end
		self.serial += 1
		local onReceipt: ((any) -> boolean)? = self.onReceipt
		return onReceipt ~= nil and onReceipt({ PlayerId = userId, ProductId = ids[key], PurchaseId = "mock-" .. userId .. "-" .. self.serial })
	end
	return port
end

return MockCommerce
