--!strict
--[[
	ArenaDetail/Floor – Sandboden der Riesen-Arena (Stufe B).

	Aufbau (Werte: Config/MapLook/Arena.luau floor, Lage: Map.getLayout().arena):
	  Sand          Grundplatte (Kollision und Abfrage an: Kampf-Boden), Material Theme matSand
	  FloorPatch    Material-Flächen auf dem Sand (überlappen sich nicht), je Zeitalter eigene Materialien
	  FloorEdge     dunkler, festgetretener Streifen innen an jeder Mauer
	  MidCircle, MidPoint, StartLine, StartTick   weisse Linien (Mittelkreis, Start hinter FighterA/B)
	  Crater*       Krater: Brandfleck, Grube, Kern, Randsteine, Risse
	  Crack, Rock, Track, Tuft   freie Risse, Steine, Spurrillen, Büschel am Mauerfuss
	Alle Deko-Teile ohne Kollision und ohne Schatten. Höhen der Schichten: floor.levels (gegen Flimmern).
	Python-Nachbau: tools/mapview/detail_arena.py build_floor (gleiche Zufallsfolge, Startwert seed + 1).
]]

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local Util = require(script.Parent.Util)

local Floor = {}

local V3 = Vector3.new
local TAU = math.pi * 2

function Floor.build(K: Util.Kit, ctx: Blocks.Ctx)
	local f = K.look.floor
	local a, A, c, y = K.a, K.A, K.c, K.y
	local inner = A.inner
	local rng = Util.rng(K.seed + 1)
	local lv = f.levels
	local sand = K.sand
	local mats = K.floorMats
	local ft = a.floorThickness

	-- Grundplatte (Kollision, Kampf-Boden)
	Util.part(
		ctx,
		"Sand",
		CFrame.new((inner.xMin + inner.xMax) / 2, y - ft / 2, (inner.zMin + inner.zMax) / 2),
		V3(inner.xMax - inner.xMin, ft, inner.zMax - inner.zMin),
		sand,
		{ material = K.mSand, collide = true }
	)

	-- Material-Flächen (überlappen sich nicht)
	local top = y + lv.patch
	for _, p in f.patches do
		local dx, dz, sx, sz, yaw, tn, mi = p[1], p[2], p[3], p[4], p[5], p[6], p[7]
		Util.part(
			ctx,
			"FloorPatch",
			CFrame.new(c.x + dx, (y + top) / 2 - 0.05, c.z + dz) * CFrame.Angles(0, math.rad(yaw), 0),
			V3(sx, top - y + 0.1, sz),
			Util.tone(sand, tn),
			{ material = mats[mi] }
		)
	end
	local level = y + lv.edge

	-- Festgetretener Rand an jeder Mauer
	local ed = f.edge
	for _, e in K.polyEdges do
		Util.strip(ctx, "FloorEdge", e.a.x, e.a.z, e.b.x, e.b.z, -ed.width / 2, ed.width, y, level, Util.tone(sand, ed.tone), ed.width, {
			material = mats[ed.material],
		})
	end
	local lScorch = y + lv.scorch
	local lTrack = y + lv.track
	local lPit = y + lv.pit
	local lLine = y + lv.line
	local lCrack = y + lv.crack
	local lCore = y + lv.core

	-- Mittelkreis, Mittelpunkt, Start-Linien
	local mc = a.midCircle
	local n = f.midSegments
	local line: Color3 = K.look.line
	for i = 0, n - 1 do
		local t0 = i / n * TAU
		local t1 = (i + 1) / n * TAU
		Util.strip(
			ctx,
			"MidCircle",
			c.x + math.cos(t0) * mc.radius,
			c.z + math.sin(t0) * mc.radius,
			c.x + math.cos(t1) * mc.radius,
			c.z + math.sin(t1) * mc.radius,
			0,
			mc.width,
			y,
			lLine,
			line,
			mc.width * 0.5
		)
	end
	Util.disc(ctx, "MidPoint", c.x, c.z, f.centerSpot, y, lLine, line)
	local sl = f.startLine
	local half = a.fighterSpacing / 2
	for _, side in { -1, 1 } do
		local x = c.x + side * (half + sl.back)
		local z0, z1 = c.z - sl.length / 2, c.z + sl.length / 2
		Util.strip(ctx, "StartLine", x, z0, x, z1, 0, sl.width, y, lLine, line, sl.width)
		for _, zz in { z0, z1 } do
			Util.strip(ctx, "StartTick", x, zz, x - side * sl.tick, zz, 0, sl.width, y, lLine, line, sl.width * 0.5)
		end
	end

	-- Krater
	local cr = f.crater
	local craters = table.clone(a.craters)
	for _, k in f.craterExtra do
		table.insert(craters, k)
	end
	local rimColor = sand:Lerp(K.rock, 0.35)
	local dark = Util.tone(sand, -0.4)
	for _, k in craters do
		local dx, dz, d = k[1], k[2], k[3]
		local cx, cz = c.x + dx, c.z + dz
		Util.disc(ctx, "CraterScorch", cx, cz, d * 1.3, y, lScorch, Util.tone(sand, -0.12))
		Util.disc(ctx, "CraterPit", cx, cz, d * 0.85, y, lPit, Util.tone(sand, -0.3), mats[2])
		Util.disc(ctx, "CraterCore", cx, cz, d * 0.42, y, lCore, Util.tone(sand, -0.45), mats[2])
		local nr = cr.rimStones
		for j = 0, nr - 1 do
			local ang = j / nr * TAU + Util.range(rng, -0.25, 0.25)
			local r = d * 0.5 + Util.range(rng, -0.5, 1.5)
			local s = d * Util.range(rng, 0.12, 0.2)
			local h = s * Util.range(rng, 0.4, 0.7)
			local yaw = Util.range(rng, 0, TAU)
			local tilt = Util.range(rng, -0.3, 0.3)
			local tn = Util.range(rng, -0.08, 0.05)
			Util.rock(ctx, "Rock", cx + math.cos(ang) * r, lScorch + h * 0.2, cz + math.sin(ang) * r, s, h, yaw, tilt, Util.tone(rimColor, tn), K.mRock)
		end
		for _ = 1, cr.cracks do
			local ang = Util.range(rng, 0, TAU)
			local length = d * Util.range(rng, 0.6, 1.0)
			local x0, z0 = cx + math.cos(ang) * d * 0.43, cz + math.sin(ang) * d * 0.43
			local a1 = ang + Util.range(rng, -0.35, 0.35)
			local x1, z1 = x0 + math.cos(a1) * length / 2, z0 + math.sin(a1) * length / 2
			local a2 = a1 + Util.range(rng, -0.45, 0.45)
			local x2, z2 = x1 + math.cos(a2) * length / 2, z1 + math.sin(a2) * length / 2
			Util.strip(ctx, "Crack", x0, z0, x1, z1, 0, 0.9, y, lCrack, dark, 0.45)
			Util.strip(ctx, "Crack", x1, z1, x2, z2, 0, 0.6, y, lCrack, dark, 0.3)
		end
	end

	-- Freie Risse
	local ck = f.cracks
	local crackColor = Util.tone(sand, -0.38)
	for _ = 1, ck.count do
		local x, z = Util.randomPoint(K, rng, 25, mc.radius + 8)
		local ang = Util.range(rng, 0, TAU)
		local w = ck.width
		for _ = 1, ck.segments do
			local ln = Util.range(rng, ck.minLength, ck.maxLength)
			ang += Util.range(rng, -0.6, 0.6)
			local nx, nz = x + math.cos(ang) * ln, z + math.sin(ang) * ln
			Util.strip(ctx, "Crack", x, z, nx, nz, 0, w, y, lCrack, crackColor, w * 0.5)
			x, z = nx, nz
			w = math.max(0.35, w * 0.8)
		end
	end

	-- Steine
	local rk = f.rocks
	for _ = 1, rk.count do
		local x, z = Util.randomPoint(K, rng, rk.margin, rk.clearCenter)
		local s = Util.range(rng, rk.min, rk.max)
		local h = s * Util.range(rng, 0.45, 0.8)
		local yaw = Util.range(rng, 0, TAU)
		local tilt = Util.range(rng, -0.25, 0.25)
		local col = K.rock:Lerp(sand, Util.range(rng, 0.15, 0.45))
		Util.rock(ctx, "Rock", x, level + h * 0.3, z, s, h, yaw, tilt, col, K.mRock)
		if Util.next(rng) < rk.pairChance then
			local s2 = s * Util.range(rng, 0.4, 0.65)
			local a2 = Util.range(rng, 0, TAU)
			Util.rock(
				ctx,
				"Rock",
				x + math.cos(a2) * s * 0.8,
				level + s2 * 0.2,
				z + math.sin(a2) * s * 0.8,
				s2,
				s2 * 0.7,
				yaw + 1.1,
				-tilt,
				Util.tone(col, -0.05),
				K.mRock
			)
		end
	end

	-- Spurrillen (zwei Rillen je Spur, quadratischer Bogen)
	local segs = f.trackSegments
	local trackColor = Util.tone(sand, f.trackTone)
	for _, tr in f.tracks do
		local x0, z0 = c.x + tr[1], c.z + tr[2]
		local x1, z1 = c.x + tr[3], c.z + tr[4]
		local bend, gap = tr[5], tr[6]
		local ln = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
		local px, pz = -(z1 - z0) / ln, (x1 - x0) / ln
		local mx, mz = (x0 + x1) / 2 + px * bend, (z0 + z1) / 2 + pz * bend
		for _, side in { -1, 1 } do
			local o = side * gap / 2
			local prevX: number?, prevZ: number? = nil, nil
			for i = 0, segs do
				local t = i / segs
				local bx = (1 - t) ^ 2 * x0 + 2 * (1 - t) * t * mx + t * t * x1 + px * o
				local bz = (1 - t) ^ 2 * z0 + 2 * (1 - t) * t * mz + t * t * z1 + pz * o
				if prevX and prevZ then
					Util.strip(ctx, "Track", prevX, prevZ, bx, bz, 0, f.trackWidth, y, lTrack, trackColor, f.trackWidth * 0.5)
				end
				prevX, prevZ = bx, bz
			end
		end
	end

	-- Büschel am Mauerfuss (Gras, im Eiszeit-Theme Schnee)
	local tf = f.tufts
	local tl = K.look.tufts[K.age] or { color = "foliage", material = "Grass" }
	local tuftColor: Color3 = K.th[tl.color] or Color3.fromRGB(95, 203, 58)
	local walls = K.A.edges
	for _ = 1, tf.count do
		local e = Util.pick(rng, walls)
		local s = Util.range(rng, 0.05, 0.95) * e.length
		local inward = Util.range(rng, 3, 10)
		local sx = Util.range(rng, tf.min, tf.max)
		local sz = sx * Util.range(rng, 0.5, 0.9)
		local h = Util.range(rng, 0.8, 2.0)
		local jit = Util.range(rng, -0.4, 0.4)
		Util.part(ctx, "Tuft", Util.edgeCf(e, s, level + h / 2 - 0.3, -inward) * CFrame.Angles(0, jit, 0), V3(sx, h, sz), Util.tone(tuftColor, -0.05), {
			material = tl.material,
		})
	end
end

return Floor
