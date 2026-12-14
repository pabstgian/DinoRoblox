--!strict
--[[
	Land – Terrain einer Park-Parzelle (13.12.2026, Wunsch des Nutzers: viel Gras, kleine Seen, Sandbänke, Felsen).

	Läuft nur auf dem Server, einmal je Parzellen-Nummer (bleibt stehen, auch wenn der Besitzer geht; der nächste
	Besitzer derselben Nummer bekommt dasselbe Gelände). Alles kommt aus Config/Park.luau (getLandscape,
	landscapeSpec, front), damit der Client Pflanzen und Laufpunkte an dieselben Stellen setzt.

	Reihenfolge: Gras-Grundplatte über die ganze Rasterzelle (+ Rand), Hügel, Rasenflecken, Erdstreifen unter dem
	Zaun, Sandweg, Vorplatz, Sandbänke, Teiche (Sandufer, Aushub, Wasser), Felsbrocken. Kurze Pausen zwischen den
	Schritten (task.wait), damit der Server nicht hängt.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ParkConfig = require(ReplicatedStorage.Shared.Config.Park)

local Land = {}

local built: { [number]: boolean } = {}

local M = Enum.Material

--- Baut das Gelände der Parzelle `plotIndex` (nur beim ersten Mal). Darf warten (task.wait).
function Land.build(plotIndex: number)
	if built[plotIndex] then
		return
	end
	built[plotIndex] = true
	local terrain = Workspace.Terrain
	local base = ParkConfig.getPlotCFrame(plotIndex)
	local land = ParkConfig.getLandscape()
	local spec = ParkConfig.landscapeSpec
	local half = ParkConfig.size / 2
	local cell = ParkConfig.world.pitch.X

	local function block(cx: number, cz: number, sx: number, sz: number, yaw: number, material: Enum.Material)
		-- 4 Studs tief bis Y 0: ersetzt genau die oberste Voxel-Schicht
		terrain:FillBlock(base * CFrame.new(cx, -2, cz) * CFrame.Angles(0, yaw, 0), Vector3.new(sx, 4, sz), material)
	end
	local function disc(cx: number, cz: number, r: number, material: Enum.Material)
		terrain:FillCylinder(base * CFrame.new(cx, -2, cz), 4, r, material)
	end

	-- Grundplatte (ganze Zelle plus Rand, damit Nachbar-Zellen nahtlos anschliessen und kein Rand ins Leere zeigt)
	local extent = cell + 120
	terrain:FillBlock(base * CFrame.new(0, -8, 0), Vector3.new(extent, 16, extent), M.Grass)
	task.wait()

	-- Hügel (Kugel, deren Kappe aus dem Boden ragt)
	for _, h in land.hills do
		terrain:FillBall((base * CFrame.new(h.x, h.h - h.r, h.z)).Position, h.r, M.Grass)
	end
	task.wait()

	-- Rasenflecken für Abwechslung
	local rng = Random.new(spec.seed + 7)
	for _ = 1, 26 do
		disc(rng:NextNumber(-half, half), rng:NextNumber(-half, half), rng:NextNumber(10, 26), M.LeafyGrass)
	end
	-- Erdstreifen unter dem Zaun
	local strip = 8
	block(0, -half, ParkConfig.size + strip, strip, 0, M.Ground)
	block(-half, 0, strip, ParkConfig.size + strip, 0, M.Ground)
	block(half, 0, strip, ParkConfig.size + strip, 0, M.Ground)
	block(0, half, ParkConfig.size + strip, strip, 0, M.Ground)
	task.wait()

	-- Sandweg (Abschnitte + runde Knicke)
	local width = spec.pathWidth
	for _, line in land.paths do
		for i = 1, #line - 1 do
			local a, b = line[i], line[i + 1]
			local mid = (a + b) / 2
			local d = b - a
			local yaw = math.atan2(-d.X, -d.Y)
			block(mid.X, mid.Y, width, d.Magnitude, yaw, M.Sand)
			disc(b.X, b.Y, width / 2, M.Sand)
		end
	end

	-- Vorplatz vor dem Tor (gepflastert) mit Ankunftskreis
	local f = ParkConfig.front
	block(0, half + f.plazaDepth / 2 - 2, f.plazaHalfWidth * 2, f.plazaDepth, 0, M.Pavement)
	disc(0, half + f.spawnDistance, f.spawnRadius + 4, M.Slate)
	task.wait()

	-- Sandbänke
	for _, s in land.sandbars do
		block(s.x, s.z, s.width, s.len, s.yaw, M.Sand)
		disc(s.x + math.sin(s.yaw) * s.len / 2, s.z + math.cos(s.yaw) * s.len / 2, s.width / 2, M.Sand)
		disc(s.x - math.sin(s.yaw) * s.len / 2, s.z - math.cos(s.yaw) * s.len / 2, s.width / 2, M.Sand)
	end
	task.wait()

	-- Teiche: Sandufer, Aushub, Grund, Wasser
	for _, p in land.ponds do
		disc(p.x, p.z, p.r + 6, M.Sand)
		local c = base * CFrame.new(p.x, 0, p.z)
		terrain:FillCylinder(c * CFrame.new(0, -8, 0), 16, p.r + 3, M.Sand) -- Grund und Ufer Y -16 .. 0
		-- Aushub bis Y -8: Wasser füllt nur leere Voxel (4 Studs), darum ganze Voxel-Schichten freiräumen
		terrain:FillCylinder(c * CFrame.new(0, 3, 0), 22, p.r, M.Air) -- Aushub Y -8 .. 14
		terrain:FillCylinder(c * CFrame.new(0, -4.5, 0), 7, p.r, M.Water) -- Wasser Y -8 .. -1
		task.wait()
	end

	-- Felsbrocken (Terrain)
	for _, b in land.boulders do
		terrain:FillBall((base * CFrame.new(b.x, b.r * 0.25, b.z)).Position, b.r, M.Rock)
		terrain:FillBall((base * CFrame.new(b.x + b.r * 0.7, b.r * 0.05, b.z - b.r * 0.4)).Position, b.r * 0.6, M.Slate)
	end
end

--- true, wenn das Gelände dieser Parzelle schon gebaut ist.
function Land.isBuilt(plotIndex: number): boolean
	return built[plotIndex] == true
end

return Land
