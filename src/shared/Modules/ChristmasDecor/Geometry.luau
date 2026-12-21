--!nonstrict
--[[
	Geometry (Teil von ChristmasDecor)

	Rechnet mit den echten Bauteilen eines Dinos (Quader, Keile, Eckkeile), damit Schmuck aussen anliegt:
	  collect(model)            Bauteile als konvexe Körper, nach Gelenk sortiert, plus Hals-Linie
	  exit(convs, o, d)         wo ein Strahl von innen den Körper verlässt
	  enter(convs, o, d)        wo ein Strahl von aussen den Körper trifft
	  fit(ctx, c, a, w, t, n)   Querschnitt (Scheibe der Breite w) -> Hülle -> höchstens n Kanten
	Alles gilt für die Ruhe-Haltung bei scale 1, Kopf nach -Z.
]]

local Geometry = {}

local V3 = Vector3.new
local V2 = Vector2.new
local abs, max, min, huge = math.abs, math.max, math.min, math.huge

--------------------------------------------------------------------------------
-- Zeit-Scheiben: Pläne entstehen in kleinen Portionen, damit kein Bild hängt
--------------------------------------------------------------------------------
Geometry.budget = 0.003 -- Sekunden pro Bild, 0 = nie warten
local sliceStart = 0

function Geometry.beginSlice()
	sliceStart = os.clock()
end

local function slice()
	local b = Geometry.budget
	if b > 0 and os.clock() - sliceStart > b and coroutine.isyieldable() then
		task.wait()
		sliceStart = os.clock()
	end
end
Geometry.slice = slice

--------------------------------------------------------------------------------
-- Körper
--------------------------------------------------------------------------------
local H = 0.5
local BLOCK = {
	v = { V3(-H, -H, -H), V3(H, -H, -H), V3(-H, H, -H), V3(H, H, -H), V3(-H, -H, H), V3(H, -H, H), V3(-H, H, H), V3(H, H, H) },
	e = { 1, 2, 3, 4, 5, 6, 7, 8, 1, 3, 2, 4, 5, 7, 6, 8, 1, 5, 2, 6, 3, 7, 4, 8 },
}
local WEDGE = {
	v = { V3(-H, -H, -H), V3(H, -H, -H), V3(-H, -H, H), V3(H, -H, H), V3(-H, H, H), V3(H, H, H) },
	e = { 1, 2, 3, 4, 1, 3, 2, 4, 3, 5, 4, 6, 5, 6, 1, 5, 2, 6 },
}
local CORNER = {
	v = { V3(-H, -H, -H), V3(H, -H, -H), V3(-H, -H, H), V3(H, -H, H), V3(H, H, -H) },
	e = { 1, 2, 3, 4, 1, 3, 2, 4, 1, 5, 2, 5, 3, 5, 4, 5 },
}

