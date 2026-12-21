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
	  Wetter          Partikel und Gewitter aus Client/Weather, nur während des Erkundens.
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
local GuiService = game:GetService("GuiService")
local SoundService = game:GetService("SoundService")
local Sounds = require(script.Parent:WaitForChild("SoundController") :: ModuleScript) :: any
local Weather = script.Parent.Parent:WaitForChild("Weather")
local Snow = require(Weather:WaitForChild("GlacierSnow") :: ModuleScript)
local Breeze = require(Weather:WaitForChild("BiomeParticles") :: ModuleScript)
local Lightning = require(Weather:WaitForChild("VolcanicLightning") :: ModuleScript)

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
local closeWeather: (() -> ())? = nil
local phoneWeather = false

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

-- A single client owns this visit. Leaving the age or changing detail cancels
-- the storm, including thunder that's still on its way from the horizon.
local function stopWeather()
	local close = closeWeather
	closeWeather = nil
	if close then close() end
end

local function setWeather(age: string)
	stopWeather()
	local phone = DeviceMode.isPhone()
	phoneWeather = phone
	local folder = Instance.new("Folder")
	folder.Name = "AgeWeather"
	folder:SetAttribute("Age", age)
	local field = if age == "Eiszeit" then Snow.new(folder, phone) else Breeze.new(folder, phone, age)
	local thunder: Sound? = nil
	local rumbleIn: number? = nil
	local strength = 0
	local lift: ColorCorrectionEffect? = nil
	local decay = 0
	local function strike(pos: Vector3)
		local cam = Workspace.CurrentCamera
		if not cam then return end
		local distance = (pos - cam.CFrame.Position).Magnitude
		rumbleIn = math.clamp(distance / 510, 0.42, 1.55)
		strength = math.clamp(80 / distance, 0.11, 0.25)
		-- A single low, cool bounce on the scene, separate from the age and event grades.
		if not GuiService.ReducedMotionEnabled then
			local light = Instance.new("ColorCorrectionEffect")
			light.Name = "StormBounce"
			light.Parent = Lighting
			lift = light
			decay = 1
		end
	end
	local storm = if age == "Kreide" then Lightning.new(folder, phone, strike) else nil

	local function quiet()
		rumbleIn = nil
		if thunder then
			if thunder.Parent then
				thunder:Stop()
				thunder:Destroy()
			end
			thunder = nil
		end
		if lift then
			lift:Destroy()
			lift = nil
		end
	end

	local elapsed = 0
	local conn = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 1/30 then return end
		local delta = math.min(elapsed, 0.12)
		elapsed = 0
		local cam = Workspace.CurrentCamera
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		-- Map.ageAt checks XZ only. Keep particles out of the sky islands above
		-- each lobby and out of battle, hatch, and other scripted shots.
		if not cam or not root or not root:IsA("BasePart")
			or cam.CameraType == Enum.CameraType.Scriptable or cam.CFrame.Y > 250
			or (cam.CFrame.Position - root.Position).Magnitude > 180
			or player:GetAttribute("BattleViewOpen") or cam:FindFirstChild("BattleGrade")
			or SoundService:GetAttribute("DrawSecretSilence") then
			if folder.Parent then
				folder.Parent = nil
				if storm then storm:cancel() end
				quiet()
			end
			return
		end
		if not folder.Parent then folder.Parent = Workspace end
		field:step(delta, cam, root.Position)
		if not storm then return end
		storm:step(delta, cam, root.Position)
		local light = lift
		if light then
			light.Brightness = 0.055 * decay * decay
			light.TintColor = Color3.new(1 - decay * 0.08, 1 - decay * 0.045, 1)
			decay = math.max(0, decay - delta / 0.47)
			if decay <= 0 then
				light:Destroy()
				lift = nil
			end
		end
		local remaining = rumbleIn
		if remaining then
			rumbleIn = remaining - delta
			if remaining <= delta then
				rumbleIn = nil
				thunder = Sounds.play("epicThunder", { volume = strength, pitch = 0.87 })
			end
		end
	end)
	closeWeather = function()
		conn:Disconnect()
		quiet()
		if storm then storm:destroy() end
		field:destroy()
		folder:Destroy()
	end
end

--- 21.12.2026 (Wunsch des Nutzers: im Park zu hell): der Park bekommt das Licht der Trias-Lobby, ohne Wetter.
local PARK = "Park"
local PARK_LOOK = "Trias"
local parkWorld = (require(Config:WaitForChild("Park") :: ModuleScript) :: any).world

local function inPark(pos: Vector3): boolean
	local o, p = parkWorld.origin, parkWorld.pitch
	local rows = math.ceil(parkWorld.maxPlots / parkWorld.columns)
	return pos.X > o.X - p.X / 2 and pos.X < o.X + (parkWorld.columns - 0.5) * p.X
		and pos.Z > o.Z - p.Y / 2 and pos.Z < o.Z + (rows - 0.5) * p.Y
end

local function apply(ageId: string?)
	if ageId == current then
		-- Rebuild from this long-lived controller, never from the mode picker's signal thread.
		if ageId and ageId ~= PARK and phoneWeather ~= DeviceMode.isPhone() then
			setWeather(ageId)
		end
		return
	end
	local look = if ageId then at.ages[if ageId == PARK then PARK_LOOK else ageId] else nil
	if ageId and not look then
		return
	end
	current = ageId
	if look then
		ensureTargets()
		setReplaced(true)
		play(goalsFor(look))
		if ageId == PARK then
			stopWeather()
		else
			setWeather(ageId :: string)
		end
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
		return Map.ageAt(hrp.Position, preview) or (if inPark(hrp.Position) then PARK else nil)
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
