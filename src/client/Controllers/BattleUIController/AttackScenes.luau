--!nonstrict
--[[
	BattleUIController/AttackScenes.luau – Angriffs-Szenen Teil 1: Körperwaffen (19.12.2026).

	Szenen sind Funktionen S.<name>(ctx, o): ctx.dur = Sekunden bis zum Einschlag, o = Angaben aus
	Animations/AttackSignatures.luau ({ form, kind, el, n, … }). Jede Szene baut ihr Gebilde auf (Spannung), schlägt
	genau bei ctx.dur zu und zerspringt danach selbst. Sie muss mit 0,12 bis 4 Sekunden zurechtkommen.
	Teil 2 (Naturgewalten) steht in AttackScenes2.luau, Einschläge in AttackImpacts.luau.
]]

local F = require(script.Parent:WaitForChild("AttackForge"))
local Kit = F.Kit
local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, max, min, abs, floor = math.sin, math.cos, math.max, math.min, math.abs, math.floor
local PI = math.pi
local UP = Vector3.yAxis
local seg, out, inn, io, back, rnd = F.seg, F.out, F.inn, F.io, F.back, F.rnd
local M = Enum.Material

local S = {}

--- Zeitplan: Beginn des Gebildes, Beginn des Zuschlags, Ende.
local function plan(ctx, lead, strike)
	local T = ctx.dur
	local hit = min(strike or 0.14, T * 0.4)
	local start = max(0, T - (lead or 0.8))
	return T, start, T - hit
end
--- Szene erst bei `start` aufbauen (spart Teile beim langen Ausholen).
local function at(ctx, start, fn)
	if start <= 0.02 then
		fn(0)
	else
		ctx.later(start, function() fn(start) end)
	end
end

-------------------------------------------------------------------------------- Geister-Kiefer
-- kind: "rex" (breit, dicke Zähne), "blade" (Sägezähne), "croc" (lang, schmal), "shark" (nur Zahnreihen, von unten),
--       "needle" (viele dünne Zähne), "beak" (Schnabel ohne Zähne), "sabre" (zwei riesige Säbel)
-- from: "front" (Standard), "ground" (bricht aus dem Boden), "side" (schnappt quer), "sky" (von oben)
local JAWS = {
	rex = { L = 1.9, W = 0.62, teeth = 6, tooth = 0.52, thick = 0.3, open = 0.75 },
	blade = { L = 1.7, W = 0.46, teeth = 8, tooth = 0.4, thick = 0.2, open = 0.85 },
	croc = { L = 2.7, W = 0.34, teeth = 10, tooth = 0.34, thick = 0.2, open = 0.62 },
	shark = { L = 1.5, W = 0.85, teeth = 8, tooth = 0.55, thick = 0.16, open = 0.95 },
	needle = { L = 2.2, W = 0.36, teeth = 12, tooth = 0.46, thick = 0.14, open = 0.7 },
	beak = { L = 2.1, W = 0.36, teeth = 0, tooth = 0, thick = 0.34, open = 0.55 },
	sabre = { L = 1.4, W = 0.5, teeth = 4, tooth = 0.3, thick = 0.26, open = 1.05 },
}
local function halfJaw(ctx, cf, R, d, el, upper)
	local pal = F.pal(ctx)
	local g = F.group(ctx, cf, R)
	local y = if upper then 1 else -1
	local L, W, th = d.L, d.W, d.thick
	local body, rim = pal[2], pal[3]
	-- Kieferäste laufen vorne zusammen
	for _, sx in { -1, 1 } do
		local a = V3(sx * W, 0, 0)
		local b = V3(sx * W * 0.42, 0, -L)
		local mid = a:Lerp(b, 0.5)
		local look = CFrame.lookAt(mid, b)
		g:add("Block", V3(th * 0.8, th, (b - a).Magnitude), look * CF(0, y * th * 0.5, 0), body, el.mat, el.tr)
		if ctx.q >= 1 then
			g:add("Block", V3(th * 0.35, th * 0.3, (b - a).Magnitude * 0.98), look * CF(sx * th * 0.3, 0, 0), rim, el.edge, 0.1)
		end
		for i = 1, d.teeth do
			local k = (i - 0.4) / d.teeth
			if ctx.q >= 1 or i % 2 == 1 then
				local h = d.tooth * (0.6 + 0.55 * abs(sin(i * 2.1 + (if upper then 0 else 1.2)))) * (if upper then 1 else 0.82)
				g:tri(CF(a:Lerp(b, k)) * ANG(if upper then PI else 0, 0, 0), L / d.teeth * 0.95, h, 0.12, pal[6], M.SmoothPlastic, 0)
			end
		end
	end
	-- Schnauze und Gaumen
	g:add("Block", V3(W * 1.05, th * 1.1, L * 0.24), CF(0, y * th * 0.55, -L * 0.96), body, el.mat, el.tr)
	g:add("Block", V3(W * 1.5, th * 0.5, L * 0.8), CF(0, y * th * 0.8, -L * 0.45), pal[1], el.mat, min(el.tr + 0.1, 0.6))
	if d.teeth > 0 then
		for _, sx in { -1, 1 } do
			g:tri(CF(sx * W * 0.3, 0, -L * 1.02) * ANG(if upper then PI else 0, 0, 0), 0.2, d.tooth * 1.15, 0.16, pal[6], M.SmoothPlastic, 0)
		end
	else
		-- Schnabelspitze hakt nach innen
		g:tri(CF(0, y * th * 0.4, -L * 1.08) * ANG(-PI * 0.5 - y * 0.35, 0, 0), th * 1.2, L * 0.42, W * 0.5, pal[5], M.SmoothPlastic, 0)
	end
	if upper then
		-- Stirn, Brauen und glühende Augen: daran erkennt man den Geisterkopf
		g:add("Block", V3(W * 1.7, th * 1.5, L * 0.5), CF(0, th * 1.3, -L * 0.06), body, el.mat, el.tr)
		for _, sx in { -1, 1 } do
			g:add("Block", V3(th * 0.5, th * 0.4, L * 0.34), CF(sx * W * 0.72, th * 2.05, -L * 0.2) * ANG(-0.25, 0, sx * -0.3), pal[1], el.mat, 0)
			g:add("Ball", V3(1, 1, 1) * th * 0.62, CF(sx * W * 0.84, th * 1.5, -L * 0.2), pal[6], M.Neon, 0)
		end
	end
	return g
