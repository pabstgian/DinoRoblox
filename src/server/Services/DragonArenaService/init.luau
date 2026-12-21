--!strict
--[[
	DragonArenaService – macht die Drachenwelt benutzbar (19.12.2026, Wunsch des Nutzers: "mache alle Maps bei der
	Drachenarena, schaue, dass alles funktioniert, mit der gleichen UI von allem").

	1. Kampfböden: fehlt in einem Set der Boden der Arena, baut ihn das Kind-Modul Builder nach (sonst im Place
	   gespeichert). Betreten kann man die Arena nicht (Teleport-Platten am 21.12.2026 auf Wunsch entfernt).
	2. Echte Stationen statt Attrappen: ensure(setId) ersetzt beim ersten Besuch die Deko-Kopien (Eier, Fusion, Tafeln,
	   Park, Kampf-Pult) durch dieselben Bauten wie in der Haupt-Lobby (MapService/Regions: Stations, Fuser), in den
	   Farben des Sets (SkyWorldBuilder.buildStations, STATION_LOOK). Das Rück-Portal in der Mitte bleibt stehen. Darum
	   gelten dieselben Schilder, Preise, Prompts und Fenster. Nur zur Laufzeit, Ordner Workspace.DrachenweltStationen.
	3. Kämpfe: Der Client kopiert für private Kämpfe die Drachenarena (BattleUIController/PrivateArena), solange der
	   Spieler das Attribut InDrachenwelt hat. Hier ist dafür nichts nötig.

	ensure() ruft TimeMachineService.travelToSky auf.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Sky: any = require(ConfigFolder:WaitForChild("MapLook"):WaitForChild("SkyWorld") :: ModuleScript)

local mapFolder = script.Parent:WaitForChild("MapService")
local Builder: any = require(script:WaitForChild("Builder") :: ModuleScript)
local ZFix: any = require(mapFolder:WaitForChild("ZFix") :: ModuleScript)

local DragonArenaService = {}

--- Attrappen, die ensure() entfernt: Attribut Attrappe (SkyWorldBuilder), dazu Namen aus älteren Ständen.
local FAKE_PREFIX = { "Fuser", "Board", "Park", "Terminal", "Shop" }

local built: { [string]: boolean } = {}

local function setFolder(setId: string): Instance?
	local root = Workspace:FindFirstChild(Sky.folderName)
	return if root then root:FindFirstChild(setId) else nil
end

local function runtimeRoot(): Folder
	local root = Workspace:FindFirstChild("DrachenweltStationen")
	if root == nil then
		root = Instance.new("Folder");
		(root :: Folder).Name = "DrachenweltStationen";
		(root :: Folder).Parent = Workspace
	end
	return root :: Folder
end

---------------------------------------------------------------------------
-- Arena-Böden
---------------------------------------------------------------------------

--- 21.12.2026 (Wunsch des Nutzers): Die Teleport-Platten zur Drachenarena sind weg. Hinein kommt man nur im Kampf
--- (der Client kopiert die Arena). Hier wird nur noch ein fehlender Boden nachgebaut.
local function checkFloors()
	for _, set in Sky.sets do
		local folder = setFolder(set.id)
		local arena = folder and folder:FindFirstChild("Arena")
		if folder and (arena == nil or arena:FindFirstChild("Boden") == nil) then
			local ok, err = pcall(Builder.build, set.id)
			if not ok then
				warn(`[DragonArena] {set.id}: Boden fehlgeschlagen: {err}`)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Echte Stationen
---------------------------------------------------------------------------

local function removeFakes(folder: Instance)
	local lobby = folder:FindFirstChild("Lobby")
	local eggs = lobby and lobby:FindFirstChild("Eggs")
	if eggs then
		eggs:Destroy()
	end
	local stations = lobby and lobby:FindFirstChild("Stations")
	if stations then
		for _, d in stations:GetChildren() do
			if d:GetAttribute("Attrappe") then
				d:Destroy()
				continue
			end
			for _, prefix in FAKE_PREFIX do
				if string.sub(d.Name, 1, #prefix) == prefix then
					d:Destroy()
					break
				end
			end
		end
	end
end

local function buildStations(setId: string)
	local folder = setFolder(setId)
	local ageId = if folder then folder:GetAttribute("Age") else nil
	if folder == nil or type(ageId) ~= "string" then
		return
	end
	local SkyWorldBuilder = require(script.Parent:WaitForChild("SkyWorldBuilder") :: ModuleScript) :: any
	local Fuser = require(mapFolder:WaitForChild("Regions"):WaitForChild("Fuser") :: ModuleScript) :: any

	local out = Instance.new("Folder")
	out.Name = setId
	out:SetAttribute("Age", ageId)
	local fuserId, count = SkyWorldBuilder.buildStations(setId, out, true)
	-- "Fusion läuft" der Haupt-Lobby auch an der Maschine der Insel zeigen
	local main, copy = Fuser.getModel(ageId), if fuserId then Fuser.getModel(fuserId) else nil
	if main and copy then
		copy:SetAttribute("Working", main:GetAttribute("Working"))
		main:GetAttributeChangedSignal("Working"):Connect(function()
			copy:SetAttribute("Working", main:GetAttribute("Working"))
		end)
	end
	out:SetAttribute("PartCount", count)
	out.Parent = runtimeRoot()
	removeFakes(folder)
	-- 21.12.2026 (Wunsch des Nutzers: "alles Flackern entfernen"): deckungsgleiche Flächen trennen
	ZFix.run(out)
end

--- Baut die echten Stationen eines Sets beim ersten Besuch (kehrt sofort zurück).
function DragonArenaService.ensure(setId: string)
	if built[setId] then
		return
	end
	built[setId] = true
	task.spawn(function()
		local ok, err = pcall(buildStations, setId)
		if not ok then
			-- die Deko-Kopien bleiben stehen; beim nächsten Besuch neuer Versuch
			built[setId] = nil
			warn(`[DragonArena] {setId}: Stationen fehlgeschlagen: {err}`)
		end
	end)
end

function DragonArenaService:Init() end

function DragonArenaService:Start()
	checkFloors()
end

return DragonArenaService
