--!strict
--[[
	LobbyDetail/Kit – gemeinsame Helfer für den Ausbau der Main Lobby und der Fusions-Maschine (Stufe B, 08.12.2026).

	- style(rc): Materialien und Farben eines Zeitalters (Map.themes mit Ersatzwerten aus Config/MapLook/Lobby).
	  Portal-Farben: Theme-Schlüssel `portal` und `portalGlow` (optional, sonst Look.portal.colors).
	- Formen im Rahmen eines Blocks-Kontexts: cylY (Zylinder senkrecht), cylZ (Achse nach vorne), cylBetween,
	  beam (Quader zwischen zwei Punkten), ball, ellipsoid (Block mit SpecialMesh "Sphere", z. B. Eier), wedge.
	- Vorlagen: bench (Bank), lantern (Laterne), planter (Pflanzkübel). Jede Vorlage ist ein eigenes Model mit
	  Attribut MeshSlot (später durch ein echtes Mesh ersetzbar).
	- Effekte: fx() setzt Tag Look.fxTag und Attribut Fx (LobbyFxController), role() das Attribut FxRole,
	  emitter() baut einen ParticleEmitter aus Look.emitters, light()/spot() Lichter ohne Schatten.
	- Stationen: frameOf, toLocal, zoneFor (wie bisher in Regions/Lobby.luau).
	Optionen: solid(material) = mit Kollision und Schatten, deco(material) = reine Deko (keine Kollision, keine
	Abfrage, kein Schatten). Python-Port: tools/mapview/detail_lobby.py (Kit-Abschnitt).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Parent.Contracts)

local Look = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("MapLook"):WaitForChild("Lobby") :: ModuleScript
) :: any

local Kit = {}

Kit.Look = Look
Kit.WHITE = Color3.new(1, 1, 1)
Kit.BLACK = Color3.new(0, 0, 0)
Kit.NEON = Enum.Material.Neon

local V3 = Vector3.new

export type Style = {
	mat: { [string]: Enum.Material },
	col: { [string]: Color3 },
}

---------------------------------------------------------------------------
-- Farben, Materialien, Optionen
---------------------------------------------------------------------------

function Kit.mix(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, t)
end

--- Materialien und Farben eines Zeitalters. Fehlt ein Theme-Schlüssel, gilt der Ersatzwert aus MapLook/Lobby.
function Kit.style(rc: Contracts.RegionCtx): Style
	local th = rc.theme or {}
	local mm = Look.materials
	local lc = Look.colors
	local function m(key: string, fallback: string): Enum.Material
		local value = th[key]
		return Blocks.material(if type(value) == "string" then value else fallback)
	end
	local function c(key: string, fallback: Color3): Color3
		local value = th[key]
		return if typeof(value) == "Color3" then value else fallback
	end
	local mat = {
		plaza = m("matPlaza", mm.plaza),
		plazaAlt = m("matPlazaAlt", mm.plazaAlt),
		stone = m("matStone", mm.stone),
		rock = m("matRock", mm.rock),
		wood = m("matWood", mm.wood),
		concrete = m("matConcrete", mm.concrete),
		planks = Blocks.material(mm.planks),
		metal = Blocks.material(mm.metal),
		plate = Blocks.material(mm.plate),
		glass = Blocks.material(mm.glass),
		foliage = Blocks.material(mm.foliage),
		soil = Blocks.material(mm.soil),
		fabric = Blocks.material(mm.fabric),
	}
	local WHITE, BLACK = Kit.WHITE, Kit.BLACK
	local plaza = c("plaza", lc.white)
	local plazaAlt = c("plazaAlt", lc.metal)
	local stone = c("stone", lc.portalStone)
	local wood = c("wood", lc.trunk)
	local col = {
		plaza = plaza,
		plazaAlt = plazaAlt,
		border = plazaAlt:Lerp(plaza, 0.45),
		path = plaza:Lerp(plazaAlt, 0.22),
		pathEdge = plazaAlt:Lerp(BLACK, 0.1),
		fieldBase = plazaAlt:Lerp(plaza, 0.6),
		fieldLine = plazaAlt:Lerp(BLACK, 0.2),
		fieldInner = plaza:Lerp(plazaAlt, 0.3),
		stone = stone,
		stoneLight = stone:Lerp(WHITE, 0.3),
		stoneDark = stone:Lerp(BLACK, 0.2),
		cap = stone:Lerp(WHITE, 0.4),
		wood = wood,
		woodLight = wood:Lerp(WHITE, 0.2),
		woodDark = wood:Lerp(BLACK, 0.25),
		metal = c("metal", lc.metal),
		metalDark = lc.metalDark,
		roof = (lc.roof :: Color3):Lerp(stone, 0.12),
		glow = c("glow", lc.glow),
		accent = c("accent", lc.accent),
		foliage = c("foliage", lc.foliage),
		foliageAlt = c("foliageAlt", lc.foliageAlt),
		trunk = c("trunk", lc.trunk),
		water = c("water", lc.water),
		soil = lc.soil,
		ring = stone:Lerp(lc.portalStone, 0.45),
		-- Zeitalter-Portal (Polish 09.12.2026): Kugel und Leuchtsteine je Zeitalter aus dem Theme, sonst MapLook
		portal = c("portal", Look.portal.colors.swirl),
		portalGlow = c("portalGlow", Look.portal.colors.rune),
		screen = lc.screen,
		gold = lc.gold,
		glass = lc.glass,
		white = lc.white,
	}
	return { mat = mat, col = col }
