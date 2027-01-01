--!strict
-- In-memory ranking boards for Studio without API access and for tests.

local MemoryBoards = {}

function MemoryBoards.new(): any
	local data: { [string]: { [number]: number } } = {}
	local boards = { data = data }
	function boards.add(_self: any, name: string, userId: number, amount: number, absolute: boolean): boolean
		local board = data[name] or {}
		data[name] = board
		board[userId] = if absolute then amount else (board[userId] or 0) + amount
		return true
	end
	function boards.top(_self: any, name: string, count: number): { any }?
		local rows = {}
		for userId, score in data[name] or {} do
			table.insert(rows, { userId = userId, score = score })
		end
		table.sort(rows, function(a: any, b: any): boolean
			return a.score > b.score
		end)
		while #rows > count do
			table.remove(rows)
		end
		return rows
	end
	return boards
end

return MemoryBoards
