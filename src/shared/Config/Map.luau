--!strict
--[[
	Map.luau – Grundriss der neuen Map (Neubau Phase 1, Agent P1-MAP, 08.12.2026).

	Wird NICHT in Config/init.luau eingetragen. Direkt laden:

	    local Map = require(game:GetService("ReplicatedStorage").Shared.Config.Map)

	Eine Quelle für drei Leser:
	  - MapService (Server) baut daraus graue Klötze in Workspace.MapNeu, nur bei Map.enabled = true.
	  - Phase-2-Code (Server und Client) fragt Lage und Masse über Map.getLayout(), Map.getZone(...),
	    Map.getLuckWalls(), Map.stageAt(...) ab, statt Zahlen abzuschreiben.
	  - tools/mapview (Python) liest dieselben Tabellen und rendert Draufsicht und Ansichten.
	  Darum stehen in den Daten-Tabellen nur Zahlen, Texte, Tabellen und hex("#RRGGBB"). Keine Verweise auf andere
	  Felder. Abgeleitete Werte rechnet Map.getLayout(). Der Python-Port steht in tools/mapview/layout.py: bei
	  Änderungen an getLayout dort nachziehen.

	Koordinaten (lokal, Studs): Nullpunkt = Mitte des Lobby-Platzes auf Bodenhöhe. +X = Osten, -Z = Norden.
	Der Weg führt nach Norden: Lobby -> Trichter -> Gang -> Trias -> Jura -> Kreide -> Eiszeit.
	Welt = Map-Nullpunkt + lokal (keine Drehung). Den Nullpunkt setzt MapService (Attribut `Origin` am Ordner).
	Blickrichtung `face` in Grad wie CFrame.Angles(0, math.rad(face), 0): 0 = Norden (-Z), 90 = Westen (-X),
	180 = Süden (+Z), -90 = Osten (+X).

	Glück-Schwellen stehen NICHT hier. Sie kommen zur Laufzeit aus Worlds.getThreshold(stageId, rebirths).
	Die Etappen (IDs, Reihenfolge) kommen aus Config/Worlds.luau (Worlds.stagesOf).

	Grundriss, Masse, Verträge und Bau-Regeln für Phase 2: docs/systeme/Map.md.
]]

local Worlds = require(script.Parent.Worlds)

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local Map = {}

---------------------------------------------------------------------------
-- Schalter
---------------------------------------------------------------------------

--- Hauptschalter. false = MapService baut nichts, die alte Lobby (LobbyService) bleibt allein.
Map.enabled = false

--- "auto": Steht die alte Lobby (Workspace.<preview.oldLobbyFolder>), baut MapService eine Vorschau daneben
--- (versetzt, Verträge stumm). Sonst baut er live am Nullpunkt mit aktiven Verträgen.
--- "live": immer live (erst, wenn LobbyService die alte Lobby nicht mehr baut). "preview": immer Vorschau.
Map.mode = "auto"

--- Ordner in Workspace.
Map.folderName = "MapNeu"

--- Weltlage des Nullpunkts im Live-Betrieb (Mitte des Lobby-Platzes, Bodenhöhe).
Map.origin = { 0, 0, 0 }

--- Vorschau neben der alten Lobby (Phase 1, Studio-Test). Verträge bekommen die Vorsilbe, keine Tags, keine
--- Prompts, der Spawn ist aus. So stört die Vorschau die laufende Lobby nicht.
Map.preview = {
	offset = { -1600, 0, 0 },
	namePrefix = "Vorschau_",
	oldLobbyFolder = "Lobby",
}

---------------------------------------------------------------------------
-- Farben
---------------------------------------------------------------------------

--- Map-Farben aus dem Stil-System (Auftrag "Map-Farben und Licht"). Für Phase 2.
Map.palette = {
	grass = hex("#6FD84A"),
	grassDark = hex("#4AAE34"),
	moss = hex("#5FCB3A"),
	rockCool = hex("#8C8F9E"),
	rockCoolDark = hex("#6E7180"),
	rockWarm = hex("#B07A4F"),
	sandstone = hex("#E8C98F"),
	sandstoneDark = hex("#D9B373"),
	water = hex("#39C4FF"),
	foam = hex("#FFFFFF"),
	wood = hex("#A0683A"),
	roof = hex("#E2553B"),
	--- Regel: alles, womit man interagieren kann, hat diesen Akzent, ein leichtes Leuchten und ein schwebendes Schild.
	accent = hex("#FFB627"),
}

