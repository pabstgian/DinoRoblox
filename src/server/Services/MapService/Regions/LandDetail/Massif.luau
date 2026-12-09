--!strict
--[[
	LandDetail/Massif – Bergmassiv hinter der Eier-Tribüne (Design B "In den Berg gehauen", 09.12.2026).

	Gleiche Rechnung wie tools/mapview/massif.py (Klasse Massif) und detail_land.massif_parts. Wer hier etwas
	ändert, ändert es dort mit. Werte: Config/MapLook/Land.luau `massif`, Lage der Tribüne: Map.getLayout().tribune.
	Zufall: Ganzzahl-Hash (Park-Miller 16807 mod 2^31-1, zwei Schritte), keine math.noise; Indizes wie in Python ab 0.

	Höhenfeld h(x, z) (lokal, +X Osten, -Z Norden):
	  1. Felswand: Abstand d zum freien Bereich (Platz, Vorplatz und Tribüne, Grotte, Becken), steiles Profil
	     jump × (1 - e^(-d / falloff)) + slope × d ab der Rand-Höhe, oben begrenzt auf cliff.cap.
	  2. Gipfel und Grate (peaks, ridges) mit verbogenem Raster (warp), Form (1 - t)^peakShape, im Kessel um die
	     Tribüne (basin) ausgeblendet.
	  3. Rauschen, Begrenzung nahe am Rand (limit), Felsbänder (terrace), unter den Felsbändern am Fuss der Wand
	     (wallCap), Terrassen dahinter (plateau), Rinnen der Fälle (gully), an den Enden ausgeblendet (fade).
	Raster: Zellen von `cell` Studs (wie Python), Höhen geglättet (heights, smooth), je Zelle 2 Dreiecke (Diagonale
	entlang des kleineren Höhen-Unterschieds), Material je Zelle nach mittlerer Neigung und Höhe (cap, ledge, scree,
	band, cliff).
	Landschafts-Polish 09.12.2026: ruhiges Höhenfeld (wenig Rauschen, geglättet), gestaffelte Gipfel, durchgehende
	Felsbänder (Absatz und Überhang je Wand und Band, ohne Zufalls-Versatz), Gelände unter den Bändern am Fuss.

	Bau (Massif.build):
	  Terrain     Workspace.Terrain:ReadVoxels/WriteVoxels in Blöcken (blockVoxels³, Voxel 4 Studs). Je Voxel-Spalte
	              Höhe aus der Dreiecks-Ebene der Zelle (gleiche Fläche wie die Python-Dreiecke), Material des
	              Dreiecks. Freie Spalten (Platz, Tribüne, Grotte, Becken) und Zellen ohne Fels bleiben unverändert.
	  Felsbänder  Terrain:FillBlock je Block (Säulen × Bänder, Rücksprünge, Absätze, Überhänge), danach.
	  Bäume       auf flachen Stellen des Höhenfelds (massif.trees) und auf breiten Absätzen der Bänder
	              (strata.trees), Arten des Zeitalters, Detail "mid", Teile "MassifTree_<Art>" / "LedgeTree_<Art>".
	  Fälle       Wasser (Glass) oder Lava (Neon) als Teile, Eis als Terrain (Ice); Becken davor, Schaum, Gischt.
	Teile (Bäume, Fälle) zählen im Backdrop-Budget, Terrain nicht. Spieler betreten das Massiv nicht (Kulisse).
	STUDIO-TEST: Bauzeit je Zeitalter (Voxel-Blöcke), Kanten an Tribüne und Platz, Prüfwerte unten.
	Prüfwerte Python (massif.py, Stand 09.12.2026 Landschafts-Polish, gleich in allen Zeitaltern; Massif.selfTest gibt
	sie im Studio aus):
	  h(0,-400) = 166.773   h(-150,-300) = 128.500   h(200,-250) = 50.234   h(0,-330) = 50.500 frei
	  h(-300,-200) = 52.768   Raster 151 × 85 (cell 8)   Dreiecke 20436, davon ledge 8440
	  geglättet H[26][51] = 130.241   H[31][101] = 162.452   H[40][76] = 154.467
	  strata 514   block1 = -194.15 63.58 -240.01 | 18.82 25.15 32.00 | scree
	               block2 = -197.23 86.65 -244.17 | 18.82 20.99 32.00 | band
	               block3 = -199.69 106.24 -247.49 | 18.82 18.18 32.00 | cliff
	  trees 18 (erster -285.33 147.97 -643.67)   ledgeTrees 5 (erster -318.69 138.68 -274.36)
	Ändern sich Tribüne (Map.getLayout) oder Land.massif, ändern sich die Werte: neu rechnen mit massif.py.
]]

local Workspace = game:GetService("Workspace")

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local Trees = require(script.Parent.Trees)

local Massif = {}

local M31 = 2147483647

---------------------------------------------------------------------------
-- Rauschen (gleich wie massif.py)
---------------------------------------------------------------------------

--- Ganzzahl-Hash 0..1. Python-% = Luau-% (Rest mit Vorzeichen des Teilers); Produkte bleiben unter 2^53.
function Massif.hash01(i: number, j: number, seed: number): number
	local s = (seed * 1013 + i * 7919 + j * 104729) % M31
	if s <= 0 then
		s += M31 - 1
	end
	s = (s * 16807) % M31
	s = (s * 16807) % M31
	return s / M31
end
local hash01 = Massif.hash01

--- int() wie in Python: Richtung 0 abschneiden.
local function trunc(x: number): number
	return if x >= 0 then math.floor(x) else math.ceil(x)
end

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

local function vnoise(x: number, z: number, seed: number): number
	local i, j = math.floor(x), math.floor(z)
	local fx, fz = smooth(x - i), smooth(z - j)
	local a = hash01(i, j, seed)
	local b = hash01(i + 1, j, seed)
	local c = hash01(i, j + 1, seed)
	local d = hash01(i + 1, j + 1, seed)
	return (a + (b - a) * fx + (c - a) * fz + (a - b - c + d) * fx * fz) * 2 - 1
end

local function fbm(x: number, z: number, seed: number, octaves: number): number
	local s, amp, norm = 0, 1, 0
	for o = 0, octaves - 1 do
		s += vnoise(x, z, seed + o * 31) * amp
		norm += amp
		x, z, amp = x * 2.03, z * 2.03, amp * 0.5
	end
	return s / norm
end
Massif.fbm = fbm

local function segDist(ax: number, az: number, bx: number, bz: number, x: number, z: number): number
	local dx, dz = bx - ax, bz - az
	local ll = dx * dx + dz * dz
	local t = if ll <= 1e-12 then 0 else math.clamp(((x - ax) * dx + (z - az) * dz) / ll, 0, 1)
	local ex, ez = x - (ax + dx * t), z - (az + dz * t)
	return math.sqrt(ex * ex + ez * ez)
end

local function smoothstep(a: number, b: number, x: number): number
	if b == a then
		return if x >= b then 1 else 0
	end
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function hypot(a: number, b: number): number
	return math.sqrt(a * a + b * b)
end

---------------------------------------------------------------------------
-- Massiv (Rechnung)
---------------------------------------------------------------------------

