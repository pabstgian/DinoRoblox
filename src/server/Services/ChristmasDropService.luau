--!strict
--[[
	ChristmasDropService – Geschenke am Fallschirm (21.12.2026, Wunsch des Nutzers: "Dauernd Geschenke vom Himmel, aber
	nicht zu oft"). Werte: Shared/Config/Christmas, `drops`. Vorbild: MeteorEventService.

	Der SERVER entscheidet Ort, Wert, Zeitpunkt und wer es bekommt. Der Client (ChristmasLobbyController) zeigt es nur.
	  - In jeder Dino-Lobby, in der jemand ist, fällt alle secondsPerPlayer / Spieler Sekunden eines (mindestens
	    minSeconds, höchstens maxPerAge gleichzeitig). Wer im Kampf ist, zählt nicht.
	  - Orte (ChristmasLobby): Dino-Lobbys, Drachen-Inseln und die Zonen der Unterwasserwelt.
	  - Santas Schlitten (Shared/Modules/ChristmasFlight) fliegt alle flightEvery Sekunden über die Lobby und wirft dabei
	    alles ab, was seit dem letzten Flug fällig ist. Die Menge pro Minute bleibt dadurch gleich.
	  - Dazwischen fallen einzelne Geschenke ohne Schlitten direkt vom Himmel (passiveSecondsPerPlayer, 22.12.2026).
	  - Es landet nach fallSeconds, bleibt lingerSeconds liegen. Wer in die Nähe läuft (collectRadius), bekommt es sofort
	    über ChristmasService.addPresents.
	  - Endet das Event (Workspace-Attribut "ChristmasActive"), verschwinden alle sofort.

	Remotes (System "ChristmasDrop"): Flight(flight), Spawn(drop), Gone({ id, userId?, amount? }), Clear(), GetAll() -> { drop }.
	    drop = { id, place, position, amount, golden, releaseAt, from, fall, landsAt, goneAt } (Serverzeit)

	Zum Prüfen ohne Spieltest: pickValue(roll), interval(players), findSpot(place, ignore?, taken?, near?).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Cfg: any = require(ConfigFolder:WaitForChild("Christmas") :: ModuleScript)
local Map: any = require(ConfigFolder:WaitForChild("Map") :: ModuleScript)
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local Decor: any = require(Shared:WaitForChild("Modules"):WaitForChild("ChristmasLobby") :: ModuleScript)
local Flight: any = require(Shared:WaitForChild("Modules"):WaitForChild("ChristmasFlight") :: ModuleScript)

local D = Cfg.drops
local SYSTEM = "ChristmasDrop"
local TICK = 0.2
--- Höhenunterschied, bis zu dem man ein Geschenk aufheben kann.
local COLLECT_HEIGHT = 9
--- Rand des Platzes und Abstand zueinander.
local MARGIN_X, MARGIN_Z, SPACING = 14, 9, 9
--- Hier fällt nichts hin (lokal zur Platzmitte: x, z, Radius): Baum, Hütte, Reise-Schild, Spawn, Kampf-Terminal.
--- Auf Inseln und im Meer kommt man von Süden, darum liegt der Landepunkt dort gegenüber (im Meer auch das Schild).
local function hut(kind: string): { number }
	local at = Decor.standAt[kind]
	return { at.x, at.z, Decor.standRadius }
end
local KEEP_FREE: { [string]: { { number } } } = {
	age = { { 0, 0, 25 }, hut("age"), { 22.7, -26.6, 8 }, { 0, -40, 9 }, { 0, 49, 9 } },
	sky = { { 0, 0, 25 }, hut("sky"), { 22.7, -26.6, 8 }, { 0, 34, 9 }, { 0, 49, 9 } },
	sea = { { 0, 0, 25 }, hut("sea"), { -22.7, 26.6, 8 }, { 0, 34, 9 }, { 0, 49, 9 } },
}
for _, fir in Decor.firs do
	table.insert(KEEP_FREE.age, { fir[1], fir[2], 4.5 })
end

--- alle Orte mit Platzmitte. Fehlt eine Welt (noch), kommt sie dazu, sobald es sie gibt.
local origins: { [string]: Vector3 } = {}
local function findPlaces()
	for kind in KEEP_FREE do
		for _, age in Map.ages do
			local key = kind .. ":" .. age.id
			if origins[key] == nil then
				origins[key] = Decor.origin(key) :: any
			end
		end
	end
end

local ChristmasDropService = {}

export type Drop = { id: number, place: string, position: Vector3, amount: number, golden: boolean, releaseAt: number, from: Vector3, fall: number, landsAt: number, goneAt: number }

local rng = Random.new()
local remotes: { [string]: any } = {}
local drops: { [number]: Drop } = {}
local nextId = 0
--- je Zeitalter: fällige Pakete für den nächsten Flug, Flug in der Luft, frühester nächster Start
local credits: { [string]: number } = {}
--- je Ort: angesammelte Geschenke, die ohne Schlitten fallen
local passive: { [string]: number } = {}
local flights: { [string]: any } = {}
local nextFlight: { [string]: number } = {}
--- wann zuletzt ein Geschenk in die Nähe dieses Spielers fiel (reihum, damit jeder gleich viel hat)
local served: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
--- So weit weg vom Spieler fällt es (Studs): zu Fuss in wenigen Sekunden erreichbar.
local NEAR_MIN, NEAR_MAX = 14, 52

--- roll in [0, 1) -> Eintrag aus drops.values
function ChristmasDropService.pickValue(roll: number): any
	local total = 0
	for _, v in D.values do
		total += v.weight
	end
	local x = math.clamp(roll, 0, 0.999999) * total
	for _, v in D.values do
		x -= v.weight
		if x < 0 then
			return v
		end
	end
	return D.values[1]
end

--- Sekunden zwischen zwei Geschenken bei so vielen Spielern in der Lobby.
function ChristmasDropService.interval(players: number): number
	return math.max(D.minSeconds, D.secondsPerPlayer / math.max(players, 1))
end

--- Freie Stelle auf dem Platz (eben, nichts darüber, weg von Stationen) oder nil. near: zuerst rund um diesen Punkt suchen.
function ChristmasDropService.findSpot(place: string, ignore: { Instance }?, taken: { Vector3 }?, near: Vector3?): Vector3?
	local origin: Vector3 = Decor.origin(place)
	local plaza = Map.getLayout().lobby.plaza
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore or {}
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = ignore or {}
	for try = 1, 26 do
		local x = rng:NextNumber(plaza.xMin + MARGIN_X, plaza.xMax - MARGIN_X)
		local z = rng:NextNumber(plaza.zMin + MARGIN_Z, plaza.zMax - MARGIN_Z)
		if near and try <= 18 then
			local a, r = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(NEAR_MIN, NEAR_MAX)
			x, z = near.X - origin.X + math.cos(a) * r, near.Z - origin.Z + math.sin(a) * r
			if x < plaza.xMin + MARGIN_X or x > plaza.xMax - MARGIN_X or z < plaza.zMin + MARGIN_Z or z > plaza.zMax - MARGIN_Z then
				continue
			end
		end
		local free = true
		for _, k in KEEP_FREE[Decor.kind(place)] do
			if (x - k[1]) ^ 2 + (z - k[2]) ^ 2 < k[3] ^ 2 then
				free = false
				break
			end
		end
		if free then
			for _, s in Map.stations do
				local reach = math.max(s.size[1], s.size[2]) / 2 + 3
				if s.id ~= "AgePortal" and (x - s.pos[1]) ^ 2 + (z - s.pos[2]) ^ 2 < reach * reach then
					free = false
					break
				end
			end
		end
		if free then
			local hit = Workspace:Raycast(Vector3.new(origin.X + x, origin.Y + 60, origin.Z + z), Vector3.new(0, -100, 0), params)
			if hit and math.abs(hit.Position.Y - origin.Y) < 1.6 and hit.Normal.Y > 0.95 then
				local at = hit.Position
				for _, other in taken or {} do
					if (other - at).Magnitude < SPACING then
						free = false
						break
					end
				end
				if free and #Workspace:GetPartBoundsInRadius(at + Vector3.new(0, 4.2, 0), 2.6, overlap) == 0 then
					return at
				end
			end
		end
	end
	return nil
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character == nil or humanoid == nil or humanoid.Health <= 0 or player:GetAttribute("InBattle") == true then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

--- Ort, auf dessen Platz die Figur steht (nicht Arena, nicht Park).
local function placeOf(position: Vector3): string?
	for key, o in origins do
		local dx, dy, dz = position.X - o.X, position.Y - o.Y, position.Z - o.Z
		-- Platz samt Eier-Tribüne und Nischen
		if math.abs(dx) < 125 and dz > -160 and dz < 60 and dy > -20 and dy < 60 then
			return key
		end
	end
	return nil
end

local function service(): any
	local module = (script.Parent :: Instance):FindFirstChild("ChristmasService")
	if module and module:IsA("ModuleScript") then
		return require(module) :: any
	end
	return nil
end

local function remove(drop: Drop, player: Player?, amount: number?)
	drops[drop.id] = nil
	remotes.Gone:FireAllClients({ id = drop.id, userId = if player then player.UserId else nil, amount = amount })
end

--- Neuer Flug: quer über den Platz, mal von links, mal von rechts.
function ChristmasDropService.newFlight(place: string, now: number): any
	local back = if rng:NextNumber() < 0.5 then math.pi else 0
	return {
		place = place, origin = Decor.origin(place), startAt = now, seconds = D.flightSeconds,
		angle = back + math.rad(rng:NextNumber(-32, 32)), side = rng:NextNumber(-20, 20), dropped = false,
	}
end

local function spawnDrop(place: string, near: Vector3?, flight: any)
	local taken: { Vector3 } = {}
	for _, d in drops do
		if d.place == place then
			table.insert(taken, d.position)
		end
	end
	local ignore: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local at = ChristmasDropService.findSpot(place, ignore, taken, near)
	if at == nil then
		return
	end
	local value = ChristmasDropService.pickValue(rng:NextNumber())
	local releaseAt, from = Workspace:GetServerTimeNow() + 0.3, at + Vector3.new(rng:NextNumber(-9, 9), D.passiveHeight, rng:NextNumber(-9, 9))
	if flight then
		releaseAt, from = Flight.release(flight, at)
		releaseAt = math.max(releaseAt, Workspace:GetServerTimeNow())
	end
	nextId += 1
	local fall = if Decor.kind(place) == "sea" then D.fallSecondsSea else D.fallSeconds
	local drop: Drop = {
		id = nextId, place = place, position = at, amount = value.amount, golden = value.golden == true,
		releaseAt = releaseAt, from = from, fall = fall, landsAt = releaseAt + fall, goneAt = releaseAt + fall + D.lingerSeconds,
	}
	drops[drop.id] = drop
	remotes.Spawn:FireAllClients(drop)
end

local function collect(player: Player, drop: Drop)
	drops[drop.id] = nil -- sofort weg, damit es niemand zweimal bekommt
	local christmas = service()
	local ok, given = pcall(function()
		return christmas ~= nil and (christmas.addPresents(player, drop.amount, "drop"))
	end)
	if ok and given then
		remove(drop, player, drop.amount)
	else
		if not ok then
			warn(`[ChristmasDrop] {given}`)
		end
		drops[drop.id] = drop
		-- Profil noch nicht geladen: gleich nochmal versuchen, aber nicht in jedem Takt
		drop.landsAt = math.max(drop.landsAt, Workspace:GetServerTimeNow() + 1)
	end
end

--- Wer in dieser Lobby am längsten kein Geschenk in seiner Nähe hatte (reihum).
local function nextTarget(roots: { any }, age: string): any
	local target: any = nil
	for _, r in roots do
		if r.age == age and (target == nil or (served[r.player] or 0) < (served[target.player] or 0)) then
			target = r
		end
	end
	return target
end

local function step(dt: number)
	if not Cfg.isActive() then
		if next(drops) ~= nil then
			table.clear(drops)
			remotes.Clear:FireAllClients()
		end
		table.clear(credits)
		table.clear(passive)
		table.clear(flights)
		table.clear(nextFlight)
		return
	end
	local now = Workspace:GetServerTimeNow()
	local roots: { { player: Player, root: BasePart, age: string } } = {}
	local counts: { [string]: number } = {}
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		local age = if root then placeOf(root.Position) else nil
		if root and age then
			table.insert(roots, { player = player, root = root, age = age })
			counts[age] = (counts[age] or 0) + 1
		end
	end
	local lying: { [string]: number } = {}
	for _, drop in table.clone(drops) do
		if now >= drop.goneAt then
			remove(drop)
		else
			lying[drop.place] = (lying[drop.place] or 0) + 1
			if now >= drop.landsAt then
				local best: Player? = nil
				local bestDistance: number = D.collectRadius
				for _, r in roots do
					if r.age == drop.place then
						local d = r.root.Position - drop.position
						local flat = math.sqrt(d.X * d.X + d.Z * d.Z)
						if flat <= bestDistance and math.abs(d.Y) <= COLLECT_HEIGHT then
							best, bestDistance = r.player, flat
						end
					end
				end
				if best then
					collect(best, drop)
				end
			end
		end
	end
	for age, players in counts do
		-- fällige Pakete sammeln sich anteilig an: kommt jemand dazu, werden es ab sofort mehr
		credits[age] = math.min((credits[age] or 1.6) + dt / ChristmasDropService.interval(players), D.maxPerAge)
		passive[age] = math.min((passive[age] or 0.7) + dt / math.max(D.passiveMinSeconds, D.passiveSecondsPerPlayer / players), 2)
		if passive[age] >= 1 then
			passive[age] -= 1
			local target = nextTarget(roots, age)
			if target and (lying[age] or 0) < D.maxPerAge then
				lying[age] = (lying[age] or 0) + 1
				served[target.player] = now
				spawnDrop(age, target.root.Position, nil)
			end
		end
		if flights[age] == nil and now >= (nextFlight[age] or 0) then
			local flight = ChristmasDropService.newFlight(age, now)
			flights[age] = flight
			nextFlight[age] = now + D.flightEvery
			remotes.Flight:FireAllClients(flight)
		end
	end
	for age, flight in table.clone(flights) do
		if now >= flight.startAt + flight.seconds then
			flights[age] = nil
		elseif not flight.dropped and now >= Flight.timeAt(flight, -Flight.DROP_ZONE - 6) then
			-- kurz vor dem Platz: Ziele festlegen, reihum in die Nähe der Spieler
			flight.dropped = true
			local count = math.min(math.floor(credits[age] or 0), D.maxPerAge - (lying[age] or 0))
			for i = 1, if counts[age] then count else 0 do
				local target = nextTarget(roots, age)
				if target then
					served[target.player] = now + i * 0.001
					credits[age] -= 1
					spawnDrop(age, target.root.Position, flight)
				end
			end
		end
	end
end

--- Nur Admin-Panel: Santa fliegt gleich über diese Lobby und wirft `count` Geschenke ab. false = nicht in einer Lobby.
function ChristmasDropService.test(player: Player, count: number): boolean
	local root = rootOf(player)
	local place = if root then placeOf(root.Position) else nil
	if place == nil or not Cfg.isActive() then
		return false
	end
	credits[place] = math.max(credits[place] or 0, count)
	flights[place] = nil
	nextFlight[place] = 0
	return true
end

function ChristmasDropService:Init()
	remotes.Flight = Net.event(SYSTEM, "Flight")
	remotes.Spawn = Net.event(SYSTEM, "Spawn")
	remotes.Gone = Net.event(SYSTEM, "Gone")
	remotes.Clear = Net.event(SYSTEM, "Clear")
	remotes.GetAll = Net.func(SYSTEM, "GetAll")
	remotes.GetAll.OnServerInvoke = function(player: Player): any
		local list = {}
		if Net.rateLimit(player, SYSTEM .. ".GetAll", 1) then
			for _, drop in drops do
				table.insert(list, drop)
			end
		end
		return list
	end
end

function ChristmasDropService:Start()
	task.spawn(function()
		while true do
			findPlaces()
			task.wait(5)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < TICK then
			return
		end
		local passed = acc
		acc = 0
		step(passed)
	end)
end

return ChristmasDropService
