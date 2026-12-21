--!strict
--[[
	BattleUIController/PrivateArena.luau – private Arena für Trainer, Bosse, Raids, Bot-Kämpfe und jeden weiteren
	Spieler-Kampf (13.12.2026, Wunsch des Nutzers). Server: BattleService claimStage (info.private = true).

	Die Hauptarena eines Zeitalters (Workspace.MapNeu.<Zeitalter>.Arena) wird LOKAL kopiert, nur auf diesem Client,
	und um Settings.arena.privateOffset verschoben (weit weg von Map, Park und altem Kampf-Ort). Dort läuft der Kampf
	an derselben Stelle relativ zur Arena-Mitte wie in der Hauptarena, darum passen Kamera, Mauern und Boden gleich.
	Niemand sonst sieht diese Kopie. Die Kopie bleibt für das zuletzt benutzte Zeitalter stehen (nächster Kampf ohne
	Wartezeit), ein anderes Zeitalter ersetzt sie.

	PrivateArena.ensure(age) -> boolean   Kopie bereitstellen; false = keine Hauptarena gefunden
	PrivateArena.offset() -> Vector3
]]

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)

local FOLDER_NAME = "PrivateArena"

local PrivateArena = {}

local current: Folder? = nil
local currentAge: string? = nil

function PrivateArena.offset(): Vector3
	local offset = (Settings.arena :: any).privateOffset
	return if typeof(offset) == "Vector3" then offset else Vector3.new(20000, 0, 0)
end

--- Teile und Modelle unter `node` um `offset` verschieben (Modelle als Ganzes, lose Teile einzeln).
local function shift(node: Instance, offset: Vector3)
	for _, child in node:GetChildren() do
		if child:IsA("Model") then
			child:PivotTo(child:GetPivot() + offset)
		elseif child:IsA("BasePart") then
			child.CFrame += offset
			shift(child, offset)
		else
			shift(child, offset)
		end
	end
end

