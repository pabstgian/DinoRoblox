--!strict
--[[
	Upscale/Jura – überwucherter Dschungel-Tempel (19.12.2026, Runde 2). Vertrag: siehe Upscale.
	Leitidee: leuchtend türkises Wasser ordnet den Raum (wie die Lava in Feuer), Zeichen ist der Ammonit.
	Lobby: zwei Quellen speisen Rinnen um den Portal-Platz bis in Seerosen-Becken, Wasseradern an den Tribünen-Stufen,
	       Stufen-Fälle an den Arena-Mauern, Wurzeln, Vorlagen-Bäume und Farne hinter der Mauer, Leuchtpflanzen, Libellen.
	Arena: Plattenplatz mit Leucht-Ammonit und Ring-Graben, Bäche von vier Eck-Fällen und vom Dino-Kopf, Prachtwege zu den
	       Toren, Ammoniten-Relief mit Trog unter dem Glas, Wurzeln über den Mauern, Glyphen an den Pfeilern, Farnwald.
	Kampfzone (x ±130, z 139..299): nur Auflagen bis 0.3 über dem Boden.
	Der Dino-Kopf (Teile Head*) kann durch ein Blender-Modell ersetzt werden (World.heroes), Fall* und Pool* bleiben.
]]
local World = {}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad
local TAU = math.pi * 2
local hex = Color3.fromHex

local DARK = hex("#33803C")
local MID = hex("#4F9E40")
local LIGHT = hex("#86C94F")
local BARK = hex("#6E5236")
local STONE = hex("#A9B09A")
local STONE_D = hex("#7C8873")
local CREAM = hex("#E9E3B4")
local WATER = hex("#43CFE0")
local FOAM = hex("#E4FAFF")
local LEAF = { material = "LeafyGrass" }
local MOSS = { material = "Grass" }
local SLATE = { material = "Slate" }
local ROCK = { material = "Rock" }
local WOOD = { material = "Wood" }

---------------------------------------------------------------------------
-- Bausteine
---------------------------------------------------------------------------

--- Flacher Streifen von p nach q (Breite w, Dicke t), flache Seite nach oben.
local function plank(k: any, ctx: any, name: string, p: Vector3, q: Vector3, w: number, t: number, col: Color3, opts: any)
	local d = q - p
	return k.part(ctx, name, CFrame.lookAt((p + q) / 2, q, Vector3.yAxis), V3(w, t, d.Magnitude), col, opts)
end

--- Spitz zulaufendes Blatt: zwei Keile beiderseits der Mittelrippe, ab base in Richtung d.
local function blade(k: any, ctx: any, name: string, base: Vector3, d: Vector3, w: number, len: number, t: number, c1: Color3, c2: Color3, opts: any)
	local side = d:Cross(Vector3.yAxis).Unit
	for _, s in { -1, 1 } do
		local yv = side * s
		local zv = -d
		local cf = CFrame.fromMatrix(base + d * (len / 2) + yv * (w / 4), yv:Cross(zv), yv, zv)
		local o = table.clone(opts)
		o.shape = "Wedge"
		k.part(ctx, name, cf, V3(t, w / 2, len), if s < 0 then c1 else c2, o)
	end
end

--- Laub-Polster: zwei gekreuzte Platten und eine helle Kappe.
local function pad(k: any, ctx: any, p: Vector3, r: number, hg: number, yaw: number, col: Color3)
	local s = r * 1.5
	k.part(ctx, "JungleLeaves", CF(p) * ANG(0, yaw, 0), V3(s, hg, s), col, LEAF)
	k.part(ctx, "JungleLeaves", CF(p + V3(0, hg * 0.08, 0)) * ANG(0, yaw + rad(45), 0), V3(s, hg * 0.72, s), k.tone(col, 0.06), LEAF)
	k.part(ctx, "JungleLeaves", CF(p + V3(0, hg * 0.62, 0)) * ANG(0, yaw + rad(22), 0), V3(s * 0.72, hg * 0.5, s * 0.72), col:Lerp(LIGHT, 0.6), LEAF)
end

--- Moos-Fleck auf dem Boden: zwei gedrehte Platten, verschieden hoch (gegen Flimmern).
local function mossPatch(k: any, ctx: any, x: number, y: number, z: number, s: number, top: number, rng: any, col: Color3)
	local yaw = k.range(rng, 0, TAU)
	k.part(ctx, "MossPatch", CF(x, y + top / 2, z) * ANG(0, yaw, 0), V3(s, top, s * 0.66), col, MOSS)
	k.part(ctx, "MossPatch", CF(x + s * 0.16, y + top * 0.35, z - s * 0.12) * ANG(0, yaw + 0.9, 0), V3(s * 0.92, top * 0.7, s * 0.6), k.tone(col, 0.08), MOSS)
end

--- Ammonit als Spirale aus Balken in der Ebene von cf (lokal X/Z), Höhe th.
local function ammonite(k: any, ctx: any, cf: CFrame, R: number, segs: number, th: number, c1: Color3, c2: Color3, opts: any)
	local prev: Vector3? = nil
	for i = 0, segs do
		local t = i / segs
		local a = t * TAU * 2.35
		local r = R * (0.1 + 0.9 * t ^ 1.25)
		local w = R * (0.07 + 0.2 * t)
		local p = V3(math.cos(a), 0, math.sin(a)) * (r - w / 2)
		if prev then
			local dd = p - prev
			k.part(ctx, "Ammonit", cf * CFrame.lookAt((p + prev) / 2, p), V3(w, th * (if i % 2 == 0 then 1 else 0.8), dd.Magnitude * 1.12), if i % 2 == 0 then c1 else c2, opts)
		end
		prev = p
	end
end

--- Glühwürmchen in einem Quader (unsichtbarer Anker).
local function fireflies(k: any, ctx: any, c: Vector3, size: Vector3, rate: number)
	local p = k.part(ctx, "FireflyArea", CF(c), size, LIGHT, { transparency = 1 })
	local e = Instance.new("ParticleEmitter")
	e.Name = "Fireflies"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Color = ColorSequence.new(hex("#F4FF8A"), hex("#A6FF5C"))
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Rate = rate
	e.Lifetime = NumberRange.new(5, 8)
	e.Speed = NumberRange.new(0.4, 1.4)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = V3(0, 0.12, 0)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.75), NumberSequenceKeypoint.new(0.6, 0.45), NumberSequenceKeypoint.new(0.8, 0.8), NumberSequenceKeypoint.new(1, 0) })
	e.Parent = p
end

--- Wasser-Gischt.
local function mist(k: any, ctx: any, c: Vector3, size: Vector3, s: number, rate: number)
	local p = k.part(ctx, "MistArea", CF(c), size, FOAM, { transparency = 1 })
	local e = Instance.new("ParticleEmitter")
	e.Name = "Mist"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Shape = Enum.ParticleEmitterShape.Box
	e.Color = ColorSequence.new(FOAM)
	e.LightEmission = 0.4
	e.Rate = rate
	e.Lifetime = NumberRange.new(2, 3.5)
	e.Speed = NumberRange.new(1.5, 4)
	e.SpreadAngle = Vector2.new(60, 60)
	e.Rotation = NumberRange.new(0, 360)
	e.Size = NumberSequence.new(s * 0.5, s * 1.5)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.7), NumberSequenceKeypoint.new(1, 1) })
	e.Parent = p
end

--- Leuchtpilze.
local function shrooms(k: any, ctx: any, x: number, y: number, z: number, s: number)
	for i, q in { { 0, 0, 1 }, { 0.9, 0.5, 0.65 } } do
		local px, pz, t = x + q[1] * s, z + q[2] * s, q[3] * s
		k.disc(ctx, "ShroomStem", px, pz, t * 0.28, y, y + t * 0.9, CREAM)
		k.disc(ctx, "ShroomCap", px, pz, t * (if i == 1 then 1 else 1.1), y + t * 0.9, y + t * 1.2, hex("#5FF0C0"), { material = "Neon" })
	end
end

--- Bestehende Teile umfärben: map[Name] = { Farbe, Material? }.
local function repaint(folder: Instance, map: { [string]: any })
	for _, p in folder:GetDescendants() do
		if p:IsA("BasePart") then
			local m = map[p.Name]
			if m then
				p.Color = m[1]
				if m[2] then
					p.Material = m[2]
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Runde 2: leuchtendes Wasser, Vorlagen-Bäume, Wurzeln, Leuchtpflanzen
---------------------------------------------------------------------------

-- Neon wirkt heller als der Farbwert, darum sind die Stufen bewusst dunkel (W1 = tief, W4 = Glanzkante).
local W1 = hex("#04484C")
local W2 = hex("#08706C")
local W3 = hex("#1FA896")
local W4 = hex("#86E4C8")
local GOLD = hex("#E3B549")
local BED = hex("#2E4A3A")
local STONE_WET = hex("#5D6C5C")
local PINK = hex("#B02C78")
local ROOT = hex("#83704C")
local NEON = { material = "Neon" }
local METAL = { material = "Metal" }

--- Flache Auflage: Oberkante `top` über der Ebene von cf, Breite sx, Länge sz.
local function flat(k: any, ctx: any, name: string, cf: CFrame, sx: number, sz: number, top: number, col: Color3, opts: any?)
	return k.part(ctx, name, cf * CF(0, top - 0.2, 0), V3(sx, 0.4, sz), col, opts)
end

--- Kubische Bezier-Kurve als Punktliste.
local function curve(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: number): { Vector3 }
	local pts = {}
	for i = 0, n do
		local t = i / n
		local u = 1 - t
		pts[i + 1] = a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + d * (t * t * t)
	end
	return pts
end

--- Bachlauf entlang pts (y = Boden): nasses Bett, Wasser in drei Helligkeiten, Uferplatten. Höchstens 0.3 hoch.
local function creek(k: any, ctx: any, rng: any, pts: { Vector3 }, w: number, bank: number)
	for i = 1, #pts - 1 do
		local p, q = pts[i], pts[i + 1]
		local len = (q - p).Magnitude
		local cf = CFrame.lookAt((p + q) / 2, q)
		flat(k, ctx, "CreekBed", cf, w + bank * 1.7, len + w * 0.3, 0.1, BED, MOSS)
		flat(k, ctx, "CreekWater", cf, w, len + w * 0.22, 0.16, W1, NEON)
		local sway = math.sin(i * 1.3) * w * 0.13
		flat(k, ctx, "CreekFlow", cf * CF(sway, 0, 0), w * 0.46, len + w * 0.12, 0.21, W2, NEON)
		flat(k, ctx, "CreekGlint", cf * CF(sway * 1.5, 0, 0) * ANG(0, rad(k.range(rng, -3, 3)), 0), w * 0.12, len * 1.02, 0.26, W3, NEON)
		for _, s in { -1, 1 } do
			local n = math.max(1, math.floor(len / 5.2 + 0.5))
			for j = 1, n do
				local along = ((j - 0.5) / n - 0.5) * len
				local green = k.range(rng, 0, 1) > 0.72
				flat(k, ctx, "CreekStone", cf * CF(s * (w / 2 + bank / 2 - 0.15), 0, along) * ANG(0, rad(k.range(rng, -7, 7)), 0), bank * k.range(rng, 0.8, 1.1), len / n - 0.5, if j % 2 == 0 then 0.24 else 0.3, if green then hex("#5F9140") else k.tone(STONE, k.range(rng, -0.22, 0.02)), if green then MOSS else SLATE)
			end
		end
	end