end
function S.jaws(ctx, o)
	local d = JAWS[o.kind or "rex"] or JAWS.rex
	local el = F.el(o.el or "spirit")
	local R = F.size(ctx) * (o.scale or 1)
	local snaps = o.n or 1
	local T, start, _ = plan(ctx, 0.75 + 0.22 * (snaps - 1), 0.1)
	at(ctx, start, function(t0)
		local base = F.base(ctx)
		local from = o.from or "front"
		local c = ctx.tgtHeight * 0.45
		local hinge
		if from == "ground" then
			hinge = base * CF(0, -R * 0.5, 0) * ANG(PI * 0.5, 0, 0)
		elseif from == "sky" then
			hinge = base * CF(0, c + R * 1.9, 0) * ANG(-PI * 0.5, 0, 0)
		elseif from == "side" then
			-- 22.12.2026: immer von der Seite, die von der Kamera weg liegt. Sonst steht der Kiefer wie eine Säule vor
			-- dem Dino und verdeckt den Kampf.
			local camera = workspace.CurrentCamera
			local away = if camera and base:PointToObjectSpace(camera.CFrame.Position).X < 0 then 1 else -1
			hinge = base * CF(away * R * d.L * 0.6, c, 0) * ANG(0, away * PI * 0.5, 0) * ANG(0, 0, PI * 0.5)
		else
			hinge = base * CF(0, c, R * d.L * 0.62)
		end
		hinge *= ANG(0, 0, o.roll or 0)
		local up = halfJaw(ctx, hinge, R, d, el, true)
		local low = halfJaw(ctx, hinge, R, d, el, false)
		if o.kind == "sabre" then
			local pal = F.pal(ctx)
			for _, sx in { -1, 1 } do
				up:horn(CF(sx * d.W * 0.42, 0, -d.L * 0.86) * ANG(PI, 0, 0), 1.5, 0.28, -0.5, 4, pal[5], pal[6], M.SmoothPlastic, 0, 0.6)
			end
			up:set(nil, R)
		end
		local live = T - t0
		local each = min(0.24, live * 0.45)
		F.stream(ctx, function() return hinge.Position end, el.puff, 26, R * 0.3, live)
		local span = live
		F.run(ctx, span, function(k, t)
			local grow = out(seg(t, 0, min(0.22, live * 0.4)))
			-- letzter Biss endet genau bei T, frühere davor
			local left = live - t
			local idx = floor(left / each)
			local open
			if idx < snaps then
				local ph = 1 - (left - idx * each) / each
				open = if idx == snaps - 1 and snaps == 1 then 1 - inn(seg(ph, 0.45, 1)) else (if ph < 0.5 then io(ph * 2) else 1 - inn((ph - 0.5) * 2))
			else
				open = 0.55 + 0.45 * grow
			end
			local tremble = sin(t * 46) * 0.03 * (1 - open * 0.3)
			local a = d.open * open + tremble
			local pull = (1 - grow) * R * 0.8 + open * R * 0.22
			local h = hinge * CF(0, 0, pull) * ANG(0, 0, (o.twist or 0) * (1 - seg(t, live - each, live)))
			up:set(h * ANG(a, 0, 0), R * (0.35 + 0.65 * grow))
			low:set(h * ANG(-a, 0, 0), R * (0.35 + 0.65 * grow))
			if t < 0.1 then
				up:alpha(1 - t * 10)
				low:alpha(1 - t * 10)
			end
		end, function()
			local p = (hinge * CF(0, 0, -R * d.L * 0.55)).Position
			local tear = o.tear or 0
			-- Biss hält kurz fest (Reissen), dann zerspringt der Kopf
			F.run(ctx, 0.1 + tear, function(_, t)
				local sh = sin(t * 60) * 0.12
				local h = hinge * ANG(0, sh * (if tear > 0 then 2.2 else 0.4), (if tear > 0 then t * (o.spin or 0) else 0))
				up:set(h)
				low:set(h)
			end, function()
				local opt = { speed = 13 + R, up = 7, grav = el.grav, life = 0.6, ground = ctx.ground().Y }
				up:burst(p, opt)
				low:burst(p, opt)
			end)
		end)
	end)
end

