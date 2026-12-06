--!strict
--[[
	Config/Trade.luau – Einstellungen und Texte des Handelssystems (Agent 17).

	Laden (steht absichtlich NICHT in Config/init.luau, siehe docs/SCHNITTSTELLEN.md):

	    local TradeConfig = require(game:GetService("ReplicatedStorage").Shared.Config.Trade)

	Der Server (src/server/Services/TradeService) entscheidet alles. Der Client darf diese Datei
	lesen, um z. B. die Countdown-Länge oder die Höchstzahl pro Seite anzuzeigen.
	Ablauf, Remotes und Fehlerfälle: docs/systeme/Trade.md.
]]

local Trade = {
	-----------------------------------------------------------------------
	-- Handelsfenster
	-----------------------------------------------------------------------
	--- Höchstzahl Dinos pro Seite. Der Server nimmt nie mehr als der Spielstand-Dienst erlaubt
	--- (DataConfig.TradeMaxDinosPerSide = 12); ein grösserer Wert hier hat keine Wirkung.
	maxDinosPerSide = 12,
	--- Sperrzeit in Sekunden, nachdem beide "Bereit" gedrückt haben. In dieser Zeit kann nichts
	--- geändert und noch nicht bestätigt werden.
	lockSeconds = 3,
	--- So lange haben beide nach der Sperrzeit Zeit zum Bestätigen. Danach fällt der Handel
	--- zurück in den offenen Zustand (beide "Bereit" weg).
	confirmTimeoutSeconds = 30,
	--- Ohne jede Aktion (hinzufügen, entfernen, bereit, bestätigen) wird der Handel nach so
	--- vielen Sekunden abgebrochen.
	sessionIdleSeconds = 180,
	--- true = eine Seite darf leer sein (Geschenk). Der Fensterzustand meldet das als isGift,
	--- damit die UI deutlich warnen kann.
	allowOneSidedTrades = true,

	-----------------------------------------------------------------------
	-- Welche Dinos dürfen ins Angebot?
	-- Geschützte Dinos (locked) und Dinos in einem laufenden Handel sind nie erlaubt.
	-----------------------------------------------------------------------
	--- true = aktive Begleiter können nicht angeboten werden (erst als Begleiter abwählen).
	blockCompanionDinos = true,
	--- true = im Park ausgestellte Dinos können nicht angeboten werden (erst aus dem Park nehmen).
	blockParkDinos = true,
	--- false = Dinos aus dem Kampf-Team dürfen angeboten werden. Sie verschwinden beim Abschluss
	--- automatisch aus dem Team (macht der Spielstand-Dienst). Die UI bekommt dafür inTeam = true.
	blockTeamDinos = false,

	-----------------------------------------------------------------------
	-- Anfragen
	-----------------------------------------------------------------------
	--- Eine Anfrage verfällt nach so vielen Sekunden.
	requestTimeoutSeconds = 30,
	--- Mindestabstand zwischen zwei Anfragen an DENSELBEN Spieler.
	requestCooldownSamePlayerSeconds = 15,
	--- Nach einer Ablehnung darf derselbe Spieler so lange nicht erneut gefragt werden.
	declineCooldownSeconds = 60,
	--- Höchstzahl Anfragen pro Spieler und Minute (an alle zusammen).
	maxRequestsPerMinute = 6,
	--- Höchstzahl gleichzeitig offener Anfragen, die ein Spieler erhalten kann.
	maxIncomingRequests = 5,
	--- Schlüssel der Einstellung im Spielstand (Data.setSetting). false = Anfragen ablehnen,
	--- nicht gesetzt oder true = Anfragen erlaubt.
	settingKey = "tradeRequests",

	-----------------------------------------------------------------------
	-- Überwachung und Protokoll
	-----------------------------------------------------------------------
	--- Abstand, in dem laufende Handel geprüft werden (Kampf begonnen? Zeit abgelaufen?).
	watchIntervalSeconds = 0.5,
	--- Letzte Handel im Spielstand merken (profile.extra.Trade.history).
	historyEnabled = true,
	historyMaxEntries = 10,

	-----------------------------------------------------------------------
	-- Remote-Spam: erlaubte Aufrufe pro Sekunde und Spieler (Net.rateLimit, Burst = 2x).
	-----------------------------------------------------------------------
	rateLimits = {
		SendRequest = 0.5,
		CancelRequest = 1,
		RespondRequest = 2,
		AddDino = 6,
		RemoveDino = 6,
		SetReady = 3,
		Confirm = 3,
		Cancel = 1,
		SetRequestsEnabled = 0.5,
		GetState = 1,
		GetHistory = 0.5,
	},

	-----------------------------------------------------------------------
	-- Texte für Spieler (Deutsch). %s wird vom Server ersetzt (meist ein Spielername).
	-- Die Schlüssel sind zugleich die Fehlercodes, die der Server an den Client schickt.
	-----------------------------------------------------------------------
	messages = {
		-- Allgemein
		unknown = "Das hat nicht geklappt. Bitte versuche es erneut.",
		rateLimited = "Nicht so schnell! Bitte warte einen Moment.",
		invalidArgument = "Ungültige Anfrage.",
		internalError = "Es ist ein Fehler aufgetreten. Bitte versuche es erneut.",
		notLoaded = "Dein Spielstand ist noch nicht geladen. Bitte warte einen Moment.",
		shutdown = "Der Server wird neu gestartet. Der Handel wurde abgebrochen, es wurde nichts übertragen.",
		settingFailed = "Die Einstellung konnte nicht gespeichert werden.",

		-- Anfragen
		self = "Du kannst nicht mit dir selbst handeln.",
		targetNotFound = "Dieser Spieler ist nicht mehr auf dem Server.",
		targetNotReady = "%s ist noch nicht bereit. Bitte versuche es gleich noch einmal.",
		targetDeclinesRequests = "%s nimmt keine Handelsanfragen an.",
		targetTrading = "%s ist gerade in einem anderen Handel.",
		targetInBattle = "%s ist gerade im Kampf.",
		targetBusy = "%s kann gerade nicht handeln.",
		targetTooManyRequests = "%s hat schon zu viele offene Anfragen.",
		alreadyTrading = "Du bist schon in einem Handel.",
		inBattle = "Im Kampf kannst du nicht handeln.",
		tradePending = "Ein früherer Handel wird noch geprüft. Bitte versuche es in einer Minute erneut.",
		requestAlreadySent = "Du hast %s schon eine Anfrage geschickt.",
		requestOutstanding = "Du hast schon eine offene Anfrage an %s. Ziehe sie zuerst zurück.",
		requestCooldown = "Bitte warte noch %s Sekunden, bevor du diesen Spieler erneut fragst.",
		requestRateLimit = "Du hast zu viele Anfragen geschickt. Bitte warte kurz.",
		requestNotFound = "Diese Anfrage gibt es nicht mehr.",
		noRequest = "Du hast keine offene Anfrage.",
		requestSent = "Anfrage an %s geschickt.",
		requestAccepted = "%s hat deine Handelsanfrage angenommen.",
		requestDeclined = "%s hat deine Handelsanfrage abgelehnt.",
		requestExpired = "Die Handelsanfrage ist abgelaufen.",
		requestCancelled = "%s hat die Handelsanfrage zurückgezogen.",
		requestLeft = "%s hat das Spiel verlassen.",
		requestBusy = "%s ist jetzt in einem anderen Handel.",
		requestFailed = "Der Handel mit %s konnte nicht gestartet werden.",

		-- Handelsfenster
		noSession = "Du bist in keinem Handel.",
		executing = "Der Handel wird gerade ausgeführt.",
		lockedPhase = "Das Angebot ist gesperrt. Nimm zuerst dein \"Bereit\" zurück, um etwas zu ändern.",
		countdownRunning = "Bitte warte, bis der Countdown abgelaufen ist.",
		notReady = "Erst müssen beide \"Bereit\" drücken.",
		staleRevision = "Das Angebot hat sich gerade geändert. Bitte prüfe es noch einmal.",
		offerChanged = "Das Angebot hat sich geändert. Bitte prüft es noch einmal und drückt erneut \"Bereit\".",
		alreadyOffered = "Dieser Dino liegt schon im Handel.",
		notOffered = "Dieser Dino liegt nicht im Handel.",
		tooMany = "Du kannst höchstens %s Dinos in einen Handel legen.",
		emptyTrade = "Lege mindestens einen Dino in den Handel.",
		oneSided = "Beide Seiten müssen mindestens einen Dino anbieten.",
		noSpace = "Dein Inventar hat nicht genug freie Plätze für diesen Handel.",
		partnerNoSpace = "%s hat nicht genug freie Inventarplätze.",
		partnerUnready = "%s hat \"Bereit\" zurückgenommen.",
		confirmTimeout = "Die Zeit zum Bestätigen ist abgelaufen. Drückt erneut \"Bereit\".",
		finalCheckFailed = "Der Handel konnte nicht ausgeführt werden: %s",
		notConfirmed = "Es haben nicht beide bestätigt.",
		duplicate = "Ein Dino liegt doppelt im Handel.",
		tradeCancelled = "Der Handel wurde abgebrochen.",

		-- Warum ein Dino nicht angeboten werden kann
		dinoNotOwned = "Dieser Dino gehört dir nicht (mehr).",
		dinoInTrade = "Dieser Dino steckt noch in einem anderen Handel.",
		dinoLocked = "Dieser Dino ist geschützt. Hebe zuerst den Schutz auf.",
		dinoIsCompanion = "Dieser Dino ist gerade dein Begleiter. Wähle ihn zuerst als Begleiter ab.",
		dinoInPark = "Dieser Dino steht in deinem Park. Nimm ihn zuerst aus dem Park.",
		dinoInTeam = "Dieser Dino ist in deinem Kampf-Team. Nimm ihn zuerst aus dem Team.",
		dinoRemovedYou = "Ein Dino wurde aus deinem Angebot entfernt: %s",
		dinoRemovedPartner = "Das Angebot von %s hat sich geändert: Ein Dino ist nicht mehr handelbar.",

		-- Abbruch (…You = für den Verursacher, …Partner = für den anderen, %s = Name des Verursachers)
		cancelledYou = "Du hast den Handel abgebrochen. Es wurde nichts übertragen.",
		cancelledPartner = "%s hat den Handel abgebrochen. Es wurde nichts übertragen.",
		leftYou = "Der Handel wurde abgebrochen. Es wurde nichts übertragen.",
		leftPartner = "%s hat das Spiel verlassen. Es wurde nichts übertragen.",
		battleYou = "Der Handel wurde abgebrochen, weil dein Kampf beginnt. Es wurde nichts übertragen.",
		battlePartner = "Der Handel wurde abgebrochen, weil %s in einen Kampf gegangen ist. Es wurde nichts übertragen.",
		tradePendingYou = "Ein früherer Handel von dir wird noch geprüft. Der Handel wurde abgebrochen, es wurde nichts übertragen.",
		tradePendingPartner = "%s kann gerade nicht handeln. Der Handel wurde abgebrochen, es wurde nichts übertragen.",
		timeout = "Der Handel wurde wegen Inaktivität abgebrochen. Es wurde nichts übertragen.",

		-- Ergebnis von Data.executeTrade (Schlüssel = "exec_" + Code des Spielstand-Dienstes)
		exec_committed = "Handel abgeschlossen!",
		exec_pending = "Der Handel wird noch geprüft. Die Dinos bleiben so lange gesperrt. Das klärt sich in Kürze von selbst.",
		exec_internalError = "Der Handel wird noch geprüft. Die Dinos bleiben so lange gesperrt. Das klärt sich in Kürze von selbst.",
		exec_notOwned = "Ein Dino im Angebot war nicht mehr vorhanden. Es wurde nichts übertragen.",
		exec_inTrade = "Ein Dino steckt noch in einem anderen Handel. Es wurde nichts übertragen.",
		exec_locked = "Ein Dino im Angebot ist geschützt. Es wurde nichts übertragen.",
		exec_duplicate = "Ein Dino lag doppelt im Handel. Es wurde nichts übertragen.",
		exec_tooMany = "Es lagen zu viele Dinos im Handel. Es wurde nichts übertragen.",
		exec_inventoryFull = "Ein Inventar hatte nicht genug freie Plätze. Es wurde nichts übertragen.",
		exec_pendingLimit = "Ein früherer Handel wird noch geprüft. Es wurde nichts übertragen. Bitte versucht es später erneut.",
		exec_busy = "Ein früherer Handel wird noch geprüft. Es wurde nichts übertragen. Bitte versucht es später erneut.",
		exec_notLoaded = "Ein Spieler hat das Spiel verlassen. Es wurde nichts übertragen.",
		exec_cancelled = "Ein Spieler hat das Spiel verlassen. Es wurde nichts übertragen.",
		exec_emptyTrade = "Der Handel war leer. Es wurde nichts übertragen.",
		exec_shuttingDown = "Der Server wird neu gestartet. Es wurde nichts übertragen.",
		exec_saveFailed = "Der Handel konnte nicht gespeichert werden. Es wurde nichts übertragen. Bitte versucht es erneut.",
		exec_aborted = "Der Handel wurde für ungültig erklärt. Es wurde nichts übertragen.",
		exec_failed = "Der Handel ist fehlgeschlagen. Es wurde nichts übertragen.",

		-- Nachmeldung, wenn ein Handel erst "geprüft" werden musste (DataStore-Störung)
		pendingCompleted = "Dein Handel wurde geprüft und ist abgeschlossen.",
		pendingAborted = "Dein Handel wurde geprüft und kam nicht zustande. Deine Dinos sind wieder frei.",
	},
}

return Trade
