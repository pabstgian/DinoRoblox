--!strict
--[[
	Upscale/Eis – Ausbau der Drachenwelt "Eis" (Vertrag: siehe Upscale). Thema: Thronsaal der Frostdrachen im Nachthimmel.
	Farb-Ordnung: Tiefblau = Böden, Mauerfelder, Dächer. Weiss = Türme, Pfeiler, Schnee. Warmes Gold = Laternen, Fenster,
	Beschläge, Ringe. Leuchtendes Frostblau = Linien und Runen (heller Kern = frisch, dunkel = tief im Eis).

	Arena: polierter Eisboden mit riesiger Schneeflocke (Arme führen zu Glaswand, Ecken und Drache), Runenband, Wege zu den
	       Toren, Bühne unter dem Skelettdrachen mit leuchtender Fensterwand dahinter, vier Palast-Türme, gefrorene
	       Wasserfälle, Eislaternen, geflügeltes Flocken-Wappen unter der Glaswand.
	Lobby: Palast auf der Tribünen-Rückwand, weisser Marmor mit blauen Wegen, Medaillon mit Runenring, Eisbögen, Laternen.
	Skelettdrache: Blender-Modell EisSkelettdrache (World.heroes). Fehlt es in ServerStorage, baut skeleton() den alten Drachen.
	Bestehende Teile werden nur umgefärbt (absolute Werte).
]]
local World = {}

local HERO = "EisSkelettdrache"
World.heroes = {
	arena = {
		{
			model = HERO, cf = CFrame.new(0, -40, 341), scale = 1, collide = false,
			replace = {
				"SkeletonSpine", "SkeletonSpike", "SkeletonRib", "Skull", "Schaedel", "Schwinge", "SkelettSehne", "SkelettSchwanz",
				"SkelettKlinge", "SkelettBein", "SkelettGelenk", "SkelettKralle", "Drachenherz", "HerzEis", "HerzHuelle",
			},
		},
	},
}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad
local TAU = math.pi * 2

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

-- Das Spiel-Licht dieser Welt (MapLook.SkyWorld.sky.themes.Eis) färbt alles stark blau. Darum sind Stein, Silber und
-- Schnee fast neutral und die Knochen warm; sonst wird alles ein einziges Blau.
local C = {
	snow = hex("#E4E9ED"),
	snow2 = hex("#C5CFD8"),
	ice = hex("#A3CADD"),
	iceDeep = hex("#5F93B5"),
	iceLight = hex("#D0E6EF"),
	silver = hex("#D8DDE2"),
	silverDark = hex("#8F99A5"),
	stone = hex("#9AA5B1"),
	stoneLight = hex("#C3CBD3"),
	navy = hex("#3A4F66"),
	night = hex("#101C2C"),
	warm = hex("#DB661F"),
	glow = hex("#3A98CC"),
	bone = hex("#F3E6CB"),
	boneDark = hex("#D2C2A6"),
}

local ICE = { material = "Ice" }
local ICE_CLEAR = { material = "Ice", transparency = 0.18 }
local METAL = { material = "Plastic", reflectance = 0.12 }
local SNOW = { material = "Snow" }
local MARBLE = { material = "Marble" }
local GLOW = { material = "Neon" }

-- Palette der Umgebung (C oben gehört zum Skelettdrachen und zu den Eisbögen)
local P = {
	night = hex("#14253F"),
	deep = hex("#1D3A60"),
	royal = hex("#2A5C9C"),
	wall = hex("#45659A"),
	ice = hex("#86C2E4"),
	pale = hex("#CBE7F4"),
	white = hex("#F1F5FA"),
	shade = hex("#C9D6E3"),
	gold = hex("#E9A93A"),
	goldDark = hex("#B97C22"),
	goldLit = hex("#98701C"), -- leuchtendes Gold für Linien: bleibt im blauen Nachtlicht golden statt braun
	flame = hex("#D2621A"),
	flameCore = hex("#F09A3C"),
}
-- Neon wirkt deutlich heller als der Farbwert, darum sind die Stufen dunkel gewählt.
local FROST = { hex("#0C2C5C"), hex("#124C92"), hex("#1F7CBC"), hex("#3FB0DC"), hex("#9FE4F6") }

--- Leuchtfarbe des Frosts: 0 = tief im Eis (dunkelblau), 1 = frisch (fast weiss).
local function frost(t: number): Color3
	local f = math.clamp(t, 0, 1) * (#FROST - 1)
	local i = math.min(math.floor(f), #FROST - 2)
	return FROST[i + 1]:Lerp(FROST[i + 2], f - i)
end

local GOLD = { material = "Metal", reflectance = 0.05 }
local FLAT = { material = "SmoothPlastic" }
local MARBLE_SOLID = { material = "Marble", collide = true }

---------------------------------------------------------------------------
-- Helfer
---------------------------------------------------------------------------

--- Bestehende Teile umfärben: rules[Name] = { Farbe, Material, Transparenz?, Reflexion? }. Nur absolute Werte.
local function restyle(folder: Instance, rules: { [string]: any })
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			local r = rules[d.Name]
			if r and d:FindFirstAncestor("Eggs") == nil and d:FindFirstAncestor("Upscale") == nil then
				if r[1] then
					d.Color = r[1]
				end
				if r[2] then
					d.MaterialVariant = ""
					d.Material = r[2]
				end
				if r[3] then
					d.Transparency = r[3]
				end
				if r[4] then
					d.Reflectance = r[4]
				end
			end
		end
	end
end

--- Weiche Wehe: halb versenktes Ellipsoid (rx, h, rz = Halbachsen), Mitte auf cf.
local function mound(k: any, ctx: any, cf: CFrame, rx: number, h: number, rz: number, color: Color3?): BasePart
	local p = k.part(ctx, "EisWehe", cf, V3(rx * 2, h * 2, rz * 2), color or C.snow, SNOW)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

--- Schneewehe am Boden: nur die flache Kuppe eines grossen Ellipsoids schaut heraus (weicher Rand).
--- rx, rz = Halbachsen am Boden, h = sichtbare Höhe. cf auf Bodenhöhe.
local function drift(k: any, ctx: any, cf: CFrame, rx: number, h: number, rz: number, color: Color3?): BasePart
	local H = h / 0.45
	return mound(k, ctx, cf * CF(0, -0.55 * H, 0), rx / 0.835, H, rz / 0.835, color)
end

--- Schneeflocke auf der Ebene XZ von base (6 Arme, je `pairs_` Zweigpaare). y = Dicke nach oben.
local function flake(k: any, ctx: any, base: CFrame, r0: number, r1: number, w: number, h: number, pairs_: number, color: Color3, opts: any?)
	for i = 0, 5 do
		local arm = base * ANG(0, i / 6 * TAU, 0)
		local len = r1 - r0
		k.part(ctx, "FrostArm", arm * CF(0, h / 2, -(r0 + r1) / 2), V3(w, h, len), color, opts)
		k.part(ctx, "FrostTip", arm * CF(0, (h - 0.05) / 2, -r1) * ANG(0, rad(45), 0), V3(w * 1.7, h - 0.05, w * 1.7), color, opts)
		for j = 1, pairs_ do
			local at = r0 + len * (j / (pairs_ + 1) + 0.08)
			local bl = len * (0.34 - 0.07 * j)
			for _, s in { -1, 1 } do
				k.part(ctx, "FrostBranch", arm * CF(0, (h - 0.05) / 2, -at) * ANG(0, s * rad(-55), 0) * CF(0, 0, -bl / 2), V3(w * 0.75, h - 0.05, bl), color, opts)
			end
		end
	end
end

--- Dünnes Dreieck frei im Raum (zwei Keile), Dicke t.
local function tri3(k: any, ctx: any, name: string, a: Vector3, b: Vector3, c: Vector3, t: number, color: Color3, opts: any)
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
	local height = math.abs(ab:Dot(up))
	local o = k.with(opts, "shape", "Wedge")
	k.part(ctx, name, CFrame.fromMatrix((a + b) / 2, right, up, back), V3(t, height, math.abs(ab:Dot(back))), color, o)
	k.part(ctx, name, CFrame.fromMatrix((a + c) / 2, -right, up, -back), V3(t, height, math.abs(ac:Dot(back))), color, o)
end

--- Laterne an einer Kette, oberer Haken bei p. Gibt die Leuchte zurück.
local function hanging(k: any, ctx: any, p: Vector3, chain: number, s: number): BasePart
	k.disc(ctx, "LaterneKette", p.X, p.Z, 0.35, p.Y - chain, p.Y, C.silverDark, METAL)
	k.pyramid(ctx, "LaterneDach", CF(p.X, p.Y - chain - s * 0.8, p.Z), s * 1.7, s * 0.9, C.silver, METAL)
	local head = k.part(ctx, "LaterneLicht", CF(p.X, p.Y - chain - s * 1.6, p.Z), V3(s * 1.05, s * 1.6, s * 1.05), C.warm, GLOW)
	k.part(ctx, "LaterneFuss", CF(p.X, p.Y - chain - s * 2.55, p.Z), V3(s * 1.4, s * 0.3, s * 1.4), C.silver, METAL)
	return head
end

--- Eisbogen (Spitzbogen) entlang lokal X. cf = Mitte am Boden.
local function iceArch(k: any, ctx: any, cf: CFrame, half: number, leg: number, w: number, foot: number, rng: any)
	local R = half * 1.5
	local te = math.acos((R - half) / R)
	local N = 4
	local apex = leg + R * math.sin(te)
	for _, s in { -1, 1 } do
		local function at(t: number): Vector3
			local a = te * t
			return cf * V3(s * (half - R + R * math.cos(a)), leg + R * math.sin(a), 0)
		end
		k.part(ctx, "BogenFuss", cf * CF(s * half, foot + 1.2, 0), V3(w * 1.7, 2.4, w * 1.7), C.silver, METAL)
		k.part(ctx, "BogenBein", cf * CF(s * half, (leg + foot + 2.4) / 2, 0), V3(w, leg - foot - 2.4, w), C.ice, ICE_CLEAR)
		k.part(ctx, "BogenKragen", cf * CF(s * half, leg, 0), V3(w * 1.35, 1.1, w * 1.35), C.silver, METAL)
		for i = 0, N - 1 do
			local p, q = at(i / N), at((i + 1) / N)
			k.beam(ctx, "Bogen", p, q + (q - p).Unit * w * 0.25, w * (1 - 0.07 * i), if i % 2 == 0 then C.iceLight else C.ice, ICE_CLEAR, cf.LookVector)
			local m = p:Lerp(q, 0.55)
			k.spike(ctx, "EisZapfen", m.X, m.Y - w * 0.4, m.Z, w * 0.45, k.range(rng, 2, 4.4), k.range(rng, 0, TAU), C.iceLight, ICE)
		end
	end
	local top = cf * CF(0, apex, 0)
	k.part(ctx, "BogenStein", top * ANG(0, 0, rad(45)), V3(w * 1.15, w * 1.15, w * 1.2), C.silver, METAL)
	k.part(ctx, "BogenStern", top * ANG(0, 0, rad(45)), V3(w * 0.6, w * 0.6, w * 1.5), C.glow, GLOW)
	return (top * CF(0, -w * 0.6, 0)).Position
end

--- Schneefall: unsichtbares Band hoch über der Fläche.
local function snowfall(k: any, ctx: any, cf: CFrame, size: Vector3, life: number)
	local p = k.part(ctx, "EisSchneefall", cf, size, C.snow, { transparency = 1 })
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Rate = 8
	e.Lifetime = NumberRange.new(life * 0.8, life)
	e.Speed = NumberRange.new(4, 6)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.SpreadAngle = Vector2.new(14, 14)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-30, 30)
	e.Size = NumberSequence.new(0.75)
	e.Color = ColorSequence.new(hex("#EAF6FF"))
	e.LightEmission = 0.4
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.15), NumberSequenceKeypoint.new(0.85, 0.25), NumberSequenceKeypoint.new(1, 1) })
	e.Parent = p
