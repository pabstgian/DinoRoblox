--!strict
--[[
	Upscale/Eiszeit – Ausbau dieser Welt (Vertrag: siehe Upscale).
	Arena: gefrorener See (Eisplatten in Blau-Stufen) mit leuchtenden Rissen, die vom Mittelkreis zum Mammut im Eisblock,
	zum Gletscher (Süden) und zur Höhlenmalerei unter der Glaswand (Norden) laufen; Schnee-Ufer an den Mauern,
	Stosszahn-Tore, Holzstege mit Fellen, Jägerlager, gemalte Steintafeln in den Südecken, Polarlicht, Schneefall.
	Lobby: Holzwege, Jägerlager mit Zelt und Lagerfeuer, Mammut aus Eis, Stosszahn-Bogen vor dem Park-Portal, leuchtende
	Risse im Platz, gemalte Steine, Fackeln, Schnee und Eiszapfen an Mauern und Tribüne, Polarlicht, Schneefall.
	Runde 2 (19.12.2026): See, Malerei, Ufer, Polarlicht, Voxel-Bäume, Flammen aus Pyramiden.
	Frei gehalten: Kampfzone (nur flach), Becken der Arena-Typen (x bis 169, z 110..318), Wege und Stationen.
]]
local World = {}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad
local hex = Color3.fromHex

local C = {
	snow = hex("#D8E4F0"), snow2 = hex("#C8D8E8"), snow3 = hex("#BDD2E6"),
	iceTop = hex("#C2E7FB"), ice = hex("#97D2EE"), iceMid = hex("#6CB4DE"), iceDeep = hex("#4B90C4"),
	fur = hex("#C4743A"), fur2 = hex("#9A5228"), fur3 = hex("#DE9552"),
	bone = hex("#F0E4C8"), bone2 = hex("#D8C8A2"),
	wood = hex("#8C5F3B"), wood2 = hex("#68432A"),
	hide = hex("#CF9C66"), hide2 = hex("#A06C40"), hide3 = hex("#EBCDA0"), strap = hex("#46291A"),
	flame = hex("#E24A00"), flame2 = hex("#F27C00"), flame3 = hex("#FFC23A"),
	stone = hex("#7D95AE"), pine = hex("#2C6158"), pine2 = hex("#3A776A"), trunk = hex("#4A3426"),
	dark = hex("#20150F"),
}
local WARM = hex("#FFB066")
local COLD = hex("#9FE2FF")
local SNOW = { material = "Snow" }
local ICE = { material = "Ice" }
local WOOD = { material = "Wood" }
local FUR = { material = "Leather" }

---------------------------------------------------------------------------
-- Helfer
---------------------------------------------------------------------------

--- Schneehügel: flacher, weicher Buckel (Kugel-Mesh), Mitte auf Bodenhöhe y.
local function mound(k: any, ctx: any, x: number, y: number, z: number, sx: number, sy: number, sz: number, yaw: number, color: Color3)
	local p = k.part(ctx, "SnowMound", CF(x, y, z) * ANG(0, yaw, 0), V3(sx, sy, sz), color)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

--- Gebogenes Horn (Bezier p0..p3) aus n Zylindern, Durchmesser d0 nach d1.
local function horn(k: any, ctx: any, name: string, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: number, d0: number, d1: number, color: Color3, opts: any?)
	local function at(t: number): Vector3
		local u = 1 - t
		return p0 * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + p3 * (t * t * t)
	end
	for i = 0, n - 1 do
		local a, b = at(i / n), at((i + 1) / n)
		local d = d0 + (d1 - d0) * (i / math.max(n - 1, 1))
		k.rod(ctx, name, a, b + (b - a).Unit * d * 0.22, d, color, opts)
	end
	return at
end

--- Eisscholle: Säule mit schräger Spitze, unten im Boden.
local function shard(k: any, ctx: any, cf: CFrame, w: number, h: number, d: number, color: Color3, tip: Color3, flip: boolean?)
	k.part(ctx, "IceShard", cf * CF(0, h / 2, 0), V3(w, h, d), color, ICE)
	k.part(ctx, "IceShardTip", cf * CF(0, h + w * 0.4, 0) * ANG(0, if flip then rad(90) else rad(-90), 0), V3(d, w * 0.8, w), tip, { material = "Ice", shape = "Wedge" })
	if w > 15 then
		-- heller Lichtstreif auf der Vorderseite (lokal -Z)
		local L = math.min(h * 0.5, w * 1.5)
		for i, s in { 0.13, 0.05 } do
			k.part(ctx, "ShardGlare", cf * CF(w * (0.02 + i * 0.11), h * 0.62, -d / 2 - 0.06) * ANG(0, 0, rad(-22)), V3(w * s, L, 0.12), hex("#EAF8FF"), { transparency = 0.7 })
		end
	end
end

--- Flamme aus Neon-Pyramiden: aussen vier dunkelorange Zungen, innen eine helle. Rückgabe: Kern (für das Licht).
local function flame(k: any, ctx: any, x: number, y: number, z: number, s: number)
	local neon = { material = "Neon" }
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + 0.4
		local h = s * ({ 1.5, 1.15, 1.7, 1.3 })[i + 1]
		local cf = CF(x + math.cos(a) * s * 0.3, y, z + math.sin(a) * s * 0.3) * ANG(0, -a, 0) * ANG(0, 0, rad(if i % 2 == 0 then -9 else 5))
		k.pyramid(ctx, "Flame", cf, s * 0.72, h, if i % 2 == 0 then C.flame else C.flame2, neon)
	end
	k.pyramid(ctx, "Flame", CF(x, y + s * 0.1, z) * ANG(0, rad(45), rad(4)), s * 0.8, s * 2.5, C.flame2, neon)
	k.pyramid(ctx, "Flame", CF(x, y + s * 0.5, z) * ANG(0, rad(15), rad(-5)), s * 0.62, s * 1.7, C.flame3, neon)
	return k.part(ctx, "Flame", CF(x, y + s * 0.3, z) * ANG(0, rad(20), 0), V3(s * 0.8, s * 0.6, s * 0.8), C.flame, neon)
end

--- Knochen-Fackel: drei gekreuzte Knochen, Schale, Flamme.
local function torch(k: any, ctx: any, x: number, y: number, z: number, h: number, range: number?)
	local r = h * 0.2
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2 + 0.5
		local dir = V3(math.cos(a), 0, math.sin(a))
		k.rod(ctx, "TorchBone", V3(x, y, z) + dir * r, V3(x, y + h, z) - dir * r * 0.55, h * 0.075, if i == 0 then C.bone2 else C.bone)
	end
	k.disc(ctx, "TorchStrap", x, z, h * 0.16, y + h * 0.58, y + h * 0.7, C.strap)
	k.disc(ctx, "TorchBowl", x, z, h * 0.36, y + h * 0.93, y + h * 1.05, C.strap)
	local f = flame(k, ctx, x, y + h * 1.05, z, h * 0.22)
	if range then
		k.light(f, WARM, range, 1.6)
	end
end

--[[
	Wollmammut aus Klötzen. cf = Boden unter dem Bauch, lokal +X = vorne, S = Studs je Einheit (etwa 11 Einheiten hoch,
	16 lang mit Stosszähnen). pal: fur, fur2, fur3, bone, eye. sides: 1 = nur Seite +Z ausgearbeitet, 2 = beide.
]]
local function mammoth(k: any, ctx: any, cf: CFrame, S: number, pal: any, opts: any, sides: number)
	local m = k.M.Blocks.sub(ctx, nil, cf)
	local function b(name: string, x: number, y: number, z: number, sx: number, sy: number, sz: number, col: Color3, rz: number?, rx: number?)
		k.part(m, name, CF(x * S, y * S, z * S) * ANG(rx or 0, 0, rz or 0), V3(sx, sy, sz) * S, col, opts)
	end
	b("MammothBody", -0.5, 5.3, 0, 6.6, 4.2, 3.8, pal.fur)
	b("MammothShoulder", 1.5, 7, 0, 3.7, 3.8, 3.5, pal.fur, -0.12)
	b("MammothHump", 1.1, 8.9, 0, 2.6, 1.3, 2.5, pal.fur2, 0.12)
	b("MammothBack", -1.5, 7.5, 0, 4.6, 1.6, 3, pal.fur2, 0.26)
	b("MammothRump", -3.4, 5.2, 0, 2.7, 3.8, 3.4, pal.fur, 0.22)
	for side = 1, sides do
		local s = if side == 1 then 1 else -1
		-- Fell-Lagen: unten lange Zotteln, darüber eine hellere Lage
		for i = 0, 5 do
			local L = ({ 2, 2.6, 3, 2.5, 2.9, 2.3 })[i + 1]
			b("MammothFringe", -3.4 + i * 1.12, 4.1 - L / 2, s * 1.95, 1.16, L, 0.5, if i % 2 == 0 then pal.fur2 else pal.fur, 0, s * -0.06)
		end
		for i = 0, 4 do
			local L = ({ 2.2, 2.7, 2.3, 3, 2.6 })[i + 1]
			b("MammothCoat", -2.9 + i * 1.25, 6.2 - L / 2 + i * 0.18, s * 2, 1.28, L, 0.4, if i % 2 == 0 then pal.fur3 else pal.fur)
		end
		b("MammothEar", 3.3, 7.7, s * 1.65, 1.4, 2, 0.4, pal.fur2, 0.15, s * 0.15)
		b("MammothEye", 5.15, 8, s * 1.38, 0.42, 0.42, 0.2, pal.eye)
	end
	for _, l in { { 1.9, 1 }, { 1.9, -1 }, { -3, 1 }, { -3, -1 } } do
		b("MammothLeg", l[1], 1.9, l[2] * 1.05, 1.5, 3.8, 1.5, if l[2] > 0 then pal.fur else pal.fur2)
		b("MammothFoot", l[1] + 0.12, 0.35, l[2] * 1.05, 1.85, 0.7, 1.8, pal.fur2)
		b("MammothToe", l[1] + 1.06, 0.3, l[2] * 1.05, 0.2, 0.45, 1.3, pal.bone)
	end
	b("MammothHead", 4.3, 7.5, 0, 2.8, 3.3, 2.6, pal.fur, -0.08)
	b("MammothDome", 4.1, 9.3, 0, 2.2, 1.2, 2.1, pal.fur, -0.08)
	b("MammothTuft", 3.8, 10.1, 0, 1.5, 0.9, 1.5, pal.fur2, 0.15)
	b("MammothCheek", 4.2, 5.7, 0, 1.9, 1.2, 2.3, pal.fur2)
	horn(k, m, "MammothTrunk", V3(5.4, 7.2, 0) * S, V3(7.6, 6, 0) * S, V3(5.4, 2.6, 0) * S, V3(7.9, 1.4, 0) * S, 6, 1.5 * S, 0.7 * S, pal.fur, opts)
	for s = -1, 1, 2 do
		horn(k, m, "MammothTusk", V3(5.2, 6.3, s * 0.9) * S, V3(7.4, 2, s * 2) * S, V3(12.4, 2.8, s * 2) * S, V3(10.9, 8, s * 0.6) * S, 7, 1 * S, 0.34 * S, pal.bone)
	end
	k.rod(m, "MammothTail", V3(-4.5, 6.2, 0) * S, V3(-5.3, 3.4, 0) * S, 0.5 * S, pal.fur2, opts)
