--!strict
--[[
	Upscale/Trias – Ausbau der ersten Welt (19.12.2026, Runde 2, Vertrag: siehe Upscale).
	Thema: Ausgrabung im roten Canyon. Leitlinie: türkise Wasser-Intarsien in Kupferrinnen ordnen Boden und Wände.

	lobby  Plattenboden, Wasser-Intarsien vom Platzrand zum Portal, Fossil-Medaillons, Dino-Statuen, Feuerschalen,
	       Beete, Canyon-Schichten mit Fossil-Reliefs an den Arena-Mauern neben der Glaswand, Grabung, Tafelberge
	arena  Mosaik mit Riesen-Ammonit, Rinnen-Figur um Mitte und Kämpfer-Plätze, Canyon-Schichten an allen Mauern,
	       Fossil-Fries, Fossilwand (Riesen-Skelett) mit Gerüsten und Grabungsfeldern, zwei Wasserfälle mit Oasen,
	       Tor-Rahmen, Tafelberge und Felsbogen als Horizont hinter den Tribünen
	Boden-Auflagen der Arena liegen höchstens 0.3 über dem Sand. Alles ohne Kollision ausser Statuen-Sockel und Beeten.
]]
local World = {}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad
local TAU = math.pi * 2
local hex = Color3.fromHex

local CREAM = hex("#F3DDB0")
local SAND = hex("#E6BD84")
local OCHRE = hex("#D9954F")
local TERRA = hex("#BE5B35")
local DEEP = hex("#7E3A25")
local BONE = hex("#FBF0D6")
local BONE2 = hex("#E6D2A8")
local GREEN = hex("#7FA23C")
local GREEN2 = hex("#A8BC4A")
local AMBER = hex("#FFB24A")
local GLOW = hex("#FF7F1A") -- Neon wirkt heller, darum kräftigeres Orange
local WOOD = hex("#94613A")
local TEAL = hex("#3FCFC6")

local ROCK = { material = "Sandstone" }
local FLAT = { material = "SmoothPlastic" }
local TILE = { material = "Concrete" }
local SOLID = { material = "Sandstone", collide = true, shadow = true }
local NEON = { material = "Neon" }
local PLANK = { material = "WoodPlanks" }

---------------------------------------------------------------------------
-- Gemeinsame Bauteile
---------------------------------------------------------------------------

