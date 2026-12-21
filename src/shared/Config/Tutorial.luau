--!strict
--[[
	Tutorial.luau – Neuer-Spieler-Weg: Schritte, Texte, Zeiten, Anzeige, Belohnung.

	Nicht in Config/init.luau eingetragen (Konfliktregel), direkt laden:
	    local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)

	Benutzt von:
	    Server: src/server/Services/TutorialService (prüft und speichert den Fortschritt, vergibt die Belohnung)
	    Client: src/client/Controllers/TutorialController (Tafel, Pfeil am Boden, Abschluss-Fenster)
	Doku: docs/systeme/Tutorial.md

	Fortschritt im Spielstand (profile.tutorial): step = Anzahl erledigter Schritte (0 .. #steps),
	completed = fertig oder übersprungen (danach nie wieder anzeigen), flags = siehe `flags`.

	Neuer Ablauf 13.12.2026 (Wunsch des Nutzers):
	    1. Walk    zum ersten Ei laufen (Pfeil am Boden + schwebender Pfeil über dem Ei)
	    2. Eggs    3 Eier öffnen
	    3. Team    Kampf-Team mit 3 Dinos füllen
	    4. Battle  zum Kampf-Terminal laufen (Pfeil) und den ersten Kampf GEWINNEN
	    5. Park    mindestens einen Dino im eigenen Park ausstellen (16.12.2026)
	    Danach Fenster "Du hast das Tutorial geschafft!" mit Startbelohnung 2× Glück für 15 Minuten (`reward`).
	Überspringen gibt keine Belohnung.

	Alle Zahlen sind offene Standardwerte.
]]

local Tutorial = {}

--- Hauptschalter. false: der Client zeigt nichts, der Server meldet `enabled = false`.
Tutorial.enabled = true

--- Darf der Spieler das Tutorial überspringen? (Knopf "Überspringen", dann ohne Belohnung)
Tutorial.allowSkip = true

