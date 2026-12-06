--!strict
--[[
	Data/Signal.luau – kleines Signal (Ersatz für BindableEvent, ohne Kopieren der Argumente).

	    local signal = Signal.new()
	    local connection = signal:Connect(function(a, b) ... end)
	    signal:Fire(1, 2)
	    connection:Disconnect()

	Fire ruft jeden Empfänger sofort in einem eigenen Thread auf (task.spawn):
	- Der Empfänger läuft bis zu seinem ersten Warten, bevor Fire zurückkehrt.
	- Ein Fehler in einem Empfänger stoppt weder die anderen noch den Sender.
]]

local Signal = {}
Signal.__index = Signal

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

type Entry = {
	handler: (...any) -> (),
	connection: Connection,
}

export type Signal = typeof(setmetatable({} :: { _entries: { Entry } }, Signal))

function Signal.new(): Signal
	return setmetatable({ _entries = {} :: { Entry } }, Signal)
end

function Signal.Connect(self: Signal, handler: (...any) -> ()): Connection
	assert(type(handler) == "function", "Signal:Connect erwartet eine Funktion")
	local entries = self._entries
	local entry: Entry

	local connection: Connection = {
		Connected = true,
		Disconnect = function(connectionSelf: Connection)
			if not connectionSelf.Connected then
				return
			end
			connectionSelf.Connected = false
			local index = table.find(entries, entry)
			if index then
				table.remove(entries, index)
			end
		end,
	}

	entry = { handler = handler, connection = connection }
	table.insert(entries, entry)
	return connection
end

--- Verbindet einen Empfänger, der nur beim nächsten Fire einmal läuft.
function Signal.Once(self: Signal, handler: (...any) -> ()): Connection
	local connection: Connection
	connection = self:Connect(function(...: any)
		connection:Disconnect()
		handler(...)
	end)
	return connection
end

function Signal.Fire(self: Signal, ...: any)
	if #self._entries == 0 then
		return
	end
	-- Kopie: Empfänger dürfen sich während Fire trennen oder neue verbinden.
	local snapshot = table.clone(self._entries)
	for _, entry in snapshot do
		if entry.connection.Connected then
			task.spawn(entry.handler, ...)
		end
	end
end

return Signal
