--!strict
--[[
	Park.luau – Dino-Park: Gelände, Gehege, Terminal, ausgestellte Dinos, Leistung (Agent 22; Neubau 13.12.2026).

	13.12.2026 (Wunsch des Nutzers): Der Park ist ein grosses, quadratisches Natur-Gehege (4-fache Fläche der alten
	Parzelle 200 × 148) mit hohem Elektrozaun, Tor, Gras, Bäumen, Büschen, Teichen, Sandbänken und Felsen. Vor dem Tor
	liegt der Ankunftskreis (Park-Portal), daneben das Terminal (bis zu `slotCount` = 10 Dinos ausstellen) und ein
	kleines Portal zurück in die Lobby. Die ausgestellten Dinos laufen frei und zufällig im Park herum.

	Wer was baut:
	- SERVER (ParkService/PlotBuilder + Land): Terrain (Gras, Teiche, Sand, Weg, Hügel, Felsbrocken) einmal je Parzelle,
	  dazu nur unsichtbare Sperrwände am Zaun. Wenige Teile, darum keine Last für alle Clients (Streaming ist aus).
	- CLIENT (ParkController/Scenery + Wander): Zaun, Tor, Pflanzen, Felsen, Terminal und die laufenden Dinos, nur für
	  Parks in der Nähe des Spielers.

	Die ganze Landschaft ist hier BERECHNET (Park.getLandscape, fester Zufalls-Startwert): Server und Client kommen ohne
	Datenübertragung auf dieselben Teiche, Wege, Bäume und Laufpunkte.

	Lokale Koordinaten einer Parzelle (Mitte = (0, 0, 0), Boden = Y 0, Tor bei +Z):

	        -Z (hinten)
	   +---------------------------+
	   |  Bäume  ~Teich~   Felsen   |
	   |     Weg-Schleife    ~Teich~|
	   |  ~Teich~     Hügel         |
	   +-----------[ Tor ]---------+   Zaun bei ±size/2
	        Terminal (o)  Portal
	          +Z (vorn)

	Platz-Schlüssel im Spielstand: "p1" .. "p10" (Park.slotKey). Ältere Plätze darüber (früher bis "p60") räumt der
	ParkService beim Öffnen des Parks, die Dinos sind dann wieder frei.
]]

local ParkThemes = require(script.Parent.ParkThemes) -- 21.12.2026: Drachen-Park und Unterwasser-Park

local Park = {}

---------------------------------------------------------------------------
-- Welt: wo die Parks liegen
---------------------------------------------------------------------------

Park.world = {
	--- Mitte von Parzelle 1 auf Bodenhöhe. Weit neben der Lobby (Map.keepOut "Park" hält den Bereich frei).
	origin = Vector3.new(6000, 0, 0),
	--- Parzellen pro Reihe im Raster.
	columns = 8,
	--- Höchstens so viele Spieler haben gleichzeitig einen Park (>= Spieler pro Server).
	maxPlots = 40,
	--- Abstand der Parzellen-Mitten (X, Z): Gehege + Vorplatz + Waldstreifen dazwischen.
	--- 20.12.2026 (Wunsch des Nutzers: ruhiger Hintergrund mit Bergen statt Wiese): 1500 statt 460, jeder Park liegt
	--- in seinem eigenen Tal (Hügel: ParkService/Tycoon, Bergkette und Wald: ParkController/Kulisse).
	pitch = Vector2.new(1500, 1500),
	--- Ordner im Workspace, in dem der Server die Parzellen anlegt.
	folderName = "Parks",
}

--- Kantenlänge des quadratischen Geheges (Zaun bis Zaun). 13.12.2026: 4-fache Fläche der alten Parzelle
--- (200 × 148 = 29'600) -> Quadrat mit 344 (118'336).
Park.size = 344
Park.plotWidth = Park.size
Park.plotDepth = Park.size

--- Wie viele Dinos ein Spieler ausstellen kann (Plätze "p1" .. "p<slotCount>", Wunsch des Nutzers 13.12.2026: 10).
--- Muss <= Data.Config.MaxParkPlacements (60) sein.
--- 20.12.2026 (Wunsch des Nutzers): 25 im fertigen Park + gekaufte Plätze (je 5, bis 60), siehe ParkTycoon.capacity.
Park.slotCount = 60

