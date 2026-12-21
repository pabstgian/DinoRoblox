--!strict
--[[
	Upscale/Kristall – Ausbau dieser Welt (Vertrag: siehe Upscale). Thema: violetter Fels, türkise und rosa Kristalle.

	Lobby: Platz mit geschliffenen Platten und Stern um das Portal, Kristallbögen, Geoden-Laternen, Leuchtblumen,
	       Geode hinter dem obersten Ei, Mauer-Kappen, Tribüne in Farbstufen.
	Arena: zwei Pole (Westen Violett, Osten Cyan), Adern vom Drachen-Ei durch den Spiegelboden die Mauer hinauf,
	       Höhlenbögen, Sechskant-Kristalle, Kristall-Sonne unter der Glaswand, Effekte am Ei ("UpFx...").

	Bestehende Teile werden nur umgefärbt (absolute Werte). Neon nur gezielt: Kerne, Runen, wenige Splitter.
]]
local World = {}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad
local TAU = math.pi * 2
local F = -40

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

local C = {
	night = hex("#2A1B5C"),
	deep = hex("#43338A"),
	stone = hex("#5B4A9E"),
	mid = hex("#7C68C4"),
	lav = hex("#A995E6"),
	pearl = hex("#DCD0FF"),
	rock = hex("#3D2F66"),
	rock2 = hex("#54437F"),
	magenta = hex("#C044B8"),
	-- Neon wirkt im Spiel etwa doppelt so hell, darum dunkle Grundtöne
	glowTurq = hex("#1C8E92"),
	glowVio = hex("#6C26AC"),
	glowPink = hex("#8C2478"),
}

-- Facetten-Töne je Kristallfarbe: dunkel bis hell
local TURQ = { hex("#1CA9BC"), hex("#3DDCE2"), hex("#7CF4F0"), hex("#D2FFFA") }
local VIO = { hex("#7A44D6"), hex("#A273F7"), hex("#C29CFF"), hex("#EBDCFF") }
local PINK = { hex("#C9429F"), hex("#F272CA"), hex("#FF9FE0"), hex("#FFDCF5") }
local FAMILIES = { TURQ, VIO, PINK }

local POLISH = { material = "Marble" }

---------------------------------------------------------------------------
-- Formen
---------------------------------------------------------------------------

--- Flaches Prisma über einem rechtwinkligen Dreieck (rechter Winkel bei r).
local function rightTri(k: any, ctx: any, name: string, r: Vector3, a: Vector3, b: Vector3, y0: number, y1: number, color: Color3, opts: any?)
	local ra, rb = V3(a.X - r.X, 0, a.Z - r.Z), V3(b.X - r.X, 0, b.Z - r.Z)
	local yv, zv = ra.Unit, -rb.Unit
	local center = V3(r.X, (y0 + y1) / 2, r.Z) + ra / 2 + rb / 2
	k.part(ctx, name, CFrame.fromMatrix(center, yv:Cross(zv), yv), V3(y1 - y0, ra.Magnitude, rb.Magnitude), color, k.with(opts, "shape", "Wedge"))
end

--- Geschliffene Platte: quadratischer Rand und vier Facetten in eigenen Tönen. R = halbe Diagonale, y0 = Boden.
local function cutPlate(k: any, ctx: any, x: number, z: number, R: number, ang: number, rimTop: number, top: number, y0: number, rim: Color3, tones: { Color3 })
	local side = R * math.sqrt(2)
	k.part(ctx, "CutPlateRim", CF(x, y0 + rimTop / 2, z) * ANG(0, -ang + rad(45), 0), V3(side, rimTop, side), rim, POLISH)
	local r = R - 1.1
	local c = V3(x, 0, z)
	for i = 0, 3 do
		local a, b = ang + i * math.pi / 2, ang + (i + 1) * math.pi / 2
		rightTri(k, ctx, "CutPlate", c, c + V3(math.cos(a), 0, math.sin(a)) * r, c + V3(math.cos(b), 0, math.sin(b)) * r, y0, y0 + top, tones[i + 1], POLISH)
	end
end

--- Kristall aus zwei Teilen plus heller Spitze; wächst entlang lokal +Y.
local function shard(k: any, ctx: any, cf: CFrame, w: number, h: number, fam: { Color3 }, parts: number, opts: any?)
	if parts >= 3 then
		k.part(ctx, "GeodeCrystal", cf * CF(0, h * 0.25, 0), V3(w * 1.02, h * 0.5, w * 1.02), fam[1], opts)
		k.part(ctx, "GeodeCrystal", cf * CF(0, h * 0.7, 0), V3(w, h * 0.4, w), fam[2], opts)
	else
		k.part(ctx, "GeodeCrystal", cf * CF(0, h * 0.45, 0), V3(w, h * 0.9, w), fam[2], opts)
	end
	k.part(ctx, "GeodeCrystalTip", cf * CF(0, h * 0.9 + w * 0.65, 0), V3(w, w * 1.3, w), fam[4], k.with(opts, "shape", "CornerWedge"))
end

--- Rahmen mit lokal +Y entlang dir.
local function along(pos: Vector3, dir: Vector3, roll: number): CFrame
	local d = dir.Unit
	local side = if math.abs(d.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
	return CFrame.fromMatrix(pos, side:Cross(d).Unit, d) * ANG(0, roll, 0)
end

--[[
	Geode in einer Wand. cf: Mitte auf der Wandfläche, lokal -Z zeigt in den Raum. Rand aus Fels, darin helle Lage,
	dunkles Inneres und Kristalle, die vom Rand zur Mitte wachsen.
]]
local function geode(k: any, ctx: any, cf: CFrame, r: number, rocks: number, crystals: number, detail: number, rng: any, heart: Color3?, rays: number?, pal: any?)
	local own = pal and { pal.gem[2], pal.gem[3], pal.gem[4], pal.gem[5] }
	local fams = if own then { own, own, own } else FAMILIES
	for i = 1, rocks do
		local a = i / rocks * TAU + k.range(rng, -0.08, 0.08)
		local len = TAU * r / rocks * 1.14
		local d = r * k.range(rng, 0.24, 0.34)
		k.part(ctx, "GeodeRock", cf * CF(math.cos(a) * r, math.sin(a) * r, -d * 0.3) * ANG(0, 0, a) * ANG(k.range(rng, -0.2, 0.2), k.range(rng, -0.25, 0.25), k.range(rng, -0.12, 0.12)),
			V3(r * k.range(rng, 0.28, 0.36) * (if rays then 0.6 else 1), len, d), if i % 2 == 0 then C.rock2 else C.stone, { material = "Slate" })
	end
	local flat = ANG(0, math.pi / 2, 0)
	k.part(ctx, "GeodeBand", cf * CF(0, 0, -0.3) * flat, V3(1.2, r * 1.94, r * 1.94), C.pearl, { shape = "Cylinder", material = "Marble" })
	k.part(ctx, "GeodeBand", cf * CF(0, 0, -0.45) * flat, V3(1.2, r * 1.74, r * 1.74), if pal then pal.gem[2] else C.magenta, { shape = "Cylinder", material = "Marble" })
	k.part(ctx, "GeodeHeart", cf * CF(0, 0, -0.6) * flat, V3(1.2, r * 1.6, r * 1.6), heart or (pal and pal.gem[1]) or hex("#4A2A90"), { shape = "Cylinder" })
	k.part(ctx, "GeodeGlow", cf * CF(0, 0, -0.75) * flat, V3(1.2, r * (if rays then 1.46 else 0.8), r * (if rays then 1.46 else 0.8)), if pal then pal.kern else C.glowVio, { shape = "Cylinder", material = "Neon" })
	for i = 1, crystals do
		local a = i / crystals * TAU + k.range(rng, -0.12, 0.12)
		local radial = cf:VectorToWorldSpace(V3(math.cos(a), math.sin(a), 0))
		local out = cf:VectorToWorldSpace(V3(0, 0, -1))
		local p = (cf * CF(math.cos(a) * r * 0.86, math.sin(a) * r * 0.86, -0.4)).Position
		local long = i % 2 == 0
		shard(k, ctx, along(p, -radial * k.range(rng, 0.7, 1) + out * k.range(rng, 0.55, 0.95), k.range(rng, 0, 1.5)),
			r * (if long then 0.19 else 0.15), r * (if long then k.range(rng, 0.78, 0.94) else k.range(rng, 0.4, 0.52)), fams[(i * 2 + 1) % 3 + 1], detail)
	end
	-- Strahlenkranz aus Kristallen, die flach an der Wand nach aussen wachsen (unten frei)
	for i = 1, rays or 0 do
		local a = rad(-28) + (i - 1) / ((rays or 2) - 1) * rad(236)
		local dir = V3(math.cos(a), math.sin(a), -0.22)
		local long = i % 2 == 1
		local s = 1 - 0.5 * math.max(0, math.sin(a)) ^ 3 -- oben kürzer, die Anzeigetafel bleibt frei
		shard(k, ctx, along((cf * CF(math.cos(a) * r * 1.02, math.sin(a) * r * 1.02, -1)).Position, cf:VectorToWorldSpace(dir), rad(45)),
			r * (if long then 0.15 else 0.11) * s, r * (if long then 0.42 else 0.26) * s, FAMILIES[(i - 1) % 3 + 1], 3)
	end
end

--- Grosser, stehender Kristall im Arena-Boden (bekommt Glas, Kern und Kanten).
local function isBig(p: BasePart): boolean
	return p.CFrame.UpVector.Y > 0.99 and p.Size.Y > 28
end

--- Bestehende Kristalle umfärben: Körper im Mittelton, Spitzen je Himmelsrichtung anders (Schliff). Eine Spitze
--- übernimmt die Farbfamilie des Körpers, auf dem sie sitzt (nächste Körper-Oberkante).
local function facetCrystals(root: Instance, glassTips: boolean?)
	local bodies, tips = {}, {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Name == "Crystal" then
				local pick = math.floor(math.abs(d.Position.X * 3.1 + d.Position.Z * 1.7)) % 5
				local fam = if d.Color.G > d.Color.R then TURQ elseif pick < 2 then PINK else VIO
				table.insert(bodies, { top = (d.CFrame * CF(0, d.Size.Y / 2, 0)).Position, fam = fam, big = glassTips == true and isBig(d) })
				d.Material = Enum.Material.SmoothPlastic
				d.Color = fam[2]
				d.Transparency = 0
				d.Reflectance = 0.06
			elseif d.Name == "CrystalTip" then
				table.insert(tips, d)
			end
		end
	end
	for _, d in tips do
		local best, dist = nil :: any, math.huge
		for _, b in bodies do
			local m = (b.top - d.Position).Magnitude
			if m < dist then
				best, dist = b, m
			end
		end
		if best then
			local r = d.CFrame.RightVector
			local shade = ({ 3, 4, 2, 3 })[math.floor((math.atan2(r.Z, r.X) + math.pi) / (math.pi / 2) + 0.5) % 4 + 1]
			d.Material = if best.big then Enum.Material.Glass else Enum.Material.SmoothPlastic
			d.Color = best.fam[shade]
			d.Transparency = if best.big then 0.12 else 0
			d.Reflectance = 0.06
		end
	end
end

local function recolor(root: Instance?, map: { [string]: any })
	if root == nil then
		return
	end
	for _, d in root:GetDescendants() do
		local spec = d:IsA("BasePart") and map[d.Name]
		if spec then
			local p = d :: BasePart
			if spec[1] then
				p.Color = spec[1]
			end
			if spec[2] then
				p.Material = spec[2]
			end
		end
	end
end

--- Funkeln in einem Raum (unsichtbarer Anker).
local function sparkle(k: any, ctx: any, pos: Vector3, size: Vector3, c1: Color3, c2: Color3, rate: number)
	local m = k.M.Blocks.marker(ctx, "SparkleAnchor", CF(pos))
	m.Size = size
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "CrystalSparkle"
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(c1, c2)
	pe.LightEmission = 0.8
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 1.3), NumberSequenceKeypoint.new(1, 0) })
	pe.Transparency = NumberSequence.new(0.15)
	pe.Lifetime = NumberRange.new(2.5, 4)
	pe.Speed = NumberRange.new(0.6, 1.8)
	pe.SpreadAngle = Vector2.new(40, 40)
	pe.Rate = rate
	pe.Parent = m
