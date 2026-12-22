--!strict
--[[
	DrawUIController/EggShow.luau – Ei-Kino (11.12.2026): Ei öffnen statt Karte aufdecken.

	14.12.2026 (3. Runde): Die Risse sind prozedural (EggCracks.luau): jedes Ei reisst anders, langsam und in Schüben.
	Jede Show läuft über eine Zeitachse (timeline) mit festen Taktschlägen und einem gemeinsamen Energie-Wert, der
	Riss-Licht, Zittern und Schein zusammen steigen lässt. Nach dem Bruch liegt nichts Deckendes mehr vor dem Dino
	(Effekte hinter ihm oder am Rand). Ab Legendär kommt der Dino erst als Silhouette vor Gegenlicht.

	Das Ei wird ohne Verkaufsständer eingerahmt. Die Kamera berücksichtigt auch Hörner, Kronen und Flügel.
	HatchLight führt zwei Lichtschweife um die Schale und färbt die Funken beim Bruch nach Seltenheit.
	Bei fehlendem oder noch ladendem Mesh springt das zweiteilige Blockmodell ein. Die Bewegungen beider
	Varianten verwenden denselben Drehpunkt wie die Risse. Reveal bestimmt das Tempo und das Überspringen.

	Die Seltenheit steht schon fest (der Server hat den Dino gespeichert, bevor das Ergebnis kommt). Die Show zeigt nur an
	und hat keinen Einfluss auf Chancen.

	EggShow.play(ctx)   volle Show (Bildmitte), im Sequenz-Thread von Reveal (darf abgebrochen werden)
	EggShow.quick(ctx)  kurzes Öffnen am Platz im Raster
	ctx wie in RarityShow (tween/wait/animate rechnen mit ctx.speed, maid räumt auf), dazu ctx.eggColor.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gui = require(script.Parent:WaitForChild("Gui") :: ModuleScript)
local Fx = require(script.Parent:WaitForChild("Fx") :: ModuleScript)
local RarityShow = require(script.Parent:WaitForChild("RarityShow") :: ModuleScript)
local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local EggCracks = require(script.Parent:WaitForChild("EggCracks") :: ModuleScript)

local EggModel = require(ReplicatedStorage.Shared.Modules.EggModel)
local DinoBuilder: any = require(ReplicatedStorage.Shared.Modules.DinoBuilder)
local HatchLight = require(script.Parent:WaitForChild("HatchLight") :: ModuleScript)
local VariantBackdrop = require(script.Parent:WaitForChild("VariantBackdrop") :: ModuleScript)
local RunService = game:GetService("RunService")
local EggShow = {}

local rng = Random.new()
local WHITE = Color3.new(1, 1, 1)
local DEFAULT_EGG = Color3.fromRGB(236, 228, 210)

-- Short, preloaded voices. A sound that loads late must not fire on the next egg.
local audio = game:GetService("SoundService")
local templates: {[string]:Sound} = {}
local cues = {
	shell = "9113959343", split = "9113959542", air = "9126283272",
	thump = "9113572282", note = "98282044698482", pop = "72264591133889",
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
--- 15.12.2026: Abzeichen "Variante" auf der Vorderseite (während der Verwandlung versteckt).
local function variantBadge(view: any): GuiObject?
	local front = view.front
	local label = if front then front:FindFirstChild("Variant") else nil
	return if label and label:IsA("GuiObject") then label else nil
end

function EggShow.variantFinish(ctx: any)
	local variant = ctx.card.variant
	if not variant or variant == "None" then return end
	-- 15.12.2026: Verwandlung nicht fertig (übersprungen, abgebrochen): Variante jetzt sofort zeigen
	local view = ctx.view
	if view.variantHidden then
		view.variantHidden = false
		if view.model then
			pcall(DinoBuilder.applyVariant, view.model, variant)
		end
		local badge = variantBadge(view)
		if badge then
			badge.Visible = true
		end
	end
	-- 19.12.2026 (Wunsch des Nutzers): krasser Hintergrund bei Rainbow, Shadow, Neon, Galaxy, egal welche Seltenheit
	pcall(VariantBackdrop.show, ctx, EggShow.sprite)
	pcall(VariantBackdrop.cell, ctx)
	if ctx.variantApplied then return end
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
	-- 15.12.2026 für die Varianten-Verwandlung (VFX umbral-flame und electrified, entfärbt)
	flame = { id = "rbxassetid://92380804743759", cols = 4, rows = 4, frames = 16, fps = 16 }, -- gray, Schatten-Flamme
	electric = { id = "rbxassetid://112796046558875", cols = 4, rows = 4, frames = 16, fps = 20 }, -- gray, Neon-Blitze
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
	return HatchLight.tint(ctx)
end

local function rainbow(offset: number): Color3
	return Color3.fromHSV((os.clock() * 0.45 + offset) % 1, 0.7, 1)
end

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
	lightGain: number?, -- 16.12.2026 (Wunsch des Nutzers): Leuchten hinter dem Hybrid-Ei 15 % stärker
	appliedSquash: number,
	tilt: number,
	kick: number,
	kickId: number,
	lift: number,
	broken: boolean,
}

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

-- Pivot in the same space as the impact points from EggCracks. Keep the
-- rounded base in contact while rocking, then pitch into the jump.
local function shellPose(egg: Egg3D): (CFrame, Vector3)
	local roll = math.rad(egg.tilt + egg.kick)
	local height = egg.size.Y
	local air = math.clamp(egg.lift / math.max(height, .001), 0, .3)
	local pitch = .48 * egg.squash - air * .65
	local yaw = .46 * roll
	local contact = height * .32 * (1 - math.cos(roll))
	local lift = Vector3.new(0, egg.lift + contact, 0)
	local tilt = CFrame.new(egg.pivot + lift) * CFrame.Angles(pitch, yaw, roll)
	local sy = 1 + egg.squash
	local sx = 1 / math.sqrt(sy)
	return tilt, Vector3.new(sx, sy, sx)
end

local function applyPose(egg: Egg3D)
	local pose, scale = shellPose(egg)
	local resize = egg.squash ~= egg.appliedSquash
	for part, home in egg.homes do
		part.CFrame = pose * CFrame.new((home.Position - egg.pivot) * scale) * home.Rotation
		if resize then part.Size = egg.sizes[part] * scale end
	end
	egg.appliedSquash = egg.squash

	-- Project a point on the front surface so the crack layer follows the
	-- exact same kick, including perspective when the egg leans forward.
	local front = egg.center - Vector3.zAxis * (egg.size.Z * .4)
	local offset = project(egg.camera, pose * ((front - egg.pivot) * scale)) - project(egg.camera, front)
	local position = UDim2.fromScale(egg.rect.x + offset.X, egg.rect.y + offset.Y)
	for _, list in { egg.cracks, egg.glows } do
		for _, label in list do
			label.Position = position
			label.Rotation = egg.tilt + egg.kick
			if resize then
				local base = egg.labelSizes[label]
				label.Size = UDim2.fromScale(base.X * scale.X, base.Y * scale.Y)
			end
		end
	end
	egg.light.Position = position
	local shadow = egg.box:FindFirstChild("Shadow")
	if shadow and shadow:IsA("ImageLabel") then
		local air = math.clamp(egg.lift / math.max(egg.size.Y * .22, .001), 0, 1)
		shadow.Position = UDim2.fromScale(egg.pivot2d.X + offset.X * .35, egg.pivot2d.Y)
		shadow.Size = UDim2.fromScale(egg.rect.w * (1.5 - .46 * air) * scale.X, egg.rect.h * (.28 - .07 * air))
		shadow.ImageTransparency = .35 + .43 * air
	end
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
function EggShow.attachOdds(view: any, eggId: string?, shell: string?): boolean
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
	-- 18.12.2026 Secret-Eier (Robux): feste Prozente je Dino aus Config/SecretEggs (ohne gekauftes Glück)
	if type(shell) == "string" and shell:sub(1, 7) == "Secret_" then
		local SecretEggs = require(config:WaitForChild("SecretEggs") :: ModuleScript) :: any
		chance = nil
		-- 21.12.2026 Weihnachts-Eier (22.12.2026: auch das der Drachenwelt): feste Prozente aus Config/Christmas
		if shell == "Secret_Christmas" or shell == "Secret_ChristmasDragon" then
			local world = if shell == "Secret_ChristmasDragon" then "dragon" else "dino"
			for _, entry in (require(config:WaitForChild("Christmas") :: ModuleScript) :: any).eggFor(world).dinos do
				if entry.id == view.card.dinoId then
					chance = entry.percent / 100
				end
			end
		end
		for _, entry in SecretEggs.odds("Secret_" .. shell:sub(8), 1) or {} do
			-- 21.12.2026: in der Drachenwelt gekauft = Drache mit der Chance seiner Dino-Art
			if entry.dinoId == (require(config:WaitForChild("Dragons") :: ModuleScript) :: any).sourceOf(view.card.dinoId) then
				chance = entry.percent / 100
			end
		end
	end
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
			then `<font color="#FFE42A">NEW!</font>  ·  {text}` else text
	else
		label.Text = `{label.Text}  ·  {text}`
	end
	return true
end

function EggShow.attachEgg(view: any, eggId: string?, useFallback: boolean?, shell: string?): boolean
	if view.egg3d ~= nil or eggId == nil or view.back == nil then
		return false
	end
	local folder = ReplicatedStorage:FindFirstChild("EggModels")
	local template = folder and folder:FindFirstChild(eggId)
	-- 19.12.2026 (Wunsch des Nutzers): Drachen-Arena, shell "Drache_<Modell>" = eigenes Modell im gleichen Ordner
	if folder and type(shell) == "string" and shell:sub(1, 7) == "Drache_" then
		template = folder:FindFirstChild(shell) or template
	end
	-- 16.12.2026 (Wunsch des Nutzers): Pass-Hybrid-Ei (shell "Hybrid") mit eigener Schale, sonst das echte Ei
	local passModel: Model? = nil
	if shell == "Hybrid" then
		local okPass, built = pcall(EggModel.buildPassEgg, shell, nil, true)
		passModel = if okPass then built else nil
	elseif type(shell) == "string" and shell:sub(1, 7) == "Secret_" then
		-- 18.12.2026 Secret-Eier (Robux): eigenes Modell (Shared/Modules/SecretEgg, statisch)
		local okSecret, built = pcall(function()
			local SecretEgg = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("SecretEgg") :: ModuleScript) :: any
			return SecretEgg.build(true, shell:sub(8))
		end)
		passModel = if okSecret then built else nil
	end
	local model = if passModel then passModel
		elseif not useFallback and template and template:IsA("Model")
		then template:Clone() else EggModel.build(eggId)
	model:PivotTo(CFrame.identity)
	local shellRoles: {[string]: boolean} = { Shade=true, Mid=true, Shell=true, Light=true, Tip=true }
	local group: { BasePart }, shell: { BasePart } = {}, {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			if EggModel.isDisplayPart(descendant.Name) then
				descendant:Destroy() -- Display stand and static particles belong to the shop.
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
		Ambient = Color3.fromRGB(196,192,216),
		LightColor = Color3.fromRGB(255,241,212),
		LightDirection = vs.lightDirection,
		ZIndex = 5,
		Parent = box,
	})
	local camera: Camera = Gui.new("Camera", { FieldOfView = EGG_FOV, Parent = viewport })
	viewport.CurrentCamera = camera
	model.Parent = viewport

	-- Fit the actual silhouette, including crowns and horns, with space to recoil.
	-- Keep the projected fracture map registered to the shell alone.
	local groupLo, groupHi = bounds(group)
	local shellLo, shellHi = bounds(shell)
	local target = (groupLo + groupHi) / 2
	local padding = (groupHi - groupLo) * .12
	local allLo, allHi = groupLo - padding, groupHi + padding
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
	-- 16.12.2026 (Wunsch des Nutzers): Hybrid-Ei leuchtet im Hintergrund 15 % stärker (Grösse und Helligkeit)
	local lightGain = if passModel then 1.15 else nil
	if lightGain then
		light.Size = UDim2.fromScale(rectW * 2.2 * lightGain, rectH * 1.9 * lightGain)
	end
	if view.eggImage then
		view.eggImage.Visible = false
	end
	local egg: Egg3D = {
		box = box,
		viewport = viewport,
		camera = camera,
		model = model,
		group = group,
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
		lightGain = lightGain,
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

-- One spring per egg. A second knock carries the existing displacement
-- through the next impulse. The mixer remains the only writer of part poses.
local function kick(egg: Egg3D, degrees: number, speed: number)
	egg.kickId += 1
	local id, initial = egg.kickId, egg.kick
	local t = 0
	Fx.addUpdater(function(_dt: number, sdt: number): boolean
		if egg.kickId ~= id or egg.broken or egg.box.Parent == nil then return false end
		t += sdt / math.max(speed, .2)
		if t >= .5 then
			egg.kick = 0
			return false
		end
		egg.kick = (initial * math.cos(28 * t) + degrees * 1.48 * math.sin(28 * t)) * math.exp(-9 * t)
		return true
	end)
end

-- Thin plates launch from around the shell. Small splinters come from
-- the individual impact points on the moving surface. Analytic trajectories
-- keep the arcs consistent at low frame rates, fast opening and hitstop.
local function debris(egg: Egg3D, count: number, power: number, speed: number, origin: Vector3?)
	local pose, scale = shellPose(egg)
	local h = math.max(egg.size.Y, .1)
	local pieces = {}
	local phase = rng:NextNumber(0, math.pi * 2)
	for i = 1, count do
		local angle = phase + (i + rng:NextNumber(-.25, .25)) * 2 * math.pi / count
		local x, y = math.cos(angle), math.sin(angle)
		local plate = not origin and i % 3 ~= 0
		local size = h * (if origin then rng:NextNumber(.022, .055)
			elseif plate then rng:NextNumber(.105, .215) else rng:NextNumber(.045, .09))
		local part = Instance.new("Part")
		part.Name = "ShellShard"
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
		part.Material = Enum.Material.SmoothPlastic
		part.Shape = if plate or i % 2 == 1 then Enum.PartType.Wedge else Enum.PartType.Block
		part.Size = Vector3.new(.24 * size, size, size * rng:NextNumber(.65, 1.3))
		part.Color = egg.colors[rng:NextInteger(1, #egg.colors)]
		local start = origin or (egg.center + Vector3.new(x * egg.size.X * .37, y * h * .35, -egg.size.Z * .19))
		local rotation = CFrame.Angles(0, math.pi * .5 + rng:NextNumber(-.45, .45), 0) * CFrame.Angles(angle, 0, 0)
		local initial = pose * CFrame.new((start - egg.pivot) * scale) * rotation
		part.CFrame = initial
		part.Parent = egg.viewport
		local side = if x < 0 then -1 else 1
		local direction = if origin then Vector3.new(x, .36 + y * .6, -.32)
			else Vector3.new(.59 * x + .3 * side, .48 + .52 * y, rng:NextNumber(.05, .45))
		table.insert(pieces, {
			part = part, start = initial,
			velocity = direction * (h * power * rng:NextNumber(.78, 1.12)),
			spin = Vector3.new(rng:NextNumber(-9, 9), rng:NextNumber(-5, 5), side * rng:NextNumber(5, 12)),
			life = if origin then rng:NextNumber(.24, .4) else rng:NextNumber(.46, .64),
		})
	end
	local t = 0
	Fx.addUpdater(function(_dt: number, sdt: number): boolean
		if egg.viewport.Parent == nil then return false end
		t += sdt / math.max(speed, .2)
		local fall = Vector3.yAxis * (h * 5 * t * t)
		for i = #pieces, 1, -1 do
			local piece = pieces[i]
			local a = t / piece.life
			if a >= 1 then
				piece.part:Destroy()
				table.remove(pieces, i)
			else
				local spin = piece.spin * t
				piece.part.CFrame = (piece.start + piece.velocity * t - fall) * CFrame.Angles(spin.X, spin.Y, spin.Z)
				piece.part.Transparency = math.max(0, (a - .53) / .47)
			end
		end
		return #pieces > 0
	end)
end

-- Split the two-piece rig around its posed centres. Imported Blender eggs
-- have meshes grouped by colour instead of halves, so break those into
-- coloured shell plates and let the crown and decorations tumble separately.
local function breakEgg(ctx: any, egg: Egg3D, count: number, power: number)
	if egg.broken then return end
	egg.broken = true
	local box = egg.box
	box.Parent = ctx.holderBack
	box.ZIndex = 4
	for _, list in { egg.cracks, egg.glows } do
		for _, label in list do label:Destroy() end
	end
	local top, bottom = egg.model:FindFirstChild("Top"), egg.model:FindFirstChild("Bottom")
	local height = egg.size.Y
	local pose, scale = shellPose(egg)
	local centre = pose * ((egg.center - egg.pivot) * scale)
	local split = top and top:IsA("Model") and bottom and bottom:IsA("Model")
	local fragments = {}
	for _, part in egg.group do
		local origin = part.CFrame
		local upper = if split and top then part:IsDescendantOf(top) else origin.Y >= centre.Y
		if not split and (part.Name:match("^Egg_") or part.Size.Y > height * .68) then
			part.Transparency = 1
		else
			local pivot = centre + Vector3.yAxis * (if upper then .21 * height else -.21 * height)
			table.insert(fragments, { part = part, pivot = pivot, localPose = origin - pivot, upper = upper })
		end
	end
	local elapsed = 0
	local side = if egg.tilt + egg.kick < 0 then 1 else -1
	Fx.addUpdater(function(_dt: number, sdt: number): boolean
		if box.Parent == nil then return false end
		elapsed += sdt / math.max(ctx.speed, .2)
		local t = math.min(elapsed / .56, 1)
		local gravity = 2.46 * t * t
		local rise = CFrame.new(height * Vector3.new(1.36 * side * t, 2.19 * t - gravity, .12 * t))
			* CFrame.Angles(.78 * t, -.86 * t, -side * 3.45 * t)
		local drop = CFrame.new(height * Vector3.new(-1.14 * side * t, .68 * t - gravity, .26 * t))
			* CFrame.Angles(-.49 * t, .38 * t, side * 2.58 * t)
		for _, item in fragments do
			item.part.CFrame = CFrame.new(item.pivot) * (if item.upper then rise else drop) * item.localPose
		end
		egg.viewport.ImageTransparency = math.clamp((t - .52) / .48, 0, 1)
		return t < 1
	end)
	debris(egg, if split then math.ceil(count * .55) else count, power, ctx.speed)
	local shadow = box:FindFirstChild("Shadow")
	if shadow then ctx.tween(shadow, .3, { ImageTransparency = 1 }) end
	ctx.tween(egg.light, .28, { ImageTransparency = 1 })
	ctx.maid:give(box)
	task.delay(1.2 * ctx.speed, function()
		if box.Parent then box:Destroy() end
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
			egg.light.ImageTransparency = 1 - math.min(0.62 * heat * (egg.lightGain or 1), 0.95)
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
--- Weiches Radial-Licht (weiß, eingefärbt).
EggShow.RADIAL = "rbxassetid://123953802071786"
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

-- Rounded beats give even the quick grid opening a readable wind-up,
-- a strong lean, a smaller counter-swing and a final settle.
local function pulse(t: number, centre: number, width: number): number
	local u = math.clamp(1 - math.abs(t - centre) / width, 0, 1)
	return u * u * (3 - 2 * u)
end

local function stir(ctx: any, seconds: number, degrees: number)
	local side = if rng:NextNumber() < .5 then -1 else 1
	local egg = mixer(ctx)
	local image: ImageLabel? = ctx.view.eggImage
	local peak = rng:NextNumber(.29, .35)
	run(ctx, seconds, function(a: number)
		local wind = pulse(a, .115, .115)
		local tilt = side * degrees * (-.36 * wind + 1.66 * pulse(a, peak, .21)
			- .87 * pulse(a, .59, .19) + .36 * pulse(a, .82, .18))
		if egg then
			egg.ch.stirTilt = tilt
			egg.ch.stirSquash = -.075 * wind + .045 * pulse(a, peak, .18) - .032 * pulse(a, .55, .13)
		elseif image and not ctx.view.faceUp then
			image.Rotation = tilt
		end
	end)
end

local function hop(ctx: any, seconds: number, degrees: number)
	local egg = mixer(ctx)
	if egg == nil then
		stir(ctx, seconds, degrees)
		return
	end
	local ch = egg.ch
	local side = if rng:NextNumber() < .5 then -1 else 1
	run(ctx, seconds, function(alpha: number)
		local a = math.clamp((alpha - .16) / .62, 0, 1)
		local air = 4 * a * (1 - a)
		local crouch = pulse(alpha, .105, .105)
		local land = pulse(alpha, .825, .105)
		ch.hopSquash = -.135 * crouch + .085 * pulse(alpha, .24, .14) - .115 * land + .033 * pulse(alpha, .94, .06)
		ch.hopLift = air * math.min(.22, .075 + degrees * .011)
		ch.hopTilt = side * degrees * (air * (1.55 - 1.36 * a) - .39 * crouch - .47 * land)
	end)
end

--- Ein Riss wächst (läuft im Hintergrund): "hair" Haarriss, "branch" Verästelung, "seam" rund um die Bruchkante.
--- Er wächst in Schüben; jeder Schub knackt (Tonhöhe zufällig), ruckt am Ei und lässt Krümel fallen.
--- strength 0..1 = wie heftig. Rückgabe: Dauer in Sekunden.
local function crack(ctx: any, kind: string, seconds: number, strength: number?): number
	local power = strength or 1
	-- 15.12.2026 (Wunsch des Nutzers): das Knacken war viel zu leise (0,3 × 0,6 Lautstärke, nur 0,1 s) -> deutlich lauter, länger
	local loud = if ctx.spotlight then 1.3 else .9
	local egg3d: Egg3D? = mixer(ctx)
	if egg3d then
		if egg3d.broken then
			return 0
		end
		return EggCracks.grow(egg3d, kind, seconds * ctx.speed, function(force: number, x: number, y: number, z: number)
			if ctx.finalized or egg3d.broken then
				return
			end
			local f = force * power
			cue(ctx, "shell", loud * (0.55 + 0.45 * f), rng:NextNumber(0.95, 1.4) - 0.3 * f, 0.22 + 0.14 * f)
			if f > 0.5 then
				cue(ctx, "thump", loud * 0.55 * f, rng:NextNumber(0.85, 1.05), 0.26) -- dumpfer Unterton bei grossen Rissen
			end
			local side = if x < egg3d.center.X then -1 else 1
			kick(egg3d, side * (2 + 7 * f), ctx.speed)
			debris(egg3d, if f > .7 then 3 else 1, .82 + .5 * f, ctx.speed, Vector3.new(x, y, z))
		end)
	end
	-- altes Ei-Bild: nächste der 3 Riss-Stufen
	local stage = math.min((ctx.crackStage or 0) + 1, 3)
	ctx.crackStage = stage
	local egg: ImageLabel? = ctx.view.eggImage
	setStage(ctx, stage)
	cue(ctx, "shell", loud, .87 + stage * .19, .3)
	if stage >= 2 then
		cue(ctx, "thump", loud * 0.5, .9, .26)
	end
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

--- 15.12.2026 (Wunsch des Nutzers): Leuchten in der Farbe der Seltenheit hinter dem Dino, läuft nach aussen weich aus,
--- sobald der Dino zu sehen ist (jedes Ei, auch im Raster und nach Überspringen). Gewöhnlich grau, Ungewöhnlich grün,
--- Selten blau, Episch lila, Legendär gelb, Mythisch rot, Secret wechselt die Farbe. Einmal je Platz; Reveal ruft es auch
--- im Endzustand und nach dem Umzug ins Raster auf. Atmet leicht (Grösse, Helligkeit).
local RARITY_GLOW: { [string]: Color3 } = {
	Common = Color3.fromRGB(200, 200, 206),
	Uncommon = Color3.fromRGB(80, 230, 120),
	Rare = Color3.fromRGB(45, 140, 255),
	Epic = Color3.fromRGB(175, 70, 255),
	Legendary = Color3.fromRGB(255, 214, 40),
	Mythic = Color3.fromRGB(255, 35, 50),
}
function EggShow.rarityGlow(ctx: any)
	local holderBack: Frame = ctx.holderBack
	if holderBack == nil or holderBack.Parent == nil or holderBack:FindFirstChild("RarityGlow") then
		return
	end
	local rarity = tostring(ctx.card.rarity)
	local isSecret = rarity == "Secret"
	local c = RARITY_GLOW[rarity] or RARITY_GLOW.Common
	-- 19.12.2026: Gewöhnlich mit seltener Variante leuchtet in der Farbe der Variante statt grau
	local variantTint = if rarity == "Common" then VariantBackdrop.tint(ctx.card.variant) else nil
	if variantTint then
		c = variantTint
	end
	local size = if ctx.spotlight then 1.9 else 1.45
	local rest = if rarity == "Common" then 0.32 else 0.06
	local glow = disc(holderBack, "RarityGlow", c, size * 0.6, 0.56, 1, 1)
	Gui.tween(glow, 0.35, { ImageTransparency = rest, Size = UDim2.fromScale(size, size) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		if glow.Parent == nil then
			connection:Disconnect()
			return
		end
		local t = os.clock() - started
		if isSecret then
			glow.ImageColor3 = Color3.fromHSV((os.clock() * 0.35) % 1, 0.75, 1)
		end
		if t > 0.4 then
			local s = size * (1 + 0.035 * math.sin(t * 2.2))
			glow.Size = UDim2.fromScale(s, s)
			glow.ImageTransparency = rest + 0.1 * (0.5 + 0.5 * math.sin(t * 2.2 + 1))
		end
	end)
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
		EggShow.rarityGlow(ctx)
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
			cue(ctx, "note", .31, 1.0, .45)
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
	HatchLight.burst(ctx)
	if o.reveal ~= "none" then
		EggShow.rarityGlow(ctx)
	end
	if not o.silent then
		if o.reveal ~= "none" then
			EggShow.backplate(ctx)
		end
	end
	if o.burst then
		sprite(ctx.fxBack, o.burst, { size = o.burstSize or 1, color = o.burstColor, speed = speed, zIndex = 2 })
	end
	local flashAlpha = math.min(o.flash or tier.flash, .15)
	if flashAlpha > 0 then
		HatchLight.flash(ctx, Gui.lighten(c, 0.7), 0.22 * speed, flashAlpha)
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
		ctx.maid:give(task.delay(.21 * speed, function()
			cue(ctx, "note", .23, if order >= 3 then 1.26 else 1.5, .37)
		end))
		if tier.sparkle and order >= 3 then
			ctx.maid:give(task.delay(.38 * speed, function()
				cue(ctx, "note", .2, if order >= 5 then 2 else 1.5, .46)
			end))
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
			HatchLight.flash(ctx, c, 0.3, 0.12)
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
		rays = ctx.maid:give(Fx.rays(ctx.holderBack, c, 10, 40, 0.45))
		rays.Size = UDim2.fromScale(1.2,1.2)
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
		lines = ctx.maid:give(sprite(ctx.holderFront, "warp", {
			size = 1.25,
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
	end)
	at(7.8, function() end)
	timeline(ctx, { { 0, 0 }, { 1.5, 0.2 }, { 1.9, 0.5 }, { 3.5, 0.65 }, { 4.7, 0.8 }, { 5.7, 1 } }, beats)
end

---------------------------------------------------------------------------
-- 6 Mythisch (Bruch bei 6,3 s): Grollen, Glut, Meteor schlägt ins Ei;
-- der Dino steigt als Silhouette vor hellem Glutlicht auf, dann stampft er (Funken, Ring)
---------------------------------------------------------------------------
local function showMythic(ctx: any)
	local c = color(ctx)
	local tier = tierOf(ctx)
	local embers: thread? = nil
	local glut = Color3.fromRGB(255, 190, 110)
	local beats: { { any } } = {}
	local function at(t: number, fn: () -> ())
		table.insert(beats, { t, fn })
	end
	at(0, function()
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
		HatchLight.flash(ctx, Color3.fromRGB(255, 240, 220), 0.3 * ctx.speed, 0.16)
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
	end)
	at(9.0, function() end)
	timeline(ctx, { { 0, 0.1 }, { 1.6, 0.25 }, { 2.0, 0.5 }, { 4.3, 0.7 }, { 4.5, 0.85 }, { 6.3, 1 } }, beats)
end

---------------------------------------------------------------------------
-- 7 Secret (Bruch bei 6,4 s): Stille, Regenbogen-Licht in den Rissen, Hyperraum mit 3 Zoom-Stössen;
-- nach dem Bruch rast der Dino als schimmernde Silhouette aus der Tiefe heran, schwebt, wird vom Licht enthüllt,
-- dreht sich in der Luft und schlägt ein (Regenbogen-Ring, Strahlen, Konfetti)
---------------------------------------------------------------------------
local function showSecret(ctx: any)
	-- Preserve the previous Secret sequence as a fallback if a cinematic asset is unavailable.
	local ok, played = pcall(function()
		return require(script.Parent.SecretHatch).play(ctx)
	end)
	if ok and played then
		if not ctx.skipped and not ctx.finalized then RarityShow.title(ctx) end
		return
	end
	if not ok then warn("[DrawUI] SecretHatch: " .. tostring(played)) end
	HatchLight.charge(ctx)
	local tier = tierOf(ctx)
	local view = ctx.view
	local scale = 0.8
	local beats: { { any } } = {}
	local function at(t: number, fn: () -> ())
		table.insert(beats, { t, fn })
	end
	at(0, function()
		ctx.stopMusic()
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
		ctx.maid:give(sprite(ctx.holderBack, "warp", {
			size = 1.25,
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
			HatchLight.flash(ctx, rainbow(push / 3), 0.25 * ctx.speed, 0.12)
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
		HatchLight.flash(ctx, WHITE, 0.22 * ctx.speed, 0.16)
		Gui.playSound("mythicImpact", .48, 1.15)
		local lines = ctx.maid:give(sprite(ctx.holderBack, "warp", {
			size = 1.25,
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
					local rays = ctx.maid:give(Fx.rays(ctx.holderBack, WHITE, 14, 30, 0.45, function(index: number, time: number): Color3
						return Color3.fromHSV((index / 14 + time * 0.3) % 1, 0.75, 1)
					end))
					rays.Size = UDim2.fromScale(1.3,1.3)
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
	at(9.5, function() end)
	timeline(ctx, { { 0, 0 }, { 1.1, 0.2 }, { 2.0, 0.4 }, { 3.6, 0.6 }, { 5.2, 0.75 }, { 6.4, 1 } }, beats)
end

---------------------------------------------------------------------------
-- 15.12.2026 (Wunsch des Nutzers): Varianten-Verwandlung. Der Dino schlüpft normal gefärbt und steht kurz da. Dann
-- dreht er sich immer schneller, Licht sammelt sich, ein Ring zieht sich zusammen, Blitz, Knall: er trägt die
-- Variante, mit eigenem Ausbruch je Variante und grossem Schriftzug. Überspringen: EggShow.variantFinish.
---------------------------------------------------------------------------
local RAINBOW_TEXT = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 0.75, 1)),
	ColorSequenceKeypoint.new(0.2, Color3.fromHSV(0.12, 0.75, 1)),
	ColorSequenceKeypoint.new(0.4, Color3.fromHSV(0.3, 0.75, 1)),
	ColorSequenceKeypoint.new(0.6, Color3.fromHSV(0.52, 0.75, 1)),
	ColorSequenceKeypoint.new(0.8, Color3.fromHSV(0.72, 0.75, 1)),
	ColorSequenceKeypoint.new(1, Color3.fromHSV(0.9, 0.75, 1)),
})

--- Vor der Show: Variante am Modell entfernen (nur volle Show mit Variante).
local function hideVariant(ctx: any)
	local variant = ctx.card.variant
	local view = ctx.view
	if not variant or variant == "None" or not ctx.spotlight or view.model == nil or view.setPose == nil then
		return
	end
	if not pcall(DinoBuilder.applyVariant, view.model, "None") then
		return
	end
	view.variantHidden = true
	local badge = variantBadge(view)
	if badge then
		badge.Visible = false
		ctx.maid:give(badge:GetPropertyChangedSignal("Visible"):Connect(function()
			if view.variantHidden and badge.Visible then
				badge.Visible = false
			end
		end))
	end
end

--- Ausbruch je Variante (hinter und um den Dino).
local function variantBurst(ctx: any, variant: string, vc: Color3, vcol: () -> Color3)
	local speed = ctx.speed
	local mid = Vector2.new(0.5, STAGE_CENTER_Y)
	if variant == "Gold" then
		sprite(ctx.fxBack, "nova_boom1", { size = 1.7, color = Color3.fromRGB(255, 205, 70), speed = speed, zIndex = 2 })
		sprite(ctx.fxBack, "ring", { size = 1.5, color = Color3.fromRGB(255, 225, 120), speed = speed, zIndex = 2 })
		Fx.emit(ctx.fxBack, {
			count = 44, color = function() return vc:Lerp(WHITE, rng:NextNumber() * 0.5) end,
			area = { 0.44, 0.38, 0.56, 0.56 }, angle = { -180, 0 }, speed = { 0.45, 1.2 }, life = { 0.6, 1.1 },
			size = { 0.012, 0.028 }, gravity = Vector2.new(0, 1.1), shape = "diamond", twinkle = 12, zIndex = 6,
		})
	elseif variant == "Diamond" then
		local ice = Color3.fromRGB(190, 235, 255)
		sprite(ctx.fxBack, "groundnova", { size = 0.7, position = UDim2.fromScale(0.5, STAGE_GROUND_Y), color = ice, speed = speed, zIndex = 2 })
		sprite(ctx.fxBack, "ring", { size = 1.6, color = ice, speed = speed, zIndex = 2 })
		Fx.emit(ctx.fxFront, {
			count = 30, color = function() return ice:Lerp(WHITE, rng:NextNumber()) end,
			area = { 0.25, 0.2, 0.75, 0.75 }, angle = { -180, 180 }, speed = { 0.05, 0.25 }, life = { 0.6, 1.3 },
			size = { 0.014, 0.034 }, shape = "diamond", twinkle = 14, spin = { -90, 90 }, zIndex = 6,
		})
	elseif variant == "Shadow" then
		local violet = Color3.fromRGB(160, 90, 255)
		local flame = sprite(ctx.holderBack, "flame", { size = 1.55, position = UDim2.fromScale(0.5, 0.46), color = violet, transparency = 0.05, speed = speed, loop = true, zIndex = 2 })
		ctx.maid:give(flame)
		ctx.maid:give(task.delay(2.2 * speed, function()
			if flame.Parent then
				Gui.tween(flame, 0.4, { ImageTransparency = 1 }).Completed:Connect(function() flame:Destroy() end)
			end
		end))
		sprite(ctx.fxBack, "wisps", { size = 1.6, color = Color3.fromRGB(110, 50, 200), speed = speed, zIndex = 2 })
		Fx.emit(ctx.fxBack, {
			count = 26, color = function() return Color3.fromRGB(rng:NextInteger(40, 90), 20, rng:NextInteger(80, 150)) end,
			area = { 0.3, 0.55, 0.7, 0.75 }, angle = { -150, -30 }, speed = { 0.1, 0.35 }, life = { 0.8, 1.4 },
			size = { 0.03, 0.06 }, grow = 2.2, alpha = 0.7, zIndex = 5,
		})
	elseif variant == "Neon" then
		local neon = { Color3.fromRGB(60, 255, 140), Color3.fromRGB(255, 60, 220), Color3.fromRGB(60, 220, 255) }
		for i, pos in { Vector2.new(0.3, 0.42), Vector2.new(0.7, 0.4), Vector2.new(0.5, 0.26) } do
			sprite(ctx.fxFront, "electric", { size = 0.55, position = UDim2.fromScale(pos.X, pos.Y), color = neon[i], speed = speed, zIndex = 6 })
		end
		for i, from in { Vector2.new(0, 0.1), Vector2.new(1, 0.15), Vector2.new(0.05, 0.85), Vector2.new(0.95, 0.8) } do
			Fx.lightning(ctx.fxFront, from, mid, neon[(i - 1) % 3 + 1], 0.35 * speed, 4)
		end
		Fx.emit(ctx.fxBack, {
			count = 36, color = function() return neon[rng:NextInteger(1, 3)] end,
			area = { 0.45, 0.4, 0.55, 0.55 }, angle = { -180, 180 }, speed = { 0.6, 1.4 }, life = { 0.25, 0.5 },
			size = { 0.005, 0.01 }, shape = "streak", zIndex = 6,
		})
	elseif variant == "Galaxy" then
		local deep = Color3.fromRGB(120, 80, 255)
		sprite(ctx.fxBack, "warp", { size = 1.9, color = Color3.fromRGB(150, 120, 255), speed = speed, zIndex = 2 })
		sprite(ctx.fxBack, "nova_boom1", { size = 1.6, color = deep, speed = speed, zIndex = 2 })
		local stars = { WHITE, Color3.fromRGB(255, 150, 230), Color3.fromRGB(140, 200, 255) }
		Fx.emit(ctx.fxBack, {
			count = 50, color = function() return stars[rng:NextInteger(1, 3)] end,
			area = { 0.45, 0.4, 0.55, 0.55 }, angle = { -180, 180 }, speed = { 0.2, 0.9 }, life = { 0.8, 1.6 },
			size = { 0.006, 0.018 }, shape = "diamond", twinkle = 9, zIndex = 5,
		})
	else -- Rainbow
		sprite(ctx.fxBack, "rainbow", { size = 1.8, speed = speed, zIndex = 2 })
		sprite(ctx.fxBack, "nova_boom1", { size = 1.6, colorFn = function(t: number) return rainbow(t * 0.8) end, speed = speed, zIndex = 2 })
		Fx.emit(ctx.fxFront, {
			count = 46, color = vcol,
			area = { 0.4, 0.35, 0.6, 0.5 }, angle = { -170, -10 }, speed = { 0.5, 1.2 }, life = { 0.8, 1.4 },
			size = { 0.01, 0.02 }, gravity = Vector2.new(0, 1.3), shape = "square", spin = { -360, 360 }, zIndex = 6,
		})
	end
end

--- Nach der Show: Drehen, Aufladen, Knall, Variante.
local function variantMorph(ctx: any)
	local view = ctx.view
	-- Mit Variante: Variante erscheint beim Knall. Ohne Variante (ctx.rarityMorph, nur nach Überspringen ab Episch):
	-- gleiches Drehen, Farbe und Name der Seltenheit.
	local hasVariant = view.variantHidden == true
	if (not hasVariant and not ctx.rarityMorph) or ctx.skipped or ctx.finalized or view.destroyed then
		return
	end
	ctx.morphing = true -- Reveal: ab Episch nicht überspringbar
	local variant = if hasVariant then ctx.card.variant else nil
	local def = if hasVariant then require(ReplicatedStorage.Shared.Config.Variants).get(variant) else nil
	local vc: Color3 = if def then def.color elseif hasVariant then WHITE else color(ctx)
	local isRainbow = variant == "Rainbow"
	local function vcol(): Color3
		return if isRainbow then Color3.fromHSV(rng:NextNumber(), 0.8, 1) else vc:Lerp(WHITE, rng:NextNumber() * 0.35)
	end
	local speed = ctx.speed
	local startAngle = view.angle
	-- Posen der Show (Nachfedern, Idle) anhalten; die Verwandlung bewegt den Dino selbst
	local setPose = view.setPose
	view.setPose = function() end
	ctx.maid:give(function()
		view.setPose = nil
	end)

	ctx.wait(0.15)
	if ctx.skipped or ctx.finalized or view.destroyed then return end
	-- Aufladen: immer schneller drehen (4 Umdrehungen), Ring zieht sich zusammen, Licht hinter dem Dino
	local spin = 1.2
	Gui.playSound("whoosh", 0.35, 0.8)
	focusRing(ctx, vc, spin)
	local glow = sprite(ctx.holderBack, "nova_charge", {
		size = 1.5, color = vc, colorFn = if isRainbow then function(t: number) return rainbow(t) end else nil,
		transparency = 0.1, speed = speed, loop = true, zIndex = 2,
	})
	ctx.maid:give(glow)
	local sparks = Fx.loopEmit(ctx.fxBack, 0.05, {
		count = 2, color = vcol, area = { 0.2, 0.7, 0.8, 0.85 }, angle = { -100, -80 }, speed = { 0.4, 0.9 },
		life = { 0.3, 0.6 }, size = { 0.006, 0.014 }, shape = "streak", zIndex = 5,
	})
	ctx.maid:give(sparks)
	for i = 1, 4 do
		ctx.maid:give(task.delay((0.2 + i * 0.2) * speed, function()
			cue(ctx, "air", 0.2 + i * 0.05, 0.9 + i * 0.22, 0.26)
		end))
	end
	ctx.maid:give(Fx.shake(ctx.root, 2.5, spin * speed, false))
	run(ctx, spin, function(a: number)
		setPose(view, 1 + 0.06 * math.sin(a * math.pi * 0.5), 1 + 0.07 * a, startAngle + 1440 * a * a * a)
	end)
	ctx.wait(spin)
	if ctx.skipped or ctx.finalized or view.destroyed then return end

	-- Knall: Variante an
	if glow.Parent then glow:Destroy() end
	pcall(task.cancel, sparks)
	if hasVariant then
		pcall(DinoBuilder.applyVariant, view.model, variant)
		view.variantHidden = false
	end
	local rare = (def ~= nil and (tonumber(def.order) or 1) >= 4) or (not hasVariant and (tonumber(ctx.card.rarityOrder) or 1) >= 5)
	Gui.playSound(if rare then "variantRare" else "variant", 0.55)
	cue(ctx, "thump", 0.5, 0.8, 0.3)
	cue(ctx, "note", 0.34, 2, 0.43)
	HatchLight.flash(ctx, Gui.lighten(vc, 0.65), 0.3 * speed, 0.3)
	Fx.shockwave(ctx.fxBack, vc, 0.6 * speed, 2.4, Vector2.new(0.5, STAGE_CENTER_Y))
	ctx.maid:give(Fx.shake(ctx.root, 9, 0.35))
	if hasVariant then
		local okBackdrop, errBackdrop = pcall(VariantBackdrop.show, ctx, sprite) -- 19.12.2026
		if not okBackdrop then
			warn(`[DrawUI] Varianten-Hintergrund: {errBackdrop}`)
		end
		variantBurst(ctx, variant, vc, vcol)
	else
		sprite(ctx.fxBack, "nova_boom1", { size = 1.7, color = vc, speed = speed, zIndex = 3 })
		Fx.emit(ctx.fxBack, {
			count = 26, color = vcol, area = { 0.42, 0.42, 0.58, 0.58 }, angle = { 0, 360 }, speed = { 0.5, 1.2 },
			life = { 0.4, 0.9 }, size = { 0.008, 0.018 }, shape = "streak", zIndex = 5,
		})
	end
	local badge = if hasVariant then variantBadge(view) else nil
	if badge then
		badge.Visible = true
		local scale: UIScale = (badge:FindFirstChild("PopScale") :: UIScale?) or Gui.new("UIScale", { Name = "PopScale", Parent = badge })
		scale.Scale = 0.3
		ctx.tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	local name = if def and def.displayName then def.displayName else variant
	if not hasVariant then
		local rdef = require(ReplicatedStorage.Shared.Config.Rarities).get(ctx.card.rarity)
		name = if rdef and rdef.displayName then rdef.displayName else tostring(ctx.card.rarity)
	end
	local big = Fx.bigText(ctx.fxFront, string.upper(name) .. "!", vc, 0.14, if isRainbow then RAINBOW_TEXT else nil)
	ctx.maid:give(big)
	ctx.maid:give(task.delay(1.3 * speed, function()
		if big.Parent then
			Gui.tween(big, 0.25, { TextTransparency = 1 }).Completed:Connect(function() big:Destroy() end)
		end
	end))
	-- Ausdrehen mit Federn, endet im alten Blickwinkel; dann übernimmt wieder die Show
	run(ctx, 0.7, function(a: number)
		local e = 1 - (1 - a) ^ 3
		setPose(view, 1 + 0.05 * (1 - a) * math.sin(a * 14), 1.07 - 0.07 * e, startAngle + 360 * e)
	end, function()
		view.setPose = nil
	end)
	ctx.wait(1.4)
	ctx.morphing = false
end

--- 15.12.2026: Für Reveal nach dem Überspringen des Eis (ab Episch mit Variante): Variante wieder verstecken,
--- dann EggShow.morph (Drehen, Knall, Variante).
EggShow.prepareMorph = hideVariant
EggShow.morph = variantMorph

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
	if ctx.card.dinoId == "Aureon" or ctx.card.dinoId == "Malgrath" then
		hideVariant(ctx)
		local ok, played = pcall(function()
			return require(script.Parent.GodlyHatch).play(ctx)
		end)
		if not ok then warn("[DrawUI] GodlyHatch: " .. tostring(played)) end
		if not ok or not played then showSecret(ctx) end
		if not ctx.skipped and not ctx.finalized then variantMorph(ctx) end
		return
	end
	hideVariant(ctx) -- 15.12.2026: Variante erst nach der Verwandlung
	if ctx.card.rarity ~= "Secret" then HatchLight.charge(ctx) end
	fn(ctx)
	variantMorph(ctx)
end

--- Kurzes Öffnen am Platz (Raster, etwa 1 s): regen, Haarriss, Riss um die Bruchkante, Bruch, Dino.
function EggShow.quick(ctx: any)
	HatchLight.charge(ctx)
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
		cue(ctx, "note", .17, 1 + order*.09, .28)
	end)
	at(1.03, function() end)
	timeline(ctx, { { 0, 0.2 }, { 0.6, 1 } }, beats)
end

return EggShow
