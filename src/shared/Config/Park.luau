--!strict
--[[
	Park.luau – Dino-Park / Museum: Grundstücke, Plätze, Anzeige, Leistung (Agent 22).

	Alle Werte sind OFFENE Standardwerte und hier zentral änderbar. Das Modul wird von Server
	(ParkService) und Client (ParkController) benutzt. Die Geometrie ist rein berechnet:
	Platz-Nummer -> Position. Server und Client kommen so ohne Datenübertragung auf dieselben Orte.

	Aufbau einer Parzelle (lokale Koordinaten, Mitte = (0, 0, 0), Boden = Y 0, Eingang bei +Z):

	        -Z (hinten)
	   +----------------------------+
	   | p51 p52 ...          p60   |   Reihe 6 (hinten)
	   |  ...                       |
	   | p1  p2  ...          p10   |   Reihe 1 (vorn, nahe am Eingang)
	   |                            |
	   |            Weg             |
	   +-----------[ Tor ]----------+
	        +Z (vorn / Eingang)

	Platz-Schlüssel im Spielstand: "p1" .. "p60" (Config.Park.slotKey).
	Die Plätze sind fest; x/z/rotation im Spielstand werden vom Park nicht benutzt.

	Weltlage: Alle Parzellen liegen in einem Raster weit weg von der Lobby (`world.origin`).
]]

local Park = {}

---------------------------------------------------------------------------
-- Welt: wo die Parks liegen
---------------------------------------------------------------------------

Park.world = {
	--- Mitte von Parzelle 1 auf Bodenhöhe. Weit neben der Lobby (die Lobby baut Agent 27 um (0,0,0)).
	origin = Vector3.new(6000, 0, 0),
	--- Parzellen pro Reihe im Raster.
	columns = 5,
	--- Höchstens so viele Spieler haben gleichzeitig einen Park (>= Spieler pro Server).
	maxPlots = 40,
	--- Abstand der Parzellen-Mitten (X, Z). Muss grösser als Parzellengrösse + Lücke sein.
	pitch = Vector2.new(250, 200),
	--- Ordner im Workspace, in dem der Server die Parzellen anlegt.
	folderName = "Parks",
}

---------------------------------------------------------------------------
-- Aufbau einer Parzelle
---------------------------------------------------------------------------

Park.layout = {
	slotColumns = 10,
	slotRows = 6,
	--- Kantenlänge eines Platzes (Studs).
	cell = 18,
	sideMargin = 10,
	backMargin = 10,
	--- Tiefe des Weges zwischen vorderster Reihe und Eingang.
	frontAisle = 30,
	--- Breite des Tores.
	entranceWidth = 20,
	--- Sichtbarer Zaun.
	fenceHeight = 5,
	fenceThickness = 1,
	--- Unsichtbare Sperrwand über dem Zaun (verhindert Drüberspringen).
	barrierHeight = 40,
}

--- Anzahl Plätze pro Park. Muss <= Data.Config.MaxParkPlacements (60) sein.
Park.slotCount = Park.layout.slotColumns * Park.layout.slotRows

--- Breite (X) und Tiefe (Z) einer Parzelle.
Park.plotWidth = Park.layout.slotColumns * Park.layout.cell + 2 * Park.layout.sideMargin
Park.plotDepth = Park.layout.slotRows * Park.layout.cell + Park.layout.backMargin + Park.layout.frontAisle

---------------------------------------------------------------------------
-- Sockel und Anzeige
---------------------------------------------------------------------------

Park.pad = {
	--- Kantenlänge des Sockels (kleiner als `layout.cell`, damit Platz zwischen den Dinos bleibt).
	size = 14,
	heightEmpty = 0.4,
	heightOccupied = 1.2,
	--- Farbstreifen oben auf dem Sockel in der Farbe der Seltenheit.
	trimHeight = 0.3,
	trimInset = 1.5,
	emptyColor = Color3.fromRGB(120, 128, 138),
	occupiedColor = Color3.fromRGB(86, 92, 104),
	--- Ab dieser Seltenheits-Reihenfolge (Rarities.order) leuchtet der Farbstreifen (Neon).
	trimNeonFromOrder = 5,
}

