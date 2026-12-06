--!strict
--[[
	Main.client.luau – Einstiegspunkt des Clients (StarterPlayerScripts.Client).

	Lädt alle ModuleScripts im Ordner `Controllers` (Reihenfolge: alphabetisch) und startet sie:
	  1. require() jedes Moduls
	  2. :Init() bei allen (falls vorhanden)
	  3. :Start() bei allen (falls vorhanden), jeweils in eigenem Thread

	Ein Controller ist ein ModuleScript, das eine Tabelle zurückgibt, z. B.:

	    local MyController = {}
	    function MyController:Init() end
	    function MyController:Start() end
	    return MyController

	Der Client zeigt nur an. Alles, was Wert hat, entscheidet der Server.
]]

local controllersFolder = script.Parent:WaitForChild("Controllers", 10)
if not controllersFolder then
	warn("[Client] Ordner 'Controllers' nicht gefunden – nichts zu laden.")
	return
end

local loaded: { { name: string, controller: any } } = {}

local children = controllersFolder:GetChildren()
table.sort(children, function(a, b)
	return a.Name < b.Name
end)

for _, child in children do
	if child:IsA("ModuleScript") then
		local ok, result = pcall(require, child)
		if ok then
			table.insert(loaded, { name = child.Name, controller = result })
		else
			warn(`[Client] Controller '{child.Name}' konnte nicht geladen werden: {result}`)
		end
	end
end

for _, entry in loaded do
	local controller = entry.controller
	if type(controller) == "table" and type(controller.Init) == "function" then
		local ok, err = pcall(controller.Init, controller)
		if not ok then
			warn(`[Client] {entry.name}:Init() fehlgeschlagen: {err}`)
		end
	end
end

for _, entry in loaded do
	local controller = entry.controller
	if type(controller) == "table" and type(controller.Start) == "function" then
		task.spawn(function()
			local ok, err = pcall(controller.Start, controller)
			if not ok then
				warn(`[Client] {entry.name}:Start() fehlgeschlagen: {err}`)
			end
		end)
	end
end

print(`[Client] {#loaded} Controller geladen.`)
