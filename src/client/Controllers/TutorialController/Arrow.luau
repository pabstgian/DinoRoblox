--!strict
--[[
	TutorialController/Arrow.luau – Pfeil am Boden und schwebender Pfeil über dem Ziel (13.12.2026, Wunsch des Nutzers).
	Werte: Config/Tutorial.luau `arrow`. Nur auf dem Client (lokale Teile, keine Kollision, keine Treffer).

	    Arrow.setTarget(target?, label?)  Ziel: "egg:<EggId>" (nächster Kauf-Punkt "EggPrompt" dieses Eis) oder
	                                      "zone:<Name>" (nächste Lobby-Zone, Tag "LobbyZone", Attribut Zone) oder
	                                      "gate" (Tor auf dem nächsten Reise-Sockel, Config/Travel, 21.12.2026).
	                                      nil = alles weg.
	    Arrow.setVisible(visible)         ausblenden (z. B. im Kampf), Ziel bleibt gemerkt
	    Arrow.distance(): number?         Abstand Figur -> Ziel (Studs, waagrecht) oder nil

	13.12.2026 (Wunsch des Nutzers): feste Wege aus Config `arrow.routes` statt PathfindingService (die Treppe zur
	Ei-Tribüne hoch, dann rüber; gerade zum Kampf-Terminal), ohne Weg eine gerade Linie. Neu berechnet alle
	recomputeSeconds oder nach recomputeDistance Studs. Pfeil-Spitzen im Abstand `spacing` auf dem Boden (Raycast),
	mit ruhigem Farbverlauf. Unter `hidePathDistance` nur noch der schwebende Pfeil. Farbe Türkis (auf Sand gut sichtbar).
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
local playerGui = localPlayer:WaitForChild("PlayerGui")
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
local LIFT = 0.095

local Arrow = {}

local target: string? = nil
local label: string? = nil
local visible = true

local folder: Folder? = nil
type Chevron = { model: Model, left: BasePart, right: BasePart, stem: BasePart }
local chevrons: { Chevron } = {}
local beacon: Model? = nil
local beaconLabel: TextLabel? = nil
local beaconBase: Vector3? = nil

local points: { Vector3 } = {}
local computedAt = -math.huge
local computedFrom: Vector3? = nil
local computedFor: string? = nil
local heartbeat: RBXScriptConnection? = nil
local render: RBXScriptConnection? = nil

---------------------------------------------------------------------------
-- Ziel finden
---------------------------------------------------------------------------

local function getRoot(): BasePart?
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

local eggCache: { [string]: { BasePart } } = {}
local eggScannedAt = -math.huge

local function eggMarkers(eggId: string): { BasePart }
	local list = eggCache[eggId]
	if list ~= nil and #list > 0 and list[1].Parent ~= nil then
		return list
	end
	-- 19.12.2026: step() läuft jedes Bild. Die Karte (rund 48'000 Teile) höchstens alle 2 s durchsuchen, dann gleich
	-- für alle Eier.
	if os.clock() - eggScannedAt < 2 then
		return {}
	end
	eggScannedAt = os.clock()
	table.clear(eggCache)
	local map = Workspace:FindFirstChild("MapNeu") or Workspace
	for _, inst in map:GetDescendants() do
		if inst.Name == "EggPrompt" and inst:IsA("BasePart") then
			local id = inst:GetAttribute("EggId")
			if type(id) == "string" then
				local markers = eggCache[id]
				if markers == nil then
					markers = {}
					eggCache[id] = markers
				end
				table.insert(markers, inst)
			end
		end
	end
	return eggCache[eggId] or {}
end

local zoneCache: { [string]: { at: number, list: { BasePart } } } = {}

local function zoneAnchors(name: string): { BasePart }
	-- 19.12.2026: Ergebnis eine Sekunde behalten statt jedes Bild alle Zonen zu durchsuchen
	local cached = zoneCache[name]
	if cached and os.clock() - cached.at < 1 then
		local valid = #cached.list > 0
		for _, part in cached.list do
			if part.Parent == nil then
				valid = false
				break
			end
		end
		if valid then
			return cached.list
		end
	end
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
	zoneCache[name] = { at = os.clock(), list = found }
	return found
end

--- 21.12.2026: Mitte des nächsten Reise-Sockels (dort baut sich das gewählte Tor auf) als unsichtbares lokales Teil.
local gateMark: BasePart? = nil
local function gateParts(root: BasePart): { BasePart }
	local signs = Workspace:FindFirstChild("ReiseSchilder")
	local best: CFrame? = nil
	for _, sign in if signs then signs:GetChildren() else {} do
		local frame = sign:GetAttribute("GateFrame")
		if typeof(frame) == "CFrame"
			and (best == nil or (frame.Position - root.Position).Magnitude < (best.Position - root.Position).Magnitude) then
			best = frame
		end
	end
	if best == nil then
		return {}
	end
	local mark = gateMark
	if mark == nil or mark.Parent == nil then
		mark = Instance.new("Part")
		mark.Name = "GateMark"
		mark.Anchored = true
		mark.CanCollide = false
		mark.CanQuery = false
		mark.CanTouch = false
		mark.Transparency = 1
		mark.Size = Vector3.one
		mark.Parent = Workspace
		gateMark = mark
	end
	mark.Position = best.Position + Vector3.new(0, 0.5, 0)
	return { mark }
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
	elseif t == "gate" then
		list = gateParts(root)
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

-- The same layered silhouette works upright over the target and flat on the ground.
-- Local origin is the tip. +Y runs up the shaft and -Z faces the viewer.
local INK = Color3.fromHex("07132D")
local BLUE = Color3.fromHex("0866CF")
-- Keep the inlays legible in the meteor lighting without washing out the
-- contrast between facets. The pulse interpolates inside this same range.
local function accent(color: Color3): Color3
	return Color3.new(color.R * 0.64, color.G * 0.64, color.B * 0.64)
end
local CYAN = accent(COLOR)
local ICE = accent(Color3.fromHex("C9FCFF"))
local LIGHT = CYAN:Lerp(ICE, 0.34)
local TRAIL_HEIGHT = math.min(CHEVRON_LENGTH * 0.87, SPACING * 0.6)
local TRAIL_HEAD = TRAIL_HEIGHT * 0.67
local TRAIL_HALF = TRAIL_HEIGHT * 0.59
local TRAIL_STEM = math.min(CHEVRON_WIDTH * 1.85, TRAIL_HALF)

local function piece(parent: Model, name: string, size: Vector3, cf: CFrame, color: Color3, wedge: boolean?): BasePart
	local part: BasePart = if wedge then Instance.new("WedgePart") else Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	local lit = name:sub(1, 4) == "Face" or name:sub(-5) == "Gloss" or name == "Amber" or name == "Gold"
	part.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Color = color
	part.Size = size
	part.CFrame = cf
	part.Parent = parent
	return part
end

-- Two right triangles meet exactly along the ridge, without crossing at the tip.
local function layer(model: Model, name: string, z: number, depth: number, tip: number, shoulder: number,
	top: number, half: number, width: number, left: Color3, right: Color3): (BasePart, BasePart, BasePart)
	local function wing(side: number, color: Color3): BasePart
		local center = Vector3.new(side * half / 2, (tip + shoulder) / 2, z)
		local cf = CFrame.fromMatrix(center, -Vector3.zAxis * side, -Vector3.yAxis, -Vector3.xAxis * side)
		return piece(model, name .. (if side < 0 then "Left" else "Right"),
			Vector3.new(depth, shoulder - tip, half), cf, color, true)
	end
	local stem = piece(model, name .. "Stem", Vector3.new(width, top - shoulder, depth),
		CFrame.new(0, (top + shoulder) / 2, z), left)
	return stem, wing(-1, left), wing(1, right)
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
	local model = Instance.new("Model")
	model.Name = `Step{index}`
	layer(model, "Edge", 0, 0.075, 0, TRAIL_HEAD, TRAIL_HEIGHT, TRAIL_HALF, TRAIL_STEM, INK, INK)
	local stem, left, right = layer(model, "Face", -0.06, 0.055, 0.24, TRAIL_HEAD - 0.14,
		TRAIL_HEIGHT - 0.14, TRAIL_HALF - 0.33, TRAIL_STEM - 0.28, LIGHT, CYAN)
	stem.Color = CYAN
	model.WorldPivot = CFrame.identity
	local created: Chevron = { model = model, left = left, right = right, stem = stem }
	chevrons[index] = created
	model.Parent = parent
	return created
end

local function hideChevrons(from: number)
	for index = from, #chevrons do
		local model = chevrons[index].model
		if model.Parent then model.Parent = nil end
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
	local shaft = layer(model, "Edge", 0, 0.68, 0, 2.12, 4.22, 1.97, 1.82, INK, INK)
	layer(model, "Bevel", -0.38, 0.12, 0.26, 1.96, 4.05, 1.59, 1.48, BLUE, BLUE)
	layer(model, "Face", -0.48, 0.10, 0.54, 1.95, 4.02, 1.43, 1.42, LIGHT, CYAN)
	-- Edge catches and a recessed gold diamond on the stem.
	piece(model, "TopGloss", Vector3.new(1.34, 0.14, 0.045), CFrame.new(0, 3.94, -0.54), ICE)
	piece(model, "EdgeGloss", Vector3.new(0.12, 0.87, 0.045), CFrame.new(0.63, 3.43, -0.54), ICE)
	local diamond = CFrame.new(0, 2.75, -0.575) * CFrame.Angles(0, 0, math.pi / 4)
	piece(model, "Socket", Vector3.new(0.85, 0.85, 0.10), diamond, INK)
	piece(model, "Amber", Vector3.new(0.63, 0.63, 0.08),
		diamond * CFrame.new(0, 0, -0.08), accent(Color3.fromHex("FFA223")))
	piece(model, "Gold", Vector3.new(0.51, 0.51, 0.045),
		diamond * CFrame.new(0.045, 0.045, -0.13), accent(Color3.fromHex("FFE560")))

	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(150, 24)
	gui.StudsOffset = Vector3.new(0, 2.35, 0)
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
	text.Text = label or ""
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = 2.5
	stroke.Parent = text
	text.Parent = gui
	gui.Parent = shaft
	model.WorldPivot = CFrame.identity
	model.Parent = parent
	beacon = model
	beaconLabel = text
	return model
end

--- 19.12.2026 (Wunsch des Nutzers): steht am Portal die Zeitmaschine (Attribut TimeMachine = "open")? Dann die Seite
--- der Figur: -1 vorn (Spawn), 1 hinten. Sie hat nur vorn und hinten einen Eingang. Sonst nil.
local function machineSide(part: BasePart): number?
	-- 21.12.2026: das gewählte Tor (GateMark) betritt man ebenfalls nur von vorn oder hinten
	if part.Name ~= "GateMark" and (part.Name ~= "TravelTrigger" or localPlayer:GetAttribute("TimeMachine") ~= "open") then
		return nil
	end
	local root = getRoot()
	return if root and root.Position.Z > part.Position.Z then 1 else -1
end

-- Egg prompts are several studs in front of their displays. Keep routing to the
-- walkable marker, but point at the real egg on that stand, including lobby copies.
local function beaconTip(part: BasePart, goal: Vector3): Vector3
	local stand = part.Parent
	if part.Name == "EggPrompt" and stand then
		local collider = stand:FindFirstChild("EggCollider")
		if collider and collider:IsA("BasePart") then
			-- EggCollider is a cylinder rotated upright, its length is local X.
			return collider.Position + Vector3.yAxis * (collider.Size.X / 2 + 0.35)
		end
	end
	-- 19.12.2026 Zeitmaschine: im Tunnel wäre der Pfeil verdeckt, darum vor die Öffnung auf der Seite der Figur
	local side = machineSide(part)
	if side and part.Name == "GateMark" then
		return part.Position + Vector3.new(0, 7, side * 10)
	end
	if side then
		return part.Position + Vector3.new(0, 1.5, side * 15)
	end
	return goal + Vector3.yAxis * (BEACON_HEIGHT - 3.2)
end

local function placeBeacon(base: Vector3, t: number)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local model = ensureBeacon()
	local bob = math.sin(t * BEACON_BOB_SPEED) * math.min(0.32, BEACON_BOB)
	local tip = base + Vector3.yAxis * bob
	-- Follow the final camera orientation. A slight yaw reveals the bevel even
	-- when the player looks at the marker straight on.
	model:PivotTo(CFrame.new(tip) * camera.CFrame.Rotation * CFrame.Angles(0, math.pi + 0.14, 0))
	local text = beaconLabel
	if text and text.Text ~= (label or "") then
		text.Text = label or ""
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
	if target == "zone:Travel" then
		-- 21.12.2026: Wege nur in den Dino-Lobbys (die Drachen-Inseln liegen hoch oben und sind gedreht)
		local z = feet.Z - math.floor(goal.Z / LOBBY_STRIDE + 0.5) * LOBBY_STRIDE
		if math.abs(goal.Y) > 20 then
			route = nil
		elseif z < -30 or feet.Y > LEVEL_TOLERANCE then
			route = ROUTES["zone:Travel@nord"]
		end
	end
	if route == nil or #route == 0 then
		-- Zeitmaschine: von der Seite her erst vor den Eingang, dann gerade hinein
		local part = targetPart(getRoot() :: BasePart)
		local side = if part then machineSide(part) else nil
		if side then
			local away = feet - goal
			if math.abs(away.X) > math.max(5, math.abs(away.Z) * 0.22) then
				local gate = groundAt(Vector3.new(goal.X, feet.Y, goal.Z + side * 27), 6)
				if gate then
					return { feet, gate, goalFloor }
				end
			end
		end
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
type Placement = { frame: CFrame, scale: number, slot: number }
local placed: { Placement } = {}
local lastWave = -math.huge

-- Follow the ground plane, including pitched ramps. Snap to each stair tread's
-- centerline and shorten the arrow there so neither end clips through a riser.
local function onGround(p: Vector3, flat: Vector3, slot: number): Placement?
	local hit = Workspace:Raycast(p + Vector3.yAxis * 5, -Vector3.yAxis * 13, rayParams)
	if not hit or math.abs(hit.Position.Y - p.Y) >= 6 or hit.Normal.Y < 0.55 then
		return nil
	end
	local scale = 1
	local up = hit.Normal
	local pos = hit.Position
	local part = hit.Instance
	if part.Name:match("^StairTread") then
		local localPos = part.CFrame:PointToObjectSpace(pos)
		pos -= part.CFrame.ZVector * localPos.Z
		scale = math.clamp((part.Size.Z - 0.54) / TRAIL_HEIGHT, 0.42, 1)
	end
	local right = flat:Cross(up).Unit
	local back = right:Cross(up)
	local frame = CFrame.fromMatrix(pos + up * LIFT, right, back, -up)
	return { frame = frame * CFrame.new(0, -TRAIL_HEIGHT * scale / 2, 0), scale = scale, slot = slot }
end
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
		local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local mark = if flat.Magnitude > 0.01 then onGround(p, flat, k) else nil
		if mark then
			local prev = placed[#placed]
			if not prev or (mark.frame.Position - prev.frame.Position).Magnitude > SPACING * 0.62 then
				table.insert(placed, mark)
			end
		end
		k -= 1
	end
	-- Move only when the path changes; the pulse never shifts the geometry.
	for index, mark in placed do
		local c = chevronAt(index)
		if c.model:GetScale() ~= mark.scale then c.model:ScaleTo(mark.scale) end
		c.model:PivotTo(mark.frame)
		c.model.Parent = folder
	end
	hideChevrons(#placed + 1)
	lastWave = -math.huge
end

-- The phase is measured from the goal so passing a marker never resets
-- the downstream wave. No alpha blinking or animated height changes.
local function drawChevrons(t: number)
	if t - lastWave < 1 / 24 then return end
	lastWave = t
	for index, mark in placed do
		local c = chevrons[index]
		local phase = (t * WAVE_SPEED * 0.3 + mark.slot * WAVE_STEP * 0.65) * 2 * math.pi
		local pulse = ((math.sin(phase) + 1) * 0.5) ^ 3
		c.left.Color = LIGHT:Lerp(ICE, pulse * 0.48)
		c.right.Color = CYAN:Lerp(ICE, pulse * 0.32)
		c.stem.Color = CYAN:Lerp(ICE, pulse * 0.32)
	end
end

---------------------------------------------------------------------------
-- Takt
---------------------------------------------------------------------------

local function clearAll()
	beaconBase = nil
	placedFrom = nil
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
	beaconBase = beaconTip(part, goal)

	local offset = goal - root.Position
	local flatDistance = Vector3.new(offset.X, 0, offset.Z).Magnitude
	if flatDistance < HIDE_PATH_DISTANCE then
		placedFrom = nil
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
	render = RunService.PreRender:Connect(function()
		local base = beaconBase
		if base and not playerGui:GetAttribute("DinosaurrEggPreview") then
			placeBeacon(base, os.clock())
		elseif beacon then
			hideBeacon()
		end
	end)
	heartbeat = RunService.Heartbeat:Connect(function()
		xpcall(step, function(err)
			warn(`[Tutorial] Arrow: {tostring(err)}`)
		end)
	end)
end

local function stopRunning()
	local connection = heartbeat
	if connection then
		connection:Disconnect()
	end
	heartbeat = nil
	if render then render:Disconnect() end
	render = nil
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
		clearAll()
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