end

--- Fell-Zelt (Pyramide) mit Stangen, Bändern, dunklem Eingang (Seite lokal +Z) und Stosszähnen am Eingang.
local function tipi(k: any, ctx: any, cf: CFrame, w: number, h: number, solid: boolean)
	local m = k.M.Blocks.sub(ctx, nil, cf)
	k.pyramid(m, "TentHide", CF(0, 0, 0), w, h, C.hide, { material = "Leather", collide = solid })
	for _, t in { 0.06, 0.5 } do
		local tw = w * (1 - t - 0.05) + 0.5
		k.part(m, "TentBand", CF(0, h * t + h * 0.025, 0), V3(tw, h * 0.05, tw), if t < 0.2 then C.hide2 else C.hide3, FUR)
	end
	for i = 0, 3 do
		local a = rad(45 + i * 90)
		local dir = V3(math.cos(a), 0, math.sin(a)) * w * 0.7
		k.rod(m, "TentPole", dir * 0.22 + V3(0, h * 0.78, 0), V3(0, h * 1.02, 0) - dir * 0.2 + V3(0, h * 0.16, 0), w * 0.035, C.wood2, WOOD)
	end
	local tilt = math.atan2(w / 2, h)
	local face = CF(0, 0, w / 2) * ANG(-tilt, 0, 0)
	k.part(m, "TentDoor", face * CF(0, h * 0.2, 0), V3(w * 0.26, h * 0.4, 0.5), C.dark)
	k.part(m, "TentFlap", face * CF(w * 0.17, h * 0.2, 0.2) * ANG(0, rad(-25), 0), V3(w * 0.12, h * 0.42, 0.4), C.hide3, FUR)
	for s = -1, 1, 2 do
		horn(k, m, "TentTusk", V3(s * w * 0.27, 0, w * 0.56), V3(s * w * 0.4, h * 0.26, w * 0.6), V3(s * w * 0.24, h * 0.46, w * 0.5), V3(s * w * 0.03, h * 0.5, w * 0.38), 4, w * 0.055, w * 0.022, C.bone)
	end
end

--- Lagerfeuer: Steinring, Scheite, Klotz-Flamme, Licht.
local function campfire(k: any, ctx: any, x: number, y: number, z: number, s: number, range: number)
	k.disc(ctx, "FireAsh", x, z, s * 3, y, y + 0.12, hex("#4A4745"))
	for i = 0, 6 do
		local a = i / 7 * math.pi * 2
		k.part(ctx, "FireStone", CF(x + math.cos(a) * s * 1.5, y + s * 0.2, z + math.sin(a) * s * 1.5) * ANG(0.15, -a, 0.1), V3(s * 0.6, s * 0.55, s * 0.95), k.tone(C.stone, (i % 3) * 0.08 - 0.1), { material = "Slate" })
	end
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2 + 0.3
		local dir = V3(math.cos(a), 0, math.sin(a))
		k.rod(ctx, "FireLog", V3(x, y + 0.25, z) + dir * s * 1.05, V3(x, y + s * 0.95, z) - dir * s * 0.15, s * 0.34, C.wood2, WOOD)
	end
	local f = flame(k, ctx, x, y + s * 0.4, z, s * 0.95)
	k.light(f, WARM, range, 1.8)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Embers"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(hex("#FFC060"), hex("#FF6A20"))
	e.LightEmission = 1
	e.Rate = 5
	e.Lifetime = NumberRange.new(1.4, 2.4)
	e.Speed = NumberRange.new(3, 6)
	e.SpreadAngle = Vector2.new(18, 18)
	e.Size = NumberSequence.new(0.35, 0.05)
	e.Parent = f
end

--- Voxel-Baum aus ServerStorage.MapModels.Trees (Höhe h, Stammfuss auf y). Fehlt die Vorlage, entsteht nichts.
local function tree(ctx: any, model: string, x: number, y: number, z: number, h: number, yaw: number, solid: boolean?)
	local maps = game:GetService("ServerStorage"):FindFirstChild("MapModels")
	local library = maps and maps:FindFirstChild("Trees")
	local template = library and library:FindFirstChild(model)
	if template == nil or not template:IsA("Model") then
		return
	end
	local copy = template:Clone()
	copy:ScaleTo(copy:GetScale() * h / copy:GetExtentsSize().Y)
	copy:PivotTo(ctx.origin * CF(x, y, z) * ANG(0, yaw, 0))
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			ctx.counter.n += 1
		end
	end
	if solid then -- 22.12.2026 (Wunsch des Nutzers): nicht mehr durchlaufen
		local wall = Instance.new("Part")
		wall.Name = "BaumKollision"
		wall.Anchored, wall.CanTouch, wall.CanQuery, wall.CastShadow = true, false, false, false
		wall.Transparency = 1
		wall.Size = V3(h * 0.24, h * 0.7, h * 0.24)
		wall.CFrame = ctx.origin * CF(x, y + h * 0.35, z) * ANG(0, yaw, 0)
		wall.Parent = copy
		ctx.counter.n += 1
	end
	copy.Parent = ctx.parent
end

---------------------------------------------------------------------------
-- Flächen: Risse, Umrisse, Höhlenmalerei, Polarlicht
---------------------------------------------------------------------------

--- Unterordner, den MapService/ZFix auslässt: Höhen sind hier schon von Hand gestaffelt (ZFix würde die dunkle
--- Riss-Kante über das Leuchten heben) und der Server-Start bleibt schneller.
local function layered(k: any, ctx: any, name: string): any
	local folder = Instance.new("Folder")
	folder.Name = name
	folder:SetAttribute("ZFixSkip", true)
	folder.Parent = ctx.parent
	return k.M.Blocks.sub(ctx, folder)
end

--- Flacher Streifen von p nach q (y egal), Breite w, Höhe y0..y1.
local function flat(k: any, ctx: any, name: string, p: Vector3, q: Vector3, w: number, y0: number, y1: number, color: Color3, opts: any?)
	local a, b = V3(p.X, (y0 + y1) / 2, p.Z), V3(q.X, (y0 + y1) / 2, q.Z)
	local len = (b - a).Magnitude
	if len > 0.05 then
		k.part(ctx, name, CFrame.lookAt((a + b) / 2, b), V3(w, y1 - y0, len + w * 0.55), color, opts)
	end
end