---------------------------------------------------------------------------
-- Gehege (Elektrozaun und Tor)
---------------------------------------------------------------------------

Park.fence = {
	height = 22,
	--- Zaunfelder je Seite (Pfosten = Felder + 1). Vorn fehlen die Felder im Tor.
	segmentsPerSide = 24,
	postSize = 1.6,
	--- Betonsockel der Pfosten (Breite, Höhe).
	footSize = Vector2.new(3.4, 2.2),
	--- Höhen der Stromleitungen über dem Boden.
	wireHeights = { 9, 14, 19 },
	wireThickness = 0.35,
	--- Höhen der Querstreben (Metall).
	railHeights = { 1.2, 21.4 },
	--- Warnschild an jedem n-ten Pfosten (aussen und innen lesbar).
	signEvery = 4,
	--- Breite der Tor-Öffnung (frei begehbar) und Grösse der Tor-Pfeiler.
	gateWidth = 30,
	gatePillar = Vector3.new(7, 34, 7),
	--- Unsichtbare Sperrwand am Zaun (Server), höher als der Zaun: kein Drüberspringen.
	barrierHeight = 70,
	barrierThickness = 2,
}

--- Vorplatz vor dem Tor (lokale Positionen, +Z = aussen).
Park.front = {
	--- Ankunftskreis (Park-Portal kommt hier an), Abstand vor dem Zaun.
	spawnDistance = 34,
	spawnRadius = 7,
	--- Terminal (links vom Weg) und Rückkehr-Portal (rechts); beide schauen zu `faceTarget` (vor dem Tor).
	terminal = Vector3.new(-28, 0, 42), -- 21.12.2026: weiter weg von den Kauf-Pads (vorher -22, 26)
	returnPortal = Vector3.new(24, 0, 36),
	faceTarget = Vector3.new(0, 0, 30),
	--- Gepflasterter Platz vor dem Tor (halbe Breite, Tiefe ab dem Zaun).
	plazaHalfWidth = 64, -- 20.12.2026: fünf Kauf-Felder (vorher 44)
	plazaDepth = 56,
}

---------------------------------------------------------------------------
-- Ausgestellte Dinos
---------------------------------------------------------------------------

Park.display = {
	--- Park-Massstab = natürlicher Massstab (DinoBuilder.scaleFor) × baseScale, gedeckelt durch maxFootprint/maxHeight.
	baseScale = 0.9,
	maxFootprint = 30,
	maxHeight = 30,
	--- Abstand der Schilder über dem Kopf.
	signMargin = 2.5,
}

Park.wander = {
	--- Laufgeschwindigkeit in Studs/s: base + Länge × perLength, begrenzt auf [min, max].
	-- 15.12.2026 (Wunsch des Nutzers: Laufen sichtbar schneller): vorher 5 / 0.12 / 5 / 13
	speedBase = 6,
	speedPerLength = 0.14,
	speedMin = 6,
	speedMax = 15,
	--- Schritt-Takt im Park: Animations-Tempo = Laufgeschwindigkeit × cadence (15.12.2026). Das Profil rechnet mit
	--- Renn-Schritten (strideK 4 × Hüfthöhe), dadurch liefen die Park-Dinos mit nur ~0.3 Schritten/s und rutschten.
	--- 2.2 = Schrittlänge ~1.8 × Hüfthöhe (Gehen), Füsse passen zum Boden.
	cadence = 2.2,
	--- Wasser-Dinos (Tags "Wasser" ohne "Land") schwimmen im grossen Dino-See (ParkTycoon.bigLake), 15.12.2026.
	swimSpeedFactor = 0.8, -- × Laufgeschwindigkeit
	swimCadence = 1.6, -- Takt der Schwimm-Animation (wie cadence)
	swimShoreMargin = 3, -- Mindestabstand zum Ufer + 0.4 × Körperlänge
	swimDockChance = 0.3, -- so oft ist das nächste Ziel der Steg
	swimSink = 0.45, -- so viel der Körperhöhe liegt unter Wasser
	swimBob = 0.25, -- Wippen auf und ab (Studs)
	--- Pause zwischen zwei Wegen (Sekunden, zufällig dazwischen).
	idleMin = 2,
	idleMax = 7,
	--- Nächstes Ziel: Abstand (Studs) und Versuche.
	hopMin = 25,
	hopMax = 95,
	tries = 10,
	--- Drehgeschwindigkeit (je höher, desto schneller).
	turnSharpness = 6,
	--- Abstand der Laufpunkte im Raster und Mindestabstände zu Hindernissen.
	gridStep = 11,
	fenceInset = 14,
	pondMargin = 7,
	treeMargin = 4.5,
	rockMargin = 2.5,
	--- Weg vom Tor und Vorplatz bleiben frei von Dinos bis zu dieser Tiefe hinter dem Zaun.
	gateClear = 26,
}