--[[
	Neues Massiv eines Zeitalters. `config` = Config/Map.luau, `layout` = Map.getLayout(), `land` =
	Config/MapLook/Land.luau. Felder wie in Python: cfg, T, cx, cz, theta, fronts, backs, tops, rBack, rOut, hw, hd,
	gy, seed, peaks, ridges, grotto { halbe Breite, Radius hinten }, wing, falls { x, z, Breite, Höhe }, pools
	{ x, z, Radius }, mats, cols, ageId.
]]
function Massif.new(config: any, layout: any, land: any, ageId: string): any
	local cfg = land.massif
	local T = layout.tribune
	local M: any = { config = config, layout = layout, land = land, ageId = ageId, cfg = cfg, T = T }
	M.cx, M.cz = T.center.x, T.center.z
	M.theta = T.halfAngle
	M.fronts, M.backs, M.tops = {}, {}, {}
	for k, t in T.tiers do
		M.fronts[k], M.backs[k], M.tops[k] = t.front, t.back, t.top
	end
	M.rBack = T.back
	M.rOut = T.outer
	local pl = layout.lobby.plaza
	M.hw, M.hd = pl.xMax, -pl.zMin
	M.gy = config.backdrop.groundY
	M.seed = cfg.noise.seed
	M.peaks = cfg.peaks
	M.ridges = cfg.ridges
	M.grotto = { cfg.grotto[1] / 2, M.rBack + cfg.grotto[2] }
	M.wing = cfg.wing
	M.cache = {}
	setmetatable(M, { __index = Massif })
	local fl = cfg.falls
	M.falls = {}
	M.pools = {}
	for _, f in fl.list do
		local fall = { f[1], f[2], f[3], M:wingHeight(math.abs(f[1])) }
		table.insert(M.falls, fall)
		table.insert(M.pools, { f[1], f[2] + fl.pool + 1, fl.pool })
	end
	local te = land.terrain.ages[ageId] or land.terrain.ages.Jura
	M.mats = te.materials
	M.cols = te.colors
	return M
end

-- Tribüne in Polar-Koordinaten (Winkel ab Norden, + nach Osten): (Radius, Winkel)
function Massif.polar(M: any, x: number, z: number): (number, number)
	local dx, dz = x - M.cx, M.cz - z
	return hypot(dx, dz), math.atan2(dx, dz)
end

