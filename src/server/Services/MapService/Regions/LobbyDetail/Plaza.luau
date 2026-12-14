--!strict
--[[
	LobbyDetail/Plaza – Boden, Wege, Muster-Feld, Mauer und Deko des Lobby-Platzes (Stufe B, 08.12.2026).

	  ground  Pflaster (Material des Zeitalters) mit abgeschrägten Vorder-Ecken, Park-Nische, Plattenband entlang
	          der Mauer, 4 gepflasterte Wege mit Kanten (Tribüne, Glaswand, Park-Durchgang, Fusions-Treppe; seit
	          09.12.2026 auch schräg, der Fusions-Weg kommt gerade aus der gedrehten Treppe),
	          rundes Medaillon unter dem Spawn
	  field   Muster-Feld unter dem Zeitalter-Portal: Grundplatte, Rahmen, Eck-Rauten, Innenscheibe, Kreis-Band,
	          8 Strahlen
	  walls   niedrige Steinmauer mit Abdeckplatte, Pfeiler an Ecken und alle Look.wall.pilasterEvery Studs,
	          unsichtbare Kartengrenze darüber (Kanten wie Stufe A, Glaswand und Tribüne frei)
	  decor   Laternen (Licht nur an jeder n-ten), Pflanzkübel (Busch, Baum), Bänke
	Auflagen auf dem Boden sind reine Deko (keine Kollision), gestaffelte Höhen gegen Flimmern.
	Masse: Config/Map.luau (lobby, spawn, stations), Aussehen: Config/MapLook/Lobby.luau (plaza, field, wall, decor).
	Python-Port: tools/mapview/detail_lobby.py (plaza_ground, portal_field, plaza_walls, plaza_decor).
]]

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Parent.Contracts)
local Kit = require(script.Parent.Kit)

local Look = Kit.Look

local Plaza = {}

local V3 = Vector3.new

