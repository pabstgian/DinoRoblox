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
local startScreen = controllersFolder:FindFirstChild("ModeSelectController")
if startScreen and startScreen:IsA("ModuleScript") then
	-- Filter the list before counting steps. Skipping only the early Init
	-- would still mount the selector in the regular controller loop.
	local ok, ready = pcall(function()
		local modules = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Modules")
		local source = modules:WaitForChild("DeviceMode", 5)
		if not source or not source:IsA("ModuleScript") then return false end
		local mode = require(source)
		return mode.hasChosen()
	end)
	if ok and ready then
		local index = table.find(children, startScreen)
		if index then table.remove(children, index) end
		startScreen = nil
	end
end
table.sort(children, function(a, b)
	return a.Name < b.Name
end)

-- 19.12.2026: Laden und Starten auf mehrere Bilder verteilen (am Handy sonst ein langer Hänger beim Beitritt).
-- Reihenfolge bleibt gleich: erst alle require, dann alle Init, dann alle Start.
local FRAME_BUDGET = 0.03
local sliceStart = os.clock()
local function breathe()
	if os.clock() - sliceStart > FRAME_BUDGET then
		task.wait()
		sliceStart = os.clock()
	end
end

-- 20.12.2026: Startbildschirm (Handy/PC) zuerst zeigen, der Rest lädt dahinter. "Loaded" (0..1) füllt den Ladebalken.
local totalSteps = math.max(1, #children * 2)
local steps = 0
local function stepDone()
	steps += 1
	script.Parent:SetAttribute("Loaded", math.min(0.99, steps / totalSteps))
end
if startScreen and startScreen:IsA("ModuleScript") then
	local ok, err = pcall(function()
		(require(startScreen) :: any):Init()
	end)
	if not ok then
		warn(`[Client] Startbildschirm fehlgeschlagen: {err}`)
	end
	task.wait()
	sliceStart = os.clock()
end

for _, child in children do
	stepDone()
	if child:IsA("ModuleScript") then
		breathe()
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
	stepDone()
	if type(controller) == "table" and type(controller.Start) == "function" then
		breathe()
		task.spawn(function()
			local ok, err = pcall(controller.Start, controller)
			if not ok then
				warn(`[Client] {entry.name}:Start() fehlgeschlagen: {err}`)
			end
		end)
	end
end

script.Parent:SetAttribute("Loaded", 1)
print(`[Client] {#loaded} Controller geladen.`)