---------------------------------------------------------------------------
-- Leistung (nur Client)
---------------------------------------------------------------------------

Park.render = {
	desktop = {
		--- Zaun, Pflanzen und Terminal eines Parks werden gebaut, wenn der Spieler näher als das am Gehege ist.
		sceneryDistance = 380,
		--- Höchstens so viele Parks gleichzeitig mit Kulisse.
		maxSceneries = 2,
		--- Dichte der Pflanzen (1 = alle aus Park.getLandscape).
		density = 1,
		--- Bau-Budget je Frame (Sekunden) für die Kulisse.
		sceneryBudget = 0.006,
		--- Höchstens so viele laufende Dinos gleichzeitig (die nächsten Parks zuerst).
		maxDinos = 30,
		dinoDistance = 320,
		signDistance = 90,
		promptDistance = 12,
		tickInterval = 0.3,
		--- Dino-Modelle: alle `buildInterval` Sekunden höchstens `buildsPerStep`, Zeitbudget `buildBudget`.
		buildInterval = 0,
		buildsPerStep = 2,
		buildBudget = 0.006,
		castShadow = true,
		--- Funken und Flackern am Zaun.
		sparks = true,
	},
	mobile = {
		sceneryDistance = 300,
		maxSceneries = 1,
		-- 19.12.2026 (Wunsch des Nutzers: Park baut auf dem Handy zu langsam): weniger Pflanzen, dafür mehr Bauzeit je Frame
		density = 0.4,
		sceneryBudget = 0.01,
		maxDinos = 12,
		dinoDistance = 160,
		signDistance = 60,
		promptDistance = 12,
		tickInterval = 0.25,
		buildInterval = 0,
		buildsPerStep = 1,
		buildBudget = 0.006,
		castShadow = false,
		sparks = false,
	},
	--- Abstand, um den ein gebauter Park/Dino weiter weg sein darf, bevor er entfernt wird.
	hysteresis = 40,
	--- Regenbogen-Dinos: Farbwechsel so oft pro Sekunde, für höchstens so viele Modelle.
	rainbowHz = 5,
	rainbowMax = 6,
}

export type RenderSettings = {
	sceneryDistance: number,
	maxSceneries: number,
	density: number,
	sceneryBudget: number,
	maxDinos: number,
	dinoDistance: number,
	signDistance: number,
	promptDistance: number,
	tickInterval: number,
	buildInterval: number,
	buildsPerStep: number,
	buildBudget: number,
	castShadow: boolean,
	sparks: boolean,
}

--- Einstellungen für Handy/Tablet (nur Touch) oder PC/Konsole.
function Park.getRenderSettings(isMobile: boolean): RenderSettings
	return if isMobile then Park.render.mobile else Park.render.desktop
end

---------------------------------------------------------------------------
-- Regeln
---------------------------------------------------------------------------

--- false: ein belegter Platz muss erst geräumt werden (Place). true: ein neuer Dino ersetzt den alten.
--- Das Terminal setzt die ganze Liste auf einmal (SetDisplay) und braucht das nicht.
Park.allowReplace = true

--- Sekunden, die der Server Änderungen sammelt, bevor er sie an alle Clients sendet.
Park.syncDelay = 0.15

--- Anfragen pro Sekunde und Spieler (Net.rateLimit; Burst = das Doppelte).
Park.rateLimits = {
	edit = 5, -- Platzieren, Entfernen und ganze Auswahl (SetDisplay) zusammen
	visit = 1, -- Park besuchen / zurück
	list = 1, -- Park-Liste
	state = 0.5, -- Gesamtzustand
}

Park.visit = {
	--- Höhe über dem Boden, auf der der Charakter erscheint.
	teleportHeight = 3.5,
	--- Sekunden, die der Server maximal auf das Streaming des Zielortes wartet.
	streamTimeout = 5,
}

