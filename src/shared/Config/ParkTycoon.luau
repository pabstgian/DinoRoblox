--!strict
--[[
	ParkTycoon.luau – Park zum Ausbauen (14.12.2026, Wunsch des Nutzers).

	Jeder Park beginnt als kleine Wiese mit zwei Bäumen und ohne Gehege. Am Eingang stehen runde Kauf-Felder wie in
	einem Tycoon: drauflaufen = nächste Stufe kaufen (Münzen). Vier Stränge:
	  area   Parkfläche: die Wiese wächst nach hinten und zur Seite. Die Zahl der Dinos im Park wächst mit.
	  fence  Gehege: Holzpflöcke, Holzzaun, Steinmauer, Elektrozaun. Läuft immer um die aktuelle Fläche.
	  water  Wasserbecken: Tümpel, Teich mit Schilf, See mit Steg, Wasserfall.
	  ice    Eiszeit-Ecke: Schneefleck, Eisschollen, Eishöhle, Gletscher (wird mit jeder Stufe grösser).

	  rock   Steingarten (20.12.2026): grosse Findlinge, Moos, Kristalle, Felsbögen.

	20.12.2026 (Wunsch des Nutzers): 7 Parkstufen (gleiche Endgrösse, 25 Dinos), Eis- und Wasser-Strang je eine Stufe
	mehr, neuer Stein-Strang, Seen über den ganzen Park verteilt (im Schnee gefroren).
	Gespeichert in profile.extra.ParkTycoon = { v = 2, area = 1..7, fence = 0..5, water = 0..5, ice = 0..5, rock = 0..4 }.
	Alte Stände ohne `v` (6 Parkstufen) rechnet T.migrate um.
	Der Server (ParkService/Tycoon) baut alles und schreibt den Stand als Attribute ans Parzellen-Modell
	(Tycoon_area, Tycoon_fence, Tycoon_water, Tycoon_ice, Tycoon_cap). Der Client liest sie (Laufwege der Dinos,
	Terminal). Alle Werte sind hier zentral änderbar.

	Lokale Koordinaten wie Config/Park.luau: Mitte der Parzelle = (0, 0), Tor bei +Z. Die Fläche wächst von der
	Vorderkante (`front`) nach hinten (-Z).
]]

local Park = require(script.Parent.Park)
local ParkThemes = require(script.Parent.ParkThemes)

local T = {}

--- false: alter fester Park (Config/Park.luau getLandscape) statt Ausbau.
T.enabled = true

--- Sichtbare Bodenhöhe des Terrains (FillBlock Y -4..0 wird bei Y 2 gezeichnet), lokales Y.
T.groundY = 2

--- Vorderkante der Fläche (Zaun mit Tor), lokales Z.
T.front = Park.size / 2 - 4

T.lines = { "area", "fence", "water", "ice", "rock" }

export type State = { area: number, fence: number, water: number, ice: number, rock: number }
export type Stage = { name: string, price: number, needs: number?, r: number?, width: number?, depth: number?, dinos: number? }

--- Parkfläche. Stufe 1 ist der Start (gratis). `dinos` = so viele Dinos darf man ausstellen.
--- 20.12.2026 (Wunsch des Nutzers): eine Stufe mehr, gleiche Endgrösse und gleiche 25 Dinos, feiner verteilt.
T.area = {
	{ name = "Small Meadow", width = 70, depth = 56, dinos = 3, price = 0 },
	{ name = "Big Meadow", width = 110, depth = 88, dinos = 5, price = 1000 },
	{ name = "Clearing", width = 156, depth = 124, dinos = 8, price = 6000 },
	{ name = "Valley", width = 204, depth = 170, dinos = 11, price = 40000 },
	{ name = "Wide Land", width = 252, depth = 222, dinos = 15, price = 250000 },
	{ name = "Great Land", width = 296, depth = 276, dinos = 20, price = 1500000 },
	{ name = "Giant Park", width = 332, depth = 328, dinos = 25, price = 5000000 },
}

