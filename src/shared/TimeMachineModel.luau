--!strict
--[[
	TimeMachineModel – baut das Modell der Zeitmaschine (17.12.2026, Wunsch des Nutzers: "high quality Modell einer
	Zeitmaschine, in die der Spieler hineinlaufen kann", Stil "Sonniges Urzeittal"). Nur Optik, keine Logik.

	Inspiration (Bildsuche "stylized cartoon time machine portal"): rundes Tor wie eine Tresor-Tür / Uhr, dicker
	Messing-Rand mit Zahnkranz, Zifferblatt-Marken, leuchtender Zeit-Strudel in der Mitte, seitliche Kessel-Türme
	mit Kuppeln, Kaminen, Rohren und Manometern, Zahnräder hinten. Urzeit-Note: Bernstein-Kern als Energiequelle oben,
	zwei Knochen-Hörner (wie Triceratops), Sandstein-Sockel, Holzsteg durch das Tor.
	17.12.2026 (Wunsch des Nutzers: "mehr an unseren Stil anpassen, mit der letzten Arena / der Eiszeit übereinstimmen,
	Eiszapfen, mehr blau"): Eiszeit-Look – Frost-Stahl statt Messing, Schnee-Kappen, Eiszapfen an Ring, Kesseln,
	Rohren und Wiege, Eis-Kristall statt Bernstein, Mammut-Stosszähne statt Knochen-Hörner. Farben aus dem Eiszeit-Theme
	(Config/Map.luau themes, MapLook/SkyWorld themes.Eis).

	Masse lokal: Nullpunkt = Mitte der obersten Portal-Sockelplatte (Oberkante), +Y oben, Tor-Ebene = XY (man läuft
	entlang Z hindurch). Breite ca. 40, Höhe ca. 35, passt auf den Sockel des Zeitalter-Portals (Ø 36 oben).

	Benutzung (Client, Controllers/TimeMachineController):
	    local model = TimeMachineModel.build(palette?)   -- palette: Teil-Tabelle mit Farben (siehe DEFAULT)
	    model:PivotTo(sockelOberkante)
	Teile zum Drehen liegen in Unter-Models mit Attributen Spin (Grad/s) und Axis ("X"/"Y"/"Z", lokal); ihr Drehpunkt
	ist WorldPivot. Strudel-Teile tragen das Attribut Swirl = true (Farbe/Licht je nach Freischaltung).
]]

local TimeMachineModel = {}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad
local TAU = math.pi * 2

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

--- Eiszeit-Farben (Schlüssel-Namen blieben: brass = Haupt-Metall, amber = Leucht-Kristall).
TimeMachineModel.DEFAULT = {
	brass = hex("#BFE6FF"), -- Frost-Stahl hell (SkyWorld Eis statue)
	brassDark = hex("#8FB8D8"), -- Eiszeit metal
	copper = hex("#3FA9FF"), -- Eiszeit ageColor
	copperDark = hex("#2F7FC8"),
	iron = hex("#2E3E5A"),
	ironLight = hex("#5E6E86"),
	stone = hex("#F2F7FC"), -- Schnee
	stoneDark = hex("#6E8FB0"), -- Eiszeit rock (Schiefer)
	wood = hex("#7A6A5A"),
	woodDark = hex("#5A4A3E"),
	bone = hex("#F6EEDC"), -- Elfenbein (Mammut)
	boneDark = hex("#E2D4B8"),
	amber = hex("#8FE9FF"), -- Eis-Leuchten (Eiszeit portal/glow)
	amberLight = hex("#E0F8FF"),
	swirl = hex("#3FA9FF"),
	swirlLight = hex("#C8F4FF"),
	dial = hex("#F4FAFF"),
	red = hex("#FF8A3D"), -- warmer Akzent (Ventile, Nadeln)
	green = hex("#2BFFB0"),
	snow = hex("#FFFFFF"),
	ice = hex("#A8DCF4"), -- Eiszeit ice
	iceDeep = hex("#7FC8F0"),
	banner = hex("#3FA9FF"),
}

--- Masse (lokal).
TimeMachineModel.SIZE = {
	center = 11.8, -- Höhe Tor-Mitte über dem Sockel
	rim = 12.0, -- Mitte des Messing-Rings
	rimThick = 2.6,
	rimDepth = 4.4,
	band = 9.9, -- dunkles Innen-Band
	bandThick = 1.8,
	teeth = 36,
	tower = 17.5, -- Abstand der Kessel-Türme von der Mitte
	walk = 2.8, -- Oberkante Steg im Tor
}

type Opts = { mat: Enum.Material?, shape: Enum.PartType?, tr: number?, collide: boolean?, shadow: boolean?, wedge: boolean? }

local function part(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3, o: Opts?): BasePart
	local opts: Opts = o or {}
	local p: BasePart
	if opts.wedge then
		p = Instance.new("WedgePart")
	else
		local pp = Instance.new("Part")
		if opts.shape then
			pp.Shape = opts.shape
		end
		p = pp
	end
	p.Name = name
	p.Anchored = true
	p.CanCollide = opts.collide == true
	p.CanQuery = opts.collide == true
	p.CanTouch = false
	p.CastShadow = opts.shadow == true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = opts.mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Transparency = opts.tr or 0
	p.Parent = parent
	return p
end

local function cyl(parent: Instance, name: string, cf: CFrame, length: number, d: number, color: Color3, o: Opts?): BasePart
	-- Zylinder entlang der lokalen X-Achse von cf
	local opts: Opts = table.clone(o or {})
	opts.shape = Enum.PartType.Cylinder
	return part(parent, name, cf, V3(length, d, d), color, opts)
end

local function ball(parent: Instance, name: string, pos: CFrame, d: number, color: Color3, o: Opts?): BasePart
	local opts: Opts = table.clone(o or {})
	opts.shape = Enum.PartType.Ball
	return part(parent, name, pos, V3(d, d, d), color, opts)
end

local function model(parent: Instance, name: string, pivot: CFrame?): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	if pivot then
		m.WorldPivot = pivot
	end
	return m
end

--- Ring aus Klötzen in der XY-Ebene von c (Radius R = Mitte, t radial, depth entlang Z).
local function ring(parent: Instance, name: string, c: CFrame, R: number, t: number, depth: number, n: number, color: Color3, o: Opts?, skip: ((a: number) -> boolean)?)
	local len = TAU * R / n * 1.06
	for i = 0, n - 1 do
		local a = (i + 0.5) / n * TAU
		if not (skip and skip(a)) then
			part(parent, name, c * CF(math.cos(a) * R, math.sin(a) * R, 0) * ANG(0, 0, a), V3(t, len, depth), color, o)
		end
	end
end

--- Zahnrad, Achse = Z von c. Rückgabe: Model (Drehpunkt = Mitte).
local function gear(parent: Instance, name: string, c: CFrame, R: number, depth: number, pal: any, spin: number, axis: string?): Model
	local m = model(parent, name, c)
	m:SetAttribute("Spin", spin)
	m:SetAttribute("Axis", axis or "Z")
	local face = c * ANG(0, math.pi / 2, 0)
	cyl(m, "GearDisc", face, depth, R * 2, pal.brass)
	cyl(m, "GearRecess", face, depth + 0.08, R * 1.5, pal.brassDark)
	local spokes = if R > 3 then 5 else 4
	for i = 0, spokes - 1 do
		local a = i / spokes * TAU
		part(m, "GearSpoke", c * ANG(0, 0, a) * CF(R * 0.38, 0, 0), V3(R * 0.76, math.max(R * 0.16, 0.5), depth + 0.16), pal.brass)
	end
	cyl(m, "GearHub", face, depth + 0.5, R * 0.42, pal.copper)
	ball(m, "GearCap", c * CF(0, 0, depth / 2 + 0.25), R * 0.26, pal.brassDark)
	local teeth = math.max(8, math.floor(R * 2.4 + 0.5))
	local tw = TAU * R / teeth * 0.5
	for i = 0, teeth - 1 do
		local a = i / teeth * TAU
		part(m, "GearTooth", c * ANG(0, 0, a) * CF(R + 0.45, 0, 0), V3(1.0, tw, depth * 0.92), pal.brass)
	end
	return m
end

--- Gebogenes Horn aus Segmenten (Knochen), beginnt bei start (lokal +Y = Richtung) und biegt je Segment um bend Grad.
local function horn(parent: Instance, name: string, start: CFrame, segs: number, len: number, d0: number, d1: number, bend: number, pal: any)
	local cf = start
	local d = d0
	for i = 1, segs do
		local t = (i - 1) / (segs - 1)
		d = d0 + (d1 - d0) * t
		local l = len / segs
		part(parent, name, cf * CF(0, l / 2, 0), V3(d, l + d * 0.35, d), if i == segs then pal.boneDark else pal.bone)
		cf = cf * CF(0, l, 0) * ANG(0, 0, rad(bend))
	end
	part(parent, name .. "Tip", cf * CF(0, 0.6, 0) * ANG(0, rad(45), 0), V3(d1 * 0.7, 1.4, d1 * 0.7), pal.boneDark)
end

--- Eiszapfen, hängt von top senkrecht nach unten (3 Stufen, gedreht, dünner werdend).
local function icicle(parent: Instance, top: Vector3, len: number, w: number, pal: any)
	local shares = { 0.46, 0.32, 0.22 }
	local y = top.Y
	for i, share in shares do
		local seg = len * share
		local ww = w * (1 - (i - 1) * 0.32)
		part(parent, "Icicle", CF(top.X, y - seg / 2 + 0.05, top.Z) * ANG(0, rad(45 + i * 12), 0), V3(ww, seg + 0.1, ww), if i == 1 then pal.ice else pal.amberLight, { tr = 0.12 })
		y -= seg
	end
end

--- Eiskristall-Büschel am Boden (3 schräge Kristalle).
local function crystals(parent: Instance, at: CFrame, s: number, pal: any)
	for i, d in { { 0, 0, 0, 3.4 }, { 0.9, 0.4, -22, 2.2 }, { -0.8, -0.3, 25, 1.8 } } do
		local h = d[4] * s
		part(parent, "IceCrystal", at * CF(d[1] * s, 0, d[2] * s) * ANG(rad(d[3] * 0.4), rad(i * 37), rad(d[3])) * CF(0, h / 2 - 0.2, 0), V3(0.9 * s, h, 0.9 * s), if i == 1 then pal.ice else pal.amberLight, { tr = 0.1 })
	end
end

--- Kessel-Turm an der Seite sx (-1 links, 1 rechts).
local function tower(parent: Instance, sx: number, pal: any, S: any)
	local x = S.tower * sx
	local m = model(parent, if sx < 0 then "TowerLeft" else "TowerRight")
	local base = CF(x, 0, 0)
	-- Sandstein-Sockel mit abgeschrägten Kanten
	part(m, "TowerBase", base * CF(0, 1.0, 0), V3(6.6, 5, 7.2), pal.stoneDark, { collide = true, shadow = true })
	part(m, "TowerBaseTop", base * CF(0, 3.75, 0), V3(7.2, 0.6, 7.8), pal.stone, { collide = true })
	for _, sz in { -1, 1 } do
		part(m, "TowerBaseBevel", base * CF(0, 3.2, sz * 3.6) * ANG(0, if sz > 0 then 0 else math.pi, 0), V3(6.6, 0.8, 0.6), pal.stone, { wedge = true })
	end
	-- Kessel
	local up = ANG(0, 0, math.pi / 2)
	cyl(m, "Boiler", base * CF(0, 9.8, 0) * up, 11.4, 5.4, pal.copper, { shadow = true })
	for _, y in { 4.8, 9.4, 14.2 } do
		cyl(m, "BoilerBand", base * CF(0, y, 0) * up, 0.9, 5.9, pal.brass)
		for k = 0, 7 do
			local a = k / 8 * TAU
			ball(m, "Rivet", base * CF(math.cos(a) * 2.98, y, math.sin(a) * 2.98), 0.42, pal.brassDark)
		end
	end
	-- Kuppel mit Bernstein-Licht
	cyl(m, "DomeRing", base * CF(0, 15.6, 0) * up, 0.8, 6.2, pal.brassDark)
	ball(m, "DomeGlass", base * CF(0, 15.9, 0), 5.4, pal.amberLight, { mat = Enum.Material.Glass, tr = 0.35 })
	local core = ball(m, "DomeCore", base * CF(0, 16.1, 0), 2.6, pal.amber, { mat = Enum.Material.Neon })
	core:SetAttribute("Swirl", true)
	local light = Instance.new("PointLight")
	light.Color = pal.amber
	light.Range = 14
	light.Brightness = 1.2
	light.Parent = core
	ball(m, "DomeTip", base * CF(0, 18.9, 0), 0.9, pal.brass)
	part(m, "DomeSpire", base * CF(0, 19.9, 0), V3(0.35, 1.8, 0.35), pal.brassDark)
	-- Eiszeit: Schnee auf Sockel und Kuppel-Rand, Eiszapfen unter Kuppel-Ring und Sockel, Kristalle am Fuss
	part(m, "SnowBase", base * CF(0, 4.3, 0), V3(7.0, 0.55, 7.6), pal.snow)
	part(m, "SnowBaseLump", base * CF(sx * 2.2, 4.6, 2.0) * ANG(0, rad(20), 0), V3(2.4, 0.6, 2.0), pal.snow)
	cyl(m, "SnowDome", base * CF(0, 18.2, 0) * up, 0.55, 3.8, pal.snow)
	for k = 0, 5 do
		local a = k / 6 * TAU + rad(15)
		icicle(m, Vector3.new(x + math.cos(a) * 3.0, 15.2, math.sin(a) * 3.0), 1.4 + (k % 3) * 0.6, 0.55, pal)
	end
	for k = -1, 1 do
		icicle(m, Vector3.new(x + k * 2.2, 3.45, 3.9), 1.2 + (k + 1) * 0.35, 0.5, pal)
		icicle(m, Vector3.new(x + k * 2.2, 3.45, -3.9), 1.0 + (1 - k) * 0.35, 0.5, pal)
	end
	crystals(m, base * CF(sx * 4.2, -0.2, 2.6), 1.0, pal)
	crystals(m, base * CF(sx * 4.0, -0.2, -2.8) * ANG(0, rad(90), 0), 0.8, pal)
	-- Kamin hinten aussen mit Rauch
	local chim = base * CF(sx * 1.6, 0, -2.4)
	cyl(m, "Chimney", chim * CF(0, 18.5, 0) * up, 7, 1.5, pal.iron)
	cyl(m, "ChimneyBand", chim * CF(0, 17, 0) * up, 0.5, 1.8, pal.brassDark)
	cyl(m, "ChimneyTop", chim * CF(0, 22.2, 0) * up, 0.9, 2.3, pal.iron)
	local smokeAt = part(m, "SmokeOut", chim * CF(0, 22.8, 0), V3(1, 0.2, 1), pal.iron, { tr = 1 })
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Color = ColorSequence.new(Color3.fromRGB(255, 244, 225))
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 3.6) })
	smoke.Lifetime = NumberRange.new(1.6, 2.4)
	smoke.Rate = 3
	smoke.Speed = NumberRange.new(3, 5)
	smoke.SpreadAngle = Vector2.new(12, 12)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-20, 20)
	smoke.LightInfluence = 1
	smoke.Parent = smokeAt
	-- Manometer vorne und hinten
	for _, sz in { 1, -1 } do
		local g = base * CF(0, 11.8, sz * 2.75) * ANG(0, if sz > 0 then 0 else math.pi, 0)
		cyl(m, "GaugeRim", g * ANG(0, math.pi / 2, 0), 0.5, 2.6, pal.brass)
		cyl(m, "GaugeFace", g * CF(0, 0, 0.08) * ANG(0, math.pi / 2, 0), 0.5, 2.1, pal.dial)
		part(m, "GaugeNeedle", g * CF(0, 0, 0.36) * ANG(0, 0, rad(-40 * sz)) * CF(0, 0.45, 0), V3(0.18, 0.9, 0.08), pal.red)
		for k = 0, 4 do
			local a = rad(-60 + k * 30)
			part(m, "GaugeTick", g * CF(0, 0, 0.34) * ANG(0, 0, a) * CF(0, 0.82, 0), V3(0.1, 0.22, 0.06), pal.iron)
		end
	end
	-- Rohre zum Tor (zwei Höhen) mit Ventil
	for _, y in { 7.0, 17.2 } do
		local dy = y - S.center
		local ringX = sx * math.sqrt(math.max(0, (S.rim + 0.6) ^ 2 - dy * dy))
		local from = x - sx * 2.7
		local mid = (from + ringX) / 2
		cyl(m, "Pipe", CF(mid, y, 0.9), math.abs(ringX - from) + 0.6, 1.1, pal.copperDark)
		cyl(m, "PipeCollar", CF(from - sx * 0.1, y, 0.9), 0.5, 1.5, pal.brass)
		cyl(m, "PipeCollar", CF(ringX + sx * 0.2, y, 0.9), 0.5, 1.5, pal.brass)
		cyl(m, "PipeValve", CF(mid, y + 0.9, 0.9) * ANG(0, 0, math.pi / 2), 0.6, 0.5, pal.red)
		cyl(m, "PipeWheel", CF(mid, y + 1.25, 0.9) * ANG(0, 0, math.pi / 2), 0.2, 1.4, pal.red)
		icicle(m, Vector3.new(mid - sx * 0.8, y - 0.5, 0.9), 1.3, 0.4, pal)
		icicle(m, Vector3.new(mid + sx * 0.6, y - 0.5, 0.9), 0.9, 0.35, pal)
	end
	-- Hebel (nur rechts)
	if sx > 0 then
		local h = base * CF(-1.2, 4.1, 3.4)
		part(m, "LeverBase", h, V3(1.4, 0.5, 1.0), pal.iron)
		part(m, "LeverStick", h * ANG(rad(-25), 0, 0) * CF(0, 1.4, 0), V3(0.3, 2.8, 0.3), pal.ironLight)
		ball(m, "LeverKnob", h * ANG(rad(-25), 0, 0) * CF(0, 2.9, 0), 0.8, pal.red)
	end
	-- kleines Zahnrad aussen am Kessel (Achse X)
	gear(m, "TowerGear", base * CF(sx * 3.1, 8.6, 0) * ANG(0, math.pi / 2, 0), 1.9, 0.6, pal, 45 * sx)