--- Pflaster, Platten-Rand, Wege, Spawn-Medaillon.
function Plaza.ground(rc: Contracts.RegionCtx, st: Kit.Style, parent: Instance)
	local cfg = rc.config
	local L = rc.layout.lobby
	local col, mat = st.col, st.mat
	local ctx = Blocks.sub(rc.blocks, parent)
	local thick = cfg.lobby.floorThickness
	local p = L.plaza
	local ch = cfg.lobby.plaza.frontChamfer
	local o = { shadow = false, material = mat.plaza }
	Blocks.rect(ctx, "PlazaFloor", p.xMin, p.xMax, p.zMin, p.zMax - ch, -thick, 0, col.plaza, o)
	Blocks.rect(ctx, "PlazaFront", p.xMin + ch, p.xMax - ch, p.zMax - ch, p.zMax, -thick, 0, col.plaza, o)
	-- Ecken unter den Abschrägungen (Dreieck): gedrehtes Stück nach innen
	local alt = ch / math.sqrt(2)
	for _, side in { -1, 1 } do
		local ax, az = side * p.xMax, p.zMax - ch
		local bx, bz = side * (p.xMax - ch), p.zMax
		if side < 0 then
			ax, az, bx, bz = bx, bz, ax, az
		end
		Blocks.along(ctx, "PlazaCorner", ax, az, bx, bz, -alt / 2, alt, -thick, 0, col.plaza, o)
	end
	local nk = L.nook
	Blocks.rect(ctx, "NookFloor", nk.xMin, nk.xMax, nk.zMin, nk.zMax, -thick, 0, col.plaza, o)
	local fk = L.fuserNook
	if fk then
		Blocks.rect(ctx, "FuserNookFloor", fk.xMin, fk.xMax, fk.zMin, fk.zMax, -thick, 0, col.plaza, o)
	end

	-- Plattenband entlang des Umrisses
	local pl = Look.plaza
	local hts = pl.heights
	local band = pl.border
	local ov = Kit.deco(mat.plazaAlt)
	local outline = L.outline
	local n = #outline
	for i = 1, n do
		local a, b = outline[i], outline[(i % n) + 1]
		local tw = L.tribuneGap
		if tw and math.abs(a.z - p.zMin) < 0.01 and math.abs(b.z - p.zMin) < 0.01 then
			-- 14.12.2026: Hinterkante ohne Plattenband vor der Tribüne (es schaute als blaue Zacken unter dem Vorplatz hervor)
			local x0, x1 = math.min(a.x, b.x), math.max(a.x, b.x)
			if x0 < -tw then
				Blocks.along(ctx, "PlazaBorder", x0, a.z, math.min(-tw, x1), a.z, -band / 2, band, 0, hts.border, col.border, ov)
			end
			if x1 > tw then
				Blocks.along(ctx, "PlazaBorder", math.max(tw, x0), a.z, x1, a.z, -band / 2, band, 0, hts.border, col.border, ov)
			end
		else
			Blocks.along(ctx, "PlazaBorder", a.x, a.z, b.x, b.z, -band / 2, band, 0, hts.border, col.border, ov)
		end
	end

	-- Wege: Tribünen-Treppe -> Feld, Glaswand -> Feld, Park-Durchgang -> Feld, Fusions-Treppe -> Feld.
	-- Jeder Weg beginnt an einem Punkt und läuft in einer Richtung bis ins Muster-Feld (pw weiter hinein; das Feld
	-- liegt höher und deckt das Ende). Der Fusions-Weg kommt gerade aus der Treppe (Blickrichtung der Maschine).
	local stations = rc.layout.stations
	local portal = stations.AgePortal
	local half = cfg.lobby.portalField.size / 2
	local fx, fz = portal.pos[1], portal.pos[2]
	local pw = pl.path / 2
	local pe = pl.pathEdge
	local park = stations.ParkPortal
	local fus = stations.Fusion
	local fdef = Look.fuser
	local fth = math.rad(fus.face)
	-- 11.12.2026: Maschine steht ohne Treppe am Boden, Weg beginnt an ihrer Vorderkante (Look.fuser.apron davor)
	local fusReach = fus.size[2] / 2 + (fdef.apron or 0)
	local paths = {
		{ fx, p.zMin + band, 0, 1 },
		{ fx, p.zMax - band, 0, -1 },
		{ park.pos[1] + 6, park.pos[2], 1, 0 },
		{ fus.pos[1] - math.sin(fth) * fusReach, fus.pos[2] - math.cos(fth) * fusReach, -math.sin(fth), -math.cos(fth) },
	}
	for _, path in paths do
		local sx, sz, dx, dz = path[1], path[2], path[3], path[4]
		-- Eintritt in das Quadrat des Muster-Felds (Strahl-Methode)
		local tIn = 0
		for _, axis in { { sx, dx, fx }, { sz, dz, fz } } do
			local s0, d0, c0 = axis[1], axis[2], axis[3]
			if math.abs(d0) > 1e-6 then
				tIn = math.max(tIn, math.min((c0 - half - s0) / d0, (c0 + half - s0) / d0))
			end
		end
		local ex, ez = sx + dx * (tIn + pw), sz + dz * (tIn + pw)
		Blocks.along(ctx, "Path", sx, sz, ex, ez, 0, pw * 2, 0, hts.path, col.path, ov)
		Blocks.along(ctx, "PathEdge", sx, sz, ex, ez, pw - pe / 2, pe, 0, hts.pathEdge, col.pathEdge, ov)
		Blocks.along(ctx, "PathEdge", sx, sz, ex, ez, -(pw - pe / 2), pe, 0, hts.pathEdge, col.pathEdge, ov)
	end
	-- Medaillon unter dem Spawn
	local sp = cfg.spawn.pos
	Kit.cylY(ctx, "SpawnMedallion", sp[1], 0, hts.medallion, sp[2], pl.medallion, col.border, ov)
end