---------------------------------------------------------------------------
-- Schritte (Reihenfolge = Ablauf)
---------------------------------------------------------------------------
--[[
	`id` bestimmt die Prüfung auf dem Server (TutorialService, CONDITIONS) und die Anzeige im Client:
	    Walk    Spieler stand beim Ei `egg` (Server prüft den Abstand zum Kauf-Punkt "EggPrompt", höchstens
	            Tutorial.server.walkRadius) oder hat schon ein Ei geöffnet bzw. gekämpft (alter Spielstand)
	    Eggs    mindestens `count` Eier geöffnet (profile.stats.totalDraws, jedes Ei zählt, auch Triple Open)
	    Team    volles Kampf-Team (Config.Battle.teamSize, Standard 3)
	    Battle  ein Kampf GEWONNEN (BattleService.BattleEnded mit won = true, oder Kampfbilanz: Siege > 0)
	Eine neue id ohne Server-Prüfung zählt nur auf Meldung des Clients (Tutorial.Advance).

	`family` = Farbe der Tafel (UIStyle/Theme.families, 4 Farben Blau/Grün/Bernstein/Rot), `icon` = Bild aus
	Config/UiIcons. `target` = wohin der Pfeil am Boden zeigt: "egg" (Kauf-Punkt des Eis `egg`) oder "zone:<Name>"
	(Lobby-Zone, z. B. Kampf-Terminal "Battle"). Ohne `target` kein Pfeil.
]]
Tutorial.steps = {
	{
		id = "Walk",
		family = "green",
		icon = "egg",
		target = "egg",
		--- Erstes Ei (Config/Eggs.luau), mit dem Startgeld bezahlbar. Der Pfeil zeigt zum nächsten Kauf-Punkt dieses Eis.
		egg = "Trias_1",
		text = {
			title = "Run to the first egg",
			body = "Welcome! Follow the glowing arrow on the ground to the first egg.",
			guideLabel = "Your first egg",
			chip = "Follow the arrow to the first egg!",
		},
	},
	{
		id = "Eggs",
		family = "amber",
		icon = "eggHatch",
		target = "egg",
		egg = "Trias_1",
		--- So viele Eier muss der Spieler öffnen.
		count = 3,
		text = {
			title = "Open 3 eggs",
			body = "Press \"Open\" at the egg (PC: key E). Every egg gives you a dino.",
			progress = "Eggs opened %d/%d",
			guideLabel = "Open eggs here",
			-- Kein Knopf "Ei öffnen" mehr (14.12.2026, Wunsch des Nutzers): er öffnete das alte Portal-Fenster.
			-- Eier öffnet man direkt am Ei auf der Tribüne.
			chip = "Open eggs: %d/%d",
		},
	},
	{
		id = "Team",
		family = "blue",
		icon = "team",
		text = {
			title = "Build your team",
			body = "Put 3 dinos in your battle team. The order is the order in battle.",
			needMore = "You need 3 dinos for a team. Open %d more egg(s).",
			progress = "In the team %d/%d",
			actionOpen = "Open team",
			actionSuggest = "Suggestion",
			suggestDone = "Team set: your strongest dinos.",
			suggestFailed = "The team could not be set.",
			suggestTooFew = "You don't have enough dinos for a team yet.",
			chip = "Put 3 dinos in your team.",
		},
	},
	{
		id = "Battle",
		family = "progress",
		icon = "battle",
		target = "zone:Battle",
		--- Erster Kampf = Trainer 1 von Trias (Config/Trainers.luau, Battle.StartTrainer(age, step);
		--- Client: BattleUIController.openTrainer(age)). Beim Kampf-Terminal öffnet sich das Kampf-Fenster von selbst.
		trainer = { age = "Trias", step = 1 },
		text = {
			title = "Win your first battle",
			body = "Run to the battle terminal and tap \"Fight\" at \"Trainer 1\". Win the battle!",
			lost = "Close! Try again right away, Trainer 1 is waiting for you.",
			--- Nur, wenn der Spieler stattdessen die 1v1-Suche startet.
			searching = "Looking for an opponent ... It starts in a moment!",
			teamMissing = "Your team is not complete. Put 3 dinos in your team first.",
			guideLabel = "Battle Terminal",
			action = "Open battle",
			actionTeam = "Open team",
			chip = "Tap \"Fight\" at \"Trainer 1\".",
			--- Kurzer Hinweis beim Kampfbeginn. 13.12.2026: aus, im ersten Kampf erklärt jetzt der Kampf-Trainer
			--- (Tutorial.battleCoach) Angriff, Blocken und Super Schritt für Schritt.
			battleTip = "",
		},
	},
	-- 16.12.2026 (Wunsch des Nutzers): nach dem ersten Trainer den Park erklären (fertig: 1 Dino ausgestellt).
	{
		id = "Park",
		family = "green",
		icon = "park",
		text = {
			title = "Show off your best dinos",
			body = "Display your craziest dinos in the park! Other players visit it and give thumbs up, and the best parks get on the leaderboard. Tap \"Pick best\".",
			action = "Display dinos",
			actionVisit = "View park",
			chip = "Display a dino in the park.",
		},
	},
}

---------------------------------------------------------------------------
-- Kampf-Trainer im ersten Kampf (13.12.2026, Wunsch des Nutzers)
---------------------------------------------------------------------------
--[[
	"Im Kampf noch zeigen, wie alles funktioniert": erst die normale Attacke (Kreise 1, 2, 3 … im richtigen Moment
	tippen), dann Blocken (Taste Q), dann die Super (Taste R). Im ersten Kampf lädt die Super schneller.

	Server (BattleService.startBattle): gilt für einen Trainer-Kampf, solange der Spieler beim Tutorial-Schritt
	"Battle" ist und noch keinen Kampf beendet hat (TutorialService.isFirstBattle). Dann lädt seine Super-Leiste
	× superChargeMultiplier (Engine.setSuperGain), und Battle.Started meldet coach = true.
	Client (BattleUIController/Coach.luau): Tafel rechts in der Kampf-Ansicht mit den drei Lektionen nacheinander.
	  attack  bis attackRatings Kreise bewertet sind (egal wie gut)
	  block   bis der Spieler einmal geblockt hat oder eine Vorwarnung vorbei ist; kommt blockWaitSeconds lang
	          keine Vorwarnung, geht es trotzdem weiter
	  super   wartet, bis die Leiste voll ist, dann "Jetzt drücken"; fertig, sobald die Super ausgelöst ist
	Danach kurz text.done, dann verschwindet die Tafel.
]]
Tutorial.battleCoach = {
	enabled = true,
	--- Ladetempo der Super im ersten Kampf (1 = normal; Perfekt gibt sonst 10, Gut 5 von 100).
	superChargeMultiplier = 3,
	attackRatings = 3,
	blockWaitSeconds = 20,
	--- Nach dem Ende einer Vorwarnung so lange warten, bevor die nächste Lektion kommt (Ergebnis lesen).
	afterBlockSeconds = 1.6,
	--- Lob nach einer Lektion und Schluss-Text so lange zeigen.
	praiseSeconds = 1.4,
	doneSeconds = 3.5,
	text = {
		header = "KAMPF-TRAINING",
		stepOf = "%d/3",
		attackTitle = "Attack",
		attackBody = "Circles with 1, 2, 3 … appear. Tap each circle when the ring touches it!",
		attackKeys = "PC: click or space bar",
		attackProgress = "Kreise %d/%d",
		blockTitle = "Blocking",
		blockBody = "If the enemy glows red, its special attack is coming. Press BLOCK!",
		blockNow = "BLOCK NOW!",
		blockKeys = "PC: key Q",
		superTitle = "Super",
		superBody = "Good hits fill your super bar. When it is full, press SUPER!",
		superNow = "Your super is full! Press SUPER!",
		superKeys = "PC: key R",
		praise = "Well done!",
		blockMissed = "Almost! Next time exactly at the impact.",
		done = "Great! Now win the battle!",
	},
}

