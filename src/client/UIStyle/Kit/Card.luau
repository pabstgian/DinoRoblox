--!strict
--[[
	UIStyle/Kit/Card.luau – Dino-Karte mit Seltenheit, Aura und Varianten-Abzeichen.

	Karte (Theme.sizes.cardWidth × cardHeight, alles relativ, passt auch für kompakte Karten):
	  Aura      hinter der Karte (Legendär gold pulsierend, Mythisch rot, Secret Regenbogen)
	  Face      Hintergrund in Seltenheitsfarbe (Theme.cardColors), Kontur 3 px, innerer Rand in Seltenheitsfarbe
	  Rays      drehende Strahlen hinter dem Bild (Secret: Regenbogen; Index nicht gefunden: weiss)
	  Dino      ViewportFrame (DinoBuilder, "low", statisch). Variante = Tönung (ImageColor3), Rainbow läuft.
	            Silhouette = ImageColor3 schwarz + "?". Ohne 3D (Base.Settings.use3D = false): Emoji-Platzhalter.
	  Level     oben links ("Lv 12"), Variante oben rechts (Abzeichen), Werte (Schwert/Herz) unter dem Bild
	  Name, Seltenheit (in Seltenheitsfarbe; Secret Regenbogen), grüner Haken (ausgerüstet)
	  Effekte   Selten fester Glanz, Episch Glanz-Sweep, Legendär Gold-Puls, Mythisch Funken, Secret Strahlen+Glitzer
	  Hybrid    14.12.2026: Band „🧬 HYBRID“ unten am Bild und DNA-Rahmen innen (item.hybrid, sonst aus der Id)

	Leistung: Karten werden wiederverwendet (card.set(item)), 3D-Modelle kommen über eine Warteschlange mit
	Zeitbudget pro Frame (DinoBuilder hält die Vorlagen), Dauer-Effekte laufen nur für sichtbare Karten.

	    local card = Kit.card({ parent = grid, onClick = function(item) ... end })
	    card.set({ uid = "1", dinoId = "TyrannosaurusRex", name = "T-Rex", rarity = "Legendary",
	               variant = "Gold", level = 12, damage = 120, health = 450, equipped = true })
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Base = require(script.Parent.Base)
local Fx = require(script.Parent.Fx)
local Button = require(script.Parent.Button)
local Theme = require(script.Parent.Parent.Theme)
-- 12.12.2026 (Wunsch des Nutzers): Varianten-Rahmen, Schimmer und 2D-Aura auf der Karte
local VariantFrame = require(script.Parent.VariantFrame)

local Card = {}

export type Item = {
	uid: string?,
	dinoId: string?,
	name: string?,
	rarity: string?,
	variant: string?,
	level: number?,
	damage: number?,
	health: number?,
	equipped: boolean?,
	selected: boolean?,
	silhouette: boolean?,
	rays: boolean?,
	hybrid: boolean?, -- nil = aus der Dino-Id bestimmen (Config.Hybrids)
}

---------------------------------------------------------------------------
-- 3D-Bilder: Warteschlange mit Zeitbudget
---------------------------------------------------------------------------
local dinoBuilder: any = nil
local function builder(): any
	if dinoBuilder == nil then
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local modules = shared and shared:FindFirstChild("Modules")
		local module = modules and modules:FindFirstChild("DinoBuilder")
		if module and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			dinoBuilder = if ok then result else false
		else
			dinoBuilder = false
		end
	end
	return if dinoBuilder == false then nil else dinoBuilder
end

type Job = { viewport: ViewportFrame, token: number, dinoId: string, variant: string }
local queue: { Job } = {}
local tokens: { [ViewportFrame]: number } = setmetatable({}, { __mode = "k" }) :: any
local queueConnection: RBXScriptConnection? = nil

-- STUDIO-TEST: Blickrichtung/Abstand mit echten Modellen prüfen (Sauropoden und Raptoren ganz sichtbar)
local CAMERA_DIRECTION = Vector3.new(-0.75, 0.35, -1).Unit
local CAMERA_FOV = 30
--- 13.12.2026 (Wunsch des Nutzers: Dinos im Bild grösser): 0.9 -> 0.72, die Kamera steht näher am Dino
local CAMERA_FIT = 0.72

--- 14.12.2026 (Wunsch des Nutzers): Hybride auf einen Blick erkennbar. Band „🧬 HYBRID“ unten am Bild und ein
--- DNA-Rahmen (Cyan/Violett im Wechsel) innerhalb des Seltenheits-Rands. Seltenheit (Kartenfarbe, Innenrand, Text)
--- und Variante (Rahmen aussen, Abzeichen oben rechts) bleiben unverändert lesbar.
local HYBRID = {
	text = "🧬 HYBRID",
	colorA = Color3.fromRGB(53, 214, 232), -- Cyan
	colorB = Color3.fromRGB(155, 92, 246), -- Violett
	ringInset = 8, -- DNA-Rahmen: Abstand vom Kartenrand (px)
	ringThickness = 3,
	ringSpeed = 45, -- Grad pro Sekunde: die Streifen wandern um die Karte
	stripes = 6, -- Farbwechsel im Rahmen
	bandWidth = 80, -- Band: höchstens so breit, sonst 86 % der Bildbreite
	bandHeight = 18,
	bandDrop = 3, -- so weit ragt das Band unter das Bild
	textSize = 12, -- feste Grösse: wächst und schrumpft mit der Karte (UIScale), wie die Level-Zahl
}

--- Helix-Streifen für den DNA-Rahmen: Cyan und Violett im Wechsel.
local function hybridStripes(): ColorSequence
	local keys = {}
	local n = HYBRID.stripes * 2
	for i = 0, n do
		table.insert(keys, ColorSequenceKeypoint.new(i / n, if i % 2 == 0 then HYBRID.colorA else HYBRID.colorB))
	end
	return ColorSequence.new(keys)
end

local hybridsModule: any = nil
--- true, wenn die Id ein Hybrid ist (Config.Hybrids, erst beim ersten Bedarf geladen).
local function isHybridId(dinoId: string?): boolean
	if type(dinoId) ~= "string" then
		return false
	end
	if hybridsModule == nil then
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local config = shared and shared:FindFirstChild("Config")
		local module = config and config:FindFirstChild("Hybrids")
		if not (module and module:IsA("ModuleScript")) then
			return false -- noch nicht repliziert: beim nächsten Mal erneut versuchen
		end
		local ok, result = pcall(require, module)
		hybridsModule = if ok and type(result) == "table" then result else false
	end
	return hybridsModule ~= false and hybridsModule.isValidId(dinoId) == true
end

local function buildJob(job: Job)
	if tokens[job.viewport] ~= job.token or not job.viewport:IsDescendantOf(game) then
		return
	end
	local DB = builder()
	if DB == nil then
		return
	end
	local ok, model = pcall(DB.build, job.dinoId, {
		-- 12.12.2026 (Wunsch des Nutzers): Variante am ganzen Modell statt Bild-Tönung (vorher immer "None")
		variant = job.variant,
		scale = 1,
		detail = "low",
		animated = false,
		anchored = true,
		castShadow = false,
	})
	if not ok or typeof(model) ~= "Instance" then
		return
	end
	-- UI-Modelle nicht als Welt-Dinos markieren (Effekte wie Versteinern suchen den Tag)
	pcall(function()
		CollectionService:RemoveTag(model, DB.Settings.tag)
	end)
	local old = job.viewport:FindFirstChildOfClass("Model")
	if old then
		old:Destroy()
	end
	model:PivotTo(CFrame.new())
	model.Parent = job.viewport
	local box, size = model:GetBoundingBox()
	local radius = math.max(size.Magnitude / 2, 0.5)
	local camera = job.viewport.CurrentCamera
	if camera then
		local distance = radius / math.sin(math.rad(CAMERA_FOV / 2)) * CAMERA_FIT
		camera.CFrame = CFrame.lookAt(box.Position + CAMERA_DIRECTION * distance, box.Position)
	end
	local placeholder = job.viewport.Parent and job.viewport.Parent:FindFirstChild("Placeholder")
	if placeholder and placeholder:IsA("GuiObject") then
		placeholder.Visible = false
	end
end

local function processQueue()
	local s = Base.Settings
	local perFrame = if Base.isTouch() then s.buildsPerFrameTouch else s.buildsPerFramePc
	local started = os.clock()
	local done = 0
	while #queue > 0 and done < perFrame and os.clock() - started < s.buildBudgetSeconds do
		local job = table.remove(queue, 1)
		if job then
			buildJob(job)
			done += 1
		end
	end
	if #queue == 0 and queueConnection then
		queueConnection:Disconnect()
		queueConnection = nil
	end
end

local function requestModel(viewport: ViewportFrame, dinoId: string, variant: string)
	local token = (tokens[viewport] or 0) + 1
	tokens[viewport] = token
	table.insert(queue, { viewport = viewport, token = token, dinoId = dinoId, variant = variant })
	if queueConnection == nil then
		queueConnection = RunService.Heartbeat:Connect(processQueue)
	end
end

---------------------------------------------------------------------------
-- Bausteine
---------------------------------------------------------------------------

--- Drehende Strahlen (Balken) in `parent`. Rückgabe: Container.
function Card.rays(parent: GuiObject, rainbow: boolean, zIndex: number): Frame
	local c = Theme.card
	local container: Frame = Base.new("Frame", {
		Name = "Rays",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromScale(0.96, 0.96), -- Enden laufen transparent aus: kein Beschneiden nötig
		SizeConstraint = Enum.SizeConstraint.RelativeXX,
		ZIndex = zIndex,
	}, parent)
	for i = 1, c.raysCount do
		local bar: Frame = Base.new("Frame", {
			Name = "Ray",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.15, 1),
			Rotation = (i - 1) * 180 / c.raysCount,
			BackgroundColor3 = Theme.colors.rays,
			BackgroundTransparency = 0,
			ZIndex = zIndex,
		}, container)
		Base.gradient(bar, {
			rotation = 90,
			color = if rainbow then Theme.rainbowSequence() else nil,
			transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, c.raysTransparency),
				NumberSequenceKeypoint.new(1, 1),
			}),
		})
	end
	return container
