--!nonstrict
--[[
	BattleUIController/AttackScenes3.luau – Angriffs-Szenen Teil 3: Geschosse, Scheiben, Strahlen (19.12.2026).
	Gleiche Regeln wie AttackScenes.luau: S.<name>(ctx, o), Einschlag genau bei ctx.dur, räumt selbst auf.
]]

local F = require(script.Parent:WaitForChild("AttackForge"))
local Kit = F.Kit
local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, max, min, abs, floor = math.sin, math.cos, math.max, math.min, math.abs, math.floor
local PI = math.pi
local TAU = PI * 2
local UP = Vector3.yAxis
local seg, inn, io, out, back, rnd = F.seg, F.inn, F.io, F.out, F.back, F.rnd
local M = Enum.Material
local FRONT = ANG(-PI * 0.5, 0, 0) -- dreht eine Spitze (+Y) nach vorn (-Z)

local S = {}

local function at(ctx, start, fn)
	if start <= 0.02 then
		fn(0)
	else
		ctx.later(start, function() fn(start) end)
	end
end

-- 22.12.2026 (Wunsch des Nutzers): feste Farben der Weihnachts-Drachen (Lebkuchen, Zuckerstange, Gold, Gummidrops)
local COOKIE, ICING = Color3.fromRGB(176, 98, 44), Color3.fromRGB(255, 246, 232)
local CANDY, GOLD = Color3.fromRGB(222, 30, 48), Color3.fromRGB(255, 196, 46)
local DROPS = { Color3.fromRGB(255, 60, 110), Color3.fromRGB(60, 200, 90), Color3.fromRGB(255, 190, 30), Color3.fromRGB(80, 160, 255) }

