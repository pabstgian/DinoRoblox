--!strict
--[[
	Data/Store.luau – Zugriff auf die DataStores mit Wiederholungen, Backoff und Budget-Prüfung.

	- Store.init() entscheidet einmal, ob echte DataStores oder (nur in Studio) der Mock im
	  Arbeitsspeicher benutzt werden, und meldet das deutlich in der Ausgabe.
	- Store.update / Store.get / Store.remove liefern (ok, ergebnisOderFehler) und werfen nie.

	WICHTIG zu UpdateAsync:
	- Die übergebene Funktion darf NICHT warten (kein task.wait, kein weiterer DataStore-Aufruf).
	- Roblox kann sie mehrmals aufrufen (bei gleichzeitigen Schreibern). Sie muss deshalb bei
	  jedem Aufruf nur aus dem alten Wert rechnen und ihre Ergebnis-Variablen jedes Mal neu setzen.
	- Ein Fehler von UpdateAsync heisst NICHT sicher, dass nichts geschrieben wurde. Alle
	  Aufrufer sind so gebaut, dass eine Wiederholung nichts doppelt macht.
]]

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local Config = require(script.Parent.DataConfig)
local MockDataStore = require(script.Parent.MockDataStore)

export type CallOptions = {
	--- Anzahl Versuche (Standard: DataConfig.RetryAttempts).
	attempts: number?,
}

local Store = {}

local initialized = false
local initializing = false
local usingMock = false
local handles: { [string]: any } = {}

--- Ab diesem Zeitpunkt (os.clock) wird nicht mehr wiederholt (Server fährt herunter).
local globalDeadline: number? = nil

local function logInfo(message: string)
	print(`[Data] {message}`)
end

local function logWarn(message: string)
	warn(`[Data] {message}`)
end

---------------------------------------------------------------------------
-- Start: echter Store oder Mock?
---------------------------------------------------------------------------

local function probeLiveStore(): (boolean, string?)
	local lastError: string? = nil
	for attempt = 1, 2 do
		local ok, err = pcall(function()
			local probe = DataStoreService:GetDataStore(Config.ProfileStoreName)
			probe:GetAsync("__studio_probe__")
		end)
		if ok then
			return true, nil
		end
		lastError = tostring(err)
		if attempt < 2 then
			task.wait(1)
		end
	end
	return false, lastError
end

--- Legt fest, welcher Speicher benutzt wird. Wartet beim ersten Aufruf evtl. kurz. Mehrfach aufrufbar.
function Store.init()
	if initialized then
		return
	end
	if initializing then
		while not initialized do
			task.wait()
		end
		return
	end
	initializing = true

	local isStudio = RunService:IsStudio()
	local mode = Config.StudioMode
	local reason = ""

	if isStudio then
		if mode == "mock" then
			usingMock = true
			reason = "DataConfig.StudioMode = \"mock\""
		elseif mode == "live" then
			usingMock = false
		else
			local ok, err = probeLiveStore()
			if not ok then
				usingMock = true
				reason = `DataStore in Studio nicht erreichbar ({err})`
			end
		end
	end

	if usingMock then
		logWarn("==========================================================================")
		logWarn("ACHTUNG: Es wird der MOCK-SPEICHER im Arbeitsspeicher benutzt.")
		logWarn(`Grund: {reason}`)
		logWarn("Spielstände dieser Sitzung werden NICHT dauerhaft gespeichert.")
		logWarn("Echte DataStores in Studio: Spiel veröffentlichen und unter")
		logWarn("Spieleinstellungen > Sicherheit den Studio-Zugriff auf API-Dienste einschalten.")
		logWarn("==========================================================================")
	elseif isStudio then
		local suffix = Config.StudioStoreSuffix
		if type(suffix) == "string" and suffix ~= "" then
			logWarn(`Studio speichert echt, in eigenen Test-Spielständen ("{Config.ProfileStoreName}{suffix}"). Live bleibt unberührt.`)
		else
			logWarn("Studio benutzt die ECHTEN DataStores dieses Spiels (Änderungen bleiben gespeichert).")
		end
	else
		logInfo("DataStores bereit.")
	end

	initialized = true
	initializing = false
end

--- true, wenn der Mock-Speicher benutzt wird (nur in Studio möglich).
function Store.isMock(): boolean
	return usingMock
end

