--!strict
--[[
	BattleUIController/Settings.luau – alle OFFENEN Anzeige-Werte der Kampf-UI (Agent 26).

	Hier steht nur, was die ANZEIGE betrifft: Farben, Grössen, Tasten, Kamera, Effekt-Dauern, Texte.
	Spielwerte (Trefferfenster, Block-Fenster, Ladezeiten, Schaden, Belohnungen) stehen in
	Shared.Config.Battle / Config.Rarities und werden vom Server entschieden. Die Kampf-UI liest sie
	nur über Shared.Battle.Rules, damit Anzeige und Server-Bewertung genau übereinstimmen.

	Stellen, die in Roblox Studio geprüft werden müssen, sind mit "STUDIO-TEST" markiert.
]]

local Settings = {}

---------------------------------------------------------------------------
-- Bildschirm-Ebenen (ScreenGui.DisplayOrder)
---------------------------------------------------------------------------
--- Regel für alle ScreenGuis in src/client: Menüs 10–19, Zieh-UI 20–29, Kampf-UI 30–39.
--- Fehler-Runde 07.12.2026: vorher 20/30/45 (die Kampf-Lobby lag auf der Ebene des Portal-Fensters).
Settings.displayOrder = {
	lobby = 30,
	battle = 32,
	popup = 35,
}

---------------------------------------------------------------------------
-- Schrift und Farben (UI-Stil-Runde 08.12.2026: Roblox-Stil)
-- Allgemeine Farben, Schrift, Ecken und Ränder kommen aus src/client/UI/Theme.luau (unten: adoptTheme,
-- THEME_MAP). Die Werte hier sind nur der Ersatz, falls Theme fehlt. Kampf-eigene Farben (HP-Stufen,
-- Schaden, Block, Ladung, Super, Bewertungen) bleiben hier, kräftig.
---------------------------------------------------------------------------
Settings.fonts = {
	title = Enum.Font.FredokaOne, -- Titel, grosse Zahlen, Knöpfe (Theme.font.title)
	body = Enum.Font.GothamBold, -- Text (Theme.font.bold)
	number = Enum.Font.FredokaOne, -- Zahlen (Theme.font.number)
}

Settings.colors = {
	-- Flächen und Text (aus Theme, siehe THEME_MAP)
	overlay = Color3.fromRGB(8, 12, 30),
	window = Color3.fromRGB(216, 245, 232), -- 19.12.2026 Mint (davor Blau)
	windowDark = Color3.fromRGB(181, 230, 207),
	header = Color3.fromRGB(60, 160, 255),
	headerDark = Color3.fromRGB(34, 112, 230),
	panel = Color3.fromRGB(216, 245, 232),
	panelLight = Color3.fromRGB(94, 158, 128),
	panelDark = Color3.fromRGB(114, 184, 151),
	stroke = Color3.fromRGB(18, 30, 72),
	outline = Color3.fromRGB(12, 16, 38), -- dicker dunkler Rand von Knöpfen, Leisten und Schrift
	text = Color3.fromRGB(255, 255, 255),
	textDim = Color3.fromRGB(196, 214, 248),
	textDark = Color3.fromRGB(16, 20, 36),
	accent = Color3.fromRGB(255, 188, 30),
	accentDark = Color3.fromRGB(232, 128, 14),
	disabled = Color3.fromRGB(112, 120, 146),
	disabledText = Color3.fromRGB(206, 210, 222),
	good = Color3.fromRGB(70, 208, 84),
	bad = Color3.fromRGB(240, 62, 62),
	warn = Color3.fromRGB(255, 208, 40),
	button = Color3.fromRGB(40, 156, 255),
	buttonGood = Color3.fromRGB(70, 208, 84),
	buttonBad = Color3.fromRGB(240, 62, 62),
	buttonNeutral = Color3.fromRGB(92, 110, 186),
	tabActive = Color3.fromRGB(255, 188, 30),
	currency = Color3.fromRGB(255, 214, 72),
	luck = Color3.fromRGB(96, 240, 120),
	purple = Color3.fromRGB(164, 88, 255),
	pink = Color3.fromRGB(255, 96, 196),
	-- Kampf-eigene Farben (kräftig, bleiben hier)
	hpHigh = Color3.fromRGB(64, 226, 88),
	hpMid = Color3.fromRGB(255, 200, 30),
	hpLow = Color3.fromRGB(245, 50, 50),
	hpTrail = Color3.fromRGB(255, 244, 196),
	barBack = Color3.fromRGB(34, 20, 13),
	charge = Color3.fromRGB(30, 170, 255),
	chargeFull = Color3.fromRGB(120, 230, 255),
	super = Color3.fromRGB(226, 56, 236),
	superFull = Color3.fromRGB(255, 130, 255),
	block = Color3.fromRGB(245, 46, 46),
	blockWindow = Color3.fromRGB(60, 235, 96),
	ally = Color3.fromRGB(50, 160, 255),
	enemy = Color3.fromRGB(255, 76, 64),
	ratingPerfect = Color3.fromRGB(255, 214, 30),
	ratingGood = Color3.fromRGB(80, 235, 100),
	ratingMissed = Color3.fromRGB(240, 70, 70),
	damageNormal = Color3.fromRGB(255, 255, 255),
	damageSpecial = Color3.fromRGB(255, 160, 30),
	damageSuper = Color3.fromRGB(255, 90, 245),
	damageDot = Color3.fromRGB(180, 100, 255),
	damageReflect = Color3.fromRGB(200, 205, 220),
	heal = Color3.fromRGB(80, 245, 110),
	statusBad = Color3.fromRGB(235, 70, 60),
	statusGood = Color3.fromRGB(50, 190, 100),
}

--- Grösste Schriftgrösse je Rolle (TextScaled mit UITextSizeConstraint).
Settings.textSize = {
	title = 36,
	heading = 26,
	normal = 18,
	small = 14,
	button = 24,
	big = 110,
	banner = 72,
	damage = 40,
	damageBig = 54,
	rating = 46,
	resultTitle = 76,
	rewardNumber = 40,
}

