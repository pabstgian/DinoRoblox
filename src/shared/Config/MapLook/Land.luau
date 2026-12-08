--!strict
--[[
	MapLook/Land.luau – Aussehen der Landschaft rund um Lobby und Arena (Neubau Phase 2, Stufe B, 08.12.2026).

	Masse und Lage von Platz, Arena und Berg-Ring stehen weiter in Config/Map.luau (lobby, arena, backdrop,
	getLayout). Hier stehen nur die Werte für den Ausbau:
	  terrain     Terrain (Workspace.Terrain): Wiese, Wege, Flecken, Teiche, Hügel, Felsen, Berg-Füsse
	  forest      Wald aus Baum-Vorlagen (Arten je Zeitalter, 4 Grössen, 3 Detail-Stufen nach Abstand)
	  mountains   Schneeberge als Horizont (vorderer Ring aus Map.backdrop.mountains, hinterer Ring, Vulkane)
	  atmosphere  Licht und Stimmung je Zeitalter (Lighting, Atmosphere, Sky, Clouds, Farbe, Bloom, SunRays, Wasser)
	Gelesen von:
	  - src/server/Services/MapService/Regions/Backdrop.luau und Regions/LandDetail/* (Bau, Server)
	  - src/client/Controllers/AgeAtmosphereController.luau (Licht und Stimmung, Client)
	  - tools/mapview/detail_land.py und render.py (Python-Nachbau für die Bilder)

	Nur Zahlen, Texte, Tabellen und hex("#RRGGBB"), damit der Python-Nachbau die Datei lesen kann.
	Material-Namen sind Enum.Material-Namen als String. Lagen { x, z } sind lokal je Zeitalter (Nullpunkt = Mitte
	Lobby-Platz, +X Osten, -Z Norden), wie in Config/Map.luau.
	Zufall (Bäume, Felsen, Büsche): fester Startwert, gleiche Folge in Luau und Python (Park-Miller, 16807 mod 2^31-1).
]]

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local Land = {}

--- Teile-Budget je Zeitalter-Kopie (Bäume, Berge, Vulkane, Büsche, Marker). Terrain zählt nicht.
--- Passt der Wald nicht hinein, fallen gleichmässig verteilt ferne Bäume weg (dann mittlere), bis Budget minus
--- `budgetReserve` erreicht ist (Reserve für Lichter, Rauch und Marker).
Land.budget = 1200
Land.budgetReserve = 20

---------------------------------------------------------------------------
-- Terrain
---------------------------------------------------------------------------

--[[
	Terrain je Zeitalter. Rollen -> Material (Enum.Material-Name). Farben je Material in `colors`; der Server setzt sie
	einmal mit Terrain:SetMaterialColor. Weil diese Farbe für die ganze Welt gilt, hat jedes Zeitalter eigene
	Materialien (kein Material mit zwei verschiedenen Farben, tools/mapview/detail_land.py prüft das).
	  ground  Wiese          patch  Flecken in der Wiese     path  Wege        rock  Felsen
	  ramp    Berg-Fuss (Geröll unter den Bergen)            shore Teich-Ufer   pond  Teich (Water oder Ice)
	Wasserfarbe (Terrain.WaterColor) gilt auch für die ganze Welt: der Client setzt sie je Zeitalter (atmosphere).
]]
Land.terrain = {
	enabled = true,
	--- Grundschicht: Oberkante = Map.backdrop.groundY, Dicke darunter. Zeilen je `rowStep` Studs (Voxel = 4).
	baseDepth = 12,
	rowStep = 4,
	--- Grundschicht nur innerhalb des Berg-Rings × outerFactor (dahinter sieht man nichts).
	outerFactor = 1.3,
	--- Terrain bleibt draussen: Platz, Tribüne, Park-Nische (Abstand lobbyMargin) und Arena (Sandfläche plus
	--- arenaMargin; 4 = Mitte der Arena-Mauer, Map.arena.wallThickness 8). Hügel, Felsen, Teiche halten `clear`.
	lobbyMargin = 0,
	arenaMargin = 4,
	clear = 16,
	--- Hügel (FillBall, flache Kuppe): { x, z, Radius der Grundfläche, Höhe }.
	hills = {
		{ -250, -150, 46, 10 },
		{ -330, 60, 60, 13 },
		{ -360, 250, 56, 12 },
		{ -400, 440, 50, 10 },
		{ 270, -170, 50, 11 },
		{ 350, 40, 58, 14 },
		{ 370, 230, 54, 12 },
		{ 360, 430, 50, 10 },
		{ -170, 600, 60, 12 },
		{ 160, 610, 56, 13 },
		{ -180, -260, 54, 12 },
		{ 170, -280, 50, 11 },
	},
	--- Wege (Linien aus Punkten { x, z }), Breite in Studs. Rein zum Anschauen (Spieler bleiben auf dem Platz).
	paths = {
		width = 10,
		lines = {
			-- West: aus der Park-Nische in den Wald
			{ { -164, -2 }, { -205, 8 }, { -262, -14 }, { -330, -62 }, { -420, -86 }, { -520, -70 } },
			-- Ost: an der Fusions-Maschine vorbei in den Wald
			{ { 122, -44 }, { 176, -60 }, { 244, -48 }, { 318, -82 }, { 410, -76 }, { 520, -112 } },
			-- Ring um die Arena (Süden), mit Abzweig nach Süden
			{ { -205, 8 }, { -262, 64 }, { -290, 160 }, { -296, 300 }, { -286, 440 }, { -220, 500 }, { -100, 520 }, { 0, 524 }, { 100, 520 }, { 220, 500 }, { 286, 440 }, { 296, 300 }, { 290, 160 }, { 262, 64 }, { 244, -48 } },
			{ { 0, 524 }, { 24, 600 }, { -14, 690 }, { 10, 790 } },
		},
	},
	--- Flecken (Material `patch`): { x, z, Radius }. Je Fleck drei Scheiben (FillCylinder) als unregelmässiger Klecks:
	--- Mitte (Radius r), dazu 0.7 r und 0.6 r versetzt, Richtung je Fleck gedreht (Index × 70°).
	patches = {
		{ -230, 120, 26 },
		{ 236, 170, 22 },
		{ -250, 360, 30 },
		{ 240, 380, 24 },
		{ -110, 590, 28 },
		{ 90, 560, 22 },
		{ -60, -190, 24 },
		{ 110, -170, 20 },
	},
	--- Teich (Mulde mit Ufer): { x, z, Radius }. Ufer = Radius + shoreWidth. Tiefe in Studs.
	ponds = {
		list = { { -400, 160, 34 }, { 420, 330, 28 } },
		shoreWidth = 7,
		depth = 3,
	},
	--- Felsen: Gruppen aus gedrehten Blöcken (FillBlock), zufällig in der Wiese und am Bergfuss.
	rocks = {
		seed = 5113,
		--- Wiese: Anzahl Gruppen, Bereich im Berg-Ring (Anteil 0..1), Steine je Gruppe, Grösse (Studs).
		meadow = { groups = 16, from = 0.36, to = 0.8, stones = { 2, 4 }, size = { 6, 15 } },
		--- Bergfuss: grössere Brocken.
		foot = { groups = 14, from = 0.84, to = 0.95, stones = { 2, 3 }, size = { 18, 34 } },
		--- Abstand zu Wegen und Teichen.
		pathClear = 8,
	},
	--[[
		Berg-Füsse (FillWedge, hohe Seite am Berg): je Berg des vorderen Rings zwei Rampen. `meadow` = lange flache
		Wiesen-Rampe (Material ground), `rock` = kürzere steile Geröll-Rampe (Material ramp). Höhe = Anteil der
		Berghöhe, Länge = Anteil der Bergbreite (ab Bergmitte Richtung Tal), Breite = Anteil der Bergbreite.
	]]
	ramps = {
		meadow = { height = 0.1, length = 1.0, width = 1.15 },
		rock = { height = 0.2, length = 0.62, width = 0.9 },
	},
	ages = {
		Trias = {
			materials = { ground = "Ground", patch = "Sand", path = "Limestone", rock = "Sandstone", ramp = "Sandstone", shore = "Salt", pond = "Water" },
			colors = {
				Ground = hex("#B39A5C"),
				Sand = hex("#D9B373"),
				Limestone = hex("#E6CFA0"),
				Sandstone = hex("#B07A4F"),
				Salt = hex("#F4E6D0"),
			},
		},
		Jura = {
			materials = { ground = "LeafyGrass", patch = "Mud", path = "Mud", rock = "Rock", ramp = "Rock", shore = "Sand", pond = "Water" },
			colors = {
				LeafyGrass = hex("#84B052"),
				Mud = hex("#8A6A48"),
				Rock = hex("#8C8F9E"),
				Sand = hex("#D9B373"),
			},
		},
		Kreide = {
			materials = { ground = "Grass", patch = "Asphalt", path = "Basalt", rock = "Basalt", ramp = "Basalt", shore = "Asphalt", pond = "Water" },
			colors = {
				Grass = hex("#8A9A3E"),
				Basalt = hex("#4A3E3A"),
				Asphalt = hex("#3A3230"),
			},
		},
		Eiszeit = {
			materials = { ground = "Snow", patch = "Glacier", path = "Pavement", rock = "Slate", ramp = "Slate", shore = "Snow", pond = "Ice" },
			colors = {
				Snow = hex("#E8F4FF"),
				Glacier = hex("#BFE3F5"),
				Pavement = hex("#C8D4E0"),
				Slate = hex("#6E8FB0"),
				Ice = hex("#A8E0F8"),
			},
		},
	},
}

---------------------------------------------------------------------------
-- Wald
---------------------------------------------------------------------------

--[[
	Wald: zufälliges Raster (Zelle `cell`, Versatz `jitter`), je Zelle höchstens ein Hain. Dichte nach Abstand d zur
	Spielfläche (Platz, Tribüne, Nische, Arena mit Tribünen und Masten): unter `clear` nichts, bis `meadowWidth`
	Wiese mit vereinzelten Bäumen (`meadowDensity`, je 1 Baum), dann steigt die Dichte über `forestRamp` Studs auf
	`forestDensity` (Haine aus grove.count Bäumen, Abstand bis grove.spread, gleiche Art). Ab Berg-Ring-Anteil
	`edge` kein Baum mehr, ebenso nicht im Berg (Gipfel-Würfel plus `mountainClear`), auf Wegen, an Teichen und auf
	Geröll (Berg-Füsse).
	Detail-Stufe nach Abstand zum Platz (dort stehen die Spieler): bis lod.near "near" (viele Teile, Schatten),
	bis lod.mid "mid", sonst "far" (2 Teile). Grösse: 4 Vorlagen-Grössen (Faktor), ferne Bäume eher gross.
	Arten je Zeitalter mit Anteil (Summe 1). Baum-Bauarten: tools/mapview/detail_land.py und LandDetail/Trees.luau.
]]
Land.forest = {
	seed = 9721,
	cell = 60,
	jitter = 0.7,
	clear = 18,
	pathClear = 9,
	pondClear = 12,
	mountainClear = 8,
	meadowWidth = 45,
	meadowDensity = 0.22,
	forestRamp = 70,
	forestDensity = 0.92,
	grove = { count = { 2, 3 }, spread = 20 },
	edge = 1.05,
	lod = { near = 100, mid = 210 },
	--- Schatten nur für nahe Bäume (Handy).
	nearShadows = true,
	sizes = { 0.8, 1, 1.3, 1.7, 2.2 },
	sizeWeights = {
		near = { 0.3, 0.35, 0.25, 0.1, 0 },
		mid = { 0.05, 0.25, 0.35, 0.25, 0.1 },
		far = { 0, 0.05, 0.25, 0.4, 0.3 },
	},
	ages = {
		Trias = { { kind = "SparseConifer", share = 0.62 }, { kind = "Cycad", share = 0.38 } },
		Jura = { { kind = "TreeFern", share = 0.42 }, { kind = "Araucaria", share = 0.38 }, { kind = "Ginkgo", share = 0.2 } },
		Kreide = { { kind = "Magnolia", share = 0.48 }, { kind = "Sequoia", share = 0.52 } },
		Eiszeit = { { kind = "SnowFir", share = 0.8 }, { kind = "Birch", share = 0.2 } },
	},
	--- Farben, die nicht im Theme stehen (Blüten, Schnee auf Ästen, Birken-Rinde).
	colors = {
		blossom = hex("#F4B8D4"),
		blossomAlt = hex("#FFF4F8"),
		snow = hex("#F4FAFF"),
		birch = hex("#E8E4DC"),
		birchMark = hex("#3A3634"),
	},
	--- Büsche am Platz-Rand und an Wegen (Kugeln, Laubfarbe): Anzahl Versuche, Abstand zum Platz von/bis.
	bushes = { seed = 3307, tries = 60, from = 4, to = 60, size = { 5, 9 } },
}

---------------------------------------------------------------------------
-- Berge
---------------------------------------------------------------------------

--[[
	Schneeberge als Horizont, dreistufig: Terrain-Füsse (terrain.ramps), vorderer Ring (Lage aus
	Map.backdrop.mountains, Höhe × scale) und hinterer Ring (höher, weiter weg, im Dunst).
	Ein Gipfel = ein auf die Ecke gestellter Würfel (die Raumdiagonale steht senkrecht: oben eine dreiseitige
	Spitze mit drei Graten, unten ein Sechseck) plus eine Schneekappe (kleinerer Würfel, gleiche Drehung, Spitze
	`snowLift` höher). Der Würfel-Mittelpunkt liegt `sink` × Kante unter dem Boden; ab sink 0.289 schneidet der
	Boden nur die drei oberen Flächen (sauberer dreiseitiger Berg ohne Überhang). 2 Teile je Gipfel.
	Gipfel je Berg: { tangential, radial (Anteil der Bergbreite, + = nach aussen), Höhe (Anteil), Schnee (Anteil der
	Kante, 0 = kein Schnee) }. Ring-Lage aus Map.backdrop.mountains, radial um `scale.radius` nach aussen
	geschoben. Eine Fläche zeigt ins Tal (`facing` = 0) plus fester Versatz bis `yawJitter` Grad; leichte Neigung
	bis `tilt` Grad. Kreide: Kappen aus Asche/Schnee, dazu Vulkane mit Lava-Schein (Neon, Licht, Rauch) hinten.
]]
Land.mountains = {
	scale = { height = 0.85, radius = 1.12 },
	sink = 0.3,
	snowLift = 0.8,
	tilt = 9,
	facing = 0,
	yawJitter = 35,
	peaks = {
		{ 0, 0, 1, 0.17 },
		{ -0.42, 0.1, 0.74, 0.16 },
		{ 0.44, 0.06, 0.62, 0.15 },
		{ 0.1, -0.3, 0.38, 0 },
	},
	--- Hinterer Ring: { Winkel, Abstandsfaktor, Höhe, Breite } wie Map.backdrop.mountains (gleicher Mittelpunkt).
	--- Ost/West niedriger und näher: in der Vorschau (Map.preview.offset x -1600) bleibt der Fuss so westlich von
	--- x = -250 (Welt), weit weg von der alten Lobby am Nullpunkt.
	back = {
		peaks = {
			{ 0, 0, 1, 0.2 },
			{ 0.42, 0.06, 0.72, 0.18 },
		},
		list = {
			{ 10, 1.5, 430, 460 },
			{ 45, 1.46, 380, 440 },
			{ 75, 1.36, 300, 420 },
			{ 110, 1.38, 290, 420 },
			{ 145, 1.5, 320, 400 },
			{ 215, 1.5, 320, 400 },
			{ 250, 1.38, 290, 420 },
			{ 285, 1.36, 300, 420 },
			{ 315, 1.46, 380, 440 },
			{ 345, 1.5, 420, 460 },
		},
		--- Farbe Richtung Dunst (Anteil), damit die Kette weiter weg wirkt.
		haze = 0.28,
	},
	--- Farb-Streuung je Gipfel (Anteil heller/dunkler), damit die Kette nicht einfarbig wirkt.
	shade = 0.08,
	--[[
		Je Zeitalter: Fels-/Kappen-Farbe und -Material (Ersatz: theme.rock/matRock, theme.snow/matSnow).
		Kreide: Kappen aus Asche/Schnee statt Lava, Vulkane = Index in back.list (Hauptgipfel wird Vulkan, ohne
		Schnee): Glut-Spitze (Neon), Lava-Bahnen auf den drei oberen Flächen, PointLight, Rauch (ParticleEmitter).
	]]
	ages = {
		Kreide = {
			capColor = hex("#E9DED6"),
			capMaterial = "Snow",
			volcanoes = { 2, 9 },
			lava = {
				color = hex("#FF6A1A"),
				glow = hex("#FF8A3D"),
				tip = 0.13,
				flowLength = 0.55,
				flowWidth = 0.05,
				lightRange = 120,
				lightBrightness = 3,
				smoke = hex("#4A4240"),
				smokeRate = 2,
				smokeLifetime = { 8, 12 },
				smokeSize = { 40, 120 },
			},
		},
	},
}

---------------------------------------------------------------------------
-- Licht und Stimmung (Client: AgeAtmosphereController)
---------------------------------------------------------------------------

--[[
	Der Client stellt Licht und Stimmung des Zeitalters ein, in dem der Spieler steht (Map.ageAt der Position, ohne
	Figur das Spieler-Attribut "Age"). Weicher Übergang über `transitionSeconds`. Ausserhalb aller Zeitalter (alte
	Lobby, Park, Vorschau) gelten wieder die Werte von vorher. Nichts davon läuft, solange Map.enabled false ist
	oder Workspace.MapNeu fehlt.
	Eigene Effekte heissen wie in `names`. Atmosphere, Sky und Clouds gibt es nur einmal: vorhandene werden lokal
	angepasst und beim Verlassen zurückgesetzt. Effekte aus `replaceEffects` (alte Lobby) schaltet der Client im
	Zeitalter lokal aus.
	Sky: keine eigenen Bild-Assets; die Himmelsfarbe kommt aus Atmosphere (color = Horizont, decay = sonnenabgewandt).
]]
Land.atmosphere = {
	enabled = true,
	transitionSeconds = 2.5,
	checkInterval = 0.5,
	replaceEffects = { "LobbyBloom", "LobbyColor" },
	names = {
		atmosphere = "AgeAtmosphere",
		sky = "AgeSky",
		clouds = "AgeClouds",
		bloom = "AgeBloom",
		color = "AgeColor",
		sunRays = "AgeSunRays",
	},
	ages = {
		-- Trias: heiss und trocken, warmer Staub-Dunst, rötliches Licht.
		Trias = {
			lighting = {
				clockTime = 14.6,
				latitude = 41.7,
				brightness = 3.2,
				exposure = 0,
				ambient = hex("#786A60"),
				outdoorAmbient = hex("#A89682"),
				colorShiftTop = hex("#FFE2BE"),
			},
			atmosphere = { density = 0.33, offset = 0.2, color = hex("#E8C8A0"), decay = hex("#B0765C"), glare = 0.4, haze = 2 },
			sky = { sunAngularSize = 22 },
			clouds = { cover = 0.42, density = 0.45, color = hex("#FFF0E1") },
			color = { brightness = 0.02, contrast = 0.08, saturation = 0.08, tint = hex("#FFF4E4") },
			bloom = { intensity = 0.35, size = 24, threshold = 1.15 },
			sunRays = { intensity = 0.07, spread = 0.6 },
			water = { color = hex("#4FC8C0"), transparency = 0.35, reflectance = 0.6 },
		},
		-- Jura: sattgrün, klar und sonnig, blauer Himmel mit weissen Wolken.
		Jura = {
			lighting = {
				clockTime = 13.8,
				latitude = 41.7,
				brightness = 3.1,
				exposure = 0,
				ambient = hex("#6E7880"),
				outdoorAmbient = hex("#96A2AA"),
				colorShiftTop = hex("#FFF4DC"),
			},
			atmosphere = { density = 0.26, offset = 0.18, color = hex("#CDDEEB"), decay = hex("#648CB4"), glare = 0.25, haze = 1 },
			sky = { sunAngularSize = 20 },
			clouds = { cover = 0.62, density = 0.6, color = hex("#FFFFFF") },
			color = { brightness = 0.02, contrast = 0.06, saturation = 0.08, tint = hex("#FAFFF8") },
			bloom = { intensity = 0.3, size = 22, threshold = 1.2 },
			sunRays = { intensity = 0.05, spread = 0.5 },
			water = { color = hex("#39C4FF"), transparency = 0.3, reflectance = 0.5 },
		},
		-- Kreide: warm-vulkanisch, goldener Nachmittag, rötlicher Dunst, Lava-Schein in der Ferne.
		Kreide = {
			lighting = {
				clockTime = 16.4,
				latitude = 41.7,
				brightness = 2.7,
				exposure = 0,
				ambient = hex("#7C6460"),
				outdoorAmbient = hex("#B08C80"),
				colorShiftTop = hex("#FFCEA0"),
			},
			atmosphere = { density = 0.36, offset = 0.25, color = hex("#F0BA96"), decay = hex("#965C54"), glare = 0.6, haze = 2.4 },
			sky = { sunAngularSize = 24 },
			clouds = { cover = 0.55, density = 0.5, color = hex("#FFD6C4") },
			color = { brightness = 0, contrast = 0.1, saturation = 0.14, tint = hex("#FFECDC") },
			bloom = { intensity = 0.4, size = 26, threshold = 1.05 },
			sunRays = { intensity = 0.1, spread = 0.75 },
			water = { color = hex("#3AA8B0"), transparency = 0.35, reflectance = 0.5 },
		},
		-- Eiszeit: kalt und klar, helles Licht auf Schnee, bläulicher Dunst.
		Eiszeit = {
			lighting = {
				clockTime = 15.2,
				latitude = 41.7,
				brightness = 3,
				exposure = -0.15,
				ambient = hex("#78849C"),
				outdoorAmbient = hex("#A0B2CD"),
				colorShiftTop = hex("#EBF2FF"),
			},
			atmosphere = { density = 0.38, offset = 0.15, color = hex("#D6E4F2"), decay = hex("#96AFD2"), glare = 0.3, haze = 1.6 },
			sky = { sunAngularSize = 18 },
			clouds = { cover = 0.7, density = 0.6, color = hex("#EEF4FF") },
			color = { brightness = 0, contrast = 0.08, saturation = -0.04, tint = hex("#EEF6FF") },
			bloom = { intensity = 0.38, size = 24, threshold = 1 },
			sunRays = { intensity = 0.06, spread = 0.55 },
			water = { color = hex("#8FD8F8"), transparency = 0.3, reflectance = 0.6 },
		},
	},
}

return Land
