--!strict
--[[
	LandDetail/Massif – Bergmassiv hinter der Eier-Tribüne (Design B "In den Berg gehauen", 09.12.2026).

	Gleiche Rechnung wie tools/mapview/massif.py (Klasse Massif) und detail_land.massif_parts. Wer hier etwas
	ändert, ändert es dort mit. Werte: Config/MapLook/Land.luau `massif`, Lage der Tribüne: Map.getLayout().tribune.
	Zufall: Ganzzahl-Hash (Park-Miller 16807 mod 2^31-1, zwei Schritte), keine math.noise; Indizes wie in Python ab 0.

	Höhenfeld h(x, z) (lokal, +X Osten, -Z Norden):
	  1. Felswand: Abstand d zum freien Bereich (Platz, Vorplatz und Tribüne, Grotte, Becken), steiles Profil
	     jump × (1 - e^(-d / falloff)) + slope × d ab der Rand-Höhe, oben begrenzt auf cliff.cap.
	  2. Gipfel und Grate (peaks, ridges) mit verbogenem Raster (warp), Form (1 - t)^peakShape; Gipfel mit Seiten >= 3
	     als Pyramide (Abstand als Vieleck, Grate an den Ecken), im Kessel um die Tribüne (basin) ausgeblendet.
	  3. Rauschen, Begrenzung nahe am Rand (limit), unter den Säulen-Wänden am Fuss der Wand (wallCap), Terrassen
	     dahinter (plateau), Rinnen der Fälle (gully), an den Enden ausgeblendet (fade).
	Raster: Zellen von `cell` Studs (wie Python), Höhen geglättet (heights, smooth), je Zelle 2 Dreiecke (Diagonale
	entlang des kleineren Höhen-Unterschieds), Material je Zelle nach mittlerer Neigung und Höhe (cap, ledge, scree,
	band, cliff).
	Neubau nach Referenzbild 09.12.2026: Pyramiden-Hauptgipfel 480 hinter der Tribünen-Achse, Felswand aus runden
	Säulen (Krone etwa 100), zwei Terrassen-Wände dahinter mit schmalen Fällen, Findlinge und Felsklippen an den Seiten.

	Bau (Massif.build):
	  Terrain     Workspace.Terrain:ReadVoxels/WriteVoxels in Blöcken (blockVoxels³, Voxel 4 Studs). Je Voxel-Spalte
	              Höhe aus der Dreiecks-Ebene der Zelle (gleiche Fläche wie die Python-Dreiecke), Material des
	              Dreiecks. Freie Spalten (Platz, Tribüne, Grotte, Becken) und Zellen ohne Fels bleiben unverändert.
	  Felsen      danach Terrain:FillCylinder/FillBall/FillBlock (rockShapes): Säulen mit Kuppe und Füllung hinten,
	              an den Seiten, in den Ringen und hinter den Findlingen; Findlinge (FillBall) neben dem Platz.
	  Bäume       auf flachen Stellen des Höhenfelds (massif.trees) und auf den Terrassen hinter den Säulen-Wänden
	              (strata.trees), Arten des Zeitalters, Detail "mid", Teile "MassifTree_<Art>" / "LedgeTree_<Art>".
	  Fälle       Wasser (Glass) oder Lava (Neon) als Teile, Eis als Terrain (Ice); Becken davor, Schaum, Gischt;
	              schmale Fälle über die Ring-Wände (falls.terrace, je 3 Teile).
	Teile (Bäume, Fälle) zählen im Backdrop-Budget, Terrain nicht. Spieler betreten das Massiv nicht (Kulisse).
	STUDIO-TEST: Bauzeit je Zeitalter (Voxel-Blöcke), Kanten an Tribüne und Platz, Prüfwerte unten.
	Prüfwerte Python (massif.py, Stand 09.12.2026 Neubau nach Referenzbild, gleich in allen Zeitaltern;
	Massif.selfTest gibt sie im Studio aus):
	  h(0,-400) = 124.500   h(-150,-300) = 94.500   h(200,-250) = 50.234   h(0,-330) = 50.500 frei
	  h(-300,-200) = 30.220   Raster 151 × 95 (cell 8)   Dreiecke 23436, davon ledge 9964
	  geglättet H[26][51] = 92.424   H[31][101] = 119.370   H[40][76] = 124.211
	  rocks 513   rock1 = Cylinder -192.77 74.33 -243.24 | 21.57 46.66 21.57 | cliff
	              rock2 = Ball -192.77 97.66 -243.24 | 21.57 21.57 21.57 | cliff
	              rock3 = Block -196.36 78.10 -248.19 | 19.84 54.20 12.22 | cliff
	              rockLast = Ball 262.92 38.66 -177.04 | 36.23 | boulder
	  terraceFall1 = -129.61 -401.93 | 162.50 123.91
	  trees 12 (erster -258.67 70.21 -238.33)   ledgeTrees 10 (erster -182.58 162.50 -435.37)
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
	local pyr = cfg.pyramid
	for _, p in M.peaks do
		local dx, dz = wx - p[1], wz - p[2]
		local d = hypot(dx, dz)
		local sides = p[5]
		if sides >= 3 then
			-- Pyramide: Abstand als Vieleck (sides Flächen, Richtung rot + 360/sides × i ab Süden, + nach Osten);
			-- die Ecken laufen als Grate weiter ins Tal
			local m = 0
			for i = 0, sides - 1 do
				local a = math.rad(p[6]) + 2 * math.pi * i / sides
				m = math.max(m, dx * math.sin(a) + dz * math.cos(a))
			end
			d = d + (m - d) * pyr
		end
		local t = d / p[4]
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
	-- Kessel um die Tribüne (Säulen-Wände und Terrassen): dort keine Gipfel, sie steigen erst dahinter auf
	local basin = cfg.basin
	local rho, phi = M:polar(x, z)
	local w = (1 - smoothstep(math.rad(basin[3]) - 0.12, math.rad(basin[3]), math.abs(phi)))
		* (1 - smoothstep(M.rBack + basin[1], M.rBack + basin[2], rho))
	return best * (1 - w)
end

--- Ring ri (ab 0) der Säulen-Wände beim Winkel a: (Radius, Höhe der Krone).
function Massif.ringRh(M: any, ri: number, a: number): (number, number)
	local st = M.cfg.strata
	local ring = st.rings[ri + 1]
	local dist, height, half, wave = ring[1], ring[2], math.rad(ring[3]), ring[4]
	local r = M.rBack + dist + fbm(a * 3.1 + ri * 5, ri * 1.7, M.seed + 333, 2) * wave
	local e = math.min(1, math.abs(a) / half)
	local k = 1 - smoothstep(1 - st.taper, 1, e) * 0.55
	return r, height * k
end

--[[
	Höchste Gelände-Höhe unter den Säulen-Wänden hinten und in den Ringen (0 <= Abstand hinter der Wand <
	strata.depth): Fuss der Wand + 2, so steht die Wand auf dem Gelände davor. Fuss hinten = oberste Stufe - 1, Ring =
	Höhe 4 vor dem Ring - 6 (wie rockShapes). Sonst 1e9.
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

--- Terrasse hinter jeder Säulen-Wand: drop unter der Krone (die Kuppen schauen heraus), dahinter fällt sie mit
--- plateau.fall ab (Höhe oder -1e9).
function Massif.plateau(M: any, rho: number, phi: number): number
	local st = M.cfg.strata
	local pw, fall, drop = st.plateau[1], st.plateau[2], st.plateau[3]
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
				local y = hh - drop - 1.5 - math.max(0, d - pw) * fall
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
		-- Tribüne und Grotte (2, 3): die ersten shift Studs bleiben auf Rand-Höhe (dort stehen die Säulen-Wände)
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
	-- Terrassen im Höhenfeld (terrace.mix, aus): Höhe auf Stufen ziehen
	local tr = cfg.terrace
	local step = tr.step
	local t = h / step
	local f = t - math.floor(t)
	local ht = step * (math.floor(t) + f ^ tr.sharp)
	local snow = cfg.snowLine[1]
	local mix = tr.mix * (1 - smoothstep(snow - 20, snow + 40, h)) * smoothstep(0, 10, dmin)
	h = h + (ht - h) * mix
	-- Unter den Säulen-Wänden (hinten, Ringe) bleibt das Gelände am Fuss der Wand, dahinter die Terrasse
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
-- Felsen (Terrain): Säulen-Wände um die Tribüne, Findlinge neben dem Platz
---------------------------------------------------------------------------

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
	-- weitere Wände weiter oben (Ringe, gewellt, Enden flacher)
	for ri, ring in st.rings or {} do
		local half = math.rad(ring[3])
		local r0 = M.rBack + ring[1]
		local rn = math.max(2, math.ceil(2 * half * r0 / st.column))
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
		if d < 0 then
			wp, wh = reversed(wp), reversed(wh)
		end
		table.insert(paths, { pts = wp, hs = wh, base = -4, kind = "wing" })
	end
	return paths
end

--- Glatte Fels-Flächen hinter der obersten Stufe: { { Winkel, Breite, Höhe über der obersten Stufe } }.
function Massif.cutFaces(M: any): { { number } }
	local out = {}
	local row = M.T.slots[#M.T.slots]
	for _, c in M.cfg.strata.cutFaces do
		table.insert(out, { (row[c[1]].angle + row[c[2]].angle) / 2, c[3], c[4] })
	end
	return out
end

--- Richtung in den Fels (weg vom freien Bereich) an einem Punkt der Wand-Linie.
function Massif.normal(M: any, kind: string, x: number, z: number, tx: number, tz: number): (number, number)
	local nx, nz = tz, -tx
	if kind == "wing" then
		if nz > 0 then
			nx, nz = -nx, -nz
		end
	elseif kind == "back" or kind == "ring" then
		local rr = hypot(x - M.cx, z - M.cz)
		nx, nz = (x - M.cx) / rr, (z - M.cz) / rr
	else
		local _, phiT = M:polar(x + nx * 6, z + nz * 6)
		if math.abs(phiT) < M.theta then
			nx, nz = -nx, -nz
		end
	end
	return nx, nz
end

--- Punkt auf der Linie pts bei Bogenlänge s: (x, z, tx, tz, Abschnitt ab 1, Anteil).
local function along(pts: { { number } }, s: number): (number, number, number, number, number, number)
	for ii = 1, #pts - 1 do
		local x0, z0, x1, z1 = pts[ii][1], pts[ii][2], pts[ii + 1][1], pts[ii + 1][2]
		local ln = hypot(x1 - x0, z1 - z0)
		if s <= ln or ii == #pts - 1 then
			local t = if ln > 1e-9 then math.clamp(s / ln, 0, 1) else 0
			local l = math.max(ln, 1e-9)
			return x0 + (x1 - x0) * t, z0 + (z1 - z0) * t, (x1 - x0) / l, (z1 - z0) / l, ii, t
		end
		s -= ln
	end
	local last = pts[#pts]
	return last[1], last[2], 1, 0, #pts - 1, 1
end

local function lineLength(pts: { { number } }): number
	local total = 0
	for ii = 1, #pts - 1 do
		total += hypot(pts[ii + 1][1] - pts[ii][1], pts[ii + 1][2] - pts[ii][2])
	end
	return total
end

--[[
	Fälle über die Ring-Wände: { { Winkel, Ring (ab 0), Breite, x, z, nx, nz, Oberkante, Fuss } }. Oberkante =
	Terrasse hinter der Wand (dort tritt das Wasser aus), Fuss = Gelände vor der Wand.
]]
function Massif.terraceFalls(M: any): { { number } }
	local st = M.cfg.strata
	local out = {}
	for _, tf in M.cfg.falls.terrace or {} do
		local ri = tf[2] - 1
		local a = math.rad(tf[1])
		local r, hh = M:ringRh(ri, a)
		local nx, nz = math.sin(a), -math.cos(a)
		local x, z = M.cx + nx * r, M.cz + nz * r
		local top = hh - st.plateau[3] - 1.5
		local foot = M:height(x - nx * 8, z - nz * 8)
		table.insert(out, { a, ri, tf[3], x, z, nx, nz, top, foot })
	end
	return out
end

--- Radius so kürzen, dass ein Findling nicht in die Tribüne, in ein Becken oder auf den Platz ragt.
function Massif.ballRoom(M: any, x: number, z: number, r: number): number
	local ds = M:freeDist(x, z)
	local d = ds[2]
	for i = 4, #ds do
		d = math.min(d, ds[i])
	end
	local out = math.min(r, d - 2)
	if math.abs(x) <= M.hw + 4 then
		out = math.min(out, M:edgeZ(x) - z + r * 0.3)
	end
	return out
end

local function shape(out: { any }, kind: string, cf: CFrame, size: Vector3, role: string)
	table.insert(out, { shape = kind, cf = cf, size = size, role = role })
end

--- Findlinge entlang der Linie wing (gestapelt bis zur Höhe der Linie), hinter den Fällen glatte Wand.
function Massif.boulderLine(M: any, out: { any }, pi: number, pts: { { number } }, hs: { number }, total: number)
	local bo = M.cfg.boulders
	local st = M.cfg.strata
	local seed = M.seed
	for _, f in M.falls do
		local fx, fz, w, top = f[1], f[2], f[3], f[4]
		if (fx < 0) == (pts[1][1] < 0) then
			shape(out, "Block", CFrame.new(fx, (top - 4) / 2 + 0.5, fz - st.depth / 2), Vector3.new(w + 10, top + 3, st.depth), "cliff")
		end
	end
	local s, k = 0, 0
	while s < total - 1 do
		local h1, h2, h3 = hash01(pi, 3 * k, seed + 700), hash01(pi, 3 * k + 1, seed + 700), hash01(pi, 3 * k + 2, seed + 700)
		local x, z, tx, tz, ii, t = along(pts, s)
		local hgt = hs[ii] + (hs[ii + 1] - hs[ii]) * t
		local R = math.max(bo.radius[1], math.min(bo.radius[2], hgt * 0.45)) * (0.8 + 0.4 * h1)
		local step = R * bo.spacing
		local nearFall = false
		for _, f in M.falls do
			if math.abs(x - f[1]) < f[3] / 2 + 6 + R * 0.4 then
				nearFall = true
				break
			end
		end
		if nearFall then
			s += step
			k += 1
			continue
		end
		local nx, nz = M:normal("wing", x, z, tx, tz)
		local yTop, back = M.gy - 2, 0
		local j = 0
		while yTop < hgt - 4 and j < 3 do
			local r = R * 0.74 ^ j
			if j > 0 then
				back += r * (0.55 + 0.3 * h2)
			end
			local bx, bz = x + nx * (r + back), z + nz * (r + back)
			local r2 = M:ballRoom(bx, bz, r)
			if r2 < 3 then
				break
			end
			local cy = yTop + r2 * 0.5
			shape(out, "Ball", CFrame.new(bx, cy, bz), Vector3.new(2 * r2, 2 * r2, 2 * r2), if (j + k) % 4 ~= 0 then "boulder" else "scree")
			yTop = cy + r2
			j += 1
		end
		s += step * (0.85 + 0.3 * h3)
		k += 1
	end
end

--[[
	Säulen entlang einer Wand-Linie (Zylinder, Kuppe, Füllung dahinter). Linie wing: Felsklippen hinter den Findlingen
	(um boulders.cliffBack zurück, Krone + cliffRise), nicht hinter den Fällen und nicht in der Tribüne.
]]
function Massif.pillarRow(M: any, out: { any }, pi: number, path: any, total: number, cuts: { { number } }, tfalls: { { number } })
	local st = M.cfg.strata
	local pc = st.pillars
	local bo = M.cfg.boulders
	local gw = M.grotto[1] + 2
	local top4 = M.tops[#M.tops]
	local seed = M.seed
	local pts, hs, kind = path.pts, path.hs, path.kind
	local ri = pi - 3
	local sc = if kind == "ring" then pc.ringScale else 1
	local s, k = 0, 0
	while s < total - 1 do
		local h1 = hash01(pi, 4 * k, seed + 500)
		local h2 = hash01(pi, 4 * k + 1, seed + 500)
		local h3 = hash01(pi, 4 * k + 2, seed + 500)
		local h4 = hash01(pi, 4 * k + 3, seed + 500)
		local dia = (pc.width[1] + (pc.width[2] - pc.width[1]) * h1) * sc
		local r = dia / 2
		local x, z, tx, tz, ii, t = along(pts, math.min(total, s + r))
		local nx, nz = M:normal(kind, x, z, tx, tz)
		local crown = hs[ii] + (hs[ii + 1] - hs[ii]) * t + (h3 - 0.5) * 2 * pc.vary + fbm(s / 45, pi * 3.7, seed + 401, 2) * pc.wave
		local off = pc.offset[1] + (pc.offset[2] - pc.offset[1]) * h2
		local rho, phi = M:polar(x, z)
		local lat = math.abs(rho * math.sin(phi))
		local yBase: number = path.base or 0
		local dep = st.depth
		local fillTop: number? = nil
		local skip = false
		if kind == "back" then
			yBase = top4 - 1
			for _, c in cuts do
				if math.abs(phi - c[1]) * rho < c[2] / 2 + r then
					off = 2
					crown = math.max(crown, top4 + c[3] + r * 0.6)
				end
			end
			if lat < gw / 2 + r then
				-- Grotte: Säulen erst über dem Sturz, Füllung über die ganze Tiefe der Grotte
				yBase = top4 + st.lintel
				crown = math.max(crown, yBase + dia + 2)
				dep = M.cfg.grotto[2] + 6
			end
		elseif kind == "ring" then
			yBase = M:height(x - nx * 4, z - nz * 4) - 6
			for _, tf in tfalls do
				if tf[2] == ri and math.abs(phi - tf[1]) * rho < tf[3] / 2 + r then
					-- Kerbe für den Fall: Säule bündig, Kuppe auf Höhe der Terrasse dahinter
					off = 0
					crown = tf[8] - 0.5
					fillTop = crown - 1
				end
			end
		elseif kind == "wing" then
			off += bo.cliffBack
			crown += bo.cliffRise
			for _, f in M.falls do
				if math.abs(x - f[1]) < f[3] / 2 + 6 + r then
					skip = true
					break
				end
			end
			if not skip and M:ballRoom(x + nx * (r + off), z + nz * (r + off), r) < r then
				skip = true
			end
		end
		if not skip then
			local cx, cz = x + nx * (r + off), z + nz * (r + off)
			local role = if h4 < pc.bandShare then "band" else "cliff"
			local yBall = crown - r
			if yBall > yBase + 1 then
				shape(out, "Cylinder", CFrame.new(cx, (yBase + yBall) / 2, cz), Vector3.new(dia, yBall - yBase, dia), role)
			end
			shape(out, "Ball", CFrame.new(cx, math.max(yBall, yBase + r * 0.5), cz), Vector3.new(dia, dia, dia), role)
			-- Füllung dahinter (bis zur Tiefe der Wand), etwas unter der Kuppe
			local ln = dep - (r + off)
			local ftop = if fillTop ~= nil then fillTop else crown - r * pc.fill
			if ln > 2 and ftop > yBase + 2 then
				local yaw = math.atan2(-nx, -nz)
				local mid = r + off + ln / 2
				shape(out, "Block", CFrame.new(x + nx * mid, (yBase + ftop) / 2, z + nz * mid) * CFrame.Angles(0, yaw, 0),
					Vector3.new(dia * 0.92, ftop - yBase, ln), "cliff")
			end
			-- Platz für Bäume auf der Terrasse hinter der Wand
			if (kind == "back" or kind == "ring") and h2 < st.trees.share then
				local dd = st.depth + 6 + 14 * h3
				table.insert(M.strataLedges, { x + nx * dd, z + nz * dd })
			end
		end
		s += dia * (1 - pc.overlap)
		k += 1
	end
end

--[[
	Felsen als Terrain: { { shape, cf (lokal), size, role } } in gleicher Reihenfolge wie Python (rock_shapes).
	shape Block (FillBlock), Ball (FillBall, size = Durchmesser) oder Cylinder (FillCylinder, Achse = Y des CFrame,
	size = (Durchmesser, Höhe, Durchmesser)). Hinten, an den Seiten und in den Ringen: senkrechte Säulen mit runder
	Kuppe (Breite, Vorsprung und Höhe je Säule verschieden), dahinter eine Füllung bis zur Terrasse. Neben dem Platz:
	Findlinge vor Felsklippen, hinter den Fällen eine glatte Wand, aussen verstreute Findlinge auf dem Hang. Sammelt
	M.strataLedges { x, z } (Platz für Bäume auf den Terrassen).
]]
function Massif.rockShapes(M: any): { any }
	if M.rockCache then
		return M.rockCache
	end
	local bo = M.cfg.boulders
	local cuts = M:cutFaces()
	local tfalls = M:terraceFalls()
	M.strataLedges = {}
	local top4 = M.tops[#M.tops]
	local seed = M.seed
	local out = {}
	for pIndex, path in M:paths() do
		local pi = pIndex - 1
		local total = lineLength(path.pts)
		M:pillarRow(out, pi, path, total, cuts, tfalls)
		if path.kind == "wing" then
			M:boulderLine(out, pi, path.pts, path.hs, total)
		end
	end
	-- Glatte Fels-Flächen (Stollen, Ausgrabung): Platte vor den Säulen
	for _, c in cuts do
		local ca, cw, ch = c[1], c[2], c[3]
		local rc = M.rBack + 0.2 + 3
		local x, z = M.cx + math.sin(ca) * rc, M.cz - math.cos(ca) * rc
		shape(out, "Block", CFrame.new(x, (top4 - 1 + top4 + ch) / 2, z) * CFrame.Angles(0, math.atan2(-math.sin(ca), math.cos(ca)), 0),
			Vector3.new(cw, ch + 1, 6), "cliff")
	end
	-- Findlinge aussen auf dem Hang (flach auslaufend)
	local scat = bo.scatter
	for _, d in { -1, 1 } do
		for k = 0, scat.count - 1 do
			local q0 = 7 + (if d > 0 then 3 else 0)
			local h1, h2, h3 = hash01(k, q0, seed + 600), hash01(k, q0 + 1, seed + 600), hash01(k, q0 + 2, seed + 600)
			local ax = scat.x[1] + (scat.x[2] - scat.x[1]) * h1
			local x = d * ax
			local z = M:edgeZ(x) - 8 - scat.depth * h2
			local h, free = M:height(x, z)
			if not free then
				local f = (ax - scat.x[1]) / (scat.x[2] - scat.x[1])
				local r = (bo.radius[2] + (bo.radius[1] - bo.radius[2]) * f) * (0.7 + 0.6 * h3)
				r = M:ballRoom(x, z, r)
				if r >= 3 then
					shape(out, "Ball", CFrame.new(x, h - r * 0.35, z), Vector3.new(2 * r, 2 * r, 2 * r), "boulder")
				end
			end
		end
	end
	M.rockCache = out
	return out
end

--- Bäume auf den Terrassen hinter den Säulen-Wänden (nach rockShapes): { { x, y, z } }.
function Massif.strataTreeSpots(M: any): { { number } }
	M:rockShapes()
	local tc = M.cfg.strata.trees
	local snow = M.cfg.snowLine[1]
	local cands = {}
	for _, l in M.strataLedges do
		local x, z = l[1], l[2]
		local y, free = M:height(x, z)
		if not free and y <= snow - 30 then
			table.insert(cands, { hash01(trunc(x), trunc(z), 97), x, y, z })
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
	Ganzes Massiv bauen: Terrain (Höhenfeld, Felsen, Eis), Bäume, Fälle. `ctx` = Bau-Kontext der Region (Map-Rahmen,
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

	-- Felsen (Terrain: Säulen mit Kuppe, Füllung, Findlinge) und Bäume auf den Terrassen
	local shapes = M:rockShapes()
	for idx, p in M:strataTreeSpots() do
		local i = idx - 1
		local kind = kinds[((i + 1) % #kinds) + 1].kind
		local frame = CFrame.new(p[1], p[2] - 0.3, p[3]) * CFrame.Angles(0, math.rad((i * 83) % 360), 0)
		Trees.buildAt(k, folder, frame, kind, fo.sizes[(i % 2) + 1], "mid", theme, fo, "LedgeTree_" .. kind)
	end
	local okB, errB = pcall(function()
		for _, b in shapes do
			local mat = M:material(b.role)
			if b.shape == "Ball" then
				terrain:FillBall((origin * b.cf).Position, b.size.X / 2, mat)
			elseif b.shape == "Cylinder" then
				terrain:FillCylinder(origin * b.cf, b.size.Y, b.size.X / 2, mat)
			else
				terrain:FillBlock(origin * b.cf, b.size, mat)
			end
		end
	end)
	if not okB then
		warn(`[Map] {M.ageId}/Massif: Felsen fehlgeschlagen: {errB}`)
	end

	-- Fälle: über die glatte Wand in das Becken davor (Wasser, Lava; Eis als Terrain)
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
	-- Fälle über die Terrassen-Wände (Ringe): Lippe in der Kerbe, Vorhang, Schaum am Fuss
	for _, tf in M:terraceFalls() do
		local w, x, z, nx, nz, top, foot = tf[3], tf[4], tf[5], tf[6], tf[7], tf[8], tf[9]
		local yaw = math.atan2(-nx, -nz)
		local hh = top - foot
		if hh >= 4 then
			-- (Abstand in den Fels, Mitte y, Breite, Höhe, Tiefe)
			local sheet = {
				{ 3, top + 0.3, w, 1.2, 7 },
				{ -0.8, (top + foot) / 2, w, hh, 1 },
				{ -3, foot + 1.5, w * 1.4, 3, 5 },
			}
			local whiteMix = { 0.35, 0.45, 0.9 }
			local transp = { 0.1, 0.15, 0.3 }
			for si, s in sheet do
				local cf = CFrame.new(x + nx * s[1], s[2], z + nz * s[1]) * CFrame.Angles(0, yaw, 0)
				local size = Vector3.new(s[3], s[4], s[5])
				if kindF == "Ice" then
					terrain:FillBlock(origin * cf, Vector3.new(s[3] + 2, s[4], s[5] + 2), Enum.Material.Ice)
				elseif kindF == "Lava" then
					Blocks.part(k, "LavaFall", cf, size, if si < 3 then lavaGlow else lavaColor, deco(Enum.Material.Neon))
				else
					Blocks.part(k, "WaterFall", cf, size, water:Lerp(white, whiteMix[si]), deco(Enum.Material.Glass, transp[si]))
				end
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
	local shapes = M:rockShapes()
	out.rocks = #shapes
	for i = 1, math.min(3, #shapes) do
		local b = shapes[i]
		local pos = b.cf.Position
		out[`rock{i}`] = string.format("%s %.2f %.2f %.2f | %.2f %.2f %.2f | %s", b.shape, pos.X, pos.Y, pos.Z, b.size.X, b.size.Y, b.size.Z, b.role)
	end
	local last = shapes[#shapes]
	if last then
		local pos = last.cf.Position
		out.rockLast = string.format("%s %.2f %.2f %.2f | %.2f | %s", last.shape, pos.X, pos.Y, pos.Z, last.size.X, last.role)
	end
	local tfs = M:terraceFalls()
	if tfs[1] then
		out.terraceFall1 = string.format("%.2f %.2f | %.2f %.2f", tfs[1][4], tfs[1][5], tfs[1][8], tfs[1][9])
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
