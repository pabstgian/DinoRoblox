--!strict
--[[
	Upscale/Feuer – Ausbau der Feuer-Drachenwelt (Vertrag: siehe Upscale).
	Thema: schwarzer Basalt, Drachenschmiede, Lava mit Kruste und Helligkeitsstufen (hellgelb = frisch, dunkelrot = kalt).
	Bestehende Teile werden nur umgefärbt (absolute Werte), neue Teile landen im Ordner "Upscale".
]]
local World = {}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad
local hex = Color3.fromHex

local IRON = hex("#2b2729")
local IRON2 = hex("#564c4a")
local BRONZE = hex("#c98436")
local BONE = hex("#cdb994")
local WHITE_BONE = hex("#efe2c4")
local BASALT = hex("#2c2628")
local CRUST = hex("#1f1718")

-- Neon wirkt heller und gelber als der Farbwert, darum sind die Stufen bewusst dunkel gewählt.
local HEAT = { hex("#541404"), hex("#8e2a07"), hex("#c2440b"), hex("#ec6616"), hex("#ffa02e"), hex("#ffd873") }

--- Lava-Farbe: 0 = fast kalt (dunkelrot), 1 = frisch (hellgelb).
local function heat(t: number): Color3
	local f = math.clamp(t, 0, 1) * (#HEAT - 1)
	local i = math.min(math.floor(f), #HEAT - 2)
	return HEAT[i + 1]:Lerp(HEAT[i + 2], f - i)
end

local NEON = { material = "Neon" }
local METAL = { material = "Metal" }
local ROCK = { material = "Basalt" }
local ROCK_SOLID = { material = "Basalt", collide = true }

local function each(folder: Instance?, name: string, fn: (BasePart) -> ())
	if folder == nil then
		return
	end
	for _, c in folder:GetChildren() do
		if c.Name == name and c:IsA("BasePart") then
			fn(c)
		end
	end
end

--- Kette von a nach b, hängt um `sag` durch; Glieder abwechselnd flach und hochkant.
local function chain(k: any, ctx: any, a: Vector3, b: Vector3, sag: number, n: number, w: number)
	local function at(t: number): Vector3
		return a:Lerp(b, t) - V3(0, sag * 4 * t * (1 - t), 0)
	end
	for i = 1, n do
		local p, q = at((i - 1) / n), at(i / n)
		local d = q - p
		local up = if math.abs(d.Unit.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
		local size = if i % 2 == 0 then V3(w, w * 0.34, d.Magnitude * 1.14) else V3(w * 0.34, w, d.Magnitude * 1.14)
		k.part(ctx, "Chain", CFrame.lookAt((p + q) / 2, q, up), size, if i % 2 == 0 then IRON2 else IRON, METAL)
	end
end

--[[
	Drachenschädel: cf = Mitte der Rückseite, Blick lokal -Z, s = Massstab (1 = etwa 7 breit, 13 tief).
	full = mit Unterkiefer, Wangen und allen Zähnen.
]]
local function skull(k: any, ctx: any, cf: CFrame, s: number, full: boolean, bone: Color3, horn: Color3, eye: Color3)
	local function p(name: string, lcf: CFrame, size: Vector3, color: Color3, opts: any?)
		k.part(ctx, name, cf * (CF(lcf.Position * s) * lcf.Rotation), size * s, color, opts)
	end
	local dark = k.tone(bone, -0.3)
	p("SkullHead", CF(0, 1, -3), V3(7.6, 5, 6), bone)
	p("SkullSnout", CF(0, -0.3, -7.8) * ANG(rad(-6), 0, 0), V3(5.2, 2.8, 5.4), k.tone(bone, 0.1))
	p("SkullNose", CF(0, 0.3, -10.6) * ANG(rad(-6), 0, 0), V3(4.4, 1.9, 1.5), bone)
	p("SkullCrest", CF(0, 4, -4.4) * ANG(rad(-10), 0, 0), V3(1.1, 2, 5), dark, { shape = "Wedge" })
	for _, sx in { -1, 1 } do
		p("SkullBrow", CF(sx * 2.4, 3.3, -5.6) * ANG(rad(-14), 0, sx * rad(20)), V3(3.4, 1.3, 3.8), dark)
		p("SkullSocket", CF(sx * 2.54, 1.7, -5.85), V3(2.4, 2, 0.6), CRUST)
		p("SkullEye", CF(sx * 2.5, 1.65, -6.1) * ANG(0, 0, sx * rad(22)), V3(1.6, 0.9, 0.5), eye, NEON)
		p("SkullTooth", CF(sx * 2.2, -2.5, -9.6), V3(0.8, 2.2, 0.9), WHITE_BONE, { shape = "Wedge" })
		-- Hörner: Hauptpaar steil nach oben, darunter kurze Stacheln (Kragen)
		local function at(x: number, y: number, z: number): Vector3
			return (cf * CF(V3(sx * x, y, z) * s)).Position
		end
		k.beam(ctx, "SkullHorn", at(2.8, 2.8, -2.4), at(4.6, 7, -1.5), 2 * s, horn)
		k.beam(ctx, "SkullHorn", at(4.5, 6.6, -1.6), at(5, 11.4, -3.2), 1.2 * s, k.tone(horn, 0.14))
		k.beam(ctx, "SkullSpike", at(3.2, 1.6, -2), at(7.4, 4.2, -2.2), 1.2 * s, horn)
		if full then
			k.beam(ctx, "SkullSpike", at(3.2, -1, -2), at(6.8, -1.6, -2.6), 1 * s, horn)
			p("SkullCheek", CF(sx * 3.5, -1.7, -3.6) * ANG(rad(-10), 0, -sx * rad(8)), V3(1.3, 3.6, 4.2), dark)
			p("SkullTooth", CF(sx * 2.3, -2.2, -7.6), V3(0.6, 1.5, 0.8), WHITE_BONE, { shape = "Wedge" })
			p("SkullNostril", CF(sx * 1.2, 0.6, -11.35) * ANG(0, 0, sx * rad(25)), V3(0.7, 0.9, 0.3), CRUST)
			p("SkullTooth", CF(sx * 1.7, -4.4, -9) * ANG(rad(-20), 0, 0), V3(0.6, 1.5, 0.7), WHITE_BONE, { shape = "Wedge" })
		end
	end
	if full then
		p("SkullJaw", CF(0, -4.5, -6.2) * ANG(rad(-20), 0, 0), V3(4.4, 1.2, 7.4), dark)
		p("SkullThroat", CF(0, -2.6, -4.6) * ANG(rad(-14), 0, 0), V3(3.6, 1.6, 4), heat(0.45), NEON)
	end
end

--- Flamme aus gedrehten Klötzen (ohne Partikel).
local function flame(k: any, ctx: any, cf: CFrame, s: number)
	k.part(ctx, "Flame", cf * CF(0, 0.9 * s, 0) * ANG(rad(35), rad(45), 0), V3(2, 2, 2) * s, heat(0.35), NEON)
	k.part(ctx, "Flame", cf * CF(0.2 * s, 2.3 * s, 0) * ANG(rad(50), rad(20), rad(20)), V3(1.5, 1.5, 1.5) * s, heat(0.55), NEON)
	k.part(ctx, "Flame", cf * CF(-0.1 * s, 3.6 * s, 0) * ANG(rad(40), rad(60), rad(10)), V3(0.8, 0.8, 0.8) * s, heat(0.8), NEON)
end

--- Krallenspur: drei schräge, glühende Kerben; cf = Mitte, Kerben liegen in der lokalen X/Z-Ebene.
local function claw(k: any, ctx: any, cf: CFrame, s: number, thick: number, color: Color3)
	for j = -1, 1 do
		k.part(ctx, "ClawSlash", cf * CF(j * 0.95 * s, 0, j * -0.25 * s) * ANG(0, rad(-14), 0), V3(0.42 * s, thick, (if j == 0 then 3.4 else 2.6) * s), color, NEON)
	end
end

local function embers(p: BasePart, rate: number, life: number, speed: number, size: number)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Glut"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(hex("#ffc45a"), hex("#e03008"))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(0.7, size * 0.7), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.8, 0.4), NumberSequenceKeypoint.new(1, 1) })
	e.LightEmission = 1
	e.Rate = rate
	e.Lifetime = NumberRange.new(life * 0.7, life)
	e.Speed = NumberRange.new(speed * 0.6, speed)
	e.SpreadAngle = Vector2.new(25, 25)
	e.Acceleration = V3(0.6, 0.8, 0.3)
	e.Parent = p
end

---------------------------------------------------------------------------
-- Lobby
---------------------------------------------------------------------------

-- Idee: Die Lava kommt aus zwei eisernen Drachenköpfen an der Rückwand, stürzt als Kaskade die Tribünen-Seiten hinab,
-- sammelt sich in Becken und fliesst in zwei Rinnen links und rechts am Portal vorbei zur Arena. Esse und Giesskran
-- speisen dieselben Rinnen. Über allem: Drachenschädel mit ausgebreiteten Schwingen.

local SLATE = hex("#3a3233")
local PAVER = hex("#82736e")
local PAVER_JOINT = hex("#241e1f")

--- Lokaler Bauplatz: Teil mit Mitte x,y,z und Grösse, alles im Massstab s.
local function frame(k: any, ctx: any, cf: CFrame, s: number): any
	return function(name: string, x: number, y: number, z: number, sx: number, sy: number, sz: number, c: Color3, o: any?): BasePart
		return k.part(ctx, name, cf * CF(x * s, y * s, z * s), V3(sx, sy, sz) * s, c, o)
	end
end

--- Dreieck im Raum (zwei Keile), Dicke th.
local function tri3(k: any, ctx: any, name: string, a: Vector3, b: Vector3, c: Vector3, th: number, color: Color3, opts: any?)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local h = math.abs(ab:Dot(up))
	local o = table.clone(opts or {})
	o.shape = "Wedge"
	k.part(ctx, name, CFrame.fromMatrix((a + b) / 2, right, up, back), V3(th, h, math.abs(ab:Dot(back))), color, o)
	k.part(ctx, name, CFrame.fromMatrix((a + c) / 2, -right, up, -back), V3(th, h, math.abs(ac:Dot(back))), color, o)
end

--[[
	Lavarinne entlang eines Linienzugs (Punkte in X/Z): Bett, heller Kern, Basaltbord mit Gehrung, Krustenschollen.
	t0 → t1 = Temperatur am Anfang und am Ende. skip(p) = true: dort keine Scholle (Brücken).
]]
local function channel(k: any, ctx: any, rng: any, pts: { Vector3 }, w: number, t0: number, t1: number, skip: ((Vector3) -> boolean)?)
	local n = #pts
	local dirs = {}
	for i = 1, n - 1 do
		dirs[i] = (pts[i + 1] - pts[i]).Unit
	end
	local function miter(i: number): Vector3
		local d1, d2 = dirs[math.max(i - 1, 1)], dirs[math.min(i, n - 1)]
		local n1, n2 = V3(-d1.Z, 0, d1.X), V3(-d2.Z, 0, d2.X)
		return (n1 + n2) / (1 + n1:Dot(n2))
	end
	local total, done = 0, 0
	for i = 1, n - 1 do
		total += (pts[i + 1] - pts[i]).Magnitude
	end
	local off = w / 2 + 0.45
	local count, wave = 0, 0
	for i = 1, n - 1 do
		local p, q = pts[i], pts[i + 1]
		local len = (q - p).Magnitude
		local cf = CFrame.lookAt((p + q) / 2, q)
		k.part(ctx, "LavaGutter", cf * CF(0, 0.1, 0), V3(w, 0.1, len), heat(0.3), NEON)
		if i > 1 then
			k.disc(ctx, "GutterJoint", p.X, p.Z, w, 0.02, 0.11, heat(0.3), NEON)
		end
		for _, s in { -1, 1 } do
			local a, b = p + miter(i) * off * s, q + miter(i + 1) * off * s
			k.part(ctx, "GutterCurb", CFrame.lookAt((a + b) / 2, b) * CF(0, 0.2, 0), V3(1, 0.42, (b - a).Magnitude + 0.35), BASALT, ROCK)
		end
		-- heller Kern (schlängelt)
		local steps = math.max(2, math.round(len / 9))
		local prev = p
		for j = 1, steps do
			local t = j / steps
			local side = if j == steps then 0 else (if (j + i) % 2 == 0 then 1 else -1)
			local at = p:Lerp(q, t) + V3(-dirs[i].Z, 0, dirs[i].X) * side * w * 0.17
			local T = t0 + (t1 - t0) * (done + len * t) / total
			wave += 1
			k.part(ctx, "GutterCore", CFrame.lookAt((prev + at) / 2, at) * CF(0, 0.18 + (wave % 2) * 0.05, 0), V3(w * 0.27, 0.1, (at - prev).Magnitude + 0.25), heat(T), NEON)
			prev = at
		end
		-- Krustenschollen, abwechselnd links und rechts
		for j = 1, math.floor(len / 10) do
			count += 1
			local at = p:Lerp(q, (j - 0.5) / math.floor(len / 10))
			if not (skip and skip(at)) then
				local side = if count % 2 == 0 then 1 else -1
				k.part(ctx, "GutterCrust", CFrame.lookAt(at, at + dirs[i]) * CF(side * w * 0.33, 0.18, 0) * ANG(0, rad(k.range(rng, -14, 14)), 0), V3(w * 0.34, 0.3, k.range(rng, 2.6, 4.4)), CRUST, ROCK)
			end
		end
		done += len
	end
end

--- Eisenrost über einer Nord-Süd-Rinne (Laufweg in X-Richtung, half = halbe Wegbreite).
local function grate(k: any, ctx: any, x: number, z: number, w: number, half: number)
	for _, s in { -1, 1 } do
		k.rect(ctx, "GutterGrateRail", x + s * (w / 2 + 0.5) - 0.65, x + s * (w / 2 + 0.5) + 0.65, z - half - 0.15, z + half + 0.15, 0.3, 0.56, IRON2, METAL)
	end
	local n = 6
	for i = 0, n do
		local bz = z - half + 0.5 + (half * 2 - 1) * i / n
		k.rect(ctx, "GutterGrate", x - w / 2 - 0.4, x + w / 2 + 0.4, bz - 0.5, bz + 0.5, 0.3, 0.5, IRON, METAL)
	end
end

--- Laufweg aus hellen Platten auf dunkler Fuge (zwei versetzte Reihen). alongX = Längsrichtung.
local function avenue(k: any, ctx: any, rng: any, x0: number, x1: number, z0: number, z1: number, alongX: boolean)
	k.rect(ctx, "AvenueBase", x0, x1, z0, z1, -0.3, 0.16, PAVER_JOINT, ROCK)
	local a0, a1 = if alongX then x0 else z0, if alongX then x1 else z1
	local b0, b1 = if alongX then z0 else x0, if alongX then z1 else x1
	local gap = 0.32
	local rows = 2
	local rw = (b1 - b0 - gap * (rows + 3)) / rows
	for r = 0, rows - 1 do
		local rb = b0 + gap * 2 + r * (rw + gap)
		local len = a1 - a0
		local count = math.max(1, math.round(len / 7))
		local step = len / count
		local cuts = { a0 }
		for i = 1, count do
			local c = a0 + step * (if r % 2 == 0 then i else i - 0.5)
			if c < a1 - 1 then
				table.insert(cuts, c)
			end
		end
		table.insert(cuts, a1)
		for i = 1, #cuts - 1 do
			local c0, c1 = cuts[i] + gap / 2, cuts[i + 1] - gap / 2
			local col = k.tone(PAVER, k.range(rng, -0.09, 0.05))
			if alongX then
				k.rect(ctx, "AvenuePaver", c0, c1, rb, rb + rw, 0, 0.25, col, ROCK)
			else
				k.rect(ctx, "AvenuePaver", rb, rb + rw, c0, c1, 0, 0.25, col, ROCK)
			end
		end
	end
end

--- Drei glühende Pfeile (wie die Kämpfer-Pfeile der Arena); yaw 0 zeigt nach -Z.
local function arrows(k: any, ctx: any, x: number, z: number, yaw: number)
	local cf = CF(x, 0.3, z) * ANG(0, rad(yaw), 0)
	for i = 0, 2 do
		for _, s in { -1, 1 } do
			k.part(ctx, "AvenueArrow", cf * CF(s * 1.05, 0, -i * 2.4) * ANG(0, s * rad(45), 0), V3(0.7, 0.14 + 0.06 * s, 3), heat(0.3 + i * 0.08), NEON)
		end
	end
end

--- Punkt auf der Tribünen-Seite: Radius r, Winkel a, Höhe y. Lokal -Z zeigt zum Platz.
local function onTribune(T: any, r: number, a: number, y: number): CFrame
	return CF(T.center.x + r * math.sin(a), y, T.center.z - r * math.cos(a)) * ANG(0, -a + math.pi, 0)
end

--- Lava-Kaskade über die Seitenblöcke der Tribüne: eiserner Drachenkopf, vier Stufen, Becken.
local function cascade(k: any, ctx: any, T: any, sx: number)
	local n = #T.tiers
	local w = 3.8
	local function angle(i: number): number
		local t = T.tiers[i]
		return sx * (T.halfAngle + 2.8 / ((t.front + t.back) / 2))
	end
	-- Speier an der Rückwand
	local topY = T.tiers[n].top + 3
	local h = onTribune(T, 206.5, angle(n), topY)
	k.part(ctx, "CascadePlate", h * CF(0, 11, 1.2), V3(13, 22, 1.6), SLATE, METAL)
	k.part(ctx, "CascadeHead", h * CF(0, 12.4, -2), V3(10, 9.4, 7), IRON2, METAL)
	k.part(ctx, "CascadeBrow", h * CF(0, 16.4, -4.6) * ANG(rad(16), 0, 0), V3(10.8, 1.8, 4), IRON, METAL)
	k.part(ctx, "CascadeSnout", h * CF(0, 11.6, -7.4), V3(6.6, 3.2, 5), IRON2, METAL)
	k.part(ctx, "CascadeJaw", h * CF(0, 7.2, -6), V3(6.6, 1.4, 7), IRON, METAL)
	k.part(ctx, "CascadeMaw", h * CF(0, 8.9, -6.2), V3(4.6, 2, 7.4), heat(0.6), NEON)
	for _, e in { -1, 1 } do
		k.part(ctx, "CascadeEye", h * CF(e * 2.9, 14.3, -5.65) * ANG(0, 0, e * rad(20)), V3(2.3, 1, 0.5), heat(0.75), NEON)
		k.part(ctx, "CascadeFang", h * CF(e * 2.5, 9, -9.4), V3(0.8, 2.2, 0.8), BRONZE, METAL)
		local a, b = (h * CF(e * 4, 16, -1.5)).Position, (h * CF(e * 7, 21.5, -2)).Position
		k.beam(ctx, "CascadeHorn", a, b, 1.9, BRONZE, METAL)
		k.beam(ctx, "CascadeHorn", b, (h * CF(e * 7.2, 26, -4.4)).Position, 1.2, k.tone(BRONZE, 0.15), METAL)
	end
	k.part(ctx, "CascadeFall", h * CF(0, 4.6, -10.2), V3(w, 9, 1), heat(0.58), NEON)
	k.part(ctx, "CascadeFallCore", h * CF(0, 4.6, -10.85), V3(1.5, 9, 0.4), heat(0.85), NEON)

	for i = n, 1, -1 do
		local t = T.tiers[i]
		local a = angle(i)
		local y = t.top + 3
		local lower = if i > 1 then T.tiers[i - 1].top + 3 else 0.9
		local hot = 0.28 + 0.08 * i
		local r0, r1 = t.front, if i == n then 206 else t.back
		local mid, len = (r0 + r1) / 2, r1 - r0
		local run = onTribune(T, mid, a, y)
		k.part(ctx, "CascadeRun", run * CF(0, 0.1, -0.4), V3(w, 0.4, len + 0.8), heat(hot), NEON)
		k.part(ctx, "CascadeRunCore", run * CF(sx * 0.3, 0.34, -0.4) * ANG(0, rad(sx * 1.4), 0), V3(1.3, 0.14, len + 0.6), heat(hot + 0.3), NEON)
		for _, e in { -1, 1 } do
			k.part(ctx, "CascadeCurb", run * CF(e * 2.5, 0.45, -0.2), V3(1.3, 1.2, len + 0.4), BASALT, ROCK)
			k.part(ctx, "CascadeLip", onTribune(T, r0, a, y) * CF(e * 2.55, 0.1, 0.1), V3(1.8, 2.4, 2.6), BRONZE, METAL)
			k.part(ctx, "CascadeSlag", run * CF(e * 1.5, 0.35, e * len * 0.2), V3(1.1, 0.5, 3.2), CRUST, ROCK)
		end
		-- Fall auf die nächste Stufe
		local drop = y + 0.22 - lower -- knapp unter dem Lauf, sonst flimmert die Kante
		local front = onTribune(T, r0, a, lower + drop / 2)
		k.part(ctx, "CascadeFall", front * CF(0, 0, -0.5), V3(w - 0.12, drop, 0.9), heat(hot - 0.03), NEON)
		k.part(ctx, "CascadeFallCore", front * CF(sx * -0.3, 0.04, -1), V3(1.3, drop + 0.08, 0.4), heat(hot + 0.28), NEON)
		if i > 1 then
			local s = onTribune(T, r0 - 2, angle(i - 1), lower).Position
			k.disc(ctx, "CascadeSplash", s.X, s.Z, 4, lower + 0.25, lower + 0.5, heat(0.72), NEON)
		end
	end

	-- Becken am Fuss: Drachenkrallen aus Basalt halten die Schale
	local a = angle(1)
	local c = onTribune(T, T.front - 7, a, 0)
	local p = c.Position
	k.disc(ctx, "BasinBowl", p.X, p.Z, 15, 0, 0.8, SLATE, ROCK_SOLID)
	local lava = k.disc(ctx, "BasinLava", p.X, p.Z, 12.2, 0.8, 0.9, heat(0.28), NEON)
	k.disc(ctx, "BasinCore", p.X, p.Z, 6.4, 0.9, 0.98, heat(0.5), NEON)
	local foot = onTribune(T, T.front - 2.4, a, 0).Position
	k.disc(ctx, "BasinSplash", foot.X, foot.Z, 4.6, 0.98, 1.12, heat(0.8), NEON)
	for _, deg in { -135, -90, -45, 45, 90, 135 } do
		local claw_ = c * ANG(0, rad(deg), 0)
		k.part(ctx, "BasinClaw", claw_ * CF(0, 0.7, -7.2), V3(2.6, 1.9, 2.4), BASALT, ROCK)
		k.part(ctx, "BasinClawTip", claw_ * CF(0, 1.45, -5.4) * ANG(0, math.pi, 0), V3(1.5, 0.9, 1.8), BRONZE, { material = "Metal", shape = "Wedge" })
	end
	k.light(lava, hex("#ff7a30"), 34, 1.5)
	embers(lava, 6, 3, 6, 0.6)
end

--- Drachenesse im Westen: Rücken an der Mauer, Blick nach Osten; der Abstich fliesst in die Westrinne.
local function forge(k: any, ctx: any, rng: any)
	local cz = -33
	local f = CF(-80.4, 0, cz) * ANG(0, rad(-90), 0)
	local s = 1.35
	local b = frame(k, ctx, f, s)
	b("ForgeBase", 0, 1.25, -0.5, 14, 2.5, 11, SLATE, ROCK_SOLID)
	b("ForgeBody", 0, 6.5, 0.5, 11.6, 8, 8, hex("#322b2d"), ROCK_SOLID)
	b("ForgeShoulder", 0, 11.5, 0.9, 9.6, 2.4, 7, SLATE, ROCK)
	b("ForgeBand", 0, 10.4, 0.5, 12.1, 0.8, 8.5, IRON2, METAL)
	b("ForgeBand", 0, 3, 0.5, 12.1, 0.8, 8.5, BRONZE, METAL)
	b("ForgeChimney", 0, 17.4, 1.6, 4.6, 10, 4.6, hex("#2a2426"), ROCK)
	b("ForgeChimneyBand", 0, 18.6, 1.6, 5.1, 0.7, 5.1, BRONZE, METAL)
	b("ForgeChimneyRim", 0, 22.4, 1.6, 5.6, 1, 5.6, IRON2, METAL)
	local glow = b("ForgeChimneyGlow", 0, 22.95, 1.6, 3.4, 0.3, 3.4, heat(0.5), NEON)
	embers(glow, 6, 3.5, 7, 0.7)
	b("ForgeMouth", 0, 6, -3.6, 7, 5.6, 0.6, CRUST)
	local fire = b("ForgeFire", 0, 5.2, -3.85, 5.6, 3.6, 0.5, heat(0.35), NEON)
	b("ForgeFire", 0, 4.4, -4.05, 4.2, 1.8, 0.5, heat(0.75), NEON)
	k.light(fire, hex("#ff7a30"), 30, 1.6)
	for _, i in { -1, 1 } do
		b("ForgeJamb", i * 3.9, 6, -3.9, 1.2, 6, 1.4, hex("#4a3f3d"), ROCK)
		-- Reisszähne im Ofenmaul
		k.part(ctx, "ForgeFang", f * CF(V3(i * 2.4, 7.9, -4.3) * s) * ANG(0, 0, math.pi), V3(1, 1.9, 0.9) * s, WHITE_BONE, { shape = "CornerWedge" })
	end
	b("ForgeLintel", 0, 9.3, -3.9, 9.4, 1.2, 1.6, IRON2, METAL)
	b("ForgeSpout", 0, 2.75, -5.2, 2.2, 0.5, 2.4, heat(0.6), NEON)
	b("ForgeSpoutFall", 0, 1.6, -6.35, 1.8, 2.6, 0.4, heat(0.5), NEON)
	b("ForgeMould", 0, 0.4, -7.6, 5, 0.8, 2.9, SLATE, ROCK)
	b("ForgeMouldLava", 0, 0.83, -7.6, 3.8, 0.15, 1.9, heat(0.4), NEON)
	skull(k, ctx, f * CF(V3(0, 13.1, -1.2) * s) * ANG(rad(-6), 0, 0), 0.86, true, BONE, hex("#4a3f3f"), heat(0.6))

	-- Amboss auf Basaltblock, glühende Klinge
	local a = CF(-63, 0, -22) * ANG(0, rad(-62), 0)
	local an = frame(k, ctx, a, 1.3)
	an("AnvilBlock", 0, 1.1, 0, 4, 2.2, 3.4, SLATE, ROCK_SOLID)
	an("AnvilFoot", 0, 2.5, 0, 3, 0.6, 2, IRON, METAL)
	an("AnvilWaist", 0, 3.1, 0, 1.8, 0.8, 1.3, IRON, METAL)
	an("AnvilTop", -0.3, 4, 0, 4.2, 1.1, 1.9, IRON2, METAL)
	k.part(ctx, "AnvilHorn", a * CF(V3(2.8, 4.05, 0) * 1.3) * ANG(0, rad(-90), 0) * ANG(0, 0, math.pi), V3(1.7, 1, 2) * 1.3, IRON2, { material = "Metal", shape = "Wedge" })
	k.part(ctx, "HotBlade", a * CF(V3(-0.4, 4.65, 0) * 1.3) * ANG(0, rad(12), 0), V3(4.6, 0.16, 0.7) * 1.3, heat(0.6), NEON)
	k.part(ctx, "HotBladeGrip", a * CF(V3(-3.4, 4.65, 0.65) * 1.3) * ANG(0, rad(12), 0), V3(1.6, 0.35, 0.4) * 1.3, IRON, METAL)
	return cz
end

--- Giesskran im Osten: Galgen, Kette, Schmelztiegel über der Giessgrube; fliesst in die Ostrinne.
local function crane(k: any, ctx: any): (number, number, number)
	local cx, cz = 82.5, -38
	k.rect(ctx, "CraneFoot", cx - 2.8, cx + 2.8, cz - 2.8, cz + 2.8, 0, 2, SLATE, ROCK_SOLID)
	k.rect(ctx, "CranePost", cx - 1.2, cx + 1.2, cz - 1.2, cz + 1.2, 2, 24, IRON, { material = "Metal", collide = true })
	k.rect(ctx, "CraneCollar", cx - 1.7, cx + 1.7, cz - 1.7, cz + 1.7, 12.4, 14, BRONZE, METAL)
	k.rect(ctx, "CraneArm", cx - 16.5, cx + 3, cz - 1.05, cz + 1.05, 22.2, 24.4, IRON2, METAL)
	k.rect(ctx, "CraneArmTip", cx - 17.4, cx - 15.8, cz - 1.4, cz + 1.4, 21.8, 24.8, BRONZE, METAL)
	k.beam(ctx, "CraneStrut", V3(cx - 0.8, 14, cz), V3(cx - 9, 22.4, cz), 1.3, IRON, METAL)
	local tx = cx - 14
	chain(k, ctx, V3(tx, 22.4, cz), V3(tx, 14.8, cz), 0, 6, 1.1)
	for _, e in { -1, 1 } do
		k.beam(ctx, "CrucibleBail", V3(tx, 15, cz), V3(tx, 10.9, cz + e * 3.6), 0.6, IRON, METAL)
	end
	k.disc(ctx, "Crucible", tx, cz, 6.8, 6.6, 11.4, IRON, METAL)
	k.disc(ctx, "CrucibleFoot", tx, cz, 5.2, 5.8, 6.6, IRON2, METAL)
	k.disc(ctx, "CrucibleRim", tx, cz, 7.7, 10.1, 11, BRONZE, METAL)
	local melt = k.disc(ctx, "CrucibleLava", tx, cz, 5.9, 11.4, 11.55, heat(0.7), NEON)
	k.light(melt, hex("#ff8a38"), 24, 1.3)
	k.part(ctx, "CruciblePour", CF(tx - 3.9, 5.6, cz), V3(0.6, 9.8, 1.2), heat(0.75), NEON)
	k.part(ctx, "CrucibleLip", CF(tx - 3.7, 10.8, cz), V3(1.8, 0.9, 2), BRONZE, METAL)
	k.disc(ctx, "CastingPit", tx, cz, 12, 0, 0.8, SLATE, ROCK)
	k.disc(ctx, "CastingPitLava", tx, cz, 9.6, 0.8, 0.88, heat(0.28), NEON)
	k.disc(ctx, "CastingPitCore", tx - 2, cz, 4.6, 0.88, 0.95, heat(0.6), NEON)
	return tx - 6, cz, tx
end

--- Knochenschwingen über der Rückwand, mittig am Schädel; brennende Flughaut-Ränder.
local function wings(k: any, ctx: any, back: (number, number, number) -> CFrame, R: number)
	local skin = { hex("#6b1a13"), hex("#571410"), hex("#7a2015"), hex("#4a110e") }
	for _, sx in { -1, 1 } do
		local function at(x: number, y: number, off: number): Vector3
			return back(math.deg(math.asin(sx * x / (R - off))), y, off).Position
		end
		-- Flügelplan: Schulter, Ellbogen, Handgelenk, vier Finger (Mitte, Spitze)
		local S, E, W = { 9, 70 }, { 25, 88 }, { 42, 104 }
		local fingers = { { { 76, 109 }, { 108, 96 } }, { { 70, 93 }, { 100, 73 } }, { { 58, 85 }, { 76, 64.5 } }, { { 45, 83 }, { 49, 64.5 } } }
		local function m(p: { number }): Vector3
			return at(p[1], p[2], 4.4)
		end
		local function mix(a: { number }, b: { number }, t: number): { number }
			return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t }
		end
		local function b(name: string, p: { number }, q: { number }, w: number, col: Color3)
			k.beam(ctx, name, at(p[1], p[2], 5.6), at(q[1], q[2], 5.6), w, col)
		end
		b("WingBone", S, E, 4.6, BONE)
		b("WingBone", E, W, 3.8, k.tone(BONE, 0.06))
		for _, j in { { S, 5.4 }, { E, 5.6 }, { W, 5.2 } } do
			k.part(ctx, "WingJoint", CF(at(j[1][1], j[1][2], 5.6)) * ANG(0, 0, rad(45)), V3(j[2], j[2], j[2]), k.tone(BONE, -0.14))
		end
		k.beam(ctx, "WingClaw", at(W[1], W[2] + 1, 5.8), at(W[1] - 4, W[2] + 11, 8), 2.2, hex("#4a3f3f"))
		for i, f in fingers do
			b("WingFinger", W, f[1], 2.7, BONE)
			b("WingFinger", f[1], f[2], 1.8, k.tone(BONE, 0.08))
		end
		local function edge(p: { number }, q: { number })
			k.beam(ctx, "WingEdge", at(p[1], p[2], 4.5), at(q[1], q[2], 4.5), 1, heat(0.3), NEON)
		end
		for i = 1, #fingers - 1 do
			local a, c = fingers[i], fingers[i + 1]
			local e = mix(mix(a[2], c[2], 0.5), W, 0.2)
			tri3(k, ctx, "WingSkin", m(W), m(a[1]), m(c[1]), 0.7, skin[i])
			tri3(k, ctx, "WingSkin", m(a[1]), m(a[2]), m(e), 0.7, skin[i])
			tri3(k, ctx, "WingSkin", m(a[1]), m(e), m(c[1]), 0.7, skin[i])
			tri3(k, ctx, "WingSkin", m(c[1]), m(e), m(c[2]), 0.7, skin[i])
			edge(a[2], e)
			edge(e, c[2])
		end
		local last = fingers[#fingers]
		local e = { 29, 72 }
		tri3(k, ctx, "WingSkin", m(W), m(last[1]), m(E), 0.7, skin[4])
		tri3(k, ctx, "WingSkin", m(E), m(last[1]), m(e), 0.7, skin[4])
		tri3(k, ctx, "WingSkin", m(last[1]), m(last[2]), m(e), 0.7, skin[4])
		tri3(k, ctx, "WingSkin", m(E), m(e), m(S), 0.7, skin[4])
		edge(last[2], e)
		edge(e, S)
	end
end

function World.lobby(k: any, ctx: any, env: any)
	local rng = env.rng
	local folder: Instance = env.folder
	local T = env.layout.tribune

	-- Bestand: Boden dunkel wie in der Arena, Kanten und Lava abstufen
	local plaza = folder:FindFirstChild("Plaza")
	for _, name in { "Plaza", "Forecourt" } do
		each(plaza, name, function(p)
			p.Color = hex("#564b4a")
		end)
	end
	each(plaza, "PortalField", function(p)
		p.Material = Enum.Material.Basalt
		p.Color = hex("#3d3437")
	end)
	each(plaza, "PortalFieldDiamond", function(p)
		p.Material = Enum.Material.Metal
		p.Color = BRONZE
	end)
	each(plaza, "PlazaLine", function(p)
		p.Color = hex("#332b2c")
	end)
	local tribune = folder:FindFirstChild("Tribune")
	-- Die Leuchtkante der Tribüne liegt genau in der Stufenfront (flimmert): eigene Kante davor
	each(tribune, "TribuneTrim", function(p)
		p.Color = hex("#b84a0e")
		local cf = ctx.origin:ToObjectSpace(p.CFrame)
		k.part(ctx, "TierLip", cf * CF(0, 0.06, 0.15), p.Size + V3(0, 0.1, 0.3), IRON2, METAL)
		k.part(ctx, "TierGlow", cf * CF(0, 0.02, 0.24), V3(p.Size.X, 0.5, p.Size.Z + 0.3), heat(0.3), NEON)
	end)
	local deco = folder:FindFirstChild("Deco")
	-- Die alten Zickzack-Risse sind erkaltet; die Rinnen ordnen den Platz
	each(deco, "LavaCrack", function(p)
		p.Material = Enum.Material.Basalt
		p.Color = hex("#453b3b")
	end)
	each(deco, "LavaStream", function(p)
		p.Color = heat(0.45)
	end)
	each(deco, "Lavafall", function(p)
		p.Color = heat(0.38)
	end)
	local island = folder:FindFirstChild("Island")
	each(island, "LavaCrack", function(p)
		p.Color = heat(0.32)
	end)
	each(island, "LavaDrip", function(p)
		p.Color = heat(0.18)
	end)

	-- Schmiede-Siegel um das Portal: Eisenrahmen, Glutfuge, Nieten, Runen
	for _, q in { { -28.2, 28.2, -28.2, -26.4 }, { -28.2, 28.2, 26.4, 28.2 }, { -28.2, -26.4, -26.4, 26.4 }, { 26.4, 28.2, -26.4, 26.4 } } do
		k.rect(ctx, "SealFrame", q[1], q[2], q[3], q[4], 0.05, 0.3, IRON2, METAL)
	end
	for _, q in { { -25.8, 25.8, -25.8, -25.3 }, { -25.8, 25.8, 25.3, 25.8 }, { -25.8, -25.3, -25.3, 25.3 }, { 25.3, 25.8, -25.3, 25.3 } } do
		k.rect(ctx, "SealGlow", q[1], q[2], q[3], q[4], 0.05, 0.26, heat(0.3), NEON)
	end
	for _, q in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		k.disc(ctx, "SealRivet", q[1] * 27.3, q[2] * 27.3, 3.4, 0.3, 0.48, BRONZE, METAL)
		claw(k, ctx, CF(q[1] * 19.8, 0.2, q[2] * 19.8) * ANG(0, math.atan2(q[1], q[2]), 0), 1.7, 0.1, heat(0.42))
	end

	-- Laufwege: Portal zu Eiern und Treppen, Fusion, Park, Glaswand, Arena-Platte, Bestenlisten
	avenue(k, ctx, rng, 41, 62.5, -5.5, 5.5, true)
	avenue(k, ctx, rng, 28.5, 35, -5.5, 5.5, true)
	avenue(k, ctx, rng, -93.6, -41, -5.5, 5.5, true)
	avenue(k, ctx, rng, -35, -28.5, -5.5, 5.5, true)
	avenue(k, ctx, rng, -7, 7, -58, -28.5, false)
	avenue(k, ctx, rng, -24, 24, -66, -58.1, true)
	avenue(k, ctx, rng, -7, 7, 28.5, 48, false)
	avenue(k, ctx, rng, 7.1, 33, 29.8, 36.4, true)
	avenue(k, ctx, rng, -56, -7.1, 29.8, 36.4, true)
	arrows(k, ctx, 46, 0, -90)
	arrows(k, ctx, -46, 0, 90)
	arrows(k, ctx, 21, 33.1, -90)
	arrows(k, ctx, -21, 33.1, 90)

	-- Lava-Lauf: Kaskaden, Rinnen, Esse und Giesskran als Zuflüsse
	local w = 3.2
	local a1 = T.halfAngle + 2.8 / ((T.tiers[1].front + T.tiers[1].back) / 2)
	local start = onTribune(T, T.front - 14, a1, 0).Position
	local bend = V3(38, 0, -20)
	local function bridge(p: Vector3): boolean
		return math.abs(p.Z) < 8
	end
	local forgeZ = forge(k, ctx, rng)
	local pitX, pitZ = crane(k, ctx)
	for _, sx in { -1, 1 } do
		cascade(k, ctx, T, sx)
		local p0, p1, p2 = V3(sx * start.X, 0, start.Z), V3(sx * bend.X, 0, bend.Z), V3(sx * 38, 0, 12)
		channel(k, ctx, rng, { p0, p1, p2 }, w, 0.72, 0.5, bridge)
		grate(k, ctx, sx * 38, 0, w, 5.5)
		k.disc(ctx, "GutterBasin", sx * 38, 15.5, 9.4, 0.02, 0.44, BASALT, ROCK)
		k.disc(ctx, "GutterBasinLava", sx * 38, 15.5, 7.2, 0.44, 0.5, heat(0.24), NEON)
		k.disc(ctx, "GutterBasinCore", sx * 38, 15.5, 3.4, 0.5, 0.56, heat(0.6), NEON)
		-- Zufluss aus Esse (West) und Giessgrube (Ost)
		local fz = if sx < 0 then forgeZ else pitZ
		local from = if sx < 0 then -68.3 else pitX
		local to = sx * (math.abs(p0.X) + (math.abs(p1.X) - math.abs(p0.X)) * (fz - p0.Z) / (p1.Z - p0.Z))
		channel(k, ctx, rng, { V3(from, 0, fz), V3(to + sx * 2.7, 0, fz) }, 2.4, 0.6, 0.6)
		k.rect(ctx, "GutterInlet", math.min(to + sx * 1, to + sx * 3), math.max(to + sx * 1, to + sx * 3), fz - 1.3, fz + 1.3, 0.02, 0.48, heat(0.42), NEON)
	end

	-- Mauerkronen: Deckplatten und Basaltzähne
	local n, walls = 0, 0
	each(plaza, "PlazaWall", function(p)
		local cf = ctx.origin:ToObjectSpace(p.CFrame)
		walls += 1
		k.part(ctx, "WallCoping", cf * CF(0, 2.3 + (walls % 3) * 0.07, 0), V3(p.Size.X + 0.8, 0.7, p.Size.Z + 0.8), hex("#5d5150"), ROCK)
		local alongX = p.Size.X > p.Size.Z
		local len = math.max(p.Size.X, p.Size.Z)
		local count = math.floor(len / 12)
		for i = 1, count do
			n += 1
			local s = len * ((i - 0.5) / count - 0.5)
			local at = if alongX then CF(s, 2.6, 0) else CF(0, 2.6, s)
			local h = if n % 3 == 0 then 3.6 else 2.2
			k.part(ctx, "WallTooth", cf * at * CF(0, h / 2, 0) * ANG(0, rad(90 * (n % 4)), 0), V3(2, h, 2), BASALT, { material = "Basalt", shape = "CornerWedge" })
		end
	end)

	-- Tribünen-Rückwand: Pfeiler mit Glutrunen, in der Mitte der Drache (Schädel, Ketten, Schwingen)
	local R = 208.6
	local function back(a: number, y: number, off: number): CFrame
		local t = rad(a)
		return CF((R - off) * math.sin(t), y, 28 - (R - off) * math.cos(t)) * ANG(0, -t + math.pi, 0)
	end
	for _, a in { -34.5, -25.5, -17, -8.5, 8.5, 17, 25.5, 34.5 } do
		local cf = back(a, 49, 0.6)
		k.part(ctx, "BackPillar", cf, V3(4, 29, 2.4), hex("#352d2f"), ROCK)
		k.part(ctx, "BackPillarBand", cf * CF(0, -9, 0), V3(4.7, 1.6, 3.1), IRON2, METAL)
		k.part(ctx, "BackPillarBand", cf * CF(0, 9, 0), V3(4.7, 1.6, 3.1), IRON2, METAL)
		k.part(ctx, "BackPillarHead", cf * CF(0, 16.4, -0.3), V3(5.6, 3.2, 4.4), hex("#473c3c"), ROCK)
		claw(k, ctx, cf * CF(0, 1, -1.25) * ANG(rad(-90), 0, 0), 1.15, 0.16, heat(0.42))
	end
	local head = back(0, 74, 2)
	k.part(ctx, "SkullPlate", head * CF(0, -2, 0.6), V3(25, 22, 3), hex("#352d2f"), ROCK)
	k.part(ctx, "SkullPlateBand", head * CF(0, -13, 0.4), V3(27, 2, 3.8), BRONZE, METAL)
	skull(k, ctx, head * CF(0, 0, -0.8) * ANG(rad(-12), 0, 0), 2.3, true, BONE, hex("#4a3f3f"), heat(0.6))
	wings(k, ctx, back, R)

	-- Glut über dem Platz
	local field = k.part(ctx, "EmberField", CF(0, 1.5, -20), V3(150, 0.2, 90), WHITE_BONE, { transparency = 1 })
	embers(field, 8, 7, 4, 0.5)
end

---------------------------------------------------------------------------
-- Arena
---------------------------------------------------------------------------

local FLOOR = -40

local function volcano(k: any, ctx: any, boden: Instance, rng: any)
	local vz = 336
	local top, bottom = hex("#a54022"), hex("#40312e")
	local function rockColor(y: number): Color3
		local t = math.clamp((y - FLOOR) / 74, 0, 1)
		return bottom:Lerp(top, t ^ 1.8)
	end
	local function at(aDeg: number, r: number, y: number): CFrame
		local a = rad(aDeg)
		return CF(r * math.sin(a), y, vz - r * math.cos(a)) * ANG(0, -a, 0)
	end
	local y0 = ctx.origin.Y
	for _, name in { "VolcanoRock", "VolcanoRim" } do
		each(boden, name, function(p)
			p.Color = rockColor(p.Position.Y - y0)
		end)
	end
	each(boden, "VolcanoStream", function(p)
		p.Color = heat(0.08 + 0.5 * math.clamp((p.Position.Y - y0 - FLOOR) / 70, 0, 1))
	end)

	-- Flanken zwischen den Lavafällen: schräge Felsplatten, nach oben schmaler und heisser
	local rings = 6
	local tilt = 25
	for n, ridge in { -152, -112, -68, -23, 23, 68, 112, 152 } do
		local hidden = math.abs(ridge) > 140
		for i = 0, rings - 1 do
			if not (hidden and i < 3) then
				local lift = if n % 2 == 0 then 4.5 else 0 -- versetzt, sonst entstehen Ringe
				local y = FLOOR + 5 + i * 11.6 + lift + k.range(rng, -1.5, 1.5)
				local r = 45.5 - (y - FLOOR - 5) * 0.47
				local half = r * math.tan(rad(21)) - (4.4 - i * 0.35)
				local col = rockColor(y)
				local chunks = if half > 8 then 2 else 1
				for c = 1, chunks do
					local off = if chunks == 1 then 0 else (c - 1.5) * half
					local w = if chunks == 1 then half * 2 else half * 1.15
					local cf = at(ridge, r - 3.6 + k.range(rng, -1.2, 0.8), y) * CF(off, 0, 0)
						* ANG(rad(tilt + k.range(rng, -5, 5)), rad(k.range(rng, -9, 9) - off * 1.1), rad(k.range(rng, -8, 8)))
					k.part(ctx, "VolcanoCrag", cf, V3(w, k.range(rng, 14, 18), 8), k.tone(col, k.range(rng, -0.14, 0.06)), ROCK)
				end
			end
		end
	end

	-- Lavabahnen: schräge, unregelmässige Zungen über den Stufen, darauf Krustenschollen
	for s, a in { -88, -47, 0, 47, 88 } do
		local segs = 5
		local pr, py, pw = 12.5, 32.5, 4
		for i = 1, segs do
			local t = i / segs
			local r = 12.5 + 31.5 * t
			local y = 32.5 - 72 * t
			local w = 4 + 4.4 * t + k.range(rng, -0.6, 0.6)
			local da = k.range(rng, -6, 6) * (1 - t * 0.6)
			local p = at(a, pr + 1.6, py + 0.8).Position
			local q = at(a + (if i == segs then 0 else da), r + 1.6, y + 0.8).Position
			local out = at(a, 1, 0).LookVector
			local cf = CFrame.lookAt((p + q) / 2, q, out) * CF(0, (i % 2) * 0.08, 0)
			local len = (q - p).Magnitude
			k.part(ctx, "LavaTongue", cf, V3((w + pw) / 2, 0.8, len + 0.8), heat(0.62 - 0.5 * t), NEON)
			if math.abs(a) < 60 then
				k.part(ctx, "LavaTongueCore", cf * CF(0, 0.5, 0) * ANG(0, rad(k.range(rng, -7, 7)), 0), V3((w + pw) * (0.27 - 0.1 * t), 0.4, len + 1), heat(0.95 - 0.5 * t), NEON)
			end
			if i >= 2 and math.abs(a) < 60 then
				local side = if i % 4 < 2 then 1 else -1
				k.part(ctx, "LavaSlag", cf * CF(side * w * 0.34, 0.5, k.range(rng, -2, 2)) * ANG(0, rad(k.range(rng, -25, 25)), 0), V3(w * 0.34, 1, k.range(rng, 4, 7)), CRUST:Lerp(hex("#5a2016"), 1 - t), ROCK)
			end
			pr, py, pw = r, y, w
		end
	end

	-- Kraterrand: gezackt, oben glühend
	for i = 1, 7 do
		local a = i * 51.4 + k.range(rng, -8, 8)
		local h = k.range(rng, 6, 11)
		k.part(ctx, "CraterFang", at(a, 11.5, 32 + h / 2) * ANG(rad(8), rad(k.range(rng, -25, 25)), 0), V3(7, h, 5), hex("#8c3a1e"):Lerp(hex("#5c2417"), k.range(rng, 0, 1)), { material = "Basalt", shape = "Wedge" })
	end

	-- Schlackenhalde am Fuss
	for _, a in { -72, -36, -14, 14, 36, 72 } do
		local s = k.range(rng, 5, 8.5)
		k.part(ctx, "SlagRock", at(a, 45.5, FLOOR + s * 0.22) * ANG(rad(k.range(rng, -25, 25)), rad(k.range(rng, 0, 90)), rad(k.range(rng, -25, 25))), V3(s, s * 0.75, s * 0.85), k.tone(BASALT, k.range(rng, -0.1, 0.12)), ROCK)
	end
	each(boden, "LavaPuddle", function(p)
		p.Color = heat(0.12)
		local l = ctx.origin:ToObjectSpace(p.CFrame).Position
		k.disc(ctx, "PuddleCore", l.X, l.Z, 10, FLOOR + 0.35, FLOOR + 0.42, heat(0.34), NEON)
	end)

	-- Rauch und Funken
	local vent = k.part(ctx, "CraterVent", CF(0, 37, vz), V3(10, 0.4, 10), WHITE_BONE, { transparency = 1 })
	embers(vent, 8, 5, 16, 1.6)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Rauch"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(hex("#8a3a20"), hex("#2a2426"))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 6), NumberSequenceKeypoint.new(1, 20) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.5, 0.75), NumberSequenceKeypoint.new(1, 1) })
	smoke.Rate = 3
	smoke.Lifetime = NumberRange.new(6, 8)
	smoke.Speed = NumberRange.new(7, 9)
	smoke.RotSpeed = NumberRange.new(-12, 12)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.SpreadAngle = Vector2.new(10, 10)
	smoke.Parent = vent
end

local function floor(k: any, ctx: any, boden: Instance)
	each(boden, "MidRing", function(p)
		p.Material = Enum.Material.Metal
		p.Color = BRONZE
	end)
	each(boden, "FighterRing", function(p)
		p.Material = Enum.Material.Metal
		p.Color = BRONZE
	end)
	each(boden, "MidRingGlow", function(p)
		p.Color = heat(0.35)
	end)
	each(boden, "FighterArrow", function(p)
		p.Color = heat(0.3)
	end)
	each(boden, "MidDisc", function(p)
		p.Color = hex("#4d4345")
	end)
	each(boden, "ClawPad", function(p)
		p.Color = heat(0.3)
	end)
	each(boden, "ClawMark", function(p)
		p.Color = heat(0.34)
	end)
	each(boden, "PerchTrim", function(p)
		p.Color = heat(0.3)
	end)
	each(boden, "JumpStoneGlow", function(p)
		p.Color = heat(0.35)
	end)
	k.disc(ctx, "ClawCore", 0, 236, 9, -39.7, -39.59, heat(0.62), NEON)

	-- Risse: nahe der Mitte heiss, aussen kalt; verbrannter Rand darunter
	each(boden, "LavaCrack", function(p)
		local t = math.clamp((p.Size.X - 0.9) / 1.2, 0, 1)
		p.Color = heat(0.08 + 0.36 * t)
		local cf = ctx.origin:ToObjectSpace(p.CFrame)
		if t > 0.15 then
			k.part(ctx, "CrackScorch", cf * CF(0, -0.07, 0), V3(p.Size.X * 2 + 1.4, 0.16, p.Size.Z + 0.6), hex("#2a1f1e"))
		end
		if t > 0.7 then
			k.part(ctx, "CrackCore", cf * CF(0, 0.16, 0), V3(p.Size.X * 0.34, 0.06, p.Size.Z - 1), heat(0.75), NEON)
		end
	end)

end

local function pools(k: any, ctx: any, boden: Instance, rng: any)
	each(boden, "LavaPool", function(p)
		p.Color = heat(0.1)
	end)
	each(boden, "LavaCrust", function(p)
		p.Color = CRUST
	end)
	each(boden, "LavaRim", function(p)
		p.Color = hex("#362e30")
	end)
	for _, sx in { -1, 1 } do
		local x = sx * 174
		-- heisse Strömung: breit und rot, darin schmal und hell
		local prev = V3(x + sx * 8, -38.3, 193)
		for i = 1, 4 do
			local q = V3(x + (if i % 2 == 0 then 6 else -6) * sx, -38.3, 193 + i * 15.4)
			local cf = CFrame.lookAt((prev + q) / 2, q)
			local len = (q - prev).Magnitude
			k.part(ctx, "PoolFlow", cf, V3(7, 0.1, len + 3.5), heat(0.28), NEON)
			k.part(ctx, "PoolFlowCore", cf * CF(0, 0.07, 0), V3(2.2, 0.08, len + 1), heat(0.6), NEON)
			prev = q
		end
		-- Lavafälle aus Eisenmäulern links und rechts vom Tor (Tormitte z 218.2; ausserhalb der Torpfosten, der Bogen bleibt frei)
		for _, z in { 194, 242.4 } do
			local w = CF(sx * 198.6, 0, z) * ANG(0, sx * rad(90), 0)
			k.part(ctx, "SpoutCollar", w * CF(0, 8, -2), V3(9, 9, 6), IRON2, METAL)
			for _, e in { -1, 1 } do
				-- Augen und Hörner: der Speier ist ein eiserner Drachenkopf
				k.part(ctx, "SpoutEye", w * CF(e * 2.7, 10.2, -5.1) * ANG(0, 0, e * rad(22)), V3(2, 0.9, 0.5), heat(0.75), NEON)
				k.beam(ctx, "SpoutHorn", (w * CF(e * 3.4, 12, -2.5)).Position, (w * CF(e * 5.6, 18, -3.5)).Position, 1.5, BRONZE, METAL)
			end
			k.part(ctx, "SpoutLip", w * CF(0, 5, -6), V3(6.6, 1.4, 7), IRON, METAL)
			k.part(ctx, "SpoutLava", w * CF(0, 6.4, -6), V3(4.4, 1.6, 7.6), heat(0.5), NEON)
			for i = 0, 1 do
				k.part(ctx, "SpoutFall", w * CF(0, 6.6 - 22.4 * (i + 0.5), -10 - i * 0.2), V3(4.4 + i * 0.9, 22.8, 1.1 + i * 0.2), heat(0.5 - i * 0.1), NEON)
			end
			k.part(ctx, "SpoutCore", w * CF(sx * 0.5, -10, -10.7), V3(1.5, 32, 0.5), heat(0.78), NEON)
			k.disc(ctx, "SpoutSplash", sx * 186, z, 6.8, -38.35, -38.04, heat(0.55), NEON)
		end
	end
end

local function walls(k: any, ctx: any, folder: Instance)
	local w = folder:FindFirstChild("Walls")
	each(folder:FindFirstChild("Deco"), "WallLava", function(p)
		p.Color = heat(0.22)
	end)
	-- Eisenbeschläge an den Pfeilern
	each(w, "WallPillar", function(p)
		if p.Size.Y > 60 and p.Position.Z - ctx.origin.Z > 130 then
			local cf = ctx.origin:ToObjectSpace(p.CFrame)
			k.part(ctx, "PillarBand", CF(cf.X, 12, cf.Z) * cf.Rotation, V3(5, 3.4, 3.6), BRONZE, METAL)
		end
	end)
	-- Schädel-Fackeln in den freien Feldern der Südmauer, Ketten zu den Pfeilern
	for _, x in { -100, 100 } do
		local cf = CF(x, 20, 378.6)
		k.part(ctx, "TorchPlate", cf * CF(0, 0.6, -0.3), V3(17, 15, 1.6), hex("#3a3133"), METAL)
		skull(k, ctx, cf * CF(0, 0, -0.9), 1.5, true, BONE, hex("#4a3f3f"), heat(0.6))
		for _, sx in { -1, 1 } do
			chain(k, ctx, V3(x + sx * 8, 26, 377), V3(x + sx * 16.4, 36, 376), 2.5, 4, 1.6)
			-- Feuerschale links und rechts
			k.part(ctx, "TorchArm", CF(x + sx * 11.5, 5, 375.6), V3(1.4, 1.4, 6), IRON2, METAL)
			k.disc(ctx, "TorchBowl", x + sx * 11.5, 372.6, 5.4, 5.4, 7.4, IRON2, METAL)
			flame(k, ctx, CF(x + sx * 11.5, 7, 372.6), 1.6)
		end
		k.light(k.part(ctx, "TorchLight", CF(x, 12, 366), V3(0.4, 0.4, 0.4), WHITE_BONE, { transparency = 1 }), hex("#ff8038"), 44, 1.4)
	end
	-- grosser Schädel unter der Glaswand (Blickfang für die Kampf-Kamera)
	local g = CF(0, -15, 69.2) * ANG(0, math.pi, 0)
	k.part(ctx, "GlassPlate", g * CF(0, -0.5, -0.6), V3(24, 21, 2.4), hex("#3a3133"), METAL)
	skull(k, ctx, g * CF(0, -1, -1.8) * ANG(rad(12), 0, 0), 1.6, true, BONE, hex("#4a3f3f"), heat(0.6))
	for _, sx in { -1, 1 } do
		chain(k, ctx, V3(sx * 11, -8, 72), V3(sx * 40, -5, 72.4), 7, 7, 2)
	end
end

function World.arena(k: any, ctx: any, env: any)
	local folder: Instance = env.folder
	local boden = folder:FindFirstChild("Boden") :: Instance
	volcano(k, ctx, boden, env.rng)
	floor(k, ctx, boden)
	pools(k, ctx, boden, env.rng)
	walls(k, ctx, folder)
	local field = k.part(ctx, "EmberField", CF(0, -38, 230), V3(260, 0.2, 200), WHITE_BONE, { transparency = 1 })
	embers(field, 8, 9, 6, 0.5)
end

-- Blender-Modelle (ServerStorage.MapModels.Hero), gesetzt von Upscale.Hero.
-- cf und s wie beim alten skull(); das Modell ist für s = 1.5 gebaut und auf seine Kastenmitte verschoben.
local OLD_SKULL = { "SkullHead", "SkullSnout", "SkullNose", "SkullCrest", "SkullBrow", "SkullSocket", "SkullEye", "SkullTooth", "SkullHorn", "SkullSpike", "SkullCheek", "SkullNostril", "SkullJaw", "SkullThroat" }
local function heroSkull(cf: CFrame, s: number): any
	local f = s / 1.5
	return { model = "FeuerSchaedel", cf = cf * CFrame.new(0, -11.441 * f, -8.899 * f), scale = f, replace = OLD_SKULL, radius = 40 }
end
World.heroes = {
	lobby = {
		heroSkull(CFrame.new(0, 74, -177.8) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.rad(-12), 0, 0), 2.3),
		heroSkull(CFrame.new(-78.8, 17.7, -33) * CFrame.Angles(0, math.rad(-90), 0) * CFrame.Angles(math.rad(-6), 0, 0), 0.86),
	},
	arena = {
		heroSkull(CFrame.new(-100, 20, 377.7), 1.5), heroSkull(CFrame.new(100, 20, 377.7), 1.5),
		heroSkull(CFrame.new(0, -16, 71) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.rad(12), 0, 0), 1.6),
	},
}

return World
