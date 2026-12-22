--!strict
--[[
	Upscale/Kreide – Ausbau der Kreide-Welt (Vertrag: siehe Upscale). Thema: der Einschlag, Ende der Dinosaurier.
	Runde 2 (19.12.2026): Meteor-Energie in Violett/Magenta statt Lava, dazu Gold als Abendlicht (klar anders als Feuer).

	  Arena  Wahrzeichen: riesiger, aufgebrochener Eisen-Nickel-Meteorit am Südende (Schale in Platten, vorne abgehoben,
	         darunter facettierter Energie-Kern), erstarrte Einschlag-Krone aus Glas-Zacken, Schweif über die Südmauer,
	         schwebende Trümmer, Riss-Stern in der Wand. Druckwellen-Ringe mit Mitte am Einschlag laufen über den ganzen
	         Boden, dazu helle Auswurf-Strahlen. Unter der Glaswand ein Relief mit dem fallenden Stern.
	  Lobby  Kraterring um das Muster-Feld, schwebender Splitter (Nordwest), Basalt-Gruppe (Nordost), Komet am Himmel,
	         Basalt-Orgelpfeifen hinter der Nordmauer, Sternenstaub.
	Riesen-Skelett: Teile "Skeleton..." ersetzt später ein Blender-Modell, Namen und Lage nicht ändern.
	Umfärben nur mit festen Werten (läuft mehrfach). Teile mit Attribut LavaGlow pulsieren in der Arena auf dem Client
	(ArenaFxController). Flache Teile im Kampffeld: höchstens 0,3 hoch.
	Höhen auf dem Arena-Boden: Strahlen 0,10 | Ring-Bett und Mitte aussen 0,20 | Leuchtlinien und Mitte innen 0,25 | Stern 0,30
	(Bestand: Flecken 0,15 und 0,30). Ringe liegen im Ordner "Druckwelle" mit ZFixSkip, damit ZFix sie nicht anhebt.
]]
local World = {}

local ServerStorage = game:GetService("ServerStorage")

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local TAU = math.pi * 2

local function hex(v: string): Color3
	return Color3.fromHex(v)
end

-- Neon wirkt heller als der Farbwert, darum sind die Stufen bewusst dunkel gewählt.
local ION = { hex("#32094F"), hex("#5A1196"), hex("#8420D8"), hex("#B035F0"), hex("#DC6CFF"), hex("#F9C8FF") }

