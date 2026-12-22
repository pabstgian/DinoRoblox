--!strict
--[[
	ChristmasBossService – die Event-Bosse (21.12.2026): Santa Claus Rex ("dino") und seit 22.12.2026 Krampus Dragon King aus
	der Drachenwelt ("dragon"). Beide werden in BEIDEN Welten angesagt. Mitmachen (22.12.2026, Wunsch des Nutzers): Santa nur
	in der Dino-Welt und nur mit Dinos, Krampus nur in der Drachenwelt und nur mit Drachen; sonst sagt der Knopf, wohin man
	muss. Freie Plätze im Team füllen die stärksten eigenen Tiere dieser Art, der Boss richtet sich danach. Werte: Config/Christmas.bosses (Zeiten, Geschenke) und
	Config/Battle.eventBosses (Kampfwerte). Ablauf und Regeln: Logic (Untermodul, ohne Roblox-Dienste, darum prüfbar).

	Solange Christmas.isActive(): alle intervalSeconds grosse Ansage an alle, joinSeconds lang mitmachen. Dann
	kämpfen alle zusammen: Gruppen bis 4 Spieler (ähnlich stark, auch allein) in eigenen BossRaid-Kämpfen mit EINEM
	gemeinsamen Boss-Leben. Belohnung über ChristmasService.addPresents, genau einmal je Spieler und Boss.
	Die normalen Raids (RaidService) sind davon getrennt.

	Remotes (System "ChristmasBoss"), key = "dino" | "dragon" (fehlt = "dino"):
	    Func GetState() -> State von Santa, dazu bosses = { dino = State, dragon = State }
	    Func Join(true/false, key) -> { ok, message, state, wrongWorld? }   (wrongWorld = der Spieler ist in der anderen Welt)
	    Event State(state) | Event Notice(text, key) | Event Result({ won, presents, boss })   (Result nur an Ausgeschiedene)
	State = { boss = key, phase = "wait" | "join" | "fight" | "over", startsAt, joined, fighting, left (0..1), won?, nextAt?, you }
	Workspace-Attribute "XmasBossAt" und "XmasDragonBossAt" = Server-Zeit des nächsten Bosses (nil = keiner mehr).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Services = script.Parent :: Instance
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cfg: any = require(Shared:WaitForChild("Config"):WaitForChild("Christmas") :: ModuleScript)
local Dragons: any = require(Shared:WaitForChild("Config"):WaitForChild("Dragons") :: ModuleScript)
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local Data: any = require((Services.Parent :: Instance):WaitForChild("Data") :: ModuleScript)
local Logic: any = require(script:WaitForChild("Logic") :: ModuleScript)

local LOCK = "InBossRaid" -- dieselbe Sperre wie RaidService: in den letzten Sekunden keine Eier, Kämpfe, Händel
local ChristmasBossService = {}
local remotes: { [string]: any } = {}
local logics: { [string]: any } = {} -- je Boss eine Instanz
local NEXT_AT = { dino = "XmasBossAt", dragon = "XmasDragonBossAt" }
local ORDER = { "dino", "dragon" }

local function service(name: string): any
	return require(Services:WaitForChild(name) :: ModuleScript) :: any
end

--- Falsche Welt für diesen Boss? Text = wohin man muss, nil = passt.
local function wrongWorld(player: Player, key: string): string?
	if Dragons.isActive(player) == (key == "dragon") then
		return nil
	end
	return if key == "dragon" then "Go to the dragon world to join!" else "Go to the dino world to join!"
end

--- Hat der Spieler mindestens ein Tier, das gegen diesen Boss kämpfen darf?
local function hasFighter(player: Player, key: string): boolean
	local profile = Data.getProfile(player)
	for _, dino in (if profile then profile.dinos else nil) or {} do
		if Dragons.isDragon(dino.dinoId) == (key == "dragon") then
			return true
		end
	end
	return false
end

local function buildState(player: Player, key: string): any
	local logic = logics[key]
	local state = logic:view()
	state.boss = key
	state.you = logic:isJoined(player)
	return state
end

local function broadcast(key: string)
	Workspace:SetAttribute(NEXT_AT[key], logics[key]:view().nextAt)
	for _, player in Players:GetPlayers() do
		remotes.State:FireClient(player, buildState(player, key))
	end
end

local function present(player: Player): boolean
	return player.Parent == Players
end

local function dependencies(key: string): any
	local boss = Cfg.bosses[key]
	local Battle, Draw = service("BattleService"), service("DrawService")
	local Matchmaking, Trade, Christmas = service("MatchmakingService"), service("TradeService"), service("ChristmasService")
	return {
		boss = boss,
		endsAt = Cfg.endAt,
		now = function(): number
			return Workspace:GetServerTimeNow()
		end,
		active = Cfg.isActive,
		playerCount = function(): number
			return #Players:GetPlayers()
		end,
		present = present,
		--- Läuft gerade die Anmeldung des anderen Bosses?
		otherJoining = function(): boolean
			for other, logic in logics do
				if other ~= key and logic.phase == "join" then
					return true
				end
			end
			return false
		end,
		--- Darf der Spieler sich anmelden? (Text = warum nicht)
		ready = function(player: Player): string?
			if not present(player) or not Data.isLoaded(player) then
				return "Please wait a moment."
			end
			local away = wrongWorld(player, key)
			if away ~= nil then
				return away
			elseif not hasFighter(player, key) then
				return if key == "dragon" then "Hatch a dragon first!" else "Hatch a dino first!"
			end
			for other, logic in logics do
				if other ~= key and logic:engaged(player) then
					return `You already joined {Cfg.bosses[other].name}!`
				end
			end
			return nil
		end,
		--- Nach der Anmeldung in die andere Welt gereist? (Text = wohin man muss)
		away = function(player: Player): string?
			return wrongWorld(player, key)
		end,
		--- Gerade beschäftigt? Wird nie unterbrochen.
		busy = function(player: Player): boolean
			return player:GetAttribute("InBattle") == true or player:GetAttribute(LOCK) == true
				or Battle.isInBattle(player) or Trade.isTrading(player) or Data.isTradeBusy(player) == true
		end,
		--- Eier-Animation noch offen (nach dem Sperren höchstens ein paar Sekunden)
		opening = function(player: Player): boolean
			return Draw.isDrawing(player)
		end,
		lock = function(player: Player)
			player:SetAttribute(LOCK, true)
			if Draw.isAutoOpenRunning(player) then
				Draw.stopAutoOpen(player) -- Der Spieler hat sich selbst angemeldet
			end
			if Matchmaking.isSearching(player) then
				Matchmaking.leave(player)
			end
		end,
		unlock = function(player: Player)
			player:SetAttribute(LOCK, nil)
		end,
		strength = Matchmaking.getStrength,
		start = function(members: { Player }, weight: number, settle: any): (number?, Player?)
			local id, code, _, culprit = Battle.startBattle({
				mode = "BossRaid", bossId = boss.id, sides = { members }, event = { weight = weight, settle = settle, world = key },
			})
			if id == nil then
				warn(`[ChristmasBoss] Kampf startet nicht: {code}`)
			end
			return id, culprit
		end,
		state = Battle.eventBossState,
		hurt = Battle.hurtEventBoss,
		pay = function(player: Player, amount: number): boolean
			return present(player) and Christmas.addPresents(player, amount, "boss") == true
		end,
		changed = function()
			broadcast(key)
		end,
		notice = function(player: Player, text: string)
			if present(player) then
				remotes.Notice:FireClient(player, text, key)
			end
		end,
		result = function(player: Player, won: boolean, presents: number)
			if present(player) then
				remotes.Result:FireClient(player, { won = won, presents = presents, boss = key })
			end
		end,
	}
end

--- Nur Admin-Panel: Boss in 15 Sekunden, der Aufrufer ist gleich angemeldet (in der falschen Welt: 45 Sekunden Zeit zum Reisen,
--- anmelden selbst). key = "dino" (Santa) oder "dragon" (Krampus).
function ChristmasBossService.test(player: Player, key: string?): (boolean, string)
	local which = if key == "dragon" then "dragon" else "dino"
	local logic = logics[which]
	local away = wrongWorld(player, which) ~= nil
	if logic == nil or not logic:force(if away then 45 else 15) then
		return false, "Der Boss läuft schon oder das Event ist aus."
	end
	if away then
		return true, `{Cfg.bosses[which].name} kommt in 45 Sekunden. Geh in die {if which == "dragon" then "Drachenwelt" else "Dino-Welt"} und drück JOIN.`
	end
	local ok, message = logic:join(player)
	broadcast(which)
	return ok, if ok then `{Cfg.bosses[which].name} kommt in 15 Sekunden, du bist angemeldet.` else message
end

function ChristmasBossService:Init()
	for _, name in { "State", "Notice", "Result" } do
		remotes[name] = Net.event("ChristmasBoss", name)
	end
	remotes.GetState = Net.func("ChristmasBoss", "GetState")
	remotes.Join = Net.func("ChristmasBoss", "Join")
end

function ChristmasBossService:Start()
	for _, key in ORDER do
		logics[key] = Logic.new(dependencies(key))
	end
	remotes.GetState.OnServerInvoke = function(player: Player): any
		if not Net.rateLimit(player, "ChristmasBoss.GetState", 1) then
			return nil
		end
		local state = buildState(player, "dino")
		state.bosses = { dino = buildState(player, "dino"), dragon = buildState(player, "dragon") }
		return state
	end
	remotes.Join.OnServerInvoke = function(player: Player, on: any, which: any): any
		local key = if which == "dragon" then "dragon" else "dino"
		local logic = logics[key]
		if type(on) ~= "boolean" or not Net.rateLimit(player, "ChristmasBoss.Join", 2) then
			return { ok = false, message = "Please wait a moment.", state = buildState(player, key) }
		end
		local ok, message
		if on then
			ok, message = logic:join(player)
		else
			ok, message = logic:leave(player), "You left."
		end
		if ok then
			broadcast(key)
		end
		local away = on and not ok and logic.phase == "join" and wrongWorld(player, key) ~= nil
		return { ok = ok, message = message, state = buildState(player, key), wrongWorld = away or nil }
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		for _, logic in logics do
			logic:removed(player)
		end
	end)
	while true do
		for _, key in ORDER do
			local logic = logics[key]
			local ok, err = pcall(logic.step, logic)
			if not ok then
				warn(`[ChristmasBoss] {key}: {err}`)
				logic:reset()
			end
		end
		task.wait(0.25)
	end
end

return ChristmasBossService
