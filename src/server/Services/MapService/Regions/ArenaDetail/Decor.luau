--!strict
--[[
	ArenaDetail/Decor – Zeitalter-Deko der Riesen-Arena (Map-Polish 09.12.2026): jedes Zeitalter auf einen Blick.

	Werte: Config/MapLook/Arena.luau decor (je Zeitalter), Lage: Map.getLayout().arena. Zufall: seed + 5.
	  Trias    RedRock (rote Sandstein-Haufen), DryTuft (dürre Ocker-Büschel)
	  Jura     GrassPatch + Tuft, PuddleRim + Puddle, Fern (Wedel am Mauerfuss), Vine + VineLeaf (Ranken),
	           Moss (Mauerkrone), Waterfall* + Pond (Wasserfall mit Teich an einer Mauer)
	  Kreide   LavaCrust + LavaFlow (Lava-Bahnen), LavaRim + LavaPool (Becken mit PointLight), BasaltColumn
	           Neon-Teile tragen das Attribut LavaGlow (pulsieren auf dem Client, ArenaFxController).
	  Eiszeit  SnowDrift (zwei Keile je Wehe), Icicle (Eiszapfen an der Krone), Frost (Reif-Band), SnowCap
	Alles ohne Kollision, ohne Abfrage, ohne Schatten. Python-Nachbau: tools/mapview/detail_arena.py build_decor
	(gleiche Reihenfolge, gleiche Zufallsfolge).
]]

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local Util = require(script.Parent.Util)
local Walls = require(script.Parent.Walls)

local Decor = {}

local V3 = Vector3.new
local TAU = math.pi * 2

--- Zufalls-Punkt mit Abstand zur Mauer, zur Mitte und zu Kratern/Start-Linien. 30 Versuche, sonst nil.
function Decor.point(K: Util.Kit, rng: Util.Rng, margin: number, clear: number, pad: number): (number?, number?)
	local inner = K.A.inner
	local c = K.c
	for _ = 1, 30 do
		local px = Util.range(rng, inner.xMin, inner.xMax)
		local pz = Util.range(rng, inner.zMin, inner.zMax)
		local dx, dz = px - c.x, pz - c.z
		if Util.inside(K, px, pz, margin) and math.sqrt(dx * dx + dz * dz) >= clear and Util.clearOfMarks(K, px, pz, pad) and not Util.inViewLane(K, px, pz) then
			return px, pz
		end
	end
	return nil, nil
end

--- Liegt Abstand s auf Kante e vor einem Tor (mit Rand pad)?
function Decor.atGate(K: Util.Kit, e: Util.Edge, s: number, pad: number): boolean
	local g = Walls.gatePanel(K, e)
	if g == nil then
		return false
	end
	local _, seg = Walls.panels(K, e)
	return math.abs(s - (g + 0.5) * seg) < seg / 2 + pad
end

local function trias(K: Util.Kit, ctx: Blocks.Ctx, d: any, rng: Util.Rng)
	local lv = K.look.floor.levels
	local y = K.y
	local base = y + lv.decor
	local st = d.stones
	for _ = 1, st.clusters do
		local x, z = Decor.point(K, rng, st.margin, st.clear, st.pad)
		local n = Util.int(rng, st.per[1], st.per[2])
		for j = 1, n do
			local s = Util.range(rng, st.size[1], st.size[2]) * (if j == 1 then 1 else 0.6)
			local ang = Util.range(rng, 0, TAU)
			local dist = if j == 1 then 0 else s * Util.range(rng, 0.9, 1.6)
			local h = s * Util.range(rng, 0.5, 0.9)
			local yaw = Util.range(rng, 0, TAU)
			local tilt = Util.range(rng, -0.25, 0.25)
			local tn = Util.range(rng, -0.1, 0.06)
			if x and z then
				Util.rock(ctx, "RedRock", x + math.cos(ang) * dist, base + h * 0.3, z + math.sin(ang) * dist, s, h, yaw, tilt, Util.tone(K.sandAlt, tn), st.material)
			end
		end
	end
	-- Dürre Büschel: zwei gekreuzte, dünne Halm-Platten
	local dr = d.dry
	for _ = 1, dr.count do
		local x, z = Decor.point(K, rng, dr.margin, dr.clear, dr.pad)
		local s = Util.range(rng, dr.size[1], dr.size[2])
		local h = Util.range(rng, 1.4, 2.8)
		local yaw = Util.range(rng, 0, TAU)
		local tn = Util.range(rng, -0.08, 0.06)
		if x and z then
			local col = Util.tone(dr.color, tn)
			for k = 0, 1 do
				Util.part(ctx, "DryTuft", CFrame.new(x, base + h / 2 - 0.3, z) * CFrame.Angles(0, yaw + k * math.pi / 2, 0), V3(s, h, 0.4), col, {
					material = dr.material,
				})
			end
		end
	end
