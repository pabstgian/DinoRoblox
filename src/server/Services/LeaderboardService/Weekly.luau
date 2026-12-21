--!strict
--[[
	LeaderboardService/Weekly.luau – Wochen-Listen, Wochen-Abschluss und Belohnung "Wochen-Champion"
	(Welle B 08.12.2026). Einstellungen: Config/Leaderboards.weekly, Doku: docs/systeme/Leaderboards.md.

	Ablauf:
	1. Jede Liste hat pro Woche einen eigenen OrderedDataStore (Leaderboards.weeklyStoreName). Weekly.store()
	   liefert ihn (zwischengespeichert). Geschrieben wird von init.luau (gleiche Drosselung wie die Allzeit-Listen).
	2. Wochen-Job (jeder Server, alle checkIntervalSeconds): Ist eine vergangene Woche (bis closeLookbackWeeks zurück)
	   noch nicht abgeschlossen und sind seit Wochenende closeDelaySeconds + Zufall vergangen, dann:
	   a) GetAsync auf den Gewinner-Eintrag ("W" .. Woche). Schon da: übernehmen, fertig.
	   b) Top-Plätze jeder Wochen-Liste lesen (GetSortedAsync, maxWinners Plätze). Ein Lesefehler: später erneut.
	   c) UpdateAsync auf denselben Schlüssel: Steht schon ein Eintrag da, wird nichts geändert (der erste Server
	      gewinnt, Sperre über den Wochen-Schlüssel). Sonst werden die Gewinner geschrieben.
	   Nach dem Abschluss ändert sich der Eintrag nie mehr. Alle Server liefern nur aus dem gespeicherten Eintrag.
	3. Lieferung (Weekly.deliver): beim Beitritt, nach jedem neu bekannten Eintrag und im Job-Takt. Für jede Woche
	   der letzten deliveryWeeks, in der der Spieler Gewinner ist: in EINEM Data.update prüfen, ob der Merker
	   extra.WeeklyChampion.got["<Woche>_<Liste>"] fehlt, dann Eintrag ins Abhol-Fach (PlaytimeService) und Merker
	   setzen. Danach Trophäe (Data.grantTrophy, gibt es nur einmal) und Meldung. Doppelte Vergabe ist damit
	   ausgeschlossen: der Eintrag ist pro Woche fest, der Merker liegt im Profil (Sitzungssperre des Daten-Dienstes).
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local function loadModule(root: Instance, ...: string): any
	local node: Instance = root
	for _, name in { ... } do
		node = node:WaitForChild(name)
	end
	return (require :: any)(node)
end

local Settings = loadModule(ReplicatedStorage, "Shared", "Config", "Leaderboards")
local Rarities = loadModule(ReplicatedStorage, "Shared", "Config", "Rarities")
local Variants = loadModule(ReplicatedStorage, "Shared", "Config", "Variants")
local Data = loadModule(ServerScriptService, "Server", "Data")
local W = Settings.weekly

local Weekly = {}

export type Winner = {
	userId: number,
	value: number,
	rank: number,
}

export type WeekRecordGlobal = {
	week: number,
	closedAt: number,
	boards: { [string]: { Winner } },
}

local enabled = false
local recordStore: DataStore? = nil
local storeCache: { [number]: { [string]: OrderedDataStore } } = {}
--- Abgeschlossene Wochen (Woche -> Eintrag). Ändern sich nie mehr.
local records: { [number]: WeekRecordGlobal } = {}
--- Woche -> os.clock(), ab wann der nächste Versuch erlaubt ist.
local retryAt: { [number]: number } = {}
--- Zufälliger Zuschlag dieses Servers (Sekunden nach Wochenende + closeDelaySeconds).
local jitter = Random.new():NextNumber() * W.closeJitterSeconds
--- Spieler, denen die Meldung "Abhol-Fach voll" in dieser Sitzung schon geschickt wurde.
local fullNotified: { [Player]: boolean } = {}
local onRecordCallback: ((WeekRecordGlobal) -> ())? = nil
--- 16.12.2026: Start-Woche (Preis W.launch). nil = noch nicht gelesen.
local launchWeek: number? = if W.launch and type(W.launch.week) == "number" then W.launch.week else nil
local lastWarnAt = -math.huge

