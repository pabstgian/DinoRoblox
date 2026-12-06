--!strict
--[[
	Data/Trade.luau – Handel zwischen zwei Spielern im selben Server, ohne Duplizieren und ohne Verlust.

	PROBLEM
	DataStores können nicht zwei Schlüssel (zwei Profile) in einem Schritt ändern. Speichert man
	erst A und dann B und stürzt der Server dazwischen ab, ist ein Dino doppelt oder weg.

	VERFAHREN: Vorbereiten -> Journal-Eintrag -> Ausführen (Zwei-Phasen-Commit mit Journal)

	  1. VORBEREITEN  In beiden Profilen werden die abzugebenden Dinos gesperrt (dino.tradeId)
	                  und ein Eintrag pendingTrades[tradeId] angelegt. Beide Profile werden
	                  sofort gespeichert. Noch ist nichts übertragen.
	  2. BESCHLIESSEN Ein einziger Schreibvorgang legt im Journal-DataStore den Eintrag
	                  Trade_<tradeId> mit status = "committed" und den Dinos beider Seiten an.
	                  DIESER EINE SCHRITT entscheidet: Gibt es den Eintrag, gilt der Handel für
	                  beide. Gibt es ihn nicht, gilt er für keinen.
	  3. AUSFÜHREN    In beiden Profilen: eigene Dinos weg, fremde dazu, pendingTrades-Eintrag weg.
	                  Beide Profile werden sofort gespeichert.

	Der Journal-Eintrag wird nach der Regel "wer zuerst schreibt, gewinnt" angelegt (UpdateAsync,
	schreibt nur, wenn noch nichts da ist). Wer ein Profil mit offenem Handel lädt und KEINEN
	Journal-Eintrag findet, schreibt selbst status = "aborted". Damit kann ein alter Server den
	Handel danach nicht mehr beschliessen. Beide Seiten lesen dieselbe Entscheidung.

	Das Ausführen ist an den pendingTrades-Eintrag gebunden: es wirkt genau einmal pro Profil,
	egal wie oft es versucht wird (auch nach Absturz beim nächsten Laden).

	Journal-Eintrag:
	    {
	        status = "committed" | "aborted",
	        createdAt = Unixzeit,
	        users = { "u<UserIdA>", "u<UserIdB>" },
	        done = { ["u<UserId>"] = true },          -- wer den Abschluss sicher gespeichert hat
	        sides = { ["u<UserId>"] = { dinos = { ...abgegebene Dinos... } } },   -- nur bei committed
	    }
	Haben beide Seiten den Abschluss gespeichert (done), wird der Eintrag gelöscht.

	Begründung und Fehlerfälle: docs/speichern.md.
]]

local Config = require(script.Parent.DataConfig)
local ProfileOps = require(script.Parent.ProfileOps)
local Sessions = require(script.Parent.Sessions)
local Store = require(script.Parent.Store)
local Util = require(script.Parent.Util)

type Session = Sessions.Session

local Trade = {}

--- Handel, die gerade von Trade.execute bearbeitet werden (der Hintergrund-Prüfer lässt sie in Ruhe).
local activeTrades: { [string]: boolean } = {}
--- Laufende Klärungen, Schlüssel sessionId:tradeId.
local resolving: { [string]: boolean } = {}
local started = false

local function logWarn(message: string)
	warn(`[Data] {message}`)
end

local function userKey(userId: number): string
	return "u" .. tostring(userId)
end

local function journalKey(tradeId: string): string
	return Config.TradeKeyPrefix .. tradeId
end

---------------------------------------------------------------------------
-- Journal
---------------------------------------------------------------------------

--[[
	Legt den Journal-Eintrag an, FALLS es noch keinen gibt, und liefert den Eintrag, der
	danach gilt (den eigenen Vorschlag oder den schon vorhandenen).
	Rückgabe: (true, Eintrag) oder (false, Fehlertext) – bei false ist die Entscheidung unbekannt.
]]
local function journalDecide(tradeId: string, proposal: any, attempts: number): (boolean, any)
	local final: any = nil
	local ok, err = Store.update(Config.TradeJournalStoreName, journalKey(tradeId), function(old: any): ...any
		final = nil
		if type(old) == "table" and (old.status == "committed" or old.status == "aborted") then
			final = old
			return nil
		end
		final = proposal
		return proposal
	end, { attempts = attempts })
	if not ok then
		return false, err
	end
	if type(final) ~= "table" then
		return false, "Journal lieferte keinen Eintrag"
	end
	return true, final
end