Park.display = {
	--- Park-Massstab = (Seltenheit × Level-Wachstum) × baseScale. Die Dinos sind im Park kleiner als im Kampf.
	baseScale = 0.45,
	--- Grösste erlaubte Länge/Breite und Höhe eines Dinos im Park (Studs). Grössere werden verkleinert,
	--- damit nichts in den Nachbarplatz ragt.
	maxFootprint = 16,
	maxHeight = 26,
	--- Blickrichtung der Dinos (Drehung um Y). Modelle schauen nach -Z; pi = zum Eingang (+Z).
	facing = math.pi,
	--- Abstand der Schilder über dem Kopf.
	signMargin = 2.5,
}

---------------------------------------------------------------------------
-- Leistung (nur Client)
---------------------------------------------------------------------------

--- Dino-Modelle baut jeder Client selbst (detail "low", nicht animiert). Pro Client gelten diese Grenzen.
Park.render = {
	desktop = {
		--- Höchstens so viele Dinos gleichzeitig sichtbar (die nächsten zuerst). ~133 Teile pro Dino.
		maxDinos = 60,
		--- Dinos näher als das werden gebaut, weiter weg entfernt (plus `hysteresis`).
		dinoDistance = 130,
		--- Schilder (BillboardGui) sind nur so nah sichtbar.
		signDistance = 60,
		--- Interaktion (nur eigener Park): Abstand zum Platz.
		promptDistance = 16,
		--- Sekunden zwischen zwei Auswahl-Durchläufen (Abstand zum Spieler prüfen).
		tickInterval = 0.3,
		--- Modelle werden nacheinander gebaut: alle `buildInterval` Sekunden höchstens `buildsPerStep`
		--- Stück, pro Durchgang höchstens `buildBudget` Sekunden (mindestens eines).
		buildInterval = 0,
		buildsPerStep = 2,
		buildBudget = 0.004,
		--- Schatten der Park-Dinos.
		castShadow = true,
	},
	mobile = {
		maxDinos = 20,
		dinoDistance = 80,
		signDistance = 40,
		promptDistance = 16,
		tickInterval = 0.4,
		buildInterval = 0.05,
		buildsPerStep = 1,
		buildBudget = 0.003,
		castShadow = false,
	},
	--- Abstand, um den ein schon gebautes Dino weiter entfernt sein darf, bevor es entfernt wird.
	hysteresis = 15,
	--- Regenbogen-Dinos: Farbwechsel so oft pro Sekunde, für höchstens so viele Modelle.
	rainbowHz = 5,
	rainbowMax = 6,
}

export type RenderSettings = {
	maxDinos: number,
	dinoDistance: number,
	signDistance: number,
	promptDistance: number,
	tickInterval: number,
	buildInterval: number,
	buildsPerStep: number,
	buildBudget: number,
	castShadow: boolean,
}

--- Einstellungen für Handy/Tablet (nur Touch) oder PC/Konsole.
function Park.getRenderSettings(isMobile: boolean): RenderSettings
	return if isMobile then Park.render.mobile else Park.render.desktop
end

---------------------------------------------------------------------------
-- Regeln
---------------------------------------------------------------------------

--- false: ein belegter Platz muss erst geräumt werden. true: ein neuer Dino ersetzt den alten.
Park.allowReplace = false

--- Sekunden, die der Server Änderungen sammelt, bevor er sie an alle Clients sendet.
Park.syncDelay = 0.15

--- Anfragen pro Sekunde und Spieler (Net.rateLimit; Burst = das Doppelte).
Park.rateLimits = {
	edit = 5, -- Platzieren und Entfernen zusammen
	visit = 1, -- Park besuchen / zurück
	list = 1, -- Park-Liste
	state = 0.5, -- Gesamtzustand
}

Park.visit = {
	--- Höhe über dem Boden, auf der der Charakter erscheint.
	teleportHeight = 3.5,
	--- Abstand vom Tor nach innen (Studs).
	entryInset = 8,
	--- Sekunden, die der Server maximal auf das Streaming des Zielortes wartet.
	streamTimeout = 5,
}