end

--- Gerade Tempel-Rinne von p nach q: dunkle Steinfassung, leuchtender Kern.
local function gutter(k: any, ctx: any, p: Vector3, q: Vector3, w: number)
	local len = (q - p).Magnitude
	local cf = CFrame.lookAt((p + q) / 2, q)
	local n = math.max(1, math.floor(len / 9 + 0.5))
	for i = 1, n do
		flat(k, ctx, "GutterCurb", cf * CF(0, 0, ((i - 0.5) / n - 0.5) * len), w + 2.6, len / n - 0.35, if i % 2 == 0 then 0.1 else 0.15, k.tone(STONE_WET, if i % 2 == 0 then -0.12 else 0), SLATE)
	end
	flat(k, ctx, "GutterWater", cf, w, len, 0.21, W2, NEON)
	flat(k, ctx, "GutterGlint", cf, w * 0.26, len, 0.27, W4, NEON)
end

--- Ring-Graben um c: Wasser zwischen zwei Steinkränzen. open[i] = true lässt die Steine am Segment i weg.
local function moat(k: any, ctx: any, rng: any, c: Vector3, r: number, w: number, n: number, openIn: any, openOut: any)
	for i = 1, n do
		local a = i / n * TAU
		local cf = CF(c) * ANG(0, -a, 0) -- lokal +X zeigt nach aussen
		local arc = TAU / n
		local sway = math.sin(i * 0.9) * w
		flat(k, ctx, "MoatWater", cf * CF(r, 0, 0), w + 0.4, (r + w / 2) * arc + 0.3, 0.12, W1, NEON)
		flat(k, ctx, "MoatFlow", cf * CF(r + sway * 0.1, 0, 0), w * 0.42, r * arc + 0.5, 0.18, W2, NEON)
		flat(k, ctx, "MoatGlint", cf * CF(r + sway * 0.14, 0, 0), w * 0.12, r * arc + 0.4, 0.23, W3, NEON)
		for s, q in { r - w / 2 - 0.8, r + w / 2 + 0.9 } do
			if not (if s == 1 then openIn else openOut)[i] then
				flat(k, ctx, "MoatCurb", cf * CF(q, 0, 0), 2, q * arc - 0.35, if (i + s) % 2 == 0 then 0.25 else 0.3, k.tone(STONE, k.range(rng, -0.16, 0.02)), SLATE)
			end
		end
	end
end

--- Leuchtspirale passend zu `ammonite` (gleiche Formel), liegt an der Aussenkante der Windung.
local function glowSpiral(k: any, ctx: any, cf: CFrame, R: number, segs: number, th: number, w: number, phase: number)
	local prev: Vector3? = nil
	for i = 0, segs do
		local t = i / segs
		local a = t * TAU * 2.35 + phase
		local r = R * (0.1 + 0.9 * t ^ 1.25) + w * 0.35
		local p = V3(math.cos(a), 0, math.sin(a)) * r
		if prev then
			local dd = p - prev
			k.part(ctx, "SpiralGlow", cf * CFrame.lookAt((p + prev) / 2, p), V3(w * (0.6 + 0.6 * t), th, dd.Magnitude * 1.1), W2:Lerp(W4, 1 - t), NEON)
		end
		prev = p
	end
end

--- Vorlagen-Baum aus ServerStorage.MapModels.Trees (Pivot = Stammfuss), Fuss 0.4 im Boden.
local function tree(ctx: any, name: string, x: number, y: number, z: number, scale: number, yaw: number)
	local lib = game:GetService("ServerStorage"):FindFirstChild("MapModels")
	local trees = lib and lib:FindFirstChild("Trees")
	local src = trees and trees:FindFirstChild(name)
	if not (src and src:IsA("Model")) then
		return
	end
	local model = src:Clone()
	model:ScaleTo(scale)
	model:PivotTo(ctx.origin * CF(x, y - 0.4, z) * ANG(0, rad(yaw), 0))
	model:SetAttribute("ZFixSkip", true)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			ctx.counter.n += 1
		end
	end
	model.Parent = ctx.parent
end

