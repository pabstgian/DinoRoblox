--!strict
--[[
	SeaWorldBuilder/Umgebung – alles rund um Lobby und Arena: Meeresgrund mit Dünen, Riff-Terrassen, Felsen, Bepflanzung,
	Seeberge, Luftblase über der Lobby, Wasserspiegel mit Lichtstrahlen, vier Inseln in kleinen Luftblasen.
]]

local Umgebung = {}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local TAU = math.pi * 2
local WHITE = Color3.new(1, 1, 1)

--- Terrassen um die Lobby: { Abstand nach aussen, Höhe }. Zur Arena hin (Süd-Kanten) bleibt der Abstand 0.
local LOBBY_STEPS = { { 80, -38 }, { 44, -23 }, { 18, -10 }, { 0, -0.5 } }
--- Terrassen um die Arena: { von, bis (Abstand zum Ring-Rand), Höhe }.
local ARENA_STEPS = { { 0, 22, -13 }, { 22, 52, -28 }, { 52, 92, -45 } }

--- Konvexes Vieleck, jede Kante um dist(Normale) nach aussen.
local function expand(k: any, poly: { Vector3 }, dist: (Vector3) -> number): { Vector3 }
	local ns = k.inwardNormals(poly)
	local n = #poly
	local out = {}
	for j = 1, n do
		local i = (j - 2) % n + 1
		local a, b = -ns[i], -ns[j]
		local da, db = a:Dot(poly[j]) + dist(a), b:Dot(poly[j]) + dist(b)
		local det = a.X * b.Z - a.Z * b.X
		if math.abs(det) < 0.05 then
			out[j] = poly[j] + a * dist(a)
		else
			out[j] = V3((da * b.Z - db * a.Z) / det, 0, (a.X * db - b.X * da) / det)
		end
	end
	return out
end

local function insidePoly(k: any, poly: { Vector3 }, ns: { Vector3 }, x: number, z: number): boolean
	for i, p in poly do
		if (x - p.X) * ns[i].X + (z - p.Z) * ns[i].Z < 0 then
			return false
		end
	end
	return true
end

--- Höhen-Modell der Umgebung: ground(x, z) = Höhe der Oberfläche oder nil, wo gebaut ist.
function Umgebung.terrain(env: any): any
	local k, Sea = env.k, env.Sea
	local hull = k.toPoly(Sea.lobbyHull)
	local polys = {}
	for i, s in LOBBY_STEPS do
		local poly = expand(k, hull, function(n: Vector3): number
			return if n.Z > 0.35 then 0 else s[1]
		end)
		polys[i] = { poly = poly, ns = k.inwardNormals(poly), y = s[2] }
	end
	local K = k.arenaKit(env.set, env.th)
	local edges = {}
	for _, e in K.polyEdges do
		local w = Sea.ring.width[e.name] or Sea.ring.width.default
		table.insert(edges, { e = e, w = w })
	end
	local shift = Sea.arenaShift
	-- Abstand zum Ring-Rand der Arena (negativ = innen)
	local function arenaDist(x: number, z: number): number
		local best = -1e9
		for _, r in edges do
			local e = r.e
			local d = (x - e.a.x) * e.dz - (z - shift - e.a.z) * e.dx - r.w
			best = math.max(best, d)
		end
		return best
	end
	local function lobbyBuilt(x: number, z: number): boolean
		if math.abs(x) < 94 and z > -64 then
			return true
		end
		if (x > 80 and x < 122 and math.abs(z) < 38) or (x < -80 and x > -124 and z > -24 and z < 21) then
			return true
		end
		if math.abs(x) < 76 and z > -118 and z < -50 then
			return true
		end
		local r = math.sqrt(x * x + (z - 28) ^ 2)
		return r > 96 and r < 224 and math.abs(math.atan2(x, 28 - z)) < 0.74
	end
	local function ground(x: number, z: number): number?
		local d = arenaDist(x, z)
		if d < 3 then
			return nil
		end
		local y = Sea.seabed
		for i = #polys, 1, -1 do
			if insidePoly(k, polys[i].poly, polys[i].ns, x, z) then
				if i == #polys and lobbyBuilt(x, z) then
					return nil
				end
				y = polys[i].y
				break
			end
		end
		for _, s in ARENA_STEPS do
			if d >= s[1] and d < s[2] then
				y = math.max(y, s[3])
				break
			end
		end
		return y
	end
	return { ground = ground, polys = polys, K = K, arenaDist = arenaDist }
