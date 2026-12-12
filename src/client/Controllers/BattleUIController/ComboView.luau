--!strict
--[[
	BattleUIController/ComboView.luau – die tippbaren Kombo-Kreise (Agent 26).

	Genau nach dem Server-Modell (Shared.Battle.Rules / Events, BattleService/Combo.luau):
	- Das Ereignis Pattern(patternId, impactAt, windowScale, lifetime, circles) kommt nur an den
	  Spieler, dessen Dino die Spezial ansetzt. circles = { x1, y1, hitAt1, … } (flach).
	- Events.unpackCircles(flat, lifetime, Rules.hitWindow(windowScale)) liefert je Kreis
	  appearAt, hitAt, expireAt – dieselben Zeiten, die der Server benutzt:
	      appearAt = hitAt - Rules.approachSeconds(lifetime, windowScale)
	      expireAt = hitAt + Rules.hitWindow(windowScale)
	- x, y sind Bildschirm-Anteile (0..1), der Radius ist Config.Battle.combo.circleRadius × kürzere
	  Bildschirmseite (Rules.getLayout()).
	- Ein Ring schliesst sich und ist im idealen Moment (hitAt) genau so gross wie der Kreis. Er
	  färbt sich im Perfekt-Fenster gold, im Gut-Fenster grün.
	- Tipp: Battle.Tap(battleId, patternId, circleIndex, Rules.now()) im Moment des Drückens
	  (InputBegan, nicht beim Loslassen). Der Server bewertet; die UI zeigt seine Bewertung
	  (Rating-Ereignis: 1 Perfekt, 2 Gut, 3 Verpasst) an der Stelle des Kreises.
	- Kreise der Reihe nach: wer einen späteren antippt, hat die früheren verpasst (wie der Server).
	- Vor appearAt ist ein Kreis unsichtbar und nimmt keinen Tipp an (ein Tipp vor dem Erscheinen
	  zählt beim Server als unmöglich).
	- PC/Konsole: tapNext() tippt den nächsten sichtbaren Kreis an (Leertaste/F/A-Knopf).
	- Aussehen (UI-Stil-Runde 08.12.2026): kräftige Kreise in Seltenheitsfarbe mit Verlauf, dickem dunklem
	  Rand und weissem Innenring, grosse Zahl mit Text-Rand; Bewertung gross mit dickem Rand.
	  Nur Darstellung: Zeiten, Fenster und Tipp-Erkennung sind unverändert.
	- 10.12.2026 (Auftrag des Nutzers): Bonbon-Look wie die neuen Knöpfe (Lippe, Schatten, Glanz, Ring mit
	  Kontur, Settings.combo.candy) und VFX-Flipbooks (Settings.combo.fx): Erscheinen, Tippen, Perfekt.
]]

local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")

local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Util = require(script.Parent:WaitForChild("Util") :: ModuleScript)

local BattleShared = Util.loadShared("Battle")
local Rules = BattleShared.Rules
local Events = BattleShared.Events
local BattleConfig = Util.Config.Battle

local C = Settings.colors
local S = Settings.combo
local T = Settings.texts
local ST = Settings.style

type Circle = {
	fadeFrames: { GuiObject },
	fadeStrokes: { UIStroke },
	diameter: number,
	index: number,
	x: number,
	y: number,
	appearAt: number,
	hitAt: number,
	expireAt: number,
	holder: Frame,
	button: TextButton,
	ring: Frame,
	ringStroke: UIStroke,
	borderStroke: UIStroke,
	innerStroke: UIStroke,
	number: TextLabel,
	scale: UIScale,
	state: string, -- "waiting" | "active" | "tapped" | "gone"
	rating: number?,
}

type Pattern = {
	id: number,
	impactAt: number,
	windowScale: number,
	hitWindow: number,
	perfectWindow: number,
	approach: number,
	circles: { Circle },
	endAt: number,
}

local ComboView = {}
ComboView.__index = ComboView

