--!strict
--[[
	Regions/Arena – Riesen-Kampfarena eines Zeitalters als Graubox (Stufe A, Referenzbild: rechteckig mit
	abgeschrägten Ecken, Sandboden mit Mittelkreis und Kratern, hohe Betonmauern mit Zaun, Holztribünen an den
	Seiten, Flutlichtmasten an den Ecken). Direkt vor der Glaswand der Lobby, Boden abgesenkt.

	Baut in MapNeu/<Zeitalter>/Arena:
	  Floor    Sandboden (Theme sand), Mittelkreis, Krater, Stützmauer unter der Glaswand
	  Walls    Mauern an allen Kanten ausser der Glaswand (floorY bis Mauerkrone), Zaun obendrauf
	  Stands   Holztribünen aussen an West- und Ostseite, kürzer im Süden (erste Reihe über der Mauerkrone)
	  Masts    Flutlichtmasten an den vier Schrägen
	  Marker   ArenaCenter, FighterA, FighterB (für den späteren Kampf-Umzug, rc.points)

	Kämpfe laufen in Stufe A NICHT hier (Config/Map.luau arena.useForBattles = false). Spieler betreten die Arena
	nicht (Entscheid: Zuschauen nur durch die Glaswand).
	Masse: Config/Map.luau arena. Lage: Map.getLayout().arena. Python-Port: tools/mapview/scene.py (build_arena).
]]

local Blocks = require(script.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Contracts)

local Arena = {}

local V3 = Vector3.new

