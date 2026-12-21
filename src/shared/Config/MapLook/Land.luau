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
Land.budget = 1600 -- 17.12.2026: mehr Bäume (Nutzerwunsch), von Performance freigegeben (Fern-Bäume 1 Part, statisch)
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
			-- (Lobby kleiner 10.12.2026: Anfänge an Park-Nische und Ostmauer um 30 nach innen)
			{ { -174, -2 }, { -175, 8 }, { -262, -14 }, { -330, -62 }, { -420, -86 }, { -520, -70 } },
			-- Ost: an der Fusions-Maschine vorbei in den Wald
			{ { 132, -44 }, { 146, -60 }, { 244, -48 }, { 318, -82 }, { 410, -76 }, { 520, -112 } },
			-- Ring um die Arena (Süden), mit Abzweig nach Süden
			{ { -175, 8 }, { -262, 64 }, { -290, 160 }, { -296, 300 }, { -286, 440 }, { -220, 500 }, { -100, 520 }, { 0, 524 }, { 100, 520 }, { 220, 500 }, { 286, 440 }, { 296, 300 }, { 290, 160 }, { 262, 64 }, { 244, -48 } },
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
	--[[
		Je Zeitalter (Map-Polish 09.12.2026: Zeitalter klar getrennt):
		  materials, colors  Rollen -> Material, Farbe je Material (jedes Material nur in EINEM Zeitalter)
		  ponds              zusätzliche Teiche nur in diesem Zeitalter (gleiches Format wie ponds.list)
		  rockGroups         Zahl der Fels-Gruppen { meadow, foot } statt rocks.meadow/foot.groups
		Trias   Wüste/Steppe: Sand-Boden in Ocker-Rot, rote Erde, rote Sandstein-Felsen, Salzpfannen statt Teichen
		Jura    sattgrün: Wiese, Schlamm-Wege, Teiche mit hellem Kies-Ufer (drei Teiche mehr)
		Kreide  vulkanisch: dunkle Wiese, Lava-Felder (CrackedLava), Basalt-Wege und -Felsen
		Eiszeit Schnee, Gletscher-Flecken, gefrorene Seen (drei mehr, wie Jura)
	]]
	ages = {
		Trias = {
			materials = { ground = "Sand", patch = "Ground", path = "Salt", rock = "Sandstone", ramp = "Sandstone", shore = "Ground", pond = "Salt",
				cliff = "Sandstone", band = "Concrete", ledge = "Sand", scree = "Ground", cap = "Salt", fall = "Water" },
			colors = {
				Sand = hex("#B88A60"),
				Ground = hex("#A65C3A"),
				Salt = hex("#EFE0C6"),
				Sandstone = hex("#A84A2E"),
				Concrete = hex("#D08A58"),
			},
			rockGroups = { meadow = 30, foot = 18 },
		},
		Jura = {
			materials = { ground = "LeafyGrass", patch = "Mud", path = "Mud", rock = "Rock", ramp = "Rock", shore = "Limestone", pond = "Water",
				cliff = "Rock", band = "Limestone", ledge = "LeafyGrass", scree = "Mud", cap = "Snow", fall = "Water" },
			colors = {
				LeafyGrass = hex("#5C9E42"),
				Mud = hex("#6E5034"),
				Rock = hex("#78806F"),
				Limestone = hex("#CFC6A0"),
				Snow = hex("#EEF6FF"),
			},
			ponds = { { -350, -170, 32 }, { 360, -170, 28 }, { -55, 650, 28 } },
		},
		Kreide = {
			materials = { ground = "Grass", patch = "CrackedLava", path = "Basalt", rock = "Basalt", ramp = "Basalt", shore = "Asphalt", pond = "Water",
				cliff = "Basalt", band = "CrackedLava", ledge = "Grass", scree = "Asphalt", cap = "Snow", fall = "Lava" },
			colors = {
				Grass = hex("#5E6A2E"),
				CrackedLava = hex("#5E2A1C"),
				Basalt = hex("#3E3432"),
				Asphalt = hex("#2E2826"),
				Snow = hex("#EEF6FF"),
			},
			rockGroups = { meadow = 24, foot = 18 },
		},
		Eiszeit = {
			materials = { ground = "Snow", patch = "Glacier", path = "Pavement", rock = "Slate", ramp = "Slate", shore = "Snow", pond = "Ice",
				cliff = "Slate", band = "Glacier", ledge = "Snow", scree = "Slate", cap = "Snow", fall = "Ice" },
			colors = {
				Snow = hex("#EEF6FF"),
				Glacier = hex("#B4DAF0"),
				Pavement = hex("#C8D4E0"),
				Slate = hex("#6E8FB0"),
				Ice = hex("#9FDCF6"),
			},
			ponds = { { -350, -170, 32 }, { 360, -170, 28 }, { -55, 650, 28 } },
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
		near (nur Kreide): Vulkane VOR dem Berg-Ring, im Blick der Übersicht (hinter der Lobby, links und rechts).
		  list { x, z, Höhe, Breite } (lokal), peaks wie back.peaks (Hauptgipfel = Vulkan mit Glut, Nebenkegel dunkel).
		  Bäume halten Abstand (Plan.inMountain), Terrain bleibt darunter.
	]]
	ages = {
		Kreide = {
			capColor = hex("#E9DED6"),
			capMaterial = "Snow",
			volcanoes = { 2, 9 },
			near = {
				peaks = {
					{ 0, 0, 1, 0 },
					{ 0.4, 0.14, 0.52, 0 },
				},
				list = {
					{ -320, -280, 118, 150 },
					{ 335, -248, 102, 140 },
				},
			},
			lava = {
				color = hex("#FF6A1A"),
				glow = hex("#FF8A3D"),
				tip = 0.13,
				flowLength = 0.55,
				flowWidth = 0.05,
				lightRange = 120,
				lightBrightness = 2.2, -- 14.12.2026 gedämpft (vorher 3)
				smoke = hex("#4A4240"),
				smokeRate = 2,
				smokeLifetime = { 8, 12 },
				smokeSize = { 40, 120 },
			},
		},
	},
}