local function warnThrottled(message: string)
	local now = os.clock()
	if now - lastWarnAt >= 60 then
		lastWarnAt = now
		warn(`[Leaderboard/Weekly] {message}`)
	end
end

local function fill(template: string, values: { [string]: any }): string
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		local value = values[key]
		return if value == nil then "{" .. key .. "}" else tostring(value)
	end))
end

---------------------------------------------------------------------------
-- Wochen und Stores
---------------------------------------------------------------------------

--- Aktuelle Wochennummer (Server-Zeit UTC).
function Weekly.current(): number
	return Settings.weekOf(os.time())
end

function Weekly.isEnabled(): boolean
	return enabled
end

--- OrderedDataStore der Wochen-Liste (nil, wenn ausgeschaltet oder nicht verfügbar).
function Weekly.store(boardId: string, week: number): OrderedDataStore?
	if not enabled then
		return nil
	end
	local byBoard = storeCache[week]
	if byBoard == nil then
		byBoard = {}
		storeCache[week] = byBoard
		-- Alte Wochen vergessen (die Stores bleiben in Roblox, nur der Zwischenspeicher wird klein gehalten).
		local current = Weekly.current()
		for cachedWeek in storeCache do
			if cachedWeek < current - W.closeLookbackWeeks - 1 then
				storeCache[cachedWeek] = nil
			end
		end
	end
	local store = byBoard[boardId]
	if store == nil then
		local ok, result = pcall(function(): OrderedDataStore
			return DataStoreService:GetOrderedDataStore(Settings.weeklyStoreName(boardId, week))
		end)
		if not ok then
			warnThrottled(`Wochen-Store {boardId}/{week} nicht verfügbar: {tostring(result)}`)
			return nil
		end
		store = result
		byBoard[boardId] = result
	end
	return store
end

local function getBudget(requestType: Enum.DataStoreRequestType): number
	local ok, value = pcall(function(): number
		return DataStoreService:GetRequestBudgetForRequestType(requestType)
	end)
	return if ok and type(value) == "number" then value else math.huge
end

--- Wartet höchstens `seconds` auf Budget. WARTET.
local function waitBudget(requestType: Enum.DataStoreRequestType, seconds: number)
	for _ = 1, seconds do
		if getBudget(requestType) >= 1 then
			return
		end
		task.wait(1)
	end
end

---------------------------------------------------------------------------
-- Gewinner-Einträge
---------------------------------------------------------------------------

--- Prüft und säubert einen gelesenen Eintrag. nil = kein gültiger, abgeschlossener Eintrag.
local function readRecord(raw: any, week: number): WeekRecordGlobal?
	if type(raw) ~= "table" or type(raw.boards) ~= "table" then
		return nil
	end
	local boards: { [string]: { Winner } } = {}
	for boardId, list in raw.boards do
		if type(boardId) == "string" and type(list) == "table" then
			local clean: { Winner } = {}
			for _, item in list do
				if type(item) == "table" and type(item.userId) == "number" and type(item.value) == "number" then
					table.insert(clean, {
						userId = item.userId,
						value = item.value,
						rank = if type(item.rank) == "number" then item.rank else #clean + 1,
					})
				end
			end
			boards[boardId] = clean
		end
	end
	return {
		week = week,
		closedAt = if type(raw.closedAt) == "number" then raw.closedAt else 0,
		boards = boards,
	}
end

local function remember(record: WeekRecordGlobal)
	local known = records[record.week] ~= nil
	records[record.week] = record
	-- Alte Wochen vergessen.
	local current = Weekly.current()
	for week in records do
		if week < current - math.max(W.deliveryWeeks, W.closeLookbackWeeks) - 1 then
			records[week] = nil
		end
	end
	-- Namen der Gewinner löst init.luau in der nächsten Lese-Runde auf (resolveNames).
	if not known then
		if onRecordCallback then
			task.spawn(onRecordCallback, record)
		end
	end
end

