--!strict
--[[
	ChristmasBossService – Santa Claus Rex, der Event-Boss (21.12.2026). Werte: Config/Christmas.boss (Zeiten, Geschenke) und
	Config/Battle.eventBosses (Kampfwerte). Ablauf und Regeln: Logic (Untermodul, ohne Roblox-Dienste, darum prüfbar).

	Solange Christmas.isActive(): alle intervalSeconds grosse Ansage an alle, joinSeconds lang mitmachen von überall. Dann
	kämpfen alle zusammen: Gruppen bis 4 Spieler (ähnlich stark, auch allein) in eigenen BossRaid-Kämpfen mit EINEM
	gemeinsamen Boss-Leben. Belohnung über ChristmasService.addPresents, genau einmal je Spieler und Boss.
	Die normalen Raids (RaidService) sind davon getrennt.

	Remotes (System "ChristmasBoss"): Func GetState() -> State | Func Join(true/false) -> { ok, message, state }
	    Event State(state) | Event Notice(text) | Event Result({ won, presents })   (Result nur an ausgeschiedene Spieler)
	State = { phase = "wait" | "join" | "fight" | "over", startsAt, joined, fighting, left (0..1), won?, nextAt?, you }
	Workspace-Attribut "XmasBossAt" = Server-Zeit des nächsten Bosses (nil = keiner mehr).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Services = script.Parent :: Instance
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cfg: any = require(Shared:WaitForChild("Config"):WaitForChild("Christmas") :: ModuleScript)
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local Data: any = require((Services.Parent :: Instance):WaitForChild("Data") :: ModuleScript)
local Logic: any = require(script:WaitForChild("Logic") :: ModuleScript)

local LOCK = "InBossRaid" -- dieselbe Sperre wie RaidService: in den letzten Sekunden keine Eier, Kämpfe, Händel
local ChristmasBossService = {}
local remotes: { [string]: any } = {}
local logic: any = nil

local function service(name: string): any
	return require(Services:WaitForChild(name) :: ModuleScript) :: any
end

local function buildState(player: Player): any
	local state = logic:view()
	state.you = logic:isJoined(player)
	return state
end

local function broadcast()
	Workspace:SetAttribute("XmasBossAt", logic:view().nextAt)
	for _, player in Players:GetPlayers() do
		remotes.State:FireClient(player, buildState(player))
	end
end

local function present(player: Player): boolean
	return player.Parent == Players
end

local function dependencies(): any
	local Battle, Draw = service("BattleService"), service("DrawService")
	local Matchmaking, Trade, Christmas = service("MatchmakingService"), service("TradeService"), service("ChristmasService")
	return {
		boss = Cfg.boss,
		endsAt = Cfg.endAt,
		now = function(): number
			return Workspace:GetServerTimeNow()
		end,
		active = Cfg.isActive,
		playerCount = function(): number
			return #Players:GetPlayers()
		end,
		present = present,
		--- Darf der Spieler sich anmelden? (Text = warum nicht)
		ready = function(player: Player): string?
			if not present(player) or not Data.isLoaded(player) then
				return "Please wait a moment."
			elseif Data.getDinoCount(player) == 0 then
				return "Hatch a dinosaur first!"
			end
			return nil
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
				mode = "BossRaid", bossId = Cfg.boss.id, sides = { members }, event = { weight = weight, settle = settle },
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
		changed = broadcast,
		notice = function(player: Player, text: string)
			if present(player) then
				remotes.Notice:FireClient(player, text)
			end
		end,
		result = function(player: Player, won: boolean, presents: number)
			if present(player) then
				remotes.Result:FireClient(player, { won = won, presents = presents })
			end
		end,
	}
end

--- Nur Admin-Panel: Boss in 15 Sekunden, der Aufrufer ist gleich angemeldet.
function ChristmasBossService.test(player: Player): (boolean, string)
	if logic == nil or not logic:force(15) then
		return false, "Der Boss läuft schon oder das Event ist aus."
	end
	local ok, message = logic:join(player)
	broadcast()
	return ok, if ok then "Santa Claus Rex kommt in 15 Sekunden, du bist angemeldet." else message
end

function ChristmasBossService:Init()
	for _, name in { "State", "Notice", "Result" } do
		remotes[name] = Net.event("ChristmasBoss", name)
	end
	remotes.GetState = Net.func("ChristmasBoss", "GetState")
	remotes.Join = Net.func("ChristmasBoss", "Join")
end

function ChristmasBossService:Start()
	logic = Logic.new(dependencies())
	remotes.GetState.OnServerInvoke = function(player: Player): any
		return if Net.rateLimit(player, "ChristmasBoss.GetState", 1) then buildState(player) else nil
	end
	remotes.Join.OnServerInvoke = function(player: Player, on: any): any
		if type(on) ~= "boolean" or not Net.rateLimit(player, "ChristmasBoss.Join", 2) then
			return { ok = false, message = "Please wait a moment.", state = buildState(player) }
		end
		local ok, message
		if on then
			ok, message = logic:join(player)
		else
			ok, message = logic:leave(player), "You left."
		end
		if ok then
			broadcast()
		end
		return { ok = ok, message = message, state = buildState(player) }
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		logic:removed(player)
	end)
	while true do
		local ok, err = pcall(logic.step, logic)
		if not ok then
			warn(`[ChristmasBoss] {err}`)
			logic:reset()
		end
		task.wait(0.25)
	end
end

return ChristmasBossService
