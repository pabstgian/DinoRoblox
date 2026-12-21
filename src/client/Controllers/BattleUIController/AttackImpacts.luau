--!nonstrict
--[[
	BattleUIController/AttackImpacts.luau – Einschläge und Ablauf der Signatur-Angriffe (19.12.2026).

	Verbindet die Angaben aus Shared.Animations.AttackSignatures mit den Szenen (AttackScenes, AttackScenes2,
	AttackScenes3). Aufgerufen von AttackFx:
	    Impacts.cast(ctx, sig, isSuper)            beim Ausholen: Szenen, die genau bei ctx.dur einschlagen
	    Impacts.hit(ctx, sig, isSuper)             am Marker "Impact": grosser Einschlag
	    Impacts.small(ctx, sig, power)             Normalangriff und weitere Marker: kleine Fassung
	sig = { scenes = { { form, kind, el, … } }, hits = { "crater", … }, mini = { form, … } }
]]

local F = require(script.Parent:WaitForChild("AttackForge"))
local Kit = F.Kit
local SCENES = {}
for _, name in { "AttackScenes", "AttackScenes2", "AttackScenes3" } do
	for key, fn in require(script.Parent:WaitForChild(name)) do
		if string.sub(key, 1, 1) ~= "_" then
			SCENES[key] = fn
		end
	end
end

local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, max, min, floor = math.sin, math.cos, math.max, math.min, math.floor
local PI = math.pi
local TAU = PI * 2
local UP = Vector3.yAxis
local seg, out, inn, back, rnd = F.seg, F.out, F.inn, F.back, F.rnd
local M = Enum.Material

local Impacts = {}
Impacts.SCENES = SCENES

local H = {}
Impacts.HITS = H

--- Ebene quer zur Kamera am Punkt p (damit flache Formen immer gut zu sehen sind); -Z zeigt zur Kamera.
local function toCamera(p)
	local cam = workspace.CurrentCamera
	local c = if cam then cam.CFrame.Position else p + V3(0, 10, 30)
	if (c - p).Magnitude < 0.5 then
		c = p + V3(0, 5, 20)
	end
	return CFrame.lookAt(p, c)
end

--- 3D-Zackenstern: lange Spitzen schiessen kurz aus dem Treffpunkt.
local function star(ctx, p, R, n, sec)
	local pal = F.pal(ctx)
	local g = F.group(ctx, toCamera(p), R)
	n = ctx.n(n)
	for i = 1, n do
		local long = if i % 2 == 0 then 1.9 else 1.15
		g:tri(ANG(0, 0, i / n * TAU + rnd(-0.12, 0.12)) * CF(0, 0.32, 0) * ANG(0, PI * 0.5, 0), 0.3, long * rnd(0.85, 1.2), 0.12, pal[if i % 2 == 0 then 6 else 5], M.Neon, 0.05)
	end
	local cf = g.cf
	F.run(ctx, sec or 0.2, function(k)
		g:set(cf * ANG(0, 0, k * 0.25), R * (0.35 + 0.95 * out(k)))
		g:alpha(k * k)
	end, function()
		g:free()
	end)
end
Impacts.star = star