end

local function merge(base: { [string]: any }, extra: { [string]: any }?): Blocks.Opts
	if extra then
		for key, value in extra do
			base[key] = value
		end
	end
	return base :: any
end

--- Fest: Kollision und Schatten (Standard von Blocks.part), Material gesetzt.
function Kit.solid(material: Enum.Material?, extra: { [string]: any }?): Blocks.Opts
	return merge({ material = material }, extra)
end

--- Reine Deko: keine Kollision, keine Abfrage, kein Schatten.
function Kit.deco(material: Enum.Material?, extra: { [string]: any }?): Blocks.Opts
	return merge({ material = material, collide = false, shadow = false }, extra)
end

---------------------------------------------------------------------------
-- Formen
---------------------------------------------------------------------------

local function withShape(opts: Blocks.Opts?, shape: string): Blocks.Opts
	local o: Blocks.Opts = table.clone(opts or {})
	o.shape = shape
	return o
end

--- Senkrechter Zylinder von y0 bis y1 (Durchmesser d) bei (x, z).
function Kit.cylY(ctx: Blocks.Ctx, name: string, x: number, y0: number, y1: number, z: number, d: number, color: Color3, opts: Blocks.Opts?): BasePart
	local cf = CFrame.new(x, (y0 + y1) / 2, z) * CFrame.Angles(0, 0, math.pi / 2)
	return Blocks.part(ctx, name, cf, V3(y1 - y0, d, d), color, withShape(opts, "Cylinder"))
end

--- Zylinder mit Achse entlang lokal Z (Scheibe, die nach vorne zeigt), von z0 bis z1.
function Kit.cylZ(ctx: Blocks.Ctx, name: string, x: number, y: number, z0: number, z1: number, d: number, color: Color3, opts: Blocks.Opts?): BasePart
	local cf = CFrame.new(x, y, (z0 + z1) / 2) * CFrame.Angles(0, math.pi / 2, 0)
	return Blocks.part(ctx, name, cf, V3(z1 - z0, d, d), color, withShape(opts, "Cylinder"))
end

--- Zylinder von Punkt a nach Punkt b (Durchmesser d).
function Kit.cylBetween(ctx: Blocks.Ctx, name: string, a: Vector3, b: Vector3, d: number, color: Color3, opts: Blocks.Opts?): BasePart
	local v = b - a
	local length = v.Magnitude
	local mid = (a + b) / 2
	local cf
	if math.abs(v.Y) / length > 0.999 then
		cf = CFrame.new(mid) * CFrame.Angles(0, 0, math.pi / 2)
	else
		-- lookAt: -Z zeigt auf b; Zylinder-Achse (lokal X) um 90° um Y dorthin drehen
		cf = CFrame.lookAt(mid, b) * CFrame.Angles(0, math.pi / 2, 0)
	end
	return Blocks.part(ctx, name, cf, V3(length, d, d), color, withShape(opts, "Cylinder"))
end

