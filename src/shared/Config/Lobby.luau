--!strict
--[[
	Lobby.luau – Werte der Lobby-Welt (Agent 27, Welle 3).

	Wird NICHT in Config/init.luau eingetragen (Ordnerregel Welle 3). Direkt laden:

	    local Lobby = require(game:GetService("ReplicatedStorage").Shared.Config.Lobby)

	Benutzer: LobbyService (baut die Welt per Code beim Serverstart) und LobbyController (Client:
	Hinweise, Tafeln, Wegweiser). Alle Werte sind offene Standardwerte und hier änderbar.

	Koordinaten: Mitte der Lobby = (0, 0, 0), Boden = Y 0, Blick beim Spawn nach -Z (Norden).
	Stationen stehen auf einem Ring um den Platz in der Mitte. `angle` = Grad im Uhrzeigersinn von
	Norden (-Z), `radius` = Abstand von der Mitte. Jede Station schaut zur Mitte. Im Bauplan einer
	Station ist lokal -Z = vorne (zur Mitte), +Z = hinten (nach aussen).

	Lageplan (Draufsicht, Norden oben): siehe docs/systeme/Lobby.md.
]]

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local Lobby = {}

---------------------------------------------------------------------------
-- Welt
---------------------------------------------------------------------------

Lobby.world = {
	--- Name des Ordners in Workspace.
	folderName = "Lobby",
	--- Halbe Kantenlänge der Bodenplatte (Studs). Spielbar ist `playableHalf` (Felswand steht innen davor).
	groundHalf = 230,
	groundThickness = 4,
	playableHalf = 226,
	--- Startwert für die Zufallsverteilung der Deko (gleiche Lobby bei jedem Start).
	seed = 20261207,
	--- Vorlage-Teile aus Studio, die beim Bauen entfernt werden (liegen sonst auf dem Lobby-Boden).
	removeTemplateParts = { "Baseplate", "SpawnLocation" },
}

--- Höhen der Schichten (Oberkante). Alle mindestens 0.04 auseinander (kein Flackern).
Lobby.layers = {
	grassPatchTop = 0.08,
	patchTop = 0.12,
	pathTop = 0.2,
	plazaBaseTop = 0.3,
	plazaInnerTop = 0.4,
	mosaicTop = 0.5,
}

Lobby.colors = {
	grass = rgb(96, 160, 78),
	grassDark = rgb(80, 138, 66),
	grassLight = rgb(120, 180, 92),
	path = rgb(214, 196, 150),
	pathEdge = rgb(176, 156, 112),
	plazaBase = rgb(92, 96, 108),
	plazaInner = rgb(176, 174, 166),
	stone = rgb(138, 138, 148),
	stoneDark = rgb(94, 96, 108),
	stoneLight = rgb(192, 190, 182),
	wood = rgb(134, 96, 62),
	woodDark = rgb(92, 64, 40),
	trunk = rgb(112, 80, 52),
	leaf = { rgb(62, 140, 70), rgb(84, 164, 84), rgb(48, 112, 60) },
	rock = { rgb(128, 128, 136), rgb(106, 106, 114), rgb(152, 148, 142) },
	bone = rgb(240, 232, 205),
	basalt = rgb(62, 54, 60),
	lava = rgb(255, 112, 30),
	gold = rgb(255, 200, 60),
	flame = rgb(255, 150, 40),
	white = rgb(246, 246, 250),
	snow = rgb(244, 247, 252),
}

---------------------------------------------------------------------------
-- Platz in der Mitte, Spawn
---------------------------------------------------------------------------

Lobby.plaza = {
	baseSize = 68,
	innerSize = 60,
	--- Vier farbige Felder (Zeitalter-Farben) unter dem Spawn, Kantenlänge je Feld.
	mosaicSize = 28,
	--- Obelisken in den vier Ecken (Abstand von der Mitte).
	obeliskOffset = 26,
	obeliskHeight = 10,
	--- Bänke am Rand (Abstand von der Mitte).
	benchOffset = 29,
}