--- Leuchten im Eis: 0 = tiefblau, 1 = fast weiss. Neon wirkt heller als der Farbwert.
local CHILL = { hex("#0B3F7A"), hex("#0E6DB4"), hex("#1C9FDC"), hex("#62D2F5"), hex("#CFF6FF") }
local function chill(t: number): Color3
	local f = math.clamp(t, 0, 1) * (#CHILL - 1)
	local i = math.min(math.floor(f), #CHILL - 2)
	return CHILL[i + 1]:Lerp(CHILL[i + 2], f - i)
end

--- Riss im Eis entlang pts: dunkle Kante, leuchtende Spalte, heller Kern. w0, w1 = Breite, t0, t1 = Helligkeit (Anfang, Ende).
local function crack(k: any, ctx: any, pts: { Vector3 }, y: number, w0: number, w1: number, t0: number, t1: number)
	local n = #pts - 1
	for i = 1, n do
		local f = (i - 0.5) / n
		local w, t = w0 + (w1 - w0) * f, t0 + (t1 - t0) * f
		flat(k, ctx, "LakeCrackEdge", pts[i], pts[i + 1], w * 1.9 + 0.5, y - 0.1, y, hex("#123A5C"))
		flat(k, ctx, "LakeCrackGlow", pts[i], pts[i + 1], w, y - 0.04, y + 0.06, chill(t), { material = "Neon" })
		if t > 0.45 then
			flat(k, ctx, "LakeCrackCore", pts[i], pts[i + 1], w * 0.34, y + 0.02, y + 0.12, chill(t + 0.4), { material = "Neon" })
		end
	end
end

--- Beliebiger Umriss (auch mit Einbuchtungen) als Platte y0..y1: in Dreiecke zerlegt (Ohren abschneiden).
local function outline(k: any, ctx: any, name: string, pts: { Vector3 }, y0: number, y1: number, color: Color3, opts: any?)
	local function cross(a: Vector3, b: Vector3, c: Vector3): number
		return (b.X - a.X) * (c.Z - a.Z) - (b.Z - a.Z) * (c.X - a.X)
	end
	local list = table.clone(pts)
	local area = 0
	for i, p in list do
		local q = list[i % #list + 1]
		area += p.X * q.Z - q.X * p.Z
	end
	local sign = if area > 0 then 1 else -1
	while #list > 3 do
		local cut = false
		for i = 1, #list do
			local a, b, c = list[(i - 2) % #list + 1], list[i], list[i % #list + 1]
			if cross(a, b, c) * sign > 1e-4 then
				local ear = true
				for _, p in list do
					if p ~= a and p ~= b and p ~= c and cross(a, b, p) * sign >= 0 and cross(b, c, p) * sign >= 0 and cross(c, a, p) * sign >= 0 then
						ear = false
						break
					end
				end
				if ear then
					k.tri(ctx, name, a, b, c, y0, y1, color, opts)
					table.remove(list, i)
					cut = true
					break
				end
			end
		end
		if not cut then
			return
		end
	end
	k.tri(ctx, name, list[1], list[2], list[3], y0, y1, color, opts)
end

--- Schneefahne auf dem Eis: langer, gezackter Streifen (Länge L, Breite w), Oberkante y.
local function streak(k: any, ctx: any, x: number, z: number, y: number, L: number, w: number, yaw: number, seed: number)
	local cf = CF(x, 0, z) * ANG(0, yaw, 0)
	local pts = { (cf * CF(-L / 2, 0, 0)).Position }
	for i = 1, 4 do
		local u = -0.5 + i * 0.2
		table.insert(pts, (cf * CF(u * L, 0, w * (0.28 + 0.24 * math.sin(i * 2.4 + seed)))).Position)
	end
	table.insert(pts, (cf * CF(L / 2, 0, w * 0.1)).Position)
	for i = 4, 1, -1 do
		local u = -0.5 + i * 0.2
		table.insert(pts, (cf * CF(u * L, 0, -w * (0.28 + 0.24 * math.sin(i * 1.9 + seed * 2)))).Position)
	end
	outline(k, ctx, "SnowStreak", pts, y - 0.3, y, hex("#9CC6DF"))
end

--- Mal-Rahmen auf einer Wandfläche: cf = Mitte der Unterkante, Blick (LookVector) zum Betrachter.
--- Danach gilt: lokal X = rechts für den Betrachter, -Z = oben, +Y = zum Betrachter.
local function canvas(k: any, ctx: any, cf: CFrame): any
	return k.M.Blocks.sub(ctx, nil, CFrame.fromMatrix(cf.Position, -cf.RightVector, cf.LookVector))
end

local PAINT = { red = hex("#7E2C16"), black = hex("#2C1D18"), ochre = hex("#C2601C"), white = hex("#F3E6CB"), brown = hex("#562413") }

--- Umrisse der Höhlenmalerei, Blick nach rechts, Füsse auf 0.
local FIGURES = {
	mammoth = {
		{ 0.3, 0 }, { 1.6, 0 }, { 1.8, 1.6 }, { 2.4, 2.2 }, { 4.6, 2 }, { 5, 1.4 }, { 5, 0 }, { 6.3, 0 }, { 6.4, 1.9 }, { 6.9, 2.6 }, { 7.4, 2 },
		{ 7.7, 0.8 }, { 8.4, 0.3 }, { 8.8, 0.6 }, { 8.3, 1.1 }, { 8.1, 2.6 }, { 8.3, 4 }, { 8, 5.3 }, { 7.3, 6.4 }, { 6.6, 6.4 }, { 6.1, 5.7 },
		{ 5, 6.4 }, { 3.8, 6.2 }, { 1.6, 5 }, { 0.5, 3.9 }, { 0, 2.4 },
	},
	bison = {
		{ 0.2, 0 }, { 1, 0 }, { 1.2, 1.6 }, { 1.8, 2.1 }, { 4.2, 1.7 }, { 4.5, 1.2 }, { 4.5, 0 }, { 5.3, 0 }, { 5.5, 1.6 }, { 6.2, 1.3 }, { 6.9, 1.1 },
		{ 7.6, 0.9 }, { 8, 1.5 }, { 7.9, 2.6 }, { 7.4, 3.3 }, { 6.8, 4 }, { 5.8, 4.9 }, { 4.6, 4.8 }, { 3.2, 3.7 }, { 1.2, 3.4 }, { 0.3, 2.7 },
	},
	deer = {
		{ 0.3, 0 }, { 0.8, 0 }, { 1.1, 1.7 }, { 1.5, 2.2 }, { 3.7, 2.1 }, { 4, 1.4 }, { 4.1, 0 }, { 4.6, 0 }, { 4.7, 1.8 }, { 5.1, 3 }, { 5.7, 4.2 },
		{ 6.6, 4.1 }, { 6.7, 4.6 }, { 5.9, 5.2 }, { 5.3, 5.2 }, { 4.6, 4.2 }, { 3.9, 3.4 }, { 1.2, 3.5 }, { 0.4, 3 }, { 0.5, 2 },
	},
	rex = {
		{ 0, 4.5 }, { 2.2, 4.8 }, { 3.8, 5 }, { 5.2, 5.4 }, { 6.2, 6.1 }, { 6.8, 7 }, { 8.2, 7.3 }, { 9.6, 6.8 }, { 9.7, 6.2 }, { 8.2, 5.9 }, { 9.3, 5.4 },
		{ 8.9, 5 }, { 7.6, 5 }, { 7, 4.4 }, { 6.9, 3.7 }, { 7.6, 3.2 }, { 7.4, 2.8 }, { 6.6, 3.1 }, { 6.2, 2.5 }, { 6, 1.7 }, { 6.5, 0.9 }, { 6.5, 0.4 },
		{ 7.2, 0 }, { 5.7, 0 }, { 5.7, 0.9 }, { 5, 1.6 }, { 4.5, 1.9 }, { 4.2, 1 }, { 4.2, 0.4 }, { 4.8, 0 }, { 3.2, 0 }, { 3.4, 0.9 }, { 3.5, 2.2 },
		{ 3.3, 3.1 }, { 1.8, 3.8 },
	},
}
local FIGURE_WIDTH = { mammoth = 8.8, bison = 8, deer = 6.7, rex = 9.7 }

--- Tier malen: u, v = linke untere Ecke, s = Massstab, dir = 1 Blick rechts, -1 Blick links.
local function beast(k: any, c: any, kind: string, u: number, v: number, s: number, dir: number, color: Color3)
	local w = FIGURE_WIDTH[kind]
	local function P(x: number, y: number): Vector3
		return V3(u + (if dir > 0 then x else w - x) * s, 0, -(v + y * s))
	end
	local pts = {}
	for i, p in FIGURES[kind] do
		pts[i] = P(p[1], p[2])
	end
	outline(k, c, "PaintBeast", pts, 0, 0.14, color)
	local function curve(list: { { number } }, w0: number, w1: number, col: Color3)
		for i = 1, #list - 1 do
			local f = (i - 1) / math.max(#list - 2, 1)
			flat(k, c, "PaintLine", P(list[i][1], list[i][2]), P(list[i + 1][1], list[i + 1][2]), (w0 + (w1 - w0) * f) * s, 0.1, 0.24, col)
		end
	end
	local function eye(x: number, y: number, d: number)
		local p = P(x, y)
		k.disc(c, "PaintEye", p.X, p.Z, d * s, 0.1, 0.24, PAINT.white)
	end
	if kind == "mammoth" then
		curve({ { 7.9, 2.9 }, { 8.9, 1.7 }, { 10.2, 1.7 }, { 11, 2.7 }, { 10.9, 4 } }, 0.5, 0.26, PAINT.white)
		eye(7.5, 4.6, 0.36)
		for i = 0, 4 do
			curve({ { 2.1 + i * 0.75, 2.5 }, { 2 + i * 0.75, 1.5 } }, 0.3, 0.3, color)
			curve({ { 2 + i * 0.9, 4.6 + i * 0.16 }, { 2.3 + i * 0.9, 3.4 } }, 0.16, 0.16, PAINT.ochre)
		end
	elseif kind == "bison" then
		curve({ { 7.1, 3.4 }, { 8, 3.7 }, { 8.1, 4.5 } }, 0.34, 0.2, PAINT.black)
		curve({ { 0.4, 2.7 }, { -0.4, 1.4 } }, 0.2, 0.2, color)
		eye(7, 2.6, 0.3)
	elseif kind == "deer" then
		curve({ { 5.5, 5 }, { 4.9, 6.3 }, { 5.5, 7.8 } }, 0.22, 0.18, PAINT.black)
		curve({ { 5.8, 5 }, { 6.5, 6.2 }, { 6.6, 7.6 } }, 0.22, 0.18, PAINT.black)
		curve({ { 4.95, 6.3 }, { 4, 6.9 } }, 0.18, 0.16, PAINT.black)
		curve({ { 6.5, 6.2 }, { 7.4, 6.7 } }, 0.18, 0.16, PAINT.black)
	else
		eye(8, 6.7, 0.34)
		for i = 0, 5 do
			curve({ { 1.4 + i * 0.8, 4.5 + i * 0.08 }, { 1.7 + i * 0.8, 3.9 + i * 0.02 } }, 0.2, 0.2, PAINT.ochre)
		end
	end
end

--- Jäger als Strichfigur mit erhobenem Speer.
local function hunter(k: any, c: any, u: number, v: number, s: number, dir: number, color: Color3)
	local function L(x0: number, y0: number, x1: number, y1: number, w: number, col: Color3?)
		flat(k, c, "PaintHunter", V3(u + x0 * s * dir, 0, -(v + y0 * s)), V3(u + x1 * s * dir, 0, -(v + y1 * s)), w * s, 0, 0.14, col or color)
	end
	L(0, 1.5, 0.25, 2.9, 0.55)
	L(0, 1.5, -0.75, 0.7, 0.3)
	L(-0.75, 0.7, -0.9, 0, 0.26)
	L(0, 1.5, 0.7, 0.85, 0.3)
	L(0.7, 0.85, 0.75, 0, 0.26)
	L(0.2, 2.75, -0.6, 3.2, 0.24)
	L(-0.6, 3.2, -0.7, 4, 0.22)
	L(0.25, 2.7, 1.1, 2.6, 0.24)
	k.disc(c, "PaintHunter", u + 0.35 * s * dir, -(v + 3.65 * s), 0.9 * s, 0, 0.14, color)
	flat(k, c, "PaintSpear", V3(u - 2.1 * s * dir, 0, -(v + 3.5 * s)), V3(u + 1.9 * s * dir, 0, -(v + 4.6 * s)), 0.15 * s, 0.1, 0.24, PAINT.black)
	local tip = V3(u + 1.9 * s * dir, 0, -(v + 4.6 * s))
	k.tri(c, "PaintSpear", tip + V3(0.75 * dir, 0, -0.2) * s, tip + V3(-0.05 * dir, 0, -0.28) * s, tip + V3(0.08 * dir, 0, 0.26) * s, 0.1, 0.24, PAINT.white)
end

--- Handabdruck: aufgesprühter Farbkreis, Hand in der Steinfarbe.
local function handprint(k: any, c: any, u: number, v: number, s: number, tilt: number, spray: Color3, stone: Color3)
	k.disc(c, "PaintSpray", u, -v, 4.2 * s, 0, 0.12, spray)
	k.disc(c, "PaintSpray", u + 0.7 * s, -(v + 0.9 * s), 3.7 * s, 0, 0.06, spray)
	local function at(x: number, y: number): Vector3
		return V3(u + (x * math.cos(tilt) - y * math.sin(tilt)) * s, 0, -(v + (x * math.sin(tilt) + y * math.cos(tilt)) * s))
	end
	flat(k, c, "PaintHand", at(0, -1.1), at(0, 0), 1.35 * s, 0.1, 0.2, stone)
	for i, f in { { -0.55, 1.35 }, { -0.18, 1.75 }, { 0.2, 1.65 }, { 0.56, 1.2 } } do
		flat(k, c, "PaintHand", at(f[1] * 0.9, -0.1), at(f[1] * 1.35, f[2]), 0.3 * s, 0.1, 0.2, stone)
	end
	flat(k, c, "PaintHand", at(-0.4, -0.8), at(-1.35, 0.15), 0.32 * s, 0.1, 0.2, stone)
end

--- Sonne als Spirale mit Strahlen.
local function sunSpiral(k: any, c: any, u: number, v: number, r: number, color: Color3)
	local last: Vector3? = nil
	for i = 0, 22 do
		local a, q = i * 0.58, r * (0.1 + 0.62 * i / 22)
		local p = V3(u + math.cos(a) * q, 0, -v + math.sin(a) * q)
		if last then
			flat(k, c, "PaintSun", last, p, r * 0.13, 0, 0.14, color)
		end
		last = p
	end
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		local d = V3(math.cos(a), 0, math.sin(a))
		flat(k, c, "PaintSun", V3(u, 0, -v) + d * r * 0.9, V3(u, 0, -v) + d * r * 1.22, r * 0.14, 0, 0.14, color)
	end
end

--- Steintafel auf einer Mal-Fläche: Umriss in { x, Höhe }, Rand dunkler, vorne bei y 0, Dicke nach hinten.
local function slab(k: any, c: any, pts: { { number } }, thick: number, color: Color3)
	local face, rim = {}, {}
	local mx, my = 0, 0
	for _, p in pts do
		mx += p[1] / #pts
		my += p[2] / #pts
	end
	for i, p in pts do
		face[i] = V3(p[1], 0, -p[2])
		rim[i] = V3(mx + (p[1] - mx) * 1.05, 0, -(my + (p[2] - my) * 1.05))
	end
	local o = { material = "Sandstone", shadow = true }
	outline(k, c, "StoneTablet", face, -thick, 0, color, o)
	outline(k, c, "StoneTabletRim", rim, -thick - 0.4, -thick * 0.45, k.tone(color, -0.24), o)
	-- Schnee auf den oberen Kanten
	local top = 0
	for _, p in pts do
		top = math.max(top, p[2])
	end
	for i, p in pts do
		local q = pts[i % #pts + 1]
		if p[2] > top * 0.66 and q[2] > top * 0.66 and math.abs(p[1] - q[1]) > math.abs(p[2] - q[2]) then
			flat(k, c, "TabletSnow", V3(p[1] * 1.02, 0, -p[2] - 0.7), V3(q[1] * 1.02, 0, -q[2] - 0.7), 2, -thick - 0.9, 0.45 + (i % 2) * 0.12, if i % 2 == 0 then C.snow else C.snow2, SNOW)
		end
	end
end

--- Polarlicht: senkrechte Lichtbänder nebeneinander entlang a..b (Bogen nach hinten um bow), oben und unten weich.
local function aurora(k: any, ctx: any, a: Vector3, b: Vector3, bow: Vector3, n: number, height: number, alpha: number)
	local step = (b - a).Magnitude / n
	for i = 0, n - 1 do
		local t = (i + 0.5) / n
		local wave = math.sin(i * 0.9) * 0.5 + math.sin(i * 2.3 + 1) * 0.5
		local p = a:Lerp(b, t) + bow * (4 * t * (1 - t)) + V3(0, wave * height * 0.12, 0)
		local h = height * (0.78 + 0.22 * math.sin(i * 1.7 + 0.6))
		local m = k.M.Blocks.marker(ctx, "AuroraAnchor", CF(p))
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Name, a1.Name = "Unten", "Oben"
		a1.Position = V3(0, h, 0)
		a0.Parent, a1.Parent = m, m
		local beam = Instance.new("Beam")
		beam.Name = "Aurora"
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.FaceCamera = true
		beam.Segments = 8
		beam.CurveSize0, beam.CurveSize1 = 0, 0
		beam.Width0, beam.Width1 = step * 1.12, step * 1.3
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, hex("#2CFF8C")), ColorSequenceKeypoint.new(0.45, hex("#1FD896")), ColorSequenceKeypoint.new(1, hex("#8A3CFF")),
		})
		local low = 1 - alpha * (0.72 + 0.28 * math.sin(i * 1.3)) * math.sin(t * math.pi) -- an den Enden ausgeblendet
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.16, low), NumberSequenceKeypoint.new(0.5, 1 - (1 - low) * 0.6), NumberSequenceKeypoint.new(1, 1),
		})
		beam.Parent = m
	end
