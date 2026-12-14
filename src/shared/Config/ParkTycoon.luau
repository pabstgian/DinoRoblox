--!strict
--[[
	ParkTycoon.luau – Park zum Ausbauen (14.12.2026, Wunsch des Nutzers).

	Jeder Park beginnt als kleine Wiese mit zwei Bäumen und ohne Gehege. Am Eingang stehen runde Kauf-Felder wie in
	einem Tycoon: drauflaufen = nächste Stufe kaufen (Münzen). Vier Stränge:
	  area   Parkfläche: die Wiese wächst nach hinten und zur Seite. Die Zahl der Dinos im Park wächst mit.
	  fence  Gehege: Holzpflöcke, Holzzaun, Steinmauer, Elektrozaun. Läuft immer um die aktuelle Fläche.
	  water  Wasserbecken: Tümpel, Teich mit Schilf, See mit Steg, Wasserfall.
	  ice    Eiszeit-Ecke: Schneefleck, Eisschollen, Eishöhle, Gletscher (wird mit jeder Stufe grösser).

	Gespeichert in profile.extra.ParkTycoon = { area = 1..6, fence = 0..4, water = 0..4, ice = 0..4 }.
	Der Server (ParkService/Tycoon) baut alles und schreibt den Stand als Attribute ans Parzellen-Modell
	(Tycoon_area, Tycoon_fence, Tycoon_water, Tycoon_ice, Tycoon_cap). Der Client liest sie (Laufwege der Dinos,
	Terminal). Alle Werte sind hier zentral änderbar.

	Lokale Koordinaten wie Config/Park.luau: Mitte der Parzelle = (0, 0), Tor bei +Z. Die Fläche wächst von der
	Vorderkante (`front`) nach hinten (-Z).
]]

local Park = require(script.Parent.Park)

local T = {}

--- false: alter fester Park (Config/Park.luau getLandscape) statt Ausbau.
T.enabled = true

--- Sichtbare Bodenhöhe des Terrains (FillBlock Y -4..0 wird bei Y 2 gezeichnet), lokales Y.
T.groundY = 2

--- Vorderkante der Fläche (Zaun mit Tor), lokales Z.
T.front = Park.size / 2 - 4

T.lines = { "area", "fence", "water", "ice" }

export type State = { area: number, fence: number, water: number, ice: number }
export type Stage = { name: string, price: number, needs: number?, r: number?, width: number?, depth: number?, dinos: number? }

--- Parkfläche. Stufe 1 ist der Start (gratis). `dinos` = so viele Dinos darf man ausstellen.
T.area = {
	{ name = "Kleine Wiese", width = 70, depth = 56, dinos = 2, price = 0 },
	{ name = "Grosse Wiese", width = 124, depth = 100, dinos = 3, price = 1000 },
	{ name = "Lichtung", width = 176, depth = 140, dinos = 4, price = 8000 },
	{ name = "Tal", width = 236, depth = 196, dinos = 6, price = 60000 },
	{ name = "Weites Land", width = 290, depth = 256, dinos = 8, price = 400000 },
	{ name = "Riesenpark", width = 332, depth = 328, dinos = 10, price = 3000000 },
}

--- Gehege um die Fläche. `needs` = nötige Parkstufe.
T.fence = {
	{ name = "Holzpflöcke", price = 500, needs = 1 },
	{ name = "Holzzaun", price = 5000, needs = 2 },
	{ name = "Steinmauer", price = 50000, needs = 3 },
	{ name = "Elektrozaun", price = 500000, needs = 4 },
	-- 14.12.2026 (Wunsch des Nutzers: "richtig krasses Gehege am Schluss"): Festung aus Basalt mit Wachtürmen,
	-- Suchscheinwerfern, Lava-Rinnen und Riesen-Tor. Nur für den Riesenpark.
	{ name = "Titanen-Festung", price = 8000000, needs = 6 },
}

--- Wasserbecken (14.12.2026, Wunsch des Nutzers): immer in der hinteren LINKEN Ecke des Parks, der Fels des
--- Wasserfalls steht in der Ecke am Parkrand. Radius je Stufe. Lage: T.waterZone(state).
T.water = {
	{ name = "Tümpel", r = 9, price = 2500, needs = 2 },
	{ name = "Teich mit Schilf", r = 14, price = 20000, needs = 2 },
	{ name = "See mit Steg", r = 22, price = 150000, needs = 3 },
	{ name = "Wasserfall", r = 22, price = 1500000, needs = 4 },
}
T.cliffRadius = 15

