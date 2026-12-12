--!strict
--[[
	LandDetail/Plan – Lagen der Landschaft eines Zeitalters (lokal, Nullpunkt = Mitte Lobby-Platz). Nur Rechnung,
	baut nichts. Gleiche Rechnung wie tools/mapview/detail_land.py (Klasse Plan): Zufall Park-Miller
	(16807 mod 2^31-1), gleiche Reihenfolge der Ziehungen, gleiche Prüfungen. Wer hier etwas ändert, ändert es dort mit.

	Ergebnis von Plan.make(config, layout, land, ageId):
	  rows     Grundschicht-Zeilen { x0, x1, z0, z1 } (ohne Platz, Tribüne, Nische, Arena)
	  hills    { x, z, f, h, R, cy }        Kugel (FillBall) mit Mitte (x, cy, z), Radius R
	  ramps    { role, cx, cy, cz, sx, sy, sz, yaw }   Keile an den Berg-Füssen (FillWedge, yaw im Bogenmass)
	  rocks    { x, y, z, sx, sy, sz, yaw, tx, tz, kind }   gedrehte Felsblöcke (FillBlock, Winkel in Grad)
	  peaks    Gipfel-Würfel { ring, mi, j, h, snow, x, z, yaw, tx, tz, shade, a, cf }; ring "front", "back" oder
	           "near" (nahe Vulkane, nur wo Land.mountains.ages[...].near steht)
	  trees    { x, y, z, kind, lod, size, yaw }
	  bushes   { x, y, z, s, alt }
	  issues   Prüf-Meldungen (Hügel auf Weg usw.)
	Je Zeitalter (Land.terrain.ages[...]): zusätzliche Teiche (ponds) und Zahl der Fels-Gruppen (rockGroups).
	Indizes mi und j zählen wie in Python ab 0.
	Design B (Land.massif.enabled): optional `massif` (LandDetail/Massif.new). Hügel, Felsen, Bäume und Büsche
	bleiben ausserhalb des Massivs (P.inMassif), Berge des vorderen Rings im Sektor massif.replaceRing entfallen.
]]

local Plan = {}

local M31 = 2147483647
local SQ3H = math.sqrt(3) / 2
-- Würfel auf die Ecke stellen: die Raumdiagonale (+X, +Y, +Z) zeigt nach oben.
local CORNER_UP = CFrame.Angles(math.rad(-35.2644), 0, 0) * CFrame.Angles(0, 0, math.rad(45))
Plan.SQ3H = SQ3H
Plan.CORNER_UP = CORNER_UP

---------------------------------------------------------------------------
-- Zufall
---------------------------------------------------------------------------

export type Rng = { s: number }

function Plan.rng(seed: number): Rng
	local s = seed % M31
	if s <= 0 then
		s += M31 - 1
	end
	return { s = s }
end

-- s * 16807 bleibt unter 2^53 (exakt in double), wie in Python.
function Plan.next(r: Rng): number
	r.s = (r.s * 16807) % M31
	return r.s / M31
end

function Plan.range(r: Rng, a: number, b: number): number
	return a + (b - a) * Plan.next(r)
end

function Plan.int(r: Rng, a: number, b: number): number
	return a + math.min(b - a, math.floor(Plan.next(r) * (b - a + 1)))
end

local nextOf, rangeOf, intOf = Plan.next, Plan.range, Plan.int

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

---------------------------------------------------------------------------
-- Flächen-Geometrie (konvexe Vielecke als Listen { x, z })
---------------------------------------------------------------------------

type Pt = { number }
type Poly = { Pt }

local function rectPoly(r: any): Poly
	return { { r.xMin, r.zMin }, { r.xMax, r.zMin }, { r.xMax, r.zMax }, { r.xMin, r.zMax } }
end

local function ptsPoly(list: any): Poly
	local out = {}
	for _, p in list do
		table.insert(out, { p.x, p.z })
	end
	return out
end