--[[
	Gewinner aus einer sortierten Seite (absteigend): Plätze 1..rewardPlaces, dazu alle mit dem gleichen Wert wie der
	letzte belohnte Platz (höchstens maxWinners). Rang = 1 + Anzahl Spieler mit grösserem Wert. Wert 0 gewinnt nie.
]]
local function pickWinners(page: { any }): { Winner }
	local winners: { Winner } = {}
	local lastValue: number? = nil
	local rank = 0
	for index, item in page do
		local userId = tonumber(item.key)
		local value = item.value
		if userId == nil or type(value) ~= "number" or value <= 0 then
			continue
		end
		if #winners >= W.maxWinners then
			break
		end
		if #winners >= W.rewardPlaces and value ~= lastValue then
			break
		end
		if value ~= lastValue then
			rank = index
			lastValue = value
		end
		table.insert(winners, { userId = userId, value = value, rank = rank })
	end
	return winners
end

--- Schliesst eine Woche ab oder übernimmt den schon vorhandenen Eintrag. WARTET. true = Eintrag bekannt.
local function closeWeek(week: number): boolean
	local store = recordStore
	if store == nil then
		return false
	end
	local key = "W" .. tostring(week)

	waitBudget(Enum.DataStoreRequestType.GetAsync, 20)
	local okGet, existing = pcall(function(): any
		return store:GetAsync(key)
	end)
	if not okGet then
		warnThrottled(`Gewinner-Eintrag {key} nicht lesbar: {tostring(existing)}`)
		return false
	end
	local known = readRecord(existing, week)
	if known then
		remember(known)
		return true
	end

	-- Top-Plätze jeder Wochen-Liste lesen. Alle müssen klappen, sonst später erneut.
	local boards: { [string]: { Winner } } = {}
	for index, def in Settings.list do
		if index > 1 then
			task.wait(Settings.read.spacingSeconds)
		end
		local weeklyStore = Weekly.store(def.id, week)
		if weeklyStore == nil then
			return false
		end
		waitBudget(Enum.DataStoreRequestType.GetSortedAsync, 30)
		local okRead, page = pcall(function(): any
			return weeklyStore:GetSortedAsync(false, W.maxWinners):GetCurrentPage()
		end)
		if not okRead then
			warnThrottled(`Wochen-Liste {def.id}/{week} nicht lesbar: {tostring(page)}`)
			return false
		end
		boards[def.id] = pickWinners(page)
	end

	-- UpdateAsync mit dem Wochen-Schlüssel als Sperre: steht schon ein Eintrag da, bleibt er (erster Server gewinnt).
	local stored: any = nil
	waitBudget(Enum.DataStoreRequestType.UpdateAsync, 20)
	local okUpdate, result = pcall(function(): any
		return store:UpdateAsync(key, function(old: any): any
			if readRecord(old, week) ~= nil then
				stored = old
				return nil -- schon abgeschlossen: nichts ändern
			end
			local new = {
				week = week,
				closedAt = os.time(),
				closedBy = game.JobId,
				boards = boards,
			}
			stored = new
			return new
		end)
	end)
	if not okUpdate then
		warnThrottled(`Gewinner-Eintrag {key} nicht schreibbar: {tostring(result)}`)
		return false
	end
	local final = readRecord(if type(result) == "table" then result else stored, week)
	if final == nil then
		return false
	end
	remember(final)
	print(`[Leaderboard/Weekly] Woche {week} ({Settings.weekLabel(week)}) abgeschlossen.`)
	return true
end

--- Liest bekannte Einträge der letzten Wochen (nur lesen, nichts abschliessen). WARTET.
local function preload()
	local store = recordStore
	if store == nil then
		return
	end
	local current = Weekly.current()
	for week = current - W.deliveryWeeks, current - 1 do
		if records[week] == nil then
			waitBudget(Enum.DataStoreRequestType.GetAsync, 20)
			local ok, raw = pcall(function(): any
				return store:GetAsync("W" .. tostring(week))
			end)
			if ok then
				local record = readRecord(raw, week)
				if record then
					remember(record)
				end
			else
				warnThrottled(`Gewinner-Eintrag W{week} nicht lesbar: {tostring(raw)}`)
			end
			task.wait(0.5)
		end
	end
