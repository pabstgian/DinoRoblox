--!strict
--[[
	MapService (Neubau, Stufe A Graubox) – baut die neue Map aus Config/Map.luau als graue Klötze in Workspace.MapNeu.
	Nur bei Map.enabled = true (Standard false: die alte Lobby von LobbyService bleibt allein).

	Aufbau: Jedes Zeitalter (Map.ages: Trias, Jura, Kreide, Eiszeit) ist dieselbe Lobby mit Riesen-Arena und
	Berg-Kulisse, nur mit eigenen Theme-Farben (Map.themes) und weit auseinander (Map.ages[i].origin).
	Ordner: MapNeu/<Zeitalter>/<Region>, Regionen in der Reihenfolge Map.regionOrder:
	  Regions/Backdrop  Wiese, Wald, Berge
	  Regions/Lobby     Platz, Eier-Tribüne (28 Eier, Eier-Shop), Bestenlisten, Zeitalter-Portal, Park-Portal, Bänke,
	                    Glaswand, Kampf-Terminal, Handels-Ecke, Spawn (die VIP-Loge entfällt seit 09.12.2026)
	  Regions/Fuser     Fusions-Maschine (Zone Lab)
	  Regions/Arena     abgesenkte Riesen-Arena mit Mauern, Tribünen, Masten, Kampf-Markern
	Jedes Modul hat `build(rc: Contracts.RegionCtx)`. Ein Fehler stoppt die anderen nicht. Teile-Budget je Region und
	Zeitalter: Config/Map.luau budgets (Warnung im Log).

	Betrieb (Map.mode, Standard "auto"):
	  live     Verträge aktiv: Spawn "LobbySpawn" (Heim-Zeitalter) und "AgeSpawn_<Zeitalter>", Zonen (Tag LobbyZone,
	           ZonePrompt), Tafeln (Tag LobbyBoard), Portale (Plane, Tag LobbySwirl), Reisen
	           (Travel.luau), RespawnLocation. Erst einschalten, wenn LobbyService die alte Lobby nicht mehr baut.
	  preview  alles um Map.preview.offset verschoben, Verträge stumm (Vorsilbe, keine Tags, keine Prompts, Spawns aus).
	  auto     preview, wenn Workspace.<Map.preview.oldLobbyFolder> steht, sonst live.

	Öffentliche Funktionen (warten nie):
	  MapService.isEnabled() / isBuilt() / isLive(): boolean
	  MapService.getRoot(): Folder?
	  MapService.getAgeOrigin(ageId?): Vector3          Nullpunkt eines Zeitalters (Standard Heim-Zeitalter)
	  MapService.ageAt(worldPos): string?               Zeitalter an einer Welt-Position
	  MapService.getSpawn(ageId?): SpawnLocation?       nur live; Standard Heim-Zeitalter ("LobbySpawn")
	  MapService.getZone(zoneName, ageId?): Model?      Standard Heim-Zeitalter
	  MapService.getPoint(name, ageId?): BasePart?      Marker, z. B. "ArenaCenter", "FighterA", "FighterB"
	  MapService.getArenaOrigin(ageId?): Vector3        Mitte des Arena-Bodens (Kämpfe nutzen sie noch nicht)
	  MapService.getAgeOf(player): string               Attribut Age, sonst Heim-Zeitalter
	  MapService.teleportToAge(player, ageId): boolean  Spawn des Zeitalters + RespawnLocation (z. B. Rebirth -> Trias)
	  MapService.setAgeGate(fn?)                        Haken: fn(player, fromAge, toAge) -> (boolean, string?)
	  MapService.canEnterNext(player): (boolean, string?, string?)
	  MapService.refreshAgeGate(player)                 Spieler-Attribut NextAgeOpen neu setzen

	Attribute am Ordner MapNeu: Mode ("live"/"preview"), PartCount. Je Zeitalter-Ordner: Age, Origin, PartCount.
	Doku: docs/systeme/Map.md.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Map = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Map") :: ModuleScript) :: any

local Blocks = require(script.Blocks)
local Contracts = require(script.Contracts)
local Travel = require(script.Travel)
local ZFix = require(script.ZFix) -- 12.12.2026 gegen Z-Fighting (Wunsch des Nutzers)

local MapService = {}

type AgeStore = {
	folder: Folder,
	zones: { [string]: Model },
	points: { [string]: BasePart },
	spawn: { value: SpawnLocation? },
}

local root: Folder? = nil
local mode: string? = nil
local stores: { [string]: AgeStore } = {}

local function homeId(): string
	return Map.ages[1].id
end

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

--[[
	15.12.2026 (Wunsch des Nutzers: "Lampen und Kristalle leuchten viel zu grell"): nach dem Bau eines Zeitalters
	alle Neon-Teile dunkler färben (Neon leuchtet so hell wie seine Farbe) und alle Lichter schwächer stellen.
	GLOW.neon = Anteil der Helligkeit (1 = unverändert), GLOW.light = Faktor auf Brightness der Lichter.
]]
local GLOW = { neon = 0.75, light = 0.7 } -- 15.12.2026: erst 0.62 / 0.55, dann "ein wenig heller" (Nutzer)

-- 19.12.2026: Merker, die nur der Bau braucht. Danach weg: weniger Daten beim Beitritt, weniger Speicher am Handy.
-- (Kein Skript im Spiel liest sie von der fertigen Karte; ZFixSkip bleibt, das braucht ZFix nach dem Bau.)
local BUILD_ATTRIBUTES = { "MeshSlot", "Farbe", "Voxel", "Teile" }

-- Läuft genau einmal je Zeitalter, darum ohne Merker an den Teilen
local function dimGlow(root: Instance)
	for index, d in root:GetDescendants() do
		for _, key in BUILD_ATTRIBUTES do
			if d:GetAttribute(key) ~= nil then
				d:SetAttribute(key, nil)
			end
		end
		if d:IsA("BasePart") then
			if d.Material == Enum.Material.Neon then
				local h, s, v = d.Color:ToHSV()
				d.Color = Color3.fromHSV(h, s, v * GLOW.neon)
			end
		elseif d:IsA("Light") then
			d.Brightness *= GLOW.light
			-- Client-Effekte (ArenaFx Flutlicht, LobbyFx) lesen ihre Helligkeit aus diesen Attributen
			for _, key in { "OnBrightness", "BaseBrightness" } do
				local value = d:GetAttribute(key)
				if type(value) == "number" then
					d:SetAttribute(key, value * GLOW.light)
				end
			end
		end
		if index % 4000 == 0 then
			task.wait()
		end
	end
end

local function buildAge(parent: Folder, age: any, ageIndex: number, live: boolean, layout: any, modules: { [string]: any }, material: Enum.Material): number
	local origin = Map.getAgeOrigin(age.id, not live)
	local originCf = CFrame.new(origin)
	local ageFolder = Instance.new("Folder")
	ageFolder.Name = age.id
	ageFolder:SetAttribute("Age", age.id)
	ageFolder:SetAttribute("Origin", origin)
	ageFolder.Parent = parent
	local store: AgeStore = { folder = ageFolder, zones = {}, points = {}, spawn = { value = nil } }
	stores[age.id] = store

	local total = 0
	for _, name in Map.regionOrder do
		local regionFolder = Instance.new("Folder")
		regionFolder.Name = name
		regionFolder.Parent = ageFolder
		local counter = { n = 0 }
		local rc: Contracts.RegionCtx = {
			name = name,
			folder = regionFolder,
			origin = originCf,
			age = age,
			ageIndex = ageIndex,
			theme = Map.getTheme(age.id),
			config = Map,
			layout = layout,
			live = live,
			prefix = if live then "" else Map.preview.namePrefix,
			blocks = Blocks.new(regionFolder, originCf, counter, material),
			zones = store.zones,
			points = store.points,
			spawn = store.spawn,
		}
		local module = modules[name]
		if module and type(module.build) == "function" then
			local ok, err = pcall(module.build, rc)
			if not ok then
				warn(`[Map] {age.id}/{name} fehlgeschlagen: {err}`)
			end
		end
		-- 19.12.2026: Qualitäts-Ausbau je Welt (Kind-Modul Upscale)
		local okUp, errUp = pcall(function()
			(require(script.Upscale) :: any).applyMain(rc, name, counter)
		end)
		if not okUp then
			warn(`[Map] {age.id}/{name} Upscale fehlgeschlagen: {errUp}`)
		end
		-- 19.12.2026 (Wunsch des Nutzers): Arena-Mitte ohne Leuchten, flach und rund
		local arenaCenter = store.points.ArenaCenter
		if name == "Arena" and arenaCenter then
			local okCalm, calmed = pcall(function(): number
				local sand = (regionFolder:FindFirstChild("Sand", true) :: any) :: BasePart
				return (require(script.ArenaCalm) :: any).apply(regionFolder, age.id, arenaCenter.Position, sand.Position.Y + sand.Size.Y / 2)
			end)
			if okCalm then
				counter.n += calmed
			else
				warn(`[Map] {age.id} ArenaCalm fehlgeschlagen: {calmed}`)
			end
		end
		regionFolder:SetAttribute("PartCount", counter.n)
		total += counter.n
		-- 15.12.2026: kurz abgeben, sonst bricht Roblox den Bau ab ("Script timeout", ganze Map > 10 s am Stück).
		-- Der Ordner hängt noch nicht in Workspace; Figuren laden erst nach dem Bau (holdCharacters unten).
		task.wait()
		local budget = Map.budgets[name]
		if type(budget) == "number" and counter.n > budget then
			warn(`[Map] {age.id}/{name}: {counter.n} Teile, Budget {budget} (Config/Map.luau budgets).`)
		end
	end
	ageFolder:SetAttribute("PartCount", total)
	dimGlow(ageFolder)
	return total
end

local function build()
	local startClock = os.clock()
	local chosen = decideMode()
	local live = chosen == "live"
	local conflict = Map.findKeepOutConflict(not live)
	if conflict then
		warn(`[Map] Nicht gebaut: Die Map würde den freien Bereich "{conflict}" berühren (Config/Map.luau ages/preview).`)
		return
	end

	local old = Workspace:FindFirstChild(Map.folderName)
	if old then
		old:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = Map.folderName
	folder:SetAttribute("Mode", chosen)

	local layout = Map.getLayout()
	local material = Blocks.material(Map.blockout.material)
	local modules: { [string]: any } = {}
	for _, name in Map.regionOrder do
		modules[name] = loadRegion(name)
	end

	table.clear(stores)
	local total = 0
	for index, age in Map.ages do
		total += buildAge(folder, age, index, live, layout, modules, material)
	end
	folder:SetAttribute("PartCount", total)
	folder.Parent = Workspace
	root = folder
	mode = chosen

	if live and Workspace:FindFirstChild(Map.preview.oldLobbyFolder) then
		warn("[Map] Live-Betrieb, aber die alte Lobby steht noch: zwei Spawns und doppelte Zonen. LobbyService abschalten.")
	end
	print(string.format("[Map] gebaut (%s): %d Zeitalter, %d Teile, %.0f ms", chosen, #Map.ages, total, (os.clock() - startClock) * 1000))
end

---------------------------------------------------------------------------
-- Spieler (nur live)
---------------------------------------------------------------------------

local function onPlayerAdded(player: Player)
	local spawn = MapService.getSpawn(MapService.getAgeOf(player))
	if spawn then
		player.RespawnLocation = spawn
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

function MapService.getAgeOrigin(ageId: string?): Vector3
	return Map.getAgeOrigin(ageId or homeId(), mode ~= "live")
end

function MapService.ageAt(worldPos: Vector3): string?
	if root == nil then
		return nil
	end
	return Map.ageAt(worldPos, mode ~= "live")
end

function MapService.getSpawn(ageId: string?): SpawnLocation?
	local store = stores[ageId or homeId()]
	return if store then store.spawn.value else nil
end

function MapService.getZone(zoneName: string, ageId: string?): Model?
	local store = stores[ageId or homeId()]
	return if store then store.zones[zoneName] else nil
end

function MapService.getPoint(name: string, ageId: string?): BasePart?
	local store = stores[ageId or homeId()]
	return if store then store.points[name] else nil
end

function MapService.getArenaOrigin(ageId: string?): Vector3
	return Map.getArenaOrigin(ageId or homeId(), mode ~= "live")
end

function MapService.getAgeOf(player: Player): string
	return Travel.getAge(player)
end

function MapService.teleportToAge(player: Player, ageId: string): boolean
	if mode ~= "live" then
		return false
	end
	return Travel.teleportToAge(player, ageId)
end

function MapService.setAge(player: Player, ageId: string): boolean
	if mode ~= "live" then
		return false
	end
	return Travel.setAge(player, ageId)
end

function MapService.setAgeGate(fn: Travel.Gate?)
	Travel.setGate(fn)
end

function MapService.canEnterNext(player: Player): (boolean, string?, string?)
	return Travel.canEnterNext(player)
end

function MapService.refreshAgeGate(player: Player)
	Travel.refresh(player)
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

--- 15.12.2026: Der Bau gibt zwischendurch ab (task.wait). Damit niemand ins Leere fällt, laden Figuren erst,
--- wenn die Map steht und der Spawn gesetzt ist (releaseCharacters in Start bzw. bei einem Fehler).
local heldCharacters = false

local function holdCharacters()
	if Players.CharacterAutoLoads then
		heldCharacters = true
		Players.CharacterAutoLoads = false
	end
end

local function releaseCharacters()
	if not heldCharacters then
		return
	end
	heldCharacters = false
	Players.CharacterAutoLoads = true
	for _, player in Players:GetPlayers() do
		if player.Character == nil then
			task.spawn(function()
				pcall(player.LoadCharacter, player)
			end)
		end
	end
end

function MapService:Init()
	if not Map.enabled then
		return
	end
	holdCharacters()
	-- Sicherheitsnetz: falls Start() ausfällt, laden die Figuren spätestens nach 60 s trotzdem
	task.delay(60, releaseCharacters)
	local ok, err = pcall(build)
	if not ok then
		warn(`[Map] Bau fehlgeschlagen: {err}`)
	end
	if not ok or root == nil or mode ~= "live" then
		releaseCharacters()
	end
	-- 12.12.2026 (Wunsch des Nutzers): deckungsgleiche Flächen trennen, damit nichts flackert
	local built = root
	if ok and built then
		task.spawn(function()
			local started = os.clock()
			local okFix, first, changed, passes = pcall(ZFix.run, built)
			if okFix then
				print(string.format("[Map] Z-Fighting: %d Überlappungen, %d Teile angepasst, %d Durchgänge, %.0f ms", first, changed, passes, (os.clock() - started) * 1000))
			else
				warn(`[Map] ZFix fehlgeschlagen: {first}`)
			end
			built:SetAttribute("BodenFertig", true) -- 21.12.2026: ab jetzt ändern sich die Bodenhöhen nicht mehr (TravelMenuService)
		end)
	end
end

function MapService:Start()
	if mode ~= "live" then
		return
	end
	local function getRoot(): Instance?
		return root
	end
	Travel.start({
		config = Map,
		getRoot = getRoot,
		getSpawn = function(ageId: string): SpawnLocation?
			return MapService.getSpawn(ageId)
		end,
	})
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	releaseCharacters()
end

return MapService