--- Graue Klötze (nur Phase 1). Alle Werte stammen aus dem Stil-System (Fels, Grau-Button, Rot/Grün-Button, Tafel).
Map.blockout = {
	floor = hex("#B9BEC9"),
	floorAlt = hex("#C4CAD3"),
	ramp = hex("#7D8494"),
	terrace = hex("#8C8F9E"),
	cliff = hex("#6E7180"),
	accent = hex("#FFB627"),
	spawn = hex("#FFFFFF"),
	opening = hex("#14141F"),
	sign = hex("#1F2347"),
	signText = hex("#FFFFFF"),
	wallLocked = hex("#FF5C7A"),
	wallOpen = hex("#8CF03C"),
	material = "SmoothPlastic",
	--- Schrift der Platzhalter-Schilder (Stil-System: Titel LuckiestGuy, Text FredokaOne).
	titleFont = "LuckiestGuy",
	textFont = "FredokaOne",
}

---------------------------------------------------------------------------
-- Lobby (Schlucht)
---------------------------------------------------------------------------

Map.lobby = {
	--- Quadratischer Platz: 2 × plazaHalf Studs Kantenlänge. Boden-Oberkante = Y 0.
	plazaHalf = 100,
	floorThickness = 4,
	--- Terrassen-Berge im Westen, Süden und Osten. Stufe 1 ist die innerste und tiefste. Jede Stufe ist `rise` höher
	--- und beginnt `depth` weiter aussen. Die Nordseite ist offen.
	terraces = { count = 4, rise = 12, depth = 24 },
	--- Bergkamm hinter der obersten Terrasse: Tiefe und Höhen je Abschnitt (gleich lange Abschnitte, über Y 0).
	ridge = {
		depth = 60,
		west = { 112, 134, 104 },
		south = { 104, 128, 146, 120 },
		east = { 108, 140, 116 },
	},
	--- Tribüne (Stadion-Stufen) in der Mitte des Südbergs: ersetzt dort die Terrassen ab Stufe `fromTier`.
	--- Gleiche Neigung wie die Terrassen (rise/depth), nur feinere, begehbare Stufen.
	stands = { halfWidth = 56, fromTier = 2, stepRise = 2, stepDepth = 4 },
	--- Trichter an der offenen Nordseite: Bänder nach Norden, jedes mit halber Öffnungsbreite. Danach folgt der Gang.
	funnel = {
		height = 56,
		bands = {
			{ depth = 20, openHalf = 70 },
			{ depth = 20, openHalf = 50 },
		},
	},
}

--- Spawn: Blick auf den Fuser (links vorne) und den offenen Gang (geradeaus). pos = { x, z }.
Map.spawn = {
	name = "LobbySpawn",
	tag = "LobbySpawn",
	pos = { 44, 58 },
	face = 20,
	size = { 14, 0.6, 14 },
}

--[[
	Stationen der Lobby (Platzhalter). pos = { x, z } Mitte der Grundfläche, size = { Breite, Tiefe } im eigenen
	Rahmen (Breite quer zur Blickrichtung), height = Platzhalter-Höhe, face = Blickrichtung (vorne = Prompt-Seite),
	floorY = Bodenhöhe (Standard 0). region = Bau-Modul in MapService/Regions. zone/kind = Vertrag (Zonen-Model).
]]
Map.stations = {
	{ id = "Fuser", region = "Fuser", zone = "Lab", kind = "Lab", pos = { 0, -8 }, size = { 44, 32 }, height = 26, face = 180 },
	{ id = "BattleGate", region = "Lobby", zone = "Battle", kind = "Battle", pos = { 0, 92 }, size = { 44, 16 }, height = 30, face = 0 },
	{ id = "Leaderboards", region = "Lobby", zone = "Leaderboards", kind = "Leaderboards", pos = { -98, 0 }, size = { 152, 4 }, height = 26, face = -90 },
	{ id = "Shop", region = "Lobby", zone = "Shop", kind = "Shop", pos = { -58, -58 }, size = { 26, 18 }, height = 16, face = -135 },
	{ id = "Trade", region = "Lobby", zone = "Trade", kind = "Trade", pos = { 58, -58 }, size = { 26, 18 }, height = 14, face = 135 },
	{ id = "ParkGate", region = "Lobby", zone = "Park", kind = "Park", pos = { 96, 4 }, size = { 32, 10 }, height = 26, face = 90 },
	{ id = "VipLounge", region = "Lobby", zone = "VipLounge", kind = "Vip", pos = { -78, 112 }, size = { 36, 22 }, height = 14, face = 0, floorY = 12 },
}