end

---------------------------------------------------------------------------
-- Lobby
---------------------------------------------------------------------------

--- Kristallbogen: zwei Fels-Füsse, Bogen aus Kristall-Gliedern (unten dunkel, oben hell), schwebender Schlussstein.
local function arch(k: any, ctx: any, cf: CFrame, half: number, height: number, fam: { Color3 }, rng: any)
	local n = 10
	local pts = {}
	for i = 0, n do
		local a = math.pi * i / n
		local x = -math.cos(a)
		pts[i] = cf * V3(half * math.sign(x) * math.abs(x) ^ 0.75, height * math.sin(a) ^ 0.8, 0)
	end
	for i = 0, n - 1 do
		local t = 1 - math.abs(i - (n - 1) / 2) / ((n - 1) / 2)
		local w = 3.4 - 1.5 * t
		local tone = if t < 0.25 then fam[1] elseif t < 0.6 then fam[2] elseif t < 0.85 then fam[3] else fam[4]
		local d = (pts[i + 1] - pts[i]).Unit
		k.beam(ctx, "ArchCrystal", pts[i] - d * w * 0.22, pts[i + 1] + d * w * 0.22, w, tone, { reflectance = 0.06 }, cf.LookVector)
	end
	for _, sx in { -1, 1 } do
		k.part(ctx, "ArchFoot", cf * CF(sx * half, 1.1, 0) * ANG(0, rad(8 * sx), 0), V3(5.6, 2.8, 5.6), C.rock2, { material = "Slate", collide = true })
		k.part(ctx, "ArchFootTrim", cf * CF(sx * half, 2.65, 0) * ANG(0, rad(8 * sx), 0), V3(4.9, 0.5, 4.9), C.pearl)
		for j = 1, 2 do
			local side = if j == 1 then 1 else -1
			shard(k, ctx, cf * CF(sx * (half + 1.6), 1.6, side * 1.7) * ANG(rad(side * 24), 0, rad(-sx * 22)), 1.3, k.range(rng, 3.4, 5), if j == 1 then PINK else fam, 2)
		end
	end
	local gem = cf * CF(0, height - 5.2, 0)
	k.pyramid(ctx, "ArchGem", gem, 2.2, 2.6, fam[4])
	k.pyramid(ctx, "ArchGem", gem * ANG(math.pi, 0, 0), 2.2, 3.4, fam[2])
end

--- Geoden-Laterne: Sockel, aufgebrochene Geode, leuchtende Kristalle. cf: Boden, lokal -Z = Vorderseite.
local function lantern(k: any, ctx: any, cf: CFrame, fam: { Color3 }, glow: Color3, rng: any): BasePart
	k.part(ctx, "LanternFoot", cf * CF(0, 0.5, 0), V3(4.6, 1, 4.6), C.rock, { material = "Slate", collide = true })
	k.part(ctx, "LanternStem", cf * CF(0, 2.3, 0) * ANG(0, rad(45), 0), V3(2.2, 2.8, 2.2), C.stone, { material = "Slate" })
	k.part(ctx, "LanternTrim", cf * CF(0, 3.9, 0), V3(3.4, 0.5, 3.4), C.pearl)
	local open = cf * CF(0, 6.7, 0) * ANG(rad(24), 0, 0)
	k.part(ctx, "LanternShell", open * CF(0, 0, 1.9), V3(6.2, 6.2, 6.2), C.rock2, { shape = "Ball", material = "Slate" })
	k.part(ctx, "LanternBand", open * CF(0, 0, -0.9) * ANG(0, math.pi / 2, 0), V3(1.2, 5.9, 5.9), C.pearl, { shape = "Cylinder", material = "Marble" })
	local core = k.part(ctx, "LanternGlow", open * CF(0, 0, -1.05) * ANG(0, math.pi / 2, 0), V3(1.2, 4.8, 4.8), glow, { shape = "Cylinder", material = "Neon" })
	for i = 1, 4 do
		local a = i / 4 * TAU + 0.5
		local w = k.range(rng, 0.8, 1.2)
		k.part(ctx, "LanternCrystal", open * CF(math.cos(a) * 1.25, math.sin(a) * 1.25, -2.6) * ANG(0, 0, a) * ANG(0, rad(-16), 0) * ANG(rad(-90), 0, 0), V3(w * 1.7, k.range(rng, 3, 4.2), w * 1.7), fam[if i % 2 == 0 then 4 else 3], { shape = "CornerWedge" })
	end
	return core
end

--- Leuchtblume: gebogener Stiel, zwei Blätter, fünf Kristall-Blütenblätter, heller Kern.
local function flower(k: any, ctx: any, x: number, z: number, h: number, fam: { Color3 }, glow: Color3, rng: any)
	local a = k.range(rng, 0, TAU)
	local base = V3(x, -0.6, z)
	local knee = base + V3(math.cos(a) * h * 0.06, h * 0.55, math.sin(a) * h * 0.06)
	local top = base + V3(math.cos(a) * h * 0.2, h, math.sin(a) * h * 0.2)
	k.beam(ctx, "FlowerStem", base, knee, h * 0.075, hex("#1F7A78"))
	k.beam(ctx, "FlowerStem", knee - V3(0, 0.1, 0), top, h * 0.06, hex("#2A9A90"))
	for s = -1, 1, 2 do
		k.part(ctx, "FlowerLeaf", CF(base + V3(0, h * 0.16, 0)) * ANG(0, a + s * 1.3, 0) * ANG(rad(-38), 0, 0) * CF(0, 0, -h * 0.2), V3(h * 0.14, h * 0.05, h * 0.42), hex("#2BAE9A"), { shape = "Wedge" })
	end
	local head = CF(top) * ANG(0, a, 0) * ANG(rad(-14), 0, 0)
	for i = 1, 5 do
		k.part(ctx, "FlowerPetal", head * ANG(0, i / 5 * TAU, 0) * ANG(rad(32), 0, 0) * CF(0, h * 0.02, -h * 0.17), V3(h * 0.17, h * 0.07, h * 0.32), fam[if i % 2 == 0 then 2 else 3])
	end
	k.part(ctx, "FlowerCore", head * CF(0, h * 0.06, 0), V3(1, 1, 1) * h * 0.16, glow, { shape = "Ball", material = "Neon" })
end