-------------------------------------------------------------------------------- Himmels-Geschosse
local function faller(g, kind, pal, el, ctx)
	if kind == "cookie" then
		-- Lebkuchen-Stern mit Zuckerguss und einem Gummidrop in der Mitte
		g:add("Block", V3(1.1, 1.1, 0.4), CF(), COOKIE, M.SmoothPlastic, 0)
		for i = 1, 5 do
			local ray = ANG(0, 0, i / 5 * TAU)
			g:tri(ray * CF(0, 0.35, 0) * ANG(0, PI * 0.5, 0), 0.8, 0.95, 0.38, COOKIE, M.SmoothPlastic, 0)
			g:add("Block", V3(0.14, 0.75, 0.5), ray * CF(0, 0.55, 0), ICING, M.SmoothPlastic, 0)
		end
		g:add("Ball", V3(0.6, 0.6, 0.6), CF(), DROPS[1], M.SmoothPlastic, 0)
	elseif kind == "bell" then
		-- Krampus-Glocke: Gold mit Stufen, glühender Rand und Klöppel
		g:add("Block", V3(0.7, 0.4, 0.7), CF(0, 0.75, 0), GOLD, M.Metal, 0)
		g:add("Block", V3(1.1, 0.6, 1.1), CF(0, 0.3, 0), GOLD, M.Metal, 0)
		g:add("Block", V3(1.4, 0.5, 1.4), CF(0, -0.2, 0), GOLD, M.Metal, 0)
		g:add("Block", V3(1.75, 0.24, 1.75), CF(0, -0.55, 0), pal[4], M.Neon, 0)
		g:add("Ball", V3(0.6, 0.6, 0.6), CF(0, -0.8, 0), pal[6], M.Neon, 0)
		g:add("Block", V3(0.24, 0.5, 0.6), CF(0, 1.1, 0), CANDY, M.SmoothPlastic, 0)
	elseif kind == "spear" then
		g:add("Block", V3(0.3, 2.6, 0.3), CF(0, 1.6, 0), pal[2], el.mat, el.tr)
		g:spike(CF(0, 0.5, 0) * ANG(PI, 0, 0), 0.85, 1.4, pal[6], el.edge, 0)
		g:tri(CF(0, 2.2, 0), 1.2, 1, 0.1, pal[4], el.mat, el.tr)
	elseif kind == "egg" then
		g:add("Ball", V3(1.1, 1.1, 1.1), CF(0, -0.15, 0), pal[5], M.SmoothPlastic, 0)
		g:add("Ball", V3(0.9, 0.9, 0.9), CF(0, 0.35, 0), pal[6], M.SmoothPlastic, 0)
		for i = 1, 5 do
			g:add("Ball", V3(0.26, 0.26, 0.26), ANG(i * 1.3, i * 1.9, 0) * CF(0, 0.46, 0), pal[3], M.SmoothPlastic, 0)
		end
	elseif kind == "star" or kind == "sun" then
		g:add("Ball", V3(1, 1, 1), CF(), pal[6], M.Neon, 0)
		local rays = if ctx.q < 1 then 5 else 8
		for i = 1, rays do
			g:tri(ANG(0, 0, i / rays * TAU) * CF(0, 0.42, 0) * ANG(0, PI * 0.5, 0), 0.42, if i % 2 == 0 then 1.1 else 0.6, 0.18, pal[4 + i % 2], el.edge, 0.05)
		end
	elseif kind == "gift" then
		-- 21.12.2026: Geschenk mit Band und Schleife (Santa Rex)
		g:add("Block", V3(1.2, 1.1, 1.2), CF(), pal[3], el.mat, 0)
		g:add("Block", V3(1.3, 0.28, 1.3), CF(0, 0.5, 0), pal[2], el.mat, 0)
		g:add("Block", V3(0.26, 1.34, 1.34), CF(0, 0.02, 0), pal[5], el.mat, 0)
		g:add("Block", V3(1.34, 1.34, 0.26), CF(0, 0.02, 0), pal[5], el.mat, 0)
		g:add("Block", V3(0.55, 0.32, 0.26), CF(0.27, 0.86, 0) * ANG(0, 0, 0.5), pal[5], el.mat, 0)
		g:add("Block", V3(0.55, 0.32, 0.26), CF(-0.27, 0.86, 0) * ANG(0, 0, -0.5), pal[5], el.mat, 0)
	elseif kind == "ice" then
		g:add("Block", V3(1, 1.5, 1), ANG(0, 0.4, 0), pal[3], el.mat, el.tr)
		g:spike(CF(0, -0.7, 0) * ANG(PI, 0, 0), 1, 1.2, pal[5], el.mat, el.tr)
		g:tri(CF(0.45, 0, 0) * ANG(PI, 0, 0.3), 0.6, 1.3, 0.5, pal[6], el.mat, el.tr)
		g:tri(CF(-0.45, 0.1, 0) * ANG(PI, 0, -0.3), 0.6, 1.1, 0.5, pal[4], el.mat, el.tr)
	else
		g:add("Block", V3(1.4, 1.25, 1.35), ANG(0.4, 0.5, 0.2), pal[1], el.mat, el.tr)
		g:add("Block", V3(1.2, 1.4, 1.15), ANG(1, 0.2, 0.9), pal[2], el.mat, el.tr)
		g:add("Block", V3(1.25, 0.3, 1.25), ANG(0.7, 0.9, 0.2), pal[4], el.edge, 0.05)
		g:add("Block", V3(0.28, 1.3, 1.2), ANG(0.2, 0.9, 1), pal[5], el.edge, 0.05)
	end