--- Leuchtwasser, Blätter und Deko ohne deckungsgleiche Muster in einen Ordner, den ZFix auslässt (schnellerer Start).
local QUIET = { "Vine", "Fern", "Bell", "Fly", "Cattail", "Lotus", "WallRoot", "RootMoss", "Relief", "Glyph", "Shroom" }
local function settle(ctx: any)
	local quiet = Instance.new("Folder")
	quiet.Name = "Ruhig"
	quiet:SetAttribute("ZFixSkip", true)
	for _, p in ctx.parent:GetChildren() do
		if p:IsA("BasePart") then
			local move = p.Material == Enum.Material.Neon
			for _, prefix in QUIET do
				move = move or string.sub(p.Name, 1, #prefix) == prefix
			end
			if move then
				p.Parent = quiet
			end
		end
	end
	quiet.Parent = ctx.parent
end

--- Knorrige Wurzel über die Mauer: f = Mauerkrone (Blick in den Raum), Länge L, Durchmesser d.
local function wallRoot(k: any, ctx: any, rng: any, f: CFrame, L: number, d: number)
	local c = { parent = ctx.parent, origin = ctx.origin * f, counter = ctx.counter, material = ctx.material }
	local BALL = { material = "Wood", shape = "Ball" }
	local function strand(p: Vector3, len: number, d0: number, drift: number, n: number, side: number): { Vector3 }
		local pts = { p }
		local x = p.X
		for i = 1, n do
			local t = i / n
			x += drift * len / n + side * math.sin(i * 1.7 + p.X) * d0 * 0.5
			local q = V3(x, p.Y - len * t, p.Z - d0 * 0.12 * (i % 2))
			local col = k.tone(ROOT, k.range(rng, -0.16, 0.06))
			local dd = d0 * (1 - 0.68 * t)
			k.rod(c, "WallRoot", pts[i], q, dd + d0 * 0.08, col, WOOD)
			k.part(c, "WallRoot", CF(q), V3(dd, dd, dd), col, BALL)
			pts[i + 1] = q
		end
		return pts
	end
	k.rod(c, "WallRoot", V3(-d * 0.6, 1.2, 5), V3(0, 1.4, -d * 0.35), d * 1.25, ROOT, WOOD)
	k.part(c, "WallRoot", CF(0, 1.4, -d * 0.35), V3(d, d, d) * 1.25, ROOT, BALL)
	local main = strand(V3(0, 1.4, -d * 0.35), L, d, k.range(rng, -0.08, 0.08), 8, 1)
	strand(main[3], L * 0.5, d * 0.62, 0.42, 5, 0.7)
	strand(main[4], L * 0.42, d * 0.55, -0.46, 5, -0.7)
	for i, q in { { 1, 0.74, 0.72, 0.1 }, { -1, 0.62, 0.66, -0.14 }, { 1.9, 0.46, 0.5, 0.3 }, { -1.9, 0.36, 0.46, -0.3 } } do
		k.rod(c, "WallRoot", V3(q[1] * d * 0.5, 1.2, 4), V3(q[1] * d * 0.85, 1, -d * 0.3), d * q[3] * 1.1, k.tone(ROOT, -0.06), WOOD)
		strand(V3(q[1] * d * 0.85, 1, -d * 0.3), L * q[2], d * q[3], q[4], 6, if i % 2 == 0 then 0.9 else -0.9)
	end
	k.part(c, "RootMoss", CF(0, d * 0.75, 1) * ANG(0, rad(6), rad(4)), V3(d * 4.6, d * 0.45, d * 1.3), DARK, LEAF)
	for i, q in { main[1], main[3], main[5] } do
		k.part(c, "RootMoss", CF(q + V3(0, d * 0.35, -d * 0.2)) * ANG(rad(12), rad(i * 25), rad(i * 6)), V3(d * (1.9 - i * 0.2), d * 0.7, d * 1.25), if i % 2 == 0 then MID else DARK, LEAF)
	end
end

--- Ranken-Vorhang: schmale Stränge verschiedener Länge mit Blattbüscheln. f = Oberkante, Blick in den Raum.
local function vines(k: any, ctx: any, rng: any, f: CFrame, w: number, L: number, n: number)
	for i = 1, n do
		local x = ((i - 0.5) / n - 0.5) * w + k.range(rng, -0.4, 0.4)
		local mid = 1 - math.abs(i - (n + 1) / 2) / n
		local len = L * k.range(rng, 0.4, 1) * (0.5 + 0.6 * mid)
		local col = if i % 3 == 0 then MID:Lerp(LIGHT, 0.35) elseif i % 3 == 1 then DARK else MID
		local ww = w / n * k.range(rng, 0.75, 1.15)
		local zo = -0.35 - (i % 3) * 0.3
		k.part(ctx, "VineStrand", f * CF(x, -len / 2, zo), V3(ww, len, 0.7), col, LEAF)
		k.part(ctx, "VineLeaf", f * CF(x, -len * 0.55, zo - 0.35) * ANG(rad(-16), 0, rad(45)), V3(ww * 1.05, ww * 1.05, 0.7), k.tone(col, 0.1), LEAF)
		k.part(ctx, "VineLeaf", f * CF(x, -len, zo - 0.25) * ANG(rad(-20), 0, rad(45)), V3(ww * 0.95, ww * 0.95, 0.8), k.tone(col, 0.14), LEAF)
	end
end

--- Farn mit geknickten, spitz auslaufenden Wedeln (5 Teile je Wedel).
local function bigFern(k: any, ctx: any, x: number, y: number, z: number, L: number, n: number, rng: any)
	local a0 = k.range(rng, 0, TAU)
	for i = 1, n do
		local a = a0 + i / n * TAU + k.range(rng, -0.12, 0.12)
		local even = i % 2 == 0
		local l = L * (if even then 1 else 0.74)
		local dir = V3(math.cos(a), 0, math.sin(a))
		local p0 = V3(x, y - 0.4, z)
		local p1 = p0 + dir * (l * 0.3) + V3(0, l * (if even then 0.42 else 0.56), 0)
		local p2 = p1 + dir * (l * 0.34) + V3(0, l * (if even then 0.1 else 0.2), 0)
		local col = if even then DARK:Lerp(MID, k.range(rng, 0, 0.35)) else MID:Lerp(LIGHT, k.range(rng, 0.1, 0.45))
		plank(k, ctx, "FernRib", p0, p1, l * 0.1, l * 0.05, k.tone(col, -0.2), MOSS)
		local mid = CFrame.lookAt((p1 + p2) / 2, p2, Vector3.yAxis)
		for _, s in { -1, 1 } do
			k.part(ctx, "FernLeaf", mid * ANG(0, 0, rad(s * 16)) * CF(s * l * 0.07, 0, 0), V3(l * 0.15, l * 0.03, (p2 - p1).Magnitude * 1.06), if s < 0 then col else k.tone(col, 0.09), LEAF)
		end
		blade(k, ctx, "FernLeaf", p2 - dir * (l * 0.02), (dir + V3(0, if even then -0.62 else -0.3, 0)).Unit, l * 0.28, l * 0.42, l * 0.03, col, k.tone(col, 0.12), LEAF)
	end
end

--- Leuchtglocken: gebogene Stiele mit hängenden Blüten.
local function bells(k: any, ctx: any, x: number, y: number, z: number, h: number, col: Color3)
	for i = 1, 3 do
		local a = i * 2.1 + x
		local hh = h * (1.15 - i * 0.2)
		local d = V3(math.cos(a), 0, math.sin(a))
		local p0 = V3(x, y - 0.2, z) + d * 0.5
		local p1 = p0 + V3(0, hh * 0.8, 0) + d * (hh * 0.12)
		local p2 = p1 + d * (hh * 0.36) + V3(0, hh * 0.1, 0)
		k.beam(ctx, "BellStem", p0, p1, hh * 0.06, DARK, MOSS)
		k.beam(ctx, "BellStem", p1, p2, hh * 0.05, MID, MOSS)
		local s = hh * 0.24
		k.part(ctx, "BellCup", CF(p2 - V3(0, s * 0.5, 0)) * ANG(0, a, 0), V3(s, s, s), col, NEON)
		k.part(ctx, "BellCup", CF(p2 - V3(0, s * 1.1, 0)) * ANG(0, a + 0.8, 0), V3(s * 1.35, s * 0.35, s * 1.35), k.tone(col, 0.25), NEON)
	end
end

--- Libelle, sitzt auf einem Rohrkolben. h = Höhe des Kolbens, s = Körperlänge.
local function dragonfly(k: any, ctx: any, x: number, y: number, z: number, h: number, s: number, yaw: number, col: Color3)
	k.beam(ctx, "CattailStem", V3(x, y - 0.3, z), V3(x, y + h, z), s * 0.07, DARK, MOSS)
	k.disc(ctx, "CattailHead", x, z, s * 0.2, y + h - s * 0.5, y + h, BARK, WOOD)
	k.beam(ctx, "CattailStem", V3(x + s * 0.3, y - 0.3, z + s * 0.2), V3(x + s * 0.6, y + h * 0.72, z + s * 0.35), s * 0.06, MID, MOSS)
	local f = CF(x, y + h + s * 0.1, z) * ANG(0, rad(yaw), 0) * ANG(rad(8), 0, 0)
	k.part(ctx, "FlyBody", f * CF(0, 0, s * 0.22), V3(s * 0.09, s * 0.09, s * 0.62), col, NEON)
	k.part(ctx, "FlyBody", f * CF(0, s * 0.02, -s * 0.16), V3(s * 0.17, s * 0.17, s * 0.24), k.tone(col, -0.35))
	k.part(ctx, "FlyEyes", f * CF(0, s * 0.02, -s * 0.33), V3(s * 0.2, s * 0.15, s * 0.12), W4, NEON)
	for _, e in { -1, 1 } do
		k.part(ctx, "FlyWing", f * CF(e * s * 0.38, s * 0.12, -s * 0.2) * ANG(0, rad(e * 14), rad(e * 12)), V3(s * 0.62, s * 0.05, s * 0.15), W3, { material = "Neon", transparency = 0.25 })
		k.part(ctx, "FlyWing", f * CF(e * s * 0.35, s * 0.1, 0) * ANG(0, rad(e * -16), rad(e * 8)), V3(s * 0.56, s * 0.05, s * 0.17), W2, { material = "Neon", transparency = 0.25 })
	end
end

--- Lotus-Laterne: Steinsockel, Schaft, Blütenkelch mit Leuchtkern.
local function lotusLamp(k: any, ctx: any, x: number, y: number, z: number, s: number)
	k.part(ctx, "LotusBase", CF(x, y + 0.6 * s, z), V3(3.4, 1.2, 3.4) * s, STONE_WET, SLATE)
	k.part(ctx, "LotusBase", CF(x, y + 1.5 * s, z) * ANG(0, rad(45), 0), V3(2.2, 0.8, 2.2) * s, GOLD, METAL)
	k.part(ctx, "LotusShaft", CF(x, y + 4.2 * s, z), V3(1.5, 5, 1.5) * s, STONE, SLATE)
	k.part(ctx, "LotusBase", CF(x, y + 6.9 * s, z) * ANG(0, rad(45), 0), V3(2.2, 0.6, 2.2) * s, GOLD, METAL)
	for i = 1, 6 do
		k.part(ctx, "LotusPetal", CF(x, y + 8.1 * s, z) * ANG(0, i / 6 * TAU, 0) * CF(0, 0, -1.25 * s) * ANG(rad(-28), 0, 0) * ANG(0, math.pi, 0), V3(1.5, 2.6, 0.6) * s, if i % 2 == 0 then hex("#2C9C86") else hex("#4FBF9A"), { shape = "Wedge" })
	end
	k.part(ctx, "LotusCore", CF(x, y + 8.5 * s, z), V3(2, 2, 2) * s, W3, { material = "Neon", shape = "Ball" })
end

--[[
	Stufen-Wasserfall an einer Mauer. f = Mauerfuss (Boden, Blick in den Raum), H Höhe, w Breite, h1 Höhe des Absatzes.
	depth = wie weit der Absatz vorsteht, basin = Radius des Beckens (nil: ohne Becken).
]]
local function cascade(k: any, ctx: any, rng: any, f: CFrame, H: number, w: number, h1: number, depth: number, basin: number?)
	local function b(name: string, x: number, y: number, z: number, sx: number, sy: number, sz: number, col: Color3, opts: any?, rot: CFrame?)
		return k.part(ctx, name, f * CF(x, y, -z) * (rot or CF()), V3(sx, sy, sz), col, opts)
	end
	-- Fels-Rahmen links und rechts, nach unten breiter
	for _, s in { -1, 1 } do
		local n = math.floor(H / 15)
		for i = 0, n - 1 do
			local t = i / n
			local sx = w * 0.42 + (1 - t) * w * 0.5 + k.range(rng, -0.1, 0.12) * w
			local sy = H / n + k.range(rng, 1, 4)
			local sz = (0.42 + (1 - t) * 0.62) * w + k.range(rng, 0, 0.14) * w
			b("CascadeRock", s * (w / 2 + sx * 0.44), (i + 0.5) * H / n, sz * 0.42, sx, sy, sz, k.tone(hex("#80916B"), k.range(rng, -0.1, 0.12)), ROCK, ANG(rad(k.range(rng, -4, 4)), rad(s * k.range(rng, 2, 14)), rad(k.range(rng, -5, 5))))
			if i < n - 1 then
				b("CascadeMoss", s * (w / 2 + sx * 0.52), (i + 1) * H / n + 0.6, sz * 0.52, sx * 1.02, w * 0.13, sz * 0.95, if i % 2 == 1 then MID else DARK, LEAF, ANG(rad(-8), rad(s * 8), rad(s * -6)))
			end
		end
	end
	-- Krone
	b("CascadeLip", 0, H - 0.6, 1.6, w + 7, 3.4, 6, k.tone(STONE_D, -0.08), ROCK)
	b("CascadeTop", 0, H + 1.2, 2.4, w * 0.92, 0.5, 5.6, W3, NEON)
	for _, s in { -1, 1 } do
		b("CascadeMoss", s * (w / 2 + 2), H + 1.5, 2.4, 5, 1.6, 6.4, if s < 0 then MID else DARK, LEAF, ANG(0, rad(s * 12), rad(s * -7)))
	end
	-- oberer Fall, Absatz, unterer Fall
	local function fall(y0: number, y1: number, z: number, ww: number)
		local h, m = y1 - y0, (y0 + y1) / 2
		b("CascadeSheet", 0, m, z, ww, h, 0.8, W1, NEON)
		b("CascadeFlow", -ww * 0.04, m, z + 0.35, ww * 0.66, h, 0.6, W2, NEON)
		for i, q in { { -0.42, 0.05 }, { -0.33, 0.07 }, { -0.22, 0.035 }, { -0.12, 0.08 }, { -0.02, 0.03 }, { 0.09, 0.06 }, { 0.19, 0.03 }, { 0.29, 0.08 }, { 0.4, 0.045 } } do
			local hh = h * k.range(rng, 0.45, 0.95)
			b("CascadeStreak", q[1] * ww, if i % 2 == 0 then y1 - hh / 2 else y0 + hh / 2, z + 0.7 + (i % 3) * 0.08, q[2] * ww, hh, 0.35, if i % 4 == 0 then W4 else W3, NEON)
		end
	end
	fall(h1, H, 3.4, w)
	b("CascadeShelf", 0, h1 - 2.6, depth / 2 + 0.4, w * 2.1, 4.4, depth + 1.5, k.tone(STONE_D, 0.08), ROCK)
	b("CascadeShelf", w * 0.1, h1 - 7, depth * 0.36, w * 1.3, 6, depth * 0.85, k.tone(STONE_D, -0.16), ROCK, ANG(rad(5), rad(4), rad(-3)))
	b("CascadePool", 0, h1 - 0.2, depth / 2 + 1.6, w * 1.12, 0.5, depth - 1.2, W2, NEON)
	b("CascadeFoam", 0, h1 + 0.2, 5, w * 0.9, 0.5, 2.6, W4, NEON)
	for _, s in { -1, 1 } do
		b("CascadeShelfRock", s * w * 0.74, h1 + 1, depth * 0.55, w * 0.34, 4.6, depth * 0.8, k.tone(STONE_D, k.range(rng, -0.12, 0.06)), ROCK, ANG(rad(4), rad(s * 14), rad(s * 5)))
		b("CascadeMoss", s * w * 0.76, h1 + 3.4, depth * 0.55, w * 0.36, 1.2, depth * 0.7, MID, LEAF, ANG(rad(4), rad(s * 20), rad(s * 5)))
		vines(k, ctx, rng, f * CF(s * w * 0.74, h1 - 0.4, -(depth + 1)), w * 0.3, h1 * 0.42, 3)
	end
	fall(0, h1 - 0.1, depth + 0.9, w * 1.14)
	if basin then
		local c = f * CF(0, 0, -(depth + 1 + basin * 0.72))
		local l = c.Position
		k.disc(ctx, "BasinBed", l.X, l.Z, basin * 2 + 4, l.Y - 0.2, l.Y + 0.5, BED, ROCK)
		k.disc(ctx, "BasinWater", l.X, l.Z, basin * 2, l.Y, l.Y + 0.9, W1, NEON)
		k.disc(ctx, "BasinFlow", l.X, l.Z, basin * 1.45, l.Y, l.Y + 0.97, W2, NEON)
		local foam = (f * CF(0, 0, -(depth + 2.5))).Position
		k.disc(ctx, "BasinFoam", foam.X, foam.Z, w * 1.25, l.Y, l.Y + 1.06, W3, NEON)
		k.disc(ctx, "BasinFoam", foam.X, foam.Z, w * 0.75, l.Y, l.Y + 1.16, W4, NEON)
		for i = 1, 13 do
			-- Lücke vorn (lokal -Z): dort läuft der Bach los
			local a = rad(-66 + (i - 0.5) / 13 * 312)
			local s = k.range(rng, 0.8, 1.35)
			local green = i % 4 == 2
			k.part(ctx, "BasinRim", c * CF(math.cos(a) * (basin + 1.2), 0.9 * s, math.sin(a) * (basin + 1.2)) * ANG(rad(k.range(rng, -9, 9)), -a + rad(k.range(rng, -10, 10)), rad(k.range(rng, -9, 9))), V3(3.8 * s, 2.9 * s, basin * 0.47), if green then MID else k.tone(STONE, k.range(rng, -0.26, -0.04)), if green then MOSS else ROCK)
		end
		-- Überlauf in den Bach
		k.part(ctx, "BasinSpill", c * CF(0, 0.35, -(basin + 0.6)) * ANG(rad(-9), 0, 0), V3(6, 0.9, 6), W2, NEON)
		k.part(ctx, "BasinSpill", c * CF(0.4, 0.45, -(basin + 0.6)) * ANG(rad(-9), 0, 0), V3(2, 0.9, 6), W3, NEON)
		for i, q in { { -0.55, -0.2, 4.4 }, { 0.5, -0.35, 3.6 }, { 0.62, 0.12, 2.8 } } do
			local p = (c * CF(q[1] * basin, 0, q[2] * basin)).Position
			k.disc(ctx, "BasinLily", p.X, p.Z, q[3], l.Y + 0.9, l.Y + 1.25, if i == 2 then LIGHT else MID, LEAF)
			if i < 3 then
				k.part(ctx, "BasinBloom", CF(p + V3(0, 1.7, 0)) * ANG(0, rad(45 * i), 0), V3(1.4, 0.9, 1.4), PINK, NEON)
				k.part(ctx, "BasinBloom", CF(p + V3(0, 1.6, 0)) * ANG(0, rad(45 * i + 45), 0), V3(1.9, 0.5, 1.9), PINK:Lerp(Color3.new(1, 1, 1), 0.5), LEAF)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Lobby
---------------------------------------------------------------------------

--- Quelle im Platz: Steinrand, leuchtendes Wasser, Felsen mit Fall. dir = Drehung, lokal -Z = Fallrichtung.
local function spring(k: any, ctx: any, rng: any, x: number, z: number, dir: number)
	for i = 0, 10 do
		local a = i / 11 * TAU
		local s = k.range(rng, 0.9, 1.15)
		local green = i % 4 == 0
		k.part(ctx, "SpringRim", CF(x + math.cos(a) * 6.6, 0.8, z + math.sin(a) * 6.6) * ANG(rad(k.range(rng, -6, 6)), -a, 0), V3(2.4 * s, 2 * s, 4.1), if green then k.tone(DARK, 0.05) else k.tone(STONE, k.range(rng, -0.2, 0)), { material = if green then "Grass" else "Slate", collide = true })
	end
	k.disc(ctx, "SpringWater", x, z, 12, 0.1, 1.1, W1, NEON)
	k.disc(ctx, "SpringFlow", x, z, 8.6, 0.1, 1.17, W2, NEON)
	local f = CF(x, 0, z) * ANG(0, rad(dir), 0)
	k.part(ctx, "SpringRock", f * CF(0, 2.6, 6) * ANG(0, rad(12), rad(4)), V3(8, 6, 5.5), STONE_D, { material = "Rock", collide = true })
	k.part(ctx, "SpringRock", f * CF(1, 6.6, 6.4) * ANG(rad(5), rad(-14), 0), V3(5.4, 3.6, 4.6), k.tone(STONE_D, 0.1), ROCK)
	k.part(ctx, "SpringRock", f * CF(-4.4, 1.8, 4.4) * ANG(0, rad(-28), rad(-6)), V3(4, 4.4, 4), k.tone(STONE_D, -0.12), ROCK)
	k.part(ctx, "SpringMoss", f * CF(1, 8.6, 6.5) * ANG(rad(5), rad(-6), 0), V3(5, 0.8, 4.8), MID, LEAF)
	k.part(ctx, "SpringMoss", f * CF(-4.4, 4.2, 4.4) * ANG(0, rad(-20), rad(-6)), V3(4.2, 0.7, 4), DARK, LEAF)
	k.part(ctx, "SpringFall", f * CF(0.2, 7.2, 3.6) * ANG(rad(-8), 0, 0), V3(2.8, 0.4, 2.6), W3, NEON)
	k.part(ctx, "SpringFall", f * CF(0.2, 4.1, 2.35), V3(2.8, 6.4, 0.4), W2, NEON)
	k.part(ctx, "SpringFall", f * CF(0.5, 4.1, 2.1), V3(0.8, 6.2, 0.3), W4, NEON)
	k.part(ctx, "SpringFall", f * CF(-0.6, 4.4, 2.12), V3(0.35, 5, 0.3), W4, NEON)
	local p = (f * CF(0.2, 0, 2)).Position
	k.disc(ctx, "SpringFoam", p.X, p.Z, 4, 0.1, 1.26, W4, NEON)
	for i, q in { { 2.6, -3, 2.6 }, { -3.2, -2.2, 2 } } do
		local l = (f * CF(q[1], 0, q[2])).Position
		k.disc(ctx, "LilyPad", l.X, l.Z, q[3], 1.1, 1.36, if i == 1 then MID else LIGHT, LEAF)
	end
	k.part(ctx, "LilyFlower", CF((f * CF(2.6, 1.6, -3)).Position) * ANG(0, rad(45), 0), V3(0.9, 0.6, 0.9), PINK, NEON)
end

--- Rundes Seerosen-Becken am Ende einer Rinne (flach, begehbar).
local function lotusPool(k: any, ctx: any, x: number, z: number, d: number)
	k.disc(ctx, "LotusPoolRim", x, z, d + 2.4, 0, 0.12, k.tone(STONE_WET, -0.08), SLATE)
	k.disc(ctx, "LotusPool", x, z, d, 0, 0.24, W1, NEON)
	k.disc(ctx, "LotusPool", x, z, d * 0.7, 0, 0.3, W2, NEON)
	for i = 1, 6 do
		blade(k, ctx, "LotusLeaf", V3(x, 0.36, z), V3(math.cos(i / 6 * TAU), 0, math.sin(i / 6 * TAU)), d * 0.2, d * 0.36, 0.1, hex("#2C9C86"), hex("#56C8A0"), MOSS)
	end
	k.disc(ctx, "LotusCore", x, z, d * 0.2, 0.3, 0.5, W4, NEON)
end

function World.lobby(k: any, ctx: any, env: any)
	local rng = env.rng
	local stone = hex("#B9C4A4")
	local teal, tealLight = hex("#1F7F73"), hex("#8FC4AE")
	local deck = hex("#9DB684")
	repaint(env.folder, {
		PlazaFloor = { stone }, PlazaFront = { stone }, PlazaCorner = { stone }, NookFloor = { stone }, FuserNookFloor = { stone }, Forecourt = { stone },
		PlazaBorder = { hex("#4F8A3E"), Enum.Material.LeafyGrass },
		PathEdge = { hex("#4F8A3E"), Enum.Material.LeafyGrass },
		Path = { hex("#9DB088") }, SpawnMedallion = { hex("#79C7A4") },
		FieldBase = { tealLight }, FieldInner = { hex("#A9D0B6") },
		FieldFrame = { teal }, FieldCircle = { W2, Enum.Material.Neon }, FieldRay = { W2, Enum.Material.Neon }, FieldCorner = { GOLD, Enum.Material.Metal },
		TierDeck1 = { deck }, TierDeck2 = { deck }, TierDeck3 = { deck }, TierDeck4 = { deck },
		GrottoRoof = { hex("#5F7B52") },
	})
	for _, p in env.folder:GetDescendants() do
		if p:IsA("BasePart") and p.Parent and p.Parent.Name == "Walls" then
			if p.Name == "WallCap" then
				p.Color = hex("#7FA35C")
			elseif p.Name == "PilasterCap" then
				p.Color = hex("#B5C49A")
			end
		end
	end

	-- Vorlagen-Bäume hinter der Mauer, Fuss in der Wiese (y -0.4)
	tree(ctx, "Baum_Urzeit", -109, -0.4, -45, 1.45, 20)
	tree(ctx, "Baum_Hoch", -95, -0.4, -68, 1.35, 50)
	tree(ctx, "Baum_Rund", -110, -0.4, 40, 1.15, 75)
	tree(ctx, "Baum_Rund", 109, -0.4, -52, 1.1, 10)
	tree(ctx, "Baum_Urzeit", 111, -0.4, 52, 1.4, 200)
	tree(ctx, "Baum_Hoch", 94, -0.4, -66, 1.1, 120)
	task.wait()

	-- Riesenfarne hinter der Mauer, hängen darüber
	for _, q in { { -94, -46, 13 }, { -95, -28, 10 }, { 94, -40, 12 }, { 95, -54, 11 }, { -94, 22, 12 }, { -88, 34, 10 }, { 87, 36, 12 }, { 76, 50, 9 }, { -76, 50, 9 }, { 80, -64, 11 }, { -80, -64, 11 } } do
		bigFern(k, ctx, q[1], -0.4, q[2], q[3], 7, rng)
	end
	task.wait()

	-- Wasser ordnet den Platz: zwei Quellen speisen zwei Rinnen um den Portal-Platz, Enden in Seerosen-Becken
	spring(k, ctx, rng, -78, -37.5, -90)
	spring(k, ctx, rng, 70, -44, 110)
	local function g(x0: number, z0: number, x1: number, z1: number, w: number)
		gutter(k, ctx, V3(x0, 0, z0), V3(x1, 0, z1), w)
	end
	g(-70.2, -37.5, -47.4, -37.5, 1.8)
	g(62.6, -41.5, 47.4, -37.5, 1.8)
	for _, s in { -1, 1 } do
		local x = s * 46
		g(x, -50.5, x, 31, 2.2)
		g(x, -50.5, s * 30, -50.5, 2.2)
		lotusPool(k, ctx, s * 27, -50.5, 8)
		lotusPool(k, ctx, x, 33.5, 8)
		-- Ecke der Rinne (22.12.2026, Wunsch des Nutzers: gelbe Platten weg) in Stein und Wasser wie die Rinne; Trittbrücken
		k.part(ctx, "GutterCurb", CF(x, 0.04, -50.5), V3(4.8, 0.16, 4.8), STONE_WET, SLATE)
		k.part(ctx, "GutterWater", CF(x, 0.13, -50.5), V3(2.2, 0.2, 2.2), W2, NEON)
		for j = -1, 1 do
			k.part(ctx, "GutterBridge", CF(x, 0.17, j * 2.8), V3(6.2, 0.36, 2.5), k.tone(STONE, if j == 0 then -0.04 else -0.14), SLATE)
		end
		for _, z in { -24, 17 } do
			k.part(ctx, "GutterBridge", CF(x, 0.17, z) * ANG(0, rad(z / 3), 0), V3(5.4, 0.36, 4), k.tone(STONE, -0.1), SLATE)
		end
		lotusLamp(k, ctx, s * 50.5, 0, -54.6, 0.72)
	end

	-- Stehender Ammonit im Südosten mit Leuchtspirale
	local base = CF(76, 0, 36.5) * ANG(0, rad(52), 0)
	k.part(ctx, "FossilPlinth", base * CF(0, 0.7, 0), V3(13, 1.4, 5), STONE_D, { material = "Slate", collide = true })
	k.part(ctx, "FossilPlinth", base * CF(0, 1.65, 0), V3(11.4, 0.5, 4), STONE, SLATE)
	k.part(ctx, "FossilSlab", base * CF(0, 7.2, 0.5) * ANG(0, 0, rad(3)), V3(11, 11.2, 1.8), k.tone(STONE_D, -0.2), { material = "Rock", collide = true })
	k.part(ctx, "FossilSlab", base * CF(0.5, 7.4, 0.6) * ANG(0, 0, rad(45)), V3(8.6, 8.6, 1.5), k.tone(STONE_D, -0.1), ROCK)
	local face = base * CF(0, 7.3, -0.6) * ANG(rad(-90), 0, 0)
	ammonite(k, ctx, face, 4.9, 22, 0.9, CREAM, hex("#D3B878"), SLATE)
	glowSpiral(k, ctx, face, 4.9, 30, 1.1, 0.36, 0)
	k.part(ctx, "FossilMoss", base * CF(-2.2, 12.9, 0.5) * ANG(0, 0, rad(5)), V3(6, 0.8, 2.3), MID, LEAF)
	k.part(ctx, "FossilMoss", base * CF(-4.9, 11.2, 0.5), V3(1.6, 3.4, 2.2), DARK, LEAF)
	task.wait()

	-- Moos auf dem Pflaster an den Rändern
	for _, q in {
		{ -83, 23, 9 }, { -80, 30, 6 }, { -72, 38, 7 }, { 81, -52, 8 }, { -64, -55, 8 }, { -84, -27, 6 }, { 70, 44, 8 }, { 61, 52, 5 },
		{ -33, -36, 5 }, { 33, -36, 5 }, { 84, 33, 5 }, { -97, 10, 6 }, { -108, -12, 7 }, { 62, -54, 6 },
	} do
		mossPatch(k, ctx, q[1], 0, q[2], q[3], 0.18, rng, if q[3] > 6 then hex("#6BA24C") else hex("#5A9247"))
	end

	-- Tribüne: leuchtende Wasserader unter jeder Stufenkante
	for _, p in env.folder:GetDescendants() do
		if p:IsA("BasePart") and (p.Name == "Tier1" or p.Name == "Tier2" or p.Name == "Tier3" or p.Name == "Tier4") then
			local cf = ctx.origin:ToObjectSpace(p.CFrame)
			local s = math.sign(cf.LookVector:Dot(V3(-cf.X, 0, 28 - cf.Z)))
			if math.abs(math.atan2(cf.X, 28 - cf.Z)) > 0.25 then
				k.part(ctx, "TierVein", cf * CF(0, p.Size.Y / 2 - 1.5, -s * (p.Size.Z / 2 + 0.05)), V3(p.Size.X + 0.2, 0.9, 0.2), k.tone(STONE_D, -0.35), SLATE)
				k.part(ctx, "TierVein", cf * CF(0, p.Size.Y / 2 - 1.5, -s * (p.Size.Z / 2 + 0.12)), V3(p.Size.X + 0.2, 0.36, 0.2), W2, NEON)
			end
		end
	end
	-- Ranken an den Stufen (nur zwischen den Ei-Plätzen, Treppen und Schilder frei)
	local tiers = { { 107, 0, 7 }, { 126, 7, 15 }, { 149, 15, 24 }, { 176, 24, 35 } }
	for ti, t in tiers do
		for _, a in { -0.63, -0.555, -0.457, -0.365, 0.457, 0.63 } do
			local r = t[1] - 0.85
			vines(k, ctx, rng, CF(math.sin(a) * r, t[3] + 0.3, 28 - math.cos(a) * r) * ANG(0, -a + math.pi, 0), 3.4 + ti * 0.5, (t[3] - t[2]) * 0.8, 3)
		end
	end
	task.wait()

	-- Grotte: Moos-Dach und hängende Ranken (Schild und Öffnung frei)
	for _, q in { { -20.5, 26, 6 }, { 20.5, 30, 6 }, { -24.5, 15, 4 }, { 24.5, 18, 4 } } do
		vines(k, ctx, rng, CF(q[1], 73.8, -176.2) * ANG(0, math.pi, 0), q[3], q[2], 4)
	end
	for i, q in { { -19, -183, 12 }, { 18.5, -186, 13 }, { 2, -196, 16 } } do
		pad(k, ctx, V3(q[1], 74.6 + i * 0.2, q[2]), q[3] * 0.7, 3.4, i, if i == 2 then DARK else MID)
	end

	-- Glaswand: Ranken an den Pfeilern und kurz von der Krone, Mitte frei
	for _, s in { -1, 1 } do
		vines(k, ctx, rng, CF(s * 62, 63.6, 55.2), 6, 22, 4)
		vines(k, ctx, rng, CF(s * 53, 60.4, 56), 9, 10, 5)
		vines(k, ctx, rng, CF(s * 70, 60.8, 50.4), 9, 44, 5)
		-- Wasserfall an der Arena-Mauer neben der Glaswand, Wurzel über der Krone
		cascade(k, ctx, rng, CF(s * 85, -0.4, 50.6), 60.4, 8, 36, 7, nil)
		wallRoot(k, ctx, rng, CF(s * 75.5, 60.2, 50.4), 36, 2.6)
	end
	task.wait()

	-- Leuchtpflanzen und Libellen an Quellen und Beeten
	for i, q in { { -84.5, -30, 4.4 }, { -70.5, -44.5, 3.6 }, { 78, -38.5, 4.2 }, { 65, -51, 3.6 }, { 84, 30.5, 4.2 }, { -84.5, 27, 4.4 }, { 68.5, 47, 3.4 } } do
		bells(k, ctx, q[1], 0, q[2], q[3], if i % 2 == 0 then PINK else W3)
	end
	shrooms(k, ctx, -85.2, 0, -44.5, 1.6)
	shrooms(k, ctx, 85.5, 0, -47, 1.5)
	shrooms(k, ctx, 86.5, 0, 33.5, 1.4)
	dragonfly(k, ctx, -72.8, 0, -32.6, 5.5, 3, 60, W3)
	dragonfly(k, ctx, 75, 0, -38.2, 6, 3, -120, hex("#8CF04A"))
	dragonfly(k, ctx, 69.4, 0, 41.4, 5, 2.8, 200, W3)

	for _, q in { { V3(-78, 3, -37.5), 20 }, { V3(70, 3, -44), 20 }, { V3(-82, 14, 40), 34 }, { V3(82, 14, 40), 34 } } do
		k.light(k.part(ctx, "WaterGlow", CF(q[1]), V3(0.5, 0.5, 0.5), W3, { transparency = 1 }), hex("#6FF2E4"), q[2], 1.1)
	end
	mist(k, ctx, V3(-85, 3, 41), V3(14, 2, 4), 7, 5)
	mist(k, ctx, V3(85, 3, 41), V3(14, 2, 4), 7, 5)
	fireflies(k, ctx, V3(0, 12, -44), V3(150, 14, 20), 6)
	fireflies(k, ctx, V3(0, 12, 34), V3(150, 14, 26), 6)
	settle(ctx)
end

---------------------------------------------------------------------------
-- Arena
---------------------------------------------------------------------------

--- Dino-Kopf aus Stein (zwei Stirnkämme) an der Südmauer, Wasser fällt aus dem Maul ins Becken.
local function dinoFall(k: any, ctx: any, rng: any, fy: number)
	local sc = hex("#A3AC8E")
	local function q(x: number, y: number, z: number): Vector3
		return V3(x * 1.4, -10 + y * 1.4, 369 - (369 - z) * 1.15)
	end
	local function b(name: string, x: number, y: number, z: number, sx: number, sy: number, sz: number, col: Color3, opts: any?, rot: CFrame?)
		return k.part(ctx, name, CF(q(x, y, z)) * (rot or CF()), V3(sx * 1.4, sy * 1.4, sz * 1.15), col, opts or ROCK)
	end
	local W = { material = "Rock", shape = "Wedge" }
	-- Fels dahinter
	b("HeadCliff", 0, -8, 360, 26, 26, 17, k.tone(STONE_D, -0.1), ROCK)
	b("HeadCliff", -19, 2, 364, 14, 40, 11, sc:Lerp(STONE_D, 0.5), ROCK, ANG(0, rad(9), rad(4)))
	b("HeadCliff", 19, 0, 364, 14, 44, 11, sc:Lerp(STONE_D, 0.35), ROCK, ANG(0, rad(-9), rad(-4)))
	-- Schädel und Schnauze
	b("HeadSkull", 0, 30, 356, 28, 20, 24, sc)
	b("HeadSkull", 0, 22.5, 334.5, 20, 9, 20, k.tone(sc, 0.04))
	b("HeadSkull", 0, 31, 336, 18, 8.2, 17, k.tone(sc, 0.08), W)
	b("HeadSkull", 0, 24.5, 324.6, 17, 6, 2.6, k.tone(sc, 0.1))
	for _, s in { -1, 1 } do
		-- Stirnkamm, Braue, Auge, Nüster, Wange
		b("HeadCrest", s * 6.5, 44.5, 354, 2.6, 10, 20, k.tone(sc, -0.12), W)
		b("HeadCrest", s * 6.5, 43, 366.5, 2.6, 7, 5, k.tone(sc, -0.12), W, ANG(0, math.pi, 0))
		b("HeadBrow", s * 12, 36.6, 345, 7.5, 3.4, 9, k.tone(sc, -0.16), nil, ANG(rad(-14), rad(s * -10), rad(s * 10)))
		b("HeadSocket", s * 11.4, 32, 343.4, 6, 5.4, 1.6, hex("#2C3327"))
		b("HeadEye", s * 11.6, 32.2, 342.7, 3.4, 3.4, 1.6, hex("#FFC23D"), { material = "Neon" })
		b("HeadPupil", s * 11.2, 32.2, 341.8, 0.9, 3, 0.8, hex("#1B1A14"), { material = "SmoothPlastic" })
		b("HeadNostril", s * 5, 27, 323.2, 2.4, 1.8, 1, hex("#2C3327"))
		b("HeadCheek", s * 11.3, 13, 350, 4, 15, 12, k.tone(sc, -0.08))
		-- Zähne oben und unten
		for i, z in { 327, 332, 337, 342 } do
			local L = if i == 2 then 6.4 else 4.4
			local p = q(s * 8.9, 18.2, z)
			k.spike(ctx, "HeadTooth", p.X, p.Y, p.Z, 3, L, rad(45), CREAM)
		end
		for _, z in { 330, 336 } do
			local p = q(s * 8.6, 7.6, z)
			k.part(ctx, "HeadTooth", CF(p + V3(0, 2.4, 0)) * ANG(0, rad(45), 0), V3(2.8, 4.8, 2.8), CREAM, { shape = "CornerWedge" })
		end
	end
	for _, x in { -5.4, -1.8, 1.8, 5.4 } do
		local p = q(x, 18.2, 325.6)
		k.spike(ctx, "HeadTooth", p.X, p.Y, p.Z, 2.8, 3.8, rad(45), CREAM)
	end
	b("HeadThroat", 0, 12, 352, 19, 13, 3, hex("#1E2A24"), { material = "SmoothPlastic" })
	b("HeadJaw", 0, 4.6, 340, 20, 5, 28, k.tone(sc, -0.05), nil, ANG(rad(-5), 0, 0))
	b("HeadJaw", 0, 0, 348, 14, 6, 18, k.tone(sc, -0.16))
	-- Moos auf dem Kopf
	b("HeadMoss", -3, 40.2, 358, 18, 1.2, 15, MID, MOSS, ANG(0, rad(8), 0))
	b("HeadMoss", 10, 40, 362, 9, 1.8, 11, DARK, MOSS, ANG(0, rad(-12), 0))
	b("HeadMoss", -12.6, 34, 362, 4, 13, 10, DARK, MOSS)
	b("HeadMoss", 14, 32, 364, 2.4, 17, 8, MID, MOSS)
	b("HeadMoss", 2, 33.4, 337.4, 7, 0.9, 13, DARK, MOSS, ANG(rad(-24.5), rad(0), 0))
	-- Wasser: Zunge, Fall, Streifen, Schaum
	local glass = { material = "Glass", transparency = 0.12, reflectance = 0.05 }
	b("FallWater", 0, 7.7, 339, 13, 1, 30, WATER, glass, ANG(rad(-5), 0, 0))
	local zf = q(0, 0, 324.4).Z
	k.part(ctx, "FallWater", CF(0, fy / 2 + 1, zf), V3(18, 39.5, 1.4), WATER, glass)
	for i, s in { { -7.2, 1.4 }, { -3.4, 2.2 }, { 1.6, 1.2 }, { 5.8, 2.4 } } do
		k.part(ctx, "FallFoam", CF(s[1], -19 - i * 0.4, zf - 0.8 - i * 0.04), V3(s[2], 38 - i, 0.4), FOAM, { transparency = 0.25 })
	end
	-- Becken
	local px, pz, pr = 0, 331, 25
	k.disc(ctx, "PoolBed", px, pz, pr * 2 + 8, fy, fy + 1, hex("#4E6B52"), ROCK)
	k.disc(ctx, "PoolWater", px, pz, pr * 2 + 2, fy + 1, fy + 2.2, WATER, { material = "Glass", transparency = 0.1, reflectance = 0.12 })
	k.disc(ctx, "PoolFoam", 0, zf - 1, 20, fy + 2.2, fy + 2.4, FOAM, { transparency = 0.35 })
	k.disc(ctx, "PoolFoam", 0, zf - 1, 13, fy + 2.4, fy + 2.7, FOAM, { transparency = 0.1 })
	for i = 0, 15 do
		local a = i / 16 * TAU
		local s = k.range(rng, 0.8, 1.3)
		local green = i % 4 == 1
		k.part(ctx, "PoolRim", CF(px + math.cos(a) * (pr + 2.6), fy + 1.5 * s, pz + math.sin(a) * (pr + 2.6)) * ANG(rad(k.range(rng, -8, 8)), -a, rad(k.range(rng, -8, 8))), V3(5.5 * s, 3.6 * s, 11.4), if green then MID else k.tone(STONE, k.range(rng, -0.2, 0.02)), if green then MOSS else SLATE)
	end
	for i, s in { { -15, 314, 6 }, { -19, 321, 4.4 }, { 16, 315, 5.4 }, { 18.5, 324, 7 }, { -12, 340, 5 } } do
		k.disc(ctx, "LilyPad", s[1], s[2], s[3], fy + 2.2, fy + 2.5, if i % 2 == 0 then MID else LIGHT)
		if i % 2 == 1 then
			k.part(ctx, "LilyFlower", CF(s[1], fy + 3.1, s[2]) * ANG(0, rad(45), 0), V3(1.8, 1.2, 1.8), hex("#FF9AC8"))
		end
	end
	mist(k, ctx, V3(0, fy + 4, zf - 2), V3(20, 2, 5), 8, 8)
	local g = k.part(ctx, "PoolGlow", CF(0, fy + 9, zf - 8), V3(0.5, 0.5, 0.5), WATER, { transparency = 1 })
	k.light(g, hex("#7FF5E0"), 48, 1.6)
	local e = k.part(ctx, "EyeGlow", CF(q(0, 32, 336)), V3(0.5, 0.5, 0.5), WATER, { transparency = 1 })
	k.light(e, hex("#FFC23D"), 30, 1.2)
end

--- Nordwand unter dem Glas (Blick der Kampf-Kamera): Ammoniten-Relief, aus der Mündung fällt Wasser in den Trog.
local function relief(k: any, ctx: any, rng: any, y: number)
	local ry = -19
	local front = CF(0, ry, 61.4) * ANG(rad(90), 0, 0) -- lokal +Y zeigt in die Arena
	k.part(ctx, "ReliefDisc", CF(0, ry, 61) * ANG(0, rad(90), 0), V3(3, 37, 37), hex("#43534A"), { material = "Slate", shape = "Cylinder" })
	for i = 1, 28 do
		k.part(ctx, "ReliefRing", front * ANG(0, -i / 28 * TAU, 0) * CF(17.4, 1.2, 0), V3(2.2, 2.2, 3.7), if i % 2 == 0 then GOLD else k.tone(GOLD, -0.18), METAL)
	end
	local phase = -0.35 * TAU -- Mündung rechts, zeigt nach unten
	local shell = front * CF(-1, 1.6, 0)
	local prev: Vector3? = nil
	local n, R = 40, 14
	for i = 0, n do
		local t = i / n
		local a = t * TAU * 2.35 + phase
		local r = R * (0.1 + 0.9 * t ^ 1.25)
		local w = R * (0.07 + 0.22 * t)
		local p = V3(math.cos(a), 0, math.sin(a)) * (r - w / 2)
		if prev then
			local dd = p - prev
			local cf = shell * CFrame.lookAt((p + prev) / 2, p)
			k.part(ctx, "ReliefShell", cf, V3(w, 1.6 + 2.4 * t, dd.Magnitude * 1.15), if i % 2 == 0 then CREAM else hex("#D3B878"), SLATE)
			k.part(ctx, "ReliefShell", cf * CF(0, 0.5, 0), V3(w * 0.55, 1.8 + 2.8 * t, dd.Magnitude * 0.8), if i % 2 == 0 then hex("#F5EFC8") else CREAM, SLATE)
		end
		prev = p
	end
	glowSpiral(k, ctx, shell * CF(0, 0.3, 0), 14, 46, 1.8, 0.9, phase)
	k.part(ctx, "ReliefEye", shell * CF(0, 0.8, 0), V3(2.4, 2.4, 2.4), W4, { material = "Neon", shape = "Ball" })
	k.part(ctx, "ReliefMouth", CF(11, ry - 0.6, 65), V3(3.6, 1.4, 3.6), W4, NEON)
	for i, q in { { 3.6, W1, 0 }, { 2.4, W2, 0.35 }, { 0.6, W4, 0.6 } } do
		k.part(ctx, "ReliefFall", CF(11 + (i % 2) * 0.3, (ry + y + 2) / 2, 65.8 + q[3]), V3(q[1], ry - y - 2, 0.6), q[2], NEON)
	end
	-- Trog vor der Wand
	for i = 0, 11 do
		local green = i % 5 == 3
		k.part(ctx, "TroughRim", CF(-49.5 + i * 9, y + 1.5, 74), V3(9.1, 3 + (i % 2) * 0.24, 3 + (i % 2) * 0.2), if green then hex("#5F9140") else k.tone(STONE, k.range(rng, -0.2, -0.04)), if green then MOSS else SLATE)
	end
	for _, s in { -1, 1 } do
		k.part(ctx, "TroughRim", CF(s * 53.5, y + 1.6, 67.4), V3(3, 3.2, 14), k.tone(STONE, -0.14), SLATE)
		k.part(ctx, "TroughSpout", CF(s * 10.5, y + 2.6, 74.6), V3(3, 1, 3.8), W3, NEON)
		k.part(ctx, "TroughSpout", CF(s * 10.5, y + 1.5, 76.4), V3(2.6, 3, 0.5), W4, NEON)
		-- breite Fälle aus Steinmäulern
		local x = s * 34
		k.part(ctx, "SpoutBlock", CF(x, -6, 61.6), V3(15, 8, 5), k.tone(STONE_D, -0.06), SLATE)
		k.part(ctx, "SpoutBlock", CF(x, -1.6, 61.8), V3(17, 1.8, 6), GOLD, METAL)
		k.part(ctx, "SpoutMouth", CF(x, -7, 63.95), V3(10.4, 4.4, 0.5), hex("#1E2A24"))
		k.part(ctx, "SpoutLip", CF(x, -9.6, 65), V3(13, 1.4, 5), k.tone(STONE_D, 0.06), SLATE)
		k.part(ctx, "SpoutWater", CF(x, -8.5, 65.4), V3(9.4, 0.9, 4.8), W3, NEON)
		for i, q in { { 9.4, W1, 0, 0 }, { 6, W2, 0.35, -0.4 }, { 0.6, W4, 0.65, -3 }, { 0.5, W4, 0.66, 0.6 }, { 1, W3, 0.67, 2.8 }, { 0.8, W3, 0.68, -1.4 }, { 0.4, W3, 0.69, 1.8 } } do
			local h = -8.6 - (y + 2) - (if i > 2 then i * 1.5 else 0)
			k.part(ctx, "SpoutWater", CF(x + q[4], if i % 2 == 0 then -8.6 - h / 2 else y + 2 + h / 2, 67.9 + q[3]), V3(q[1], h, 0.7), q[2], NEON)
		end
		vines(k, ctx, rng, CF(s * 50, -0.4, 60.6) * ANG(0, math.pi, 0), 12, 26, 6)
		vines(k, ctx, rng, CF(s * 22.5, -0.4, 60.6) * ANG(0, math.pi, 0), 5, 14, 3)
	end
	k.rect(ctx, "TroughWater", -52, 52, 60, 73, y, y + 2.2, W1, NEON)
	k.rect(ctx, "TroughFlow", -49, 49, 64, 70.5, y, y + 2.3, W2, NEON)
	for _, q in { { -34, 6 }, { 11, 3 }, { 34, 6 } } do
		k.rect(ctx, "TroughFoam", q[1] - q[2], q[1] + q[2], 66.8, 70, y, y + 2.45, W4, NEON)
	end
	k.light(k.part(ctx, "ReliefGlow", CF(0, ry - 4, 76), V3(0.5, 0.5, 0.5), W3, { transparency = 1 }), hex("#6FF2E4"), 50, 1.5)
end

--- Wasser-Glyphe aus Stein, Gold und Leuchtlinien an einem Wandpfeiler.
local function glyph(k: any, ctx: any, g: CFrame)
	k.part(ctx, "GlyphPlate", g, V3(7, 7, 1.4), hex("#43534A"), SLATE)
	k.part(ctx, "GlyphPlate", g * CF(0, 4, -0.1), V3(8, 1.1, 2), GOLD, METAL)
	k.part(ctx, "GlyphPlate", g * CF(0, -4, -0.1), V3(8, 1.1, 2), GOLD, METAL)
	for _, m in { { 0, 2.2, 5, 0.9 }, { 2.05, 0, 0.9, 5.3 }, { -0.4, -2.2, 4, 0.9 }, { -2.05, -0.7, 0.9, 3.9 }, { -0.6, 0.8, 2.2, 0.9 }, { 0.4, 0, 0.9, 1.6 } } do
		k.part(ctx, "GlyphGlow", g * CF(m[1], m[2], -0.7), V3(m[3], m[4], 0.5), W3, NEON)
	end
end

--- Tempelsäule aus Trommeln; broken = abgebrochen mit Moos-Kappe, sonst mit Kapitell.
local function ruinColumn(k: any, ctx: any, rng: any, x: number, y: number, z: number, h: number, d: number, broken: boolean)
	k.part(ctx, "RuinBase", CF(x, y + 1, z) * ANG(0, rad(k.range(rng, -8, 8)), 0), V3(d * 1.6, 2, d * 1.6), STONE_WET, SLATE)
	k.part(ctx, "RuinBase", CF(x, y + 2.6, z) * ANG(0, rad(45), 0), V3(d * 1.15, 1.4, d * 1.15), k.tone(STONE_WET, 0.12), SLATE)
	local n = math.max(2, math.floor(h / (d * 0.85)))
	local step = h / n
	for i = 1, n do
		k.disc(ctx, "RuinDrum", x + k.range(rng, -0.35, 0.35), z + k.range(rng, -0.35, 0.35), d * (1 - i * 0.02), y + 3 + (i - 1) * step, y + 3 + i * step - 0.25, k.tone(STONE, k.range(rng, -0.2, 0.02)), SLATE)
		k.disc(ctx, "RuinJoint", x, z, d * 0.9, y + 3 + i * step - 0.3, y + 3 + i * step + 0.05, k.tone(STONE_WET, -0.25), SLATE)
	end
	local top = y + 3 + h
	if broken then
		k.part(ctx, "RuinBreak", CF(x, top - 0.6, z) * ANG(0, rad(k.range(rng, 0, 360)), 0) * ANG(rad(16), 0, 0), V3(d * 0.74, d * 0.4, d * 0.74), k.tone(STONE, -0.1), ROCK)
		k.part(ctx, "RuinMoss", CF(x, top + d * 0.16, z) * ANG(rad(15), rad(40), 0), V3(d * 0.82, 0.9, d * 0.82), MID, LEAF)
	else
		k.part(ctx, "RuinCap", CF(x, top + 0.7, z), V3(d * 1.3, 1.6, d * 1.3), GOLD, METAL)
		k.part(ctx, "RuinCap", CF(x, top + 2.5, z) * ANG(0, rad(4), 0), V3(d * 1.65, 2.2, d * 1.65), STONE, SLATE)
		k.part(ctx, "RuinMoss", CF(x - d * 0.15, top + 4, z) * ANG(0, rad(20), rad(3)), V3(d * 1.35, 1, d * 1.25), DARK, LEAF)
	end
	local toC = CFrame.lookAt(V3(x, 0, z), V3(0, 0, 214))
	vines(k, ctx, rng, CF(0, top + 0.6, 0) * toC * CF(0, 0, -d * 0.5), d * 0.9, h * 0.6, 4)
end

function World.arena(k: any, ctx: any, env: any)
	local rng = env.rng
	local y, cz = env.floorY, env.centerZ
	local grass = hex("#568C3D")
	local wall = hex("#83936F")
	repaint(env.folder, {
		Sand = { grass, Enum.Material.Grass },
		FloorEdge = { hex("#356B31"), Enum.Material.LeafyGrass },
		Tuft = { hex("#5F9C40") },
		MidCircle = { GOLD, Enum.Material.Metal }, MidPoint = { W4, Enum.Material.Neon },
		StartLine = { GOLD, Enum.Material.Metal }, StartTick = { GOLD, Enum.Material.Metal },
		Banner = { hex("#0F8D7C") }, BannerTip = { hex("#0F8D7C") }, BannerTrim = { hex("#FFD05A") },
		WallPanel = { wall }, GlassBase = { wall }, WallPillar = { hex("#6B7A5F") }, WallPillarBase = { hex("#4E5B4A") },
		WallPillarCap = { hex("#8C9C7C") }, WallJoint = { hex("#416F36") }, WallPlinth = { hex("#4E6B45") }, WallPlinthStep = { hex("#7F8F72") }, WallCap = { hex("#86A070") },
	})
	-- Lose Krater, Risse, Spuren und Pfützen ausblenden: das Wasser ordnet jetzt den Boden
	local hide = {
		Crack = true, Track = true, CraterScorch = true, CraterPit = true, CraterCore = true, FloorBlob = true, Puddle = true, PuddleRim = true,
		GrassPatch = true, Pond = true, PondRim = true, Foam = true, Waterfall = true, WaterfallStreak = true,
	}
	for _, part in env.folder:GetDescendants() do
		if part:IsA("BasePart") and part.Parent and (part.Parent.Name == "Floor" or part.Parent.Name == "Decor") then
			local l = ctx.origin:PointToObjectSpace(part.Position)
			if hide[part.Name] or ((part.Name == "Rock" or part.Name == "Tuft") and math.abs(l.X) < 150 and l.Z > 110 and l.Z < 320) then
				part.Transparency = 1
				part.CastShadow = false
			end
		end
	end

	local C = V3(0, y, cz)
	local function at(x: number, z: number): Vector3
		return V3(x, y, z)
	end

	-- Grosse, leise Farbflächen im Gras
	for i, g in { { -112, -52, 78, -0.1 }, { 112, -38, 70, 0.06 }, { -66, 76, 56, 0.06 }, { 84, 70, 66, -0.1 }, { 46, -96, 60, 0.06 }, { -130, 44, 60, 0.05 }, { -44, -98, 46, -0.08 } } do
		k.disc(ctx, "GrassTone", g[1], cz + g[2], g[3], y - 0.2, y + (if i % 2 == 0 then 0.03 else 0.06), k.tone(grass, g[4]), MOSS)
	end

	-- Tempelplatz: dunkle Moosfuge, Plattenreihen, Kranz, Ring-Graben
	k.disc(ctx, "PlazaBed", 0, cz, 110, y - 0.2, y + 0.07, hex("#39532F"), MOSS)
	local function slab(x: number, z: number, sx: number, sz: number, yaw: number, top: number)
		local mossy = k.range(rng, 0, 1) > 0.82
		k.part(ctx, "FloorSlab", CF(x, y + top - 0.2, z) * ANG(0, yaw, 0), V3(sx, 0.4, sz), k.tone(hex("#A9B597"), k.range(rng, -0.16, 0.06)):Lerp(MID, if mossy then 0.3 else 0), SLATE)
	end
	for row = -3, 3 do
		local z = row * 10.6
		local half = math.sqrt(math.max(0, 38.4 ^ 2 - (math.abs(z) + 4.6) ^ 2))
		local n = math.max(2, math.floor(half * 2 / 12.5 + 0.5))
		local cuts = { -half }
		for i = 1, n - 1 do
			cuts[i + 1] = -half + (i + k.range(rng, -0.16, 0.16)) / n * half * 2
		end
		cuts[n + 1] = half
		for i = 1, n do
			slab((cuts[i] + cuts[i + 1]) / 2, cz + z, cuts[i + 1] - cuts[i] - 0.9, 9.7, rad(k.range(rng, -1, 1)), if (i + row) % 2 == 0 then 0.13 else 0.18)
		end
	end
	for i = 1, 24 do
		local a = (i + 0.5) / 24 * TAU
		slab(math.cos(a) * 47.2, cz + math.sin(a) * 47.2, 10.8, 11.2, -a, if i % 2 == 0 then 0.13 else 0.18)
	end
	local diag = { [7] = true, [21] = true, [35] = true, [49] = true }
	moat(k, ctx, rng, C, 57.6, 5.4, 56, diag, { [7] = true, [21] = true, [35] = true, [49] = true, [14] = true })

	-- Wappen: leuchtender Ammonit, vier Adern zum Graben
	k.disc(ctx, "EmblemDisc", 0, cz, 46, y - 0.2, y + 0.24, hex("#3F4F45"), SLATE)
	ammonite(k, ctx, CF(0, y + 0.18, cz), 20, 34, 0.2, CREAM, hex("#CDB673"), SLATE)
	glowSpiral(k, ctx, CF(0, y + 0.195, cz), 20, 44, 0.2, 1.3, 0)
	for i = 0, 3 do
		local a = rad(45 + i * 90)
		local d = V3(math.cos(a), 0, math.sin(a))
		flat(k, ctx, "VeinBed", CFrame.lookAt(C + d * 38.6, C + d * 60), 3.6, 31, 0.235, hex("#3F4F45"), SLATE)
		flat(k, ctx, "VeinGlow", CFrame.lookAt(C + d * 40, C + d * 60), 1.5, 33.6, 0.29, W3, NEON)
	end

	-- Prachtwege zu den Toren und zum Relief, gesäumt von geraden Rinnen
	for _, s in { -1, 1 } do
		for i = 0, 9 do
			slab(s * (57.6 + i * 13.6), cz - 6 * i / 9, 12.6, 14 - (i % 2) * 1.2, rad(k.range(rng, -2.5, 2.5)), if i == 0 then 0.3 else (if i % 2 == 0 then 0.16 else 0.22))
		end
		for _, e in { -1, 1 } do
			gutter(k, ctx, at(s * 61.5, cz + e * 10.5), at(s * 184, cz - 6 + e * 12), 1.8)
			gutter(k, ctx, at(e * 10.5, cz - 61.5), at(e * 10.5, 76.6), 1.8)
		end
	end
	for i = 0, 5 do
		slab(0, cz - 57.6 - i * 13.4, 14 - (i % 2) * 1.2, 12.4, rad(k.range(rng, -2.5, 2.5)), if i == 0 then 0.3 else (if i % 2 == 0 then 0.16 else 0.22))
	end
	task.wait()

	-- Bäche: vom Becken am Kopf und von den vier Eck-Fällen in den Graben
	creek(k, ctx, rng, { at(0, 305), at(0.6, 295), at(-0.4, 285), at(0, cz + 60) }, 7, 3)
	local q = 42.7
	local paths = {
		curve(at(-q, cz - q), at(-70, 150), at(-122, 162), at(-139, 132.5), 9),
		curve(at(q, cz - q), at(64, 150), at(96, 142), at(112.5, 114.5), 8),
		curve(at(q, cz + q), at(70, 284), at(122, 282), at(148, 317), 9),
		curve(at(-q, cz + q), at(-62, 290), at(-118, 296), at(-148, 317), 9),
	}
	for _, path in paths do
		creek(k, ctx, rng, path, 5, 2.6)
	end
	task.wait()

	-- Versunkene Tempelplatten im Gras: lose Bögen um den Platz, dazwischen Moos
	local laid = {}
	for _, g in { { 82, 12, 5 }, { 84, 33, 4 }, { 80, 62, 4 }, { 86, 112, 5 }, { 80, 152, 5 }, { 84, 168, 4 }, { 82, 196, 5 }, { 78, 238, 4 }, { 78, 302, 4 }, { 84, 345, 5 }, { 112, 24, 4 }, { 112, 160, 4 }, { 110, 205, 4 }, { 110, 336, 4 } } do
		for j = 1, g[3] do
			local a = rad(g[2] + (j - g[3] / 2) * 720 / g[1])
			local r = g[1] + k.range(rng, -1.5, 1.5)
			local sx, sz = k.range(rng, 6.5, 8.5), k.range(rng, 8, 10.5)
			local px, pz = math.cos(a) * r, cz + math.sin(a) * r
			-- nicht auf den Torwegen, nicht auf einer anderen Platte
			local free = pz > 138 and pz < 300 and math.abs(pz - cz + 3) > 23
			for _, m in laid do
				free = free and (m - V3(px, 0, pz)).Magnitude > 12.5
			end
			for _, path in paths do
				for _, m in path do
					free = free and (m - V3(px, y, pz)).Magnitude > 13
				end
			end
			if free then
				table.insert(laid, V3(px, 0, pz))
				k.part(ctx, "SunkenSlab", CF(px, y - 0.04 + (j % 2) * 0.05, pz) * ANG(0, -a + rad(k.range(rng, -8, 8)), 0), V3(sx, 0.4, sz), k.tone(hex("#93A07F"), k.range(rng, -0.16, 0.04)):Lerp(grass, k.range(rng, 0.1, 0.45)), SLATE)
			end
		end
	end

	dinoFall(k, ctx, rng, y)
	-- Leuchtwasser vor dem Glas-Wasser des Kopfes (eigene Namen Maw*, bleibt beim Modell-Tausch stehen)
	do
		local zf = 369 - (369 - 324.4) * 1.15
		local h = 40
		k.part(ctx, "MawSheet", CF(0, y + 2 + h / 2, zf - 0.9), V3(17.4, h, 0.5), W1, NEON)
		k.part(ctx, "MawFlow", CF(-0.6, y + 2 + h / 2, zf - 1.15), V3(11.5, h, 0.5), W2, NEON)
		for i, m in { { -7.6, 0.7 }, { -5.9, 1.2 }, { -3.8, 0.5 }, { -2, 1.4 }, { 0.2, 0.5 }, { 2.2, 1 }, { 4, 0.5 }, { 5.6, 1.4 }, { 7.6, 0.6 } } do
			local hh = h * k.range(rng, 0.5, 0.95)
			k.part(ctx, "MawStreak", CF(m[1], if i % 2 == 0 then y + 2 + h - hh / 2 else y + 2 + hh / 2, zf - 1.5 - (i % 3) * 0.06), V3(m[2], hh, 0.35), if i % 4 == 0 then W4 else W3, NEON)
		end
		-- Überlauf über den Beckenrand in den Bach
		k.part(ctx, "MawSpill", CF(0, y + 2.2, 303.6), V3(7, 4.4, 8), W2, NEON)
		k.part(ctx, "MawSpill", CF(1, y + 2.3, 303.5), V3(1.6, 4.4, 8.1), W3, NEON)
		k.part(ctx, "MawSpill", CF(-2, y + 2.3, 303.5), V3(0.7, 4.4, 8.1), W4, NEON)
		k.disc(ctx, "MawPool", 0, 331, 51, y + 1.5, y + 2.27, W1, NEON)
		k.disc(ctx, "MawPool", 0, 329, 36, y + 1.5, y + 2.34, W2, NEON)
	end
	task.wait()

	-- Vier Stufen-Fälle in den Ecken
	local function wallAt(x: number, z: number, nx: number, nz: number): CFrame
		return CFrame.lookAt(V3(x, y, z), V3(x + nx, y, z + nz))
	end
	local corners = {
		wallAt(-158.2, 103.1, 0.54, 0.84), wallAt(131.2, 85.3, -0.54, 0.84),
		wallAt(172.5, 341.5, -1, -1), wallAt(-172.5, 341.5, 1, -1),
	}
	for i, f in corners do
		cascade(k, ctx, rng, f, 98, 15, if i % 2 == 0 then 44 else 52, 10, 14)
		mist(k, ctx, (f * CF(0, 5, -14)).Position, V3(16, 3, 16), 11, 5)
		k.light(k.part(ctx, "WaterGlow", f * CF(0, 12, -22), V3(0.5, 0.5, 0.5), W3, { transparency = 1 }), hex("#6FF2E4"), 46, 1.4)
		task.wait()
	end
	relief(k, ctx, rng, y)
	task.wait()

	-- Bäume aus den Vorlagen: Gruppen neben den Fällen, ausserhalb von Kampfzone und Wasser-/Luft-Kulisse (Arena/Types)
	for _, t in {
		{ "Baum_Hoch", -180, 148, 2, 15 }, { "Baum_Urzeit", -114, 97, 1.5, 70 }, { "Baum_Hoch", -84, 78, 1.2, 33 },
		{ "Baum_Rund", 177, 141, 1.45, 40 }, { "Baum_Hoch", 92, 80, 1.65, 0 },
		{ "Baum_Hoch", 181, 300, 2.1, 35 }, { "Baum_Rund", 122, 345, 1.4, 110 }, { "Baum_Urzeit", 78, 352, 1.35, 160 },
		{ "Baum_Hoch", -181, 300, 1.9, 80 }, { "Baum_Rund", -122, 345, 1.45, 20 }, { "Baum_Hoch", -76, 353, 1.6, 60 },
	} do
		tree(ctx, t[1], t[2], y, t[3], t[4], t[5])
		task.wait()
	end

	-- Säulenreste an den Toren, am Relief und am Kopf
	for _, p in {
		{ 178, 176, 34, 9, false }, { -178, 176, 20, 9, true }, { 178, 242, 22, 9, true }, { -178, 242, 34, 9, false },
		{ 64, 84, 30, 8, false }, { -64, 84, 17, 8, true }, { 52, 338, 16, 8, true }, { -54, 337, 27, 8, false },
	} do
		ruinColumn(k, ctx, rng, p[1], y, p[2], p[3], p[4], p[5])
	end
	-- Farnwald am Mauerfuss
	for _, p in {
		{ 46, 352, 19 }, { -46, 351, 20 }, { 60, 358, 14 }, { -62, 358, 15 }, { 106, 358, 16 }, { -106, 358, 15 }, { 150, 350, 13 }, { -150, 350, 13 },
		{ 186, 322, 14 }, { -187, 322, 14 }, { 188, 282, 15 }, { -188, 270, 16 }, { 189, 250, 13 }, { -189, 244, 12 }, { 188, 172, 14 }, { -188, 178, 14 },
		{ 187, 152, 16 }, { -176, 126, 14 }, { -136, 92, 15 }, { 152, 106, 15 }, { 108, 78, 14 }, { 70, 70, 15 }, { -70, 70, 16 }, { -94, 76, 14 },
	} do
		bigFern(k, ctx, p[1], y, p[2], p[3], 7, rng)
	end
	task.wait()

	-- Wurzeln über den Mauern (Banner, Tore, Kopf frei)
	for _, p in {
		{ -100, 366.8, 0, -1, 74, 5 }, { 100, 366.8, 0, -1, 66, 4.6 }, { -198.6, 271.5, 1, 0, 78, 5.2 }, { 198.6, 240, -1, 0, 70, 5 },
		{ 198.6, 178, -1, 0, 56, 4.2 }, { -198.6, 152, 1, 0, 62, 4.4 }, { -76, 60.4, 0, 1, 82, 5 }, { 76, 60.4, 0, 1, 76, 4.8 },
	} do
		wallRoot(k, ctx, rng, CFrame.lookAt(V3(p[1], 60, p[2]), V3(p[1] + p[3], 60, p[2] + p[4])), p[5], p[6])
	end
	task.wait()

	-- Wandpfeiler: leuchtende Wasser-Glyphen auf einer Höhe, Ranken an jedem zweiten
	local n = 0
	for _, part in env.folder:GetDescendants() do
		if part:IsA("BasePart") and part.Name == "WallPillar" and part.Size.Y > 90 then
			local l = ctx.origin:PointToObjectSpace(part.Position)
			local ax = math.abs(l.X)
			n += 1
			if ax < 45 or (l.Z > 330 and l.Z < 355) or (ax > 197 and math.abs(l.Z - 208) < 18) then
				continue -- hinter Kopf, Eck-Fällen und Toren
			end
			local dir
			if ax > 198 then
				dir = V3(-math.sign(l.X), 0, 0)
			elseif l.Z > 366 then
				dir = V3(0, 0, -1)
			elseif l.Z < 61 then
				dir = V3(0, 0, 1)
			else
				dir = V3(-math.sign(l.X) * 0.537, 0, 0.844)
			end
			local p = V3(l.X, 0, l.Z) + dir * 1.5
			local f = CFrame.lookAt(p, p + dir)
			glyph(k, ctx, f * CF(0, -6, -0.4))
			if n % 2 == 1 then
				vines(k, ctx, rng, f * CF(0, 59, -0.6), 11, k.range(rng, 26, 40), 6)
			end
		end
	end

	-- Lotus-Laternen an Toren und Relief, Leuchtpflanzen und Libellen an den Becken
	for _, s in { -1, 1 } do
		lotusLamp(k, ctx, s * 186, y, 188, 1.5)
		lotusLamp(k, ctx, s * 186, y, 228, 1.5)
		lotusLamp(k, ctx, s * 19, y, 80, 1.3)
	end
	local lime = hex("#8CF04A")
	for i, f in corners do
		for j, m in { { -19, -17, 9 }, { 19, -20, 8 }, { -17, -30, 6 }, { 20, -11, 10 } } do
			local p = (f * CF(m[1], 0, m[2])).Position
			bells(k, ctx, p.X, y, p.Z, m[3], if (i + j) % 3 == 0 then PINK else W3)
		end
		local p = (f * CF(16, 0, -30)).Position
		dragonfly(k, ctx, p.X, y, p.Z, 11, 7, i * 75, if i % 2 == 0 then lime else W3)
		local r = (f * CF(-15, 0, -11)).Position
		shrooms(k, ctx, r.X, y, r.Z, 4)
	end
	dragonfly(k, ctx, 30, y, 306, 10, 7, 30, W3)
	dragonfly(k, ctx, -31, y, 308, 12, 7, -50, lime)
	for i, p in { { 40, 338, 9 }, { -41, 337, 9 }, { 62, 78, 8 }, { -62, 78, 8 }, { 190, 262, 8 }, { -190, 256, 8 }, { 188, 162, 8 }, { -190, 166, 8 } } do
		bells(k, ctx, p[1], y, p[2], p[3], if i % 3 == 0 then PINK else W3)
	end
	fireflies(k, ctx, V3(-150, y + 22, 260), V3(80, 34, 180), 8)
	fireflies(k, ctx, V3(150, y + 22, 240), V3(80, 34, 200), 8)
	mist(k, ctx, V3(0, y + 3, 346), V3(320, 2, 34), 18, 6) -- Bodennebel vor der Südmauer
	settle(ctx)
end

-- Blender-Modell (ServerStorage.MapModels.Hero), gesetzt von Upscale.Hero. Wasser (Fall*, Pool*) bleibt.
World.heroes = {
	lobby = {
		-- Wand-Fossil an der Felswand über der Tribüne
		{ model = "KreideFossil", cf = CFrame.new(93.5, 48, -154.5) * CFrame.Angles(0, math.rad(64.5), 0) * CFrame.new(-2.9, 0, -5), scale = 0.42, back = Color3.fromHex("4F5A4C"), replace = { "FossilBone", "FossilEye" }, radius = 40 },
	},
	arena = {
		{ model = "JuraKopf", cf = CFrame.new(1.222, -40.406, 343.716), scale = 1,
			replace = { "HeadCliff", "HeadSkull", "HeadCrest", "HeadBrow", "HeadSocket", "HeadEye", "HeadPupil", "HeadNostril", "HeadCheek", "HeadTooth", "HeadThroat", "HeadJaw", "HeadMoss" }, radius = 80 },
	},
}

return World