--- Bestehende Teile umfärben: styles[Name] = { colors = {...} (abwechselnd), material? }. Nur absolute Werte.
local function restyle(folder: Instance, styles: { [string]: any })
	local seen: { [string]: number } = {}
	for _, d in folder:GetDescendants() do
		local st = styles[d.Name]
		if st and d:IsA("BasePart") then
			local i = (seen[d.Name] or 0) + 1
			seen[d.Name] = i
			local colors = st.colors
			d.Color = colors[(i - 1) % #colors + 1]
			if st.material then
				d.Material = st.material
			end
		end
	end
end

--- Ammonit als Relief: cf = Mitte, lokal Y = nach aussen, Dicke h, n Glieder abwechselnd hoch (kein Flimmern).
local function ammonite(k: any, ctx: any, cf: CFrame, R: number, h: number, n: number, c1: Color3, c2: Color3)
	local turns = 2.15
	for i = 0, n - 1 do
		local t = (i + 0.5) / n
		local a = t * turns * TAU
		local r = R * 0.8 * 0.13 ^ (1 - t)
		local w = r * 0.52
		local L = r * (turns * TAU / n) * 1.3 + w * 0.12
		local hh = if i % 2 == 0 then h else h * 0.6
		k.part(ctx, "Ammonite", cf * ANG(0, -a, 0) * CF(r, hh / 2, 0), V3(w, hh, L), if i % 2 == 0 then c1 else c2, FLAT)
	end
end

--- Dreizehiger Fussabdruck: lokal -Z = vorne, lokal Y = nach aussen. s = Länge.
local function claw(k: any, ctx: any, cf: CFrame, s: number, h: number, color: Color3, fine: boolean?)
	k.part(ctx, "Claw", cf * CF(0, h / 2, s * 0.26) * ANG(0, 0, rad(90)), V3(h, s * 0.42, s * 0.42), color, { shape = "Cylinder" })
	for i = -1, 1 do
		local f = cf * CF(0, 0, s * 0.2) * ANG(0, rad(-34 * i), 0)
		local L = if i == 0 then s * 0.62 else s * 0.52
		k.part(ctx, "Claw", f * CF(0, h * 0.4, -L / 2), V3(s * 0.15, h * 0.8, L), color, FLAT)
		if fine then
			k.part(ctx, "Claw", f * CF(0, h * 0.3, -L) * ANG(0, rad(45), 0), V3(s * 0.15, h * 0.6, s * 0.15), color, FLAT)
		end
	end
end

--- Palmfarn-Wedel als Relief (lokal -Z = oben am Blatt).
local function frond(k: any, ctx: any, cf: CFrame, s: number, h: number, color: Color3)
	k.part(ctx, "Frond", cf * CF(0, h * 0.4, 0), V3(s * 0.06, h * 0.8, s), color, FLAT)
	for i = 0, 3 do
		local L = s * (0.36 - 0.055 * i)
		for _, sx in { -1, 1 } do
			local f = cf * CF(0, h * 0.5, s * (0.3 - 0.2 * i)) * ANG(0, sx * rad(-52), 0)
			k.part(ctx, "Frond", f * CF(0, 0, -L / 2), V3(s * 0.085, h, L), color, FLAT)
		end
	end
end

local COPPER = hex("#D97B3C")
local COPPER2 = hex("#A9552A")
local WATER = hex("#1FB9B0")
local WATER2 = hex("#12857F")
local WATERLINE = hex("#1C8F86") -- Neon, wirkt viel heller als der Farbwert
local RED = hex("#A8452B")
local RED2 = hex("#8A3422")
local DARK = hex("#5E2519")

local CLAY = { material = "Concrete" }
local METAL = { material = "Metal" }
local WOODM = { material = "Wood" }

local STRATA = { DARK, RED2, RED, hex("#C2613A"), hex("#D98A4E") }

--- Unregelmässiges, immer konvexes Vieleck (Ecken auf einem Kreis). Seite 1 steht genau quer zur Richtung `face`.
local function outline(k: any, n: number, rng: any, face: number?): { number }
	local a0 = face or k.range(rng, 0, TAU)
	local step = TAU / n
	local list = {}
	for i = 1, n do
		local a = a0 + (i - 0.5) * step
		if not (face and (i == 1 or i == n)) then
			a += k.range(rng, -0.24, 0.24) * step
		end
		list[i] = a
	end
	return list
end

--- Vieleckige Felsplatte y0..y1 mit Radius r um (x, z).
local function slab(k: any, ctx: any, name: string, angles: { number }, x: number, z: number, r: number, y0: number, y1: number, color: Color3, opts: any?)
	local poly = {}
	for i, a in angles do
		poly[i] = V3(x + math.cos(a) * r, 0, z + math.sin(a) * r)
	end
	k.fill(ctx, name, poly, y0, y1, color, opts or CLAY)
end

--- Tafelberg: Geröllfuss, dicke rote Lagen, dazwischen helle Bänder als Vorsprung, breiter Hut. r = Radius unten.
local function mesa(k: any, ctx: any, x: number, y: number, z: number, r: number, h: number, n: number, rng: any, taper: number)
	local angles = outline(k, 7, rng)
	slab(k, ctx, "MesaFoot", angles, x, z, r * 1.28, y, y + h * 0.1, STRATA[1])
	local y0 = y + h * 0.1
	local unit = h * 0.9 / (n + (n - 1) * 0.16)
	for i = 1, n do
		local rr = r * (1 - taper * ((i - 1) / math.max(n - 1, 1)) ^ 1.4) * (if i == n then 1.08 elseif i % 2 == 0 then 0.91 else 1)
		slab(k, ctx, "Mesa", angles, x, z, rr, y0, y0 + unit, STRATA[math.min(i + 1, #STRATA)])
		y0 += unit
		if i < n then
			slab(k, ctx, "MesaBand", angles, x, z, rr * 1.05, y0 - 0.05, y0 + unit * 0.16, if i % 2 == 1 then CREAM else SAND, FLAT)
			y0 += unit * 0.16
		end
	end
end

local function boulder(k: any, ctx: any, x: number, y: number, z: number, s: number, rng: any, color: Color3)
	k.part(ctx, "Boulder", CF(x, y + s * 0.28, z) * ANG(rad(k.range(rng, -14, 14)), k.range(rng, 0, TAU), rad(k.range(rng, -14, 14))), V3(s, s * 0.7, s * 0.8), color, ROCK)
end

--- Baum aus ServerStorage.MapModels.Trees (Fuss auf y, Höhe h). mid = einfache Stufe für die Ferne.
local function tree(ctx: any, kind: string, x: number, y: number, z: number, h: number, yaw: number, mid: boolean?)
	local maps = game:GetService("ServerStorage"):FindFirstChild("MapModels")
	local lib = maps and maps:FindFirstChild("Trees")
	local lod = lib and lib:FindFirstChild("LOD")
	local template = if mid then lod and lod:FindFirstChild(kind .. "_Mid") else lib and lib:FindFirstChild(kind)
	if template == nil or not template:IsA("Model") then
		return
	end
	local copy = template:Clone()
	copy.Name = "Baum"
	copy:ScaleTo(copy:GetScale() * h / (if kind == "Baum_Trias" then 30 else 41))
	copy:PivotTo(ctx.origin * CF(x, y - 0.4, z) * ANG(0, yaw, 0))
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			ctx.counter.n += 1
		end
	end
	copy.Parent = ctx.parent
end

--[[
	Wasser-Intarsie: Rinne von Punkt zu Punkt ({x, z} je Punkt) auf Höhe y, w = Breite des Wassers. Dunkles Bett,
	Wasser, leuchtender Faden, zwei Kupferkanten. Höchstens 0.25 hoch.
]]
local function canal(k: any, ctx: any, y: number, w: number, pts: { { number } }, closed: boolean?)
	local n = #pts
	for i = 1, (if closed then n else n - 1) do
		local p, q = pts[i], pts[i % n + 1]
		local a, b = V3(p[1], y, p[2]), V3(q[1], y, q[2])
		local f = CFrame.lookAt((a + b) / 2, b)
		local L = (b - a).Magnitude
		local e = w * 0.22
		k.part(ctx, "CanalBed", f * CF(0, 0.04, 0), V3(w + e * 2 + 0.5, 0.08, L + w + e * 2), DARK, FLAT)
		k.part(ctx, "CanalWater", f * CF(0, 0.065, 0), V3(w, 0.13, L + w), WATER, FLAT)
		k.part(ctx, "CanalGlow", f * CF(0, 0.09, 0), V3(w * 0.2, 0.18, L + w * 0.2), WATERLINE, NEON)
		for _, s in { -1, 1 } do
			k.part(ctx, "CanalRim", f * CF(s * (w / 2 + e / 2), 0.095, 0), V3(e, 0.19, L), COPPER, METAL)
		end
	end
	-- Kupferkappen decken die Ecken
	for i, p in pts do
		if closed or (i > 1 and i < n) then
			k.disc(ctx, "CanalCap", p[1], p[2], w * 1.75, y, y + 0.2, COPPER, METAL)
			k.disc(ctx, "CanalCapGem", p[1], p[2], w * 0.95, y, y + 0.245, WATERLINE, NEON)
		end
	end
end

--- Rinnen-Bogen um (cx, cz), Radius r, Winkel a0..a1 in Grad (0 = Osten, 90 = Süden).
local function canalArc(k: any, ctx: any, y: number, w: number, cx: number, cz: number, r: number, a0: number, a1: number, n: number)
	local e = w * 0.22
	for i = 0, n - 1 do
		local a = rad(a0 + (a1 - a0) * (i + 0.5) / n)
		local L = r * rad(math.abs(a1 - a0) / n)
		local f = CF(cx, y, cz) * ANG(0, -a, 0)
		local grow = L / r -- aussen länger als innen
		k.part(ctx, "CanalBed", f * CF(r, 0.04, 0), V3(w + e * 2 + 0.5, 0.08, L + grow * w), DARK, FLAT)
		k.part(ctx, "CanalWater", f * CF(r, 0.065, 0), V3(w, 0.13, L + grow * w / 2), WATER, FLAT)
		k.part(ctx, "CanalGlow", f * CF(r, 0.09, 0), V3(w * 0.2, 0.18, L + grow * 0.2), WATERLINE, NEON)
		k.part(ctx, "CanalRim", f * CF(r - w / 2 - e / 2, 0.095, 0), V3(e, 0.19, L), COPPER, METAL)
		k.part(ctx, "CanalRim", f * CF(r + w / 2 + e / 2, 0.095, 0), V3(e, 0.19, L + grow * (w / 2 + e)), COPPER, METAL)
	end
end

--- Reliefs für den Fries: cf = Mitte, lokal X = quer, lokal -Z = oben am Bild, lokal Y = nach aussen, s = Höhe.
local function trilobite(k: any, ctx: any, cf: CFrame, s: number, h: number, fine: boolean?)
	local n = if fine then 11 else 7
	-- Kopfschild mit Wangenstacheln
	k.part(ctx, "Trilobite", cf * CF(0, h / 2, -s * 0.27) * ANG(0, 0, rad(90)), V3(h, s * 0.46, s * 0.68), BONE, { shape = "Cylinder" })
	k.part(ctx, "Trilobite", cf * CF(0, h * 0.75, -s * 0.31) * ANG(0, 0, rad(90)), V3(h * 1.5, s * 0.27, s * 0.22), BONE2, { shape = "Cylinder" })
	for _, sx in { -1, 1 } do
		k.part(ctx, "TrilobiteSpine", cf * CF(sx * s * 0.335, h * 0.45, -s * 0.06) * ANG(0, sx * rad(7), 0), V3(s * 0.05, h * 0.9, s * 0.42), BONE, FLAT)
		k.part(ctx, "TrilobiteEye", cf * CF(sx * s * 0.2, h * 1.05, -s * 0.28) * ANG(0, sx * rad(-16), 0), V3(s * 0.05, h * 0.5, s * 0.13), COPPER2, FLAT)
		-- Rippenplatten, nach hinten geneigt und kürzer
		for i = 0, n - 1 do
			local t = i / (n - 1)
			local L = s * (0.3 - 0.19 * t ^ 1.5)
			local z = s * (-0.07 + 0.52 * t)
			k.part(ctx, "TrilobiteRib", cf * CF(sx * s * 0.05, h * 0.4, z) * ANG(0, -sx * rad(10 + 26 * t), 0) * CF(sx * L / 2, 0, 0), V3(L, h * 0.8, s * 0.4 / n), if i % 2 == 0 then BONE else BONE2, FLAT)
		end
	end
	for i = 0, n - 1 do
		local t = i / (n - 1)
		k.part(ctx, "TrilobiteAxis", cf * CF(0, h * 0.7, s * (-0.07 + 0.52 * t)), V3(s * (0.16 - 0.08 * t), h * 1.4, s * 0.42 / n), if i % 2 == 0 then BONE2 else BONE, FLAT)
	end
end

--- Meeres-Saurier in Seitenlage (Wirbelsäule als Welle, vier Paddel).
local function swimmer(k: any, ctx: any, cf: CFrame, L: number, h: number, flip: number)
	local n = 15
	local function at(t: number): Vector3
		return V3((t - 0.5) * L * flip, 0, -math.sin(t * math.pi * 1.7 - 0.5) * L * 0.1)
	end
	for i = 0, n - 1 do
		local t = (i + 0.5) / n
		local p, q = cf * at(t - 0.4 / n), cf * at(t + 0.4 / n)
		local w = L * (0.042 + 0.055 * math.max(0, math.sin(math.clamp((t - 0.12) * 1.35, 0, 1) * math.pi)))
		k.part(ctx, "Swimmer", CFrame.lookAt((p + q) / 2, q, cf.UpVector) * CF(0, h * 0.4, 0), V3(w, h * 0.8, (q - p).Magnitude), if i % 2 == 0 then BONE else BONE2, FLAT)
		if i >= 4 and i <= 9 then
			local r = L * (0.15 - math.abs(i - 6.5) * 0.018)
			k.part(ctx, "SwimmerRib", cf * CF(at(t)) * ANG(0, rad(16) * flip, 0) * CF(0, h * 0.3, r / 2), V3(L * 0.024, h * 0.6, r), BONE, FLAT)
		end
	end
	local head = cf * CF(at(1.03)) * ANG(0, rad(-8) * flip, 0)
	k.part(ctx, "SwimmerSkull", head * CF(0, h * 0.55, 0), V3(L * 0.13, h * 1.1, L * 0.1), BONE, FLAT)
	k.part(ctx, "SwimmerSkull", head * CF(L * 0.1 * flip, h * 0.4, L * 0.012), V3(L * 0.12, h * 0.8, L * 0.055), BONE2, FLAT)
	k.part(ctx, "SwimmerEye", head * CF(L * 0.01 * flip, h * 1.1, -L * 0.008), V3(L * 0.035, h * 0.3, L * 0.035), DARK, FLAT)
	for _, q in { { 0.36, 24 }, { 0.68, 30 } } do
		local b = cf * CF(at(q[1])) * ANG(0, rad(-q[2]) * flip, 0)
		k.part(ctx, "SwimmerPaddle", b * CF(0, h * 0.75, L * 0.1), V3(L * 0.05, h * 0.7, L * 0.2), BONE, FLAT)
		k.part(ctx, "SwimmerPaddle", b * CF(-L * 0.012 * flip, h * 0.7, L * 0.2), V3(L * 0.07, h * 0.6, L * 0.08), BONE2, FLAT)
	end
end

local function mist(p: BasePart, color: Color3, size: number, rate: number, speed: number, life: number, alpha: number)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Dunst"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(color)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.5), NumberSequenceKeypoint.new(1, size) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, alpha), NumberSequenceKeypoint.new(1, 1) })
	e.Rate = rate
	e.Lifetime = NumberRange.new(life * 0.7, life)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(40, 40)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-10, 10)
	e.LightInfluence = 1
	e.Parent = p
end

--- Agave: spitze Blätter im Kranz.
local function agave(k: any, ctx: any, x: number, y: number, z: number, s: number, rng: any)
	local a0 = k.range(rng, 0, TAU)
	for i = 1, 6 do
		local f = CF(x, y, z) * ANG(0, a0 + i / 6 * TAU, 0) * ANG(rad(if i % 2 == 0 then 52 else 34), 0, 0)
		k.part(ctx, "Agave", f * CF(0, 0, -s * 0.5), V3(s * 0.2, s * 0.3, s), if i % 2 == 0 then GREEN2 else GREEN, { shape = "Wedge" })
	end
end

--- Feuerschale aus Stein mit kantiger Neon-Flamme (keine Partikel). Rückgabe: Flammen-Kern (für ein Licht).
local function flameBowl(k: any, ctx: any, x: number, y: number, z: number, s: number): BasePart
	k.disc(ctx, "BowlStem", x, z, s * 1.2, y, y + s * 1.9, OCHRE, ROCK)
	k.disc(ctx, "BowlRim", x, z, s * 2.3, y + s * 1.9, y + s * 2.6, TERRA, ROCK)
	k.part(ctx, "BowlFlame", CF(x, y + s * 3.1, z) * ANG(0, rad(25), 0) * ANG(rad(54.7), 0, 0) * ANG(0, 0, rad(45)), V3(s * 1.05, s * 1.05, s * 1.05), hex("#FF6A1E"), NEON)
	return k.part(ctx, "BowlFlameCore", CF(x, y + s * 3.7, z) * ANG(0, rad(70), 0) * ANG(rad(54.7), 0, 0) * ANG(0, 0, rad(45)), V3(s * 0.75, s * 0.75, s * 0.75), hex("#FFA63A"), NEON)
end

---------------------------------------------------------------------------
-- Lobby
---------------------------------------------------------------------------

local function plazaTiles(k: any, ctx: any, rng: any)
	local tones = { hex("#F0D9AB"), hex("#E9CC98"), hex("#F4E0B8"), hex("#E5C18C") }
	local cols, rows = 12, 8
	local sx, sz = 83.4 * 2 / cols, 53.4 * 2 / rows
	local last = 0
	for i = 0, cols - 1 do
		for j = 0, rows - 1 do
			local x, z = -83.4 + (i + 0.5) * sx, -53.4 + (j + 0.5) * sz
			local inField = math.abs(x) < 27 and math.abs(z) < 26
			local corner = math.abs(x) + sx / 2 + z + sz / 2 > 113
			local idx = math.floor(k.range(rng, 0, 3.999)) + 1
			if idx == last then
				idx = idx % 4 + 1
			end
			last = idx
			if not inField and not corner then
				k.rect(ctx, "PlazaTile", x - sx / 2 + 0.28, x + sx / 2 - 0.28, z - sz / 2 + 0.28, z + sz / 2 - 0.28, 0, 0.055, tones[idx], TILE)
			end
		end
	end
	-- Dreiecke an den abgeschrägten Vorder-Ecken
	for _, s in { -1, 1 } do
		k.tri(ctx, "PlazaTile", V3(s * 69.8, 0, 27), V3(s * 83.8, 0, 27), V3(s * 69.8, 0, 41), 0, 0.055, tones[1], TILE)
		k.tri(ctx, "PlazaTile", V3(s * 55.9, 0, 40.4), V3(s * 69.9, 0, 40.4), V3(s * 55.9, 0, 54.4), 0, 0.055, tones[2], TILE)
	end
	for i = 1, cols - 1 do
		for j = 1, rows - 1 do
			local x, z = -83.4 + i * sx, -53.4 + j * sz
			local onPath = math.abs(x) < 6 or math.abs(z) < 6
			local inField = math.abs(x) < 30 and math.abs(z) < 30
			local corner = math.abs(x) + z > 108
			local machine = x > 54 and math.abs(z) < 28
			if not onPath and not inField and not corner and not machine and (i + j) % 2 == 0 then
				k.part(ctx, "PlazaDiamond", CF(x, 0.055, z) * ANG(0, rad(45), 0), V3(3.2, 0.11, 3.2), COPPER, METAL)
			end
		end
	end
end

local function medallion(k: any, ctx: any, x: number, z: number, r: number)
	k.disc(ctx, "Medallion", x, z, r * 2, 0, 0.16, DEEP, FLAT)
	k.disc(ctx, "Medallion", x, z, r * 1.86, 0, 0.22, OCHRE, ROCK)
	k.disc(ctx, "Medallion", x, z, r * 1.62, 0, 0.28, hex("#8F4A2E"), ROCK)
end

--- Sandstein-Dino (schlanker Raubsaurier der Trias) auf Sockel. cf = Mitte am Boden, Blick lokal -Z.
local function dinoStatue(k: any, ctx: any, cf: CFrame, s: number)
	local function p(name: string, l: CFrame, size: Vector3, col: Color3, opts: any?)
		return k.part(ctx, name, cf * (CF(l.Position * s) * l.Rotation), size * s, col, opts or ROCK)
	end
	local function bone(a: Vector3, b: Vector3, w: number, hh: number, col: Color3)
		local A, B = cf * (a * s), cf * (b * s)
		k.part(ctx, "Statue", CFrame.lookAt((A + B) / 2, B, cf.UpVector), V3(w * s, hh * s, (b - a).Magnitude * s * 1.08), col, ROCK)
	end
	local c1, c2, c3 = hex("#E9B877"), hex("#D39A5A"), TERRA
	p("StatueBase", CF(0, 0.5, 0), V3(10, 1, 15), DEEP, SOLID)
	p("StatueBase", CF(0, 1.6, 0), V3(8.4, 1.3, 13.2), hex("#C98252"), SOLID)
	p("StatueBase", CF(0, 2.4, 0), V3(9, 0.4, 13.8), CREAM, SOLID)
	-- Rumpf, Bauch, Hals, Kopf
	bone(V3(0, 9.0, 3.2), V3(0, 9.6, -0.6), 3.4, 3.8, c1)
	bone(V3(0, 9.6, -0.4), V3(0, 10.4, -3.6), 2.9, 3.1, c1)
	bone(V3(0, 8.1, -0.2), V3(0, 9.2, -3.2), 2.3, 1.4, CREAM)
	bone(V3(0, 10.6, -3.2), V3(0, 13.4, -5.0), 1.9, 2.0, c1)
	bone(V3(0, 13.0, -4.9), V3(0, 15.6, -5.2), 1.6, 1.7, c1)
	p("Statue", CF(0, 16.2, -6.2), V3(2.3, 2.0, 2.8), c1)
	p("Statue", CF(0, 16.1, -8.7), V3(1.6, 1.4, 2.8), c2)
	p("Statue", CF(0, 14.9, -7.6) * ANG(rad(-14), 0, 0), V3(1.4, 0.5, 3.6), c2)
	for _, sx in { -1, 1 } do
		p("StatueEye", CF(sx * 1.1, 16.6, -6.8), V3(0.6, 0.6, 0.6), GLOW, { shape = "Ball", material = "Neon" })
		local z0 = sx * 1.1
		bone(V3(sx * 1.9, 9.2, 1.6), V3(sx * 2.0, 6.2, 0.2 + z0), 1.6, 2.7, c2)
		bone(V3(sx * 2.0, 6.5, 0.1 + z0), V3(sx * 2.0, 4.0, 1.9 + z0), 1.1, 1.3, c1)
		bone(V3(sx * 2.0, 4.1, 1.9 + z0), V3(sx * 2.0, 2.7, 0.9 + z0), 0.9, 0.9, c2)
		p("Statue", CF(sx * 2.0, 2.85, -0.1 + z0), V3(1.6, 0.6, 2.8), c1)
		bone(V3(sx * 1.6, 9.2, -3.2), V3(sx * 1.8, 7.6, -4.0), 0.7, 0.8, c2)
		bone(V3(sx * 1.8, 7.7, -3.9), V3(sx * 1.7, 7.4, -5.3), 0.5, 0.5, c1)
	end
	-- Schwanz, Rücken-Streifen
	bone(V3(0, 9.4, 3.0), V3(0, 9.9, 6.2), 2.2, 2.5, c1)
	bone(V3(0, 9.8, 6.0), V3(0, 10.6, 9.4), 1.5, 1.7, c2)
	bone(V3(0, 10.5, 9.2), V3(0, 11.8, 12.6), 0.9, 1.0, c1)
	for i = 0, 4 do
		local z = 4.6 - i * 1.9
		p("StatueStripe", CF(0, 11.1 + (if i > 2 then (i - 2) * 0.35 else 0) - (if i == 0 then 0.35 else 0), z), V3(2.4 - math.abs(i - 2) * 0.25, 0.6, 0.8), c3)
	end
end

--- Gemeisseltes Feld auf der Innenseite der Mauer.
local function wallPanel(k: any, ctx: any, x: number, z: number, outX: number, outZ: number, w: number)
	local f = CFrame.lookAt(V3(x, 1.65, z), V3(x + outX, 1.65, z + outZ))
	k.part(ctx, "WallField", f * CF(0, 0, -0.1), V3(w, 2.1, 0.3), CREAM, ROCK)
	k.part(ctx, "WallField", f * CF(0, 0, -0.2), V3(w - 0.8, 1.4, 0.4), hex("#A9502F"), ROCK)
	for i = -1, 1 do
		k.part(ctx, "WallField", f * CF(i * w * 0.28, 0, -0.3) * ANG(0, 0, rad(45)), V3(0.8, 0.8, 0.45), AMBER, FLAT)
	end
end

--- Grabungsstelle: Sandgrube, halb vergrabenes Gerippe mit Schädel, Kiste mit Laterne, Schaufel.
local function digSite(k: any, ctx: any, x: number, z: number, rng: any)
	local R = 7.2
	k.disc(ctx, "DigPit", x, z, R * 2, 0, 0.3, hex("#B97C48"), { material = "Sand" })
	k.disc(ctx, "DigPit", x, z, R * 1.6, 0, 0.42, hex("#D9A366"), { material = "Sand" })
	for i = 1, 11 do
		local a = i / 11 * TAU
		k.part(ctx, "DigStone", CF(x + math.cos(a) * R, 0.35, z + math.sin(a) * R) * ANG(0, -a + k.range(rng, -0.25, 0.25), 0), V3(1.5, k.range(rng, 0.8, 1.4), 3.4), if i % 2 == 0 then TERRA else hex("#C98252"), ROCK)
	end
	local f = CF(x, 0.35, z) * ANG(0, rad(52), 0)
	for i = 0, 6 do
		k.part(ctx, "DigBone", f * CF(0, 0.55 + math.sin(i / 6 * math.pi) * 0.5, 4.6 - i * 1.15) * ANG(0, 0, rad(45)), V3(0.75, 0.75, 0.8), if i % 2 == 0 then BONE else BONE2, FLAT)
	end
	for i = 0, 3 do
		local s = 1 - math.abs(i - 1.5) * 0.16
		for _, sx in { -1, 1 } do
			local base = f * CF(0, 0.9, 3 - i * 1.15)
			k.part(ctx, "DigBone", base * CF(sx * s, 0.35, 0) * ANG(0, 0, sx * rad(14)), V3(1.9 * s, 0.35, 0.42), BONE, FLAT)
			k.part(ctx, "DigBone", base * CF(sx * 1.95 * s, -0.25, 0) * ANG(0, 0, sx * rad(-72)), V3(1.6 * s, 0.35, 0.42), BONE2, FLAT)
		end
	end
	local h = f * CF(0, 1.1, -4.2) * ANG(rad(8), rad(-14), 0)
	k.part(ctx, "DigSkull", h, V3(2.3, 1.7, 2.2), BONE, FLAT)
	k.part(ctx, "DigSkull", h * CF(0, -0.15, -1.8), V3(1.6, 1.15, 1.9), BONE, FLAT)
	k.part(ctx, "DigSkull", h * CF(0, 0.75, 0.9) * ANG(rad(-25), 0, 0), V3(2.7, 0.5, 1.3), BONE2, FLAT)
	for _, sx in { -1, 1 } do
		k.part(ctx, "DigSkullEye", h * CF(sx * 0.95, 0.25, -0.45), V3(0.55, 0.65, 0.75), hex("#4A2A1C"), FLAT)
		k.part(ctx, "DigTooth", h * CF(sx * 0.55, -0.85, -2.3), V3(0.3, 0.55, 0.3), BONE, FLAT)
	end
	k.part(ctx, "DigCrate", CF(x + 1.4, 1.45, z + 5.1) * ANG(0, rad(20), 0), V3(2.4, 2.1, 2.4), WOOD, PLANK)
	k.part(ctx, "DigCrateBand", CF(x + 1.4, 1.45, z + 5.1) * ANG(0, rad(20), 0), V3(2.55, 0.4, 2.55), hex("#5B3A26"), FLAT)
	k.part(ctx, "DigLamp", CF(x + 1.4, 3.05, z + 5.1), V3(0.9, 1.1, 0.9), GLOW, NEON)
	k.rod(ctx, "DigShovel", V3(x - 4.4, 0.3, z + 2.8), V3(x - 5, 4.4, z + 3.4), 0.3, WOOD)
	k.part(ctx, "DigShovel", CF(x - 4.4, 0.7, z + 2.8) * ANG(0, rad(40), rad(8)), V3(1.1, 1.4, 0.25), hex("#6E7180"), { material = "Metal" })
end

--- Wasserlinien der Lobby: vier Winkel um das Portal-Feld, Arme zu den Medaillons, zur Westmauer und zur Grabung.
local function lobbyWater(k: any, ctx: any)
	local y, w, e = 0.06, 1.5, 30.6
	for _, s in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		canal(k, ctx, y, w, { { s[1] * 8.5, s[2] * e }, { s[1] * e, s[2] * e }, { s[1] * e, s[2] * 8.5 } })
		k.disc(ctx, "CanalEnd", s[1] * 8.5, s[2] * e, 3.4, 0, 0.34, COPPER, METAL)
		k.disc(ctx, "CanalEnd", s[1] * e, s[2] * 8.5, 3.4, 0, 0.34, COPPER, METAL)
	end
	canal(k, ctx, y, w, { { -32.5, -26.7 }, { -46.2, -26.7 } })
	canal(k, ctx, y, w, { { -65, -26.7 }, { -81.8, -26.7 } })
	canal(k, ctx, y, w, { { 32.5, -35.6 }, { 43.4, -35.6 } })
	canal(k, ctx, y, w, { { 60.6, -32 }, { 78, -32 } })
	canal(k, ctx, y, w, { { 32.5, 25.4 }, { 52, 25.4 }, { 63.4, 36 } })
	-- Quellschale im Osten (die Maschine beginnt weiter südlich)
	k.disc(ctx, "SpringRim", 80, -32, 6.4, 0, 0.9, COPPER2, METAL)
	k.disc(ctx, "SpringWater", 80, -32, 5.2, 0, 1, WATER, FLAT)
	k.disc(ctx, "SpringGlow", 80, -32, 2, 0, 1.1, WATERLINE, NEON)
end

--- Pflanzbeet an der Mauer (x0..x1, z0..z1): Sandstein-Rand, Kupferband, Sand, Baum, Agaven, Steine.
local function bed(k: any, ctx: any, x0: number, x1: number, z0: number, z1: number, rng: any, kind: string, h: number)
	k.rect(ctx, "BedCurb", x0, x1, z0, z1, 0, 0.9, hex("#C98252"), SOLID)
	k.rect(ctx, "BedBand", x0 - 0.12, x1 + 0.12, z0 - 0.12, z1 + 0.12, 0.35, 0.65, COPPER, METAL)
	k.rect(ctx, "BedCap", x0 - 0.2, x1 + 0.2, z0 - 0.2, z1 + 0.2, 0.9, 1.2, CREAM, ROCK)
	k.rect(ctx, "BedSoil", x0 + 0.6, x1 - 0.6, z0 + 0.6, z1 - 0.6, 1, 1.35, hex("#B9764A"), { material = "Sand" })
	local L, cx = z1 - z0, (x0 + x1) / 2
	tree(ctx, kind, cx, 1.35, z0 + L * 0.5, h, k.range(rng, 0, TAU))
	agave(k, ctx, cx, 1.4, z0 + L * 0.16, 2.8, rng)
	agave(k, ctx, cx, 1.4, z0 + L * 0.84, 2.4, rng)
	boulder(k, ctx, cx, 1.2, z0 + L * 0.3, 1.9, rng, TERRA)
	boulder(k, ctx, cx, 1.2, z0 + L * 0.7, 1.5, rng, OCHRE)
end

--[[
	Canyon-Wand auf der Lobby-Seite der Arena-Mauer (links und rechts der Glaswand, Nordseite z 51): Schichten als
	Rahmen, darin eine grosse Fossil-Tafel in Kupfer gefasst.
]]
local function lobbyCliff(k: any, ctx: any, sx: number, rng: any)
	local zf = 50.9
	local layers = { { -1, 6, 4.6, 1 }, { 6, 11, 3.4, 2 }, { 11, 16.5, 2.2, 3 } }
	for _, l in layers do
		local x0, x1 = 62.2, 92
		local d = l[3]
		k.rect(ctx, "CliffRock", math.min(sx * x0, sx * x1), math.max(sx * x0, sx * x1), zf - d, zf, l[1], l[2], STRATA[l[4]], CLAY)
		k.rect(ctx, "CliffBand", math.min(sx * (x0 - 0.4), sx * x1), math.max(sx * (x0 - 0.4), sx * x1), zf - d - 0.5, zf, l[2] - 0.5, l[2] + 0.45, if l[4] == 2 then SAND else CREAM, FLAT)
	end
	local cy = 35
	local f = CF(sx * 75.5, cy, zf) * ANG(rad(-90), 0, 0) -- lokal Y = nach Norden, lokal -Z = unten
	f = f * ANG(0, math.pi, 0)
	k.part(ctx, "CliffPanel", f * CF(0, 0.3, 0), V3(26, 0.8, 30), DARK, FLAT)
	k.part(ctx, "CliffPanel", f * CF(0, 0.5, 0), V3(23.6, 0.9, 27.6), RED2, CLAY)
	for _, s in { -1, 1 } do
		k.part(ctx, "CliffFrame", f * CF(s * 12.6, 0.75, 0), V3(1.2, 1.5, 30.4), COPPER, METAL)
		k.part(ctx, "CliffFrame", f * CF(0, 0.7, s * 14.8), V3(24.2, 1.4, 1.2), COPPER, METAL)
	end
	if sx < 0 then
		ammonite(k, ctx, f * CF(0, 0.95, 0) * ANG(0, rad(200), 0), 11.5, 1, 44, BONE, BONE2)
	else
		trilobite(k, ctx, f * CF(0, 0.95, -0.8), 25, 0.9, true)
	end
end

function World.lobby(k: any, ctx: any, env: any)
	local rng = env.rng
	local bronze = hex("#5B3A26")
	restyle(env.folder, {
		PlazaFloor = { colors = { hex("#8A4A2E") } },
		PlazaFront = { colors = { hex("#8A4A2E") } },
		PlazaCorner = { colors = { hex("#8A4A2E") } },
		PlazaBorder = { colors = { RED } },
		FieldFrame = { colors = { COPPER }, material = Enum.Material.Metal },
		FieldCorner = { colors = { RED } },
		FieldCircle = { colors = { COPPER2 }, material = Enum.Material.Metal },
		PathEdge = { colors = { COPPER2 }, material = Enum.Material.Metal },
		Path = { colors = { hex("#EBC68C") } },
		LanternPole = { colors = { bronze } },
		LanternCap = { colors = { hex("#8A4A2C") } },
		BenchLeg = { colors = { bronze } },
		BenchUpright = { colors = { bronze } },
		PlazaBenchLeg = { colors = { bronze } },
		PlazaBenchUpright = { colors = { bronze } },
		PlanterBush = { colors = { GREEN, GREEN2, hex("#93AC42") } },
		PlanterLeaves = { colors = { GREEN, GREEN2 } },
	})
	plazaTiles(k, ctx, rng)
	lobbyWater(k, ctx)

	-- Fossil-Medaillons im Boden, von Wasser umringt
	medallion(k, ctx, -55.6, -26.7, 8.6)
	ammonite(k, ctx, CF(-55.6, 0.28, -26.7) * ANG(0, rad(40), 0), 7.4, 0.2, 40, BONE, BONE2)
	canalArc(k, ctx, 0.06, 0.9, -55.6, -26.7, 9.4, 0, 360, 24)
	medallion(k, ctx, 52, -33, 8)
	claw(k, ctx, CF(52, 0.28, -33) * ANG(0, rad(60), 0), 11, 0.2, BONE, true)
	canalArc(k, ctx, 0.06, 0.9, 52, -33, 8.8, 0, 360, 24)

	-- Sandstein-Dinos und Feuerschalen vor der Tribüne
	for _, sx in { -1, 1 } do
		local pos = V3(sx * 66, 0, -40)
		dinoStatue(k, ctx, CFrame.lookAt(pos, V3(sx * 10, 0, -14)), 0.9)
		k.light(flameBowl(k, ctx, sx * 31, 0, -51, 1.5), AMBER, 24, 1.4)
	end

	-- Beete an der Westmauer, gemeisselte Felder
	bed(k, ctx, -86.6, -82.4, -18.4, -10.5, rng, "Baum_Trias", 13)
	bed(k, ctx, -86.6, -82.4, -38, -24.5, rng, "Baum_Trias", 17)
	wallPanel(k, ctx, -87, -47, 1, 0, 9)
	wallPanel(k, ctx, 87, -51, -1, 0, 8)
	wallPanel(k, ctx, -78, -57, 0, 1, 10)
	wallPanel(k, ctx, 78, -57, 0, 1, 10)
	for _, t in { 0.25, 0.75 } do
		wallPanel(k, ctx, 87 - 27 * t, 30 + 27 * t, -0.7071, -0.7071, 12)
	end

	digSite(k, ctx, 71.5, 36, rng)
	for _, sx in { -1, 1 } do
		lobbyCliff(k, ctx, sx, rng)
	end

	-- Tafelberge weit hinter der Mauer: die Wasserfälle bei (±101, -69) und die Nischen bleiben frei
	mesa(k, ctx, -136, -4, -36, 13, 42, 4, rng, 0.3)
	mesa(k, ctx, -124, -4, -22, 7, 20, 3, rng, 0.3)
	mesa(k, ctx, 138, -4, -44, 13, 38, 4, rng, 0.3)
	mesa(k, ctx, 127, -4, -38, 7, 19, 3, rng, 0.3)
	mesa(k, ctx, 128, -4, 38, 10, 26, 3, rng, 0.3)
	mesa(k, ctx, -134, -4, 36, 10, 24, 3, rng, 0.3)
end

---------------------------------------------------------------------------
-- Arena
---------------------------------------------------------------------------

local Y = -40
local CZ = 214

local function mosaic(k: any, ctx: any)
	k.disc(ctx, "Mosaic", 0, CZ, 116, Y, Y + 0.06, DARK, FLAT)
	k.disc(ctx, "Mosaic", 0, CZ, 112, Y, Y + 0.12, hex("#F0D09A"), CLAY)
	local n = 20
	for i = 0, n - 1 do
		local f = CF(0, Y, CZ) * ANG(0, -(i + 0.5) / n * TAU, 0)
		k.part(ctx, "MosaicTile", f * CF(48.5, 0.09, 0), V3(11, 0.18, 13.4), if i % 2 == 0 then RED else OCHRE, CLAY)
		if i % 2 == 0 then
			k.part(ctx, "MosaicGem", f * CF(48.5, 0.11, 0) * ANG(0, rad(45), 0), V3(5.4, 0.22, 5.4), COPPER, METAL)
			k.part(ctx, "MosaicGem", f * CF(48.5, 0.14, 0) * ANG(0, rad(45), 0), V3(3.8, 0.28, 3.8), WATER, FLAT)
		end
	end
	k.disc(ctx, "MosaicCore", 0, CZ, 78, Y, Y + 0.17, hex("#7A2C1C"), CLAY)
	ammonite(k, ctx, CF(0, Y + 0.17, CZ) * ANG(0, rad(150), 0), 45, 0.13, 72, hex("#FBECC8"), hex("#E9C88C"))
end

--- Kämpfer-Platz: helle Platte, rotes Feld mit Kralle, Wasserrinne als Rahmen.
local function fighterPad(k: any, ctx: any, sx: number)
	local x = sx * 84
	k.rect(ctx, "PadBase", x - 19.2, x + 19.2, CZ - 22.4, CZ + 22.4, Y, Y + 0.12, hex("#F0CB92"), CLAY)
	k.part(ctx, "PadField", CF(sx * 82, Y + 0.08, CZ) * ANG(0, rad(45), 0), V3(22.4, 0.16, 22.4), COPPER2, METAL)
	k.part(ctx, "PadField", CF(sx * 82, Y + 0.11, CZ) * ANG(0, rad(45), 0), V3(20.2, 0.22, 20.2), RED, CLAY)
	claw(k, ctx, CF(sx * 82, Y + 0.18, CZ) * ANG(0, sx * rad(90), 0), 17, 0.12, BONE)
end

--[[
	Rinnen-Figur: Bogen im Norden und Süden um das Mosaik, Rahmen um beide Kämpfer-Plätze. Von dort laufen Rinnen
	zur Glaswand, zur Fossilwand, zu den Toren, zu den zwei Oasen im Süden und zu den Quellen im Norden.
]]
local function water(k: any, ctx: any)
	local y, w = Y + 0.06, 2.6 -- über den Sandflecken (bis 0.15 hoch)
	local x0, x1, dz = 62.5, 105.5, 24.8
	local r = math.sqrt(x0 * x0 + dz * dz)
	local a = math.deg(math.atan2(dz, x0))
	canalArc(k, ctx, y, w, 0, CZ, r, a, 180 - a, 22)
	canalArc(k, ctx, y, w, 0, CZ, r, 180 + a, 360 - a, 22)
	canal(k, ctx, y, w, { { -29, 339 }, { 29, 339 } })
	for _, sx in { -1, 1 } do
		canal(k, ctx, y, w, { { sx * x0, CZ - dz }, { sx * x1, CZ - dz }, { sx * x1, CZ + dz }, { sx * x0, CZ + dz } }, true)
		-- Nord: zwei Linien neben der Strasse, dann am Mauerfuss nach aussen
		canal(k, ctx, y, w, { { sx * 13, CZ - r + 1.6 }, { sx * 13, 84 }, { sx * 46, 84 } })
		-- Süd: breite Gasse um das Fundfeld (dort liegen Felsbrocken) zum Graben vor der Fossilwand
		canal(k, ctx, y, w, { { sx * 31, CZ + 60.4 }, { sx * 31, 339 }, { sx * 100, 339 } })
		-- Tore: Doppellinie
		canal(k, ctx, y, w, { { sx * 107.6, 200.5 }, { sx * 178, 200.5 } })
		canal(k, ctx, y, w, { { sx * 107.6, 217.5 }, { sx * 178, 217.5 } })
		-- Von den Tor-Linien zur Oase (Süd) und zur Quelle (Nord)
		canal(k, ctx, Y + 0.3, w, { { sx * 150, 220 }, { sx * 150, 300 } }) -- höher: dort liegen dicke Sandflecken
		canal(k, ctx, y, w, { { sx * 150, 199 }, { sx * 150, 131 }, { sx * 141, 122 } })
		for _, z in { 200.5, 217.5 } do
			k.disc(ctx, "CanalCap", sx * 150, z, 5, Y, Y + 0.56, COPPER, METAL)
			k.disc(ctx, "CanalCapGem", sx * 150, z, 2.8, Y, Y + 0.62, WATERLINE, NEON)
		end
		k.disc(ctx, "SpringRim", sx * 136, 116, 17, Y, Y + 1.4, COPPER2, METAL)
		k.disc(ctx, "SpringWater", sx * 136, 116, 14.6, Y, Y + 1.6, WATER, FLAT)
		k.disc(ctx, "SpringGlow", sx * 136, 116, 5, Y, Y + 1.7, WATERLINE, NEON)
	end
end

--- Plattenstrasse (zwei Spalten, versetzte Fugen) von z0 nach z1, halbe Breite hw.
--- Fuge einer Reihe (abwechselnd links und rechts der Mitte).
local function cut0(i: number): number
	return if i % 2 == 0 then 2.4 else -2.4
end

local function road(k: any, ctx: any, z0: number, z1: number, hw: number, rng: any)
	local tones = { hex("#E9BE80"), hex("#F3D7A4"), hex("#DDA567") }
	local n = math.max(2, math.floor((z1 - z0) / 9))
	local L = (z1 - z0) / n
	for i = 0, n - 1 do
		for _, s in { -1, 1 } do
			local a, b = if s < 0 then -hw else cut0(i), if s < 0 then cut0(i) else hw
			k.rect(ctx, "RoadSlab", a + 0.3, b - 0.3, z0 + i * L + 0.3, z0 + (i + 1) * L - 0.3, Y, Y + 0.2, tones[(i * 2 + (if s > 0 then 1 else 0)+ i // 3) % 3 + 1], CLAY)
		end
	end
end

--[[
	Canyon-Schichten am Mauerfuss: je Abschnitt ein Stapel mit durchlaufenden Schichthöhen, nach oben zurückspringend.
	list = { Kanten-Name, s0, s1, Tiefe, Lagen }. Höhen leicht versetzt, damit nichts flimmert.
]]
local LEDGE = { { -40, -31.5, 1 }, { -31.5, -30, 0 }, { -30, -21, 2 }, { -21, -19.8, 0 }, { -19.8, -12, 3 }, { -12, -10.6, 0 }, { -10.6, -3.4, 4 } }
local function canyon(k: any, ctx: any, e: any, s0: number, s1: number, depth: number, top: number, rng: any)
	local n = math.max(1, math.floor((s1 - s0) / 15 + 0.5))
	local L = (s1 - s0) / n
	for i = 0, n - 1 do
		local layers = math.clamp(top - math.floor(k.range(rng, 0, 2.99)) * 2, 3, #LEDGE)
		local d0 = depth * k.range(rng, 0.45, 1.45)
		local lift = (i % 3) * 1.1
		local yaw = k.range(rng, -10, 10)
		for j = 1, layers do
			local l = LEDGE[j]
			local t = (j - 1) / #LEDGE
			local band = l[3] == 0
			local d = d0 * (1 - t * 0.72) * k.range(rng, 0.9, 1.1) + (if band then 0.9 else 0)
			local y0 = if j == 1 then l[1] else l[1] + lift
			local col = if band then (if j == 4 then SAND else CREAM) else k.tone(STRATA[l[3] + 1], k.range(rng, -0.08, 0.06))
			local f = k.M.Util.edgeCf(e, s0 + (i + 0.5) * L + k.range(rng, -1, 1), (y0 + l[2] + lift) / 2, 0) * ANG(0, rad(yaw + k.range(rng, -2, 2)), 0)
			k.part(ctx, if band then "CanyonBand" else "CanyonRock", f * CF(0, 0, -d / 2 + 0.6), V3(L + k.range(rng, 0.5, 3), l[2] - y0 + lift, d + 1.2), col, if band then FLAT else CLAY)
		end
	end
end

--- Felssäule vor der Mauer: bricht die Reihe der Schichten auf. n = Zahl der Lagen.
local function column(k: any, ctx: any, e: any, s: number, r: number, n: number, rng: any)
	local c = k.M.Util.edgeCf(e, s, 0, -r * 0.55).Position
	local angles = outline(k, 7, rng)
	for i = 1, n do
		local y0, y1 = Y + (i - 1) * 9.4, Y + i * 9.4
		local rr = r * (1 - (i - 1) * 0.17)
		slab(k, ctx, "CanyonRock", angles, c.X, c.Z, rr, y0, y1 - 1.3, k.tone(STRATA[i + 1], 0.04))
		slab(k, ctx, "CanyonBand", angles, c.X, c.Z, rr * 1.06, y1 - 1.35, y1, if i % 2 == 1 then CREAM else SAND, FLAT)
	end
end

local function canyons(k: any, ctx: any, env: any, rng: any)
	local edges = {}
	for _, e in env.layout.arena.edges do
		local dx, dz = e.b.x - e.a.x, e.b.z - e.a.z
		local len = math.sqrt(dx * dx + dz * dz)
		table.insert(edges, { name = e.name, a = e.a, b = e.b, length = len, dx = dx / len, dz = dz / len })
	end
	for _, e in edges do
		local mz = (e.a.z + e.b.z) / 2
		local mx = (e.a.x + e.b.x) / 2
		local flat = math.abs(e.dz) < 0.01
		local side = math.abs(e.dx) < 0.01
		if side then
			-- Ost- und Westwand: links und rechts vom Tor
			local function s(z: number): number
				return (z - e.a.z) * e.dz
			end
			local p, q = s(134), s(178)
			canyon(k, ctx, e, math.min(p, q), math.max(p, q), 8, 7, rng)
			column(k, ctx, e, s(153), 10, 4, rng)
			column(k, ctx, e, s(252), 10, 3, rng)
			column(k, ctx, e, s(284), 12, 4, rng)
			p, q = s(240), s(312)
			canyon(k, ctx, e, math.min(p, q), math.max(p, q), 8, 7, rng)
		elseif not flat and mz < CZ then
			canyon(k, ctx, e, 6, e.length - 6, 12, 7, rng) -- schräge Nordwände
			column(k, ctx, e, e.length * 0.16, 9, 3, rng)
			column(k, ctx, e, e.length * 0.47, 12, 4, rng)
			column(k, ctx, e, e.length * 0.83, 11, 3, rng)
		elseif flat and mz < CZ and math.abs(mx) > 50 then
			canyon(k, ctx, e, 3, e.length - 2, 6, 5, rng)
		end
	end
end

--- Fossil-Fries: je Wandfeld eine Tafel in Kupferrahmen, dazu zwei Lichtlinien rund um die Arena.
local function frieze(k: any, ctx: any, env: any)
	local walls = env.folder:FindFirstChild("Walls")
	local n = 0
	if walls then
		for _, p in walls:GetChildren() do
			if p.Name == "WallPanel" and p:IsA("BasePart") then
				local cf = ctx.origin:ToObjectSpace(p.CFrame)
				local pos = cf.Position
				local toMid = V3(-pos.X, 0, CZ - pos.Z)
				local out = if cf.LookVector:Dot(toMid) > 0 then cf.LookVector else -cf.LookVector
				local gate = math.abs(pos.X) > 198 and math.abs(pos.Z - 208) < 8
				local south = pos.Z > 315 -- dort stehen Fossilwand und Wasserfälle
				local len = math.max(p.Size.X, p.Size.Z)
				if not gate then
					local at = V3(pos.X, 0, pos.Z) + out * 4
					local f = CFrame.lookAt(at, at - out) -- lokal Z = in die Arena
					k.part(ctx, "FriezeLine", f * CF(0, 19.4, 0.2), V3(len + 1, 2.2, 1), COPPER, METAL)
					k.part(ctx, "FriezeGlow", f * CF(0, 19.4, 0.5), V3(len + 1, 0.8, 1), WATERLINE, NEON)
					k.part(ctx, "FriezeLine", f * CF(0, -1.4, 0.2), V3(len + 1, 1.6, 1), COPPER2, METAL)
				end
				if not gate and not south then
					n += 1
					local f = CFrame.lookAt(V3(pos.X, 8.8, pos.Z) + out * 4, V3(pos.X, 8.8, pos.Z)) * ANG(rad(90), 0, 0) -- lokal Y = in die Arena, -Z = oben
					local w, h = 25, 16
					k.part(ctx, "FriezePanel", f * CF(0, 0.2, 0), V3(w, 1, h), CREAM, FLAT)
					k.part(ctx, "FriezePanel", f * CF(0, 0.35, 0), V3(w - 1.6, 1, h - 1.6), DARK, CLAY)
					local g = f * CF(0, 0.85, 0)
					local m = n % 5
					if m == 0 then
						swimmer(k, ctx, g, 21, 0.7, 1)
					elseif m == 1 then
						ammonite(k, ctx, g * CF(-5.4, 0, 0.4) * ANG(0, rad(40), 0), 6, 0.7, 24, BONE, BONE2)
						trilobite(k, ctx, g * CF(5.6, 0, 0), 11.5, 0.6)
					elseif m == 2 then
						frond(k, ctx, g * CF(-7, 0, 0), 12.5, 0.6, BONE)
						claw(k, ctx, g * CF(0.4, 0, 0), 12, 0.7, BONE)
						frond(k, ctx, g * CF(7.6, 0, 0), 12.5, 0.6, BONE)
					elseif m == 3 then
						swimmer(k, ctx, g, 21, 0.7, -1)
					else
						trilobite(k, ctx, g * CF(-5.6, 0, 0), 11.5, 0.6)
						ammonite(k, ctx, g * CF(5.2, 0, 0.4) * ANG(0, rad(-60), 0), 6, 0.7, 24, BONE, BONE2)
					end
				end
			end
		end
	end
	-- Nordwand unter der Glaswand (Blickrichtung der Kampf-Kamera)
	for i, x in { -50, -30, -10, 10, 30, 50 } do
		k.part(ctx, "FriezePanel", CF(x, -18, 59.5), V3(15, 29, 1), CREAM, FLAT)
		k.part(ctx, "FriezePanel", CF(x, -18, 59.7), V3(13.2, 27.2, 1), DARK, CLAY)
		local f = CF(x, -18, 60.2) * ANG(rad(90), 0, 0)
		if i == 3 or i == 4 then
			claw(k, ctx, f, 16, 0.7, BONE)
		elseif i == 2 or i == 5 then
			ammonite(k, ctx, f * CF(0, 0, -6) * ANG(0, rad(if i == 2 then 30 else 80), 0), 6.6, 0.7, 24, BONE, BONE2)
			trilobite(k, ctx, f * CF(0, 0, 6.6), 11, 0.6)
		else
			frond(k, ctx, f, 21, 0.7, BONE)
		end
	end
	k.rect(ctx, "FriezeLine", -59, 59, 58.9, 60.6, -2.8, -1, COPPER, METAL)
	k.rect(ctx, "FriezeGlow", -59, 59, 59, 60.9, -2.2, -1.6, WATERLINE, NEON)
end

--- Fossilwand im Süden: Gesteinsschichten mit einem freigelegten Riesen-Skelett.
local function fossilWall(k: any, ctx: any, rng: any)
	local zw = 369
	local layers = {
		{ -37, -27, -112, 104, 4.6, hex("#6E3020") },
		{ -27, -18, -108, 110, 4.2, hex("#AD5733") },
		{ -18, -9, -113, 100, 4.5, hex("#813A25") },
		{ -9, 0, -102, 106, 4.1, hex("#BC6A40") },
		{ 0, 9, -88, 100, 4.4, hex("#8E4329") },
		{ 9, 17, -58, 92, 4.0, hex("#C87A4B") },
	}
	for _, l in layers do
		k.rect(ctx, "FossilRock", l[3], l[4], zw - l[5], zw + 0.2, l[1], l[2], l[6], ROCK)
	end
	local function P(u: number, v: number, d: number?): Vector3
		return V3(u, v, zw - 4.9 - (d or 0))
	end
	-- Wirbelsäule (Schwanz bis Hals) als weiche Kurve durch die Stützpunkte
	local pts = { { -104, -24 }, { -84, -17 }, { -64, -10 }, { -44, -4 }, { -26, 0 }, { -8, 3 }, { 10, 4 }, { 26, 2 }, { 38, 4 }, { 49, 9 }, { 58, 12 } }
	local function curve(t: number): Vector3
		local s = t * (#pts - 1)
		local i = math.min(math.floor(s), #pts - 2)
		local f = s - i
		local a, b, c, d = pts[math.max(i, 1)], pts[i + 1], pts[i + 2], pts[math.min(i + 3, #pts)]
		local function h(j: number): number
			return 0.5 * (2 * b[j] + (c[j] - a[j]) * f + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * f * f + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * f * f * f)
		end
		return P(h(1), h(2))
	end
	local N = 25
	for i = 0, N - 1 do
		local t = (i + 0.5) / N
		local w = 1.8 + 3.4 * math.sin(math.clamp(t * 1.15, 0, 1) * math.pi)
		local f = CFrame.lookAt(curve(t - 0.005), curve(t + 0.005), Vector3.yAxis)
		k.part(ctx, "FossilSpine", f, V3(2.6, w, 5.6), if i % 2 == 0 then BONE else BONE2, FLAT)
		if i % 2 == 0 and i > 4 and i < N - 5 then
			k.part(ctx, "FossilSpine", f * CF(0, w * 0.85, 0.6) * ANG(rad(-14), 0, 0), V3(1.4, w * 0.9, 1.9), BONE2, FLAT)
		end
	end
	-- Rippen (je zwei Stücke, nach hinten gebogen)
	for i = 0, 6 do
		local u = -12 + i * 5.6
		local L = 9 + math.sin((i + 1) / 8 * math.pi) * 7
		local a, b, c = P(u, 1.5, 0.4), P(u - 3.2, 1.5 - L, 1.4), P(u + 0.4, 1.5 - L * 1.65, 0.6)
		k.beam(ctx, "FossilRib", a, b, 1.5, BONE, FLAT)
		k.beam(ctx, "FossilRib", b, c, 1.25, BONE2, FLAT)
	end
	-- Becken und Beine
	k.part(ctx, "FossilHip", CF(P(-25, -3, 0.4)) * ANG(0, 0, rad(20)), V3(13, 7, 2.8), BONE, FLAT)
	local function leg(hip: Vector3, knee: Vector3, ankle: Vector3, toe: Vector3, w: number)
		k.beam(ctx, "FossilLeg", hip, knee, w, BONE, FLAT)
		k.part(ctx, "FossilJoint", CF(knee), V3(1, 1, 1) * w * 1.5, BONE2, { shape = "Ball" })
		k.beam(ctx, "FossilLeg", knee, ankle, w * 0.78, BONE, FLAT)
		k.beam(ctx, "FossilLeg", ankle, toe, w * 0.6, BONE, FLAT)
		for _, i in { -1, 1 } do
			k.beam(ctx, "FossilToe", toe, toe + V3(5, i * 1.3 - 0.6, -0.3), w * 0.45, BONE2, FLAT)
		end
	end
	leg(P(-24, -4, 1), P(-16, -17, 1.2), P(-27, -27, 1), P(-21, -33, 1), 4)
	leg(P(-29, -4, 0), P(-34, -18, 0.2), P(-46, -25, 0), P(-42, -33, 0), 3.4)
	leg(P(27, -1, 1), P(21, -13, 1.2), P(29, -21, 1), P(32, -27, 1), 2.7)
	leg(P(31, -1, 0), P(38, -12, 0.2), P(46, -17, 0), P(51, -21, 0), 2.3)
	-- Schädel
	local h = CF(P(66, 11, 0.8)) * ANG(0, 0, rad(-10))
	k.part(ctx, "FossilSkull", h, V3(11, 9, 4), BONE, FLAT)
	k.part(ctx, "FossilSkull", h * CF(9, -0.8, 0), V3(11, 6, 3.4), BONE, FLAT)
	k.part(ctx, "FossilSkull", h * CF(-4.6, 3.6, 0) * ANG(0, 0, rad(28)), V3(6, 2.4, 3.6), BONE2, FLAT)
	k.part(ctx, "FossilSkull", h * CF(5, -6.6, 0) * ANG(0, 0, rad(-13)), V3(19, 2.2, 3.2), BONE2, FLAT)
	k.part(ctx, "FossilEye", h * CF(1.2, 1, -1.8), V3(3.6, 3.6, 1), hex("#3A1B12"), FLAT)
	k.light(k.part(ctx, "FossilEyeGlow", h * CF(1.2, 1, -2.2), V3(1.5, 1.5, 0.8), GLOW, NEON), hex("#FFC27A"), 60, 1.4)
	k.part(ctx, "FossilEye", h * CF(12, 0.6, -1.5), V3(1.8, 1.4, 1), hex("#3A1B12"), FLAT)
	for i = 0, 3 do
		k.part(ctx, "FossilTooth", h * CF(5 + i * 2.6, -4.2, -0.6) * ANG(0, 0, rad(45)), V3(1.1, 1.1, 1.2), BONE, FLAT)
	end
	-- Brocken am Fuss
	for i = 0, 4 do
		local x = -84 + i * 42 + k.range(rng, -8, 8)
		boulder(k, ctx, x, Y, 362 - k.range(rng, 0, 5), k.range(rng, 5, 9), rng, if i % 3 == 0 then OCHRE elseif i % 3 == 1 then TERRA else hex("#9A452A"))
	end
end

--- Ausgrabungs-Gerüst: drei Böden, Leitern, Streben, Sonnensegel, Kran mit Fundstück. dir = Seite des Krans.
local function scaffold(k: any, ctx: any, x: number, z: number, dir: number, rng: any)
	local w, d, h = 18, 10, 13
	local dark = hex("#7A4A2C")
	for _, sx in { -1, 0, 1 } do
		for _, sz in { -1, 1 } do
			local px, pz = x + sx * w / 2, z + sz * d / 2
			k.rect(ctx, "ScaffoldPost", px - 0.65, px + 0.65, pz - 0.65, pz + 0.65, Y, Y + h * 3 + (if sz < 0 then 7 else 10), WOOD, WOODM)
		end
	end
	for i = 1, 3 do
		local y = Y + h * i
		k.rect(ctx, "ScaffoldDeck", x - w / 2 - 1.4, x + w / 2 + 1.4, z - d / 2 - 1.4, z + d / 2 + 1.2, y - 0.8, y, hex("#C18A54"), PLANK)
		k.rect(ctx, "ScaffoldEdge", x - w / 2 - 1.6, x + w / 2 + 1.6, z - d / 2 - 1.7, z - d / 2 - 1.2, y - 1.2, y + 0.2, dark, WOODM)
		k.beam(ctx, "ScaffoldRail", V3(x - w / 2, y + 3.4, z - d / 2), V3(x + w / 2, y + 3.4, z - d / 2), 0.55, dark, WOODM)
		local s = if i % 2 == 0 then 1 else -1
		k.beam(ctx, "ScaffoldBrace", V3(x - s * w / 2, y - h + 0.6, z - d / 2 - 0.5), V3(x, y - 1, z - d / 2 - 0.5), 0.7, dark, WOODM)
		-- Leiter
		local lx = x + s * w * 0.28
		for _, o in { -0.9, 0.9 } do
			k.beam(ctx, "ScaffoldLadder", V3(lx + o, y - h, z - d / 2 - 3.2), V3(lx + o, y + 2, z - d / 2 - 1.8), 0.4, hex("#E0B070"), WOODM)
		end
		for j = 1, 6 do
			k.rect(ctx, "ScaffoldLadder", lx - 0.9, lx + 0.9, z - d / 2 - 3.3 + j * 0.17, z - d / 2 - 3 + j * 0.17, y - h + j * 1.95, y - h + j * 1.95 + 0.3, hex("#E0B070"), WOODM)
		end
	end
	-- Sonnensegel: türkise und helle Bahnen
	for i = 0, 5 do
		local bx = x - w / 2 - 1 + (i + 0.5) * (w + 2) / 6
		k.part(ctx, "ScaffoldCloth", CF(bx, Y + h * 3 + 8.6, z) * ANG(rad(-14), 0, 0), V3((w + 2) / 6 + 0.02, 0.4, d + 5), if i % 2 == 0 then WATER else CREAM, { material = "Fabric" })
	end
	-- Kran mit Knochen am Seil
	local top = V3(x + dir * w / 2, Y + h * 3 + 2, z - d / 2)
	local tip = top + V3(dir * 11, 5, -3)
	k.beam(ctx, "ScaffoldCrane", top - V3(dir * 4, 2, 0), tip, 1, dark, WOODM)
	k.rod(ctx, "ScaffoldRope", tip, tip - V3(0, 17, 0), 0.3, BONE2)
	local hang = tip - V3(0, 18.4, 0)
	k.rod(ctx, "ScaffoldBone", hang - V3(4, 0.5, 0), hang + V3(4, 0.5, 0), 1.5, BONE)
	for _, s in { -1, 1 } do
		k.part(ctx, "ScaffoldBone", CF(hang + V3(s * 4.2, s * 0.5 + 0.7, 0)), V3(2.1, 2.1, 2.1), BONE, { shape = "Ball" })
		k.part(ctx, "ScaffoldBone", CF(hang + V3(s * 4.2, s * 0.5 - 0.7, 0)), V3(2.1, 2.1, 2.1), BONE, { shape = "Ball" })
	end
	-- Kisten, Laterne
	k.part(ctx, "ScaffoldCrate", CF(x - dir * 4, Y + h * 2 + 1.7, z + 1) * ANG(0, rad(18), 0), V3(3.4, 3.4, 3.4), hex("#D39A5A"), PLANK)
	k.part(ctx, "ScaffoldCrate", CF(x + dir * 3, Y + h + 1.4, z + 1) * ANG(0, rad(-12), 0), V3(4, 2.8, 3), hex("#C48A52"), PLANK)
	k.part(ctx, "ScaffoldCrate", CF(x - dir * 8, Y + 2.2, z - 9) * ANG(0, rad(24), 0), V3(4.4, 4.4, 4.4), hex("#D39A5A"), PLANK)
	k.part(ctx, "ScaffoldCrate", CF(x - dir * 3.4, Y + 1.6, z - 10) * ANG(0, rad(-8), 0), V3(3.2, 3.2, 3.2), hex("#B07A48"), PLANK)
	k.part(ctx, "ScaffoldLamp", CF(x - dir * w / 2, Y + h * 2 + 4.4, z - d / 2 - 1.2), V3(1.8, 2.6, 1.8), GLOW, NEON)
end

--- Grabungsfeld: versenkt wirkende Grube mit Schnur-Raster, Pflöcken und einem Fund. kind: 1 = Schädel, 2 = Rippen.
local function trench(k: any, ctx: any, x: number, z: number, w: number, d: number, kind: number, rng: any)
	k.rect(ctx, "TrenchRim", x - w / 2 - 1.2, x + w / 2 + 1.2, z - d / 2 - 1.2, z + d / 2 + 1.2, Y, Y + 0.3, hex("#B9683C"), CLAY)
	k.rect(ctx, "TrenchFloor", x - w / 2, x + w / 2, z - d / 2, z + d / 2, Y, Y + 0.36, hex("#7A3A22"), { material = "Ground" })
	for i = 0, 2 do
		for j = 0, 1 do
			local px, pz = x - w / 2 + i * w / 2, z - d / 2 + j * d
			k.rect(ctx, "TrenchPeg", px - 0.35, px + 0.35, pz - 0.35, pz + 0.35, Y, Y + 3.2, CREAM, WOODM)
		end
		k.rect(ctx, "TrenchString", x - w / 2 + i * w / 2 - 0.1, x - w / 2 + i * w / 2 + 0.1, z - d / 2, z + d / 2, Y + 2.5, Y + 2.7, WATER, FLAT)
	end
	for j = 0, 2 do
		k.rect(ctx, "TrenchString", x - w / 2, x + w / 2, z - d / 2 + j * d / 2 - 0.1, z - d / 2 + j * d / 2 + 0.1, Y + 2.4, Y + 2.6, WATER, FLAT)
	end
	local f = CF(x, Y + 0.3, z)
	if kind == 1 then
		-- halb freigelegter Schädel von oben, Schnauze nach Norden
		local g = f * ANG(0, rad(24), 0)
		k.part(ctx, "TrenchSkull", g * CF(0, 1.1, 1.6), V3(6.4, 2.4, 5), BONE, FLAT)
		k.part(ctx, "TrenchSkull", g * CF(0, 0.9, -2.8), V3(4.2, 1.9, 5), BONE, FLAT)
		k.part(ctx, "TrenchSkull", g * CF(0, 0.7, -6), V3(3, 1.5, 2.4), BONE2, FLAT)
		k.part(ctx, "TrenchSkull", g * CF(0, 2, 3.6) * ANG(rad(18), 0, 0), V3(8, 0.8, 3), BONE2, FLAT)
		for _, sx in { -1, 1 } do
			k.part(ctx, "TrenchEye", g * CF(sx * 1.9, 2.05, 0.6), V3(1.7, 0.7, 2), DARK, FLAT)
			k.part(ctx, "TrenchEye", g * CF(sx * 0.7, 1.6, -5.8), V3(0.6, 0.3, 1), DARK, FLAT)
		end
	else
		for i = 0, 8 do
			k.part(ctx, "TrenchBone", f * CF(-w * 0.36 + i * w * 0.09, 0.8, math.sin(i * 0.5) * 0.9) * ANG(rad(45), 0, 0), V3(w * 0.07, 1.3, 1.3), if i % 2 == 0 then BONE else BONE2, FLAT)
		end
		for i = 1, 5 do
			for _, s in { -1, 1 } do
				local L = 4.4 - math.abs(i - 3) * 0.6
				k.part(ctx, "TrenchBone", f * CF(-w * 0.3 + i * w * 0.09, 0.7, s * (L / 2 + 0.6)) * ANG(0, s * rad(14), 0), V3(0.6, 0.8, L), BONE, FLAT)
			end
		end
	end
	-- Abraum
	local side = if x < 0 then -1 else 1
	for i = 0, 2 do
		k.part(ctx, "TrenchSpoil", CF(x + side * (w / 2 + 4), Y + 0.5, z - 3 + i * 3) * ANG(rad(k.range(rng, -20, 20)), k.range(rng, 0, TAU), rad(k.range(rng, -20, 20))), V3(5, 3.4, 4.4) * (1 - i * 0.18), if i % 2 == 0 then hex("#9A4A2C") else TERRA, CLAY)
	end
end

--[[
	Südecken: Canyon-Turm aus Schichten, darüber fällt Wasser in drei Stufen in eine Oase. sx = -1 West, 1 Ost.
	Die Stirnseite jeder Lage steht genau quer zur Ecke, dort läuft das Wasser.
]]
local function cascade(k: any, ctx: any, sx: number, rng: any)
	local ox, oz = sx * 180, 349
	local dir = V3(-sx, 0, -1).Unit
	local face = math.atan2(dir.Z, dir.X)
	local angles = outline(k, 8, rng, face)
	local ap = math.cos(math.pi / 8)
	local steps = { { -40, -20, 31 }, { -20, 2, 24 }, { 2, 22, 17.5 }, { 22, 38, 12 } }
	for i, s in steps do
		local r = s[3]
		slab(k, ctx, "FallRock", angles, ox, oz, r, s[1], s[2] - 1.6, STRATA[i])
		slab(k, ctx, "FallBand", angles, ox, oz, r * 1.035, s[2] - 1.65, s[2], if i % 2 == 1 then CREAM else SAND, FLAT)
	end
	local function at(dist: number, y: number): CFrame
		local p = V3(ox, y, oz) + dir * dist
		return CFrame.lookAt(p, p + dir) -- lokal -Z = zur Arenamitte
	end
	for i = #steps, 1, -1 do
		local s = steps[i]
		local lip = s[3] * 1.035 * ap
		local w = 6 + (#steps - i) * 1.6
		local off = ({ 0, 2.6, -2.2, 0 })[i]
		local back = if i == #steps then lip - 7 else steps[i + 1][3] * 1.035 * ap
		local y0 = if i == 1 then Y + 1 else steps[i - 1][2]
		-- Lauf auf dem Absatz, dann freier Fall
		k.part(ctx, "FallStream", at((lip + back) / 2 + 0.6, s[2] + 0.2) * CF(off, 0, 0), V3(w + 1.4, 0.5, lip - back + 1.2), WATER, FLAT)
		k.part(ctx, "FallSheet", at(lip + 0.9, (s[2] + 0.4 + y0) / 2) * CF(off, 0, 0), V3(w, s[2] + 0.4 - y0, 1), WATER, FLAT)
		for j = -1, 1 do
			local hh = (s[2] - y0) * (if j == 0 then 1 else 0.8)
			k.part(ctx, "FallStreak", at(lip + 1.45, s[2] - hh / 2 + (if j == 0 then 0.5 else -0.6)) * CF(off + j * w * 0.3, 0, 0), V3(w * (if j == 0 then 0.14 else 0.09), hh, 0.3), if j == 0 then WATERLINE else hex("#C9FBF4"), if j == 0 then NEON else FLAT)
		end
		for j = -2, 2 do
			local b = k.range(rng, 1.8, 3)
			k.part(ctx, "FallFoam", at(lip + 1.9, y0 + 0.5) * CF(off + j * w * 0.24, 0, k.range(rng, -0.6, 0.6)) * ANG(0, k.range(rng, 0, 1.5), rad(k.range(rng, -12, 12))), V3(b, b * 0.7, b), hex("#EFFFFC"), FLAT)
		end
	end
	-- Nebenfelsen links und rechts
	for _, q in { { -27, 9, 13, 3 }, { 27, 8, 12, 2 }, { -16, 13, 10, 4 }, { 17, 12, 11, 3 } } do
		local c = at(q[2], 0) * V3(q[1], 0, 0)
		local a2 = outline(k, 7, rng)
		for i = 1, q[4] do
			local y0, y1 = Y + (i - 1) * 11, Y + i * 11
			local rr = q[3] * (1 - (i - 1) * 0.15)
			slab(k, ctx, "FallRock", a2, c.X, c.Z, rr, y0, y1 - 1.4, STRATA[math.min(i + 1, 5)])
			slab(k, ctx, "FallBand", a2, c.X, c.Z, rr * 1.05, y1 - 1.45, y1, if i % 2 == 0 then CREAM else SAND, FLAT)
		end
	end
	-- Oase
	local px, pz = sx * 148, 317
	local pool = outline(k, 9, rng)
	slab(k, ctx, "OasisRim", pool, px, pz, 22, Y, Y + 0.9, hex("#D89A5C"), { material = "Sand" })
	slab(k, ctx, "OasisStone", pool, px, pz, 19.4, Y, Y + 1.4, COPPER2, METAL)
	slab(k, ctx, "OasisWater", pool, px, pz, 18, Y, Y + 1.55, WATER2, FLAT)
	slab(k, ctx, "OasisWater", pool, px + sx * 2, pz + 2, 13, Y, Y + 1.65, WATER, FLAT)
	for i = 1, 8 do
		local a = i / 8 * TAU + 0.2
		boulder(k, ctx, px + math.cos(a) * 20.5, Y + 0.4, pz + math.sin(a) * 20.5, k.range(rng, 3, 5.5), rng, if i % 3 == 0 then OCHRE elseif i % 3 == 1 then RED else TERRA)
	end
	local drop = k.part(ctx, "FallMist", at(34, Y + 3), V3(12, 0.4, 4), CREAM, { transparency = 1 })
	mist(drop, hex("#D8FFFA"), 11, 6, 6, 3, 0.6)
	k.light(drop, hex("#6FF0E4"), 48, 1.5)
	tree(ctx, "Baum_Trias", sx * 127, Y + 0.6, 331, 27, sx * 0.7)
	tree(ctx, "Baum_Trias", sx * 168, Y + 0.6, 300, 21, sx * 2.1)
	-- Bäume auf den Absätzen
	tree(ctx, "Baum_Trias", sx * 187, -20, 326, 15, 1.2, true)
	tree(ctx, "Baum_Trias", sx * 160, 2, 355, 13, 2.6, true)
	tree(ctx, "Baum_Hoch_Trias", sx * 183, 22, 336, 17, 0.4, true)
end

--- Felsbogen aus Schichten (Horizont): zwei Beine, Bogen aus Blöcken. yaw dreht um die Mitte.
local function rockArch(k: any, ctx: any, x: number, y: number, z: number, span: number, h: number, yaw: number, rng: any)
	local f = CF(x, y, z) * ANG(0, yaw, 0)
	local n = 11
	local prev = nil :: Vector3?
	for i = 0, n do
		local t = i / n
		local a = math.pi * t
		local p = V3(-math.cos(a) * span / 2, math.sin(a) ^ 0.75 * h, 0)
		if prev then
			local mid = (prev + p) / 2
			local thick = span * (0.3 - 0.12 * math.sin(math.pi * (t - 0.5 / n)))
			local q = f * CFrame.lookAt(mid, p, Vector3.zAxis)
			k.part(ctx, "ArchRock", q * ANG(0, 0, rad(k.range(rng, -5, 5))), V3(span * 0.26, thick, (p - prev).Magnitude + thick * 0.35), STRATA[2 + i % 3], CLAY)
		end
		prev = p
	end
	for _, s in { -1, 1 } do
		local foot = f * V3(s * span * 0.5, 0, 0)
		local angles = outline(k, 7, rng)
		slab(k, ctx, "ArchFoot", angles, foot.X, foot.Z, span * 0.3, y, y + h * 0.22, STRATA[2])
		slab(k, ctx, "ArchBand", angles, foot.X, foot.Z, span * 0.315, y + h * 0.22, y + h * 0.26, CREAM, FLAT)
		slab(k, ctx, "ArchFoot", angles, foot.X, foot.Z, span * 0.24, y + h * 0.26, y + h * 0.46, STRATA[3])
	end
end

--- Horizont hinter den Tribünen: Tafelberge und ein Felsbogen (von der Glaswand über der Mauerkrone zu sehen).
local function horizon(k: any, ctx: any, rng: any)
	mesa(k, ctx, -150, -6, 500, 46, 168, 5, rng, 0.22)
	mesa(k, ctx, -86, -6, 540, 24, 128, 4, rng, 0.3)
	mesa(k, ctx, -330, -6, 500, 70, 190, 5, rng, 0.25)
	task.wait()
	rockArch(k, ctx, 150, -6, 490, 104, 148, rad(8), rng)
	mesa(k, ctx, 285, -6, 530, 60, 200, 5, rng, 0.25)
	mesa(k, ctx, 395, -6, 330, 56, 165, 4, rng, 0.28)
	mesa(k, ctx, -400, -6, 300, 58, 150, 4, rng, 0.28)
	task.wait()
end

--- Tor-Rahmen (West/Ost): Pfeiler aus Schichten, Balken, Bernstein (Licht), Feuerschalen davor.
local function gateFrame(k: any, ctx: any, sx: number)
	local cz = 208.2
	local x = sx * 197
	for _, sz in { -1, 1 } do
		local z = cz + sz * 18.5
		k.rect(ctx, "GateFrame", x - 4, x + 4, z - 4.5, z + 4.5, Y, Y + 7, DEEP, ROCK)
		k.rect(ctx, "GateFrame", x - 3.2, x + 3.2, z - 3.6, z + 3.6, Y + 7, 29, hex("#C67B48"), ROCK)
		flameBowl(k, ctx, sx * 186, Y, cz + sz * 24, 3)
	end
	k.rect(ctx, "GateBeam", x - 4, x + 4, cz - 25, cz + 25, 29, 36, TERRA, ROCK)
	k.rect(ctx, "GateBeam", x - 4.5, x + 4.5, cz - 26.5, cz + 26.5, 36, 38.5, CREAM, ROCK)
	local gem = k.part(ctx, "GateGem", CF(sx * 192.8, 32.5, cz) * ANG(rad(45), 0, 0), V3(1, 4.6, 4.6), GLOW, NEON)
	k.light(gem, AMBER, 50, 1.2)
end

function World.arena(k: any, ctx: any, env: any)
	local rng = env.rng
	restyle(env.folder, {
		Sand = { colors = { hex("#E9B06C") } },
		MidCircle = { colors = { COPPER }, material = Enum.Material.Metal },
		MidPoint = { colors = { AMBER } },
		StartLine = { colors = { CREAM } },
		StartTick = { colors = { CREAM } },
		FloorEdge = { colors = { hex("#8E4128") }, material = Enum.Material.Concrete },
		FloorBlob = { colors = { hex("#E1A662") }, material = Enum.Material.Sand },
		Crack = { colors = { hex("#D59C5C") } },
		Track = { colors = { hex("#DFA663") } },
		DryTuft = { colors = { hex("#9DA63E"), hex("#BFAF55") } },
		CraterScorch = { colors = { hex("#DCA05E") } },
		WallPanel = { colors = { hex("#B9583A"), hex("#AE5034") } },
		WallPillar = { colors = { hex("#7C3826") } },
		WallPlinth = { colors = { DARK } },
		WallCap = { colors = { hex("#F2CF98") } },
		Banner = { colors = { hex("#16988F") }, material = Enum.Material.SmoothPlastic },
		BannerTip = { colors = { hex("#16988F") }, material = Enum.Material.SmoothPlastic },
		BannerTrim = { colors = { hex("#FFC94A") }, material = Enum.Material.SmoothPlastic },
	})

	mosaic(k, ctx)
	fighterPad(k, ctx, -1)
	fighterPad(k, ctx, 1)
	water(k, ctx)
	road(k, ctx, 72, 144, 10.6, rng)
	for _, sx in { -1, 1 } do
		-- Fussspuren vom Tor zum Kämpfer-Platz
		for i = 0, 2 do
			claw(k, ctx, CF(sx * (170 - i * 23), Y, 209 + (if i % 2 == 0 then 3.4 else -3.4)) * ANG(0, sx * rad(90), 0), 12, 0.24, hex("#B4683A"))
		end
		gateFrame(k, ctx, sx)
	end
	task.wait()
	canyons(k, ctx, env, rng)
	task.wait()
	frieze(k, ctx, env)
	task.wait()
	fossilWall(k, ctx, rng)
	scaffold(k, ctx, -126, 356, 1, rng)
	scaffold(k, ctx, 116, 356, -1, rng)
	trench(k, ctx, -62, 320, 22, 15, 2, rng)
	trench(k, ctx, 62, 320, 22, 15, 1, rng)
	for _, x in { -46, 46 } do
		-- Scheinwerfer am Graben strahlen das Skelett an
		k.disc(ctx, "UplightFoot", x, 346, 5, Y, Y + 1.4, COPPER2, METAL)
		local bulb = k.part(ctx, "Uplight", CF(x, Y + 2.4, 346) * ANG(rad(-30), 0, 0), V3(3.4, 1.8, 2.6), GLOW, NEON)
		k.light(bulb, hex("#FFB870"), 60, 2)
	end
	task.wait()
	cascade(k, ctx, 1, rng)
	cascade(k, ctx, -1, rng)
	task.wait()

	-- Dino-Nest am Rand der West-Oase, Bäume und Brocken im Norden
	local th = { trunk = hex("#8A5A35"), foliage = GREEN, foliage2 = GREEN2 }
	k.nest(ctx, -170, Y, 282, 9, th, rng, { CREAM, hex("#F2A65A"), hex("#E9775A") }, 3)
	for _, sx in { -1, 1 } do
		tree(ctx, "Baum_Trias", sx * 158, Y, 122, 25, sx * 1.3)
		tree(ctx, "Baum_Trias", sx * 112, Y, 96, 19, sx * 2.4)
		boulder(k, ctx, sx * 150, Y, 108, 8, rng, OCHRE)
		boulder(k, ctx, sx * 188, Y, 250, 8, rng, OCHRE)
		boulder(k, ctx, sx * 187, Y, 170, 9, rng, TERRA)
	end
	horizon(k, ctx, rng)

	local haze = k.part(ctx, "DustField", CF(0, Y + 2, 230), V3(280, 0.2, 220), CREAM, { transparency = 1 })
	mist(haze, hex("#F2C896"), 16, 5, 3, 9, 0.88)
end

-- Blender-Modelle (ServerStorage.MapModels.Hero), gesetzt von Upscale.Hero.
World.heroes = {
	lobby = {
		-- Wand-Fossil an der Felswand über der Tribüne
		{ model = "KreideFossil", cf = CFrame.new(93.5, 48, -154.5) * CFrame.Angles(0, math.rad(64.5), 0) * CFrame.new(-2.9, 0, -5), scale = 0.42, back = Color3.fromHex("6B4A38"), replace = { "FossilBone", "FossilEye" }, radius = 40 },
		-- 19.12.2026 (Wunsch des Nutzers): am alten Platz (-66, -40) steht das Gruppen-Schild, darum steht die Statue daneben
		{ model = "TriasStatue", cf = CFrame.lookAt(Vector3.new(-46, 0, -46), Vector3.new(-10, 0, -14)), scale = 0.65, replace = { "Statue" }, replaceAt = Vector3.new(-66, 0, -40), radius = 14, collide = true },
		{ model = "TriasStatueB", cf = CFrame.lookAt(Vector3.new(66, 0, -40), Vector3.new(10, 0, -14)), scale = 0.85, replace = { "Statue" }, radius = 14, collide = true },
	},
	arena = {
		{ model = "TriasSkelett", cf = CFrame.new(0, -40, 369), scale = 1,
			replace = { "FossilSpine", "FossilRib", "FossilHip", "FossilLeg", "FossilJoint", "FossilToe", "FossilSkull", "FossilEye", "FossilTooth", "FossilRock" }, radius = 140 },
	},
}

return World
