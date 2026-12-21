--!strict
--[[
	LuckBarService – Glücksbalken (Pity-Balken), 18.12.2026 (Wunsch des Nutzers).

	Regel und Zahlen: ReplicatedStorage.Shared.Config.LuckBar. Kurz: jedes geöffnete Ei füllt den Balken; ist er
	voll, ist der nächste Dino mindestens Mythisch (Secret nie garantiert), danach 0. Ein Dino, der ohnehin Mythisch
	oder Secret ist, setzt ihn ebenfalls auf 0.

	Speicher: profile.extra.LuckBar (Zahl, Punkte). Fehlt das Feld (alte Spielstände), gilt 0. Der Rebirth lässt den
	Balken stehen.

	DrawService (alle Eier laufen über rollEggCards: Kauf, Auto Open, Geschenke, Pass- und Hybrid-Eier):
	  local ctx = LuckBarService.beginRoll(player, egg, pool, eggPools)   -- vor dem Würfeln, merkt den Stand
	  rarity, forced, list = LuckBarService.applyRoll(ctx, rarity, pool)  -- je Dino, nach dem Würfeln;
	                                                    list ~= nil: Dino aus DIESER Liste statt pool[rarity]
	  LuckBarService.commitRoll(player)                    -- erst NACH erfolgreichem PlayerData.exchange
	Schlägt der Kauf fehl, wird der gemerkte Stand nicht gespeichert (der nächste beginRoll überschreibt ihn).

	Eier ohne Mythische im Pool (heute Platz 1 und 2 jedes Zeitalters): der garantierte Dino ist ein Mythischer aus
	dem nächsten Ei desselben Zeitalters, das einen hat (Platz 3..6, nie das Spezial-Ei). Pass-Hybrid-Ei ohne
	Mythische (eigener Pool) oder kein Ersatz gefunden: der Balken bleibt voll und wirkt beim nächsten Ei.

	Öffentlich (z. B. Shop, Secret-Jäger-Paket):
	  LuckBarService.addProgress(player, fraction) -> (ok, value)   fraction 0..1 vom vollen Balken (0.5 = halb),
	                                                               gedeckelt bei voll. Wartet nie.
	  LuckBarService.addPoints(player, points) -> (ok, value)
	  LuckBarService.get(player) -> (value, max)
	  LuckBarService.setValue(player, value) -> (ok, value)          (Tests/Admin)

	Remotes (Net, System "LuckBar"): State (Server -> Client { value, max, full, forced? }), Request (Client -> Server).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigModule = Shared:WaitForChild("Config")
local Settings: any = require(ConfigModule:WaitForChild("LuckBar") :: ModuleScript)
local Eggs: any = require(ConfigModule:WaitForChild("Eggs") :: ModuleScript)
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local PlayerData: any = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Data") :: ModuleScript)

local SYSTEM = "LuckBar"
local FIELD = "LuckBar"

local LuckBarService = {}

local remotes: { [string]: any } = {}

type RollCtx = {
	player: Player,
	value: number,
	max: number,
	points: number,
	forced: boolean,
	changed: boolean,
	--- Ersatz-Liste (Mythische eines anderen Eis), falls der Pool selbst keine hat; nil = keiner
	fallback: { string }?,
}
--- Gemerkter Stand eines laufenden Würfelns (zwischen beginRoll und commitRoll wird nie gewartet).
local pending: { [Player]: RollCtx } = {}

local function maxPoints(): number
	local m = tonumber(Settings.max) or 300
	return math.max(1, math.floor(m))
end

local function clampValue(v: any): number
	local n = tonumber(v)
	if n == nil or n ~= n then
		return 0
	end
	return math.clamp(math.floor(n + 0.5), 0, maxPoints())
end

local function readValue(player: Player): number
	local profile = PlayerData.getProfile(player)
	if type(profile) ~= "table" or type(profile.extra) ~= "table" then
		return 0
	end
	return clampValue(profile.extra[FIELD])
end

local function send(player: Player, forced: boolean?)
	if remotes.State == nil or player.Parent ~= Players then
		return
	end
	local value = readValue(player)
	local max = maxPoints()
	remotes.State:FireClient(player, {
		value = value,
		max = max,
		full = value >= max,
		forced = if forced then true else nil,
	})
end

local function write(player: Player, value: number): boolean
	local clamped = clampValue(value)
	local ok = PlayerData.update(player, function(p: any)
		if type(p.extra) ~= "table" then
			p.extra = {}
		end
		p.extra[FIELD] = clamped
	end)
	return ok == true
end

local function pointsFor(egg: any): number
	local kind = if type(egg) == "table" then egg.kind else nil
	local byKind = if type(kind) == "string" and type(Settings.pointsByKind) == "table" then Settings.pointsByKind[kind] else nil
	local points = tonumber(byKind) or tonumber(Settings.pointsPerEgg) or 1
	return math.max(0, points)
end

---------------------------------------------------------------------------
-- Öffentlich
---------------------------------------------------------------------------

function LuckBarService.get(player: Player): (number, number)
	return readValue(player), maxPoints()
end

function LuckBarService.setValue(player: Player, value: number): (boolean, number)
	if typeof(player) ~= "Instance" or not player:IsA("Player") or not PlayerData.isLoaded(player) then
		return false, 0
	end
	local ok = write(player, value)
	send(player)
	return ok, readValue(player)
end

function LuckBarService.addPoints(player: Player, points: number): (boolean, number)
	if typeof(player) ~= "Instance" or not player:IsA("Player") or not PlayerData.isLoaded(player) then
		return false, 0
	end
	local n = tonumber(points)
	if n == nil or n ~= n then
		return false, readValue(player)
	end
	return LuckBarService.setValue(player, readValue(player) + n)
end

--- fraction 0..1 vom vollen Balken (0.5 = halb gefüllt dazu). Gedeckelt bei voll. Wartet nie.
function LuckBarService.addProgress(player: Player, fraction: number): (boolean, number)
	local f = tonumber(fraction)
	if f == nil or f ~= f then
		return false, 0
	end
	return LuckBarService.addPoints(player, math.clamp(f, -1, 1) * maxPoints())
end

---------------------------------------------------------------------------
-- DrawService (Würfeln)
---------------------------------------------------------------------------

local function nonEmpty(list: any): boolean
	return type(list) == "table" and #list > 0
end

--- Mythische aus dem nächsten Ei desselben Zeitalters (höherer Platz, kein Spezial-Ei), wenn der Pool keine hat.
local function findFallback(egg: any, pool: any, eggPools: any): { string }?
	local target = Settings.guaranteedRarity or "Mythic"
	if type(pool) ~= "table" or nonEmpty(pool[target]) or type(egg) ~= "table" or type(eggPools) ~= "table" then
		return nil
	end
	-- Nur für den normalen Pool des Eis (Pass-Hybrid-Ei: eigener Pool -> kein fremder Nicht-Hybrid)
	if eggPools[egg.id] ~= pool then
		return nil
	end
	local best: any = nil
	for _, other in Eggs.list do
		if other.age == egg.age and other.kind ~= "Special" and (tonumber(other.slot) or 0) > (tonumber(egg.slot) or 0) then
			local otherPool = eggPools[other.id]
			if otherPool and nonEmpty(otherPool[target]) and (best == nil or other.slot < best.slot) then
				best = other
			end
		end
	end
	return if best then eggPools[best.id][target] else nil
end

function LuckBarService.beginRoll(player: Player?, egg: any, pool: any?, eggPools: any?): RollCtx?
	if player == nil or not PlayerData.isLoaded(player) then
		return nil
	end
	local ctx: RollCtx = {
		player = player,
		value = readValue(player),
		max = maxPoints(),
		points = pointsFor(egg),
		forced = false,
		changed = false,
		fallback = findFallback(egg, pool, eggPools),
	}
	pending[player] = ctx
	return ctx
end

--- Je Dino nach dem Würfeln. Balken voll -> mindestens die garantierte Seltenheit (Mythisch), dann 0.
--- Kommt ohnehin Mythisch/Secret -> 0. Sonst + Punkte. Rückgabe (Seltenheit, erzwungen?, Liste?): Liste ~= nil heißt
--- "Dino aus dieser Liste ziehen" (Mythische eines anderen Eis, weil der Pool keine hat).
function LuckBarService.applyRoll(ctx: RollCtx?, rarity: string?, pool: any): (string?, boolean, { string }?)
	if ctx == nil or rarity == nil then
		return rarity, false, nil
	end
	local resets = Settings.resetRarities or {}
	ctx.changed = true
	if resets[rarity] then
		ctx.value = 0
		return rarity, false, nil
	end
	if ctx.value >= ctx.max then
		local target = Settings.guaranteedRarity or "Mythic"
		if type(pool) == "table" and nonEmpty(pool[target]) then
			ctx.value = 0
			ctx.forced = true
			return target, true, nil
		end
		if ctx.fallback ~= nil then
			ctx.value = 0
			ctx.forced = true
			return target, true, ctx.fallback
		end
		-- Kein Mythischer erreichbar: Balken bleibt voll, wirkt beim nächsten passenden Ei
		return rarity, false, nil
	end
	ctx.value = math.min(ctx.max, ctx.value + ctx.points)
	return rarity, false, nil
end

--- Nach erfolgreichem Kauf/Geschenk: gemerkten Stand speichern und an den Client schicken. Wartet nie.
function LuckBarService.commitRoll(player: Player)
	local ctx = pending[player]
	pending[player] = nil
	if ctx == nil or not ctx.changed then
		return
	end
	write(player, ctx.value)
	send(player, ctx.forced)
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

local function sendWhenLoaded(player: Player)
	local deadline = os.clock() + 60
	while player.Parent == Players and not PlayerData.isLoaded(player) and os.clock() < deadline do
		task.wait(0.5)
	end
	if player.Parent == Players and PlayerData.isLoaded(player) then
		send(player)
	end
end

function LuckBarService:Init()
	remotes.State = Net.event(SYSTEM, "State")
	remotes.Request = Net.event(SYSTEM, "Request")
end

function LuckBarService:Start()
	remotes.Request.OnServerEvent:Connect(function(player: Player)
		if not Net.rateLimit(player, "LuckBar.Request", 2) then
			return
		end
		task.spawn(sendWhenLoaded, player)
	end)
	Players.PlayerAdded:Connect(function(player)
		task.spawn(sendWhenLoaded, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(sendWhenLoaded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		pending[player] = nil
	end)
end

return LuckBarService
