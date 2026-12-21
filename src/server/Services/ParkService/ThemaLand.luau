--!strict
--[[
	ThemaLand – Terrain der Zusatz-Parks (21.12.2026, Wunsch des Nutzers): schwebende Insel des Drachen-Parks und
	Meeresgrund des Unterwasser-Parks. Gleiche Seen, Becken und Ecken wie im Dino-Park (Config/ParkTycoon).

	Jede Säule (x, z) folgt aus dem Stand: Höhe, Material, Wasser, Unterseite (`column`). Gebaut wird in Kacheln von
	64 Studs; nach einem Kauf nur die Kacheln, in denen sich eine Säule ändert (jede Terrain-Änderung geht an alle Geräte).
	Festes Terrain erscheint 2 Studs über dem Feldwert (T.groundY), Wasser genau auf dem Feldwert.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ParkConfig = require(ReplicatedStorage.Shared.Config.Park)
local ParkThemes = require(ReplicatedStorage.Shared.Config.ParkThemes)
local T = require(ReplicatedStorage.Shared.Config.ParkTycoon)

local M = Enum.Material

local Land = {}

--- s = Feldhöhe der Oberfläche, water = Wasserspiegel (nil = trocken), bottom = Unterseite (nil = Luft).
type Column = { s: number, mat: Enum.Material, water: number?, bottom: number }

local function smooth01(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

type Look = {
	shore: Enum.Material, -- Strand
	pebble: Enum.Material,
	bed: Enum.Material, -- flacher Seegrund
	deep: Enum.Material,
}

local DRAGON: Look = { shore = M.Limestone, pebble = M.Pebble, bed = M.Limestone, deep = M.Slate }
local OCEAN: Look = { shore = M.Salt, pebble = M.Salt, bed = M.Limestone, deep = M.Basalt }

--- See-Mulde: t = Abstand zur Wasserlinie (> 0 an Land). nil = zu weit weg.
local function basin(look: Look, t: number, r: number, depth: number, beach: number, waterY: number, n: number): (number?, Enum.Material?, number?)
	if t >= beach then
		return nil, nil, nil
	end
	local shoreS = waterY - T.groundY
	if t >= 0 then
		local u = t / beach
		local mat: Enum.Material? = if u > 0.62 + n * 0.25 then nil elseif u < 0.15 + n * 0.15 and n > 0.1 then look.pebble else look.shore
		return shoreS * (1 - smooth01(u)), mat, if t < 1.5 then waterY else nil
	end
	local v = math.clamp(-t / (r * 0.58), 0, 1)
	return shoreS - 0.6 - (depth - 0.6) * smooth01(v), if v < 0.35 + n * 0.2 then look.bed else look.deep, waterY
end

--- Rechner für alle Säulen eines Stands: fn(x, z) -> Column? (nil = nichts, nur Luft).
local function columns(id: string, state: any): (number, number) -> Column?
	local dragon = id == "dragon"
	local look = if dragon then DRAGON else OCEAN
	local half = ParkConfig.size / 2
	local f = ParkConfig.front
	local L = T.bigLake
	local wz, iz = T.waterZone(state), T.iceZone(state)
	local hot = not dragon and state.water >= 3 -- Lavabecken: flache, trockene Mulde (die Glut baut der Client)
	local x0, x1, z0, z1 = T.rect(state.area)
	local lakes = {}
	for _, l in T.getLakes() do
		if T.lakeVisible(state, l) then
			table.insert(lakes, { l = l, frozen = T.lakeFrozen(state, l), reach2 = (l.r * 1.25 + 10) ^ 2 })
		end
	end

	return function(x: number, z: number): Column?
		local n = math.noise(x / 7, z / 7, 3.3)
		local wide = math.noise(x / 21, z / 21, 9.1)
		local s, mat, water = 0, M.LeafyGrass, nil :: number?
		local bottom = -20

		if dragon then
			local inset = T.islandInset(state.area, x, z)
			if inset <= 0 then
				return nil
			end
			bottom = -T.islandDepth(inset, x, z)
			if inset < 5 then
				s = -((5 - inset) / 5) ^ 2 * 3 -- runder Rand
			end
			mat = if wide > 0.34 then M.Grass else M.LeafyGrass
		else
			local r = math.sqrt(x * x + (z - 30) ^ 2)
			if r > 440 then
				return nil
			end
			-- Sand mit Seegras-Flecken; ausserhalb des Parks sanfte Dünen, am Rand steigt der Fels zu den Riffwänden
			local inArea = x > x0 and x < x1 and z > z0 and z < z1
			mat = if wide > (if inArea then 0.3 else 0.44) then M.LeafyGrass elseif wide < -0.22 then M.Salt else M.Limestone
			local d = math.max(math.abs(x) - half - 16, -half - 16 - z, z - half - f.plazaDepth - 14)
			if d > 0 then
				local k = smooth01(d / 40)
				s = k * (1.4 + math.noise(x / 33, z / 33, 2.2) * 4)
				if r > 300 then
					local u = smooth01((r - 300) / 110)
					s += u * (46 + n * 8)
					if u > 0.1 + n * 0.1 then
						mat = if n > 0.25 then M.Slate elseif n < -0.35 then M.Limestone else M.Rock
					end
				end
			end
		end
		local ground = mat

		-- Vorplatz, Ankunftskreis, Weg vom Tor
		if math.abs(x) < f.plazaHalfWidth and z > half - 2 and z < half + f.plazaDepth - 2 then
			local dz = z - half - f.spawnDistance
			mat = if x * x + dz * dz < (f.spawnRadius + 4) ^ 2 then (if dragon then M.Limestone else M.Slate) else (if dragon then M.Pavement else M.Limestone)
		elseif math.abs(x) < 4.5 and z > T.front - 24 and z < half then
			mat = M.Limestone
		end

		-- Eis-Ecke bzw. leuchtende Tiefsee: weiche, ausfransende Fläche (gleiche Maske wie im Dino-Park)
		local cold = false
		if iz and mat == ground and x > iz.x0 - 30 and x < iz.x1 + 30 and z > iz.z0 - 30 and z < iz.z1 + 30 then
			if T.snowMask(iz, x, z) + math.noise(x / 5.3, z / 5.3, 6.6) * 0.07 < 1 then
				cold = true
				mat = if dragon then M.Snow elseif wide > 0.28 then M.Basalt else M.Slate
				if iz.lakeR > 0 and (x - iz.lakeX) ^ 2 + (z - iz.lakeZ) ^ 2 < (iz.lakeR + 2) ^ 2 then
					mat = if not dragon then M.Basalt elseif (x - iz.lakeX) ^ 2 + (z - iz.lakeZ) ^ 2 < iz.lakeR ^ 2 then M.Ice else M.Glacier
					if not dragon then
						s = -1 -- die leuchtende Fläche des Clients liegt darüber
					end
				end
			end
		end

		-- Grosser See
		if math.abs(x - L.x) < L.r + L.beach + 14 and math.abs(z - L.z) < L.r + L.beach + 14 then
			local t = -T.lakeInset(x, z) + math.noise(x / 9, z / 9, 7.3) * 1.5
			local bs, bm, bw = basin(look, t, L.r, L.depth, L.beach, L.water, n)
			if bs then
				return { s = bs, mat = bm or ground, water = bw, bottom = math.min(bottom, bs - 8) }
			end
		end
		-- Seen der Parkfläche
		for _, e in lakes do
			local dx, dz = x - e.l.x, z - e.l.z
			local d2 = dx * dx + dz * dz
			if d2 < e.reach2 then
				local t = math.sqrt(d2) - T.lakeEdge(e.l, math.atan2(dz, dx))
				if e.frozen then
					if t < 3 then
						local flat = if dragon then -0.6 else -1.3
						return { s = if t > 0 then flat * (1 - t / 3) else flat, mat = if not dragon then M.Basalt elseif t > -2 then M.Glacier else M.Ice, water = nil, bottom = bottom }
					end
				else
					local bs, bm, bw = basin(look, t, e.l.r, math.clamp(e.l.r * 0.28, 3, 7), 6, -1, n)
					if bs then
						return { s = bs, mat = bm or mat, water = bw, bottom = math.min(bottom, bs - 8) }
					end
				end
			end
		end
		-- Quelle bzw. Vulkanbecken hinten links
		if wz then
			local d = math.sqrt((x - wz.x) ^ 2 + (z - wz.z) ^ 2)
			if hot then
				if d < wz.r + 5 then
					local u = math.clamp((d - wz.r + 1) / 5, 0, 1)
					return { s = -4 * (1 - smooth01(u)), mat = if u < 0.7 + n * 0.3 then M.Basalt else mat, water = nil, bottom = bottom }
				end
			else
				local bs, bm, bw = basin(look, d - wz.r, wz.r, if state.water >= 3 then 7 else 5, 5, -1, n)
				if bs then
					return { s = bs, mat = bm or mat, water = bw, bottom = math.min(bottom, bs - 8) }
				end
			end
			if wz.cliff and not dragon and (x - wz.cliff.X) ^ 2 + (z - wz.cliff.Y) ^ 2 < (22 + n * 6) ^ 2 then
				mat = M.Basalt
			end
		end
		if cold and dragon then
			s += math.max(0, wide) * 0.7 -- sanfte Schneewehen
		end
		return { s = s, mat = mat, water = water, bottom = bottom }
	end
end

local function same(a: Column?, b: Column?): boolean
	if a == nil or b == nil then
		return a == b
	end
	return a.mat == b.mat and a.water == b.water and math.abs(a.s - b.s) < 0.05 and math.abs(a.bottom - b.bottom) < 0.5
end

--- Baut das Terrain einer Parzelle (id = "dragon" | "ocean"). prev = Stand, der schon steht (nil = alles neu). Wartet.
function Land.build(plotIndex: number, state: any, prev: any?)
	local id = ParkThemes.of(plotIndex)
	local dragon = id == "dragon"
	local terrain = Workspace.Terrain
	local base = ParkConfig.getPlotCFrame(plotIndex).Position
	local now = columns(id, state)
	local old = if prev then columns(id, prev) else nil
	local y0, y1 = if dragon then -100 else -20, if dragon then 12 else 72
	local rx0, rx1, rz0, rz1 = -256, 256, -256, 320
	if not dragon then
		rx0, rx1, rz0, rz1 = -448, 448, -448, 512
	end
	local tile = 64
	local cells = tile // 4
	local ny = (y1 - y0) // 4
	local t0 = os.clock()
	local function breathe()
		if os.clock() - t0 > 0.006 then
			task.wait()
			t0 = os.clock()
		end
	end
	for tx = rx0, rx1 - tile, tile do
		for tz = rz0, rz1 - tile, tile do
			local cols: { { any } } = {}
			local changed, any = old == nil, false
			for ix = 1, cells do
				local row: { any } = table.create(cells, false)
				local x = tx + (ix - 0.5) * 4
				for jz = 1, cells do
					local z = tz + (jz - 0.5) * 4
					local c = now(x, z)
					if c then
						row[jz] = c
						any = true
					end
					if not changed and old and not same(c, old(x, z)) then
						changed = true
					end
				end
				cols[ix] = row
				breathe()
			end
			if not changed or (old == nil and not any) then
				continue
			end
			local mats, occ, liq = table.create(cells), table.create(cells), table.create(cells)
			for ix = 1, cells do
				local ma, oa, la = table.create(ny), table.create(ny), table.create(ny)
				for iy = 1, ny do
					local lo = y0 + (iy - 1) * 4
					local mr, orow, lr = table.create(cells, M.Air), table.create(cells, 0), table.create(cells, 0)
					for jz = 1, cells do
						local c = cols[ix][jz]
						if c then
							local o = math.clamp((c.s - lo) / 4, 0, 1) * math.clamp((lo + 4 - c.bottom) / 4, 0, 1)
							if o > 0 then
								orow[jz] = o
								local deep = c.s - lo -- Tiefe unter der Oberfläche
								-- dicke Deckschicht: sonst scheint aus der Ferne die Erde durch; am Rand bleibt das Erdband sichtbar
								local rim = dragon and T.islandInset(state.area, tx + (ix - 0.5) * 4, tz + (jz - 0.5) * 4) < 12
								if not dragon or deep < (if rim then 6 else 14) then
									mr[jz] = c.mat
								elseif rim and deep < 15 then
									mr[jz] = M.Ground
								else
									mr[jz] = if math.noise((tx + ix * 4) / 19, lo / 11, (tz + jz * 4) / 19) > 0.12 then M.Slate else M.Rock
								end
							end
							if c.water and lo < c.water and lo + 8 > c.s then -- nur bis knapp unter den Seegrund
								lr[jz] = math.clamp((c.water - lo) / 4, 0, 1)
							end
						end
					end
					ma[iy], oa[iy], la[iy] = mr, orow, lr
				end
				mats[ix], occ[ix], liq[ix] = ma, oa, la
			end
			local lo = base + Vector3.new(tx, y0, tz)
			terrain:WriteVoxelChannels(Region3.new(lo, lo + Vector3.new(tile, y1 - y0, tile)), 4, { SolidMaterial = mats, SolidOccupancy = occ, LiquidOccupancy = liq })
			breathe()
		end
	end
end

--- Räumt das Terrain einer Parzelle (Vorschau im Studio).
function Land.clear(plotIndex: number)
	local cf = ParkConfig.getPlotCFrame(plotIndex)
	Workspace.Terrain:FillBlock(cf * CFrame.new(0, -14, 32), Vector3.new(960, 200, 1000), M.Air)
end

return Land
