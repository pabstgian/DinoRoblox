--!strict
--[[
	MenuController/Remotes.luau – sicherer Zugang zu den Server-Remotes (Agent 28).

	Der Client-`Net` wartet bis zu 30 s auf ein Remote und bricht dann mit einem Fehler ab (assert). Fehlt ein Dienst
	(noch nicht gebaut), darf das Menü nicht abstürzen. Darum läuft jeder Zugriff in pcall, und ein fehlendes Remote
	wird für `RETRY_AFTER_SECONDS` als "fehlt" gemerkt (kein neues 30-s-Warten bei jedem Klick).

	Nur ueber diese Funktionen reden die Fenster mit dem Server (Net: ReplicatedStorage.Shared.Net).

	    Remotes.listen("Inventory", "Update", function(snapshot) ... end)   -- im Hintergrund, blockiert nie
	    local ok, result = Remotes.invoke("Trade", "GetState")              -- ok = Aufruf ohne Fehler; result = Antwort
	    local sent = Remotes.fire("Inventory", "Sell", { uid })
	    local ok, a, b, c = Remotes.invoke("Companion", "Equip", uid)         -- mehrere Rückgabewerte
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net") :: ModuleScript)

local Remotes = {}

---------------------------------------------------------------------------
-- Offene Werte
---------------------------------------------------------------------------
local SETTINGS = {
	--- Wartezeit, bis ein als "fehlt" gemerktes Remote erneut versucht wird (Sekunden).
	retryAfterSeconds = 45,
}

local cache: { [string]: Instance } = {}
local failedAt: { [string]: number } = {}

local function lookup(kind: string, system: string, name: string): Instance?
	local key = `{kind}:{system}.{name}`
	local cached = cache[key]
	if cached ~= nil and cached.Parent ~= nil then
		return cached
	end
	local failed = failedAt[key]
	if failed ~= nil and os.clock() - failed < SETTINGS.retryAfterSeconds then
		return nil
	end
	-- STUDIO-TEST: Net.event/Net.func warten bis zu 30 s und werfen dann einen Fehler (pcall fängt ihn).
	local ok, remote = pcall(function()
		if kind == "event" then
			return Net.event(system, name)
		end
		return Net.func(system, name)
	end)
	if ok and remote ~= nil then
		cache[key] = remote :: Instance
		failedAt[key] = nil
		return remote :: Instance
	end
	failedAt[key] = os.clock()
	warn(`[Menü] Remote {system}.{name} nicht gefunden (Dienst fehlt?)`)
	return nil
end

--- RemoteEvent holen (kann bis zu 30 s warten, darum nur in task.spawn oder über `listen`).
function Remotes.event(system: string, name: string): RemoteEvent?
	return lookup("event", system, name) :: RemoteEvent?
end

--- RemoteFunction holen.
function Remotes.func(system: string, name: string): RemoteFunction?
	return lookup("func", system, name) :: RemoteFunction?
end

--- Hört im Hintergrund auf ein RemoteEvent (Server -> Client). Blockiert nie. Rückgabe: nichts.
function Remotes.listen(system: string, name: string, handler: (...any) -> ())
	task.spawn(function()
		local remote = lookup("event", system, name) :: RemoteEvent?
		if remote == nil then
			return
		end
		remote.OnClientEvent:Connect(function(...)
			local ok, err = pcall(handler, ...)
			if not ok then
				warn(`[Menü] Fehler im Handler von {system}.{name}: {err}`)
			end
		end)
	end)
end

--- RemoteFunction aufrufen. Rückgabe: (ok, ...Antworten). `ok = false` wenn das Remote fehlt oder der Aufruf scheitert.
--- Wartet auf die Antwort (nur in task.spawn oder in Klick-Handlern benutzen, nie im Aufbau eines Fensters).
function Remotes.invoke(system: string, name: string, ...: any): (boolean, any, any, any)
	local remote = lookup("func", system, name) :: RemoteFunction?
	if remote == nil then
		return false, nil, nil, nil
	end
	local results = table.pack(pcall(remote.InvokeServer, remote, ...))
	if not results[1] then
		warn(`[Menü] {system}.{name} fehlgeschlagen: {results[2]}`)
		return false, nil, nil, nil
	end
	return true, results[2], results[3], results[4]
end

--- RemoteEvent zum Server feuern. Rückgabe: false, wenn das Remote fehlt.
function Remotes.fire(system: string, name: string, ...: any): boolean
	local remote = lookup("event", system, name) :: RemoteEvent?
	if remote == nil then
		return false
	end
	local ok, err = pcall(remote.FireServer, remote, ...)
	if not ok then
		warn(`[Menü] {system}.{name} senden fehlgeschlagen: {err}`)
	end
	return ok
end

return Remotes