--- Eiszeit-Ecke (14.12.2026, Wunsch des Nutzers): immer in der hinteren RECHTEN Ecke, ganzer Boden Schnee,
--- verschneite Bäume und Büsche, gefrorener See. `size` = Seitenlänge des Schnee-Quadrats, `lake` = Radius des
--- gefrorenen Sees. Lage: T.iceZone(state).
--- 14.12.2026 (Wunsch des Nutzers): Ecke und gefrorener See viel grösser (vorher 40/54/70/90, See 9/12/16).
--- Grenze: Eis-Ecke + Wasser-Ecke müssen in die Breite der nötigen Parkstufe passen (124 / 176 / 236).
T.ice = {
	{ name = "Schneefeld", size = 52, lake = 0, price = 5000, needs = 2 },
	{ name = "Gefrorener See", size = 70, lake = 15, price = 40000, needs = 2 },
	{ name = "Eishöhle", size = 100, lake = 22, price = 300000, needs = 3 },
	{ name = "Gletscher", size = 150, lake = 34, price = 2500000, needs = 4 },
}

--- Grösste Eis-Ecke, die auf Parkstufe `level` möglich ist (für Seen-Plätze).
function T.iceReserve(level: number): number
	local best = 0
	for _, s in T.ice do
		if (s.needs or 1) <= level then
			best = math.max(best, s.size :: number)
		end
	end
	return best
end

--- Kauf-Felder (Mitte, lokal): auf dem grauen Vorplatz vor dem Park (Wunsch des Nutzers), Reihe quer.
--- Vorplatz: z = Park.size/2 .. + plazaDepth; Ankunftskreis bei z = size/2 + spawnDistance (Mitte frei lassen).
T.pads = {
	area = Vector2.new(-33, Park.size / 2 + 13),
	fence = Vector2.new(-15, Park.size / 2 + 13),
	water = Vector2.new(15, Park.size / 2 + 13),
	ice = Vector2.new(33, Park.size / 2 + 13),
}
T.padRadius = 5

T.info = {
	area = { title = "PARK ERWEITERN", color = Color3.fromRGB(110, 214, 82), dark = Color3.fromRGB(46, 120, 40) },
	fence = { title = "GEHEGE", color = Color3.fromRGB(232, 150, 70), dark = Color3.fromRGB(130, 72, 30) },
	water = { title = "WASSERBECKEN", color = Color3.fromRGB(70, 180, 255), dark = Color3.fromRGB(24, 90, 160) },
	ice = { title = "EISZEIT-ECKE", color = Color3.fromRGB(190, 240, 255), dark = Color3.fromRGB(70, 140, 190) },
}

---------------------------------------------------------------------------
-- Stand
---------------------------------------------------------------------------

local function stagesOf(line: string): { Stage }
	return (T :: any)[line]
end

--- Höchste Stufe eines Strangs.
function T.maxStage(line: string): number
	return #stagesOf(line)
end

--- Gültiger Stand aus beliebigen Daten (Spielstand, Attribute).
function T.sanitize(raw: any): State
	local function read(key: string, min: number): number
		local v = if type(raw) == "table" then tonumber(raw[key]) else nil
		v = math.floor(v or min)
		return math.clamp(v, min, T.maxStage(key))
	end
	return { area = read("area", 1), fence = read("fence", 0), water = read("water", 0), ice = read("ice", 0) }
end

function T.start(): State
	return { area = 1, fence = 0, water = 0, ice = 0 }
end

--- Nächste Stufe (Nummer, Daten) oder nil, wenn alles gekauft ist.
function T.nextStage(line: string, state: State): (number?, Stage?)
	local current = (state :: any)[line] :: number
	local list = stagesOf(line)
	local n = current + 1
	if n > #list then
		return nil, nil
	end
	return n, list[n]
end

--- Nötige Parkstufe für Stufe `n` eines Strangs.
function T.needs(line: string, n: number): number
	if line == "area" then
		return n - 1
	end
	local s = stagesOf(line)[n]
	return if s and s.needs then s.needs else 1
end

--- So viele Dinos dürfen im Park stehen.
function T.capacity(state: State): number
	return math.min(T.area[state.area].dinos or 2, Park.slotCount)
end