--- Quader von a nach b (Breite w, Höhe h).
function Kit.beam(ctx: Blocks.Ctx, name: string, a: Vector3, b: Vector3, w: number, h: number, color: Color3, opts: Blocks.Opts?): BasePart
	local v = b - a
	local length = v.Magnitude
	local mid = (a + b) / 2
	local cf = if math.abs(v.Y) / length > 0.999
		then CFrame.new(mid) * CFrame.Angles(math.pi / 2, 0, 0)
		else CFrame.lookAt(mid, b)
	return Blocks.part(ctx, name, cf, V3(w, h, length), color, opts)
end

--- Kugel (Durchmesser d).
function Kit.ball(ctx: Blocks.Ctx, name: string, center: Vector3, d: number, color: Color3, opts: Blocks.Opts?): BasePart
	local part = Blocks.part(ctx, name, CFrame.new(center), V3(d, d, d), color, opts)
	if part:IsA("Part") then
		part.Shape = Enum.PartType.Ball
	end
	return part
end

--- Gestreckte Kugel (Ellipsoid): Block mit SpecialMesh "Sphere" (Ball-Form erzwingt gleiche Seiten).
function Kit.ellipsoid(ctx: Blocks.Ctx, name: string, cf: CFrame, size: Vector3, color: Color3, opts: Blocks.Opts?): BasePart
	local part = Blocks.part(ctx, name, cf, size, color, opts)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

--- Keil (WedgePart: hoch an lokal +Z, Schräge nach -Z).
function Kit.wedge(ctx: Blocks.Ctx, name: string, cf: CFrame, size: Vector3, color: Color3, opts: Blocks.Opts?): BasePart
	local o: Blocks.Opts = table.clone(opts or {})
	o.wedge = true
	return Blocks.part(ctx, name, cf, size, color, o)
end

--- Schild-Zeile (Schrift als Name, z. B. "LuckiestGuy").
function Kit.line(text: string, color: Color3?, weight: number?, font: string?): Blocks.Line
	return { text = text, color = color, weight = weight, font = if font then Blocks.font(font) else nil }
end

---------------------------------------------------------------------------
-- Effekte, Lichter, Mesh-Plätze
---------------------------------------------------------------------------

--- Für den LobbyFxController markieren (Tag + Attribut Fx, weitere Attribute optional). Kein Vertrag.
function Kit.fx(inst: Instance, kind: string, attributes: { [string]: any }?)
	inst:SetAttribute("Fx", kind)
	if attributes then
		for key, value in attributes do
			inst:SetAttribute(key, value)
		end
	end
	CollectionService:AddTag(inst, Look.fxTag)
end

--- Rolle eines Teils in einem Effekt-Model (z. B. Fusions-Maschine: "Core", "Ring", "Needle").
function Kit.role(inst: Instance, role: string)
	inst:SetAttribute("FxRole", role)
end

--- Platz für ein späteres echtes Mesh.
function Kit.slot(inst: Instance, name: string)
	inst:SetAttribute("MeshSlot", name)
end

--- Leeres Model (optional mit MeshSlot).
function Kit.model(parent: Instance, name: string, slot: string?): Model
	local model = Instance.new("Model")
	model.Name = name
	if slot then
		Kit.slot(model, slot)
	end
	model.Parent = parent
	return model
end

local function enumOf(enum: any, name: any): any
	if type(name) ~= "string" then
		return nil
	end
	local ok, value = pcall(function()
		return enum[name]
	end)
	return if ok then value else nil
end