end

---------------------------------------------------------------------------
-- Jägerlager
---------------------------------------------------------------------------

--- Trockengestell: zwei Astgabeln, Stange, Fische und Fellstreifen. cf = Boden Mitte, Stange lokal X, Länge L, Höhe h.
local function dryingRack(k: any, ctx: any, cf: CFrame, L: number, h: number)
	local m = k.M.Blocks.sub(ctx, nil, cf)
	for s = -1, 1, 2 do
		for d = -1, 1, 2 do
			k.rod(m, "RackPost", V3(s * L / 2, -0.4, d * h * 0.3), V3(s * L / 2, h * 1.12, -d * h * 0.05), h * 0.065, C.wood2, WOOD)
		end
	end
	k.rod(m, "RackBar", V3(-L * 0.6, h, 0), V3(L * 0.6, h, 0), h * 0.06, C.wood, WOOD)
	for i = 0, 4 do
		local x = (-0.4 + i * 0.2) * L
		if i % 2 == 0 then
			-- Fisch, Kopf nach unten
			k.part(m, "RackFish", CF(x, h * 0.68, 0) * ANG(0, 0, rad(45)), V3(h * 0.16, h * 0.16, h * 0.09), hex("#8FA9BE"))
			k.part(m, "RackFish", CF(x, h * 0.6, 0), V3(h * 0.13, h * 0.26, h * 0.11), hex("#A9C2D4"))
			k.part(m, "RackFish", CF(x, h * 0.84, 0), V3(h * 0.05, h * 0.3, h * 0.05), C.strap)
		else
			k.part(m, "RackHide", CF(x, h * 0.72, 0), V3(L * 0.15, h * 0.54, h * 0.05), if i == 1 then C.hide2 else C.hide3, FUR)
		end
	end
end

--- Speere, im Dreibein aneinander gelehnt.
local function spears(k: any, ctx: any, x: number, y: number, z: number, h: number)
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + 0.5
		local dir = V3(math.cos(a), 0, math.sin(a)) * h * 0.2
		local foot, top = V3(x, y, z) + dir, V3(x, y + h, z) - dir * 0.35
		k.rod(ctx, "SpearShaft", foot, top, h * 0.035, C.wood, WOOD)
		local cf = CFrame.lookAt(top, top + (top - foot)) * ANG(rad(-90), 0, 0)
		k.pyramid(ctx, "SpearTip", cf, h * 0.08, h * 0.16, hex("#4A5868"), { material = "Slate" })
		k.part(ctx, "SpearTie", cf * CF(0, -h * 0.03, 0), V3(h * 0.055, h * 0.07, h * 0.055), C.hide3)
	end
	k.disc(ctx, "SpearStrap", x, z, h * 0.13, y + h * 0.7, y + h * 0.75, C.strap)
end

--- Bratspiess über dem Feuer (Mitte x, z; s wie campfire).
local function spit(k: any, ctx: any, x: number, y: number, z: number, s: number, yaw: number)
	local m = k.M.Blocks.sub(ctx, nil, CF(x, y, z) * ANG(0, yaw, 0))
	for e = -1, 1, 2 do
		for d = -1, 1, 2 do
			k.rod(m, "SpitPost", V3(e * s * 2.1, -0.3, d * s * 0.7), V3(e * s * 2.1, s * 2.9, -d * s * 0.2), s * 0.18, C.wood2, WOOD)
		end
	end
	k.rod(m, "SpitBar", V3(-s * 2.5, s * 2.5, 0), V3(s * 2.5, s * 2.5, 0), s * 0.16, C.wood, WOOD)
	k.part(m, "SpitMeat", CF(0, s * 2.5, 0) * ANG(rad(20), 0, 0), V3(s * 1.7, s * 0.95, s * 0.95), hex("#9A4A2C"))
	k.part(m, "SpitMeat", CF(s * 0.3, s * 2.5, 0) * ANG(rad(65), 0, 0), V3(s * 1.2, s * 1.05, s * 0.9), hex("#B4603A"))
	for e = -1, 1, 2 do
		k.part(m, "SpitBone", CF(e * s * 1.15, s * 2.5, 0), V3(s * 0.6, s * 0.34, s * 0.34), C.bone)
	end
end

--- Schneefall aus einer unsichtbaren Platte (Mitte x, y, z; Breite sx, Tiefe sz).
local function snowfall(k: any, ctx: any, x: number, y: number, z: number, sx: number, sz: number, life: number)
	local p = k.M.Blocks.marker(ctx, "SnowEmitter", CF(x, y, z))
	p.Size = V3(sx, 1, sz)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Snowfall"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.new(1, 1, 1))
	e.LightEmission = 0.25
	e.LightInfluence = 0.4
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Rate = 8
	e.Lifetime = NumberRange.new(life * 0.85, life)
	e.Speed = NumberRange.new(4, 7)
	e.SpreadAngle = Vector2.new(14, 14)
	e.RotSpeed = NumberRange.new(-40, 40)
	e.Size = NumberSequence.new(if life > 10 then 1.3 else 0.8)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.08, 0.1),
		NumberSequenceKeypoint.new(0.9, 0.1), NumberSequenceKeypoint.new(1, 1),
	})
	e.Parent = p
end

--- Feste Werte für bestehende Teile: { [Name] = { Farbe, Material?, Farbe2? } } (Farbe2 im Wechsel).
local function restyle(root: Instance?, map: any)
	if root == nil then
		return
	end
	local n: { [string]: number } = {}
	for _, p in root:GetDescendants() do
		local r = if p:IsA("BasePart") then map[p.Name] else nil
		if r then
			n[p.Name] = (n[p.Name] or 0) + 1
			local bp = p :: BasePart
			bp.Color = if r[3] and n[p.Name] % 2 == 0 then r[3] else r[1]
			if r[2] then
				bp.Material = r[2]
			end
		end
	end
end

---------------------------------------------------------------------------
-- Lobby
---------------------------------------------------------------------------

