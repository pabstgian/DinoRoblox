--!strict
--[[
	TutorialService – Neuer-Spieler-Weg auf dem Server. Doku: docs/systeme/Tutorial.md.
	Werte und Texte: src/shared/Config/Tutorial.luau (direkt per require, nicht in Config/init.luau).

	Der Fortschritt steht im Spielstand (profile.tutorial, nur über die Data-API geändert):
	    step       Anzahl erledigter Schritte (0 .. #Config.Tutorial.steps)
	    completed  true = fertig oder übersprungen. Danach ändert der Dienst nichts mehr (Abschluss einmalig).
	    flags      "finished" | "skipped" | "autoCompleted" (Config.Tutorial.flags)

	Der Client erkennt Fortschritt (Zieh-Ergebnis, Team, Kampfende) und meldet ihn (Advance). Der Server prüft
	jede Meldung am Spielstand:
	    - gültige Schritt-Nummer: ganze Zahl, 1 .. Anzahl Schritte
	    - nur vorwärts: grösser als der gespeicherte Schritt
	    - Bedingung erfüllt: Draw = mindestens 1 Dino, Team = volles Team, Battle = Kampf beendet
	    - nach dem Abschluss nichts mehr
	Zusätzlich holt der Server den Stand selbst nach (Spielstand geladen, Dinos/Team/Kampf geändert, Kampf
	beendet). So stimmt der Fortschritt auch, wenn eine Meldung des Clients fehlt, und alte Spielstände mit
	Kampferfahrung bekommen das Tutorial nie zu sehen ("autoCompleted").
	Das Tutorial vergibt nichts von Wert.

	REMOTES (System "Tutorial", über Shared.Net)
	    GetState  RemoteFunction  Client -> Server  ()              -> State
	    Advance   RemoteEvent     Client -> Server  (step: number)  Antwort als State (mit code)
	    Skip      RemoteEvent     Client -> Server  ()              Antwort als State (mit code)
	    State     RemoteEvent     Server -> Client  (State)         nach jeder Änderung, solange das Tutorial läuft
	    State = { ok, code?, enabled, step, stepCount, completed, skipped, dinoCount, teamCount, teamSize }

	VERTRAG FÜR ANDERE DIENSTE (mit Punkt aufrufen, wartet nie)
	    TutorialService.getState(player): State?
	    TutorialService.isActive(player): boolean
	    TutorialService.getFirstBattleSettings(player): { enabled, botWaitSeconds, strengthFactor, skill, preferBot }?
	        Nur gesetzt, solange der Spieler beim Schritt "Battle" ist und noch keinen Kampf beendet hat.
	        MatchmakingService fragt es bei jeder Suche ab (seit Fehler-Runde C angeschlossen, siehe
	        docs/systeme/Tutorial.md, Abschnitt "Fairer erster Kampf").
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Net = require(Shared:WaitForChild("Net") :: ModuleScript) :: any
local TutorialConfig = require(ConfigFolder:WaitForChild("Tutorial") :: ModuleScript) :: any
local Data = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Data") :: ModuleScript) :: any

local SYSTEM = "Tutorial"
--- Shared.Battle.Events.EndReason.Aborted: abgebrochene Kämpfe zählen nicht als erster Kampf.
local REASON_ABORTED = "Aborted"
local DEFAULT_TEAM_SIZE = 3

local FLAGS = TutorialConfig.flags or {}
local FLAG_SKIPPED: string = FLAGS.skipped or "skipped"
local FLAG_FINISHED: string = FLAGS.finished or "finished"
local FLAG_AUTO: string = FLAGS.autoCompleted or "autoCompleted"

local RATE = (TutorialConfig.server and TutorialConfig.server.rateLimits) or {}
local RATE_GET_STATE: number = RATE.getState or 1
local RATE_ADVANCE: number = RATE.advance or 2
local RATE_SKIP: number = RATE.skip or 0.5

local TutorialService = {}

---------------------------------------------------------------------------
-- Zustand (nur Laufzeit, pro Spieler)
---------------------------------------------------------------------------

local stateRemote: RemoteEvent? = nil
--- Spieler hat in dieser Sitzung einen Kampf beendet (BattleService.BattleEnded, nicht abgebrochen).
local battleSeen: { [Player]: boolean } = {}
--- Nachholen ist schon eingeplant (task.defer), damit viele Änderungen hintereinander nur einmal rechnen.
local catchUpQueued: { [Player]: boolean } = {}
--- Zuletzt gesendeter Stand (Kurzform), damit gleiche Stände nicht doppelt geschickt werden.
local lastSent: { [Player]: string } = {}

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

local cachedTeamSize: number? = nil

--- Team-Grösse aus Config/Battle.luau (nur lesen), Standard 3.
local function getTeamSize(): number
	local cached = cachedTeamSize
	if cached ~= nil then
		return cached
	end
	local size = DEFAULT_TEAM_SIZE
	local module = ConfigFolder:FindFirstChild("Battle")
	if module and module:IsA("ModuleScript") then
		local ok, battleConfig = pcall(require, module)
		if ok and type(battleConfig) == "table" and type((battleConfig :: any).teamSize) == "number" then
			size = math.max(1, math.floor((battleConfig :: any).teamSize))
		end
	end
	cachedTeamSize = size
	return size
end

local function stepCount(): number
	return #TutorialConfig.steps
end

local function stepIndexOf(id: string): number?
	for index, step in TutorialConfig.steps do
		if step.id == id then
			return index
		end
	end
	return nil
end

local function tutorialOf(profile: any): any?
	if type(profile) ~= "table" or type(profile.tutorial) ~= "table" then
		return nil
	end
	return profile.tutorial
end

local function currentStepOf(tutorial: any): number
	local step = tonumber(tutorial.step) or 0
	return math.clamp(math.floor(step), 0, stepCount())
end

local function teamCountOf(profile: any): number
	return if type(profile.team) == "table" then #profile.team else 0
end

local function battlesOf(profile: any): number
	local battle = profile.battle
	if type(battle) ~= "table" then
		return 0
	end
	return (tonumber(battle.wins) or 0) + (tonumber(battle.losses) or 0)
end

---------------------------------------------------------------------------
-- Bedingungen je Schritt (Server-Prüfung, nur lesen)
---------------------------------------------------------------------------

local CONDITIONS: { [string]: (player: Player, profile: any) -> boolean } = {
	Draw = function(player: Player, _profile: any): boolean
		return Data.getDinoCount(player) >= 1
	end,
	Team = function(_player: Player, profile: any): boolean
		return teamCountOf(profile) >= getTeamSize()
	end,
	Battle = function(player: Player, profile: any): boolean
		return battleSeen[player] == true or battlesOf(profile) >= 1
	end,
}

--[[
	true, wenn die Bedingung von Schritt `index` erfüllt ist. Schritte ohne Server-Prüfung (unbekannte id)
	zählen nur, wenn der Client sie meldet (fromClient), nie beim automatischen Nachholen.
]]
local function conditionMet(player: Player, profile: any, index: number, fromClient: boolean): boolean
	local step = TutorialConfig.steps[index]
	if step == nil then
		return false
	end
	local check = CONDITIONS[step.id]
	if check == nil then
		return fromClient
	end
	local ok, result = pcall(check, player, profile)
	return ok and result == true
end

---------------------------------------------------------------------------
-- Stand bauen und senden
---------------------------------------------------------------------------

local function buildState(player: Player, code: string?): { [string]: any }
	local profile = Data.getProfile(player)
	local tutorial = tutorialOf(profile)
	if profile == nil or tutorial == nil then
		return {
			ok = false,
			code = "notLoaded",
			enabled = TutorialConfig.enabled ~= false,
			step = 0,
			stepCount = stepCount(),
			completed = false,
			skipped = false,
			dinoCount = 0,
			teamCount = 0,
			teamSize = getTeamSize(),
		}
	end
	local flags = if type(tutorial.flags) == "table" then tutorial.flags else {}
	return {
		ok = true,
		code = code,
		enabled = TutorialConfig.enabled ~= false,
		step = currentStepOf(tutorial),
		stepCount = stepCount(),
		completed = tutorial.completed == true,
		skipped = flags[FLAG_SKIPPED] == true,
		dinoCount = Data.getDinoCount(player),
		teamCount = teamCountOf(profile),
		teamSize = getTeamSize(),
	}
end

--- Schickt den Stand an den Spieler. force = false: nur, wenn er sich seit dem letzten Senden geändert hat.
local function send(player: Player, state: { [string]: any }, force: boolean)
	local remote = stateRemote
	if remote == nil or player.Parent == nil then
		return
	end
	local key = `{state.step}|{state.completed}|{state.dinoCount}|{state.teamCount}`
	if not force and lastSent[player] == key then
		return
	end
	lastSent[player] = key
	remote:FireClient(player, state)
end

---------------------------------------------------------------------------
-- Fortschritt ändern (nur hier, nur über die Data-API)
---------------------------------------------------------------------------

--- Schliesst das Tutorial ab, genau einmal. Rückgabe: true, wenn es jetzt abgeschlossen wurde.
local function complete(player: Player, flag: string): boolean
	local tutorial = tutorialOf(Data.getProfile(player))
	if tutorial == nil or tutorial.completed == true then
		return false
	end
	local ok, err = Data.setTutorialCompleted(player, true)
	if not ok then
		warn(`[Tutorial] Abschluss für {player.Name} nicht gespeichert: {tostring(err)}`)
		return false
	end
	local flagOk, flagErr = Data.setTutorialFlag(player, flag, true)
	if not flagOk then
		warn(`[Tutorial] Flag {flag} für {player.Name} nicht gesetzt: {tostring(flagErr)}`)
	end
	return true
end

--[[
	Setzt den Schritt auf `target` (Anzahl erledigter Schritte), wenn alles stimmt.
	Rückgabe: nil = geändert, sonst ein Code:
	"notLoaded", "invalidStep", "alreadyCompleted", "alreadyDone", "notReady", "failed".
	Erreicht `target` den letzten Schritt, wird das Tutorial abgeschlossen (Flag: "finished", oder
	"autoCompleted", wenn alles auf einmal ab Schritt 0 erfüllt war).
]]
local function advanceTo(player: Player, target: any, fromClient: boolean): string?
	local profile = Data.getProfile(player)
	local tutorial = tutorialOf(profile)
	if profile == nil or tutorial == nil then
		return "notLoaded"
	end
	local count = stepCount()
	if type(target) ~= "number" or target ~= target or target % 1 ~= 0 or target < 1 or target > count then
		return "invalidStep"
	end
	if tutorial.completed == true then
		return "alreadyCompleted"
	end
	local current = currentStepOf(tutorial)
	if target <= current then
		return "alreadyDone"
	end
	if not conditionMet(player, profile, target, fromClient) then
		return "notReady"
	end
	local ok, err = Data.setTutorialStep(player, target)
	if not ok then
		warn(`[Tutorial] Schritt {target} für {player.Name} nicht gespeichert: {tostring(err)}`)
		return "failed"
	end
	if target >= count then
		complete(player, if current == 0 and not fromClient then FLAG_AUTO else FLAG_FINISHED)
	end
	return nil
end

--[[
	Holt den Stand nach: höchster Schritt, dessen Bedingung erfüllt ist (eine spätere Bedingung heisst, dass
	die früheren schon einmal erfüllt waren, z. B. ein Kampf braucht ein Team). Nur vorwärts.
	Rückgabe: true, wenn sich der Schritt geändert hat.
]]
local function catchUp(player: Player): boolean
	local profile = Data.getProfile(player)
	local tutorial = tutorialOf(profile)
	if profile == nil or tutorial == nil or tutorial.completed == true then
		return false
	end
	local current = currentStepOf(tutorial)
	for index = stepCount(), current + 1, -1 do
		if conditionMet(player, profile, index, false) then
			return advanceTo(player, index, false) == nil
		end
	end
	return false
end

--- Plant ein Nachholen ein (nach dem aktuellen Ablauf, mehrere Änderungen zusammen).
local function scheduleCatchUp(player: Player)
	if catchUpQueued[player] then
		return
	end
	catchUpQueued[player] = true
	task.defer(function()
		catchUpQueued[player] = nil
		if player.Parent == nil then
			return
		end
		local ok, err = pcall(function()
			local tutorial = tutorialOf(Data.getProfile(player))
			if tutorial == nil or tutorial.completed == true then
				return
			end
			catchUp(player)
			send(player, buildState(player, nil), false)
		end)
		if not ok then
			warn(`[Tutorial] Nachholen für {player.Name} fehlgeschlagen: {tostring(err)}`)
		end
	end)
end

---------------------------------------------------------------------------
-- Öffentliche Funktionen (Server)
---------------------------------------------------------------------------

--- Aktueller Stand (wie Remote State) oder nil, solange der Spielstand nicht geladen ist.
function TutorialService.getState(player: Player): { [string]: any }?
	if not Data.isLoaded(player) then
		return nil
	end
	return buildState(player, nil)
end

--- true, solange das Tutorial für den Spieler läuft (geladen, eingeschaltet, nicht abgeschlossen).
function TutorialService.isActive(player: Player): boolean
	if TutorialConfig.enabled == false then
		return false
	end
	local tutorial = tutorialOf(Data.getProfile(player))
	return tutorial ~= nil and tutorial.completed ~= true
end

--[[
	Werte für einen fairen ersten Kampf (Config.Tutorial.firstBattle) oder nil.
	Nur gesetzt, solange der Spieler beim Schritt "Battle" ist (alle Schritte davor erledigt) und noch keinen
	Kampf beendet hat (Fehler-Runde C: Kampfbilanz 0 und kein BattleEnded in dieser Sitzung; so gilt es nur für
	den ERSTEN Kampf, auch wenn das Weiterschalten des Schritts einmal ausbleibt).
	MatchmakingService ruft es bei jeder Suche ab (Bot früher, schwächer, ohne echten Gegner). Wartet nie.
]]
function TutorialService.getFirstBattleSettings(player: Player): { [string]: any }?
	local settings = TutorialConfig.firstBattle
	if type(settings) ~= "table" or settings.enabled == false or not TutorialService.isActive(player) then
		return nil
	end
	local battleIndex = stepIndexOf("Battle")
	local profile = Data.getProfile(player)
	local tutorial = tutorialOf(profile)
	if battleIndex == nil or tutorial == nil then
		return nil
	end
	if currentStepOf(tutorial) ~= battleIndex - 1 then
		return nil
	end
	if battleSeen[player] == true or battlesOf(profile) > 0 then
		return nil
	end
	return table.clone(settings)
end

---------------------------------------------------------------------------
-- Remotes
---------------------------------------------------------------------------

local function onGetState(player: Player): any
	if not Net.rateLimit(player, "Tutorial.GetState", RATE_GET_STATE) then
		return { ok = false, code = "tooFast" }
	end
	local ok, result = pcall(function()
		catchUp(player)
		local state = buildState(player, nil)
		if state.ok then
			lastSent[player] = `{state.step}|{state.completed}|{state.dinoCount}|{state.teamCount}`
		end
		return state
	end)
	if not ok then
		warn(`[Tutorial] GetState für {player.Name} fehlgeschlagen: {tostring(result)}`)
		return { ok = false, code = "failed" }
	end
	return result
end

local function onAdvance(player: Player, step: any)
	if not Net.rateLimit(player, "Tutorial.Advance", RATE_ADVANCE) then
		return
	end
	local ok, err = pcall(function()
		local code = advanceTo(player, step, true)
		send(player, buildState(player, code), true)
	end)
	if not ok then
		warn(`[Tutorial] Advance für {player.Name} fehlgeschlagen: {tostring(err)}`)
	end
end

local function onSkip(player: Player)
	if not Net.rateLimit(player, "Tutorial.Skip", RATE_SKIP) then
		return
	end
	local ok, err = pcall(function()
		local code: string? = nil
		if TutorialConfig.allowSkip == false then
			code = "skipDisabled"
		elseif not Data.isLoaded(player) then
			code = "notLoaded"
		elseif not complete(player, FLAG_SKIPPED) then
			code = "alreadyCompleted"
		end
		send(player, buildState(player, code), true)
	end)
	if not ok then
		warn(`[Tutorial] Skip für {player.Name} fehlgeschlagen: {tostring(err)}`)
	end
end

---------------------------------------------------------------------------
-- Signale anderer Systeme
---------------------------------------------------------------------------

--- Spielstand geladen: Stand nachholen (alte Spielstände werden still abgeschlossen) und senden.
local function onProfileLoaded(player: Player)
	task.defer(function()
		if player.Parent == nil then
			return
		end
		local ok, err = pcall(function()
			catchUp(player)
			send(player, buildState(player, nil), true)
		end)
		if not ok then
			warn(`[Tutorial] Start für {player.Name} fehlgeschlagen: {tostring(err)}`)
		end
	end)
end

--- Bereiche aus Data.ProfileChanged, nach denen sich ein Schritt erfüllt haben kann.
local WATCHED: { [string]: boolean } = { dinos = true, team = true, battle = true, update = true, trade = true }

local function onProfileChanged(player: Player, what: string)
	if not WATCHED[what] then
		return
	end
	local tutorial = tutorialOf(Data.getProfile(player))
	if tutorial == nil or tutorial.completed == true then
		return
	end
	scheduleCatchUp(player)
end

--- BattleService.BattleEnded(battleId, result): Teilnehmer haben ihren Kampf erlebt (ausser bei Abbruch).
local function onBattleEnded(_battleId: any, result: any)
	if type(result) ~= "table" or result.reason == REASON_ABORTED or type(result.participants) ~= "table" then
		return
	end
	for _, entry in result.participants do
		local player = if type(entry) == "table" then entry.player else nil
		if typeof(player) == "Instance" and player:IsA("Player") and player.Parent ~= nil then
			battleSeen[player] = true
			scheduleCatchUp(player)
		end
	end
end

--- Verbindet sich verzögert mit BattleService.BattleEnded (fehlt der Dienst: nur Kampfbilanz als Prüfung).
local function connectBattle()
	local module = script.Parent and script.Parent:FindFirstChild("BattleService")
	if module == nil or not module:IsA("ModuleScript") then
		warn("[Tutorial] BattleService nicht gefunden; Schritt 'Battle' prüft nur die Kampfbilanz.")
		return
	end
	local ok, battle = pcall(require, module)
	if not ok or type(battle) ~= "table" then
		warn(`[Tutorial] BattleService nicht ladbar: {tostring(battle)}`)
		return
	end
	local signal = (battle :: any).BattleEnded
	if type(signal) ~= "table" or type(signal.Connect) ~= "function" then
		warn("[Tutorial] BattleService.BattleEnded fehlt; Schritt 'Battle' prüft nur die Kampfbilanz.")
		return
	end
	signal:Connect(function(battleId: any, result: any)
		local handled, err = pcall(onBattleEnded, battleId, result)
		if not handled then
			warn(`[Tutorial] BattleEnded: {tostring(err)}`)
		end
	end)
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

function TutorialService:Init()
	stateRemote = Net.event(SYSTEM, "State")
	local getState = Net.func(SYSTEM, "GetState")
	getState.OnServerInvoke = onGetState
	Net.event(SYSTEM, "Advance").OnServerEvent:Connect(onAdvance)
	Net.event(SYSTEM, "Skip").OnServerEvent:Connect(onSkip)

	Data.ProfileLoaded:Connect(onProfileLoaded)
	Data.ProfileChanged:Connect(onProfileChanged)

	Players.PlayerRemoving:Connect(function(player: Player)
		battleSeen[player] = nil
		catchUpQueued[player] = nil
		lastSent[player] = nil
	end)
end

function TutorialService:Start()
	connectBattle()
	-- Spielstände, die schon vor dem Anmelden an ProfileLoaded geladen waren (Studio: schneller Beitritt).
	for _, player in Players:GetPlayers() do
		if Data.isLoaded(player) then
			onProfileLoaded(player)
		end
	end
end

return TutorialService