--- Ecken, Ränder, Text-Rand (virtuelle Pixel; aus Theme.corner / Theme.strokeWidth / Theme.textStroke).
Settings.style = {
	corner = { s = 8, m = 12, l = 18, xl = 24 },
	stroke = { thin = 2, button = 3, window = 4, card = 3, bar = 3 },
	--- Text-Rand (UIStroke "Contextual"): Dicke = clamp(Schriftgrösse × factor, min, max); unter minSize kein Rand.
	textStroke = { minSize = 15, factor = 0.09, min = 1.5, max = 3.5 },
	--- Dickerer Rand für sehr grosse Schrift (Banner, Countdown, SIEG!, Schadenszahlen).
	bigTextStroke = 4.5,
	--- Kreise und Rundknöpfe: Rand-Dicke.
	circleStroke = 4,
	--- Ober-Rand der HUD unter der Roblox-Leiste (zusätzlich zu GuiService:GetGuiInset()).
	topMargin = 6,
	--- Hover/Drücken-Federung der Knöpfe (Theme.anim).
	hoverScale = 1.06,
	pressScale = 0.93,
	popSeconds = 0.28,
	popFrom = 0.6,
}

--- Icons (Emoji; aus Theme.emoji / Config.UiIcons, falls vorhanden).
Settings.icons = {
	luck = "🍀",
	currency = "🦴",
	coins = "💰", -- Münzen-Wirtschaft 08.12.2026 (UiIcons.emoji.coins)
	xp = "⭐",
	season = "🎟️",
	trophy = "🏆",
	timer = "⏱️",
	battle = "🥊",
	streak = "🔥",
	block = "🛡️",
	super = "⚡",
	special = "✨",
	forfeit = "🏳️",
	perfect = "🎯",
	good = "👍",
	missed = "❌",
	damage = "💥",
	ko = "💀",
	check = "✔",
	friend = "🤝",
	raid = "🦖",
	team = "⚔️",
	victory = "🎉",
	trainer = "🧢", -- Eier statt Packs 09.12.2026: Reiter "Trainer"
}

---------------------------------------------------------------------------
-- Reiter "Trainer" (Eier statt Packs 09.12.2026), OFFEN
---------------------------------------------------------------------------
Settings.trainer = {
	--- Höhe einer Kampf-Zeile (Pixel) und Anteil des Knopfs rechts.
	-- STUDIO-TEST: Team-Vorschau (3 Namen mit Level) auf dem Handy lesbar, Liste scrollt sauber?
	rowHeight = 84,
	buttonWidth = 0.3,
	--- So lange (Sekunden) nach "Kämpfen" keinen zweiten Start senden (der Server prüft selbst).
	startDebounceSeconds = 2,
}

---------------------------------------------------------------------------
-- Steuerung (PC/Konsole zusätzlich zum Antippen; Handy: nur Antippen)
---------------------------------------------------------------------------
Settings.keys = {
	--- Tippt den nächsten sichtbaren Kreis an (gleiches Timing wie ein Klick).
	tap = { Enum.KeyCode.Space, Enum.KeyCode.F, Enum.KeyCode.ButtonA },
	block = { Enum.KeyCode.Q, Enum.KeyCode.ButtonR1, Enum.KeyCode.ButtonL1 },
	super = { Enum.KeyCode.R, Enum.KeyCode.ButtonY },
}
--- Tasten-Hinweise auf den Knöpfen (nur mit Tastatur sichtbar).
Settings.keyHints = {
	tap = "Leertaste",
	block = "Q",
	super = "R",
}
--- Priorität der Tastenbelegung (über der Spielfigur-Steuerung).
Settings.actionPriority = 3000
--- Während des Kampfes läuft die Spielfigur in der Lobby nicht mit (PlayerModule-Controls aus).
Settings.disableCharacterControls = true