--- Meteor-Energie: 0 = fast erloschen (tiefes Violett), 1 = frisch (Rosa-Weiss).
local function ion(t: number): Color3
	local f = math.clamp(t, 0, 1) * (#ION - 1)
	local i = math.min(math.floor(f), #ION - 2)
	return ION[i + 1]:Lerp(ION[i + 2], f - i)
end

local GOLD = hex("#E9B057")
local SUNLIT = hex("#D9A066")
local EMBER = hex("#FF9A3C")
local BASALT = hex("#4A4058")
local DARK = hex("#2A2336")
local GLASS = hex("#1E1729")
local IRON = hex("#52475F")
local NICKEL = hex("#BDB3CC")
local BONE = hex("#D9C8A8")
local CHAR = hex("#2A2322")

local NEON = { material = "Neon" }
local METAL = { material = "Metal" }
local ROCK = { material = "Basalt" }
local SLICK = { material = "SmoothPlastic" }

-- Abendsonne steht tief im Nordwesten: Flächen zu ihr bekommen einen goldenen Hauch
local SUN = V3(-0.62, 0.6, -0.5).Unit

---------------------------------------------------------------------------
-- Formen
---------------------------------------------------------------------------

--- Dreieck im Raum als Platte (zwei Keile), Dicke nach innen (weg von `outward`).
local function tri3(k: any, ctx: any, name: string, a: Vector3, b: Vector3, c: Vector3, outward: Vector3, thick: number, color: Color3, opts: any): { BasePart }
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	if ac:Cross(ab).Magnitude < 0.02 then
		return {}
	end
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local shift = right * (if right:Dot(outward) > 0 then -thick / 2 else thick / 2)
	local o = k.with(opts, "shape", "Wedge")
	return {
		k.part(ctx, name, CFrame.fromMatrix((a + b) / 2 + shift, right, up, back), V3(thick, height, math.abs(ab:Dot(back))), color, o),
		k.part(ctx, name, CFrame.fromMatrix((a + c) / 2 + shift, -right, up, -back), V3(thick, height, math.abs(ac:Dot(back))), color, o),
	}
end

local PHI = (1 + math.sqrt(5)) / 2
local ICO_V = {
	V3(-1, PHI, 0), V3(1, PHI, 0), V3(-1, -PHI, 0), V3(1, -PHI, 0), V3(0, -1, PHI), V3(0, 1, PHI),
	V3(0, -1, -PHI), V3(0, 1, -PHI), V3(PHI, 0, -1), V3(PHI, 0, 1), V3(-PHI, 0, -1), V3(-PHI, 0, 1),
}
local ICO_F = {
	{ 1, 12, 6 }, { 1, 6, 2 }, { 1, 2, 8 }, { 1, 8, 11 }, { 1, 11, 12 }, { 2, 6, 10 }, { 6, 12, 5 }, { 12, 11, 3 }, { 11, 8, 7 }, { 8, 2, 9 },
	{ 4, 10, 5 }, { 4, 5, 3 }, { 4, 3, 7 }, { 4, 7, 9 }, { 4, 9, 10 }, { 5, 10, 6 }, { 3, 5, 12 }, { 7, 3, 11 }, { 9, 7, 8 }, { 10, 9, 2 },
}

--- Kugel-Vielflächner: `level` mal geteiltes Ikosaeder (20, 80, 320 Flächen), Ecken auf der Einheitskugel.
local function icoMesh(level: number): ({ Vector3 }, { { number } })
	local verts: { Vector3 } = {}
	for i, v in ICO_V do
		verts[i] = v.Unit
	end
	local faces: { { number } } = {}
	for i, f in ICO_F do
		faces[i] = table.clone(f)
	end
	for _ = 1, level do
		local mid: { [string]: number } = {}
		local function half(a: number, b: number): number
			local key = if a < b then `{a}:{b}` else `{b}:{a}`
			if mid[key] == nil then
				table.insert(verts, (verts[a] + verts[b]).Unit)
				mid[key] = #verts
			end
			return mid[key]
		end
		local out = {}
		for _, f in faces do
			local x, y, z = half(f[1], f[2]), half(f[2], f[3]), half(f[3], f[1])
			table.insert(out, { f[1], x, z })
			table.insert(out, { f[2], y, x })
			table.insert(out, { f[3], z, y })
			table.insert(out, { x, y, z })
		end
		faces = out
	end
	return verts, faces
end

--[[
	Meteorit: Schale aus Platten über einem leuchtenden Kern.
	spec: level (Teilung), plates, gap (Fuge), lift (Höhe je Platte), thick, core (Anteil Radius), color, scale,
	      dents = { { Richtung, Winkel, Tiefe } } Einschlag-Dellen,
	      open = { dir, angle, lift, hole } Platten dort abgehoben, innerhalb `hole` (Bogenmass) fehlen sie,
	      nickel = jede n-te Platte blankes Metall, collide, facets = Kern aus Facetten (sonst Kugel).
	Richtungen sind lokal zu cf. Flächen ganz unter floorY fallen weg.
]]
local function meteorite(k: any, ctx: any, rng: any, cf: CFrame, r: number, spec: any, floorY: number): BasePart?
	local verts, faces = icoMesh(spec.level)
	local scale: Vector3 = spec.scale or Vector3.one
	for i, v in verts do
		local m = k.range(rng, 0.93, 1.05)
		for _, d in spec.dents or {} do
			local a = math.acos(math.clamp(v:Dot(d[1].Unit), -1, 1)) / d[2]
			if a < 1 then
				m -= d[3] * (1 - a * a)
			elseif a < 1.5 then
				m += d[3] * 0.35 * (1.5 - a) * 2
			end
		end
		verts[i] = v * m
	end
	local sites = {}
	for i = 1, spec.plates do
		-- gleichmässig verteilte Richtungen (goldener Winkel) mit etwas Zufall
		local y = 1 - 2 * (i - 0.5) / spec.plates
		local a = i * 2.39996 + k.range(rng, -0.35, 0.35)
		local s = math.sqrt(1 - y * y)
		local dir = V3(math.cos(a) * s, y, math.sin(a) * s)
		local lift = k.range(rng, 0, spec.lift)
		local missing = false
		if spec.open then
			local off = math.acos(math.clamp(dir:Dot(spec.open.dir.Unit), -1, 1)) / spec.open.angle
			if off < 1 then
				lift += spec.open.lift * (1 - off * off * 0.7)
			end
			missing = off * spec.open.angle < (spec.open.hole or 0)
		end
		sites[i] = { dir = dir, lift = lift, tone = k.range(rng, -0.22, 0.1), missing = missing, nickel = spec.nickel ~= nil and i % spec.nickel == 0 }
	end
	local plate: { number } = {}
	local owners: { [number]: { [number]: boolean } } = {}
	for i, f in faces do
		local c = (verts[f[1]] + verts[f[2]] + verts[f[3]]).Unit
		local best, bi = -2, 1
		for j, s in sites do
			local d = c:Dot(s.dir)
			if d > best then
				best, bi = d, j
			end
		end
		plate[i] = bi
		for j = 1, 3 do
			local o = owners[f[j]] or {}
			o[bi] = true
			owners[f[j]] = o
		end
	end
	local crust = { material = "Basalt", collide = spec.collide == true }
	local bare = { material = "Metal", reflectance = 0.06, collide = spec.collide == true }
	for i, f in faces do
		local site = sites[plate[i]]
		local p: { Vector3 } = {}
		local low = true
		if site.missing then
			continue
		end
		for j = 1, 3 do
			local v = verts[f[j]]
			local n = 0
			for _ in owners[f[j]] do
				n += 1
			end
			local pos = v * r
			if n > 1 then
				local side = site.dir - v * (site.dir:Dot(v) / v:Dot(v))
				if side.Magnitude > 0.05 then
					pos += side.Unit * spec.gap
				end
			end
			p[j] = cf * (pos * scale + site.dir * site.lift)
			if p[j].Y > floorY then
				low = false
			end
		end
		if not low then
			local n = (p[2] - p[1]):Cross(p[3] - p[1]).Unit
			local out = ((p[1] + p[2] + p[3]) / 3 - cf.Position).Unit
			if n:Dot(out) < 0 then
				n = -n
			end
			local base: Color3 = if site.nickel then NICKEL else spec.color
			local lit = math.max(0, n:Dot(SUN))
			local color = k.tone(base, math.min(0.35, site.tone + n.Y * 0.16 + k.range(rng, -0.09, 0.09))):Lerp(SUNLIT, 0.55 * lit * lit * lit)
			tri3(k, ctx, "MeteorPlate", p[1], p[2], p[3], out, spec.thick, color, if site.nickel then bare else crust)
		end
	end
	if not spec.facets then
		local core = k.part(ctx, "MeteorCore", cf, scale * (r * 2 * spec.core), ion(0.5), NEON)
		local ball = Instance.new("SpecialMesh")
		ball.MeshType = Enum.MeshType.Sphere
		ball.Parent = core
		core:SetAttribute("LavaGlow", true)
		return core
	end
	-- Kern aus Facetten: in der Öffnung tiefes Violett (dort leuchten Kristalle), in den Fugen heller
	local cv, cfaces = icoMesh(1)
	for i, v in cv do
		cv[i] = v * k.range(rng, 0.9, 1.1)
	end
	local first: BasePart? = nil
	for _, f in cfaces do
		local a, b, c = cf * (cv[f[1]] * r * spec.core * scale), cf * (cv[f[2]] * r * spec.core * scale), cf * (cv[f[3]] * r * spec.core * scale)
		if math.max(a.Y, b.Y, c.Y) > floorY then
			local dir = (cv[f[1]] + cv[f[2]] + cv[f[3]]).Unit
			local hot = if spec.open then math.max(0, dir:Dot(spec.open.dir.Unit)) else 0.5
			local parts = tri3(k, ctx, "MeteorCore", a, b, c, (a + b + c) / 3 - cf.Position, 1.2, ion(0.46 - 0.34 * hot ^ 3 + k.range(rng, -0.1, 0.1)), NEON)
			for _, p in parts do
				p:SetAttribute("LavaGlow", true)
				first = first or p
			end
		end
	end
	return first
end

--- Sechseckige Basalt-Säule (drei gedrehte Quader, Höhen leicht gestuft gegen Flimmern) mit goldener Abendkante.
local function hexColumn(k: any, ctx: any, x: number, z: number, y0: number, y1: number, w: number, yaw: number, color: Color3, opts: any, cap: Color3?)
	for i = 0, 2 do
		local top = y1 - i * 0.12
		local rot = ANG(0, yaw + i * math.pi / 3, 0)
		k.part(ctx, "BasaltPipe", CF(x, (y0 + top) / 2, z) * rot, V3(w * 0.577, top - y0, w), color, opts)
		if cap then
			k.part(ctx, "BasaltCap", CF(x, top + 0.25, z) * rot, V3(w * 0.577 * 0.86, 0.5, w * 0.86), cap, SLICK)
		end
	end
end

--- Geknickter Riss am Boden: Streifen entlang der Punkte (x, z), Breite nimmt zum Ende ab.
local function crack(k: any, ctx: any, name: string, pts: { { number } }, w0: number, w1: number, y0: number, y1: number, color: Color3, opts: any)
	local n = #pts - 1
	for i = 1, n do
		local a, b = pts[i], pts[i + 1]
		local w = w0 + (w1 - w0) * (i - 1) / math.max(1, n - 1)
		k.M.Util.strip(ctx, name, a[1], a[2], b[1], b[2], 0, w, y0, y1, color, w * 0.6, opts)
	end
end

--- Zacke der Einschlag-Krone: dunkles Glas (Pyramide), dahinter eine kleinere leuchtende. Kippt um `tilt` nach aussen (lokal -Z).
local function splash(k: any, ctx: any, x: number, y: number, z: number, outward: Vector3, w: number, h: number, tilt: number, color: Color3, heat: number)
	local base = CFrame.lookAt(V3(x, y, z), V3(x, y, z) + outward) * ANG(-tilt, 0, 0)
	k.pyramid(ctx, "CrownShard", base * CF(0, -w * 0.4, 0), w, h + w * 0.4, color, SLICK)
	k.pyramid(ctx, "CrownGlow", base * CF(0, -w * 0.4, w * 0.34), w * 0.52, (h + w * 0.4) * 0.8, ion(heat), NEON)
end

--- Schweif: flacher, spitz zulaufender Streifen von p0 nach p1, nach hinten immer durchsichtiger. `view` = zum Betrachter.
local function tail(k: any, ctx: any, p0: Vector3, p1: Vector3, w: number, view: Vector3, heat0: number, heat1: number, t0: number, t1: number, segs: number)
	local side = (p1 - p0):Cross(view).Unit
	for i = 0, segs - 1 do
		local a, b = i / segs, (i + 1) / segs
		local wa, wb = w * (1 - a) / 2, w * (1 - b) / 2
		local pa, pb = p0:Lerp(p1, a), p0:Lerp(p1, b)
		local o = { material = "Neon", transparency = t0 + (t1 - t0) * a }
		local c = ion(heat0 + (heat1 - heat0) * a)
		tri3(k, ctx, "ImpactTrail", pa + side * wa, pa - side * wa, pb + side * wb, view, 0.1, c, o)
		if wb > 0.05 then
			tri3(k, ctx, "ImpactTrail", pa - side * wa, pb + side * wb, pb - side * wb, view, 0.1, c, o)
		end
	end
end

--- Schwebender Brocken mit glühenden Fugen.
local function chunk(k: any, ctx: any, rng: any, pos: Vector3, r: number)
	local cf = CF(pos) * ANG(k.range(rng, 0, TAU), k.range(rng, 0, TAU), k.range(rng, 0, TAU))
	meteorite(k, ctx, rng, cf, r, {
		level = 0, plates = 5, gap = r * 0.07, lift = r * 0.1, thick = r * 0.22, core = 0.74, color = IRON,
		scale = V3(1.15, 0.85, 0.95), nickel = if r > 4 then 4 else nil,
	}, -1e6)
end

local function crumb(k: any, ctx: any, rng: any, pos: Vector3, s: number)
	local rot = ANG(k.range(rng, 0, TAU), k.range(rng, 0, TAU), 0)
	k.part(ctx, "Debris", CF(pos) * rot, V3(s, s * 0.75, s * 0.85), k.tone(IRON, k.range(rng, -0.25, 0.1)), { material = "Basalt", shape = if k.range(rng, 0, 1) > 0.5 then "CornerWedge" else "Wedge" })
end

--- Baum aus den Voxel-Vorlagen, in Asche-Violett mit Gold umgefärbt. Fuss genau auf y.
local TREE_COLORS = {
	["7e2c22"] = "#4B3470", ["ff9a3c"] = "#B487D8", ["3a2522"] = "#2B2140", ["d2552a"] = "#7A52A4", ["3b3330"] = "#2E2736", ["ff7a2e"] = "#8A5FB4",
	["55211c"] = "#2B2140", ["8e3424"] = "#463264", ["c8502a"] = "#6E4894", ["f0803a"] = "#A172C9",
	a63e26 = "#573C7C", e5652e = "#C49A5A", ["ff9a2e"] = "#B487D8", ["ffc24a"] = "#D9A066", ["2e2826"] = "#2A2430",
}
local function tree(ctx: any, name: string, x: number, y: number, z: number, scale: number, yaw: number)
	local maps = ServerStorage:FindFirstChild("MapModels")
	local trees = maps and maps:FindFirstChild("Trees")
	local template = trees and trees:FindFirstChild(name)
	if template == nil or not template:IsA("Model") then
		return
	end
	local copy = template:Clone()
	copy.Name = "AshTree"
	copy:SetAttribute("ZFixSkip", true)
	copy:ScaleTo(copy:GetScale() * scale)
	copy:PivotTo(ctx.origin * CF(x, y, z) * ANG(0, yaw, 0))
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			local to = (TREE_COLORS :: any)[d.Color:ToHex()]
			if to then
				d.Color = hex(to)
			end
			d.Material = Enum.Material.SmoothPlastic -- Glut-Punkte der Vorlage sehen hier wie Lichterketten aus
			ctx.counter.n += 1
		end
	end
	copy.Parent = ctx.parent
end

local function emitter(parent: BasePart, texture: string, rate: number, life: NumberRange, props: any)
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Rate = rate
	e.Lifetime = life
	for key, v in props do
		(e :: any)[key] = v
	end
	e.Parent = parent
end

local SPARK_TEX = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds"

--- Sternenstaub: langsam steigende Funken in Violett und Gold.
local function stardust(parent: BasePart, rate: number, size: number, from: string, to: string)
	emitter(parent, SPARK_TEX, rate, NumberRange.new(6, 9), {
		Name = "Sternenstaub",
		Color = ColorSequence.new(hex(from), hex(to)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(0.4, size), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.1), NumberSequenceKeypoint.new(0.75, 0.3), NumberSequenceKeypoint.new(1, 1) }),
		Speed = NumberRange.new(1.5, 4),
		SpreadAngle = Vector2.new(25, 25),
		RotSpeed = NumberRange.new(-40, 40),
		LightEmission = 1,
		EmissionDirection = Enum.NormalId.Top,
	})
