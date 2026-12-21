--!strict
--[[
	AgeAtmosphereController – Licht und Stimmung je Zeitalter (Neubau Phase 2, Stufe B, LAND, 08.12.2026). Nur lokal
	(Client), nichts davon repliziert.

	Stellt das Zeitalter fest, in dem der Spieler steht (Map.ageAt der Figur-Position, ohne Figur das
	Spieler-Attribut "Age"), alle Land.atmosphere.checkInterval Sekunden. Wechselt es, gehen alle Werte in
	transitionSeconds weich (TweenService) auf die Werte aus Config/MapLook/Land.luau atmosphere.ages[<Zeitalter>]:
	  Lighting        ClockTime, GeographicLatitude, Brightness, ExposureCompensation, Ambient, OutdoorAmbient,
	                  ColorShift_Top
	  Atmosphere      Density, Offset, Color, Decay, Glare, Haze (vorhandene wird angepasst, sonst eigene "AgeAtmosphere")
	  Sky             SunAngularSize (vorhandener Sky, sonst eigener "AgeSky" mit Standard-Himmel)
	  Clouds          Cover, Density, Color (Workspace.Terrain, vorhandene oder eigene "AgeClouds")
	  Effekte         eigene Bloom, ColorCorrection, SunRays ("AgeBloom", "AgeColor", "AgeSunRays")
	  Wasser          Terrain.WaterColor, WaterTransparency, WaterReflectance (gilt sonst für die ganze Welt)
	  Wetter          (Map-Polish 09.12.2026) Teilchen je Zeitalter: Trias Staub, Jura Pollen, Kreide Asche und Glut,
	                  Eiszeit Schnee. Ein unsichtbarer Kasten "AgeWeather" (Land.atmosphere.weather.box) unter der
	                  Kamera folgt ihr (RenderStepped, nur solange Wetter läuft); seine ParticleEmitter kommen aus
	                  atmosphere.ages[<Zeitalter>].weather. Ohne weather (oder ausserhalb der Zeitalter) ist er weg.
	Effekte aus replaceEffects (alte Lobby: LobbyBloom, LobbyColor) sind im Zeitalter lokal aus.
	Ausserhalb aller Zeitalter (Park, alte Lobby in der Vorschau) gehen alle Werte auf den Stand vorher zurück
	(eigene Effekte neutral).
	Tut nichts, solange Config/Map.luau `enabled` false ist oder Land.atmosphere.enabled false ist. Ohne
	Workspace.<Map.folderName> (Map-Modelle) wartet er und lässt alles, wie es ist.
	STUDIO-TEST: Clouds lokal anlegen/ändern, Übergang beim Teleport zwischen Zeitaltern, Zusammenspiel mit dem
	Farbfilter von DrawUIController/RarityShow (eigene Instanz, sollte unabhängig bleiben).
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Map = require(Config:WaitForChild("Map") :: ModuleScript) :: any
local Land = require(Config:WaitForChild("MapLook"):WaitForChild("Land") :: ModuleScript) :: any

local DeviceMode = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("DeviceMode") :: ModuleScript) :: any
-- 20.12.2026: Handy-Modus: so viel vom Wetter (Schnee, Asche, Pollen)
local PHONE_WEATHER = 0.35

local AgeAtmosphereController = {}

type Props = { [string]: any }
-- Ziel-Objekt mit Grundwerten (Stand vor dem ersten Zeitalter) und eigenem Flag (selbst angelegt).
type Target = { inst: Instance, base: Props, own: boolean }

local started = false
local player = Players.LocalPlayer
local at: any = nil
local targets: { [string]: Target } = {}
local replaced: { [Instance]: boolean } = {}
local tweens: { Tween } = {}
local current: string? = nil
-- Wetter: Kasten unter der Kamera, seine Emitter und die Verbindung zum Nachführen.
local weatherBox: Part? = nil
local weatherConn: RBXScriptConnection? = nil

local LIGHTING_PROPS = { "ClockTime", "GeographicLatitude", "Brightness", "ExposureCompensation", "Ambient", "OutdoorAmbient", "ColorShift_Top" }
local ATMOS_PROPS = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" }
local CLOUD_PROPS = { "Cover", "Density", "Color" }
local WATER_PROPS = { "WaterColor", "WaterTransparency", "WaterReflectance" }

-- Neutrale Werte für selbst angelegte Objekte (ausserhalb der Zeitalter wirkungslos).
local NEUTRAL: { [string]: Props } = {
	atmosphere = { Density = 0, Offset = 0, Color = Color3.fromRGB(199, 199, 199), Decay = Color3.fromRGB(106, 112, 125), Glare = 0, Haze = 0 },
	clouds = { Cover = 0, Density = 0, Color = Color3.new(1, 1, 1) },
	bloom = { Intensity = 0, Size = 24, Threshold = 2 },
	color = { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) },
	sunRays = { Intensity = 0, Spread = 0 },
}

