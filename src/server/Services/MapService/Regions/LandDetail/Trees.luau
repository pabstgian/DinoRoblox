--!strict
--[[
	LandDetail/Trees – Wald aus wiederverwendeten Vorlagen. Je Art, Grösse (Land.forest.sizes) und Detail-Stufe
	(near/mid/far) wird ein Model einmal gebaut (Fuss des Stamms = Pivot) und dann geklont (PivotTo).
	Arten (Land.forest.ages): SparseConifer und Cycad (Trias), TreeFern, Araucaria, Ginkgo (Jura), Magnolia und
	Sequoia (Kreide), SnowFir und Birch (Eiszeit). near = viele Teile und Schatten, mid = weniger, far = 2-4 Teile.
	Reine Deko: keine Kollision, keine Raycasts, Schatten nur bei near (Land.forest.nearShadows).
	Passt der Wald nicht ins Budget, fallen gleichmässig verteilt ferne (dann mittlere) Bäume weg (fit).
	Jede Vorlage trägt Attribut MeshSlot = "Tree<Art>" (später ein Mesh je Art).
	Python-Nachbau: tools/mapview/detail_land.py (build_tree, fit_trees, tree_parts) – gleiche Masse.

	Wald am Arenarand (19.12.2026): ArenaTrees baut die Bäume in Forest. Die separaten Bäume auf den Felsabsätzen behalten die Modelle vom 17.12.2026.
	Voxel-Bäume (17.12.2026): Für jede alte Art (VOXEL) stehen jetzt Voxel-Modelle aus
	ServerStorage.MapModels.Trees (Formen Rund/Hoch/Urzeit in Zeitalter-Farben). near = volles Modell,
	mid = LOD/<Name>_Mid (~16–22 Teile), far = LOD/<Name>_Far (2 Teile). Welches Modell ein Baum bekommt,
	hängt fest an seiner Lage (gleiche Map = gleiche Bäume). Fehlt ein Modell, baut der alte Code (buildTree).
	Der Python-Nachbau kennt die Voxel-Bäume nicht.
]]

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local ArenaTrees = require(script.Parent.ArenaTrees)

local ServerStorage = game:GetService("ServerStorage")

local Trees = {}

--- Alte Art -> Voxel-Modelle mit Anteil (je Zeitalter alle drei Formen, 2–3 Farben).
local VOXEL: { [string]: { { string | number } } } = {
	SparseConifer = { { "Baum_Hoch_Trias", 0.6 }, { "Baum_Hoch", 0.4 } }, -- Trias
	Cycad = { { "Baum_Trias", 0.55 }, { "Baum_Rund_Trias", 0.45 } }, -- Trias
	TreeFern = { { "Baum_Urzeit", 1 } }, -- Jura
	Araucaria = { { "Baum_Hoch", 1 } }, -- Jura
	Ginkgo = { { "Baum_Rund", 0.8 }, { "Baum_Rund_Trias", 0.2 } }, -- Jura
	Magnolia = { { "Baum_Sakura", 0.55 }, { "Baum_Herbst", 0.45 } }, -- Kreide
	Sequoia = { { "Baum_Hoch_Vulkan", 0.5 }, { "Baum_Vulkan", 0.5 } }, -- Kreide
	SnowFir = { { "Baum_Schnee", 0.7 }, { "Baum_Urzeit_Schnee", 0.3 } }, -- Eiszeit
	Birch = { { "Baum_Rund_Schnee", 1 } }, -- Eiszeit
}
--- Grösse je Form, damit die Höhe bei Faktor 1 etwa der alten Art entspricht.
local FORM_SCALE: { [string]: number } = { Rund = 0.72, Hoch = 0.85, Urzeit = 0.95 }

local function voxelRoot(): Instance?
	local mm = ServerStorage:FindFirstChild("MapModels")
	return if mm then mm:FindFirstChild("Trees") else nil
end