---------------------------------------------------------------------------
-- Arena (3D, nur auf dem Client, weit weg von der Lobby)
---------------------------------------------------------------------------
Settings.arena = {
	--- STUDIO-TEST: Ort der Arena. Muss frei sein (nicht in der Lobby, nicht unter FallenPartsDestroyHeight).
	origin = Vector3.new(0, 900, 9000),
	--- 13.12.2026: private Arena (Trainer, Bosse, Raids, Bot-Kämpfe, weitere Spieler-Kämpfe) = lokale Kopie der
	--- Hauptarena, um diesen Abstand verschoben (PrivateArena.luau). Weit östlich: frei von Map, Park und altem Ort.
	privateOffset = Vector3.new(20000, 0, 0),
	platformSize = Vector3.new(200, 4, 110),
	--- Abstand zwischen den beiden Dinos (Schnauze zu Schnauze).
	gap = 7,
	--- Abstand der Spieler-Reihen im Boss-Raid (Tiefe).
	laneSpacing = 13,
	--- Grössen der Modelle in der Arena (DinoBuilder.scaleFor, begrenzt).
	scaleMin = 0.9,
	scaleMax = 8, -- 12.12.2026 (Wunsch des Nutzers): riesige Dinos in der Arena, vorher 2,1
	bossScaleMax = 8, -- vorher 3,6
	--- Grössenschild über dem Kopf (Name, Seltenheit, Variante, Level; DinoBuilder-Option nameplate).
	--- false = aus. STUDIO-TEST: verdeckt es die Kampf-HUD oder die Kombo-Kreise?
	-- P2-UI Kampf 09.12.2026: aus. Name, Level und HP stehen jetzt als HUD-Schild über dem Dino (Hud.luau).
	nameplate = false,
	--- Detailstufe der Modelle (DinoBuilder: "full" oder "low"). Handy: "low" (schwache Geräte).
	detail = "full",
	detailMobile = "low",
	--- Kamera. STUDIO-TEST: Blickwinkel und Abstand.
	--- P2-UI Kampf 09.12.2026: schräg von hinten oben über der eigenen Seite. Die eigene Seite steht bei -X, der
	--- Gegner bei +X. cameraYawDeg dreht die Kamera um die Hochachse zur Seite (0 = genau hinter dem eigenen Dino),
	--- damit der eigene Dino vorne links gross und der Gegner hinten rechts steht.
	cameraFov = 42,
	cameraPitchDeg = 20,
	cameraYawDeg = 38,
	--- Blickpunkt um diesen Anteil des Dino-Abstands zum Gegner hin verschoben (eigener Dino weiter links unten).
	cameraFocusShift = 0.12,
	--- 19.12.2026 (Wunsch des Nutzers: "man ist manchmal weit weg von den Dinos"): näher dran. Rand 1.18 -> 1.1, lange
	--- Dinos zählen ab cameraBigLength Studs nur noch mit cameraBigKeep (vorher 34 / 0.45), und die Avatare dürfen den
	--- Abstand höchstens um cameraAvatarExtra vergrössern (vorher ohne Grenze).
	cameraMargin = 1.1,
	--- 19.12.2026 (später, "Dino ist gross, sieht man Kampf nicht, weil man zu weit herausgezoomt ist"): nur noch die
	--- vorderen 18 Studs zählen voll (vorher 26 / 0.35), und bei langen Dinos dreht die Kamera zur Seite: ab
	--- cameraSideFrom Studs Länge langsam von cameraYawDeg bis cameraSideYawDeg (bei cameraSideFull Studs).
	cameraBigLength = 18,
	cameraBigKeep = 0.15,
	cameraSideFrom = 20,
	cameraSideFull = 55,
	cameraSideYawDeg = 66,
	cameraAvatarExtra = 1.05,
	cameraMinDistance = 22,
	cameraMaxDistance = 260,
	--- Blickpunkt über dem Boden (Anteil der grössten Modellhöhe). Höher = Dinos tiefer im Bild (Platz für die HUD oben).
	cameraFocusHeight = 0.5,
	--- Bildanteil oben und unten, den die Kampf-HUD belegt (Karten, Zeit, Fähigkeits-Leiste). Die Dinos werden in den
	--- Streifen dazwischen gerahmt. Handy (Bildhöhe unter cameraCompactHeight Pixel): mehr Platz oben (Roblox-Leiste).
	cameraTopReserve = 0.16,
	cameraBottomReserve = 0.14,
	cameraTopReserveCompact = 0.3,
	cameraBottomReserveCompact = 0.18,
	cameraCompactHeight = 520,
	cameraSmoothing = 5,
	--- 13.12.2026: Kamera bleibt in der Arena (Arena:_fitCamera). Verdeckt eine Mauer die Sicht, wird die Kamera in
	--- Schritten von cameraPitchStepDeg steiler (höchstens cameraMaxPitchDeg); reicht das nicht, rückt sie bis
	--- cameraWallPadding Studs vor das Hindernis und öffnet den Sichtwinkel (höchstens cameraMaxFov).
	cameraMaxPitchDeg = 62,
	cameraPitchStepDeg = 6,
	cameraWallPadding = 3,
	cameraMaxFov = 90,
	--- Zoom bei Spezial/Super: Sichtwinkel kurz enger und Blick zum Angreifer (Arena:zoom).
	zoomFovSpecial = 34,
	zoomFovSuper = 28,
	zoomSeconds = 0.9,
	zoomPull = 0.35,
	--- Kamera-Wackeln (Studs) bei Treffern, Spezial und Super.
	shakeHit = 0.12,
	shakeSpecial = 0.35,
	shakeSuper = 0.9,
	shakeSeconds = 0.35,
	--- Avatare hinter den Dinos (eigener Roblox-Avatar, Gegner-Avatar, Bots und Trainer als Klötzchen-Figur).
	--- Versatz zum Dino: back = nach hinten (weg vom Gegner, in Dino-Längen), side = zur Seite (Studs).
	avatars = true,
	avatarBack = 0.55,
	avatarSide = 6,
	avatarHeight = 5.2,
	--- Regenbogen-Variante: Farbwechsel so oft pro Sekunde (DinoBuilder.setHueShift).
	rainbowHz = 10,
	rainbowSpeed = 0.2,
	--- Nach dem K.O. bleibt das Modell so lange liegen, dann versinkt es.
	koLingerSeconds = 0.9,
	--- Aussehen je Arena-Typ (Balance.Battle.arenaTypes).
	styles = {
		Land = {
			displayName = "Land-Arena",
			ground = Color3.fromRGB(104, 168, 72),
			groundMaterial = Enum.Material.Grass,
			side = Color3.fromRGB(120, 86, 56),
			rock = Color3.fromRGB(128, 128, 136),
			plantTrunk = Color3.fromRGB(106, 74, 46),
			plant = Color3.fromRGB(64, 140, 60),
		},
		Wasser = {
			displayName = "Wasser-Arena",
			ground = Color3.fromRGB(226, 206, 150),
			groundMaterial = Enum.Material.Sand,
			side = Color3.fromRGB(190, 168, 116),
			rock = Color3.fromRGB(110, 118, 128),
			plantTrunk = Color3.fromRGB(150, 110, 70),
			plant = Color3.fromRGB(70, 170, 90),
			water = Color3.fromRGB(40, 130, 200),
		},
		Luft = {
			displayName = "Luft-Arena",
			ground = Color3.fromRGB(196, 200, 214),
			groundMaterial = Enum.Material.Slate,
			side = Color3.fromRGB(150, 154, 170),
			rock = Color3.fromRGB(170, 174, 190),
			plantTrunk = Color3.fromRGB(150, 150, 160),
			plant = Color3.fromRGB(150, 210, 230),
			cloud = Color3.fromRGB(250, 252, 255),
		},
	},
}

---------------------------------------------------------------------------
-- Kombo-Kreise (Anzeige; Zeiten und Fenster kommen vom Server)
---------------------------------------------------------------------------
Settings.combo = {
	--- Der Annäherungs-Ring startet so gross (× Kreis) und ist im idealen Moment genau so gross wie der Kreis.
	approachRingScale = 2.7,
	ringThickness = 6,
	--- Sicherheitsabstand nach dem Erscheinen: so früh nimmt der Client keinen Tipp an
	--- (ein Tipp vor dem Erscheinen zählt beim Server als unmöglich).
	minTapAfterAppearSeconds = 0.03,
	popSeconds = 0.2,
	ratingShowSeconds = 0.75,
	--- So lange bleibt die Kreis-Ebene nach dem Einschlag noch sichtbar (für die letzten Bewertungen).
	lingerAfterImpactSeconds = 0.8,
	--- Hinweis "Tippe die Kreise …" bei den ersten N Mustern pro Sitzung.
	hintPatterns = 3,
	--[[
		Bonbon-Look der Kreise (10.12.2026, wie UIStyle Theme.candy): dunkle Lippe unten (lipFactor × Farbe,
		lipShare × Radius hoch), Schatten darunter, Glanz oben, Annäherungs-Ring mit dunkler Kontur.
	]]
	candy = { lipShare = 0.14, lipFactor = 0.55, shadowOffset = 4, shadowTransparency = 0.6, glossTransparency = 0.6, ringOutline = 4 },
	--[[
		VFX der Kreise (10.12.2026, Auftrag des Nutzers). Flipbooks aus VFX/ (Nutzer-Paket, siehe docs/VFX.md),
		zugeschnitten zu Sprite-Sheets (frame × frame Pixel je Bild, cols Bilder je Zeile, fps), scale = Grösse
		× Kreis-Durchmesser.
		  appear   map-ping (goldener Ring mit Raute) beim Erscheinen eines Kreises
		  tap      anime-impact-frame-green (Speedlines + grüner Treffer-Stern) sofort beim Tippen
		  perfect  awakening-burst, auf Gold umgefärbt (Energie sammelt sich, Sternexplosion) bei "Perfekt"
	]]
	fx = {
		appear = { image = "rbxassetid://115965786201863", frame = 160, cols = 6, frames = 20, fps = 32, scale = 2.2 },
		tap = { image = "rbxassetid://78183457011047", frame = 256, cols = 4, frames = 7, fps = 24, scale = 2.4 },
		-- 11.12.2026: kleiner, ruhiger Funkel-Stern mit Ringen (perfect-hit, ohne Schrift, bernstein-gold) statt der
		-- grossen Gold-Explosion (Nutzer: zu gross, störend)
		perfect = { image = "rbxassetid://104767998070391", frame = 128, cols = 4, frames = 8, fps = 24, scale = 1.6 },
	},
}