--- Flags im Spielstand (profile.tutorial.flags), nur Buchstaben, Ziffern, Unterstrich.
Tutorial.flags = {
	--- Spieler hat übersprungen.
	skipped = "skipped",
	--- Spieler hat alle Schritte geschafft.
	finished = "finished",
	--- Alter Spielstand: alle Schritte waren schon erfüllt (z. B. Kampfbilanz > 0), kein Tutorial gezeigt.
	autoCompleted = "autoCompleted",
	--- 13.12.2026: Startbelohnung vergeben (genau einmal pro Spieler).
	rewardGranted = "rewardGranted",
}

---------------------------------------------------------------------------
-- Belohnung (13.12.2026, Wunsch des Nutzers: "2× Glück für die nächsten 15 Minuten, dann will man auch spielen")
---------------------------------------------------------------------------
--[[
	Nur der Server vergibt sie, genau einmal (Flag `rewardGranted`), nur bei "finished" (nicht beim Überspringen und
	nicht bei alten Spielständen "autoCompleted"). Sie ist ein Glückstrank-Eintrag im Spielstand
	(profile.potions[potionId].expiresAt, Data.addPotionTime): zählt in Luck.compute wie ein Glückstrank ×2 (auch mit
	Luck.onlyPurchasedLuck), läuft ein Trank schon, verlängert sich die Zeit. Das HUD zeigt dann "×2" beim Glück.
]]
Tutorial.reward = {
	enabled = true,
	--- Trank-ID im Spielstand (Config/Luck.luau potion.potionIds bzw. potionTiers; "LuckPotion" = ×2).
	potionId = "LuckPotion",
	seconds = 15 * 60,
	--- Nur Anzeige (der Faktor kommt aus Config/Luck.luau).
	multiplierText = "2×",
}

---------------------------------------------------------------------------
-- Server
---------------------------------------------------------------------------
Tutorial.server = {
	--- Anfragen pro Sekunde und Spieler (Net.rateLimit, Burst = 2x).
	rateLimits = {
		getState = 1,
		advance = 2,
		skip = 0.5,
	},
	--- Schritt Walk: so nah (Studs) muss die Figur am Kauf-Punkt des Eis stehen (Server-Prüfung).
	walkRadius = 24,
}

--[[
	Fairer erster Kampf (seit Fehler-Runde C in MatchmakingService angeschlossen):
	Gilt nur für die 1v1-Suche. Der Trainer-Kampf des Tutorials (Trias Trainer 1) hat sein eigenes, leichtes
	Bot-Team und Können aus Config/Trainers.luau.
	TutorialService.getFirstBattleSettings(player) liefert diese Werte, solange der Spieler beim Schritt
	"Battle" ist und noch keinen Kampf beendet hat (nur der ERSTE Kampf). MatchmakingService: Bot schon nach
	`botWaitSeconds` statt nach Config.Matchmaking.bot.waitSeconds, Bot-Team-Stärke x `strengthFactor`
	(ohne Zufalls-Streuung), Bot-Können `skill` (0..1), bei `preferBot` kein echter Gegner.
	`enabled = false` schaltet alles ab (normale Suche). Siehe docs/systeme/Tutorial.md, Matchmaking.md.
]]
Tutorial.firstBattle = {
	enabled = true,
	botWaitSeconds = 5,
	strengthFactor = 0.85,
	skill = 0.3,
	preferBot = true,
}

