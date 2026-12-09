--!strict
--[[
	Blocks – Bau-Helfer der neuen Map (nur Server, Neubau Phase 1).

	Alles im Klotz-Stil: verankerte Quader und Keile. Werte werden VOR dem Parent gesetzt (schneller). Jeder
	Bau-Kontext zählt seine Teile (gemeinsamer Zähler je Region, für das Teile-Budget in Config/Map.luau).

	Rahmen: Ein Kontext hat einen Ursprung `origin` (Welt-CFrame). Positionen sind lokal dazu.
	  - Map-Rahmen: Ursprung = Map-Nullpunkt (Mitte Lobby-Platz, Boden), +X Osten, -Z Norden.
	  - Stations-Rahmen (Blocks.at): Ursprung am Boden der Station, lokal -Z = vorne (Blickrichtung `face`).
	Unterschied zu LobbyService/Build: `box` nimmt die MITTE, `rect` nimmt Grenzen (xMin..xMax, yMin..yMax, zMin..zMax).
]]

local Blocks = {}

export type Ctx = {
	parent: Instance,
	origin: CFrame,
	counter: { n: number },
	material: Enum.Material,
}

export type Opts = {
	--- Standard true. false = Spieler laufen hindurch, Raycasts ignorieren es.
	collide: boolean?,
	transparency: number?,
	--- Standard true. Kleine Deko wirft keinen Schatten.
	shadow: boolean?,
	material: Enum.Material?,
	wedge: boolean?,
	--- "Cylinder" = Zylinder (Achse lokal X), "Ball" = Kugel (Durchmesser = kleinste Seite), sonst Quader.
	shape: string?,
	--- Drehung um Y in Grad (nur `box`).
	yaw: number?,
}

export type Line = {
	text: string,
	color: Color3?,
	weight: number?,
	font: Enum.Font?,
}

--- Neuer Kontext. `counter` teilen alle Kontexte einer Region.
function Blocks.new(parent: Instance, origin: CFrame, counter: { n: number }?, material: Enum.Material?): Ctx
	return {
		parent = parent,
		origin = origin,
		counter = counter or { n = 0 },
		material = material or Enum.Material.SmoothPlastic,
	}
end

--- Gleicher Zähler, anderer Ordner und/oder Rahmen.
function Blocks.sub(ctx: Ctx, parent: Instance?, localCf: CFrame?): Ctx
	return {
		parent = parent or ctx.parent,
		origin = if localCf then ctx.origin * localCf else ctx.origin,
		counter = ctx.counter,
		material = ctx.material,
	}
end

--- Stations-Rahmen: Ursprung (x, y, z) im aktuellen Rahmen, gedreht um `face` Grad (0 = Blick nach -Z).
function Blocks.at(ctx: Ctx, x: number, y: number, z: number, face: number?, parent: Instance?): Ctx
	return Blocks.sub(ctx, parent, CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(face or 0), 0))
end

function Blocks.count(ctx: Ctx): number
	return ctx.counter.n
end

--- Enum.Font aus Namen, Ersatz FredokaOne/GothamBold, falls es den Namen nicht gibt.
function Blocks.font(name: string?): Enum.Font
	if type(name) == "string" then
		local ok, value = pcall(function()
			return (Enum.Font :: any)[name]
		end)
		if ok and value then
			return value
		end
	end
	return Enum.Font.FredokaOne
end

--- Enum.Material aus Namen (Ersatz SmoothPlastic).
function Blocks.material(name: string?): Enum.Material
	if type(name) == "string" then
		local ok, value = pcall(function()
			return (Enum.Material :: any)[name]
		end)
		if ok and value then
			return value
		end
	end
	return Enum.Material.SmoothPlastic
end

--- Ein Teil mit lokalem CFrame (Mitte) im Rahmen des Kontexts.
function Blocks.part(ctx: Ctx, name: string, localCf: CFrame, size: Vector3, color: Color3, opts: Opts?): BasePart
	local o: Opts = opts or {}
	local part: BasePart = if o.wedge then Instance.new("WedgePart") else Instance.new("Part")
	if o.shape == "Cylinder" and part:IsA("Part") then
		part.Shape = Enum.PartType.Cylinder
	elseif o.shape == "Ball" and part:IsA("Part") then
		part.Shape = Enum.PartType.Ball
	end
	local collide = if o.collide == nil then true else o.collide
	part.Name = name
	part.Anchored = true
	part.CanCollide = collide
	part.CanTouch = false
	part.CanQuery = collide
	part.CastShadow = if o.shadow == nil then true else o.shadow
	part.Material = o.material or ctx.material
	part.Color = color
	part.Transparency = o.transparency or 0
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = ctx.origin * localCf
	part.Parent = ctx.parent
	ctx.counter.n += 1
	return part
end

--- Quader um die lokale Mitte `center`, optional um Y gedreht (opts.yaw, Grad).
function Blocks.box(ctx: Ctx, name: string, center: Vector3, size: Vector3, color: Color3, opts: Opts?): BasePart
	local yaw = if opts and opts.yaw then opts.yaw else 0
	return Blocks.part(ctx, name, CFrame.new(center) * CFrame.Angles(0, math.rad(yaw), 0), size, color, opts)
