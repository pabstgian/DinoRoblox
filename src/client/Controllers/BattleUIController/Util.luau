--!strict
--[[
	BattleUIController/Util.luau – kleine, private UI-Helfer der Kampf-UI (Agent 26).

	Die Kampf-UI hat eigene ScreenGuis (DisplayOrder 30/32/35, ohne den UIScale des Menüs) und baut ihre
	Fenster, Knöpfe und Balken hiermit – im Roblox-Stil der UI-Stil-Runde 08.12.2026 (UI/Theme.luau):
	runde Ecken, dicker dunkler Rand, Farbverlauf, weisse Schrift mit dunklem Text-Rand, federnde Knöpfe.
	UI/Kit.luau wird verzögert mit pcall geladen (Util.getKit) und nur für Kit.bounce, Kit.popIn und
	Kit.confetti benutzt; fehlt es, gibt es hier einen einfachen Ersatz.
	Ausserdem: Namen und Farben aus Shared.Config (Dino, Hybrid, Boss, Seltenheit, Variante, Modus),
	Zahl- und Zeitformat, ein einfacher Aufräum-Behälter (Bin).
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)

local function loadShared(...: string): any
	local node: Instance = ReplicatedStorage:WaitForChild("Shared")
	for _, name in { ... } do
		node = node:WaitForChild(name)
	end
	return (require :: any)(node)
end

local Config = loadShared("Config")
local GameData: any = nil
do
	local ok, result = pcall(loadShared, "Data")
	if ok then
		GameData = result
	end
end
-- 12.12.2026: Kreaturen der Trainer-Teams (Shared/Data/CreatureStats.luau): Name und abgeschaute Spezial
local CreatureStats: any = nil
do
	local ok, result = pcall(loadShared, "Data", "CreatureStats")
	if ok then
		CreatureStats = result
	end
end

local C = Settings.colors
local T = Settings.texts
local ST = Settings.style

local Util = {}

Util.Config = Config
Util.GameData = GameData
Util.loadShared = loadShared

---------------------------------------------------------------------------
-- Gemeinsames Aussehen (UI/Theme über Settings, UI/Kit verzögert mit pcall)
---------------------------------------------------------------------------

--- Das geladene UI/Theme (oder nil, dann gelten die Ersatz-Werte aus Settings).
Util.Theme = Settings.Theme

local kitModule: any = nil
local kitTried = false

--- UI/Kit (verzögert, pcall). nil, wenn es fehlt oder beim Laden einen Fehler wirft.
function Util.getKit(): any
	if kitTried then
		return kitModule
	end
	kitTried = true
	local controllers = script.Parent and script.Parent.Parent
	local client = controllers and controllers.Parent
	local uiFolder = client and client:FindFirstChild("UI")
	local module = uiFolder and uiFolder:FindFirstChild("Kit")
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module :: ModuleScript)
	if ok and type(result) == "table" then
		kitModule = result
	end
	return kitModule
end

--- Emoji-Icon aus Settings.icons ("" wenn unbekannt).
function Util.icon(key: string): string
	return (Settings.icons :: any)[key] or ""
end

local HEAVY_FONTS: { [Enum.Font]: boolean } = {
	[Enum.Font.GothamBold] = true,
	[Enum.Font.GothamBlack] = true,
	[Enum.Font.FredokaOne] = true,
	[Enum.Font.SourceSansBold] = true,
	[Enum.Font.LuckiestGuy] = true,
}

local function luminance(color: Color3): number
	return 0.299 * color.R + 0.587 * color.G + 0.114 * color.B
end

--- Dicke des Text-Rands für eine Schriftgrösse (Theme.textStroke).
function Util.strokeThickness(textSize: number): number
	local s = ST.textStroke
	return math.clamp(textSize * s.factor, s.min, s.max)
end

---------------------------------------------------------------------------
-- Instanzen
---------------------------------------------------------------------------

