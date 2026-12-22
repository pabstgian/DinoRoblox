--!strict
--[[
	ParkThemeSkyController – Licht und Himmel im Drachen-Park und im Unterwasser-Park (21.12.2026). Nur lokal (Client).

	Die Werte kommen aus den Welten selbst: Drachen-Park wie die Tempel-Insel (Config/MapLook/SkyWorld sky.themes.Tempel),
	Unterwasser-Park wie das Riff (Config/MapLook/SeaWorld sky.themes.Riff); kleine Abweichungen stehen unten in EXTRA.

	Zone = Bereich, in dem alle Parzellen einer Park-Art liegen (Config/ParkThemes origin). Geprüft wird nach jedem
	Kamera-Schritt, also immer vor den anderen Licht-Controllern:
	  hinein  Licht weich auf das Thema. Verstellt danach ein anderer Controller etwas (sein Übergang beim Verlassen seiner
	          Welt), geht es wieder aufs Thema.
	  hinaus  sofort der Grundstand vom Spielstart (Init). Von dort übernimmt der Controller der nächsten Welt; so merkt
	          sich keiner die Werte des Parks als seinen Grundstand.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local ParkConfig = require(Config:WaitForChild("Park") :: ModuleScript) :: any
local ParkThemes = require(Config:WaitForChild("ParkThemes") :: ModuleScript) :: any

local ParkThemeSkyController = {}

type Props = { [string]: any }

local rgb = Color3.fromRGB
local SECONDS = 1.6 -- Dauer des Übergangs
local REACH = 720 -- so weit um die äussersten Parzellen gehört noch zur Zone

--- Abweichungen von den Werten der Welt. water = Farbe der Seen (gilt nur für diesen Client, solange er im Park ist).
local EXTRA: { [string]: { [string]: Props } } = {
	dragon = {
		water = { WaterColor = rgb(48, 142, 178), WaterTransparency = 0.45, WaterReflectance = 0.2 },
	},
	ocean = {
		water = { WaterColor = rgb(18, 96, 150), WaterTransparency = 0.25, WaterReflectance = 0.1 },
	},
}

local PROPS: { [string]: { string } } = {
	lighting = { "ClockTime", "GeographicLatitude", "Brightness", "ExposureCompensation", "Ambient", "OutdoorAmbient", "ColorShift_Top" },
	atmosphere = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" },
	sky = { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp", "CelestialBodiesShown" },
	water = { "WaterColor", "WaterTransparency", "WaterReflectance" },
}
local NEUTRAL: { [string]: Props } = {
	atmosphere = { Density = 0, Offset = 0, Color = rgb(199, 199, 199), Decay = rgb(106, 112, 125), Glare = 0, Haze = 0 },
	color = { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) },
	bloom = { Intensity = 0, Size = 24, Threshold = 2 },
}
--- Nicht weich, sondern sofort.
local DIRECT: { [string]: boolean } = {}
for _, name in PROPS.sky do
	DIRECT[name] = true
end

local base: { [string]: Props } = {}
local own: { [string]: Instance } = {} -- eigene Effekte, nur im Park vorhanden
local current: string? = nil
local goals: { [string]: Props }? = nil
local tweens: { Tween } = {}
local started = false

local function snapshot(inst: Instance, props: { string }): Props
	local out: Props = {}
	for _, name in props do
		out[name] = (inst :: any)[name]
	end
	return out
end

--- Aktuelles Ziel-Objekt (andere Controller legen Atmosphere und Sky an und räumen sie wieder weg).
local function targetOf(key: string): Instance?
	if key == "lighting" then
		return Lighting
	elseif key == "water" then
		return Workspace.Terrain
	elseif key == "atmosphere" then
		return Lighting:FindFirstChildOfClass("Atmosphere")
	elseif key == "sky" then
		return Lighting:FindFirstChildOfClass("Sky")
	end
	return own[key]
end

--- Zielwerte eines Themas (nil = Vorlage fehlt).
function ParkThemeSkyController.goalsFor(id: string): { [string]: Props }?
	local ok, spec = pcall(function(): any
		local look = Config:WaitForChild("MapLook")
		if id == "dragon" then
			return (require(look:WaitForChild("SkyWorld") :: ModuleScript) :: any).sky.themes.Tempel
		end
		return (require(look:WaitForChild("SeaWorld") :: ModuleScript) :: any).sky.themes.Riff
	end)
	if not ok or spec == nil then
		return nil
	end
	local l, a = spec.lighting, spec.atmosphere
	local out: { [string]: Props } = {
		lighting = {
			ClockTime = l.clockTime, GeographicLatitude = l.latitude, Brightness = l.brightness, ExposureCompensation = l.exposure,
			Ambient = l.ambient, OutdoorAmbient = l.outdoorAmbient, ColorShift_Top = l.colorShiftTop,
		},
		atmosphere = { Density = a.density, Offset = a.offset, Color = a.color, Decay = a.decay, Glare = a.glare, Haze = a.haze },
		color = { Brightness = spec.color.brightness, Contrast = spec.color.contrast, Saturation = spec.color.saturation, TintColor = spec.color.tint },
		bloom = { Intensity = spec.bloom.intensity, Size = spec.bloom.size, Threshold = spec.bloom.threshold },
	}
	local box = spec.sky and spec.sky.box
	if box then
		local sky: Props = { CelestialBodiesShown = false }
		for side, asset in box do
			sky["Skybox" .. string.upper(string.sub(side, 1, 1)) .. string.sub(side, 2)] = `rbxassetid://{asset}`
		end
		out.sky = sky
	end
	for key, props in EXTRA[id] or {} do
		local merged = out[key] or {}
		for k, v in props do
			merged[k] = v
		end
		out[key] = merged
	end
	return out
end

local function stopTweens()
	for _, tw in tweens do
		tw:Cancel()
	end
	table.clear(tweens)
end

local function setDirect(inst: Instance, props: Props)
	for k, v in props do
		pcall(function()
			(inst :: any)[k] = v
		end)
	end
end

local function play(g: { [string]: Props }, seconds: number)
	stopTweens()
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	for key, props in g do
		local inst = targetOf(key)
		if inst then
			local soft: Props = {}
			for k, v in props do
				if DIRECT[k] then
					setDirect(inst, { [k] = v })
				else
					soft[k] = v
				end
			end
			if key == "lighting" then
				local d = soft.ClockTime - Lighting.ClockTime
				if math.abs(d) > 12 then
					soft.ClockTime -= math.sign(d) * 24
				end
			end
			if next(soft) ~= nil then
				local tw = TweenService:Create(inst, info, soft)
				table.insert(tweens, tw)
				tw:Play()
			end
		end
	end
end

local function tweening(): boolean
	local playing = false
	for _, tw in tweens do
		local s = tw.PlaybackState
		if s == Enum.PlaybackState.Cancelled then
			return false -- ein anderer Controller hat übernommen
		elseif s == Enum.PlaybackState.Playing or s == Enum.PlaybackState.Begin then
			playing = true
		end
	end
	return playing
end

local function drifted(g: { [string]: Props }): boolean
	if math.abs(((Lighting.ClockTime - g.lighting.ClockTime + 12) % 24) - 12) > 0.05 or math.abs(Lighting.Brightness - g.lighting.Brightness) > 0.02 then
		return true
	end
	local atmosphere = targetOf("atmosphere") :: any
	if atmosphere == nil or math.abs(atmosphere.Density - g.atmosphere.Density) > 0.005 then
		return true
	end
	local sky = targetOf("sky") :: any
	if g.sky and sky and sky.SkyboxFt ~= g.sky.SkyboxFt then
		return true
	end
	return math.abs(Workspace.Terrain.WaterTransparency - g.water.WaterTransparency) > 0.02
end

local function ensureOwn()
	for key, className in { color = "ColorCorrectionEffect", bloom = "BloomEffect" } do
		if own[key] == nil then
			local e = Instance.new(className)
			e.Name = "ParkThema" .. className
			setDirect(e, NEUTRAL[key])
			e.Parent = Lighting
			own[key] = e
		end
	end
	if Lighting:FindFirstChildOfClass("Atmosphere") == nil then
		local e = Instance.new("Atmosphere")
		e.Name = "ParkThemaAtmosphere"
		setDirect(e, NEUTRAL.atmosphere)
		e.Parent = Lighting
		own.atmosphere = e
	end
end

local function enter(id: string)
	current = id
	goals = ParkThemeSkyController.goalsFor(id)
	if goals then
		ensureOwn()
		play(goals :: any, SECONDS)
	end
end

local function leave()
	current = nil
	goals = nil
	stopTweens()
	for _, e in own do
		e:Destroy()
	end
	table.clear(own)
	for key, props in base do
		local inst = targetOf(key)
		if inst then
			setDirect(inst, props)
		end
	end
end

--- Park-Art, in deren Bereich `pos` liegt (nil = keine).
function ParkThemeSkyController.zoneAt(pos: Vector3): string?
	local w = ParkConfig.world
	for _, id in ParkThemes.order do
		local o = ParkThemes.themes[id].origin
		if id ~= "dino" and o then
			local rows = math.ceil(ParkThemes.perTheme / w.columns)
			local p = pos - o
			if p.X > -REACH and p.X < (w.columns - 1) * w.pitch.X + REACH and p.Z > -REACH and p.Z < (rows - 1) * w.pitch.Y + REACH and p.Y > -400 and p.Y < 900 then
				return id
			end
		end
	end
	return nil
end

--- 22.12.2026: Himmel des Parks sofort abgeben, wenn die Kamera nicht mehr dort ist. Der Controller der nächsten Welt ruft
--- das auf, bevor er das Licht übernimmt; sonst überschreibt das spätere Verlassen dessen Himmel.
function ParkThemeSkyController.release()
	local camera = Workspace.CurrentCamera
	if current and camera and ParkThemeSkyController.zoneAt(camera.CFrame.Position) ~= current then
		leave()
	end
end

function ParkThemeSkyController:Init()
	-- Grundstand, bevor irgendein Controller (Start) das Licht anfasst
	base.lighting = snapshot(Lighting, PROPS.lighting)
	base.water = snapshot(Workspace.Terrain, PROPS.water)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	base.atmosphere = if atmosphere then snapshot(atmosphere, PROPS.atmosphere) else NEUTRAL.atmosphere
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		base.sky = snapshot(sky, PROPS.sky)
	else
		local plain = Instance.new("Sky")
		base.sky = snapshot(plain, PROPS.sky)
		plain:Destroy()
	end
end

function ParkThemeSkyController:Start()
	if started then
		return
	end
	started = true
	if next(base) == nil then
		self:Init()
	end
	local nextCheck = 0
	RunService:BindToRenderStep("ParkThemeSky", Enum.RenderPriority.Last.Value, function()
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		local found = ParkThemeSkyController.zoneAt(camera.CFrame.Position)
		if found ~= current then
			if current then
				leave()
			end
			if found then
				enter(found)
			end
			nextCheck = os.clock() + 0.3
		elseif goals and os.clock() >= nextCheck then
			nextCheck = os.clock() + 0.3
			if not tweening() and drifted(goals :: any) then
				ensureOwn()
				play(goals :: any, 1.2)
			end
		end
	end)
end

return ParkThemeSkyController
