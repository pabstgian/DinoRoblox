--!strict
--[[
	SkyWorldSkyController – Himmel der Drachenwelt (16.12.2026). Nur lokal (Client), nichts davon repliziert.

	Bauplan: Config/MapLook/SkyWorld.luau `sky`. Die Sets liegen in Workspace.Drachenwelt/<Set> (Attribut Origin),
	ihre fliegende Deko in <Set>/Himmel (gebaut von SkyWorldBuilder.SkyDecor).

	1. Beim Start hängt er alle Himmel-Ordner lokal aus: unten auf der Map sieht man keine Planeten, Wolkenmeere oder
	   Laternen, und sie kosten nichts.
	2. Alle `sky.checkInterval` Sekunden: Liegt die Kamera in `sky.zone` eines Sets (relativ zu dessen Origin)?
	   - Hinein: Himmel-Ordner einhängen, Bewegung starten (Attribut SkyAnim an Modellen: spin, orbit, bob, rise,
	     streak, shimmer; siehe SkyDecor), Licht in `transitionSeconds` weich auf das Thema: Lighting (ClockTime,
	     GeographicLatitude, Brightness, ExposureCompensation, Ambient, OutdoorAmbient, ColorShift_Top),
	     Atmosphere, Sky (Sterne, Mond, Sonne), Clouds und eigene Effekte (DrachenColor, DrachenBloom, DrachenSunRays).
	     Vorhandene Atmosphere/Sky/Clouds werden angepasst, fehlende selbst angelegt ("Drachen…").
	   - Solange drin: Ändert ein anderer Controller das Licht (z. B. AgeAtmosphereController beim Zeitalter-Wechsel),
	     geht es nach dessen Übergang wieder aufs Thema.
	   - Hinaus: Himmel aushängen, Bewegung aus, Licht zurück: auf die Werte des Zeitalters darunter
	     (Config/MapLook/Land.luau atmosphere.ages, gleiche Zuordnung wie AgeAtmosphereController), sonst auf den
	     Stand vor dem Betreten. Eigene Effekte und selbst angelegte Objekte verschwinden danach.
	Tut nichts, solange `sky.enabled` nicht true ist oder Workspace.Drachenwelt fehlt.
	STUDIO-TEST: Teleport hinauf und zurück, Zusammenspiel mit AgeAtmosphereController und MeteorEventController.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ParkThemeSky = require(script.Parent:WaitForChild("ParkThemeSkyController") :: ModuleScript) :: any

local SkyWorldSkyController = {}

type Anim = {
	kind: string,
	parts: { BasePart },
	offs: { CFrame },
	base: CFrame,
	speed: number,
	center: Vector3,
	amp: number,
	period: number,
	phase: number,
	height: number,
	move: Vector3,
	show: number,
	waves: { number },
	ltm: number,
}
type SetInfo = { id: string, folder: Instance, himmel: Instance?, details: Instance?, origin: Vector3, anims: { Anim } }
type Target = { inst: Instance, base: { [string]: any }, own: boolean }

local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad
local TAU = math.pi * 2

local LIGHT = { "ClockTime", "GeographicLatitude", "Brightness", "ExposureCompensation", "Ambient", "OutdoorAmbient", "ColorShift_Top" }
local ATMOS = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" }
local SKYBOX = { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }
local SKY = { "StarCount", "MoonAngularSize", "SunAngularSize", "CelestialBodiesShown", table.unpack(SKYBOX) }
local CLOUD = { "Cover", "Density", "Color" }
local NEUTRAL: { [string]: { [string]: any } } = {
	atmosphere = { Density = 0, Offset = 0, Color = Color3.fromRGB(199, 199, 199), Decay = Color3.fromRGB(106, 112, 125), Glare = 0, Haze = 0 },
	clouds = { Cover = 0, Density = 0, Color = Color3.new(1, 1, 1) },
	color = { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) },
	bloom = { Intensity = 0, Size = 24, Threshold = 2 },
	sunRays = { Intensity = 0, Spread = 0 },
}
--- Eigenschaften, die nicht weich gehen (direkt gesetzt).
local DIRECT: { [string]: boolean } = { StarCount = true, CelestialBodiesShown = true }
for _, name in SKYBOX do
	DIRECT[name] = true
end

local started = false
local SW: any = nil
local cfg: any = nil
local Map: any = nil
local Land: any = nil
local sets: { SetInfo } = {}
local current: SetInfo? = nil
local targets: { [string]: Target } = {}
local tweens: { Tween } = {}
local goals: { [string]: { [string]: any } }? = nil
local animConn: RBXScriptConnection? = nil
local clock0 = os.clock()
local leaveToken = 0

local function snapshot(inst: Instance, props: { string }): { [string]: any }
	local out = {}
	for _, name in props do
		out[name] = (inst :: any)[name]
	end
	return out
end

---------------------------------------------------------------------------
-- Bewegung
---------------------------------------------------------------------------

local function num(m: Instance, name: string, default: number): number
	local v = m:GetAttribute(name)
	return if type(v) == "number" then v else default
end

local function collectAnims(himmel: Instance): { Anim }
	local list: { Anim } = {}
	for _, m in himmel:GetDescendants() do
		local kind = m:GetAttribute("SkyAnim")
		if m:IsA("Model") and type(kind) == "string" then
			local pivot = m:GetAttribute("SkyPivot")
			local base: CFrame = if typeof(pivot) == "CFrame" then pivot else m:GetPivot()
			local parts: { BasePart } = {}
			local offs: { CFrame } = {}
			local waves: { number } = {}
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					table.insert(parts, p)
					table.insert(offs, base:ToObjectSpace(p.CFrame))
					local w = p:GetAttribute("SkyWave")
					table.insert(waves, if type(w) == "number" then w else #parts * 0.4)
				end
			end
			local center = m:GetAttribute("SkyCenter")
			local move = m:GetAttribute("SkyMove")
			table.insert(list, {
				kind = kind,
				parts = parts,
				offs = offs,
				base = base,
				speed = num(m, "SkySpeed", 0),
				center = if typeof(center) == "Vector3" then center else base.Position,
				amp = num(m, "SkyAmp", 0),
				period = math.max(num(m, "SkyPeriod", 10), 0.1),
				phase = num(m, "SkyPhase", 0),
				height = math.max(num(m, "SkyHeight", 100), 1),
				move = if typeof(move) == "Vector3" then move else Vector3.zero,
				show = math.clamp(num(m, "SkyShow", 0.5), 0.05, 1),
				waves = waves,
				ltm = -1,
			})
		end
	end
	return list
end

local function setLtm(a: Anim, v: number)
	if math.abs(a.ltm - v) < 0.02 then
		return
	end
	a.ltm = v
	for _, p in a.parts do
		p.LocalTransparencyModifier = v
	end
end

local movedParts: { BasePart } = {}
local movedCfs: { CFrame } = {}
local shimmerClock = 0
-- 19.12.2026: am Handy bewegen sich Inseln und Wolken mit 30 statt 60 Schritten je Sekunde (langsame Bewegung)
local DeviceMode = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("DeviceMode") :: ModuleScript) :: any
local stepAcc = 0

local function step(dt: number)
	local info = current
	if info == nil then
		return
	end
	if DeviceMode.isPhone() then
		stepAcc += dt
		if stepAcc < 1 / 31 then
			return
		end
		dt = stepAcc
		stepAcc = 0
	end
	local t = os.clock() - clock0
	table.clear(movedParts)
	table.clear(movedCfs)
	shimmerClock += dt
	local doShimmer = shimmerClock >= 1 / 15
	if doShimmer then
		shimmerClock = 0
	end
	for _, a in info.anims do
		local cf: CFrame? = nil
		local kind = a.kind
		if kind == "spin" then
			cf = a.base * ANG(0, rad(a.speed) * t, 0)
		elseif kind == "orbit" then
			local c = a.center
			cf = CF(c) * ANG(0, rad(a.speed) * t, 0) * CF(-c) * a.base
		elseif kind == "bob" then
			local y = math.sin((t + a.phase) * TAU / a.period) * a.amp
			cf = (a.base + Vector3.new(0, y, 0)) * ANG(0, rad(a.speed) * t, 0)
		elseif kind == "rise" then
			local y = (a.phase + t * a.speed) % a.height
			local f = y / a.height
			cf = a.base * CF(math.sin(t * 0.3 + a.phase) * 3, y - a.phase, 0)
			setLtm(a, 1 - math.clamp(math.min(f / 0.12, (1 - f) / 0.2), 0, 1))
		elseif kind == "streak" then
			local f = ((t + a.phase) % a.period) / a.period
			if f < a.show then
				local g = f / a.show
				cf = a.base + a.move * g
				setLtm(a, math.clamp((g - 0.75) / 0.25, 0, 1))
			else
				setLtm(a, 1)
			end
		elseif kind == "shimmer" then
			if doShimmer then
				for i, p in a.parts do
					p.LocalTransparencyModifier = 0.55 * (0.5 + 0.5 * math.sin(t * a.speed + a.waves[i]))
				end
			end
		end
		if cf then
			for i, p in a.parts do
				table.insert(movedParts, p)
				table.insert(movedCfs, cf * a.offs[i])
			end
		end
	end
	if #movedParts > 0 then
		Workspace:BulkMoveTo(movedParts, movedCfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

---------------------------------------------------------------------------
-- Licht
---------------------------------------------------------------------------

local function findOrMake(parent: Instance, className: string, name: string, neutral: { [string]: any }?): (Instance, boolean)
	local inst = parent:FindFirstChildOfClass(className)
	if inst then
		return inst, false
	end
	local x = Instance.new(className)
	x.Name = name
	for k, v in neutral or {} do
		(x :: any)[k] = v
	end
	x.Parent = parent
	return x, true
end

--- Ziel-Objekte einsammeln oder anlegen und ihren Stand vor dem Betreten merken.
local function ensureTargets()
	if next(targets) ~= nil then
		return
	end
	targets.lighting = { inst = Lighting, base = snapshot(Lighting, LIGHT), own = false }
	local a, ownA = findOrMake(Lighting, "Atmosphere", "DrachenAtmosphere", NEUTRAL.atmosphere)
	targets.atmosphere = { inst = a, base = if ownA then NEUTRAL.atmosphere else snapshot(a, ATMOS), own = ownA }
	local s, ownS = findOrMake(Lighting, "Sky", "DrachenSky", nil)
	targets.sky = { inst = s, base = snapshot(s, SKY), own = ownS }
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		local ok, c, ownC = pcall(findOrMake, terrain, "Clouds", "DrachenClouds", NEUTRAL.clouds)
		if ok and c then
			targets.clouds = { inst = c, base = if ownC then NEUTRAL.clouds else snapshot(c, CLOUD), own = ownC }
		end
	end
	for key, entry in { color = { "ColorCorrectionEffect", "DrachenColor" }, bloom = { "BloomEffect", "DrachenBloom" }, sunRays = { "SunRaysEffect", "DrachenSunRays" } } do
		local e = Instance.new(entry[1])
		e.Name = entry[2]
		for k, v in NEUTRAL[key] do
			(e :: any)[k] = v
		end
		e.Parent = Lighting
		targets[key] = { inst = e, base = NEUTRAL[key], own = true }
	end
end

--- 19.12.2026: Himmelsbilder eines Themas (sky.box = { ft, bk, lf, rt, up, dn } = Bild-IDs) als Sky-Eigenschaften.
local function skyBox(spec: any): { [string]: any }
	local out: { [string]: any } = {}
	for side, id in spec.sky.box or {} do
		out["Skybox" .. string.upper(string.sub(side, 1, 1)) .. string.sub(side, 2)] = `rbxassetid://{id}`
	end
	return out
end

local function themeGoals(spec: any): { [string]: { [string]: any } }
	local l, a = spec.lighting, spec.atmosphere
	local skyGoals = skyBox(spec)
	skyGoals.StarCount, skyGoals.MoonAngularSize, skyGoals.SunAngularSize = spec.sky.stars, spec.sky.moon, spec.sky.sun
	skyGoals.CelestialBodiesShown = spec.sky.box == nil
	return {
		lighting = {
			ClockTime = l.clockTime,
			GeographicLatitude = l.latitude,
			Brightness = l.brightness,
			ExposureCompensation = l.exposure,
			Ambient = l.ambient,
			OutdoorAmbient = l.outdoorAmbient,
			ColorShift_Top = l.colorShiftTop,
		},
		atmosphere = { Density = a.density, Offset = a.offset, Color = a.color, Decay = a.decay, Glare = a.glare, Haze = a.haze },
		sky = skyGoals,
		clouds = { Cover = spec.clouds.cover, Density = spec.clouds.density, Color = spec.clouds.color },
		color = { Brightness = spec.color.brightness, Contrast = spec.color.contrast, Saturation = spec.color.saturation, TintColor = spec.color.tint },
		bloom = { Intensity = spec.bloom.intensity, Size = spec.bloom.size, Threshold = spec.bloom.threshold },
		sunRays = { Intensity = spec.sunRays.intensity, Spread = spec.sunRays.spread },
	}
end

--- Werte des Zeitalters unter `pos` (wie AgeAtmosphereController), sonst nil.
local function landGoals(pos: Vector3): { [string]: { [string]: any } }?
	if Map == nil or Land == nil or Map.enabled ~= true then
		return nil
	end
	local at = Land.atmosphere
	if at == nil or at.enabled ~= true then
		return nil
	end
	local root = Workspace:FindFirstChild(Map.folderName)
	if root == nil then
		return nil
	end
	local ok, age = pcall(Map.ageAt, pos, root:GetAttribute("Mode") ~= "live")
	local look = if ok and age then at.ages[age] else nil
	if look == nil then
		return nil
	end
	local l, a = look.lighting, look.atmosphere
	return {
		lighting = {
			ClockTime = l.clockTime,
			GeographicLatitude = l.latitude,
			Brightness = l.brightness,
			ExposureCompensation = l.exposure,
			Ambient = l.ambient,
			OutdoorAmbient = l.outdoorAmbient,
			ColorShift_Top = l.colorShiftTop,
		},
		atmosphere = { Density = a.density, Offset = a.offset, Color = a.color, Decay = a.decay, Glare = a.glare, Haze = a.haze },
		sky = { SunAngularSize = look.sky.sunAngularSize },
		clouds = { Cover = look.clouds.cover, Density = look.clouds.density, Color = look.clouds.color },
	}
end

local function stopTweens()
	for _, tw in tweens do
		tw:Cancel()
	end
	table.clear(tweens)
end

local function tweening(): boolean
	for _, tw in tweens do
		if tw.PlaybackState == Enum.PlaybackState.Playing then
			return true
		end
	end
	return false
end

local function clockGoal(from: number, to: number): number
	local d = to - from
	if d > 12 then
		return to - 24
	elseif d < -12 then
		return to + 24
	end
	return to
end

local function play(g: { [string]: { [string]: any } }, seconds: number): Tween?
	stopTweens()
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	local last: Tween? = nil
	for key, props in g do
		local target = targets[key]
		if target and target.inst.Parent ~= nil then
			local p = {}
			for k, v in props do
				if DIRECT[k] then
					pcall(function()
						(target.inst :: any)[k] = v
					end)
				else
					p[k] = v
				end
			end
			if key == "lighting" and p.ClockTime then
				p.ClockTime = clockGoal(Lighting.ClockTime, p.ClockTime)
			end
			local ok, tw = pcall(TweenService.Create, TweenService, target.inst, info, p)
			if ok and tw then
				table.insert(tweens, tw)
				tw:Play()
				last = tw
			end
		end
	end
	return last
end

--- Hat jemand anderes das Licht verstellt? (nur ein paar Leit-Werte)
local function drifted(): boolean
	local g = goals
	if g == nil then
		return false
	end
	local l = g.lighting
	local c = Lighting.ClockTime
	if math.abs(((c - l.ClockTime + 12) % 24) - 12) > 0.05 or math.abs(Lighting.Brightness - l.Brightness) > 0.02 then
		return true
	end
	local at = targets.atmosphere
	if at and at.inst.Parent ~= nil and math.abs((at.inst :: any).Density - g.atmosphere.Density) > 0.005 then
		return true
	end
	local sky = targets.sky
	if sky and sky.inst.Parent ~= nil and g.sky.SkyboxFt and (sky.inst :: any).SkyboxFt ~= g.sky.SkyboxFt then
		return true
	end
	return false
end

---------------------------------------------------------------------------
-- Betreten und Verlassen
---------------------------------------------------------------------------

--- 19.12.2026: Berge und Festungen der Dino-Welten (MapNeu/<Alter>/Backdrop/Kulisse) nur lokal weg, solange die Kamera
--- oben in einer Drachenwelt ist: die Inseln schweben in der Luft.
local hiddenKulisse: { { folder: Instance, parent: Instance } } = {}
local function showKulisse(visible: boolean)
	if visible then
		for _, h in hiddenKulisse do
			if h.parent.Parent ~= nil then
				h.folder.Parent = h.parent
			end
		end
		table.clear(hiddenKulisse)
		return
	end
	local root = if Map then Workspace:FindFirstChild(Map.folderName) else nil
	for _, age in if root then root:GetChildren() else {} do
		local backdrop = age:FindFirstChild("Backdrop")
		local folder = backdrop and backdrop:FindFirstChild("Kulisse")
		if backdrop and folder then
			table.insert(hiddenKulisse, { folder = folder, parent = backdrop })
			folder.Parent = nil
		end
	end
end

local function enter(info: SetInfo)
	leaveToken += 1
	current = info
	showKulisse(false)
	if info.himmel then
		info.himmel.Parent = info.folder
	end
	if info.details then
		info.details.Parent = info.folder
	end
	local spec = cfg.themes[info.id]
	if spec then
		ParkThemeSky.release()
		ensureTargets()
		goals = themeGoals(spec)
		play(goals :: any, cfg.transitionSeconds)
	end
	if animConn == nil then
		animConn = RunService.RenderStepped:Connect(step)
	end
end

local function leave(info: SetInfo, camPos: Vector3)
	current = nil
	showKulisse(true)
	goals = nil
	if animConn then
		animConn:Disconnect()
		animConn = nil
	end
	if info.himmel then
		info.himmel.Parent = nil
	end
	if info.details then
		info.details.Parent = nil
	end
	if next(targets) == nil then
		return
	end
	local back: { [string]: { [string]: any } } = {}
	for key, t in targets do
		back[key] = t.base
	end
	local land = landGoals(camPos)
	if land then
		for key, props in land do
			if back[key] then
				local merged = table.clone(back[key])
				for k, v in props do
					merged[k] = v
				end
				back[key] = merged
			end
		end
	end
	local tw = play(back, cfg.transitionSeconds)
	leaveToken += 1
	local token = leaveToken
	local function cleanup()
		if token ~= leaveToken then
			return
		end
		for _, t in targets do
			if t.own then
				t.inst:Destroy()
			end
		end
		table.clear(targets)
	end
	if tw then
		tw.Completed:Once(cleanup)
	else
		cleanup()
	end
end

--- Himmelsbilder des Sets über der aktuellen Dino-Welt einmal vorladen, damit beim Betreten nichts nachlädt.
local preloaded: { [string]: boolean } = {}
local function preloadAbove(camPos: Vector3)
	for _, info in sets do
		if not preloaded[info.id] and math.abs(camPos.Z - info.origin.Z) < 1400 and math.abs(camPos.X - info.origin.X) < 1400 then
			preloaded[info.id] = true
			local spec = cfg.themes[info.id]
			task.delay(8, function()
				local probe = Instance.new("Sky") -- nicht in Lighting: lädt nur die Bilder
				for name, content in if spec then skyBox(spec) else {} do
					(probe :: any)[name] = content
				end
				pcall(function()
					game:GetService("ContentProvider"):PreloadAsync({ probe })
				end)
				probe:Destroy()
			end)
		end
	end
end

local function findSet(camPos: Vector3): SetInfo?
	local z = cfg.zone
	for _, info in sets do
		local p = camPos - info.origin
		if p.X >= z.xMin and p.X <= z.xMax and p.Y >= z.yMin and p.Y <= z.yMax and p.Z >= z.zMin and p.Z <= z.zMax then
			return info
		end
	end
	return nil
end

function SkyWorldSkyController:Init() end

function SkyWorldSkyController:Start()
	if started then
		return
	end
	started = true
	local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
	local look = Config:WaitForChild("MapLook")
	SW = require(look:WaitForChild("SkyWorld") :: ModuleScript) :: any
	cfg = SW.sky
	if cfg == nil or cfg.enabled ~= true then
		return
	end
	pcall(function()
		Map = require(Config:WaitForChild("Map") :: ModuleScript)
		Land = require(look:WaitForChild("Land") :: ModuleScript)
	end)
	local root = Workspace:WaitForChild(SW.folderName, 60)
	if root == nil then
		return
	end
	for _, s in SW.sets do
		local folder = root:WaitForChild(s.id, 30)
		local origin = folder and folder:GetAttribute("Origin")
		if folder and typeof(origin) == "Vector3" then
			local himmel = folder:FindFirstChild("Himmel")
			-- Details (SkyDetails) wie der Himmel: nur sichtbar, solange die Kamera im Set ist
			local details = folder:FindFirstChild("Details")
			if details then
				details.Parent = nil
			end
			local info: SetInfo = { id = s.id, folder = folder, himmel = himmel, details = details, origin = origin, anims = {} }
			if himmel then
				info.anims = collectAnims(himmel)
				himmel.Parent = nil
			end
			table.insert(sets, info)
		end
	end
	if #sets == 0 then
		return
	end
	task.spawn(function()
		while true do
			local cam = Workspace.CurrentCamera
			if cam then
				local pos = cam.CFrame.Position
				local found = findSet(pos)
				preloadAbove(pos)
				if found ~= current then
					local old = current
					if old then
						leave(old, pos)
					end
					if found then
						enter(found)
					end
				elseif current and not tweening() and drifted() then
					play(goals :: any, 1.2)
				end
			end
			task.wait(cfg.checkInterval)
		end
	end)
end

return SkyWorldSkyController
