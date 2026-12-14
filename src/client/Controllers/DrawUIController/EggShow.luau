--!strict
--[[
	DrawUIController/EggShow.luau – Ei-Kino (11.12.2026): Ei öffnen statt Karte aufdecken.

	14.12.2026 (3. Runde): Die Risse sind prozedural (EggCracks.luau): jedes Ei reisst anders, langsam und in Schüben.
	Jede Show läuft über eine Zeitachse (timeline) mit festen Taktschlägen und einem gemeinsamen Energie-Wert, der
	Riss-Licht, Zittern und Schein zusammen steigen lässt. Nach dem Bruch liegt nichts Deckendes mehr vor dem Dino
	(Effekte hinter ihm oder am Rand). Ab Legendär kommt der Dino erst als Silhouette vor Gegenlicht.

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
local EggCracks = require(script.Parent:WaitForChild("EggCracks") :: ModuleScript)

local EggShow = {}

local rng = Random.new()
local WHITE = Color3.new(1, 1, 1)
local DEFAULT_EGG = Color3.fromRGB(236, 228, 210)
local BASE_DIM = .56

-- Short, preloaded voices. A sound that loads late must not fire on the next egg.
local audio = game:GetService("SoundService")
local templates: {[string]:Sound} = {}
local cues = {
	shell = "9113959343", split = "9113959542", air = "9126283272",
	thump = "9113572282", note = "135981601111209", pop = "72264591133889",
}
function EggShow.warm()
	if next(templates) then return end
	local assets: {Instance} = {}
	for id, asset in cues do
		local voice = Instance.new("Sound")
		voice.Name = "Hatch_" .. id
		voice.SoundId = "rbxassetid://" .. asset
		templates[id] = voice
		table.insert(assets,voice)
	end
	task.spawn(function()
		pcall(function() game:GetService("ContentProvider"):PreloadAsync(assets) end)
	end)
end

local function cue(ctx: any, id: string, gain: number, pitch: number, duration: number)
	if ctx.skipped or ctx.view.destroyed then return end
	local voice = templates[id]:Clone()
	local group = audio:FindFirstChild("GameSfxGroup")
	if group and group:IsA("SoundGroup") then voice.SoundGroup = group end
	voice.Volume = gain * Settings.soundVolume
	voice.PlaybackSpeed = pitch
	voice.Parent = audio
	voice:Play()
	local tail = math.min(.09, duration*.35)
	task.delay(duration-tail,function()
		if voice.Parent then Gui.tween(voice,tail,{Volume=0}) end
	end)
	game:GetService("Debris"):AddItem(voice,duration+.01)
end

-- The variant appears once in the result caption. Its colour carries into
-- a few glints behind the model, never a second title or full-screen tint.
function EggShow.variantFinish(ctx: any)
	local variant = ctx.card.variant
	if not variant or variant == "None" or ctx.variantApplied then return end
	ctx.variantApplied = true
	local def = require(ReplicatedStorage.Shared.Config.Variants).get(variant)
	local tint = if def then def.color else WHITE
	if not ctx.skipped and ctx.spotlight then
		cue(ctx, "note", .34, 2, .43)
	end
	Fx.loopEmit(ctx.holderBack,if ctx.spotlight then .18 else .56,{
		count = 1, color = function()
			return if variant == "Rainbow" then Color3.fromHSV(rng:NextNumber(),.8,1) else tint:Lerp(WHITE,.36)
		end,
		area={.12,.31,.88,.77}, speed={.015,.045}, angle={-110,-70},
		life={.42,.82}, size={.008,.024}, shape="diamond", twinkle=10,
	})
end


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

--- Risse: seit 14.12.2026 prozedural (EggCracks.luau). Die drei festen Riss-Bilder sind raus.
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
	cracks: { GuiObject }, -- Halter der prozeduralen Risse (EggCracks)
	glows: { GuiObject },
	shown: number,
	light: ImageLabel, -- Leuchten hinter dem Ei (Rand-Schein, wächst mit den Rissen)
	sizes: { [BasePart]: Vector3 },
	labelSizes: { [GuiObject]: Vector2 },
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
	local chance = odds[rarity]
	-- 14.12.2026 (Wunsch des Nutzers): mit Variante die Gesamtchance zeigen (Seltenheit × Variante). Der Server würfelt
	-- die Variante unabhängig (DrawService.rollEggCards: feste Chancen × egg.variantMultipliers × Rebirth-Traits).
	-- Die Rebirth-Traits kennt der Client hier nicht; sie machen Varianten nur häufiger.
	local variant = view.card.variant
	if type(chance) == "number" and type(variant) == "string" and variant ~= "None" then
		local Variants = require(config:WaitForChild("Variants") :: ModuleScript) :: any
		local variantChance = Variants.getProbabilities(Packs.variantMultipliers(egg, nil))[variant]
		if type(variantChance) == "number" and variantChance > 0 then
			chance *= variantChance
		end
	end
	local text = EggShow.oddsText(chance)
	local band = view.front:FindFirstChild("RarityBand")
	local label = band and band:FindFirstChild("Rarity")
	if text == nil or label == nil then
		return false
	end
	local oddsLabel = view.front:FindFirstChild("Odds")
	if oddsLabel then
		oddsLabel.Text = if view.card.isNewSpecies or view.card.isNewEntry
			then `<font color="#FFE42A">NEU!</font>  ·  {text}` else text
	else
		label.Text = `{label.Text}  ·  {text}`
	end
	return true
end

function EggShow.attachEgg(view: any, eggId: string?): boolean
	if view.egg3d ~= nil or eggId == nil or view.back == nil then
		return false
	end
	-- Use the same Blender shell as the shop. Older places may only have templates.
	-- 14.12.2026 (Wunsch des Nutzers): zuerst das fertige Ei-Modell (ReplicatedStorage/EggModels, MeshParts);
	-- das Noppen-Ei aus Shared/Modules/EggModel nur noch als Ersatz, wenn das Modell fehlt.
	local folder = ReplicatedStorage:FindFirstChild("EggModels")
	local template = folder and folder:FindFirstChild(eggId)
	local model: Model
	if template and template:IsA("Model") then
		model = template:Clone()
	else
		local builder = ReplicatedStorage.Shared.Modules:FindFirstChild("EggModel")
		if builder == nil or not builder:IsA("ModuleScript") then return false end
		model = require(builder).build(eggId)
	end
	model:PivotTo(CFrame.identity)
	local shellRoles: {[string]: boolean} = { Shade=true, Mid=true, Shell=true, Light=true, Tip=true }
	local group: { BasePart }, base: { BasePart }, shell: { BasePart } = {}, {}, {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			if isBasePart(descendant.Name) then
				table.insert(base, descendant)
			else
				table.insert(group, descendant)
				if descendant.Name:match("^Egg_") or shellRoles[descendant.Name] then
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
	camera.CFrame = CFrame.lookAt(target - forward * distance * 1.05 / (if model:FindFirstChild("Top") then 1 else 0.85), target)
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

	-- Risse: Halter über der Schale; die Linien wachsen prozedural (EggCracks), jedes Ei reisst anders
	local crackLayer: Frame = Gui.new("Frame", {
		Name = "Cracks",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(rect.x, rect.y),
		Size = UDim2.fromScale(pmax.X - pmin.X, pmax.Y - pmin.Y),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Parent = box,
	})
	local cracks: { GuiObject }, glows: { GuiObject } = { crackLayer }, {}

	local homes: { [BasePart]: CFrame } = {}
	local sizes: { [BasePart]: Vector3 } = {}
	for _, part in group do
		homes[part] = part.CFrame
		sizes[part] = part.Size
	end
	local labelSizes: { [GuiObject]: Vector2 } = {}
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
	EggCracks.attach(egg, crackLayer, camera, shell, { x0 = pmin.X, y0 = pmin.Y, w = pmax.X - pmin.X, h = pmax.Y - pmin.Y }, if model:FindFirstChild("Top") then 0 else (shellLo.Y + shellHi.Y) / 2)
	light.ImageColor3 = EggCracks.NEUTRAL
	view.egg3d = egg
	return true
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

--- Würfel aus dem Ei (Farben des Eis): fliegen nach aussen und nach hinten (weg von der Kamera, nichts fliegt vor den
--- Dino), fallen, drehen sich, blenden aus. lifeSeconds = Lebensdauer (Standard 0,6 s).
local function debris(egg: Egg3D, count: number, sizeMin: number, sizeMax: number, power: number, origin: Vector3?, spread: number?, lifeSeconds: number?)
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
		local velocity = direction.Unit * h * power * rng:NextNumber(0.6, 1.2) + Vector3.new(0, 0, h * power * rng:NextNumber(0.05, 0.5))
		part.CFrame = CFrame.new(from + offset) * CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28))
		part.Parent = egg.viewport
		table.insert(pieces, {
			part = part,
			velocity = velocity,
			spin = Vector3.new(rng:NextNumber(-9, 9), rng:NextNumber(-9, 9), rng:NextNumber(-9, 9)),
		})
	end
	local life = lifeSeconds or 0.6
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
	local top, bottom = egg.model:FindFirstChild("Top"), egg.model:FindFirstChild("Bottom")
	if top and top:IsA("Model") and bottom and bottom:IsA("Model") then
		-- Split the actual shell. Two ballistic arcs uncover the face first, then the feet.
		local height = egg.size.Y
		local originA, originB = top:GetPivot(), bottom:GetPivot()
		local elapsed = 0
		Fx.addUpdater(function(_dt: number, sdt: number): boolean
			if box.Parent == nil then return false end
			elapsed += sdt / math.max(ctx.speed, .2)
			local t = math.min(elapsed / .52, 1)
			local gravity = 2.34 * t * t
			top:PivotTo(CFrame.new(-1.12*t*height, (2.14*t-gravity)*height, -.1*t*height)
				* originA * CFrame.Angles(.4*t, -.75*t, -2.6*t))
			bottom:PivotTo(CFrame.new(.97*t*height, (.88*t-gravity)*height, .16*t*height)
				* originB * CFrame.Angles(-.34*t, .33*t, 1.83*t))
			egg.viewport.ImageTransparency = math.clamp((t-.47)/.53,0,1)
			return t < 1
		end)
		debris(egg, math.ceil(count*.55), .032, .096, power*.83)
	else
		for _, part in egg.group do part.Transparency = 1 end
		debris(egg, count, 0.07, 0.2, power)
	end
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

--- Animation ohne Warten: fn(alpha 0..1) jede Frame über `seconds` (mal ctx.speed; Zeit der Effekte, darum wirken
--- Hitstop und Zeitlupe mit). Endet still, sobald die Show vorbei ist. done() kommt nur nach vollem Durchlauf.
local function run(ctx: any, seconds: number, fn: (number) -> (), done: (() -> ())?)
	local total = math.max(seconds * ctx.speed, 0.01)
	local t = 0
	Fx.addUpdater(function(_dt: number, sdt: number): boolean
		if ctx.finalized or ctx.view.destroyed then
			return false
		end
		t += sdt
		local alpha = math.min(t / total, 1)
		fn(alpha)
		if alpha >= 1 then
			if done then
				done()
			end
			return false
		end
		return true
	end)
end

--- Mischer für die Lage des 3D-Eis: Schaukeln, Hüpfen, Aufbau und Schweben schreiben je in einen eigenen Kanal
--- (egg.ch); hier werden sie jede Frame addiert. Dazu kommt ein feines Zittern, das mit der Energie der Show
--- wächst. nil, wenn es kein 3D-Ei (mehr) gibt.
local function mixer(ctx: any): any
	local egg: any = ctx.view.egg3d
	if egg == nil or egg.broken then
		return nil
	end
	if egg.ch then
		return egg
	end
	egg.ch = { stirTilt = 0, stirSquash = 0, hopTilt = 0, hopSquash = 0, hopLift = 0, chargeTilt = 0, chargeSquash = 0, float = 0 }
	local t = 0
	Fx.addUpdater(function(_dt: number, sdt: number): boolean
		if egg.broken or egg.box.Parent == nil then
			return false
		end
		t += sdt
		local ch = egg.ch
		local energy = ctx.energy or 0
		egg.tilt = ch.stirTilt + ch.hopTilt + ch.chargeTilt + math.sin(t * 71) * energy * energy * 1.3
		egg.squash = ch.stirSquash + ch.hopSquash + ch.chargeSquash
		egg.lift = (ch.hopLift + ch.float) * egg.size.Y
		applyPose(egg)
		return true
	end)
	return egg
end

--[[
	Zeitachse einer Show (wartet bis zum letzten Taktschlag).
	beats   { { Sekunde, Funktion } }: feste Taktschläge ab Show-Start (mal ctx.speed). Jeder Schlag startet etwas und
	        kehrt sofort zurück; so verschiebt sich nichts, auch wenn ein Effekt länger braucht.
	energy  { { Sekunde, Wert 0..1 } }: gemeinsamer Energie-Wert (weich verbunden). Er steuert zusammen das Licht in den
	        Rissen (mal ctx.heatMax), den Schein hinter dem Ei und das Zittern (mixer). So steigt alles gemeinsam.
]]
local function timeline(ctx: any, energy: { { number } }, beats: { { any } })
	table.sort(beats, function(a, b)
		return a[1] < b[1]
	end)
	local speed = ctx.speed
	local started = os.clock()
	local egg: any = ctx.view.egg3d
	local live = true
	ctx.energy = energy[1][2]
	ctx.maid:give(function()
		live = false
	end)
	Fx.addUpdater(function(): boolean
		if not live or ctx.finalized then
			return false
		end
		local t = (os.clock() - started) / speed
		local value = energy[#energy][2]
		if t <= energy[1][1] then
			value = energy[1][2]
		else
			for index = 1, #energy - 1 do
				local k0, k1 = energy[index], energy[index + 1]
				if t < k1[1] then
					local a = math.clamp((t - k0[1]) / math.max(k1[1] - k0[1], 0.001), 0, 1)
					a = a * a * (3 - 2 * a)
					value = k0[2] + (k1[2] - k0[2]) * a
					break
				end
			end
		end
		ctx.energy = value
		if egg and not egg.broken then
			local heat = value * (ctx.heatMax or 1)
			EggCracks.setHeat(egg, heat)
			egg.light.ImageTransparency = 1 - 0.62 * heat
		end
		return true
	end)
	for _, beat in beats do
		local wait = started + beat[1] * speed - os.clock()
		if wait > 0 then
			task.wait(wait)
		end
		local ok, err = pcall(beat[2])
		if not ok then
			warn(`[DrawUI] Ei-Show Takt {beat[1]}: {err}`)
		end
	end
end

--- Aufbau vor dem Platzen (läuft im Hintergrund, `seconds` lang): Vibrieren wird schneller und stärker, das Ei staucht
--- sich und streckt sich am Ende, die Schale wird von innen hell, leises Zischen. Der Bruch kommt als eigener Taktschlag.
local function charge(ctx: any, tier: Tier, c: Color3, seconds: number)
	if seconds <= 0 then
		return
	end
	if tier.focus and ctx.spotlight then
		focusRing(ctx, c, seconds)
	end
	local egg = mixer(ctx)
	if egg == nil then
		-- altes Ei-Bild: nur schneller werdendes Wackeln
		local image: ImageLabel? = ctx.view.eggImage
		if image then
			run(ctx, seconds, function(a: number)
				if not ctx.view.faceUp then
					image.Rotation = math.sin(seconds * (3.5 * a + 2.25 * a * a) * math.pi * 2) * (3 + 8 * a)
				end
			end)
		end
		return
	end
	local startColors: { [BasePart]: Color3 } = {}
	for _, part in egg.group do
		startColors[part] = part.Color
	end
	local hot = Gui.lighten(c, 0.35)
	if ctx.spotlight then
		cue(ctx, "air", .26, 1.35, .32)
	end
	local ch = egg.ch
	run(ctx, seconds, function(a: number)
		-- Frequenz steigt von 3,5 auf 8 Hz (Phase = Integral der Frequenz)
		local phase = seconds * (3.5 * a + 2.25 * a * a) * math.pi * 2
		ch.chargeTilt = math.sin(phase) * (1.5 + 4.5 * a)
		ch.chargeSquash = if a < 0.7 then -tier.squash * (a / 0.7) else -tier.squash + tier.squash * 2.2 * ((a - 0.7) / 0.3)
		local k = a * a * 0.3
		for part, col in startColors do
			part.Color = col:Lerp(hot, k)
		end
	end)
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

--- Partikel beim Bruch: nur schnelle, dünne Funken vorn (in 0,1 s aus der Mitte), alles andere hinter dem Dino
--- (Konfetti-Quadrate, Glitzer gross und klein für Tiefe). Keine Wölkchen mehr (klebten am Dino).
local function impactParticles(ctx: any, c: Color3, tier: Tier)
	Fx.emit(ctx.fxFront, {
		count = math.ceil(tier.sparks * 0.6),
		color = function()
			return Gui.lighten(c, rng:NextNumber(0.4, 0.9))
		end,
		area = { 0.47, 0.44, 0.53, 0.5 },
		speed = { 1.2, 2.2 },
		life = { 0.16, 0.3 },
		size = { 0.003, 0.006 },
		shape = "streak",
	})
	local palette = { WHITE, WHITE, Color3.fromHex("FF72C8"), Color3.fromHex("72FFB1"), Color3.fromHex("5EDBFF"), Color3.fromHex("FFE45B"), c }
	Fx.emit(ctx.fxBack, {
		count = 28 + tier.glitter // 3,
		color = function() return palette[rng:NextInteger(1, #palette)] end,
		area = { .43, .42, .57, .58 }, shape = "square",
		angle = { -172, -8 }, speed = { .36, 1.05 }, gravity = Vector2.new(0, 1.26),
		spin = { -360, 360 }, size = { .008, .018 }, life = { .8, 1.55 }, fadeOut = .22, zIndex = 6,
	})
	local big = tier.glitter // 2
	Fx.emit(ctx.fxBack, {
		count = big,
		color = function()
			return Gui.lighten(c, rng:NextNumber(0.2, 0.8))
		end,
		area = { 0.42, 0.38, 0.58, 0.56 },
		speed = { 0.3, 0.8 },
		life = { 0.6, 1.2 },
		size = { 0.012, 0.022 },
		gravity = Vector2.new(0, 0.35),
		shape = "diamond",
		spin = { -240, 240 },
		twinkle = 10,
		zIndex = 6,
	})
	Fx.emit(ctx.fxBack, {
		count = tier.glitter - big,
		color = Gui.lighten(c, 0.5),
		area = { 0.4, 0.35, 0.6, 0.6 },
		speed = { 0.1, 0.35 },
		life = { 0.8, 1.6 },
		size = { 0.004, 0.008 },
		shape = "diamond",
		twinkle = 8,
		alpha = 0.6,
		zIndex = 5,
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
			cue(ctx,"note", .38, 1.5, .42)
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

--- Aufpoppen des Dinos je Seltenheit: Start-Abstand (from, grösser = kleiner; seit 14.12.2026 höchstens 3,5, damit
--- der Dino schon im ersten Zehntel gross im Bild ist), Dauer, Sprunghöhe (Anteil der Dino-Höhe), Drehungen.
local POPS = {
	{ seconds = 0.55, from = 2.6, jump = 0.18, spins = 1 },
	{ seconds = 0.6, from = 2.8, jump = 0.22, spins = 1 },
	{ seconds = 0.65, from = 3, jump = 0.28, spins = 1 },
	{ seconds = 0.75, from = 3.2, jump = 0.32, spins = 1 },
	{ seconds = 0.85, from = 3.5, jump = 0.38, spins = 1 },
	{ seconds = 0.85, from = 3.5, jump = 0.38, spins = 1 },
	{ seconds = 0.95, from = 3.5, jump = 0.42, spins = 2 },
}
local QUICK_POP = { seconds = 0.4, from = 2.5, jump = 0.12, spins = 0 }

local function backOut(x: number): number
	local c1 = 1.16
	local c3 = c1 + 1
	return 1 + c3 * (x - 1) ^ 3 + c1 * (x - 1) ^ 2
end

--- Landung des Dinos: Staub HINTER dem Dino am Boden (vorn klebte er am Bauch), Krümel zur Seite, kleiner Ruck,
--- ab Episch Brüllen.
local function landing(ctx: any, p: { spins: number }, tier: Tier?)
	local holderBack: Frame = ctx.holderBack
	if holderBack.Parent == nil then
		return
	end
	if ctx.spotlight then cue(ctx, "thump", .32, .93, .24) end
	local dust = Color3.fromRGB(215, 205, 185)
	sprite(holderBack, "slam", {
		size = (if tier then tier.slam else 0.6) * 0.75,
		position = UDim2.fromScale(0.5, 0.8),
		color = dust,
		transparency = 0.25,
		speed = ctx.speed,
		zIndex = 4,
	})
	for _, side in { -1, 1 } do
		Fx.emit(holderBack, {
			count = 4 + p.spins * 3,
			color = dust,
			area = if side < 0 then { 0.2, 0.8, 0.36, 0.85 } else { 0.64, 0.8, 0.8, 0.85 },
			angle = if side < 0 then { -175, -140 } else { -40, -5 },
			speed = { 0.15, 0.4 },
			life = { 0.3, 0.6 },
			size = { 0.018, 0.04 },
			grow = 1.8,
			alpha = 0.5,
			zIndex = 4,
		})
	end
	if tier then
		ctx.maid:give(Fx.shake(ctx.root, tier.shake * 0.3, 0.2))
		if tier.roar then
			Gui.playSound("legendaryRoar", .4, 1.08)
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
	view:setPose(1, p.from, startAngle - 56)
	local punch = if tier then math.max(.96,tier.punch) else .98
	task.spawn(function()
		local landed = false
		ctx.animate(p.seconds, function(alpha: number)
			if ctx.finalized or view.destroyed then
				return
			end
			local size = 1 / p.from + (1 - 1 / p.from) * backOut(math.min(alpha / 0.8, 1))
			local jump = if alpha < 0.75 then math.sin(alpha / 0.75 * math.pi) * math.min(.11,p.jump) else 0
			-- Swing into a three-quarter view. A second spin is reserved for Secret.
			local u = math.min(alpha / .75, 1)
			local turn = u*u*(3-2*u)
			local spin = (if p.spins >= 2 then -415 else -56) * (1-turn) + 9*math.sin(math.pi*u)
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
			local bounce = math.exp(-9 * t) * math.sin(t * 25) * 0.033
			local zoom = 1 - (1 - punch) * (1 - math.exp(-30 * t)) * math.exp(-5 * t)
			view:setPose(1 - bounce, zoom, startAngle)
		end)
		-- aktiver Idle: Dino dreht sich langsam und atmet, bis Reveal die Show beendet (danach dreht CardView weiter)
		local t = 0
		while not ctx.finalized and not view.destroyed do
			t += task.wait()
			view:setPose(1 + math.sin(t * 2.4) * 0.012, 1 + math.sin(t * 1.7) * 0.008, startAngle + math.sin(t * .83) * 12)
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
	-- Kontrast: Welt dahinter leicht abgedunkelt (nur lokal, verschwindet mit der Bühne), Vignette an den Rändern
	local grade: ColorCorrectionEffect = Gui.new("ColorCorrectionEffect", {
		Name = "DrawUIStageGrade",
		Saturation = 0,
		Brightness = 0,
		Parent = Lighting,
	})
	Gui.tween(grade, 0.5, { Saturation = .09, Brightness = -.04 })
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
	Gui.tween(vignette, 0.5, { ImageTransparency = .57 })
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
		Gui.tween(sky, 0.5, { BackgroundTransparency = .8 + .18 * config.sky })
	end
	-- Lichtkegel hinter dem Ei (atmet langsam) und Bodenschein unter dem Nest
	-- Mythisch: Licht warm-hell statt rot, damit der Dino vor dem roten Himmel absticht
	local lightColor = if order == 6 then Gui.lighten(c, 0.55) else c
	local light = radial(stage, "Light", lightColor, Vector2.new(config.light, config.light), STAGE_CENTER_Y, 0.69, 1)
	local core = radial(stage, "LightCore", Gui.lighten(c, 0.6), Vector2.new(config.light * 0.45, config.light * 0.45), STAGE_CENTER_Y, 0.61, 2)
	radial(stage, "Ground", Gui.lighten(c, 0.2), Vector2.new(1.1, 0.22), STAGE_GROUND_Y, 0.61, 2)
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
	if not neutral and order <= 3 then
		local rays = Fx.rays(stage, Gui.lighten(c,.62), math.max(config.rays,7), 9, .155)
		rays.Size = UDim2.fromScale(1.18,1.18)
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

--- Etwas bewegt sich im Ei (läuft im Hintergrund): ein Stoss von innen, dann schaukelt es gedämpft aus. Jedes Mal
--- etwas anders (Seite und Tempo zufällig).
local function stir(ctx: any, seconds: number, degrees: number)
	local side = if rng:NextNumber() < 0.5 then -1 else 1
	local hz = rng:NextNumber(1.7, 2.3)
	local egg = mixer(ctx)
	if egg == nil then
		local image: ImageLabel? = ctx.view.eggImage
		if image then
			run(ctx, seconds, function(a: number)
				if not ctx.view.faceUp then
					image.Rotation = side * degrees * math.sin(a * seconds * hz * math.pi * 2) * math.exp(-2.6 * a) * (1 - a * a)
				end
			end)
		end
		return
	end
	local ch = egg.ch
	run(ctx, seconds, function(a: number)
		local decay = math.exp(-2.6 * a) * math.min(a / 0.08, 1) * (1 - a * a)
		ch.stirTilt = side * degrees * math.sin(a * seconds * hz * math.pi * 2) * decay
		ch.stirSquash = -0.04 * math.max(0, 1 - a / 0.14)
	end)
end

--- Das Ei hüpft einmal (läuft im Hintergrund): kurz ducken, Sprung im Bogen, weiche Landung.
local function hop(ctx: any, seconds: number, degrees: number)
	local egg = mixer(ctx)
	if egg == nil then
		stir(ctx, seconds, degrees)
		return
	end
	local ch = egg.ch
	local side = if rng:NextNumber() < 0.5 then -1 else 1
	run(ctx, seconds, function(alpha: number)
		local a = math.clamp((alpha - .15) / .67, 0, 1)
		local air = 4 * a * (1 - a)
		local squash = math.max(0, 1 - math.abs(alpha - .105) / .105) + .65 * math.max(0, 1 - math.abs(alpha - .846) / .12)
		ch.hopSquash = -.09 * squash + air * .035
		ch.hopLift = air * math.min(.115, degrees * .009)
		ch.hopTilt = side * degrees * (air - .26 * squash)
	end, function()
		ch.hopSquash, ch.hopLift, ch.hopTilt = 0, 0, 0
	end)
end

--- Ein Riss wächst (läuft im Hintergrund): "hair" Haarriss, "branch" Verästelung, "seam" rund um die Bruchkante.
--- Er wächst in Schüben; jeder Schub knackt (Tonhöhe zufällig), ruckt am Ei und lässt Krümel fallen.
--- strength 0..1 = wie heftig. Rückgabe: Dauer in Sekunden.
local function crack(ctx: any, kind: string, seconds: number, strength: number?): number
	local power = strength or 1
	local loud = if ctx.spotlight then .5 else .3
	local egg3d: Egg3D? = ctx.view.egg3d
	if egg3d then
		if egg3d.broken then
			return 0
		end
		return EggCracks.grow(egg3d, kind, seconds * ctx.speed, function(force: number, x: number, y: number, z: number)
			if ctx.finalized or egg3d.broken then
				return
			end
			local f = force * power
			cue(ctx, "shell", loud * (0.4 + 0.6 * f), rng:NextNumber(0.95, 1.55) - 0.3 * f, 0.1 + 0.08 * f)
			kick(egg3d, (if rng:NextNumber() < 0.5 then -1 else 1) * (1.5 + 6.5 * f))
			debris(egg3d, if f > 0.7 then 3 else 1, 0.018, 0.04, 1.1, Vector3.new(x, y, z), 0.12, 0.5)
		end)
	end
	-- altes Ei-Bild: nächste der 3 Riss-Stufen
	local stage = math.min((ctx.crackStage or 0) + 1, 3)
	ctx.crackStage = stage
	local egg: ImageLabel? = ctx.view.eggImage
	setStage(ctx, stage)
	cue(ctx, "shell", loud, .87 + stage * .19, .145)
	if egg then
		egg.Rotation = (if rng:NextNumber() < 0.5 then -1 else 1) * rng:NextNumber(5, 10)
		ctx.tween(egg, 0.2, { Rotation = 0 }, Enum.EasingStyle.Back)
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
	return seconds
end

--- Die Farbe der Seltenheit bricht zum ersten Mal aus den Rissen: Licht wechselt von neutral auf die Farbe, kurzes
--- Aufleuchten, Schein hinter dem Ei, Funkeln, heller Ton. quiet = nur die Farbe (Raster, Secret).
local function tint(ctx: any, c: Color3, quiet: boolean?)
	local egg: any = ctx.view.egg3d
	if egg and not egg.broken then
		EggCracks.setColor(egg, c, 0.35 * ctx.speed)
		EggCracks.flare(egg, 0.6)
		egg.light.ImageColor3 = c
	else
		local glowImage: ImageLabel? = ctx.view.eggGlow
		if glowImage and not ctx.view.faceUp then
			glowImage.ImageColor3 = Gui.lighten(c, 0.2)
			glowImage.ImageTransparency = 0.25
		end
	end
	if quiet then
		return
	end
	cue(ctx, "note", .3, 1.12, .4)
	ctx.maid:give(glow(ctx.holderBack, c, 1.25, 0.4))
	Fx.emit(ctx.holderBack, {
		count = 12,
		color = Gui.lighten(c, 0.35),
		area = { 0.36, 0.34, 0.64, 0.62 },
		speed = { 0.12, 0.4 },
		life = { 0.45, 0.9 },
		size = { 0.012, 0.024 },
		shape = "diamond",
		twinkle = 9,
		alpha = 0.9,
	})
end

--- Kino-Balken oben und unten (Mythisch, Secret). Rückgabe: Funktion, die sie wieder hinausfährt.
local function letterbox(ctx: any, height: number): () -> ()
	local bars: { Frame } = {}
	for index = 1, 2 do
		local top = index == 1
		local bar: Frame = Gui.new("Frame", {
			Name = "Letterbox",
			AnchorPoint = Vector2.new(0.5, if top then 1 else 0),
			Position = UDim2.fromScale(0.5, if top then 0 else 1),
			Size = UDim2.fromScale(1.3, height + 0.15),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
			ZIndex = 40,
			Parent = ctx.fxFront,
		})
		ctx.maid:give(bar)
		ctx.tween(bar, 0.5, { Position = UDim2.fromScale(0.5, if top then height else 1 - height) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		bars[index] = bar
	end
	return function()
		for index, bar in bars do
			if bar.Parent then
				ctx.tween(bar, 0.45, { Position = UDim2.fromScale(0.5, if index == 1 then 0 else 1) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
		end
	end
end

--- Runde Lichtscheibe (weich) in einem Halter, sofort sichtbar.
local function disc(parent: GuiObject, name: string, c: Color3, size: number, y: number, transparency: number, zIndex: number): ImageLabel
	local image: ImageLabel = Gui.new("ImageLabel", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, y),
		Size = UDim2.fromScale(size, size),
		BackgroundTransparency = 1,
		Image = EggShow.RADIAL,
		ImageColor3 = c,
		ImageTransparency = transparency,
		ZIndex = zIndex,
		Parent = parent,
	})
	Gui.new("UIAspectRatioConstraint", { AspectRatio = 1, Parent = image })
	return image
end

--- Heller Schein direkt hinter dem Dino (Kontrast: dunkle Dinos heben sich von jedem Hintergrund ab). Einmal je
--- Platz; auch Reveal ruft das im Endzustand auf (Überspringen).
function EggShow.backplate(ctx: any)
	local holderBack: Frame = ctx.holderBack
	if not ctx.spotlight or holderBack.Parent == nil or holderBack:FindFirstChild("Backplate") then
		return
	end
	local plate = disc(holderBack, "Backplate", Gui.lighten(color(ctx), 0.8), 1.05, 0.56, 1, 2)
	Gui.tween(plate, 0.2, { ImageTransparency = 0.5 })
end

--- Aktiver Idle nach der Landung: der Dino wiegt sich und atmet, bis Reveal die Show beendet.
local function idle(ctx: any, startAngle: number)
	local view = ctx.view
	local t = 0
	Fx.addUpdater(function(dt: number): boolean
		if ctx.finalized or view.destroyed then
			return false
		end
		t += dt
		view:setPose(1 + math.sin(t * 2.4) * 0.012, 1 + math.sin(t * 1.7) * 0.008, startAngle + math.sin(t * .83) * 12)
		return true
	end)
end

--- Ankunft nach einer eigenen Enthüllung (Silhouette): optional kurzer Fall (drop = Höhe als Anteil), Landung mit
--- Staub hinter dem Dino, Name und Band poppen auf, Nachfedern mit Kamera-Stoss, dann Idle. onLand läuft bei der Landung.
local function arrive(ctx: any, tier: Tier, startAngle: number, drop: number?, onLand: (() -> ())?)
	local view = ctx.view
	local function settle()
		landing(ctx, { spins = 1 }, tier)
		if onLand then
			onLand()
		end
		view:popLabels()
		cue(ctx, "note", .38, 1.5, .42)
		local punch = math.max(.94, tier.punch)
		run(ctx, 0.55, function(alpha: number)
			local t = alpha * 0.55
			local bounce = math.exp(-9 * t) * math.sin(t * 25) * 0.04
			local zoom = 1 - (1 - punch) * (1 - math.exp(-30 * t)) * math.exp(-5 * t)
			view:setPose(1 - bounce, zoom, startAngle)
		end, function()
			idle(ctx, startAngle)
		end)
	end
	if drop and drop > 0 then
		run(ctx, 0.2, function(a: number)
			view:setPose(1 + drop * (1 - a * a), 1, startAngle)
		end, settle)
	else
		settle()
	end
end

--- hold   Sekunden als Silhouette; sweep Sekunden für den Lichtstreifen
--- from   Start-Abstand der Kamera (grösser = kommt aus der Tiefe); rise = steigt von unten ins Bild
--- hover  schwebt so hoch (Anteil der Dino-Höhe); rainbow = Silhouette schimmert im Regenbogen
type SilhouetteOpts = { hold: number, sweep: number, from: number?, rise: boolean?, hover: number?, rainbow: boolean? }

--- Silhouetten-Enthüllung (ab Legendär, läuft im Hintergrund): Der Dino steht sofort gross und schwarz vor hellem
--- Gegenlicht. Dann zieht ein Lichtstreifen über ihn und gibt die Farben frei. Danach done(Blickwinkel).
--- Der ViewportFrame wird dafür schwarz eingefärbt (ImageColor3); Aufräumen setzt ihn sicher zurück.
local function silhouetteIn(ctx: any, c: Color3, o: SilhouetteOpts, done: (startAngle: number) -> ())
	local view = ctx.view
	local viewport: ViewportFrame = view.viewport
	viewport.ImageColor3 = Color3.new(0, 0, 0)
	ctx.maid:give(function()
		viewport.ImageColor3 = WHITE
	end)
	view:setFaceUp(true)
	if view.setLabelsVisible then
		view:setLabelsVisible(false)
	end
	local old = ctx.holderBack:FindFirstChild("Backplate")
	if old then
		old:Destroy()
	end
	local back = disc(ctx.holderBack, "Backplate", Gui.lighten(c, 0.8), 1.3, 0.56, 0.02, 2)
	local startAngle = view.angle
	local from = o.from or 1.5
	local hover = o.hover or 0
	local rise = 1
	run(ctx, o.hold, function(a: number)
		local e = 1 - (1 - a) ^ 3
		rise = if o.rise then e else 1 + hover * math.sin(e * math.pi * 0.5)
		view:setPose(rise, from + (1 - from) * e, startAngle - 40 * (1 - e))
		if o.rainbow then
			viewport.ImageColor3 = Color3.fromHSV((a * 1.3) % 1, 0.75, 0.18 + 0.32 * a)
		end
	end, function()
		cue(ctx, "air", .3, 1.5, .3)
		local streak: Frame = Gui.new("Frame", {
			Name = "Sweep",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(-0.15, 0.56),
			Size = UDim2.fromScale(0.16, 1.15),
			Rotation = 18,
			BackgroundColor3 = Gui.lighten(c, 0.85),
			BackgroundTransparency = 0.3,
			BorderSizePixel = 0,
			ZIndex = 5,
			Parent = ctx.holderFront,
		})
		Gui.new("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Parent = streak,
		})
		ctx.maid:give(streak)
		local fromColor = viewport.ImageColor3
		run(ctx, o.sweep, function(a: number)
			streak.Position = UDim2.fromScale(-0.15 + 1.3 * a, 0.56)
			viewport.ImageColor3 = fromColor:Lerp(WHITE, a * a * (3 - 2 * a))
		end, function()
			streak:Destroy()
			viewport.ImageColor3 = WHITE
			Gui.tween(back, 0.6, { ImageTransparency = 0.5, Size = UDim2.fromScale(1.05, 1.05) })
			view:setPose(rise, 1, startAngle)
			done(startAngle)
		end)
	end)
end

--- Altes Ei-Bild (kein 3D-Modell): Riss-Leuchten im Regenbogen, solange das Ei zu sehen ist.
local function rainbowGlow(ctx: any)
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
	shake: number?,
	silent: boolean?,
	pieces: number?, -- 3D-Ei: Anzahl Würfel
	power: number?, -- 3D-Ei: Wucht der Würfel
	pop: { seconds: number, from: number, jump: number, spins: number }?, -- statt POPS[Seltenheit]
	--- "none": der Dino bleibt noch verborgen, die Show enthüllt ihn selbst (silhouetteIn, ab Legendär)
	reveal: string?,
}

--- Der Bruch (ein Taktschlag der Zeitachse; den Aufbau davor macht charge): Das Ei zerspringt, der Dino ist sofort
--- da und poppt gross auf. Alles, was deckt, liegt HINTER dem Dino (fxBack, holderBack): Ausbruch, Licht-Burst,
--- Druckwelle, Glitzer. Vorn nur ein kurzer, schwacher Blitz (höchstens 29 %, 0,22 s) und dünne Funken.
local function hatch(ctx: any, c: Color3, o: HatchOpts)
	local view = ctx.view
	local speed = ctx.speed
	local order = math.clamp(tonumber(ctx.card.rarityOrder) or 1, 1, #POPS)
	local tier = TIERS[order]
	if not o.silent then
		cue(ctx, "split", .55, 1.2, .32)
		cue(ctx, "pop", .48, .78, .24)
		if order >= 4 then cue(ctx, "thump", .42, .78, .30) end
		ctx.maid:give(task.delay(.07 * speed, function()
			cue(ctx, "note", .34, 1.0, .31)
		end))
	end
	local egg3d: Egg3D? = view.egg3d
	if egg3d then
		breakEgg(ctx, egg3d, o.pieces or (14 + order * 4), o.power or (2.6 + order * 0.25))
	else
		sprite(ctx.holderBack, "shatter", {
			size = EGG_SIZE * SHATTER_SCALE,
			color = eggColor(ctx),
			speed = speed,
			zIndex = 4,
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
		if o.reveal ~= "none" then
			EggShow.backplate(ctx)
		end
	end
	if o.burst then
		sprite(ctx.fxBack, o.burst, { size = o.burstSize or 1, color = o.burstColor, speed = speed, zIndex = 2 })
	end
	local flashAlpha = math.min(o.flash or tier.flash, .29)
	if flashAlpha > 0 then
		Fx.flash(ctx.fxFront, Gui.lighten(c, 0.7), 0.22 * speed, flashAlpha)
	end
	if tier.impactFrame and not o.silent then
		-- Licht-Burst aus dem Ei, hinter dem Dino
		local burst: ImageLabel = Gui.new("ImageLabel", {
			Name = "ImpactBurst",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, STAGE_CENTER_Y),
			Size = UDim2.fromScale(0.25, 0.25),
			BackgroundTransparency = 1,
			Image = EggShow.RADIAL,
			ImageColor3 = Gui.lighten(c, 0.6),
			ZIndex = 3,
			Parent = ctx.fxBack,
		})
		Gui.new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height, Parent = burst })
		local grow = Gui.tween(burst, 0.3 * speed, { Size = UDim2.fromScale(1.7, 1.7), ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		grow.Completed:Connect(function()
			burst:Destroy()
		end)
	end
	local wave = o.wave or tier.ring
	if wave > 0 then
		Fx.shockwave(ctx.fxBack, c, 0.55 * speed, wave, Vector2.new(0.5, STAGE_CENTER_Y))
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
	local shake = math.min(o.shake or tier.shake, 6 + order)
	if shake > 0 then
		ctx.maid:give(Fx.shake(ctx.root, shake, 0.3))
	end
	if not o.silent then
		impactParticles(ctx, c, tier)
		if tier.sparkle then
			ctx.maid:give(task.delay(.16 * speed, function() cue(ctx, "note", .28, 1.26, .30) end))
		end
	end
	ctx.tween(ctx.holderScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
	if o.reveal == "none" then
		-- die Show enthüllt den Dino gleich selbst (Silhouette); altes Ei-Bild ausblenden
		if view.back then
			view.back.Visible = false
		end
		if not o.silent then
			hitstop(tier.hitstop)
		end
		return
	end
	view:setFaceUp(true)
	-- Name und Band kurz danach (Pop mit Ton)
	revealLabels(ctx, tier, o.silent)
	if not o.silent then
		hitstop(tier.hitstop)
	end
	-- Dino: Aufpoppen mit Landung und Nachfedern
	pop(ctx, o.pop or POPS[order], tier)
end

---------------------------------------------------------------------------
-- Die 7 Shows. Jede ist eine Zeitachse (timeline): Taktschläge in Sekunden ab Start und der Energie-Verlauf.
-- Ablauf immer: Ei regt sich -> Haarriss -> Äste -> (ab Ungewöhnlich) Farbe bricht durch -> Riss rund um die
-- Bruchkante -> Aufbau -> Bruch -> Dino. Die Risse fallen bei jedem Ei anders (EggCracks), die Zeiten schwanken leicht.
---------------------------------------------------------------------------

local NEUTRAL = EggCracks.NEUTRAL

--- Kleine Zufalls-Abweichung eines Taktschlags (wirkt natürlicher; der Bruch selbst bleibt fest).
local function near(t: number): number
	return t + rng:NextNumber(-0.06, 0.06)
end

---------------------------------------------------------------------------
-- 1 Gewöhnlich (Bruch bei 2,55 s): dunkle Risse, nur ein warmer Schimmer
---------------------------------------------------------------------------
local function showCommon(ctx: any)
	local c = color(ctx)
	local tier = tierOf(ctx)
	ctx.heatMax = 0.3
	local beats: { { any } } = {}
	local function at(t: number, fn: () -> ())
		table.insert(beats, { t, fn })
	end
	at(0.1, function() stir(ctx, 0.55, 5) end)
	at(near(0.55), function() crack(ctx, "hair", 0.5, 0.6) end)
	at(1.15, function() stir(ctx, 0.5, 7) end)
	at(near(1.45), function() crack(ctx, if rng:NextNumber() < 0.3 then "hair" else "branch", 0.55, 0.8) end)
	at(2.05, function() crack(ctx, "seam", 0.42, 1) end)
	at(2.15, function() charge(ctx, tier, NEUTRAL, 0.4) end)
	at(2.55, function() hatch(ctx, c, { flash = 0.18 }) end)
	at(3.75, function() end)
	timeline(ctx, { { 0, 0 }, { 1.4, 0.3 }, { 2.55, 1 } }, beats)
end

---------------------------------------------------------------------------
-- 2 Ungewöhnlich (Bruch bei 3,0 s): grünes Licht bricht durch, Hüpfer, grüner Ausbruch mit Ring
---------------------------------------------------------------------------
local function showUncommon(ctx: any)
	local c = color(ctx)
	local tier = tierOf(ctx)
	local beats: { { any } } = {}
	local function at(t: number, fn: () -> ())
		table.insert(beats, { t, fn })
	end
	at(0.1, function() stir(ctx, 0.6, 5) end)
	at(near(0.6), function() crack(ctx, "hair", 0.5, 0.6) end)
	at(1.2, function() stir(ctx, 0.5, 7) end)
	at(near(1.55), function()
		crack(ctx, "branch", 0.6, 0.8)
		tint(ctx, c)
		cue(ctx, "pop", .24, 1.25, .14)
	end)
	at(2.15, function() hop(ctx, 0.32, 8) end)
	at(2.45, function() crack(ctx, "seam", 0.45, 1) end)
	at(2.55, function() charge(ctx, tier, c, 0.45) end)
	at(3.0, function()
		hatch(ctx, c, { burst = "burst_green", burstSize = 0.95, burstColor = Gui.lighten(c, 0.2), flash = 0.5, wave = 1.2 })
	end)
	at(4.3, function() end)
	timeline(ctx, { { 0, 0 }, { 1.5, 0.2 }, { 1.75, 0.5 }, { 2.4, 0.65 }, { 3.0, 1 } }, beats)
end

---------------------------------------------------------------------------
-- 3 Selten (Bruch bei 3,9 s): Lichtsäule von unten, 4 Risse, blauer Ausbruch, Boden-Ausbruch
---------------------------------------------------------------------------
local function showRare(ctx: any)
	local c = color(ctx)
	local tier = tierOf(ctx)
	local beam: ImageLabel? = nil
	local beats: { { any } } = {}
	local function at(t: number, fn: () -> ())
		table.insert(beats, { t, fn })
	end
	at(0, function() dim(ctx, .68, .26) end)
	at(0.1, function() stir(ctx, 0.6, 5) end)
	at(near(0.65), function() crack(ctx, "hair", 0.55, 0.6) end)
	at(1.3, function() stir(ctx, 0.5, 7) end)
	at(near(1.65), function()
		crack(ctx, "branch", 0.6, 0.8)
		tint(ctx, c)
		cue(ctx, "air", .3, .92, .4)
		beam = ctx.maid:give(sprite(ctx.fxBack, "beam", {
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
	end)
	at(2.35, function() hop(ctx, 0.32, 9) end)
	at(near(2.65), function() crack(ctx, "branch", 0.5, 0.9) end)
	at(3.1, function() crack(ctx, "seam", 0.5, 1) end)
	at(3.3, function()
		charge(ctx, tier, c, 0.6)
		ctx.maid:give(Fx.shake(ctx.holder, 3, 0.6 * ctx.speed))
	end)
	at(3.9, function()
		hatch(ctx, c, { burst = "burst_blue", burstSize = 1.15, burstColor = Gui.lighten(c, 0.35), flash = 0.7, wave = 1.4, shake = 8 })
		if beam then
			ctx.tween(beam, 0.5, { ImageTransparency = 1 })
		end
		dim(ctx, BASE_DIM, 0.5)
	end)
	at(5.3, function() end)
	timeline(ctx, { { 0, 0 }, { 1.6, 0.2 }, { 1.9, 0.5 }, { 3.1, 0.7 }, { 3.9, 1 } }, beats)
end

---------------------------------------------------------------------------
-- 4 Episch (Bruch bei 4,9 s): Bildschirm dunkel, 3 Blitze schlagen ins Ei (je ein Riss), alle VOR dem Bruch;
-- danach nur noch die Aura hinter dem Dino
---------------------------------------------------------------------------
local function showEpic(ctx: any)
	local c = color(ctx)
	local tier = tierOf(ctx)
	local beats: { { any } } = {}
	local function at(t: number, fn: () -> ())
		table.insert(beats, { t, fn })
	end
	at(0, function() dim(ctx, .55, .35) end)
	at(0.2, function() stir(ctx, 0.6, 5) end)
	at(near(0.75), function() crack(ctx, "hair", 0.55, 0.6) end)
	at(1.35, function()
		tint(ctx, c)
		ctx.maid:give(sprite(ctx.holderBack, "aura", {
			size = 1.35,
			position = UDim2.fromScale(0.5, 0.5),
			color = c,
			transparency = 0.15,
			speed = ctx.speed,
			loop = true,
		}))
	end)
	for strike = 1, 3 do
		at(0.95 + strike * 0.8, function()
			local x0 = rng:NextNumber(0.1, 0.9)
			Fx.lightning(ctx.fxFront, Vector2.new(x0, 0), Vector2.new(0.5 + rng:NextNumber(-0.04, 0.04), 0.47), c, 0.35, 4 + strike * 2)
			Fx.flash(ctx.fxFront, c, 0.3, 0.3)
			Gui.playSound("epicThunder", 0.28, 0.9 + strike * 0.05)
			ctx.maid:give(Fx.shake(ctx.root, 5 + strike * 2, 0.25))
			crack(ctx, "branch", 0.45, 0.7 + strike * 0.1)
			hop(ctx, 0.36, 6 + strike * 3)
		end)
	end
	at(4.0, function() crack(ctx, "seam", 0.5, 1) end)
	at(4.2, function() charge(ctx, tier, c, 0.7) end)
	at(4.5, function()
		-- letzter, grosser Blitz: klingt vor dem Bruch aus
		Fx.lightning(ctx.fxFront, Vector2.new(0.5, 0), Vector2.new(0.5, 0.47), Gui.lighten(c, 0.3), 0.35, 12)
		Gui.playSound("epicThunder", .38, 0.8)
	end)
	at(4.9, function()
		hatch(ctx, c, { burst = "burst_pink", burstSize = 1.35, flash = 0.95, wave = 1.8, shake = 10 })
		delayedTitle(ctx)
		dim(ctx, BASE_DIM - 0.1, 0.6)
	end)
	at(6.3, function() end)
	timeline(ctx, { { 0, 0 }, { 1.3, 0.2 }, { 1.6, 0.5 }, { 3.4, 0.75 }, { 4.9, 1 } }, beats)
end

---------------------------------------------------------------------------
-- 5 Legendär (Bruch bei 5,7 s): Ei schwebt, Gold bricht durch, kurze Zeitlupe beim letzten Riss, Brüllen;
-- der Dino erscheint als Silhouette vor Goldlicht, ein Lichtstreifen gibt die Farben frei
---------------------------------------------------------------------------
local function showLegendary(ctx: any)
	local c = color(ctx)
	local tier = tierOf(ctx)
	local rays: Frame? = nil
	local beam: ImageLabel? = nil
	local goldRain: thread? = nil
	local lines: ImageLabel? = nil
	local beats: { { any } } = {}
	local function at(t: number, fn: () -> ())
		table.insert(beats, { t, fn })
	end
	at(0, function() dim(ctx, .53, .4) end)
	at(0.1, function() stir(ctx, 0.6, 5) end)
	at(0.5, function()
		-- Ei hebt ab
		local egg = mixer(ctx)
		if egg then
			run(ctx, 1.2, function(a: number)
				egg.ch.float = 0.2 * math.sin(a * math.pi / 2)
			end)
		end
	end)
	at(near(0.85), function() crack(ctx, "hair", 0.6, 0.6) end)
	at(1.6, function()
		tint(ctx, c)
		crack(ctx, "branch", 0.6, 0.8)
		Gui.playSound("legendaryChoir", .35)
		rays = ctx.maid:give(Fx.rays(ctx.fxBack, c, 10, 40, 0.45))
		beam = ctx.maid:give(sprite(ctx.fxBack, "beam", {
			size = 1.3,
			anchor = Vector2.new(0.5, 1),
			position = UDim2.fromScale(0.5, 0.82),
			color = c,
			speed = ctx.speed,
			last = 11,
			loop = true,
			loopFrom = 6,
		}))
		goldRain = ctx.maid:give(Fx.loopEmit(ctx.fxBack, 0.08, {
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
		ctx.maid:give(Fx.shake(ctx.root, 2, 1.6 * ctx.speed, false))
	end)
	at(2.4, function() stir(ctx, 0.5, 6) end)
	at(near(2.8), function() crack(ctx, "branch", 0.55, 0.9) end)
	at(3.5, function()
		-- kurze Zeitlupe: Speed-Linien, Kamera fährt ans Ei, der Riss um die Bruchkante wächst langsam
		Gui.playSound("whoosh", 0.9, 0.8)
		ctx.setTimeScale(0.35)
		lines = ctx.maid:give(sprite(ctx.fxFront, "warp", {
			size = 1.9,
			color = Gui.lighten(c, 0.4),
			transparency = 0.35,
			speed = ctx.speed,
			first = 6,
			last = 11,
			loop = true,
		}))
		ctx.tween(ctx.holderScale, 1.2, { Scale = 1.25 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		crack(ctx, "seam", 0.36, 1)
	end)
	at(4.7, function()
		ctx.setTimeScale(1)
		if lines then
			lines:Destroy()
		end
	end)
	at(4.75, function() charge(ctx, tier, c, 0.95) end)
	at(5.25, function() Gui.playSound("legendaryRoar", .45) end)
	at(5.7, function()
		hatch(ctx, c, { burst = "ring", burstSize = 1.6, burstColor = c, flash = 1, wave = 2.4, shake = 12, reveal = "none" })
		silhouetteIn(ctx, c, { hold = 0.5, sweep = 0.3, from = 1.5 }, function(angle: number)
			arrive(ctx, tier, angle, 0.06, function()
				RarityShow.title(ctx)
				Fx.shockwave(ctx.fxBack, Gui.lighten(c, 0.4), 0.8 * ctx.speed, 1.8, Vector2.new(0.5, STAGE_GROUND_Y))
				Fx.emit(ctx.fxBack, {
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
					zIndex = 6,
				})
			end)
		end)
	end)
	at(6.6, function()
		if goldRain then
			pcall(task.cancel, goldRain)
		end
		if beam then
			ctx.tween(beam, 0.6, { ImageTransparency = 1 })
		end
		if rays then
			ctx.tween(rays, 0.6, { Size = UDim2.fromScale(1.4, 1.4) })
		end
		dim(ctx, BASE_DIM - 0.1, 0.6)
	end)
	at(7.8, function() end)
	timeline(ctx, { { 0, 0 }, { 1.5, 0.2 }, { 1.9, 0.5 }, { 3.5, 0.65 }, { 4.7, 0.8 }, { 5.7, 1 } }, beats)
end

---------------------------------------------------------------------------
-- 6 Mythisch (Bruch bei 6,3 s): Kino-Balken, Grollen, Glut, Meteor schlägt ins Ei, Himmel rot;
-- der Dino steigt als Silhouette vor hellem Glutlicht auf, dann stampft er (Funken, Ring)
---------------------------------------------------------------------------
local function showMythic(ctx: any)
	local c = color(ctx)
	local tier = tierOf(ctx)
	local closeBars = letterbox(ctx, 0.085)
	local embers: thread? = nil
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
	local filter: ColorCorrectionEffect = ctx.maid:give(Gui.new("ColorCorrectionEffect", {
		Name = "DrawUIMythicSky",
		TintColor = WHITE,
		Saturation = 0,
		Parent = Lighting,
	}))
	local glut = Color3.fromRGB(255, 190, 110)
	local beats: { { any } } = {}
	local function at(t: number, fn: () -> ())
		table.insert(beats, { t, fn })
	end
	at(0, function()
		dim(ctx, 0.6, 1.0)
		Gui.playSound("mythicRumble", .38)
		ctx.maid:give(Fx.shake(ctx.root, 3, 2.6 * ctx.speed, false))
		embers = ctx.maid:give(Fx.loopEmit(ctx.fxBack, 0.06, {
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
	end)
	at(0.3, function() stir(ctx, 0.8, 5) end)
	at(near(1.0), function() crack(ctx, "hair", 0.6, 0.6) end)
	at(1.7, function()
		tint(ctx, c)
		crack(ctx, "branch", 0.6, 0.8)
	end)
	at(2.5, function() stir(ctx, 0.5, 7) end)
	at(near(2.8), function() crack(ctx, "branch", 0.55, 0.9) end)
	at(3.3, function()
		ctx.maid:give(Fx.meteor(ctx.fxFront, Vector2.new(1.08, -0.12), Vector2.new(0.5, 0.47), 1.0 * ctx.speed))
	end)
	at(4.3, function()
		-- Einschlag (vor dem Bruch): Blitz, Ring, Impact-Bild, grosser Riss
		Gui.playSound("mythicImpact", .48)
		Fx.flash(ctx.fxFront, Color3.fromRGB(255, 240, 220), 0.3 * ctx.speed, 0.6)
		Fx.shockwave(ctx.fxFront, Color3.fromRGB(255, 120, 40), 0.9 * ctx.speed, 2.6, Vector2.new(0.5, 0.47))
		sprite(ctx.fxFront, "impact", { size = 0.8, color = Color3.fromRGB(255, 170, 120), speed = ctx.speed, first = 1 })
		ctx.maid:give(Fx.shake(ctx.root, 14, 0.8))
		crack(ctx, "branch", 0.4, 1)
		crack(ctx, "seam", 0.6, 1)
		hop(ctx, 0.45, 14)
		ctx.maid:give(sprite(ctx.holderBack, "aura", {
			size = 1.45,
			color = c,
			transparency = 0.1,
			speed = ctx.speed,
			loop = true,
		}))
	end)
	at(5.3, function() charge(ctx, tier, c, 1.0) end)
	at(6.3, function()
		hatch(ctx, c, {
			burst = "ring",
			burstSize = 1.9,
			burstColor = Color3.fromRGB(255, 120, 60),
			flash = 1,
			wave = 2.2,
			shake = 13,
			reveal = "none",
			onOpen = function()
				openMythicSky()
				ctx.tween(filter, 0.4, { TintColor = Color3.fromRGB(255, 120, 110), Saturation = 0.2 })
			end,
		})
		silhouetteIn(ctx, glut, { hold = 0.7, sweep = 0.3, from = 1.15, rise = true }, function(angle: number)
			-- Stampfen: kurzer Sprung, harte Landung, Funken zur Seite, Ring am Boden
			arrive(ctx, tier, angle, 0.12, function()
				RarityShow.title(ctx)
				ctx.maid:give(Fx.shake(ctx.root, 10, 0.35))
				Fx.shockwave(ctx.fxBack, Color3.fromRGB(255, 140, 50), 0.6 * ctx.speed, 1.7, Vector2.new(0.5, STAGE_GROUND_Y))
				Fx.emit(ctx.fxBack, {
					count = 26,
					color = function()
						return Color3.fromRGB(255, rng:NextInteger(120, 220), 60)
					end,
					area = { 0.36, 0.7, 0.64, 0.75 },
					angle = { -165, -15 },
					speed = { 0.5, 1.3 },
					life = { 0.3, 0.65 },
					size = { 0.004, 0.009 },
					gravity = Vector2.new(0, 1.2),
					shape = "streak",
					zIndex = 6,
				})
			end)
		end)
	end)
	at(7.7, function()
		if embers then
			pcall(task.cancel, embers)
		end
		ctx.tween(filter, 1.2, { TintColor = Color3.fromRGB(255, 225, 220), Saturation = 0 })
		-- Kontrast: roter Himmel tritt zurück, damit Dino und Band nicht im Rot untergehen
		ctx.tween(ctx.sky, 1.2, { BackgroundTransparency = 0.6, BackgroundColor3 = Color3.fromRGB(80, 70, 70) })
		dim(ctx, 0.12, 1.0)
		closeBars()
	end)
	at(9.0, function() end)
	timeline(ctx, { { 0, 0.1 }, { 1.6, 0.25 }, { 2.0, 0.5 }, { 4.3, 0.7 }, { 4.5, 0.85 }, { 6.3, 1 } }, beats)
end

---------------------------------------------------------------------------
-- 7 Secret (Bruch bei 6,4 s): Stille, Kino-Balken, Regenbogen-Licht in den Rissen, Hyperraum mit 3 Zoom-Stössen;
-- nach dem Bruch rast der Dino als schimmernde Silhouette aus der Tiefe heran, schwebt, wird vom Licht enthüllt,
-- dreht sich in der Luft und schlägt ein (Regenbogen-Ring, Strahlen, Konfetti)
---------------------------------------------------------------------------
local function showSecret(ctx: any)
	local tier = tierOf(ctx)
	local view = ctx.view
	local closeBars = letterbox(ctx, 0.1)
	local scale = 0.8
	local beats: { { any } } = {}
	local function at(t: number, fn: () -> ())
		table.insert(beats, { t, fn })
	end
	at(0, function()
		ctx.stopMusic()
		dim(ctx, 0, 0.35)
		ctx.tween(ctx.holderScale, 0.5, { Scale = 0.8 })
		stir(ctx, 0.9, 3)
	end)
	at(1.1, function()
		-- nach der Stille: ein einzelner Riss, Regenbogen-Licht
		local egg = ctx.view.egg3d
		if egg then
			EggCracks.setRainbow(egg, true)
		else
			rainbowGlow(ctx)
		end
		tint(ctx, WHITE, true)
		crack(ctx, "hair", 0.6, 1)
		cue(ctx, "note", .3, 0.8, .5)
	end)
	at(1.9, function()
		-- Hyperraum: Sterne rasen vorbei
		Gui.playSound("secretRise", .4)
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
		ctx.maid:give(Fx.shake(ctx.root, 3, 3 * ctx.speed, false))
	end)
	for push = 1, 3 do
		at(1.2 + push * 0.8, function()
			scale += 0.17
			Gui.playSound("whoosh", 1, 0.85 + push * 0.12)
			ctx.tween(ctx.holderScale, 0.22, { Scale = scale }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			Fx.flash(ctx.fxFront, rainbow(push / 3), 0.25 * ctx.speed, 0.4)
			ctx.maid:give(Fx.shake(ctx.root, 6 + push * 3, 0.25))
			crack(ctx, "branch", 0.5, 0.75 + push * 0.08)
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
		end)
	end
	at(4.4, function()
		crack(ctx, "seam", 0.6, 1)
		hop(ctx, 0.5, 12)
	end)
	at(5.2, function() charge(ctx, tier, WHITE, 1.2) end)
	at(6.4, function()
		-- Bruch: kurzer, halber Blitz (0,22 s), Ring und Speed-Linien HINTER dem Dino
		Fx.flash(ctx.fxFront, WHITE, 0.22 * ctx.speed, 0.5)
		Gui.playSound("mythicImpact", .48, 1.15)
		local lines = ctx.maid:give(sprite(ctx.fxBack, "warp", {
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
		task.delay(1.6 * ctx.speed, function()
			if lines.Parent then
				ctx.tween(lines, 0.6, { ImageTransparency = 1 })
			end
		end)
		hatch(ctx, WHITE, { flash = 0, wave = 2.8, shake = 13, reveal = "none" })
		-- Regenbogen-Himmel
		ctx.sky.BackgroundColor3 = WHITE
		local skyGradient: UIGradient = Gui.gradient(ctx.sky, Gui.rainbowSequence(), 45)
		ctx.tween(ctx.sky, 1.0, { BackgroundTransparency = 0.8 })
		local spinTime = 0
		Fx.addUpdater(function(_dt: number, sdt: number): boolean
			if skyGradient.Parent == nil then
				return false
			end
			spinTime += sdt
			skyGradient.Rotation = (45 + spinTime * 40) % 360
			return true
		end)
		silhouetteIn(ctx, WHITE, { hold = 1.0, sweep = 0.45, from = 6, hover = 0.1, rainbow = true }, function(angle: number)
			-- Drehung im Schweben, dann Einschlag
			cue(ctx, "air", .34, 1.1, .4)
			run(ctx, 0.5, function(a: number)
				local e = 1 - (1 - a) ^ 2
				view:setPose(1.1 + 0.03 * math.sin(a * math.pi), 1, angle - 360 * (1 - e))
			end, function()
				arrive(ctx, tier, angle, 0.1, function()
					RarityShow.title(ctx)
					ctx.maid:give(Fx.shake(ctx.root, 12, 0.4))
					Fx.shockwave(ctx.fxBack, WHITE, 0.8 * ctx.speed, 2.6, Vector2.new(0.5, STAGE_GROUND_Y))
					ctx.maid:give(Fx.rays(ctx.fxBack, WHITE, 14, 30, 0.45, function(index: number, time: number): Color3
						return Color3.fromHSV((index / 14 + time * 0.3) % 1, 0.75, 1)
					end))
					Fx.emit(ctx.fxBack, {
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
						zIndex = 6,
					})
				end)
			end)
		end)
	end)
	at(8.7, function()
		dim(ctx, 0.2, 0.8)
		closeBars()
	end)
	at(9.5, function() end)
	timeline(ctx, { { 0, 0 }, { 1.1, 0.2 }, { 2.0, 0.4 }, { 3.6, 0.6 }, { 5.2, 0.75 }, { 6.4, 1 } }, beats)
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

--- Kurzes Öffnen am Platz (Raster, etwa 1 s): regen, Haarriss, Riss um die Bruchkante, Bruch, Dino.
function EggShow.quick(ctx: any)
	local c = color(ctx)
	local order = tonumber(ctx.card.rarityOrder) or 1
	ctx.heatMax = if order >= 2 then 0.9 else 0.3
	local beats: { { any } } = {}
	local function at(t: number, fn: () -> ())
		table.insert(beats, { t, fn })
	end
	at(0, function() stir(ctx, 0.3, 8) end)
	at(0.08, function() crack(ctx, "hair", 0.22, 0.5) end)
	at(0.3, function()
		if order >= 2 then
			tint(ctx, c, true)
		end
		crack(ctx, "seam", 0.24, 0.7)
	end)
	at(0.6, function()
		hatch(ctx, c, { flash = 0, wave = 0, silent = true, pieces = 10, power = 2.2, pop = QUICK_POP })
		if order >= 2 then
			Fx.flash(ctx.holderBack, c, 0.35 * ctx.speed, 0.6)
		end
	end)
	at(1.03, function() end)
	timeline(ctx, { { 0, 0.2 }, { 0.6, 1 } }, beats)
end

return EggShow