end

--- Bestehende Teile umfärben: styles[Name] = { color, material? }.
local function restyle(folder: Instance, styles: any)
	for _, d in folder:GetDescendants() do
		local s = styles[d.Name]
		if s and d:IsA("BasePart") then
			d.Color = s.color
			if s.material then
				d.Material = s.material
			end
		end
	end
end

---------------------------------------------------------------------------
-- Lobby
---------------------------------------------------------------------------

function World.lobby(k: any, ctx: any, env: any)
	local rng = env.rng
	local folder: Instance = env.folder

	restyle(folder, {
		PlazaFloor = { color = hex("#8F869B") },
		PlazaFront = { color = hex("#8F869B") },
		PlazaCorner = { color = hex("#8F869B") },
		Forecourt = { color = hex("#8F869B") },
		NookFloor = { color = hex("#8F869B") },
		FuserNookFloor = { color = hex("#8F869B") },
		Tier1 = { color = hex("#453B54") },
		Tier2 = { color = hex("#4A3F5A") },
		Tier3 = { color = hex("#453B54") },
		Tier4 = { color = hex("#4A3F5A") },
		TierDeck1 = { color = hex("#857A93") },
		TierDeck2 = { color = hex("#857A93") },
		TierDeck3 = { color = hex("#857A93") },
		TierDeck4 = { color = hex("#857A93") },
		Wall = { color = hex("#50455F") },
		Pilaster = { color = hex("#40364F") },
		PlanterBox = { color = hex("#7B7089") },
		GlassPillar = { color = hex("#40364F") },
		PlazaBorder = { color = hex("#54476B") },
		Path = { color = hex("#6A5C80") },
		PathEdge = { color = GOLD },
		FieldBase = { color = hex("#4E4263") },
		FieldInner = { color = hex("#5F5177") },
		FieldFrame = { color = GOLD },
		FieldCircle = { color = GOLD },
		FieldRay = { color = GOLD },
		FieldCorner = { color = ion(0.36) },
		StairEdge = { color = GOLD },
		WallCap = { color = hex("#B08C72") },
		PilasterCap = { color = hex("#B08C72") },
		PlanterSoil = { color = hex("#2E2634") },
		LanternHead = { color = hex("#FFB24A") },
	})
	-- 22.12.2026 (Wunsch des Nutzers): die Laterne bei (-81, -21) macht dem Gruppen-Schild Platz (Config/Group)
	local decor = folder:FindFirstChild("Decor")
	for _, m in if decor then decor:GetChildren() else {} do
		local foot = if m.Name == "Lantern" then m:FindFirstChildWhichIsA("BasePart") else nil
		if foot and (ctx.origin:PointToObjectSpace(foot.Position) * V3(1, 0, 1) - V3(-81, 0, -21)).Magnitude < 4 then
			m:Destroy()
		end
	end
	-- Laub in Violett und Gold statt Grün und Rosa (zwei Töne, je Teil nach Grösse)
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and (d.Name == "PlanterBush" or d.Name == "PlanterLeaves") then
			local s = d.Size.X
			d.Color = if s > 2.3 or (d.Name == "PlanterBush" and s > 1.7) then hex("#6E3FA6") else hex("#B06BDC")
		end
	end

	-- Kraterring um das Muster-Feld: Glas-Platten (mit Lücken an den vier Wegen) auf leuchtendem Bett, Zacken nach aussen
	local R, W, n = 41, 3.4, 40
	for i = 0, n - 1 do
		local t0, t1 = i / n * TAU, (i + 1) / n * TAU
		local tm = (t0 + t1) / 2
		local x, z = math.cos(tm) * R, math.sin(tm) * R
		if math.min(math.abs(x), math.abs(z)) > 7.5 then
			local x0, z0, x1, z1 = math.cos(t0) * R, math.sin(t0) * R, math.cos(t1) * R, math.sin(t1) * R
			k.M.Util.strip(ctx, "CraterGlow", x0, z0, x1, z1, 0, W, 0, 0.1, ion(0.42), 0.3, NEON)
			k.M.Util.strip(ctx, "CraterRing", x0, z0, x1, z1, 0, W - 0.7, 0, 0.22, k.tone(GLASS, k.range(rng, 0, 0.1)), -0.75, SLICK)
		end
	end
	for i = 0, 7 do
		local a = (i + 0.25) / 8 * TAU
		local d = V3(math.cos(a), 0, math.sin(a))
		local s = V3(-d.Z, 0, d.X)
		local r0 = R + W / 2 - 0.2
		local function spike(y1: number, w: number, L: number, color: Color3, o: any)
			k.fill(ctx, "CraterRay", { d * r0 + s * w, d * (r0 + L), d * r0 - s * w }, 0, y1, color, o)
		end
		spike(0.1, 3.5, 13, ion(0.42), NEON)
		spike(0.22, 2.9, 10.6, GLASS, SLICK)
	end

	-- Leuchtnaht unter jeder Tribünen-Stufe (Lage aus den bestehenden Deckplatten, Vorderseite zeigt zum Platz)
	local focus = (ctx.origin * CF(0, 0, 28)).Position
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and string.match(d.Name, "^TierDeck%d$") then
			local toFocus = V3(focus.X - d.Position.X, 0, focus.Z - d.Position.Z).Unit
			local sign = if d.CFrame.LookVector:Dot(toFocus) > 0 then -1 else 1
			local lc = ctx.origin:ToObjectSpace(d.CFrame)
			k.part(ctx, "TierGlow", lc * CF(0, -d.Size.Y / 2 - 0.22, sign * (d.Size.Z / 2 - 0.2)), V3(d.Size.X * 0.99, 0.4, 0.5), ion(0.4), NEON)
		end
	end

	-- Basalt-Orgelpfeifen hinter der Nordmauer, steigen zur Tribüne an (ausserhalb der Mauern, dort läuft niemand)
	for _, side in { -1, 1 } do
		for i = 1, 12 do
			local t = (i - 1) / 11
			local row = i % 2
			local x = side * (99 + row * 6.2 + t * 3)
			local z = -40 - t * 31
			local h = 8 + t * 30 + k.range(rng, -3, 3) + row * 4
			hexColumn(k, ctx, x, z, -3, h, k.range(rng, 6.4, 7.6), k.range(rng, 0, 1), k.tone(BASALT, k.range(rng, -0.2, 0.06)), { material = "Basalt", shadow = row == 0 }, k.tone(SUNLIT, k.range(rng, -0.15, 0.1)))
		end
	end

	-- Schwebender Meteor-Splitter über seinem Krater (Nordwest)
	local sx, sz = -62, -37
	k.disc(ctx, "ShardScorch", sx, sz, 21, 0, 0.14, hex("#4A4056"), { material = "Slate" })
	k.disc(ctx, "ShardScorch", sx + 1, sz + 1, 16.5, 0, 0.21, DARK, { material = "Slate" })
	k.disc(ctx, "ShardPool", sx, sz, 10.4, 0, 0.5, ion(0.34), NEON)
	k.disc(ctx, "ShardPool", sx, sz, 5.6, 0.5, 0.58, ion(0.62), NEON)
	for i = 1, 11 do
		local a = i / 11 * TAU + k.range(rng, -0.12, 0.12)
		local d = V3(math.cos(a), 0, math.sin(a))
		splash(k, ctx, sx + d.X * 6.6, 0, sz + d.Z * 6.6, d, 3, k.range(rng, 2.6, 5.4), 0.6, k.tone(GLASS, k.range(rng, 0.02, 0.14)), 0.45)
	end
	local shard = meteorite(k, ctx, rng, CF(sx, 13.5, sz) * ANG(0.4, 0.7, 0.3), 6.2, {
		level = 1, plates = 16, gap = 0.42, lift = 0.5, thick = 0.9, core = 0.84, color = IRON, scale = V3(0.95, 1.3, 0.92), nickel = 3, facets = true,
	}, 0)
	if shard then
		k.light(shard, ion(0.75), 34, 1.6)
	end
	for i = 1, 12 do
		local a = i / 12 * TAU
		local rr = k.range(rng, 9, 11.5)
		crumb(k, ctx, rng, V3(sx + math.cos(a) * rr, 12 + math.sin(a * 2) * 3 + k.range(rng, -1, 1), sz + math.sin(a) * rr * 0.8), k.range(rng, 0.8, 2))
	end

	-- 22.12.2026 (Wunsch des Nutzers): Krater und Splitter sind fest (zwei unsichtbare, gedrehte Blöcke)
	for i = 0, 1 do
		local wall = k.part(ctx, "SplitterKollision", CF(sx, 11, sz) * ANG(0, i * math.rad(45), 0), V3(14.5, 22, 14.5), DARK, { collide = true, transparency = 1 })
		wall.CanQuery = false
	end

	-- Basalt-Gruppe (Nordost), Gegenstück zum Splitter
	local bx, bz = 66, -43
	k.disc(ctx, "ShardScorch", bx, bz, 16, 0, 0.14, hex("#4A4056"), { material = "Slate" })
	k.disc(ctx, "BasaltSeam", bx, bz, 12.4, 0, 0.24, ion(0.36), NEON)
	for i, c in { { 0, 0, 12 }, { 3.9, 1.2, 7.4 }, { -3.6, 1.8, 9 }, { 0.9, 4, 3.4 }, { -1.2, -4, 10 }, { 3.2, -3.1, 5 }, { -4.2, -2.3, 3 } } do
		hexColumn(k, ctx, bx + c[1], bz + c[2], 0, c[3], 3.9, 0.15 + i * 0.05, k.tone(BASALT, (i % 3 - 1) * 0.08), { material = "Basalt", collide = true }, SUNLIT)
	end

	-- Schalen mit Sternenfeuer auf den Mauer-Pfeilern neben der Tribüne
	for _, side in { -1, 1 } do
		local x, z = side * 68.9, -58.5
		k.disc(ctx, "FireBowl", x, z, 2.6, 4.3, 5.1, DARK, METAL)
		k.disc(ctx, "FireBowl", x, z, 4.4, 5.1, 6.1, GOLD, METAL)
		local glow = k.disc(ctx, "FireEmber", x, z, 3.7, 6.1, 6.25, ion(0.6), NEON)
		local fire = Instance.new("Fire")
		fire.Color = hex("#9A35FF")
		fire.SecondaryColor = hex("#FFC0FF")
		fire.Size = 6
		fire.Heat = 9
		fire.Parent = glow
		k.light(glow, ion(0.75), 26, 1.3)
	end

	-- Leuchtende Adern in den Glaswand-Pfeilern (Seite zum Platz)
	for _, side in { -1, 1 } do
		local pts = { { 0.9, 4 }, { -0.8, 14 }, { 0.7, 24 }, { -0.5, 33 }, { 0.6, 43 } }
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local x = side * 62.6
			k.beam(ctx, "PillarVein", V3(x + a[1] * side, a[2], 55.4), V3(x + b[1] * side, b[2] + 0.2, 55.4), 0.75 - i * 0.1, ion(0.6 - i * 0.07), NEON)
		end
	end

	-- Komet am Himmel (Nordwest, hoch über dem Bergmassiv): der nächste Brocken ist schon unterwegs
	local head = V3(-120, 92, -96)
	local view = V3(0.72, -0.3, 0.63).Unit
	local far = V3(44, 184, -196) -- quer zum Blick, sonst verschwindet der Schweif hinter dem Kopf
	meteorite(k, ctx, rng, CF(head) * ANG(0.5, 0.2, 0.9), 13, {
		level = 1, plates = 12, gap = 0.7, lift = 0.8, thick = 1.6, core = 0.84, color = IRON, nickel = 4, facets = true,
		scale = V3(1.1, 0.95, 1),
	}, -1e6)
	tail(k, ctx, head - view * 3, far, 22, view, 0.34, 0.16, 0.5, 0.94, 5)
	tail(k, ctx, head - view * 1.6, head:Lerp(far, 0.72), 12, view, 0.5, 0.34, 0.45, 0.9, 4)
	for i = 1, 8 do
		local t = 0.12 + i * 0.07
		crumb(k, ctx, rng, head:Lerp(far, t) + V3(k.range(rng, -9, 9), k.range(rng, -9, 9), 4), k.range(rng, 1.5, 3.6))
	end

	-- Sternenstaub in der Luft
	local air = k.part(ctx, "StardustField", CF(0, 1, -8), V3(150, 1, 90), DARK, { transparency = 1 })
	stardust(air, 8, 0.6, "#FFD9A0", "#A040FF")