---------------------------------------------------------------------------
-- Block
---------------------------------------------------------------------------
Settings.block = {
	--- Grösse des Block-Knopfs (Anteil der Bildschirmhöhe), begrenzt auf minPx..maxPx (Daumen: mind. 64).
	buttonScale = 0.22,
	buttonMinPx = 84,
	buttonMaxPx = 168,
	--- Der Zeit-Ring startet so gross (× Knopf) und schliesst sich genau beim Einschlag.
	ringScale = 2.1,
	--- Roter Bildschirmrand während der Vorwarnung.
	edgeThickness = 26,
	resultSeconds = 1.1,
	--- 11.12.2026 (Wunsch des Nutzers): Block-Bubble in der Mitte (Stil der Kombo-Kreise). Grösse = Anteil der
	--- Bildschirmhöhe (begrenzt), Lage (Anteil), Ring startet so gross (× Bubble) und schliesst sich beim Einschlag,
	--- Ringdicke, Lippe unten (Pixel), Einblenden / Ausblenden (Sekunden).
	--- 11.12.2026 (Nutzer: nicht unter/zwischen den Angriffs-Kreisen): Lage rechts neben dem Kombo-Bereich
	--- (kampf.comboArea endet bei x 0.78 PC / 0.76 Handy), etwas unter der Mitte (Daumen). Vorher Mitte (0.5, 0.45).
	--- Der alte BLOCK-Knopf unten rechts ist entfernt; der Ergebnis-Text steht unter der Bubble.
	bubble = {
		scale = 0.2,
		minPx = 96,
		maxPx = 170,
		x = 0.9,
		y = 0.58,
		ringScale = 2.2,
		ringThickness = 6,
		lip = 7,
		popIn = 0.22,
		popOut = 0.18,
		lipFactor = 0.55,
		glossTransparency = 0.6,
	},
}

Settings.superButtonScale = 0.19
--- Grenzen des Super-Knopfs in Pixeln (Daumen: mind. 64).
Settings.superButtonMinPx = 74
Settings.superButtonMaxPx = 148

---------------------------------------------------------------------------
-- HUD
---------------------------------------------------------------------------
Settings.hud = {
	damageNumberSeconds = 0.95,
	damageNumberRise = 70,
	bannerSeconds = 1.3,
	feedLines = 4,
	feedSeconds = 7,
	--- Statusanzeigen pro Dino höchstens so viele.
	maxStatusChips = 4,
}

---------------------------------------------------------------------------
-- Ende und Ergebnis
---------------------------------------------------------------------------
Settings.result = {
	--- Zeit für Siegesanimation / K.O., bevor das Ergebnis erscheint.
	victorySequenceSeconds = 3.4,
	defeatSequenceSeconds = 2.4,
}

---------------------------------------------------------------------------
-- Anbindung an das Matchmaking (Agent 24, MatchmakingService: Remotes Matchmaking.Join(mode) /
-- Leave() / GetStatus(), Ereignis Matchmaking.Status). Die UI sucht diese Namen im Remote-Ordner
-- "Matchmaking" (ohne zu warten). Fehlt alles oder antwortet der Dienst mit einem der fallbackCodes,
-- nimmt sie die bestehenden Battle-Remotes (JoinQueue/JoinRaid). Die ersten Namen der Listen sind die
-- von Agent 24; die weiteren nur Ausweich-Namen.
---------------------------------------------------------------------------
Settings.matchmaking = {
	system = "Matchmaking",
	--- RemoteFunction: Join(mode) -> { ok, code?, message?, mode?, since? }
	joinNames = { "Join", "JoinQueue" },
	--- RemoteFunction: Leave() -> { ok, code?, message? }
	leaveNames = { "Leave", "LeaveQueue" },
	--- RemoteFunction: GetStatus() -> { ok, searching, mode?, since?, modes }
	statusNames = { "GetStatus" },
	--- RemoteEvent (Server -> Client): Zustand der Suche { searching, mode?, since?, code?, message?, battleId? }
	stateNames = { "Status", "State" },
	--- Welche Modi über das Matchmaking laufen (sonst immer über Battle). Das Matchmaking führt nur das
	--- gewertete 1v1; Freundeskampf (Herausforderung) und Boss-Raid (Warteraum) führt BattleService.
	useFor = { Ranked1v1 = true, BossRaid = false, Friendly = false } :: { [string]: boolean },
	--- Modus-Namen, die an Join(mode) gehen (Config.Matchmaking.queue).
	modeNames = { Ranked1v1 = "Ranked", BossRaid = "Raid", Friendly = "Friend" } :: { [string]: string },
	--- Antwort-Codes, bei denen die UI auf die Battle-Remotes ausweicht.
	fallbackCodes = { "modeUnknown", "friendlyViaInvite", "raidViaLobby", "invalidArgument", "internalError" },
	--- Status-Codes, deren Nachricht grün erscheint (sonst gelb; "queueLeft" grau).
	goodCodes = { "queueJoined", "matchFound", "battleStarted" },
}