--[[
	15.12.2026 (Wunsch des Nutzers: "oben links ist ein Loch, leerer Ausschnitt"; danach "genau wie die Arena, Farbe
	und Stil"): Die Kopie steht allein im Nichts (kein Terrain, keine Kulisse). Durch Lücken zwischen Mauern und
	Tribünen sah man den leeren Himmel. Darum um die Kopie eine Aussenmauer im Stil der Arena-Mauern
	(ArenaDetail/Walls): Material, Farben und Masse werden von den echten Teilen der Kopie abgelesen
	(WallPanel im Wechsel zweier Töne, WallPillar an den Fugen, WallJoint-Fugen, WallCap als Krone mit Überstand).
	Darunter ein grosser Boden aus dem Material der grössten flachen Fläche der Arena.
]]
local SHELL = {
	gap = 6, -- Abstand der Mauer zur Arena (Studs)
	extraHeight = 14, -- Aussenmauer so viel höher als die Krone der Arena-Mauern
	floorSize = 2400,
	-- Ersatz, falls die Arena keine passenden Teile hat
	color = Color3.fromRGB(120, 104, 92),
	material = Enum.Material.Slate,
	thickness = 6,
	panel = 32,
	pillarWidth = 3,
	pillarDepth = 1.6,
	jointHeight = 1,
	jointDepth = 0.5,
	jointSpacing = 18,
	capHeight = 2.5,
	capOverhang = 1,
}

type Look = { color: Color3, material: Enum.Material, variant: string }

local function lookOf(part: BasePart?): Look?
	if part == nil then
		return nil
	end
	return { color = part.Color, material = part.Material, variant = part.MaterialVariant }
end

local function shellPart(parent: Instance, name: string, cf: CFrame, size: Vector3, look: Look)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = true -- Kamera-Prüfung (Arena:_hideOccluders) darf sie ausblenden
	p.CastShadow = false
	p.Material = look.material
	p.MaterialVariant = look.variant
	p.Color = look.color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
end

--- Stil der Arena-Mauern aus der Kopie: Töne der Platten, Pfeiler, Fugen, Krone und typische Masse.
local function wallStyle(copy: Instance)
	local panels: { BasePart } = {}
	local pillar, joint, cap, floor = nil, nil, nil, nil
	local floorArea = 0
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.5 then
			if d.Name == "WallPanel" then
				table.insert(panels, d)
			elseif d.Name == "WallPillar" and pillar == nil then
				pillar = d
			elseif d.Name == "WallJoint" and joint == nil then
				joint = d
			elseif d.Name == "WallCap" and cap == nil then
				cap = d
			end
			local s = d.Size
			local area = s.X * s.Z
			if s.Y < 4 and area > floorArea and d.Material ~= Enum.Material.Neon then
				floorArea = area
				floor = d
			end
		end
	end
	local fallback: Look = { color = SHELL.color, material = SHELL.material, variant = "" }
	local toneA = lookOf(panels[1]) or fallback
	local toneB = toneA
	for _, p in panels do
		if p.Color ~= toneA.color then
			toneB = lookOf(p) :: Look
			break
		end
	end
	local style = {
		toneA = toneA,
		toneB = toneB,
		pillar = lookOf(pillar) or toneA,
		joint = lookOf(joint) or toneA,
		cap = lookOf(cap) or toneA,
		floor = lookOf(floor) or toneA,
		thickness = SHELL.thickness,
		panel = SHELL.panel,
		pillarWidth = SHELL.pillarWidth,
		pillarDepth = SHELL.pillarDepth,
		jointHeight = SHELL.jointHeight,
		capHeight = SHELL.capHeight,
	}
	-- Masse: Dicke = kleinste waagrechte Seite einer Platte, Länge = grösste
	local p1 = panels[1]
	if p1 then
		style.thickness = math.clamp(math.min(p1.Size.X, p1.Size.Z), 2, 14)
		style.panel = math.clamp(math.max(p1.Size.X, p1.Size.Z), 12, 80)
	end
	if pillar then
		style.pillarWidth = math.clamp(math.min(pillar.Size.X, pillar.Size.Z), 1, 8)
		style.pillarDepth = math.clamp(math.max(pillar.Size.X, pillar.Size.Z), 0.6, 6)
	end
	if joint then
		style.jointHeight = math.clamp(joint.Size.Y, 0.3, 3)
	end
	if cap then
		style.capHeight = math.clamp(cap.Size.Y, 0.8, 6)
	end
	return style
end

--- Eine Mauer von a nach b (waagrecht, y0..y1), Innenseite Richtung `inward`.
local function buildWall(parent: Instance, style: any, a: Vector3, b: Vector3, inward: Vector3, y0: number, y1: number, index: number)
	local along = b - a
	local length = along.Magnitude
	local dir = along.Unit
	local t = style.thickness
	local n = math.max(1, math.floor(length / style.panel + 0.5))
	local seg = length / n
	local capH = style.capHeight
	local top = y1 - capH
	local function frame(s: number, y: number, depth: number): CFrame
		local pos = a + dir * s + inward * depth
		return CFrame.lookAt(Vector3.new(pos.X, y, pos.Z), Vector3.new(pos.X, y, pos.Z) + inward)
	end
	-- Platten im Wechsel zweier Töne
	for i = 0, n - 1 do
		local look = if (i + index) % 2 == 0 then style.toneA else style.toneB
		shellPart(parent, "ShellPanel", frame((i + 0.5) * seg, (y0 + top) / 2, 0), Vector3.new(seg + 0.1, top - y0, t), look)
	end
	-- Pfeiler an den Fugen (innen)
	for k = 0, n do
		shellPart(
			parent,
			"ShellPillar",
			frame(k * seg, (y0 + top) / 2, t / 2 + style.pillarDepth / 2 - 0.1),
			Vector3.new(style.pillarWidth, top - y0, style.pillarDepth),
			style.pillar
		)
	end
	-- waagrechte Fugen (innen)
	local jy = y0 + SHELL.jointSpacing
	while jy < top - 2 do
		shellPart(parent, "ShellJoint", frame(length / 2, jy, t / 2 + SHELL.jointDepth / 2 - 0.05), Vector3.new(length, style.jointHeight, SHELL.jointDepth), style.joint)
		jy += SHELL.jointSpacing
	end
	-- Krone mit Überstand
	shellPart(parent, "ShellCap", frame(length / 2, top + capH / 2, 0), Vector3.new(length + t, capH, t + 2 * SHELL.capOverhang), style.cap)
end

--[[
	15.12.2026 (Nutzer: "nicht genau bündig, ein kleiner Einsprung"): An der Lobby-Seite hat die Arena statt Mauer
	nur den Sockel "GlassBase" (darüber steht in der Map die Glaswand mit der Lobby dahinter, die nicht mitkopiert
	wird). Hier wird die Mauer darüber geschlossen, genau in der Flucht der Nachbar-Mauern: Kopien der echten Teile
	derselben Kante (WallPanel im Wechsel, WallPillar, WallJoint, WallCap, Zaun) mit angepasster Länge.
]]
--- Bodenhöhe draussen wie in der Map (Map.backdrop.groundY + Höhe des Zeitalters). Ersatz: Fuss der Arena.
local function groundLevel(copy: Instance, fallback: number): number
	local ok, result = pcall(function()
		local Map = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Map") :: ModuleScript) :: any
		local base = 0
		local age = copy:GetAttribute("Age")
		if type(age) == "string" and type(Map.getAgeOrigin) == "function" then
			base = Map.getAgeOrigin(age, false).Y
		end
		return base + (tonumber(Map.backdrop and Map.backdrop.groundY) or 0)
	end)
	if ok and type(result) == "number" then
		return result + PrivateArena.offset().Y
	end
	return fallback
end

--- Rahmen einer Mauer-Platte auf Höhe 0, Blick nach aussen (weg von `center`).
local function outwardFrame(pos: Vector3, look: Vector3, center: Vector3): CFrame
	local flat = Vector3.new(look.X, 0, look.Z).Unit
	if (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(center.X, 0, center.Z)):Dot(flat) < 0 then
		flat = -flat
	end
	local p = Vector3.new(pos.X, 0, pos.Z)
	return CFrame.lookAt(p, p + flat)
end

--[[
	15.12.2026 (Nutzer: "mach die Banner noch hin"): Banner-Gruppe (BannerRod, Banner, BannerTrim, BannerTip) einer
	echten Mauer abschauen und an denselben Stellen relativ zur Platte auf die neuen Platten setzen. Höhe bleibt gleich
	(alle Mauern haben dieselbe Krone).
]]
local function addBanners(copy: Instance, parent: Instance, centers: { Vector3 }, look: Vector3)
	if #centers == 0 then
		return
	end
	local banner: BasePart? = nil
	local marker = copy:FindFirstChild("ArenaCenter", true)
	local center = if marker and marker:IsA("BasePart") then marker.Position else nil
	local panels: { BasePart } = {}
	local group: { BasePart } = {}
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Name == "Banner" and banner == nil then
				banner = d
			elseif d.Name == "WallPanel" then
				table.insert(panels, d)
			end
		end
	end
	if banner == nil or center == nil then
		return
	end
	local b = banner :: BasePart
	-- Platte hinter dem Banner (gleiche Ebene, waagrecht am nächsten)
	local panel: BasePart? = nil
	local best = math.huge
	for _, p in panels do
		if math.abs(p.CFrame.LookVector:Dot(b.CFrame.LookVector)) > 0.99 then
			local dist = (Vector3.new(p.Position.X, 0, p.Position.Z) - Vector3.new(b.Position.X, 0, b.Position.Z)).Magnitude
			if dist < best then
				best = dist
				panel = p
			end
		end
	end
	if panel == nil then
		return
	end
	local src = outwardFrame((panel :: BasePart).Position, (panel :: BasePart).CFrame.LookVector, center)
	-- Gruppe: Banner-Teile nahe am Banner (gleiche Platte)
	for _, d in b.Parent:GetChildren() do
		if d:IsA("BasePart") and string.sub(d.Name, 1, 6) == "Banner" and (d.Position - b.Position).Magnitude < b.Size.X + 6 then
			table.insert(group, d)
		end
	end
	for _, c in centers do
		local target = outwardFrame(c, look, center)
		for _, part in group do
			local copyPart = part:Clone()
			copyPart.CFrame = target * src:ToObjectSpace(part.CFrame)
			copyPart.Parent = parent
		end
	end
end

local function closeGlassGap(copy: Instance, parent: Instance)
	for _, glass in copy:GetDescendants() do
		if not (glass:IsA("BasePart") and glass.Name == "GlassBase") then
			continue
		end
		local look = glass.CFrame.LookVector
		local F = CFrame.lookAt(glass.Position, glass.Position + look)
		local glassTop = glass.Position.Y + glass.Size.Y / 2
		local half = glass.Size.X / 2
		-- Teile derselben Kante (parallel, nahe der Ebene, seitlich nicht zu weit weg)
		local edge: { [string]: { BasePart } } = {}
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") and d ~= glass then
				local rel = F:PointToObjectSpace(d.Position)
				local parallel = math.abs(d.CFrame.LookVector:Dot(look)) > 0.99
				if parallel and math.abs(rel.Z) < 8 and math.abs(rel.X) < half + 60 then
					edge[d.Name] = edge[d.Name] or {}
					table.insert(edge[d.Name], d)
				end
			end
		end
		local panels = edge.WallPanel or {}
		local left, right = -half, half
		local leftPanel, rightPanel = nil, nil
		for _, p in panels do
			local x = F:PointToObjectSpace(p.Position).X
			local len = p.Size.X
			if x < 0 and x + len / 2 > left - 1 and x + len / 2 <= 1 then
				left = math.max(left, x + len / 2)
				leftPanel = p
			elseif x > 0 and x - len / 2 < right + 1 and x - len / 2 >= -1 then
				right = math.min(right, x - len / 2)
				rightPanel = p
			end
		end
		local template = leftPanel or rightPanel
		if template == nil or right - left < 1 then
			continue
		end
		local other = if leftPanel and rightPanel and rightPanel.Color ~= leftPanel.Color then rightPanel else template
		local tRel = F:PointToObjectSpace(template.Position)
		local pTop = template.Position.Y + template.Size.Y / 2
		local length = right - left
		local n = math.max(1, math.floor(length / template.Size.X + 0.5))
		local seg = length / n
		local function place(t: BasePart, name: string, x: number, y: number, z: number, size: Vector3)
			local c = t:Clone()
			c.Name = name
			c.Size = size
			local pos = F:PointToWorldSpace(Vector3.new(x, 0, z))
			c.CFrame = CFrame.lookAt(Vector3.new(pos.X, y, pos.Z), Vector3.new(pos.X, y, pos.Z) + look) * t.CFrame.Rotation:Inverse() * t.CFrame.Rotation
			c.Parent = parent
		end
		-- Platten (vom Sockel bis unter die Krone), Töne im Wechsel
		local fillCenters: { Vector3 } = {}
		for i = 0, n - 1 do
			local t = if i % 2 == 0 then other else template
			place(t, "WallPanel", left + (i + 0.5) * seg, (glassTop + pTop) / 2, tRel.Z, Vector3.new(seg + 0.05, pTop - glassTop, template.Size.Z))
			-- Banner wie an den Mauern auf jeder zweiten Platte (bei ungerader Zahl symmetrisch: 0, 2, ...)
			if i % 2 == 0 then
				table.insert(fillCenters, F:PointToWorldSpace(Vector3.new(left + (i + 0.5) * seg, 0, tRel.Z)))
			end
		end
		addBanners(copy, parent, fillCenters, look)
		-- Pfeiler an den Fugen und an den Enden (volle Höhe wie die Nachbarn)
		local pillarT = nil
		for _, p in edge.WallPillar or {} do
			if pillarT == nil or p.Size.Y > pillarT.Size.Y then
				pillarT = p
			end
		end
		if pillarT then
			local pr = F:PointToObjectSpace(pillarT.Position)
			local existing = {}
			for _, p in edge.WallPillar or {} do
				if p.Size.Y >= pillarT.Size.Y - 0.5 then
					table.insert(existing, F:PointToObjectSpace(p.Position).X)
				end
			end
			for k = 0, n do
				local x = left + k * seg
				local taken = false
				for _, ex in existing do
					if math.abs(ex - x) < 5 then
						taken = true
					end
				end
				if not taken then
					place(pillarT, "WallPillar", x, pillarT.Position.Y, pr.Z, pillarT.Size)
				end
			end
		end
		-- Fugen über dem Sockel, Krone, Zaun: Nachbar-Teile über die ganze Lücke verlängert
		local done: { [string]: boolean } = {}
		for _, name in { "WallJoint", "WallCap", "FenceRail", "FenceMesh" } do
			for _, t in edge[name] or {} do
				local r = F:PointToObjectSpace(t.Position)
				local key = string.format("%s %.1f %.2f", name, t.Position.Y, r.Z)
				if t.Position.Y > glassTop + 0.5 and not done[key] then
					done[key] = true
					place(t, name, (left + right) / 2, t.Position.Y, r.Z, Vector3.new(length + 0.1, t.Size.Y, t.Size.Z))
				end
			end
		end
		local posts = edge.FencePost
		if posts and posts[1] then
			local spacing = 30
			local count = math.max(1, math.floor(length / spacing + 0.5))
			local r = F:PointToObjectSpace(posts[1].Position)
			for k = 1, count - 1 do
				place(posts[1], "FencePost", left + k * length / count, posts[1].Position.Y, r.Z, posts[1].Size)
			end
		end
	end
end

--- Dreieck (waagrecht, Dicke 2, Oberkante y) aus zwei Keilen.
local function triangle(parent: Instance, a: Vector3, b: Vector3, c: Vector3, y: number, look: Look)
	-- längste Seite = a-b
	local function len2(p: Vector3, q: Vector3): number
		return (p - q).Magnitude
	end
	if len2(b, c) > len2(a, b) and len2(b, c) >= len2(a, c) then
		a, c = c, a
	elseif len2(a, c) > len2(a, b) then
		b, c = c, b
	end
	a, b, c = Vector3.new(a.X, y, a.Z), Vector3.new(b.X, y, b.Z), Vector3.new(c.X, y, c.Z)
	local ab = b - a
	local along = ab.Unit
	local t = (c - a):Dot(along)
	local foot = a + along * t
	local height = (c - foot).Magnitude
	if height < 0.05 then
		return
	end
	local toC = (c - foot).Unit
	for _, side in { { from = a, len = t }, { from = b, len = ab.Magnitude - t } } do
		if side.len > 0.05 then
			local mid = (side.from + foot) / 2
			-- WedgePart: Rampe steigt Richtung lokal -Z bis zur Höhe Y; hier liegend: Y = Richtung zu c,
			-- Z = entlang der Grundseite, X = Dicke (nach unten)
			local zAxis = (side.from - foot).Unit
			local yAxis = toC
			local xAxis = yAxis:Cross(-zAxis)
			local w = Instance.new("WedgePart")
			w.Name = "ShellGround"
			w.Anchored = true
			w.CanCollide = false
			w.CanTouch = false
			w.CanQuery = true
			w.CastShadow = false
			w.Material = look.material
			w.MaterialVariant = look.variant
			w.Color = look.color
			w.Size = Vector3.new(2, height, side.len)
			local center = mid + toC * (height / 2) - Vector3.new(0, 1, 0)
			w.CFrame = CFrame.fromMatrix(center, xAxis, yAxis, -zAxis)
			w.Parent = parent
		end
	end
end

--[[
	Boden draussen auf Bodenhöhe (wie Gelände in der Map), mit Aussparung für die versenkte Arena: vier Streifen um das
	Rechteck der Mauern und in den Ecken Dreiecke bis an die schrägen Mauern.
]]
local function buildGround(copy: Instance, parent: Instance, style: any, groundY: number)
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	local diagonals: { BasePart } = {}
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") and (d.Name == "WallPanel" or d.Name == "WallCap") then
			local cf, s = d.CFrame, d.Size
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local p = cf * Vector3.new(sx * s.X / 2, 0, sz * s.Z / 2)
					minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
					minZ, maxZ = math.min(minZ, p.Z), math.max(maxZ, p.Z)
				end
			end
			local lk = cf.LookVector
			if d.Name == "WallCap" and math.abs(lk.X) > 0.2 and math.abs(lk.Z) > 0.2 then
				table.insert(diagonals, d)
			end
		end
	end
	if minX == math.huge then
		return
	end
	local big = SHELL.floorSize / 2
	local cx, cz = (minX + maxX) / 2, (minZ + maxZ) / 2
	local function slab(x0: number, x1: number, z0: number, z1: number)
		if x1 - x0 > 0.05 and z1 - z0 > 0.05 then
			shellPart(parent, "ShellGround", CFrame.new((x0 + x1) / 2, groundY - 1, (z0 + z1) / 2), Vector3.new(x1 - x0, 2, z1 - z0), style.floor)
		end
	end
	slab(cx - big, cx + big, cz - big, minZ)
	slab(cx - big, cx + big, maxZ, cz + big)
	slab(cx - big, minX, minZ, maxZ)
	slab(maxX, cx + big, minZ, maxZ)
	-- Ecken: Dreieck zwischen Aussenkante der schrägen Mauer und der Rechteck-Ecke
	for _, cap in diagonals do
		local cf, s = cap.CFrame, cap.Size
		local out = cf.LookVector
		out = Vector3.new(out.X, 0, out.Z).Unit
		local center = Vector3.new(cf.X, 0, cf.Z)
		-- Aussenseite = von der Arena-Mitte weg
		if (center - Vector3.new(cx, 0, cz)):Dot(out) < 0 then
			out = -out
		end
		local right = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z).Unit
		local p1 = center + out * (s.Z / 2) + right * (s.X / 2)
		local p2 = center + out * (s.Z / 2) - right * (s.X / 2)
		local corner = Vector3.new(if out.X > 0 then maxX else minX, 0, if out.Z > 0 then maxZ else minZ)
		triangle(parent, p1, p2, corner, groundY, style.floor)
	end