end

---------------------------------------------------------------------------
-- Arena
---------------------------------------------------------------------------

--- Riesen-Skelett. cf: Boden unter der Hüfte, Kopf nach lokal -X. (Namen und Lage fest, siehe Kopf.)
local function skeleton(k: any, ctx: any, cf: CFrame)
	local c2 = k.tone(BONE, -0.12)
	local o = { material = "SmoothPlastic" }
	local function bone(name: string, a: Vector3, b: Vector3, w: number, col: Color3)
		k.beam(ctx, name, cf * a, cf * b, w, col, o)
	end
	-- Wirbelsäule: Schwanz, Rücken, Hals
	local spine = { V3(34, 0.6, 5), V3(25, 2.2, 2), V3(16, 5.5, 0), V3(7, 9.5, 0), V3(-3, 12, 0), V3(-13, 12, 0), V3(-21, 9, -1), V3(-27, 5, -2) }
	for i = 1, #spine - 1 do
		local w = ({ 1.2, 1.7, 2.3, 2.6, 2.6, 2.3, 2 })[i]
		bone("SkeletonSpine", spine[i], spine[i + 1], w, if i % 2 == 0 then BONE else c2)
	end
	-- Rippen: je Seite zwei Glieder, Spitzen im Boden
	for i = 0, 5 do
		local x = 5 - i * 4
		local top = 9.6 + math.min(i, 3) * 0.8
		local out = 7.6 - math.abs(i - 2.5) * 0.9
		for _, s in { -1, 1 } do
			local elbow = V3(x - 0.6, top * 0.62, s * out)
			bone("SkeletonRib", V3(x, top, s * 0.6), elbow, 1.05, BONE)
			bone("SkeletonRib", elbow + V3(0, 0.4, 0), V3(x - 1.4, -0.5, s * out * 0.72), 0.85, c2)
		end
	end
	-- Schädel: Hirn-Kasten, Schnauze, Unterkiefer, Augenhöhlen, Zähne
	local skull = cf * CF(-33, 4.6, -2.6) * ANG(0, 0.12, 0.16)
	k.part(ctx, "SkeletonSkull", skull * CF(1.5, 1.4, 0), V3(7, 6.4, 6.4), BONE, o)
	k.part(ctx, "SkeletonSkull", skull * CF(-5.2, 0.6, 0), V3(7.4, 4, 4.8), k.tone(BONE, 0.06), o)
	k.part(ctx, "SkeletonJaw", skull * CF(-3, -3.4, 0) * ANG(0, 0, 0.16), V3(11, 1.4, 4.4), c2, o)
	for _, s in { -1, 1 } do
		k.part(ctx, "SkeletonEye", skull * CF(0.2, 2, s * 3.05), V3(2.4, 2.2, 0.5), CHAR, o)
		for j = 0, 2 do
			k.part(ctx, "SkeletonTooth", skull * CF(-8 + j * 2.1, -1.9, s * 2), V3(0.8, 1.8, 0.6), hex("#F4E9D2"), o)
		end
	end
