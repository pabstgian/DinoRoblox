--!strict
--[[
	MapLook/SkyWorld.luau – Bauplan der "Drachenwelt" (Erstversion 16.12.2026).

	Vier schwebende Themen-Sets hoch über den vier Zeitalter-Kopien der Map (Config/Map.luau ages):
	  Trias -> Tempel, Jura -> Kristall, Kreide -> Feuer, Eiszeit -> Eis.
	Jedes Set: hinten eine Lobby-Insel (Platz, Eier-Tribüne, Zeitalter-Portal, Bestenlisten, Fusions-Maschine,
	Bänke, Glaswand), davor eine eigene schwebende Arena-Insel auf 4 Jetdüsen (nur Ring: Mauern, Tribünen, Masten,
	Tore, Tafel; innen KEIN Boden, offene Luft für spätere Drachen-Kämpfe), rundherum 4 Satelliten-Inseln.
	Referenzbilder: docs/referenzen/drachenwelt/{tempel,kristall,eis,feuer}.jpg.

	NUR Optik: keine Prompts, keine Tags, keine Teleports, keine Spawns. Stationen sind Deko-Nachbauten.
	Gebaut von ServerScriptService.Server.Services.SkyWorldBuilder nach Workspace.<folderName>/<Set>.

	Masse: Platz und Arena exakt wie Config/Map.luau (lobby.plaza 174 × 114, Abschrägung 27; arena 400 × 310,
	northHalf 90, Abschrägungen 70/110 und 50). Verhältnis Arena-Fläche / Platz-Fläche = Map.getLayout().ratio
	(113 800 / 19 107 = 5,956), gleich wie die jetzige Map. Die Arena ist nur um `arenaShift` nach Süden versetzt
	(Luftspalt zwischen den Inseln), ihre Form und Grösse bleiben gleich.

	Koordinaten wie Config/Map.luau: lokal je Set, Nullpunkt = Mitte Lobby-Platz auf Bodenhöhe, +X Osten,
	+Z Süden. Welt = Zeitalter-Nullpunkt (Map.ages[i].origin) + (0, height, 0) + lokal.
	Nur Zahlen, Texte, Tabellen und hex("#RRGGBB").
]]

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local SkyWorld = {}

--- Ordner in Workspace.
SkyWorld.folderName = "Drachenwelt"

--[[
	Teile-Richtwert je Set (der Bau meldet Überschreitungen im Log). 17.12.2026 von 4000 auf 5000: dazu kommen je Set
	rund 1000 Detail-Teile (`details`). Alle ohne Kollision/Abfrage/Schatten, und der Client hängt Details und Himmel
	ausserhalb des Sets aus: unten auf der Map kosten sie nichts.
]]
SkyWorld.budget = 6700 -- 18.12.2026: Unterseite jetzt unter allen Inseln (Lobby, Arena, Satelliten, ~1320 Teile je Set); vorher 6200 (Voxel-Bäume, Voxel-Wolken); Details und Himmel werden ausserhalb des Sets ausgehängt

--- Arena-Insel um so viele Studs nach Süden (Luftspalt 2–3 Studs zur Lobby-Insel, Glaswand bleibt an ihrem Ort).
SkyWorld.arenaShift = 10

--[[
	Die vier Sets. `age` = Zeitalter aus Config/Map.luau (Lage unter dem Set), `height` = Höhe des Lobby-Bodens
	über dem Zeitalter-Nullpunkt. Die Berg-Kulisse ist höchstens 260 hoch: 650 liegt weit darüber.
]]
SkyWorld.sets = {
	{ id = "Tempel", age = "Trias", height = 650 },
	{ id = "Kristall", age = "Jura", height = 650 },
	{ id = "Feuer", age = "Kreide", height = 650 },
	{ id = "Eis", age = "Eiszeit", height = 650 },
}

--[[
	Umriss der Lobby-Insel (lokal x, z, konvex). Enthält Platz, Park- und Fusions-Nische und die Eier-Tribüne mit
	Rückwand (Radius 215 um tribune.center). Südkante bei z 59 (Glaswand bei 57), Ostecke (118, 20) mit Abstand
	zur Arena-Schräge NorthEast.
]]
SkyWorld.lobbyHull = {
	{ -62, 59 },
	{ 62, 59 },
	{ 118, 20 },
	{ 127, -20 },
	{ 148, -145 },
	{ 80, -188 },
	{ 0, -202 },
	{ -80, -188 },
	{ -148, -145 },
	{ -127, -20 },
	{ -118, 20 },
}

--- Unterseite der Lobby-Insel: Gras-/Schnee-Kante, Erde, Fels-Stufen (je `inset` nach innen), Zapfen unten.
SkyWorld.island = { lip = 4, dirt = 5, layers = 7, layerHeight = 15, inset = 12, jitter = 3, stalactites = 6, stalLength = { 25, 55 }, stalWidth = { 12, 22 } }

--[[
	Unterbau der Arena (Ring um die offene Mitte): je Kante ein Deck (Breite nach aussen ab Mauer-Innenseite, Oberkante
	auf Map.backdrop.groundY wie die echten Tribünen und Masten), darunter Fels bis zum Mauerfuss (-44), dann
	`layers` Fels-Stufen, die nach unten schmaler werden (V-Form). Die Glas-Kante bekommt eine niedrige Brüstung.
]]
SkyWorld.ring = {
	width = { Glass = 8, GlassSideWest = 8, GlassSideEast = 8, NorthEast = 26, NorthWest = 26, default = 46 },
	lip = 3,
	dirt = 4,
	layers = 4,
	layerHeight = 14,
	parapet = 6,
}

--- Jetdüsen unter den 4 Schrägen (Mitte der Kante, Abstand = Anteil der Ring-Breite). Höhen lokal.
SkyWorld.jets = {
	edges = { "NorthEast", "SouthEast", "SouthWest", "NorthWest" },
	share = 0.45,
	diameter = 24,
	top = -82,
	bottom = -118,
	bands = { -90, -110 },
	nozzle = 9,
	nozzleDiameter = 18,
	flame = 26,
	flameDiameter = 11,
	particles = { rate = 16, speed = { 28, 42 }, lifetime = { 0.45, 0.8 }, size = 8 },
	light = { range = 40, brightness = 2 },
}

--- Satelliten-Inseln: Ecken, Fels-Stufen, Zapfen.
SkyWorld.satellite = { sides = 6, lip = 3, dirt = 3, layers = 3, layerShare = 0.32, insetShare = 0.2, jitter = 0.12 }