end

function TimeMachineModel.build(palette: any?): Model
	local pal: any = table.clone(TimeMachineModel.DEFAULT)
	if type(palette) == "table" then
		for k, v in palette do
			pal[k] = v
		end
	end
	local S = TimeMachineModel.SIZE
	local root = Instance.new("Model")
	root.Name = "Time Machine"
	root.WorldPivot = CF()

	local C = CF(0, S.center, 0)
	local skipBottom = function(a: number): boolean
		local d = math.abs(((a - rad(270)) + math.pi) % TAU - math.pi)
		return d < rad(42)
	end

	---------------------------------------------------------------- Tor-Ring
	local gate = model(root, "Gate")
	ring(gate, "Rim", C, S.rim, S.rimThick, S.rimDepth, 56, pal.brass, { shadow = true })
	for _, sz in { 1, -1 } do
		local face = C * CF(0, 0, sz * (S.rimDepth / 2 + 0.1))
		ring(gate, "RimLipOuter", face, S.rim + S.rimThick / 2 - 0.35, 0.7, 0.4, 56, pal.brassDark)
		ring(gate, "RimLipInner", face, S.rim - S.rimThick / 2 + 0.3, 0.6, 0.4, 56, pal.brassDark)
		-- Zifferblatt-Marken (12) und Nieten (24)
		for i = 0, 11 do
			local a = rad(90) - i / 12 * TAU
			local big = i % 3 == 0
			local pos = face * CF(math.cos(a) * S.rim, math.sin(a) * S.rim, sz * 0.18) * ANG(0, 0, a)
			if big then
				part(gate, "HourGemSocket", pos, V3(1.5, 1.5, 0.35), pal.copperDark)
				local gem = part(gate, "HourGem", pos * CF(0, 0, sz * 0.2) * ANG(0, 0, rad(45)), V3(0.95, 0.95, 0.4), pal.amber, { mat = Enum.Material.Neon })
				gem:SetAttribute("Swirl", true)
			else
				part(gate, "HourMark", pos, V3(0.5, 1.4, 0.3), pal.dial)
			end
		end
		for i = 0, 23 do
			local a = (i + 0.5) / 24 * TAU
			if not skipBottom(a) then
				ball(gate, "Rivet", face * CF(math.cos(a) * (S.rim + 0.95), math.sin(a) * (S.rim + 0.95), 0), 0.38, pal.brassDark)
			end
		end
	end
	-- Zahnkranz aussen
	local tooth = TAU * (S.rim + S.rimThick / 2) / S.teeth * 0.55
	for i = 0, S.teeth - 1 do
		local a = (i + 0.5) / S.teeth * TAU
		if not skipBottom(a) then
			part(gate, "RimTooth", C * CF(math.cos(a) * (S.rim + S.rimThick / 2 + 0.6), math.sin(a) * (S.rim + S.rimThick / 2 + 0.6), 0) * ANG(0, 0, a), V3(1.3, tooth, S.rimDepth - 1.2), pal.brassDark)
		end
	end
	-- dunkles Innen-Band mit Kupfer-Kante
	ring(gate, "Band", C, S.band, S.bandThick, S.rimDepth - 1.0, 48, pal.iron)
	-- Eiszeit: Schnee-Kappe oben auf dem Ring (über dem Zahnkranz) und Eiszapfen an beiden Seiten
	local snowLen = TAU * (S.rim + S.rimThick / 2 + 1.0) / 56 * 1.08
	for i = 0, 55 do
		local a = (i + 0.5) / 56 * TAU
		if a > rad(28) and a < rad(152) then
			local lift = 0.15 * math.sin((a - rad(28)) / rad(124) * math.pi)
			part(gate, "SnowCap", C * CF(math.cos(a) * (S.rim + S.rimThick / 2 + 1.05 + lift), math.sin(a) * (S.rim + S.rimThick / 2 + 1.05 + lift), 0) * ANG(0, 0, a), V3(0.9 + lift * 3, snowLen, S.rimDepth + 0.5), pal.snow)
		end
	end
	for i, d in { { 24, 2.2 }, { 33, 1.4 }, { 41, 2.8 }, { 50, 1.6 }, { 140, 2.4 }, { 148, 1.5 }, { 157, 2.9 }, { 130, 1.2 }, { 16, 1.8 }, { 164, 1.7 } } do
		local a = rad(d[1])
		local r = S.rim + S.rimThick / 2 + 0.9
		local zz = (if i % 2 == 0 then 1 else -1) * (S.rimDepth / 2 - 0.5)
		local p = C * CF(math.cos(a) * r, math.sin(a) * r - 0.6, zz)
		icicle(gate, p.Position, d[2], 0.6, pal)
		icicle(gate, (C * CF(math.cos(a) * r, math.sin(a) * r - 0.6, -zz)).Position, d[2] * 0.7, 0.5, pal)
	end
	for _, sz in { 1, -1 } do
		ring(gate, "BandEdge", C * CF(0, 0, sz * ((S.rimDepth - 1.0) / 2 + 0.05)), S.band - S.bandThick / 2 + 0.2, 0.4, 0.2, 48, pal.copper)
	end

	---------------------------------------------------------------- Zeit-Strudel
	local swirlR = S.band - S.bandThick / 2
	local face = C * ANG(0, math.pi / 2, 0)
	local disc = cyl(gate, "SwirlDisc", face, 0.3, swirlR * 2 + 0.2, pal.swirl, { mat = Enum.Material.Neon, tr = 0.3 })
	disc:SetAttribute("Swirl", true)
	local inner = cyl(gate, "SwirlInner", face, 0.45, swirlR * 1.1, pal.swirlLight, { mat = Enum.Material.Neon, tr = 0.6 })
	inner:SetAttribute("Swirl", true)
	local spinner = model(gate, "SwirlSpin", C)
	spinner:SetAttribute("Spin", -70)
	spinner:SetAttribute("Axis", "Z")
	for arm = 0, 3 do
		for i = 0, 8 do
			local r = 1.6 + i * 0.95
			local a = arm / 4 * TAU + i * rad(24)
			local s = 1.2 - i * 0.06
			for _, sz in { 1, -1 } do
				local bit = part(spinner, "SwirlBit", C * CF(math.cos(a) * r, math.sin(a) * r, sz * 0.32) * ANG(0, 0, a + rad(35)), V3(s * 1.7, s * 0.7, 0.12), if i % 2 == 0 then pal.swirlLight else pal.dial, { mat = Enum.Material.Neon, tr = 0.15 })
				bit:SetAttribute("Swirl", true)
			end
		end
	end
	local core = ball(gate, "SwirlCore", C, 2.0, pal.dial, { mat = Enum.Material.Neon, tr = 0.1 })
	core:SetAttribute("Swirl", true)
	local glow = Instance.new("PointLight")
	glow.Name = "SwirlLight"
	glow.Color = pal.swirl
	glow.Range = 22
	glow.Brightness = 1.4
	glow.Parent = core
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "Sparkle"
	sparkle.Color = ColorSequence.new(pal.swirlLight, pal.amberLight)
	sparkle.LightEmission = 0.8
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Transparency = NumberSequence.new(0.2)
	sparkle.Lifetime = NumberRange.new(0.8, 1.4)
	sparkle.Rate = 10
	sparkle.Speed = NumberRange.new(2, 4)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Parent = disc

	-- Uhrzeiger (drehen langsam), vorne und hinten
	for _, sz in { 1, -1 } do
		local z = sz * 0.55
		local hour = model(gate, if sz > 0 then "HandHourFront" else "HandHourBack", C)
		hour:SetAttribute("Spin", -8 * sz)
		hour:SetAttribute("Axis", "Z")
		local hc = C * ANG(0, 0, rad(-120))
		part(hour, "Hand", hc * CF(0, 2.6, z), V3(0.9, 5.2, 0.16), pal.iron)
		part(hour, "HandTip", hc * CF(0, 5.4, z) * ANG(0, 0, rad(45)), V3(1.1, 1.1, 0.16), pal.amber, { mat = Enum.Material.Neon })
		local minute = model(gate, if sz > 0 then "HandMinuteFront" else "HandMinuteBack", C)
		minute:SetAttribute("Spin", -40 * sz)
		minute:SetAttribute("Axis", "Z")
		local mc = C * ANG(0, 0, rad(-20))
		part(minute, "Hand", mc * CF(0, 3.9, z + sz * 0.05), V3(0.5, 7.8, 0.12), pal.iron)
		part(minute, "HandTail", mc * CF(0, -1.2, z + sz * 0.05), V3(0.7, 2.0, 0.12), pal.iron)
		ball(gate, "HandCap", C * CF(0, 0, z + sz * 0.15), 1.1, pal.brass)
	end

	---------------------------------------------------------------- Steg durch das Tor + Rampen
	local walk = model(root, "Walkway")
	local W = 8
	part(walk, "WalkFill", CF(0, S.walk / 2 - 0.3, 0), V3(W + 1.4, S.walk - 0.6, S.rimDepth + 1.0), pal.stoneDark, { collide = true })
	for i = -2, 2 do
		part(walk, "Plank", CF(0, S.walk - 0.25, i * 1.05), V3(W, 0.5, 0.95), if i % 2 == 0 then pal.wood else pal.woodDark, { collide = true })
	end
	local rampLen = 6.5
	for _, sz in { 1, -1 } do
		local z0 = sz * (S.rimDepth / 2 + 0.5)
		local zc = z0 + sz * rampLen / 2
		local cf = CF(0, S.walk / 2, zc) * ANG(0, if sz > 0 then 0 else math.pi, 0)
		part(walk, "Ramp", cf, V3(W, S.walk, rampLen), pal.wood, { wedge = true, collide = true })
		local slope = math.atan2(S.walk, rampLen)
		for k = 1, 4 do
			local t = k / 5
			local zz = z0 + sz * rampLen * t
			local yy = S.walk * (1 - t)
			part(walk, "RampSeam", CF(0, yy + 0.03, zz) * ANG(-slope * sz, 0, 0), V3(W - 0.2, 0.08, 0.18), pal.woodDark)
		end
		for _, sx in { -1, 1 } do
			local p0 = V3(sx * (W / 2 + 0.2), S.walk + 0.15, z0)
			local p1 = V3(sx * (W / 2 + 0.2), 0.15, z0 + sz * rampLen)
			part(walk, "RampTrim", CFrame.lookAt((p0 + p1) / 2, p1), V3(0.4, 0.4, (p1 - p0).Magnitude), pal.brassDark)
		end
		for k = 1, 2 do
			local t = k / 3
			local zz = z0 + sz * rampLen * t
			local yy = S.walk * (1 - t) + 0.08
			for _, sx in { -1, 1 } do
				local arrow = part(walk, "Chevron", CF(sx * 0.7, yy, zz) * ANG(-slope * sz, 0, 0) * ANG(0, rad(40 * sx * sz), 0), V3(0.35, 0.1, 1.8), pal.amber, { mat = Enum.Material.Neon })
				arrow:SetAttribute("Swirl", true)
			end
		end
	end
	for _, sx in { -1, 1 } do
		part(walk, "Cradle", CF(sx * 8.2, 1.6, 0), V3(5.0, 3.2, S.rimDepth + 2.0), pal.stoneDark, { collide = true, shadow = true })
		part(walk, "CradleTop", CF(sx * 8.2, 3.45, 0), V3(5.6, 0.5, S.rimDepth + 2.6), pal.stone, { collide = true })
		part(walk, "CradleBolt", CF(sx * 8.2, 2.0, S.rimDepth / 2 + 1.05), V3(1.2, 1.2, 0.3), pal.brass)
		part(walk, "CradleBolt", CF(sx * 8.2, 2.0, -(S.rimDepth / 2 + 1.05)), V3(1.2, 1.2, 0.3), pal.brass)
		part(walk, "CradleSnow", CF(sx * 8.2, 3.85, 0), V3(5.4, 0.4, S.rimDepth + 2.3), pal.snow)
		for _, sz in { -1, 1 } do
			icicle(walk, Vector3.new(sx * 8.2 - 1.6, 3.2, sz * (S.rimDepth / 2 + 1.25)), 1.4, 0.45, pal)
			icicle(walk, Vector3.new(sx * 8.2 + 1.3, 3.2, sz * (S.rimDepth / 2 + 1.25)), 0.9, 0.4, pal)
		end
		crystals(walk, CF(sx * 11.6, -0.2, 6.2), 0.9, pal)
	end

	---------------------------------------------------------------- Zahnräder hinten / vorne
	local gears = model(root, "Gears")
	local back = -(S.rimDepth / 2 + 0.9)
	gear(gears, "GearBig", CF(-8.0, S.center + 8.0, back), 5.4, 1.2, pal, 18)
	gear(gears, "GearMid", CF(8.6, S.center + 8.6, back - 0.2), 3.8, 1.0, pal, -25.6)
	gear(gears, "GearSmall", CF(12.6, S.center + 3.0, back - 0.4), 2.4, 0.8, pal, 40)
	gear(gears, "GearFront", CF(-10.6, S.center + 7.6, S.rimDepth / 2 + 0.7), 2.6, 0.7, pal, -36)

	---------------------------------------------------------------- Krone: Bernstein-Kern und Knochen-Hörner
	local crown = model(root, "Crown")
	local top = S.center + S.rim + S.rimThick / 2
	part(crown, "CrownSeat", CF(0, top + 0.4, 0), V3(5.2, 1.6, 3.6), pal.copperDark, { shadow = true })
	part(crown, "CrownSeatTop", CF(0, top + 1.35, 0), V3(4.2, 0.4, 3.0), pal.brass)
	for k = 0, 3 do
		local a = k / 4 * TAU + rad(45)
		local px, pz = math.cos(a) * 1.6, math.sin(a) * 1.2
		part(crown, "Claw", CF(px, top + 2.6, pz) * ANG(-pz * 0.25, 0, px * 0.2), V3(0.55, 2.8, 0.55), pal.brassDark)
		ball(crown, "ClawTip", CF(px * 0.85, top + 4.0, pz * 0.85), 0.6, pal.brass)
	end
	-- Eis-Kristall (Energiequelle), dreht sich langsam
	local ac = CF(0, top + 4.6, 0)
	local amber = model(crown, "Crystal", ac)
	amber:SetAttribute("Spin", 20)
	amber:SetAttribute("Axis", "Y")
	local gem = part(amber, "CrystalCore", ac * ANG(0, rad(45), 0), V3(2.0, 5.4, 2.0), pal.amber, { mat = Enum.Material.Neon, tr = 0.05 })
	gem:SetAttribute("Swirl", true)
	part(amber, "CrystalShell", ac, V3(2.6, 4.6, 2.6), pal.ice, { tr = 0.45 })
	part(amber, "CrystalTop", ac * CF(0, 3.0, 0) * ANG(0, rad(45), 0) * ANG(rad(45), 0, 0), V3(1.4, 1.4, 1.4), pal.amberLight, { mat = Enum.Material.Neon })
	part(amber, "CrystalBottom", ac * CF(0, -2.8, 0) * ANG(0, rad(45), 0) * ANG(rad(45), 0, 0), V3(1.2, 1.2, 1.2), pal.amberLight, { mat = Enum.Material.Neon })
	for _, sx in { -1, 1 } do
		part(amber, "CrystalShard", ac * CF(sx * 1.7, -0.8, 0.3) * ANG(0, 0, rad(-30 * sx)), V3(0.9, 3.0, 0.9), pal.ice, { tr = 0.15 })
		part(amber, "CrystalShard", ac * CF(0.3 * sx, -1.0, sx * 1.4) * ANG(rad(28 * sx), 0, 0), V3(0.8, 2.4, 0.8), pal.amberLight, { tr = 0.15 })
	end
	part(crown, "CrownSnow", CF(0, top + 1.75, 0), V3(4.6, 0.45, 3.4), pal.snow)
	for k = -1, 1 do
		icicle(crown, Vector3.new(k * 1.9, top - 0.4, 1.85), 1.2 + math.abs(k) * 0.5, 0.45, pal)
	end
	local al = Instance.new("PointLight")
	al.Color = pal.amber
	al.Range = 18
	al.Brightness = 1.5
	al.Parent = gem
	-- Mammut-Stosszähne auf dem Ring: erst nach aussen, dann in weitem Bogen nach oben und innen
	for _, sx in { -1, 1 } do
		local a = rad(90 - sx * 36)
		local base = C * CF(math.cos(a) * (S.rim + 0.8), math.sin(a) * (S.rim + 0.8), 0) * ANG(0, 0, a - rad(90)) * ANG(0, 0, rad(-sx * 22))
		part(crown, "HornSocket", base * CF(0, 0.2, 0), V3(2.8, 1.3, 2.8), pal.copperDark)
		part(crown, "HornSocketRing", base * CF(0, 0.95, 0), V3(2.5, 0.4, 2.5), pal.brass)
		horn(crown, "Tusk", base * CF(0, 1.1, 0), 8, 12.5, 2.0, 0.65, sx * 11, pal)
	end
	-- Wimpel auf den Kesseln
	for _, sx in { -1, 1 } do
		local pole = CF(sx * S.tower, 20.6, 0)
		part(crown, "FlagPole", pole * CF(0, 1.6, 0), V3(0.25, 3.2, 0.25), pal.iron)
		part(crown, "Flag", pole * CF(sx * 0.95, 2.6, 0), V3(1.7, 1.1, 0.08), pal.banner)
	end

	---------------------------------------------------------------- Türme
	tower(root, -1, pal, S)
	tower(root, 1, pal, S)

	---------------------------------------------------------------- Boden: Leucht-Runen um den Steg
	local floor = model(root, "Floor")
	for i = 0, 15 do
		local a = i / 16 * TAU
		local px, pz = math.cos(a) * 14.2, math.sin(a) * 14.2
		if math.abs(px) > 6 or math.abs(pz) > 12 then
			local rune = part(floor, "FloorRune", CF(px, 0.08, pz) * ANG(0, -a, 0), V3(0.5, 0.12, 1.6), pal.amber, { mat = Enum.Material.Neon })
			rune:SetAttribute("Swirl", true)
		end
	end
	return root
end

return TimeMachineModel