end

local function jura(K: Util.Kit, ctx: Blocks.Ctx, d: any, rng: Util.Rng)
	local lv = K.look.floor.levels
	local y = K.y
	local l1, l2 = y + lv.decor, y + lv.decor2
	local wl = K.look.walls
	local cap = wl.capHeight
	local top = K.top
	local th = K.th
	local fol: Color3 = th.foliage or Color3.fromRGB(46, 138, 60)
	local folAlt: Color3 = th.foliageAlt or fol
	local edges: { Util.Edge } = K.A.edges

	-- Gras-Flecken (Scheibe + Nebenlappen) mit Büscheln
	local gr = d.grass
	for _ = 1, gr.count do
		local x, z = Decor.point(K, rng, gr.margin, gr.clear, gr.pad)
		local dm = Util.range(rng, gr.size[1], gr.size[2])
		local la = Util.range(rng, 0, TAU)
		local tn = Util.range(rng, -0.06, 0.04)
		local col = Util.tone(K.sandAlt, tn)
		if x and z then
			Util.part(ctx, "GrassPatch", Util.vertical(x, y, l1, z), V3(l1 - y, dm, dm), col, { shape = "Cylinder", material = gr.material })
			local lx, lz = x + math.cos(la) * dm * 0.4, z + math.sin(la) * dm * 0.4
			Util.part(ctx, "GrassPatch", Util.vertical(lx, y, l2, lz), V3(l2 - y, dm * 0.6, dm * 0.6), Util.tone(col, 0.03), {
				shape = "Cylinder",
				material = gr.material,
			})
		end
		for _ = 1, gr.tufts do
			local ta = Util.range(rng, 0, TAU)
			local tr = Util.range(rng, 0, dm * 0.35)
			local s = Util.range(rng, 2.5, 4.5)
			local h = Util.range(rng, 1.2, 2.6)
			if x and z then
				Util.part(
					ctx,
					"Tuft",
					CFrame.new(x + math.cos(ta) * tr, l2 + h / 2 - 0.3, z + math.sin(ta) * tr) * CFrame.Angles(0, ta, 0),
					V3(s, h, s * 0.7),
					Util.tone(folAlt, -0.05),
					{ material = gr.material }
				)
			end
		end
	end

	-- Pfützen (Schlamm-Rand, Wasser)
	local pu = d.puddles
	for _ = 1, pu.count do
		local x, z = Decor.point(K, rng, pu.margin, pu.clear, pu.pad)
		local dm = Util.range(rng, pu.size[1], pu.size[2])
		if x and z then
			Util.part(ctx, "PuddleRim", Util.vertical(x, y, l1, z), V3(l1 - y, dm + 2 * pu.rim, dm + 2 * pu.rim), Util.tone(K.sand, -0.25), {
				shape = "Cylinder",
				material = "Mud",
			})
			Util.part(ctx, "Puddle", Util.vertical(x, y, l2, z), V3(l2 - y, dm, dm), K.water, {
				shape = "Cylinder",
				material = "Glass",
				transparency = pu.transparency,
				reflectance = pu.reflectance,
			})
		end
	end

	-- Farne am Mauerfuss (Wedel als flache, schräge Blätter)
	local fe = d.ferns
	local tilt = math.rad(fe.tilt)
	local level = y + lv.edge
	for _ = 1, fe.count do
		local e = Util.pick(rng, edges)
		local s = Util.range(rng, 0.06, 0.94) * e.length
		local inward = Util.range(rng, 3, 8)
		local base = Util.range(rng, 0, TAU)
		local skip = Decor.atGate(K, e, s, K.look.decor.gatePad)
		for k = 1, fe.fronds do
			local yaw = base + k * TAU / fe.fronds + Util.range(rng, -0.3, 0.3)
			local L = Util.range(rng, fe.length[1], fe.length[2])
			local tn = Util.range(rng, -0.08, 0.08)
			if not skip then
				local cf = Util.edgeCf(e, s, level, -inward)
					* CFrame.Angles(0, yaw, 0)
					* CFrame.new(0, math.sin(tilt) * L / 2 + 0.2, -math.cos(tilt) * L / 2)
					* CFrame.Angles(tilt, 0, 0)
				Util.part(ctx, "Fern", cf, V3(fe.width, 0.3, L), Util.tone(fol, tn), {
					material = "Grass",
					mesh = if k == 1 then "Fern" else nil,
				})
			end
		end
	end

	-- Wasserfall mit Teich (vor der Ranken-Schleife: diese Platte bleibt frei)
	local wf = d.waterfall
	local we = Util.edge(K, wf.edge)
	local wfPanel = -1
	if we then
		local _, seg = Walls.panels(K, we)
		wfPanel = wf.panel
		local s = (wf.panel + 0.5) * seg
		local h = top - cap - y
		local water: Color3 = K.water
		Util.part(ctx, "Waterfall", Util.edgeCf(we, s, y + h / 2, -0.7), V3(wf.width, h, 0.6), Util.tone(water, 0.25), {
			material = "Glass",
			transparency = wf.transparency,
			reflectance = 0.1,
			mesh = "Waterfall",
		})
		for _, side in { -1, 1 } do
			Util.part(ctx, "WaterfallStreak", Util.edgeCf(we, s + side * wf.width * 0.25, y + h / 2, -1.1), V3(1, h, 0.3), Util.tone(water, 0.7), {
				transparency = 0.3,
			})
		end
		Util.part(ctx, "WaterfallLip", Util.edgeCf(we, s, top - cap - 1, -1.5), V3(wf.width + 4, 2, 3), Util.tone(K.rock, -0.1), { material = K.mRock })
		local pr = wf.pool / 2
		local F = Util.edgeCf(we, s, 0, -pr * 0.6)
		local px, pz = F.Position.X, F.Position.Z
		Util.part(ctx, "PondRim", Util.vertical(px, y, l1, pz), V3(l1 - y, wf.pool + 5, wf.pool + 5), Util.tone(K.sand, -0.25), {
			shape = "Cylinder",
			material = "Mud",
		})
		Util.part(ctx, "Pond", Util.vertical(px, y, l2, pz), V3(l2 - y, wf.pool, wf.pool), water, {
			shape = "Cylinder",
			material = "Glass",
			transparency = 0.2,
			reflectance = 0.2,
		})
		local fy = l2 + 0.15
		local Ff = Util.edgeCf(we, s, 0, -wf.width * 0.45)
		Util.part(ctx, "Foam", Util.vertical(Ff.Position.X, y, fy, Ff.Position.Z), V3(fy - y, wf.width * 1.3, wf.width * 1.3), Util.tone(water, 0.8), {
			shape = "Cylinder",
			transparency = 0.25,
		})
		for _, side in { -1, 1 } do
			local r = Util.edgeCf(we, s + side * (pr + 2), 0, -4)
			Util.rock(ctx, "Rock", r.Position.X, level + 1.2, r.Position.Z, 7, 4, side * 0.6, 0.15, Util.tone(K.rock, -0.05), K.mRock)
		end
	end

	-- Ranken an den Mauern (nicht auf Tor- und Wasserfall-Platte), Moos auf der Krone
	local vi = d.vines
	local moss = d.moss
	for _, e in edges do
		local n, seg = Walls.panels(K, e)
		local gate = Walls.gatePanel(K, e)
		for i = 0, n - 1 do
			if Util.next(rng) >= vi.chance then
				continue
			end
			local L = Util.range(rng, vi.length[1], vi.length[2])
			local s = (i + Util.range(rng, 0.1, 0.24)) * seg
			if i == gate or (e == we and i == wfPanel) then
				continue
			end
			Util.part(ctx, "Vine", Util.edgeCf(e, s, top - cap - L / 2, -0.35), V3(vi.width, L, 0.4), Util.tone(fol, -0.1), { material = "Grass" })
			Util.part(ctx, "VineLeaf", Util.edgeCf(e, s, top - cap - L + 1, -0.6), V3(vi.leaf, vi.leaf * 0.8, 0.5), folAlt, { material = "Grass" })
		end
		Util.strip(ctx, "Moss", e.a.x, e.a.z, e.b.x, e.b.z, K.wt / 2, K.wt + 2 * wl.capOverhang - 0.6, top, top + moss.thickness, moss.color, K.wt * 1.2, {
			material = "LeafyGrass",
		})
	end