end

-- Einschlag-Punkt (Mitte der Druckwellen-Ringe)
local MX, MZ = 0, 339

--[[
	Riss-Stern in einer Mauer: cf = Mitte auf der Wand (lokal -Z zeigt in die Arena), Risse von Radius r0 bis l0..l1,
	Winkel a0..a1 in Grad, sx/sy Streckung, w = Breite innen. Dunkles Bett, darauf die leuchtende Fuge.
]]
local function wallStar(k: any, ctx: any, rng: any, cf: CFrame, r0: number, l0: number, l1: number, count: number, a0: number, a1: number, sx: number, sy: number, w0: number)
	for i = 0, count - 1 do
		local a = math.rad(a0 + i * (a1 - a0) / (count - 1) + k.range(rng, -4, 4))
		local L = if i % 2 == 0 then k.range(rng, l0 + (l1 - l0) * 0.6, l1) else k.range(rng, l0 * 0.85, l0 + (l1 - l0) * 0.2)
		local function at(r: number, ang: number): Vector3
			return cf * V3(math.cos(ang) * r * sx, math.sin(ang) * r * sy, 0)
		end
		local r, p = r0, at(r0, a)
		local segs = 5
		for j = 1, segs do
			r += (L - r0) / segs
			local q = at(r, a + k.range(rng, -0.1, 0.1))
			if q.Y < -33.5 or math.abs(q.X) > 199.8 or (q.Z > 360 and math.abs(q.X) > 144) then
				break
			end
			local w = w0 * (1 - 0.85 * (j - 1) / segs)
			local seg = CFrame.lookAt((p + q) / 2, q, cf.LookVector)
			local len = (q - p).Magnitude
			k.part(ctx, "WallCrackBed", seg * CF(0, -0.15, 0), V3(w * 1.9 + 0.6, 0.4, len + w * 0.8), hex("#1C1628"), SLICK)
			k.part(ctx, "WallCrack", seg, V3(w, 0.4, len + w * 0.4), ion(0.5 - j * 0.06), NEON):SetAttribute("LavaGlow", true)
			p = q
		end
	end
end

