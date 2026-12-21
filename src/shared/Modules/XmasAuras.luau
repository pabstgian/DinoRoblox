--!nonstrict
--[[
	XmasAuras – kleine Auren der 5 Weihnachts-Dinos (21.12.2026, Entwurf docs/weihnachten/entwurf, Bilder B1–B5).

	Schlüssel = Dino-ID (Config/Christmas.egg.dinos). Wert = function(model, u) -> { ring = …, emit = … }, gleiche Form wie
	in DragonAuras; SpecialFx trägt die Einträge ein und spielt sie (SpecialFx.aura, nur Client und volle Details).
	u = grösste Modell-Seite / 20. ring = feiner Leuchtring flach am Boden (ein Emitter), emit = wenige Flocken und Funken.

	Regeln: ein Ring und höchstens 3 Emitter je Dino, wenige Partikel, kein Heartbeat-Job, kein Licht. Texturen nur
	Roblox-eigene.
]]

local rgb = Color3.fromRGB
local V3 = Vector3.new
local WHITE = Color3.new(1, 1, 1)
local GLOW = "rbxasset://textures/particles/explosion01_implosion_main.dds"
local RING = "rbxasset://textures/particles/explosion01_shockwave_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local ALL = Vector2.new(180, 180)

local function seq(...: { number }): NumberSequence
	local points = {}
	for i, p in { ... } do
		points[i] = NumberSequenceKeypoint.new(p[1], p[2])
	end
	return NumberSequence.new(points)
end

--- Ring am Boden: zwei bis drei überlappende Ringe, die weich ein- und ausblenden und leicht wachsen.
local function ring(u: number, a: Color3, b: Color3, size: number, z: number)
	return { z = z, props = {
		Texture = RING, Color = ColorSequence.new(a, b), Rate = 1.1, Lifetime = NumberRange.new(2.4),
		Speed = NumberRange.new(0.01), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(0, 0),
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular, LockedToPart = true,
		Size = seq({ 0, size * 0.92 * u }, { 1, size * 1.06 * u }),
		Transparency = seq({ 0, 1 }, { 0.35, 0.35 }, { 0.65, 0.35 }, { 1, 1 }), LightEmission = 0.8,
	} }
end

--- Flocken oder Krümel, die langsam sinken (fall < 0) oder steigen (fall > 0).
local function flakes(u: number, a: Color3, b: Color3, rate: number, size: number, fall: number)
	return {
		Texture = GLOW, Color = ColorSequence.new(a, b), Rate = rate, Lifetime = NumberRange.new(1.6, 2.4),
		Speed = NumberRange.new(1.2 * u, 2.2 * u), Size = seq({ 0, 0 }, { 0.2, size * u }, { 0.8, size * u }, { 1, 0 }),
		Transparency = seq({ 0, 0.1 }, { 0.7, 0.25 }, { 1, 1 }), SpreadAngle = ALL, Acceleration = V3(0, fall * u, 0),
		LightEmission = 0.7,
	}
end

--- Kurzes Funkeln an Ort und Stelle.
local function twinkle(u: number, a: Color3, b: Color3, rate: number, size: number)
	return {
		Texture = SPARK, Color = ColorSequence.new(a, b), Rate = rate, Lifetime = NumberRange.new(0.6, 1),
		Speed = NumberRange.new(0.4 * u, 1 * u), Size = seq({ 0, 0 }, { 0.4, size * u }, { 1, 0 }),
		Transparency = seq({ 0, 0.1 }, { 0.6, 0.3 }, { 1, 1 }), SpreadAngle = ALL, RotSpeed = NumberRange.new(-90, 90),
		Rotation = NumberRange.new(0, 360), LightEmission = 1,
	}
end

local A: { [string]: (Model, number) -> any } = {}

-- Lebkuchen-Raptor: warmer Zucker-Ring, bunte Streusel
A.XmasRaptor = function(_, u)
	return { ring = ring(u, rgb(255, 179, 71), rgb(255, 107, 181), 16, -2.6), emit = {
		{ "^Body$", flakes(u, rgb(255, 107, 181), rgb(255, 179, 71), 3, 0.7, -1.2) },
		{ "^Tail2$", flakes(u, rgb(255, 243, 226), rgb(255, 179, 71), 2, 0.6, -1.2) },
		{ "^Head$", twinkle(u, WHITE, rgb(255, 179, 71), 1.5, 1.1) },
	} }
end

-- Schneemann-Ankylosaurus: Eis-Ring, fallende Flocken
A.XmasAnky = function(_, u)
	return { ring = ring(u, rgb(159, 228, 255), WHITE, 16.5, -1.4), emit = {
		{ "^Body$", flakes(u, WHITE, rgb(190, 235, 255), 4, 0.7, -1.1) },
		{ "^Tail3$", flakes(u, WHITE, rgb(190, 235, 255), 1.5, 0.6, -1.1) },
		{ "^Head$", twinkle(u, WHITE, rgb(159, 228, 255), 1.2, 1.1) },
	} }
end

-- Schneemann-Langhals: Eis-Ring, Flocken von Hals und Rumpf
A.XmasLongneck = function(_, u)
	return { ring = ring(u, rgb(159, 228, 255), WHITE, 18, 0.6), emit = {
		{ "^Body$", flakes(u, WHITE, rgb(190, 235, 255), 4, 0.75, -1.2) },
		{ "^Neck2$", flakes(u, WHITE, rgb(190, 235, 255), 2.5, 0.7, -1.2) },
		{ "^Head$", twinkle(u, WHITE, rgb(159, 228, 255), 1.2, 1.2) },
	} }
end

-- Eiszapfen-Triceratops: blauer Eis-Ring, Funkeln am Eisfächer, Frost am Rücken
A.XmasTrike = function(_, u)
	return { ring = ring(u, rgb(111, 214, 255), rgb(230, 251, 255), 17, -1.6), emit = {
		{ "^Head$", twinkle(u, WHITE, rgb(111, 214, 255), 4, 1.4) },
		{ "^Body$", flakes(u, rgb(230, 251, 255), rgb(111, 214, 255), 3.5, 0.7, -0.9) },
		{ "^Tail1$", twinkle(u, WHITE, rgb(111, 214, 255), 1.5, 1.1) },
	} }
end

-- Santa Rex (Secret): goldener Ring, Gold- und Rot-Funken, Glitzern am Sack
A.SantaRex = function(_, u)
	return { ring = ring(u, rgb(255, 212, 90), rgb(255, 246, 216), 16, -1.2), emit = {
		{ "^Body$", twinkle(u, rgb(255, 246, 216), rgb(255, 212, 90), 4, 1.5) },
		{ "^Tail2$", flakes(u, rgb(255, 212, 90), rgb(255, 75, 75), 2.5, 0.7, 0.8) },
		{ "^Head$", flakes(u, WHITE, rgb(255, 212, 90), 2, 0.65, -1) },
	} }
end

return A