--[[
	Themen. Farben satt und kindgerecht, Material fast überall SmoothPlastic (unser Stil). Schlüssel, die
	ArenaDetail/Util.kit liest: sand, concrete, wood, rock, stone, metal, water, trunk, accent, sandAlt, lava, glow, ice,
	matSand, matConcrete, matWood, matRock. Eigene: plaza, plazaAlt, gold, lip, lipMat, dirt, foliage, foliage2,
	flame, flameCore, statue, portal, portalGlow, banner, trim, joint, crystal, crystal2, park, glass, lamp.
	`satellites`: x, z (lokal), dy (Höhe über dem Lobby-Boden), r (Radius), detail (Bau-Funktion).
]]
SkyWorld.themes = {
	Tempel = {
		plaza = hex("#E8C98F"),
		plazaAlt = hex("#C9A15E"),
		stone = hex("#D9B373"),
		concrete = hex("#D4AA6A"),
		rock = hex("#9C6B45"),
		sand = hex("#E8C98F"),
		sandAlt = hex("#C9A15E"),
		dirt = hex("#7A5236"),
		lip = hex("#6FD84A"),
		lipMat = "SmoothPlastic",
		wood = hex("#A0683A"),
		trunk = hex("#8A5A35"),
		metal = hex("#6E7180"),
		water = hex("#39C4FF"),
		gold = hex("#FFC531"),
		accent = hex("#FFB627"),
		glow = hex("#FFE08A"),
		foliage = hex("#3FAE4A"),
		foliage2 = hex("#6CC24A"),
		flame = hex("#B8FF5A"),
		flameCore = hex("#FFF27A"),
		statue = hex("#3FA36B"),
		portal = hex("#4FE0FF"),
		portalGlow = hex("#FFD27A"),
		banner = hex("#2E8B57"),
		trim = hex("#FFC531"),
		joint = hex("#B08850"),
		crystal = hex("#4FE0FF"),
		crystal2 = hex("#FFB627"),
		park = hex("#2BFFB0"),
		glass = hex("#C8F4FF"),
		lamp = hex("#FFE08A"),
		lava = hex("#FF6A1A"),
		ice = hex("#A8DCF4"),
		matSand = "SmoothPlastic",
		matConcrete = "SmoothPlastic",
		matWood = "SmoothPlastic",
		matRock = "SmoothPlastic",
		satellites = {
			{ x = -300, z = -110, dy = 55, r = 34, detail = "shrine" },
			{ x = -335, z = 175, dy = 15, r = 38, detail = "nest" },
			{ x = 325, z = -120, dy = 75, r = 36, detail = "statue" },
			{ x = 345, z = 210, dy = 35, r = 38, detail = "treeFall" },
		},
	},
	Kristall = {
		plaza = hex("#8E7BC8"),
		plazaAlt = hex("#5FD8E0"),
		stone = hex("#6E5AAE"),
		concrete = hex("#7A62B8"),
		rock = hex("#5E4E78"),
		sand = hex("#8E7BC8"),
		sandAlt = hex("#5FD8E0"),
		dirt = hex("#4A3A5E"),
		lip = hex("#4FBF7A"),
		lipMat = "SmoothPlastic",
		wood = hex("#A0683A"),
		trunk = hex("#6B4A6E"),
		metal = hex("#4A4E6E"),
		water = hex("#5FE8F0"),
		gold = hex("#5FF0E0"),
		accent = hex("#5FF0E0"),
		glow = hex("#9C8CFF"),
		foliage = hex("#7FE8F0"),
		foliage2 = hex("#C08CFF"),
		flame = hex("#C08CFF"),
		flameCore = hex("#F0DAFF"),
		statue = hex("#6FB8E8"),
		portal = hex("#8A7BFF"),
		portalGlow = hex("#5FF0E0"),
		banner = hex("#FF5CA8"),
		trim = hex("#5FF0E0"),
		joint = hex("#4E3E86"),
		crystal = hex("#5FF0E0"),
		crystal2 = hex("#C08CFF"),
		park = hex("#2BFFB0"),
		glass = hex("#C8E8FF"),
		lamp = hex("#5FF0E0"),
		lava = hex("#C08CFF"),
		ice = hex("#A8DCF4"),
		matSand = "SmoothPlastic",
		matConcrete = "SmoothPlastic",
		matWood = "SmoothPlastic",
		matRock = "SmoothPlastic",
		satellites = {
			{ x = -300, z = -150, dy = 85, r = 34, detail = "crystal" },
			{ x = -340, z = 125, dy = 30, r = 38, detail = "nest" },
			{ x = 330, z = -60, dy = 55, r = 34, detail = "crystalTree" },
			{ x = 350, z = 250, dy = 15, r = 38, detail = "statue" },
		},
	},
	Feuer = {
		plaza = hex("#6E6260"),
		plazaAlt = hex("#4A403E"),
		stone = hex("#4E4442"),
		concrete = hex("#3E3534"),
		rock = hex("#2E2626"),
		sand = hex("#4C4240"),
		sandAlt = hex("#2C2422"),
		dirt = hex("#3A2A24"),
		lip = hex("#3A3230"),
		lipMat = "SmoothPlastic",
		wood = hex("#8A5530"),
		trunk = hex("#5A3A28"),
		metal = hex("#3A3438"),
		water = hex("#FF6A1A"),
		gold = hex("#FFB627"),
		accent = hex("#FFB627"),
		glow = hex("#FF8A3D"),
		foliage = hex("#5E7A2A"),
		foliage2 = hex("#8A9A3A"),
		flame = hex("#FF8A3D"),
		flameCore = hex("#FFE08A"),
		statue = hex("#C8281E"),
		portal = hex("#FF7A2A"),
		portalGlow = hex("#FFD27A"),
		banner = hex("#C8281E"),
		trim = hex("#FFB627"),
		joint = hex("#1E1818"),
		crystal = hex("#1E1A22"),
		crystal2 = hex("#FF6A1A"),
		park = hex("#2BFFB0"),
		glass = hex("#FFD8B0"),
		lamp = hex("#FFB24A"),
		lava = hex("#FF6A1A"),
		ice = hex("#A8DCF4"),
		matSand = "SmoothPlastic",
		matConcrete = "SmoothPlastic",
		matWood = "SmoothPlastic",
		matRock = "SmoothPlastic",
		satellites = {
			{ x = -320, z = -40, dy = 40, r = 36, detail = "nest" },
			{ x = -330, z = 250, dy = 10, r = 36, detail = "lavaPool" },
			{ x = 310, z = -150, dy = 85, r = 34, detail = "spire" },
			{ x = 350, z = 170, dy = 45, r = 36, detail = "statue" },
		},
	},
	Eis = {
		plaza = hex("#DDEFFF"),
		plazaAlt = hex("#8FE9FF"),
		stone = hex("#9FB8CF"),
		concrete = hex("#A6BACB"),
		rock = hex("#6E8FB0"),
		sand = hex("#F2F7FC"),
		sandAlt = hex("#A8DCF4"),
		dirt = hex("#5E7A96"),
		lip = hex("#FFFFFF"),
		lipMat = "SmoothPlastic",
		wood = hex("#7A6A5A"),
		trunk = hex("#5A4636"),
		metal = hex("#5E6E86"),
		water = hex("#8FD8F8"),
		gold = hex("#8FE9FF"),
		accent = hex("#8FE9FF"),
		glow = hex("#8FE9FF"),
		foliage = hex("#2A6A5A"),
		foliage2 = hex("#3A8A6E"),
		flame = hex("#8FE9FF"),
		flameCore = hex("#F0FCFF"),
		statue = hex("#BFE6FF"),
		portal = hex("#8FE9FF"),
		portalGlow = hex("#E0F8FF"),
		banner = hex("#3FA9FF"),
		trim = hex("#FFFFFF"),
		joint = hex("#F4FAFF"),
		crystal = hex("#A8E4FF"),
		crystal2 = hex("#E0F8FF"),
		park = hex("#2BFFB0"),
		glass = hex("#C8F4FF"),
		lamp = hex("#8FE9FF"),
		lava = hex("#8FE9FF"),
		ice = hex("#A8DCF4"),
		matSand = "SmoothPlastic",
		matConcrete = "SmoothPlastic",
		matWood = "SmoothPlastic",
		matRock = "SmoothPlastic",
		satellites = {
			{ x = -330, z = 0, dy = 45, r = 34, detail = "crystal" },
			{ x = -330, z = 265, dy = 10, r = 38, detail = "nest" },
			{ x = 260, z = -205, dy = 90, r = 30, detail = "pineLamp" },
			{ x = 355, z = 125, dy = 55, r = 36, detail = "statue" },
		},
	},
}