---------------------------------------------------------------------------
-- Texte (Deutsch)
---------------------------------------------------------------------------
Settings.texts = {
	lobbyTitle = "Battle",
	-- Eier statt Packs 09.12.2026: Reiter "Trainer"
	trainerTab = "Trainer",
	trainerFight = "Fight",
	trainerDone = "Besiegt",
	trainerLocked = "Locked",
	trainerReward = "Win:",
	trainerInfo = "opens new eggs",
	trainerBossInfo = "opens the next era",
	trainerTeamUnknown = "Team still unknown",
	trainerStarting = "Starting trainer battle …",
	trainerAgain = "Weiter",
	close = "Close",
	yourTeam = "Your Team",
	teamEmpty = "Leer",
	teamChange = "Change team",
	teamAuto = "Pick best 3",
	teamReady = "Your team is ready.",
	teamUnknownDino = "Dino",
	teamSelectHint = "Choose your team in the menu (team selection).",
	level = "Lv. %d",
	searchStart = "Find opponent",
	searchCancel = "Cancel search",
	searching = "Looking for an opponent … %s",
	rankedInfo = "Opponents of similar strength. Wins bring 💰 coins, 🦴 fossils, ⭐ XP and 🔁 rebirth points.",
	friendInfo = "Challenge a player on this server. No reward.",
	friendNoPlayers = "Nobody else is on the server right now.",
	friendChallenge = "Challenge",
	friendWaiting = "Waiting for %s … %s",
	friendCancel = "Withdraw",
	raidInfo = "%d to %d players against a giant boss.",
	raidBosses = "Possible bosses: %s",
	raidJoin = "Join raid",
	raidLeave = "Leave waiting room",
	raidWaitingFor = "Waiting for players (%d/%d, at least %d)",
	raidStartsIn = "Starting in %s (%d/%d players)",
	raidWaiting = "In the waiting room … %s",
	victoryTitle = "Victory animation",
	victorySaved = "Victory animation saved.",
	inviteTitle = "Friendly battle",
	inviteText = "%s challenges you! (%s)",
	inviteAccept = "Accept",
	inviteDecline = "Decline",
	notAvailable = "This is not available right now.",
	-- Kampf
	you = "You",
	arenaFallback = "Arena",
	special = "Spezial",
	super = "Super",
	superReady = "SUPER READY!",
	block = "BLOCK",
	forfeit = "Aufgeben",
	forfeitTitle = "Give up?",
	forfeitQuestion = "You lose the battle. No reward.",
	yes = "Yes",
	no = "Nein",
	countdownGo = "Los!",
	nextUp = "Up next: %s",
	nextIn = "Up next: %s (%.1f s)",
	noDinoLeft = "No dinos left",
	ko = "K.O.",
	koFeed = "%s (%s) is knocked out!",
	leftFeed = "%s left the battle.",
	enrage = "RASEREI!",
	enrageSub = "All damage is rising.",
	comboHint = "Tap 1, 2, 3 … when the ring touches the circle!",
	comboResult = "Kombo %d %%",
	superBanner = "SUPER!",
	blockWarning = "BLOCKEN!",
	blockOk = "Blocked! −%d%%",
	blockPerfect = "PERFECT BLOCK!",
	blockTooEarly = "Too early!",
	blockTooLate = "Too late!",
	blockWhiff = "No attack – locked for a moment",
	blockLocked = "Locked",
	crit = "KRIT!",
	dodged = "Ausgewichen",
	blockedTag = "Geblockt",
	shieldTag = "Shield",
	timeLimit = "Zeit",
	-- Ergebnis
	victory = "VICTORY!",
	defeat = "NIEDERLAGE",
	aborted = "ABGEBROCHEN",
	resultTitleWin = "Gewonnen!",
	resultTitleLoss = "Verloren",
	resultTitleAborted = "Battle cancelled",
	rewardsTitle = "Rewards",
	rewardCurrency = "+%s %s",
	rewardXp = "+%s XP per dino",
	rewardSeasonXp = "+%s season pass XP",
	rewardLuck = "Counts toward your rebirth",
	rewardStreak = "Siegesserie: %d",
	rewardNone = "No reward",
	rewardNoneFriendly = "Friendly battle: no reward",
	-- Ergebnis-Kacheln (kurz: Icon + grosse Zahl + ein Wort)
	rewardPlus = "+%s",
	rewardCurrencyShort = "Fossils",
	rewardCoinsShort = "Coins", -- Münzen-Wirtschaft 08.12.2026
	rewardXpShort = "XP / Dino",
	rewardSeasonShort = "Pass-XP",
	rewardLuckShort = "Rebirth points", -- Feste Chancen 10.12.2026: Siege geben kein Glück mehr, nur Rebirth-Punkte
	rewardStreakShort = "Streak %d",
	statsTitle = "Your battle stats",
	statPerfect = "Perfect",
	statGood = "Good",
	statMissed = "Missed",
	statBlocks = "Geblockt",
	statDamage = "Damage",
	statDuration = "Dauer",
	again = "Nochmal",
	toLobby = "Battle Lobby",
	reasonKO = "All dinos knocked out",
	reasonForfeit = "Aufgegeben / verlassen",
	reasonTimeout = "Time limit reached",
	reasonAborted = "Abgebrochen",
}

--- Kurznamen der Zustände (Events.Status) und ob sie gut (true) oder schlecht (false) sind.
Settings.statusNames = {
	[1] = { text = "Stunned", good = false },
	[2] = { text = "Slowed", good = false },
	[3] = { text = "Attack −", good = false },
	[4] = { text = "Defense −", good = false },
	[5] = { text = "Bleeding", good = false },
	[6] = { text = "Shield", good = true },
	[7] = { text = "Attack +", good = true },
	[8] = { text = "Defense +", good = true },
	[9] = { text = "Speed +", good = true },
	[10] = { text = "Rage", good = true },
	[11] = { text = "Levels ×%d", good = true },
	[12] = { text = "Team-Bonus", good = true },
} :: { [number]: { text: string, good: boolean } }

--- Anzeigenamen der Blutungs-Arten (Status Bleed, value 1/2/3).
Settings.bleedNames = { [1] = "Bleeding", [2] = "Gift", [3] = "Brand" } :: { [number]: string }

---------------------------------------------------------------------------
-- Gemeinsames Aussehen übernehmen (src/client/UI/Theme.luau, Agent 28; UI-Stil-Runde 08.12.2026)
-- Wie DrawUIController/Settings.luau: Theme wird mit pcall geladen. Fehlt es oder wirft es, gelten die
-- Ersatz-Werte oben. Kampf-eigene Farben (HP, Schaden, Block, Ladung, Super, Bewertungen) bleiben.
---------------------------------------------------------------------------
Settings.useThemeColors = true