--- Vermerkt im Journal, dass `userId` den Abschluss sicher gespeichert hat. Sind alle fertig,
--- wird der Eintrag gelöscht. Fehler hier sind harmlos (der Eintrag bleibt dann einfach liegen).
local function journalMarkDone(tradeId: string, userId: number)
	local allDone = false
	local ok = Store.update(Config.TradeJournalStoreName, journalKey(tradeId), function(old: any): ...any
		allDone = false
		if type(old) ~= "table" then
			return nil
		end
		if type(old.done) ~= "table" then
			old.done = {}
		end
		old.done[userKey(userId)] = true
		if type(old.users) == "table" and #old.users > 0 then
			allDone = true
			for _, key in old.users do
				if old.done[key] ~= true then
					allDone = false
				end
			end
		end
		return old
	end, { attempts = 3 })
	if ok and allDone then
		Store.remove(Config.TradeJournalStoreName, journalKey(tradeId), { attempts = 3 })
	end
end

local function makeTombstone(userIdA: number, userIdB: number): any
	return {
		status = "aborted",
		createdAt = os.time(),
		users = { userKey(userIdA), userKey(userIdB) },
		done = {},
	}
end

---------------------------------------------------------------------------
-- Entscheidung im Profil ausführen
---------------------------------------------------------------------------

--[[
	Wendet die Journal-Entscheidung auf das Profil einer Sitzung an (ohne zu warten).
	Rückgabe: true, wenn das Profil dadurch geändert wurde.
]]
local function applyDecision(session: Session, tradeId: string, record: any): boolean
	if session.finalized or session.profile == nil then
		return false
	end
	local profile = session.profile
	local pending = profile.pendingTrades[tradeId]
	if pending == nil then
		return false
	end

	if record.status == "committed" then
		local sides = record.sides
		local side = if type(sides) == "table" then sides[userKey(pending.partnerUserId)] else nil
		if type(side) ~= "table" or type(side.dinos) ~= "table" then
			-- Darf nie vorkommen. Lieber gesperrt lassen als Dinos ohne Gegenleistung löschen.
			logWarn(
				`!!! Handel {tradeId}: Journal-Eintrag ohne Dinos der Gegenseite. Profil {session.userId} bleibt für diesen Handel gesperrt (manuell prüfen).`
			)
			return false
		end
		ProfileOps.applyTrade(profile, tradeId, side.dinos, os.time())
	elseif record.status == "aborted" then
		ProfileOps.abortTrade(profile, tradeId)
	else
		return false
	end

	Sessions.touch(session, "trade")
	-- Sobald diese Version gespeichert ist, wird das im Journal vermerkt (siehe onSessionSaved).
	session.journalDone[tradeId] = session.version
	return true
end

--[[
	Klärt einen offenen Handel eines Profils über das Journal (wartet auf den DataStore).
	Findet sich kein Eintrag, wird "aborted" eingetragen: Der Handel gilt dann für niemanden.
	Rückgabe: true, wenn geklärt.
]]
function Trade.resolvePending(session: Session, tradeId: string): boolean
	if session.finalized or session.profile == nil then
		return false
	end
	local guardKey = session.sessionId .. ":" .. tradeId
	if activeTrades[tradeId] or resolving[guardKey] then
		return false
	end
	local pending = session.profile.pendingTrades[tradeId]
	if pending == nil then
		return false
	end

	resolving[guardKey] = true
	local tombstone = makeTombstone(session.userId, pending.partnerUserId)
	local success, decided, record = pcall(journalDecide, tradeId, tombstone, 3)
	resolving[guardKey] = nil

	if not success or not decided then
		-- pcall-Fehler steht in `decided`, ein DataStore-Fehler in `record`.
		local reason = if success then tostring(record) else tostring(decided)
		logWarn(`Handel {tradeId} (Profil {session.userId}) noch ungeklärt, Dinos bleiben gesperrt: {reason}`)
		return false
	end
	if activeTrades[tradeId] then
		return false
	end
	local applied = applyDecision(session, tradeId, record)
	if applied and session.state == "active" then
		-- Im Hintergrund geklärt: sofort festschreiben. (Beim Laden speichert Sessions selbst.)
		task.spawn(Sessions.save, session, true)
	end
	return applied
end

--- Klärt alle offenen Handel eines Profils. Läuft beim Laden (vor der Freigabe des Profils)
--- und regelmässig im Hintergrund.
function Trade.resolveAllPending(session: Session)
	if session.profile == nil then
		return
	end
	local tradeIds: { string } = {}
	for tradeId in session.profile.pendingTrades do
		table.insert(tradeIds, tradeId)
	end
	for _, tradeId in tradeIds do
		Trade.resolvePending(session, tradeId)
	end
