--!strict
--[[
	MapLook/Lobby.luau – Aussehen der Main Lobby und der Fusions-Maschine (Neubau Phase 2, Stufe B, 08.12.2026).

	Masse, Lagen und Stationen stehen weiter in Config/Map.luau (lobby, glass, stations, eggs, boards, ring, parkRing,
	getLayout). Hier stehen nur die Werte für den Ausbau: Pflaster-Muster, Mauer-Gliederung, Eier-Tribüne,
	Ei-Ensembles (Scheibe, Nest, Ei), Tafel-Rahmen, Portal-Ring mit Leuchtsteinen, Strudel, Sperre, Glaswand, Bänke,
	Deko (Laternen, Pflanzkübel), Fusions-Maschine, Effekte und Texte. Gelesen von:
	  - src/server/Services/MapService/Regions/Lobby.luau, Regions/LobbyDetail/* und Regions/Fuser.luau (Bau)
	  - src/client/Controllers/LobbyFxController.luau (Schweben, Drehen, Pulsieren, Sperre, Fusion läuft)
	  - tools/mapview/detail_lobby.py (Python-Nachbau für die Bilder)

	Nur Zahlen, Texte, Tabellen und hex("#RRGGBB"), damit der Python-Nachbau die Datei lesen kann.
	Material-Namen sind Enum.Material-Namen als String. Farben und Materialien des Zeitalters kommen aus Map.themes
	(Map.getTheme); die Einträge in `materials` sind nur Ersatzwerte, falls ein Theme-Schlüssel fehlt.
	Lagen { x, z } sind im lokalen Map-Rahmen (Mitte Lobby-Platz, +X Osten, +Z Süden zur Arena).

	Polish 09.12.2026: Deko-Lagen auf den grösseren Platz (320 × 210) verteilt, Muster-Feld grösser, Zeitalter-Portal
	neu (3 Rippen mit schwebender Kugel, Werte `portal`). Portal-Farben je Zeitalter aus dem Theme (Schlüssel
	`portal`, `portalGlow`), sonst die Ersatzwerte hier.
	Eier-Tribüne 09.12.2026: `tribune` und `eggs` neu (Stufen-Tribüne mit 28 Ei-Ensembles), VIP-Loge entfällt.
	Lobby ÷ 1,5 10.12.2026 (Auftrag des Nutzers): alle Lagen und Masse um 1,5 kleiner (Platz 174 × 114, Config/Map.luau).
	Gleich bleiben Mauer- und Glas-Höhen, Bänke und Prompt-Weiten. Treppen: links und rechts nur eine feine, schmale
	Leiste (tribune.cheek), gerade Stufen-Kanten ohne Felsbrocken. Schloss gesperrter Eier sitzt am Preisschild.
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
	border = 3.3,
	path = 8,
	pathEdge = 0.55,
	medallion = 12,
	--- Auflage-Höhen (über y = 0): Rand, Weg, Wegkante, Medaillon.
	heights = { border = 0.1, path = 0.12, pathEdge = 0.14, medallion = 0.14 },
}

--- Muster-Feld unter dem Zeitalter-Portal (wie im Referenzbild): Rahmen, Kreis-Band, 8 Strahlen, Eck-Rauten.
--- Innenscheibe knapp grösser als der runde Portal-Sockel (Map.ring.base[1]).
Look.field = {
	frame = 2,
	circleRadius = 26.7,
	circleWidth = 1.6,
	circleSegments = 28,
	innerRadius = 24,
	rayWidth = 1.1,
	corner = 4.7,
	heights = { base = 0.16, ray = 0.2, frame = 0.22, corner = 0.24, circle = 0.24, inner = 0.2 },
}

--- Niedrige Steinmauer: Körper + Abdeckplatte (zusammen Map.lobby.wall.height), Pfeiler an Ecken und alle `pilasterEvery`.
Look.wall = { capHeight = 0.8, capOverhang = 0.4, pilaster = 4.2, pilasterHeight = 4.8, pilasterCap = 0.5, pilasterEvery = 20 }

---------------------------------------------------------------------------
-- Eier-Tribüne (09.12.2026, ersetzt Tribüne mit Dach und VIP-Loge)
---------------------------------------------------------------------------

--[[
	Eier-Tribüne Design B "In den Berg gehauen" (09.12.2026, Entscheid des Nutzers; Masse: Config/Map.luau
	lobby.tribune und eggs, Lage: Map.getLayout().tribune): Stufen = Felsterrassen (Fels-Körper im Theme rock, helle
	Deckplatte aus gehauenem Stein) mit unregelmässiger Kante (Vorderkante je Stück versetzt, Felsbrocken an der
	Kante). Zwei Felsrippen mit Treppen trennen Münzen | Spezial | Fossil; die Rippen tragen die Stufen-Schilder.
	Mitte: Spezial-Eier zwischen den Rippen, Goldleisten und leuchtende Kristalle, oben die Grotte in der Felswand
	(Felsbogen, Goldrahmen, Kristalle, Schild "Dino-Eier"). Links Gold-Adern und ein Stollen in der Felswand,
	rechts die Ausgrabung (Knochen und Bernstein an den Stufen, grosses Skelett in der Felswand).
	Die Felswand selbst ist Terrain (MapLook/Land.luau massif); Fels-Flächen für Skelett und Stollen = Terrain FillBlock.
]]
Look.tribune = {
	--- Massstab für die festen Studs-Werte im Bau-Code (Grotte, Kristalle, Skelett, Stollen, Ausgrabung).
	--- Lobby ÷ 1,5 (10.12.2026): 1 / 1,5.
	detail = 0.667,
	--- Deckplatte auf jeder Stufe: Dicke. Kante: Vorderkante des Fels-Körpers je Stück versetzt { min, max }
	--- (+ = zurück), Überstand der Deckplatte { min, max }. Seit 10.12.2026 gerade (moderner, klarer Stil): keine
	--- versetzten Stücke mehr, überall gleich viel Überstand (vorher { -0.5, 0.6 } und { 0.1, 0.7 }).
	deck = 0.8,
	edge = { 0, 0 },
	overhang = { 0.3, 0.3 },
	--- Felsbrocken an der Stufen-Kante: Anzahl je Stufe, Kante { min, max }, wie weit sie vorstehen { min, max }.
	--- 10.12.2026: perTier 0 (keine Klötze an den Kanten; vorher 9).
	chunks = { perTier = 0, size = { 1.7, 3.6 }, out = { 0.3, 1.1 } },
	--[[
		Rand neben jeder Treppe (10.12.2026, Wunsch des Nutzers: links und rechts nur ein ganz schmaler, feiner,
		schlichter Rand, keine Balken oder Klötze). Eine schmale Leiste je Seite direkt an der Treppenkante: `width`
		breit, folgt der Tritt-Linie und steht `lift` darüber. Vorher Felsrippen (Sockel, Keil, Walze, Kugeln, 3,3
		breit) mit Goldleiste.
	]]
	cheek = { width = 0.35, lift = 0.3, color = hex("#E58A3C") },
	--- Kristalle (Neon) je Spezial-Ei und Seite: Anzahl, Höhe { min, max } (× Massstab), Dicke, Farben.
	crystals = { count = 3, height = { 2.3, 5 }, width = 1, colors = { hex("#C08CFF"), hex("#6FE8FF"), hex("#FF8CE0") } },
	--- Grotte (oberste Stufe, Mitte): Bogen-Kämpfer und -Scheitel über der Stufe, Pfeiler-Breite, Goldrahmen,
	--- Kristalle innen.
	grotto = { spring = 23, crown = 33, pillar = 4.7, frame = 0.9, crystals = 10 },
	--- Stufen-Schild an der Stufen-Wand neben jeder Treppe (aussen) { Breite, Höhe } (Name des Zeitalters, zu dem sie
	--- führt). Seit 10.12.2026 flach an der Wand statt auf der Felsrippe.
	tierSign = { 6.2, 2.1 },
	--- Holzschild-Look der Stufen-Schilder (10.12.2026, Auftrag des Nutzers: schlicht, schön, Holz): helles Brett
	--- (WoodPlanks) in dunklem Holzrahmen, Nagelköpfe oben, Schrift creme mit dunkelbrauner Kontur.
	tierSignWood = {
		--- Abstand der Rückseite zur Felswand (Studs), Neigung (Grad, je Schild abwechselnd), Risse (Farbe, Breite).
		gap = 0.08,
		tilt = 2.5,
		crack = hex("#3B2412"),
		crackWidth = 0.065,
		board = hex("#C8925A"),
		frame = hex("#6B4426"),
		border = 0.32,
		nail = hex("#3A2A1E"),
		text = hex("#FFF4DC"),
		stroke = hex("#4A2C14"),
	},
	--- Grosses Schild über der Grotte { Breite, Höhe, Dicke }, Abstand über dem Bogen-Scheitel.
	sign = { 31, 6, 0.8 },
	signLift = 2,
	--- Ausgrabung (rechts) und Gold (links): Farben. Die glatten Fels-Flächen dafür sind Terrain (Land.massif
	--- strata.cutFaces). Feld der Gold-Brocken um den Stollen { Breite, Höhe }, Stollen-Öffnung { Breite, Höhe }.
	bone = hex("#EEDFBE"),
	amber = hex("#FF9A1E"),
	ore = hex("#FFC531"),
	oreField = { 40, 39 },
	mine = { 7.3, 8.7 },
}

---------------------------------------------------------------------------
-- Eier auf der Tribüne
---------------------------------------------------------------------------

--[[
	Jedes Ei (Config/Eggs.luau) ist ein Ensemble im Model "EggDisplay_<EggId>" (MeshSlot "EggDisplay", wird später
	gegen ein fertiges Modell getauscht): runde Scheibe (Boden im Theme des Zeitalters der Stufe) mit tiefer
	liegendem Rand in der Zweitfarbe des Eis (`accent`, wie ein Wasser-/Lava-/Blüten-Ring), 3 Würfel auf dem Rand
	(Voxel-Deko), Nest (Mulde und Zweig-Ring), darin das Ei (Model "Egg_<EggId>", MeshSlot "Egg", Fx "Egg": schwebt
	leicht und dreht sich auf dem Client). Muster je Art: Münzen-Ei 3 Tupfen, Fossil-Ei 2 Streifen und 1 Tupfen,
	Spezial-Ei 1 Band und 2 Tupfen, Aura, Licht und Funkeln, goldener Ring um die Scheibe, goldener Rahmen mit Schild
	"SPECIAL". Vorne an der Scheibe ein Preisschild (Name, Preis, Münze oder Fossil aus Teilen), auf dessen linker
	Kante ein Schloss-Symbol (seit 10.12.2026, vorher ein Schild "Locked" vor dem Ei).

	Gesperrt / offen (pro Spieler, LobbyFxController): Teile mit den Attributen OpenColor / LockedColor wechseln die
	Farbe (gesperrt: Ei fast schwarz, Scheibe, Rand und Nest gedimmt), Teile mit OpenHidden (Schloss) sind nur
	gesperrt sichtbar, Teile mit LockedHidden (Aura) nur offen. Lichter und Partikel laufen nur offen. Der Server
	baut den gesperrten Zustand (ohne Attribut `UnlockedEggs` ist alles gesperrt).

	Masse in Anteilen des Scheiben-Durchmessers D (Map.eggs.disc je Stufe) oder in Studs × Massstab s
	(s = D / Map.eggs.disc[1]).
]]
Look.eggs = {
	--- Rand-Breite (× D) und wie tief der Rand unter der Scheiben-Oberkante liegt (Studs × s).
	rim = 0.1,
	rimDrop = 0.2,
	--- Würfel auf dem Rand: Anzahl, Kante (× D).
	rimBits = 3,
	rimBit = 0.085,
	--- Nest: Durchmesser aussen und innen (× D), Höhe des Zweig-Rings (× D), Mulde (Höhe in Studs × s), Zweige.
	nest = { 0.64, 0.4, 0.17 },
	bowl = 0.23,
	twigs = 5,
	--- Ei: Breite, Höhe (× D), Abstand über der Mulde (Studs × s), Glanz.
	egg = { 0.46, 0.62 },
	hover = 0.27,
	reflectance = 0.15,
	--- Tupfen (Durchmesser × D), Streifen/Band (Höhe × D).
	spot = 0.12,
	band = 0.05,
	--- Gesperrt: Scheibe, Rand, Nest, Modell so viel Richtung Schwarz (vorher Grauwert, also ohne Farbe);
	--- Schale und Muster in `colors.lockedShell`.
	lockedDim = 0.68,
	--- Preisschild vorne auf der Scheibe { Breite, Höhe } (Studs × s), Neigung nach hinten (Grad), Symbol (Durchmesser × s).
	price = { 4.2, 1.5 },
	priceTilt = 28,
	priceIcon = 1.1,
	--- Preisschild im UI-Stil (10.12.2026): Tafel-Verlauf und Kontur wie UIStyle/Theme (panelTop, panelBottom,
	--- outline), Bernstein-Linie innen, Abstände in Pixeln der SurfaceGui (40 je Stud), Ecke als Anteil.
	priceStyle = {
		panelTop = hex("#24453A"),
		panelBottom = hex("#132A21"),
		outline = hex("#0D0E12"),
		outlineWidth = 4,
		rim = hex("#FFC531"),
		rimWidth = 2,
		rimTransparency = 0.35,
		inset = 4,
		rimInset = 9,
		corner = 0.28,
		textPadX = 0.08,
		name = hex("#F4EBD0"),
		price = hex("#FFD24A"),
		lockDisc = hex("#B8324B"),
	},
	--- Schloss-Plakette oben links am Preisschild (Durchmesser, Studs × s), nur gesperrt sichtbar.
	lockBadge = 0.95,
	--- Spezial-Ei: Rahmen-Pfosten (Kante, Studs × s), Abstand über dem Ei (Studs × s), Schild { Höhe } (Studs × s),
	--- Aura (Faktor auf die Ei-Grösse), Licht { Reichweite, Helligkeit }.
	special = { post = 0.55, above = 0.95, sign = 1.2, aura = 1.2, light = { 9.3, 1.2 } },
	colors = {
		nest = hex("#8A5A34"),
		nestAlt = hex("#6E4628"),
		bowl = hex("#4E321E"),
		lockedShell = hex("#17151E"),
		lockBody = hex("#2A1430"),
		lockText = hex("#FF5C7A"),
		shackle = hex("#9A9DAA"),
		coin = hex("#FFC531"),
		fossil = hex("#E8D8B0"),
		priceText = hex("#FFE08A"),
		specialText = hex("#3A2A00"),
	},
	promptName = "EggBuyPrompt",
	action = "EggBuy",
	--- 10.12.2026: E öffnet direkt 1 Ei (vorher "Kaufen" = Shop-Fenster). T = 3 Eier (nur mit Triple Open) ist ein
	--- zweiter Prompt, den der Client selbst anlegt (EggPreviewController, Text dort).
	actionText = "1 Ei öffnen",
	promptDistance = 8,
	--- Unsichtbarer fester Zylinder je Ei ("EggCollider", 10.12.2026: nicht durch Eier laufen): Durchmesser =
	--- Scheibe × colliderWidth, Höhe = Ei-Oberkante + colliderExtra (× Massstab).
	colliderWidth = 1,
	colliderExtra = 0.5,
}

---------------------------------------------------------------------------
-- Bestenlisten
---------------------------------------------------------------------------

Look.boards = {
	frame = 0.7,
	capHeight = 0.8,
	signHeight = 1.7,
	titles = { "Bestenlisten", "Rekorde" },
	legOffset = 6,
}

---------------------------------------------------------------------------
-- Zeitalter-Portal und Park-Portal
---------------------------------------------------------------------------

--[[
	Zeitalter-Portal (Polish 09.12.2026, Masse in Config/Map.luau `ring`): runder Sockel aus drei Stufen mit
	Leucht-Ring, 3 gebogene Rippen (Stein, Metall-Bänder an jedem `bandEvery`-ten Gelenk, Leuchtsteine aussen und
	innen auf jedem `runeEvery`-ten Stück), Fuss-Blöcke mit Sporn, Krone an der Spitze (Kragen, Kappe, Juwel,
	Dorn). Kugel: "Plane" (Vertrag, Neon durchscheinend) mit Innenkugel und hellem Kern, 3 Spiral-Arme auf der
	Oberfläche (Model SwirlArms, der Client dreht sie um die senkrechte Achse), Kugeln (LobbySwirl) kreisen
	zwischen Kern und Hülle, unsichtbare Hülle "SwirlFx" mit Sog-Partikeln nach innen und Licht.
	Sperre (Attribut LockVisual, Client blendet bei NextAgeOpen aus): rote Energie-Hülle (ForceField) um die Kugel,
	3 rote Projektor-Knoten an den Rippen mit Strahl zur Hülle, Schild "Gesperrt" auf der niedrigen Steintafel vorne
	am Sockel (verdeckt die Kugel nicht). Gesperrt wird die Kugel gedimmt (Attribut LockDim).
	Farben: Theme-Schlüssel `portal` (Kugel) und `portalGlow` (Leuchtsteine), sonst colors.swirl / colors.rune.
]]
Look.portal = {
	--- Rippen: Überlappung der Stücke an den Gelenken, Bänder, Leuchtsteine { Anteil Breite, Dicke, Anteil Länge }.
	overlap = 0.7,
	bandEvery = 2,
	band = 0.5,
	bandLength = 0.8,
	runeEvery = 2,
	runeSize = { 0.5, 0.3, 0.45 },
	--- Fuss-Block { Breite, Höhe, Tiefe } auf der Platte, Sporn (Keil nach aussen) { Breite, Höhe, Länge }.
	foot = { 4, 2, 4 },
	spur = { 2.9, 2.7, 2.7 },
	--- Leucht-Ring auf der Platte: Neon-Scheibe (Durchmesser) unter einer Steinscheibe (Durchmesser).
	glowRing = { 31, 28 },
	--- Krone an der Spitze: Kragen (Durchmesser, Höhe), Kappe, Juwel (Durchmesser), Dorn (Durchmesser, Länge).
	crown = { collar = 4, collarHeight = 2, cap = 4.3, gem = 2.1, spike = 0.6, spikeLength = 2.3 },
	--- Kugel: Innenkugel und Kern (Anteil des Kugel-Durchmessers), Sog-Hülle (Zugabe zum Durchmesser).
	--- Innenkugel dunkler als die Hülle (Anteil Richtung colors.deep, kein Neon, halb durchsichtig): wirkt wie ein
	--- Schlund, gibt Tiefe; der helle Kern scheint durch.
	inner = 0.66,
	innerDeep = 0.55,
	innerTransparency = 0.15, -- 12.12.2026: dichter (vorher 0,45)
	core = 0.3,
	suckExtra = 8,
	--- Spiral-Arme auf der Kugel: Anzahl, Stücke je Arm, Drehung über die ganze Höhe (Grad), Breite, Abstand zur Oberfläche.
	arms = 3,
	armSegments = 10,
	armTurn = 300,
	armWidth = 0.45, -- 12.12.2026: schmaler (vorher 0,75), weniger grell
	armLift = 0.4,
	--- Steintafel vorne auf dem Sockel (niedrig, verdeckt die Kugel nicht): Grösse und Lage (lokal z).
	stele = { 8, 2.8, 0.8 },
	steleZ = -15.3,
	--- Sperre: Projektor-Knoten innen an den Rippen { Breite, Höhe, Tiefe zur Kugel }, Strahl-Dicke.
	lockNode = { 1.2, 1.2, 0.7 },
	lockRay = 0.35,
	colors = {
		swirl = hex("#3D8BFF"),
		deep = hex("#0A1650"),
		arm = hex("#CFF4FF"),
		core = hex("#FFFFFF"),
		rune = hex("#8AD8FF"),
		band = hex("#C8803A"),
	},
}

Look.parkPortal = {
	step = { 9.3, 0.75, 2 },
	lipThickness = 0.6,
	moss = { { 80, 1.9 }, { 112, 2.1 }, { 150, 1.6 }, { 30, 1.7 }, { -25, 1.5 } },
	stones = { 0, 180, 60, 120 },
	arms = 2,
	armSegments = 3,
	--- Wegweiser an der Durchgangs-Öffnung (Map-Rahmen x, z, Blick in Grad).
	--- 14.12.2026: z -12 -> -13.5, Abstand zum grösseren Sockel des Park-Portals (Map.parkRing 16).
	signpost = { -104, -13.5, -90 },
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

--- Polish 09.12.2026: gleiche Deko wie vorher (8 Laternen, 11 Kübel, 4 Bänke), neu verteilt auf den Platz 320 × 210:
--- Laternen an den Ecken des Muster-Felds, am Park-Durchgang und an der Ostseite, Bäume in den hinteren Ecken,
--- Büsche am Spawn-Weg, an den Bankreihen und in der Park-Nische, Bänke links und rechts des Muster-Felds.
--- Lobby kleiner 10.12.2026: gleiche Deko, neu gesetzt auf den Platz 260 × 170 (Muster-Feld 84 um das Portal bei
--- (0, 0), Spawn (0, -60)). Jedes Stück hält mindestens 3 Studs Abstand zu Stationen, Bänken und Platzrand.
Look.decor = {
	--- Laternen { x, z }. Licht nur an jeder `lanternLightEvery`-ten (Handy).
	--- Lobby ÷ 1,5 10.12.2026: alle Lagen und Grössen um 1,5 kleiner.
	lanterns = {
		{ -33, -33 },
		{ 33, -33 },
		{ -33, 33 },
		{ 33, 33 },
		{ -81, -21 },
		{ -81, 17 },
		{ 82, -36 }, -- 11.12.2026: vorher { 81, 4 }, Platz der Fusions-Maschine (Config.Map Fusion)
		{ 56, 30 },
	},
	lanternHeight = 6,
	lanternLightEvery = 2,
	--- Pflanzkübel { x, z, Kantenlänge, "bush"/"tree" }.
	planters = {
		{ -59, 49, 3, "bush" },
		{ 59, 49, 3, "bush" },
		{ -80, -51, 4, "tree" },
		{ 80, -51, 4, "tree" },
		{ 82, -43, 3, "bush" }, -- 11.12.2026: vorher { 81, 19 }, Platz der Fusions-Maschine
		{ -9, -34, 2.4, "bush" },
		{ 9, -34, 2.4, "bush" },
		{ -20, 37, 3, "bush" },
		{ 20, 37, 3, "bush" },
		{ -112, -13, 2.7, "bush" },
		{ -112, 11, 2.7, "bush" },
	},
	--- Bänke auf dem Platz { x, z, Blick in Grad (wie Map: 0 = Norden), Länge }.
	benches = {
		{ -37, -16, -90, 7 },
		{ -37, 12, -90, 7 },
		-- 11.12.2026: rechte Bänke vorher { 37, 3 } und { 37, 15 } (jetzt Treppe der Fusions-Maschine), auf deren alten Platz
		{ 37, -30, 90, 7 },
		{ 37, -42, 90, 7 },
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
	-- 11.12.2026 (HQ-Umbau): kein Podest und keine Treppe mehr, flache Bodenplatte (base) direkt am Boden.
	-- podium/steps/stepDepth bleiben nur für den Python-Port (tools/mapview), Regions/Fuser nutzt sie nicht mehr.
	podium = 5,
	chamfer = 10,
	steps = 5,
	stepDepth = 1.6,
	--- Höhe der Bodenplatte (Riffelblech, man läuft ohne Stufe hinauf).
	base = 0.8,
	--- Weg zur Platzmitte beginnt so weit vor der Vorderkante der Maschine.
	apron = 1,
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
	-- STUDIO-TEST: Sog-Wirkung prüfen: Teilchen entstehen auf der unsichtbaren Hülle "SwirlFx" (Kugel, Durchmesser
	-- sphere + portal.suckExtra) und fliegen nach innen zur Portal-Kugel.
	portalSuck = {
		rate = 14,
		lifetime = { 1.1, 1.6 },
		speed = { 6, 9 },
		size = { 0.6, 0.05 },
		transparency = { 0.1, 0.9 },
		colors = { hex("#CFF4FF"), hex("#3D8BFF") },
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
	--- Strudel-Arme (Bogenmass je Sekunde): Zeitalter-Portal (dreht um die senkrechte Achse, Attribut Axis = "Y"),
	--- Park-Portal (dreht in der Portal-Fläche).
	swirlSpeed = 1.4,
	parkSwirlSpeed = 0.5,
	--- Puls (Sekunden je halbe Welle) und Ziel-Transparenz.
	pulsePeriod = 1.4,
	pulseTo = 0.55,
	--- Gesperrt: Strudel dimmen (LocalTransparencyModifier), Partikel-Rate und Licht mal `lockedScale`.
	lockedDim = 0.25, -- 12.12.2026: Kugel auch gesperrt gut sichtbar (vorher 0,5)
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
	shopSign = "Dino-Eier",
	--- Eier-Tribüne: Schild am Spezial-Ei, Schloss, Preis-Platzhalter (falls Config/Eggs keinen Preis liefert).
	specialSign = "SPECIAL",
	lockedSign = "Locked",
	priceUnknown = "?",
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