end

--- Schneebank: wie drift, eigener Name (gehört zur Umgebung, nicht zum Drachen).
local function bank(k: any, ctx: any, cf: CFrame, rx: number, h: number, rz: number, color: Color3?)
	drift(k, ctx, cf, rx, h, rz, color or P.white).Name = "Schneebank"
end

--- Gestrecktes Ellipsoid (volle Masse) aus Eis.
local function drop(k: any, ctx: any, name: string, cf: CFrame, size: Vector3, color: Color3, opts: any?): BasePart
	local p = k.part(ctx, name, cf, size, color, opts or ICE)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

--- Flacher Streifen am Boden von (x0,z0) nach (x1,z1).
local function line(k: any, ctx: any, name: string, x0: number, z0: number, x1: number, z1: number, w: number, y0: number, y1: number, color: Color3, opts: any?)
	local p, q = V3(x0, (y0 + y1) / 2, z0), V3(x1, (y0 + y1) / 2, z1)
	k.part(ctx, name, CFrame.lookAt((p + q) / 2, q), V3(w, y1 - y0, (q - p).Magnitude), color, opts)
end

--- Ring aus n flachen Balken.
local function ring(k: any, ctx: any, name: string, x: number, z: number, r: number, w: number, y0: number, y1: number, n: number, color: Color3, opts: any?)
	local seg = 2 * (r + w / 2) * math.tan(math.pi / n) + 0.05
	for i = 1, n do
		local a = (i - 0.5) / n * TAU
		k.part(ctx, name, CF(x + math.cos(a) * r, (y0 + y1) / 2, z + math.sin(a) * r) * ANG(0, -a, 0), V3(w, y1 - y0, seg), color, opts)
	end
end

local RUNES = {
	{ { 0, -1, 0, 1 }, { 0, -1, 0.7, -0.3 }, { 0, -0.1, 0.7, 0.6 } },
	{ { -0.55, -1, -0.55, 1 }, { 0.55, -1, 0.55, 1 }, { -0.55, -0.35, 0.55, 0.35 } },
	{ { 0, -1, 0, 1 }, { 0, -0.9, -0.75, -0.1 }, { 0, -0.9, 0.75, -0.1 } },
	{ { -0.5, -1, 0.6, 0 }, { 0.6, 0, -0.5, 1 }, { -0.5, -1, -0.5, 1 } },
	{ { 0, -1, 0.7, 0 }, { 0.7, 0, 0, 1 }, { 0, 1, -0.7, 0 }, { -0.7, 0, 0, -1 } },
	{ { -0.65, -0.8, 0.65, 0.8 }, { -0.65, 0.8, 0.65, -0.8 } },
}