---------------------------------------------------------------------------
-- Bergmassiv hinter der Eier-Tribüne (Design B "In den Berg gehauen", Entwurf 09.12.2026)
---------------------------------------------------------------------------

--[[
	Die Eier-Tribüne ist aus einer Felswand gehauen, die direkt in ein Bergmassiv übergeht. Alles Fels ist Terrain
	(zählt nicht ins Teile-Budget):
	  Höhenfeld   Terrain:WriteVoxels über das Raster `cell` (Belegung je Voxel aus der Höhe h(x, z), Material
	              je Voxel nach Neigung und Höhe). h = max(Felswand um Tribüne und Platz, Gipfel und Grate) plus
	              Rauschen, dann Felsbänder (Terrassen). Python: tools/mapview/massif.py (gleiche Rechnung).
	  Felswand    Felswand = Höhenfeld; die Wand steigt ab dem Rand der Tribüne (Seiten: Stufe + rim, hinten ab
	              der obersten Stufe) und ab der Platz-Hinterkante steil an (cliff).
	  Gipfel      { x, z, Höhe, Radius } (lokal), Grate { a, b, Breite } zwischen Gipfeln (Index in peaks).
	  Rauschen    Wert-Rauschen mit Ganzzahl-Hash (Park-Miller), gleich in Luau und Python.
	  Terrassen   Felsbänder: Höhe auf Stufen `terrace.step` ziehen (Anteil `mix`), Bänder abwechselnd in zwei
	              Fels-Materialien (Rollen cliff/band), flache Absätze `ledge`, Geröll `scree`, Kappe `cap`.
	  Bäume       auf flachen Absätzen (Teile, zählen in Backdrop; der Wald wird dafür ausgedünnt).
	  Fälle       Wasserfall (Trias, Jura), Lava (Kreide), Eisfall (Eiszeit): Rinne im Höhenfeld, Band aus Teilen
	              (Eis: Terrain Ice), Becken am Fuss.
	Die Berge des vorderen Rings im Winkel replaceRing (Grad ab Norden) entfallen: das Massiv ersetzt sie.
	Materialien je Zeitalter: Rollen cliff, band, ledge, scree, cap in terrain.ages[...].materials.
]]
Land.massif = {
	enabled = true,
	cell = 8,
	--- Lobby kleiner 10.12.2026: Massiv um 20 nach Süden (wie die Tribüne), alle z-Werte unten +20. Die Fälle
	--- stehen jetzt knapp ausserhalb der Platz-Ecken (Platz nur noch x ±130): Bucht und Fälle bei |x| 135..169.
	--- Lobby ÷ 1,5 10.12.2026: Fels nahe an Tribüne und Platz mitverkleinert (rim, cliff.jump, wing, grotto,
	--- strata.backHeight und cutFaces, falls). Gipfel, Grate und Ausdehnung bleiben (ferne Kulisse).
	extent = { -600, 600, -760 },
	replaceRing = { 300, 60 },
	--- Rand-Höhe über der Stufe an den Seiten, über der Mauer am Platz; Felswand-Profil (Sprung A, Abfall L, Steigung).
	rim = 4,
	plazaRim = 4,
	cliff = { jump = 43, falloff = 11, slope = 0.62, cap = 150 },
	--- Begrenzung nahe am Rand: h <= Rand + limit.jump × (1 - e^(-d / limit.falloff)) + limit.slope × d.
	limit = { jump = 100, falloff = 15, slope = 1.4 },
	--- Ausserhalb der Tribüne folgt der Fuss des Massivs der Linie `wing` (je Seite gespiegelt, { |x|, z, Höhe der
	--- Felsbänder }), mit Bucht für das Becken des Falls; dahinter weicht er nach Norden zurück (edge.slope je Stud).
	wing = { { 69, -57, 11 }, { 85, -57, 19 }, { 90, -69, 44 }, { 113, -69, 51 }, { 117, -57, 36 }, { 143, -57, 31 },
		{ 169, -79, 24 }, { 189, -105, 15 } },
	edge = { slope = 0.55 },
	--- Ausblenden an den Enden (|x| ab fade[1], ganz weg bei fade[2]).
	fade = { 430, 600 },
	peaks = {
		{ 0, -480, 400, 300 },
		{ -250, -420, 300, 230 },
		{ 255, -435, 320, 230 },
		{ -150, -280, 175, 120 },
		{ 155, -285, 185, 120 },
		{ -400, -310, 205, 170 },
		{ 410, -330, 215, 170 },
		{ -430, -540, 280, 210 },
		{ 440, -560, 260, 210 },
		{ -90, -620, 300, 220 },
		{ 120, -640, 320, 220 },
	},
	ridges = {
		{ 1, 2, 70 },
		{ 1, 3, 70 },
		{ 2, 4, 55 },
		{ 3, 5, 55 },
		{ 2, 6, 60 },
		{ 3, 7, 60 },
		{ 6, 8, 70 },
		{ 7, 9, 70 },
		{ 1, 10, 80 },
		{ 1, 11, 80 },
		{ 4, 1, 50 },
		{ 5, 1, 50 },
	},
	peakShape = 1.45,
	warp = { scale = 150, amp = 34 },
	noise = { seed = 4711, scale = 120, amp = 15, fineScale = 30, fineAmp = 1.5 },
	terrace = { step = 16, sharp = 2, mix = 0.22 },
	bands = 13,
	snowLine = { 215, 35 },
	--- Grotte des Spezial-Eis: Nische in der Felswand hinter der obersten Stufe { Breite, Tiefe }.
	grotto = { 33, 29 },
	--[[
		Felsbänder (Terrain:FillBlock, gedrehte Blöcke): senkrechte Wand rund um die Tribüne (hinter der obersten
		Stufe, an den Seiten) und am Fuss des Massivs neben dem Platz (Linie wing). Je Säule (Breite column) liegen
		Bänder übereinander; die Grenzen der Bänder sind überall gleich hoch (Schichten), Dicke thickness { min, max }.
		Jedes Band springt um setback { min, max } zurück (Absatz), ab und zu breiter (ledge: Anteil, Zusatz) oder
		als Überhang vor (overhang: Anteil, Vorsprung; nur über Kopfhöhe). Tiefe der Blöcke depth.
		Wandhöhe hinten = oberste Stufe + backHeight; an den Seiten steigend (Exponent 1.4) von der Höhe des ersten
		wing-Punkts bis zur Wandhöhe hinten. jitter { Versatz nach vorn, Höhe der Säule ± und Drehung in Grad,
		Neigung in Grad }. Hinter dem Fall ist die Wand glatt (ohne Rücksprung).
		cutFaces: glatte Fels-Flächen hinter der obersten Stufe { Platz a, Platz b, Breite, Bänder } (Stollen links,
		Ausgrabung rechts), die untersten Bänder ohne Rücksprung.
	]]
	strata = {
		column = 16,
		thickness = { 9, 16 },
		setback = { 2.5, 5 },
		ledge = { 0.22, 6 },
		overhang = { 0.12, 3 },
		depth = 32,
		jitter = { 1.2, 5, 2 },
		backHeight = 52,
		cutFaces = { { 2, 3, 27, 5 }, { 5, 6, 40, 5 } },
		--- Weitere Felsbänder weiter oben im Massiv (Ringe um die Tribüne): { Abstand hinter der Tribüne, Höhe der
		--- Oberkante, halber Winkel in Grad, Wellung (Studs) }. Enden flacher (taper Anteil des Winkels).
		rings = { { 52, 172, 46, 10 }, { 118, 232, 54, 16 } },
		taper = 0.3,
		--- Terrasse hinter jeder Wand { Breite, Abfall je Stud dahinter }: Gelände auf Höhe der Oberkante.
		plateau = { 52, 0.9 },
		--- Bäume auf breiten Absätzen der Felsbänder (höchstens count, Abstand spacing).
		trees = { count = 16, spacing = 26 },
	},
	trees = { seed = 2468, count = 18, spacing = 30, minHeight = 45, snowGap = 30, sizes = { 3, 4 } },
	--- Fälle: { x, z der Wand, Breite } (Bucht in der Linie wing). Das Wasser fällt über die glatte Wand in das
	--- Becken davor (Radius pool); oben im Massiv eine Rinne (gully { Tiefe, Breite, Länge }).
	falls = {
		list = {
			{ -101, -69, 9 },
			{ 101, -69, 9 },
		},
		pool = 7.3,
		gully = { 5.3, 8, 60 },
		-- Gischt am Fuss der Wasserfälle (ParticleEmitter, nur Luau; zählt nicht als Teil)
		mist = {
			rate = 6,
			lifetime = { 1.5, 2.5 },
			speed = { 2, 5 },
			size = { 3, 7 },
			transparency = { 0.55, 1 },
			color = Color3.fromRGB(235, 245, 255),
			spread = 40,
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
--[=[
	Kulisse (19.12.2026, Wunsch des Nutzers: schöne Berge und eine Festung hinter der Tribüne, nur in den Dino-Welten):
	Blender-Modelle aus ServerStorage.MapModels.Hero. Bau: LandDetail/Kulisse. Fehlt ein Modell, bleiben die alten Berge.
	berg, festung: Nullpunkt = Mitte des Lobby-Platzes, um lift angehoben (Oberkante Fels hinter der Tribüne etwa 87).
	ketten: { Nr, Richtung in Grad (0 = Tribüne, 90 = Osten), Abstand, Grösse, Höhe } rund um center.
	massifCap: Terrain-Fels höchstens so hoch: near bis Radius r0 hinter der Tribüne, dann auf far bei r1 abfallend.
]=]
Land.kulisse = {
	enabled = true,
	lift = 40,
	center = { 0, 130 },
	massifCap = { near = 92, far = 26, r0 = 226, r1 = 300 },
	ages = {
		Trias = { berg = "BergTempel", festung = "FestungTempel", ramp = "rbxassetid://127052929807004" },
		Jura = { berg = "BergKristall", festung = "FestungKristall", ramp = "rbxassetid://125864115220650" },
		Kreide = { berg = "BergFeuer", festung = "FestungFeuer", ramp = "rbxassetid://112313836158573" },
		Eiszeit = { berg = "BergEis", festung = "FestungEis", ramp = "rbxassetid://124907409706706" },
	},
	ketten = {
		{ 1, -62, 930, 1.1, 60 }, { 2, 60, 950, 1.15, 60 }, { 3, -100, 1150, 1.45, 80 }, { 1, 97, 1180, 1.5, 80 },
		{ 2, -38, 1250, 1.7, 90 }, { 3, 36, 1280, 1.7, 90 }, { 1, -140, 1250, 1.5, 80 }, { 2, 180, 1300, 1.7, 90 },
		{ 3, 140, 1250, 1.55, 80 }, { 2, -165, 1080, 1.0, 50 }, { 3, 162, 1100, 1.0, 50 },
	},
}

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
	--[[
		Wetter je Zeitalter (nur Client, AgeAtmosphereController): ein unsichtbarer Kasten folgt der Kamera
		(Grösse box, Höhe über der Kamera), seine ParticleEmitter streuen Teilchen nach unten bzw. mit dem Wind:
		  Trias Staub, Jura Pollen, Kreide Asche und Glut, Eiszeit Schnee. Je Emitter: color, rate, size { min, max },
		  speed { min, max }, lifetime { min, max }, transparency, lightEmission, wind { x, y, z } (Beschleunigung),
		  spread (Grad). Fehlt weather, ist das Wetter aus. Python (render.py) zeichnet die Teilchen als Flocken.
		STUDIO-TEST: Dichte auf Handys (rate), Sicht im Kampf, Wechsel beim Teleport.
	]]
	weather = { box = { 160, 2, 160 }, height = 34 },
	ages = {
		-- Trias: heiss und trocken, rötlicher Staub-Dunst, wenig Wolken, warmes Licht.
		Trias = {
			lighting = {
				clockTime = 14.8,
				latitude = 41.7,
				brightness = 3.3,
				exposure = 0,
				ambient = hex("#7C6458"),
				outdoorAmbient = hex("#B08C74"),
				colorShiftTop = hex("#FFD8AE"),
			},
			atmosphere = { density = 0.36, offset = 0.2, color = hex("#E8B88C"), decay = hex("#B05E44"), glare = 0.5, haze = 2.4 },
			sky = { sunAngularSize = 24 },
			clouds = { cover = 0.3, density = 0.35, color = hex("#FFE8D2") },
			color = { brightness = 0.02, contrast = 0.1, saturation = 0.06, tint = hex("#FFF0E0") },
			bloom = { intensity = 0.21, size = 22, threshold = 1.25 }, -- 14.12.2026 gedämpft (vorher 0.35/24/1.15)
			sunRays = { intensity = 0.08, spread = 0.6 },
			water = { color = hex("#4FC8C0"), transparency = 0.35, reflectance = 0.6 },
			weather = {
				{
					color = hex("#F0D6B4"),
					rate = 10,
					size = { 0.5, 1.3 },
					speed = { 2, 5 },
					lifetime = { 6, 9 },
					transparency = 0.55,
					lightEmission = 0,
					wind = { 7, -1, 2 },
					spread = 40,
				},
			},
		},
		-- Jura: sattgrün, klar und sonnig, blauer Himmel mit weissen Wolken, frische Farben.
		Jura = {
			lighting = {
				clockTime = 13.6,
				latitude = 41.7,
				brightness = 3.1,
				exposure = 0,
				ambient = hex("#687C70"),
				outdoorAmbient = hex("#90A69A"),
				colorShiftTop = hex("#FFF6DC"),
			},
			atmosphere = { density = 0.24, offset = 0.16, color = hex("#C6E2EE"), decay = hex("#5A8AB8"), glare = 0.2, haze = 0.8 },
			sky = { sunAngularSize = 20 },
			clouds = { cover = 0.62, density = 0.6, color = hex("#FFFFFF") },
			color = { brightness = 0.02, contrast = 0.08, saturation = 0.12, tint = hex("#F4FFF2") },
			bloom = { intensity = 0.18, size = 20, threshold = 1.3 }, -- 14.12.2026 gedämpft (vorher 0.3/22/1.2)
			sunRays = { intensity = 0.06, spread = 0.5 },
			water = { color = hex("#39C4FF"), transparency = 0.3, reflectance = 0.5 },
			weather = {
				{
					color = hex("#F2F6B8"),
					rate = 6,
					size = { 0.25, 0.45 },
					speed = { 0.5, 1.5 },
					lifetime = { 8, 12 },
					transparency = 0.3,
					lightEmission = 0.4,
					wind = { 1.5, 0.3, 0.8 },
					spread = 180,
				},
			},
		},
		-- Kreide: warm-vulkanisch, später Nachmittag, Asche-Dunst, glühende Vulkane, Glut in der Luft.
		Kreide = {
			lighting = {
				clockTime = 17.1,
				latitude = 41.7,
				brightness = 2.5,
				exposure = 0,
				ambient = hex("#7C5850"),
				outdoorAmbient = hex("#A87666"),
				colorShiftTop = hex("#FFB88A"),
			},
			atmosphere = { density = 0.42, offset = 0.26, color = hex("#E6A07C"), decay = hex("#7A3C34"), glare = 0.7, haze = 2.8 },
			sky = { sunAngularSize = 26 },
			clouds = { cover = 0.72, density = 0.55, color = hex("#C8A096") },
			color = { brightness = 0, contrast = 0.14, saturation = 0.16, tint = hex("#FFE0CA") },
			bloom = { intensity = 0.3, size = 24, threshold = 1.1 }, -- 14.12.2026 gedämpft (vorher 0.5/28/1)
			sunRays = { intensity = 0.12, spread = 0.8 },
			water = { color = hex("#3AA8B0"), transparency = 0.35, reflectance = 0.5 },
			weather = {
				{
					color = hex("#5A5050"),
					rate = 16,
					size = { 0.4, 0.9 },
					speed = { 1, 3 },
					lifetime = { 7, 10 },
					transparency = 0.35,
					lightEmission = 0,
					wind = { 2, -1.5, 1 },
					spread = 60,
				},
				{
					color = hex("#FF7A2A"),
					rate = 4,
					size = { 0.2, 0.35 },
					speed = { 1, 2 },
					lifetime = { 4, 6 },
					transparency = 0,
					lightEmission = 1,
					wind = { 1, 1.2, 0.5 },
					spread = 120,
				},
			},
		},
		-- Eiszeit: kalt und klar, helles Licht auf Schnee, bläulicher Dunst, Schneefall.
		Eiszeit = {
			lighting = {
				clockTime = 15.2,
				latitude = 41.7,
				brightness = 3,
				exposure = -0.15,
				ambient = hex("#7C8CA8"),
				outdoorAmbient = hex("#A8BCDA"),
				colorShiftTop = hex("#E6F0FF"),
			},
			atmosphere = { density = 0.42, offset = 0.15, color = hex("#DAE8F6"), decay = hex("#8CA8D4"), glare = 0.3, haze = 2 },
			sky = { sunAngularSize = 18 },
			clouds = { cover = 0.78, density = 0.62, color = hex("#EEF4FF") },
			color = { brightness = 0, contrast = 0.08, saturation = -0.08, tint = hex("#E8F2FF") },
			bloom = { intensity = 0.23, size = 22, threshold = 1.1 }, -- 14.12.2026 gedämpft (vorher 0.38/24/1)
			sunRays = { intensity = 0.05, spread = 0.55 },
			water = { color = hex("#8FD8F8"), transparency = 0.3, reflectance = 0.6 },
			weather = {
				{
					color = hex("#FFFFFF"),
					rate = 45,
					size = { 0.45, 0.95 },
					speed = { 3, 5 },
					lifetime = { 7, 9 },
					transparency = 0.1,
					lightEmission = 0.2,
					wind = { 1.5, -2, 0.6 },
					spread = 25,
				},
			},
		},
	},
}

return Land