--- Muster-Feld unter dem Zeitalter-Portal.
function Plaza.field(rc: Contracts.RegionCtx, st: Kit.Style, parent: Instance)
	local cfg = rc.config
	local f = Look.field
	local hts = f.heights
	local col, mat = st.col, st.mat
	local ctx = Blocks.sub(rc.blocks, parent)
	local portal = rc.layout.stations.AgePortal
	local cx, cz = portal.pos[1], portal.pos[2]
	local half = cfg.lobby.portalField.size / 2
	local ov = Kit.deco(mat.plazaAlt)
	local ln = Kit.deco(mat.stone)
	Blocks.rect(ctx, "FieldBase", cx - half, cx + half, cz - half, cz + half, 0, hts.base, col.fieldBase, ov)
	local fr = f.frame
	Blocks.rect(ctx, "FieldFrame", cx - half, cx + half, cz - half, cz - half + fr, 0, hts.frame, col.fieldLine, ln)
	Blocks.rect(ctx, "FieldFrame", cx - half, cx + half, cz + half - fr, cz + half, 0, hts.frame, col.fieldLine, ln)
	Blocks.rect(ctx, "FieldFrame", cx - half, cx - half + fr, cz - half + fr, cz + half - fr, 0, hts.frame, col.fieldLine, ln)
	Blocks.rect(ctx, "FieldFrame", cx + half - fr, cx + half, cz - half + fr, cz + half - fr, 0, hts.frame, col.fieldLine, ln)
	local co = f.corner
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local d = half - fr - co * 0.75
			Blocks.box(ctx, "FieldCorner", V3(cx + sx * d, hts.corner / 2, cz + sz * d), V3(co, hts.corner, co), col.plazaAlt, Kit.deco(mat.plazaAlt, { yaw = 45 }))
		end
	end
	Kit.cylY(ctx, "FieldInner", cx, 0, hts.inner, cz, f.innerRadius * 2, col.fieldInner, ov)
	local r = f.circleRadius
	local w = f.circleWidth
	local nseg = math.floor(f.circleSegments)
	for i = 0, nseg - 1 do
		local t0 = i / nseg * math.pi * 2
		local t1 = (i + 1) / nseg * math.pi * 2
		Blocks.along(ctx, "FieldCircle", cx + math.cos(t0) * r, cz + math.sin(t0) * r, cx + math.cos(t1) * r, cz + math.sin(t1) * r, 0, w, 0, hts.circle, col.fieldLine, ln, w * 0.5)
	end
	local rw = f.rayWidth
	for k = 0, 7 do
		local a = k * math.pi / 4
		local diag = k % 2 == 1
		local r1 = if diag then (half - fr - co * 1.5) * math.sqrt(2) else half - fr
		local r0 = f.innerRadius
		Blocks.along(ctx, "FieldRay", cx + math.cos(a) * r0, cz + math.sin(a) * r0, cx + math.cos(a) * r1, cz + math.sin(a) * r1, 0, rw, 0, hts.ray, col.fieldLine, ln)
	end
end

--- Kanten der Mauer (im Uhrzeigersinn, aussen = (dz, -dx)). Glaswand und Tribüne bleiben frei.
local function wallEdges(rc: Contracts.RegionCtx): { { number } }
	local L = rc.layout.lobby
	local cl = rc.config.lobby
	local p = L.plaza
	local ch = cl.plaza.frontChamfer
	-- Lücke für die Eier-Tribüne: Vorder-Ecken ihrer Grundfläche (Map.getLayout().lobby.tribuneGap)
	local tw = L.tribuneGap
	local op = L.opening
	local nk = L.nook
	local fk = L.fuserNook
	local east: { { number } } = if fk
		then {
			-- Fusions-Nische (11.12.2026): ganz offen zum Platz
			{ p.xMax, p.zMin, p.xMax, fk.zMin },
			{ p.xMax, fk.zMin, fk.xMax, fk.zMin },
			{ fk.xMax, fk.zMin, fk.xMax, fk.zMax },
			{ fk.xMax, fk.zMax, p.xMax, fk.zMax },
			{ p.xMax, fk.zMax, p.xMax, p.zMax - ch },
		}
		else { { p.xMax, p.zMin, p.xMax, p.zMax - ch } }
	local edges = {
		{ p.xMin, p.zMin, -tw, p.zMin },
		{ tw, p.zMin, p.xMax, p.zMin },
	}
	for _, e in east do
		table.insert(edges, e)
	end
	for _, e in {
		{ p.xMax, p.zMax - ch, p.xMax - ch, p.zMax },
		{ p.xMin + ch, p.zMax, p.xMin, p.zMax - ch },
		{ p.xMin, p.zMax - ch, p.xMin, op.zMax },
		{ p.xMin, op.zMin, p.xMin, p.zMin },
		-- Park-Nische (offen nur zum Durchgang)
		{ nk.xMax, nk.zMax, nk.xMin, nk.zMax },
		{ nk.xMin, nk.zMax, nk.xMin, nk.zMin },
		{ nk.xMin, nk.zMin, nk.xMax, nk.zMin },
	} do
		table.insert(edges, e)
	end
	return edges
