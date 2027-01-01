--!strict
-- Player names for ranking rows. Lookups are cached and never block the screen.

local Players = game:GetService("Players")

local Names = {}
Names.__index = Names

function Names.new(app: any)
	return setmetatable({ app = app, known = {} :: { [number]: string }, asked = {} :: { [number]: boolean } }, Names)
end

function Names.get(self: any, userId: number): string
	local known = self.known[userId]
	if known then
		return known
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		self.known[userId] = player.DisplayName
		return player.DisplayName
	end
	if not self.asked[userId] then
		self.asked[userId] = true
		task.spawn(function()
			local ok, name = pcall(function(): string
				return Players:GetNameFromUserIdAsync(userId)
			end)
			self.known[userId] = if ok and type(name) == "string" then name else "#" .. tostring(userId)
			self.app.state:fire("names")
		end)
	end
	return "…"
end

return Names
