--!strict
--[[
	LobbyDetail/Tribune – Eier-Tribüne, Design B "In den Berg gehauen" (09.12.2026, ersetzt die Stein-Tribüne mit
	Rückwand, Brüstungen und Fahnen; die Seiten sind jetzt Fels).

	Die Tribüne ist aus einer Felswand gehauen: 4 Stufen (= 4 Zeitalter, unten Trias, oben Eiszeit) als
	Felsterrassen, alle Kanten Kreisbögen um Map.lobby.tribune.center, die Seiten laufen strahlenförmig nach
	aussen. Die Stufen werden nach oben tiefer und höher (Map.lobby.tribune depths, rise je Stufe), weil die Eier
	nach hinten grösser werden (Map.eggs.disc). Die Felswand hinter und neben der Tribüne ist Terrain
	(LandDetail/Massif: Höhenfeld und Felsbänder, Werte MapLook/Land.luau massif); hier stehen nur Teile:
	  Vorplatz    Boden zwischen Platz-Hinterkante und Stufe 1 ("Forecourt")
	  Stufen      je Bogen-Stück Fels-Körper ("Tier<k>", Vorderkante versetzt) und Deckplatte ("TierDeck<k>",
	              Überstand je Stück), Felsbrocken an der Kante ("TierRock", ohne Kollision)
	  Treppen     in den beiden Gängen je Stufe eine Treppe ("Stair<k>", Tritt höchstens 1 hoch, stepDepth tief,
	              so viele Tritte wie die Stufe hoch ist), Podest = Vorderteil der Stufe
	  Felsrippen  links und rechts jeder Treppe Sockel und Keil ("RibBase", "RibSlope"), innen eine Goldleiste
	              ("RibGold", Rahmen der Spezial-Eier), aussen das Stufen-Schild ("TierSign", Name des Zeitalters)
	  Mitte       Kristalle neben den Spezial-Eiern der Stufen 1-3 ("Crystal"), oben die Grotte in der Felswand:
	              Boden, dunkle Rückwand, Pfeiler, Zwickel, runder Bogen aus 5 Steinen mit Goldleiste, Dach,
	              Kristalle, grosses Schild "Dino-Eier" ("ShopSign", MeshSlot "TribuneSign")
	  Links       Stollen ("MineHole", "MineBeam") mit Gold-Brocken ("GoldOre") auf der glatten Felsfläche
	              (Land.massif.strata.cutFaces), Gold in den Stufen-Wänden zwischen den Münzen-Eiern
	  Rechts      Skelett aus Knochen ("FossilBone", "FossilEye") auf der glatten Felsfläche, je Stufe Knochen
	              ("DigBone"), Bernstein ("Amber") und Rippen in der Stufen-Wand ("WallRib")
	  Grenze      unsichtbare Wand über den Seiten ("TribuneBoundary")
	Die Eier baut LobbyDetail/EggDisplays (Station EggShop, LobbyDetail/Stations).
	Zufall: Massif.hash01 (gleich wie Python). Masse: Config/Map.luau lobby.tribune und eggs, Lage:
	Map.getLayout().tribune, Grotte: MapLook/Land.luau massif.grotto. Aussehen: Config/MapLook/Lobby.luau tribune.
	Python-Port: tools/mapview/detail_lobby.py (tribune). Wer hier etwas ändert, ändert es dort mit.
	STUDIO-TEST: Treppen ohne Springen begehbar (Tritt 1 hoch), Felsrippen nicht besteigbar, Grenze dicht.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Parent.Contracts)
local Kit = require(script.Parent.Kit)
local Massif = require(script.Parent.Parent.LandDetail.Massif)

local Land =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("MapLook"):WaitForChild("Land") :: ModuleScript) :: any

local Look = Kit.Look
local WHITE = Kit.WHITE
local BLACK = Kit.BLACK
local NEON = Kit.NEON

local Tribune = {}

local V3 = Vector3.new

--- Leitfarbe des Zeitalters einer Stufe (Theme ageColor, Ersatz Akzent).
function Tribune.ageColor(rc: Contracts.RegionCtx, ageId: string): Color3
	local theme = rc.config.getTheme(ageId)
	local value = theme and theme.ageColor
	return if typeof(value) == "Color3" then value else Look.colors.accent