--- Neue Instanz mit Eigenschaften (Parent wird zuletzt gesetzt).
function Util.create(className: string, props: { [string]: any }?, children: { Instance }?): any
	local inst: any = Instance.new(className)
	local parent: Instance? = nil
	if props ~= nil then
		for key, value in props do
			if key == "Parent" then
				parent = value
			else
				inst[key] = value
			end
		end
	end
	if children ~= nil then
		for _, child in children do
			child.Parent = inst
		end
	end
	if parent ~= nil then
		inst.Parent = parent
	end
	return inst
end

function Util.corner(parent: Instance, radius: number?): UICorner
	return Util.create("UICorner", { CornerRadius = UDim.new(0, radius or 10), Parent = parent })
end

--- Runde Ecken mit halber Höhe (Kreis bzw. Pille).
function Util.round(parent: Instance): UICorner
	return Util.create("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = parent })
end

function Util.stroke(parent: Instance, color: Color3, thickness: number?, transparency: number?): UIStroke
	return Util.create("UIStroke", {
		Color = color,
		Thickness = thickness or 2,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
		Parent = parent,
	})
end

local FALLBACK_GRADIENTS: { [string]: ColorSequence } = {
	button = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(240, 240, 240)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 190, 190)),
	}),
	panel = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 205, 205)),
	bar = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(236, 236, 236)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(160, 160, 160)),
	}),
}

--[[
	Farbverlauf von oben (volle Farbe) nach unten (dunkler). UIGradient multipliziert die Farbe des Objekts.
	kind = "button" | "panel" | "bar" (Theme.gradients.button / .panel, sonst eigener Ersatz) oder eine ColorSequence.
	Achtung: ein Objekt hat nur einen wirksamen UIGradient (der Super-Knopf benutzt seinen für die Füllung).
]]
function Util.gradient(parent: Instance, kind: any?): UIGradient
	local sequence: ColorSequence = FALLBACK_GRADIENTS.button
	if typeof(kind) == "ColorSequence" then
		sequence = kind
	else
		local key: string = if type(kind) == "string" then kind else "button"
		sequence = FALLBACK_GRADIENTS[key] or FALLBACK_GRADIENTS.button
		local theme = Util.Theme
		if key ~= "bar" and theme ~= nil and type(theme.gradients) == "table" and typeof(theme.gradients[key]) == "ColorSequence" then
			sequence = theme.gradients[key]
		end
	end
	return Util.create("UIGradient", {
		Name = "Shade",
		Color = sequence,
		Rotation = 90,
		Parent = parent,
	})
end

--[[
	Dunkler Text-Rand (Roblox-Stil). Hat das Objekt schon einen Rahmen (UIStroke Border), nimmt es den
	alten TextStroke (1 px), sonst einen UIStroke "Contextual" mit dem Namen "TextOutline" (dicker, rund).
	Wie Kit: zwei UIStrokes an einem Objekt werden vermieden.
]]
function Util.outline(obj: Instance, thickness: number?, color: Color3?): UIStroke?
	local target: any = obj
	local strokeColor = color or C.outline
	local hasBorder = false
	for _, child in obj:GetChildren() do
		if child:IsA("UIStroke") and child.Name ~= "TextOutline" and child.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
			hasBorder = true
		end
	end
	if hasBorder then
		target.TextStrokeColor3 = strokeColor
		target.TextStrokeTransparency = 0
		return nil
	end
	local existing = obj:FindFirstChild("TextOutline")
	if existing ~= nil and existing:IsA("UIStroke") then
		existing.Color = strokeColor
		if thickness ~= nil then
			existing.Thickness = thickness
		end
		return existing
	end
	local stroke: UIStroke = Util.create("UIStroke", {
		Name = "TextOutline",
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		LineJoinMode = Enum.LineJoinMode.Round,
		Color = strokeColor,
		Thickness = thickness or Util.strokeThickness(target.TextSize),
		Transparency = 0,
		Parent = obj,
	})
	target.TextStrokeTransparency = 1
	return stroke
end