end

--- Nach jedem erfolgreichen Speichern: abgeschlossene Handel im Journal als erledigt vermerken.
function Trade.onSessionSaved(session: Session)
	local ready: { string } = {}
	for tradeId, version in session.journalDone do
		if session.savedVersion >= version then
			table.insert(ready, tradeId)
		end
	end
	for _, tradeId in ready do
		session.journalDone[tradeId] = nil
	end
	for _, tradeId in ready do
		task.spawn(journalMarkDone, tradeId, session.userId)
	end
end

---------------------------------------------------------------------------
-- Handel ausführen
---------------------------------------------------------------------------

--- Speichert beide Sitzungen gleichzeitig und wartet auf beide. Rückgabe: (okA, okB).
local function saveBoth(sessionA: Session, sessionB: Session): (boolean, boolean)
	local results = { false, false }
	local remaining = 2

	local function run(index: number, session: Session)
		local success, saved = pcall(Sessions.save, session, true)
		results[index] = success and saved == true
		remaining -= 1
	end

	task.spawn(run, 1, sessionA)
	task.spawn(run, 2, sessionB)
	while remaining > 0 do
		task.wait()
	end
	return results[1], results[2]
end

--- Nimmt die Vorbereitung in beiden Profilen zurück (nur erlaubt, solange es KEINEN Journal-Eintrag
--- geben kann, also vor dem Beschliessen).
local function undoPrepare(tradeId: string, sessionA: Session, sessionB: Session)
	for _, session in { sessionA, sessionB } do
		if not session.finalized and session.profile ~= nil then
			if ProfileOps.abortTrade(session.profile, tradeId) then
				Sessions.touch(session, "trade")
				task.spawn(Sessions.save, session, true)
			end
		end
	end
end

local function runTrade(tradeId: string, sessionA: Session, sessionB: Session): (boolean, string)
	-- Phase 1: vorbereiteten Stand beider Profile speichern.
	local savedA, savedB = saveBoth(sessionA, sessionB)

	local stillValid = savedA
		and savedB
		and not Sessions.isShuttingDown()
		and sessionA.state == "active"
		and sessionB.state == "active"
		and not sessionA.finalized
		and not sessionB.finalized
		and ProfileOps.isTradePrepared(sessionA.profile, tradeId)
		and ProfileOps.isTradePrepared(sessionB.profile, tradeId)

	if not stillValid then
		undoPrepare(tradeId, sessionA, sessionB)
		if not savedA or not savedB then
			return false, "saveFailed"
		end
		return false, "cancelled"
	end

	-- Phase 2: beschliessen. Ab dem Journal-Eintrag gilt der Handel.
	local record = {
		status = "committed",
		createdAt = os.time(),
		users = { userKey(sessionA.userId), userKey(sessionB.userId) },
		done = {},
		sides = {
			[userKey(sessionA.userId)] = { dinos = ProfileOps.exportTradeDinos(sessionA.profile, tradeId) },
			[userKey(sessionB.userId)] = { dinos = ProfileOps.exportTradeDinos(sessionB.profile, tradeId) },
		},
	}

	local decided, final = journalDecide(tradeId, record, Config.TradeJournalAttempts)
	if not decided then
		-- Unklar, ob der Eintrag geschrieben wurde. Entscheidung erzwingen: Steht er schon da,
		-- gilt er. Sonst wird "aborted" eingetragen.
		decided, final = journalDecide(tradeId, makeTombstone(sessionA.userId, sessionB.userId), Config.TradeJournalAttempts)
	end
	if not decided then
		-- Journal nicht erreichbar: Die Dinos bleiben gesperrt, der Hintergrund-Prüfer klärt später.
		logWarn(`Handel {tradeId}: Journal nicht erreichbar, Entscheidung offen: {tostring(final)}`)
		return false, "pending"
	end

	-- Phase 3: Entscheidung in beiden Profilen ausführen (ohne zu warten, also unteilbar).
	applyDecision(sessionA, tradeId, final)
	applyDecision(sessionB, tradeId, final)

	-- Sofort speichern. Scheitert das, ist nichts verloren: Der pendingTrades-Eintrag aus Phase 1
	-- liegt im DataStore, und beim nächsten Laden wird die Entscheidung aus dem Journal nachgeholt.
	saveBoth(sessionA, sessionB)

	if final.status == "committed" then
		return true, "committed"
	end
	return false, "aborted"
end

