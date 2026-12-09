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
	window = Color3.fromRGB(46, 92, 196),
	windowDark = Color3.fromRGB(30, 62, 150),
	header = Color3.fromRGB(60, 160, 255),
	headerDark = Color3.fromRGB(34, 112, 230),
	panel = Color3.fromRGB(36, 72, 162),
	panelLight = Color3.fromRGB(74, 126, 226),
	panelDark = Color3.fromRGB(22, 46, 112),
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
	barBack = Color3.fromRGB(16, 22, 52),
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
	coins = "🪙", -- Münzen-Wirtschaft 08.12.2026 (UiIcons.emoji.coins)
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
	platformSize = Vector3.new(200, 4, 110),
	--- Abstand zwischen den beiden Dinos (Schnauze zu Schnauze).
	gap = 7,
	--- Abstand der Spieler-Reihen im Boss-Raid (Tiefe).
	laneSpacing = 13,
	--- Grössen der Modelle in der Arena (DinoBuilder.scaleFor, begrenzt).
	scaleMin = 0.9,
	scaleMax = 2.1,
	bossScaleMax = 3.6,
	--- Grössenschild über dem Kopf (Name, Seltenheit, Variante, Level; DinoBuilder-Option nameplate).
	--- false = aus. STUDIO-TEST: verdeckt es die Kampf-HUD oder die Kombo-Kreise?
	nameplate = true,
	--- Detailstufe der Modelle (DinoBuilder: "full" oder "low"). Handy: "low" (schwache Geräte).
	detail = "full",
	detailMobile = "low",
	--- Kamera. STUDIO-TEST: Blickwinkel und Abstand.
	cameraFov = 42,
	cameraPitchDeg = 14,
	cameraMargin = 1.3,
	cameraMinDistance = 26,
	cameraMaxDistance = 260,
	--- Blickpunkt über dem Boden (Anteil der grössten Modellhöhe). Höher = Dinos tiefer im Bild (Platz für die HUD oben).
	cameraFocusHeight = 0.62,
	cameraSmoothing = 5,
	--- Kamera-Wackeln (Studs) bei Spezial/Super.
	shakeSpecial = 0.35,
	shakeSuper = 0.9,
	shakeSeconds = 0.35,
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
	lobbyTitle = "Kampf",
	-- Eier statt Packs 09.12.2026: Reiter "Trainer"
	trainerTab = "Trainer",
	trainerFight = "Kämpfen",
	trainerDone = "Besiegt",
	trainerLocked = "Gesperrt",
	trainerReward = "Sieg:",
	trainerInfo = "öffnet neue Eier",
	trainerBossInfo = "öffnet das nächste Zeitalter",
	trainerTeamUnknown = "Team noch unbekannt",
	trainerStarting = "Trainer-Kampf wird gestartet …",
	trainerAgain = "Weiter",
	close = "Schliessen",
	yourTeam = "Dein Team",
	teamEmpty = "Leer",
	teamChange = "Team ändern",
	teamAuto = "Beste 3 wählen",
	teamReady = "Dein Team ist bereit.",
	teamUnknownDino = "Dino",
	teamSelectHint = "Wähle dein Team im Menü (Team-Auswahl).",
	level = "Lv. %d",
	searchStart = "Gegner suchen",
	searchCancel = "Suche abbrechen",
	searching = "Suche nach einem Gegner … %s",
	rankedInfo = "Gegner mit ähnlicher Stärke. Siege bringen 🍀 Glück, 🦴 Fossilien und ⭐ XP.",
	friendInfo = "Fordere einen Spieler auf dem Server heraus. Ohne Belohnung.",
	friendNoPlayers = "Gerade ist niemand sonst auf dem Server.",
	friendChallenge = "Herausfordern",
	friendWaiting = "Warte auf %s … %s",
	friendCancel = "Zurückziehen",
	raidInfo = "Zu %d bis %d Spielern gegen einen Riesen-Boss.",
	raidBosses = "Mögliche Bosse: %s",
	raidJoin = "Raid beitreten",
	raidLeave = "Warteraum verlassen",
	raidWaitingFor = "Warte auf Mitspieler (%d/%d, mindestens %d)",
	raidStartsIn = "Start in %s (%d/%d Spieler)",
	raidWaiting = "Im Warteraum … %s",
	victoryTitle = "Siegesanimation",
	victorySaved = "Siegesanimation gespeichert.",
	inviteTitle = "Freundeskampf",
	inviteText = "%s fordert dich heraus! (%s)",
	inviteAccept = "Annehmen",
	inviteDecline = "Ablehnen",
	notAvailable = "Das ist gerade nicht verfügbar.",
	-- Kampf
	you = "Du",
	arenaFallback = "Arena",
	special = "Spezial",
	super = "Super",
	superReady = "SUPER BEREIT!",
	block = "BLOCK",
	forfeit = "Aufgeben",
	forfeitTitle = "Aufgeben?",
	forfeitQuestion = "Du verlierst den Kampf. Keine Belohnung.",
	yes = "Ja",
	no = "Nein",
	countdownGo = "Los!",
	nextUp = "Als Nächstes: %s",
	nextIn = "Als Nächstes: %s (%.1f s)",
	noDinoLeft = "Kein Dino mehr",
	ko = "K.O.",
	koFeed = "%s (%s) ist K.O.!",
	leftFeed = "%s hat den Kampf verlassen.",
	enrage = "RASEREI!",
	enrageSub = "Aller Schaden steigt.",
	comboHint = "Tippe 1, 2, 3 … wenn der Ring den Kreis berührt!",
	comboResult = "Kombo %d %%",
	superBanner = "SUPER!",
	blockWarning = "BLOCKEN!",
	blockOk = "Geblockt! −%d %%",
	blockTooEarly = "Zu früh!",
	blockTooLate = "Zu spät!",
	blockWhiff = "Kein Angriff – kurz gesperrt",
	blockLocked = "Gesperrt",
	crit = "KRIT!",
	dodged = "Ausgewichen",
	blockedTag = "Geblockt",
	shieldTag = "Schild",
	timeLimit = "Zeit",
	-- Ergebnis
	victory = "SIEG!",
	defeat = "NIEDERLAGE",
	aborted = "ABGEBROCHEN",
	resultTitleWin = "Gewonnen!",
	resultTitleLoss = "Verloren",
	resultTitleAborted = "Kampf abgebrochen",
	rewardsTitle = "Belohnungen",
	rewardCurrency = "+%s %s",
	rewardXp = "+%s XP pro Dino",
	rewardSeasonXp = "+%s Saison-Pass-XP",
	rewardLuck = "Zählt für dein Glück",
	rewardStreak = "Siegesserie: %d",
	rewardNone = "Keine Belohnung",
	rewardNoneFriendly = "Freundeskampf: keine Belohnung",
	-- Ergebnis-Kacheln (kurz: Icon + grosse Zahl + ein Wort)
	rewardPlus = "+%s",
	rewardCurrencyShort = "Fossilien",
	rewardCoinsShort = "Münzen", -- Münzen-Wirtschaft 08.12.2026
	rewardXpShort = "XP / Dino",
	rewardSeasonShort = "Pass-XP",
	rewardLuckShort = "Glück",
	rewardStreakShort = "Serie %d",
	statsTitle = "Deine Kampfwerte",
	statPerfect = "Perfekt",
	statGood = "Gut",
	statMissed = "Verpasst",
	statBlocks = "Geblockt",
	statDamage = "Schaden",
	statDuration = "Dauer",
	again = "Nochmal",
	toLobby = "Kampf-Lobby",
	reasonKO = "Alle Dinos K.O.",
	reasonForfeit = "Aufgegeben / verlassen",
	reasonTimeout = "Zeitlimit erreicht",
	reasonAborted = "Abgebrochen",
}

--- Kurznamen der Zustände (Events.Status) und ob sie gut (true) oder schlecht (false) sind.
Settings.statusNames = {
	[1] = { text = "Betäubt", good = false },
	[2] = { text = "Langsam", good = false },
	[3] = { text = "Angriff −", good = false },
	[4] = { text = "Abwehr −", good = false },
	[5] = { text = "Blutung", good = false },
	[6] = { text = "Schild", good = true },
	[7] = { text = "Angriff +", good = true },
	[8] = { text = "Abwehr +", good = true },
	[9] = { text = "Tempo +", good = true },
	[10] = { text = "Wut", good = true },
	[11] = { text = "Stufen ×%d", good = true },
	[12] = { text = "Team-Bonus", good = true },
} :: { [number]: { text: string, good: boolean } }

--- Anzeigenamen der Blutungs-Arten (Status Bleed, value 1/2/3).
Settings.bleedNames = { [1] = "Blutung", [2] = "Gift", [3] = "Brand" } :: { [number]: string }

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

return Settings