--- Fläche einer Parkstufe: x0, x1, z0, z1 (lokal).
function T.rect(level: number): (number, number, number, number)
	local a = T.area[math.clamp(level, 1, #T.area)]
	local hw = (a.width :: number) / 2
	return -hw, hw, T.front - (a.depth :: number), T.front
end

--- Stand aus den Attributen des Parzellen-Modells (Client).
function T.fromAttributes(inst: Instance?): State
	if inst == nil then
		return T.start()
	end
	return T.sanitize({
		area = inst:GetAttribute("Tycoon_area"),
		fence = inst:GetAttribute("Tycoon_fence"),
		water = inst:GetAttribute("Tycoon_water"),
		ice = inst:GetAttribute("Tycoon_ice"),
	})
end

--- Zahl mit Tausender-Apostroph: 1500000 -> "1'500'000".
function T.formatNumber(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1'"):reverse()
	if out:sub(1, 1) == "'" then
		out = out:sub(2)
	end
	return out
end

---------------------------------------------------------------------------
-- Ecken-Zonen (wandern mit, wenn der Park grösser wird) und Seen
---------------------------------------------------------------------------

export type WaterZone = { x: number, z: number, r: number, cliff: Vector2?, dir: Vector2, bx0: number, bx1: number, bz0: number, bz1: number }
export type IceZone = { x0: number, x1: number, z0: number, z1: number, lakeX: number, lakeZ: number, lakeR: number, caveX: number, caveZ: number }

--- Wasserbecken des Stands (nil ohne Becken). Box bx/bz = Bereich, in dem keine Pflanzen stehen.
function T.waterZone(state: State): WaterZone?
	if state.water <= 0 then
		return nil
	end
	local x0, _, z0, _ = T.rect(state.area)
	local r = T.water[state.water].r :: number
	local dir = Vector2.new(1, 1).Unit
	local cliff: Vector2? = nil
	local center: Vector2
	if state.water >= 4 then
		cliff = Vector2.new(x0 + 14, z0 + 14)
		center = (cliff :: Vector2) + dir * (r + 11)
	else
		center = Vector2.new(x0 + r + 11, z0 + r + 11)
	end
	return {
		x = center.X, z = center.Y, r = r, cliff = cliff, dir = dir,
		bx0 = x0, bx1 = center.X + r + 7, bz0 = z0, bz1 = center.Y + r + 7,
	}
end

--- Eiszeit-Ecke des Stands (nil ohne Ecke).
function T.iceZone(state: State): IceZone?
	if state.ice <= 0 then
		return nil
	end
	local _, x1, z0, _ = T.rect(state.area)
	local s = T.ice[state.ice]
	local size = s.size :: number
	return {
		x0 = x1 - size, x1 = x1, z0 = z0, z1 = z0 + size,
		lakeX = x1 - size * 0.5, lakeZ = z0 + size * 0.62, lakeR = s.lake :: number,
		caveX = x1 - 15, caveZ = z0 + 15,
	}
end

function T.inIce(z: IceZone?, x: number, zz: number, margin: number?): boolean
	if z == nil then
		return false
	end
	local m = margin or 0
	return x > z.x0 - m and x < z.x1 + m and zz > z.z0 - m and zz < z.z1 + m
end

function T.inWaterBox(z: WaterZone?, x: number, zz: number, margin: number?): boolean
	if z == nil then
		return false
	end
	local m = margin or 0
	return x > z.bx0 - m and x < z.bx1 + m and zz > z.bz0 - m and zz < z.bz1 + m
end

export type Lake = { x: number, z: number, r: number, level: number }
local lakeCache: { Lake }? = nil

--- Seen, die mit der Parkfläche dazukommen (gross und klein, Wunsch des Nutzers). Nie in den Ecken-Zonen.
function T.getLakes(): { Lake }
	if lakeCache then
		return lakeCache
	end
	local rng = Random.new(2412)
	local list: { Lake } = {}
	-- 14.12.2026 (Wunsch des Nutzers: grosse Seen): mehr und grössere Seen (vorher 0/1/1/2/3/3, r 13-19 / 6-9)
	local counts = { 0, 1, 2, 2, 3, 4 }
	local function blocked(x: number, z: number, r: number, level: number): boolean
		if math.abs(x) < 14 + r and z > T.front - 30 - r then
			return true -- Eingang
		end
		-- die zwei Start-Bäume
		if (x + 21) ^ 2 + (z - 128) ^ 2 < (r + 10) ^ 2 or (x - 22) ^ 2 + (z - 122) ^ 2 < (r + 9) ^ 2 then
			return true
		end
		-- 14.12.2026: nur die eigene und die letzte Parkstufe prüfen (sonst bleiben kaum Seen übrig). Liegt ein See
		-- auf einer Zwischenstufe in der wandernden Wasser- oder Eis-Ecke, lässt T.lakeVisible ihn dort weg.
		for _, k in { math.max(level, 2), #T.area } do
			local x0, x1, z0, _ = T.rect(k)
			-- grösste Wasser-Ecke (links hinten) und Eis-Ecke (rechts hinten) dieser Parkstufe
			if x < x0 + 74 + r and z < z0 + 74 + r then
				return true
			end
			local ice = T.iceReserve(k) + 6
			if ice > 6 and x > x1 - ice - r and z < z0 + ice + r then
				return true
			end
		end
		for _, l in list do
			if (x - l.x) ^ 2 + (z - l.z) ^ 2 < (l.r + r + 14) ^ 2 then
				return true
			end
		end
		return false
	end
	for level, count in counts do
		local placed, tries = 0, 0
		while placed < count and tries < 400 do
			tries += 1
			local big = placed % 2 == 0
			local r = if big then rng:NextNumber(20, 30) else rng:NextNumber(8, 13)
			local x0, x1, z0, z1 = T.rect(level)
			local x = rng:NextNumber(x0 + r + 9, x1 - r - 9)
			local z = rng:NextNumber(z0 + r + 9, z1 - r - 9)
			-- 14.12.2026: Seen dürfen überall in der Fläche ihrer Stufe liegen (nicht nur im neuen Randstreifen),
			-- sonst passen keine grossen Seen hinein. Pflanzen halten ohnehin Abstand (T.isReserved).
			local inPrev = false
			if not inPrev and not blocked(x, z, r, level) then
				table.insert(list, { x = x, z = z, r = r, level = level })
				placed += 1
			end
		end
	end
	lakeCache = list
	return list
end

--- true, wenn See `l` beim Stand `state` gebaut wird (gekaufte Fläche, nicht in der Wasser- oder Eis-Ecke).
function T.lakeVisible(state: State, l: Lake): boolean
	if l.level > state.area then
		return false
	end
	local iz = T.iceZone(state)
	if iz and T.inIce(iz, l.x, l.z, l.r + 4) then
		return false
	end
	local wz = T.waterZone(state)
	if wz and T.inWaterBox(wz, l.x, l.z, l.r + 4) then
		return false
	end
	return true
end

---------------------------------------------------------------------------
-- Pflanzen (berechnet, fester Zufalls-Startwert): Server baut sie, Client kennt sie als Hindernisse
---------------------------------------------------------------------------

export type Decor = { x: number, z: number, kind: string, size: number, yaw: number, tint: number, level: number }

local decorCache: { Decor }? = nil

local function inside(level: number, x: number, z: number, margin: number): boolean
	local x0, x1, z0, z1 = T.rect(level)
	return x > x0 + margin and x < x1 - margin and z > z0 + margin and z < z1 - margin
end

--- Kleinste Parkstufe, in der (x, z) liegt.
function T.levelAt(x: number, z: number, margin: number): number?
	for level = 1, #T.area do
		if inside(level, x, z, margin) then
			return level
		end
	end
	return nil
end

--- Freigehaltene Bereiche (Seen, Weg, Eingang), egal ob schon gebaut. Die Ecken (Wasser, Eis) wandern mit
--- der Fläche: Pflanzen darin lässt der Client weg bzw. zeigt sie verschneit.
function T.isReserved(x: number, z: number, r: number): boolean
	for _, l in T.getLakes() do
		if (x - l.x) ^ 2 + (z - l.z) ^ 2 < (l.r + 6 + r) ^ 2 then
			return true
		end
	end
	if math.abs(x) < 7 + r then
		return true -- Weg vom Tor
	end
	if z > T.front - 14 - r and math.abs(x) < 12 + r then
		return true -- Eingang
	end
	return false
end

--- Alle Pflanzen des grössten Parks; `level` = ab welcher Parkstufe sie stehen.
function T.getDecor(): { Decor }
	if decorCache then
		return decorCache
	end
	local rng = Random.new(1414)
	local list: { Decor } = {}
	local taken: { { x: number, z: number, r: number } } = {}
	local function free(x: number, z: number, r: number): boolean
		if T.isReserved(x, z, r) then
			return false
		end
		for _, t in taken do
			if (x - t.x) ^ 2 + (z - t.z) ^ 2 < (t.r + r) ^ 2 then
				return false
			end
		end
		return true
	end
	--- Je Parkstufe ein Ring (Fläche dieser Stufe ohne die kleinere): `counts[stufe]` Stück.
	local function scatter(kind: string, counts: { number }, minS: number, maxS: number, foot: number)
		for level, count in counts do
		local rx0, rx1, rz0, rz1 = T.rect(level)
		local placed, tries = 0, 0
		while placed < count and tries < count * 60 do
			tries += 1
			local x = rng:NextNumber(rx0 + 5, rx1 - 5)
			local z = rng:NextNumber(rz0 + 5, rz1 - 5)
			local size = rng:NextNumber(minS, maxS)
			if T.levelAt(x, z, foot * size + 3) == level and free(x, z, foot * size) then
				table.insert(list, {
					x = x, z = z, kind = kind, size = size,
					yaw = rng:NextNumber(0, math.pi * 2), tint = rng:NextNumber(), level = level,
				})
				table.insert(taken, { x = x, z = z, r = foot * size })
				placed += 1
			end
		end
		end
	end
	-- Start: genau zwei Bäume auf der kleinen Wiese
	table.insert(list, { x = -21, z = 128, kind = "tree", size = 1.25, yaw = 0.4, tint = 0.55, level = 1 })
	table.insert(list, { x = 22, z = 122, kind = "tree", size = 0.95, yaw = 2.1, tint = 0.2, level = 1 })
	table.insert(taken, { x = -21, z = 128, r = 9 })
	table.insert(taken, { x = 22, z = 122, r = 7 })
	scatter("tree", { 0, 4, 7, 10, 12, 14 }, 0.85, 1.4, 6.5)
	scatter("pine", { 0, 0, 2, 3, 4, 5 }, 0.8, 1.3, 5)
	scatter("rock", { 1, 2, 3, 5, 6, 8 }, 0.8, 1.8, 3)
	scatter("bush", { 4, 8, 10, 14, 16, 18 }, 0.7, 1.3, 3)
	scatter("flowers", { 6, 9, 11, 13, 13, 13 }, 0.8, 1.2, 2.5)
	scatter("tuft", { 12, 16, 20, 26, 26, 28 }, 0.7, 1.2, 1.2)
	decorCache = list
	return list
end

---------------------------------------------------------------------------
-- Laufwege der Dinos (Client)
---------------------------------------------------------------------------

--- true, wenn ein Dino bei (x, z) stehen darf (in der Fläche, nicht im Wasser/Eis, nicht an Bäumen).
function T.isWalkable(state: State, x: number, z: number): boolean
	if not inside(state.area, x, z, 9) then
		return false
	end
	if z > T.front - 12 and math.abs(x) < 10 then
		return false -- Eingang freihalten
	end
	local wz = T.waterZone(state)
	if wz then
		if (x - wz.x) ^ 2 + (z - wz.z) ^ 2 < (wz.r + 4) ^ 2 then
			return false
		end
		local c = wz.cliff
		if c and (x - c.X) ^ 2 + (z - c.Y) ^ 2 < (T.cliffRadius + 5) ^ 2 then
			return false
		end
	end
	local iz = T.iceZone(state)
	if iz then
		if iz.lakeR > 0 and (x - iz.lakeX) ^ 2 + (z - iz.lakeZ) ^ 2 < (iz.lakeR + 2) ^ 2 then
			return false
		end
		if state.ice >= 3 and (x - iz.caveX) ^ 2 + (z - iz.caveZ) ^ 2 < (10 + state.ice * 4) ^ 2 then
			return false
		end
	end
	for _, l in T.getLakes() do
		if T.lakeVisible(state, l) and (x - l.x) ^ 2 + (z - l.z) ^ 2 < (l.r + 4) ^ 2 then
			return false
		end
	end
	for _, d in T.getDecor() do
		if d.level <= state.area and (d.kind == "tree" or d.kind == "pine" or d.kind == "rock") and not T.inWaterBox(wz, d.x, d.z) then
			local rr = if d.kind == "rock" then 2.5 * d.size else 4.5
			if (x - d.x) ^ 2 + (z - d.z) ^ 2 < rr * rr then
				return false
			end
		end
	end
	return true
end

--- Laufpunkte für den aktuellen Stand (Raster).
function T.walkPoints(state: State): { Vector2 }
	local out: { Vector2 } = {}
	local x0, x1, z0, z1 = T.rect(state.area)
	local rng = Random.new(77)
	local step = 9
	local x = x0 + 8
	while x < x1 - 8 do
		local z = z0 + 8
		while z < z1 - 8 do
			local px, pz = x + rng:NextNumber(-2.5, 2.5), z + rng:NextNumber(-2.5, 2.5)
			if T.isWalkable(state, px, pz) then
				table.insert(out, Vector2.new(px, pz))
			end
			z += step
		end
		x += step
	end
	return out
end

--- true, wenn die Strecke a -> b frei ist.
function T.isSegmentClear(state: State, a: Vector2, b: Vector2): boolean
	local d = b - a
	local n = math.max(1, math.ceil(d.Magnitude / 4))
	for i = 1, n do
		local p = a + d * (i / n)
		if not T.isWalkable(state, p.X, p.Y) then
			return false
		end
	end
	return true
end

return T