--- Text und Text-Rand sofort auf eine Transparenz setzen (0 = sichtbar, 1 = unsichtbar).
function Util.setTextTransparency(obj: Instance, value: number)
	local target: any = obj
	target.TextTransparency = value
	local outline = obj:FindFirstChild("TextOutline")
	if outline ~= nil and outline:IsA("UIStroke") then
		outline.Transparency = value
	end
end

--- Text und Text-Rand weich ein- oder ausblenden (to = Ziel-Transparenz).
--- STUDIO-TEST: Wird der Contextual-Rand beim Ausblenden sauber mit ausgeblendet (kein Rand ohne Text)?
function Util.fadeText(
	obj: Instance,
	seconds: number,
	to: number,
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?,
	delaySeconds: number?
)
	local target: any = obj
	local props: { [string]: any } = { TextTransparency = to }
	if to >= 1 and target.TextStrokeTransparency < 1 then
		props.TextStrokeTransparency = 1
	end
	Util.tween(obj, seconds, props, style, direction, delaySeconds)
	local outline = obj:FindFirstChild("TextOutline")
	if outline ~= nil and outline:IsA("UIStroke") then
		Util.tween(outline, seconds, { Transparency = to }, style, direction, delaySeconds)
	end
end

--- Hover/Drücken-Federung (Kit.bounce, sonst eigener UIScale "PressScale"). Nicht für Knöpfe mit eigenem UIScale.
function Util.bounce(button: GuiButton)
	if button:FindFirstChildOfClass("UIScale") ~= nil then
		return
	end
	local kit = Util.getKit()
	if kit ~= nil and type(kit.bounce) == "function" then
		local ok = pcall(kit.bounce, button, ST.hoverScale, ST.pressScale)
		if ok then
			return
		end
	end
	local scale: UIScale = Util.create("UIScale", { Name = "PressScale", Parent = button })
	local function go(target: number)
		TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = target }):Play()
	end
	button.MouseButton1Down:Connect(function()
		go(ST.pressScale)
	end)
	button.MouseButton1Up:Connect(function()
		go(1)
	end)
	button.MouseLeave:Connect(function()
		go(1)
	end)
end

