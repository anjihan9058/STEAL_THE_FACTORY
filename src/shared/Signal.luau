--!strict
-- Minimal in-process signal. Handlers run in order; one failing handler never stops the rest.

export type Connection = { Disconnect: (self: Connection) -> () }
export type Signal<T...> = {
	Connect: (self: Signal<T...>, handler: (T...) -> ()) -> Connection,
	Fire: (self: Signal<T...>, T...) -> (),
	count: (self: Signal<T...>) -> number,
}

local Signal = {}
Signal.__index = Signal

function Signal.new(): Signal<...any>
	return setmetatable({ handlers = {} }, Signal) :: any
end

function Signal.Connect(self: any, handler: (...any) -> ()): Connection
	local record = { handler = handler }
	table.insert(self.handlers, record)
	return {
		Disconnect = function()
			local index = table.find(self.handlers, record)
			if index then
				table.remove(self.handlers, index)
			end
		end,
	} :: any
end

function Signal.Fire(self: any, ...: any)
	for _, record in table.clone(self.handlers) do
		local ok, message = xpcall(record.handler, debug.traceback, ...)
		if not ok then
			warn("[STF] signal handler failed: " .. tostring(message))
		end
	end
end

function Signal.count(self: any): number
	return #self.handlers
end

return Signal
