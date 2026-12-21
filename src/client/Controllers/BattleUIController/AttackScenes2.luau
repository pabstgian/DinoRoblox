--!nonstrict
--[[
	BattleUIController/AttackScenes2.luau – Angriffs-Szenen Teil 2: Naturgewalten (19.12.2026).
	Gleiche Regeln wie AttackScenes.luau: S.<name>(ctx, o), Einschlag genau bei ctx.dur, räumt selbst auf.
	Geschosse und Scheiben stehen in AttackScenes3.luau.
]]

local F = require(script.Parent:WaitForChild("AttackForge"))
local Kit = F.Kit
local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, max, min, abs, floor = math.sin, math.cos, math.max, math.min, math.abs, math.floor
local PI = math.pi
local TAU = PI * 2
local UP = Vector3.yAxis
local seg, out, inn, io, back, rnd = F.seg, F.out, F.inn, F.io, F.back, F.rnd
local M = Enum.Material

local S = {}

local function at(ctx, start, fn)
	if start <= 0.02 then
		fn(0)
	else
		ctx.later(start, function() fn(start) end)
	end
end

-------------------------------------------------------------------------------- Stacheln aus dem Boden
-- kind: "spike" (Pyramide), "plate" (Rückenplatte), "pillar" (Säule), "thorn" (gebogen), "crystal" (schräg, dick)
local function growth(g, kind, h, w, pal, el, i)
	if kind == "plate" then
		g:tri(CF(), w * 1.7, h, w * 0.4, pal[2 + i % 2], el.mat, el.tr)
		g:tri(CF(), w * 1.1, h * 0.72, w * 0.5, pal[5], el.edge, 0.05)
	elseif kind == "pillar" then
		g:add("Block", V3(w, h, w), CF(0, h * 0.5, 0), pal[2 + i % 2], el.mat, el.tr)
		g:add("Block", V3(w * 1.12, h * 0.1, w * 1.12), CF(0, h * 0.97, 0), pal[5], el.edge, 0)
	elseif kind == "thorn" then
		g:horn(CF(), h * 1.15, w * 0.75, 0.9, 5, pal[2], pal[6], el.mat, el.tr)
	elseif kind == "crystal" then
		g:add("Block", V3(w * 0.8, h * 0.72, w * 0.8), CF(0, h * 0.36, 0) * ANG(0, 0.6, 0), pal[3], el.mat, el.tr)
		g:spike(CF(0, h * 0.72, 0) * ANG(0, 0.6, 0), w * 0.8, h * 0.42, pal[5], el.mat, el.tr)
		g:tri(CF(w * 0.5, 0, 0) * ANG(0, 0, -0.35), w * 0.6, h * 0.55, w * 0.5, pal[6], el.edge, 0.1)
	else
		g:spike(CF(), w * 1.2, h, pal[3], el.mat, el.tr)
		g:tri(ANG(0, 0.8, 0), w * 0.7, h * 0.62, w * 0.6, pal[5], el.edge, 0.05)
	end
end
S._growth = growth