end

--- Ein Takt des Wochen-Jobs. WARTET.
local function jobStep()
	local current = Weekly.current()
	local due = Settings.weekStart(current) + W.closeDelaySeconds + jitter
	for back = 1, W.closeLookbackWeeks do
		local week = current - back
		if records[week] == nil and (back > 1 or os.time() >= due) then
			local at = retryAt[week]
			if at == nil or os.clock() >= at then
				if not closeWeek(week) then
					retryAt[week] = os.clock() + W.retrySeconds
				end
			end
		end
	end
	-- Zurückgehaltene Gewinne (Abhol-Fach voll) erneut versuchen.
	for _, player in Players:GetPlayers() do
		Weekly.deliver(player)
	end
end

---------------------------------------------------------------------------
-- Lieferung
---------------------------------------------------------------------------

local function getPlaytimeService(): any
	local services = script.Parent.Parent
	local module = if services then services:FindFirstChild("PlaytimeService") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module :: ModuleScript)
	return if ok then result else nil
end

local function rewardTexts(rarityId: string, variantId: string): (string, string)
	local rarity = Rarities.get(rarityId)
	local variant = Variants.get(variantId)
	local rarityText = if rarity then rarity.displayName else rarityId
	local variantText = if variant then variant.displayName else variantId
	return rarityText, variantText
end

--- Start-Woche (16.12.2026). nil = noch unbekannt.
function Weekly.launchWeek(): number?
	return launchWeek
end

--- Liest oder setzt die Start-Woche (erster Server gewinnt). WARTET. true = bekannt.
local function ensureLaunchWeek(): boolean
	if launchWeek ~= nil or not (W.launch and W.launch.enabled ~= false) then
		return true
	end
	local store = recordStore
	if store == nil then
		return false
	end
	local current = Weekly.current()
	waitBudget(Enum.DataStoreRequestType.UpdateAsync, 20)
	local ok, result = pcall(function(): any
		return store:UpdateAsync("LaunchWeek", function(old: any): any
			if type(old) == "number" then
				return nil
			end
			return current
		end)
	end)
	if not ok then
		warnThrottled(`Start-Woche nicht lesbar: {tostring(result)}`)
		return false
	end
	if type(result) ~= "number" then
		-- UpdateAsync gibt bei "nichts ändern" den alten Wert zurück; sicherheitshalber lesen
		local okGet, raw = pcall(function(): any
			return store:GetAsync("LaunchWeek")
		end)
		if not okGet or type(raw) ~= "number" then
			return false
		end
		result = raw
	end
	launchWeek = result
	print(`[Leaderboard/Weekly] Start-Woche: {result} ({Settings.weekLabel(result)}).`)
	return true
end

--- Legt einen Gewinn ins Abhol-Fach (genau einmal pro Woche und Liste). Wartet nie (bis auf Lade-Aufrufe).
local function grant(player: Player, week: number, boardId: string, rank: number, playtime: any)
	local key = `{week}_{boardId}`
	local current = Weekly.current()
	local rewardRarity, rewardVariant = Settings.weeklyReward(week, launchWeek, false)
	local entry = {
		kind = "Dino",
		rarity = rewardRarity,
		count = 1,
		variant = rewardVariant,
		champion = key,
	}
	local ok, result = Data.update(player, function(p: any): string
		local extra = p.extra
		if type(extra) ~= "table" then
			return "invalid"
		end
		local box = extra.WeeklyChampion
		local got = if type(box) == "table" and type(box.got) == "table" then box.got else nil
		if got ~= nil and got[key] ~= nil then
			return "already"
		end
		if not playtime.addMailboxEntry(p, entry) then
			return "mailboxFull"
		end
		if got == nil then
			got = {}
			extra.WeeklyChampion = { got = got }
		end
		got[key] = week
		-- Alte Merker aufräumen (älter als die geprüften Wochen).
		for oldKey, oldWeek in got do
			if type(oldWeek) ~= "number" or oldWeek < current - W.deliveryWeeks - 1 then
				got[oldKey] = nil
			end
		end
		return "ok"
	end)
	if not ok then
		warnThrottled(`Lieferung {key} an {player.Name} fehlgeschlagen: {tostring(result)}`)
		return
	end
	if result == "ok" then
		local trophyId = `{W.trophyPrefix}{boardId}_{week}`
		local okTrophy, isNew, err = pcall(Data.grantTrophy, player, trophyId)
		if not okTrophy or (isNew ~= true and err ~= nil) then
			warn(`[Leaderboard/Weekly] Trophäe {trophyId} für {player.Name}: {tostring(if okTrophy then err else isNew)}`)
		end
		local def = Settings.byId[boardId]
		local rarityText, variantText = rewardTexts(rewardRarity, rewardVariant)
		local message = fill(W.texts.won, {
			place = rank,
			board = if def then def.displayName else boardId,
			week = Settings.weekLabel(week),
			rarity = rarityText,
			variant = variantText,
		})
		print(`[Leaderboard/Weekly] {player.Name} ist Wochen-Champion ({key}, Platz {rank}).`)
		if type(playtime.notify) == "function" then
			pcall(playtime.notify, player, { message })
		end
	elseif result == "mailboxFull" then
		if not fullNotified[player] then
			fullNotified[player] = true
			if type(playtime.notify) == "function" then
				pcall(playtime.notify, player, { W.texts.mailboxFull })
			end
		end
	end