local function snapshot(inst: Instance, props: { string }): Props
	local out: Props = {}
	for _, name in props do
		out[name] = (inst :: any)[name]
	end
	return out
end

--- Ziel-Objekte einsammeln oder anlegen (einmal, beim ersten Zeitalter).
local function ensureTargets()
	if next(targets) ~= nil then
		return
	end
	local names = at.names
	targets.lighting = { inst = Lighting, base = snapshot(Lighting, LIGHTING_PROPS), own = false }

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		targets.atmosphere = { inst = atmosphere, base = snapshot(atmosphere, ATMOS_PROPS), own = false }
	else
		local a = Instance.new("Atmosphere")
		a.Name = names.atmosphere
		for k, v in NEUTRAL.atmosphere do
			(a :: any)[k] = v
		end
		a.Parent = Lighting
		targets.atmosphere = { inst = a, base = NEUTRAL.atmosphere, own = true }
	end

	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		targets.sky = { inst = sky, base = { SunAngularSize = sky.SunAngularSize }, own = false }
	else
		local s = Instance.new("Sky")
		s.Name = names.sky
		s.Parent = Lighting
		targets.sky = { inst = s, base = { SunAngularSize = s.SunAngularSize }, own = true }
	end

	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		targets.water = { inst = terrain, base = snapshot(terrain, WATER_PROPS), own = false }
		local clouds = terrain:FindFirstChildOfClass("Clouds")
		if clouds then
			targets.clouds = { inst = clouds, base = snapshot(clouds, CLOUD_PROPS), own = false }
		else
			local ok, c = pcall(function()
				local cl = Instance.new("Clouds")
				cl.Name = names.clouds
				for k, v in NEUTRAL.clouds do
					(cl :: any)[k] = v
				end
				cl.Parent = terrain
				return cl
			end)
			if ok and c then
				targets.clouds = { inst = c, base = NEUTRAL.clouds, own = true }
			end
		end
	end

	for key, className in { bloom = "BloomEffect", color = "ColorCorrectionEffect", sunRays = "SunRaysEffect" } do
		local e = Instance.new(className)
		e.Name = names[key]
		for k, v in NEUTRAL[key] do
			(e :: any)[k] = v
		end
		e.Parent = Lighting
		targets[key] = { inst = e, base = NEUTRAL[key], own = true }
	end
end

--- Zielwerte eines Zeitalters je Ziel-Objekt.
local function goalsFor(look: any): { [string]: Props }
	local l = look.lighting
	local a = look.atmosphere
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
		bloom = { Intensity = look.bloom.intensity, Size = look.bloom.size, Threshold = look.bloom.threshold },
		color = {
			Brightness = look.color.brightness,
			Contrast = look.color.contrast,
			Saturation = look.color.saturation,
			TintColor = look.color.tint,
		},
		sunRays = { Intensity = look.sunRays.intensity, Spread = look.sunRays.spread },
		water = { WaterColor = look.water.color, WaterTransparency = look.water.transparency, WaterReflectance = look.water.reflectance },
	}
end

local function stopTweens()
	for _, t in tweens do
		t:Cancel()
	end
	table.clear(tweens)
end

--- ClockTime nicht über Mitternacht drehen: Ziel auf den kürzeren Weg legen.
local function clockGoal(from: number, to: number): number
	local d = to - from
	if d > 12 then
		return to - 24
	elseif d < -12 then
		return to + 24
	end
	return to
end

