--!strict
--[[
	Map.luau – Bauplan der neuen Map: Main Lobby mit Riesen-Kampfarena (Neubau Phase 2, Stufe A Graubox, 08.12.2026).

	Wird NICHT in Config/init.luau eingetragen. Direkt laden:

	    local Map = require(game:GetService("ReplicatedStorage").Shared.Config.Map)

	Aufbau (Referenzbild referenzen/Referenzen/13_Main-Lobby-Arena.webp, Auftrag referenzen/Map-Lobby-Arena_Prompt.md):
	  - EIN Bauplan: Lobby-Platz (Tribüne mit Eier-Shop, 2 Bestenlisten-Tafeln, Zeitalter-Portal in der Mitte,
	    Fusions-Maschine, Park-Portal, Bänke, Glaswand) und direkt davor die Kampfarena (abgesenkt), rundherum
	    Wiese, Wald und Berg-Kulisse.
	  - Dieser Bauplan steht VIERMAL in der Welt: je Zeitalter (Trias, Jura, Kreide, Eiszeit) eine Kopie an einem
	    eigenen Ort (Map.ages[i].origin). Gleiche Masse und Stationen, nur das Theme (Farben) unterscheidet sich.
	  - Das Zeitalter-Portal führt in die Lobby des nächsten Zeitalters. Ob ein Spieler darf, entscheidet die
	    Spiellogik über einen Haken (MapService.setAgeGate). Glückswände, Ebenen, Gang und Zonen I/II/III gibt es
	    nicht mehr (Entscheid 08.12.2026, docs/NEUBAU_ENTSCHEIDE.md).

	Eine Quelle für drei Leser:
	  - MapService (Server) baut daraus graue Klötze in Workspace.MapNeu, nur bei Map.enabled = true.
	  - Code in Server und Client fragt Lage und Masse über Map.getLayout(), Map.getAgeOrigin(...),
	    Map.getArenaOrigin(...) ab, statt Zahlen abzuschreiben.
	  - tools/mapview (Python) liest dieselben Tabellen und rendert die Bilder. Darum stehen in den Daten-Tabellen
	    nur Zahlen, Texte, Tabellen und hex("#RRGGBB"). Abgeleitete Werte rechnet Map.getLayout(). Der Python-Port
	    steht in tools/mapview/layout.py: bei Änderungen an getLayout dort nachziehen.

	Koordinaten (lokal je Zeitalter, Studs): Nullpunkt = Mitte des Lobby-Platzes auf Bodenhöhe. +X = Osten,
	-Z = Norden. Die Lobby liegt im Norden, die Arena im Süden (+Z). Welt = Nullpunkt des Zeitalters + lokal
	(keine Drehung). Blickrichtung `face` in Grad wie CFrame.Angles(0, math.rad(face), 0): 0 = Norden (-Z),
	90 = Westen (-X), 180 = Süden (+Z), -90 = Osten (+X).

	Masse: 1 m ≈ 3,5 Studs (Map.scale). Doku mit Masstabellen: docs/systeme/Map.md.
]]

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
--- (versetzt, Verträge stumm). Sonst baut er live mit aktiven Verträgen.
--- "live": immer live (erst, wenn LobbyService die alte Lobby nicht mehr baut). "preview": immer Vorschau.
Map.mode = "auto"

--- Ordner in Workspace.
Map.folderName = "MapNeu"

--- Vorschau neben der alten Lobby (Studio-Test): alle Zeitalter um `offset` versetzt. Verträge bekommen die
--- Vorsilbe, keine Tags, keine Prompts, Spawns aus. So stört die Vorschau die laufende Lobby nicht.
Map.preview = {
	offset = { -1600, 0, 0 },
	namePrefix = "Vorschau_",
	oldLobbyFolder = "Lobby",
}

---------------------------------------------------------------------------
-- Massstab (für Prüfung und Bilder)
---------------------------------------------------------------------------

Map.scale = {
	--- 1 m in Studs (Auftrag).
	studsPerMeter = 3.5,
	--- Lauftempo für die Wegzeiten in der Doku (Humanoid.WalkSpeed Standard).
	walkSpeed = 16,
	--- Vergleichsfiguren in den Bildern: Avatar (Studs), mittlerer Dino und Riesen-Dino (Meter).
	avatarHeight = 5,
	dinoMediumMeters = 5,
	dinoGiantMeters = 25,
}

---------------------------------------------------------------------------
-- Zeitalter (4 Kopien desselben Bauplans)
---------------------------------------------------------------------------

--[[
	Reihenfolge = Weg durch die Portale. `world` = Welt-ID aus Config/Worlds.luau. `origin` = Weltlage des
	Nullpunkts (Mitte Lobby-Platz) im Live-Betrieb. Die Orte liegen 4000 Studs auseinander (eine Kopie reicht mit
	Berg-Kulisse von z -700 bis +1150), weit weg vom Park (6000, 0, 0) und vom alten Kampf-Ort (0, 900, 9000).
	`theme` = Schlüssel in Map.themes. Das erste Zeitalter ist das Heim-Zeitalter: Sein Spawn trägt den Vertrag
	"LobbySpawn" (Name und Tag).
]]
Map.ages = {
	{ id = "Trias", world = "Trias", name = "Trias", origin = { 0, 0, 0 }, theme = "Trias" },
	{ id = "Jura", world = "Jura", name = "Jura", origin = { 0, 0, -4000 }, theme = "Jura" },
	{ id = "Kreide", world = "Kreide", name = "Kreide", origin = { 0, 0, -8000 }, theme = "Kreide" },
	{ id = "Eiszeit", world = "Eiszeit", name = "Eiszeit", origin = { 0, 0, -12000 }, theme = "Eiszeit" },
}