end

local function island(env: any, ctx: any, rng: any, s: any)
	local k, T, th, Sea = env.k, env.T, env.th, env.Sea
	local x, y, z, r = s.x, s.dy, s.z, s.r
	local function poly(rr: number, a0: number, n: number): { Vector3 }
		local out = {}
		for i = 1, n do
			local a = a0 + i / n * TAU + k.range(rng, -0.1, 0.1)
			local q = rr * k.range(rng, 0.92, 1.06)
			out[i] = V3(x + math.cos(a) * q, 0, z + math.sin(a) * q)
		end
		return out
	end
	local a0 = k.range(rng, 0, TAU)
	k.fill(ctx, "InselSand", poly(r, a0, 9), y - 3, y, th.lip, { collide = true })
	-- Fels-Säule bis zum Meeresgrund, nach unten erst schmaler, dann breiter
	local depth = y - 3 - Sea.seabed
	local n = 6
	for i = 1, n do
		local f = (i - 1) / (n - 1)
		local w = r * (0.94 - 0.62 * math.sin(math.min(1, f * 1.35) * math.pi * 0.5) + 0.42 * f * f)
		k.fill(ctx, "InselFels", poly(w, a0 + i, 8), y - 3 - depth * i / n - 1, y - 2.98 - depth * (i - 1) / n, k.tone(th.tint, if i % 2 == 0 then 0.08 else -0.08), { collide = true })
	end
	for i = 1, 9 do
		local a = i / 9 * TAU
		T.rock(k, ctx, th, rng, x + math.cos(a) * r * 0.95, y - 5 - (i % 3) * 5, z + math.sin(a) * r * 0.95, k.range(rng, 0.8, 1.4), true)
	end
	for i = 1, 14 do
		local a = i / 14 * TAU + 0.2
		T.plant(k, ctx, th, rng, x + math.cos(a) * r * 0.84, y - 0.2, z + math.sin(a) * r * 0.84, 0.75)
	end
	local face = CFrame.lookAt(V3(x, y, z), V3(0, y, 60))
	if s.detail == "wrack" then
		T.model(ctx, "Schiffswrack", CF(x, y - 0.5, z) * ANG(0, 2.2, 0), 0.72, { collide = true, shadow = true })
	elseif s.detail == "perle" then
		T.model(ctx, "Muschel", face * CF(0, -0.5, 4), 3.4, { color = th.shell[1], collide = true, shadow = true })
		local pearl = k.part(ctx, "RiesenPerle", face * CF(0, 13, 2), V3(15, 15, 15), k.tone(th.glow, 0.55), { shape = "Ball", material = "Neon" })
		k.light(pearl, th.glow, 60, 1.6)
		k.disc(ctx, "PerlenSockel", x, z, 17, y, y + 6.5, th.gold, T.SOLID)
	elseif s.detail == "tempel" then
		k.disc(ctx, "TempelStufe", x, z, r * 1.35, y, y + 1.6, k.tone(th.stone, -0.1), T.SOLID)
		k.disc(ctx, "TempelStufe", x, z, r * 1.15, y + 1.6, y + 3.2, th.stone, T.SOLID)
		for i = 1, 6 do
			local a = i / 6 * TAU + 0.5
			T.model(ctx, "MuschelSaeule", CF(x + math.cos(a) * r * 0.48, y + 3.2, z + math.sin(a) * r * 0.48), if i == 2 or i == 5 then 0.6 else 1, { color = k.tone(th.stone, 0.25), collide = true, shadow = true })
		end
		T.model(ctx, "Elasmosaurus_statue", face * CF(0, 5.5, 0), 0.52, { shadow = true })
	else
		for i = 1, 16 do
			local a, q = i * 2.4, r * 0.68 * math.sqrt(i / 16)
			T.plant(k, ctx, th, rng, x + math.cos(a) * q, y - 0.2, z + math.sin(a) * q, 1.35)
		end
		T.model(ctx, "Felsbogen", face * CF(0, 0, 3), 0.62, { color = th.tint, collide = true, shadow = true })
	end
	T.bubble(k, ctx, V3(x, y + r * 0.34, z), V3(r * 2.5, r * 2.3, r * 2.5), th.dome, 3)
