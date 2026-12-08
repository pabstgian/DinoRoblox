--!strict
--[[
	Vip – Zutritt zur VIP-Loge der neuen Map (nur live). Übernommen aus LobbyService (gleiche Regeln):
	  - Prompt mit Attribut LobbyAction = "VipEnter" (Tür) oder "VipExit" (innen), nur unter MapNeu.
	  - Server prüft Abstand, Rate-Limit (1/s), Kampf/Handel, Gamepass (MonetizationService.ownsPass).
	  - Besitzer werden zu VipInside versetzt, zurück zu VipOutside. Andere bekommen den Hinweis.
	Jedes Zeitalter hat eine eigene Loge: Die Marker kommen aus dem Zonen-Model des ausgelösten Prompts.
	Hinweise gehen über das bestehende Remote Lobby.Notice { message, zone?, denied? } (LobbyController zeigt sie).
	LobbyService reagiert nur auf Prompts in seiner eigenen Lobby; doppelt verarbeitet wird nichts.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net") :: ModuleScript) :: any

local Teleport = require(script.Parent.Teleport)

local Vip = {}

type Deps = {
	config: any,
	getRoot: () -> Instance?,
}

local joinClock: { [Player]: number } = {}

--- Zonen-Model der Loge, in dem der Prompt steckt.
local function loungeOf(prompt: ProximityPrompt): Model?
	local node: Instance? = prompt.Parent
	while node do
		if node:IsA("Model") and node:GetAttribute("Zone") == "VipLounge" then
			return node
		end
		node = node.Parent
	end
	return nil
end

function Vip.start(deps: Deps)
	local cfg = deps.config
	local text = cfg.text
	local notice = Net.event("Lobby", "Notice")

	local function tell(player: Player, message: string, zone: string?, denied: boolean?)
		if player.Parent then
			notice:FireClient(player, { message = message, zone = zone, denied = denied })
		end
	end

	local function marker(lounge: Model, name: string): BasePart?
		local found = lounge:FindFirstChild(name, true)
		return if found and found:IsA("BasePart") then found else nil
	end

	local function onTriggered(prompt: ProximityPrompt, player: Player)
		local action = prompt:GetAttribute("LobbyAction")
		if action ~= "VipEnter" and action ~= "VipExit" then
			return
		end
		local root = deps.getRoot()
		if not root or not prompt:IsDescendantOf(root) then
			return
		end
		local lounge = loungeOf(prompt)
		local anchor = prompt.Parent
		local _, hrp = Teleport.characterParts(player)
		if not lounge or not anchor or not anchor:IsA("BasePart") or not hrp then
			return
		end
		if (hrp.Position - anchor.Position).Magnitude > prompt.MaxActivationDistance + cfg.vip.serverDistanceSlack then
			return
		end
		if not Net.rateLimit(player, "Map.Vip", 1) then
			return
		end
		if action == "VipExit" then
			local outside = marker(lounge, "VipOutside")
			if outside and Teleport.to(player, outside.CFrame) then
				tell(player, text.vipLeft, "VipLounge", false)
			end
			return
		end
		if Teleport.isBusy(player) then
			tell(player, text.vipBusy)
			return
		end
		local okPass, owns = Teleport.callService("MonetizationService", "ownsPass", player, cfg.vip.passKey)
		if okPass and owns == true then
			local inside = marker(lounge, "VipInside")
			if inside and Teleport.to(player, inside.CFrame) then
				tell(player, text.vipWelcome, "VipLounge", false)
			end
			return
		end
		local okLoaded, loaded = Teleport.callService("MonetizationService", "isOwnershipLoaded", player)
		local joined = joinClock[player] or 0
		if okLoaded and loaded ~= true and os.clock() - joined < cfg.vip.ownershipWaitSeconds then
			tell(player, text.vipChecking)
			return
		end
		tell(player, text.vipDenied, "VipLounge", true)
	end

	for _, player in Players:GetPlayers() do
		joinClock[player] = os.clock()
	end
	Players.PlayerAdded:Connect(function(player)
		joinClock[player] = os.clock()
	end)
	Players.PlayerRemoving:Connect(function(player)
		joinClock[player] = nil
	end)
	ProximityPromptService.PromptTriggered:Connect(onTriggered)
end

return Vip