--- Zeitalter-Portal: Verhalten ohne Haken der Spiellogik (MapService.setAgeGate). false = gesperrt, bis die
--- Spiellogik einen Haken setzt. Das letzte Zeitalter hat kein nächstes: Portal dauerhaft zu (Hinweis lastAge).
Map.agePortal = {
	openWithoutGate = false,
	--- Server-Toleranz (Studs) über maxActivationDistance des Prompts.
	serverDistanceSlack = 12,
	--- Mindestabstand zwischen zwei Reisen eines Spielers (Sekunden).
	cooldownSeconds = 2,
}

---------------------------------------------------------------------------
-- Farben
---------------------------------------------------------------------------

--- Map-Farben aus dem Stil-System (Auftrag "Map-Farben und Licht"). Für Stufe B.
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

--- Graubox (Stufe A): neutrale Teile. Werte aus dem Stil-System (Fels, Grau-Button, Tafel).
Map.blockout = {
	accent = hex("#FFB627"),
	spawn = hex("#FFFFFF"),
	sign = hex("#1F2347"),
	signText = hex("#FFFFFF"),
	glass = hex("#C8F4FF"),
	frame = hex("#6E7180"),
	lamp = hex("#FFE08A"),
	locked = hex("#FF5C7A"),
	line = hex("#FFFFFF"),
	material = "SmoothPlastic",
	--- Schrift der Platzhalter-Schilder (Stil-System: Titel LuckiestGuy, Text FredokaOne).
	titleFont = "LuckiestGuy",
	textFont = "FredokaOne",
}

--[[
	Stations-Farben der Graubox: jede Station eine eigene, klar unterscheidbare Farbe (gleich in allen Zeitaltern).
	Alle Werte aus src/client/UIStyle/Theme.luau (Familien, Buttons, Seltenheiten, Varianten).
]]
Map.stationColors = {
	Shop = hex("#FFC531"), -- Theme.families.economy (gelb): Tribüne mit Eier-Shop
	Leaderboards = hex("#4FC3FF"), -- Theme.buttons.info (blau)
	AgePortal = hex("#B05CFF"), -- Theme.rarities.Epic (violett)
	Lab = hex("#FF5C7A"), -- Theme.families.progress (pink-rot): Fusions-Maschine
	Park = hex("#2BFFB0"), -- Theme.variants.Neon (minze)
	Battle = hex("#FF8A3D"), -- Theme.colors.damage (orange): Kampf-Terminal, Arena-Akzente
	Trade = hex("#8CF03C"), -- Theme.families.social (grün)
	VipLounge = hex("#5B3E8A"), -- Theme.variants.Shadow (dunkelviolett)
}

--[[
	Themes je Zeitalter (Graubox-Grundfarben, damit man die Kopien auf den Bildern unterscheidet). Stufe B ersetzt
	sie durch echte Materialien. Werte aus Map.palette, Theme und den Bau-Hinweisen der alten Ebenen.
	  ground  Wiese/Boden rundherum      plaza / plazaAlt  Pflaster, Muster-Feld      stone  Mauern, Tribüne
	  rock / snow  Berge, Schneekappen  forest  Wald-Blöcke   sand  Arena-Boden   concrete  Arena-Mauern
	  wood  Holztribünen, Bänke

	Stufe B (08.12.2026), gemeinsame Schlüssel für Lobby, Arena und Land. Materialien sind Enum.Material-NAMEN als
	String (Enum.Material[name]); wer sie liest, setzt einen Ersatzwert (theme.matStone or "Slate"). Farben hex().
	  matGround     Wiese/Boden rundherum (Terrain-tauglich: Grass, LeafyGrass, Ground, Snow ...)
	  matPlaza      Platz-Pflaster          matPlazaAlt  Muster-Feld, Mosaik, Kacheln
	  matStone      Mauern, Tribüne, Sockel  matRock      Fels, Berge, Arena-Aussenwand
	  matSnow       Schneekappen (Kreide: Lava-Kappen)   matWood  Tribünen, Bänke, Holz-Deko
	  matSand       Arena-Boden             matConcrete  Arena-Mauern, Glaswand-Pfosten
	  accent        Akzent (Leuchten, Schilder; überall gleich)   glow  Licht-/Neon-Ton des Zeitalters
	  foliage / foliageAlt  Laub, Nadeln, Wedel (Hauptton, zweiter Ton)   trunk  Baumstämme
	  water         Wasser, Becken           metal        Metall (Rahmen, Maschinen, Masten)
]]
Map.themes = {
	Trias = { -- rötlich-trocken: roter Sandstein, Salzseen
		ground = hex("#C98A5A"),
		plaza = hex("#EED9AE"),
		plazaAlt = hex("#B07A4F"),
		stone = hex("#B07A4F"),
		rock = hex("#9C5A3C"),
		snow = hex("#F4E6D0"),
		forest = hex("#7A8A3A"),
		sand = hex("#E2B27A"),
		concrete = hex("#A88A78"),
		wood = hex("#A0683A"),
		matGround = "Ground",
		matPlaza = "Sandstone",
		matPlazaAlt = "Cobblestone",
		matStone = "Sandstone",
		matRock = "Rock",
		matSnow = "Salt",
		matWood = "Wood",
		matSand = "Sand",
		matConcrete = "Concrete",
		accent = hex("#FFB627"),
		glow = hex("#FFD27A"),
		foliage = hex("#8C9A3A"),
		foliageAlt = hex("#B8A84A"),
		trunk = hex("#7A5030"),
		water = hex("#4FC8C0"),
		metal = hex("#8A6A50"),
	},
	Jura = { -- sattgrün: Dschungel, Riesenfarne, türkise Flüsse
		ground = hex("#4AAE34"),
		plaza = hex("#C4CAD3"),
		plazaAlt = hex("#39C4FF"),
		stone = hex("#8C8F9E"),
		rock = hex("#6E7180"),
		snow = hex("#FFFFFF"),
		forest = hex("#2F7A2A"),
		sand = hex("#D9B373"),
		concrete = hex("#9AA0AC"),
		wood = hex("#A0683A"),
		matGround = "LeafyGrass",
		matPlaza = "Cobblestone",
		matPlazaAlt = "Slate",
		matStone = "Slate",
		matRock = "Rock",
		matSnow = "Snow",
		matWood = "Wood",
		matSand = "Sand",
		matConcrete = "Concrete",
		accent = hex("#FFB627"),
		glow = hex("#FFE08A"),
		foliage = hex("#2E8A3C"),
		foliageAlt = hex("#5DAF45"),
		trunk = hex("#6B4A2E"),
		water = hex("#39C4FF"),
		metal = hex("#8C8F9E"),
	},
	Kreide = { -- warm-vulkanisch: Basalt, Magnolien, Lava in der Ferne
		ground = hex("#7A6A4A"),
		plaza = hex("#B9A58F"),
		plazaAlt = hex("#FF8A3D"),
		stone = hex("#5A4E4A"),
		rock = hex("#3E3434"),
		snow = hex("#FF8A3D"),
		forest = hex("#5E7A2A"),
		sand = hex("#C89A6A"),
		concrete = hex("#6E6460"),
		wood = hex("#8A5530"),
		matGround = "Ground",
		matPlaza = "Cobblestone",
		matPlazaAlt = "Brick",
		matStone = "Basalt",
		matRock = "Basalt",
		matSnow = "CrackedLava",
		matWood = "Wood",
		matSand = "Sand",
		matConcrete = "Concrete",
		accent = hex("#FFB627"),
		glow = hex("#FF8A3D"),
		foliage = hex("#5E8A2A"),
		foliageAlt = hex("#E8A0C0"),
		trunk = hex("#5A3A28"),
		water = hex("#3AA8B0"),
		metal = hex("#5A4E4A"),
	},
	Eiszeit = { -- weiss-blau: Schnee, Gletscher, dunkle Tannen
		ground = hex("#E8F4FF"),
		plaza = hex("#C8F4FF"),
		plazaAlt = hex("#8FE9FF"),
		stone = hex("#8FB8D8"),
		rock = hex("#6E8FB0"),
		snow = hex("#FFFFFF"),
		forest = hex("#2A5A5A"),
		sand = hex("#DDE8F0"),
		concrete = hex("#A8B8C8"),
		wood = hex("#7A6A5A"),
		matGround = "Snow",
		matPlaza = "Marble",
		matPlazaAlt = "Ice",
		matStone = "Slate",
		matRock = "Slate",
		matSnow = "Snow",
		matWood = "Wood",
		matSand = "Sand",
		matConcrete = "Concrete",
		accent = hex("#FFB627"),
		glow = hex("#8FE9FF"),
		foliage = hex("#1F4A44"),
		foliageAlt = hex("#2F6A5A"),
		trunk = hex("#4A3A30"),
		water = hex("#8FD8F8"),
		metal = hex("#8FB8D8"),
	},
}