end
--- kind: "rock", "ice", "gift", "cookie", "bell", "egg", "sun", "star", "spear" · n Anzahl, der letzte trifft bei T
function S.meteor(ctx, o)
	local el = F.el(o.el or "lava")
	local R = F.size(ctx) * (o.scale or 1)
	local n = if ctx.q < 1 then min(o.n or 1, 3) else (o.n or 1)
	local T = ctx.dur
	local lead = min(T * 0.92, 0.75 + 0.12 * (n - 1))
	at(ctx, T - lead, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		local size = R * (if n == 1 then 1.05 elseif n <= 3 then 0.62 else 0.42)
		local right = ctx.dir:Cross(UP)
		for i = 1, n do
			local g = F.group(ctx, CF(), size)
			faller(g, o.kind or "rock", pal, el, ctx)
			local last = i == n
			local a = i * 2.4
			local r = if last then 0 else ctx.tgtReach * 0.4 + R * 0.8
			local to = ctx.ground() + V3(cos(a) * r, if last then ctx.tgtHeight * 0.4 else size * 0.3, sin(a) * r)
			local slope = if o.kind == "spear" or o.kind == "egg" then 0.25 else 0.75
			local from = to + V3(0, R * 3.6 + ctx.tgtHeight, 0) - ctx.dir * R * 4 * slope + right * sin(a) * R * 1.5
			local hitAt = live - (n - i) * min(0.12, live / (n + 2))
			local fall = min(0.42, hitAt * 0.7)
			local born = max(0, hitAt - fall - 0.35)
			local fl = (to - from).Unit
			g:alpha(1)
			F.run(ctx, hitAt, function(_, t)
				if t < born then
					return
				end
				local grow = max(back(seg(t, born, min(born + 0.28, hitAt - fall * 0.5))), 0)
				local k = seg(t, hitAt - fall, hitAt)
				local pos = from:Lerp(to, k * k) + V3(0, sin(t * 6 + i) * R * 0.1 * (1 - k), 0)
				local cf
				if o.kind == "spear" or o.kind == "ice" then
					cf = CFrame.lookAt(pos, pos + fl) * ANG(PI * 0.5, 0, 0) * ANG(0, t * 8, 0)
				elseif o.kind == "bell" then
					cf = CF(pos) * ANG(0, i, sin(t * 11 + i) * 0.55) -- läutet im Fallen
				elseif o.kind == "sun" or o.kind == "star" or o.kind == "cookie" then
					cf = CFrame.lookAt(pos, pos + right) * ANG(0, 0, t * 7)
				else
					cf = CF(pos) * ANG(t * 5, t * 3, i)
				end
				g:alpha(1 - seg(t, born, born + 0.1))
				g:set(cf, size * (0.1 + 0.9 * grow))
				if k > 0 then
					if not g.tr then
						g.tr = true
						F.trail(g.parts[1], pal[4], size * 0.95, 0.22, pal[2])
					end
					if (ctx.q >= 1 or last) and math.random() < 0.6 then
						F.puff(ctx, pos - fl * size * 0.6, el.puff, 1, size * 1.1, 2)
					end
				end
			end, function()
				g:burst(to - V3(0, size * 0.5, 0), { speed = 10 + R, up = 10, grav = max(el.grav, 20), life = 0.6, ground = ctx.ground().Y })
				if not last then
					F.puff(ctx, to, el.puff, 4, size * 1.4, 7)
				end
			end)
		end
	end)
end

