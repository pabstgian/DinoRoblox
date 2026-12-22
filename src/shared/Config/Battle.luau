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
	{ id = "Perfect", displayName = "Perfect", windowSeconds = 0.12, damageFactor = 1.0, superCharge = 10 },
	{ id = "Good", displayName = "Good", windowSeconds = 0.30, damageFactor = 0.65, superCharge = 5 },
	{ id = "Missed", displayName = "Missed", windowSeconds = math.huge, damageFactor = 0.25, superCharge = 0 },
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
	-- Godly Supers finish the match after the cutscene and arena impact.
	godlySceneSeconds = 27,
	godlyLastStandHp = 0.25,
	--- (Agent 16) 0 = nie automatisch. > 0: so viele Sekunden nach "Leiste voll" löst der Server selbst aus.
	autoFireSeconds = 0,
}

---------------------------------------------------------------------------
-- Siegesanimationen (auswählbar)
---------------------------------------------------------------------------
export type VictoryAnimationDef = { id: string, displayName: string }

Battle.victoryAnimations = {
	{ id = "RoarShockwave", displayName = "Roar with Shockwave" },
	{ id = "StompDust", displayName = "Stomp with Dust Cloud" },
	{ id = "BoneFireworks", displayName = "Bone Fireworks" },
	{ id = "Meteor", displayName = "Meteor in the Background" },
	{ id = "CrownDrop", displayName = "Crown falls on the head" },
	{ id = "VictoryDance", displayName = "Victory Dance" },
} :: { VictoryAnimationDef }

Battle.defaultVictoryAnimationId = "RoarShockwave"

---------------------------------------------------------------------------
-- Modi und Belohnungen
-- rewards = false: der Modus bringt weder Glück noch XP noch Währung noch Pass-XP
-- (Schutz gegen Win-Trading mit Zweitkonten). OFFEN, Standard.
---------------------------------------------------------------------------
Battle.modes = {
	Ranked1v1 = { displayName = "1v1", rewards = true },
	Friendly = { displayName = "Friendly battle", rewards = false },
	BossRaid = { displayName = "Boss Raid", rewards = true },
	-- Eier statt Packs 09.12.2026: Trainer- und Boss-Kampf eines Zeitalters (PvE, Config/Trainers.luau). Zählt wie
	-- ein Bot-Kampf (Glück, Serie, Siege, Tageslimit "bot"); dazu beim Sieg die Trainer-Belohnung und der
	-- Fortschritt (AgeService.recordFightWin). Remote Battle.StartTrainer, docs/systeme/Trainer.md.
	Trainer = { displayName = "Trainer Battle", rewards = true },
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
--- gilt bei einer Niederlage als aufgegeben: keine Belohnung (seit 19.12.2026 zählt ein Sieg ohne Tippen als Sieg,
--- ausser im Boss-Raid mit mehreren Spielern). Gilt erst, wenn der Kampf mindestens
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
	--- HP per player, relative to the mean HP of all allied dinosaurs.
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

--- The normal attack rotates between active players. The native raid unit
--- has aoeSpecial enabled so each player can block its special separately.
Battle.bossRaid = {
	minPlayers = 2,
	maxPlayers = 4,
	--- Scale health with party DPS and compensate for focused hits being
	--- shared among more players. The power bonus starts at three players.
	hpPerExtraPlayer = 1,
	attackPerExtraPlayer = 0.10,
	targetDurationSeconds = { min = 55, max = 90 },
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
			id = "CinderKing",
			displayName = "Cinder King",
			modelDinoId = "TyrannosaurusRex",
			modelScale = 4,
			hpFactor = 4.6,
			attackFactor = 0.97,
			defenseFactor = 0.95,
			speed = 88,
			tags = { "Land", "Kreide", "Fleischfresser", "Riese" },
			special = {
				id = "CalderaBurst",
				name = "Caldera Burst",
				description = "A volcanic blast hits every active dinosaur.",
				power = 2.55,
				type = "Strike",
				params = {},
			},
			chargeSeconds = 8,
			skill = 0.52,
		},
		{
			id = "Frostveil",
			displayName = "Frostveil",
			modelDinoId = "Spinosaurus",
			modelScale = 4,
			hpFactor = 4.70,
			attackFactor = 0.98,
			defenseFactor = 1.00,
			speed = 89,
			tags = { "Land", "Wasser", "Kreide", "Fleischfresser", "Riese" },
			special = {
				id = "GlacialCollapse",
				name = "Glacial Collapse",
				description = "Shattering ice hits the party and slows attacks for four seconds.",
				power = 2.40,
				type = "Slow",
				params = { pct = 0.25, duration = 4 },
			},
			chargeSeconds = 8.2,
			skill = 0.60,
		},
		{
			id = "Stormhorn",
			displayName = "Stormhorn",
			modelDinoId = "Triceratops",
			modelScale = 4,
			hpFactor = 4.90,
			attackFactor = 1.00,
			defenseFactor = 1.02,
			speed = 90,
			tags = { "Land", "Kreide", "Riese" },
			special = {
				id = "TempestNova",
				name = "Tempest Nova",
				description = "A lightning surge strikes and briefly stuns the whole party.",
				power = 2.35,
				type = "Stun",
				params = { duration = 0.70 },
			},
			chargeSeconds = 7.9,
			skill = 0.62,
		},
	} :: { BossDef },
}