--[[
	Tauscht Dinos zwischen zwei Spielern im selben Server. Wartet, bis der Handel entschieden ist.

	uidsA = uids, die playerA abgibt; uidsB = uids, die playerB abgibt (eine Seite darf leer sein).

	Rückgabe: (ok, code, seite)
	  true,  "committed"              Handel ausgeführt, beide Profile geändert.
	  false, Fehlercode, "A" | "B"    Prüfung fehlgeschlagen, nichts geändert. Codes: "notOwned",
	                                  "inTrade", "locked", "duplicate", "tooMany", "inventoryFull",
	                                  "pendingLimit", "invalidArgument".
	  false, "notLoaded" | "busy" | "emptyTrade" | "shuttingDown" | "invalidArgument"
	  false, "saveFailed"             Vorbereitung konnte nicht gespeichert werden, nichts übertragen.
	  false, "cancelled"              Ein Spieler ging oder das Angebot war nicht mehr gültig, nichts übertragen.
	  false, "aborted"                Handel wurde für ungültig erklärt, nichts übertragen.
	  false, "pending"                DataStore-Störung: Entscheidung offen. Die Dinos bleiben gesperrt,
	                                  bis der Dienst den Handel geklärt hat (automatisch).
	  false, "internalError"
]]
function Trade.execute(playerA: Player, uidsA: { string }, playerB: Player, uidsB: { string }): (boolean, string, string?)
	local sessionA = Sessions.getActive(playerA)
	local sessionB = Sessions.getActive(playerB)
	if sessionA == nil or sessionB == nil then
		return false, "notLoaded", nil
	end
	if sessionA == sessionB or sessionA.userId == sessionB.userId then
		return false, "invalidArgument", nil
	end
	if Sessions.isShuttingDown() then
		return false, "shuttingDown", nil
	end
	if sessionA.tradeBusy > 0 or sessionB.tradeBusy > 0 then
		return false, "busy", nil
	end

	local profileA = sessionA.profile
	local profileB = sessionB.profile

	-- Prüfen (ohne zu warten)
	local okA, errA = ProfileOps.checkTradeOffer(profileA, uidsA)
	if not okA then
		return false, errA or "invalidArgument", "A"
	end
	local okB, errB = ProfileOps.checkTradeOffer(profileB, uidsB)
	if not okB then
		return false, errB or "invalidArgument", "B"
	end
	if #uidsA + #uidsB == 0 then
		return false, "emptyTrade", nil
	end
	if ProfileOps.getFreeSlots(profileA) + #uidsA < #uidsB then
		return false, "inventoryFull", "A"
	end
	if ProfileOps.getFreeSlots(profileB) + #uidsB < #uidsA then
		return false, "inventoryFull", "B"
	end

	-- Vorbereiten (ohne zu warten): sperren und offenen Handel eintragen.
	local tradeId = Util.newId()
	local now = os.time()
	ProfileOps.prepareTrade(profileA, tradeId, sessionB.userId, uidsA, #uidsB, now)
	ProfileOps.prepareTrade(profileB, tradeId, sessionA.userId, uidsB, #uidsA, now)
	activeTrades[tradeId] = true
	sessionA.tradeBusy += 1
	sessionB.tradeBusy += 1
	Sessions.touch(sessionA, "trade")
	Sessions.touch(sessionB, "trade")

	local success, result, code = pcall(runTrade, tradeId, sessionA, sessionB)

	activeTrades[tradeId] = nil
	sessionA.tradeBusy -= 1
	sessionB.tradeBusy -= 1

	if not success then
		-- Unerwarteter Fehler. Der Zustand bleibt sicher: Die Dinos sind gesperrt, und der
		-- Hintergrund-Prüfer klärt den Handel über das Journal.
		logWarn(`Handel {tradeId}: unerwarteter Fehler: {tostring(result)}`)
		return false, "internalError", nil
	end
	return result, code, nil
end

--- Startet den Hintergrund-Prüfer für ungeklärte Handel. Mehrfach aufrufbar. Wartet nicht.
function Trade.start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		while not Sessions.isShuttingDown() do
			task.wait(Config.TradeResolveInterval)
			for _, session in Sessions.getAll() do
				if
					session.state == "active"
					and session.tradeBusy == 0
					and session.profile ~= nil
					and next(session.profile.pendingTrades) ~= nil
				then
					task.spawn(function()
						local ok, err = pcall(Trade.resolveAllPending, session)
						if not ok then
							logWarn(`Fehler beim Klären offener Handel (Profil {session.userId}): {tostring(err)}`)
						end
					end)
				end
			end
		end
	end)
end

return Trade
