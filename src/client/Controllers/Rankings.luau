--!strict
-- One copy of each monthly ranking for every screen and board, refreshed no faster than the server cache.

local Rankings = {}
Rankings.__index = Rankings

local REFRESH = 300
local RETRY = 20

function Rankings.new(app: any)
	return setmetatable({ app = app, rows = {} :: { [string]: { any } }, askAt = {} :: { [string]: number } }, Rankings)
end

-- Returns what is known now (nil while the first answer is on its way) and asks for news when it is due.
function Rankings.get(self: any, board: string): { any }?
	local now = os.clock()
	if now >= (self.askAt[board] or 0) and self.app.state.ready then
		self.askAt[board] = now + RETRY
		self.app.net:manage("ranking", { key = board }, function(ok: boolean, _code: string?, data: any)
			if ok and data then
				self.rows[board] = data.rows
				self.askAt[board] = os.clock() + REFRESH
				self.app.state:fire("names")
			end
		end)
	end
	return self.rows[board]
end

return Rankings