end

local function buildShell(copy: Instance, folder: Folder)
	local minV, maxV = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			local cf, size = d.CFrame, d.Size
			local half = Vector3.new(
				math.abs(cf.RightVector.X) * size.X + math.abs(cf.UpVector.X) * size.Y + math.abs(cf.LookVector.X) * size.Z,
				math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z,
				math.abs(cf.RightVector.Z) * size.X + math.abs(cf.UpVector.Z) * size.Y + math.abs(cf.LookVector.Z) * size.Z
			) / 2
			minV = minV:Min(cf.Position - half)
			maxV = maxV:Max(cf.Position + half)
		end
	end
	if minV.X == math.huge then
		return
	end
	local style = wallStyle(copy)
	local shell = Instance.new("Folder")
	shell.Name = "Shell"
	closeGlassGap(copy, shell)
	-- Krone der Arena-Mauern: Aussenmauer nur knapp höher (wie Kulisse, nicht als Riesenwand)
	local capTop = -math.huge
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "WallCap" then
			capTop = math.max(capTop, d.Position.Y + d.Size.Y / 2)
		end
	end
	local g, t = SHELL.gap, style.thickness
	local x0, x1 = minV.X - g - t / 2, maxV.X + g + t / 2
	local z0, z1 = minV.Z - g - t / 2, maxV.Z + g + t / 2
	local groundY = groundLevel(copy, minV.Y)
	local y0 = groundY - 2
	local y1 = if capTop > -math.huge then capTop + SHELL.extraHeight else maxV.Y + SHELL.extraHeight
	local c00, c10 = Vector3.new(x0, 0, z0), Vector3.new(x1, 0, z0)
	local c11, c01 = Vector3.new(x1, 0, z1), Vector3.new(x0, 0, z1)
	buildWall(shell, style, c00, c10, Vector3.new(0, 0, 1), y0, y1, 0)
	buildWall(shell, style, c10, c11, Vector3.new(-1, 0, 0), y0, y1, 1)
	buildWall(shell, style, c11, c01, Vector3.new(0, 0, -1), y0, y1, 0)
	buildWall(shell, style, c01, c00, Vector3.new(1, 0, 0), y0, y1, 1)
	buildGround(copy, shell, style, groundY)
	shell.Parent = folder
