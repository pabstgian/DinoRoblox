--!strict
--[[
	Data/Sessions.luau – Laden, Sitzungssperre, Autosave, Speichern beim Verlassen, BindToClose.

	Eine "Sitzung" gehört zu genau einem Beitritt eines Spielers (einer Player-Instanz) und
	durchläuft diese Zustände:

	    loading  -> active -> releasing -> released
	         \________________________________^   (Laden fehlgeschlagen oder Spieler ging vorher)

	Gespeicherter Datensatz im DataStore (ein Schlüssel pro Spieler):

	    {
	        meta = {
	            lock = { jobId, sessionId, placeId, acquiredAt, lastSeen } oder nil,
	            lastSessionId, createdAt, saveCount, lastSaveAt, loadCount,
	        },
	        data = <Profil>,
	    }

	SICHERHEITS-REGELN (bitte beim Ändern beachten)
	 1. Geschrieben wird nur über UpdateAsync, und nur wenn die Sperre im Datensatz dieser
	    Sitzung gehört (sessionId). Sonst wird nichts geschrieben und die Sitzung endet.
	 2. Die Funktionen in UpdateAsync warten nie und setzen ihre Ergebnis-Variablen bei
	    jedem Aufruf neu (Roblox kann sie mehrmals aufrufen).
	 3. Pro Sitzung läuft nie mehr als ein Schreibvorgang gleichzeitig (saveBusy). So kann
	    ein älterer Stand nie einen neueren überschreiben.
	 4. Pro UserId gibt es auf diesem Server nie zwei Sitzungen gleichzeitig (busyUsers):
	    ein neuer Beitritt wartet, bis die alte Sitzung fertig gespeichert hat.
	 5. Ein Profil wird nur benutzt, wenn das Laden sicher geklappt hat. Bei jedem Zweifel
	    wird der Spieler gekickt, und im DataStore wird nichts überschrieben.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(script.Parent.DataConfig)
local Migrations = require(script.Parent.Migrations)
local ProfileOps = require(script.Parent.ProfileOps)
local Signal = require(script.Parent.Signal)
local Store = require(script.Parent.Store)
local Util = require(script.Parent.Util)

local ProfileTypes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"):WaitForChild("Profile"))

export type Session = {
	player: Player,
	userId: number,
	key: string,
	--- Eindeutig pro Sitzung; steht in der Sperre im DataStore.
	sessionId: string,
	--- "loading" | "active" | "releasing" | "released"
	state: string,
	profile: any,
	--- Zählt jede Änderung am Profil.
	version: number,
	--- Version, die sicher im DataStore liegt.
	savedVersion: number,
	--- true, solange ein Schreibvorgang läuft.
	saveBusy: boolean,
	--- The test console holds off new profile users until reset fails or the player leaves.
	resetting: boolean?,
	--- Anzahl laufender Handel, an denen diese Sitzung beteiligt ist.
	tradeBusy: number,
	--- Spieler ging, während noch geladen wurde.
	cancelled: boolean,
	finalized: boolean,
	holdsUserMutex: boolean,
	lastSaveClock: number,
	nextAutosaveClock: number,
	--- PurchaseId -> Version, ab der der Beleg sicher gespeichert ist (nur Belege dieser Sitzung).
	receiptVersions: { [string]: number },
	--- Trade-ID -> Version, ab der der Abschluss des Handels sicher gespeichert ist.
	journalDone: { [string]: number },
}

export type Hooks = {
	--- Läuft nach dem Laden, bevor das Profil freigegeben wird (darf warten).
	beforeActivate: ((session: Session) -> ())?,
	--- Läuft nach jedem erfolgreichen Speichern (in eigenem Thread).
	afterSave: ((session: Session) -> ())?,
}

local Sessions = {}

--- (player, profile) – Profil ist geladen und darf benutzt werden.
Sessions.ProfileLoaded = Signal.new()
--- (player, profile) – letzte Gelegenheit für Änderungen, direkt vor dem letzten Speichern.
Sessions.ProfileReleasing = Signal.new()
--- (player, what) – das Profil wurde geändert; `what` nennt den Bereich (z. B. "dinos").
Sessions.ProfileChanged = Signal.new()

--- Kennung dieses Servers. In Studio ist game.JobId leer, dann eine Zufalls-ID.
Sessions.ServerId = if game.JobId ~= "" then game.JobId else "studio-" .. HttpService:GenerateGUID(false)

local SERVER_ID: string = Sessions.ServerId

local sessionsByPlayer: { [Player]: Session } = {}
--- UserIds, für die auf diesem Server gerade eine Sitzung lädt, läuft oder speichert.
local busyUsers: { [number]: boolean } = {}
local hooks: Hooks = {}
local started = false
local shuttingDown = false

local function logInfo(message: string)
	print(`[Data] {message}`)
end

local function logWarn(message: string)
	warn(`[Data] {message}`)
end

local function kick(player: Player, message: string)
	pcall(function()
		player:Kick(message)
	end)
end

local function playerIsGone(session: Session): boolean
	return session.cancelled or not session.player:IsDescendantOf(game)
end

--- Beendet eine Sitzung endgültig (ohne Speichern) und gibt die UserId auf diesem Server frei.
local function finalizeSession(session: Session)
	if session.finalized then
		return
	end
	session.finalized = true
	session.state = "released"
	if sessionsByPlayer[session.player] == session then
		sessionsByPlayer[session.player] = nil
	end
	if session.holdsUserMutex then
		session.holdsUserMutex = false
		busyUsers[session.userId] = nil
	end
end

local function runAfterSaveHook(session: Session)
	local afterSave = hooks.afterSave
	if afterSave then
		task.spawn(afterSave, session)
	end
end

---------------------------------------------------------------------------
-- Schreiben
---------------------------------------------------------------------------

--[[
	Schreibt den aktuellen Stand der Sitzung (ein UpdateAsync mit Wiederholungen).
	release = true: gibt dabei die Sperre frei (letztes Speichern).
	Der Aufrufer muss saveBusy halten.
	Rückgabe: (true, "saved") | (false, "lockLost") | (false, "error")
]]
local function writeSession(session: Session, release: boolean): (boolean, string)
	-- Momentaufnahme: genau dieser Stand wird geschrieben, auch wenn sich das Profil
	-- während des Wartens weiter ändert.
	local issues: { string } = {}
	local snapshot = Util.sanitizeCopy(session.profile, "profile", issues)
	local snapshotVersion = session.version
	for index, issue in issues do
		if index > 10 then
			logWarn(`Profil {session.userId}: ... und {#issues - 10} weitere Probleme`)
			break
		end
		logWarn(`Profil {session.userId}: nicht speicherbarer Wert repariert: {issue}`)
	end
	if type(snapshot) ~= "table" then
		logWarn(`Profil {session.userId}: Momentaufnahme fehlgeschlagen, es wird nicht gespeichert`)
		return false, "error"
	end
	-- 21.12.2026: gespeichert wird immer das Dino-Konto in coins/currency (Config/Dragons.inWallet)
	ProfileOps.switchWallet(snapshot :: any, false)
	ProfileOps.switchTeam(snapshot :: any, false) -- 22.12.2026: und das Dino-Team in team

	if ProfileOps.getDinoCount(session.profile) >= Config.SizeCheckMinDinos then
		local okSize, encoded = pcall(function(): string
			return HttpService:JSONEncode(snapshot)
		end)
		if okSize and #encoded > Config.SizeWarnBytes then
			logWarn(
				`Profil {session.userId} ist {#encoded} Zeichen gross (DataStore-Grenze 4194304). Inventar-Maximum prüfen!`
			)
		end
	end

	local userIds: { number }? = if session.userId > 0 then { session.userId } else nil
	local outcome = "error"

	local ok, err = Store.update(Config.ProfileStoreName, session.key, function(old: any): ...any
		outcome = "error"
		if type(old) ~= "table" or type(old.meta) ~= "table" then
			-- Datensatz fehlt oder ist unlesbar: nichts anfassen.
			outcome = "lockLost"
			return nil
		end

		local meta = old.meta
		local lock = meta.lock
		if type(lock) ~= "table" or lock.sessionId ~= session.sessionId then
			if release and lock == nil and meta.lastSessionId == session.sessionId then
				-- Ein früherer Versuch dieser Freigabe hat schon geschrieben (Fehler kam erst danach).
				outcome = "saved"
			else
				outcome = "lockLost"
			end
			return nil
		end

		local now = os.time()
		if release then
			meta.lock = nil
			meta.lastSessionId = session.sessionId
		else
			lock.lastSeen = now
		end
		meta.saveCount = (tonumber(meta.saveCount) or 0) + 1
		meta.lastSaveAt = now

		outcome = "saved"
		return { meta = meta, data = snapshot }, userIds
	end)

	if not ok then
		logWarn(`Profil {session.userId}: Speichern fehlgeschlagen: {err}`)
		return false, "error"
	end
	if outcome == "saved" then
		if snapshotVersion > session.savedVersion then
			session.savedVersion = snapshotVersion
		end
		session.lastSaveClock = os.clock()
		return true, "saved"
	end
	return false, outcome
end

--- Gibt nur die Sperre frei, ohne die Daten anzufassen (für Sitzungen, die nie aktiv wurden).
local function releaseLockOnly(session: Session)
	local userIds: { number }? = if session.userId > 0 then { session.userId } else nil
	Store.update(Config.ProfileStoreName, session.key, function(old: any): ...any
		if type(old) ~= "table" or type(old.meta) ~= "table" then
			return nil
		end
		local lock = old.meta.lock
		if type(lock) ~= "table" or lock.sessionId ~= session.sessionId then
			return nil
		end
		old.meta.lock = nil
		old.meta.lastSessionId = session.sessionId
		return old, userIds
	end, { attempts = 3 })
end

--- Die Sperre gehört nicht mehr dieser Sitzung: Sitzung beenden, Spieler trennen. Nichts wird geschrieben.
local function handleLockLost(session: Session)
	if session.finalized then
		return
	end
	logWarn(
		`Profil {session.userId}: Sitzungssperre verloren (ein anderer Server hat übernommen). Die Sitzung wird beendet, ohne zu speichern.`
	)
	if session.state == "active" then
		Sessions.ProfileReleasing:Fire(session.player, session.profile)
	end
	finalizeSession(session)
	kick(session.player, Config.Messages.LockLost)
end

--[[
	Speichert eine Sitzung (ohne die Sperre freizugeben).
	critical  = true: ohne die saveNow-Bremse (Handel, Käufe, Autosave).
	heartbeat = true: auch schreiben, wenn sich nichts geändert hat (erneuert die Sperre).
	Rückgabe: true, wenn der Stand vom Zeitpunkt des Aufrufs sicher gespeichert ist.
]]
local function saveSession(session: Session, critical: boolean, heartbeat: boolean): boolean
	local wantVersion = session.version

	if not critical then
		while
			session.state == "active"
			and session.savedVersion < wantVersion
			and os.clock() - session.lastSaveClock < Config.SaveNowMinInterval
		do
			task.wait(0.25)
		end
	end

	while session.saveBusy do
		task.wait()
	end

	if session.finalized or session.state == "released" then
		return session.savedVersion >= wantVersion
	end
	if not heartbeat and session.savedVersion >= wantVersion then
		return true
	end

	session.saveBusy = true
	local success, saved, outcome = pcall(writeSession, session, false)
	session.saveBusy = false

	if not success then
		logWarn(`Profil {session.userId}: Fehler beim Speichern: {tostring(saved)}`)
		session.nextAutosaveClock = os.clock() + Config.AutosaveRetryInterval
		return false
	end
	if saved then
		session.nextAutosaveClock = os.clock() + Config.AutosaveInterval
		runAfterSaveHook(session)
		return session.savedVersion >= wantVersion
	end
	if outcome == "lockLost" then
		handleLockLost(session)
	else
		session.nextAutosaveClock = os.clock() + Config.AutosaveRetryInterval
	end
	return false
end

---------------------------------------------------------------------------
-- Freigeben (Spieler verlässt den Server / Server fährt herunter)
---------------------------------------------------------------------------

local function releaseSession(session: Session)
	if session.state == "loading" then
		session.cancelled = true
		return
	end
	if session.state ~= "active" then
		return
	end

	-- Letzte Gelegenheit für andere Systeme. Empfänger müssen ihre Änderungen sofort machen
	-- (ohne zu warten), danach nimmt die API keine Änderungen mehr an.
	Sessions.ProfileReleasing:Fire(session.player, session.profile)
	if session.state ~= "active" then
		return
	end
	session.state = "releasing"

	-- Ein laufender Handel wird erst zu Ende geführt (er ändert beide Profile).
	while session.tradeBusy > 0 and not session.finalized do
		local deadline = Store.getGlobalDeadline()
		if deadline and os.clock() >= deadline then
			break
		end
		task.wait()
	end
	while session.saveBusy and not session.finalized do
		task.wait()
	end
	if session.finalized then
		return
	end

	session.saveBusy = true
	local startClock = os.clock()
	local saved = false
	while true do
		local success, ok, outcome = pcall(writeSession, session, true)
		if success and ok then
			saved = true
			break
		end
		if success and outcome == "lockLost" then
			logWarn(`Profil {session.userId}: Sperre beim letzten Speichern nicht mehr vorhanden, nichts geschrieben.`)
			break
		end
		if not success then
			logWarn(`Profil {session.userId}: Fehler beim letzten Speichern: {tostring(ok)}`)
		end
		local deadline = Store.getGlobalDeadline()
		if deadline and os.clock() + Config.ReleaseRetryDelay >= deadline then
			break
		end
		if os.clock() - startClock >= Config.ReleaseMaxSeconds then
			break
		end
		task.wait(Config.ReleaseRetryDelay)
	end
	session.saveBusy = false

	if saved then
		runAfterSaveHook(session)
	else
		logWarn(
			`!!! Profil {session.userId} ({session.player.Name}) konnte beim Verlassen NICHT gespeichert werden. Verloren ist höchstens der Fortschritt seit dem letzten erfolgreichen Speichern.`
		)
	end
	finalizeSession(session)
end

---------------------------------------------------------------------------
-- Laden
---------------------------------------------------------------------------

local function failLoad(session: Session, message: string, detail: string)
	logWarn(`Profil {session.userId} ({session.player.Name}) nicht geladen: {detail}`)
	finalizeSession(session)
	kick(session.player, message)
end

local function loadSession(session: Session)
	local userId = session.userId

	Store.init()

	-- 1. Auf eine frühere Sitzung desselben Spielers auf DIESEM Server warten
	--    (schnelles Verlassen und Wiederbeitreten, während noch gespeichert wird).
	local mutexWaitStart = os.clock()
	while busyUsers[userId] do
		if playerIsGone(session) or shuttingDown then
			finalizeSession(session)
			return
		end
		if os.clock() - mutexWaitStart >= Config.LoadMutexMaxWait then
			failLoad(session, Config.Messages.LoadBusy, "frühere Sitzung auf diesem Server speichert noch")
			return
		end
		task.wait(0.2)
	end
	if playerIsGone(session) or shuttingDown then
		finalizeSession(session)
		return
	end
	busyUsers[userId] = true
	session.holdsUserMutex = true

	-- 2. Datensatz lesen und die Sitzungssperre setzen (ein unteilbarer Schritt).
	local userIds: { number }? = if userId > 0 then { userId } else nil
	local lockWaitStart = os.clock()
	local failedCalls = 0

	while true do
		if playerIsGone(session) or shuttingDown then
			-- Ein früherer Versuch könnte die Sperre trotz Fehlermeldung gesetzt haben.
			task.spawn(releaseLockOnly, session)
			finalizeSession(session)
			return
		end

		local outcome: string? = nil
		local loadedData: any = nil
		local lockHolder: string = ""

		local ok, err = Store.update(Config.ProfileStoreName, session.key, function(old: any): ...any
			outcome = nil
			loadedData = nil
			lockHolder = ""

			local now = os.time()
			local newLock = {
				jobId = SERVER_ID,
				sessionId = session.sessionId,
				placeId = game.PlaceId,
				acquiredAt = now,
				lastSeen = now,
			}

			if old == nil then
				-- Wirklich neuer Spieler: es gibt noch keinen Datensatz.
				local data = Migrations.createDefault(now)
				outcome = "loaded"
				loadedData = data
				return {
					meta = { lock = newLock, createdAt = now, saveCount = 0, lastSaveAt = now, loadCount = 1 },
					data = data,
				}, userIds
			end

			if type(old) ~= "table" or type(old.meta) ~= "table" or type(old.data) ~= "table" then
				outcome = "corrupt"
				return nil
			end

			local storedVersion = old.data.schemaVersion
			if type(storedVersion) == "number" and storedVersion > ProfileTypes.SCHEMA_VERSION then
				outcome = "newer"
				return nil
			end

			local lock = old.meta.lock
			if type(lock) == "table" and lock.sessionId ~= session.sessionId then
				local lastSeen = if type(lock.lastSeen) == "number" then lock.lastSeen else 0
				local age = now - lastSeen
				local fresh = age < Config.LockStaleSeconds and age > -Config.LockStaleSeconds
				-- Sperren dieses Servers stammen von einer beendeten Sitzung (Regel 4), also übernehmen.
				if lock.jobId ~= SERVER_ID and fresh then
					outcome = "locked"
					lockHolder = tostring(lock.jobId)
					return nil
				end
			end

			old.meta.lock = newLock
			old.meta.loadCount = (tonumber(old.meta.loadCount) or 0) + 1
			outcome = "loaded"
			loadedData = old.data
			return old, userIds
		end)

		if ok and outcome == "loaded" then
			-- Die Sperre gehört jetzt dieser Sitzung.
			local prepared, prepareOk, prepareErr = pcall(Migrations.prepare, loadedData, userId)
			if not prepared or not prepareOk then
				local reason = if prepared then tostring(prepareErr) else tostring(prepareOk)
				releaseLockOnly(session)
				failLoad(session, Config.Messages.LoadCorrupt, `Profil unbrauchbar: {reason}`)
				return
			end

			session.profile = loadedData
			ProfileOps.recount(loadedData)
			loadedData.lastJoinAt = os.time()

			-- Offene Handel klären (kann warten). Fehler hier blockieren das Laden nicht:
			-- ungeklärte Handel bleiben gesperrt und werden später erneut geprüft.
			local beforeActivate = hooks.beforeActivate
			if beforeActivate then
				local hookOk, hookErr = pcall(beforeActivate, session)
				if not hookOk then
					logWarn(`Profil {userId}: Fehler beim Klären offener Handel: {tostring(hookErr)}`)
				end
			end

			if playerIsGone(session) or shuttingDown then
				-- Spieler ging während des Ladens: Stand zurückschreiben und Sperre freigeben.
				session.saveBusy = true
				local success, saved = pcall(writeSession, session, true)
				session.saveBusy = false
				if success and saved then
					runAfterSaveHook(session)
				else
					task.spawn(releaseLockOnly, session)
				end
				finalizeSession(session)
				return
			end

			local revealed: {string} = {}
			local gifted = ProfileOps.grantGodlyPair(loadedData, userId, os.time(), revealed)
			-- In Studio können Testprofile bei jedem Start neu entstehen. Nur im Spiel automatisch vorführen.
			if #revealed > 0 and not RunService:IsStudio() then
				session.player:SetAttribute("GodlyHatchGift", table.concat(revealed, ","))
			end
			if gifted then
				session.version += 1
			end
			session.state = "active"
			session.lastSaveClock = os.clock()
			session.nextAutosaveClock = os.clock() + Config.AutosaveInterval + math.random() * Config.AutosaveJitter
			logInfo(`Profil {userId} ({session.player.Name}) geladen.`)
			Sessions.ProfileLoaded:Fire(session.player, session.profile)

			-- Beim Laden erhaltene Geschenke und geklärte Handel sofort festschreiben.
			if gifted or next(session.journalDone) ~= nil then
				task.spawn(saveSession, session, true, false)
			end
			return
		elseif ok and outcome == "locked" then
			if os.clock() - lockWaitStart >= Config.LoadLockMaxWait then
				failLoad(session, Config.Messages.LoadLocked, `Sperre wird von Server {lockHolder} gehalten`)
				return
			end
			task.wait(Config.LoadLockRetryDelay)
		elseif ok and outcome == "corrupt" then
			failLoad(session, Config.Messages.LoadCorrupt, "Datensatz im DataStore ist unlesbar (nichts überschrieben)")
			return
		elseif ok and outcome == "newer" then
			failLoad(session, Config.Messages.LoadNewer, "Profil stammt von einer neueren Spielversion")
			return
		else
			failedCalls += 1
			logWarn(`Profil {userId}: Laden fehlgeschlagen (Versuch {failedCalls}): {tostring(err)}`)
			if failedCalls >= Config.LoadMaxFailedCalls then
				-- Die Sperre könnte trotz Fehlermeldung gesetzt worden sein: im Hintergrund lösen.
				task.spawn(releaseLockOnly, session)
				failLoad(session, Config.Messages.LoadFailed, "DataStore nicht erreichbar")
				return
			end
			task.wait(2)
		end
	end
end

---------------------------------------------------------------------------
-- Spieler kommen und gehen
---------------------------------------------------------------------------

local function onPlayerAdded(player: Player)
	if shuttingDown or sessionsByPlayer[player] ~= nil then
		return
	end

	local session: Session = {
		player = player,
		userId = player.UserId,
		key = Config.ProfileKeyPrefix .. tostring(player.UserId),
		sessionId = Util.newId(),
		state = "loading",
		profile = nil,
		version = 0,
		savedVersion = 0,
		saveBusy = false,
		tradeBusy = 0,
		cancelled = false,
		finalized = false,
		holdsUserMutex = false,
		lastSaveClock = 0,
		nextAutosaveClock = math.huge,
		receiptVersions = {},
		journalDone = {},
	}
	sessionsByPlayer[player] = session

	local ok, err = pcall(loadSession, session)
	if not ok and not session.finalized then
		-- Unerwarteter Fehler: lieber trennen als mit halbem Zustand weiterspielen.
		task.spawn(releaseLockOnly, session)
		failLoad(session, Config.Messages.LoadFailed, `unerwarteter Fehler: {tostring(err)}`)
	end
end

local function onPlayerRemoving(player: Player)
	local session = sessionsByPlayer[player]
	if session == nil then
		return
	end
	if session.state == "loading" then
		session.cancelled = true
		return
	end
	releaseSession(session)
end

local function autosaveLoop()
	while not shuttingDown do
		task.wait(1)
		local now = os.clock()
		local due: { Session } = {}
		for _, session in sessionsByPlayer do
			if session.state == "active" and not session.saveBusy and now >= session.nextAutosaveClock then
				table.insert(due, session)
			end
		end
		for _, session in due do
			-- Verhindert, dass derselbe Autosave in der nächsten Sekunde nochmals startet.
			session.nextAutosaveClock = now + Config.AutosaveInterval
			task.spawn(saveSession, session, true, true)
		end
	end
end

local function onClose()
	shuttingDown = true
	local deadline = os.clock() + Config.ShutdownSeconds
	Store.setGlobalDeadline(deadline)

	local list: { Session } = {}
	for _, session in sessionsByPlayer do
		table.insert(list, session)
	end
	if #list > 0 then
		logInfo(`Server fährt herunter: {#list} Profil(e) werden gespeichert.`)
	end
	for _, session in list do
		task.spawn(releaseSession, session)
	end

	while next(sessionsByPlayer) ~= nil and os.clock() < deadline do
		task.wait(0.1)
	end

	local remaining = 0
	for _ in sessionsByPlayer do
		remaining += 1
	end
	if remaining > 0 then
		logWarn(`!!! Zeitlimit beim Herunterfahren erreicht: {remaining} Profil(e) nicht fertig gespeichert.`)
	end
end

---------------------------------------------------------------------------
-- Öffentliche Funktionen (für init.luau und Trade.luau)
---------------------------------------------------------------------------

function Sessions.setHooks(newHooks: Hooks)
	hooks = newHooks
end

--- Verbindet die Ereignisse und startet Autosave. Mehrfach aufrufbar. Wartet nicht.
function Sessions.start()
	if started then
		return
	end
	started = true

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	game:BindToClose(onClose)

	task.spawn(Store.init)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	task.spawn(autosaveLoop)
end

function Sessions.isShuttingDown(): boolean
	return shuttingDown
end

--- Sitzung des Spielers in beliebigem Zustand, oder nil.
function Sessions.get(player: Player): Session?
	return sessionsByPlayer[player]
end

--- Sitzung des Spielers, wenn das Profil geladen ist und Änderungen erlaubt sind. Sonst nil.
function Sessions.getActive(player: Player): Session?
	local session = sessionsByPlayer[player]
	if session ~= nil and session.state == "active" and not session.finalized and not session.resetting then
		return session
	end
	return nil
end

--- Alle Sitzungen (Kopie der Liste).
function Sessions.getAll(): { Session }
	local list: { Session } = {}
	for _, session in sessionsByPlayer do
		table.insert(list, session)
	end
	return list
end

--- Merkt eine Änderung am Profil vor (Version hochzählen) und meldet sie über ProfileChanged.
function Sessions.touch(session: Session, what: string)
	session.version += 1
	if session.state == "active" then
		Sessions.ProfileChanged:Fire(session.player, what)
	end
end

--- Speichert die Sitzung. Siehe saveSession. Wartet, bis geschrieben ist.
function Sessions.save(session: Session, critical: boolean): boolean
	return saveSession(session, critical, false)
end

--- Only the authorized server-side test console calls this. Never expose a target user ID.
--- Keep the old profile intact while writing a detached replacement under the same session lock.
--- On success the console disconnects the tester. Until then, no service can write stale state back.
function Sessions.resetForTest(player: Player): (boolean, string?)
	local session = Sessions.getActive(player)
	if not session or shuttingDown or session.saveBusy or session.tradeBusy > 0 or next(session.profile.pendingTrades) then
		return false, "busy"
	end

	local fresh = Migrations.createDefault(os.time())
	-- A replayed purchase receipt must never grant a second copy after a reset.
	fresh.receipts = table.clone(session.profile.receipts)
	local candidate = table.clone(session)
	candidate.profile = fresh
	candidate.version += 1

	session.resetting = true
	session.saveBusy = true
	local ok, saved, outcome = pcall(writeSession, candidate, false)
	session.saveBusy = false
	if not ok or not saved then
		session.resetting = nil
		if outcome == "lockLost" then
			handleLockLost(session)
		end
		return false, "saveFailed"
	end
	session.profile = fresh
	session.version = candidate.version
	session.savedVersion = candidate.savedVersion
	session.lastSaveClock = candidate.lastSaveClock
	return true, nil
end

return Sessions
