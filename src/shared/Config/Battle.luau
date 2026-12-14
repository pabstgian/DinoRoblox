--!strict
--[[
	Battle.luau – Kampfsystem-Werte.

	Auto-Battler: 3 Dinos pro Team, einer steht auf dem Feld, Normalangriffe laufen
	automatisch, die Spezialfähigkeit lädt sich je nach Seltenheit auf
	(Rarities.specialChargeSeconds). Ist sie geladen, tippt man leuchtende Kreise
	der Reihe nach im richtigen Moment (Kombo). Gelungene Kombos laden die Super-Leiste.

	Der SERVER entscheidet Treffer, Schaden und Ergebnis. Der Client meldet nur Eingaben
	(Zeitstempel) und zeigt an. Kreis-Muster sind zufällig (kein Auswendiglernen / Makro).

	Alle Zahlen sind OFFENE Standardwerte.
]]

local Battle = {}

--- Dinos pro Team.
Battle.teamSize = 3

--- Ziel-Kampfdauer in Sekunden (Balancing-Ziel, kein hartes Limit). 10.12.2026 (Auftrag des Nutzers: Kämpfe deutlich
--- kürzer): 30–50 s, dafür damageScale 2.0 (Bot-Simulation 3 gegen 3, 24 Kämpfe: Mittel 70 s -> ~40 s).
Battle.targetDurationSeconds = { min = 30, max = 50 }

--- Normalangriff: Grundabstand in Sekunden (Tempo-Wert verkürzt ihn, Formel: Kampf-Agent).
Battle.autoAttackIntervalSeconds = 1.8

---------------------------------------------------------------------------
-- Blocken
---------------------------------------------------------------------------
Battle.block = {
	--- Die gegnerische Spezialfähigkeit blitzt so lange vorher rot auf.
	warningSeconds = 1.0,
	--- Wer richtig getimt blockt, bekommt so viel weniger Schaden (0.5 = 50 %).
	damageReduction = 0.5,
	--- 11.12.2026 (Wunsch des Nutzers, Block-Bubble): Perfekt geblockt = höchstens so weit vom Einschlag entfernt
	--- (Sekunden, beide Richtungen, innerhalb des Block-Fensters). Dann so viel weniger Schaden (1 = 100 %).
	--- Kein Gegenschlag.
	perfectSeconds = 0.09,
	perfectReduction = 1.0,
	--- Zeitfenster um den Einschlag: Eingabe zählt zwischen (Einschlag - before) und (Einschlag + after).
	windowBeforeSeconds = 0.35,
	windowAfterSeconds = 0.10,
	--- Welle D 08.12.2026: Zugabe aus dem Rebirth-Trait "Block-Fenster" (+0,1 s) geht zu diesem Anteil VOR den
	--- Einschlag (Reaktion kommt eher zu früh als zu spät), der Rest danach (Rules.blockWindow).
	bonusShareBefore = 0.75,
	--- Server-Toleranz für Netzwerk-Verzögerung (Sekunden).
	latencyToleranceSeconds = 0.15,
	--- (Agent 16) Mindestabstand zwischen zwei Block-Eingaben.
	cooldownSeconds = 0.6,
	--- (Agent 16) Wer ohne Vorwarnung drückt, ist so lange gesperrt (gegen Dauerdrücken).
	--- Pro Vorwarnung zählt nur der erste Versuch.
	whiffLockSeconds = 2.0,
	--- (Agent 16) Kommt ein Dino erst kurz vor einem Einschlag aufs Feld (Einwechseln nach K.O.) und
	--- fehlt ihm mehr als so viel an der vollen Vorwarnzeit, wird der Einschlag verschoben, bis die
	--- volle Vorwarnzeit wieder gilt. Muss grösser sein als ein Simulationsschritt (tickSeconds).
	lateWarningToleranceSeconds = 0.25,
}

---------------------------------------------------------------------------
-- Kombo-Bewertung pro Kreis
-- windowSeconds = Abstand zwischen Tipp und idealem Zeitpunkt (±). Wird mit
-- Rarities.comboWindowScale multipliziert (seltene Dinos = schwieriger).
-- damageFactor = Anteil des vollen Spezial-Schadens für diesen Kreis.
-- superCharge  = Punkte, die dieser Kreis auf die Super-Leiste lädt.
---------------------------------------------------------------------------
export type RatingDef = {
	id: string,
	displayName: string,
	windowSeconds: number,
	damageFactor: number,
	superCharge: number,
}

