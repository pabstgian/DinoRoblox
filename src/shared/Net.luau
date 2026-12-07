--!strict
--[[
	Net – gemeinsamer Zugang zu RemoteEvents und RemoteFunctions.

	Alle Remotes liegen in ReplicatedStorage.Remotes.<System>.<Name>.
	Der Server legt sie an, der Client wartet darauf. So kommen sich die Systeme nicht in die Quere.

	Server:
	    local Net = require(ReplicatedStorage.Shared.Net)
	    local drawRemote = Net.event("Draw", "RequestDraw")        -- RemoteEvent
	    drawRemote.OnServerEvent:Connect(function(player, portalId) ... end)
	    local getOdds = Net.func("Draw", "GetOdds")               -- RemoteFunction
	    getOdds.OnServerInvoke = function(player, portalId) ... end

	Client:
	    local drawRemote = Net.event("Draw", "RequestDraw")        -- wartet, bis der Server es angelegt hat
	    drawRemote:FireServer("Kreide")

	Regeln:
	- System-Name = Name des Dienstes ohne "Service" (z.B. "Draw", "Battle", "Trade").
	- Der Server prüft JEDEN Parameter vom Client (Typ, Bereich, Besitz). Der Client entscheidet nie über Werte.
	- Für häufige Client-Anfragen `Net.rateLimit(player, key, perSecond)` benutzen.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local IS_SERVER = RunService:IsServer()
local CLIENT_TIMEOUT = 30

local Net = {}

local function getRoot(): Folder
	if IS_SERVER then
		local root = ReplicatedStorage:FindFirstChild("Remotes")
		if not root then
			local folder = Instance.new("Folder")
			folder.Name = "Remotes"
			folder.Parent = ReplicatedStorage
			root = folder
		end
		return root :: Folder
	end
	return ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

local function getSystemFolder(system: string): Folder
	local root = getRoot()
	if IS_SERVER then
		local folder = root:FindFirstChild(system)
		if not folder then
			local f = Instance.new("Folder")
			f.Name = system
			f.Parent = root
			folder = f
		end
		return folder :: Folder
	end
	local folder = root:WaitForChild(system, CLIENT_TIMEOUT)
	assert(folder, `[Net] Remote-Ordner '{system}' nicht gefunden`)
	return folder :: Folder
end

local function getOrCreate(system: string, name: string, className: string): Instance
	local folder = getSystemFolder(system)
	if IS_SERVER then
		local existing = folder:FindFirstChild(name)
		if existing then
			assert(existing.ClassName == className, `[Net] {system}.{name} existiert schon als {existing.ClassName}`)
			return existing
		end
		local remote = Instance.new(className)
		remote.Name = name
		remote.Parent = folder
		return remote
	end
	local remote = folder:WaitForChild(name, CLIENT_TIMEOUT)
	assert(remote, `[Net] Remote '{system}.{name}' nicht gefunden`)
	return remote :: Instance
end

--- RemoteEvent (zuverlässig).
function Net.event(system: string, name: string): RemoteEvent
	return getOrCreate(system, name, "RemoteEvent") :: RemoteEvent
end

--- UnreliableRemoteEvent (für häufige, verlierbare Updates, z.B. Positionen).
function Net.unreliable(system: string, name: string): UnreliableRemoteEvent
	return getOrCreate(system, name, "UnreliableRemoteEvent") :: UnreliableRemoteEvent
end

--- RemoteFunction (Client fragt, Server antwortet). Nie vom Server zum Client aufrufen.
function Net.func(system: string, name: string): RemoteFunction
	return getOrCreate(system, name, "RemoteFunction") :: RemoteFunction
end

-- Einfaches Token-Bucket-Limit pro Spieler und Schlüssel (nur Server).
local buckets: { [Player]: { [string]: { tokens: number, last: number } } } = {}

--- true, wenn die Anfrage erlaubt ist. perSecond = erlaubte Anfragen pro Sekunde (Burst = 2× perSecond).
function Net.rateLimit(player: Player, key: string, perSecond: number): boolean
	-- Agent 35: Spieler, die schon weg sind, bekommen keinen neuen Eimer. Sonst legt eine späte
	-- Anfrage nach PlayerRemoving den Eintrag wieder an und er wird nie mehr aufgeräumt.
	if player.Parent == nil then
		return false
	end
	local now = os.clock()
	local byPlayer = buckets[player]
	if not byPlayer then
		byPlayer = {}
		buckets[player] = byPlayer
	end
	-- Agent 35: Burst ist mindestens 1. Bei perSecond < 0.5 lag der Burst sonst unter 1 und die
	-- Anfrage war für immer gesperrt (der Eimer konnte nie ein ganzes Token erreichen).
	local burst = math.max(1, perSecond * 2)
	local bucket = byPlayer[key]
	if not bucket then
		bucket = { tokens = burst, last = now }
		byPlayer[key] = bucket
	end
	bucket.tokens = math.min(burst, bucket.tokens + (now - bucket.last) * perSecond)
	bucket.last = now
	if bucket.tokens >= 1 then
		bucket.tokens -= 1
		return true
	end
	return false
end

if IS_SERVER then
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)
end

return Net
