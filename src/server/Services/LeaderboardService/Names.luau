--!strict
--[[
	LeaderboardService/Names.luau – Spielernamen für die Bestenlisten (zwischengespeichert).

	Players:GetNameFromUserIdAsync wartet und kann fehlschlagen (gesperrte oder gelöschte Konten,
	Ausfall). Deshalb: Zwischenspeicher, Pause nach Fehlern, nie ein Fehler nach aussen.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Settings: any = (require :: any)(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Leaderboards")
)

local Names = {}

local cache: { [number]: string } = {}
local cacheCount = 0
local failedAt: { [number]: number } = {}

local function remember(userId: number, name: string)
	if cache[userId] == nil then
		if cacheCount >= Settings.names.cacheMax then
			cache = {}
			cacheCount = 0
		end
		cacheCount += 1
	end
	cache[userId] = name
end

--- Name aus dem Zwischenspeicher oder von einem Spieler auf diesem Server. nil, wenn unbekannt. Wartet nicht.
function Names.getCached(userId: number): string?
	local cached = cache[userId]
	if cached then
		return cached
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		remember(userId, player.Name)
		return player.Name
	end
	return nil
end

--- Merkt sich den Namen eines Spielers auf diesem Server.
function Names.rememberPlayer(player: Player)
	remember(player.UserId, player.Name)
end

--- true, wenn eine Abfrage sinnvoll ist (unbekannt und kein kürzlicher Fehler).
function Names.needsLookup(userId: number): boolean
	if Names.getCached(userId) then
		return false
	end
	local failed = failedAt[userId]
	return failed == nil or os.clock() - failed >= Settings.names.retryAfterFailureSeconds
end

--- Fragt den Namen bei Roblox ab. WARTET. Rückgabe: Name oder nil (Fehler wird für später gemerkt).
function Names.lookup(userId: number): string?
	local cached = Names.getCached(userId)
	if cached then
		return cached
	end
	local ok, result = pcall(function(): string
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and type(result) == "string" and result ~= "" then
		failedAt[userId] = nil
		remember(userId, result)
		return result
	end
	failedAt[userId] = os.clock()
	return nil
end

--- Anzeigename: gemerkter Name oder der Platzhalter.
function Names.display(userId: number): string
	return Names.getCached(userId) or Settings.names.unknownName
end

return Names