function World.lobby(k: any, ctx: any, env: any)
	local folder, rng = env.folder, env.rng
	local tiers = { hex("#5242A0"), hex("#5F4DAE"), hex("#6C59BC"), hex("#7966CA") }

	-- Bestand umfärben
	recolor(folder:FindFirstChild("Plaza"), {
		Plaza = { hex("#6A58AE") }, Forecourt = { hex("#6A58AE") }, ParkNook = { hex("#6A58AE") }, FuserNook = { hex("#6A58AE"), Enum.Material.Slate },
		PlazaLine = { hex("#43338A"), Enum.Material.SmoothPlastic },
		PortalField = { C.deep, Enum.Material.Marble }, PortalFieldDiamond = { C.stone, Enum.Material.Marble }, PortalFieldDisc = { C.night, Enum.Material.Marble },
		PlazaWall = { C.stone },
	})
	recolor(folder:FindFirstChild("Tribune"), { TribuneBackWall = { hex("#5848A6") }, TribuneBackCap = { C.lav }, TribuneSide = { C.rock2 }, TribuneStep = { C.lav } })
	recolor(folder:FindFirstChild("Glass"), { GlassPost = { C.mid }, GlassRail = { C.lav }, GlassSill = { C.deep } })
	local tribune = folder:FindFirstChild("Tribune")
	local layout = env.layout.tribune
	if tribune then
		for _, d in tribune:GetDescendants() do
			if d:IsA("BasePart") and (d.Name == "TribuneTier" or d.Name == "TribuneTrim") then
				local y = ctx.origin:PointToObjectSpace(d.Position).Y + d.Size.Y / 2
				local best = 1
				for i, t in layout.tiers do
					if math.abs(t.top - y) < math.abs(layout.tiers[best].top - y) then
						best = i
					end
				end
				if d.Name == "TribuneTier" then
					d.Color = tiers[best]
				else
					-- Leuchtkante nur auf jeder zweiten Stufe, sonst heller Stein
					d.Material = if best % 2 == 1 then Enum.Material.Neon else Enum.Material.SmoothPlastic
					d.Color = if best % 2 == 1 then C.glowTurq else C.pearl
				end
			end
		end
	end
	for _, name in { "Island", "Deco" } do
		local f = folder:FindFirstChild(name)
		if f then
			facetCrystals(f)
		end
	end

	-- Stern um das Portal
	for i = 0, 7 do
		local a = i * math.pi / 4
		local dir, side = V3(math.cos(a), 0, math.sin(a)), V3(-math.sin(a), 0, math.cos(a))
		local tip = if i % 2 == 0 then 26.4 else 24
		local hw = if i % 2 == 0 then 4.6 else 3.6
		local base = dir * 17.2
		rightTri(k, ctx, "PortalStar", base, dir * tip, base + side * hw, 0.05, 0.25, if i % 2 == 0 then TURQ[4] else PINK[3], POLISH)
		rightTri(k, ctx, "PortalStar", base, dir * tip, base - side * hw, 0.05, 0.25, if i % 2 == 0 then TURQ[2] else PINK[1], POLISH)
	end
	for _, s in { -1, 1 } do
		k.rect(ctx, "PortalFrame", -28.4, 28.4, s * 27.9 - 0.5, s * 27.9 + 0.5, 0, 0.22, C.pearl, POLISH)
		k.rect(ctx, "PortalFrame", s * 27.9 - 0.5, s * 27.9 + 0.5, -27.4, 27.4, 0, 0.22, C.pearl, POLISH)
		for _, t in { -1, 1 } do
			cutPlate(k, ctx, s * 21.4, t * 21.4, 4.6, 0, 0.2, 0.26, 0, C.pearl, { VIO[3], VIO[1], VIO[2], VIO[4] })
		end
	end
	-- polierte Platten mit hellem Rand
	local tiles = {}
	for _, z in { -28.5, -9.5, 9.5 } do
		for _, x in { -66.5, -47.5, 47.5 } do
			table.insert(tiles, { x, z })
		end
	end
	for _, x in { -66.5, -47.5, -28.5, 28.5, 47.5, 66.5 } do
		table.insert(tiles, { x, -47.5 })
	end
	for i, t in tiles do
		local w = if t[2] < -40 then 15.5 else 16.6
		k.part(ctx, "PlazaTileRim", CF(t[1], 0.05, t[2]), V3(w, 0.1, w), C.lav, POLISH)
		k.part(ctx, "PlazaTile", CF(t[1], 0.08, t[2]), V3(w - 1.4, 0.15, w - 1.4), if i % 2 == 0 then hex("#7361BC") else hex("#8270CC"), POLISH)
	end
	for _, z in { -38, -19, 0, 19 } do
		for _, x in { -57, -38, 38, 57 } do
			k.part(ctx, "PlazaInlay", CF(x, 0.06, z) * ANG(0, rad(45), 0), V3(2.6, 0.12, 2.6), if (x + z) % 2 == 0 then TURQ[3] else PINK[3], POLISH)
		end
	end
	-- Mauer-Kappen
	local wh = k.M.Map.lobby.wall.height
	for _, w in { { 69, 90, -60, -57 }, { -90, -69, -60, -57 }, { 87, 90, -57, -33 }, { -90, -87, -57, -19 }, { -90, -87, 16, 30 }, { 90, 116, -33, -30 }, { 113, 116, -30, 30 }, { 90, 116, 30, 33 }, { -118, -90, -19, -16 }, { -118, -115, -16, 13 }, { -118, -90, 13, 16 } } do
		k.rect(ctx, "PlazaWallCap", w[1] - 0.4, w[2] + 0.4, w[3] - 0.4, w[4] + 0.4, wh, wh + 0.55, C.lav, POLISH)
	end
	task.wait()

	-- Kristallbögen: Durchgang zum Park-Portal und zwei vor der Tribüne
	arch(k, ctx, CF(-88.5, 0, -1) * ANG(0, rad(90), 0), 11.5, 19, TURQ, rng)
	arch(k, ctx, CF(-44, 0, -59) * ANG(0, rad(-8), 0), 11, 21, VIO, rng)
	arch(k, ctx, CF(44, 0, -59) * ANG(0, rad(8), 0), 11, 21, VIO, rng)

	-- Geoden-Laternen (Vorderseite zum Platz)
	for i, s in { { -61, -54, 0 }, { 61, -54, 0 }, { -82, -52, 1 }, { 82, -52, 1 }, { -83, -24, 2 }, { -83.5, 21.5, 2 } } do
		local pos = V3(s[1], 0, s[2])
		local core = lantern(k, ctx, CFrame.lookAt(pos, V3(0, 0, if s[3] == 0 then 40 else -10)), if s[3] == 1 then PINK else TURQ, if s[3] == 1 then C.glowPink else C.glowTurq, rng)
		if i <= 2 then
			k.light(core, TURQ[3], 20, 1)
		end
	end

	-- Geode hinter dem obersten Ei, Pfeiler auf der Rückwand
	geode(k, ctx, CF(0, 48.5, -180.5) * ANG(0, math.pi, 0), 12, 12, 10, 2, rng)
	if tribune then
		for _, d in tribune:GetDescendants() do
			if d.Name == "TribuneBackWall" then
				local lcf = ctx.origin:ToObjectSpace((d :: BasePart).CFrame)
				if math.abs(lcf.X) > 20 then
					k.part(ctx, "BackWallBand", lcf * CF(0, 25.4, 3.1), V3(19, 1.2, 0.7), C.lav, POLISH)
					-- Pfeiler nur dort, wo keine Fahne hängt (Fahnen bei x 47, 77, 106)
					local x = math.abs(lcf.X)
					if x < 40 or (x > 60 and x < 90) or x > 110 then
						local shift = if x > 75 and x < 90 then math.sign(lcf.X) * 8.4 else 0
						k.part(ctx, "BackWallPilaster", lcf * CF(shift, 17.5, 3.3), V3(2, 27, 1), C.mid, { material = "Slate" })
					end
				end
			end
		end
	end

	-- Leuchtblumen auf der Wiese
	for i, s in { { -97, -27, 9 }, { -105, -24, 7 }, { -98, -56, 10 }, { -106, -62, 7.5 }, { 97, -38, 9 }, { 101, -62, 10 }, { 110, -50, 7.5 }, { -84, 46, 7 }, { 95, 40, 8 } } do
		flower(k, ctx, s[1], s[2], s[3], FAMILIES[i % 3 + 1], if i % 3 == 0 then C.glowTurq else C.glowPink, rng)
	end
	sparkle(k, ctx, V3(0, 20, 0), V3(44, 34, 44), TURQ[3], PINK[3], 6)
end

---------------------------------------------------------------------------
-- Arena: Formen (Runde 2)
---------------------------------------------------------------------------

--[[
	Zwei Pole: Westen Violett, Osten Cyan, dazwischen das Ei. Fünf Töne je Seite: dunkel (Fuss) bis hell (Spitze).
	Neon: rand = dunkle Glut, kern = helle Ader (Violett blau-betont, sonst brennt es weiss oder magenta aus).
]]
local POLE = {
	west = {
		gem = { hex("#1C0E4C"), hex("#4A1FB4"), hex("#7A3CEC"), hex("#AE84FF"), hex("#E6D6FF") },
		rand = hex("#3A2A90"), kern = hex("#6448E0"), licht = hex("#8A4CFF"), tuch = hex("#6A3CC0"),
	},
	ost = {
		gem = { hex("#08284A"), hex("#0C6C9C"), hex("#1FB6CE"), hex("#74ECEC"), hex("#DCFFFA") },
		rand = hex("#06505E"), kern = hex("#22C4CC"), licht = hex("#3CE0E8"), tuch = hex("#0F8FA8"),
	},
	mitte = {
		gem = { hex("#34104E"), hex("#8A2A9E"), hex("#CE58CC"), hex("#F2A0E6"), hex("#FFE8FA") },
		rand = hex("#5A1470"), kern = hex("#C04CD0"), licht = hex("#F0A0FF"), tuch = hex("#A038B8"),
	},
}
local EGG = V3(0, 4, 336) -- Mitte des Drachen-Eis
local FX_TAG = "LobbyFx" -- LobbyFxController: Attribut Fx = "Spin" (Model) oder "Pulse" (Teil)

