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
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local ParkConfig = require(ConfigFolder:WaitForChild("Park") :: ModuleScript)
local TycoonConfig = require(ConfigFolder:WaitForChild("ParkTycoon") :: ModuleScript) -- Park zum Ausbauen (14.12.2026)
local DinoBuilder = require(Shared:WaitForChild("Modules"):WaitForChild("DinoBuilder") :: ModuleScript)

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
	local function refreshArea(): boolean
		if not TYC then
			return false
		end
		local s = TycoonConfig.fromAttributes(plotModel())
		local k = `{s.area}/{s.water}/{s.ice}`
		if k == tKey then
			return false
		end
		tKey = k
		tState = s
		local points = TycoonConfig.walkPoints(s)
		walk = if #points > 0 then points else { Vector2.new(0, TycoonConfig.front - 30) }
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
		for _ = 1, W.tries do
			local p = randomPoint()
			local dist = (p - d.pos).Magnitude
			if dist >= W.hopMin and dist <= W.hopMax and segmentClear(d.pos, p) then
				return p
			end
		end
		return nil
	end

	local function play(d: Dino, name: string)
		if d.anim == name then
			return
		end
		d.anim = name
		local model = d.model
		if model and Animations then
			pcall(Animations.play, model, name)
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
		d.hover = if type(plan) == "string" then (hoverByPlan[plan] or 0) else 0
		d.model = model
		d.anim = ""
		if Animations then
			pcall(Animations.attach, model, {})
		end
		play(d, "Idle")
		d.groundY = groundAt(d.pos)
		d.y = d.groundY
		local world = base * Vector3.new(d.pos.X, 0, d.pos.Y)
		model:PivotTo(CFrame.new(world.X, d.y, world.Z) * CFrame.Angles(0, d.yaw, 0))
		model.Parent = folder
	end

	local function newDino(key: string, entry: Entry): Dino
		local p = if #walk > 0 then randomPoint() else Vector2.zero
		return {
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
		}
	end

	local self: any = {}

	function self.setEntries(slots: { [string]: Entry })
		for key, d in dinos do
			local e = slots[key]
			if e == nil or entrySig(e) ~= d.sig then
				releaseModel(d)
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
		if target == nil then
			d.wait -= dt
			if d.wait <= 0 then
				d.target = pickTarget(d)
				d.wait = rng:NextNumber(W.idleMin, W.idleMax)
				d.speed = math.clamp(W.speedBase + d.length * W.speedPerLength, W.speedMin, W.speedMax)
			end
			play(d, "Idle")
		else
			local delta = target - d.pos
			local dist = delta.Magnitude
			local stepLen = d.speed * dt
			if dist <= stepLen or dist < 0.05 then
				d.pos = target
				d.target = nil
			else
				local dir = delta / dist
				d.pos += dir * stepLen
				local wantYaw = math.atan2(-dir.X, -dir.Y)
				d.yaw = lerpAngle(d.yaw, wantYaw, 1 - math.exp(-W.turnSharpness * dt))
				moved = true
			end
			play(d, if moved then "Walk" else "Idle")
			if moved and Animations then
				pcall(Animations.setMoveSpeed, model, d.speed)
			end
		end
		-- Boden nur nach etwas Bewegung neu messen
		if (d.pos - d.rayAt).Magnitude > 2 then
			d.rayAt = d.pos
			d.groundY = groundAt(d.pos)
		end
		d.y += (d.groundY - d.y) * (1 - math.exp(-10 * dt))
		local y = d.y
		if d.hover > 0 then
			y += d.hover + 0.3 * math.sin(os.clock() * 2 + d.phase)
		end
		local world = base * Vector3.new(d.pos.X, 0, d.pos.Y)
		model:PivotTo(CFrame.new(world.X, y, world.Z) * CFrame.Angles(0, d.yaw, 0))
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
						if not TycoonConfig.isWalkable(tState, d.pos.X, d.pos.Y) then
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
