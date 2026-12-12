--!strict
--[[
	DrawUIController/EggShow.luau – Ei-Kino (11.12.2026): Ei öffnen statt Karte aufdecken.

	Es erscheint keine Karte mehr. Seit 11.12.2026 (2. Runde) ist das Ei das echte Ei-Modell des gekauften Eis
	(ReplicatedStorage/EggModels/<EggId>, kopiert von EggModelService) in einem ViewportFrame (EggShow.attachEgg, von
	Reveal beim Anlegen des Platzes): das Ei wackelt im Nest (Sockel, Nest und Funkeln bleiben stehen), bekommt
	wenige grosse Risse, die langsam wachsen (3 Stufen, leuchtend in der Seltenheits-Farbe, bei Gewöhnlich dunkel),
	und zerspringt in 3D-Würfel in den Farben des Eis. Danach poppt der Dino auf: winzig, wird mit Überschwingen gross,
	springt im Bogen, dreht sich (ab Selten) und landet mit Staub; je seltener, desto grösser und länger.
	Fehlt ein Modell, läuft die alte Variante (Blender-Ei-Bild, Riss-Stufen, Splitter-Sprite).
	Dazu VFX-Sprite-Sheets (aus dem Ordner "Roblox Vfx", in Graustufen und eingefärbt):

	| Seltenheit   | Ablauf                                                                                  | Dauer* |
	|--------------|-----------------------------------------------------------------------------------------|--------|
	| Gewöhnlich   | kurz wackeln, Riss, Splitter, Dino                                                      | ~1,3 s |
	| Ungewöhnlich | 2 Risse mit grünem Leuchten, grüner Ausbruch                                            | ~2 s   |
	| Selten       | Lichtsäule unter dem Ei, 3 Risse, blauer Ausbruch, Druckwelle                           | ~3 s   |
	| Episch       | Bildschirm dunkel, Blitze schlagen ins Ei (je ein Riss), Flammen-Aura, Ausbruch          | ~4 s   |
	| Legendär     | Goldstrahlen + Lichtsäule, Ei schwebt, Zeitlupe mit Speed-Linien und Kamera-Zoom, Brüllen | ~5,5 s |
	| Mythisch     | Himmel rot, Meteor schlägt ins Ei, Aura, Schockring, Dino steigt aus dem Krater          | ~7 s   |
	| Secret       | Musik stoppt, Hyperraum-Sprung mit 3 Zoom-Stössen ("wusch wusch wusch"), Supernova       | ~8,5 s |
	* normales Tempo. Reveal bricht jede Show spätestens nach Settings.maxShowSeconds (10 s) ab; Überspringen geht immer.

	Die Seltenheit steht schon fest (der Server hat den Dino gespeichert, bevor das Ergebnis kommt). Die Show zeigt nur an
	und hat keinen Einfluss auf Chancen.

	EggShow.play(ctx)   volle Show (Bildmitte), im Sequenz-Thread von Reveal (darf abgebrochen werden)
	EggShow.quick(ctx)  kurzes Öffnen am Platz im Raster
	ctx wie in RarityShow (tween/wait/animate rechnen mit ctx.speed, maid räumt auf), dazu ctx.eggColor.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gui = require(script.Parent:WaitForChild("Gui") :: ModuleScript)
local Fx = require(script.Parent:WaitForChild("Fx") :: ModuleScript)
local RarityShow = require(script.Parent:WaitForChild("RarityShow") :: ModuleScript)
local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)

local EggShow = {}

local rng = Random.new()
local WHITE = Color3.new(1, 1, 1)
local DEFAULT_EGG = Color3.fromRGB(236, 228, 210)
local BASE_DIM = RarityShow.BASE_DIM

--- Sprite-Sheets (1024 x 1024, cols x rows Felder). fps = Wiedergabe bei Tempo 1.
--- egg_shatter: Blender (Ei zerspringt, 46 Splitter); die übrigen aus dem VFX-Ordner (Roblox Vfx), "gray" = entfärbt.
EggShow.SHEETS = {
	shatter = { id = "rbxassetid://83038470069913", cols = 4, rows = 4, frames = 16, fps = 24 },
	-- Supernova seit 11.12.2026 entfärbt (vorher orange) und im Regenbogen eingefärbt; nova_boom2 (Rauchwolken) ungenutzt
	nova_charge = { id = "rbxassetid://80303635686334", cols = 4, rows = 4, frames = 16, fps = 16 }, -- gray
	nova_boom1 = { id = "rbxassetid://116771540311117", cols = 4, rows = 4, frames = 16, fps = 16 }, -- gray
	nova_boom2 = { id = "rbxassetid://109828601566063", cols = 4, rows = 4, frames = 16, fps = 14 },
	warp = { id = "rbxassetid://89210574473746", cols = 4, rows = 4, frames = 16, fps = 18 },
	burst_pink = { id = "rbxassetid://100234541785988", cols = 4, rows = 4, frames = 16, fps = 18 },
	burst_blue = { id = "rbxassetid://120657941625217", cols = 4, rows = 4, frames = 16, fps = 18 },
	burst_green = { id = "rbxassetid://76623462797897", cols = 4, rows = 4, frames = 16, fps = 18 },
	impact = { id = "rbxassetid://106193195675612", cols = 4, rows = 4, frames = 16, fps = 20 },
	beam = { id = "rbxassetid://80226445970060", cols = 4, rows = 4, frames = 16, fps = 16 }, -- gray
	aura = { id = "rbxassetid://115787358818625", cols = 4, rows = 4, frames = 16, fps = 12 }, -- gray
	ring = { id = "rbxassetid://111647952469303", cols = 4, rows = 4, frames = 16, fps = 18 }, -- gray
	rainbow = { id = "rbxassetid://101072216585719", cols = 4, rows = 4, frames = 16, fps = 12 },
	wisps = { id = "rbxassetid://72343862411440", cols = 4, rows = 4, frames = 16, fps = 10 }, -- gray
	slam = { id = "rbxassetid://110903773912648", cols = 2, rows = 8, frames = 16, fps = 24 }, -- gray, Landestaub (ground-slam)
	groundnova = { id = "rbxassetid://75517574008111", cols = 4, rows = 4, frames = 16, fps = 22 }, -- gray, Boden-Ausbruch (frost-nova)
}

--- Feldgrösse der Riss-Stufen im Ei-Bild (CardView.EGG_STAGES, 2 x 2).
local EGG_CELL = 512
--- Splitter-Bild: das Ei ist dort 2,6-mal kleiner als im Stufen-Bild (gleiche Mitte, Blender ortho_scale).
local SHATTER_SCALE = 2.6
--- Grösse des Ei-Bilds im Halter (CardView buildEggBack).
local EGG_SIZE = 0.9
--- Mitte des Eis im Bild (Reveal: Platz Position y 0,47, Höhe 0,7) und Höhe des Bodens unter dem Nest.
local STAGE_CENTER_Y = 0.47
local STAGE_GROUND_Y = 0.73

local function color(ctx: any): Color3
	local rarity = ctx.card.rarity
	if rarity == "Secret" then
		return WHITE
	end
	return Gui.rarityColor(rarity, Color3.fromRGB(200, 205, 215))
end

local function rainbow(offset: number): Color3
	return Color3.fromHSV((os.clock() * 0.45 + offset) % 1, 0.7, 1)
end

local function dim(ctx: any, transparency: number, seconds: number)
	ctx.tween(ctx.bg, seconds, { BackgroundTransparency = transparency })
end

--- Ohne Karte wirkt der eckige Karten-Schein (Fx.glow, abgerundete Rechtecke) wie Klötze: alle Schein-Ebenen in
--- `layer` rund bzw. oval machen. Auch für RarityShow.aura (Reveal ruft das nach dem Endzustand auf).
function EggShow.roundGlows(layer: Instance)
	for _, descendant in layer:GetDescendants() do
		if descendant:IsA("UICorner") and descendant.Parent and descendant.Parent.Parent and descendant.Parent.Parent.Name == "Glow" then
			descendant.CornerRadius = UDim.new(0.5, 0)
		end
	end
end

local function glow(parent: GuiObject, c: Color3, scale: number, pulse: number?): Frame
	local holder = Fx.glow(parent, c, scale, pulse)
	EggShow.roundGlows(holder.Parent :: Instance)
	return holder
end

---------------------------------------------------------------------------
-- Sprite-Sheets abspielen
---------------------------------------------------------------------------

type SpriteOpts = {
	size: number?, -- quadratisch, Anteil der Höhe des Elternrahmens (passt sich ein)
	position: UDim2?,
	anchor: Vector2?,
	color: Color3?,
	colorFn: ((seconds: number) -> Color3)?,
	transparency: number?,
	zIndex: number?,
	loop: boolean?,
	hold: boolean?, -- letztes Bild stehen lassen
	first: number?, -- erstes Bild (0-basiert), Standard 0
	last: number?, -- letztes Bild, Standard frames - 1
	loopFrom: number?, -- beim Loop ab diesem Bild wiederholen
	speed: number?, -- ctx.speed (kleiner = schneller)
	fps: number?,
	onDone: (() -> ())?,
}

--- Spielt ein Sprite-Sheet als ImageLabel ab (Fx-Zeitlupe wirkt mit). Ohne loop/hold löscht es sich am Ende selbst.
local function sprite(parent: GuiObject, key: string, o: SpriteOpts): ImageLabel
	local sheet = (EggShow.SHEETS :: any)[key]
	local cw, ch = 1024 // sheet.cols, 1024 // sheet.rows
	local size = o.size or 1
	local img: ImageLabel = Gui.new("ImageLabel", {
		Name = "Fx_" .. key,
		AnchorPoint = o.anchor or Vector2.new(0.5, 0.5),
		Position = o.position or UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(size, size),
		BackgroundTransparency = 1,
		Image = sheet.id,
		ImageRectSize = Vector2.new(cw, ch),
		ImageRectOffset = Vector2.zero,
		ImageColor3 = o.color or WHITE,
		ImageTransparency = o.transparency or 0,
		ScaleType = Enum.ScaleType.Stretch,
		ZIndex = o.zIndex or 1,
		Parent = parent,
	})
	Gui.new("UIAspectRatioConstraint", { AspectRatio = cw / ch, Parent = img })
	local first = o.first or 0
	local last = o.last or (sheet.frames - 1)
	local loopFrom = o.loopFrom or first
	local fps = (o.fps or sheet.fps) / math.max(o.speed or 1, 0.2)
	local colorFn = o.colorFn
	local t = 0
	local function setFrame(f: number)
		img.ImageRectOffset = Vector2.new((f % sheet.cols) * cw, (f // sheet.cols) * ch)
	end
	setFrame(first)
	Fx.addUpdater(function(_dt: number, sdt: number): boolean
		if img.Parent == nil then
			return false
		end
		t += sdt
		local f = first + math.floor(t * fps)
		if f > last then
			if o.loop then
				f = loopFrom + (f - loopFrom) % (last - loopFrom + 1)
			elseif o.hold then
				f = last
			else
				img:Destroy()
				if o.onDone then
					task.spawn(o.onDone)
				end
				return false
			end
		end
		setFrame(f)
		if colorFn then
			img.ImageColor3 = colorFn(t)
		end
		return true
	end)
	return img
end

EggShow.sprite = sprite

---------------------------------------------------------------------------
-- Ei: Wackeln, Risse, Zerspringen
---------------------------------------------------------------------------

local function eggColor(ctx: any): Color3
	return if typeof(ctx.eggColor) == "Color3" then ctx.eggColor else DEFAULT_EGG
end

---------------------------------------------------------------------------
-- 3D-Ei: echtes Ei-Modell (ReplicatedStorage/EggModels, EggModelService)
---------------------------------------------------------------------------

--- Drei grosse Riss-Stufen im Voxel-Look (weiß, eingefärbt) und ihr weiches Leuchten. Jede Stufe enthält nur die
--- neuen Linien; sie liegen übereinander. Raster: das Ei füllt das Bild (Oval).
EggShow.CRACKS = { "rbxassetid://125057970382327", "rbxassetid://88218908935173", "rbxassetid://112060022402490" }
EggShow.CRACK_GLOWS = { "rbxassetid://135110271285106", "rbxassetid://131374178468074", "rbxassetid://78975084520307" }
--- Wie ein Riss wächst: Stufe 1 von oben nach unten, 2 und 3 von der Mitte nach aussen.
local CRACK_GROW = { "down", "center", "center" }
local EGG_FOV = 28
local EGG_PITCH = math.rad(10)
--- Der 3D-Bereich ist so viel grösser als der Platz (gleiche Ei-Grösse, weiteres Sichtfeld), damit Würfel beim
--- Zerspringen nicht abgeschnitten werden. Von Anfang an so gross: ein Umschalten beim Bruch zeigte für einen Frame
--- ein Riesen-Ei (ViewportFrame rendert einen Frame später neu).
local EGG_BREAK_SCALE = 1.8

type Egg3D = {
	box: Frame,
	viewport: ViewportFrame,
	camera: Camera,
	model: Model,
	group: { BasePart }, -- Ei mit Figur (wackelt, zerspringt)
	base: { BasePart }, -- Sockel, Nest, Funkeln (bleiben stehen, blenden beim Schlüpfen aus)
	homes: { [BasePart]: CFrame },
	pivot: Vector3, -- Drehpunkt unten in der Mitte des Eis
	center: Vector3,
	size: Vector3,
	colors: { Color3 },
	rect: { x: number, y: number, w: number, h: number }, -- Riss-Bereich in der Box (Mitte, Anteile)
	pivot2d: Vector2,
	perStud: number,
	cracks: { ImageLabel },
	glows: { ImageLabel },
	shown: number,
	light: ImageLabel, -- Leuchten hinter dem Ei (Rand-Schein, wächst mit den Rissen)
	sizes: { [BasePart]: Vector3 },
	labelSizes: { [ImageLabel]: Vector2 },
	squash: number, -- Stauchen (< 0) / Strecken (> 0)
	glowBoost: number, -- 0..1, Aufbau: Riss-Glut auf voll
	appliedSquash: number,
	tilt: number,
	kick: number,
	kickId: number,
	lift: number,
	broken: boolean,
}

local function isBasePart(name: string): boolean
	local prefix = name:match("^([^_]+)_") or name
	return prefix == "Platform" or prefix == "Rim" or prefix == "Nest" or prefix:sub(1, 2) == "Fx"
end

local function bounds(parts: { BasePart }): (Vector3, Vector3)
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, part in parts do
		local half = part.Size / 2
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local p = part.CFrame * Vector3.new(half.X * sx, half.Y * sy, half.Z * sz)
					lo = lo:Min(p)
					hi = hi:Max(p)
				end
			end
		end
	end
	return lo, hi
end

local function corners(lo: Vector3, hi: Vector3): { Vector3 }
	local list = {}
	for _, x in { lo.X, hi.X } do
		for _, y in { lo.Y, hi.Y } do
			for _, z in { lo.Z, hi.Z } do
				table.insert(list, Vector3.new(x, y, z))
			end
		end
	end
	return list
end

--- Bildpunkt (Anteile der quadratischen Box, y nach unten) eines Weltpunkts.
local function project(camera: Camera, p: Vector3): Vector2
	local o = camera.CFrame:PointToObjectSpace(p)
	local t = math.tan(math.rad(camera.FieldOfView / 2))
	local depth = math.max(-o.Z, 0.01)
	return Vector2.new(0.5 + o.X / (depth * t) * 0.5, 0.5 - o.Y / (depth * t) * 0.5)
end

--- Lage des Eis anwenden: Neigung (tilt + kick, Grad) um den Drehpunkt unten, Anheben (lift, Studs). Die Riss-Bilder
--- drehen und verschieben sich im Bild genauso (Kamera schaut längs Z, Drehung um Z = Drehung im Bild).
local function applyPose(egg: Egg3D)
	local degrees = egg.tilt + egg.kick
	local angle = math.rad(degrees)
	local turn = CFrame.new(egg.pivot + Vector3.new(0, egg.lift, 0)) * CFrame.Angles(0, 0, angle) * CFrame.new(-egg.pivot)
	-- Squash & Stretch um den Drehpunkt: Volumen etwa gleich (breiter, wenn flacher)
	local sq = egg.squash
	local sx, sy = 1 - sq * 0.5, 1 + sq
	local resize = sq ~= egg.appliedSquash
	for part, home in egg.homes do
		if sq == 0 then
			part.CFrame = turn * home
		else
			local rel3 = home.Position - egg.pivot
			part.CFrame = turn * (CFrame.new(egg.pivot + Vector3.new(rel3.X * sx, rel3.Y * sy, rel3.Z * sx)) * home.Rotation)
		end
		if resize then
			part.Size = egg.sizes[part] * Vector3.new(sx, sy, sx)
		end
	end
	egg.appliedSquash = sq
	local pivot = egg.pivot2d - Vector2.new(0, egg.lift * egg.perStud)
	local rel = Vector2.new(egg.rect.x, egg.rect.y) - egg.pivot2d
	rel = Vector2.new(rel.X * sx, rel.Y * sy)
	local cs, sn = math.cos(angle), math.sin(angle)
	local centre = pivot + Vector2.new(rel.X * cs - rel.Y * sn, rel.X * sn + rel.Y * cs)
	local position = UDim2.fromScale(centre.X, centre.Y)
	for _, list in { egg.cracks, egg.glows } do
		for _, label in list do
			label.Position = position
			label.Rotation = degrees
			if resize then
				local base = egg.labelSizes[label]
				label.Size = UDim2.fromScale(base.X * sx, base.Y * sy)
			end
		end
	end
	egg.light.Position = position
end

--- Baut das 3D-Ei in die Rückseite der Ansicht (statt des Ei-Bilds). false, wenn es kein Modell gibt.
--- Zahl mit Schweizer Tausender-Trennzeichen (1'000, 100'000).
local function groupThousands(n: number): string
	local text = tostring(math.floor(n + 0.5))
	local grouped = text:reverse():gsub("(%d%d%d)", "%1'"):reverse()
	return (grouped:gsub("^'", ""))
end

--- Text der Zieh-Chance ("1 in 4", "1 in 1,4", "1 in 100'000") oder nil bei 0 / ungültig.
function EggShow.oddsText(p: number?): string?
	if type(p) ~= "number" or p ~= p or p <= 0 then
		return nil
	end
	local oneIn = 1 / p
	if oneIn < 9.95 and math.abs(oneIn - math.floor(oneIn + 0.5)) > 0.05 then
		return "1 in " .. (string.format("%.1f", oneIn):gsub("%.", ","))
	end
	return "1 in " .. groupThousands(oneIn)
end

--[[
	Zieh-Chance der Seltenheit im geöffneten Ei auf dem Seltenheits-Band ("LEGENDÄR · 1 in 222").
	Gleiche Formel wie Server und Ei-Vorschau: Packs.eggOdds mit Glück 1 (Grundchance ohne gekauftes Glück),
	effektiv nach dem Rückgriff (Fossil-Eier ohne Gewöhnlich usw.). Ohne Ei oder bei Chance 0 bleibt das Band wie es ist.
]]
function EggShow.attachOdds(view: any, eggId: string?): boolean
	if type(eggId) ~= "string" or view.front == nil then
		return false
	end
	local config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
	local Eggs = require(config:WaitForChild("Eggs") :: ModuleScript) :: any
	local Packs = require(config:WaitForChild("Packs") :: ModuleScript) :: any
	local egg = Eggs.get(eggId)
	local rarity = view.card and view.card.rarity
	if egg == nil or type(rarity) ~= "string" then
		return false
	end
	local odds = Packs.eggOdds(1, egg, nil, nil)
	local text = EggShow.oddsText(odds[rarity])
	local band = view.front:FindFirstChild("RarityBand")
	local label = band and band:FindFirstChild("Rarity")
	if text == nil or label == nil then
		return false
	end
	band.Size = UDim2.fromScale(0.82, band.Size.Y.Scale)
	label.Text = `{label.Text}  ·  {text}`
	return true
end

function EggShow.attachEgg(view: any, eggId: string?): boolean
	if view.egg3d ~= nil or eggId == nil or view.back == nil then
		return false
	end
	local folder = ReplicatedStorage:FindFirstChild("EggModels")
	local template = folder and folder:FindFirstChild(eggId)
	if template == nil or not template:IsA("Model") then
		return false
	end
	local model = (template :: Model):Clone()
	model:PivotTo(CFrame.identity)
	local group: { BasePart }, base: { BasePart }, shell: { BasePart } = {}, {}, {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			if isBasePart(descendant.Name) then
				table.insert(base, descendant)
			else
				table.insert(group, descendant)
				if descendant.Name:match("^Egg_") then
					table.insert(shell, descendant)
				end
			end
		end
	end
	if #group == 0 then
		model:Destroy()
		return false
	end
	-- Ei-Kino ohne Sockel, Rand, Nest und Boden-Staub (nur das Ei mit Figur und Funkeln)
	local kept: { BasePart } = {}
	for _, part in base do
		if part.Name:match("^Fx") and not part.Name:match("^FxDust") then
			table.insert(kept, part)
		else
			part:Destroy()
		end
	end
	base = kept
	if #shell == 0 then
		shell = group
	end

	local box: Frame = Gui.new("Frame", {
		Name = "Egg3D",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(EGG_BREAK_SCALE, EGG_BREAK_SCALE),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Parent = view.back,
	})
	Gui.new("UIAspectRatioConstraint", { AspectRatio = 1, Parent = box })
	local vs = Settings.viewport
	local viewport: ViewportFrame = Gui.new("ViewportFrame", {
		Name = "Viewport",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Ambient = vs.ambient,
		LightColor = vs.lightColor,
		LightDirection = vs.lightDirection,
		ZIndex = 5,
		Parent = box,
	})
	local camera: Camera = Gui.new("Camera", { FieldOfView = EGG_FOV, Parent = viewport })
	viewport.CurrentCamera = camera
	model.Parent = viewport

	-- Kamera von vorn (-Z), leicht von oben, auf die Schale ausgerichtet (mit Rand für Figur; weit verteilte Deko und
	-- Funkeln dürfen in den grösseren Bereich hinausragen, sonst wäre das Ei bei manchen Modellen winzig)
	local shellLo0, shellHi0 = bounds(shell)
	local shellMid, shellHalf = (shellLo0 + shellHi0) / 2, (shellHi0 - shellLo0) / 2
	local allLo, allHi = shellMid - shellHalf * 1.45, shellMid + shellHalf * 1.45
	local target = (allLo + allHi) / 2
	local forward = Vector3.new(0, -math.sin(EGG_PITCH), math.cos(EGG_PITCH))
	local basis = CFrame.lookAt(Vector3.zero, forward)
	local tanHalf = math.tan(math.rad(EGG_FOV / 2))
	local distance = 1
	for _, corner in corners(allLo, allHi) do
		local o = basis:VectorToObjectSpace(corner - target)
		distance = math.max(distance, math.max(math.abs(o.X), math.abs(o.Y)) / tanHalf + o.Z)
	end
	-- 12.12.2026 (Wunsch des Nutzers: Ei beim Öffnen ca. 15 % kleiner): Abstand / 0,85 (vorher nur × 1,05)
	camera.CFrame = CFrame.lookAt(target - forward * distance * 1.05 / 0.85, target)
	camera.FieldOfView = math.deg(2 * math.atan(EGG_BREAK_SCALE * tanHalf))

	-- Ei im Bild: Riss-Bereich aus der Schale (Egg_*), Drehpunkt unten in der Mitte der Figur
	local groupLo, groupHi = bounds(group)
	local shellLo, shellHi = bounds(shell)
	local pmin, pmax = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
	for _, corner in corners(shellLo, shellHi) do
		local p = project(camera, corner)
		pmin = pmin:Min(p)
		pmax = pmax:Max(p)
	end
	local pivot = Vector3.new((groupLo.X + groupHi.X) / 2, groupLo.Y, (groupLo.Z + groupHi.Z) / 2)
	local pivot2d = project(camera, pivot)
	local perStud = math.abs(project(camera, pivot + Vector3.yAxis).Y - pivot2d.Y)
	local rectW, rectH = (pmax.X - pmin.X) * 0.8, (pmax.Y - pmin.Y) * 0.84
	local rect = { x = (pmin.X + pmax.X) / 2, y = (pmin.Y + pmax.Y) / 2, w = rectW, h = rectH }

	-- Farben für die Splitter (Schale doppelt gewichtet)
	local colors: { Color3 } = {}
	for _, part in group do
		if part.Transparency < 0.5 then
			table.insert(colors, part.Color)
		end
	end
	for _, part in shell do
		if part.Transparency < 0.5 then
			table.insert(colors, part.Color)
			table.insert(colors, part.Color)
		end
	end
	if #colors == 0 then
		colors = { DEFAULT_EGG }
	end

	local cracks: { ImageLabel }, glows: { ImageLabel } = {}, {}
	for index = 1, 3 do
		for _, kind in { "glow", "core" } do
			local label: ImageLabel = Gui.new("ImageLabel", {
				Name = if kind == "glow" then "CrackGlow" .. index else "Crack" .. index,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(rect.x, rect.y),
				Size = UDim2.fromScale(if kind == "glow" then rectW * 1.15 else rectW, if kind == "glow" then rectH * 1.1 else rectH),
				BackgroundTransparency = 1,
				Image = if kind == "glow" then EggShow.CRACK_GLOWS[index] else EggShow.CRACKS[index],
				ImageTransparency = 1,
				ResampleMode = if kind == "glow" then Enum.ResamplerMode.Default else Enum.ResamplerMode.Pixelated,
				ZIndex = if kind == "glow" then 6 else 7,
				Parent = box,
			})
			Gui.new("UIGradient", { Rotation = if CRACK_GROW[index] == "down" then 90 else 0, Parent = label })
			table.insert(if kind == "glow" then glows else cracks, label)
		end
	end

	local homes: { [BasePart]: CFrame } = {}
	local sizes: { [BasePart]: Vector3 } = {}
	for _, part in group do
		homes[part] = part.CFrame
		sizes[part] = part.Size
	end
	local labelSizes: { [ImageLabel]: Vector2 } = {}
	for _, list in { cracks, glows } do
		for _, label in list do
			labelSizes[label] = Vector2.new(label.Size.X.Scale, label.Size.Y.Scale)
		end
	end
	-- Leuchten hinter dem Ei: nur am Rand sichtbar, als käme Licht aus dem Inneren
	-- weicher Schatten unter dem Ei (statt Nest)
	local shadow: ImageLabel = Gui.new("ImageLabel", {
		Name = "Shadow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(pivot2d.X, pivot2d.Y),
		Size = UDim2.fromScale(rectW * 1.5, rectH * 0.28),
		BackgroundTransparency = 1,
		Image = EggShow.RADIAL,
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 0.35,
		ZIndex = 4,
		Parent = box,
	})
	local light: ImageLabel = Gui.new("ImageLabel", {
		Name = "InnerLight",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(rect.x, rect.y),
		Size = UDim2.fromScale(rectW * 2.2, rectH * 1.9),
		BackgroundTransparency = 1,
		Image = EggShow.RADIAL,
		ImageTransparency = 1,
		ZIndex = 4,
		Parent = box,
	})
	if view.eggImage then
		view.eggImage.Visible = false
	end
	local egg: Egg3D = {
		box = box,
		viewport = viewport,
		camera = camera,
		model = model,
		group = group,
		base = base,
		homes = homes,
		pivot = pivot,
		center = (groupLo + groupHi) / 2,
		size = groupHi - groupLo,
		colors = colors,
		rect = rect,
		pivot2d = pivot2d,
		perStud = perStud,
		cracks = cracks,
		glows = glows,
		shown = 0,
		light = light,
		sizes = sizes,
		labelSizes = labelSizes,
		squash = 0,
		glowBoost = 0,
		appliedSquash = 0,
		tilt = 0,
		kick = 0,
		kickId = 0,
		lift = 0,
		broken = false,
	}
	view.egg3d = egg
	return true
end

--- Transparenz-Verlauf, der einen Riss wachsen lässt (a = 0..1 sichtbar).
local function wipeSequence(mode: string, a: number): NumberSequence
	if a <= 0.001 then
		return NumberSequence.new(1)
	end
	if a >= 0.999 then
		return NumberSequence.new(0)
	end
	local e = 0.03
	if mode == "down" then
		local edge = a * (1 - e)
		return NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(edge, 0),
			NumberSequenceKeypoint.new(edge + e, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
	local half = a * (0.5 - e)
	local left, right = 0.5 - half, 0.5 + half
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(math.max(left - e, 0.0005), 1),
		NumberSequenceKeypoint.new(left, 0),
		NumberSequenceKeypoint.new(right, 0),
		NumberSequenceKeypoint.new(math.min(right + e, 0.9995), 1),
		NumberSequenceKeypoint.new(1, 1),
	})
end

--- Ruck beim Knacken: Ausschlag, der schnell abklingt.
local function kick(egg: Egg3D, degrees: number)
	egg.kickId += 1
	local id = egg.kickId
	local t = 0
	Fx.addUpdater(function(_dt: number, sdt: number): boolean
		if egg.kickId ~= id or egg.broken or egg.box.Parent == nil then
			return false
		end
		t += sdt
		if t > 0.6 then
			egg.kick = 0
			applyPose(egg)
			return false
		end
		egg.kick = degrees * math.exp(-7 * t) * math.cos(t * 26)
		applyPose(egg)
		return true
	end)
end

--- Würfel aus dem Ei (Farben des Eis): fliegen nach aussen und etwas zur Kamera, fallen, drehen sich, blenden aus.
local function debris(egg: Egg3D, count: number, sizeMin: number, sizeMax: number, power: number, origin: Vector3?, spread: number?)
	local h = math.max(egg.size.Y, 0.5)
	local from = origin or egg.center
	local spreadK = spread or 1
	local pieces = {}
	for _ = 1, count do
		local s = h * rng:NextNumber(sizeMin, sizeMax)
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CastShadow = false
		part.Material = Enum.Material.SmoothPlastic
		part.Size = Vector3.new(s, s, s)
		part.Color = egg.colors[rng:NextInteger(1, #egg.colors)]
		local offset = Vector3.new(
			rng:NextNumber(-0.45, 0.45) * egg.size.X,
			rng:NextNumber(-0.35, 0.45) * h,
			rng:NextNumber(-0.45, 0.45) * egg.size.Z
		) * spreadK
		local direction = offset + Vector3.new(0, h * 0.3, 0)
		if direction.Magnitude < 0.001 then
			direction = Vector3.yAxis
		end
		local velocity = direction.Unit * h * power * rng:NextNumber(0.6, 1.2) + Vector3.new(0, 0, -h * power * rng:NextNumber(0, 0.45))
		part.CFrame = CFrame.new(from + offset) * CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28))
		part.Parent = egg.viewport
		table.insert(pieces, {
			part = part,
			velocity = velocity,
			spin = Vector3.new(rng:NextNumber(-9, 9), rng:NextNumber(-9, 9), rng:NextNumber(-9, 9)),
		})
	end
	local life = 0.95
	local gravity = h * 9
	local t = 0
	Fx.addUpdater(function(_dt: number, sdt: number): boolean
		if egg.viewport.Parent == nil then
			return false
		end
		t += sdt
		local fade = math.clamp((t - life * 0.55) / (life * 0.45), 0, 1)
		for _, piece in pieces do
			piece.velocity -= Vector3.new(0, gravity * sdt, 0)
			local spin = piece.spin * sdt
			piece.part.CFrame = (piece.part.CFrame + piece.velocity * sdt) * CFrame.Angles(spin.X, spin.Y, spin.Z)
			piece.part.Transparency = fade
		end
		if t >= life then
			for _, piece in pieces do
				piece.part:Destroy()
			end
			return false
		end
		return true
	end)
end

--- Lässt Riss-Stufen bis `stage` wachsen (fehlende Stufen davor gleich mit). glow 0 = dunkler Riss ohne Leuchten.
local function growCracks(egg: Egg3D, stage: number, c: Color3, glow: number, seconds: number)
	for index = egg.shown + 1, math.min(stage, 3) do
		local core, halo = egg.cracks[index], egg.glows[index]
		core.ImageColor3 = if glow > 0 then Gui.lighten(c, 0.45) else Color3.fromRGB(45, 32, 26)
		core.ImageTransparency = 0
		halo.ImageColor3 = c
		halo.ImageTransparency = if glow > 0 then 1 - glow * 0.85 else 1
		local gradients = { core:FindFirstChildOfClass("UIGradient"), halo:FindFirstChildOfClass("UIGradient") }
		local mode = CRACK_GROW[index]
		local function set(a: number)
			local sequence = wipeSequence(mode, a)
			for _, gradient in gradients do
				if gradient then
					gradient.Transparency = sequence
				end
			end
		end
		set(0)
		local t = 0
		local total = math.max(seconds, 0.05)
		local base = halo.ImageTransparency
		Fx.addUpdater(function(_dt: number, sdt: number): boolean
			if core.Parent == nil then
				return false
			end
			t += sdt
			local a = math.clamp(t / total, 0, 1)
			set(1 - (1 - a) ^ 2)
			-- Glut flackert aus dem Inneren (nach dem Wachsen weiter, bis das Ei zerspringt)
			if glow > 0 and halo.Parent then
				local level = base - egg.glowBoost * (base - 0.02) -- Aufbau vor dem Platzen: volle Glut
				halo.ImageTransparency = math.clamp(level + math.sin(t * 9 + index) * 0.1 + math.sin(t * 23) * 0.05, 0, 1)
			end
			return glow > 0 or a < 1
		end)
	end
	egg.shown = math.max(egg.shown, math.min(stage, 3))
	-- Rand-Schein wächst mit jeder Stufe
	if glow > 0 then
		egg.light.ImageColor3 = c
		Gui.tween(egg.light, 0.3, { ImageTransparency = 1 - math.min(0.25 + egg.shown * 0.15, 0.7) * glow })
	end
end

--- Ei zerspringt: Box vor die Rückseite in den Halter (die Rückseite verschwindet mit setFaceUp), grösser, Figur weg,
--- Würfel fliegen, Sockel und Nest blenden aus.
local function breakEgg(ctx: any, egg: Egg3D, count: number, power: number)
	if egg.broken then
		return
	end
	egg.broken = true
	local box = egg.box
	box.Parent = ctx.holderBack
	box.ZIndex = 4
	for _, list in { egg.cracks, egg.glows } do
		for _, label in list do
			label:Destroy()
		end
	end
	for _, part in egg.group do
		part.Transparency = 1
	end
	debris(egg, count, 0.07, 0.2, power)
	for _, part in egg.base do
		ctx.tween(part, 0.3, { Transparency = 1 })
	end
	local shadow = box:FindFirstChild("Shadow")
	if shadow then
		ctx.tween(shadow, 0.3, { ImageTransparency = 1 })
	end
	ctx.maid:give(box)
	task.delay(1.2 * ctx.speed, function()
		if box.Parent then
			box:Destroy()
		end
	end)
end

--- Stufen-System (11.12.2026, 2. Runde): gemeinsame Phasen aller Shows mit klarer Steigerung je Seltenheit.
---   antic       Sekunden Aufbau vor dem Platzen (Vibrieren wird schneller, Stauchen, dann Strecken, Glut auf voll)
---   squash      Stärke von Squash & Stretch
---   shake       Bildschirm-Ruck beim Bruch (Pixel)
---   hitstop     Freeze beim Bruch in Sekunden (Fx-Zeit fast angehalten)
---   flash       Deckkraft des Lichtblitzes
---   pieces/power 3D-Würfel aus der Schale und ihre Wucht
---   sparks/glitter/puffs  Funken (schnell, vorn), Glitzer (vorn gross, hinten klein = Tiefe), Energie-Wölkchen
---   ring        Grösse der Schockwelle (0 = keine)
---   groundNova  Boden-Ausbruch unter dem Nest; impactFrame Impact-Bild im Blitz; focus Energie-Ring zieht sich zusammen
---   impact      Lautstärke Bass-Schlag (eggImpact); sparkle Funkel-Sound
---   textDelay   Name und Seltenheits-Band erst so viele Sekunden nach dem Bruch (Splitter sind dann weg)
---   punch       Kamera-Zoom-Stoss auf den Dino (kleiner = näher); roar Brüllen bei der Landung; slam Grösse Landestaub
type Tier = {
	antic: number,
	squash: number,
	shake: number,
	hitstop: number,
	flash: number,
	pieces: number,
	power: number,
	sparks: number,
	glitter: number,
	puffs: number,
	ring: number,
	groundNova: boolean,
	impactFrame: boolean,
	focus: boolean,
	impact: number,
	sparkle: boolean,
	textDelay: number,
	punch: number,
	roar: boolean,
	slam: number,
}
-- stylua: ignore
EggShow.TIERS = {
	--  antic squash shake hitstop flash pieces power sparks glitter puffs ring  groundNova impactFrame focus  impact sparkle textDelay punch roar   slam
	{ antic = 0.35, squash = 0.07, shake = 5,  hitstop = 0.05,  flash = 0.4, pieces = 16, power = 2.7, sparks = 6,  glitter = 6,  puffs = 4,  ring = 0,   groundNova = false, impactFrame = false, focus = false, impact = 0.45, sparkle = false, textDelay = 0.22, punch = 0.95, roar = false, slam = 0.6 }, -- Gewöhnlich
	{ antic = 0.4,  squash = 0.09, shake = 7,  hitstop = 0.055, flash = 0.5, pieces = 20, power = 2.9, sparks = 10, glitter = 10, puffs = 5,  ring = 1.2, groundNova = false, impactFrame = false, focus = false, impact = 0.55, sparkle = true,  textDelay = 0.25, punch = 0.93, roar = false, slam = 0.7 }, -- Ungewöhnlich
	{ antic = 0.5,  squash = 0.11, shake = 9,  hitstop = 0.06,  flash = 0.7, pieces = 24, power = 3.1, sparks = 16, glitter = 14, puffs = 6,  ring = 1.5, groundNova = true,  impactFrame = true,  focus = true,  impact = 0.7,  sparkle = true,  textDelay = 0.28, punch = 0.91, roar = false, slam = 0.8 }, -- Selten
	{ antic = 0.55, squash = 0.13, shake = 14, hitstop = 0.065, flash = 0.9, pieces = 28, power = 3.3, sparks = 22, glitter = 20, puffs = 8,  ring = 1.8, groundNova = true,  impactFrame = true,  focus = true,  impact = 0.85, sparkle = true,  textDelay = 0.3,  punch = 0.89, roar = true,  slam = 0.9 }, -- Episch
	{ antic = 0.65, squash = 0.14, shake = 16, hitstop = 0.07,  flash = 1,   pieces = 32, power = 3.5, sparks = 28, glitter = 26, puffs = 10, ring = 2.4, groundNova = true,  impactFrame = true,  focus = true,  impact = 1,    sparkle = true,  textDelay = 0.33, punch = 0.87, roar = false, slam = 1 },   -- Legendär (brüllt schon vor dem Platzen)
	{ antic = 0.7,  squash = 0.15, shake = 18, hitstop = 0.075, flash = 1,   pieces = 36, power = 3.7, sparks = 32, glitter = 30, puffs = 12, ring = 2.2, groundNova = true,  impactFrame = true,  focus = true,  impact = 1,    sparkle = true,  textDelay = 0.36, punch = 0.86, roar = true,  slam = 1 },   -- Mythisch
	{ antic = 0.8,  squash = 0.16, shake = 20, hitstop = 0.08,  flash = 1,   pieces = 40, power = 3.9, sparks = 40, glitter = 40, puffs = 14, ring = 2.8, groundNova = true,  impactFrame = true,  focus = true,  impact = 1,    sparkle = true,  textDelay = 0.4,  punch = 0.85, roar = false, slam = 1 },   -- Secret
} :: { Tier }
local TIERS = EggShow.TIERS

local function tierOf(ctx: any): Tier
	return TIERS[math.clamp(tonumber(ctx.card.rarityOrder) or 1, 1, #TIERS)]
end

--- Energie-Ring zieht sich aufs Ei zusammen (lenkt den Blick, Aufbau ab Selten).
local function focusRing(ctx: any, c: Color3, seconds: number)
	local ring: Frame = Gui.new("Frame", {
		Name = "FocusRing",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, STAGE_CENTER_Y),
		Size = UDim2.fromScale(1.4, 1.4),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Parent = ctx.fxFront,
	})
	Gui.new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height, Parent = ring })
	Gui.new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = ring })
	local stroke: UIStroke = Gui.new("UIStroke", { Color = Gui.lighten(c, 0.4), Thickness = 2, Transparency = 0.85, Parent = ring })
	ctx.maid:give(ring)
	ctx.tween(ring, seconds, { Size = UDim2.fromScale(0.26, 0.26) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	ctx.tween(stroke, seconds, { Thickness = 8, Transparency = 0.05 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(seconds * ctx.speed, function()
		if ring.Parent then
			ring:Destroy()
		end
	end)
end

--- Aufbau vor dem Platzen (wartet): Vibrieren wird schneller und stärker, das Ei staucht sich und streckt sich am
--- Ende, die Risse glühen voll, die Schale wird von innen hell, leises Knistern.
local function anticipate(ctx: any, tier: Tier, c: Color3, seconds: number?)
	local total = seconds or tier.antic
	if total <= 0 then
		return
	end
	if tier.focus then
		focusRing(ctx, c, total)
	end
	local egg: Egg3D? = ctx.view.egg3d
	if egg == nil or egg.broken then
		-- altes Ei-Bild: nur schneller werdendes Wackeln
		local image: ImageLabel? = ctx.view.eggImage
		local realSeconds = total * ctx.speed
		ctx.animate(total, function(a: number)
			if image then
				image.Rotation = math.sin(realSeconds * (5 * a + 9 * a * a) * math.pi * 2) * (3 + 8 * a)
			end
		end)
		if image then
			image.Rotation = 0
		end
		return
	end
	local startColors: { [BasePart]: Color3 } = {}
	for _, part in egg.group do
		startColors[part] = part.Color
	end
	local hot = Gui.lighten(c, 0.35)
	local realTotal = total * ctx.speed
	egg.light.ImageColor3 = c
	ctx.tween(egg.light, total, { ImageTransparency = 0.08 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local crackles = 0
	ctx.animate(total, function(a: number)
		egg.glowBoost = a
		-- Frequenz steigt von 5 auf 23 Hz (Phase = Integral der Frequenz)
		local phase = realTotal * (5 * a + 9 * a * a) * math.pi * 2
		egg.tilt = math.sin(phase) * (2 + 5 * a)
		egg.squash = if a < 0.7 then -tier.squash * (a / 0.7) else -tier.squash + tier.squash * 2.2 * ((a - 0.7) / 0.3)
		local k = a * a * 0.45
		for part, col in startColors do
			part.Color = col:Lerp(hot, k)
		end
		applyPose(egg)
		if crackles < 3 and a > (crackles + 1) * 0.28 then
			crackles += 1
			Gui.playSound("eggCrack", 0.45, 1.15 + crackles * 0.1)
		end
	end)
	egg.tilt = 0
end

--- Hitstop: Fx-Zeit fast anhalten (Splitter, Partikel, Sprites frieren ein), dann weiter.
local function hitstop(seconds: number)
	local before = Fx.timeScale
	Fx.timeScale = 0.02
	task.wait(seconds)
	if Fx.timeScale == 0.02 then
		Fx.timeScale = before
	end
end

--- Partikel beim Bruch mit Tiefe: Funken vorn, Glitzer gross vorn und klein/blass hinten, Energie-Wölkchen am Nest.
local function impactParticles(ctx: any, c: Color3, tier: Tier)
	Fx.emit(ctx.fxFront, {
		count = tier.sparks,
		color = function()
			return Gui.lighten(c, rng:NextNumber(0.4, 0.9))
		end,
		area = { 0.46, 0.42, 0.54, 0.52 },
		speed = { 0.7, 1.6 },
		life = { 0.2, 0.45 },
		size = { 0.003, 0.007 },
		shape = "streak",
	})
	local front = tier.glitter // 2
	Fx.emit(ctx.fxFront, {
		count = front,
		color = function()
			return Gui.lighten(c, rng:NextNumber(0.2, 0.8))
		end,
		area = { 0.42, 0.38, 0.58, 0.56 },
		speed = { 0.25, 0.7 },
		life = { 0.6, 1.2 },
		size = { 0.012, 0.022 },
		gravity = Vector2.new(0, 0.35),
		shape = "diamond",
		spin = { -240, 240 },
		twinkle = 10,
	})
	Fx.emit(ctx.fxBack, {
		count = tier.glitter - front,
		color = Gui.lighten(c, 0.5),
		area = { 0.4, 0.35, 0.6, 0.6 },
		speed = { 0.1, 0.35 },
		life = { 0.8, 1.6 },
		size = { 0.004, 0.008 },
		shape = "diamond",
		twinkle = 8,
		alpha = 0.6,
	})
	Fx.emit(ctx.holderBack, {
		count = tier.puffs,
		color = function()
			return c:Lerp(WHITE, rng:NextNumber(0.3, 0.7))
		end,
		area = { 0.3, 0.6, 0.7, 0.75 },
		angle = { -170, -10 },
		speed = { 0.08, 0.25 },
		life = { 0.5, 1 },
		size = { 0.05, 0.1 },
		grow = 2.2,
		alpha = 0.4,
	})
end

--- Name, Abzeichen und Seltenheits-Band erst nach den Splittern (knackiges Pop-in mit Sound).
local function revealLabels(ctx: any, tier: Tier, silent: boolean?)
	local view = ctx.view
	if view.setLabelsVisible == nil then
		return
	end
	view:setLabelsVisible(false)
	task.delay(tier.textDelay * ctx.speed, function()
		if ctx.finalized or view.destroyed then
			return
		end
		view:popLabels()
		if not silent then
			Gui.playSound("bannerPop", 0.7)
		end
	end)
end

--- Grosser Seltenheits-Titel (RarityShow) erst nach dem Bruch.
local function delayedTitle(ctx: any)
	task.delay(0.42 * ctx.speed, function()
		if not ctx.finalized then
			RarityShow.title(ctx)
		end
	end)
end

--- Aufpoppen des Dinos je Seltenheit: Start-Abstand (from, grösser = winziger), Dauer, Sprunghöhe (Anteil der
--- Dino-Höhe), Drehungen.
local POPS = {
	{ seconds = 0.6, from = 5, jump = 0.18, spins = 1 },
	{ seconds = 0.65, from = 5, jump = 0.22, spins = 1 },
	{ seconds = 0.7, from = 6, jump = 0.28, spins = 1 },
	{ seconds = 0.8, from = 6, jump = 0.32, spins = 1 },
	{ seconds = 0.95, from = 7, jump = 0.38, spins = 1 },
	{ seconds = 0.95, from = 7, jump = 0.38, spins = 1 },
	{ seconds = 1.1, from = 8, jump = 0.42, spins = 2 },
}
local QUICK_POP = { seconds = 0.4, from = 3, jump = 0.12, spins = 0 }

local function backOut(x: number): number
	local c1 = 2.2
	local c3 = c1 + 1
	return 1 + c3 * (x - 1) ^ 3 + c1 * (x - 1) ^ 2
end

--- Dino poppt auf (eigener Thread): winzig, mit Überschwingen gross, Sprung im Bogen, Drehung, Landung mit Staub.
--- Landung des Dinos: Staubwolke (ground-slam), Staubkrümel, kleiner Ruck, ab Episch Brüllen.
local function landing(ctx: any, p: { spins: number }, tier: Tier?)
	local holderFront: Frame = ctx.holderFront
	if holderFront.Parent == nil then
		return
	end
	local dust = Color3.fromRGB(215, 205, 185)
	sprite(holderFront, "slam", {
		size = if tier then tier.slam else 0.6,
		position = UDim2.fromScale(0.5, 0.7),
		color = dust,
		transparency = 0.15,
		speed = ctx.speed,
		zIndex = 4,
	})
	Fx.emit(holderFront, {
		count = 8 + p.spins * 6,
		color = dust,
		area = { 0.3, 0.68, 0.7, 0.74 },
		angle = { -175, -5 },
		speed = { 0.12, 0.35 },
		life = { 0.35, 0.7 },
		size = { 0.02, 0.045 },
		grow = 2,
		alpha = 0.55,
	})
	if tier then
		ctx.maid:give(Fx.shake(ctx.root, tier.shake * 0.3, 0.2))
		if tier.roar then
			Gui.playSound("legendaryRoar", 0.8, 1.08)
		end
	end
end

--- Dino poppt auf (eigener Thread): winzig, mit Überschwingen gross, Sprung im Bogen, Drehung, Landung; danach
--- Nachfedern mit Kamera-Punch (Zoom-Stoss) und leichtes Wiegen (aktiver Idle), bis die Show endet.
local function pop(ctx: any, p: { seconds: number, from: number, jump: number, spins: number }, tier: Tier?)
	local view = ctx.view
	if view.setPose == nil then
		view.zoom = p.from
		view:setZoom(1)
		return
	end
	local startAngle = view.angle
	view:setPose(1, p.from, startAngle)
	local punch = if tier then tier.punch else 0.96
	task.spawn(function()
		local landed = false
		ctx.animate(p.seconds, function(alpha: number)
			if ctx.finalized or view.destroyed then
				return
			end
			local size = 1 / p.from + (1 - 1 / p.from) * backOut(math.min(alpha / 0.8, 1))
			local jump = if alpha < 0.75 then math.sin(alpha / 0.75 * math.pi) * p.jump else 0
			local spin = p.spins * 360 * (1 - (1 - math.min(alpha / 0.75, 1)) ^ 3)
			view:setPose(1 + jump, 1 / math.max(size, 0.05), startAngle + spin)
			if not landed and alpha >= 0.75 then
				landed = true
				landing(ctx, p, tier)
			end
		end)
		if ctx.finalized or view.destroyed then
			return
		end
		-- Nachfedern + Kamera-Punch auf den Dino
		local settle = 0.55
		ctx.animate(settle, function(alpha: number)
			if ctx.finalized or view.destroyed then
				return
			end
			local t = alpha * settle
			local bounce = math.exp(-7 * t) * math.sin(t * 22) * 0.06
			local zoom = 1 - (1 - punch) * (1 - math.exp(-30 * t)) * math.exp(-5 * t)
			view:setPose(1 - bounce, zoom, startAngle)
		end)
		-- aktiver Idle: Dino dreht sich langsam und atmet, bis Reveal die Show beendet (danach dreht CardView weiter)
		local t = 0
		local degreesPerSecond = Settings.viewport.spinDegreesPerSecond
		while not ctx.finalized and not view.destroyed do
			t += task.wait()
			view:setPose(1 + math.sin(t * 2.4) * 0.012, 1 + math.sin(t * 1.7) * 0.008, startAngle + t * degreesPerSecond)
		end
	end)
end

---------------------------------------------------------------------------
-- Bühne: Hintergrund der vollen Show (bleibt stehen, bis Reveal das Ergebnis schliesst und FxBack/Sky leert)
---------------------------------------------------------------------------

--- Weiches Radial-Licht (weiß, eingefärbt).
EggShow.RADIAL = "rbxassetid://123953802071786"
--- Vignette (schwarz, Mitte durchsichtig) für Kontrast.
EggShow.VIGNETTE = "rbxassetid://106556655752285"

--- Je Seltenheit: sky = Transparenz des Farbverlaufs (kleiner = deckender, nil = eigener Himmel der Show),
--- light = Grösse des Lichtkegels, motes = Funken je Takt, rays = Anzahl Strahlen-Balken, wisps = Nebelschwaden.
local STAGES = {
	{ sky = 0.45, light = 1.5, motes = 1, rays = 0, wisps = false },
	{ sky = 0.32, light = 1.7, motes = 1, rays = 0, wisps = false },
	{ sky = 0.2, light = 1.9, motes = 2, rays = 7, wisps = false },
	{ sky = 0.12, light = 2.1, motes = 2, rays = 0, wisps = true },
	{ sky = 0.15, light = 2.3, motes = 3, rays = 0, wisps = true },
	{ sky = nil, light = 2.3, motes = 2, rays = 0, wisps = true },
}
--- 11.12.2026 (Wunsch des Nutzers): neutrale Wartebühne bis zum Aufbrechen, damit der Hintergrund die Seltenheit
--- nicht vorher verrät. Die echte Bühne (Farbe der Seltenheit) baut hatch() beim Bruch.
local NEUTRAL_STAGE = { sky = 0.4, light = 1.5, motes = 1, rays = 0, wisps = false }
local NEUTRAL_COLOR = Color3.fromRGB(190, 182, 166)

local function radial(parent: GuiObject, name: string, c: Color3, size: Vector2, y: number, transparency: number, zIndex: number): ImageLabel
	local image: ImageLabel = Gui.new("ImageLabel", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, y),
		Size = UDim2.fromScale(size.Y * size.X / size.Y, size.Y),
		BackgroundTransparency = 1,
		Image = EggShow.RADIAL,
		ImageColor3 = c,
		ImageTransparency = 1,
		ZIndex = zIndex,
		Parent = parent,
	})
	Gui.new("UIAspectRatioConstraint", { AspectRatio = size.X / size.Y, DominantAxis = Enum.DominantAxis.Height, Parent = image })
	Gui.tween(image, 0.5, { ImageTransparency = transparency })
	return image
end

--- Baut die Bühne der Seltenheit (einmal je Ergebnis; eine seltenere ersetzt eine schwächere).
local function buildStage(ctx: any, neutral: boolean?)
	local order = if neutral then 0 else math.clamp(tonumber(ctx.card.rarityOrder) or 1, 1, 7)
	local config = if neutral then NEUTRAL_STAGE else STAGES[order]
	local old = ctx.fxBack:FindFirstChild("Stage")
	if config == nil then
		-- Secret: eigene Bühne (Stille, Hyperraum, Regenbogen); die neutrale Wartebühne und ihr Himmel gehen weg
		if old and (old:GetAttribute("Order") or 0) == 0 then
			old:Destroy()
			for _, child in ctx.sky:GetChildren() do
				if child:IsA("UIGradient") then
					child:Destroy()
				end
			end
		end
		return
	end
	if old then
		if (old:GetAttribute("Order") or 0) >= order then
			return
		end
		old:Destroy()
	end
	local c = if neutral then NEUTRAL_COLOR else color(ctx)
	local stage: Frame = Gui.new("Frame", {
		Name = "Stage",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 0,
		Parent = ctx.fxBack,
	})
	stage:SetAttribute("Order", order)
	-- Kontrast: Welt dahinter entsättigt und dunkler (nur lokal, verschwindet mit der Bühne), Vignette an den Rändern
	local grade: ColorCorrectionEffect = Gui.new("ColorCorrectionEffect", {
		Name = "DrawUIStageGrade",
		Saturation = 0,
		Brightness = 0,
		Parent = Lighting,
	})
	Gui.tween(grade, 0.5, { Saturation = -0.7, Brightness = -0.08 })
	Fx.addUpdater(function(): boolean
		if stage.Parent == nil then
			grade:Destroy()
			return false
		end
		return true
	end)
	local vignette: ImageLabel = Gui.new("ImageLabel", {
		Name = "Vignette",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1.15, 1.15),
		BackgroundTransparency = 1,
		Image = EggShow.VIGNETTE,
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch,
		ZIndex = 0,
		Parent = stage,
	})
	Gui.tween(vignette, 0.5, { ImageTransparency = 0.1 })
	-- Himmel: Farbverlauf in der Seltenheits-Farbe, dunkel oben und unten
	if config.sky then
		local sky: Frame = ctx.sky
		for _, child in sky:GetChildren() do
			if child:IsA("UIGradient") then
				child:Destroy()
			end
		end
		sky.BackgroundColor3 = WHITE
		Gui.gradient(sky, ColorSequence.new({
			ColorSequenceKeypoint.new(0, c:Lerp(Color3.new(0, 0, 0), 0.92)),
			ColorSequenceKeypoint.new(0.5, c:Lerp(Color3.new(0, 0, 0), 0.68)),
			ColorSequenceKeypoint.new(1, c:Lerp(Color3.new(0, 0, 0), 0.88)),
		}), 90)
		Gui.tween(sky, 0.5, { BackgroundTransparency = config.sky })
	end
	-- Lichtkegel hinter dem Ei (atmet langsam) und Bodenschein unter dem Nest
	-- Mythisch: Licht warm-hell statt rot, damit der Dino vor dem roten Himmel absticht
	local lightColor = if order == 6 then Gui.lighten(c, 0.55) else c
	local light = radial(stage, "Light", lightColor, Vector2.new(config.light, config.light), STAGE_CENTER_Y, 0.35, 1)
	local core = radial(stage, "LightCore", Gui.lighten(c, 0.6), Vector2.new(config.light * 0.45, config.light * 0.45), STAGE_CENTER_Y, 0.55, 2)
	radial(stage, "Ground", Gui.lighten(c, 0.2), Vector2.new(1.1, 0.22), STAGE_GROUND_Y, 0.25, 2)
	local time = 0
	Fx.addUpdater(function(dt: number): boolean
		if light.Parent == nil then
			return false
		end
		time += dt
		local breathe = 1 + math.sin(time * 1.6) * 0.04
		light.Size = UDim2.fromScale(config.light * breathe, config.light * breathe)
		core.Size = UDim2.fromScale(config.light * 0.45 / breathe, config.light * 0.45 / breathe)
		return true
	end)
	-- aufsteigende Funken über den ganzen Bildschirm
	Fx.loopEmit(stage, 0.14, {
		count = config.motes,
		color = function()
			return Gui.lighten(c, rng:NextNumber(0.2, 0.7))
		end,
		area = { 0.03, 0.85, 0.97, 1.02 },
		angle = { -100, -80 },
		speed = { 0.04, 0.12 },
		life = { 2.5, 4.5 },
		size = { 0.004, 0.011 },
		shape = "diamond",
		twinkle = 5,
		alpha = 0.85,
	})
	if config.rays > 0 then
		local rays = Fx.rays(stage, c, config.rays, 9, 0.16)
		rays.Position = UDim2.fromScale(0.5, STAGE_CENTER_Y)
	end
	if config.wisps then
		sprite(stage, "wisps", {
			size = 1.5,
			position = UDim2.fromScale(0.5, STAGE_CENTER_Y),
			color = c,
			transparency = 0.5,
			loop = true,
			zIndex = 1,
		})
	end
end

local function setStage(ctx: any, stage: number)
	local egg: ImageLabel? = ctx.view.eggImage
	local glow: ImageLabel? = ctx.view.eggGlow
	local offset = Vector2.new((stage % 2) * EGG_CELL, (stage // 2) * EGG_CELL)
	if egg then
		egg.ImageRectOffset = offset
	end
	if glow then
		glow.ImageRectOffset = offset
	end
end

--- Wackeln: Ausschlag `degrees`, `hz` Schwingungen pro Sekunde, weich an und aus. Wartet.
local function wobble(ctx: any, seconds: number, degrees: number, hz: number)
	local egg3d: Egg3D? = ctx.view.egg3d
	if egg3d and not egg3d.broken then
		local total3d = seconds * ctx.speed
		ctx.animate(seconds, function(alpha: number)
			egg3d.tilt = math.sin(alpha * total3d * hz * math.pi * 2) * degrees * math.sin(alpha * math.pi)
			applyPose(egg3d)
		end)
		egg3d.tilt = 0
		applyPose(egg3d)
		return
	end
	local egg: ImageLabel? = ctx.view.eggImage
	if egg == nil then
		ctx.wait(seconds)
		return
	end
	local total = seconds * ctx.speed
	ctx.animate(seconds, function(alpha: number)
		local envelope = math.sin(alpha * math.pi)
		egg.Rotation = math.sin(alpha * total * hz * math.pi * 2) * degrees * envelope
	end)
	egg.Rotation = 0
end

--- Riss-Stufe 1..3 mit Ruck, Knacken, Schalen-Krümeln und Leuchten (glow 0..1 = Stärke danach). 3D-Ei: der Riss
--- wächst in `grow` Sekunden (Standard 0,55), läuft im Hintergrund.
local function crack(ctx: any, stage: number, c: Color3, glow: number, grow: number?)
	local egg3d: Egg3D? = ctx.view.egg3d
	if egg3d then
		if egg3d.broken then
			return
		end
		Gui.playSound("eggCrack", 0.9, 0.85 + stage * 0.08)
		growCracks(egg3d, stage, c, glow, (grow or 0.55) * ctx.speed)
		kick(egg3d, (if rng:NextNumber() < 0.5 then -1 else 1) * rng:NextNumber(5, 9))
		debris(egg3d, 2 + stage, 0.03, 0.06, 1.4, egg3d.center + Vector3.new(0, egg3d.size.Y * 0.15, 0), 0.5)
		return
	end
	local egg: ImageLabel? = ctx.view.eggImage
	local glowImage: ImageLabel? = ctx.view.eggGlow
	setStage(ctx, stage)
	Gui.playSound("eggCrack", 0.9, 0.9 + stage * 0.08)
	if egg then
		egg.Rotation = (if rng:NextNumber() < 0.5 then -1 else 1) * rng:NextNumber(5, 10)
		ctx.tween(egg, 0.2, { Rotation = 0 }, Enum.EasingStyle.Back)
	end
	if glowImage and glow > 0 then
		glowImage.ImageColor3 = Gui.lighten(c, 0.2)
		glowImage.ImageTransparency = 0
		ctx.tween(glowImage, 0.4, { ImageTransparency = 1 - glow })
	end
	Fx.emit(ctx.holderFront, {
		count = 3 + stage * 2,
		color = eggColor(ctx),
		area = { 0.42, 0.35, 0.58, 0.55 },
		angle = { -160, -20 },
		speed = { 0.2, 0.5 },
		life = { 0.4, 0.8 },
		size = { 0.012, 0.024 },
		gravity = Vector2.new(0, 1.6),
		shape = "square",
		spin = { -360, 360 },
	})
end

--- Riss-Leuchten im Regenbogen (Secret), solange das Ei zu sehen ist.
local function rainbowGlow(ctx: any)
	local egg3d: Egg3D? = ctx.view.egg3d
	if egg3d then
		Fx.addUpdater(function(): boolean
			if egg3d.broken or egg3d.box.Parent == nil then
				return false
			end
			for index, label in egg3d.glows do
				label.ImageColor3 = rainbow(index * 0.2)
			end
			for index, label in egg3d.cracks do
				label.ImageColor3 = Gui.lighten(rainbow(index * 0.2 + 0.1), 0.45)
			end
			return true
		end)
		return
	end
	local glowImage: ImageLabel? = ctx.view.eggGlow
	if glowImage == nil then
		return
	end
	local view = ctx.view
	Fx.addUpdater(function(): boolean
		if glowImage.Parent == nil or view.destroyed or view.faceUp then
			return false
		end
		glowImage.ImageColor3 = rainbow(0)
		return true
	end)
end

type HatchOpts = {
	burst: string?,
	burstColor: Color3?,
	--- 11.12.2026: läuft beim Aufbrechen (z. B. roter Himmel der Mythisch-Show)
	onOpen: (() -> ())?,
	burstSize: number?,
	flash: number?,
	wave: number?,
	zoomFrom: number?,
	shake: number?,
	rise: boolean?,
	silent: boolean?,
	antic: number?, -- Sekunden Aufbau (Standard TIERS; 0 = Show hat den Aufbau schon gemacht)
	pieces: number?, -- 3D-Ei: Anzahl Würfel
	power: number?, -- 3D-Ei: Wucht der Würfel
	pop: { seconds: number, from: number, jump: number, spins: number }?, -- statt POPS[Seltenheit]
}

--- Das Ei zerspringt (Blender-Splitter), Ausbruch dahinter, der Dino springt heraus (Kamera-Ruck von weit nach nah).
local function hatch(ctx: any, c: Color3, o: HatchOpts)
	local view = ctx.view
	local speed = ctx.speed
	local order = math.clamp(tonumber(ctx.card.rarityOrder) or 1, 1, #POPS)
	local tier = TIERS[order]
	-- 1 Aufbau (wartet)
	anticipate(ctx, tier, c, o.antic)
	-- 2 Höhepunkt: Knall, Bass, Blitz, Impact-Bild, Splitter, Schockwelle, Ruck, Partikel, dann Hitstop
	if not o.silent then
		Gui.playSound("eggHatch", 1)
		Gui.playSound("eggImpact", tier.impact)
	end
	local egg3d: Egg3D? = view.egg3d
	if egg3d then
		breakEgg(ctx, egg3d, o.pieces or (14 + order * 4), o.power or (2.6 + order * 0.25))
	else
		sprite(ctx.holderFront, "shatter", {
			size = EGG_SIZE * SHATTER_SCALE,
			color = eggColor(ctx),
			speed = speed,
			zIndex = 6,
		})
	end
	-- 11.12.2026 (Wunsch des Nutzers): Farbe der Seltenheit erst jetzt, beim Aufbrechen (vorher neutrale Bühne)
	if not o.silent then
		local okStage, errStage = pcall(buildStage, ctx)
		if not okStage then
			warn(`[DrawUI] Bühne: {errStage}`)
		end
		if o.onOpen then
			local okOpen, errOpen = pcall(o.onOpen)
			if not okOpen then
				warn(`[DrawUI] Öffnen: {errOpen}`)
			end
		end
	end
	if o.burst then
		sprite(ctx.fxBack, o.burst, { size = o.burstSize or 1, color = o.burstColor, speed = speed, zIndex = 2 })
	end
	local flashAlpha = o.flash or tier.flash
	if flashAlpha > 0 then
		Fx.flash(ctx.fxFront, Gui.lighten(c, 0.7), 0.4 * speed, flashAlpha)
	end
	if tier.impactFrame and not o.silent then
		-- Licht-Burst aus dem Ei (das Anime-Impact-Sheet hat einen vollflächigen Hintergrund und zeigte ohne Blitz
		-- einen grauen Kasten)
		local burst: ImageLabel = Gui.new("ImageLabel", {
			Name = "ImpactBurst",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, STAGE_CENTER_Y),
			Size = UDim2.fromScale(0.25, 0.25),
			BackgroundTransparency = 1,
			Image = EggShow.RADIAL,
			ImageColor3 = Gui.lighten(c, 0.6),
			ZIndex = 4,
			Parent = ctx.fxFront,
		})
		Gui.new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height, Parent = burst })
		local grow = Gui.tween(burst, 0.35 * speed, { Size = UDim2.fromScale(1.7, 1.7), ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		grow.Completed:Connect(function()
			burst:Destroy()
		end)
	end
	local wave = o.wave or tier.ring
	if wave > 0 then
		Fx.shockwave(ctx.fxFront, c, 0.55 * speed, wave)
	end
	if tier.groundNova and not o.silent then
		sprite(ctx.fxBack, "groundnova", {
			size = 0.45,
			position = UDim2.fromScale(0.5, STAGE_GROUND_Y),
			color = Gui.lighten(c, 0.3),
			speed = speed,
			zIndex = 2,
		})
	end
	local shake = o.shake or tier.shake
	if shake > 0 then
		ctx.maid:give(Fx.shake(ctx.root, shake, 0.3))
	end
	if not o.silent then
		impactParticles(ctx, c, tier)
		if tier.sparkle then
			task.delay(0.12 * speed, function()
				Gui.playSound("eggSparkle", 0.6)
			end)
		end
	end
	view:setFaceUp(true)
	-- 3 Name und Band erst, wenn die Splitter weg sind
	revealLabels(ctx, tier, o.silent)
	ctx.tween(ctx.holderScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
	if not o.silent then
		hitstop(tier.hitstop)
	end
	-- 4 Dino: aus dem Krater (Mythisch) oder Aufpoppen mit Landung und Nachfedern
	if o.rise then
		view:setRise(0)
		view.zoom = o.zoomFrom or 1
		view:setZoom(1)
		return
	end
	pop(ctx, o.pop or POPS[order], tier)
end

---------------------------------------------------------------------------
-- 1 Gewöhnlich
---------------------------------------------------------------------------
local function showCommon(ctx: any)
	local c = color(ctx)
	wobble(ctx, 0.4, 9, 2.6)
	crack(ctx, 1, c, 0.35, 0.45)
	wobble(ctx, 0.3, 6, 2.2)
	hatch(ctx, c, { flash = 0.35 })
	ctx.wait(0.65)
end

---------------------------------------------------------------------------
-- 2 Ungewöhnlich
---------------------------------------------------------------------------
local function showUncommon(ctx: any)
	local c = color(ctx)
	ctx.maid:give(glow(ctx.holderBack, c, 1.2, 0.4))
	wobble(ctx, 0.4, 8, 2.6)
	crack(ctx, 1, c, 0.6)
	wobble(ctx, 0.35, 11, 3.2)
	crack(ctx, 2, c, 0.9)
	Gui.playSound("uncommon", 0.7)
	Fx.emit(ctx.holderFront, {
		count = 14,
		color = Gui.lighten(c, 0.3),
		area = { 0.3, 0.3, 0.7, 0.7 },
		speed = { 0.2, 0.45 },
		life = { 0.5, 0.9 },
		size = { 0.015, 0.03 },
		shape = "diamond",
		alpha = 0.9,
	})
	ctx.wait(0.2)
	hatch(ctx, c, { burst = "burst_green", burstSize = 0.95, burstColor = Gui.lighten(c, 0.2), flash = 0.5, wave = 1.2 })
	ctx.wait(0.7)
end

---------------------------------------------------------------------------
-- 3 Selten: Lichtsäule unter dem Ei
---------------------------------------------------------------------------
local function showRare(ctx: any)
	local c = color(ctx)
	dim(ctx, 0.15, 0.3)
	Gui.playSound("rareBeam", 0.9)
	local beam = ctx.maid:give(sprite(ctx.fxBack, "beam", {
		size = 1.15,
		anchor = Vector2.new(0.5, 1),
		position = UDim2.fromScale(0.5, 0.8),
		color = c,
		speed = ctx.speed,
		first = 0,
		last = 11,
		loop = true,
		loopFrom = 6,
		zIndex = 1,
	}))
	ctx.maid:give(glow(ctx.holderBack, c, 1.3, 0.3))
	wobble(ctx, 0.45, 8, 2.6)
	crack(ctx, 1, c, 0.6)
	wobble(ctx, 0.4, 11, 3.2)
	crack(ctx, 2, c, 0.85)
	ctx.maid:give(Fx.shake(ctx.holder, 4, 0.6 * ctx.speed))
	wobble(ctx, 0.35, 14, 4)
	crack(ctx, 3, c, 1)
	ctx.wait(0.2)
	hatch(ctx, c, { burst = "burst_blue", burstSize = 1.15, burstColor = Gui.lighten(c, 0.35), flash = 0.7, wave = 1.4, shake = 6 })
	ctx.tween(beam, 0.5, { ImageTransparency = 1 })
	dim(ctx, BASE_DIM, 0.5)
	ctx.wait(0.8)
end

---------------------------------------------------------------------------
-- 4 Episch: Blitze schlagen ins Ei
---------------------------------------------------------------------------
local function showEpic(ctx: any)
	local c = color(ctx)
	dim(ctx, 0.03, 0.45)
	ctx.wait(0.45)
	ctx.maid:give(sprite(ctx.holderBack, "aura", {
		size = 1.35,
		position = UDim2.fromScale(0.5, 0.5),
		color = c,
		transparency = 0.15,
		speed = ctx.speed,
		loop = true,
	}))
	ctx.maid:give(glow(ctx.holderBack, c, 1.4, 0.22))
	for strike = 1, 3 do
		local x0 = rng:NextNumber(0.1, 0.9)
		Fx.lightning(ctx.fxFront, Vector2.new(x0, 0), Vector2.new(0.5 + rng:NextNumber(-0.04, 0.04), 0.47), c, 0.35, 4 + strike * 2)
		Fx.flash(ctx.fxFront, c, 0.3, 0.35)
		Gui.playSound("epicThunder", 0.8, 0.9 + strike * 0.05)
		ctx.maid:give(Fx.shake(ctx.root, 6 + strike * 3, 0.25))
		crack(ctx, strike, c, 0.55 + strike * 0.15)
		wobble(ctx, 0.55, 7 + strike * 3, 3 + strike)
	end
	-- Aufbau, dann letzter, grosser Blitz und Platzen
	anticipate(ctx, tierOf(ctx), c)
	Fx.lightning(ctx.fxFront, Vector2.new(0.5, 0), Vector2.new(0.5, 0.47), Gui.lighten(c, 0.3), 0.5, 12)
	Gui.playSound("epicThunder", 1, 0.8)
	hatch(ctx, c, { burst = "burst_pink", burstSize = 1.35, flash = 0.95, wave = 1.8, shake = 14, antic = 0 })
	delayedTitle(ctx)
	dim(ctx, BASE_DIM - 0.1, 0.6)
	ctx.wait(1.0)
end

---------------------------------------------------------------------------
-- 5 Legendär: Goldstrahlen, Ei schwebt, Zeitlupe mit Zoom, Brüllen
---------------------------------------------------------------------------
local function showLegendary(ctx: any)
	local c = color(ctx)
	local egg: ImageLabel? = ctx.view.eggImage
	dim(ctx, 0.1, 0.4)
	local rays = ctx.maid:give(Fx.rays(ctx.fxBack, c, 10, 40, 0.45))
	local beam = ctx.maid:give(sprite(ctx.fxBack, "beam", {
		size = 1.3,
		anchor = Vector2.new(0.5, 1),
		position = UDim2.fromScale(0.5, 0.82),
		color = c,
		speed = ctx.speed,
		last = 11,
		loop = true,
		loopFrom = 6,
	}))
	Gui.playSound("legendaryChoir", 0.8)
	local goldRain = ctx.maid:give(Fx.loopEmit(ctx.fxBack, 0.08, {
		count = 3,
		color = function()
			return Gui.lighten(c, rng:NextNumber(0, 0.5))
		end,
		area = { 0.2, -0.05, 0.8, 0.1 },
		angle = { 80, 100 },
		speed = { 0.3, 0.6 },
		life = { 1.2, 2 },
		size = { 0.008, 0.018 },
		shape = "diamond",
		spin = { -180, 180 },
		twinkle = 12,
	}))
	-- Ei hebt ab
	local egg3d: Egg3D? = ctx.view.egg3d
	if egg3d then
		task.spawn(function()
			ctx.animate(1.2, function(alpha: number)
				if egg3d.broken then
					return
				end
				egg3d.lift = egg3d.size.Y * 0.22 * math.sin(alpha * math.pi / 2)
				applyPose(egg3d)
			end)
		end)
	elseif egg then
		ctx.tween(egg, 1.2, { Position = UDim2.fromScale(0.5, 0.42) }, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	end
	ctx.maid:give(Fx.shake(ctx.root, 3, 1.6 * ctx.speed, false))
	ctx.wait(0.4)
	wobble(ctx, 0.6, 6, 2.2)
	crack(ctx, 1, c, 0.6)
	wobble(ctx, 0.5, 9, 3)
	crack(ctx, 2, c, 0.85)

	-- Zeitlupe: Speed-Linien, Kamera fährt ans Ei heran
	Gui.playSound("whoosh", 0.9, 0.8)
	ctx.setTimeScale(0.25)
	local lines = ctx.maid:give(sprite(ctx.fxFront, "warp", {
		size = 1.9,
		color = Gui.lighten(c, 0.4),
		transparency = 0.35,
		speed = ctx.speed,
		first = 6,
		last = 11,
		loop = true,
	}))
	ctx.tween(ctx.holderScale, 1.7, { Scale = 1.3 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	-- der letzte grosse Riss wächst in Zeitlupe
	crack(ctx, 3, c, 1, 0.38)
	wobble(ctx, 1.7, 4, 1.5)
	ctx.setTimeScale(1)
	lines:Destroy()

	-- Aufbau, Brüllen und Schlüpfen
	anticipate(ctx, tierOf(ctx), c)
	Gui.playSound("legendaryRoar", 1)
	if egg then
		egg.Position = UDim2.fromScale(0.5, 0.5)
	end
	hatch(ctx, c, { burst = "ring", burstSize = 1.6, burstColor = c, flash = 1, wave = 2.4, shake = 16, zoomFrom = 2.2, antic = 0 })
	local fxFront = ctx.fxFront
	task.delay(0.15 * ctx.speed, function()
		if fxFront.Parent then
			Fx.shockwave(fxFront, Gui.lighten(c, 0.4), 0.8 * ctx.speed, 1.8)
		end
	end)
	delayedTitle(ctx)
	Fx.emit(ctx.fxFront, {
		count = 40,
		color = function()
			return Gui.lighten(c, rng:NextNumber(0, 0.6))
		end,
		area = { 0.48, 0.45, 0.52, 0.55 },
		speed = { 0.4, 1.1 },
		life = { 0.6, 1.3 },
		size = { 0.008, 0.02 },
		gravity = Vector2.new(0, 0.6),
		shape = "diamond",
	})
	ctx.wait(0.5)
	pcall(task.cancel, goldRain)
	ctx.tween(beam, 0.6, { ImageTransparency = 1 })
	ctx.tween(rays, 0.6, { Size = UDim2.fromScale(1.4, 1.4) })
	dim(ctx, BASE_DIM - 0.1, 0.6)
	ctx.wait(0.9)
end

---------------------------------------------------------------------------
-- 6 Mythisch: Himmel rot, Meteor ins Ei, Dino steigt aus dem Krater
---------------------------------------------------------------------------
local function showMythic(ctx: any)
	local c = color(ctx)
	-- 11.12.2026 (Wunsch des Nutzers): roter Himmel und Rot-Filter erst beim Aufbrechen (onOpen in hatch)
	local function openMythicSky()
		for _, child in ctx.sky:GetChildren() do
			if child:IsA("UIGradient") then
				child:Destroy()
			end
		end
		ctx.sky.BackgroundColor3 = WHITE
		Gui.gradient(ctx.sky, ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(60, 0, 0)),
			ColorSequenceKeypoint.new(0.6, Color3.fromRGB(190, 30, 15)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 110, 30)),
		}), 90)
		ctx.tween(ctx.sky, 0.4, { BackgroundTransparency = 0.05 })
	end
	dim(ctx, 0.6, 1.0)
	-- STUDIO-TEST: Farbfilter in Lighting (nur lokal) – prüfen, ob andere Systeme Lighting überschreiben
	local tint: ColorCorrectionEffect = ctx.maid:give(Gui.new("ColorCorrectionEffect", {
		Name = "DrawUIMythicSky",
		TintColor = WHITE,
		Saturation = 0,
		Parent = Lighting,
	}))
	Gui.playSound("mythicRumble", 1)
	ctx.maid:give(Fx.shake(ctx.root, 3, 2.6 * ctx.speed, false))
	local embers = ctx.maid:give(Fx.loopEmit(ctx.fxBack, 0.06, {
		count = 2,
		color = function()
			return Color3.fromRGB(255, rng:NextInteger(80, 180), 30)
		end,
		area = { 0, 0.9, 1, 1.05 },
		angle = { -100, -80 },
		speed = { 0.15, 0.4 },
		life = { 1.5, 2.6 },
		size = { 0.005, 0.012 },
		twinkle = 9,
	}))
	wobble(ctx, 1.4, 5, 5)
	crack(ctx, 1, c, 0.6)

	-- Meteor schlägt ins Ei
	local impactDone = false
	local impactAt = Vector2.new(0.5, 0.47)
	ctx.maid:give(Fx.meteor(ctx.fxFront, Vector2.new(1.08, -0.12), impactAt, 1.0 * ctx.speed, function()
		impactDone = true
	end))
	local waited = 0
	while not impactDone and waited < 3 do
		waited += task.wait()
	end
	Gui.playSound("mythicImpact", 1)
	Fx.flash(ctx.fxFront, Color3.fromRGB(255, 240, 220), 0.8 * ctx.speed, 1)
	Fx.shockwave(ctx.fxFront, Color3.fromRGB(255, 120, 40), 0.9 * ctx.speed, 2.6, impactAt)
	sprite(ctx.fxFront, "impact", { size = 0.8, color = Color3.fromRGB(255, 170, 120), speed = ctx.speed, first = 1 })
	ctx.maid:give(Fx.shake(ctx.root, 20, 0.8))
	crack(ctx, 3, c, 1)
	ctx.maid:give(sprite(ctx.holderBack, "aura", {
		size = 1.45,
		color = c,
		transparency = 0.1,
		speed = ctx.speed,
		loop = true,
	}))
	wobble(ctx, 0.5, 15, 7)

	-- Schlüpfen, Dino steigt im Bild aus dem Krater
	hatch(ctx, c, {
		burst = "ring",
		burstSize = 1.9,
		burstColor = Color3.fromRGB(255, 120, 60),
		flash = 1,
		wave = 2.2,
		shake = 18,
		zoomFrom = 1,
		rise = true,
		onOpen = function()
			openMythicSky()
			ctx.tween(tint, 0.4, { TintColor = Color3.fromRGB(255, 120, 110), Saturation = 0.2 })
		end,
	})
	-- (Krater-Balken entfernt: lag über dem Namen; Boden-Ausbruch und Landestaub kommen aus hatch)
	delayedTitle(ctx)
	Fx.emit(ctx.view.viewport, {
		count = 20,
		color = Color3.fromRGB(110, 80, 60),
		area = { 0.3, 0.85, 0.7, 0.95 },
		angle = { -130, -50 },
		speed = { 0.2, 0.5 },
		life = { 0.6, 1.1 },
		size = { 0.03, 0.07 },
		grow = 2,
		alpha = 0.6,
	})
	ctx.animate(1.4, function(alpha: number)
		ctx.view:setRise(1 - (1 - alpha) ^ 3)
	end)
	pcall(task.cancel, embers)
	ctx.tween(tint, 1.2, { TintColor = Color3.fromRGB(255, 225, 220), Saturation = 0 })
	-- Kontrast: roter Himmel tritt zurück, damit Dino und Band nicht im Rot untergehen
	ctx.tween(ctx.sky, 1.2, { BackgroundTransparency = 0.6, BackgroundColor3 = Color3.fromRGB(80, 70, 70) })
	dim(ctx, 0.12, 1.0)
	ctx.wait(1.2)
end

---------------------------------------------------------------------------
-- 7 Secret: Stille, Hyperraum-Sprung "wusch wusch wusch", Supernova
---------------------------------------------------------------------------
local function showSecret(ctx: any)
	local egg: ImageLabel? = ctx.view.eggImage
	ctx.stopMusic()
	dim(ctx, 0, 0.35)
	ctx.tween(ctx.holderScale, 0.5, { Scale = 0.8 })
	rainbowGlow(ctx)
	ctx.wait(1.1) -- Stille
	-- Ei pulsiert einmal
	crack(ctx, 1, WHITE, 0.7)
	ctx.wait(0.8)

	-- Hyperraum: Sterne rasen vorbei, drei Zoom-Stösse
	Gui.playSound("secretRise", 1)
	ctx.maid:give(sprite(ctx.fxBack, "warp", {
		size = 2,
		speed = ctx.speed,
		loop = true,
		first = 0,
		last = 12,
		loopFrom = 4,
		colorFn = function(seconds: number): Color3
			return Color3.fromHSV((seconds * 0.6) % 1, 0.35, 1)
		end,
	}))
	ctx.maid:give(Fx.shake(ctx.root, 4, 3 * ctx.speed, false))
	local scale = 0.8
	for push = 1, 3 do
		scale += 0.17
		Gui.playSound("whoosh", 1, 0.85 + push * 0.12)
		ctx.tween(ctx.holderScale, 0.22, { Scale = scale }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		Fx.flash(ctx.fxFront, rainbow(push / 3), 0.25 * ctx.speed, 0.45)
		ctx.maid:give(Fx.shake(ctx.root, 8 + push * 4, 0.25))
		crack(ctx, math.min(push + 1, 3), WHITE, 0.8 + push * 0.07)
		Fx.emit(ctx.fxFront, {
			count = 12,
			color = function()
				return rainbow(rng:NextNumber())
			end,
			area = { 0.45, 0.4, 0.55, 0.6 },
			speed = { 0.6, 1.4 },
			life = { 0.3, 0.6 },
			size = { 0.004, 0.009 },
			shape = "streak",
		})
		ctx.wait(0.7)
	end

	-- Ei lädt sich auf (Wunsch des Nutzers 11.12.2026: kein grauer Lade-Ball und kein grauer Knall mehr; das Ei
	-- selbst glüht von innen über anticipate)
	wobble(ctx, 0.6, 12, 8)
	anticipate(ctx, tierOf(ctx), WHITE)

	-- Aufbrechen: weißer Blitz und Druckwelle (die Supernova-Sheets nova_charge/nova_boom1/ring sind hier raus)
	Fx.flash(ctx.fxFront, WHITE, 0.6 * ctx.speed, 0.85)
	Fx.shockwave(ctx.fxFront, WHITE, 0.8 * ctx.speed, 2.8)
	Gui.playSound("mythicImpact", 1, 1.15)
	-- Reinzoom: der Dino rast aus der Tiefe auf die Kamera zu (hatch tweent holderScale mit Back auf 1)
	ctx.holderScale.Scale = 0.35
	-- Speed-Lines über den ganzen Bildschirm im Regenbogen, schnell, dann ausblenden
	local lines = ctx.maid:give(sprite(ctx.fxFront, "warp", {
		size = 2.6,
		speed = ctx.speed * 0.55,
		loop = true,
		first = 0,
		last = 12,
		loopFrom = 4,
		zIndex = 2,
		colorFn = function(seconds: number): Color3
			return Color3.fromHSV((seconds * 0.9) % 1, 0.4, 1)
		end,
	}))
	local linesScale: UIScale = Gui.new("UIScale", { Scale = 0.7, Parent = lines })
	ctx.tween(linesScale, 1.4, { Scale = 1.25 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	task.delay(1.0 * ctx.speed, function()
		if lines.Parent then
			ctx.tween(lines, 0.6, { ImageTransparency = 1 })
		end
	end)
	hatch(ctx, WHITE, { flash = 0, shake = 20, antic = 0 })
	-- Regenbogen-Himmel
	ctx.sky.BackgroundColor3 = WHITE
	local skyGradient: UIGradient = Gui.gradient(ctx.sky, Gui.rainbowSequence(), 45)
	ctx.tween(ctx.sky, 1.0, { BackgroundTransparency = 0.8 })
	ctx.maid:give(Fx.rays(ctx.fxBack, WHITE, 14, 30, 0.45, function(index: number, time: number): Color3
		return Color3.fromHSV((index / 14 + time * 0.3) % 1, 0.75, 1)
	end))
	local spinTime = 0
	Fx.addUpdater(function(_dt: number, sdt: number): boolean
		if skyGradient.Parent == nil then
			return false
		end
		spinTime += sdt
		skyGradient.Rotation = (45 + spinTime * 40) % 360
		return true
	end)
	delayedTitle(ctx)
	Fx.emit(ctx.fxFront, {
		count = 60,
		color = function()
			return rainbow(rng:NextNumber())
		end,
		area = { 0.48, 0.45, 0.52, 0.55 },
		speed = { 0.4, 1.3 },
		life = { 0.8, 1.6 },
		size = { 0.008, 0.022 },
		gravity = Vector2.new(0, 0.5),
		shape = "diamond",
		spin = { -200, 200 },
	})
	ctx.wait(1.6)
	dim(ctx, 0.2, 1.0)
	ctx.wait(0.8)
end

local SHOWS: { [string]: (any) -> () } = {
	Common = showCommon,
	Uncommon = showUncommon,
	Rare = showRare,
	Epic = showEpic,
	Legendary = showLegendary,
	Mythic = showMythic,
	Secret = showSecret,
}

--- Volle Ei-Show der Seltenheit (Bildmitte). Im Sequenz-Thread aufrufen.
function EggShow.play(ctx: any)
	local fn = SHOWS[ctx.card.rarity] or showCommon
	-- 11.12.2026: erst neutral, die Farbe der Seltenheit kommt beim Aufbrechen (hatch)
	local ok, err = pcall(buildStage, ctx, true)
	if not ok then
		warn(`[DrawUI] Bühne: {err}`)
	end
	fn(ctx)
end

--- Kurzes Öffnen am Platz (Raster): wackeln, knacken, Splitter, Dino.
function EggShow.quick(ctx: any)
	local c = color(ctx)
	local order = tonumber(ctx.card.rarityOrder) or 1
	wobble(ctx, 0.22, 10, 3.5)
	crack(ctx, if order >= 2 then 3 else 2, c, if order >= 2 then 0.9 else 0, 0.22)
	ctx.wait(0.24)
	hatch(ctx, c, { flash = 0, silent = true, pieces = 10, power = 2.2, pop = QUICK_POP, antic = 0.15 })
	if order >= 2 then
		Fx.flash(ctx.holderFront, c, 0.35 * ctx.speed, 0.6)
	end
	ctx.wait(0.42)
end

return EggShow
