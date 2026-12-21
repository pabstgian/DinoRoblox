--!strict
--[[
	SkyUnderside – fein gestufte, natürliche Unterseite aller Inseln eines Drachenwelt-Sets (17./18.12.2026, Wunsch Nutzer).

	Von der Hauptlobby aus sieht man die Drachenwelt von unten. Darum ersetzt dieses Modul die groben Fels-Lagen
	(IslandRock/IslandSpike der Lobby- und Satelliten-Inseln, RingRock/RingSpike der Arena) durch viele dünne Lagen im
	Pixel-Stil der Voxel-Bäume: Raster `cell` × `cell` Studs, Lagenhöhe zufällig `step[1]..step[2]`.
	  oben (bis `upper` tief): Form der Insel, jede Lage `inset` Studs je Stud Tiefe nach innen
	  darunter: Spitz, der sich bis `depth` verjüngt (Exponent `power`), die Spitze wandert leicht zur Seite (`drift`)
	Natürlich statt Streifen (18.12.2026, "wie zufällige Gesteine"):
	  - Kanten mit zwei Rausch-Oktaven zackig
	  - jeder Quader bekommt zufällig eine von drei Fels-Tönungen (wirkt wie einzelne Gesteinsbrocken, kostet keine
	    zusätzlichen Teile; Tönung je Zelle hätte die Teile mehr als verdoppelt)
	  - an den Kanten hängen einzelne Brocken etwas heraus (`boulder`)
	  - Lagen nur leicht abwechselnd getönt, nach unten dunkler
	Grundriss: Lobby und Satelliten per Strahl von oben auf IslandTop, Arena als Hülle der RingBody-Teile (ganze Scheibe,
	mit Freiraum um die Jet-Düsen). Abstand zur Kante per Distanz-Transformation auf dem Raster.
	Gleich belegte Zellen werden zu Quadern zusammengefasst (gierige Rechtecke).
	Teile heissen "IslandRock" (SkyMaterials setzt das Fels-Material), ohne Kollision/Abfrage/Schatten.
	Ordner: <Set>/Unterseite/<Lobby|Arena|Satellit1..> (wird vom Client NICHT ausgehängt, damit man sie von unten sieht).
	Regeln in Config.MapLook.SkyWorld.underside.

Wasser-, Licht-, Lava- und Eisfälle am Rand (Teile mit "Fall"/"fall" im Namen) bekommen eine Rinne im Fels: Zellen im Fall
und davor (nach aussen) bleiben frei, damit der Fall sichtbar durchläuft (19.12.2026). Am Ende hängt SkyDetails.hang die
Zapfen und Wurzeln neu an diese Unterseite.
]]

local SkyUnderside = {}

type Spec = {
	name: string,
	inside: { [number]: { [number]: boolean } },
	ix0: number,
	ix1: number,
	iz0: number,
	iz1: number,
	yTop: number,
	cfg: any,
	avoid: { { x: number, z: number, r: number } },
	gutters: { Gutter }?,
}
--- Freier Kasten vor einem Fall (Set-Koordinaten, nach aussen offen).
type Gutter = { x0: number, x1: number, y0: number, y1: number, z0: number, z1: number }

local SQ2 = math.sqrt(2)