--- eigener Schlüssel -> Schlüssel in Theme.colors
local THEME_MAP: { [string]: string } = {
	overlay = "overlay",
	window = "window",
	windowDark = "windowDark",
	header = "header",
	headerDark = "headerDark",
	panel = "panel",
	panelLight = "panelLight",
	panelDark = "panelDark",
	stroke = "stroke",
	outline = "outline",
	text = "text",
	textDim = "textDim",
	textDark = "textDark",
	accent = "accent",
	accentDark = "accentDark",
	disabled = "disabled",
	disabledText = "disabledText",
	good = "success",
	bad = "danger",
	warn = "warning",
	button = "info",
	buttonGood = "success",
	buttonBad = "danger",
	buttonNeutral = "secondary",
	tabActive = "accent",
	currency = "currency",
	luck = "luck",
	purple = "purple",
	pink = "pink",
}

--- eigener Schlüssel -> Schlüssel in Theme.font
local FONT_MAP: { [string]: string } = {
	title = "title",
	body = "bold",
	number = "number",
}

--- eigener Icon-Schlüssel -> Name in Config.UiIcons (Theme.emoji)
local ICON_MAP: { [string]: string } = {
	luck = "luck",
	currency = "currency",
	coins = "coins",
	xp = "star",
	season = "season",
	trophy = "trophy",
	timer = "timer",
	battle = "battle",
	super = "boost",
	check = "check",
	friend = "trade",
	team = "team",
}

--- Das geladene Theme (oder nil). Util.luau liest es von hier, damit es nur einmal geladen wird.
Settings.Theme = nil :: any

local function adoptTheme()
	local controllers = script.Parent and script.Parent.Parent
	local client = controllers and controllers.Parent
	local uiFolder = client and client:FindFirstChild("UI")
	local themeModule = uiFolder and uiFolder:FindFirstChild("Theme")
	if themeModule == nil or not themeModule:IsA("ModuleScript") then
		return
	end
	local ok, theme = pcall(require, themeModule :: ModuleScript)
	if not ok or type(theme) ~= "table" or type((theme :: any).colors) ~= "table" then
		return
	end
	local t: any = theme
	Settings.Theme = t
	local colors = t.colors
	for own, theirs in THEME_MAP do
		local value = colors[theirs]
		if typeof(value) == "Color3" then
			(Settings.colors :: any)[own] = value
		end
	end
	if type(t.font) == "table" then
		for own, theirs in FONT_MAP do
			local value = t.font[theirs]
			if typeof(value) == "EnumItem" then
				(Settings.fonts :: any)[own] = value
			end
		end
	end
	if type(t.corner) == "table" then
		for key in Settings.style.corner do
			local value = t.corner[key]
			if type(value) == "number" then
				(Settings.style.corner :: any)[key] = value
			end
		end
	end
	if type(t.strokeWidth) == "table" then
		for key in Settings.style.stroke do
			local value = t.strokeWidth[key]
			if type(value) == "number" then
				(Settings.style.stroke :: any)[key] = value
			end
		end
	end
	if type(t.textStroke) == "table" then
		for key in Settings.style.textStroke do
			local value = t.textStroke[key]
			if type(value) == "number" then
				(Settings.style.textStroke :: any)[key] = value
			end
		end
	end
	if type(t.anim) == "table" then
		local anim = t.anim
		if type(anim.hoverScale) == "number" then
			Settings.style.hoverScale = anim.hoverScale
		end
		if type(anim.pressScale) == "number" then
			Settings.style.pressScale = anim.pressScale
		end
		if type(anim.pop) == "number" then
			Settings.style.popSeconds = anim.pop
		end
		if type(anim.popFrom) == "number" then
			Settings.style.popFrom = anim.popFrom
		end
	end
	if type(t.emoji) == "function" then
		for own, theirs in ICON_MAP do
			local okEmoji, value = pcall(t.emoji, theirs)
			if okEmoji and type(value) == "string" and value ~= "" then
				(Settings.icons :: any)[own] = value
			end
		end
	end
end

if Settings.useThemeColors then
	adoptTheme()
end

