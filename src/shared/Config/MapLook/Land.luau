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
			{ { -204, -2 }, { -205, 8 }, { -262, -14 }, { -330, -62 }, { -420, -86 }, { -520, -70 } },
			-- Ost: an der Fusions-Maschine vorbei in den Wald
			{ { 162, -44 }, { 176, -60 }, { 244, -48 }, { 318, -82 }, { 410, -76 }, { 520, -112 } },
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
				cliff = "Sandstone", band = "Concrete", ledge = "Sand", scree = "Ground", cap = "Salt", fall = "Water", boulder = "Granite" },
			colors = {
				Sand = hex("#B88A60"),
				Ground = hex("#A65C3A"),
				Salt = hex("#EFE0C6"),
				Sandstone = hex("#A84A2E"),
				Concrete = hex("#D08A58"),
				Granite = hex("#7A6A5E"),
			},
			rockGroups = { meadow = 30, foot = 18 },
		},
		Jura = {
			materials = { ground = "LeafyGrass", patch = "Mud", path = "Mud", rock = "Rock", ramp = "Rock", shore = "Limestone", pond = "Water",
				cliff = "Rock", band = "Limestone", ledge = "LeafyGrass", scree = "Mud", cap = "Snow", fall = "Water", boulder = "Rock" },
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
				cliff = "Basalt", band = "CrackedLava", ledge = "Grass", scree = "Asphalt", cap = "Snow", fall = "Lava", boulder = "Basalt" },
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
				cliff = "Slate", band = "Glacier", ledge = "Snow", scree = "Slate", cap = "Snow", fall = "Ice", boulder = "Slate" },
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
					{ -320, -300, 118, 150 },
					{ 335, -268, 102, 140 },
				},
			},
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
	  Gipfel      { x, z, Höhe, Radius, Seiten, Drehung } (lokal; Seiten >= 3 Pyramide mit Graten an den Ecken,
	              0 runde Kuppe), Grate { a, b, Breite } zwischen Gipfeln (Index in peaks).
	  Rauschen    Wert-Rauschen mit Ganzzahl-Hash (Park-Miller), gleich in Luau und Python.
	  Terrassen   Säulen-Wände (Terrain: Zylinder mit runder Kuppe, Füllung dahinter) hinter der Tribüne und in zwei
	              Ringen, dahinter flache Terrassen; Schichten im Höhenfeld abwechselnd in zwei Fels-Materialien
	              (Rollen cliff/band), flache Absätze `ledge`, Geröll `scree`, Kappe `cap`, Findlinge `boulder`.
	  Bäume       auf flachen Absätzen (Teile, zählen in Backdrop; der Wald wird dafür ausgedünnt).
	  Fälle       Wasserfall (Trias, Jura), Lava (Kreide), Eisfall (Eiszeit): Rinne im Höhenfeld, Band aus Teilen
	              (Eis: Terrain Ice), Becken am Fuss; dazu schmale Fälle über die Terrassen-Wände (falls.terrace).
	Die Berge des vorderen Rings im Winkel replaceRing (Grad ab Norden) entfallen: das Massiv ersetzt sie.
	Materialien je Zeitalter: Rollen cliff, band, ledge, scree, cap, boulder in terrain.ages[...].materials.
]]
Land.massif = {
	enabled = true,
	cell = 8,
	extent = { -600, 600, -860 },
	replaceRing = { 300, 60 },
	--- Rand-Höhe über der Stufe an den Seiten, über der Mauer am Platz; Felswand-Profil (Sprung A, Abfall L, Steigung).
	--- cliff.shift: an Tribüne und Grotte bleibt das Gelände so viele Studs auf Rand-Höhe (dort stehen die
	--- Säulen-Wände), erst dahinter steigt das Gelände.
	rim = 6,
	plazaRim = 4,
	cliff = { jump = 40, falloff = 14, slope = 0.45, cap = 70, shift = 26 },
	--- Begrenzung nahe am Rand: h <= Rand + limit.jump × (1 - e^(-d / limit.falloff)) + limit.slope × d.
	limit = { jump = 100, falloff = 15, slope = 1.4 },
	--- Ausserhalb der Tribüne folgt der Fuss des Massivs der Linie `wing` (je Seite gespiegelt, { |x|, z, Höhe der
	--- Findlinge }), mit Bucht für das Becken des Falls; dahinter weicht er nach Norden zurück (edge.slope je Stud).
	wing = { { 104, -105, 16 }, { 114, -105, 28 }, { 121, -124, 66 }, { 155, -124, 76 }, { 161, -105, 54 }, { 214, -105, 46 },
		{ 254, -138, 36 }, { 284, -178, 22 } },
	edge = { slope = 0.55 },
	--- Ausblenden an den Enden (|x| ab fade[1], ganz weg bei fade[2]).
	fade = { 470, 600 },
	--[[
		Gipfel (Neubau 09.12.2026 nach Referenzbild): { x, z, Höhe, Radius, Seiten, Drehung in Grad }. Seiten >= 3:
		Pyramide (Abstand als Vieleck, die Ecken laufen als Grate ins Tal; Drehung = Richtung der ersten Fläche ab
		Süden, + nach Osten), Seiten 0: runde Kuppe. Hauptgipfel 480 hinter der Tribünen-Achse, daneben Nebengipfel
		(55-65 %), dahinter zwei Schultern, aussen niedrige Kuppen. pyramid: Anteil Vieleck (0 = rund, 1 = scharf).
	]]
	peaks = {
		{ 0, -600, 480, 330, 4, 0 },
		{ -235, -560, 300, 250, 3, 25 },
		{ 250, -545, 280, 240, 3, -30 },
		{ -120, -740, 310, 240, 4, 35 },
		{ 145, -750, 320, 240, 4, -40 },
		{ -440, -420, 175, 230, 0, 0 },
		{ 450, -440, 165, 230, 0, 0 },
		{ -480, -640, 215, 240, 0, 0 },
		{ 490, -660, 205, 240, 0, 0 },
	},
	ridges = {
		{ 1, 2, 60 },
		{ 1, 3, 60 },
		{ 2, 6, 60 },
		{ 3, 7, 60 },
	},
	peakShape = 1.45,
	pyramid = 0.85,
	--- Kessel um die Tribüne { ab Abstand hinter der Tribüne, bis Abstand, halber Winkel in Grad }: innen keine Gipfel
	--- (dort liegen die Terrassen), dazwischen steigen sie weich an.
	basin = { 130, 210, 64 },
	warp = { scale = 240, amp = 10 },
	noise = { seed = 4711, scale = 200, amp = 5, fineScale = 30, fineAmp = 0 },
	--- Rauschen klein, keine Terrassen im Höhenfeld (die Stufen geben die Säulen-Wände). bands: Gesteins-Schichten
	--- im Höhenfeld (Rollen band/cliff im Wechsel alle bands Studs, 0 = aus).
	terrace = { step = 16, sharp = 2, mix = 0 },
	bands = 26,
	--- Gipfel-Kappe (cap: Trias heller Sand, sonst Schnee) ab snowLine[1] ± snowLine[2].
	snowLine = { 330, 14 },
	--- Glätten des Rasters { Radius in Zellen, Durchgänge }: Fels-Punkte mit Fels-Nachbarn gemittelt (freie Punkte
	--- bleiben). Kanten schräg zum Raster werden ruhige Hänge statt Zacken.
	smooth = { radius = 2, passes = 1 },
	--- Grotte des Spezial-Eis: Nische in der Felswand hinter der obersten Stufe { Breite, Tiefe }.
	grotto = { 50, 44 },
	--[[
		Säulen-Wände (Terrain:FillCylinder + FillBall + FillBlock): hinter der obersten Stufe (Krone = oberste Stufe +
		backHeight), an den Seiten der Tribüne (steigend von der Höhe des ersten wing-Punkts bis zur Krone hinten) und
		in zwei Ringen weiter oben (Terrassen). Je Säule: Durchmesser pillars.width { min, max } (Ringe × ringScale),
		Vorsprung offset { min, max }, Krone ± vary plus ruhige Welle (wave), runde Kuppe (Kugel, Durchmesser wie die
		Säule); Nachbarn überlappen (overlap). Dahinter Füllung (Block) bis zur Tiefe depth, ihre Oberkante fill × Radius
		unter der Krone. Anteil bandShare in der Rolle band (hellerer Stein), sonst cliff. column: Abstand der Stützpunkte
		der Linien. Grotte: Säulen erst ab lintel über der obersten Stufe (Sturz), Füllung über die Tiefe der Grotte.
		cutFaces: glatte Fels-Flächen hinter der obersten Stufe { Platz a, Platz b, Breite, Höhe über der Stufe }
		(Stollen links, Ausgrabung rechts), als Platte vor den Säulen.
	]]
	strata = {
		column = 16,
		depth = 30,
		backHeight = 50,
		lintel = 40,
		pillars = { width = { 18, 38 }, ringScale = 1.2, overlap = 0.42, offset = { 0, 7 }, vary = 9, wave = 8, fill = 0.3, bandShare = 0.3 },
		cutFaces = { { 2, 3, 40, 58 }, { 5, 6, 60, 58 } },
		--- Ringe (Terrassen-Wände weiter oben): { Abstand hinter der Tribüne, Höhe der Krone, halber Winkel in Grad,
		--- Wellung (Studs) }. Enden flacher (taper Anteil des Winkels).
		rings = { { 72, 132, 54, 12 }, { 142, 170, 62, 16 } },
		taper = 0.3,
		--- Terrasse hinter jeder Wand { Breite, Abfall je Stud dahinter, Absenkung unter die Krone }.
		plateau = { 56, 0.12, 6 },
		--- Bäume auf den Terrassen (Anteil der Säulen mit Platz dahinter, höchstens count, Abstand spacing).
		trees = { share = 0.4, count = 10, spacing = 30 },
	},
	--- Findlinge (Terrain:FillBall, Rolle boulder: dunkleres Grau-Braun): entlang der Linie wing gestapelt bis zu
	--- ihrer Höhe (Radius { min, max }, Abstand spacing × Radius), aussen verstreut auf dem Hang (scatter: je Seite
	--- count, |x| von bis, Tiefe hinter dem Fuss), nach aussen kleiner.
	boulders = { radius = { 8, 17 }, spacing = 1.25, cliffBack = 14, cliffRise = 22, scatter = { count = 12, x = { 190, 440 }, depth = 170 } },
	trees = { seed = 2468, count = 12, spacing = 34, minHeight = 45, snowGap = 30, sizes = { 3, 4 } },
	--- Fälle: { x, z der Wand, Breite } (Bucht in der Linie wing). Das Wasser fällt über die glatte Wand in das
	--- Becken davor (Radius pool); oben im Massiv eine Rinne (gully { Tiefe, Breite, Länge }). terrace: Fälle über die
	--- Ring-Wände { Winkel in Grad, Ring, Breite } (Wasser tritt in einer Kerbe auf Höhe der Terrasse aus).
	falls = {
		list = {
			{ -138, -124, 13 },
			{ 138, -124, 13 },
		},
		terrace = { { -17, 2, 9 }, { 21, 1, 8 }, { 21, 2, 8 } },
		pool = 11,
		gully = { 8, 12, 90 },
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
			bloom = { intensity = 0.35, size = 24, threshold = 1.15 },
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
			bloom = { intensity = 0.3, size = 22, threshold = 1.2 },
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
			bloom = { intensity = 0.5, size = 28, threshold = 1 },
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
			bloom = { intensity = 0.38, size = 24, threshold = 1 },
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
