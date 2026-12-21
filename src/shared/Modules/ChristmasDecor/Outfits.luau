--!nonstrict
--[[
	Outfits (Teil von ChristmasDecor)

	Baut aus der Geometrie eines Dinos einen Plan: eine Liste einfacher Teile, jedes mit Gelenk, Lage zum Gelenk-Teil,
	Grösse und Farbe. Der Plan gilt für alle Modelle der gleichen Art und Detail-Stufe (scale 1).

	    Outfits.plan(ctx, { "hat", "scarf" }, lite)  ->  { parts, beams, flakes }

	Bausteine: hat, scarf, antlers, nose, lights, ribbon, horns (Kugeln), frill (Lichter am Kragen), wings, ice, flakes.
	Alle Masse richten sich nach dem Kopf (Abstand der Augen) und dem Querschnitt von Hals oder Rumpf.
]]

local Geometry = require(script.Parent:WaitForChild("Geometry"))
local Tuning = require(script.Parent:WaitForChild("Tuning"))
local Spots = require(script.Parent:WaitForChild("Spots")) :: { [string]: { [string]: { number } } }

local Outfits = {}

local V3 = Vector3.new
local V2 = Vector2.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad
local abs, max, min, huge = math.abs, math.max, math.min, math.huge
local hex = Color3.fromHex

local RED, WHITE, GOLD, GREEN = hex("#C81E28"), hex("#F7F7F4"), hex("#FFC93C"), hex("#1F8A43")
local BLACK, BROWN, ICE = hex("#1C1C22"), hex("#7A4A24"), hex("#BFE9FF")
local NOSE = hex("#FF2A2A")
local LIGHTS = { hex("#FF3B3B"), hex("#FFD23B"), hex("#3BFF74"), hex("#3BB6FF"), hex("#FF6BE6") }
Outfits.wire = hex("#1B4A2C")

-- Stoff ist glatt: Mit dem Material "Fabric" wurde Rot auf den Bildern in Studio braun und Weiss grau.
local CLOTH, SMOOTH, NEON = Enum.Material.SmoothPlastic, Enum.Material.SmoothPlastic, Enum.Material.Neon

--------------------------------------------------------------------------------
-- Plan
--------------------------------------------------------------------------------
local function add(ctx, joint, cf, size, color, mat, kind, role, extra)
	local info = ctx.joints[joint]
	local p = { j = joint, cf = info.part.CFrame:Inverse() * cf, w = cf, s = size, c = color, m = mat or SMOOTH, k = kind or "P", role = role }
	if extra then
		for k, v in extra do
			p[k] = v
		end
	end
	table.insert(ctx.plan.parts, p)
	return p
end

local function rod(ctx, joint, a, b, w1, color, mat, role, extra)
	local d = b - a
	local up = if abs(d.Unit.Y) > 0.95 then V3(0, 0, 1) else V3(0, 1, 0)
	return add(ctx, joint, CFrame.lookAt((a + b) / 2, b, up), V3(w1, w1, d.Magnitude), color, mat, "P", role, extra)
end