local function folderIn(parent: Instance, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function floor(rc: Contracts.RegionCtx, parent: Instance)
	local cfg = rc.config
	local a = cfg.arena
	local A = rc.layout.arena
	local G = rc.layout.glass
	local ctx = Blocks.sub(rc.blocks, parent)
	local inner = A.inner
	local y = A.floorY
	local opts = { shadow = false }
	Blocks.rect(ctx, "Sand", inner.xMin, inner.xMax, inner.zMin, inner.zMax, y - a.floorThickness, y, rc.theme.sand, opts)
	-- Stützmauer unter der Glaswand (Lobby-Boden bis Sandboden)
	Blocks.rect(ctx, "GlassBase", G.xMin, G.xMax, G.z, inner.zMin, y - a.floorThickness, 0, rc.theme.concrete)
	-- Mittelkreis (Linie aus Stücken) und Mittelpunkt
	local c = A.center
	local mc = a.midCircle
	local line = cfg.blockout.line
	for i = 0, mc.segments - 1 do
		local t0 = i / mc.segments * math.pi * 2
		local t1 = (i + 1) / mc.segments * math.pi * 2
		Blocks.along(
			ctx,
			"MidCircle",
			c.x + math.cos(t0) * mc.radius,
			c.z + math.sin(t0) * mc.radius,
			c.x + math.cos(t1) * mc.radius,
			c.z + math.sin(t1) * mc.radius,
			0,
			mc.width,
			y,
			y + 0.15,
			line,
			{ collide = false, shadow = false },
			mc.width * 0.5
		)
	end
	Blocks.box(ctx, "MidPoint", V3(c.x, y + 0.075, c.z), V3(4, 0.15, 4), line, { collide = false, shadow = false })
	-- Krater: flache, dunklere Scheiben
	local dark = rc.theme.sand:Lerp(Color3.new(0, 0, 0), 0.22)
	for _, k in a.craters do
		Blocks.part(
			ctx,
			"Crater",
			CFrame.new(c.x + k[1], y + 0.1, c.z + k[2]) * CFrame.Angles(0, 0, math.pi / 2),
			V3(0.2, k[3], k[3]),
			dark,
			{ shape = "Cylinder", collide = false, shadow = false }
		)
	end
end

local function walls(rc: Contracts.RegionCtx, parent: Instance)
	local cfg = rc.config
	local a = cfg.arena
	local A = rc.layout.arena
	local ctx = Blocks.sub(rc.blocks, parent)
	local wt = a.wallThickness
	local bottom = A.floorY - a.floorThickness
	for _, e in A.edges do
		Blocks.along(ctx, "Wall_" .. e.name, e.a.x, e.a.z, e.b.x, e.b.z, wt / 2, wt, bottom, A.wallTop, rc.theme.concrete, nil, wt * 0.9)
		Blocks.along(ctx, "Fence_" .. e.name, e.a.x, e.a.z, e.b.x, e.b.z, 0.3, 0.6, A.wallTop, A.wallTop + a.fenceHeight, cfg.blockout.frame, {
			transparency = 0.3,
			shadow = false,
		})
	end
end

local function stands(rc: Contracts.RegionCtx, parent: Instance)
	local cfg = rc.config
	local a = cfg.arena
	local st = a.stands
	local A = rc.layout.arena
	local ctx = Blocks.sub(rc.blocks, parent)
	local inner = A.inner
	local wt = a.wallThickness
	local ground = cfg.backdrop.groundY
	local z0 = inner.zMin + a.northChamferZ
	local z1 = inner.zMax - a.southChamfer
	local depth = st.rows * st.rowDepth
	for k = 1, st.rows do
		local top = A.wallTop + k * st.rowRise
		local x0 = inner.xMax + wt + (k - 1) * st.rowDepth
		local x1 = inner.xMax + wt + depth
		Blocks.rect(ctx, "StandE" .. k, x0, x1, z0, z1, ground, top, rc.theme.wood)
		Blocks.rect(ctx, "StandW" .. k, -x1, -x0, z0, z1, ground, top, rc.theme.wood)
	end
	local sx = inner.xMax - a.southChamfer
	local sDepth = st.southRows * st.rowDepth
	for k = 1, st.southRows do
		local top = A.wallTop + k * st.rowRise
		Blocks.rect(ctx, "StandS" .. k, -sx, sx, inner.zMax + wt + (k - 1) * st.rowDepth, inner.zMax + wt + sDepth, ground, top, rc.theme.wood)
	end
end

local function masts(rc: Contracts.RegionCtx, parent: Instance)
	local cfg = rc.config
	local m = cfg.arena.masts
	local A = rc.layout.arena
	local ctx = Blocks.sub(rc.blocks, parent)
	local ground = cfg.backdrop.groundY
	local c = A.center
	for _, e in A.edges do
		if e.name == "NorthEast" or e.name == "SouthEast" or e.name == "SouthWest" or e.name == "NorthWest" then
			local out = cfg.arena.wallThickness + m.offset
			local px = (e.a.x + e.b.x) / 2 + e.dz * out
			local pz = (e.a.z + e.b.z) / 2 - e.dx * out
			Blocks.rect(ctx, "Mast", px - m.size / 2, px + m.size / 2, pz - m.size / 2, pz + m.size / 2, ground, m.height, cfg.blockout.frame)
			-- Leuchtkopf zur Arena-Mitte (lokal -Z zeigt zur Mitte)
			local vx, vz = c.x - px, c.z - pz
			local yaw = math.deg(math.atan2(-vx, -vz))
			local head = Blocks.box(ctx, "MastHead", V3(px, m.height - m.head[2] / 2, pz), V3(m.head[1], m.head[2], m.head[3]), cfg.blockout.lamp, {
				yaw = yaw,
				material = Enum.Material.Neon,
				shadow = false,
			})
			Blocks.light(head, cfg.blockout.lamp, 60, 0.6)
		end
	end
end

local function markers(rc: Contracts.RegionCtx, parent: Instance)
	local cfg = rc.config
	local A = rc.layout.arena
	local ctx = Blocks.sub(rc.blocks, parent)
	local c = A.center
	local half = cfg.arena.fighterSpacing / 2
	local center = V3(c.x, c.y + 3, c.z)
	rc.points.ArenaCenter = Blocks.marker(ctx, "ArenaCenter", CFrame.new(center))
	rc.points.FighterA = Blocks.marker(ctx, "FighterA", CFrame.lookAt(center - V3(half, 0, 0), center))
	rc.points.FighterB = Blocks.marker(ctx, "FighterB", CFrame.lookAt(center + V3(half, 0, 0), center))
	rc.folder:SetAttribute("ArenaOrigin", rc.origin * V3(c.x, c.y, c.z))
	rc.folder:SetAttribute("UseForBattles", cfg.arena.useForBattles == true)
end

function Arena.build(rc: Contracts.RegionCtx)
	floor(rc, folderIn(rc.folder, "Floor"))
	walls(rc, folderIn(rc.folder, "Walls"))
	stands(rc, folderIn(rc.folder, "Stands"))
	masts(rc, folderIn(rc.folder, "Masts"))
	markers(rc, folderIn(rc.folder, "Marker"))
end

return Arena