Lobby.spawn = {
	name = "LobbySpawn",
	--- Tag (CollectionService), den der ParkService für den Rückweg sucht (Config/Park.luau, lobby.spawnTag).
	tag = "LobbySpawn",
	size = Vector3.new(14, 0.3, 14),
	color = rgb(235, 235, 240),
}

---------------------------------------------------------------------------
-- Wege
---------------------------------------------------------------------------

Lobby.paths = {
	width = 8,
	--- Der Weg beginnt am Platz (Abstand von der Mitte) und endet vor der Station.
	startRadius = 31,
}

---------------------------------------------------------------------------
-- Zeitalter-Looks der vier Portale (Name, Zeitspanne und Texte kommen aus Config/Portals.luau)
---------------------------------------------------------------------------

Lobby.portalLook = {
	Trias = {
		color = rgb(232, 112, 48),
		stone = rgb(198, 100, 62),
		stoneDark = rgb(150, 66, 42),
		ground = rgb(226, 196, 140),
		tagline = "The first dinos",
	},
	Jura = {
		color = rgb(76, 190, 96),
		stone = rgb(96, 120, 78),
		stoneDark = rgb(62, 86, 54),
		ground = rgb(86, 138, 70),
		tagline = "Era of the giants",
	},
	Kreide = {
		color = rgb(72, 140, 230),
		stone = rgb(232, 232, 224),
		stoneDark = rgb(166, 176, 192),
		ground = rgb(214, 218, 200),
		tagline = "The last kings",
	},
	Eiszeit = {
		color = rgb(150, 226, 250),
		stone = rgb(176, 224, 244),
		stoneDark = rgb(120, 170, 206),
		ground = rgb(244, 247, 250),
		tagline = "Giants of ice and fur",
	},
}

Lobby.portal = {
	--- Schild am Torbogen: Pixel pro Stud (kleiner = grössere Schrift).
	signPixelsPerStud = 30,
	--- Kugeln im Portal drehen sich (nur Client, siehe `client.swirl`).
	swirlCount = 3,
	swirlSize = 1.4,
	--- Mitte der Portalfläche über dem Boden.
	planeCenterY = 9,
}

---------------------------------------------------------------------------
-- Stationen (Reihenfolge = Reihenfolge im Ring, im Uhrzeigersinn ab Norden)
---------------------------------------------------------------------------

export type ZoneDef = {
	--- Wert des Attributs `Zone` (Vertrag, SCHNITTSTELLEN Welle 3).
	zone: string,
	--- Bauplan: "Portal", "Battle", "Lab", "Park", "Trade", "Shop", "Lexicon", "Leaderboards", "Vip".
	kind: string,
	portalId: string?,
	angle: number,
	radius: number,
	--- Abstand von der Mitte der Station bis zur Vorderkante (für Weg-Ende und Prompt).
	front: number,
	--- Höhe des schwebenden Namens über dem Boden.
	labelHeight: number,
	color: Color3,
}