--- Vorzeichenbehafteter Abstand zur Kante je Zelle (innen +, aussen -), Chamfer-Transformation in zwei Durchgängen.
local function distanceField(spec: Spec, cell: number): { [number]: { [number]: number } }
	local BIG = 1e6
	local function pass(inside: boolean): { [number]: { [number]: number } }
		local D = {}
		for iz = spec.iz0, spec.iz1 do
			D[iz] = {}
			for ix = spec.ix0, spec.ix1 do
				local isIn = spec.inside[iz] and spec.inside[iz][ix] or false
				D[iz][ix] = if isIn == inside then BIG else 0
			end
		end
		local a, b = cell, cell * SQ2
		for iz = spec.iz0, spec.iz1 do
			for ix = spec.ix0, spec.ix1 do
				local v = D[iz][ix]
				if v > 0 then
					local r = D[iz - 1]
					if ix > spec.ix0 then v = math.min(v, D[iz][ix - 1] + a) end
					if r then
						v = math.min(v, r[ix] + a)
						if ix > spec.ix0 then v = math.min(v, r[ix - 1] + b) end
						if ix < spec.ix1 then v = math.min(v, r[ix + 1] + b) end
					end
					D[iz][ix] = v
				end
			end
		end
		for iz = spec.iz1, spec.iz0, -1 do
			for ix = spec.ix1, spec.ix0, -1 do
				local v = D[iz][ix]
				if v > 0 then
					local r = D[iz + 1]
					if ix < spec.ix1 then v = math.min(v, D[iz][ix + 1] + a) end
					if r then
						v = math.min(v, r[ix] + a)
						if ix < spec.ix1 then v = math.min(v, r[ix + 1] + b) end
						if ix > spec.ix0 then v = math.min(v, r[ix - 1] + b) end
					end
					D[iz][ix] = v
				end
			end
		end
		return D
	end
	local Din, Dout = pass(true), pass(false)
	local S = {}
	for iz = spec.iz0, spec.iz1 do
		S[iz] = {}
		for ix = spec.ix0, spec.ix1 do
			local isIn = spec.inside[iz] and spec.inside[iz][ix]
			-- Zellmitte: halbe Zelle Korrektur, damit die Kante zwischen den Zellen liegt
			S[iz][ix] = if isIn then Din[iz][ix] - cell / 2 else -(Dout[iz][ix] - cell / 2)
		end
	end
	return S
end

local function inGutter(list: { Gutter }?, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number): boolean
	if list then
		for _, g in list do
			if x0 < g.x1 and x1 > g.x0 and z0 < g.z1 and z1 > g.z0 and y0 < g.y1 and y1 > g.y0 then
				return true
			end
		end
	end
	return false
end

