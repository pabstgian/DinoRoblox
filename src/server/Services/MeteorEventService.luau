--!strict
--[[
	MeteorEventService – Meteoriten-Event (15.12.2026, Wunsch des Nutzers). Konfiguration: Shared/Config/MeteorEvent.luau.

	Ablauf (Umbau 15.12.2026: Meteoritenschauer; alles entscheidet der SERVER, der Client zeigt Himmel, Meteore, Krater):
	  1. Alle `intervalSeconds` (Studio: kurz) Remote Warn {startsAt, impactAt = Regenbeginn, rainEndsAt, endsAt, seed}:
	     grosse Warnung oben mit Countdown (`warnSeconds`), der Himmel wird sofort schwarz.
	  2. Gleich danach Remote Strike mit ALLEN Beute-Meteoriten des Events (Ort und Einschlagzeit, gleichmässig über die
	     `rainSeconds` verteilt). Anzahl nach Spielern auf dem Server (Config lootCount), aufgeteilt auf die Lobbys.
	  3. Deko-Meteoriten (ohne Beute, ausserhalb, Lobby-Rand, Arena) rechnet jeder Client selbst aus dem `seed`.
	  4. Beim Einschlag liegt im Krater EINE Beute (Ei in 7 Arten, Trank Glück/Geld/Knochen, Gamepass noch aus). Wer in den
	     Krater läuft, bekommt sie SOFORT. Server prüft Abstand, Limit pro Spieler (fairer Anteil) und Abstand zwischen Beuten.
	  5. `lingerSeconds` nach dem Regen verschwindet alles, was liegen blieb.

	Beute-Modelle: Shared/Modules/MeteorEgg (Eier) und MeteorLoot (Tränke, Gamepass), Tag "MeteorLoot" (der Client lässt sie
	schweben und drehen). Belohnungen: DrawService.grantMeteorEgg, PlaytimeService.grantRewards, MonetizationService.grantSessionPass.

	Öffentlich:
	    MeteorEventService.trigger(skipWarn: boolean?): boolean   Event jetzt starten (Test; skipWarn = ohne Vorwarnung)
	    MeteorEventService.isRunning(): boolean

	Remotes (System "MeteorEvent", Server -> Client): Warn {startsAt, impactAt, endsAt}, Strike {strikes}, Picked {position, loot,
	userId}, Notice {text}. Banner läuft über das bestehende Remote Monetization.Announcement.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Modules = Shared:WaitForChild("Modules")
local Cfg: any = require(ConfigFolder:WaitForChild("MeteorEvent") :: ModuleScript)
local Map: any = require(ConfigFolder:WaitForChild("Map") :: ModuleScript)
local PlaytimeRewards: any = require(ConfigFolder:WaitForChild("PlaytimeRewards") :: ModuleScript)
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local MeteorEgg: any = require(Modules:WaitForChild("MeteorEgg") :: ModuleScript)
local MeteorLoot: any = require(Modules:WaitForChild("MeteorLoot") :: ModuleScript)

local SYSTEM = "MeteorEvent"
local LOOT_TAG = "MeteorLoot"

local MeteorEventService = {}

type Strike = {
	id: number,
	age: string,
	position: Vector3,
	impactAt: number,
	fallSeconds: number,
	endsAt: number,
	loot: string,
}

type Item = {
	id: number,
	loot: string,
	position: Vector3,
	folder: Folder,
	claimed: boolean,
	busy: boolean,
}

local rng = Random.new()
local remotes: { [string]: any } = {}
local eventFolder: Folder? = nil
local items: { [number]: Item } = {}
local strikes: { Strike } = {}
local dark: { [string]: any }? = nil
--- Höchstens so viele Beuten pro Spieler in diesem Event (fairer Anteil, runEvent).
local eventCap = 4
local eventRunning = false
local nextId = 0
--- Pro Event: wie viele Beuten ein Spieler schon geholt hat, letzter Zeitpunkt (os.clock), Hinweis "genug" schon gezeigt.
local collected: { [Player]: number } = {}
local lastCollect: { [Player]: number } = {}
local shownEnough: { [Player]: boolean } = {}
local lastNotice: { [Player]: number } = {}

local function fill(template: string, values: { [string]: any }?): string
	return Cfg.fill(template, values)
end

local function getService(name: string): any
	local module = script.Parent:FindFirstChild(name)
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok then
			return result
		end
		warn(`[MeteorEvent] {name} nicht ladbar: {result}`)
	end
	return nil
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	if character == nil then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function pickWeighted(weights: { [string]: number }): string?
	local total = 0
	for _, weight in weights do
		total += math.max(weight, 0)
	end
	if total <= 0 then
		return nil
	end
	local roll = rng:NextNumber() * total
	local last: string? = nil
	for key, weight in weights do
		if weight > 0 then
			last = key
			roll -= weight
			if roll <= 0 then
				return key
			end
		end
	end
	return last
end

--- Beute würfeln: "Egg_<Variante>" | "Luck" | "Coins" | "Bones" | "Gamepass".
local function pickLoot(): string
	local kind = pickWeighted(Cfg.lootWeights) or "Luck"
	if kind == "Egg" then
		return "Egg_" .. (pickWeighted(Cfg.eggWeights) or "None")
	end
	return kind
end

local function lootName(loot: string): string
	return Cfg.lootNames[loot] or loot
end

local function notice(player: Player, text: string)
	if remotes.Notice and player.Parent == Players then
		remotes.Notice:FireClient(player, { text = text })
	end
end

--- Großes Banner für alle (bestehende Ansagen, ShopFxController/Banner).
local function announce(title: string, subtitle: string)
	local remote = Net.event("Monetization", "Announcement")
	remote:FireAllClients({
		kind = "meteorEvent",
		title = title,
		subtitle = subtitle,
		serverTime = Workspace:GetServerTimeNow(),
	})
end

---------------------------------------------------------------------------
-- Orte
---------------------------------------------------------------------------

local function ignoreList(): { Instance }
	local ignore: { Instance } = {}
	if eventFolder then
		table.insert(ignore, eventFolder)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	return ignore
end

--- Boden unter (x, z) auf der Platzhöhe des Zeitalters: eben, nichts darüber. nil = ungeeignet.
local function groundAt(x: number, z: number, originY: number): Vector3?
	local ignore = ignoreList()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local result = Workspace:Raycast(Vector3.new(x, originY + 60, z), Vector3.new(0, -200, 0), params)
	if result == nil then
		return nil
	end
	if math.abs(result.Position.Y - originY) > 4 or result.Normal.Y < 0.9 then
		return nil
	end
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = ignore
	if #Workspace:GetPartBoundsInRadius(result.Position + Vector3.new(0, 7, 0), 3.5, overlap) > 0 then
		return nil
	end
	return result.Position
end

--- Bis zu `count` Krater-Orte auf dem Lobby-Platz des Zeitalters (weit weg von Stationen, Spawn und voneinander).
local function findSpots(ageId: string, count: number): { Vector3 }
	local origin: Vector3 = Map.getAgeOrigin(ageId)
	local plaza = Map.getLayout().lobby.plaza
	local area = Cfg.area
	local xMin, xMax = plaza.xMin + area.marginX, plaza.xMax - area.marginX
	local zMin, zMax = plaza.zMin + area.marginZ, plaza.zMax - area.marginZ
	local spots: { Vector3 } = {}
	if count <= 0 then
		return spots
	end
	-- Viele Beuten in einer Lobby: Mindestabstand so, dass sie auf den Platz passen
	local minDistance = math.clamp(math.sqrt((xMax - xMin) * (zMax - zMin) / count) * 0.8, 5, area.minCraterDistance)
	for _ = 1, area.attempts * count do
		if #spots >= count then
			break
		end
		local lx = rng:NextNumber(xMin, xMax)
		local lz = rng:NextNumber(zMin, zMax)
		local free = true
		for _, station in Map.stations do
			local reach = math.max(station.size[1], station.size[2]) / 2 + area.stationClearance
			local dx, dz = lx - station.pos[1], lz - station.pos[2]
			if dx * dx + dz * dz < reach * reach then
				free = false
				break
			end
		end
		local spawn = Map.spawn.pos
		if free and (lx - spawn[1]) ^ 2 + (lz - spawn[2]) ^ 2 < 18 ^ 2 then
			free = false
		end
		if free then
			local ground = groundAt(origin.X + lx, origin.Z + lz, origin.Y)
			if ground then
				for _, other in spots do
					if (other - ground).Magnitude < minDistance then
						free = false
						break
					end
				end
				if free then
					table.insert(spots, ground)
				end
			end
		end
	end
	-- Zu wenig Platz gefunden: vorhandene Orte nochmals benutzen (die Beuten fallen ja nacheinander)
	local found = #spots
	if found > 0 then
		for i = found + 1, count do
			table.insert(spots, spots[(i - 1) % found + 1])
		end
	end
	return spots
end

local function playersByAge(): { [string]: { Player } }
	local result: { [string]: { Player } } = {}
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		local age = if root then Map.ageAt(root.Position) else nil
		if age then
			local list = result[age]
			if list == nil then
				list = {}
				result[age] = list
			end
			table.insert(list :: { Player }, player)
		end
	end
	return result
end

---------------------------------------------------------------------------
-- Beute im Krater
---------------------------------------------------------------------------

local function buildModel(loot: string): Model
	if string.sub(loot, 1, 4) == "Egg_" then
		return MeteorEgg.build(MeteorEgg.baseEgg, string.sub(loot, 5), 1.25)
	end
	return MeteorLoot.build(loot, 1.3)
end

local function removeItem(item: Item)
	items[item.id] = nil
	item.folder:Destroy()
end

local function spawnItem(strike: Strike)
	if eventFolder == nil then
		return
	end
	local ok, model = pcall(buildModel, strike.loot)
	if not ok then
		warn(`[MeteorEvent] Beute {strike.loot} nicht gebaut: {model}`)
		return
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
		end
	end
	local _, size = model:GetBoundingBox()
	local base = CFrame.new(strike.position + Vector3.new(0, size.Y / 2 + 3, 0))
	model:PivotTo(base)
	model:SetAttribute("BasePivot", base)
	model:SetAttribute("LootKey", strike.loot)
	local folder = Instance.new("Folder")
	folder.Name = `MeteorLoot_{strike.id}`
	model.Parent = folder
	CollectionService:AddTag(model, LOOT_TAG)
	folder.Parent = eventFolder
	items[strike.id] = {
		id = strike.id,
		loot = strike.loot,
		position = strike.position,
		folder = folder,
		claimed = false,
		busy = false,
	}
end

--- Beute geben. Rückgabe (ok, Code). Wartet evtl. kurz (Gamepass-Abfrage im Ei-Weg).
local function grant(player: Player, item: Item): (boolean, string?)
	local loot = item.loot
	if string.sub(loot, 1, 4) == "Egg_" then
		local draw = getService("DrawService")
		if draw == nil or type(draw.grantMeteorEgg) ~= "function" then
			return false, "failed"
		end
		local variant = string.sub(loot, 5)
		local ok, code = draw.grantMeteorEgg(player, if variant == "None" then nil else variant)
		return ok == true, code
	end
	local playtime = getService("PlaytimeService")
	if playtime == nil or type(playtime.grantRewards) ~= "function" then
		return false, "failed"
	end
	if loot == "Gamepass" then
		-- Gamepass für die Sitzung (wie die Spielzeit-Belohnung), Ersatz in Knochen. Gewicht in der Config ist vorerst 0.
		local monetization = getService("MonetizationService")
		local config = PlaytimeRewards.sessionPass
		if monetization and type(monetization.grantSessionPass) == "function" and type(config) == "table" then
			local key, code = monetization.grantSessionPass(player, config.pool)
			if key ~= nil then
				return true, nil
			end
			if code == "noneLeft" or code == "alreadyActive" then
				local ok = playtime.grantRewards(player, { { kind = "Currency", amount = Cfg.gamepassFallbackAmount } }, "Meteoriten-Krater", true)
				return ok == true, if ok then nil else "failed"
			end
		end
		return false, "failed"
	end
	local reward = Cfg.rewards[loot]
	if reward == nil then
		return false, "failed"
	end
	local ok, result = playtime.grantRewards(player, { table.clone(reward) }, "Meteoriten-Krater", true)
	return ok == true, if ok then nil else tostring(result)
end

local function tryCollect(player: Player, item: Item)
	local now = os.clock()
	if (collected[player] or 0) >= eventCap then
		if not shownEnough[player] then
			shownEnough[player] = true
			notice(player, Cfg.texts.tooMany)
		end
		return
	end
	if now - (lastCollect[player] or -1e9) < Cfg.playerCooldownSeconds then
		return
	end
	item.busy = true -- sofort (vor jedem Warten), damit kein zweiter Spieler dieselbe Beute bekommt
	task.spawn(function()
		local ok, success, code = pcall(grant, player, item)
		if not ok then
			warn(`[MeteorEvent] Beute für {player.Name} fehlgeschlagen: {success}`)
			success, code = false, "failed"
		end
		if success then
			-- Shop-Neubau 18.12.2026: Meteor-Paket = doppelte Krater-Beute für immer (gleiche Beute nochmal)
			local monetization = getService("MonetizationService")
			if monetization and type(monetization.hasPerk) == "function" and monetization.hasPerk(player, "MeteorLoot2x") then
				local okTwice, twice = pcall(grant, player, item)
				if not (okTwice and twice) then
					warn(`[MeteorEvent] doppelte Beute für {player.Name} nicht gegeben`)
				end
			end
			item.claimed = true
			collected[player] = (collected[player] or 0) + 1
			lastCollect[player] = os.clock()
			local position, loot = item.position, item.loot
			removeItem(item)
			-- 19.12.2026: Krater verschwindet mit der Beute, auch für spätere Beitritte (catchUp)
			for index, strike in strikes do
				if strike.id == item.id then
					table.remove(strikes, index)
					break
				end
			end
			if remotes.Picked then
				remotes.Picked:FireAllClients({ position = position, loot = loot, userId = player.UserId })
			end
			-- 16.12.2026 (Wunsch des Nutzers): keine Meldung pro Beute mehr ("Du hast …" und "X hat … aus dem Krater
			-- geholt!" an alle). Rückmeldung gibt es über den Pickup-Effekt und die Beute selbst (Ei-Enthüllung, Trank).
		else
			item.busy = false
			lastCollect[player] = os.clock()
			local text = if code == "packFull" or code == "inventoryFull" then Cfg.texts.inventoryFull else Cfg.texts.failed
			if os.clock() - (lastNotice[player] or -1e9) > 5 then
				lastNotice[player] = os.clock()
				notice(player, text)
			end
		end
	end)
end

local function startCollectLoop()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		if next(items) == nil then
			return
		end
		local radius, height = Cfg.collectRadius, Cfg.collectHeight
		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			if root then
				for _, item in items do
					if not item.claimed and not item.busy then
						local d = root.Position - item.position
						if d.X * d.X + d.Z * d.Z <= radius * radius and math.abs(d.Y) <= height then
							tryCollect(player, item)
							break
						end
					end
				end
			end
		end
	end)
end

---------------------------------------------------------------------------
-- Ablauf
---------------------------------------------------------------------------

local function serialize(list: { Strike }): { { [string]: any } }
	local out = {}
	for _, s in list do
		table.insert(out, { id = s.id, position = s.position, impactAt = s.impactAt, fallSeconds = s.fallSeconds, endsAt = s.endsAt })
	end
	return out
end

--- Beute-Meteoriten für das ganze Event: Anzahl nach Spielern auf dem Server (Cfg.lootCount), aufgeteilt auf die Lobbys
--- nach Anzahl Spieler dort, Einschläge gleichmässig über [rainStart, rainEnd]. Rückgabe (Liste, Gesamtzahl, Spieler).
local function planStrikes(rainStart: number, rainEnd: number, endsAt: number): ({ Strike }, number, number)
	local planned: { Strike } = {}
	local groups = playersByAge()
	local inAges = 0
	for _, list in groups do
		inAges += #list
	end
	local players = math.max(#Players:GetPlayers(), 1)
	if inAges == 0 then
		return planned, 0, players
	end
	local total = Cfg.lootCount(players)
	local first, last = rainStart + 1.5, rainEnd - 3
	for ageId, list in groups do
		if #list >= Cfg.minPlayersInAge then
			local count = math.max(1, math.floor(total * #list / inAges + 0.5))
			local spots = findSpots(ageId, count)
			-- Reihenfolge der Orte mischen, damit nicht alle Einschläge von einer Ecke aus wandern
			for i = #spots, 2, -1 do
				local j = rng:NextInteger(1, i)
				spots[i], spots[j] = spots[j], spots[i]
			end
			for i, position in spots do
				nextId += 1
				local slot = (i - 1 + rng:NextNumber(0.1, 0.9)) / #spots
				table.insert(planned, {
					id = nextId,
					age = ageId,
					position = position,
					impactAt = first + (last - first) * slot,
					fallSeconds = Cfg.fallSeconds,
					endsAt = endsAt,
					loot = pickLoot(),
				})
			end
		end
	end
	return planned, #planned, players
end

local function cleanup()
	for _, item in table.clone(items) do
		removeItem(item)
	end
	table.clear(strikes)
	dark = nil
	eventRunning = false
end

local function runEvent(skipWarn: boolean?)
	local warnSeconds = if skipWarn then 0 else Cfg.warnSeconds
	local startsAt = Workspace:GetServerTimeNow()
	local rainStart = startsAt + warnSeconds
	local rainEnd = rainStart + Cfg.rainSeconds
	local endsAt = rainEnd + Cfg.lingerSeconds
	table.clear(collected)
	table.clear(lastCollect)
	table.clear(shownEnough)

	local total, players
	strikes, total, players = planStrikes(rainStart, rainEnd, endsAt)
	-- fairer Anteil: allein alles, zu zehnt etwa das Doppelte des eigenen Anteils
	eventCap = math.max(Cfg.minPerPlayer, math.ceil(Cfg.fairShare * total / math.max(players, 1)))
	print(`[MeteorEvent] Meteoritenschauer: {total} Beute-Meteoriten für {players} Spieler, höchstens {eventCap} pro Spieler.`)

	dark = {
		startsAt = startsAt,
		impactAt = rainStart,
		rainEndsAt = rainEnd,
		endsAt = endsAt,
		seed = rng:NextInteger(1, 2 ^ 30),
	}
	remotes.Warn:FireAllClients(dark)
	remotes.Strike:FireAllClients({ strikes = serialize(strikes) })
	for _, strike in strikes do
		task.delay(math.max(strike.impactAt - Workspace:GetServerTimeNow(), 0) + 0.15, spawnItem, strike)
	end
	task.delay(math.max(endsAt - Workspace:GetServerTimeNow(), 0), cleanup)
end

--- Event jetzt starten (Test). false, wenn schon eines läuft oder das Event aus ist.
function MeteorEventService.trigger(skipWarn: boolean?): boolean
	if eventRunning or not Cfg.enabled then
		return false
	end
	eventRunning = true
	task.spawn(function()
		local ok, err = pcall(runEvent, skipWarn)
		if not ok then
			warn(`[MeteorEvent] Ablauf fehlgeschlagen: {err}`)
			cleanup()
		end
	end)
	return true
end

function MeteorEventService.isRunning(): boolean
	return eventRunning
end

--- Späte Beitritte: Himmel und noch laufende Meteoriten/Krater nachliefern.
local function catchUp(player: Player)
	local info = dark
	if info == nil or info.endsAt <= Workspace:GetServerTimeNow() then
		return
	end
	remotes.Warn:FireClient(player, info)
	if #strikes > 0 then
		remotes.Strike:FireClient(player, { strikes = serialize(strikes) })
	end
end

function MeteorEventService:Init()
	for _, name in { "Warn", "Strike", "Picked", "Notice" } do
		remotes[name] = Net.event(SYSTEM, name)
	end
	local folder = Instance.new("Folder")
	folder.Name = "MeteorEvent"
	folder.Parent = Workspace
	eventFolder = folder
end

function MeteorEventService:Start()
	startCollectLoop()
	Players.PlayerAdded:Connect(function(player: Player)
		task.delay(6, catchUp, player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		collected[player] = nil
		lastCollect[player] = nil
		shownEnough[player] = nil
		lastNotice[player] = nil
	end)
	if not Cfg.enabled then
		return
	end
	local studio = RunService:IsStudio()
	local first = if studio then Cfg.studioFirstDelaySeconds else Cfg.firstDelaySeconds
	local interval = if studio then Cfg.studioIntervalSeconds else Cfg.intervalSeconds
	-- Warnung beginnt `warnSeconds` vor dem Einschlag; der erste Einschlag kommt nach `first`.
	task.wait(math.max(first - Cfg.warnSeconds, 1))
	while true do
		MeteorEventService.trigger(false)
		task.wait(interval)
	end
end

return MeteorEventService
