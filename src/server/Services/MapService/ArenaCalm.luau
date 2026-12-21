--!strict
--[[
	MapService/ArenaCalm – ruhige Arena-Mitte (19.12.2026, Wunsch des Nutzers: "beim Kämpfen soll der Boden in der
	Mitte nicht so leuchten, nicht so krass herausstehen und nicht so kantig sein").

	Läuft nach Regions/Arena und Upscale über die fertige Arena eines Zeitalters (MapService.buildAge), vor ZFix:
	  - Leuchtende Boden-Linien (Neon) der Mitte werden normale, gedämpfte Farbflächen.
	  - Mittelkreis: 96 statt 32 Stücke (rund), flach, matte Farbe; Mittelpunkt flach.
	  - Flache Boden-Teile der Mitte liegen im Ordner "Mitte" mit ZFixSkip: ZFix hob sie sonst stufenweise an.
	  - Start-Linien und Risse nahe der Mitte liegen tiefer.
	Nur Aussehen: Kampf-Boden "Sand", Marker und Kollision bleiben unverändert.
]]

local ArenaCalm = {}

local V3 = Vector3.new
--- Teile bis zu dieser Höhe über dem Sand zählen als Boden.
local FLOOR_TOP = 1.6
--- Ein Neon-Teil innerhalb dieses Radius beruhigt alle gleichnamigen Boden-Teile der Arena.
local MID_RADIUS = 80
local RING_SEGMENTS = 96
local RING_INNER, RING_OUTER = 38.3, 41.2

--- Nicht leuchtende Boden-Teile, die ZFix nicht anheben soll.
local FLAT = {
	CanalWater = true,
	CanalRim = true,
	CanalBed = true,
	CanalCap = true,
	Ammonite = true,
	Ammonit = true,
	MosaicTile = true,
	MosaicGem = true,
}
--- Werden dabei matt (SmoothPlastic), damit überlappende Stücke gleicher Farbe nicht flackern.
local MATTE = { CanalRim = true, CanalCap = true, Ammonit = true, MosaicGem = true }

--- Leuchtende Boden-Linien weiter draussen, die zur Mitte führen.
local ALSO_GLOW = { "GutterGlint", "GutterWater" }

--- Höhe des Rings je Zeitalter (Jura: über den Steinplatten).
local RING_TOP: { [string]: number } = { Jura = 0.56 }

local function calm(color: Color3): Color3
	local h, s, v = color:ToHSV()
	return Color3.fromHSV(h, s * 0.8, math.min(v * 0.85, 0.72))
end

local function topOf(p: BasePart): number
	local cf, s = p.CFrame, p.Size
	return p.Position.Y + (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z) / 2
end

local function deco(parent: Instance, name: string, color: Color3, size: Vector3, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = color
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

--- Runder, flacher Ring aus vielen kurzen Stücken.
local function ring(parent: Instance, name: string, center: Vector3, y: number, inner: number, outer: number, top: number, color: Color3)
	local step = math.pi * 2 / RING_SEGMENTS
	local length = 2 * outer * math.tan(step / 2) + 0.02
	for i = 0, RING_SEGMENTS - 1 do
		deco(
			parent,
			name,
			color,
			V3(outer - inner, top, length),
			CFrame.new(center.X, y + top / 2, center.Z) * CFrame.Angles(0, i * step, 0) * CFrame.new((inner + outer) / 2, 0, 0)
		)
	end
end

--- arena = Ordner der Region, ageId, center = Marker ArenaCenter, floorY = Oberkante des Kampf-Bodens.
--- Rückgabe: Änderung der Teile-Zahl.
function ArenaCalm.apply(arena: Instance, ageId: string, center: Vector3, floorY: number): number
	local floor: { { part: BasePart, r: number } } = {}
	local glowNames: { [string]: boolean } = {}
	for _, extra in ALSO_GLOW do
		glowNames[extra] = true
	end
	local sand: BasePart? = nil
	for _, d in arena:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			if d.Name == "Sand" and sand == nil then
				sand = d
			elseif topOf(d) - floorY < FLOOR_TOP and topOf(d) > floorY - 1 then
				local r = math.sqrt((d.Position.X - center.X) ^ 2 + (d.Position.Z - center.Z) ^ 2)
				table.insert(floor, { part = d, r = r })
				if d.Material == Enum.Material.Neon and r < MID_RADIUS then
					glowNames[d.Name] = true
				end
			end
		end
	end
	local sandColor = if sand then sand.Color else Color3.fromRGB(150, 130, 110)
	local delta = 0

	local flat = Instance.new("Folder")
	flat.Name = "Mitte"
	flat:SetAttribute("ZFixSkip", true)

	local ringColor: Color3? = nil
	local pointColor: Color3? = nil
	for _, e in floor do
		local p = e.part
		local name = p.Name
		if name == "MidCircle" then
			ringColor = ringColor or p.Color
			p:Destroy()
			delta -= 1
		elseif name == "MidPoint" then
			pointColor = p.Color
			p:Destroy()
			delta -= 1
		elseif p.Material == Enum.Material.Neon and glowNames[name] then
			p.Material = Enum.Material.SmoothPlastic
			p.Color = calm(p.Color)
			p:SetAttribute("LavaGlow", nil)
			if name == "SpiralGlow" then
				p.CFrame += V3(0, 0.05, 0) -- klar über der Ammonit-Spirale
			end
			p.Parent = flat
		elseif FLAT[name] then
			if MATTE[name] then
				p.Material = Enum.Material.SmoothPlastic
			end
			p.Parent = flat
		elseif name == "Crack" and e.r < MID_RADIUS then
			p.CFrame += V3(0, -0.5, 0)
		elseif name == "StartLine" or name == "StartTick" then
			p.CFrame += V3(0, if ageId == "Jura" then -0.15 else -0.35, 0)
		end
	end

	if ringColor then
		ring(flat, "MidCircle", center, floorY, RING_INNER, RING_OUTER, RING_TOP[ageId] or 0.36, ringColor:Lerp(sandColor, 0.3))
		delta += RING_SEGMENTS
	end
	if pointColor then
		local top = 0.42
		local disc = deco(flat, "MidPoint", calm(pointColor), V3(top, 6, 6), CFrame.new(center.X, floorY + top / 2, center.Z) * CFrame.Angles(0, 0, math.pi / 2))
		disc.Shape = Enum.PartType.Cylinder
		delta += 1
	end
	if ageId == "Trias" then
		-- runder Abschluss um das Mosaik (die grosse Scheibe wirkt sonst vieleckig)
		local edge = nil
		for _, e in floor do
			if e.part.Name == "Mosaic" and e.part.Parent and (edge == nil or e.part.Size.Y > edge.Size.Y) then
				edge = e.part
			end
		end
		if edge then
			ring(flat, "MosaicRim", center, floorY, 55.4, 58.2, 0.16, edge.Color)
			delta += RING_SEGMENTS
		end
	end
	flat.Parent = arena
	return delta
end

return ArenaCalm