--- Aufspringen (Kit.popIn, sonst eigener UIScale "PopScale").
function Util.popIn(obj: GuiObject, from: number?, seconds: number?)
	local kit = Util.getKit()
	if kit ~= nil and type(kit.popIn) == "function" then
		local ok = pcall(kit.popIn, obj, from or ST.popFrom, seconds or ST.popSeconds)
		if ok then
			return
		end
	end
	local scale = obj:FindFirstChild("PopScale")
	if scale == nil or not scale:IsA("UIScale") then
		scale = Util.create("UIScale", { Name = "PopScale", Parent = obj })
	end
	local s = scale :: UIScale
	s.Scale = from or ST.popFrom
	TweenService:Create(s, TweenInfo.new(seconds or ST.popSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
end

local CONFETTI_COLORS = {
	Color3.fromRGB(255, 80, 80),
	Color3.fromRGB(255, 200, 40),
	Color3.fromRGB(80, 220, 100),
	Color3.fromRGB(60, 170, 255),
	Color3.fromRGB(190, 110, 255),
	Color3.fromRGB(255, 120, 210),
}

--[[
	Konfetti über `parent` (Sieg). Kit.confetti, sonst ein kleiner eigener Effekt. parent sollte eine eigene,
	bildschirmgrosse Ebene ganz vorn sein (nicht aktiv, blockiert keine Klicks).
	STUDIO-TEST: Leistung auf schwachen Handys.
]]
function Util.confetti(parent: Instance, count: number?)
	local kit = Util.getKit()
	if kit ~= nil and type(kit.confetti) == "function" then
		local ok = pcall(kit.confetti, { parent = parent, count = count, stars = 12 })
		if ok then
			return
		end
	end
	local holder: Frame = Util.create("Frame", {
		Name = "Confetti",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ClipsDescendants = true,
		ZIndex = 50,
		Parent = parent,
	})
	local rng = Random.new()
	local seconds = 2.2
	for index = 1, count or 50 do
		local startX = rng:NextNumber(0, 1)
		local piece: Frame = Util.create("Frame", {
			BackgroundColor3 = CONFETTI_COLORS[(index % #CONFETTI_COLORS) + 1],
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(startX, rng:NextNumber(-0.15, -0.02)),
			Size = UDim2.fromOffset(rng:NextInteger(7, 11), rng:NextInteger(12, 18)),
			Rotation = rng:NextNumber(0, 360),
			ZIndex = 51,
			Parent = holder,
		})
		Util.corner(piece, 2)
		TweenService:Create(piece, TweenInfo.new(seconds * rng:NextNumber(0.7, 1.1), Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromScale(startX + rng:NextNumber(-0.18, 0.18), 1.1),
			Rotation = piece.Rotation + rng:NextNumber(-540, 540),
		}):Play()
	end
	task.delay(seconds * 1.2 + 0.2, function()
		holder:Destroy()
	end)
end

--- Höhe der Roblox-Leiste oben (die Kampf-ScreenGuis haben IgnoreGuiInset = true; die HUD rückt darunter).
--- STUDIO-TEST: Wert mit der neuen Roblox-Leiste (58) und auf dem Handy prüfen.
function Util.topInset(): number
	local ok, topLeft = pcall(function(): Vector2
		local inset = GuiService:GetGuiInset()
		return inset
	end)
	if ok and typeof(topLeft) == "Vector2" then
		return math.max(topLeft.Y, 0) + ST.topMargin
	end
	return 36 + ST.topMargin
end

function Util.padding(parent: Instance, px: number): UIPadding
	local pad = UDim.new(0, px)
	return Util.create("UIPadding", {
		PaddingTop = pad,
		PaddingBottom = pad,
		PaddingLeft = pad,
		PaddingRight = pad,
		Parent = parent,
	})
end

function Util.list(
	parent: Instance,
	direction: Enum.FillDirection,
	gapPx: number?,
	hAlign: Enum.HorizontalAlignment?,
	vAlign: Enum.VerticalAlignment?
): UIListLayout
	return Util.create("UIListLayout", {
		FillDirection = direction,
		Padding = UDim.new(0, gapPx or 0),
		HorizontalAlignment = hAlign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = vAlign or Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = parent,
	})
end

function Util.sizeLimit(parent: Instance, minSize: Vector2?, maxSize: Vector2?): UISizeConstraint
	return Util.create("UISizeConstraint", {
		MinSize = minSize or Vector2.new(0, 0),
		MaxSize = maxSize or Vector2.new(math.huge, math.huge),
		Parent = parent,
	})
end

--[[
	Textfeld (TextScaled, mit Höchstgrösse). Zusätzliche Eigenschaften überschreiben die Standards.
	Roblox-Stil: fette, helle Schrift ab Settings.style.textStroke.minSize (gemessen an maxText) bekommt
	automatisch einen dunklen Text-Rand (Util.outline). Zusatz-Schlüssel in props (keine Eigenschaft):
	    outline = true (erzwingen) | false (nie) | Zahl (Dicke)
]]
function Util.label(text: string, props: { [string]: any }?, maxText: number?): TextLabel
	local label: TextLabel = Util.create("TextLabel", {
		BackgroundTransparency = 1,
		Font = Settings.fonts.body,
		TextColor3 = C.text,
		TextStrokeColor3 = C.outline,
		TextScaled = true,
		TextWrapped = true,
		Text = text,
		Size = UDim2.fromScale(1, 1),
	})
	local size = maxText or Settings.textSize.normal
	local outlineSpec: any = nil
	local parent: Instance? = nil
	if props ~= nil then
		for key, value in props do
			if key == "Parent" then
				parent = value
			elseif key == "outline" then
				outlineSpec = value
			else
				(label :: any)[key] = value
			end
		end
	end
	Util.create("UITextSizeConstraint", { MaxTextSize = size, MinTextSize = 6, Parent = label })
	if outlineSpec ~= false then
		local wanted = outlineSpec ~= nil
			or (
				HEAVY_FONTS[label.Font] == true
				and size >= ST.textStroke.minSize
				and label.TextTransparency < 0.5
				and luminance(label.TextColor3) > 0.5
			)
		if wanted then
			Util.outline(label, if type(outlineSpec) == "number" then outlineSpec else Util.strokeThickness(size))
		end
	end
	if parent ~= nil then
		label.Parent = parent
	end
	return label
end

--[[
	Knopf im Roblox-Stil (wie Kit.button): runde Ecken, dicker dunkler Rand (Theme.colors.outline, 3),
	Farbverlauf, weisse FredokaOne-Schrift mit dunklem Rand, federt beim Drücken. Mindestens 48 px hoch.
	onClick läuft in einem eigenen Thread (darf warten).
]]
function Util.button(text: string, props: { [string]: any }?, onClick: (() -> ())?, maxText: number?): TextButton
	local button: TextButton = Util.create("TextButton", {
		BackgroundColor3 = C.button,
		AutoButtonColor = true,
		Font = Settings.fonts.title,
		TextColor3 = C.text,
		TextStrokeColor3 = C.outline,
		TextStrokeTransparency = 0,
		TextScaled = true,
		Text = text,
		Size = UDim2.new(1, 0, 0, 48),
	})
	Util.corner(button, ST.corner.m)
	Util.stroke(button, C.outline, ST.stroke.button)
	Util.gradient(button, "button")
	Util.create("UITextSizeConstraint", { MaxTextSize = maxText or Settings.textSize.button, MinTextSize = 8, Parent = button })
	Util.create("UIPadding", {
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
		PaddingTop = UDim.new(0, 5),
		PaddingBottom = UDim.new(0, 5),
		Parent = button,
	})
	local parent: Instance? = nil
	if props ~= nil then
		for key, value in props do
			if key == "Parent" then
				parent = value
			else
				(button :: any)[key] = value
			end
		end
	end
	Util.bounce(button)
	if onClick ~= nil then
		button.Activated:Connect(function()
			onClick()
		end)
	end
	if parent ~= nil then
		button.Parent = parent
	end
	return button
end

--[[
	Runde Fläche im Roblox-Stil (Karte, Panel, Pille): Farbe, Ecken, dicker dunkler Rand, leichter Verlauf.
	opts = { color?, transparency?, corner? (Zahl; "round" = Pille), stroke? (Dicke, 0 = ohne),
	strokeColor?, gradient? (false = ohne) } plus Instanz-Eigenschaften in props.
]]
function Util.panel(props: { [string]: any }, opts: { [string]: any }?): Frame
	local o: { [string]: any } = opts or {}
	local frame: Frame = Util.create("Frame", {
		BackgroundColor3 = o.color or C.panelDark,
		BackgroundTransparency = o.transparency or 0,
		BorderSizePixel = 0,
	})
	local parent: Instance? = nil
	for key, value in props do
		if key == "Parent" then
			parent = value
		else
			(frame :: any)[key] = value
		end
	end
	if o.corner == "round" then
		Util.round(frame)
	else
		Util.corner(frame, if type(o.corner) == "number" then o.corner else ST.corner.m)
	end
	local thickness: number = if type(o.stroke) == "number" then o.stroke else ST.stroke.card
	if thickness > 0 then
		Util.stroke(frame, o.strokeColor or C.outline, thickness)
	end
	if o.gradient ~= false then
		Util.gradient(frame, "panel")
	end
	if parent ~= nil then
		frame.Parent = parent
	end
	return frame
end

export type Bar = {
	frame: Frame,
	fill: Frame,
	trail: Frame?,
	label: TextLabel?,
	value: number,
	set: (value: number, text: string?) -> (),
	setInstant: (value: number, text: string?) -> (),
	setColor: (color: Color3) -> (),
}

--[[
	Balken (HP, Ladung, Super). opts = { color, trail = Farbe?, text = boolean?, size, position?,
	anchor?, layoutOrder?, parent?, corner? (Zahl; "round" = Pille), stroke? (Rand-Dicke, dunkler Rand),
	gloss? (heller Glanzstreifen), reverse? (füllt von rechts, für die Gegner-Seite), back? (Hintergrund),
	maxText?, outline? (Text-Rand der Beschriftung, wie Util.label) }.
	set() bewegt den Balken weich (HP mit Nachlauf), setInstant() setzt ihn sofort (für Werte, die jede
	Frame neu gerechnet werden).
]]
function Util.bar(opts: { [string]: any }): Bar
	local frame: Frame = Util.create("Frame", {
		BackgroundColor3 = opts.back or C.barBack,
		BorderSizePixel = 0,
		Size = opts.size or UDim2.fromScale(1, 1),
		Position = opts.position or UDim2.new(),
		AnchorPoint = opts.anchor or Vector2.zero,
		LayoutOrder = opts.layoutOrder or 0,
		ClipsDescendants = false,
	})
	local function shape(target: Instance)
		if opts.corner == "round" then
			Util.round(target)
		else
			Util.corner(target, if type(opts.corner) == "number" then opts.corner else 6)
		end
	end
	shape(frame)
	if type(opts.stroke) == "number" and opts.stroke > 0 then
		Util.stroke(frame, C.outline, opts.stroke)
	end
	local reverse = opts.reverse == true
	local fillAnchor = if reverse then Vector2.new(1, 0) else Vector2.zero
	local fillPosition = if reverse then UDim2.fromScale(1, 0) else UDim2.new()
	local trail: Frame? = nil
	if opts.trail ~= nil then
		local t: Frame = Util.create("Frame", {
			BackgroundColor3 = opts.trail,
			BorderSizePixel = 0,
			AnchorPoint = fillAnchor,
			Position = fillPosition,
			Size = UDim2.fromScale(1, 1),
			Parent = frame,
		})
		shape(t)
		trail = t
	end
	local fill: Frame = Util.create("Frame", {
		BackgroundColor3 = opts.color or C.good,
		BorderSizePixel = 0,
		AnchorPoint = fillAnchor,
		Position = fillPosition,
		Size = UDim2.fromScale(1, 1),
		Parent = frame,
	})
	shape(fill)
	Util.gradient(fill, "bar")
	if opts.gloss then
		local gloss: Frame = Util.create("Frame", {
			Name = "Gloss",
			BackgroundColor3 = C.text, -- weisser Glanz
			BackgroundTransparency = 0.72,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.12),
			Size = UDim2.fromScale(0.94, 0.3),
			ZIndex = 2,
			Parent = fill,
		})
		Util.round(gloss)
	end
	local label: TextLabel? = nil
	if opts.text then
		label = Util.label("", {
			Font = Settings.fonts.number,
			TextStrokeTransparency = 0.3,
			ZIndex = 3,
			outline = opts.outline,
			Parent = frame,
		}, opts.maxText or Settings.textSize.small)
	end

	local bar: any = { frame = frame, fill = fill, trail = trail, label = label, value = 1 }
	local trailTween: Tween? = nil

	function bar.setInstant(value: number, text: string?)
		local v = math.clamp(if value == value then value else 0, 0, 1)
		bar.value = v
		fill.Size = UDim2.fromScale(v, 1)
		fill.Visible = v > 0.001
		if trail ~= nil then
			if trailTween ~= nil then
				trailTween:Cancel()
				trailTween = nil
			end
			trail.Size = UDim2.fromScale(v, 1)
			trail.Visible = v > 0.001
		end
		if label ~= nil and text ~= nil then
			label.Text = text
		end
	end

	function bar.set(value: number, text: string?)
		local v = math.clamp(if value == value then value else 0, 0, 1)
		local before = bar.value
		bar.value = v
		fill.Visible = v > 0.001
		TweenService:Create(fill, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromScale(v, 1),
		}):Play()
		if trail ~= nil then
			if trailTween ~= nil then
				trailTween:Cancel()
			end
			if v < before then
				trail.Visible = true
				local tween = TweenService:Create(
					trail,
					TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.3),
					{ Size = UDim2.fromScale(v, 1) }
				)
				trailTween = tween
				tween:Play()
			else
				trail.Size = UDim2.fromScale(v, 1)
				trail.Visible = v > 0.001
			end
		end
		if label ~= nil and text ~= nil then
			label.Text = text
		end
	end

	function bar.setColor(color: Color3)
		fill.BackgroundColor3 = color
	end

	if opts.parent ~= nil then
		frame.Parent = opts.parent
	end
	return bar
end

function Util.tween(
	inst: Instance,
	seconds: number,
	props: { [string]: any },
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?,
	delaySeconds: number?
): Tween
	local tween = TweenService:Create(
		inst,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out, 0, false, delaySeconds or 0),
		props
	)
	tween:Play()
	return tween