--- Wahrzeichen: Meteorit, Krone, Schweif, Trümmer.
local function impact(k: any, ctx: any, rng: any, y: number)
	k.disc(ctx, "ImpactScorch", MX, MZ - 2, 62, y, y + 0.5, DARK, { material = "Slate" })
	k.disc(ctx, "ImpactScorch", MX - 33, MZ + 4, 46, y, y + 0.43, hex("#342C42"), { material = "Slate" })
	k.disc(ctx, "ImpactScorch", MX + 33, MZ + 4, 46, y, y + 0.37, hex("#342C42"), { material = "Slate" })
	k.disc(ctx, "ImpactPool", MX, MZ, 58, y, y + 1.1, ion(0.4), NEON):SetAttribute("LavaGlow", true)

	local opening = V3(0.1, 0.12, -1)
	local core = meteorite(k, ctx, rng, CF(MX, y + 31, MZ) * ANG(0.06, 0, -0.2), 31, {
		level = 2, plates = 34, gap = 1.15, lift = 1.3, thick = 3, core = 0.8, color = IRON, scale = V3(1.2, 1.06, 0.86), nickel = 4,
		collide = true, facets = true,
		dents = { { V3(-0.7, 0.6, -0.5), 0.42, 0.13 }, { V3(0.75, -0.1, -0.6), 0.36, 0.1 }, { V3(0.5, 0.85, -0.2), 0.34, 0.1 } },
		open = { dir = opening, angle = 1, lift = 5, hole = 0.52 },
	}, y)
	-- Kristalle im offenen Kern
	local heart = CF(MX, y + 31, MZ) * ANG(0.06, 0, -0.2)
	for i = 1, 15 do
		local a, e = i * 2.39996, 0.15 * math.sqrt(i - 1)
		local dir = V3(0.1 + math.cos(a) * e, 0.12 + math.sin(a) * e, -1).Unit
		local from = (heart * CF(V3(dir.X * 1.2, dir.Y * 1.06, dir.Z * 0.86) * 31 * 0.72)).Position
		local cf = CFrame.lookAt(from, from + heart:VectorToWorldSpace(dir), V3(0, 0, 1)) * ANG(-math.pi / 2, 0, 0) * ANG(0, k.range(rng, 0, 1.5), 0)
		local w = k.range(rng, 2.8, 4) * (1.25 - e * 0.6)
		k.crystal(ctx, cf, w, k.range(rng, 5, 8) * (1.3 - e), ion(math.clamp(0.96 - e * 0.8 + k.range(rng, -0.08, 0.08), 0.4, 1)), NEON, true)
	end
	if core then
		k.light(core, ion(0.7), 60, 2)
	end
	local front = k.part(ctx, "ImpactLight", CF(MX, y + 16, MZ - 42), V3(0.4, 0.4, 0.4), DARK, { transparency = 1 })
	k.light(front, ion(0.7), 56, 1.8)

	-- Einschlag-Krone: zwei Reihen Glas-Zacken, vorne niedrig (Blick vom Glas), seitlich hoch. Nördlichste Zacke bleibt hinter z 299.
	for row = 0, 1 do
		local count = if row == 0 then 19 else 15
		for i = 0, count - 1 do
			local a = math.rad(160 + (i + row * 0.5) * 220 / (count - 1)) -- West über Nord nach Ost
			local c, s = math.cos(a), math.sin(a)
			local side = math.abs(c)
			local rx, rz = 39 + row * 9, 27.5 + row * 4.5
			local z = math.min(MZ + s * rz, 362)
			local h = (if row == 0 then 7 else 4.5) + side ^ 2 * (if row == 0 then 21 else 12) + k.range(rng, -1.5, 2.5)
			local out = V3(c * 1.15, 0, s * 0.8).Unit
			local tilt = (0.36 + row * 0.22) * (0.35 + 0.65 * side) + 0.04
			splash(k, ctx, MX + c * rx, y, z, out, 6.6 - row * 1.4 + side * 1.8, h, tilt, k.tone(GLASS:Lerp(BASALT, 0.35), k.range(rng, -0.1, 0.1)), 0.42 - row * 0.1)
		end
	end

	-- Schweif: erstarrte Flugbahn nach rechts oben über die Südmauer
	local view = V3(0, 0, -1)
	local from, to = V3(MX + 6, y + 44, MZ + 14), V3(MX + 178, y + 196, 366)
	tail(k, ctx, from, to, 46, view, 0.3, 0.12, 0.45, 0.94, 6)
	tail(k, ctx, from - V3(0, 0, 1.2), from:Lerp(to, 0.76), 29, view, 0.46, 0.3, 0.35, 0.9, 5)
	tail(k, ctx, from - V3(0, 0, 2.4), from:Lerp(to, 0.5), 13, view, 0.75, 0.5, 0.2, 0.85, 4)

	-- Schwebende Trümmer
	for _, d in {
		{ -56, 33, 326, 6 }, { -74, 50, 342, 4.4 }, { -50, 68, 350, 3.4 }, { -92, 36, 334, 3.2 }, { -70, 78, 354, 2.4 },
		{ 58, 25, 322, 4.6 }, { 70, 46, 338, 6.4 }, { 62, 76, 352, 4.2 }, { 98, 64, 348, 3.4 }, { 112, 92, 356, 4.4 }, { 140, 128, 358, 3 },
		{ -26, 75, 322, 3.2 }, { 22, 72, 326, 2.6 },
	} do
		chunk(k, ctx, rng, V3(MX + d[1], y + d[2], d[3]), d[4])
	end
	for _ = 1, 34 do
		local a = k.range(rng, 0, TAU)
		local rr = k.range(rng, 52, 92)
		crumb(k, ctx, rng, V3(MX + math.cos(a) * rr, y + 46 + math.sin(a) * rr * 0.42 + k.range(rng, -4, 4), k.range(rng, 312, 358)), k.range(rng, 1.2, 3.4))
	end

	-- Riss-Stern in der Südmauer hinter dem Einschlag
	wallStar(k, ctx, rng, CF(MX, y + 30, 368.7), 30, 62, 100, 13, -8, 188, 1.2, 0.74, 2.6)
end