-------------------------------------------------------------------------------- Salve
local function dart(g, kind, pal, el, i, gc, gm)
	if kind == "feather" then
		g:add("Block", V3(0.1, 0.1, 2.4), CF(), pal[6], M.SmoothPlastic, 0)
		g:tri(CF(0, 0, 0.8) * FRONT * ANG(0, PI * 0.5, 0), 0.7, 2.1, 0.07, pal[2 + i % 4], el.mat, el.tr)
	elseif kind == "blade" then
		g:tri(CF(0, 0, 0.4) * FRONT * ANG(0, PI * 0.5, 0), 0.9, 2.2, 0.14, pal[5], M.Metal, 0)
		g:tri(CF(0, 0, 0.4) * ANG(PI * 0.5, 0, 0) * ANG(0, PI * 0.5, 0), 0.9, 0.7, 0.14, pal[3], M.Metal, 0)
	elseif kind == "rock" then
		g:add("Block", V3(1, 0.9, 1.1), ANG(0.4, 0.4, 0), gc, gm, 0)
		g:add("Block", V3(0.9, 0.95, 0.8), ANG(1, 0.2, 0.6), gc:Lerp(pal[3], 0.35), gm, 0)
	elseif kind == "bone" then
		g:add("Block", V3(0.28, 0.28, 1.6), CF(), pal[6], M.SmoothPlastic, 0)
		for _, z in { -0.85, 0.85 } do
			g:add("Ball", V3(0.5, 0.5, 0.5), CF(0.16, 0, z), pal[5], M.SmoothPlastic, 0)
			g:add("Ball", V3(0.5, 0.5, 0.5), CF(-0.16, 0, z), pal[5], M.SmoothPlastic, 0)
		end
	elseif kind == "cane" then
		-- Zuckerstange: rot-weiss gestreift, vorn gebogen
		for j = 1, 5 do
			g:add("Block", V3(0.34, 0.34, 0.48), CF(0, 0, 1.3 - j * 0.46), if j % 2 == 0 then CANDY else ICING, M.SmoothPlastic, 0)
		end
		g:add("Block", V3(0.34, 0.5, 0.36), CF(0, 0.25, -1.3), CANDY, M.SmoothPlastic, 0)
		g:add("Block", V3(0.34, 0.34, 0.5), CF(0, 0.66, -1.1), ICING, M.SmoothPlastic, 0)
		g:add("Block", V3(0.34, 0.5, 0.34), CF(0, 0.5, -0.72), CANDY, M.SmoothPlastic, 0)
	elseif kind == "snowball" then
		g:add("Ball", V3(1.3, 1.3, 1.3), CF(), pal[6], M.Snow, 0)
		g:add("Block", V3(0.85, 0.85, 0.85), ANG(0.6, 0.4, 0.2), pal[5], M.Snow, 0)
	elseif kind == "gumdrop" then
		local c = DROPS[1 + i % 4]
		g:add("Block", V3(1, 0.5, 1), CF(0, -0.2, 0), c, M.SmoothPlastic, 0)
		g:add("Block", V3(0.7, 0.45, 0.7), CF(0, 0.22, 0), c, M.SmoothPlastic, 0)
		g:add("Block", V3(0.4, 0.12, 0.4), CF(0, 0.5, 0), ICING, M.SmoothPlastic, 0)
	elseif kind == "shell" then
		for j = 1, 5 do
			g:add("Ball", V3(1, 1, 1) * (0.35 + j * 0.13), ANG(j * 0.9, 0, 0) * CF(0, 0.1 + j * 0.08, 0), pal[2 + j % 4], el.mat, el.tr)
		end
	else -- "thorn", "icicle", "quill"
		local w = if kind == "quill" then 0.3 else 0.6
		g:spike(CF(0, 0, 0.9) * FRONT, w, if kind == "quill" then 3.2 else 2.3, pal[4 + i % 2], el.mat, el.tr)
		g:tri(CF(0, 0, 0.9) * ANG(PI * 0.5, 0, 0), w, 0.7, w * 0.6, pal[2], el.mat, el.tr)
	end