end

--- Quader aus Grenzen (lokal). Leere oder negative Masse ergeben nil.
function Blocks.rect(
	ctx: Ctx,
	name: string,
	xMin: number,
	xMax: number,
	zMin: number,
	zMax: number,
	yMin: number,
	yMax: number,
	color: Color3,
	opts: Opts?
): BasePart?
	local sx, sy, sz = xMax - xMin, yMax - yMin, zMax - zMin
	if sx <= 0.01 or sy <= 0.01 or sz <= 0.01 then
		return nil
	end
	local center = Vector3.new((xMin + xMax) / 2, (yMin + yMax) / 2, (zMin + zMax) / 2)
	return Blocks.part(ctx, name, CFrame.new(center), Vector3.new(sx, sy, sz), color, opts)
end

--- Rampe (Keil) über einem Rechteck: steigt von `yLow` (Süden, +Z) auf `yHigh` (Norden, -Z).
function Blocks.rampNorth(
	ctx: Ctx,
	name: string,
	xMin: number,
	xMax: number,
	zMin: number,
	zMax: number,
	yLow: number,
	yHigh: number,
	color: Color3,
	opts: Opts?
): BasePart?
	local sx, sy, sz = xMax - xMin, yHigh - yLow, zMax - zMin
	if sx <= 0.01 or sy <= 0.01 or sz <= 0.01 then
		return nil
	end
	local o: Opts = table.clone(opts or {})
	o.wedge = true
	-- WedgePart: hoch an lokal +Z. 180° um Y -> hoch im Norden (-Z).
	local cf = CFrame.new((xMin + xMax) / 2, (yLow + yHigh) / 2, (zMin + zMax) / 2) * CFrame.Angles(0, math.pi, 0)
	return Blocks.part(ctx, name, cf, Vector3.new(sx, sy, sz), color, o)
end

--[[
	Wand-Stück entlang einer Kante von (ax, az) nach (bx, bz) im Rahmen des Kontexts: Länge = Kante + `extra`,
	Dicke `thickness`, verschoben um `offset` senkrecht zur Kante (positiv = nach (dz, -dx), bei den Arena-Kanten
	aussen). Höhe yMin..yMax.
]]
function Blocks.along(
	ctx: Ctx,
	name: string,
	ax: number,
	az: number,
	bx: number,
	bz: number,
	offset: number,
	thickness: number,
	yMin: number,
	yMax: number,
	color: Color3,
	opts: Opts?,
	extra: number?
): BasePart?
	local dx, dz = bx - ax, bz - az
	local length = math.sqrt(dx * dx + dz * dz)
	if length <= 0.01 or yMax - yMin <= 0.01 then
		return nil
	end
	local ux, uz = dx / length, dz / length
	local cx = (ax + bx) / 2 + uz * offset
	local cz = (az + bz) / 2 - ux * offset
	-- Quader-Länge entlang lokal X; X soll auf (ux, uz) zeigen: Drehung um Y = atan2(-uz, ux).
	local yaw = math.atan2(-uz, ux)
	local cf = CFrame.new(cx, (yMin + yMax) / 2, cz) * CFrame.Angles(0, yaw, 0)
	return Blocks.part(ctx, name, cf, Vector3.new(length + (extra or 0), yMax - yMin, thickness), color, opts)
end

--[[
	Satteldach-Keil ("Gable"): zwei WedgeParts Rücken an Rücken, Grat entlang lokal X. `base` = Mitte der
	Grundfläche, `yaw` in Grad. Breite quer zum Grat `width`, Höhe `height`, Gratlänge `length`.
	WedgePart: hoch an lokal +Z. Hälfte 1 liegt bei -Z (hoch am Grat), Hälfte 2 ist um 180° gedreht.
]]
function Blocks.gable(
	ctx: Ctx,
	name: string,
	base: Vector3,
	width: number,
	height: number,
	length: number,
	yaw: number,
	color: Color3,
	opts: Opts?
)
	local o: Opts = table.clone(opts or {})
	o.wedge = true
	local frame = CFrame.new(base) * CFrame.Angles(0, math.rad(yaw), 0)
	local size = Vector3.new(length, height, width / 2)
	Blocks.part(ctx, name, frame * CFrame.new(0, height / 2, -width / 4), size, color, o)
	Blocks.part(ctx, name, frame * CFrame.new(0, height / 2, width / 4) * CFrame.Angles(0, math.pi, 0), size, color, o)
end