function Massif.tierTop(M: any, rho: number): number
	if rho < M.fronts[1] then
		return 0
	end
	for k, b in M.backs do
		if rho < b then
			return M.tops[k]
		end
	end
	return M.tops[#M.tops]
end

--- Stufen-Höhe als Rampe (Rand-Höhe neben der Tribüne ohne Treppen-Kanten): linear durch (Vorderkante Stufe 1, 0)
--- und (Hinterkante Stufe k, Oberkante Stufe k).
function Massif.tierRamp(M: any, rho: number): number
	local r0, y0 = M.fronts[1], 0
	if rho <= r0 then
		return 0
	end
	for k, r1 in M.backs do
		local y1 = M.tops[k]
		if rho <= r1 then
			return y0 + (y1 - y0) * (rho - r0) / (r1 - r0)
		end
		r0, y0 = r1, y1
	end
	return M.tops[#M.tops]
end

local function wingAt(M: any, ax: number, idx: number): number?
	local w = M.wing
	if ax <= w[1][1] then
		return w[1][idx]
	end
	for i = 1, #w - 1 do
		if w[i][1] <= ax and ax <= w[i + 1][1] then
			local t = (ax - w[i][1]) / math.max(1e-9, w[i + 1][1] - w[i][1])
			return w[i][idx] + (w[i + 1][idx] - w[i][idx]) * t
		end
	end
	return nil
end

function Massif.wingHeight(M: any, ax: number): number
	local h = wingAt(M, ax, 3)
	return if h == nil then M.wing[#M.wing][3] else h
end

--- Fuss des Massivs neben der Tribüne (Linie wing, dahinter zurückweichend).
function Massif.edgeZ(M: any, x: number): number
	local ax = math.abs(x)
	local z = wingAt(M, ax, 2)
	if z == nil then
		local last = M.wing[#M.wing]
		return last[2] - (ax - last[1]) * M.cfg.edge.slope
	end
	return z
end

--[[
	Abstände zum freien Bereich und Rand-Höhen dort (zwei Listen, gleiche Reihenfolge wie Python): 1 Platz,
	2 Tribüne, 3 Grotte, dann die Becken. Abstand 0 = frei.
]]
function Massif.freeDist(M: any, x: number, z: number): ({ number }, { number })
	local cfg = M.cfg
	local ds, rims = {}, {}
	-- Platz und Gelände südlich der Massiv-Kante
	local dp = M:edgeZ(x) - z
	table.insert(ds, math.max(0, dp))
	table.insert(rims, if math.abs(x) <= M.hw then cfg.plazaRim else 0)
	local rho, phi = M:polar(x, z)
	-- Tribüne (Kreis-Ausschnitt bis zur Felswand)
	local ap = math.abs(phi)
	local dsec
	if ap <= M.theta then
		dsec = math.max(0, rho - M.rOut)
	else
		local da = ap - M.theta
		if da >= math.pi / 2 then
			dsec = rho
		else
			local along, across = rho * math.cos(da), rho * math.sin(da)
			dsec = if along <= M.rOut then across else hypot(across, along - M.rOut)
		end
	end
	local rimS = M:tierRamp(rho) + cfg.rim
	if ap <= M.theta and rho >= M.rBack then
		rimS = M.tops[#M.tops]
	end
	table.insert(ds, dsec)
	table.insert(rims, rimS)
	-- Grotte hinter der obersten Stufe (Mitte)
	local gw, gr = M.grotto[1], M.grotto[2]
	local lat = math.abs(rho * math.sin(phi))
	local rad = rho * math.cos(phi)
	local dg = if rad > M.rBack - 4 then hypot(math.max(0, lat - gw), math.max(0, rad - gr)) else 1e9
	table.insert(ds, dg)
	table.insert(rims, M.tops[#M.tops])
	-- Becken der Fälle
	for _, p in M.pools do
		table.insert(ds, math.max(0, hypot(x - p[1], z - p[2]) - p[3]))
		table.insert(rims, 0)
	end
	return ds, rims
end

--- Frei (Platz, Tribüne, Grotte, Becken)?
function Massif.isFree(M: any, x: number, z: number): boolean
	local ds = M:freeDist(x, z)
	for _, d in ds do
		if d <= 0 then
			return true
		end
	end
	return false
end

local function profile(d: number, jump: number, falloff: number, slope: number): number
	return jump * (1 - math.exp(-d / falloff)) + slope * d
end

function Massif.mountains(M: any, x: number, z: number): number
	local cfg = M.cfg
	local w = cfg.warp
	local wx = x + fbm(x / w.scale, z / w.scale, M.seed + 7, 3) * w.amp
	local wz = z + fbm(x / w.scale + 9.3, z / w.scale - 4.1, M.seed + 13, 3) * w.amp
	local best = 0
	local k = cfg.peakShape
	for _, p in M.peaks do
		local t = hypot(wx - p[1], wz - p[2]) / p[4]
		if t < 1 then
			best = math.max(best, p[3] * (1 - t) ^ k)
		end
	end
	for _, r in M.ridges do
		local pa, pb = M.peaks[r[1]], M.peaks[r[2]]
		local width = r[3]
		local ax, az, ha = pa[1], pa[2], pa[3]
		local bx, bz, hb = pb[1], pb[2], pb[3]
		local dx, dz = bx - ax, bz - az
		local ll = dx * dx + dz * dz
		local u = math.clamp(((wx - ax) * dx + (wz - az) * dz) / ll, 0, 1)
		local s = hypot(wx - (ax + dx * u), wz - (az + dz * u))
		if s < width then
			local hh = (ha + (hb - ha) * u) * (0.8 + 0.2 * math.abs(2 * u - 1))
			best = math.max(best, hh * (1 - s / width) ^ 1.3)
		end
	end
	-- Kessel um die Tribüne (Felsbänder hinten und Ringe): dort keine Gipfel, sie steigen erst dahinter auf
	local basin = cfg.basin
	local rho, phi = M:polar(x, z)
	local w = (1 - smoothstep(math.rad(basin[3]) - 0.12, math.rad(basin[3]), math.abs(phi)))
		* (1 - smoothstep(M.rBack + basin[1], M.rBack + basin[2], rho))
	return best * (1 - w)
end

--- Ring ri (ab 0) der Felsbänder beim Winkel a: (Radius, Höhe der Oberkante).
function Massif.ringRh(M: any, ri: number, a: number): (number, number)
	local st = M.cfg.strata
	local ring = st.rings[ri + 1]
	local dist, height, half, wave = ring[1], ring[2], math.rad(ring[3]), ring[4]
	local r = M.rBack + dist + fbm(a * 3.1 + ri * 5, ri * 1.7, M.seed + 333, 2) * wave
	local e = math.min(1, math.abs(a) / half)
	local k = 1 - smoothstep(1 - st.taper, 1, e) * 0.55
	return r, height * k + fbm(a * 7 + ri, 3.3, M.seed + 334, 2) * st.ringNoise
end

--[[
	Höchste Gelände-Höhe unter den Felsbändern hinten und in den Ringen (0 <= Abstand hinter der Wand < strata.depth):
	Fuss der Wand + 2, so liegt das Gelände dort ganz im untersten Band (keine Zacken zwischen den Bändern). Fuss
	hinten = oberste Stufe - 1, Ring = Höhe 4 vor dem Ring - 6 (wie strataBlocks). Sonst 1e9.
]]
function Massif.wallCap(M: any, rho: number, phi: number): number
	local st = M.cfg.strata
	local dep = st.depth
	local cap = 1e9
	local dBack = rho - (M.rBack + 0.2)
	if math.abs(phi) <= M.theta and dBack >= 0 and dBack < dep then
		cap = M.tops[#M.tops] + 1
	end
	for ri, ring in st.rings or {} do
		if math.abs(phi) <= math.rad(ring[3]) then
			local r = M:ringRh(ri - 1, phi)
			local d = rho - r
			if d >= 0 and d < dep then
				local fx, fz = M.cx + math.sin(phi) * (r - 4), M.cz - math.cos(phi) * (r - 4)
				local hf = M:height(fx, fz)
				cap = math.min(cap, hf - 4)
			end
		end
	end
	return cap
end

--- Terrasse hinter jeder Wand der Felsbänder (Höhe oder -1e9).
function Massif.plateau(M: any, rho: number, phi: number): number
	local st = M.cfg.strata
	local pw, fall = st.plateau[1], st.plateau[2]
	local best = -1e9
	local walls = { { M.rBack + 0.2, M.tops[#M.tops] + st.backHeight, M.theta } }
	for ri, ring in st.rings or {} do
		local r, hh = M:ringRh(ri - 1, phi)
		table.insert(walls, { r, hh, math.rad(ring[3]) })
	end
	for _, wl in walls do
		local r, hh, half = wl[1], wl[2], wl[3]
		local d = rho - r
		if d >= st.depth then
			local w = 1 - smoothstep(half - 0.05, half + 0.02, math.abs(phi))
			if w > 0 then
				local y = hh - 1.5 - math.max(0, d - pw) * fall
				best = math.max(best, M.gy + (y - M.gy) * w)
			end
		end
	end
	return best
end

--- (Höhe, frei?) an einem Punkt. Gemerkt je (x, z).
function Massif.height(M: any, x: number, z: number): (number, boolean)
	local row = M.cache[x]
	if row == nil then
		row = {}
		M.cache[x] = row
	end
	local hit = row[z]
	if hit then
		return hit[1], hit[2]
	end
	local cfg = M.cfg
	local ds, rims = M:freeDist(x, z)
	local free = false
	for _, d in ds do
		if d <= 0 then
			free = true
			break
		end
	end
	if free then
		local rho, phi = M:polar(x, z)
		local inside = math.abs(phi) <= M.theta and rho <= M.rOut and z < -M.hd
		local inGrotto = ds[3] <= 0
		local y = if inside or inGrotto then M:tierTop(rho) - 1.5 else M.gy - 1
		row[z] = { y, true }
		return y, true
	end
	local c = cfg.cliff
	local lim = cfg.limit
	local base, limit, dmin = math.huge, math.huge, math.huge
	for i, d in ds do
		local rim = rims[i]
		-- Tribüne und Grotte (2, 3): die ersten shift Studs bleiben auf Rand-Höhe (dort stehen die Felsbänder)
		local dShift = if i == 2 or i == 3 then math.max(0, d - c.shift) else d
		base = math.min(base, rim + math.min(c.cap, profile(dShift, c.jump, c.falloff, c.slope)))
		limit = math.min(limit, rim + profile(d, lim.jump, lim.falloff, lim.slope))
		dmin = math.min(dmin, d)
	end
	local h = math.max(base, M:mountains(x, z))
	local n = cfg.noise
	local wgt = smoothstep(0, 26, dmin)
	h += (fbm(x / n.scale, z / n.scale, M.seed, 4) * n.amp + fbm(x / n.fineScale, z / n.fineScale, M.seed + 101, 2) * n.fineAmp) * wgt
	h = math.min(h, limit)
	-- Felsbänder: Höhe auf Stufen ziehen
	local tr = cfg.terrace
	local step = tr.step
	local t = h / step
	local f = t - math.floor(t)
	local ht = step * (math.floor(t) + f ^ tr.sharp)
	local snow = cfg.snowLine[1]
	local mix = tr.mix * (1 - smoothstep(snow - 20, snow + 40, h)) * smoothstep(0, 10, dmin)
	h = h + (ht - h) * mix
	-- Unter den Felsbändern (hinten, Ringe) bleibt das Gelände am Fuss der Wand, dahinter die Terrasse
	local rho, phi = M:polar(x, z)
	h = math.min(h, M:wallCap(rho, phi))
	h = math.max(h, math.min(M:plateau(rho, phi), limit + 40))
	-- Rinnen der Fälle (vom Fall nach Norden ins Massiv)
	local gully = cfg.falls.gully
	local gd, gw, gl = gully[1], gully[2], gully[3]
	for _, fl in M.falls do
		local sd = segDist(fl[1], fl[2], fl[1] * 1.15, fl[2] - gl, x, z)
		if sd < gw then
			h -= gd * (1 - sd / gw) * smoothstep(0, 12, dmin)
		end
	end
	-- Enden ausblenden
	local fa = cfg.fade
	local k = 1 - smoothstep(fa[1], fa[2], math.abs(x))
	h = M.gy + (h - M.gy) * k
	row[z] = { h, false }
	return h, false
end

--- Raster-Punkte: xs (West nach Ost), zs (ab Platz-Hinterkante nach Norden).
function Massif.grid(M: any): ({ number }, { number })
	local cell = M.cfg.cell
	local ex = M.cfg.extent
	local xs, zs = {}, {}
	local x = ex[1]
	while x <= ex[2] + 1e-6 do
		table.insert(xs, x)
		x += cell
	end
	local z = -M.hd
	while z >= ex[3] - 1e-6 do
		table.insert(zs, z)
		z -= cell
	end
	return xs, zs
end

--[[
	Raster-Höhen wie heights() in Python: H[j][i] = Höhe, F[j][i] = frei (j, i ab 1). h(x, z) an den Rasterpunkten,
	dann geglättet (smooth { radius, passes }): jeder Fels-Punkt wird mit seinen Fels-Nachbarn gemittelt
	(Dreiecks-Gewichte radius + 1 - |k|, erst entlang x, dann entlang z), freie Punkte bleiben.
]]
function Massif.heights(M: any): ({ number }, { number }, { { number } }, { { boolean } })
	if M.gridData then
		local g = M.gridData
		return g.xs, g.zs, g.H, g.F
	end
	local xs, zs = M:grid()
	local nx, nz = #xs, #zs
	local H: { { number } }, F: { { boolean } } = {}, {}
	for j, z in zs do
		H[j], F[j] = {}, {}
		for i, x in xs do
			local h, free = M:height(x, z)
			H[j][i], F[j][i] = h, free
		end
	end
	local sm = M.cfg.smooth
	local r = math.floor(sm.radius)
	for _ = 1, math.floor(sm.passes) do
		for axis = 0, 1 do
			local out: { { number } } = {}
			for j = 1, nz do
				local row = table.clone(H[j])
				for i = 1, nx do
					if not F[j][i] then
						local s, wsum = 0, 0
						for k = -r, r do
							local ii, jj = i + k, j
							if axis == 1 then
								ii, jj = i, j + k
							end
							if ii >= 1 and ii <= nx and jj >= 1 and jj <= nz and not F[jj][ii] then
								local w = r + 1 - math.abs(k)
								s += H[jj][ii] * w
								wsum += w
							end
						end
						row[i] = s / wsum
					end
				end
				out[j] = row
			end
			H = out
		end
	end
	M.gridData = { xs = xs, zs = zs, H = H, F = F }
	return xs, zs, H, F
end

--- Rolle -> Terrain-Material des Zeitalters.
function Massif.material(M: any, role: string): Enum.Material
	return Blocks.material(M.mats[role] or M.mats.rock)
end

function Massif.roleOf(M: any, ym: number, ny: number, x: number, z: number): string
	local cfg = M.cfg
	local sl = cfg.snowLine
	local line = sl[1] + fbm(x / 70, z / 70, M.seed + 55, 2) * sl[2]
	if (ym > line and ny > 0.4) or ym > line + 70 then
		return "cap"
	end
	if ny > 0.8 then
		return "ledge"
	end
	if ny > 0.55 and ym < 60 then
		return "scree"
	end
	if cfg.bands <= 0 then
		return "cliff"
	end
	local b = math.floor((ym + fbm(x / 40, z / 40, M.seed + 77, 2) * 5) / cfg.bands)
	return if b % 3 == 2 then "band" else "cliff"
end

--- Neigung (y der Normalen, nach oben gedreht) eines Dreiecks.
local function normalY(a: { number }, b: { number }, c: { number }): number
	local e1x, e1y, e1z = b[1] - a[1], b[2] - a[2], b[3] - a[3]
	local e2x, e2y, e2z = c[1] - a[1], c[2] - a[2], c[3] - a[3]
	local nx = e1y * e2z - e1z * e2y
	local ny = e1z * e2x - e1x * e2z
	local nz = e1x * e2y - e1y * e2x
	local ln = math.sqrt(nx * nx + ny * ny + nz * nz)
	if ln == 0 then
		ln = 1
	end
	return math.abs(ny / ln)
end

--[[
	Zellen des Rasters wie faces() in Python: je Zelle (i, j ab 1) nil (kein Fels) oder
	{ h = { h0, h1, h2, h3 }, diag = "02" | "13", roles = { Dreieck 1, Dreieck 2 } }. Ecken: 0 = (x_i, z_j),
	1 = (x_i+1, z_j), 2 = (x_i+1, z_j+1), 3 = (x_i, z_j+1); z_j+1 liegt nördlich. Sammelt M.ledges
	{ x, y, z, ny } (Dreiecke mit Rolle ledge) für die Baum-Plätze.
]]
function Massif.cells(M: any): any
	if M.cellData then
		return M.cellData
	end
	local xs, zs, H, F = M:heights()
	local cells = {}
	M.ledges = {}
	local gyTop = M.gy + 0.25
	for j = 1, #zs - 1 do
		cells[j] = {}
		for i = 1, #xs - 1 do
			local hs = { H[j][i], H[j][i + 1], H[j + 1][i + 1], H[j + 1][i] }
			local fs = { F[j][i], F[j][i + 1], F[j + 1][i + 1], F[j + 1][i] }
			if fs[1] and fs[2] and fs[3] and fs[4] then
				continue
			end
			if hs[1] <= gyTop and hs[2] <= gyTop and hs[3] <= gyTop and hs[4] <= gyTop then
				continue
			end
			local p = {
				{ xs[i], hs[1], zs[j] },
				{ xs[i + 1], hs[2], zs[j] },
				{ xs[i + 1], hs[3], zs[j + 1] },
				{ xs[i], hs[4], zs[j + 1] },
			}
			local tris, diag
			if math.abs(hs[1] - hs[3]) <= math.abs(hs[2] - hs[4]) then
				tris, diag = { { p[1], p[2], p[3] }, { p[1], p[3], p[4] } }, "02"
			else
				tris, diag = { { p[1], p[2], p[4] }, { p[2], p[3], p[4] } }, "13"
			end
			-- Rolle je Zelle (beide Dreiecke gleich): mittlere Neigung und Höhe der Zelle, Mitte der Zelle
			local nys = { normalY(tris[1][1], tris[1][2], tris[1][3]), normalY(tris[2][1], tris[2][2], tris[2][3]) }
			local yCell = (hs[1] + hs[2] + hs[3] + hs[4]) / 4
			local role = M:roleOf(yCell, (nys[1] + nys[2]) / 2, (xs[i] + xs[i + 1]) / 2, (zs[j] + zs[j + 1]) / 2)
			local roles = {}
			for t, tri in tris do
				local a, b, c = tri[1], tri[2], tri[3]
				local ny = nys[t]
				local mx = (a[1] + b[1] + c[1]) / 3
				local my = (a[2] + b[2] + c[2]) / 3
				local mz = (a[3] + b[3] + c[3]) / 3
				roles[t] = role
				if role == "ledge" then
					table.insert(M.ledges, { mx, my, mz, ny })
				end
			end
			cells[j][i] = { h = hs, diag = diag, roles = roles }
		end
	end
	M.cellData = { xs = xs, zs = zs, cells = cells }
	return M.cellData
end

--- Höhe und Rolle an einem Punkt aus der Dreiecks-Ebene seiner Zelle (nil = kein Fels).
function Massif.surfaceAt(M: any, x: number, z: number): (number?, string?)
	local cd = M:cells()
	local xs, zs = cd.xs, cd.zs
	local cell = M.cfg.cell
	local i = math.floor((x - xs[1]) / cell) + 1
	local j = math.floor((zs[1] - z) / cell) + 1
	local row = cd.cells[j]
	local c = row and row[i]
	if c == nil then
		return nil, nil
	end
	local u = math.clamp((x - xs[i]) / cell, 0, 1)
	local v = math.clamp((zs[j] - z) / cell, 0, 1)
	local h = c.h
	if c.diag == "02" then
		if u >= v then
			return h[1] + (h[2] - h[1]) * u + (h[3] - h[2]) * v, c.roles[1]
		end
		return h[1] + (h[3] - h[4]) * u + (h[4] - h[1]) * v, c.roles[2]
	end
	if u + v <= 1 then
		return h[1] + (h[2] - h[1]) * u + (h[4] - h[1]) * v, c.roles[1]
	end
	return h[3] + (h[4] - h[3]) * (1 - u) + (h[2] - h[3]) * (1 - v), c.roles[2]
end

local function sortTuples(list: { { number } })
	table.sort(list, function(a, b)
		for k = 1, 4 do
			if a[k] ~= b[k] then
				return a[k] < b[k]
			end
		end
		return false
	end)
end

--- Bäume auf flachen Stellen des Höhenfelds: { { x, y, z } } (nach cells()).
function Massif.treeSpots(M: any): { { number } }
	M:cells()
	local tc = M.cfg.trees
	local snow = M.cfg.snowLine[1]
	local cands = {}
	for _, l in M.ledges do
		local x, y, z, ny = l[1], l[2], l[3], l[4]
		if not (ny < 0.9 or y < tc.minHeight or y > snow - tc.snowGap) then
			table.insert(cands, { hash01(trunc(x), trunc(z), tc.seed), x, y, z })
		end
	end
	sortTuples(cands)
	local out = {}
	for _, c in cands do
		if #out >= tc.count then
			break
		end
		local x, y, z = c[2], c[3], c[4]
		local ok = true
		for _, o in out do
			if hypot(x - o[1], z - o[3]) < tc.spacing then
				ok = false
				break
			end
		end
		if ok then
			for _, f in M.falls do
				if math.abs(x - f[1]) < 26 and z > f[2] - 110 then
					ok = false
					break
				end
			end
		end
		if ok then
			table.insert(out, { x, y, z })
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Felsbänder
---------------------------------------------------------------------------

--- Grenzen der Bänder (überall gleich hoch), Liste ab 1 (Python-Index bi = Luau bi + 1).
function Massif.bandEdges(M: any): { number }
	local st = M.cfg.strata
	local out = { -4 }
	local i = 0
	while out[#out] < 420 do
		local t = st.thickness
		table.insert(out, out[#out] + t[1] + (t[2] - t[1]) * hash01(i, 3, M.seed + 211))
		i += 1
	end
	return out
end

local function reversed(list: { any }): { any }
	local out = {}
	for i = #list, 1, -1 do
		table.insert(out, list[i])
	end
	return out
end

--- Wand-Linien: { pts = { { x, z } }, hs = { Höhe }, base = Sockel (nil = Ring), kind }.
function Massif.paths(M: any): { any }
	local st = M.cfg.strata
	local top4 = M.tops[#M.tops]
	local backH = top4 + st.backHeight
	local paths = {}
	-- hinten: Bogen hinter der obersten Stufe (von West nach Ost)
	local rw = M.rBack + 0.2
	local n = math.max(2, math.ceil(2 * M.theta * rw / st.column))
	local pts, hs = {}, {}
	for i = 0, n do
		local a = -M.theta + 2 * M.theta * i / n
		table.insert(pts, { M.cx + math.sin(a) * rw, M.cz - math.cos(a) * rw })
		table.insert(hs, backH)
	end
	table.insert(paths, { pts = pts, hs = hs, base = top4 - 1, kind = "back" })
	-- Seiten: entlang der Seitenlinie (aussen), von der Platz-Kante bis hinten
	local side = M.config.lobby.tribune.side[1]
	for _, d in { -1, 1 } do
		local a = d * M.theta
		local r0 = (M.cz + M.hd + math.sin(M.theta) * side) / math.cos(M.theta)
		local r1 = M.rBack + 6
		local m = math.max(2, math.ceil((r1 - r0) / st.column))
		local sp, sh = {}, {}
		for i = 0, m do
			local r = r0 + (r1 - r0) * i / m
			local x = M.cx + math.sin(a) * r + d * math.cos(M.theta) * side
			local z = M.cz - math.cos(a) * r + math.sin(M.theta) * side
			table.insert(sp, { x, z })
			table.insert(sh, M.wing[1][3] + (backH - M.wing[1][3]) * (i / m) ^ 1.4)
		end
		if d > 0 then
			sp, sh = reversed(sp), reversed(sh)
		end
		table.insert(paths, { pts = sp, hs = sh, base = -4, kind = "side" })
	end
	-- weitere Ringe weiter oben (gewellt, Enden flacher)
	for ri, ring in st.rings or {} do
		local half = math.rad(ring[3])
		local r0 = M.rBack + ring[1]
		local rn = math.max(2, math.ceil(2 * half * r0 / (st.column * 1.3)))
		local rp, rh = {}, {}
		for i = 0, rn do
			local a = -half + 2 * half * i / rn
			local r, hh = M:ringRh(ri - 1, a)
			table.insert(rp, { M.cx + math.sin(a) * r, M.cz - math.cos(a) * r })
			table.insert(rh, hh)
		end
		table.insert(paths, { pts = rp, hs = rh, base = nil, kind = "ring" })
	end
	-- neben dem Platz: Linie wing (gespiegelt), Wand schaut nach Süden
	for _, d in { -1, 1 } do
		local wp, wh = {}, {}
		for _, w in M.wing do
			table.insert(wp, { d * w[1], w[2] })
			table.insert(wh, w[3])
		end
		local fp, fh = {}, {}
		for i = 1, #wp - 1 do
			local x0, z0, x1, z1 = wp[i][1], wp[i][2], wp[i + 1][1], wp[i + 1][2]
			local ln = hypot(x1 - x0, z1 - z0)
			local k = math.max(1, math.ceil(ln / st.column))
			for jj = 0, k - 1 do
				local t = jj / k
				table.insert(fp, { x0 + (x1 - x0) * t, z0 + (z1 - z0) * t })
				table.insert(fh, wh[i] + (wh[i + 1] - wh[i]) * t)
			end
		end
		table.insert(fp, wp[#wp])
		table.insert(fh, wh[#wh])
		if d < 0 then
			fp, fh = reversed(fp), reversed(fh)
		end
		table.insert(paths, { pts = fp, hs = fh, base = -4, kind = "wing" })
	end
	return paths
end

--- Glatte Fels-Flächen hinter der obersten Stufe: { { Winkel, Breite, Bänder } }.
function Massif.cutFaces(M: any): { { number } }
	local out = {}
	local row = M.T.slots[#M.T.slots]
	for _, c in M.cfg.strata.cutFaces do
		table.insert(out, { (row[c[1]].angle + row[c[2]].angle) / 2, c[3], c[4] })
	end
	return out
end

--- Tiefe eines Blocks so kürzen, dass er nicht in die Tribüne ragt (Ecken und Mitte geprüft).
function Massif.clipDepth(M: any, mx: number, mz: number, tx: number, tz: number, nx: number, nz: number, seg: number, front: number, dep: number): number
	while dep >= 2 do
		local ok = true
		for _, u in { -0.5, 0, 0.5 } do
			for _, v in { front, front + dep / 2, front + dep } do
				local x = mx + tx * (seg + 3) * u + nx * v
				local z = mz + tz * (seg + 3) * u + nz * v
				local rho, phi = M:polar(x, z)
				if math.abs(phi) < M.theta + 2.5 / math.max(rho, 1) and rho < M.rOut + 4 then
					ok = false
				end
			end
		end
		if ok then
			return dep
		end
		dep -= 4
	end
	return 0
end

--[[
	Blöcke der Felsbänder: { { cf = CFrame (lokal), size = Vector3, role } } in gleicher Reihenfolge wie Python.
	Sammelt M.strataLedges { x, y, z, Breite } (breite Absätze, Platz für Bäume).
]]
function Massif.strataBlocks(M: any): { any }
	if M.strataCache then
		return M.strataCache
	end
	local st = M.cfg.strata
	local edges = M:bandEdges()
	local nEdges = #edges
	local cuts = M:cutFaces()
	M.strataLedges = {}
	local gw = M.grotto[1] + 2
	local out = {}
	local top4 = M.tops[#M.tops]
	local seed = M.seed
	for pIndex, path in M:paths() do
		local pi = pIndex - 1
		local pts, hs, kind = path.pts, path.hs, path.kind
		for ii = 1, #pts - 1 do
			local i = ii - 1
			local x0, z0, x1, z1 = pts[ii][1], pts[ii][2], pts[ii + 1][1], pts[ii + 1][2]
			local seg = hypot(x1 - x0, z1 - z0)
			if seg < 0.5 then
				continue
			end
			local tx, tz = (x1 - x0) / seg, (z1 - z0) / seg
			local nx, nz = tz, -tx
			local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
			if kind == "wing" then
				if nz > 0 then
					nx, nz = -nx, -nz
				end
			elseif kind == "back" or kind == "ring" then
				local rr = hypot(mx - M.cx, mz - M.cz)
				nx, nz = (mx - M.cx) / rr, (mz - M.cz) / rr
			else
				local _, phiT = M:polar(mx + nx * 6, mz + nz * 6)
				if math.abs(phiT) < M.theta then
					nx, nz = -nx, -nz
				end
			end
			local height = (hs[ii] + hs[ii + 1]) / 2
			local rho, phi = M:polar(mx, mz)
			local lat = math.abs(rho * math.sin(phi))
			local cut: number? = nil
			if kind == "back" then
				for _, c in cuts do
					if math.abs(phi - c[1]) * rho < c[2] / 2 then
						cut = c[3]
					end
				end
			end
			local inGrotto = kind == "back" and lat < gw / 2 + 4
			if kind == "wing" then
				for _, f in M.falls do
					if math.abs(mx - f[1]) < f[3] + 4 then
						cut = 99 -- hinter dem Fall: glatte Wand ohne Rücksprung
						break
					end
				end
			end
			local yaw = math.atan2(-nx, -nz)
			local cid = pi * 1000 + i
			local sb = 0
			local yBase: number = path.base or 0
			if kind == "back" then
				yBase = top4 - 1
			elseif kind == "ring" then
				-- Sockel: Höhenfeld vor dem Ring (die Bänder stehen auf dem Hang)
				local hb = M:height(mx - nx * 4, mz - nz * 4)
				yBase = hb - 6
			end
			-- bi = Python-Index (ab 0); Grenze bi = edges[bi + 1]
			local b0 = 0
			while edges[b0 + 2] <= yBase + 0.5 do
				b0 += 1
			end
			local j = 0
			local bi = b0
			local hCol = height + (hash01(cid, 1, seed) - 0.5) * 2 * st.jitter[2]
			local carry: number? = nil -- Unterkante eines zu dünnen untersten Stücks (geht ins nächste Band)
			while bi < nEdges - 1 do
				local y0 = if carry == nil then math.max(edges[bi + 1], yBase) else carry :: number
				local y1 = math.min(edges[bi + 2], hCol)
				if y1 - y0 < 2 then
					if j == 0 and carry == nil and edges[bi + 2] < hCol then
						carry = y0
						bi += 1
						continue
					end
					break
				end
				carry = nil
				local flat = cut ~= nil and j < (cut :: number)
				if j > 0 and not flat then
					local add = st.setback[1] + (st.setback[2] - st.setback[1]) * hash01(bi, 5, seed + 3)
					-- Absatz und Überhang je Wand und Band (durchgehend), nicht je Säule
					if hash01(pi, 20 + bi, seed) < st.ledge[1] then
						add += st.ledge[2]
						-- breiter Absatz: Platz für einen Baum
						if (kind == "back" or kind == "ring" or kind == "wing") and y0 > 40 then
							table.insert(M.strataLedges, { mx + nx * (sb + add / 2), y0, mz + nz * (sb + add / 2), add })
						end
					end
					if hash01(pi, 60 + bi, seed) < st.overhang[1] and y0 > M:tierTop(rho) + 10 then
						add = -st.overhang[2]
					end
					sb += add
				end
				local jf = if flat then 0 else (hash01(cid, 30 + j, seed) - 0.5) * 2 * st.jitter[1]
				local front = if j == 0 then math.max(0, sb + jf) else sb + jf
				local skip = false
				if inGrotto and y0 < top4 + 30 + 10 then
					skip = true
				end
				local dep = st.depth
				if not skip and kind == "wing" then
					dep = M:clipDepth(mx, mz, tx, tz, nx, nz, seg, front, dep)
					if dep < 2 then
						skip = true
					end
				end
				if not skip then
					local cxp = mx + nx * (front + dep / 2)
					local czp = mz + nz * (front + dep / 2)
					local yj = if flat then 0 else math.rad((hash01(cid, 40 + j, seed) - 0.5) * 2 * st.jitter[2])
					local rl = if flat then 0 else math.rad((hash01(cid, 50 + j, seed) - 0.5) * 2 * st.jitter[3])
					local cf = CFrame.new(cxp, (y0 + y1) / 2, czp) * CFrame.Angles(0, yaw + yj, 0) * CFrame.Angles(0, 0, rl)
					local role = if bi % 3 == 1 then "band" elseif bi % 5 == 3 then "scree" else "cliff"
					table.insert(out, { cf = cf, size = Vector3.new(seg + 3, y1 - y0, dep), role = role })
				end
				bi += 1
				j += 1
			end
		end
	end
	M.strataCache = out
	return out
end

--- Bäume auf breiten Absätzen der Felsbänder (nach strataBlocks): { { x, y, z } }.
function Massif.strataTreeSpots(M: any): { { number } }
	M:strataBlocks()
	local tc = M.cfg.strata.trees
	local snow = M.cfg.snowLine[1]
	local cands = {}
	for _, l in M.strataLedges do
		local x, y, z = l[1], l[2], l[3]
		if y < snow - 30 then
			local _, free = M:height(x, z)
			if not free then
				table.insert(cands, { hash01(trunc(x), trunc(z), 97), x, y, z })
			end
		end
	end
	sortTuples(cands)
	local out = {}
	for _, c in cands do
		if #out >= tc.count then
			break
		end
		local x, y, z = c[2], c[3], c[4]
		local ok = true
		for _, o in out do
			if hypot(x - o[1], z - o[3]) < tc.spacing then
				ok = false
				break
			end
		end
		if ok then
			for _, f in M.falls do
				if math.abs(x - f[1]) < 20 and z > f[2] - 40 then
					ok = false
					break
				end
			end
		end
		if ok then
			table.insert(out, { x, y, z })
		end
	end
	return out
end

--- Punkt im Fels des Massivs (höher als der Boden + margin)? Für LandDetail/Plan (in_massif).
function Massif.contains(M: any, x: number, z: number, margin: number?): boolean
	local h, free = M:height(x, z)
	return (not free) and h > M.gy + (margin or 1)
end

---------------------------------------------------------------------------
-- Bau
---------------------------------------------------------------------------

local function floorTo(v: number, step: number): number
	return math.floor(v / step) * step
end

local function ceilTo(v: number, step: number): number
	return math.ceil(v / step) * step
end

--[[
	Höhenfeld als Terrain schreiben (ReadVoxels/WriteVoxels in Blöcken). `origin` = Nullpunkt des Zeitalters (nur
	Verschiebung). Rückgabe: Zahl der geschriebenen Blöcke.
]]
function Massif.writeTerrain(M: any, origin: CFrame): number
	local terrain = Workspace.Terrain
	local cd = M:cells()
	local xs, zs = cd.xs, cd.zs
	local VOX = 4
	local nb = M.cfg.blockVoxels or 64
	local o = origin.Position
	local te = M.land.terrain
	local yBottom = floorTo(M.gy - (te.baseDepth or 12) + o.Y, VOX)
	-- Weltbereich (auf das Voxel-Raster gerundet)
	local wx0 = floorTo(xs[1] + o.X, VOX)
	local wx1 = ceilTo(xs[#xs] + o.X, VOX)
	local wz0 = floorTo(zs[#zs] + o.Z, VOX)
	local wz1 = ceilTo(zs[1] + o.Z, VOX)
	local mats: { [string]: Enum.Material } = {}
	local function matOf(role: string): Enum.Material
		local m = mats[role]
		if m == nil then
			m = M:material(role)
			mats[role] = m
		end
		return m
	end
	local written = 0
	local bx = wx0
	while bx < wx1 do
		local bx1 = math.min(bx + nb * VOX, wx1)
		local bz = wz0
		while bz < wz1 do
			local bz1 = math.min(bz + nb * VOX, wz1)
			-- Spalten dieses Blocks: Höhe und Rolle (nil = unverändert lassen)
			local nxv = (bx1 - bx) / VOX
			local nzv = (bz1 - bz) / VOX
			local colH: { [number]: { [number]: number } } = {}
			local colRole: { [number]: { [number]: string } } = {}
			local maxH = -math.huge
			local any = false
			for ix = 1, nxv do
				colH[ix], colRole[ix] = {}, {}
				local lx = bx + (ix - 0.5) * VOX - o.X
				for iz = 1, nzv do
					local lz = bz + (iz - 0.5) * VOX - o.Z
					local h, role = M:surfaceAt(lx, lz)
					if h and role and not M:isFree(lx, lz) then
						colH[ix][iz] = h
						colRole[ix][iz] = role
						maxH = math.max(maxH, h)
						any = true
					end
				end
			end
			if any then
				local yTop = ceilTo(maxH + o.Y + VOX, VOX)
				local region = Region3.new(Vector3.new(bx, yBottom, bz), Vector3.new(bx1, yTop, bz1))
				local materials, occupancies = terrain:ReadVoxels(region, VOX)
				local size = materials.Size
				for ix = 1, size.X do
					local hRow, rRow = colH[ix], colRole[ix]
					if hRow == nil then
						continue
					end
					for iz = 1, size.Z do
						local h = hRow[iz]
						if h == nil then
							continue
						end
						local m = matOf(rRow[iz])
						local hw = h + o.Y
						for iy = 1, size.Y do
							local yLow = yBottom + (iy - 1) * VOX
							local occ = math.clamp((hw - yLow) / VOX, 0, 1)
							if occ <= 0.02 then
								materials[ix][iy][iz] = Enum.Material.Air
								occupancies[ix][iy][iz] = 0
							else
								materials[ix][iy][iz] = m
								occupancies[ix][iy][iz] = occ
							end
						end
					end
				end
				terrain:WriteVoxels(region, VOX, materials, occupancies)
				written += 1
			end
			bz = bz1
		end
		bx = bx1
	end
	return written
end

--[[
	Ganzes Massiv bauen: Terrain (Höhenfeld, Felsbänder, Eis), Bäume, Fälle. `ctx` = Bau-Kontext der Region (Map-Rahmen,
	gemeinsamer Zähler), `parent` = Ordner, `theme` = Theme des Zeitalters, `origin` = Nullpunkt (Welt).
	Rückgabe: Zahl der Teile (Bäume, Fälle), die im Backdrop-Budget zählen.
]]
function Massif.build(M: any, ctx: Blocks.Ctx, parent: Instance, theme: any, origin: CFrame): number
	local n0 = Blocks.count(ctx)
	local terrain = Workspace.Terrain
	local land = M.land
	local folder = Instance.new("Folder")
	folder.Name = "Massif"
	folder.Parent = parent
	local k = Blocks.sub(ctx, folder)

	-- Höhenfeld
	local ok, err = pcall(function()
		M:writeTerrain(origin)
	end)
	if not ok then
		warn(`[Map] {M.ageId}/Massif: Terrain fehlgeschlagen: {err}`)
	end

	-- Bäume auf Absätzen des Höhenfelds (Arten des Zeitalters, Detail mid)
	local fo = land.forest
	local kinds = fo.ages[M.ageId] or fo.ages.Jura
	local tc = M.cfg.trees
	for idx, p in M:treeSpots() do
		local i = idx - 1
		local kind = kinds[(i % #kinds) + 1].kind
		local size = fo.sizes[tc.sizes[(i % #tc.sizes) + 1]]
		local frame = CFrame.new(p[1], p[2] - 0.5, p[3]) * CFrame.Angles(0, math.rad((i * 67) % 360), 0)
		Trees.buildAt(k, folder, frame, kind, size, "mid", theme, fo, "MassifTree_" .. kind)
	end

	-- Felsbänder (Terrain:FillBlock) und Bäume auf ihren breiten Absätzen
	local blocks = M:strataBlocks()
	for idx, p in M:strataTreeSpots() do
		local i = idx - 1
		local kind = kinds[((i + 1) % #kinds) + 1].kind
		local frame = CFrame.new(p[1], p[2] - 0.3, p[3]) * CFrame.Angles(0, math.rad((i * 83) % 360), 0)
		Trees.buildAt(k, folder, frame, kind, fo.sizes[(i % 2) + 1], "mid", theme, fo, "LedgeTree_" .. kind)
	end
	local okB, errB = pcall(function()
		for _, b in blocks do
			terrain:FillBlock(origin * b.cf, b.size, M:material(b.role))
		end
	end)
	if not okB then
		warn(`[Map] {M.ageId}/Massif: Felsbänder fehlgeschlagen: {errB}`)
	end

	-- Fälle: über die Felsbänder in das Becken davor (Wasser, Lava; Eis als Terrain)
	local fl = M.cfg.falls
	local kindF = M.mats.fall or "Water"
	local lava = (((land.mountains.ages or {})[M.ageId] or {}).lava) or {}
	local lavaColor: Color3 = lava.color or Color3.fromRGB(255, 106, 26)
	local lavaGlow: Color3 = lava.glow or lavaColor
	local water: Color3 = theme.water or Color3.fromRGB(80, 160, 220)
	local white = Color3.new(1, 1, 1)
	local deco = function(material: Enum.Material, transparency: number?, shape: string?): Blocks.Opts
		return { collide = false, shadow = false, material = material, transparency = transparency, shape = shape }
	end
	local mist = fl.mist
	for fi, f in M.falls do
		local fx, fz, w, top = f[1], f[2], f[3], f[4]
		local pool = M.pools[fi]
		local px, pz, pr = pool[1], pool[2], pool[3]
		local y0 = M.gy + 0.3
		local hh = top - y0
		-- (Mitte x, Mitte y, Mitte z, Breite, Höhe, Tiefe): Lippe oben, Vorhang, 2 helle Strähnen, Gischt unten
		local sheet = {
			{ fx, top + 0.3, fz - 1.0, w, 1.4, 6.0 },
			{ fx, (top + y0) / 2 + 0.3, fz + 1.4, w, hh, 1.0 },
			{ fx - w * 0.22, (top + y0) / 2 - hh * 0.05, fz + 2.0, w * 0.22, hh * 0.9, 0.6 },
			{ fx + w * 0.25, (top + y0) / 2 + hh * 0.08, fz + 2.0, w * 0.16, hh * 0.84, 0.6 },
			{ fx, y0 + 5, fz + 2.8, w * 1.35, 10, 1.6 },
		}
		local whiteMix = { 0.35, 0.45, 0.85, 0.8, 0.9 }
		local transp = { 0.1, 0.15, 0.25, 0.3, 0.35 }
		local foot: BasePart? = nil
		for si, s in sheet do
			local cf = CFrame.new(s[1], s[2], s[3])
			local size = Vector3.new(s[4], s[5], s[6])
			if kindF == "Ice" then
				terrain:FillBlock(origin * cf * CFrame.new(0, 0, 0.8), Vector3.new(s[4] + 3, s[5], s[6] + 2.5), Enum.Material.Ice)
			elseif kindF == "Lava" then
				local c = if si == 1 or si == 2 or si == 4 then lavaGlow else lavaColor
				Blocks.part(k, "LavaFall", cf, size, c, deco(Enum.Material.Neon))
			else
				local part = Blocks.part(k, "WaterFall", cf, size, water:Lerp(white, whiteMix[si]), deco(Enum.Material.Glass, transp[si]))
				if si == 5 then
					foot = part
				end
			end
		end
		local poolCf = CFrame.new(px, y0 - 0.4, pz)
		if kindF == "Ice" then
			terrain:FillCylinder(origin * poolCf, 1.6, pr, Enum.Material.Ice)
		elseif kindF == "Lava" then
			Blocks.part(k, "LavaPool", poolCf * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(1.2, pr * 2, pr * 2), lavaColor, deco(Enum.Material.Neon, nil, "Cylinder"))
		else
			Blocks.part(k, "WaterPool", poolCf * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(1.2, pr * 2, pr * 2), water, deco(Enum.Material.Glass, 0.05, "Cylinder"))
			for kk = 0, 3 do
				local a = kk * 1.7
				local cfF = CFrame.new(fx + math.cos(a) * w * 0.35, y0 + 1.0, fz + 5 + math.sin(a) * 2)
				Blocks.part(k, "WaterFoam", cfF, Vector3.new(7.5 - kk, 3.6 - kk * 0.5, 6.5 - kk), Color3.fromRGB(245, 250, 255), deco(Enum.Material.SmoothPlastic, nil, "Ball"))
			end
			-- Gischt (Partikel, zählt nicht als Teil); Werte aus Land.massif.falls.mist
			if mist and foot then
				local e = Instance.new("ParticleEmitter")
				e.Name = "FallMist"
				e.Rate = mist.rate
				e.Lifetime = NumberRange.new(mist.lifetime[1], mist.lifetime[2])
				e.Speed = NumberRange.new(mist.speed[1], mist.speed[2])
				e.Size = NumberSequence.new(mist.size[1], mist.size[2])
				e.Transparency = NumberSequence.new(mist.transparency[1], mist.transparency[2])
				e.Color = ColorSequence.new(mist.color)
				e.SpreadAngle = Vector2.new(mist.spread, mist.spread)
				e.LightInfluence = 1
				e.EmissionDirection = Enum.NormalId.Top
				e.Parent = foot
			end
		end
	end
	return Blocks.count(ctx) - n0
end

--[[
	Prüfwerte für Studio (gleiche Rechnung wie Python, Massif.selfTest(M) gibt sie mit warn aus). Sollwerte aus
	tools/mapview/massif.py: siehe Kopf dieser Datei.
]]
function Massif.selfTest(M: any): { [string]: any }
	local out: { [string]: any } = {}
	for _, p in { { 0, -400 }, { -150, -300 }, { 200, -250 }, { 0, -330 }, { -300, -200 } } do
		local h, free = M:height(p[1], p[2])
		out[`h({p[1]},{p[2]})`] = string.format("%.3f%s", h, if free then " frei" else "")
	end
	local blocks = M:strataBlocks()
	out.strata = #blocks
	for i = 1, math.min(3, #blocks) do
		local b = blocks[i]
		local pos = b.cf.Position
		out[`block{i}`] = string.format("%.2f %.2f %.2f | %.2f %.2f %.2f | %s", pos.X, pos.Y, pos.Z, b.size.X, b.size.Y, b.size.Z, b.role)
	end
	local cd = M:cells()
	out.grid = `{#cd.xs} x {#cd.zs}`
	local _, _, H = M:heights()
	for _, p in { { 26, 51 }, { 31, 101 }, { 40, 76 } } do
		out[`H[{p[1]}][{p[2]}]`] = string.format("%.3f", H[p[1]][p[2]])
	end
	out.ledges = #M.ledges
	local ts, ls = M:treeSpots(), M:strataTreeSpots()
	out.trees = if ts[1] then string.format("%d (erster %.2f %.2f %.2f)", #ts, ts[1][1], ts[1][2], ts[1][3]) else "0"
	out.ledgeTrees = if ls[1] then string.format("%d (erster %.2f %.2f %.2f)", #ls, ls[1][1], ls[1][2], ls[1][3]) else "0"
	for key, value in out do
		warn(`[Map] Massif-Prüfwert {M.ageId} {key} = {value}`)
	end
	return out
end

return Massif
