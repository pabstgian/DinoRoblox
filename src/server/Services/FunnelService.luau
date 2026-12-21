--!strict
--[[
	FunnelService – Funnels für das Creator Dashboard (20.12.2026, Wunsch des Nutzers): zeigt, wo Spieler aufhören.
	Dashboard: Analytics -> Funnels. Roblox zählt nur im veröffentlichten Spiel, in Studio passiert nichts.

	1. Onboarding (einmal pro Spieler), Schritte: ONBOARDING. Der Stand liegt in profile.extra.Funnel. Alle Schritte liest
	   der Server aus dem Spielstand, nur "Loading Finished" meldet der Client. Wer vor dem 20.12.2026 schon gespielt hat,
	   zählt nicht mit.
	2. "Shop" (jedes Öffnen ist ein neuer Durchgang): Shop Opened -> Purchase Window Opened -> Purchase Complete.
	Schritte nie umsortieren oder umnummerieren, sonst mischen sich alte und neue Daten.

	FunnelService.shopStep(player, 2 | 3, offerKey)   ruft MonetizationService auf
	Remotes (System "Funnel"): Event Loaded, Event ShopOpened (Client -> Server, ohne Werte)
]]

local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local Eggs: any = require(Shared:WaitForChild("Config"):WaitForChild("Eggs") :: ModuleScript)
local Data: any = require(script.Parent.Parent:WaitForChild("Data") :: ModuleScript)

local FunnelService = {}

--- Nur Studio: was gemeldet worden wäre (zum Testen).
FunnelService.studioLog = {} :: { string }

type Info = { draws: number, wins: number, battled: boolean, age: number, rebirths: number, loaded: boolean }

local ONBOARDING: { { name: string, done: (Info) -> boolean } } = {
	{ name = "Player Joined", done = function() return true end },
	{ name = "Loading Finished", done = function(i) return i.loaded or i.draws >= 1 end },
	{ name = "First Egg Opened", done = function(i) return i.draws >= 1 end },
	{ name = "First Battle Started", done = function(i) return i.battled end },
	{ name = "First Battle Won", done = function(i) return i.wins >= 1 end },
	{ name = "Second Egg Opened", done = function(i) return i.draws >= 2 end },
	{ name = "Jura Unlocked", done = function(i) return i.age >= 2 end },
	{ name = "First Rebirth", done = function(i) return i.rebirths >= 1 end },
}
local SHOP_STEPS = { "Shop Opened", "Purchase Window Opened", "Purchase Complete" }

local loaded: { [Player]: boolean } = {}
local queued: { [Player]: boolean } = {}
local shops: { [Player]: { id: string, logged: { [number]: boolean } } } = {}
local remotes: { [string]: any } = {}

local function note(text: string)
	if RunService:IsStudio() and #FunnelService.studioLog < 200 then
		table.insert(FunnelService.studioLog, text)
	end
end

local function infoOf(player: Player, profile: any, record: any): Info
	local battle = if type(profile.battle) == "table" then profile.battle else {}
	local stats = if type(profile.stats) == "table" then profile.stats else {}
	local rebirth = if type(profile.rebirth) == "table" then profile.rebirth else {}
	local wins = tonumber(battle.wins) or 0
	local okAge, age = pcall(function()
		return Eggs.ageIndex(Eggs.highestOpenAge(profile.ageProgress))
	end)
	return {
		draws = tonumber(stats.totalDraws) or 0,
		wins = wins,
		battled = record.battled == true or wins + (tonumber(battle.losses) or 0) >= 1,
		age = if okAge and type(age) == "number" then age else 1,
		rebirths = tonumber(rebirth.count) or 0,
		loaded = loaded[player] == true,
	}
end

--- Meldet alle neu geschafften Onboarding-Schritte der Reihe nach. Wartet nie.
local function evaluate(player: Player)
	queued[player] = nil
	local profile = Data.getProfile(player)
	if profile == nil or player.Parent ~= Players then
		return
	end
	local extra = if type(profile.extra) == "table" then profile.extra else {}
	local record = if type(extra.Funnel) == "table" then extra.Funnel else nil
	local info = infoOf(player, profile, record or {})
	local step = if record then tonumber(record.step) or 0 else 0
	local skip = if record then record.skip == true else info.draws > 0 or info.wins > 0 or info.rebirths > 0
	local battled = player:GetAttribute("InBattle") == true or info.battled
	info.battled = battled
	local reached = step
	if not skip then
		while reached < #ONBOARDING do
			local nextStep = ONBOARDING[reached + 1]
			if not (nextStep.done(info) or info.rebirths >= 1) then
				break
			end
			reached += 1
		end
	end
	if record ~= nil and reached == step and (record.battled == true) == battled then
		return
	end
	local ok = Data.update(player, function(p: any)
		if type(p.extra) ~= "table" then
			p.extra = {}
		end
		p.extra.Funnel = { step = reached, battled = battled or nil, skip = skip or nil }
	end)
	if not ok then
		return
	end
	for i = step + 1, reached do
		note(`Onboarding {i} {ONBOARDING[i].name}`)
		local okLog, err = pcall(function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, i, ONBOARDING[i].name)
		end)
		if not okLog then
			warn(`[Funnel] Onboarding {i}: {err}`)
		end
	end
end

local function queue(player: Player)
	if queued[player] then
		return
	end
	queued[player] = true
	task.delay(0.5, evaluate, player)
end

--- step 2 = Kauf-Fenster offen, 3 = gekauft. Ohne offenen Shop (Kauf aus einem anderen Fenster) beginnt ein Durchgang.
function FunnelService.shopStep(player: Player, step: number, offerKey: string?)
	local name = SHOP_STEPS[step]
	if name == nil or player.Parent ~= Players then
		return
	end
	local session = shops[player]
	if session == nil or step == 1 then
		session = { id = HttpService:GenerateGUID(false), logged = {} }
		shops[player] = session
	end
	if session.logged[step] then
		return
	end
	session.logged[step] = true
	note(`Shop {step} {name} {offerKey or ""}`)
	local ok, err = pcall(function()
		AnalyticsService:LogFunnelStepEvent(player, "Shop", session.id, step, name,
			if offerKey then { [Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = "Offer - " .. offerKey } else nil)
	end)
	if not ok then
		warn(`[Funnel] Shop {step}: {err}`)
	end
end

local function onAdded(player: Player)
	player:GetAttributeChangedSignal("InBattle"):Connect(function()
		queue(player)
	end)
	if Data.isLoaded(player) then
		queue(player)
	end
end

function FunnelService:Init()
	remotes.Loaded = Net.event("Funnel", "Loaded")
	remotes.ShopOpened = Net.event("Funnel", "ShopOpened")
end

function FunnelService:Start()
	remotes.Loaded.OnServerEvent:Connect(function(player: Player)
		if not loaded[player] and player.Parent == Players then
			loaded[player] = true
			queue(player)
		end
	end)
	remotes.ShopOpened.OnServerEvent:Connect(function(player: Player)
		if Net.rateLimit(player, "Funnel.ShopOpened", 0.5) then
			FunnelService.shopStep(player, 1)
		end
	end)
	Data.ProfileLoaded:Connect(queue)
	Data.ProfileChanged:Connect(queue)
	Players.PlayerAdded:Connect(onAdded)
	Players.PlayerRemoving:Connect(function(player: Player)
		loaded[player] = nil
		queued[player] = nil
		shops[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		onAdded(player)
	end
end

return FunnelService