--- Rückweg in die Lobby. Reihenfolge der Suche: Teil mit diesem Tag, Teil mit diesem Namen, gemerkte
--- Position vor dem Besuch, irgendein SpawnLocation, Ersatzposition.
--- Agent 27 (Lobby): dem Spawn-Teil der Lobby den Tag "LobbySpawn" geben.
Park.lobby = {
	spawnTag = "LobbySpawn",
	spawnName = "LobbySpawn",
	fallbackPosition = Vector3.new(0, 10, 0),
}

Park.colors = {
	floor = Color3.fromRGB(104, 160, 88),
	path = Color3.fromRGB(206, 190, 148),
	fence = Color3.fromRGB(128, 94, 62),
	pillar = Color3.fromRGB(96, 70, 48),
	beam = Color3.fromRGB(70, 48, 30),
	signText = Color3.fromRGB(255, 240, 205),
}

Park.text = {
	--- %s = Anzeigename des Besitzers.
	signTitle = "Park von %s",
	--- Schild-Zeilen (Client).
	slotName = "Gehege %d",
	actionPlace = "Dino ausstellen",
	actionChange = "Dino wechseln",
}

---------------------------------------------------------------------------
-- Platz-Schlüssel
---------------------------------------------------------------------------

local slotKeys: { string } = {}
for i = 1, Park.slotCount do
	slotKeys[i] = "p" .. tostring(i)
end

--- "p<Nummer>" für Platz 1..slotCount.
function Park.slotKey(slotIndex: number): string
	return slotKeys[slotIndex] or ("p" .. tostring(slotIndex))
end

--- Nummer eines Platz-Schlüssels (nur die genaue Schreibweise "p1".."p60"), sonst nil.
function Park.slotIndex(key: any): number?
	if type(key) ~= "string" or #key > 8 then
		return nil
	end
	local digits = string.match(key, "^p(%d+)$")
	if not digits then
		return nil
	end
	local n = tonumber(digits)
	if not n or n < 1 or n > Park.slotCount or slotKeys[n] ~= key then
		return nil
	end
	return n
end

---------------------------------------------------------------------------
-- Geometrie
---------------------------------------------------------------------------

--- Breite (X) und Tiefe (Z) einer Parzelle.
function Park.getPlotSize(): Vector2
	return Vector2.new(Park.plotWidth, Park.plotDepth)
end

--- Mitte einer Parzelle auf Bodenhöhe (Nummer 1..world.maxPlots), ohne Drehung.
function Park.getPlotCFrame(plotIndex: number): CFrame
	local w = Park.world
	local i = plotIndex - 1
	local col = i % w.columns
	local row = math.floor(i / w.columns)
	return CFrame.new(w.origin + Vector3.new(col * w.pitch.X, 0, row * w.pitch.Y))
end

--- Lokale Position (in der Parzelle) der Mitte eines Platzes auf Bodenhöhe.
function Park.getSlotLocalPosition(slotIndex: number): Vector3
	local l = Park.layout
	local i = slotIndex - 1
	local col = i % l.slotColumns
	local row = math.floor(i / l.slotColumns)
	local x = (col - (l.slotColumns - 1) / 2) * l.cell
	local frontEdge = Park.plotDepth / 2 - l.frontAisle
	local z = frontEdge - (row + 0.5) * l.cell
	return Vector3.new(x, 0, z)
end

--- Mitte eines Platzes in der Welt, auf Bodenhöhe, ohne Drehung.
function Park.getSlotCFrame(plotIndex: number, slotIndex: number): CFrame
	return Park.getPlotCFrame(plotIndex) * CFrame.new(Park.getSlotLocalPosition(slotIndex))
end

--- Ankunftspunkt eines Besuchers (hinter dem Tor, Blick in den Park), auf Bodenhöhe.
function Park.getEntryCFrame(plotIndex: number): CFrame
	local pos = Vector3.new(0, 0, Park.plotDepth / 2 - Park.visit.entryInset)
	return Park.getPlotCFrame(plotIndex) * CFrame.lookAt(pos, pos + Vector3.new(0, 0, -1))
end