--- ParticleEmitter aus der Vorlage Look.emitters[key]. Attribut BaseRate für den Client (gesperrt, Fusion läuft).
function Kit.emitter(parent: Instance, key: string): ParticleEmitter?
	local spec = Look.emitters[key]
	if spec == nil then
		warn(`[Map] Partikel-Vorlage {key} fehlt (Config/MapLook/Lobby.luau emitters).`)
		return nil
	end
	local e = Instance.new("ParticleEmitter")
	e.Name = key
	e.Rate = spec.rate
	e.Lifetime = NumberRange.new(spec.lifetime[1], spec.lifetime[2])
	e.Speed = NumberRange.new(spec.speed[1], spec.speed[2])
	e.Size = NumberSequence.new(spec.size[1], spec.size[2])
	e.Transparency = NumberSequence.new(spec.transparency[1], spec.transparency[2])
	e.Color = ColorSequence.new(spec.colors[1], spec.colors[2])
	e.LightEmission = spec.light or 0
	e.LightInfluence = 0
	local shape = enumOf(Enum.ParticleEmitterShape, spec.shape)
	if shape then
		e.Shape = shape
	end
	local inOut = enumOf(Enum.ParticleEmitterShapeInOut, spec.inOut)
	if inOut then
		e.ShapeInOut = inOut
	end
	local style = enumOf(Enum.ParticleEmitterShapeStyle, spec.style)
	if style then
		e.ShapeStyle = style
	end
	local dir = enumOf(Enum.NormalId, spec.dir)
	if dir then
		e.EmissionDirection = dir
	end
	if spec.spread then
		e.SpreadAngle = Vector2.new(spec.spread, spec.spread)
	end
	if spec.accel then
		e.Acceleration = V3(spec.accel[1], spec.accel[2], spec.accel[3])
	end
	e.Enabled = spec.enabled ~= false
	e:SetAttribute("BaseRate", spec.rate)
	e.Parent = parent
	return e
end

--- Punktlicht ohne Schatten (Attribut BaseBrightness für den Client).
function Kit.light(part: BasePart, color: Color3, range: number, brightness: number): PointLight
	local light = Blocks.light(part, color, range, brightness)
	light:SetAttribute("BaseBrightness", brightness)
	return light
end