function Battle.getBoss(id: string): BossDef?
	for _, boss in Battle.bossRaid.bosses do
		if boss.id == id then
			return boss
		end
	end
	return Battle.eventBosses[id]
end

--[[
	21.12.2026 Weihnachts-Event: Bosse, die NUR ein Event ruft (ChristmasBossService). Nicht in bossRaid.bosses, darum nie
	in der normalen Raid-Lobby und nie als Zufalls-Boss. Unterschiede zu einem Raid-Boss:
	event = true          schon ab 1 Spieler (dann Angriff × soloAttack), eigene Belohnung statt Raid-Belohnung
	fightSeconds          Boss-Leben = so viele Sekunden geschätzter Schaden der Gruppe (statt hpFactor)
	specials              Attacken der Reihe nach, superSpecial = eigene Super (Engine.startCombo/startSuper)
	enrageSeconds         eigener Beginn der Raserei
	Die Werte beziehen sich auf den stärksten Mitspieler der Gruppe, alle anderen kämpfen gleich stark mit
	(Fighters.levelParty).
]]
Battle.eventBosses = {
	SantaClausRex = {
		id = "SantaClausRex",
		displayName = "Santa Claus Rex",
		modelDinoId = "TyrannosaurusRex",
		modelScale = 4,
		event = true,
		hpFactor = 6, -- nur Ersatz, siehe fightSeconds
		-- 21.12.2026 (Wunsch des Nutzers: noch ein bisschen stärker): vorher 0.85, 88, 0.7 und skill 0.52
		attackFactor = 0.97,
		defenseFactor = 1,
		fightSeconds = 102,
		soloAttack = 0.77,
		-- 22.12.2026 (Wahl des Nutzers, Option 2): Treffer nehmen einen festen Teil vom Leben des getroffenen Dinos, je
		-- nach Anzahl Spieler in der Gruppe (1 bis 4). Vorher zählte der Durchschnitt des Teams, ein starker Dino gewann
		-- darum fast allein. Schwächungen, Buffs, Blocks und Raserei wirken weiter. Gerechnet in Engine.percentHit.
		-- 22.12.2026 (Wunsch des Nutzers: rund 80 % Siege): in der Simulation (gut spielendes Team) auf 80 % eingestellt.
		-- Sehr empfindlich: 5 % mehr Schaden senken die Siege um 20 bis 40 Punkte.
		percentNormal = { 0.0387, 0.0713, 0.0979, 0.1198 },
		percentSpecial = { 0.1222, 0.1404, 0.1414, 0.1459 }, -- ungeblockte Spezial mit mittlerer Stärke
		smallTeam = { 1.85, 1.28, 1 }, -- Zuschlag auf den Prozent-Schaden bei nur 1 oder 2 Dinos im Team
		hpShare = { 0.8, 0.8, 0.85, 0.9 }, -- Anteil des Lebens aus fightSeconds
		speed = 88,
		enrageSeconds = 130,
		tags = { "Land", "Kreide", "Fleischfresser", "Riese" },
		special = {
			id = "PresentRain",
			name = "Present Rain",
			description = "Exploding presents fall from the sky.",
			power = 2.2,
			type = "MultiHit",
			params = { hits = 3 },
		},
		specials = {
			{ id = "PresentRain", name = "Present Rain", power = 2.2, type = "MultiHit", params = { hits = 3 } },
			{ id = "BlizzardBreath", name = "Blizzard Breath", power = 1.8, type = "Stun", params = { duration = 1.2 } },
			{ id = "CandyCaneSlam", name = "Candy Cane Slam", power = 2.5, type = "Strike", params = {} },
		},
		superSpecial = { id = "SleighRide", name = "Sleigh Ride", power = 1.4, type = "Strike", params = {} },
		chargeSeconds = 8,
		skill = 0.57,
	},
} :: { [string]: any }

