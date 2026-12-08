--!strict
--[[
	Vip – Zutritt zur VIP-Lounge der neuen Map (nur live). Übernommen aus LobbyService (gleiche Regeln):
	  - Prompt mit Attribut LobbyAction = "VipEnter" (Tür) oder "VipExit" (innen), nur unter MapNeu.
	  - Server prüft Abstand, Rate-Limit (1/s), Kampf/Handel, Gamepass (MonetizationService.ownsPass).
	  - Besitzer werden zu VipInside versetzt, zurück zu VipOutside. Andere bekommen den Hinweis.
	Hinweise gehen über das bestehende Remote Lobby.Notice { message, zone?, denied? } (LobbyController zeigt sie).
	LobbyService reagiert nur auf Prompts in seiner eigenen Lobby; doppelt verarbeitet wird nichts.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net") :: ModuleScript) :: any

local Vip = {}

type Deps = {
	config: any,
	getRoot: () -> Instance?,
	getZone: (name: string) -> Model?,
}

local joinClock: { [Player]: number } = {}

local function getSibling(name: string): any
	local services = script.Parent.Parent
	local module = if services then services:FindFirstChild(name) else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	return if ok then result else nil
end

local function callService(serviceName: string, fnName: string, ...: any): (boolean, any)
	local service = getSibling(serviceName)
	if service == nil or type(service[fnName]) ~= "function" then
		return false, nil
	end
	return pcall(service[fnName], ...)
end

local function characterParts(player: Player): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	if not character then
		return nil, nil, nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return nil, nil, nil
	end
	return character, root, humanoid
end

local function teleport(player: Player, target: BasePart): boolean
	local character, root, humanoid = characterParts(player)
	if not character or not root or not humanoid then
		return false
	end
	if Workspace.StreamingEnabled then
		-- STUDIO-TEST: Ziel laden lassen, bevor die Figur dorthin springt.
		pcall(function()
			player:RequestStreamAroundAsync(target.Position, 3)
		end)
		character, root, humanoid = characterParts(player)
		if not character or not root or not humanoid then
			return false
		end
	end
	humanoid.Sit = false
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	character:PivotTo(target.CFrame)
	return true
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

	local function marker(name: string): BasePart?
		local model = deps.getZone("VipLounge")
		local found = if model then model:FindFirstChild(name, true) else nil
		return if found and found:IsA("BasePart") then found else nil
	end

	local function isBusy(player: Player): boolean
		if player:GetAttribute("InBattle") == true then
			return true
		end
		local ok, trading = callService("TradeService", "isTrading", player)
		return ok and trading == true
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
		local anchor = prompt.Parent
		local _, hrp = characterParts(player)
		if not anchor or not anchor:IsA("BasePart") or not hrp then
			return
		end
		if (hrp.Position - anchor.Position).Magnitude > prompt.MaxActivationDistance + cfg.vip.serverDistanceSlack then
			return
		end
		if not Net.rateLimit(player, "Map.Vip", 1) then
			return
		end
		if action == "VipExit" then
			local outside = marker("VipOutside")
			if outside and teleport(player, outside) then
				tell(player, text.vipLeft, "VipLounge", false)
			end
			return
		end
		if isBusy(player) then
			tell(player, text.vipBusy)
			return
		end
		local okPass, owns = callService("MonetizationService", "ownsPass", player, cfg.vip.passKey)
		if okPass and owns == true then
			local inside = marker("VipInside")
			if inside and teleport(player, inside) then
				tell(player, text.vipWelcome, "VipLounge", false)
			end
			return
		end
		local okLoaded, loaded = callService("MonetizationService", "isOwnershipLoaded", player)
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
