--!strict
--[[
	BattleService – Kampfdienst (Agent 16). Einstiegspunkt: Main.server.luau ruft :Init() und :Start().

	Dieses Modul verbindet die Kampf-Simulation (Engine.luau) mit Spielern, Remotes und Spielstand:
	- prüft das Team und legt Kämpfe an (startBattle),
	- lässt alle laufenden Kämpfe im Takt Config.Battle.tickSeconds rechnen,
	- nimmt Eingaben an (Kreis-Tipp, Block, Super, Aufgeben) und lässt die Engine entscheiden,
	- verteilt die Ereignisse an die Clients (höchstens eine Nachricht pro Takt und Spieler),
	- vergibt am Ende die Belohnungen über die vorhandenen Dienste,
	- führt die Freundeskampf-Einladung und den Raid-Warteraum. Die 1v1-Suche führt MatchmakingService;
	  die Remotes JoinQueue/LeaveQueue leiten dorthin um (die frühere Test-Warteschlange ist seit der
	  Fehler-Runde C entfernt, docs/ABGLEICH.md V4).

	Der SERVER entscheidet alles (Treffer-Bewertung, Schaden, Ergebnis, Belohnung). Der Client schickt
	nur Eingaben mit Zeitstempel; jede Eingabe wird geprüft (Combo.effectiveTime, Engine.tap/block).

	VERTRAG FÜR ANDERE DIENSTE (mit Punkt aufrufen, keine dieser Funktionen wartet)
	    BattleService.isInBattle(player): boolean
	        true vom Anlegen des Kampfes (auch während des Countdowns) bis zum Ende, zum Aufgeben
	        oder zum Verlassen. Gleichzeitig trägt der Spieler das Attribut "InBattle" (true/false).
	    BattleService.startBattle(spec): (battleId?, code?, message?, culprit?)
	        spec = { mode = "Ranked" | "Friend" | "Raid" (oder ein Schlüssel aus Config.Battle.modes),
	                 sides = { { Player | Bot-Beschreibung, … }, { … } },
	                 bossId = string? (nur Raid; ohne Angabe ein zufälliger Boss) }
	        Bot-Beschreibung = { bot = true, name = string?, skill = 0..1?, fair = Faktor? (Werte wie das Spieler-Team × fair),
	                             team = { { dinoId, level, variant?, fossilized? }, … }? }
	        Ohne `team` bekommt der Bot ein Team wie das des Gegners (Platzhalter für Agent 24).
	        Raid: sides = { { Spieler, … } }, den Boss stellt der Dienst.
	        Erfolg: battleId (Zahl). Fehler: nil, Fehlercode, deutscher Text, Spieler, an dem es lag.
	    BattleService.checkTeam(player): (ok, code?, message?)
	        Dieselbe Team-Prüfung wie beim Kampfstart, ohne etwas zu ändern.
	    BattleService.BattleEnded (Signal): (battleId, result)
	        result = { battleId, mode, reason, winnerSide (0 = keiner), duration, rewards (boolean),
	                   winners = { Player }, losers = { Player },
	                   participants = { { player, userId, side, won, forfeited }, … } }
	    BattleService.BattleStarted (Signal): (battleId, { battleId, mode, players = { Player } })

	KAMPFSTART (startBattle), in dieser Reihenfolge und ohne Warten:
	  1. Jeder Spieler ist da, nicht schon im Kampf, Spielstand geladen, kein Handel in Ausführung.
	  2. Team: genau Config.Battle.teamSize Dinos in den Team-Plätzen, alle im Besitz, keiner doppelt,
	     keiner in einem Handel (tradeId). Sonst kein Kampf, der Spieler bekommt den Grund als Text.
	  3. TradeService.cancelTrade(player) für jeden Spieler, danach alles nochmals prüfen.
	  4. Kampf anlegen, Attribut "InBattle" = true, Nachricht "Started" an die Spieler.

	Remotes: Namen in Shared.Battle.Events (Events.Remote, Events.RemoteFunction), Parameter dort im
	Kopfkommentar. Alle Werte und Texte: Shared.Config.Battle.

	TRAINER-KAMPF (Eier statt Packs 09.12.2026, docs/systeme/Trainer.md):
	  Remote Battle.StartTrainer (RemoteEvent, hier angelegt, nicht in Shared.Battle.Events):
	      (age: string, step: number, uids: { string }?)  uids optional = Team vorher setzen wie SetTeam;
	      ohne uids gilt das gespeicherte Team (wie bei der 1v1-Suche).
	  Prüft: Zeitalter bekannt und offen, step == Eggs.nextFight(profile.ageProgress, age), nicht im Kampf, kein
	  Handel, keine Ziehung (DrawService.isDrawing), Team gültig. Startet Modus "Trainer" gegen den Bot aus
	  Config/Trainers.luau (festes Team, skill). Fehler kommen als Notice { code, message } (Codes trainer*).
	  Sieg: AgeService.recordFightWin, dann die Trainer-Belohnung (reward.coins/fossils), zusätzlich zur
	  normalen Bot-Sieg-Belohnung (Glück, Serie, XP, Tageslimit "bot"). Ended.rewards.trainer = { age, step, id,
	  kind, name, recorded, coins, fossils }, Ended.trainerId, Started.trainer = { age, step, id, kind, name }.
	  Niederlage: kein Fortschritt.
	  Kampf-Ort wie bisher. Nur wenn Map.arena.useForBattles = true: Arena-Haken der Karte
	  (MapService/Regions/Arena setFightActive/setArenaType) für das Zeitalter des Trainers.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local function requireChild(parent: Instance, name: string): any
	return (require :: any)(parent:WaitForChild(name))
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ServerRoot = ServerScriptService:WaitForChild("Server")

--[[
	Server fährt herunter: laufende Kämpfe werden OHNE Wertung abgebrochen.
	Diese Bindung steht absichtlich VOR dem Laden des Spielstand-Dienstes. Der gibt beim
	Herunterfahren alle Spielstände frei (Data.ProfileReleasing); das sähe sonst aus, als hätte ein
	Spieler den Kampf verlassen, und der Gegner bekäme einen Sieg. Annahme: Roblox ruft die mit
	BindToClose gebundenen Funktionen in der Reihenfolge des Bindens auf. Stimmt das nicht, zählt
	ein Kampf beim Herunterfahren im schlimmsten Fall wie ein verlassener Kampf.
]]
local closing = false
local closeHandler: (() -> ())? = nil
game:BindToClose(function()
	closing = true
	local handler = closeHandler
	if handler ~= nil then
		handler()
	end
end)

local Net = requireChild(Shared, "Net")
local Config = requireChild(Shared, "Config")
-- Fehler-Runde C: Zähler der belohnten Siege für die Bestenliste (nicht in Config/init.luau, direkt laden).
local LeaderboardsConfig = require(Shared:WaitForChild("Config"):WaitForChild("Leaderboards") :: ModuleScript) :: any
-- Welle D 08.12.2026: Rebirth-Traits (Kampfwerte, Fenster, Heilung, Fossilien/XP), direkt laden.
local Traits = require(Shared:WaitForChild("Config"):WaitForChild("Traits") :: ModuleScript) :: any
local GameData = requireChild(Shared, "Data")
local BattleShared = requireChild(Shared, "Battle")
local Data = requireChild(ServerRoot, "Data")

local Engine = requireChild(script, "Engine")
local Fighters = requireChild(script, "Fighters")
local Combo = requireChild(script, "Combo")
local Bot = requireChild(script, "Bot")
local Signal = requireChild(script, "Signal")

local BattleConfig = Config.Battle
local Balance = GameData.Balance
local Rules = BattleShared.Rules
local Events = BattleShared.Events

local SYSTEM: string = Events.System
local R = Events.Remote
local RF = Events.RemoteFunction
local EndReason = Events.EndReason

--- Spieler-Attribut, das u. a. der Begleiter-Controller liest.
local ATTR_IN_BATTLE = "InBattle"
--- Schlüssel der Einstellung im Spielstand (Data.setSetting / getSetting).
local SETTING_VICTORY_ANIMATION = "victoryAnimation"

local MODE_RANKED = "Ranked1v1"
local MODE_FRIENDLY = "Friendly"
local MODE_RAID = "BossRaid"
local RaidRewards: any
-- Eier statt Packs 09.12.2026: Trainer- und Boss-Kämpfe der Zeitalter (Config/Trainers.luau)
local MODE_TRAINER = "Trainer"
local REMOTE_START_TRAINER = "StartTrainer"

-- Nicht in Config/init.luau eingetragen (Ordnerregel): direkt laden.
local Eggs = require(Shared:WaitForChild("Config"):WaitForChild("Eggs") :: ModuleScript) :: any
local Trainers = require(Shared:WaitForChild("Config"):WaitForChild("Trainers") :: ModuleScript) :: any
local Dragons = require(Shared:WaitForChild("Config"):WaitForChild("Dragons") :: ModuleScript) :: any
-- 13.12.2026: Kampf-Training im ersten Kampf (Config.Tutorial.battleCoach)
local TutorialConfig = require(Shared:WaitForChild("Config"):WaitForChild("Tutorial") :: ModuleScript) :: any

local BattleService = {}

--- Fire(battleId, result) nach jedem beendeten Kampf (auch bei Abbruch). Für Bestenlisten.
BattleService.BattleEnded = Signal.new()
--- Fire(battleId, info) direkt nach dem Anlegen eines Kampfes.
BattleService.BattleStarted = Signal.new()

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------

--- Laufende Kämpfe: battleId -> Kampf-Sitzung.
local sessions: { [number]: any } = {}
--- Spieler -> Kampf-Sitzung. Grundlage von isInBattle.
local sessionByPlayer: { [Player]: any } = {}
local nextBattleId = 0

-- Fehler-Runde C (V4): Test-Warteschlange (queue, queuedByPlayer, requeueBlockedUntil) entfernt. Suche und
-- Sperre nach dem Aufgeben führt MatchmakingService (Config.Battle.forfeit.requeueCooldownSeconds).

--- Offene Freundeskampf-Einladungen: Einladender -> Einladung.
local invites: { [Player]: any } = {}
-- Agent 35: Schutz gegen Einladungs-Spam. Einladender -> UserId des Ziels -> os.clock()-Wert, bis zu
-- dem derselbe Spieler dasselbe Ziel nicht erneut einladen darf. Gesetzt, wenn eine Einladung ohne
-- Kampf endet (abgelehnt, zurückgezogen, abgelaufen). Vorher liess sich mit Einladen und Zurückziehen
-- im Wechsel ein Fenster pro halbe Sekunde beim Ziel öffnen.
local inviteBlockedUntil: { [Player]: { [number]: number } } = {}
-- Sperrzeit: Config.Battle.friendInvite.repeatBlockSeconds (bis 07.12.2026 Konstante hier, 30 s).

--- Raid-Warteraum (einer pro Server).
local raidLobby: { players: { Player }, startsClock: number?, startsAt: number? } = {
	players = {},
	startsClock = nil,
	startsAt = nil,
}

--- Makro-Schutz: UserId -> os.clock()-Wert, bis zu dem Bewertungen begrenzt sind.
local flaggedUntil: { [number]: number } = {}

local remotes: { [string]: RemoteEvent } = {}
local initialized = false
local started = false

---------------------------------------------------------------------------
-- Kleine Helfer
---------------------------------------------------------------------------

local function text(code: string, ...: any): string
	return BattleConfig.getMessage(code, ...)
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

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function send(name: string, player: Player, ...: any)
	local remote = remotes[name]
	if remote ~= nil and isPresent(player) then
		remote:FireClient(player, ...)
	end
end

local function notify(player: Player, code: string, message: string?)
	send(R.Notice, player, { code = code, message = message or text(code) })
end

--- Laufzeit des Spielers in Sekunden (0, wenn unbekannt).
local function getPing(player: Player): number
	local ok, ping = pcall(function(): number
		return player:GetNetworkPing()
	end)
	if ok and isFiniteNumber(ping) then
		return math.max(ping, 0)
	end
	return 0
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

--- Ruft eine Funktion eines anderen Dienstes auf. Fehlt der Dienst, die Funktion oder wirft sie:
--- Rückgabe `default` (der Kampf läuft trotzdem weiter).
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
		warn(`[Battle] {serviceName}.{functionName} fehlgeschlagen: {tostring(result)}`)
		return default
	end
	return result
end

local function setInBattle(player: Player, value: boolean)
	pcall(function()
		player:SetAttribute(ATTR_IN_BATTLE, value)
	end)
end

--- true, solange Data.executeTrade für den Spieler läuft oder ein Handel ungeklärt ist.
local function isTradeBusy(player: Player): boolean
	local ok, busy = pcall(Data.isTradeBusy, player)
	return ok and busy == true
end

local function isVictoryAnimation(id: any): boolean
	if type(id) ~= "string" then
		return false
	end
	for _, animation in BattleConfig.victoryAnimations do
		if animation.id == id then
			return true
		end
	end
	return false
end

--- Gewählte Siegesanimation eines Spielers (Bot oder ungültige Wahl: Standard).
local function victoryAnimationOf(player: Player?): string
	if player ~= nil then
		local ok, chosen = pcall(Data.getSetting, player, SETTING_VICTORY_ANIMATION)
		if ok and isVictoryAnimation(chosen) then
			return chosen
		end
	end
	return BattleConfig.defaultVictoryAnimationId
end

---------------------------------------------------------------------------
-- Team-Prüfung
---------------------------------------------------------------------------

-- Use equipped dinosaurs first. For a raid only, fill open slots from owned,
-- available dinosaurs without overwriting the trainer's saved team.
-- 22.12.2026 (Wunsch des Nutzers): only = "dino" | "dragon" (Event-Bosse): nur Dinos bzw. nur Drachen kämpfen mit.
local function raidTeam(profile: any, size: number, only: string?): { string }
	local team: { string } = {}
	local function add(uid: string)
		local dino = profile.dinos[uid]
		if dino and dino.tradeId == nil and not table.find(team, uid)
			and (only == nil or Dragons.isDragon(dino.dinoId) == (only == "dragon")) and Fighters.fromDino(dino) then
			table.insert(team, uid)
		end
	end
	for _, uid in profile.team or {} do
		add(uid)
		if #team == size then return team end
	end
	-- Only retain the strongest candidates for the vacant slots.
	local spare: { { uid: string, score: number } } = {}
	local vacancies = size - #team
	local exhibits = Data.exhibitSet(profile) -- 21.12.2026: Ausstellungsstücke im Park kämpfen nicht
	for uid, dino in profile.dinos do
		if dino.tradeId ~= nil or exhibits[uid] or table.find(team, uid) then continue end
		if only ~= nil and Dragons.isDragon(dino.dinoId) ~= (only == "dragon") then continue end
		local spec = Fighters.fromDino(dino)
		if not spec then continue end
		local stats = spec.stats
		local score = stats.attack * 2 + stats.hp + stats.defense
		local i = 1
		while spare[i] and (spare[i].score > score or (spare[i].score == score and spare[i].uid < uid)) do
			i += 1
		end
		if i <= vacancies then
			table.insert(spare, i, { uid = uid, score = score })
			if #spare > vacancies then table.remove(spare) end
		end
	end
	for _, candidate in spare do table.insert(team, candidate.uid) end
	return team
end

--[[
	Prüft das Kampf-Team eines Spielers (wartet nicht, ändert nichts):
	- Spielstand geladen,
	- genau Config.Battle.teamSize Dinos in den Team-Plätzen (kein Platz leer),
	- jeder Dino im Besitz, keiner doppelt, keiner in einem Handel (tradeId),
	- jeder Dino hat gültige Kampfwerte.
	Rückgabe: (uids, Kämpfer-Vorgaben) oder (nil, nil, Fehlercode, deutscher Text).
]]
local function checkTeam(player: Player, isRaid: boolean?, only: string?): ({ string }?, { any }?, string?, string?)
	local profile = Data.getProfile(player)
	if profile == nil then
		return nil, nil, "notLoaded", text("notLoaded")
	end
	local size: number = BattleConfig.teamSize
	local team = if isRaid then raidTeam(profile, size, only) else profile.team
	if isRaid then
		size = #team
		if size == 0 then return nil, nil, "notEnoughDinos", text("notEnoughDinos", 1) end
	end
	if type(team) ~= "table" or #team ~= size then
		if Data.getDinoCount(player) < size then
			return nil, nil, "notEnoughDinos", text("notEnoughDinos", size)
		end
		return nil, nil, "teamIncomplete", text("teamIncomplete", size)
	end

	local uids: { string } = {}
	local specs: { any } = {}
	for slot = 1, size do
		local uid = team[slot]
		if type(uid) ~= "string" then
			return nil, nil, "teamIncomplete", text("teamIncomplete", size)
		end
		if table.find(uids, uid) ~= nil then
			return nil, nil, "teamDuplicate", text("teamDuplicate")
		end
		local dino = profile.dinos[uid]
		if dino == nil then
			return nil, nil, "teamDinoMissing", text("teamDinoMissing")
		end
		if dino.tradeId ~= nil then
			return nil, nil, "teamDinoInTrade", text("teamDinoInTrade")
		end
		local spec = Fighters.fromDino(dino)
		-- 15.12.2026: Spieler-Dinos aus Jura/Kreide/Eiszeit +5 % (nur Spieler-Team, nicht Trainer/Bots)
		if spec ~= nil and type(GameData.getPlayerBoost) == "function" then
			local boost = GameData.getPlayerBoost(spec.dinoId)
			if boost ~= 1 then
				local stats = spec.stats
				stats.hp = math.floor(stats.hp * boost + 0.5)
				stats.attack = math.floor(stats.attack * boost + 0.5)
				stats.defense = math.floor(stats.defense * boost + 0.5)
			end
		end
		if spec == nil then
			return nil, nil, "teamDinoInvalid", text("teamDinoInvalid")
		end
		uids[slot] = uid
		specs[slot] = spec
	end
	-- Welle D 08.12.2026: Rebirth-Traits pro Dino (Bedingungen wie "Trias im Team" über alle 3 Dinos).
	-- Der Server rechnet aus dem Profil, mit allen Deckeln (Traits.getBonuses / fighterBonuses).
	local bonuses = Traits.forProfile(profile)
	if bonuses.count > 0 then
		for _, spec in specs do
			spec.trait = Traits.fighterBonuses(bonuses, spec, specs)
		end
	end
	return uids, specs, nil, nil
end

--- Welle D 08.12.2026: Einheits-Boni aus den Traits (Kombo-/Block-Fenster, Heilung nach K.O.). Wartet nie.
local function unitTraits(player: Player): { [string]: number }?
	local profile = Data.getProfile(player)
	if profile == nil then
		return nil
	end
	local bonuses = Traits.forProfile(profile)
	if bonuses.count <= 0 then
		return nil
	end
	return Traits.unitBonuses(bonuses)
end

--- Prüft alle Spieler eines geplanten Kampfes. Rückgabe: Teams pro Spieler oder
--- (nil, Fehlercode, deutscher Text, Spieler, an dem es lag).
local function validatePlayers(players: { Player }, isRaid: boolean, only: string?): ({ [Player]: any }?, string?, string?, Player?)
	local teams: { [Player]: any } = {}
	for _, player in players do
		if not isPresent(player) then
			return nil, "playerLeft", text("playerLeft"), player
		end
		if sessionByPlayer[player] ~= nil or player:GetAttribute("InBossRaid") then
			return nil, "alreadyInBattle", text("alreadyInBattle"), player
		end
		if isTradeBusy(player) then
			return nil, "tradeBusy", text("tradeBusy"), player
		end
		local uids, specs, code, message = checkTeam(player, isRaid, only)
		if uids == nil then
			return nil, code, message, player
		end
		teams[player] = { uids = uids, specs = specs, traits = unitTraits(player) }
	end
	return teams, nil, nil, nil
end

---------------------------------------------------------------------------
-- Bots (PLATZHALTER bis Agent 24: Matchmaking baut Bot-Teams nach dem Stärkewert)
-- Agent 24: MatchmakingService übergibt das Bot-Team (`team`, MatchmakingService/BotTeam.luau).
-- Der Code hier baut nur noch ein Ersatz-Team, wenn `team` fehlt.
---------------------------------------------------------------------------

local poolByRarity: { [string]: { string } }? = nil

--- Alle normalen Dinos einer Seltenheit (sortiert). Fantasy-Dinos sind entfernt (Fehler-Runde C, ABGLEICH V4).
local function getDinoPool(rarityId: string): { string }
	local pools = poolByRarity
	if pools == nil then
		local built: { [string]: { string } } = {}
		for dinoId, entry in GameData.DinoStats do
			if entry.limited == true then
				continue -- 18.12.2026: Limited-Dinos (Shop) nie in Bot-Teams
			end
			local list = built[entry.rarity]
			if list == nil then
				list = {}
				built[entry.rarity] = list
			end
			table.insert(list, dinoId)
		end
		for _, list in built do
			table.sort(list)
		end
		poolByRarity = built
		pools = built
	end
	return pools[rarityId] or {}
end

--- Bot-Dino "wie" ein Spieler-Dino: zufälliger Dino derselben Seltenheit, gleiche Variante, gleiches Level. Die Kampfwerte
--- gleicht buildBotFighters danach an (Fighters.matchTo).
local function botFighterLike(playerSpec: any, rng: Random): any
	local level: number = playerSpec.level
	local dinoId: string = playerSpec.dinoId
	local pool = getDinoPool(playerSpec.rarity)
	if #pool > 0 then
		dinoId = pool[rng:NextInteger(1, #pool)]
		if Dragons.dinoOf(playerSpec.dinoId) ~= nil then
			dinoId = Dragons.idFor(dinoId) or playerSpec.dinoId -- 20.12.2026: gegen Drachen treten Drachen an
		end
	end
	local spec = Fighters.fromDino({
		dinoId = dinoId,
		level = level,
		variant = playerSpec.variant,
		fossilized = playerSpec.fossilized,
	})
	if spec == nil then
		spec = Fighters.fromDino({
			dinoId = playerSpec.dinoId,
			level = level,
			variant = playerSpec.variant,
			fossilized = playerSpec.fossilized,
		})
	end
	if spec == nil then
		spec = table.clone(playerSpec)
		spec.uid = nil
		spec.trait = nil
		spec.stats = table.clone(playerSpec.stats)
		spec.special = table.clone(playerSpec.special)
	end
	return spec
end

--- Kämpfer eines Bots: aus seiner Beschreibung oder nach dem Team des Gegners. nil = ungültig.
local function buildBotFighters(description: any, reference: { any }?, rng: Random): { any }?
	local size: number = BattleConfig.teamSize
	local fighters: { any } = {}
	local team = description.team
	if type(team) == "table" and #team > 0 then
		for index = 1, math.min(#team, size) do
			local dino = team[index]
			if type(dino) ~= "table" then
				return nil
			end
			local spec = Fighters.fromDino({
				dinoId = dino.dinoId,
				level = dino.level,
				variant = dino.variant,
				fossilized = dino.fossilized,
			})
			if spec == nil then
				return nil
			end
			-- 12.12.2026: Stärke-Faktor des Bots (Trainer: Trainers.statMultiplier) auf HP, Angriff, Verteidigung
			local scale = description.statScale
			-- 15.12.2026: zusätzlicher Faktor je Dino (Trainers-Team: Feld statScale, z. B. Trias-Boss Ignathor 0.95)
			local own = dino.statScale
			if isFiniteNumber(own) and own > 0 and own <= 10 then
				scale = (if isFiniteNumber(scale) then scale else 1) * own
			end
			-- 13.12.2026: Deckel 10 -> 1000 (Rebirth- und Zeitalter-Scaling der Trainer, Trainers.statScaleFor)
			-- 20.12.2026: Deckel 1000 -> 1e6 (Trainer der Drachenwelt: × Dragons.powerFactor, rund 10'600)
			if isFiniteNumber(scale) and scale > 0 and scale <= 1e6 and scale ~= 1 then
				local stats = spec.stats
				stats.hp = math.max(1, math.floor(stats.hp * scale + 0.5))
				stats.attack = math.max(1, math.floor(stats.attack * scale + 0.5))
				stats.defense = math.max(0, math.floor(stats.defense * scale + 0.5))
			end
			-- 15.12.2026: getrennte Faktoren je Dino (Trainers-Team): hpScale nur auf HP, damageScale { normal, special }
			-- auf den Schaden der normalen Angriffe bzw. der Spezial (Engine outgoingFactor)
			if isFiniteNumber(dino.hpScale) and dino.hpScale > 0 and dino.hpScale <= 10 then
				spec.stats.hp = math.max(1, math.floor(spec.stats.hp * dino.hpScale + 0.5))
			end
			if type(dino.damageScale) == "table" then
				spec.damageScale = {
					normal = tonumber(dino.damageScale.normal) or 1,
					special = tonumber(dino.damageScale.special) or 1,
					dot = tonumber(dino.damageScale.dot) or 1, -- 19.12.2026: Blutung/Gift (Engine applyBleed)
				}
			end
			fighters[index] = spec
		end
	elseif reference ~= nil then
		for index, playerSpec in reference do
			fighters[index] = botFighterLike(playerSpec, rng)
		end
	end
	if #fighters ~= size then
		return nil
	end
	-- 22.12.2026: Bots der Gegnersuche (description.fair = Stärke-Faktor) so stark wie das Team des Spielers. Trainer und
	-- andere Bots mit festem Team haben kein `fair`.
	local fair = description.fair
	if not isFiniteNumber(fair) and team == nil then
		fair = Config.Matchmaking.botFactor(rng)
	end
	if reference ~= nil and isFiniteNumber(fair) and fair > 0 then
		Fighters.matchTo(fighters, reference, fair)
	end
	return fighters
end

local function botSkill(description: any, rng: Random): number
	if isFiniteNumber(description.skill) then
		return description.skill
	end
	-- Ohne Angabe: Können-Bereich der Matchmaking-Bots (vorher Config.Battle.testQueue, Fehler-Runde C).
	local botConfig = Config.Matchmaking.bot
	local skillMin: number = tonumber(botConfig.skillMin) or 0.35
	local skillMax: number = math.max(tonumber(botConfig.skillMax) or 0.7, skillMin)
	return skillMin + rng:NextNumber() * (skillMax - skillMin)
end

local function botName(description: any, rng: Random): string
	if type(description.name) == "string" and #description.name > 0 then
		return description.name
	end
	local names = BattleConfig.botNames
	return names[rng:NextInteger(1, #names)]
end

---------------------------------------------------------------------------
-- Warten: Suche, Einladungen, Raid-Warteraum
---------------------------------------------------------------------------

--- Fehler-Runde 07.12.2026: nimmt der Spieler Kampf-Einladungen an? (Einstellung im Profil, fehlt = an)
local function invitesEnabled(player: Player): boolean
	return Data.getSetting(player, BattleConfig.friendInvite.settingKey) ~= false
end

--- Schliesst eine Einladung und sagt beiden Seiten, warum.
local function closeInvite(invite: any, code: string)
	if invites[invite.from] == invite then
		invites[invite.from] = nil
	end
	-- Agent 35: dieselbe Einladung nicht sofort wiederholen (siehe inviteBlockedUntil).
	local blocked = inviteBlockedUntil[invite.from]
	if blocked == nil then
		blocked = {}
		inviteBlockedUntil[invite.from] = blocked
	end
	blocked[invite.to.UserId] = os.clock() + (tonumber(BattleConfig.friendInvite.repeatBlockSeconds) or 30)
	local info = {
		fromUserId = invite.from.UserId,
		toUserId = invite.to.UserId,
		code = code,
		message = text(code, invite.to.DisplayName),
	}
	send(R.InviteClosed, invite.from, info)
	send(R.InviteClosed, invite.to, info)
end

local function broadcastRaidLobby(leaver: Player?)
	local raid = BattleConfig.bossRaid
	local list: { any } = {}
	for _, member in raidLobby.players do
		table.insert(list, { userId = member.UserId, name = member.DisplayName })
	end
	for _, member in raidLobby.players do
		send(R.RaidLobby, member, {
			joined = true,
			players = list,
			minPlayers = raid.minPlayers,
			maxPlayers = raid.maxPlayers,
			startsAt = raidLobby.startsAt,
		})
	end
	if leaver ~= nil then
		send(R.RaidLobby, leaver, {
			joined = false,
			players = list,
			minPlayers = raid.minPlayers,
			maxPlayers = raid.maxPlayers,
			startsAt = raidLobby.startsAt,
		})
	end
end

--- Countdown des Warteraums: läuft, sobald genug Spieler da sind; sonst steht er.
local function updateRaidCountdown()
	local raid = BattleConfig.bossRaid
	if #raidLobby.players >= raid.minPlayers then
		if raidLobby.startsClock == nil then
			raidLobby.startsClock = os.clock() + raid.lobbyCountdownSeconds
			raidLobby.startsAt = Rules.now() + raid.lobbyCountdownSeconds
		end
	else
		raidLobby.startsClock = nil
		raidLobby.startsAt = nil
	end
end

--- Nimmt den Spieler aus dem Raid-Warteraum. Rückgabe: true, wenn er drin war.
local function removeFromRaidLobby(player: Player): boolean
	local index = table.find(raidLobby.players, player)
	if index == nil then
		return false
	end
	table.remove(raidLobby.players, index)
	updateRaidCountdown()
	broadcastRaidLobby(player)
	return true
end

--- Der Spieler beginnt einen Kampf (oder geht): Warteraum und eigene Einladung enden.
--- (Die 1v1-Suche nimmt MatchmakingService selbst heraus, über das Signal BattleStarted.)
local function leaveWaiting(player: Player)
	removeFromRaidLobby(player)
	local invite = invites[player]
	if invite ~= nil then
		closeInvite(invite, "inviteCancelled")
	end
end

---------------------------------------------------------------------------
-- Kampf-Sitzung: Nachrichten
---------------------------------------------------------------------------

--[[
	Zuschauen (10.12.2026): Alle Kämpfe laufen in der Map-Arena (Config/Map.luau arena.useForBattles), jeder auf
	einem eigenen Platz (arena.battleSlots, je Zeitalter). Alle anderen Spieler bekommen den öffentlichen Ablauf
	(dieselben Ereignisse wie die Teilnehmer, ohne private wie Tipp-Muster) über das Remote "Spectate" und bauen den
	Kampf am selben Ort nach (Client: BattleUIController/init.luau, Abschnitt Zuschauen). So sieht man jeden Kampf aus der Lobby
	durch die Glaswand.
	  Spectate("start", info)          info wie "Started" (ohne you), dazu age und stage = { x, z }
	  Spectate("events", battleId, list)
	  Spectate("end", battleId, { winnerSide })
]]
local REMOTE_SPECTATE = "Spectate"
local mapConfigCache: any = nil
local function mapConfig(): any
	if mapConfigCache == nil then
		local ok, result = pcall(function()
			local module = Shared:WaitForChild("Config"):FindFirstChild("Map")
			return if module ~= nil and module:IsA("ModuleScript") then (require :: any)(module) else nil
		end)
		mapConfigCache = if ok and type(result) == "table" then result else false
	end
	return if mapConfigCache == false then nil else mapConfigCache
end

--- Belegte Plätze je Zeitalter: usedSlots[age][index] = battleId.
local usedSlots: { [string]: { [number]: number } } = {}

--- Kampf zwischen echten Spielern auf beiden Seiten (kein Trainer, kein Raid, kein Bot)?
local function isPlayerVersusPlayer(session: any): boolean
	if session.trainer ~= nil or session.mode == MODE_RAID or session.mode == MODE_TRAINER then
		return false
	end
	local sides: { [number]: boolean } = {}
	for _, participant in session.participants do
		if participant.side ~= nil then
			sides[participant.side] = true
		end
	end
	return sides[1] == true and sides[2] == true
end

--- Zeitalter und Platz für einen neuen Kampf (Trainer: sein Zeitalter, sonst das des ersten Spielers).
local function claimStage(session: any, battleId: number)
	local Map = mapConfig()
	local age: string? = if session.trainer ~= nil then session.trainer.age else nil
	if age == nil then
		for _, participant in session.participants do
			local attr = participant.player:GetAttribute("Age")
			if type(attr) == "string" then
				age = attr
				break
			end
		end
	end
	if age == nil and Map ~= nil and type(Map.ages) == "table" and Map.ages[1] ~= nil then
		age = Map.ages[1].id
	end
	session.age = age or "Trias"
	local used = usedSlots[session.age]
	if used == nil then
		used = {}
		usedSlots[session.age] = used
	end
	-- 13.12.2026 (Wunsch des Nutzers): In der Hauptarena (Mitte, Platz 1) läuft nur EIN Kampf Spieler gegen
	-- Spieler, und alle sehen zu. Trainer, Bosse, Raids, Kämpfe gegen Bots und jeder weitere Spieler-Kampf
	-- laufen in einer PRIVATEN Arena: nur die Teilnehmer sehen sie (Client: lokale Kopie der Arena weit weg,
	-- BattleUIController/PrivateArena.luau), kein Zuschauen. Map.arena.battleSlots wird dafür nicht mehr gebraucht.
	session.stage = { x = 0, z = 0 }
	if isPlayerVersusPlayer(session) and used[1] == nil then
		used[1] = battleId
		session.stageIndex = 1
		session.private = false
	else
		session.stageIndex = nil
		session.private = true
	end
end

local function releaseStage(session: any)
	local used = if session.age ~= nil then usedSlots[session.age] else nil
	if used ~= nil and session.stageIndex ~= nil and used[session.stageIndex] == session.id then
		used[session.stageIndex] = nil
	end
end

--- Zuschauer-Sicht: wie buildInfo, aber ohne eigene Einheit.
local function buildSpectatorInfo(session: any): { [string]: any }
	local battle = session.battle
	local units = Engine.snapshot(battle)
	for _, entry in units do
		local unit = battle.unitByRef[entry.ref]
		local controller = unit.controller
		entry.side = unit.side
		entry.slot = unit.slot
		entry.name = controller.name
		entry.isYou = false
		if controller.kind == "player" then
			entry.userId = controller.userId
		end
	end
	return {
		battleId = session.id,
		mode = session.mode,
		arena = session.arena,
		startAt = session.startAt,
		yourSide = 1,
		units = units,
		trainer = if session.trainer ~= nil then table.clone(session.trainer) else nil,
		age = session.age,
		stage = session.stage,
	}
end

local function isParticipant(session: any, player: Player): boolean
	local participant = session.participantByPlayer[player]
	return participant ~= nil and not participant.gone
end

--- Schickt eine Zuschauer-Nachricht an alle Spieler, die nicht selbst in diesem Kampf sind.
local function spectateAll(session: any, ...: any)
	local remote = remotes[REMOTE_SPECTATE]
	if remote == nil or session.private == true then
		return
	end
	for _, player in Players:GetPlayers() do
		if not isParticipant(session, player) then
			remote:FireClient(player, ...)
		end
	end
end

--- Ein Spieler kommt dazu (oder ist mit seinem Kampf fertig): alle laufenden Kämpfe als Zuschauer zeigen.
local function spectateRunning(player: Player)
	local remote = remotes[REMOTE_SPECTATE]
	if remote == nil or not isPresent(player) then
		return
	end
	for _, session in sessions do
		if not session.finished and session.battle ~= nil and session.private ~= true and not isParticipant(session, player) then
			local ok, info = pcall(buildSpectatorInfo, session)
			if ok then
				remote:FireClient(player, "start", info)
			end
		end
	end
end

--- Inhalt der Nachricht "Started" (und von GetState) aus Sicht eines Teilnehmers.
local function buildInfo(session: any, participant: any): { [string]: any }
	local battle = session.battle
	local units = Engine.snapshot(battle)
	for _, entry in units do
		local unit = battle.unitByRef[entry.ref]
		local controller = unit.controller
		entry.side = unit.side
		entry.slot = unit.slot
		entry.name = controller.name
		entry.isYou = unit == participant.unit
		if controller.kind == "player" then
			entry.userId = controller.userId
		end
	end
	return {
		battleId = session.id,
		mode = session.mode,
		arena = session.arena,
		startAt = session.startAt,
		you = participant.unit.ref,
		yourSide = participant.side,
		units = units,
		-- Eier statt Packs 09.12.2026: nur im Modus "Trainer" ({ age, step, id, kind, name })
		trainer = if session.trainer ~= nil then table.clone(session.trainer) else nil,
		-- Zuschauen 10.12.2026: Ort in der Map-Arena (Zeitalter und Platz { x, z } um die Arena-Mitte)
		age = session.age,
		stage = session.stage,
		-- 13.12.2026: private Arena (nur die Teilnehmer, siehe claimStage)
		private = session.private == true,
		-- 13.12.2026: Kampf-Training im ersten Kampf (Client: BattleUIController/Coach)
		coach = participant.coach == true,
	}
end

--- Schickt jedem Teilnehmer seine gesammelten Ereignisse (eine Nachricht pro Spieler).
local function flush(session: any)
	local remote = remotes[R.Events]
	for _, participant in session.participants do
		local outbox = participant.outbox
		if #outbox > 0 then
			participant.outbox = {}
			if remote ~= nil and not participant.gone and isPresent(participant.player) then
				remote:FireClient(participant.player, session.id, outbox)
			end
		end
	end
	-- Zuschauen 10.12.2026: öffentliche Ereignisse an alle anderen
	local public = session.spectatorOutbox
	if public ~= nil and #public > 0 then
		session.spectatorOutbox = {}
		spectateAll(session, "events", session.id, public)
	end
end

---------------------------------------------------------------------------
-- Kampf-Sitzung: Ende und Belohnungen
---------------------------------------------------------------------------

--- UTC-Tag für die Tageszähler (Config.Battle.dailyLimits).
local function currentDay(): number
	return math.floor(os.time() / 86400)
end

--[[
	Fehler-Runde 07.12.2026 (docs/systeme/Sicherheit.md): Tageszähler für belohnte Kämpfe.
	bucket = "pairs" (key = UserId des Gegners als Text), "bot" oder "raid"; limit aus Config.Battle.dailyLimits.
	Rückgabe true: Belohnung erlaubt, der Zähler ist schon erhöht. false: Grenze erreicht (oder Fehler).
	Neuer UTC-Tag: alle Zähler auf 0. Wartet nicht (Data.update).
]]
local function claimDailyReward(player: Player, bucket: string, key: string?, limit: any): boolean
	if type(limit) ~= "number" or limit ~= limit or limit < 0 then
		return true -- keine gültige Grenze: nicht begrenzen
	end
	local day = currentDay()
	local ok, allowed = Data.update(player, function(profile: any): boolean
		local daily = profile.battle.daily
		if type(daily) ~= "table" or type(daily.pairs) ~= "table" then
			daily = { day = day, pairs = {}, bot = 0, raid = 0 }
			profile.battle.daily = daily
		end
		if daily.day ~= day then
			daily.day = day
			daily.pairs = {}
			daily.bot = 0
			daily.raid = 0
		end
		if bucket == "pairs" then
			if type(key) ~= "string" then
				return false
			end
			local count = tonumber(daily.pairs[key]) or 0
			if count >= limit then
				return false
			end
			daily.pairs[key] = count + 1
		else
			local count = tonumber(daily[bucket]) or 0
			if count >= limit then
				return false
			end
			daily[bucket] = count + 1
		end
		return true
	end)
	return ok == true and allowed == true
end

--- Der echte Gegner im 1v1 (Teilnehmer der anderen Seite), nil bei Bot-Gegner oder im Raid.
local function opponentOf(session: any, participant: any): any
	if session.mode == MODE_RAID then
		return nil
	end
	for _, other in session.participants do
		if other ~= participant and other.side ~= participant.side then
			return other
		end
	end
	return nil
end

--[[
	Fehler-Runde 07.12.2026: Sieg, weil der Gegner aufgab, ging oder nicht tippte (Config.Battle.afk).
	forfeitGivesFullReward = false: Belohnung nur, wenn der Kampf lange genug lief UND der Sieger Schaden
	gemacht hat (Config.Battle.forfeitReward). Sonst lässt sich mit einem Zweitkonto, das sofort aufgibt,
	beliebig oft Belohnung abholen.
]]
local function forfeitWinRewarded(session: any, participant: any): boolean
	if BattleConfig.forfeitGivesFullReward then
		return true
	end
	local rule: any = BattleConfig.forfeitReward or {}
	local elapsed = tonumber(session.battle.elapsed) or 0
	local stats = participant.unit.stats or {}
	local damage = tonumber(stats.damage) or 0
	return elapsed >= (tonumber(rule.minSeconds) or 0) and damage >= (tonumber(rule.minDamage) or 0)
end

--[[
	Fehler-Runde C: Bestenliste "Meiste Siege" zählt nur belohnte Siege (profile.stats[wins.statKey],
	Config/Leaderboards.luau). Unbelohnte Siege (rewards.noReward: Tagesgrenzen, Aufgabe/AFK ohne
	Mindestdauer oder Schaden) zählen nur in profile.battle.wins. Gibt es den Zähler noch nicht (Spielstand von
	vor dieser Änderung), startet er bei den bisherigen Siegen ohne den gerade verbuchten.
	Aufruf nur nach einem verbuchten Sieg (Data.recordBattleResult mit countsForRecord). Wartet nicht.
]]
local function countLeaderboardWin(player: Player, rewarded: boolean)
	local winsConfig = LeaderboardsConfig.wins
	local key: string = if type(winsConfig) == "table" and type(winsConfig.statKey) == "string"
		then winsConfig.statKey
		else "rewardedWins"
	local profile = Data.getProfile(player)
	if profile == nil or type(profile.stats) ~= "table" then
		return
	end
	if type(profile.stats[key]) ~= "number" then
		local battleStats = if type(profile.battle) == "table" then profile.battle else {}
		local previous = math.max((tonumber(battleStats.wins) or 0) - 1, 0)
		local okSeed, seedErr = Data.setStat(player, key, previous)
		if not okSeed then
			warn(`[Battle] Siegzähler {key} für {player.Name} nicht angelegt: {tostring(seedErr)}`)
			return
		end
	end
	if rewarded then
		local okAdd, addErr = Data.incrementStat(player, key, 1)
		if not okAdd then
			warn(`[Battle] Siegzähler {key} für {player.Name} nicht erhöht: {tostring(addErr)}`)
		end
	end
end

--[[
	Sicherheit C2 08.12.2026: Bestenliste "Meiste Kämpfe" zählt nur belohnte Kämpfe, Sieg oder Niederlage
	(profile.stats[battles.statKey], Config/Leaderboards.luau). Unbelohnte Kämpfe (Aufgabe/AFK ohne Belohnung,
	Tagesgrenzen) zählen nur in profile.battle; sonst füllen zwei Konten, die abwechselnd sofort aufgeben, die
	Wochen-Liste. Gibt es den Zähler noch nicht (alter Spielstand), startet er bei allen bisherigen Kämpfen ohne den
	gerade verbuchten. Aufruf nur nach einem verbuchten Ergebnis (countsForRecord). Wartet nicht.
]]
local function countLeaderboardBattle(player: Player, rewarded: boolean)
	local battlesConfig = LeaderboardsConfig.battles
	local key: string = if type(battlesConfig) == "table" and type(battlesConfig.statKey) == "string"
		then battlesConfig.statKey
		else "rewardedBattles"
	local profile = Data.getProfile(player)
	if profile == nil or type(profile.stats) ~= "table" then
		return
	end
	if type(profile.stats[key]) ~= "number" then
		local battleStats = if type(profile.battle) == "table" then profile.battle else {}
		local total = (tonumber(battleStats.wins) or 0) + (tonumber(battleStats.losses) or 0)
		local okSeed, seedErr = Data.setStat(player, key, math.max(total - 1, 0))
		if not okSeed then
			warn(`[Battle] Kampfzähler {key} für {player.Name} nicht angelegt: {tostring(seedErr)}`)
			return
		end
	end
	if rewarded then
		local okAdd, addErr = Data.incrementStat(player, key, 1)
		if not okAdd then
			warn(`[Battle] Kampfzähler {key} für {player.Name} nicht erhöht: {tostring(addErr)}`)
		end
	end
end

--[[
	20.12.2026 (Wunsch des Nutzers): Rangpunkte im gewerteten 1 gegen 1 (Config/Leaderboards.rank) für die
	Bestenliste "Rang 1 gegen 1". Sieg +30 nur mit Belohnung (gleiche Regel wie "Meiste Siege"),
	Niederlage -25 immer (sonst schützt Aufgeben den Rang), nie unter 0. Höchststand in stats.bestRankPoints.
	Attribut "RankPoints" am Spieler: Kampf-Fenster und Schild über dem Namen (RankTagController).
	Der Matchmaking-Wert bleibt verborgen.
]]
local function pushRankPoints(player: Player)
	local rankConfig = LeaderboardsConfig.rank
	if type(rankConfig) == "table" and Data.isLoaded(player) then
		player:SetAttribute("RankPoints", Data.getStat(player, rankConfig.statKey))
	end
end

local function countRankPoints(player: Player, won: boolean, eligible: boolean, rewards: { [string]: any })
	local rankConfig = LeaderboardsConfig.rank
	if type(rankConfig) ~= "table" or type(LeaderboardsConfig.rankAfter) ~= "function" then
		return
	end
	if won and not eligible then
		return
	end
	local before = Data.getStat(player, rankConfig.statKey)
	local after = LeaderboardsConfig.rankAfter(before, won)
	local okSet, setErr = Data.setStat(player, rankConfig.statKey, after)
	if not okSet then
		warn(`[Battle] Rangpunkte für {player.Name} nicht gesetzt: {tostring(setErr)}`)
		return
	end
	if after > Data.getStat(player, rankConfig.bestStatKey) then
		Data.setStatMax(player, rankConfig.bestStatKey, after)
	end
	rewards.rankPoints = after
	rewards.rankDelta = after - math.floor(math.max(before, 0))
	player:SetAttribute("RankPoints", after)
end

--[[
	Verbucht Ergebnis und Belohnung eines Teilnehmers. Rechnet nichts selbst aus:
	- Siege, Serie, Glücks-Siege: Data.recordBattleResult (das Glück liest DrawService daraus)
	- Zweitwährung: Data.addCurrency mit dem Betrag aus Config.Economy / Config.Battle.bossRaid
	- Münzen (08.12.2026): Data.addCoins mit Config.Economy.getBattleCoins("win"/"loss"/"raid"/"raidLoss", Pet-Münzen/s)
	- Dino-XP: LevelingService.addXp, genau einmal pro Team-Dino und Kampf
	- Pass-XP: MonetizationService.addSeasonXp
	Fehler-Runde 07.12.2026: vorher wird geprüft, ob der Kampf belohnt werden darf (Sieg durch Aufgabe/AFK,
	Tagesgrenzen pro Gegner, für Bots und für Raids). Wenn nicht, zählt das Ergebnis für Siege/Niederlagen,
	bringt aber nichts (auch keinen Glücks-Sieg, die Siegesserie bleibt stehen). rewards.noReward = Textcode.
	Wartet nicht. `rewards` wird für die Ergebnis-Nachricht gefüllt.
]]
local function grantRewards(session: any, participant: any, won: boolean, reason: string, rewards: { [string]: any })
	local player: Player = participant.player
	if not Data.isLoaded(player) then
		return
	end
	local isRaid = session.mode == MODE_RAID
	local raid = BattleConfig.bossRaid
	local limits = BattleConfig.dailyLimits
	local opponent = opponentOf(session, participant)

	-- 1. Darf dieser Kampf belohnt werden?
	local eligible: boolean
	local noReward: string? = nil
	if won then
		local byForfeit = reason == EndReason.Forfeit or (opponent ~= nil and opponent.afk == true)
		eligible = not byForfeit or forfeitWinRewarded(session, participant)
		if not eligible then
			noReward = "opponentLeftNoReward"
		end
	else
		-- Wer aufgibt, geht oder nicht tippt, bekommt nur die Niederlage (Config.Battle.forfeit).
		eligible = not participant.forfeited or BattleConfig.forfeit.loserGetsRewards
	end
	-- A raid win reserves its shared daily slot and credits its coins and eggs
	-- exactly once. The native battle path still awards fossils, XP and luck.
	local raidCoins = 0
	if eligible and isRaid and won then
		local prize = RaidRewards.grant(player, session.bossId, #session.participants, participant.uids, session.raidId)
		rewards.raid = prize
		raidCoins = prize.coins
		rewards.coins = raidCoins
		rewards.eggs = prize.eggs
		rewards.eggId = prize.eggId
		rewards.repeatWin = prize.repeatWin
		if prize.error and prize.error ~= "eggQueue" and prize.coins == 0 then
			eligible = false
			noReward = if prize.error == "dailyLimit" then "limitRaid" else "raidGrantFailed"
		end
	elseif eligible and type(limits) == "table" then
		local allowed: boolean
		local code: string
		if isRaid then
			allowed = claimDailyReward(player, "raid", nil, limits.raidBattles)
			code = "limitRaid"
		elseif opponent ~= nil then
			allowed = claimDailyReward(player, "pairs", tostring(opponent.userId), limits.perOpponent)
			code = "limitOpponent"
		else
			allowed = claimDailyReward(player, "bot", nil, limits.botBattles)
			code = "limitBot"
		end
		if not allowed then
			eligible = false
			noReward = code
		end
	end

	-- 2. Ergebnis verbuchen. Ein unbelohnter Sieg zählt nur als Sieg (kein Glück, Serie bleibt stehen).
	local options: { [string]: boolean } = { countsForRecord = true, countsForStreak = true, countsForLuck = true }
	if isRaid then
		options = {
			countsForRecord = raid.rewards.countsForRecord,
			countsForStreak = raid.rewards.countsForStreak,
			countsForLuck = raid.rewards.countsForLuck,
		}
	end
	if won and not eligible then
		options.countsForLuck = false
		options.countsForStreak = false
	end
	local recorded = Data.recordBattleResult(player, won, options)
	if not recorded then
		return
	end
	-- Fehler-Runde C: Bestenliste "Meiste Siege" nur mit belohnten Siegen.
	if won and options.countsForRecord ~= false then
		countLeaderboardWin(player, eligible)
	end
	-- Sicherheit C2 08.12.2026: Bestenliste "Meiste Kämpfe" nur mit belohnten Kämpfen.
	if options.countsForRecord ~= false then
		countLeaderboardBattle(player, eligible)
	end
	-- 20.12.2026: Rangpunkte nur im gewerteten 1 gegen 1
	if session.mode == MODE_RANKED and options.countsForRecord ~= false then
		countRankPoints(player, won, eligible, rewards)
	end

	-- 3. Belohnung
	-- Münzen-Wirtschaft 08.12.2026: dazu Münzen (Economy.coins.battleReward), gleiche Sperren wie Fossilien/XP
	local currency, xp, seasonXp, coins = 0, 0, 0, 0
	-- Kampf-Münzen wachsen mit dem Pet-Einkommen (Economy.coins.battlePetSeconds). Serverseitig aus dem Profil
	-- berechnet und von CompanionService gedeckelt; nie vom Client.
	local petRate = 0
	if eligible then
		local value = callService("CompanionService", "getCoinsPerSecond", 0, player)
		if type(value) == "number" and value == value and value > 0 and value < math.huge then
			petRate = value
		end
	end
	if eligible then
		if won then
			if isRaid then
				currency = raid.rewards.currency
				xp = raid.rewards.xpPerDino
				seasonXp = raid.rewards.seasonPassXp
			else
				currency = Config.Economy.currencyPerWin
				xp = Config.Economy.xpPerWin
				seasonXp = Config.SeasonPass.xpPerWin
				coins = Config.Economy.getBattleCoins("win", petRate)
			end
		elseif isRaid then
			xp = raid.xpPerDinoOnLoss
			coins = Config.Economy.getBattleCoins("raidLoss", petRate)
		else
			currency = Config.Economy.currencyPerLoss
			xp = Config.Economy.xpPerLoss
			seasonXp = Config.SeasonPass.xpPerLoss
			coins = Config.Economy.getBattleCoins("loss", petRate)
			-- 13.12.2026: Niederlage gegen Trainer oder Boss = Trainers.lossCoinShare (50 %) der Sieg-Münzen
			if session.mode == MODE_TRAINER then
				local share = Trainers.lossCoinShare
				-- 15.12.2026: + Faktor je Zeitalter (Trainers.ageCoinMultiplier, erste 3 Arenen ×1,5)
				local trainerCoins = Trainers.coinMultiplierFor(if type(session.trainer) == "table" then session.trainer.age else nil)
				if isFiniteNumber(share) and share >= 0 and share <= 1 then
					local factor = if isFiniteNumber(trainerCoins) and trainerCoins >= 0 and trainerCoins <= 10 then trainerCoins else 1
					coins = math.max(coins, Config.Economy.getBattleCoins("win", petRate) * factor * share)
				end
			end
		end
	end

	-- 21.12.2026: Drachenwelt = eigenes Konto. Fossilien und Grund-Münzen im Verhältnis der Drachen-Preise.
	if Dragons.isActive(player) then
		currency *= Dragons.fossilFactor
		if coins > 0 then
			local kind = if isRaid then (if won then "raid" else "raidLoss") elseif won then "win" else "loss"
			coins = math.max(coins, Config.Economy.getBattleCoins(kind, 0) * Dragons.coinFactor)
			-- 22.12.2026: weniger Münzen im ersten Drachen-Tempel (Dragons.trainerCoinShare)
			if session.mode == MODE_TRAINER and type(session.trainer) == "table" and session.trainer.dragon == true then
				coins *= Dragons.trainerCoinFactor(session.trainer.age) / Dragons.coinFactor
			end
		end
	end

	-- Shop-Ausbau 08.12.2026: Gamepässe "Doppelte Fossilien" / "Doppelte XP" (MonetizationService,
	-- nur von Roblox bestätigter Besitz). Wartet nie.
	local function passMultiplier(kind: string): number
		local value = callService("MonetizationService", "getRewardMultiplier", 1, player, kind)
		if type(value) ~= "number" or value ~= value or value <= 0 or value > 100 then
			return 1
		end
		return value
	end

	-- Welle D 08.12.2026: Rebirth-Traits "Fossilien pro Sieg" (nur Siege) und "XP" (aus dem Profil, gedeckelt)
	local traitBonuses = Traits.forProfile(Data.getProfile(player))
	local traitFossils = if won then 1 + traitBonuses.fossilsPerWinPct else 1
	local traitXp = 1 + traitBonuses.xpPct
	-- 12.12.2026: allgemeiner XP-Faktor für Dinos (Config.Leveling.xpMultiplier, +50 %)
	local globalXp = Config.Leveling.xpMultiplier
	if type(globalXp) ~= "number" or globalXp ~= globalXp or globalXp <= 0 or globalXp > 100 then
		globalXp = 1
	end

	-- 13.12.2026: Sieg gegen Trainer oder Boss gibt weniger Münzen (Config/Trainers.coinMultiplier, 0,6)
	if won and session.mode == MODE_TRAINER then
		-- 15.12.2026: + Faktor je Zeitalter (Trainers.ageCoinMultiplier, erste 3 Arenen ×1,5)
		local trainerCoins = Trainers.coinMultiplierFor(if type(session.trainer) == "table" then session.trainer.age else nil)
		if isFiniteNumber(trainerCoins) and trainerCoins >= 0 and trainerCoins <= 10 then
			coins *= trainerCoins
		end
	end
	-- 14.12.2026 (Wunsch des Nutzers): Wiederholung = 80 %, Niederlage = 50 % der Einmal-Münzen dieses Trainers
	-- (Trainers.replayRewardShare / lossRewardShare), zusätzlich und nur in belohnten Kämpfen. Der erste Sieg
	-- bekommt die volle Einmal-Belohnung weiterhin in grantTrainer.
	if eligible and session.mode == MODE_TRAINER and type(session.trainer) == "table" then
		local t = session.trainer
		local share = if won then (if t.replay == true then Trainers.replayRewardShare else nil) else Trainers.lossRewardShare
		local fight = Trainers.get(t.age, t.step)
		if fight ~= nil and isFiniteNumber(share) and share > 0 and share <= 1 then
			coins += Trainers.rewardCoins(fight) * share * (if t.dragon == true then Dragons.trainerCoinFactor(t.age) else 1)
		end
	end

	-- 19.12.2026 (Wunsch des Nutzers): Rangkampf gibt mehr Fossilien, je höher das höchste offene Zeitalter ist
	-- (Config.Economy.rankedFossilMultiplier). Aus dem Profil, nie vom Client.
	if currency > 0 and session.mode == MODE_RANKED then
		local rankedProfile = Data.getProfile(player)
		local okAge, openAge = pcall(Eggs.highestOpenAge, Dragons.progressFor(player, rankedProfile))
		local rankedFactor = if okAge then (Config.Economy.rankedFossilMultiplier or {})[openAge] else nil
		if isFiniteNumber(rankedFactor) and rankedFactor >= 1 and rankedFactor <= 100 then
			currency *= rankedFactor
		end
	end

	-- Hook für spätere Events (Config.Battle.eventRewardMultipliers).
	currency = math.floor(
		currency * BattleConfig.getRewardMultiplier("currency") * passMultiplier("fossils") * traitFossils + 0.5
	)
	-- 15.12.2026: Arena-Bonus auf Dino-XP (Config.Leveling.arenaXpBonus)
	local xpAge: any = if session.trainer ~= nil then session.trainer.age else nil
	if xpAge == nil then
		local ageState = callService("AgeService", "getState", nil, player)
		xpAge = if type(ageState) == "table" then ageState.currentAge else nil
	end
	local arenaBonus = if type(xpAge) == "string" then (Config.Leveling.arenaXpBonus or {})[xpAge] else nil
	if type(arenaBonus) == "number" and arenaBonus > 0 and arenaBonus <= 10 then
		globalXp *= arenaBonus
	end
	xp = math.floor(xp * BattleConfig.getRewardMultiplier("xp") * passMultiplier("xp") * traitXp * globalXp + 0.5)
	seasonXp = math.floor(seasonXp * BattleConfig.getRewardMultiplier("seasonXp") + 0.5)
	-- Münzen: Event-Haken Economy.coins.eventMultiplier und Config.Battle.eventRewardMultipliers ("coins")
	local coinEvent = Config.Economy.coins and Config.Economy.coins.eventMultiplier
	if type(coinEvent) ~= "number" or coinEvent ~= coinEvent or coinEvent < 0 or coinEvent > 1000 then
		coinEvent = 1
	end
	coins = math.floor(coins * coinEvent * BattleConfig.getRewardMultiplier("coins") + 0.5)

	-- Rebirth-Bonus 10.12.2026: Data rechnet +25 % Münzen / +15 % Fossilien pro Rebirth ein; angezeigt wird der
	-- wirklich gutgeschriebene Betrag (dritter Rückgabewert).
	if currency > 0 then
		local okCurrency, _, creditedFossils = Data.addCurrency(player, currency, if isRaid then "raid" else "battle")
		currency = if okCurrency then creditedFossils else 0
	end
	-- STUDIO-TEST: Sieg ohne Pets = 2'000, mit Pets mindestens 180 s × Pet-Münzen/s; Freundeskampf/Aufgabe = 0.
	if coins > 0 then
		local _, coinsErr, creditedCoins = Data.addCoins(player, coins, if isRaid then "raid" else "battle")
		coins = if coinsErr == nil then creditedCoins else 0
	end
	if xp > 0 then
		for _, uid in participant.uids do
			callService("LevelingService", "addXp", nil, player, uid, xp)
		end
	end
	if seasonXp > 0 then
		if callService("MonetizationService", "addSeasonXp", false, player, seasonXp) ~= true then
			seasonXp = 0
		end
	end

	rewards.granted = not isRaid or eligible
	rewards.currency = currency
	rewards.coins = coins + raidCoins -- Münzen-Wirtschaft 08.12.2026
	rewards.xpPerDino = xp
	rewards.seasonXp = seasonXp
	rewards.countsForLuck = won and options.countsForLuck == true
	-- Münzen-Wirtschaft 08.12.2026: Glück aus diesem Sieg (Luck.luckPerWin, ohne Rebirth-Faktor), nur Anzeige
	rewards.luck = if rewards.countsForLuck then (tonumber(Config.Luck.luckPerWin) or 0) else 0
	rewards.noReward = noReward
	local profile = Data.getProfile(player)
	if profile ~= nil then
		rewards.winStreak = profile.battle.winStreak
	end

	if BattleConfig.saveAfterBattle and isPresent(player) then
		task.spawn(function()
			pcall(Data.saveNow, player)
		end)
	end
end

--[[
	13.12.2026 (Wunsch des Nutzers): Münzen im Freundeskampf nach dem Stärke-Unterschied (Config.Battle.friendCoins).
	Nur Münzen; Bilanz, Glück, XP und Serie bleiben wie bisher unberührt (Modus rewards = false). Wartet nicht.
	Füllt rewards.coins und rewards.friendFactor (Faktor für die Anzeige).
]]
local function grantFriendCoins(session: any, participant: any, won: boolean, reason: string, rewards: { [string]: any })
	local rule: any = BattleConfig.friendCoins
	if type(rule) ~= "table" or rule.enabled == false then
		return
	end
	local player: Player = participant.player
	if not Data.isLoaded(player) then
		return
	end
	local opponent = opponentOf(session, participant)
	if opponent == nil then
		return
	end
	-- Wer aufgibt, geht oder nicht tippt: nichts. Sieg durch Aufgabe des Gegners nur mit Mindestdauer und Schaden.
	if won then
		local byForfeit = reason == EndReason.Forfeit or opponent.afk == true
		if byForfeit and not forfeitWinRewarded(session, participant) then
			rewards.noReward = "opponentLeftNoReward"
			return
		end
	elseif participant.forfeited or participant.afk == true then
		return
	end
	-- Gleiches Tageslimit pro Gegner wie im 1v1
	local limits = BattleConfig.dailyLimits
	if type(limits) == "table" and not claimDailyReward(player, "pairs", tostring(opponent.userId), limits.perOpponent) then
		rewards.noReward = "limitOpponent"
		return
	end

	local function number(value: any, fallback: number): number
		return if isFiniteNumber(value) then value else fallback
	end
	local own = number(callService("MatchmakingService", "getStrength", 0, player), 0)
	local other = number(callService("MatchmakingService", "getStrength", 0, opponent.player), 0)
	local ratio = if own > 0 and other > 0 then other / own else 1
	local skill = ratio ^ number(rule.exponent, 0.75)
	local factor: number
	if won then
		factor = math.clamp(skill, number(rule.winMin, 0.25), number(rule.winMax, 2.5))
	else
		factor = number(rule.lossShare, 0.3) * math.clamp(skill, number(rule.lossMin, 0.25), number(rule.lossMax, 3))
	end

	local petRate = number(callService("CompanionService", "getCoinsPerSecond", 0, player), 0)
	if petRate < 0 then
		petRate = 0
	end
	local winCoins = Config.Economy.getBattleCoins("win", petRate)
	if Dragons.isActive(player) then -- 21.12.2026: Scales
		winCoins = math.max(winCoins, Config.Economy.getBattleCoins("win", 0) * Dragons.coinFactor)
	end
	local base = winCoins * number(rule.baseMultiplier, 1)
	local coinEvent = Config.Economy.coins and Config.Economy.coins.eventMultiplier
	if not isFiniteNumber(coinEvent) or coinEvent < 0 or coinEvent > 1000 then
		coinEvent = 1
	end
	local coins = math.floor(base * factor * coinEvent * BattleConfig.getRewardMultiplier("coins") + 0.5)
	if coins <= 0 then
		return
	end
	local _, coinsErr, creditedCoins = Data.addCoins(player, coins, "battle") -- wie Kampf-Münzen (Rebirth-Bonus)
	if coinsErr ~= nil then
		return
	end
	rewards.granted = true
	rewards.coins = creditedCoins
	rewards.friendFactor = math.floor(factor * 100 + 0.5) / 100
end

--[[
	Eier statt Packs 09.12.2026: Trainer-/Boss-Sieg verbuchen (nur Modus "Trainer", nur echter Sieg).
	Fortschritt über AgeService.recordFightWin (prüft nochmals step == nextFight). Nur wenn er gespeichert wurde,
	gibt es die Trainer-Belohnung (einmal pro Durchgang). Sie gilt auch, wenn das Tageslimit für Bot-Kämpfe
	erreicht ist (dann fehlt nur die normale Sieg-Belohnung). Wartet nie. Füllt rewards.trainer.
]]
local function grantTrainer(session: any, participant: any, rewards: { [string]: any })
	local trainer = session.trainer
	local player: Player = participant.player
	local info: { [string]: any } = {
		age = trainer.age,
		step = trainer.step,
		id = trainer.id,
		kind = trainer.kind,
		name = trainer.name,
		recorded = false,
		coins = 0,
		fossils = 0,
	}
	rewards.trainer = info
	-- 15.12.2026 (Wunsch des Nutzers): nach jedem Boss 10 Min. 2x Glück, gratis
	if trainer.kind == "Boss" then
		pcall(Data.addPotionTime, player, "MaxLuck", 600)
	end
	-- 13.12.2026: Wiederholung eines besiegten Kampfs – kein Fortschritt, keine Einmal-Belohnung
	if trainer.replay == true then
		info.replay = true
		return
	end
	local ageService = getService("AgeService")
	if ageService == nil or type(ageService.recordFightWin) ~= "function" then
		warn(`[Battle] AgeService fehlt: Trainer-Sieg von {player.Name} nicht gespeichert`)
		return
	end
	local okCall, recorded, code = pcall(ageService.recordFightWin, player, trainer.age, trainer.step, trainer.dragon == true)
	if not okCall or recorded ~= true then
		warn(`[Battle] Trainer-Sieg {trainer.id} von {player.Name} nicht gespeichert: {tostring(if okCall then code else recorded)}`)
		return
	end
	info.recorded = true
	local fight = Trainers.get(trainer.age, trainer.step)
	local reward = if fight ~= nil and type(fight.reward) == "table" then fight.reward else {}
	-- 13.12.2026: Trainer-Münzen ×Trainers.coinMultiplier (40 % weniger)
	local coins = if fight ~= nil then Trainers.rewardCoins(fight) else 0
	local fossils = if isFiniteNumber(reward.fossils) then math.max(math.floor(reward.fossils), 0) else 0
	if trainer.dragon == true then
		coins = math.floor(coins * Dragons.trainerCoinFactor(trainer.age) + 0.5)
		fossils *= Dragons.fossilFactor
	end
	if coins > 0 then
		local _, coinsErr, creditedCoins = Data.addCoins(player, coins, "trainer", trainer.dragon == true)
		if coinsErr == nil then
			info.coins = creditedCoins
			rewards.coins = (tonumber(rewards.coins) or 0) + creditedCoins
		end
	end
	if fossils > 0 then
		local okFossils, _, creditedFossils = Data.addCurrency(player, fossils, "trainer", trainer.dragon == true)
		if okFossils then
			info.fossils = creditedFossils
			rewards.currency = (tonumber(rewards.currency) or 0) + creditedFossils
		end
	end
	if isPresent(player) then
		task.spawn(function()
			pcall(Data.saveNow, player)
		end)
	end
end

--[[
	Eier statt Packs 09.12.2026: Arena-Haken der Karte für Trainer-Kämpfe. Nur wenn Config/Map.luau
	arena.useForBattles = true (Standard false: der Kampf-Ort bleibt wie bisher). Ruft die öffentlichen Funktionen
	von MapService/Regions/Arena (setFightActive, setArenaType) geschützt auf; fehlt etwas, passiert nichts.
	Zählt laufende Kämpfe je Zeitalter, damit das Flutlicht erst nach dem letzten ausgeht.
]]
local arenaFights: { [string]: number } = {}
local function arenaHook(ageId: any, on: boolean, arenaType: string?)
	if type(ageId) ~= "string" then
		return
	end
	local ok, err = pcall(function()
		local mapModule = Shared:WaitForChild("Config"):FindFirstChild("Map")
		if mapModule == nil or not mapModule:IsA("ModuleScript") then
			return
		end
		local Map = (require :: any)(mapModule)
		if type(Map) ~= "table" or type(Map.arena) ~= "table" or Map.arena.useForBattles ~= true then
			return
		end
		local mapService = script.Parent:FindFirstChild("MapService")
		local regions = if mapService then mapService:FindFirstChild("Regions") else nil
		local arenaModule = if regions then regions:FindFirstChild("Arena") else nil
		if arenaModule == nil or not arenaModule:IsA("ModuleScript") then
			return
		end
		local Arena = (require :: any)(arenaModule)
		local count = (arenaFights[ageId] or 0) + (if on then 1 else -1)
		arenaFights[ageId] = if count > 0 then count else nil
		if on and arenaType ~= nil and type(Arena.setArenaType) == "function" then
			Arena.setArenaType(ageId, arenaType)
		end
		if type(Arena.setFightActive) == "function" and (on or count <= 0) then
			Arena.setFightActive(ageId, on)
		end
	end)
	if not ok then
		warn(`[Battle] Arena-Haken ({ageId}) fehlgeschlagen: {tostring(err)}`)
	end
end

--- Der Teilnehmer ist nicht mehr im Kampf: isInBattle = false, Attribut "InBattle" = false.
local function release(session: any, participant: any)
	participant.gone = true
	local player: Player = participant.player
	if sessionByPlayer[player] == session then
		sessionByPlayer[player] = nil
	end
	setInBattle(player, false)
	-- Zuschauen 10.12.2026: andere laufende Kämpfe ab jetzt mitsehen
	task.defer(spectateRunning, player)
end

--[[
	Schliesst den Kampf für EINEN Teilnehmer ab (genau einmal): Belohnung, Freigabe, Nachricht "Ended".
	won = true/false, oder nil bei einem Abbruch ohne Wertung.
]]
local function settle(session: any, participant: any, won: boolean?, reason: string)
	if participant.settled then
		return
	end
	participant.settled = true
	local player: Player = participant.player
	local battle = session.battle

	local rewards: { [string]: any } = {
		granted = false,
		currency = 0,
		coins = 0, -- Münzen-Wirtschaft 08.12.2026
		luck = 0, -- Münzen-Wirtschaft 08.12.2026: Glück aus dem Sieg (vor dem Deckel)
		xpPerDino = 0,
		seasonXp = 0,
		countsForLuck = false,
		winStreak = 0,
	}
	-- 13.12.2026: Freundeskampf gibt Münzen nach Stärke-Unterschied (grantFriendCoins)
	if won ~= nil and session.mode == MODE_FRIENDLY and reason ~= EndReason.Aborted then
		local okFriend, errFriend = pcall(grantFriendCoins, session, participant, won, reason, rewards)
		if not okFriend then
			warn(`[Battle] Freundeskampf-Münzen für {player.Name} fehlgeschlagen: {tostring(errFriend)}`)
		end
	end
	-- 21.12.2026 Event-Boss (ChristmasBossService): eigene Belohnung statt Raid-Belohnung, zählt nicht zum Tageslimit
	local event = session.event
	if event ~= nil then
		local okEvent, extra = pcall(event.settle, player, {
			won = battle.winnerSide == 1 and reason ~= EndReason.Aborted,
			timeout = reason == EndReason.Timeout,
			forfeited = participant.forfeited == true and participant.afk ~= true,
			afk = participant.afk == true,
		})
		if okEvent and type(extra) == "table" then
			for key, value in extra do
				rewards[key] = value
			end
		elseif not okEvent then
			warn(`[Battle] Event-Belohnung für {player.Name} fehlgeschlagen: {tostring(extra)}`)
		end
	elseif won ~= nil and session.modeDef.rewards == true then
		local ok, err = pcall(grantRewards, session, participant, won, reason, rewards)
		if not ok then
			warn(`[Battle] Belohnung für {player.Name} fehlgeschlagen: {tostring(err)}`)
		end
	end
	-- Eier statt Packs 09.12.2026: Trainer-/Boss-Sieg (Fortschritt und Trainer-Belohnung)
	if won == true and session.trainer ~= nil and reason ~= EndReason.Aborted then
		local okTrainer, errTrainer = pcall(grantTrainer, session, participant, rewards)
		if not okTrainer then
			warn(`[Battle] Trainer-Sieg von {player.Name} fehlgeschlagen: {tostring(errTrainer)}`)
		end
	end

	local message: string? = nil
	local opponent = opponentOf(session, participant)
	if reason == EndReason.Aborted then
		message = text("aborted")
	elseif participant.afk == true then
		message = text("afkLoss")
	elseif rewards.noReward == "raidGrantFailed" then
		message = "Raid rewards could not be credited."
	elseif type(rewards.noReward) == "string" then
		message = text(rewards.noReward)
	elseif won == true and opponent ~= nil and opponent.afk == true then
		message = text("opponentAfk")
	elseif reason == EndReason.Forfeit and won == true then
		message = text("opponentLeft")
	end
	-- Eier statt Packs 09.12.2026: Trainer-Kampf. Ein gespeicherter Sieg hat Vorrang (auch vor dem Tageslimit,
	-- die Trainer-Belohnung gibt es trotzdem).
	local trainer = session.trainer
	if trainer ~= nil and reason ~= EndReason.Aborted then
		local trainerInfo = rewards.trainer
		if won == true and type(trainerInfo) == "table" and trainerInfo.recorded == true then
			local lastAge = trainer.age == Eggs.ageOrder[#Eggs.ageOrder]
			local key = if trainer.kind ~= "Boss" then "trainerWon" elseif lastAge then "trainerFinalBossWon" else "trainerBossWon"
			message = text(key, trainer.name)
		elseif won ~= true and message == nil then
			message = text("trainerLost", trainer.name)
		end
	end

	if event ~= nil and type(rewards.message) == "string" then
		message = rewards.message
	end

	release(session, participant)
	send(R.Ended, player, {
		battleId = session.id,
		mode = session.mode,
		eventBoss = if event ~= nil then session.bossId else nil,
		reason = reason,
		winnerSide = battle.winnerSide or 0,
		yourSide = participant.side,
		won = won == true,
		forfeited = participant.forfeited,
		afk = participant.afk == true,
		duration = math.floor(battle.elapsed + 0.5),
		message = message,
		victoryAnimation = session.victoryAnimation,
		rewards = rewards,
		stats = table.clone(participant.unit.stats),
		-- Eier statt Packs 09.12.2026: nur im Modus "Trainer" (Einzelheiten in rewards.trainer)
		trainerId = if trainer ~= nil then trainer.id else nil,
	})
end

-- A knocked-out teammate is still in the party. A player who left is not.
local function raidHasParty(session: any): boolean
	local count = 0
	for _, member in session.participants do
		if not member.gone and not member.forfeited and isPresent(member.player) then
			count += 1
		end
	end
	return count >= (if session.event ~= nil then 1 else 2) -- 21.12.2026: Event-Boss auch allein
end

--- Der Kampf ist entschieden (oder abgebrochen): alle abschliessen, Signal BattleEnded.
local function finishSession(session: any)
	if session.finished then
		return
	end
	session.finished = true
	sessions[session.id] = nil
	-- Also cover a disconnect between the final engine tick and settlement.
	if session.mode == MODE_RAID and not raidHasParty(session) then
		session.battle.winnerSide = 0
		session.battle.endReason = EndReason.Aborted
	end
	flush(session) -- letzte Ereignisse vor dem Ergebnis
	if session.age ~= nil and session.arenaHooked == true then
		arenaHook(session.age, false, nil)
	end

	local battle = session.battle
	local winnerSide: number = battle.winnerSide or 0
	local reason: string = battle.endReason or EndReason.Aborted

	-- Fehler-Runde 07.12.2026: "Kein Tippen" zählt wie Aufgabe (Config.Battle.afk). Normalangriffe laufen
	-- von selbst, darum kann auch ein untätiger Spieler gewinnen. Bis 19.12.2026 bekam er dann die Niederlage.
	-- Im 1v1 gewinnt dann der Gegner, falls der getippt hat (wie bei Aufgabe: Config.Battle.forfeitReward).
	local afkRule = BattleConfig.afk
	if type(afkRule) == "table" and winnerSide ~= 0 and (tonumber(battle.elapsed) or 0) >= (tonumber(afkRule.minBattleSeconds) or 0) then
		local minInputs = tonumber(afkRule.minInputs) or 1
		for _, participant in session.participants do
			-- 19.12.2026 (Wunsch des Nutzers): Wer gewinnt, gewinnt auch ohne Tippen, mit Belohnung. "Kein Tippen" zählt nur
			-- noch bei einer Niederlage als Aufgabe. Ausnahme Boss-Raid mit mehreren Spielern: untätig mitziehen lassen
			-- zählt weiter nicht.
			local idleWin = participant.side == winnerSide and (session.mode ~= MODE_RAID or #session.participants <= 1)
			if not idleWin and not participant.settled and not participant.forfeited and (participant.inputs or 0) < minInputs then
				participant.afk = true
				participant.forfeited = true
			end
		end
		if session.mode ~= MODE_RAID then
			-- 10.12.2026: Nur umdrehen, wenn auf der Siegerseite ein SPIELER steht. Ein Bot/Trainer ist kein
			-- Teilnehmer und tippt nie; vorher galt er als "untätig", und wer gegen den Trainer verlor, gewann.
			local winnerHuman, winnerActive, otherActive = false, false, false
			for _, participant in session.participants do
				if participant.side == winnerSide then
					winnerHuman = true
				end
				if not participant.forfeited then
					if participant.side == winnerSide then
						winnerActive = true
					else
						otherActive = true
					end
				end
			end
			if winnerHuman and not winnerActive and otherActive then
				winnerSide = 3 - winnerSide
				battle.winnerSide = winnerSide
			end
		end
	end

	if session.mode == MODE_RAID and winnerSide == 1 then
		for _, member in session.participants do
			if not member.settled and (member.unit.stats.damage or 0) <= 0 then
				member.afk = true
				member.forfeited = true
			end
		end
	end

	local winners: { Player } = {}
	local losers: { Player } = {}
	local summary: { any } = {}
	local outcomes: { [any]: boolean } = {}
	for _, participant in session.participants do
		if winnerSide ~= 0 then
			local won = participant.side == winnerSide and not participant.forfeited
			outcomes[participant] = won
			table.insert(if won then winners else losers, participant.player)
		end
		table.insert(summary, {
			player = participant.player,
			userId = participant.userId,
			side = participant.side,
			won = outcomes[participant] == true,
			forfeited = participant.forfeited,
			afk = participant.afk == true,
		})
	end
	session.victoryAnimation = victoryAnimationOf(winners[1])

	for _, participant in session.participants do
		settle(session, participant, outcomes[participant], reason)
	end
	-- Zuschauen 10.12.2026: Ende an alle anderen, Platz freigeben
	spectateAll(session, "end", session.id, { winnerSide = winnerSide })
	releaseStage(session)

	BattleService.BattleEnded:Fire(session.id, {
		battleId = session.id,
		mode = session.mode,
		reason = reason,
		winnerSide = winnerSide,
		duration = battle.elapsed,
		rewards = session.modeDef.rewards == true and winnerSide ~= 0,
		winners = winners,
		losers = losers,
		participants = summary,
	})
end

--[[
	Ein Spieler gibt auf oder verlässt das Spiel. Seine Dinos gelten als K.O.
	1v1: der Gegner gewinnt sofort (Belohnung nur nach Config.Battle.forfeitReward). Raid: der Kampf läuft nur mit mindestens zwei übrigen Spielern weiter,
	dieser Spieler ist sofort draussen und bekommt die Niederlage.
]]
local function removeParticipant(session: any, participant: any)
	if session.finished or participant.gone then
		return
	end
	participant.forfeited = true
	local battle = session.battle
	if session.mode == MODE_RAID and not raidHasParty(session) then
		Engine.abort(battle)
		finishSession(session)
		return
	end
	Engine.removeUnit(battle, participant.unit, Rules.now())
	if battle.ended then
		finishSession(session)
		return
	end
	settle(session, participant, false, EndReason.Forfeit)
end

---------------------------------------------------------------------------
-- Makro-Schutz
---------------------------------------------------------------------------

--- Auffällige Eingaben: Bewertungen dieses Spielers sind eine Zeit lang begrenzt (auch im nächsten Kampf).
local function flagParticipant(participant: any)
	local antiCheat = BattleConfig.antiCheat
	flaggedUntil[participant.userId] = os.clock() + antiCheat.flagSeconds
	Engine.setRatingCap(participant.unit, BattleConfig.getRatingIndex(antiCheat.capRatingId))
	Combo.resetTracker(participant.tapTracker)
	Combo.resetTracker(participant.blockTracker)
	participant.anomalies = 0
	warn(`[Battle] Auffällige Eingaben von {participant.name} ({participant.userId}): Bewertungen sind {antiCheat.flagSeconds} s lang begrenzt.`)
end

--- Unmögliche Meldung (Tipp vor dem Erscheinen, Zeit in der Zukunft …).
local function addAnomaly(participant: any)
	participant.anomalies += 1
	if participant.anomalies > BattleConfig.antiCheat.maxAnomaliesPerBattle then
		flagParticipant(participant)
	end
end

---------------------------------------------------------------------------
-- Vertrag
---------------------------------------------------------------------------

--- true, solange der Spieler in einem Kampf ist (ab dem Anlegen, auch im Countdown). Wartet nie.
function BattleService.isInBattle(player: Player): boolean
	if typeof(player) ~= "Instance" then
		return false
	end
	return sessionByPlayer[player] ~= nil or player:GetAttribute("InBossRaid") == true
end

--- Team-Prüfung wie beim Kampfstart. Rückgabe: (true) oder (false, Fehlercode, deutscher Text).
function BattleService.checkTeam(player: Player): (boolean, string?, string?)
	if not isPlayer(player) then
		return false, "invalidArgument", text("invalidArgument")
	end
	local uids, _, code, message = checkTeam(player)
	return uids ~= nil, code, message
end

--- Eine Seite aus spec.sides als Liste lesen (ein einzelner Spieler oder eine einzelne
--- Bot-Beschreibung ohne Liste drumherum ist auch erlaubt). nil = ungültig.
local function toEntryList(rawSide: any): { any }?
	if rawSide == nil then
		return {}
	end
	if typeof(rawSide) == "Instance" then
		return { rawSide }
	end
	if type(rawSide) ~= "table" then
		return nil
	end
	if rawSide[1] == nil and next(rawSide) ~= nil then
		return { rawSide }
	end
	return rawSide
end

--[[
	Legt einen Kampf an (siehe Kopfkommentar). Wartet nicht.
	Rückgabe: battleId oder (nil, Fehlercode, deutscher Text, Spieler, an dem es lag).
	Den Spielern schickt diese Funktion bei einem Fehler NICHTS: das macht der Aufrufer.
]]
function BattleService.startBattle(spec: any): (number?, string?, string?, Player?)
	if closing or not initialized then
		return nil, "startFailed", text("startFailed"), nil
	end
	if type(spec) ~= "table" or type(spec.sides) ~= "table" then
		return nil, "invalidArgument", text("invalidArgument"), nil
	end
	local modeKey = BattleConfig.resolveMode(spec.mode)
	if modeKey == nil then
		return nil, "invalidMode", text("invalidMode"), nil
	end
	local modeDef = BattleConfig.modes[modeKey]
	local isRaid = modeKey == MODE_RAID

	-- 1. Teilnehmer lesen.
	local entries: { { any } } = { {}, {} }
	local players: { Player } = {}
	for sideIndex = 1, 2 do
		local list = toEntryList(spec.sides[sideIndex])
		if list == nil then
			return nil, "invalidArgument", text("invalidArgument"), nil
		end
		for _, raw in list do
			if typeof(raw) == "Instance" then
				if not raw:IsA("Player") or table.find(players, raw) ~= nil then
					return nil, "invalidArgument", text("invalidArgument"), nil
				end
				table.insert(players, raw)
				table.insert(entries[sideIndex], { player = raw })
			elseif type(raw) == "table" then
				table.insert(entries[sideIndex], { bot = raw })
			else
				return nil, "invalidArgument", text("invalidArgument"), nil
			end
		end
	end

	local bossDef: any = nil
	if isRaid then
		-- Seite 1 = nur Spieler, Seite 2 = der Boss (stellt der Dienst).
		local raid = BattleConfig.bossRaid
		if #players < (if spec.event ~= nil then 1 else math.max(2, raid.minPlayers)) or #players > math.min(4, raid.maxPlayers)
			or #entries[1] ~= #players or #entries[2] > 1 or (#entries[2] == 1 and entries[2][1].player) then
			return nil, "raidPlayerCount", text("raidPlayerCount", raid.minPlayers, raid.maxPlayers), nil
		end
		local bossId = spec.bossId
		local bossEntry = entries[2][1]
		if bossId == nil and bossEntry ~= nil and bossEntry.bot ~= nil then
			bossId = bossEntry.bot.boss
		end
		if bossId ~= nil then
			bossDef = BattleConfig.getBoss(bossId)
			if bossDef == nil or (bossDef.event == true) ~= (spec.event ~= nil) then
				return nil, "raidNoBoss", text("raidNoBoss"), nil
			end
		end
	elseif #entries[1] ~= 1 or #entries[2] ~= 1 or #players < 1 then
		-- 1v1: genau ein Teilnehmer pro Seite, mindestens einer davon ein Spieler.
		return nil, "invalidArgument", text("invalidArgument"), nil
	end

	-- 2. Spieler und Teams prüfen (noch ohne Nebenwirkung).
	local only = if spec.event ~= nil then spec.event.world else nil -- Event-Boss: "dino" oder "dragon"
	local teams, code, message, culprit = validatePlayers(players, isRaid, only)
	if teams == nil then
		return nil, code, message, culprit
	end

	-- 3. Laufende Handel abbrechen (Handelsfenster offen). Danach alles nochmals prüfen: ein Handel,
	--    der schon ausgeführt wird, lässt sich nicht abbrechen (cancelTrade = false, isTrading = true).
	for _, player in players do
		callService("TradeService", "cancelTrade", false, player)
	end
	teams, code, message, culprit = validatePlayers(players, isRaid, only)
	if teams == nil then
		return nil, code, message, culprit
	end
	for _, player in players do
		if callService("TradeService", "isTrading", false, player) == true then
			return nil, "tradeBusy", text("tradeBusy"), player
		end
	end

	-- 4. Einheiten für die Engine bauen.
	local rng = Random.new()
	local arenas = Balance.Battle.arenaTypes
	local arena: string = arenas[rng:NextInteger(1, #arenas)]
	local sideSpecs: { any } = { { units = {} }, { units = {} } }
	local playerSpecs: { any } = {}
	-- 21.12.2026 Event-Boss: alle so stark wie der Stärkste der Gruppe, der Boss richtet sich danach
	local eventReference: { any }?, eventDps: number? = nil, nil
	if spec.event ~= nil and bossDef ~= nil then
		local list = {}
		for _, player in players do
			table.insert(list, teams[player].specs)
		end
		eventReference, eventDps = Fighters.levelParty(list, BattleConfig.teamSize)
	end
	for _, player in players do
		for _, fighterSpec in teams[player].specs do
			table.insert(playerSpecs, fighterSpec)
		end
	end

	for sideIndex = 1, 2 do
		for _, entry in entries[sideIndex] do
			if entry.player ~= nil then
				local player: Player = entry.player
				table.insert(sideSpecs[sideIndex].units, {
					controller = {
						kind = "player",
						name = player.DisplayName,
						userId = player.UserId,
						player = player,
					},
					fighters = teams[player].specs,
					-- Welle D 08.12.2026: Rebirth-Traits der Einheit (Engine klemmt zusätzlich)
					traits = teams[player].traits,
				})
			elseif not isRaid then
				local description = entry.bot
				local opponent = entries[3 - sideIndex][1]
				local reference: { any }? = nil
				if opponent ~= nil and opponent.player ~= nil then
					reference = teams[opponent.player].specs
				end
				local fighters = buildBotFighters(description, reference, rng)
				if fighters == nil then
					return nil, "invalidArgument", text("invalidArgument"), nil
				end
				table.insert(sideSpecs[sideIndex].units, {
					controller = Bot.controller(botSkill(description, rng), botName(description, rng)),
					fighters = fighters,
				})
			end
		end
	end
	if isRaid then
		if bossDef == nil then
			local bosses = BattleConfig.bossRaid.bosses
			bossDef = bosses[rng:NextInteger(1, #bosses)]
		end
		local bossSpec: any = Fighters.boss(bossDef, eventReference or playerSpecs, #players, eventDps)
		if eventReference ~= nil then
			-- EIN Lebensbalken für alle Gruppen: jede Gruppe sieht das Leben des ganzen Server-Kampfs
			bossSpec.stats.hp = math.floor(bossSpec.stats.hp / math.clamp(tonumber(spec.event.weight) or 1, 0.01, 1) + 0.5)
		end
		table.insert(sideSpecs[2].units, {
			controller = Bot.controller(bossDef.skill, bossDef.displayName),
			fighters = { bossSpec },
			aoeSpecial = true,
		})
	end

	-- 5. Kampf anlegen. Die Engine meldet Ereignisse in die Postfächer der Teilnehmer.
	local session: any = {
		id = 0,
		mode = modeKey,
		modeDef = modeDef,
		bossId = if isRaid then bossDef.id else nil,
		raidId = if isRaid then game:GetService("HttpService"):GenerateGUID(false) else nil,
		event = if isRaid then spec.event else nil, -- 21.12.2026: { weight, settle(player, info) -> Zusatz } (Event-Boss)
		arena = arena,
		startAt = Rules.now() + BattleConfig.startCountdownSeconds,
		battle = nil,
		participants = {},
		participantByRef = {},
		participantByPlayer = {},
		finished = false,
		victoryAnimation = nil,
		-- Eier statt Packs 09.12.2026: { age, step, id, kind, name } nur im Modus "Trainer" (spec.trainer)
		trainer = if modeKey == MODE_TRAINER and type(spec.trainer) == "table"
			then {
				age = spec.trainer.age,
				step = spec.trainer.step,
				id = spec.trainer.id,
				kind = spec.trainer.kind,
				name = spec.trainer.name,
				-- 13.12.2026: Wiederholung eines besiegten Kampfs (onStartTrainer) – keine Einmal-Belohnung
				replay = spec.trainer.replay == true,
				dragon = spec.trainer.dragon == true, -- 20.12.2026: Trainer der Drachenwelt
			}
			else nil,
		arenaHooked = false,
		-- Zuschauen 10.12.2026: öffentliche Ereignisse für alle anderen, Ort in der Map-Arena (claimStage)
		spectatorOutbox = {},
		age = nil :: string?,
		stage = nil :: any,
		stageIndex = nil :: number?,
	}
	local okEngine, battle = pcall(Engine.new, {
		mode = modeKey,
		arena = arena,
		rng = rng,
		enrageStart = if bossDef ~= nil then bossDef.enrageSeconds else nil,
		emit = function(event: { any })
			for _, participant in session.participants do
				if not participant.gone then
					table.insert(participant.outbox, event)
				end
			end
			-- Zuschauen 10.12.2026: öffentliche Ereignisse auch für die Zuschauer
			table.insert(session.spectatorOutbox, event)
		end,
		emitPrivate = function(unit: any, event: { any })
			local participant = session.participantByRef[unit.ref]
			if participant ~= nil and not participant.gone then
				table.insert(participant.outbox, event)
			end
		end,
		sides = sideSpecs,
	})
	if not okEngine then
		warn(`[Battle] Kampf konnte nicht angelegt werden: {tostring(battle)}`)
		return nil, "startFailed", text("startFailed"), nil
	end

	-- 6. Ab hier kann nichts mehr scheitern: Kampf eintragen, Spieler markieren, Clients informieren.
	nextBattleId += 1
	local battleId = nextBattleId
	session.id = battleId
	session.battle = battle

	local antiCheat = BattleConfig.antiCheat
	for _, unit in battle.units do
		local controller = unit.controller
		if controller.kind == "player" then
			local player: Player = controller.player
			local participant = {
				player = player,
				userId = player.UserId,
				name = player.Name,
				unit = unit,
				side = unit.side,
				uids = teams[player].uids,
				outbox = {},
				gone = false,
				settled = false,
				forfeited = false,
				-- Fehler-Runde 07.12.2026: angenommene Eingaben (Tipp, Block, Super) für Config.Battle.afk.
				inputs = 0,
				afk = false,
				anomalies = 0,
				tapTracker = Combo.newTracker(antiCheat.sampleSize),
				blockTracker = Combo.newTracker(antiCheat.sampleSize),
			}
			table.insert(session.participants, participant)
			session.participantByRef[unit.ref] = participant
			session.participantByPlayer[player] = participant

			-- 13.12.2026 (Wunsch des Nutzers): erster Kampf im Tutorial = Kampf-Training. Super lädt schneller,
			-- der Client zeigt Angriff, Blocken und Super Schritt für Schritt (Battle.Started coach = true).
			local coachConfig = TutorialConfig.battleCoach
			if modeKey == MODE_TRAINER and type(coachConfig) == "table" and coachConfig.enabled ~= false
				and callService("TutorialService", "needsBattleCoach", false, player) == true then -- 19.12.2026: auch nach «Überspringen»
				participant.coach = true
				Engine.setSuperGain(unit, tonumber(coachConfig.superChargeMultiplier) or 1)
			end

			local flagEnd = flaggedUntil[player.UserId]
			if flagEnd ~= nil then
				if flagEnd > os.clock() then
					Engine.setRatingCap(unit, BattleConfig.getRatingIndex(antiCheat.capRatingId))
				else
					flaggedUntil[player.UserId] = nil
				end
			end
		end
	end

	sessions[battleId] = session
	for _, participant in session.participants do
		sessionByPlayer[participant.player] = session
		setInBattle(participant.player, true)
	end
	for _, participant in session.participants do
		leaveWaiting(participant.player)
	end
	-- Zuschauen 10.12.2026: Platz in der Map-Arena, dann Teilnehmer und Zuschauer informieren
	claimStage(session, battleId)
	for _, participant in session.participants do
		send(R.Started, participant.player, buildInfo(session, participant))
	end
	local okSpectate, spectateInfo = pcall(buildSpectatorInfo, session)
	if okSpectate then
		spectateAll(session, "start", spectateInfo)
	end

	-- Zuschauen 10.12.2026: Flutlicht für jeden Kampf in der Arena (vorher nur Trainer)
	if session.age ~= nil and session.private ~= true then
		session.arenaHooked = true
		arenaHook(session.age, true, arena)
	end

	BattleService.BattleStarted:Fire(battleId, {
		battleId = battleId,
		mode = modeKey,
		players = table.clone(players),
	})
	return battleId, nil, nil, nil
end

--- 21.12.2026 Event-Boss: Leben des Bosses in einem Kampf (nil = Kampf vorbei). players = noch anwesend.
function BattleService.eventBossState(battleId: number): { hp: number, maxHp: number, players: number }?
	local session = sessions[battleId]
	if session == nil or session.event == nil or session.finished then
		return nil
	end
	local fighter = session.battle.sides[2].units[1].fighters[1]
	local players = 0
	for _, member in session.participants do
		if not member.gone and not member.forfeited and isPresent(member.player) then
			players += 1
		end
	end
	return { hp = fighter.hp, maxHp = fighter.maxHp, players = players }
end

--- Schaden der anderen Gruppen am gemeinsamen Boss. Bei 0 HP endet der Kampf sofort als Sieg.
function BattleService.hurtEventBoss(battleId: number, amount: number)
	local session = sessions[battleId]
	if session == nil or session.event == nil or session.finished or not session.battle.started then
		return
	end
	local battle = session.battle
	Engine.allyDamage(battle, battle.sides[2].units[1], amount, Rules.now())
	if battle.ended then
		finishSession(session)
	end
end

---------------------------------------------------------------------------
-- Takt: Kämpfe rechnen, Suche, Einladungen, Warteraum
---------------------------------------------------------------------------

local function stepSession(session: any, dt: number, now: number)
	local battle = session.battle
	if not battle.started then
		if now < session.startAt then
			return
		end
		Engine.start(battle, now)
	end
	Engine.step(battle, dt, now)
end

--- startBattle mit Fehlerschutz (ein unerwarteter Fehler darf den Takt nicht anhalten).
local function tryStart(spec: any): (number?, string?, string?, Player?)
	local ok, battleId, code, message, culprit = pcall(BattleService.startBattle, spec)
	if not ok then
		warn(`[Battle] startBattle fehlgeschlagen: {tostring(battleId)}`)
		return nil, "internalError", text("internalError"), nil
	end
	return battleId, code, message, culprit
end

local function processInvites()
	local now = os.clock()
	local expired: { any } = {}
	for _, invite in invites do
		if now >= invite.expiresClock then
			table.insert(expired, invite)
		end
	end
	for _, invite in expired do
		closeInvite(invite, "inviteExpired")
	end
end

--- Raid startet, wenn der Countdown abgelaufen ist oder der Warteraum voll ist.
local function processRaidLobby()
	local raid = BattleConfig.bossRaid
	local count = #raidLobby.players
	if count < raid.minPlayers then
		return
	end
	local startsClock = raidLobby.startsClock
	if count < raid.maxPlayers and (startsClock == nil or os.clock() < startsClock) then
		return
	end
	local members = table.clone(raidLobby.players)
	local battleId, code, message, culprit = tryStart({ mode = MODE_RAID, sides = { members } })
	if battleId ~= nil then
		return -- startBattle hat alle aus dem Warteraum genommen
	end
	-- Wer den Start verhindert, fliegt aus dem Warteraum; für die anderen beginnt der Countdown neu.
	local dropped: Player = culprit or members[1]
	raidLobby.startsClock = nil
	raidLobby.startsAt = nil
	removeFromRaidLobby(dropped)
	notify(dropped, code or "startFailed", message)
end

local function tick(dt: number)
	local now = Rules.now()
	local stepDt = math.min(dt, BattleConfig.maxStepSeconds)

	-- Kopie: während des Rechnens können Kämpfe enden und (über BattleEnded) neue entstehen.
	local running: { any } = {}
	for _, session in sessions do
		table.insert(running, session)
	end
	for _, session in running do
		if not session.finished then
			local ok, err = pcall(stepSession, session, stepDt, now)
			if not ok then
				warn(`[Battle] Fehler in Kampf {session.id}: {tostring(err)}. Der Kampf wird abgebrochen.`)
				Engine.abort(session.battle)
			end
			if session.battle.ended then
				finishSession(session)
			else
				flush(session)
			end
		end
	end

	if closing then
		return
	end
	processInvites()
	processRaidLobby()
end

---------------------------------------------------------------------------
-- Eingaben im Kampf (Client -> Server)
---------------------------------------------------------------------------

--- Kampf und Teilnehmer zu einer Eingabe. nil, wenn der Spieler nicht (mehr) in diesem Kampf ist.
local function getContext(player: Player, battleId: any): (any, any)
	local session = sessionByPlayer[player]
	if session == nil or session.finished or session.id ~= battleId then
		return nil, nil
	end
	local participant = session.participantByPlayer[player]
	if participant == nil or participant.gone then
		return nil, nil
	end
	return session, participant
end

--- Kreis angetippt. tapTime = Server-Zeit auf dem Client im Moment des Tipps.
local function onTap(player: Player, battleId: any, patternId: any, circleIndex: any, tapTime: any)
	if not Net.rateLimit(player, "Battle.Tap", BattleConfig.rateLimits.tap) then
		return
	end
	local session, participant = getContext(player, battleId)
	if session == nil or not isFiniteNumber(patternId) or not isFiniteNumber(circleIndex) then
		return
	end
	local battle = session.battle
	if not battle.started or battle.ended then
		return
	end
	local now = Rules.now()
	local effective, impossible = Combo.effectiveTime(tapTime, now, getPing(player))
	local rating, offset, tooEarly = Engine.tap(battle, participant.unit, patternId, circleIndex, effective, now)
	if rating ~= nil and not impossible and not tooEarly then
		participant.inputs += 1
	end
	if impossible or tooEarly then
		addAnomaly(participant)
	end
	if rating ~= nil and offset ~= nil and rating ~= Rules.RATING_MISSED then
		local antiCheat = BattleConfig.antiCheat
		Combo.track(participant.tapTracker, offset)
		if Combo.isInhuman(participant.tapTracker, antiCheat.minSamples, antiCheat.minStdDevSeconds) then
			flagParticipant(participant)
		end
	end
end

--- Block gedrückt. pressTime = Server-Zeit auf dem Client im Moment der Eingabe.
local function onBlock(player: Player, battleId: any, pressTime: any)
	if not Net.rateLimit(player, "Battle.Block", BattleConfig.rateLimits.block) then
		return
	end
	local session, participant = getContext(player, battleId)
	if session == nil then
		return
	end
	local battle = session.battle
	if not battle.started or battle.ended then
		return
	end
	local now = Rules.now()
	local effective, impossible = Combo.effectiveTime(pressTime, now, getPing(player))
	local code, offset = Engine.block(battle, participant.unit, effective, now)
	if code ~= nil and code ~= Events.BlockCode.Locked and not impossible then
		participant.inputs += 1
	end
	if impossible then
		addAnomaly(participant)
	end
	if code == Events.BlockCode.Ok and offset ~= nil then
		local antiCheat = BattleConfig.antiCheat
		Combo.track(participant.blockTracker, offset)
		if Combo.isInhuman(participant.blockTracker, antiCheat.blockMinSamples, antiCheat.minStdDevSeconds) then
			flagParticipant(participant)
		end
	end
end

--- Super-Fähigkeit auslösen. Ob die Leiste voll ist, prüft die Engine.
local function onSuper(player: Player, battleId: any)
	if not Net.rateLimit(player, "Battle.Super", BattleConfig.rateLimits.super) then
		return
	end
	local session, participant = getContext(player, battleId)
	if session == nil then
		return
	end
	if Engine.useSuper(session.battle, participant.unit, Rules.now()) then
		participant.inputs += 1
	end
end

--- Aufgeben: der Gegner gewinnt. Die kurze Sperre für die Suche setzt MatchmakingService (BattleEnded,
--- participant.forfeited, Config.Battle.forfeit.requeueCooldownSeconds).
local function onForfeit(player: Player, battleId: any)
	if not Net.rateLimit(player, "Battle.Forfeit", BattleConfig.rateLimits.lobby) then
		return
	end
	local session, participant = getContext(player, battleId)
	if session == nil then
		return
	end
	removeParticipant(session, participant)
end

---------------------------------------------------------------------------
-- Anfragen ausserhalb des Kampfes (RemoteFunctions)
---------------------------------------------------------------------------

local function onGetState(player: Player): { [string]: any }
	local result: { [string]: any } = {
		ok = true,
		inBattle = false,
		-- Agent 24: die 1v1-Suche führt MatchmakingService.
		searching = callService("MatchmakingService", "isSearching", false, player) == true,
		inRaidLobby = table.find(raidLobby.players, player) ~= nil,
		team = {},
	}
	local profile = Data.getProfile(player)
	if profile ~= nil and type(profile.team) == "table" then
		result.team = table.clone(profile.team)
	end
	local session = sessionByPlayer[player]
	if session ~= nil then
		local participant = session.participantByPlayer[player]
		if participant ~= nil and not participant.gone then
			result.inBattle = true
			result.battle = buildInfo(session, participant)
		end
	end
	local uids, _, code, message = checkTeam(player)
	result.teamOk = uids ~= nil
	result.teamCode = code
	result.teamMessage = message
	result.invitesEnabled = invitesEnabled(player)
	return result
end

local TEAM_ERROR_CODES: { [string]: string } = {
	notLoaded = "notLoaded",
	notOwned = "teamNotOwned",
	inTrade = "teamDinoInTrade",
	vaultLocked = "teamDinoVaulted",
	inPark = "teamNotOwned",
	duplicate = "teamDuplicate",
	tooMany = "teamTooMany",
}

--- Team-Auswahl: 0 bis teamSize eigene Dinos, Reihenfolge = Reihenfolge im Kampf.
local function onSetTeam(player: Player, uids: any): { [string]: any }
	local size: number = BattleConfig.teamSize
	if sessionByPlayer[player] ~= nil or player:GetAttribute("InBossRaid") then
		return failure("teamLockedInBattle")
	end
	if not Data.isLoaded(player) then
		return failure("notLoaded")
	end
	if type(uids) ~= "table" then
		return failure("invalidArgument")
	end
	if #uids > size then
		return failure("teamTooMany", size)
	end
	if #uids == 0 and next(uids) ~= nil then
		return failure("invalidArgument") -- keine Liste
	end
	local list: { string } = {}
	for index = 1, #uids do
		local uid = uids[index]
		if type(uid) ~= "string" then
			return failure("invalidArgument")
		end
		if table.find(list, uid) ~= nil then
			return failure("teamDuplicate")
		end
		list[index] = uid
	end
	if isTradeBusy(player) or callService("TradeService", "isTrading", false, player) == true then
		return failure("teamLockedInTrade")
	end
	if sessionByPlayer[player] ~= nil or player:GetAttribute("InBossRaid") then
		return failure("teamLockedInBattle")
	end
	local ok, err = Data.setTeam(player, list)
	if not ok then
		return failure(TEAM_ERROR_CODES[err or ""] or "invalidArgument", size)
	end
	local teamUids, _, code, message = checkTeam(player)
	return success({
		team = list,
		message = text("teamSaved"),
		teamOk = teamUids ~= nil,
		teamCode = code,
		teamMessage = message,
	})
end

--[[
	Eier statt Packs 09.12.2026: Remote StartTrainer(age, step, uids?) – Trainer-/Boss-Kampf eines Zeitalters.
	Alle Absagen kommen als Notice { code, message }. Prüft alles ohne Warten, dann startBattle (prüft Team,
	Kampf und Handel nochmals). Bot = Config/Trainers.luau (festes Team, skill, Name).
]]
local function onStartTrainer(player: Player, age: any, step: any, uids: any)
	if not Net.rateLimit(player, "Battle." .. REMOTE_START_TRAINER, BattleConfig.rateLimits.lobby) then
		notify(player, "rateLimited")
		return
	end
	if type(age) ~= "string" or table.find(Eggs.ageOrder, age) == nil or type(step) ~= "number" or step ~= step then
		notify(player, "trainerUnknown")
		return
	end
	local fight = Trainers.get(age, math.floor(step))
	if fight == nil or fight.step ~= step then
		notify(player, "trainerUnknown")
		return
	end
	local profile = Data.getProfile(player)
	if profile == nil then
		notify(player, "notLoaded")
		return
	end
	if sessionByPlayer[player] ~= nil or player:GetAttribute("InBossRaid") then
		notify(player, "alreadyInBattle")
		return
	end
	if isTradeBusy(player) or callService("TradeService", "isTrading", false, player) == true then
		notify(player, "trainerBusyTrade")
		return
	end
	if callService("DrawService", "isDrawing", false, player) == true then
		notify(player, "trainerBusyDraw")
		return
	end
	-- 20.12.2026 (Wunsch des Nutzers): Drachenwelt = dieselben Kämpfe, im Verhältnis gleich stark (× Dragons.powerFactor),
	-- mit eigenem Fortschritt. Wirkt nur mit Config/Dragons.live.
	local dragon = Dragons.isActive(player)
	fight = Trainers.view(fight, dragon)
	local progress = Dragons.progressFor(player, profile)
	if not Eggs.isAgeOpen(progress, age) then
		notify(player, "trainerAgeLocked")
		return
	end
	-- 13.12.2026 (Wunsch des Nutzers: "alle Trainer und alle Bosse nochmal besiegen können"): besiegte Kämpfe
	-- dürfen wiederholt werden (replay). Gesperrt bleibt nur, was nach dem nächsten offenen Kampf kommt.
	-- Eine Wiederholung zählt nicht als Fortschritt und gibt keine Einmal-Belohnung (grantTrainer), nur die
	-- normale Sieg-Belohnung des Kampfs.
	local nextStep = Eggs.nextFight(progress, age)
	local replay = Eggs.stepOf(progress, age) >= step
	if not replay and step ~= nextStep then
		notify(player, "trainerNotNext")
		return
	end
	-- 13.12.2026 (Wunsch des Nutzers): Trainer und Bosse eines Zeitalters nur, wenn man in diesem Zeitalter ist
	-- (Spieler-Attribut "Age", MapService/Travel). Ohne Attribut (Karte läuft nicht): keine Sperre.
	local currentAge = player:GetAttribute("Age")
	if type(currentAge) == "string" and currentAge ~= age then
		notify(player, "trainerWrongAge", string.format(BattleConfig.getMessage("trainerWrongAge"), age))
		return
	end
	-- Optional: Team vorher setzen (wie SetTeam). Ohne Angabe gilt das gespeicherte Team.
	if uids ~= nil then
		local teamResult = onSetTeam(player, uids)
		if teamResult.ok ~= true then
			notify(player, teamResult.code or "invalidArgument", teamResult.message)
			return
		end
	end
	local team: { any } = {}
	local dragonTeam = false
	for _, dino in fight.team do
		dragonTeam = dragonTeam or dino.dragon == true
		table.insert(team, {
			dinoId = dino.dinoId,
			level = dino.level,
			variant = dino.variant or "None",
			fossilized = false,
			statScale = dino.statScale, -- 15.12.2026: Faktor je Dino (Trainers.fights)
			hpScale = dino.hpScale,
			damageScale = dino.damageScale,
		})
	end
	-- 13.12.2026: Trainer werden je Zeitalter und mit jedem Rebirth stärker (Config/Trainers.statScaleFor)
	local rebirths = if type(profile.rebirth) == "table" then profile.rebirth.count else 0
	local statScale = Trainers.statScaleFor(age, rebirths) * (if dragon and not dragonTeam then Dragons.powerFactor else 1) -- Drachen tragen den Faktor schon
	if dragon then
		statScale *= Dragons.trainerStrengthOf(age, fight.step)
	end
	local battleId, code, message = BattleService.startBattle({
		mode = MODE_TRAINER,
		sides = {
			{ player },
			{ { bot = true, name = fight.name, skill = fight.skill, team = team, statScale = statScale } },
		},
		trainer = { age = age, step = fight.step, id = fight.id, kind = fight.kind, name = fight.name, replay = replay, dragon = dragon },
	})
	if battleId == nil then
		notify(player, code or "startFailed", message)
		return
	end
	notify(player, "trainerStarted", text("trainerStarted", fight.name))
end

--- Remote JoinQueue: Die 1v1-Suche (versteckter Stärkewert, Bot nur als Ersatz) führt MatchmakingService.
--- Fehler-Runde C (V4): die Test-Warteschlange als Ersatz ist entfernt; fehlt der Dienst: "queueDisabled".
local function onJoinQueue(player: Player): { [string]: any }
	local matchmaking = getService("MatchmakingService")
	if matchmaking ~= nil and type(matchmaking.join) == "function" then
		return matchmaking.join(player, "Ranked")
	end
	return failure("queueDisabled")
end

--- Remote LeaveQueue: umgeleitet auf MatchmakingService (siehe onJoinQueue).
local function onLeaveQueue(player: Player): { [string]: any }
	local matchmaking = getService("MatchmakingService")
	if matchmaking ~= nil and type(matchmaking.leave) == "function" then
		return matchmaking.leave(player)
	end
	return failure("notQueued")
end

--- Freundeskampf anbieten (ohne Belohnung, Config.Battle.modes.Friendly). Ziel: ein Spieler auf
--- demselben Server.
local function onInviteFriend(player: Player, targetUserId: any): { [string]: any }
	if not isFiniteNumber(targetUserId) or targetUserId ~= math.floor(targetUserId) then
		return failure("invalidArgument")
	end
	if sessionByPlayer[player] ~= nil or player:GetAttribute("InBossRaid") then
		return failure("alreadyInBattle")
	end
	if invites[player] ~= nil then
		return failure("inviteAlreadySent")
	end
	local target = Players:GetPlayerByUserId(targetUserId)
	if target == nil then
		return failure("inviteTargetNotFound")
	end
	if target == player then
		return failure("inviteSelf")
	end
	if sessionByPlayer[target] ~= nil then
		return failure("inviteTargetBusy", target.DisplayName)
	end
	-- Fehler-Runde 07.12.2026: Einstellung "Kampf-Einladungen annehmen" des Ziels.
	if not invitesEnabled(target) then
		return failure("invitesDisabled", target.DisplayName)
	end
	-- Agent 35: Spam-Schutz, siehe inviteBlockedUntil.
	local blocked = inviteBlockedUntil[player]
	if blocked ~= nil then
		local blockedUntil = blocked[target.UserId]
		if blockedUntil ~= nil then
			if os.clock() < blockedUntil then
				return failure("inviteBlocked", target.DisplayName)
			end
			blocked[target.UserId] = nil
		end
	end
	local uids, _, code, message = checkTeam(player)
	if uids == nil then
		return { ok = false, code = code, message = message }
	end

	local timeout: number = BattleConfig.friendInvite.timeoutSeconds
	local invite = {
		from = player,
		to = target,
		expiresClock = os.clock() + timeout,
		expiresAt = Rules.now() + timeout,
	}
	invites[player] = invite
	send(R.InviteReceived, target, {
		fromUserId = player.UserId,
		fromName = player.DisplayName,
		expiresAt = invite.expiresAt,
	})
	return success({ message = text("inviteSent", target.DisplayName), expiresAt = invite.expiresAt })
end

local function onRespondInvite(player: Player, fromUserId: any, accept: any): { [string]: any }
	if not isFiniteNumber(fromUserId) or fromUserId ~= math.floor(fromUserId) then
		return failure("invalidArgument")
	end
	local from = Players:GetPlayerByUserId(fromUserId)
	local invite = if from ~= nil then invites[from] else nil
	if from == nil or invite == nil or invite.to ~= player then
		return failure("inviteNotFound")
	end
	if accept ~= true then
		closeInvite(invite, "inviteDeclined")
		return success()
	end

	invites[from] = nil
	local battleId, code, message, culprit = tryStart({
		mode = MODE_FRIENDLY,
		sides = { { from }, { player } },
	})
	if battleId ~= nil then
		return success({ battleId = battleId })
	end
	-- Jeder erfährt nur seinen eigenen Grund; dem anderen genügt "nicht gestartet".
	local failCode = code or "startFailed"
	local ownMessage = text("startFailed")
	local otherMessage = text("startFailed")
	if culprit == from then
		otherMessage = message or otherMessage
	else
		ownMessage = message or ownMessage
	end
	send(R.InviteClosed, from, {
		fromUserId = from.UserId,
		toUserId = player.UserId,
		code = failCode,
		message = otherMessage,
	})
	return { ok = false, code = failCode, message = ownMessage }
end

local function onCancelInvite(player: Player): { [string]: any }
	local invite = invites[player]
	if invite == nil then
		return failure("inviteNotFound")
	end
	closeInvite(invite, "inviteCancelled")
	return success()
end

local function onJoinRaid(player: Player): { [string]: any }
	local raid = BattleConfig.bossRaid
	if sessionByPlayer[player] ~= nil or player:GetAttribute("InBossRaid") then
		return failure("alreadyInBattle")
	end
	if table.find(raidLobby.players, player) ~= nil then
		return failure("raidAlreadyJoined")
	end
	if #raidLobby.players >= raid.maxPlayers then
		return failure("raidFull")
	end
	local uids, _, code, message = checkTeam(player, true)
	if uids == nil then
		return { ok = false, code = code, message = message }
	end
	if isTradeBusy(player) then
		return failure("tradeBusy")
	end

	leaveWaiting(player) -- nicht gleichzeitig in der 1v1-Suche
	table.insert(raidLobby.players, player)
	updateRaidCountdown()
	broadcastRaidLobby(nil)
	return success({ message = text("raidJoined") })
end

local function onLeaveRaid(player: Player): { [string]: any }
	if not removeFromRaidLobby(player) then
		return failure("raidNotJoined")
	end
	return success({ message = text("raidLeft") })
end

--- Siegesanimation wählen (Config.Battle.victoryAnimations).
local function onSetVictoryAnimation(player: Player, animationId: any): { [string]: any }
	if not isVictoryAnimation(animationId) then
		return failure("animationUnknown")
	end
	local ok, err = Data.setSetting(player, SETTING_VICTORY_ANIMATION, animationId)
	if not ok then
		return failure(if err == "notLoaded" then "notLoaded" else "unknown")
	end
	return success({ message = text("animationSaved"), victoryAnimation = animationId })
end

--- Fehler-Runde 07.12.2026: Einstellung "Kampf-Einladungen annehmen" (Einstellungen-Fenster).
--- Aus: offene Einladungen an diesen Spieler werden abgelehnt.
local function onSetInvitesEnabled(player: Player, enabled: any): { [string]: any }
	if type(enabled) ~= "boolean" then
		return failure("invalidArgument")
	end
	-- Standard (an) nicht speichern: spart einen Eintrag in profile.settings.
	local ok, err = Data.setSetting(player, BattleConfig.friendInvite.settingKey, if enabled then nil else false)
	if not ok then
		return failure(if err == "notLoaded" then "notLoaded" else "unknown")
	end
	if not enabled then
		local affected: { any } = {}
		for _, invite in invites do
			if invite.to == player then
				table.insert(affected, invite)
			end
		end
		for _, invite in affected do
			closeInvite(invite, "inviteDeclined")
		end
	end
	return success({ message = text(if enabled then "invitesOn" else "invitesOff"), invitesEnabled = enabled })
end

---------------------------------------------------------------------------
-- Spieler geht, Server fährt herunter
---------------------------------------------------------------------------

--[[
	Spieler verlässt das Spiel (PlayerRemoving) oder sein Spielstand wird freigegeben
	(Data.ProfileReleasing, letzte Gelegenheit für Änderungen). Wartet nicht: so wird die Niederlage
	noch verbucht, und der Gegner gewinnt (Belohnung nur nach Config.Battle.forfeitReward).
]]
local function handlePlayerGone(player: Player)
	removeFromRaidLobby(player)

	local affected: { any } = {}
	for _, invite in invites do
		if invite.from == player or invite.to == player then
			table.insert(affected, invite)
		end
	end
	for _, invite in affected do
		closeInvite(invite, if invite.from == player then "inviteCancelled" else "inviteTargetNotFound")
	end
	-- Agent 35: erst nach closeInvite leeren (closeInvite trägt den Gehenden noch einmal ein).
	inviteBlockedUntil[player] = nil

	local session = sessionByPlayer[player]
	if session ~= nil then
		local participant = session.participantByPlayer[player]
		if closing then
			-- Der Server fährt herunter: niemand hat "verlassen". Abbruch ohne Wertung.
			Engine.abort(session.battle)
			finishSession(session)
		elseif participant ~= nil then
			removeParticipant(session, participant)
		end
		-- Sicherheitsnetz: nach dem Verlassen ist niemand mehr "im Kampf".
		if sessionByPlayer[player] ~= nil then
			sessionByPlayer[player] = nil
			setInBattle(player, false)
		end
	end
end

--- Server fährt herunter: laufende Kämpfe ohne Wertung abbrechen (kein Sieg, keine Niederlage).
--- Wird über die BindToClose-Bindung am Dateianfang aufgerufen (`closing` ist dann schon true).
closeHandler = function()
	local running: { any } = {}
	for _, session in sessions do
		table.insert(running, session)
	end
	for _, session in running do
		Engine.abort(session.battle)
		finishSession(session)
	end
end

---------------------------------------------------------------------------
-- Remotes verbinden
---------------------------------------------------------------------------

local function bindFunction(name: string, limitKey: string, handler: (player: Player, ...any) -> any)
	local remote = Net.func(SYSTEM, name)
	local perSecond: number = BattleConfig.rateLimits[limitKey]
	remote.OnServerInvoke = function(player: Player, ...: any): any
		if not Net.rateLimit(player, "Battle." .. name, perSecond) then
			return failure("rateLimited")
		end
		local ok, result = pcall(handler, player, ...)
		if not ok then
			warn(`[Battle] Fehler in {name} (Spieler {player.Name}): {tostring(result)}`)
			return failure("internalError")
		end
		if type(result) ~= "table" then
			return failure("internalError")
		end
		return result
	end
end

local function bindEvent(name: string, handler: (player: Player, ...any) -> ())
	local remote = Net.event(SYSTEM, name)
	remote.OnServerEvent:Connect(function(player: Player, ...: any)
		local ok, err = pcall(handler, player, ...)
		if not ok then
			warn(`[Battle] Fehler in {name} (Spieler {player.Name}): {tostring(err)}`)
		end
	end)
end

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------

function BattleService:Init()
	if initialized then
		return
	end
	-- Load once before the lobby hands off its locks. No requires in reward settlement.
	RaidRewards = requireChild(script.Parent.RaidService, "Rewards")
	-- Remotes früh anlegen, damit der Client nicht auf sie warten muss.
	for _, name in R do
		remotes[name] = Net.event(SYSTEM, name)
	end
	for _, name in RF do
		Net.func(SYSTEM, name)
	end
	-- Eier statt Packs 09.12.2026: Trainer-Kampf (nicht in Shared.Battle.Events, darum hier)
	remotes[REMOTE_START_TRAINER] = Net.event(SYSTEM, REMOTE_START_TRAINER)
	-- Zuschauen 10.12.2026: Kämpfe in der Arena für alle anderen (Client: BattleUIController/init.luau, Abschnitt Zuschauen)
	remotes[REMOTE_SPECTATE] = Net.event(SYSTEM, REMOTE_SPECTATE)
	initialized = true
end

function BattleService:Start()
	if started then
		return
	end
	started = true
	if not initialized then
		BattleService:Init()
	end

	bindEvent(R.Tap, onTap)
	bindEvent(R.Block, onBlock)
	bindEvent(R.Super, onSuper)
	bindEvent(R.Forfeit, onForfeit)
	bindEvent(REMOTE_START_TRAINER, onStartTrainer) -- Eier statt Packs 09.12.2026

	bindFunction(RF.GetState, "query", onGetState)
	bindFunction(RF.SetTeam, "lobby", onSetTeam)
	bindFunction(RF.JoinQueue, "lobby", onJoinQueue)
	bindFunction(RF.LeaveQueue, "lobby", onLeaveQueue)
	bindFunction(RF.InviteFriend, "lobby", onInviteFriend)
	bindFunction(RF.RespondInvite, "lobby", onRespondInvite)
	bindFunction(RF.CancelInvite, "lobby", onCancelInvite)
	-- RaidService is the sole owner of boss parties. Reject legacy requests.
	bindFunction(RF.JoinRaid, "lobby", function() return failure("invalidArgument") end)
	bindFunction(RF.LeaveRaid, "lobby", onLeaveRaid)
	bindFunction(RF.SetVictoryAnimation, "lobby", onSetVictoryAnimation)
	bindFunction(RF.SetInvitesEnabled, "lobby", onSetInvitesEnabled)

	-- Attribut "InBattle" hat von Anfang an einen Wert (false), nicht erst nach dem ersten Kampf.
	for _, player in Players:GetPlayers() do
		if sessionByPlayer[player] == nil then
			setInBattle(player, false)
		end
	end
	Players.PlayerAdded:Connect(function(player: Player)
		if sessionByPlayer[player] == nil then
			setInBattle(player, false)
		end
		-- Zuschauen 10.12.2026: laufende Kämpfe gleich zeigen (der Client puffert, bis er bereit ist)
		task.delay(3, spectateRunning, player)
	end)
	Players.PlayerRemoving:Connect(handlePlayerGone)
	-- 20.12.2026: Rangpunkte fürs Kampf-Fenster (Attribut "RankPoints")
	Data.ProfileLoaded:Connect(pushRankPoints)
	for _, player in Players:GetPlayers() do
		task.spawn(pushRankPoints, player)
	end
	Data.ProfileReleasing:Connect(function(player: Player)
		handlePlayerGone(player)
	end)

	task.spawn(function()
		while true do
			local dt = task.wait(BattleConfig.tickSeconds)
			local ok, err = pcall(tick, dt)
			if not ok then
				warn(`[Battle] Fehler im Takt: {tostring(err)}`)
			end
		end
	end)
end

return BattleService