-- pattern: "row" (Reihe läuft zum Ziel), "ring" (Kranz schliesst sich), "fan" (Fächer), "cross" (Kreuz), "zig" (Zickzack)
function S.spikes(ctx, o)
	local el = F.el(o.el or "rock")
	local R = F.size(ctx) * (o.scale or 1)
	local T = ctx.dur
	local pattern = o.pattern or "row"
	local line = pattern == "row" or pattern == "zig"
	local n = o.n or (if line then 7 else 8)
	if ctx.q < 2 then
		n = max(4, floor(n * (if ctx.q < 1 then 0.6 else 0.8)))
	end
	local travel = min(T * 0.85, if line then 0.62 else 0.5)
	at(ctx, T - travel, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		local base = F.base(ctx)
		local gc, gm = F.ground(ctx)
		local all = {}
		for i = 1, n do
			local k = i / n
			local cf, h, when
			if pattern == "ring" then
				cf = base * ANG(0, k * TAU, 0) * CF(0, 0, ctx.tgtReach * 0.5 + R * 0.95) * ANG(-0.5, 0, 0)
				h, when = R * 1.7, live * (0.15 + 0.75 * ((i % 2) * 0.35 + k * 0.5))
			elseif pattern == "fan" then
				local a = (k - 0.5 - 0.5 / n) * 1.7
				cf = base * CF(0, 0, R * 0.9) * ANG(0, a, 0) * CF(0, 0, -R * 1.5) * ANG(-0.55, 0, -a * 0.2)
				h, when = R * (2.2 - abs(a) * 0.5), live * (0.35 + 0.6 * abs(a))
			elseif pattern == "cross" then
				local far = 1 - floor((i - 1) / 4) / max(floor((n - 1) / 4), 1)
				cf = base * ANG(0, (i % 4) * PI * 0.5 + PI * 0.25, 0) * CF(0, 0, R * (0.5 + 1.9 * far)) * ANG(-0.4, 0, 0)
				h, when = R * (1.1 + 0.9 * (1 - far)), live * (0.95 - 0.7 * far)
			else
				local p = F.along(ctx, 0.15 + 0.85 * k, if pattern == "zig" then (if i % 2 == 0 then 1 else -1) * R * 0.75 * (1 - k * 0.8) else rnd(-0.15, 0.15) * R)
				cf = CFrame.lookAt(p, p + ctx.dir) * ANG(-0.25 - rnd(0, 0.2), 0, rnd(-0.2, 0.2))
				h, when = R * (0.7 + 1.5 * k * k), live * (0.05 + 0.95 * (k - 1 / n) / max(1 - 1 / n, 0.1))
			end
			local g = F.group(ctx, cf, 1)
			growth(g, o.kind or "spike", h, R * (0.42 + 0.1 * h / R), pal, el, i)
			g:set(cf * CF(0, -h * 1.3, 0))
			table.insert(all, { g = g, cf = cf, h = h, t = min(when, live - 0.05) })
		end
		F.run(ctx, live + 0.14, function(_, t)
			for _, e in all do
				if t >= e.t and not e.done then
					if not e.hit then
						e.hit = true
						F.shards(ctx, e.cf.Position + V3(0, 0.3, 0), 3, { size = R * 0.16, speed = 6 + R * 0.5, up = 9 + R * 0.6, colors = { gc, gc }, mat = gm, shape = "chunk", grav = 70, life = 0.5, ground = ctx.ground().Y })
					end
					local k = seg(t, e.t, e.t + 0.12)
					e.g:set(e.cf * CF(0, -e.h * 1.3 * (1 - max(back(k), 0)), 0))
					e.done = k >= 1
				end
			end
		end, function()
			ctx.later(0.22, function()
				for i, e in all do
					if i % 2 == 0 and ctx.q < 2 then
						e.g:vanish(0.25, true)
					else
						e.g:burst(e.cf.Position, { speed = 7 + R * 0.5, up = 10, grav = el.grav, life = 0.6, ground = ctx.ground().Y })
					end
				end
			end)
		end)
	end)
end

