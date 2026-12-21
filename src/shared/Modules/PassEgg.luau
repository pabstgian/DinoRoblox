--!nonstrict
--[[
	PassEgg – Vorschau-Eier für den Saison-Pass (16.12.2026, Wunsch des Nutzers).

	Aufruf über EggModel.buildPassEgg(kind, eggId?) -> Model. Die Modelle zeigen im Pass, was man bekommt; beim Abholen
	öffnet man das echte Ei (DrawService.grantPassEgg).
	  Coin     weisses Ei im Stil der Raritäts-Eier (MeteorEgg "None")
	  Fossil   neutrales Fossil-Ei: Sandstein-Schale, Knochen-Muster, Knochen und Steinchen vorne
	  Premium  Premium-Ei: Königsviolett mit Gold, Goldband mit Edelsteinen, Krone
	  Hybrid   Hybrid-Ei: Labor-Grün mit Violett, DNA-Doppelhelix vorne (nur im Pass)
	  Special  vorhandenes Spezial-Ei (eggId, sonst "Trias_7"), ohne Sockel/Nest
	Form: das schlichte Mesh-Ei der Raritäts-Eier (MeteorEgg.baseEgg). Pivot = Mitte des Eis, vorne = -Z.
	Attribute: PassEggKind, EggId (Special). Zusatzteile heissen "Pass_*": nicht "Egg_*" (zählen nicht zur Schale)
	und nicht Deco/Platform/Rim/Nest/Fx (EggShow würde sie entfernen).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local EggModel = require(script.Parent:WaitForChild("EggModel"))
local MeteorEgg = require(script.Parent:WaitForChild("MeteorEgg"))

local PassEgg = {}

PassEgg.kinds = { "Coin", "Fossil", "Special", "Premium", "Hybrid" }
PassEgg.defaultSpecialEgg = "Trias_7"

local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)
local function hex(s: string): Color3
	return Color3.fromHex(s)
end

--- Farben je Art: shell = Schale, a/b = Muster (Wellen hell/dunkel), material optional.
local LOOKS = {
	-- 16.12.2026: dunkler Stein, damit der helle Pixel-Knochen klar heraussticht (Wunsch des Nutzers: Kontrast)
	Fossil = { shell = hex("9C7A55"), a = hex("B8976B"), b = hex("6E5236"), material = Enum.Material.SmoothPlastic },
	Premium = { shell = hex("6B1FD6"), a = hex("FFD447"), b = hex("E8900F"), material = Enum.Material.SmoothPlastic },
	Hybrid = { shell = hex("2FCB7E"), a = hex("8CF7C0"), b = hex("178A57"), material = Enum.Material.SmoothPlastic },
}

local function luminance(c: Color3): number
	return c.R * 0.299 + c.G * 0.587 + c.B * 0.114
end

local function shade(tint: Color3, ratio: number): Color3
	if ratio <= 1 then
		return tint:Lerp(BLACK, 1 - ratio)
	end
	return tint:Lerp(WHITE, math.min(1, ratio - 1))
end

--- Teil in Modell-Koordinaten (relativ zur Ei-Mitte) anlegen.
local function add(model: Model, origin: CFrame, name: string, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?, material: Enum.Material?)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape then
		part.Shape = shape
	end
	part.Size = size
	part.CFrame = origin * cf
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Parent = model
	return part
end

--- Schlichtes weisses Ei (Coin) bzw. Grundform für die anderen. Fällt auf das Block-Ei zurück, wenn das Mesh fehlt.
local function baseEgg(): Model
	local ok, model = pcall(MeteorEgg.build, "Trias_1", "None")
	if ok and model then
		return model
	end
	warn("[PassEgg] Mesh-Ei fehlt, Block-Ei als Ersatz: " .. tostring(model))
	local block = EggModel.build("Trias_1")
	local cf = block:GetBoundingBox()
	block.WorldPivot = cf
	return block
end

local function recolor(model: Model, look)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local group = part.Name:match("^Egg_(.+)$")
			if group == "core" then
				part.Color = shade(look.shell, 0.9)
			elseif group ~= nil and group:match("%d+$") then
				part.Color = look.b
			elseif group == "egg" or group == nil then
				part.Color = shade(look.shell, math.min(luminance(part.Color), 1))
			else
				part.Color = look.a
			end
			if look.material then
				part.Material = look.material
			end
		end
	end
end

--- Mass der Schale (Ellipsoid-Näherung): Halbachsen a (x), b (y), c (z).
local function radii(model: Model): (number, number, number)
	local _, size = model:GetBoundingBox()
	return size.X / 2, size.Y / 2, size.Z / 2
end

--- Punkt auf der Vorderseite (-Z) der Schale bei (x, y), etwas nach aussen gesetzt.
local function front(a: number, b: number, c: number, x: number, y: number, out: number): Vector3
	local k = 1 - (x / a) ^ 2 - (y / b) ^ 2
	return Vector3.new(x, y, -c * math.sqrt(math.max(k, 0)) - out)
end

--- Ausrichtung eines flachen Teils, das an der Schale bei p anliegt (Normale nach aussen).
local function onShell(a: number, b: number, c: number, p: Vector3): CFrame
	local normal = Vector3.new(p.X / (a * a), p.Y / (b * b), p.Z / (c * c)).Unit
	return CFrame.lookAt(p, p + normal)
end

--- 16.12.2026 (Wunsch des Nutzers): Knochen im Pixelstil der Eier. Ein Pixel = 2 Voxel der Ei-Meshes (17 je Stud).
local PIXEL = 2 / 17
local BONE = {
	outline = hex("2E1C10"),
	imprint = hex("5C4129"), -- Abdruck im Stein rund um den Knochen
	fill = hex("FFF6E2"),
	shade = hex("E3CFA4"),
	light = hex("FFFFFF"),
}

--- Radius der Schale je Höhe (gemessen am Mesh-Ei MeteorEgg.baseEgg per Strahl, 16.12.2026): Eintrag i gilt für
--- y in [(i - 22) / 17, (i - 21) / 17), y relativ zur Ei-Mitte. Querschnitt fast rund (Superellipse n = 2,1).
local PROFILE = {
	0.412, 0.530, 0.588, 0.647, 0.706, 0.765, 0.776, 0.823, 0.853, 0.882, 0.882, 0.890, 0.941, 0.941, 0.941,
	0.941, 0.941, 0.941, 0.941, 0.941, 0.941, 0.941, 0.941, 0.941, 0.941, 0.890, 0.882, 0.882, 0.882, 0.853,
	0.823, 0.765, 0.765, 0.735, 0.706, 0.647, 0.588, 0.529, 0.471, 0.412, 0.353, 0.235, 0,
}
local ROUND = 2.1

--- Abstand der Schalen-Oberfläche von der Mitte in Z bei (x, y), nil ausserhalb.
local function shellDepth(x: number, y: number): number?
	local index = math.clamp(math.floor(y * 17) + 22, 1, #PROFILE)
	local r = PROFILE[index]
	local ax = math.abs(x)
	if ax >= r * 0.92 then
		return nil
	end
	return (r ^ ROUND - ax ^ ROUND) ^ (1 / ROUND)
end

--- Pixel-Würfel auf der Schale bei (x, y); face -1 = vorne (-Z), 1 = hinten. Auf das Pixel-Raster eingerastet, damit
--- die Stufen wie bei den Ei-Meshes aussehen. false, wenn (x, y) ausserhalb der Schale liegt.
local function pixel(model: Model, origin: CFrame, a: number, b: number, c: number, x: number, y: number, face: number, name: string, color: Color3, scale: number?, sink: number?): boolean
	local depth = shellDepth(x, y)
	if depth == nil then
		return false
	end
	if depth < 0.5 then
		return false -- seitlich würde der Würfel abstehen
	end
	-- folgt der Wölbung (ohne Einrasten: keine sichtbaren Stufen-Kanten), Säule reicht bis in die Schale
	local size = PIXEL * (scale or 1)
	local front, back = depth + size * (0.8 - (sink or 0)), depth - size * 0.5
	add(model, origin, name, Vector3.new(size, size, front - back), CFrame.new(x, y, face * (front + back) / 2), color)
	return true
end

--- Pixel-Knochen (schräg) mit dunkler Kontur, Schatten unten und Glanz oben. len/radius in Pixeln.
local function pixelBone(model: Model, origin: CFrame, a: number, b: number, c: number, cx: number, cy: number, face: number, len: number, shaft: number, knob: number)
	local dir = Vector2.new(-1, 1).Unit * face * -1
	local perp = Vector2.new(-dir.Y, dir.X)
	local half = len / 2
	local knobs = {}
	for _, side in { -1, 1 } do
		for _, off in { -1, 1 } do
			table.insert(knobs, dir * half * side + perp * knob * off)
		end
	end
	local function inside(i: number, j: number): boolean
		local p = Vector2.new(i, j)
		local t = math.clamp(p:Dot(dir), -half, half)
		if (p - dir * t).Magnitude <= shaft then
			return true
		end
		for _, k in knobs do
			if (p - k).Magnitude <= knob then
				return true
			end
		end
		return false
	end
	local range = math.ceil(half + knob * 2) + 1
	for i = -range, range do
		for j = -range, range do
			local color: Color3? = nil
			if inside(i, j) then
				if not inside(i, j - 1) or not inside(i + face, j - 1) then
					color = BONE.shade
				elseif not inside(i, j + 1) then
					color = BONE.light
				else
					color = BONE.fill
				end
			elseif inside(i + 1, j) or inside(i - 1, j) or inside(i, j + 1) or inside(i, j - 1) then
				color = BONE.outline
			elseif inside(i + 2, j) or inside(i - 2, j) or inside(i, j + 2) or inside(i, j - 2)
				or inside(i + 1, j + 1) or inside(i - 1, j - 1) or inside(i + 1, j - 1) or inside(i - 1, j + 1) then
				color = BONE.imprint
			end
			if color then
				pixel(model, origin, a, b, c, cx + i * PIXEL, cy + j * PIXEL, face, "Pass_bone", color, nil, if color == BONE.imprint then 0.3 else nil)
			end
		end
	end
end

local function fossil(): Model
	local model = baseEgg()
	recolor(model, LOOKS.Fossil)
	local origin = model:GetPivot()
	local a, b, c = radii(model)
	local cy = -PIXEL / 2 -- auf dem Raster der Ei-Voxel
	-- grosser Pixel-Knochen vorne (poliert 16.12.2026), kleiner hinten
	pixelBone(model, origin, a, b, c, 0, cy, -1, 9, 1.0, 1.3)
	pixelBone(model, origin, a, b, c, 0, b * 0.05, 1, 6, 0.8, 1.05)
	-- Steinchen und Sandkörner rundum (fest verteilt, jedes Fossil-Ei sieht gleich aus)
	local rng = Random.new(16122026)
	local dark, light = hex("8E6B46"), hex("EBDDB8")
	for n = 1, 34 do
		local theta = rng:NextNumber() * math.pi * 2
		local y = b * (rng:NextNumber() * 1.5 - 0.78)
		local r = math.sqrt(math.max(1 - (y / b) ^ 2, 0))
		local x = a * r * math.sin(theta) * 0.97
		local face = if math.cos(theta) < 0 then -1 else 1
		local nearBone = (face == -1 and math.abs(x) < a * 0.75 and math.abs(y - cy) < b * 0.62)
			or (face == 1 and math.abs(x) < a * 0.5 and math.abs(y - b * 0.05) < b * 0.42)
		if not nearBone then
			local x2 = math.floor(x / PIXEL + 0.5) * PIXEL
			local y2 = math.floor(y / PIXEL + 0.5) * PIXEL
			pixel(model, origin, a, b, c, x2, y2, face, "Pass_stone", if n % 3 == 0 then light else dark, if n % 4 == 0 then 1.5 else 1)
		end
	end
	return model
end

local function premium(): Model
	local model = baseEgg()
	recolor(model, LOOKS.Premium)
	local origin = model:GetPivot()
	local a, b, c = radii(model)
	local gold = hex("FFC52E")
	local goldDark = hex("E08A12")
	-- Goldband um die Mitte (y leicht unter der Mitte, dort ist das Ei am breitesten)
	local bandY = -b * 0.12
	local k = math.sqrt(1 - (bandY / b) ^ 2)
	local ra, rc = a * k + 0.02, c * k + 0.02
	local segments = 28
	for i = 0, segments - 1 do
		local t = i / segments * math.pi * 2
		local t2 = (i + 1) / segments * math.pi * 2
		local p1 = Vector3.new(math.cos(t) * ra, bandY, math.sin(t) * rc)
		local p2 = Vector3.new(math.cos(t2) * ra, bandY, math.sin(t2) * rc)
		local mid = (p1 + p2) / 2
		local outward = Vector3.new(mid.X, 0, mid.Z).Unit
		local cf = CFrame.lookAt(mid, mid + outward)
		add(model, origin, "Pass_band", Vector3.new((p2 - p1).Magnitude + 0.02, b * 0.16, 0.07), cf, gold)
	end
	-- Edelsteine vorne auf dem Band
	for i, x in { -0.5, 0, 0.5 } do
		local p = Vector3.new(ra * x, bandY, -rc * math.sqrt(1 - x * x))
		local outward = Vector3.new(p.X, 0, p.Z).Unit
		local size = if i == 2 then a * 0.3 else a * 0.2
		local gem = if i == 2 then hex("FF2D6A") else hex("6FF0FF")
		local at = p + outward * 0.06
		add(model, origin, "Pass_gem", Vector3.new(size, size, 0.08), CFrame.lookAt(at, at + outward) * CFrame.Angles(0, 0, math.rad(45)), gem, nil, Enum.Material.Neon)
	end
	-- Krone oben
	local crownY = b * 0.74
	local kc = math.sqrt(1 - (crownY / b) ^ 2)
	local cra, crc = a * kc + 0.03, c * kc + 0.03
	for i = 0, segments - 1 do
		local t = i / segments * math.pi * 2
		local t2 = (i + 1) / segments * math.pi * 2
		local p1 = Vector3.new(math.cos(t) * cra, crownY, math.sin(t) * crc)
		local p2 = Vector3.new(math.cos(t2) * cra, crownY, math.sin(t2) * crc)
		local mid = (p1 + p2) / 2
		local cf = CFrame.lookAt(mid, mid + Vector3.new(mid.X, 0, mid.Z).Unit)
		add(model, origin, "Pass_crown", Vector3.new((p2 - p1).Magnitude + 0.02, b * 0.12, 0.08), cf, goldDark)
	end
	local spikes = 6
	for i = 0, spikes - 1 do
		local t = (i + 0.5) / spikes * math.pi * 2 + math.pi / 2
		local base = Vector3.new(math.cos(t) * cra, crownY, math.sin(t) * crc)
		local outward = Vector3.new(base.X, 0, base.Z).Unit
		local tip = base + Vector3.new(0, b * 0.26, 0) + outward * 0.02
		local cf = CFrame.lookAt((base + tip) / 2, (base + tip) / 2 + outward) * CFrame.Angles(0, 0, math.rad(45))
		add(model, origin, "Pass_crown", Vector3.new(a * 0.2, a * 0.2, 0.07), cf, gold)
		add(model, origin, "Pass_crownGem", Vector3.one * a * 0.13, CFrame.new(tip + Vector3.new(0, b * 0.02, 0)), if i % 2 == 0 then hex("FF2D6A") else hex("6FF0FF"), Enum.PartType.Ball, Enum.Material.Neon)
	end
	return model
end

--- 16.12.2026 (Wunsch des Nutzers): Hybrid-Ei = Doppelhelix wie in der Fusions-Maschine (MapService.Regions.Fuser:
--- Cyan- und Pink-Strang, leuchtende Nukleotide, Sprossen dazwischen), in Ei-Form gewunden, mit dünner,
--- halbdurchsichtiger Schale. Die Helix liegt im Modell "Helix" (dreht sich im Client, PassEgg.animate).
local DNA = {
	cyan = hex("27E8F6"),
	pink = hex("FF599F"),
	mint = hex("96FFDE"),
	white = hex("FFFFFF"),
	shell = hex("5FF2D2"),
}

local function cylinderBetween(parent: Instance, origin: CFrame, name: string, p1: Vector3, p2: Vector3, diameter: number, color: Color3, material: Enum.Material?)
	local mid = (p1 + p2) / 2
	local length = (p2 - p1).Magnitude
	local part = add(parent :: any, origin, name, Vector3.new(length, diameter, diameter),
		CFrame.lookAt(mid, p2) * CFrame.Angles(0, math.rad(90), 0), color, Enum.PartType.Cylinder, material)
	return part
end

local function hybrid(): Model
	local model = baseEgg()
	-- nur die Schale bleibt, dünn und halbdurchsichtig; Muster und Kern weg
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			if part.Name == "Egg_egg" then
				part.Color = DNA.shell
				part.Material = Enum.Material.SmoothPlastic
				part.Transparency = 0.68
			else
				part:Destroy()
			end
		end
	end
	local origin = model:GetPivot()
	local helix = Instance.new("Model")
	helix.Name = "Helix"
	helix.Parent = model
	local count, turns = 14, math.pi * 2.6
	local top, bottom = 0.98, -0.98
	local function node(i: number, side: number): Vector3
		local t = i / count
		local y = bottom + (top - bottom) * t
		local r = (shellDepth(0, y) or 0.5) * 0.74
		local angle = t * turns
		return Vector3.new(side * math.cos(angle) * r, y, side * math.sin(angle) * r)
	end
	for i = 0, count do
		for _, side in { -1, 1 } do
			local tint = if side < 0 then DNA.cyan else DNA.pink
			local at = node(i, side)
			add(helix :: any, origin, "Pass_nucleotide", Vector3.one * 0.24, CFrame.new(at), tint, Enum.PartType.Ball, Enum.Material.Neon)
			if i < count then
				cylinderBetween(helix, origin, "Pass_backbone", at, node(i + 1, side), 0.12, tint, Enum.Material.SmoothPlastic)
			end
		end
		-- leuchtende Sprossen, abwechselnd Weiss und Mint
		cylinderBetween(helix, origin, "Pass_basePair", node(i, -1), node(i, 1), 0.065, if i % 2 == 0 then DNA.white else DNA.mint, Enum.Material.Neon)
	end
	helix.WorldPivot = origin
	-- feine Funken, die um die Helix nach oben steigen (Teile statt Partikel: sichtbar auch im ViewportFrame)
	local sparks = Instance.new("Model")
	sparks.Name = "Sparks"
	sparks.Parent = model
	for i = 1, 8 do
		-- Startplatz auf der Spirale (ohne Animation, z. B. in der Enthüllung, bleiben sie dort)
		local phase = i / 8
		local sy = -0.95 + phase * 1.9
		local sr = (shellDepth(0, sy) or 0.5) * 0.95
		local sa = phase * math.pi * 6
		local spark = add(sparks :: any, origin, "Pass_spark", Vector3.one * 0.07, CFrame.new(math.cos(sa) * sr, sy, math.sin(sa) * sr), if i % 2 == 0 then DNA.cyan else DNA.pink, nil, Enum.Material.Neon)
		spark:SetAttribute("Phase", i / 8)
	end
	-- echte Partikel (nur in der Welt sichtbar): feines Glitzern aus der Mitte
	local holder = helix:FindFirstChildWhichIsA("BasePart")
	if holder then
		local attachment = Instance.new("Attachment")
		attachment.Name = "PassSparkle"
		attachment.WorldCFrame = origin
		attachment.Parent = holder
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Color = ColorSequence.new(DNA.cyan, DNA.pink)
		emitter.LightEmission = 1
		emitter.Size = NumberSequence.new(0.12, 0)
		emitter.Lifetime = NumberRange.new(0.8, 1.4)
		emitter.Rate = 10
		emitter.Speed = NumberRange.new(0.3, 0.8)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Parent = attachment
	end
	return model
end

--- Hybrid-Ei: Helix dreht sich langsam, Funken steigen auf (nur im Client; endet mit dem Modell).
function PassEgg.animate(model: Model): RBXScriptConnection?
	local helix = model:FindFirstChild("Helix")
	if helix == nil or not helix:IsA("Model") then
		return nil
	end
	local sparks = model:FindFirstChild("Sparks")
	local RunService = game:GetService("RunService")
	local connection
	connection = RunService.Heartbeat:Connect(function()
		if model.Parent == nil then
			return -- noch nicht aufgestellt (Ende: Destroying unten)
		end
		local origin = model:GetPivot()
		local t = os.clock()
		helix:PivotTo(origin * CFrame.Angles(0, t * 0.9, 0))
		if sparks then
			for _, spark in sparks:GetChildren() do
				if spark:IsA("BasePart") then
					local phase = ((spark:GetAttribute("Phase") or 0) + t * 0.35) % 1
					local y = -0.95 + phase * 1.9
					local r = (shellDepth(0, y) or 0.5) * 0.95
					local angle = phase * math.pi * 4 + (spark:GetAttribute("Phase") or 0) * math.pi * 2
					spark.CFrame = origin * CFrame.new(math.cos(angle) * r, y, math.sin(angle) * r)
					spark.Transparency = math.abs(phase - 0.5) * 1.6
				end
			end
		end
	end)
	model.Destroying:Connect(function()
		connection:Disconnect()
	end)
	return connection
end

local function template(eggId: string): Instance?
	local shared = ReplicatedStorage:FindFirstChild("EggModels")
	local found = shared and shared:FindFirstChild(eggId)
	if found then
		return found
	end
	local ok, root = pcall(function()
		return ServerStorage:FindFirstChild("MapModels")
	end)
	local eggs = ok and root and root:FindFirstChild("Eggs")
	return eggs and eggs:FindFirstChild(eggId)
end

local function special(eggId: string?): Model
	local id = if type(eggId) == "string" and eggId:match("_7$") then eggId else PassEgg.defaultSpecialEgg
	local source = template(id)
	local model
	if source and source:IsA("Model") then
		model = source:Clone()
		for _, d in model:GetDescendants() do
			if d:IsA("PackageLink") or d:IsA("Script") or d:IsA("LocalScript") then
				d:Destroy()
			end
		end
		EggModel.finish(model, id)
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and EggModel.isDisplayPart(part.Name) then
				local node = part.Parent
				part:Destroy()
				if node ~= model and node:IsA("Model") and #node:GetChildren() == 0 then
					node:Destroy()
				end
			end
		end
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
			end
		end
	else
		model = EggModel.build(id)
	end
	local cf = model:GetBoundingBox()
	model.WorldPivot = cf
	model:SetAttribute("EggId", id)
	return model
end

--- Vorschau-Modell einer Pass-Ei-Art. Unbekannte Art: Coin.
function PassEgg.build(kind: string?, eggId: string?, static: boolean?): Model
	local key = if type(kind) == "string" and table.find(PassEgg.kinds, kind) then kind else "Coin"
	local model
	if key == "Fossil" then
		model = fossil()
	elseif key == "Premium" then
		model = premium()
	elseif key == "Hybrid" then
		model = hybrid()
	elseif key == "Special" then
		model = special(eggId)
	else
		model = baseEgg()
	end
	model.Name = "PassEgg_" .. key
	-- Hybrid: im Client dreht die Helix (static = true, z. B. Enthüllung, die selbst Teile bewegt)
	if key == "Hybrid" and not static and game:GetService("RunService"):IsClient() then
		PassEgg.animate(model)
	end
	model:SetAttribute("PassEggKind", key)
	if key ~= "Special" then
		model:SetAttribute("EggId", nil)
		model:SetAttribute("EggKind", nil)
	end
	return model
end

return PassEgg