Lobby.zones = {
	{ zone = "Portal_Trias", kind = "Portal", portalId = "Trias", angle = -45, radius = 100, front = 10, labelHeight = 30, color = Lobby.portalLook.Trias.color },
	{ zone = "Portal_Jura", kind = "Portal", portalId = "Jura", angle = -15, radius = 100, front = 10, labelHeight = 30, color = Lobby.portalLook.Jura.color },
	{ zone = "Portal_Kreide", kind = "Portal", portalId = "Kreide", angle = 15, radius = 100, front = 10, labelHeight = 30, color = Lobby.portalLook.Kreide.color },
	{ zone = "Portal_Eiszeit", kind = "Portal", portalId = "Eiszeit", angle = 45, radius = 100, front = 10, labelHeight = 30, color = Lobby.portalLook.Eiszeit.color },
	{ zone = "Battle", kind = "Battle", angle = 75, radius = 102, front = 14, labelHeight = 29, color = rgb(224, 72, 60) },
	-- Welle B 08.12.2026: labelHeight 40 (vorher 32), die Halle hat jetzt zwei Tafel-Reihen und ist ca. 35 Studs hoch.
	{ zone = "Leaderboards", kind = "Leaderboards", angle = 105, radius = 108, front = 9, labelHeight = 40, color = rgb(250, 200, 70) },
	{ zone = "Lab", kind = "Lab", angle = 135, radius = 100, front = 15, labelHeight = 22, color = rgb(70, 210, 240) },
	{ zone = "Park", kind = "Park", angle = 165, radius = 100, front = 6, labelHeight = 23, color = rgb(90, 200, 100) },
	{ zone = "Trade", kind = "Trade", angle = 195, radius = 100, front = 14, labelHeight = 15, color = rgb(240, 170, 60) },
	{ zone = "Shop", kind = "Shop", angle = 225, radius = 100, front = 8, labelHeight = 19, color = rgb(250, 200, 60) },
	{ zone = "Lexicon", kind = "Lexicon", angle = 255, radius = 100, front = 10, labelHeight = 18, color = rgb(214, 150, 96) },
	{ zone = "VipLounge", kind = "Vip", angle = 285, radius = 108, front = 15, labelHeight = 21, color = rgb(255, 196, 60) },
} :: { ZoneDef }

--- Texte der Stationen (Deutsch). `name` = Anzeigename, `action` = Text am Prompt, `sub` = Untertitel
--- auf dem Schild. Für Portale kommen Name und Zeitspanne aus Config/Portals.luau (`action` gilt für alle).
Lobby.text = {
	portalAction = "Draw cards",
	zones = {
		Battle = { name = "Battle Arena", action = "Fight", sub = "1v1 · Freundeskampf · Boss-Raid" },
		Leaderboards = { name = "Leaderboards", action = "Ansehen", sub = "The top 3 of the week win a prize dino" },
		Lab = { name = "DNA Lab", action = "Create hybrids", sub = "Two dinos become one hybrid" },
		Park = { name = "Dino Park", action = "Enter park", sub = "Your own museum" },
		Trade = { name = "Trading Post", action = "Tauschen", sub = "Trade dinos with players" },
		Shop = { name = "Shop", action = "Einkaufen", sub = "Eggs, fossils and passes" },
		Lexicon = { name = "Dino Index", action = "Open index", sub = "All dinos, variants and hybrids" },
		VipLounge = { name = "VIP Lounge", action = "Eintreten", sub = "VIP pass only" },
	} :: { [string]: { name: string, action: string, sub: string } },
	vipExitAction = "Leave lounge",
	vipExitObject = "VIP Lounge",
	-- Meldungen (Server -> Client, Toast)
	vipDenied = "The VIP lounge is only open with the VIP pass. You can find it in the shop.",
	vipChecking = "Your passes are still being checked. Try again in a moment.",
	vipBusy = "You can't do that during a battle or trade.",
	vipWelcome = "Welcome to the VIP lounge!",
	vipLeft = "You are back in the lobby.",
	-- Client
	noHandler = "This window is not available yet.",
	guideNotice = "New here? Go to the Triassic portal and draw your first card!",
	guideLabel = "Draw your first card here!",
	boardsLoading = "Loading leaderboard ...",
	boardsOff = "Leaderboards are not available right now.",
	boardsEmpty = "No entries yet.",
	boardsYou = "You: %s",
	boardsYouRank = "You: place %d · %s",
	boardsNote = "Updated every 5 minutes",
}