-------------------------------------------------------------------------------- Einschläge
--- Krater: Bodenplatten klappen rund um das Ziel hoch, Brocken und Staub.
function H.crater(ctx, R)
	local base = F.base(ctx)
	local gc, gm = F.ground(ctx)
	local pal = F.pal(ctx)
	local n = if ctx.q >= 2 then 10 elseif ctx.q == 1 then 8 else 5
	local list = {}
	local r0 = ctx.tgtReach * 0.4 + R * 0.9
	for i = 1, n do
		local g = F.group(ctx, base * CF(0, -R * 2, 0), 1)
		local w, l = r0 * TAU / n * rnd(0.8, 1.05), R * rnd(0.7, 1.1)
		g:add("Block", V3(w, R * 0.28, l), CF(0, 0, -l * 0.5), gc:Lerp(Color3.new(0, 0, 0), (i % 3) * 0.1), gm, 0)
		g:add("Block", V3(w * 0.9, R * 0.1, l * 0.16), CF(0, R * 0.14, -l * 0.05), pal[3], M.SmoothPlastic, 0.15)
		table.insert(list, { g = g, cf = base * ANG(0, i / n * TAU + rnd(-0.1, 0.1), 0) * CF(0, 0, -r0 * 0.72), a = rnd(0.5, 0.95), h = R * 0.5 })
	end
	F.run(ctx, 0.75, function(_, t)
		local up = max(back(seg(t, 0, 0.14)), 0) - 1.3 * inn(seg(t, 0.45, 0.75))
		for _, e in list do
			e.g:set(e.cf * CF(0, (up - 1) * e.h + R * 0.08, 0) * ANG(e.a * max(up, 0), 0, 0))
		end
	end, function()
		for _, e in list do
			e.g:free()
		end
	end)
	F.shards(ctx, ctx.ground() + V3(0, 0.4, 0), 14, { size = R * 0.26, speed = 11 + R, up = 15 + R * 1.4, colors = { gc, gc, pal[2] }, mat = gm, shape = "chunk", grav = 75, life = 0.95, ground = ctx.ground().Y, ring = true, radius = R * 0.6 })
	F.puff(ctx, ctx.ground() + V3(0, 0.6, 0), "dust", 12, R * 1.3, 10 + R)
end