---------------------------------------------------------------------------
-- P2-UI Kampf 09.12.2026: neuer Kampf-Ablauf im Stil "Sonniges Urzeittal" (UIStyle/Kit, Theme)
-- Masse in virtuellen Pixeln (Kit-UIScale: PC 760 hoch, Handy 360 hoch), "Compact" = Handy quer.
-- tools/uiview/neu/screens_kampf.py liest diese Tabelle (eine Angabe pro Zeile, nur Zahlen, Texte,
-- Color3.fromHex und einzeilige Listen) und baut die Bildschirme gleich nach.
---------------------------------------------------------------------------
Settings.kampf = {
	--- Fenster "Kampf" (Kit.panel, Familie progress = rot)
	lobby = {
		width = 780, -- 11.12.2026: gleich gross wie der Shop (Wunsch des Nutzers)
		height = 500,
		--- 15.12.2026 (Wunsch des Nutzers, Handy): Fenster so breit wie möglich und enger am Rand (mehr Platz)
		widthCompact = 900,
		marginCompact = 4,
		tabWidth = 158,
		tabWidthCompact = 144,
		tabHeight = 46,
		tabHeightCompact = 46, -- 15.12.2026: vorher 40
		teamCardWidth = 118,
		teamCardHeight = 146,
		teamCardWidthCompact = 92, -- 15.12.2026: vorher 78 × 98 (Dino-Bilder grösser)
		teamCardHeightCompact = 116,
		gridCardWidth = 104,
		gridCardHeight = 128,
		gridCardWidthCompact = 100, -- 15.12.2026: vorher 88 × 108
		gridCardHeightCompact = 124,
		gap = 10,
		gapCompact = 6,
		headingSize = 18,
		headingSizeCompact = 14,
		messageHeight = 22,
		trainerRowHeight = 54,
		trainerRowHeightCompact = 36,
		ageChipHeight = 38,
		ageChipHeightCompact = 30,
		fightButtonWidth = 150,
		fightButtonWidthCompact = 100,
		autoButtonWidth = 170,
		autoButtonWidthCompact = 150,
		footerButtonWidth = 300,
		--- Fuss-Knopf wächst mit dem Text ("KÄMPFEN: <Trainer-Name>"): Breite = Zeichen × footerCharWidth + 56
		footerButtonMaxWidth = 460,
		footerCharWidth = 13,
	},
	--- Ladebildschirm "Suche Gegner"
	search = {
		width = 680,
		height = 370,
		widthCompact = 560,
		heightCompact = 270,
		--- 22.12.2026 (Wunsch des Nutzers): links eine eckige Standard-Figur
		stageWidth = 270,
		stageWidthCompact = 200,
		tipSeconds = 5,
		cancelWidth = 220,
	},
	--- VS-Bildschirm vor dem Kampf (Countdown 3-2-1 aus Started.startAt)
	vs = {
		holdAfterStart = 0.6,
		ally = Color3.fromHex("#1E7BFF"),
		allyDark = Color3.fromHex("#0E3A8C"),
		enemy = Color3.fromHex("#E0123C"),
		enemyDark = Color3.fromHex("#6E0A22"),
		boss = Color3.fromHex("#7B2FF7"),
		bossDark = Color3.fromHex("#2C0A5C"),
	},
	--- Kampf-HUD
	hud = {
		margin = 10,
		chipHeight = 52,
		chipHeightCompact = 42,
		chipWidth = 230,
		chipWidthCompact = 170,
		reserveSize = 78,
		reserveSizeCompact = 56,
		enemyReserveSize = 50,
		enemyReserveSizeCompact = 40,
		timerWidth = 128,
		timerHeight = 46,
		timerHeightCompact = 38,
		barWidth = 540,
		barWidthCompact = 430,
		barHeight = 80,
		barHeightCompact = 64,
		superSize = 116,
		superSizeCompact = 88,
		blockSize = 104,
		blockSizeCompact = 80,
		plateWidth = 200,
		plateHeight = 58,
		plateHpHeight = 18,
		feedLines = 3,
		ally = Color3.fromHex("#4FC3FF"),
		enemy = Color3.fromHex("#FF5C7A"),
		hpHigh = Color3.fromHex("#5BE05B"),
		hpMid = Color3.fromHex("#FFC531"),
		hpLow = Color3.fromHex("#FF4D6D"),
		charge = Color3.fromHex("#4FC3FF"),
		chargeFull = Color3.fromHex("#7CF2FF"),
		super = Color3.fromHex("#FF8A00"),
		superFull = Color3.fromHex("#FFE14D"),
		block = Color3.fromHex("#FF4D6D"),
		blockWindow = Color3.fromHex("#5BE05B"),
		blockPerfect = Color3.fromHex("#FFD23F"),
		ko = Color3.fromHex("#5A5F78"),
	},
	--- Bewertungs-Blasen der Kombo-Kreise
	bubble = {
		perfect = Color3.fromHex("#FFD23F"),
		good = Color3.fromHex("#5BE05B"),
		missed = Color3.fromHex("#8A90B0"),
		width = 150,
		height = 44,
		textSize = 24,
	},
	--- Bereich der Kombo-Kreise (Bildschirm-Anteile x0, y0, x1, y1). Die Kreis-Lage aus Config.Battle.combo
	--- (areaMin..areaMax) wird hierauf abgebildet: frei von HUD-Ecken, Fähigkeits-Leiste und Block-Knopf.
	--- Nur Anzeige: der Server prüft beim Tippen nur die Zeit, nicht die Lage.
	--- Handy: unter der Zeit- und K.O.-Anzeige oben (Roblox-Leiste 58 px) und über der Fähigkeits-Leiste.
	--- titleGap/hintGap: Abstand von Überschrift und Hinweis unter dem Bereich (Bildschirm-Anteil).
	comboArea = {
		pc = { 0.22, 0.27, 0.78, 0.68 },
		touch = { 0.24, 0.4, 0.76, 0.66 },
		titleGap = 0.09,
		hintGap = 0.145,
		titleGapTouch = 0.07,
		hintGapTouch = 0.115,
	},
	--- Ergebnis-Fenster
	results = {
		width = 680, -- 16.12.2026 (Wunsch des Nutzers): vorher 640 x 410 (Kacheln), jetzt Münz-Stapel + Zeilen
		height = 440,
		tileWidth = 112,
		tileHeight = 118,
		tileWidthCompact = 92,
		tileHeightCompact = 88,
		-- 16.12.2026 (Wunsch des Nutzers): gestapelte Belohnungen
		heroShare = 0.36, -- Anteil der Breite für den Münz-Stapel links
		gap = 10,
		gapCompact = 6,
		minRows = 3, -- Zeilenhöhe = Inhalt / max(Zeilen, minRows)
		coinNumber = 54, -- grösste Schrift der Münz-Zahl
		coinNumberCompact = 34,
		rowValue = 30,
		rowValueCompact = 20,
		rowLabel = 19,
		rowLabelCompact = 13,
		countSeconds = 1.3, -- Münzen zählen hoch
		rowCountSeconds = 0.7,
		rowDelay = 0.18, -- Zeilen erscheinen nacheinander
		-- Banner SIEG!/NIEDERLAGE über dem Fenster (16.12.2026, Wunsch des Nutzers)
		bannerWidth = 340,
		bannerWidthCompact = 220,
		bannerHeight = 66,
		bannerHeightCompact = 42,
		bannerGap = 12, -- Abstand Banner-Unterkante zur Tafel-Oberkante
		bannerText = 44,
		bannerTextCompact = 28,
	},
	--- Klötzchen-Figur für Bots und Trainer (Outfit aus dem Namen, immer gleich)
	avatar = {
		skin = { Color3.fromHex("#F5CBA7"), Color3.fromHex("#E0A878"), Color3.fromHex("#C68642"), Color3.fromHex("#8D5524"), Color3.fromHex("#FFDBAC") },
		shirts = { Color3.fromHex("#E0123C"), Color3.fromHex("#1E7BFF"), Color3.fromHex("#2FB52F"), Color3.fromHex("#FF8A00"), Color3.fromHex("#7B2FF7"), Color3.fromHex("#14B8A6"), Color3.fromHex("#FFC531") },
		pants = { Color3.fromHex("#2A2F5B"), Color3.fromHex("#3B2F2F"), Color3.fromHex("#4A5568"), Color3.fromHex("#1F4E79"), Color3.fromHex("#5C4033") },
		eyes = Color3.fromHex("#14141F"),
		crown = Color3.fromHex("#FFD23F"),
	},
	texts = {
		title = "BATTLE",
		tabTrainer = "Trainer",
		tabRanked = "Ranked",
		tabFriendly = "Friends",
		-- 22.12.2026 (Wunsch des Nutzers): kurze Zeile auf den grossen Modus-Karten
		cardTrainer = "%d/%d defeated",
		cardTrainerDone = "All defeated",
		cardRanked = "%s · %s pts",
		cardFriendsNone = "Play together",
		cardFriendsOne = "1 player here",
		cardFriends = "%d players here",
		team = "YOUR TEAM",
		teamHint = "Tap a slot, then a dino.",
		teamEmpty = "Leer",
		teamAuto = "Pick best",
		teamPower = "Power %s",
		yourDinos = "YOUR DINOS",
		noDinos = "No dinos yet. Open an egg first!",
		searchButton = "FIND OPPONENT",
		searchTitle = "SEARCHING",
		searchTime = "Searching: %s",
		searchBot = "Bot opponent in %s",
		searchBotSoon = "A bot opponent is coming soon …",
		searchCancel = "CANCEL",
		tipLabel = "TIP",
		trainerStep = "Trainer %d",
		boss = "BOSS",
		trainerFight = "FIGHT",
		trainerReplay = "AGAIN", -- 13.12.2026: besiegten Kampf wiederholen
		trainerFooter = "FIGHT: %s",
		trainerAllDone = "All defeated",
		trainerProgress = "%d/4 defeated",
		trainerLockedAge = "Era locked",
		friendChallenge = "Challenge",
		friendCancel = "WITHDRAW",
		raidJoin = "JOIN RAID",
		raidLeave = "LEAVE WAITING ROOM",
		vs = "VS",
		vsRanked = "RANGKAMPF",
		vsFriendly = "FRIENDLY BATTLE",
		vsRaid = "BOSS RAID",
		vsTrainer = "TRAINER BATTLE",
		vsBoss = "BOSS-KAMPF",
		vsArena = "Arena: %s",
		vsReady = "Get ready!",
		vsGo = "LOS!",
		trainerSub = "Trainer %d · %s",
		bossSub = "Boss · %s",
		botSub = "Opponent",
		youSub = "You",
		reserve = "RESERVE",
		special = "SPEZIAL",
		super = "SUPER",
		superReady = "BEREIT!",
		block = "BLOCK",
		perfect = "PERFEKT!",
		good = "GOOD",
		missed = "MISSED",
		resultWin = "VICTORY!",
		resultLoss = "NIEDERLAGE",
		resultAborted = "ABGEBROCHEN",
		rewards = "REWARDS",
		trainerBonus = "Trainer-Bonus",
		-- 16.12.2026 (Wunsch des Nutzers): gestapelte Belohnungen
		coinsTitle = "COINS",
		coinsTrainer = "incl. trainer bonus +%s",
		coinsStreak = "Win streak ×%d",
		rowXp = "Dino-XP",
		rowXpSub = "for every dino in the team",
		rowRebirth = "Rebirth points",
		rowRebirthBar = "%d%% to rebirth",
		rowRebirthReady = "REBIRTH READY!",
		rowSeason = "Season Pass XP",
		rowSeasonBar = "%d%% to level %d", -- Anteil, nächste Stufe
		rowSeasonMax = "MAX-STUFE",
		rowFossils = "Fossils",
		rowFossilsTrainer = "incl. trainer bonus",
		again = "AGAIN",
		next = "NEXT",
		lobby = "LOBBY",
		close = "CLOSE",
	},
	--- Tipps im Ladebildschirm (wechseln alle search.tipSeconds Sekunden)
	tips = {
		"Tap the circles exactly when the ring touches them: Perfect fills the super bar fastest.",
		"Edge flashing red? Press BLOCK just before the hit to take less damage.",
		"When the super bar is full, the big button glows. One tap and your dino hits hard.",
		"Higher levels and rarer dinos are stronger. Feed your team with wins.",
		"Trainers open new eggs, the boss opens the next era.",
		"Every win brings rebirth points. Don't give up!",
	},
}