---------------------------------------------------------------------------
-- Client: Zeiten
---------------------------------------------------------------------------
Tutorial.timing = {
	--- Wartezeit nach dem Start, bevor der Client den Stand abfragt (Lobby und Figur laden).
	startDelaySeconds = 3,
	--- Abfrage des Stands: Versuche und Abstand (der Spielstand lädt evtl. noch).
	stateAttempts = 10,
	stateRetrySeconds = 3,
	--- Takt für "Fenster offen?" und Fortschritts-Prüfung.
	pollSeconds = 0.4,
	--- Gleiche Fortschritts-Meldung (Advance) frühestens wieder nach so vielen Sekunden.
	advanceRetrySeconds = 2,
	--- Hinweis beim Kampfbeginn so lange zeigen.
	battleTipSeconds = 7,
	--- Aufleuchten der Tafel nach einem geschafften Schritt.
	flashSeconds = 1.2,
}

---------------------------------------------------------------------------
-- Client: Anzeige (virtuelle Pixel wie UIStyle/Kit, skaliert mit Kit.getScale)
---------------------------------------------------------------------------
Tutorial.ui = {
	--- DisplayOrder des Tutorial-ScreenGui: über dem HUD (10), unter den offenen Menüs (16), Zieh-UI (20), Kampf (30).
	displayOrder = 15,
	--- Beim Hinweis zum Kampfbeginn kurz über der Kampf-Ansicht (32), unter den Kampf-Popups (35).
	battleTipDisplayOrder = 34,
	-- Lage der Tafel rechts mittig; darf HUD-Leisten, Sprung-Knopf (Handy) und Fenster nicht verdecken.
	panelAnchor = Vector2.new(1, 0.5),
	panelPosition = UDim2.new(1, -16, 0.45, 0),
	panelWidth = 300,
	panelWidthCompact = 250,
	--- 15.12.2026 (Wunsch des Nutzers): Tafel auf dem Handy (Touch) viel kleiner, als UIScale auf der ganzen Tafel.
	panelScaleTouch = 0.62,
	--- Handy: Tafel oben rechts UNTER dem Knopf "GRATIS" (FreeDinoController: rechts, Mitte bei 0.19 der Höhe,
	--- 54 hoch), sonst liegen beide übereinander. Anker oben rechts, damit die Tafel nach unten wächst.
	panelAnchorTouch = Vector2.new(1, 0),
	panelPositionTouch = UDim2.new(1, -16, 0.19, 35),
	-- Kurz-Hinweis (Chip) oben links, solange ein Fenster offen ist; nicht klickbar.
	chipAnchor = Vector2.new(0, 0),
	chipPosition = UDim2.new(0, 12, 0, 8),
	chipMaxWidth = 340,
	-- Kampf-Hinweis oben Mitte, darf die Kombo-Kreise nicht verdecken (nicht klickbar).
	tipAnchor = Vector2.new(0.5, 0),
	tipPosition = UDim2.new(0.5, 0, 0.16, 0),
	tipWidth = 460,
	--- Abschluss-Fenster (klein, in der Mitte).
	doneSize = Vector2.new(460, 320),
}

