--!strict
--[[
	MatchmakingService – Gegnersuche mit verstecktem Stärkewert (Agent 24).
	Einstiegspunkt: Main.server.luau ruft :Init() und :Start().

	Ersetzt die Test-Warteschlange von BattleService (dort `testQueue`, "erster freier Gegner"):
	- Jedes Team hat einen versteckten Stärkewert (Strength.luau, Formel in Config.Matchmaking).
	- Die Suche nimmt einen Gegner mit ähnlicher Stärke. Das erlaubte Fenster wächst mit der Wartezeit.
	- Ein Bot tritt NUR an, wenn nach Config.Matchmaking.bot.waitSeconds kein Gegner gefunden wurde.
	  Sein Team hat dieselbe Stärke (± Streuung) wie das des Spielers (BotTeam.luau).
	- Fairer erster Kampf (Fehler-Runde C): Liefert TutorialService.getFirstBattleSettings(player) Werte
	  (Config.Tutorial.firstBattle, nur beim Tutorial-Schritt "Battle" vor dem ersten beendeten Kampf), dann:
	  Bot schon nach botWaitSeconds (5 s), Bot-Team-Stärke x strengthFactor (0.85, ohne Streuung), Bot-Können
	  skill (0.3), und bei preferBot kein echter Gegner. Wird jede Runde neu abgefragt.
	- Kämpfe starten über BattleService.startBattle(spec). Belohnungen, Team-Sperren, Handel-Abbruch
	  und das Attribut "InBattle" macht BattleService.

	Modi: Die Suche gibt es für das gewertete 1v1 ("Ranked"). Freundeskampf (Herausforderung, ohne
	Belohnung, Designer-Entscheid 6) und Boss-Raid (Warteraum) führt BattleService schon vollständig
	(Remotes Battle.InviteFriend / RespondInvite / CancelInvite / JoinRaid / LeaveRaid). join() mit
	diesen Modi antwortet mit einem Hinweis-Code. Siehe docs/systeme/Matchmaking.md.

	Der STÄRKEWERT geht NIE an einen Client: keine Antwort, kein Ereignis, kein Attribut enthält ihn.

	VERTRAG (mit Punkt aufrufen, keine dieser Funktionen wartet)
	    MatchmakingService.join(player, mode?): { ok, code?, message?, mode?, since? }
	        mode = "Ranked" (Standard). Antwort wie bei den Remotes (Texte Deutsch).
	    MatchmakingService.leave(player): { ok, code?, message? }
	    MatchmakingService.isSearching(player): boolean
	    MatchmakingService.getStrength(player): number
	        Team-Stärke des aktuellen Teams (0 ohne Spielstand/Team). NUR für Server-Code.
	    MatchmakingService.getTeamStrength(dinos): number
	        Team-Stärke einer Liste { { dinoId, level, variant?, fossilized? }, … }.
	    MatchmakingService.buildBotTeam(player, strength?): { { dinoId, level, variant, fossilized } }?
	        Bot-Team mit der Stärke `strength` (Standard: Team-Stärke des Spielers), nach dem Team des
	        Spielers als Vorlage.

	Remotes (System "Matchmaking", über Shared.Net):
	    RemoteFunction Join (mode?)  -> { ok, code?, message?, mode?, since? }
	    RemoteFunction Leave ()      -> { ok, code?, message? }
	    RemoteFunction GetStatus ()  -> { ok, searching, mode?, since?, modes }
	    RemoteEvent    Status        Server -> Client: { searching, mode?, since?, code?, message?, battleId? }
	Zusätzlich (Kompatibilität): Battle.QueueState bekommt dieselben Zustände für das 1v1, und die alten
	Remotes Battle.JoinQueue / LeaveQueue leiten in BattleService hierher um.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local function requireChild(parent: Instance, name: string): any
	return (require :: any)(parent:WaitForChild(name))
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ServerRoot = ServerScriptService:WaitForChild("Server")

local Net = requireChild(Shared, "Net")
local Config = requireChild(Shared, "Config")
local BattleShared = requireChild(Shared, "Battle")
local Data = requireChild(ServerRoot, "Data")

local Strength = requireChild(script, "Strength")
local BotTeam = requireChild(script, "BotTeam")

local MatchConfig = Config.Matchmaking
local BattleEvents = BattleShared.Events

local SYSTEM = "Matchmaking"

local MatchmakingService = {}

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------

type Entry = {
	player: Player,
	--- Modus-Name im Matchmaking ("Ranked").
	mode: string,
	--- Schlüssel in Config.Battle.modes ("Ranked1v1").
	battleMode: string,
	--- os.clock() beim Beitritt (Wartezeit, Suchfenster).
	sinceClock: number,
	--- Server-Zeit beim Beitritt (für die Anzeige auf dem Client).
	since: number,
	--- Team-Stärke, jede Runde neu (Team kann sich ändern). NIE an den Client.
	strength: number,
	--- true, während startBattle für diesen Eintrag läuft.
	starting: boolean,
	--- Fehler-Runde C: fairer erster Kampf (TutorialService.getFirstBattleSettings), sonst nil.
	--- { botWaitSeconds, strengthFactor, skill, preferBot }. Jede Runde neu (Überspringen wirkt sofort).
	firstBattle: { [string]: any }?,
}

--- Suchende in Beitrittsreihenfolge und Spieler -> Eintrag.
local queue: { Entry } = {}
local entryByPlayer: { [Player]: Entry } = {}

--- Nach Aufgeben/Verlassen: bis zu diesem os.clock()-Wert keine neue Suche.
local cooldownUntil: { [Player]: number } = {}

--- Paar-Schlüssel ("kleinere UserId:grössere UserId") -> os.clock()-Wert, bis zu dem dieses Paar
--- nicht wieder gelost wird (letzter gemeinsamer Kampf endete durch Aufgeben/Verlassen).
local blockedPairs: { [string]: number } = {}
--- battleId -> Paar-Schlüssel der Kämpfe, die diese Suche gestartet hat.
local pairByBattle: { [number]: string } = {}

local statusRemote: RemoteEvent? = nil
local legacyQueueState: RemoteEvent? = nil
local initialized = false
local started = false
local closing = false

---------------------------------------------------------------------------
-- Kleine Helfer
---------------------------------------------------------------------------

local function text(code: string, ...: any): string
	return MatchConfig.getMessage(code, ...)
end

local function success(extra: { [string]: any }?): { [string]: any }
	local result: { [string]: any } = extra or {}
	result.ok = true
	return result
end

local function failure(code: string, ...: any): { [string]: any }
	return { ok = false, code = code, message = text(code, ...) }
end

local function isPlayer(value: any): boolean
	return typeof(value) == "Instance" and (value :: Instance):IsA("Player")
end

local function isPresent(player: Player): boolean
	return player.Parent == Players
end

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

--- Anderen Dienst verzögert laden (nie oben in der Datei: Kreis-Abhängigkeiten).
local function getService(serviceName: string): any
	local module = script.Parent:FindFirstChild(serviceName)
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, service = pcall(require :: any, module)
	if ok and type(service) == "table" then
		return service
	end
	return nil
end

--- Ruft eine Funktion eines anderen Dienstes auf. Fehlt etwas oder wirft sie: Rückgabe `default`.
local function callService(serviceName: string, functionName: string, default: any, ...: any): any
	local service = getService(serviceName)
	if service == nil then
		return default
	end
	local fn = service[functionName]
	if type(fn) ~= "function" then
		return default
	end
	local ok, result = pcall(fn, ...)
	if not ok then
		warn(`[Matchmaking] {serviceName}.{functionName} fehlgeschlagen: {tostring(result)}`)
		return default
	end
	return result
end

local function isInBattle(player: Player): boolean
	return callService("BattleService", "isInBattle", false, player) == true
end

--- true bei offenem Handelsfenster oder während ein Handel ausgeführt wird.
local function isTrading(player: Player): boolean
	if callService("TradeService", "isTrading", false, player) == true then
		return true
	end
	local ok, busy = pcall(Data.isTradeBusy, player)
	return ok and busy == true
end

--- Team-Prüfung von BattleService (3 Dinos, im Besitz, keine Doppelten, nicht im Handel).
--- Rückgabe: (ok, Fehlercode?, deutscher Text?).
local function checkTeam(player: Player): (boolean, string?, string?)
	local battle = getService("BattleService")
	if battle == nil or type(battle.checkTeam) ~= "function" then
		return false, "unavailable", text("unavailable")
	end
	local ok, teamOk, code, message = pcall(battle.checkTeam, player)
	if not ok then
		warn(`[Matchmaking] BattleService.checkTeam fehlgeschlagen: {tostring(teamOk)}`)
		return false, "internalError", text("internalError")
	end
	if teamOk ~= true then
		return false, code or "startFailed", message or text("startFailed")
	end
	return true, nil, nil
end

--- startBattle mit Fehlerschutz. Rückgabe wie BattleService.startBattle.
local function startBattle(spec: any): (number?, string?, string?, Player?)
	local battle = getService("BattleService")
	if battle == nil or type(battle.startBattle) ~= "function" then
		return nil, "unavailable", text("unavailable"), nil
	end
	local ok, battleId, code, message, culprit = pcall(battle.startBattle, spec)
	if not ok then
		warn(`[Matchmaking] BattleService.startBattle fehlgeschlagen: {tostring(battleId)}`)
		return nil, "internalError", text("internalError"), nil
	end
	return battleId, code, message, culprit
end

--[[
	Fehler-Runde C: Werte für einen fairen ersten Kampf (Config.Tutorial.firstBattle) oder nil.
	Nur für den ersten Kampf eines Spielers im Tutorial: TutorialService liefert sie nur beim Schritt "Battle"
	und solange der Spieler noch keinen Kampf beendet hat. Fehlt der Dienst: nil (normale Suche).
]]
local function firstBattleSettings(player: Player): { [string]: any }?
	local settings = callService("TutorialService", "getFirstBattleSettings", nil, player)
	if type(settings) ~= "table" or settings.enabled == false then
		return nil
	end
	return settings
end

--- Erster Kampf im Tutorial mit "preferBot": kein echter Gegner, nur der Bot (falls Bots an sind).
local function wantsBotOnly(entry: Entry): boolean
	local settings = entry.firstBattle
	return settings ~= nil and settings.preferBot == true and MatchConfig.bot.enabled == true
end

--- Wartezeit bis zum Bot: im ersten Kampf Config.Tutorial.firstBattle.botWaitSeconds, sonst bot.waitSeconds.
local function botWaitSecondsFor(entry: Entry): number
	local settings = entry.firstBattle
	local custom = if settings ~= nil then tonumber(settings.botWaitSeconds) else nil
	if custom ~= nil and custom >= 0 then
		return custom
	end
	return MatchConfig.bot.waitSeconds
end

local function pairKey(a: Player, b: Player): string
	local first, second = a.UserId, b.UserId
	if first > second then
		first, second = second, first
	end
	return `{first}:{second}`
end

local function isPairBlocked(a: Player, b: Player, nowClock: number): boolean
	local untilClock = blockedPairs[pairKey(a, b)]
	return untilClock ~= nil and untilClock > nowClock
end

local function cooldownRemaining(player: Player): number
	local untilClock = cooldownUntil[player]
	if untilClock == nil then
		return 0
	end
	local remaining = untilClock - os.clock()
	if remaining <= 0 then
		cooldownUntil[player] = nil
		return 0
	end
	return remaining
end

---------------------------------------------------------------------------
-- Stärkewert (NUR Server)
---------------------------------------------------------------------------

local function teamDinosOf(player: Player): { any }
	local ok, profile = pcall(Data.getProfile, player)
	if not ok then
		return {}
	end
	return Strength.teamDinos(profile)
end

local function strengthOf(player: Player): number
	return Strength.ofTeam(teamDinosOf(player))
end

---------------------------------------------------------------------------
-- Zustand an den Client (OHNE Stärkewert)
---------------------------------------------------------------------------

local function sendStatus(player: Player, entry: Entry?, code: string?, message: string?, battleId: number?)
	if not isPresent(player) then
		return
	end
	local status = {
		searching = entry ~= nil,
		mode = if entry ~= nil then entry.mode else nil,
		since = if entry ~= nil then entry.since else nil,
		code = code,
		message = message,
		battleId = battleId,
	}
	local remote = statusRemote
	if remote ~= nil then
		remote:FireClient(player, status)
	end
	-- Kompatibilität mit den Kampf-Remotes (Shared.Battle.Events: QueueState) für das 1v1.
	local legacy = legacyQueueState
	if legacy ~= nil and (entry == nil or entry.mode == "Ranked") then
		legacy:FireClient(player, {
			searching = status.searching,
			since = status.since,
			code = code,
			message = message,
		})
	end
end

--- Nimmt den Spieler aus der Suche (ohne Nachricht). Rückgabe: der Eintrag oder nil.
local function removeEntry(player: Player): Entry?
	local entry = entryByPlayer[player]
	if entry == nil then
		return nil
	end
	entryByPlayer[player] = nil
	local index = table.find(queue, entry)
	if index ~= nil then
		table.remove(queue, index)
	end
	return entry
end

--- Spieler fliegt aus der Suche und erfährt den Grund.
local function drop(player: Player, code: string?, message: string?)
	if removeEntry(player) ~= nil then
		local finalCode = code or "startFailed"
		sendStatus(player, nil, finalCode, message or text(finalCode))
	end
end

--- Kampf gefunden: aus der Suche nehmen und "Gegner gefunden" melden (falls noch drin).
local function finishEntry(player: Player, battleId: number)
	if removeEntry(player) ~= nil then
		sendStatus(player, nil, "matchFound", text("matchFound"), battleId)
	end
end

---------------------------------------------------------------------------
-- Modi
---------------------------------------------------------------------------

--- Modus-Name ("Ranked") und Kampf-Modus ("Ranked1v1") oder (nil, nil, Fehlercode).
local function resolveMode(mode: any): (string?, string?, string?)
	if mode == nil then
		mode = "Ranked"
	end
	if type(mode) ~= "string" or #mode > 40 then
		return nil, nil, "invalidArgument"
	end
	local queueConfig = MatchConfig.queue
	local name: string = queueConfig.aliases[mode] or mode
	local battleMode = queueConfig.modes[name]
	if battleMode ~= nil and Config.Battle.resolveMode(battleMode) ~= nil then
		return name, Config.Battle.resolveMode(battleMode), nil
	end
	local battleKey = Config.Battle.resolveMode(mode)
	if battleKey == "Friendly" then
		return nil, nil, "friendlyViaInvite"
	elseif battleKey == "BossRaid" then
		return nil, nil, "raidViaLobby"
	end
	return nil, nil, "modeUnknown"
end

--- Liste der Modi mit Gegnersuche (für GetStatus).
local function queueModes(): { string }
	local list: { string } = {}
	for name in MatchConfig.queue.modes do
		table.insert(list, name)
	end
	table.sort(list)
	return list
end

---------------------------------------------------------------------------
-- Vertrag
---------------------------------------------------------------------------

--- true, solange der Spieler einen Gegner sucht. Wartet nie.
function MatchmakingService.isSearching(player: Player): boolean
	if typeof(player) ~= "Instance" then
		return false
	end
	return entryByPlayer[player :: Player] ~= nil
end

--- Versteckte Team-Stärke des aktuellen Teams. NUR für Server-Code, NIE an den Client.
function MatchmakingService.getStrength(player: Player): number
	if not isPlayer(player) then
		return 0
	end
	return strengthOf(player)
end

--- Team-Stärke einer Dino-Liste ({ dinoId, level, variant?, fossilized? }). NUR Server.
function MatchmakingService.getTeamStrength(dinos: { any }): number
	if type(dinos) ~= "table" then
		return 0
	end
	return Strength.ofTeam(dinos)
end

--- Bot-Team nach dem Team des Spielers mit der Stärke `strength` (Standard: die des Spielers).
function MatchmakingService.buildBotTeam(player: Player, strength: number?): { any }?
	if not isPlayer(player) then
		return nil
	end
	local reference = teamDinosOf(player)
	local target = if type(strength) == "number" then strength else Strength.ofTeam(reference)
	return BotTeam.build(reference, target, Random.new())
end

--[[
	Suche beginnen. Prüft: Modus, Spielstand, nicht im Kampf, nicht schon in der Suche, keine
	Sperre nach Aufgeben, kein Handel, gültiges Team (BattleService.checkTeam).
]]
function MatchmakingService.join(player: Player, mode: any?): { [string]: any }
	if not isPlayer(player) or not isPresent(player) then
		return failure("invalidArgument")
	end
	if closing or not started then
		return failure("unavailable")
	end
	local modeName, battleMode, modeError = resolveMode(mode)
	if modeName == nil or battleMode == nil then
		return failure(modeError or "modeUnknown")
	end
	if not Data.isLoaded(player) then
		return failure("notLoaded")
	end
	if isInBattle(player) then
		return failure("alreadyInBattle")
	end
	if entryByPlayer[player] ~= nil then
		return failure("alreadyQueued")
	end
	local remaining = cooldownRemaining(player)
	if remaining > 0 then
		return failure("queueCooldown", math.ceil(remaining))
	end
	if isTrading(player) then
		return failure("inTrade")
	end
	local teamOk, code, message = checkTeam(player)
	if not teamOk then
		return { ok = false, code = code, message = message }
	end

	local entry: Entry = {
		player = player,
		mode = modeName,
		battleMode = battleMode,
		sinceClock = os.clock(),
		since = serverNow(),
		strength = strengthOf(player),
		starting = false,
		firstBattle = firstBattleSettings(player),
	}
	entryByPlayer[player] = entry
	table.insert(queue, entry)
	sendStatus(player, entry, nil, nil)
	return success({ mode = modeName, since = entry.since, message = text("queueJoined") })
end

--- Suche abbrechen.
function MatchmakingService.leave(player: Player): { [string]: any }
	if not isPlayer(player) then
		return failure("invalidArgument")
	end
	local entry = entryByPlayer[player]
	if entry == nil then
		return failure("notQueued")
	end
	if entry.starting then
		-- startBattle läuft gerade für diesen Spieler (wartet nie, kommt also praktisch nicht vor).
		return failure("unknown")
	end
	removeEntry(player)
	sendStatus(player, nil, "queueLeft", text("queueLeft"))
	return success({ message = text("queueLeft") })
end

---------------------------------------------------------------------------
-- Takt: prüfen, Gegner suchen, Bots
---------------------------------------------------------------------------

--- Jeder Suchende: noch da, nicht im Kampf, kein Handel, Team gültig. Stärke neu rechnen.
local function refreshEntries()
	local dropWhenTrading: boolean = MatchConfig.queue.dropWhenTrading
	for _, entry in table.clone(queue) do
		local player = entry.player
		if entryByPlayer[player] ~= entry then
			continue
		end
		if not isPresent(player) or not Data.isLoaded(player) then
			removeEntry(player)
			continue
		end
		if isInBattle(player) then
			-- Kampf ist auf anderem Weg gestartet (Raid, Freundeskampf).
			removeEntry(player)
			sendStatus(player, nil, "battleStarted", text("battleStarted"))
			continue
		end
		if dropWhenTrading and isTrading(player) then
			drop(player, "tradeStarted", text("tradeStarted"))
			continue
		end
		local teamOk, code, message = checkTeam(player)
		if not teamOk then
			drop(player, code, message)
			continue
		end
		entry.strength = strengthOf(player)
		-- Fehler-Runde C: Tutorial übersprungen oder Kampf schon erlebt: ab jetzt normale Suche.
		entry.firstBattle = firstBattleSettings(player)
	end
end

--- Zwei Spieler gegeneinander. Scheitert der Start, fliegt nur der Verursacher aus der Suche.
local function startPlayerMatch(a: Entry, b: Entry)
	a.starting = true
	b.starting = true
	local battleId, code, message, culprit = startBattle({
		mode = a.battleMode,
		sides = { { a.player }, { b.player } },
	})
	a.starting = false
	b.starting = false
	if battleId ~= nil then
		pairByBattle[battleId] = pairKey(a.player, b.player)
		-- Normalerweise hat der BattleStarted-Empfänger beide schon herausgenommen.
		-- STUDIO-TEST: Status "matchFound" kommt genau einmal pro Spieler (Signal läuft per task.spawn sofort).
		finishEntry(a.player, battleId)
		finishEntry(b.player, battleId)
		return
	end
	if culprit == b.player then
		drop(b.player, code, message)
	elseif culprit == a.player then
		drop(a.player, code, message)
	else
		-- Kein einzelner Verursacher (Fehler im Kampfdienst): beide heraus, sonst hängt die Suche.
		drop(a.player, code, message)
		drop(b.player, code, message)
	end
end

--[[
	Gegner suchen: die am längsten Wartenden zuerst. Passend ist ein Gegner im selben Modus, dessen
	Stärke-Unterschied im Fenster liegt (das grössere der beiden Fenster). Vom Passenden der mit dem
	kleinsten Unterschied.
]]
local function matchPlayers(nowClock: number)
	if #queue < 2 then
		return
	end
	local snapshot = table.clone(queue)
	table.sort(snapshot, function(x: Entry, y: Entry): boolean
		return x.sinceClock < y.sinceClock
	end)
	for _, a in snapshot do
		-- Fehler-Runde C: erster Kampf im Tutorial (preferBot) bekommt keinen echten Gegner.
		if entryByPlayer[a.player] ~= a or wantsBotOnly(a) then
			continue
		end
		local windowA = MatchConfig.getSearchWindow(nowClock - a.sinceClock)
		local best: Entry? = nil
		local bestDifference = math.huge
		for _, b in snapshot do
			if b == a or entryByPlayer[b.player] ~= b or b.mode ~= a.mode or wantsBotOnly(b) then
				continue
			end
			if isPairBlocked(a.player, b.player, nowClock) then
				continue
			end
			local window = math.max(windowA, MatchConfig.getSearchWindow(nowClock - b.sinceClock))
			local difference = Strength.difference(a.strength, b.strength)
			if difference <= window and difference < bestDifference then
				best = b
				bestDifference = difference
			end
		end
		if best ~= nil then
			startPlayerMatch(a, best)
		end
	end
end

--- Zufälliger Bot-Name, der keinem Spieler auf dem Server gleicht.
local function pickBotName(rng: Random): string?
	local names = Config.Battle.botNames
	if type(names) ~= "table" or #names == 0 then
		return nil
	end
	local taken: { [string]: boolean } = {}
	for _, other in Players:GetPlayers() do
		taken[string.lower(other.Name)] = true
		taken[string.lower(other.DisplayName)] = true
	end
	local free: { string } = {}
	for _, name in names do
		if not taken[string.lower(name)] then
			table.insert(free, name)
		end
	end
	if #free == 0 then
		return nil
	end
	return free[rng:NextInteger(1, #free)]
end

--[[
	Bot als Ersatz: Team mit (± Streuung) derselben Stärke wie das des Spielers.
	Fehler-Runde C, erster Kampf im Tutorial (entry.firstBattle): Stärke x strengthFactor (ohne Streuung) und
	festes Können `skill` aus Config.Tutorial.firstBattle.
]]
local function startBotMatch(entry: Entry)
	local botConfig = MatchConfig.bot
	local player = entry.player
	local rng = Random.new()
	local reference = teamDinosOf(player)
	local skillMin: number = botConfig.skillMin
	local skillMax: number = math.max(botConfig.skillMax, skillMin)
	local firstBattle = entry.firstBattle
	local factor: number
	local skill: number
	if firstBattle ~= nil then
		factor = math.max(tonumber(firstBattle.strengthFactor) or 1, 0)
		skill = math.clamp(tonumber(firstBattle.skill) or skillMin, 0, 1)
	else
		factor = 1 + (rng:NextNumber() * 2 - 1) * botConfig.strengthVariance
		skill = skillMin + rng:NextNumber() * (skillMax - skillMin)
	end
	-- STUDIO-TEST: Bot-Team-Stärke im Log mit getStrength(player) vergleichen (Ziel ±strengthVariance,
	-- im ersten Kampf x0.85). Ein Team aus Level-1-Dinos lässt sich evtl. nicht schwächer bauen (BotTeam).
	local team = BotTeam.build(reference, Strength.ofTeam(reference) * factor, rng)
	if team == nil then
		warn(`[Matchmaking] Bot-Team für {player.Name} nicht möglich; BattleService baut ein Ersatz-Team.`)
	end
	local description: { [string]: any } = {
		bot = true,
		name = pickBotName(rng),
		skill = skill,
		team = team, -- nil: BattleService baut das Team nach dem Gegner (Ersatz)
	}

	entry.starting = true
	local battleId, code, message = startBattle({
		mode = entry.battleMode,
		sides = { { player }, { description } },
	})
	entry.starting = false
	if battleId ~= nil then
		finishEntry(player, battleId)
	else
		drop(player, code, message)
	end
end

--- Wer bot.waitSeconds lang keinen Gegner gefunden hat, bekommt einen Bot (erster Kampf im Tutorial:
--- schon nach Config.Tutorial.firstBattle.botWaitSeconds, Fehler-Runde C).
local function matchBots(nowClock: number)
	local botConfig = MatchConfig.bot
	if not botConfig.enabled then
		return
	end
	for _, entry in table.clone(queue) do
		if entryByPlayer[entry.player] == entry and nowClock - entry.sinceClock >= botWaitSecondsFor(entry) then
			startBotMatch(entry)
		end
	end
end

local function cleanup(nowClock: number)
	for key, untilClock in blockedPairs do
		if untilClock <= nowClock then
			blockedPairs[key] = nil
		end
	end
	for player, untilClock in cooldownUntil do
		if untilClock <= nowClock or not isPresent(player) then
			cooldownUntil[player] = nil
		end
	end
end

local function tick()
	if closing then
		return
	end
	refreshEntries()
	matchPlayers(os.clock())
	matchBots(os.clock())
	cleanup(os.clock())
end

---------------------------------------------------------------------------
-- Ereignisse von BattleService und Spielern
---------------------------------------------------------------------------

--- Ein Kampf beginnt (auch Raid oder Freundeskampf): Teilnehmer verlassen die Suche.
local function onBattleStarted(_battleId: number, info: any)
	if type(info) ~= "table" or type(info.players) ~= "table" then
		return
	end
	for _, player in info.players do
		if isPlayer(player) then
			local entry = entryByPlayer[player]
			if entry ~= nil then
				removeEntry(player)
				local code = if entry.starting then "matchFound" else "battleStarted"
				sendStatus(player, nil, code, text(code), info.battleId)
			end
		end
	end
end

--- Ein Kampf ist vorbei: Sperre nach Aufgeben/Verlassen, Paar-Sperre gegen abgesprochene Siege.
local function onBattleEnded(battleId: number, result: any)
	local key = pairByBattle[battleId]
	pairByBattle[battleId] = nil
	if type(result) ~= "table" then
		return
	end
	local forfeitReason: string = BattleEvents.EndReason.Forfeit
	local rematchSeconds: number = MatchConfig.search.rematchCooldownSeconds
	-- Fehler-Runde 07.12.2026: "Kein Tippen" zählt wie Aufgabe (Config.Battle.afk), auch für die Paar-Sperre.
	local anyAfk = false
	if type(result.participants) == "table" then
		for _, participant in result.participants do
			if type(participant) == "table" and participant.afk == true then
				anyAfk = true
			end
		end
	end
	if key ~= nil and (result.reason == forfeitReason or anyAfk) and rematchSeconds > 0 then
		blockedPairs[key] = os.clock() + rematchSeconds
	end
	if type(result.participants) == "table" then
		local requeueSeconds: number = Config.Battle.forfeit.requeueCooldownSeconds
		for _, participant in result.participants do
			if type(participant) ~= "table" or participant.forfeited ~= true then
				continue
			end
			local player = participant.player
			if isPlayer(player) and isPresent(player) and requeueSeconds > 0 then
				cooldownUntil[player] = os.clock() + requeueSeconds
			end
		end
	end
end

local function onPlayerGone(player: Player)
	removeEntry(player)
	cooldownUntil[player] = nil
end

---------------------------------------------------------------------------
-- Remotes
---------------------------------------------------------------------------

local function onGetStatus(player: Player): { [string]: any }
	local entry = entryByPlayer[player]
	return success({
		searching = entry ~= nil,
		mode = if entry ~= nil then entry.mode else nil,
		since = if entry ~= nil then entry.since else nil,
		modes = queueModes(),
	})
end

local function bindFunction(name: string, limitKey: string, handler: (player: Player, ...any) -> any)
	local remote = Net.func(SYSTEM, name)
	remote.OnServerInvoke = function(player: Player, ...: any): any
		local perSecond: number = MatchConfig.queue.rateLimits[limitKey] or 1
		if not Net.rateLimit(player, "Matchmaking." .. name, perSecond) then
			return failure("rateLimited")
		end
		local ok, result = pcall(handler, player, ...)
		if not ok then
			warn(`[Matchmaking] Fehler in {name} (Spieler {player.Name}): {tostring(result)}`)
			return failure("internalError")
		end
		if type(result) ~= "table" then
			return failure("internalError")
		end
		return result
	end
end

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------

function MatchmakingService:Init()
	if initialized then
		return
	end
	-- Remotes früh anlegen, damit der Client nicht auf sie warten muss.
	statusRemote = Net.event(SYSTEM, "Status")
	Net.func(SYSTEM, "Join")
	Net.func(SYSTEM, "Leave")
	Net.func(SYSTEM, "GetStatus")
	legacyQueueState = Net.event(BattleEvents.System, BattleEvents.Remote.QueueState)
	game:BindToClose(function()
		closing = true
	end)
	initialized = true
end

function MatchmakingService:Start()
	if started then
		return
	end
	if not initialized then
		MatchmakingService:Init()
	end
	started = true

	bindFunction("Join", "join", function(player: Player, mode: any): any
		return MatchmakingService.join(player, mode)
	end)
	bindFunction("Leave", "leave", function(player: Player): any
		return MatchmakingService.leave(player)
	end)
	bindFunction("GetStatus", "status", onGetStatus)

	local battle = getService("BattleService")
	if battle ~= nil and battle.BattleStarted ~= nil and battle.BattleEnded ~= nil then
		battle.BattleStarted:Connect(onBattleStarted)
		battle.BattleEnded:Connect(onBattleEnded)
	else
		warn("[Matchmaking] BattleService fehlt: keine Gegnersuche möglich.")
	end

	Players.PlayerRemoving:Connect(onPlayerGone)
	Data.ProfileReleasing:Connect(function(player: Player)
		onPlayerGone(player)
	end)

	task.spawn(function()
		while true do
			task.wait(MatchConfig.search.tickSeconds)
			local ok, err = pcall(tick)
			if not ok then
				warn(`[Matchmaking] Fehler im Takt: {tostring(err)}`)
			end
		end
	end)
end

return MatchmakingService