end

--- 19.12.2026: Wer in der Drachenwelt steht, kämpft in der Drachenarena dieser Insel (gleiche Masse wie die Hauptarena,
--- nur höher und um SkyWorld.arenaShift versetzt). Rückgabe: Arena-Ordner, Verschiebung auf die Lage der Hauptarena.
local function skySource(ageId: string): (Instance?, Vector3)
	local setId = game:GetService("Players").LocalPlayer:GetAttribute("InDrachenwelt")
	local world = Workspace:FindFirstChild("Drachenwelt")
	local set = if type(setId) == "string" and world then world:FindFirstChild(setId) else nil
	local arena = if set then set:FindFirstChild("Arena") else nil
	local origin = if set then set:GetAttribute("Origin") else nil
	if arena == nil or arena:FindFirstChild("Boden") == nil or typeof(origin) ~= "Vector3" then
		return nil, Vector3.zero
	end
	local ok, delta = pcall(function()
		local config = game:GetService("ReplicatedStorage").Shared.Config
		local Map = require(config.Map) :: any
		local Sky = require(config.MapLook.SkyWorld) :: any
		return Map.getAgeOrigin(ageId, false) - (origin :: Vector3) - Vector3.new(0, 0, Sky.arenaShift)
	end)
	return if ok then arena else nil, if ok then delta else Vector3.zero