Battle.ratings = {
	{ id = "Perfect", displayName = "Perfekt", windowSeconds = 0.12, damageFactor = 1.0, superCharge = 10 },
	{ id = "Good", displayName = "Gut", windowSeconds = 0.30, damageFactor = 0.65, superCharge = 5 },
	{ id = "Missed", displayName = "Verpasst", windowSeconds = math.huge, damageFactor = 0.25, superCharge = 0 },
} :: { RatingDef }

--- Super-Leiste.
Battle.super = {
	--- Voller Wert der Leiste.
	maxCharge = 100,
	--- Schaden der Super-Fähigkeit relativ zur normalen Spezialfähigkeit.
	damageMultiplier = 2.5,
	--- Die Leiste bleibt nach einem K.O. des Dinos erhalten (gehört dem Spieler, nicht dem Dino).
	persistsBetweenDinos = true,
	--- (Agent 16) Der Spieler löst die Super-Fähigkeit selbst aus, sobald die Leiste voll ist
	--- (Remote "Super"). windupSeconds = Zeit vom Auslösen bis zum Einschlag (Animation; muss
	--- mindestens so lang sein wie die längste Block-Vorwarnung).
	windupSeconds = 1.8,
	--- (Agent 16) 0 = nie automatisch. > 0: so viele Sekunden nach "Leiste voll" löst der Server selbst aus.
	autoFireSeconds = 0,
}

---------------------------------------------------------------------------
-- Siegesanimationen (auswählbar)
---------------------------------------------------------------------------
export type VictoryAnimationDef = { id: string, displayName: string }

Battle.victoryAnimations = {
	{ id = "RoarShockwave", displayName = "Brüllen mit Schockwelle" },
	{ id = "StompDust", displayName = "Stampfen mit Staubwolke" },
	{ id = "BoneFireworks", displayName = "Knochen-Feuerwerk" },
	{ id = "Meteor", displayName = "Meteor im Hintergrund" },
	{ id = "CrownDrop", displayName = "Krone fällt auf den Kopf" },
	{ id = "VictoryDance", displayName = "Siegestanz" },
} :: { VictoryAnimationDef }

Battle.defaultVictoryAnimationId = "RoarShockwave"

---------------------------------------------------------------------------
-- Modi und Belohnungen
-- rewards = false: der Modus bringt weder Glück noch XP noch Währung noch Pass-XP
-- (Schutz gegen Win-Trading mit Zweitkonten). OFFEN, Standard.
---------------------------------------------------------------------------
Battle.modes = {
	Ranked1v1 = { displayName = "1v1", rewards = true },
	Friendly = { displayName = "Freundeskampf", rewards = false },
	BossRaid = { displayName = "Boss-Raid", rewards = true },
	-- Eier statt Packs 09.12.2026: Trainer- und Boss-Kampf eines Zeitalters (PvE, Config/Trainers.luau). Zählt wie
	-- ein Bot-Kampf (Glück, Serie, Siege, Tageslimit "bot"); dazu beim Sieg die Trainer-Belohnung und der
	-- Fortschritt (AgeService.recordFightWin). Remote Battle.StartTrainer, docs/systeme/Trainer.md.
	Trainer = { displayName = "Trainer-Kampf", rewards = true },
}

--- (Agent 16) Namen aus docs/SCHNITTSTELLEN.md (BattleService.startBattle: mode = "Ranked"/"Friend"/"Raid")
--- -> Schlüssel in Battle.modes. startBattle nimmt beide Schreibweisen an.
Battle.modeAliases = {
	Ranked = "Ranked1v1",
	Friend = "Friendly",
	Raid = "BossRaid",
	Trainers = "Trainer",
} :: { [string]: string }

