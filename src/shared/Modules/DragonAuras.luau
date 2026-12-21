--!nonstrict
--[[
	DragonAuras – kleine Auren der 10 gekauften Drachen (21.12.2026, Wunsch des Nutzers: "eine kleine Aura, nicht gross").

	Schlüssel = Drachen-ID (Config/Dragons.extraSlots, kind Limited und Secret). Wert = function(model, u) -> { emit = … },
	gleiche Form wie AURA in SpecialFx; SpecialFx trägt die Einträge dort ein und spielt sie (SpecialFx.aura).
	u = grösste Modell-Seite / 20. Muster = Gelenk-Name (das Gelenk-Teil trägt den Emitter).

	Regeln: höchstens 4 Einträge und 6 Emitter je Drache, wenige Partikel, nah am Körper, kein Lauflicht (kein Heartbeat-
	Job), keine grossen Flächen vor dem Körper. Texturen nur Roblox-eigene. Bei 2 Teilen rechnet SpecialFx Rate × 1,5.
]]

local rgb = Color3.fromRGB
local V3 = Vector3.new
local WHITE = Color3.new(1, 1, 1)
local GLOW = "rbxasset://textures/particles/explosion01_implosion_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local EMBER = "rbxasset://textures/particles/fire_sparks_main.dds"

local function seq(...: { number }): NumberSequence
	local points = {}
	for i, p in { ... } do
		points[i] = NumberSequenceKeypoint.new(p[1], p[2])
	end
	return NumberSequence.new(points)
end

local FADE = seq({ 0, 0.1 }, { 0.6, 0.35 }, { 1, 1 })
local ALL = Vector2.new(180, 180)

--- Leuchtpunkte, die langsam steigen (rise > 0) oder sinken (rise < 0).
local function motes(u: number, a: Color3, b: Color3, rate: number, size: number, rise: number)
	return {
		Texture = GLOW, Color = ColorSequence.new(a, b), Rate = rate, Lifetime = NumberRange.new(0.9, 1.5),
		Speed = NumberRange.new(0.8 * u, 1.6 * u), Size = seq({ 0, size * 2 * u }, { 1, 0 }), Transparency = FADE,
		SpreadAngle = ALL, Acceleration = V3(0, rise * u, 0), LightEmission = 1,
	}
end

--- Kurzes Funkeln an Ort und Stelle.
local function twinkle(u: number, a: Color3, b: Color3, rate: number, size: number)
	return {
		Texture = SPARK, Color = ColorSequence.new(a, b), Rate = rate, Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(0.6 * u, 1.2 * u), Size = seq({ 0, 0 }, { 0.4, size * 2 * u }, { 1, 0 }), Transparency = FADE,
		SpreadAngle = ALL, RotSpeed = NumberRange.new(-90, 90), Rotation = NumberRange.new(0, 360), LightEmission = 1,
	}
end

--- Kleine Flamme nach oben.
local function flame(u: number, a: Color3, b: Color3, rate: number, size: number)
	return {
		Texture = FIRE, Color = ColorSequence.new(a, b), Rate = rate, Lifetime = NumberRange.new(0.35, 0.6),
		Speed = NumberRange.new(0.8 * u, 1.4 * u), Size = seq({ 0, size * 1.7 * u }, { 1, 0.2 * u }),
		Transparency = seq({ 0, 0.25 }, { 1, 1 }), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(18, 18),
		Acceleration = V3(0, 1.5 * u, 0), RotSpeed = NumberRange.new(-80, 80), Rotation = NumberRange.new(0, 360),
		LightEmission = 1,
	}
end

--- Weicher Schein hinter dem Teil (ZOffset < 0: liegt nie vor dem Drachen).
local function halo(u: number, color: Color3, size: number)
	return {
		Texture = GLOW, Color = ColorSequence.new(color), Rate = 1.5, Lifetime = NumberRange.new(1.4, 1.8),
		Speed = NumberRange.new(0), Size = seq({ 0, size * 0.8 * u }, { 1, size * u }),
		Transparency = seq({ 0, 1 }, { 0.4, 0.5 }, { 1, 1 }), LockedToPart = true, ZOffset = -2 * u, LightEmission = 1,
	}
end

local A: { [string]: (Model, number) -> any } = {}

-- Limited: Voltaris – gelbe Funken am Blitz-Schwanz, blaue an den Flügelgelenken
A.Dragon_Mechatyrann = function(_, u)
	local zap = twinkle(u, WHITE, rgb(255, 226, 60), 7, 0.9)
	zap.Lifetime = NumberRange.new(0.15, 0.3)
	zap.Speed = NumberRange.new(1 * u, 2.5 * u)
	return { emit = {
		{ "^Bolt2$", zap },
		{ "^WingTip[LR]$", twinkle(u, WHITE, rgb(110, 190, 255), 2, 0.7) },
		{ "^Body$", halo(u, rgb(255, 214, 60), 15) },
	} }
end

-- Limited: Dreadflare – blaue Flämmchen an Mähne und Schwanz
A.Dragon_Phantomraptor = function(_, u)
	return { emit = {
		{ "^Body$", halo(u, rgb(40, 130, 255), 15) },
		{ "^TailFlame$", flame(u, rgb(150, 235, 255), rgb(30, 90, 255), 8, 1.3) },
		{ "^Neck3$", flame(u, rgb(120, 220, 255), rgb(90, 60, 255), 5, 0.9) },
		{ "^WingTip[LR]$", motes(u, rgb(90, 200, 255), rgb(120, 60, 255), 1.5, 0.5, 0.8) },
	} }
