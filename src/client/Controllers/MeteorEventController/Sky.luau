--!nonstrict
--[[
	MeteorEventController/Sky – Himmel wird beim Meteoritenschauer DUNKEL (Umbau 15.12.2026; danach Wunsch des Nutzers:
	"nicht ganz schwarz, nur dünkler"): gewittrige Dämmerung mit dunklem rot-grauem Dunst. Nur lokal.

	    Sky.start({ startsAt, impactAt, rainEndsAt, endsAt })   Server-Zeit: ab startsAt in Config sky.darkenSeconds schwarz,
	                                                             bleibt so bis rainEndsAt, dann in sky.fadeOutSeconds zurück
	    Sky.punch()                                              kurzer oranger Lichtschein bei einem nahen Einschlag

	Dunkel durch: Uhrzeit Richtung Abend (Lighting.ClockTime, Ziel DUSK_CLOCK), Sonne/Mond/Sterne aus (Sky), Atmosphäre und
	Wolken dunkel rot-grau, etwas weniger Licht. Kein zusätzlicher Bloom (machte alles grell). Der Boden bleibt mit etwas Umgebungslicht sichtbar (Meteore, Krater und Beute leuchten selbst). Alle
	Ausgangswerte werden gemerkt und am Ende wiederhergestellt. Eigener ColorCorrectionEffect "MeteorSkyCC".
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Cfg = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("MeteorEvent"))

local Sky = {}

local active = nil
local base = nil
local connection = nil
local cc = nil

-- 15.12.2026: nochmals etwas dunkler (Wunsch des Nutzers), aber nicht schwarz
local AMBIENT = Color3.fromRGB(84, 72, 70)
local OUTDOOR = Color3.fromRGB(102, 86, 82)
local BLACK_ATM = Color3.fromRGB(52, 36, 33)
local DECAY = Color3.fromRGB(92, 46, 34)
local CLOUDS = Color3.fromRGB(62, 48, 45)
--- Ziel-Uhrzeit während des Schauers (tiefe Sonne, Dämmerung; nicht Mitternacht)
local DUSK_CLOCK = 17.7
local TINT = Color3.fromRGB(255, 236, 226)
local PUNCH = Color3.fromRGB(255, 170, 110)

local function capture()
	base = {
		ClockTime = Lighting.ClockTime,
		Brightness = Lighting.Brightness,
		Exposure = Lighting.ExposureCompensation,
		Ambient = Lighting.Ambient,
		Outdoor = Lighting.OutdoorAmbient,
		Shift = Lighting.ColorShift_Top,
		FogEnd = Lighting.FogEnd,
		FogColor = Lighting.FogColor,
	}
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		base.atm = {
			instance = atmosphere,
			Color = atmosphere.Color,
			Decay = atmosphere.Decay,
			Density = atmosphere.Density,
			Haze = atmosphere.Haze,
			Glare = atmosphere.Glare,
		}
	end
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		base.sky = { instance = sky, Celestial = sky.CelestialBodiesShown, Stars = sky.StarCount }
	end
	local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		base.clouds = { instance = clouds, Color = clouds.Color }
	end
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		base.bloom = { instance = bloom, Intensity = bloom.Intensity }
	end
	cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "MeteorSkyCC"
	cc.Parent = Lighting
end

local function restore()
	if base then
		Lighting.ClockTime = base.ClockTime
		Lighting.Brightness = base.Brightness
		Lighting.ExposureCompensation = base.Exposure
		Lighting.Ambient = base.Ambient
		Lighting.OutdoorAmbient = base.Outdoor
		Lighting.ColorShift_Top = base.Shift
		Lighting.FogEnd = base.FogEnd
		Lighting.FogColor = base.FogColor
		local a = base.atm
		if a and a.instance.Parent then
			a.instance.Color, a.instance.Decay, a.instance.Density = a.Color, a.Decay, a.Density
			a.instance.Haze, a.instance.Glare = a.Haze, a.Glare
		end
		local s = base.sky
		if s and s.instance.Parent then
			s.instance.CelestialBodiesShown = s.Celestial
			s.instance.StarCount = s.Stars
		end
		local c = base.clouds
		if c and c.instance.Parent then
			c.instance.Color = c.Color
		end
		local b = base.bloom
		if b and b.instance.Parent then
			b.instance.Intensity = b.Intensity
		end
	end
	if cc then
		cc:Destroy()
		cc = nil
	end
	base = nil
end

local function rainEnd(a)
	return a.rainEndsAt or (a.impactAt + 60)
end

--- Wie schwarz ist es jetzt (0..1)?
local function levelAt(now)
	local a = active
	if now < a.startsAt then
		return 0
	end
	local darken = math.clamp((now - a.startsAt) / math.max(Cfg.sky.darkenSeconds or 1, 0.05), 0, 1)
	darken = 1 - (1 - darken) ^ 2
	local level = darken
	local stop = rainEnd(a)
	if now > stop then
		level = math.min(level, math.max(0, 1 - (now - stop) / math.max(Cfg.sky.fadeOutSeconds or 10, 1)))
	end
	return level * (Cfg.sky.peak or 1)
end

local function lerp(a, b, t)
	return a + (b - a) * t
end

local function apply(level, punch)
	-- Richtung Abend (nur tagsüber; nachts bleibt die Uhrzeit)
	local clockTarget = if base.ClockTime > 6 and base.ClockTime < DUSK_CLOCK then DUSK_CLOCK else base.ClockTime
	Lighting.ClockTime = lerp(base.ClockTime, clockTarget, level)
	Lighting.Brightness = lerp(base.Brightness, base.Brightness * 0.45, level)
	Lighting.ExposureCompensation = base.Exposure - 0.2 * level
	Lighting.Ambient = base.Ambient:Lerp(AMBIENT, level)
	Lighting.OutdoorAmbient = base.Outdoor:Lerp(OUTDOOR, level)
	Lighting.ColorShift_Top = base.Shift:Lerp(Color3.new(0, 0, 0), level)
	Lighting.FogColor = base.FogColor:Lerp(BLACK_ATM, level)
	Lighting.FogEnd = lerp(base.FogEnd, math.min(base.FogEnd, 1400), level)
	local a = base.atm
	if a and a.instance.Parent then
		a.instance.Color = a.Color:Lerp(BLACK_ATM, level)
		a.instance.Decay = a.Decay:Lerp(DECAY, level)
		a.instance.Density = lerp(a.Density, math.max(a.Density, 0.4), level)
		a.instance.Haze = lerp(a.Haze, 1.6, level)
		a.instance.Glare = lerp(a.Glare, 0, level)
	end
	local s = base.sky
	if s and s.instance.Parent then
		local dark = level > 0.3
		s.instance.CelestialBodiesShown = if dark then false else s.Celestial
		s.instance.StarCount = if dark then 0 else s.Stars
	end
	local c = base.clouds
	if c and c.instance.Parent then
		c.instance.Color = c.Color:Lerp(CLOUDS, level)
	end
	local b = base.bloom
	if b and b.instance.Parent then
		b.instance.Intensity = b.Intensity
	end
	cc.TintColor = Color3.new(1, 1, 1):Lerp(TINT, level):Lerp(PUNCH, punch * 0.6)
	cc.Brightness = -0.02 * level + 0.06 * punch
	cc.Contrast = 0.06 * level
	cc.Saturation = -0.1 * level
end

local function stop()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	restore()
	active = nil
end

function Sky.start(info)
	if type(info) ~= "table" or type(info.startsAt) ~= "number" or type(info.impactAt) ~= "number" then
		return
	end
	if active then
		-- neues Event, bevor das alte ganz vorbei ist: Zeiten übernehmen, Ausgangswerte behalten
		active.startsAt, active.impactAt, active.rainEndsAt, active.punchAt = info.startsAt, info.impactAt, info.rainEndsAt, nil
		return
	end
	active = { startsAt = info.startsAt, impactAt = info.impactAt, rainEndsAt = info.rainEndsAt, punchAt = nil }
	-- A hatch temporarily replaces the lobby lighting. Never save its stage as the weather baseline.
	if not Workspace:FindFirstChild("GodlyHatchFX") then capture() end
	connection = RunService.Heartbeat:Connect(function()
		if not base then
			if Workspace:FindFirstChild("GodlyHatchFX") then return end
			capture()
		end
		local now = Workspace:GetServerTimeNow()
		local punch = 0
		if active.punchAt then
			punch = math.max(0, 1 - (os.clock() - active.punchAt) / 0.5)
		end
		apply(levelAt(now), punch)
		if now > rainEnd(active) + math.max(Cfg.sky.fadeOutSeconds or 10, 1) then
			stop()
		end
	end)
end

function Sky.punch()
	if active then
		active.punchAt = os.clock()
	end
end

return Sky