--- Bestenlisten-Wand: Tafeln (eine pro Liste in Config/Leaderboards.order) auf der Station "Leaderboards".
Map.boards = {
	size = { 13, 17 },
	spacing = 16,
	bottom = 4,
	rows = 10,
	pixelsPerStud = 40,
}

--- VIP-Lounge: Tür im Terrassen-Fuss (Platz-Ebene), Lounge oben auf Terrasse 1. Zutritt nur per Server-Versetzen.
--- door = { x, z } auf Platz-Ebene. Die Marker rechnet der Bauer aus Tür und Lounge.
Map.vip = {
	door = { -78, 100 },
	doorSize = { 8, 10 },
	outsideDistance = 8,
	--- Gamepass-Schlüssel (Config/Monetization.luau). Der Server prüft MonetizationService.ownsPass.
	passKey = "VipLounge",
	--- So lange nach dem Beitritt gilt "Pässe werden noch geprüft" (Sekunden).
	ownershipWaitSeconds = 30,
	--- Server-Toleranz (Studs) über maxActivationDistance des Prompts.
	serverDistanceSlack = 12,
}

---------------------------------------------------------------------------
-- Gang
---------------------------------------------------------------------------

Map.corridor = {
	length = 72,
	halfWidth = 36,
	wallHeight = 48,
	--- Aussenkante der Gangwände (trifft die Felswände der Ebenen).
	wallOuterHalf = 130,
	--- Torbogen an beiden Enden.
	arch = { height = 36, thickness = 8, pillarWidth = 6, lintel = 8 },
	--- Abstand der Fackel-Platzhalter an den Wänden.
	torchSpacing = 18,
}

---------------------------------------------------------------------------
-- Ebenen (Zeitalter) und Zonen (Etappen I/II/III)
---------------------------------------------------------------------------

Map.levels = {
	--- Begehbare halbe Breite jeder Ebene (Boden 2 × floorHalf).
	floorHalf = 100,
	--- Felswände links und rechts (aussen an floorHalf).
	sideWallThickness = 30,
	--- Länge (Nord-Süd) jeder Zone und Lücke für die kleine Sperre zwischen zwei Zonen.
	zoneLength = 120,
	zoneGap = 4,
	--- Gürtel vor jeder Ebene ab der zweiten: Rampe (Höhenunterschied) und Plattform mit der grossen Glückswand.
	belt = { rampDepth = 16, platformDepth = 24 },
	--- Abschluss hinter der letzten Zone.
	endCap = { depth = 30, height = 90 },
	--- Reihenfolge = Weg nach Norden. Etappen kommen aus Worlds.stagesOf(world). highlights = Bau-Hinweise (Auftrag).
	list = {
		{ id = "Trias", world = "Trias", name = "Trias", floorY = 0, wallHeight = 70, highlights = "roter Sandstein, trockene Ebene, Schachtelhalme, Salzseen" },
		{ id = "Jura", world = "Jura", name = "Jura", floorY = 6, wallHeight = 74, highlights = "Dschungel, Riesenfarne, Mammutbäume, türkise Flüsse, Wasserfälle" },
		{ id = "Kreide", world = "Kreide", name = "Kreide", floorY = 12, wallHeight = 78, highlights = "Magnolien, Basaltfelsen, Vulkane mit Lava in der Ferne" },
		{ id = "Eiszeit", world = "Eiszeit", name = "Eiszeit", floorY = 18, wallHeight = 84, highlights = "Schnee, Gletscher, dunkle Tannen, Polarlicht" },
	},
}