---------------------------------------------------------------------------
-- Lobby (Platz, Tribüne, Mauer, Glaswand)
---------------------------------------------------------------------------

Map.lobby = {
	floorThickness = 4,
	--- Platz: Rechteck um den Nullpunkt (x ±width/2, z ±depth/2). Die vorderen Ecken (Süden, zur Arena) sind um
	--- `frontChamfer` abgeschrägt; die Vorderkante (Breite width - 2 × frontChamfer) ist die Glaswand.
	plaza = { width = 240, depth = 160, frontChamfer = 30 },
	--- Niedrige Steinmauer rundherum (nicht an der Glaswand).
	wall = { height = 4, thickness = 3 },
	--- Unsichtbare Kartengrenze über der Mauer (Spieler bleiben auf Platz und Park-Nische).
	boundary = { height = 40 },
	--- Gemustertes Bodenfeld unter dem Zeitalter-Portal (Kantenlänge, Kachel).
	portalField = { size = 60, tile = 15 },
	--[[
		Tribüne hinten in der Mitte (hinter der Platz-Hinterkante): Sitzreihen steigen nach Norden, Treppe in der
		Mitte, oben ein Laufgang mit der VIP-Loge, Dach darüber. Tiefe = rows × rowDepth + topDepth.
	]]
	tribune = {
		width = 120,
		rows = 6,
		rowRise = 3,
		rowDepth = 5,
		topDepth = 14,
		stairWidth = 12,
		stairStepDepth = 2.5,
		roofHeight = 32,
		roofThickness = 1.5,
		roofOverhang = 4,
		sideWall = 2,
	},
	--- Park-Nische ausserhalb der Westmauer: Durchgang (z von, bis) und gepflasterte Nische (Tiefe nach Westen).
	parkNook = { opening = { -14, 10 }, depth = 42, z = { -24, 20 } },
	--- Sitzbänke vor der Glaswand: Reihen (z), Mittelgang (halbe Breite), Bänke je Seite, Länge, Abstand, Masse.
	benches = { rows = { 62, 68, 74 }, aisleHalf = 12, perSide = 3, length = 20, gap = 4, depth = 2.5, height = 2.5 },
}

--- Glaswand zwischen Lobby und Arena: steht auf der Platz-Vorderkante, oben bündig mit der Arena-Mauerkrone.
Map.glass = {
	thickness = 2,
	transparency = 0.7,
	--- Rahmen-Pfosten alle `postSpacing` Studs, Breite `post`, Rahmenleiste oben `rail`.
	postSpacing = 20,
	post = 2,
	rail = 2,
	--- Lampen an den Ecken (Mast, Höhe, Leuchtkopf).
	lampHeight = 30,
	lampHead = 4,
}

---------------------------------------------------------------------------
-- Arena (abgesenkt, direkt vor der Glaswand)
---------------------------------------------------------------------------