end

function PrivateArena.ensure(age: string?): boolean
	local ageId = age or "Trias"
	local skyArena, skyDelta = skySource(ageId)
	local key = if skyArena then ageId .. "|" .. (skyArena.Parent :: Instance).Name else ageId
	if current ~= nil and current.Parent ~= nil and currentAge == key then
		return true
	end
	local map = Workspace:FindFirstChild("MapNeu")
	local ageFolder = if map then map:FindFirstChild(ageId) else nil
	local source = skyArena or (if ageFolder then ageFolder:FindFirstChild("Arena") else nil)
	if source == nil then
		warn(`[BattleUI] Private Arena: keine Hauptarena für {ageId}`)
		return false
	end
	if current ~= nil then
		current:Destroy()
		current = nil
	end
	-- 19.12.2026: auf dem Handy ausgeblendete Deko der Arena vor dem Kopieren zurückholen
	pcall(function()
		(require(script.Parent.Parent:WaitForChild("PhoneModeController", 2) :: ModuleScript) :: any).restoreUnder(source)
	end)
	local copy = source:Clone()
	copy:SetAttribute("Age", ageId)
	-- Tags weg: Controller, die Arena-Teile über CollectionService finden (Licht, TV, Prompts), sollen die Kopie
	-- nicht anfassen. Prompts und Skripte gehören nicht in eine reine Kulisse.
	for _, d in copy:GetDescendants() do
		if d:IsA("ProximityPrompt") or d:IsA("BaseScript") or d:IsA("ClickDetector") then
			d:Destroy()
		else
			for _, tag in CollectionService:GetTags(d) do
				CollectionService:RemoveTag(d, tag)
			end
		end
	end
	shift(copy, PrivateArena.offset() + skyDelta)
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	copy.Parent = folder
	buildShell(copy, folder)
	folder.Parent = Workspace
	current = folder
	currentAge = key
	return true
end

return PrivateArena