--[[
	Zeitportale: EINES PRO ZONE (12), Mitte der Zone, Blick nach Süden (zum Eingang). Entscheid und Begründung:
	docs/systeme/Map.md, Abschnitt 3. Vertrag: Zonen-Model mit Attribut PortalId = Etappen-ID ("Jura_2").
	Zonen-Name: Etappe I heisst wie bisher "Portal_<Welt>" (Worlds: Welt-ID = Etappe I; Tutorial, Wegweiser und
	DrawUI nutzen diese Namen), Etappe II/III "Portal_<Etappen-ID>" (z. B. "Portal_Jura_2").
]]
Map.portals = {
	size = { 32, 20 },
	height = 24,
	face = 180,
	--- Verschiebung nach Norden ab Zonen-Mitte (Studs, 0 = Mitte).
	offset = 0,
	plane = { width = 18, height = 16, bottom = 1.5 },
	swirlCount = 3,
	swirlSize = 1.4,
	planeCenterY = 9.5,
	stageOneLegacyName = true,
}

---------------------------------------------------------------------------
-- Glückswände (Datenmodell; Optik und Server-Prüfung in Phase 2)
---------------------------------------------------------------------------

--[[
	Zwei Arten, beide quer über die ganze Ebenen-Breite:
	  big   zwischen zwei Zeitaltern (vor Etappe I der nächsten Welt), auf der Plattform des Gürtels.
	  small zwischen zwei Zonen derselben Welt (vor Etappe II und III).
	Jede Wand sperrt genau eine Etappe (`stageId`). Wer sie offen hat (Worlds.isUnlocked), darf durch, sonst schiebt
	der Server sanft zurück (pushBack). Schwelle: Worlds.getThreshold(stageId, rebirths) zur Laufzeit.
	Die Liste rechnet Map.getLuckWalls() aus den Ebenen (keine festen Zahlen).
]]
Map.luckWalls = {
	--- Phase 1: Platzhalter ohne Kollision (alle laufen durch). Phase 2 entscheidet pro Spieler.
	collide = false,
	--- Phase 2: so weit (Studs) schiebt der Server zurück, wenn die Etappe gesperrt ist.
	pushBack = 10,
	big = { height = 48, thickness = 2, pillar = 8, signSize = { 60, 12 }, signBottom = 30, transparency = 0.45 },
	small = { height = 16, thickness = 1, post = 3, signSize = { 24, 5 }, signBottom = 10, transparency = 0.55 },
}

---------------------------------------------------------------------------
-- Texte, Prompts, Schilder
---------------------------------------------------------------------------

Map.text = {
	--- Zonen der Lobby: Name (Schild, Prompt) und Aktion (Prompt). Portale: Name aus Worlds.stageName.
	zones = {
		Lab = { name = "Hybrid-Fuser", action = "Hybride erschaffen" },
		Battle = { name = "Kampf-Tor", action = "Kämpfen" },
		Leaderboards = { name = "Bestenlisten", action = "Ansehen" },
		Shop = { name = "Shop", action = "Einkaufen" },
		Trade = { name = "Handels-Ecke", action = "Tauschen" },
		Park = { name = "Dino-Park", action = "Park betreten" },
		VipLounge = { name = "VIP-Lounge", action = "Eintreten" },
	},
	portalAction = "Karten ziehen",
	corridorSign = "Zu den Zeitaltern",
	bigWallTitle = "{stage}",
	bigWallBody = "Benötigt {luck} Glück",
	smallWall = "{stage}: ab {luck} Glück",
	vipExitObject = "VIP-Lounge",
	vipExitAction = "Lounge verlassen",
	vipDenied = "Die VIP-Lounge ist nur mit dem VIP-Pass offen. Du findest ihn im Shop.",
	vipChecking = "Deine Pässe werden noch geprüft. Versuch es gleich noch einmal.",
	vipBusy = "Im Kampf oder Handel geht das nicht.",
	vipWelcome = "Willkommen in der VIP-Lounge!",
	vipLeft = "Du bist wieder in der Lobby.",
	boardsLoading = "Lade Bestenliste ...",
	boardsNote = "Wird alle 5 Minuten aktualisiert",
}

