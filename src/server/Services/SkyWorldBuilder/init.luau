--!strict
--[[
	SkyWorldBuilder – baut die "Drachenwelt" (Erstversion 16.12.2026): vier schwebende Themen-Sets (Tempel, Kristall,
	Feuer, Eis) hoch über den vier Zeitalter-Kopien der Map. Bauplan: ReplicatedStorage.Shared.Config.MapLook.SkyWorld.

	NUR Optik: keine Prompts, keine Tags, keine Teleports, keine Spawns, keine Kämpfe. Die Stationen stehen hier nur zum
	Ansehen (Originalbau der Haupt-Lobby in Set-Farben); benutzbar macht sie DragonArenaService beim ersten Besuch.
	Main.server lädt dieses Modul wie jeden Service per require(); es hat aber weder Init noch Start und baut von
	selbst NICHTS. Das Ergebnis liegt fest in Workspace.Drachenwelt (im Edit-Modus gebaut, mit dem Place gespeichert).

	Neu bauen (Studio-Befehlsleiste, Edit-Modus; ein altes Set gleichen Namens wird ersetzt):
	    require(game.ServerScriptService.Server.Services.SkyWorldBuilder).buildAll()
	    require(game.ServerScriptService.Server.Services.SkyWorldBuilder).build("Tempel")
	Nur die Stationen (Portal, Fusions-Maschine, Park-Portal, Tafeln, Kampf-Pult) neu bauen:
	    require(game.ServerScriptService.Server.Services.SkyWorldBuilder).rebuildStations()  -- oder rebuildStations("Eis")
	Nur den Himmel (fliegende Deko, Kind-Modul SkyDecor) neu bauen, Licht-Vorschau in Studio:
	    require(game.ServerScriptService.Server.Services.SkyWorldBuilder).buildSky()        -- oder buildSky("Eis")
	    require(game.ServerScriptService.Server.Services.SkyWorldBuilder).previewSky("Eis", true)
	    require(game.ServerScriptService.Server.Services.SkyWorldBuilder).previewSky()      -- zurück

	Masse wie die jetzige Map (Config/Map.luau, Map.getLayout()): Lobby-Platz 174 × 114 mit Abschrägung 27, Eier-Tribüne,
	Stationen und Glaswand an denselben Stellen; Arena 400 × 310 mit denselben Abschrägungen. Verhältnis
	Arena-Fläche / Platz-Fläche = Map.getLayout().ratio (5,956), gleich wie unten. Die Arena-Insel ist nur um
	SkyWorld.arenaShift nach Süden versetzt (Luftspalt).
	Mauern, Tore, Banner, Holztribünen, Zuschauer, Flutlicht-Masten und Anzeigetafel kommen aus denselben Bauteilen
	wie die echte Arena (MapService/Regions/ArenaDetail: Walls, Stands, Masts, Board), mit Themen-Farben. Boden,
	Arena-Typen und Boden-Deko fehlen absichtlich: innen ist offene Luft (später fliegen dort Drachen).

	Aufbau je Set (Workspace.Drachenwelt/<Set>):
	  Lobby/      Island (Insel mit Fels-Unterseite), Plaza, Tribune, Eggs (echte Ei-Modelle aus
	              ServerStorage.MapModels.Eggs), Stations (Rück-Portal "Rueckportal", Bestenlisten, Fusions-
	              Maschine "Lab", Park-Portal, Kampf-Pult: Attribut Attrappe; Bänke), Glass, Deco
	  Arena/      Ring (Deck und Fels-Unterbau), Jets (4 Düsen mit Flammen), Walls, Stands, Crowd, Masts, Board, Deco
	  Satellites/ 4 kleine Inseln mit je einem Themen-Detail
	  Himmel/     Wolkenmeer, Sterne, Funkeln, Mond/Planet/Nebel, ferne Inseln, Sternschnuppen, Themen-Flieger
	              (SkyDecor). Im Spiel nur sichtbar, solange die Kamera im Set ist (Controllers/SkyWorldSkyController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local SkyWorldBuilder = {}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad
local TAU = math.pi * 2
local WHITE = Color3.new(1, 1, 1)

---------------------------------------------------------------------------
-- Module (erst beim Bauen geladen)
---------------------------------------------------------------------------

local M: any = nil

local function mods(): any
	if M then
		return M
	end
	local config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
	local look = config:WaitForChild("MapLook")
	local mapService = script.Parent:WaitForChild("MapService")
	local detail = mapService:WaitForChild("Regions"):WaitForChild("ArenaDetail")
	M = {
		Map = require(config:WaitForChild("Map") :: ModuleScript),
		ArenaLook = require(look:WaitForChild("Arena") :: ModuleScript),
		Sky = require(look:WaitForChild("SkyWorld") :: ModuleScript),
		Blocks = require(mapService:WaitForChild("Blocks") :: ModuleScript),
		Util = require(detail:WaitForChild("Util") :: ModuleScript),
		Walls = require(detail:WaitForChild("Walls") :: ModuleScript),
		Stands = require(detail:WaitForChild("Stands") :: ModuleScript),
		Masts = require(detail:WaitForChild("Masts") :: ModuleScript),
		Board = require(detail:WaitForChild("Board") :: ModuleScript),
	}
	return M
end

---------------------------------------------------------------------------
-- Grund-Helfer
---------------------------------------------------------------------------

local function part(ctx: any, name: string, cf: CFrame, size: Vector3, color: Color3, opts: any?): BasePart
	return M.Util.part(ctx, name, cf, size, color, opts)
end

local function tone(c: Color3, t: number): Color3
	return M.Util.tone(c, t)
end

local function range(rng: any, a: number, b: number): number
	return M.Util.range(rng, a, b)
end

local function with(opts: any?, key: string, value: any): any
	local o = table.clone(opts or {})
	o[key] = value
	return o
end

local SOLID = { collide = true }

local function rect(ctx: any, name: string, x0: number, x1: number, z0: number, z1: number, y0: number, y1: number, color: Color3, opts: any?)
	if x1 - x0 < 0.01 or z1 - z0 < 0.01 or y1 - y0 < 0.01 then
		return nil
	end
	return part(ctx, name, CF((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), V3(x1 - x0, y1 - y0, z1 - z0), color, opts)
end

--- Zylinder mit senkrechter Achse (Mitte x, z; Durchmesser d; Höhe y0..y1).
local function disc(ctx: any, name: string, x: number, z: number, d: number, y0: number, y1: number, color: Color3, opts: any?)
	if y1 - y0 < 0.01 then
		return nil
	end
	return part(ctx, name, M.Util.vertical(x, y0, y1, z), V3(y1 - y0, d, d), color, with(opts, "shape", "Cylinder"))
end

--- Stab (Quader) von p nach q, quadratischer Querschnitt w.
local function beam(ctx: any, name: string, p: Vector3, q: Vector3, w: number, color: Color3, opts: any?, up: Vector3?)
	local d = q - p
	local len = d.Magnitude
	if len < 0.01 then
		return nil
	end
	local upv = up or Vector3.yAxis
	if math.abs(d.Unit:Dot(upv)) > 0.98 then
		upv = Vector3.xAxis
	end
	return part(ctx, name, CFrame.lookAt((p + q) / 2, q, upv), V3(w, w, len), color, opts)
end

--- Zylinder von p nach q (Durchmesser d).
local function rod(ctx: any, name: string, p: Vector3, q: Vector3, d: number, color: Color3, opts: any?)
	local dir = q - p
	local len = dir.Magnitude
	if len < 0.01 then
		return nil
	end
	local upv = if math.abs(dir.Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	local cf = CFrame.lookAt((p + q) / 2, q, upv) * ANG(0, math.pi / 2, 0)
	return part(ctx, name, cf, V3(len, d, d), color, with(opts, "shape", "Cylinder"))
end

--- Ei als Kugel-Mesh (gestreckt), Unterkante bei cf.
local function egg(ctx: any, cf: CFrame, d: number, color: Color3, spot: Color3?)
	local p = part(ctx, "Egg", cf * CF(0, d * 0.65, 0), V3(d, d * 1.3, d), color)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	if spot then
		part(ctx, "EggSpot", cf * CF(d * 0.38, d * 0.75, -d * 0.12), V3(d * 0.28, d * 0.28, d * 0.28), spot, { shape = "Ball" })
	end
	return p
end

local function light(p: BasePart, color: Color3, range_: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range_
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = p
	return l
end

---------------------------------------------------------------------------
-- Dreiecke und Vielecke (Keile)
---------------------------------------------------------------------------

--- Prisma über einem rechtwinkligen Dreieck: r = Ecke mit dem rechten Winkel, a und b die anderen Ecken (y egal).
local function rightTri(ctx: any, name: string, r: Vector3, a: Vector3, b: Vector3, y0: number, y1: number, color: Color3, opts: any?)
	local ra = V3(a.X - r.X, 0, a.Z - r.Z)
	local rb = V3(b.X - r.X, 0, b.Z - r.Z)
	local la, lb = ra.Magnitude, rb.Magnitude
	if la < 0.05 or lb < 0.05 or y1 - y0 < 0.01 then
		return
	end
	local yv = ra.Unit
	local zv = -rb.Unit
	local xv = yv:Cross(zv)
	local center = V3(r.X, (y0 + y1) / 2, r.Z) + ra / 2 + rb / 2
	part(ctx, name, CFrame.fromMatrix(center, xv, yv), V3(y1 - y0, la, lb), color, with(opts, "shape", "Wedge"))
end

--- Prisma über einem beliebigen Dreieck (zwei Keile, geteilt an der Höhe auf die längste Seite).
local function tri(ctx: any, name: string, p1: Vector3, p2: Vector3, p3: Vector3, y0: number, y1: number, color: Color3, opts: any?)
	local pts = { p1, p2, p3 }
	local best, bi = -1, 1
	for i = 1, 3 do
		local u, v = pts[i], pts[i % 3 + 1]
		local d = V3(v.X - u.X, 0, v.Z - u.Z).Magnitude
		if d > best then
			best, bi = d, i
		end
	end
	local u, v, w = pts[bi], pts[bi % 3 + 1], pts[(bi + 1) % 3 + 1]
	local uv = V3(v.X - u.X, 0, v.Z - u.Z)
	local uw = V3(w.X - u.X, 0, w.Z - u.Z)
	local den = uv:Dot(uv)
	if den < 0.01 then
		return
	end
	local f = V3(u.X, 0, u.Z) + uv * (uw:Dot(uv) / den)
	rightTri(ctx, name, f, u, w, y0, y1, color, opts)
	rightTri(ctx, name, f, v, w, y0, y1, color, opts)
end

--- Konvexes Vieleck (Liste von Vector3, y egal) als Platte y0..y1 (Fächer ab Ecke 1).
local function fill(ctx: any, name: string, poly: { Vector3 }, y0: number, y1: number, color: Color3, opts: any?)
	for i = 2, #poly - 1 do
		tri(ctx, name, poly[1], poly[i], poly[i + 1], y0, y1, color, opts)
	end
end

local function centroid(poly: { Vector3 }): Vector3
	local s = Vector3.zero
	for _, p in poly do
		s += V3(p.X, 0, p.Z)
	end
	return s / #poly
end

--- Normale je Kante (Kante i von Ecke i nach i+1), nach innen.
local function inwardNormals(poly: { Vector3 }): { Vector3 }
	local c = centroid(poly)
	local ns = {}
	for i, p in poly do
		local q = poly[i % #poly + 1]
		local d = V3(q.X - p.X, 0, q.Z - p.Z).Unit
		local n = V3(d.Z, 0, -d.X)
		if (c - (p + q) / 2):Dot(n) < 0 then
			n = -n
		end
		ns[i] = n
	end
	return ns
end

--- Vieleck um d nach innen versetzt (Gehrung, konvex).
local function inset(poly: { Vector3 }, d: number): { Vector3 }
	local ns = inwardNormals(poly)
	local out = {}
	local n = #poly
	for j = 1, n do
		local a = ns[(j - 2) % n + 1]
		local b = ns[j]
		local k = math.max(1 + a:Dot(b), 0.3)
		out[j] = poly[j] + (a + b) * (d / k)
	end
	return out
end

local function toPoly(list: { { number } }): { Vector3 }
	local out = {}
	for i, p in list do
		out[i] = V3(p[1], 0, p[2])
	end
	return out
end

---------------------------------------------------------------------------
-- Kleine Bauteile (Deko)
---------------------------------------------------------------------------

--- Pyramide aus 4 Eckkeilen (Spitze über der Mitte), Grundfläche w × w ab y0, Höhe h.
local function pyramid(ctx: any, name: string, cf: CFrame, w: number, h: number, color: Color3, opts: any?)
	local o = with(opts, "shape", "CornerWedge")
	local base = cf * CF(0, h / 2, 0)
	for _, q in { { 1, 1, 90 }, { 1, -1, 180 }, { -1, -1, -90 }, { -1, 1, 0 } } do
		part(ctx, name, base * CF(q[1] * w / 4, 0, q[2] * w / 4) * ANG(0, rad(q[3]), 0), V3(w / 2, h, w / 2), color, o)
	end
end

--- Kristall: Säule w × h mit Spitze. fine = Spitze aus 4 Eckkeilen, sonst ein schräger Eckkeil.
local function crystal(ctx: any, cf: CFrame, w: number, h: number, color: Color3, opts: any?, fine: boolean?)
	part(ctx, "Crystal", cf * CF(0, h / 2, 0), V3(w, h, w), color, opts)
	if fine then
		pyramid(ctx, "CrystalTip", cf * CF(0, h, 0), w, w * 1.3, color, opts)
	else
		part(ctx, "CrystalTip", cf * CF(0, h + w * 0.6, 0), V3(w, w * 1.2, w), color, with(opts, "shape", "CornerWedge"))
	end
end

--- Kristall-Gruppe: grosser Kristall in der Mitte, `count` schräge rundherum.
local function cluster(ctx: any, x: number, y: number, z: number, size: number, c1: Color3, c2: Color3, rng: any, opts: any?, count: number?)
	crystal(ctx, CF(x, y, z) * ANG(0, rad(45), 0), size * 0.42, size * 1.3, c1, opts, true)
	local n = count or 5
	for i = 1, n do
		local a = (i / n) * TAU + range(rng, -0.3, 0.3)
		local r = size * range(rng, 0.25, 0.4)
		local cf = CF(x + math.cos(a) * r, y - 0.5, z + math.sin(a) * r) * ANG(0, -a, 0) * ANG(0, 0, -rad(range(rng, 18, 38)))
		crystal(ctx, cf, size * range(rng, 0.2, 0.3), size * range(rng, 0.5, 0.9), if i % 2 == 0 then c2 else c1, opts)
	end
end

--- Palme (Stamm leicht gebogen, 6 Wedel, 2 Kokosnüsse).
local function palm(ctx: any, x: number, y: number, z: number, h: number, th: any, rng: any)
	local a = range(rng, 0, TAU)
	local lean = range(rng, 0.12, 0.28) * h
	local dir = V3(math.cos(a), 0, math.sin(a))
	local pts = {}
	for i = 0, 4 do
		local t = i / 4
		pts[i] = V3(x, y + h * t, z) + dir * lean * t * t
	end
	for i = 0, 3 do
		rod(ctx, "PalmTrunk", pts[i], pts[i + 1] + (pts[i + 1] - pts[i]).Unit * 0.4, h * (0.11 - i * 0.012), tone(th.trunk, if i % 2 == 0 then 0 else 0.12))
	end
	local top = pts[4]
	for k = 1, 6 do
		local fa = (k / 6) * TAU + a
		local L = h * 0.5
		local cf = CF(top) * ANG(0, fa, 0) * ANG(rad(-28), 0, 0) * CF(0, 0, -L / 2)
		part(ctx, "PalmFrond", cf, V3(h * 0.16, 0.5, L), if k % 2 == 0 then th.foliage else th.foliage2)
	end
	for k = 1, 2 do
		part(ctx, "Coconut", CF(top + V3(math.cos(a + k * 2.5), -1.2, math.sin(a + k * 2.5)) * 1.1), V3(1.6, 1.6, 1.6), tone(th.trunk, -0.25), { shape = "Ball" })
	end
end

--- Laubbaum (Stamm, 3 schräge Laub-Würfel).
local function roundTree(ctx: any, x: number, y: number, z: number, h: number, trunk: Color3, c1: Color3, c2: Color3, rng: any, opts: any?)
	disc(ctx, "TreeTrunk", x, z, h * 0.12, y, y + h * 0.62, trunk)
	local s = h * 0.42
	part(ctx, "TreeLeaves", CF(x, y + h * 0.72, z) * ANG(rad(20), rad(35), rad(15)), V3(s, s, s), c1, opts)
	part(ctx, "TreeLeaves", CF(x + s * 0.4, y + h * 0.62, z - s * 0.25) * ANG(rad(-15), rad(10), rad(30)), V3(s * 0.75, s * 0.75, s * 0.75), c2, opts)
	part(ctx, "TreeLeaves", CF(x - s * 0.4, y + h * 0.6, z + s * 0.3) * ANG(rad(25), rad(-20), rad(-10)), V3(s * 0.7, s * 0.7, s * 0.7), tone(c1, 0.1), opts)
end

--- Tanne (Stamm, 3 Pyramiden-Stufen). snowy = oberste Stufe weiss und Schnee-Kränze.
local function pine(ctx: any, x: number, y: number, z: number, h: number, th: any, snowy: boolean)
	disc(ctx, "PineTrunk", x, z, h * 0.09, y, y + h * 0.3, th.trunk)
	for j = 0, 2 do
		local w = h * (0.56 - 0.14 * j)
		local by = y + h * (0.16 + 0.24 * j)
		local col = if snowy and j == 2 then WHITE else tone(th.foliage, j * 0.05)
		pyramid(ctx, "PineTier", CF(x, by, z) * ANG(0, rad(45 * j), 0), w, h * 0.38, col)
		if snowy and j < 2 then
			part(ctx, "PineSnow", CF(x, by + 0.3, z) * ANG(0, rad(45 * j + 45), 0), V3(w * 0.72, 0.6, w * 0.72), WHITE)
		end
	end
end

--- Säule (Fuss, Schaft, Kapitell). Unterkante y.
local function column(ctx: any, x: number, y: number, z: number, h: number, d: number, color: Color3, opts: any?)
	rect(ctx, "ColumnBase", x - d * 0.65, x + d * 0.65, z - d * 0.65, z + d * 0.65, y, y + d * 0.35, tone(color, -0.08), opts)
	disc(ctx, "ColumnShaft", x, z, d, y + d * 0.35, y + h - d * 0.35, color, opts)
	rect(ctx, "ColumnCap", x - d * 0.7, x + d * 0.7, z - d * 0.7, z + d * 0.7, y + h - d * 0.35, y + h, tone(color, 0.1), opts)
end

--- Laterne (Mast, Arm, Leuchte mit Licht).
local function lamp(ctx: any, x: number, y: number, z: number, h: number, th: any)
	disc(ctx, "LampPole", x, z, 0.9, y, y + h, th.metal)
	rect(ctx, "LampCap", x - 1.4, x + 1.4, z - 1.4, z + 1.4, y + h, y + h + 0.6, th.metal)
	local head = part(ctx, "LampHead", CF(x, y + h + 1.8, z), V3(1.8, 2.4, 1.8), th.lamp, { material = "Neon" })
	rect(ctx, "LampTop", x - 1.3, x + 1.3, z - 1.3, z + 1.3, y + h + 3, y + h + 3.6, th.metal)
	light(head, th.lamp, 18, 1.2)
end

--- Feuerschale mit Fire (sparsam verwenden).
local function brazier(ctx: any, x: number, y: number, z: number, s: number, th: any)
	rect(ctx, "BrazierFoot", x - s * 0.6, x + s * 0.6, z - s * 0.6, z + s * 0.6, y, y + s * 1.6, tone(th.stone, -0.1))
	disc(ctx, "BrazierBowl", x, z, s * 2, y + s * 1.6, y + s * 2.3, th.metal)
	local ember = disc(ctx, "BrazierEmber", x, z, s * 1.6, y + s * 2.3, y + s * 2.45, th.flame, { material = "Neon" })
	if ember then
		local fire = Instance.new("Fire")
		fire.Color = th.flame
		fire.SecondaryColor = th.flameCore
		fire.Size = s * 2.2
		fire.Heat = 9
		fire.Parent = ember
	end
end

--- Eiszapfen / Fels-Zapfen: umgedrehter Eckkeil, Spitze unten. Oberkante y.
local function spike(ctx: any, name: string, x: number, y: number, z: number, w: number, L: number, yaw: number, color: Color3, opts: any?)
	part(ctx, name, CF(x, y - L / 2, z) * ANG(0, yaw, math.pi), V3(w, L, w), color, with(opts, "shape", "CornerWedge"))
end

--- Senkrechte Platte vor einem Rand: p = Oberkante aussen, out = Richtung nach aussen (waagrecht, Einheit).
local function sheet(ctx: any, name: string, p: Vector3, out: Vector3, width: number, length: number, thick: number, color: Color3, opts: any?)
	local tangent = V3(-out.Z, 0, out.X)
	local cf = CFrame.fromMatrix(p + out * (thick / 2) + V3(0, -length / 2, 0), tangent, Vector3.yAxis)
	return part(ctx, name, cf, V3(width, length, thick), color, opts)
end

--- Nest (Zweig-Ring, Boden) mit Eiern.
local function nest(ctx: any, x: number, y: number, z: number, r: number, th: any, rng: any, eggColors: { Color3 }, count: number?)
	local twig = Color3.fromHex("#8A5A35")
	disc(ctx, "NestBottom", x, z, r * 1.7, y, y + r * 0.25, tone(twig, -0.15))
	local n = 9
	for i = 1, n do
		local a = (i / n) * TAU
		local cf = CF(x + math.cos(a) * r, y + r * 0.3, z + math.sin(a) * r) * ANG(0, -a, 0) * ANG(rad(range(rng, -12, 12)), 0, rad(range(rng, -15, 15)))
		part(ctx, "NestTwig", cf, V3(r * 0.42, r * 0.36, (TAU * r / n) * 1.35), if i % 2 == 0 then twig else tone(twig, 0.15))
	end
	local k = count or 3
	for i = 1, k do
		local a = (i / k) * TAU + 0.4
		local off = if k == 1 then 0 else r * 0.38
		local d = r * (if k == 1 then 0.75 else 0.55)
		egg(ctx, CF(x + math.cos(a) * off, y + r * 0.2, z + math.sin(a) * off) * ANG(rad(range(rng, -10, 10)), 0, rad(range(rng, -10, 10))), d, eggColors[(i - 1) % #eggColors + 1], WHITE)
	end
end

--[[
	Drachen-Statue aus Klötzen (Sockel, Leib, Hals, Kopf, Hörner, Augen, Beine, Flügel, Schwanz, Rücken-Zacken).
	cf = Mitte der Sockel-Unterkante, Blick nach lokal -Z. s = Massstab (1 = etwa 20 hoch).
]]
local function dragonStatue(ctx: any, cf: CFrame, s: number, color: Color3, eye: Color3, plinth: Color3)
	local function p(name: string, lcf: CFrame, size: Vector3, col: Color3, opts: any?)
		local pos = lcf.Position * s
		part(ctx, name, cf * (CF(pos) * lcf.Rotation), size * s, col, opts)
	end
	local dark = tone(color, -0.15)
	p("StatuePlinth", CF(0, 1.5, 0), V3(11, 3, 15), plinth, SOLID)
	p("StatuePlinthTrim", CF(0, 3.15, 0), V3(11.6, 0.3, 15.6), tone(plinth, 0.15))
	p("StatueBody", CF(0, 8.3, 1) * ANG(rad(-8), 0, 0), V3(6, 5.5, 10), color)
	p("StatueNeck", CF(0, 11.5, -4) * ANG(rad(-25), 0, 0), V3(4.2, 8, 4.2), color)
	p("StatueHead", CF(0, 15.6, -7.5), V3(4.6, 4, 6.5), color)
	p("StatueSnout", CF(0, 14.7, -11.8), V3(3.4, 2.6, 3.6), color)
	for _, sx in { -1, 1 } do
		p("StatueHorn", CF(sx * 1.5, 18.4, -5.6) * ANG(rad(-20), 0, 0), V3(0.9, 3, 2.2), dark, { shape = "Wedge" })
		p("StatueEye", CF(sx * 2.35, 16.3, -9.4), V3(0.9, 0.9, 0.9), eye, { shape = "Ball", material = "Neon" })
		p("StatueLeg", CF(sx * 2.6, 5.5, -3), V3(2, 5, 2.4), dark)
		p("StatueLeg", CF(sx * 2.8, 5.5, 4.5), V3(2.4, 5, 3), dark)
		p("StatueWing", CF(sx * 5.3, 13, 2) * ANG(0, 0, -sx * rad(35)), V3(0.6, 9, 8), color, { shape = "Wedge" })
		p("StatueWing", CF(sx * 9.3, 16.2, 4) * ANG(0, 0, -sx * rad(58)), V3(0.5, 7, 6.5), tone(color, 0.08), { shape = "Wedge" })
	end
	p("StatueTail", CF(0, 7.2, 7.6) * ANG(rad(14), 0, 0), V3(3.4, 3.2, 5.5), color)
	p("StatueTail", CF(0, 5.4, 11.6) * ANG(rad(8), 0, 0), V3(2.4, 2.4, 5), dark)
	p("StatueTail", CF(0, 4.4, 15.3), V3(1.6, 1.6, 4.5), color)
	for k = 0, 2 do
		p("StatueSpike", CF(0, 11.6 - k * 0.6, -0.5 + k * 3), V3(0.6, 1.8, 2.2), dark, { shape = "Wedge" })
	end
end

local RAINBOW = {
	Color3.fromHex("#FF5C7A"),
	Color3.fromHex("#FFC531"),
	Color3.fromHex("#8CF03C"),
	Color3.fromHex("#3FA9FF"),
	Color3.fromHex("#B05CFF"),
	Color3.fromHex("#FF8A3D"),
}

---------------------------------------------------------------------------
-- Schwebende Insel (Vieleck mit Fels-Unterseite)
---------------------------------------------------------------------------

--[[
	poly: Umriss oben (konvex). topY: Oberkante. spec: lip, dirt, layers, layerHeight, inset, jitter, stalactites,
	stalLength {min, max}, stalWidth {min, max}. Rückgabe: Unterkante der letzten Stufe.
]]
local function island(ctx: any, poly: { Vector3 }, topY: number, th: any, spec: any, rng: any): number
	fill(ctx, "IslandTop", poly, topY - spec.lip, topY, th.lip, { collide = true, material = th.lipMat })
	local y = topY - spec.lip
	fill(ctx, "IslandDirt", inset(poly, 0.3), y - spec.dirt, y + 0.02, th.dirt, SOLID)
	y -= spec.dirt
	local last = poly
	for i = 1, spec.layers do
		local p = inset(poly, spec.inset * i)
		local c = centroid(p)
		for j, v in p do
			local away = V3(v.X - c.X, 0, v.Z - c.Z)
			if away.Magnitude > spec.jitter * 3 then
				p[j] = v + away.Unit * range(rng, -spec.jitter, spec.jitter)
			end
		end
		local h = spec.layerHeight * range(rng, 0.85, 1.15)
		fill(ctx, "IslandRock", p, y - h, y + 0.02, tone(th.rock, if i % 2 == 0 then 0.07 else -0.03), SOLID)
		y -= h
		last = p
	end
	local c = centroid(last)
	for k = 1, spec.stalactites do
		local v = last[((k * 3) % #last) + 1]
		local pos = c + (V3(v.X, 0, v.Z) - c) * range(rng, 0.15, 0.55)
		local w = range(rng, spec.stalWidth[1], spec.stalWidth[2])
		local L = range(rng, spec.stalLength[1], spec.stalLength[2])
		spike(ctx, "IslandSpike", pos.X, y + 1, pos.Z, w, L, range(rng, 0, TAU), tone(th.rock, -0.08), SOLID)
	end
	return y
end

--- Punkte entlang der Kanten eines Vielecks: { pos, out (nach aussen), edge index }, je Kante `per` Stück.
local function rimPoints(poly: { Vector3 }, per: number, rng: any, skip: ((Vector3) -> boolean)?): { any }
	local ns = inwardNormals(poly)
	local out = {}
	for i, p in poly do
		local q = poly[i % #poly + 1]
		local len = V3(q.X - p.X, 0, q.Z - p.Z).Magnitude
		local n = math.max(1, math.floor(per * len / 60 + 0.5))
		for k = 1, n do
			local t = (k - 0.5) / n + range(rng, -0.15, 0.15) / n
			local pos = p:Lerp(q, t)
			if skip == nil or not skip(pos) then
				table.insert(out, { pos = V3(pos.X, 0, pos.Z), out = -ns[i], edge = i })
			end
		end
	end
	return out
end

--- Rand-Deko je Thema: Ranken (Tempel), Kristalle (Kristall), Lava-Risse und -Tropfen (Feuer), Eiszapfen (Eis).
local function rimDeco(ctx: any, setId: string, points: { any }, topY: number, th: any, rng: any, scale: number)
	for _, rp in points do
		local p: Vector3 = rp.pos
		local out: Vector3 = rp.out
		if setId == "Tempel" then
			local L = range(rng, 8, 30) * scale
			sheet(ctx, "Vine", V3(p.X, topY + 0.3, p.Z), out, 1.4, L, 0.5, if range(rng, 0, 1) > 0.5 then th.foliage else th.foliage2)
			part(ctx, "VineLeaf", CF(p + out * 0.9 + V3(0, topY - L * 0.6, 0)) * ANG(0, range(rng, 0, TAU), rad(45)), V3(2.2, 2.2, 0.6), th.foliage2)
		elseif setId == "Kristall" then
			local cf = CF(p - out * 2 + V3(0, topY - 1.5, 0)) * CFrame.lookAt(Vector3.zero, out) * ANG(rad(-40), 0, 0)
			crystal(ctx, cf, range(rng, 2, 3.5) * scale, range(rng, 5, 9) * scale, if range(rng, 0, 1) > 0.5 then th.crystal else th.crystal2, { material = "Neon", transparency = 0.1 })
		elseif setId == "Feuer" then
			local L = range(rng, 6, 14) * scale
			sheet(ctx, "LavaCrack", V3(p.X, topY + 0.1, p.Z) - out * 0.1, out, 1.1, L, 0.5, th.lava, { material = "Neon" })
			spike(ctx, "LavaDrip", p.X + out.X * 0.8, topY - L + 0.5, p.Z + out.Z * 0.8, 1.6, range(rng, 3, 7), range(rng, 0, TAU), th.lava, { material = "Neon" })
		elseif setId == "Eis" then
			spike(ctx, "Icicle", p.X + out.X * 0.9, topY - 3.5, p.Z + out.Z * 0.9, range(rng, 1.8, 3.5) * scale, range(rng, 5, 14) * scale, range(rng, 0, TAU), th.ice, { material = "Ice", transparency = 0.1 })
		end
	end
end

---------------------------------------------------------------------------
-- Lobby
---------------------------------------------------------------------------

local function sub(ctx: any, folder: Instance, localCf: CFrame?): any
	return M.Blocks.sub(ctx, folder, localCf)
end

local function lobbyIsland(ctx: any, set: any, th: any, rng: any)
	local Sky = M.Sky
	local hull = toPoly(Sky.lobbyHull)
	local spec = table.clone(Sky.island)
	island(ctx, hull, -0.5, th, spec, rng)
	rimDeco(ctx, set.id, rimPoints(hull, 2.4, rng, function(p)
		return p.Z > 55 -- nicht vor der Glaswand (Arena-Seite)
	end), -0.5, th, rng, 1.4)
end

local function lobbyPlaza(ctx: any, th: any)
	local Map = M.Map
	local pl = Map.lobby.plaza
	local hw, hd, ch = pl.width / 2, pl.depth / 2, pl.frontChamfer
	local o = { collide = true }
	local c = th.plaza
	local y0, y1 = -1.5, 0
	rect(ctx, "Plaza", -hw, hw, -hd, hd - ch, y0, y1, c, o)
	rect(ctx, "Plaza", -hw + ch, hw - ch, hd - ch, hd, y0, y1, c, o)
	rightTri(ctx, "Plaza", V3(hw - ch, 0, hd - ch), V3(hw, 0, hd - ch), V3(hw - ch, 0, hd), y0, y1, c, o)
	rightTri(ctx, "Plaza", V3(-hw + ch, 0, hd - ch), V3(-hw, 0, hd - ch), V3(-hw + ch, 0, hd), y0, y1, c, o)
	-- Vorplatz der Tribüne, Nischen
	rect(ctx, "Forecourt", -72, 72, -114, -hd, y0, y1, c, o)
	local fk, nk = Map.lobby.fuserNook, Map.lobby.parkNook
	rect(ctx, "FuserNook", hw, hw + fk.depth, fk.z[1], fk.z[2], y0, y1, c, o)
	rect(ctx, "ParkNook", -hw - nk.depth, -hw, nk.z[1], nk.z[2], y0, y1, c, o)
	-- Fugen-Raster
	local line = tone(c, -0.1)
	for x = -76, 76, 19 do
		rect(ctx, "PlazaLine", x - 0.35, x + 0.35, -hd + 2, hd - ch - 2, 0, 0.06, line)
	end
	for z = -38, 19, 19 do
		rect(ctx, "PlazaLine", -hw + 2, hw - 2, z - 0.35, z + 0.35, 0, 0.06, line)
	end
	-- Muster-Feld unter dem Portal
	local pf = Map.lobby.portalField
	rect(ctx, "PortalField", -pf.size / 2, pf.size / 2, -pf.size / 2, pf.size / 2, -1, 0.12, th.plazaAlt, o)
	part(ctx, "PortalFieldDiamond", CF(0, 0.08, 0) * ANG(0, rad(45), 0), V3(38, 0.2, 38), th.gold)
	disc(ctx, "PortalFieldDisc", 0, 0, 34, 0.18, 0.3, tone(th.plazaAlt, -0.12))
	-- niedrige Mauer rundherum (nicht an der Glaswand, offen zu Nischen und Tribüne)
	local wc = tone(th.stone, -0.05)
	local wh = Map.lobby.wall.height
	local walls = {
		{ 69, 90, -60, -57 },
		{ -90, -69, -60, -57 },
		{ 87, 90, -60, -30 },
		{ -90, -87, -60, -9 },
		{ -90, -87, 7, 30 },
		{ 87, 116, -33, -30 },
		{ 113, 116, -33, 33 },
		{ 87, 116, 30, 33 },
		{ -118, -87, -19, -16 },
		{ -118, -115, -19, 16 },
		{ -118, -87, 13, 16 },
	}
	for _, w in walls do
		rect(ctx, "PlazaWall", w[1], w[2], w[3], w[4], 0, wh, wc, o)
	end
	M.Util.strip(ctx, "PlazaWall", hw, hd - ch, hw - ch, hd, 1.5, 3, 0, wh, wc, 1, o)
	M.Util.strip(ctx, "PlazaWall", -hw + ch, hd, -hw, hd - ch, 1.5, 3, 0, wh, wc, 1, o)
end

local function lobbyTribune(ctx: any, set: any, th: any)
	local L = M.Map.getLayout()
	local T = L.tribune
	local cx, cz = T.center.x, T.center.z
	local H = T.halfAngle
	local nSeg = 16
	local dA = 2 * H / nSeg
	local o = { collide = true }
	local function at(r: number, a: number, y: number): Vector3
		return V3(cx + r * math.sin(a), y, cz - r * math.cos(a))
	end
	local function seg(name: string, r0: number, r1: number, a: number, width: number, y0: number, y1: number, color: Color3, opts: any?)
		if y1 - y0 < 0.01 then
			return
		end
		local c = at((r0 + r1) / 2, a, (y0 + y1) / 2)
		part(ctx, name, CF(c) * ANG(0, -a, 0), V3(width, y1 - y0, r1 - r0), color, opts)
	end
	local trimOpts = if set.id == "Kristall" or set.id == "Feuer" then { material = "Neon" } else nil
	for k, tier in T.tiers do
		local col = tone(th.stone, (k % 2) * 0.06 - 0.02)
		for s = 0, nSeg - 1 do
			local a = -H + (s + 0.5) * dA
			local w = 2 * tier.back * math.sin(dA / 2) + 0.4
			seg("TribuneTier", tier.front, tier.back, a, w, 0, tier.top, col, o)
			seg("TribuneTrim", tier.front, tier.front + 1.1, a, 2 * tier.front * math.sin(dA / 2) + 0.3, tier.top - 0.9, tier.top + 0.15, th.trim, trimOpts)
		end
		-- Treppen in den beiden Gängen (je Stufe 1 hoch, 1,5 tief)
		local stepDepth = M.Map.lobby.tribune.stepDepth
		local sw = M.Map.lobby.tribune.stairWidth
		for _, aisle in T.aisles do
			for j = 1, tier.rise do
				local r1 = tier.front - (tier.rise - j) * stepDepth
				seg("TribuneStep", r1 - stepDepth, r1, aisle, sw, tier.base, tier.base + j, tone(th.stone, 0.12), o)
			end
		end
		-- Seiten
		for _, sx in { -1, 1 } do
			local a = sx * (H + 2.8 / ((tier.front + tier.back) / 2))
			seg("TribuneSide", tier.front, tier.back + (if k == #T.tiers then 8 else 0), a, 5.6, 0, tier.top + 3, tone(th.stone, -0.12), o)
		end
	end
	-- Rückwand
	local bw = M.Map.lobby.tribune.backWall
	local top = T.top + bw[2]
	local r0 = T.back + bw[1]
	for s = 0, nSeg - 1 do
		local a = -H - 0.05 + (s + 0.5) * (2 * H + 0.1) / nSeg
		local w = 2 * (r0 + 6) * math.sin((2 * H + 0.1) / nSeg / 2) + 0.5
		seg("TribuneBackWall", r0, r0 + 6, a, w, 0, top, tone(th.stone, -0.06), o)
		seg("TribuneBackCap", r0 - 0.6, r0 + 6.6, a, w + 0.4, top, top + 1.6, if set.id == "Eis" then WHITE else tone(th.stone, 0.1))
	end
	return { at = at, H = H, top = top, r0 = r0 }
end

--[[
	Unsichtbare Grenze an der Eier-Tribüne (22.12.2026, Wunsch des Nutzers: "Grenze genau an der Tribüne"). Seiten wie in
	der Dino-Lobby (LobbyDetail/Tribune "TribuneBoundary"). Dort steht neben der Tribüne Fels, hier läge der Insel-Rand
	frei: darum links und rechts je eine Wand auf der Linie der hinteren Platzmauer bis über den Insel-Rand.
	CanQuery aus: der Drachen-Schlitten (DragonFlight, Strahlen) hebt sich nicht darüber, er hat Config/RideBounds.
]]
local function lobbyBoundary(ctx: any)
	local T = M.Map.getLayout().tribune
	local tr = M.Map.lobby.tribune
	local thick, height = tr.side[1], T.top + tr.boundary
	local r0 = T.tiers[1].front
	local r = (r0 + T.outer) / 2
	local made: { BasePart } = {}
	for _, dir in { -1, 1 } do
		local a = dir * T.halfAngle
		local pos = V3(T.center.x + r * math.sin(a), height / 2, T.center.z - r * math.cos(a))
		local cf = CF(pos) * ANG(0, -a, 0) * CF(dir * thick / 2, 0, 0)
		table.insert(made, part(ctx, "TribuneBoundary", cf, V3(thick, height, T.outer - r0), WHITE, SOLID))
		local x0, x1 = dir * 67, dir * 137
		table.insert(made, rect(ctx, "TribuneBoundary", math.min(x0, x1), math.max(x0, x1), -60, -57, -1, M.Map.lobby.boundary.height, WHITE, SOLID) :: BasePart)
	end
	for _, p in made do
		p.Transparency = 1
		p.CastShadow = false
		p.CanQuery = false
		p.CanTouch = false
	end
end

--- Echte Ei-Modelle (ServerStorage.MapModels.Eggs, je Stufe ein Zeitalter) auf Sockeln. Slots aus Config/DragonEggs
--- zeigen das Drachen-Ei der Welt (19.12.2026).
local function lobbyEggs(ctx: any, th: any, setId: string)
	local DragonEggs = require(game:GetService("ReplicatedStorage").Shared.Config.DragonEggs) :: any
	local L = M.Map.getLayout()
	local T = L.tribune
	local source = ServerStorage:FindFirstChild("MapModels")
	local eggs = source and source:FindFirstChild("Eggs")
	local ages = { "Trias", "Jura", "Kreide", "Eiszeit" }
	local made = 0
	for k, slots in T.slots do
		local tier = T.tiers[k]
		for i, slot in slots do
			local x, z = slot.x, slot.z
			local d = slot.disc
			disc(ctx, "EggPedestal", x, z, d * 0.78, tier.top, tier.top + 1.2, th.stone, SOLID)
			disc(ctx, "EggPedestalRim", x, z, d * 0.84, tier.top + 1.2, tier.top + 1.5, th.trim)
			local template = DragonEggs.template(setId, `{ages[k]}_{i}`) or (eggs and eggs:FindFirstChild(`{ages[k]}_{i}`))
			local bottomY = tier.top + 1.5
			local face = CFrame.Angles(0, rad(slot.face or 0), 0)
			if template and template:IsA("Model") then
				local m = template:Clone()
				-- mitkopierte Tags der Vorlage entfernen (Deko-Kopie, kein Spiel-Objekt)
				for _, inst in { m :: Instance, table.unpack(m:GetDescendants()) } do
					for _, tag in inst:GetTags() do
						inst:RemoveTag(tag)
					end
				end
				for _, dsc in m:GetDescendants() do
					if dsc:IsA("PackageLink") then
						dsc:Destroy()
					elseif dsc:IsA("BasePart") then
						dsc.Anchored = true
						dsc.CanCollide = false
						dsc.CanTouch = false
						dsc.CanQuery = false
						dsc.CastShadow = false
					end
				end
				local size0 = m:GetExtentsSize()
				m:ScaleTo(math.max(0.2, (d * 0.6) / math.max(size0.X, size0.Z)))
				local target = ctx.origin * CF(x, bottomY, z) * face
				m:PivotTo(target)
				local bcf, bsize = m:GetBoundingBox()
				local want = target.Position
				local delta = V3(want.X - bcf.Position.X, want.Y - (bcf.Position.Y - bsize.Y / 2), want.Z - bcf.Position.Z)
				m:PivotTo(m:GetPivot() + delta)
				m.Name = `Egg_{ages[k]}_{i}`
				m.Parent = ctx.parent
				ctx.counter.n += #m:GetDescendants()
				made += 1
			else
				egg(ctx, CF(x, bottomY, z) * face, d * 0.55, RAINBOW[(i + k) % #RAINBOW + 1], WHITE)
			end
		end
	end
	return made
end

---------------------------------------------------------------------------
-- Stationen: Originale der Haupt-Lobby in den Farben der Drachenwelt
---------------------------------------------------------------------------

--[[
	Aussehen der Stationen je Set (19.12.2026, Wunsch des Nutzers: Originale statt Nachbauten, "in anderen Farben").
	Gebaut wird mit dem Originalcode (MapService/Regions: LobbyDetail/Portals, LobbyDetail/Stations, Fuser), siehe
	SkyWorldBuilder.buildStations. Hier stehen nur Farben.
	  theme    überschreibt Map.getTheme(Zeitalter): Stein, Holz, Portal-Farben, Materialien
	  ribs     Stein der Portal-Rippen und Ringe; band = Metall der Bänder und Nieten; deep = Schlund der Portal-Kugel;
	           arm = Strudel-Arme
	  frame    Metall an Tafeln und Kampf-Pult (statt lobby colors.metalDark); board = Leuchtrand der Bestenlisten
	  fuser    Fusions-Maschine: dark = Gehäuse, light = helle Kacheln, paint/paint2 = Lack links/rechts,
	           fluid/fluid2 = Flüssigkeit und DNA-Strang links/rechts, trim = Einfassung und Lämpchen, energy = Kern,
	           base = Bodenplatte, panel = Einlage und Lamellen, stripe = Warnstreifen und Poller
]]
local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local STATION_LOOK: { [string]: any } = {
	Tempel = {
		theme = {
			stone = hex("#D2AA6C"), portal = hex("#1FC9C4"), portalGlow = hex("#FFC531"), accent = hex("#FFC531"),
			wood = hex("#8E5A32"), foliage = hex("#3FAE4A"), matStone = "Sandstone", matRock = "Sandstone", matWood = "Wood",
		},
		ribs = hex("#E4C78E"), band = hex("#FFC23A"), deep = hex("#07565C"), arm = hex("#D2FFF4"),
		frame = hex("#6A4A2C"), board = hex("#1FC9C4"),
		fuser = {
			dark = hex("#4A3526"), light = hex("#F3DFB4"), paint = hex("#15908F"), paint2 = hex("#C4761C"),
			fluid = hex("#27E0D8"), fluid2 = hex("#FF9412"), trim = hex("#FFB62A"), energy = hex("#FFE0A0"),
			base = hex("#A67C48"), panel = hex("#7A5834"), stripe = hex("#FFC531"),
		},
	},
	Kristall = {
		theme = {
			stone = hex("#6E5AAE"), portal = hex("#9A55FF"), portalGlow = hex("#5FF0E0"), accent = hex("#5FF0E0"),
			wood = hex("#6B4A8E"), foliage = hex("#5FF0E0"), matStone = "Slate", matRock = "Marble", matWood = "Wood",
		},
		ribs = hex("#A793EA"), band = hex("#D3DAFF"), deep = hex("#2A0F6E"), arm = hex("#D6FBFF"),
		frame = hex("#3A2F72"), board = hex("#5FF0E0"),
		fuser = {
			dark = hex("#2A2058"), light = hex("#E6DCFF"), paint = hex("#6A45D6"), paint2 = hex("#1792A8"),
			fluid = hex("#8E50FF"), fluid2 = hex("#3FF0E6"), trim = hex("#8FE6F2"), energy = hex("#D9C4FF"),
			base = hex("#4A3A92"), panel = hex("#3A2C7C"), stripe = hex("#5FF0E0"),
		},
	},
	Feuer = {
		theme = {
			stone = hex("#5A4C49"), portal = hex("#FF6A14"), portalGlow = hex("#FFB02E"), accent = hex("#FFB627"),
			wood = hex("#6A3A22"), foliage = hex("#FF6A1A"), matStone = "Basalt", matRock = "Basalt", matWood = "Wood",
		},
		ribs = hex("#463B3B"), band = hex("#D8772A"), deep = hex("#8A1604"), arm = hex("#FFE08A"),
		frame = hex("#2C2425"), board = hex("#FF7A2A"),
		fuser = {
			dark = hex("#251D1F"), light = hex("#8C7B75"), paint = hex("#A62A16"), paint2 = hex("#5A3A30"),
			fluid = hex("#FF5A12"), fluid2 = hex("#FF9A10"), trim = hex("#FF8A20"), energy = hex("#FFAE48"),
			base = hex("#4A3B39"), panel = hex("#382B2B"), stripe = hex("#FF9A2A"),
		},
	},
	Eis = {
		theme = {
			stone = hex("#A9BCCD"), portal = hex("#3FAEEE"), portalGlow = hex("#8FE4FF"), accent = hex("#8FE9FF"),
			wood = hex("#6E7F92"), foliage = hex("#8FD8F8"), matStone = "Marble", matRock = "Marble", matWood = "Wood",
		},
		ribs = hex("#DCE8F2"), band = hex("#A9B8C6"), deep = hex("#0F4A88"), arm = hex("#F2FCFF"),
		frame = hex("#5C728A"), board = hex("#4FC3F5"),
		fuser = {
			dark = hex("#38506E"), light = hex("#F4FAFF"), paint = hex("#5FB2E4"), paint2 = hex("#A8B9C8"),
			fluid = hex("#3FC4FF"), fluid2 = hex("#C2F1FF"), trim = hex("#D5E0E9"), energy = hex("#E2FAFF"),
			base = hex("#6F8CA8"), panel = hex("#4E6C8C"), stripe = hex("#8FE4FF"),
		},
	},
}

--- Bänke vor der Glaswand (Blick nach Süden zur Arena). Die Stationen selbst baut SkyWorldBuilder.buildStations.
local function benches(ctx: any, th: any)
	local bn = M.Map.lobby.benches
	for _, z in bn.rows do
		for _, sx in { -1, 1 } do
			for j = 0, bn.perSide - 1 do
				local x0 = bn.aisleHalf + j * (bn.length + bn.gap)
				local xa, xb = sx * x0, sx * (x0 + bn.length)
				local xMin, xMax = math.min(xa, xb), math.max(xa, xb)
				rect(ctx, "BenchSeat", xMin, xMax, z - bn.depth / 2, z + bn.depth / 2, bn.height - 0.8, bn.height, th.wood, SOLID)
				rect(ctx, "BenchFoot", xMin + 1.5, xMax - 1.5, z - 0.6, z + 0.6, 0, bn.height - 0.8, tone(th.stone, -0.1))
				rect(ctx, "BenchBack", xMin, xMax, z - bn.depth / 2 - 0.5, z - bn.depth / 2, bn.height, bn.height + 2, tone(th.wood, -0.12))
			end
		end
	end
end

local function glassWall(ctx: any, th: any)
	local G = M.Map.getLayout().glass
	local gl = M.Map.glass
	local z = G.z
	local t = gl.thickness / 2
	rect(ctx, "GlassPane", G.xMin, G.xMax, z - t, z + t, 0, G.top, th.glass, { collide = true, transparency = gl.transparency })
	local n = math.floor((G.xMax - G.xMin) / gl.postSpacing + 0.5)
	for k = 0, n do
		local x = G.xMin + k * (G.xMax - G.xMin) / n
		rect(ctx, "GlassPost", x - gl.post / 2, x + gl.post / 2, z - t - 0.4, z + t + 0.4, 0, G.top, tone(th.stone, -0.05), SOLID)
	end
	rect(ctx, "GlassRail", G.xMin - 1, G.xMax + 1, z - t - 0.5, z + t + 0.5, G.top - gl.rail, G.top + 0.5, th.trim)
	rect(ctx, "GlassSill", G.xMin - 1, G.xMax + 1, z - t - 0.5, z + t + 0.5, 0, 1.5, tone(th.stone, -0.1), SOLID)
	for _, sx in { -1, 1 } do
		local x = sx * (G.xMax + 3)
		disc(ctx, "GlassLampMast", x, z - 1, 1.6, 0, gl.lampHeight, th.metal)
		local head = rect(ctx, "GlassLamp", x - 2, x + 2, z - 3, z + 1, gl.lampHeight, gl.lampHeight + gl.lampHead, th.lamp, { material = "Neon" })
		if head then
			light(head, th.lamp, 24, 1.2)
		end
	end
end

--- Themen-Deko auf der Lobby-Insel.
local function lobbyDeco(ctx: any, set: any, th: any, rng: any, tri_: any)
	local id = set.id
	local spots = { { -100, -45 }, { -114, -100 }, { 108, -55 }, { 120, -105 }, { -88, 36 }, { 86, 35 } }
	local backTop = tri_.top
	local at = tri_.at
	if id == "Tempel" then
		for i, s in spots do
			palm(ctx, s[1], -0.5, s[2], if i > 4 then 16 else 22, th, rng)
		end
		-- Säulen vor der Rückwand, goldenes Zeichen in der Mitte, Giebel
		for k = -4, 4 do
			if k ~= 0 then
				local p = at(tri_.r0 - 2.5, k * tri_.H / 4.3, 0)
				column(ctx, p.X, M.Map.getLayout().tribune.top, p.Z, backTop - M.Map.getLayout().tribune.top, 3.6, tone(th.stone, 0.12), SOLID)
			end
		end
		local c = at(tri_.r0 - 0.6, 0, 0)
		part(ctx, "TempleEmblem", CF(c.X, backTop - 10, c.Z) * ANG(0, math.pi / 2, 0), V3(1, 16, 16), th.gold, { shape = "Cylinder" })
		part(ctx, "TempleEmblemCore", CF(c.X, backTop - 10, c.Z - 0.4) * ANG(0, math.pi / 2, 0), V3(1, 8, 8), th.portal, { shape = "Cylinder", material = "Neon" })
		M.Blocks.gable(ctx, "TemplePediment", V3(c.X, backTop + 1.6, c.Z + 3), 10, 9, 44, 0, tone(th.stone, 0.08), { collide = false })
		-- Ruinen
		column(ctx, -128, -0.5, -60, 16, 3.4, tone(th.stone, 0.1))
		column(ctx, -133, -0.5, -75, 9, 3.4, tone(th.stone, 0.1))
		part(ctx, "RuinDrum", CF(-124, 1.2, -82) * ANG(0, rad(30), rad(90)), V3(6, 3.4, 3.4), tone(th.stone, 0.05), { shape = "Cylinder" })
		column(ctx, 130, -0.5, -70, 14, 3.4, tone(th.stone, 0.1))
		-- Wasserfälle über den Inselrand (Bach auf dem Gras, Wasserwand, Gischt)
		for _, w in { { -112, -30, -128.5, -30 }, { 114, -45, 129.8, -45 } } do
			local out = V3(w[3] - w[1], 0, 0).Unit
			M.Util.strip(ctx, "Stream", w[1], w[2], w[3], w[4], 0, 6, -0.6, -0.1, th.water, nil, { transparency = 0.15 })
			sheet(ctx, "Waterfall", V3(w[3], -0.1, w[4]), out, 6, 140, 1.4, th.water, { transparency = 0.25 })
			sheet(ctx, "WaterfallFoam", V3(w[3], 0.3, w[4]), out, 7, 2.2, 1.8, WHITE)
		end
	elseif id == "Kristall" then
		for i, s in spots do
			if i <= 4 then
				cluster(ctx, s[1], -0.5, s[2], 13, th.crystal, th.crystal2, rng, { transparency = 0.08 })
			end
		end
		for _, s in { spots[5], spots[6] } do
			dragonStatue(ctx, CF(s[1], -0.5, s[2]) * ANG(0, if s[1] < 0 then rad(-30) else rad(30), 0), 0.62, th.statue, th.crystal, tone(th.stone, -0.1))
		end
		for k = -3, 3 do
			local p = at(tri_.r0 + 3, k * tri_.H / 3.2, 0)
			cluster(ctx, p.X, backTop + 1.6, p.Z, if k == 0 then 16 else 10, th.crystal, th.crystal2, rng, { material = "Neon", transparency = 0.15 }, 3)
		end
		for _, s in { { -70, -45 }, { 70, -45 }, { -66, 44 }, { 66, 44 } } do
			lamp(ctx, s[1], 0, s[2], 11, th)
		end
	elseif id == "Feuer" then
		for i, s in spots do
			if i <= 4 then
				for k = 1, 3 do
					local h = range(rng, 14, 30)
					local cf = CF(s[1] + range(rng, -6, 6), -0.5, s[2] + range(rng, -6, 6)) * ANG(rad(range(rng, -10, 10)), range(rng, 0, TAU), rad(range(rng, -10, 10)))
					crystal(ctx, cf, range(rng, 4, 7), h, th.crystal, nil, true)
				end
			end
		end
		for _, s in { spots[5], spots[6] } do
			dragonStatue(ctx, CF(s[1], -0.5, s[2]) * ANG(0, if s[1] < 0 then rad(-30) else rad(30), 0), 0.62, th.statue, th.flameCore, tone(th.stone, -0.1))
		end
		-- Lava-Risse im Pflaster
		local cracks = {
			{ { -70, -20 }, { -58, -10 }, { -62, 6 }, { -48, 18 } },
			{ { 40, -40 }, { 52, -30 }, { 48, -14 }, { 62, -2 } },
			{ { -30, 30 }, { -18, 38 }, { -22, 48 } },
		}
		for _, cpts in cracks do
			for i = 1, #cpts - 1 do
				M.Util.strip(ctx, "LavaCrack", cpts[i][1], cpts[i][2], cpts[i + 1][1], cpts[i + 1][2], 0, 1.3, -0.2, 0.1, th.lava, 1, { material = "Neon" })
			end
		end
		-- Felszacken auf der Rückwand mit Lava-Adern
		for k = -5, 5 do
			local p = at(tri_.r0 + 3, k * tri_.H / 5.2, 0)
			local h = range(rng, 10, 22)
			crystal(ctx, CF(p.X, backTop, p.Z) * ANG(0, range(rng, 0, TAU), 0), range(rng, 5, 8), h, th.crystal, nil, k % 2 == 0)
		end
		-- Lavafälle
		for _, w in { { -112, -30, -128.5, -30 }, { 114, -45, 129.8, -45 } } do
			local out = V3(w[3] - w[1], 0, 0).Unit
			M.Util.strip(ctx, "LavaStream", w[1], w[2], w[3], w[4], 0, 6, -0.6, -0.1, th.lava, nil, { material = "Neon" })
			local f = sheet(ctx, "Lavafall", V3(w[3], -0.1, w[4]), out, 6, 130, 1.4, th.lava, { material = "Neon" })
			light(f, th.lava, 30, 1.2)
		end
		for _, s in { { -66, 44 }, { 66, 44 }, { -76, -50 }, { 76, -50 } } do
			brazier(ctx, s[1], 0, s[2], 2, th)
		end
	elseif id == "Eis" then
		for i, s in spots do
			pine(ctx, s[1], -0.5, s[2], if i > 4 then 15 else 24, th, true)
		end
		pine(ctx, -122, -0.5, -62, 18, th, true)
		pine(ctx, 128, -0.5, -85, 20, th, true)
		for _, s in { { -70, -45 }, { 70, -45 }, { -66, 44 }, { 66, 44 } } do
			lamp(ctx, s[1], 0, s[2], 11, th)
		end
		-- Eis-Bogen in der Rückwand, Eiszapfen
		local c = at(tri_.r0 - 1, 0, 0)
		for _, sx in { -1, 1 } do
			crystal(ctx, CF(c.X + sx * 9, M.Map.getLayout().tribune.top, c.Z - 1), 3.5, backTop - M.Map.getLayout().tribune.top + 4, th.ice, { material = "Ice", transparency = 0.1 }, true)
		end
		rect(ctx, "IceArch", c.X - 11, c.X + 11, c.Z - 2.5, c.Z + 0.5, backTop + 1, backTop + 4, th.ice, { material = "Ice", transparency = 0.1 })
		part(ctx, "IceGate", CF(c.X, backTop - 8, c.Z - 0.4), V3(14, 18, 0.6), th.portal, { material = "Neon", transparency = 0.45 })
		-- gefrorene Wasserfälle
		for _, w in { { -112, -30, -128.5, -30 }, { 114, -45, 129.8, -45 } } do
			local out = V3(w[3] - w[1], 0, 0).Unit
			M.Util.strip(ctx, "IceStream", w[1], w[2], w[3], w[4], 0, 6, -0.6, -0.1, th.ice, nil, { material = "Ice" })
			sheet(ctx, "FrozenFall", V3(w[3], -0.1, w[4]), out, 7, 80, 2.4, th.ice, { material = "Ice", transparency = 0.15 })
			for k = 1, 4 do
				spike(ctx, "Icicle", w[3] + out.X * 1.4, -80 + range(rng, -2, 2), w[4] + (k - 2.5) * 1.6, 1.6, range(rng, 6, 14), range(rng, 0, TAU), th.ice, { material = "Ice" })
			end
		end
		-- Schneehaufen
		for _, s in { { -100, -70 }, { 105, -80 }, { -95, 20 }, { 98, 10 } } do
			part(ctx, "SnowMound", CF(s[1], 0.2, s[2]) * ANG(0, range(rng, 0, TAU), 0), V3(range(rng, 8, 13), 3, range(rng, 6, 10)), WHITE)
		end
	end
end

---------------------------------------------------------------------------
-- Arena
---------------------------------------------------------------------------

local function arenaKit(set: any, th: any): any
	local Map, ArenaLook = M.Map, M.ArenaLook
	local look = table.clone(ArenaLook)
	look.ages = table.clone(ArenaLook.ages)
	look.ages[set.id] = { banner = th.banner, trim = th.trim, joint = th.joint, line = WHITE, blobMix = 0, blobReflect = 0, crater = "dust" }
	look.crowd = table.clone(ArenaLook.crowd)
	look.crowd.max = M.Sky.crowdMax
	local rc = { config = Map, theme = th, age = { id = set.id }, layout = Map.getLayout() }
	return M.Util.kit(rc, look)
end

--- Kanten-Reihe um die Arena (Glas-Kante in drei Stücke geteilt), mit Breite des Rings je Kante.
local function ringEdges(K: any): { any }
	local Sky = M.Sky
	local A, G = K.A, K.G
	local byName = {}
	for _, e in A.edges do
		byName[e.name] = e
	end
	local zN = A.polygon[1].z
	byName.Glass = { name = "Glass", a = { x = G.xMin, z = zN }, b = { x = G.xMax, z = zN }, length = G.xMax - G.xMin, dx = 1, dz = 0 }
	local list = {}
	for _, name in { "GlassSideWest", "Glass", "GlassSideEast", "NorthEast", "East", "SouthEast", "South", "SouthWest", "West", "NorthWest" } do
		local e = byName[name]
		if e then
			table.insert(list, { e = e, w = Sky.ring.width[name] or Sky.ring.width.default })
		end
	end
	-- Gehrungs-Verlängerung je Ende: tan(Knick/2)
	for i, r in list do
		local prev = list[(i - 2) % #list + 1].e
		local nxt = list[i % #list + 1].e
		local function half(a: any, b: any): number
			local dot = math.clamp(a.dx * b.dx + a.dz * b.dz, -1, 1)
			return math.tan(math.acos(dot) / 2)
		end
		r.tStart = half(prev, r.e)
		r.tEnd = half(r.e, nxt)
	end
	return list
end

local function ringStrip(ctx: any, name: string, r: any, o0: number, o1: number, y0: number, y1: number, color: Color3, opts: any?)
	if o1 - o0 < 0.3 or y1 - y0 < 0.05 then
		return
	end
	local e = r.e
	local s0, s1 = o1 * r.tStart, o1 * r.tEnd
	M.Util.strip(ctx, name, e.a.x - e.dx * s0, e.a.z - e.dz * s0, e.b.x + e.dx * s1, e.b.z + e.dz * s1, (o0 + o1) / 2, o1 - o0, y0, y1, color, nil, opts)
end

local function arenaRing(ctx: any, set: any, th: any, K: any, rng: any)
	local Sky = M.Sky
	local rg = Sky.ring
	local g = K.ground
	local bottom = K.y - K.a.floorThickness
	local list = ringEdges(K)
	for _, r in list do
		local w = r.w
		ringStrip(ctx, "RingDeck", r, 0.5, w, g - rg.lip, g, th.lip, { collide = true, material = th.lipMat })
		ringStrip(ctx, "RingDirt", r, 0.5, w - 0.3, g - rg.lip - rg.dirt, g - rg.lip + 0.02, th.dirt, SOLID)
		ringStrip(ctx, "RingBody", r, 0.5, w - 0.6, bottom, g - rg.lip - rg.dirt + 0.02, tone(th.rock, 0.04), SOLID)
		local y = bottom
		for i = 1, rg.layers do
			local h = rg.layerHeight * range(rng, 0.9, 1.1)
			ringStrip(ctx, "RingRock", r, w * 0.09 * i, w * (1 - 0.13 * i), y - h, y + 0.02, tone(th.rock, if i % 2 == 0 then 0.07 else -0.03), SOLID)
			y -= h
		end
		-- Fels-Zapfen unter dem Grat (nicht unter den Jetdüsen in der Kantenmitte)
		if w > 20 then
			local e = r.e
			local ridge = w * (0.09 * rg.layers + 1 - 0.13 * rg.layers) / 2
			local n = math.max(1, math.floor(e.length / 55))
			for k = 1, n do
				local t = (k - 0.5) / n
				if math.abs(t - 0.5) < 0.2 and table.find(Sky.jets.edges, e.name) then
					continue
				end
				local s = t * e.length + range(rng, -6, 6)
				local px = e.a.x + e.dx * s + e.dz * ridge
				local pz = e.a.z + e.dz * s - e.dx * ridge
				spike(ctx, "RingSpike", px, y + 1, pz, range(rng, 7, 12), range(rng, 16, 34), range(rng, 0, TAU), tone(th.rock, -0.08), SOLID)
			end
		end
		if r.e.name == "Glass" then
			ringStrip(ctx, "RingParapet", r, 0, 8, g, g + rg.parapet, tone(th.concrete, -0.04), SOLID)
			ringStrip(ctx, "RingParapetCap", r, -0.4, 8.4, g + rg.parapet, g + rg.parapet + 1.2, if set.id == "Eis" then WHITE else th.trim)
		end
	end
	-- Rand-Deko am Deck-Aussenrand
	local pts = {}
	for _, r in list do
		if r.w > 20 then
			local e = r.e
			local n = math.max(1, math.floor(e.length / 45 + 0.5))
			for k = 1, n do
				local s = (k - 0.5) / n * e.length + range(rng, -6, 6)
				local out = V3(e.dz, 0, -e.dx)
				table.insert(pts, { pos = V3(e.a.x + e.dx * s, 0, e.a.z + e.dz * s) + out * r.w, out = out })
			end
		end
	end
	rimDeco(ctx, set.id, pts, g, th, rng, 1.2)
	return list
end

local function arenaJets(ctx: any, th: any, list: { any })
	local J = M.Sky.jets
	local byName = {}
	for _, r in list do
		byName[r.e.name] = r
	end
	local metal = th.metal
	for _, name in J.edges do
		local r = byName[name]
		if r == nil then
			continue
		end
		local e = r.e
		local out = V3(e.dz, 0, -e.dx)
		local p = V3(e.a.x + e.dx * e.length / 2, 0, e.a.z + e.dz * e.length / 2) + out * (r.w * J.share)
		local d = J.diameter
		disc(ctx, "JetFlange", p.X, p.Z, d + 5, J.top - 2, J.top + 1, tone(metal, 0.15), SOLID)
		disc(ctx, "JetHousing", p.X, p.Z, d, J.bottom, J.top, metal, SOLID)
		for _, by in J.bands do
			disc(ctx, "JetBand", p.X, p.Z, d + 1, by - 1, by + 1, th.flame, { material = "Neon" })
		end
		disc(ctx, "JetNozzle", p.X, p.Z, J.nozzleDiameter, J.bottom - J.nozzle, J.bottom, tone(metal, -0.35), SOLID)
		local fy = J.bottom - J.nozzle
		local flame = disc(ctx, "JetFlame", p.X, p.Z, J.flameDiameter, fy - J.flame, fy, th.flame, { material = "Neon", transparency = 0.3 })
		disc(ctx, "JetFlameCore", p.X, p.Z, J.flameDiameter * 0.55, fy - J.flame * 0.6, fy, th.flameCore, { material = "Neon", transparency = 0.1 })
		if flame then
			light(flame, th.flame, J.light.range, J.light.brightness)
			local att = Instance.new("Attachment")
			att.Name = "JetExhaust"
			att.Position = V3(J.flame / 2, 0, 0)
			att.Parent = flame
			local pe = Instance.new("ParticleEmitter")
			pe.Name = "JetParticles"
			pe.EmissionDirection = Enum.NormalId.Left
			pe.Color = ColorSequence.new(th.flameCore, th.flame)
			pe.LightEmission = 1
			pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, J.particles.size), NumberSequenceKeypoint.new(1, 0) })
			pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
			pe.Lifetime = NumberRange.new(J.particles.lifetime[1], J.particles.lifetime[2])
			pe.Speed = NumberRange.new(J.particles.speed[1], J.particles.speed[2])
			pe.SpreadAngle = Vector2.new(8, 8)
			pe.Rate = J.particles.rate
			pe.Parent = att
		end
	end
end

local function arenaDeco(ctx: any, set: any, th: any, K: any, rng: any)
	local Walls = M.Walls
	local Util = M.Util
	local A = K.A
	local top, wt = K.top, K.wt
	local w = K.look.walls
	local id = set.id
	if id == "Kristall" then
		-- Kristall-Spitzen auf jeder zweiten Pfeiler-Stelle
		for _, e in A.edges do
			local n, seg = Walls.panels(K, e)
			for k = 0, n, 2 do
				local cf = Util.edgeCf(e, k * seg, top, wt / 2)
				crystal(ctx, cf * ANG(0, rad(45), 0), 2.6, 6, if k % 4 == 0 then th.crystal else th.crystal2, { material = "Neon", transparency = 0.1 })
			end
		end
	elseif id == "Eis" then
		for _, e in A.edges do
			Util.strip(ctx, "WallSnow", e.a.x, e.a.z, e.b.x, e.b.z, wt / 2, wt + 2 * w.capOverhang + 0.4, top, top + 1, WHITE, wt * 1.2)
			local n = math.max(1, math.floor(e.length / 22))
			for k = 1, n do
				local s = (k - 0.5) / n * e.length
				for _, off in { -w.capOverhang - 0.4, wt + w.capOverhang + 0.4 } do
					local cf = Util.edgeCf(e, s + range(rng, -4, 4), top - w.capHeight, off)
					spike(ctx, "Icicle", cf.X, cf.Y, cf.Z, range(rng, 1.4, 2.6), range(rng, 4, 11), range(rng, 0, TAU), th.ice, { material = "Ice", transparency = 0.1 })
				end
			end
		end
	elseif id == "Feuer" then
		for _, name in { "NorthEast", "SouthEast", "SouthWest", "NorthWest" } do
			local e = Util.edge(K, name)
			if e == nil then
				continue
			end
			for k = 1, 3 do
				local s = k / 4 * e.length
				local y = range(rng, -30, 20)
				for j = 0, 2 do
					local a = Util.edgeCf(e, s + (if j % 2 == 0 then 0 else 2.5), y + j * 7, wt + 0.15)
					part(ctx, "WallLava", a * ANG(0, 0, rad(if j % 2 == 0 then 14 else -14)), V3(1.2, 8, 0.5), th.lava, { material = "Neon" })
				end
			end
			local cf = Util.edgeCf(e, e.length * 0.12, K.ground, wt + 16)
			brazier(ctx, cf.X, cf.Y, cf.Z, 2.2, th)
		end
	elseif id == "Tempel" then
		for _, e in A.edges do
			local n = math.max(1, math.floor(e.length / 30))
			for k = 1, n do
				local s = (k - 0.5) / n * e.length + range(rng, -5, 5)
				local L = range(rng, 12, 40)
				for _, off in { -w.capOverhang - 0.2, wt + w.capOverhang + 0.2 } do
					local cf = Util.edgeCf(e, s, top - w.capHeight - L / 2, off)
					part(ctx, "WallVine", cf, V3(1.4, L, 0.5), if range(rng, 0, 1) > 0.5 then th.foliage else th.foliage2)
				end
			end
		end
	end
	-- Drachen-Statuen auf den Nord-Schrägen (Blick zur Lobby)
	for _, name in { "NorthEast", "NorthWest" } do
		local e = Util.edge(K, name)
		if e then
			-- an einer Plattenfuge (zwischen zwei Strebepfeilern), weg vom Flutlicht-Mast in der Kantenmitte
			local _, seg = Walls.panels(K, e)
			local s = if name == "NorthEast" then seg else e.length - seg
			local cf = Util.edgeCf(e, s, K.ground, wt + 12)
			local pos = cf.Position
			local look = CFrame.lookAt(pos, V3(pos.X * 0.6, pos.Y, -200))
			dragonStatue(ctx, look, if id == "Tempel" then 0.95 else 0.8, if id == "Tempel" then th.gold else th.statue, if id == "Feuer" then th.flameCore else th.crystal, tone(th.concrete, -0.1))
		end
	end
end

---------------------------------------------------------------------------
-- Satelliten
---------------------------------------------------------------------------

local function satellite(ctx: any, set: any, th: any, s: any, rng: any)
	local cfg = M.Sky.satellite
	local poly = {}
	local a0 = range(rng, 0, TAU)
	for i = 1, cfg.sides do
		local a = a0 + (i - 1) / cfg.sides * TAU + range(rng, -0.12, 0.12)
		local r = s.r * range(rng, 1 - cfg.jitter, 1 + cfg.jitter)
		poly[i] = V3(s.x + math.cos(a) * r, 0, s.z + math.sin(a) * r)
	end
	local spec = {
		lip = cfg.lip,
		dirt = cfg.dirt,
		layers = cfg.layers,
		layerHeight = s.r * cfg.layerShare,
		inset = s.r * cfg.insetShare,
		jitter = s.r * 0.04,
		stalactites = 2,
		stalLength = { s.r * 0.55, s.r * 0.95 },
		stalWidth = { s.r * 0.22, s.r * 0.36 },
	}
	local y = s.dy
	island(ctx, poly, y, th, spec, rng)
	rimDeco(ctx, set.id, rimPoints(poly, 1.6, rng), y, th, rng, 1)
	local x, z = s.x, s.z
	local toCenter = CFrame.lookAt(V3(x, y, z), V3(0, y, 120))
	local d = s.detail
	if d == "nest" then
		local colors = if set.id == "Eis" then { Color3.fromHex("#E0F4FF") } else RAINBOW
		nest(ctx, x, y, z, s.r * 0.32, th, rng, colors, if set.id == "Eis" then 1 else 3)
		if set.id == "Eis" then
			pine(ctx, x + s.r * 0.55, y, z - s.r * 0.3, 16, th, true)
			cluster(ctx, x - s.r * 0.5, y, z + s.r * 0.35, 6, th.ice, th.crystal2, rng, { material = "Ice", transparency = 0.1 }, 3)
		elseif set.id == "Tempel" then
			palm(ctx, x - s.r * 0.5, y, z - s.r * 0.35, 15, th, rng)
		elseif set.id == "Kristall" then
			cluster(ctx, x - s.r * 0.5, y, z + s.r * 0.3, 7, th.crystal, th.crystal2, rng, { material = "Neon", transparency = 0.1 }, 3)
		end
		for k = 1, 2 do
			part(ctx, "Rock", CF(x + range(rng, -1, 1) * s.r * 0.5, y + 1, z + range(rng, -1, 1) * s.r * 0.5) * ANG(range(rng, 0, 1), range(rng, 0, 3), range(rng, 0, 1)), V3(5, 4, 4), tone(th.rock, 0.12), SOLID)
		end
	elseif d == "statue" then
		dragonStatue(ctx, toCenter, 1.15, th.statue, if set.id == "Feuer" then th.flameCore else th.crystal, tone(th.stone, -0.1))
		if set.id == "Kristall" or set.id == "Eis" then
			cluster(ctx, x + s.r * 0.55, y, z + s.r * 0.2, 6, th.crystal, th.crystal2, rng, { material = if set.id == "Eis" then "Ice" else "Neon", transparency = 0.1 }, 3)
		end
	elseif d == "crystal" then
		cluster(ctx, x, y, z, s.r * 0.75, th.crystal, th.crystal2, rng, { material = if set.id == "Eis" then "Ice" else "SmoothPlastic", transparency = 0.08 }, 6)
	elseif d == "crystalTree" then
		roundTree(ctx, x, y, z, 26, th.trunk, th.foliage, th.foliage2, rng, { transparency = 0.05 })
		cluster(ctx, x - s.r * 0.5, y, z + s.r * 0.35, 6, th.crystal, th.crystal2, rng, { material = "Neon", transparency = 0.1 }, 3)
	elseif d == "shrine" then
		local h = s.r * 0.36
		rect(ctx, "ShrineStep", x - h - 3, x + h + 3, z - h - 3, z + h + 3, y, y + 1.2, tone(th.stone, -0.05), SOLID)
		rect(ctx, "ShrineFloor", x - h, x + h, z - h, z + h, y + 1.2, y + 2.4, th.stone, SOLID)
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			column(ctx, x + c[1] * (h - 2), y + 2.4, z + c[2] * (h - 2), 12, 2.6, tone(th.stone, 0.12))
		end
		rect(ctx, "ShrineRoof", x - h - 1, x + h + 1, z - h - 1, z + h + 1, y + 14.4, y + 16, tone(th.stone, 0.05))
		M.Blocks.gable(ctx, "ShrineGable", V3(x, y + 16, z), 2 * h + 2, 5, 2 * h + 2, 0, tone(th.stone, 0.1), { collide = false })
		disc(ctx, "ShrinePedestal", x, z, 4, y + 2.4, y + 5, th.gold)
		egg(ctx, CF(x, y + 5, z), 3.2, th.gold, WHITE)
		palm(ctx, x + s.r * 0.6, y, z + s.r * 0.25, 14, th, rng)
	elseif d == "treeFall" then
		roundTree(ctx, x, y, z, 28, th.trunk, th.foliage, th.foliage2, rng)
		local edgeP = poly[1]
		local out = V3(edgeP.X - x, 0, edgeP.Z - z).Unit
		local from = V3(x, 0, z) + out * 6
		local to = V3(edgeP.X, 0, edgeP.Z) + out * 1
		M.Util.strip(ctx, "Stream", from.X, from.Z, to.X, to.Z, 0, 5, y - 0.6, y + 0.15, th.water, nil, { transparency = 0.15 })
		sheet(ctx, "Waterfall", V3(to.X, y + 0.15, to.Z), out, 5, 90, 1.2, th.water, { transparency = 0.25 })
	elseif d == "lavaPool" then
		local rr = s.r * 0.42
		local n = 9
		for i = 1, n do
			local a = i / n * TAU
			part(ctx, "PoolRim", CF(x + math.cos(a) * rr, y + 1.6, z + math.sin(a) * rr) * ANG(0, -a, rad(range(rng, -8, 8))), V3(4, 4, TAU * rr / n * 1.3), tone(th.rock, 0.1), SOLID)
		end
		local lava = disc(ctx, "LavaPool", x, z, rr * 2 + 1, y - 0.5, y + 1.2, th.lava, { material = "Neon" })
		disc(ctx, "LavaPoolCore", x, z, rr * 1.1, y + 1.2, y + 1.4, th.flameCore, { material = "Neon" })
		if lava then
			light(lava, th.lava, 36, 1.5)
		end
	elseif d == "spire" then
		for k = 1, 5 do
			local h = if k == 1 then s.r * 1.4 else range(rng, s.r * 0.4, s.r * 0.8)
			local off = if k == 1 then V3(0, 0, 0) else V3(range(rng, -1, 1), 0, range(rng, -1, 1)) * s.r * 0.35
			local cf = CF(x + off.X, y - 0.5, z + off.Z) * ANG(rad(range(rng, -8, 8)), range(rng, 0, TAU), rad(range(rng, -8, 8)))
			crystal(ctx, cf, if k == 1 then s.r * 0.34 else range(rng, 4, 7), h, th.crystal, nil, true)
			if k == 1 then
				part(ctx, "SpireVein", cf * CF(0, h * 0.45, -s.r * 0.17 - 0.1) * ANG(0, 0, rad(10)), V3(1.2, h * 0.6, 0.4), th.lava, { material = "Neon" })
			end
		end
	elseif d == "pineLamp" then
		pine(ctx, x - 6, y, z - 4, 22, th, true)
		pine(ctx, x + 8, y, z + 6, 15, th, true)
		lamp(ctx, x + 2, y, z - 10, 10, th)
		part(ctx, "SnowMound", CF(x + 3, y + 0.4, z + 2), V3(9, 3, 7), WHITE)
	end
end

---------------------------------------------------------------------------
-- Bau eines Sets
---------------------------------------------------------------------------

local function findSet(id: string): any
	for _, s in M.Sky.sets do
		if s.id == id then
			return s
		end
	end
	return nil
end

local function ageOrigin(ageId: string): Vector3
	for _, a in M.Map.ages do
		if a.id == ageId then
			return V3(a.origin[1], a.origin[2], a.origin[3])
		end
	end
	return Vector3.zero
end

---------------------------------------------------------------------------
-- Original-Stationen (Farben: STATION_LOOK)
---------------------------------------------------------------------------

--- a, sodass a:Lerp(other, t) genau `want` ergibt (der Originalcode mischt die Metallfarbe mit einem festen Ton).
local function unmix(want: Color3, other: Color3, t: number): Color3
	local k = 1 - t
	return Color3.new((want.R - other.R * t) / k, (want.G - other.G * t) / k, (want.B - other.B * t) / k)
end

local function emitterColors(root: Instance, name: string, a: Color3, b: Color3)
	for _, d in root:GetDescendants() do
		if d:IsA("ParticleEmitter") and d.Name == name then
			d.Color = ColorSequence.new(a, b)
		end
	end
end

--- Neon dunkler und Lichter schwächer, gleiche Werte wie MapService dimGlow (sonst leuchten die Stationen zu grell).
local function dimGlow(root: Instance)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Material == Enum.Material.Neon then
			local h, s, v = d.Color:ToHSV()
			d.Color = Color3.fromHSV(h, s, v * 0.75)
		elseif d:IsA("Light") then
			d.Brightness *= 0.7
			for _, key in { "OnBrightness", "BaseBrightness" } do
				local value = d:GetAttribute(key)
				if type(value) == "number" then
					d:SetAttribute(key, value * 0.7)
				end
			end
		end
	end
end

--[[
	Die Fusions-Maschine (MapService/Regions/Fuser) hat feste Farben: nach dem Bau jede Originalfarbe (auch die im
	Original gemischten und die Verläufe der aufgedruckten Flächen) durch die Farbe des Sets ersetzen. Farben, die
	nicht in der Liste stehen (Weiss, Knöpfe, Zeiger), bleiben.
]]
local function repaintFuser(root: Instance, f: any)
	local CYAN, PINK, GOLD, BLUE, PURPLE = hex("27E8F6"), hex("FF599F"), hex("FFB92D"), hex("2871D2"), hex("9338B7")
	local MD, BLACKISH, BLACK = hex("172549"), Color3.fromRGB(32, 32, 38), Color3.new()
	local pairs_: { { Color3 } } = {
		{ CYAN, f.fluid }, { PINK, f.fluid2 }, { GOLD, f.trim }, { BLUE, f.paint }, { PURPLE, f.paint2 },
		{ hex("96FFDE"), f.energy }, { MD, f.dark }, { hex("E2F2FF"), f.light }, { Color3.fromRGB(255, 197, 49), f.stripe },
		{ MD:Lerp(BLUE, 0.21), f.panel }, { MD:Lerp(BLUE, 0.35), f.base },
		{ BLUE:Lerp(CYAN, 0.48), f.paint:Lerp(f.fluid, 0.48) }, { PURPLE:Lerp(PINK, 0.48), f.paint2:Lerp(f.fluid2, 0.48) },
		{ CYAN:Lerp(BLACKISH, 0.4), f.fluid:Lerp(BLACKISH, 0.4) }, { M.Look.fuser.colors.ring, f.light },
		-- aufgedruckte Flächen: Lamellen, Anzeige, Streben
		{ hex("254380"), f.panel }, { hex("111D4F"), f.dark }, { hex("6DA7FF"), f.fluid:Lerp(f.light, 0.3) },
		{ hex("172F60"), f.dark }, { hex("080D29"), f.dark:Lerp(BLACK, 0.6) }, { hex("7CA6E2"), f.light:Lerp(f.paint, 0.35) },
	}
	local function swap(c: Color3): Color3
		for _, p in pairs_ do
			local a = p[1]
			if math.abs(a.R - c.R) + math.abs(a.G - c.G) + math.abs(a.B - c.B) < 0.015 then
				return p[2]
			end
		end
		return c
	end
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d.Color = swap(d.Color)
		elseif d:IsA("Light") then
			d.Color = swap(d.Color)
		elseif d:IsA("Frame") then
			d.BackgroundColor3 = swap(d.BackgroundColor3)
		elseif d:IsA("UIGradient") and #d.Color.Keypoints == 5 then
			-- gleicher Aufbau wie Fuser.printFace
			local keys = d.Color.Keypoints
			local color, shade = swap(keys[2].Value), swap(keys[5].Value)
			d.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, color:Lerp(WHITE, 0.54)),
				ColorSequenceKeypoint.new(keys[2].Time, color),
				ColorSequenceKeypoint.new(keys[3].Time, color:Lerp(shade, 0.12)),
				ColorSequenceKeypoint.new(keys[4].Time, color:Lerp(shade, 0.38)),
				ColorSequenceKeypoint.new(1, shade),
			})
		end
	end
	emitterColors(root, "fuserEnergy", f.energy, f.fluid)
	emitterColors(root, "fuserSparks", f.energy, f.fluid2)
	emitterColors(root, "fuserBubbles", WHITE, f.light)
end

--- Portal-Teile, deren Farbe im Original fest ist (Schlund, Arme, Partikel), auf die Farben des Sets.
local function repaintPortal(root: Instance, look: any)
	local portal, glow = look.theme.portal, look.theme.portalGlow
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Name == "SwirlInner" or d.Name == "PlaneInner" then
				d.Color = portal:Lerp(look.deep, 0.55)
			elseif d.Name == "SwirlArm" then
				d.Color = portal:Lerp(look.arm, 0.7)
			elseif d.Name == "BaseGlow" then
				-- Glas spiegelt den Himmel (Feuer: rosa statt Glut): matt und etwas dunkler
				d.Material = Enum.Material.SmoothPlastic
				d.Transparency = 0
			end
		end
	end
	emitterColors(root, "portalCore", WHITE, glow)
	emitterColors(root, "portalSuck", look.arm, portal)
	emitterColors(root, "parkDrift", look.arm, portal)
end

--[[
	Zeitalter-Portal -> Rück-Portal der Insel: ohne Zone, Prompt, Auslöser und Sperr-Optik. Die Reise macht die
	unsichtbare Kugel von TimeMachineService (Config/TimeMachine returnTrigger, liegt in der Portal-Kugel). Strudel
	und Leuchtsteine bewegt weiter der Client (Tags LobbyFx, LobbySwirl).
]]
local function asReturnPortal(model: Model)
	local tags = game:GetService("CollectionService")
	for _, d in model:GetDescendants() do
		if d:GetAttribute("LockVisual") or d.Name == "TravelTrigger" or d.Name == "PromptAnchor" or d.Name == "Label" then
			d:Destroy()
		elseif d:GetAttribute("SwirlPhase") then
			tags:AddTag(d, "LobbySwirl")
		end
	end
	for _, d in { model :: Instance, table.unpack(model:GetDescendants()) } do
		d:SetAttribute("LockDim", nil)
	end
	local stele = model:FindFirstChild("Stele")
	for name, text in { Line1 = "Back to the", Line2 = "LOBBY" } do
		local label = stele and stele:FindFirstChild(name, true)
		if label and label:IsA("TextLabel") then
			label.Text = text
		end
	end
	tags:RemoveTag(model, M.Look.fxTag)
	for key in model:GetAttributes() do
		model:SetAttribute(key, nil)
	end
	model.Name = "Rueckportal"
end

--- Gespeicherte Station = nur Anblick: keine Zone, kein Prompt, kein Auslöser, nur der Effekt-Tag des Clients bleibt.
local function asDecor(inst: Instance)
	for _, d in inst:GetDescendants() do
		if d.Name == "PromptAnchor" or d.Name == "ParkTravelTrigger" then
			d:Destroy()
		else
			for _, tag in d:GetTags() do
				if tag ~= M.Look.fxTag then
					d:RemoveTag(tag)
				end
			end
		end
	end
	if inst:GetAttribute("Zone") ~= nil then
		for _, key in { "Zone", "Kind", "DisplayName", "ActionText", "AccentColor", "StationId", "Age", "MapRegion", "Placeholder" } do
			inst:SetAttribute(key, nil)
		end
	end
	inst:SetAttribute("Attrappe", true)
end

--[[
	Baut die Stationen der Haupt-Lobby (Originalcode) an ihre Plätze auf der Insel `setId`, in den Farben aus
	STATION_LOOK, in den Ordner `out`.
	  live = false  gespeicherter Stand: Rück-Portal und die anderen Stationen nur zum Ansehen (Attribut Attrappe)
	  parkLive      Park-Portal trotz live = false echt (22.12.2026, Unterwasserwelt: dort baut niemand Stationen nach)
	  live = true   DragonArenaService: echte Stationen mit Prompts, Tags und Eiern, ohne Rück-Portal (das bleibt stehen)
	Rückgabe: Kennung der Fusions-Maschine für Fuser.getModel, Teilezahl.
]]
function SkyWorldBuilder.buildStations(setId: string, out: Instance, live: boolean, parkLive: boolean?): (string?, number)
	mods()
	local set = findSet(setId)
	local look = STATION_LOOK[setId]
	if set == nil or look == nil then
		return nil, 0
	end
	local Map = M.Map
	local age: any, ageIndex = nil, 1
	for i, a in Map.ages do
		if a.id == set.age then
			age, ageIndex = a, i
		end
	end
	local regions = script.Parent:WaitForChild("MapService"):WaitForChild("Regions")
	local detail = regions:WaitForChild("LobbyDetail")
	local Kit = require(detail:WaitForChild("Kit") :: ModuleScript) :: any
	local Portals = require(detail:WaitForChild("Portals") :: ModuleScript) :: any
	local Stations = require(detail:WaitForChild("Stations") :: ModuleScript) :: any
	local Fuser = require(regions:WaitForChild("Fuser") :: ModuleScript) :: any
	M.Look = Kit.Look

	local theme = table.clone(Map.getTheme(set.age))
	for key, value in look.theme do
		theme[key] = value
	end
	local config = table.clone(Map)
	config.stationColors = table.clone(Map.stationColors)
	config.stationColors.Leaderboards = look.board
	local defs: { [string]: any } = {}
	config.stations = {}
	for _, def in Map.stations do
		defs[def.id] = def
		-- Portale einzeln (eigene Metallfarbe), Eier nur im Spiel (gespeichert stehen die Ei-Modelle in Lobby/Eggs)
		if def.id ~= "AgePortal" and def.id ~= "ParkPortal" and (live or def.id ~= "EggShop") then
			table.insert(config.stations, def)
		end
	end
	-- Eigene Kennung: Fuser merkt sich je Zeitalter EIN Modell (das der Haupt-Lobby soll angemeldet bleiben)
	local skyAge = table.clone(age)
	skyAge.id = "Sky_" .. set.age
	local originCf = CF(ageOrigin(set.age) + V3(0, set.height, 0))
	local counter = { n = 0 }
	local function context(forAge: any, real: boolean?): any
		return {
			name = "Lobby", folder = out, origin = originCf, age = forAge, ageIndex = ageIndex,
			theme = theme, config = config, layout = Map.getLayout(), live = live or real == true, prefix = "",
			blocks = M.Blocks.new(out, originCf, counter, M.Blocks.material(Map.blockout.material)),
			zones = {}, points = {}, spawn = { value = nil },
			eggSet = setId, -- Drachen-Eier dieser Welt (Config/DragonEggs), gelesen von LobbyDetail/EggDisplays
		}
	end
	local rc = context(age)
	local st = Kit.style(rc)
	st.col.metalDark = look.frame
	st.col.ring = look.ribs
	local stPortal = { mat = st.mat, col = table.clone(st.col) }
	stPortal.col.metal = unmix(look.band, Kit.Look.portal.colors.band, 0.6)

	-- Tafeln, Kampf-Pult (und Eier). Stations baut immer auch einen Spawn: hier nicht erwünscht.
	Stations.build(rc, st, out)
	for _, d in out:GetChildren() do
		if d:IsA("SpawnLocation") then
			d:Destroy()
		end
	end
	task.wait()

	-- Park-Portal: Farben nach Set (Shared/Modules/ParkPortal)
	Portals.parkPortal(context(skyAge, parkLive), stPortal, defs.ParkPortal, out)
	if not live then
		-- Rück-Portal in der Mitte, Schauseite nach Süden: dort kommt man an (Config/TimeMachine landing)
		local def = table.clone(defs.AgePortal)
		def.face = 180
		Portals.agePortal(context(skyAge), stPortal, def, out)
	end
	repaintPortal(out, look)
	task.wait()

	Fuser.build(context(skyAge))
	local machine = Fuser.getModel(skyAge.id)
	if machine then
		repaintFuser(machine, look.fuser)
	end
	for _, d in out:GetDescendants() do
		if d:GetAttribute("Age") == skyAge.id then
			d:SetAttribute("Age", set.age)
		end
	end
	dimGlow(out)

	if not live then
		for _, d in out:GetChildren() do
			if d.Name == "AgePortal" and d:IsA("Model") then
				asReturnPortal(d)
			elseif string.sub(d.Name, 1, 5) ~= "Bench" and not (parkLive and d:GetAttribute("Zone") == "Park") then
				asDecor(d)
			end
		end
	end
	return skyAge.id, counter.n
end

--[[
	Baut nur Lobby/Stations eines gespeicherten Sets neu (Edit-Modus); ohne setId alle vier. Die Bänke bleiben, alles
	andere im Ordner wird ersetzt, der Rest des Sets bleibt unberührt. Rückgabe: { [Set] = neue Teile }.
]]
function SkyWorldBuilder.rebuildStations(setId: string?): { [string]: number }
	mods()
	local root = Workspace:FindFirstChild(M.Sky.folderName)
	local result = {}
	for _, s in M.Sky.sets do
		local folder = root and root:FindFirstChild(s.id)
		local lobby = folder and folder:FindFirstChild("Lobby")
		if folder and lobby and (setId == nil or setId == s.id) then
			local out = Instance.new("Folder")
			out.Name = "Stations"
			local _, n = SkyWorldBuilder.buildStations(s.id, out, false)
			result[s.id] = n
			local old = lobby:FindFirstChild("Stations")
			if old then
				for _, d in old:GetChildren() do
					if string.sub(d.Name, 1, 5) == "Bench" then
						d.Parent = out
					end
				end
				old:Destroy()
			end
			out.Parent = lobby
			local parts = 0
			for _, d in folder:GetDescendants() do
				if d:IsA("BasePart") then
					parts += 1
				end
			end
			folder:SetAttribute("PartCount", parts)
			task.wait()
		end
	end
	return result
end

--- Baut ein Set neu (altes gleichen Namens wird ersetzt). Rückgabe: Ordner, Teilezahl.
function SkyWorldBuilder.build(setId: string): (Folder?, number)
	mods()
	local Sky, Map = M.Sky, M.Map
	local set = findSet(setId)
	if set == nil then
		warn(`[SkyWorld] Unbekanntes Set {setId}`)
		return nil, 0
	end
	local th = Sky.themes[set.id]
	local root = Workspace:FindFirstChild(Sky.folderName)
	if root == nil then
		root = Instance.new("Folder")
		root.Name = Sky.folderName
		root.Parent = Workspace
	end
	local old = root:FindFirstChild(set.id)
	if old then
		old:Destroy()
	end
	local origin = ageOrigin(set.age) + V3(0, set.height, 0)
	local folder = Instance.new("Folder")
	folder.Name = set.id
	folder:SetAttribute("Age", set.age)
	folder:SetAttribute("Origin", origin)
	folder:SetAttribute("RatioArenaToPlaza", Map.getLayout().ratio)
	folder.Parent = root

	local counter = { n = 0 }
	local base = M.Blocks.new(folder, CF(origin), counter)
	local rng = M.Util.rng(4127 + #set.id * 31)

	local function region(name: string): Folder
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = folder
		return f
	end
	--- Ein Bau-Schritt in eigenem Ordner (erst gefüllt, dann eingehängt), Fehler stoppen die anderen nicht.
	local function step(parent: Instance, name: string, localCf: CFrame?, fn: (any) -> ())
		local f = Instance.new("Folder")
		f.Name = name
		local ctx = M.Blocks.sub(base, f, localCf)
		local ok, err = pcall(fn, ctx)
		if not ok then
			warn(`[SkyWorld] {set.id}/{parent.Name}/{name} fehlgeschlagen: {err}`)
		end
		f.Parent = parent
		task.wait()
	end

	-- Lobby
	local lobby = region("Lobby")
	local tribuneInfo: any = nil
	step(lobby, "Island", nil, function(ctx)
		lobbyIsland(ctx, set, th, rng)
	end)
	step(lobby, "Plaza", nil, function(ctx)
		lobbyPlaza(ctx, th)
	end)
	step(lobby, "Tribune", nil, function(ctx)
		tribuneInfo = lobbyTribune(ctx, set, th)
		lobbyBoundary(ctx)
	end)
	step(lobby, "Eggs", nil, function(ctx)
		lobbyEggs(ctx, th, set.id)
	end)
	step(lobby, "Stations", nil, function(ctx)
		benches(ctx, th)
		-- 19.12.2026: Originale der Haupt-Lobby statt Nachbauten
		local _, n = SkyWorldBuilder.buildStations(set.id, ctx.parent, false)
		ctx.counter.n += n
	end)
	step(lobby, "Glass", nil, function(ctx)
		glassWall(ctx, th)
	end)
	step(lobby, "Deco", nil, function(ctx)
		if tribuneInfo then
			lobbyDeco(ctx, set, th, rng, tribuneInfo)
		end
	end)

	-- Arena (eigene Insel, um arenaShift nach Süden)
	local arena = region("Arena")
	local shift = CF(0, 0, Sky.arenaShift)
	local K = arenaKit(set, th)
	local ringList: any = nil
	step(arena, "Ring", shift, function(ctx)
		ringList = arenaRing(ctx, set, th, K, rng)
	end)
	step(arena, "Jets", shift, function(ctx)
		if ringList then
			arenaJets(ctx, th, ringList)
		end
	end)
	step(arena, "Walls", shift, function(ctx)
		M.Walls.build(K, ctx)
	end)
	step(arena, "Stands", shift, function(ctx)
		M.Stands.build(K, ctx)
	end)
	local fans = 0
	step(arena, "Crowd", shift, function(ctx)
		fans = M.Stands.crowd(K, ctx)
	end)
	step(arena, "Masts", shift, function(ctx)
		M.Masts.build(K, ctx)
	end)
	step(arena, "Board", shift, function(ctx)
		M.Board.build(K, ctx)
	end)
	step(arena, "Deco", shift, function(ctx)
		arenaDeco(ctx, set, th, K, rng)
	end)
	-- 19.12.2026: begehbarer Kampfboden mit Wahrzeichen (eigenes Modul)
	local okFloor, errFloor = pcall(function()
		(require(script.Parent:WaitForChild("DragonArenaService"):WaitForChild("Builder") :: ModuleScript) :: any).build(set.id)
	end)
	if not okFloor then
		warn(`[SkyWorld] {set.id}/Arena/Boden fehlgeschlagen: {errFloor}`)
	end
	-- 19.12.2026: Qualitäts-Ausbau (MapService/Upscale)
	local okUp, errUp = pcall(function()
		(require(script.Parent:WaitForChild("MapService"):WaitForChild("Upscale") :: ModuleScript) :: any).applySky(set.id)
	end)
	if not okUp then
		warn(`[SkyWorld] {set.id}/Upscale fehlgeschlagen: {errUp}`)
	end
	arena:SetAttribute("SpectatorCount", fans)

	-- Satelliten
	local sats = region("Satellites")
	for i, s in th.satellites do
		step(sats, `Satellite{i}_{s.detail}`, nil, function(ctx)
			satellite(ctx, set, th, s, rng)
		end)
	end

	-- Himmel: fliegende Deko (Licht und Bewegung macht der Client, Controllers/SkyWorldSkyController)
	local okSky, errSky = pcall(function()
		(require(script:WaitForChild("SkyDecor") :: ModuleScript) :: any).build(folder, set.id)
	end)
	if not okSky then
		warn(`[SkyWorld] {set.id}/Himmel fehlgeschlagen: {errSky}`)
	end
	task.wait()

	-- Details (Kind-Modul SkyDetails): Pflanzen, Felsen, Fahnen, Hängendes, Trittsteine usw.
	local okDet, errDet = pcall(function()
		(require(script:WaitForChild("SkyDetails") :: ModuleScript) :: any).build(folder, set.id, SkyWorldBuilder.kit())
	end)
	if not okDet then
		warn(`[SkyWorld] {set.id}/Details fehlgeschlagen: {errDet}`)
	end
	task.wait()

	-- Bäume (Kind-Modul SkyTrees, 19.12.2026)
	local treeModule = script:FindFirstChild("SkyTrees")
	if treeModule then
		local okTrees, errTrees = pcall(function()
			(require(treeModule :: ModuleScript) :: any).apply(folder, set.id, SkyWorldBuilder.kit())
		end)
		if not okTrees then
			warn(`[SkyWorld] {set.id}/Bäume fehlgeschlagen: {errTrees}`)
		end
		task.wait()
	end

	-- Unterseite (Kind-Modul SkyUnderside): feine Pixel-Lagen und Riesen-Spitz unter der Lobby-Insel,
	-- ersetzt die groben IslandRock/IslandSpike der Lobby. Vor den Materialien, damit sie Fels-Textur bekommt.
	local okUnd, errUnd = pcall(function()
		(require(script:WaitForChild("SkyUnderside") :: ModuleScript) :: any).apply(folder, set.id, SkyWorldBuilder.kit())
	end)
	if not okUnd then
		warn(`[SkyWorld] {set.id}/Unterseite fehlgeschlagen: {errUnd}`)
	end
	task.wait()

	-- Materialien (Kind-Modul SkyMaterials): Sim-Texturen der Haupt-Lobby, Regeln in MapLook.SkyWorld.materials
	local okMat, errMat = pcall(function()
		(require(script:WaitForChild("SkyMaterials") :: ModuleScript) :: any).apply(folder, set.id)
	end)
	if not okMat then
		warn(`[SkyWorld] {set.id}/Materialien fehlgeschlagen: {errMat}`)
	end
	task.wait()

	-- 21.12.2026 (Wunsch des Nutzers: "alles Flackern entfernen"): deckungsgleiche Flächen trennen
	local okFix, errFix = pcall(function()
		(require(script.Parent:WaitForChild("MapService"):WaitForChild("ZFix") :: ModuleScript) :: any).run(folder, 10)
	end)
	if not okFix then
		warn(`[SkyWorld] {set.id}/ZFix fehlgeschlagen: {errFix}`)
	end

	local parts = 0
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	folder:SetAttribute("PartCount", parts)
	if parts > Sky.budget then
		warn(`[SkyWorld] {set.id}: {parts} Teile, Richtwert {Sky.budget} (Config/MapLook/SkyWorld.luau budget).`)
	end
	return folder, parts
end

--- Baut alle vier Sets. Rückgabe: { [Set] = Teilezahl }.
function SkyWorldBuilder.buildAll(): { [string]: number }
	mods()
	local result = {}
	for _, s in M.Sky.sets do
		local _, n = SkyWorldBuilder.build(s.id)
		result[s.id] = n
	end
	return result
end

--- Baut nur den Himmel (Workspace.Drachenwelt/<Set>/Himmel) neu; ohne setId alle vier. Rückgabe: { [Set] = Teilezahl Set }.
function SkyWorldBuilder.buildSky(setId: string?): { [string]: number }
	mods()
	local SkyDecor = require(script:WaitForChild("SkyDecor") :: ModuleScript) :: any
	local root = Workspace:FindFirstChild(M.Sky.folderName)
	local result = {}
	for _, s in M.Sky.sets do
		local folder = root and root:FindFirstChild(s.id)
		if folder and (setId == nil or setId == s.id) then
			SkyDecor.build(folder, s.id)
			local parts = 0
			for _, d in folder:GetDescendants() do
				if d:IsA("BasePart") then
					parts += 1
				end
			end
			folder:SetAttribute("PartCount", parts)
			if parts > M.Sky.budget then
				warn(`[SkyWorld] {s.id}: {parts} Teile, Richtwert {M.Sky.budget}.`)
			end
			result[s.id] = parts
			task.wait()
		end
	end
	return result
end

--- Studio-Vorschau des Themen-Lichts (Edit-Modus); ohne setId zurück auf die alten Werte. Vor dem Speichern zurücknehmen.
function SkyWorldBuilder.previewSky(setId: string?, moveCamera: boolean?)
	local SkyDecor = require(script:WaitForChild("SkyDecor") :: ModuleScript) :: any
	SkyDecor.preview(setId, moveCamera)
end

--- Helfer für Kind-Module (SkyDetails). Lädt die Module beim ersten Aufruf.
function SkyWorldBuilder.kit(): any
	mods()
	return {
		M = M,
		part = part,
		tone = tone,
		range = range,
		with = with,
		rect = rect,
		disc = disc,
		beam = beam,
		rod = rod,
		egg = egg,
		light = light,
		tri = tri,
		fill = fill,
		centroid = centroid,
		inwardNormals = inwardNormals,
		inset = inset,
		toPoly = toPoly,
		pyramid = pyramid,
		crystal = crystal,
		cluster = cluster,
		palm = palm,
		roundTree = roundTree,
		pine = pine,
		column = column,
		lamp = lamp,
		brazier = brazier,
		spike = spike,
		sheet = sheet,
		nest = nest,
		dragonStatue = dragonStatue,
		rimPoints = rimPoints,
		arenaKit = arenaKit,
		ringEdges = ringEdges,
		findSet = findSet,
		ageOrigin = ageOrigin,
		-- 21.12.2026: für die Unterwasserwelt (SeaWorldBuilder), gleiche Lobby- und Arena-Bauteile
		island = island,
		lobbyPlaza = lobbyPlaza,
		lobbyTribune = lobbyTribune,
		lobbyEggs = lobbyEggs,
		benches = benches,
		glassWall = glassWall,
		arenaRing = arenaRing,
		stationLook = STATION_LOOK,
		buildStations = SkyWorldBuilder.buildStations,
	}
end

--[[
	Baut nur die Details (Workspace.Drachenwelt/<Set>/Details, Kind-Modul SkyDetails) neu; ohne setId alle vier.
	Der Rest des Sets bleibt unverändert. Rückgabe: { [Set] = Detail-Teile }.
]]
function SkyWorldBuilder.buildDetails(setId: string?): { [string]: number }
	mods()
	local SkyDetails = require(script:WaitForChild("SkyDetails") :: ModuleScript) :: any
	local root = Workspace:FindFirstChild(M.Sky.folderName)
	local result = {}
	for _, s in M.Sky.sets do
		local folder = root and root:FindFirstChild(s.id)
		if folder and (setId == nil or setId == s.id) then
			result[s.id] = SkyDetails.build(folder, s.id, SkyWorldBuilder.kit())
			-- 19.12.2026: einfache Klotz-Bäume (pine, palm) durch die Baumvorlagen ersetzen
			local okTrees, errTrees = pcall(function()
				(require(script:WaitForChild("SkyTrees") :: ModuleScript) :: any).apply(folder, s.id, SkyWorldBuilder.kit())
			end)
			if not okTrees then
				warn(`[SkyWorld] {s.id}/Bäume fehlgeschlagen: {errTrees}`)
			end
			local SkyMaterials = require(script:WaitForChild("SkyMaterials") :: ModuleScript) :: any
			SkyMaterials.apply(folder, s.id)
			local parts = 0
			for _, d in folder:GetDescendants() do
				if d:IsA("BasePart") then
					parts += 1
				end
			end
			folder:SetAttribute("PartCount", parts)
			if parts > M.Sky.budget then
				warn(`[SkyWorld] {s.id}: {parts} Teile, Richtwert {M.Sky.budget}.`)
			end
			task.wait()
		end
	end
	return result
end

return SkyWorldBuilder
