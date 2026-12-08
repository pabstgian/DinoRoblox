--!strict
--[[
	MapService (Neubau Phase 1, P1-MAP) – baut den Grundriss der neuen Map aus Config/Map.luau als graue Klötze
	in Workspace.MapNeu. Nur bei Map.enabled = true (Standard false: die alte Lobby von LobbyService bleibt allein).

	Betrieb (Map.mode, Standard "auto"):
	  live     Nullpunkt Map.origin, Verträge aktiv: Spawn "LobbySpawn" (Tag), Zonen (Tag LobbyZone, ZonePrompt),
	           Tafeln (Tag LobbyBoard), Portale (Plane, Tag LobbySwirl), VIP-Marker und VIP-Zutritt (Vip.luau),
	           RespawnLocation aller Spieler. Erst einschalten, wenn LobbyService die alte Lobby nicht mehr baut.
	  preview  Nullpunkt Map.origin + Map.preview.offset, Verträge stumm (Vorsilbe, keine Tags, keine Prompts,
	           Spawn aus). Zum Ansehen in Studio neben der alten Lobby.
	  auto     preview, wenn Workspace.<Map.preview.oldLobbyFolder> steht (LobbyService läuft vor MapService:
	           alphabetisch), sonst live.

	Bau-Module (je eine Region, eigener Unterordner MapNeu/<Name>, Reihenfolge Map.regionOrder):
	  Regions/Lobby, Fuser, Corridor, Trias, Jura, Kreide, Eiszeit, LuckWalls. Jedes hat
	  `build(rc: Contracts.RegionCtx)`. Ein Fehler in einem Modul stoppt die anderen nicht. Teile-Budget je Modul:
	  Config/Map.luau budgets (Warnung im Log).

	Öffentliche Funktionen (warten nie):
	  MapService.isEnabled(): boolean
	  MapService.isBuilt(): boolean
	  MapService.isLive(): boolean
	  MapService.getRoot(): Folder?
	  MapService.getOrigin(): Vector3          Map-Nullpunkt in Welt-Koordinaten
	  MapService.toLocal(worldPos): Vector3    Welt -> Map-Koordinaten (für Map.stageAt usw.)
	  MapService.stageAt(worldPos): string?    Etappe an einer Welt-Position (Zone), sonst nil
	  MapService.getSpawn(): SpawnLocation?    nur live
	  MapService.getZone(zoneName): Model?
	  MapService.getLuckWall(wallId): BasePart?   Wandfläche, z. B. "Wall_Jura_1"

	Attribute am Ordner MapNeu: Mode ("live"/"preview"), Origin (Vector3), PartCount.
	Doku: docs/systeme/Map.md.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Map = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Map") :: ModuleScript) :: any

local Blocks = require(script.Blocks)
local Contracts = require(script.Contracts)
local Vip = require(script.Vip)

local MapService = {}

local root: Folder? = nil
local mode: string? = nil
local originVector = Vector3.zero
local zoneModels: { [string]: Model } = {}
local wallParts: { [string]: BasePart } = {}
local spawnRef: { value: SpawnLocation? } = { value = nil }

---------------------------------------------------------------------------
-- Bauen
---------------------------------------------------------------------------

local function decideMode(): string
	local wanted = Map.mode
	if wanted == "live" or wanted == "preview" then
		return wanted
	end
	if Workspace:FindFirstChild(Map.preview.oldLobbyFolder) then
		return "preview"
	end
	return "live"
end

local function loadRegion(name: string): any
	local folder = script:FindFirstChild("Regions")
	local module = if folder then folder:FindFirstChild(name) else nil
	if module == nil or not module:IsA("ModuleScript") then
		warn(`[Map] Bau-Modul Regions/{name} fehlt.`)
		return nil
	end
	local ok, result = pcall(require, module)
	if not ok then
		warn(`[Map] Bau-Modul Regions/{name} nicht ladbar: {result}`)
		return nil
	end
	return result
end

local function build()
	local startClock = os.clock()
	local chosen = decideMode()
	local live = chosen == "live"
	local origin = Map.getOrigin(not live)
	local conflict = Map.findKeepOutConflict(origin)
	if conflict then
		warn(`[Map] Nicht gebaut: Die Map würde den freien Bereich "{conflict}" berühren (Config/Map.luau origin/preview).`)
		return
	end

	local old = Workspace:FindFirstChild(Map.folderName)
	if old then
		old:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = Map.folderName
	folder:SetAttribute("Mode", chosen)
	folder:SetAttribute("Origin", origin)

	local layout = Map.getLayout()
	local originCf = CFrame.new(origin)
	local material = Blocks.material(Map.blockout.material)
	local total = 0
	for _, name in Map.regionOrder do
		local regionFolder = Instance.new("Folder")
		regionFolder.Name = name
		regionFolder.Parent = folder
		local counter = { n = 0 }
		local rc: Contracts.RegionCtx = {
			name = name,
			folder = regionFolder,
			origin = originCf,
			config = Map,
			layout = layout,
			live = live,
			prefix = if live then "" else Map.preview.namePrefix,
			blocks = Blocks.new(regionFolder, originCf, counter, material),
			zones = zoneModels,
			walls = wallParts,
			spawn = spawnRef,
		}
		local module = loadRegion(name)
		if module and type(module.build) == "function" then
			local ok, err = pcall(module.build, rc)
			if not ok then
				warn(`[Map] Region {name} fehlgeschlagen: {err}`)
			end
		end
		regionFolder:SetAttribute("PartCount", counter.n)
		total += counter.n
		local budget = Map.budgets[name]
		if type(budget) == "number" and counter.n > budget then
			warn(`[Map] Region {name}: {counter.n} Teile, Budget {budget} (Config/Map.luau budgets).`)
		end
	end
	folder:SetAttribute("PartCount", total)
	folder.Parent = Workspace
	root = folder
	mode = chosen
	originVector = origin

	if live and Workspace:FindFirstChild(Map.preview.oldLobbyFolder) then
		warn("[Map] Live-Betrieb, aber die alte Lobby steht noch: zwei Spawns und doppelte Zonen. LobbyService abschalten (Phase 2).")
	end
	local zoneCount = 0
	for _ in zoneModels do
		zoneCount += 1
	end
	print(string.format("[Map] gebaut (%s): %d Teile, %d Zonen, %.0f ms", chosen, total, zoneCount, (os.clock() - startClock) * 1000))
end

---------------------------------------------------------------------------
-- Spieler (nur live)
---------------------------------------------------------------------------

local function placeAtSpawn(player: Player)
	local spawn = spawnRef.value
	local character = player.Character
	if not spawn or not character then
		return
	end
	if character:FindFirstChild("HumanoidRootPart") then
		character:PivotTo(spawn.CFrame * CFrame.new(0, spawn.Size.Y / 2 + 3.5, 0))
	end
end

local function onPlayerAdded(player: Player)
	if spawnRef.value then
		player.RespawnLocation = spawnRef.value
	end
end

---------------------------------------------------------------------------
-- Öffentliche Funktionen
---------------------------------------------------------------------------

function MapService.isEnabled(): boolean
	return Map.enabled == true
end

function MapService.isBuilt(): boolean
	return root ~= nil
end

function MapService.isLive(): boolean
	return mode == "live"
end

function MapService.getRoot(): Folder?
	return root
end

function MapService.getOrigin(): Vector3
	return originVector
end

function MapService.toLocal(worldPos: Vector3): Vector3
	return worldPos - originVector
end

function MapService.stageAt(worldPos: Vector3): string?
	if root == nil then
		return nil
	end
	return Map.stageAt(worldPos - originVector)
end

function MapService.getSpawn(): SpawnLocation?
	return spawnRef.value
end

function MapService.getZone(zoneName: string): Model?
	return zoneModels[zoneName]
end

function MapService.getLuckWall(wallId: string): BasePart?
	return wallParts[wallId]
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

function MapService:Init()
	if not Map.enabled then
		return
	end
	local ok, err = pcall(build)
	if not ok then
		warn(`[Map] Bau fehlgeschlagen: {err}`)
	end
	if mode == "live" then
		for _, player in Players:GetPlayers() do
			onPlayerAdded(player)
			placeAtSpawn(player)
		end
	end
end

function MapService:Start()
	if mode ~= "live" then
		return
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Vip.start({
		config = Map,
		getRoot = function(): Instance?
			return root
		end,
		getZone = function(name: string): Model?
			return zoneModels[name]
		end,
	})
end

return MapService