--- ProximityPrompt jeder Zone (wie Config/Lobby.luau `prompt`, eigene Kopie, damit die alte Datei wegfallen kann).
Map.prompt = {
	name = "ZonePrompt",
	maxActivationDistance = 14,
	holdDuration = 0,
	requiresLineOfSight = false,
}

--- Schwebende Namen über jeder Zone (Regel: schwebendes Schild bei allem Interaktiven).
Map.labels = {
	maxDistance = 220,
	size = { 260, 64 },
	--- Abstand über der Platzhalter-Höhe.
	above = 6,
}

---------------------------------------------------------------------------
-- Leistung und freie Bereiche
---------------------------------------------------------------------------

--- Teile-Budget je Bau-Modul (Richtwert Phase 2, Handy). MapService meldet Überschreitungen im Log.
Map.budgets = {
	Lobby = 2600,
	Fuser = 400,
	Corridor = 350,
	Trias = 1500,
	Jura = 1500,
	Kreide = 1500,
	Eiszeit = 1500,
	LuckWalls = 400,
}

--- Bau-Module in Reihenfolge (MapService/Regions/<Name>.luau). Jedes baut in einen eigenen Unterordner.
Map.regionOrder = { "Lobby", "Fuser", "Corridor", "Trias", "Jura", "Kreide", "Eiszeit", "LuckWalls" }

--- Freie Bereiche in WELT-Koordinaten (min, max): Die Map darf sie nie berühren (auch nicht als Vorschau).
Map.keepOut = {
	{ name = "Park", min = { 5850, -100, -150 }, max = { 7150, 300, 1550 } },
	{ name = "Kampf-Arena", min = { -400, 600, 8500 }, max = { 400, 1300, 9500 } },
}

---------------------------------------------------------------------------
-- Layout (abgeleitet, Client und Server gleich; Port: tools/mapview/layout.py)
---------------------------------------------------------------------------

export type Rect = { xMin: number, xMax: number, zMin: number, zMax: number }

export type ZoneLayout = {
	stageId: string,
	world: string,
	stage: number,
	name: string,
	--- Index in der Freischalt-Reihenfolge (1..12).
	order: number,
	zoneName: string,
	floorY: number,
	rect: Rect,
	--- Portal-Mitte (Boden) und Blickrichtung.
	portal: { x: number, z: number, face: number },
}

export type WallLayout = {
	id: string,
	kind: string,
	stageId: string,
	world: string,
	z: number,
	floorY: number,
	halfWidth: number,
	height: number,
	thickness: number,
}

export type LevelLayout = {
	id: string,
	world: string,
	name: string,
	index: number,
	floorY: number,
	wallHeight: number,
	rect: Rect,
	zones: { ZoneLayout },
	--- Gürtel davor (nil bei der ersten Ebene): Rampe zMax..rampZMin von fromY auf toY, Plattform bis zMin.
	belt: { zMax: number, rampZMin: number, zMin: number, fromY: number, toY: number, wallZ: number }?,
}

local function rect(xMin: number, xMax: number, zMin: number, zMax: number): Rect
	return { xMin = xMin, xMax = xMax, zMin = zMin, zMax = zMax }
end

--- Zonen-Name eines Portals (Vertrag "Portal_<Id>").
function Map.portalZoneName(stageId: string): string
	local def = Worlds.getStage(stageId)
	if def and def.stage == 1 and Map.portals.stageOneLegacyName then
		return "Portal_" .. def.world
	end
	return "Portal_" .. stageId
end

local cachedLayout: any = nil

