--!strict
--[[
	TutorialService – Neuer-Spieler-Weg auf dem Server. Doku: docs/systeme/Tutorial.md.
	Werte und Texte: src/shared/Config/Tutorial.luau (direkt per require, nicht in Config/init.luau).

	Der Fortschritt steht im Spielstand (profile.tutorial, nur über die Data-API geändert):
	    step       Anzahl erledigter Schritte (0 .. #Config.Tutorial.steps)
	    completed  true = fertig oder übersprungen. Danach ändert der Dienst nichts mehr (Abschluss einmalig).
	    flags      "finished" | "skipped" | "autoCompleted" | "rewardGranted" (Config.Tutorial.flags)

	Ablauf seit 13.12.2026 (Wunsch des Nutzers): Walk (zum ersten Ei laufen), Eggs (3 Eier öffnen), Team (3 Dinos
	ins Team), Battle (ersten Kampf GEWINNEN). Bei "finished" vergibt der Dienst genau einmal die Startbelohnung
	(Config.Tutorial.reward: Glückstrank-Zeit über Data.addPotionTime, Flag "rewardGranted"). Überspringen und alte
	Spielstände ("autoCompleted") bekommen sie nicht.

	Der Client erkennt Fortschritt (Zieh-Ergebnis, Team, Kampfende) und meldet ihn (Advance). Der Server prüft
	jede Meldung am Spielstand:
	    - gültige Schritt-Nummer: ganze Zahl, 1 .. Anzahl Schritte
	    - nur vorwärts: grösser als der gespeicherte Schritt
	    - Bedingung erfüllt: Walk = Figur beim Ei (Server misst den Abstand) oder schon Eier geöffnet,
	      Eggs = stats.totalDraws >= count, Team = volles Team, Battle = ein Kampf gewonnen
	    - nach dem Abschluss nichts mehr
	Zusätzlich holt der Server den Stand selbst nach (Spielstand geladen, Dinos/Team/Kampf geändert, Kampf
	beendet). So stimmt der Fortschritt auch, wenn eine Meldung des Clients fehlt, und alte Spielstände mit
	Kampferfahrung bekommen das Tutorial nie zu sehen ("autoCompleted").
	REMOTES (System "Tutorial", über Shared.Net)
	    GetState  RemoteFunction  Client -> Server  ()              -> State
	    Advance   RemoteEvent     Client -> Server  (step: number)  Antwort als State (mit code)
	    Skip      RemoteEvent     Client -> Server  ()              Antwort als State (mit code)
	    State     RemoteEvent     Server -> Client  (State)         nach jeder Änderung, solange das Tutorial läuft
	    State = { ok, code?, enabled, step, stepCount, completed, skipped, dinoCount, teamCount, teamSize,
	              eggsOpened, eggsNeeded, wins, rewardGranted }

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
local Eggs = require(ConfigFolder:WaitForChild("Eggs") :: ModuleScript) :: any
local Data = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Data") :: ModuleScript) :: any

local SYSTEM = "Tutorial"
--- Shared.Battle.Events.EndReason.Aborted: abgebrochene Kämpfe zählen nicht als erster Kampf.
local REASON_ABORTED = "Aborted"
local DEFAULT_TEAM_SIZE = 3

local FLAGS = TutorialConfig.flags or {}
local FLAG_SKIPPED: string = FLAGS.skipped or "skipped"
local FLAG_FINISHED: string = FLAGS.finished or "finished"
local FLAG_AUTO: string = FLAGS.autoCompleted or "autoCompleted"
local FLAG_REWARD: string = FLAGS.rewardGranted or "rewardGranted"

--- Schritt Walk: so nah (Studs) muss die Figur am Kauf-Punkt des Eis stehen.
local WALK_RADIUS: number = (TutorialConfig.server and tonumber(TutorialConfig.server.walkRadius)) or 24

local RATE = (TutorialConfig.server and TutorialConfig.server.rateLimits) or {}
local RATE_GET_STATE: number = RATE.getState or 1
local RATE_ADVANCE: number = RATE.advance or 2
local RATE_SKIP: number = RATE.skip or 0.5

local TutorialService = {}

---------------------------------------------------------------------------
-- Zustand (nur Laufzeit, pro Spieler)
---------------------------------------------------------------------------

local stateRemote: RemoteEvent? = nil
local grantReward: (player: Player) -> ()
--- Spieler hat in dieser Sitzung einen Kampf beendet (BattleService.BattleEnded, nicht abgebrochen).
local battleSeen: { [Player]: boolean } = {}
--- 13.12.2026: Spieler hat in dieser Sitzung einen Kampf gewonnen (Schritt Battle).
local battleWon: { [Player]: boolean } = {}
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

--- Siege laut Kampfbilanz (13.12.2026: Schritt Battle verlangt einen Sieg).
local function winsOf(profile: any): number
	local battle = profile.battle
	return if type(battle) == "table" then tonumber(battle.wins) or 0 else 0
end

--- Geöffnete Eier (jedes Ei gibt einen Dino, auch Triple Open; DrawService zählt stats.totalDraws).
local function eggsOpenedOf(profile: any): number
	local stats = profile.stats
	return if type(stats) == "table" then tonumber(stats.totalDraws) or 0 else 0
end

local function stepOf(id: string): any?
	for _, step in TutorialConfig.steps do
		if step.id == id then
			return step
		end
	end
	return nil
end

--- Schritt Eggs: so viele Eier (Config step.count, Standard 3).
local function eggsNeeded(): number
	local step = stepOf("Eggs")
	local count = if step then tonumber(step.count) else nil
	return if count ~= nil and count >= 1 then math.floor(count) else 3
end

--- Kauf-Punkte (Teil "EggPrompt", Attribut EggId) je Ei; jedes Zeitalter hat eine Kopie der Eier-Tribüne.
local eggMarkers: { [string]: { BasePart } } = {}

local function markersOf(eggId: string): { BasePart }
	local list = eggMarkers[eggId]
	if list ~= nil and #list > 0 and list[1].Parent ~= nil then
		return list
	end
	local found: { BasePart } = {}
	local map = workspace:FindFirstChild("MapNeu") or workspace
	for _, inst in map:GetDescendants() do
		if inst.Name == "EggPrompt" and inst:IsA("BasePart") and inst:GetAttribute("EggId") == eggId then
			table.insert(found, inst)
		end
	end
	eggMarkers[eggId] = found
	return found
end

--- true, wenn die Figur höchstens WALK_RADIUS (waagrecht) vom Kauf-Punkt des Tutorial-Eis entfernt steht.
local function nearTutorialEgg(player: Player): boolean
	local step = stepOf("Walk")
	local eggId = if step and type(step.egg) == "string" then step.egg else nil
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if eggId == nil or root == nil or not root:IsA("BasePart") then
		return false
	end
	for _, marker in markersOf(eggId) do
		local offset = marker.Position - root.Position
		if Vector3.new(offset.X, 0, offset.Z).Magnitude <= WALK_RADIUS and math.abs(offset.Y) <= WALK_RADIUS then
			return true
		end
	end
	return false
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
	-- 13.12.2026: zum ersten Ei laufen. Alte Spielstände mit geöffneten Eiern oder Kämpfen gelten als dort gewesen.
	Walk = function(player: Player, profile: any): boolean
		return eggsOpenedOf(profile) >= 1 or battlesOf(profile) >= 1 or nearTutorialEgg(player)
	end,
	-- 13.12.2026: `count` Eier öffnen (stats.totalDraws).
	Eggs = function(_player: Player, profile: any): boolean
		return eggsOpenedOf(profile) >= eggsNeeded()
	end,
	Team = function(_player: Player, profile: any): boolean
		return teamCountOf(profile) >= getTeamSize()
	end,
	-- 13.12.2026: ein Kampf GEWONNEN (vorher reichte ein beendeter Kampf).
	Battle = function(player: Player, profile: any): boolean
		return battleWon[player] == true or winsOf(profile) >= 1
	end,
	-- 16.12.2026: mindestens ein Dino im Park ausgestellt.
	Park = function(_player: Player, profile: any): boolean
		local park = profile.park
		return type(park) == "table" and type(park.placements) == "table" and next(park.placements) ~= nil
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
			eggsOpened = 0,
			eggsNeeded = eggsNeeded(),
			wins = 0,
			rewardGranted = false,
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
		eggsOpened = eggsOpenedOf(profile),
		eggsNeeded = eggsNeeded(),
		wins = winsOf(profile),
		rewardGranted = flags[FLAG_REWARD] == true,
	}
end

--- Kurzform eines Stands: gleiche Stände werden nicht doppelt geschickt.
local function stateKey(state: { [string]: any }): string
	return `{state.step}|{state.completed}|{state.dinoCount}|{state.teamCount}|{state.eggsOpened}|{state.wins}|{state.rewardGranted}`
end

--- Schickt den Stand an den Spieler. force = false: nur, wenn er sich seit dem letzten Senden geändert hat.
local function send(player: Player, state: { [string]: any }, force: boolean)
	local remote = stateRemote
	if remote == nil or player.Parent == nil then
		return
	end
	local key = stateKey(state)
	if not force and lastSent[player] == key then
		return
	end
	lastSent[player] = key
	remote:FireClient(player, state)
end

---------------------------------------------------------------------------
-- Fortschritt ändern (nur hier, nur über die Data-API)
---------------------------------------------------------------------------

--[[
	13.12.2026: Startbelohnung (Config.Tutorial.reward), genau einmal pro Spieler (Flag "rewardGranted").
	Glückstrank-Zeit im Spielstand (Data.addPotionTime): zählt wie ein gekaufter Glückstrank, verlängert einen
	laufenden Trank. Das Flag wird erst nach der Gutschrift gesetzt.
]]
grantReward = function(player: Player)
	local reward = TutorialConfig.reward
	if type(reward) ~= "table" or reward.enabled == false then
		return
	end
	local tutorial = tutorialOf(Data.getProfile(player))
	local flags = if tutorial and type(tutorial.flags) == "table" then tutorial.flags else nil
	if flags == nil or flags[FLAG_REWARD] == true then
		return
	end
	local potionId = reward.potionId
	local seconds = tonumber(reward.seconds)
	if type(potionId) ~= "string" or seconds == nil or seconds <= 0 then
		return
	end
	local _, err = Data.addPotionTime(player, potionId, seconds)
	if err ~= nil then
		warn(`[Tutorial] Belohnung für {player.Name} nicht vergeben: {tostring(err)}`)
		return
	end
	local ok, flagErr = Data.setTutorialFlag(player, FLAG_REWARD, true)
	if not ok then
		warn(`[Tutorial] Flag {FLAG_REWARD} für {player.Name} nicht gesetzt: {tostring(flagErr)}`)
	end
end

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
	if flag == FLAG_FINISHED then
		grantReward(player)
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
--- 21.12.2026 (Wunsch des Nutzers): erster Boss besiegt? Dann ist das Tutorial zu Ende, auch wenn der Park-Schritt
--- noch offen ist. Danach zeigt der PortalGuideController kurz den Weg zum Reise-Schild und ins Portal.
local function firstBossBeaten(profile: any): boolean
	return type(profile.ageProgress) == "table" and Eggs.stepOf(profile.ageProgress, Eggs.ageOrder[1]) >= Eggs.BOSS_STEP
end

local function catchUp(player: Player): boolean
	local profile = Data.getProfile(player)
	local tutorial = tutorialOf(profile)
	if profile == nil or tutorial == nil or tutorial.completed == true then
		return false
	end
	local current = currentStepOf(tutorial)
	if firstBossBeaten(profile) then
		return complete(player, if current == 0 then FLAG_AUTO else FLAG_FINISHED)
	end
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
	if type(settings) ~= "table" or settings.enabled == false or not TutorialService.isFirstBattle(player) then
		return nil
	end
	return table.clone(settings)
end

--[[
	13.12.2026: true, solange der Spieler beim Schritt "Battle" ist und noch keinen Kampf beendet hat (der ERSTE
	Kampf, siehe oben). BattleService schaltet damit das Kampf-Training ein (Config.Tutorial.battleCoach).
]]
function TutorialService.isFirstBattle(player: Player): boolean
	if not TutorialService.isActive(player) then
		return false
	end
	local battleIndex = stepIndexOf("Battle")
	local profile = Data.getProfile(player)
	local tutorial = tutorialOf(profile)
	if battleIndex == nil or tutorial == nil then
		return false
	end
	if currentStepOf(tutorial) ~= battleIndex - 1 then
		return false
	end
	return battleSeen[player] ~= true and battlesOf(profile) <= 0
end

--[[
	19.12.2026 (Wunsch des Nutzers: "das Tutorial im Fight sollte man nicht skippen können"): Kampf-Training bis zum
	ersten Sieg, auch wenn das Tutorial vorher übersprungen wurde oder der erste Kampf verloren ging.
]]
function TutorialService.needsBattleCoach(player: Player): boolean
	if TutorialConfig.enabled == false then
		return false
	end
	local profile = Data.getProfile(player)
	return tutorialOf(profile) ~= nil and battleWon[player] ~= true and winsOf(profile) <= 0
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
			lastSent[player] = stateKey(state)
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
local WATCHED: { [string]: boolean } = { dinos = true, team = true, battle = true, update = true, trade = true, stats = true, park = true, ages = true }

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
			if entry.won == true then
				battleWon[player] = true
			end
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
		battleWon[player] = nil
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