--[[
	P2-UI Kampf 09.12.2026 (offener Punkt "Kombo-Bereich auf dem Handy"): die Kreis-Lage aus
	Config.Battle.combo (areaMin..areaMax, vom Server gewählt) wird auf Settings.kampf.comboArea abgebildet
	(PC bzw. Touch). Der Bereich lässt die HUD-Ecken (Karten, Reserve), die Fähigkeits-Leiste unten und den
	Block-Knopf frei. Nur Anzeige: der Server prüft beim Tippen die Zeit, nicht die Lage.
]]
local function touchLayout(): boolean
	local touch = false
	pcall(function()
		touch = game:GetService("UserInputService").TouchEnabled
			and not game:GetService("UserInputService").KeyboardEnabled
	end)
	return touch
end

--[[
	Flipbook (Sprite-Sheet, Settings.combo.fx) einmal abspielen: ImageLabel an (x, y) (Bildschirm-Anteile),
	Kantenlänge sizePx, danach weg. Läuft über RenderStepped, räumt sich selbst auf.
]]
local function flipbook(parent: Instance, fx: any, x: number, y: number, sizePx: number, z: number)
	if type(fx) ~= "table" or type(fx.image) ~= "string" or fx.image == "" then
		return
	end
	local frame, cols, frames, fps = fx.frame, fx.cols, fx.frames, fx.fps or 30
	local image: ImageLabel = Util.create("ImageLabel", {
		Name = "ComboFx",
		BackgroundTransparency = 1,
		Image = fx.image,
		ImageRectSize = Vector2.new(frame, frame),
		ImageRectOffset = Vector2.zero,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromOffset(sizePx, sizePx),
		ZIndex = z,
		Parent = parent,
	})
	local start = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local index = math.floor((os.clock() - start) * fps)
		if index >= frames or image.Parent == nil then
			connection:Disconnect()
			image:Destroy()
			return
		end
		image.ImageRectOffset = Vector2.new((index % cols) * frame, (index // cols) * frame)
	end)
end

local fxPreloaded = false
local function preloadFx()
	if fxPreloaded then
		return
	end
	fxPreloaded = true
	local list = {}
	for _, fx in (S.fx or {}) do
		if type(fx) == "table" and type(fx.image) == "string" and fx.image ~= "" then
			local image = Instance.new("ImageLabel")
			image.Image = fx.image
			table.insert(list, image)
		end
	end
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
	end)
end

local function areaRect(): { number }
	local area = Settings.kampf.comboArea
	return if touchLayout() then area.touch else area.pc
end

local function mapPoint(x: number, y: number): (number, number)
	local layout = Rules.getLayout()
	local rect = areaRect()
	local fx = (x - layout.areaMin.x) / math.max(layout.areaMax.x - layout.areaMin.x, 1e-3)
	local fy = (y - layout.areaMin.y) / math.max(layout.areaMax.y - layout.areaMin.y, 1e-3)
	return rect[1] + math.clamp(fx, 0, 1) * (rect[3] - rect[1]), rect[2] + math.clamp(fy, 0, 1) * (rect[4] - rect[2])
end

--[[
	parent = Ebene in der Kampf-ScreenGui. onTap(patternId, circleIndex, tapTime) schickt den Tipp
	an den Server.
]]
function ComboView.new(parent: Instance, onTap: (number, number, number) -> ()): any
	local self: any = setmetatable({}, ComboView)
	self.onTap = onTap
	preloadFx()
	self.pattern = nil :: Pattern?
	self.patternCount = 0

	local root: Frame = Util.create("Frame", {
		Name = "Combo",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 20,
		Parent = parent,
	})
	self.root = root

	local layout = { areaMax = { y = areaRect()[4] } } -- P2-UI Kampf: Bereich nach Settings.kampf.comboArea
	local area = Settings.kampf.comboArea
	local titleGap = if touchLayout() then area.titleGapTouch else area.titleGap
	local hintGap = if touchLayout() then area.hintGapTouch else area.hintGap
	-- Überschrift und Hinweis UNTER dem Kreis-Bereich (uiview, 08.12.2026): oben in der Mitte liegen Kampfzeit,
	-- Modus, "Aufgeben" und die K.O.-Liste der HUD; dort deckte die Überschrift den Aufgeben-Knopf. Unten Mitte ist
	-- frei (Super und Block sitzen in den Ecken). Kreise reichen bis areaMax.y + Radius (Radius ≈ 0.085 × Höhe).
	-- STUDIO-TEST: auf dem Handy (Quer) Überschrift und Hinweis über der Home-Leiste lesbar?
	self.title = Util.label("", {
		Name = "Title",
		Font = Settings.fonts.title,
		TextColor3 = C.accent,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, math.min(layout.areaMax.y + titleGap, 0.87)),
		Size = UDim2.fromScale(0.6, 0.055),
		Visible = false,
		ZIndex = 21,
		outline = 3.5,
		Parent = root,
	}, Settings.textSize.heading + 6)
	self.titleScale = Util.create("UIScale", { Parent = self.title })
	self.hint = Util.label(T.comboHint, {
		Name = "Hint",
		Font = Settings.fonts.title,
		TextColor3 = C.text,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, math.min(layout.areaMax.y + hintGap, 0.925)),
		Size = UDim2.fromScale(0.7, 0.045),
		Visible = false,
		ZIndex = 21,
		outline = 2.5,
		Parent = root,
	}, Settings.textSize.normal + 2)
	return self
