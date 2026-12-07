--!strict
--[[
	MenuController/Util.luau – kleine Helfer für alle Menü-Fenster (Agent 28).

	Signal: Util.signal() -> { connect = function(fn) -> disconnect, fire = function(...) }  (Aufruf mit Punkt)
]]

local Util = {}

export type Signal = {
	connect: (fn: (...any) -> ()) -> () -> (),
	fire: (...any) -> (),
}

--- Kleines Signal ohne Abhängigkeiten. connect gibt eine Funktion zum Abmelden zurück.
function Util.signal(): Signal
	local listeners: { (...any) -> () } = {}
	local signal: any = {}
	signal.connect = function(fn: (...any) -> ()): () -> ()
		table.insert(listeners, fn)
		return function()
			local index = table.find(listeners, fn)
			if index then
				table.remove(listeners, index)
			end
		end
	end
	signal.fire = function(...: any)
		-- Kopie, damit sich Hörer während des Feuerns abmelden dürfen.
		local copy = table.clone(listeners)
		for _, fn in copy do
			task.spawn(fn, ...)
		end
	end
	return signal :: Signal
end

--- Text aus einer Server-Antwort ({ ok, code, message, error }) oder ein Ersatztext.
function Util.messageOf(response: any, fallback: string?): string
	if type(response) == "table" then
		local message = response.message or response.text
		if type(message) == "string" and message ~= "" then
			return message
		end
	end
	return fallback or "Das hat nicht geklappt. Bitte versuche es noch einmal."
end

--- true, wenn die Server-Antwort `ok = true` hat.
function Util.isOk(response: any): boolean
	return type(response) == "table" and response.ok == true
end

--- Flache Kopie einer Liste.
function Util.copyList<T>(list: { T }): { T }
	return table.clone(list)
end

--- Liste nach Schlüssel-Funktion sortieren (stabil über Index als zweiter Schlüssel).
function Util.sortStable<T>(list: { T }, less: (a: T, b: T) -> boolean)
	local indexed: { { item: T, index: number } } = {}
	for index, item in list do
		indexed[index] = { item = item, index = index }
	end
	table.sort(indexed, function(a, b)
		if less(a.item, b.item) then
			return true
		end
		if less(b.item, a.item) then
			return false
		end
		return a.index < b.index
	end)
	for index, entry in indexed do
		list[index] = entry.item
	end
end

--- Zeit in Sekunden bis zu einer Server-Zeit (workspace:GetServerTimeNow()). Nie negativ.
function Util.secondsUntil(serverTime: number?): number
	if serverTime == nil then
		return 0
	end
	return math.max(0, serverTime - workspace:GetServerTimeNow())
end

--- Jetzt in Server-Zeit.
function Util.serverNow(): number
	return workspace:GetServerTimeNow()
end

--- "vor 3 Min." aus einer Unix-Zeit (os.time-Sekunden des Servers).
function Util.agoText(unixTime: number?): string
	if unixTime == nil or unixTime <= 0 then
		return "noch nie"
	end
	local diff = math.max(0, workspace:GetServerTimeNow() - unixTime)
	if diff < 60 then
		return "gerade eben"
	elseif diff < 3600 then
		return `vor {math.floor(diff / 60)} Min.`
	elseif diff < 86400 then
		return `vor {math.floor(diff / 3600)} Std.`
	end
	return `vor {math.floor(diff / 86400)} T.`
end

--- Ist `uid` in einer Server-Liste "geholt" (Liste von Zahlen, Liste von Strings oder Tabelle mit Schlüssel)?
function Util.hasClaimed(claimed: any, tier: number): boolean
	if type(claimed) ~= "table" then
		return false
	end
	if claimed[tier] == true or claimed[tostring(tier)] == true then
		return true
	end
	for _, value in claimed do
		if value == tier or value == tostring(tier) then
			return true
		end
	end
	return false
end

--- Text kürzen.
function Util.truncate(text: string, maxLength: number): string
	if #text <= maxLength then
		return text
	end
	return string.sub(text, 1, maxLength - 1) .. "…"
end

--- Ersetzt Leerzeichen durch geschützte, damit "Fossilien" nicht von der Zahl getrennt wird.
function Util.amountText(amount: number, unit: string): string
	return `{Util.formatInt(amount)} {unit}`
end

--- Zahl mit Tausendertrenner (gleich wie Kit.fmt.int, aber ohne Kit-Abhängigkeit; Fallback).
function Util.formatInt(value: number): string
	local text = tostring(math.floor(value + 0.5))
	local negative = string.sub(text, 1, 1) == "-"
	if negative then
		text = string.sub(text, 2)
	end
	local out = ""
	local count = 0
	for index = #text, 1, -1 do
		out = string.sub(text, index, index) .. out
		count += 1
		if count % 3 == 0 and index > 1 then
			out = "'" .. out
		end
	end
	return (if negative then "-" else "") .. out
end

return Util
