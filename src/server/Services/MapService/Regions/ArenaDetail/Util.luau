--!strict
--[[
	ArenaDetail/Util – Helfer für den Ausbau der Riesen-Arena (Stufe B).

	- Zufall: Park-Miller (16807, 2^31 - 1). Gleiche Folge wie tools/mapview/detail_arena.py (Rng), alle
	  Zwischenwerte bleiben unter 2^53, also exakt.
	- part(): verankertes Deko-Teil mit Material-NAMEN, Form (Block, Cylinder, Ball, Wedge, CornerWedge) und
	  MeshSlot-Attribut. Standard: keine Kollision, keine Abfrage, kein Schatten (Leistung). Zählt im Region-Zähler.
	- strip(): Quader zwischen zwei Punkten (wie Blocks.along), edgeCf(): Rahmen auf einer Arena-Kante (lokal -Z zeigt
	  in die Arena), inside()/randomPoint(): Punkte im Arena-Achteck.
	- kit(): gemeinsame Werte aller Bauteile (Farben aus Map.themes, Materialien mit Ersatzwert, Masse).
]]

local Blocks = require(script.Parent.Parent.Parent.Blocks)

local Util = {}

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)

---------------------------------------------------------------------------
-- Zufall
---------------------------------------------------------------------------

export type Rng = { state: number }

function Util.rng(seed: number): Rng
	local s = math.floor(seed) % 2147483647
	if s <= 0 then
		s += 2147483646
	end
	return { state = s }
end

function Util.next(r: Rng): number
	r.state = (r.state * 16807) % 2147483647
	return (r.state - 1) / 2147483646
end

function Util.range(r: Rng, a: number, b: number): number
	return a + (b - a) * Util.next(r)
end