--- Leuchtende Drachenrune in der Ebene XZ von cf (lokal -Z = oben), s = halbe Höhe, t = Dicke.
local function rune(k: any, ctx: any, cf: CFrame, s: number, t: number, index: number, color: Color3)
	for _, q in RUNES[index % #RUNES + 1] do
		local p0, p1 = cf * V3(q[1] * s, 0, q[2] * s), cf * V3(q[3] * s, 0, q[4] * s)
		k.part(ctx, "Rune", CFrame.lookAt((p0 + p1) / 2, p1, cf.UpVector), V3(s * 0.26, t, (p1 - p0).Magnitude + s * 0.2), color, GLOW)
	end
end

--- Arm einer Riesen-Schneeflocke am Boden: weisse Fassung, leuchtender Kern, Zweige, goldene Knoten. cf = Mitte, lokal -Z = Richtung.
local function flakeArm(k: any, ctx: any, cf: CFrame, r0: number, r1: number, w: number, branches: { { number } }, lit: number)
	-- Höhen: Zweige 0.17 / 0.22, Arm 0.19 / 0.24, Knoten 0.25 bis 0.30 (nichts liegt genau aufeinander)
	local L = r1 - r0
	k.part(ctx, "FlockeFassung", cf * CF(0, 0.13, -(r0 + r1) / 2), V3(w, 0.12, L), P.pale, FLAT)
	k.part(ctx, "FlockeKern", cf * CF(0, 0.19, -(r0 + r1 - w * 1.6) / 2), V3(w * 0.42, 0.1, L - w * 1.6), frost(lit), GLOW)
	for _, b in branches do
		for _, s in { -1, 1 } do
			local at = cf * CF(0, 0, -b[1]) * ANG(0, s * rad(-60), 0)
			k.part(ctx, "FlockeFassung", at * CF(0, 0.11, -b[2] / 2), V3(w * 0.72, 0.12, b[2]), P.pale, FLAT)
			k.part(ctx, "FlockeKern", at * CF(0, 0.17, -b[2] / 2), V3(w * 0.3, 0.1, b[2] - w * 1.5), frost(lit - 0.18), GLOW)
			k.part(ctx, "FlockeSpitze", at * CF(0, 0.14, -b[2]) * ANG(0, rad(45), 0), V3(w * 0.95, 0.16, w * 0.95), P.pale, FLAT)
		end
		k.part(ctx, "FlockeKnoten", cf * CF(0, 0.2, -b[1]) * ANG(0, rad(45), 0), V3(w * 1.35, 0.2, w * 1.35), P.goldLit, GLOW)
	end
	k.part(ctx, "FlockeKnoten", cf * CF(0, 0.15, -r1) * ANG(0, rad(45), 0), V3(w * 2.1, 0.2, w * 2.1), P.goldLit, GLOW)
	k.part(ctx, "FlockeKern", cf * CF(0, 0.2, -r1) * ANG(0, rad(45), 0), V3(w * 1.1, 0.2, w * 1.1), frost(lit + 0.15), GLOW)
end

--- Spitzbogen-Fenster an einer Wand. cf = Mitte der Unterkante auf der Wand, lokal -Z zeigt in den Raum.
--- low/high = Leuchtstufen unten/oben; warm = goldenes Licht.
local function gothic(k: any, ctx: any, cf: CFrame, w: number, h: number, low: number, high: number, warm: boolean?)
	local n = math.max(3, math.floor(h / 9))
	local function glow(t: number): Color3
		if warm then
			return P.goldDark:Lerp(P.flame, t)
		end
		return frost(low + (high - low) * t)
	end
	for i = 1, n do
		k.part(ctx, "FensterGlas", cf * CF(0, h * (i - 0.5) / n, -0.3), V3(w, h / n, 0.8), glow((i - 1) / n), GLOW)
	end
	k.part(ctx, "FensterGlas", cf * CF(0, h, -0.2) * ANG(0, 0, rad(45)), V3(w * 0.7071, w * 0.7071, 0.7), glow(1), GLOW)
	local f = math.max(1, w * 0.1)
	for _, s in { -1, 1 } do
		k.part(ctx, "FensterRahmen", cf * CF(s * (w + f) / 2, h / 2, -0.9), V3(f, h, 2), P.white, MARBLE)
		k.beam(ctx, "FensterRahmen", cf * V3(s * (w / 2 + f * 0.6), h - f * 0.3, -0.9), cf * V3(-s * f * 0.2, h + w / 2 + f * 0.8, -0.9), f, P.white, MARBLE, cf.LookVector)
	end
	local bars = if w > 11 then { -1 / 6, 1 / 6 } else { 0 }
	for _, b in bars do
		k.part(ctx, "FensterSprosse", cf * CF(b * w, (h + w * (0.5 - math.abs(b))) / 2, -0.8), V3(f * 0.45, h + w * (0.5 - math.abs(b)), 0.6), P.shade, MARBLE)
	end
	for i = 1, n - 1 do
		k.part(ctx, "FensterSprosse", cf * CF(0, h * i / n, -0.7), V3(w, f * 0.4, 0.6), P.shade, MARBLE)
	end
	k.part(ctx, "FensterBank", cf * CF(0, -f * 0.5, -1.2), V3(w + f * 3.4, f, 3), P.white, MARBLE)
	k.part(ctx, "FensterStein", cf * CF(0, h + w / 2 + f * 0.9, -1.3) * ANG(0, 0, rad(45)), V3(f * 1.5, f * 1.5, 1.8), P.gold, GOLD)
end

--- Runder Palast-Turm. cf = Mitte am Fuss, lokal -Z zeigt zum Betrachter. rows = Fensterreihen.
local function tower(k: any, ctx: any, cf: CFrame, d: number, h: number, spire: number, rows: number, solid: boolean?)
	local x, y, z = cf.X, cf.Y, cf.Z
	local body = if solid then MARBLE_SOLID else MARBLE
	k.disc(ctx, "TurmFuss", x, z, d * 1.2, y, y + d * 0.16, P.shade, body)
	k.disc(ctx, "TurmSchaft", x, z, d, y + d * 0.16, y + h, P.white, body)
	k.disc(ctx, "TurmBand", x, z, d * 1.05, y + d * 0.16, y + d * 0.22, P.goldLit, GLOW)
	k.disc(ctx, "TurmKragen", x, z, d * 1.1, y + h - d * 0.42, y + h - d * 0.2, P.royal, MARBLE)
	k.disc(ctx, "TurmBand", x, z, d * 1.14, y + h - d * 0.2, y + h - d * 0.15, P.goldLit, GLOW)
	k.disc(ctx, "TurmKranz", x, z, d * 1.28, y + h - d * 0.15, y + h + d * 0.04, P.white, MARBLE)
	for i = 0, 9 do
		local m = cf * ANG(0, (i + 0.5) / 10 * TAU, 0) * CF(0, h + d * 0.13, -d * 0.57)
		k.part(ctx, "TurmZinne", m, V3(d * 0.2, d * 0.2, d * 0.11), P.white, MARBLE)
	end
	k.disc(ctx, "TurmHals", x, z, d * 0.78, y + h, y + h + d * 0.5, P.shade, MARBLE)
	k.disc(ctx, "TurmBand", x, z, d * 0.86, y + h + d * 0.44, y + h + d * 0.5, P.goldLit, GLOW)
	local top = cf * CF(0, h + d * 0.5, 0)
	k.disc(ctx, "TurmDachSchnee", x, z, d * 1.02, y + h + d * 0.5, y + h + d * 0.6, P.white, SNOW)
	k.pyramid(ctx, "TurmDach", top, d * 0.8, spire, P.royal, MARBLE)
	k.pyramid(ctx, "TurmDach", top * ANG(0, rad(45), 0), d * 0.8, spire * 0.96, P.deep, MARBLE)
	k.disc(ctx, "TurmKnauf", x, z, d * 0.07, y + h + d * 0.5 + spire * 0.94, y + h + d * 0.5 + spire * 1.1, P.gold, GOLD)
	k.part(ctx, "TurmStern", top * CF(0, spire * 1.1 + d * 0.08, 0) * ANG(rad(45), 0, rad(45)), V3(d, d, d) * 0.13, frost(0.8), GLOW)
	-- Fenster: warmes Licht hinter Spitzbögen
	for j = 1, rows do
		local wy = d * 0.3 + (h - d * 0.95) * (j - 0.5) / rows - d * 0.16
		for _, a in (if j % 2 == 1 then { -48, 0, 48 } else { -24, 24 }) do
			local w = cf * ANG(0, rad(a), 0) * CF(0, wy, -d * 0.5)
			k.part(ctx, "TurmFensterRand", w * CF(0, d * 0.17, 0.1), V3(d * 0.22, d * 0.46, 0.9), P.deep, MARBLE)
			k.part(ctx, "TurmFensterRand", w * CF(0, d * 0.4, 0.15) * ANG(0, 0, rad(45)), V3(d * 0.155, d * 0.155, 0.9), P.deep, MARBLE)
			k.part(ctx, "TurmFenster", w * CF(0, d * 0.18, 0), V3(d * 0.13, d * 0.36, 1.2), P.flame, GLOW)
			k.part(ctx, "TurmFenster", w * CF(0, d * 0.36, 0.05) * ANG(0, 0, rad(45)), V3(d * 0.092, d * 0.092, 1.2), P.flame, GLOW)
		end
	end
end

--[[
	Gefrorener Wasserfall. cf = Mitte der Oberkante auf der Wand, lokal -Z zeigt von der Wand weg.
	Aufbau: blaue Säulen hinten, Leuchten dazwischen, drei versetzte Vorhänge scharfer Zapfen, Schneekuppe, Eisfuss.
	hangs = endet frei in der Luft (Inselrand).
]]
local function frozenFall(k: any, ctx: any, cf: CFrame, width: number, height: number, rng: any, hangs: boolean?)
	local n = math.max(4, math.floor(width / 4))
	local step = width / n
	--- scharfer vierkantiger Zapfen, Oberkante y unter der Mauerkrone
	local function icicle(x: number, y: number, out: number, w: number, L: number, color: Color3)
		k.pyramid(ctx, "EisfallVorn", cf * CF(x, -y, -out) * ANG(0, rad(k.range(rng, 25, 65)), math.pi), w, L, color, ICE)
	end
	for i = 1, n do
		local x = -width / 2 + (i - 0.5) * step
		local mid = 1 - math.abs(x) / (width / 2)
		local L = if hangs then height * (0.4 + mid * 0.3) else height * (if mid > 0.2 then 1.02 else 0.66)
		local col = P.royal:Lerp(P.ice, if i % 2 == 0 then 0.75 else 0.45)
		k.part(ctx, "EisfallHinten", cf * CF(x, -L / 2, -step * 0.25) * ANG(0, 0, math.pi / 2), V3(L, step * 1.35, step * 1.35), col, { material = "Ice", shape = "Cylinder" })
		if hangs or mid <= 0.2 then
			icicle(x, L - 0.2, step * 0.25, step * 1.25, height * 0.22, col)
		end
		if i < n then
			k.part(ctx, "EisfallLicht", cf * CF(x + step / 2, -height * 0.46, -step * 0.8), V3(step * 0.26, height * (0.3 + 0.5 * mid), step * 0.26), frost(0.42), GLOW)
		end
	end
	local tiers = if hangs then { 0, 0.26 } else { 0, 0.27, 0.54 }
	for t, y0 in tiers do
		local m = if t % 2 == 1 then n else n - 1
		for i = 1, m do
			local x = (i - (m + 1) / 2) * step
			local mid = 1 - math.abs(x) / (width / 2 + 1)
			local L = height * k.range(rng, 0.2, 0.34) * (0.55 + 0.75 * mid)
			icicle(x + k.range(rng, -0.5, 0.5), height * y0 + k.range(rng, 0, height * 0.06), step * (0.85 + 0.12 * (3 - t)), step * k.range(rng, 0.85, 1.15), L, if (i + t) % 2 == 0 then P.white else P.pale)
		end
	end
	drop(k, ctx, "EisfallSchnee", cf * CF(0, -0.2, -step * 0.5), V3(width * 1.12, 4.4, step * 3.4), P.white, SNOW)
	if not hangs then
		for i = 0, 3 do -- Eisfuss: aufgestaute Schollen
			local x = (i - 1.5) * width * 0.27
			drop(k, ctx, "EisfallFuss", cf * CF(x, -height, -step * k.range(rng, 0.9, 1.5)), V3(width * 0.45, height * k.range(rng, 0.09, 0.16), step * 3.6), if i % 2 == 0 then P.ice else P.pale)
		end
		bank(k, ctx, cf * CF(-width * 0.55, -height, -step * 1.2), width * 0.4, 3.6, step * 2.6)
		bank(k, ctx, cf * CF(width * 0.56, -height, -step * 1.2), width * 0.36, 2.8, step * 2.4, P.shade)
	end
end

--- Grosse Eislaterne: Marmorsockel, Eis-Käfig, warmer Kristall, Schneedach. Gibt den Leuchtkern zurück.
local function iceLantern(k: any, ctx: any, x: number, y: number, z: number, s: number): BasePart
	local c = CF(x, y, z) * ANG(0, rad(45), 0)
	k.disc(ctx, "EislaterneFuss", x, z, 6.4 * s, y, y + 1 * s, P.shade, MARBLE_SOLID)
	k.disc(ctx, "EislaterneFuss", x, z, 4.4 * s, y + 1 * s, y + 5.4 * s, P.white, MARBLE_SOLID)
	k.disc(ctx, "EislaterneRing", x, z, 5 * s, y + 4.4 * s, y + 5 * s, P.gold, GOLD)
	k.part(ctx, "EislaterneTeller", c * CF(0, 5.8 * s, 0), V3(6, 0.9, 6) * s, P.gold, GOLD)
	for _, q in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		k.part(ctx, "EislaterneStab", c * CF(q[1] * 2.3 * s, 9.2 * s, q[2] * 2.3 * s), V3(0.9, 6, 0.9) * s, P.pale, ICE)
	end
	k.pyramid(ctx, "EislaterneLicht", c * CF(0, 9 * s, 0), 3 * s, 3 * s, P.flameCore, GLOW)
	k.pyramid(ctx, "EislaterneLicht", c * CF(0, 9 * s, 0) * ANG(math.pi, 0, 0), 3 * s, 2.6 * s, P.flame, GLOW)
	k.part(ctx, "EislaterneTeller", c * CF(0, 12.4 * s, 0), V3(6.4, 0.7, 6.4) * s, P.gold, GOLD)
	k.pyramid(ctx, "EislaterneDach", c * CF(0, 12.75 * s, 0), 6.8 * s, 3 * s, P.white, SNOW)
	k.part(ctx, "EislaterneKnauf", c * CF(0, 16 * s, 0) * ANG(rad(45), 0, rad(45)), V3(1.1, 1.1, 1.1) * s, P.gold, GOLD)
	return k.part(ctx, "EislaterneKern", c * CF(0, 9 * s, 0), V3(1, 1, 1) * s, P.flameCore, GLOW)
end

--- Wandlaterne: cf auf der Wand, lokal -Z zeigt in den Raum.
local function sconce(k: any, ctx: any, cf: CFrame, s: number)
	k.part(ctx, "WandlaterneArm", cf * CF(0, 2.5 * s, -1 * s), V3(0.8, 0.8, 2.4) * s, P.gold, GOLD)
	k.pyramid(ctx, "WandlaterneDach", cf * CF(0, 1.5 * s, -2.2 * s), 3 * s, 1.7 * s, P.gold, GOLD)
	k.part(ctx, "WandlaterneLicht", cf * CF(0, 0, -2.2 * s), V3(1.8, 3, 1.8) * s, P.flame, GLOW)
	k.part(ctx, "WandlaterneFuss", cf * CF(0, -1.8 * s, -2.2 * s), V3(2.4, 0.6, 2.4) * s, P.gold, GOLD)
end

---------------------------------------------------------------------------
-- Lobby
---------------------------------------------------------------------------

--LOBBY_START
--- Wandpunkt der Tribüne: Radius r um die Tribünen-Mitte, Winkel a, Höhe y; lokal +Z zeigt zum Platz.
local function arcPoint(T: any, r: number, a: number, y: number): CFrame
	return CF(T.center.x + r * math.sin(a), y, T.center.z - r * math.cos(a)) * ANG(0, -a, 0)
end

--- Palast auf der Rückwand der Tribüne: Thronturm mit Giebelhalle, Flügel mit Zinnen, runde Türme, Brücken.
local function palace(k: any, ctx: any, env: any)
	local T = env.layout.tribune
	local base = T.top + 27 + 1.5 -- Oberkante der Rückwand
	local r0 = T.back + 2
	local function face(r: number, a: number, y: number): CFrame -- lokal -Z zum Platz
		return arcPoint(T, r, a, y) * ANG(0, math.pi, 0)
	end
	local hall = face(r0 + 7, 0, base)
	-- Thronturm hinter der Halle und zwei Begleiter
	tower(k, ctx, hall * CF(0, 0, 11), 25, 58, 50, 3)
	for _, s in { -1, 1 } do
		tower(k, ctx, hall * CF(s * 23, -2, 1), 12, 43, 29, 3)
	end
	-- Halle: weisser Marmor, steiles blaues Dach, grosses Rosenfenster
	k.part(ctx, "PalastHalle", hall * CF(0, 14, 0), V3(34, 28, 14), P.white, MARBLE)
	k.part(ctx, "PalastSockel", hall * CF(0, 1.4, 0), V3(36, 2.8, 16), P.shade, MARBLE)
	k.part(ctx, "PalastGesims", hall * CF(0, 28.4, 0), V3(36, 1.4, 16), P.gold, GOLD)
	for _, s in { -1, 1 } do
		k.part(ctx, "PalastGiebel", hall * CF(s * 8.5, 37.5, 0) * ANG(0, s * rad(-90), 0), V3(13, 17, 17), P.white, { shape = "Wedge", material = "Marble" })
		-- Dachflächen mit Schneekante
		local a, b = hall * V3(s * 19.4, 27.6, 0), hall * V3(0, 47.6, 0)
		local mid = (a + b) / 2
		local up = hall.LookVector
		k.part(ctx, "PalastDach", CFrame.lookAt(mid, b, up), V3(1.6, 18, (b - a).Magnitude), P.royal, MARBLE)
		k.beam(ctx, "PalastOrtgang", hall * V3(s * 19.6, 27.4, -8.8), hall * V3(0, 47.8, -8.8), 1.8, P.white, SNOW, up)
		k.part(ctx, "PalastPfosten", hall * CF(s * 15.5, 14, -7.4), V3(3.4, 28, 2.4), P.shade, MARBLE)
		gothic(k, ctx, hall * CF(s * 9.6, 5, -7), 5, 10, 0, 1, true)
	end
	gothic(k, ctx, hall * CF(0, 3.5, -7), 7.5, 12, 0, 1, true)
	local rose = hall * CF(0, 34.5, -8.6)
	k.part(ctx, "PalastRose", rose * ANG(0, rad(90), 0), V3(1, 13, 13), P.gold, { material = "Metal", shape = "Cylinder" })
	k.part(ctx, "PalastRose", rose * CF(0, 0, -0.2) * ANG(0, rad(90), 0), V3(1.2, 11, 11), P.flame, { material = "Neon", shape = "Cylinder" })
	flake(k, ctx, rose * CF(0, 0, -0.75) * ANG(rad(-90), 0, 0), 0.4, 4.4, 0.8, 0.5, 1, P.white, MARBLE)
	local star = hall * CF(0, 50.5, -8.4)
	k.part(ctx, "PalastStern", star * ANG(0, 0, rad(45)), V3(3, 3, 3), frost(0.9), GLOW)

	-- Flügel: Zinnenmauer auf der ganzen Rückwand, dazwischen Türme, aussen abgestuft kleiner
	local r = r0 + 4
	for _, s in { -1, 1 } do
		for i, q in { { 0.235, 13, 25, 24 }, { 0.43, 11, 17, 19 }, { 0.635, 16, 28, 32 } } do
			tower(k, ctx, face(r, s * q[1], base - 1), q[2], q[3], q[4], if i == 3 then 2 else 1)
		end
		for _, q in { { 0.13, 0.205, 10 }, { 0.27, 0.4, 8 }, { 0.46, 0.595, 6 } } do
			local a = s * (q[1] + q[2]) / 2
			local w = (q[2] - q[1]) * r
			local c = face(r, a, base)
			k.part(ctx, "PalastFluegel", c * CF(0, q[3] / 2, 0), V3(w, q[3], 6), P.white, MARBLE)
			k.part(ctx, "PalastGesims", c * CF(0, q[3] + 0.4, 0), V3(w, 0.8, 7.4), P.gold, GOLD)
			local n = math.max(2, math.floor(w / 4.2))
			for i = 1, n do
				k.part(ctx, "PalastZinne", c * CF((i - (n + 1) / 2) * w / n, q[3] + 1.9, -2.6), V3(w / n * 0.55, 2.4, 1.4), P.white, MARBLE)
			end
			local m = math.max(1, math.floor(w / 8))
			for i = 1, m do
				local wc = c * CF((i - (m + 1) / 2) * w / m, q[3] * 0.28, -3)
				k.part(ctx, "PalastFenster", wc * CF(0, q[3] * 0.18, 0), V3(1.8, q[3] * 0.36, 0.6), P.flame, GLOW)
				k.part(ctx, "PalastFenster", wc * CF(0, q[3] * 0.36, 0.05) * ANG(0, 0, rad(45)), V3(1.27, 1.27, 0.6), P.flame, GLOW)
			end
		end
	end
	-- Wandpfeiler auf der blauen Rückwand, oben und unten Gold, dazwischen Laternen
	for _, a in { 0.115, 0.3, 0.447, 0.6 } do
		for _, s in { -1, 1 } do
			local p = face(r0 - 0.4, s * a, 0)
			k.part(ctx, "PalastPfeiler", p * CF(0, T.top + 12.5, 0), V3(3.4, 25, 2.4), P.white, MARBLE)
			k.part(ctx, "PalastKapitell", p * CF(0, T.top + 25.4, -0.2), V3(4.8, 1.6, 3.2), P.gold, GOLD)
			k.part(ctx, "PalastKapitell", p * CF(0, T.top + 0.9, -0.2), V3(4.8, 1.8, 3.2), P.shade, MARBLE)
			sconce(k, ctx, p * CF(0, T.top + 14, -1.2), 0.85)
		end
	end
end

--- Platz: Medaillon mit Runenring, leuchtende Wege zu Eiern, Park, Fusion und Glaswand.
local function plazaFloor(k: any, ctx: any)
	local function inlay(x: number, z: number, d: number, y: number)
		k.disc(ctx, "FrostScheibe", x, z, d, -0.3, y, P.goldLit, { material = "Neon", collide = true })
		k.disc(ctx, "FrostScheibe", x, z, d * 0.972, -0.3, y + 0.05, P.white, { material = "Marble", collide = true })
		k.disc(ctx, "FrostScheibe", x, z, d * 0.9, -0.3, y + 0.1, P.deep, { material = "Ice", collide = true })
	end
	inlay(0, 0, 80, 0.23)
	ring(k, ctx, "MedaillonRing", 0, 0, 25.6, 0.7, 0.2, 0.4, 36, P.goldLit, GLOW)
	for i = 0, 23 do
		rune(k, ctx, ANG(0, -i / 24 * TAU, 0) * CF(0, 0.36, -30.8), if i % 2 == 0 then 2.5 else 1.8, 0.1, i, frost(if i % 2 == 0 then 0.65 else 0.4))
	end

	-- Wege: blaues Eis, goldene Kante, Leuchtpfeile vom Portal weg
	local function path(x0: number, z0: number, x1: number, z1: number, w: number)
		local d = V3(x1 - x0, 0, z1 - z0)
		local dir = d.Unit
		local side = V3(-dir.Z, 0, dir.X)
		line(k, ctx, "Weg", x0, z0, x1, z1, w, -0.2, 0.12, P.deep, ICE)
		for _, s in { -1, 1 } do
			local o = side * s * (w / 2 + 0.2)
			line(k, ctx, "WegRand", x0 + o.X, z0 + o.Z, x1 + o.X, z1 + o.Z, 0.9, -0.2, 0.2, P.goldLit, GLOW)
		end
		local n = math.max(1, math.floor(d.Magnitude / 7))
		for i = 1, n do
			local c = V3(x0, 0, z0) + d * ((i - 0.4) / n)
			for _, s in { -1, 1 } do
				local e = c - dir * 1.8 + side * s * 2.6
				line(k, ctx, "WegPfeil", e.X, e.Z, c.X, c.Z, 0.7, 0.05, 0.18, frost(0.62 - 0.3 * i / n), GLOW)
			end
		end
	end
	path(0, -40, 0, -76, 14)
	path(-40, 0, -98, 0, 11)
	path(40, 0, 66, 0, 11)

	-- Zwei kleine Flocken-Felder links und rechts der Eier-Tribüne
	for _, sx in { -1, 1 } do
		inlay(sx * 47, -38, 24, 0.14)
		flake(k, ctx, CF(sx * 47, 0.12, -38), 0.6, 8.6, 1.1, 0.2, 2, P.pale, ICE)
		k.part(ctx, "FlockeKnoten", CF(sx * 47, 0.3, -38) * ANG(0, rad(45), 0), V3(2.4, 0.3, 2.4), frost(0.7), GLOW)
	end
	-- Eis-Fliesen im Schachbrett
	for ix = 0, 7 do
		for iz = 0, 3 do
			if (ix + iz) % 2 == 0 then
				local x0, z0 = -76 + ix * 19, if iz == 0 then -54.5 else -57 + iz * 19
				local z1 = if iz == 0 then -38.6 else z0 + 18.4
				if iz > 0 then
					z0 += 0.6
				end
				k.rect(ctx, "EisFliese", x0 + 0.6, x0 + 18.4, z0, z1, -0.3, 0.05, hex("#B4D2E6"), ICE)
			end
		end
	end
end

function World.lobby(k: any, ctx: any, env: any)
	local M = env.folder
	local rng = env.rng
	local Mat = Enum.Material
	restyle(M, {
		Plaza = { P.white, Mat.Marble }, Forecourt = { P.white, Mat.Marble }, ParkNook = { P.white, Mat.Marble }, FuserNook = { P.white, Mat.Marble },
		PlazaLine = { P.royal, Mat.SmoothPlastic }, PortalField = { P.deep, Mat.Marble }, PortalFieldDiamond = { P.deep, Mat.Marble }, PortalFieldDisc = { P.deep, Mat.Marble },
		PlazaWall = { P.wall, Mat.Marble },
		TribuneTier = { P.wall, Mat.Marble }, TribuneTrim = { P.white, Mat.Snow }, TribuneStep = { P.white, Mat.Marble },
		TribuneSide = { P.white, Mat.Marble }, TribuneBackWall = { hex("#3A5788"), Mat.Marble }, TribuneBackCap = { P.white, Mat.Marble },
		IslandTop = { P.white, Mat.Snow }, SnowMound = { P.white, Mat.Snow },
		LampHead = { P.flame, Mat.Neon }, LampPole = { P.gold, Mat.Metal }, LampCap = { P.gold, Mat.Metal }, LampTop = { P.gold, Mat.Metal },
		GlassLamp = { P.flame, Mat.Neon }, GlassLampMast = { P.gold, Mat.Metal }, GlassRail = { P.gold, Mat.Metal }, GlassSill = { P.white, Mat.Marble }, GlassPost = { P.white, Mat.Marble },
		IceGate = { frost(0.45), Mat.Neon, 0.1 }, IceArch = { P.pale, Mat.Ice, 0 }, FrozenFall = { P.ice, Mat.Ice, 0.1 },
	})
	for _, d in M:GetDescendants() do
		if d:IsA("PointLight") and d.Parent and (d.Parent.Name == "LampHead" or d.Parent.Name == "GlassLamp") then
			d.Color = P.flameCore
			d.Range = 26
		end
	end

	plazaFloor(k, ctx)
	palace(k, ctx, env)

	-- Mauern: Schneekappe mit Goldband, weisse Eckpfosten mit blauem Dach
	local wh = k.M.Map.lobby.wall.height
	for i, w in {
		{ 69, 90, -60, -57 }, { -90, -69, -60, -57 }, { 87, 90, -57, -33 }, { -90, -87, -57, -9 }, { -90, -87, 7, 30 },
		{ 87, 113, -33, -30 }, { 113, 116, -33, 33 }, { 87, 113, 30, 33 }, { -115, -90, -19, -16 }, { -118, -115, -19, 16 }, { -115, -90, 13, 16 },
	} do
		local dy = (i % 3) * 0.06
		k.rect(ctx, "MauerGold", w[1] - 0.2, w[2] + 0.2, w[3] - 0.2, w[4] + 0.2, wh - 0.8 + dy, wh - 0.2, P.gold, GOLD)
		k.rect(ctx, "MauerKappe", w[1] - 0.5, w[2] + 0.5, w[3] - 0.5, w[4] + 0.5, wh - 0.2, wh + 0.6 + dy, P.white, SNOW)
	end
	for _, s in { -1, 1 } do -- Schrägen neben der Glaswand
		local p, q = V3(s * 88, 0, 31.5), V3(s * 61.5, 0, 58)
		line(k, ctx, "MauerGold", p.X, p.Z, q.X, q.Z, 3.4, wh - 0.8, wh - 0.2, P.gold, GOLD)
		line(k, ctx, "MauerKappe", p.X, p.Z, q.X, q.Z, 4, wh - 0.2, wh + 0.66, P.white, SNOW)
	end
	for _, p in { { -71, -58.5 }, { 71, -58.5 }, { -88.5, -58.5 }, { 88.5, -58.5 }, { 88.5, -31.5 }, { 114.5, -31.5 }, { 114.5, 31.5 }, { -116.5, -17.5 }, { -116.5, 14.5 }, { -88.5, 29 } } do
		k.rect(ctx, "EckPfosten", p[1] - 2.2, p[1] + 2.2, p[2] - 2.2, p[2] + 2.2, 0, wh + 3, P.white, MARBLE)
		k.rect(ctx, "EckKappe", p[1] - 2.7, p[1] + 2.7, p[2] - 2.7, p[2] + 2.7, wh + 3, wh + 3.7, P.gold, GOLD)
		k.pyramid(ctx, "EckSpitze", CF(p[1], wh + 3.7, p[2]), 4.8, 6, P.royal, MARBLE)
		k.part(ctx, "EckStern", CF(p[1], wh + 10, p[2]) * ANG(rad(45), 0, rad(45)), V3(1, 1, 1), P.gold, GOLD)
	end
	-- Schnee am Mauerfuss, innen
	for _, b in { { -86, -50, 5, 9 }, { -85, 21, 4, 6 }, { 86, -50, 5, 8 }, { -78, -56, 8, 4 }, { 79, -56, 8, 4 }, { -110, -14.4, 7, 3.4 }, { 109, -28.6, 7, 3.4 }, { 109, 29, 7, 3.4 } } do
		bank(k, ctx, CF(b[1], 0, b[2]), b[3], k.range(rng, 1.4, 2.4), b[4])
	end

	-- Eisbögen mit warmer Laterne: Park-Nische und Südost-Ecke
	local a1 = iceArch(k, ctx, CF(-88.5, 0, -1) * ANG(0, rad(90), 0), 11, 13, 2.8, wh, rng)
	k.light(hanging(k, ctx, a1, 2.4, 1.7), P.flameCore, 30, 1.2)
	local a2 = iceArch(k, ctx, CF(74.6, 0, 44.6) * ANG(0, rad(45), 0), 11, 13, 2.8, wh, rng)
	k.light(hanging(k, ctx, a2, 2.4, 1.7), P.flameCore, 30, 1.2)

	-- Laternen aufwerten
	for _, s in { { -70, -45 }, { 70, -45 }, { -66, 44 }, { 66, 44 } } do
		k.rect(ctx, "LaterneSockel", s[1] - 1.5, s[1] + 1.5, s[2] - 1.5, s[2] + 1.5, 0, 1.6, P.white, MARBLE)
		k.pyramid(ctx, "LaterneDach", CF(s[1], 14.6, s[2]), 4, 2.4, P.white, SNOW)
	end

	-- Tribüne: Goldlinie unter jeder Schneekante, Zapfen, Schnee auf den Seitenblöcken
	local T = env.layout.tribune
	for ti, tier in T.tiers do
		local nSeg = 16
		local dA = 2 * T.halfAngle / nSeg
		for s = 0, nSeg - 1 do
			local a = -T.halfAngle + (s + 0.5) * dA
			local stair = false
			for _, aisle in T.aisles do
				stair = stair or math.abs(a - aisle) < dA * 0.5 + 5 / tier.front
			end
			if not stair then
				k.part(ctx, "StufenGold", arcPoint(T, tier.front - 0.1, a, tier.top - 1.35), V3(2 * tier.front * math.sin(dA / 2) + 0.1, 0.5, 0.5), P.goldLit, GLOW)
			end
		end
		for i = if ti == 1 then 5 else -4, 4 do
			local a = i * 0.137 + k.range(rng, -0.03, 0.03)
			if math.abs(math.abs(a) - 0.1646) > 0.075 then
				local L = k.range(rng, 2, 4)
				k.pyramid(ctx, "StufenZapfen", arcPoint(T, tier.front - 0.4, a, tier.top - 0.5) * ANG(0, 0, math.pi), 1.3, L, P.pale, ICE)
			end
		end
		for _, s in { -1, 1 } do
			local rm = (tier.front + tier.back) / 2
			local a = s * (T.halfAngle + 2.8 / rm)
			drop(k, ctx, "SeitenSchnee", arcPoint(T, rm, a, tier.top + 2.8), V3(6.6, 3.6, (tier.back - tier.front) * 0.96), P.white, SNOW)
		end
	end

	-- gefrorene Wasserfälle am Inselrand, Wehen über den eckigen Schneehaufen
	for _, w in { { -128.6, -30, 90 }, { 130.6, -45, -90 } } do
		frozenFall(k, ctx, CF(w[1], 0.2, w[2]) * ANG(0, rad(w[3]), 0), 14, 64, rng, true)
	end
	for _, s in { { -100, -70 }, { 105, -80 } } do
		bank(k, ctx, CF(s[1], -0.5, s[2]) * ANG(0, k.range(rng, 0, 3), 0), 13, 3.6, 11)
	end
	snowfall(k, ctx, CF(0, 46, -45), V3(150, 1, 90), 11)
	snowfall(k, ctx, CF(0, 46, 25), V3(170, 1, 60), 11)
end
--LOBBY_END

---------------------------------------------------------------------------
-- Alter Skelettdrache (nur Ersatz, falls das Modell EisSkelettdrache fehlt)
---------------------------------------------------------------------------

local F = -40
local CZ = 224
local Z0 = 330 -- Rückgrat des Skeletts (DragonArenaService.Builder, themes.Eis)

local function spineY(x: number): number
	local function core(v: number): number
		return F + 43 + 7 * math.cos(v / 50)
	end
	return if x > 69 then core(69) - (x - 69) * 1.15 else core(x)
end

--- Drachenschwinge aus Knochen mit zerschlissener Eishaut.
local function wing(k: any, ctx: any, root: Vector3, elbow: Vector3, wrist: Vector3, tips: { Vector3 })
	k.beam(ctx, "SchwingeArm", root, elbow, 4.6, C.bone)
	k.beam(ctx, "SchwingeArm", elbow, wrist, 3.6, C.boneDark)
	for _, p in { root, elbow, wrist } do
		k.part(ctx, "SchwingeGelenk", CF(p), V3(6, 6, 6), C.bone, { shape = "Ball" })
	end
	local up = (wrist - elbow).Unit
	k.beam(ctx, "SchwingeKralle", wrist, wrist + V3(up.X * 4, 8, 0), 1.8, C.iceLight, ICE)
	local skin = { material = "Ice", transparency = 0.25 }
	for i, tip in tips do
		local mid = wrist:Lerp(tip, 0.5) + V3(0, 2.4, 0)
		k.beam(ctx, "SchwingeFinger", wrist, mid, 2.2, C.boneDark)
		k.beam(ctx, "SchwingeFinger", mid, tip, 1.5, C.bone)
		local nxt = tips[i + 1] or root
		-- Bogen zwischen zwei Fingern: Kerbe zur Hand hin
		local notch = wrist:Lerp((tip + nxt) / 2, 0.7)
		local a = wrist:Lerp(tip, 0.94)
		local b = if tips[i + 1] then wrist:Lerp(nxt, 0.94) else root
		tri3(k, ctx, "SchwingeHaut", wrist, a, notch, 0.35, C.iceLight, skin)
		tri3(k, ctx, "SchwingeHaut", wrist, notch, b, 0.35, C.ice, skin)
	end
end

local function leg(k: any, ctx: any, hip: Vector3, knee: Vector3, ankle: Vector3, s: number)
	local solid = { collide = true }
	k.beam(ctx, "SkelettBein", hip, knee, 4.6 * s, C.bone, solid)
	k.beam(ctx, "SkelettBein", knee, ankle, 3.6 * s, C.boneDark, solid)
	k.part(ctx, "SkelettGelenk", CF(knee), V3(6, 6, 6) * s, C.bone, { shape = "Ball" })
	for j = -1, 1 do
		k.beam(ctx, "SkelettKralle", ankle, V3(ankle.X - 8, F + 0.7, ankle.Z + j * 3.6), 1.9, if j == 0 then C.bone else C.boneDark)
	end
end

local function skull(k: any, ctx: any, rng: any)
	local S = 1.5
	local head = CF(-128, F + 24, Z0 - 10) * ANG(0, rad(-38), 0) * ANG(0, 0, rad(-8))
	local function h(x: number, y: number, z: number): CFrame
		return head * CF(x * S, y * S, z * S)
	end
	local function b(name: string, cf: CFrame, x: number, y: number, z: number, color: Color3, opts: any?)
		k.part(ctx, name, cf, V3(x, y, z) * S, color, opts)
	end
	-- Nasenrücken, Nasenspitze, Nasenhorn
	b("SchaedelNase", h(-14.2, 3.4, 0) * ANG(0, rad(90), 0), 8.6, 3.8, 11.4, C.bone, { shape = "Wedge" })
	b("SchaedelNase", h(-20.4, -3.6, 0) * ANG(0, 0, rad(12)), 1.6, 3.6, 7.4, C.bone)
	b("SchaedelHorn", h(-17.6, 3.4, 0) * ANG(0, rad(-90), 0), 1.4, 4.4, 4, C.iceLight, { shape = "Wedge", material = "Ice" })
	b("SchaedelGrat", h(0.5, 6.6, 0) * ANG(0, rad(90), 0), 2, 2.6, 15, C.boneDark, { shape = "Wedge" })
	for _, s in { -1, 1 } do
		-- Braue und Jochbein: aus dem runden Auge wird ein schmaler, böser Schlitz
		b("SchaedelBraue", h(-4.6, 4.5, s * 8) * ANG(0, 0, rad(15)), 11, 2.8, 5, C.bone)
		b("SchaedelJoch", h(-3.4, -1.1, s * 7.9) * ANG(0, 0, rad(-7)), 11, 2.9, 4.6, C.boneDark)
		b("SchaedelAuge", h(-9, 1.6, s * 7.4), 2, 4.4, 3.4, C.bone)
		b("SchaedelPupille", h(-5.6, 1.7, s * 10), 0.55, 2.6, 0.5, C.night)
		b("SchaedelLeiste", h(-13.5, -5, s * 5.2), 14, 1.5, 1, C.boneDark)
		b("SchaedelKiefer", h(3.4, -6.6, s * 5.8) * ANG(0, 0, rad(-14)), 4.6, 10, 2, C.boneDark)
		-- Stachelkranz hinten, Hornspitzen
		k.beam(ctx, "SchaedelStachel", h(6, 1.5, s * 7).Position, h(15, 3.5, s * 13).Position, 3, C.bone)
		k.beam(ctx, "SchaedelHornspitze", h(21.6, 23, s * 9.9).Position, h(21.5, 33, s * 8.6).Position, 1.9, C.iceLight, ICE)
		k.part(ctx, "SchaedelRing", CFrame.lookAt(h(16.4, 13.4, s * 8.8).Position, h(22, 24, s * 10).Position), V3(5.4, 5.4, 1.8), C.silver, METAL)
		-- Fangzahn oben, Zahnreihe unten
		local fp = h(-18.9, -5, s * 4.4).Position
		k.spike(ctx, "SchaedelZahn", fp.X, fp.Y, fp.Z, 3.4, 9.5, rad(38), C.bone)
		for t = 0, 3 do
			local jaw = h(-9, -10, 0) * ANG(0, 0, rad(13)) * CF((-8.4 + t * 4) * S, 2.9 * S, s * 4 * S)
			k.part(ctx, "SchaedelZahn", jaw * ANG(0, rad(90 * t), 0), V3(2.2, 4.2, 2.2), C.bone, { shape = "CornerWedge" })
		end
		-- Eiszapfen am Unterkiefer
		for t = 0, 0 do
			local p = h(-15 + t * 8, -12.2 + t * 1.8, s * 3.6).Position
			k.spike(ctx, "EisZapfen", p.X, p.Y, p.Z, 1.5, 4.5 - t, k.range(rng, 0, TAU), C.iceLight, ICE)
		end
	end
	mound(k, ctx, h(1.4, 5.9, 0), 10 * S, 2.6 * S, 9.2 * S)
end

local function skeleton(k: any, ctx: any, rng: any)
	-- Eis-Sehnen zwischen den Wirbeln (vorher schwebten die Schwanzwirbel)
	local prev: Vector3? = nil
	for i = 0, 22 do
		local x = -105 + i * 9.6
		local p = V3(x, spineY(x), Z0)
		if prev then
			local d = if x > 69 then math.max(1.8, 5.4 - (x - 69) * 0.09) else 5.2
			k.rod(ctx, "SkelettSehne", prev, p, d, if i % 2 == 0 then C.ice else C.iceDeep, ICE)
		end
		prev = p
	end
	-- Schwanzende am Boden mit Eis-Klinge
	local tail = { V3(107, F + 1.4, Z0), V3(117, F + 1.2, 327), V3(127, F + 1.1, 322), V3(136, F + 1, 315) }
	for i = 1, 3 do
		k.rod(ctx, "SkelettSehne", tail[i], tail[i + 1], 1.6, C.ice, ICE)
		k.part(ctx, "SkelettSchwanz", CFrame.lookAt(tail[i + 1], tail[i]), V3(3.4 - i * 0.4, 3 - i * 0.3, 5), if i % 2 == 0 then C.bone else C.boneDark)
	end
	tri3(k, ctx, "SkelettKlinge", V3(134, F + 1, 317), V3(146, F + 1.4, 316), V3(137, F + 1.2, 304.5 + 5), 0.8, C.ice, ICE)
	-- Rückenkristalle
	for i = 4, 18, 2 do
		local x = -105 + i * 9.6
		local hgt = 5 + 8 * math.sin((i - 3) / 16 * math.pi)
		k.crystal(ctx, CF(x + 1, spineY(x) + 4, Z0) * ANG(0, 0, rad(-16)) * ANG(0, rad(45), 0), 2 + hgt * 0.16, hgt, if i % 4 == 0 then C.ice else C.iceDeep, ICE, false)
	end
	-- Beine (Blick nach Westen), Schulter und Becken
	for _, s in { -1, 1 } do
		leg(k, ctx, V3(-70, 1, Z0 + s * 5), V3(-76, -17, Z0 + s * 15), V3(-68, F + 4, Z0 + s * 14), 1)
		leg(k, ctx, V3(68, 0, Z0 + s * 5), V3(82, -15, Z0 + s * 14), V3(74, F + 4, Z0 + s * 13), 1.1)
	end
	-- Schwingen: hinten nach Osten, vorn nach Westen über den Schädel
	wing(k, ctx, V3(-46, 11, 335), V3(-22, 40, 348), V3(8, 50, 356), { V3(82, 46, 366), V3(74, 24, 367), V3(48, 8, 364) })
	wing(k, ctx, V3(-50, 11, 325), V3(-72, 40, 320), V3(-92, 50, 317), { V3(-158, 44, 322), V3(-148, 24, 320), V3(-118, 14, 320) })
	-- Schnee auf Wirbeln und zwischen den Rippen, Zapfen an den Rippenbögen
	for i = 5, 17, 3 do
		local x = -105 + i * 9.6
		mound(k, ctx, CF(x, spineY(x) + 4.4, Z0), 6.4, 1.5, 5.2)
	end
	for i = 0, 7 do
		local x = -57 + i * 16.5
		local R = 25 + 6 * math.sin(i / 7 * math.pi)
		-- nur an der Südseite: vor den Rippen steht die Kampf-Kamera
		local a = rad(122) * 0.36
		k.spike(ctx, "EisZapfen", x + 1.6, spineY(x) - 2.4 - (1 - math.cos(a)) * 31, Z0 + math.sin(a) * R, 1.8, k.range(rng, 5, 9), k.range(rng, 0, TAU), C.iceLight, ICE)
		if i % 2 == 0 then
			drift(k, ctx, CF(x + 6, F, Z0 + k.range(rng, 10, 22)) * ANG(0, k.range(rng, -0.4, 0.4), 0), k.range(rng, 10, 15), k.range(rng, 1.8, 3), k.range(rng, 6, 9), if i % 4 == 0 then C.snow2 else C.snow)
		end
	end
	-- gefrorenes Drachenherz: Eissäulen von Rückgrat und Boden halten es
	local hx = 10
	k.rod(ctx, "HerzEis", V3(hx, spineY(hx) - 4, Z0), V3(hx, F + 25, Z0), 3, C.ice, ICE)
	k.disc(ctx, "HerzEis", hx, Z0, 15, F - 0.4, F + 1.2, C.iceDeep, { material = "Ice", collide = true })
	k.disc(ctx, "HerzEis", hx, Z0, 8, F + 1.2, F + 5, C.ice, { material = "Ice", collide = true })
	k.disc(ctx, "HerzEis", hx, Z0, 4, F + 5, F + 14, C.iceLight, { material = "Ice", collide = true })
	local heart = k.part(ctx, "Drachenherz", CF(hx, F + 19.5, Z0) * ANG(rad(45), 0, rad(35.26)), V3(6.4, 6.4, 6.4), C.glow, GLOW)
	k.part(ctx, "HerzHuelle", CF(hx, F + 19.5, Z0) * ANG(rad(45), 0, rad(35.26)), V3(9.4, 9.4, 9.4), C.iceLight, { material = "Ice", transparency = 0.55 })
	k.light(heart, C.glow, 46, 2)
	for i = 0, 4 do
		local a = i / 5 * TAU + 0.3
		k.crystal(ctx, CF(hx + math.cos(a) * 6, F + 0.4, Z0 + math.sin(a) * 6) * ANG(0, -a, 0) * ANG(0, 0, rad(-24)), 1.9, 4 + i % 2 * 2, if i % 2 == 0 then C.ice else C.iceLight, ICE, false)
	end
	skull(k, ctx, rng)
end

---------------------------------------------------------------------------
-- Arena
---------------------------------------------------------------------------

--ARENA_START
--- Boden: Flocke, Runenband, Wege zu den Toren, Bühne des Drachen. Alles flach (Kampfzone).
local function arenaFloor(k: any, ctx: any, boden: Instance?)
	if boden then
		for _, d in boden:GetChildren() do
			if d:IsA("BasePart") and d.Name == "ArenaFloorBlob" then
				-- Flecken nur noch als leise Tiefe im Eis (alle gleich: sie liegen fast auf einer Höhe und würden sonst flimmern)
				d.Material = Enum.Material.Ice
				d.Color = P.night:Lerp(P.deep, 0.6)
			end
		end
	end

	-- Riesen-Schneeflocke: Nord zur Glaswand, Süd zum Drachen, vier Arme in die Ecken
	local c = CF(0, F, CZ)
	flakeArm(k, ctx, c, 62, 124, 3.4, { { 78, 26 }, { 98, 17 } }, 0.62)
	flakeArm(k, ctx, c * ANG(0, math.pi, 0), 62, 69, 3.4, {}, 0.62)
	for _, a in { 60, -60, 120, -120 } do
		flakeArm(k, ctx, c * ANG(0, rad(a), 0), 62, 138, 3.4, { { 94, 28 }, { 116, 18 } }, 0.62)
	end

	-- leise Flocken im Eis zwischen den Armen
	for _, s in { -1, 1 } do
		flake(k, ctx, CF(s * 52, F, 133) * ANG(0, rad(s * 30), 0), 2, 14, 1.4, 0.14, 2, hex("#356CA8"), ICE)
	end

	-- dünner Rahmen: verbindet die Spitzen der Flocke
	local tipX, tipZ = 138 * math.sin(rad(60)), 138 * math.cos(rad(60))
	for _, s in { -1, 1 } do
		for _, q in { { 4, CZ - 122, tipX - 4, CZ - tipZ - 2 }, { tipX, CZ - tipZ + 4, tipX, 204 }, { tipX, 232.5, tipX, CZ + tipZ - 4 } } do
			line(k, ctx, "FlockeRahmen", s * q[1], q[2], s * q[3], q[4], 1.3, F, F + 0.18, P.pale, FLAT)
			line(k, ctx, "FlockeRahmen", s * q[1], q[2], s * q[3], q[4], 0.5, F, F + 0.23, frost(0.35), GLOW)
		end
	end

	-- Runenband um den Mittelkreis: dunkles Eis, goldene Ränder, 24 Runen
	ring(k, ctx, "RunenBand", 0, CZ, 55, 11, F - 0.2, F + 0.14, 36, P.night, ICE)
	ring(k, ctx, "RunenRand", 0, CZ, 61, 1.1, F - 0.2, F + 0.26, 36, P.goldLit, GLOW)
	ring(k, ctx, "RunenRand", 0, CZ, 49, 0.8, F - 0.2, F + 0.24, 36, P.goldLit, GLOW)
	for i = 0, 23 do
		if i % 12 ~= 6 then -- Ost und West: Pfeile zu den Kämpfern
			rune(k, ctx, c * ANG(0, -i / 24 * TAU, 0) * CF(0, 0.16, -55), if i % 4 == 0 then 3.6 else 2.7, 0.1, i, frost(if i % 4 == 0 then 0.75 else 0.45))
		end
	end

	-- Wege von den Kämpfer-Plätzen zu den Toren
	for _, s in { -1, 1 } do
		k.rect(ctx, "TorWeg", math.min(s * 104, s * 192), math.max(s * 104, s * 192), 207.2, 229.2, F - 0.2, F + 0.14, P.royal, ICE)
		for _, z in { 206.2, 230.2 } do
			line(k, ctx, "TorWegRand", s * 104, z, s * 192, z, 2, F - 0.2, F + 0.22, P.white, FLAT)
			line(k, ctx, "TorWegGold", s * 104, z + (if z < 218 then 1.6 else -1.6), s * 192, z + (if z < 218 then 1.6 else -1.6), 0.6, F - 0.2, F + 0.24, P.goldLit, GLOW)
		end
		for i = 0, 4 do
			local x = s * (116 + i * 15)
			for _, e in { -1, 1 } do
				line(k, ctx, "TorWegPfeil", x, 218.2 + e * 5.6, x - s * 5, 218.2, 1.3, F + 0.1, F + 0.2, frost(0.65 - i * 0.1), GLOW)
			end
		end
	end

	-- Bühne unter dem Drachen: Achteck aus Nachteis, weisse Stufe, Goldlinie, Leuchtfuge
	local function stage(d: number): { Vector3 }
		return k.inset({ V3(-112, 0, 299), V3(112, 0, 299), V3(128, 0, 315), V3(128, 0, 360), V3(114, 0, 372), V3(-114, 0, 372), V3(-128, 0, 360), V3(-128, 0, 315) }, d)
	end
	k.fill(ctx, "Buehne", stage(0), F - 0.3, F + 0.18, P.night, ICE)
	for _, e in { { 1, 2.2, 0.25, P.white, FLAT }, { 3, 0.7, 0.25, P.goldLit, GLOW }, { 5.4, 0.9, 0.25, frost(0.6), GLOW } } do
		local poly = stage(e[1])
		for i, p in poly do
			local q = poly[i % #poly + 1]
			line(k, ctx, "BuehneRand", p.X, p.Z, q.X, q.Z, e[2], F - 0.2, F + e[3], e[4], e[5])
		end
	end
	for i = 0, 4 do
		for _, sx in { -1, 1 } do
			rune(k, ctx, CF(sx * (14 + i * 22), F + 0.2, 309.6), 2.6, 0.1, i, frost(0.55))
		end
	end
end

--- Schneekante am Mauerfuss: flache Zungen und weiche Bänke, Tore und Bühne bleiben frei.
local function arenaSnow(k: any, ctx: any, rng: any)
	local hull = { V3(-90, 0, 72), V3(90, 0, 72), V3(199, 0, 140), V3(199, 0, 329), V3(150, 0, 377), V3(-150, 0, 377), V3(-199, 0, 329), V3(-199, 0, 140) }
	local count = 0
	for i, p in hull do
		local q = hull[i % #hull + 1]
		local d = q - p
		local n = math.max(1, math.floor(d.Magnitude / 17))
		for j = 0, n - 1 do
			local c = p + d * ((j + 0.5) / n)
			local gate = math.abs(c.X) > 190 and math.abs(c.Z - 218) < 32
			if not gate then
				count += 1
				k.disc(ctx, "SchneeKante", c.X, c.Z, k.range(rng, 24, 38), F - 0.3, F + (if count % 4 == 0 then 0.19 else 0.26 + (count % 4) * 0.05), if count % 3 == 0 then P.shade else P.white, SNOW)
				if count % 2 == 0 and c.Z < 360 then
					bank(k, ctx, CFrame.lookAt(V3(c.X, F, c.Z), V3(q.X, F, q.Z)), k.range(rng, 7, 11), k.range(rng, 3, 5.5), k.range(rng, 13, 20), if count % 4 == 0 then P.shade else P.white)
				end
			end
		end
	end
end

--- Geflügeltes Flocken-Wappen unter der Glaswand: Hintergrund der Kampf-Kamera.
local function crest(k: any, ctx: any)
	local y, z = -17.5, 72.4
	k.part(ctx, "WappenRing", CF(0, y, z - 0.3) * ANG(0, rad(90), 0), V3(1.6, 36, 36), P.goldLit, { material = "Neon", shape = "Cylinder" })
	k.part(ctx, "WappenScheibe", CF(0, y, z) * ANG(0, rad(90), 0), V3(1.8, 32.6, 32.6), P.night, { material = "Marble", shape = "Cylinder" })
	local face = CF(0, y, z + 0.9) * ANG(rad(90), 0, 0)
	flake(k, ctx, face, 2, 13.6, 1.7, 0.9, 2, hex("#9CC4D6"), GLOW)
	k.part(ctx, "WappenStern", face * CF(0, 0.7, 0) * ANG(0, rad(45), 0), V3(4.6, 1.6, 4.6), P.gold, GOLD)
	k.part(ctx, "WappenStern", face * CF(0, 1, 0) * ANG(0, rad(45), 0), V3(2.8, 1.8, 2.8), frost(0.8), GLOW)
	-- Schwingen aus Eisklingen: lange unten, kurze oben
	for _, s in { -1, 1 } do
		for i, f in { { 3, 50 }, { 11, 46 }, { 19, 40 }, { 28, 32 }, { 40, 24 }, { 56, 18 } } do
			local a = rad(f[1])
			local dir = V3(s * math.cos(a), math.sin(a), 0)
			local nrm = V3(-s * math.sin(a), math.cos(a), 0)
			local root = V3(s * 13, -24 + i * 0.9, z - 0.8 + i * 0.35)
			local tip = root + dir * f[2]
			local w = 5.6 - i * 0.35
			local mid = root + dir * f[2] * 0.62 + nrm * w * 0.9
			tri3(k, ctx, "WappenFeder", root - nrm * w * 0.45, tip, mid, 1.2, if i % 2 == 0 then P.pale else P.white, ICE)
			tri3(k, ctx, "WappenFeder", root - nrm * w * 0.45, mid, root + nrm * w * 0.55, 1.2, if i % 2 == 0 then P.pale else P.white, ICE)
			k.beam(ctx, "WappenKiel", root + V3(0, 0, 0.6), root + dir * f[2] * 0.86 + nrm * w * 0.2 + V3(0, 0, 0.6), 0.7, frost(0.6 - i * 0.05), GLOW)
		end
	end
end

function World.arena(k: any, ctx: any, env: any)
	local A = env.folder
	local rng = env.rng
	local Mat = Enum.Material
	restyle(A, {
		ArenaFloor = { P.deep, Mat.Ice }, ArenaFloorEdge = { P.white, Mat.Snow },
		FrozenLake = { P.deep, Mat.Ice }, MidDisc = { P.royal, Mat.Ice }, MidRing = { P.white, Mat.SmoothPlastic },
		MidRingGlow = { frost(0.6), Mat.Neon }, ClawMark = { frost(0.7), Mat.Neon }, ClawPad = { frost(0.7), Mat.Neon },
		FighterPad = { P.royal, Mat.Ice }, FighterRing = { P.goldLit, Mat.Neon }, FighterArrow = { frost(0.7), Mat.Neon },
		IceCrack = { hex("#2C5A8C"), Mat.Ice, 1 }, -- alte Zufalls-Risse unsichtbar, die Flocke ordnet den Boden
		ArenaPebble = { hex("#5E93BE"), Mat.Ice },
		Crystal = { hex("#4F97CF"), Mat.Ice, 0.04 }, CrystalTip = { P.pale, Mat.Ice, 0.04 },
		SnowMound = { P.white, Mat.Snow }, SkullSnow = { C.snow, Mat.Snow }, WallSnow = { P.white, Mat.Snow },
		-- Skelettdrache: unverändert
		SkeletonSpike = { C.boneDark, Mat.Plaster }, SkullTop = { C.bone, Mat.Plaster }, SkullSnout = { C.bone, Mat.Plaster }, SkullJaw = { C.boneDark, Mat.Plaster },
		SkullTooth = { C.bone, Mat.SmoothPlastic }, SkullEye = { C.night, Mat.SmoothPlastic }, SkullEyeGlow = { hex("#3FC4FF"), Mat.Neon }, SkullNostril = { C.night, Mat.SmoothPlastic },
		SkeletonSpine = { C.bone, Mat.Plaster }, SkeletonRib = { C.bone, Mat.Plaster }, SkullHorn = { C.boneDark, Mat.Plaster },
		PerchRock = { hex("#4A6488"), Mat.Slate }, PerchPlate = { P.white, Mat.Snow }, PerchTrim = { P.goldLit, Mat.Neon },
		JumpStone = { hex("#5E7BA0"), Mat.Slate }, JumpStoneGlow = { frost(0.6), Mat.Neon },
		WallPanel = { P.wall, Mat.Marble }, WallPillar = { P.white, Mat.Marble }, WallPillarBase = { P.shade, Mat.Marble }, WallPillarCap = { P.gold, Mat.Metal },
		WallJoint = { P.goldLit, Mat.Neon }, WallPlinth = { P.shade, Mat.Marble }, WallPlinthStep = { P.shade, Mat.Marble },
		WallCap = { P.white, Mat.Marble }, GlassBase = { P.wall, Mat.Marble },
		Banner = { hex("#2E7BEE"), Mat.SmoothPlastic }, BannerHem = { P.royal, Mat.SmoothPlastic }, BannerMark = { P.white, Mat.SmoothPlastic }, BannerRod = { P.gold, Mat.Metal },
		BannerTip = { P.gold, Mat.SmoothPlastic }, BannerTrim = { P.gold, Mat.SmoothPlastic },
		GateLintel = { P.white, Mat.Marble }, GateJamb = { P.white, Mat.Marble }, GateJambCap = { P.gold, Mat.Metal }, GateArch = { P.white, Mat.Marble },
		GateTympanum = { P.royal, Mat.Ice }, GateBand = { P.gold, Mat.Metal }, GateBar = { P.gold, Mat.Metal }, GateStud = { P.gold, Mat.Metal },
		GateKick = { P.gold, Mat.Metal }, GateLamp = { P.flame, Mat.Neon }, GateDoor = { P.deep, Mat.Marble }, GateSeam = { P.night, Mat.SmoothPlastic }, GateMark = { P.white, Mat.Marble },
	})
	local boden = A:FindFirstChild("Boden")
	-- Knochen in zwei Tönen (feste Reihenfolge der Teile)
	local count = 0
	if boden then
		for _, d in boden:GetChildren() do
			if d.Name == "SkeletonSpine" or d.Name == "SkeletonRib" then
				count += 1
				if count % 2 == 0 then
					(d :: BasePart).Color = C.boneDark
				end
			end
		end
	end

	arenaFloor(k, ctx, boden)
	task.wait()
	arenaSnow(k, ctx, rng)
	crest(k, ctx)
	-- weiche Wehen über den eckigen Schneeplatten
	if boden then
		for _, d in boden:GetChildren() do
			if d.Name == "SnowMound" and d:IsA("BasePart") then
				local cf = ctx.origin:Inverse() * d.CFrame
				-- auf den Wegen zu den Toren liegt kein Schnee
				local onPath = math.abs(cf.Z - 218) < 24
				d.Transparency = if onPath then 1 else 0
				if onPath then
					continue
				end
				bank(k, ctx, CF(cf.X, F, cf.Z) * cf.Rotation, d.Size.X * 0.98, d.Size.Y * 0.62 + 3.2, d.Size.Z * 1.02)
			end
		end
	end

	-- Fensterwand hinter dem Drachen: tiefblau oben, hell unten, die Rippen stehen davor im Gegenlicht
	for i = -3, 3 do
		local tall = i % 2 ~= 0 -- dort hängt kein Banner
		gothic(k, ctx, CF(i * 33.33, -35.5, 378.9), if i == 0 then 19 else 17, if tall then 74 else 45, 0.6, 0.12)
	end
	-- warme Fenster in den freien Schrägen und Seitenfeldern
	for _, w in {
		{ -199.9, 186.5, -90, 22 }, { 199.9, 186.5, 90, 42 }, { 199.9, 249.8, 90, 42 }, { -199.9, 249.8, -90, 22 },
	} do
		gothic(k, ctx, CF(w[1], -12, w[2]) * ANG(0, rad(w[3]), 0), 10, w[4] * 0.8, 0.2, 0.9, true)
	end
	task.wait()

	-- kalte Fenster unter den übrigen Bannern (nicht am Nordost-Turm und nicht, wo schon Fenster sind)
	for _, d in A.Walls:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Banner" then
			local p = (ctx.origin:Inverse() * d.CFrame).Position
			local done = (p.Z > 370 and math.abs(p.X) < 80) or (p.X < -190 and p.Z < 260) or (p.X > 100 and p.X < 110 and p.Z < 85)
			if not done then
				local rot = (ctx.origin:Inverse() * d.CFrame).Rotation
				local wall = CF(p.X, -24, p.Z) * rot * ANG(0, if (rot * V3(0, 0, -1)):Dot(V3(0, 0, CZ) - V3(p.X, 0, p.Z)) > 0 then 0 else math.pi, 0)
				gothic(k, ctx, wall * CF(0, 0, 0.4), 9, 30, 0.42, 0.06)
			end
		end
	end

	-- vier Palast-Türme
	tower(k, ctx, CF(-92, F, 77) * ANG(0, rad(-150), 0), 21, 112, 46, 4, true)
	tower(k, ctx, CF(92, F, 77) * ANG(0, rad(150), 0), 21, 112, 46, 4, true)
	tower(k, ctx, CF(-173, F, 352) * ANG(0, rad(-45), 0), 27, 118, 54, 4, true)
	tower(k, ctx, CF(173, F, 352) * ANG(0, rad(45), 0), 27, 118, 54, 4, true)
	task.wait()

	-- gefrorene Wasserfälle: neben der Glaswand, an den Schrägen und Seiten, links und rechts der Fensterwand
	for _, w in {
		{ -70, 70.5, 0, 1, 17 }, { 70, 70.5, 0, 1, 17 }, { -158.5, 114.5, 0.537, 0.844, 24 }, { 131, 97, -0.537, 0.844, 24 },
		{ -199, 281.5, 1, 0, 22 }, { 199, 314, -1, 0, 20 },
	} do
		local p = V3(w[1], 57.5, w[2])
		frozenFall(k, ctx, CFrame.lookAt(p, p + V3(w[3], 0, w[4])), w[5], 97.5, rng)
	end
	task.wait()

	-- Laternen an allen hohen Pfeilern: warmer Takt rund um die Arena
	local toLocal = ctx.origin:Inverse()
	for _, d in A.Walls:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "WallPillar" and d.Size.Y > 90 then
			local cf = toLocal * d.CFrame
			local inward = if (cf * V3(0, 0, -5) - V3(0, 9, CZ)).Magnitude < (cf * V3(0, 0, 5) - V3(0, 9, CZ)).Magnitude then -1 else 1
			local face = CF(cf.X, 0, cf.Z) * cf.Rotation * (if inward < 0 then CF() else ANG(0, math.pi, 0))
			if math.abs(cf.X) > 95 or cf.Z < 100 then
				sconce(k, ctx, face * CF(0, 3, -1), 1.25)
			end
			k.part(ctx, "PfeilerBeschlag", face * CF(0, 22, -0.5), V3(5.4, 2.4, 3.4), P.gold, GOLD)
		end
	end

	-- Tore: weisse Pfosten mit Dach, Eisgiebel, goldener Stern
	for _, s in { -1, 1 } do
		local g = CFrame.lookAt(V3(s * 198, F, 218.2), V3(0, F, 218.2))
		for _, e in { -1, 1 } do
			k.part(ctx, "TorPfosten", g * CF(e * 16.4, 34, -0.8), V3(5, 68, 5), P.white, MARBLE)
			k.part(ctx, "TorKappe", g * CF(e * 16.4, 68.6, -0.8), V3(6.6, 1.4, 6.6), P.gold, GOLD)
			k.pyramid(ctx, "TorDach", g * CF(e * 16.4, 69.3, -0.8), 6.4, 15, P.royal, MARBLE)
			k.part(ctx, "TorKappe", g * CF(e * 16.4, 47, -0.8), V3(6, 1.2, 6), P.gold, GOLD)
			k.part(ctx, "TorGiebel", g * CF(e * 7, 73, -0.6) * ANG(0, e * rad(-90), 0), V3(2.6, 15, 14), P.ice, { shape = "Wedge", material = "Ice", transparency = 0.1 })
			sconce(k, ctx, g * CF(e * 16.4, 30, -3.3), 1.7)
		end
		k.part(ctx, "TorStern", g * CF(0, 71, -2.2) * ANG(0, 0, rad(45)), V3(6, 6, 1.2), P.gold, GOLD)
		local star = k.part(ctx, "TorStern", g * CF(0, 71, -2.7) * ANG(0, 0, rad(45)), V3(3.4, 3.4, 1.2), P.flameCore, GLOW)
		k.light(star, P.flameCore, 50, 1.6)
		for i = -2, 2 do
			local p = (g * CF(i * 5, 60.4, -1.8)).Position
			local L = k.range(rng, 7, 13)
			drop(k, ctx, "TorZapfen", CF(p.X, p.Y - L * 0.4, p.Z), V3(1.8, L, 1.8), if i % 2 == 0 then P.white else P.pale)
		end
	end

	-- Horste: Schneerand und Eisbart
	for _, p in { { -172, 262, 34 }, { 152, 300, 46 }, { -150, 140, 30 }, { 150, 140, 42 } } do
		for i = 0, 6 do
			local a = i / 7 * TAU + 0.6
			local L = k.range(rng, 6, 13)
			drop(k, ctx, "HorstZapfen", CF(p[1] + math.cos(a) * 11.6, F + p[3] - 1 - L * 0.36, p[2] + math.sin(a) * 11.6), V3(2.6, L, 2.6), if i % 2 == 0 then P.ice else P.pale)
		end
		bank(k, ctx, CF(p[1], F, p[2]), 17, 4, 15)
	end

	-- vier grosse Eislaternen am Rand der Kampfzone, zwei vor dem Wappen
	for _, p in { { -141, 180 }, { 141, 180 }, { -139, 268 }, { 136, 262 } } do
		local core = iceLantern(k, ctx, p[1], F, p[2], 1.25)
		if p[2] < 200 then
			k.light(core, P.flameCore, 46, 1.6)
		end
	end
	iceLantern(k, ctx, -56, F, 88, 1)
	iceLantern(k, ctx, 56, F, 88, 1)

	-- Licht für den Drachen: zwei Strahler von unten vorn, kaltes Licht von hinten aus der Fensterwand
	for _, sx in { -1, 1 } do
		local spot = k.part(ctx, "BuehnenStrahler", CFrame.lookAt(V3(sx * 69, F + 1, 303), V3(sx * 26, 26, 341)), V3(5, 2, 2.4), P.night, MARBLE)
		k.part(ctx, "BuehnenStrahlerLicht", CFrame.lookAt(V3(sx * 69, F + 1, 303), V3(sx * 26, 26, 341)) * CF(0, 0, -1.3), V3(4.2, 1.4, 0.3), frost(0.8), GLOW)
		local l = Instance.new("SpotLight")
		l.Color = hex("#BFE9FF")
		l.Range = 60
		l.Angle = 80
		l.Brightness = 3
		l.Face = Enum.NormalId.Front
		l.Shadows = false
		l.Parent = spot
	end
	k.light(k.part(ctx, "GegenLicht", CF(0, 18, 373), V3(0.4, 0.4, 0.4), P.white, { transparency = 1 }), hex("#59C2FF"), 60, 2.4)

	local maps = game:GetService("ServerStorage"):FindFirstChild("MapModels")
	local library = maps and maps:FindFirstChild("Hero")
	if library == nil or library:FindFirstChild(HERO) == nil then
		skeleton(k, ctx, rng)
	end
	-- neue Knochen wie die alten: Putz statt glattem Kunststoff
	for _, d in ctx.parent:GetChildren() do
		if d:IsA("BasePart") and d.Material == Mat.SmoothPlastic and (d.Color == C.bone or d.Color == C.boneDark) then
			d.Material = Mat.Plaster
		end
	end
	snowfall(k, ctx, CF(0, 40, 170), V3(330, 1, 110), 15)
	snowfall(k, ctx, CF(0, 40, 290), V3(330, 1, 120), 15)
end
--ARENA_END

return World
