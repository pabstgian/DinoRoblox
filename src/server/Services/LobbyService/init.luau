--!strict
--[[
	LobbyService (Agent 27, Welle 3) – baut die Lobby beim Serverstart per Code (Klotz-/Voxel-Stil).

	Vertrag (docs/SCHNITTSTELLEN.md, Welle 3):
	  - legt `Workspace.Lobby` an mit dem Teil `LobbySpawn` (SpawnLocation, Tag "LobbySpawn") und den
	    Zonen als `Model` mit Attribut `Zone` = "Portal_Trias", "Portal_Jura", "Portal_Kreide",
	    "Portal_Eiszeit", "Battle", "Lab", "Park", "Trade", "Shop", "VipLounge", "Leaderboards", "Lexicon".
	  - jede Zone hat eine ProximityPrompt (Name "ZonePrompt"). Die UI-Controller (Client) melden sich über
	    `LobbyController.onZone(zoneName, fn)` an.

	Server-Aufgaben ausser dem Bauen:
	  - VIP-Lounge: Zutritt nur mit Gamepass "VipLounge" (Prüfung `MonetizationService.ownsPass`). Der Server
	    versetzt Besitzer ins Haus und zurück. Nicht-Besitzer bekommen den Hinweis (Remote Lobby.Notice).
	  - Spawn: Spieler spawnen am `LobbySpawn` (Player.RespawnLocation). Der ParkService findet den Spawn über
	    Tag/Name `LobbySpawn` für den Rückweg.
	  - Wegweiser für neue Spieler: Spieler-Attribut `LobbyGuide` = "Portal_Trias" solange der Spieler keinen
	    Dino besitzt (der Client zeigt einen Pfeil zum Portal).
	  - Bestenlisten-Tafeln: der Server baut nur das Gerüst, die Zahlen setzt der Client
	    (LeaderboardService, Weg A).

	Öffentliche Funktionen:
	  LobbyService.isBuilt(): boolean
	  LobbyService.getLobby(): Folder?
	  LobbyService.getSpawn(): SpawnLocation?
	  LobbyService.getZone(zoneName): Model?

	Remotes (System "Lobby", docs/systeme/Lobby.md):
	  Notice (Server -> Client)  { message: string, zone: string?, denied: boolean? }

	Werte: src/shared/Config/Lobby.luau
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net") :: ModuleScript) :: any
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Lobby") :: ModuleScript) :: any

local Build = require(script.Build)
local Decor = require(script.Decor)
local LightingSetup = require(script.LightingSetup)
local World = require(script.World)
local Zones = require(script.Zones)

local LobbyService = {}

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------

local lobbyRoot: Folder? = nil
local spawnLocation: SpawnLocation? = nil
local zoneModels: { [string]: Model } = {}
local noticeRemote: RemoteEvent? = nil
local joinClock: { [Player]: number } = {}

--- Wie lange nach dem Beitritt "Pässe werden noch geprüft" gelten darf (danach: nicht besessen).
local OWNERSHIP_WAIT_SECONDS = 30

---------------------------------------------------------------------------
-- Lose gekoppelte Dienste (fehlen sie, gibt es einen sinnvollen Standard)
---------------------------------------------------------------------------

local dataModule: any = nil
local function getData(): any
	if dataModule == nil then
		local ok, result = pcall(function()
			return require(ServerScriptService:WaitForChild("Server"):WaitForChild("Data") :: ModuleScript)
		end)
		dataModule = if ok then result else false
	end
	return if dataModule then dataModule else nil
end

local function getSibling(name: string): any
	local module = (script.Parent :: Instance):FindFirstChild(name)
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	return if ok then result else nil
end

local function ownsVip(player: Player): boolean
	local service = getSibling("MonetizationService")
	if service == nil or type(service.ownsPass) ~= "function" then
		return false
	end
	local ok, result = pcall(service.ownsPass, player, Config.vip.passKey)
	return ok and result == true
end

local function ownershipLoaded(player: Player): boolean
	local service = getSibling("MonetizationService")
	if service == nil or type(service.isOwnershipLoaded) ~= "function" then
		return true
	end
	local ok, result = pcall(service.isOwnershipLoaded, player)
	if not ok then
		return true
	end
	return result == true
end

local function isBusy(player: Player): boolean
	if player:GetAttribute("InBattle") == true then
		return true
	end
	local trade = getSibling("TradeService")
	if trade ~= nil and type(trade.isTrading) == "function" then
		local ok, result = pcall(trade.isTrading, player)
		if ok and result == true then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------------
-- Bauen
---------------------------------------------------------------------------

--- Führt einen Bauschritt aus. Ein Fehler verhindert nicht den Rest der Lobby.
local function step(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn(`[Lobby] Bauschritt "{name}" fehlgeschlagen: {err}`)
	end
end

local function removeTemplateParts()
	for _, name in Config.world.removeTemplateParts do
		local inst = Workspace:FindFirstChild(name)
		if inst and inst:IsA("BasePart") then
			inst:Destroy()
		end
	end
end

local function buildLobby()
	local startClock = os.clock()
	local old = Workspace:FindFirstChild(Config.world.folderName)
	if old then
		old:Destroy()
	end
	removeTemplateParts()

	local rng = Random.new(Config.world.seed)
	local root = Instance.new("Folder")
	root.Name = Config.world.folderName

	step("Beleuchtung", function()
		LightingSetup.apply(Config)
	end)
	step("Boden", function()
		World.ground(root, Config, rng)
	end)
	step("Platz und Spawn", function()
		spawnLocation = World.plaza(root, Config)
	end)

	local origins: { [string]: CFrame } = {}
	for _, def in Config.zones do
		origins[def.zone] = Zones.originFor(def)
	end
	local stations: { { pos: Vector3, a: Vector3, b: Vector3 } } = {}
	step("Wege", function()
		stations = World.paths(root, Config, origins)
	end)
	step("Vulkan", function()
		World.volcano(root, Config)
	end)
	step("Felswand", function()
		World.rim(root, Config, rng)
	end)

	for _, def in Config.zones do
		step("Zone " .. def.zone, function()
			zoneModels[def.zone] = Zones.build(def, root, Config, rng)
		end)
	end

	local decorCount = 0
	step("Deko", function()
		decorCount = Decor.scatter(root, Config, stations, rng)
	end)

	root:SetAttribute("PartCount", Build.count())
	root.Parent = Workspace
	lobbyRoot = root

	local zoneCount = 0
	for _ in zoneModels do
		zoneCount += 1
	end
	print(
		string.format(
			"[Lobby] gebaut: %d Teile, %d Zonen, %d Deko-Stücke, %.0f ms",
			Build.count(),
			zoneCount,
			decorCount,
			(os.clock() - startClock) * 1000
		)
	)
end

---------------------------------------------------------------------------
-- Spieler: Spawn
---------------------------------------------------------------------------

local function placeAtSpawn(player: Player)
	local spawn = spawnLocation
	local character = player.Character
	if not spawn or not character then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		character:PivotTo(spawn.CFrame * CFrame.new(0, spawn.Size.Y / 2 + 3.5, 0))
	end
end

local function onPlayerAdded(player: Player)
	joinClock[player] = os.clock()
	if spawnLocation then
		player.RespawnLocation = spawnLocation
	end
end

---------------------------------------------------------------------------
-- Hinweise an den Client
---------------------------------------------------------------------------

local function notice(player: Player, message: string, zone: string?, denied: boolean?)
	local remote = noticeRemote
	if remote == nil or player.Parent == nil then
		return
	end
	remote:FireClient(player, { message = message, zone = zone, denied = denied })
end

---------------------------------------------------------------------------
-- VIP-Lounge
---------------------------------------------------------------------------

local function getCharacterParts(player: Player): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	if not character then
		return nil, nil, nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return nil, nil, nil
	end
	return character, root, humanoid
end

--- Steht der Spieler nahe genug am Prompt? (Der Server prüft selbst, nicht nur Roblox.)
local function isNearPrompt(prompt: ProximityPrompt, player: Player): boolean
	local anchor = prompt.Parent
	local _, root = getCharacterParts(player)
	if not anchor or not anchor:IsA("BasePart") or not root then
		return false
	end
	local limit = prompt.MaxActivationDistance + Config.prompt.serverDistanceSlack
	return (root.Position - anchor.Position).Magnitude <= limit
end

local function teleportPlayer(player: Player, target: BasePart): boolean
	local character, root, humanoid = getCharacterParts(player)
	if not character or not root or not humanoid then
		return false
	end
	if Workspace.StreamingEnabled then
		-- STUDIO-TEST: Ziel laden lassen, bevor der Charakter dorthin springt.
		pcall(function()
			player:RequestStreamAroundAsync(target.Position, 3)
		end)
		character, root, humanoid = getCharacterParts(player)
		if not character or not root or not humanoid then
			return false
		end
	end
	humanoid.Sit = false
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	character:PivotTo(target.CFrame)
	return true
end

local function findMarker(zone: string, markerName: string): BasePart?
	local model = zoneModels[zone]
	if not model then
		return nil
	end
	local marker = model:FindFirstChild(markerName)
	if marker and marker:IsA("BasePart") then
		return marker
	end
	return nil
end

local function handleVipEnter(prompt: ProximityPrompt, player: Player)
	if isBusy(player) then
		notice(player, Config.text.vipBusy)
		return
	end
	if ownsVip(player) then
		local inside = findMarker("VipLounge", "VipInside")
		if inside and teleportPlayer(player, inside) then
			notice(player, Config.text.vipWelcome, "VipLounge", false)
		end
		return
	end
	local joined = joinClock[player] or 0
	if not ownershipLoaded(player) and os.clock() - joined < OWNERSHIP_WAIT_SECONDS then
		notice(player, Config.text.vipChecking)
		return
	end
	-- kein Zutritt: Hinweis plus Anfrage an die UI (Pass-Angebot im Shop)
	notice(player, Config.text.vipDenied, "VipLounge", true)
end

local function handleVipExit(prompt: ProximityPrompt, player: Player)
	local outside = findMarker("VipLounge", "VipOutside")
	if outside and teleportPlayer(player, outside) then
		notice(player, Config.text.vipLeft, "VipLounge", false)
	end
end

local function onPromptTriggered(prompt: ProximityPrompt, player: Player)
	local action = prompt:GetAttribute("LobbyAction")
	if action ~= "VipEnter" and action ~= "VipExit" then
		return
	end
	local root = lobbyRoot
	if not root or not prompt:IsDescendantOf(root) then
		return
	end
	if not isNearPrompt(prompt, player) then
		return
	end
	if not Net.rateLimit(player, "Lobby.Vip", 1) then
		return
	end
	if action == "VipEnter" then
		handleVipEnter(prompt, player)
	else
		handleVipExit(prompt, player)
	end
end

---------------------------------------------------------------------------
-- Wegweiser für neue Spieler
---------------------------------------------------------------------------

local function updateGuide(player: Player)
	local Data = getData()
	if Data == nil then
		return
	end
	local ok, count = pcall(function()
		if not Data.isLoaded(player) then
			return nil
		end
		return Data.getDinoCount(player)
	end)
	if not ok or type(count) ~= "number" then
		return
	end
	local target: string? = if count == 0 then Config.guide.zone else nil
	local attribute: string = Config.guide.attribute
	if player:GetAttribute(attribute) ~= target then
		player:SetAttribute(attribute, target)
	end
end

local GUIDE_TRIGGERS = { dinos = true, inventory = true, trade = true, update = true }

---------------------------------------------------------------------------
-- Öffentliche Funktionen
---------------------------------------------------------------------------

function LobbyService.isBuilt(): boolean
	return lobbyRoot ~= nil
end

function LobbyService.getLobby(): Folder?
	return lobbyRoot
end

function LobbyService.getSpawn(): SpawnLocation?
	return spawnLocation
end

function LobbyService.getZone(zoneName: string): Model?
	return zoneModels[zoneName]
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

--- true, wenn die neue Map (MapService, Config/Map.luau) die Lobby stellt. Dann baut dieser Dienst die alte
--- Lobby nicht mehr: Spawn, Zonen und Tafeln kommen aus MapNeu. Hinweise, Wegweiser und Licht bleiben hier.
local function newMapReplacesLobby(): boolean
	local ok, map = pcall(function()
		return require(Shared:WaitForChild("Config"):WaitForChild("Map") :: ModuleScript) :: any
	end)
	return ok and type(map) == "table" and map.enabled == true and map.mode ~= "preview"
end

--- Ersatz für buildLobby(), wenn die neue Map live ist: nur aufräumen und das Grundlicht setzen.
--- Eine stehengebliebene alte Lobby muss weg, sonst baut MapService (mode "auto") nur eine Vorschau.
local function prepareForNewMap()
	local old = Workspace:FindFirstChild(Config.world.folderName)
	if old then
		old:Destroy()
	end
	removeTemplateParts()
	step("Beleuchtung", function()
		LightingSetup.apply(Config)
	end)
	print("[Lobby] Neue Map ist eingeschaltet (Config/Map.luau): alte Lobby wird nicht gebaut.")
end

function LobbyService:Init()
	noticeRemote = Net.event("Lobby", "Notice")
	if newMapReplacesLobby() then
		prepareForNewMap()
	else
		buildLobby()
	end
	-- Spieler, die schon vor dem Bau da waren
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
		placeAtSpawn(player)
	end
end

function LobbyService:Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player)
		joinClock[player] = nil
	end)

	ProximityPromptService.PromptTriggered:Connect(onPromptTriggered)

	local Data = getData()
	if Data ~= nil then
		Data.ProfileLoaded:Connect(function(player: Player)
			updateGuide(player)
		end)
		Data.ProfileChanged:Connect(function(player: Player, what: string)
			if GUIDE_TRIGGERS[what] then
				updateGuide(player)
			end
		end)
		for _, player in Players:GetPlayers() do
			task.spawn(updateGuide, player)
		end
	else
		warn("[Lobby] Data-Dienst nicht ladbar: kein Wegweiser für neue Spieler.")
	end
end

return LobbyService