--[[
	Alle abgeleiteten Lagen (lokale Koordinaten). Ergebnis wird gemerkt; nicht verändern.
	Felder: lobby { plaza, outerHalf, tiers, funnel, zMin }, corridor { rect, floorY }, levels { LevelLayout },
	zones { ZoneLayout } (12, Freischalt-Reihenfolge), walls { WallLayout }, endCap { rect, floorY },
	regions { [Modulname] = Rect }, bounds { xMin, xMax, zMin, zMax, yMin, yMax }.
]]
function Map.getLayout(): any
	if cachedLayout then
		return cachedLayout
	end
	local L: any = { levels = {}, zones = {}, walls = {}, regions = {} }

	-- Lobby
	local lobby = Map.lobby
	local half = lobby.plazaHalf
	local tc = lobby.terraces
	local outer = half + tc.count * tc.depth + lobby.ridge.depth
	local tiers = {}
	for i = 1, tc.count do
		table.insert(tiers, { index = i, inner = half + (i - 1) * tc.depth, top = i * tc.rise })
	end
	local z = -half
	local funnel = {}
	for _, band in lobby.funnel.bands do
		table.insert(funnel, { zMax = z, zMin = z - band.depth, openHalf = band.openHalf })
		z -= band.depth
	end
	L.lobby = {
		plaza = rect(-half, half, -half, half),
		outerHalf = outer,
		ridgeInner = half + tc.count * tc.depth,
		tiers = tiers,
		funnel = funnel,
		zMin = z,
		floorY = 0,
	}
	L.regions.Lobby = rect(-outer, outer, z, outer)

	-- Gang
	local c = Map.corridor
	L.corridor = { rect = rect(-c.halfWidth, c.halfWidth, z - c.length, z), floorY = 0 }
	L.regions.Corridor = rect(-math.max(c.wallOuterHalf, outer), math.max(c.wallOuterHalf, outer), z - c.length, z)
	z -= c.length

	-- Ebenen, Zonen, Wände
	local lv = Map.levels
	local fh = lv.floorHalf
	local outerLevel = fh + lv.sideWallThickness
	local order = 0
	local previous: any = nil
	for index, def in lv.list do
		local level: any = {
			id = def.id,
			world = def.world,
			name = def.name,
			index = index,
			floorY = def.floorY,
			wallHeight = def.wallHeight,
			zones = {},
			belt = nil,
		}
		local stages = Worlds.stagesOf(def.world)
		if previous then
			local b = lv.belt
			local belt = {
				zMax = z,
				rampZMin = z - b.rampDepth,
				zMin = z - b.rampDepth - b.platformDepth,
				fromY = previous.floorY,
				toY = def.floorY,
				wallZ = z - b.rampDepth - b.platformDepth / 2,
			}
			level.belt = belt
			local first = stages[1]
			if first then
				table.insert(L.walls, {
					id = "Wall_" .. first.id,
					kind = "big",
					stageId = first.id,
					world = def.world,
					z = belt.wallZ,
					floorY = def.floorY,
					halfWidth = fh,
					height = Map.luckWalls.big.height,
					thickness = Map.luckWalls.big.thickness,
				})
			end
			z = belt.zMin
		end
		local levelTop = z
		for si, st in stages do
			if si > 1 then
				table.insert(L.walls, {
					id = "Wall_" .. st.id,
					kind = "small",
					stageId = st.id,
					world = def.world,
					z = z - lv.zoneGap / 2,
					floorY = def.floorY,
					halfWidth = fh,
					height = Map.luckWalls.small.height,
					thickness = Map.luckWalls.small.thickness,
				})
				z -= lv.zoneGap
			end
			order += 1
			local zr = rect(-fh, fh, z - lv.zoneLength, z)
			local zone = {
				stageId = st.id,
				world = def.world,
				stage = st.stage,
				name = st.name,
				order = order,
				zoneName = Map.portalZoneName(st.id),
				floorY = def.floorY,
				rect = zr,
				portal = { x = 0, z = z - lv.zoneLength / 2 - Map.portals.offset, face = Map.portals.face },
			}
			table.insert(level.zones, zone)
			table.insert(L.zones, zone)
			z -= lv.zoneLength
		end
		level.rect = rect(-fh, fh, z, levelTop)
		L.regions[def.id] = rect(-outerLevel, outerLevel, z, levelTop)
		table.insert(L.levels, level)
		previous = level
	end

	-- Abschluss
	local cap = lv.endCap
	local lastY = if previous then previous.floorY else 0
	L.endCap = { rect = rect(-outerLevel, outerLevel, z - cap.depth, z), floorY = lastY, height = cap.height }
	z -= cap.depth

	-- Gürtel gehören zum Modul LuckWalls (Rahmen über alle Gürtel)
	local beltMin, beltMax = math.huge, -math.huge
	for _, level in L.levels do
		if level.belt then
			beltMin = math.min(beltMin, level.belt.zMin)
			beltMax = math.max(beltMax, level.belt.zMax)
		end
	end
	if beltMin < beltMax then
		L.regions.LuckWalls = rect(-outerLevel, outerLevel, beltMin, beltMax)
	end

	local yMax = 0
	for _, h in lobby.ridge.west do
		yMax = math.max(yMax, h)
	end
	for _, h in lobby.ridge.south do
		yMax = math.max(yMax, h)
	end
	for _, h in lobby.ridge.east do
		yMax = math.max(yMax, h)
	end
	yMax = math.max(yMax, lastY + cap.height)
	L.bounds = { xMin = -outer, xMax = outer, zMin = z, zMax = outer, yMin = -lobby.floorThickness, yMax = yMax }
	cachedLayout = L
	return L