--[[
	Sandfläche innen: Rechteck width × depth mit abgeschrägten Ecken (Achteck). Die Nordkante ist so breit wie die
	Glaswand (Platz-Vorderkante); daraus folgt die nördliche Abschrägung in x, `northChamferZ` gibt ihre Tiefe.
	Der Boden liegt bei floorY (unter dem Lobby-Boden), die Mauern reichen von dort `wallHeight` hoch. So schaut
	auch ein Riesen-Dino (25 m = 87,5 Studs) nicht über die Mauer, und die Lobby blickt von oben in die Arena.
	Tiefe der Grube: Die Mauer ragt nur 60 über den Lobby-Boden (Referenzbild: niedrige Arena-Mauern). Von der
	hintersten Bank (Augen ~5,5 über dem Boden, 18 vor der Glaswand) sieht man den Sand ab ~130 Studs hinter dem
	Glas, also die Arena-Mitte und die Kämpfer ganz. Darum stehen die Bänke dicht an der Glaswand (lobby.benches).
]]
Map.arena = {
	width = 400,
	depth = 310,
	northChamferZ = 70,
	southChamfer = 50,
	--- Abstand Platz-Vorderkante -> Sandfläche (Glas- und Stützmauer-Dicke).
	gap = 2,
	floorY = -40,
	floorThickness = 4,
	wallHeight = 100,
	wallThickness = 8,
	fenceHeight = 6,
	--- Holztribünen aussen an den Längsseiten (West/Ost) und kürzer im Süden. Erste Reihe über der Mauerkrone.
	stands = { rows = 6, southRows = 3, rowRise = 3, rowDepth = 5 },
	--- Flutlichtmasten an den vier abgeschrägten Ecken (aussen, Abstand zur Mauer).
	masts = { height = 110, size = 4, head = { 16, 8, 3 }, offset = 18 },
	--- Mittelkreis (weisse Linie) und Krater (Mitte relativ zur Arena-Mitte: dx, dz, Durchmesser).
	midCircle = { radius = 40, width = 2, segments = 24 },
	craters = {
		{ -110, -60, 26 },
		{ 120, -40, 20 },
		{ -60, 80, 22 },
		{ 100, 90, 18 },
	},
	--- Startpunkte der beiden Kämpfer (Abstand in x um die Arena-Mitte).
	fighterSpacing = 160,
	--[[
		Kampf-Ort. Heute laufen die Kämpfe client-seitig bei legacyOrigin (BattleUIController/Settings.luau
		arena.origin). Erst wenn useForBattles = true, soll der Kampf-Client Map.getArenaOrigin(Zeitalter) nehmen
		(Umstellung NICHT in Stufe A). Die Arena-Mitte liefert Map.getLayout().arena.center (lokal).
	]]
	useForBattles = false,
	legacyOrigin = { 0, 900, 9000 },
	--[[
		Vorschlag Arena-Typen (Balance.Battle.arenaTypes): eine Arena, Boden wechselt je Kampf.
		  Land    Sandboden wie gebaut.
		  Wasser  zwei flache Wasserbecken (Rechtecke relativ zur Mitte: dx, dz, Breite, Tiefe) fluten,
		          Ränder bleiben Sand (Kämpfer stehen knietief).
		  Luft    Felsinseln schweben über dem Boden (dx, dz, Grösse, Höhe), Wind-Säulen; Kamera höher.
		Gebaut wird in Stufe A nur Land. Die anderen sind Daten für Stufe B (Client tauscht den Boden).
	]]
	types = {
		Land = { floor = "sand" },
		Wasser = { pools = { { -90, 0, 150, 200 }, { 90, 0, 150, 200 } }, waterDepth = 3 },
		Luft = { islands = { { -100, 0, 70, 30 }, { 100, 0, 70, 30 }, { 0, -80, 50, 50 } } },
	},
}

---------------------------------------------------------------------------
-- Stationen
---------------------------------------------------------------------------

--[[
	Stationen der Lobby (Platzhalter mit Vertrag). pos = { x, z } (Rahmen-Mitte am Boden), face = Blickrichtung
	(vorne = Prompt-Seite), size = { Breite, Tiefe } im eigenen Rahmen, height = Platzhalter-Höhe, floorY = Boden
	(Standard 0). region = Bau-Modul in MapService/Regions, zone/kind = Vertrag (Zonen-Model).
	Zonen-Namen wie bisher: Shop, Leaderboards, Lab, Park, Battle, Trade, VipLounge. Neu: AgePortal.
	Lexicon hat keine Station (HUD-Knopf "Lexikon").
]]
Map.stations = {
	{ id = "EggShop", region = "Lobby", zone = "Shop", kind = "Shop", pos = { 0, -80 }, size = { 112, 44 }, height = 32, face = 180 },
	{ id = "Leaderboards", region = "Lobby", zone = "Leaderboards", kind = "Leaderboards", pos = { -88, -62 }, size = { 51, 2 }, height = 26, face = -150 },
	{ id = "AgePortal", region = "Lobby", zone = "AgePortal", kind = "AgePortal", pos = { 0, -8 }, size = { 36, 14 }, height = 39, face = 0 },
	{ id = "Fusion", region = "Fuser", zone = "Lab", kind = "Lab", pos = { 84, -28 }, size = { 68, 68 }, height = 42, face = 90 },
	{ id = "ParkPortal", region = "Lobby", zone = "Park", kind = "Park", pos = { -150, -2 }, size = { 22, 6 }, height = 30, face = -90 },
	{ id = "BattleTerminal", region = "Lobby", zone = "Battle", kind = "Battle", pos = { 0, 72 }, size = { 18, 6 }, height = 6, face = 0 },
	{ id = "Trade", region = "Lobby", zone = "Trade", kind = "Trade", pos = { -104, 36 }, size = { 22, 14 }, height = 12, face = -90 },
	{ id = "VipLounge", region = "Lobby", zone = "VipLounge", kind = "Vip", pos = { 0, -119 }, size = { 28, 10 }, height = 12, face = 180, floorY = 18 },
}