--[[
	Kampf-Ort (P2-UI Kampf 09.12.2026). Heute: Settings.arena.origin (alte Arena bei 0, 900, 9000).
	Ein späterer Umzug in die Map-Arena braucht NUR Config/Map.luau `arena.useForBattles = true`: dann gilt
	Map.getArenaOrigin(Zeitalter) und die eigene Kulisse (Boden, Felsen) entfällt.
]]
local mapConfig: any = nil
local function loadMap(): any
	if mapConfig == nil then
		local ok, result = pcall(function()
			local shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared", 5)
			local config = shared and shared:WaitForChild("Config", 5)
			local module = config and config:FindFirstChild("Map")
			return if module ~= nil and module:IsA("ModuleScript") then require(module) else nil
		end)
		mapConfig = if ok and type(result) == "table" then result else false
	end
	return if mapConfig == false then nil else mapConfig
end

--- Outfit einer Klötzchen-Figur aus dem Namen (Bots und Trainer): Arena-Avatar, VS-Bild und HUD gleich.
function Settings.outfitOf(name: string?): { [string]: any }
	local text = tostring(name or "Bot")
	local h: number = 7
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 2147483647
	end
	local A = Settings.kampf.avatar
	return {
		skin = A.skin[h % #A.skin + 1],
		shirt = A.shirts[(h // 7) % #A.shirts + 1],
		pants = A.pants[(h // 53) % #A.pants + 1],
		-- 22.12.2026: Kämpfer-Figur (Fighter.luau) statt der leeren Klötzchen-Figur
		band = A.shirts[((h // 7) % #A.shirts + 1 + (h // 101) % (#A.shirts - 1)) % #A.shirts + 1], -- nie gleich wie das Shirt
		gear = ({ "band", "spikes", "hood", "cap" })[(h // 13) % 4 + 1],
		mouth = if (h // 29) % 2 == 0 then "teeth" else "smirk",
		scar = (h // 37) % 3 == 0,
		paint = (h // 41) % 2 == 0,
		necklace = (h // 43) % 2 == 0,
	}
end

function Settings.useMapArena(): boolean
	local map = loadMap()
	return map ~= nil and type(map.arena) == "table" and map.arena.useForBattles == true and type(map.getArenaOrigin) == "function"
end

--- Kampf-Ort. stage = { x, z } Platz um die Arena-Mitte (vom Server, Map.arena.battleSlots; 10.12.2026).
function Settings.arenaOrigin(age: string?, stage: any?, private: boolean?): Vector3
	if Settings.useMapArena() then
		local ok, origin = pcall(loadMap().getArenaOrigin, age)
		if ok and typeof(origin) == "Vector3" then
			-- 13.12.2026: private Arena = Kopie der Hauptarena, verschoben (PrivateArena.luau)
			if private == true then
				return origin + Settings.arena.privateOffset
			end
			if type(stage) == "table" then
				origin += Vector3.new(tonumber(stage.x) or 0, 0, tonumber(stage.z) or 0)
			end
			return origin
		end
	end
	return Settings.arena.origin
end

return Settings