end
-- kind: "feather", "blade", "thorn", "icicle", "quill", "rock", "bone", "shell", "cane", "snowball", "gumdrop"
-- pose: "halo" (Kranz hinter dem Angreifer), "fan" (Fächer darüber), "lift" (aus dem Boden gerissen), "orbit" (kreist)
function S.volley(ctx, o)
	local el = F.el(o.el or "feather")
	local R = F.size(ctx) * (o.scale or 1)
	local n = max(3, floor((o.n or 8) * (if ctx.q >= 2 then 1 elseif ctx.q == 1 then 0.75 else 0.5)))
	local T = ctx.dur
	local lead = min(T * 0.95, 1.15)
	at(ctx, T - lead, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		local kind, pose = o.kind or "feather", o.pose or "halo"
		local hold = max(ctx.height * 0.5, R)
		local look = CFrame.lookAt(V3(), ctx.dir)
		local size = R * (if kind == "rock" or kind == "shell" then 0.62 else 0.5)
		local gc, gm = F.ground(ctx)
		for i = 1, n do
			local g = F.group(ctx, CF(), size)
			dart(g, kind, pal, el, i, gc, gm)
			local k0 = if n > 1 then (i - 1) / (n - 1) else 0.5
			local a0 = (i - 1) / n * TAU
			local function rest(t)
				local home = ctx.home()
				if pose == "lift" then
					local r = ctx.reach * 0.9 + R * 0.4
					return look * ANG(t * 1.5, t, 0) + home + V3(cos(a0) * r, hold * (1.1 + 0.25 * sin(i * 2)) * out(seg(t, 0, live * 0.5)), sin(a0) * r)
				elseif pose == "orbit" then
					return look * ANG(0, 0, a0 + t * 5.5) * CF(0, hold * 0.95, 0) + ctx.src()
				elseif pose == "fan" then
					return look * ANG(0, 0, (k0 - 0.5) * 2.4) * CF(0, hold * 1.15, ctx.reach * 0.3) + home + V3(0, ctx.height * 0.55, 0)
				end
				return look * ANG(0, 0, a0) * CF(0, hold * 1.05, ctx.reach * 0.35) + home + V3(0, ctx.height * 0.65, 0)
			end
			local hitAt = live - (n - i) * min(0.05, live * 0.3 / n)
			local fly = min(0.24, hitAt * 0.5)
			local jitter = V3(rnd(-1, 1) * ctx.tgtReach * 0.35, rnd(-0.3, 0.35) * ctx.tgtHeight, rnd(-1, 1) * ctx.tgtReach * 0.35)
			local r0
			local tumble = kind == "rock" or kind == "bone" or kind == "shell" or kind == "cane" or kind == "snowball" or kind == "gumdrop"
			F.run(ctx, hitAt, function(_, t)
				local born = k0 * live * 0.28
				local grow = max(back(seg(t, born, born + 0.22)), 0)
				local k = seg(t, hitAt - fly, hitAt)
				local to = ctx.tgt() + jitter
				local cf
				if k <= 0 then
					cf = rest(t)
					cf = cf:Lerp(CFrame.lookAt(cf.Position, to), io(seg(t, hitAt - fly - 0.2, hitAt - fly))) * CF(0, 0, 0.8 * size * seg(t, hitAt - fly - 0.1, hitAt - fly))
					r0 = cf.Position
				else
					local p0 = r0 or rest(t).Position
					local mid = p0:Lerp(to, 0.5) + V3(0, (if tumble then 0.35 else 0.1) * (to - p0).Magnitude, 0)
					local p = p0:Lerp(mid, k):Lerp(mid:Lerp(to, k), k)
					cf = CFrame.lookAt(p, to + (to - p0) * 0.02) * (if tumble then ANG(-t * 16, 0, 0) else ANG(0, 0, t * 14))
					if not g.tr then
						g.tr = true
						if ctx.q >= 1 or i % 2 == 0 then
							F.trail(g.parts[1], pal[5], size * 0.7, 0.15, pal[3])
						end
					end
				end
				g:set(cf, size * (0.05 + 0.95 * grow))
			end, function()
				g:burst(ctx.tgt() - ctx.dir * R, { speed = 9 + R * 0.6, up = 6, grav = el.grav, life = 0.45, ground = ctx.ground().Y })
			end)
		end
	end)
end

-------------------------------------------------------------------------------- Schall-Kanone
--- Dicke 3D-Ringe schiessen aus dem Maul / Kamm und wachsen. n Ringe. kind: "round", "hex", "spike", "notes"
function S.sonic(ctx, o)
	local el = F.el(o.el or "wind")
	local R = F.size(ctx) * (o.scale or 1)
	local n = o.n or 4
	local T = ctx.dur
	local lead = min(T * 0.9, 0.55 + n * 0.11)
	at(ctx, T - lead, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		local sides = if o.kind == "hex" then 6 elseif ctx.q >= 2 then 14 elseif ctx.q == 1 then 10 else 8
		for i = 1, n do
			local g = F.group(ctx, CF(ctx.src()), 1)
			for j = 1, sides do
				local a = j / sides * TAU
				g:add("Block", V3(2 * math.tan(PI / sides) * 1.12, 0.17, 0.3), ANG(0, 0, a) * CF(0, 1, 0), pal[2 + i % 3 + j % 2], el.mat, el.tr)
				if o.kind == "spike" and j % 2 == 0 then
					g:tri(ANG(0, 0, a) * CF(0, 1.05, 0) * ANG(0, PI * 0.5, 0), 0.4, 0.5, 0.12, pal[6], M.SmoothPlastic, 0)
				end
			end
			if o.kind == "notes" then
				g:add("Ball", V3(0.42, 0.42, 0.42), CF(-0.15, -0.35, 0), pal[6], M.SmoothPlastic, 0)
				g:add("Block", V3(0.1, 1, 0.1), CF(0.06, 0.12, 0), pal[6], M.SmoothPlastic, 0)
				g:add("Block", V3(0.45, 0.14, 0.1), CF(0.25, 0.55, 0) * ANG(0, 0, -0.5), pal[6], M.SmoothPlastic, 0)
			end
			local hitAt = live - (n - i) * min(0.11, live / (n + 2))
			local fly = min(0.36, hitAt * 0.8)
			g:alpha(1)
			F.run(ctx, hitAt, function(_, t)
				local k = seg(t, hitAt - fly, hitAt)
				if k <= 0 then
					return
				end
				local a, b = ctx.src(), ctx.tgt()
				local p = a:Lerp(b, k * k * 0.4 + k * 0.6)
				g:alpha(max(1 - k * 6, 0))
				g:set(CFrame.lookAt(p, p + (b - a)) * ANG(0, 0, if o.kind == "notes" then 0 else t * (if i % 2 == 0 then 5 else -5)), R * (0.25 + 1.1 * k + 0.08 * sin(t * 40)))
			end, function()
				g:burst(ctx.tgt(), { speed = 16 + R, up = 2, grav = el.grav, life = 0.35 })
			end)
		end
	end)
