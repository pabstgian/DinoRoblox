--!strict
--[[
	TutorialController/Arrow.luau – Pfeil am Boden und schwebender Pfeil über dem Ziel (13.12.2026, Wunsch des Nutzers).
	Werte: Config/Tutorial.luau `arrow`. Nur auf dem Client (lokale Teile, keine Kollision, keine Treffer).

	    Arrow.setTarget(target?, label?)  Ziel: "egg:<EggId>" (nächster Kauf-Punkt "EggPrompt" dieses Eis) oder
	                                      "zone:<Name>" (nächste Lobby-Zone, Tag "LobbyZone", Attribut Zone).
	                                      nil = alles weg.
	    Arrow.setVisible(visible)         ausblenden (z. B. im Kampf), Ziel bleibt gemerkt
	    Arrow.distance(): number?         Abstand Figur -> Ziel (Studs, waagrecht) oder nil

	13.12.2026 (Wunsch des Nutzers): feste Wege aus Config `arrow.routes` statt PathfindingService (die Treppe zur
	Ei-Tribüne hoch, dann rüber; gerade zum Kampf-Terminal), ohne Weg eine gerade Linie. Neu berechnet alle
	recomputeSeconds oder nach recomputeDistance Studs. Pfeil-Spitzen im Abstand `spacing` auf dem Boden (Raycast),
	mit Lauflicht. Unter `hidePathDistance` nur noch der schwebende Pfeil. Farbe Türkis (auf Sand gut sichtbar).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Tutorial") :: ModuleScript) :: any
local ParkConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Park") :: ModuleScript) :: any
--- 14.12.2026: in den Parks (eigene Welt ab Park.world.origin) keine Pfeile, sie würden quer über den Park laufen.
local PARK_MIN_X: number = ParkConfig.world.origin.X - ParkConfig.world.pitch.X / 2

local localPlayer = Players.LocalPlayer
local A = Config.arrow or {}

local COLOR: Color3 = A.color or Color3.fromRGB(255, 197, 49)
local SPACING: number = A.spacing or 4
local MAX_CHEVRONS: number = A.maxChevrons or 60
local CHEVRON_LENGTH: number = A.chevronLength or 2.2
local CHEVRON_WIDTH: number = A.chevronWidth or 0.45
local WAVE_SPEED: number = A.waveSpeed or 2.2
local WAVE_STEP: number = A.waveStep or 0.28
local RECOMPUTE_DISTANCE: number = A.recomputeDistance or 6
local RECOMPUTE_SECONDS: number = A.recomputeSeconds or 2
local HIDE_PATH_DISTANCE: number = A.hidePathDistance or 10
local BEACON_HEIGHT: number = A.beaconHeight or 9
local BEACON_BOB: number = A.beaconBob or 1.2
local BEACON_BOB_SPEED: number = A.beaconBobSpeed or 2.4
--- Pfeil-Spitzen erst ab so vielen Studs vor der Figur (nicht unter den Füssen).
local START_OFFSET = 3
--- Spitzen so hoch über dem Weg (gegen Z-Fighting mit dem Boden).
local LIFT = 0.18

local Arrow = {}

local target: string? = nil
local label: string? = nil
local visible = true

local folder: Folder? = nil
type Chevron = { left: BasePart, right: BasePart }
local chevrons: { Chevron } = {}
local beacon: Model? = nil
local beaconLabel: TextLabel? = nil
local beaconBase: Vector3? = nil

local points: { Vector3 } = {}
local computing = false
local computedAt = -math.huge
local computedFrom: Vector3? = nil
local computedFor: string? = nil
local heartbeat: RBXScriptConnection? = nil

---------------------------------------------------------------------------
-- Ziel finden
---------------------------------------------------------------------------

local function getRoot(): BasePart?
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

local eggCache: { [string]: { BasePart } } = {}

local function eggMarkers(eggId: string): { BasePart }
	local list = eggCache[eggId]
	if list ~= nil and #list > 0 and list[1].Parent ~= nil then
		return list
	end
	local found: { BasePart } = {}
	local map = Workspace:FindFirstChild("MapNeu") or Workspace
	for _, inst in map:GetDescendants() do
		if inst.Name == "EggPrompt" and inst:IsA("BasePart") and inst:GetAttribute("EggId") == eggId then
			table.insert(found, inst)
		end
	end
	eggCache[eggId] = found
	return found
end

local function zoneAnchors(name: string): { BasePart }
	local found: { BasePart } = {}
	for _, inst in CollectionService:GetTagged("LobbyZone") do
		if inst:IsA("Model") and inst:GetAttribute("Zone") == name then
			-- 14.12.2026 (Wunsch des Nutzers): Zeitalter-Portal -> in die Kugel führen (TravelTrigger), nicht
			-- zum Anker vor dem Sockel. Man reist durch Hineinlaufen.
			local trigger = inst:FindFirstChild("TravelTrigger", true)
			local anchor = inst:FindFirstChild("PromptAnchor")
			if trigger and trigger:IsA("BasePart") then
				table.insert(found, trigger)
			elseif anchor and anchor:IsA("BasePart") then
				table.insert(found, anchor)
			elseif inst.PrimaryPart then
				table.insert(found, inst.PrimaryPart)
			end
		end
	end
	return found
end

--- Zielpunkt am Boden (Position des Ankers) für das aktuelle Ziel, nächster zur Figur.
local function targetPart(root: BasePart): BasePart?
	local t = target
	if t == nil then
		return nil
	end
	local list: { BasePart }
	if string.sub(t, 1, 4) == "egg:" then
		list = eggMarkers(string.sub(t, 5))
	elseif string.sub(t, 1, 5) == "zone:" then
		list = zoneAnchors(string.sub(t, 6))
	else
		return nil
	end
	local best: BasePart? = nil
	local bestDistance = math.huge
	for _, part in list do
		if part.Parent ~= nil then
			local distance = (part.Position - root.Position).Magnitude
			if distance < bestDistance then
				best = part
				bestDistance = distance
			end
		end
	end
	return best
end

--- Zielpunkt eines Ziel-Teils: bei der Portal-Kugel (TravelTrigger) deren Unterseite, dort läuft man hinein.
local function goalOf(part: BasePart): Vector3
	if part.Name == "TravelTrigger" then
		return part.Position - Vector3.new(0, part.Size.Y / 2, 0)
	end
	return part.Position
end

---------------------------------------------------------------------------
-- Teile (lokal, ohne Kollision)
---------------------------------------------------------------------------

local function neonPart(name: string, size: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = COLOR
	part.Size = size
	part.Transparency = 1
	part.Parent = parent
	return part
end

local function ensureFolder(): Folder
	local existing = folder
	if existing and existing.Parent then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = "TutorialArrow"
	created.Parent = Workspace
	folder = created
	chevrons = {}
	beacon = nil
	beaconLabel = nil
	return created
end

local function chevronAt(index: number): Chevron
	local existing = chevrons[index]
	if existing then
		return existing
	end
	local parent = ensureFolder()
	local size = Vector3.new(CHEVRON_WIDTH, 0.12, CHEVRON_LENGTH)
	local created: Chevron = {
		left = neonPart(`Chevron{index}L`, size, parent),
		right = neonPart(`Chevron{index}R`, size, parent),
	}
	chevrons[index] = created
	return created
end

local function hideChevrons(from: number)
	for index = from, #chevrons do
		local c = chevrons[index]
		c.left.Transparency = 1
		c.right.Transparency = 1
	end
end

local function ensureBeacon(): Model
	local existing = beacon
	if existing and existing.Parent then
		return existing
	end
	local parent = ensureFolder()
	local model = Instance.new("Model")
	model.Name = "Beacon"
	-- Pfeil nach unten: Schaft und zwei schräge Schenkel (Spitze unten)
	local shaft = neonPart("Shaft", Vector3.new(0.7, 3, 0.7), model)
	shaft.Transparency = 0
	local legL = neonPart("HeadL", Vector3.new(0.7, 2.4, 0.7), model)
	legL.Transparency = 0
	local legR = neonPart("HeadR", Vector3.new(0.7, 2.4, 0.7), model)
	legR.Transparency = 0
	model.PrimaryPart = shaft

	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(260, 56)
	gui.StudsOffset = Vector3.new(0, 3.6, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 400
	gui.Adornee = shaft
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeColor3 = Color3.fromRGB(10, 60, 110)
	text.TextStrokeTransparency = 0
	text.Text = ""
	text.Parent = gui
	gui.Parent = shaft

	model.Parent = parent
	beacon = model
	beaconLabel = text
	return model
end

local function placeBeacon(base: Vector3, t: number)
	local model = ensureBeacon()
	local bob = math.sin(t * BEACON_BOB_SPEED * math.pi) * BEACON_BOB
	local top = base + Vector3.new(0, BEACON_HEIGHT + bob, 0)
	local spin = CFrame.Angles(0, t * 1.5, 0)
	local shaft = model:FindFirstChild("Shaft") :: BasePart
	local legL = model:FindFirstChild("HeadL") :: BasePart
	local legR = model:FindFirstChild("HeadR") :: BasePart
	-- Spitze bei top - 3.2, Schenkel 40° schräg nach oben, Schaft darüber
	local tip = CFrame.new(top - Vector3.new(0, 3.2, 0)) * spin
	shaft.CFrame = tip * CFrame.new(0, 2.6, 0)
	legL.CFrame = tip * CFrame.Angles(0, 0, math.rad(40)) * CFrame.new(0, 1.1, 0)
	legR.CFrame = tip * CFrame.Angles(0, 0, math.rad(-40)) * CFrame.new(0, 1.1, 0)
	local labelText = beaconLabel
	if labelText then
		labelText.Text = label or ""
	end
end

local function hideBeacon()
	local model = beacon
	if model then
		model:Destroy()
	end
	beacon = nil
	beaconLabel = nil
end

---------------------------------------------------------------------------
-- Weg (13.12.2026, Wunsch des Nutzers: keine krummen Pathfinding-Wege mehr)
---------------------------------------------------------------------------
--[[
	Feste Wege aus Config.Tutorial.arrow.routes[Ziel] (z. B. "egg:Trias_1": die Treppe zur Ei-Tribüne hoch, dann
	rüber; "zone:Battle": gerade am Portal vorbei zum Kampf-Terminal). Die Punkte gelten für die Lobby bei Z = 0 und
	werden mit dem Ziel um lobbyStride (4000) verschoben. Einstieg: der Punkt, über den der Rest am kürzesten ist und
	der von der Figur aus frei erreichbar ist (gleiche Höhe, kein Hindernis). Ohne Weg: gerade Linie zum Ziel.
	Die Spitzen liegen per Raycast auf dem Boden (auch auf den Stufen) und stehen still (gemessen vom Ziel aus).
]]

local ROUTES: { [string]: { Vector3 } } = A.routes or {}
local LOBBY_STRIDE: number = A.lobbyStride or 4000
--- Höhenunterschied (Studs), ab dem ein Weg-Punkt als "andere Ebene" gilt (Tribüne 7 Studs über dem Platz).
local LEVEL_TOLERANCE = 4
--- Spitzen neu legen, wenn die Figur so weit gelaufen ist.
local RELAYOUT_DISTANCE = 1

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
rayParams.RespectCanCollide = true

local function refreshRayFilter()
	local list: { Instance } = {}
	local f = folder
	if f then
		table.insert(list, f)
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character then
			table.insert(list, character)
		end
	end
	rayParams.FilterDescendantsInstances = list
end

--- Boden unter p: von p.Y + above nach unten (bis p.Y - 8). nil = nichts getroffen.
local function groundAt(p: Vector3, above: number): Vector3?
	local result = Workspace:Raycast(p + Vector3.new(0, above, 0), Vector3.new(0, -(above + 8), 0), rayParams)
	return if result then result.Position else nil
end

--- Frei begehbar von a nach b (alle 3 Studs: Boden da, nichts höher als die höhere Seite + 1.6)?
local function segmentClear(a: Vector3, b: Vector3): boolean
	local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local top = math.max(a.Y, b.Y) + 1.6
	local steps = math.floor(flat.Magnitude / 3)
	for i = 1, steps do
		local p = a:Lerp(b, i / (steps + 1))
		local hit = groundAt(Vector3.new(p.X, top, p.Z), 12)
		if hit == nil or hit.Y > top then
			return false
		end
	end
	return true
end

--- Weg-Punkte von den Füssen bis zum Boden unter dem Ziel.
local function buildRoute(feet: Vector3, goal: Vector3): { Vector3 }
	local goalFloor = groundAt(goal, 1) or (goal - Vector3.new(0, 3, 0))
	local route = if target then ROUTES[target :: string] else nil
	if route == nil or #route == 0 then
		return { feet, goalFloor }
	end
	local shift = Vector3.new(0, 0, math.floor(goal.Z / LOBBY_STRIDE + 0.5) * LOBBY_STRIDE)
	local full: { Vector3 } = {}
	for _, p in route do
		table.insert(full, p + shift)
	end
	table.insert(full, goalFloor)
	local rest = table.create(#full, 0)
	for i = #full - 1, 1, -1 do
		rest[i] = rest[i + 1] + (full[i + 1] - full[i]).Magnitude
	end
	local order: { { index: number, cost: number } } = {}
	for i, p in full do
		local cost = Vector3.new(p.X - feet.X, 0, p.Z - feet.Z).Magnitude + rest[i]
		if math.abs(p.Y - feet.Y) > LEVEL_TOLERANCE then
			cost += 10000
		end
		table.insert(order, { index = i, cost = cost })
	end
	table.sort(order, function(x, y)
		return x.cost < y.cost
	end)
	local start = order[1].index
	for n = 1, math.min(#order, 8) do
		local candidate = order[n]
		if candidate.cost < 10000 and segmentClear(feet, full[candidate.index]) then
			start = candidate.index
			break
		end
	end
	local result = { feet }
	for i = start, #full do
		table.insert(result, full[i])
	end
	return result
end

--- Gelegte Spitzen (von der Figur zum Ziel) und wo die Figur beim Legen stand.
local placed: { CFrame } = {}
local placedFrom: Vector3? = nil

--- Spitzen alle SPACING Studs, gemessen vom Ziel aus (stehen still), ab START_OFFSET vor der Figur.
local function layoutPath(feet: Vector3)
	placedFrom = feet
	placed = {}
	local count = #points
	if count < 2 then
		return
	end
	points[1] = feet
	local lengths = table.create(count, 0)
	for i = 2, count do
		lengths[i] = lengths[i - 1] + (points[i] - points[i - 1]).Magnitude
	end
	local total = lengths[count]
	local k = math.floor((total - START_OFFSET) / SPACING)
	local segment = 2
	while k >= 1 and #placed < MAX_CHEVRONS do
		local at = total - k * SPACING
		while segment < count and lengths[segment] < at do
			segment += 1
		end
		local a = points[segment - 1]
		local b = points[segment]
		local span = lengths[segment] - lengths[segment - 1]
		local alpha = if span > 0.01 then (at - lengths[segment - 1]) / span else 0
		local p = a:Lerp(b, math.clamp(alpha, 0, 1))
		local hit = groundAt(p, 5)
		local y = if hit and math.abs(hit.Y - p.Y) < 6 then hit.Y else p.Y
		local position = Vector3.new(p.X, y + LIFT, p.Z)
		local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		if flat.Magnitude < 0.01 then
			flat = Vector3.new(0, 0, -1)
		end
		table.insert(placed, CFrame.lookAt(position, position + flat.Unit))
		k -= 1
	end
end

--- Spitzen zeigen, mit Lauflicht Richtung Ziel.
local function drawChevrons(t: number)
	for index, frame in placed do
		local c = chevronAt(index)
		-- Spitze vorne: Schenkel je 40° nach hinten geöffnet
		c.left.CFrame = frame * CFrame.Angles(0, math.rad(40), 0) * CFrame.new(0, 0, CHEVRON_LENGTH / 2)
		c.right.CFrame = frame * CFrame.Angles(0, math.rad(-40), 0) * CFrame.new(0, 0, CHEVRON_LENGTH / 2)
		local wave = (math.sin((t * WAVE_SPEED - index * WAVE_STEP) * 2 * math.pi) + 1) / 2
		local transparency = 0.35 - 0.35 * wave
		c.left.Transparency = transparency
		c.right.Transparency = transparency
	end
	hideChevrons(#placed + 1)
end

---------------------------------------------------------------------------
-- Takt
---------------------------------------------------------------------------

local function clearAll()
	hideChevrons(1)
	hideBeacon()
end

local function feetOf(root: BasePart): Vector3
	local character = root.Parent
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local hip = if humanoid then humanoid.HipHeight else 2
	return root.Position - Vector3.new(0, hip + root.Size.Y / 2, 0)
end

local function step()
	if target == nil or not visible then
		clearAll()
		return
	end
	local root = getRoot()
	if root and root.Position.X >= PARK_MIN_X then
		clearAll()
		return
	end
	local part = if root then targetPart(root) else nil
	if root == nil or part == nil then
		clearAll()
		return
	end
	local t = os.clock()
	local goal = goalOf(part)
	beaconBase = goal
	placeBeacon(goal, t)

	local offset = goal - root.Position
	local flatDistance = Vector3.new(offset.X, 0, offset.Z).Magnitude
	if flatDistance < HIDE_PATH_DISTANCE then
		hideChevrons(1)
		return
	end
	local feet = feetOf(root)
	local from = computedFrom
	if computedFor ~= target
		or from == nil
		or (feet - from).Magnitude > RECOMPUTE_DISTANCE
		or t - computedAt > RECOMPUTE_SECONDS
	then
		refreshRayFilter()
		computedAt = t
		computedFrom = feet
		computedFor = target
		points = buildRoute(feet, goal)
		layoutPath(feet)
	else
		local last = placedFrom
		if last == nil or (feet - last).Magnitude > RELAYOUT_DISTANCE then
			layoutPath(feet)
		end
	end
	drawChevrons(t)
end

local function ensureRunning()
	if heartbeat ~= nil then
		return
	end
	heartbeat = RunService.Heartbeat:Connect(function()
		local ok, err = pcall(step)
		if not ok then
			warn(`[Tutorial] Pfeil: {tostring(err)}`)
		end
	end)
end

local function stopRunning()
	local connection = heartbeat
	if connection then
		connection:Disconnect()
	end
	heartbeat = nil
	clearAll()
	points = {}
	computedFor = nil
	computedFrom = nil
end

---------------------------------------------------------------------------
-- Öffentlich
---------------------------------------------------------------------------

function Arrow.setTarget(newTarget: string?, newLabel: string?)
	if newTarget == target and newLabel == label then
		return
	end
	if newTarget ~= target then
		points = {}
		computedFor = nil
	end
	target = newTarget
	label = newLabel
	if target == nil then
		stopRunning()
	else
		ensureRunning()
	end
end

function Arrow.setVisible(isVisible: boolean)
	visible = isVisible
	if not isVisible then
		clearAll()
	end
end

function Arrow.distance(): number?
	if target == nil then
		return nil
	end
	local root = getRoot()
	local part = if root then targetPart(root) else nil
	if root == nil or part == nil then
		return nil
	end
	local offset = goalOf(part) - root.Position
	return Vector3.new(offset.X, 0, offset.Z).Magnitude
end

return Arrow