-------------------------------------------------------------------------------- Flutwelle
-- el: "water", "sand", "snow", "lava", "leaf" …; twin = zwei Wellen schlagen von beiden Seiten zusammen
function S.wave(ctx, o)
	local el = F.el(o.el or "water")
	local R = F.size(ctx) * (o.scale or 1)
	local T = ctx.dur
	local travel = min(T * 0.9, 0.85)
	at(ctx, T - travel, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		local twin = o.twin and ctx.q >= 1
		for w = 1, if twin then 2 else 1 do
			local cols = if ctx.q >= 2 then 11 elseif ctx.q == 1 then 8 else 6
			local yaw = if twin then (if w == 1 then 0.85 else -0.85) else 0
			local base = F.base(ctx) * ANG(0, yaw, 0)
			local far = if twin then R * 5 else max((ctx.home() - ctx.ground()).Magnitude - ctx.reach * 0.5, R * 2)
			local width = R * (if twin then 2.6 else 3.4)
			local rows = {}
			-- je Säule Fuss, Bauch, Kamm und Schaumkugel; der Kamm rollt sich nach vorn
			local g = F.group(ctx, base, 1)
			local foam = if el.mat == M.Neon then M.Neon else M.SmoothPlastic
			for i = 1, cols do
				local x = (i - 0.5) / cols - 0.5
				table.insert(rows, { x = x * width, arch = 1 - (x * 2) ^ 2 * 0.55, z = (x * 2) ^ 2 * R * 0.8, ph = rnd(0, 6) })
				local cw = width / cols * 1.25
				g:add("Block", V3(cw, R * 0.9, R * 1.2), CF(), pal[2], el.mat, el.tr)
				g:add("Block", V3(cw, R, R * 0.75), CF(), pal[3], el.mat, el.tr)
				g:add("Block", V3(cw, R * 0.8, R * 0.5), CF(), pal[4], el.mat, el.tr)
				g:add("Ball", V3(1, 1, 1) * cw * 1.15, CF(), pal[6], foam, 0.05)
			end
			local spray = 0
			F.run(ctx, live + 0.16, function(_, t)
				local k = seg(t, 0, live)
				local after = seg(t, live, live + 0.16)
				local go = k * k * 0.35 + k * 0.65
				local height = (0.25 + 0.95 * out(min(k * 1.3, 1))) * (1 - after * 0.8)
				local curl = inn(seg(k, 0.45, 1))
				local cfs = {}
				for i, r in rows do
					local h = R * 1.9 * height * r.arch * (1 + 0.06 * sin(t * 11 + r.ph))
					local root = base * CF(r.x, 0, far * (1 - go) + r.z - R * 0.4 * after)
					local j = (i - 1) * 4
					cfs[j + 1] = root * CF(0, h * 0.2 - R * 0.15, 0) * ANG(-0.1, 0, 0)
					cfs[j + 2] = root * CF(0, h * 0.55, -R * 0.1 - curl * R * 0.15) * ANG(-0.25 - 0.3 * curl, 0, 0)
					cfs[j + 3] = root * CF(0, h * 0.95, -R * 0.3 - curl * R * 0.55) * ANG(-0.55 - 0.7 * curl, 0, 0)
					cfs[j + 4] = root * CF(0, h * 1.08 - curl * R * 0.3, -R * 0.55 - curl * R * 0.95) * ANG(t * 5 + r.ph, 0, 0)
				end
				workspace:BulkMoveTo(g.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
				g:alpha(after * 0.9)
				if k < 1 and t >= spray then
					spray = t + (if ctx.q >= 2 then 0.08 else 0.18)
					local r = rows[math.random(#rows)]
					F.puff(ctx, (base * CF(r.x, R * 1.8 * height, far * (1 - go) - R * 0.5)).Position, el.puff, 2, R * 0.5, 5)
				end
			end, function()
				g:burst((base * CF(0, 0, R * 0.8)).Position, { speed = 12 + R, up = 12, grav = max(el.grav, 0) + 10, life = 0.6, dir = base.LookVector, push = 12, ground = ctx.ground().Y })
			end)
		end
	end)
end

-------------------------------------------------------------------------------- Wirbelsturm / Strudel
-- travels = wandert vom Angreifer zum Ziel (sonst entsteht er um das Ziel); whirl = Trichter nach unten (Strudel)
function S.vortex(ctx, o)
	local el = F.el(o.el or "wind")
	local R = F.size(ctx) * (o.scale or 1)
	local T = ctx.dur
	local lead = min(T * 0.92, 1.1)
	at(ctx, T - lead, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		local rings = if ctx.q >= 2 then 7 elseif ctx.q == 1 then 5 else 4
		local per = if ctx.q >= 2 then 7 else 5
		local H = max(ctx.tgtHeight * 1.25, R * 2.2)
		local g = F.group(ctx, F.base(ctx), 1)
		local info = {}
		for r = 1, rings do
			local kr = (r - 0.5) / rings
			local rad = R * (if o.whirl then 1.9 - 1.3 * kr else 0.45 + 1.35 * kr)
			for i = 1, per do
				g:add("Block", V3(R * (0.14 + 0.1 * kr), H / rings * rnd(0.35, 0.7), rad * TAU / per * 0.72), CF(), pal[2 + (r + i) % 4], el.mat, min(el.tr + 0.1 * (i % 2), 0.7))
				table.insert(info, { rad = rad, y = kr * H, a = i / per * TAU + r * 0.7, w = 9 - 4 * kr, r = kr })
			end
		end
		for i = 1, ctx.n(10) do
			local s = R * rnd(0.12, 0.28)
			g:add(if el.shard == "drop" then "Ball" else "Block", if el.shard == "leaf" then V3(s, s * 0.25, s * 1.7) else V3(s, s, s), CF(), pal[5 + i % 2], if i % 3 == 0 then el.edge else el.mat, el.tr * 0.5)
			table.insert(info, { rad = R * rnd(1.2, 2.2), y = rnd(0.1, 1) * H, a = rnd(0, TAU), w = rnd(5, 9), r = 1, tumble = true })
		end
		local from, to = F.along(ctx, 0.1), ctx.ground()
		F.run(ctx, live, function(_, t)
			local k = seg(t, 0, live)
			local grow = out(seg(t, 0, live * 0.5))
			local squeeze = inn(seg(t, live - min(0.3, live * 0.4), live))
			local c = if o.travels then from:Lerp(to, io(k)) else to
			local cfs = {}
			for i, e in info do
				local a = e.a + t * e.w * (1 + squeeze)
				local rad = e.rad * (0.3 + 0.7 * grow) * (1 - 0.45 * squeeze)
				local p = c + V3(sin(t * 3 + e.r * 2) * R * 0.3 * e.r + cos(a) * rad, e.y * (0.25 + 0.75 * grow) * (1 + squeeze * 0.2), cos(t * 2.4 + e.r * 2) * R * 0.3 * e.r + sin(a) * rad)
				cfs[i] = CF(p) * ANG(0, -a, 0) * ANG(if e.tumble then t * 6 else 0, 0, if e.tumble then t * 4 else 0.12)
			end
			workspace:BulkMoveTo(g.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			if t < 0.25 then
				g:alpha(1 - min(t * 5, 1))
			end
		end, function()
			g:burst(ctx.ground() + V3(0, H * 0.3, 0), { speed = 20 + R * 1.2, up = 9, grav = el.grav, life = 0.6 })
		end)
		F.stream(ctx, function() return to + V3(0, 0.6, 0) end, el.puff, 24, R * 0.7, live)
	end)
end

-------------------------------------------------------------------------------- Kristall-Gefängnis
--- Prismen wachsen um das Ziel, neigen sich nach innen und zerspringen bei T.
function S.prison(ctx, o)
	local el = F.el(o.el or "ice")
	local R = F.size(ctx) * (o.scale or 1)
	local T = ctx.dur
	local lead = min(T * 0.9, 1)
	at(ctx, T - lead, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		local n = if ctx.q >= 2 then 9 elseif ctx.q == 1 then 7 else 5
		local base = F.base(ctx)
		local list = {}
		for i = 1, n do
			local h = (ctx.tgtHeight * 0.75 + R) * rnd(0.75, 1.15)
			local g = F.group(ctx, base, 1)
			growth(g, o.kind or "crystal", h, R * 0.55, pal, el, i)
			table.insert(list, { g = g, h = h, cf = base * ANG(0, i / n * TAU, 0) * CF(0, 0, ctx.tgtReach * 0.55 + R * 0.9), d = (i % 3) * 0.07 * live })
		end
		F.run(ctx, live, function(_, t)
			local close = io(seg(t, live * 0.45, live))
			for _, e in list do
				local up = max(back(seg(t, e.d, e.d + live * 0.35)), 0)
				e.g:set(e.cf * CF(0, -e.h * 1.3 * (1 - up), -R * 0.35 * close) * ANG(-0.12 - 0.42 * close, 0, sin(t * 45) * 0.015 * close))
			end
		end, function()
			for _, e in list do
				e.g:burst(ctx.tgt(), { speed = 17 + R, up = 8, grav = el.grav, life = 0.7, ground = ctx.ground().Y })
			end
		end)
	end)
end

-------------------------------------------------------------------------------- Fangarme
--- Arme brechen rund um das Ziel hervor und schlagen bei T zusammen. kind: "vine", "root", "kraken", "neck"
function S.arms(ctx, o)
	local el = F.el(o.el or "leaf")
	local R = F.size(ctx) * (o.scale or 1)
	local n = if ctx.q < 1 then min(o.n or 4, 3) else (o.n or 4)
	local T = ctx.dur
	local lead = min(T * 0.92, 1)
	at(ctx, T - lead, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		local links = if ctx.q >= 2 then 8 else 6
		local kind = o.kind or "vine"
		local base = F.base(ctx)
		local len = ctx.tgtHeight * 0.9 + R * 1.5
		local gs = {}
		for i = 1, n do
			local g = F.group(ctx, base, 1)
			for j = 1, links do
				local k = j / links
				local w = R * (if kind == "neck" then 0.4 else 0.46) * (1 - 0.65 * k)
				g:add("Block", V3(w, w, len / links * 1.2), CF(), pal[2]:Lerp(pal[5], k * 0.8), el.mat, el.tr)
			end
			for j = 1, links - 1 do
				if kind == "vine" or kind == "root" then
					g:add("Wedge", V3(R * 0.1, R * 0.45, R * 0.22), CF(), pal[6], M.SmoothPlastic, 0)
				else
					g:add("Ball", V3(1, 1, 1) * R * 0.26 * (1 - 0.6 * j / links), CF(), pal[6], M.SmoothPlastic, 0)
				end
			end
			table.insert(gs, { g = g, cf = base * ANG(0, (i - 0.5) / n * TAU, 0) * CF(0, 0, ctx.tgtReach * 0.6 + R * 1.1), d = (i - 1) * 0.06 * live })
		end
		local function draw(t, slam)
			for i, e in gs do
				local up = out(seg(t, e.d, e.d + live * 0.5))
				local cfs = {}
				local cf = e.cf * CF(0, -R * 0.3, 0) * ANG(PI * 0.5, 0, 0)
				local sl = len / links * up
				for j = 1, links do
					-- erst nach aussen gebogen (Ausholen), dann über das Ziel geschlagen
					local bend = 0.11 - 0.6 * slam + sin(t * 6 + j * 0.7 + i) * 0.07 * (1 - slam)
					cf *= ANG(bend, sin(t * 4 + i * 2 + j) * 0.08 * (1 - slam), 0)
					cfs[j] = cf * CF(0, 0, -sl * 0.5)
					cf *= CF(0, 0, -sl)
					if j < links then
						cfs[links + j] = cfs[j] * CF(0, R * 0.25 * (1 - 0.5 * j / links), 0)
					end
				end
				workspace:BulkMoveTo(e.g.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end
		F.run(ctx, live, function(_, t)
			draw(t, inn(seg(t, live - min(0.16, live * 0.4), live)))
		end, function()
			F.run(ctx, 0.14, function(_, t)
				draw(live, 1 + sin(t * 50) * 0.05)
			end, function()
				for _, e in gs do
					e.g:burst(ctx.tgt(), { speed = 11 + R * 0.6, up = 7, grav = el.grav, life = 0.6, ground = ctx.ground().Y })
				end
			end)
		end)
	end)
end

-------------------------------------------------------------------------------- Riesenblase
--- Kugel schliesst das Ziel ein, zieht sich zusammen und platzt bei T.
function S.bubble(ctx, o)
	local el = F.el(o.el or "water")
	local R = F.size(ctx) * (o.scale or 1)
	local T = ctx.dur
	local lead = min(T * 0.92, 1.05)
	at(ctx, T - lead, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		local g = F.group(ctx, CF(), 1)
		local big = max(ctx.tgtHeight, ctx.tgtReach * 1.3) + R * 0.7
		g:add("Ball", V3(1, 1, 1) * big, CF(), pal[4], M.Glass, 0.62)
		g:add("Ball", V3(1, 1, 1) * big * 0.16, CF(), pal[6], M.SmoothPlastic, 0.35)
		local info = {}
		for i = 1, ctx.n(14) do
			local s = big * rnd(0.05, 0.14)
			g:add("Ball", V3(s, s, s), CF(), pal[5 + i % 2], el.mat, el.tr)
			info[i] = { a = rnd(0, TAU), r = big * rnd(0.35, 0.62), w = rnd(2, 5), y = rnd(-0.4, 0.5) * big }
		end
		F.run(ctx, live, function(_, t)
			local squeeze = inn(seg(t, live - min(0.22, live * 0.4), live))
			local k = max(back(seg(t, 0, live * 0.4)), 0.02) * (1 - 0.35 * squeeze)
			local c = ctx.tgt() + V3(0, R * 0.2 * sin(t * 5), 0)
			g.parts[1].Size = V3(1, 1, 1) * big * k * (1 + 0.05 * sin(t * 13))
			local cfs = { CF(c), CF(c + V3(-big * 0.2, big * 0.26, big * 0.2) * k) }
			for i, e in info do
				local a = e.a + t * e.w
				cfs[i + 2] = CF(c + V3(cos(a) * e.r, e.y + sin(a * 1.7) * big * 0.1, sin(a) * e.r) * k)
			end
			workspace:BulkMoveTo(g.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end, function()
			g:free()
			F.shards(ctx, ctx.tgt(), 24, { el = o.el or "water", size = R * 0.34, speed = 18 + R * 1.2, up = 9, life = 0.7, radius = big * 0.4, ground = ctx.ground().Y })
		end)
	end)
end

-------------------------------------------------------------------------------- Erdspalte
--- Der Boden reisst vom Angreifer bis zum Ziel auf, Platten kippen links und rechts hoch.
function S.fissure(ctx, o)
	local el = F.el(o.el or "lava")
	local R = F.size(ctx) * (o.scale or 1)
	local T = ctx.dur
	local travel = min(T * 0.85, 0.6)
	at(ctx, T - travel, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		local gc, gm = F.ground(ctx)
		local n = if ctx.q >= 2 then 10 elseif ctx.q == 1 then 7 else 5
		local list = {}
		for i = 1, n do
			local k = i / n
			local p = F.along(ctx, 0.05 + 0.95 * k, sin(i * 2.2) * R * 0.28)
			for _, sd in { -1, 1 } do
				local w, l, h = R * rnd(0.7, 1.1) * (0.6 + 0.6 * k), R * rnd(0.8, 1.2), R * 0.3
				local g = F.group(ctx, CF(), 1)
				g:add("Block", V3(w, h, l), CF(sd * w * 0.5, 0, 0), gc, gm, 0)
				g:add("Block", V3(w * 0.12, h * 0.8, l * 0.9), CF(), pal[4], el.edge, 0.1)
				table.insert(list, { g = g, cf = CFrame.lookAt(p, p + ctx.dir) * CF(sd * R * 0.12, 0, 0), sd = sd, t = live * (k - 1 / n) * 0.95, tilt = rnd(0.5, 0.95), h = h, w = w })
			end
		end
		F.run(ctx, live + 0.2, function(_, t)
			for i, e in list do
				if t < e.t then
					e.g:set(e.cf * CF(0, -e.h * 2, 0))
				else
					if not e.hit then
						e.hit = true
						if i % 2 == 0 then
							F.puff(ctx, e.cf.Position + V3(0, 0.6, 0), el.puff, 3, R * 0.75, 7, { dir = UP, spread = 35 })
							F.shards(ctx, e.cf.Position + V3(0, 0.4, 0), 2, { el = o.el or "lava", size = R * 0.18, speed = 6, up = 13 + R * 0.6, life = 0.55, ground = ctx.ground().Y })
						end
					end
					local k = max(back(seg(t, e.t, e.t + 0.16)), 0)
					-- Innenkante steigt, Aussenkante bleibt am Boden
					e.g:set(e.cf * CF(0, -e.h * 2 * (1 - k) + e.w * 0.75 * e.tilt * k, 0) * ANG(0, 0, -e.sd * e.tilt * k))
				end
			end
		end, function()
			ctx.later(0.35, function()
				for _, e in list do
					e.g:vanish(0.35, true)
				end
			end)
		end)
	end)
end

-------------------------------------------------------------------------------- Fontänen
--- n Fontänen marschieren zum Ziel, die letzte (grösste) bricht bei T unter ihm aus.
function S.geyser(ctx, o)
	local el = F.el(o.el or "water")
	local R = F.size(ctx) * (o.scale or 1)
	local n = o.n or 3
	local T = ctx.dur
	local travel = min(T * 0.85, 0.25 + 0.14 * n)
	at(ctx, T - travel, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		for i = 1, n do
			local k = i / n
			local hitAt = live * (if n == 1 then 1 else (i - 1) / (n - 1) * 0.9 + 0.1)
			local p = if i == n then ctx.ground() else F.along(ctx, 0.2 + 0.7 * k, sin(i * 3) * R * 0.5)
			local H = R * (1.2 + 2.2 * k * k) + (if i == n then ctx.tgtHeight * 0.5 else 0)
			local W = R * (0.5 + 0.75 * k)
			ctx.later(max(hitAt - 0.1, 0), function()
				local g = F.group(ctx, CF(p), 1)
				local tiers = if ctx.q < 1 then 3 else 5
				for j = 1, tiers do
					local kj = (j - 0.5) / tiers
					g:add("Cyl", V3(H / tiers * 1.15, W * (1 - 0.45 * kj), W * (1 - 0.45 * kj)), CF(0, H * kj, 0) * ANG(0, 0, PI * 0.5), pal[2 + j % 3], el.mat, min(el.tr + 0.08, 0.6))
				end
				for j = 1, ctx.n(7) do
					local a = j / 7 * TAU
					g:add("Ball", V3(1, 1, 1) * W * rnd(0.35, 0.6), CF(cos(a) * W * 0.4, H * rnd(0.92, 1.1), sin(a) * W * 0.4), pal[6], M.SmoothPlastic, el.tr * 0.5)
				end
				F.run(ctx, 0.34, function(_, t)
					g:set(CF(p - V3(0, H * (1 - out(seg(t, 0, 0.12))) * 1.15, 0)) * ANG(0, t * 9, 0))
				end, function()
					g:burst(p + V3(0, H * 0.4, 0), { speed = 9 + R * 0.7, up = 6, grav = max(el.grav, 0) + 10, life = 0.6, ground = p.Y })
				end)
				F.puff(ctx, p + V3(0, H * 0.4, 0), el.puff, 5, W * 0.9, 9, { dir = UP, spread = 40 })
			end)
		end
	end)
end

-------------------------------------------------------------------------------- Dunkles Tor
--- Steinkranz öffnet sich unter dem Ziel; daraus schiesst bei T etwas hoch. kind: "tail", "horn", "tooth", "hand"
function S.portal(ctx, o)
	local el = F.el(o.el or "void")
	local R = F.size(ctx) * (o.scale or 1)
	local T = ctx.dur
	local lead = min(T * 0.92, 1)
	at(ctx, T - lead, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		local base = F.base(ctx)
		local ring = F.group(ctx, base, R)
		local n = if ctx.q >= 2 then 14 else 9
		for i = 1, n do
			local a = i / n * TAU
			ring:add("Block", V3(0.5, 0.34, 0.75), ANG(0, a, 0) * CF(1.75, 0.1, 0) * ANG(0, 0, 0.35), pal[1 + i % 3], el.mat, 0)
			ring:tri(ANG(0, a, 0) * CF(1.85, 0.2, 0), 0.34, if i % 2 == 0 then 0.75 else 0.4, 0.22, pal[5], el.edge, 0.05)
		end
		ring:add("Cyl", V3(0.12, 3.4, 3.4), CF(0, 0.12, 0) * ANG(0, 0, PI * 0.5), Color3.new(0.02, 0.01, 0.04), M.SmoothPlastic, 0)
		local thing = F.group(ctx, base, R)
		local H = ctx.tgtHeight * 0.6 / R + 1.6
		local count = if o.kind == "hand" then 5 elseif o.kind == "tooth" then 6 else 3
		for i = 1, count do
			local tl = o.kind == "tail"
			thing:horn(ANG(0, i / count * TAU, 0) * CF(0, 0, if tl then 0.35 else 1.05), H * (if i == 1 then 1.1 else 0.95), if tl then 0.5 else 0.4, if tl then 0.3 else 0.85, 6, pal[2], pal[6], el.mat, el.tr)
		end
		F.run(ctx, live + 0.2, function(_, t)
			ring:set(base * ANG(0, t * 2.2, 0), R * max(back(seg(t, 0, min(live * 0.5, 0.4))), 0.02))
			local k = inn(seg(t, live - min(0.2, live * 0.4), live))
			thing:set(base * CF(0, -H * R * 1.4 * (1 - k), 0) * ANG(0, t * 3 * (1 - k), 0))
		end, function()
			thing:burst(ctx.tgt(), { speed = 13 + R, up = 10, grav = el.grav, life = 0.6 })
			ring:vanish(0.3, true)
		end)
	end)
end

-------------------------------------------------------------------------------- Gewitter
--- Dunkle Wolke über dem Ziel, Vorblitze, dann die grosse Entladung bei T. kind: "storm", "rain", "hail"
function S.storm(ctx, o)
	local el = F.el(o.el or "storm")
	local R = F.size(ctx) * (o.scale or 1)
	local T = ctx.dur
	local lead = min(T * 0.95, 1.15)
	at(ctx, T - lead, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		local n = if ctx.q >= 2 then 13 elseif ctx.q == 1 then 9 else 6
		local top = ctx.ground() + V3(0, ctx.tgtHeight + R * 2, 0)
		local g = F.group(ctx, CF(top), R)
		for i = 1, n do
			local a, r = i * 2.4, (i / n) ^ 0.5 * 1.7
			local s = rnd(0.9, 1.5) * (1.25 - 0.4 * i / n)
			g:add("Ball", V3(1, 1, 1) * s, CF(cos(a) * r, rnd(-0.12, 0.25), sin(a) * r), pal[1]:Lerp(pal[3], rnd(0, 0.5)), M.SmoothPlastic, 0.12)
		end
		local wet = o.kind == "rain" or o.kind == "hail"
		local drop = if o.kind == "rain" then "drop" else "cube"
		local nextBolt = live * 0.35
		F.run(ctx, live + 0.3, function(_, t)
			g:set(CF(top + V3(0, sin(t * 3) * R * 0.08, 0)) * ANG(0, t * 0.8, 0), R * (0.2 + 0.8 * out(seg(t, 0, live * 0.5))))
			if t > live then
				g:alpha(seg(t, live + 0.1, live + 0.3))
			end
			if t >= nextBolt and t < live - 0.1 then
				nextBolt = t + (if ctx.q >= 2 then 0.13 else 0.22)
				local a = rnd(0, TAU)
				local d = V3(cos(a), 0, sin(a))
				if wet then
					F.shards(ctx, top + d * R - V3(0, 0.3 * R, 0), 4, { el = o.el, size = R * 0.22, speed = 4, up = -22, life = 0.6, ground = ctx.ground().Y, shape = drop })
				else
					Kit.lightning(ctx, top + d * R * 0.7, ctx.ground() + d * (ctx.tgtReach * 0.5 + R * rnd(0.6, 1.4)), pal[5], R * 0.07, R * 0.32, 0.13)
				end
			end
		end, function()
			g:free()
		end)
		ctx.later(live, function()
			if wet then
				F.shards(ctx, top - V3(0, R * 0.4, 0), 16, { el = o.el, size = R * 0.32, speed = 7, up = -34, life = 0.6, ground = ctx.ground().Y, shape = drop, radius = R })
				return
			end
			for i = 1, if ctx.q < 1 then 2 else 4 do
				local d = V3(cos(i * 1.6), 0, sin(i * 1.6)) * R
				Kit.lightning(ctx, top + d * 0.8, ctx.tgt() + d * 0.2, pal[if i == 1 then 6 else 5], R * (if i == 1 then 0.2 else 0.1), R * 0.4, 0.26)
			end
		end)
	end)
end

-------------------------------------------------------------------------------- Fallende Monolithen
--- Steine stürzen im Kreis um das Ziel herab, der letzte trifft bei T. kind wie oben: "pillar", "plate", "crystal" …
function S.monolith(ctx, o)
	local el = F.el(o.el or "rock")
	local R = F.size(ctx) * (o.scale or 1)
	local n = if ctx.q < 1 then min(o.n or 4, 3) else (o.n or 4)
	local T = ctx.dur
	local lead = min(T * 0.92, 0.5 + 0.13 * n)
	at(ctx, T - lead, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		local base = F.base(ctx)
		local gc, gm = F.ground(ctx)
		local all = {}
		for i = 1, n do
			local last = i == n
			local to = if last then base * CF(0, ctx.tgtHeight * 0.45, 0) else base * ANG(0, i / max(n - 1, 1) * TAU, 0) * CF(0, -R * 0.25, ctx.tgtReach * 0.5 + R * 1.25) * ANG(-0.1, 0, rnd(-0.15, 0.15))
			local g = F.group(ctx, to * CF(0, R * 5, 0), 1)
			growth(g, o.kind or "pillar", R * (if last then 2.2 else 1.9), R * 0.75, pal, el, i)
			g:alpha(1)
			table.insert(all, g)
			local hitAt = live - (n - i) * min(0.13, live / (n + 1))
			local fall = min(0.24, hitAt * 0.7)
			F.run(ctx, hitAt, function(_, t)
				local k = seg(t, hitAt - fall, hitAt)
				g:alpha(1 - seg(t, hitAt - fall - 0.2, hitAt - fall * 0.6))
				g:set(to * CF(0, R * 4.5 * (1 - k * k), 0))
			end, function()
				F.shards(ctx, to.Position + V3(0, 0.3, 0), 5, { size = R * 0.2, speed = 9, up = 11, colors = { gc, gc }, mat = gm, shape = "chunk", grav = 70, life = 0.5, ground = ctx.ground().Y, ring = true })
				F.puff(ctx, to.Position + V3(0, 0.5, 0), "dust", 3, R * 0.8, 7)
			end)
		end
		ctx.later(live + 0.35, function()
			for _, g in all do
				g:burst(ctx.ground(), { speed = 10 + R * 0.6, up = 11, grav = el.grav, life = 0.65, ground = ctx.ground().Y })
			end
		end)
	end)
end

return S
