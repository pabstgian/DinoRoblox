--!strict
--[[
	Main.server.luau – Einstiegspunkt des Servers (ServerScriptService.Server).

	Lädt alle ModuleScripts im Ordner `Services` (Reihenfolge: alphabetisch) und startet sie:
	  1. require() jedes Moduls
	  2. :Init() bei allen (falls vorhanden) – hier nur Vorbereitung, andere Services dürfen
	     schon per require() gelesen werden
	  3. :Start() bei allen (falls vorhanden), jeweils in eigenem Thread

	Ein Service ist ein ModuleScript, das eine Tabelle zurückgibt, z. B.:

	    local MyService = {}
	    function MyService:Init() end
	    function MyService:Start() end
	    return MyService

	Fehler in einem Service stoppen die anderen nicht (werden als Warnung ausgegeben).

	Vor den Services (Fehler-Runde C, docs/ABGLEICH.md V2): Dino-ID-Prüfer des Spielstands setzen
	(Data.setDinoIdValidator). Neue Dinos (Data.addDino(s), Data.exchange) und Lexikon-Einträge
	(Data.markLexicon) mit einer ID, die es im Spiel nicht gibt, lehnt der Spielstand dann mit
	"unknownDinoId" ab. Gültig: Hybrid-IDs aus Shared.Data.HybridStats (isHybrid = true); ohne isHybrid
	jede ID aus Shared.Data.DinoStats oder HybridStats (Event-Hybride aus dem Portal, siehe unten).
]]

-- Fehler-Runde C (V2): Dino-ID-Prüfer, bevor ein Service einen Dino anlegen kann.
do
	local ok, err = pcall(function()
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		local GameData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Data") :: ModuleScript) :: any
		local Data = require(script.Parent:WaitForChild("Data") :: ModuleScript) :: any
		local dinoStats = GameData.DinoStats
		local hybridStats = GameData.HybridStats
		Data.setDinoIdValidator(function(dinoId: string, isHybrid: boolean): boolean
			if isHybrid then
				return hybridStats[dinoId] ~= nil
			end
			-- Auch Hybrid-IDs mit isHybrid = false zulassen: DrawService setzt kein isHybrid, und
			-- Config/Limited.luau erlaubt Hybride als Event-Dinos im Portal (Beispiel Rexatops).
			-- Unbekannte IDs bleiben gesperrt (Ziel von V2).
			return dinoStats[dinoId] ~= nil or hybridStats[dinoId] ~= nil
		end)
	end)
	if not ok then
		warn(`[Server] Dino-ID-Prüfer nicht gesetzt (nur Format-Prüfung): {err}`)
	end
end

local servicesFolder = script.Parent:WaitForChild("Services", 10)
if not servicesFolder then
	warn("[Server] Ordner 'Services' nicht gefunden – nichts zu laden.")
	return
end

local loaded: { { name: string, service: any } } = {}

local children = servicesFolder:GetChildren()
table.sort(children, function(a, b)
	return a.Name < b.Name
end)

for _, child in children do
	if child:IsA("ModuleScript") then
		local ok, result = pcall(require, child)
		if ok then
			table.insert(loaded, { name = child.Name, service = result })
		else
			warn(`[Server] Service '{child.Name}' konnte nicht geladen werden: {result}`)
		end
	end
end

for _, entry in loaded do
	local service = entry.service
	if type(service) == "table" and type(service.Init) == "function" then
		local ok, err = pcall(service.Init, service)
		if not ok then
			warn(`[Server] {entry.name}:Init() fehlgeschlagen: {err}`)
		end
	end
end

for _, entry in loaded do
	local service = entry.service
	if type(service) == "table" and type(service.Start) == "function" then
		task.spawn(function()
			local ok, err = pcall(service.Start, service)
			if not ok then
				warn(`[Server] {entry.name}:Start() fehlgeschlagen: {err}`)
			end
		end)
	end
end

print(`[Server] {#loaded} Service(s) geladen.`)