local function newPart(col: Color3, size: Vector3, cf: CFrame, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Name = "IslandRock"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = col
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

--- Baut die Lagen einer Insel in `parent`. Gibt die Anzahl Teile zurück.
local function buildIsland(spec: Spec, origin: CFrame, rock: Color3, U: any, kit: any, seed: number, parent: Instance): number
	local cfg = spec.cfg
	local cell = cfg.cell
	local S = distanceField(spec, cell)
	local function sdist(x: number, z: number): number
		local ix, iz = math.floor(x / cell), math.floor(z / cell)
		local r = S[iz]
		local v = r and r[ix]
		if v == nil then
			return -1e3
		end
		return v
	end
	-- Mittelpunkt (Schwerpunkt der Zellen)
	local sx, sz, n = 0, 0, 0
	for iz, row in spec.inside do
		for ix in row do
			sx += (ix + 0.5) * cell
			sz += (iz + 0.5) * cell
			n += 1
		end
	end
	if n == 0 then
		return 0
	end
	local cx, cz = sx / n, sz / n
	local rng = Random.new(math.floor(seed * 1000))
	local driftA = rng:NextNumber(0, math.pi * 2)
	local driftL = cfg.depth * (cfg.drift or 0)
	local upper, depth = cfg.upper, cfg.depth
	local inset0 = cfg.inset * upper
	local shades = U.shades
	local folderParts = 0
	local chunk = Instance.new("Folder")
	chunk.Name = "Lagen"
	-- 1. Form aller Lagen berechnen
	local layers = {}
	local d, k = 0, 0
	while d < depth do
		k += 1
		local h = rng:NextNumber(cfg.step[1], cfg.step[2])
		local s, I
		if d < upper then
			s, I = 1, cfg.inset * d
		else
			local t = (d - upper) / (depth - upper)
			s, I = (1 - t) ^ cfg.power, inset0
		end
		if s < 0.03 then
			break
		end
		local u = d / depth
		local ccx = cx + math.cos(driftA) * driftL * u * u
		local ccz = cz + math.sin(driftA) * driftL * u * u
		local amp = cfg.noise * (0.5 + 0.5 * s) * math.clamp(d / 18, 0.35, 1)
		local f = cfg.noiseFreq
		-- Zellen dieser Lage mit Tönungs-Index
		local grid: { [number]: { [number]: number } } = {}
		local any = false
		for iz = spec.iz0, spec.iz1 do
			for ix = spec.ix0, spec.ix1 do
				local x, z = (ix + 0.5) * cell, (iz + 0.5) * cell
				local free = true
				for _, a in spec.avoid do
					if (x - a.x) ^ 2 + (z - a.z) ^ 2 < a.r * a.r then
						free = false
						break
					end
				end
				if free and inGutter(spec.gutters, ix * cell, (ix + 1) * cell, spec.yTop - d - h, spec.yTop - d, iz * cell, (iz + 1) * cell) then
					free = false
				end
				if free then
					local qx, qz = ccx + (x - ccx) / s, ccz + (z - ccz) / s
					local nz = (math.noise(x * f + seed, z * f, d * 0.05) + 0.5 * math.noise(x * f * 3.1, z * f * 3.1 + seed, d * 0.13)) * amp
					if (sdist(qx, qz) - I) * s >= nz then
						grid[iz] = grid[iz] or {}
						grid[iz][ix] = 2
						any = true
					end
				end
			end
		end
		if not any then
			break
		end
		local base = (if k % 2 == 0 then U.strata else -U.strata * 0.5) - U.darken * u + rng:NextNumber(-0.02, 0.02)
		table.insert(layers, { grid = grid, h = h, d = d, base = base })
		d += h
		if k % 10 == 0 then
			task.wait()
		end
	end
	-- 2. Lagen bauen: gierige Rechtecke, jedes mit zufälliger Gesteins-Tönung
	for li, L in layers do
		local grid, h, d, base = L.grid, L.h, L.d, L.base
		local cols = {}
		for i, sh in shades do
			cols[i] = kit.tone(rock, base + sh)
		end
		local yc = spec.yTop - d - h / 2
		-- gierige Rechtecke je Tönung
		local used: { [number]: { [number]: boolean } } = {}
		local zs = {}
		for iz in grid do
			table.insert(zs, iz)
		end
		table.sort(zs)
		for _, iz in zs do
			local row = grid[iz]
			local xs = {}
			for ix in row do
				table.insert(xs, ix)
			end
			table.sort(xs)
			for _, ix in xs do
				if not (used[iz] and used[iz][ix]) then
					local idx = row[ix]
					local xe = ix
					while row[xe + 1] == idx and not (used[iz] and used[iz][xe + 1]) do
						xe += 1
					end
					local ze = iz
					while true do
						local nr = grid[ze + 1]
						if not nr then
							break
						end
						local full = true
						for xx = ix, xe do
							if nr[xx] ~= idx or (used[ze + 1] and used[ze + 1][xx]) then
								full = false
								break
							end
						end
						if not full then
							break
						end
						ze += 1
					end
					for zz = iz, ze do
						used[zz] = used[zz] or {}
						for xx = ix, xe do
							used[zz][xx] = true
						end
					end
					newPart(
						cols[rng:NextInteger(1, #cols)],
						Vector3.new((xe - ix + 1) * cell, h + 0.04, (ze - iz + 1) * cell),
						origin * CFrame.new((ix + xe + 1) / 2 * cell, yc, (iz + ze + 1) / 2 * cell),
						chunk
					)
					folderParts += 1
				end
			end
		end
		-- Brocken: einzelne Kanten-Zellen hängen etwas heraus und tiefer
		if U.boulder > 0 then
			for iz, row in grid do
				for ix, idx in row do
					local ox, oz = 0, 0
					if not row[ix + 1] then ox = 1 elseif not row[ix - 1] then ox = -1 end
					if not (grid[iz + 1] and grid[iz + 1][ix]) then oz = 1 elseif not (grid[iz - 1] and grid[iz - 1][ix]) then oz = -1 end
					if (ox ~= 0 or oz ~= 0) and rng:NextNumber() < U.boulder then
						local bh = h * rng:NextNumber(1.3, 2.4)
						local bw = cell * rng:NextNumber(0.6, 1)
						local x = (ix + 0.5 + ox * 0.45) * cell
						local z = (iz + 0.5 + oz * 0.45) * cell
						if inGutter(spec.gutters, x - bw / 2, x + bw / 2, spec.yTop - d - bh, spec.yTop - d, z - bw / 2, z + bw / 2) then
							continue
						end
						newPart(
							kit.tone(rock, base + shades[((idx + 1) % #shades) + 1] - 0.03),
							Vector3.new(bw, bh, bw),
							origin * CFrame.new(x, spec.yTop - d - bh / 2 + 0.02, z),
							chunk
						)
						folderParts += 1
					end
				end
			end
		end
		if li % 6 == 0 then
			chunk.Parent = parent
			chunk = Instance.new("Folder")
			chunk.Name = "Lagen"
			task.wait()
		end
	end
	chunk.Parent = parent
	return folderParts
end

--- Grundriss per Strahl von oben auf die angegebenen Teile (echte Form, auch Keile).
local function footprintRay(targets: { BasePart }, originV: Vector3, cell: number): (any, number, number, number, number)
	local x0, x1, z0, z1, yHi = math.huge, -math.huge, math.huge, -math.huge, -math.huge
	for _, p in targets do
		local e = p.Size.Magnitude / 2
		local q = p.Position - originV
		x0, x1 = math.min(x0, q.X - e), math.max(x1, q.X + e)
		z0, z1 = math.min(z0, q.Z - e), math.max(z1, q.Z + e)
		yHi = math.max(yHi, p.Position.Y + e)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = targets
	local saved = {}
	for _, p in targets do
		saved[p] = p.CanQuery
		p.CanQuery = true
	end
	local inside = {}
	local ix0, ix1, iz0, iz1 = math.floor(x0 / cell), math.floor(x1 / cell), math.floor(z0 / cell), math.floor(z1 / cell)
	for iz = iz0, iz1 do
		for ix = ix0, ix1 do
			local x, z = (ix + 0.5) * cell, (iz + 0.5) * cell
			local hit = workspace:Raycast(Vector3.new(originV.X + x, yHi + 5, originV.Z + z), Vector3.new(0, -(yHi - originV.Y) - 600, 0), params)
			if hit then
				inside[iz] = inside[iz] or {}
				inside[iz][ix] = true
			end
		end
	end
	for p, v in saved do
		p.CanQuery = v
	end
	return inside, ix0, ix1, iz0, iz1
end

--- Grundriss als konvexe Hülle der Ecken der angegebenen Quader (Arena: ganze Scheibe statt Ring).
local function footprintHull(parts: { BasePart }, originV: Vector3, cell: number): (any, number, number, number, number)
	local pts = {}
	for _, p in parts do
		local hs = p.Size / 2
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local w = p.CFrame:PointToWorldSpace(Vector3.new(sx * hs.X, 0, sz * hs.Z)) - originV
				table.insert(pts, Vector2.new(w.X, w.Z))
			end
		end
	end
	table.sort(pts, function(a, b)
		return a.X < b.X or (a.X == b.X and a.Y < b.Y)
	end)
	local function cross(o: Vector2, a: Vector2, b: Vector2): number
		return (a.X - o.X) * (b.Y - o.Y) - (a.Y - o.Y) * (b.X - o.X)
	end
	local hull = {}
	for _, p in pts do
		while #hull >= 2 and cross(hull[#hull - 1], hull[#hull], p) <= 0 do
			table.remove(hull)
		end
		table.insert(hull, p)
	end
	local lower = #hull + 1
	for i = #pts - 1, 1, -1 do
		local p = pts[i]
		while #hull >= lower and cross(hull[#hull - 1], hull[#hull], p) <= 0 do
			table.remove(hull)
		end
		table.insert(hull, p)
	end
	table.remove(hull)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in hull do
		x0, x1 = math.min(x0, p.X), math.max(x1, p.X)
		z0, z1 = math.min(z0, p.Y), math.max(z1, p.Y)
	end
	local inside = {}
	local ix0, ix1, iz0, iz1 = math.floor(x0 / cell), math.floor(x1 / cell), math.floor(z0 / cell), math.floor(z1 / cell)
	for iz = iz0, iz1 do
		for ix = ix0, ix1 do
			local q = Vector2.new((ix + 0.5) * cell, (iz + 0.5) * cell)
			local ok = true
			for i = 1, #hull do
				if cross(hull[i], hull[i % #hull + 1], q) < 0 then
					ok = false
					break
				end
			end
			if ok then
				inside[iz] = inside[iz] or {}
				inside[iz][ix] = true
			end
		end
	end
	return inside, ix0, ix1, iz0, iz1
end

local function named(root: Instance, names: { string }): { BasePart }
	local list = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and table.find(names, d.Name) then
			table.insert(list, d)
		end
	end
	return list
end

--- Unterkante der Teile über `oy`. Halbe Höhe aus der Drehung: Bei den Keilen der Inseln steckt die Höhe in Size.X
--- (19.12.2026: vorher Size.Y / 2, dadurch hing der Fels 22 bis 134 Studs zu tief).
local function bottomOf(parts: { BasePart }, oy: number): number
	local y = math.huge
	for _, p in parts do
		local c, s = p.CFrame, p.Size
		local half = (math.abs(c.XVector.Y) * s.X + math.abs(c.YVector.Y) * s.Y + math.abs(c.ZVector.Y) * s.Z) / 2
		y = math.min(y, p.Position.Y - half - oy)
	end
	return y
end

--- Alle Fälle des Sets als Achsen-Kästen (Set-Koordinaten). Flache Teile (Schneefall-Felder, Gischt) zählen nicht.
local function collectFalls(setFolder: Instance, originV: Vector3): { Gutter }
	local list: { Gutter } = {}
	for _, region in { "Lobby", "Arena", "Satellites", "Details" } do
		local f = setFolder:FindFirstChild(region)
		for _, d in if f then f:GetDescendants() else {} do
			if d:IsA("BasePart") and d.Transparency < 0.95 and (string.find(d.Name, "Fall", 1, true) or string.find(d.Name, "fall", 1, true)) then
				local c, s = d.CFrame, d.Size / 2
				local p = d.Position - originV
				local ex = math.abs(c.XVector.X) * s.X + math.abs(c.YVector.X) * s.Y + math.abs(c.ZVector.X) * s.Z
				local ey = math.abs(c.XVector.Y) * s.X + math.abs(c.YVector.Y) * s.Y + math.abs(c.ZVector.Y) * s.Z
				local ez = math.abs(c.XVector.Z) * s.X + math.abs(c.YVector.Z) * s.Y + math.abs(c.ZVector.Z) * s.Z
				if ey > 2 then
					table.insert(list, { x0 = p.X - ex, x1 = p.X + ex, y0 = p.Y - ey, y1 = p.Y + ey, z0 = p.Z - ez, z1 = p.Z + ez })
				end
			end
		end
	end
	return list
end

--- Rinnen für eine Insel: Fälle, die deutlich unter ihre Unterkante reichen und an ihrem Grundriss liegen, nach aussen offen.
local function guttersFor(falls: { Gutter }, spec: Spec): { Gutter }
	local cell = spec.cfg.cell
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for iz, row in spec.inside do
		z0, z1 = math.min(z0, iz * cell), math.max(z1, (iz + 1) * cell)
		for ix in row do
			x0, x1 = math.min(x0, ix * cell), math.max(x1, (ix + 1) * cell)
		end
	end
	local cx, cz, hx, hz = (x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2, (z1 - z0) / 2
	local list: { Gutter } = {}
	local m = 0.3
	for _, f in falls do
		if f.y0 < spec.yTop - 4 and f.x0 < x1 + cell and f.x1 > x0 - cell and f.z0 < z1 + cell and f.z1 > z0 - cell then
			local g = { x0 = f.x0 - m, x1 = f.x1 + m, y0 = f.y0 - 1, y1 = f.y1 + 1, z0 = f.z0 - m, z1 = f.z1 + m }
			local ax, az = ((f.x0 + f.x1) / 2 - cx) / hx, ((f.z0 + f.z1) / 2 - cz) / hz
			if math.abs(ax) > math.abs(az) then
				if ax > 0 then g.x1 = 1e4 else g.x0 = -1e4 end
			else
				if az > 0 then g.z1 = 1e4 else g.z0 = -1e4 end
			end
			table.insert(list, g)
		end
	end
	return list
end

local function destroyNamed(root: Instance, names: { string })
	for _, p in named(root, names) do
		p:Destroy()
	end
end

local function pad(spec: Spec, m: number)
	spec.ix0 -= m
	spec.ix1 += m
	spec.iz0 -= m
	spec.iz1 += m
end

function SkyUnderside.apply(setFolder: Instance, setId: string, kit: any): number
	local Sky = kit.M.Sky
	local U = Sky.underside
	if not U then
		return 0
	end
	local originV = setFolder:GetAttribute("Origin")
	if typeof(originV) ~= "Vector3" then
		return 0
	end
	local origin = CFrame.new(originV)
	local th = Sky.themes and Sky.themes[setId]
	local rock: Color3? = th and th.rock
	if not rock then
		local c = setFolder:FindFirstChild("IslandRock", true) :: BasePart?
		rock = c and c.Color
	end
	if not rock then
		return 0
	end
	local old = setFolder:FindFirstChild("Unterseite")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Unterseite"
	local total = 0
	local seed0 = (U.seed or 0) + #setId * 7.31

	local falls = collectFalls(setFolder, originV)

	local function run(spec: Spec, seed: number)
		spec.gutters = guttersFor(falls, spec)
		pad(spec, math.ceil((spec.cfg.noise + 2 * spec.cfg.cell) / spec.cfg.cell))
		local sub = Instance.new("Folder")
		sub.Name = spec.name
		local n = buildIsland(spec, origin, rock :: Color3, U, kit, seed, sub)
		sub:SetAttribute("Parts", n)
		sub.Parent = folder
		total += n
		task.wait()
	end

	-- Lobby-Insel
	local lobby = setFolder:FindFirstChild("Lobby")
	if lobby and U.lobby then
		local tops = named(lobby, { "IslandTop" })
		local dirt = named(lobby, { "IslandDirt" })
		if #tops > 0 and #dirt > 0 then
			local cfg = U.lobby
			local inside, ix0, ix1, iz0, iz1 = footprintRay(tops, originV, cfg.cell)
			destroyNamed(lobby, { "IslandRock", "IslandSpike" })
			run({ name = "Lobby", inside = inside, ix0 = ix0, ix1 = ix1, iz0 = iz0, iz1 = iz1, yTop = bottomOf(dirt, originV.Y), cfg = cfg, avoid = {} }, seed0)
		end
	end

	-- Arena-Insel (ganze Scheibe unter Ring und Feld, Freiraum um die Jet-Düsen)
	local arena = setFolder:FindFirstChild("Arena")
	if arena and U.arena then
		local body = named(arena, { "RingBody" })
		if #body > 0 then
			local cfg = U.arena
			local inside, ix0, ix1, iz0, iz1 = footprintHull(body, originV, cfg.cell)
			local avoid = {}
			for _, j in named(arena, { "JetHousing" }) do
				local q = j.Position - originV
				table.insert(avoid, { x = q.X, z = q.Z, r = cfg.jetClear })
			end
			destroyNamed(arena, { "RingRock", "RingSpike" })
			run({ name = "Arena", inside = inside, ix0 = ix0, ix1 = ix1, iz0 = iz0, iz1 = iz1, yTop = bottomOf(body, originV.Y), cfg = cfg, avoid = avoid }, seed0 + 3.7)
		end
	end

	-- Satelliten-Inseln (Tiefe nach Grösse)
	local sats = setFolder:FindFirstChild("Satellites")
	if sats and U.satellite then
		for i, s in sats:GetChildren() do
			local tops = named(s, { "IslandTop" })
			local dirt = named(s, { "IslandDirt" })
			if #tops > 0 and #dirt > 0 then
				local base = U.satellite
				local inside, ix0, ix1, iz0, iz1 = footprintRay(tops, originV, base.cell)
				local cells = 0
				for _, row in inside do
					for _ in row do
						cells += 1
					end
				end
				local r = math.sqrt(cells * base.cell * base.cell / math.pi)
				local cfg = table.clone(base)
				cfg.depth = r * base.depthShare
				cfg.upper = r * base.upperShare
				destroyNamed(s, { "IslandRock", "IslandSpike" })
				run({ name = "Satellit" .. i, inside = inside, ix0 = ix0, ix1 = ix1, iz0 = iz0, iz1 = iz1, yTop = bottomOf(dirt, originV.Y), cfg = cfg, avoid = {} }, seed0 + i * 1.9)
			end
		end
	end

	folder:SetAttribute("Parts", total)
	folder.Parent = setFolder

	-- Zapfen, Wurzeln, Tropfen der Details an die neue Unterseite hängen
	local details = (script.Parent :: Instance):FindFirstChild("SkyDetails")
	if details and setFolder:FindFirstChild("Details") then
		local ok, err = pcall(function()
			(require(details :: ModuleScript) :: any).hang(setFolder, setId, kit)
		end)
		if not ok then
			warn(`[SkyUnderside] {setId}: Hängende Deko fehlgeschlagen: {err}`)
		end
	end
	return total
end

return SkyUnderside
