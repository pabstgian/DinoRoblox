--!strict
--[[
	MonetizationService/Boosts.luau – Server-Boosts (Shop-Ausbau 08.12.2026).

	Ein Spieler kauft, ALLE im Server profitieren:
	  - Server-Glück ×2 / ×5 (Produkte ServerLuck2x / ServerLuck5x, Config Monetization.serverLuck)
	  - Meteor-Nuke (Produkt MeteorNuke, Config Monetization.meteorNuke): Einschlag in der Lobby, alle
	    Dino-Modelle kurz versteinert (NUR Client-Optik, Inventare bleiben unberührt), danach
	    "Nach dem Einschlag" ×2 für alle ausser dem Käufer.

	Zustand liegt NUR im Arbeitsspeicher dieses Servers (schliesst der Server, endet alles).
	Gutgeschrieben wird ausschliesslich aus ProcessReceipt (MonetizationService.makeGrant, genau einmal pro
	PurchaseId über Data.processReceipt). Kein Remote kann Server-Glück, Nachglühen oder den Meteor auslösen:
	die Remotes hier sind nur Anzeige (Boosts, Announcement, MeteorStrike) und Abfrage (GetBoosts).

	API (nur für MonetizationService):
	    Boosts.init(deps)                                   -- Remotes anlegen (in MonetizationService:Init)
	    Boosts.start()                                      -- Spieler-Ereignisse, 30-s-Abgleich
	    Boosts.getForPlayer(player) -> (Faktor, Quelle, Ablaufzeit)
	    Boosts.build(player) -> Boosts-Nutzlast (Vertrag docs/SCHNITTSTELLEN.md)
	    Boosts.checkServerLuck(tier) -> (ok, code?, text?)  -- weicher Deckel vor dem Kauf-Fenster
	    Boosts.grantServerLuck(buyer, tier) -> boolean       -- wartet NIE (in Data.processReceipt)
	    Boosts.checkNuke() -> (ok, code?, text?, availableAt?)
	    Boosts.canQueueNuke() -> boolean                      -- vor den Profil-Änderungen der Gutschrift
	    Boosts.grantNuke(buyer) -> boolean                   -- wartet NIE (in Data.processReceipt)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Monetization = require(ConfigFolder:WaitForChild("Monetization")) :: any
local Luck = require(ConfigFolder:WaitForChild("Luck")) :: any

local SYSTEM = "Monetization"
local SYNC_SECONDS = 30

export type Deps = {
	Net: any,
	--- Nuke-Abklingzeit im Studio-Test (nil = normal).
	studioCooldownSeconds: () -> number?,
	--- Wird nach jeder Änderung aufgerufen (wartet nie): Status pushen, Glück neu schicken.
	onChanged: () -> (),
}

type Strike = {
	id: number,
	buyerName: string,
	buyerUserId: number,
	startedAt: number,
	impactAt: number,
	endsAt: number,
	impactPosition: Vector3?,
	fallSeconds: number,
	knockdownSeconds: number,
}

local Boosts = {}

local deps: Deps? = nil
local remotes: { [string]: any } = {}

-- Server-Glück: Stufe -> Ablaufzeit (Server-Unixzeit). Jede Stufe hat einen eigenen Zähler.
local serverTiers: { [string]: number } = {}
-- "Nach dem Einschlag": für alle ausser excludedUserId.
local afterglow = { multiplier = 1, expiresAt = 0, excludedUserId = 0 }
-- Meteor-Nuke: ab readyAt wieder kaufbar. queue = bezahlte Einschläge, die auf das Ende der Abklingzeit warten.
local nuke = {
	readyAt = 0,
	queue = {} :: { { name: string, userId: number } },
	active = nil :: Strike?,
	nextId = 0,
	timerRunning = false,
}

local function finite(value: any, default: number): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return default
	end
	return value
end

local function multiplierText(value: number): string
	if type(Luck.formatMultiplier) == "function" then
		local ok, text = pcall(Luck.formatMultiplier, value)
		if ok and type(text) == "string" then
			return text
		end
	end
	return "×" .. tostring(value)
end

local function changed()
	local d = deps
	if d then
		-- Eigene Ausführung: wartet nie im Aufrufer (z. B. in einer Gutschrift).
		task.defer(function()
			local ok, err = pcall(d.onChanged)
			if not ok then
				warn(`[Monetization/Boosts] onChanged: {tostring(err)}`)
			end
			for _, player in Players:GetPlayers() do
				Boosts.push(player)
			end
		end)
	end
end

--- Ruft changed() kurz nach `at` (Server-Unixzeit) auf, damit Ablauf sofort ankommt.
local function changedAt(at: number)
	local delaySeconds = at - os.time() + 0.5
	if delaySeconds > 0 and delaySeconds < 24 * 3600 then
		task.delay(delaySeconds, changed)
	end
end

local function tierDef(tier: any): any?
	if type(tier) ~= "string" then
		return nil
	end
	local tiers = Monetization.serverLuck and Monetization.serverLuck.tiers
	return if type(tiers) == "table" then tiers[tier] else nil
end

---------------------------------------------------------------------------
-- Server-Glück
---------------------------------------------------------------------------

--- Höchste aktive Server-Glück-Stufe: (Faktor, Ablaufzeit dieser Stufe). (1, 0) = keine.
local function bestServerLuck(now: number): (number, number)
	local best, bestExpiry = 1, 0
	for tier, expiresAt in serverTiers do
		local def = tierDef(tier)
		if def and expiresAt > now then
			local multiplier = math.max(finite(def.multiplier, 1), 1)
			if multiplier > best or (multiplier == best and expiresAt > bestExpiry) then
				best, bestExpiry = multiplier, expiresAt
			end
		end
	end
	return best, bestExpiry
end

--- Was für diesen Spieler gilt: (Faktor, Quelle "serverLuck"/"afterglow"/nil, Ablaufzeit).
--- Beide sind Server-Glück: es zählt der höhere (kein Stapeln innerhalb der Art, Luck.stacking).
function Boosts.getForPlayer(player: Player?): (number, string?, number)
	local now = os.time()
	local multiplier, expiresAt = bestServerLuck(now)
	local source: string? = if multiplier > 1 then "serverLuck" else nil
	if afterglow.expiresAt > now and afterglow.multiplier > 1 then
		local applies = player == nil or player.UserId ~= afterglow.excludedUserId
		if applies and afterglow.multiplier > multiplier then
			multiplier, source, expiresAt = afterglow.multiplier, "afterglow", afterglow.expiresAt
		end
	end
	local capped = if type(Luck.capFactor) == "function" then Luck.capFactor("server", multiplier) else multiplier
	return capped, source, if source then expiresAt else 0
end

--- Weicher Deckel vor dem Kauf-Fenster: Restzeit der Stufe + Wirkzeit <= maxQueuedSeconds.
function Boosts.checkServerLuck(tier: any): (boolean, string?, string?)
	local def = tierDef(tier)
	if def == nil then
		return false, "unknownKey", "Dieses Angebot gibt es nicht."
	end
	local cfg = Monetization.serverLuck
	local now = os.time()
	local remaining = math.max((serverTiers[tier] or 0) - now, 0)
	local maxQueued = finite(cfg.maxQueuedSeconds, 3600)
	if remaining + finite(def.seconds, 0) > maxQueued then
		return false,
			"serverLuckFull",
			Monetization.fill(Monetization.texts.serverLuckFull, { minutes = math.floor(maxQueued / 60) })
	end
	return true, nil, nil
end

--- Gutschrift (in Data.processReceipt, wartet NIE). Verlängert die Stufe, harter Deckel hardMaxSeconds.
--- Bezahlt ist bezahlt: der harte Deckel schneidet höchstens ab, er lehnt nie ab.
function Boosts.grantServerLuck(buyer: Player, tier: string): boolean
	local def = tierDef(tier)
	if def == nil then
		return false
	end
	local cfg = Monetization.serverLuck
	local now = os.time()
	local seconds = math.max(math.floor(finite(def.seconds, 0)), 0)
	if seconds <= 0 then
		return false
	end
	-- STUDIO-TEST: zwei Käufe kurz nacheinander: Zeit addiert sich (30 Min.), zwei Banner, Glück bei allen sofort neu.
	local current = math.max(serverTiers[tier] or 0, now)
	local expiresAt = math.min(current + seconds, now + math.max(finite(cfg.hardMaxSeconds, 7200), seconds))
	serverTiers[tier] = expiresAt

	local multiplier = math.max(finite(def.multiplier, 1), 1)
	local values = {
		name = buyer.DisplayName,
		multiplier = multiplierText(multiplier),
		minutes = math.floor(seconds / 60),
	}
	local payload = {
		kind = "serverLuck",
		title = Monetization.fill(Monetization.texts.serverLuckAnnounce, values),
		subtitle = Monetization.fill(Monetization.texts.serverLuckAnnounceSub, values),
		buyerName = buyer.DisplayName,
		buyerUserId = buyer.UserId,
		multiplier = multiplier,
		seconds = seconds,
		serverTime = now,
	}
	task.defer(function()
		if remotes.Announcement then
			remotes.Announcement:FireAllClients(payload)
		end
	end)
	print(`[Monetization] Server-Glück {tier} von {buyer.Name} ({buyer.UserId}) bis {expiresAt}.`)
	changed()
	changedAt(expiresAt)
	return true
end

---------------------------------------------------------------------------
-- Meteor-Nuke
---------------------------------------------------------------------------

local function nukeConfig(): any
	return Monetization.meteorNuke or {}
end

local function cooldownSeconds(): number
	local d = deps
	local studio = if d then d.studioCooldownSeconds() else nil
	if type(studio) == "number" and studio >= 0 then
		return studio
	end
	return math.max(finite(nukeConfig().cooldownSeconds, 600), 0)
end

--- Einschlagpunkt: LobbySpawn (Tag oder Name) + impactOffset. nil = Client nimmt seinen Ersatz.
-- STUDIO-TEST: Liegt der Einschlag sichtbar neben dem Spawn (nicht in einer Wand der Lobby)? Sonst impactOffset ändern.
local function impactPosition(): Vector3?
	local spawnPart: Instance? = nil
	for _, tagged in CollectionService:GetTagged("LobbySpawn") do
		if tagged:IsA("BasePart") and tagged:IsDescendantOf(Workspace) then
			spawnPart = tagged
			break
		end
	end
	if spawnPart == nil then
		local lobby = Workspace:FindFirstChild("Lobby")
		spawnPart = if lobby then lobby:FindFirstChild("LobbySpawn", true) else nil
	end
	if spawnPart == nil or not spawnPart:IsA("BasePart") then
		return nil
	end
	local offset = nukeConfig().impactOffset
	local vector = Vector3.zero
	if type(offset) == "table" then
		vector = Vector3.new(finite(offset[1], 0), finite(offset[2], 0), finite(offset[3], 0))
	end
	return (spawnPart :: BasePart).Position + vector
end

local function strikePayload(strike: Strike): { [string]: any }
	return {
		id = strike.id,
		buyerName = strike.buyerName,
		buyerUserId = strike.buyerUserId,
		impactPosition = strike.impactPosition,
		startedAt = strike.startedAt,
		impactAt = strike.impactAt,
		endsAt = strike.endsAt,
		fallSeconds = strike.fallSeconds,
		knockdownSeconds = strike.knockdownSeconds,
		serverTime = os.time(),
	}
end

local runQueue: () -> ()

--- Startet einen Einschlag jetzt (wartet nie; Ablauf in eigenen Timern).
local function startStrike(entry: { name: string, userId: number })
	local cfg = nukeConfig()
	local now = os.time()
	local fallSeconds = math.max(math.floor(finite(cfg.fallSeconds, 3)), 0)
	local knockdownSeconds = math.clamp(math.floor(finite(cfg.knockdownSeconds, 25)), 1, 120)
	nuke.nextId += 1
	local strike: Strike = {
		id = nuke.nextId,
		buyerName = entry.name,
		buyerUserId = entry.userId,
		startedAt = now,
		impactAt = now + fallSeconds,
		endsAt = now + fallSeconds + knockdownSeconds,
		impactPosition = impactPosition(),
		fallSeconds = fallSeconds,
		knockdownSeconds = knockdownSeconds,
	}
	nuke.active = strike
	-- Abklingzeit pro Server ab dem Einschlag.
	nuke.readyAt = strike.impactAt + cooldownSeconds()

	local glow = cfg.afterglow or {}
	local glowMultiplier = math.max(finite(glow.multiplier, 2), 1)
	local glowSeconds = math.max(math.floor(finite(glow.seconds, 300)), 0)
	local values = {
		name = entry.name,
		multiplier = multiplierText(glowMultiplier),
		minutes = math.floor(glowSeconds / 60),
	}
	local announcement = {
		kind = "meteorNuke",
		title = Monetization.fill(Monetization.texts.meteorAnnounce, values),
		subtitle = Monetization.fill(Monetization.texts.meteorAnnounceSub, values),
		buyerName = entry.name,
		buyerUserId = entry.userId,
		multiplier = glowMultiplier,
		seconds = glowSeconds,
		serverTime = now,
	}
	if remotes.Announcement then
		remotes.Announcement:FireAllClients(announcement)
	end
	if remotes.MeteorStrike then
		remotes.MeteorStrike:FireAllClients(strikePayload(strike))
	end
	print(`[Monetization] Meteor-Nuke {strike.id} von {entry.name} ({entry.userId}), Einschlag {strike.impactAt}.`)
	changed()

	-- Einschlag: "Nach dem Einschlag" für alle ausser dem Käufer.
	task.delay(fallSeconds, function()
		if glowSeconds > 0 and glowMultiplier > 1 then
			local at = os.time()
			afterglow.multiplier = glowMultiplier
			afterglow.expiresAt = at + glowSeconds
			afterglow.excludedUserId = entry.userId
			changed()
			changedAt(afterglow.expiresAt)
		end
	end)
	-- Ende der Versteinerung, danach evtl. nächster Einschlag aus der Schlange (nach der Abklingzeit).
	task.delay(fallSeconds + knockdownSeconds, function()
		if nuke.active == strike then
			nuke.active = nil
		end
		changed()
		runQueue()
	end)
end

--- Arbeitet die Schlange ab: nächster Einschlag, sobald die Abklingzeit vorbei ist.
runQueue = function()
	if nuke.timerRunning or nuke.active ~= nil or #nuke.queue == 0 then
		return
	end
	local waitSeconds = nuke.readyAt - os.time()
	if waitSeconds > 0 then
		nuke.timerRunning = true
		task.delay(waitSeconds + 0.25, function()
			nuke.timerRunning = false
			runQueue()
		end)
		return
	end
	local entry = table.remove(nuke.queue, 1)
	if entry then
		startStrike(entry)
	end
end

--- Kauf-Fenster erlaubt? Nein während der Abklingzeit, während eines Einschlags oder mit Schlange.
function Boosts.checkNuke(): (boolean, string?, string?, number?)
	local now = os.time()
	if nuke.active ~= nil or #nuke.queue > 0 then
		return false, "nukeBusy", Monetization.texts.nukeBusy, nil
	end
	if now < nuke.readyAt then
		local left = math.max(math.ceil(nuke.readyAt - now), 0)
		local text = Monetization.fill(
			Monetization.texts.nukeCooldown,
			{ time = string.format("%d:%02d", math.floor(left / 60), left % 60) }
		)
		return false, "nukeCooldown", text, nuke.readyAt
	end
	return true, nil, nil, nil
end

--- true, wenn grantNuke jetzt gelingt (sofort oder in die Schlange). Wartet nie. Vor den Profil-Änderungen der
--- Gutschrift prüfen, damit ein abgelehnter Kauf nichts halb gutschreibt.
function Boosts.canQueueNuke(): boolean
	if nuke.active == nil and #nuke.queue == 0 and os.time() >= nuke.readyAt then
		return true
	end
	return #nuke.queue < math.max(math.floor(finite(nukeConfig().queueMax, 3)), 0)
end

--- Gutschrift des Einschlags (in Data.processReceipt, wartet NIE). Max-Glück und Trophäe des Käufers
--- schreibt MonetizationService im selben Schritt gut. false = Schlange voll (Kauf bleibt offen,
--- Roblox versucht es später erneut; der Käufer verliert nichts).
function Boosts.grantNuke(buyer: Player): boolean
	local queueMax = math.max(math.floor(finite(nukeConfig().queueMax, 3)), 0)
	local entry = { name = buyer.DisplayName, userId = buyer.UserId }
	if nuke.active == nil and #nuke.queue == 0 and os.time() >= nuke.readyAt then
		task.defer(startStrike, entry)
		return true
	end
	if #nuke.queue >= queueMax then
		warn(`[Monetization] Meteor-Schlange voll: Kauf von {buyer.Name} bleibt offen (NotProcessedYet).`)
		return false
	end
	table.insert(nuke.queue, entry)
	task.defer(runQueue)
	changed()
	return true
end

---------------------------------------------------------------------------
-- Anzeige (Vertrag: docs/SCHNITTSTELLEN.md, Monetization.Boosts)
---------------------------------------------------------------------------

function Boosts.build(player: Player?): { [string]: any }
	local now = os.time()
	local tiers = {}
	local tierKeys = {}
	for tier in (Monetization.serverLuck and Monetization.serverLuck.tiers) or {} do
		table.insert(tierKeys, tier)
	end
	table.sort(tierKeys)
	for _, tier in tierKeys do
		local def = tierDef(tier)
		local expiresAt = serverTiers[tier] or 0
		if def and expiresAt > now then
			table.insert(tiers, { tier = tier, multiplier = finite(def.multiplier, 1), expiresAt = expiresAt })
		end
	end
	local serverMultiplier, serverExpiresAt = bestServerLuck(now)
	local yourMultiplier, yourSource, yourExpiresAt = Boosts.getForPlayer(player)
	local glowActive = afterglow.expiresAt > now
	local strike = nuke.active
	return {
		serverTime = now,
		serverLuck = {
			multiplier = serverMultiplier,
			expiresAt = if serverMultiplier > 1 then serverExpiresAt else 0,
			tiers = tiers,
		},
		afterglow = {
			multiplier = if glowActive then afterglow.multiplier else 1,
			expiresAt = if glowActive then afterglow.expiresAt else 0,
			appliesToYou = glowActive and (player == nil or player.UserId ~= afterglow.excludedUserId),
		},
		serverMultiplier = yourMultiplier,
		serverSource = yourSource,
		serverExpiresAt = yourExpiresAt,
		nuke = {
			readyAt = nuke.readyAt,
			queued = #nuke.queue,
			active = if strike then strikePayload(strike) else nil,
		},
	}
end

function Boosts.push(player: Player)
	if remotes.Boosts and player.Parent == Players then
		remotes.Boosts:FireClient(player, Boosts.build(player))
	end
end

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------

function Boosts.init(d: Deps)
	deps = d
	remotes.Boosts = d.Net.event(SYSTEM, "Boosts")
	remotes.Announcement = d.Net.event(SYSTEM, "Announcement")
	remotes.MeteorStrike = d.Net.event(SYSTEM, "MeteorStrike")
	remotes.GetBoosts = d.Net.func(SYSTEM, "GetBoosts")
	remotes.GetBoosts.OnServerInvoke = function(player: Player)
		if not d.Net.rateLimit(player, "Monetization.GetBoosts", 2) then
			return nil
		end
		local ok, result = pcall(Boosts.build, player)
		return if ok then result else nil
	end
end

function Boosts.start()
	Players.PlayerAdded:Connect(function(player: Player)
		task.delay(2, function()
			if player.Parent == Players then
				Boosts.push(player)
			end
		end)
	end)
	task.spawn(function()
		while true do
			task.wait(SYNC_SECONDS)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(Boosts.push, player)
				if not ok then
					warn(`[Monetization/Boosts] Abgleich: {tostring(err)}`)
				end
			end
		end
	end)
end

return Boosts
