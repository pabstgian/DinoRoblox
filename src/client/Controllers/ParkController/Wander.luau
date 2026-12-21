--!strict
--[[
	ParkController/Wander – die ausgestellten Dinos laufen frei im Park herum (13.12.2026, Wunsch des Nutzers).

	Nur Anzeige auf dem Client (wie die Begleiter): verankerte Modelle aus DinoBuilder (detail "low", animiert über
	Shared.Animations "Walk"/"Idle"), per PivotTo bewegt. Jeder Client lässt die Dinos selbst zufällig laufen; die
	Wege müssen nicht bei allen Spielern gleich sein.

	Wege: Laufpunkte aus Park.getLandscape().walk (Gras, Sand, Hügel; nicht im Wasser, nicht an Bäumen, Felsen und
	Zaun). Ein neues Ziel muss `hopMin`..`hopMax` entfernt sein und die gerade Strecke dahin frei
	(Park.isSegmentClear). Dazwischen stehen die Dinos `idleMin`..`idleMax` Sekunden. Höhe: Raycast aufs Terrain.

	    local herd = Wander.new(plotIndex, ownerUserId, parent, settings)
	    herd.setEntries(slots)                 -- { [slotKey] = { d, v, l, f } }
	    herd.step(dt, focus, budget)           -- budget = { builds = n } (wird verringert)
	    herd.wantModels(n)                     -- höchstens n Modelle (Leistung)
	    herd.count(), herd.destroy()

	Wasser-Dinos (15.12.2026, Wunsch des Nutzers): Arten mit Tag "Wasser" ohne "Land" (Data.getTags) laufen nicht,
	sondern schwimmen im grossen Dino-See (ParkTycoon.bigLake): Ziele im Wasser mit Abstand zum Ufer und zum Steg,
	ab und zu zum Steg-Ende. Höhe = Wasseroberfläche (Raycast mit Wasser), Körper halb eingetaucht, leichtes Wippen.
	Tempo der Animation: Park.wander.cadence / swimCadence (Füsse passen zur Geschwindigkeit).

	Fressen (21.12.2026, Wunsch des Nutzers): ab und zu läuft ein Dino zu seinem Futter der Park-Deko
	(ParkTycoon.getDecor): Fleischfresser (Tag "Fleischfresser") zu den Fleischstücken, alle anderen zu Grasbüscheln und
	Büschen; Riesen, deren Maul nicht bis zum Boden reicht (Brachiosaurus), zu den Blättern der Bäume. Er bleibt davor stehen, senkt nur Hals und Kopf und bewegt leicht das Maul (Animation "Eat"). Das Futter
	bleibt liegen. Fliegende und schwimmende Dinos fressen nicht.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local ParkConfig = require(ConfigFolder:WaitForChild("Park") :: ModuleScript)
local TycoonConfig = require(ConfigFolder:WaitForChild("ParkTycoon") :: ModuleScript) -- Park zum Ausbauen (14.12.2026)
local DinoBuilder = require(Shared:WaitForChild("Modules"):WaitForChild("DinoBuilder") :: ModuleScript)
local ViewCull = require(Shared:WaitForChild("Modules"):WaitForChild("ViewCull") :: ModuleScript) -- 19.12.2026
local TycoonScenery = require(script.Parent:WaitForChild("Tycoon") :: ModuleScript) -- Deko-Ordner fürs Fressen

local EAT_CHANCE = { plant = 0.4, meat = 0.75 } -- Anteil der neuen Ziele, die ein Futterplatz sind (Fleisch gibt es weniger)
local EAT_TIME = { 5, 9 } -- Sekunden Kauen
local EAT_RANGE = { plant = 70, meat = 130 } -- Futter höchstens so weit weg suchen

type Food = { i: number, x: number, z: number, kind: string, near: number, height: number, busy: boolean }

local DataModule: any = nil
do
	local ok, result = pcall(function()
		return require(Shared:WaitForChild("Data", 10) :: ModuleScript)
	end)
	if ok then
		DataModule = result
	end
end

--- Wasser-Dino: Tag "Wasser" und kein "Land" (Tanystropheus, Spinosaurus usw. laufen weiter).
local swimCache: { [string]: boolean } = {}
local function isSwimmer(dinoId: string): boolean
	local cached = swimCache[dinoId]
	if cached ~= nil then
		return cached
	end
	local water, land = false, false
	if DataModule then
		local ok, tags = pcall(DataModule.getTags, dinoId)
		if ok and type(tags) == "table" then
			for _, t in tags do
				if t == "Wasser" then
					water = true
				elseif t == "Land" then
					land = true
				end
			end
		end
	end
	local result = water and not land
	swimCache[dinoId] = result
	return result
end

--- Fleischfresser fressen Fleischstücke, alle anderen Pflanzen.
local function isCarnivore(dinoId: string): boolean
	if DataModule then
		local ok, tags = pcall(DataModule.getTags, dinoId)
		return ok and type(tags) == "table" and table.find(tags, "Fleischfresser") ~= nil
	end
	return false
end

local Animations: any = nil
do
	local ok, result = pcall(function()
		return require(Shared:WaitForChild("Animations", 10) :: ModuleScript)
	end)
	if ok then
		Animations = result
	end
end

local hoverByPlan: { [string]: number } = {}
do
	local ok, result = pcall(function()
		return require(ConfigFolder:WaitForChild("Companions") :: ModuleScript)
	end)
	if ok and type(result) == "table" and type(result.visual) == "table" and type(result.visual.hoverByPlan) == "table" then
		hoverByPlan = result.visual.hoverByPlan
	end
end

type Entry = { d: string, v: string, l: number, f: boolean? }

type Dino = {
	key: string,
	entry: Entry,
	sig: string,
	model: Model?,
	failed: boolean,
	scale: number,
	length: number,
	hover: number,
	pos: Vector2,
	y: number,
	groundY: number,
	yaw: number,
	target: Vector2?,
	speed: number,
	wait: number,
	anim: string,
	rayAt: Vector2,
	phase: number,
	swim: boolean,
	height: number,
	food: Food?,
	meat: boolean,
	tall: boolean, -- Maul reicht nicht bis zum Boden
	eatT: number,
	eatDur: number,
}

export type Herd = {
	setEntries: (slots: { [string]: Entry }) -> (),
	step: (dt: number, focus: Vector3?, budget: { builds: number }) -> (),
	wantModels: (count: number) -> (),
	count: () -> number,
	destroy: () -> (),
}

local Wander = {}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { Workspace.Terrain }

local function entrySig(e: Entry): string
	return e.d .. "|" .. e.v .. "|" .. tostring(e.l) .. (if e.f then "|F" else "")
end

local function lerpAngle(a: number, b: number, t: number): number
	local d = (b - a + math.pi) % (2 * math.pi) - math.pi
	return a + d * t
end

function Wander.new(plotIndex: number, ownerUserId: number, parent: Instance, settings: ParkConfig.RenderSettings): Herd
	local W = ParkConfig.wander
	local base = ParkConfig.getPlotCFrame(plotIndex)
	local land = ParkConfig.getLandscape()
	local walk = land.walk
	-- Park zum Ausbauen (14.12.2026): Laufpunkte nur in der gekauften Fläche, nicht im Wasser/Eis.
	-- Stand aus den Attributen des Parzellen-Modells (ParkService/Tycoon), jede Sekunde geprüft.
	local TYC = TycoonConfig.enabled
	local tState = TycoonConfig.start()
	local tKey = ""
	local tTimer = 0
	local function plotModel(): Instance?
		local root = Workspace:FindFirstChild(ParkConfig.world.folderName)
		return root and root:FindFirstChild("Plot_" .. tostring(plotIndex))
	end
	-- Futterplätze (Grasbüschel, Büsche) des aktuellen Stands
	local plants: { Food } = {}
	local meats: { Food } = {}
	local leaves: { Food } = {}
	local foodById: { [number]: Food } = {}
	local function rebuildFood()
		table.clear(plants)
		table.clear(meats)
		table.clear(leaves)
		local wz, iz = TycoonConfig.waterZone(tState), TycoonConfig.iceZone(tState)
		for i, d in TycoonConfig.getDecor() do
			if (d.kind == "tuft" or d.kind == "bush" or d.kind == "meat" or d.kind == "tree") and TycoonConfig.decorShown(tState, d)
				and not TycoonConfig.inWaterBox(wz, d.x, d.z, 3) and not TycoonConfig.inIce(iz, d.x, d.z, 2) then
				local f = foodById[i]
				if f == nil then
					-- near = Maul so weit vor der Mitte des Futters, height = Höhe des Mauls beim Fressen
					-- (Bäume: Unterkante der Krone, Massstab wie in ParkController/Tycoon treeModel)
					local near = if d.kind == "bush" then 2.7 * d.size elseif d.kind == "meat" then 1.5 * d.size elseif d.kind == "tree" then 5 * d.size else 0
					local height = if d.kind == "bush" then 2.1 * d.size elseif d.kind == "meat" then 1.7 * d.size elseif d.kind == "tree" then 17 * (0.32 + 0.22 * d.size) else 0.8
					f = { i = i, x = d.x, z = d.z, kind = d.kind, near = near, height = height, busy = false }
					foodById[i] = f
				end
				table.insert(if d.kind == "meat" then meats elseif d.kind == "tree" then leaves else plants, f)
			end
		end
	end
	local function refreshArea(): boolean
		if not TYC then
			return false
		end
		local s = TycoonConfig.fromAttributes(plotModel())
		local k = `{s.area}/{s.water}/{s.ice}/{s.rock or 0}`
		if k == tKey then
			return false
		end
		tKey = k
		tState = s
		local points = TycoonConfig.walkPoints(s)
		walk = if #points > 0 then points else { Vector2.new(0, TycoonConfig.front - 30) }
		rebuildFood()
		return true
	end
	refreshArea()
	local function segmentClear(a: Vector2, b: Vector2): boolean
		if TYC then
			return TycoonConfig.isSegmentClear(tState, a, b)
		end
		return ParkConfig.isSegmentClear(a, b)
	end
	local rng = Random.new()

	-- Schwimm-Ziele im grossen Dino-See (lokal), Raster wie die Laufpunkte
	local LAKE = TycoonConfig.bigLake
	local swimPoints: { Vector2 } = {}
	if LAKE then
		local reach = LAKE.r + 6
		local x = -reach
		while x <= reach do
			local z = -reach
			while z <= reach do
				local px, pz = LAKE.x + x, LAKE.z + z
				if TycoonConfig.lakeInset(px, pz) > 3 then
					table.insert(swimPoints, Vector2.new(px, pz))
				end
				z += 4
			end
			x += 4
		end
	end
	local function swimMargin(d: Dino): number
		return W.swimShoreMargin + d.length * 0.4
	end
	local function swimOk(d: Dino, p: Vector2): boolean
		return TycoonConfig.lakeInset(p.X, p.Y) >= swimMargin(d) and TycoonConfig.dockDistance(p.X, p.Y) >= d.length * 0.35 + 2
	end
	--- Strecke a -> b bleibt im Wasser und weg vom Steg (unterwegs etwas weniger Abstand als am Ziel).
	local function swimSegmentClear(d: Dino, a: Vector2, b: Vector2): boolean
		local delta = b - a
		local n = math.max(1, math.ceil(delta.Magnitude / 3))
		for i = 1, n do
			local p = a + delta * (i / n)
			if TycoonConfig.lakeInset(p.X, p.Y) < swimMargin(d) * 0.6 or TycoonConfig.dockDistance(p.X, p.Y) < d.length * 0.3 + 1 then
				return false
			end
		end
		return true
	end
	local function lakeFallback(): Vector2
		return Vector2.new(LAKE.x, LAKE.z) - LAKE.dockDir * (LAKE.r * 0.4)
	end
	local function randomSwimPoint(d: Dino?): Vector2
		if #swimPoints == 0 then
			return lakeFallback()
		end
		for _ = 1, 12 do
			local p = swimPoints[rng:NextInteger(1, #swimPoints)]
			if d == nil or swimOk(d, p) then
				return p
			end
		end
		return lakeFallback()
	end
	--- Platz am Steg-Ende (vorn oder seitlich), passend zur Körperlänge.
	local function dockSpot(d: Dino): Vector2?
		local _, stop = TycoonConfig.dockLine()
		local dir = LAKE.dockDir
		local side = Vector2.new(-dir.Y, dir.X)
		local off = LAKE.dockHead / 2 + d.length * 0.35 + 2.5
		local options = { stop - dir * off, stop + side * off, stop - side * off }
		local first = rng:NextInteger(1, #options)
		for k = 0, #options - 1 do
			local p = options[(first + k - 1) % #options + 1]
			if TycoonConfig.lakeInset(p.X, p.Y) >= swimMargin(d) * 0.6 then
				return p
			end
		end
		return nil
	end

	local folder = Instance.new("Folder")
	folder.Name = "Dinos_" .. tostring(plotIndex)
	folder.Parent = parent

	local dinos: { [string]: Dino } = {}
	local maxModels = math.huge
	local alive = true
	local rainbowAcc = 0

	local function groundAt(p: Vector2): number
		local world = base * Vector3.new(p.X, 0, p.Y)
		local hit = Workspace:Raycast(world + Vector3.new(0, 60, 0), Vector3.new(0, -120, 0), rayParams)
		if hit then
			return hit.Position.Y
		end
		return base.Position.Y + ParkConfig.groundHeight(p.X, p.Y)
	end

	local function randomPoint(): Vector2
		return walk[rng:NextInteger(1, #walk)]
	end

	local function pickTarget(d: Dino): Vector2?
		if d.swim then
			if rng:NextNumber() < W.swimDockChance then
				local p = dockSpot(d)
				if p and (p - d.pos).Magnitude > 6 and swimSegmentClear(d, d.pos, p) then
					return p
				end
			end
			for _ = 1, W.tries do
				local p = randomSwimPoint(d)
				if (p - d.pos).Magnitude >= 10 and swimSegmentClear(d, d.pos, p) then
					return p
				end
			end
			return nil
		end
		local foods = if d.meat then (if d.tall then {} else meats) elseif d.tall then leaves else plants
		local model = d.model
		if d.hover <= 0 and #foods > 0 and model and Animations and rng:NextNumber() < (if d.meat then EAT_CHANCE.meat else EAT_CHANCE.plant) then
			local root = TycoonScenery.decorFolders[plotIndex]
			local range = if d.meat then EAT_RANGE.meat else EAT_RANGE.plant
			for _ = 1, 10 do
				local f = foods[rng:NextInteger(1, #foods)]
				local fp = Vector2.new(f.x, f.z)
				local away = d.pos - fp
				local dist = away.Magnitude
				-- am Handy fehlen manche Büschel: nur Futter, das auch zu sehen ist
				if not f.busy and dist > 4 and dist < range and root and root:FindFirstChild("P" .. f.i) then
					-- Platz vor dem Futter: genau so weit weg, wie das gesenkte Maul nach vorn reicht
					local ok, reach = pcall(Animations.eatReach, model, f.height)
					local p = fp + away.Unit * (f.near + (if ok and reach then reach else d.length * 0.42))
					if (not TYC or TycoonConfig.isWalkable(tState, p.X, p.Y)) and segmentClear(d.pos, p) then
						f.busy = true
						d.food = f
						return p
					end
				end
			end
		end
		for _ = 1, W.tries do
			local p = randomPoint()
			local dist = (p - d.pos).Magnitude
			if dist >= W.hopMin and dist <= W.hopMax and segmentClear(d.pos, p) then
				return p
			end
		end
		return nil
	end

	local function play(d: Dino, name: string, opts: any?)
		if d.anim == name then
			return
		end
		d.anim = name
		local model = d.model
		if model and Animations then
			pcall(Animations.play, model, name, opts)
		end
	end

	local function releaseModel(d: Dino)
		local model = d.model
		if model then
			if Animations then
				pcall(Animations.stop, model)
			end
			model:Destroy()
			d.model = nil
		end
	end

	local function buildModel(d: Dino)
		local e = d.entry
		local rarityId = ParkConfig.getRarityId(e.d)
		local size = ParkConfig.getModelSize(e.d)
		local natural = DinoBuilder.scaleFor(e.l, rarityId, e.d, e.f)
		local scale = ParkConfig.getDisplayScale(natural, size)
		d.scale = scale
		d.length = (if size then math.max(size[1], size[3]) else 8) * scale
		local ok, result = pcall(DinoBuilder.build, e.d, {
			variant = e.v,
			scale = scale,
			level = e.l,
			rarity = rarityId,
			fossil = e.f == true,
			ownerUserId = ownerUserId,
			nameplate = true,
			detail = "low",
			animated = true,
			anchored = true,
			castShadow = settings.castShadow,
		})
		if not ok then
			d.failed = true
			warn(`[ParkController] Modell für {e.d} konnte nicht gebaut werden: {result}`)
			return
		end
		local model = result :: Model
		local plan = model:GetAttribute("BodyPlan")
		d.hover = if type(plan) == "string" and not d.swim then (hoverByPlan[plan] or 0) else 0
		d.height = model:GetExtentsSize().Y
		-- 15.12.2026 (Nutzer: Namensschilder stecken je nach Blickwinkel im Dino): Schild über der echten Oberkante
		-- und immer vorn gezeichnet, damit Hals, Rücken oder Schwanz es nicht verdecken (MaxDistance bleibt).
		local plate = model:FindFirstChild("Nameplate")
		local root = model.PrimaryPart
		if plate and plate:IsA("BillboardGui") then
			plate.AlwaysOnTop = true
			if root then
				local box, boxSize = model:GetBoundingBox()
				local top = box.Position.Y + boxSize.Y / 2 - root.Position.Y
				plate.StudsOffsetWorldSpace = Vector3.new(0, top + 1, 0)
			end
		end
		if d.swim and not swimOk(d, d.pos) then
			d.pos = randomSwimPoint(d)
			d.rayAt = d.pos
		end
		d.model = model
		d.anim = ""
		if Animations then
			pcall(Animations.attach, model, {})
		end
		if Animations then
			local okReach, _, tip = pcall(Animations.eatReach, model, 1.2)
			d.tall = okReach and tip ~= nil and tip > 5.7
		end
		play(d, "Idle")
		d.groundY = groundAt(d.pos)
		d.y = d.groundY
		if d.swim then
			d.y -= d.height * W.swimSink
		end
		local world = base * Vector3.new(d.pos.X, 0, d.pos.Y)
		model:PivotTo(CFrame.new(world.X, d.y, world.Z) * CFrame.Angles(0, d.yaw, 0))
		model.Parent = folder
	end

	local function newDino(key: string, entry: Entry): Dino
		local swim = isSwimmer(entry.d)
		local p = if swim then randomSwimPoint(nil) elseif #walk > 0 then randomPoint() else Vector2.zero
		return {
			swim = swim,
			height = 4,
			key = key,
			entry = entry,
			sig = entrySig(entry),
			model = nil,
			failed = false,
			scale = 1,
			length = 8,
			hover = 0,
			pos = p,
			y = 0,
			groundY = 0,
			yaw = rng:NextNumber(0, math.pi * 2),
			target = nil,
			speed = 0,
			wait = rng:NextNumber(0, W.idleMax),
			anim = "",
			rayAt = p,
			phase = rng:NextNumber(0, 6),
			food = nil,
			meat = isCarnivore(entry.d),
			tall = false,
			eatT = 0,
			eatDur = 1,
		}
	end

	local self: any = {}

	function self.setEntries(slots: { [string]: Entry })
		for key, d in dinos do
			local e = slots[key]
			if e == nil or entrySig(e) ~= d.sig then
				releaseModel(d)
				if d.food then
					d.food.busy = false
				end
				dinos[key] = nil
			end
		end
		for key, e in slots do
			if dinos[key] == nil then
				dinos[key] = newDino(key, e)
			end
		end
	end

	function self.wantModels(count: number)
		maxModels = count
	end

	function self.count(): number
		local n = 0
		for _ in dinos do
			n += 1
		end
		return n
	end

	local function moveDino(d: Dino, dt: number)
		local model = d.model
		if not model then
			return
		end
		if model:GetAttribute("Petrified") == true then
			return
		end
		local target = d.target
		local moved = false
		if target == nil and d.eatT > 0 then
			-- fressen: zum Futter drehen, nur Hals und Kopf senken, leicht kauen (Animation "Eat")
			local f = d.food
			d.eatT -= dt
			if f then
				local dir = Vector2.new(f.x, f.z) - d.pos
				if dir.Magnitude > 0.1 then
					d.yaw = lerpAngle(d.yaw, math.atan2(-dir.X, -dir.Y), 1 - math.exp(-6 * dt))
				end
			end
			if f and d.eatT > 0.9 then
				play(d, "Eat", { fadeIn = 0.9, fadeOut = 0.4, foodHeight = f.height })
			else
				play(d, "Idle", { fadeIn = 0.8, fadeOut = 0.8 }) -- Kopf wieder hoch, bevor er weiterläuft
			end
			if d.eatT <= 0 then
				d.eatT = 0
				if f then
					f.busy = false
				end
				d.food = nil
				d.wait = rng:NextNumber(W.idleMin, W.idleMax) * 0.5
			end
		elseif target == nil then
			d.wait -= dt
			if d.wait <= 0 then
				d.target = pickTarget(d)
				d.wait = rng:NextNumber(W.idleMin, W.idleMax)
				d.speed = math.clamp(W.speedBase + d.length * W.speedPerLength, W.speedMin, W.speedMax)
				if d.swim then
					d.speed *= W.swimSpeedFactor
				end
			end
			play(d, "Idle")
		else
			local delta = target - d.pos
			local dist = delta.Magnitude
			local stepLen = d.speed * dt
			if dist <= stepLen or dist < 0.05 then
				d.pos = target
				d.target = nil
				if d.food then
					d.eatDur = rng:NextNumber(EAT_TIME[1], EAT_TIME[2])
					d.eatT = d.eatDur
				end
			else
				local dir = delta / dist
				d.pos += dir * stepLen
				local wantYaw = math.atan2(-dir.X, -dir.Y)
				d.yaw = lerpAngle(d.yaw, wantYaw, 1 - math.exp(-W.turnSharpness * dt))
				moved = true
			end
			play(d, if moved then "Walk" else "Idle")
			if moved and Animations then
				-- 15.12.2026: Takt passend zum Gehen (Park.wander.cadence), sonst zu langsame Schritte
				pcall(Animations.setMoveSpeed, model, d.speed * (if d.swim then W.swimCadence else W.cadence))
			end
		end
		-- Boden nur nach etwas Bewegung neu messen
		if (d.pos - d.rayAt).Magnitude > 2 then
			d.rayAt = d.pos
			d.groundY = groundAt(d.pos)
		end
		local wantY = d.groundY
		if d.swim then
			wantY -= d.height * W.swimSink
		end
		d.y += (wantY - d.y) * (1 - math.exp(-10 * dt))
		local y = d.y
		local tilt = CFrame.identity
		if d.swim then
			-- Wippen im Wasser, leicht rollen und nicken
			local t = os.clock()
			y += W.swimBob * math.sin(t * 1.3 + d.phase)
			tilt = CFrame.Angles(0.03 * math.sin(t * 1.1 + d.phase * 2), 0, 0.04 * math.sin(t * 0.9 + d.phase))
		elseif d.hover > 0 then
			y += d.hover + 0.3 * math.sin(os.clock() * 2 + d.phase)
		end
		local world = base * Vector3.new(d.pos.X, 0, d.pos.Y)
		-- 19.12.2026: ausserhalb des Bildes läuft nur die Rechnung weiter, die Teile bewegen sich erst wieder im Bild
		if not ViewCull.isVisible(Vector3.new(world.X, y, world.Z), ViewCull.radiusOf(model)) then
			return
		end
		model:PivotTo(CFrame.new(world.X, y, world.Z) * CFrame.Angles(0, d.yaw, 0) * tilt)
	end

	function self.step(dt: number, focus: Vector3?, budget: { builds: number })
		if not alive then
			return
		end
		if TYC then
			tTimer -= dt
			if tTimer <= 0 then
				tTimer = 1
				if refreshArea() then
					-- Dinos, die jetzt im Wasser/Eis oder ausserhalb stehen, an einen freien Punkt setzen
					for _, d in dinos do
						if d.food then
							d.food.busy = false
							d.food = nil
							d.eatT = 0
						end
						if not d.swim and not TycoonConfig.isWalkable(tState, d.pos.X, d.pos.Y) then
							d.pos = randomPoint()
							d.target = nil
							d.rayAt = d.pos + Vector2.new(9, 9)
						end
					end
				end
			end
		end
		-- Modelle bauen/entfernen (höchstens maxModels)
		local built = 0
		for _, d in dinos do
			if d.model then
				built += 1
			end
		end
		for _, d in dinos do
			if d.model == nil and not d.failed and built < maxModels and budget.builds > 0 then
				budget.builds -= 1
				built += 1
				buildModel(d)
			elseif d.model and built > maxModels then
				releaseModel(d)
				built -= 1
			end
		end
		-- Bewegung nur in Sichtweite (weiter weg frieren sie ein)
		local near = true
		if focus then
			near = (focus - base.Position).Magnitude < ParkConfig.size + settings.dinoDistance
		end
		if near then
			for _, d in dinos do
				moveDino(d, dt)
			end
		end
		-- Regenbogen
		rainbowAcc += dt
		if rainbowAcc >= 1 / ParkConfig.render.rainbowHz then
			rainbowAcc = 0
			local shift = (os.clock() * 0.2) % 1
			for _, d in dinos do
				local model = d.model
				if model and d.entry.v == "Rainbow" and model:GetAttribute("Petrified") ~= true then
					DinoBuilder.setHueShift(model, shift)
				end
			end
		end
	end

	function self.destroy()
		alive = false
		for _, d in dinos do
			releaseModel(d)
		end
		table.clear(dinos)
		folder:Destroy()
	end

	return self :: Herd
end

return Wander