local function pole(x: number): any
	return if x < 0 then POLE.west else POLE.ost
end

--- Dreieck im Raum aus zwei Keilen (Dicke t).
local function tri3(k: any, ctx: any, name: string, a: Vector3, b: Vector3, c: Vector3, t: number, color: Color3, opts: any?)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab)
	if right.Magnitude < 0.01 then
		return
	end
	right = right.Unit
	local up, back = bc:Cross(right).Unit, bc.Unit
	local h = math.abs(ab:Dot(up))
	local o = k.with(opts, "shape", "Wedge")
	local l1, l2 = math.abs(ab:Dot(back)), math.abs(ac:Dot(back))
	if l1 > 0.05 then
		k.part(ctx, name, CFrame.fromMatrix((a + b) / 2, right, up, back), V3(t, h, l1), color, o)
	end
	if l2 > 0.05 then
		k.part(ctx, name, CFrame.fromMatrix((a + c) / 2, -right, up, -back), V3(t, h, l2), color, o)
	end
end

--[[
	Facettierter Sechskant-Kristall entlang lokal +Y: drei Farblagen (dunkel, satt, hell), jede Fläche in eigenem Ton,
	Spitze aus sechs Dreiecken. edge = helle Kanten, core = Leuchtkern hinter Glas im oberen Teil.
]]
local FACE = { 0, 0.16, -0.1, 0.07, -0.18, 0.1 }
local function gem(k: any, ctx: any, cf: CFrame, w: number, h: number, pal: any, rng: any, edge: boolean?, core: boolean?, prefix: string?)
	local name = prefix or "Gem"
	local tones = pal.gem
	local v = {}
	local turn = k.range(rng, 0, 1)
	for i = 1, 6 do
		local a = turn + i / 6 * TAU + k.range(rng, -0.16, 0.16)
		local r = w / 2 * k.range(rng, 0.9, 1.08)
		v[i] = V3(math.cos(a) * r, 0, math.sin(a) * r)
	end
	local shift = math.floor(k.range(rng, 0, 5.99))
	local levels = { 0, 0.3, 0.64, 1 }
	local glass = { material = "Glass", transparency = if core then 0.18 else 0, reflectance = 0.05 }
	for i = 1, 6 do
		local p, q = v[i], v[i % 6 + 1]
		local d = q - p
		local out = V3(d.Z, 0, -d.X).Unit
		if out:Dot(p) < 0 then
			out = -out
		end
		local f = FACE[(i + shift) % 6 + 1]
		for b = 1, 3 do
			local y0, y1 = levels[b] * h, levels[b + 1] * h
			k.part(ctx, name .. "Face", cf * CFrame.fromMatrix((p + q) / 2 - out * 0.3 + V3(0, (y0 + y1) / 2, 0), d.Unit, Vector3.yAxis),
				V3(d.Magnitude, y1 - y0, 0.6), k.tone(tones[b + (if b > 1 and f > 0.12 then 1 else 0)], f * 0.9), if b == 3 then glass elseif core then { collide = true } else nil)
		end
	end
	local apex = V3(k.range(rng, -0.12, 0.12) * w, h + w * k.range(rng, 0.85, 1.15), k.range(rng, -0.12, 0.12) * w)
	for i = 1, 6 do
		local f = FACE[(i + shift) % 6 + 1]
		local p, q = v[i] + V3(0, h, 0), v[i % 6 + 1] + V3(0, h, 0)
		tri3(k, ctx, name .. "Tip", cf * p, cf * q, cf * apex, 0.3, k.tone(tones[if f > 0.05 then 5 else 4], f * 0.8), glass)
		if edge then
			k.beam(ctx, name .. "Edge", cf * (p * V3(1, 0, 1) + V3(0, h * 0.3, 0)), cf * p, w * 0.035, tones[5])
			k.beam(ctx, name .. "Edge", cf * p, cf * apex, w * 0.035, tones[5])
		end
	end
	if core then
		local inside = cf * CF(0, h * 0.42, 0) * ANG(0, 0.6, 0)
		k.part(ctx, name .. "Core", inside * CF(0, h * 0.26, 0), V3(w * 0.24, h * 0.52, w * 0.24), pal.kern, { material = "Neon" })
		k.pyramid(ctx, name .. "Core", inside * CF(0, h * 0.52, 0), w * 0.24, w * 0.55, pal.kern, { material = "Neon" })
	end
end

--- Kleiner Kristall (7 Teile): drei Farblagen und vierseitige Spitze in vier Tönen.
local function gemS(k: any, ctx: any, cf: CFrame, w: number, h: number, pal: any)
	local t = pal.gem
	for i, l in { { 0, 0.34, 1.06 }, { 0.34, 0.7, 1.03 }, { 0.7, 1, 1 } } do
		k.part(ctx, "GemSmall", cf * CF(0, h * (l[1] + l[2]) / 2, 0), V3(w * l[3], h * (l[2] - l[1]), w * l[3]), t[i]:Lerp(t[i + 1], 0.35))
	end
	for _, q in { { 1, 1, 90, 4 }, { 1, -1, 180, 5 }, { -1, -1, -90, 4 }, { -1, 1, 0, 3 } } do
		k.part(ctx, "GemSmallTip", cf * CF(q[1] * w / 4, h + w * 0.65, q[2] * w / 4) * ANG(0, rad(q[3]), 0), V3(w / 2, w * 1.3, w / 2), t[q[4]], { shape = "CornerWedge" })
	end
end

local function tag(inst: Instance, fx: string, attrs: { [string]: any }?)
	inst:SetAttribute("Fx", fx)
	for n, v in attrs or {} do
		inst:SetAttribute(n, v)
	end
	game:GetService("CollectionService"):AddTag(inst, FX_TAG)
end

--- Punkte einer gezackten Linie p -> q (Boden, y = 0); Enden liegen genau auf p und q.
local function jagged(k: any, rng: any, p: Vector3, q: Vector3, n: number, amp: number): { Vector3 }
	local d = q - p
	local side = V3(-d.Z, 0, d.X).Unit
	local pts = { p }
	local s = if k.range(rng, 0, 1) > 0.5 then 1 else -1
	for i = 1, n - 1 do
		s = -s
		table.insert(pts, p + d * ((i + k.range(rng, -0.18, 0.18)) / n) + side * s * amp * k.range(rng, 0.5, 1))
	end
	table.insert(pts, q)
	return pts
end

-- Kreise, die frei von Adern bleiben: Mittelring, Kämpferplätze, Platte zum Hinaufspringen
local CLEAR = { { 0, 224, 45.5 }, { -80, 224, 21.5 }, { 80, 224, 21.5 }, { 34, 92, 9 } }
local function free(p: Vector3): boolean
	for _, c in CLEAR do
		if (p.X - c[1]) ^ 2 + (p.Z - c[2]) ^ 2 < c[3] ^ 2 then
			return false
		end
	end
	return true
end

--- Ader im Boden: dunkler Saum, Glut, heller Kern. w = Breite am Ei, wird nach aussen schmaler. Der Kern pulsiert
--- vom Ei nach aussen (Attribut Phase).
local function floorVein(k: any, ctx: any, pts: { Vector3 }, w: number, pal: any, pulse: boolean)
	local total, done = 0, 0
	for i = 1, #pts - 1 do
		total += (pts[i + 1] - pts[i]).Magnitude
	end
	for i = 1, #pts - 1 do
		local p, q = pts[i], pts[i + 1]
		local len = (q - p).Magnitude
		-- Stücke ausserhalb der freien Kreise
		local steps = math.max(1, math.ceil(len))
		local from = nil :: number?
		for s = 0, steps do
			local t = s / steps
			local open = free(p:Lerp(q, t))
			if open and from == nil then
				from = t
			end
			if from and (not open or s == steps) then
				local u, v = p:Lerp(q, from), p:Lerp(q, t)
				local l = (v - u).Magnitude
				if l > 1.5 then
					local f = 1 - 0.55 * (done + len * (from + t) / 2) / total
					local cf = CFrame.lookAt((u + v) / 2, v)
					local ww = w * f
					k.part(ctx, "VeinBed", cf * CF(0, F + 0.06, 0), V3(ww * 2.5 + 1, 0.14, l + ww * 0.9), hex("#0B0720"))
					k.part(ctx, "VeinGlow", cf * CF(0, F + 0.12, 0), V3(ww * 1.35, 0.14, l + ww * 0.45), pal.rand, { material = "Neon" })
					local c = k.part(ctx, "VeinCore", cf * CF(0, F + 0.19, 0), V3(ww * 0.5, 0.12, l + ww * 0.1), pal.kern, { material = "Neon" })
					if pulse then
						tag(c, "Pulse", { Phase = ((done + len * from) / 60) % 2.8 })
					end
				end
				from = nil
			end
		end
		done += len
	end
end

