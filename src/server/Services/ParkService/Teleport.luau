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

--[[
	Eier statt Packs 09.12.2026: Spawn der Lobby im Zeitalter des Spielers aus MapService
	(MapService.getSpawn(MapService.getAgeOf(player))). Nur wenn MapService da ist und die Karte läuft (sonst nil).
	Verzögert geladen und geschützt (MapService darf fehlen oder aus sein, Map.enabled = false).
]]
local function mapSpawn(player: Player?): BasePart?
	if player == nil then
		return nil
	end
	local ok, spawn = pcall(function(): any
		local services = script.Parent and script.Parent.Parent
		local module = if services then services:FindFirstChild("MapService") else nil
		if module == nil or not module:IsA("ModuleScript") then
			return nil
		end
		local MapService = (require :: any)(module)
		if type(MapService) ~= "table" or type(MapService.getSpawn) ~= "function" or type(MapService.getAgeOf) ~= "function" then
			return nil
		end
		local age = MapService.getAgeOf(player)
		if type(age) ~= "string" or age == "" then
			return nil
		end
		return MapService.getSpawn(age)
	end)
	if ok and typeof(spawn) == "Instance" and spawn:IsA("BasePart") and spawn.Parent ~= nil then
		return spawn
	end
	return nil
end

--- 15.12.2026 (Wunsch des Nutzers): Vor dem Rückweg aus dem Park das Zeitalter auf das höchste offene setzen,
--- damit der Spieler dort ankommt (AgeService.moveToHighest). Geschützt, AgeService darf fehlen.
function Teleport.prepareReturn(player: Player)
	pcall(function()
		local services = script.Parent and script.Parent.Parent
		local module = if services then services:FindFirstChild("AgeService") else nil
		if module == nil or not module:IsA("ModuleScript") then
			return
		end
		local AgeService = (require :: any)(module)
		if type(AgeService) == "table" and type(AgeService.moveToHighest) == "function" then
			AgeService.moveToHighest(player, false)
		end
	end)
end

--- Ziel für den Rückweg in die Lobby.
--- `saved` = Position des Spielers vor dem Besuch (oder nil).
--- Eier statt Packs 09.12.2026: `player` (optional) = zuerst der Spawn seines Zeitalters (MapService), danach wie
--- bisher LobbySpawn (Tag, Name), gemerkte Position, irgendein SpawnLocation, Ersatz-Position.
function Teleport.getLobbyCFrame(saved: CFrame?, player: Player?): CFrame
	local ageSpawn = mapSpawn(player)
	if ageSpawn ~= nil then
		return aboveSpawn(ageSpawn)
	end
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