--[[
	22.12.2026 (Wunsch des Nutzers): der Boss der Drachenwelt, GENAU so schwer wie Santa Claus Rex. Darum eine Kopie seiner
	Werte: nur Name, Aussehen und die Namen der Attacken sind anders (gleiche Art, Stärke und Reihenfolge). Wer oben an Santa
	etwas ändert, ändert beide. Für die Drachenwelt ist keine Umrechnung nötig: Leben, Angriff und Verteidigung kommen aus
	dem Team (Fighters.levelParty), der Schaden am Team ist ein Anteil vom Leben des getroffenen Tieres.
]]
do
	local santa = Battle.eventBosses.SantaClausRex
	local krampus = table.clone(santa)
	krampus.id = "KrampusDragon"
	krampus.displayName = "Krampus Dragon King"
	krampus.modelDinoId = "Dragon_Deinosuchus" -- Blackgate, der Grundkörper (Aussehen: Raids/KrampusForm)
	local looks = { { "CoalRain", "Coal Rain" }, { "FrostfireBreath", "Frostfire Breath" }, { "ChainSlam", "Chain Slam" } }
	krampus.specials = {}
	for i, attack in santa.specials do
		local copy = table.clone(attack)
		copy.id, copy.name = looks[i][1], looks[i][2]
		krampus.specials[i] = copy
	end
	krampus.special = table.clone(santa.special)
	krampus.special.id, krampus.special.name = "CoalRain", "Coal Rain"
	krampus.special.description = "Burning coal falls from the sky."
	krampus.superSpecial = table.clone(santa.superSpecial)
	krampus.superSpecial.id, krampus.superSpecial.name = "IntoTheBasket", "Into The Basket"
	Battle.eventBosses.KrampusDragon = krampus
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
	unknown = "That didn't work. Please try again.",
	rateLimited = "Not so fast! Please wait a moment.",
	invalidArgument = "Invalid request.",
	internalError = "Something went wrong. Please try again.",
	notLoaded = "Your save is not loaded yet. Please wait a moment.",
	playerLeft = "The player is no longer on the server.",
	invalidMode = "This battle mode does not exist.",

	-- Team-Prüfung beim Kampfstart
	notEnoughDinos = "You need at least %d dinos to fight. Open eggs first.", -- Eier statt Packs 09.12.2026
	teamIncomplete = "Your team needs exactly %d dinos. Build it in the team selection.",
	teamDinoMissing = "A dino in your team no longer belongs to you. Build your team again.",
	teamDinoVaulted = "This dino is in the vault until its era is open again.",
	teamDinoInTrade = "A dino in your team is in a trade right now. Wait until the trade is done.",
	teamDinoInvalid = "A dino in your team can't fight. Build your team again.",
	teamDuplicate = "A dino can only be in the team once.",
	tradeBusy = "Your trade is being finished. Try again in a moment.",

	-- Team-Auswahl
	teamTooMany = "A team has at most %d dinos.",
	teamNotOwned = "You don't own this dino.",
	teamLockedInBattle = "You can't change your team during a battle.",
	teamLockedInTrade = "You can't change your team during a trade.",
	teamSaved = "Team saved.",

	-- Kampfstart / Suche
	alreadyInBattle = "You are already in a battle.",
	alreadyQueued = "You are already looking for an opponent.",
	notQueued = "You are not looking for an opponent right now.",
	queueDisabled = "Matchmaking is not available right now.",
	queueJoined = "Looking for an opponent …",
	queueLeft = "Search cancelled.",
	queueCooldown = "You just gave up. Wait %d more seconds.",
	startFailed = "The battle could not be started.",

	-- Freundeskampf
	inviteSelf = "You can't challenge yourself.",
	inviteTargetNotFound = "This player is no longer on the server.",
	inviteTargetBusy = "%s is in a battle right now.",
	inviteAlreadySent = "You already have an open challenge.",
	inviteSent = "Challenge sent to %s.",
	inviteNotFound = "This challenge no longer exists.",
	inviteDeclined = "%s declined your challenge.",
	inviteExpired = "The challenge has expired.",
	inviteCancelled = "The challenge was withdrawn.",
	inviteBlocked = "Wait a moment before you challenge %s again.",
	invitesDisabled = "%s is not accepting challenges right now.",
	invitesOn = "You accept challenges again.",
	invitesOff = "You no longer accept challenges.",

	-- Boss-Raid
	raidJoined = "You are in the raid waiting room.",
	raidLeft = "You left the raid waiting room.",
	raidFull = "The raid waiting room is full.",
	raidAlreadyJoined = "You are already in the raid waiting room.",
	raidNotJoined = "You are not in the raid waiting room.",
	raidPlayerCount = "A boss raid needs %d to %d players.",
	raidNoBoss = "This boss does not exist.",

	-- Kampfende
	opponentLeft = "Your opponent left the battle. You win!",
	aborted = "The battle was cancelled. Nothing was counted.",
	-- Keine Belohnung (Sieg zählt trotzdem), siehe Battle.forfeitReward / Battle.afk / Battle.dailyLimits
	opponentLeftNoReward = "Your opponent gave up. The win counts, but the battle was too short for a reward or you dealt no damage.",
	afkLoss = "You didn't tap during the battle. That counts as giving up.",
	opponentAfk = "Your opponent didn't tap. You win!",
	limitOpponent = "You already got enough rewards against this opponent today. The result counts but brings nothing more.",
	limitBot = "Daily limit for rewards from bot battles reached. The result counts but brings nothing more.",
	limitRaid = "Daily limit for rewards from boss raids reached. The result counts but brings nothing more.",

	-- Trainer-Kampf (Eier statt Packs 09.12.2026, Remote StartTrainer, Notice-Codes)
	trainerUnknown = "This trainer does not exist.",
	trainerAgeLocked = "This era is still locked. Defeat the boss before it first.",
	trainerNotNext = "Defeat the trainers before this one first.",
	trainerAllDone = "You have defeated all trainers and the boss of this era.",
	--- 13.12.2026: Trainer eines anderen Zeitalters (%s = Zeitalter des Trainers)
	trainerWrongAge = "You can only challenge this trainer in %s. Use the Travel sign to get there.",
	trainerBusyDraw = "Wait until your egg is open. Stop Auto Open, then you can fight.",
	trainerBusyTrade = "You can't fight during a trade.",
	trainerStarted = "Battle against %s begins!",
	trainerWon = "%s defeated!",
	trainerBossWon = "%s defeated! The next era is open.",
	trainerFinalBossWon = "%s defeated! You have mastered all eras.",
	trainerLost = "%s was too strong. Train your team and try again.",

	-- Siegesanimation
	animationUnknown = "This victory animation does not exist.",
	animationSaved = "Victory animation saved.",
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