---------------------------------------------------------------------------
-- Client: Pfeil am Boden und schwebender Pfeil über dem Ziel (13.12.2026)
---------------------------------------------------------------------------
Tutorial.arrow = {
	--- Farbe der Pfeile. 13.12.2026 (Wunsch des Nutzers): Türkis statt Gelb, auf dem sandfarbenen Boden gut sichtbar.
	color = Color3.fromRGB(40, 205, 255),
	--- Abstand der Pfeil-Spitzen auf dem Weg (Studs) und höchstens so viele.
	spacing = 4,
	maxChevrons = 60,
	--- Grösse einer Pfeil-Spitze (Schenkel-Länge, Breite) in Studs.
	chevronLength = 2.6,
	chevronWidth = 0.6,
	--[[
		Feste Wege je Ziel (statt Pathfinding, 13.12.2026, Wunsch des Nutzers): Punkte auf Bodenhöhe für die Lobby bei
		Z = 0; die anderen Lobbys liegen je lobbyStride Studs weiter (Z -4000, -8000, ...). Der Pfeil steigt dort ein,
		wo der Rest am kürzesten ist, und läuft dann die Punkte ab bis zum Ziel. Platz y 0, Ei-Tribüne (TierDeck1) y 7,
		Treppe links (Stair1) von z -66 (unten) bis z -78 (oben). Das Portal in der Mitte wird links (x -26) umgangen.
	]]
	lobbyStride = 4000,
	routes = {
		-- zum ersten Ei: Platz -> Treppe hoch -> auf der Tribüne nach links rüber
		["egg:Trias_1"] = {
			Vector3.new(-10, 0, 40),
			Vector3.new(-26, 0, 22),
			Vector3.new(-26, 0, -36),
			Vector3.new(-16, 0.2, -59),
			Vector3.new(-16, 0.2, -65.5),
			Vector3.new(-17.3, 7, -78),
			Vector3.new(-24, 7, -80.5),
			Vector3.new(-34, 7, -78.5),
			Vector3.new(-44, 7, -75),
			Vector3.new(-54, 7, -70.5),
		},
		-- zum Kampf-Terminal: von der Tribüne die Treppe runter, dann gerade links am Portal vorbei
		["zone:Battle"] = {
			Vector3.new(-54, 7, -70.5),
			Vector3.new(-44, 7, -75),
			Vector3.new(-34, 7, -78.5),
			Vector3.new(-24, 7, -80.5),
			Vector3.new(-17.3, 7, -78),
			Vector3.new(-16, 0.2, -65.5),
			Vector3.new(-16, 0.2, -59),
			Vector3.new(-26, 0, -36),
			Vector3.new(-26, 0, 22),
			Vector3.new(-10, 0, 40),
		},
		-- 21.12.2026: zum Reise-Schild (nach dem ersten Boss): vom Kampf-Terminal rechts am Sockel vorbei
		["zone:Travel"] = {
			Vector3.new(0, 0, 42),
			Vector3.new(0, 0, 29),
			Vector3.new(16, 0, 22),
			Vector3.new(25, 0, 14),
			Vector3.new(26, 0, -14),
		},
		-- dasselbe Ziel, wenn man nördlich davon steht (Ei-Tribüne, Spawn): Treppe runter, um die Pflanzkübel
		["zone:Travel@nord"] = {
			Vector3.new(-54, 7, -70.5),
			Vector3.new(-44, 7, -75),
			Vector3.new(-34, 7, -78.5),
			Vector3.new(-24, 7, -80.5),
			Vector3.new(-17.3, 7, -78),
			Vector3.new(-16, 0.2, -65.5),
			Vector3.new(-16, 0.2, -59),
			Vector3.new(0, 0, -47),
			Vector3.new(15, 0, -42),
		},
	},
	--- Lauflicht: Wellen pro Sekunde, Versatz je Spitze.
	waveSpeed = 2.2,
	waveStep = 0.28,
	--- Weg neu berechnen, wenn die Figur so weit gelaufen ist oder spätestens nach so vielen Sekunden.
	recomputeDistance = 6,
	recomputeSeconds = 2,
	--- Unter dieser Entfernung zum Ziel nur noch der schwebende Pfeil (kein Weg am Boden).
	hidePathDistance = 10,
	--- Schwebender Pfeil: Höhe über dem Ziel, Auf-und-ab (Studs) und Tempo.
	beaconHeight = 9,
	beaconBob = 1.2,
	beaconBobSpeed = 2.4,
}

---------------------------------------------------------------------------
-- Client: Sounds (Schlüssel aus Config/Sounds.luau, "" = still)
---------------------------------------------------------------------------
Tutorial.sounds = {
	stepDone = "reward",
	finished = "reward",
}

---------------------------------------------------------------------------
-- Client: allgemeine Texte
---------------------------------------------------------------------------
Tutorial.text = {
	header = "TUTORIAL",
	stepOf = "Step %d of %d",
	skip = "Skip",
	skipConfirm = "Really skip the tutorial? Then you get no starting reward, and it won't come back.",
	skipYes = "Skip",
	skipNo = "Keep learning",
	skipped = "Tutorial skipped. Have fun!",
	--- Hinweis auf die Belohnung unten in der Tafel. %s = Faktor ("2×"), %d = Minuten.
	rewardHint = "Reward: %s luck for %d min.",
	distance = "%d m",
	doneTitle = "DONE!",
	doneHeadline = "You completed the tutorial!",
	doneBody = "Your starting reward runs from now:",
	doneReward = "%s LUCK",
	doneRewardSub = "for %d minutes",
	doneNoReward = "Defeat the trainers to open new eggs!",
	doneButton = "Let's go",
	notAvailable = "That's not possible right now. Try again in a moment.",
}

return Tutorial