--- Spawn je Zeitalter: vor der Tribüne zwischen den Eiern, Blick nach Süden (Portal, Glaswand, Arena).
Map.spawn = {
	--- Heim-Zeitalter (erstes in Map.ages): Vertrag "LobbySpawn" (Name und Tag), wie die alte Lobby.
	name = "LobbySpawn",
	tag = "LobbySpawn",
	--- Alle Zeitalter (auch das Heim-Zeitalter): Tag "AgeSpawn", Attribut Age. Name "AgeSpawn_<Zeitalter>"
	--- ausser beim Heim-Zeitalter.
	ageTag = "AgeSpawn",
	agePrefix = "AgeSpawn_",
	pos = { 0, -54 },
	face = 180,
	size = { 12, 0.6, 12 },
}

--[[
	Dino-Eier-Shop: 10 Eier (eines je Pack in Config/Economy, Reihenfolge Packs.list) auf Sockeln vor der Tribüne,
	je 5 links und rechts der Treppe. Jedes Ei trägt das Attribut PackId und einen Marker "EggPrompt" für den
	späteren eigenen Kauf-Punkt (Stufe B). Farben aus Theme (Seltenheiten, Varianten, Währung).
]]
Map.eggs = {
	--- x-Abstand von der Mitte (erstes Ei) und zwischen den Eiern; z vor der Tribüne, Bogen je Ei nach vorne.
	firstX = 12,
	spacing = 9,
	z = -73,
	arc = 1.2,
	pedestal = { 5, 2.5, 5 },
	egg = { 4, 5.5, 4 },
	list = {
		{ pack = "CoinPack1", color = hex("#C4CAD3") }, -- Knochen-Pack · Theme.rarities.Common
		{ pack = "CoinPack2", color = hex("#5BE05B") }, -- Stein-Pack · Uncommon
		{ pack = "CoinPack3", color = hex("#3FA9FF") }, -- Bronze-Pack · Rare
		{ pack = "CoinPack4", color = hex("#B05CFF") }, -- Silber-Pack · Epic
		{ pack = "CoinPack5", color = hex("#FFB020") }, -- Kristall-Pack · Legendary
		{ pack = "CoinPack6", color = hex("#FF3D6E") }, -- Vulkan-Pack · Mythic
		{ pack = "CoinPack7", color = hex("#2BFFB0") }, -- Meteor-Pack · Theme.variants.Neon
		{ pack = "SmallPack", color = hex("#E8D8B0") }, -- Kleines Fossil-Pack · Theme.colors.fossils
		{ pack = "BigPack", color = hex("#FF8A3D") }, -- Grosses Fossil-Pack · Theme.colors.damage
		{ pack = "MegaPack", color = hex("#8FE9FF") }, -- Mega-Fossil-Pack · Theme.variants.Diamond
	},
}

--[[
	Bestenlisten: 2 grosse Tafeln nebeneinander. Zusammen zeigen sie alle Listen aus Config/Leaderboards.order
	(9): Tafel 1 die ersten perScreen[1], Tafel 2 den Rest, je als Raster mit `cols` Spalten. Jede Liste ist ein
	eigenes Teil mit Tag LobbyBoard und BoardId (Vertrag, Boards.luau füllt es ohne Änderung).
]]
Map.boards = {
	size = { 7, 9.5 },
	gapX = 0.6,
	gapY = 0.6,
	cols = 3,
	perScreen = { 5, 4 },
	screenWidth = 24,
	screenGap = 3,
	bottom = 5,
	rows = 10,
	pixelsPerStud = 40,
}

--- Zeitalter-Portal: Steinring (Segmente) mit Strudel-Scheibe "Plane", auf Stufen im Muster-Feld.
Map.ring = {
	outerRadius = 18,
	thickness = 5,
	depth = 6,
	segments = 16,
	base = { 30, 3, 14 },
	planeDiameter = 25,
	swirlCount = 3,
	swirlSize = 1.6,
	--- Sperre (Platzhalter): Barriere vor dem Strudel, solange gesperrt (Client tauscht sie in Stufe B pro Spieler).
	barrier = { transparency = 0.45 },
}

--- Park-Portal: kleineres, hochkant stehendes Oval (Breite, Höhe) mit Strudel-Fläche.
Map.parkRing = {
	width = 18,
	height = 28,
	thickness = 3.5,
	depth = 4,
	segments = 14,
	base = 1.5,
	plane = { 10, 18 },
	swirlCount = 3,
	swirlSize = 1.2,
}

--- VIP-Loge oben auf der Tribüne: Tür vorne (zur Treppe), Versetzen nur per Server (Vip.luau).
Map.vip = {
	doorSize = { 8, 9 },
	outsideDistance = 5,
	--- Gamepass-Schlüssel (Config/Monetization.luau). Der Server prüft MonetizationService.ownsPass.
	passKey = "VipLounge",
	--- So lange nach dem Beitritt gilt "Pässe werden noch geprüft" (Sekunden).
	ownershipWaitSeconds = 30,
	--- Server-Toleranz (Studs) über maxActivationDistance des Prompts.
	serverDistanceSlack = 12,
}

---------------------------------------------------------------------------
-- Kulisse (Wiese, Wald, Berge)
---------------------------------------------------------------------------