function World.lobby(k: any, ctx: any, env: any)
	local folder: Instance = env.folder
	local rng = env.rng
	local origin: CFrame = ctx.origin
	local EM = Enum.Material

	local ground = folder:FindFirstChild("Ground")
	local floor = { hex("#B4CDE2"), EM.Cobblestone }
	restyle(ground, {
		PlazaFloor = floor, PlazaFront = floor, PlazaCorner = floor, NookFloor = floor, FuserNookFloor = floor,
		Path = { hex("#9C6F48"), EM.WoodPlanks }, PathEdge = { hex("#6B462C"), EM.Wood },
		PlazaBorder = { hex("#8FCDEA"), EM.Ice },
		FieldBase = { hex("#86C4E2") }, FieldInner = { hex("#92CEE9") }, FieldCorner = { hex("#63B4DC") },
	})
	restyle(folder:FindFirstChild("Tribune"), { Forecourt = { hex("#C3D3E3"), EM.Snow } })

	-- Laternen warm
	local decor = folder:FindFirstChild("Decor")
	if decor then
		-- 22.12.2026 (Wunsch des Nutzers): die Laterne bei (-81, -21) macht dem Gruppen-Schild Platz (Config/Group)
		for _, m in decor:GetChildren() do
			local foot = if m.Name == "Lantern" then m:FindFirstChildWhichIsA("BasePart") else nil
			if foot and (origin:PointToObjectSpace(foot.Position) * V3(1, 0, 1) - V3(-81, 0, -21)).Magnitude < 4 then
				m:Destroy()
			end
		end
		for _, p in decor:GetDescendants() do
			if p:IsA("BasePart") and p.Name == "LanternHead" then
				p.Color = hex("#FFC473")
			elseif p:IsA("PointLight") then
				p.Color = WARM
			elseif p:IsA("BasePart") and (p.Name == "PlanterLeaves" or p.Name == "PlanterBush") and p.Size.X > 2 then
				local l = origin:ToObjectSpace(p.CFrame).Position
				local bush = p.Name == "PlanterBush"
				mound(k, ctx, l.X, l.Y + p.Size.Y * (if bush then 0.45 else 0.36), l.Z, p.Size.X * (if bush then 1.05 else 0.86), p.Size.Y * 0.5, p.Size.X * (if bush then 1.05 else 0.86), 0, C.snow)
			end
		end
	end

	-- Mauern: Schneekappen
	local walls = folder:FindFirstChild("Walls")
	if walls then
		for _, p in walls:GetDescendants() do
			if p:IsA("BasePart") and p.Name == "WallCap" then
				k.part(ctx, "WallSnow", origin:ToObjectSpace(p.CFrame) * CF(0, p.Size.Y / 2 + 0.25, 0), V3(p.Size.X - 0.2, 0.7, p.Size.Z + 0.35), C.snow)
			elseif p:IsA("BasePart") and p.Name == "PilasterCap" then
				local l = origin:ToObjectSpace(p.CFrame).Position
				mound(k, ctx, l.X, l.Y + 0.2, l.Z, p.Size.X * 0.98, 2.4, p.Size.Z * 0.98, 0, C.snow)
			end
		end
	end
	-- Schneewehen innen an den Mauern
	for _, d in {
		{ -86, -40, 5, 3.4, 22 }, { -85, -12, 4, 2.6, 12 }, { 86, -46, 5, 3.2, 16 }, { -70, -56, 18, 3, 5 }, { 70, -56, 18, 3, 5 },
		{ -86, 24, 4.5, 3, 14 }, { -113, 8, 5, 3, 12 }, { -113, -11, 5, 2.6, 10 }, { 84, 35, 12, 3, 6 }, { 70, 45, 5, 3.4, 18 },
	} do
		mound(k, ctx, d[1], 0, d[2], d[3] * 1.4, d[4], d[5], 0, if d[1] > 0 then C.snow2 else C.snow)
	end

	-- Tribüne: Schneekante und Eiszapfen an jeder Stufe (nicht an Treppen und Schildern)
	local tribune = folder:FindFirstChild("Tribune")
	if tribune then
		local avoid = {}
		local decks = {}
		for _, p in tribune:GetDescendants() do
			if p:IsA("BasePart") then
				if string.match(p.Name, "^Stair%d$") then
					table.insert(avoid, { p.Position, 8.5 })
				elseif p.Name == "TierSign" then
					table.insert(avoid, { p.Position, 8 })
				elseif string.match(p.Name, "^TierDeck%d$") then
					table.insert(decks, p)
				end
			end
		end
		for _, p in decks do
			local cf = origin:ToObjectSpace(p.CFrame)
			local s = if (cf * V3(0, 0, 1)).Magnitude < (cf * V3(0, 0, -1)).Magnitude then 1 else -1
			local edge = cf * CF(0, 0, s * p.Size.Z / 2)
			local world = origin * edge
			local near = false
			for _, a in avoid do
				if (a[1] - world.Position).Magnitude < a[2] then
					near = true
					break
				end
			end
			if not near then
				k.part(ctx, "TierSnow", edge * CF(0, 0.45, -s * 0.5), V3(p.Size.X + 0.2, 0.7, 1.9), C.snow)
				for i = -1, 1, 2 do
					local L = k.range(rng, 1.6, 4)
					local w = k.range(rng, 0.9, 1.5)
					k.part(ctx, "TierIcicle", edge * CF(i * p.Size.X * k.range(rng, 0.12, 0.4), -0.3 - L / 2, s * 0.25) * ANG(0, k.range(rng, 0, 3), math.pi), V3(w, L, w), C.ice, { material = "Ice", shape = "CornerWedge", transparency = 0.1 })
				end
			end
		end
	end
	-- Grotte: Schneedach, grosse Eiszapfen
	k.rect(ctx, "GrottoSnow", -23.6, 23.6, -211.5, -176.6, 73.25, 74.6, C.snow)
	for i = 0, 6 do
		local x = -20 + i * 6.6
		k.spike(ctx, "GrottoIcicle", x, 67.6, -175.6, 2.4, if i % 2 == 0 then 9 else 6, i * 0.7, C.ice, { material = "Ice", transparency = 0.1 })
	end

	-- Jägerlager Nordwest: Zelt, Feuer, Baumstämme mit Fellen
	tipi(k, ctx, CF(-72, 0, -40) * ANG(0, rad(70), 0), 15, 17, true)
	campfire(k, ctx, -53, 0.02, -34, 2.2, 26)
	spit(k, ctx, -53, 0.02, -34, 2.2, 0.9)
	dryingRack(k, ctx, CF(-62, 0, -54.5) * ANG(0, rad(8), 0), 12, 8)
	spears(k, ctx, -44, 0, -42, 9)
	for _, s in { { -53, -41.5, 0 }, { -46.8, -30, 62 } } do
		local cf = CF(s[1], 1, s[2]) * ANG(0, rad(s[3]), 0)
		k.part(ctx, "LogSeat", cf, V3(8, 2, 2), C.wood, { material = "Wood", shape = "Cylinder", collide = true })
		k.part(ctx, "LogFur", cf * CF(0.6, 0.98, 0), V3(3.4, 0.3, 2.3), C.hide3, FUR)
	end

	-- Rahmen um das Portal-Feld: Leuchtfuge und Reisszähne (wie der Mittelkreis der Arena), Wege bleiben frei
	local frame = layered(k, ctx, "Rahmen")
	for side = 0, 3 do
		local f = ANG(0, side * math.pi / 2, 0)
		local function P(x: number, z: number): Vector3
			return f * V3(x, 0, z)
		end
		for s = -1, 1, 2 do
			flat(k, frame, "FrameIce", P(s * 5.6, 28.75), P(s * 28.3, 28.75), 1.5, -0.2, 0.12, hex("#123A5C"))
			flat(k, frame, "FrameGlow", P(s * 5.9, 28.75), P(s * 28.4, 28.75), 0.6, -0.1, 0.2, chill(0.55), { material = "Neon" })
			for i = 0, 7 do
				local x = s * (7.2 + i * 2.95)
				local long = i % 2 == 0
				local half = if long then 1.15 else 0.8
				k.tri(frame, "FrameFang", P(x - half, 29.7), P(x + half, 29.7), P(x + s * 0.5, if long then 33.4 else 31.8), -0.2, 0.18, if long then C.bone else C.bone2)
			end
		end
	end

	-- Fackeln: zwei am Eier-Laden, zwei am Südweg
	for s = -1, 1, 2 do
		torch(k, ctx, s * 13.5, 0, -56, 8, 22)
		torch(k, ctx, s * 13.5, 0, 36, 8, 22)
	end

	-- bemalte Steine links und rechts vor der Tribüne
	for s = -1, 1, 2 do
		local stone = hex("#C4A071")
		local c = canvas(k, frame, CFrame.lookAt(V3(s * 42, -0.3, -55), V3(s * 14, -0.3, 0)) * ANG(rad(4), 0, 0))
		slab(k, c, { { -4.6, 0 }, { 4.6, 0 }, { 4.9, 6 }, { 4.1, 10.6 }, { 1.2, 12.4 }, { -2.6, 11.6 }, { -4.5, 8.6 } }, 1.8, stone)
		if s < 0 then
			beast(k, c, "mammoth", -3.9, 5.2, 0.72, 1, PAINT.red)
			hunter(k, c, -2, 1.1, 0.75, 1, PAINT.brown)
			hunter(k, c, 1.6, 1.1, 0.75, 1, PAINT.brown)
		else
			beast(k, c, "rex", -3.7, 4.8, 0.76, -1, PAINT.black)
			handprint(k, c, -2, 2.2, 0.62, 0.2, PAINT.ochre, stone)
			handprint(k, c, 2, 2.4, 0.62, -0.2, PAINT.red, stone)
		end
		mound(k, ctx, s * 42.4, 0, -55.6, 12, 2, 6, rad(s * -27), C.snow)
	end

	-- Schnee-Tannen neben dem Park-Portal
	for _, p in { { -110, -16, 23 }, { -110, 13.5, 20 } } do
		tree(frame, "Baum_Schnee", p[1], 0, p[2], p[3], rad(p[2] * 9), true)
	end

	aurora(k, ctx, V3(-330, 70, -290), V3(300, 70, -290), V3(0, 0, -80), 28, 150, 0.4)

	-- Mammut aus Eis (Nordost)
	k.rect(ctx, "StatuePlinth", 56, 73, -49, -39, 0, 1.6, C.stone, { material = "Slate", collide = true })
	k.rect(ctx, "StatuePlinthTop", 56.6, 72.4, -48.4, -39.6, 1.6, 2.2, C.snow2, SNOW)
	local icePal = { fur = C.ice, fur2 = C.iceMid, fur3 = C.iceTop, bone = hex("#F2FAFF"), eye = C.iceDeep }
	mammoth(k, ctx, CF(66.5, 2.2, -44) * ANG(0, math.pi, 0), 1.15, icePal, { material = "Ice" }, 1)

	-- Stosszahn-Bogen vor dem Park-Portal
	for s = -1, 1, 2 do
		local z0 = -1.5 + s * 14.2
		horn(k, ctx, "ArchTusk", V3(-87, -0.5, z0), V3(-87, 12, -1.5 + s * 21), V3(-87, 23, -1.5 + s * 18), V3(-87, 20.5, -1.5 + s * 11), 8, 2.6, 0.8, C.bone)
		k.disc(ctx, "ArchBand", -87, z0 + s * 0.8, 3.1, 1.6, 2.7, C.strap)
		mound(k, ctx, -87, 0, z0, 6.5, 3, 6, 0, C.snow)
	end

	-- Fell-Banner mit gekreuzten Stosszähnen an den hohen Mauern neben der Glaswand (Mauerfläche bei z 51)
	for s = -1, 1, 2 do
		local x = s * 76
		k.rod(ctx, "FurPole", V3(x - 8.5, 43, 50.1), V3(x + 8.5, 43, 50.1), 1.1, C.bone)
		k.rect(ctx, "FurBanner", x - 6.6, x + 6.6, 50.2, 50.8, 17, 43, C.hide2, FUR)
		k.rect(ctx, "FurBanner", x - 4.6, x + 4.6, 49.85, 50.15, 20, 42, C.hide3, FUR)
		for i = -1, 1 do
			k.spike(ctx, "FurTip", x + i * 4.4, 17.05, 50.5, 4.3, if i == 0 then 7 else 4.5, 0, C.hide2, FUR)
		end
		for t = -1, 1, 2 do
			horn(k, ctx, "FurTusk", V3(x - t * 2.6, 24, 49.4), V3(x + t * 3, 26, 49.2), V3(x + t * 6.5, 32, 49.2), V3(x + t * 2.6, 38.5, 49.4), 5, 1.2, 0.45, C.bone)
		end
	end

	snowfall(k, ctx, -40, 46, -15, 90, 80, 8)
	snowfall(k, ctx, 40, 46, -15, 90, 80, 8)
