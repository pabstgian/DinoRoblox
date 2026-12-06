--!strict
--[[
	BattleService/Signal.luau – kleines Signal ohne Instanzen (kein BindableEvent, kein Kopieren
	der Argumente).

	    local signal = Signal.new()
	    local connection = signal:Connect(function(battleId, result) end)
	    signal:Fire(battleId, result)
	    connection:Disconnect()

	Fire ruft jeden Empfänger in einem eigenen Thread auf (task.spawn). Ein Fehler oder ein
	Warten in einem Empfänger hält weder die anderen noch den Sender auf.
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

function Signal.Fire(self: Signal, ...: any)
	if #self._entries == 0 then
		return
	end
	local snapshot = table.clone(self._entries)
	for _, entry in snapshot do
		if entry.connection.Connected then
			task.spawn(entry.handler, ...)
		end
	end
end

return Signal