--- Boden: Druckwellen-Ringe um den Einschlag, Auswurf-Strahlen, Mittelscheibe.
local function ground(k: any, ctx: any, env: any)
	local rng, y = env.rng, env.floorY
	local Util = k.M.Util
	local poly = k.M.Map.getLayout().arena.polygon
	local function inside(x: number, z: number, margin: number): boolean
		for i, p in poly do
			local q = poly[i % #poly + 1]
			local dx, dz = q.x - p.x, q.z - p.z
			local len = math.sqrt(dx * dx + dz * dz)
			if ((x - p.x) * -dz + (z - p.z) * dx) / len < margin then
				return false
			end
		end
		return true
	end
	local cz = env.centerZ
	local function nearMid(x: number, z: number, r: number): boolean
		return math.sqrt(x * x + (z - cz) * (z - cz)) < r
	end

	-- helle Auswurf-Strahlen (wie um einen jungen Krater): schmal am Einschlag, breiter und blasser nach aussen
	for i, a0 in { 187, 203, 219, 236, 253, 270, 287, 304, 321, 337, 353 } do
		local a = math.rad(a0 + k.range(rng, -2.5, 2.5))
		local d = V3(math.cos(a), 0, math.sin(a))
		local s = V3(-d.Z, 0, d.X)
		local c = V3(MX, 0, MZ)
		local L = 60
		while L < 290 and inside(MX + d.X * (L + 6), MZ + d.Z * (L + 6), 14) do
			L += 6
		end
		if i % 2 == 0 then
			L = math.max(80, L * 0.72)
		end
		local w = if i % 2 == 0 then 4 else 6.5
		k.fill(ctx, "EjectaRay", { c + d * 46 + s * w, c + d * L, c + d * 46 - s * w }, y, y + 0.1, if i % 2 == 0 then hex("#857A98") else hex("#978CA8"), SLICK)
	end

	-- Druckwellen: Abstand wächst, Leuchten nimmt mit der Entfernung ab
	local waves = Instance.new("Folder")
	waves.Name = "Druckwelle"
	waves:SetAttribute("ZFixSkip", true)
	waves.Parent = ctx.parent
	local flat = table.clone(ctx)
	flat.parent = waves
	for i, r in { 66, 92, 124, 164, 212, 266 } do
		local t = (i - 1) / 5
		local segs = math.floor(r * math.pi / 11)
		local w = 4.6 - t * 1.6
		for j = 0, segs - 1 do
			local a0, a1 = math.pi + j / segs * math.pi, math.pi + (j + 1) / segs * math.pi
			local x0, z0, x1, z1 = MX + math.cos(a0) * r, MZ + math.sin(a0) * r, MX + math.cos(a1) * r, MZ + math.sin(a1) * r
			if inside(x0, z0, 11) and inside(x1, z1, 11) and not nearMid(x0, z0, 52) and not nearMid(x1, z1, 52) then
				Util.strip(flat, "ShockBed", x0, z0, x1, z1, 0, w, y, y + 0.2, k.tone(DARK, 0.04), 0.1, SLICK)
				local line = Util.strip(flat, "ShockLine", x0, z0, x1, z1, 0, w * 0.3, y, y + 0.25, ion(0.44 - t * 0.24), 0.05, NEON)
				if line and i <= 3 then
					line:SetAttribute("LavaGlow", true)
				end
			end
		end
	end

	-- Mitte: Glasscheibe mit goldenem Ring und Stern, Zacken-Kranz aussen
	k.disc(ctx, "CenterAsh", 0, cz, 77, y, y + 0.2, hex("#3C3350"), SLICK)
	k.disc(ctx, "CenterAsh", 0, cz, 66, y, y + 0.25, hex("#8A7F9C"), { material = "Basalt" })
	for i = 0, 47 do
		local a0, a1 = i / 48 * TAU, (i + 1) / 48 * TAU
		Util.strip(flat, "CenterLine", math.cos(a0) * 35.6, cz + math.sin(a0) * 35.6, math.cos(a1) * 35.6, cz + math.sin(a1) * 35.6, 0, 1, y, y + 0.28, ion(0.45), 0.05, NEON)
	end
	for i = 0, 7 do
		local a = i / 8 * TAU + math.pi / 8
		local d = V3(math.cos(a), 0, math.sin(a))
		local s = V3(-d.Z, 0, d.X)
		local c = V3(0, 0, cz)
		local L = if i % 2 == 0 then 27 else 19
		k.fill(ctx, "CenterStar", { c + d * 6 + s * 3.4, c + d * L, c + d * 6 - s * 3.4 }, y, y + 0.3, if i % 2 == 0 then hex("#4B3F63") else hex("#5E5078"), SLICK)
	end
	for i = 0, 11 do
		local a = (i + 0.5) / 12 * TAU
		local d = V3(math.cos(a), 0, math.sin(a))
		local s = V3(-d.Z, 0, d.X)
		local c = V3(0, 0, cz)
		k.fill(ctx, "CenterRay", { c + d * 41 + s * 3, c + d * 51, c + d * 41 - s * 3 }, y, y + 0.25, DARK, SLICK)
	end
end

--- Relief unter der Glaswand: der fallende Stern (Blickfang für die Kampf-Kamera, die nach Norden schaut).
local function relief(k: any, ctx: any, rng: any)
	local z = 61.6
	local function plate(name: string, x0: number, x1: number, y0: number, y1: number, d: number, c: Color3, o: any)
		k.rect(ctx, name, x0, x1, 59, z + d, y0, y1, c, o)
	end
	plate("ReliefPlate", -47, 47, -34, -6, 0, hex("#2B2439"), SLICK)
	plate("ReliefFrame", -48.6, 48.6, -6.6, -4.8, 0.8, GOLD, METAL)
	plate("ReliefFrame", -48.6, 48.6, -35.2, -33.4, 0.8, GOLD, METAL)
	plate("ReliefFrame", -48.8, -47, -35.2, -4.8, 0.7, GOLD, METAL)
	plate("ReliefFrame", 47, 48.8, -35.2, -4.8, 0.7, GOLD, METAL)
	-- Schweif aus Gold und Violett, dann der Kopf
	local head = V3(-22, -23, z)
	local dir = V3(60, 13.5, 0).Unit
	local up = V3(-dir.Y, dir.X, 0)
	for i, s in { { 0, 60, 6.4, 0.5 }, { 5, 47, 4.2, 0.4 }, { -5, 49, 4.2, 0.4 }, { 7.6, 30, 2.4, 0.3 }, { -7.6, 32, 2.4, 0.3 } } do
		local p = head + up * s[1] + V3(0, 0, 0.5)
		local tip = p + dir * s[2]
		tri3(k, ctx, "ReliefTail", p + up * s[3] / 2, p - up * s[3] / 2, tip, V3(0, 0, 1), 0.9, GOLD, METAL)
		tri3(k, ctx, "ReliefGlow", p + up * s[3] * 0.26 + V3(0, 0, 0.4), p - up * s[3] * 0.26 + V3(0, 0, 0.4), p + dir * s[2] * 0.82 + V3(0, 0, 0.4), V3(0, 0, 1), 0.9, ion(s[4]), NEON)
		if i == 1 then
			meteorite(k, ctx, rng, CF(head) * ANG(0.3, 0.4, 0.2), 9, { level = 1, plates = 11, gap = 0.5, lift = 0.4, thick = 1, core = 0.84, color = IRON, scale = V3(1, 1, 0.5), nickel = 3, facets = true }, -1e6)
		end
	end
	-- Sterne im Feld
	for _, q in { { -40, -11, 1.5 }, { -32, -9.5, 0.9 }, { 38, -29, 1.6 }, { 30, -31, 0.9 }, { 12, -29.5, 1.1 }, { -8, -9, 1.2 }, { -42, -30, 1 } } do
		k.part(ctx, "ReliefStar", CF(q[1], q[2], z + 0.1) * ANG(0, 0, math.pi / 4), V3(q[3], q[3], 0.5), hex("#FFD88A"), NEON)
	end
end

--- Schwebender Splitter über kleinem Krater.
local function hoverShard(k: any, ctx: any, rng: any, x: number, y: number, z: number, r: number, faceX: number)
	k.disc(ctx, "ShardScorch", x, z, r * 3.4, y, y + 0.42, hex("#342C42"), { material = "Slate" })
	k.disc(ctx, "ShardPool", x, z, r * 1.7, y, y + 0.9, ion(0.4), NEON):SetAttribute("LavaGlow", true)
	for i = 1, 10 do
		local a = i / 10 * TAU + k.range(rng, -0.15, 0.15)
		local d = V3(math.cos(a), 0, math.sin(a))
		splash(k, ctx, x + d.X * r * 1.15, y, z + d.Z * r * 1.15, d, r * 0.5, r * k.range(rng, 0.4, 0.9), 0.55, k.tone(GLASS:Lerp(BASALT, 0.35), k.range(rng, -0.1, 0.1)), 0.4)
	end
	local core = meteorite(k, ctx, rng, CF(x, y + r * 2.5, z) * ANG(0.3, 0.5, 0.35 * faceX), r, {
		level = 1, plates = 11, gap = r * 0.06, lift = r * 0.08, thick = r * 0.15, core = 0.82, color = IRON, scale = V3(0.9, 1.35, 0.9), nickel = 4, facets = true,
	}, y)
	if core then
		k.light(core, ion(0.7), 40, 1.3)
	end
	for i = 1, 9 do
		local a = i / 9 * TAU
		crumb(k, ctx, rng, V3(x + math.cos(a) * r * 1.6, y + r * 2.3 + math.sin(a * 2) * r * 0.5, z + math.sin(a) * r * 1.4), r * k.range(rng, 0.14, 0.3))
	end
end

function World.arena(k: any, ctx: any, env: any)
	local rng = env.rng
	local folder: Instance = env.folder
	local y = env.floorY
	local Util = k.M.Util

	-- Bestand: Dämmerung in Violett-Grau, Gold als Abendlicht, Lava wird zu Meteor-Energie
	restyle(folder, {
		Sand = { color = hex("#6B5D88") },
		FloorBlob = { color = hex("#60527C"), material = Enum.Material.Basalt },
		FloorEdge = { color = hex("#3B3349") },
		CraterScorch = { color = hex("#4B415C") },
		CraterPit = { color = GLASS },
		CraterCore = { color = ion(0.4) },
		Track = { color = hex("#61547D") },
		Crack = { color = hex("#352B45"), material = Enum.Material.Basalt },
		LavaFlow = { color = ion(0.24) },
		LavaPool = { color = ion(0.38) },
		LavaCrust = { color = hex("#2E263B") },
		LavaRim = { color = hex("#2E263B") },
		BasaltColumn = { color = hex("#3E354C") },
		Boulder = { color = hex("#41384F") },
		Rock = { color = hex("#453C54") },
		Tuft = { color = hex("#8A6A3A") },
		MidCircle = { color = GOLD, material = Enum.Material.Metal },
		MidPoint = { color = ion(0.55), material = Enum.Material.Neon },
		StartLine = { color = GOLD, material = Enum.Material.Metal },
		StartTick = { color = GOLD, material = Enum.Material.Metal },
		WallPanel = { color = hex("#50426C") },
		WallPillar = { color = hex("#3D3154") },
		WallPillarBase = { color = hex("#332B40") },
		WallPillarCap = { color = hex("#C08F62") },
		WallCap = { color = hex("#B98A62") },
		WallJoint = { color = hex("#292136") },
		WallPlinth = { color = hex("#3A3247") },
		WallPlinthStep = { color = hex("#5C4E76") },
		Banner = { color = hex("#54239E") },
		BannerMark = { color = hex("#FFD27A") },
		GateTympanum = { color = hex("#3E1C78") },
		GateArch = { color = hex("#B98A62") },
		GateJambCap = { color = hex("#B98A62") },
		GateJamb = { color = hex("#63586F") },
		BoardBack = { color = hex("#3E1C78") },
		BoardGable = { color = hex("#3E1C78") },
		BoardSide = { color = hex("#54239E") },
		BoardCrown = { color = hex("#54239E") },
		BoardFrame = { color = hex("#4A1F8C") },
		MastFrame = { color = hex("#54239E") },
		RowTrim = { color = hex("#54239E") },
		BoxFront = { color = hex("#54239E") },
		BoxRoof = { color = hex("#54239E") },
	})

	ground(k, ctx, env)
	impact(k, ctx, rng, y)
	relief(k, ctx, rng)

	-- Basalt-Orgelpfeifen in den vier Schrägen, oben von der Abendsonne vergoldet
	for _, g in {
		{ edge = 3, from = 6, to = 65, n = 11, h = 60 },
		{ edge = 5, from = 6, to = 65, n = 11, h = 60 },
		{ edge = 1, from = 84, to = 126, n = 8, h = 34 },
		{ edge = 7, from = 4, to = 46, n = 8, h = 34 },
	} do
		local e = k.M.Map.getLayout().arena.edges[g.edge]
		for i = 1, g.n do
			local t = (i - 0.5) / g.n
			local row = i % 2
			local f = Util.edgeCf(e, g.from + (g.to - g.from) * t, 0, -(5.5 + row * 5.5)).Position
			local h = g.h * (0.4 + 0.6 * math.sin(t * math.pi)) * (if row == 0 then 1 else 0.58) + k.range(rng, -3, 3)
			hexColumn(k, ctx, f.X, f.Z, y - 0.5, y + h, k.range(rng, 6.6, 7.8), k.range(rng, 0, 1), k.tone(hex("#75688A"), k.range(rng, -0.22, 0.1) + row * 0.06), ROCK, k.tone(SUNLIT, k.range(rng, -0.2, 0.1)))
		end
	end

	skeleton(k, ctx, CF(121, y + 0.3, 336) * ANG(0, math.rad(-14), 0))

	hoverShard(k, ctx, rng, -156, y, 282, 8, -1)
	hoverShard(k, ctx, rng, 160, y, 282, 8, 1)

	-- Kleinere Treffer in den Seitenmauern: Brocken steckt am Ende einer glühenden Schramme (gleiche Flugrichtung)
	for _, q in { { -1, 262, -14, 6, 38 }, { -1, 152, -8, 4.6, 28 }, { 1, 258, -8, 4.8, 28 }, { 1, 156, -15, 6, 36 } } do
		local x = q[1] * 199.2
		local from = V3(x, q[3], q[2])
		local dir = V3(0, 0.62, 0.78).Unit
		local up = V3(0, dir.Z, -dir.Y)
		local into = V3(-q[1], 0, 0)
		for _, l in { { 2.5, 1, 0, GLASS, SLICK }, { 1.5, 0.84, 0.25, ion(0.4), NEON } } do
			local half = up * q[4] * l[1] * 0.4
			tri3(k, ctx, "WallScar", from + half + into * l[3], from - half + into * l[3], from + dir * q[5] * l[2] + into * l[3], into, 0.6, l[4], l[5])
		end
		chunk(k, ctx, rng, from - into * 0.5, q[4])
	end

	-- Aschebäume ausserhalb des Kampffelds (Voxel-Vorlagen)
	tree(ctx, "Baum_Hoch_Vulkan", -160, y, 136, 0.85, 0.4)
	tree(ctx, "Baum_Hoch_Vulkan", 178, y, 162, 0.95, 2.1)
	tree(ctx, "Baum_Hoch_Vulkan", -110, y, 347, 0.9, 1.2)
	tree(ctx, "Baum_Hoch_Vulkan", -134, y, 338, 0.6, 2.7)

	-- Leuchtnaht am Mauerfuss (Tore ausgespart, Pfeiler verdecken sie stellenweise)
	for i, e in k.M.Map.getLayout().arena.edges do
		local spans = if i == 2 then { { 0, 62 }, { 96, e.length } }
			elseif i == 6 then { { 0, e.length - 96 }, { e.length - 62, e.length } }
			elseif i <= 7 then { { 0, e.length } }
			else {}
		for _, s in spans do
			Util.part(ctx, "WallEmber", Util.edgeCf(e, (s[1] + s[2]) / 2, y + 4.95, -0.45), V3(s[2] - s[1], 0.5, 0.9), ion(0.28), NEON)
		end
	end

	-- Staub und Sternenfunken
	local vent = k.part(ctx, "ImpactVent", CF(MX, y + 58, MZ), V3(34, 1, 16), DARK, { transparency = 1 })
	emitter(vent, SMOKE_TEX, 4, NumberRange.new(5, 8), {
		Name = "Staub",
		Color = ColorSequence.new(hex("#7A5AA0"), hex("#33293F")),
		Size = NumberSequence.new(7, 20),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.68), NumberSequenceKeypoint.new(1, 1) }),
		Speed = NumberRange.new(5, 8),
		SpreadAngle = Vector2.new(12, 12),
		RotSpeed = NumberRange.new(-15, 15),
		Rotation = NumberRange.new(0, 360),
	})
	stardust(k.part(ctx, "ImpactDust", CF(MX, y + 3, MZ - 8), V3(110, 1, 50), DARK, { transparency = 1 }), 8, 1.4, "#FFD0FF", "#8A2BFF")
	stardust(k.part(ctx, "StardustField", CF(0, y + 2, 205), V3(300, 1, 200), DARK, { transparency = 1 }), 8, 0.8, "#FFD9A0", "#A040FF")
end

-- Blender-Modelle (ServerStorage.MapModels.Hero), gesetzt von Upscale.Hero.
World.heroes = {
	lobby = {
		-- Wand-Fossil an der Felswand über der Tribüne
		{ model = "KreideFossil", cf = CFrame.new(93.5, 48, -154.5) * CFrame.Angles(0, math.rad(64.5), 0) * CFrame.new(-2.9, 0, -5), scale = 0.42, back = Color3.fromHex("4A4252"), replace = { "FossilBone", "FossilEye" }, radius = 40 },
	},
	arena = {
		{ model = "KreideSkelett", cf = CFrame.new(112, -39.9, 333) * CFrame.Angles(0, math.rad(60), 0), scale = 1, replace = { "Skeleton" }, radius = 70 },
	},
}

return World
