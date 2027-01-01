--!strict
-- Platform store calls. Every failure is reported as "unknown", never as a price or as ownership.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local RobloxCommerce = {}

function RobloxCommerce.new(): any
	local port = {}
	function port.ownsPass(_self: any, userId: number, passId: number): (boolean, boolean)
		local ok, owned = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(userId, passId)
		end)
		return ok, ok and owned == true
	end
	function port.price(_self: any, id: number, kind: string): (boolean, number?, boolean)
		local ok, info = pcall(function(): any
			return MarketplaceService:GetProductInfoAsync(id, if kind == "pass" then Enum.InfoType.GamePass else Enum.InfoType.Product)
		end)
		if not ok or type(info) ~= "table" then
			return false, nil, false
		end
		return true, info.PriceInRobux, info.IsForSale ~= false
	end
	function port.prompt(_self: any, userId: number, id: number, kind: string)
		local player = Players:GetPlayerByUserId(userId)
		if not player then
			return
		end
		if kind == "pass" then
			MarketplaceService:PromptGamePassPurchase(player, id)
		else
			MarketplaceService:PromptProductPurchase(player, id)
		end
	end
	return port
end

return RobloxCommerce