-------------------------------------------------------------------------------- Riesige Krallen
-- kind: "talon" (3 Krallen), "scythe" (2–3 lange Sensen), "hook" (1 Sichelkralle), "paw" (4 Krallen mit Pranke)
-- cut: "down" (von oben), "cross" (über Kreuz), "side" (quer), "up" (Aufwärtshaken)
function S.claws(ctx, o)
	local el = F.el(o.el or "spirit")
	local R = F.size(ctx) * (o.scale or 1)
	local kind = o.kind or "talon"
	local blades = if kind == "scythe" then 3 elseif kind == "hook" then 1 elseif kind == "paw" then 4 else 3
	local len = if kind == "scythe" then 2.6 elseif kind == "hook" then 2.5 else 1.7
	local wid = if kind == "hook" then 0.55 elseif kind == "scythe" then 0.3 else 0.34
	local n = o.n or 1
	local each = 0.17
	local T, start = plan(ctx, 0.5 + each * n, 0.14)
	at(ctx, start, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		for i = 1, n do
			local hitAt = live - (n - i) * min(each, live / (n + 1))
			local cut = o.cut or "down"
			if cut == "cross" then
				cut = if i % 2 == 1 then "down" else "downL"
			end
			local base = F.base(ctx) * CF(0, ctx.tgtHeight * 0.45, 0)
			-- Drehpunkt der Pranke hinter dem Ziel-Mittelpunkt, Schlag = Drehung um die Blickachse
			local tilt = if cut == "downL" then 0.6 elseif cut == "side" then PI * 0.5 elseif cut == "up" then PI else -0.6
			local pivot = base * ANG(0, 0, tilt)
			local g = F.group(ctx, pivot, R)
			for b = 1, blades do
				local x = (b - (blades + 1) / 2) * (if kind == "scythe" then 0.62 else 0.42)
				local mid = 1 - abs(b - (blades + 1) / 2) * 0.12
				g:horn(CF(x, 1.1, 0.5) * ANG(PI * 0.86, 0, 0), len * mid, wid, if kind == "scythe" then 1.5 else 1.2, 5, pal[2], pal[5], el.mat, el.tr, 0.4)
				if ctx.q >= 1 then
					g:add("Ball", V3(1, 1, 1) * wid * 1.5, CF(x, 1.15, 0.5), pal[2], el.mat, el.tr)
				end
			end
			if kind == "paw" then
				g:add("Block", V3(1.9, 0.6, 1.1), CF(0, 1.5, 0.6), pal[2], el.mat, el.tr)
				g:add("Block", V3(1.5, 0.3, 0.8), CF(0, 1.85, 0.6), pal[1], el.mat, el.tr)
			end
			local tips = {}
			if ctx.q >= 1 then
				for j = 1, #g.parts, max(1, floor(#g.parts / blades)) do
					table.insert(tips, g.parts[min(j + 5, #g.parts)])
				end
			end
			g:alpha(1)
			local born = max(0, hitAt - 0.5)
			local trails = false
			F.run(ctx, hitAt + 0.12, function(_, t)
				local grow = out(seg(t, born, born + 0.16))
				local raise = io(seg(t, born, hitAt - 0.13))
				local strike = inn(seg(t, hitAt - 0.13, hitAt)) + 0.5 * seg(t, hitAt, hitAt + 0.12)
				if t >= born then
					g:alpha(1 - grow)
				end
				if strike > 0 and not trails then
					trails = true
					for _, p in tips do
						F.trail(p, pal[4], R * 0.35, 0.16, pal[3])
					end
				end
				g:set(pivot * CF(0, R * (1.1 + 0.5 * raise - 2.6 * strike), R * (0.5 - 0.5 * strike)) * ANG(0.5 * raise - 1.5 * strike, 0, 0), R * (0.5 + 0.5 * grow))
			end, function()
				g:burst(pivot.Position, { speed = 10 + R, up = 4, grav = el.grav, life = 0.45, dir = -pivot.UpVector, push = 14 })
			end)
			ctx.later(hitAt, function()
				-- Risse in der Luft: je Kralle eine Sichel
				for b = 1, if ctx.q < 1 then 2 else blades do
					local x = (b - (blades + 1) / 2) * R * 0.42
					local arc = Kit.arc(ctx, pivot * CF(x, 0, 0) * ANG(0, PI * 0.5, 0), R * 1.5, -1.1, 1.1, R * 0.2, pal[4], { mode = "moon", life = 0.5, coreColor = pal[6] })
					Kit.wipe(arc, 0.26)
				end
			end)
		end
	end)
end

-------------------------------------------------------------------------------- Horn-Sturm
-- kind: "tri" (3 Hörner mit Nackenschild), "uni" (ein langes Horn), "twin" (zwei Stosszähne), "antler" (Schaufelgeweih),
--       "crown" (Stachelkranz), "bull" (zwei kurze Brauenhörner), "pike" (Lanze aus dem Maul)
local function buildHorns(ctx, g, kind, pal, el)
	local tipM = M.SmoothPlastic
	local function horn(x, y, z, yaw, pitch, len, wid, bend, n)
		g:horn(CF(x, y, z) * ANG(0, yaw, 0) * ANG(-pitch, 0, 0), len, wid, bend, n or 5, pal[3], pal[6], tipM, 0)
	end
	if kind == "tri" then
		horn(-0.45, 0.5, 0, 0.12, 1.1, 1.9, 0.3, 0.35)
		horn(0.45, 0.5, 0, -0.12, 1.1, 1.9, 0.3, 0.35)
		horn(0, 0, -0.35, 0, 1.1, 0.8, 0.26, 0.2, 3)
		for i = -3, 3 do
			local a = i / 3 * 1.45
			g:add("Block", V3(0.62, 0.9, 0.16), CF(sin(a) * 1.05, 0.75 + cos(a) * 0.75, 0.55) * ANG(0.35, 0, -a), if i % 2 == 0 then pal[2] else pal[1], el.mat, el.tr)
			if ctx.q >= 1 then
				g:tri(CF(sin(a) * 1.5, 0.75 + cos(a) * 1.2, 0.6) * ANG(0.35, 0, -a) * ANG(0, PI * 0.5, 0), 0.3, 0.34, 0.12, pal[5], M.SmoothPlastic, 0)
			end
		end
	elseif kind == "uni" then
		horn(0, 0.1, 0, 0, 1.15, 2.7, 0.5, 0.55, 7)
		g:add("Block", V3(0.9, 0.7, 0.8), CF(0, 0, 0.3), pal[2], el.mat, el.tr)
	elseif kind == "twin" then
		horn(-0.42, -0.1, 0, 0.28, 1.75, 2.5, 0.28, -1.5, 7)
		horn(0.42, -0.1, 0, -0.28, 1.75, 2.5, 0.28, -1.5, 7)
		g:add("Block", V3(1.2, 0.9, 0.6), CF(0, 0.35, 0.35), pal[2], el.mat, el.tr)
	elseif kind == "antler" then
		for _, sx in { -1, 1 } do
			g:add("Block", V3(0.95, 0.16, 0.75), CF(sx * 0.85, 0.75, -0.15) * ANG(-0.5, 0, sx * 0.35), pal[3], el.mat, 0)
			for i = 1, 5 do
				g:horn(CF(sx * (0.35 + i * 0.22), 0.75 + i * 0.05, -0.4) * ANG(0, -sx * (i - 2) * 0.22, 0) * ANG(-1.0, 0, 0), 0.9 + 0.12 * i, 0.15, -0.5, 3, pal[4], pal[6], tipM, 0)
			end
		end
	elseif kind == "crown" then
		for i = -4, 4 do
			local a = i / 4 * 1.5
			horn(sin(a) * 0.8, 0.5 + cos(a) * 0.6, 0.2, -a * 0.6, 0.7, 1.5 - abs(i) * 0.1, 0.22, -0.2, 3)
		end
		horn(0, 0.1, -0.2, 0, 1.2, 1.6, 0.34, 0.2, 4)
	elseif kind == "bull" then
		horn(-0.5, 0.35, 0, 0.55, 0.9, 1.5, 0.36, 0.9)
		horn(0.5, 0.35, 0, -0.55, 0.9, 1.5, 0.36, 0.9)
		g:add("Block", V3(1.1, 0.8, 0.9), CF(0, 0, 0.3), pal[2], el.mat, el.tr)
	else -- pike
		horn(0, 0.2, 0, 0, PI * 0.5, 3.4, 0.34, 0, 6)
		for i = 0, 2 do
			g:tri(CF(0, 0.2, 0.2) * ANG(0, 0, i * PI * 2 / 3) * CF(0, 0.12, 0) * ANG(0.6, 0, 0), 0.5, 0.8, 0.1, pal[3], el.mat, el.tr)
		end
	end
end
function S.horns(ctx, o)
	local el = F.el(o.el or "rock")
	local R = F.size(ctx) * (o.scale or 1)
	local T, start, go = plan(ctx, 0.75, 0.26)
	at(ctx, start, function(t0)
		local live, rush = T - t0, go - t0
		local pal = F.pal(ctx)
		local y = ctx.tgtHeight * (if o.kind == "twin" or o.kind == "uni" then 0.28 else 0.4)
		local g = F.group(ctx, F.base(ctx), R)
		buildHorns(ctx, g, o.kind or "tri", pal, el)
		local a, b = F.along(ctx, 0.12), ctx.ground() - ctx.dir * R * 1.0
		local look = CFrame.lookAt(V3(), ctx.dir)
		local gc, gm = F.ground(ctx)
		local nextKick = 0
		F.run(ctx, live, function(_, t)
			local grow = back(seg(t, 0, min(0.28, rush + 0.01)))
			local k = inn(seg(t, rush, live))
			local wob = sin(t * 40) * 0.04 * (1 - k)
			local lower = io(seg(t, 0, rush)) * 0.35 * (1 - k)
			local pos = a:Lerp(b, k) - ctx.dir * R * 0.5 * io(seg(t, 0, rush)) * (1 - k)
			g:set(look + pos + V3(0, y, 0), R * (0.2 + 0.8 * max(grow, 0)))
			g:set(g.cf * ANG(-lower + wob, 0, wob))
			-- Pflug: der Boden spritzt links und rechts weg
			if k > 0 and k >= nextKick then
				nextKick = k + (if ctx.q >= 2 then 0.16 else 0.3)
				for _, sd in { -1, 1 } do
					local p = pos + ctx.dir:Cross(UP) * sd * R * 0.6
					F.shards(ctx, V3(p.X, ctx.ground().Y + 0.2, p.Z), 3, { size = R * 0.2, speed = R * 2.2, up = R * 2.6, colors = { gc, gc }, mat = gm, shape = "chunk", dir = ctx.dir:Cross(UP) * sd, cone = 0.5, grav = 70, life = 0.6, ground = ctx.ground().Y })
				end
				F.puff(ctx, pos + V3(0, 0.6, 0), el.puff, 3, R * 0.6, 4)
			end
		end, function()
			-- Stoss nach oben: aufspiessen und hochreissen
			local cf0 = g.cf
			F.run(ctx, 0.2, function(k)
				g:set(cf0 * CF(0, R * 0.8 * out(k), -R * 0.5 * out(k)) * ANG((o.lift or 0.7) * out(k), 0, 0))
			end, function()
				g:burst(cf0.Position, { speed = 10 + R * 0.8, up = 9, grav = el.grav, life = 0.6, ground = ctx.ground().Y, dir = ctx.dir })
			end)
		end)
	end)
end

-------------------------------------------------------------------------------- Keule / Hammer / Fuss / Faust
-- kind: "ball" (Knochenkeule), "morning" (Stachelkugel), "axe" (Plattenbeil), "log" (Baumstamm), "fist" (Faust),
--       "foot" (Riesenfuss), "fluke" (Schwanzflosse), "skull" (Kuppelschädel), "anvil" (Quader), "hoof" (Huf)
local function buildWeapon(ctx, g, kind, pal, el)
	if kind == "ball" then
		g:add("Ball", V3(1.5, 1.5, 1.5), CF(), pal[2], el.mat, el.tr)
		g:add("Ball", V3(1.15, 1.15, 1.15), CF(0.6, 0, 0), pal[3], el.mat, el.tr)
		g:add("Ball", V3(1.15, 1.15, 1.15), CF(-0.6, 0, 0), pal[3], el.mat, el.tr)
		for i = 0, 2 do
			g:add("Block", V3(0.42 - i * 0.05, 0.62, 0.42 - i * 0.05), CF(0, 0.9 + i * 0.55, 0), pal[if i % 2 == 0 then 1 else 2], el.mat, el.tr)
		end
	elseif kind == "morning" then
		g:add("Ball", V3(1.5, 1.5, 1.5), CF(), pal[2], el.mat, el.tr)
		for i = 0, 7 do
			local a = i / 8 * PI * 2
			g:spike(ANG(0, a, 0) * ANG(if i % 2 == 0 then PI * 0.5 else PI * 0.68, 0, 0) * CF(0, 0.6, 0), 0.5, 0.9, pal[5], M.SmoothPlastic, 0)
		end
		g:spike(ANG(PI, 0, 0) * CF(0, 0.6, 0), 0.6, 1, pal[6], M.SmoothPlastic, 0)
		g:add("Block", V3(0.4, 1.6, 0.4), CF(0, 1.4, 0), pal[1], el.mat, el.tr)
	elseif kind == "axe" then
		for i = -2, 2 do
			g:tri(CF(0, 0.3, i * 0.5) * ANG(PI, 0, 0) * ANG(i * 0.22, 0, 0), 0.75, 1.7 - abs(i) * 0.25, 0.2, if i % 2 == 0 then pal[3] else pal[4], el.mat, el.tr)
		end
		g:add("Block", V3(0.4, 0.5, 2.8), CF(0, 0.5, 0), pal[1], el.mat, el.tr)
	elseif kind == "log" then
		g:add("Cyl", V3(4.2, 0.95, 0.95), ANG(0, PI * 0.5, 0), pal[2], M.Wood, 0)
		g:add("Cyl", V3(4.26, 0.7, 0.7), ANG(0, PI * 0.5, 0), pal[5], M.Wood, 0)
		for i = 0, 2 do
			g:horn(CF(0, 0, -1.2 + i * 1.2) * ANG(0, 0, i * 2.1) * CF(0, 0.4, 0), 0.9, 0.22, 0.3, 2, pal[1], pal[2], M.Wood, 0)
		end
	elseif kind == "fist" then
		g:add("Block", V3(1.5, 1.2, 1.2), CF(0, 0.25, 0), pal[2], el.mat, el.tr)
		for i = 0, 3 do
			g:add("Block", V3(0.36, 0.75, 0.62), CF(-0.57 + i * 0.38, -0.45, -0.2), pal[if i % 2 == 0 then 3 else 4], el.mat, el.tr)
		end
		g:add("Block", V3(0.42, 0.42, 0.95), CF(0.85, -0.05, -0.25) * ANG(0, 0.3, 0), pal[3], el.mat, el.tr)
		g:add("Block", V3(1, 1.3, 0.9), CF(0, 1.35, 0.05), pal[1], el.mat, el.tr)
	elseif kind == "foot" then
		g:add("Cyl", V3(2.2, 1.35, 1.35), CF(0, 1.2, 0) * ANG(0, 0, PI * 0.5), pal[2], el.mat, el.tr)
		g:add("Cyl", V3(0.7, 1.9, 1.9), CF(0, 0, 0) * ANG(0, 0, PI * 0.5), pal[3], el.mat, el.tr)
		for i = -2, 2 do
			local a = i * 0.45
			g:add("Block", V3(0.36, 0.36, 0.5), CF(sin(a) * 0.95, -0.12, -cos(a) * 0.95) * ANG(0, -a, 0), pal[6], M.SmoothPlastic, 0)
		end
	elseif kind == "hoof" then
		for _, sx in { -1, 1 } do
			g:add("Block", V3(0.62, 0.7, 1.35), CF(sx * 0.36, 0, 0) * ANG(0, sx * 0.08, 0), pal[1], el.mat, 0)
			g:add("Wedge", V3(0.62, 0.7, 0.5), CF(sx * 0.36, 0, -0.9), pal[2], el.mat, 0)
		end
		g:add("Block", V3(1, 1.8, 0.9), CF(0, 1.2, 0.15), pal[3], el.mat, el.tr)
	elseif kind == "fluke" then
		for _, sx in { -1, 1 } do
			for i = 0, 3 do
				g:add("Block", V3(0.62, 0.22, 1.25 - i * 0.24), CF(sx * (0.35 + i * 0.52), 0, i * 0.22) * ANG(0, -sx * 0.25, 0), pal[2 + (i % 3)], el.mat, el.tr)
			end
		end
		g:add("Block", V3(0.5, 0.4, 2), CF(0, 0, 1.2), pal[1], el.mat, el.tr)
	elseif kind == "skull" then
		g:add("Ball", V3(1.9, 1.9, 1.9), CF(0, 0, 0), pal[4], el.mat, el.tr)
		g:add("Block", V3(1.3, 0.8, 1.2), CF(0, 0.75, 0.5), pal[2], el.mat, el.tr)
		for i = 0, 8 do
			local a = i / 9 * PI * 2
			g:tri(CF(cos(a) * 0.9, 0.45, sin(a) * 0.9) * ANG(0, -a, 0) * ANG(0, 0, -1.9), 0.34, 0.5, 0.2, pal[6], M.SmoothPlastic, 0)
		end
	else -- anvil
		g:add("Block", V3(1.9, 1.5, 1.9), CF(), pal[2], el.mat, el.tr)
		g:add("Block", V3(2.15, 0.3, 2.15), CF(0, -0.6, 0), pal[4], el.edge, 0)
		g:add("Block", V3(2.15, 0.3, 2.15), CF(0, 0.6, 0), pal[1], el.mat, 0)
	end
end
-- path: "over" (im Bogen vom Angreifer), "down" (gerade von oben), "sweep" (waagrecht), "punch" (gerade nach vorn)
function S.club(ctx, o)
	local el = F.el(o.el or "rock")
	local R = F.size(ctx) * (o.scale or 1)
	local n = o.n or 1
	local each = 0.2
	local T, start = plan(ctx, 0.7 + (n - 1) * each, 0.16)
	at(ctx, start, function(t0)
		local live = T - t0
		for i = 1, n do
			local g = F.group(ctx, F.base(ctx), R)
			buildWeapon(ctx, g, o.kind or "ball", F.pal(ctx), el)
			g:alpha(1)
			local hitAt = live - (n - i) * min(each, live / (n + 1))
			local born = max(0, hitAt - 0.62)
			local go = max(born + 0.02, hitAt - min(0.18, live * 0.45))
			local base = F.base(ctx)
			local path = o.path or "over"
			local spread = if n > 1 then (i - (n + 1) / 2) * R * 0.7 else 0
			local trail = false
			local function pose(t)
				local grow = max(back(seg(t, born, min(born + 0.25, go))), 0)
				local k = inn(seg(t, go, hitAt))
				local hang = io(seg(t, born, go))
				if path == "down" then
					local top = ctx.tgtHeight * 0.8 + R * 2.4
					return base * CF(spread, top + hang * R * 0.5 - (top + R * 0.5 - R * 0.5 - ctx.tgtHeight * 0.25) * k, 0), grow
				elseif path == "sweep" then
					local a = -1.9 - 0.5 * hang + 2.5 * k
					local rad = R * 2.1
					return base * CF(0, ctx.tgtHeight * 0.4, rad) * ANG(0, -a, 0) * CF(0, 0, -rad) * ANG(0, 0, PI * 0.5), grow
				elseif path == "punch" then
					return base * CF(spread, ctx.tgtHeight * 0.45, R * (2.2 + 0.7 * hang - 2.2 * k)) * ANG(PI * 0.5, 0, 0), grow
				end
				-- Bogen über Kopf
				local a = (-0.5 - 0.55 * hang) + 2.1 * k
				local rad = R * 2.4
				return base * CF(spread, R * 0.4, rad * 0.95) * ANG(-a, 0, 0) * CF(0, rad * 0.98, 0) * ANG(-PI * 0.5 + a * 0.2, 0, 0), grow
			end
			F.run(ctx, hitAt, function(_, t)
				if t >= born then
					local cf, grow = pose(t)
					g:alpha(1 - seg(t, born, born + 0.1))
					g:set(cf, R * (0.25 + 0.75 * grow))
					if t > go and not trail and g.parts[1] then
						trail = true
						local pal = F.pal(ctx)
						F.trail(g.parts[1], pal[4], R * 1.1, 0.2, pal[2])
					end
				end
			end, function()
				local cf0 = g.cf
				F.run(ctx, 0.12, function(k)
					g:set(cf0 * CF(0, sin(k * PI) * R * 0.12, 0))
				end, function()
					g:burst(cf0.Position - V3(0, R * 0.5, 0), { speed = 11 + R, up = 10, grav = el.grav, life = 0.7, ground = ctx.ground().Y })
				end)
			end)
		end
	end)
end

-------------------------------------------------------------------------------- Geister-Rudel
-- kind: "raptor", "wolf", "bird", "fish" · n Anzahl · jedes Tier rast aus einer anderen Richtung durch das Ziel
local function beast(ctx, g, kind, pal, el)
	local c, d, e = pal[2], pal[1], pal[6]
	if kind == "fish" then
		g:add("Block", V3(0.45, 0.6, 1.7), CF(), c, el.mat, el.tr)
		g:tri(CF(0, 0, -0.8) * ANG(-PI * 0.5, 0, 0) * ANG(0, PI * 0.5, 0), 0.5, 0.8, 0.4, c, el.mat, el.tr)
		g:tri(CF(0, 0.2, -0.1), 0.7, 0.75, 0.1, pal[3], el.mat, el.tr)
		g:tri(CF(0, 0, 0.75) * ANG(PI * 0.5, 0, 0), 1.2, 0.6, 0.1, pal[3], el.mat, el.tr)
	elseif kind == "bird" then
		g:add("Block", V3(0.4, 0.4, 1.3), CF(), c, el.mat, el.tr)
		g:tri(CF(0, 0.05, -0.6) * ANG(-PI * 0.5, 0, 0), 0.3, 0.7, 0.2, e, M.SmoothPlastic, 0)
		for _, sx in { -1, 1 } do
			g:add("Block", V3(1.1, 0.1, 0.7), CF(sx * 0.7, 0.15, 0) * ANG(0, -sx * 0.25, sx * 0.3), pal[3], el.mat, el.tr)
			g:add("Block", V3(0.9, 0.08, 0.45), CF(sx * 1.55, 0.4, 0.25) * ANG(0, -sx * 0.55, sx * 0.15), pal[4], el.mat, el.tr)
		end
	else
		local wolf = kind == "wolf"
		g:add("Block", V3(0.42, 0.5, 1.35), CF(0, 0.75, 0), c, el.mat, el.tr)
		g:add("Block", V3(0.3, 0.3, 0.75), CF(0, if wolf then 1.0 else 1.25, -0.95) * ANG(-0.15, 0, 0), c, el.mat, el.tr)
		g:add("Block", V3(0.24, 0.12, 0.6), CF(0, if wolf then 0.78 else 1.02, -0.95) * ANG(-0.5, 0, 0), d, el.mat, el.tr)
		g:add("Block", V3(0.28, 0.6, 0.28), CF(0, 1, -0.6) * ANG(-0.6, 0, 0), c, el.mat, el.tr)
		g:horn(CF(0, 0.8, 0.6) * ANG(PI * 0.5, 0, 0), if wolf then 0.9 else 1.5, 0.26, -0.4, 3, c, pal[4], el.mat, el.tr)
		for _, sx in { -1, 1 } do
			g:add("Ball", V3(0.14, 0.14, 0.14), CF(sx * 0.16, if wolf then 1.1 else 1.35, -1.1), e, M.Neon, 0)
			g:add("Block", V3(0.18, 0.75, 0.24), CF(sx * 0.2, 0.4, 0.45) * ANG(sx * 0.6, 0, 0), d, el.mat, el.tr)
			if wolf then
				g:add("Block", V3(0.16, 0.75, 0.2), CF(sx * 0.2, 0.4, -0.5) * ANG(-sx * 0.6, 0, 0), d, el.mat, el.tr)
				g:tri(CF(sx * 0.12, 1.1, -0.75), 0.2, 0.3, 0.1, c, el.mat, el.tr)
			else
				g:tri(CF(sx * 0.2, 0.8, -0.65) * ANG(-2, 0, 0), 0.16, 0.5, 0.1, e, M.SmoothPlastic, 0)
			end
		end
	end
end
function S.pack(ctx, o)
	local el = F.el(o.el or "spirit")
	local R = F.size(ctx) * 0.62 * (o.scale or 1)
	local n = o.n or 3
	if ctx.q < 1 then
		n = min(n, 2)
	end
	local each = 0.13
	local T, start = plan(ctx, 0.65 + each * (n - 1), 0.2)
	at(ctx, start, function(t0)
		local live = T - t0
		local base = F.base(ctx)
		for i = 1, n do
			local g = F.group(ctx, base, R)
			beast(ctx, g, o.kind or "raptor", F.pal(ctx), el)
			g:alpha(1)
			local hitAt = live - (n - i) * min(each, live / (n + 1))
			local dash = min(0.26, hitAt * 0.6)
			local born = max(0, hitAt - dash - 0.28)
			local spread = if n == 1 then 0 else ((i - 1) / (n - 1) - 0.5) * (if o.surround then PI * 1.5 else 1.7)
			local face = base * ANG(0, spread, 0)
			local h = if o.kind == "bird" then ctx.tgtHeight * 0.4 elseif o.kind == "fish" then ctx.tgtHeight * 0.4 else 0
			local far = R * 5.2 + ctx.tgtReach
			F.run(ctx, hitAt + 0.14, function(_, t)
				if t < born then
					return
				end
				local k = inn(seg(t, hitAt - dash, hitAt)) + 1.6 * seg(t, hitAt, hitAt + 0.14)
				local crouch = io(seg(t, born, hitAt - dash)) * (1 - seg(t, hitAt - dash, hitAt - dash * 0.6))
				local hop = sin(min(k, 1) * PI) * R * (if o.kind == "bird" then -1.6 else 1.3) * (if o.kind == "fish" then -0.6 else 1)
				local high = if o.kind == "bird" then (1 - min(k, 1)) * R * 2.6 else 0
				g:alpha(1 - seg(t, born, born + 0.12) + seg(t, hitAt, hitAt + 0.14))
				g:set(face * CF(0, h + hop + high - crouch * R * 0.15, far * (1 - min(k, 1) * 0.92) - max(k - 1, 0) * R * 2) * ANG((if k > 0 and k < 1 then 0.35 - 0.8 * k else 0) - high * 0.04, 0, sin(t * 30 + i) * 0.06))
				if k > 0 and not g.tr then
					g.tr = true
					F.trail(g.parts[1], F.pal(ctx)[4], R * 0.8, 0.18, F.pal(ctx)[3])
				end
			end, function()
				g:free()
			end)
			ctx.later(hitAt, function()
				local pal = F.pal(ctx)
				local arc = Kit.arc(ctx, face * CF(0, ctx.tgtHeight * 0.45, 0) * ANG(0, 0, rnd(-0.6, 0.6)) * ANG(0, PI * 0.5, 0), R * 1.5, -0.9, 0.9, R * 0.24, pal[4], { mode = "moon", life = 0.4, coreColor = pal[6] })
				Kit.wipe(arc, 0.22)
			end)
		end
	end)
end

-------------------------------------------------------------------------------- Sturzflug aus dem Himmel
-- kind: "ptero" (Kamm, Flughaut), "eagle" (Federn), "manta" (Rochen), "dragon" (Feder-Schwingen gross)
function S.dive(ctx, o)
	local el = F.el(o.el or "feather")
	local R = F.size(ctx) * 0.95 * (o.scale or 1)
	local n = min(o.n or 1, if ctx.q < 1 then 2 else 4)
	local T, start = plan(ctx, 0.95, 0.3)
	at(ctx, start, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		local base = F.base(ctx)
		for i = 1, n do
			local body = F.group(ctx, base, R)
			local kind = o.kind or "ptero"
			body:add("Block", V3(0.42, 0.42, 1.3), CF(), pal[2], el.mat, el.tr)
			body:tri(CF(0, 0, -0.6) * ANG(-PI * 0.5, 0, 0), 0.34, 1.2, 0.22, pal[6], M.SmoothPlastic, 0)
			if kind == "ptero" then
				body:tri(CF(0, 0.15, -0.5) * ANG(1.1, 0, 0), 0.5, 1.2, 0.12, pal[4], M.SmoothPlastic, 0)
			elseif kind == "manta" then
				body:horn(CF(0, 0, 0.6) * ANG(PI * 0.5, 0, 0), 2, 0.16, 0.2, 4, pal[2], pal[4], el.mat, el.tr)
			else
				for j = -1, 1 do
					body:add("Block", V3(0.24, 0.06, 0.95), CF(j * 0.22, 0, 1) * ANG(0, -j * 0.28, 0), pal[3 + abs(j)], el.mat, el.tr)
				end
			end
			for _, sx in { -1, 1 } do
				body:add("Ball", V3(0.13, 0.13, 0.13), CF(sx * 0.2, 0.12, -0.6), pal[6], M.Neon, 0)
			end
			local wings = {}
			for _, sx in { -1, 1 } do
				local w = F.group(ctx, base, R)
				local feathers = if ctx.q < 1 then 3 else 5
				w:add("Block", V3(1.5, 0.14, 0.2), CF(sx * 0.75, 0, -0.25) * ANG(0, sx * 0.12, 0), pal[2], el.mat, el.tr)
				w:add("Block", V3(1.5, 0.11, 0.16), CF(sx * 2.15, 0, -0.1) * ANG(0, -sx * 0.3, 0), pal[2], el.mat, el.tr)
				for f = 1, feathers do
					local kf = f / feathers
					if kind == "ptero" or kind == "manta" then
						w:tri(CF(sx * (kf * 2.5 - 0.25), 0, -0.15 + kf * 0.15) * ANG(PI * 0.5, 0, 0) * ANG(0, PI * 0.5, 0), 3 / feathers, 1.3 - kf * 0.5, 0.05, pal[3 + f % 2], el.mat, el.tr + 0.05)
					else
						w:add("Block", V3(0.34, 0.06, 1.5 - kf * 0.2), CF(sx * kf * 2.6, 0, 0.5 + kf * 0.15) * ANG(0, -sx * kf * 0.75, 0), pal[2 + f % 4], el.mat, el.tr)
					end
				end
				wings[sx] = w
			end
			body:alpha(1) wings[-1]:alpha(1) wings[1]:alpha(1)
			local stag = (n - i) * 0.12
			local hitAt = max(live - stag, live * 0.5)
			local fall = min(0.34, hitAt * 0.5)
			local side = if n == 1 then 0 else ((i - 1) / (n - 1) - 0.5) * 2
			local A = base * CF(side * R * 2.2, ctx.tgtHeight * 0.6 + R * 3.1, R * (3.4 - abs(side)))
			local B = base * CF(0, ctx.tgtHeight * 0.45, 0)
			local E = base * CF(-side * R * 2, ctx.tgtHeight * 0.5 + R * 2.6, -R * 4.5)
			F.run(ctx, hitAt + 0.3, function(_, t)
				local grow = seg(t, 0, min(0.2, hitAt * 0.4))
				local k = inn(seg(t, hitAt - fall, hitAt))
				local past = out(seg(t, hitAt, hitAt + 0.3))
				local pos, nxt
				local hover = V3(0, sin(t * 7 + i) * R * 0.12, 0)
				if past > 0 then
					pos = B.Position:Lerp(E.Position, past)
					nxt = E.Position + (E.Position - B.Position)
				else
					pos = A.Position:Lerp(B.Position, k) + hover * (1 - k) + V3(0, (1 - k) * k * R * 0.8, 0)
					nxt = B.Position + (B.Position - A.Position) * 0.05
				end
				local cf = CFrame.lookAt(pos, if (nxt - pos).Magnitude > 0.1 then nxt else pos + ctx.dir) * ANG(0, 0, (k * 2 + past) * (o.roll or 0))
				local flap = if k <= 0 then sin(t * 13 + i) * 0.55 else -0.35
				local fold = if k > 0 and past <= 0 then 0.9 * min(k * 3, 1) else 0
				local sc = R * (0.4 + 0.6 * grow)
				local a = (1 - grow) + past
				body:alpha(min(a, 1)) wings[-1]:alpha(min(a, 1)) wings[1]:alpha(min(a, 1))
				body:set(cf, sc)
				for _, sx in { -1, 1 } do
					wings[sx]:set(cf * CF(sx * 0.15 * sc, 0.05 * sc, 0) * ANG(0, -sx * fold, 0) * ANG(0, 0, sx * flap), sc)
				end
				if k > 0 and not body.tr then
					body.tr = true
					for _, sx in { -1, 1 } do
						if wings[sx].parts[2] then
							F.trail(wings[sx].parts[2], pal[5], R * 0.45, 0.22, pal[3])
						end
					end
				end
			end, function()
				body:free() wings[-1]:free() wings[1]:free()
			end)
		end
	end)
end

-------------------------------------------------------------------------------- Peitsche
--- Lange Gliederpeitsche aus dem Schwanz des Angreifers, knallt am Ziel mit Überschall-Ring. n Schläge.
function S.whip(ctx, o)
	local el = F.el(o.el or "spirit")
	local R = F.size(ctx) * (o.scale or 1)
	local n = o.n or 1
	local T, start = plan(ctx, 0.7, 0.2)
	at(ctx, start, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		local links = if ctx.q >= 2 then 20 elseif ctx.q == 1 then 14 else 9
		local g = F.group(ctx, CF(), 1)
		for i = 1, links do
			local k = i / links
			g:add("Block", V3(1, 1, 1) * 0.1, CF(), pal[2]:Lerp(pal[5], k), if k > 0.8 then M.Neon else el.mat, el.tr)
		end
		if o.kind == "spiked" then
			for _ = 1, 4 do
				g:tri(CF(), 0.4 * R, 1.1 * R, 0.16 * R, pal[6], M.SmoothPlastic, 0)
			end
		end
		local side = ctx.dir:Cross(UP)
		local each = live / (n + 0.6)
		F.run(ctx, live, function(_, t)
			local a = ctx.src()
			local b = ctx.tgt()
			local left = (live - t) % each
			local idx = floor((live - t) / each)
			local sgn = if idx % 2 == 0 then 1 else -1
			local crack = 1 - min(left / min(0.2, each * 0.6), 1) -- 0 ausgeholt .. 1 Knall
			local dist = (b - a).Magnitude
			local prev = a
			local cfs, sizes = {}, {}
			for i = 1, links do
				local k = i / links
				-- Welle wandert zur Spitze
				local ph = crack * 1.25 - k * 0.5
				local reachK = k * (0.35 + 0.65 * inn(min(crack * 1.05, 1)))
				local lift = sin(math.clamp(ph, 0, 1) * PI) * R * 1.1 * (1 - k * 0.2) + (1 - crack) * k * R * 2.4
				local sway = sgn * (1 - crack) * k * k * R * 2.6 + sin(t * 18 - k * 8) * R * 0.18 * k * (1 - crack)
				local p = a + (b - a) * reachK + V3(0, lift, 0) + side * sway
				local len = max((p - prev).Magnitude, 0.05)
				cfs[i] = CFrame.lookAt(prev:Lerp(p, 0.5), p + V3(0, 0.001, 0))
				sizes[i] = V3(1, 1, 0) * R * 0.34 * (1 - k * 0.72) + V3(0, 0, len * 1.15)
				prev = p
			end
			for i = 1, links do
				g.parts[i].Size = sizes[i]
			end
			local tipCf = cfs[links] * CF(0, 0, -sizes[links].Z * 0.5)
			local j = 0
			for i = links + 1, #g.parts do
				j += 1
				local ang = floor((j - 1) / 2) * PI * 0.5
				cfs[i] = tipCf * ANG(0, 0, ang) * ANG(if j % 4 < 2 then 0.9 else -0.9, 0, 0) * CF(0, R * 0.55, (if j % 2 == 0 then 0.1 else -0.1) * R) * (if j % 2 == 0 then ANG(0, PI, 0) else CF())
			end
			workspace:BulkMoveTo(g.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			if dist < 0.1 then
				return
			end
		end, function()
			local ring, st = Kit.hoop(ctx, Kit.facing(ctx.tgt(), ctx.dir), R * 0.6, pal[6], 0.16, 0.05, 0.5)
			Kit.growHoop(ring, st, 0.32, R * 4)
			g:burst(ctx.tgt(), { speed = 8, up = 3, grav = el.grav, life = 0.4 })
		end)
	end)
end

-------------------------------------------------------------------------------- Riesenschlange / Ranken
-- S.coil: ein Leib windet sich um das Ziel und drückt bei T zu. kind: "serpent", "vine", "chain", "eel"
function S.coil(ctx, o)
	local el = F.el(o.el or "spirit")
	local R = F.size(ctx) * (o.scale or 1)
	local T, start = plan(ctx, 1.0, 0.14)
	at(ctx, start, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		local kind = o.kind or "serpent"
		local n = if ctx.q >= 2 then 34 elseif ctx.q == 1 then 24 else 15
		local turns = 2.4
		local g = F.group(ctx, F.base(ctx), 1)
		local thick = R * (if kind == "vine" then 0.24 elseif kind == "chain" then 0.3 else 0.46)
		local rad0 = max(ctx.tgtReach * 0.55, R * 0.75)
		local segLen = rad0 * 2 * PI * turns / n * 1.12
		for i = 1, n do
			local k = i / n
			local w = thick * (if kind == "serpent" or kind == "eel" then (0.35 + 0.75 * sin(min(k * 1.25, 1) * PI * 0.5)) else 1)
			local c = if i % 4 < 2 then pal[2] else pal[3]
			if kind == "chain" then
				g:add("Block", if i % 2 == 0 then V3(w * 0.35, w, segLen) else V3(w, w * 0.35, segLen), CF(), pal[3 + i % 2], el.mat, el.tr)
			else
				g:add("Block", V3(w, w, segLen), CF(), c, el.mat, el.tr)
			end
		end
		local extra = {}
		if kind == "vine" then
			for i = 2, n, 3 do
				g:tri(CF(), thick * 1.1, thick * 2.2, thick * 0.35, pal[5], M.SmoothPlastic, 0)
				table.insert(extra, i)
			end
		end
		local head
		if kind == "serpent" or kind == "eel" then
			head = F.group(ctx, F.base(ctx), thick)
			head:add("Block", V3(1.5, 0.6, 2), CF(0, 0.25, -0.7), pal[2], el.mat, el.tr)
			head:add("Block", V3(1.3, 0.4, 1.8), CF(0, -0.3, -0.6) * ANG(-0.35, 0, 0), pal[1], el.mat, el.tr)
			for _, sx in { -1, 1 } do
				head:add("Ball", V3(0.4, 0.4, 0.4), CF(sx * 0.65, 0.5, -0.9), pal[6], M.Neon, 0)
				head:tri(CF(sx * 0.45, 0, -1.5) * ANG(PI, 0, 0), 0.3, 0.9, 0.2, pal[6], M.SmoothPlastic, 0)
			end
		end
		local base = F.base(ctx)
		local H = ctx.tgtHeight * 0.85
		local function draw(t, squeeze)
			local rise = out(seg(t, 0, live * 0.75))
			local cfs = {}
			local r = rad0 * (1.35 - 0.2 * rise - 0.45 * squeeze)
			local function pt(k)
				local a = k * turns * PI * 2 + (1 - rise) * 4 + t * 0.8
				local y = -thick + (H * k + thick * 1.5) * rise - (1 - rise) * R
				return base * V3(cos(a) * r * (1 + 0.06 * sin(t * 30 + k * 20) * squeeze), y, sin(a) * r)
			end
			local prev = pt(0)
			for i = 1, n do
				local p = pt(i / n)
				cfs[i] = CFrame.lookAt(prev:Lerp(p, 0.5), p)
				prev = p
			end
			for e = 1, #extra do
				local cf = cfs[extra[e]] * ANG(0, 0, e * 1.7) * CF(0, thick * 0.4, 0)
				cfs[n + e * 2 - 1] = cf * CF(0, thick * 1.1, -thick * 0.275)
				cfs[n + e * 2] = cf * CF(0, thick * 1.1, thick * 0.275) * ANG(0, PI, 0)
			end
			workspace:BulkMoveTo(g.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			if head then
				local look = base * V3(0, H * 0.6, 0)
				head:set(CFrame.lookAt(prev, prev:Lerp(look, 0.3) + (cfs[n].LookVector * thick * 3)))
			end
		end
		F.run(ctx, live, function(_, t)
			draw(t, 0.4 * io(seg(t, live * 0.5, live - 0.12)) + 0.6 * inn(seg(t, live - 0.12, live)))
		end, function()
			F.run(ctx, 0.14, function(_, t)
				draw(live, 1 + 0.1 * sin(t * 50))
			end, function()
				local c = ctx.tgt()
				local opt = { speed = 12 + R * 0.6, up = 6, grav = el.grav, life = 0.6, ground = ctx.ground().Y }
				g:burst(c, opt)
				if head then head:burst(c, opt) end
			end)
		end)
	end)
end

-------------------------------------------------------------------------------- Riesenschild
--- Nackenschild / Panzerplatte schiebt sich vor und kracht gegen das Ziel. kind: "frill", "shell", "plate"
function S.shield(ctx, o)
	local el = F.el(o.el or "rock")
	local R = F.size(ctx) * (o.scale or 1)
	local T, start, go = plan(ctx, 0.75, 0.2)
	at(ctx, start, function(t0)
		local live, rush = T - t0, go - t0
		local pal = F.pal(ctx)
		local g = F.group(ctx, F.base(ctx), R)
		local kind = o.kind or "frill"
		local n = if ctx.q < 1 then 5 else 9
		for i = 1, n do
			local a = ((i - 0.5) / n - 0.5) * (if kind == "shell" then PI * 2 else PI * 1.3)
			local d = ANG(0, 0, -a)
			g:add("Block", V3(1.35 * (if kind == "shell" then 1.25 else 1) * 4 / n * 1.6, 1.35, 0.2), d * CF(0, 0.75, 0) * ANG(-0.25, 0, 0), if i % 2 == 0 then pal[2] else pal[3], el.mat, el.tr)
			g:tri(d * CF(0, 1.4, 0.15) * ANG(-0.25, PI * 0.5, 0), 0.5, 0.6, 0.18, pal[6], M.SmoothPlastic, 0)
		end
		g:add("Ball", V3(1.1, 1.1, 0.7), CF(0, 0, -0.05), pal[4], el.mat, el.tr)
		g:add("Ball", V3(0.55, 0.55, 0.6), CF(0, 0, -0.3), pal[6], el.edge, 0.05)
		local y = ctx.tgtHeight * 0.45
		local a, b = F.along(ctx, 0.25), ctx.ground() - ctx.dir * R * 0.5
		local look = CFrame.lookAt(V3(), ctx.dir)
		F.run(ctx, live, function(_, t)
			local grow = max(back(seg(t, 0, min(0.3, rush + 0.01))), 0)
			local k = inn(seg(t, rush, live))
			local charge = io(seg(t, 0, rush))
			g:set((look + a:Lerp(b, k) - ctx.dir * R * 0.6 * charge * (1 - k) + V3(0, y, 0)) * ANG(0, 0, (o.spin or 0) * t * t * 6), R * (0.1 + 0.9 * grow))
		end, function()
			local cf0 = g.cf
			F.run(ctx, 0.1, function(k)
				g:set(cf0 * CF(0, 0, -R * 0.35 * out(k)), R * (1 + 0.15 * k))
			end, function()
				g:burst(cf0.Position, { speed = 14 + R, up = 6, grav = el.grav, life = 0.6, ground = ctx.ground().Y, dir = ctx.dir })
			end)
		end)
	end)
end

-------------------------------------------------------------------------------- Rippenkäfig
--- Rippenpaare brechen links und rechts aus dem Boden und schliessen sich bei T. kind: "ribs", "fingers", "thorns"
function S.cage(ctx, o)
	local el = F.el(o.el or "bone")
	local R = F.size(ctx) * (o.scale or 1)
	local T, start = plan(ctx, 0.85, 0.12)
	at(ctx, start, function(t0)
		local live = T - t0
		local pal = F.pal(ctx)
		local pairsN = o.n or 4
		if ctx.q < 1 then
			pairsN = min(pairsN, 3)
		end
		local base = F.base(ctx)
		local gs = {}
		local len = ctx.tgtHeight * 0.9 + R * 0.7
		for i = 1, pairsN do
			for _, sx in { -1, 1 } do
				local g = F.group(ctx, base, 1)
				g:horn(CF(), len * (1 - 0.08 * abs(i - (pairsN + 1) / 2)), R * 0.3, if o.kind == "thorns" then 0.5 else 1.5, 6, pal[3], pal[6], el.mat, el.tr)
				local z = (i - (pairsN + 1) / 2) / pairsN * (ctx.tgtReach * 1.6 + R * 0.5)
				-- Rippe zeigt zur Mitte: -Z der Gruppe dreht nach innen
				table.insert(gs, { g = g, cf = base * CF(sx * R * 1.25, 0, z) * ANG(0, sx * PI * 0.5, 0), d = (i - 1) * 0.05, len = len })
			end
		end
		local gc, gm = F.ground(ctx)
		for _, e in gs do
			ctx.later(min(e.d, live * 0.3), function()
				F.shards(ctx, e.cf.Position + V3(0, 0.3, 0), 3, { size = R * 0.18, speed = 7, up = 12, colors = { gc, gc }, mat = gm, shape = "chunk", grav = 60, life = 0.5, ground = e.cf.Y })
			end)
		end
		F.run(ctx, live, function(_, t)
			local close = inn(seg(t, live - min(0.14, live * 0.4), live))
			for _, e in gs do
				local up = max(back(seg(t, min(e.d, live * 0.3), min(e.d + 0.28, live * 0.8))), 0)
				e.g:set(e.cf * CF(0, -e.len * (1 - up), 0) * ANG(0.28 - 0.5 * close + sin(t * 40) * 0.01, 0, 0))
			end
		end, function()
			F.run(ctx, 0.12, function() end, function()
				for _, e in gs do
					e.g:burst(ctx.tgt(), { speed = 10 + R * 0.7, up = 8, grav = el.grav, life = 0.65, ground = ctx.ground().Y })
				end
			end)
		end)
	end)
end

-------------------------------------------------------------------------------- Geist der eigenen Art (Super)
--[[
	Riesiger Geisterkopf (oder ganzer Körper) aus den echten Teilen des Dinos: erhebt sich hinter dem Angreifer,
	brüllt, stürzt auf das Ziel und zerspringt. Dadurch sieht jede Super-Attacke anders aus.
]]
function S.spirit(ctx, o)
	local model = ctx.actorModel
	if model == nil or ctx.q < 1 and not o.force then
		return
	end
	local head = model:FindFirstChild("Head") or model:FindFirstChild("Neck") or model:FindFirstChild("Body")
	if head == nil then
		return
	end
	local jaw = model:FindFirstChild("Jaw")
	-- alle Teile, die am Kopf oder am Kiefer hängen (Weld.Part0), nach Grösse
	local anchorOf = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Weld") and d.Part0 and d.Part1 then
			anchorOf[d.Part1] = d.Part0
			if anchorOf[d.Part0] == nil then
				anchorOf[d.Part0] = anchorOf[d.Part0]
			end
		end
	end
	local function belongs(p, root)
		local cur = p
		for _ = 1, 5 do
			if cur == root then
				return true
			end
			cur = anchorOf[cur]
			if cur == nil then
				return false
			end
		end
		return false
	end
	local tops, lows = {}, {}
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p.Transparency < 0.9 then
			if jaw and belongs(p, jaw) then
				table.insert(lows, p)
			elseif belongs(p, head) then
				table.insert(tops, p)
			end
		end
	end
	local function vol(p) return p.Size.X * p.Size.Y * p.Size.Z end
	local function bySize(a, b) return vol(a) > vol(b) end
	table.sort(tops, bySize)
	table.sort(lows, bySize)
	local capT, capL = if ctx.q >= 2 then 56 else 26, if ctx.q >= 2 then 24 else 10
	local pal = F.pal(ctx)
	local big = 0.1
	for _, p in tops do
		big = max(big, (p.Position - head.Position).Magnitude + p.Size.Magnitude * 0.3)
	end
	local R = max(ctx.height * 0.85, F.size(ctx) * 1.1)
	local k1 = R / big
	local function ghost(list, cap, root)
		local g = F.group(ctx, CF(), 1)
		for i = 1, min(#list, cap) do
			local p = list[i]
			local c = p.Color
			local lum = c.R * 0.3 + c.G * 0.59 + c.B * 0.11
			local col = if lum > 0.75 then pal[6] elseif lum < 0.2 then pal[1] else pal[2]:Lerp(pal[5], lum * 0.75)
			local class = if p:IsA("WedgePart") then "Wedge" elseif p:IsA("CornerWedgePart") then "Corner" elseif p.Shape == Enum.PartType.Ball then "Ball" elseif p.Shape == Enum.PartType.Cylinder then "Cyl" else "Block"
			local eye = string.find(p.Name, "^eye") or string.find(p.Name, "^glint")
			g:add(class, p.Size, root.CFrame:ToObjectSpace(p.CFrame), if eye then pal[6] else col, if eye or lum > 0.75 then M.Neon else M.SmoothPlastic, if eye then 0 else 0.28)
		end
		return g
	end
	local top = ghost(tops, capT, head)
	local low = if jaw then ghost(lows, capL, jaw) else nil
	local jawOff = if jaw then head.CFrame:ToObjectSpace(jaw.CFrame) else CF()
	local T = ctx.dur
	local strike = min(0.26, T * 0.4)
	local rise = min(0.4, T * 0.4)
	local from = ctx.home() - ctx.dir * ctx.reach * 0.35 + V3(0, ctx.height * 1.05 + R * 0.45, 0)
	F.run(ctx, T, function(_, t)
		local up = out(seg(t, 0, rise))
		local k = inn(seg(t, T - strike, T))
		local to = ctx.tgt()
		local roar = sin(seg(t, rise * 0.5, T - strike) * PI)
		local pos = (from - V3(0, (1 - up) * R, 0)):Lerp(to, k)
		local look = to + V3(0, (1 - k) * R * 0.35 * roar, 0)
		if (look - pos).Magnitude < 1 then
			look = pos + ctx.dir
		end
		local cf = CFrame.lookAt(pos, look) * ANG(roar * 0.18, sin(t * 34) * 0.02 * roar, sin(t * 29) * 0.03 * roar)
		local sc = k1 * (0.55 + 0.45 * up) * (1 - 0.15 * k)
		local a = 0.75 * (1 - up)
		top:alpha(a)
		top:set(cf, sc)
		if low then
			local open = 0.15 + 0.5 * roar + 0.55 * sin(min(k * 1.15, 1) * PI)
			low:alpha(a)
			low:set(cf * (CF(jawOff.Position * sc) * jawOff.Rotation) * ANG(-open, 0, 0), sc)
		end
	end, function()
		local c = ctx.tgt()
		local opt = { speed = 16 + R * 0.7, up = 8, grav = 14, life = 0.7, dir = ctx.dir, push = 10 }
		top:burst(c, opt)
		if low then low:burst(c, opt) end
	end)
end

return S