--- Voxel-Modell für eine alte Art an der Lage (x, z), fest je Lage. nil = keins (alter Baum).
local function pickVoxel(kind: string, x: number, z: number): string?
	local list = VOXEL[kind]
	if list == nil then
		return nil
	end
	local r = (math.sin(x * 12.9898 + z * 78.233) * 43758.5453) % 1
	local acc = 0
	for _, e in list do
		acc += e[2] :: number
		if r <= acc then
			return e[1] :: string
		end
	end
	return list[#list][1] :: string
end

--- Klon des Voxel-Modells (Stufe lod), skaliert auf s × Form-Faktor, ohne Kollision. Pivot = Stammfuss.
local function voxelTemplate(name: string, s: number, lod: string, shadows: boolean): (Model?, number)
	local root = voxelRoot()
	local full = if root then root:FindFirstChild(name) else nil
	if root == nil or full == nil then
		return nil, 0
	end
	local src: Instance? = full
	if lod ~= "near" then
		local lodFolder = root:FindFirstChild("LOD")
		src = if lodFolder then lodFolder:FindFirstChild(name .. (if lod == "mid" then "_Mid" else "_Far")) else nil
	end
	if src == nil or not src:IsA("Model") then
		return nil, 0
	end
	local model = src:Clone() :: Model
	model.Name = `Tree_{name}_{lod}`
	model:SetAttribute("Lod", lod)
	local scale = s * (FORM_SCALE[full:GetAttribute("Form") or ""] or 0.8)
	if scale > 0 and math.abs(scale - 1) > 1e-3 then
		model:ScaleTo(scale)
	end
	local n = 0
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			n += 1
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			if not (shadows and lod == "near") then
				p.CastShadow = false
			end
		end
	end
	return model, n
end

--- Zusätzliche Hang-Bäume am Rand (höher oben): auf dem Bergmassiv (Absätze) und auf den Wiesen-Rampen vor den Bergen.
local HANG = { massif = 110, ramps = 90, spacing = 24, rampStep = 20, minMassifY = 28, snowGap = 25 }

local function hash01(a: number, b: number, seed: number): number
	return (math.sin(a * 12.9898 + b * 78.233 + seed * 37.719) * 43758.5453) % 1
end

--- Wahl einer Art des Zeitalters nach Anteil (share), fest je Lage.
local function pickKind(fo: any, ageId: string, x: number, z: number): string
	local kinds = fo.ages[ageId] or fo.ages.Jura
	local total = 0
	for _, k in kinds do
		total += k.share or 1
	end
	local r = hash01(x, z, 5) * total
	for _, k in kinds do
		r -= k.share or 1
		if r <= 0 then
			return k.kind
		end
	end
	return kinds[#kinds].kind
end

--- Hang-Bäume als Plan-Einträge { x, y, z, kind, size, lod, yaw } (gleicher Raum wie plan.trees).
local function hangTrees(plan: any, fo: any): { any }
	local out = {}
	local ageId = plan.ageId
	local function lodAt(x: number, z: number): string
		local d = if plan.playDist then plan.playDist(x, z) else math.huge
		return if d < fo.lod.mid then "mid" else "far"
	end
	local function add(x: number, y: number, z: number)
		local h = hash01(x, z, 11)
		table.insert(out, {
			x = x,
			y = y,
			z = z,
			kind = pickKind(fo, ageId, x, z),
			size = 2 + math.floor(h * 3), -- Grössen 2..4
			lod = lodAt(x, z),
			yaw = math.floor(hash01(z, x, 3) * 360),
			hang = true,
		})
	end
	local function farEnough(x: number, z: number, list: { any }, d: number): boolean
		for _, o in list do
			local ox, oz = o.x or o[1], o.z or o[3]
			if (x - ox) ^ 2 + (z - oz) ^ 2 < d * d then
				return false
			end
		end
		return true
	end
	-- Bergmassiv: flache Absätze zwischen Fuss und Schneelinie, weg von den Fällen und den Massiv-eigenen Bäumen
	local M = plan.massif
	if M ~= nil and M.ledges == nil and M.cells then
		pcall(function()
			M:cells()
		end)
	end
	if M ~= nil and M.ledges then
		local own = {}
		pcall(function()
			for _, p in M:treeSpots() do
				table.insert(own, p)
			end
			for _, p in M:strataTreeSpots() do
				table.insert(own, p)
			end
		end)
		local snow = if M.cfg and M.cfg.snowLine then M.cfg.snowLine[1] else 1e9
		local cands = {}
		for _, l in M.ledges do
			local x, y, z, ny = l[1], l[2], l[3], l[4]
			if ny >= 0.9 and y >= HANG.minMassifY and y <= snow - HANG.snowGap then
				local ok = true
				for _, f in M.falls or {} do
					if math.abs(x - f[1]) < 30 and z > f[2] - 120 then
						ok = false
						break
					end
				end
				if ok then
					table.insert(cands, { hash01(x, z, 21), x, y, z })
				end
			end
		end
		table.sort(cands, function(a, b)
			return a[1] < b[1]
		end)
		local picked = {}
		for _, c in cands do
			if #picked >= HANG.massif then
				break
			end
			local x, z = c[2], c[4]
			if farEnough(x, z, picked, HANG.spacing) and farEnough(x, z, own, HANG.spacing) then
				table.insert(picked, { x = x, z = z })
				add(x, c[3] - 0.5, z)
			end
		end
	end
	-- Wiesen-Rampen vor den Bergen: Raster mit Versatz, nur oberhalb der Ebene
	if plan.ramps and plan.surface then
		local cands = {}
		for ri, r in plan.ramps do
			if r.role ~= "ground" then
				continue
			end
			local cf = CFrame.new(r.cx, 0, r.cz) * CFrame.Angles(0, r.yaw, 0)
			local st = HANG.rampStep
			for u = -r.sx * 0.44, r.sx * 0.44, st do
				for v = -r.sz * 0.48, r.sz * 0.48, st do
					local j1, j2 = hash01(u + ri, v, 31) - 0.5, hash01(v, u + ri, 37) - 0.5
					local p = cf:PointToWorldSpace(Vector3.new(u + j1 * st * 0.8, 0, v + j2 * st * 0.8))
					local x, z = p.X, p.Z
					local y, role = plan.surface(x, z)
					local ok = role == "ground" and y > plan.gy + 4
					if ok and plan.inMountain and plan.inMountain(x, z, y + 3, 2) then
						ok = false
					end
					if ok and plan.inMassif and plan.inMassif(x, z) then
						ok = false
					end
					if ok and plan.playDist and plan.playDist(x, z) < fo.clear + 30 then
						ok = false
					end
					if ok and plan.pathDist and plan.pathDist(x, z) < fo.pathClear then
						ok = false
					end
					if ok then
						table.insert(cands, { hash01(x, z, 41), x, y, z })
					end
				end
			end
		end
		table.sort(cands, function(a, b)
			return a[1] < b[1]
		end)
		local picked = {}
		for _, c in cands do
			if #picked >= HANG.ramps then
				break
			end
			if farEnough(c[2], c[4], picked, HANG.spacing) then
				table.insert(picked, { x = c[2], z = c[4] })
				add(c[2], c[3] - 0.4, c[4])
			end
		end
	end
	return out
end
Trees.hangTrees = hangTrees

--- 22.12.2026 (Wunsch des Nutzers): Hang-Bäume rund um die Eier-Tribüne. Der Plan kennt die Felswand dort nicht genau:
--- Bäume standen in der Wand und ineinander. Weg: was tief im Fels oder auf der Tribüne steht und was einem anderen Baum
--- zu nahe kommt. Der Rest steht genau auf dem Fels. Radius um die Mitte der Tribünen-Bögen (0, 28), `gap` = Abstand.
local TRIBUNE = { z = 28, radius = 262, low = 60, lowRadius = 226, gap = 31, sunk = 14 }
local function tribuneTrees(list: { any }, origin: CFrame): { any }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local out, kept = {}, {}
	for _, t in list do
		local r = math.sqrt(t.x ^ 2 + (t.z - TRIBUNE.z) ^ 2)
		if t.z > -90 or r > TRIBUNE.radius then
			table.insert(out, t)
			continue
		end
		local ok = not (t.y < TRIBUNE.low and r < TRIBUNE.lowRadius)
		if ok then
			local hit = workspace:Raycast((origin * CFrame.new(t.x, 400, t.z)).Position, Vector3.new(0, -500, 0), params)
			if hit then
				local y = origin:PointToObjectSpace(hit.Position).Y
				ok = y - t.y < TRIBUNE.sunk
				t.y = math.max(t.y, y - 1)
			end
		end
		for _, o in kept do
			ok = ok and (t.x - o.x) ^ 2 + (t.z - o.z) ^ 2 >= TRIBUNE.gap ^ 2
		end
		if ok then
			table.insert(kept, t)
			table.insert(out, t)
		end
	end
	return out
end

type TB = { ctx: Blocks.Ctx, shadow: boolean, name: string }

local function lerp3(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, t)
end

local BLACK = Color3.new(0, 0, 0)

local function tbPart(tb: TB, cf: CFrame, size: Vector3, color: Color3, material: string, shape: string?, shadow: boolean?): BasePart
	local o: Blocks.Opts = {
		collide = false,
		shadow = if shadow == nil then tb.shadow else shadow,
		material = Blocks.material(material),
		wedge = shape == "Wedge",
		shape = if shape == "Cylinder" then "Cylinder" else nil,
	}
	local part = Blocks.part(tb.ctx, tb.name, cf, size, color, o)
	if shape == "Ball" and part:IsA("Part") then
		part.Shape = Enum.PartType.Ball
		part.Size = size
	end
	return part
end

local function cyl(tb: TB, x: number, y: number, z: number, length: number, d: number, color: Color3, material: string?, tilt: { number }?)
	local t = tilt or { 0, 0 }
	local cf = CFrame.new(x, y, z) * CFrame.Angles(math.rad(t[1]), 0, math.rad(t[2])) * CFrame.Angles(0, 0, math.pi / 2)
	tbPart(tb, cf, Vector3.new(length, d, d), color, material or "Wood", "Cylinder")
end

local function disc(tb: TB, x: number, y: number, z: number, d: number, t: number, color: Color3, material: string?)
	tbPart(tb, CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(t, d, d), color, material or "Grass", "Cylinder")
end

local function ball(tb: TB, x: number, y: number, z: number, d: number, color: Color3, material: string?)
	tbPart(tb, CFrame.new(x, y, z), Vector3.new(d, d, d), color, material or "Grass", "Ball")
end

local function block(tb: TB, cf: CFrame, size: Vector3, color: Color3, material: string?)
	tbPart(tb, cf, size, color, material or "Grass")
end

local function gable(
	tb: TB,
	x: number,
	y: number,
	z: number,
	width: number,
	height: number,
	length: number,
	yaw: number,
	color: Color3,
	material: string?,
	shadow: boolean?
)
	local fr = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0)
	local size = Vector3.new(length, height, width / 2)
	local m = material or "Grass"
	tbPart(tb, fr * CFrame.new(0, height / 2, -width / 4), size, color, m, "Wedge", shadow)
	tbPart(tb, fr * CFrame.new(0, height / 2, width / 4) * CFrame.Angles(0, math.pi, 0), size, color, m, "Wedge", shadow)
end

--- Wedel: flaches Brett vom Stamm-Kopf nach aussen, tilt > 0 hebt das äussere Ende.
local function frond(tb: TB, y: number, yaw: number, tilt: number, length: number, width: number, color: Color3, r0: number?, thick: number?)
	local cf = CFrame.new(0, y, 0)
		* CFrame.Angles(0, math.rad(yaw), 0)
		* CFrame.Angles(math.rad(tilt), 0, 0)
		* CFrame.new(0, 0, -((r0 or 0) + length / 2))
	block(tb, cf, Vector3.new(width, thick or 0.4, length), color)
end

local function twig(tb: TB, y: number, yaw: number, roll: number, up: number, size: Vector3, color: Color3, material: string)
	block(tb, CFrame.new(0, y, 0) * CFrame.Angles(0, math.rad(yaw), math.rad(roll)) * CFrame.new(0, up, 0), size, color, material)
end

--- Ein Baum im lokalen Rahmen (Fuss des Stamms im Ursprung). Gleich wie build_tree in detail_land.py.
local function buildTree(tb: TB, kind: string, s: number, lod: string, th: any, fc: any)
	local fol: Color3, alt: Color3, trunk: Color3 = th.foliage, th.foliageAlt, th.trunk
	local dark = lerp3(fol, BLACK, 0.22)
	local V = Vector3.new
	if kind == "SparseConifer" then
		if lod == "far" then
			gable(tb, 0, 2 * s, 0, 11 * s, 28 * s, 3 * s, 0, fol)
			return
		end
		cyl(tb, 0, 15 * s, 0, 30 * s, 1.7 * s, trunk)
		local tiers = { { 10, 13, 9, 0, fol }, { 17, 10.5, 8, 90, alt }, { 23.5, 8, 7, 0, fol }, { 29, 4.5, 6, 90, alt } }
		if lod == "mid" then
			tiers = { { 10, 13, 13, 0, fol }, { 21, 8.5, 11, 90, alt } }
		end
		for _, t in tiers do
			gable(tb, 0, t[1] * s, 0, t[2] * s, t[3] * s, t[2] * s * 0.7, t[4], t[5])
		end
		if lod == "near" then
			twig(tb, 7 * s, 0, 55, 2.5 * s, V(0.6 * s, 5 * s, 0.6 * s), trunk, "Wood")
		end
		return
	end
	if kind == "Cycad" then
		cyl(tb, 0, 3.5 * s, 0, 7 * s, 3.4 * s, trunk)
		if lod == "far" then
			disc(tb, 0, 7.5 * s, 0, 17 * s, 2.4 * s, fol)
			return
		end
		local n = if lod == "near" then 7 else 4
		for i = 0, n - 1 do
			local even = i % 2 == 0
			frond(tb, 7 * s, i * 360 / n + 15, if even then 24 else 14, 10 * s, 3.4 * s, if even then fol else alt, 0.6 * s, 0.9 * s)
		end
		if lod == "near" then
			ball(tb, 0, 7.4 * s, 0, 3 * s, dark)
		end
		return
	end
	if kind == "TreeFern" then
		if lod == "near" then
			cyl(tb, 0, 7 * s, 0, 14 * s, 2.1 * s, trunk)
			cyl(tb, 0.6 * s, 19.5 * s, 0, 12 * s, 1.6 * s, trunk, nil, { 0, -5 })
		else
			cyl(tb, 0, 12.5 * s, 0, 25 * s, 1.9 * s, trunk)
		end
		local top = 25.5 * s
		if lod == "far" then
			disc(tb, 0, top - 1.5 * s, 0, 21 * s, 3.5 * s, fol)
			return
		end
		local n = if lod == "near" then 7 else 5
		for i = 0, n - 1 do
			local even = i % 2 == 0
			frond(tb, top, i * 360 / n, if even then -16 else -24, 12 * s, 3 * s, if even then fol else alt, 0.5 * s)
		end
		if lod == "near" then
			ball(tb, 0, top + 0.6 * s, 0, 3.2 * s, dark)
		end
		return
	end
	if kind == "Araucaria" then
		cyl(tb, 0, 21 * s, 0, 42 * s, 2.2 * s, trunk)
		local discs = { { 29, 17, 3 }, { 35.5, 13, 3 }, { 41, 8.5, 3 } }
		if lod == "mid" then
			discs = { { 30, 16, 3.5 }, { 38, 10, 3.5 } }
		elseif lod == "far" then
			discs = { { 34, 15, 6 } }
		end
		for i, d in discs do
			disc(tb, 0, d[1] * s, 0, d[2] * s, d[3] * s, if (i - 1) % 2 == 0 then dark else fol)
		end
		if lod == "near" then
			ball(tb, 0, 44.5 * s, 0, 5 * s, fol)
		end
		return
	end
	if kind == "Ginkgo" then
		cyl(tb, 0, 8 * s, 0, 16 * s, 2.2 * s, trunk)
		local balls = { { 0, 18, 0, 13, alt }, { -4.5, 22, 2, 10, fol }, { 4, 23, -2, 9, alt } }
		if lod == "mid" then
			balls = { balls[1], balls[2] }
		elseif lod == "far" then
			balls = { { 0, 19, 0, 15, alt } }
		end
		for _, b in balls do
			ball(tb, b[1] * s, b[2] * s, b[3] * s, b[4] * s, b[5])
		end
		if lod == "near" then
			twig(tb, 12 * s, 0, -40, 3 * s, V(0.9 * s, 6 * s, 0.9 * s), trunk, "Wood")
		end
		return
	end
	if kind == "Magnolia" then
		cyl(tb, 0, 6.5 * s, 0, 13 * s, 2.0 * s, trunk)
		local greens = { { 0, 16, 0, 12 }, { -5, 18, 2, 9 }, { 5, 19, -1, 9 } }
		local blooms = { { -3, 22, -3, 3.6, "blossom" }, { 4, 21.5, 3, 3.2, "blossomAlt" }, { -6.5, 17, 4.5, 3.2, "blossomAlt" }, { 6.5, 15.5, -4, 3.4, "blossom" } }
		if lod == "mid" then
			greens, blooms = { greens[1], greens[2] }, { blooms[1], blooms[2] }
		elseif lod == "far" then
			greens, blooms = { { 0, 17, 0, 14 } }, { { 0, 22.5, 0, 6, "blossom" } }
		end
		for _, g in greens do
			ball(tb, g[1] * s, g[2] * s, g[3] * s, g[4] * s, fol)
		end
		for _, b in blooms do
			ball(tb, b[1] * s, b[2] * s, b[3] * s, b[4] * s, fc[b[5]], "SmoothPlastic")
		end
		if lod == "near" then
			for _, sgn in { -1, 1 } do
				twig(tb, 10 * s, 0, 32 * sgn, 3 * s, V(0.8 * s, 6 * s, 0.8 * s), trunk, "Wood")
			end
		end
		return
	end
	if kind == "Sequoia" then
		local bark = lerp3(trunk, Color3.fromRGB(150, 70, 45), 0.45)
		if lod == "far" then
			gable(tb, 0, 4 * s, 0, 14 * s, 42 * s, 4 * s, 0, dark)
			return
		end
		cyl(tb, 0, 22 * s, 0, 44 * s, 3.2 * s, bark)
		local tiers = { { 14, 16, 14, 0, dark }, { 24, 13, 13, 90, fol }, { 33, 10, 12, 0, dark }, { 41.5, 6, 9, 90, fol } }
		if lod == "mid" then
			tiers = { { 14, 16, 18, 0, dark }, { 30, 11, 16, 90, fol } }
		end
		for _, t in tiers do
			gable(tb, 0, t[1] * s, 0, t[2] * s, t[3] * s, t[2] * s * 0.72, t[4], t[5])
		end
		return
	end
	if kind == "SnowFir" then
		local snow: Color3 = fc.snow
		if lod == "far" then
			gable(tb, 0, 2 * s, 0, 15 * s, 30 * s, 4 * s, 0, fol)
			gable(tb, 0, 2 * s + 30 * s * 0.62 + 0.3, 0, 15 * s * 0.38, 30 * s * 0.38, 4 * s * 0.98, 0, snow, "Snow", false)
			return
		end
		cyl(tb, 0, 5 * s, 0, 10 * s, 2 * s, trunk)
		local tiers = { { 4, 16, 13, 0 }, { 12, 12.5, 11, 90 }, { 19.5, 9, 10, 0 } }
		if lod == "mid" then
			tiers = { { 4, 16, 16, 0 }, { 15, 11, 15, 90 } }
		end
		for i, t in tiers do
			gable(tb, 0, t[1] * s, 0, t[2] * s, t[3] * s, t[2] * s * 0.7, t[4], if (i - 1) % 2 == 0 then fol else alt)
		end
		local first = if lod == "near" then math.max(1, #tiers - 1) else #tiers
		for i = first, #tiers do
			local t = tiers[i]
			local k = 0.36
			local y, w, h, yaw = t[1], t[2], t[3], t[4]
			gable(tb, 0, (y + h * (1 - k)) * s + 0.3, 0, w * s * k, h * s * k, w * s * 0.7 * 0.98, yaw, snow, "Snow", false)
		end
		return
	end
	if kind == "Birch" then
		local bark: Color3 = fc.birch
		cyl(tb, 0, 11 * s, 0, 22 * s, 1.4 * s, bark, "SmoothPlastic")
		local pale = lerp3(alt, Color3.fromRGB(235, 245, 240), 0.35)
		if lod == "near" then
			twig(tb, 12 * s, 0, 35, 3 * s, V(0.6 * s, 6 * s, 0.6 * s), bark, "SmoothPlastic")
			twig(tb, 15 * s, 120, -30, 2.5 * s, V(0.5 * s, 5 * s, 0.5 * s), bark, "SmoothPlastic")
			ball(tb, 0, 21 * s, 0, 9 * s, pale)
			ball(tb, 2.5 * s, 17 * s, 1.5 * s, 6.5 * s, pale)
			cyl(tb, 0, 6 * s, 0, 0.5 * s, 1.5 * s, fc.birchMark, "SmoothPlastic")
		else
			ball(tb, 0, 20 * s, 0, 10 * s, pale)
		end
		return
	end
	-- Unbekannte Art: einfacher Laubbaum
	cyl(tb, 0, 6 * s, 0, 12 * s, 2 * s, trunk)
	ball(tb, 0, 15 * s, 0, 12 * s, fol)
end

--- Vorlage (Model, Pivot = Fuss des Stamms) und Teile-Zahl.
local function makeTemplate(kind: string, sizeIndex: number, lod: string, theme: any, fo: any, material: Enum.Material): (Model, number)
	local model = Instance.new("Model")
	model.Name = `Tree_{kind}_{sizeIndex}_{lod}`
	model:SetAttribute("MeshSlot", `Tree{kind}`)
	model:SetAttribute("Lod", lod)
	local counter = { n = 0 }
	local ctx = Blocks.new(model, CFrame.identity, counter, material)
	local tb: TB = { ctx = ctx, shadow = fo.nearShadows == true and lod == "near", name = `Tree_{kind}` }
	buildTree(tb, kind, fo.sizes[sizeIndex], lod, theme, fo.colors)
	model.WorldPivot = CFrame.identity
	return model, counter.n
end

--[[
	Ein einzelner Baum direkt im Kontext (ohne Vorlage), z. B. auf den Absätzen des Bergmassivs (LandDetail/Massif).
	`frame` = Fuss des Stamms (lokal zum Kontext), `s` = Grössen-Faktor (Land.forest.sizes[...]), Teile heissen `name`
	(wie TB(ctx, frame, False, name) in detail_land.py), kein Schatten. Rückgabe: Model (Teile zählen im Kontext).
]]
function Trees.buildAt(ctx: Blocks.Ctx, parent: Instance, frame: CFrame, kind: string, s: number, lod: string, theme: any, fo: any, name: string): Model
	local vname = pickVoxel(kind, frame.Position.X, frame.Position.Z)
	if vname then
		local vm, n = voxelTemplate(vname, s, lod, false)
		if vm then
			vm.Name = name
			vm:SetAttribute("ZFixSkip", true) -- Voxel-Bäume haben keine deckungsgleichen Flächen; spart Zeit beim Server-Start
			vm:PivotTo(ctx.origin * frame)
			vm.Parent = parent
			ctx.counter.n += n
			return vm
		end
	end
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("MeshSlot", `Tree{kind}`)
	model:SetAttribute("Lod", lod)
	local tb: TB = { ctx = Blocks.sub(ctx, model, frame), shadow = false, name = name }
	buildTree(tb, kind, s, lod, theme, fo.colors)
	model.WorldPivot = ctx.origin * frame
	model.Parent = parent
	return model
end

--- Bäume gleichmässig ausdünnen (erst far, dann mid), bis die Teile in `allowed` passen. Gleich wie fit_trees.
function Trees.fit(trees: { any }, cost: (any) -> number, allowed: number): ({ any }, number)
	local total = 0
	for _, t in trees do
		total += cost(t)
	end
	if total <= allowed then
		return trees, 0
	end
	local drop: { [any]: boolean } = {}
	for _, lod in { "far", "mid" } do
		local gsum = 0
		for _, t in trees do
			if t.lod == lod then
				gsum += cost(t)
			end
		end
		if gsum > 0 then
			local over = total - allowed
			local frac = math.max(0, (gsum - over) / gsum)
			local acc = 0
			for _, t in trees do
				if t.lod == lod then
					acc += frac
					if acc >= 1 - 1e-9 then
						acc -= 1
					else
						drop[t] = true
						total -= cost(t)
					end
				end
			end
			if total <= allowed then
				break
			end
		end
	end
	local out = {}
	for _, t in trees do
		if not drop[t] then
			table.insert(out, t)
		end
	end
	return out, #trees - #out
end

--- Wald und Büsche bauen. `allowed` = Teile, die Bäume und Büsche zusammen haben dürfen. Rückgabe: Zahlen.
function Trees.build(plan: any, land: any, theme: any, ctx: Blocks.Ctx, parent: Instance, allowed: number): { [string]: number }
	local fo = land.forest
	local templates: { [string]: Model } = {}
	local costs: { [string]: number } = {}
	local function template(t: any): (Model, number)
		local variant = ArenaTrees.variant(t)
		local k = `{t.kind}|{variant}|{t.size}|{t.lod}`
		if templates[k] == nil then
			local model, n = ArenaTrees.make(t.kind, variant, fo.sizes[t.size], t.lod, fo.nearShadows == true)
			if model then
				templates[k], costs[k] = model, n
			else
				templates[k], costs[k] = makeTemplate(t.kind, t.size, t.lod, theme, fo, ctx.material)
			end
		end
		return templates[k], costs[k]
	end
	local function cost(t: any): number
		local _, n = template(t)
		return n
	end
	-- Voxel-Kronen sind breit: Bäume, die fast aufeinander stehen, weglassen (near vor mid vor far).
	local spaced, tooClose = {}, 0
	do
		local CELL = 24
		local grid: { [number]: { any } } = {}
		local rank = { near = 1, mid = 2, far = 3 }
		local order = table.clone(plan.trees)
		for _, t in tribuneTrees(hangTrees(plan, fo), ctx.origin) do
			table.insert(order, t)
		end
		table.sort(order, function(a, b)
			return (rank[a.lod] or 4) < (rank[b.lod] or 4)
		end)
		local keep: { [any]: boolean } = {}
		for _, t in order do
			local s = fo.sizes[t.size] or 1
			local ok = VOXEL[t.kind] == nil
			if not ok then
				ok = true
				local ci, ck = math.floor(t.x / CELL), math.floor(t.z / CELL)
				for di = -1, 1 do
					for dk = -1, 1 do
						for _, o in grid[(ci + di) * 100000 + (ck + dk)] or {} do
							local min = 5 * (s + (fo.sizes[o.size] or 1))
							if (t.x - o.x) ^ 2 + (t.z - o.z) ^ 2 < min * min then
								ok = false
							end
						end
					end
				end
				if ok then
					local g = ci * 100000 + ck
					grid[g] = grid[g] or {}
					table.insert(grid[g], t)
				end
			end
			keep[t] = ok
		end
		for _, t in order do
			if keep[t] then
				table.insert(spaced, t)
			else
				tooClose += 1
			end
		end
	end
	local trees, dropped = Trees.fit(spaced, cost, allowed - #plan.bushes)
	dropped += tooClose
	local counts: { [string]: number } = { dropped = dropped, trees = #trees }
	local forest = Instance.new("Folder")
	forest.Name = "Forest"
	forest:SetAttribute("ZFixSkip", true) -- ZFix (MapService) überspringt den Wald: Voxel-Bäume ohne deckungsgleiche Flächen
	forest.Parent = parent
	for _, t in trees do
		local model, n = template(t)
		local clone = model:Clone()
		clone:PivotTo(ctx.origin * CFrame.new(t.x, t.y, t.z) * CFrame.Angles(0, math.rad(t.yaw), 0))
		clone.Parent = forest
		ctx.counter.n += n
		counts[t.lod] = (counts[t.lod] or 0) + n
	end
	for _, model in templates do
		model:Destroy()
	end
	-- Büsche (Kugeln, Laubfarbe; Eiszeit verschneit)
	local bushes = Blocks.sub(ctx, forest)
	for _, b in plan.bushes do
		local c: Color3 = if b.alt < 0.55 then theme.foliage else theme.foliageAlt
		if plan.ageId == "Eiszeit" then
			c = c:Lerp(fo.colors.snow, 0.55)
		end
		local part = Blocks.part(bushes, "Bush", CFrame.new(b.x, b.y + b.s * 0.3, b.z), Vector3.new(b.s, b.s, b.s), c, {
			collide = false,
			shadow = true,
			material = Enum.Material.Grass,
		})
		if part:IsA("Part") then
			part.Shape = Enum.PartType.Ball
		end
	end
	counts.bushes = #plan.bushes
	return counts
end

return Trees
