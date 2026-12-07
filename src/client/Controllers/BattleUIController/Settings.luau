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
-- Schrift und Farben (bis UI/Theme.luau von Agent 28 da ist: eigene Werte)
---------------------------------------------------------------------------
Settings.fonts = {
	title = Enum.Font.FredokaOne,
	body = Enum.Font.GothamBold,
	number = Enum.Font.FredokaOne,
}

Settings.colors = {
	overlay = Color3.fromRGB(8, 10, 16),
	window = Color3.fromRGB(26, 30, 44),
	panel = Color3.fromRGB(38, 44, 64),
	panelLight = Color3.fromRGB(56, 64, 90),
	panelDark = Color3.fromRGB(18, 21, 31),
	text = Color3.fromRGB(246, 246, 252),
	textDim = Color3.fromRGB(170, 178, 200),
	accent = Color3.fromRGB(255, 176, 46),
	good = Color3.fromRGB(86, 214, 112),
	bad = Color3.fromRGB(236, 72, 72),
	warn = Color3.fromRGB(255, 204, 64),
	button = Color3.fromRGB(64, 120, 230),
	buttonGood = Color3.fromRGB(52, 170, 86),
	buttonBad = Color3.fromRGB(196, 58, 58),
	buttonNeutral = Color3.fromRGB(78, 86, 112),
	tabActive = Color3.fromRGB(255, 176, 46),
	hpHigh = Color3.fromRGB(86, 214, 112),
	hpMid = Color3.fromRGB(250, 200, 60),
	hpLow = Color3.fromRGB(236, 72, 72),
	hpTrail = Color3.fromRGB(255, 240, 200),
	barBack = Color3.fromRGB(14, 16, 24),
	charge = Color3.fromRGB(70, 170, 255),
	chargeFull = Color3.fromRGB(140, 220, 255),
	super = Color3.fromRGB(230, 70, 220),
	superFull = Color3.fromRGB(255, 150, 250),
	block = Color3.fromRGB(230, 50, 50),
	blockWindow = Color3.fromRGB(86, 230, 112),
	ally = Color3.fromRGB(80, 160, 255),
	enemy = Color3.fromRGB(255, 96, 80),
	ratingPerfect = Color3.fromRGB(255, 214, 60),
	ratingGood = Color3.fromRGB(110, 230, 120),
	ratingMissed = Color3.fromRGB(200, 90, 90),
	damageNormal = Color3.fromRGB(255, 255, 255),
	damageSpecial = Color3.fromRGB(255, 170, 50),
	damageSuper = Color3.fromRGB(255, 110, 245),
	damageDot = Color3.fromRGB(190, 120, 255),
	damageReflect = Color3.fromRGB(190, 190, 200),
	heal = Color3.fromRGB(110, 240, 130),
	statusBad = Color3.fromRGB(220, 90, 70),
	statusGood = Color3.fromRGB(70, 170, 110),
}

--- Grösste Schriftgrösse je Rolle (TextScaled mit UITextSizeConstraint).
Settings.textSize = {
	title = 34,
	heading = 24,
	normal = 18,
	small = 14,
	button = 22,
	big = 96,
	banner = 64,
	damage = 34,
	damageBig = 48,
	rating = 40,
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
	ringThickness = 5,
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
	--- Grösse des Block-Knopfs (Anteil der Bildschirmhöhe).
	buttonScale = 0.22,
	--- Der Zeit-Ring startet so gross (× Knopf) und schliesst sich genau beim Einschlag.
	ringScale = 2.1,
	--- Roter Bildschirmrand während der Vorwarnung.
	edgeThickness = 26,
	resultSeconds = 1.1,
}

Settings.superButtonScale = 0.19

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
	rankedInfo = "Kämpfe gegen einen ähnlich starken Gegner. Siege bringen Glück, Fossilien, XP und Saison-Pass-Fortschritt.",
	friendInfo = "Fordere einen Spieler auf diesem Server heraus. Freundeskämpfe bringen keine Belohnung.",
	friendNoPlayers = "Gerade ist niemand sonst auf dem Server.",
	friendChallenge = "Herausfordern",
	friendWaiting = "Warte auf %s … %s",
	friendCancel = "Zurückziehen",
	raidInfo = "Kämpft zu %d bis %d Spielern gemeinsam gegen einen riesigen Boss-Dino.",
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
	forfeitQuestion = "Wirklich aufgeben? Du verlierst den Kampf und bekommst keine Belohnung.",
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
	comboHint = "Tippe die Kreise der Reihe nach, wenn sich der Ring schliesst!",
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

return Settings
