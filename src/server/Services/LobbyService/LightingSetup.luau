--!strict
--[[
	LightingSetup – Beleuchtung der Lobby (Tageslicht, leichter Dunst, sanfte Nachbearbeitung).

	Setzt Eigenschaften von `Lighting` und legt benannte Effekte an (Atmosphere, Bloom, ColorCorrection).
	Alles aus Config/Lobby.luau (`lighting`). Läuft beim Serverstart; vorhandene Objekte mit
	denselben Namen werden ersetzt.
	Nicht gesetzt: `Lighting.Technology` (nur im Studio-Fenster einstellbar; Empfehlung ShadowMap oder Future).
]]

local Lighting = game:GetService("Lighting")

local LightingSetup = {}

local function replace(name: string, className: string): Instance
	local old = Lighting:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local inst = Instance.new(className)
	inst.Name = name
	return inst
end

function LightingSetup.apply(config: any)
	local l = config.lighting
	if not l.enabled then
		return
	end

	Lighting.ClockTime = l.clockTime
	Lighting.Brightness = l.brightness
	Lighting.Ambient = l.ambient
	Lighting.OutdoorAmbient = l.outdoorAmbient
	Lighting.ColorShift_Top = l.colorShiftTop
	Lighting.ExposureCompensation = l.exposureCompensation
	Lighting.GlobalShadows = true

	local a = l.atmosphere
	local atmosphere = replace(l.names.atmosphere, "Atmosphere") :: Atmosphere
	atmosphere.Density = a.density
	atmosphere.Offset = a.offset
	atmosphere.Color = a.color
	atmosphere.Decay = a.decay
	atmosphere.Glare = a.glare
	atmosphere.Haze = a.haze
	atmosphere.Parent = Lighting

	if l.bloom.enabled then
		local bloom = replace(l.names.bloom, "BloomEffect") :: BloomEffect
		bloom.Intensity = l.bloom.intensity
		bloom.Size = l.bloom.size
		bloom.Threshold = l.bloom.threshold
		bloom.Parent = Lighting
	end

	if l.colorCorrection.enabled then
		local color = replace(l.names.color, "ColorCorrectionEffect") :: ColorCorrectionEffect
		color.Saturation = l.colorCorrection.saturation
		color.Contrast = l.colorCorrection.contrast
		color.Parent = Lighting
	end
end

return LightingSetup