end

---------------------------------------------------------------------------
-- Aufräumen
---------------------------------------------------------------------------

export type Bin = {
	add: (item: any) -> any,
	clean: () -> (),
}

--- Sammelt Verbindungen, Instanzen, Funktionen und Objekte mit :destroy() zum gemeinsamen Aufräumen.
function Util.newBin(): Bin
	local items: { any } = {}
	local bin: any = {}
	function bin.add(item: any): any
		table.insert(items, item)
		return item
	end
	function bin.clean()
		for index = #items, 1, -1 do
			local item = items[index]
			items[index] = nil
			local kind = typeof(item)
			if kind == "RBXScriptConnection" then
				item:Disconnect()
			elseif kind == "Instance" then
				pcall(function()
					item:Destroy()
				end)
			elseif kind == "function" then
				pcall(item)
			elseif kind == "table" and type(item.destroy) == "function" then
				pcall(item.destroy, item)
			end
		end
	end
	return bin
end

---------------------------------------------------------------------------
-- Format
---------------------------------------------------------------------------

--- 12345 -> "12'345" (Schreibweise wie in den Dokumenten).
function Util.formatNumber(value: number): string
	if value ~= value then
		return "0"
	end
	-- 20.12.2026: Drachenwelt, ab 1 Milliarde kurz ("1,25B"), sonst passt die Zahl nicht in Balken und Treffer
	if math.abs(value) >= 1e9 then
		return (require(game:GetService("ReplicatedStorage").Shared.Config.Luck) :: any).formatStat(value)
	end
	local digits = tostring(math.floor(math.abs(value) + 0.5))
	local grouped = string.gsub(string.reverse(digits), "(%d%d%d)", "%1'")
	local out = string.reverse(grouped)
	if string.sub(out, 1, 1) == "'" then
		out = string.sub(out, 2)
	end
	return (if value < 0 then "-" else "") .. out