--- Zuschauer auf den Arena-Tribünen (weniger als unten, Teile-Budget).
SkyWorld.crowdMax = 160

--[[
	Himmel je Set (Erweiterung 16.12.2026).
	  Licht und Stimmung: nur im Client, nur solange die Kamera in `zone` eines Sets ist
	    (StarterPlayerScripts.Client.Controllers.SkyWorldSkyController). Werte wie Config/MapLook/Land.luau atmosphere.ages.
	  Fliegende Deko: Workspace.Drachenwelt/<Set>/Himmel (gebaut von SkyWorldBuilder.SkyDecor): Wolkenmeer, Sterne,
	    Funkeln (ParticleEmitter mit Roblox-Standard-Textur), Mond/Planet/Nebel, ferne Inseln, Sternschnuppen und je
	    Thema Laternen und Vögel (Tempel), Kristall-Ringe (Kristall), Glutbrocken und Meteore (Feuer), Polarlicht und
	    Eisberge (Eis). Der Client blendet den Himmel-Ordner ausserhalb des Sets aus und bewegt Modelle mit dem
	    Attribut SkyAnim (spin, orbit, bob, rise, streak, shimmer). Die Map unten bleibt unverändert.
	Lagen lokal wie oben. `center` = Mitte des Sets (x, z) für Wolken, Ringe und Kreisbahnen.
]]
SkyWorld.sky = {
	enabled = true,
	--- 19.12.2026: Himmel = Bilder (themes.<Set>.sky.box). true = alte gemalte Platten (Horizont, Gestirne, Polarlicht) bauen.
	painted = false,
	--- Boden aus Farbe tief unter den Inseln (verdeckt die Dino-Welt): Höhe lokal, Kachel-Grösse, Radien zu themes.<Set>.sky.depth
	--- (Farben = Himmelsbild unter dem Horizont, gesehen von der Lobby).
	depth = { y = -450, tile = 2040, radii = { 0, 150, 300, 450, 600, 800, 1000, 1300, 1700, 2200, 3000, 4000, 5500 } },
	center = { 0, 80 },
	--- Kamera gilt als "im Set", wenn sie relativ zum Set-Nullpunkt in diesem Kasten liegt.
	zone = { xMin = -1400, xMax = 1400, yMin = -300, yMax = 1600, zMin = -1400, zMax = 1600 },
	checkInterval = 0.25,
	transitionSeconds = 2.5,
	--- Kein naher Schwebe-Kram über den Inseln (lokal x0, x1, z0, z1): Lobby-Insel, Arena-Insel.
	keepOut = { { -165, 165, -255, 80 }, { -235, 235, 55, 440 } },
	--- Abstand zu den Satelliten (zusätzlich zu deren Radius).
	satMargin = 70,
	--- Offenes Arena-Innere: x0, x1, z0, z1 (zählt in isFree nur mit `hole` als frei; seit 19.12.2026 fliegt hier nichts mehr).
	arenaHole = { -105, 105, 150, 300 },
	--[[
		Upscale 19.12.2026 (Aufbau in SkyDecor): Richtungen in Grad, 0 = Süden (+Z, über der Arena), 90 = Osten, 180 = Norden.
		horizon: Farbverlauf-Ring, stops = { Höhe lokal, Farbe, Durchsicht } (bis Höhe 350 muss die Durchsicht 0 sein), sunStops = Sonnenseite.
		particles.y / ash.y = Höhen-Bereich: nichts davon in der Arena (dort kämpfen die Drachen).
		clouds.top: Farbe der Wolken-Oberseite, colors = { Mitte, Unterseite, Akzent }. banks = Wolkenbänke je Ebene.
		Die Farben der gemalten Platten sind echte Farben (kein Neon): nicht überstrahlt, vom Dunst unabhängig.
	]]
	themes = {
		--- Goldene Stunde: tiefe Sonne mit Strahlenkranz über der Arena (Südwesten), Wolkenschichten, Lichtbahnen.
		Tempel = {
			lighting = {
				clockTime = 17,
				latitude = 60,
				brightness = 1.6,
				exposure = -0.18, -- 21.12.2026: dunkler (Wunsch des Nutzers), vorher 0.1
				ambient = hex("#8A7E74"),
				outdoorAmbient = hex("#A89583"),
				colorShiftTop = hex("#2E1E10"),
			},
			atmosphere = { density = 0.1, offset = 0, color = hex("#FFC29A"), decay = hex("#E8907A"), glare = 0, haze = 0 },
			sky = {
				stars = 0,
				moon = 0,
				sun = 0,
				-- Himmelsbilder (Würfel): ft = Tribüne (-Z), in Roblox liegt lf auf +X und rt auf -X
				box = { ft = 130295189483512, bk = 126794941101870, lf = 76392402793586, rt = 118458780136211, up = 120244624410364, dn = 95193232868450 },
				depth = { hex("#F1AA91"), hex("#F2AD93"), hex("#F4B095"), hex("#F5B396"), hex("#F6B597"), hex("#F7B798"), hex("#F7B99A"), hex("#F8BA9B"), hex("#F8BC9B"), hex("#F9BD9C"), hex("#FAC29E"), hex("#FBC6A0"), hex("#FDCAA2") },
			},
			clouds = { cover = 0, density = 0, color = hex("#FFDCC0") },
			color = { brightness = -0.01, contrast = 0.1, saturation = 0.05, tint = hex("#FFF8F0") },
			bloom = { intensity = 0.12, size = 32, threshold = 2 },
			sunRays = { intensity = 0, spread = 0 },
			decor = {
				seed = 811,
				horizon = {
					r = 2500, sunDir = -42, sunPower = 1.6,
					stops = {
						{ -1700, hex("#B987A8"), 0 }, { -300, hex("#E0A09C"), 0 }, { 50, hex("#F6BC9C"), 0 },
						{ 355, hex("#EBB0A8"), 0 }, { 915, hex("#B898C0"), 0.55 }, { 1690, hex("#5A78B8"), 1 },
					},
					sunStops = {
						{ -1700, hex("#D88468"), 0 }, { -300, hex("#FFA254"), 0 }, { 50, hex("#FFCB72"), 0 },
						{ 355, hex("#FFB068"), 0 }, { 915, hex("#F09A80"), 0.42 }, { 1690, hex("#B878A8"), 1 },
					},
				},
				sun = {
					pos = { -640, 280, 800 }, size = 1500, d = 190, rays = 13,
					disc = hex("#FFF4C8"), inner = hex("#FFDC84"), outer = hex("#FF9A4A"), ray = hex("#FFE2A0"),
				},
				shafts = {
					{ dir = -8, r = 900, y = 220, w = 380, h = 620, lean = 24, color = hex("#FFE2A8") },
					{ dir = -82, r = 880, y = 200, w = 360, h = 600, lean = -22, color = hex("#FFDC9A") },
				},
				clouds = { count = 22, top = hex("#FFF1DC"), colors = { hex("#FFD9B8"), hex("#D99AA6"), hex("#FFC58A") } },
				banks = {
					{
						count = 9, r = 1190, y = -10, cell = 42, w = 14, h = 7, sunDir = -50,
						colors = { hex("#F4D6D4"), hex("#D8AEC0"), hex("#A888B4") }, sunColors = { hex("#FFE8B4"), hex("#FFBE78"), hex("#E08A70") },
					},
					{
						count = 8, r = 1010, y = -70, cell = 32, w = 14, h = 6, sunDir = -50,
						colors = { hex("#FFE6DC"), hex("#E6B4BC"), hex("#B088B0") }, sunColors = { hex("#FFF0C4"), hex("#FFC888"), hex("#DE8468") },
					},
				},
				sparkles = { count = 14, colors = { hex("#FFE7A6"), hex("#FFF4D6") }, size = { 8, 15 } },
				particles = { color = hex("#FFD27A"), color2 = hex("#FFF0B0"), rate = 60, size = 2.2, lifetime = { 6, 10 }, rise = 0.6, brightness = 1.2, y = { 130, 400 } },
				moon = {
					pos = { 520, 420, -820 }, d = 190, shadeRot = 35, shade = 0.75,
					colors = { hex("#FFF0D8"), hex("#F0C8B4"), hex("#A87C9C") },
					sea = hex("#D49E8C"),
					seas = { { -0.3, 0.3, 0.36 }, { 0.12, 0.45, 0.24 }, { -0.12, -0.15, 0.3 }, { 0.3, 0.12, 0.2 } },
					craters = { { 0.34, -0.2, 0.15 }, { -0.5, -0.2, 0.12 }, { 0.02, -0.52, 0.15 }, { -0.08, 0.1, 0.09 }, { 0.5, 0.35, 0.1 } },
					crater = hex("#D8A898"), craterRim = hex("#FFF4E0"), craterFloor = hex("#C08E88"),
					glow = { inner = hex("#FFE9CC"), outer = hex("#FFC8A0"), size = 2.4, n = 20, a = 0.022 },
				},
				islands = { count = 6, kind = "temple", top = hex("#7BC24A"), rock = hex("#B07A52"), rock2 = hex("#8A5A3E") },
				streaks = { count = 2, color = hex("#FFE7A8") },
				lanterns = { count = 40, body = hex("#C8591A"), body2 = hex("#D27A22"), cap = hex("#8A2E1E") },
				birds = { flocks = 4, color = hex("#4A2E2A") },
			},
		},
		--- Violette Galaxie-Nacht: Milchstrassen-Band, gestreifter Ringplanet, Nebel, kreisende Kristall-Ringe.
		Kristall = {
			lighting = {
				clockTime = 15.2, -- Tag: Roblox dunkelt Himmelsbilder nachts ab
				latitude = 35,
				brightness = 1.25,
				exposure = 0.02, -- 21.12.2026: dunkler (Wunsch des Nutzers), vorher 0.3
				ambient = hex("#7F798C"),
				outdoorAmbient = hex("#9A93AB"),
				colorShiftTop = hex("#0E0A16"),
			},
			atmosphere = { density = 0.12, offset = 0, color = hex("#9A78E0"), decay = hex("#5A3AA8"), glare = 0, haze = 0 },
			sky = {
				stars = 0,
				moon = 0,
				sun = 0,
				-- Himmelsbilder (Würfel): ft = Tribüne (-Z), in Roblox liegt lf auf +X und rt auf -X
				box = { ft = 115748521360035, bk = 70833974862628, lf = 85195918432557, rt = 87901437646244, up = 134726674975948, dn = 84833480334805 },
				depth = { hex("#3B1E79"), hex("#442384"), hex("#4D288F"), hex("#542C96"), hex("#592F9C"), hex("#5E31A1"), hex("#6133A5"), hex("#6435A9"), hex("#6736AC"), hex("#6837AE"), hex("#6E3AB2"), hex("#793FB9"), hex("#8444C0") },
			},
			clouds = { cover = 0, density = 0, color = hex("#B49CFF") },
			color = { brightness = -0.01, contrast = 0.1, saturation = 0, tint = hex("#FCFAFF") },
			bloom = { intensity = 0.12, size = 32, threshold = 2 },
			sunRays = { intensity = 0, spread = 0 },
			decor = {
				seed = 822,
				horizon = {
					r = 2500, sunDir = -26, sunPower = 1.4, stars = 12, 
					stops = {
						{ -1700, hex("#4A3A9A"), 0 }, { -300, hex("#6A4CC0"), 0 }, { 50, hex("#8A5AD0"), 0 },
						{ 480, hex("#5A3AA8"), 0 }, { 1150, hex("#38247A"), 0 }, { 1745, hex("#2A1A64"), 0.25 }, { 2370, hex("#2A1A64"), 1 },
					},
					sunStops = {
						{ -1700, hex("#5A3AA0"), 0 }, { -300, hex("#9A52C4"), 0 }, { 50, hex("#D072C8"), 0 },
						{ 480, hex("#8A44B4"), 0 }, { 1150, hex("#4A2A8A"), 0 }, { 1745, hex("#2E1C68"), 0.25 }, { 2370, hex("#2A1A64"), 1 },
					},
				},
				galaxy = {
					dir = 48, tilt = -44, from = 8, to = 168, n = 10, r = 1180, length = 760, width = 620, stars = 34,
					colors = { hex("#5A48D8"), hex("#8A3CC0"), hex("#F0A0E8"), hex("#8CD8FF") },
					dust = hex("#2A1456"),
					starColors = { hex("#FFFFFF"), hex("#CFE8FF"), hex("#FFD8F4"), hex("#FFF0C8") },
				},
				clouds = { count = 22, top = hex("#DCCBFF"), colors = { hex("#A88CE4"), hex("#6E56B8"), hex("#F0B8F0") } },
				banks = {
					{
						count = 9, r = 1190, y = -20, cell = 42, w = 14, h = 6, sunDir = -26,
						colors = { hex("#A890E8"), hex("#7A60C4"), hex("#54409A") }, sunColors = { hex("#F0B4EC"), hex("#B070CC"), hex("#6A429E") },
					},
					{
						count = 8, r = 1010, y = -80, cell = 32, w = 14, h = 5, sunDir = -26,
						colors = { hex("#C0A8F8"), hex("#8A6ED4"), hex("#5A46A4") }, sunColors = { hex("#FFC8F4"), hex("#C080D8"), hex("#7048A8") },
					},
				},
				sparkles = { count = 26, colors = { hex("#A8F0FF"), hex("#E6C4FF"), hex("#FFFFFF") }, size = { 9, 20 } },
				particles = { color = hex("#C8E8FF"), color2 = hex("#E8C8FF"), rate = 70, size = 2.4, lifetime = { 5, 9 }, rise = 0, brightness = 1.2, y = { 125, 400 } },
				planet = {
					pos = { -440, 430, 1000 }, d = 300, roll = -14, tilt = -16, shadeRot = 150, shade = 0.9,
					colors = { hex("#F0B0DC"), hex("#B858B0"), hex("#22104C") }, rim = hex("#FFE0F6"),
					bands = {
						{ -0.95, hex("#7A3A98") }, { -0.7, hex("#9C4CAC") }, { -0.5, hex("#D07CC4") }, { -0.32, hex("#B45CB4") },
						{ -0.14, hex("#E8A4D4") }, { 0.04, hex("#F4C4E0") }, { 0.16, hex("#C468B8") }, { 0.34, hex("#E294CC") },
						{ 0.5, hex("#A850AC") }, { 0.7, hex("#C874C0") }, { 0.86, hex("#8A429E") }, { 1, hex("#6E3490") },
					},
					storms = { { 0.22, -0.16, 0.2 }, { -0.42, 0.24, 0.12 }, { -0.1, -0.5, 0.1 } },
					storm = hex("#FFE0EE"),
					stormRim = hex("#A044A0"),
					ringSize = 2.5,
					rings = {
						{ 1.32, 0.05, hex("#6A78C8"), 0.55 }, { 1.44, 0.1, hex("#9CC8F0"), 0.12 }, { 1.67, 0.05, hex("#C8B4F4"), 0.2 },
						{ 1.79, 0.025, hex("#7A88D8"), 0.5 }, { 1.9, 0.09, hex("#B090E8"), 0.15 }, { 2.11, 0.03, hex("#E0C0FF"), 0.35 },
						{ 2.22, 0.06, hex("#7C64C8"), 0.6 },
					},
					moonlet = { r = 1.42, color = hex("#6C86C8") },
					glow = { inner = hex("#F0A0F0"), outer = hex("#9A60E0"), size = 2.4, a = 0.022 },
				},
				moon = {
					pos = { 560, 470, 820 }, d = 125, shadeRot = 40,
					colors = { hex("#D4F4FA"), hex("#7CB8DC"), hex("#2C3A80") },
					sea = hex("#5CA4CC"),
					seas = { { -0.25, 0.25, 0.34 }, { 0.2, -0.2, 0.28 }, { 0.2, 0.42, 0.2 } },
					craters = { { 0.3, 0.2, 0.16 }, { -0.4, -0.25, 0.15 }, { -0.05, -0.05, 0.12 }, { 0.05, -0.55, 0.14 } },
					crater = hex("#80BCD8"), craterRim = hex("#E4FAFF"), craterFloor = hex("#5C98C0"),
					glow = { inner = hex("#A8E8FF"), outer = hex("#6A90E8"), size = 2.6, n = 20, a = 0.028 },
				},
				nebulae = {
					{ pos = { 860, 330, -480 }, d = 330, colors = { hex("#7A5CF0"), hex("#E060C0"), hex("#58B8F0") } },
					{ pos = { -880, 330, -260 }, d = 300, colors = { hex("#4CB4E8"), hex("#7A5CF0"), hex("#B058E0") } },
				},
				islands = {
					count = 6, kind = "crystals", top = hex("#4FBF7A"), rock = hex("#5E4E78"), rock2 = hex("#4A3A5E"),
					crystals = { hex("#58D4CC"), hex("#A478F0"), hex("#EE7CB8") },
				},
				streaks = { count = 5, color = hex("#BFF6FF") },
				shards = { inner = 14, outer = 18, colors = { hex("#58D4CC"), hex("#A478F0"), hex("#EE7CB8") } },
			},
		},
		--- Finsternis über Vulkanen: dunkler Mond mit Feuerkranz, Rauchschichten mit Glut, Ascheflug, Meteore.
		Feuer = {
			lighting = {
				clockTime = 16.2, -- Tag: Roblox dunkelt Himmelsbilder nachts ab
				latitude = 35,
				brightness = 1.35,
				exposure = 0.1, -- 21.12.2026: dunkler (Wunsch des Nutzers), vorher 0.4
				ambient = hex("#A0918A"),
				outdoorAmbient = hex("#B09E94"),
				colorShiftTop = hex("#1E1008"),
			},
			atmosphere = { density = 0.12, offset = 0, color = hex("#E86A40"), decay = hex("#7A2418"), glare = 0, haze = 0 },
			sky = {
				stars = 0,
				moon = 0,
				sun = 0,
				-- Himmelsbilder (Würfel): ft = Tribüne (-Z), in Roblox liegt lf auf +X und rt auf -X
				box = { ft = 102175050161378, bk = 134777575166591, lf = 75082208682423, rt = 87910716992968, up = 89022226427847, dn = 119243200237439 },
				depth = { hex("#4B120C"), hex("#5B170E"), hex("#6B1C0F"), hex("#772010"), hex("#7F2311"), hex("#872512"), hex("#8C2713"), hex("#922913"), hex("#962A14"), hex("#992B14"), hex("#A23116"), hex("#B43F1B"), hex("#C44D20") },
			},
			clouds = { cover = 0, density = 0, color = hex("#8A4A3C") },
			color = { brightness = -0.01, contrast = 0.1, saturation = 0, tint = hex("#FFF8F3") },
			bloom = { intensity = 0.12, size = 30, threshold = 2 },
			sunRays = { intensity = 0, spread = 0 },
			decor = {
				seed = 833,
				horizon = {
					r = 2500, sunDir = -22, sunPower = 1.4, stars = 3, 
					stops = {
						{ -1700, hex("#7A2A20"), 0 }, { -300, hex("#B8442A"), 0 }, { 50, hex("#D85A30"), 0 },
						{ 480, hex("#9A3428"), 0 }, { 1150, hex("#662428"), 0 }, { 1745, hex("#4E1E26"), 0.25 }, { 2370, hex("#4A1C24"), 1 },
					},
					sunStops = {
						{ -1700, hex("#9A3420"), 0 }, { -300, hex("#E8642A"), 0 }, { 50, hex("#FF9440"), 0 },
						{ 480, hex("#DC5A2C"), 0 }, { 1150, hex("#90322A"), 0 }, { 1745, hex("#5C2026"), 0.25 }, { 2370, hex("#4A1C24"), 1 },
					},
				},
				clouds = { count = 20, top = hex("#8A6A64"), colors = { hex("#5E4648"), hex("#3A2A2E"), hex("#B07058") }, glow = hex("#D8501C") },
				banks = {
					{
						count = 9, r = 1190, y = -20, cell = 42, w = 14, h = 6, sunDir = -22,
						colors = { hex("#8A4A40"), hex("#6A3432"), hex("#A8442A") }, sunColors = { hex("#C86A48"), hex("#8A4034"), hex("#E86A30") },
					},
					{
						count = 7, r = 1000, y = -80, cell = 32, w = 14, h = 5, sunDir = -22,
						colors = { hex("#6A4844"), hex("#4A3034"), hex("#8A3826") }, sunColors = { hex("#8E5A4C"), hex("#5A3638"), hex("#C8542A") },
					},
				},
				-- hohe Rauchschleier: dunkle weiche Wolken (gleicher Bau wie Nebel, ohne Sterne)
				nebulae = {
					{ pos = { 420, 520, 930 }, d = 420, flat = 0.55, stars = 0, a = 0.05, colors = { hex("#3A1A20"), hex("#4E242A"), hex("#2A1218") } },
					{ pos = { -960, 470, 330 }, d = 420, flat = 0.5, stars = 0, a = 0.05, colors = { hex("#4A2026"), hex("#341820"), hex("#5E2C2C") } },
					{ pos = { 900, 430, -380 }, d = 420, flat = 0.5, stars = 0, a = 0.05, colors = { hex("#341820"), hex("#4E242A"), hex("#3A1A20") } },
					{ pos = { -420, 520, -930 }, d = 440, flat = 0.55, stars = 0, a = 0.05, colors = { hex("#4A2026"), hex("#341820"), hex("#5E2C2C") } },
				},
				sparkles = { count = 8, colors = { hex("#FFC070"), hex("#FF8A3A") }, size = { 7, 12 } },
				particles = { color = hex("#FF8A3D"), color2 = hex("#FFD27A"), rate = 70, size = 1.8, lifetime = { 5, 8 }, rise = 4, brightness = 1.4, y = { 130, 360 } },
				ash = {
					color = hex("#8A7670"), color2 = hex("#4E4242"), rate = 40, size = 1.6, lifetime = { 9, 13 }, rise = -0.4, speed = { 1, 3 }, y = { 190, 420 },
					texture = "rbxasset://textures/particles/smoke_main.dds", emission = 0, brightness = 1,
				},
				moon = {
					pos = { -380, 440, 960 }, d = 280, shadeRot = 130, shade = 0.9,
					colors = { hex("#6E2E26"), hex("#3A181A"), hex("#160A10") }, rim = hex("#FFB060"),
					sea = hex("#2A1216"),
					seas = { { -0.2, 0.3, 0.4 }, { 0.3, 0.1, 0.3 }, { -0.1, -0.35, 0.3 } },
					craters = { { 0.42, 0.42, 0.15 }, { -0.5, 0.05, 0.16 }, { 0.15, -0.5, 0.14 }, { 0.05, 0.05, 0.1 } },
					crater = hex("#34161A"), craterRim = hex("#8A4032"), craterFloor = hex("#220E14"),
					cracks = hex("#F0641E"),
					glow = { inner = hex("#FFB050"), outer = hex("#F04A20"), size = 3.2, n = 24, a = 0.034 },
					corona = { ring = hex("#FFC060"), flare = hex("#FFA850") },
				},
				islands = {
					count = 6, kind = "volcano", top = hex("#4A3A36"), rock = hex("#3E2E2E"), rock2 = hex("#2A2022"),
					smoke = { hex("#4A3434"), hex("#8A5A50") },
				},
				streaks = { count = 6, color = hex("#FFA040"), meteor = true },
				rocks = { count = 22, rock = hex("#3A2C2E"), crack = hex("#E8601C") },
			},
		},
		--- Polarnacht: geschwungenes Polarlicht in Grün, Türkis, Violett und Rosa, grosser Mond, schwebende Eisberge.
		Eis = {
			lighting = {
				clockTime = 14.6, -- Tag: Roblox dunkelt Himmelsbilder nachts ab
				latitude = 35,
				brightness = 1.35,
				exposure = -0.22, -- 21.12.2026: dunkler (Wunsch des Nutzers), vorher 0.12
				ambient = hex("#949AA5"),
				outdoorAmbient = hex("#A9B0BC"),
				colorShiftTop = hex("#000000"),
			},
			atmosphere = { density = 0.12, offset = 0, color = hex("#86BEE8"), decay = hex("#3A5AA0"), glare = 0, haze = 0 },
			sky = {
				stars = 0,
				moon = 0,
				sun = 0,
				-- Himmelsbilder (Würfel): ft = Tribüne (-Z), in Roblox liegt lf auf +X und rt auf -X
				box = { ft = 77422633176060, bk = 127947417875581, lf = 103496495801713, rt = 130010494434256, up = 137417526793641, dn = 117234802042626 },
				depth = { hex("#16305F"), hex("#1B396A"), hex("#1F4275"), hex("#22487E"), hex("#244C83"), hex("#265189"), hex("#28548D"), hex("#295791"), hex("#2B5994"), hex("#2B5A96"), hex("#30629D"), hex("#3E74AB"), hex("#4A84B9") },
			},
			clouds = { cover = 0, density = 0, color = hex("#D8F0FF") },
			color = { brightness = -0.01, contrast = 0.1, saturation = 0, tint = hex("#FFFEFA") },
			bloom = { intensity = 0.12, size = 32, threshold = 2 },
			sunRays = { intensity = 0, spread = 0 },
			decor = {
				seed = 844,
				horizon = {
					r = 2500, sunDir = -27, sunPower = 1.4, stars = 14, 
					stops = {
						{ -1700, hex("#2C5490"), 0 }, { -300, hex("#3E7AB4"), 0 }, { 50, hex("#4E9ABC"), 0 },
						{ 480, hex("#2A5A94"), 0 }, { 1150, hex("#1A3468"), 0 }, { 1745, hex("#142854"), 0.25 }, { 2370, hex("#12224E"), 1 },
					},
					sunStops = {
						{ -1700, hex("#386AA0"), 0 }, { -300, hex("#62A4CC"), 0 }, { 50, hex("#8CC8DC"), 0 },
						{ 480, hex("#4A80B8"), 0 }, { 1150, hex("#244680"), 0 }, { 1745, hex("#162C5C"), 0.25 }, { 2370, hex("#12224E"), 1 },
					},
				},
				clouds = { count = 22, top = hex("#F4FAFF"), colors = { hex("#C4DCF4"), hex("#86AEDC"), hex("#E0F4FF") } },
				banks = {
					{
						count = 9, r = 1190, y = -20, cell = 42, w = 14, h = 6, sunDir = -32,
						colors = { hex("#8CB8DC"), hex("#5E8EC4"), hex("#3E68A4") }, sunColors = { hex("#D4ECF8"), hex("#8CBCE0"), hex("#4E80B8") },
					},
					{
						count = 8, r = 1010, y = -80, cell = 32, w = 14, h = 5, sunDir = -32,
						colors = { hex("#B4D4F0"), hex("#7CA8D8"), hex("#4A78B4") }, sunColors = { hex("#EEF8FF"), hex("#A8D0EC"), hex("#5E90C8") },
					},
				},
				sparkles = { count = 22, colors = { hex("#CFF4FF"), hex("#FFFFFF"), hex("#B4D8FF") }, size = { 8, 17 } },
				particles = { color = hex("#E6F8FF"), color2 = hex("#B4E8FF"), rate = 70, size = 2, lifetime = { 6, 10 }, rise = -0.3, brightness = 1.2, y = { 145, 400 } },
				moon = {
					pos = { -470, 470, 930 }, d = 320, shadeRot = 140,
					colors = { hex("#F2F8FC"), hex("#B4CCE4"), hex("#2E4A84") },
					sea = hex("#94B0D0"),
					seas = { { 0.3, 0.35, 0.42 }, { -0.1, 0.5, 0.28 }, { 0.48, -0.05, 0.28 }, { 0.05, 0.12, 0.3 }, { -0.4, 0.2, 0.22 } },
					craters = {
						{ -0.36, -0.1, 0.17 }, { 0.14, -0.5, 0.2 }, { -0.28, -0.48, 0.13 }, { 0.52, -0.42, 0.11 }, { 0.24, -0.2, 0.1 }, { -0.1, -0.24, 0.07 },
						{ -0.6, 0.35, 0.1 }, { 0.1, 0.72, 0.1 }, { 0.68, 0.2, 0.09 },
					},
					crater = hex("#B8CEE4"), craterRim = hex("#FFFFFF"), craterFloor = hex("#8FACCC"),
					glow = { inner = hex("#E4F4FF"), outer = hex("#8CC0F0"), size = 2.3, n = 22, a = 0.026 },
				},
				islands = { count = 6, kind = "ice", top = hex("#FFFFFF"), rock = hex("#6E8FB0"), rock2 = hex("#5E7A96") },
				streaks = { count = 4, color = hex("#E0F8FF") },
				-- a/b: zwei Farbsätze { unten, Mitte, oben }, zwischen denen die Farbe entlang des Vorhangs wandert
				aurora = {
					curtains = {
						{
							r = 900, from = -75, to = 70, y = 190, h = 330, n = 30, waves = 1.7, sway = 90,
							a = { hex("#4CF0A0"), hex("#3CC8C0"), hex("#7A6CF0") }, b = { hex("#5CE8D0"), hex("#6A90F0"), hex("#D070E0") },
						},
						{
							r = 900, from = 120, to = 250, y = 200, h = 320, n = 28, waves = 1.5, sway = 80,
							a = { hex("#58F0B0"), hex("#40B8D8"), hex("#9A68E8") }, b = { hex("#70F0A0"), hex("#58A8E8"), hex("#E070C0") },
						},
						{
							r = 1060, from = -40, to = 100, y = 420, h = 300, n = 20, waves = 1.2, sway = 60, alpha = 0.6,
							a = { hex("#6AB8F0"), hex("#8A78F0"), hex("#D868D8") }, b = { hex("#60E8C8"), hex("#6A90F0"), hex("#A868E8") },
						},
					},
				},
				bergs = { count = 14, colors = { hex("#FFFFFF"), hex("#CFEFFF"), hex("#8FD0F0") } },
			},
		},
	},
}