--- Konvexes Vieleck um d nach aussen schieben (Gehrung an den Ecken).
local function polyOffset(pts: Poly, d: number): Poly
	if math.abs(d) < 1e-9 then
		return table.clone(pts)
	end
	local n = #pts
	local cx, cz = 0, 0
	for _, p in pts do
		cx += p[1]
		cz += p[2]
	end
	cx /= n
	cz /= n
	local lines = {}
	for i = 1, n do
		local a, b = pts[i], pts[i % n + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local ln = math.sqrt(dx * dx + dz * dz)
		local ux, uz = dx / ln, dz / ln
		local nx, nz = -uz, ux
		local mx, mz = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
		if (mx - cx) * nx + (mz - cz) * nz < 0 then
			nx, nz = -nx, -nz
		end
		lines[i] = { a[1] + nx * d, a[2] + nz * d, ux, uz }
	end
	local out = {}
	for i = 1, n do
		local prev = lines[if i == 1 then n else i - 1]
		local cur = lines[i]
		local px, pz, ux, uz = prev[1], prev[2], prev[3], prev[4]
		local qx, qz, vx, vz = cur[1], cur[2], cur[3], cur[4]
		local det = -ux * vz + vx * uz
		if math.abs(det) < 1e-9 then
			table.insert(out, { qx, qz })
		else
			local t = ((qx - px) * -vz + vx * (qz - pz)) / det
			table.insert(out, { px + ux * t, pz + uz * t })
		end
	end
	return out
end

--- x-Bereich eines konvexen Vielecks im Streifen z0..z1 (Ränder, Mitte und Ecken im Streifen) oder nil.
local function polyXRange(pts: Poly, z0: number, z1: number): (number?, number?)
	local lo, hi = math.huge, -math.huge
	local n = #pts
	for _, z in { z0, (z0 + z1) / 2, z1 } do
		for i = 1, n do
			local a, b = pts[i], pts[i % n + 1]
			if a[2] ~= b[2] and (a[2] - z) * (b[2] - z) <= 0 then
				local x = a[1] + (b[1] - a[1]) * (z - a[2]) / (b[2] - a[2])
				lo, hi = math.min(lo, x), math.max(hi, x)
			end
		end
	end
	for _, p in pts do
		if z0 <= p[2] and p[2] <= z1 then
			lo, hi = math.min(lo, p[1]), math.max(hi, p[1])
		end
	end
	if lo > hi then
		return nil, nil
	end
	return lo, hi
end

local function pointInPoly(pts: Poly, x: number, z: number): boolean
	local sign = 0
	local n = #pts
	for i = 1, n do
		local a, b = pts[i], pts[i % n + 1]
		local c = (b[1] - a[1]) * (z - a[2]) - (b[2] - a[2]) * (x - a[1])
		if math.abs(c) >= 1e-9 then
			local s = if c > 0 then 1 else -1
			if sign == 0 then
				sign = s
			elseif s ~= sign then
				return false
			end
		end
	end
	return true
end

local function segDist(ax: number, az: number, bx: number, bz: number, x: number, z: number): number
	local dx, dz = bx - ax, bz - az
	local ll = dx * dx + dz * dz
	local t = if ll <= 1e-12 then 0 else math.clamp(((x - ax) * dx + (z - az) * dz) / ll, 0, 1)
	local ex, ez = x - (ax + dx * t), z - (az + dz * t)
	return math.sqrt(ex * ex + ez * ez)
end

local function polyDist(pts: Poly, x: number, z: number): number
	if pointInPoly(pts, x, z) then
		return 0
	end
	local best = math.huge
	local n = #pts
	for i = 1, n do
		local a, b = pts[i], pts[i % n + 1]
		best = math.min(best, segDist(a[1], a[2], b[1], b[2], x, z))
	end
	return best
end

local function subtract(intervals: { { number } }, c0: number, c1: number): { { number } }
	local out = {}
	for _, iv in intervals do
		local a, b = iv[1], iv[2]
		if c1 <= a or c0 >= b then
			table.insert(out, { a, b })
		else
			if c0 > a then
				table.insert(out, { a, c0 })
			end
			if c1 < b then
				table.insert(out, { c1, b })
			end
		end
	end
	return out
end

--- Oberkante eines Keils (FillWedge / WedgePart: hoch bei lokal +Z) oder nil ausserhalb.
local function wedgeTop(r: any, x: number, z: number): number?
	local c, s = math.cos(r.yaw), math.sin(r.yaw)
	local dx, dz = x - r.cx, z - r.cz
	local lx = c * dx - s * dz
	local lz = s * dx + c * dz
	if math.abs(lx) > r.sx / 2 or math.abs(lz) > r.sz / 2 then
		return nil
	end
	return r.cy - r.sy / 2 + r.sy * (lz + r.sz / 2) / r.sz
end

---------------------------------------------------------------------------
-- Plan
---------------------------------------------------------------------------

function Plan.make(config: any, layout: any, land: any, ageId: string, massif: any?): any
	local P: any = { issues = {}, hills = {}, ramps = {}, ageId = ageId, massif = massif }
	local bd = config.backdrop
	local gy = bd.groundY
	P.gy = gy
	-- Design B: Punkt im Bergmassiv (Fels höher als der Boden + margin)?
	local function inMassif(x: number, z: number, margin: number?): boolean
		if massif == nil then
			return false
		end
		local h, free = massif:height(x, z)
		return (not free) and h > gy + (margin or 1)
	end
	P.inMassif = inMassif
	local mc = bd.mountains
	local cx, cz = mc.center[1], mc.center[2]
	local rx, rz = mc.radiusX, mc.radiusZ
	P.cx, P.cz = cx, cz
	local mlist = table.clone(mc.list)
	table.sort(mlist, function(a, b)
		return a[1] < b[1]
	end)
	local te = land.terrain
	local lob = layout.lobby
	-- Eier-Tribüne (09.12.2026): Grundfläche = konvexer Umriss (tribuneOutline), nicht das Rechteck drumherum
	local lobbyPolys = { ptsPoly(lob.outline), ptsPoly(lob.tribuneOutline), rectPoly(lob.nook) }
	if lob.fuserNook then
		-- Fusions-Nische ausserhalb der Ostmauer (11.12.2026)
		table.insert(lobbyPolys, rectPoly(lob.fuserNook))
	end
	local arenaPoly = ptsPoly(layout.arena.polygon)
	local playPolys = table.clone(lobbyPolys)
	table.insert(playPolys, rectPoly(layout.arena.outer))
	local cutPolys = {}
	for _, p in lobbyPolys do
		table.insert(cutPolys, polyOffset(p, te.lobbyMargin))
	end
	table.insert(cutPolys, polyOffset(arenaPoly, te.arenaMargin))
	local paths = te.paths
	local pathLines = paths.lines
	-- Teiche: gemeinsame Liste plus die des Zeitalters (terrain.ages[...].ponds)
	local ageTe = te.ages[ageId] or {}
	local ponds = te.ponds
	if ageTe.ponds then
		local list = table.clone(ponds.list)
		for _, p in ageTe.ponds do
			table.insert(list, p)
		end
		ponds = { list = list, shoreWidth = ponds.shoreWidth, depth = ponds.depth }
	end
	P.paths = paths
	P.ponds = ponds

	-- Abstände
	local function playDist(x: number, z: number): number
		local best = math.huge
		for _, p in playPolys do
			best = math.min(best, polyDist(p, x, z))
		end
		return best
	end
	local function lobbyDist(x: number, z: number): number
		local best = math.huge
		for _, p in lobbyPolys do
			best = math.min(best, polyDist(p, x, z))
		end
		return best
	end
	local function pathDist(x: number, z: number): number
		local best = math.huge
		for _, line in pathLines do
			for i = 1, #line - 1 do
				best = math.min(best, segDist(line[i][1], line[i][2], line[i + 1][1], line[i + 1][2], x, z))
			end
		end
		return best
	end
	--- Abstand zum Ufer-Rand (negativ = im Teich mit Ufer).
	local function pondDist(x: number, z: number): number
		local best = math.huge
		local sw = ponds.shoreWidth
		for _, p in ponds.list do
			local dx, dz = x - p[1], z - p[2]
			best = math.min(best, math.sqrt(dx * dx + dz * dz) - p[3] - sw)
		end
		return best
	end
	P.playDist, P.lobbyDist, P.pathDist, P.pondDist = playDist, lobbyDist, pathDist, pondDist

	-- Berg-Ring
	local function mountainFactor(ang: number): number
		local n = #mlist
		local a = ang % 360
		for i = 1, n do
			local a0, f0 = mlist[i][1], mlist[i][2]
			local nx = mlist[i % n + 1]
			local a1, f1 = nx[1], nx[2]
			if a1 <= a0 then
				a1 += 360
			end
			local aa = if a >= a0 then a else a + 360
			if a0 <= aa and aa < a1 then
				return lerp(f0, f1, (aa - a0) / (a1 - a0))
			end
		end
		return mlist[1][2]
	end
	local function ringPoint(ang: number, r: number): (number, number)
		local k = mountainFactor(ang)
		local a = math.rad(ang)
		return cx + math.sin(a) * rx * k * r, cz - math.cos(a) * rz * k * r
	end
	local function rRel(x: number, z: number): number
		local u = (x - cx) / rx
		local v = -(z - cz) / rz
		local ang = math.deg(math.atan2(u, v)) % 360
		return math.sqrt(u * u + v * v) / mountainFactor(ang)
	end
	P.rRel = rRel

	-- Oberfläche (Hügel und Rampen): Höhe und Rolle ("ground" oder "ramp")
	local function surface(x: number, z: number): (number, string)
		local y, role = gy, "ground"
		for _, h in P.hills do
			local dx, dz = x - h.x, z - h.z
			local d = math.sqrt(dx * dx + dz * dz)
			if d < h.R then
				local yy = h.cy + math.sqrt(h.R * h.R - d * d)
				if yy > y then
					y, role = yy, "ground"
				end
			end
		end
		for _, r in P.ramps do
			local yy = wedgeTop(r, x, z)
			if yy and yy > y then
				y, role = yy, r.role
			end
		end
		return y, role
	end
	P.surface = surface

	-- Hügel
	local clear = te.clear
	local width = paths.width
	for i, h in te.hills do
		local x, z, f, ht = h[1], h[2], h[3], h[4]
		local R = (f * f + ht * ht) / (2 * ht)
		if inMassif(x, z) then
			continue -- Design B: im Bergmassiv (Terrain) entfällt der Hügel
		end
		if playDist(x, z) < f + clear then
			table.insert(P.issues, `Hügel {i} zu nah an Platz/Arena`)
		else
			if pathDist(x, z) < f + width / 2 then
				table.insert(P.issues, `Hügel {i} liegt auf einem Weg`)
			end
			if pondDist(x, z) < f then
				table.insert(P.issues, `Hügel {i} liegt auf einem Teich`)
			end
			table.insert(P.hills, { x = x, z = z, f = f, h = ht, R = R, cy = gy - R + ht })
		end
	end

	-- Berge: vorderer Ring (Map.backdrop.mountains, radial geschoben) und hinterer Ring (Land.mountains.back)
	local mo = land.mountains
	local sc = mo.scale
	local rad = sc.radius or 1
	local front = {}
	local rr = if massif ~= nil then (land.massif or {}).replaceRing else nil
	for i, m in layout.mountains do
		if rr ~= nil then
			-- Design B: das Massiv ersetzt die Berge des vorderen Rings in diesem Sektor (Grad, über 0 möglich)
			local a = (-m.yaw) % 360
			local inside = if rr[1] > rr[2] then (rr[1] <= a or a <= rr[2]) else (rr[1] <= a and a <= rr[2])
			if inside then
				continue
			end
		end
		table.insert(front, {
			x = cx + (m.x - cx) * rad,
			z = cz + (m.z - cz) * rad,
			h = m.height * sc.height,
			w = m.width,
			ang = -m.yaw,
			i = i - 1,
		})
	end
	local back = {}
	for i, b in mo.back.list do
		local a = math.rad(b[1])
		table.insert(back, { x = cx + math.sin(a) * rx * b[2], z = cz - math.cos(a) * rz * b[2], h = b[3], w = b[4], ang = b[1], i = i - 1 })
	end
	-- Nahe Vulkane (nur Kreide, mountains.ages.Kreide.near): Winkel wie im Ring, von der Mitte aus gemessen
	local near = {}
	local nearSpec = ((mo.ages or {})[ageId] or {}).near
	if nearSpec then
		for i, v in nearSpec.list do
			local ang = math.deg(math.atan2(v[1] - cx, -(v[2] - cz))) % 360
			table.insert(near, { x = v[1], z = v[2], h = v[3], w = v[4], ang = ang, i = i - 1 })
		end
	end
	P.front, P.back, P.near = front, back, near
	P.peaks = {}
	local rings = { { "front", front, mo.peaks }, { "back", back, mo.back.peaks } }
	if nearSpec then
		table.insert(rings, { "near", near, nearSpec.peaks })
	end
	for _, ringSpec in rings do
		local ring, lst, specs = ringSpec[1], ringSpec[2], ringSpec[3]
		for _, m in lst do
			local a = math.rad(m.ang)
			local tanX, tanZ = math.cos(a), math.sin(a)
			local outX, outZ = math.sin(a), -math.cos(a)
			local i = m.i + (if ring == "front" then 0 elseif ring == "back" then 100 else 200)
			for jj, p in specs do
				local j = jj - 1
				local pk: any = {
					ring = ring,
					mi = m.i,
					j = j,
					h = m.h * p[3],
					snow = p[4],
					x = m.x + tanX * p[1] * m.w + outX * p[2] * m.w,
					z = m.z + tanZ * p[1] * m.w + outZ * p[2] * m.w,
					yaw = -m.ang + mo.facing + ((((i * 37 + j * 53) % 61) - 30) / 30) * mo.yawJitter,
					tx = (((i * 13 + j * 7) % 7) - 3) / 3 * mo.tilt,
					tz = (((i * 5 + j * 11) % 7) - 3) / 3 * mo.tilt,
					shade = mo.shade * ((((i * 7 + j * 3) % 5) - 2) / 2),
				}
				pk.a = pk.h / (SQ3H - mo.sink)
				pk.cf = CFrame.new(pk.x, gy - mo.sink * pk.a, pk.z)
					* CFrame.Angles(0, math.rad(pk.yaw), 0)
					* CFrame.Angles(math.rad(pk.tx), 0, math.rad(pk.tz))
					* CORNER_UP
				table.insert(P.peaks, pk)
			end
		end
	end

	--- Punkt (x, y, z) im Gipfel-Würfel (plus margin)?
	local function inMountain(x: number, z: number, y: number, margin: number): boolean
		local pos = Vector3.new(x, y, z)
		for _, pk in P.peaks do
			if math.abs(x - pk.x) <= pk.a * 1.5 and math.abs(z - pk.z) <= pk.a * 1.5 then
				local l = pk.cf:PointToObjectSpace(pos)
				local hh = pk.a / 2 + margin
				if math.abs(l.X) <= hh and math.abs(l.Y) <= hh and math.abs(l.Z) <= hh then
					return true
				end
			end
		end
		return false
	end
	P.inMountain = inMountain

	-- Berg-Füsse (Keile Richtung Mitte): Wiese (flach, lang) und Geröll (steiler, kürzer)
	local rp = te.ramps
	for _, m in front do
		local ux, uz = cx - m.x, cz - m.z
		local ln = math.sqrt(ux * ux + uz * uz)
		if ln == 0 then
			ln = 1
		end
		ux, uz = ux / ln, uz / ln
		local yaw = math.atan2(-ux, -uz)
		for _, rs in { { "ground", rp.meadow }, { "ramp", rp.rock } } do
			local spec = rs[2]
			local length = m.w * spec.length
			local height = m.h * spec.height
			local sy = height + 4
			table.insert(P.ramps, {
				role = rs[1],
				cx = m.x + ux * length / 2,
				cz = m.z + uz * length / 2,
				cy = gy - 4 + sy / 2,
				sx = m.w * spec.width,
				sy = sy,
				sz = length,
				yaw = yaw,
			})
		end
	end

	-- Grundschicht-Zeilen: Berg-Ring-Anteil <= outerFactor, ohne Platz, Tribüne, Nische, Arena
	local function rowRange(z: number, f: number, xMin: number, xMax: number): (number?, number?)
		if rRel(cx, z) > f then
			return nil, nil
		end
		local out = {}
		for _, edgeX in { xMin, xMax } do
			if rRel(edgeX, z) <= f then
				table.insert(out, edgeX)
			else
				local a, b = cx, edgeX
				for _ = 1, 24 do
					local mid = (a + b) / 2
					if rRel(mid, z) <= f then
						a = mid
					else
						b = mid
					end
				end
				table.insert(out, a)
			end
		end
		return out[1], out[2]
	end
	local ge = bd.groundExtent
	P.rows = {}
	do
		local step = te.rowStep
		local f = te.outerFactor
		local z = ge[3]
		while z < ge[4] - 1e-6 do
			local z1 = math.min(z + step, ge[4])
			local a0, b0 = rowRange((z + z1) / 2, f, ge[1], ge[2])
			if a0 and b0 then
				local iv = { { a0, b0 } }
				for _, p in cutPolys do
					local c0, c1 = polyXRange(p, z, z1)
					if c0 and c1 then
						iv = subtract(iv, c0, c1)
					end
				end
				for _, seg in iv do
					if seg[2] - seg[1] > 0.5 then
						table.insert(P.rows, { seg[1], seg[2], z, z1 })
					end
				end
			end
			z = z1
		end
	end

	-- Felsen (Wiese und Berg-Fuss): feste Zahl Ziehungen je Gruppe
	P.rocks = {}
	do
		local rk = te.rocks
		local rng = Plan.rng(rk.seed)
		local groups = ageTe.rockGroups or {}
		for _, key in { "meadow", "foot" } do
			local spec = rk[key]
			local smax = spec.size[2]
			for _ = 1, groups[key] or spec.groups do
				local fx: number?, fz: number? = nil, nil
				for _ = 1, 12 do
					local ang = nextOf(rng) * 360
					local rr = rangeOf(rng, spec.from, spec.to)
					local x, z = ringPoint(ang, rr)
					if
						fx == nil
						and playDist(x, z) >= clear + smax
						and pathDist(x, z) >= rk.pathClear + width / 2 + smax / 2
						and pondDist(x, z) >= smax
					then
						fx, fz = x, z
					end
				end
				local n = intOf(rng, spec.stones[1], spec.stones[2])
				for _ = 1, n do
					local size = rangeOf(rng, spec.size[1], spec.size[2])
					local ox = (nextOf(rng) - 0.5) * size * 1.4
					local oz = (nextOf(rng) - 0.5) * size * 1.4
					local yaw = nextOf(rng) * 360
					local tx = (nextOf(rng) - 0.5) * 30
					local tz = (nextOf(rng) - 0.5) * 30
					local sy = size * (0.5 + 0.35 * nextOf(rng))
					local sz = size * (0.65 + 0.3 * nextOf(rng))
					if fx and fz and inMassif(fx + ox, fz + oz, -2) then
						continue -- Design B: kein Felsblock im Massiv
					end
					if fx and fz then
						local x, z = fx + ox, fz + oz
						local y = surface(x, z)
						table.insert(P.rocks, {
							x = x,
							y = y + sy * 0.18,
							z = z,
							sx = size,
							sy = sy,
							sz = sz,
							yaw = yaw,
							tx = tx,
							tz = tz,
							kind = key,
						})
					end
				end
			end
		end
	end

	-- Bäume: Raster, je Zelle ein Hain (Wiese: 1 Baum), feste Zahl Ziehungen je Zelle (6 + 4 je möglichem Baum)
	P.trees = {}
	do
		local fo = land.forest
		local rng = Plan.rng(fo.seed)
		local cell = fo.cell
		local gr = fo.grove
		local cmin, cmax = gr.count[1], gr.count[2]
		local nx = math.floor((ge[2] - ge[1]) / cell)
		local nz = math.floor((ge[4] - ge[3]) / cell)
		local kinds = fo.ages[ageId] or fo.ages.Jura
		for iz = 0, nz - 1 do
			for ix = 0, nx - 1 do
				local jx, jz, keep, sp, cn, yaw0 = nextOf(rng), nextOf(rng), nextOf(rng), nextOf(rng), nextOf(rng), nextOf(rng)
				local members = {}
				for k = 1, cmax do
					members[k] = { nextOf(rng), nextOf(rng), nextOf(rng), nextOf(rng) }
				end
				local x0 = ge[1] + (ix + 0.5 + (jx - 0.5) * fo.jitter) * cell
				local z0 = ge[3] + (iz + 0.5 + (jz - 0.5) * fo.jitter) * cell
				if rRel(x0, z0) > fo.edge then
					continue
				end
				local pd = playDist(x0, z0)
				if pd < fo.clear then
					continue
				end
				local dens: number, count: number = 0, 1
				if pd < fo.meadowWidth then
					dens, count = fo.meadowDensity, 1
				else
					local t = math.min(1, (pd - fo.meadowWidth) / fo.forestRamp)
					dens = lerp(fo.meadowDensity, fo.forestDensity, t)
					count = cmin + math.min(cmax - cmin, math.floor(cn * (cmax - cmin + 1)))
				end
				if keep >= dens then
					continue
				end
				local acc = 0
				local kind = kinds[#kinds].kind
				for _, k in kinds do
					acc += k.share
					if sp < acc then
						kind = k.kind
						break
					end
				end
				for k = 1, count do
					local mb = members[k]
					local x, z = x0, z0
					if k > 1 then
						x = x0 + (mb[1] - 0.5) * 2 * gr.spread
						z = z0 + (mb[2] - 0.5) * 2 * gr.spread
					end
					if playDist(x, z) < fo.clear then
						continue
					end
					if pathDist(x, z) < fo.pathClear + width / 2 then
						continue
					end
					if pondDist(x, z) < fo.pondClear then
						continue
					end
					local y, role = surface(x, z)
					if role ~= "ground" then
						continue
					end
					if inMountain(x, z, y + 2, fo.mountainClear) then
						continue
					end
					-- Design B: nicht im Massiv (Stamm und 3 Punkte im Abstand 6)
					if inMassif(x, z, -2) or inMassif(x + 6, z, -2) or inMassif(x - 6, z, -2) or inMassif(x, z - 6, -2) then
						continue
					end
					local d = lobbyDist(x, z)
					local lod = if d < fo.lod.near then "near" elseif d < fo.lod.mid then "mid" else "far"
					local weights = fo.sizeWeights[lod]
					local size = #weights
					local wacc = 0
					for wi, w in weights do
						wacc += w
						if mb[3] < wacc then
							size = wi
							break
						end
					end
					table.insert(P.trees, { x = x, y = y, z = z, kind = kind, lod = lod, size = size, yaw = (yaw0 + mb[4]) * 180 })
				end
			end
		end
	end

	-- Büsche am Platz-Rand und an Wegen
	P.bushes = {}
	do
		local bu = land.forest.bushes
		local rng = Plan.rng(bu.seed)
		local outer = rectPoly(layout.arena.outer)
		for _ = 1, bu.tries do
			local x = rangeOf(rng, -240, 200)
			local z = rangeOf(rng, -200, 140)
			local s = rangeOf(rng, bu.size[1], bu.size[2])
			local alt = nextOf(rng)
			local d = lobbyDist(x, z)
			if d < bu.from + s / 2 or d > bu.to then
				continue
			end
			if polyDist(outer, x, z) < 6 + s / 2 then
				continue
			end
			if pathDist(x, z) < width / 2 + s / 2 + 1 then
				continue
			end
			if inMassif(x, z, -2) then
				continue
			end
			local y = surface(x, z)
			table.insert(P.bushes, { x = x, y = y, z = z, s = s, alt = alt })
		end
	end

	return P
end

return Plan