--- Ader an der Wand: wächst aus dem Sockel nach oben, mit kurzen Ästen. cf: Fuss auf der Wandfläche, -Z in den Raum.
local function wallVein(k: any, ctx: any, cf: CFrame, height: number, w: number, pal: any, rng: any)
	local n = math.max(3, math.floor(height / 9 + 0.5))
	local prev = V3(0, 2.2, 0)
	local s = if k.range(rng, 0, 1) > 0.5 then 1 else -1
	local function stroke(p: Vector3, q: Vector3, ww: number)
		local up = V3(0, 0, -1)
		k.part(ctx, "WallVeinBed", cf * CFrame.lookAt((p + q) / 2, q, up), V3(ww * 2.3 + 0.8, 0.5, (q - p).Magnitude + ww), hex("#0E0A28"))
		k.part(ctx, "WallVeinGlow", cf * CFrame.lookAt((p + q) / 2, q, up), V3(ww * 1.3, 0.8, (q - p).Magnitude + ww * 0.5), pal.rand, { material = "Neon" })
		k.part(ctx, "WallVeinCore", cf * CFrame.lookAt((p + q) / 2, q, up), V3(ww * 0.45, 1.1, (q - p).Magnitude + ww * 0.1), pal.kern, { material = "Neon" })
	end
	for i = 1, n do
		s = -s
		local t = i / n
		local q = V3(s * k.range(rng, 1.4, 3.6) * (1 - 0.3 * t), 2.2 + (height - 2.2) * t, 0)
		local ww = w * (1 - 0.7 * (i - 0.5) / n)
		stroke(prev, q, ww)
		if i < n and i % 2 == 1 then
			stroke(q, q + V3(s * k.range(rng, 4, 6.5), k.range(rng, 4, 7), 0), ww * 0.55)
		end
		prev = q
	end
end

--- Weicher Lichtfleck (Beam mit eingebauter Glüh-Textur) von p nach q, liegt in der Ebene mit Normale n.
local function glowStrip(holder: BasePart, name: string, p: Vector3, q: Vector3, n: Vector3, width: number, color: Color3, alpha: number, bright: number?)
	local base = EGG
	local right = (q - p).Unit
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Name, a1.Name = name .. "A", name .. "B"
	a0.CFrame = CFrame.fromMatrix(p - base, right, n:Cross(right))
	a1.CFrame = CFrame.fromMatrix(q - base, right, n:Cross(right))
	a0.Parent, a1.Parent = holder, holder
	local b = Instance.new("Beam")
	b.Name = name
	b.Attachment0, b.Attachment1 = a0, a1
	b.Texture = "rbxasset://textures/particles/explosion01_implosion_main.dds"
	b.TextureMode = Enum.TextureMode.Stretch
	b.TextureLength = 1
	b.TextureSpeed = 0
	b.Width0, b.Width1 = width, width
	b.Color = ColorSequence.new(color)
	b.Transparency = NumberSequence.new(alpha)
	b.Brightness = bright or 1
	b.LightEmission = 1
	b.LightInfluence = 0
	b.Segments = 1
	b.FaceCamera = math.abs(right.Y) > 0.9 -- stehende Lichter drehen sich zur Kamera
	b.Parent = holder
end

--- Energiebogen von einer Kristallspitze zum Ei: heller Faden und wandernde Funken (Textur läuft zum Ei).
local function arc(holder: BasePart, p: Vector3, q: Vector3, lift: number, color: Color3, w: number)
	local base = EGG
	local d = q - p
	local flat = V3(d.X, 0, d.Z).Unit
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Name, a1.Name = "UpFxArcA", "UpFxArcB"
	local function frame(pos: Vector3, dir: Vector3): CFrame
		return CFrame.fromMatrix(pos - base, dir, dir:Cross(flat:Cross(Vector3.yAxis)).Unit)
	end
	a0.CFrame = frame(p, (flat * 0.5 + Vector3.yAxis).Unit)
	a1.CFrame = frame(q, (flat - Vector3.yAxis * 0.35).Unit)
	a0.Parent, a1.Parent = holder, holder
	for i = 1, 2 do
		local b = Instance.new("Beam")
		b.Name = if i == 1 then "UpFxArc" else "UpFxArcFunken"
		b.Attachment0, b.Attachment1 = a0, a1
		b.CurveSize0, b.CurveSize1 = lift, d.Magnitude * 0.35
		b.Segments = 24
		b.FaceCamera = true
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Color = ColorSequence.new(color, hex("#F4E8FF"))
		if i == 1 then
			b.Width0, b.Width1 = w, w * 0.45
			b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 0.15) })
		else
			b.Width0, b.Width1 = w * 5, w * 4
			b.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			b.TextureMode = Enum.TextureMode.Wrap
			b.TextureLength = 9
			b.TextureSpeed = 0.8
			b.Transparency = NumberSequence.new(0.1)
		end
		b.Parent = holder
	end
end

local function emitter(p: BasePart, name: string, props: { [string]: any })
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.LightEmission = 1
	e.LightInfluence = 0
	for key, v in props do
		(e :: any)[key] = v
	end
	e.Parent = p
end

--- Splitter: flache Klinge aus zwei Keilen, Spitze entlang lokal +Y.
local function blade(k: any, ctx: any, cf: CFrame, w: number, h: number, t: number, c1: Color3, c2: Color3, opts: any?, name: string?)
	local o = k.with(opts, "shape", "Wedge")
	k.part(ctx, name or "EggSplinter", cf * CF(0, 0, -w / 4), V3(t, h, w / 2), c1, o)
	k.part(ctx, name or "EggSplinter", cf * CF(0, 0, w / 4) * ANG(0, math.pi, 0), V3(t, h, w / 2), c2, o)
end

--[[
	Höhlenbogen vor einer Wand: gezackter Felsbogen, innen eine Höhle, deren Farbe zur Tiefe hin glüht, oben hängende
	Kristalle, unten eine Kristallgruppe. cf: Bodenpunkt auf der Wandfläche, lokal -Z in den Raum.
]]
local function cave(k: any, ctx: any, cf: CFrame, pal: any, rng: any)
	local out = { V3(-21, 0, 0), V3(-21.5, 30, 0), V3(-17, 50, 0), V3(-8, 66, 0), V3(1, 77, 0), V3(9, 65, 0), V3(17, 49, 0), V3(21, 29, 0), V3(21, 0, 0) }
	-- Tiefe: ineinander liegende Flächen, dunkel aussen, Glut innen
	local layers = { { 1, 3.6, hex("#0C0824") }, { 0.8, 4.0, pal.gem[1] }, { 0.6, 4.4, pal.gem[1]:Lerp(pal.gem[2], 0.5) }, { 0.4, 4.8, pal.rand } }
	for n, l in layers do
		local pts = {}
		for i, p in out do
			pts[i] = cf * V3(p.X * l[1], p.Y * l[1] ^ 0.8, -l[2])
		end
		for i = 2, #pts - 1 do
			tri3(k, ctx, "CaveDepth", pts[1], pts[i], pts[i + 1], 0.3, l[3] :: Color3, if n == 4 then { material = "Neon" } else nil)
		end
	end
	-- Felsbogen aus Blöcken, dahinter ein heller Kristallsaum
	for i = 1, #out - 1 do
		local p, q = out[i], out[i + 1]
		local d = q - p
		local parts = math.max(1, math.floor(d.Magnitude / 15 + 0.5))
		for j = 1, parts do
			local m = p + d * ((j - 0.5) / parts)
			local rot = math.atan2(d.Y, d.X)
			local tone = k.tone(C.rock, k.range(rng, -0.12, 0.2))
			k.part(ctx, "CaveRock", cf * CF(m.X, m.Y, -5 + k.range(rng, -0.8, 0.8)) * ANG(0, 0, rot) * ANG(k.range(rng, -0.14, 0.14), k.range(rng, -0.12, 0.12), k.range(rng, -0.1, 0.1)),
				V3(d.Magnitude / parts * 1.16, k.range(rng, 6, 8.5), k.range(rng, 9, 12)), tone, { material = "Slate" })
		end
		local inner = 0.8
		k.beam(ctx, "CaveTrim", cf * (p * inner + V3(0, 0, -6.5)), cf * (q * inner + V3(0, 0, -6.5)), 0.8, pal.kern, { material = "Neon" })
	end
	-- hängende Kristalle
	for i, x in { -11, -5.5, 0.5, 6, 11.5 } do
		local y = 72 - math.abs(x - 1) * 2.2
		gemS(k, ctx, cf * CF(x, y, -7.5) * ANG(math.pi, rad(i * 31), rad(x * 0.6)), if i == 3 then 4.6 else 3.2, if i == 3 then 15 else k.range(rng, 7, 11), pal)
	end
	-- Gruppe am Boden
	gem(k, ctx, cf * CF(-2, -1, -9) * ANG(rad(-4), 0, rad(3)), 11, 33, pal, rng, true, true)
	for _, s in { { 9, -11, 7, 18, -16 }, { -12, -11, 7.5, 22, 14 }, { 3, -17, 5.5, 11, -8 }, { 15, -13, 5, 9, -30 }, { -17, -14, 5, 10, 30 } } do
		gemS(k, ctx, cf * CF(s[1], -1, s[2]) * ANG(rad(-8), 0, rad(s[5])) * ANG(0, s[3], 0), s[3] * 0.86, s[4], pal)
	end
end

---------------------------------------------------------------------------
-- Arena: Aufbau
---------------------------------------------------------------------------