end

local function kreide(K: Util.Kit, ctx: Blocks.Ctx, d: any, rng: Util.Rng)
	local lv = K.look.floor.levels
	local y = K.y
	local c = K.c
	local l1, l2 = y + lv.decor, y + lv.decor2
	local lava: Color3 = K.lava
	local crustCol = K.sandAlt
	local rw, cw = d.riverWidth, d.riverWidth + 2 * d.crust

	local function glow(p: BasePart)
		p:SetAttribute("LavaGlow", true)
	end

	-- Lava-Bahnen: Kruste (unten) und glühender Kern (oben), Scheiben an den Knicken
	for _, river in d.rivers do
		for j = 1, #river - 1 do
			local p, q = river[j], river[j + 1]
			local ax, az, bx, bz = c.x + p[1], c.z + p[2], c.x + q[1], c.z + q[2]
			Util.strip(ctx, "LavaCrust", ax, az, bx, bz, 0, cw, y, l1, crustCol, cw * 0.5, { material = "CrackedLava" })
			local core = Util.strip(ctx, "LavaFlow", ax, az, bx, bz, 0, rw, y, l2, lava, rw * 0.5, { material = "Neon", mesh = if j == 1 then "LavaFlow" else nil })
			if core then
				glow(core)
			end
			if j > 1 then
				Util.part(ctx, "LavaCrust", Util.vertical(ax, y, l1, az), V3(l1 - y, cw, cw), crustCol, { shape = "Cylinder", material = "CrackedLava" })
				glow(Util.part(ctx, "LavaFlow", Util.vertical(ax, y, l2, az), V3(l2 - y, rw, rw), lava, { shape = "Cylinder", material = "Neon" }))
			end
		end
	end

	-- Lava-Becken mit Licht
	for _, pool in d.pools do
		local x, z, dm = c.x + pool[1], c.z + pool[2], pool[3]
		Util.part(ctx, "LavaRim", Util.vertical(x, y, l1, z), V3(l1 - y, dm + 2 * d.poolRim, dm + 2 * d.poolRim), crustCol, {
			shape = "Cylinder",
			material = "CrackedLava",
		})
		local core = Util.part(ctx, "LavaPool", Util.vertical(x, y, l2, z), V3(l2 - y, dm, dm), lava, { shape = "Cylinder", material = "Neon", mesh = "LavaPool" })
		glow(core)
		Blocks.light(core, lava, d.light.range, d.light.brightness)
	end

	-- Basalt-Säulen am Mauerfuss
	local co = d.columns
	local level = y + lv.edge
	local list: { Util.Edge } = {}
	for _, name in co.edges do
		local e = Util.edge(K, name)
		if e then
			table.insert(list, e)
		end
	end
	if #list == 0 then
		return
	end
	for _ = 1, co.clusters do
		local e = Util.pick(rng, list)
		local s = Util.range(rng, 0.1, 0.9) * e.length
		local n = Util.int(rng, co.per[1], co.per[2])
		for _ = 1, n do
			local along = Util.range(rng, -6, 6)
			local inward = Util.range(rng, 1.5, 6)
			local dm = Util.range(rng, co.diameter[1], co.diameter[2])
			local h = Util.range(rng, co.height[1], co.height[2])
			local tn = Util.range(rng, -0.06, 0.08)
			local F = Util.edgeCf(e, s + along, 0, -inward - dm / 2)
			Util.part(ctx, "BasaltColumn", Util.vertical(F.Position.X, level - 0.5, level + h, F.Position.Z), V3(h + 0.5, dm, dm), Util.tone(K.rock, tn), {
				shape = "Cylinder",
				material = "Basalt",
				mesh = "BasaltColumn",
			})
		end
	end