end

function Umgebung.build(env: any, step: any, rng: any)
	local k, T, th, Sea = env.k, env.T, env.th, env.Sea
	local ter = Umgebung.terrain(env)
	local ground = ter.ground
	local bed = Sea.seabed

	step("Meeresgrund", nil, function(ctx: any)
		local c = k.tone(th.sand, -0.05)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				k.part(ctx, "Meeresboden", CF(sx * 1000, bed - 2, 80 + sz * 1000), V3(2000, 4, 2000), c, { collide = true })
			end
		end
		-- Dünen: flache Kuppen, nahe klein, fern gross
		for i = 1, 84 do
			local a = i * 2.39996
			local r = 250 + 720 * math.sqrt(i / 84)
			local s = 0.6 + r / 700
			local h = k.range(rng, 9, 24) * s
			local x, z = math.cos(a) * r, 90 + math.sin(a) * r
			T.ellipsoid(k, ctx, "Duene", CF(x, bed - h * 0.08, z) * ANG(0, k.range(rng, 0, TAU), 0), V3(k.range(rng, 110, 190) * s, h, k.range(rng, 70, 120) * s), if i % 3 == 0 then k.tone(th.sandAlt, -0.04) else k.tone(th.sand, k.range(rng, -0.05, 0.04)))
		end
	end)

	step("Terrassen", nil, function(ctx: any)
		for i, p in ter.polys do
			local low = if i == 1 then bed - 1 else ter.polys[i - 1].y - 4
			if i == #ter.polys then
				low = bed - 1 -- Süd-Seite fällt senkrecht zur Arena ab
			end
			k.fill(ctx, "TerrasseFels", k.inset(p.poly, 0.8), low, p.y - 1.8, k.tone(th.rock, if i % 2 == 0 then 0.1 else -0.04), { collide = true })
			k.fill(ctx, "TerrasseSand", p.poly, p.y - 2, p.y, if i % 2 == 0 then th.lip else k.tone(th.lip, -0.07), { collide = true })
		end
		local shift = Sea.arenaShift
		for _, r in k.ringEdges(ter.K) do
			local e = r.e
			if string.sub(e.name, 1, 5) == "Glass" then
				continue
			end
			for i, s in ARENA_STEPS do
				local o0, o1 = r.w + s[1] - 1, r.w + s[2]
				local s0, s1 = o1 * r.tStart, o1 * r.tEnd
				local function strip(name: string, y0: number, y1: number, color: Color3, cut: number)
					k.M.Util.strip(ctx, name, e.a.x - e.dx * s0, e.a.z - e.dz * s0 + shift, e.b.x + e.dx * s1, e.b.z + e.dz * s1 + shift, (o0 + o1 - cut) / 2, o1 - cut - o0, y0, y1, color, nil, { collide = true })
				end
				strip("TerrasseFels", bed - 1, s[3] - 1.8 + i * 0.02, k.tone(th.rock, if i % 2 == 0 then 0.1 else -0.04), 0.8)
				strip("TerrasseSand", s[3] - 2, s[3], if i % 2 == 0 then th.lip else k.tone(th.lip, -0.07), 0)
			end
		end
	end)

	step("Felsen", nil, function(ctx: any)
		-- entlang der Terrassen-Kanten: bricht die geraden Linien
		for i, p in ter.polys do
			for j, a in p.poly do
				local b = p.poly[j % #p.poly + 1]
				local len = (b - a).Magnitude
				local out = -p.ns[j]
				if out.Z > 0.35 then
					continue
				end
				for s = k.range(rng, 6, 16), len - 4, 24 do
					local q = a:Lerp(b, s / len) + out * k.range(rng, -1, 5)
					local low = ground(q.X + out.X * 9, q.Z + out.Z * 9)
					if low and ter.arenaDist(q.X, q.Z) > 4 then
						local size = k.range(rng, 0.8, 1.7)
						T.rock(k, ctx, th, rng, q.X, math.max(low, p.y - 9 * size), q.Z, size, true)
					end
				end
			end
		end
		for i = 1, 90 do
			local a = i / 90 * TAU + k.range(rng, -0.03, 0.03)
			local q = ARENA_STEPS[i % 3 + 1]
			local ox, oz = math.cos(a), math.sin(a)
			local r = 120
			while r < 420 and ter.arenaDist(ox * r, 234 + oz * r) < q[2] do
				r += 3
			end
			local x, z = ox * r, 234 + oz * r
			local y = ground(x + ox * 6, z + oz * 6)
			if y and z > 60 then
				T.rock(k, ctx, th, rng, x, y, z, k.range(rng, 0.9, 1.9), true)
			end
		end
		-- Riff-Hang hinter der Tribünen-Mauer der Lobby
		for i = -9, 9 do
			local a = i * 0.078
			local r = 222 + (i % 2) * 7
			local x, z = math.sin(a) * r, 28 - math.cos(a) * r
			local y = ground(x, z)
			if y then
				local h = 20 + (i % 3) * 9
				T.rock(k, ctx, th, rng, x, y - 2, z, k.range(rng, 2, 2.6), true)
				T.rock(k, ctx, th, rng, x * 0.985, y + h * 0.55, z * 0.985, k.range(rng, 1.2, 1.7), true)
				T.plant(k, ctx, th, rng, x * 0.985, y + h * 0.55 + 7, z * 0.985, 1.5)
			end
		end
		-- grosse Blöcke auf dem Meeresgrund
		for i = 1, 34 do
			local a = i * 2.39996 + 0.7
			local r = k.range(rng, 380, 760)
			local x, z = math.cos(a) * r, 100 + math.sin(a) * r
			T.rock(k, ctx, th, rng, x, bed, z, k.range(rng, 2, 6), true)
			T.rock(k, ctx, th, rng, x + 22, bed, z + 14, k.range(rng, 1.2, 2.6), true)
		end
		for _, s in { { -470, -40, 0.5, 2.1 }, { 480, 40, -0.6, 1.9 }, { -430, 400, 1, 2.3 }, { 260, 560, 0.2, 2 }, { 210, -330, 0.4, 1.9 }, { -230, -330, -0.5, 2.1 } } do
			T.model(ctx, "Felsbogen", CF(s[1], bed, s[2]) * ANG(0, s[3], 0), s[4], { color = th.tint:Lerp(WHITE, 0.45), collide = true, shadow = true })
		end
	end)

	step("Pflanzen", nil, function(ctx: any)
		local placed, tries = 0, 0
		while placed < 330 and tries < 2400 do
			tries += 1
			local lobbySide = tries % 5 < 3
			local a = k.range(rng, 0, TAU)
			local r = if lobbySide then k.range(rng, 60, 260) else k.range(rng, 200, 390)
			local x, z = math.cos(a) * r, (if lobbySide then -75 else 224) + math.sin(a) * r
			local y = ground(x, z)
			if y and (y > bed or tries % 4 == 0) then
				local big = if y == bed then 2.1 elseif y < -20 then 1.45 else 1
				T.plant(k, ctx, th, rng, x, y - 0.4, z, big)
				placed += 1
			end
		end
		-- ferne Gruppen auf dem Meeresgrund
		for i = 1, 26 do
			local a = i * 2.39996 + 0.3
			local r = k.range(rng, 400, 640)
			local cx, cz = math.cos(a) * r, 100 + math.sin(a) * r
			for j = 1, 4 do
				T.plant(k, ctx, th, rng, cx + k.range(rng, -32, 32), bed - 0.5, cz + k.range(rng, -32, 32), k.range(rng, 2.4, 4.2))
			end
		end
		for i = 1, 26 do
			local a = i * 2.4
			local x, z = math.cos(a) * k.range(rng, 120, 210), -75 + math.sin(a) * k.range(rng, 120, 200)
			local y = ground(x, z)
			if y then
				T.model(ctx, "Seestern", CF(x, y, z) * ANG(0, a, 0), k.range(rng, 0.7, 1.3), { color = th.coral[i % #th.coral + 1] })
			end
		end
	end)

	step("Seeberge", nil, function(ctx: any)
		for i = 1, 15 do
			local a = i / 15 * TAU + k.range(rng, -0.1, 0.1)
			local r = if i % 2 == 0 then k.range(rng, 760, 860) else k.range(rng, 920, 1080)
			local c = th.tint:Lerp(WHITE, k.range(rng, 0.35, 0.6))
			T.model(ctx, `Seeberg{i % 3 + 1}`, CF(math.cos(a) * r, bed - 6, 100 + math.sin(a) * r) * ANG(0, k.range(rng, 0, TAU), 0), k.range(rng, 0.85, 1.35), { color = c })
		end
	end)

	for i, s in Sea.satellites do
		step(`Insel{i}_{s.detail}`, nil, function(ctx: any)
			island(env, ctx, rng, s)
		end)
	end

	step("Wasser", nil, function(ctx: any)
		local spec = Sea.sky.themes[env.set.id]
		local y = Sea.surface
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				k.part(ctx, "Wasserspiegel", CF(sx * 1000, y, 80 + sz * 1000), V3(2000, 1, 2000), spec.water:Lerp(spec.atmosphere.decay, 0.85):Lerp(Color3.new(), 0.18), { material = "Neon", transparency = 0.08 })
			end
		end
		-- helle Wellen-Flecken auf dem Wasserspiegel
		for i = 1, 46 do
			local a = i * 2.39996
			local r = 620 * math.sqrt(i / 46)
			k.part(ctx, "WasserGlanz", CF(math.cos(a) * r, y - 2 - (i % 4) * 0.4, 80 + math.sin(a) * r) * ANG(0, a * 1.7, 0) * ANG(0, 0, math.pi / 2), V3(0.3, k.range(rng, 30, 80), k.range(rng, 30, 80)), WHITE, { shape = "Cylinder", material = "Neon", transparency = 0.8 })
		end
		-- Lichtstrahlen
		for i = 1, 18 do
			local a = i * 2.39996 + 0.4
			local r = 80 + 380 * math.sqrt(i / 18)
			local x, z = math.cos(a) * r, 90 + math.sin(a) * r
			T.ray(k, ctx, V3(x, y - 3, z), V3(x + 70, bed + 10, z + 40), k.range(rng, 18, 30), k.range(rng, 60, 110), spec.water, spec.rays)
		end
	end)

	step("Luftblase", nil, function(ctx: any)
		local b = Sea.bubble
		T.bubble(k, ctx, V3(b.center[1], b.center[2], b.center[3]), V3(b.size[1], b.size[2], b.size[3]), th.dome, 7)
		for _, s in { { -190, -60 }, { 190, -70 }, { -150, -215 }, { 150, -215 }, { -250, 90 }, { 250, 90 } } do
			T.bubbles(k, ctx, s[1], ground(s[1], s[2]) or bed, s[2], 16, 230, 5, 4)
		end
	end)
end

return Umgebung