--[[
	Ring (Kreis oder Oval) aus `segments` Quadern in der lokalen XY-Ebene des Kontexts (steht senkrecht, Blick
	entlang -Z). Mitte (0, centerY, 0), Halbachsen `ra` (x) und `rb` (y) bis zur Mitte des Rings, Ringdicke
	`thickness`, Tiefe `depth`.
]]
function Blocks.ring(
	ctx: Ctx,
	name: string,
	centerY: number,
	ra: number,
	rb: number,
	thickness: number,
	depth: number,
	segments: number,
	color: Color3,
	opts: Opts?
)
	for i = 0, segments - 1 do
		local t0 = (i / segments) * math.pi * 2
		local t1 = ((i + 1) / segments) * math.pi * 2
		local x0, y0 = math.cos(t0) * ra, math.sin(t0) * rb
		local x1, y1 = math.cos(t1) * ra, math.sin(t1) * rb
		local length = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2) + thickness * 0.5
		local roll = math.atan2(y1 - y0, x1 - x0)
		local cf = CFrame.new((x0 + x1) / 2, centerY + (y0 + y1) / 2, 0) * CFrame.Angles(0, 0, roll)
		Blocks.part(ctx, name, cf, Vector3.new(length, thickness, depth), color, opts)
	end
end

--- Unsichtbarer Marker (Ankerpunkt, Ziel). `localCf` = Mitte und Blickrichtung.
function Blocks.marker(ctx: Ctx, name: string, localCf: CFrame): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.CFrame = ctx.origin * localCf
	part.Parent = ctx.parent
	ctx.counter.n += 1
	return part
end

--- Punktlicht ohne Schatten (billig).
function Blocks.light(part: BasePart, color: Color3, range: number, brightness: number): PointLight
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = false
	light.Parent = part
	return light
end

--- Schild: Quader mit SurfaceGui auf der Vorderseite (lokal -Z des Teils). Zeilen teilen sich die Höhe nach `weight`.
function Blocks.sign(
	ctx: Ctx,
	name: string,
	localCf: CFrame,
	size: Vector3,
	background: Color3,
	lines: { Line },
	textColor: Color3,
	pixelsPerStud: number?
): BasePart
	local part = Blocks.part(ctx, name, localCf, size, background, { shadow = false })

	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud or 24
	gui.LightInfluence = 0
	gui.ClipsDescendants = true

	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.Parent = gui

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.08, 0)
	padding.PaddingBottom = UDim.new(0.08, 0)
	padding.PaddingLeft = UDim.new(0.04, 0)
	padding.PaddingRight = UDim.new(0.04, 0)
	padding.Parent = holder

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = holder

	local total = 0
	for _, line in lines do
		total += line.weight or 1
	end
	if total <= 0 then
		total = 1
	end
	for i, line in lines do
		local label = Instance.new("TextLabel")
		label.Name = "Line" .. tostring(i)
		label.LayoutOrder = i
		label.BackgroundTransparency = 1
		label.Size = UDim2.new(1, 0, (line.weight or 1) / total, 0)
		label.Text = line.text
		label.TextColor3 = line.color or textColor
		label.TextStrokeColor3 = Color3.fromRGB(20, 20, 31)
		label.TextStrokeTransparency = 0
		label.Font = line.font or Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextWrapped = true
		label.Parent = holder
	end

	gui.Parent = part
	return part
end

--- Schwebender Name (BillboardGui) an einem unsichtbaren Teil.
function Blocks.billboard(
	anchor: BasePart,
	title: string,
	subtitle: string?,
	color: Color3,
	maxDistance: number,
	size: Vector2,
	titleFont: Enum.Font,
	textFont: Enum.Font
): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "NameGui"
	gui.Size = UDim2.fromOffset(size.X, size.Y)
	gui.MaxDistance = maxDistance
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Adornee = anchor

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.BackgroundTransparency = 1
	titleLabel.Size = UDim2.new(1, 0, if subtitle then 0.62 else 1, 0)
	titleLabel.Font = titleFont
	titleLabel.Text = title
	titleLabel.TextColor3 = color
	titleLabel.TextStrokeColor3 = Color3.fromRGB(20, 20, 31)
	titleLabel.TextStrokeTransparency = 0
	titleLabel.TextScaled = true
	titleLabel.Parent = gui

	if subtitle then
		local sub = Instance.new("TextLabel")
		sub.Name = "Subtitle"
		sub.BackgroundTransparency = 1
		sub.Position = UDim2.fromScale(0, 0.62)
		sub.Size = UDim2.fromScale(1, 0.38)
		sub.Font = textFont
		sub.Text = subtitle
		sub.TextColor3 = Color3.new(1, 1, 1)
		sub.TextStrokeColor3 = Color3.fromRGB(20, 20, 31)
		sub.TextStrokeTransparency = 0
		sub.TextScaled = true
		sub.Parent = gui
	end

	gui.Parent = anchor
	return gui
end

--- ProximityPrompt an einen Anker. `cfg` = Config/Map.luau `prompt`.
function Blocks.prompt(anchor: BasePart, objectText: string, actionText: string, cfg: any, name: string?): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name or cfg.name
	prompt.ObjectText = objectText
	prompt.ActionText = actionText
	prompt.MaxActivationDistance = cfg.maxActivationDistance
	prompt.HoldDuration = cfg.holdDuration
	prompt.RequiresLineOfSight = cfg.requiresLineOfSight
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	prompt.Parent = anchor
	return prompt
end

return Blocks