end

local function eiszeit(K: Util.Kit, ctx: Blocks.Ctx, d: any, rng: Util.Rng)
	local lv = K.look.floor.levels
	local y = K.y
	local level = y + lv.edge
	local wl = K.look.walls
	local cap = wl.capHeight
	local top = K.top
	local wt = K.wt
	local edges: { Util.Edge } = K.A.edges
	local gatePad = K.look.decor.gatePad

	-- Schneewehen: hoher Keil an der Mauer und flacher, langer Keil davor
	local dr = d.drifts
	for _, e in edges do
		for k = 1, dr.perEdge do
			local s = ((k - 0.5) / dr.perEdge + Util.range(rng, -0.12, 0.12) / dr.perEdge) * e.length
			local L = math.min(Util.range(rng, dr.length[1], dr.length[2]), e.length / dr.perEdge)
			local H = Util.range(rng, dr.height[1], dr.height[2])
			local D = Util.range(rng, dr.depth[1], dr.depth[2])
			local tn = Util.range(rng, -0.03, 0.02)
			if Decor.atGate(K, e, s, gatePad + L / 2) then
				continue
			end
			local col = Util.tone(dr.color, tn)
			Util.part(ctx, "SnowDrift", Util.edgeCf(e, s, level + H / 2 - 0.2, -D / 2), V3(L, H, D), col, { material = "Snow", shape = "Wedge", mesh = "SnowDrift" })
			Util.part(ctx, "SnowDrift", Util.edgeCf(e, s, level + H * 0.22 - 0.2, -D * 0.75), V3(L * 1.3, H * 0.45, D * 1.5), Util.tone(col, 0.02), {
				material = "Snow",
				shape = "Wedge",
			})
		end
	end

	-- Eiszapfen an der Krone (Keil mit Spitze nach unten), Reif-Band, Schnee auf der Krone
	local ic = d.icicles
	local fr = d.frost
	local ice: Color3 = K.ice
	local lip = -wl.capOverhang + 0.6
	for _, e in edges do
		local n, seg = Walls.panels(K, e)
		for i = 0, n - 1 do
			for k = 1, ic.perPanel do
				local frac = 0.15 + 0.7 * (k - 0.5) / ic.perPanel + Util.range(rng, -0.06, 0.06)
				local L = Util.range(rng, ic.length[1], ic.length[2])
				local w = Util.range(rng, ic.width[1], ic.width[2])
				local cf = Util.edgeCf(e, (i + frac) * seg, top - cap - L / 2 + 0.1, lip) * CFrame.Angles(math.pi, 0, 0)
				Util.part(ctx, "Icicle", cf, V3(w, L, w), ice, { material = "Ice", shape = "Wedge", transparency = 0.1, reflectance = 0.15 })
			end
		end
		Util.strip(ctx, "Frost", e.a.x, e.a.z, e.b.x, e.b.z, -0.15, 0.3, top - cap - fr.height, top - cap, fr.color, nil, {
			material = "Ice",
			transparency = fr.transparency,
		})
		Util.strip(ctx, "SnowCap", e.a.x, e.a.z, e.b.x, e.b.z, wt / 2, wt + 2 * wl.capOverhang + 0.2, top, top + d.snowCap, d.snow, wt * 1.2, {
			material = "Snow",
		})
	end
end

local BUILDERS = { Trias = trias, Jura = jura, Kreide = kreide, Eiszeit = eiszeit }

function Decor.build(K: Util.Kit, ctx: Blocks.Ctx)
	local d = K.look.decor and K.look.decor[K.age]
	local fn = BUILDERS[K.age]
	if d == nil or fn == nil then
		return
	end
	fn(K, ctx, d, Util.rng(K.seed + 5))
end

return Decor