end

--[[
	20.12.2026: Bestenlisten-Dino (Settings.weeklyDino, Kronarok). Genau einmal pro Spieler: Merker
	extra.KronarokReward und Besitz-Prüfung. Kein Platz frei: Meldung (einmal pro Sitzung), nächster Versuch beim
	nächsten deliver. Der Dino kommt geschützt ins Inventar (ProfileOps BOUND_REWARD: Schutz nicht lösbar, nie handelbar).
	Wartet nie.
]]
local dinoFullNotified: { [Player]: boolean } = {}
local function grantWeeklyDino(player: Player, week: number, boardId: string, rank: number)
	local cfg = Settings.weeklyDino
	local profile = Data.getProfile(player)
	if profile == nil or type(profile.extra) ~= "table" then
		return
	end
	if profile.extra.KronarokReward ~= nil then
		return
	end
	local function mark(uid: string?)
		Data.update(player, function(p: any): string
			if type(p.extra) == "table" and p.extra.KronarokReward == nil then
				p.extra.KronarokReward = { week = week, board = boardId, rank = rank, uid = uid, at = os.time() }
			end
			return "ok"
		end)
	end
	if type(profile.dinos) == "table" then
		for _, dino in profile.dinos do
			if type(dino) == "table" and dino.dinoId == cfg.dinoId then
				mark(nil) -- hat ihn schon (z. B. von Hand vergeben): nur merken
				return
			end
		end
	end
	local playtime = getPlaytimeService()
	local function notify(text: string)
		if playtime ~= nil and type(playtime.notify) == "function" then
			pcall(playtime.notify, player, { text })
		end
	end
	if Data.getFreeSlots(player) <= 0 then
		if not dinoFullNotified[player] then
			dinoFullNotified[player] = true
			notify(cfg.texts.full)
		end
		return
	end
	local Eggs = loadModule(ReplicatedStorage, "Shared", "Config", "Eggs")
	local progress = if type(profile.ageProgress) == "table" then profile.ageProgress else nil
	local okAge, age = pcall(Eggs.highestOpenAge, progress)
	if not okAge or type(age) ~= "string" then
		age = Eggs.ageOrder[1]
	end
	local uid, err = Data.addDino(player, { dinoId = cfg.dinoId, egg = `{age}_7`, paid = true })
	if uid == nil then
		warnThrottled(`{cfg.dinoId} für {player.Name} abgelehnt: {tostring(err)}`)
		return
	end
	mark(uid)
	local okLock, lockErr = Data.setDinoLocked(player, uid, true)
	if not okLock then
		warn(`[Leaderboard/Weekly] {cfg.dinoId} {uid} nicht geschützt: {tostring(lockErr)}`)
	end
	local def = Settings.byId[boardId]
	print(`[Leaderboard/Weekly] {player.Name} bekommt {cfg.dinoId} ({week}_{boardId}, Platz {rank}).`)
	notify(fill(cfg.texts.won, { place = rank, board = if def then def.displayName else boardId }))
