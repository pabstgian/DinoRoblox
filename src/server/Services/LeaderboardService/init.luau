--!strict
--[[
	LeaderboardService – drei globale Bestenlisten (OrderedDataStore), Server-Seite.

	  Wins        Meiste Siege              profile.stats.rewardedWins (nur belohnte Siege, setzt BattleService;
	                                        Fehler-Runde C. Alter Spielstand ohne Zähler: profile.battle.wins)
	  Collection  Seltenste Sammlung        Summe der Kartenwerte aller verschiedenen Karten (Scores.luau)
	  Level       Höchstes Dino-Level       profile.stats.highestLevel

	Ablauf:
	- Werte werden aus dem Profil berechnet (nie vom Client). Auslöser: Data.ProfileChanged
	  ("dinos", "trade", "battle") und BattleService.BattleEnded (falls vorhanden).
	- Der Wert "rarityScore" der Sammlung wird auch ins Profil geschrieben (Data.setStat), wie in docs/speichern.md vorgesehen.
	- Geschrieben wird nur bei Änderung, pro Spieler und Liste höchstens alle write.minIntervalSeconds,
	  nur mit freiem Anfrage-Budget, beim Verlassen und beim Herunterfahren sofort (mit Wiederholung).
	- Gelesen werden die Top 100 jeder Liste alle read.intervalSeconds, im Zwischenspeicher gehalten und an die
	  Clients verteilt.
	- In Studio ohne API-Zugriff sind die Bestenlisten ausgeschaltet (Log), alles andere läuft weiter.

	Remotes (System "Leaderboard"), Details in docs/systeme/Leaderboards.md:
	  Func  GetBoards  () -> Payload (Top 100 aller Listen + eigene Werte)
	  Event Updated    Server -> Client: derselbe Payload, nach jedem Lesen

	Server-API (z. B. für die Lobby-Tafeln, falls sie serverseitig gebaut werden):
	  LeaderboardService.getBoard(boardId, limit?): { BoardEntry }   (nicht verändern!)
	  LeaderboardService.getPayload(player?): Payload
	  LeaderboardService.getValues(player): { [boardId]: number }?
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
local Scores = require(script.Scores)
local Names = require(script.Names)

local READ = Settings.read
local WRITE = Settings.write
local BOARD_IDS: { string } = Settings.order

local RATE_GET_BOARDS = 0.5

---------------------------------------------------------------------------
-- Typen
---------------------------------------------------------------------------

type Values = { [string]: number }

export type BoardEntry = {
	rank: number,
	userId: number,
	name: string,
	value: number,
}

type State = {
	userId: number,
	--- nil, sobald das Profil freigegeben wurde.
	player: Player?,
	--- Zuletzt berechnete Werte.
	values: Values,
	--- Zuletzt bestätigt geschriebene Werte (am Anfang aus dem Profil gelesen).
	lastWritten: Values,
	--- Noch zu schreibende Werte.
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
local lastPublishAt = 0
local lastReadFailed = false
local activeFlushes = 0
local lastWarnAt = -math.huge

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
-- Gespeicherter Stand "was ist schon in der Liste" (im Profil: extra.Leaderboard)
---------------------------------------------------------------------------

local function storeNameOf(boardId: string): string
	return Settings.byId[boardId].storeName
end

local function readPersisted(profile: any): Values
	local result: Values = {}
	local extra = profile.extra
	local saved = if type(extra) == "table" then extra.Leaderboard else nil
	if type(saved) == "table" then
		for _, boardId in BOARD_IDS do
			local value = saved[storeNameOf(boardId)]
			if type(value) == "number" then
				result[boardId] = value
			end
		end
	end
	return result
end

local function persistWritten(st: State, boardId: string, value: number)
	local player = st.player
	if not player then
		return -- Profil schon freigegeben: beim nächsten Beitritt wird der Wert einmal erneut geschrieben (harmlos).
	end
	local key = storeNameOf(boardId)
	Data.update(player, function(profile: any)
		local extra = profile.extra
		if type(extra) ~= "table" then
			return
		end
		local saved = extra.Leaderboard
		if type(saved) ~= "table" then
			saved = {}
			extra.Leaderboard = saved
		end
		saved[key] = value
	end)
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

local function applyValues(st: State, values: Values, player: Player?)
	st.values = values
	-- Der Sammlungswert gehört auch ins Profil (stats.rarityScore, siehe docs/speichern.md).
	if player and Data.getStat(player, "rarityScore") ~= values.Collection then
		Data.setStat(player, "rarityScore", values.Collection)
	end
	if not enabled then
		return
	end
	for _, boardId in BOARD_IDS do
		local value = values[boardId] or 0
		if needsWrite(value, st.lastWritten[boardId]) then
			st.pending[boardId] = value
		else
			st.pending[boardId] = nil
		end
	end
end

local function newState(userId: number, player: Player, profile: any): State
	return {
		userId = userId,
		player = player,
		values = {},
		lastWritten = readPersisted(profile),
		pending = {},
		lastWriteAt = {},
		retryAt = {},
		inFlight = {},
		dirty = false,
		urgent = false,
		released = false,
		flushing = false,
		goneSince = nil,
	}
end

---------------------------------------------------------------------------
-- Schreiben
---------------------------------------------------------------------------

--- Schreibt den vorgemerkten Wert einer Liste. WARTET. true bei Erfolg.
local function writeOne(st: State, boardId: string): boolean
	local value = st.pending[boardId]
	local store = stores[boardId]
	if value == nil or store == nil or st.inFlight[boardId] then
		return false
	end
	st.inFlight[boardId] = true
	st.lastWriteAt[boardId] = os.clock()
	local ok, err = pcall(function()
		store:SetAsync(tostring(st.userId), value)
	end)
	st.inFlight[boardId] = nil

	if ok then
		st.lastWritten[boardId] = value
		if st.pending[boardId] == value then
			st.pending[boardId] = nil
		end
		st.retryAt[boardId] = nil
		persistWritten(st, boardId, value)
		if st.values[boardId] ~= value then
			st.dirty = true -- der Wert hat sich während des Schreibens geändert
		end
		return true
	end
	st.retryAt[boardId] = os.clock() + WRITE.retryDelaySeconds
	warnThrottled(`Schreiben in '{boardId}' fehlgeschlagen (UserId {st.userId}): {tostring(err)}`)
	return false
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
		for _, boardId in BOARD_IDS do
			if st.pending[boardId] ~= nil and waitForWriteBudget() then
				writeOne(st, boardId)
			end
		end
		if next(st.pending) == nil then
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

		if player and st.dirty then
			local profile = Data.getProfile(player)
			if profile then
				st.dirty = false
				local ok, err = pcall(function()
					applyValues(st, Scores.compute(profile), player)
				end)
				if not ok then
					warn(`[Leaderboard] Berechnung für {player.Name} fehlgeschlagen: {err}`)
				end
			end
		end

		if enabled and not st.flushing then
			for _, boardId in BOARD_IDS do
				if writes >= WRITE.maxWritesPerTick then
					break
				end
				local value = st.pending[boardId]
				if value ~= nil and not st.inFlight[boardId] then
					local lastAt = st.lastWriteAt[boardId]
					local due = st.urgent or lastAt == nil or now - lastAt >= WRITE.minIntervalSeconds
					local retryAt = st.retryAt[boardId]
					if due and (retryAt == nil or now >= retryAt) and hasWriteBudget(st.urgent) then
						writes += 1
						task.spawn(writeOne, st, boardId)
					end
				end
			end
		end

		if st.released and not st.flushing and next(st.pending) == nil and next(st.inFlight) == nil then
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
		applyValues(st, Scores.compute(profile), player)
	end)
	if not ok then
		st.dirty = true
		warn(`[Leaderboard] Erste Berechnung für {player.Name} fehlgeschlagen: {err}`)
	end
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
	if what == "dinos" or what == "trade" or what == "battle" or what == "rebirth" then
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
		applyValues(st, Scores.compute(profile), player)
	end)
	if not ok then
		warn(`[Leaderboard] Endwerte für {player.Name} fehlgeschlagen: {err}`)
	end
	st.dirty = false
	st.player = nil
	st.released = true
	st.urgent = true
	if enabled and next(st.pending) ~= nil then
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

local function buildBoards(): any
	local boards: any = {}
	for _, boardId in BOARD_IDS do
		local def = Settings.byId[boardId]
		local cache = boardCache[boardId]
		boards[boardId] = {
			id = boardId,
			displayName = def.displayName,
			description = def.description,
			unitLabel = def.unitLabel,
			entries = if cache then cache.entries else {},
		}
	end
	return boards
end

local function buildMe(player: Player): any
	local me: any = {}
	local st = states[player.UserId]
	for _, boardId in BOARD_IDS do
		local rank: number? = nil
		local cache = boardCache[boardId]
		if cache then
			for _, entry in cache.entries do
				if entry.userId == player.UserId then
					rank = entry.rank
					break
				end
			end
		end
		me[boardId] = {
			value = if st then (st.values[boardId] or 0) else 0,
			rank = rank, -- nil = nicht in den Top 100
		}
	end
	return me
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

--- Liest eine Liste in den Zwischenspeicher. WARTET. true bei Erfolg.
local function readBoard(boardId: string): boolean
	local store = stores[boardId]
	if not store then
		return false
	end
	-- Auf Budget warten (höchstens 30 s).
	for _ = 1, 30 do
		if getBudget(Enum.DataStoreRequestType.GetSortedAsync) >= 1 then
			break
		end
		task.wait(1)
	end

	local ok, page = pcall(function(): any
		local pages = store:GetSortedAsync(false, Settings.topCount, 1)
		return pages:GetCurrentPage()
	end)
	if not ok then
		warnThrottled(`Lesen von '{boardId}' fehlgeschlagen: {tostring(page)}`)
		return false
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
			})
		end
	end
	boardCache[boardId] = { entries = entries, updatedAt = os.time() }
	return true
end

--- Fragt fehlende Namen ab (langsam, höchstens maxLookupsPerRound). WARTET. Rückgabe: Anzahl neu gefundener Namen.
local function resolveNames(): number
	local resolved = 0
	local lookups = 0
	local queued: { [number]: boolean } = {}
	for _, boardId in BOARD_IDS do
		local cache = boardCache[boardId]
		if cache then
			for _, entry in cache.entries do
				if lookups >= Settings.names.maxLookupsPerRound then
					break
				end
				if not queued[entry.userId] and Names.needsLookup(entry.userId) then
					queued[entry.userId] = true
					lookups += 1
					if Names.lookup(entry.userId) then
						resolved += 1
					end
					task.wait(Settings.names.lookupSpacingSeconds)
				end
			end
		end
	end
	if resolved > 0 then
		for _, cache in boardCache do
			for _, entry in cache.entries do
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
	for index, boardId in BOARD_IDS do
		if index > 1 then
			task.wait(READ.spacingSeconds)
		end
		if readBoard(boardId) then
			anyOk = true
		else
			allOk = false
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
						applyValues(st, Scores.compute(profile), player)
					end)
				end
			end
			st.urgent = true
			if next(st.pending) ~= nil then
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
