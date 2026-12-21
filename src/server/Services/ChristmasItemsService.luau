--!strict
--[[
	ChristmasItemsService – benutzt, was man im Weihnachts-Shop gekauft hat (21.12.2026). Gilt auch nach dem Event.

	Reiten (Schlitten, Rentier): Der Client bittet, der Server prüft Besitz und Lage und setzt das Spieler-Attribut "XmasRide".
	  Alle Clients bauen das Modell selbst (ChristmasRideController). Der Server steigt von selbst ab bei: Kampf, Boss, Handel,
	  Zeitreise, Teleport (Reise, Park, Portal), Tod, neuer Figur oder zu hohem Tempo.
	Dino-Spur: an/aus, im Spielstand gemerkt (extra.Christmas.trailOff), Attribut "XmasTrailOff".

	Remotes (System "ChristmasItems"): Func Ride(id | nil) -> { ok, message? } | Func SetTrail(on) -> boolean (neuer Stand)
	Zum Prüfen ohne Spieltest: judge(step, dt, speed, strikes) -> ("ok" | "fast" | "teleport", strikes)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Rides: any = require(ConfigFolder:WaitForChild("ChristmasRides") :: ModuleScript)
local Machine: any = require(ConfigFolder:WaitForChild("TimeMachine") :: ModuleScript)
local BoundsConfig: any = require(ConfigFolder:WaitForChild("RideBounds") :: ModuleScript)
local Bounds: any = require(Shared:WaitForChild("Modules"):WaitForChild("RideBounds") :: ModuleScript)
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local Data: any = require((script.Parent :: Instance).Parent:WaitForChild("Data") :: ModuleScript)

local S = Rides.server
local G = BoundsConfig.server
local ATTR: string = Rides.attribute
local ATTR_TRAIL: string = Rides.trailOffAttribute
--- Solange eines davon gesetzt ist, wird nicht geritten.
local BUSY = { "InBattle", "InBossRaid", Machine.attributes.trip }

local ChristmasItemsService = {}

type Ride = { id: string, humanoid: Humanoid, root: BasePart, raise: number, last: Vector3, at: number, strikes: number, died: RBXScriptConnection,
	out: number, pulling: boolean, pulls: { number }, safe: Vector3, area: any }
local riding: { [Player]: Ride } = {}
local blocked: { [Player]: number } = {}

local function service(name: string): any
	local module = (script.Parent :: Instance):FindFirstChild(name)
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			return result
		end
	end
	return nil
end

local function isBusy(player: Player): boolean
	for _, name in BUSY do
		local value = player:GetAttribute(name)
		if value ~= nil and value ~= false then
			return true
		end
	end
	local trade = service("TradeService")
	return trade ~= nil and type(trade.isTrading) == "function" and trade.isTrading(player) == true
end

local function rig(player: Player): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and root:IsA("BasePart") and humanoid.Health > 0 then
		return humanoid, root
	end
	return nil, nil
end

--- Absteigen. Sicher mehrfach aufrufbar.
function ChristmasItemsService.dismount(player: Player)
	local ride = riding[player]
	riding[player] = nil
	if ride then
		ride.died:Disconnect()
		if ride.humanoid.Parent then
			ride.humanoid.HipHeight = math.max(ride.humanoid.HipHeight - ride.raise, 0)
		end
	end
	if player:GetAttribute(ATTR) ~= nil then
		player:SetAttribute(ATTR, nil)
	end
end

function ChristmasItemsService.mount(player: Player, id: any): (boolean, string?)
	local def = if type(id) == "string" then Rides.byId[id] else nil
	local christmas = service("ChristmasService")
	if def == nil or christmas == nil or not christmas.owns(player, def.id) or not Rides.fits(player, def) then
		return false, nil
	end
	local humanoid, root = rig(player)
	if humanoid == nil or root == nil or humanoid.Sit or root.Anchored or isBusy(player) then
		return false, Rides.texts.busy
	elseif os.clock() < (blocked[player] or 0) then
		return false, Rides.texts.wait
	end
	local area = Bounds.areaAt(root.Position)
	if def.fly and (area == nil or area.kind ~= "dragon" or (Bounds.distance(area, root.Position)) < -G.mountInside) then
		return false, Rides.texts.flySpace
	end
	ChristmasItemsService.dismount(player)
	humanoid.HipHeight += def.raise
	riding[player] = {
		id = def.id, humanoid = humanoid, root = root, raise = def.raise, last = root.Position, at = os.clock(), strikes = 0,
		out = 0, pulling = false, pulls = {}, safe = root.Position, area = area,
		died = humanoid.Died:Connect(function()
			ChristmasItemsService.dismount(player)
		end),
	}
	player:SetAttribute(ATTR, def.id)
	return true, nil
end

--- Eine Messung beurteilen: step = Weg in der Bodenebene, height = Höhenunterschied.
function ChristmasItemsService.judge(step: number, height: number, dt: number, speed: number, strikes: number): (string, number)
	if step > S.teleportStuds or height > S.teleportStuds * 1.5 then
		return "teleport", 0
	elseif step / math.max(dt, 0.05) > speed * S.tolerance + S.slack then
		local count = strikes + 1
		return if count >= S.strikes then "fast" else "ok", count
	end
	return "ok", 0
end

--- Ausserhalb der Grenzen (Config/RideBounds)? Fliegend: Rand, Sperrzonen, Höhe. Boden-Schlitten: auf einem Dach.
function ChristmasItemsService.outside(def: any, position: Vector3, feetY: number): boolean
	local area = Bounds.areaAt(position)
	if def.fly then
		if area == nil or area.kind ~= "dragon" then
			return true
		end
		local height = feetY - area.origin.Y
		return (Bounds.distance(area, position)) < -G.tolerance or height > G.top or height < G.bottom
	end
	return def.world == "dino" and area ~= nil and area.kind == "dino" and Bounds.onRoof(area, feetY, position)
end

--- Sanft zurück auf die Insel holen; passiert das immer wieder, absteigen.
local function pullBack(player: Player, ride: Ride, def: any, now: number)
	ride.out = 0
	ride.pulling = true
	table.insert(ride.pulls, now)
	while ride.pulls[1] and now - ride.pulls[1] > G.window do
		table.remove(ride.pulls, 1)
	end
	local root = ride.root
	local from = root.CFrame
	local goal = if def.fly and ride.area then Bounds.nearest(ride.area, root.Position, def.fly.start + 3) else ride.safe
	task.spawn(function()
		local steps = 10
		for i = 1, steps do
			if riding[player] ~= ride or root.Parent == nil then
				return
			end
			local t = i / steps
			root.CFrame = CFrame.new(from.Position:Lerp(goal, t * t * (3 - 2 * t))) * from.Rotation
			root.AssemblyLinearVelocity = Vector3.zero
			task.wait(G.seconds / steps)
		end
		ride.last, ride.at, ride.strikes, ride.pulling = root.Position, os.clock(), 0, false
		if #ride.pulls >= G.pulls then
			ChristmasItemsService.dismount(player)
		end
	end)
end

local function check(player: Player, ride: Ride, now: number)
	if ride.root.Parent == nil or player.Character ~= ride.humanoid.Parent or isBusy(player) or not Rides.fits(player, Rides.byId[ride.id]) then
		ChristmasItemsService.dismount(player)
		return
	end
	if ride.pulling then
		return
	end
	local def = Rides.byId[ride.id]
	local position = ride.root.Position
	local delta = position - ride.last
	local verdict, strikes = ChristmasItemsService.judge(Vector3.new(delta.X, 0, delta.Z).Magnitude, math.abs(delta.Y), now - ride.at, Rides.byId[ride.id].speed, ride.strikes)
	ride.last, ride.at, ride.strikes = position, now, strikes
	if verdict ~= "ok" then
		if verdict == "fast" then
			blocked[player] = now + S.blockSeconds
		end
		ChristmasItemsService.dismount(player)
	elseif ChristmasItemsService.outside(def, position, position.Y - ride.humanoid.HipHeight - ride.root.Size.Y / 2) then
		ride.out += 1
		if ride.out >= G.checks then
			pullBack(player, ride, def, now)
		end
	else
		ride.out = 0
		ride.safe = position
		ride.area = Bounds.areaAt(position) or ride.area
	end
end

local function onRide(player: Player, id: any): any
	if not Net.rateLimit(player, "ChristmasItems.Ride", 3) then
		return { ok = false, message = Rides.texts.wait }
	elseif id == nil then
		ChristmasItemsService.dismount(player)
		return { ok = true }
	end
	local ok, message = ChristmasItemsService.mount(player, id)
	return { ok = ok, message = message }
end

local function trailOff(player: Player): boolean
	local profile = Data.getProfile(player)
	local record = profile and type(profile.extra) == "table" and profile.extra.Christmas
	return type(record) == "table" and record.trailOff == true
end

local function onSetTrail(player: Player, on: any): boolean
	local christmas = service("ChristmasService")
	if type(on) == "boolean" and christmas and christmas.owns(player, "Trail") and Net.rateLimit(player, "ChristmasItems.SetTrail", 3) then
		Data.update(player, function(profile: any)
			profile.extra.Christmas.trailOff = if on then nil else true
		end)
	end
	local off = trailOff(player)
	player:SetAttribute(ATTR_TRAIL, if off then true else nil)
	return not off
end

function ChristmasItemsService:Init()
	Net.func("ChristmasItems", "Ride").OnServerInvoke = onRide
	Net.func("ChristmasItems", "SetTrail").OnServerInvoke = onSetTrail
end

function ChristmasItemsService:Start()
	local function added(player: Player)
		player.CharacterRemoving:Connect(function()
			ChristmasItemsService.dismount(player)
		end)
		for _, name in BUSY do
			player:GetAttributeChangedSignal(name):Connect(function()
				if riding[player] and isBusy(player) then
					ChristmasItemsService.dismount(player)
				end
			end)
		end
		if Data.waitForProfile(player, 180) ~= nil and trailOff(player) then
			player:SetAttribute(ATTR_TRAIL, true)
		end
	end
	Players.PlayerAdded:Connect(added)
	Players.PlayerRemoving:Connect(function(player: Player)
		ChristmasItemsService.dismount(player)
		blocked[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(added, player)
	end
	while true do
		task.wait(S.checkSeconds)
		local now = os.clock()
		for player, ride in table.clone(riding) do
			local ok, err = pcall(check, player, ride, now)
			if not ok then
				warn(`[ChristmasItems] {player.Name}: {err}`)
				ChristmasItemsService.dismount(player)
			end
		end
	end
end

return ChristmasItemsService