--------------------------------------------------------------------------------
-- Kopf ausmessen
--------------------------------------------------------------------------------
local function measureHead(ctx)
	local hd = {}
	local own = ctx.by.Head or {}
	local x1, z0, z1, y1 = 0, huge, -huge, -huge
	local ex0, ex1, ez, ey, en = huge, -huge, 0, 0, 0
	local mx0, mx1 = huge, -huge
	local skull = {}
	for _, c in own do
		local n = c.name:lower()
		local eye = n:find("^eye") or n:find("^sock") or n:find("^pup") or n:find("^iris") or n:find("^lid") or n:find("^h%d*[es][yo][lr]$")
		if eye then
			ex0, ex1 = min(ex0, c.c.X), max(ex1, c.c.X)
			ez += c.c.Z
			ey += c.c.Y
			en += 1
		end
		for _, v in c.verts do
			z0, z1, y1 = min(z0, v.Z), max(z1, v.Z), max(y1, v.Y)
			if not n:find("horn") and not n:find("ear") and not n:find("frill") then
				mx0, mx1 = min(mx0, v.X), max(mx1, v.X)
			end
		end
		skull[#skull + 1] = c
	end
	hd.z0, hd.z1, hd.y1 = z0, z1, y1
	hd.len = max(0.05, z1 - z0)
	x1 = (mx1 - mx0) / 2
	-- Kopf-Mitte: bei Schlangen liegt der Kopf neben der Achse
	hd.cx = (mx0 + mx1) / 2
	if en > 0 and ex1 - ex0 > 0.12 * x1 then
		hd.cx = (ex0 + ex1) / 2
		hd.eye = V3(0, ey / en, ez / en)
		hd.W = min(ex1 - ex0, 1.9 * x1)
	else
		hd.eye = V3(0, if en > 0 then ey / en else y1, if en > 0 then ez / en else z0 + hd.len * 0.6)
		hd.W = 1.4 * x1
	end
	if abs(hd.cx) < 0.12 * hd.W then
		hd.cx = 0
	end
	hd.convs = ctx.head
	hd.skull = skull
	return hd
end

local function topAt(ctx, x, z)
	local hd = ctx.hd
	local p, n, c = Geometry.enter(hd.convs, V3(hd.cx + x, hd.y1 + 50, z), V3(0, -1, 0))
	return p and p.Y, n, c
end

--------------------------------------------------------------------------------
-- Santa-Hut
--------------------------------------------------------------------------------
local function hat(ctx, lite)
	local hd, tune = ctx.hd, ctx.tune
	local want = hd.W * 1.0 * (tune.hat or 1)
	local zp = hd.eye.Z + hd.len * (tune.hatZ or 0.1)
	local best, bs = nil, huge
	for _, f in { 1, 0.82, 0.66, 0.5 } do
		local w = want * f
		local hd2 = w * 0.44
		for iz = 0, 10 do
			local z = hd.z0 + hd.len * (0.16 + 0.8 * iz / 10)
			local ys, miss = {}, 0
			for i = -2, 2 do
				for k = -2, 2 do
					local y = topAt(ctx, i * w * 0.24, z + k * hd2 * 0.48)
					if y then
						ys[#ys + 1] = { k * hd2 * 0.48, y }
					else
						miss += 1
					end
				end
			end
			Geometry.slice()
			if #ys >= 8 then
				-- Gefälle nach vorne/hinten
				local sz, sy, szz, szy = 0, 0, 0, 0
				for _, q in ys do
					sz += q[1]
					sy += q[2]
					szz += q[1] * q[1]
					szy += q[1] * q[2]
				end
				local n = #ys
				local den = n * szz - sz * sz
				local b = if den > 1e-6 then (n * szy - sz * sy) / den else 0
				b = math.clamp(b, -0.55, 0.55)
				local a = (sy - b * sz) / n
				local hi, lo = -huge, huge
				for _, q in ys do
					local r = q[2] - (a + b * q[1])
					hi, lo = max(hi, r), min(lo, r)
				end
				local base = max(hi - 0.1 * w, -0.04 * w)
				local gap = max(0, base - lo) / w
				-- Rücken-Buckel, Kamm oder Flügel hinter dem Hut?
				local bad = 0
				for _, h in { 0.35, 0.7, 1.05 } do
					for _, k in { -0.3, 0, 0.42 } do
						for _, i in { -0.3, 0.3 } do
							bad += Geometry.depth(ctx.convs, V3(hd.cx + i * w * (1.2 - h * 0.7), a + base + h * w, z + k * w * (1.3 - h * 0.6) + h * w * 0.15)) / w
						end
					end
				end
				local score = gap * 2.8
					+ bad * 1.5
					+ (miss / 25) * 1.6
					+ abs(z - zp) / hd.len * 1.6
					+ max(0, hd.eye.Z - z) / hd.len * 1.5
					+ (1 - f) * 0.75
					+ abs(b) * 0.25
				if score < bs then
					bs, best = score, { w = w, z = z, y = a + base, b = b, gap = gap * w }
				end
			end
		end
	end
	if not best then
		-- kein flacher Platz: kleiner Hut auf dem höchsten Punkt über den Augen
		local y = topAt(ctx, 0, hd.eye.Z) or hd.y1
		best = { w = want * 0.5, z = hd.eye.Z, y = y - 0.03 * want, b = 0, gap = 0 }
	end
	local w = best.w
	if best.gap > 0.5 * w then
		-- schmaler Kamm: der Hut wird über die Spitze gestülpt
		best.y -= 0.3 * w
		best.gap = 0
		ctx.crest = true
	end
	local up = V3(0, 1, -best.b).Unit
	local cf = CFrame.fromMatrix(V3(hd.cx, best.y, best.z), V3(1, 0, 0), up)
	add(ctx, "Head", cf * CF(0, 0.12 * w, 0), V3(w * 1.1, w * 0.25, w * 1.0), WHITE, CLOTH, "P", "brim", { gap = best.gap, unit = w })
	local c = cf * CF(0, 0.2 * w, 0)
	if lite then
		c *= ANG(rad(7), 0, rad(-8))
		add(ctx, "Head", c * CF(0, 0.2 * w, 0), V3(w * 0.86, w * 0.42, w * 0.78), RED, CLOTH, "P", "hat")
		c *= CF(0, 0.36 * w, 0) * ANG(rad(16), 0, rad(-24))
		add(ctx, "Head", c * CF(0, 0.2 * w, 0), V3(w * 0.5, w * 0.46, w * 0.46), RED, CLOTH, "P", "hat")
		c *= CF(0, 0.44 * w, 0)
	else
		for _, f in { 0.9, 0.68, 0.46, 0.27 } do
			c *= ANG(rad(9), 0, rad(-14))
			add(ctx, "Head", c * CF(0, 0.15 * w, 0), V3(w * f, w * 0.36, w * f * 0.92), RED, CLOTH, "P", "hat")
			c *= CF(0, 0.29 * w, 0)
		end
	end
	add(ctx, "Head", c * CF(0, 0.12 * w, 0), V3(w, w, w) * 0.38, WHITE, CLOTH, "B", "hat")
	ctx.plan.top = max(ctx.plan.top or 0, (c * CF(0, 0.3 * w, 0)).Y)
	ctx.hatBox = { z = best.z, w = w }
end

--------------------------------------------------------------------------------
-- Rote Nase
--------------------------------------------------------------------------------
local function nose(ctx)
	local hd = ctx.hd
	local list = {}
	for _, c in hd.skull do
		if not c.name:lower():find("horn") and not c.name:lower():find("tusk") then
			list[#list + 1] = c
		end
	end
	local ylo, yhi = huge, -huge
	for _, c in list do
		for _, v in c.verts do
			ylo, yhi = min(ylo, v.Y), max(yhi, v.Y)
		end
	end
	local hits, front = {}, huge
	for i = 0, 24 do
		local y = ylo + (yhi - ylo) * (i + 0.5) / 25
		local p, n = Geometry.enter(list, V3(hd.cx, y, hd.z0 - 5), V3(0, 0, 1))
		if p then
			hits[#hits + 1] = { p, n }
			front = min(front, p.Z)
		end
	end
	local best = nil
	for _, h in hits do
		if h[1].Z < front + 0.09 * hd.len and h[1].Y < hd.eye.Y + 0.15 * hd.W and (not best or h[1].Y > best[1].Y) then
			best = h
		end
	end
	if not best then
		-- Nase unter der Stirn statt auf einem Horn
		for _, h in hits do
			if h[1].Y < hd.eye.Y + 0.15 * hd.W and (not best or h[1].Z < best[1].Z - 1e-3) then
				best = h
			end
		end
	end
	if not best then
		return
	end
	local d = math.clamp(min(hd.W * 0.42, hd.len * 0.26), 0.06, 1.2) * (ctx.tune.nose or 1)
	local dir = V3(0, 0.35, -1).Unit
	add(ctx, "Head", CF(best[1] + dir * d * 0.3), V3(d, d, d), NOSE, NEON, "B", "nose", { root = 0.25 * d })
end

--------------------------------------------------------------------------------
-- Geweih
--------------------------------------------------------------------------------
local ANT = { V3(0, 0, 0), V3(0.35, 0.55, 0.1), V3(0.5, 1.15, 0.25), V3(0.35, 1.7, 0.3) }
local TINE1, TINE2 = V3(0.42, 0.3, -0.1), V3(-0.1, 0.42, -0.36)

local function antlers(ctx, lite)
	local hd = ctx.hd
	local best, bs = nil, huge
	local s0 = math.clamp(hd.W * 0.62, 0.08, 2.2) * (ctx.tune.antlers or 1)
	local zp = hd.eye.Z + hd.len * (ctx.tune.antlerZ or 0.12)
	local all = ctx.convs
	for _, f in { 1, 0.8 } do
		local s = s0 * f
		for iz = 0, 8 do
			local z = hd.z0 + hd.len * (0.3 + 0.66 * iz / 8)
			for _, xf in { 0.24, 0.36, 0.5, 0.66 } do
				local x = hd.W * 0.5 * xf / 0.5 * 0.62
				local y, n = topAt(ctx, x, z)
				Geometry.slice()
				if y then
					local bad = 0
					for i = 1, 3 do
						local a, b = ANT[i], ANT[i + 1]
						for q = 1, 3 do
							local p = V3(hd.cx + x, y, z) + a:Lerp(b, (q - 0.5) / 3) * s
							if i > 1 or q > 1 then
								bad += Geometry.depth(all, p) / s
							end
						end
					end
					local tip = V3(hd.cx + x, y, z) + (ANT[2] + TINE2) * s
					bad += Geometry.depth(all, tip) / s
					local slope = 1 - max(0, n.Y)
					-- Stirn-Höhe: das Geweih soll nicht hinter dem Kragen verschwinden
					local score = bad * 3 + abs(z - zp) / hd.len * 1.2 + slope * 0.5 + abs(xf - 0.36) * 0.6 + (1 - f) * 0.8
					if score < bs then
						bs, best = score, { x = x, y = y, z = z, s = s }
					end
				end
			end
		end
	end
	if not best then
		return
	end
	local s = best.s
	for _, k in { -1, 1 } do
		local base = V3(hd.cx + k * best.x, best.y - 0.06 * s, best.z)
		local function P(v)
			return base + V3(v.X * k, v.Y, v.Z) * s
		end
		if lite then
			rod(ctx, "Head", P(ANT[1]), P(ANT[4]), 0.17 * s, BROWN, SMOOTH, "antler", { root = 0.2 * s })
			rod(ctx, "Head", P(ANT[2] - V3(0.22, 0, 0)), P(ANT[2] + V3(0.4, 0.45, -0.2)), 0.13 * s, BROWN, SMOOTH, "antler")
		else
			rod(ctx, "Head", P(ANT[1]), P(ANT[2] + V3(0.02, 0.05, 0.02)), 0.22 * s, BROWN, SMOOTH, "antler", { root = 0.2 * s })
			rod(ctx, "Head", P(ANT[2]), P(ANT[3] + V3(0.01, 0.04, 0.01)), 0.18 * s, BROWN, SMOOTH, "antler")
			rod(ctx, "Head", P(ANT[3]), P(ANT[4]), 0.13 * s, BROWN, SMOOTH, "antler")
			rod(ctx, "Head", P(ANT[2]), P(ANT[2] + TINE2 * 1.1), 0.13 * s, BROWN, SMOOTH, "antler")
			rod(ctx, "Head", P(ANT[3]), P(ANT[3] + TINE1), 0.13 * s, BROWN, SMOOTH, "antler")
		end
	end
	ctx.plan.top = max(ctx.plan.top or 0, best.y + 1.75 * s)
end

--------------------------------------------------------------------------------
-- Bänder: Schal und Geschenkband
--------------------------------------------------------------------------------
local TILT = { 0, -12, 12, -25, 25, -40, 40 }

-- beste Stelle auf der Hals-Linie; i0 = erstes Gelenk, prior = Lieblings-Stelle 0..1
local function place(ctx, kind, i0, s0, s1, prior, wf, tf, edges, away)
	local pts = ctx.pts
	-- vorher berechnete Stelle (Spots): spart die Suche, das Band liegt trotzdem auf den echten Teilen
	local known = ctx.id and not ctx.search and Spots[ctx.id] and Spots[ctx.id][kind]
	if known then
		local c, a = Geometry.along(pts, i0, #pts, known[1])
		a = CFrame.fromAxisAngle(Geometry.frame(a), rad(known[2])):VectorToWorldSpace(a)
		local r = Geometry.radius(ctx, c, a)
		local f = r and Geometry.fit(ctx, c, a, wf * r * known[3], tf * r, edges)
		if f then
			f.r, f.spot = r, known
			return f, true
		end
	end
	local best, bs = nil, huge
	local limitOk = false
	for _, wk in { 1, 0.72, 0.5, 0.34 } do
		for is = 0, 10 do
			local s = s0 + (s1 - s0) * is / 10
			local c, a0 = Geometry.along(pts, i0, #pts, s)
			local side = Geometry.frame(a0)
			local r0 = Geometry.radius(ctx, c, a0)
			if r0 then
				for _, deg in TILT do
					local a = CFrame.fromAxisAngle(side, rad(deg)):VectorToWorldSpace(a0)
					local r = if deg == 0 then r0 else Geometry.radius(ctx, c, a)
					if r then
						local t = tf * r
						local f = Geometry.fit(ctx, c, a, wf * r * wk, t, edges)
						if f then
							f.r = r
							f.spot = { s, deg, wk }
							local score = f.gap / t
								+ f.pokes * 2.5
								+ f.hits * 1.5
								+ max(0, f.long - 1.5) * 1.6
								+ f.air / t * 1.6
								+ max(0, f.airMax / t - 1) * 0.5
								+ abs(s - prior) * 0.9
								+ abs(deg) * 0.012
								+ (1 - wk) * 1.1
								+ max(0, f.gap / t - 0.9) * 3
							if away and away(f) then
								score += 4
							end
							if score < bs then
								bs, best = score, f
							end
						end
					end
				end
			end
		end
		if best and best.gap <= best.t * 0.95 and best.air < best.t * 0.4 and best.pokes == 0 and best.hits == 0 then
			limitOk = true
			break
		end
	end
	return best, limitOk
end

local function point(f, p, out, n)
	return f.c + f.u * (p.X + n.X * out) + f.v * (p.Y + n.Y * out)
end

local function ring(ctx, f, width, t, gap, colorOf, mat, role)
	local h = f.h
	local m = #h
	local idx = 0
	for i = 1, m do
		local p, q = h[i], h[i % m + 1]
		local d = q - p
		local L = d.Magnitude
		if L > 1e-3 then
			idx += 1
			local dn = d.Unit
			local n = V2(dn.Y, -dn.X)
			-- Ecken schliessen: so weit verlängern, dass sich die Aussenkanten treffen
			local function ext(o)
				local on = o.Unit
				local cosA = math.clamp(on.X * dn.X + on.Y * dn.Y, -1, 1)
				return (gap + t) * math.tan(min(math.acos(cosA), rad(100)) / 2)
			end
			local e0 = ext(p - h[(i - 2) % m + 1])
			local e1 = ext(h[(i + 1) % m + 1] - q)
			local x = f.u * dn.X + f.v * dn.Y
			local y = f.u * n.X + f.v * n.Y
			local mid = (p + q) / 2 + dn * (e1 - e0) / 2
			local pos = point(f, mid, gap + t / 2, n)
			add(ctx, f.joint, CFrame.fromMatrix(pos, x, y), V3(L + e0 + e1, t, width), colorOf(idx, L), mat, "P", role, { gap = f.gap, unit = f.t })
		end
	end
end

-- Stütz-Punkt der Hülle in eine Richtung (2D)
local function reach(f, dir)
	local best, bv = nil, -huge
	for _, p in f.h do
		local s = p.X * dir.X + p.Y * dir.Y
		if s > bv + 1e-5 then
			bv, best = s, p
		end
	end
	return bv, best
end

-- Punkt auf der Hülle, den ein Strahl aus der Mitte trifft
local function onHull(f, dir)
	local cx, cy = 0, 0
	for _, p in f.h do
		cx += p.X / #f.h
		cy += p.Y / #f.h
	end
	local o = V2(cx, cy)
	local best, bn = huge, dir
	for i = 1, #f.h do
		local p, q = f.h[i], f.h[i % #f.h + 1]
		local d = q - p
		if d.Magnitude > 1e-4 then
			local n = V2(d.Y, -d.X).Unit
			local nd = n:Dot(dir)
			if nd > 1e-5 then
				local s = n:Dot(p - o) / nd
				if s < best then
					best, bn = s, n
				end
			end
		end
	end
	return o + dir * best, bn
end

local function bell(ctx, joint, pos, d, lite)
	add(ctx, joint, CF(pos), V3(d, d, d), GOLD, SMOOTH, "B", "bell")
	if not lite then
		add(ctx, joint, CF(pos - V3(0, d * 0.42, 0)), V3(d, d, d) * 0.36, BLACK, SMOOTH, "B", "bell")
	end
end

local function scarf(ctx, lite)
	local tune = ctx.tune
	local f = place(ctx, "scarf", 2, tune.s0 or 0.02, tune.s1 or 0.9, tune.scarf or 0.4, 0.62, 0.17, if lite then 6 else 8)
	if not f then
		return
	end
	local t = f.t
	local gap = 0.02 * f.r
	ring(ctx, f, f.w, t, gap, function(i)
		return if i % 2 == 0 then WHITE else RED
	end, CLOTH, "scarf")
	ctx.plan.fit = f
	-- Knoten seitlich vorne, zwei Enden hängen aussen am Körper herunter
	local K = 0.34 * f.r
	local p, n, knot
	for _, dir in { V2(0.9, 0.45), V2(0.65, 0.8), V2(0.9, 0.1), V2(0.35, 0.95) } do
		p, n = onHull(f, dir.Unit)
		knot = point(f, p, gap + t * 0.9, n)
		local side = f.v * n.X - f.u * n.Y
		if Geometry.depth(ctx.rest, knot + side * K * 0.5) == 0 and Geometry.depth(ctx.rest, knot - side * K * 0.5) == 0 then
			break
		end
	end
	local nw = f.u * n.X + f.v * n.Y
	local L = 0.95 * f.r
	local tw = 0.36 * f.r
	if not lite then
		add(ctx, f.joint, CFrame.fromMatrix(knot, f.a:Cross(nw).Unit, nw), V3(K * 1.25, t * 1.3, max(K, f.w * 0.62)), RED, CLOTH, "P", "knot")
	end
	-- wie weit müssen die Enden nach aussen kippen, damit sie frei hängen?
	local out = V3(1, 0, 0)
	local list = if lite then { { 0, WHITE, 1 } } else { { -0.55, RED, 1 }, { 0.55, WHITE, 0.82 } }
	for _, e in list do
		local z = knot.Z + e[1] * tw
		local len = L * e[3]
		local ang = rad(4)
		local x0 = knot.X
		for _, c in ctx.convs do
			if abs(c.c.Z - z) < c.r + tw and c.c.Y - c.r < knot.Y and c.c.X + c.r > 0 then
				for _, v in c.verts do
					local dy = knot.Y - v.Y
					if abs(v.Z - z) < tw * 0.8 + c.r * 0.35 and dy > 0.12 * L and dy < len * 1.05 and v.X > x0 - 0.2 * L then
						ang = max(ang, math.atan2(v.X + t * 0.6 - x0, dy))
					end
				end
			end
		end
		-- nachprüfen: Innenseite des Bandes frei von Armen und Beinen, sonst weiter nach aussen
		local dir
		local hangs = false
		for _ = 1, 14 do
			ang = min(ang, rad(82))
			dir = (V3(0, -math.cos(ang), 0) + out * math.sin(ang)).Unit
			local free = true
			local inner = V3(-math.cos(ang), -math.sin(ang), 0) * t * 0.36
			for _, q in { 0.2, 0.45, 0.7, 1 } do
				for _, k in { -0.48, 0, 0.48 } do
					if Geometry.depth(ctx.convs, V3(x0, knot.Y, z + k * tw) + dir * len * q + inner) > 0.02 * f.r then
						free = false
						break
					end
				end
				if not free then
					break
				end
			end
			if free then
				hangs = true
				break
			end
			ang += rad(6)
		end
		if not hangs then
			continue -- kein Platz für dieses Ende
		end
		local y = -dir
		local x = V3(0, 0, 1)
		local cf = CFrame.fromMatrix(V3(x0, knot.Y, z) + dir * len * 0.5, x, y)
		add(ctx, f.joint, cf, V3(tw, len, t * 0.75), e[2], CLOTH, "P", "tail")
	end
	-- Glöckchen vorne unten
	local d = 0.42 * f.r
	local bp, bn = onHull(f, V2(0, 1))
	bell(ctx, f.joint, point(f, bp, gap + t + d * 0.36, bn), d, lite)
end

local function ribbon(ctx, lite)
	local tune = ctx.tune
	local f = place(ctx, "ribbon", 1, tune.r0 or 0.3, tune.r1 or 0.97, tune.ribbon or 0.68, 0.5, 0.11, if lite then 5 else 7)
	if not f then
		return
	end
	local t, gap = f.t, 0.02 * f.r
	ctx.plan.fit = f
	ring(ctx, f, f.w, t, gap, function()
		return RED
	end, SMOOTH, "scarf")
	if not lite then
		ring(ctx, f, f.w * 0.3, t * 1.5, gap, function()
			return GOLD
		end, SMOOTH, "scarf")
	end
	-- Schleife oben, bei Rückenplatten seitlich
	local dir = if f.pokes > 0 or f.sail then V2(0.8, -0.6) else V2(0, -1)
	local p, n = onHull(f, dir)
	local nw = f.u * n.X + f.v * n.Y
	local at = point(f, p, gap + t * 1.5, n)
	local s = math.clamp(f.r * 0.8, 0.05, 2.4)
	local x = f.a:Cross(nw)
	x = if x.Magnitude > 0.05 then x.Unit else f.u
	local cf = CFrame.fromMatrix(at, x, nw)
	for _, k in { -1, 1 } do
		add(ctx, f.joint, cf * CF(k * 0.42 * s, 0.3 * s, 0) * ANG(0, 0, rad(k * 24)), V3(0.72 * s, 0.4 * s, 0.4 * s), RED, SMOOTH, "P", "bow")
	end
	if not lite then
		add(ctx, f.joint, cf * CF(0, 0.2 * s, 0), V3(0.34, 0.42, 0.46) * s, GOLD, SMOOTH, "P", "bow")
	end
	ctx.plan.top = max(ctx.plan.top or 0, at.Y + 0.6 * s)
end

--------------------------------------------------------------------------------
-- Lichter
--------------------------------------------------------------------------------
local function bulb(ctx, joint, pos, d, i, role)
	return add(ctx, joint, CF(pos), V3(d, d, d), LIGHTS[(i - 1) % #LIGHTS + 1], NEON, "B", role or "bulb", { root = 0.3 * d })
end

local function wire(ctx, a, b, w, ta, tb, ca, cb)
	table.insert(ctx.plan.beams, { a = a, b = b, w = w, ta = ta, tb = tb, ca = ca or 0, cb = cb or 0 })
end

-- Kette rund um einen Querschnitt (kurzer Hals)
local function ringLights(ctx, lite)
	local f = place(ctx, "ring", 1, 0.35, 0.97, 0.75, 0.24, 0.17, if lite then 6 else 9)
	if not f then
		return
	end
	ctx.plan.fit = f
	local d = math.clamp(0.34 * f.r, 0.07, 0.8)
	local first, last
	local m = #f.h
	for i = 1, m do
		local p0, p, q = f.h[(i - 2) % m + 1], f.h[i], f.h[i % m + 1]
		local d1, d2 = p - p0, q - p
		local n = (V2(d1.Y, -d1.X).Unit + V2(d2.Y, -d2.X).Unit).Unit
		local b = bulb(ctx, f.joint, point(f, p, d * 0.25, n), d, i)
		if last then
			wire(ctx, last, b, d * 0.3)
		end
		first = first or b
		last = b
	end
	if first and last ~= first then
		wire(ctx, last, first, d * 0.3)
	end
end

-- Kette, die sich um einen langen Hals wickelt
local function lights(ctx, lite)
	local pts = ctx.pts
	local _, _, len = Geometry.along(pts, 2, #pts, 0)
	local cm, am = Geometry.along(pts, 2, #pts, 0.5)
	local rm = Geometry.radius(ctx, cm, am)
	if not rm or len < 2.6 * rm then
		return ringLights(ctx, lite)
	end
	local N = if lite then 6 else 12
	local turns = math.clamp(len / (3.4 * rm), 1.2, if lite then 1.9 else 3.2)
	local step = turns * 2 * math.pi / (N - 1)
	local last, lastR
	local placed = 0
	for i = 1, N do
		Geometry.slice()
		local s = 0.06 + 0.84 * (i - 1) / (N - 1)
		local c, a = Geometry.along(pts, 2, #pts, s)
		local u, v = Geometry.frame(a)
		local phi = (i - 1) * step + 0.5
		local dir = u * math.cos(phi) + v * math.sin(phi)
		local p, n, conv, r = Geometry.exit(ctx.core, c, dir)
		if p and r < 2.6 * rm and Geometry.depth(ctx.rest, p + dir * 0.15 * rm) == 0 then
			local d = math.clamp(0.52 * rm * (0.7 + 0.3 * r / rm), 0.1, 0.9)
			local j = conv.joint
			local b = bulb(ctx, j, p + (n + dir).Unit * d * 0.25, d, i)
			local tan = (v * math.cos(phi) - u * math.sin(phi))
			if last then
				local hs = 4 / 3 * math.tan(min(step, 2.4) / 4)
				wire(ctx, last, b, d * 0.28, last.tan, tan, hs * lastR, hs * (r + d * 0.3))
			end
			b.tan = tan
			last, lastR = b, r + d * 0.3
			placed += 1
		end
	end
	if placed < 3 then
		ringLights(ctx, lite) -- andere Köpfe oder Flossen im Weg
	end
end

--------------------------------------------------------------------------------
-- Horn-Tiere: Kugeln an den Hörnern, Lichter am Kragen
--------------------------------------------------------------------------------
local function hornSides(ctx, pattern)
	local sides = { [-1] = {}, [1] = {} }
	for _, c in ctx.head do
		local n = c.name:lower()
		local x = c.c.X - ctx.hd.cx
		if n:find(pattern) and not n:find("nose") and abs(x) > 0.04 then
			table.insert(sides[if x > 0 then 1 else -1], c)
		end
	end
	return sides
end

local function horns(ctx, lite)
	local hd = ctx.hd
	local sides = hornSides(ctx, "horn")
	local done = 0
	for k, list in sides do
		if #list > 0 then
			-- Punkte auf den Hörnern, vom Kopf weg sortiert
			local best, bs = nil, huge
			for _, c in list do
				for _, q in { 0, -0.3, 0.3 } do
					local ax = if c.size.X >= c.size.Y and c.size.X >= c.size.Z then c.cf.RightVector * c.size.X elseif c.size.Y >= c.size.Z then c.cf.UpVector * c.size.Y else c.cf.LookVector * c.size.Z
					local at = c.c + ax * q
					local p = Geometry.exit(ctx.head, at, V3(0, -1, 0), 0.01)
					if p then
						for _, f in { 1, 0.8, 0.62 } do
							Geometry.slice()
							local d = math.clamp(hd.W * 0.52, 0.1, 1.1) * f
							local center = p - V3(0, d * 0.62, 0)
							local free = Geometry.clear(ctx.convs, center, d)
							local bad = max(0, d * 0.5 - free) / d
							local score = bad * 8 + (1 - f) * 1.2 - abs(at.X) / hd.W * 0.25 + max(0, hd.eye.Y - at.Y) / hd.W
							if score < bs then
								bs, best = score, { p = p, d = d, c = center, bad = bad }
							end
						end
					end
				end
			end
			if best and best.bad < 0.12 then
				done += 1
				local d = best.d
				add(ctx, "Head", CF(best.c), V3(d, d, d), if k > 0 then LIGHTS[4] else LIGHTS[2], NEON, "B", "bauble")
				add(ctx, "Head", CF(best.c + V3(0, d * 0.5, 0)), V3(0.3, 0.26, 0.3) * d, GOLD, SMOOTH, "P", "cap", { root = d })
			end
		end
	end
	return done > 0
end

local function frill(ctx, lite)
	local list = {}
	for _, c in ctx.head do
		local n = c.name:lower()
		if (n:find("frill") or n:find("^fr_[bmst]")) and not n:find("horn") and not n:find("spike") then
			list[#list + 1] = c
		end
	end
	if #list == 0 then
		return false
	end
	local pts = {}
	for _, c in list do
		for _, v in c.verts do
			pts[#pts + 1] = V2(v.X, v.Y)
		end
	end
	local h = Geometry.hull(pts)
	local x0, x1, y0, y1 = huge, -huge, huge, -huge
	for _, p in h do
		x0, x1, y0, y1 = min(x0, p.X), max(x1, p.X), min(y0, p.Y), max(y1, p.Y)
	end
	local o = V2((x0 + x1) / 2, y0 + (y1 - y0) * 0.42)
	local N = if lite then 5 else 9
	local d = math.clamp(ctx.hd.W * 0.2, 0.05, 0.5)
	local last
	for i = 1, N do
		local phi = rad(-18 + 216 * (i - 1) / (N - 1))
		local dir = V2(math.cos(phi), math.sin(phi))
		local best = huge
		for k = 1, #h do
			local p, q = h[k], h[k % #h + 1]
			local e = q - p
			if e.Magnitude > 1e-4 then
				local n = V2(e.Y, -e.X).Unit
				local nd = n:Dot(dir)
				if nd > 1e-5 then
					best = min(best, n:Dot(p - o) / nd)
				end
			end
		end
		-- vom Rand nach innen tasten, bis der Kragen getroffen wird
		for _, f in { 0.94, 0.88, 0.8, 0.7 } do
			local q = o + dir * best * f
			local p, n = Geometry.enter(list, V3(q.X, q.Y, ctx.hd.z0 - 20), V3(0, 0, 1))
			if p and Geometry.depth(ctx.head, p - V3(0, 0, d * 0.4)) == 0 then
				local b = bulb(ctx, "Head", p + V3(0, 0, -d * 0.25), d, i)
				if last then
					wire(ctx, last, b, d * 0.3)
				end
				last = b
				break
			end
		end
	end
	return true
end

--------------------------------------------------------------------------------
-- Drachen
--------------------------------------------------------------------------------
local function longAxis(c)
	local s = c.size
	local l = max(s.X, s.Y, s.Z)
	local ax = if l == s.X then c.cf.RightVector elseif l == s.Y then c.cf.UpVector else c.cf.LookVector
	local second = if l == s.X then max(s.Y, s.Z) elseif l == s.Y then max(s.X, s.Z) else max(s.X, s.Y)
	return ax * l, l, l / max(second, 1e-3)
end

local function wings(ctx, lite)
	local sides = { L = {}, R = {} }
	local convs = { L = {}, R = {} }
	for j, list in ctx.by do
		local k = j:match("^Wing.*([LR])$")
		if k then
			for _, c in list do
				local ax, l, ratio = longAxis(c)
				table.insert(convs[k], c)
				local thin = min(c.size.X, c.size.Y, c.size.Z)
				-- nur Knochen (Stäbe), keine Flughaut
				if ratio > 2.2 and l / max(ratio, 1e-3) < 3 * thin then
					table.insert(sides[k], { c = c, ax = ax, l = l })
				end
			end
		end
	end
	if #convs.L == 0 or #convs.R == 0 then
		return false
	end
	-- winzige Flossen (Schlangen-Drachen): lieber den Hals schmücken
	local wide, z0, z1 = 0, huge, -huge
	for _, c in convs.R do
		for _, v in c.verts do
			wide = max(wide, abs(v.X))
		end
	end
	for _, c in ctx.convs do
		z0, z1 = min(z0, c.c.Z), max(z1, c.c.Z)
	end
	if wide < 0.22 * (z1 - z0) then
		return false
	end
	local N = if lite then 3 else 5
	for _, k in { "L", "R" } do
		local list = sides[k]
		if #list < 3 then
			list = {}
			for _, c in convs[k] do
				local ax, l = longAxis(c)
				list[#list + 1] = { c = c, ax = ax, l = l }
			end
		end
		local cand = {}
		local reachMax = 0
		for _, e in list do
			for _, q in { -0.42, 0, 0.42 } do
				local p = e.c.c + e.ax * q
				if Geometry.depth(convs[k], p) > 0 then
					cand[#cand + 1] = { p = p, c = e.c }
					reachMax = max(reachMax, abs(p.X))
				end
			end
		end
		-- weit auseinander liegende Punkte wählen, dann der Reihe nach verbinden
		local pick = {}
		if #cand == 0 then
			return false
		end
		table.sort(cand, function(a, b)
			return abs(a.p.X) < abs(b.p.X)
		end)
		pick[1] = cand[#cand]
		while #pick < N and #pick < #cand do
			local bp, bd = nil, -1
			for _, q in cand do
				local m = huge
				for _, r in pick do
					m = min(m, (q.p - r.p).Magnitude)
				end
				if abs(q.p.X) < 0.22 * reachMax then
					m *= 0.3
				end
				if m > bd then
					bp, bd = q, m
				end
			end
			if not bp or bd < 0.05 then
				break
			end
			pick[#pick + 1] = bp
		end
		table.sort(pick, function(a, b)
			return abs(a.p.X) < abs(b.p.X)
		end)
		local d = math.clamp(0.09 * reachMax, 0.1, 0.55)
		local last
		for i, q in pick do
			Geometry.slice()
			local p, n, conv = Geometry.exit(convs[k], q.p, V3(0, 1, 0), 0.02)
			if p then
				local b = bulb(ctx, conv.joint, p + V3(0, d * 0.25, 0), d, i + (if k == "R" then 2 else 0))
				-- Draht nur dort, wo er auf dem Flügel liegt
				if last and Geometry.clear(convs[k], (last.w.Position + b.w.Position) / 2, 99) < max(2 * d, 0.1 * reachMax) then
					wire(ctx, last, b, d * 0.3)
				end
				last = b
			end
		end
	end
	return true
end

local function ice(ctx, lite)
	local sides = hornSides(ctx, "^ho[lr]")
	if #sides[1] == 0 or #sides[-1] == 0 then
		sides = hornSides(ctx, "^h%d*ho[lr]")
	end
	if #sides[1] == 0 or #sides[-1] == 0 then
		sides = hornSides(ctx, "horn")
	end
	local W = ctx.hd.W
	for k, list in sides do
		table.sort(list, function(a, b)
			local _, la = longAxis(a)
			local _, lb = longAxis(b)
			return la > lb
		end)
		local spots = {}
		for i = 1, min(2, #list) do
			local ax = longAxis(list[i])
			for _, q in { 0.35, -0.35, 0.05 } do
				spots[#spots + 1] = list[i].c + ax * q
			end
		end
		local made = 0
		for _, at in spots do
			if made >= (if lite then 1 else 2) then
				break
			end
			local p = Geometry.exit(ctx.head, at, V3(0, -1, 0), 0.01)
			if p then
				local len, free = 0, false
				for _, f in { 0.55, 0.4, 0.28 } do
					len = math.clamp(W * f * (if made == 0 then 1 else 0.75), 0.08, 1)
					free = Geometry.clear(ctx.convs, p - V3(0, len * 0.55, 0), 1) > len * 0.1 and Geometry.clear(ctx.convs, p - V3(0, len * 0.95, 0), 1) > 0
					if free then
						break
					end
				end
				local wide = len * 0.3
				if free then
					made += 1
					-- Keil mit der Spitze nach unten
					add(ctx, "Head", CF(p - V3(0, len * 0.42, 0)) * ANG(rad(180), 0, 0), V3(wide, len, wide), ICE, Enum.Material.Glass, "W", "ice", { root = 0.12 * len })
				end
			end
		end
	end
end

--------------------------------------------------------------------------------
-- Zusammenbauen
--------------------------------------------------------------------------------
local BUILD = {
	hat = hat,
	scarf = scarf,
	antlers = antlers,
	nose = nose,
	lights = lights,
	ribbon = ribbon,
	ice = ice,
	horns = function(ctx, lite)
		if not horns(ctx, lite) then
			antlers(ctx, lite)
		end
	end,
	frill = function(ctx, lite)
		if not frill(ctx, lite) then
			ringLights(ctx, lite)
		end
	end,
	wings = function(ctx, lite)
		if not wings(ctx, lite) then
			lights(ctx, lite)
		end
	end,
	flakes = function(ctx, lite)
		ctx.plan.flakes = not lite
	end,
}

function Outfits.plan(ctx, items: { string }, lite: boolean, id: string?)
	ctx.plan = { parts = {}, beams = {}, flakes = false, sleigh = nil }
	ctx.id = id
	ctx.tune = (id and Tuning[id]) or {}
	ctx.hd = ctx.hd or measureHead(ctx)
	for _, name in items do
		local fn = BUILD[name]
		if fn then
			fn(ctx, lite)
		end
	end
	return ctx.plan
end

return Outfits