--- ProximityPrompt jeder Station (Server baut sie, Client hört auf PromptTriggered).
Lobby.prompt = {
	name = "ZonePrompt",
	maxActivationDistance = 14,
	holdDuration = 0,
	keyboardKey = Enum.KeyCode.E,
	gamepadKey = Enum.KeyCode.ButtonX,
	requiresLineOfSight = false,
	--- Server: so viel Toleranz (Studs) über `maxActivationDistance`, bevor ein Auslösen abgelehnt wird.
	serverDistanceSlack = 12,
}

--- Schwebende Namen (BillboardGui) über den Stationen.
Lobby.labels = {
	maxDistance = 160,
	size = Vector2.new(182, 45),
}

---------------------------------------------------------------------------
-- Bestenlisten-Tafeln (Daten: LeaderboardService, Anzeige: LobbyController)
---------------------------------------------------------------------------

Lobby.boards = {
	--- Einträge pro Tafel (Top N). Muss zu den Zeilen im SurfaceGui passen.
	rows = 10,
	--- Tafelgrösse (Studs) und Abstand der Mitten.
	size = Vector2.new(13, 17),
	spacing = 14,
	--- Welle B 08.12.2026: Mehr als `perRow` Tafeln: zwei Reihen mit kleineren Tafeln (compactSize/compactSpacing),
	--- damit die Halle nicht breiter wird (Kampf-Arena steht knapp daneben). 9 Listen = 5 unten + 4 oben,
	--- Breite 5 × 11 + 2 = 57 Studs (vorher 58 mit 4 Tafeln). rowGap = Abstand der Reihen (Unterkante zu Unterkante
	--- minus Tafelhöhe).
	perRow = 5,
	compactSize = Vector2.new(10, 12),
	compactSpacing = 11,
	rowGap = 2.2,
	pixelsPerStud = 40,
	--- Farbe der Titelleiste je Liste (Config/Leaderboards.luau: Wins, Collection, Level).
	accent = {
		Wins = rgb(240, 120, 50),
		Collection = rgb(170, 100, 240),
		Level = rgb(80, 200, 120),
		Rebirths = rgb(240, 200, 60), -- Rebirth 07.12.2026
		-- Welle B 08.12.2026
		RarestDino = rgb(230, 80, 160),
		Coins = rgb(250, 210, 60),
		WinRate = rgb(70, 170, 240),
		Battles = rgb(224, 72, 60),
		Packs = rgb(90, 210, 200),
		Rank1v1 = rgb(120, 110, 255), -- 20.12.2026 ersetzt "Bester Park"
	} :: { [string]: Color3 },
	background = rgb(22, 24, 34),
	rowA = rgb(34, 37, 50),
	rowB = rgb(28, 31, 43),
	textColor = rgb(236, 238, 245),
	mutedColor = rgb(150, 156, 175),
	rankColors = { rgb(255, 206, 70), rgb(205, 210, 220), rgb(214, 140, 80) },
	selfColor = rgb(110, 230, 150),
}

---------------------------------------------------------------------------
-- VIP-Lounge
---------------------------------------------------------------------------

Lobby.vip = {
	--- Schlüssel in Config/Monetization.luau (Gamepass). Der Server prüft über MonetizationService.ownsPass.
	passKey = "VipLounge",
	--- Gold-Statue in der Lounge (DinoBuilder, Variante Gold). Ausschalten: enabled = false.
	statue = {
		enabled = true,
		dinoId = "TyrannosaurusRex",
		variant = "Gold",
		-- STUDIO-TEST: Rex-Modell bei Massstab 1; Länge prüfen (Ziel ca. 12 Studs).
		scale = 0.9,
		detail = "low",
	},
}

---------------------------------------------------------------------------
-- Deko
---------------------------------------------------------------------------

Lobby.decor = {
	trees = 56,
	rocks = 30,
	ferns = 40,
	grassPatches = 22,
	--- Mindestabstand der Deko zu Stationen, Wegen, Platz und Vulkan (Studs).
	stationKeepOut = 42,
	pathKeepOut = 7,
	plazaKeepOut = 42,
	volcanoKeepOut = 66,
	maxAttempts = 40,
}

