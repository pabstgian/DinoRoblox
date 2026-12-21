--!strict
--[[
	LeaderboardService – globale Bestenlisten (OrderedDataStore), Server-Seite.

	Welle B 08.12.2026: neun Listen (Config/Leaderboards.list), jede als Allzeit-Liste (Anzeige) und als Wochen-Liste
	(eigener OrderedDataStore pro Woche, Belohnung "Wochen-Champion" für die Top 3, Weekly.luau).

	  Wins        Meiste Siege              profile.stats.rewardedWins (nur belohnte Siege, setzt BattleService;
	                                        Fehler-Runde C. Alter Spielstand ohne Zähler: profile.battle.wins)
	  RarestDino  Seltenster Dino           Höchstwert je besessen (stats.bestRarityScore, Scores.luau)
	  Coins       Meiste Münzen             stats.coinsEarned (alle je verdienten Münzen)
	  WinRate     Beste Siegquote           Promille, ab winRate.minBattles Kämpfen
	  Battles     Meiste Kämpfe             battle.wins + battle.losses
	  Packs       Meiste Packs              stats.packsOpened (DrawService)
	  Collection  Seltenste Sammlung        Summe der Kartenwerte aller verschiedenen Karten (Scores.luau)
	  Level       Höchstes Dino-Level       profile.stats.highestLevel
	  Rebirths    Meiste Rebirths           profile.rebirth.count

	Ablauf:
	- Werte werden aus dem Profil berechnet (nie vom Client). Auslöser: Data.ProfileChanged
	  ("dinos", "trade", "battle", "rebirth", "coins", "stats") und BattleService.BattleEnded (falls vorhanden).
	- Der Wert "rarityScore" der Sammlung wird auch ins Profil geschrieben (Data.setStat), wie in docs/speichern.md
	  vorgesehen; "bestRarityScore" (seltenster Dino je) per Data.setStatMax.
	- Jede Liste hat zwei "Slots": Allzeit (Schlüssel = Listen-ID) und Woche (Schlüssel "W:" .. Listen-ID). Für die
	  Woche hält das Profil einen Eintrag extra.LeaderboardWeek (Startwerte, Höchstwerte, Geschriebenes; Scores.luau).
	- Geschrieben wird nur bei Änderung, pro Spieler und Slot höchstens alle write.minIntervalSeconds,
	  nur mit freiem Anfrage-Budget, beim Verlassen und beim Herunterfahren sofort (mit Wiederholung).
	- Wochenwechsel (Montag 00:00 UTC): die letzten Wochenwerte der alten Woche werden zuerst geschrieben ("finals"),
	  dann beginnt die neue Woche bei 0.
	- Gelesen werden die Top topCount (50) jeder Allzeit-Liste und die Top weekly.displayCount jeder Wochen-Liste alle
	  read.intervalSeconds, im Zwischenspeicher gehalten und an die Clients verteilt.
	- In Studio ohne API-Zugriff sind die Bestenlisten ausgeschaltet (Log), alles andere läuft weiter.

	Remotes (System "Leaderboard"), Details in docs/systeme/Leaderboards.md:
	  Func  GetBoards  () -> Payload (Top 50 aller Listen, Wochen-Listen, Vorwochen-Gewinner, eigene Werte)
	  Event Updated    Server -> Client: derselbe Payload, nach jedem Lesen

	Server-API (z. B. für die Lobby-Tafeln, falls sie serverseitig gebaut werden):
	  LeaderboardService.getBoard(boardId, limit?): { BoardEntry }   (nicht verändern!)
	  LeaderboardService.getPayload(player?): Payload
	  LeaderboardService.getValues(player): { [boardId]: number }?
	  LeaderboardService.getWeeklyValues(player): { [boardId]: number }?   (Welle B 08.12.2026)
	  LeaderboardService.isEnabled(): boolean
	  LeaderboardService.BoardsUpdated:Connect(fn(payload))
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local function loadModule(root: Instance, ...: string): any
	local node: Instance = root
	for _, name in { ... } do
		node = node:WaitForChild(name)
	end
	return (require :: any)(node)
end

local Net = loadModule(ReplicatedStorage, "Shared", "Net")
local Data = loadModule(ServerScriptService, "Server", "Data")
local Settings = loadModule(ReplicatedStorage, "Shared", "Config", "Leaderboards")
local Rarities = loadModule(ReplicatedStorage, "Shared", "Config", "Rarities")
local Variants = loadModule(ReplicatedStorage, "Shared", "Config", "Variants")
local Scores = require(script.Scores)
local Names = require(script.Names)
local Weekly = require(script.Weekly)

local READ = Settings.read
local WRITE = Settings.write
local WEEK = Settings.weekly
local BOARD_IDS: { string } = Settings.order
--- 21.12.2026: Listen, deren Allzeit-Wert geschrieben wird (dazu gehören versteckte wie Wins).
local STORED_IDS: { string } = Settings.stored
local WEEKLY_ON = WEEK.enabled ~= false

local RATE_GET_BOARDS = 0.5

--- Welle B 08.12.2026: Schreib-Slots. Wochen-Slots zuerst (sie entscheiden die Belohnung), dann Allzeit.
local WEEKLY_PREFIX = "W:"
local SLOTS: { string } = {}
local slotBoard: { [string]: string } = {}
local slotWeekly: { [string]: boolean } = {}
if WEEKLY_ON then
	for _, boardId in BOARD_IDS do
		local slot = WEEKLY_PREFIX .. boardId
		table.insert(SLOTS, slot)
		slotBoard[slot] = boardId
		slotWeekly[slot] = true
	end
end
for _, boardId in STORED_IDS do
	table.insert(SLOTS, boardId)
	slotBoard[boardId] = boardId
	slotWeekly[boardId] = false
end

---------------------------------------------------------------------------
-- Typen
---------------------------------------------------------------------------

type Values = { [string]: number }

export type BoardEntry = {
	rank: number,
	userId: number,
	name: string,
	value: number,
	--- Welle B 08.12.2026: Anzeige-Text bei format "rarity"/"permille" (sonst nil = Zahl anzeigen).
	display: string?,
}

--- Letzte Wochenwerte einer abgelaufenen Woche, die noch in deren Liste müssen.
type Final = {
	boardId: string,
	week: number,
	value: number,
	retryAt: number?,
	inFlight: boolean?,
}

type State = {
	userId: number,
	--- nil, sobald das Profil freigegeben wurde.
	player: Player?,
	--- Zuletzt berechnete Allzeit-Werte.
	values: Values,
	--- Welle B 08.12.2026: zuletzt berechnete Wochenwerte und der Wochen-Eintrag (Kopie von extra.LeaderboardWeek).
	weekValues: Values,
	week: Scores.WeekRecord?,
	finals: { Final },
	--- Zuletzt bestätigt geschriebene Werte je Slot (am Anfang aus dem Profil gelesen).
	lastWritten: Values,
	--- Noch zu schreibende Werte je Slot.
	pending: Values,
	lastWriteAt: { [string]: number },
	retryAt: { [string]: number },
	inFlight: { [string]: boolean },
	--- Werte müssen neu berechnet werden.
	dirty: boolean,
	--- true = ohne Mindestabstand schreiben (Spieler geht, Server fährt herunter).
	urgent: boolean,
	released: boolean,
	flushing: boolean,
	goneSince: number?,
	--- Welle B 08.12.2026: "Was steht in der Liste" und Wochen-Eintrag gesammelt ins Profil schreiben.
	persistDirty: boolean,
	persistNow: boolean,
	lastPersistAt: number,
	lastCalcAt: number,
}

type BoardCache = {
	entries: { BoardEntry },
	updatedAt: number,
}

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------

local LeaderboardService: any = {}

local enabled = false
local disabledReason: string? = nil
local stores: { [string]: OrderedDataStore } = {}
local states: { [number]: State } = {}
local boardCache: { [string]: BoardCache } = {}
--- Welle B 08.12.2026: Wochen-Listen der laufenden Woche (Top weekly.displayCount).
local weeklyCache: { week: number, boards: { [string]: BoardCache } } = { week = -1, boards = {} }
local lastPublishAt = 0
local lastReadFailed = false
local activeFlushes = 0
local lastWarnAt = -math.huge
--- Woche, die der Takt zuletzt gesehen hat (Wochenwechsel erkennen).
local seenWeek = Settings.weekOf(os.time())

local updatedRemote: RemoteEvent
local getBoardsRemote: RemoteFunction

local function newSignal(): any
	local handlers: { { fn: (...any) -> () } } = {}
	local signal: any = {}
	function signal:Connect(fn: (...any) -> ())
		local entry = { fn = fn }
		table.insert(handlers, entry)
		return {
			Disconnect = function()
				local at = table.find(handlers, entry)
				if at then
					table.remove(handlers, at)
				end
			end,
		}
	end
	function signal:Fire(...: any)
		for _, entry in table.clone(handlers) do
			task.spawn(entry.fn, ...)
		end
	end
	return signal
end

--- Signal (payload) nach jedem erfolgreichen Lesen der Listen.
LeaderboardService.BoardsUpdated = newSignal()

--- Warnung höchstens alle 60 Sekunden (bei Ausfall nicht das Log fluten).
local function warnThrottled(message: string)
	local now = os.clock()
	if now - lastWarnAt >= 60 then
		lastWarnAt = now
		warn(`[Leaderboard] {message}`)
	end
end

--- Wochen-Listen schreiben/lesen möglich?
local function weeklyActive(): boolean
	return enabled and WEEKLY_ON and Weekly.isEnabled()
end

---------------------------------------------------------------------------
-- Budget
---------------------------------------------------------------------------

local function getBudget(requestType: Enum.DataStoreRequestType): number
	local ok, value = pcall(function(): number
		return DataStoreService:GetRequestBudgetForRequestType(requestType)
	end)
	if ok and type(value) == "number" then
		return value
	end
	return math.huge
end

local function hasWriteBudget(urgent: boolean): boolean
	local reserve = if urgent then WRITE.budgetReserveUrgent else WRITE.budgetReserve
	return getBudget(Enum.DataStoreRequestType.SetIncrementSortedAsync) > reserve
end

--- Wartet (höchstens urgentBudgetWaitSeconds) auf freies Schreib-Budget. WARTET.
local function waitForWriteBudget(): boolean
	local deadline = os.clock() + WRITE.urgentBudgetWaitSeconds
	while not hasWriteBudget(true) do
		if os.clock() >= deadline then
			return false
		end
		task.wait(0.5)
	end
	return true
end

---------------------------------------------------------------------------
-- Gespeicherter Stand "was ist schon in der Liste"
-- (im Profil: extra.Leaderboard[storeName] für Allzeit, extra.LeaderboardWeek.written[boardId] für die Woche)
---------------------------------------------------------------------------

local function storeNameOf(boardId: string): string
	return Settings.byId[boardId].storeName
end

local function readPersisted(profile: any, week: Scores.WeekRecord?): Values
	local result: Values = {}
	local extra = profile.extra
	local saved = if type(extra) == "table" then extra.Leaderboard else nil
	if type(saved) == "table" then
		for _, boardId in STORED_IDS do
			local value = saved[storeNameOf(boardId)]
			if type(value) == "number" then
				result[boardId] = value
			end
		end
	end
	-- Welle B 08.12.2026: Wochenwerte gelten nur für die laufende Woche.
	if WEEKLY_ON and week ~= nil and week.week == Settings.weekOf(os.time()) then
		for _, boardId in BOARD_IDS do
			local value = week.written[boardId]
			if type(value) == "number" then
				result[WEEKLY_PREFIX .. boardId] = value
			end
		end
	end
	return result
end

--- Kopie des Wochen-Eintrags mit dem bestätigt Geschriebenen (JSON-tauglich).
local function serializeWeek(st: State): any
	local week = st.week
	if week == nil then
		return nil
	end
	local written: { [string]: number } = {}
	for _, boardId in BOARD_IDS do
		local value = st.lastWritten[WEEKLY_PREFIX .. boardId]
		if value ~= nil then
			written[boardId] = value
		end
	end
	return {
		week = week.week,
		base = table.clone(week.base),
		peak = table.clone(week.peak),
		written = written,
	}
end

--[[
	Welle B 08.12.2026: schreibt gesammelt ins Profil, was in den Listen steht (extra.Leaderboard) und den
	Wochen-Eintrag (extra.LeaderboardWeek). Ein Data.update statt einem pro Schreibvorgang (jedes Data.update löst
	ProfileChanged "update" aus). Wartet nie.
]]
local function persist(st: State)
	local player = st.player
	if not player then
		return -- Profil schon freigegeben: beim nächsten Beitritt wird ein Wert höchstens einmal erneut geschrieben.
	end
	local allTime: { [string]: number } = {}
	for _, boardId in STORED_IDS do
		local value = st.lastWritten[boardId]
		if value ~= nil then
			allTime[storeNameOf(boardId)] = value
		end
	end
	local weekCopy = serializeWeek(st)
	local ok = Data.update(player, function(profile: any)
		local extra = profile.extra
		if type(extra) ~= "table" then
			return
		end
		local saved = extra.Leaderboard
		if type(saved) ~= "table" then
			saved = {}
			extra.Leaderboard = saved
		end
		for key, value in allTime do
			saved[key] = value
		end
		if weekCopy ~= nil then
			extra.LeaderboardWeek = weekCopy
		end
	end)
	if ok then
		st.persistDirty = false
		st.persistNow = false
		st.lastPersistAt = os.clock()
	end
end

---------------------------------------------------------------------------
-- Werte berechnen und Schreibaufträge vormerken
---------------------------------------------------------------------------

--- true, wenn der Wert in die Liste geschrieben werden muss.
local function needsWrite(value: number, last: number?): boolean
	if last == nil then
		return value > 0 -- Wer noch nichts erreicht hat, steht nicht in der Liste.
	end
	return value ~= last
end

--- Wochen-Slots leeren (neue Woche). Läuft gerade ein Schreibvorgang, merkt writeOne den Wechsel selbst.
local function resetWeeklySlots(st: State)
	for _, boardId in BOARD_IDS do
		local slot = WEEKLY_PREFIX .. boardId
		st.lastWritten[slot] = nil
		st.pending[slot] = nil
		st.lastWriteAt[slot] = nil
		st.retryAt[slot] = nil
	end
end

--[[
	Welle B 08.12.2026: Wochenwechsel für einen Spieler. Die Wochenwerte der alten Woche, die noch nicht bestätigt in
	deren Liste stehen, kommen als "finals" in die Warteschlange (nur solange die alte Woche noch nicht abgeschlossen
	wird). Danach beginnt der neue Wochen-Eintrag bei 0.
]]
local function rollWeek(st: State, snap: Scores.Snapshot, week: number)
	local old = st.week
	if old ~= nil and old.week < week then
		local closesAt = Settings.weekStart(old.week + 1) + WEEK.closeDelaySeconds
		if os.time() < closesAt then
			local oldValues = Scores.weeklyValues(snap, old)
			for _, boardId in BOARD_IDS do
				local value = oldValues[boardId] or 0
				local slot = WEEKLY_PREFIX .. boardId
				local pendingValue = st.pending[slot]
				-- Der zuletzt vorgemerkte Wert der alten Woche oder der neu gerechnete, falls er abweicht.
				if needsWrite(value, st.lastWritten[slot]) or pendingValue ~= nil then
					table.insert(st.finals, { boardId = boardId, week = old.week, value = value })
				end
			end
		end
	end
	st.week = Scores.newWeek(snap, week)
	resetWeeklySlots(st)
	st.persistDirty = true
	st.persistNow = true -- Startwerte sofort sichern (sonst zählt die Woche nach einem Absturz ab dem nächsten Beitritt)
end

local function applySnapshot(st: State, snap: Scores.Snapshot, player: Player?)
	local values = snap.values
	st.values = values
	if player then
		-- Der Sammlungswert gehört auch ins Profil (stats.rarityScore, siehe docs/speichern.md).
		if Data.getStat(player, "rarityScore") ~= values.Collection then
			Data.setStat(player, "rarityScore", values.Collection)
		end
		-- Welle B 08.12.2026: seltenster Dino je (bleibt nach dem Rebirth).
		local best = values.RarestDino or 0 -- 19.12.2026: samt umgerechnetem altem Höchstwert
		if best > Data.getStat(player, Settings.rarest.bestStatKey) then
			Data.setStatMax(player, Settings.rarest.bestStatKey, best)
		end
	end

	-- Welle B 08.12.2026: Woche
	if WEEKLY_ON then
		local week = Settings.weekOf(os.time())
		if st.week == nil or (st.week :: Scores.WeekRecord).week ~= week then
			rollWeek(st, snap, week)
		elseif Scores.updateWeek(st.week :: Scores.WeekRecord, snap) then
			st.persistDirty = true
		end
		st.weekValues = Scores.weeklyValues(snap, st.week :: Scores.WeekRecord)
	end

	if not enabled then
		return
	end
	local weeklyOk = weeklyActive()
	for _, slot in SLOTS do
		local boardId = slotBoard[slot]
		local isWeekly = slotWeekly[slot]
		if isWeekly and not weeklyOk then
			st.pending[slot] = nil
			continue
		end
		local value = (if isWeekly then st.weekValues[boardId] else values[boardId]) or 0
		if needsWrite(value, st.lastWritten[slot]) then
			st.pending[slot] = value
		else
			st.pending[slot] = nil
		end
	end
end

local function newState(userId: number, player: Player, profile: any): State
	local extra = profile.extra
	local week = if WEEKLY_ON and type(extra) == "table" then Scores.readWeek(extra.LeaderboardWeek) else nil
	return {
		userId = userId,
		player = player,
		values = {},
		weekValues = {},
		week = week,
		finals = {},
		lastWritten = readPersisted(profile, week),
		pending = {},
		lastWriteAt = {},
		retryAt = {},
		inFlight = {},
		dirty = false,
		urgent = false,
		released = false,
		flushing = false,
		goneSince = nil,
		persistDirty = false,
		persistNow = false,
		lastPersistAt = os.clock(),
		lastCalcAt = os.clock(),
	}
end

---------------------------------------------------------------------------
-- Schreiben
---------------------------------------------------------------------------

--- Store eines Slots (Woche: die Woche des Wochen-Eintrags des Spielers).
local function storeForSlot(st: State, slot: string): (OrderedDataStore?, number?)
	local boardId = slotBoard[slot]
	if slotWeekly[slot] then
		local week = st.week
		if week == nil or not weeklyActive() then
			return nil, nil
		end
		return Weekly.store(boardId, week.week), week.week
	end
	return stores[boardId], nil
end

--- Schreibt den vorgemerkten Wert eines Slots. WARTET. true bei Erfolg.
local function writeOne(st: State, slot: string): boolean
	local value = st.pending[slot]
	if value == nil or st.inFlight[slot] then
		return false
	end
	local store, week = storeForSlot(st, slot)
	if store == nil then
		return false
	end
	st.inFlight[slot] = true
	st.lastWriteAt[slot] = os.clock()
	local ok, err = pcall(function()
		store:SetAsync(tostring(st.userId), value)
	end)
	st.inFlight[slot] = nil

	-- Welle B 08.12.2026: Woche hat während des Schreibens gewechselt: der Wert gehört zur alten Woche, die
	-- Wochen-Slots der neuen Woche nicht anfassen.
	if week ~= nil and (st.week == nil or (st.week :: Scores.WeekRecord).week ~= week) then
		return ok
	end

	if ok then
		st.lastWritten[slot] = value
		if st.pending[slot] == value then
			st.pending[slot] = nil
		end
		st.retryAt[slot] = nil
		st.persistDirty = true
		local current = if slotWeekly[slot] then st.weekValues[slotBoard[slot]] else st.values[slotBoard[slot]]
		if current ~= value then
			st.dirty = true -- der Wert hat sich während des Schreibens geändert
		end
		return true
	end
	st.retryAt[slot] = os.clock() + WRITE.retryDelaySeconds
	warnThrottled(`Schreiben in '{slot}' fehlgeschlagen (UserId {st.userId}): {tostring(err)}`)
	return false
end

--- Welle B 08.12.2026: schreibt einen letzten Wochenwert der alten Woche. WARTET. true = erledigt (auch verworfen).
local function writeFinal(st: State, final: Final): boolean
	if Settings.weekStart(final.week + 1) + WEEK.closeDelaySeconds <= os.time() then
		return true -- zu spät: die Woche wird schon abgeschlossen
	end
	local store = Weekly.store(final.boardId, final.week)
	if store == nil then
		return true
	end
	final.inFlight = true
	local ok, err = pcall(function()
		store:SetAsync(tostring(st.userId), final.value)
	end)
	final.inFlight = nil
	if ok then
		return true
	end
	final.retryAt = os.clock() + WRITE.retryDelaySeconds
	warnThrottled(`Letzter Wochenwert '{final.boardId}' (Woche {final.week}) fehlgeschlagen (UserId {st.userId}): {tostring(err)}`)
	return false
end

local function runFinal(st: State, final: Final)
	if writeFinal(st, final) then
		local at = table.find(st.finals, final)
		if at then
			table.remove(st.finals, at)
		end
	end
end

local function hasWork(st: State): boolean
	return next(st.pending) ~= nil or #st.finals > 0
end

--- Schreibt alles Vorgemerkte sofort (mit Wiederholung). WARTET. Für Verlassen und Herunterfahren.
local function flushState(st: State)
	while st.flushing do
		task.wait(0.1)
	end
	st.flushing = true
	activeFlushes += 1
	local pause: number = WRITE.urgentRetryDelaySeconds
	for attempt = 1, WRITE.urgentAttempts do
		for _, final in table.clone(st.finals) do
			if not final.inFlight and waitForWriteBudget() then
				runFinal(st, final)
			end
		end
		for _, slot in SLOTS do
			if st.pending[slot] ~= nil and waitForWriteBudget() then
				writeOne(st, slot)
			end
		end
		if not hasWork(st) then
			break
		end
		if attempt < WRITE.urgentAttempts then
			task.wait(pause)
			pause *= 2
		end
	end
	st.flushing = false
	activeFlushes -= 1
end

---------------------------------------------------------------------------
-- Takt: neu berechnen, Fälliges schreiben, Aufräumen
---------------------------------------------------------------------------

local function step()
	local now = os.clock()
	local writes = 0

	-- Welle B 08.12.2026: Wochenwechsel: alle neu berechnen (alte Woche abschliessen, neue beginnen).
	local week = Settings.weekOf(os.time())
	if week ~= seenWeek then
		seenWeek = week
		weeklyCache = { week = week, boards = {} }
		for _, st in states do
			st.dirty = true
		end
	end

	for userId, st in states do
		local player = st.player

		-- Spieler weg, aber ProfileReleasing nie gekommen (z. B. Profil nie geladen): nach einer Weile vergessen.
		if player and player.Parent == nil and not st.released then
			if st.goneSince == nil then
				st.goneSince = now
			elseif now - st.goneSince > 150 then
				states[userId] = nil
				continue
			end
		end

		-- 21.12.2026: Spielzeit wächst ohne eigenes Ereignis, darum auch so alle minIntervalSeconds neu rechnen.
		if player and not st.dirty and now - st.lastCalcAt >= WRITE.minIntervalSeconds then
			st.dirty = true
		end
		if player and st.dirty then
			local profile = Data.getProfile(player)
			if profile then
				st.dirty = false
				st.lastCalcAt = now
				local ok, err = pcall(function()
					applySnapshot(st, Scores.snapshot(profile), player)
				end)
				if not ok then
					warn(`[Leaderboard] Berechnung für {player.Name} fehlgeschlagen: {err}`)
				end
			end
		end

		if enabled and not st.flushing then
			-- Zuerst die letzten Werte der alten Woche (Welle B 08.12.2026).
			-- Kopie: runFinal entfernt erledigte Einträge (auch sofort, ohne zu warten).
			for _, final in table.clone(st.finals) do
				if writes >= WRITE.maxWritesPerTick then
					break
				end
				if not final.inFlight and (final.retryAt == nil or now >= final.retryAt) and hasWriteBudget(st.urgent) then
					writes += 1
					task.spawn(runFinal, st, final) -- writeFinal sperrt (inFlight), bevor es wartet
				end
			end
			for _, slot in SLOTS do
				if writes >= WRITE.maxWritesPerTick then
					break
				end
				local value = st.pending[slot]
				if value ~= nil and not st.inFlight[slot] then
					local lastAt = st.lastWriteAt[slot]
					local due = st.urgent or lastAt == nil or now - lastAt >= WRITE.minIntervalSeconds
					local retryAt = st.retryAt[slot]
					if due and (retryAt == nil or now >= retryAt) and hasWriteBudget(st.urgent) then
						writes += 1
						task.spawn(writeOne, st, slot)
					end
				end
			end
		end

		-- Welle B 08.12.2026: gesammelt ins Profil schreiben.
		if player and (st.persistNow or (st.persistDirty and now - st.lastPersistAt >= WRITE.persistSeconds)) then
			persist(st)
		end

		if st.released and not st.flushing and not hasWork(st) and next(st.inFlight) == nil then
			if states[userId] == st then
				states[userId] = nil
			end
		end
	end
end

---------------------------------------------------------------------------
-- Ereignisse
---------------------------------------------------------------------------

local function onLoaded(player: Player, profile: any)
	Names.rememberPlayer(player)
	local st = newState(player.UserId, player, profile)
	states[player.UserId] = st
	local ok, err = pcall(function()
		applySnapshot(st, Scores.snapshot(profile), player)
	end)
	if not ok then
		st.dirty = true
		warn(`[Leaderboard] Erste Berechnung für {player.Name} fehlgeschlagen: {err}`)
	end
	-- Welle B 08.12.2026: offene Wochen-Gewinne liefern (nach dem Laden der anderen Dienste).
	task.defer(function()
		local okDeliver, deliverErr = pcall(Weekly.deliver, player)
		if not okDeliver then
			warn(`[Leaderboard] Wochen-Gewinne für {player.Name} nicht geliefert: {deliverErr}`)
		end
	end)
end

local function markDirty(player: Player)
	local st = states[player.UserId]
	if st and st.player == player then
		st.dirty = true
	end
end

local function onChanged(player: Player, what: string)
	-- "dinos": Ziehen, Leveln, Labor, Verkauf. "trade": Handel. "battle": Sieg/Niederlage.
	-- "rebirth": Rebirth (07.12.2026, Liste "Rebirths").
	-- Welle B 08.12.2026: "coins" (Meiste Münzen: stats.coinsEarned zählt in ProfileOps mit), "stats" (Packs).
	-- Gerechnet wird trotzdem höchstens einmal pro Takt (write.tickSeconds).
	if what == "dinos" or what == "trade" or what == "battle" or what == "rebirth" or what == "coins" or what == "stats" or what == "park" then
		markDirty(player)
	end
end

local function onReleasing(player: Player, profile: any)
	local st = states[player.UserId]
	if not st or st.player ~= player then
		return
	end
	-- Letzte Gelegenheit: Endwerte aus dem Profil berechnen, dann sofort schreiben.
	local ok, err = pcall(function()
		applySnapshot(st, Scores.snapshot(profile), player)
	end)
	if not ok then
		warn(`[Leaderboard] Endwerte für {player.Name} fehlgeschlagen: {err}`)
	end
	-- Welle B 08.12.2026: Wochen-Eintrag und Geschriebenes noch ins Profil (Data.update geht während ProfileReleasing).
	if st.persistDirty or st.persistNow then
		persist(st)
	end
	st.dirty = false
	st.player = nil
	st.released = true
	st.urgent = true
	if enabled and hasWork(st) then
		task.spawn(flushState, st)
	end
end

--- Sucht Spieler in irgendeiner Struktur (Ergebnis von BattleEnded). Tiefe begrenzt, Zyklen sicher.
local function collectPlayers(value: any, depth: number, found: { [Player]: boolean }, seen: { [any]: boolean })
	if typeof(value) == "Instance" then
		if value:IsA("Player") then
			found[value] = true
		end
		return
	end
	if type(value) ~= "table" or depth > 3 or seen[value] then
		return
	end
	seen[value] = true
	for _, inner in value do
		collectPlayers(inner, depth + 1, found, seen)
	end
end

local function connectBattleEnded()
	local services = script.Parent
	local module = if services then services:FindFirstChild("BattleService") else nil
	if not module or not module:IsA("ModuleScript") then
		print("[Leaderboard] BattleService nicht gefunden: Siege werden über Data.ProfileChanged erkannt.")
		return
	end
	local ok, err = pcall(function()
		local Battle: any = (require :: any)(module)
		local signal = if type(Battle) == "table" then Battle.BattleEnded else nil
		if signal == nil or type(signal.Connect) ~= "function" then
			error("BattleEnded fehlt")
		end
		signal:Connect(function(...: any)
			local found: { [Player]: boolean } = {}
			local seen: { [any]: boolean } = {}
			for _, argument in { ... } do
				collectPlayers(argument, 0, found, seen)
			end
			for player in found do
				markDirty(player)
			end
		end)
	end)
	if not ok then
		print(`[Leaderboard] BattleService.BattleEnded nicht verfügbar ({tostring(err)}): Siege werden über Data.ProfileChanged erkannt.`)
	end
end

---------------------------------------------------------------------------
-- Payload für die Clients
---------------------------------------------------------------------------

local function boardInfo(boardId: string, entries: { BoardEntry }): any
	local def = Settings.byId[boardId]
	return {
		id = boardId,
		displayName = def.displayName,
		description = def.description,
		unitLabel = def.unitLabel,
		format = def.format, -- Welle B 08.12.2026
		noPrize = def.noPrize == true, -- 21.12.2026
		entries = entries,
	}
end

local function buildBoards(): any
	local boards: any = {}
	for _, boardId in BOARD_IDS do
		local cache = boardCache[boardId]
		boards[boardId] = boardInfo(boardId, if cache then cache.entries else {})
	end
	return boards
end

local function rankIn(entries: { BoardEntry }?, userId: number): number?
	if entries then
		for _, entry in entries do
			if entry.userId == userId then
				return entry.rank
			end
		end
	end
	return nil
end

local function buildMe(player: Player): any
	local me: any = {}
	local st = states[player.UserId]
	for _, boardId in BOARD_IDS do
		local cache = boardCache[boardId]
		local weekCache = weeklyCache.boards[boardId]
		local value = if st then (st.values[boardId] or 0) else 0
		local weekValue = if st then (st.weekValues[boardId] or 0) else 0
		me[boardId] = {
			value = value,
			rank = rankIn(if cache then cache.entries else nil, player.UserId), -- nil = nicht in den Top topCount (50)
			display = Settings.formatValue(boardId, value),
			-- Welle B 08.12.2026: Wochen-Liste
			weekValue = weekValue,
			weekRank = rankIn(if weekCache then weekCache.entries else nil, player.UserId), -- nil = nicht in den Top 10
			weekDisplay = Settings.formatValue(boardId, weekValue),
		}
	end
	return me
end

--- Welle B 08.12.2026: Wochen-Teil des Payloads (laufende Woche + Gewinner der Vorwoche).
local function buildWeekly(): any
	local week = Settings.weekOf(os.time())
	-- 16.12.2026: Preis der laufenden Woche (Start-Woche: W.launch)
	local launchWeek = Weekly.launchWeek()
	local rewardRarity, rewardVariant, special = Settings.weeklyReward(week, launchWeek, false)
	local rarity = Rarities.get(rewardRarity)
	local variant = Variants.get(rewardVariant)
	local rarityText: string = if rarity then rarity.displayName else rewardRarity
	local variantText: string = if variant then variant.displayName else rewardVariant
	local boards: any = {}
	for _, boardId in BOARD_IDS do
		local cache = if weeklyCache.week == week then weeklyCache.boards[boardId] else nil
		boards[boardId] = boardInfo(boardId, if cache then cache.entries else {})
	end
	local result: any = {
		enabled = weeklyActive(),
		week = week,
		label = Settings.weekLabel(week),
		endsAt = Settings.weekStart(week + 1),
		rewardPlaces = WEEK.rewardPlaces,
		rewardText = if special
			then `Launch week: {variantText} {rarityText} dino`
			else `{WEEK.texts.label}: Dino ({rarityText}, {variantText})`,
		launchWeek = launchWeek,
		rewardSpecial = special,
		boards = boards,
		lastWinners = nil,
	}
	local last = Weekly.lastRecord()
	if last ~= nil then
		local winners: any = {}
		for _, boardId in BOARD_IDS do
			local list: { BoardEntry } = {}
			for _, winner in last.boards[boardId] or {} do
				table.insert(list, {
					rank = winner.rank,
					userId = winner.userId,
					name = Names.display(winner.userId),
					value = winner.value,
					display = Settings.formatValue(boardId, winner.value),
				})
			end
			winners[boardId] = list
		end
		result.lastWinners = { week = last.week, label = Settings.weekLabel(last.week), boards = winners }
	end
	return result
end

--- Was der Client bekommt. Mit `player`: zusätzlich seine eigenen Werte ("me").
function LeaderboardService.getPayload(player: Player?): any
	local payload: any = {
		enabled = enabled,
		reason = disabledReason,
		ready = lastPublishAt > 0,
		stale = lastReadFailed,
		updatedAt = lastPublishAt,
		refreshSeconds = READ.intervalSeconds,
		topCount = Settings.topCount,
		order = table.clone(BOARD_IDS),
		boards = buildBoards(),
		weekly = if WEEKLY_ON then buildWeekly() else nil, -- Welle B 08.12.2026
	}
	if player then
		payload.me = buildMe(player)
	end
	return payload
end

--- Die Einträge einer Liste (Rang 1 zuerst). Die Tabelle gehört dem Dienst: NICHT verändern.
function LeaderboardService.getBoard(boardId: string, limit: number?): { BoardEntry }
	local cache = boardCache[boardId]
	if not cache then
		return {}
	end
	if limit == nil or limit >= #cache.entries then
		return cache.entries
	end
	local count = math.max(0, math.floor(limit))
	return table.move(cache.entries, 1, count, 1, {})
end

--- Die zuletzt berechneten Werte des Spielers (Kopie) oder nil.
function LeaderboardService.getValues(player: Player): Values?
	local st = states[player.UserId]
	if not st then
		return nil
	end
	return table.clone(st.values)
end

--- Welle B 08.12.2026: die zuletzt berechneten Wochenwerte des Spielers (Kopie) oder nil.
function LeaderboardService.getWeeklyValues(player: Player): Values?
	local st = states[player.UserId]
	if not st then
		return nil
	end
	return table.clone(st.weekValues)
end

function LeaderboardService.isEnabled(): boolean
	return enabled
end

local function publish()
	lastPublishAt = os.time()
	for _, player in Players:GetPlayers() do
		updatedRemote:FireClient(player, LeaderboardService.getPayload(player))
	end
	LeaderboardService.BoardsUpdated:Fire(LeaderboardService.getPayload(nil))
end

---------------------------------------------------------------------------
-- Lesen der Top-Listen
---------------------------------------------------------------------------

--- Liest eine Liste (Allzeit oder Woche). WARTET. Rückgabe: Einträge oder nil bei Fehler.
local function readEntries(store: OrderedDataStore, boardId: string, count: number, label: string): { BoardEntry }?
	-- Auf Budget warten (höchstens 30 s).
	for _ = 1, 30 do
		if getBudget(Enum.DataStoreRequestType.GetSortedAsync) >= 1 then
			break
		end
		task.wait(1)
	end

	local ok, page = pcall(function(): any
		local pages = store:GetSortedAsync(false, count, 1)
		return pages:GetCurrentPage()
	end)
	if not ok then
		warnThrottled(`Lesen von '{label}' fehlgeschlagen: {tostring(page)}`)
		return nil
	end

	local entries: { BoardEntry } = {}
	for _, item in page do
		local userId = tonumber(item.key)
		local value = item.value
		if userId and type(value) == "number" then
			table.insert(entries, {
				rank = #entries + 1,
				userId = userId,
				name = Names.display(userId),
				value = value,
				display = Settings.formatValue(boardId, value),
			})
		end
	end
	return entries
end

--- Liest eine Allzeit-Liste in den Zwischenspeicher. WARTET. true bei Erfolg.
local function readBoard(boardId: string): boolean
	local store = stores[boardId]
	if not store then
		return false
	end
	local entries = readEntries(store, boardId, Settings.topCount, boardId)
	if entries == nil then
		return false
	end
	boardCache[boardId] = { entries = entries, updatedAt = os.time() }
	return true
end

--- Welle B 08.12.2026: liest eine Wochen-Liste der laufenden Woche. WARTET. true bei Erfolg.
local function readWeeklyBoard(boardId: string, week: number): boolean
	local store = Weekly.store(boardId, week)
	if not store then
		return false
	end
	local entries = readEntries(store, boardId, WEEK.displayCount, `{boardId}/Woche {week}`)
	if entries == nil then
		return false
	end
	if weeklyCache.week ~= week then
		weeklyCache = { week = week, boards = {} }
	end
	weeklyCache.boards[boardId] = { entries = entries, updatedAt = os.time() }
	return true
end

--- Alle Einträge aus allen Zwischenspeichern (für Namen).
local function allEntryLists(): { { BoardEntry } }
	local lists: { { BoardEntry } } = {}
	for _, boardId in BOARD_IDS do
		local cache = boardCache[boardId]
		if cache then
			table.insert(lists, cache.entries)
		end
		local weekCache = weeklyCache.boards[boardId]
		if weekCache then
			table.insert(lists, weekCache.entries)
		end
	end
	return lists
end

--- Fragt fehlende Namen ab (langsam, höchstens maxLookupsPerRound). WARTET. Rückgabe: Anzahl neu gefundener Namen.
local function resolveNames(): number
	local resolved = 0
	local lookups = 0
	local queued: { [number]: boolean } = {}
	local userIds: { number } = {}
	for _, entries in allEntryLists() do
		for _, entry in entries do
			table.insert(userIds, entry.userId)
		end
	end
	-- Welle B 08.12.2026: Gewinner der Vorwoche
	local last = Weekly.lastRecord()
	if last ~= nil then
		for _, winners in last.boards do
			for _, winner in winners do
				table.insert(userIds, winner.userId)
			end
		end
	end
	for _, userId in userIds do
		if lookups >= Settings.names.maxLookupsPerRound then
			break
		end
		if not queued[userId] and Names.needsLookup(userId) then
			queued[userId] = true
			lookups += 1
			if Names.lookup(userId) then
				resolved += 1
			end
			task.wait(Settings.names.lookupSpacingSeconds)
		end
	end
	if resolved > 0 then
		for _, entries in allEntryLists() do
			for _, entry in entries do
				entry.name = Names.display(entry.userId)
			end
		end
	end
	return resolved
end

--- Eine Lese-Runde über alle Listen. WARTET. true, wenn alle Listen gelesen werden konnten.
local function refreshAll(): boolean
	local allOk = true
	local anyOk = false
	local first = true
	local function pause()
		if not first then
			task.wait(READ.spacingSeconds)
		end
		first = false
	end
	for _, boardId in BOARD_IDS do
		pause()
		if readBoard(boardId) then
			anyOk = true
		else
			allOk = false
		end
	end
	-- Welle B 08.12.2026: Wochen-Listen der laufenden Woche.
	if weeklyActive() then
		local week = Settings.weekOf(os.time())
		for _, boardId in BOARD_IDS do
			pause()
			if readWeeklyBoard(boardId, week) then
				anyOk = true
			else
				allOk = false
			end
		end
	end
	lastReadFailed = not allOk
	if anyOk then
		publish() -- sofort, Namen die noch fehlen erscheinen als Platzhalter
		if resolveNames() > 0 then
			publish()
		end
	end
	return allOk
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

local function disable(reason: string, detail: string?)
	enabled = false
	disabledReason = reason
	if detail then
		warn(`[Leaderboard] Bestenlisten ausgeschaltet: {reason} ({detail})`)
	else
		warn(`[Leaderboard] Bestenlisten ausgeschaltet: {reason}`)
	end
end

local function initStores()
	local isStudio = RunService:IsStudio()
	if isStudio and Settings.studioMode == "off" then
		disable(Settings.messages.disabledStudioOff)
		return
	end

	local ok, err = pcall(function()
		for _, def in Settings.list do
			stores[def.id] = DataStoreService:GetOrderedDataStore(def.storeName)
		end
	end)
	if not ok then
		if isStudio then
			disable(Settings.messages.disabledStudio, tostring(err))
		else
			warn(`[Leaderboard] OrderedDataStores nicht verfügbar: {tostring(err)}`)
			disable(Settings.messages.unavailable, tostring(err))
		end
		return
	end

	if isStudio and Settings.studioMode == "auto" then
		local firstId = BOARD_IDS[1]
		local probeOk, probeErr = pcall(function()
			stores[firstId]:GetSortedAsync(false, 1, 1)
		end)
		if not probeOk then
			disable(Settings.messages.disabledStudio, tostring(probeErr))
			return
		end
	end

	enabled = true
	disabledReason = nil
	print("[Leaderboard] Bestenlisten aktiv.")
end

--- Welle B 08.12.2026: eine Woche ist neu abgeschlossen: Gewinne liefern, Anzeige neu schicken.
local function onWeekRecord(_record: any)
	for _, player in Players:GetPlayers() do
		local ok, err = pcall(Weekly.deliver, player)
		if not ok then
			warnThrottled(`Wochen-Gewinne für {player.Name} nicht geliefert: {tostring(err)}`)
		end
	end
	if lastPublishAt > 0 then
		pcall(function()
			resolveNames()
			publish()
		end)
	end
end

function LeaderboardService:Init()
	updatedRemote = Net.event("Leaderboard", "Updated")
	getBoardsRemote = Net.func("Leaderboard", "GetBoards")

	-- Der Client darf nur lesen. Keine Parameter, nichts, was er verfälschen könnte.
	getBoardsRemote.OnServerInvoke = function(player: Player)
		if not Net.rateLimit(player, "Leaderboard.GetBoards", RATE_GET_BOARDS) then
			return nil
		end
		local ok, result = pcall(LeaderboardService.getPayload, player)
		if ok then
			return result
		end
		warn(`[Leaderboard] GetBoards für {player.Name} fehlgeschlagen: {result}`)
		return nil
	end
end

function LeaderboardService:Start()
	-- 1. Spielstand-Ereignisse zuerst verbinden (Sofort-Aufgaben, kein Warten).
	Data.ProfileLoaded:Connect(onLoaded)
	Data.ProfileChanged:Connect(onChanged)
	Data.ProfileReleasing:Connect(onReleasing)

	Players.PlayerAdded:Connect(Names.rememberPlayer)
	for _, player in Players:GetPlayers() do
		Names.rememberPlayer(player)
		local profile = Data.getProfile(player)
		if profile and not states[player.UserId] then
			onLoaded(player, profile)
		end
	end

	connectBattleEnded()

	-- 2. Zugriff prüfen (wartet).
	initStores()
	-- Welle B 08.12.2026: Wochen-Listen und Wochen-Job (nur mit DataStore-Zugriff).
	Weekly.start(enabled and WEEKLY_ON, onWeekRecord)
	if enabled then
		-- Werte, die vor dem Einschalten berechnet wurden, brauchen Schreibaufträge.
		for _, st in states do
			st.dirty = true
		end
	end

	-- 3. Takt: neu berechnen und Fälliges schreiben.
	task.spawn(function()
		while true do
			task.wait(WRITE.tickSeconds)
			local ok, err = pcall(step)
			if not ok then
				warn(`[Leaderboard] Takt fehlgeschlagen: {err}`)
			end
		end
	end)

	-- 4. Top-Listen lesen.
	if enabled then
		task.spawn(function()
			task.wait(READ.firstReadDelaySeconds)
			local retry: number = READ.retryDelaySeconds
			while true do
				local ok, result = pcall(refreshAll)
				if ok and result then
					retry = READ.retryDelaySeconds
					task.wait(READ.intervalSeconds + math.random() * READ.jitterSeconds)
				else
					if not ok then
						warn(`[Leaderboard] Lese-Runde fehlgeschlagen: {result}`)
					end
					task.wait(math.min(retry, READ.intervalSeconds))
					retry *= 2
				end
			end
		end)
	end

	-- 5. Herunterfahren: Offenes noch schreiben (Data speichert die Profile parallel).
	game:BindToClose(function()
		if not enabled then
			return
		end
		for _, st in states do
			local player = st.player
			if player then
				local profile = Data.getProfile(player)
				if profile then
					pcall(function()
						applySnapshot(st, Scores.snapshot(profile), player)
					end)
				end
			end
			st.urgent = true
			if hasWork(st) then
				task.spawn(flushState, st)
			end
		end
		local deadline = os.clock() + WRITE.shutdownFlushSeconds
		task.wait(1) -- Data gibt die Profile gleichzeitig frei; deren ProfileReleasing startet weitere Schreibvorgänge.
		while activeFlushes > 0 and os.clock() < deadline do
			task.wait(0.25)
		end
	end)
end

return LeaderboardService