--- Setzt den Zeitpunkt (os.clock), ab dem keine Wiederholungen mehr gestartet werden.
function Store.setGlobalDeadline(deadline: number)
	globalDeadline = deadline
end

function Store.getGlobalDeadline(): number?
	return globalDeadline
end

local function getHandle(storeName: string): any
	local handle = handles[storeName]
	if handle then
		return handle
	end
	if usingMock then
		handle = MockDataStore.new(storeName)
	else
		-- 12.12.2026: in Studio eigener Speicher (DataConfig.StudioStoreSuffix), live bleibt unberührt
		local realName = storeName
		local suffix = Config.StudioStoreSuffix
		if RunService:IsStudio() and type(suffix) == "string" and suffix ~= "" then
			realName ..= suffix
		end
		-- Kann werfen (z. B. Spiel nicht veröffentlicht); der Aufrufer fängt das im pcall.
		handle = DataStoreService:GetDataStore(realName)
	end
	handles[storeName] = handle
	return handle
end

---------------------------------------------------------------------------
-- Budget und Wiederholungen
---------------------------------------------------------------------------

local function pastDeadline(extraSeconds: number): boolean
	local deadline = globalDeadline
	return deadline ~= nil and os.clock() + extraSeconds >= deadline
end

--- Wartet, bis Roblox Budget für diese Anfrage-Art meldet (höchstens BudgetMaxWait).
--- Danach wird in jedem Fall angefragt: Roblox reiht Anfragen über dem Budget selbst ein.
local function waitForBudget(requestType: Enum.DataStoreRequestType)
	if usingMock then
		return
	end
	local startClock = os.clock()
	while true do
		local ok, budget = pcall(function(): number
			return DataStoreService:GetRequestBudgetForRequestType(requestType)
		end)
		if not ok or budget > 0 then
			return
		end
		if os.clock() - startClock >= Config.BudgetMaxWait or pastDeadline(0) then
			return
		end
		task.wait(0.5)
	end
end

local function callWithRetries(
	requestType: Enum.DataStoreRequestType,
	options: CallOptions?,
	request: () -> any
): (boolean, any)
	Store.init()

	local attempts = if options and options.attempts then options.attempts else Config.RetryAttempts
	local lastError: any = "unbekannter Fehler"

	for attempt = 1, attempts do
		waitForBudget(requestType)

		local ok, result = pcall(request)
		if ok then
			return true, result
		end
		lastError = result

		if attempt < attempts then
			local delay = math.min(Config.RetryBaseDelay * 2 ^ (attempt - 1), Config.RetryMaxDelay)
			delay += math.random() * 0.5
			if pastDeadline(delay) then
				break
			end
			task.wait(delay)
		end
	end

	return false, tostring(lastError)
end

---------------------------------------------------------------------------
-- Anfragen
---------------------------------------------------------------------------

--[[
	UpdateAsync mit Wiederholungen.
	`transform(alterWert)` liefert den neuen Wert (und optional die Liste der UserIds),
	oder nil, um nichts zu schreiben. Ergebnisse gibt die Funktion über äussere Variablen zurück.
	Rückgabe: (true, nil) wenn der Aufruf durchlief, sonst (false, Fehlertext).
]]
function Store.update(
	storeName: string,
	key: string,
	transform: (any) -> ...any,
	options: CallOptions?
): (boolean, string?)
	local ok, result = callWithRetries(Enum.DataStoreRequestType.UpdateAsync, options, function(): any
		local handle = getHandle(storeName)
		handle:UpdateAsync(key, transform)
		return nil
	end)
	if ok then
		return true, nil
	end
	return false, result
end

--- GetAsync mit Wiederholungen. Rückgabe: (true, Wert oder nil) oder (false, Fehlertext).
function Store.get(storeName: string, key: string, options: CallOptions?): (boolean, any)
	return callWithRetries(Enum.DataStoreRequestType.GetAsync, options, function(): any
		local handle = getHandle(storeName)
		return handle:GetAsync(key)
	end)
end

--- RemoveAsync mit Wiederholungen. Rückgabe: (true, nil) oder (false, Fehlertext).
function Store.remove(storeName: string, key: string, options: CallOptions?): (boolean, string?)
	local ok, result = callWithRetries(Enum.DataStoreRequestType.SetIncrementAsync, options, function(): any
		local handle = getHandle(storeName)
		handle:RemoveAsync(key)
		return nil
	end)
	if ok then
		return true, nil
	end
	return false, result
end

return Store