function Util.pick<T>(r: Rng, list: { T }): T
	local i = math.floor(Util.next(r) * #list) + 1
	return list[math.min(i, #list)]
end

--- Ganze Zahl a..b (beide eingeschlossen), ein Zug.
function Util.int(r: Rng, a: number, b: number): number
	return math.min(b, a + math.floor(Util.next(r) * (b - a + 1)))
end

---------------------------------------------------------------------------
-- Farben, Materialien
---------------------------------------------------------------------------

--- t > 0 heller (zu Weiss), t < 0 dunkler (zu Schwarz).
function Util.tone(c: Color3, t: number): Color3
	if t >= 0 then
		return c:Lerp(WHITE, t)
	end
	return c:Lerp(BLACK, -t)
end

local materialCache: { [string]: Enum.Material } = {}

function Util.material(name: string?): Enum.Material
	local key = name or "SmoothPlastic"
	local cached = materialCache[key]
	if cached then
		return cached
	end
	local value = Blocks.material(key)
	materialCache[key] = value
	return value
end

---------------------------------------------------------------------------
-- Teile
---------------------------------------------------------------------------

export type Opts = {
	--- Enum.Material-Name (Standard SmoothPlastic).
	material: string?,
	--- Standard false: reine Deko (CanCollide, CanQuery aus).
	collide: boolean?,
	--- Standard false.
	shadow: boolean?,
	transparency: number?,
	reflectance: number?,
	--- "Block" (Standard), "Cylinder" (Achse lokal X), "Ball", "Wedge", "CornerWedge".
	shape: string?,
	--- Attribut MeshSlot (später gegen ein Mesh tauschbar).
	mesh: string?,
}

function Util.part(ctx: Blocks.Ctx, name: string, cf: CFrame, size: Vector3, color: Color3, opts: Opts?): BasePart
	local o: Opts = opts or {}
	local shape = o.shape
	local part: BasePart
	if shape == "Wedge" then
		part = Instance.new("WedgePart")
	elseif shape == "CornerWedge" then
		part = Instance.new("CornerWedgePart")
	else
		local p = Instance.new("Part")
		if shape == "Cylinder" then
			p.Shape = Enum.PartType.Cylinder
		elseif shape == "Ball" then
			p.Shape = Enum.PartType.Ball
		end
		part = p
	end
	local collide = o.collide == true
	part.Name = name
	part.Anchored = true
	part.CanCollide = collide
	part.CanQuery = collide
	part.CanTouch = false
	part.CastShadow = o.shadow == true
	part.Material = Util.material(o.material)
	part.Color = color
	part.Transparency = o.transparency or 0
	part.Reflectance = o.reflectance or 0
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = ctx.origin * cf
	if o.mesh then
		part:SetAttribute("MeshSlot", o.mesh)
	end
	part.Parent = ctx.parent
	ctx.counter.n += 1
	return part
end

--- Unsichtbarer Anker (zählt als Teil).
function Util.anchor(ctx: Blocks.Ctx, name: string, cf: CFrame): BasePart
	return Blocks.marker(ctx, name, cf)
end

--- Quader von (ax, az) nach (bx, bz), verschoben um `off` senkrecht (positiv = nach (dz, -dx)), Höhe y0..y1.
function Util.strip(
	ctx: Blocks.Ctx,
	name: string,
	ax: number,
	az: number,
	bx: number,
	bz: number,
	off: number,
	thick: number,
	y0: number,
	y1: number,
	color: Color3,
	extra: number?,
	opts: Opts?
): BasePart?
	local dx, dz = bx - ax, bz - az
	local length = math.sqrt(dx * dx + dz * dz)
	if length <= 0.01 or y1 - y0 <= 0.01 then
		return nil
	end
	local ux, uz = dx / length, dz / length
	local cx = (ax + bx) / 2 + uz * off
	local cz = (az + bz) / 2 - ux * off
	local cf = CFrame.new(cx, (y0 + y1) / 2, cz) * CFrame.Angles(0, math.atan2(-uz, ux), 0)
	return Util.part(ctx, name, cf, Vector3.new(length + (extra or 0), y1 - y0, thick), color, opts)
end

--- Zylinder mit senkrechter Achse von y0 bis y1.
function Util.vertical(x: number, y0: number, y1: number, z: number): CFrame
	return CFrame.new(x, (y0 + y1) / 2, z) * CFrame.Angles(0, 0, math.pi / 2)
end

--- Flache Scheibe (Zylinder) mit Mitte (x, z), Durchmesser d, Höhe y0..y1.
function Util.disc(ctx: Blocks.Ctx, name: string, x: number, z: number, d: number, y0: number, y1: number, color: Color3, material: string?): BasePart
	return Util.part(ctx, name, Util.vertical(x, y0, y1, z), Vector3.new(y1 - y0, d, d), color, { shape = "Cylinder", material = material })
end

--- Stein als gedrehter Quader (MeshSlot = name).
function Util.rock(
	ctx: Blocks.Ctx,
	name: string,
	x: number,
	y: number,
	z: number,
	s: number,
	h: number,
	yaw: number,
	tilt: number,
	color: Color3,
	material: string,
	shadow: boolean?
): BasePart
	local cf = CFrame.new(x, y, z) * CFrame.Angles(tilt, yaw, -tilt * 0.6)
	return Util.part(ctx, name, cf, Vector3.new(s, h, s * 0.8), color, { material = material, mesh = name, shadow = shadow })
end

--- CFrame.fromMatrix mit lokaler X- und Y-Achse.
function Util.fromAxes(pos: Vector3, xv: Vector3, yv: Vector3): CFrame
	return CFrame.fromMatrix(pos, xv, yv)
end

---------------------------------------------------------------------------
-- Arena-Kanten
---------------------------------------------------------------------------

export type Edge = {
	name: string,
	a: { x: number, z: number },
	b: { x: number, z: number },
	length: number,
	dx: number,
	dz: number,
}

--- Rahmen auf der Kante bei Abstand s ab a (Höhe y, `off` nach aussen): lokal -Z zeigt in die Arena, +Z nach aussen.
function Util.edgeCf(e: Edge, s: number, y: number, off: number): CFrame
	local x = e.a.x + e.dx * s + e.dz * off
	local z = e.a.z + e.dz * s - e.dx * off
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.atan2(-e.dz, e.dx) + math.pi, 0)
end

--- Liegt (x, z) mindestens `margin` innen im Arena-Achteck?
function Util.inside(K: Kit, x: number, z: number, margin: number): boolean
	for _, e in K.polyEdges do
		if (x - e.a.x) * -e.dz + (z - e.a.z) * e.dx < margin then
			return false
		end
	end
	return true
end

--- Zufallspunkt im Achteck (Abstand zur Mauer `margin`, zur Mitte mindestens `clear`). 30 Versuche, sonst Mitte.
--- Liegt (x, z) in der Sichtgasse zwischen Glaswand und Kampf-Mitte (Map.arena.viewLane)? Dort keine Steine/Deko.
function Util.inViewLane(K: Kit, x: number, z: number): boolean
	local lane = K.a.viewLane
	if type(lane) ~= "table" then
		return false
	end
	local c = K.c
	return math.abs(x - c.x) < (lane.halfWidth or 0) and z - c.z < (lane.behind or 0)
end

function Util.randomPoint(K: Kit, r: Rng, margin: number, clear: number): (number, number)
	local inner = K.A.inner
	local c = K.c
	for _ = 1, 30 do
		local px = Util.range(r, inner.xMin, inner.xMax)
		local pz = Util.range(r, inner.zMin, inner.zMax)
		local dx, dz = px - c.x, pz - c.z
		if Util.inside(K, px, pz, margin) and math.sqrt(dx * dx + dz * dz) >= clear and not Util.inViewLane(K, px, pz) then
			return px, pz
		end
	end
	-- kein Treffer: hinten an der Südmauer statt in der Mitte (Sichtgasse und Kampfplatz frei)
	return c.x, inner.zMax - margin
end

---------------------------------------------------------------------------
-- Gemeinsame Werte
---------------------------------------------------------------------------

export type Kit = {
	look: any,
	cfg: any,
	a: any,
	A: any,
	G: any,
	th: any,
	age: string,
	sand: Color3,
	concrete: Color3,
	wood: Color3,
	rock: Color3,
	stone: Color3,
	metal: Color3,
	water: Color3,
	trunk: Color3,
	banner: Color3,
	trim: Color3,
	--- Zeitalter-Stil aus MapLook ages (blobMix, crater, crackGlow ...).
	ac: any,
	line: Color3,
	joint: Color3?,
	sandAlt: Color3,
	lava: Color3,
	ice: Color3,
	mSand: string,
	mConc: string,
	mWood: string,
	mRock: string,
	floorMats: { string },
	seed: number,
	ground: number,
	y: number,
	c: { x: number, y: number, z: number },
	wt: number,
	top: number,
	polyEdges: { Edge },
}

local EDGE_NAMES = { "Glass", "NorthEast", "East", "SouthEast", "South", "SouthWest", "West", "NorthWest" }

--- `rc` = Contracts.RegionCtx, `look` = Config/MapLook/Arena.
function Util.kit(rc: any, look: any): Kit
	local cfg = rc.config
	local th = rc.theme
	local age = rc.age.id
	local ac = look.ages[age] or {}
	local A = rc.layout.arena
	local wood: Color3 = th.wood
	local poly = A.polygon
	local polyEdges: { Edge } = {}
	for i, p in poly do
		local q = poly[(i % #poly) + 1]
		local dx, dz = q.x - p.x, q.z - p.z
		local length = math.sqrt(dx * dx + dz * dz)
		table.insert(polyEdges, { name = EDGE_NAMES[i], a = p, b = q, length = length, dx = dx / length, dz = dz / length })
	end
	return {
		look = look,
		cfg = cfg,
		a = cfg.arena,
		A = A,
		G = rc.layout.glass,
		th = th,
		age = age,
		sand = th.sand,
		concrete = th.concrete,
		wood = wood,
		rock = th.rock,
		stone = th.stone,
		metal = th.metal or Color3.fromRGB(110, 113, 128),
		water = th.water or Color3.fromRGB(57, 196, 255),
		trunk = th.trunk or Util.tone(wood, -0.3),
		banner = ac.banner or th.accent or Color3.fromRGB(255, 182, 39),
		trim = ac.trim or WHITE,
		ac = ac,
		line = ac.line or look.line or WHITE,
		joint = ac.joint,
		sandAlt = th.sandAlt or Util.tone(th.sand, -0.15),
		lava = th.lava or th.glow or Color3.fromRGB(255, 106, 26),
		ice = th.ice or Color3.fromRGB(168, 220, 244),
		mSand = th.matSand or "Sand",
		mConc = th.matConcrete or "Concrete",
		mWood = th.matWood or "Wood",
		mRock = th.matRock or "Rock",
		floorMats = look.floorMaterials[age] or { "Sand", "Ground", "Sandstone" },
		seed = look.seed,
		ground = cfg.backdrop.groundY,
		y = A.floorY,
		c = A.center,
		wt = cfg.arena.wallThickness,
		top = A.wallTop,
		polyEdges = polyEdges,
	}
end

--- Alle Krater (Map.arena.craters plus floor.craterExtra) in fester Reihenfolge: { dx, dz, Durchmesser }.
function Util.craters(K: Kit): { { number } }
	local list = table.clone(K.a.craters)
	for _, k in K.look.floor.craterExtra do
		table.insert(list, k)
	end
	return list
end

--- Liegt (x, z) frei: Abstand zu allen Kratern (Brandfleck + pad) und zu den Start-Linien (pad)?
function Util.clearOfMarks(K: Kit, x: number, z: number, pad: number): boolean
	local c = K.c
	for _, k in Util.craters(K) do
		local dx, dz = x - (c.x + k[1]), z - (c.z + k[2])
		if math.sqrt(dx * dx + dz * dz) < k[3] * 0.8 + pad then
			return false
		end
	end
	local sl = K.look.floor.startLine
	local half = K.a.fighterSpacing / 2
	for _, side in { -1, 1 } do
		local lx = c.x + side * (half + sl.back)
		if math.abs(x - lx) < sl.tick + pad and math.abs(z - c.z) < sl.length / 2 + pad then
			return false
		end
	end
	return true
end

--- Kante nach Name ("East", "NorthWest" ...) aus Map.getLayout().arena.edges (ohne Glas).
function Util.edge(K: Kit, name: string): Edge?
	for _, e in K.A.edges do
		if e.name == name then
			return e
		end
	end
	return nil
end

--- Neuer Unterordner.
function Util.folder(parent: Instance, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

return Util