--- Beben: drei Ringe aus Blöcken springen nacheinander nach aussen hoch.
function H.quake(ctx, R)
	-- bei Riesen nicht bis vor die Kamera: Breite und Höhe der Wellen gedeckelt
	R = min(R, 13)
	local base = F.base(ctx)
	local gc, gm = F.ground(ctx)
	local pal = F.pal(ctx)
	local rings = if ctx.q < 1 then 2 else 3
	local g = F.group(ctx, base, 1)
	local info = {}
	for r = 1, rings do
		local rad = ctx.tgtReach * 0.35 + R * (0.35 + r * 0.8)
		local n = floor((if ctx.q >= 2 then 8 else 6) + r * 2)
		for i = 1, n do
			local w = rad * TAU / n * 0.86
			g:add("Block", V3(w, R * 1.1, R * 0.42), CF(), if i % 4 == 0 then pal[2] else gc:Lerp(Color3.new(0, 0, 0), (i % 3) * 0.08), gm, 0)
			table.insert(info, { cf = base * ANG(0, (i + r * 0.5) / n * TAU, 0) * CF(0, 0, -rad) * ANG(-0.25, rnd(-0.12, 0.12), 0), t = (r - 1) * 0.085, h = R * (1.15 - r * 0.2) * rnd(0.7, 1.15) })
		end
	end
	F.run(ctx, 0.62, function(_, t)
		local cfs = {}
		for i, e in info do
			local k = seg(t, e.t, e.t + 0.4)
			cfs[i] = e.cf * CF(0, sin(k * PI) * e.h - R * 0.62, 0)
		end
		workspace:BulkMoveTo(g.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end, function()
		g:free()
	end)
	F.puff(ctx, ctx.ground() + V3(0, 0.5, 0), "dust", 14, R * 1.5, 14 + R * 1.5)
end

--- Wasserkrone: Säulenkranz aus Wasser mit Tropfen.
function H.crown(ctx, R)
	local base = F.base(ctx)
	local pal = F.pal(ctx)
	local n = if ctx.q >= 2 then 14 elseif ctx.q == 1 then 10 else 7
	local g = F.group(ctx, base, R)
	for i = 1, n do
		local d = ANG(0, i / n * TAU, 0) * CF(0, 0, -0.95) * ANG(-0.35, 0, 0)
		local h = rnd(1, 1.7)
		g:add("Block", V3(0.46, h, 0.2), d * CF(0, h * 0.5, 0), pal[3 + i % 2], M.SmoothPlastic, 0.25)
		g:add("Ball", V3(0.42, 0.42, 0.42), d * CF(0, h, 0), pal[6], M.SmoothPlastic, 0.1)
	end
	F.run(ctx, 0.5, function(k, t)
		local up = sin(min(k * 1.15, 1) * PI)
		g:set(base * CF(0, -R * 1.7 * (1 - up), 0), R * (0.75 + 0.75 * out(k)))
		g:alpha(inn(k))
	end, function()
		g:free()
	end)
	F.shards(ctx, ctx.ground() + V3(0, R * 0.5, 0), 20, { el = "water", size = R * 0.3, speed = 12 + R, up = 17 + R * 1.4, life = 0.9, ground = ctx.ground().Y, ring = true })
	F.puff(ctx, ctx.tgt(), "snow", 7, R * 1.1, 9)
end

--- Splitter-Nova: Kristallspitzen schiessen kugelförmig aus dem Ziel und zerspringen.
function H.nova(ctx, R, el)
	local c = ctx.tgt()
	local pal = F.pal(ctx)
	local e = F.el(if el == "ice" or el == "snow" then "ice" else "crystal")
	local n = if ctx.q >= 2 then 13 elseif ctx.q == 1 then 9 else 6
	local g = F.group(ctx, CF(c), R)
	for i = 1, n do
		-- gleichmässig auf der Kugel verteilt
		local y = 1 - (i - 0.5) / n * 1.5
		local a = i * 2.4
		local s = math.sqrt(max(1 - y * y, 0))
		local d = V3(cos(a) * s, y, sin(a) * s)
		local cf = CFrame.lookAt(V3(), d) * ANG(-PI * 0.5, 0, 0)
		g:tri(cf * CF(0, 0.45, 0), 0.42, rnd(1, 1.9), 0.3, pal[3 + i % 4], if i % 3 == 0 then e.edge else e.mat, e.tr)
	end
	F.run(ctx, 0.16, function(k)
		g:set(CF(c), R * (0.25 + 0.95 * max(back(k), 0)))
	end, function()
		g:burst(c, { speed = 18 + R * 1.2, up = 6, grav = e.grav, life = 0.65, ground = ctx.ground().Y })
	end)
	F.shards(ctx, c, 10, { el = if el == "ice" or el == "snow" then "ice" else "crystal", size = R * 0.24, speed = 16 + R, life = 0.8, ground = ctx.ground().Y })
	F.puff(ctx, c, if el == "ice" or el == "snow" then "snow" else "star", 8, R * 0.8, 12)
end

--- Feuerball: glühende Kugeln blähen sich auf, dunkler Rauch, Glutbrocken.
function H.blast(ctx, R)
	local c = ctx.tgt()
	local pal = F.pal(ctx)
	local n = if ctx.q >= 2 then 8 elseif ctx.q == 1 then 6 else 4
	for i = 1, n do
		local d = Kit.randDir(0.5)
		local g = F.group(ctx, CF(c), 1)
		local s = R * rnd(0.8, 1.5)
		g:add("Ball", V3(1, 1, 1) * s, CF(), pal[3 + i % 3], M.Neon, 0.12)
		F.run(ctx, rnd(0.28, 0.42), function(k)
			local p = c + d * R * 1.25 * out(k)
			g:set(CF(p), 0.25 + 1.05 * out(k))
			if g.parts[1] then
				g.parts[1].Color = pal[5]:Lerp(pal[1], k)
			end
			g:alpha(inn(k))
		end, function()
			g:free()
		end)
	end
	F.puff(ctx, c, "fire", 10, R * 1.3, 12)
	F.puff(ctx, c + V3(0, R * 0.4, 0), "gas", 6, R * 1.5, 8, { color = pal[1], life = 1.1 })
	F.shards(ctx, c, 12, { el = "lava", size = R * 0.24, speed = 15 + R, up = 13 + R, life = 0.85, ground = ctx.ground().Y })
end

--- Windstoss: gebogene Luftklingen drehen sich weg, Blätter und Staub.
function H.gust(ctx, R)
	local c = ctx.tgt()
	local pal = F.pal(ctx)
	for i = 1, ctx.n(5) do
		local arc = Kit.arc(ctx, CF(c) * ANG(rnd(-0.6, 0.6), i * 1.3, rnd(-0.5, 0.5)) * ANG(PI * 0.5, 0, 0), R * rnd(0.8, 1.3), 0, 2.6, R * 0.2, pal[4 + i % 3], { mode = "moon", life = 0.6, coreColor = pal[6] })
		local cf0 = arc.part.CFrame
		Kit.animate(arc.part, 0.45, function(e)
			arc.part.CFrame = cf0 * ANG(0, 0, 3.5 * e)
		end, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		Kit.wipe(arc, 0.45)
	end
	F.shards(ctx, c, 16, { el = "feather", size = R * 0.34, speed = 15 + R * 1.2, up = 8, life = 1 })
	F.puff(ctx, c, "wind", 9, R * 1.2, 14)
end

--- Entladung: Blitze springen vom Ziel in alle Richtungen.
function H.zap(ctx, R)
	local c = ctx.tgt()
	local pal = F.pal(ctx)
	for i = 1, ctx.n(7) do
		local a = i / 7 * TAU
		local to = ctx.ground() + V3(cos(a), 0, sin(a)) * (ctx.tgtReach * 0.4 + R * rnd(1, 1.9)) + V3(0, rnd(0, 1.4) * R, 0)
		ctx.later((i % 3) * 0.05, function()
			Kit.lightning(ctx, c, to, pal[4 + i % 3], R * 0.09, R * 0.32, 0.2)
		end)
	end
	F.shards(ctx, c, 10, { el = "storm", size = R * 0.2, speed = 20 + R, up = 5, life = 0.45 })
	F.puff(ctx, c, "spark", 12, R, 18)
end

--- Die Luft zerspringt wie Glas: Scherben stehen kurz im Bild und fallen dann.
function H.glass(ctx, R)
	local c = ctx.tgt()
	local pal = F.pal(ctx)
	local cam = toCamera(c + ctx.dir * -R * 0.2)
	local rings, per = 2, if ctx.q >= 2 then 8 else 6
	local g = F.group(ctx, cam, R)
	for r = 1, rings do
		for i = 1, per do
			local a = (i + r * 0.5) / per * TAU + rnd(-0.1, 0.1)
			local rad = r * 0.78 - 0.1
			local h = 0.72 * rnd(0.8, 1.2)
			g:tri(ANG(0, 0, a) * CF(0, rad - h * 0.5, 0) * ANG(0, PI * 0.5, 0) * (if (i + r) % 2 == 0 then CF() else CF(0, h, 0) * ANG(PI, 0, 0)), 0.72 * r ^ 0.5, h, 0.05, pal[4 + i % 3], M.Glass, 0.35)
		end
	end
	for i = 1, per do
		g:add("Block", V3(0.04, rnd(1.2, 1.9), 0.04), ANG(0, 0, (i + 0.25) / per * TAU) * CF(0, 0.85, 0), pal[6], M.Neon, 0)
	end
	F.run(ctx, 0.15, function(k)
		g:set(cam, R * (0.7 + 0.4 * out(k)))
	end, function()
		g:burst(c - cam.LookVector * R, { speed = 7 + R * 0.6, up = 3, grav = 55, life = 0.8, ground = ctx.ground().Y, dir = cam.LookVector, push = 5 })
	end)
end

--- Riesige Schnitte über Kreuz.
function H.cut(ctx, R)
	local c = ctx.tgt()
	local pal = F.pal(ctx)
	local cam = toCamera(c)
	for i, a in { 0.65, -0.65, 0.05 } do
		if i < 3 or ctx.q >= 2 then
			ctx.later((i - 1) * 0.05, function()
				local g = F.group(ctx, cam * ANG(0, 0, a + PI * 0.5), R)
				g:tri(ANG(0, PI * 0.5, 0), 0.34, 2.7, 0.06, pal[6], M.Neon, 0)
				g:tri(ANG(0, PI * 0.5, 0) * ANG(PI, 0, 0), 0.34, 2.7, 0.06, pal[6], M.Neon, 0)
				g:tri(CF(0, 0, 0.1) * ANG(0, PI * 0.5, 0), 0.62, 2.4, 0.04, pal[3], M.SmoothPlastic, 0.3)
				g:tri(CF(0, 0, 0.1) * ANG(0, PI * 0.5, 0) * ANG(PI, 0, 0), 0.62, 2.4, 0.04, pal[3], M.SmoothPlastic, 0.3)
				local cf0 = g.cf
				F.run(ctx, 0.24, function(k)
					g:set(cf0, R * (0.5 + 0.8 * out(min(k * 2.2, 1))))
					g:alpha(inn(k))
				end, function()
					g:free()
				end)
			end)
		end
	end
	F.shards(ctx, c, 10, { el = "crystal", size = R * 0.2, speed = 20 + R, up = 5, life = 0.5 })
	F.puff(ctx, c, "spark", 10, R * 0.9, 18)
end

--- Zahnsplitter und Riss, zwei Sicheln schliessen sich.
function H.bite(ctx, R)
	local c = ctx.tgt()
	local pal = F.pal(ctx)
	local cam = toCamera(c)
	for _, sy in { 1, -1 } do
		local arc = Kit.arc(ctx, cam * CF(0, sy * R * 0.25, 0), R * 1.35, if sy > 0 then 0.35 else -0.35, if sy > 0 then PI - 0.35 else -PI + 0.35, R * 0.3, pal[4], { mode = "moon", life = 0.5, coreColor = pal[6] })
		local cf0 = arc.part.CFrame
		Kit.animate(arc.part, 0.12, function(e)
			arc.part.CFrame = cf0 * CF(0, -sy * R * 0.9 * e, 0)
		end)
		Kit.wipe(arc, 0.3)
	end
	F.shards(ctx, c, 14, { el = "bone", size = R * 0.26, speed = 14 + R, up = 10, life = 0.75, ground = ctx.ground().Y })
	F.puff(ctx, c, "spark", 8, R * 0.8, 15)
end

--- Klecks: zähe Kugeln klatschen auf, Blasen steigen.
function H.splat(ctx, R)
	local c = ctx.tgt()
	local pal = F.pal(ctx)
	F.shards(ctx, c, 22, { el = "gas", shape = "drop", size = R * 0.42, speed = 13 + R, up = 12 + R * 0.8, grav = 65, life = 0.9, ground = ctx.ground().Y, mat = M.SmoothPlastic, tr = 0.1 })
	for i = 1, ctx.n(6) do
		local g = F.group(ctx, CF(c), 1)
		g:add("Ball", V3(1, 1, 1) * R * rnd(0.3, 0.65), CF(), pal[3 + i % 3], M.SmoothPlastic, 0.2)
		local d = V3(cos(i * 1.1), 0, sin(i * 1.1)) * R * rnd(0.5, 1.2)
		ctx.later(i * 0.05, function()
			F.run(ctx, 0.55, function(k)
				g:set(CF(c + d + V3(sin(k * 9 + i) * R * 0.1, R * 1.5 * k - R * 0.3, 0)), 0.3 + 0.8 * out(k))
			end, function()
				g:burst(c + d, { speed = 5, life = 0.15 })
			end)
		end)
	end
	F.puff(ctx, c, "gas", 12, R * 1.5, 8, { life = 1.2 })
end

--- Blüte: Blätter und Ranken öffnen sich spiralförmig.
function H.bloom(ctx, R)
	local base = F.base(ctx)
	local pal = F.pal(ctx)
	local n = if ctx.q >= 2 then 12 elseif ctx.q == 1 then 9 else 6
	local list = {}
	for i = 1, n do
		local g = F.group(ctx, base, R)
		local inner = i % 2 == 0
		g:tri(ANG(0, PI * 0.5, 0), if inner then 0.8 else 1.05, if inner then 1.2 else 1.9, 0.09, pal[if inner then 5 else 3], M.SmoothPlastic, 0)
		g:tri(CF(0, 0, -0.03) * ANG(0, PI * 0.5, 0), 0.26, if inner then 1 else 1.6, 0.12, pal[6], M.SmoothPlastic, 0)
		table.insert(list, { g = g, cf = base * ANG(0, i / n * TAU, 0) * CF(0, 0.1, -R * 0.3), o = if inner then 0.65 else 1.15 })
	end
	F.run(ctx, 0.5, function(_, t)
		local k = max(back(seg(t, 0, 0.26)), 0)
		for _, e in list do
			e.g:set(e.cf * ANG(-e.o * k, 0, 0), R * (0.3 + 0.8 * min(k, 1.05)))
		end
	end, function()
		for _, e in list do
			e.g:burst(ctx.ground() + V3(0, R * 0.2, 0), { speed = 9, up = 8, grav = 10, life = 0.8 })
		end
	end)
	F.shards(ctx, ctx.tgt(), 18, { el = "leaf", size = R * 0.3, speed = 12 + R, up = 11, life = 1.2 })
	F.puff(ctx, ctx.tgt(), "leaf", 6, R, 9)
end

--- Sog: alles wird in eine dunkle Kugel gezogen, dann Gegenstoss.
function H.implode(ctx, R)
	local c = ctx.tgt()
	local pal = F.pal(ctx)
	local g = F.group(ctx, CF(c), 1)
	g:add("Ball", V3(1, 1, 1) * R * 1.5, CF(), Color3.new(0.03, 0.01, 0.06), M.SmoothPlastic, 0)
	local info = {}
	for i = 1, ctx.n(16) do
		local w = R * rnd(0.12, 0.3)
		g:add("Block", V3(w * 0.5, w * 0.5, w * 3.4), CF(c), pal[3 + i % 4], M.Neon, 0.05)
		info[i] = { d = Kit.randDir(0.2), r = R * rnd(1.6, 2.8) }
	end
	F.run(ctx, 0.24, function(k)
		local cfs = { CF(c) }
		for i, e in info do
			local p = c + e.d * e.r * (1 - inn(k)) + e.d:Cross(UP) * sin(k * 3) * R * 0.5
			cfs[i + 1] = CFrame.lookAt(p, c + V3(0, 0.01, 0))
		end
		workspace:BulkMoveTo(g.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		g.parts[1].Size = V3(1, 1, 1) * R * (0.4 + 1.3 * sin(k * PI * 0.85))
	end, function()
		g:burst(c, { speed = 24 + R * 1.5, up = 2, grav = 0, life = 0.45 })
		star(ctx, c, R, 10, 0.18)
		F.puff(ctx, c, "gas", 9, R * 1.5, 14, { color = pal[1] })
	end)
end

--- Lichtsäule: Blöcke steigen in einer Spirale auf, Strahlenkranz.
function H.column(ctx, R)
	local base = F.base(ctx)
	local pal = F.pal(ctx)
	local n = if ctx.q >= 2 then 22 elseif ctx.q == 1 then 14 else 8
	local g = F.group(ctx, base, 1)
	local info = {}
	for i = 1, n do
		local s = R * rnd(0.14, 0.34)
		g:add("Block", V3(s, s * rnd(2, 4.5), s), base, pal[4 + i % 3], M.Neon, 0.08)
		info[i] = { a = i * 1.1, r = R * rnd(0.45, 1.2), t = rnd(0, 0.16), v = rnd(0.8, 1.25) }
	end
	local top = ctx.tgtHeight + R * 2.6
	F.run(ctx, 0.75, function(_, t)
		local cfs = {}
		for i, e in info do
			local k = seg(t, e.t, e.t + 0.55 / e.v)
			local a = e.a + t * 5
			cfs[i] = base * CF(cos(a) * e.r * (1 - 0.5 * k), -R + (top + R) * out(k), sin(a) * e.r * (1 - 0.5 * k)) * ANG(0, -a, 0)
			g.parts[i].Transparency = 0.08 + 0.92 * inn(k)
		end
		workspace:BulkMoveTo(g.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end, function()
		g:free()
	end)
	F.puff(ctx, ctx.tgt(), "star", 9, R * 0.9, 14)
end

-------------------------------------------------------------------------------- Ablauf
local function play(ctx, spec)
	local fn = SCENES[spec.form]
	if fn == nil then
		warn(`[AttackFx] Szene {tostring(spec.form)} fehlt`)
		return
	end
	local ok, err = pcall(fn, ctx, spec)
	if not ok then
		warn(`[AttackFx] Szene {spec.form}: {tostring(err)}`)
	end
end

--- Kopie des Kontexts mit getauschten Farben (zweite Szene, zweiter Elternteil eines Hybrids).
local function swapped(ctx)
	if ctx.variant == "Shadow" then
		return ctx
	end
	local c = table.clone(ctx)
	c.c1, c.c2, c.pal = ctx.c2, ctx.c1, nil
	return c
end

local function grown(spec, k)
	local s = table.clone(spec)
	s.scale = (s.scale or 1) * k
	return s
end

--- Super: das Bild wird beim Ausholen dunkler und satter, beim Einschlag schnappt es zurück (nur eigene Arena).
--- Die Oberfläche (Kreise zum Tippen, Block-Warnung) liegt darüber und bleibt unverändert hell.
local function gloom(ctx)
	if not ctx.screen or ctx.q < 1 then
		return
	end
	local span = min(ctx.dur * 0.8, 1)
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "AttackGloom"
	cc.Parent = game:GetService("Lighting")
	ctx.add(cc)
	local dark = Color3.new(0.74, 0.72, 0.82):Lerp(ctx.c1, 0.12)
	ctx.later(ctx.dur - span, function()
		F.run(ctx, span, function(k)
			cc.TintColor = Color3.new(1, 1, 1):Lerp(dark, F.io(k))
			cc.Contrast = 0.12 * k
			cc.Saturation = 0.15 * k
		end, function()
			F.run(ctx, 0.22, function(k)
				cc.TintColor = dark:Lerp(Color3.new(1, 1, 1), out(k))
				cc.Brightness = 0.1 * (1 - k)
				cc.Contrast = 0.12 * (1 - k)
				cc.Saturation = 0.15 * (1 - k)
			end, function()
				cc:Destroy()
			end)
		end)
	end)
end

--- Ausholen: Szenen starten. Handy klein (q 0): nur die erste Szene.
function Impacts.cast(ctx, sig, isSuper)
	local k = if isSuper then 1.2 else 1
	local scenes = sig.scenes
	if isSuper then
		gloom(ctx)
	end
	if isSuper and SCENES.spirit and scenes[1].form ~= "spirit" then
		play(ctx, { form = "spirit" })
	end
	play(ctx, if k ~= 1 then grown(scenes[1], k) else scenes[1])
	-- sehr kurze Auslösung (< 0,35 s): eine Szene genügt, sonst wird es unlesbar
	if scenes[2] and ctx.q >= 1 and ctx.dur >= 0.35 then
		-- own=1: zweite Szene behält die Hauptfarbe (z. B. Flutwelle beim Megalodon)
		play(if scenes[2].own then ctx else swapped(ctx), grown(scenes[2], k * (sig.second or 0.9)))
	end
end

--- Grosser Einschlag am ersten Marker.
function Impacts.hit(ctx, sig, isSuper)
	local R = F.size(ctx) * (if isSuper then 1.25 else 0.95)
	star(ctx, ctx.tgt(), R * 1.1, 10, 0.2)
	local count = if ctx.q < 1 then 1 elseif isSuper then 3 else 2
	local el = sig.scenes[1] and sig.scenes[1].el
	for i, name in sig.hits do
		if i <= count and H[name] then
			local function go()
				local ok, err = pcall(H[name], if i == 1 then ctx else swapped(ctx), R * (if i == 1 then 1 else 0.85), el)
				if not ok then
					warn(`[AttackFx] Einschlag {name}: {tostring(err)}`)
				end
			end
			if i == 1 then
				go()
			else
				ctx.later(0.07 * (i - 1), go)
			end
		end
	end
	if isSuper then
		-- Nachbeben: zweite, weite Welle
		ctx.later(0.16, function()
			if ctx.q >= 1 then
				H.quake(ctx, R * 1.15)
			end
			star(ctx, ctx.tgt(), R * 1.7, 8, 0.26)
		end)
	end
end

--- Kleine Fassung: Normalangriff und weitere Marker. power 0,5..1.
function Impacts.small(ctx, sig, power)
	local mini = sig.mini or sig.scenes[1]
	ctx.small = true
	local c = table.clone(ctx)
	c.dur = 0.075
	c.q = max(min(ctx.q, 2) - 1, 0)
	play(c, grown(mini, 0.58 * power))
	local R = F.size(ctx) * 0.5 * power
	ctx.later(0.06, function()
		star(ctx, ctx.tgt(), R * 0.95, 8, 0.15)
		F.shards(ctx, ctx.tgt(), 7, { el = mini.el, size = R * 0.3, speed = 12 + R, up = 8, life = 0.5, ground = ctx.ground().Y })
		F.puff(ctx, ctx.tgt(), F.el(mini.el).puff, 3, R * 0.8, 8)
	end)
end

return Impacts