Map.backdrop = {
	--- Wiese rundherum: Oberkante (knapp unter dem Pflaster), Dicke, Ausdehnung (xMin, xMax, zMin, zMax).
	groundY = -0.4,
	groundThickness = 4,
	groundExtent = { -900, 900, -700, 1150 },
	--[[
		Berge: Ring um `center` (Mitte von Lobby + Arena). Je Berg { Winkel, Abstandsfaktor, Höhe, Breite }.
		Winkel im Uhrzeigersinn ab Norden (0 = Norden, 90 = Osten, 180 = Süden). Lage = center + (sin × radiusX × k,
		-cos × radiusZ × k). Ein Berg = zwei gekreuzte Keil-Paare (Grat quer zum Ring) + Schneekappe (oberer Anteil
		snowShare). Im Süden (Kamera-Seite der Übersicht) niedrige Hügel weiter weg, wie im Bild.
	]]
	mountains = {
		center = { 0, 150 },
		radiusX = 700,
		radiusZ = 640,
		crossShare = 0.7,
		snowShare = 0.3,
		list = {
			{ 0, 1.0, 260, 380 },
			{ 20, 1.05, 230, 340 },
			{ 40, 1.0, 210, 320 },
			{ 60, 0.95, 240, 340 },
			{ 80, 1.0, 200, 300 },
			{ 100, 1.0, 220, 320 },
			{ 120, 1.05, 190, 300 },
			{ 140, 1.12, 170, 280 },
			{ 160, 1.2, 130, 260 },
			{ 180, 1.25, 110, 300 },
			{ 200, 1.2, 130, 260 },
			{ 220, 1.12, 170, 280 },
			{ 240, 1.05, 190, 300 },
			{ 260, 1.0, 230, 320 },
			{ 280, 1.0, 200, 300 },
			{ 300, 0.95, 240, 340 },
			{ 320, 1.0, 220, 320 },
			{ 340, 1.05, 250, 360 },
		},
	},
	--- Wald-Blöcke (Platzhalter für Baumgruppen): Ringe um dasselbe Zentrum, Höhen reihum. Blöcke, die Lobby
	--- oder Arena berühren würden (clear-Abstand), lässt getLayout weg.
	forest = {
		rings = {
			{ radiusX = 300, radiusZ = 330, count = 30, size = 26, phase = 0 },
			{ radiusX = 370, radiusZ = 400, count = 40, size = 30, phase = 0.5 },
			{ radiusX = 450, radiusZ = 480, count = 48, size = 34, phase = 0.25 },
		},
		heights = { 30, 38, 26, 44, 34, 40, 28 },
		clear = 10,
	},
}

---------------------------------------------------------------------------
-- Texte, Prompts, Schilder
---------------------------------------------------------------------------