--[[
	Details je Set (17.12.2026, SkyWorldBuilder.SkyDetails, Ordner <Set>/Details): Boden-Deko (Büsche, Blumen, Farne,
	Felsen, Säulenreste / Kristalle, Leucht-Pilze / Lava-Felsen, Obsidian, Glut-Pilze / Schnee, Eis, Tannen), Fahnen um
	Platz und Arena-Deck, Banner und Wimpel/Lichterkette an der Tribünen-Rückwand, Feuer/Laternen auf der Mauer, grosse
	Silhouetten hinter der Tribüne, Hängendes an Rändern und unter den Fels-Stufen, Fälle über den Arena-Rand,
	Fels-Brocken, Trittsteine zu den Satelliten, Drachen-Siegel unter der offenen Arena.
	Mengen: Anzahl Stück. sigil: dy = Höhe unter dem Deck, r = Radius, segments = Ring-Teile.
]]
SkyWorld.details = {
	budget = 1300,
	seed = 9100,
	lobbyScatter = 100,
	lobbyLanterns = 8,
	tribuneBanners = 8,
	buntingGap = 6,
	tallProps = 8,
	behindScatter = 24,
	rimHang = 2,
	rimChunks = 10,
	arenaFlagGap = 32,
	arenaScatter = 55,
	arenaChunks = 8,
	satScatter = 6,
	sigil = { dy = -80, r = 62, segments = 28 },
}

