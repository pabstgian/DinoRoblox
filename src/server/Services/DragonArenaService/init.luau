--!strict
--[[
	DragonArenaService – macht die Drachenwelt benutzbar (19.12.2026, Wunsch des Nutzers: "mache alle Maps bei der
	Drachenarena, schaue, dass alles funktioniert, mit der gleichen UI von allem").

	1. Arena betreten: Platte auf dem Insel-Platz <-> Platte auf dem Kampfboden (Berührung, Server prüft Sperrzeit,
	   Kampf/Handel und Set). Die sichtbaren Platten und die Arena-Böden baut das Kind-Modul Builder (im Place gespeichert).
	2. Echte Stationen statt Attrappen: ensure(setId) ersetzt beim ersten Besuch die Deko-Kopien (Eier, Fusion, Tafeln,
	   Park, Kampf-Pult) durch dieselben Bauten wie in der Haupt-Lobby (MapService/Regions: Stations, Fuser), in den
	   Farben des Sets (SkyWorldBuilder.buildStations, STATION_LOOK). Das Rück-Portal in der Mitte bleibt stehen. Darum
	   gelten dieselben Schilder, Preise, Prompts und Fenster. Nur zur Laufzeit, Ordner Workspace.DrachenweltStationen.
	3. Kämpfe: Der Client kopiert für private Kämpfe die Drachenarena (BattleUIController/PrivateArena), solange der
	   Spieler das Attribut InDrachenwelt hat. Hier ist dafür nichts nötig.

	ensure() ruft TimeMachineService.travelToSky auf.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Sky: any = require(ConfigFolder:WaitForChild("MapLook"):WaitForChild("SkyWorld") :: ModuleScript)

local mapFolder = script.Parent:WaitForChild("MapService")
local Teleport: any = require(mapFolder:WaitForChild("Teleport") :: ModuleScript)
local Builder: any = require(script:WaitForChild("Builder") :: ModuleScript)

local DragonArenaService = {}

local COOLDOWN = 2.5
local TEXT = { enter = "DRACHENARENA", leave = "BACK TO THE ISLAND" }
--- Attrappen, die ensure() entfernt: Attribut Attrappe (SkyWorldBuilder), dazu Namen aus älteren Ständen.
local FAKE_PREFIX = { "Fuser", "Board", "Park", "Terminal", "Shop" }

local lastJump: { [Player]: number } = {}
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
-- Platten (Insel <-> Kampfboden)
---------------------------------------------------------------------------

local function label(parent: BasePart, text: string)
	-- gleicher Stil wie das Schild am Rück-Portal (TimeMachineService)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PadLabel"
	gui.Size = UDim2.fromOffset(168, 32)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 8, 0)
	gui.MaxDistance = 160
	gui.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.LuckiestGuy
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 255, 255)
	t.Text = text
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(60, 40, 70)
	stroke.Parent = t
	t.Parent = gui
	gui.Parent = parent
end

local function pad(parent: Instance, setId: string, name: string, pos: Vector3, text: string, target: CFrame)
	local trigger = Instance.new("Part")
	trigger.Name = name
	trigger.Shape = Enum.PartType.Cylinder
	trigger.Size = Vector3.new(5, 9, 9)
	trigger.CFrame = CFrame.new(pos + Vector3.new(0, 3.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	trigger.Anchored = true
	trigger.CanCollide = false
	trigger.CanQuery = false
	trigger.Transparency = 1
	trigger:SetAttribute("Set", setId)
	label(trigger, text)
	trigger.Parent = parent
	trigger.Touched:Connect(function(hit: BasePart)
		if hit.Name ~= "HumanoidRootPart" then
			return
		end
		local player = if hit.Parent then Players:GetPlayerFromCharacter(hit.Parent) else nil
		if player == nil or player:GetAttribute("InDrachenwelt") ~= setId then
			return
		end
		local now = os.clock()
		if now - (lastJump[player] or 0) < COOLDOWN or (hit.Position - trigger.Position).Magnitude > 16 or Teleport.isBusy(player) then
			return
		end
		lastJump[player] = now
		Teleport.to(player, target)
	end)
end

local function buildPads()
	local root = runtimeRoot()
	for _, set in Sky.sets do
		local folder = setFolder(set.id)
		local origin = if folder then folder:GetAttribute("Origin") else nil
		if folder and typeof(origin) == "Vector3" then
			local arena = folder:FindFirstChild("Arena")
			if arena == nil or arena:FindFirstChild("Boden") == nil then
				-- Boden fehlt (Set neu gebaut, alter Stand): hier nachbauen, sonst fällt man durch
				local ok, err = pcall(Builder.build, set.id)
				if not ok then
					warn(`[DragonArena] {set.id}: Boden fehlgeschlagen: {err}`)
					continue
				end
			end
			local arrive = origin + Builder.ARENA_LANDING
			local back = origin + Builder.LOBBY_PAD + Vector3.new(0, 4, -13)
			pad(root, set.id, "Pad_Arena_" .. set.id, origin + Builder.LOBBY_PAD, TEXT.enter, CFrame.lookAt(arrive, arrive + Vector3.zAxis))
			pad(root, set.id, "Pad_Insel_" .. set.id, origin + Builder.ARENA_PAD, TEXT.leave, CFrame.lookAt(back, back - Vector3.zAxis))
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
	buildPads()
	Players.PlayerRemoving:Connect(function(player)
		lastJump[player] = nil
	end)
end

return DragonArenaService