--- Spotlicht ohne Schatten, strahlt aus der Fläche `face` des Teils.
function Kit.spot(part: BasePart, color: Color3, range: number, brightness: number, face: Enum.NormalId, angle: number): SpotLight
	local light = Instance.new("SpotLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Face = face
	light.Angle = angle
	light.Shadows = false
	light:SetAttribute("BaseBrightness", brightness)
	light.Parent = part
	return light
end

---------------------------------------------------------------------------
-- Vorlagen (je ein Model mit MeshSlot)
---------------------------------------------------------------------------

--- Bank: Sitz, Lehne (hinten = lokal +Z), 2 Seitenteile, 2 Lehnen-Stützen. `cf` = Mitte am Boden, -Z = Blick.
function Kit.bench(ctx: Blocks.Ctx, name: string, cf: CFrame, length: number, st: Style): Model
	local b = Look.bench
	local seatH = 2.5
	local col, mat = st.col, st.mat
	local model = Kit.model(ctx.parent, name, "Bench")
	local k = Blocks.sub(ctx, model, cf)
	local sd = b.seatDepth
	Blocks.box(k, name .. "Seat", V3(0, seatH - b.seat / 2, 0), V3(length, b.seat, sd), col.wood, Kit.solid(mat.planks))
	local bz = sd / 2 - b.backThickness / 2
	Blocks.box(k, name .. "Back", V3(0, seatH + 0.4 + b.back / 2, bz), V3(length, b.back, b.backThickness), col.wood, Kit.solid(mat.planks))
	for _, sx in { -1, 1 } do
		local x = sx * (length / 2 - 1.2)
		Blocks.box(k, name .. "Leg", V3(x, (seatH - b.seat) / 2, 0), V3(b.legWidth, seatH - b.seat, sd - 0.2), col.metalDark, Kit.deco(mat.metal))
		Blocks.box(k, name .. "Upright", V3(x, seatH + (0.4 + b.back) / 2, bz), V3(0.4, 0.4 + b.back, b.backThickness), col.metalDark, Kit.deco(mat.metal))
	end
	model.WorldPivot = ctx.origin * cf
	return model
end

--- Laterne: Sockel, Mast, leuchtender Kopf, Kappe. Licht nur, wenn `withLight`.
function Kit.lantern(ctx: Blocks.Ctx, x: number, z: number, st: Style, withLight: boolean): Model
	local h = Look.decor.lanternHeight
	local col, mat = st.col, st.mat
	local model = Kit.model(ctx.parent, "Lantern", "Lantern")
	local k = Blocks.sub(ctx, model)
	Blocks.box(k, "LanternBase", V3(x, 0.4, z), V3(1.8, 0.8, 1.8), col.stoneDark, Kit.solid(mat.stone))
	Kit.cylY(k, "LanternPole", x, 0.8, h, z, 0.6, col.metalDark, Kit.solid(mat.metal))
	local head = Blocks.box(k, "LanternHead", V3(x, h + 1, z), V3(1.6, 2, 1.6), col.glow, Kit.deco(Kit.NEON))
	Blocks.box(k, "LanternCap", V3(x, h + 2.25, z), V3(2.2, 0.5, 2.2), col.metalDark, Kit.deco(mat.metal))
	if withLight then
		Kit.light(head, col.glow, 18, 0.9)
	end
	return model
end

--- Pflanzkübel { x, z, Kante, "bush"/"tree" }: Kasten, Erde, Busch (3 Kugeln) oder Baum (Stamm, 3 Kugeln).
function Kit.planter(ctx: Blocks.Ctx, entry: { any }, st: Style): Model
	local x, z, s, kind = entry[1], entry[2], entry[3], entry[4]
	local col, mat = st.col, st.mat
	local model = Kit.model(ctx.parent, "Planter", if kind == "tree" then "PlanterTree" else "PlanterBush")
	local k = Blocks.sub(ctx, model)
	Blocks.box(k, "PlanterBox", V3(x, 1.1, z), V3(s, 2.2, s), col.stoneLight, Kit.solid(mat.stone))
	Blocks.box(k, "PlanterSoil", V3(x, 2.15, z), V3(s - 0.8, 0.3, s - 0.8), col.soil, Kit.deco(mat.soil))
	if kind == "tree" then
		Kit.cylY(k, "PlanterTrunk", x, 2.2, 8, z, 0.9, col.trunk, Kit.solid(mat.wood))
		Kit.ball(k, "PlanterLeaves", V3(x, 8.6, z), s * 0.85, col.foliage, Kit.deco(mat.foliage, { shadow = true }))
		Kit.ball(k, "PlanterLeaves", V3(x + s * 0.3, 7.6, z + s * 0.12), s * 0.6, col.foliageAlt, Kit.deco(mat.foliage))
		Kit.ball(k, "PlanterLeaves", V3(x - s * 0.25, 7.9, z - s * 0.2), s * 0.55, col.foliage, Kit.deco(mat.foliage))
	else
		Kit.ball(k, "PlanterBush", V3(x, 3.2, z), s * 0.75, col.foliage, Kit.deco(mat.foliage))
		Kit.ball(k, "PlanterBush", V3(x + s * 0.22, 2.9, z + s * 0.15), s * 0.5, col.foliageAlt, Kit.deco(mat.foliage))
		Kit.ball(k, "PlanterBush", V3(x - s * 0.2, 3.0, z - s * 0.18), s * 0.55, col.foliage, Kit.deco(mat.foliage))
	end
	return model
end

---------------------------------------------------------------------------
-- Stationen
---------------------------------------------------------------------------

--- Stations-Rahmen im Map-Rahmen: Boden der Station, lokal -Z = vorne.
function Kit.frameOf(def: any): CFrame
	return CFrame.new(def.pos[1], def.floorY or 0, def.pos[2]) * CFrame.Angles(0, math.rad(def.face), 0)
end

--- Map-Punkt -> Stations-Rahmen.
function Kit.toLocal(def: any, x: number, y: number, z: number): Vector3
	return Kit.frameOf(def):PointToObjectSpace(V3(x, y, z))
end

--- Zonen-Model einer Station (Vertrag, Contracts.zone) und Bau-Kontext im Stations-Rahmen.
function Kit.zoneFor(rc: Contracts.RegionCtx, def: any, parent: Instance, attributes: { [string]: any }?): (Model, Blocks.Ctx)
	local info = rc.config.text.zones[def.zone]
	local attrs: { [string]: any } = { StationId = def.id }
	if attributes then
		for key, value in attributes do
			attrs[key] = value
		end
	end
	return Contracts.zone(rc, parent, {
		zone = def.zone,
		kind = def.kind,
		displayName = info.name,
		action = info.action,
		color = rc.config.stationColors[def.zone] or rc.config.blockout.accent,
		frame = Kit.frameOf(def),
		attributes = attrs,
	})
end

--- Schild ohne Kollision (z. B. Auflage vor einem anderen Schild).
function Kit.decoSign(part: BasePart): BasePart
	part.CanCollide = false
	part.CanQuery = false
	return part
end

return Kit
