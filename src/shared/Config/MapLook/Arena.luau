--!strict
--[[
	MapLook/Arena.luau – Aussehen der Riesen-Arena (Neubau Phase 2, Stufe B, 08.12.2026).

	Masse und Lage der Arena stehen weiter in Config/Map.luau (arena, getLayout). Hier stehen nur die Werte für den
	Ausbau: Boden-Flächen, Krater, Risse, Mauer-Gliederung, Zaun, Banner, Tore, Holztribünen, Zuschauer, Flutlicht,
	Anzeigetafel und die Arena-Typen (Land, Wasser, Luft). Gelesen von:
	  - src/server/Services/MapService/Regions/Arena.luau und Regions/ArenaDetail/* (Bau)
	  - src/client/Controllers/ArenaFxController.luau (Flutlicht, Arena-Typ)
	  - tools/mapview/detail_arena.py (Python-Nachbau für die Bilder)

	Nur Zahlen, Texte, Tabellen und hex("#RRGGBB"), damit der Python-Nachbau die Datei lesen kann.
	Material-Namen sind Enum.Material-Namen als String. Farben ohne Eintrag hier kommen aus Map.themes (Zeitalter).
	Lagen "dx, dz" sind relativ zur Arena-Mitte (Map.getLayout().arena.center), +X Osten, +Z Süden.
	Zufall (Steine, Risse, Zuschauer): fester Startwert `seed`, gleiche Folge in Luau und Python (Park-Miller).
]]

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local ArenaLook = {}

--- Teile-Budget je Zeitalter-Kopie (inklusive Zuschauer und Marker). Der Bau meldet Überschreitungen im Log.
ArenaLook.budget = 1800

--- Startwert der Zufallsfolge (gleich in allen Zeitaltern, damit die Kopien gleich aufgebaut sind).
ArenaLook.seed = 4127

--[[
	Zeitalter-Farben und -Stil (Map-Polish 09.12.2026: jedes Zeitalter auf einen Blick erkennbar):
	  banner, trim   Banner, Fahnen, Tor-Lampen und Tafel-Rahmen. Keine Logos, nur Farbflächen.
	  joint          Farbe der waagrechten Mauer-Fugen (Trias rote Gesteins-Schichten, Jura Moos, Eiszeit Reif)
	  line           Boden-Linien (Mittelkreis, Start-Linien); Eiszeit blau auf Schnee
	  blobMix        Boden-Flecken: Anteil theme.sandAlt (0 = nur dunklerer Boden-Ton, 1 = ganz sandAlt, Eis)
	  blobReflect    Glanz der Boden-Flecken (Eis)
	  crater         Kern der Krater: "dust" (dunkel), "puddle" (Wasser), "lava" (Glut, Neon), "ice" (Eis)
	  crackGlow      freie Risse glühen (Neon in theme.lava)
	Werte aus dem Stil-System (Map.palette, Theme.rarities, Map.stationColors) und Map.themes.
]]
ArenaLook.ages = {
	Trias = { banner = hex("#E2553B"), trim = hex("#FFB627"), joint = hex("#8E3F26"), line = hex("#FFFFFF"), blobMix = 0, blobReflect = 0, crater = "dust" },
	Jura = { banner = hex("#4AAE34"), trim = hex("#FFE08A"), joint = hex("#4E7A3A"), line = hex("#FFFFFF"), blobMix = 0, blobReflect = 0, crater = "puddle" },
	Kreide = {
		banner = hex("#FF8A3D"),
		trim = hex("#FFD27A"),
		joint = hex("#2A2220"),
		line = hex("#FFC27A"),
		blobMix = 0.55,
		blobReflect = 0,
		crater = "lava",
		crackGlow = true,
	},
	Eiszeit = { banner = hex("#3FA9FF"), trim = hex("#FFFFFF"), joint = hex("#F4FAFF"), line = hex("#3FA9FF"), blobMix = 1, blobReflect = 0.2, crater = "ice" },
}

--- Boden-Materialien je Zeitalter (Index 1..3 in floor.blobs; Index 2 auch Rand und Krater). Grundplatte: theme.matSand.
ArenaLook.floorMaterials = {
	Trias = { "Sand", "Ground", "Sandstone" },
	Jura = { "Ground", "Mud", "LeafyGrass" },
	Kreide = { "Basalt", "Asphalt", "Slate" },
	Eiszeit = { "Snow", "Ice", "Glacier" },
}

--- Büschel am Mauerfuss: Farbe = Schlüssel in Map.themes, dazu das Material.
ArenaLook.tufts = {
	Trias = { color = "foliageAlt", material = "Grass" },
	Jura = { color = "foliageAlt", material = "LeafyGrass" },
	Kreide = { color = "foliage", material = "Grass" },
	Eiszeit = { color = "snow", material = "Snow" },
}

--- Farbe der Boden-Linien (Mittelkreis, Start-Linien), falls ages.line fehlt.
ArenaLook.line = hex("#FFFFFF")

---------------------------------------------------------------------------
-- Boden
---------------------------------------------------------------------------

ArenaLook.floor = {
	--[[
		Höhe der Boden-Schichten über dem Sand (Oberkante). Schichten, die sich überlappen, liegen mindestens 0,15
		auseinander (gegen Flimmern). STUDIO-TEST: aus der Lobby (300+ Studs) auf Flimmern prüfen.
	]]
	levels = {
		patch = 0.15,
		patch2 = 0.3,
		edge = 0.3,
		scorch = 0.45,
		pit = 0.6,
		track = 0.75,
		line = 0.75,
		crack = 0.9,
		core = 0.9,
		decor = 1.05,
		decor2 = 1.2,
	},
	--[[
		Boden-Flecken (ersetzen die hellen Rechtecke): unregelmässig aus einer grossen Scheibe (Höhe patch) und einem
		versetzten Nebenlappen (Höhe patch2), immer etwas DUNKLER als der Boden (festgetreten, feucht) bzw. im Eis-
		Zeitalter Eisflächen (ages.blobMix). dx, dz, Radius, Ton (- dunkler), Material-Index (floorMaterials),
		Richtung des Nebenlappens (Grad). Flecken zu nah an der Mauer (Rand-Streifen) fallen weg.
	]]
	blobs = {
		{ -150, -25, 28, -0.05, 2, 40 },
		{ -35, -108, 24, -0.04, 3, 160 },
		{ 70, -100, 30, -0.06, 2, 250 },
		{ 146, 10, 22, -0.05, 3, 120 },
		{ -140, 62, 26, -0.06, 3, 300 },
		{ -40, 78, 22, -0.04, 2, 80 },
		{ 50, 100, 24, -0.05, 3, 200 },
		{ 112, 72, 20, -0.06, 2, 10 },
		{ -85, 100, 20, -0.05, 2, 230 },
	},
	--- Nebenlappen: Abstand (Anteil des Radius) und Radius (Anteil).
	lobe = { offset = 0.62, size = 0.62 },
	--- Dunkler, festgetretener Streifen innen an jeder Mauer (Breite, Ton, Material-Index).
	edge = { width = 16, tone = -0.16, material = 2 },
	--- Mittelkreis: Segmente (Radius und Breite aus Map.arena.midCircle), Mittelpunkt (Durchmesser).
	midSegments = 32,
	centerSpot = 6,
	--- Start-Linien je Kämpfer (hinter FighterA/B): Länge, Breite, Abstand hinter dem Startpunkt, Endstrich.
	startLine = { length = 56, width = 2.4, back = 14, tick = 8 },
	--- Krater: Map.arena.craters plus diese (dx, dz, Durchmesser). Randsteine und Risse je Krater.
	craterExtra = { { 30, -115, 15 }, { -165, 10, 13 } },
	--[[
		Krater sind nicht gleichförmig: Grube und Kern sitzen versetzt (bis offset × Durchmesser), Grössen aus den
		Bereichen pit/core (Anteil des Durchmessers), Brandfleck mit einem Nebenlappen (lobe, Anteil), Zahl der
		Randsteine und Risse zufällig (min, max), Randsteine lassen eine Lücke (gap, Anteil des Umfangs).
	]]
	crater = { rimStones = { 4, 9 }, cracks = { 2, 5 }, offset = 0.12, pit = { 0.72, 0.92 }, core = { 0.32, 0.5 }, lobe = { 0.4, 0.7 }, gap = 0.3 },
	--- Freie Risse: Anzahl, Glieder je Riss, Gliedlänge, Breite.
	cracks = { count = 10, segments = 4, minLength = 6, maxLength = 12, width = 0.8 },
	--- Steine: Anzahl, Grösse, Chance auf einen zweiten Stein daneben, Abstand zur Mauer und zur Mitte.
	rocks = { count = 30, min = 1.6, max = 5, pairChance = 0.35, margin = 18, clearCenter = 52 },
	--[[
		Spurrillen (Schleif- und Krallenspuren): dx0, dz0, dx1, dz1, Bogen (Studs quer zur Mitte), Abstand der zwei
		Rillen. Glieder je Rille, Breite und Ton.
	]]
	tracks = {
		{ -150, -40, -40, -105, 30, 3 },
		{ 60, 120, 170, 40, -26, 3 },
		{ -170, 110, -70, 130, 18, 2.5 },
		{ 40, -60, 150, -110, 22, 3 },
	},
	trackSegments = 6,
	trackWidth = 1.2,
	trackTone = -0.2,
	--- Büschel am Mauerfuss: Anzahl, Grösse (min, max).
	tufts = { count = 16, min = 4, max = 10 },
}

---------------------------------------------------------------------------
-- Zeitalter-Deko der Arena (Boden und Mauern, ArenaDetail/Decor)
---------------------------------------------------------------------------

--[[
	Je Zeitalter eigene Deko, damit man die Arena sofort erkennt (Map-Polish 09.12.2026). Zufall: seed + 5.
	Lagen dx, dz relativ zur Arena-Mitte. Alles ohne Kollision, ohne Abfrage, ohne Schatten.
	Zufalls-Punkte halten Abstand zur Mauer (margin), zur Mitte (clear) und zu Kratern und Start-Linien (pad).
	Deko am Mauerfuss lässt die Tore frei (gatePad). Höhen: floor.levels decor / decor2.
	  Trias    rote Sandstein-Haufen (theme.sandAlt), dürre Ocker-Büschel
	  Jura     Gras-Flecken (theme.sandAlt) mit Büscheln, Pfützen (Wasser auf Schlamm-Rand), Farne am Mauerfuss,
	           Ranken an den Mauern, Moos auf der Mauerkrone, ein Wasserfall an der Nordwest-Mauer mit Teich
	  Kreide   Lava-Bahnen (Neon-Kern in theme.lava auf dunkler Kruste), Lava-Becken mit Licht, Basalt-Säulen am
	           Mauerfuss; die Teile mit Attribut LavaGlow pulsieren auf dem Client (ArenaFxController)
	  Eiszeit  Schneewehen am Mauerfuss (zwei Keile), Eiszapfen an der Mauerkrone, Reif-Band, Schnee auf der Krone
]]
ArenaLook.decor = {
	gatePad = 6,
	Trias = {
		stones = { clusters = 10, per = { 2, 4 }, size = { 3, 8 }, margin = 24, clear = 52, pad = 6, material = "Sandstone" },
		dry = { count = 16, size = { 3, 6 }, color = hex("#C99A44"), material = "Grass", margin = 22, clear = 50, pad = 4 },
	},
	Jura = {
		grass = { count = 10, size = { 12, 22 }, margin = 26, clear = 50, pad = 6, material = "LeafyGrass", tufts = 2 },
		puddles = { count = 6, size = { 6, 12 }, margin = 26, clear = 50, pad = 6, rim = 2.5, transparency = 0.25, reflectance = 0.2 },
		ferns = { count = 16, fronds = 3, length = { 5, 9 }, width = 2.4, tilt = 28 },
		vines = { chance = 0.55, length = { 14, 40 }, width = 1.3, leaf = 3.2 },
		moss = { thickness = 0.5, color = hex("#5E9A3A") },
		--- Wasserfall: Kante, Platte (0-basiert), Breite, Teich-Durchmesser, Transparenz.
		waterfall = { edge = "NorthWest", panel = 1, width = 9, pool = 26, transparency = 0.2 },
	},
	Kreide = {
		--- Lava-Bahnen: Punkte (dx, dz) je Bahn, Breite des glühenden Kerns, Kruste je Seite.
		rivers = {
			{ { -178, 70 }, { -150, 52 }, { -126, 72 }, { -112, 108 }, { -124, 134 } },
			{ { 176, -44 }, { 152, -22 }, { 146, 16 }, { 164, 48 } },
			{ { -70, -140 }, { -40, -128 }, { -6, -136 }, { 18, -142 } },
		},
		riverWidth = 4.5,
		crust = 2.5,
		--- Lava-Becken: dx, dz, Durchmesser (Rand = Kruste).
		pools = { { -158, 108, 16 }, { 158, -70, 12 }, { 72, 128, 10 } },
		poolRim = 3,
		light = { range = 26, brightness = 1.05 }, -- 14.12.2026 gedämpft (vorher 1.4)
		--- Basalt-Säulen am Mauerfuss: Kanten, Gruppen, Säulen je Gruppe, Durchmesser, Höhe.
		columns = {
			edges = { "NorthEast", "SouthEast", "South", "SouthWest", "NorthWest" },
			clusters = 8,
			per = { 3, 5 },
			diameter = { 3, 6 },
			height = { 5, 15 },
		},
		--- Pulsieren (Client): Periode in Sekunden, Anteil heller.
		pulse = { period = 2.4, brighten = 0.35 },
	},
	Eiszeit = {
		--- Schneewehen: je Mauer-Kante (ohne Glas), Länge, Höhe, Tiefe (min, max).
		drifts = { perEdge = 3, length = { 26, 46 }, height = { 5, 11 }, depth = { 9, 16 }, color = hex("#F7FBFF") },
		--- Eiszapfen an der Krone: je Platte, Länge, Breite (min, max).
		icicles = { perPanel = 3, length = { 3, 9 }, width = { 1, 2 } },
		--- Reif-Band oben an der Mauer-Innenseite und Schnee-Auflage auf der Krone.
		frost = { height = 8, color = hex("#E8F4FF"), transparency = 0.15 },
		snowCap = 1.2,
		snow = hex("#FFFFFF"),
	},
}

---------------------------------------------------------------------------
-- Mauern
---------------------------------------------------------------------------

ArenaLook.walls = {
	--- Fertigteil-Platten: Ziel-Länge je Platte, Ton-Wechsel zwischen Nachbarn.
	panel = 32,
	panelTone = 0.035,
	--- Pfeiler innen an jeder Plattenfuge (Breite entlang der Mauer, Vorsprung).
	pillarWidth = 4,
	pillarDepth = 2.5,
	--- Abdeckung (Krone): Höhe, Überstand je Seite.
	capHeight = 2,
	capOverhang = 1.2,
	--- Sockel am Mauerfuss innen.
	plinthHeight = 3,
	plinthDepth = 3,
	--- Waagrechte Fugen (Welt-y relativ zum Lobby-Boden), Höhe, Vorsprung.
	joints = { -8, 26 },
	jointHeight = 0.6,
	jointDepth = 0.2,
	--- Zaun auf der Krone: Höhe, Pfosten-Abstand, Pfosten- und Holm-Stärke, Gitter-Transparenz.
	fence = { height = 8, spacing = 16, post = 0.7, rail = 0.5, transparency = 0.72 },
	--- Banner an der Mauer-Innenseite (jede zweite Platte dieser Kanten): Breite, Oberkante, Unterkante, Spitze, Zierband.
	banner = {
		width = 13,
		top = 55,
		bottom = 27,
		point = 5,
		trim = 3,
		edges = { "NorthEast", "East", "South", "West", "NorthWest" },
	},
	--- Einlass-Tore in der Mitte der West- und Ostmauer (zwischen zwei Pfeilern): Höhe, Sturz, Gitterstäbe, Bänder.
	gate = { height = 60, lintel = 5, bars = 4, bands = 2, lamp = 1.6 },
	--[[
		Aussenseite der Schrägen (dort stehen keine Tribünen): Strebepfeiler (Keile) in jeder Plattenmitte (Tiefe am
		Boden, Höhe über dem Lobby-Boden, Breite) und waagrechte Fugen (Welt-y).
	]]
	buttress = { edges = { "NorthEast", "SouthEast", "SouthWest", "NorthWest" }, depth = 12, height = 44, width = 5 },
	outerJoints = { 20, 40 },
	--- Pfeiler an der Stützmauer unter der Glaswand.
	glassPillars = 5,
}

---------------------------------------------------------------------------
-- Holztribünen (West, Ost, Süd; Reihen aus Map.arena.stands)
---------------------------------------------------------------------------

ArenaLook.stands = {
	--- Unterbau aus Holzplanken (Ton), Pfosten-Abstand aussen, Riegel-Höhen (Welt-y), Riegel-Stärke.
	bodyTone = -0.18,
	postSpacing = 19,
	postWidth = 2,
	beams = { 18, 40 },
	beamHeight = 1.6,
	--- Sitzbank je Reihe: Tiefe, Höhe, Abstand zur Vorderkante, Ton.
	seat = { depth = 1.8, height = 1.2, inset = 0.6, tone = 0.22 },
	--- Treppen (Gänge) je Tribüne und Gangbreite.
	aisles = { East = 3, West = 3, South = 5 },
	aisleWidth = 4,
	--- Brüstung oben aussen (Höhe), Fahnen auf der Brüstung (Anzahl je Tribüne, Mast-Höhe, Fahne Breite × Höhe).
	parapet = 3,
	flags = { East = 4, West = 4, South = 6 },
	flagHeight = 14,
	flagSize = { 6, 4 },
}

--[[
	Zuschauer: einfache Block-Figuren (Rumpf + Kopf, manchmal Arm hoch oder Mütze) aus EINER Vorlage, die geklont
	und umgefärbt wird (MeshSlot "Spectator"). Plätze je Reihe im Abstand `spacing`, besetzt mit Chance `density`,
	höchstens `max` Figuren je Zeitalter.
]]
ArenaLook.crowd = {
	spacing = 3.2,
	density = 0.17,
	max = 220,
	torso = { 1.8, 2, 1.1 },
	head = 1.2,
	armChance = 0.3,
	hatChance = 0.15,
	shirts = {
		hex("#3FA9FF"),
		hex("#FF5C7A"),
		hex("#8CF03C"),
		hex("#FFC531"),
		hex("#B05CFF"),
		hex("#FF8A3D"),
		hex("#2BFFB0"),
		hex("#FFFFFF"),
	},
	skins = { hex("#F5CDA0"), hex("#E0A878"), hex("#B8764A"), hex("#7A4A2E") },
}

---------------------------------------------------------------------------
-- Flutlicht (Masten an den Schrägen; Lage und Höhe aus Map.arena.masts)
---------------------------------------------------------------------------

ArenaLook.masts = {
	footing = { 8, 4, 8 },
	lower = 3.2,
	upper = 2.4,
	--- Übergang unteres/oberes Rohr (Welt-y).
	split = 60,
	--- Kopf (Breite, Höhe, Tiefe), Lampen (Spalten, Reihen) und Lampen-Grösse.
	head = { 17, 9, 2.5 },
	lamps = { 4, 2 },
	lampSize = 3.3,
	platform = { 18, 0.8, 6 },
	--- Zielpunkt des Kopfs: Arena-Mitte + aimShare × (Mast - Mitte), auf dem Sand.
	aimShare = 0.3,
	--- Füll-Licht über dem Sand (unsichtbarer Anker je Mast): Höhe über dem Sand, Anteil zwischen Mitte und Mast.
	fillHeight = 50,
	fillShare = 0.45,
	--- SpotLight (Roblox: Reichweite höchstens 60), Füll-Licht, Licht-Kegel (Beam).
	light = { range = 60, angle = 70, brightness = 4, fillAngle = 120, fillBrightness = 2.5, fillRange = 60 },
	beam = { width0 = 12, width1 = 70, transparency = 0.82 },
	lampOn = hex("#FFF4D6"),
	lampOff = hex("#8C8F9E"),
	--- Einschalten: so viele Sekunden flackern die Köpfe nacheinander an.
	warmup = 1.2,
}

---------------------------------------------------------------------------
-- Anzeigetafel (über der Südtribüne, Blick nach Norden zur Lobby)
---------------------------------------------------------------------------

ArenaLook.board = {
	width = 84,
	height = 34,
	--- Unterkante (Welt-y) und Abstand hinter der Südtribüne.
	bottom = 80,
	depth = 3,
	behind = 2,
	legX = 30,
	leg = 4,
	--- Bildschirm: Rand im Gehäuse, Pixel je Stud der SurfaceGui.
	screenInset = 2,
	pixelsPerStud = 12,
	--- Platzhalter-Texte (keine Daten-Anbindung). Attribut ScreenMode: "Idle", "Live" oder "Replay".
	title = "KAMPFARENA",
	left = "Dino A",
	right = "Dino B",
	vs = "VS",
	modeText = { Idle = "Nächster Kampf gleich", Live = "LIVE", Replay = "WIEDERHOLUNG" },
	background = hex("#14141F"),
	housing = hex("#1F2347"),
}

---------------------------------------------------------------------------
-- Arena-Typen (Map.arena.types): umschaltbare Schichten, Standard Land
---------------------------------------------------------------------------

ArenaLook.types = {
	default = "Land",
	list = { "Land", "Wasser", "Luft" },
	--- Land: grosse Felsbrocken im Feld (dx, dz, Grösse).
	land = { boulders = { { -60, -40, 9 }, { 75, 55, 11 }, { 140, -90, 8 } } },
	--- Wasser: Becken aus Map.arena.types.Wasser.pools. Nasser Rand, tiefe Mitte, Randsteine, Schilf.
	water = { border = 4, deep = 0.55, transparency = 0.3, deepTransparency = 0.15, reflectance = 0.15, rimStones = 8, reeds = 4 },
	--- Luft: Felssäulen mit Plattform (Map.arena.types.Luft.islands: dx, dz, Grösse, Höhe) und Wind-Säulen.
	air = { slab = 4, wind = { { -30, -40 }, { 40, 50 } }, windHeight = 70, windDiameter = 12, windTransparency = 0.8 },
}

return ArenaLook