end

-- Limited: Argusar – Gold und Rubin glitzern im Augenfächer
A.Dragon_Myzelosaurus = function(_, u)
	return { emit = {
		{ "^Body$", halo(u, rgb(255, 170, 50), 15) },
		{ "^TailFan$", twinkle(u, rgb(255, 240, 190), rgb(255, 190, 40), 6, 0.9) },
		{ "^Tail4$", motes(u, rgb(255, 70, 80), rgb(255, 180, 40), 2, 0.5, 0.5) },
		{ "^Head$", twinkle(u, rgb(255, 240, 190), rgb(255, 190, 40), 1.5, 0.6) },
	} }
end

-- Limited: Stellantler – Sternenstaub sinkt aus dem Geweih
A.Dragon_Bluetenhorn = function(_, u)
	return { emit = {
		{ "^Body$", halo(u, rgb(255, 236, 180), 15) },
		{ "^Antlers$", twinkle(u, WHITE, rgb(255, 214, 90), 6, 0.9) },
		{ "^Head$", motes(u, rgb(255, 250, 220), rgb(170, 210, 255), 2.5, 0.4, -0.6) },
		{ "^WingTip[LR]$", twinkle(u, WHITE, rgb(255, 224, 130), 1.5, 0.7) },
	} }
end

-- Limited: Runegard – rote und goldene Runen-Glut an Pranken, Flügeln und Keule
A.Dragon_Runenpanzer = function(_, u)
	return { emit = {
		{ "^Body$", halo(u, rgb(255, 60, 40), 15) },
		{ "^FrontLower[LR]$", motes(u, rgb(255, 90, 50), rgb(200, 20, 20), 2, 0.55, 1) },
		{ "^WingTip[LR]$", motes(u, rgb(255, 210, 90), rgb(255, 60, 30), 1.5, 0.55, 0.8) },
		{ "^TailClub$", motes(u, rgb(255, 90, 50), rgb(200, 20, 20), 2.5, 0.6, 0.8) },
	} }
end

-- Secret: Gravitor – Glut am Ring, violetter Schein hinter dem Leib
A.Dragon_Sternschwinge = function(_, u)
	local sparks = motes(u, rgb(255, 220, 120), rgb(255, 90, 20), 7, 0.45, 0)
	sparks.Texture = EMBER
	return { emit = {
		{ "^Ring$", sparks },
		{ "^Body$", halo(u, rgb(150, 70, 255), 16) },
		{ "^WingTip[LR]$", motes(u, rgb(200, 130, 255), rgb(110, 40, 220), 1.5, 0.5, -0.4) },
	} }
end

-- Secret: Solarion – kleine Korona um die Sonne, Goldfunken an den Flügeln
A.Dragon_Solarphoenix = function(_, u)
	return { emit = {
		{ "^Body$", halo(u, rgb(255, 200, 90), 15) },
		{ "^Sun$", halo(u, rgb(255, 190, 60), 7) },
		{ "^Sun$", flame(u, rgb(255, 236, 140), rgb(255, 120, 20), 6, 1.1) },
		{ "^WingTip[LR]$", twinkle(u, rgb(255, 250, 220), rgb(255, 180, 50), 2, 0.7) },
	} }
end

-- Secret: Perlathan – die Perle schimmert, ein paar Luftblasen steigen auf
A.Dragon_Korallviathan = function(_, u)
	local bubbles = motes(u, WHITE, rgb(90, 235, 230), 3, 0.35, 1.2)
	bubbles.Size = seq({ 0, 0.4 * u }, { 1, 0.8 * u })
	return { emit = {
		{ "^Neck$", halo(u, rgb(80, 235, 230), 15) },
		{ "^Pearl$", twinkle(u, WHITE, rgb(255, 190, 200), 4, 0.9) },
		{ "^Tail1$", bubbles },
		{ "^Crest$", twinkle(u, WHITE, rgb(255, 130, 130), 2, 0.6) },
	} }
end

-- Secret: Chronarch – Goldsand steigt aus der Sanduhr, blaues Funkeln an den Flügeln
A.Dragon_Chronodon = function(_, u)
	return { emit = {
		{ "^Body$", halo(u, rgb(255, 200, 90), 15) },
		{ "^Hourglass$", motes(u, rgb(255, 236, 150), rgb(255, 170, 40), 6, 0.45, 0.7) },
		{ "^Hourglass$", twinkle(u, WHITE, rgb(255, 210, 90), 2, 0.8) },
		{ "^WingTip[LR]$", twinkle(u, WHITE, rgb(110, 160, 255), 1.5, 0.7) },
	} }
end

-- Secret: Auroryx – Nordlicht-Punkte an Flügeln, Schwanzbändern und Hörnern
A.Dragon_Aurorasaurus = function(_, u)
	return { emit = {
		{ "^Body$", halo(u, rgb(110, 255, 190), 15) },
		{ "^WingTip[LR]$", motes(u, rgb(90, 255, 180), rgb(255, 90, 230), 2, 0.6, 0.7) },
		{ "^Band[LR]$", motes(u, rgb(255, 110, 235), rgb(90, 255, 180), 1.5, 0.5, 0.6) },
		{ "^Head$", twinkle(u, WHITE, rgb(110, 255, 200), 2.5, 0.6) },
	} }
end

return A
