--!strict
--[[
	Data/MockDataStore.luau – DataStore-Ersatz im Arbeitsspeicher (nur Studio).

	Bildet die benutzten Methoden nach: GetAsync, UpdateAsync, RemoveAsync.
	Werte werden beim Lesen und Schreiben tief kopiert (wie beim echten Store: was im
	Store liegt, teilt keine Tabellen mit dem Spiel).

	NICHTS davon bleibt nach dem Ende der Studio-Sitzung erhalten.

	Zum Testen der Fehlerpfade: DataConfig.MockFailureRate > 0 lässt Anfragen zufällig
	fehlschlagen, die Hälfte davon NACH dem Schreiben (der Aufrufer sieht einen Fehler,
	obwohl gespeichert wurde, genau wie es beim echten Store vorkommen kann).
]]

local Config = require(script.Parent.DataConfig)
local Util = require(script.Parent.Util)

local MockDataStore = {}
MockDataStore.__index = MockDataStore

export type MockDataStore = typeof(setmetatable({} :: { _name: string, _data: { [string]: any } }, MockDataStore))

function MockDataStore.new(name: string): MockDataStore
	return setmetatable({ _name = name, _data = {} :: { [string]: any } }, MockDataStore)
end

local function simulateLatency()
	local latency = Config.MockLatencySeconds
	if latency > 0 then
		task.wait(latency)
	end
end

--- Liefert "before", "after" oder nil (kein simulierter Fehler).
local function rollFailure(): string?
	local rate = Config.MockFailureRate
	if rate > 0 and math.random() < rate then
		return if math.random() < 0.5 then "before" else "after"
	end
	return nil
end

function MockDataStore.GetAsync(self: MockDataStore, key: string): any
	simulateLatency()
	if rollFailure() then
		error(`MockDataStore({self._name}): simulierter Fehler bei GetAsync`)
	end
	return Util.deepCopy(self._data[key])
end

function MockDataStore.UpdateAsync(self: MockDataStore, key: string, transform: (any, any) -> ...any): any
	simulateLatency()
	local failure = rollFailure()
	if failure == "before" then
		error(`MockDataStore({self._name}): simulierter Fehler vor UpdateAsync`)
	end

	-- Ab hier ohne Warten: Lesen, Umwandeln und Schreiben sind zusammen unteilbar.
	local oldValue = Util.deepCopy(self._data[key])
	local newValue = transform(oldValue, nil)
	if newValue ~= nil then
		self._data[key] = Util.deepCopy(newValue)
	end

	if failure == "after" then
		error(`MockDataStore({self._name}): simulierter Fehler nach UpdateAsync (Wert wurde geschrieben)`)
	end
	return Util.deepCopy(self._data[key])
end

function MockDataStore.RemoveAsync(self: MockDataStore, key: string): any
	simulateLatency()
	if rollFailure() == "before" then
		error(`MockDataStore({self._name}): simulierter Fehler bei RemoveAsync`)
	end
	local oldValue = self._data[key]
	self._data[key] = nil
	return oldValue
end

return MockDataStore