--- Bestand umfärben: dunkler Spiegelboden, ruhige Wände, jede Seite in ihrer Pol-Farbe.
local function arenaBase(k: any, ctx: any, folder: Instance, boden: Instance?, rng: any)
	recolor(folder:FindFirstChild("Walls"), {
		WallPanel = { hex("#4A4384") }, WallPillar = { hex("#8A7FC4") }, WallPillarCap = { hex("#8A7FC4") }, WallPillarBase = { C.rock }, WallCap = { C.lav },
		WallPlinth = { C.night }, WallPlinthStep = { hex("#5E54A0") }, WallJoint = { C.night }, GlassBase = { hex("#453D7C") },
		Buttress = { C.stone }, GateLintel = { C.lav }, BannerMark = { hex("#F0E8FF") }, BannerTrim = { hex("#F0E8FF"), Enum.Material.SmoothPlastic }, BannerHem = { hex("#CFC2F4") },
	})
	recolor(folder:FindFirstChild("Ring"), { RingParapet = { C.stone }, RingParapetCap = { C.lav } })
	local function sides(root: Instance?, map: { [string]: string })
		for _, d in if root then root:GetDescendants() else {} do
			local key = d:IsA("BasePart") and map[d.Name]
			if key then
				local p = d :: BasePart
				local pal = pole(ctx.origin:PointToObjectSpace(p.Position).X)
				if key == "tuch" then
					p.Material = Enum.Material.SmoothPlastic
				end
				p.Color = if key == "hell" then pal.gem[4] elseif key == "fuss" then pal.gem[1]:Lerp(pal.gem[2], 0.4) else pal[key]
			end
		end
	end
	sides(folder:FindFirstChild("Walls"), { Banner = "tuch", BannerTip = "tuch", GateLamp = "kern", GateMark = "kern", GateStud = "hell", GateTympanum = "fuss" })
	if boden == nil then
		return
	end
	recolor(boden, {
		ArenaFloor = { hex("#1A1438"), Enum.Material.Slate }, ArenaFloorBlob = { hex("#1C153A"), Enum.Material.Slate }, ArenaFloorEdge = { hex("#0E0A26"), Enum.Material.SmoothPlastic },
		MidDisc = { hex("#2E2560"), Enum.Material.Glass }, FighterPad = { hex("#2A2158"), Enum.Material.Glass },
		MidRing = { C.pearl, Enum.Material.Marble }, FighterRing = { C.pearl, Enum.Material.Marble },
		ClawMark = { hex("#6448E0") }, ClawPad = { hex("#4A34A8") },
		EggPlinth = { hex("#3A2F70") }, GiantEgg = { hex("#3A2898") }, ArenaPebble = { hex("#2C2358") },
		PerchRock = { hex("#4A4080") }, PerchPlate = { C.lav }, JumpStone = { C.mid },
	})
	sides(boden, { MidRingGlow = "kern", FighterArrow = "kern", EggPlinthGlow = "kern", PerchTrim = "kern", JumpStoneGlow = "kern", FighterRing = "hell" })

	-- Kristalle: Farbe nach Seite, dunkler Fuss, heller Kopf. Die zehn grossen ersetzt gem() (Originale unsichtbar).
	local bodies, tips = {}, {}
	local n = 0
	for _, d in boden:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Name == "Crystal" then
				local lcf = ctx.origin:ToObjectSpace(d.CFrame)
				local pal = pole(lcf.X)
				-- die geraden am Sockel des Eis werden zu Sechskant-Kristallen (Name beginnt weiter mit "Crystal")
				local ring = d.CFrame.UpVector.Y > 0.99 and not isBig(d) and (lcf.Position - EGG).Magnitude < 60
				local big = isBig(d) or ring
				if ring then
					gem(k, ctx, lcf * CF(0, -d.Size.Y / 2, 0), d.Size.X * 1.2, d.Size.Y, pal, rng, true, false, "CrystalRing")
				end
				table.insert(bodies, { top = (d.CFrame * CF(0, d.Size.Y / 2, 0)).Position, pal = pal, big = big })
				d.Material = Enum.Material.SmoothPlastic
				d.Reflectance = 0.04
				d.Color = pal.gem[3]
				d.Transparency = if big then 1 else 0
				if not big and d.Size.Y > 8 then
					local w, h = d.Size.X, d.Size.Y
					k.part(ctx, "CrystalFade", lcf * CF(0, -h * 0.3, 0), V3(w * 1.07, h * 0.4, w * 1.07), pal.gem[1]:Lerp(pal.gem[2], 0.7))
					k.part(ctx, "CrystalFade", lcf * CF(0, h * 0.06, 0), V3(w * 1.035, h * 0.34, w * 1.035), pal.gem[2]:Lerp(pal.gem[3], 0.5))
				end
			elseif d.Name == "CrystalTip" then
				table.insert(tips, d)
			elseif d.Name == "CrystalVein" then
				d.Transparency = 1 -- alte Linien um die Mitte; die neuen Adern gehen vom Ei aus
			elseif d.Name == "EggScale" then
				n += 1
				local pal = pole(ctx.origin:PointToObjectSpace(d.Position).X)
				local glow = n % 3 == 0
				d.Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
				d.Color = if glow then pal.kern elseif n % 3 == 1 then pal.gem[3] else pal.gem[2]
				d.Transparency = 0
				d.Reflectance = if glow then 0 else 0.1
			end
		end
	end
	for _, d in tips do
		local best, dist = nil :: any, math.huge
		for _, b in bodies do
			local m = (b.top - d.Position).Magnitude
			if m < dist then
				best, dist = b, m
			end
		end
		if best then
			local r = d.CFrame.RightVector
			local shade = ({ 4, 5, 3, 4 })[math.floor((math.atan2(r.Z, r.X) + math.pi) / (math.pi / 2) + 0.5) % 4 + 1]
			d.Material = Enum.Material.SmoothPlastic
			d.Color = best.pal.gem[shade]
			d.Reflectance = 0.04
			d.Transparency = if best.big then 1 else 0
		end
	end
end

-- Enden der Adern am Mauerfuss (Osten, Westen gespiegelt): x, z, Höhe der Wand-Ader (0 = keine)
local RAYS = { { 30, 72, 0 }, { 128, 94, 24 }, { 198, 186.5, 52 }, { 198, 250, 26 }, { 198, 313, 50 }, { 174, 352, 0 }, { 100, 376, 0 } }