end

--- Zone (Etappe) nach Etappen-ID, Welt-ID (= Etappe I) oder Zonen-Name. nil, wenn unbekannt.
function Map.getZone(id: string): ZoneLayout?
	local layout = Map.getLayout()
	local stageId = Worlds.toStage(id)
	for _, zone in layout.zones do
		if zone.stageId == stageId or zone.zoneName == id then
			return zone
		end
	end
	return nil
end

--- Ebene nach Welt-ID.
function Map.getLevel(worldId: string): LevelLayout?
	for _, level in Map.getLayout().levels do
		if level.world == worldId or level.id == worldId then
			return level
		end
	end
	return nil
end

--- Alle Glückswände (gross und klein), von Süden nach Norden.
function Map.getLuckWalls(): { WallLayout }
	return Map.getLayout().walls
end

--- Station der Lobby nach id ("Fuser", "BattleGate", ...).
function Map.getStation(id: string): any
	for _, def in Map.stations do
		if def.id == id then
			return def
		end
	end
	return nil
end

--- Etappe an einer LOKALEN Position, sonst nil (Lobby, Gang, Gürtel vor der Wand). Eine Zone beginnt schon an
--- der Mitte ihrer Wand (kleine Sperre: Mitte der Lücke, grosse Wand: Mitte der Plattform).
--- Für die Server-Prüfung der Glückswände (Phase 2): Welt-Position minus Nullpunkt übergeben.
function Map.stageAt(localPos: Vector3): string?
	local layout = Map.getLayout()
	for _, zone in layout.zones do
		local r = zone.rect
		local top = r.zMax
		if zone.stage > 1 then
			top += Map.levels.zoneGap / 2
		elseif zone.order > 1 then
			top += Map.levels.belt.platformDepth / 2
		end
		if localPos.Z >= r.zMin and localPos.Z <= top and math.abs(localPos.X) <= r.xMax then
			return zone.stageId
		end
	end
	return nil
end

--- Nullpunkt in Welt-Koordinaten für live (false) oder Vorschau (true).
function Map.getOrigin(preview: boolean?): Vector3
	local o = Map.origin
	local base = Vector3.new(o[1], o[2], o[3])
	if preview then
		local off = Map.preview.offset
		return base + Vector3.new(off[1], off[2], off[3])
	end
	return base
end

--- Berührt die Map (Bounding-Box ab `origin`) einen freien Bereich? Rückgabe: Name des Bereichs oder nil.
function Map.findKeepOutConflict(origin: Vector3): string?
	local b = Map.getLayout().bounds
	local minV = origin + Vector3.new(b.xMin, b.yMin, b.zMin)
	local maxV = origin + Vector3.new(b.xMax, b.yMax, b.zMax)
	for _, area in Map.keepOut do
		local aMin, aMax = area.min, area.max
		local overlap = minV.X < aMax[1] and maxV.X > aMin[1]
			and minV.Y < aMax[2] and maxV.Y > aMin[2]
			and minV.Z < aMax[3] and maxV.Z > aMin[3]
		if overlap then
			return area.name
		end
	end
	return nil
end

--- Text mit Platzhaltern füllen: Map.fill(Map.text.bigWallBody, { luck = "5'000" }).
function Map.fill(template: string, values: { [string]: any }?): string
	local map = values or {}
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		local value = map[key]
		if value == nil then
			return "{" .. key .. "}"
		end
		return tostring(value)
	end))
end

return Map
