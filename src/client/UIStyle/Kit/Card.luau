--!strict
--[[
	UIStyle/Kit/Card.luau – Dino-Karte mit Seltenheit, Aura und Varianten-Abzeichen.

	Karte (Theme.sizes.cardWidth × cardHeight, alles relativ, passt auch für kompakte Karten):
	  Aura      hinter der Karte (Legendär gold pulsierend, Mythisch rot, Secret Regenbogen)
	  Face      Hintergrund in Seltenheitsfarbe (Theme.cardColors), Kontur 3 px, innerer Rand in Seltenheitsfarbe
	  Rays      weiches Licht hinter dem Bild (Secret: Regenbogen)
	  Dino      ViewportFrame (DinoBuilder, "low", statisch). Variante = Tönung (ImageColor3), Rainbow läuft.
	            Silhouette im Index = schwarze Figur mit "???" anstelle des Namens.
	  Level     oben links ("Lv 12"), Variante oben rechts (Abzeichen), Werte (Schwert/Herz) unter dem Bild
	  Name, Seltenheit (in Seltenheitsfarbe; Secret Regenbogen), grüner Haken (ausgerüstet)
	  Effekte   Selten fester Glanz, Episch Glanz-Sweep, Legendär Gold-Puls, Mythisch Funken, Secret Licht+Glitzer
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
local Aura = require(script.Parent.Parent.Aura)
local Theme = require(script.Parent.Parent.Theme)
-- 12.12.2026 (Wunsch des Nutzers): Varianten-Rahmen, Schimmer und 2D-Aura auf der Karte
local VariantFrame = require(script.Parent.VariantFrame)
-- 21.12.2026: Premium-Kartenrahmen aus Shop-Paketen
local CardFrame = require(script.Parent.CardFrame)

local Card = {}

--- Eigener Rahmen gewechselt (Attribut "CardFrame"): alle gebauten Karten frischen nur ihren Rahmen auf.
local frameCards: { [Instance]: () -> () } = {}
local localPlayer = game:GetService("Players").LocalPlayer
if localPlayer then
	localPlayer:GetAttributeChangedSignal(CardFrame.ATTRIBUTE):Connect(function()
		for _, refresh in frameCards do
			refresh()
		end
	end)
end

export type Item = {
	frame: (string | boolean)?, -- 21.12.2026: Rahmen-Id, false = keiner, nil = Rahmen des Spielers (nur Karten mit uid)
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
	limited: boolean?, -- 18.12.2026: Limited-Dino (Shop-Paket), Schild "LIMITED"; nil = aus der Dino-Id (DinoBuilder.isLimited)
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
		end -- fehlt das Modul noch, beim nächsten Mal erneut versuchen
	end
	return if dinoBuilder == false then nil else dinoBuilder
end

type Job = { viewport: ViewportFrame, token: number, dinoId: string, variant: string, tries: number? }
local queue: { Job } = {}
local tokens: { [ViewportFrame]: number } = setmetatable({}, { __mode = "k" }) :: any
local queueConnection: RBXScriptConnection? = nil

-- STUDIO-TEST: Blickrichtung/Abstand mit echten Modellen prüfen (Sauropoden und Raptoren ganz sichtbar)
local CAMERA_DIRECTION = Vector3.new(-0.75, 0.35, -1).Unit
local CAMERA_FOV = 30
--- 13.12.2026 (Wunsch des Nutzers: Dinos im Bild grösser): 0.9 -> 0.72, die Kamera steht näher am Dino
local CAMERA_FIT = 0.72
--- 18.12.2026 (Wunsch des Nutzers: "mache die dinos im inventar auf der karte grösser"): Kamera passt die 8 Ecken
--- der sichtbaren Teile genau ins Bild (Breite und Höhe des Bildfelds) statt der Kugel um das Modell, und richtet
--- die Kamera auf die Mitte des Bildes. CAMERA_MARGIN = Rand (1 = Dino berührt den Bildrand). CAMERA_FIT gilt nur
--- noch als Ersatz, wenn das Bildfeld noch keine Grösse hat.
local CAMERA_MARGIN = 1.04

--- Kamera-CFrame, bei dem alle Ecken der sichtbaren Teile von der Richtung dir aus das Bild füllen; nil ohne Teile.
local function fitCamera(model: Model, dir: Vector3, aspect: number): CFrame?
	local look = -dir
	local right = look:Cross(Vector3.yAxis).Unit
	local up = right:Cross(look).Unit
	local tanV = math.tan(math.rad(CAMERA_FOV / 2))
	local tanH = tanV * aspect
	local points = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.99 then
			local half = part.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						table.insert(points, part.CFrame:PointToWorldSpace(Vector3.new(half.X * sx, half.Y * sy, half.Z * sz)))
					end
				end
			end
		end
	end
	if #points == 0 then
		return nil
	end
	-- Bildmitte: Mitte der Punkte quer zur Blickrichtung (rechts/oben), damit der Dino nicht schief im Bild sitzt
	local minR, maxR, minU, maxU = math.huge, -math.huge, math.huge, -math.huge
	for _, p in points do
		local r, u = p:Dot(right), p:Dot(up)
		minR, maxR = math.min(minR, r), math.max(maxR, r)
		minU, maxU = math.min(minU, u), math.max(maxU, u)
	end
	local sum = Vector3.zero
	for _, p in points do
		sum += p
	end
	local mean = sum / #points
	local center = mean + right * ((minR + maxR) / 2 - mean:Dot(right)) + up * ((minU + maxU) / 2 - mean:Dot(up))
	local best = 0
	for _, p in points do
		local c = p - center
		local need = math.max(math.abs(c:Dot(right)) / tanH, math.abs(c:Dot(up)) / tanV) - c:Dot(look)
		best = math.max(best, need)
	end
	local distance = math.max(best * CAMERA_MARGIN, 0.5)
	return CFrame.lookAt(center + dir * distance, center)
end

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
	if hybridsModule ~= false and hybridsModule.isValidId(dinoId) == true then
		return true
	end
	-- 22.12.2026: Hybrid-Drachen (Config/Dragons)
	local module = ReplicatedStorage.Shared.Config:FindFirstChild("Dragons")
	return module ~= nil and (require :: any)(module).kindOf(dinoId) == "Hybrid"
end

local startQueue: () -> ()

--- 19.12.2026 (Nutzer: nach dem Rebirth blieb ein Dino-Bild beim Platzhalter): klappt ein Bau nicht (Karte gerade
--- ausgehängt, Modul noch nicht da, Fehler), wird er später wiederholt, solange die Karte noch diesen Dino will.
local MAX_TRIES = 12
local function retryLater(job: Job)
	job.tries = (job.tries or 0) + 1
	if (job.tries :: number) > MAX_TRIES then
		return
	end
	task.delay(math.min(0.25 * (job.tries :: number), 2), function()
		if tokens[job.viewport] == job.token then
			table.insert(queue, job)
			startQueue()
		end
	end)
end

local function buildJob(job: Job)
	if tokens[job.viewport] ~= job.token then
		return
	end
	local DB = builder()
	if DB == nil or not job.viewport:IsDescendantOf(game) then
		retryLater(job)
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
		if job.tries == nil then
			warn(`[Kit.card] Dino-Bild {job.dinoId} ({job.variant}): {model}`)
		end
		retryLater(job)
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
		local abs = job.viewport.AbsoluteSize
		local distance = radius / math.sin(math.rad(CAMERA_FOV / 2)) * CAMERA_FIT
		local fitted = if abs.X > 1 and abs.Y > 1 then fitCamera(model, CAMERA_DIRECTION, abs.X / abs.Y) else nil
		camera.CFrame = fitted or CFrame.lookAt(box.Position + CAMERA_DIRECTION * distance, box.Position)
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

startQueue = function()
	if queueConnection == nil then
		queueConnection = RunService.Heartbeat:Connect(processQueue)
	end
end

local function requestModel(viewport: ViewportFrame, dinoId: string, variant: string)
	local token = (tokens[viewport] or 0) + 1
	tokens[viewport] = token
	table.insert(queue, { viewport = viewport, token = token, dinoId = dinoId, variant = variant })
	startQueue()
end

---------------------------------------------------------------------------
-- Bausteine
---------------------------------------------------------------------------

--- 22.12.2026: nur das 3D-Bild eines Dinos ohne Karte (Belohnungs-Felder). Rainbow läuft wie auf der Karte.
function Card.portrait(parent: Instance, dinoId: string, variant: string?, props: { [string]: any }?): Frame
	local p: { [string]: any } = { Name = "Portrait", BackgroundTransparency = 1 }
	for k, v in props or {} do
		p[k] = v
	end
	local frame: Frame = Base.new("Frame", p, parent)
	Base.text({
		Name = "Placeholder",
		text = "🦖",
		size = 28,
		Size = UDim2.fromScale(1, 1),
		ZIndex = frame.ZIndex,
		textStroke = false,
	}, frame)
	local viewport: ViewportFrame = Base.new("ViewportFrame", {
		Name = "Dino",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 200, 200),
		LightColor = Color3.fromRGB(255, 255, 255),
		LightDirection = Vector3.new(-0.4, -1, -0.6),
		ZIndex = frame.ZIndex + 1,
	}, frame)
	local camera = Instance.new("Camera")
	camera.FieldOfView = CAMERA_FOV
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	requestModel(viewport, dinoId, variant or "None")
	if variant == "Rainbow" then
		local wait = 0
		Fx.animate(frame, function(now: number, dt: number)
			wait += dt
			if wait < 0.05 then
				return
			end
			wait = 0
			local DB = builder()
			local model = viewport:FindFirstChildOfClass("Model")
			if DB and model then
				pcall(DB.setHueShift, model, (now * 0.2) % 1)
			end
		end)
	end
	return frame
end

--- Der Name „Rays“ und die Geometrie werden auch im breiten Inventar-Layout verwendet.
function Card.rays(parent: GuiObject, rainbow: boolean, zIndex: number, color: Color3?, stars: number?): Frame
	local holder = Fx.aura(parent, {
		color = color or Theme.colors.white,
		zIndex = zIndex,
		rainbow = rainbow,
		strength = if rainbow then 0.82 else 0.54,
		stars = stars,
	})
	holder.Position = UDim2.fromScale(0.5, 0.42)
	holder.SizeConstraint = Enum.SizeConstraint.RelativeXX
	holder.Size = UDim2.fromScale(0.96, 0.96)
	return holder
end

export type CardHandle = {
	button: TextButton,
	set: (item: Item?) -> (),
	get: () -> Item?,
	setEquipped: (on: boolean) -> (),
	setSelected: (on: boolean) -> (),
	destroy: () -> (),
}

-- Gleicher Farbverlauf für alle Karten einer Stufe. Auch unbekannte Dinos bekommen
-- im Index ihre Stufenfarbe, damit sich die schwarze Silhouette deutlich abhebt.
local finishes: { [string]: ColorSequence } = {}
local function finish(style: Theme.RarityStyle, silhouette: boolean): ColorSequence
	local key = style.id .. (if silhouette then "_hidden" else "")
	local cached = finishes[key]
	if cached then
		return cached
	end
	local shade = Theme.cardColors(style.id)
	local base = style.color
	if style.id == "Common" then
		base = base:Lerp(Theme.families.collect.top, 0.25)
	end
	local top = base:Lerp(Theme.colors.white, 0.22)
	local middle = base
	local bottom = shade.bottom:Lerp(base, 0.32)
	if style.id == "Secret" then
		top = shade.top:Lerp(Theme.variants.Galaxy.color, if silhouette then 0.72 else 0.35)
		middle = if silhouette then top else shade.top
		bottom = shade.bottom
	end
	local result = ColorSequence.new({
		ColorSequenceKeypoint.new(0, top),
		ColorSequenceKeypoint.new(0.42, middle),
		ColorSequenceKeypoint.new(1, bottom),
	})
	finishes[key] = result
	return result
end

--- Baut eine Karte. opts: parent, size (Vector2), position, layoutOrder, onClick(item), item, index.
function Card.new(opts: { [string]: any }): CardHandle
	local size: Vector2 = opts.size or Vector2.new(Theme.sizes.cardWidth, Theme.sizes.cardHeight)
	local c = Theme.card
	local radius = Theme.corner.card
	local index = opts.index == true
	local auraSize = if index then math.min(c.auraSize, 4) else c.auraSize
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

	-- Aura und Varianten-Rand (hinter der Karte). Eigene Ebene, damit sie sich mit dem Premium-Rahmen verkleinert.
	local back: Frame = Base.new("Frame", {
		Name = "Back",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 1,
	}, button)
	local auraOuter: Frame = Base.new("Frame", {
		Name = "AuraOuter",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, auraSize * 2, 1, auraSize * 2),
		BackgroundTransparency = 1,
		BackgroundColor3 = Theme.colors.white,
		ZIndex = 1,
		corner = radius + auraSize,
		Visible = false,
	}, back)
	local auraInner: Frame = Base.new("Frame", {
		Name = "AuraInner",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, auraSize, 1, auraSize),
		BackgroundTransparency = 1,
		BackgroundColor3 = Theme.colors.white,
		ZIndex = 1,
		corner = radius + auraSize / 2,
		Visible = false,
	}, back)

	local face: Frame = Base.new("Frame", {
		Name = "Face",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 2,
		corner = radius,
		stroke = { color = Theme.colors.outline, thickness = if index then Theme.stroke.field else Theme.stroke.card },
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
	local innerStroke = Base.stroke(inner, { color = Theme.colors.white, thickness = c.innerStroke, transparency = 0.12 })
	-- 14.12.2026: DNA-Rahmen der Hybride, innerhalb des Seltenheits-Rands (der bleibt sichtbar)
	local ringInset = if index then 5 else HYBRID.ringInset
	local hybridRing: Frame = Base.new("Frame", {
		Name = "HybridRing",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -ringInset * 2, 1, -ringInset * 2),
		ZIndex = 3,
		corner = math.max(radius - ringInset, 2),
		Visible = false,
	}, face)
	local hybridRingStroke = Base.stroke(hybridRing, { color = Theme.colors.white, thickness = if index then 2 else HYBRID.ringThickness })
	local hybridRingGradient = Instance.new("UIGradient")
	hybridRingGradient.Name = "Dna"
	hybridRingGradient.Color = hybridStripes()
	hybridRingGradient.Parent = hybridRingStroke

	local gloss: Frame = Base.new("Frame", {
		Name = "Gloss",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 2,
		corner = radius,
	}, face)
	Base.gradient(gloss, {
		rotation = 25,
		transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.50, 1),
			NumberSequenceKeypoint.new(0.505, 0.88),
			NumberSequenceKeypoint.new(0.635, 0.88),
			NumberSequenceKeypoint.new(0.64, 1),
			NumberSequenceKeypoint.new(0.685, 1),
			NumberSequenceKeypoint.new(0.69, 0.91),
			NumberSequenceKeypoint.new(0.74, 0.91),
			NumberSequenceKeypoint.new(0.745, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})

	-- Bild
	local imageArea: Frame = Base.new("Frame", {
		Name = "ImageArea",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, if index then 0.205 else 0.065),
		Size = UDim2.fromScale(0.90, if index then 0.575 else 0.515),
		ZIndex = 4,
	}, face)
	local shadow = Aura.glow(imageArea, Theme.colors.outline, 0.36, 1)
	shadow.Name = "Shadow"
	shadow.Position = UDim2.fromScale(0.5, 0.93)
	shadow.Size = UDim2.fromScale(0.64, 0.145)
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
		BackgroundColor3 = Theme.colors.outline,
		BackgroundTransparency = 0.18,
		ZIndex = 10,
		corner = Theme.corner.button,
		pad = { l = 6, r = 6 },
	}, face)
	local levelText: TextLabel = Base.text({
		Name = "Text",
		font = "number",
		size = Theme.textSize.tiny + 1,
		color = Theme.colors.level,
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
		Position = UDim2.fromScale(0.5, 0.595),
		Size = UDim2.fromScale(0.92, 0.12),
		BackgroundColor3 = Theme.colors.outline,
		BackgroundTransparency = 0.48,
		corner = Theme.corner.button,
		ZIndex = 10,
		list = { dir = "H", gap = 3, ha = "Center", va = "Center" },
	}, face)
	local function statGroup(icon: string, order: number): TextLabel
		local g: Frame = Base.new("Frame", {
			Name = "Stat" .. order,
			Size = UDim2.new(0.5, -5, 1, 0),
			LayoutOrder = order,
			ZIndex = 10,
			list = { dir = "H", gap = 2, va = "Center" },
		}, stats)
		Button.icon(icon, 13, g, { LayoutOrder = 1, ZIndex = 11 })
		return Base.text({
			Name = "Value",
			font = "number",
			size = Theme.textSize.tiny,
			Size = UDim2.new(1, -16, 0.78, 0),
			TextScaled = true,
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
		Position = UDim2.fromScale(0.5, if index then 0.042 else 0.72),
		Size = UDim2.fromScale(0.90, if index then 0.16 else 0.12),
		TextScaled = true,
		textStroke = if index then 1.5 else 1.8,
		ZIndex = 10,
	}, face)
	local rarityLabel: TextLabel = Base.text({
		Name = "Rarity",
		font = "text",
		size = Theme.textSize.tiny + 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, if index then 0.80 else 0.85),
		Size = UDim2.fromScale(0.89, if index then 0.15 else 0.10),
		TextScaled = true,
		textStroke = 1.5,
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
		if not index and (item.silhouette or (item.rays and effect ~= "rainbow")) then
			local tint = if item.silhouette then Theme.colors.textDim else style.color:Lerp(Theme.colors.white, 0.65)
			rays = Card.rays(face, false, 3, tint, if item.silhouette then 0 else 2)
		end
		gloss.BackgroundTransparency = if effect == "gloss" then 0 else 0.28
		if effect == "sweep" then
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
			rays = Card.rays(face, true, 3, nil, 4)
			table.insert(stops, Fx.rainbow(innerStroke, button))
			table.insert(stops, Fx.rainbow(auraInner, button))
			local textRainbow = Instance.new("UIGradient")
			textRainbow.Name = "Rainbow"
			textRainbow.Color = Theme.rainbowSequence()
			-- 18.12.2026: Schild "LIMITED" bleibt kräftig pink (kein Regenbogen-Verlauf)
			textRainbow.Parent = if rarityLabel.Text == "LIMITED" then nil else rarityLabel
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
				card = back,
				face = face,
				image = imageArea,
				variant = item.variant,
				corner = radius,
			}))
		end
	end

	-- 21.12.2026: Premium-Rahmen. Baut nur neu, wenn sich Rahmen, Seltenheit oder Variante ändern.
	local frameKey = ""
	local frameStop: (() -> ())? = nil
	local function refreshFrame()
		local item = current
		local id: any = nil
		if item and not index and item.silhouette ~= true then
			if item.frame ~= nil then
				id = item.frame
			elseif item.uid ~= nil and localPlayer then
				id = localPlayer:GetAttribute(CardFrame.ATTRIBUTE)
			end
		end
		if not CardFrame.has(id) then
			id = nil
		end
		local hasVariant = item ~= nil and Theme.variant(item.variant) ~= nil
		local key = if id and item then `{id}|{item.rarity}|{hasVariant}` else ""
		if key == frameKey then
			return
		end
		frameKey = key
		if frameStop then
			frameStop()
			frameStop = nil
		end
		-- Level, Abzeichen und DNA-Rahmen rücken hinter den Rahmen
		local shift = if id then 7 else 0
		-- 22.12.2026: Karte im Rahmen etwas kleiner, der Schmuck ragt über die Karte hinaus
		Base.uiScale(face, "FrameFit").Scale = if id then CardFrame.FACE_SCALE else 1
		Base.uiScale(back, "FrameFit").Scale = if id then CardFrame.BACK_SCALE else 1
		face.ZIndex = if id then 3 else 2 -- Steine und Medaillon über dem Varianten-Rand
		levelPill.Position = UDim2.fromOffset(5 + shift, 5 + shift)
		variantBadge.Position = UDim2.new(1, -5 - shift, 0, 5 + shift)
		hybridRing.Size = UDim2.new(1, -(ringInset + shift) * 2, 1, -(ringInset + shift) * 2)
		if id and item then
			frameStop = CardFrame.apply({
				owner = button,
				face = face,
				size = size,
				corner = radius,
				id = id,
				line = if item.rarity == "Secret" then Theme.colors.white else Theme.rarity(item.rarity).color,
				variant = hasVariant,
			})
		end
	end
	if not index then
		frameCards[button] = refreshFrame
		button.Destroying:Connect(function()
			frameCards[button] = nil
		end)
	end

	local function setEquipped(on: boolean)
		check.Visible = on
	end

	local function set(item: Item?)
		current = item
		stopEffects()
		button.Visible = item ~= nil
		refreshFrame()
		if item == nil then
			return
		end
		local style = Theme.rarity(item.rarity)
		local silhouette = item.silhouette == true
		if silhouette and not index then
			faceGradient.Color = ColorSequence.new(Theme.colors.fieldStroke, Theme.colors.field)
			innerStroke.Color = Theme.colors.fieldStroke
		else
			faceGradient.Color = finish(style, silhouette)
			innerStroke.Color = if item.rarity == "Secret" then Theme.colors.white else style.color:Lerp(Theme.colors.white, 0.60)
		end
		nameLabel.Text = if silhouette then "???" else (item.name or item.dinoId or "?")
		rarityLabel.Text = style.name
		rarityLabel.TextColor3 = Theme.rarityTextColor(item.rarity)
		-- 18.12.2026: Limited-Dinos (Shop-Paket) mit Schild "LIMITED" statt der Seltenheit
		local limited = not silhouette and (if item.limited ~= nil then item.limited == true else (function()
			local b = builder()
			return b ~= nil and type(b.isLimited) == "function" and b.isLimited(item.dinoId) == true
		end)())
		if limited then
			local b = builder()
			rarityLabel.Text = "LIMITED"
			rarityLabel.TextColor3 = if b and b.LIMITED_COLOR then b.LIMITED_COLOR else Color3.fromRGB(255, 64, 160)
		end
		levelPill.Visible = item.level ~= nil and not silhouette
		levelText.Text = "Lv " .. tostring(item.level or 1)
		stats.Visible = (item.damage ~= nil or item.health ~= nil) and not silhouette
		damageText.Text = Theme.abbreviate(item.damage or 0)
		healthText.Text = Theme.abbreviate(item.health or 0)
		local v = if silhouette then nil else Theme.variant(item.variant)
		-- Auf einigen Geräten fehlen Mond und vierzackiger Stern in der Schrift.
		local oldMark = variantBadge:FindFirstChild("Mark")
		if oldMark then oldMark:Destroy() end
		variantBadge.Visible = v ~= nil
		if v then
			variantBadge.BackgroundColor3 = v.color
			variantText.Visible = v.id ~= "Galaxy" and v.id ~= "Shadow"
			if v.id == "Galaxy" then
				local star = Aura.glint(variantBadge, Vector3.new(0.5, 0.5, 0.86), Theme.colors.white, 11)
				star.Name = "Mark"
			elseif v.id == "Shadow" then
				local moon = Base.new("Frame", {
					Name = "Mark", AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.49, 0.51), Size = UDim2.fromScale(0.69, 0.69),
					BackgroundColor3 = Theme.colors.white, BackgroundTransparency = 0,
					ZIndex = 11, corner = Theme.corner.round,
				}, variantBadge)
				Base.new("UIGradient", {
					Type = Enum.GradientType.Elliptical, Scale = 0.93, Offset = Vector2.new(0.25, -0.16),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.91, 1),
						NumberSequenceKeypoint.new(1, 0),
					}),
				}, moon)
			else
				variantText.Text = v.symbol
			end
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
		question.Visible = silhouette and not index
		-- 14.12.2026: Hybrid-Kennzeichen (Seltenheit und Variante bleiben unverändert)
		local hybrid = not silhouette and (if item.hybrid ~= nil then item.hybrid == true else isHybridId(item.dinoId))
		hybridBand.Visible = hybrid and not index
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
