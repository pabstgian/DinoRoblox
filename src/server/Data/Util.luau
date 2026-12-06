--!strict
--[[
	Data/Util.luau – Hilfsfunktionen des Spielstand-Dienstes (keine Roblox-Zustände, keine Wartezeiten).
]]

local HttpService = game:GetService("HttpService")

local Util = {}

local MAX_DEPTH = 32

--- Tiefe Kopie einer JSON-artigen Tabelle (ohne Metatabellen, ohne Zyklen).
function Util.deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = Util.deepCopy(item)
	end
	return copy
end

--- Neue, weltweit eindeutige ID: 32 Hex-Zeichen (aus einer GUID).
function Util.newId(): string
	local guid = HttpService:GenerateGUID(false)
	local compact = string.gsub(guid, "%-", "")
	return string.lower(compact)
end

--- true für ganze Zahlen im sicheren Bereich (kein NaN, kein Unendlich).
function Util.isInteger(value: any): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and math.abs(value) <= 9007199254740991
end

--- true für endliche Zahlen (kein NaN, kein Unendlich).
function Util.isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

--- true für IDs: nur Buchstaben, Ziffern und Unterstrich, 1..maxLength Zeichen.
function Util.isIdString(value: any, maxLength: number): boolean
	return type(value) == "string"
		and #value >= 1
		and #value <= maxLength
		and string.match(value, "^[%w_]+$") ~= nil
end

--- Anzahl Einträge einer Tabelle (Liste oder Wörterbuch).
function Util.countKeys(value: { [any]: any }): number
	local count = 0
	for _ in value do
		count += 1
	end
	return count
end

--- true, wenn die Tabelle eine Liste 1..n ohne Lücken und ohne weitere Schlüssel ist (auch leer).
function Util.isArray(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	return Util.countKeys(value) == #value
end

---------------------------------------------------------------------------
-- Speicherbare Kopie
---------------------------------------------------------------------------

local function describePath(stack: { string }): string
	return table.concat(stack, ".")
end

local function sanitizeInto(value: any, stack: { string }, issues: { string }): any
	local valueType = type(value)

	if valueType == "string" then
		if utf8.len(value) == nil then
			table.insert(issues, `{describePath(stack)}: ungültiges UTF-8, durch leeren Text ersetzt`)
			return ""
		end
		return value
	elseif valueType == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			table.insert(issues, `{describePath(stack)}: NaN/Unendlich, durch 0 ersetzt`)
			return 0
		end
		return value
	elseif valueType == "boolean" then
		return value
	elseif valueType == "table" then
		if #stack > MAX_DEPTH then
			table.insert(issues, `{describePath(stack)}: zu tief verschachtelt, weggelassen`)
			return nil
		end

		local length = #value
		local count = 0
		for _ in value do
			count += 1
		end

		local copy: { [any]: any } = {}
		if length > 0 and count == length then
			-- Liste
			for index = 1, length do
				table.insert(stack, tostring(index))
				local item = sanitizeInto(value[index], stack, issues)
				table.remove(stack)
				if item ~= nil then
					table.insert(copy, item)
				end
			end
		else
			-- Wörterbuch (oder gemischte Tabelle: Zahlen-Schlüssel werden zu Text)
			for key, item in value do
				local keyType = type(key)
				local newKey: string
				if keyType == "string" then
					newKey = key
				elseif keyType == "number" then
					newKey = tostring(key)
					table.insert(issues, `{describePath(stack)}: Zahlen-Schlüssel {newKey} in Text umgewandelt`)
				else
					table.insert(issues, `{describePath(stack)}: Schlüssel vom Typ {keyType} weggelassen`)
					continue
				end
				if utf8.len(newKey) == nil then
					table.insert(issues, `{describePath(stack)}: Schlüssel mit ungültigem UTF-8 weggelassen`)
					continue
				end
				table.insert(stack, newKey)
				local newItem = sanitizeInto(item, stack, issues)
				table.remove(stack)
				if newItem ~= nil then
					copy[newKey] = newItem
				end
			end
		end
		return copy
	end

	table.insert(issues, `{describePath(stack)}: Typ {typeof(value)} ist nicht speicherbar, weggelassen`)
	return nil
end

--[[
	Erstellt eine tiefe Kopie, die sicher als JSON in einen DataStore passt.
	Nicht speicherbare Werte werden repariert oder weggelassen und in `issues` gemeldet
	(ein einzelnes kaputtes Feld darf nie das Speichern des ganzen Profils verhindern).
]]
function Util.sanitizeCopy(value: any, rootName: string, issues: { string }): any
	return sanitizeInto(value, { rootName }, issues)
end

---------------------------------------------------------------------------
-- Reconcile
---------------------------------------------------------------------------

--[[
	Ergänzt in `target` alle Felder, die in `template` vorkommen, aber fehlen (tiefe Kopie
	des Standardwerts). Vorhandene Werte werden NIE überschrieben.
	Hat ein vorhandener Wert einen anderen Typ als im Template, wird das als Fehler in
	`errors` gemeldet und nichts geändert (der Aufrufer bricht das Laden ab).
]]
function Util.reconcile(target: any, template: any, path: string, errors: { string })
	for key, templateValue in template do
		local current = target[key]
		if current == nil then
			target[key] = Util.deepCopy(templateValue)
		elseif type(current) ~= type(templateValue) then
			table.insert(
				errors,
				`{path}.{tostring(key)}: erwartet {type(templateValue)}, gefunden {type(current)}`
			)
		elseif type(templateValue) == "table" then
			Util.reconcile(current, templateValue, `{path}.{tostring(key)}`, errors)
		end
	end
end

return Util