end

--- Sekunden -> "m:ss".
function Util.formatTime(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

---------------------------------------------------------------------------
-- Namen und Farben
---------------------------------------------------------------------------

function Util.dinoName(dinoId: string?): string
	if type(dinoId) ~= "string" then
		return T.teamUnknownDino
	end
	local def = Config.Dinos.get(dinoId)
	if def ~= nil then
		return def.displayName
	end
	local hybrid = Config.Hybrids.get(dinoId)
	if hybrid ~= nil then
		return hybrid.displayName
	end
	local creature = if CreatureStats ~= nil then CreatureStats.get(dinoId) else nil
	if creature ~= nil then
		return creature.displayName
	end
	return dinoId
end

--- Name eines Kämpfers aus der Start-Nachricht (Boss: Boss-Name).
function Util.fighterName(dino: any): string
	if type(dino) ~= "table" then
		return T.teamUnknownDino
	end
	if type(dino.boss) == "table" and type(dino.boss.displayName) == "string" then
		return dino.boss.displayName
	end
	return Util.dinoName(dino.id)
end

function Util.rarityColor(rarityId: string?): Color3
	if type(rarityId) == "string" then
		local def = Config.Rarities.get(rarityId)
		if def ~= nil then
			return def.color
		end
	end
	return C.textDim
end

function Util.rarityName(rarityId: string?): string
	if type(rarityId) == "string" then
		local def = Config.Rarities.get(rarityId)
		if def ~= nil then
			return def.displayName
		end
	end
	return ""
end

--- Anzeigename einer Variante ("" für None).
function Util.variantName(variantId: string?): string
	if type(variantId) ~= "string" or variantId == "None" then
		return ""
	end
	local def = Config.Variants.get(variantId)
	if def ~= nil then
		return def.displayName
	end
	return variantId
end

function Util.variantColor(variantId: string?): Color3
	if type(variantId) == "string" then
		local def = Config.Variants.get(variantId)
		if def ~= nil then
			return def.color
		end
	end
	return C.text
end

--- Name der Spezialfähigkeit eines Kämpfers (Boss: aus Config.Battle.bossRaid).
--- attackId (21.12.2026): laufende Attacke eines Event-Bosses mit mehreren Attacken (Zusatzfeld im Kampf-Ereignis).
function Util.specialName(dino: any, attackId: any?): string
	if type(dino) ~= "table" then
		return T.special
	end
	if type(attackId) == "string" and type(dino.boss) == "table" then
		local boss: any = Config.Battle.getBoss(dino.boss.id)
		if boss ~= nil and type(boss.specials) == "table" then
			for _, special in boss.specials do
				if special.id == attackId then
					return special.name
				end
			end
			if type(boss.superSpecial) == "table" and boss.superSpecial.id == attackId then
				return boss.superSpecial.name
			end
		end
	end
	if type(dino.boss) == "table" and type(dino.boss.id) == "string" then
		local boss = Config.Battle.getBoss(dino.boss.id)
		if boss ~= nil then
			return boss.special.name
		end
	end
	if GameData ~= nil and type(dino.id) == "string" and type(GameData.getSpecial) == "function" then
		local ok, special = pcall(GameData.getSpecial, dino.id)
		if ok and type(special) == "table" and type(special.name) == "string" then
			return special.name
		end
	end
	if CreatureStats ~= nil and GameData ~= nil and type(dino.id) == "string" then
		local ok, special = pcall(CreatureStats.special, dino.id, GameData.DinoStats, GameData.Balance)
		if ok and type(special) == "table" and type(special.name) == "string" then
			return special.name
		end
	end
	return T.special
end

--- Anzeigename eines Modus ("Ranked1v1" -> "1v1").
function Util.modeName(modeKey: string?): string
	local key = if type(modeKey) == "string" then Config.Battle.resolveMode(modeKey) else nil
	if key ~= nil then
		return (Config.Battle.modes :: any)[key].displayName
	end
	-- Eier statt Packs 09.12.2026: Trainer-Kampf, auch ohne Eintrag in Config.Battle.modes
	if modeKey == "Trainer" then
		return T.trainerTab
	end
	return ""
end

function Util.arenaName(arenaType: string?): string
	local style = if type(arenaType) == "string" then (Settings.arena.styles :: any)[arenaType] else nil
	if style ~= nil then
		return style.displayName
	end
	return T.arenaFallback
end

--- HP-Farbe nach Anteil.
function Util.hpColor(fraction: number): Color3
	if fraction > 0.5 then
		return C.hpHigh
	elseif fraction > 0.22 then
		return C.hpMid
	end
	return C.hpLow
end

---------------------------------------------------------------------------
-- Geräte
---------------------------------------------------------------------------

--- Handy/Tablet ohne Tastatur.
function Util.isTouch(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

function Util.hasKeyboard(): boolean
	return UserInputService.KeyboardEnabled
end

function Util.hasGamepad(): boolean
	return UserInputService.GamepadEnabled
end

return Util