--- Spiegelboden: geschliffene Bahnen, die vom Ei ausgehen, darauf die Adern.
local function arenaFloor(k: any, ctx: any, hull: { Vector3 }, rng: any)
	local egg = V3(0, 0, EGG.Z)
	local inner = k.inset(hull, 8.4)
	-- Strahl vom Ei bis zum Rand
	local function edge(dir: Vector3): Vector3
		local best = math.huge
		for i = 1, #inner do
			local p, q = inner[i], inner[i % #inner + 1]
			local e = q - p
			local den = dir.X * e.Z - dir.Z * e.X
			if math.abs(den) > 1e-6 then
				local w = p - egg
				local t = (w.X * e.Z - w.Z * e.X) / den
				local u = (w.X * dir.Z - w.Z * dir.X) / den
				if t > 0 and u >= -1e-4 and u <= 1.0001 then
					best = math.min(best, t)
				end
			end
		end
		return egg + dir * best
	end
	local dirs = {}
	local function add(x: number, z: number)
		table.insert(dirs, math.atan2(x, egg.Z - z))
	end
	add(0, 70)
	for _, r in RAYS do
		add(r[1], r[2])
		add(-r[1], r[2])
	end
	for _, p in inner do
		add(p.X, p.Z)
	end
	table.sort(dirs)
	local tones = { hex("#17112F"), hex("#241A4C"), hex("#1C1540"), hex("#2E2260") }
	local rings = {}
	for i, a in dirs do
		local tip = edge(V3(math.sin(a), 0, -math.cos(a)))
		rings[i] = { egg + (tip - egg).Unit * math.min(36, (tip - egg).Magnitude * 0.9), egg:Lerp(tip, k.range(rng, 0.42, 0.52)), egg:Lerp(tip, k.range(rng, 0.7, 0.8)), tip }
	end
	local mirror = { material = "Glass", reflectance = 0.12 }
	for i = 1, #dirs do
		local a, b = rings[i], rings[i % #dirs + 1]
		for j = 1, 3 do
			local col = tones[(i * 3 + j * 2) % 4 + 1]
			k.tri(ctx, "MirrorFacet", a[j], a[j + 1], b[j + 1], F - 0.2, F + 0.08, col, mirror)
			k.tri(ctx, "MirrorFacet", a[j], b[j + 1], b[j], F - 0.2, F + 0.08, k.tone(col, 0.06), mirror)
		end
		if i % 4 == 0 then
			task.wait()
		end
	end

	-- Adern
	for _, sx in { -1, 1 } do
		local pal = pole(sx)
		for _, r in RAYS do
			local to = V3(sx * r[1], 0, r[2])
			local dir = (to - egg).Unit
			local from = egg + dir * 39
			local n = math.max(2, math.floor((to - from).Magnitude / 34 + 0.5))
			floorVein(k, ctx, jagged(k, rng, from, to, n, 7), 2.9, pal, r[2] < 330)
			-- kurzer Seitenast
			if n > 4 then
				local m = from:Lerp(to, 0.62)
				local side = V3(-dir.Z, 0, dir.X) * (if k.range(rng, 0, 1) > 0.5 then 1 else -1)
				floorVein(k, ctx, jagged(k, rng, m, m + (dir + side * 0.8).Unit * 38, 2, 4), 1.5, pal, false)
			end
		end
	end
	-- Mitte: zwei Stränge, die sich kreuzen (Violett und Cyan)
	for _, sx in { -1, 1 } do
		local pts = {}
		for i = 0, 7 do
			local z = 297 - i * 32
			pts[i + 1] = V3(sx * (if i % 2 == 0 then 3.4 else -3.4) * (if i == 0 or i == 7 then 0.6 else 1), 0, z)
		end
		floorVein(k, ctx, pts, 2.6, pole(sx), true)
	end
end

local function arenaWalls(k: any, ctx: any, hull: { Vector3 }, rng: any)
	local center = V3(0, 0, 224)
	local function face(x: number, z: number): CFrame
		-- nächster Punkt auf der Mauer, Blick in den Raum
		local best, bd, bn = V3(x, 0, z), math.huge, V3(0, 0, 1)
		for i = 1, #hull do
			local p, q = hull[i], hull[i % #hull + 1]
			local e = q - p
			local t = math.clamp((V3(x, 0, z) - p):Dot(e) / e:Dot(e), 0, 1)
			local c = p + e * t
			local d = (c - V3(x, 0, z)).Magnitude
			if d < bd then
				local n = V3(e.Z, 0, -e.X).Unit
				best, bd, bn = c, d, if n:Dot(center - c) > 0 then n else -n
			end
		end
		return CFrame.lookAt(V3(best.X, F, best.Z), V3(best.X, F, best.Z) + bn)
	end
	for _, sx in { -1, 1 } do
		local pal = pole(sx)
		for _, r in RAYS do
			if r[3] > 0 then
				local cf = face(sx * r[1], r[2])
				wallVein(k, ctx, cf, r[3], 2.6, pal, rng)
				-- Kristallfuss: hier geht die Boden-Ader in die Wand über
				for j, o in { { 0, 4.4, 8, 0 }, { -3.6, 3.2, 5, 24 }, { 3.6, 3, 4.4, -26 } } do
					gemS(k, ctx, cf * CF(o[1], -0.6, -3.6 - (j % 2)) * ANG(rad(-14), 0, rad(o[4])) * ANG(0, rad(45), 0), o[2] * 0.86, o[3], pal)
				end
			end
		end
		-- freie Felder: kürzere Adern ohne Boden-Ader
		for _, e in { { 158, 112.5, 44 }, { 200, 154.8, 34 }, { 200, 281.5, 36 }, { 60, 379, 40 } } do
			wallVein(k, ctx, face(sx * e[1], e[2]), e[3], 1.7, pal, rng)
		end
		cave(k, ctx, face(sx * 100, 379), pal, rng)
		cave(k, ctx, face(sx * 175, 354), pal, rng)
		task.wait()
	end
end

--- Grosse Kristallgruppen an den Plätzen der alten grossen Kristalle.
local function arenaGroves(k: any, ctx: any, boden: Instance?, rng: any): { any }
	local tops = {}
	local spots = {}
	for _, d in if boden then boden:GetDescendants() else {} do
		if d:IsA("BasePart") and d.Name == "Crystal" and isBig(d) then
			local p = ctx.origin:PointToObjectSpace(d.Position)
			table.insert(spots, { p.X, p.Z, d.Size.X, d.Size.Y })
		end
	end
	table.sort(spots, function(a, b)
		return if a[2] == b[2] then a[1] < b[1] else a[2] < b[2]
	end)
	for _, s in spots do
		local x, z, w, h = s[1], s[2], s[3], s[4]
		local pal = pole(x)
		gem(k, ctx, CF(x, F - 0.5, z), w * 1.25, h * 1.05, pal, rng, true, true)
		local a0 = k.range(rng, 0, TAU)
		for j = 1, 2 do
			local a = a0 + j * math.pi * 0.9
			gem(k, ctx, CF(x + math.cos(a) * w * 0.75, F - 0.8, z + math.sin(a) * w * 0.75) * ANG(0, -a, 0) * ANG(0, 0, rad(-13)), w * 0.62, h * (if j == 1 then 0.66 else 0.45), pal, rng)
		end
		-- Fels am Fuss
		for j = 1, 5 do
			local a = a0 + j / 5 * TAU
			local sz = w * k.range(rng, 0.4, 0.6)
			k.part(ctx, "GroveRock", CF(x + math.cos(a) * w * 0.85, F + sz * 0.16, z + math.sin(a) * w * 0.85) * ANG(k.range(rng, -0.4, 0.4), a, k.range(rng, -0.4, 0.4)), V3(sz, sz * 0.7, sz * 1.1), k.tone(C.rock, k.range(rng, -0.2, 0.1)), { material = "Slate" })
		end
		table.insert(tops, { pos = V3(x, F + h * 1.05 + w * 1.1, z), pal = pal, w = w })
		task.wait()
	end
	return tops
end

--- Kristall-Sonne unter der Glaswand: Blickfang der Kampf-Kamera. Von Violett (links) über Rosa nach Cyan (rechts).
local function arenaSun(k: any, ctx: any, rng: any)
	local O = V3(0, F - 3, 74.5)
	local function ray(a: number, r: number, z: number): Vector3
		return V3(math.sin(a) * r, F + math.max(0, math.cos(a) * r - 3), z)
	end
	for n, l in { { 1, 72.2, hex("#140E34") }, { 0.72, 72.7, POLE.mitte.gem[1] }, { 0.46, 73.1, POLE.mitte.rand } } do
		local last = nil :: Vector3?
		for i = -6, 6 do
			local p = ray(i * rad(14.4), (33 + math.abs(i) * 2) * l[1], l[2])
			if last then
				tri3(k, ctx, "SunPlate", V3(0, F, l[2]), last, p, 0.3, l[3] :: Color3, if n == 3 then { material = "Neon" } else nil)
				if n == 1 then
					k.beam(ctx, "SunRim", last, p, 0.9, if i == 0 or i == 1 then POLE.mitte.kern else pole(i - 0.5).kern, { material = "Neon" })
				end
			end
			last = p
		end
	end
	for i = -6, 6 do
		local a = i * rad(13.2)
		local pal = if math.abs(i) <= 1 then POLE.mitte else pole(i)
		local total = 35 + math.abs(i) * 2.2
		if i % 2 ~= 0 then
			total -= 9
		end
		local w = if i % 2 == 0 then 7 else 5.6
		gem(k, ctx, CF(O) * ANG(0, 0, -a) * ANG(rad(if i % 2 == 0 then 0 else 5), 0, 0) * CF(0, 9, 0), w, total - 9 - w, pal, rng, i % 2 == 0)
	end
	for i = -5, 5 do
		local s = k.range(rng, 5, 8)
		k.part(ctx, "SunRock", CF(i * 5.4, F + s * 0.2, 79 + k.range(rng, -1, 1)) * ANG(k.range(rng, -0.4, 0.4), k.range(rng, 0, 3), k.range(rng, -0.4, 0.4)), V3(s, s * 0.8, s), k.tone(C.rock, k.range(rng, -0.2, 0.1)), { material = "Slate" })
	end
end

--- Alles am Ei, was Bewegung und Licht bringt. Namen beginnen mit "UpFx" und überleben den Tausch des Ei-Modells.
local function eggFx(k: any, ctx: any, groves: { any }, rng: any)
	local M = k.M
	local core = M.Blocks.marker(ctx, "UpFxCore", CF(EGG))
	core.Size = V3(1, 1, 1)
	k.light(core, hex("#9A5CFF"), 60, 1.4)
	-- Kern-Schimmer: grosser weicher Schein hinter dem Ei, abwechselnd Cyan und Violett
	for _, sx in { -1, 1 } do
		emitter(core, "UpFxSchimmer", {
			Texture = "rbxasset://textures/particles/explosion01_implosion_main.dds", Color = ColorSequence.new(pole(sx).licht),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 70), NumberSequenceKeypoint.new(0.5, 96), NumberSequenceKeypoint.new(1, 80) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.72), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(3, 4), Rate = 0.9, Speed = NumberRange.new(0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-8, 8), 
		})
	end
	-- weicher Schein um das Ei: die Fläche steht in der Ei-Achse, sichtbar ist nur der Rand um die Silhouette
	glowStrip(core, "UpFxAura", EGG - V3(0, 112, 0), EGG + V3(0, 112, 0), Vector3.zAxis, 205, hex("#6A3CFF"), 0, 1.3)
	-- Druckwelle: flacher Lichtring läuft vom Ei über den Boden
	local wave = M.Blocks.marker(ctx, "UpFxWelle", CF(0, F + 0.8, EGG.Z))
	emitter(wave, "UpFxLichtring", {
		Texture = "rbxasset://textures/particles/explosion01_shockwave_main.dds", Color = ColorSequence.new(hex("#7CF4F4"), hex("#9A6CFF")),
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular, Speed = NumberRange.new(0.02), SpreadAngle = Vector2.zero,
		Size = NumberSequence.new(60, 230), Lifetime = NumberRange.new(4), Rate = 0.35,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.35), NumberSequenceKeypoint.new(1, 1) }),
	})
	-- Lichtschleier hinter und neben dem Ei
	for i = 1, 9 do
		local a = rad(-20 + (i - 1) * 27.5)
		local x, z = math.cos(a) * 35, EGG.Z + math.sin(a) * 35
		glowStrip(core, "UpFxSchleier", V3(x, F + 2, z), V3(x * 1.06, F + 50 + (i % 3) * 9, z), Vector3.zAxis, 20, pole(x).licht, 0.35, 1)
	end
	-- aufsteigender Glitzer rund um den Sockel
	local rise = M.Blocks.marker(ctx, "UpFxAufstieg", CF(0, F + 4, EGG.Z))
	rise.Size = V3(1, 1, 1) * 72 * V3(1, 0, 1) + V3(0, 1, 0)
	emitter(rise, "UpFxGlitzer", {
		Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(hex("#8CF4F4"), hex("#C8A0FF")),
		Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.25, 3), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(5, 8), Rate = 8, Speed = NumberRange.new(0.2, 1), Acceleration = V3(0, 2.6, 0), RotSpeed = NumberRange.new(-60, 60),
	})

	-- Energiebögen: von den Spitzen der Gruppen neben und hinter dem Ei, dazu kurze Bögen vom Sockelrand
	for _, g in groves do
		if g.pos.Z > 250 then
			local sx = math.sign(g.pos.X)
			arc(core, g.pos, EGG + V3(sx * (if g.pos.Z < 300 then 20 else 24), if g.pos.Z < 300 then 27 else 17, if g.pos.Z < 300 then -6 else 8), 34, g.pal.licht, 1.3)
		end
	end
	for _, s in { { 34.5, -2, 327 }, { 36, -14, 345 }, { 23.6, -12, 360 } } do
		for _, sx in { -1, 1 } do
			arc(core, V3(sx * s[1], s[2], s[3]), EGG + V3(sx * 18, 29, (s[3] - 336) * 0.5), 16, pole(sx).licht, 0.8)
		end
	end

	-- schwebende Splitter: zwei gegenläufige Kränze über Augenhöhe (Kampf-Kamera steht vor dem Ei)
	for _, ring in { { y = 21, r = 33, count = 9, speed = 0.16, tilt = 6, s = 1.2 }, { y = 33, r = 28, count = 12, speed = -0.24, tilt = -8, s = 0.55 } } do
		local model = Instance.new("Model")
		model.Name = "UpFxSplitter"
		model.Parent = ctx.parent
		local sub = M.Blocks.sub(ctx, model)
		local pivot = CF(0, ring.y, EGG.Z) * ANG(rad(ring.tilt), 0, rad(ring.tilt * 0.7))
		for i = 1, ring.count do
			local a = i / ring.count * TAU
			local pal = if i % 2 == 0 then POLE.ost else POLE.west
			local s = ring.s * k.range(rng, 0.8, 1.2)
			local cf = pivot * ANG(0, a, 0) * CF(ring.r, k.range(rng, -2, 2), 0) * ANG(rad(k.range(rng, -20, 20)), k.range(rng, 0, 3), rad(k.range(rng, -20, 20)))
			blade(k, sub, cf * CF(0, 2.8 * s, 0), 3 * s, 5.6 * s, 1.1 * s, pal.gem[5], pal.gem[3], nil, "UpFxSplitterTeil")
			blade(k, sub, cf * CF(0, -1.9 * s, 0) * ANG(math.pi, 0, 0), 3 * s, 3.8 * s, 1.1 * s, pal.gem[2], pal.gem[4], nil, "UpFxSplitterTeil")
		end
		model.WorldPivot = ctx.origin * pivot
		tag(model, "Spin", { Axis = "Y", Speed = ring.speed })
	end

	-- Puls-Ringe auf dem Sockel: laufen dem Takt der Boden-Adern voraus
	for n, r in { 37.2, 32.6 } do
		for i = 1, 24 do
			local a = (i + 0.5) / 24 * TAU
			local c = k.part(ctx, "UpFxPulsRing", CF(math.cos(a) * r, F + (if n == 1 then 3.1 else 6.1), EGG.Z + math.sin(a) * r) * ANG(0, -a, 0), V3(0.9, 0.24, r * TAU / 24 * 0.82), pole(math.cos(a)).kern, { material = "Neon" })
			tag(c, "Pulse", { Phase = if n == 1 then 2.4 else 2 })
		end
	end

	-- Spiegelung: weiche Lichtflecken auf dem Boden unter Ei und Gruppen
	glowStrip(core, "UpFxSpiegelung", V3(0, F + 0.3, 318), V3(0, F + 0.3, 262), Vector3.yAxis, 96, hex("#7A4CFF"), 0.2, 1.4)
	for _, g in groves do
		local to = (V3(0, 0, 224) - V3(g.pos.X, 0, g.pos.Z)).Unit
		local p = V3(g.pos.X, F + 0.28, g.pos.Z)
		glowStrip(core, "UpFxSpiegelung", p - to * 16, p + to * 62, Vector3.yAxis, g.w * 5, g.pal.licht, 0.25, 1.6)
	end
