--!strict
--[[
	MonetizationService/Signal.luau – kleines Signal für PassChanged und OwnershipLoaded.

	    local connection = MonetizationService.PassChanged:Connect(function(player, key) ... end)
	    connection:Disconnect()

	Fire ruft jeden Empfänger in einem eigenen Thread auf (task.spawn). Ein Fehler in einem
	Empfänger stoppt weder die anderen noch den Sender.
]]

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

export type Signal = {
	Connect: (self: Signal, handler: (...any) -> ()) -> Connection,
	Once: (self: Signal, handler: (...any) -> ()) -> Connection,
	Fire: (self: Signal, ...any) -> (),
	Wait: (self: Signal) -> ...any,
}

local Signal = {}

function Signal.new(): Signal
	local handlers: { { handler: (...any) -> (), connection: Connection } } = {}
	local self = {} :: any

	local function remove(connection: Connection)
		for i, entry in handlers do
			if entry.connection == connection then
				table.remove(handlers, i)
				break
			end
		end
	end

	function self.Connect(_: any, handler: (...any) -> ()): Connection
		assert(type(handler) == "function", "Signal:Connect erwartet eine Funktion")
		local connection = { Connected = true } :: any
		function connection.Disconnect(conn: Connection)
			if conn.Connected then
				conn.Connected = false
				remove(conn)
			end
		end
		table.insert(handlers, { handler = handler, connection = connection })
		return connection
	end

	function self.Once(signal: Signal, handler: (...any) -> ()): Connection
		local connection: Connection
		connection = signal:Connect(function(...)
			connection:Disconnect()
			handler(...)
		end)
		return connection
	end

	function self.Fire(_: any, ...: any)
		-- Kopie, damit Connect/Disconnect während Fire nichts durcheinanderbringt.
		for _, entry in table.clone(handlers) do
			if entry.connection.Connected then
				task.spawn(entry.handler, ...)
			end
		end
	end

	function self.Wait(signal: Signal): ...any
		local thread = coroutine.running()
		signal:Once(function(...)
			task.spawn(thread, ...)
		end)
		return coroutine.yield()
	end

	return self :: Signal
end

return Signal