--- Rückweg in die Lobby. Reihenfolge der Suche: Spawn des Zeitalters (MapService), Teil mit diesem Tag, Teil mit
--- diesem Namen, gemerkte Position vor dem Besuch, irgendein SpawnLocation, Ersatzposition.
Park.lobby = {
	spawnTag = "LobbySpawn",
	spawnName = "LobbySpawn",
	fallbackPosition = Vector3.new(0, 10, 0),
}

Park.colors = {
	steel = Color3.fromRGB(78, 86, 94),
	steelDark = Color3.fromRGB(46, 52, 58),
	concrete = Color3.fromRGB(150, 150, 142),
	mesh = Color3.fromRGB(60, 68, 74),
	wire = Color3.fromRGB(70, 255, 170),
	wireDim = Color3.fromRGB(30, 140, 95),
	spark = Color3.fromRGB(190, 255, 230),
	warnYellow = Color3.fromRGB(255, 204, 0),
	warnBlack = Color3.fromRGB(25, 25, 25),
	gateLight = Color3.fromRGB(255, 170, 40),
	spawn = Color3.fromRGB(70, 190, 255),
	terminal = Color3.fromRGB(52, 60, 70),
	screen = Color3.fromRGB(70, 255, 170),
	signText = Color3.fromRGB(255, 240, 205),
	trunk = Color3.fromRGB(110, 78, 50),
	palmTrunk = Color3.fromRGB(150, 116, 74),
	leaf = Color3.fromRGB(62, 140, 52),
	leafLight = Color3.fromRGB(96, 168, 62),
	leafDark = Color3.fromRGB(40, 104, 44),
	fern = Color3.fromRGB(70, 150, 60),
	rock = Color3.fromRGB(128, 128, 120),
	rockDark = Color3.fromRGB(98, 100, 96),
}

--- Park-Terminal öffnet sich von selbst (14.12.2026, Wunsch des Nutzers): waagrechter Abstand zum Terminal in Studs.
--- `enter` löst einmal aus, erst nach Entfernen über `leave` wieder.
Park.terminalAutoOpen = { enter = 6, leave = 11 }