--[[
	Materialien (17.12.2026): Sim-Texturen der Haupt-Lobby (MaterialService/SimStyle) auf die Drachenwelt.
	Gesetzt von SkyWorldBuilder.SkyMaterials nach dem Bau (build und buildDetails). Nur SmoothPlastic-Teile,
	Farben bleiben. MaterialService überschreibt die Grundmaterialien (Rock -> "Sim Rock" usw.), darum hier
	nur Grundmaterial-Namen. "Stufe" = Plastic + MaterialVariant "Sim Stufe".
	classes: Teilname -> Klasse. themes: Set -> { Klasse -> Material }. Fehlt eine Klasse, bleibt das Teil glatt.
	Pflanzen, Statuen, Laternen, Stationen und Leuchtteile bleiben absichtlich glatt.
]]
SkyWorld.materials = {
	skipAncestors = { "Eggs" },
	classes = {
		-- Fels unter den Inseln, schwebende Brocken, Felsen im Himmel
		IslandRock = "rock", IslandSpike = "rock", RingRock = "rock", RingSpike = "rock", RingBody = "rock",
		FloatRock = "rock", FloatChunk = "rock", FloatChunkTip = "rock", Rock = "rock", RockCap = "rock",
		Fels = "rock", Brocken = "rock", Spitze = "rock", Kegel = "rock", Krater = "rock",
		-- Erdschicht unter dem Gras
		IslandDirt = "dirt", RingDirt = "dirt", FloatDirt = "dirt", NestBottom = "dirt",
		-- Insel-Oberflächen
		IslandTop = "grass", FloatTop = "grass", RingDeck = "grass", Wiese = "grass",
		-- Schnee (nur Eis-Thema belegt)
		PineSnow = "snow", SnowMound = "snow", WallSnow = "snow",
		-- Platz
		Plaza = "plaza", Forecourt = "plaza",
		-- Mauern und Sockel
		TribuneTier = "wall", TribuneBackWall = "wall", TribuneSide = "wall", PlazaWall = "wall",
		WallPanel = "wall", WallPlinth = "wall", Buttress = "wall", ParapetCap = "wall", RingParapet = "wall",
		ShrineFloor = "wall", PoolRim = "wall", ParkPlinth = "wall", ParkNook = "wall", StatuePlinth = "wall",
		MastFooting = "wall", GlassBase = "wall", TerminalBase = "wall",
		-- Säulen, Kanten, Dächer
		TribuneBackCap = "trim", TribuneTrim = "trim", WallCap = "trim", WallJoint = "trim", WallPillar = "trim",
		ColumnBase = "trim", ColumnCap = "trim", ColumnShaft = "trim", RuinDrum = "trim", TemplePediment = "trim",
		Saeule = "trim", Giebel = "trim", Dach = "trim", ShrineGable = "trim", ShrineRoof = "trim",
		ShrinePedestal = "trim", GateLintel = "trim", RingParapetCap = "trim", PlazaLine = "trim",
		StatuePlinthTrim = "trim",
		-- Treppen
		TribuneStep = "step", StairStep = "step", Stufe = "step", ShrineStep = "step",
		-- Holz
		StandRow = "planks", StandBeam = "wood", StandBrace = "wood", StandPost = "wood",
		BenchSeat = "planks", BenchBack = "planks", BenchFoot = "wood", FlagPole = "wood", LanternPole = "wood",
		NestTwig = "wood", PalmTrunk = "wood", PineTrunk = "wood", TreeTrunk = "wood",
		BoardPost = "wood", BoardLeg = "wood", BoardBeam = "wood", ShopBeam = "wood", ShopPillar = "wood",
	},
	themes = {
		Tempel = {
			rock = "Rock", dirt = "Ground", grass = "Grass", plaza = "Sandstone", wall = "Sandstone",
			trim = "Sandstone", step = "Stufe", planks = "WoodPlanks", wood = "Wood",
		},
		Kristall = {
			rock = "Slate", dirt = "Ground", grass = "LeafyGrass", plaza = "Slate", wall = "Slate",
			trim = "Rock", step = "Stufe", planks = "WoodPlanks", wood = "Wood",
		},
		Feuer = {
			rock = "Basalt", dirt = "Ground", grass = "Ground", plaza = "Basalt", wall = "Basalt",
			trim = "Rock", step = "Stufe", planks = "WoodPlanks", wood = "Wood",
		},
		Eis = {
			-- kein Sim-Schnee vorhanden: weisser Sim-Sand wirkt wie Schnee
			rock = "Slate", dirt = "Ground", grass = "Sand", snow = "Sand", plaza = "Concrete", wall = "Concrete",
			trim = "Slate", step = "Stufe", planks = "WoodPlanks", wood = "Wood",
		},
	},
}