end

export type CardHandle = {
	button: TextButton,
	set: (item: Item?) -> (),
	get: () -> Item?,
	setEquipped: (on: boolean) -> (),
	setSelected: (on: boolean) -> (),
	destroy: () -> (),
}

--- Baut eine Karte. opts: parent, size (Vector2), position, layoutOrder, onClick(item), item.
function Card.new(opts: { [string]: any }): CardHandle
	local size: Vector2 = opts.size or Vector2.new(Theme.sizes.cardWidth, Theme.sizes.cardHeight)
	local c = Theme.card
	local radius = Theme.corner.card
	local current: Item? = nil
	local stops: { () -> () } = {}

	local button: TextButton = Base.new("TextButton", {
		Name = "Card",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = opts.position,
		LayoutOrder = opts.layoutOrder or 0,
		ZIndex = 1,
		textStroke = false,
	}, opts.parent)
	button:SetAttribute("AutoClickSound", false)

	-- Aura (hinter der Karte)
	local auraOuter: Frame = Base.new("Frame", {
		Name = "AuraOuter",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, c.auraSize * 2, 1, c.auraSize * 2),
		BackgroundTransparency = 1,
		BackgroundColor3 = Theme.colors.white,
		ZIndex = 1,
		corner = radius + c.auraSize,
		Visible = false,
	}, button)
	local auraInner: Frame = Base.new("Frame", {
		Name = "AuraInner",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, c.auraSize, 1, c.auraSize),
		BackgroundTransparency = 1,
		BackgroundColor3 = Theme.colors.white,
		ZIndex = 1,
		corner = radius + c.auraSize / 2,
		Visible = false,
	}, button)

	local face: Frame = Base.new("Frame", {
		Name = "Face",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 2,
		corner = radius,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.card },
	}, button)
	local faceGradient = Base.gradient(face, Theme.cardColors("Common"))
	local inner: Frame = Base.new("Frame", {
		Name = "Inner",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -6, 1, -6),
		ZIndex = 3,
		corner = radius - 3,
	}, face)
	local innerStroke = Base.stroke(inner, { color = Theme.colors.white, thickness = c.innerStroke, transparency = 0.15 })
	-- 14.12.2026: DNA-Rahmen der Hybride, innerhalb des Seltenheits-Rands (der bleibt sichtbar)
	local hybridRing: Frame = Base.new("Frame", {
		Name = "HybridRing",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -HYBRID.ringInset * 2, 1, -HYBRID.ringInset * 2),
		ZIndex = 3,
		corner = math.max(radius - HYBRID.ringInset, 2),
		Visible = false,
	}, face)
	local hybridRingStroke = Base.stroke(hybridRing, { color = Theme.colors.white, thickness = HYBRID.ringThickness })
	local hybridRingGradient = Instance.new("UIGradient")
	hybridRingGradient.Name = "Dna"
	hybridRingGradient.Color = hybridStripes()
	hybridRingGradient.Parent = hybridRingStroke

	local gloss: Frame = Base.new("Frame", {
		Name = "Gloss",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 9,
		corner = radius,
		Visible = false,
	}, face)
	Base.gradient(gloss, {
		rotation = 45,
		transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, c.glossTransparency),
			NumberSequenceKeypoint.new(0.32, c.glossTransparency + 0.12),
			NumberSequenceKeypoint.new(0.34, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})

	-- Bild
	local imageArea: Frame = Base.new("Frame", {
		Name = "ImageArea",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.1),
		Size = UDim2.fromScale(0.86, 0.52),
		ZIndex = 4,
	}, face)
	local rays: Frame? = nil
	local placeholder: TextLabel = Base.text({
		Name = "Placeholder",
		text = "🦖",
		size = math.floor(size.Y * 0.3),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
		textStroke = false,
	}, imageArea)
	local viewport: ViewportFrame = Base.new("ViewportFrame", {
		Name = "Dino",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 200, 200),
		LightColor = Color3.fromRGB(255, 255, 255),
		LightDirection = Vector3.new(-0.4, -1, -0.6),
		ZIndex = 6,
	}, imageArea)
	local camera = Instance.new("Camera")
	camera.FieldOfView = CAMERA_FOV
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local question: TextLabel = Base.text({
		Name = "Question",
		text = "?",
		font = "title",
		size = math.floor(size.Y * 0.26),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 7,
		Visible = false,
	}, imageArea)
	-- 14.12.2026: Hybrid-Band unten am Bild (wandert bei flachen Karten mit dem Bild mit)
	local hybridBand: Frame = Base.new("Frame", {
		Name = "HybridBand",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, HYBRID.bandDrop),
		Size = UDim2.new(0.86, 0, 0, HYBRID.bandHeight),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 9,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = 2 },
		Visible = false,
	}, imageArea)
	local bandLimit = Instance.new("UISizeConstraint")
	bandLimit.MaxSize = Vector2.new(HYBRID.bandWidth, HYBRID.bandHeight)
	bandLimit.Parent = hybridBand
	local bandGradient = Instance.new("UIGradient")
	bandGradient.Color = ColorSequence.new(HYBRID.colorA, HYBRID.colorB)
	bandGradient.Parent = hybridBand
	Base.text({
		Name = "Text",
		text = HYBRID.text,
		font = "number",
		size = HYBRID.textSize,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 10,
	}, hybridBand)

	-- Ecken: Level, Variante
	local levelPill: Frame = Base.new("Frame", {
		Name = "Level",
		Position = UDim2.fromOffset(5, 5),
		Size = UDim2.fromOffset(0, 20),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 10,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = 2 },
		gradient = Theme.buttons.amber,
		pad = { l = 6, r = 6 },
	}, face)
	local levelText: TextLabel = Base.text({
		Name = "Text",
		font = "number",
		size = Theme.textSize.tiny + 1,
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		ZIndex = 11,
	}, levelPill)
	local variantBadge: Frame = Base.new("Frame", {
		Name = "Variant",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -5, 0, 5),
		Size = UDim2.fromOffset(22, 22),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 10,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = 2 },
		Visible = false,
	}, face)
	local variantText: TextLabel = Base.text({
		Name = "Symbol",
		font = "text",
		size = 14,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 11,
	}, variantBadge)

	-- Werte (Schwert / Herz)
	local stats: Frame = Base.new("Frame", {
		Name = "Stats",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.6),
		Size = UDim2.fromScale(0.92, 0.11),
		ZIndex = 10,
		list = { dir = "H", gap = 8, ha = "Center", va = "Center" },
	}, face)
	local function statGroup(icon: string, order: number): TextLabel
		local g: Frame = Base.new("Frame", {
			Name = "Stat" .. order,
			Size = UDim2.fromScale(0, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = order,
			ZIndex = 10,
			list = { dir = "H", gap = 2, va = "Center" },
		}, stats)
		Button.icon(icon, 13, g, { LayoutOrder = 1, ZIndex = 11 })
		return Base.text({
			Name = "Value",
			font = "number",
			size = Theme.textSize.tiny,
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = 2,
			ZIndex = 11,
		}, g)
	end
	local damageText = statGroup("attack", 1)
	local healthText = statGroup("hp", 2)

	local nameLabel: TextLabel = Base.text({
		Name = "DinoName",
		font = "text",
		size = Theme.textSize.small + 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.71),
		Size = UDim2.fromScale(0.92, 0.13),
		TextScaled = true,
		ZIndex = 10,
	}, face)
	local nameLimit = Instance.new("UITextSizeConstraint")
	nameLimit.MaxTextSize = Theme.textSize.small + 2
	nameLimit.MinTextSize = 9
	nameLimit.Parent = nameLabel
	local rarityLabel: TextLabel = Base.text({
		Name = "Rarity",
		font = "text",
		size = Theme.textSize.tiny + 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.84),
		Size = UDim2.fromScale(0.92, 0.11),
		ZIndex = 10,
	}, face)

	-- Haken (ausgerüstet / gewählt)
	local check: Frame = Base.new("Frame", {
		Name = "Check",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -4, 1, -4),
		Size = UDim2.fromOffset(26, 26),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 12,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = 2 },
		gradient = Theme.buttons.confirm,
		Visible = false,
	}, button)
	Base.text({ Name = "Mark", text = "✔", font = "text", size = 16, Size = UDim2.fromScale(1, 1), ZIndex = 13 }, check)

	local sweep = Fx.sweep(face, radius, 14)
	Fx.interactive(button, button, sweep)
	button.Activated:Connect(function()
		Base.sound("click")
		if opts.onClick and current then
			opts.onClick(current)
		end
	end)

	local effectLayer: Frame = Base.new("Frame", { Name = "Effects", Size = UDim2.fromScale(1, 1), ZIndex = 8 }, face)

	local function stopEffects()
		for _, stop in stops do
			stop()
		end
		table.clear(stops)
		Base.clear(effectLayer)
		auraOuter.Visible = false
		auraInner.Visible = false
		gloss.Visible = false
		local r = rays
		if r then
			r:Destroy()
			rays = nil
		end
		local rb = innerStroke:FindFirstChild("Rainbow")
		if rb then
			rb:Destroy()
		end
		local rt = rarityLabel:FindFirstChild("Rainbow")
		if rt then
			rt:Destroy()
		end
	end

	local function startEffects(item: Item)
		local style = Theme.rarity(item.rarity)
		local effect = if item.silhouette then "none" else style.effect
		if item.silhouette or item.rays then
			rays = Card.rays(face, false, 3)
		end
		if effect == "gloss" then
			gloss.Visible = true
		elseif effect == "sweep" then
			local nextAt = os.clock() + math.random() * c.sweepEvery
			table.insert(
				stops,
				Fx.animate(button, function(now)
					if now >= nextAt then
						nextAt = now + c.sweepEvery
						sweep(c.sweepEvery * 0.35)
					end
				end)
			)
		elseif effect == "goldPulse" or effect == "redSparks" or effect == "rainbow" then
			local color = if effect == "rainbow" then Theme.colors.white else style.color
			auraOuter.BackgroundColor3 = color
			auraInner.BackgroundColor3 = color
			auraOuter.Visible = true
			auraInner.Visible = true
			table.insert(stops, Fx.pulse(auraInner, "BackgroundTransparency", c.auraMin, c.auraMax, c.pulseTime))
			table.insert(stops, Fx.pulse(auraOuter, "BackgroundTransparency", c.auraMin + 0.25, 1, c.pulseTime))
			gloss.Visible = true
		end
		if effect == "redSparks" then
			local sparks: { Frame } = {}
			for _ = 1, c.sparks do
				table.insert(
					sparks,
					Base.new("Frame", {
						Name = "Spark",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Size = UDim2.fromOffset(6, 6),
						Rotation = 45,
						BackgroundColor3 = Theme.shade(style.color, 1.35),
						BackgroundTransparency = 0,
						ZIndex = 8,
					}, effectLayer)
				)
			end
			table.insert(
				stops,
				Fx.animate(button, function(now)
					for i, spark in sparks do
						local phase = ((now / c.sparkTime) + i / #sparks) % 1
						local x = 0.12 + ((i * 0.37) % 0.76)
						spark.Position = UDim2.fromScale(x + math.sin(now * 2 + i) * 0.03, 0.95 - phase * 0.85)
						spark.BackgroundTransparency = phase * phase
					end
				end)
			)
		elseif effect == "rainbow" then
			rays = Card.rays(face, true, 3)
			table.insert(stops, Fx.rainbow(innerStroke, button))
			table.insert(stops, Fx.rainbow(auraInner, button))
			local textRainbow = Instance.new("UIGradient")
			textRainbow.Name = "Rainbow"
			textRainbow.Color = Theme.rainbowSequence()
			textRainbow.Parent = rarityLabel
			local glitter: { TextLabel } = {}
			for i = 1, c.glitter do
				table.insert(
					glitter,
					Base.text({
						Name = "Glitter",
						text = "✦",
						size = 10 + (i % 3) * 3,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.12 + ((i * 0.41) % 0.78), 0.1 + ((i * 0.29) % 0.55)),
						Size = UDim2.fromOffset(16, 16),
						ZIndex = 8,
						textStroke = false,
					}, effectLayer)
				)
			end
			table.insert(
				stops,
				Fx.animate(button, function(now)
					for i, g in glitter do
						g.TextTransparency = 0.5 + 0.5 * math.sin(now * 3.2 + i * 1.7)
					end
				end)
			)
		end
		local r = rays
		if r then
			table.insert(stops, Fx.spin(r, c.raysSpeed, button))
		end
		-- 14.12.2026: DNA-Rahmen der Hybride – Streifen wandern langsam um die Karte
		if hybridRing.Visible then
			table.insert(
				stops,
				Fx.animate(button, function(now)
					hybridRingGradient.Rotation = (now * HYBRID.ringSpeed) % 360
				end)
			)
		end
		-- 12.12.2026 (Wunsch des Nutzers): Varianten-Rahmen aussen, Schimmer, 2D-Aura im Bild
		if not item.silhouette and Theme.variant(item.variant) then
			table.insert(stops, VariantFrame.apply({
				owner = button,
				card = button,
				face = face,
				image = imageArea,
				variant = item.variant,
				corner = radius,
			}))
		end
	end

	local function setEquipped(on: boolean)
		check.Visible = on
	end

	local function set(item: Item?)
		current = item
		stopEffects()
		button.Visible = item ~= nil
		if item == nil then
			return
		end
		local style = Theme.rarity(item.rarity)
		local silhouette = item.silhouette == true
		if silhouette then
			faceGradient.Color = ColorSequence.new(Theme.colors.fieldStroke, Theme.colors.field)
			innerStroke.Color = Theme.colors.fieldStroke
		else
			local colors = Theme.cardColors(item.rarity)
			faceGradient.Color = ColorSequence.new(colors.top, colors.bottom)
			innerStroke.Color = if item.rarity == "Secret" then Theme.colors.white else style.color
		end
		nameLabel.Text = if silhouette then "???" else (item.name or item.dinoId or "?")
		rarityLabel.Text = style.name
		rarityLabel.TextColor3 = Theme.rarityTextColor(item.rarity)
		levelPill.Visible = item.level ~= nil and not silhouette
		levelText.Text = "Lv " .. tostring(item.level or 1)
		stats.Visible = (item.damage ~= nil or item.health ~= nil) and not silhouette
		damageText.Text = Theme.abbreviate(item.damage or 0)
		healthText.Text = Theme.abbreviate(item.health or 0)
		local v = if silhouette then nil else Theme.variant(item.variant)
		variantBadge.Visible = v ~= nil
		if v then
			variantBadge.BackgroundColor3 = v.color
			variantText.Text = v.symbol
		end
		-- 12.12.2026 (Wunsch des Nutzers): Abzeichen im Varianten-Verlauf
		local badgeGradient = variantBadge:FindFirstChild("VariantGradient")
		if badgeGradient then
			badgeGradient:Destroy()
		end
		local badgeSequence = if v then VariantFrame.sequence(v.id) else nil
		if badgeSequence then
			variantBadge.BackgroundColor3 = Theme.colors.white
			local g = Instance.new("UIGradient")
			g.Name = "VariantGradient"
			g.Rotation = 45
			g.Color = badgeSequence
			g.Parent = variantBadge
		end
		question.Visible = silhouette
		-- 14.12.2026: Hybrid-Kennzeichen (Seltenheit und Variante bleiben unverändert)
		local hybrid = not silhouette and (if item.hybrid ~= nil then item.hybrid == true else isHybridId(item.dinoId))
		hybridBand.Visible = hybrid
		hybridRing.Visible = hybrid
		-- Bild: Silhouette = schwarz. 12.12.2026 (Wunsch des Nutzers): Variante sitzt jetzt am Modell selbst
		-- (DinoBuilder/VariantLook), keine Tönung mehr; Rainbow läuft über setHueShift
		viewport.ImageColor3 = if silhouette then Theme.colors.silhouette else Theme.colors.white
		local modelVariant = if v then v.id else "None"
		if modelVariant == "Rainbow" then
			local hueTimer = 0
			table.insert(stops, Fx.animate(button, function(now: number, dt: number)
				hueTimer += dt
				if hueTimer < 0.05 then
					return
				end
				hueTimer = 0
				local DB = builder()
				local m = viewport:FindFirstChildOfClass("Model")
				if DB and m then
					pcall(DB.setHueShift, m, (now * 0.2) % 1)
				end
			end))
		end
		-- 3D-Modell nur neu bauen, wenn sich Dino oder Variante ändern (wiederverwendete Karte: behalten)
		local old = viewport:FindFirstChildOfClass("Model")
		local keep = old ~= nil
			and old:GetAttribute("DinoId") == item.dinoId
			and (old:GetAttribute("Variant") or "None") == modelVariant
			and tokens[viewport] ~= nil
		placeholder.TextTransparency = if silhouette then 0.6 else 0
		if not keep then
			placeholder.Visible = true
			if old then
				old:Destroy()
			end
			if Base.Settings.use3D and item.dinoId then
				requestModel(viewport, item.dinoId, modelVariant)
			end
		end
		setEquipped(item.equipped == true or item.selected == true)
		startEffects(item)
	end

	set(opts.item)

	return {
		button = button,
		set = set,
		get = function()
			return current
		end,
		setEquipped = setEquipped,
		setSelected = setEquipped,
		destroy = function()
			stopEffects()
			button:Destroy()
		end,
	}
end

return Card
