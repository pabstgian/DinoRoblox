--!strict
--[[
	Teleport – Helfer für Travel.luau (nur Server, nur live; Vip.luau entfällt seit 09.12.2026):
	  Teleport.characterParts(player) -> (Model?, BasePart?, Humanoid?)   nur lebende Figuren
	  Teleport.to(player, cframe): boolean                               Figur versetzen (mit Streaming-Anfrage)
	  Teleport.isBusy(player): boolean                                   im Kampf (Attribut InBattle) oder Handel
	  Teleport.callService(name, fn, ...)                                 Dienst verzögert aufrufen (pcall)
]]

local Workspace = game:GetService("Workspace")

local Teleport = {}

local function getSibling(name: string): any
	local services = script.Parent.Parent
	local module = if services then services:FindFirstChild(name) else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	return if ok then result else nil
end

function Teleport.callService(serviceName: string, fnName: string, ...: any): (boolean, any)
	local service = getSibling(serviceName)
	if service == nil or type(service[fnName]) ~= "function" then
		return false, nil
	end
	return pcall(service[fnName], ...)
end

function Teleport.characterParts(player: Player): (Model?, BasePart?, Humanoid?)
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

function Teleport.to(player: Player, target: CFrame): boolean
	local character, root, humanoid = Teleport.characterParts(player)
	if not character or not root or not humanoid then
		return false
	end
	if Workspace.StreamingEnabled then
		-- STUDIO-TEST: Ziel laden lassen, bevor die Figur dorthin springt (andere Zeitalter liegen 4000 Studs weit weg).
		pcall(function()
			player:RequestStreamAroundAsync(target.Position, 3)
		end)
		character, root, humanoid = Teleport.characterParts(player)
		if not character or not root or not humanoid then
			return false
		end
	end
	humanoid.Sit = false
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	character:PivotTo(target)
	return true
end

function Teleport.isBusy(player: Player): boolean
	if player:GetAttribute("InBattle") == true then
		return true
	end
	local ok, trading = Teleport.callService("TradeService", "isTrading", player)
	return ok and trading == true
end

return Teleport