--[[
	Voxel-Bäume (17.12.2026, Modelle aus ServerStorage.MapModels.Trees, Bäume-Sitzung): je Set werden die ersten
	Plätze der hohen Deko hinter der Tribüne (details.tallProps) mit diesen Modellen besetzt, der Rest bleibt
	Kit-Deko. Vorgabe Nutzer: immer alle 3 Formen (Rund, Hoch, Urzeit), Farben passend zum Set, 2–3 Farben erlaubt.
	Je Modell 77–150 Teile, darum nur 4 pro Set. Fehlt ein Modell, steht dort Kit-Deko.
]]
-- Für die Bäume (je ~80–150 Teile) wurden lobbyScatter 130 -> 100, arenaScatter 70 -> 55, tallProps 9 -> 8 gesenkt.
SkyWorld.details.trees = {
	-- Reihenfolge = Vorrang: die kleine Urzeit-Form zuerst (braucht einen Wiesenplatz, hinter der 62 Studs hohen
	-- Rückwand wäre sie unsichtbar), Rund und Hoch passen auch gross hinter die Rückwand.
	Tempel = { "Baum_Urzeit", "Baum_Rund", "Baum_Hoch", "Baum_Sakura" },
	Kristall = { "Baum_Urzeit_Kristall", "Baum_Kristall", "Baum_Hoch_Kristall", "Baum_Hoch" },
	Feuer = { "Baum_Vulkan", "Baum_Herbst", "Baum_Hoch_Vulkan", "Baum_Vulkan" },
	Eis = { "Baum_Urzeit_Schnee", "Baum_Rund_Schnee", "Baum_Schnee", "Baum_Hoch_Kristall" },
}
SkyWorld.details.treeScale = { 0.95, 1.15 }