end

--- Liefert alle noch nicht gelieferten Gewinne des Spielers. Wartet nie (prüft im Speicher, dann Data.update).
function Weekly.deliver(player: Player)
	if not enabled or player.Parent ~= Players then
		return
	end
	-- Preis hängt an der Start-Woche: erst liefern, wenn sie bekannt ist
	if launchWeek == nil and W.launch and W.launch.enabled ~= false then
		return
	end
	local profile = Data.getProfile(player)
	if profile == nil then
		return
	end
	local extra = profile.extra
	local box = if type(extra) == "table" then extra.WeeklyChampion else nil
	local got = if type(box) == "table" and type(box.got) == "table" then box.got else {}
	local current = Weekly.current()
	local playtime: any = nil
	local dinoCfg = Settings.weeklyDino
	for week, record in records do
		if week >= current - W.deliveryWeeks and week < current then
			for boardId, winners in record.boards do
				for _, winner in winners do
					-- 20.12.2026: Bestenlisten-Dino für Platz 1 bis maxRank (einmal pro Spieler)
					if
						type(dinoCfg) == "table"
						and dinoCfg.enabled
						and winner.userId == player.UserId
						and winner.rank <= dinoCfg.maxRank
						and week >= dinoCfg.fromWeek
						and type(extra) == "table"
						and extra.KronarokReward == nil
					then
						local okDino, errDino = pcall(grantWeeklyDino, player, week, boardId, winner.rank)
						if not okDino then
							warnThrottled(`Bestenlisten-Dino an {player.Name}: {tostring(errDino)}`)
						end
					end
					if winner.userId == player.UserId and got[`{week}_{boardId}`] == nil then
						if playtime == nil then
							playtime = getPlaytimeService()
							if playtime == nil or type(playtime.addMailboxEntry) ~= "function" then
								warnThrottled("PlaytimeService.addMailboxEntry fehlt: Gewinne bleiben reserviert.")
								return
							end
						end
						grant(player, week, boardId, winner.rank, playtime)
					end
				end
			end
		end
	end
end

--- Gewinner der letzten abgeschlossenen Woche (für die Anzeige) oder nil.
function Weekly.lastRecord(): WeekRecordGlobal?
	return records[Weekly.current() - 1]
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

--[[
	Einschalten (nach der Zugriffsprüfung der Bestenlisten). `onRecord(record)` wird aufgerufen, sobald eine Woche
	neu bekannt ist (z. B. um die Anzeige neu zu schicken). Startet den Job im Hintergrund.
]]
function Weekly.start(listsEnabled: boolean, onRecord: ((WeekRecordGlobal) -> ())?)
	if not listsEnabled or W.enabled == false then
		enabled = false
		return
	end
	local ok, result = pcall(function(): DataStore
		return DataStoreService:GetDataStore(W.recordStoreName)
	end)
	if not ok then
		warn(`[Leaderboard/Weekly] Gewinner-Store nicht verfügbar, Wochen-Belohnung aus: {tostring(result)}`)
		enabled = false
		return
	end
	recordStore = result
	enabled = true
	onRecordCallback = onRecord

	Players.PlayerRemoving:Connect(function(player: Player)
		fullNotified[player] = nil
		dinoFullNotified[player] = nil
	end)

	task.spawn(function()
		for _ = 1, 10 do
			local okLaunch, known = pcall(ensureLaunchWeek)
			if okLaunch and known then
				break
			end
			task.wait(W.retrySeconds / 4)
		end
		local okPreload, err = pcall(preload)
		if not okPreload then
			warn(`[Leaderboard/Weekly] Vorladen fehlgeschlagen: {tostring(err)}`)
		end
		while true do
			if launchWeek == nil then
				pcall(ensureLaunchWeek)
			end
			local okStep, stepErr = pcall(jobStep)
			if not okStep then
				warnThrottled(`Wochen-Job fehlgeschlagen: {tostring(stepErr)}`)
			end
			task.wait(W.checkIntervalSeconds)
		end
	end)
end

return Weekly
