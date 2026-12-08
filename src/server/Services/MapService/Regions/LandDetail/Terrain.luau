--!strict
--[[
	LandDetail/Terrain – Terrain eines Zeitalters (Workspace.Terrain) aus dem Plan (LandDetail/Plan):
	  Grundschicht   FillBlock je Zeile (4 Studs tief in z, bis baseDepth unter den Boden), ohne Platz, Tribüne,
	                 Park-Nische und Arena (Plan.rows)
	  Hügel          FillBall (Kugel, nur die Kuppe ragt aus dem Boden)
	  Flecken        FillCylinder (patch), Wege FillBlock je Abschnitt plus FillCylinder an den Knicken (path)
	  Teiche         Ufer (shore), Mulde (Air), Wasser oder Eis (pond)
	  Berg-Füsse     FillWedge (Wiese, Geröll), Felsen gedrehte FillBlock
	Materialien je Zeitalter aus Config/MapLook/Land.luau terrain.ages; die Farben setzt der Server einmal je Material
	mit SetMaterialColor (gilt für die ganze Welt, darum hat jedes Zeitalter eigene Materialien).
	Terrain zählt nicht ins Teile-Budget. Python-Nachbau: tools/mapview/detail_land.py (terrain_parts).
	STUDIO-TEST: Füll-Zeit beim Serverstart (alle Kopien) und ob Ränder an Platz/Arena sauber unter den Böden enden.
]]

local Workspace = game:GetService("Workspace")

local Blocks = require(script.Parent.Parent.Parent.Blocks)

local LandTerrain = {}

local function mat(name: string?): Enum.Material
	return Blocks.material(name)
end

--- Farben der Terrain-Materialien eines Zeitalters setzen (einmal je Server und Zeitalter).
function LandTerrain.setColors(terrain: Terrain, spec: any)
	for name, color in spec.colors do
		local m = mat(name)
		if m ~= Enum.Material.SmoothPlastic then
			local ok, err = pcall(function()
				terrain:SetMaterialColor(m, color)
			end)
			if not ok then
				warn(`[Map] Terrain-Farbe {name}: {err}`)
			end
		end
	end
end

--- Terrain bauen. `origin` = Nullpunkt des Zeitalters (Welt). Rückgabe: Zahl der Füll-Aufrufe.
function LandTerrain.build(plan: any, land: any, origin: CFrame): number
	local terrain = Workspace.Terrain
	local te = land.terrain
	local spec = te.ages[plan.ageId] or te.ages.Jura
	local mats = spec.materials
	LandTerrain.setColors(terrain, spec)
	local gy = plan.gy
	local depth = te.baseDepth
	local calls = 0
	local function block(cf: CFrame, size: Vector3, m: Enum.Material)
		terrain:FillBlock(origin * cf, size, m)
		calls += 1
	end
	local function cylinder(x: number, y0: number, y1: number, z: number, r: number, m: Enum.Material)
		terrain:FillCylinder(origin * CFrame.new(x, (y0 + y1) / 2, z), y1 - y0, r, m)
		calls += 1
	end

	-- Grundschicht
	local ground = mat(mats.ground)
	for _, row in plan.rows do
		local x0, x1, z0, z1 = row[1], row[2], row[3], row[4]
		block(CFrame.new((x0 + x1) / 2, gy - depth / 2, (z0 + z1) / 2), Vector3.new(x1 - x0, depth, z1 - z0), ground)
	end
	-- Hügel
	for _, h in plan.hills do
		terrain:FillBall((origin * CFrame.new(h.x, h.cy, h.z)).Position, h.R, ground)
		calls += 1
	end
	-- Flecken
	local patch = mat(mats.patch)
	for i, p in te.patches do
		-- Klecks aus drei Scheiben (gleich wie patch_discs in detail_land.py)
		local x, z, r = p[1], p[2], p[3]
		local a = math.rad((i - 1) * 70)
		local b = math.rad((i - 1) * 70 + 40)
		cylinder(x, gy - 4, gy, z, r, patch)
		cylinder(x + math.cos(a) * 0.55 * r, gy - 4, gy, z + math.sin(a) * 0.55 * r, 0.7 * r, patch)
		cylinder(x - math.cos(b) * 0.5 * r, gy - 4, gy, z - math.sin(b) * 0.5 * r, 0.6 * r, patch)
	end
	-- Wege
	local path = mat(mats.path)
	local w = plan.paths.width
	for _, line in plan.paths.lines do
		for i = 1, #line - 1 do
			local ax, az, bx, bz = line[i][1], line[i][2], line[i + 1][1], line[i + 1][2]
			local dx, dz = bx - ax, bz - az
			local length = math.sqrt(dx * dx + dz * dz)
			local yaw = math.atan2(-dx, -dz)
			block(CFrame.new((ax + bx) / 2, gy - 2, (az + bz) / 2) * CFrame.Angles(0, yaw, 0), Vector3.new(w, 4, length), path)
		end
		for _, p in line do
			cylinder(p[1], gy - 4, gy, p[2], w / 2, path)
		end
	end
	-- Teiche: Ufer, Mulde, Wasser (oder Eis)
	local ponds = plan.ponds
	local shore = mat(mats.shore)
	local pondMat = mat(mats.pond)
	for _, p in ponds.list do
		cylinder(p[1], gy - 4, gy, p[2], p[3] + ponds.shoreWidth, shore)
		cylinder(p[1], gy - ponds.depth, gy + 8, p[2], p[3], Enum.Material.Air)
		local top = if pondMat == Enum.Material.Water then gy - 0.6 else gy - 0.4
		cylinder(p[1], gy - ponds.depth, top, p[2], p[3], pondMat)
	end
	-- Berg-Füsse
	for _, r in plan.ramps do
		local m = if r.role == "ground" then ground else mat(mats.ramp)
		terrain:FillWedge(origin * CFrame.new(r.cx, r.cy, r.cz) * CFrame.Angles(0, r.yaw, 0), Vector3.new(r.sx, r.sy, r.sz), m)
		calls += 1
	end
	-- Felsen
	local rock = mat(mats.rock)
	for _, k in plan.rocks do
		local cf = CFrame.new(k.x, k.y, k.z)
			* CFrame.Angles(0, math.rad(k.yaw), 0)
			* CFrame.Angles(math.rad(k.tx), 0, math.rad(k.tz))
		block(cf, Vector3.new(k.sx, k.sy, k.sz), rock)
	end
	return calls
end

return LandTerrain
