--!strict
--[[
	Regions/Lobby – Main Lobby eines Zeitalters als Graubox (Stufe A, Referenzbild 13_Main-Lobby-Arena).

	Baut in MapNeu/<Zeitalter>/Lobby:
	  Ground     Pflaster des Platzes (mit abgeschrägten Vorder-Ecken), Park-Nische, Muster-Feld unter dem Portal
	  Walls      niedrige Steinmauer rundherum (Durchgang zur Park-Nische), unsichtbare Kartengrenze darüber
	  Tribune    Sitzreihen, Mitteltreppe, Seiten- und Rückwand, Dach (hinten Mitte)
	  Glass      Glaswand an der Platz-Vorderkante (bis zur Arena-Mauerkrone), Rahmen, Eck-Lampen
	  Benches    Sitzbänke vor der Glaswand
	  Stations   Spawn und alle Stationen mit region = "Lobby": Eier-Shop (10 Eier), Bestenlisten (2 Tafeln, 9 Listen),
	             Zeitalter-Portal (mit Sperre), Park-Portal, Kampf-Terminal, Handels-Ecke, VIP-Loge
	Die Fusions-Maschine baut Regions/Fuser, die Arena Regions/Arena.

	Masse: Config/Map.luau (lobby, glass, stations, spawn, eggs, boards, ring, parkRing, vip). Lage: Map.getLayout().
	Python-Port: tools/mapview/scene.py (build_lobby). Bei Änderungen dort nachziehen.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Blocks = require(script.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Contracts)

local Leaderboards = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Leaderboards") :: ModuleScript
) :: any

local Lobby = {}

local V3 = Vector3.new

local function folderIn(parent: Instance, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

--- Stations-Rahmen im Map-Rahmen: Boden der Station, lokal -Z = vorne.
local function frameOf(def: any): CFrame
	return CFrame.new(def.pos[1], def.floorY or 0, def.pos[2]) * CFrame.Angles(0, math.rad(def.face), 0)
end

local function zoneFor(rc: Contracts.RegionCtx, def: any, parent: Instance, attributes: { [string]: any }?): (Model, Blocks.Ctx)
	local info = rc.config.text.zones[def.zone]
	local attrs: { [string]: any } = { StationId = def.id }
	if attributes then
		for key, value in attributes do
			attrs[key] = value
		end
	end
	return Contracts.zone(rc, parent, {
		zone = def.zone,
		kind = def.kind,
		displayName = info.name,
		action = info.action,
		color = rc.config.stationColors[def.zone] or rc.config.blockout.accent,
		frame = frameOf(def),
		attributes = attrs,
	})
end

---------------------------------------------------------------------------
-- Boden, Mauer, Grenze
---------------------------------------------------------------------------

local function ground(rc: Contracts.RegionCtx, parent: Instance)
	local cfg = rc.config
	local L = rc.layout.lobby
	local ctx = Blocks.sub(rc.blocks, parent)
	local thick = cfg.lobby.floorThickness
	local p = L.plaza
	local ch = cfg.lobby.plaza.frontChamfer
	local color = rc.theme.plaza
	local opts = { shadow = false }
	Blocks.rect(ctx, "PlazaFloor", p.xMin, p.xMax, p.zMin, p.zMax - ch, -thick, 0, color, opts)
	Blocks.rect(ctx, "PlazaFront", p.xMin + ch, p.xMax - ch, p.zMax - ch, p.zMax, -thick, 0, color, opts)
	-- Ecken unter den Abschrägungen (Dreieck): gedrehtes Stück nach innen
	local alt = ch / math.sqrt(2)
	for _, side in { -1, 1 } do
		local ax, az = side * p.xMax, p.zMax - ch
		local bx, bz = side * (p.xMax - ch), p.zMax
		if side < 0 then
			ax, az, bx, bz = bx, bz, ax, az
		end
		Blocks.along(ctx, "PlazaCorner", ax, az, bx, bz, -alt / 2, alt, -thick, 0, color, opts)
	end
	local nk = L.nook
	Blocks.rect(ctx, "NookFloor", nk.xMin, nk.xMax, nk.zMin, nk.zMax, -thick, 0, color, opts)
	-- Muster-Feld unter dem Portal (Schachbrett)
	local pf = cfg.lobby.portalField
	local portal = rc.layout.stations.AgePortal
	local n = math.max(1, math.floor(pf.size / pf.tile + 0.5))
	local x0, z0 = portal.pos[1] - pf.size / 2, portal.pos[2] - pf.size / 2
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			local c = if (i + j) % 2 == 0 then rc.theme.plazaAlt else color
			Blocks.rect(ctx, "FieldTile", x0 + i * pf.tile, x0 + (i + 1) * pf.tile, z0 + j * pf.tile, z0 + (j + 1) * pf.tile, 0, 0.15, c, opts)
		end
	end
end

--- Kanten der Mauer (im Uhrzeigersinn, aussen = (dz, -dx)). Glaswand und Tribüne bleiben frei.
local function wallEdges(rc: Contracts.RegionCtx): { { number } }
	local L = rc.layout.lobby
	local cfg = rc.config.lobby
	local p = L.plaza
	local ch = cfg.plaza.frontChamfer
	local tw = cfg.tribune.width / 2
	local op = L.opening
	local nk = L.nook
	return {
		{ p.xMin, p.zMin, -tw, p.zMin },
		{ tw, p.zMin, p.xMax, p.zMin },
		{ p.xMax, p.zMin, p.xMax, p.zMax - ch },
		{ p.xMax, p.zMax - ch, p.xMax - ch, p.zMax },
		{ p.xMin + ch, p.zMax, p.xMin, p.zMax - ch },
		{ p.xMin, p.zMax - ch, p.xMin, op.zMax },
		{ p.xMin, op.zMin, p.xMin, p.zMin },
		-- Park-Nische (offen nur zum Durchgang)
		{ nk.xMax, nk.zMax, nk.xMin, nk.zMax },
		{ nk.xMin, nk.zMax, nk.xMin, nk.zMin },
		{ nk.xMin, nk.zMin, nk.xMax, nk.zMin },
	}
end

local function walls(rc: Contracts.RegionCtx, parent: Instance)
	local cfg = rc.config.lobby
	local ctx = Blocks.sub(rc.blocks, parent)
	local w = cfg.wall
	local b = cfg.boundary
	for _, e in wallEdges(rc) do
		Blocks.along(ctx, "Wall", e[1], e[2], e[3], e[4], w.thickness / 2, w.thickness, 0, w.height, rc.theme.stone, nil, w.thickness)
		-- STUDIO-TEST: unsichtbare Grenze, niemand soll über die Mauer springen (Sprunghöhe ~7 Studs).
		Blocks.along(ctx, "Boundary", e[1], e[2], e[3], e[4], w.thickness / 2, w.thickness, w.height, b.height, rc.theme.stone, {
			transparency = 1,
			shadow = false,
		}, w.thickness)
	end
end

---------------------------------------------------------------------------
-- Tribüne (hinten Mitte)
---------------------------------------------------------------------------

local function tribune(rc: Contracts.RegionCtx, parent: Instance)
	local cfg = rc.config
	local tr = cfg.lobby.tribune
	local T = rc.layout.lobby.tribune
	local ctx = Blocks.sub(rc.blocks, parent)
	local stone = rc.theme.stone
	local shop = cfg.stationColors.Shop
	local front, back = T.zMax, T.zMin
	local hw = tr.width / 2
	local sw = tr.stairWidth / 2
	-- Sitzreihen (links und rechts der Treppe), jede Reihe ein Block von der Rückwand bis zu ihrer Vorderkante
	for k = 1, tr.rows do
		local z1 = front - (k - 1) * tr.rowDepth
		local top = k * tr.rowRise
		local color = if k % 2 == 0 then rc.theme.wood else shop
		Blocks.rect(ctx, "RowW" .. k, -hw, -sw, back, z1, 0, top, color)
		Blocks.rect(ctx, "RowE" .. k, sw, hw, back, z1, 0, top, color)
	end
	-- Mitteltreppe bis zum oberen Laufgang (Höhe der letzten Reihe)
	local depth = tr.rows * tr.rowDepth
	local steps = math.max(1, math.floor(depth / tr.stairStepDepth + 0.5))
	local rise = (tr.rows * tr.rowRise) / steps
	for k = 1, steps do
		Blocks.rect(ctx, "Stair" .. k, -sw, sw, back, front - (k - 1) * tr.stairStepDepth, 0, k * rise, stone, { shadow = false })
	end
	-- Seitenwände, Rückwand, Dach mit vorderen Stützen
	local roofY = tr.roofHeight
	for _, side in { -1, 1 } do
		local x0 = if side < 0 then -hw - tr.sideWall else hw
		Blocks.rect(ctx, "SideWall", x0, x0 + tr.sideWall, back, front, 0, roofY, stone)
		Blocks.rect(ctx, "RoofPost", side * hw - 1, side * hw + 1, front - tr.roofOverhang - 2, front - tr.roofOverhang, 0, roofY, stone)
	end
	Blocks.rect(ctx, "BackWall", -hw - tr.sideWall, hw + tr.sideWall, back - tr.sideWall, back, 0, roofY, stone)
	Blocks.rect(ctx, "Roof", -hw - tr.sideWall - 2, hw + tr.sideWall + 2, back - tr.sideWall, front - tr.roofOverhang, roofY, roofY + tr.roofThickness, shop)
end

---------------------------------------------------------------------------
-- Glaswand, Bänke
---------------------------------------------------------------------------

local function glass(rc: Contracts.RegionCtx, parent: Instance)
	local cfg = rc.config
	local g = cfg.glass
	local G = rc.layout.glass
	local bo = cfg.blockout
	local ctx = Blocks.sub(rc.blocks, parent)
	local z0, z1 = G.z, G.z + G.thickness
	Blocks.rect(ctx, "GlassPane", G.xMin, G.xMax, z0, z1, 0, G.top, bo.glass, {
		transparency = g.transparency,
		shadow = false,
		material = Enum.Material.Glass,
	})
	local count = math.max(1, math.floor((G.xMax - G.xMin) / g.postSpacing + 0.5))
	local step = (G.xMax - G.xMin) / count
	for i = 0, count do
		local x = G.xMin + i * step
		Blocks.rect(ctx, "GlassPost", x - g.post / 2, x + g.post / 2, z0 - 0.3, z1 + 0.3, 0, G.top, bo.frame)
	end
	Blocks.rect(ctx, "GlassRail", G.xMin, G.xMax, z0 - 0.3, z1 + 0.3, G.top - g.rail, G.top, bo.frame)
	-- Lampen an den Ecken (Platz-Seite)
	for _, side in { -1, 1 } do
		local x = side * (G.xMax + 4)
		Blocks.rect(ctx, "LampPost", x - 0.75, x + 0.75, z0 - 3.75, z0 - 2.25, 0, g.lampHeight, bo.frame)
		local head = Blocks.rect(ctx, "LampHead", x - g.lampHead / 2, x + g.lampHead / 2, z0 - 3 - g.lampHead / 2, z0 - 3 + g.lampHead / 2, g.lampHeight, g.lampHeight + 2, bo.lamp, {
			material = Enum.Material.Neon,
			shadow = false,
		})
		if head then
			Blocks.light(head, bo.lamp, 30, 1)
		end
	end
end

local function benches(rc: Contracts.RegionCtx, parent: Instance)
	local b = rc.config.lobby.benches
	local ctx = Blocks.sub(rc.blocks, parent)
	for _, z in b.rows do
		for _, side in { -1, 1 } do
			for j = 1, b.perSide do
				local x0 = b.aisleHalf + (j - 1) * (b.length + b.gap)
				Blocks.box(ctx, "Bench", V3(side * (x0 + b.length / 2), b.height / 2, z), V3(b.length, b.height, b.depth), rc.theme.wood)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Stationen (Platzhalter mit Vertrag)
---------------------------------------------------------------------------

--- Map-Punkt -> Stations-Rahmen.
local function toLocal(def: any, x: number, y: number, z: number): Vector3
	return frameOf(def):PointToObjectSpace(V3(x, y, z))
end

--- Dino-Eier-Shop: 10 Eier auf Sockeln vor der Tribüne (Zone "Shop"). Die Tribüne selbst gehört nicht ins
--- Zonen-Model (sonst leuchtet beim Nähern die ganze Tribüne auf).
local function eggShop(rc: Contracts.RegionCtx, def: any, parent: Instance)
	local cfg = rc.config
	local e = cfg.eggs
	local model = zoneFor(rc, def, parent)
	local mapCtx = Blocks.sub(rc.blocks, model)
	local half = math.ceil(#e.list / 2)
	local ped, egg = e.pedestal, e.egg
	for i, entry in e.list do
		local side = if i <= half then -1 else 1
		local j = if i <= half then half - i + 1 else i - half
		local x = side * (e.firstX + (j - 1) * e.spacing)
		local z = e.z + (j - 1) * e.arc
		Blocks.box(mapCtx, "Pedestal", V3(x, ped[2] / 2, z), V3(ped[1], ped[2], ped[3]), rc.theme.stone)
		local part = Blocks.box(mapCtx, "Egg_" .. entry.pack, V3(x, ped[2] + egg[2] / 2, z), V3(egg[1], egg[2], egg[3]), entry.color)
		part:SetAttribute("PackId", entry.pack)
		part:SetAttribute("EggIndex", i)
		-- Stufe B: eigener Kauf-Punkt je Ei (Prompt an diesem Marker).
		local marker = Blocks.marker(mapCtx, "EggPrompt", CFrame.new(x, 3, z + ped[3] / 2 + 2))
		marker:SetAttribute("PackId", entry.pack)
	end
	local ctx = Blocks.sub(rc.blocks, model, frameOf(def))
	local tr = cfg.lobby.tribune
	Contracts.finishZone(
		rc,
		model,
		ctx,
		toLocal(def, 0, 3, e.z + 6),
		toLocal(def, 0, tr.roofHeight + tr.roofThickness + cfg.labels.above, def.pos[2] - 16)
	)
end

--- Bestenlisten: 2 Tafeln nebeneinander, zusammen alle Listen aus Config/Leaderboards.order.
local function boards(rc: Contracts.RegionCtx, def: any, parent: Instance)
	local cfg = rc.config
	local b = cfg.boards
	local bo = cfg.blockout
	local color = cfg.stationColors.Leaderboards
	local model, ctx = zoneFor(rc, def, parent)
	local order: { string } = Leaderboards.order or {}
	local bw, bh = b.size[1], b.size[2]
	local first = 1
	local screenH = 2 * bh + 3 * b.gapY
	for s, count in b.perScreen do
		local ids = {}
		for i = first, math.min(#order, first + count - 1) do
			table.insert(ids, order[i])
		end
		first += count
		local sx = (s - (#b.perScreen + 1) / 2) * (b.screenWidth + b.screenGap)
		local top = b.bottom + screenH
		Blocks.box(ctx, "Screen", V3(sx, b.bottom + screenH / 2, 0), V3(b.screenWidth, screenH, 1), bo.sign)
		Blocks.box(ctx, "ScreenGlow", V3(sx, b.bottom + screenH / 2, 0.3), V3(b.screenWidth + 1.2, screenH + 1.2, 0.6), color, {
			material = Enum.Material.Neon,
			shadow = false,
		})
		for _, lx in { -1, 1 } do
			Blocks.box(ctx, "Leg", V3(sx + lx * (b.screenWidth / 2 - 3), b.bottom / 2, 0.3), V3(1.5, b.bottom, 1.5), bo.frame)
		end
		local cols = math.ceil(#ids / 2)
		for j, boardId in ids do
			local r = (j - 1) // cols
			local c = (j - 1) % cols
			local inRow = math.min(cols, #ids - r * cols)
			local x = sx + (c - (inRow - 1) / 2) * (bw + b.gapX)
			local y = top - b.gapY - bh / 2 - r * (bh + b.gapY)
			Contracts.board(rc, ctx, boardId, Leaderboards.byId and Leaderboards.byId[boardId], CFrame.new(x, y, -0.7), V3(bw, bh, 0.4))
		end
	end
	Contracts.finishZone(rc, model, ctx, V3(0, 3, -6), V3(0, def.height + cfg.labels.above, 0))
end

--- Zeitalter-Portal: Steinring mit Strudel ("Plane", LobbySwirl), Ziel = nächstes Zeitalter. Gesperrt-Platzhalter:
--- rote Barriere und Schild (Stufe B: Client blendet sie pro Spieler aus, Attribut NextAgeOpen am Spieler).
local function agePortal(rc: Contracts.RegionCtx, def: any, parent: Instance)
	local cfg = rc.config
	local r = cfg.ring
	local bo = cfg.blockout
	local color = cfg.stationColors.AgePortal
	local nextAge = cfg.ages[rc.ageIndex + 1]
	local model, ctx = zoneFor(rc, def, parent, { TargetAge = if nextAge then nextAge.id else "" })
	local base = r.base
	Blocks.box(ctx, "Base", V3(0, base[2] / 2, 0), V3(base[1], base[2], base[3]), rc.theme.stone)
	local centerY = base[2] + r.outerRadius
	local mid = r.outerRadius - r.thickness / 2
	Blocks.ring(ctx, "Ring", centerY, mid, mid, r.thickness, r.depth, r.segments, color)
	Contracts.portalCore(rc, ctx, color, {
		shape = "disk",
		width = r.planeDiameter,
		height = r.planeDiameter,
		centerY = centerY,
		swirlCount = r.swirlCount,
		swirlSize = r.swirlSize,
	})
	-- Runde Barriere (Zylinder-Achse nach vorne) vor und hinter dem Strudel, etwas grösser als die Scheibe.
	local barrier = Blocks.part(
		ctx,
		"LockBarrier",
		CFrame.new(0, centerY, 0) * CFrame.Angles(0, math.pi / 2, 0),
		V3(r.depth - 1, r.planeDiameter + 2, r.planeDiameter + 2),
		bo.locked,
		{
			shape = "Cylinder",
			collide = false,
			transparency = r.barrier.transparency,
			shadow = false,
			material = Enum.Material.Neon,
		}
	)
	barrier:SetAttribute("LockVisual", true)
	local sign = Blocks.sign(
		ctx,
		"LockSign",
		CFrame.new(0, base[2] / 2, -base[3] / 2 - 0.25),
		V3(base[1] - 8, base[2] - 0.6, 0.4),
		bo.sign,
		{ { text = cfg.text.lockedSign, color = bo.locked, font = Blocks.font(bo.titleFont) } },
		bo.signText
	)
	sign:SetAttribute("LockVisual", true)
	-- STUDIO-TEST: Prompt vor dem Ring erreichbar, Strudel-Kugeln kreisen in der Scheibe.
	local subtitle = if nextAge then cfg.fill(cfg.text.agePortalNext, { age = nextAge.name }) else cfg.text.agePortalLast
	local anchor = Contracts.finishZone(rc, model, ctx, V3(0, 3, -(base[3] / 2 + 3)), V3(0, def.height + cfg.labels.above, 0), subtitle)
	local prompt = anchor:FindFirstChild(cfg.prompt.name)
	if prompt then
		prompt:SetAttribute("LobbyAction", "AgeTravel")
	end
end

--- Park-Portal: hochkant stehendes Oval mit Strudel-Fläche, in der Nische ausserhalb der Westmauer.
local function parkPortal(rc: Contracts.RegionCtx, def: any, parent: Instance)
	local cfg = rc.config
	local pr = cfg.parkRing
	local color = cfg.stationColors.Park
	local model, ctx = zoneFor(rc, def, parent)
	Blocks.box(ctx, "Base", V3(0, pr.base / 2, 0), V3(pr.width + 6, pr.base, pr.depth + 2), rc.theme.stone)
	local centerY = pr.base + pr.height / 2
	Blocks.ring(ctx, "Ring", centerY, pr.width / 2 - pr.thickness / 2, pr.height / 2 - pr.thickness / 2, pr.thickness, pr.depth, pr.segments, color)
	Contracts.portalCore(rc, ctx, cfg.palette.water, {
		shape = "rect",
		width = pr.plane[1],
		height = pr.plane[2],
		centerY = centerY,
		swirlCount = pr.swirlCount,
		swirlSize = pr.swirlSize,
	})
	Contracts.finishZone(rc, model, ctx, V3(0, 3, -6), V3(0, def.height + cfg.labels.above, 0))
end

--- Kampf-Terminal an der Glaswand (Zone "Battle"): Pult mit Leuchtstreifen, Blick zum Platz.
local function battleTerminal(rc: Contracts.RegionCtx, def: any, parent: Instance)
	local cfg = rc.config
	local color = cfg.stationColors.Battle
	local model, ctx = zoneFor(rc, def, parent)
	local w, d, h = def.size[1], def.size[2], def.height
	Blocks.box(ctx, "Console", V3(0, h / 2, 0), V3(w, h, d), color)
	Blocks.box(ctx, "Strip", V3(0, h - 1, -d / 2 - 0.2), V3(w - 2, 1, 0.4), cfg.blockout.lamp, { material = Enum.Material.Neon, shadow = false })
	Contracts.finishZone(rc, model, ctx, V3(0, 3, -(d / 2 + 3)), V3(0, h + cfg.labels.above + 4, 0))
end

--- Stand (Handels-Ecke): Sockel, Rückwand, Theke mit Leuchtkante, Dach.
local function stand(rc: Contracts.RegionCtx, def: any, parent: Instance)
	local cfg = rc.config
	local color = cfg.stationColors[def.zone]
	local model, ctx = zoneFor(rc, def, parent)
	local w, d, h = def.size[1], def.size[2], def.height
	Blocks.box(ctx, "Base", V3(0, 0.5, 0), V3(w, 1, d), rc.theme.stone, { shadow = false })
	Blocks.box(ctx, "Back", V3(0, h / 2, d / 2 - 2), V3(w, h, 4), color)
	Blocks.box(ctx, "Counter", V3(0, 2, -d / 2 + 2.5), V3(w - 4, 4, 3), color)
	Blocks.box(ctx, "Accent", V3(0, 3, -d / 2 + 0.85), V3(w - 4, 1.2, 0.3), cfg.blockout.accent, { material = Enum.Material.Neon, shadow = false })
	Blocks.box(ctx, "Roof", V3(0, h + 0.5, 0), V3(w + 2, 1, d + 2), rc.theme.stone)
	Contracts.finishZone(rc, model, ctx, V3(0, 3, -(d / 2 + 3)), V3(0, h + cfg.labels.above, 0))
end

--- VIP-Loge oben auf der Tribüne: geschlossenes Haus, Tür vorne zur Treppe, Marker für das Versetzen.
local function vip(rc: Contracts.RegionCtx, def: any, parent: Instance)
	local cfg = rc.config
	local v = cfg.vip
	local color = cfg.stationColors.VipLounge
	local model, ctx = zoneFor(rc, def, parent)
	local w, d, h = def.size[1], def.size[2], def.height
	Blocks.box(ctx, "Floor", V3(0, 0.3, 0), V3(w, 0.6, d), rc.theme.plaza, { shadow = false })
	Blocks.box(ctx, "WallFront", V3(0, h / 2, -d / 2 + 0.75), V3(w, h, 1.5), color)
	Blocks.box(ctx, "WallBack", V3(0, h / 2, d / 2 - 0.75), V3(w, h, 1.5), color)
	for _, side in { -1, 1 } do
		Blocks.box(ctx, "WallSide", V3(side * (w / 2 - 0.75), h / 2, 0), V3(1.5, h, d - 3), color)
	end
	Blocks.box(ctx, "Ceiling", V3(0, h - 0.5, 0), V3(w, 1, d), color)
	local dw, dh = v.doorSize[1], v.doorSize[2]
	local door = Blocks.box(ctx, "Door", V3(0, dh / 2, -d / 2 - 0.3), V3(dw, dh, 0.6), cfg.blockout.accent, { material = Enum.Material.Neon, shadow = false })
	Blocks.light(door, cfg.blockout.accent, 18, 1)
	-- Marker (Vertrag): Hüfte der Figur ca. 3,5 Studs über dem Boden
	Blocks.marker(ctx, "VipOutside", CFrame.lookAt(V3(0, 3.5, -d / 2 - v.outsideDistance), V3(0, 3.5, -d / 2 - v.outsideDistance - 10)))
	Blocks.marker(ctx, "VipInside", CFrame.lookAt(V3(0, 0.6 + 3.5, 1), V3(0, 0.6 + 3.5, -d)))
	local exitAnchor = Blocks.marker(ctx, "VipExitAnchor", CFrame.new(0, 2.2, -d / 2 + 2.5))
	if rc.live then
		local exitPrompt = Blocks.prompt(exitAnchor, cfg.text.vipExitObject, cfg.text.vipExitAction, cfg.prompt, "VipExitPrompt")
		exitPrompt:SetAttribute("LobbyAction", "VipExit")
	end
	local anchor = Contracts.finishZone(rc, model, ctx, V3(0, 3, -d / 2 - 3), V3(0, h - 2, -d / 2 - 1.5))
	local prompt = anchor:FindFirstChild(cfg.prompt.name)
	if prompt then
		prompt:SetAttribute("LobbyAction", "VipEnter")
	end
end

local builders: { [string]: (rc: Contracts.RegionCtx, def: any, parent: Instance) -> () } = {
	Shop = eggShop,
	Leaderboards = boards,
	AgePortal = agePortal,
	Park = parkPortal,
	Battle = battleTerminal,
	Trade = stand,
	Vip = vip,
}

local function stations(rc: Contracts.RegionCtx, parent: Instance)
	local cfg = rc.config
	-- Spawn: vor der Tribüne, Blick wie `face`
	local sp = cfg.spawn
	local size = V3(sp.size[1], sp.size[2], sp.size[3])
	local spawnCf = CFrame.new(sp.pos[1], size.Y / 2, sp.pos[2]) * CFrame.Angles(0, math.rad(sp.face), 0)
	Contracts.spawn(rc, Blocks.sub(rc.blocks, parent), spawnCf, size, cfg.blockout.spawn)

	for _, def in cfg.stations do
		if def.region == "Lobby" then
			local builder = builders[def.kind]
			if builder then
				local ok, err = pcall(builder, rc, def, parent)
				if not ok then
					warn(`[Map] {rc.age.id}: Station {def.id} fehlgeschlagen: {err}`)
				end
			else
				warn(`[Map] Kein Bauplan für Station {def.id} (Art {def.kind}).`)
			end
		end
	end
end

function Lobby.build(rc: Contracts.RegionCtx)
	ground(rc, folderIn(rc.folder, "Ground"))
	walls(rc, folderIn(rc.folder, "Walls"))
	tribune(rc, folderIn(rc.folder, "Tribune"))
	glass(rc, folderIn(rc.folder, "Glass"))
	benches(rc, folderIn(rc.folder, "Benches"))
	stations(rc, folderIn(rc.folder, "Stations"))
end

return Lobby