end

---------------------------------------------------------------------------
-- Arena
---------------------------------------------------------------------------

local LAKE = { hex("#265F86"), hex("#2D6D94"), hex("#22537B"), hex("#357A9F"), hex("#2A648E"), hex("#1F4C70") }

--- Gefrorener See: Eisplatten zwischen Knoten (Winkel i, Ring j), Risse entlang der Knoten, Schnee-Ufer an den Mauern.
local function lake(k: any, ctx: any, env: any, Y: number, Z: number)
	local rng = env.rng
	local c = V3(0, 0, Z)
	local lines = {}
	local corners = {}
	for _, e in env.layout.arena.edges do
		local a, b = V3(e.a.x, 0, e.a.z), V3(e.b.x, 0, e.b.z)
		local n = V3(-(b - a).Z, 0, (b - a).X).Unit
		if (c - a):Dot(n) < 0 then
			n = -n
		end
		table.insert(lines, { n, (c - a):Dot(n) })
		table.insert(corners, a)
	end
	local function dir(a: number): Vector3
		return V3(math.sin(a), 0, math.cos(a)) -- 0 = Süden
	end
	local function reach(a: number): number
		local best, d = 1e9, dir(a)
		for _, l in lines do
			local s = -d:Dot(l[1])
			if s > 1e-3 then
				best = math.min(best, l[2] / s)
			end
		end
		return best
	end

	-- Knoten
	local N, RINGS = 18, { 0, 0.2, 0.45, 0.72, 1 }
	local node = {}
	for i = 0, N - 1 do
		node[i] = {}
		for j, f in RINGS do
			local straight = i == 0 or j == 1
			local a = i / N * math.pi * 2 + (if straight then 0 else k.range(rng, -0.085, 0.085))
			local far = reach(a) - 9
			local r = 40.5 + (far - 40.5) * math.clamp(f + (if j == 1 or j == #RINGS then 0 else k.range(rng, -0.05, 0.05)), 0, 1)
			node[i][j] = c + dir(a) * r
		end
	end

	-- Platten: jedes Viereck in zwei Dreiecke, jedes mit eigenem Ton; Richtung Süden Schimmer vom Polarlicht
	for i = 0, N - 1 do
		for j = 1, #RINGS - 1 do
			local p, q, r, s = node[i][j], node[(i + 1) % N][j], node[(i + 1) % N][j + 1], node[i][j + 1]
			for h, t in { { p, q, r }, { p, r, s } } do
				local col = LAKE[(i * 7 + j * 3 + h * 2) % #LAKE + 1]
				local m = (t[1] + t[2] + t[3]) / 3
				local side = (m.X / 200) * 0.5 + (m.Z - Z) / 155 * 0.5
				if side > 0.2 then
					col = col:Lerp(hex("#2F9A93"), (side - 0.2) * 0.75)
				elseif side < -0.2 then
					col = col:Lerp(hex("#4A55A8"), (-side - 0.2) * 0.75)
				end
				k.tri(ctx, "LakePlate", t[1], t[2], t[3], Y - 0.2, Y + 0.08, col, ICE)
			end
		end
	end

	-- feine helle Fugen zwischen den Platten
	local main = { [0] = true, [1] = true, [3] = true, [5] = true, [7] = true, [9] = true, [11] = true, [13] = true, [15] = true, [17] = true }
	for i = 0, N - 1 do
		for j = 1, #RINGS - 1 do
			if not main[i] then
				flat(k, ctx, "LakeSeam", node[i][j], node[i][j + 1], 0.5, Y + 0.1, Y + 0.35, hex("#8CC4E0"))
			end
			if j > 1 then
				flat(k, ctx, "LakeSeam", node[i][j], node[(i + 1) % N][j], 0.5, Y + 0.1, Y + 0.35, hex("#8CC4E0"))
			end
		end
	end

	-- leuchtende Risse: zum Mammut (Süden) am stärksten, nach aussen schmaler und dunkler, mit Ästen
	for i in main do
		if i ~= 0 then
			local south = i == 1 or i == 17
			local pts = { c + dir(i / N * math.pi * 2) * 49 }
			for j = 2, #RINGS do
				table.insert(pts, node[i][j])
				if j < #RINGS then
					-- Zwischenpunkt mit Knick
					local a, b = node[i][j], node[i][j + 1]
					local across = V3(-(b - a).Z, 0, (b - a).X).Unit
					table.insert(pts, a:Lerp(b, 0.5) + across * k.range(rng, 1.5, 4) * (if (i + j) % 2 == 0 then 1 else -1))
				end
			end
			crack(k, ctx, pts, Y + 0.36, if south then 2.6 else 2.2, if south then 2 else 0.8, 0.72, if south then 0.6 else 0.12)
			local from = node[i][3]
			local to = node[(i + (if i % 4 == 1 then 1 else -1)) % N][4]
			crack(k, ctx, { from, from:Lerp(to, 0.35) + dir(i) * 3, from:Lerp(to, 0.7) }, Y + 0.36, 1.1, 0.5, 0.42, 0.1)
		end
	end
	crack(k, ctx, { c + V3(0, 0, 50), c + V3(3, 0, 70), c + V3(-1.5, 0, 88), c + V3(0, 0, 103) }, Y + 0.36, 2.4, 3.2, 0.72, 0.72)

	-- Schnee-Ufer: gezackter Rand, davor eine hellere Eiskante
	local angles = {}
	for i = 0, 43 do
		table.insert(angles, i / 44 * math.pi * 2)
	end
	for _, p in corners do
		table.insert(angles, math.atan2(p.X - c.X, p.Z - c.Z) % (math.pi * 2))
	end
	table.sort(angles)
	local shore = {}
	for i, a in angles do
		local d = dir(a)
		local full = reach(a)
		local depth = 15 + (i * 7 % 5) * 2.4 + k.range(rng, 0, 4)
		if d.Z > 0.6 then
			depth += 17
		elseif math.abs(d.X) > 0.985 then
			depth = 11 -- vor den Toren
		end
		shore[i] = { c + d * (full + 0.4), c + d * (full - depth), c + d * (full - depth - k.range(rng, 3, 7)) }
	end
	for i = 1, #shore do
		local p, q = shore[i], shore[i % #shore + 1]
		if (p[1] - q[1]).Magnitude > 0.5 then
			local col = if i % 3 == 0 then C.snow2 else C.snow
			k.tri(ctx, "ShoreSnow", p[1], q[1], q[2], Y - 0.2, Y + 0.82, col, SNOW)
			k.tri(ctx, "ShoreSnow", p[1], q[2], p[2], Y - 0.2, Y + 0.82, col, SNOW)
			k.tri(ctx, "ShoreIce", p[2], q[2], q[3], Y - 0.2, Y + 0.56, C.ice, ICE)
			k.tri(ctx, "ShoreIce", p[2], q[3], p[3], Y - 0.2, Y + 0.56, C.ice, ICE)
		end
	end

	-- Mittelkreis: dunkles Eis, Schneeflocke mit leuchtendem Kern, Ring aus flachen Reisszähnen (Jäger-Kette)
	k.disc(ctx, "CircleIce", 0, Z, 80, Y - 0.2, Y + 0.14, hex("#1D4F78"), ICE)
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2 + rad(30)
		local base = CF(0, 0, Z) * ANG(0, a, 0)
		local function P(x: number, z: number): Vector3
			return (base * CF(x, 0, z)).Position
		end
		flat(k, ctx, "Flake", P(0, -4), P(0, -34), 2.8, Y, Y + 0.24, C.iceTop, ICE)
		flat(k, ctx, "FlakeGlow", P(0, -6), P(0, -31), 0.8, Y + 0.1, Y + 0.32, chill(0.7), { material = "Neon" })
		for s = -1, 1, 2 do
			flat(k, ctx, "Flake", P(0, -21), P(s * 9, -29.5), 2.1, Y, Y + 0.2, C.iceTop, ICE)
			flat(k, ctx, "Flake", P(0, -12.5), P(s * 5.2, -17.5), 1.7, Y, Y + 0.2, C.iceTop, ICE)
		end
		k.tri(ctx, "FlakeTip", P(-2.6, -33), P(2.6, -33), P(0, -37.2), Y, Y + 0.28, C.iceTop, ICE)
	end
	local teeth = 30
	for i = 0, teeth - 1 do
		local a = (i + 0.5) / teeth * math.pi * 2
		local long = i % 2 == 0
		local half = if long then 0.07 else 0.045
		k.tri(ctx, "FangRing", c + dir(a - half) * 42, c + dir(a + half) * 42, c + dir(a + half * 0.3) * (if long then 49.5 else 46), Y, Y + 0.3, if long then C.bone else C.bone2)
	end
end

--- Steintafeln mit Höhlenmalerei unter der Glaswand: Mammut gegen Raubsaurier, Jäger, Sonne, Hände. Blick der Kampf-Kamera.
local function frieze(k: any, ctx: any, Y: number)
	local stone = hex("#D8B688")
	k.rect(ctx, "FriezeBack", -57, 57, 62, 62.8, Y, Y + 25, hex("#3F4E60"), { material = "Slate" })
	local c = canvas(k, ctx, CF(0, Y - 0.4, 65.4) * ANG(0, math.pi, 0))
	for i, h in { 25, 30, 34, 31, 26 } do
		local x = -46.4 + (i - 1) * 23.2
		local l, r = x - 11.2, x + 11.2
		local tilt = if i < 3 then 2.6 elseif i > 3 then -2.6 else 0
		slab(k, c, { { l, 0 }, { r, 0 }, { r, h + tilt - 2.4 }, { r - 3, h + tilt }, { x + 1, h + 0.8 }, { l + 2.4, h - tilt }, { l, h - tilt - 2 } }, 2.2, k.tone(stone, (i % 2) * -0.07))
	end
	-- Boden-Strich
	for i = 0, 12 do
		flat(k, c, "PaintGround", V3(-52 + i * 8.1, 0, -(4 + (i % 3) * 0.35)), V3(-46.5 + i * 8.1, 0, -(4.2 + (i % 2) * 0.4)), 0.5, 0, 0.1, PAINT.brown)
	end
	beast(k, c, "mammoth", -27, 5, 2.35, 1, PAINT.red)
	beast(k, c, "rex", 5.5, 5, 2.35, -1, PAINT.black)
	sunSpiral(k, c, 0, 26, 5, PAINT.ochre)
	for i, h in { { -51, 5, 1.9 }, { -43, 5.6, 1.75 }, { -35.5, 5, 1.9 } } do
		hunter(k, c, h[1], h[2], h[3], 1, if i == 2 then PAINT.red else PAINT.brown)
	end
	hunter(k, c, 47, 5, 1.9, -1, PAINT.brown)
	hunter(k, c, 38.5, 5.5, 1.8, -1, PAINT.red)
	handprint(k, c, -49, 19, 1.15, 0.25, PAINT.ochre, stone)
	handprint(k, c, -41, 21.5, 1, -0.2, PAINT.red, stone)
	handprint(k, c, 50, 19.5, 1.15, -0.25, PAINT.ochre, stone)
	handprint(k, c, 42, 22, 1, 0.2, PAINT.red, stone)
	-- Schneewehe unten
	for i, d in { { -50, 20, 4 }, { -26, 26, 3 }, { 6, 22, 3.4 }, { 33, 28, 4 }, { 56, 16, 3 } } do
		mound(k, ctx, d[1], Y + 0.6, 67.5 + i % 2, d[2], d[3], 7, 0, C.snow)
	end
	-- Stosszahn-Rahmen und Feuer
	for s = -1, 1, 2 do
		horn(k, ctx, "FriezeTusk", V3(s * 61, Y - 1, 68), V3(s * 72, Y + 18, 69), V3(s * 64, Y + 38, 68), V3(s * 43, Y + 37.4, 66.5), 9, 4.6, 1.3, C.bone, { shadow = true })
		k.disc(ctx, "FriezeBand", s * 62.4, 68, 5.6, Y + 3, Y + 5.4, C.strap)
		mound(k, ctx, s * 62, Y + 0.4, 69, 15, 6, 11, 0, C.snow)
	end
end

--- Bemalte Tafel in einer Südecke (s = -1 West, 1 Ost), Blick zur Mitte.
local function cornerTablet(k: any, ctx: any, Y: number, s: number)
	local stone = if s < 0 then hex("#D0AC7D") else hex("#D6B386")
	local base = CFrame.lookAt(V3(s * 168.5, Y - 0.5, 337.5), V3(s * 60, Y - 0.5, 229)) * ANG(rad(5), 0, 0)
	local c = canvas(k, ctx, base)
	slab(k, c, { { -21, 0 }, { 21, 0 }, { 22, 18 }, { 19.5, 34 }, { 12, 40 }, { 1, 43 }, { -10, 41 }, { -19, 35 }, { -22.5, 20 } }, 5, stone)
	if s < 0 then
		beast(k, c, "bison", -17, 22, 1.75, 1, PAINT.red)
		beast(k, c, "bison", 0, 25.5, 1.75, 1, PAINT.black)
		beast(k, c, "mammoth", -18, 5, 1.85, 1, PAINT.brown)
		hunter(k, c, 13.5, 5.5, 2, -1, PAINT.red)
		handprint(k, c, 14.5, 18.5, 1.2, -0.2, PAINT.ochre, stone)
	else
		sunSpiral(k, c, 0, 34, 4.4, PAINT.ochre)
		beast(k, c, "deer", -16, 17, 1.75, 1, PAINT.red)
		beast(k, c, "deer", 3, 18, 1.75, 1, PAINT.brown)
		beast(k, c, "rex", -17, 3.5, 1.5, 1, PAINT.black)
		hunter(k, c, 9, 4.5, 1.9, -1, PAINT.red)
		hunter(k, c, 16.5, 4.5, 1.9, -1, PAINT.brown)
	end
	mound(k, ctx, s * 163, Y + 0.6, 332, 48, 8, 14, rad(s * 45), C.snow)
end

function World.arena(k: any, ctx: any, env: any)
	local folder: Instance = env.folder
	local rng = env.rng
	local Y: number = env.floorY
	local Z: number = env.centerZ
	local EM = Enum.Material

	restyle(folder:FindFirstChild("Floor"), {
		Sand = { hex("#2C6C96"), EM.Ice }, FloorEdge = { hex("#4C93BA"), EM.Ice }, Crack = { hex("#7DB9D8") }, Track = { hex("#4E92B8") },
		FloorBlob = { hex("#4A90B6"), EM.Ice, hex("#5499BD") },
		CraterScorch = { hex("#79B6D3"), EM.Ice }, CraterPit = { hex("#1F5680"), EM.Ice }, CraterCore = { hex("#0D2F4E"), EM.SmoothPlastic }, Tuft = { C.snow },
		Rock = { hex("#8FB0CC"), nil, hex("#7C9CBA") },
		MidCircle = { C.bone }, MidPoint = { C.bone }, StartLine = { C.bone }, StartTick = { C.bone },
	})
	restyle(folder:FindFirstChild("Walls"), {
		WallPanel = { hex("#7FA2C8"), EM.Slate, hex("#8BAED2") }, GlassBase = { hex("#7FA2C8"), EM.Slate }, WallPillar = { hex("#55779F"), EM.Slate }, WallPlinth = { hex("#4C6A8E"), EM.Slate },
		WallJoint = { hex("#B9D4EA") }, WallCap = { hex("#7E9EC2") }, Buttress = { hex("#7896BC") }, GateLintel = { hex("#5F80A8") },
	})
	restyle(folder:FindFirstChild("Decor"), { SnowDrift = { C.snow2, nil, C.snow } })

	-- 1) Wahrzeichen: Mammut im Eisblock -------------------------------------------------
	local front, back = 318, 352
	local pal: any = { fur = C.fur, fur2 = C.fur2, fur3 = C.fur3, bone = C.bone, eye = C.dark }
	mammoth(k, ctx, CF(11, Y + 3, 337) * ANG(0, math.pi, 0), 3.9, pal, FUR, 1)
	k.rect(ctx, "IceBlockBack", -38, 38, 349, back - 0.1, Y, Y + 51, hex("#456F86"), { material = "Neon" })
	k.rect(ctx, "IceBlock", -40, 40, front, 349, Y - 0.2, Y + 53, C.ice, { material = "Ice", transparency = 0.6, collide = true })
	-- Spiegel-Streifen auf der Vorderseite
	for _, g in { { -20, 31, 46, 5 }, { -11.5, 31, 46, 1.6 }, { 27, 17, 26, 3 } } do
		k.part(ctx, "IceGlare", CF(g[1], Y + g[2], front - 0.15) * ANG(0, 0, rad(-32)), V3(g[4], g[3], 0.1), hex("#EAF8FF"), { transparency = 0.72 })
	end
	local glow = k.M.Blocks.marker(ctx, "ColdGlow", CF(6, Y + 30, 323))
	k.light(glow, hex("#FFF1DC"), 44, 1.6)
	-- gebrochene Kanten
	for s = -1, 1, 2 do
		k.part(ctx, "IceEdge", CF(s * 40, Y + 26, front) * ANG(0, rad(45), 0), V3(3.4, 54, 3.4), C.iceTop, ICE)
		k.part(ctx, "IceEdge", CF(s * 40, Y + 53, 333.5) * ANG(0, 0, rad(45)), V3(3, 3, 32), C.iceTop, ICE)
	end
	k.part(ctx, "IceEdge", CF(0, Y + 53, front) * ANG(rad(45), 0, 0), V3(80, 3.2, 3.2), C.iceTop, ICE)
	k.rect(ctx, "IceBlockSnow", -39, 39, front + 1, back, Y + 53.2, Y + 55.5, C.snow, SNOW)
	-- Brocken vor dem Block
	for i, r in { { -46, 318, 11, 17, -8 }, { -36, 314, 8, 8, 12 }, { 46, 319, 12, 21, 9 }, { 36, 313, 8, 9, -14 }, { 53, 325, 9, 11, 16 }, { -55, 326, 9, 13, -15 } } do
		shard(k, ctx, CF(r[1], Y - 1, r[2]) * ANG(0, rad(i * 37), rad(-r[5])), r[3], r[4], r[3] * 0.8, if i % 2 == 0 then C.ice else C.iceMid, C.iceTop, i % 2 == 0)
	end

	-- 2) Gletscherwand dahinter (unter und zwischen den Bannern) ---------------------------
	for i, r in {
		{ -128, 361, 24, 30, -6 }, { -107, 358, 22, 50, 4 }, { -88, 361, 21, 62, -3 }, { -70, 357, 20, 44, 5 }, { -52, 360, 22, 72, -4 }, { -33, 361, 20, 70, 3 },
		{ 33, 361, 20, 64, -3 }, { 51, 360, 21, 78, 4 }, { 69, 357, 20, 46, -5 }, { 87, 361, 22, 66, 3 }, { 106, 358, 22, 48, -4 }, { 128, 361, 24, 34, 6 },
		{ -97, 347, 18, 22, 8 }, { -64, 346, 16, 28, -7 }, { 62, 346, 17, 30, 7 }, { 94, 346, 18, 20, -8 },
	} do
		local col = if r[2] < 350 then C.ice elseif i % 3 == 0 then C.iceDeep elseif i % 3 == 1 then C.iceMid else k.tone(C.iceMid, 0.18)
		shard(k, ctx, CF(r[1], Y - 1, r[2]) * ANG(0, rad(((i * 53) % 30) - 15), rad(r[5])), r[3], r[4], 14, col, C.iceTop, i % 2 == 0)
	end
	for _, d in { { -100, 342, 60, 14, 22 }, { 100, 342, 60, 12, 22 }, { -60, 338, 34, 9, 16 }, { 62, 338, 34, 9, 16 } } do
		mound(k, ctx, d[1], Y, d[2], d[3], d[4], d[5], 0, C.snow)
	end

	-- 3) Eisschollen an den Mauern --------------------------------------------------------
	local edgeCf = k.M.Util.edgeCf
	local edges = {}
	for _, e in env.layout.arena.edges do
		edges[e.name] = e
	end
	for i, c in {
		{ "NorthEast", 30, 1 }, { "NorthEast", 86, 1.25 }, { "NorthWest", 44, 1.25 }, { "NorthWest", 100, 1 },
		{ "East", 34, 1.15 }, { "West", 156, 1.15 },
	} do
		local e = edges[c[1]]
		if e then
			for j, o in { { -10, 17, 9, 9 }, { 0, 34, 12, -4 }, { 10, 22, 10, -10 } } do
				local g = c[3]
				shard(k, ctx, edgeCf(e, c[2] + o[1] * g, Y - 1, -4 - j % 2 * 2) * ANG(0, rad((i * 31 + j * 17) % 24 - 12), rad(o[4])), o[3] * g, o[2] * g, 8, if j == 2 then C.iceMid else C.ice, C.iceTop, j ~= 3)
			end
			local m = edgeCf(e, c[2], Y, -10)
			mound(k, ctx, m.X, Y, m.Z, 34 * c[3], 7, 15, math.atan2(-e.dz, e.dx), C.snow)
		end
	end

	-- 4) Tore: Stosszahn-Bögen ------------------------------------------------------------
	local gz = 208.2
	for sx = -1, 1, 2 do
		for s = -1, 1, 2 do
			local x = sx * 190
			horn(k, ctx, "GateTusk", V3(x, Y - 2, gz + s * 19), V3(x - sx * 3, Y + 24, gz + s * 36), V3(x, Y + 66, gz + s * 26), V3(x + sx * 3, Y + 74, gz + s * 3), 8, 6.6, 1.8, C.bone)
			k.disc(ctx, "GateBand", x - sx * 0.3, gz + s * 20.4, 7.6, Y + 3, Y + 6, C.strap)
			mound(k, ctx, x, Y, gz + s * 19, 17, 7, 15, 0, C.snow)
		end
		torch(k, ctx, sx * 180, Y, gz - 31, 15, 40)
	end

	-- 5) Holzstege mit Fellen (Ost und West, südlich der Tore) ------------------------------
	local dy = Y + 27
	for sx = -1, 1, 2 do
		local function X(d: number): number
			return sx * (198 - d)
		end
		for i = 0, 2 do
			k.part(ctx, "WalkDeck", CF(X(6), dy, 247 + i * 26), V3(11.5, 1.4, 25.6), k.tone(C.wood, (i % 2) * 0.1), { material = "WoodPlanks" })
		end
		for i = 0, 4 do
			local z = 235 + i * 19
			k.rod(ctx, "WalkPost", V3(X(11), Y - 1, z), V3(X(11), dy + 8.5, z), 2, C.wood2, WOOD)
			if i < 4 then
				local h = ({ 12, 15, 11, 14 })[i + 1]
				local col = ({ C.hide, C.hide3, C.hide2, C.hide })[i + 1]
				k.part(ctx, "WalkHide", CF(X(12.3), dy + 7.8 - h / 2, z + 9.5), V3(0.5, h, 11), col, FUR)
				for j = -1, 1, 2 do
					k.part(ctx, "WalkHideTip", CF(X(12.3), dy + 7.8 - h - 2, z + 9.5 + j * 2.75) * ANG(0, if j > 0 then 0 else math.pi, math.pi), V3(0.5, 4, 5.5), col, { material = "Leather", shape = "Wedge" })
				end
			end
		end
		k.rect(ctx, "WalkRail", math.min(X(11.6), X(10.4)), math.max(X(11.6), X(10.4)), 233, 314, dy + 6.4, dy + 7.6, C.wood, WOOD)
		for i = -1, 1, 2 do
			k.beam(ctx, "WalkLadder", V3(X(16), Y - 0.5, 276.5 + i * 2.4), V3(X(11.5), dy + 3, 276.5 + i * 2.4), 0.8, C.wood2, WOOD)
		end
		for i = 0, 3 do
			local t = (i + 0.8) / 5
			k.rect(ctx, "WalkRung", X(16 - 4.5 * t) - 0.35, X(16 - 4.5 * t) + 0.35, 274, 279, Y + 30 * t, Y + 30 * t + 0.7, C.wood, WOOD)
		end
	end

	-- 6) Jägerlager (Südost) und Tannen (Südwest, Nordecken) --------------------------------
	tipi(k, ctx, CF(152, Y, 338) * ANG(0, rad(-128), 0), 27, 31, true)
	campfire(k, ctx, 126, Y, 324, 4, 46)
	for _, s in { { 139, 322, 80 }, { 120, 336, 25 } } do
		k.part(ctx, "LogSeat", CF(s[1], Y + 1.8, s[2]) * ANG(0, rad(s[3]), 0), V3(13, 3.6, 3.6), C.wood, { material = "Wood", shape = "Cylinder" })
	end
	spit(k, ctx, 126, Y + 0.8, 324, 4, 0.5)
	tipi(k, ctx, CF(178, Y, 306) * ANG(0, rad(-100), 0), 19, 23, true)
	dryingRack(k, ctx, CF(108, Y + 0.6, 338) * ANG(0, rad(12), 0), 18, 12)
	spears(k, ctx, 137, Y + 0.6, 312, 15)
	local woods = layered(k, ctx, "Baeume")
	for _, p in {
		{ "Baum_Schnee", -136, 350, 46 }, { "Baum_Schnee", -187, 300, 42 }, { "Baum_Schnee", -122, 338, 30 }, { "Baum_Schnee", 178, 130, 40 },
		{ "Baum_Schnee", -178, 130, 44 }, { "Baum_Schnee", -129, 96, 30 }, { "Baum_Schnee", 131, 97, 34 }, { "Baum_Schnee", 186, 146, 26 },
	} do
		tree(woods, p[1], p[2], Y + 0.4, p[3], p[4], rad(p[2] * 7 % 360))
		mound(k, ctx, p[2], Y + 0.6, p[3], p[4] * 0.5, 4, p[4] * 0.45, 0, C.snow)
	end
	local art = layered(k, ctx, "Malerei")
	cornerTablet(k, art, Y, -1)
	cornerTablet(k, art, Y, 1)
	frieze(k, art, Y)

	-- 7) Fackeln am Eisblock ----------------------------------------------------------------
	torch(k, ctx, -66, Y, 316, 25, 50)
	torch(k, ctx, 66, Y, 316, 25, 50)
	torch(k, ctx, -76, Y, 74, 22, 50)
	torch(k, ctx, 76, Y, 74, 22, 50)

	-- 8) Grosse Eiszapfen an der Mauerkrone (nicht vor Bannern) -------------------------------
	local banners = {}
	local walls = folder:FindFirstChild("Walls")
	if walls then
		for _, p in walls:GetDescendants() do
			if p:IsA("BasePart") and p.Name == "Banner" then
				table.insert(banners, ctx.origin:PointToObjectSpace(p.Position))
			end
		end
	end
	for _, name in { "NorthEast", "East", "SouthEast", "South", "SouthWest", "West", "NorthWest" } do
		local e = edges[name]
		if e then
			local s = 10
			while s < e.length - 6 do
				local cf = edgeCf(e, s, 58.2, -1.2)
				local free = true
				for _, b in banners do
					if math.abs(b.X - cf.X) + math.abs(b.Z - cf.Z) < 14 then
						free = false
					end
				end
				if free then
					k.spike(ctx, "BigIcicle", cf.X, 58.2, cf.Z, k.range(rng, 3, 4.6), k.range(rng, 10, 21), k.range(rng, 0, 3), C.ice, { material = "Ice", transparency = 0.1 })
				end
				s += k.range(rng, 28, 44)
			end
		end
	end

	-- 9) Boden (alles flach): gefrorener See, Schneeflocke, Windrippen, Mammut-Spuren -------------
	local ground = layered(k, ctx, "See")
	lake(k, ground, env, Y, Z)
	aurora(k, ctx, V3(-360, 66, 420), V3(330, 66, 440), V3(0, 0, 80), 30, 150, 0.42)
	aurora(k, ctx, V3(-200, 84, 480), V3(420, 84, 470), V3(0, 0, 70), 24, 190, 0.26)
	for i = 1, 9 do
		local x = ({ -70, 48, 104, -108, -62, 72, 152, -90, 64 })[i]
		local z = ({ 108, 120, 140, 198, 156, 178, 152, 248, 264 })[i]
		streak(k, ground, x, z, Y + 0.24, 40 + (i * 13) % 26, 8 + (i * 7) % 5, rad(18 + (i * 5) % 12), i)
	end
	local p0, p1, p2, p3 = V3(-176, 0, 212), V3(-150, 0, 268), V3(-100, 0, 268), V3(-58, 0, 308)
	for i = 0, 13 do
		local t = i / 13
		local u = 1 - t
		local p = p0 * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + p3 * (t * t * t)
		local d = ((p1 - p0) * (u * u) + (p2 - p1) * (2 * u * t) + (p3 - p2) * (t * t)).Unit
		local side = V3(-d.Z, 0, d.X) * (if i % 2 == 0 then 4.5 else -4.5)
		k.disc(ctx, "MammothTrack", p.X + side.X, p.Z + side.Z, 7.5, Y - 0.2, Y + 0.24, hex("#8FB0CF"), SNOW)
	end

	snowfall(k, ctx, -75, 62, 190, 150, 180, 13)
	snowfall(k, ctx, 75, 62, 190, 150, 180, 13)
	snowfall(k, ctx, 0, 62, 310, 220, 90, 13)
