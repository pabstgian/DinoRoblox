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
		unknown = "That didn't work. Please try again.",
		rateLimited = "Not so fast! Please wait a moment.",
		invalidArgument = "Invalid request.",
		internalError = "Something went wrong. Please try again.",
		notLoaded = "Your save is not loaded yet. Please wait a moment.",
		shutdown = "The server is restarting. The trade was cancelled, nothing was transferred.",
		settingFailed = "The setting could not be saved.",

		-- Anfragen
		self = "You can't trade with yourself.",
		targetNotFound = "This player is no longer on the server.",
		targetNotReady = "%s is not ready yet. Please try again in a moment.",
		targetDeclinesRequests = "%s is not accepting trade requests.",
		targetTrading = "%s is in another trade right now.",
		targetInBattle = "%s is in a battle right now.",
		targetBusy = "%s can't trade right now.",
		targetTooManyRequests = "%s already has too many open requests.",
		alreadyTrading = "You are already in a trade.",
		inBattle = "You can't trade during a battle.",
		tradePending = "An earlier trade is still being checked. Please try again in a minute.",
		-- 21.12.2026: Länder-/Alters-Regel (PolicyService.IsPaidItemTradingAllowed)
		tradeNotAllowed = "Sorry, trading is not available in your region.",
		tradeChecking = "Trading is not ready yet. Please try again in a moment.",
		requestAlreadySent = "You already sent %s a request.",
		requestOutstanding = "You already have an open request to %s. Withdraw it first.",
		requestCooldown = "Please wait %s more seconds before you ask this player again.",
		requestRateLimit = "You sent too many requests. Please wait a moment.",
		requestNotFound = "This request no longer exists.",
		noRequest = "You have no open request.",
		requestSent = "Request sent to %s.",
		requestAccepted = "%s accepted your trade request.",
		requestDeclined = "%s declined your trade request.",
		requestExpired = "The trade request has expired.",
		requestCancelled = "%s withdrew the trade request.",
		requestLeft = "%s left the game.",
		requestBusy = "%s is now in another trade.",
		requestFailed = "The trade with %s could not be started.",

		-- Handelsfenster
		noSession = "You are not in a trade.",
		executing = "The trade is being carried out.",
		lockedPhase = "The offer is locked. Take back your \"Ready\" first to change something.",
		countdownRunning = "Please wait until the countdown is over.",
		notReady = "Both players have to press \"Ready\" first.",
		staleRevision = "The offer just changed. Please check it again.",
		offerChanged = "The offer has changed. Please check it again and press \"Ready\" again.",
		alreadyOffered = "This dino is already in the trade.",
		notOffered = "This dino is not in the trade.",
		tooMany = "You can put at most %s dinos in a trade.",
		emptyTrade = "Put at least one dino in the trade.",
		oneSided = "Both sides have to offer at least one dino.",
		noSpace = "Your inventory doesn't have enough free slots for this trade.",
		partnerNoSpace = "%s doesn't have enough free inventory slots.",
		partnerUnready = "%s took back \"Ready\".",
		confirmTimeout = "The time to confirm is over. Press \"Ready\" again.",
		finalCheckFailed = "The trade could not be carried out: %s",
		notConfirmed = "Not both players confirmed.",
		duplicate = "A dino is in the trade twice.",
		tradeCancelled = "The trade was cancelled.",

		-- Warum ein Dino nicht angeboten werden kann
		dinoNotOwned = "This dino doesn't belong to you (anymore).",
		dinoInTrade = "This dino is still in another trade.",
		dinoLocked = "This dino is protected. Remove the protection first.",
		dinoIsCompanion = "This dino is your pet right now. Remove it from your pets first.",
		dinoInPark = "This dino is in your park. Remove it from the park first.",
		dinoInTeam = "This dino is in your battle team. Remove it from the team first.",
		dinoRemovedYou = "A dino was removed from your offer: %s",
		dinoRemovedPartner = "%s's offer has changed: a dino can no longer be traded.",

		-- Abbruch (…You = für den Verursacher, …Partner = für den anderen, %s = Name des Verursachers)
		cancelledYou = "You cancelled the trade. Nothing was transferred.",
		cancelledPartner = "%s cancelled the trade. Nothing was transferred.",
		leftYou = "The trade was cancelled. Nothing was transferred.",
		leftPartner = "%s left the game. Nothing was transferred.",
		battleYou = "The trade was cancelled because your battle begins. Nothing was transferred.",
		battlePartner = "The trade was cancelled because %s went into a battle. Nothing was transferred.",
		tradePendingYou = "An earlier trade of yours is still being checked. The trade was cancelled, nothing was transferred.",
		tradePendingPartner = "%s can't trade right now. The trade was cancelled, nothing was transferred.",
		timeout = "The trade was cancelled because of inactivity. Nothing was transferred.",

		-- Ergebnis von Data.executeTrade (Schlüssel = "exec_" + Code des Spielstand-Dienstes)
		exec_committed = "Trade complete!",
		exec_pending = "The trade is still being checked. The dinos stay locked until then. This resolves itself shortly.",
		exec_internalError = "The trade is still being checked. The dinos stay locked until then. This resolves itself shortly.",
		exec_notOwned = "A dino in the offer was no longer there. Nothing was transferred.",
		exec_inTrade = "A dino is still in another trade. Nothing was transferred.",
		exec_locked = "A dino in the offer is protected. Nothing was transferred.",
		exec_duplicate = "A dino was in the trade twice. Nothing was transferred.",
		exec_tooMany = "There were too many dinos in the trade. Nothing was transferred.",
		exec_inventoryFull = "One inventory didn't have enough free slots. Nothing was transferred.",
		exec_pendingLimit = "An earlier trade is still being checked. Nothing was transferred. Please try again later.",
		exec_busy = "An earlier trade is still being checked. Nothing was transferred. Please try again later.",
		exec_notLoaded = "A player left the game. Nothing was transferred.",
		exec_cancelled = "A player left the game. Nothing was transferred.",
		exec_emptyTrade = "The trade was empty. Nothing was transferred.",
		exec_shuttingDown = "The server is restarting. Nothing was transferred.",
		exec_saveFailed = "The trade could not be saved. Nothing was transferred. Please try again.",
		exec_aborted = "The trade was declared invalid. Nothing was transferred.",
		exec_failed = "The trade failed. Nothing was transferred.",

		-- Nachmeldung, wenn ein Handel erst "geprüft" werden musste (DataStore-Störung)
		pendingCompleted = "Your trade was checked and is complete.",
		pendingAborted = "Your trade was checked and did not go through. Your dinos are free again.",
	},
}

return Trade
