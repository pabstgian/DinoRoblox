--!strict
--[[
	DragonArenaService/Builder – Kampfböden der Drachenarena (19.12.2026, Wunsch des Nutzers: "mache alle Maps bei der
	Drachenarena"). Baut in Workspace.Drachenwelt/<Set>/Arena/Boden den begehbaren Innenraum der vier Arenen.

	Masse wie die Hauptarena (Config/Map.luau arena): Boden y -40, Mitte (0, 224) inkl. SkyWorld.arenaShift, Kämpfer bei
	x ±80. Darum passen Kampf-Kamera und Kampfplätze ohne Änderung. Die Kampfzone (|x| < 125, z 175..273) bleibt flach.

	Alle Sets: Boden mit Kollision, Rand, Mittelkreis mit Drachenkralle, zwei Kämpfer-Plätze, vier Drachen-Horste an den
	Ecken (Landeplätze für spätere Drachen), ein Sprung-Weg auf den Horst im Südosten.
	Eigenes Wahrzeichen im Süden:
	  Tempel    Stufen-Tempel mit goldener Drachen-Statue, Wasserbecken, Säulen
	  Kristall  riesiges leuchtendes Drachen-Ei im Kristall-Nest, leuchtende Adern
	  Feuer     Vulkan mit Lavafällen, Lavabecken, Basalt-Säulen
	  Eis       begehbares Riesen-Drachenskelett, gefrorener See, Eiszacken

	Neu bauen (Edit-Modus, Studio-Befehlsleiste; ersetzt nur den Ordner Boden):
	    require(game.ServerScriptService.Server.Services.DragonArenaService.Builder).buildAll()
	SkyWorldBuilder.build(<Set>) ruft build() nach der Arena selbst auf.
]]

local Workspace = game:GetService("Workspace")

local Builder = {}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad
local TAU = math.pi * 2
local WHITE = Color3.new(1, 1, 1)
local SOLID = { collide = true }

Builder.FLOOR = -40
Builder.CENTER = V3(0, -40, 224)
--- Landepunkt in der Arena und Rück-Platte (lokal je Set), Platte auf dem Lobby-Platz.
Builder.LOBBY_PAD = V3(40, 0, 33)
Builder.ARENA_PAD = V3(34, -40, 92)
Builder.ARENA_LANDING = V3(0, -36, 98)

local F = Builder.FLOOR
local CZ = Builder.CENTER.Z

--- Innen-Umriss der Arena (Map.getLayout().arena.polygon, um arenaShift nach Süden), leicht unter die Mauern gezogen.
local HULL = {
	V3(-90, 0, 69), V3(90, 0, 69), V3(200, 0, 139), V3(200, 0, 329),
	V3(150, 0, 379), V3(-150, 0, 379), V3(-200, 0, 329), V3(-200, 0, 139),
}

type Kit = any

---------------------------------------------------------------------------
-- Gemeinsame Teile
---------------------------------------------------------------------------

local function neon(t: number?): any
	return { material = "Neon", transparency = t or 0 }
end

--- Ring aus Balken (Mitte x, z).
local function ring(k: Kit, ctx: any, name: string, x: number, z: number, r: number, width: number, y: number, h: number, n: number, color: Color3, opts: any?)
	local seg = 2 * r * math.tan(math.pi / n) + 0.1
	for i = 1, n do
		local a = i / n * TAU
		k.part(ctx, name, CF(x + math.cos(a) * r, y + h / 2, z + math.sin(a) * r) * ANG(0, -a, 0), V3(width, h, seg), color, opts)
	end
end

local function floorPlate(k: Kit, ctx: any, th: any, rng: any, color: Color3, material: string, blob: Color3, blobMat: string?)
	k.fill(ctx, "ArenaFloor", HULL, F - 3.9, F, color, { collide = true, material = material })
	-- unregelmässige Flecken (grosse Scheibe mit zwei Lappen), gegen die leere Fläche
	local y = 0.02
	for _ = 1, 30 do
		local x, z, r = k.range(rng, -165, 165), k.range(rng, 96, 318), k.range(rng, 9, 19)
		if math.abs(x) + math.abs(z - CZ) * 0.6 < 205 then
			local c = color:Lerp(blob, k.range(rng, 0.35, 0.8))
			for j = 0, 2 do
				local a = k.range(rng, 0, TAU)
				local off = if j == 0 then 0 else r * 0.75
				y += 0.0007
				k.disc(ctx, "ArenaFloorBlob", x + math.cos(a) * off, z + math.sin(a) * off, r * (if j == 0 then 2 else 1.25), F - 0.5, F + y, c, { material = blobMat or material })
			end
		end
	end
	for _ = 1, 26 do
		local a = k.range(rng, 0, TAU)
		local x, z = math.cos(a) * k.range(rng, 128, 172), CZ + math.sin(a) * k.range(rng, 68, 108)
		local w = k.range(rng, 1.6, 4.6)
		k.part(ctx, "ArenaPebble", CF(x, F + w * 0.2, z) * ANG(k.range(rng, 0, 3), k.range(rng, 0, 3), k.range(rng, 0, 3)), V3(w, w * 0.8, w * 1.1), k.tone(th.rock, k.range(rng, -0.05, 0.15)), { material = "Slate" })
	end
	-- dunkler Streifen am Mauerfuss
	for i, p in HULL do
		local q = HULL[i % #HULL + 1]
		local d = (q - p).Unit
		local inward = V3(-d.Z, 0, d.X)
		local mid = (p + q) / 2 + inward * 4
		k.part(ctx, "ArenaFloorEdge", CFrame.lookAt(mid + V3(0, F + 0.06, 0), mid + V3(0, F + 0.06, 0) + d), V3(8, 0.12, (q - p).Magnitude - 2), k.tone(color, -0.16), { material = material })
	end
end

--- Stein-Material auf alle glatten Bau-Teile eines Ordners (Neon, Eis, Wasser usw. bleiben).
local STONE_NAMES = {
	PerchRock = true, PerchPlate = true, JumpStone = true, ArenaPadBase = true, ArenaPadRing = true, ArenaPadPost = true,
	TempleTier = true, TempleStep = true, TempleStairSide = true, ColumnBase = true, ColumnShaft = true, ColumnCap = true, RuinDrum = true, PoolRim = true,
	EggPlinth = true, VolcanoRock = true, VolcanoRim = true, LavaRim = true, LavaCrust = true, Basalt = true, MidDisc = true, FighterPad = true, PathSlab = true,
}
local function finish(folder: Instance, stoneMaterial: Enum.Material)
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and d.Material == Enum.Material.SmoothPlastic then
			if STONE_NAMES[d.Name] then
				d.Material = stoneMaterial
			elseif d.Name == "SnowMound" or d.Name == "SkullSnow" then
				d.Material = Enum.Material.Snow
			end
		end
	end
end

--- Mittelkreis mit Kralle, Kämpfer-Plätze und Linien.
local function battleMarks(k: Kit, ctx: any, th: any, base: Color3, line: Color3, glow: Color3)
	k.disc(ctx, "MidDisc", 0, CZ, 86, F, F + 0.14, k.tone(base, 0.1))
	ring(k, ctx, "MidRing", 0, CZ, 42, 2.2, F, 0.24, 28, line)
	ring(k, ctx, "MidRingGlow", 0, CZ, 37, 0.8, F, 0.26, 28, glow, neon())
	-- Drachenkralle: drei Krallen und Ballen
	for i = -1, 1 do
		local a = rad(i * 34)
		local dir = V3(math.sin(a), 0, -math.cos(a))
		local side = V3(math.cos(a), 0, math.sin(a))
		local c = V3(0, F + 0.22, CZ + 10)
		for j = 0, 3 do
			local p = c + dir * (9 + j * 6) + side * (j * j * 0.35 * (if i == 0 then 0 else i))
			k.part(ctx, "ClawMark", CFrame.lookAt(p, p + dir), V3(5.2 - j * 1.35, 0.16, 6.6), glow, neon(0.1))
		end
	end
	k.disc(ctx, "ClawPad", 0, CZ + 12, 15, F, F + 0.3, glow, neon(0.1))
	for _, sx in { -1, 1 } do
		local x = sx * 80
		k.disc(ctx, "FighterPad", x, CZ, 40, F, F + 0.16, k.tone(base, -0.08))
		ring(k, ctx, "FighterRing", x, CZ, 20, 1.4, F, 0.24, 20, line)
		for j = 0, 2 do
			local z0 = CZ
			k.part(ctx, "FighterArrow", CF(x - sx * (25 + j * 5), F + 0.14, z0) * ANG(0, rad(45), 0), V3(3.2, 0.12, 3.2), glow, neon())
		end
	end
end

--- Horst: Fels-Säule mit Nest, Landeplatz für einen Drachen. Rückgabe: Höhe der Oberkante.
local function perch(k: Kit, ctx: any, th: any, rng: any, x: number, z: number, h: number, rock: Color3, trim: Color3, eggs: { Color3 })
	local steps = 4
	for i = 0, steps - 1 do
		local y0 = F + h * i / steps
		local d = 18 - i * 1.6 + k.range(rng, -0.6, 0.6)
		k.part(ctx, "PerchRock", CF(x, y0 + h / steps / 2, z) * ANG(0, rad(i * 27 + 12), 0), V3(d, h / steps + 0.1, d), k.tone(rock, if i % 2 == 0 then 0.05 else -0.05), SOLID)
	end
	local top = F + h
	k.disc(ctx, "PerchPlate", x, z, 26, top - 1.4, top, k.tone(rock, 0.12), SOLID)
	ring(k, ctx, "PerchTrim", x, z, 12.6, 1, top - 1, 1.2, 14, trim, { material = "Neon" })
	k.nest(ctx, x, top, z, 5.4, th, rng, eggs, 2)
	return top
end

--- Sprung-Weg: Stufen-Spirale um einen Horst (Abstand 12, Höhe 3 je Stufe).
local function jumpPath(k: Kit, ctx: any, x: number, z: number, h: number, color: Color3, trim: Color3)
	local n = math.ceil(h / 3.2)
	for i = 1, n do
		local a = rad(-60 + i * 34)
		local y = F + i * h / n - 0.2
		local r = 21.5
		local px, pz = x + math.cos(a) * r, z + math.sin(a) * r
		k.disc(ctx, "JumpStone", px, pz, 8, y - 1.6, y, if i % 2 == 0 then color else k.tone(color, 0.08), SOLID)
		k.disc(ctx, "JumpStoneGlow", px, pz, 6.6, y - 2.1, y - 1.6, trim, neon())
	end
end

--- Platte, die beim Betreten versetzt (Auslöser und Text baut DragonArenaService zur Laufzeit).
local function pad(k: Kit, ctx: any, p: Vector3, stone: Color3, glow: Color3)
	k.disc(ctx, "ArenaPadBase", p.X, p.Z, 13, p.Y, p.Y + 0.5, stone, SOLID)
	k.disc(ctx, "ArenaPadGlow", p.X, p.Z, 10, p.Y + 0.5, p.Y + 0.7, glow, neon(0.1))
	ring(k, ctx, "ArenaPadRing", p.X, p.Z, 5.9, 0.9, p.Y + 0.5, 0.7, 14, k.tone(stone, 0.2))
	for i = 0, 3 do
		local a = rad(45 + i * 90)
		local x, z = p.X + math.cos(a) * 7.4, p.Z + math.sin(a) * 7.4
		k.rect(ctx, "ArenaPadPost", x - 0.6, x + 0.6, z - 0.6, z + 0.6, p.Y, p.Y + 3.4, k.tone(stone, -0.1), SOLID)
		k.part(ctx, "ArenaPadGem", CF(x, p.Y + 4.3, z) * ANG(rad(45), 0, rad(45)), V3(1.2, 1.2, 1.2), glow, neon())
	end
end

---------------------------------------------------------------------------
-- Wahrzeichen und Themen
---------------------------------------------------------------------------

local themes: { [string]: (k: Kit, ctx: any, th: any, rng: any) -> () } = {}

function themes.Tempel(k, ctx, th, rng)
	local stone = th.stone
	floorPlate(k, ctx, th, rng, k.tone(th.sand, -0.06), "Sand", th.sandAlt)
	battleMarks(k, ctx, th, th.sandAlt, th.gold, th.portal)
	-- Plattenweg vom Nord-Tor zum Tempel
	for i = 0, 24 do
		local z = 108 + i * 8.4
		if math.abs(z - CZ) > 46 and z < 300 then
			for j = -1, 1 do
				k.part(ctx, "PathSlab", CF(j * 7.4 + k.range(rng, -0.5, 0.5), F + 0.1, z) * ANG(0, k.range(rng, -0.06, 0.06), 0), V3(6.6, 0.3, 7.4), k.tone(th.stone, k.range(rng, -0.08, 0.08)))
			end
		end
	end
	-- Stufen-Tempel
	for i = 0, 5 do
		local hw, hd = 74 - i * 10, 33 - i * 4
		local y = F + i * 7
		k.rect(ctx, "TempleTier", -hw, hw, 341 - hd, 341 + hd, y, y + 7, k.tone(stone, if i % 2 == 0 then 0.02 else -0.06), SOLID)
		k.rect(ctx, "TempleTrim", -hw - 0.6, hw + 0.6, 341 - hd - 0.6, 341 + hd + 0.6, y + 5.6, y + 6.6, if i % 2 == 0 then th.gold else th.banner)
		for _, sx in { -1, 1 } do
			k.part(ctx, "TempleGem", CF(sx * hw * 0.62, y + 3, 341 - hd - 0.5) * ANG(0, 0, rad(45)), V3(2.6, 2.6, 1), if i % 2 == 0 then th.portal else th.gold, neon())
		end
	end
	for j = 0, 27 do
		k.rect(ctx, "TempleStep", -10, 10, 300 + j * 1.0, 331, F + j * 1.5, F + (j + 1) * 1.5, k.tone(stone, 0.14), SOLID)
	end
	for _, sx in { -1, 1 } do
		k.rect(ctx, "TempleStairSide", sx * 12 - 2, sx * 12 + 2, 297, 310, F, F + 9, k.tone(stone, -0.12), SOLID)
		k.brazier(ctx, sx * 12, F + 9, 302, 2, th)
		k.dragonStatue(ctx, CF(sx * 46, F + 14, 317) , 0.8, k.tone(th.statue, 0.05), th.gold, k.tone(stone, -0.1))
	end
	k.dragonStatue(ctx, CF(0, F + 42, 342), 2.1, th.gold, th.portal, k.tone(stone, -0.1))
	-- Säulenreihen, zum Teil zerbrochen
	for i = 0, 5 do
		for _, sx in { -1, 1 } do
			local broken = (i + (if sx > 0 then 1 else 0)) % 3 == 0
			local h = if broken then k.range(rng, 8, 14) else 26
			k.column(ctx, sx * 138, F, 160 + i * 26, h, 5, k.tone(stone, 0.1), SOLID)
			if broken then
				k.part(ctx, "RuinDrum", CF(sx * (146 + i), F + 2.3, 164 + i * 26) * ANG(0, k.range(rng, 0, 3), rad(90)) , V3(7, 4.6, 4.6), stone, { shape = "Cylinder", collide = true })
			end
		end
	end
	-- Wasserbecken
	for _, sx in { -1, 1 } do
		local x = sx * 172
		k.rect(ctx, "PoolRim", x - 19, x + 19, CZ - 34, CZ + 34, F, F + 1.2, k.tone(stone, -0.08), SOLID)
		k.rect(ctx, "PoolWater", x - 17, x + 17, CZ - 32, CZ + 32, F + 1.2, F + 1.5, th.water, { transparency = 0.15 })
		for i = 1, 5 do
			k.disc(ctx, "LilyPad", x + k.range(rng, -13, 13), CZ + k.range(rng, -27, 27), k.range(rng, 4, 7), F + 1.5, F + 1.75, if i % 2 == 0 then th.foliage else th.foliage2)
		end
	end
	for _, s in { { -100, 92 }, { 100, 92 }, { -182, 152 }, { 182, 152 }, { -96, 362 }, { 96, 362 }, { -112, 350 }, { 112, 350 } } do
		k.palm(ctx, s[1], F, s[2], k.range(rng, 26, 38), th, rng)
	end
end

function themes.Kristall(k, ctx, th, rng)
	floorPlate(k, ctx, th, rng, k.tone(th.plaza, -0.2), "Ground", k.tone(th.crystal2, -0.35))
	battleMarks(k, ctx, th, k.tone(th.plaza, -0.1), th.crystal, th.crystal2)
	-- leuchtende Adern im Boden (Zickzack von der Mitte zum Rand)
	for i = 1, 12 do
		local a = i / 12 * TAU + 0.13
		local prev: Vector3? = nil
		for j = 0, 5 do
			local r = 47 + j * 17
			local w = a + (if j % 2 == 0 then 0.07 else -0.07)
			local p = V3(math.cos(w) * r * 1.25, F + 0.1, CZ + math.sin(w) * r)
			if prev and math.abs(p.X) < 192 and p.Z > 80 and p.Z < 366 then
				k.part(ctx, "CrystalVein", CFrame.lookAt((prev + p) / 2, p), V3(1.3 - j * 0.15, 0.2, (p - prev).Magnitude + 0.5), if i % 2 == 0 then th.crystal else th.crystal2, neon())
			end
			prev = p
		end
	end
	-- riesiges Drachen-Ei im Kristall-Nest
	local ez = 336
	k.disc(ctx, "EggPlinth", 0, ez, 80, F, F + 3, k.tone(th.stone, -0.1), SOLID)
	k.disc(ctx, "EggPlinth", 0, ez, 68, F + 3, F + 6, th.stone, SOLID)
	ring(k, ctx, "EggPlinthGlow", 0, ez, 34.5, 1.2, F + 5, 1.3, 26, th.crystal, { material = "Neon" })
	local ec = V3(0, F + 44, ez)
	local shell = k.part(ctx, "GiantEgg", CF(ec), V3(58, 80, 58), k.tone(th.portal, -0.16), { collide = true })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = shell
	k.light(shell, th.crystal2, 60, 1.8)
	for i = 1, 44 do -- Schuppen auf der Schale
		local v = 1 - (i - 0.5) / 44 * 1.75
		local a = i * 2.39996
		local rr = math.sqrt(math.max(0, 1 - v * v))
		local n = V3(math.cos(a) * rr, v, math.sin(a) * rr)
		local p = V3(n.X * 29, n.Y * 40, n.Z * 29)
		local out = V3(n.X / 29, n.Y / 40, n.Z / 29).Unit
		local up = if math.abs(out.Y) > 0.97 then Vector3.xAxis else Vector3.yAxis
		k.part(ctx, "EggScale", CFrame.lookAt(ec + p, ec + p + out, up) * ANG(0, 0, rad(45)), V3(6, 6, 1.4), if i % 3 == 0 then th.crystal else k.tone(th.crystal2, -0.12), neon(0.05))
	end
	for i = 1, 11 do
		local a = i / 11 * TAU
		k.cluster(ctx, math.cos(a) * 36, F + 2, ez + math.sin(a) * 32, k.range(rng, 13, 21), th.crystal, th.crystal2, rng, { transparency = 0.08 }, 3)
	end
	-- Kristall-Felder an den Rändern
	for _, s in { { -184, 170 }, { 184, 170 }, { -186, 224 }, { 186, 224 }, { -184, 278 }, { 184, 278 }, { -112, 98 }, { 112, 98 }, { -92, 356 }, { 92, 356 } } do
		k.cluster(ctx, s[1], F - 0.5, s[2], k.range(rng, 22, 34), th.crystal, th.crystal2, rng, { transparency = 0.06 }, 5)
	end
	-- schwebende Splitter
	for i = 1, 12 do
		local a = i / 12 * TAU
		if math.abs(math.cos(a)) < 0.6 then
			continue -- Blick von der Glaswand und Wahrzeichen frei halten
		end
		k.crystal(ctx, CF(math.cos(a) * 150, F + k.range(rng, 26, 52), CZ + math.sin(a) * 105) * ANG(k.range(rng, -0.3, 0.3), a, k.range(rng, -0.3, 0.3)), k.range(rng, 2.4, 4), k.range(rng, 6, 10), if i % 2 == 0 then th.crystal else th.crystal2, neon(0.1), true)
	end
end

function themes.Feuer(k, ctx, th, rng)
	floorPlate(k, ctx, th, rng, th.sand, "Basalt", th.sandAlt)
	battleMarks(k, ctx, th, k.tone(th.sand, 0.06), th.gold, th.lava)
	-- Lava-Risse
	for i = 1, 11 do
		local a = i / 11 * TAU + 0.2
		local p = V3(math.cos(a) * 58, F + 0.1, CZ + math.sin(a) * 47)
		local dir = a
		for j = 1, 5 do
			dir += k.range(rng, -0.45, 0.45)
			local q = p + V3(math.cos(dir), 0, math.sin(dir)) * k.range(rng, 14, 22)
			if math.abs(q.X) > 190 or q.Z < 82 or q.Z > 366 then
				break
			end
			k.part(ctx, "LavaCrack", CFrame.lookAt((p + q) / 2, q), V3(2.4 - j * 0.3, 0.2, (q - p).Magnitude + 0.8), th.lava, neon())
			p = q
		end
	end
	-- Vulkan
	local vz = 336
	local tiers, th_ = 11, 6.4
	local function radius(i: number): number
		return 41 - i * 2.9 + (if i < 3 then (3 - i) * 0.6 else 0)
	end
	for i = 0, tiers - 1 do
		-- je Stufe zwei verdrehte Blöcke statt einer Scheibe: kantiger Fels
		for j = 0, 1 do
			k.part(ctx, "VolcanoRock", CF(0, F + (i + 0.5) * th_, vz) * ANG(0, rad(i * 13 + j * 45), 0), V3(radius(i) * 1.72, th_ + 0.1 - j * 0.6, radius(i) * 1.72), k.tone(th.rock, if i % 2 == 0 then 0.1 else 0.03), SOLID)
		end
	end
	local topY = F + tiers * th_
	k.disc(ctx, "VolcanoLava", 0, vz, 17, topY, topY + 0.8, th.lava, neon())
	ring(k, ctx, "VolcanoRim", 0, vz, 10, 4.4, topY - 1, 6, 10, k.tone(th.rock, 0.02), SOLID)
	local crater = k.part(ctx, "VolcanoHeart", CF(0, topY + 2, vz), V3(9, 9, 9), th.flameCore, { material = "Neon", shape = "Ball" })
	k.light(crater, th.lava, 60, 2.2)
	local fire = Instance.new("Fire")
	fire.Color, fire.SecondaryColor, fire.Size, fire.Heat = th.lava, th.flameCore, 30, 25
	fire.Parent = crater
	for _, deg in { -90, -138, -42, 178, 2 } do
		local wob = 0
		for i = 0, tiers - 1 do
			wob += k.range(rng, -0.05, 0.05)
			local a = rad(deg) + wob
			local r0 = radius(i) * 1.02
			k.part(ctx, "VolcanoStream", CF(math.cos(a) * r0, F + (i + 0.5) * th_, vz + math.sin(a) * r0) * ANG(0, -a, 0), V3(3.4, th_ + 0.4, 8 - i * 0.4), th.lava, neon())
			k.part(ctx, "VolcanoStream", CF(math.cos(a) * (r0 - 3), F + (i + 1) * th_ + 0.2, vz + math.sin(a) * (r0 - 3)) * ANG(0, -a, 0), V3(7.4, 0.5, 7.4 - i * 0.4), th.lava, neon())
		end
		local a = rad(deg)
		if deg < 0 then
			k.disc(ctx, "LavaPuddle", math.cos(a) * 47, vz + math.sin(a) * 44, 15, F, F + 0.35, th.lava, neon())
		end
	end
	-- Lavabecken
	for _, sx in { -1, 1 } do
		local x = sx * 174
		k.rect(ctx, "LavaRim", x - 18, x + 18, CZ - 36, CZ + 36, F, F + 1.4, k.tone(th.rock, 0.1), SOLID)
		local pool = k.rect(ctx, "LavaPool", x - 15.5, x + 15.5, CZ - 33.5, CZ + 33.5, F + 1.4, F + 1.7, th.lava, neon())
		k.light(pool, th.lava, 45, 1.4)
		for _ = 1, 6 do
			k.part(ctx, "LavaCrust", CF(x + k.range(rng, -12, 12), F + 1.75, CZ + k.range(rng, -29, 29)) * ANG(0, k.range(rng, 0, 3), 0), V3(k.range(rng, 4, 9), 0.3, k.range(rng, 3, 7)), k.tone(th.rock, -0.02))
		end
	end
	-- Basalt-Säulen und Feuerschalen
	for _, s in { { -108, 98 }, { 108, 98 }, { -186, 166 }, { 186, 166 }, { -98, 358 }, { 98, 358 }, { -186, 282 }, { 186, 282 } } do
		for _ = 1, 5 do
			local w = k.range(rng, 6, 10)
			k.part(ctx, "Basalt", CF(s[1] + k.range(rng, -7, 7), F + 6, s[2] + k.range(rng, -7, 7)) * ANG(0, k.range(rng, 0, 1.5), 0), V3(w, k.range(rng, 16, 46), w), k.tone(th.crystal, k.range(rng, 0, 0.12)), SOLID)
		end
	end
	for _, s in { { -60, 128 }, { 60, 128 }, { -60, 300 }, { 60, 300 } } do
		k.brazier(ctx, s[1], F, s[2], 3, th)
	end
end

function themes.Eis(k, ctx, th, rng)
	floorPlate(k, ctx, th, rng, Color3.fromHex("#DCE9F5"), "Snow", Color3.fromHex("#9FCBE8"), "Ice")
	-- gefrorener See
	k.disc(ctx, "FrozenLake", 0, CZ, 98, F, F + 0.1, th.ice, { material = "Ice" })
	battleMarks(k, ctx, th, th.sandAlt, WHITE, th.portal)
	for i = 1, 10 do
		local a = i / 10 * TAU + 0.3
		local p = V3(math.cos(a) * 47, F + 0.1, CZ + math.sin(a) * 46)
		local dir = a
		for j = 1, 4 do
			dir += k.range(rng, -0.5, 0.5)
			local q = p + V3(math.cos(dir), 0, math.sin(dir)) * k.range(rng, 10, 19)
			if math.abs(q.X) > 188 or q.Z < 84 or q.Z > 310 then
				break
			end
			k.part(ctx, "IceCrack", CFrame.lookAt((p + q) / 2, q), V3(1.8 - j * 0.3, 0.2, (q - p).Magnitude + 0.5), th.accent, neon(0.1))
			p = q
		end
	end
	-- Riesen-Drachenskelett (Rückgrat entlang X, Rippen-Bögen zum Durchlaufen)
	local bone = Color3.fromHex("#EFE3C4")
	local boneDark = k.tone(bone, -0.14)
	local z0 = 330
	local S = 1.5
	local function spineY(x: number): number
		return F + 43 + 7 * math.cos(x / 50)
	end
	for i = 0, 22 do
		local x = -105 + i * 9.6
		local y = if x > 69 then spineY(69) - (x - 69) * 1.15 else spineY(x)
		local s = if x > 69 then 7.8 - (x - 69) * 0.13 elseif x < -69 then 7.5 else 9.3
		if y > F then
			k.part(ctx, "SkeletonSpine", CF(x, y, z0) * ANG(0, 0, rad(if i % 2 == 0 then 5 else -5)), V3(8.1, s, s), if i % 2 == 0 then bone else boneDark, SOLID)
			k.part(ctx, "SkeletonSpike", CF(x, y + s / 2 + 2.4, z0), V3(2.2, 5.4, 4.6), boneDark, { shape = "Wedge" })
		end
	end
	for i = 0, 7 do
		local x = -57 + i * 16.5
		local R = 25 + 6 * math.sin(i / 7 * math.pi)
		for _, sz in { -1, 1 } do
			local prev = V3(x, spineY(x) - 1, z0)
			for j = 1, 6 do
				local a = j / 6 * rad(122)
				local p = V3(x + j * 0.7, math.max(F - 1.5, spineY(x) - 1 - (1 - math.cos(a)) * 31), z0 + sz * math.sin(a) * R)
				k.beam(ctx, "SkeletonRib", prev, p + (p - prev).Unit * 0.9, 4.4 - j * 0.35, if j % 2 == 0 then bone else boneDark, SOLID)
				prev = p
			end
		end
	end
	-- Schädel (Blick in die Arena)
	local head = CF(-128, F + 24, z0 - 10) * ANG(0, rad(-38), 0) * ANG(0, 0, rad(-8))
	local function h(x: number, y: number, z: number): CFrame
		return head * CF(x * S, y * S, z * S)
	end
	k.part(ctx, "SkullTop", head, V3(17, 12, 15) * S, bone, SOLID)
	k.part(ctx, "SkullSnout", h(-13, -2, 0), V3(14, 7, 10) * S, bone, SOLID)
	k.part(ctx, "SkullJaw", h(-9, -10, 0) * ANG(0, 0, rad(13)), V3(22, 3, 10) * S, boneDark, SOLID)
	for _, sz in { -1, 1 } do
		k.part(ctx, "SkullEye", h(-4.5, 1.6, sz * 6.6), V3(6, 6, 6) * S, k.tone(bone, -0.75), { shape = "Ball" })
		local eye = k.part(ctx, "SkullEyeGlow", h(-5.4, 1.6, sz * 8.6), V3(3, 3, 3) * S, k.tone(th.portal, -0.1), { shape = "Ball", material = "Neon" })
		k.light(eye, th.portal, 30, 1.8)
		k.part(ctx, "SkullNostril", h(-18.5, 0.2, sz * 2.6), V3(3.4, 1.8, 1.8) * S, k.tone(bone, -0.75))
		k.beam(ctx, "SkullHorn", h(6, 5, sz * 5).Position, h(17, 14, sz * 9).Position, 4.6, boneDark)
		k.beam(ctx, "SkullHorn", h(16, 13, sz * 8.6).Position, h(22, 24, sz * 10).Position, 2.9, bone)
		for t = 0, 4 do
			local p = h(-19 + t * 3, -5, sz * 4.2).Position
			k.spike(ctx, "SkullTooth", p.X, p.Y, p.Z, 2.6, 6, 0, WHITE)
		end
	end
	for t = 0, 3 do -- Hals
		k.part(ctx, "SkeletonSpine", CF(-122 + t * 6, F + 30 + t * 3.4, z0 - 6 + t * 1.6), V3(6.4, 7.6, 7.6), if t % 2 == 0 then boneDark else bone, SOLID)
	end
	k.part(ctx, "SkullSnow", h(1, 6.3, 0), V3(13, 1, 12) * S, WHITE)
	-- Schneehaufen, Eiszacken, Tannen
	for i = 1, 22 do
		local a = i / 22 * TAU
		local x, z = math.cos(a) * 178, CZ + math.sin(a) * 128
		if z > 84 and z < 316 and math.abs(x) > 60 then
			k.part(ctx, "SnowMound", CF(x, F + 0.6, z) * ANG(0, k.range(rng, 0, 3), 0), V3(k.range(rng, 12, 22), k.range(rng, 2, 4.5), k.range(rng, 9, 16)), WHITE)
		end
	end
	for _, s in { { -112, 100 }, { 112, 100 }, { -186, 190 }, { 186, 190 }, { -188, 252 }, { 188, 252 } } do
		k.cluster(ctx, s[1], F - 0.5, s[2], k.range(rng, 20, 30), th.crystal, th.accent, rng, { material = "Ice", transparency = 0.08 }, 5)
	end
	for _, s in { { -184, 160 }, { 184, 160 }, { -80, 88 }, { 84, 86 }, { 128, 362 }, { 112, 368 } } do
		k.pine(ctx, s[1], F, s[2], k.range(rng, 28, 40), th, true)
	end
end

--- Farben der Horste je Thema: Fels, Leuchtrand, Eier.
local function perchLook(id: string, th: any): (Color3, Color3, { Color3 })
	if id == "Tempel" then
		return th.stone, th.gold, { th.banner, th.gold }
	elseif id == "Kristall" then
		return th.stone, th.crystal, { th.crystal2, th.crystal }
	elseif id == "Feuer" then
		return th.rock, th.lava, { th.banner, th.gold }
	end
	return th.stone, th.accent, { th.portal, WHITE }
end

---------------------------------------------------------------------------
-- Bau
---------------------------------------------------------------------------

--- Baut den Boden eines Sets neu. Rückgabe: Teilezahl.
function Builder.build(setId: string): number
	local skyBuilder = require(script.Parent.Parent:WaitForChild("SkyWorldBuilder") :: ModuleScript) :: any
	local k = skyBuilder.kit()
	local root = Workspace:FindFirstChild(k.M.Sky.folderName)
	local folder = root and root:FindFirstChild(setId)
	local arena = folder and folder:FindFirstChild("Arena")
	if folder == nil or arena == nil then
		warn(`[DragonArena] Set {setId} fehlt.`)
		return 0
	end
	local origin = folder:GetAttribute("Origin") :: Vector3
	local th = k.M.Sky.themes[setId]
	local out = Instance.new("Folder")
	out.Name = "Boden"
	local counter = { n = 0 }
	local ctx = k.M.Blocks.new(out, CF(origin), counter)
	local rng = k.M.Util.rng(7310 + #setId * 17)
	themes[setId](k, ctx, th, rng)
	task.wait()
	local rock, trim, eggs = perchLook(setId, th)
	perch(k, ctx, th, rng, if setId == "Eis" then -172 else -152, if setId == "Eis" then 262 else 300, 34, rock, trim, eggs)
	perch(k, ctx, th, rng, 152, 300, 46, rock, trim, eggs)
	perch(k, ctx, th, rng, -150, 140, 30, rock, trim, eggs)
	perch(k, ctx, th, rng, 150, 140, 42, rock, trim, eggs)
	jumpPath(k, ctx, 152, 300, 46, k.tone(rock, 0.1), trim)
	pad(k, ctx, Builder.LOBBY_PAD, th.stone, th.portal)
	pad(k, ctx, Builder.ARENA_PAD, th.stone, th.portal)
	finish(out, if setId == "Feuer" then Enum.Material.Basalt elseif setId == "Eis" then Enum.Material.Slate else Enum.Material.Rock)
	local old = arena:FindFirstChild("Boden")
	if old then
		old:Destroy()
	end
	out:SetAttribute("PartCount", counter.n)
	out.Parent = arena
	-- einfache Klotz-Bäume (k.palm, k.pine) durch die Baumvorlagen ersetzen
	local okTrees, errTrees = pcall(function()
		local trees = script.Parent.Parent.SkyWorldBuilder:FindFirstChild("SkyTrees")
		if trees then
			(require(trees :: ModuleScript) :: any).apply(folder, setId, k)
		end
	end)
	if not okTrees then
		warn(`[DragonArena] {setId}/Bäume fehlgeschlagen: {errTrees}`)
	end
	return counter.n
end

function Builder.buildAll(): { [string]: number }
	local result = {}
	for id in themes do
		result[id] = Builder.build(id)
		task.wait()
	end
	return result
end

return Builder