--- Grösse im Park aus natürlichem Massstab (Seltenheit × Level, siehe DinoBuilder.scaleFor) und
--- Modellgrösse bei Massstab 1 (ModelDef.size, {x, y, z}). Wird bei Bedarf verkleinert, damit das
--- Tier auf seinen Platz passt.
function Park.getDisplayScale(naturalScale: number, size: { number }?): number
	local d = Park.display
	local s = naturalScale * d.baseScale
	if size then
		local footprint = math.max(size[1] or 0, size[3] or 0)
		if footprint > 0 then
			s = math.min(s, d.maxFootprint / footprint)
		end
		local height = size[2] or 0
		if height > 0 then
			s = math.min(s, d.maxHeight / height)
		end
	end
	return math.max(s, 0.05)
end

---------------------------------------------------------------------------
-- Namen, Seltenheit, Modellgrösse (nachgeladen, damit dieses Modul allein ladbar bleibt)
---------------------------------------------------------------------------

local lazyCache: { [string]: any } = {}

local function lazy(name: string, loader: () -> any): any
	local hit = lazyCache[name]
	if hit ~= nil then
		return hit
	end
	local ok, result = pcall(loader)
	if ok and result ~= nil then
		lazyCache[name] = result
	else
		lazyCache[name] = false
	end
	return lazyCache[name]
end

local function gameData(): any
	return lazy("GameData", function()
		return require((script :: any).Parent.Parent.Data)
	end)
end

local function rarities(): any
	return lazy("Rarities", function()
		return require((script.Parent :: any).Rarities)
	end)
end

--- Seltenheits-ID eines Dinos/Hybriden/Fantasy-Dinos ("Common" ... "Secret"), Ersatz "Common".
function Park.getRarityId(dinoId: string): string
	local gd = gameData()
	if gd then
		local id = gd.getRarity(dinoId)
		if type(id) == "string" then
			return id
		end
	end
	return "Common"
end

--- Raritätswert (Config.Rarities.rarityScore) dieses Dinos.
function Park.getRarityScore(dinoId: string): number
	local r = rarities()
	if r then
		local def = r.get(Park.getRarityId(dinoId))
		if def and type(def.rarityScore) == "number" then
			return def.rarityScore
		end
	end
	return 1
end

--- Anzeigename (Dino, Hybrid oder Fantasy), Ersatz: die ID.
function Park.getDisplayName(dinoId: string): string
	local ok, name = pcall(function(): string?
		local dinos = require((script.Parent :: any).Dinos)
		local d = dinos.get(dinoId)
		if d then
			return d.displayName
		end
		local hybrids = require((script.Parent :: any).Hybrids)
		local h = hybrids.get(dinoId)
		if h then
			return h.displayName
		end
		local gd = gameData()
		local f = if gd then gd.FantasyDinos[dinoId] else nil
		if f then
			return f.name
		end
		return nil
	end)
	if ok and type(name) == "string" then
		return name
	end
	return dinoId
end

--- Modellgrösse {x, y, z} bei Massstab 1. Folgt derselben Ersatz-Reihenfolge wie DinoBuilder:
--- eigenes Modell, Basis-Dino eines Fantasy-Dinos, Elternteil eines Hybriden, sonst Platzhalter.
function Park.getModelSize(dinoId: string): { number }?
	local modelData = lazy("ModelData", function()
		return require((script :: any).Parent.Parent.ModelData)
	end)
	if not modelData then
		return nil
	end
	local function sizeOf(id: string): { number }?
		local def = modelData.get(id)
		return if def then def.size else nil
	end
	local size = sizeOf(dinoId)
	if size then
		return size
	end
	local gd = gameData()
	local fantasy = if gd then gd.FantasyDinos[dinoId] else nil
	if fantasy and type(fantasy.baseDinoId) == "string" then
		size = sizeOf(fantasy.baseDinoId)
		if size then
			return size
		end
	end
	local ok, hybridDef = pcall(function()
		return require((script.Parent :: any).Hybrids).get(dinoId)
	end)
	if ok and hybridDef and hybridDef.parents then
		for _, parentId in hybridDef.parents do
			size = sizeOf(parentId)
			if size then
				return size
			end
		end
	end
	return sizeOf("TyrannosaurusRex")
end

return Park