Lobby.volcano = {
	center = Vector3.new(0, 0, -175),
	--- { Kantenlänge, Höhe } der Stufen von unten nach oben.
	layers = {
		{ 84, 14 },
		{ 70, 14 },
		{ 56, 14 },
		{ 42, 14 },
		{ 30, 12 },
	},
	lavaWidth = 5,
	smokeRate = 6,
}

--- Felswand am Rand (Blöcke unterschiedlicher Höhe).
Lobby.rim = {
	blockWidth = 40,
	minHeight = 18,
	maxHeight = 40,
	depth = 20,
}

---------------------------------------------------------------------------
-- Beleuchtung
---------------------------------------------------------------------------

Lobby.lighting = {
	enabled = true,
	clockTime = 14.5,
	brightness = 3,
	ambient = rgb(112, 118, 130),
	outdoorAmbient = rgb(150, 156, 168),
	colorShiftTop = rgb(255, 238, 210),
	exposureCompensation = 0,
	atmosphere = {
		density = 0.3,
		offset = 0.2,
		color = rgb(200, 190, 175),
		decay = rgb(108, 116, 130),
		glare = 0.2,
		haze = 1.4,
	},
	bloom = { enabled = true, intensity = 0.18, size = 20, threshold = 1.2 }, -- 14.12.2026 gedämpft (vorher 0.3/22/1.1)
	colorCorrection = { enabled = true, saturation = 0.12, contrast = 0.06 },
	--- Namen der angelegten Objekte in Lighting (werden beim Neubau ersetzt).
	names = { atmosphere = "LobbyAtmosphere", bloom = "LobbyBloom", color = "LobbyColor" },
}

---------------------------------------------------------------------------
-- Neuer Spieler: Wegweiser zum ersten Portal
---------------------------------------------------------------------------

Lobby.guide = {
	--- Spieler-Attribut, das der Server setzt (Zonen-Name) solange der Spieler keinen Dino hat.
	attribute = "LobbyGuide",
	zone = "Portal_Trias",
	--- Client: Pfeil verschwindet, wenn der Spieler näher als so viele Studs ist.
	hideDistance = 16,
	maxDistance = 600,
	color = rgb(255, 224, 90),
}

---------------------------------------------------------------------------
-- Client (LobbyController)
---------------------------------------------------------------------------

Lobby.client = {
	--- Ab dieser Entfernung zum Prompt-Anker wird die Station hervorgehoben.
	hintDistance = 26,
	--- Sekunden zwischen zwei Abstandsprüfungen.
	hintInterval = 0.2,
	--- Zonen, die sich in der Nähe von selbst öffnen (ohne Taste): Radius zum Prompt-Anker in Studs, `enter` löst
	--- einmal aus, erst nach `leave` wieder (10.12.2026: Kämpfen-Schild der Arena).
	autoOpen = {
		Travel = { enter = 5, leave = 10 }, -- 21.12.2026: Reise-Schild (Config/Travel)
		Battle = { enter = 6, leave = 11 }, -- 14.12.2026 kleiner (vorher 12 / 20), Wunsch des Nutzers
	} :: { [string]: { enter: number, leave: number } },
	highlight = {
		fillTransparency = 0.88,
		fillPulse = 0.7,
		outlineTransparency = 0,
		pulseSeconds = 0.8,
	},
	toast = { seconds = 3, width = 520 }, -- 19.12.2026: vorher 4.5
	swirl = {
		--- Nur Kugeln näher als das an der Kamera werden bewegt.
		distance = 220,
		radiusX = 5,
		radiusY = 6,
		speed = 1.1,
		spin = 1.6,
	},
	--- Tafel-Anfrage beim Start: Versuche und Wartezeit (wächst mit jedem Versuch).
	boardsRetries = 8,
	boardsRetryDelay = 3,
}

return Lobby
