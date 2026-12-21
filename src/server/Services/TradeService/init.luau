--!strict
--[[
	TradeService – Handel zwischen zwei Spielern im selben Server (Agent 17).

	Der Server entscheidet alles. Der Client schickt nur Wünsche (Remotes, System "Trade") und
	zeigt den Zustand an, den der Server ihm schickt. Übertragen wird ausschliesslich über
	Data.executeTrade (Zwei-Phasen-Commit mit Journal, siehe docs/speichern.md). Dieser Dienst
	führt nur den Dialog davor und ändert selbst NIE einen Dino.

	ABLAUF
	  Anfrage -> annehmen -> Handelsfenster:
	    Editing     beide legen Dinos hinein/heraus, jeder kann "Bereit" setzen
	    Locked      beide bereit: Sperrzeit (Countdown), nichts kann geändert oder bestätigt werden
	    Confirming  Sperrzeit vorbei: beide müssen bestätigen, ändern geht weiterhin nicht
	    Executing   beide haben bestätigt: letzte Prüfung, dann Data.executeTrade (wartet)
	    Closed      fertig (abgeschlossen, abgebrochen, fehlgeschlagen oder "wird geprüft")
	  Jede Änderung am Angebot setzt beide "Bereit" zurück. Aus Locked/Confirming kommt man nur
	  über "Bereit zurücknehmen" (setzt beide zurück) oder Abbrechen wieder heraus.

	SICHERHEITS-REGELN (bitte beim Ändern beachten)
	 1. Kein Handler wartet (kein task.wait, kein DataStore). Dadurch ist jeder Remote-Aufruf
	    unteilbar. Der einzige wartende Aufruf ist Data.executeTrade, und der läuft in einem
	    eigenen Thread, NACHDEM der Zustand auf "Executing" gesetzt wurde.
	 2. Zwischen der letzten Prüfung (finalCheck) und Data.executeTrade liegt kein Warten.
	    Data.executeTrade prüft Besitz, Schutz und Plätze ohnehin selbst noch einmal und sperrt
	    die Dinos im selben unteilbaren Schritt. Dieser Dienst ist also nie die letzte Instanz.
	 3. "Executing" wird genau einmal betreten (Zustandswechsel im Confirm-Handler). Weitere
	    Bestätigungen, Abbrüche und Änderungen prallen daran ab.
	 4. Die Angebote im Fenster sind nur eine Merkliste von uids. Sie sperren nichts im
	    Spielstand. Wird ein Dino während des Handels verkauft, fusioniert, geschützt oder als
	    Begleiter gewählt, fliegt er aus dem Angebot und beide "Bereit" sind weg (revalidate).
	 5. Die Revisionsnummer des Angebots ist über alle Handel hinweg eindeutig. "Bereit" und
	    "Bestätigen" gelten nur für genau die Revision, die der Spieler gesehen hat.

	Verträge (docs/SCHNITTSTELLEN.md):
	    TradeService.isTrading(player): boolean
	Zusätzlich (freiwillig für andere Dienste):
	    TradeService.isDinoInTrade(player, uid): boolean
	    TradeService.cancelTrade(player): boolean

	Ablauf, Remotes, Fehlerfälle: docs/systeme/Trade.md. Werte und Texte: Shared.Config.Trade.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")

local Net: any = (require :: any)(Shared:WaitForChild("Net"))
local TradeConfig: any = (require :: any)(Shared:WaitForChild("Config"):WaitForChild("Trade"))
local Data: any = (require :: any)(ServerScriptService:WaitForChild("Server"):WaitForChild("Data"))
local DinoView = require(script:WaitForChild("DinoView"))

local SYSTEM = "Trade"
local MESSAGES: { [string]: string } = TradeConfig.messages

--- Höchstzahl Dinos pro Seite: nie mehr, als der Spielstand-Dienst annimmt.
local function readMaxPerSide(): number
	local dataMax = 12
	if type(Data.Config) == "table" and type(Data.Config.TradeMaxDinosPerSide) == "number" then
		dataMax = Data.Config.TradeMaxDinosPerSide
	end
	local own = if type(TradeConfig.maxDinosPerSide) == "number" then TradeConfig.maxDinosPerSide else dataMax
	return math.max(1, math.floor(math.min(own, dataMax)))
end
local MAX_PER_SIDE: number = readMaxPerSide()

---------------------------------------------------------------------------
-- Typen
---------------------------------------------------------------------------

type Reply = { [string]: any }

type Side = {
	player: Player,
	userId: number,
	name: string,
	displayName: string,
	--- Angebotene uids in der Reihenfolge, in der sie hineingelegt wurden.
	order: { string },
	set: { [string]: boolean },
	ready: boolean,
	confirmed: boolean,
}

type Session = {
	id: string,
	sides: { Side },
	--- "Editing" | "Locked" | "Confirming" | "Executing" | "Closed"
	phase: string,
	--- Ändert sich bei jeder Änderung des Angebots. Über alle Handel hinweg eindeutig.
	revision: number,
	--- Macht alte Countdown-Timer ungültig.
	lockToken: number,
	--- Ende der Sperrzeit als workspace:GetServerTimeNow()-Zeit (nur in "Locked").
	lockEndsAt: number?,
	--- os.clock()-Zeit, bis zu der bestätigt sein muss (nur in "Confirming").
	confirmDeadline: number?,
	lastActivity: number,
	--- Abdruck dessen, was beide sehen. Ändert er sich, sind beide "Bereit" weg.
	fingerprint: string,
	closed: boolean,
}

type Request = {
	from: Player,
	to: Player,
	--- os.clock()-Zeit.
	expiresAt: number,
}

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------

local TradeService = {}

local sessionByPlayer: { [Player]: Session } = {}
--- Offene Anfrage pro Absender (höchstens eine).
local outgoing: { [Player]: Request } = {}
--- Offene Anfragen pro Empfänger: Empfänger -> Absender -> Anfrage.
local incoming: { [Player]: { [Player]: Request } } = {}
--- "vonUserId:anUserId" -> os.clock()-Zeit, ab der wieder gefragt werden darf.
local pairCooldownUntil: { [string]: number } = {}
--- UserId -> os.clock()-Zeiten der letzten Anfragen (für maxRequestsPerMinute).
local requestTimes: { [number]: { number } } = {}
--- Spieler, deren Handel mit "wird noch geprüft" endete (DataStore-Störung). Sobald der
--- Spielstand-Dienst den Handel geklärt hat, bekommen sie das Ergebnis gemeldet.
local unresolved: { [Player]: { given: { string }, received: { string } } } = {}

local revisionCounter = 0
local shuttingDown = false
local started = false

local battleService: any = nil
local monetizationService: any = nil -- 21.12.2026: Länder-Regel fürs Tauschen

local remoteRequestReceived: RemoteEvent
local remoteRequestClosed: RemoteEvent
local remoteSessionState: RemoteEvent
local remoteSessionClosed: RemoteEvent
local remoteNotice: RemoteEvent

---------------------------------------------------------------------------
-- Kleine Helfer
---------------------------------------------------------------------------

local function text(code: string, ...: any): string
	local template = MESSAGES[code] or MESSAGES.unknown or "That didn't work."
	if select("#", ...) > 0 then
		local ok, formatted = pcall(string.format, template, ...)
		if ok then
			return formatted
		end
	end
	return template
end

local function execText(code: string): string
	return MESSAGES["exec_" .. code] or MESSAGES.exec_failed or "The trade failed."
end

local function success(extra: Reply?): Reply
	local result: Reply = extra or {}
	result.ok = true
	return result
end

local function failure(code: string, ...: any): Reply
	return { ok = false, code = code, message = text(code, ...) }
end

local function isPresent(player: Player): boolean
	return player.Parent == Players
end

local function send(remote: RemoteEvent, player: Player, payload: any)
	if isPresent(player) then
		remote:FireClient(player, payload)
	end
end

local function notify(player: Player, code: string, ...: any)
	send(remoteNotice, player, { code = code, message = text(code, ...) })
end

local function nextRevision(): number
	revisionCounter += 1
	return revisionCounter
end

local function numberSetting(key: string, fallback: number): number
	local value = TradeConfig[key]
	if type(value) == "number" and value == value then
		return value
	end
	return fallback
end

local function isInBattle(player: Player): boolean
	local service = battleService
	if type(service) ~= "table" or type(service.isInBattle) ~= "function" then
		return false
	end
	local ok, result = pcall(service.isInBattle, player)
	return ok and result == true
end

--- Lädt den BattleService, falls es ihn gibt (anderer Agent). Nur beim Start aufrufen.
local function resolveBattleService()
	local ok, result = pcall(function(): any
		local module = script.Parent:FindFirstChild("BattleService")
		if module ~= nil and module:IsA("ModuleScript") then
			return (require :: any)(module)
		end
		return nil
	end)
	if ok and type(result) == "table" then
		battleService = result
	else
		warn("[Trade] BattleService nicht gefunden: Handel wird bei Kampfbeginn nicht abgebrochen.")
	end
end

--- 21.12.2026: Lädt den MonetizationService (fragt PolicyService.IsPaidItemTradingAllowed ab). Nur beim Start.
local function resolveMonetizationService()
	local ok, result = pcall(function(): any
		return (require :: any)(script.Parent:FindFirstChild("MonetizationService"))
	end)
	if ok and type(result) == "table" then
		monetizationService = result
	else
		warn("[Trade] MonetizationService nicht gefunden: Tauschen bleibt gesperrt (Länder-Regel nicht prüfbar).")
	end
end

--- Darf der Spieler in seinem Land/Alter tauschen? Fehlercode oder nil. Unbekannt = noch nicht.
local function regionProblem(player: Player): string?
	local service = monetizationService
	if type(service) ~= "table" or type(service.isTradingAllowed) ~= "function" then
		return "tradeChecking"
	end
	local ok, allowed = pcall(service.isTradingAllowed, player)
	if ok and allowed == true then
		return nil
	elseif ok and allowed == false then
		return "tradeNotAllowed"
	end
	return "tradeChecking"
end

local function requestsEnabled(player: Player): boolean
	return Data.getSetting(player, TradeConfig.settingKey) ~= false
end

---------------------------------------------------------------------------
-- Prüfungen
---------------------------------------------------------------------------

--- Grund, warum ein Spieler gerade nicht (weiter) handeln kann: "left" | "battle" | nil.
local function playerProblem(player: Player): string?
	if not isPresent(player) or not Data.isLoaded(player) then
		return "left"
	end
	if isInBattle(player) then
		return "battle"
	end
	return nil
end

--- Grund, warum dieser Dino nicht im Angebot liegen darf (Fehlercode), oder nil.
local function dinoProblem(profile: any, uid: string): string?
	local dino = profile.dinos[uid]
	if dino == nil then
		return "dinoNotOwned"
	end
	if dino.tradeId ~= nil then
		return "dinoInTrade"
	end
	if dino.locked == true then
		return "dinoLocked"
	end
	if require(game:GetService("ReplicatedStorage").Shared.Config.Eggs).vaultAge(dino, profile.ageProgress) then
		return "dinoLocked"
	end
	if TradeConfig.blockCompanionDinos and DinoView.isCompanion(profile, uid) then
		return "dinoIsCompanion"
	end
	if TradeConfig.blockParkDinos and DinoView.isInPark(profile, uid) then
		return "dinoInPark"
	end
	if TradeConfig.blockTeamDinos and DinoView.isInTeam(profile, uid) then
		return "dinoInTeam"
	end
	return nil
end

--- true, wenn `receiver` nach dem Handel genug Plätze hat (gleiche Rechnung wie Data.executeTrade).
local function hasSpace(receiver: Side, giver: Side): boolean
	return Data.getFreeSlots(receiver.player) + #receiver.order >= #giver.order
end

local function sideIndexOf(session: Session, player: Player): number
	return if session.sides[1].player == player then 1 else 2
end

---------------------------------------------------------------------------
-- Fensterzustand an die Clients
---------------------------------------------------------------------------

local function buildViews(side: Side): { any }
	local views: { any } = {}
	local profile = Data.getProfile(side.player)
	if profile == nil then
		return views
	end
	for _, uid in side.order do
		local dino = profile.dinos[uid]
		if dino ~= nil then
			table.insert(views, DinoView.fromDino(dino, profile))
		end
	end
	return views
end

--- Abdruck von allem, was die Spieler im Fenster sehen und was für die Gültigkeit zählt.
local function computeFingerprint(session: Session): string
	local parts: { string } = {}
	for index, side in session.sides do
		local other = session.sides[3 - index]
		local profile = Data.getProfile(side.player)
		table.insert(parts, if hasSpace(side, other) then "S1" else "S0")
		for _, uid in side.order do
			local dino = if profile ~= nil then profile.dinos[uid] else nil
			if dino ~= nil then
				table.insert(
					parts,
					table.concat({
						uid,
						tostring(dino.dinoId),
						tostring(dino.variant),
						tostring(dino.level),
						tostring(dino.fossilized),
						tostring(DinoView.isInTeam(profile, uid)),
					}, ":")
				)
			else
				table.insert(parts, uid .. ":?")
			end
		end
		table.insert(parts, "|")
	end
	return table.concat(parts, ";")
end

local function buildSideState(side: Side, other: Side, views: { any }, isSelf: boolean): { [string]: any }
	return {
		userId = side.userId,
		name = side.name,
		displayName = side.displayName,
		ready = side.ready,
		confirmed = side.confirmed,
		dinos = views,
		count = #side.order,
		--- false = dieser Spieler hat nicht genug Inventarplätze für das, was er bekäme.
		hasSpace = hasSpace(side, other),
		--- Nur für die eigene Seite: freie Inventarplätze jetzt.
		freeSlots = if isSelf then Data.getFreeSlots(side.player) else nil,
	}
end

local function buildState(session: Session, viewerIndex: number, views: { { any } }): { [string]: any }
	local you = session.sides[viewerIndex]
	local partner = session.sides[3 - viewerIndex]
	local serverNow = workspace:GetServerTimeNow()

	local lockRemaining: number? = nil
	if session.phase == "Locked" and session.lockEndsAt ~= nil then
		lockRemaining = math.max(0, session.lockEndsAt - serverNow)
	end
	local confirmRemaining: number? = nil
	if session.phase == "Confirming" and session.confirmDeadline ~= nil then
		confirmRemaining = math.max(0, session.confirmDeadline - os.clock())
	end

	local countYou, countPartner = #you.order, #partner.order
	return {
		sessionId = session.id,
		revision = session.revision,
		phase = session.phase,
		maxPerSide = MAX_PER_SIDE,
		lockSeconds = numberSetting("lockSeconds", 3),
		lockEndsAt = if session.phase == "Locked" then session.lockEndsAt else nil,
		lockRemaining = lockRemaining,
		confirmRemaining = confirmRemaining,
		serverTime = serverNow,
		--- true = eine Seite gibt etwas und bekommt nichts zurück.
		isGift = (countYou == 0) ~= (countPartner == 0),
		you = buildSideState(you, partner, views[viewerIndex], true),
		partner = buildSideState(partner, you, views[3 - viewerIndex], false),
	}
end

local function pushState(session: Session)
	if session.closed then
		return
	end
	local views = { buildViews(session.sides[1]), buildViews(session.sides[2]) }
	for index, side in session.sides do
		send(remoteSessionState, side.player, buildState(session, index, views))
	end
end

---------------------------------------------------------------------------
-- Handelsfenster: Zustand ändern
---------------------------------------------------------------------------

--- Beide "Bereit" und Bestätigungen weg, zurück in den offenen Zustand. Schickt nichts.
local function resetReady(session: Session)
	if session.phase ~= "Editing" then
		-- Eine Sperrzeit oder Bestätigungsrunde wird verworfen: neue Revision, damit ein noch
		-- unterwegs befindliches "Bestätigen" dieser Runde nie für eine spätere Runde zählt.
		session.revision = nextRevision()
	end
	for _, side in session.sides do
		side.ready = false
		side.confirmed = false
	end
	session.phase = "Editing"
	session.lockToken += 1
	session.lockEndsAt = nil
	session.confirmDeadline = nil
end

--[[
	Beendet den Handel und meldet es beiden Seiten. Ab hier ist kein Spieler mehr "im Handel".
	result: "completed" | "cancelled" | "failed" | "pending"
	messages[i] / details[i] gehören zu session.sides[i].
]]
local function closeSession(
	session: Session,
	result: string,
	code: string,
	messages: { string },
	details: { { [string]: any } }?
)
	if session.closed then
		return
	end
	session.closed = true
	session.phase = "Closed"
	session.lockToken += 1
	session.lockEndsAt = nil
	session.confirmDeadline = nil
	for _, side in session.sides do
		if sessionByPlayer[side.player] == session then
			sessionByPlayer[side.player] = nil
		end
	end
	for index, side in session.sides do
		local payload: { [string]: any } = {
			sessionId = session.id,
			result = result,
			code = code,
			message = messages[index],
		}
		local extra = if details ~= nil then details[index] else nil
		if extra ~= nil then
			for key, value in extra do
				payload[key] = value
			end
		end
		send(remoteSessionClosed, side.player, payload)
	end
end

--[[
	Bricht den Handel ab (nichts wird übertragen). Während "Executing" nicht möglich: dann
	entscheidet Data.executeTrade.
	culprit = Index der Seite, die den Abbruch ausgelöst hat (bekommt den Text "<code>You", die
	andere "<code>Partner"). nil = beide bekommen den Text "<code>".
]]
local function cancelSession(session: Session, code: string, culprit: number?): boolean
	if session.closed or session.phase == "Executing" then
		return false
	end
	local messages: { string } = {}
	for index in session.sides do
		if culprit == nil then
			messages[index] = text(code)
		elseif culprit == index then
			messages[index] = text(code .. "You")
		else
			messages[index] = text(code .. "Partner", session.sides[culprit].displayName)
		end
	end
	closeSession(session, "cancelled", code, messages)
	return true
end

--[[
	Prüft den laufenden Handel gegen den aktuellen Spielstand:
	- Ein Spieler ist weg, nicht mehr geladen oder im Kampf -> Handel abbrechen.
	- Ein angebotener Dino ist nicht mehr handelbar (verkauft, fusioniert, geschützt, Begleiter,
	  Park, in anderem Handel) -> aus dem Angebot nehmen.
	- Irgendetwas Sichtbares hat sich geändert (Dino weg, Level, Plätze) -> neue Revision,
	  beide "Bereit" weg, Zustand neu schicken.
	Rückgabe: false, wenn der Handel dadurch beendet wurde (oder schon beendet war).
	Wartet nicht. Ändert nichts, solange der Handel ausgeführt wird.
]]
local function revalidate(session: Session): boolean
	if session.closed then
		return false
	end
	if session.phase == "Executing" then
		return true
	end

	for index, side in session.sides do
		local problem = playerProblem(side.player)
		if problem ~= nil then
			cancelSession(session, problem, index)
			return false
		end
	end
	if session.closed then
		return false
	end

	local removedReason: { [number]: string } = {}
	for index, side in session.sides do
		local profile = Data.getProfile(side.player)
		for position = #side.order, 1, -1 do
			local uid = side.order[position]
			local problem = if profile ~= nil then dinoProblem(profile, uid) else "dinoNotOwned"
			if problem ~= nil then
				table.remove(side.order, position)
				side.set[uid] = nil
				if removedReason[index] == nil then
					removedReason[index] = problem
				end
			end
		end
	end

	local fingerprint = computeFingerprint(session)
	if fingerprint == session.fingerprint then
		return true
	end
	session.fingerprint = fingerprint

	local hadCommitment = session.phase ~= "Editing" or session.sides[1].ready or session.sides[2].ready
	session.revision = nextRevision()
	resetReady(session)

	for index, side in session.sides do
		local reason = removedReason[index]
		if reason ~= nil then
			notify(side.player, "dinoRemovedYou", text(reason))
			notify(session.sides[3 - index].player, "dinoRemovedPartner", side.displayName)
		end
	end
	if hadCommitment and next(removedReason) == nil then
		for _, side in session.sides do
			notify(side.player, "offerChanged")
		end
	end
	pushState(session)
	return true
end

--- Nach einer Änderung durch einen Spieler: neue Revision, beide "Bereit" weg, Zustand schicken.
local function commitChange(session: Session)
	session.revision = nextRevision()
	resetReady(session)
	session.fingerprint = computeFingerprint(session)
	session.lastActivity = os.clock()
	pushState(session)
end

--- Beide sind bereit: Sperrzeit starten. Danach darf bestätigt werden.
local function startLock(session: Session)
	local duration = math.max(0, numberSetting("lockSeconds", 3))
	session.phase = "Locked"
	session.lockToken += 1
	session.lockEndsAt = workspace:GetServerTimeNow() + duration
	session.confirmDeadline = nil
	local token = session.lockToken

	task.delay(duration, function()
		if session.closed or session.phase ~= "Locked" or session.lockToken ~= token then
			return
		end
		-- Der Zustand kann sich in der Sperrzeit geändert haben.
		if not revalidate(session) then
			return
		end
		if session.closed or session.phase ~= "Locked" or session.lockToken ~= token then
			return
		end
		session.phase = "Confirming"
		session.lockEndsAt = nil
		session.confirmDeadline = os.clock() + math.max(1, numberSetting("confirmTimeoutSeconds", 30))
		pushState(session)
	end)
end

---------------------------------------------------------------------------
-- Ausführen
---------------------------------------------------------------------------

--[[
	Letzte Prüfung unmittelbar vor Data.executeTrade. Ändert nichts.
	Rückgabe: (Fehlercode, Seite, fatal). fatal = true: Handel abbrechen. fatal = false: zurück
	in den offenen Zustand. (nil, nil, false) = alles in Ordnung.
]]
local function finalCheck(session: Session): (string?, number?, boolean)
	if shuttingDown then
		return "shutdown", nil, true
	end
	for index, side in session.sides do
		local problem = playerProblem(side.player)
		if problem ~= nil then
			return problem, index, true
		end
	end
	-- isInBattle gehört einem anderen Dienst. Sollte es wider Erwarten gewartet haben, kann sich
	-- der Handel inzwischen geändert haben.
	if session.closed or session.phase ~= "Executing" then
		return "tradeCancelled", nil, true
	end
	for index, side in session.sides do
		if Data.isTradeBusy(side.player) then
			return "tradePending", index, true
		end
	end

	local a, b = session.sides[1], session.sides[2]
	if not (a.ready and b.ready and a.confirmed and b.confirmed) then
		return "notConfirmed", nil, false
	end
	if #a.order + #b.order == 0 then
		return "emptyTrade", nil, false
	end
	if not TradeConfig.allowOneSidedTrades and (#a.order == 0 or #b.order == 0) then
		return "oneSided", nil, false
	end

	local seen: { [string]: boolean } = {}
	for index, side in session.sides do
		if #side.order > MAX_PER_SIDE then
			return "tooMany", index, false
		end
		local profile = Data.getProfile(side.player)
		if profile == nil then
			return "left", index, true
		end
		for _, uid in side.order do
			if seen[uid] then
				return "duplicate", index, false
			end
			seen[uid] = true
			local problem = dinoProblem(profile, uid)
			if problem ~= nil then
				return problem, index, false
			end
		end
	end

	if not hasSpace(a, b) then
		return "noSpace", 1, false
	end
	if not hasSpace(b, a) then
		return "noSpace", 2, false
	end
	return nil, nil, false
end

--- Merkt den Handel im Spielstand des Spielers (profile.extra.Trade.history). Nur Anzeige:
--- Scheitert das, ist der Handel trotzdem gültig.
local function writeHistory(side: Side, partner: Side, given: { any }, received: { any })
	if not TradeConfig.historyEnabled or not Data.isLoaded(side.player) then
		return
	end
	local function compactList(views: { any }): { any }
		local list: { any } = {}
		for _, view in views do
			table.insert(list, DinoView.toCompact(view))
		end
		return list
	end
	local entry = {
		at = os.time(),
		partnerUserId = partner.userId,
		partnerName = partner.name,
		given = compactList(given),
		received = compactList(received),
	}
	local maxEntries = math.max(1, math.floor(numberSetting("historyMaxEntries", 10)))

	local ok, err = Data.update(side.player, function(profile: any)
		-- Erst prüfen, dann ändern (Regel von Data.update).
		local extra = profile.extra
		if type(extra) ~= "table" then
			return
		end
		local store = extra.Trade
		if type(store) ~= "table" then
			store = {}
			extra.Trade = store
		end
		local history = store.history
		if type(history) ~= "table" then
			history = {}
			store.history = history
		end
		table.insert(history, entry)
		while #history > maxEntries do
			table.remove(history, 1)
		end
	end)
	if not ok then
		warn(`[Trade] Handels-Protokoll für {side.name} nicht geschrieben: {tostring(err)}`)
	end
end

local function runExecution(session: Session)
	local a, b = session.sides[1], session.sides[2]

	-- 1. ALLES erneut prüfen. Ab hier bis in Data.executeTrade hinein wird nicht gewartet.
	local problem, culprit, fatal = finalCheck(session)
	if problem ~= nil then
		if session.closed then
			return
		end
		session.phase = "Confirming" -- "Executing" verlassen, damit Abbruch/Zurücksetzen greifen
		if fatal then
			cancelSession(session, problem, culprit)
			return
		end
		session.revision = nextRevision()
		resetReady(session)
		session.fingerprint = "" -- erzwingt Abgleich und neuen Zustand an beide
		if revalidate(session) then
			local reason = if problem == "noSpace" and culprit ~= nil
				then text("partnerNoSpace", session.sides[culprit].displayName)
				else text(problem, MAX_PER_SIDE)
			for _, side in session.sides do
				notify(side.player, "finalCheckFailed", reason)
			end
		end
		return
	end

	-- 2. Momentaufnahme für Ergebnis und Protokoll (danach liegen die Dinos im anderen Profil).
	local uidsA = table.clone(a.order)
	local uidsB = table.clone(b.order)
	local viewsA = buildViews(a)
	local viewsB = buildViews(b)
	pushState(session)

	-- 3. Übertragen. Wartet (meist unter 2 s). Entweder gilt der Handel für beide oder für keinen.
	local callOk, ok, code = pcall(Data.executeTrade, a.player, uidsA, b.player, uidsB)

	local result: string
	local resultCode: string
	if not callOk then
		warn(`[Trade] Data.executeTrade hat einen Fehler geworfen: {tostring(ok)}`)
		result, resultCode = "pending", "internalError"
	elseif ok == true then
		result, resultCode = "completed", "committed"
	else
		resultCode = if type(code) == "string" then code else "internalError"
		result = if resultCode == "pending" or resultCode == "internalError" then "pending" else "failed"
	end

	local message = execText(resultCode)
	local details: { { [string]: any } }? = nil
	if result == "completed" then
		details = {
			{ given = viewsA, received = viewsB },
			{ given = viewsB, received = viewsA },
		}
	end
	closeSession(session, result, resultCode, { message, message }, details)

	if result == "completed" then
		writeHistory(a, b, viewsA, viewsB)
		writeHistory(b, a, viewsB, viewsA)
	elseif result == "pending" then
		-- Der Spielstand-Dienst klärt den Handel im Hintergrund. Ergebnis später melden.
		if isPresent(a.player) then
			unresolved[a.player] = { given = uidsA, received = uidsB }
		end
		if isPresent(b.player) then
			unresolved[b.player] = { given = uidsB, received = uidsA }
		end
	end
end

--- Läuft in einem eigenen Thread. session.phase ist beim Aufruf schon "Executing".
local function executeSession(session: Session)
	local ok, err = pcall(runExecution, session)
	if not ok then
		warn(`[Trade] Fehler beim Ausführen des Handels {session.id}: {tostring(err)}`)
		if not session.closed then
			local message = execText("internalError")
			closeSession(session, "pending", "internalError", { message, message })
		end
	end
end

---------------------------------------------------------------------------
-- Anfragen
---------------------------------------------------------------------------

local function pairKey(from: Player, to: Player): string
	return tostring(from.UserId) .. ":" .. tostring(to.UserId)
end

local function removeRequest(request: Request)
	if outgoing[request.from] == request then
		outgoing[request.from] = nil
	end
	local list = incoming[request.to]
	if list ~= nil and list[request.from] == request then
		list[request.from] = nil
		if next(list) == nil then
			incoming[request.to] = nil
		end
	end
end

--[[
	Meldet einer Seite, dass eine Anfrage erledigt ist.
	direction = aus Sicht des Empfängers dieser Meldung: "incoming" | "outgoing".
	reason: "accepted" | "declined" | "expired" | "cancelled" | "left" | "busy" | "failed"
]]
local function sendRequestClosed(recipient: Player, other: Player, direction: string, reason: string)
	local messageCode = "request" .. string.upper(string.sub(reason, 1, 1)) .. string.sub(reason, 2)
	send(remoteRequestClosed, recipient, {
		userId = other.UserId,
		direction = direction,
		reason = reason,
		message = text(messageCode, other.DisplayName),
	})
end

--- Entfernt alle offenen Anfragen von und an diesen Spieler und meldet es den Gegenseiten.
local function clearRequestsFor(player: Player, reason: string)
	local own = outgoing[player]
	if own ~= nil then
		removeRequest(own)
		sendRequestClosed(own.to, player, "incoming", reason)
	end
	local list = incoming[player]
	if list ~= nil then
		local requests: { Request } = {}
		for _, request in list do
			table.insert(requests, request)
		end
		for _, request in requests do
			removeRequest(request)
			sendRequestClosed(request.from, player, "outgoing", reason)
		end
	end
end

local function countIncoming(player: Player): number
	local count = 0
	local list = incoming[player]
	if list ~= nil then
		for _ in list do
			count += 1
		end
	end
	return count
end

local function buildRequestInfo(request: Request): { [string]: any }
	return {
		fromUserId = request.from.UserId,
		fromName = request.from.Name,
		fromDisplayName = request.from.DisplayName,
		toUserId = request.to.UserId,
		toName = request.to.Name,
		toDisplayName = request.to.DisplayName,
		expiresIn = math.max(0, request.expiresAt - os.clock()),
	}
end

local function createSession(playerA: Player, playerB: Player): Session
	local function newSide(player: Player): Side
		return {
			player = player,
			userId = player.UserId,
			name = player.Name,
			displayName = player.DisplayName,
			order = {},
			set = {},
			ready = false,
			confirmed = false,
		}
	end
	local session: Session = {
		id = HttpService:GenerateGUID(false),
		sides = { newSide(playerA), newSide(playerB) },
		phase = "Editing",
		revision = nextRevision(),
		lockToken = 0,
		lockEndsAt = nil,
		confirmDeadline = nil,
		lastActivity = os.clock(),
		fingerprint = "",
		closed = false,
	}
	session.fingerprint = computeFingerprint(session)
	sessionByPlayer[playerA] = session
	sessionByPlayer[playerB] = session
	return session
end

--- Grund, warum dieser Spieler jetzt keinen Handel beginnen kann (Fehlercode aus Sicht des
--- Spielers selbst), oder nil.
local function startProblem(player: Player): string?
	if not isPresent(player) then
		return "targetNotFound"
	end
	if not Data.isLoaded(player) then
		return "notLoaded"
	end
	local region = regionProblem(player)
	if region ~= nil then
		return region
	end
	if sessionByPlayer[player] ~= nil then
		return "alreadyTrading"
	end
	if isInBattle(player) then
		return "inBattle"
	end
	if Data.isTradeBusy(player) then
		return "tradePending"
	end
	return nil
end

--- Dasselbe aus Sicht des anderen Spielers ("X ist gerade ...").
local function startProblemAsTarget(target: Player): string?
	local problem = startProblem(target)
	if problem == nil then
		return nil
	elseif problem == "notLoaded" then
		return "targetNotReady"
	elseif problem == "alreadyTrading" then
		return "targetTrading"
	elseif problem == "inBattle" then
		return "targetInBattle"
	elseif problem == "tradePending" or problem == "tradeNotAllowed" or problem == "tradeChecking" then
		return "targetBusy" -- Grund (Land/Alter) nicht an andere verraten
	end
	return problem
end

--[[
	`acceptor` nimmt die Anfrage an. Prüft beide Seiten erneut und öffnet das Handelsfenster.
	Die Anfrage ist danach in jedem Fall verbraucht.
]]
local function acceptRequest(request: Request, acceptor: Player): Reply
	local requester = if request.from == acceptor then request.to else request.from
	removeRequest(request)

	if shuttingDown then
		return failure("shutdown")
	end
	local ownProblem = startProblem(acceptor)
	if ownProblem ~= nil then
		sendRequestClosed(request.from, request.to, "outgoing", "failed")
		return failure(ownProblem)
	end
	local otherProblem = startProblemAsTarget(requester)
	if otherProblem ~= nil then
		if request.from ~= acceptor then
			sendRequestClosed(request.from, request.to, "outgoing", "failed")
		end
		return failure(otherProblem, requester.DisplayName)
	end

	sendRequestClosed(request.from, request.to, "outgoing", "accepted")
	-- Alle anderen offenen Anfragen der beiden sind jetzt hinfällig.
	clearRequestsFor(request.from, "busy")
	clearRequestsFor(request.to, "busy")

	local session = createSession(request.from, request.to)
	pushState(session)
	return success({ sessionId = session.id })
end

---------------------------------------------------------------------------
-- Remote-Handler (keiner wartet)
---------------------------------------------------------------------------

local function onSendRequest(player: Player, targetUserId: any): Reply
	if shuttingDown then
		return failure("shutdown")
	end
	if type(targetUserId) ~= "number" or targetUserId ~= targetUserId or targetUserId % 1 ~= 0 then
		return failure("invalidArgument")
	end
	if targetUserId == player.UserId then
		return failure("self")
	end
	local target = Players:GetPlayerByUserId(targetUserId)
	if target == nil or target == player then
		return failure("targetNotFound")
	end

	local ownProblem = startProblem(player)
	if ownProblem ~= nil then
		return failure(ownProblem)
	end

	-- Der andere hat mich schon gefragt: das gilt als Annahme.
	local crossList = incoming[player]
	local cross = if crossList ~= nil then crossList[target] else nil
	if cross ~= nil then
		return acceptRequest(cross, player)
	end

	local existing = outgoing[player]
	if existing ~= nil then
		if existing.to == target then
			return failure("requestAlreadySent", target.DisplayName)
		end
		return failure("requestOutstanding", existing.to.DisplayName)
	end

	-- Anfragen-Spam begrenzen.
	local now = os.clock()
	local key = pairKey(player, target)
	local cooldownUntil = pairCooldownUntil[key]
	if cooldownUntil ~= nil and now < cooldownUntil then
		return failure("requestCooldown", tostring(math.ceil(cooldownUntil - now)))
	end
	local times = requestTimes[player.UserId]
	if times == nil then
		times = {}
		requestTimes[player.UserId] = times
	end
	while #times > 0 and now - times[1] >= 60 do
		table.remove(times, 1)
	end
	if #times >= numberSetting("maxRequestsPerMinute", 6) then
		return failure("requestRateLimit")
	end

	-- Zustand des anderen.
	local targetProblem = startProblemAsTarget(target)
	if targetProblem ~= nil then
		return failure(targetProblem, target.DisplayName)
	end
	if not requestsEnabled(target) then
		-- Auch hier die Wartezeit setzen, damit niemand durch Dauerfragen nervt oder ausspäht.
		pairCooldownUntil[key] = now + numberSetting("requestCooldownSamePlayerSeconds", 15)
		return failure("targetDeclinesRequests", target.DisplayName)
	end
	if countIncoming(target) >= numberSetting("maxIncomingRequests", 5) then
		return failure("targetTooManyRequests", target.DisplayName)
	end

	local timeout = math.max(1, numberSetting("requestTimeoutSeconds", 30))
	local request: Request = { from = player, to = target, expiresAt = now + timeout }
	outgoing[player] = request
	local list = incoming[target]
	if list == nil then
		list = {}
		incoming[target] = list
	end
	list[player] = request
	table.insert(times, now)
	pairCooldownUntil[key] = now + numberSetting("requestCooldownSamePlayerSeconds", 15)

	send(remoteRequestReceived, target, buildRequestInfo(request))
	return success({
		message = text("requestSent", target.DisplayName),
		request = buildRequestInfo(request),
	})
end

local function onCancelRequest(player: Player): Reply
	local request = outgoing[player]
	if request == nil then
		return failure("noRequest")
	end
	removeRequest(request)
	sendRequestClosed(request.to, player, "incoming", "cancelled")
	return success()
end

local function onRespondRequest(player: Player, fromUserId: any, accept: any): Reply
	if type(fromUserId) ~= "number" or fromUserId ~= fromUserId or fromUserId % 1 ~= 0 then
		return failure("invalidArgument")
	end
	if type(accept) ~= "boolean" then
		return failure("invalidArgument")
	end
	local from = Players:GetPlayerByUserId(fromUserId)
	local list = incoming[player]
	local request = if from ~= nil and list ~= nil then list[from] else nil
	if request == nil or from == nil then
		return failure("requestNotFound")
	end
	if not accept then
		removeRequest(request)
		pairCooldownUntil[pairKey(from, player)] = os.clock() + numberSetting("declineCooldownSeconds", 60)
		sendRequestClosed(from, player, "outgoing", "declined")
		return success()
	end
	return acceptRequest(request, player)
end

--- Gemeinsamer Anfang der Fenster-Handler: Handel suchen, prüfen, eigene Seite liefern.
local function getEditableSession(player: Player): (Session?, Reply?)
	local session = sessionByPlayer[player]
	if session == nil or session.closed then
		return nil, failure("noSession")
	end
	if session.phase == "Executing" then
		return nil, failure("executing")
	end
	if not revalidate(session) then
		return nil, failure("tradeCancelled")
	end
	if session.phase == "Executing" then
		return nil, failure("executing")
	end
	return session, nil
end

local function onAddDino(player: Player, uid: any): Reply
	if type(uid) ~= "string" or #uid == 0 or #uid > 64 then
		return failure("invalidArgument")
	end
	local session, problemReply = getEditableSession(player)
	if session == nil then
		return problemReply or failure("noSession")
	end
	if session.phase ~= "Editing" then
		return failure("lockedPhase")
	end

	local index = sideIndexOf(session, player)
	local side = session.sides[index]
	local other = session.sides[3 - index]

	if side.set[uid] then
		return failure("alreadyOffered")
	end
	if #side.order >= MAX_PER_SIDE then
		return failure("tooMany", MAX_PER_SIDE)
	end
	local profile = Data.getProfile(player)
	if profile == nil then
		return failure("notLoaded")
	end
	local problem = dinoProblem(profile, uid)
	if problem ~= nil then
		return failure(problem)
	end
	-- Der Empfänger braucht Platz für alles, was er bekäme (abzüglich dessen, was er abgibt).
	if Data.getFreeSlots(other.player) + #other.order < #side.order + 1 then
		return failure("partnerNoSpace", other.displayName)
	end

	table.insert(side.order, uid)
	side.set[uid] = true
	commitChange(session)
	return success({ revision = session.revision })
end

local function onRemoveDino(player: Player, uid: any): Reply
	if type(uid) ~= "string" or #uid == 0 or #uid > 64 then
		return failure("invalidArgument")
	end
	local session, problemReply = getEditableSession(player)
	if session == nil then
		return problemReply or failure("noSession")
	end
	if session.phase ~= "Editing" then
		return failure("lockedPhase")
	end

	local side = session.sides[sideIndexOf(session, player)]
	local position = table.find(side.order, uid)
	if not side.set[uid] or position == nil then
		return failure("notOffered")
	end
	table.remove(side.order, position)
	side.set[uid] = nil
	commitChange(session)
	return success({ revision = session.revision })
end

local function onSetReady(player: Player, ready: any, revision: any): Reply
	if type(ready) ~= "boolean" then
		return failure("invalidArgument")
	end
	local session, problemReply = getEditableSession(player)
	if session == nil then
		return problemReply or failure("noSession")
	end

	local index = sideIndexOf(session, player)
	local side = session.sides[index]
	local other = session.sides[3 - index]

	if not ready then
		if session.phase == "Editing" then
			if side.ready then
				side.ready = false
				session.lastActivity = os.clock()
				pushState(session)
			end
		else
			-- Sperrzeit oder Bestätigung läuft: zurück in den offenen Zustand, beide "Bereit" weg.
			resetReady(session)
			session.lastActivity = os.clock()
			notify(other.player, "partnerUnready", side.displayName)
			pushState(session)
		end
		return success({ revision = session.revision })
	end

	if session.phase ~= "Editing" or side.ready then
		-- Schon bereit (z. B. Doppelklick): nichts zu tun.
		return success({ revision = session.revision })
	end
	if type(revision) ~= "number" or revision ~= session.revision then
		return failure("staleRevision")
	end
	if #side.order + #other.order == 0 then
		return failure("emptyTrade")
	end
	if not TradeConfig.allowOneSidedTrades and (#side.order == 0 or #other.order == 0) then
		return failure("oneSided")
	end
	if not hasSpace(side, other) then
		return failure("noSpace")
	end
	if not hasSpace(other, side) then
		return failure("partnerNoSpace", other.displayName)
	end

	side.ready = true
	session.lastActivity = os.clock()
	if other.ready then
		startLock(session)
	end
	pushState(session)
	return success({ revision = session.revision })
end

local function onConfirm(player: Player, revision: any): Reply
	local session = sessionByPlayer[player]
	if session == nil or session.closed then
		return failure("noSession")
	end
	if session.phase == "Executing" then
		-- Zweiter Klick, nachdem schon beide bestätigt haben: nichts zu tun.
		return success()
	end
	if not revalidate(session) then
		return failure("tradeCancelled")
	end
	if session.phase == "Executing" then
		return success()
	end
	if session.phase == "Locked" then
		return failure("countdownRunning")
	end
	if session.phase ~= "Confirming" then
		return failure("notReady")
	end
	if type(revision) ~= "number" or revision ~= session.revision then
		return failure("staleRevision")
	end

	local index = sideIndexOf(session, player)
	local side = session.sides[index]
	local other = session.sides[3 - index]
	if side.confirmed then
		-- Doppelklick: zählt nur einmal.
		return success()
	end
	side.confirmed = true
	session.lastActivity = os.clock()

	if other.confirmed then
		-- Genau hier und nur hier beginnt das Ausführen. Der Zustand wechselt, bevor irgendetwas
		-- wartet. Jeder weitere Aufruf sieht "Executing" und ändert nichts mehr.
		session.phase = "Executing"
		session.confirmDeadline = nil
		task.spawn(executeSession, session)
	else
		pushState(session)
	end
	return success()
end

local function onCancel(player: Player): Reply
	local session = sessionByPlayer[player]
	if session == nil or session.closed then
		return failure("noSession")
	end
	if session.phase == "Executing" then
		return failure("executing")
	end
	cancelSession(session, "cancelled", sideIndexOf(session, player))
	return success()
end

local function onSetRequestsEnabled(player: Player, enabled: any): Reply
	if type(enabled) ~= "boolean" then
		return failure("invalidArgument")
	end
	local ok, err = Data.setSetting(player, TradeConfig.settingKey, enabled)
	if not ok then
		return failure(if err == "notLoaded" then "notLoaded" else "settingFailed")
	end
	if not enabled then
		-- Offene Anfragen an mich gelten als abgelehnt.
		local list = incoming[player]
		if list ~= nil then
			local requests: { Request } = {}
			for _, request in list do
				table.insert(requests, request)
			end
			for _, request in requests do
				removeRequest(request)
				sendRequestClosed(request.from, player, "outgoing", "declined")
			end
		end
	end
	return success({ enabled = enabled })
end

local function onGetState(player: Player): Reply
	local incomingList: { any } = {}
	local list = incoming[player]
	if list ~= nil then
		for _, request in list do
			table.insert(incomingList, buildRequestInfo(request))
		end
	end
	local own = outgoing[player]

	local sessionState: any = nil
	local session = sessionByPlayer[player]
	if session ~= nil and not session.closed then
		local views = { buildViews(session.sides[1]), buildViews(session.sides[2]) }
		sessionState = buildState(session, sideIndexOf(session, player), views)
	end

	return success({
		requestsEnabled = requestsEnabled(player),
		incoming = incomingList,
		outgoing = if own ~= nil then buildRequestInfo(own) else nil,
		session = sessionState,
		maxPerSide = MAX_PER_SIDE,
		lockSeconds = numberSetting("lockSeconds", 3),
	})
end

--[[
	Phase 2 UI (Agent INVENTAR, 09.12.2026): Inventar des Partners für das Handelsfenster (wie Referenz 05_Handel:
	beide Inventare nebeneinander). Nur lesen, nur während eines laufenden Handels und nur der eigene Partner.
	Liefert die Dinos, die der Partner anbieten dürfte (dinoProblem == nil) oder schon anbietet, als DinoView,
	nach Seltenheit und Level sortiert, höchstens PARTNER_VIEW_MAX. Ändert nichts; alles mit Wert bleibt bei
	AddDino/SetReady/Confirm. Tempolimit wie alle Handels-Funktionen (TradeConfig.rateLimits, sonst 2/s).
	STUDIO-TEST: zwei Spieler, Partner mit vielen Dinos -> Liste vollständig, gesperrte/Pets/Park fehlen.
]]
local PARTNER_VIEW_MAX = 300

local function onGetPartnerDinos(player: Player): Reply
	local session = sessionByPlayer[player]
	if session == nil or session.closed then
		return failure("noSession")
	end
	local partnerSide = session.sides[3 - sideIndexOf(session, player)]
	local profile = Data.getProfile(partnerSide.player)
	if profile == nil then
		return failure("notLoaded")
	end
	local views: { any } = {}
	for uid, dino in profile.dinos do
		if partnerSide.set[uid] or dinoProblem(profile, uid) == nil then
			local record = dino
			if type(record.uid) ~= "string" then
				record = table.clone(dino)
				record.uid = uid
			end
			table.insert(views, DinoView.fromDino(record, profile))
		end
	end
	table.sort(views, function(a, b)
		local ra, rb = tonumber(a.rarityOrder) or 0, tonumber(b.rarityOrder) or 0
		if ra ~= rb then
			return ra > rb
		end
		local la, lb = tonumber(a.level) or 1, tonumber(b.level) or 1
		if la ~= lb then
			return la > lb
		end
		return tostring(a.uid) < tostring(b.uid)
	end)
	local total = #views
	while #views > PARTNER_VIEW_MAX do
		table.remove(views)
	end
	return success({ sessionId = session.id, dinos = views, total = total })
end

local function onGetHistory(player: Player): Reply
	local profile = Data.getProfile(player)
	if profile == nil then
		return failure("notLoaded")
	end
	local function expand(list: any): { any }
		local views: { any } = {}
		if type(list) == "table" then
			for _, entry in list do
				local view = DinoView.fromCompact(entry)
				if view ~= nil then
					table.insert(views, view)
				end
			end
		end
		return views
	end

	local result: { any } = {}
	local store = if type(profile.extra) == "table" then profile.extra.Trade else nil
	local history = if type(store) == "table" then store.history else nil
	if type(history) == "table" then
		-- Neueste zuerst.
		for index = #history, 1, -1 do
			local entry = history[index]
			if type(entry) == "table" then
				table.insert(result, {
					at = entry.at,
					partnerUserId = entry.partnerUserId,
					partnerName = entry.partnerName,
					given = expand(entry.given),
					received = expand(entry.received),
				})
			end
		end
	end
	return success({ history = result })
end

---------------------------------------------------------------------------
-- Überwachung
---------------------------------------------------------------------------

--[[
	Ein Handel dieses Spielers endete mit "wird noch geprüft". Sobald der Spielstand-Dienst ihn
	geklärt hat (kein offener Handel mehr), dem Spieler sagen, wie es ausging.
]]
local function reportResolvedTrade(player: Player)
	local watch = unresolved[player]
	if watch == nil or Data.isTradeBusy(player) then
		return
	end
	local profile = Data.getProfile(player)
	if profile == nil then
		return
	end
	unresolved[player] = nil

	local completed: boolean
	if #watch.received > 0 then
		-- Abgeschlossen, wenn die Dinos des anderen jetzt hier liegen.
		completed = false
		for _, uid in watch.received do
			if profile.dinos[uid] ~= nil then
				completed = true
				break
			end
		end
	else
		-- Reines Geschenk: abgeschlossen, wenn die eigenen Dinos weg sind.
		completed = true
		for _, uid in watch.given do
			if profile.dinos[uid] ~= nil then
				completed = false
				break
			end
		end
	end
	notify(player, if completed then "pendingCompleted" else "pendingAborted")
end

--- Spieler geht (oder sein Spielstand wird freigegeben): Anfragen weg, Handel abbrechen.
local function handlePlayerGone(player: Player)
	unresolved[player] = nil
	clearRequestsFor(player, "left")
	local session = sessionByPlayer[player]
	if session ~= nil and not session.closed then
		-- Läuft Data.executeTrade schon, entscheidet es allein (ganz oder gar nicht). Das Ergebnis
		-- wird danach zugestellt und der Handel dort geschlossen.
		if session.phase ~= "Executing" then
			cancelSession(session, "left", sideIndexOf(session, player))
		end
	end
end

local function collectSessions(): { Session }
	local list: { Session } = {}
	local seen: { [Session]: boolean } = {}
	for _, session in sessionByPlayer do
		if not seen[session] then
			seen[session] = true
			table.insert(list, session)
		end
	end
	return list
end

local function watchOnce()
	local now = os.clock()

	-- Abgelaufene Anfragen.
	local expired: { Request } = {}
	for _, request in outgoing do
		if now >= request.expiresAt or not isPresent(request.from) or not isPresent(request.to) then
			table.insert(expired, request)
		end
	end
	for _, request in expired do
		removeRequest(request)
		sendRequestClosed(request.from, request.to, "outgoing", "expired")
		sendRequestClosed(request.to, request.from, "incoming", "expired")
	end

	-- Laufende Handel: Kampf begonnen, Spielstand weg, Dino nicht mehr handelbar, Zeit abgelaufen.
	local idleLimit = math.max(10, numberSetting("sessionIdleSeconds", 180))
	for _, session in collectSessions() do
		if session.closed or session.phase == "Executing" then
			continue
		end
		if now - session.lastActivity >= idleLimit then
			cancelSession(session, "timeout", nil)
			continue
		end
		if not revalidate(session) then
			continue
		end
		if
			session.phase == "Confirming"
			and session.confirmDeadline ~= nil
			and now >= session.confirmDeadline
		then
			resetReady(session)
			for _, side in session.sides do
				notify(side.player, "confirmTimeout")
			end
			pushState(session)
		end
	end
end

local function cleanupSpamTables()
	local now = os.clock()
	local staleKeys: { string } = {}
	for key, untilClock in pairCooldownUntil do
		if now >= untilClock then
			table.insert(staleKeys, key)
		end
	end
	for _, key in staleKeys do
		pairCooldownUntil[key] = nil
	end
	local staleUsers: { number } = {}
	for userId, times in requestTimes do
		while #times > 0 and now - times[1] >= 60 do
			table.remove(times, 1)
		end
		if #times == 0 then
			table.insert(staleUsers, userId)
		end
	end
	for _, userId in staleUsers do
		requestTimes[userId] = nil
	end
end

local function watchLoop()
	local interval = math.max(0.1, numberSetting("watchIntervalSeconds", 0.5))
	local sinceCleanup = 0
	while not shuttingDown do
		task.wait(interval)
		local ok, err = pcall(watchOnce)
		if not ok then
			warn(`[Trade] Fehler in der Überwachung: {tostring(err)}`)
		end
		sinceCleanup += interval
		if sinceCleanup >= 30 then
			sinceCleanup = 0
			pcall(cleanupSpamTables)
		end
	end
end

--- Server fährt herunter: alle Handel abbrechen, die noch nicht ausgeführt werden.
local function onClose()
	shuttingDown = true
	for _, session in collectSessions() do
		cancelSession(session, "shutdown", nil)
	end
	local senders: { Player } = {}
	for player in outgoing do
		table.insert(senders, player)
	end
	for _, player in senders do
		clearRequestsFor(player, "expired")
	end
end

---------------------------------------------------------------------------
-- Remotes anlegen
---------------------------------------------------------------------------

local function bindFunction(name: string, handler: any)
	local remote: RemoteFunction = Net.func(SYSTEM, name)
	local limits = TradeConfig.rateLimits
	local perSecond = if type(limits) == "table" and type(limits[name]) == "number" then limits[name] else 2
	local limitKey = SYSTEM .. "." .. name

	remote.OnServerInvoke = function(player: Player, ...: any): Reply
		if not Net.rateLimit(player, limitKey, perSecond) then
			return failure("rateLimited")
		end
		local ok, result = pcall(handler, player, ...)
		if not ok then
			warn(`[Trade] Fehler in {name} (Spieler {player.Name}): {tostring(result)}`)
			return failure("internalError")
		end
		if type(result) ~= "table" then
			return failure("internalError")
		end
		return result
	end
end

---------------------------------------------------------------------------
-- Öffentliche Funktionen
---------------------------------------------------------------------------

--- true, solange der Spieler in einem Handelsfenster ist (vom Annehmen der Anfrage bis das
--- Ergebnis feststeht, auch während Data.executeTrade läuft). Vertrag für Labor und Kampf.
function TradeService.isTrading(player: Player): boolean
	if typeof(player) ~= "Instance" then
		return false
	end
	local session = sessionByPlayer[player]
	return session ~= nil and not session.closed
end

--- true, wenn dieser Dino gerade im Angebot eines laufenden Handels liegt. Andere Dienste
--- können damit z. B. den Verkauf sperren. (Nötig ist das nicht: Der Handel bemerkt es selbst.)
function TradeService.isDinoInTrade(player: Player, uid: string): boolean
	if typeof(player) ~= "Instance" or type(uid) ~= "string" then
		return false
	end
	local session = sessionByPlayer[player]
	if session == nil or session.closed then
		return false
	end
	return session.sides[sideIndexOf(session, player)].set[uid] == true
end

--- Bricht den Handel des Spielers ab, z. B. wenn ein Kampf beginnt. Nichts wird übertragen.
--- Rückgabe: true, wenn ein Handel abgebrochen wurde. false auch dann, wenn der Handel schon
--- ausgeführt wird (dann isTrading abwarten).
function TradeService.cancelTrade(player: Player): boolean
	if typeof(player) ~= "Instance" then
		return false
	end
	local session = sessionByPlayer[player]
	if session == nil or session.closed then
		return false
	end
	return cancelSession(session, "battle", sideIndexOf(session, player))
end

function TradeService:Init()
	-- Remotes früh anlegen, damit der Client nicht auf sie warten muss.
	remoteRequestReceived = Net.event(SYSTEM, "RequestReceived")
	remoteRequestClosed = Net.event(SYSTEM, "RequestClosed")
	remoteSessionState = Net.event(SYSTEM, "SessionState")
	remoteSessionClosed = Net.event(SYSTEM, "SessionClosed")
	remoteNotice = Net.event(SYSTEM, "Notice")
end

function TradeService:Start()
	if started then
		return
	end
	started = true

	if remoteNotice == nil then
		TradeService:Init()
	end
	resolveBattleService()
	resolveMonetizationService()

	bindFunction("SendRequest", onSendRequest)
	bindFunction("CancelRequest", onCancelRequest)
	bindFunction("RespondRequest", onRespondRequest)
	bindFunction("AddDino", onAddDino)
	bindFunction("RemoveDino", onRemoveDino)
	bindFunction("SetReady", onSetReady)
	bindFunction("Confirm", onConfirm)
	bindFunction("Cancel", onCancel)
	bindFunction("SetRequestsEnabled", onSetRequestsEnabled)
	bindFunction("GetState", onGetState)
	bindFunction("GetHistory", onGetHistory)
	bindFunction("GetPartnerDinos", onGetPartnerDinos) -- Phase 2 UI: Inventar des Partners (nur lesen)

	Players.PlayerRemoving:Connect(handlePlayerGone)
	Data.ProfileReleasing:Connect(function(player: Player)
		handlePlayerGone(player)
	end)
	-- Jede Änderung am Spielstand eines Handelnden sofort gegen das Angebot prüfen
	-- (verkauft, fusioniert, geschützt, als Begleiter gewählt, Inventar gefüllt ...).
	Data.ProfileChanged:Connect(function(player: Player, what: any)
		local session = sessionByPlayer[player]
		if session ~= nil and not session.closed and session.phase ~= "Executing" then
			revalidate(session)
		end
		if what == "trade" and unresolved[player] ~= nil then
			reportResolvedTrade(player)
		end
	end)

	game:BindToClose(onClose)
	task.spawn(watchLoop)
end

return TradeService