local function play(goals: { [string]: Props })
	stopTweens()
	local info = TweenInfo.new(at.transitionSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	for key, props in goals do
		local target = targets[key]
		if target and target.inst.Parent ~= nil then
			local p = table.clone(props)
			if key == "lighting" and p.ClockTime then
				p.ClockTime = clockGoal(Lighting.ClockTime, p.ClockTime)
			end
			local ok, tween = pcall(TweenService.Create, TweenService, target.inst, info, p)
			if ok and tween then
				table.insert(tweens, tween)
				tween:Play()
			end
		end
	end
end

local function setReplaced(inAge: boolean)
	for _, name in at.replaceEffects or {} do
		local e = Lighting:FindFirstChild(name)
		if e and e:IsA("PostEffect") then
			if inAge then
				if replaced[e] == nil then
					replaced[e] = e.Enabled
				end
				e.Enabled = false
			elseif replaced[e] ~= nil then
				e.Enabled = replaced[e]
				replaced[e] = nil
			end
		end
	end
end

--- Wetter-Kasten und Nachführen beenden (Teilchen in der Luft laufen nicht weiter, der Kasten verschwindet).
local function stopWeather()
	if weatherConn then
		weatherConn:Disconnect()
		weatherConn = nil
	end
	if weatherBox then
		weatherBox:Destroy()
		weatherBox = nil
	end
end

local function range(v: any, fallback: number): NumberRange
	if type(v) == "table" then
		return NumberRange.new(v[1] or fallback, v[2] or v[1] or fallback)
	end
	return NumberRange.new(fallback)
end

local function emitter(spec: any): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "AgeWeatherEmitter"
	e.Color = ColorSequence.new(spec.color or Color3.new(1, 1, 1))
	e.Rate = (spec.rate or 10) * (if DeviceMode.isPhone() then PHONE_WEATHER else 1)
	e.Lifetime = range(spec.lifetime, 6)
	e.Speed = range(spec.speed, 2)
	local s = spec.size or { 0.5, 1 }
	local mid = (s[1] + (s[2] or s[1])) / 2
	local env = math.abs((s[2] or s[1]) - s[1]) / 2
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, mid, env), NumberSequenceKeypoint.new(1, mid, env) })
	local tr = math.clamp(spec.transparency or 0, 0, 1)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.12, tr),
		NumberSequenceKeypoint.new(0.85, tr),
		NumberSequenceKeypoint.new(1, 1),
	})
	local le = math.clamp(spec.lightEmission or 0, 0, 1)
	e.LightEmission = le
	e.LightInfluence = 1 - le
	local w = spec.wind or { 0, -1, 0 }
	e.Acceleration = Vector3.new(w[1] or 0, w[2] or 0, w[3] or 0)
	local sp = spec.spread or 30
	e.SpreadAngle = Vector2.new(sp, sp)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Drag = 0.2
	return e
end

--- Wetter des Zeitalters starten (oder beenden, wenn `list` fehlt). STUDIO-TEST: Dichte und Sicht auf Handys.
local function setWeather(list: any)
	stopWeather()
	local wc = at.weather
	if type(list) ~= "table" or #list == 0 or wc == nil then
		return
	end
	local box = Instance.new("Part")
	box.Name = "AgeWeather"
	box.Anchored = true
	box.CanCollide = false
	box.CanQuery = false
	box.CanTouch = false
	box.CastShadow = false
	box.Transparency = 1
	box.Size = Vector3.new(wc.box[1], wc.box[2], wc.box[3])
	for _, spec in list do
		emitter(spec).Parent = box
	end
	local height = wc.height or 30
	local function follow()
		local cam = Workspace.CurrentCamera
		if cam and box.Parent ~= cam then
			box.Parent = cam
		end
		if cam then
			box.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, height, 0))
		end
	end
	follow()
	weatherBox = box
	weatherConn = RunService.RenderStepped:Connect(follow)
end

local function apply(ageId: string?)
	if ageId == current then
		return
	end
	local look = if ageId then at.ages[ageId] else nil
	if ageId and not look then
		return
	end
	current = ageId
	if look then
		ensureTargets()
		setReplaced(true)
		play(goalsFor(look))
		setWeather(look.weather)
	else
		stopWeather()
	end
	if look == nil and next(targets) ~= nil then
		setReplaced(false)
		local goals: { [string]: Props } = {}
		for key, t in targets do
			goals[key] = t.base
		end
		play(goals)
	end
end

local function findAge(root: Instance): string?
	local preview = root:GetAttribute("Mode") ~= "live"
	local character = player.Character
	local hrp = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if hrp and hrp:IsA("BasePart") then
		return Map.ageAt(hrp.Position, preview)
	end
	if not preview then
		local attr = player:GetAttribute("Age")
		if type(attr) == "string" then
			return attr
		end
	end
	return nil
end

function AgeAtmosphereController:Init() end

function AgeAtmosphereController:Start()
	if started then
		return
	end
	started = true
	if Map.enabled ~= true then
		return
	end
	at = Land.atmosphere
	if not at or at.enabled ~= true then
		return
	end
	DeviceMode.onChanged(function()
		local look = if current then at.ages[current] else nil
		if look then
			setWeather(look.weather)
		end
	end)
	task.spawn(function()
		while true do
			local root = Workspace:FindFirstChild(Map.folderName)
			if root then
				local ok, age = pcall(findAge, root)
				if ok then
					apply(age)
				end
			elseif current ~= nil then
				apply(nil)
			end
			task.wait(at.checkInterval)
		end
	end)
end

return AgeAtmosphereController