end

function World.arena(k: any, ctx: any, env: any)
	local folder, rng = env.folder, env.rng
	local boden = folder:FindFirstChild("Boden")
	local hull = { V3(90, 0, 69), V3(200, 0, 139), V3(200, 0, 329), V3(150, 0, 379), V3(-150, 0, 379), V3(-200, 0, 329), V3(-200, 0, 139), V3(-90, 0, 69) }

	arenaBase(k, ctx, folder, boden, rng)
	for _, name in { "Ring", "Deco" } do
		local f = folder:FindFirstChild(name)
		if f then
			facetCrystals(f)
		end
	end
	task.wait()
	arenaFloor(k, ctx, hull, rng)
	arenaWalls(k, ctx, hull, rng)
	local groves = arenaGroves(k, ctx, boden, rng)
	arenaSun(k, ctx, rng)

	-- Riesen-Geode in der Südwand hinter dem Ei
	geode(k, ctx, CF(0, 6, 376.6), 44, 20, 6, 2, rng, VIO[2], 13)

	-- Splitterkrone um die Ei-Spitze: dünne Leuchtbahn, darauf schwebende Doppelspitzen. Bleibt hinter z 309 und hoch
	-- über dem Boden, weil die Kampf-Kamera direkt vor dem Ei steht.
	local orbit = CF(0, F + 69, 338) * ANG(rad(6), 0, rad(-9))
	for i = 1, 18 do
		k.part(ctx, "EggOrbit", orbit * ANG(0, i / 18 * TAU, 0) * CF(26, 0, 0), V3(0.45, 0.45, 26 * TAU / 18 + 0.2), C.glowTurq, { material = "Neon" })
	end
	for i = 1, 10 do
		local cf = orbit * ANG(0, (i + 0.5) / 10 * TAU, 0) * CF(26, 0, 0)
		local big = i % 2 == 0
		local fam = if big then TURQ else VIO
		local w, h = if big then 4.4 else 3.2, if big then 7 else 5
		blade(k, ctx, cf * CF(0, h / 2, 0), w, h, 1.2, fam[4], fam[2])
		blade(k, ctx, cf * CF(0, -h * 0.35, 0) * ANG(math.pi, 0, 0), w, h * 0.7, 1.2, fam[1], fam[3])
	end

	-- Geoden in den Mauern
	for _, g in { { 199.4, 9, 250, -1, 0 }, { -199.4, 9, 250, 1, 0 }, { 130.3, 8, 95.4, -0.5369, 0.8437 }, { -130.3, 8, 95.4, 0.5369, 0.8437 }, { 75, 10, 69.6, 0, 1 }, { -75, 10, 69.6, 0, 1 } } do
		local p = V3(g[1], g[2], g[3])
		geode(k, ctx, CFrame.lookAt(p, p + V3(g[4], 0, g[5])), 12, 8, 7, 2, rng, nil, nil, pole(g[1]))
	end

	-- heller Streifen unter der Mauerkrone und am Rand des Bodens
	for i = 1, #hull - 1 do
		local p, q = hull[i], hull[i + 1]
		k.M.Util.strip(ctx, "WallRuneBand", p.X, p.Z, q.X, q.Z, -0.7, 1.4, 54.8, 57, C.lav, 0, POLISH)
	end
	local inner = k.inset(hull, 8.6)
	for i = 1, #inner do
		local p, q = inner[i], inner[i % #inner + 1]
		k.M.Util.strip(ctx, "FloorTrim", p.X, p.Z, q.X, q.Z, 0, 1.1, F, F + 0.24, C.lav, 0.4, POLISH)
	end

	-- hängende Kristalle unter den Horsten
	for j, s in { { -152, 300, -6 }, { 152, 300, 6 }, { -150, 140, -10 }, { 150, 140, 2 } } do
		for i = 1, 3 do
			local a = i / 3 * TAU + j
			k.spike(ctx, "PerchCrystal", s[1] + math.cos(a) * 10.6, s[3] - 1.2, s[2] + math.sin(a) * 10.6, 2.2, k.range(rng, 5, 9), a, pole(s[1]).gem[i + 1])
		end
	end

	-- Licht: Westen Violett, Osten Cyan
	for _, l in { { 112, -14, 224, 2.4 }, { 132, -16, 332, 2.2 }, { 100, -18, 124, 1.8 } } do
		for _, sx in { -1, 1 } do
			k.light(k.M.Blocks.marker(ctx, "PoleLight", CF(sx * l[1], l[2], l[3])), pole(sx).licht, 60, l[4])
		end
	end
	eggFx(k, ctx, groves, rng)
	sparkle(k, ctx, V3(0, -10, 224), V3(300, 50, 220), POLE.ost.gem[4], POLE.west.gem[4], 8)
end

-- Blender-Modelle (ServerStorage.MapModels.Hero), gesetzt von Upscale.Hero. Reihenfolge so lassen.
World.heroes = {
	arena = {
		{ model = "KristallGeode", cf = CFrame.new(0, -40, 379), replace = { "GeodeRock", "GeodeBand", "GeodeHeart", "GeodeGlow", "GeodeCrystal" }, radius = 72 },
		{ model = "KristallEi", cf = CFrame.new(0, -40, 338), replace = { "GiantEgg", "EggScale", "EggPlinth", "EggOrbit", "EggSplinter", "Crystal" }, radius = 52, collide = true },
		{ model = "KristallRinge", cf = CFrame.new(0, 3, 338) }, -- cf = Mitte des Eis
	},
}

return World