Map.text = {
	--- Zonen der Lobby: Name (Schild, Prompt) und Aktion (Prompt).
	zones = {
		Shop = { name = "Dino-Eier-Shop", action = "Eier ansehen" },
		Leaderboards = { name = "Bestenlisten", action = "Ansehen" },
		AgePortal = { name = "Portal Zeitalter", action = "Reisen" },
		Lab = { name = "Fusions-Maschine", action = "Dinos fusionieren" },
		Park = { name = "Portal zu den Parks", action = "Park betreten" },
		Battle = { name = "Kampfarena", action = "Kämpfen" },
		Trade = { name = "Handels-Ecke", action = "Tauschen" },
		VipLounge = { name = "VIP-Loge", action = "Eintreten" },
	},
	agePortalNext = "nach {age}",
	agePortalLast = "letztes Zeitalter",
	ageLocked = "Das Portal nach {age} ist noch gesperrt.",
	ageLast = "Das ist das letzte Zeitalter. Mit einem Rebirth geht es zurück nach {first}.",
	ageWelcome = "Willkommen in {age}!",
	ageBusy = "Im Kampf oder Handel geht das nicht.",
	lockedSign = "Gesperrt",
	vipExitObject = "VIP-Loge",
	vipExitAction = "Loge verlassen",
	vipDenied = "Die VIP-Loge ist nur mit dem VIP-Pass offen. Du findest ihn im Shop.",
	vipChecking = "Deine Pässe werden noch geprüft. Versuch es gleich noch einmal.",
	vipBusy = "Im Kampf oder Handel geht das nicht.",
	vipWelcome = "Willkommen in der VIP-Loge!",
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

--- Schwebende Namen über jeder Station (Regel: schwebendes Schild bei allem Interaktiven).
Map.labels = {
	--- Sichtweite: ganzer Platz (Diagonale ~270) und von den Bänken bis zur Tribüne.
	maxDistance = 320,
	size = { 260, 64 },
	--- Abstand über der Platzhalter-Höhe.
	above = 6,
}

---------------------------------------------------------------------------
-- Leistung und freie Bereiche
---------------------------------------------------------------------------

--- Teile-Budget je Bau-Modul und Zeitalter (Richtwert Handy). MapService meldet Überschreitungen im Log.
Map.budgets = {
	Backdrop = 1200, -- Stufe B (LAND 08.12.2026): Wald, Berge, Büsche; Terrain zählt nicht (MapLook/Land.luau budget)
	Lobby = 1900, -- Stufe B (Lobby-Ausbau 08.12.2026): Lobby + Fuser zusammen höchstens 2200
	Fuser = 300,
	Arena = 1800, -- Stufe B (ARENA 08.12.2026): Budget je Kopie, Python-Nachbau ca. 1417 Teile
}

--- Bau-Module je Zeitalter in Reihenfolge (MapService/Regions/<Name>.luau). Jedes baut in MapNeu/<Zeitalter>/<Name>.
Map.regionOrder = { "Backdrop", "Lobby", "Fuser", "Arena" }

--- Freie Bereiche in WELT-Koordinaten (min, max): Die Map darf sie nie berühren (auch nicht als Vorschau).
--- Der alte Kampf-Ort bleibt frei, bis die Kämpfe in die Arena umziehen (Map.arena.useForBattles).
Map.keepOut = {
	{ name = "Park", min = { 5850, -100, -150 }, max = { 7150, 300, 1550 } },
	{ name = "Kampf-Arena (alt)", min = { -400, 600, 8500 }, max = { 400, 1300, 9500 } },
}

---------------------------------------------------------------------------
-- Layout (abgeleitet, Client und Server gleich; Port: tools/mapview/layout.py)
---------------------------------------------------------------------------

export type Rect = { xMin: number, xMax: number, zMin: number, zMax: number }
export type Point = { x: number, z: number }

local function rect(xMin: number, xMax: number, zMin: number, zMax: number): Rect
	return { xMin = xMin, xMax = xMax, zMin = zMin, zMax = zMax }
end

local function overlaps(a: Rect, b: Rect): boolean
	return a.xMin < b.xMax and a.xMax > b.xMin and a.zMin < b.zMax and a.zMax > b.zMin
end

local function polygonArea(points: { Point }): number
	local sum = 0
	for i, p in points do
		local q = points[(i % #points) + 1]
		sum += p.x * q.z - q.x * p.z
	end
	return math.abs(sum) / 2
end

--- Wand-Kante von a nach b. Richtung (dx, dz) als Einheitsvektor; die Arena-Innenseite liegt bei (-dz, dx),
--- aussen bei (dz, -dx) (Polygon läuft von oben gesehen im Uhrzeigersinn, +Z = Süden).
local function edge(a: Point, b: Point, name: string): any
	local dx, dz = b.x - a.x, b.z - a.z
	local length = math.sqrt(dx * dx + dz * dz)
	return { name = name, a = a, b = b, length = length, dx = dx / length, dz = dz / length }
end

local cachedLayout: any = nil

--[[
	Alle abgeleiteten Lagen im LOKALEN Rahmen eines Zeitalters (für alle Kopien gleich). Ergebnis wird gemerkt;
	nicht verändern. Felder:
	  lobby    plaza (Rect), outline (Punkte), front { xMin, xMax, z }, tribune (Rect, top, stairTop), nook (Rect),
	           opening { zMin, zMax }, wallSegments { { name, a, b } }, area, floorY
	  glass    { xMin, xMax, z, thickness, top }
	  arena    inner (Rect), polygon (Punkte), edges (Kanten ohne Glas), center { x, y, z }, floorY, wallTop, area,
	           standsRect, outer (Rect inkl. Mauern, Tribünen, Masten)
	  stations { [id] = Stations-Eintrag }, spawn { x, z, face }
	  mountains { { x, z, height, width, yaw } }, forest { { x, z, size, height } }
	  bounds   { xMin, xMax, zMin, zMax, yMin, yMax } (ein Zeitalter, lokal)
	  ratio    Arena-Fläche / Platz-Fläche
]]
function Map.getLayout(): any
	if cachedLayout then
		return cachedLayout
	end
	local L: any = { stations = {} }

	-- Lobby-Platz
	local lc = Map.lobby
	local pl = lc.plaza
	local hw, hd, ch = pl.width / 2, pl.depth / 2, pl.frontChamfer
	local plaza = rect(-hw, hw, -hd, hd)
	local tr = lc.tribune
	local tribuneDepth = tr.rows * tr.rowDepth + tr.topDepth
	local tribune = rect(-tr.width / 2, tr.width / 2, -hd - tribuneDepth, -hd)
	local nk = lc.parkNook
	local nook = rect(-hw - nk.depth, -hw, nk.z[1], nk.z[2])
	local outline = {
		{ x = -hw, z = -hd },
		{ x = hw, z = -hd },
		{ x = hw, z = hd - ch },
		{ x = hw - ch, z = hd },
		{ x = -hw + ch, z = hd },
		{ x = -hw, z = hd - ch },
	}
	L.lobby = {
		plaza = plaza,
		outline = outline,
		front = { xMin = -hw + ch, xMax = hw - ch, z = hd },
		tribune = tribune,
		tribuneTop = tr.rows * tr.rowRise,
		nook = nook,
		opening = { zMin = nk.opening[1], zMax = nk.opening[2] },
		area = polygonArea(outline),
		floorY = 0,
	}

	-- Glaswand und Arena
	local a = Map.arena
	local frontHalf = hw - ch
	local zN = hd + a.gap
	local ax, zS = a.width / 2, hd + a.gap + a.depth
	local sc = a.southChamfer
	local poly = {
		{ x = -frontHalf, z = zN },
		{ x = frontHalf, z = zN },
		{ x = ax, z = zN + a.northChamferZ },
		{ x = ax, z = zS - sc },
		{ x = ax - sc, z = zS },
		{ x = -ax + sc, z = zS },
		{ x = -ax, z = zS - sc },
		{ x = -ax, z = zN + a.northChamferZ },
	}
	local names = { "Glass", "NorthEast", "East", "SouthEast", "South", "SouthWest", "West", "NorthWest" }
	local edges = {}
	for i = 2, #poly do
		table.insert(edges, edge(poly[i], poly[(i % #poly) + 1], names[i]))
	end
	local wallTop = a.floorY + a.wallHeight
	L.glass = { xMin = -frontHalf, xMax = frontHalf, z = hd, thickness = Map.glass.thickness, top = wallTop }
	local st = a.stands
	local standDepth = st.rows * st.rowDepth
	local mastReach = a.wallThickness + a.masts.offset + a.masts.head[1]
	local outerX = ax + a.wallThickness + math.max(standDepth, mastReach)
	local outerZ = zS + a.wallThickness + math.max(st.southRows * st.rowDepth, mastReach)
	L.arena = {
		inner = rect(-ax, ax, zN, zS),
		polygon = poly,
		edges = edges,
		center = { x = 0, y = a.floorY, z = (zN + zS) / 2 },
		floorY = a.floorY,
		wallTop = wallTop,
		area = polygonArea(poly),
		standDepth = standDepth,
		outer = rect(-outerX, outerX, zN, outerZ),
	}
	L.ratio = L.arena.area / L.lobby.area

	-- Stationen, Spawn
	for _, def in Map.stations do
		L.stations[def.id] = def
	end
	L.spawn = { x = Map.spawn.pos[1], z = Map.spawn.pos[2], face = Map.spawn.face }

	-- Berge
	local bd = Map.backdrop
	local mc = bd.mountains
	local cx, cz = mc.center[1], mc.center[2]
	L.mountains = {}
	local yMax = wallTop + a.fenceHeight
	for _, m in mc.list do
		local ang = math.rad(m[1])
		table.insert(L.mountains, {
			x = cx + math.sin(ang) * mc.radiusX * m[2],
			z = cz - math.cos(ang) * mc.radiusZ * m[2],
			height = m[3],
			width = m[4],
			yaw = -m[1],
		})
		yMax = math.max(yMax, m[3])
	end

	-- Wald (ohne Blöcke, die Lobby oder Arena berühren)
	local fo = bd.forest
	local clear = fo.clear
	local keep = {
		rect(-hw - nk.depth - clear, hw + clear, -hd - tribuneDepth - clear, hd + clear),
		rect(L.arena.outer.xMin - clear, L.arena.outer.xMax + clear, L.arena.outer.zMin - clear, L.arena.outer.zMax + clear),
	}
	L.forest = {}
	local k = 0
	for _, ring in fo.rings do
		for i = 0, ring.count - 1 do
			local ang = (i + ring.phase) / ring.count * math.pi * 2
			local x = cx + math.sin(ang) * ring.radiusX
			local z = cz - math.cos(ang) * ring.radiusZ
			local s = ring.size
			local r = rect(x - s / 2, x + s / 2, z - s / 2, z + s / 2)
			local blocked = false
			for _, kr in keep do
				if overlaps(r, kr) then
					blocked = true
				end
			end
			if not blocked then
				k += 1
				table.insert(L.forest, { x = x, z = z, size = s, height = fo.heights[((k - 1) % #fo.heights) + 1] })
			end
		end
	end

	local ge = bd.groundExtent
	L.bounds = {
		xMin = ge[1],
		xMax = ge[2],
		zMin = ge[3],
		zMax = ge[4],
		yMin = a.floorY - a.floorThickness,
		yMax = math.max(yMax, Map.arena.masts.height),
	}
	cachedLayout = L
	return L
end

---------------------------------------------------------------------------
-- Zeitalter
---------------------------------------------------------------------------

--- Zeitalter nach ID ("Jura") oder Welt-ID, dazu sein Index in Map.ages. nil, wenn unbekannt.
function Map.getAge(id: string): (any, number?)
	for index, age in Map.ages do
		if age.id == id or age.world == id then
			return age, index
		end
	end
	return nil, nil
end

--- Nächstes Zeitalter (Portal-Ziel) oder nil beim letzten.
function Map.nextAge(id: string): any
	local _, index = Map.getAge(id)
	if index then
		return Map.ages[index + 1]
	end
	return nil
end

--- Heim-Zeitalter (Start, Ziel nach dem Rebirth).
function Map.firstAge(): any
	return Map.ages[1]
end

--- Theme-Farben eines Zeitalters (Ersatz: erstes Theme).
function Map.getTheme(id: string): any
	local age = Map.getAge(id)
	local key = if age then age.theme else id
	return Map.themes[key] or Map.themes[Map.ages[1].theme]
end

--- Weltlage des Nullpunkts eines Zeitalters (live oder Vorschau).
function Map.getAgeOrigin(id: string, preview: boolean?): Vector3
	local age = Map.getAge(id) or Map.ages[1]
	local o = age.origin
	local base = Vector3.new(o[1], o[2], o[3])
	if preview then
		local off = Map.preview.offset
		return base + Vector3.new(off[1], off[2], off[3])
	end
	return base
end

--- Zeitalter an einer Weltposition (innerhalb der Kulissen-Ausdehnung) oder nil.
function Map.ageAt(worldPos: Vector3, preview: boolean?): string?
	local b = Map.getLayout().bounds
	for _, age in Map.ages do
		local p = worldPos - Map.getAgeOrigin(age.id, preview)
		if p.X >= b.xMin and p.X <= b.xMax and p.Z >= b.zMin and p.Z <= b.zMax then
			return age.id
		end
	end
	return nil
end

--- Weltlage der Arena-Mitte (Sandboden) eines Zeitalters. Für den Kampf-Umzug (Map.arena.useForBattles).
function Map.getArenaOrigin(id: string?, preview: boolean?): Vector3
	local c = Map.getLayout().arena.center
	return Map.getAgeOrigin(id or Map.ages[1].id, preview) + Vector3.new(c.x, c.y, c.z)
end

--- Station nach id ("EggShop", "Fusion", ...).
function Map.getStation(id: string): any
	return Map.getLayout().stations[id]
end

--- Berührt eine Kopie (Kulissen-Ausdehnung) einen freien Bereich? Rückgabe: Name des Bereichs oder nil.
function Map.findKeepOutConflict(preview: boolean?): string?
	local b = Map.getLayout().bounds
	for _, age in Map.ages do
		local origin = Map.getAgeOrigin(age.id, preview)
		local minV = origin + Vector3.new(b.xMin, b.yMin, b.zMin)
		local maxV = origin + Vector3.new(b.xMax, b.yMax, b.zMax)
		for _, area in Map.keepOut do
			local aMin, aMax = area.min, area.max
			local overlap = minV.X < aMax[1] and maxV.X > aMin[1]
				and minV.Y < aMax[2] and maxV.Y > aMin[2]
				and minV.Z < aMax[3] and maxV.Z > aMin[3]
			if overlap then
				return area.name .. " (" .. age.id .. ")"
			end
		end
	end
	return nil
end

--- Text mit Platzhaltern füllen: Map.fill(Map.text.ageLocked, { age = "Jura" }).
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
