--!strict
--[[
	MapLook/Lobby.luau – Aussehen der Main Lobby und der Fusions-Maschine (Neubau Phase 2, Stufe B, 08.12.2026).

	Masse, Lagen und Stationen stehen weiter in Config/Map.luau (lobby, glass, stations, eggs, boards, ring, parkRing,
	vip, getLayout). Hier stehen nur die Werte für den Ausbau: Pflaster-Muster, Mauer-Gliederung, Tribünen-Dach,
	Ei-Modelle, Tafel-Rahmen, Portal-Ring mit Leuchtsteinen, Strudel, Sperre, Glaswand, Bänke, Deko (Laternen,
	Pflanzkübel), Fusions-Maschine, Effekte und Texte. Gelesen von:
	  - src/server/Services/MapService/Regions/Lobby.luau, Regions/LobbyDetail/* und Regions/Fuser.luau (Bau)
	  - src/client/Controllers/LobbyFxController.luau (Schweben, Drehen, Pulsieren, Sperre, Fusion läuft)
	  - tools/mapview/detail_lobby.py (Python-Nachbau für die Bilder)

	Nur Zahlen, Texte, Tabellen und hex("#RRGGBB"), damit der Python-Nachbau die Datei lesen kann.
	Material-Namen sind Enum.Material-Namen als String. Farben und Materialien des Zeitalters kommen aus Map.themes
	(Map.getTheme); die Einträge in `materials` sind nur Ersatzwerte, falls ein Theme-Schlüssel fehlt.
	Lagen { x, z } sind im lokalen Map-Rahmen (Mitte Lobby-Platz, +X Osten, +Z Süden zur Arena).
]]

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local Look = {}

--- Teile-Budget je Zeitalter-Kopie (Richtwert Handy, Stufe B): Lobby und Fusions-Maschine zusammen höchstens 2200.
Look.budget = { Lobby = 1900, Fuser = 300 }

--- Tag für alles, was der LobbyFxController bewegt oder umschaltet (kein Vertrag, auch in der Vorschau gesetzt).
--- Attribut `Fx` sagt, was zu tun ist: "Egg", "Spin", "Pulse", "Fuser", "Portal".
Look.fxTag = "LobbyFx"

---------------------------------------------------------------------------
-- Materialien und Farben
---------------------------------------------------------------------------

--- Ersatz-Materialien (Theme-Schlüssel fehlt) und feste Materialien der Lobby.
Look.materials = {
	plaza = "Cobblestone",
	plazaAlt = "Slate",
	stone = "Slate",
	rock = "Rock",
	wood = "Wood",
	concrete = "Concrete",
	planks = "WoodPlanks",
	metal = "Metal",
	plate = "DiamondPlate",
	glass = "Glass",
	foliage = "LeafyGrass",
	soil = "Ground",
	fabric = "Fabric",
}

--- Feste Farben (gleich in allen Zeitaltern). Werte aus dem Stil-System (Theme, Map.palette, Map.blockout).
Look.colors = {
	metalDark = hex("#3A3F55"),
	metal = hex("#8C8F9E"),
	screen = hex("#1F2347"),
	soil = hex("#5A3E2A"),
	roof = hex("#F4EFE6"),
	white = hex("#FFFFFF"),
	gold = hex("#FFC531"),
	velvet = hex("#C8324A"),
	cushion = hex("#7A4FC0"),
	copper = hex("#C8803A"),
	glass = hex("#C8F4FF"),
	portalStone = hex("#8C8F9E"),
	accent = hex("#FFB627"),
	glow = hex("#FFE08A"),
	foliage = hex("#5FCB3A"),
	foliageAlt = hex("#4AAE34"),
	trunk = hex("#7A5030"),
	water = hex("#39C4FF"),
	locked = hex("#FF5C7A"),
	lockSign = hex("#2A1430"),
}

---------------------------------------------------------------------------
-- Platz: Pflaster, Wege, Muster-Feld, Mauer
---------------------------------------------------------------------------

--[[
	Pflaster (Material des Zeitalters, z. B. Cobblestone) mit Plattenband entlang der Mauer, gepflasterten Wegen
	von den Stationen zum Muster-Feld und einem runden Medaillon unter dem Spawn. Alles flache Auflagen über dem
	Boden (Höhen gestaffelt, damit nichts flimmert).
]]
Look.plaza = {
	border = 5,
	path = 12,
	pathEdge = 0.8,
	medallion = 18,
	--- Auflage-Höhen (über y = 0): Rand, Weg, Wegkante, Medaillon.
	heights = { border = 0.1, path = 0.12, pathEdge = 0.14, medallion = 0.14 },
}

--- Muster-Feld unter dem Zeitalter-Portal (wie im Referenzbild): Rahmen, Kreis-Band, 8 Strahlen, Eck-Rauten.
Look.field = {
	frame = 3,
	circleRadius = 26,
	circleWidth = 2.4,
	circleSegments = 24,
	innerRadius = 20,
	rayWidth = 1.6,
	corner = 6,
	heights = { base = 0.16, ray = 0.2, frame = 0.22, corner = 0.24, circle = 0.24, inner = 0.2 },
}

--- Niedrige Steinmauer: Körper + Abdeckplatte (zusammen Map.lobby.wall.height), Pfeiler an Ecken und alle `pilasterEvery`.
Look.wall = { capHeight = 0.8, capOverhang = 0.4, pilaster = 4.2, pilasterHeight = 4.8, pilasterCap = 0.5, pilasterEvery = 30 }

---------------------------------------------------------------------------
-- Tribüne, VIP-Loge
---------------------------------------------------------------------------

Look.tribune = {
	--- Holz-Sitzbank vorne auf jeder Stufe.
	seatDepth = 2.2,
	seatHeight = 0.6,
	seatInset = 0.5,
	--- Seitenwand: unten bis `sideLow`, Schräge bis `sideHigh` (Oberkante letzte Reihe + 2), hinten bis zum Dach.
	sideLow = 8,
	--- Dach: vorne tiefer als hinten (Neigung), ragt bis `roofFront` vor die erste Reihe (z = Vorderkante + roofFront).
	roofFront = 2,
	roofDrop = 1.2,
	roofRise = 1.8,
	roofThickness = 1.2,
	roofRibs = 5,
	--- Stützen vorne (x), Durchmesser.
	posts = { -59, -20, 20, 59 },
	postSize = 1.4,
	--- Lampen unter der Dachkante (x).
	lamps = { -30, 0, 30 },
	--- Fahnen an den Dach-Ecken: Mast-Höhe, Wimpel (Höhe, Länge).
	flagHeight = 8,
	flag = { 3, 4 },
}

Look.vip = {
	--- Fensterbank, Fensterhöhe, Sturz (zusammen = Stations-Höhe).
	sill = 3,
	window = 6.5,
	sofa = { 12, 1.6, 3 },
	ropeDistance = 2.5,
	ropeHalf = 5,
}

---------------------------------------------------------------------------
-- Dino-Eier-Shop
---------------------------------------------------------------------------

--[[
	Jedes Ei (Map.eggs.list) ist ein glänzendes Ei-Modell (Teil mit SpecialMesh "Sphere", gestreckt) mit zwei
	Musterbändern und Tupfen, auf einem Sockel mit Leuchtring und Namensschild. `glow` je Pack: 0 = keins,
	1 = leichtes Leuchten (Licht, Funkeln), 2 = stark (zusätzlich leuchtendes Band und Aura). Kauf-Punkt: eigener
	ProximityPrompt `promptName` am Marker "EggPrompt" (nur live) mit Attributen PackId und LobbyAction = `action`.
]]
Look.eggs = {
	hover = 0.5,
	reflectance = 0.25,
	plinth = 0.8,
	plate = 0.4,
	ring = 0.12,
	spot = 0.9,
	glow = {
		CoinPack1 = 0,
		CoinPack2 = 0,
		CoinPack3 = 0,
		CoinPack4 = 1,
		CoinPack5 = 2,
		CoinPack6 = 2,
		CoinPack7 = 2,
		SmallPack = 0,
		BigPack = 1,
		MegaPack = 2,
	},
	promptName = "EggBuyPrompt",
	action = "EggBuy",
	actionText = "Kaufen",
	promptDistance = 8,
}

---------------------------------------------------------------------------
-- Bestenlisten
---------------------------------------------------------------------------

Look.boards = {
	frame = 1,
	capHeight = 1.2,
	signHeight = 2.6,
	titles = { "Bestenlisten", "Rekorde" },
	legOffset = 9,
}

---------------------------------------------------------------------------
-- Zeitalter-Portal und Park-Portal
---------------------------------------------------------------------------

--[[
	Zeitalter-Portal: Stufen-Sockel (zwei runde Stufen), Steinring aus Segmenten mit Innenkante, 8 Leuchtsteine
	vorne und hinten, Schlussstein mit Juwel, Stützen. Strudel: "Plane" (Vertrag) + Rückseite + Innenscheibe,
	3 Spiral-Arme (dreht der Client), heller Kern, Partikel mit Sog nach innen, Spot-Licht nach vorne.
	Sperre (Attribut LockVisual, Client blendet bei NextAgeOpen aus): Energiebarriere (ForceField), 4 rote
	Projektor-Knoten am Ring, rotes Schild auf der Steintafel. Gesperrt wird der Strudel gedimmt (Attribut LockDim).
]]
Look.portal = {
	daisLow = 38,
	daisHigh = 32,
	runeSize = { 2.6, 1.8, 0.5 },
	runes = 8,
	lipThickness = 1.2,
	keystone = { 7, 6, 8 },
	arms = 3,
	armSegments = 5,
	armTurn = 200,
	stele = { 12, 4.2, 1.2 },
	steleZ = -12,
	colors = {
		swirl = hex("#7A5CFF"),
		swirlBack = hex("#3A3AD0"),
		swirlInner = hex("#9AB8FF"),
		arm = hex("#CFF4FF"),
		core = hex("#FFFFFF"),
		rune = hex("#8AD8FF"),
	},
}

Look.parkPortal = {
	step = { 14, 0.75, 3 },
	lipThickness = 0.9,
	moss = { { 80, 2.8 }, { 112, 3.2 }, { 150, 2.4 }, { 30, 2.6 }, { -25, 2.2 } },
	stones = { 0, 180, 60, 120 },
	arms = 2,
	armSegments = 3,
	--- Wegweiser an der Durchgangs-Öffnung (Map-Rahmen x, z, Blick in Grad).
	signpost = { -116, -18, -90 },
}

---------------------------------------------------------------------------
-- Glaswand und Zuschauerbänke
---------------------------------------------------------------------------

Look.glass = {
	transparency = 0.6,
	reflectance = 0.15,
	curbHeight = 1.4,
	mullions = { 20, 40 },
	railHeight = 3.6,
	pillar = 5.2,
	pillarExtra = 3,
	lampTilt = 20,
}

--- Bank-Vorlage (Zuschauerbänke vor der Glaswand und Bänke auf dem Platz): Sitz, Lehne, 2 Seitenteile, 2 Lehnen-Stützen.
Look.bench = { seat = 0.5, seatDepth = 2.2, back = 1.4, backThickness = 0.35, legWidth = 0.5 }

---------------------------------------------------------------------------
-- Deko auf dem Platz
---------------------------------------------------------------------------

Look.decor = {
	--- Laternen { x, z }. Licht nur an jeder `lanternLightEvery`-ten (Handy).
	lanterns = {
		{ -34, -42 },
		{ 34, -42 },
		{ -34, 26 },
		{ 34, 26 },
		{ -116, -46 },
		{ -116, 30 },
		{ 116, 22 },
		{ 64, -74 },
	},
	lanternHeight = 9,
	lanternLightEvery = 2,
	--- Pflanzkübel { x, z, Kantenlänge, "bush"/"tree" }.
	planters = {
		{ -86, 70, 4.5, "bush" },
		{ 86, 70, 4.5, "bush" },
		{ -114, -72, 6, "tree" },
		{ 112, -72, 6, "tree" },
		{ -114, 52, 4.5, "bush" },
		{ -14, -48, 3.6, "bush" },
		{ 14, -48, 3.6, "bush" },
		{ -40, 42, 4.5, "bush" },
		{ 40, 42, 4.5, "bush" },
		{ -158, -20, 4, "bush" },
		{ -158, 16, 4, "bush" },
	},
	--- Bänke auf dem Platz { x, z, Blick in Grad (wie Map: 0 = Norden), Länge }.
	benches = {
		{ -46, -22, -90, 10 },
		{ -46, 6, -90, 10 },
		{ 42, 14, 90, 10 },
		{ 42, -46, 90, 10 },
	},
}

---------------------------------------------------------------------------
-- Fusions-Maschine
---------------------------------------------------------------------------

--[[
	Fusions-Maschine (Regions/Fuser.luau), Innenmasse im Entwurf für 56 Studs Breite (wachsen mit `k` = Breite/56):
	achteckiges Podest mit Riffelblech, Treppe mit Geländer, Rückgehäuse mit Lüftung, Glaszylinder mit Energie-Kern,
	ForceField-Hülle und schwebenden Ringen, Seitentanks mit Flüssigkeit, Rohre in Pink und Lila mit Leuchtringen,
	zwei Bedienpulte mit Druckanzeige. Attribut `Working` am Zonen-Model "Lab" (Fuser.setWorking / Fuser.pulse):
	der Client lässt sie dann heller leuchten, Funken sprühen, Dampf ablassen und den Druck steigen.
]]
Look.fuser = {
	podium = 5,
	chamfer = 10,
	steps = 5,
	stepDepth = 1.6,
	colors = {
		pipe = hex("#FF5CA8"),
		pipeAlt = hex("#C07CFF"),
		shell = hex("#B05CFF"),
		liquid = hex("#FF5CA8"),
		liquidAlt = hex("#B05CFF"),
		ring = hex("#FFD6F0"),
	},
	--- Dauer eines Arbeits-Pulses, wenn Fuser.pulse ohne Sekunden aufgerufen wird.
	pulseSeconds = 6,
}

---------------------------------------------------------------------------
-- Partikel (sparsam: kleine Rate, kurze Lebensdauer)
---------------------------------------------------------------------------

--[[
	ParticleEmitter-Vorlagen. rate je Sekunde, lifetime/speed { min, max }, size/transparency { Anfang, Ende },
	colors { Anfang, Ende }, light = LightEmission, shape/inOut/style = Enum-Namen (ParticleEmitterShape,
	ParticleEmitterShapeInOut, ParticleEmitterShapeStyle), dir = EmissionDirection (NormalId), accel { x, y, z },
	enabled = false: erst der Client schaltet ein (z. B. Fusion läuft).
]]
Look.emitters = {
	-- STUDIO-TEST: Sog-Wirkung (Kugel-Oberfläche, nach innen) auf der flachen Strudel-Fläche prüfen.
	portalSuck = {
		rate = 14,
		lifetime = { 1.1, 1.6 },
		speed = { 6, 9 },
		size = { 0.6, 0.05 },
		transparency = { 0.1, 0.9 },
		colors = { hex("#CFF4FF"), hex("#B05CFF") },
		light = 1,
		shape = "Sphere",
		inOut = "Inward",
		style = "Surface",
	},
	portalCore = {
		rate = 5,
		lifetime = { 0.6, 1 },
		speed = { 1, 2 },
		size = { 0.9, 0 },
		transparency = { 0, 1 },
		colors = { hex("#FFFFFF"), hex("#9AB8FF") },
		light = 1,
		spread = 180,
	},
	parkDrift = {
		rate = 4,
		lifetime = { 2, 3 },
		speed = { 0.5, 1 },
		size = { 0.35, 0 },
		transparency = { 0.2, 1 },
		colors = { hex("#CFF4FF"), hex("#39C4FF") },
		light = 1,
		shape = "Box",
		dir = "Top",
	},
	eggSparkle = {
		rate = 2,
		lifetime = { 0.8, 1.2 },
		speed = { 0.5, 1 },
		size = { 0.35, 0 },
		transparency = { 0, 1 },
		colors = { hex("#FFFFFF"), hex("#FFFFFF") },
		light = 1,
		spread = 180,
	},
	fuserEnergy = {
		rate = 6,
		lifetime = { 1.5, 2 },
		speed = { 2, 4 },
		size = { 0.4, 0 },
		transparency = { 0.1, 1 },
		colors = { hex("#FFD6F0"), hex("#B05CFF") },
		light = 1,
		shape = "Cylinder",
		dir = "Top",
	},
	fuserSparks = {
		rate = 30,
		lifetime = { 0.3, 0.7 },
		speed = { 10, 16 },
		size = { 0.25, 0 },
		transparency = { 0, 0.4 },
		colors = { hex("#FFF4B0"), hex("#FF5CA8") },
		light = 1,
		spread = 180,
		accel = { 0, -30, 0 },
		enabled = false,
	},
	fuserSteam = {
		rate = 10,
		lifetime = { 1, 1.6 },
		speed = { 5, 8 },
		size = { 1.2, 4 },
		transparency = { 0.4, 1 },
		colors = { hex("#FFFFFF"), hex("#E8E0F0") },
		light = 0,
		spread = 12,
		dir = "Top",
		enabled = false,
	},
	fuserBubbles = {
		rate = 3,
		lifetime = { 1.5, 2.2 },
		speed = { 2, 3 },
		size = { 0.3, 0.2 },
		transparency = { 0.2, 0.8 },
		colors = { hex("#FFFFFF"), hex("#FFD6F0") },
		light = 0.6,
		shape = "Cylinder",
		dir = "Top",
	},
}

---------------------------------------------------------------------------
-- Client-Effekte (LobbyFxController)
---------------------------------------------------------------------------

Look.fx = {
	--- Nur Dinge innerhalb dieser Entfernung zur Kamera bewegen (Studs).
	distance = 230,
	--- Eier: Drehung (Bogenmass je Sekunde), Schweben (Studs), Dauer einer Schwebe-Welle (Sekunden).
	eggSpin = 0.6,
	eggBob = 0.35,
	eggPeriod = 3.2,
	--- Strudel-Arme (Bogenmass je Sekunde): Zeitalter-Portal, Park-Portal.
	swirlSpeed = 1.4,
	parkSwirlSpeed = 0.5,
	--- Puls (Sekunden je halbe Welle) und Ziel-Transparenz.
	pulsePeriod = 1.4,
	pulseTo = 0.55,
	--- Gesperrt: Strudel dimmen (LocalTransparencyModifier), Partikel-Rate und Licht mal `lockedScale`.
	lockedDim = 0.5,
	lockedScale = 0.35,
	--- Fusion läuft: Licht ×, Ringe schneller ×, Puls schneller ×, Druck steigt in `pressureRise` Sekunden auf 1.
	workingLight = 3,
	workingSpeed = 3,
	workingPulse = 4,
	pressureRise = 2.5,
	pressureFall = 4,
	ringBob = 1.2,
	ringSpeed = 1.1,
	needleMin = -70,
	needleMax = 70,
}

--- Sound-Plätze (Format wie Config/Sounds.luau). Leer = stumm. Nichts erfinden: der Designer trägt sie ein.
Look.sounds = {
	portalHum = { id = "", volume = 0.35, distance = 60 },
	fuserWork = { id = "", volume = 0.6, distance = 80 },
}

---------------------------------------------------------------------------
-- Texte
---------------------------------------------------------------------------

Look.text = {
	shopSign = "Dino-Eier-Shop",
	vipSign = "VIP",
	battleTitle = "Kampfarena",
	battleSub = "Kämpfe live ansehen",
	battleDesk = "Kämpfen",
	tradeSign = "Handels-Ecke",
	parkSign = "Zu den Parks",
	portalNext = "Nächstes Zeitalter",
	portalLast = "Letztes Zeitalter",
	lockTitle = "Gesperrt",
	--- {age} = nächstes Zeitalter. Der Client ersetzt die Zeile durch das Spieler-Attribut NextAgeHint, falls gesetzt.
	lockHint = "Erfülle die Anforderung für {age}",
	lastHint = "Rebirth bringt dich zurück nach {first}",
}

return Look