end

--- Mauer mit Abdeckplatte und Pfeilern, Kartengrenze.
function Plaza.walls(rc: Contracts.RegionCtx, st: Kit.Style, parent: Instance)
	local cl = rc.config.lobby
	local w = cl.wall
	local b = cl.boundary
	local lw = Look.wall
	local col, mat = st.col, st.mat
	local ctx = Blocks.sub(rc.blocks, parent)
	local t = w.thickness
	local body = w.height - lw.capHeight
	local seen: { [string]: boolean } = {}
	local pilasters: { { number } } = {}
	for _, e in wallEdges(rc) do
		-- Kanten ohne Länge (z. B. Fusions-Nische endet genau an der Abschrägung) überspringen
		if math.abs(e[3] - e[1]) + math.abs(e[4] - e[2]) < 0.5 then
			continue
		end
		Blocks.along(ctx, "Wall", e[1], e[2], e[3], e[4], t / 2, t, 0, body, col.stone, Kit.solid(mat.stone), t)
		local capW = t + 2 * lw.capOverhang
		Blocks.along(ctx, "WallCap", e[1], e[2], e[3], e[4], t / 2, capW, body, w.height, col.cap, Kit.solid(mat.concrete), capW)
		-- STUDIO-TEST: unsichtbare Grenze, niemand soll über die Mauer springen (Sprunghöhe ~7 Studs).
		Blocks.along(ctx, "Boundary", e[1], e[2], e[3], e[4], t / 2, t, w.height, b.height, col.stone, { transparency = 1, shadow = false }, t)
		local dx, dz = e[3] - e[1], e[4] - e[2]
		local length = math.sqrt(dx * dx + dz * dz)
		local ux, uz = dx / length, dz / length
		local yaw = math.deg(math.atan2(-uz, ux))
		local n = math.max(1, math.floor(length / lw.pilasterEvery + 0.5))
		for i = 0, n do
			local px = e[1] + dx * i / n + uz * t / 2
			local pz = e[2] + dz * i / n - ux * t / 2
			local key = `{math.floor(px + 0.5)}:{math.floor(pz + 0.5)}`
			if not seen[key] then
				seen[key] = true
				table.insert(pilasters, { px, pz, yaw })
			end
		end
	end
	local ps, ph = lw.pilaster, lw.pilasterHeight
	for _, pil in pilasters do
		local px, pz, yaw = pil[1], pil[2], pil[3]
		Blocks.box(ctx, "Pilaster", V3(px, (ph - lw.pilasterCap) / 2, pz), V3(ps, ph - lw.pilasterCap, ps), col.stoneDark, Kit.solid(mat.stone, { yaw = yaw }))
		Blocks.box(ctx, "PilasterCap", V3(px, ph - lw.pilasterCap / 2, pz), V3(ps + 0.6, lw.pilasterCap, ps + 0.6), col.cap, Kit.solid(mat.concrete, { yaw = yaw, shadow = false }))
	end
end

--- Laternen, Pflanzkübel, Bänke auf dem Platz.
function Plaza.decor(rc: Contracts.RegionCtx, st: Kit.Style, parent: Instance)
	local d = Look.decor
	local ctx = Blocks.sub(rc.blocks, parent)
	local every = math.max(1, math.floor(d.lanternLightEvery))
	for i, pos in d.lanterns do
		Kit.lantern(ctx, pos[1], pos[2], st, (i - 1) % every == 0)
	end
	for _, entry in d.planters do
		Kit.planter(ctx, entry, st)
	end
	for _, def in d.benches do
		local cf = CFrame.new(def[1], 0, def[2]) * CFrame.Angles(0, math.rad(def[3]), 0)
		Kit.bench(ctx, "PlazaBench", cf, def[4], st)
	end
end

return Plaza