--[[
	Unterseite der Lobby-Insel (17.12.2026, SkyWorldBuilder.SkyUnderside): feine Pixel-Lagen statt 7 × 15 Studs und
	ein Riesen-Spitz nach unten (von der Hauptlobby aus sichtbar). cell = Raster (Studs), step = Lagenhöhe,
	upper = Tiefe der bisherigen Form, inset = Einzug je Stud Tiefe, depth = Spitze, power = Verjüngung,
	noise/noiseFreq = zackige Kanten, band = jede n-te Lage hell.
]]
SkyWorld.underside = {
	-- 18.12.2026: kürzer, schneller verjüngt, natürlich (Gesteins-Flecken, Brocken, schiefe Spitze); auch Arena und Satelliten
	seed = 4.2,
	shades = { -0.08, 0, 0.09 }, -- drei Fels-Tönungen, zufällig je Quader (wirkt wie einzelne Gesteinsbrocken)
	strata = 0.035, -- leichte Lagen-Tönung (abwechselnd)
	darken = 0.18, -- nach unten dunkler
	boulder = 0.02, -- Anteil Kanten-Zellen mit herausragendem Brocken
	lobby = { cell = 8, step = { 5, 9 }, upper = 34, inset = 0.7, depth = 280, power = 1.05, drift = 0.12, noise = 10, noiseFreq = 0.035 },
	arena = { cell = 10, step = { 6, 10 }, upper = 24, inset = 0.6, depth = 200, power = 1.05, drift = 0.1, noise = 10, noiseFreq = 0.035, jetClear = 18 },
	-- Satelliten: Tiefe und oberer Teil relativ zum Radius der Insel
	satellite = { cell = 6, step = { 3.5, 6 }, upperShare = 0.35, inset = 0.5, depthShare = 2.4, power = 1.1, drift = 0.1, noise = 4, noiseFreq = 0.08 },
}

return SkyWorld
