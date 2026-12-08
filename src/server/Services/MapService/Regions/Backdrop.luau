--!strict
--[[
	Regions/Backdrop – Kulisse eines Zeitalters als Graubox (Stufe A): Wiese mit Loch für die Arena-Grube,
	Wald-Blöcke (Platzhalter für Baumgruppen) und Berge aus gekreuzten Keilen mit Schneekappe.
	Farben aus dem Theme des Zeitalters (rc.theme). Masse: Config/Map.luau backdrop, Lage: Map.getLayout().
	Niemand kann die Kulisse betreten (Spieler bleiben auf Platz und Park-Nische), darum ohne Kollision.
	Python-Port: tools/mapview/scene.py (build_backdrop).
]]

local Blocks = require(script.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Contracts)

local Backdrop = {}

local V3 = Vector3.new

local function folderIn(parent: Instance, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

--- Wiese: vier Platten um die Arena-Grube, dazu Füllstücke an den abgeschrägten Arena-Ecken.
local function ground(rc: Contracts.RegionCtx, parent: Instance)
	local cfg = rc.config
	local bd = cfg.backdrop
	local a = cfg.arena
	local L = rc.layout
	local ctx = Blocks.sub(rc.blocks, parent)
	local top = bd.groundY
	local bottom = top - bd.groundThickness
	local ge = bd.groundExtent
	local inner = L.arena.inner
	local wt = a.wallThickness
	local hole = { xMin = inner.xMin - wt, xMax = inner.xMax + wt, zMin = L.glass.z, zMax = inner.zMax + wt }
	local color = rc.theme.ground
	local opts = { shadow = false }
	Blocks.rect(ctx, "GroundN", ge[1], ge[2], ge[3], hole.zMin, bottom, top, color, opts)
	Blocks.rect(ctx, "GroundS", ge[1], ge[2], hole.zMax, ge[4], bottom, top, color, opts)
	Blocks.rect(ctx, "GroundW", ge[1], hole.xMin, hole.zMin, hole.zMax, bottom, top, color, opts)
	Blocks.rect(ctx, "GroundE", hole.xMax, ge[2], hole.zMin, hole.zMax, bottom, top, color, opts)
	-- Ecken: Dreieck zwischen abgeschrägter Mauer und Grubenrand. Ein gedrehtes Stück aussen an der Mauer deckt es.
	for _, e in L.arena.edges do
		if e.name ~= "East" and e.name ~= "West" and e.name ~= "South" then
			local legX = math.abs(e.b.x - e.a.x)
			local legZ = math.abs(e.b.z - e.a.z)
			local width = legX * legZ / e.length + wt * 1.5 + 4
			Blocks.along(ctx, "GroundFill", e.a.x, e.a.z, e.b.x, e.b.z, wt + width / 2, width, bottom, top, color, opts, 2 * wt)
		end
	end
end

local function forest(rc: Contracts.RegionCtx, parent: Instance)
	local ctx = Blocks.sub(rc.blocks, parent)
	local y = rc.config.backdrop.groundY
	for _, f in rc.layout.forest do
		Blocks.box(ctx, "Forest", V3(f.x, y + f.height / 2, f.z), V3(f.size, f.height, f.size), rc.theme.forest, { collide = false })
	end
end

local function mountains(rc: Contracts.RegionCtx, parent: Instance)
	local mc = rc.config.backdrop.mountains
	local ctx = Blocks.sub(rc.blocks, parent)
	local y = rc.config.backdrop.groundY
	local rock, snow = rc.theme.rock, rc.theme.snow
	local opts = { collide = false }
	local snowOpts = { collide = false, shadow = false }
	local s = mc.snowShare
	local k = mc.crossShare
	for _, m in rc.layout.mountains do
		local base = V3(m.x, y, m.z)
		local w, h = m.width, m.height
		-- Grat quer zum Ring (Tangente) und ein kürzerer Grat Richtung Mitte: von fast allen Seiten eine Spitze.
		Blocks.gable(ctx, "Mountain", base, w, h, w, m.yaw, rock, opts)
		Blocks.gable(ctx, "Mountain", base, w * k, h * 0.92, w * k, m.yaw + 90, rock, opts)
		-- Schneekappe: gleiche Neigung, Spitze 0,6 über dem Fels (sonst flimmern die Flächen).
		Blocks.gable(ctx, "Snow", V3(m.x, y + h * (1 - s) + 0.6, m.z), w * s, h * s, w * 0.98, m.yaw, snow, snowOpts)
		local h2 = h * 0.92
		Blocks.gable(ctx, "Snow", V3(m.x, y + h2 * (1 - s) + 0.6, m.z), w * k * s, h2 * s, w * k * 0.98, m.yaw + 90, snow, snowOpts)
	end
end

function Backdrop.build(rc: Contracts.RegionCtx)
	ground(rc, folderIn(rc.folder, "Ground"))
	forest(rc, folderIn(rc.folder, "Forest"))
	mountains(rc, folderIn(rc.folder, "Mountains"))
end

return Backdrop
