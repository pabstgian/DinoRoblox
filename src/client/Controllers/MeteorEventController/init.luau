--!nonstrict
--[[
	MeteorEventController – Anzeige des Meteoriten-Events (15.12.2026). Der Server (MeteorEventService) entscheidet alles.

	  Remote Warn    {startsAt, impactAt, rainEndsAt, endsAt, seed}  Meteoritenschauer (Umbau 15.12.2026): grosse Warnung oben
	                 (Alert.luau), Himmel sofort schwarz (Sky.luau), ein paar Sternschnuppen in der Vorwarnung, dann bis
	                 rainEndsAt ununterbrochen Deko-Meteore (aus `seed`, auf allen Clients gleich; Config decor: ausserhalb,
	                 Lobby-Rand, Arena), alle mit Krater (BigMeteor.decor)
	  Remote Strike  {strikes = {{id, position, impactAt, fallSeconds, endsAt}}}  Beute-Meteore: Anflug, Einschlag, Krater (BigMeteor.run)
	  Remote Picked  {position, loot, userId}  kleiner Lichtblitz, wenn jemand die Beute holt
	  Remote Notice  {text}                    Hinweis an den Spieler (Beute geholt, Inventar voll …)
	  Tag "MeteorLoot" (Beute-Modelle des Servers): schweben und drehen sich lokal; Rainbow-Eier wechseln die Farbe.
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local MeteorEgg = require(Shared:WaitForChild("Modules"):WaitForChild("MeteorEgg"))
local Cfg = require(Shared:WaitForChild("Config"):WaitForChild("MeteorEvent"))
local Map = require(Shared:WaitForChild("Config"):WaitForChild("Map"))
local BigMeteor = require(script:WaitForChild("BigMeteor"))
local Sky = require(script:WaitForChild("Sky"))
local Alert = require(script:WaitForChild("Alert"))

local MeteorEventController = {}

local localPlayer = Players.LocalPlayer
local LOOT_TAG = "MeteorLoot"
--- Meteore weiter weg als das (Studs) werden nicht gezeigt (andere Zeitalter-Lobbys liegen 4000 Studs entfernt).
local SHOW_DISTANCE = 900

local seenStrikes: { [number]: boolean } = {}
local started = false
local rainToken = 0
--- 16.12.2026: bis zu dieser Serverzeit läuft ein Event (Vorwarnung und Regen); so lange keine Umgebungs-Meteore.
local eventUntil = 0
--- Deko-Meteore weiter weg als das (Studs, Kamera) werden ausgelassen (Nebel, Leistung).
local DECOR_DISTANCE = 1300

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function isQuiet(): boolean
	return localPlayer:GetAttribute("InBattle") == true
end

local function cameraPosition(): Vector3?
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else nil
end

local function isNear(position: Vector3): boolean
	local here = cameraPosition()
	return here ~= nil and (here - position).Magnitude <= SHOW_DISTANCE
end

---------------------------------------------------------------------------
-- Remotes
---------------------------------------------------------------------------

--- Ort eines Deko-Meteors relativ zur Lobby-Mitte (lokal im Zeitalter). kind: "outside" | "edge" | "arena".
--- Rückgabe (x, z, Starthöhe über dem Zeitalter) – alles aus `rng`, damit jeder Client dasselbe rechnet.
--- 16.12.2026: neue Art "near" (Streifen direkt neben Lobby und Arena); `zone` (optional) liefert outsideMin/outsideMax.
local function decorSpot(kind: string, rng: Random, zone: any?): (number, number, number)
	local layout = Map.getLayout()
	local decor = zone or Cfg.decor
	local arena = layout.arena.outer
	if kind == "near" then
		-- 16.12.2026 (Wunsch des Nutzers): direkt neben Lobby (mit Tribüne) und Arena, nie hinein
		local pad = tonumber(Cfg.decor.nearPad) or 10
		local width = tonumber(Cfg.decor.nearWidth) or 120
		local lobby = layout.lobby.tribune
		local lxMin, lxMax = lobby.xMin - pad, lobby.xMax + pad
		local lzMin, lzMax = lobby.zMin - pad, arena.zMin + pad
		local axMin, axMax = arena.xMin - pad, arena.xMax + pad
		local azMin, azMax = arena.zMin - pad, arena.zMax + pad
		for _ = 1, 16 do
			local x = rng:NextNumber(axMin - width, axMax + width)
			local z = rng:NextNumber(lzMin - width, azMax + width)
			local inLobby = x > lxMin and x < lxMax and z > lzMin and z < lzMax
			local inArena = x > axMin and x < axMax and z > azMin and z < azMax
			if not inLobby and not inArena then
				return x, z, 300
			end
		end
		return axMax + width * 0.5, (azMin + azMax) / 2, 300
	elseif kind == "arena" then
		local inner = layout.arena.inner
		return rng:NextNumber(inner.xMin + 15, inner.xMax - 15), rng:NextNumber(inner.zMin + 18, inner.zMax - 15), 160
	elseif kind == "edge" then
		-- um den Platz herum (Tribüne, Nischen, Rand), nicht auf dem Beute-Feld
		for _ = 1, 12 do
			local x = rng:NextNumber(-135, 135)
			local z = rng:NextNumber(-190, 56)
			if math.abs(x) > 78 or math.abs(z) > 50 then
				return x, z, 220
			end
		end
		return 120, -150, 220
	end
	-- ausserhalb: Ring um die Lobby, nicht in die Arena
	for _ = 1, 12 do
		local angle = rng:NextNumber(0, math.pi * 2)
		local distance = rng:NextNumber(decor.outsideMin, decor.outsideMax)
		local x, z = math.cos(angle) * distance, math.sin(angle) * distance
		local inArena = x > arena.xMin - 20 and x < arena.xMax + 20 and z > arena.zMin - 20 and z < arena.zMax + 20
		if not inArena then
			return x, z, 420
		end
	end
	return -400, -300, 420
end

--- 16.12.2026: Ort-Art aus den Anteilen (feste Reihenfolge, damit alle Clients gleich würfeln).
local KIND_ORDER = { "near", "outside", "edge", "arena" }
local function pickKind(shares: any, roll: number): string
	local total = 0
	for _, kind in KIND_ORDER do
		total += math.max(tonumber(shares[kind]) or 0, 0)
	end
	if total <= 0 then
		return "outside"
	end
	roll *= total
	local last = "outside"
	for _, kind in KIND_ORDER do
		local share = math.max(tonumber(shares[kind]) or 0, 0)
		if share > 0 then
			last = kind
			if roll < share then
				return kind
			end
			roll -= share
		end
	end
	return last
end

--- Deko-Meteore während des Regens: Zeitplan aus dem Seed, Ort in der Lobby, in der die Kamera gerade ist.
local function startRain(info: any)
	if type(info.seed) ~= "number" or type(info.rainEndsAt) ~= "number" then
		return
	end
	rainToken += 1
	local token = rainToken
	local rng = Random.new(info.seed)
	local decor = Cfg.decor
	local count = math.max(math.floor(tonumber(decor.count) or 0), 0)
	local span = info.rainEndsAt - info.impactAt
	-- 16.12.2026: Deko-Krater verblassen nach decor.craterSeconds (Leistung bei vielen Meteoren)
	local craterSeconds = tonumber(decor.craterSeconds) or 0
	local fall = Cfg.fallSeconds or 3
	-- gemeinsame Flugrichtung des Schauers, jeder Meteor leicht anders
	local heading = rng:NextNumber(0, math.pi * 2)
	local shares = decor.shares
	local list = {}
	for i = 1, count do
		local at = info.impactAt + span * (i - 1 + rng:NextNumber()) / math.max(count, 1)
		local kind = pickKind(shares, rng:NextNumber())
		local x, z, top = decorSpot(kind, rng)
		local yaw = heading + rng:NextNumber(-0.35, 0.35)
		local reach = rng:NextNumber(220, 380)
		table.insert(list, {
			at = at,
			x = x,
			z = z,
			top = top,
			size = rng:NextNumber(Cfg.craterSize.decorMin, Cfg.craterSize.decorMax),
			rock = rng:NextNumber(8, 17),
			offset = Vector3.new(math.cos(yaw) * reach, rng:NextNumber(480, 640), math.sin(yaw) * reach),
		})
	end
	table.sort(list, function(a, b)
		return a.at < b.at
	end)
	task.spawn(function()
		for _, e in list do
			if rainToken ~= token then
				return
			end
			local launch = e.at - fall - serverNow()
			if launch > 0 then
				task.wait(launch)
			end
			if rainToken ~= token then
				return
			end
			local impactIn = e.at - serverNow()
			local here = cameraPosition()
			local age = if here then Map.ageAt(here) else nil
			if impactIn > -0.3 and here and age then
				local origin: Vector3 = Map.getAgeOrigin(age)
				local wx, wz = origin.X + e.x, origin.Z + e.z
				local dx, dz = wx - here.X, wz - here.Z
				if dx * dx + dz * dz < DECOR_DISTANCE * DECOR_DISTANCE then
					local ok, err = pcall(BigMeteor.decor, {
						x = wx,
						z = wz,
						topY = origin.Y + e.top,
						impactIn = math.max(impactIn, 0),
						fallSeconds = fall,
						endsAt = if craterSeconds > 0 then math.min(info.endsAt, e.at + craterSeconds) else info.endsAt,
						size = e.size,
						rock = e.rock,
						offset = e.offset,
						quiet = isQuiet(),
					})
					if not ok then
						warn(`[MeteorEvent] Deko-Meteor: {err}`)
					end
				end
			end
		end
	end)
end

---------------------------------------------------------------------------
-- Umgebungs-Meteore ausserhalb des Events (16.12.2026, Wunsch des Nutzers)
---------------------------------------------------------------------------
--- Ab und zu ein leuchtender Deko-Meteor neben Lobby und Arena (Config ambient). Zeitplan aus der Serverzeit: die Zeit ist
--- in Abschnitte von 60 / perMinute Sekunden geteilt, jeder Abschnitt hat einen Meteor mit eigenem Zufalls-Seed. Darum sehen
--- alle Spieler im selben Zeitalter denselben Meteor. Nie auf den Lobby-Platz, nie in die Arena; während des Events aus.
--- Kleine Krater, die nach `craterSeconds` verblassen, keine Beute, kein Wackeln.
local function startAmbient()
	task.spawn(function()
		local lastSlot = -math.huge
		while true do
			local amb = Cfg.ambient
			local perMinute = if type(amb) == "table" and amb.enabled then tonumber(amb.perMinute) or 0 else 0
			if perMinute <= 0 then
				task.wait(5)
				continue
			end
			local slotLength = 60 / perMinute
			local fall = Cfg.fallSeconds or 3
			local slot = math.max(math.floor(serverNow() / slotLength), lastSlot + 1)
			lastSlot = slot
			local rng = Random.new((slot % 1000003) * 7919 + 17)
			local at = (slot + rng:NextNumber(0.1, 0.9)) * slotLength
			local launchIn = at - fall - serverNow()
			if launchIn < -0.2 then
				continue
			end
			if launchIn > 0 then
				task.wait(launchIn)
			end
			local here = cameraPosition()
			local age = if here then Map.ageAt(here) else nil
			if serverNow() >= eventUntil and here and age then
				local kind = pickKind(amb.shares or { near = 1 }, rng:NextNumber())
				if kind ~= "near" and kind ~= "outside" then
					kind = "near"
				end
				local x, z, top = decorSpot(kind, rng, amb)
				local yaw = rng:NextNumber(0, math.pi * 2)
				local reach = rng:NextNumber(220, 380)
				local offset = Vector3.new(math.cos(yaw) * reach, rng:NextNumber(480, 640), math.sin(yaw) * reach)
				local craterSize = rng:NextNumber(Cfg.craterSize.decorMin, Cfg.craterSize.decorMax) * (tonumber(amb.craterScale) or 0.5)
				local rock = rng:NextNumber(tonumber(amb.rockMin) or 6, tonumber(amb.rockMax) or 11)
				local origin: Vector3 = Map.getAgeOrigin(age)
				local wx, wz = origin.X + x, origin.Z + z
				local dx, dz = wx - here.X, wz - here.Z
				local show = tonumber(amb.showDistance) or 900
				if dx * dx + dz * dz < show * show then
					local ok, err = pcall(BigMeteor.decor, {
						x = wx,
						z = wz,
						topY = origin.Y + top,
						impactIn = math.max(at - serverNow(), 0),
						fallSeconds = fall,
						endsAt = at + (tonumber(amb.craterSeconds) or 6),
						size = craterSize,
						rock = rock,
						offset = offset,
						quiet = true,
						ambient = true,
					})
					if not ok then
						warn(`[MeteorEvent] Umgebungs-Meteor: {err}`)
					end
				end
			end
		end
	end)
end

local function handleWarn(info: any)
	if type(info) ~= "table" or type(info.impactAt) ~= "number" then
		return
	end
	local now = serverNow()
	if info.endsAt ~= nil and info.endsAt <= now then
		return
	end
	eventUntil = math.max(eventUntil, tonumber(info.rainEndsAt) or (info.impactAt + (Cfg.rainSeconds or 120)))
	Sky.start(info)
	pcall(Alert.show, info)
	startRain(info)
	-- Sternschnuppen: ein paar Meteore in der Ferne während der Vorwarnung
	local first = math.max(info.startsAt + 1, now + 0.5)
	local last = info.impactAt - 2.5
	if last > first then
		for _ = 1, 5 do
			local at = first + math.random() * (last - first)
			task.delay(math.max(at - now, 0), function()
				local here = cameraPosition()
				if here then
					local angle = math.random() * math.pi * 2
					local distance = 220 + math.random() * 260
					local target = here + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
					BigMeteor.streak(target)
				end
			end)
		end
	end
end

local function handleStrikes(payload: any)
	if type(payload) ~= "table" or type(payload.strikes) ~= "table" then
		return
	end
	for _, strike in payload.strikes do
		if type(strike) == "table" and typeof(strike.position) == "Vector3" and not seenStrikes[strike.id] then
			seenStrikes[strike.id] = true
			local now = serverNow()
			if strike.endsAt > now then
				local impactIn = strike.impactAt - now
				if impactIn > -0.5 then
					-- 15.12.2026: alle Beute-Meteore kommen zu Beginn; jeder fliegt erst `fallSeconds` vor seinem Einschlag los.
					-- Ob man zuschaut, wird erst beim Abflug entschieden (vorher z. B. im Kampf in der Arena). Wer weit weg
					-- ist, bekommt beim Einschlag still den Krater, damit er nach dem Kampf neben der Beute liegt.
					local launchIn = impactIn - (tonumber(strike.fallSeconds) or 3)
					task.delay(math.max(launchIn, 0), function()
						if isNear(strike.position) then
							BigMeteor.run({
								position = strike.position,
								impactIn = math.max(strike.impactAt - serverNow(), 0),
								fallSeconds = strike.fallSeconds,
								endsAt = strike.endsAt,
								craterSize = Cfg.craterSize.loot,
								quiet = isQuiet,
								onImpact = function()
									Sky.punch()
								end,
							})
						else
							task.delay(math.max(strike.impactAt - serverNow(), 0), function()
								if strike.endsAt > serverNow() then
									BigMeteor.crater(strike.position, strike.endsAt, { size = Cfg.craterSize.loot, fx = "full" })
								end
							end)
						end
					end)
				else
					BigMeteor.crater(strike.position, strike.endsAt, { size = Cfg.craterSize.loot, fx = "full" })
				end
			end
		end
	end
end

local function handlePicked(info: any)
	if type(info) == "table" and typeof(info.position) == "Vector3" then
		BigMeteor.pickup(info.position)
	end
end

local function handleNotice(info: any)
	if type(info) ~= "table" or type(info.text) ~= "string" then
		return
	end
	local ok, Kit = pcall(function()
		return require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Kit"))
	end)
	if ok and type(Kit) == "table" and type(Kit.toast) == "function" then
		pcall(Kit.toast, info.text, nil, 5)
	end
end

---------------------------------------------------------------------------
-- Beute: schweben, drehen
---------------------------------------------------------------------------

local function prepareLoot(model: Instance)
	if model:IsA("Model") and model:GetAttribute("LootKey") == "Egg_Rainbow" then
		pcall(MeteorEgg.animate, model)
	end
end

local ViewCull = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("ViewCull") :: ModuleScript) -- 19.12.2026

local function startLootLoop()
	CollectionService:GetInstanceAddedSignal(LOOT_TAG):Connect(function(model)
		task.defer(prepareLoot, model)
	end)
	for _, model in CollectionService:GetTagged(LOOT_TAG) do
		prepareLoot(model)
	end
	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		local here = cameraPosition()
		for _, model in CollectionService:GetTagged(LOOT_TAG) do
			local base = model:GetAttribute("BasePivot")
			if model:IsA("Model") and typeof(base) == "CFrame" and model:IsDescendantOf(Workspace) then
				if
					(here == nil or (here - base.Position).Magnitude < 500)
					and ViewCull.isVisible(base.Position, ViewCull.radiusOf(model)) -- 19.12.2026: nur im Bild drehen
				then
					local seed = base.Position.X * 0.37 + base.Position.Z * 0.11
					model:PivotTo(base * CFrame.new(0, math.sin(t * 2 + seed) * 0.45, 0) * CFrame.Angles(0, t * 0.9 + seed, 0))
				end
			end
		end
	end)
end

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------

function MeteorEventController:Init() end

function MeteorEventController:Start()
	if started then
		return
	end
	started = true
	startLootLoop()
	startAmbient() -- 16.12.2026: Umgebungs-Meteore ausserhalb des Events
	for name, handler in { Warn = handleWarn, Strike = handleStrikes, Picked = handlePicked, Notice = handleNotice } do
		task.spawn(function()
			local ok, remote = pcall(Net.event, "MeteorEvent", name)
			if ok and remote then
				remote.OnClientEvent:Connect(function(payload)
					local success, err = pcall(handler, payload)
					if not success then
						warn(`[MeteorEvent] {name}: {err}`)
					end
				end)
			else
				warn(`[MeteorEvent] Remote {name} fehlt.`)
			end
		end)
	end
end

return MeteorEventController