-- Ebenen (Normale nach aussen, Abstand) im Welt-Raum
local function planesOf(shape, cf: CFrame, s: Vector3)
	local list = {}
	local function add(n: Vector3, p: Vector3)
		local wn = cf:VectorToWorldSpace(n.Unit)
		list[#list + 1] = { n = wn, d = wn:Dot(cf * p) }
	end
	local x, y, z = s.X / 2, s.Y / 2, s.Z / 2
	add(V3(0, -1, 0), V3(0, -y, 0))
	add(V3(1, 0, 0), V3(x, 0, 0))
	if shape == BLOCK then
		add(V3(-1, 0, 0), V3(-x, 0, 0))
		add(V3(0, 1, 0), V3(0, y, 0))
		add(V3(0, 0, 1), V3(0, 0, z))
		add(V3(0, 0, -1), V3(0, 0, -z))
	elseif shape == WEDGE then
		add(V3(-1, 0, 0), V3(-x, 0, 0))
		add(V3(0, 0, 1), V3(0, 0, z))
		add(V3(0, s.Z, -s.Y), V3(0, y, z))
	else
		add(V3(0, 0, -1), V3(0, 0, -z))
		add(V3(-s.Y, s.X, 0), V3(x, y, -z))
		add(V3(0, s.Z, s.Y), V3(x, y, -z))
	end
	return list
end

function Geometry.convex(part: BasePart, joint: string, name: string)
	local shape = if part:IsA("WedgePart") then WEDGE elseif part:IsA("CornerWedgePart") then CORNER else BLOCK
	local cf, s = part.CFrame, part.Size
	local verts = {}
	for i, v in shape.v do
		verts[i] = cf * (v * s)
	end
	return {
		part = part,
		joint = joint,
		name = name,
		verts = verts,
		edges = shape.e,
		planes = planesOf(shape, cf, s),
		c = cf.Position,
		r = s.Magnitude / 2,
		size = s,
		cf = cf,
	}
end

-- alles aus einem frisch gebauten Modell (scale 1, nicht bewegt)
function Geometry.collect(model: Model)
	local jointOf, joints = {}, {}
	local welds = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and d.Part0 and d.Part1 then
			joints[d.Part1.Name] = { part = d.Part1, parent = d.Part0.Name, pos = (d.Part0.CFrame * d.C0).Position }
			jointOf[d.Part1] = d.Part1.Name
		elseif d:IsA("Weld") and d.Part0 and d.Part1 then
			welds[#welds + 1] = d
		end
	end
	for _, w in welds do
		jointOf[w.Part1] = jointOf[w.Part0]
	end
	local ctx = { joints = joints, convs = {}, by = {}, chain = {}, pts = {} }
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 0.9 and jointOf[p] then
			local j = jointOf[p]
			local c = Geometry.convex(p, j, p:GetAttribute("PartName") or p.Name)
			table.insert(ctx.convs, c)
			ctx.by[j] = ctx.by[j] or {}
			table.insert(ctx.by[j], c)
		end
	end
	-- Hals-Linie: Body, Neck, Neck2 .. Head
	local name = "Head"
	while name and joints[name] do
		table.insert(ctx.chain, 1, name)
		table.insert(ctx.pts, 1, joints[name].pos)
		name = joints[name].parent
	end
	-- Kopf mit allem, was daran hängt (Kamm, Krone, Ohren), ohne Kiefer
	ctx.head, ctx.core, ctx.rest = {}, {}, {}
	local notHead = { Jaw = true, Lure = true, Lure2 = true, Pearl = true, Sun = true, DrillL = true, DrillR = true }
	local inChain = {}
	for _, n in ctx.chain do
		inChain[n] = true
	end
	for j, list in ctx.by do
		local info = joints[j]
		local onHead = j == "Head" or (not notHead[j] and info and info.parent == "Head")
		local core = inChain[j] or j == "Jaw" or onHead
		for _, c in list do
			if onHead then
				table.insert(ctx.head, c)
			end
			table.insert(if core then ctx.core else ctx.rest, c)
		end
	end
	return ctx
end

--------------------------------------------------------------------------------
-- Strahlen
--------------------------------------------------------------------------------
local function rayConvex(c, o: Vector3, d: Vector3)
	local t0, t1 = -huge, huge
	local n0, n1
	for _, p in c.planes do
		local nd = p.n:Dot(d)
		local dist = p.d - p.n:Dot(o)
		if abs(nd) < 1e-7 then
			if dist < 0 then
				return nil
			end
		else
			local t = dist / nd
			if nd < 0 then
				if t > t0 then
					t0, n0 = t, p.n
				end
			elseif t < t1 then
				t1, n1 = t, p.n
			end
		end
		if t0 > t1 then
			return nil
		end
	end
	return t0, t1, n0, n1
end
Geometry.rayConvex = rayConvex

function Geometry.enter(convs, o: Vector3, d: Vector3)
	local best, bn, bc = huge, nil, nil
	for _, c in convs do
		local t0, _, n0 = rayConvex(c, o, d)
		if t0 and t0 > 0 and t0 < best then
			best, bn, bc = t0, n0, c
		end
	end
	if bc then
		return o + d * best, bn, bc
	end
	return nil
end

-- von innen nach aussen: läuft durch alle Teile, die sich berühren
function Geometry.exit(convs, o: Vector3, d: Vector3, slack: number?)
	local hits = {}
	for _, c in convs do
		local t0, t1, _, n1 = rayConvex(c, o, d)
		if t0 and t1 > 0 then
			hits[#hits + 1] = { t0, t1, n1, c }
		end
	end
	table.sort(hits, function(a, b)
		return a[1] < b[1]
	end)
	local cover, n, conv = 0, nil, nil
	for _, h in hits do
		if h[1] <= cover + (slack or 0.05) and h[2] > cover then
			cover, n, conv = h[2], h[3], h[4]
		end
	end
	if conv then
		return o + d * cover, n, conv, cover
	end
	return nil
end

-- wie tief steckt ein Punkt im Körper (0 = draussen)
function Geometry.depth(convs, p: Vector3)
	local worst, who = 0, nil
	for _, c in convs do
		if (p - c.c).Magnitude < c.r then
			local m = -huge
			for _, pl in c.planes do
				local s = pl.n:Dot(p) - pl.d
				if s > m then
					m = s
					if m >= 0 then
						break
					end
				end
			end
			if -m > worst then
				worst, who = -m, c
			end
		end
	end
	return worst, who
end

-- freier Abstand eines Punkts zum nächsten Teil (vorsichtig geschätzt)
function Geometry.clear(convs, p: Vector3, within: number)
	local best = within
	for _, c in convs do
		if (p - c.c).Magnitude < c.r + best then
			local m = -huge
			for _, pl in c.planes do
				m = max(m, pl.n:Dot(p) - pl.d)
			end
			best = min(best, m)
		end
	end
	return best
end

--------------------------------------------------------------------------------
-- Querschnitt und Hülle
--------------------------------------------------------------------------------
function Geometry.frame(a: Vector3)
	local x = V3(1, 0, 0)
	local u = x - a * x:Dot(a)
	u = if u.Magnitude < 0.05 then V3(0, 0, 1) else u.Unit
	return u, a:Cross(u)
end

local function clip(c, o: Vector3, a: Vector3, u: Vector3, v: Vector3, lo: number, hi: number)
	local mid = (c.c - o):Dot(a)
	if mid - c.r > hi or mid + c.r < lo then
		return nil
	end
	local pts = {}
	local s = {}
	for i, p in c.verts do
		local q = p - o
		local k = q:Dot(a)
		s[i] = k
		if k >= lo and k <= hi then
			pts[#pts + 1] = V2(q:Dot(u), q:Dot(v))
		end
	end
	local e = c.edges
	for i = 1, #e, 2 do
		local i1, i2 = e[i], e[i + 1]
		local s1, s2 = s[i1], s[i2]
		for k = 1, 2 do
			local cut = if k == 1 then lo else hi
			if (s1 < cut) ~= (s2 < cut) then
				local q = c.verts[i1]:Lerp(c.verts[i2], (cut - s1) / (s2 - s1)) - o
				pts[#pts + 1] = V2(q:Dot(u), q:Dot(v))
			end
		end
	end
	return if #pts > 0 then pts else nil
end

local function hull(pts)
	table.sort(pts, function(p, q)
		return p.X < q.X or (p.X == q.X and p.Y < q.Y)
	end)
	local n = #pts
	if n < 3 then
		return pts
	end
	local out = {}
	local function turn(a, b, c)
		return (b.X - a.X) * (c.Y - a.Y) - (b.Y - a.Y) * (c.X - a.X)
	end
	for i = 1, n do
		while #out >= 2 and turn(out[#out - 1], out[#out], pts[i]) <= 1e-9 do
			out[#out] = nil
		end
		out[#out + 1] = pts[i]
	end
	local low = #out + 1
	for i = n - 1, 1, -1 do
		while #out >= low and turn(out[#out - 1], out[#out], pts[i]) <= 1e-9 do
			out[#out] = nil
		end
		out[#out + 1] = pts[i]
	end
	out[#out] = nil
	return out
end
Geometry.hull = hull

local function area(h)
	local s = 0
	for i = 1, #h do
		local p, q = h[i], h[i % #h + 1]
		s += p.X * q.Y - q.X * p.Y
	end
	return s / 2
end
Geometry.area = area

-- Hülle nach aussen vereinfachen: Kante weglassen, Nachbarn verlängern
local function simplify(h, n: number)
	h = table.clone(h)
	while #h > n do
		local bestI, bestA, bestP = nil, huge, nil
		local m = #h
		for i = 1, m do
			-- Kante i -> i+1 entfällt, Schnitt der Nachbar-Geraden
			local p0, p1, p2, p3 = h[(i - 2) % m + 1], h[i], h[i % m + 1], h[(i + 1) % m + 1]
			local d1, d2 = p1 - p0, p2 - p3
			local cr = d1.X * d2.Y - d1.Y * d2.X
			if abs(cr) > 1e-9 then
				local q = p2 - p1
				local s = (q.X * d2.Y - q.Y * d2.X) / cr
				local r = (q.X * d1.Y - q.Y * d1.X) / cr
				if s > 0 and r > 0 then
					local x = p1 + d1 * s
					local a = abs((p2.X - p1.X) * (x.Y - p1.Y) - (p2.Y - p1.Y) * (x.X - p1.X)) / 2
					if a < bestA then
						bestI, bestA, bestP = i, a, x
					end
				end
			end
		end
		if not bestI then
			break
		end
		h[bestI] = bestP
		table.remove(h, bestI % m + 1)
	end
	return h
end
Geometry.simplify = simplify

local function box(pts)
	local x0, x1, y0, y1 = huge, -huge, huge, -huge
	for _, p in pts do
		x0, x1, y0, y1 = min(x0, p.X), max(x1, p.X), min(y0, p.Y), max(y1, p.Y)
	end
	return x0, x1, y0, y1
end

-- zusammenhängende Teile rund um die Mitte
local function cluster(convs, o, a, u, v, lo, hi)
	local polys = {}
	for _, c in convs do
		local pts = clip(c, o, a, u, v, lo, hi)
		if pts then
			local x0, x1, y0, y1 = box(pts)
			polys[#polys + 1] = { pts = pts, x0 = x0, x1 = x1, y0 = y0, y1 = y1, conv = c }
		end
	end
	local keep, open = {}, {}
	for _, p in polys do
		if p.x0 <= 0.02 and p.x1 >= -0.02 and p.y0 <= 0.02 and p.y1 >= -0.02 then
			p.used = true
			open[#open + 1] = p
		end
	end
	while #open > 0 do
		local p = table.remove(open)
		keep[#keep + 1] = p
		for _, q in polys do
			if not q.used and q.x0 <= p.x1 and q.x1 >= p.x0 and q.y0 <= p.y1 and q.y1 >= p.y0 then
				q.used = true
				open[#open + 1] = q
			end
		end
	end
	return keep
end

local function hullOf(polys, skip)
	local all = {}
	for _, p in polys do
		if not (skip and skip[p.conv]) then
			table.move(p.pts, 1, #p.pts, #all + 1, all)
		end
	end
	return hull(all)
end

local function support(pts, n)
	local m = -huge
	for _, p in pts do
		m = max(m, p.X * n.X + p.Y * n.Y)
	end
	return m
end

--[[
	Band um den Körper legen.
	c = Mitte, a = Achse, w = Breite, t = Dicke, n = höchstens so viele Kanten.
	Ergebnis: h (Hülle), u, v, gap (grösster Abstand Band-Innenseite zum Körper), pokes (dünne Zacken,
	die durchs Band schauen), hits (Arme, Flügel im Weg), joint (Gelenk mit dem grössten Anteil)
]]
function Geometry.fit(ctx, c: Vector3, a: Vector3, w: number, t: number, n: number)
	slice()
	local u, v = Geometry.frame(a)
	local polys = cluster(ctx.core, c, a, u, v, -w / 2, w / 2)
	if #polys == 0 then
		return nil
	end
	-- Rückensegel und Rückenplatten schauen immer durchs Band
	local skip, pokes, sail = {}, 0, false
	for _, p in polys do
		local nm = p.conv.name:lower()
		if nm:find("^sail") or nm:find("^plate") then
			skip[p.conv] = true
			sail = true
		end
	end
	local h = hullOf(polys, skip)
	if #h < 3 then
		return nil
	end
	-- dünne Zacken (Stacheln) nicht mit einwickeln
	local A = area(h)
	for _ = 1, 4 do
		local bestP, bestGain = nil, 0.1
		for _, p in polys do
			p.own = p.own or area(hull(table.clone(p.pts)))
			if not skip[p.conv] and p.own < 0.22 * A and not p.conv.name:find("top") and not p.conv.name:find("bel") then
				local touches = false
				for _, q in p.pts do
					for _, k in h do
						if (q - k).Magnitude < 1e-4 then
							touches = true
							break
						end
					end
					if touches then
						break
					end
				end
				if touches then
					skip[p.conv] = true
					local h2 = hullOf(polys, skip)
					local A2 = if #h2 >= 3 then area(h2) else 0
					skip[p.conv] = nil
					local gain = (A - A2) / A
					local own = p.own
					if gain > bestGain and own < 0.22 * A2 and own < gain * A * 1.6 then
						bestP, bestGain = p, gain
					end
				end
			end
		end
		if not bestP then
			break
		end
		skip[bestP.conv] = true
		pokes += 1
		h = hullOf(polys, skip)
		A = area(h)
	end
	h = simplify(h, n)
	-- Abstand an drei dünnen Schnitten messen
	local gap = 0
	for k = -1, 1 do
		local s = k * w * 0.46
		local cut = {}
		for _, p in polys do
			if not skip[p.conv] then
				local pts = clip(p.conv, c, a, u, v, s - 0.01, s + 0.01)
				if pts then
					table.move(pts, 1, #pts, #cut + 1, cut)
				end
			end
		end
		for i = 1, #h do
			local p, q = h[i], h[i % #h + 1]
			local d = q - p
			if d.Magnitude > 1e-4 then
				local nn = V2(d.Y, -d.X).Unit
				local g = nn:Dot(p) - support(cut, nn)
				gap = max(gap, min(g, 50))
			end
		end
	end
	-- Luft unter dem Band: von der Innenseite nach innen tasten (findet auch hohle Stellen)
	local body = {}
	for _, p in polys do
		if not skip[p.conv] then
			body[#body + 1] = p.conv
		end
	end
	local air, airMax, count = 0, 0, 0
	for i = 1, #h do
		local p, q = h[i], h[i % #h + 1]
		local d = q - p
		if d.Magnitude > 1e-3 then
			local nn = V2(d.Y, -d.X).Unit
			local dir = -(u * nn.X + v * nn.Y)
			for _, f in { 0.15, 0.5, 0.85 } do
				local m = p + d * f
				local at = c + u * m.X + v * m.Y - dir * 0.01
				local hit = Geometry.enter(body, at, dir)
				local far = if hit then min((hit - at).Magnitude - 0.01, 3 * t) else 3 * t
				air += far * d.Magnitude
				count += d.Magnitude
				airMax = max(airMax, far)
			end
		end
	end
	air /= max(count, 1e-3)
	-- Arme, Flügel, Flossen im Weg?
	local hits = 0
	for _, r in ctx.rest do
		local pts = clip(r, c, a, u, v, -w / 2, w / 2)
		if pts then
			local free = false
			local deepest = -huge
			for i = 1, #h do
				local p, q = h[i], h[i % #h + 1]
				local d = q - p
				if d.Magnitude > 1e-4 then
					local nn = V2(d.Y, -d.X).Unit
					local base = nn:Dot(p)
					local lowest = -support(pts, -nn)
					if lowest > base + t then
						free = true
						break
					end
					deepest = max(deepest, support(pts, nn) - base)
				end
			end
			if not free and deepest > 0 then
				hits += 1
			end
		end
	end
	local share = {}
	local bestJ, bestV = nil, 0
	for _, p in polys do
		if not skip[p.conv] then
			local j = p.conv.joint
			share[j] = (share[j] or 0) + max(0, area(hull(p.pts)))
			if share[j] > bestV then
				bestJ, bestV = j, share[j]
			end
		end
	end
	local x0, x1, y0, y1 = box(h)
	local long = max(x1 - x0, y1 - y0) / max(1e-3, min(x1 - x0, y1 - y0))
	return { h = h, long = long, air = air, airMax = airMax, sail = sail, u = u, v = v, c = c, a = a, w = w, t = t, gap = gap, pokes = pokes, hits = hits, area = A, joint = bestJ, skip = skip }
end

-- Radius des Querschnitts an einer Stelle
function Geometry.radius(ctx, c: Vector3, a: Vector3)
	slice()
	local u, v = Geometry.frame(a)
	local polys = cluster(ctx.core, c, a, u, v, -0.02, 0.02)
	if #polys == 0 then
		return nil
	end
	local h = hullOf(polys)
	if #h < 3 then
		return nil
	end
	return math.sqrt(area(h) / math.pi)
end

-- Punkt auf der Hals-Linie: i0..i1 = Gelenk-Nummern, s = 0..1
function Geometry.along(pts, i0: number, i1: number, s: number)
	local total = 0
	for i = i0, i1 - 1 do
		total += (pts[i + 1] - pts[i]).Magnitude
	end
	if total < 1e-3 then
		return pts[i0], V3(0, 0, -1), total
	end
	local want = s * total
	for i = i0, i1 - 1 do
		local d = pts[i + 1] - pts[i]
		if want <= d.Magnitude or i == i1 - 1 then
			if d.Magnitude < 1e-3 then
				return pts[i], V3(0, 0, -1), total
			end
			return pts[i] + d.Unit * want, d.Unit, total
		end
		want -= d.Magnitude
	end
	return pts[i1], V3(0, 0, -1), total
end

return Geometry