end

-- Blender-Modelle (ServerStorage.MapModels.Hero), gesetzt von Upscale.Hero.
local OLD_MAMMOTH = { "MammothTusk", "MammothHump", "MammothEar", "MammothEye", "MammothToe", "MammothShoulder", "MammothLeg", "MammothRump", "MammothHead", "MammothBody", "MammothBack", "MammothTail",
	"MammothTrunk", "MammothTuft", "MammothDome", "MammothCheek", "MammothFringe", "MammothFoot", "MammothCoat" }
local function old(more: { string }): { string }
	local list = table.clone(OLD_MAMMOTH)
	table.move(more, 1, #more, #list + 1, list)
	return list
end
World.heroes = {
	lobby = {
		-- Wand-Fossil an der Felswand über der Tribüne
		{ model = "KreideFossil", cf = CFrame.new(93.5, 48, -154.5) * CFrame.Angles(0, math.rad(64.5), 0) * CFrame.new(-2.9, 0, -5), scale = 0.42, back = Color3.fromHex("4D5F74"), replace = { "FossilBone", "FossilEye" }, radius = 40 },
		{ model = "EiszeitMammutStatue", cf = CFrame.new(64.5, 0, -44) * CFrame.Angles(0, math.pi, 0), scale = 1, replace = old({ "StatuePlinth" }), radius = 16, collide = true },
	},
	arena = {
		{ model = "EiszeitMammut", cf = CFrame.new(0, -40, 335), scale = 1, replace = old({ "IceBlock", "IceGlare", "IceEdge" }), radius = 46, collide = true },
	},
}

return World