end

-------------------------------------------------------------------------------- Rollende Scheibe
-- kind: "saw" (Zackenrad), "sun" (Sonnenscheibe), "moon" (Sichel), "shell" (Ammonit), "crest" (Bumerang), "ball" (wachsende Kugel),
-- "mint" (Pfefferminz-Rad), "flake" (Schneeflocke)
function S.disc(ctx, o)
	local el = F.el(o.el or "metal")
	local R = F.size(ctx) * 0.95 * (o.scale or 1)
	local n = o.n or 1
	local T = ctx.dur
	local travel = min(T * 0.6, 0.5)
	local lead = min(T * 0.95, travel + 0.5)
	at(ctx, T - lead, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		local kind = o.kind or "saw"
		local gc, gm = F.ground(ctx)
		for d = 1, n do
			local g = F.group(ctx, CF(ctx.src()), R)
			local teeth = if ctx.q >= 2 then 12 else 8
			if kind == "ball" then
				g:add("Ball", V3(2, 2, 2), CF(), pal[3], el.mat, el.tr)
				for i = 1, if ctx.q < 1 then 5 else 10 do
					g:add("Block", V3(0.6, 0.6, 0.6) * rnd(0.6, 1.2), ANG(i * 1.1, i * 2.3, 0) * CF(0, 0.85, 0), pal[2 + i % 4], el.mat, el.tr)
				end
			elseif kind == "moon" or kind == "crest" then
				local m = if kind == "crest" then 7 else 9
				for i = 1, m do
					local x = (i - 0.5) / m - 0.5
					local a = x * (if kind == "crest" then 1.9 else 3.6)
					local w = 1 - abs(x) * 1.7
					g:add("Block", V3(0.24, 0.16 + 0.62 * w, 3.9 / m), ANG(a, 0, 0) * CF(0, 1.05, 0), pal[3 + i % 3], el.mat, el.tr)
					if ctx.q >= 1 then
						g:add("Block", V3(0.12, 0.1, 4.2 / m), ANG(a, 0, 0) * CF(0, 1.15 + 0.34 * w, 0), pal[6], el.edge, 0)
					end
				end
			elseif kind == "mint" then
				g:add("Cyl", V3(0.34, 1.9, 1.9), CF(), ICING, M.SmoothPlastic, 0)
				for i = 1, 6 do
					local ray = ANG(i / 6 * TAU, 0, 0)
					g:tri(ray * CF(0, 0.95, 0) * ANG(PI + 0.35, 0, 0), 0.62, 0.95, 0.42, CANDY, M.SmoothPlastic, 0)
					g:add("Block", V3(0.4, 0.3, 1.02), ray * CF(0, 0.98, 0), if i % 2 == 0 then CANDY else ICING, M.SmoothPlastic, 0)
				end
				g:add("Cyl", V3(0.5, 0.5, 0.5), CF(), ICING, M.Neon, 0)
			elseif kind == "flake" then
				for i = 1, 6 do
					local ray = ANG(i / 6 * TAU, 0, 0)
					g:add("Block", V3(0.2, 1.1, 0.2), ray * CF(0, 0.55, 0), pal[5], el.mat, el.tr)
					g:tri(ray * CF(0, 1.02, 0), 0.42, 0.55, 0.2, pal[6], el.edge, 0)
					if ctx.q >= 1 then
						for _, s in { -1, 1 } do
							g:add("Block", V3(0.16, 0.48, 0.14), ray * CF(0, 0.62, 0) * ANG(s * 0.9, 0, 0) * CF(0, 0.24, 0), pal[6], el.edge, 0)
						end
					end
				end
				g:add("Block", V3(0.3, 0.5, 0.5), ANG(PI * 0.25, 0, 0), pal[6], M.Neon, 0)
			elseif kind == "shell" then
				for i = 1, 16 do
					local k = i / 16
					g:add("Ball", V3(1, 1, 1) * (0.28 + 0.5 * k), ANG(i * 0.62, 0, 0) * CF(0, 0.15 + 0.85 * k, 0), pal[2 + i % 4], el.mat, el.tr)
				end
			else
				g:add("Cyl", V3(0.26, 1.7, 1.7), CF(), pal[2], el.mat, el.tr)
				g:add("Cyl", V3(0.36, 0.9, 0.9), CF(), pal[4], el.edge, 0.02)
				for i = 1, teeth do
					g:tri(ANG(i / teeth * TAU, 0, 0) * CF(0, 0.78, 0) * ANG(if kind == "saw" then 0.45 else 0, 0, 0), 0.55, if kind == "sun" and i % 2 == 0 then 1 else 0.6, 0.2, pal[5 + i % 2], el.edge, 0)
				end
			end
			local hitAt = live - (n - d) * min(0.14, live / (n + 2))
			local side = if n == 1 then 0 else (if d % 2 == 0 then 1 else -1) * R * 1.4
			local ground = kind == "saw" or kind == "ball" or o.roll
			local spark = 0
			local go = hitAt - travel
			F.run(ctx, hitAt, function(_, t)
				local grow = max(back(seg(t, 0, max(min(0.35, go), 0.05))), 0)
				local k = seg(t, go, hitAt)
				k = k * k * 0.6 + k * 0.4
				local sc = R * (0.1 + 0.9 * grow) * (if kind == "ball" then 0.45 + 0.55 * k else 1)
				local a = if ground then F.along(ctx, 0.05) + V3(0, sc, 0) else ctx.home() + V3(0, ctx.height + R * 0.9, 0)
				local b = if ground then ctx.ground() + V3(0, max(sc, ctx.tgtHeight * 0.35), 0) else ctx.tgt()
				local p = a:Lerp(b, k) + ctx.dir:Cross(UP) * side * sin(k * PI)
				local face = CFrame.lookAt(p, p + ctx.dir)
				if o.flat then
					face *= ANG(0, 0, PI * 0.5 - 0.25)
				end
				g:set(face * ANG(-t * (8 + 14 * k), 0, 0), sc)
				if k > 0 then
					if not g.tr then
						g.tr = true
						F.trail(g.parts[1], pal[5], R * 0.9, 0.2, pal[3])
					end
					if ground and t >= spark then
						spark = t + (if ctx.q >= 2 then 0.06 else 0.14)
						F.shards(ctx, V3(p.X, ctx.ground().Y + 0.2, p.Z), 2, { size = R * 0.16, speed = 7, up = 10, dir = -ctx.dir, cone = 0.5, colors = { gc, gc }, mat = gm, shape = "chunk", grav = 70, life = 0.45, ground = ctx.ground().Y })
					end
				end
			end, function()
				local cf0 = g.cf
				F.run(ctx, 0.14, function(k, t)
					g:set(cf0 * ANG(-t * 30, 0, 0), R * (1 + 0.15 * k))
				end, function()
					g:burst(cf0.Position, { speed = 16 + R, up = 7, grav = el.grav, life = 0.6, ground = ctx.ground().Y })
				end)
			end)
		end
	end)