--- Alte Parkstufe (6 Stufen, vor dem 20.12.2026) -> neue Stufe (7 Stufen, gleiche Grösse oder grösser).
T.oldAreaMap = { 1, 3, 4, 5, 6, 7 }

--- Spielstand ohne Versions-Feld `v` auf die 7 Parkstufen umrechnen (nur Server, beim Lesen).
function T.migrate(raw: any): any
	if type(raw) ~= "table" or raw.v ~= nil then
		return raw
	end
	local copy = table.clone(raw)
	local a = tonumber(copy.area)
	if a then
		copy.area = T.oldAreaMap[math.clamp(math.floor(a), 1, #T.oldAreaMap)]
	end
	copy.v = 2
	return copy
end

--- Gehege um die Fläche. `needs` = nötige Parkstufe.
T.fence = {
	{ name = "Wooden Stakes", price = 500, needs = 1 },
	{ name = "Wooden Fence", price = 5000, needs = 2 },
	{ name = "Stone Wall", price = 50000, needs = 4 },
	{ name = "Electric Fence", price = 500000, needs = 5 },
	-- 14.12.2026 (Wunsch des Nutzers: "richtig krasses Gehege am Schluss"): Festung aus Basalt mit Wachtürmen,
	-- Suchscheinwerfern, Lava-Rinnen und Riesen-Tor. Nur für den Riesenpark.
	{ name = "Titan Fortress", price = 8000000, needs = 7 },
}

--- Wasserbecken (14.12.2026, Wunsch des Nutzers): immer in der hinteren LINKEN Ecke des Parks, der Fels des
--- Wasserfalls steht in der Ecke am Parkrand. Radius je Stufe. Lage: T.waterZone(state).
T.water = {
	{ name = "Pond", r = 9, price = 2500, needs = 2 },
	{ name = "Pond with Reeds", r = 14, price = 20000, needs = 2 },
	{ name = "Lake with Pier", r = 22, price = 150000, needs = 4 },
	{ name = "Wasserfall", r = 22, price = 1500000, needs = 5 },
	-- 20.12.2026 (Wunsch des Nutzers): See-Paradies mit Inseln und Seerosen
	{ name = "Lake Paradise", r = 26, price = 6000000, needs = 6 },
}
T.cliffRadius = 15

--- Grosser Dino-See (15.12.2026, Wunsch des Nutzers): immer da (auch neben der kleinen Start-Wiese), vorne links
--- neben dem Eingang. Sanftes, natürliches Ufer (Server: ParkService/Tycoon), Holzsteg bis nahe an die Seemitte
--- (Client: ParkController/Tycoon). Wasser-Dinos (Tags "Wasser" ohne "Land") schwimmen nur hier
--- (ParkController/Wander). Wird die Fläche grösser, liegt der See im Park; Zaun und Randsteine enden am Wasser.
---   x, z      Mitte (lokal)          r      mittlerer Radius der Wasserlinie (Ufer ist gewellt, T.lakeRadius)
---   beach     Breite des Strands (fällt sanft von der Wiese zum Wasser ab)
---   water     sichtbare Höhe des Wasserspiegels (lokales Y; Wiese sichtbar bei groundY = 2)   depth  grösste Tiefe
---   dockDir   Richtung vom See zum Ufer mit dem Steg (zum Eingang hin)
---   dockEnd   Steg endet so weit vor der Seemitte     dockWidth / dockHead  Breite / Plattform am Ende
T.bigLake = {
	x = -100,
	z = 118,
	r = 36,
	beach = 12,
	water = -0.6,
	depth = 9,
	dockDir = Vector2.new(1, 0.55).Unit,
	dockEnd = 22, -- 15.12.2026 (Nutzer: Steg viel zu lang, Platz für Dinos): vorher 6 / Plattform 10
	dockWidth = 5,
	dockHead = 8,
}

--- Radius der Wasserlinie in Richtung `angle` (gewelltes Ufer, ±5.5 um r).
function T.lakeRadius(angle: number): number
	local L = T.bigLake
	return L.r + 2.6 * math.sin(3 * angle + 0.7) + 1.8 * math.sin(5 * angle + 2.1) + 1.1 * math.sin(8 * angle + 4)
end

--- Abstand von der Wasserlinie: > 0 = im Wasser (so weit vom Ufer), < 0 = an Land.
function T.lakeInset(x: number, z: number): number
	local L = T.bigLake
	local dx, dz = x - L.x, z - L.z
	return T.lakeRadius(math.atan2(dz, dx)) - math.sqrt(dx * dx + dz * dz)
end

--- true, wenn (x, z) im See liegt oder näher als `margin` am Wasser.
function T.inBigLake(x: number, z: number, margin: number?): boolean
	return T.lakeInset(x, z) > -(margin or 0)
end

--- Steg: Anfang am Ufer (auf dem Strand) und Ende (Mitte der Plattform), lokal.
function T.dockLine(): (Vector2, Vector2)
	local L = T.bigLake
	local c = Vector2.new(L.x, L.z)
	local a = math.atan2(L.dockDir.Y, L.dockDir.X)
	return c + L.dockDir * (T.lakeRadius(a) + 5), c + L.dockDir * L.dockEnd
end

--- Abstand von (x, z) zum Steg (0 = auf dem Steg).
function T.dockDistance(x: number, z: number): number
	local L = T.bigLake
	local a, b = T.dockLine()
	local p = Vector2.new(x, z)
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
	local alongLine = (p - (a + ab * t)).Magnitude - L.dockWidth / 2
	local q = p - b
	local head = math.max(math.abs(q:Dot(L.dockDir)), math.abs(q:Dot(Vector2.new(-L.dockDir.Y, L.dockDir.X)))) - L.dockHead / 2
	return math.max(0, math.min(alongLine, head))
end

--- Eiszeit-Ecke (14.12.2026, Wunsch des Nutzers): immer in der hinteren RECHTEN Ecke, ganzer Boden Schnee,
--- verschneite Bäume und Büsche, gefrorener See. `size` = Seitenlänge des Schnee-Quadrats, `lake` = Radius des
--- gefrorenen Sees. Lage: T.iceZone(state).
--- 14.12.2026 (Wunsch des Nutzers): Ecke und gefrorener See viel grösser (vorher 40/54/70/90, See 9/12/16).
--- Grenze: Eis-Ecke + Wasser-Ecke müssen in die Breite der nötigen Parkstufe passen (124 / 176 / 236).
--- 20.12.2026 (Wunsch des Nutzers): Ecke grösser, eine Stufe mehr; Rand franst weich aus (T.snowMask).
T.ice = {
	{ name = "Snowfield", size = 58, lake = 0, price = 5000, needs = 3 },
	{ name = "Frozen Lake", size = 76, lake = 16, price = 40000, needs = 3 },
	{ name = "Ice Cave", size = 106, lake = 23, price = 300000, needs = 4 },
	{ name = "Gletscher", size = 144, lake = 32, price = 2500000, needs = 5 },
	{ name = "Ice Kingdom", size = 184, lake = 40, price = 9000000, needs = 7 },
}

--- Steingarten (20.12.2026, Wunsch des Nutzers: Steine detaillierter und schöner). Je Stufe mehr und schönere
--- Felsgruppen (Client: ParkController/Tycoon, Pflanzen-Art "formation" und "arch").
T.rock = {
	{ name = "Boulders", price = 3000, needs = 2 },
	{ name = "Mossy Rocks", price = 30000, needs = 3 },
	{ name = "Crystal Rocks", price = 300000, needs = 5 },
	{ name = "Rock Arches", price = 3000000, needs = 6 },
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
--- 20.12.2026: fünf Felder (Stein-Strang neu), achteckige Runen-Plattformen (Shared/ParkKit "Pad").
T.pads = {
	rock = Vector2.new(-54, Park.size / 2 + 13),
	area = Vector2.new(-36, Park.size / 2 + 13),
	fence = Vector2.new(-18, Park.size / 2 + 13),
	water = Vector2.new(18, Park.size / 2 + 13),
	ice = Vector2.new(36, Park.size / 2 + 13),
}
T.padRadius = 4.4 -- 21.12.2026: kleinere, schlichte Pads (Shared/ParkKit Pad)

T.info = {
	area = { title = "EXPAND PARK", color = Color3.fromRGB(110, 214, 82), dark = Color3.fromRGB(46, 120, 40) },
	fence = { title = "ENCLOSURE", color = Color3.fromRGB(232, 150, 70), dark = Color3.fromRGB(130, 72, 30) },
	water = { title = "WATER BASIN", color = Color3.fromRGB(70, 180, 255), dark = Color3.fromRGB(24, 90, 160) },
	ice = { title = "ICE AGE CORNER", color = Color3.fromRGB(190, 240, 255), dark = Color3.fromRGB(70, 140, 190) },
	rock = { title = "ROCK GARDEN", color = Color3.fromRGB(226, 178, 120), dark = Color3.fromRGB(112, 80, 52) },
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
	raw = T.migrate(raw) -- 20.12.2026: alte Stände (6 Parkstufen) umrechnen, auch für Bestenliste und Menü
	local function read(key: string, min: number): number
		local v = if type(raw) == "table" then tonumber(raw[key]) else nil
		v = math.floor(v or min)
		return math.clamp(v, min, T.maxStage(key))
	end
	return { area = read("area", 1), fence = read("fence", 0), water = read("water", 0), ice = read("ice", 0), rock = read("rock", 0) }
end

function T.start(): State
	return { area = 1, fence = 0, water = 0, ice = 0, rock = 0 }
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

--- 20.12.2026 (Wunsch des Nutzers): Plätze je Robux-Kauf "+5 Park-Plätze" (gezählt in profile.extra.Shop.parkPlus,
--- gleicher Wert wie Config/Monetization.parkPlus.slots).
T.plusSlots = 5

--- Gekaufte Plätze aus dem Spielstand.
function T.bonusOf(profile: any): number
	local extra = if type(profile) == "table" then profile.extra else nil
	local shop = if type(extra) == "table" then extra.Shop else nil
	local bought = if type(shop) == "table" then tonumber(shop.parkPlus) else nil
	return math.max(math.floor(bought or 0), 0) * T.plusSlots
end

--- So viele Dinos dürfen im Park stehen: Parkfläche (höchstens 25) + gekaufte Plätze.
function T.capacity(state: State, bonus: number?): number
	return math.min((T.area[state.area].dinos or 2) + (bonus or 0), Park.slotCount)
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
		v = 2,
		area = inst:GetAttribute("Tycoon_area"),
		fence = inst:GetAttribute("Tycoon_fence"),
		water = inst:GetAttribute("Tycoon_water"),
		ice = inst:GetAttribute("Tycoon_ice"),
		rock = inst:GetAttribute("Tycoon_rock"),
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
-- Tal rund um den Park (20.12.2026, Wunsch des Nutzers: ruhiger Hintergrund mit Bergen statt flacher Wiese)
---------------------------------------------------------------------------

--- Hügel ausserhalb des Parks: flach bis `flat` Studs vor dem Zaun (vorn: hinter dem Vorplatz bis `frontBox`), dann
--- sanft bis `height` ansteigend. Am Rand der Rasterzelle (`reach`) wieder flach. Server baut das Terrain
--- (ParkService/Tycoon), der Client stellt Wald und Bergkette darauf (ParkController/Kulisse). Feldhöhe; sichtbar
--- liegt der Boden 2 Studs höher (wie T.groundY).
T.hill = { flat = 40, rise = 430, height = 46, reach = 720, frontBox = 250 }

function T.hillHeight(x: number, z: number): number
	local H = T.hill
	local half = Park.size / 2
	local dx = math.max(math.abs(x) - half, 0)
	local dz = if z > 0 then math.max(z - H.frontBox, 0) else math.max(-z - half, 0)
	local d = math.sqrt(dx * dx + dz * dz)
	if d <= H.flat then
		return 0
	end
	local t = math.clamp((d - H.flat) / H.rise, 0, 1)
	local s = t * t * (3 - 2 * t)
	local edge = H.reach - math.max(math.abs(x), math.abs(z))
	local fade = math.clamp(edge / 70, 0, 1)
	local n = math.noise(x / 90, z / 90, 1.7) * 9 + math.noise(x / 31, z / 31, 5.2) * 3
	return math.max(0, (s ^ 1.2 * H.height + n * math.clamp(t * 2, 0, 1)) * fade)
end

--- Schwebende Insel des Drachen-Parks (21.12.2026): so viele Studs liegt (x, z) innerhalb des Rands (< 0 = in der Luft).
--- Fläche der Parkstufe + Rand, Vorplatz und grosser See, runde Ecken, gewellter Rand. Server (Terrain) und Client
--- (Deko am Rand) rechnen mit derselben Funktion.
function T.islandInset(level: number, x: number, z: number): number
	local I = ParkThemes.island
	local function box(x0: number, x1: number, z0: number, z1: number, round: number): number
		local dx = math.abs(x - (x0 + x1) / 2) - (x1 - x0) / 2 + round
		local dz = math.abs(z - (z0 + z1) / 2) - (z1 - z0) / 2 + round
		return round - math.sqrt(math.max(dx, 0) ^ 2 + math.max(dz, 0) ^ 2) - math.min(math.max(dx, dz), 0)
	end
	local x0, x1, z0, z1 = T.rect(level)
	local m = I.margin
	local p = I.plaza
	local L = T.bigLake
	local d = math.max(
		box(x0 - m, x1 + m, z0 - m, z1 + m, 22),
		box(p.x0, p.x1, p.z0, p.z1, 26),
		L.r + L.beach + 22 - math.sqrt((x - L.x) ^ 2 + (z - L.z) ^ 2)
	)
	return d + math.noise(x / 38, z / 38, 3.3) * 6 + math.noise(x / 13, z / 13, 7.1) * 2
end

--- Dicke des Felsens unter der Wiese: aussen dünn, innen tief, nach unten zerklüftet.
function T.islandDepth(inset: number, x: number, z: number): number
	local t = math.clamp(inset / 95, 0, 1)
	local n = math.noise(x / 24, z / 24, 5.7) * 14 + math.noise(x / 9, z / 9, 2.2) * 6
	return math.max(7 + t ^ 0.8 * ParkThemes.island.depth + n * math.clamp(inset / 30, 0, 1), 6)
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
		lakeX = x1 - size * 0.46, lakeZ = z0 + size * 0.56, lakeR = s.lake :: number,
		caveX = x1 - 15, caveZ = z0 + 15,
	}
end

--- Schnee-Maske (20.12.2026, Wunsch des Nutzers: keine harte gerade Schneegrenze): < 1 = Schnee. Abgerundete Ecke
--- (Superellipse) mit Rauschen; ausserhalb des Parkrands läuft der Schnee noch ~24 Studs weiter und franst aus.
--- Server (Terrain) und Client (verschneite Bäume) rechnen mit derselben Funktion.
function T.snowMask(z: IceZone, x: number, zz: number): number
	local w, d = (z.x1 - z.x0) * 1.12, (z.z1 - z.z0) * 1.12
	local u = if x <= z.x1 then (z.x1 - x) / w else (x - z.x1) / 24
	local v = if zz >= z.z0 then (zz - z.z0) / d else (z.z0 - zz) / 24
	local m = (u ^ 2.2 + v ^ 2.2) ^ (1 / 2.2)
	return m + math.noise(x / 23, zz / 23, 4.1) * 0.11 + math.noise(x / 8, zz / 8, 8.3) * 0.05
end

--- true, wenn (x, z) im Schnee liegt (margin in Studs: > 0 = auch knapp daneben).
function T.inIce(z: IceZone?, x: number, zz: number, margin: number?): boolean
	if z == nil then
		return false
	end
	local m = (margin or 0) / ((z.x1 - z.x0) * 1.12)
	return T.snowMask(z, x, zz) < 1 + m
end

function T.inWaterBox(z: WaterZone?, x: number, zz: number, margin: number?): boolean
	if z == nil then
		return false
	end
	local m = margin or 0
	return x > z.bx0 - m and x < z.bx1 + m and zz > z.bz0 - m and zz < z.bz1 + m
end

export type Lake = { x: number, z: number, r: number, level: number, water: number }

--- Seen über den ganzen Park (20.12.2026, Wunsch des Nutzers: "verteilt sie überall, auch im Eis, dort gefroren").
--- Feste Plätze, im Studio so gesucht, dass sie bei KEINEM möglichen Stand ins Wasserbecken, den Eis-See, die
--- Eishöhle, die Gletscher, den Eingang oder den grossen Dino-See ragen (darum nie ausgeblendet). Liegt die Mitte
--- im Schnee der Eis-Ecke (T.snowMask), ist der See gefroren (T.lakeFrozen).
--- 22.12.2026 (Wunsch des Nutzers: am Anfang weniger Wasser, jeder Wasser-Kauf bringt neue Becken): `water` = nötige
--- Wasser-Stufe, `level` = nötige Parkstufe. Jede Stufe bringt auch bei der kleinsten erlaubten Parkstufe etwas Neues.
--- Mit grossem Dino-See und Becken in der Ecke im grössten Park: Stufe 0 = 1, 1 = 2, 2 = 4, 3 = 6, 4 = 9, 5 = 13.
T.lakeList = {
	{ x = 12, z = 102, r = 11, level = 2, water = 2 },
	{ x = 42, z = 136, r = 14, level = 3, water = 2 },
	{ x = -3, z = 42, r = 26, level = 4, water = 3 },
	{ x = 67, z = 100, r = 12, level = 4, water = 3 },
	{ x = -69, z = 41, r = 18, level = 5, water = 4 },
	{ x = 89, z = 136, r = 12, level = 5, water = 4 },
	{ x = -34, z = -36, r = 24, level = 6, water = 5 },
	{ x = -116, z = 1, r = 13, level = 6, water = 5 },
	{ x = 97, z = 47, r = 28, level = 7, water = 5 },
	{ x = 26, z = -23, r = 18, level = 7, water = 4 },
	{ x = -105, z = -40, r = 12, level = 7, water = 5 },
}

function T.getLakes(): { Lake }
	return T.lakeList :: { Lake }
end

--- true, wenn See `l` beim Stand `state` gebaut wird (gekaufte Fläche und Wasser-Stufe).
function T.lakeVisible(state: State, l: Lake): boolean
	return l.level <= state.area and l.water <= state.water
end

--- true, wenn See `l` beim Stand `state` gefroren ist (Mitte im Schnee der Eis-Ecke).
function T.lakeFrozen(state: State, l: Lake): boolean
	local iz = T.iceZone(state)
	return iz ~= nil and T.lakeVisible(state, l) and T.snowMask(iz, l.x, l.z) < 1
end

--- Gewellter Rand eines Sees: Radius in Richtung `angle` (Seed = Nummer in der Liste).
function T.lakeEdge(l: Lake, angle: number): number
	local seed = l.x * 0.13 + l.z * 0.07
	return l.r * (1 + 0.1 * math.sin(3 * angle + seed) + 0.07 * math.sin(5 * angle + 2 * seed) + 0.04 * math.sin(9 * angle + 3 * seed))
end

---------------------------------------------------------------------------
-- Pflanzen (berechnet, fester Zufalls-Startwert): Server baut sie, Client kennt sie als Hindernisse
---------------------------------------------------------------------------

export type Decor = { x: number, z: number, kind: string, size: number, yaw: number, tint: number, level: number, rock: number? }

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
	if T.inBigLake(x, z, T.bigLake.beach + 3 + r) then
		return true -- grosser Dino-See mit Strand (15.12.2026)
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
	local function scatter(kind: string, counts: { number }, minS: number, maxS: number, foot: number, more: number?)
		for level, count in counts do
		local rx0, rx1, rz0, rz1 = T.rect(level)
		local placed, tries = 0, 0
		while placed < count and tries < count * 60 * (more or 1) do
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
	-- 20.12.2026: 7 Parkstufen; Felsen viel grösser und mehr (Wunsch des Nutzers), Steingarten-Felsgruppen
	-- ("formation", ab Stein-Stufe 1) und Felsbögen ("arch", ab Stein-Stufe 4)
	scatter("tree", { 0, 3, 5, 7, 9, 11, 13 }, 0.85, 1.4, 6.5)
	scatter("pine", { 0, 0, 1, 2, 3, 4, 5 }, 0.8, 1.3, 5)
	scatter("rock", { 1, 2, 3, 4, 6, 8, 10 }, 1.3, 3.0, 3)
	scatter("arch", { 0, 0, 1, 1, 1, 1, 2 }, 0.9, 1.2, 11)
	scatter("formation", { 0, 2, 3, 3, 4, 5, 6 }, 1.0, 1.7, 6)
	scatter("bush", { 4, 7, 9, 11, 14, 16, 18 }, 0.7, 1.3, 3)
	scatter("flowers", { 6, 8, 10, 11, 12, 13, 13 }, 0.8, 1.2, 2.5)
	local solidCount = #taken
	scatter("tuft", { 12, 15, 18, 22, 25, 28, 32 }, 0.7, 1.2, 1.2)
	-- 21.12.2026 (Wunsch des Nutzers): Fleischstücke für die Fleischfresser; zuletzt, damit alles andere am Platz bleibt
	-- (Grasbüschel zählen nicht als besetzt: das Fleisch darf im Gras liegen). tint wählt der Reihe nach das Modell.
	for i = #taken, solidCount + 1, -1 do
		taken[i] = nil
	end
	local before = #list
	scatter("meat", { 1, 1, 1, 1, 1, 1, 2 }, 0.95, 1.25, 3.5, 60) -- kleine Stücke: Keule, Knochenhaufen, Steaks, Schädel
	local small = #list
	scatter("meat", { 1, 1, 1, 1, 1, 2, 2 }, 0.9, 1.15, 5.5, 60) -- grosse Stücke: Gerippe, Rippen, Brustkorb
	for i = before + 1, #list do
		local m = list[i]
		m.tint = (if i <= small then (i - before - 1) % 4 + 0.5 else 4 + (i - small - 1) % 3 + 0.5) / 7
		-- Kein Gras und keine Blumen mitten im Fleisch (Stufe 99 = nie sichtbar, die Nummern der Liste bleiben gleich)
		local free = if i <= small then 4.5 else 6.5
		for k = 1, before do
			local d = list[k]
			if (d.kind == "tuft" or d.kind == "flowers") and (d.x - m.x) ^ 2 + (d.z - m.z) ^ 2 < free * free then
				d.level = 99
			end
		end
	end
	for _, d in list do
		if d.kind == "formation" then
			d.rock = 1
		elseif d.kind == "arch" then
			d.rock = 4
		end
	end
	decorCache = list
	return list
end

---------------------------------------------------------------------------
-- Laufwege der Dinos (Client)
---------------------------------------------------------------------------

--- Hindernisse eines Stands, einmal berechnet (20.12.2026: isWalkable läuft bei jedem Weg und für über tausend
--- Laufpunkte; vorher baute jeder Aufruf alle Zonen neu und prüfte alle Pflanzen, auch Blumen und Gras).
type WalkInfo = { key: number, wz: WaterZone?, iz: IceZone?, circles: { { x: number, z: number, r2: number } } }

--- true, wenn die Pflanze `d` beim Stand `state` steht (Parkstufe und, für den Steingarten, Stein-Stufe).
function T.decorShown(state: State, d: Decor): boolean
	return d.level <= state.area and (d.rock == nil or (state.rock or 0) >= d.rock)
end
local walkInfo: WalkInfo? = nil

local function getWalkInfo(state: State): WalkInfo
	local key = state.area * 1000 + state.water * 100 + state.ice * 10 + (state.rock or 0)
	local cached = walkInfo
	if cached and cached.key == key then
		return cached
	end
	local wz, iz = T.waterZone(state), T.iceZone(state)
	local circles = {}
	for _, l in T.getLakes() do
		if T.lakeVisible(state, l) then
			table.insert(circles, { x = l.x, z = l.z, r2 = (l.r + 4) ^ 2 })
		end
	end
	for _, d in T.getDecor() do
		local solid = d.kind == "tree" or d.kind == "pine" or d.kind == "rock" or d.kind == "formation" or d.kind == "arch"
		if solid and T.decorShown(state, d) and not T.inWaterBox(wz, d.x, d.z) then
			local rr = if d.kind == "rock" then 2.6 * d.size elseif d.kind == "formation" then 5.5 * d.size elseif d.kind == "arch" then 0 else 4.5
			table.insert(circles, { x = d.x, z = d.z, r2 = rr * rr })
			if d.kind == "arch" then
				-- Felsbogen: Dinos laufen unten durch, nur die zwei Füsse sind im Weg (Client: gleiche Masse)
				local ox, oz = math.cos(d.yaw) * 7 * d.size, -math.sin(d.yaw) * 7 * d.size
				local fr = (3.2 * d.size) ^ 2
				table.insert(circles, { x = d.x + ox, z = d.z + oz, r2 = fr })
				table.insert(circles, { x = d.x - ox, z = d.z - oz, r2 = fr })
			end
		end
	end
	local info: WalkInfo = { key = key, wz = wz, iz = iz, circles = circles }
	walkInfo = info
	return info
end

--- true, wenn ein Dino bei (x, z) stehen darf (in der Fläche, nicht im Wasser/Eis, nicht an Bäumen).
function T.isWalkable(state: State, x: number, z: number): boolean
	if not inside(state.area, x, z, 9) then
		return false
	end
	if z > T.front - 12 and math.abs(x) < 10 then
		return false -- Eingang freihalten
	end
	if T.inBigLake(x, z, 4) or T.dockDistance(x, z) < 3 then
		return false -- grosser Dino-See (15.12.2026): Land-Dinos bleiben am Ufer
	end
	local info = getWalkInfo(state)
	local wz = info.wz
	if wz then
		if (x - wz.x) ^ 2 + (z - wz.z) ^ 2 < (wz.r + 4) ^ 2 then
			return false
		end
		local c = wz.cliff
		if c and (x - c.X) ^ 2 + (z - c.Y) ^ 2 < (T.cliffRadius + 5) ^ 2 then
			return false
		end
	end
	local iz = info.iz
	if iz then
		if iz.lakeR > 0 and (x - iz.lakeX) ^ 2 + (z - iz.lakeZ) ^ 2 < (iz.lakeR + 2) ^ 2 then
			return false
		end
		if state.ice >= 3 and (x - iz.caveX) ^ 2 + (z - iz.caveZ) ^ 2 < (10 + state.ice * 4) ^ 2 then
			return false
		end
	end
	for _, c in info.circles do
		if (x - c.x) ^ 2 + (z - c.z) ^ 2 < c.r2 then
			return false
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