end

--- Ganzzahl wie Python int() (Richtung 0).
local function trunc(x: number): number
	return if x >= 0 then math.floor(x) else math.ceil(x)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

function Tribune.build(rc: Contracts.RegionCtx, st: Kit.Style, parent: Instance)
	local cfg = rc.config
	local tr = cfg.lobby.tribune
	local T = rc.layout.tribune
	local lt = Look.tribune
	local col, mat = st.col, st.mat
	local ctx = Blocks.sub(rc.blocks, parent)
	local cx, cz = T.center.x, T.center.z
	local theta = T.halfAngle
	local n = math.max(1, math.floor(tr.segments))
	local floorY = -cfg.lobby.floorThickness
	local ages = cfg.ages
	local hd = -T.plazaZ
	local theme = rc.theme or {}
	local rock: Color3 = if typeof(theme.rock) == "Color3" then theme.rock else col.stoneDark
	local rockMat = mat.rock
	local riser = col.stone:Lerp(rock, 0.45)
	local deckCol = col.plaza:Lerp(col.stone, 0.32)
	local stairCol = col.plaza:Lerp(col.stone, 0.18)
	local gold = col.gold
	local metal = mat.metal
	local nTiers = #T.tiers

	--- Zufall 0..1 wie Python rnd(a, b, c) = hash01(a * 31 + b, c, 9137).
	local function rnd(a: number, b: number, c: number?): number
		return Massif.hash01(trunc(a) * 31 + trunc(b), if c then trunc(c) else 0, 9137)
	end
	--- Rahmen auf dem Strahl `angle` im Abstand r, Höhe y: lokal -Z zeigt zur Bogen-Mitte, X entlang des Bogens.
	local function frame(angle: number, r: number, y: number): CFrame
		return CFrame.new(cx + math.sin(angle) * r, y, cz - math.cos(angle) * r) * CFrame.Angles(0, math.pi - angle, 0)
	end
	local function at(angle: number, r: number, y: number): Vector3
		return V3(cx + math.sin(angle) * r, y, cz - math.cos(angle) * r)
	end
	--- Bogen-Stück zwischen den Winkeln a0, a1 und den Radien r0, r1, Höhe y0..y1 (Länge = Sehne aussen + Überlappung).
	local function arcPiece(name: string, a0: number, a1: number, r0: number, r1: number, y0: number, y1: number, color: Color3, opts: Blocks.Opts): BasePart?
		if y1 - y0 <= 0.01 or r1 - r0 <= 0.01 then
			return nil
		end
		local length = 2 * r1 * math.sin((a1 - a0) / 2) + 0.2
		return Blocks.part(ctx, name, frame((a0 + a1) / 2, (r0 + r1) / 2, (y0 + y1) / 2), V3(length, y1 - y0, r1 - r0), color, opts)
	end
	local function ageOf(k: number): any
		return ages[k]
	end

	local sd = tr.stepDepth
	local sw = tr.stairWidth
	local ah = T.aisleHalf
	--- Treppe hinauf auf `tier`: Anzahl Tritte (je höchstens 1 hoch), Tritt-Höhe, Lauf-Länge.
	local function stairOf(tier: any): (number, number, number)
		local steps = math.max(1, math.ceil(tier.rise - 1e-6))
		return steps, tier.rise / steps, steps * sd
	end
	local function inAisle(angle: number, r: number, pad: number): boolean
		for _, a in T.aisles do
			if math.abs(angle - a) * r < (2 * r * math.sin(ah)) / 2 + pad then
				return true
			end
		end
		return false
	end

	-- Vorplatz: Boden zwischen Platz-Hinterkante und Stufe 1 (knapp über dem Platz-Rand)
	local rFirst = T.tiers[1].front
	for i = 0, n - 1 do
		local a0 = -theta + i * 2 * theta / n
		local a1 = a0 + 2 * theta / n
		local rIn = math.min((cz + hd) / math.cos(a0), (cz + hd) / math.cos(a1)) - 0.6
		if rIn < rFirst then
			arcPiece("Forecourt", a0, a1, rIn, rFirst + 0.2, floorY, 0.15, deckCol, Kit.solid(mat.stone, { shadow = false }))
		end
	end

	-- Felsterrassen: Fels-Körper (Vorderkante je Stück versetzt) und Deckplatte (Überstand je Stück)
	local deck = lt.deck
	local ch = lt.chunks
	for k, tier in T.tiers do
		for i = 0, n - 1 do
			local a0 = -theta + i * 2 * theta / n
			local a1 = a0 + 2 * theta / n
			local jf = lerp(lt.edge[1], lt.edge[2], rnd(k, i, 1))
			local ov = lerp(lt.overhang[1], lt.overhang[2], rnd(k, i, 2))
			local body = riser:Lerp(rock, 0.25 * rnd(k, i, 3))
			arcPiece("Tier" .. k, a0, a1, tier.front + jf, tier.back, floorY, tier.top - deck, body, Kit.solid(rockMat))
			arcPiece("TierDeck" .. k, a0, a1, tier.front - ov, tier.back, tier.top - deck, tier.top, deckCol, Kit.solid(mat.stone, { shadow = false }))
		end
		-- Felsbrocken an der Kante (nicht vor den Treppen)
		for j = 0, ch.perTier - 1 do
			local ang = -theta + (j + 0.5 + (rnd(k, j, 4) - 0.5) * 0.7) * 2 * theta / ch.perTier
			if not inAisle(ang, tier.front, 6) then
				local size = lerp(ch.size[1], ch.size[2], rnd(k, j, 5))
				local out = lerp(ch.out[1], ch.out[2], rnd(k, j, 6))
				local y = tier.top - deck - size * 0.5 - rnd(k, j, 7) * 2.5
				local cf = frame(ang, tier.front + size / 2 - out, y)
					* CFrame.Angles(math.rad((rnd(k, j, 8) - 0.5) * 30), math.rad(rnd(k, j, 9) * 90), math.rad((rnd(k, j, 10) - 0.5) * 30))
				Blocks.part(ctx, "TierRock", cf, V3(size, size * 0.8, size * 0.9), rock:Lerp(BLACK, 0.12 * rnd(k, j, 11)), Kit.deco(rockMat))
			end
		end
	end

	-- Treppen in den Felsrippen: je Stufe eine Treppe vor ihrer Vorderkante (Stufe 1: auf dem Vorplatz)
	for k, tier in T.tiers do
		local base = tier.base
		local steps, stepH = stairOf(tier)
		for _, angle in T.aisles do
			for s = 1, steps do
				local r0 = tier.front - (steps - s + 1) * sd
				Blocks.part(
					ctx,
					"Stair" .. k,
					frame(angle, (r0 + tier.front) / 2, (base + base + s * stepH) / 2),
					V3(sw, s * stepH, tier.front - r0),
					stairCol,
					Kit.solid(mat.stone, { shadow = false })
				)
			end
		end
	end

	-- Felsrippen: Wange links und rechts jeder Treppe (Sockel + Keil), Goldleiste innen (Rahmen der Spezial-Eier),
	-- Stufen-Schild auf der äusseren Wange
	local chk = lt.cheek
	local gs = lt.goldStrip
	local ts = lt.tierSign
	for k, tier in T.tiers do
		local base = tier.base
		local _, _, run = stairOf(tier)
		local r1 = tier.front
		local r0 = r1 - run
		local rm = (r0 + r1) / 2
		local cw = r0 * math.sin(ah) - sw / 2
		local riseTop = tier.rise + chk.above
		local age = ageOf(k)
		local ageCol = Tribune.ageColor(rc, if age then age.id else "")
		for _, angle in T.aisles do
			local inner = if angle < 0 then -1 else 1
			for _, side in { -1, 1 } do
				local lat = side * (sw / 2 + cw / 2)
				local body = rock:Lerp(riser, 0.3 + 0.3 * rnd(k, trunc(angle * 100), side + 5))
				Blocks.part(ctx, "RibBase", frame(angle, rm, base + chk.base / 2) * CFrame.new(lat, 0, 0), V3(cw, chk.base, run + 0.4), body, Kit.solid(rockMat))
				Blocks.part(
					ctx,
					"RibSlope",
					frame(angle, rm, base + chk.base + riseTop / 2) * CFrame.new(lat, 0, 0),
					V3(cw, riseTop, run + 0.4),
					body,
					Kit.solid(rockMat, { wedge = true })
				)
				if side == inner then
					local li = side * (sw / 2 + cw - gs[1] / 2 + 0.05)
					local p0 = (frame(angle, r0, base + chk.base + gs[2] / 2) * CFrame.new(li, 0, 0)).Position
					local p1 = (frame(angle, r1, base + chk.base + riseTop + gs[2] / 2) * CFrame.new(li, 0, 0)).Position
					Kit.beam(ctx, "RibGold", p0, p1, gs[1], gs[2], gold, Kit.deco(metal))
				else
					local sign = Blocks.sign(
						ctx,
						"TierSign",
						frame(angle, r0 - 0.25, base + chk.base - ts[2] / 2 - 0.6) * CFrame.new(lat, 0, 0),
						V3(math.min(ts[1], cw + 2), ts[2], 0.3),
						ageCol,
						{ Kit.line(if age then age.name else ("Stufe " .. k), WHITE, nil, "LuckiestGuy") },
						WHITE,
						30
					)
					Kit.decoSign(sign)
				end
			end
		end
	end

	-- Kristalle am Spezial-Ei (beide Seiten, an den Rippen), nicht auf der obersten Stufe (dort die Grotte)
	local cr = lt.crystals
	local eg = cfg.eggs
	for k, tier in T.tiers do
		local s7 = T.slots[k][eg.specialSlot]
		if s7 and k < nTiers then
			local a0, a1 = s7.span[1], s7.span[2]
			for _, side in { -1, 1 } do
				local edgeA = if side > 0 then a1 else a0
				for j = 0, cr.count - 1 do
					local r = s7.radius - 2 + j * 2.6
					local latIn = 1.2 + (j % 2) * 1.1
					local ang = edgeA - side * latIn / r
					local hgt = lerp(cr.height[1], cr.height[2], rnd(k, j + side * 7, 12)) * s7.scale
					local ccol: Color3 = cr.colors[((k + j) % #cr.colors) + 1]
					local cf = CFrame.new(at(ang, r, tier.top + hgt * 0.35))
						* CFrame.Angles(0, math.rad(rnd(k, j, 13) * 180), 0)
						* CFrame.Angles(math.rad((rnd(k, j, 14) - 0.5) * 40), 0, math.rad(side * -18 - 8 * (j % 2)))
					Blocks.part(ctx, "Crystal", cf, V3(cr.width, hgt, cr.width), ccol, Kit.deco(NEON))
				end
			end
		end
	end

	-- Grotte in der Felswand (oberste Stufe, Mitte): Boden, dunkle Rückwand, Pfeiler, Zwickel, Bogen, Dach,
	-- Goldrahmen, Kristalle, Schild "Dino-Eier"
	local g = lt.grotto
	local grotto = (Land.massif and Land.massif.grotto) or { 30, 26 }
	local gw, gd = grotto[1], grotto[2]
	local top = T.top
	local rb = T.back
	local rg = rb + gd / 2
	Blocks.part(ctx, "GrottoFloor", frame(0, rg + 0.5, (floorY + top) / 2), V3(gw + 2, top - floorY, gd + 1), deckCol, Kit.solid(mat.stone))
	Blocks.part(ctx, "GrottoBack", frame(0, rb + gd + 2, top + g.crown / 2 + 2), V3(gw + 8, g.crown + 4, 4), rock:Lerp(BLACK, 0.55), Kit.solid(rockMat))
	local pw = g.pillar
	for _, side in { -1, 1 } do
		local lx = side * (gw / 2 + pw / 2 - 1)
		Blocks.part(ctx, "GrottoPillar", frame(0, rb + gd / 2, top + g.spring / 2) * CFrame.new(lx, 0, 0), V3(pw, g.spring, gd + 4), rock, Kit.solid(rockMat))
		-- Zwickel über dem Pfeiler (hinter dem Bogen)
		Blocks.part(
			ctx,
			"GrottoSpandrel",
			frame(0, rb + 2.5, top + (g.spring + g.crown) / 2) * CFrame.new(side * (gw / 2 + pw / 2 - 3), 0, 0),
			V3(pw + 6, g.crown - g.spring + 1, 5),
			rock,
			Kit.solid(rockMat)
		)
		-- Goldrahmen an der Pfeiler-Kante
		Blocks.part(
			ctx,
			"GrottoGold",
			frame(0, rb - 1.1, top + g.spring / 2) * CFrame.new(side * (gw / 2 - 1 + g.frame / 2), 0, 0),
			V3(g.frame, g.spring, g.frame),
			gold,
			Kit.deco(metal)
		)
	end
	-- Runder Bogen aus 5 Steinen mit Goldleiste innen (Halb-Ellipse vom Kämpfer zum Scheitel)
	local ax, ay = gw / 2 - 1, g.crown - g.spring
	local nSeg = 5
	local archT = 4.5
	for i = 0, nSeg - 1 do
		local t0, t1 = math.pi * i / nSeg, math.pi * (i + 1) / nSeg
		local p0x, p0y = -math.cos(t0) * ax, g.spring + math.sin(t0) * ay
		local p1x, p1y = -math.cos(t1) * ax, g.spring + math.sin(t1) * ay
		local tm = (t0 + t1) / 2
		local nx, ny = -math.cos(tm) / ax, math.sin(tm) / ay
		local ln = math.sqrt(nx * nx + ny * ny)
		nx, ny = nx / ln, ny / ln
		local seg = math.sqrt((p1x - p0x) ^ 2 + (p1y - p0y) ^ 2)
		local ang = math.atan2(p1y - p0y, p1x - p0x)
		local mx, my = (p0x + p1x) / 2, (p0y + p1y) / 2
		local vf = frame(0, rb - 0.2, top) * CFrame.new(-(mx + nx * archT / 2), my + ny * archT / 2, 0) * CFrame.Angles(0, 0, -ang)
		Blocks.part(ctx, "GrottoArch", vf, V3(seg + 0.8, archT, 5), rock:Lerp(WHITE, 0.08), Kit.solid(rockMat))
		local gf = frame(0, rb - 2.9, top) * CFrame.new(-(mx + nx * 0.4), my + ny * 0.4, 0) * CFrame.Angles(0, 0, -ang)
		Blocks.part(ctx, "GrottoGold", gf, V3(seg + 0.4, g.frame, g.frame), gold, Kit.deco(metal))
	end
	Blocks.part(ctx, "GrottoRoof", frame(0, rb + gd / 2 + 1, top + g.crown + 3.5), V3(gw + 2 * pw + 6, 9, gd + 10), rock, Kit.solid(rockMat))
	for j = 0, g.crystals - 1 do
		local side = if j % 2 == 0 then -1 else 1
		local lx = side * (gw / 2 - 2.5 - rnd(j, 1, 15) * 3)
		local r = rb + 6 + rnd(j, 2, 16) * (gd - 9)
		local hgt = 5 + rnd(j, 3, 17) * 8
		local y = top + (if j < 6 then hgt * 0.35 else g.spring - 2)
		local tilt = if j < 6 then side * -22 else 160 + side * 15
		local cf = frame(0, r, y) * CFrame.new(lx, 0, 0) * CFrame.Angles(math.rad((rnd(j, 4, 18) - 0.5) * 30), 0, math.rad(tilt))
		Blocks.part(ctx, "GrottoCrystal", cf, V3(cr.width * 1.3, hgt, cr.width * 1.3), cr.colors[(j % #cr.colors) + 1], Kit.deco(NEON))
	end
	local sg = lt.sign
	local sy = top + g.crown + 7 + lt.signLift + sg[2] / 2
	Blocks.part(ctx, "SignBack", frame(0, rb - 2.6, sy), V3(sg[1] + 2, sg[2] + 2, 0.6), col.metalDark, Kit.deco(mat.metal))
	local shopSign = Blocks.sign(
		ctx,
		"ShopSign",
		frame(0, rb - 3.2, sy),
		V3(sg[1], sg[2], sg[3]),
		cfg.stationColors.Shop,
		{ Kit.line(Look.text.shopSign, WHITE, nil, "LuckiestGuy") },
		WHITE,
		20
	)
	Kit.slot(shopSign, "TribuneSign")

	-- Glatte Fels-Flächen in der Felswand (Land.massif.strata.cutFaces): links Stollen mit Gold-Adern, rechts
	-- Ausgrabung mit Skelett
	local lastRow = T.slots[nTiers]
	local function wingAngle(a: number, b: number): number
		return (lastRow[a].angle + lastRow[b].angle) / 2
	end
	local aCoin = wingAngle(2, 3)
	local aFos = wingAngle(5, 6)
	local faceW = lt.oreField[1]

	-- Stollen: dunkle Öffnung, Holzrahmen, Gold-Brocken
	local mw, mh = lt.mine[1], lt.mine[2]
	local mf = frame(aCoin, rb - 0.2, top)
	Blocks.part(ctx, "MineHole", mf * CFrame.new(0, mh / 2, 0.3), V3(mw, mh, 1), Color3.fromRGB(18, 14, 12), Kit.deco(Enum.Material.SmoothPlastic))
	for _, side in { -1, 1 } do
		Blocks.part(ctx, "MineBeam", mf * CFrame.new(side * (mw / 2 + 0.6), mh / 2, -0.4), V3(1.4, mh + 0.6, 1.4), col.woodDark, Kit.solid(mat.wood))
	end
	Blocks.part(ctx, "MineBeam", mf * CFrame.new(0, mh + 0.9, -0.4), V3(mw + 4, 1.6, 1.8), col.woodDark, Kit.solid(mat.wood))
	local ore: Color3 = lt.ore
	for j = 0, 8 do
		local u = (rnd(j, 5, 19) - 0.5) * (faceW - 8)
		local v = mh + 4 + rnd(j, 6, 20) * (lt.oreField[2] - mh - 12)
		if not (math.abs(u) < mw / 2 + 2 and v < mh + 4) then
			local s = 1.4 + rnd(j, 7, 21) * 1.8
			local cf = mf * CFrame.new(u, v, -0.2) * CFrame.Angles(rnd(j, 8, 22) * 3, rnd(j, 9, 23) * 3, 0)
			Blocks.part(ctx, "GoldOre", cf, V3(s, s * 0.8, s), ore, Kit.deco(metal))
		end
	end

	-- Skelett (Seitenansicht, Kopf zur Mitte) auf der Ausgrabungs-Fläche, Knochen halb im Fels
	local bone: Color3 = lt.bone
	local sf = frame(aFos, rb - 0.4, top + 15)
	local S = 1.25
	-- { u0, v0, u1, v1, Dicke }: Schädel, Kiefer, Hals, Wirbelsäule und Schwanz, Rippen, Beine, Arm
	local bones: { { number } } = {
		{ -22, 30, -13, 31, 4.6 },
		{ -21.5, 27, -14, 26.5, 1.4 },
		{ -13, 29, -9, 25, 2.2 },
		{ -9, 25, -6, 22, 2.2 },
		{ -6, 22, 0, 23.5, 2.4 },
		{ 0, 23.5, 7, 23.5, 2.4 },
		{ 7, 23.5, 13, 22, 2.2 },
		{ 13, 22, 19, 19, 2.0 },
		{ 19, 19, 24, 15, 1.6 },
		{ 24, 15, 28, 10, 1.3 },
		{ 28, 10, 30, 5, 1.0 },
		{ -3, 22, -4, 14, 0.9 },
		{ 0.5, 23, 0, 13, 0.9 },
		{ 4, 23, 4, 13.5, 0.9 },
		{ 7.5, 23, 8, 15, 0.9 },
		{ 11, 22.5, 11.5, 16.5, 0.9 },
		{ 11, 20, 8, 11, 2.0 },
		{ 8, 11, 11, 3, 1.6 },
		{ 11, 3, 6, 1, 1.2 },
		{ 15, 19, 17, 10, 1.6 },
		{ 17, 10, 15, 3, 1.3 },
		{ -5, 19, -7, 15, 0.8 },
	}
	for _, b in bones do
		local p0 = (sf * CFrame.new(-b[1] * S, b[2] * S, -0.1)).Position
		local p1 = (sf * CFrame.new(-b[3] * S, b[4] * S, -0.1)).Position
		Kit.beam(ctx, "FossilBone", p0, p1, b[5] * S, b[5] * S * 0.7, bone, Kit.deco(Enum.Material.SmoothPlastic))
	end
	Blocks.part(ctx, "FossilEye", sf * CFrame.new(19.5 * S, 30.6 * S, -1.2), V3(1.6, 1.6, 0.4), Color3.fromRGB(40, 30, 26), Kit.deco(Enum.Material.SmoothPlastic))

	-- Ausgrabung an den Stufen: Knochen und Bernstein zwischen den Fossil-Eiern, Rippen in der Stufen-Wand
	-- dahinter; Münzen-Seite: Gold-Brocken in der Stufen-Wand zwischen den Eiern
	local amber: Color3 = lt.amber
	for k, tier in T.tiers do
		local row = T.slots[k]
		local y = tier.top
		local rwall = tier.back - 0.3
		local sc = row[1].scale
		local f5, f6 = row[5], row[6]
		if f5 and f6 then
			local am = (f5.angle + f6.angle) / 2
			local rr = f5.radius
			-- Oberschenkel-Knochen liegend
			local p0 = at(am - 3.2 / rr, rr - 1, y + 0.7)
			local p1 = at(am + 3.2 / rr, rr + 1.5, y + 0.7)
			Kit.beam(ctx, "DigBone", p0, p1, 1.3 * sc, 1.1 * sc, bone, Kit.deco(Enum.Material.SmoothPlastic))
			for _, pp in { p0, p1 } do
				Kit.ball(ctx, "DigBone", pp, 2.2 * sc, bone, Kit.deco(Enum.Material.SmoothPlastic))
			end
			local spots = { { f6.span[2] - 1.2 / rr * 4, -1 }, { am, 4 } }
			for j0, spot in spots do
				local j = j0 - 1
				local s = (2.2 + rnd(k, j, 24)) * sc
				local cf = CFrame.new(at(spot[1], rr + spot[2], y + s * 0.4)) * CFrame.Angles(0.4, rnd(k, j, 25) * 3, 0.3)
				Blocks.part(ctx, "Amber", cf, V3(s, s * 1.2, s * 0.9), amber, Kit.deco(NEON, { transparency = 0.15 }))
			end
			if k < nTiers then
				local riseNext = T.tiers[k + 1].rise
				for j = 0, 2 do
					local ra = am + (j - 1) * 2.4 / rwall
					local q0 = at(ra, rwall, y + 1.2)
					local q1 = at(ra + (0.6 + j * 0.2) / rwall, rwall, y + riseNext - 1.2)
					Kit.beam(ctx, "WallRib", q0, q1, 0.9 * sc, 0.9 * sc, bone, Kit.deco(Enum.Material.SmoothPlastic))
				end
			end
		end
		if k < nTiers then
			for j = 1, 3 do
				local a, b = row[j], row[j + 1]
				if a and b then
					local ma = (a.angle + b.angle) / 2
					local s = (1.2 + rnd(k, j, 26)) * sc
					local cf = CFrame.new(at(ma, rwall, y + 2.5 + rnd(k, j, 27) * 4)) * CFrame.Angles(0.5, rnd(k, j, 28) * 3, 0.4)
					Blocks.part(ctx, "GoldOre", cf, V3(s, s * 0.8, s), ore, Kit.deco(metal))
				end
			end
		end
	end

	-- Seiten: Felswand = Terrain (Massif, Felsbänder), hier nur die unsichtbare Grenze
	-- STUDIO-TEST: unsichtbare Grenze über den Seiten, niemand soll von der Tribüne springen.
	local sideT = tr.side[1]
	for _, dir in { -1, 1 } do
		local angle = dir * theta
		local r0 = T.tiers[1].front
		local cf = frame(angle, (r0 + T.outer) / 2, (T.top + tr.boundary) / 2) * CFrame.new(-dir * sideT / 2, 0, 0)
		Blocks.part(ctx, "TribuneBoundary", cf, V3(sideT, T.top + tr.boundary, T.outer - r0), col.stone, { transparency = 1, shadow = false })
	end
end

return Tribune