Park.text = {
	--- %s = Anzeigename des Besitzers.
	signTitle = "Dino Park of %s",
	gateTitle = "DINO PARK",
	warning = "HOCHSPANNUNG",
	warningSub = "Do not touch!",
	terminalTitle = "PARK-TERMINAL",
	terminalAction = "Display dinos",
	terminalObject = "Park-Terminal",
	terminalVisitor = "Only the owner can display dinos here.",
	returnAction = "Back to lobby",
	returnObject = "Portal",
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

--- Nummer eines Platz-Schlüssels (nur die genaue Schreibweise "p1".."p<slotCount>"), sonst nil.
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

--- Breite (X) und Tiefe (Z) des Geheges.
function Park.getPlotSize(): Vector2
	return Vector2.new(Park.size, Park.size)
end

--- Mitte einer Parzelle auf Bodenhöhe (Nummer 1..world.maxPlots), ohne Drehung.
function Park.getPlotCFrame(plotIndex: number): CFrame
	local w = Park.world
	-- 21.12.2026: je Park-Art ein eigenes Raster (Config/ParkThemes): 1..40 Dino, 41..80 Drachen, 81..120 Unterwasser
	local i = (plotIndex - 1) % ParkThemes.perTheme
	local origin = ParkThemes.get(plotIndex).origin or w.origin
	local col = i % w.columns
	local row = math.floor(i / w.columns)
	return CFrame.new(origin + Vector3.new(col * w.pitch.X, 0, row * w.pitch.Y))
end

--- Ankunftspunkt (Mitte des Ankunftskreises vor dem Tor, Blick zum Tor), auf Bodenhöhe.
function Park.getEntryCFrame(plotIndex: number): CFrame
	local pos = Vector3.new(0, 0, Park.size / 2 + Park.front.spawnDistance)
	return Park.getPlotCFrame(plotIndex) * CFrame.lookAt(pos, pos + Vector3.new(0, 0, -1))
end

local function frontCFrame(plotIndex: number, at: Vector3): CFrame
	local f = Park.front
	local pos = Vector3.new(at.X, 0, Park.size / 2 + at.Z)
	local target = Vector3.new(f.faceTarget.X, 0, Park.size / 2 + f.faceTarget.Z)
	return Park.getPlotCFrame(plotIndex) * CFrame.lookAt(pos, target)
end

--- Lage des Terminals (Fuss auf Bodenhöhe; -Z des CFrames zeigt zum Betrachter vor dem Bildschirm).
function Park.getTerminalCFrame(plotIndex: number): CFrame
	return frontCFrame(plotIndex, Park.front.terminal)
end

--- Lage des Rückkehr-Portals (Fuss auf Bodenhöhe, Blick zum Vorplatz).
function Park.getReturnCFrame(plotIndex: number): CFrame
	return frontCFrame(plotIndex, Park.front.returnPortal)
end

--- Grösse im Park aus natürlichem Massstab (Seltenheit × Level, DinoBuilder.scaleFor) und Modellgrösse bei
--- Massstab 1 (ModelDef.size, {x, y, z}). Sehr grosse Tiere werden verkleinert.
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
-- Landschaft (berechnet, für alle Parzellen gleich)
---------------------------------------------------------------------------

export type Circle = { x: number, z: number, r: number }
export type Plant = { x: number, z: number, kind: string, size: number, yaw: number, tint: number }
export type Landscape = {
	ponds: { Circle },
	sandbars: { { x: number, z: number, len: number, width: number, yaw: number } },
	paths: { { Vector2 } },
	hills: { { x: number, z: number, r: number, h: number } },
	boulders: { Circle },
	trees: { Plant },
	bushes: { Plant },
	rocks: { Plant },
	outerTrees: { Plant },
	walk: { Vector2 },
	obstacles: { Circle },
}

--- Teiche (Mitte x, z, Radius), Sandbänke, Weg, Hügel und Felsbrocken (Terrain) von Hand gesetzt;
--- Bäume, Büsche, Felsen und Laufpunkte werden daraus berechnet.
Park.landscapeSpec = {
	seed = 1313,
	ponds = {
		-- 13.12.2026: grössere Seen
		{ x = -80, z = -45, r = 40 },
		{ x = 96, z = 38, r = 32 },
		{ x = -78, z = 108, r = 22 },
		{ x = 62, z = -118, r = 24 },
	},
	sandbars = {
		{ x = -40, z = -82, len = 44, width = 13, yaw = 20 },
		{ x = 126, z = 70, len = 32, width = 11, yaw = -35 },
		{ x = -116, z = -110, len = 28, width = 10, yaw = 70 },
		{ x = 28, z = -146, len = 26, width = 9, yaw = 10 },
		{ x = -40, z = 130, len = 22, width = 9, yaw = -20 },
	},
	paths = {
		{ Vector2.new(0, 200), Vector2.new(0, 120), Vector2.new(20, 70), Vector2.new(15, 10) },
		{
			Vector2.new(15, 10),
			Vector2.new(-25, -18),
			Vector2.new(-16, -100),
			Vector2.new(40, -78),
			Vector2.new(56, -20),
			Vector2.new(15, 10),
		},
	},
	pathWidth = 9,
	hills = {
		{ x = 132, z = -122, r = 42, h = 9 },
		{ x = -132, z = 40, r = 36, h = 8 },
		{ x = 122, z = 132, r = 30, h = 6 },
		{ x = -136, z = -150, r = 28, h = 6 },
		{ x = 20, z = -40, r = 26, h = 3 },
	},
	boulders = {
		{ x = -140, z = -10, r = 5 },
		{ x = -118, z = -76, r = 6 },
		{ x = 140, z = 0, r = 5 },
		{ x = 76, z = -94, r = 4 },
		{ x = -94, z = 128, r = 4 },
		{ x = 140, z = -150, r = 7 },
		{ x = -150, z = 70, r = 6 },
	},
	--- Anzahl (vor `density`) und Grössen.
	treeCount = 85,
	bushCount = 150,
	rockCount = 40,
	outerTreeCount = 90,
	--- Anteil der Baumarten (Rest = Laubbaum).
	palmShare = 0.4,
	pineShare = 0.12,
}

local landscapeCache: Landscape? = nil

local function distToSegment(px: number, pz: number, a: Vector2, b: Vector2): number
	local abx, abz = b.X - a.X, b.Y - a.Y
	local len2 = abx * abx + abz * abz
	local t = if len2 > 0 then math.clamp(((px - a.X) * abx + (pz - a.Y) * abz) / len2, 0, 1) else 0
	local cx, cz = a.X + abx * t, a.Y + abz * t
	return math.sqrt((px - cx) ^ 2 + (pz - cz) ^ 2)
end

--- Abstand zum nächsten Weg (Studs).
function Park.distToPath(x: number, z: number): number
	local best = math.huge
	for _, line in Park.landscapeSpec.paths do
		for i = 1, #line - 1 do
			best = math.min(best, distToSegment(x, z, line[i], line[i + 1]))
		end
	end
	return best
end

local function inCircles(x: number, z: number, list: { Circle }, margin: number): boolean
	for _, c in list do
		local r = c.r + margin
		if (x - c.x) ^ 2 + (z - c.z) ^ 2 < r * r then
			return true
		end
	end
	return false
end

--- Die Landschaft (gecacht). Alle Werte lokal zur Parzellen-Mitte.
function Park.getLandscape(): Landscape
	if landscapeCache then
		return landscapeCache
	end
	local spec = Park.landscapeSpec
	local rng = Random.new(spec.seed)
	local half = Park.size / 2
	local w = Park.wander

	local ponds: { Circle } = {}
	for _, p in spec.ponds do
		table.insert(ponds, { x = p.x, z = p.z, r = p.r })
	end
	local boulders: { Circle } = {}
	for _, b in spec.boulders do
		table.insert(boulders, { x = b.x, z = b.z, r = b.r })
	end

	local taken: { Circle } = {}
	local function free(x: number, z: number, r: number): boolean
		if inCircles(x, z, ponds, r + 5) or inCircles(x, z, boulders, r + 2) or inCircles(x, z, taken, r) then
			return false
		end
		if Park.distToPath(x, z) < spec.pathWidth / 2 + r + 1 then
			return false
		end
		-- Vorplatz hinter dem Tor frei lassen
		if math.abs(x) < 22 and z > half - 40 then
			return false
		end
		return true
	end

	--- `foot` = Platzbedarf (Radius) je Grösseneinheit.
	local function scatter(count: number, inset: number, minR: number, maxR: number, foot: number, pick: (number) -> string): { Plant }
		local out: { Plant } = {}
		local attempts = 0
		while #out < count and attempts < count * 30 do
			attempts += 1
			local x = rng:NextNumber(-half + inset, half - inset)
			local z = rng:NextNumber(-half + inset, half - inset)
			local size = rng:NextNumber(minR, maxR)
			if free(x, z, size * foot) then
				table.insert(out, {
					x = x,
					z = z,
					kind = pick(rng:NextNumber()),
					size = size,
					yaw = rng:NextNumber(0, math.pi * 2),
					tint = rng:NextNumber(),
				})
				table.insert(taken, { x = x, z = z, r = size * foot })
			end
		end
		return out
	end

	local trees = scatter(spec.treeCount, 12, 0.8, 1.35, 6, function(v)
		if v < spec.palmShare then
			return "palm"
		elseif v < spec.palmShare + spec.pineShare then
			return "pine"
		end
		return "broad"
	end)
	local rocks = scatter(spec.rockCount, 10, 1.2, 3.4, 1.2, function(v)
		return if v < 0.5 then "boulder" else "flat"
	end)
	-- Felsen am Teichrand (am Sand), damit die Ufer lebendig wirken
	for _, p in ponds do
		for _ = 1, 3 do
			local a = rng:NextNumber(0, math.pi * 2)
			local d = p.r + rng:NextNumber(2, 5)
			table.insert(rocks, {
				x = p.x + math.cos(a) * d,
				z = p.z + math.sin(a) * d,
				kind = "boulder",
				size = rng:NextNumber(1.4, 2.8),
				yaw = rng:NextNumber(0, math.pi * 2),
				tint = rng:NextNumber(),
			})
		end
	end
	local bushes = scatter(spec.bushCount, 8, 0.7, 1.4, 2.2, function(v)
		if v < 0.45 then
			return "fern"
		elseif v < 0.8 then
			return "bush"
		end
		return "grass"
	end)

	-- Waldstreifen ausserhalb des Zauns (Seiten und hinten, vorn nur neben dem Vorplatz)
	local outerTrees: { Plant } = {}
	local outer = math.min(Park.world.pitch.X / 2, 230) -- 20.12.2026: Streifen wie bei Abstand 460
	local tries = 0
	while #outerTrees < spec.outerTreeCount and tries < spec.outerTreeCount * 20 do
		tries += 1
		local x = rng:NextNumber(-outer, outer)
		local z = rng:NextNumber(-outer, outer)
		local insideFence = math.abs(x) < half + 10 and math.abs(z) < half + 10
		local nearPlaza = math.abs(x) < Park.front.plazaHalfWidth + 16 and z > half - 5
		if not insideFence and not nearPlaza then
			local v = rng:NextNumber()
			table.insert(outerTrees, {
				x = x,
				z = z,
				kind = if v < 0.35 then "palm" elseif v < 0.6 then "pine" else "broad",
				size = rng:NextNumber(1.0, 1.6),
				yaw = rng:NextNumber(0, math.pi * 2),
				tint = rng:NextNumber(),
			})
		end
	end

	-- Hindernisse für die Dinos
	local obstacles: { Circle } = {}
	for _, t in trees do
		table.insert(obstacles, { x = t.x, z = t.z, r = w.treeMargin })
	end
	for _, r in rocks do
		table.insert(obstacles, { x = r.x, z = r.z, r = r.size + w.rockMargin })
	end
	for _, b in boulders do
		table.insert(obstacles, { x = b.x, z = b.z, r = b.r + w.rockMargin })
	end
	for _, p in ponds do
		table.insert(obstacles, { x = p.x, z = p.z, r = p.r + w.pondMargin })
	end

	-- Laufpunkte: Raster mit etwas Versatz, ohne Hindernisse, Zaunrand und Tor-Bereich
	local walk: { Vector2 } = {}
	local limit = half - w.fenceInset
	local step = w.gridStep
	local x = -limit
	while x <= limit do
		local z = -limit
		while z <= limit do
			local px = x + rng:NextNumber(-step * 0.3, step * 0.3)
			local pz = z + rng:NextNumber(-step * 0.3, step * 0.3)
			local nearGate = math.abs(px) < Park.fence.gateWidth and pz > half - w.gateClear
			if not nearGate and not inCircles(px, pz, obstacles, 0) then
				table.insert(walk, Vector2.new(px, pz))
			end
			z += step
		end
		x += step
	end

	local hills = {}
	for _, h in spec.hills do
		table.insert(hills, { x = h.x, z = h.z, r = h.r, h = h.h })
	end
	local sandbars = {}
	for _, s in spec.sandbars do
		table.insert(sandbars, { x = s.x, z = s.z, len = s.len, width = s.width, yaw = math.rad(s.yaw) })
	end

	local result: Landscape = {
		ponds = ponds,
		sandbars = sandbars,
		paths = spec.paths,
		hills = hills,
		boulders = boulders,
		trees = trees,
		bushes = bushes,
		rocks = rocks,
		outerTrees = outerTrees,
		walk = walk,
		obstacles = obstacles,
	}
	landscapeCache = result
	return result
end

--- true, wenn die gerade Strecke a -> b keinen Teich, Baum oder Felsen schneidet und im Zaun bleibt.
function Park.isSegmentClear(a: Vector2, b: Vector2): boolean
	local land = Park.getLandscape()
	local limit = Park.size / 2 - Park.wander.fenceInset + 2
	if math.abs(b.X) > limit or math.abs(b.Y) > limit then
		return false
	end
	for _, c in land.obstacles do
		if distToSegment(c.x, c.z, a, b) < c.r then
			return false
		end
	end
	return true
end

--- Ungefähre Bodenhöhe (Hügel) an einer lokalen Stelle; der Client misst zusätzlich per Raycast.
function Park.groundHeight(x: number, z: number): number
	local y = 0
	for _, h in Park.landscapeSpec.hills do
		local d2 = (x - h.x) ^ 2 + (z - h.z) ^ 2
		if d2 < h.r * h.r then
			y = math.max(y, math.sqrt(h.r * h.r - d2) + h.h - h.r)
		end
	end
	return y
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

--- Seltenheits-ID eines Dinos/Hybriden ("Common" ... "Secret"), Ersatz "Common".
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

--- Anzeigename (Dino oder Hybrid), Ersatz: die ID.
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
		return nil
	end)
	if ok and type(name) == "string" then
		return name
	end
	return dinoId
end

--- Modellgrösse {x, y, z} bei Massstab 1. Folgt derselben Ersatz-Reihenfolge wie DinoBuilder:
--- eigenes Modell, Elternteil eines Hybriden, sonst Platzhalter.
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
