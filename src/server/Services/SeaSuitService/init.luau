--!strict
--[[
	SeaSuitService – Taucheranzug in der Unterwasserwelt (21.12.2026). Server, damit ihn alle Spieler sehen.

	Schaut alle `suit.checkInterval` Sekunden, wo jede Figur steht (Config/MapLook/SeaWorld):
	  in `sky.zone` einer Zone oder Player-Attribut "SeaSuit" = true -> Anzug an (Farbe je Zone)
	  sonst -> Anzug aus, Kleidung und Hautfarbe genau wie vorher
	Reine Optik: keine Werte, kein Tempo, keine Kollision. Bau des Anzugs: Kind-Modul `Anzug`.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Anzug = require(script:WaitForChild("Anzug") :: ModuleScript) :: any

local SeaSuitService = {}

type Worn = { character: Model, zone: string, remove: () -> () }

local worn: { [Player]: Worn } = {}
local zones: { { id: string, origin: Vector3 } } = {}

local function zoneAt(pos: Vector3, box: any): string?
	for _, z in zones do
		local p = pos - z.origin
		if p.X >= box.xMin and p.X <= box.xMax and p.Y >= box.yMin and p.Y <= box.yMax and p.Z >= box.zMin and p.Z <= box.zMax then
			return z.id
		end
	end
	return nil
end

local function takeOff(player: Player)
	local w = worn[player]
	if w then
		worn[player] = nil
		w.remove()
	end
end

local function check(player: Player, Sea: any)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local zone: string? = nil
	if character and humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		zone = zoneAt(root.Position, Sea.sky.zone)
		if zone == nil and player:GetAttribute("SeaSuit") == true then
			zone = ""
		end
	end
	local w = worn[player]
	if w and (w.character ~= character or w.zone ~= zone) then
		takeOff(player)
		w = nil
	end
	-- erst anziehen, wenn das Aussehen fertig geladen ist (sonst kommt die Kleidung danach wieder dazu)
	if w == nil and zone ~= nil and character and player:HasAppearanceLoaded() then
		local suit = Sea.suit
		worn[player] = { character = character, zone = zone, remove = Anzug.wear(character, suit, suit.accents[zone] or suit.accent) }
	end
end

function SeaSuitService:Init() end

function SeaSuitService:Start()
	local Sea = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("MapLook"):WaitForChild("SeaWorld") :: ModuleScript) :: any
	local Release = require(ReplicatedStorage.Shared.Config:WaitForChild("SeaRelease") :: ModuleScript) :: any
	if not (Sea.suit and Sea.suit.enabled) or not Release.available() then
		return
	end
	local world = Workspace:FindFirstChild(Sea.folderName)
	for _, s in Sea.sets do
		local folder = world and world:FindFirstChild(s.id)
		local origin = folder and folder:GetAttribute("Origin")
		if typeof(origin) == "Vector3" then
			table.insert(zones, { id = s.id, origin = origin })
		end
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		worn[player] = nil
	end)
	while true do
		for _, player in Players:GetPlayers() do
			local ok, err = pcall(check, player, Sea)
			if not ok then
				warn(`[SeaSuit] {player.Name}: {err}`)
			end
		end
		task.wait(Sea.suit.checkInterval)
	end
end

return SeaSuitService
