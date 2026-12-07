--!strict
--[[
	Build – kleine Bau-Helfer für die Lobby (nur Server).

	Alles im Klotz-Stil: verankerte Quader. Die Helfer setzen alle Werte VOR dem Parent
	(schneller) und zählen die gebauten Teile (`Build.count()`, für das Log).

	Bauplan-Koordinaten: Jede Station hat einen Ursprung (`ctx.origin`, Boden, Blick nach -Z = zur Mitte
	der Lobby). `pos` = (x, y, z) im Bauplan, wobei y die UNTERKANTE des Quaders ist (Boden = 0).
	Mit `rot` (Grad um X, Y, Z) wird der Quader um seine Mitte gedreht.
]]

local Build = {}

export type Ctx = {
	parent: Instance,
	origin: CFrame,
}

export type BoxOpts = {
	--- Standard true. false = Spieler laufen hindurch (und Raycasts ignorieren es).
	collide: boolean?,
	transparency: number?,
	reflectance: number?,
	--- Standard true. Kleine Deko wirft keine Schatten.
	shadow: boolean?,
	--- Drehung in Grad (X, Y, Z) um die Mitte.
	rot: Vector3?,
	shape: Enum.PartType?,
	wedge: boolean?,
}

export type SignLine = {
	text: string,
	color: Color3?,
	--- Anteil an der Schildhöhe (Standard 1).
	weight: number?,
	font: Enum.Font?,
}

export type SignOpts = {
	pixelsPerStud: number?,
	rot: Vector3?,
	textColor: Color3?,
	material: Enum.Material?,
}

local DEFAULT_MATERIAL = Enum.Material.SmoothPlastic
local counter = 0

--- Anzahl bisher gebauter Teile.
function Build.count(): number
	return counter
end

function Build.ctx(parent: Instance, origin: CFrame): Ctx
	return { parent = parent, origin = origin }
end

local function rotation(rot: Vector3?): CFrame
	if rot == nil then
		return CFrame.identity
	end
	return CFrame.Angles(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z))
end

--- Ein Quader. Rückgabe: das Teil.
function Build.box(
	ctx: Ctx,
	name: string,
	pos: Vector3,
	size: Vector3,
	color: Color3,
	material: Enum.Material?,
	opts: BoxOpts?
): BasePart
	local o: BoxOpts = opts or {}
	local part: BasePart
	if o.wedge then
		part = Instance.new("WedgePart")
	else
		local plain = Instance.new("Part")
		if o.shape then
			plain.Shape = o.shape
		end
		part = plain
	end
	local collide = if o.collide == nil then true else o.collide
	part.Name = name
	part.Anchored = true
	part.CanCollide = collide
	part.CanTouch = false
	part.CanQuery = collide
	part.CastShadow = if o.shadow == nil then true else o.shadow
	part.Material = material or DEFAULT_MATERIAL
	part.Color = color
	part.Transparency = o.transparency or 0
	part.Reflectance = o.reflectance or 0
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = ctx.origin * CFrame.new(pos.X, pos.Y + size.Y / 2, pos.Z) * rotation(o.rot)
	part.Parent = ctx.parent
	counter += 1
	return part
end

--- Unsichtbarer Marker (Ankerpunkt, Ziel). `pos` = Mitte.
function Build.marker(ctx: Ctx, name: string, pos: Vector3, lookAtLocal: Vector3?): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	local localCf = if lookAtLocal then CFrame.lookAt(pos, lookAtLocal) else CFrame.new(pos)
	part.CFrame = ctx.origin * localCf
	part.Parent = ctx.parent
	counter += 1
	return part
end

--- Punktlicht an ein Teil hängen (ohne Schatten, billig).
function Build.light(part: BasePart, color: Color3, range: number, brightness: number): PointLight
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = false
	light.Parent = part
	return light
end

--- Schild: Quader mit SurfaceGui auf der Vorderseite (-Z, zeigt zur Mitte) und Textzeilen.
--- Die Zeilen teilen sich die Höhe nach `weight`. Text passt sich der Fläche an (TextScaled).
function Build.sign(
	ctx: Ctx,
	name: string,
	pos: Vector3,
	size: Vector3,
	background: Color3,
	lines: { SignLine },
	opts: SignOpts?
): BasePart
	local o: SignOpts = opts or {}
	local part = Build.box(ctx, name, pos, size, background, o.material, { shadow = false, rot = o.rot })

	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = o.pixelsPerStud or 30
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.ClipsDescendants = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.Parent = gui

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.06, 0)
	padding.PaddingBottom = UDim.new(0.06, 0)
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
		label.TextColor3 = line.color or o.textColor or Color3.new(1, 1, 1)
		label.Font = line.font or (if i == 1 then Enum.Font.GothamBlack else Enum.Font.GothamBold)
		label.TextScaled = true
		label.TextWrapped = true
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.TextYAlignment = Enum.TextYAlignment.Center
		label.Parent = holder
	end

	gui.Parent = part
	return part
end

--- Schwebender Name (BillboardGui) an einem unsichtbaren Teil. `subtitle` optional (kleinere zweite Zeile).
function Build.billboard(
	ctx: Ctx,
	name: string,
	pos: Vector3,
	text: string,
	subtitle: string?,
	color: Color3,
	maxDistance: number,
	size: Vector2
): BasePart
	local anchor = Build.marker(ctx, name, pos, nil)
	local gui = Instance.new("BillboardGui")
	gui.Name = "NameGui"
	gui.Size = UDim2.fromOffset(size.X, size.Y)
	gui.AlwaysOnTop = false
	gui.MaxDistance = maxDistance
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Adornee = anchor

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, if subtitle then 0.62 else 1, 0)
	title.Font = Enum.Font.GothamBlack
	title.Text = text
	title.TextColor3 = color
	title.TextStrokeColor3 = Color3.fromRGB(20, 20, 28)
	title.TextStrokeTransparency = 0.15
	title.TextScaled = true
	title.TextWrapped = true
	title.Parent = gui

	if subtitle then
		local sub = Instance.new("TextLabel")
		sub.Name = "Subtitle"
		sub.BackgroundTransparency = 1
		sub.Position = UDim2.fromScale(0, 0.62)
		sub.Size = UDim2.fromScale(1, 0.38)
		sub.Font = Enum.Font.GothamBold
		sub.Text = subtitle
		sub.TextColor3 = Color3.fromRGB(240, 242, 250)
		sub.TextStrokeColor3 = Color3.fromRGB(20, 20, 28)
		sub.TextStrokeTransparency = 0.25
		sub.TextScaled = true
		sub.TextWrapped = true
		sub.Parent = gui
	end

	gui.Parent = anchor
	return anchor
end

--- ProximityPrompt an einen (unsichtbaren) Anker hängen. `cfg` = Config/Lobby.luau `prompt`.
function Build.prompt(anchor: BasePart, objectText: string, actionText: string, cfg: any): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = cfg.name
	prompt.ObjectText = objectText
	prompt.ActionText = actionText
	prompt.MaxActivationDistance = cfg.maxActivationDistance
	prompt.HoldDuration = cfg.holdDuration
	prompt.KeyboardKeyCode = cfg.keyboardKey
	prompt.GamepadKeyCode = cfg.gamepadKey
	prompt.RequiresLineOfSight = cfg.requiresLineOfSight
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	prompt.Parent = anchor
	return prompt
end

--- Mischt zwei Farben (t = 0 -> a, 1 -> b).
function Build.mix(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, t)
end

return Build
