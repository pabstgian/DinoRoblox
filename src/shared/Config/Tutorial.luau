--!strict
--[[
	Tutorial.luau – Neuer-Spieler-Weg: Schritte, Texte, Zeiten, Anzeige.

	Nicht in Config/init.luau eingetragen (Konfliktregel), direkt laden:
	    local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)

	Benutzt von:
	    Server: src/server/Services/TutorialService (prüft und speichert den Fortschritt)
	    Client: src/client/Controllers/TutorialController (zeigt Hinweise, Pfeile, Knöpfe)
	Doku: docs/systeme/Tutorial.md

	Fortschritt im Spielstand (profile.tutorial): step = Anzahl erledigter Schritte (0 .. #steps),
	completed = fertig oder übersprungen (danach nie wieder anzeigen), flags = siehe `flags`.
	Das Tutorial vergibt nichts von Wert.

	Alle Zahlen sind offene Standardwerte.
]]

local Tutorial = {}

--- Hauptschalter. false: der Client zeigt nichts, der Server meldet `enabled = false`.
Tutorial.enabled = true

--- Darf der Spieler das Tutorial überspringen? (Knopf "Überspringen")
Tutorial.allowSkip = true

---------------------------------------------------------------------------
-- Schritte (Reihenfolge = Ablauf)
---------------------------------------------------------------------------
--[[
	`id` bestimmt die Prüfung auf dem Server (TutorialService, CONDITIONS) und die Anzeige im Client:
	    Draw    mindestens 1 Dino im Inventar
	    Team    volles Kampf-Team (Config.Battle.teamSize, Standard 3)
	    Battle  ein Kampf beendet (nicht abgebrochen) oder Kampfbilanz > 0
	Eine neue id ohne Server-Prüfung zählt nur auf Meldung des Clients (Tutorial.Advance).

	Eier statt Packs 09.12.2026: Dinos gibt es nur noch aus Eiern (kein Gratis-Ziehen am Portal). Draw und Team
	zeigen auf den Eier-Shop (Lobby-Zone "Shop"), das erste Ei ist `egg` (Trias_1, mit dem Startgeld
	Eggs.startCoins bezahlbar). Der Battle-Schritt zeigt auf Trainer 1 von Trias (`trainer`, Remote
	Battle.StartTrainer). Jeder beendete Kampf zählt, auch die 1v1-Suche.
]]
Tutorial.steps = {
	{
		id = "Draw",
		--- Lobby-Zone für den Wegweiser-Pfeil (LobbyController.setGuide). Eier statt Packs 09.12.2026: Eier-Shop.
		zone = "Shop",
		--- Zeitalter für den Knopf (DrawUIController.open(portal) = Eier-Reiter dieses Zeitalters).
		portal = "Trias",
		--- Eier statt Packs 09.12.2026: erstes Ei (Config/Eggs.luau), mit dem Startgeld bezahlbar.
		egg = "Trias_1",
		text = {
			title = "Dein erstes Ei",
			body = "Willkommen! Folge dem gelben Pfeil zum Eier-Shop und öffne mit deinen Münzen dein erstes Ei.",
			guideLabel = "Hier öffnest du dein erstes Ei!",
			action = "Eier öffnen",
			chip = "Wähle ein Ei und tipp auf «Öffnen»!",
		},
	},
	{
		id = "Team",
		--- Solange zu wenige Dinos da sind, zeigt der Pfeil wieder zum Eier-Shop (Eier statt Packs 09.12.2026).
		zone = "Shop",
		portal = "Trias",
		egg = "Trias_1",
		text = {
			title = "Dein Team",
			body = "Stell jetzt dein Team aus 3 Dinos zusammen. Die Reihenfolge ist die Reihenfolge im Kampf.",
			needMoreOne = "Für ein Team brauchst du 3 Dinos. Öffne noch 1 Ei.",
			needMoreMany = "Für ein Team brauchst du 3 Dinos. Öffne noch %d Eier.",
			progress = "%d / %d Dinos",
			guideLabel = "Hier öffnest du weitere Eier!",
			actionDraw = "Eier öffnen",
			actionOpen = "Team öffnen",
			actionSuggest = "Vorschlag übernehmen",
			suggestDone = "Team gesetzt: deine stärksten Dinos.",
			suggestFailed = "Das Team konnte nicht gesetzt werden.",
			suggestTooFew = "Du hast noch zu wenige Dinos für ein Team.",
			chip = "Wähle 3 Dinos für dein Team.",
			chipDraw = "Öffne weitere Eier für dein Team.",
		},
	},
	{
		id = "Battle",
		zone = "Battle",
		--- Eier statt Packs 09.12.2026: erster Kampf = Trainer 1 von Trias (Config/Trainers.luau,
		--- Battle.StartTrainer(age, step); Client: BattleUIController.openTrainer(age)).
		trainer = { age = "Trias", step = 1 },
		text = {
			title = "Dein erster Kampf",
			body = "Geh zur Kampf-Arena und tipp bei «Trainer 1» auf «Kämpfen». Im Kampf tippst du die leuchtenden Kreise im richtigen Moment.",
			--- Nur, wenn der Spieler stattdessen die 1v1-Suche startet.
			searching = "Gegner wird gesucht ... Gleich geht es los!",
			teamMissing = "Dein Team ist nicht vollständig. Setz zuerst 3 Dinos ins Team.",
			guideLabel = "Hier startest du deinen ersten Kampf!",
			action = "Kampf öffnen",
			actionTeam = "Team öffnen",
			chip = "Tipp bei «Trainer 1» auf «Kämpfen».",
			--- Kurzer Hinweis beim Kampfbeginn (über der Kampf-Ansicht, ohne Knöpfe).
			battleTip = "Tipp die leuchtenden Kreise im richtigen Moment. Blinkt der Gegner rot: BLOCK drücken!",
		},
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
}

--[[
	Fairer erster Kampf (seit Fehler-Runde C in MatchmakingService angeschlossen):
	Eier statt Packs 09.12.2026: gilt nur für die 1v1-Suche. Der Trainer-Kampf des Tutorials (Trias Trainer 1) hat
	sein eigenes, leichtes Bot-Team und Können aus Config/Trainers.luau.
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
	--- Abschluss-Fenster schliesst sich nach so vielen Sekunden (ab dem Erscheinen) von selbst.
	doneAutoHideSeconds = 20,
	--- Aufleuchten des Rahmens nach einem geschafften Schritt.
	flashSeconds = 1.2,
}

---------------------------------------------------------------------------
-- Client: Anzeige (virtuelle Pixel wie UI/Kit, skaliert mit Kit.getScale)
---------------------------------------------------------------------------
Tutorial.ui = {
	--- DisplayOrder des Tutorial-ScreenGui: über den Menüs (10), unter Zieh-UI (20) und Kampf-UI (30).
	--- Regel für alle ScreenGuis: Menüs 10–19, Zieh-UI 20–29, Kampf-UI 30–39.
	displayOrder = 15,
	--- Beim Hinweis zum Kampfbeginn kurz über der Kampf-Ansicht (32), unter den Kampf-Popups (35).
	--- Fehler-Runde 07.12.2026: 35 -> 34 (Kampf-Ebenen jetzt Lobby 30, Kampf 32, Popups 35; vorher 20/30/45).
	battleTipDisplayOrder = 34,
	-- STUDIO-TEST: Lage der Tafel rechts mittig; darf HUD-Leisten, Sprung-Knopf (Handy) und Fenster nicht verdecken.
	panelAnchor = Vector2.new(1, 0.5),
	panelPosition = UDim2.new(1, -12, 0.45, 0),
	panelWidth = 300,
	panelWidthCompact = 250,
	-- STUDIO-TEST: Kurz-Hinweis (Chip) oben links, solange ein Fenster offen ist; nicht klickbar.
	chipAnchor = Vector2.new(0, 0),
	chipPosition = UDim2.new(0, 12, 0, 8),
	chipMaxWidth = 340,
	-- STUDIO-TEST: Kampf-Hinweis oben Mitte, darf die Kombo-Kreise nicht verdecken (nicht klickbar).
	tipAnchor = Vector2.new(0.5, 0),
	tipPosition = UDim2.new(0.5, 0, 0.16, 0),
	tipWidth = 460,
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
	stepOf = "Schritt %d von %d",
	skip = "Überspringen",
	skipConfirm = "Tutorial wirklich überspringen? Es kommt danach nicht wieder.",
	skipYes = "Ja, überspringen",
	skipNo = "Weiter lernen",
	skipped = "Tutorial übersprungen. Viel Spass!",
	doneTitle = "Geschafft!",
	doneBody = "Du kennst jetzt das Wichtigste: Eier öffnen, Team bauen, kämpfen. Besiege die Trainer, dann öffnen sich neue Eier!",
	doneButton = "Los geht's",
	notAvailable = "Das geht gerade nicht. Versuch es gleich nochmals.",
}

return Tutorial