end

function ComboView:isActive(): boolean
	return self.pattern ~= nil
end

--- Sound über den SoundController (verzögert, pcall). Fehlt er oder ist der Platz leer: still.
local function playSound(key: string)
	local controllers = script.Parent and script.Parent.Parent
	local module = controllers and controllers:FindFirstChild("SoundController")
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, sound = pcall(require, module :: ModuleScript)
		if ok and type(sound) == "table" and type(sound.play) == "function" then
			pcall(sound.play, key)
		end
	end
end

local function ratingColor(ratingIndex: number): Color3
	if ratingIndex == Rules.RATING_PERFECT then
		return C.ratingPerfect
	elseif ratingIndex == Rules.RATING_GOOD then
		return C.ratingGood
	end
	return C.ratingMissed
end

--[[
	Neues Muster (Ereignis Pattern). color = Farbe der Kreise (Seltenheit des eigenen Dinos),
	specialName = Name der Spezialfähigkeit für die Überschrift.
]]
function ComboView:start(
	patternId: number,
	impactAt: number,
	windowScale: number,
	lifetime: number,
	flat: { number },
	color: Color3,
	specialName: string
)
	self:clear()
	if type(flat) ~= "table" or #flat < 3 then
		return
	end
	local hitWindow = Rules.hitWindow(windowScale)
	local perfectWindow = Rules.ratingWindow(Rules.RATING_PERFECT, windowScale)
	local approach = Rules.approachSeconds(lifetime, windowScale)
	local list = Events.unpackCircles(flat, lifetime, hitWindow)

	local camera = Workspace.CurrentCamera
	local viewport = if camera ~= nil then camera.ViewportSize else Vector2.new(1280, 720)
	local layout = Rules.getLayout()
	local radius = math.max(math.floor(layout.circleRadius * math.min(viewport.X, viewport.Y)), 22)

	local circles: { Circle } = {}
	local count = #list
	for index, data in list do
		data.x, data.y = mapPoint(data.x, data.y)
		local holder: Frame = Util.create("Frame", {
			Name = "Circle" .. index,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(data.x, data.y),
			Size = UDim2.fromOffset(radius * 2, radius * 2),
			Visible = false,
			ZIndex = 30 + (count - index) * 3,
			Parent = self.root,
		})
		local scale: UIScale = Util.create("UIScale", { Scale = 1, Parent = holder })
		-- Bonbon-Look (10.12.2026): Schatten und dunkle Lippe unter dem Kreis, Glanz oben (Settings.combo.candy).
		local CA = S.candy or {}
		local lipPx = math.max(math.floor(radius * (CA.lipShare or 0.14)), 3)
		local shadow: Frame = Util.create("Frame", {
			Name = "Shadow",
			BackgroundColor3 = C.outline,
			BackgroundTransparency = CA.shadowTransparency or 0.6,
			Position = UDim2.fromOffset(0, lipPx + (CA.shadowOffset or 4)),
			Size = UDim2.fromScale(1, 1),
			ZIndex = holder.ZIndex - 1,
			Parent = holder,
		})
		Util.round(shadow)
		local lip: Frame = Util.create("Frame", {
			Name = "Lip",
			BackgroundColor3 = Color3.new(color.R * (CA.lipFactor or 0.55), color.G * (CA.lipFactor or 0.55), color.B * (CA.lipFactor or 0.55)),
			Position = UDim2.fromOffset(0, lipPx),
			Size = UDim2.fromScale(1, 1),
			ZIndex = holder.ZIndex,
			Parent = holder,
		})
		Util.round(lip)
		local lipStroke = Util.stroke(lip, C.outline, ST.circleStroke)
		-- Kreis: Seltenheitsfarbe mit Verlauf, dicker dunkler Rand, weisser Innenring, grosse Zahl mit Rand.
		-- Die Tipp-Fläche ist wie bisher der ganze Kreis (TextButton, InputBegan unten).
		-- STUDIO-TEST: Ein Tipp auf Zahl oder Innenring (Kinder, nicht Active) muss den Kreis treffen.
		local button: TextButton = Util.create("TextButton", {
			Name = "Button",
			AutoButtonColor = false,
			BackgroundColor3 = color,
			BackgroundTransparency = 0,
			Size = UDim2.fromScale(1, 1),
			Text = "",
			ZIndex = holder.ZIndex + 1,
			Parent = holder,
		})
		Util.round(button)
		-- Fehler-Runde C: kein allgemeiner Klick-Sound (SoundController-Haken), Kreise haben eigene Sounds.
		button:SetAttribute("AutoClickSound", false)
		local borderStroke = Util.stroke(button, C.outline, ST.circleStroke)
		Util.gradient(button, "button")
		local inner: Frame = Util.create("Frame", {
			Name = "Inner",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.8, 0.8),
			ZIndex = holder.ZIndex + 2,
			Parent = button,
		})
		Util.round(inner)
		local innerStroke = Util.stroke(inner, C.text, 3, 0.35)
		local gloss: Frame = Util.create("Frame", {
			Name = "Gloss",
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = CA.glossTransparency or 0.6,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.09),
			Size = UDim2.fromScale(0.6, 0.3),
			ZIndex = holder.ZIndex + 2,
			Parent = button,
		})
		Util.round(gloss)
		local number = Util.label(tostring(index), {
			Name = "Number",
			Font = Settings.fonts.number,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.62, 0.62),
			ZIndex = holder.ZIndex + 3,
			outline = 3.5,
			Parent = button,
		}, 60)
		local ring: Frame = Util.create("Frame", {
			Name = "Ring",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(S.approachRingScale, S.approachRingScale),
			ZIndex = holder.ZIndex + 2,
			Parent = holder,
		})
		Util.round(ring)
		local ringStroke = Util.stroke(ring, C.text, S.ringThickness)
		-- dunkle Kontur innen und aussen am Annäherungs-Ring (dickerer Rand eines etwas kleineren Kreises dahinter)
		local outlinePx = CA.ringOutline or 4
		local ringBack: Frame = Util.create("Frame", {
			Name = "RingOutline",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -outlinePx, 1, -outlinePx),
			ZIndex = holder.ZIndex + 1,
			Parent = ring,
		})
		Util.round(ringBack)
		local ringOutline = Util.stroke(ringBack, C.outline, S.ringThickness + outlinePx, 0.1)

		local circle: Circle = {
			fadeFrames = { shadow, lip, gloss },
			fadeStrokes = { lipStroke, ringOutline },
			diameter = radius * 2,
			index = index,
			x = data.x,
			y = data.y,
			appearAt = data.appearAt,
			hitAt = data.hitAt,
			expireAt = data.expireAt,
			holder = holder,
			button = button,
			ring = ring,
			ringStroke = ringStroke,
			borderStroke = borderStroke,
			innerStroke = innerStroke,
			number = number,
			scale = scale,
			state = "waiting",
			rating = nil,
		}
		button.InputBegan:Connect(function(input: InputObject)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				self:_tap(circle)
			end
		end)
		circles[index] = circle
	end

	self.pattern = {
		id = patternId,
		impactAt = impactAt,
		windowScale = windowScale,
		hitWindow = hitWindow,
		perfectWindow = perfectWindow,
		approach = approach,
		circles = circles,
		endAt = math.max(impactAt, list[count].expireAt) + S.lingerAfterImpactSeconds
			+ BattleConfig.netcode.maxBackdateSeconds,
	}
	self.patternCount += 1
	self.title.Text = `{Util.icon("special")} {specialName}`
	self.title.Visible = true
	self.titleScale.Scale = 0.5
	Util.tween(self.titleScale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	self.hint.Visible = self.patternCount <= S.hintPatterns
end

--- Tipp auf einen Kreis (Maus, Finger oder tapNext).
function ComboView:_tap(circle: Circle)
	local pattern: Pattern? = self.pattern
	if pattern == nil or circle.state ~= "active" then
		return
	end
	local now = Rules.now()
	if now < circle.appearAt + S.minTapAfterAppearSeconds then
		return
	end
	-- Frühere, noch offene Kreise gelten als verpasst (der Server bewertet sie so).
	for _, other in pattern.circles do
		if other.index < circle.index and (other.state == "active" or other.state == "waiting") then
			other.state = "gone"
			other.holder.Visible = false
		end
	end
	circle.state = "tapped"
	-- VFX beim Tippen (Settings.combo.fx.tap), sofort, die Bewertung kommt später vom Server
	if S.fx ~= nil and S.fx.tap ~= nil then
		flipbook(self.root, S.fx.tap, circle.x, circle.y, circle.diameter * (S.fx.tap.scale or 2.4), 58)
	end
	for _, frame in circle.fadeFrames do
		Util.tween(frame, S.popSeconds, { BackgroundTransparency = 1 })
	end
	for _, stroke in circle.fadeStrokes do
		Util.tween(stroke, S.popSeconds, { Transparency = 1 })
	end
	Util.tween(circle.scale, S.popSeconds, { Scale = 1.35 })
	Util.tween(circle.button, S.popSeconds, { BackgroundTransparency = 1 })
	Util.tween(circle.borderStroke, S.popSeconds, { Transparency = 1 })
	Util.tween(circle.innerStroke, S.popSeconds, { Transparency = 1 })
	Util.fadeText(circle.number, S.popSeconds, 1)
	Util.tween(circle.ringStroke, S.popSeconds, { Transparency = 1 })
	local holder = circle.holder
	task.delay(S.popSeconds, function()
		holder.Visible = false
	end)
	self.onTap(pattern.id, circle.index, now)
end

--- Tippt den nächsten sichtbaren Kreis an (Tastatur/Konsole). true, wenn ein Kreis getroffen wurde.
function ComboView:tapNext(): boolean
	local pattern: Pattern? = self.pattern
	if pattern == nil then
		return false
	end
	local now = Rules.now()
	for _, circle in pattern.circles do
		if circle.state == "active" and now >= circle.appearAt + S.minTapAfterAppearSeconds then
			self:_tap(circle)
			return true
		end
	end
	return false
end

--- Bewertung des Servers (Ereignis Rating) an der Stelle des Kreises anzeigen.
function ComboView:rating(patternId: number, circleIndex: number, ratingIndex: number)
	local pattern: Pattern? = self.pattern
	if pattern == nil or pattern.id ~= patternId then
		return
	end
	local circle = pattern.circles[circleIndex]
	if circle == nil then
		return
	end
	circle.rating = ratingIndex
	if circle.state == "active" or circle.state == "waiting" then
		circle.state = "gone"
		circle.holder.Visible = false
	end
	-- P2-UI Kampf 09.12.2026: Bewertung als Blase (Pille mit Farbe, dickem Rand und Glanz) statt nur Text.
	-- Texte Settings.kampf.texts.perfect/good/missed, Farben Settings.kampf.bubble.
	local KB = Settings.kampf.bubble
	local KT = Settings.kampf.texts
	local text, bubbleColor
	if ratingIndex == Rules.RATING_PERFECT then
		text, bubbleColor = KT.perfect, KB.perfect
		playSound("comboPerfect")
		-- Perfekt: goldene Sternexplosion (Settings.combo.fx.perfect) hinter der Bewertungs-Blase
		if S.fx ~= nil and S.fx.perfect ~= nil then
			flipbook(self.root, S.fx.perfect, circle.x, circle.y, circle.diameter * (S.fx.perfect.scale or 3.6), 59)
		end
	elseif ratingIndex == Rules.RATING_GOOD then
		text, bubbleColor = KT.good, KB.good
		playSound("comboGood")
	else
		text, bubbleColor = KT.missed, KB.missed
		playSound("comboMiss")
	end
	local viewport = if Workspace.CurrentCamera ~= nil then Workspace.CurrentCamera.ViewportSize else Vector2.new(1280, 720)
	local k = math.clamp(math.min(viewport.X, viewport.Y) / 760, 0.7, 1.6)
	local bubble: Frame = Util.create("Frame", {
		Name = "Rating",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(circle.x, circle.y),
		Size = UDim2.fromOffset(KB.width, KB.height),
		BackgroundColor3 = bubbleColor,
		ZIndex = 60,
		Parent = self.root,
	})
	Util.round(bubble)
	Util.stroke(bubble, C.outline, 3)
	Util.create("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200)),
		Parent = bubble,
	})
	local gloss = Util.create("Frame", {
		Name = "Gloss",
		Position = UDim2.new(0, 8, 0, 3),
		Size = UDim2.new(1, -16, 0.38, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.55,
		ZIndex = 61,
		Parent = bubble,
	})
	Util.round(gloss)
	local label = Util.label(text, {
		Name = "Text",
		Font = Settings.fonts.title,
		TextColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 62,
		outline = 2.5,
		Parent = bubble,
	}, KB.textSize)
	local scale: UIScale = Util.create("UIScale", { Scale = 0.6 * k, Parent = bubble })
	Util.tween(scale, 0.15, { Scale = (if ratingIndex == Rules.RATING_PERFECT then 1.2 else 1.05) * k }, Enum.EasingStyle.Back)
	Util.tween(bubble, S.ratingShowSeconds, {
		Position = UDim2.fromScale(circle.x, circle.y - 0.07),
		BackgroundTransparency = 1,
	}, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0.25)
	Util.fadeText(label, S.ratingShowSeconds, 1, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0.25)
	task.delay(S.ratingShowSeconds + 0.3, function()
		bubble:Destroy()
	end)
end

--- Jede Frame: Kreise einblenden, Ringe schliessen, Kreise ablaufen lassen.
function ComboView:update(now: number)
	local pattern: Pattern? = self.pattern
	if pattern == nil then
		return
	end
	local open = 0
	for _, circle in pattern.circles do
		if circle.state == "waiting" and now >= circle.appearAt then
			circle.state = "active"
			circle.holder.Visible = true
			-- Kampf-Sounds 11.12.2026: leiser Ton beim Erscheinen (Config/Sounds comboAppear)
			playSound("comboAppear")
			circle.scale.Scale = 0.6
			Util.tween(circle.scale, 0.12, { Scale = 1 }, Enum.EasingStyle.Back)
			-- Erscheinen: goldener Ring-Ping (Settings.combo.fx.appear) hinter dem Kreis
			if S.fx ~= nil and S.fx.appear ~= nil then
				flipbook(self.root, S.fx.appear, circle.x, circle.y, circle.diameter * (S.fx.appear.scale or 2.2), circle.holder.ZIndex - 2)
			end
		end
		if circle.state == "active" then
			local remaining = circle.hitAt - now
			local k = math.clamp(remaining / math.max(pattern.approach, 0.05), 0, 1)
			local size = 1 + (S.approachRingScale - 1) * k
			circle.ring.Size = UDim2.fromScale(size, size)
			local off = math.abs(remaining)
			if off <= pattern.perfectWindow then
				circle.ringStroke.Color = C.ratingPerfect
			elseif off <= pattern.hitWindow then
				circle.ringStroke.Color = C.ratingGood
			else
				circle.ringStroke.Color = C.text
			end
			if remaining < 0 then
				local fade = math.clamp(-remaining / math.max(pattern.hitWindow, 0.05), 0, 1)
				circle.button.BackgroundTransparency = 0.6 * fade
			end
			if now > circle.expireAt then
				circle.state = "gone"
				circle.holder.Visible = false
			end
		end
		if circle.state == "waiting" or circle.state == "active" then
			open += 1
		end
	end
	if open == 0 and now > pattern.endAt then
		self:clear()
	end
end

--- Muster abbrechen (ComboCancel, Kampfende).
function ComboView:clear()
	local pattern: Pattern? = self.pattern
	self.pattern = nil
	self.title.Visible = false
	self.hint.Visible = false
	if pattern ~= nil then
		for _, circle in pattern.circles do
			circle.holder:Destroy()
		end
	end
end

function ComboView:destroy()
	self:clear()
	self.root:Destroy()
end

return ComboView