--[[
	13.12.2026 (Wunsch des Nutzers): Freundeskampf gibt Münzen, abhängig vom Stärke-Unterschied der Teams.
	Nur Münzen (kein Glück, keine XP, keine Fossilien, keine Serie: Schutz gegen Win-Trading bleibt). Server:
	BattleService.grantFriendCoins, Stärke = versteckte Team-Stärke (MatchmakingService.getStrength).

	    Verhältnis r = Stärke des Gegners / eigene Stärke   (r > 1: der Gegner ist stärker)
	    skill = r ^ exponent
	    Sieger:   Grundbetrag × clamp(skill, winMin, winMax)
	    Verlierer: Grundbetrag × lossShare × clamp(skill, lossMin, lossMax)
	Grundbetrag = normale Sieg-Münzen (Config.Economy.getBattleCoins("win", Pet-Münzen/s)) × baseMultiplier.

	Beispiele (exponent 0.75, Grundbetrag 2'000):
	    gleich stark (r = 1):        Sieger 2'000, Verlierer 600
	    Gegner halb so stark (0,5):  Sieger 1'190, Verlierer 360 (du warst besser und hast verloren)
	    Gegner doppelt so stark (2): Sieger 3'360, Verlierer 1'010
	    Gegner 4× so stark:          Sieger 5'000 (Deckel), Verlierer 1'700
	    Gegner 4× so schwach:        Sieger 710, Verlierer 210
	Wer aufgibt, geht oder nicht tippt, bekommt nichts. Ein Sieg durch Aufgabe nur mit Battle.forfeitReward.
	Tageslimit: dasselbe Paar-Limit wie im 1v1 (Battle.dailyLimits.perOpponent).
]]
Battle.friendCoins = {
	enabled = true,
	baseMultiplier = 1,
	exponent = 0.75,
	winMin = 0.25,
	winMax = 2.5,
	lossShare = 0.3,
	lossMin = 0.25,
	lossMax = 3,
}

--- Ein Gegner gibt auf, verlässt den Kampf oder tippt nicht (AFK, siehe Battle.afk).
--- true: der Verbleibende gewinnt immer mit voller Belohnung.
--- false: Belohnung nur, wenn Battle.forfeitReward erfüllt ist (Kampfdauer UND eigener Schaden).
--- Sonst zählt der Sieg (Siege), bringt aber weder Zweitwährung noch XP noch Pass-XP noch Glück.
--- Fehler-Runde 07.12.2026 (docs/systeme/Sicherheit.md, Win-Trading): true -> false.
Battle.forfeitGivesFullReward = false

--- Bedingungen für die Belohnung eines Siegs durch Aufgabe/AFK des Gegners (forfeitGivesFullReward = false).
--- Beide müssen erfüllt sein. Neu seit 07.12.2026, OFFEN.
Battle.forfeitReward = {
	--- So viele Sekunden muss der Kampf gelaufen sein (ohne Countdown).
	minSeconds = 20,
	--- So viel Schaden muss der Sieger gemacht haben (Engine: unit.stats.damage).
	minDamage = 1,
}

--- "Kein Tippen" zählt wie Aufgabe (neu seit 07.12.2026, OFFEN).
--- Wer im ganzen Kampf weniger als minInputs Eingaben hatte (angenommene Tipps, Blocks, Super),
--- gilt am Ende als aufgegeben: Niederlage, keine Belohnung. Gilt erst, wenn der Kampf mindestens
--- minBattleSeconds lief (sonst hatte der Spieler keine Zeit zu tippen, z.B. Gegner sofort weg).
--- Im Boss-Raid verhindert das, dass jemand untätig mitgezogen wird.
-- STUDIO-TEST: prüfen, ob in 20 s sicher Kreise zum Tippen erscheinen (sonst minBattleSeconds erhöhen).
Battle.afk = {
	minInputs = 1,
	minBattleSeconds = 20,
}

--- Tägliche Obergrenzen für Kampf-Belohnungen (neu seit 07.12.2026, OFFEN). Tag = UTC-Tag.
--- Gezählt werden belohnte Kämpfe (Sieg oder Niederlage). Ist die Grenze erreicht, zählt das Ergebnis
--- weiter für Siege/Niederlagen (countsForRecord), aber es gibt keine Zweitwährung, keine XP, keine
--- Pass-XP und keinen Glücks-Sieg; die Siegesserie bleibt stehen.
--- Zähler im Profil: profile.battle.daily (Types/Profile.luau).
Battle.dailyLimits = {
	--- 1v1 gegen denselben echten Spieler (Schutz gegen Win-Trading mit Zweitkonten).
	perOpponent = 5,
	--- 1v1 gegen Bots. Simulation: Hardcore (6 Std./Tag, halb Kämpfe) = 72 Kämpfe/Tag, liegt darunter.
	botBattles = 80,
	--- Boss-Raids.
	raidBattles = 30,
}

export type BossDef = {
	id: string,
	displayName: string,
	--- Modell-Vorlage (Dino-ID) und Vergrösserung für die Anzeige.
	modelDinoId: string,
	modelScale: number,
	--- HP = Durchschnitts-HP der Spieler-Dinos × hpFactor × (1 + (Spieler - 1) × hpPerExtraPlayer).
	hpFactor: number,
	attackFactor: number,
	defenseFactor: number,
	speed: number,
	tags: { string },
	--- Spezialfähigkeit des Bosses: trifft ALLE Spieler (jeder kann selbst blocken).
	special: { id: string, name: string, description: string, power: number, type: string, params: { [string]: any } },
	chargeSeconds: number,
	--- Können des Bosses bei seinen Kombos (0..1).
	skill: number,
}

--- Boss-Raid (Belohnungen und Spielerzahl OFFEN, Standard).
--- (Agent 16) Die Boss-Werte richten sich nach dem Durchschnitt aller teilnehmenden Dinos (so ist
--- der Raid auf jedem Level gleich schwer): Wert = Durchschnitt × Faktor.
Battle.bossRaid = {
	minPlayers = 2,
	maxPlayers = 4,
	--- Boss-HP wird mit (1 + (Spieler - 1) × hpPerExtraPlayer) multipliziert.
	hpPerExtraPlayer = 0.75,
	targetDurationSeconds = { min = 90, max = 180 },
	--- Belohnung pro Teilnehmer bei Sieg.
	--- Fehler-Runde 07.12.2026 (docs/balancing.md 13.2, Befund 8): xpPerDino 150 -> 120, seasonPassXp 100 -> 60.
	--- Vorher schlug der Raid das 1v1 bei allen Belohnungen ausser der Serie (1v1: 120 XP, 50 Pass-XP).
	rewards = {
		currency = 10, -- Zweitwährung
		xpPerDino = 120,
		seasonPassXp = 60,
		--- Zählt ein Boss-Sieg als Sieg für Glück (luckPerWin)?
		countsForLuck = true,
		--- Zählt ein Boss-Sieg für die Siegesserie?
		countsForStreak = false,
		--- (Agent 16) Zählt ein Boss-Sieg für die Bestenliste "Meiste Siege"?
		countsForRecord = false,
	},
	--- (Agent 16) Trost-XP je Dino bei einer Niederlage (0 = nichts).
	xpPerDinoOnLoss = 30,
	--- (Agent 16) Warteraum: so viele Sekunden nach dem Erreichen von minPlayers startet der Raid
	--- (bei maxPlayers sofort).
	lobbyCountdownSeconds = 10,
	bosses = {
		{
			id = "TitanRex",
			displayName = "Titan-Rex",
			modelDinoId = "TyrannosaurusRex",
			modelScale = 4,
			hpFactor = 5.0,
			attackFactor = 1.1,
			defenseFactor = 1.0,
			speed = 82,
			tags = { "Land", "Kreide", "Fleischfresser", "Riese" },
			special = {
				id = "TitanBruellen",
				name = "Titanen-Brüllen",
				description = "Ein Brüllen, das alle Gegner gleichzeitig trifft.",
				power = 2.6,
				type = "Strike",
				params = {},
			},
			chargeSeconds = 8,
			skill = 0.6,
		},
		{
			id = "KolossSpino",
			displayName = "Koloss-Spino",
			modelDinoId = "Spinosaurus",
			modelScale = 4,
			hpFactor = 4.6,
			attackFactor = 1.1,
			defenseFactor = 1.05,
			speed = 86,
			tags = { "Land", "Wasser", "Kreide", "Fleischfresser", "Riese" },
			special = {
				id = "Flutwelle",
				name = "Flutwelle",
				description = "Eine Welle trifft alle Gegner und bremst sie.",
				power = 2.3,
				type = "Slow",
				params = { pct = 0.25, duration = 4 },
			},
			chargeSeconds = 8,
			skill = 0.6,
		},
		{
			id = "UrzeitMosa",
			displayName = "Urzeit-Mosa",
			modelDinoId = "Mosasaurus",
			modelScale = 4,
			hpFactor = 4.8,
			attackFactor = 1.15,
			defenseFactor = 0.95,
			speed = 80,
			tags = { "Wasser", "Kreide", "Fleischfresser", "Riese" },
			special = {
				id = "Tiefenbiss",
				name = "Tiefenbiss",
				description = "Ein Biss aus der Tiefe, nach dem alle Gegner weiter bluten.",
				power = 2.3,
				type = "Bleed",
				params = { kind = "Bleed", pctOfAttackPerSec = 0.05, duration = 4 },
			},
			chargeSeconds = 8,
			skill = 0.6,
		},
	} :: { BossDef },
}

function Battle.getBoss(id: string): BossDef?
	for _, boss in Battle.bossRaid.bosses do
		if boss.id == id then
			return boss
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Ergänzungen des Kampfsystems (Agent 16). Alle Zahlen sind OFFENE Standardwerte.
-- Ablauf, Formeln und Begründungen: docs/systeme/Battle.md.
---------------------------------------------------------------------------

--- Server-Takt der Kampf-Simulation (Sekunden pro Schritt).
Battle.tickSeconds = 0.1

--- Vorlauf zwischen "Kampf gefunden" und dem ersten Angriff (Clients laden die Kampf-Anzeige).
Battle.startCountdownSeconds = 3

--- Pause nach einem K.O., bis der nächste Dino auf dem Feld steht (Zeit für die Animation).
Battle.koSwapSeconds = 1.5

--- Globaler Faktor auf jeden direkten Schaden (Feinjustierung der Kampfdauer). 10.12.2026: 2.0 (vorher 1.0),
--- zusammen mit globalDamageMultiplier ×1,30 also ×2,6 gegenüber früher. Gilt auch für Boss-Raids.
Battle.damageScale = 2.0

--- Pauschaler Schadensbonus für ALLE Dinos (10.12.2026, docs/design/Kombi_Stufen.md Teil 2): ×1,30 = +30 %.
--- Wirkt multiplikativ auf jeden direkten Treffer (normal, Spezial, Super, also auch Kombo-Finisher) und auf
--- Blutung/Gift. Nicht auf Reflexion (schon im erhaltenen Schaden enthalten), Heilung oder Schilde. Gilt für beide
--- Seiten (Spieler, Bots, Trainer, Bosse). 1.0 = aus.
Battle.globalDamageMultiplier = 1.30

--- Zufällige Streuung jedes direkten Treffers (0.05 = ±5 %).
Battle.damageVariance = 0.05

--- Raserei: ab startSeconds wächst aller direkter Schaden pro Sekunde um damagePerSecond
--- (0.02 = +2 % pro Sekunde). Verhindert endlose Kämpfe (Tank gegen Tank, Heilung).
Battle.enrage = {
	startSeconds = 150,
	damagePerSecond = 0.02,
}

--- Hartes Zeitlimit. Danach gewinnt die Seite mit dem grösseren Anteil verbleibender HP.
Battle.maxDurationSeconds = 300

--- Abstand der Ladebalken-Abgleiche an die Clients (Sekunden).
Battle.syncIntervalSeconds = 2

--- Längster Simulationsschritt in Sekunden. Hängt der Server kurz, rechnet der Kampf höchstens
--- so viel Zeit pro Schritt nach (kein Schadens-Sprung nach einem Ruckler).
Battle.maxStepSeconds = 0.3

--- Nach jedem Kampf mit Belohnung den Spielstand sofort sichern (Data.saveNow, im Hintergrund).
Battle.saveAfterBattle = true

--- Kombo-Muster (Kreise). Anzahl, Lebensdauer und Fenster-Faktor kommen aus Rarities.
Battle.combo = {
	--- Zeit vom Erzeugen des Musters bis der erste Kreis erscheint.
	leadInSeconds = 0.4,
	--- Zufälliger Abstand zwischen den idealen Zeitpunkten zweier Kreise.
	gapMinSeconds = 0.45,
	gapMaxSeconds = 0.7,
	--- Zeit vom idealen Zeitpunkt des letzten Kreises bis zum Einschlag der Spezialfähigkeit.
	--- Muss grösser sein als Gut-Fenster + netcode.maxBackdateSeconds.
	impactDelaySeconds = 0.8,
	--- true: die Ladung beginnt neu, sobald das Muster erscheint (Spezial-Takt = Ladezeit).
	--- false: die Ladung pausiert, bis die Spezialfähigkeit eingeschlagen ist.
	chargeDuringCombo = true,
	--- Kreis-Layout in Bildschirm-Anteilen (0..1). Radius relativ zur kürzeren Bildschirmseite.
	areaMin = { x = 0.18, y = 0.24 },
	areaMax = { x = 0.82, y = 0.78 },
	circleRadius = 0.085,
	--- Abstand zwischen zwei aufeinanderfolgenden Kreisen (Bildschirm-Anteile).
	minDistance = 0.18,
	maxDistance = 0.5,
}

--- Netzwerk: wie weit der Server einen gemeldeten Tipp-/Block-Zeitpunkt höchstens vor die
--- Ankunftszeit der Nachricht zurückdatiert (Ping + block.latencyToleranceSeconds, gedeckelt).
Battle.netcode = {
	maxBackdateSeconds = 0.4,
	--- Gemeldete Zeit darf höchstens so weit in der Zukunft liegen (Uhren-Abweichung).
	futureToleranceSeconds = 0.05,
}

--- Anfragen pro Sekunde und Spieler (Net.rateLimit, Burst = 2×).
Battle.rateLimits = {
	tap = 12,
	block = 4,
	super = 2,
	lobby = 2,
	query = 3,
}

--- Makro-Schutz: unmenschlich gleichmässige Tipp-Serien.
Battle.antiCheat = {
	--- So viele letzte Tipps werden betrachtet.
	sampleSize = 12,
	--- Mindestens so viele Tipps, bevor geprüft wird.
	minSamples = 10,
	--- Streuung (Standardabweichung) der Abstände zum idealen Zeitpunkt, die ein Mensch nicht unterschreitet.
	minStdDevSeconds = 0.006,
	--- Dasselbe für Block-Zeitpunkte.
	blockMinSamples = 6,
	--- Auffällig: so lange zählt jeder Kreis höchstens als diese Bewertung.
	flagSeconds = 300,
	capRatingId = "Good",
	--- So viele unmögliche Meldungen (Tipp vor dem Erscheinen, Zeit in der Zukunft) pro Kampf, dann auffällig.
	maxAnomaliesPerBattle = 5,
}

--- Aufgeben / Verlassen.
Battle.forfeit = {
	--- Wer aufgibt oder geht, bekommt keine XP/Währung/Pass-XP (nur die Niederlage).
	loserGetsRewards = false,
	--- Nach dem Aufgeben so lange keine neue Suche.
	requeueCooldownSeconds = 20,
}

--- Freundeskampf-Einladung.
Battle.friendInvite = {
	timeoutSeconds = 30,
	--- Nach Ablehnen/Ablauf/Zurückziehen: so lange keine neue Einladung an denselben Spieler.
	--- (Bis 07.12.2026 als Konstante INVITE_REPEAT_BLOCK_SECONDS im BattleService.)
	repeatBlockSeconds = 30,
	--- Profil-Einstellung (profile.settings) "Kampf-Einladungen annehmen". Fehlt sie: an (true).
	settingKey = "battleInvites",
}

-- Fehler-Runde C (docs/ABGLEICH.md V4): Battle.testQueue (Test-Warteschlange bis Agent 24) entfernt.
-- Gegnersuche, Bot-Wartezeit und Bot-Können: Config/Matchmaking.luau (bot.waitSeconds, skillMin, skillMax).

--- Namen für Bot-Gegner.
Battle.botNames = { "DinoMax", "Rexi2014", "SaurierFan", "Tricera_Tom", "RaptorLea", "Steinzeit99", "FossilFinn", "MiaMosa" }

--- Bot-Steuerung (Fehlerquoten bei skill 0.5 stehen in Matchmaking.bot).
Battle.bot = {
	--- Anteil "Perfekt" unter den getroffenen Kreisen: perfectBase + perfectPerSkill × skill.
	perfectBase = 0.2,
	perfectPerSkill = 0.6,
	--- Sekunden zwischen "Super bereit" und Auslösen.
	superDelayMin = 0.5,
	superDelayMax = 2.5,
}

--- Hook für spätere Events (Events selbst werden NICHT gebaut): Faktoren auf Kampf-Belohnungen.
--- Eintrag: [eventId] = { currency = 2, xp = 2, seasonXp = 1 }. Es gilt das Produkt aller Einträge.
Battle.eventRewardMultipliers = {} :: { [string]: { currency: number?, xp: number?, seasonXp: number?, coins: number? } }

--- Produkt aller Event-Faktoren für eine Belohnungsart ("currency" | "xp" | "seasonXp" | "coins").
--- "coins" seit der Münzen-Wirtschaft 08.12.2026 (BattleService, Münzen pro Kampf).
function Battle.getRewardMultiplier(kind: string): number
	local result = 1
	for _, entry in Battle.eventRewardMultipliers do
		local factor = (entry :: any)[kind]
		if type(factor) == "number" and factor >= 0 then
			result *= factor
		end
	end
	return result
end

---------------------------------------------------------------------------
-- Texte für Spieler (Deutsch). Die Schlüssel sind zugleich die Fehlercodes, die der Server an
-- den Client schickt ({ ok = false, code = "...", message = "..." }).
-- %s / %d ersetzt der Server (Spielername bzw. Zahl).
---------------------------------------------------------------------------
Battle.messages = {
	-- Allgemein
	unknown = "Das hat nicht geklappt. Bitte versuche es erneut.",
	rateLimited = "Nicht so schnell! Bitte warte einen Moment.",
	invalidArgument = "Ungültige Anfrage.",
	internalError = "Es ist ein Fehler aufgetreten. Bitte versuche es erneut.",
	notLoaded = "Dein Spielstand ist noch nicht geladen. Bitte warte einen Moment.",
	playerLeft = "Der Spieler ist nicht mehr auf dem Server.",
	invalidMode = "Diesen Kampfmodus gibt es nicht.",

	-- Team-Prüfung beim Kampfstart
	notEnoughDinos = "Du brauchst mindestens %d Dinos, um zu kämpfen. Öffne zuerst Eier.", -- Eier statt Packs 09.12.2026
	teamIncomplete = "Dein Team braucht genau %d Dinos. Stelle es in der Team-Auswahl zusammen.",
	teamDinoMissing = "Ein Dino aus deinem Team gehört dir nicht mehr. Stelle dein Team neu zusammen.",
	teamDinoInTrade = "Ein Dino aus deinem Team steckt gerade in einem Handel. Warte, bis der Handel abgeschlossen ist.",
	teamDinoInvalid = "Ein Dino aus deinem Team kann nicht kämpfen. Stelle dein Team neu zusammen.",
	teamDuplicate = "Ein Dino darf nur einmal im Team stehen.",
	tradeBusy = "Dein Handel wird gerade abgeschlossen. Versuche es gleich noch einmal.",

	-- Team-Auswahl
	teamTooMany = "Ein Team hat höchstens %d Dinos.",
	teamNotOwned = "Diesen Dino besitzt du nicht.",
	teamLockedInBattle = "Im Kampf kannst du dein Team nicht ändern.",
	teamLockedInTrade = "Während eines Handels kannst du dein Team nicht ändern.",
	teamSaved = "Team gespeichert.",

	-- Kampfstart / Suche
	alreadyInBattle = "Du bist schon in einem Kampf.",
	alreadyQueued = "Du suchst schon nach einem Gegner.",
	notQueued = "Du suchst gerade keinen Gegner.",
	queueDisabled = "Die Gegnersuche ist gerade nicht verfügbar.",
	queueJoined = "Gegner wird gesucht …",
	queueLeft = "Suche abgebrochen.",
	queueCooldown = "Du hast gerade aufgegeben. Warte noch %d Sekunden.",
	startFailed = "Der Kampf konnte nicht gestartet werden.",

	-- Freundeskampf
	inviteSelf = "Du kannst dich nicht selbst herausfordern.",
	inviteTargetNotFound = "Dieser Spieler ist nicht mehr auf dem Server.",
	inviteTargetBusy = "%s ist gerade im Kampf.",
	inviteAlreadySent = "Du hast schon eine offene Herausforderung.",
	inviteSent = "Herausforderung an %s geschickt.",
	inviteNotFound = "Diese Herausforderung gibt es nicht mehr.",
	inviteDeclined = "%s hat deine Herausforderung abgelehnt.",
	inviteExpired = "Die Herausforderung ist abgelaufen.",
	inviteCancelled = "Die Herausforderung wurde zurückgezogen.",
	inviteBlocked = "Warte kurz, bevor du %s wieder herausforderst.",
	invitesDisabled = "%s nimmt gerade keine Herausforderungen an.",
	invitesOn = "Du nimmst wieder Herausforderungen an.",
	invitesOff = "Du nimmst keine Herausforderungen mehr an.",

	-- Boss-Raid
	raidJoined = "Du bist im Raid-Warteraum.",
	raidLeft = "Du hast den Raid-Warteraum verlassen.",
	raidFull = "Der Raid-Warteraum ist voll.",
	raidAlreadyJoined = "Du bist schon im Raid-Warteraum.",
	raidNotJoined = "Du bist nicht im Raid-Warteraum.",
	raidPlayerCount = "Ein Boss-Raid braucht %d bis %d Spieler.",
	raidNoBoss = "Diesen Boss gibt es nicht.",

	-- Kampfende
	opponentLeft = "Dein Gegner hat den Kampf verlassen. Du gewinnst!",
	aborted = "Der Kampf wurde abgebrochen. Es wurde nichts gewertet.",
	-- Keine Belohnung (Sieg zählt trotzdem), siehe Battle.forfeitReward / Battle.afk / Battle.dailyLimits
	opponentLeftNoReward = "Dein Gegner hat aufgegeben. Der Sieg zählt, aber für eine Belohnung war der Kampf zu kurz oder du hast keinen Schaden gemacht.",
	afkLoss = "Du hast im Kampf nicht getippt. Das zählt wie Aufgeben.",
	opponentAfk = "Dein Gegner hat nicht getippt. Du gewinnst!",
	limitOpponent = "Heute hast du gegen diesen Gegner schon genug Belohnungen bekommen. Das Ergebnis zählt, bringt aber nichts mehr.",
	limitBot = "Tageslimit für Belohnungen aus Bot-Kämpfen erreicht. Das Ergebnis zählt, bringt aber nichts mehr.",
	limitRaid = "Tageslimit für Belohnungen aus Boss-Raids erreicht. Das Ergebnis zählt, bringt aber nichts mehr.",

	-- Trainer-Kampf (Eier statt Packs 09.12.2026, Remote StartTrainer, Notice-Codes)
	trainerUnknown = "Diesen Trainer gibt es nicht.",
	trainerAgeLocked = "Dieses Zeitalter ist noch gesperrt. Besiege zuerst den Boss davor.",
	trainerNotNext = "Besiege zuerst die Trainer davor.",
	trainerAllDone = "Du hast alle Trainer und den Boss dieses Zeitalters besiegt.",
	--- 13.12.2026: Trainer eines anderen Zeitalters (%s = Zeitalter des Trainers)
	trainerWrongAge = "Diesen Trainer kannst du nur in %s herausfordern. Geh durch das Portal dorthin.",
	trainerBusyDraw = "Warte, bis dein Ei geöffnet ist. Stopp Auto-Öffnen, dann geht der Kampf.",
	trainerBusyTrade = "Während eines Handels kannst du nicht kämpfen.",
	trainerStarted = "Kampf gegen %s beginnt!",
	trainerWon = "%s besiegt!",
	trainerBossWon = "%s besiegt! Das nächste Zeitalter ist offen.",
	trainerFinalBossWon = "%s besiegt! Du hast alle Zeitalter gemeistert.",
	trainerLost = "%s war zu stark. Trainiere dein Team und versuch es nochmal.",

	-- Siegesanimation
	animationUnknown = "Diese Siegesanimation gibt es nicht.",
	animationSaved = "Siegesanimation gespeichert.",
} :: { [string]: string }

--- Text zu einem Fehlercode (unbekannter Code: allgemeiner Text). Zusätzliche Werte füllen %s / %d.
function Battle.getMessage(code: string, ...: any): string
	local template = Battle.messages[code] or Battle.messages.unknown
	if select("#", ...) > 0 then
		local ok, formatted = pcall(string.format, template, ...)
		if ok then
			return formatted
		end
	end
	return template
end

--- Schlüssel in Battle.modes zu einem Modus-Namen ("Ranked" -> "Ranked1v1"). nil = unbekannt.
function Battle.resolveMode(mode: any): string?
	if type(mode) ~= "string" then
		return nil
	end
	local key = Battle.modeAliases[mode] or mode
	if (Battle.modes :: any)[key] ~= nil then
		return key
	end
	return nil
end

--- Index (1 = beste) einer Bewertung in Battle.ratings, z. B. "Good" -> 2.
function Battle.getRatingIndex(id: string): number
	for index, rating in Battle.ratings do
		if rating.id == id then
			return index
		end
	end
	return #Battle.ratings
end

--- Findet das Rating zu einem Abstand `offsetSeconds` (Betrag) und einem Seltenheits-Fenster-Faktor.
function Battle.rate(offsetSeconds: number, comboWindowScale: number): RatingDef
	local off = math.abs(offsetSeconds)
	for _, rating in Battle.ratings do
		if off <= rating.windowSeconds * comboWindowScale then
			return rating
		end
	end
	return Battle.ratings[#Battle.ratings]
end

return Battle