end

-------------------------------------------------------------------------------- Strom aus dem Maul
--- Dicker Strahl aus Flammenwürfeln, Splittern oder Tropfen, dreht sich und wächst zum Ziel.
function S.stream(ctx, o)
	local el = F.el(o.el or "fire")
	local R = F.size(ctx) * (o.scale or 1)
	local T = ctx.dur
	local blow = min(T * 0.75, o.long or 0.7)
	at(ctx, T - blow, function(t0)
		local reachT = T - t0
		local live = reachT + 0.22
		local pal = F.pal(ctx)
		local n = if ctx.q >= 2 then 46 elseif ctx.q == 1 then 28 else 16
		local g = F.group(ctx, CF(), 1)
		local info = {}
		local class = if el.shard == "drop" then "Ball" elseif el.shard == "shard" then "Wedge" else "Block"
		for i = 1, n do
			g:add(class, V3(1, 1, 1) * R * 0.1, CF(ctx.src()), pal[2 + i % 5], if i % 4 == 0 then el.edge else el.mat, el.tr)
			info[i] = { o = i / n, a = rnd(0, TAU), r = rnd(0.15, 1), s = rnd(0.5, 1.05) }
		end
		local speed = 1 / max(reachT * 0.75, 0.12)
		F.run(ctx, live, function(_, t)
			local a, b = ctx.src(), ctx.tgt()
			local look = CFrame.lookAt(V3(), b - a)
			local front = min(t * speed, 1)
			local fade = seg(t, live - 0.2, live)
			local cfs = {}
			for i, e in info do
				local k = (e.o + t * speed * 1.2) % 1
				local hide = k > front or (fade > 0 and k < fade)
				local rad = R * 0.95 * k * e.r
				local ang = e.a + t * 9 + k * 4
				cfs[i] = look * ANG(t * 9 + i, t * 7, 0) + a:Lerp(b, k) + look * V3(cos(ang) * rad, sin(ang) * rad, 0)
				g.parts[i].Size = V3(1, 1, 1) * R * (if hide then 0.01 else (0.12 + 0.62 * k) * e.s)
			end
			workspace:BulkMoveTo(g.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end, function()
			g:free()
		end)
		F.stream(ctx, function() return ctx.src():Lerp(ctx.tgt(), rnd(0.1, 1)) end, el.puff, 40, R * 0.9, live)
	end)
end

-------------------------------------------------------------------------------- Bohrer
--- Drehender Kegel aus Stufen und Klingen bohrt sich vom Angreifer ins Ziel.
function S.drill(ctx, o)
	local el = F.el(o.el or "metal")
	local R = F.size(ctx) * (o.scale or 1)
	local T = ctx.dur
	local lead = min(T * 0.92, 0.95)
	at(ctx, T - lead, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		local g = F.group(ctx, CF(ctx.src()), R)
		local n = if ctx.q < 1 then 4 else 6
		for i = 1, n do
			local k = (i - 1) / n
			local w = 1.5 * (1 - k) + 0.12
			local z = 0.6 - 2.6 * (i - 0.5) / n
			g:add("Block", V3(w, w, 2.6 / n * 1.06), CF(0, 0, z) * ANG(0, 0, i * 0.5), pal[2 + i % 3], el.mat, el.tr)
			for s = 0, 1 do
				g:tri(ANG(0, 0, i * 1.3 + s * PI) * CF(0, w * 0.45, z) * ANG(0.5, 0, 0), 0.55, 0.5 * (1 - k) + 0.2, 0.14, pal[6 - s], el.edge, 0)
			end
		end
		local go = live - min(0.28, live * 0.5)
		F.run(ctx, live + 0.24, function(_, t)
			local grow = max(back(seg(t, 0, max(min(0.35, go), 0.05))), 0.05)
			local k = inn(seg(t, go, live))
			local a = ctx.src() + ctx.dir * R * 0.6 + V3(0, R * 0.3, 0)
			local b = ctx.tgt()
			local p = a:Lerp(b, k) - ctx.dir * R * 0.7 * io(seg(t, 0, go)) * (1 - k) + ctx.dir * R * 0.5 * seg(t, live, live + 0.24)
			g:set(CFrame.lookAt(p, p + (b - a)) * ANG(0, 0, t * (10 + 25 * seg(t, 0, live))), R * grow)
			if t > live and math.random() < 0.7 then
				Kit.sparks(ctx, b, 4, pal[5], { speed = 20, size = R * 0.16, life = 0.35, dir = -ctx.dir, spread = 60 })
			end
		end, function()
			g:burst(g.cf.Position, { speed = 16 + R, up = 5, grav = el.grav, life = 0.55, ground = ctx.ground().Y })
		end)
	end)
end

return S
