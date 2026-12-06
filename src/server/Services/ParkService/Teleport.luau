--!strict
--[[
	Teleport – sicheres Versetzen des Charakters (Park besuchen, zurück in die Lobby).

	Läuft nur auf dem Server. Alle Werte stehen in Config/Park.luau (`visit`, `lobby`).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ParkConfig = require(ReplicatedStorage.Shared.Config.Park)

local Teleport = {}

local function aboveSpawn(part: BasePart): CFrame
	return part.CFrame * CFrame.new(0, part.Size.Y / 2 + ParkConfig.visit.teleportHeight, 0)
end

--- Ziel für den Rückweg in die Lobby.
--- `saved` = Position des Spielers vor dem Besuch (oder nil).
function Teleport.getLobbyCFrame(saved: CFrame?): CFrame
	local lobby = ParkConfig.lobby
	for _, inst in CollectionService:GetTagged(lobby.spawnTag) do
		if inst:IsA("BasePart") then
			return aboveSpawn(inst)
		end
	end
	local named = Workspace:FindFirstChild(lobby.spawnName, true)
	if named and named:IsA("BasePart") then
		return aboveSpawn(named)
	end
	if saved then
		return saved + Vector3.new(0, 2, 0)
	end
	local spawnPart = Workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	if spawnPart then
		return aboveSpawn(spawnPart)
	end
	return CFrame.new(lobby.fallbackPosition)
end

local function getRoot(player: Player): (Model?, BasePart?, Humanoid?)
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

--- true, wenn der Charakter lebt und ein Ziel erreichbar ist (zum Vorprüfen).
function Teleport.canTravel(player: Player): boolean
	local character = getRoot(player)
	return character ~= nil
end

--- Aktuelle Position des Charakters oder nil.
function Teleport.getPosition(player: Player): CFrame?
	local _, root = getRoot(player)
	return if root then root.CFrame else nil
end

--[[
	Versetzt den Charakter auf `cframe` (Position der HumanoidRootPart).
	`isCurrent` wird nach dem Warten (Streaming) erneut gefragt: false = ein neuerer Auftrag hat
	übernommen, dann wird nichts mehr bewegt. Rückgabe: true, wenn versetzt wurde.
]]
function Teleport.to(player: Player, cframe: CFrame, isCurrent: () -> boolean): boolean
	local character, root, humanoid = getRoot(player)
	if not character or not root or not humanoid then
		return false
	end
	if Workspace.StreamingEnabled then
		-- Ziel zuerst laden lassen, sonst fällt der Charakter durch den noch nicht geladenen Boden.
		pcall(function()
			player:RequestStreamAroundAsync(cframe.Position, ParkConfig.visit.streamTimeout)
		end)
		if not isCurrent() then
			return false
		end
		character, root, humanoid = getRoot(player)
		if not character or not root or not humanoid then
			return false
		end
	end
	humanoid.Sit = false
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	character:PivotTo(cframe)
	return true
end

return Teleport
