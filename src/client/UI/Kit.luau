--!strict
--[[
	UI/Kit.luau – gemeinsame Bausteine für alle Menüs (Agent 28).

	Alles wird per Code gebaut (keine Studio-Assets). Alle Masse sind "virtuelle Pixel": das ganze Menü hängt
	an einem UIScale (Kit.getScale), der auf dem Handy grösser ist als am PC. Farben/Schrift: UI/Theme.luau.

	WICHTIG: Alle Handles (Fenster, Raster, Tabs ...) sind Tabellen mit Funktionen OHNE self. Aufruf mit PUNKT:
	    local win = Kit.window({ title = "Test" })
	    win.open()  win.close()  win.setTitle("Neu")        -- nicht win:open()

	Überblick
	  Kit.new(className, props, parent)   Instanz bauen. Zusatz-Schlüssel in props:
	                                      corner = 8, stroke = Color3 | {color, thickness, transparency},
	                                      pad = 8 | {l, r, t, b}, list = {dir="V"|"H", gap, ha, va, wrap},
	                                      grid = {cell = Vector2, gap, ha}, onClick = function,
	                                      gradient = true | ColorSequence | {Color3, Color3} | {color, rotation, transparency},
	                                      textStroke = true | false | Color3 | {color, thickness, transparency}
	                                      (Text-Rand; ohne Angabe automatisch bei fetter, heller Schrift ab 15 px)
	  Stil (UI-Stil-Runde 08.12.2026, Roblox-Stil): Knöpfe rund mit dickem dunklem Rand und Verlauf, springen beim
	  Hover/Drücken (UIScale "PressScale"), Fenster springen auf (Pop-in), Titel in FredokaOne mit Rand,
	  Karten ab Legendär mit Glanz. Neue Helfer: Kit.icon, Kit.iconButton, Kit.statPill, Kit.bounce, Kit.popIn,
	  Kit.shine, Kit.confetti, Kit.outline. Regeln: docs/systeme/Menus.md Abschnitt 2a.
	  Kit.getGui()                       ScreenGui "DinoMenus" (wird beim ersten Aufruf angelegt)
	  Kit.getLayer("hud"|"windows"|"overlay"|"toasts"|"tooltip")   Ebene (Frame) im ScreenGui
	                                      ("toasts" liegt im eigenen ScreenGui "DinoToasts", DisplayOrder 100)
	  Kit.window(opts)                    Fenster mit Titel und Schliessen-Knopf  -> Window
	  Kit.button(opts)                    Knopf (primary/secondary/success/danger/ghost)  -> TextButton
	  Kit.setButton(btn, {text, enabled, style})
	  Kit.label(opts), Kit.pill(parent, text, color), Kit.header(parent, text), Kit.statRow(parent, label, value)
	  Kit.scrollList(opts), Kit.scrollGrid(opts)   ScrollingFrame mit Liste / Gitter
	  Kit.pagedGrid(opts)                 Gitter mit Seiten (für viele Dino-Karten)  -> PagedGrid
	  Kit.dinoCard(opts)                  Dino-Karte mit 3D-Vorschau  -> DinoCard
	  Kit.dinoViewport(opts)              nur die 3D-Vorschau (ViewportFrame über DinoBuilder)  -> DinoViewport
	  Kit.tabs(opts), Kit.chip(opts), Kit.toggle(opts), Kit.slider(opts), Kit.textBox(opts), Kit.progress(opts)
	  Kit.tooltip(guiObject, text | function)   Hover (PC) oder langes Drücken (Handy)
	  Kit.toast(text, kind?, seconds?)    Benachrichtigung ("info" | "success" | "error" | "warning")
	  Kit.confirm(opts) / Kit.alert(opts) Bestätigungsdialog (modal)
	  Kit.rainbow(obj, property)          Farbwechsel für Secret / Rainbow
	  Kit.fmt                             Zahlen: int, large, luck, percent, oneIn, mult, duration, longDuration
	  Kit.isMobile(), Kit.isCompact(), Kit.getViewport(), Kit.onViewportChanged(fn)
	  Kit.closeAllWindows(except?)        schliesst alle offenen Kit-Fenster

	Doku mit Beispielen: docs/systeme/Menus.md.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Theme = require(script.Parent.Theme)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DeviceMode = require(Shared:WaitForChild("Modules"):WaitForChild("DeviceMode") :: ModuleScript)
local DinoBuilder = require(Shared:WaitForChild("Modules"):WaitForChild("DinoBuilder") :: ModuleScript)
local Luck = require(ConfigFolder:WaitForChild("Luck") :: ModuleScript)
local DinosConfig = require(ConfigFolder:WaitForChild("Dinos") :: ModuleScript)
local HybridsConfig = require(ConfigFolder:WaitForChild("Hybrids") :: ModuleScript)

local Kit = {}
Kit.Theme = Theme

---------------------------------------------------------------------------
-- Einstellungen (leicht änderbar)
---------------------------------------------------------------------------
Kit.Settings = {
	--- Virtuelle Zielhöhe des Menüs: scale = Bildschirmhöhe / Zielhöhe (begrenzt).
	targetHeightPc = 760,
	targetHeightTouch = 520,
	minScalePc = 0.75,
	minScaleTouch = 0.8,
	maxScale = 1.4,
	--- "Kompakt" (Handy-Layout): virtuelle Breite oder Höhe darunter.
	compactWidth = 780,
	compactHeight = 470,
	--- 3D-Vorschau in Dino-Karten (false = einfache Karten ohne 3D, schneller auf schwachen Handys).
	use3D = true,
	--- Karten pro Seite in Raster mit Seiten (PC / Handy).
	pageSizePc = 24,
	pageSizeTouch = 12,
	--- 3D-Modelle pro Frame (PC / Handy) und Zeitbudget pro Frame in Sekunden.
	buildsPerFramePc = 2,
	buildsPerFrameTouch = 1,
	buildBudgetSeconds = 0.007,
	--- Blickrichtung (3/4 von vorn links oben) und Abstand der Vorschau-Kamera (kleiner = näher).
	cameraDirection = Vector3.new(-0.75, 0.38, -1),
	cameraFov = 32,
	cameraFit = 0.85,
	--- Drehgeschwindigkeit der grossen Vorschau (Radiant pro Sekunde).
	spinSpeed = 0.55,
	--- Benachrichtigungen: höchstens so viele gleichzeitig, Standarddauer.
	maxToasts = 4,
	toastSeconds = 3.5,
	--- 19.12.2026 (Wunsch des Nutzers: Meldungen bleiben zu lange): Faktor auf die Dauer JEDER Meldung und Mindestdauer
	toastTimeFactor = 0.65,
	toastMinSeconds = 2,
	--- Abstand der Meldungen vom oberen Rand (unter der HUD-Leiste mit Währung und Glück).
	toastTop = 6, -- 16.12.2026 (Wunsch des Nutzers: "viel zu tief"): vorher 58
	--- 16.12.2026 (Wunsch des Nutzers): Design der Meldungen (UI/ToastStyles). "A" = Tafel (Mint wie die Tutorial-Tafel,
	--- Icon-Medaille, Zeitleiste), "B" = Bonbon-Zettel (helle Karte auf farbiger Lippe, Band bei Freischaltungen),
	--- "alt" = Stil vom 13.12.2026. Standard A, bis der Nutzer wählt. Auch zur Laufzeit: Kit.setToastStyle("B").
	toastStyle = "A",
	--- Tooltips an/aus. 12.12.2026: AUS, Hover zeigt keine Erklärung mehr (Knöpfe sind selbsterklärend).
	tooltips = false,
	--- Tooltip: Wartezeit am PC / langes Drücken auf dem Handy (Sekunden).
	tooltipDelay = 0.35,
	tooltipTouchHold = 0.4,
	--- Roblox-Stil (08.12.2026): Text-Rand automatisch, Knöpfe springen, Glanz an seltenen Karten, Konfetti-Menge.
	textOutline = true,
	buttonBounce = true,
	shine = true,
	shineSpeed = 0.35, -- Umdrehungen pro Sekunde des Glanz-Verlaufs
	confettiCount = 60,
	confettiSeconds = 2.2,
}

---------------------------------------------------------------------------
-- Geräte und Grösse
---------------------------------------------------------------------------

--- Layout and model budgets follow the resolved mode, independent of input.
function Kit.isMobile(): boolean
	return DeviceMode.isPhone()
end

local guiRoot: ScreenGui? = nil
local rootFrame: Frame? = nil
local uiScale: UIScale? = nil
-- Eigenes ScreenGui für Meldungen (Toasts), damit sie über Zieh- und Kampf-UI liegen (Fehler-Runde B, V5).
local toastGui: ScreenGui? = nil
local toastRoot: Frame? = nil
local toastScale: UIScale? = nil
local layerFrames: { [string]: Frame } = {}
local currentScale = 1
local viewportSize = Vector2.new(1280, 720)
local viewportCallbacks: { (Vector2) -> () } = {}

local function computeScale(screen: Vector2): number
	local s = Kit.Settings
	local touch = Kit.isMobile()
	local target = if touch then s.targetHeightTouch else s.targetHeightPc
	local minScale = if touch then s.minScaleTouch else s.minScalePc
	if screen.Y < 1 then
		return 1
	end
	return math.clamp(screen.Y / target, minScale, s.maxScale)
end

local function updateScale()
	local gui = guiRoot
	local root = rootFrame
	local scaleObj = uiScale
	if gui == nil or root == nil or scaleObj == nil then
		return
	end
	local screen = gui.AbsoluteSize
	if screen.X < 1 or screen.Y < 1 then
		return
	end
	local scale = computeScale(screen)
	currentScale = scale
	scaleObj.Scale = scale
	root.Size = UDim2.fromScale(1 / scale, 1 / scale)
	local tRoot = toastRoot
	local tScale = toastScale
	if tRoot and tScale then
		local toastFactor = math.min(scale, math.max(0.1, (screen.X - 16) / 440))
		tScale.Scale = toastFactor
		tRoot.Size = UDim2.fromScale(1 / toastFactor, 1 / toastFactor)
	end
	viewportSize = Vector2.new(screen.X / scale, screen.Y / scale)
	for _, callback in viewportCallbacks do
		task.spawn(callback, viewportSize)
	end
end

--- Aktueller UIScale-Faktor.
function Kit.getScale(): number
	return currentScale
end

--- Berechnet den UIScale neu (nach einer Änderung von Kit.Settings.targetHeightPc / targetHeightTouch).
function Kit.refreshLayout()
	updateScale()
end

DeviceMode.onChanged(function()
	updateScale()
end)

--- Grösse des Menü-Bereichs in virtuellen Pixeln.
function Kit.getViewport(): Vector2
	return viewportSize
end

--- true, wenn wenig Platz ist (Handy quer): Fenster sollen dann kompakter layouten.
function Kit.isCompact(): boolean
	local s = Kit.Settings
	return viewportSize.X < s.compactWidth or viewportSize.Y < s.compactHeight
end

--- Meldet sich an, wenn sich die virtuelle Bildschirmgrösse ändert. Rückgabe: Funktion zum Abmelden.
function Kit.onViewportChanged(callback: (Vector2) -> ()): () -> ()
	table.insert(viewportCallbacks, callback)
	return function()
		local index = table.find(viewportCallbacks, callback)
		if index then
			table.remove(viewportCallbacks, index)
		end
	end
end

---------------------------------------------------------------------------
-- Instanzen bauen
---------------------------------------------------------------------------

local SPECIAL_KEYS: { [string]: boolean } =
	{ corner = true, stroke = true, pad = true, list = true, grid = true, onClick = true, gradient = true, textStroke = true }

local H_ALIGN: { [string]: Enum.HorizontalAlignment } = {
	Left = Enum.HorizontalAlignment.Left,
	Center = Enum.HorizontalAlignment.Center,
	Right = Enum.HorizontalAlignment.Right,
}
local V_ALIGN: { [string]: Enum.VerticalAlignment } = {
	Top = Enum.VerticalAlignment.Top,
	Center = Enum.VerticalAlignment.Center,
	Bottom = Enum.VerticalAlignment.Bottom,
}

local function addCorner(inst: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
end

local function addStroke(inst: Instance, spec: any): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	if typeof(spec) == "Color3" then
		stroke.Color = spec
		stroke.Thickness = Theme.strokeWidth.thin
	elseif type(spec) == "table" then
		stroke.Color = spec.color or Theme.colors.outline
		stroke.Thickness = spec.thickness or Theme.strokeWidth.thin
		stroke.Transparency = spec.transparency or 0
	else
		stroke.Color = Theme.colors.outline
		stroke.Thickness = Theme.strokeWidth.thin
	end
	stroke.Parent = inst
	return stroke
end

--- Farbverlauf (UIGradient multipliziert die Farbe des Objekts; Standard: oben hell, unten dunkler, Rotation 90).
local function addGradient(inst: Instance, spec: any): UIGradient
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	if typeof(spec) == "ColorSequence" then
		gradient.Color = spec
	elseif type(spec) == "table" then
		if typeof(spec.color) == "ColorSequence" then
			gradient.Color = spec.color
		elseif typeof(spec[1]) == "Color3" and typeof(spec[2]) == "Color3" then
			gradient.Color = ColorSequence.new(spec[1], spec[2])
		else
			gradient.Color = Theme.gradients.button
		end
		if type(spec.rotation) == "number" then
			gradient.Rotation = spec.rotation
		end
		if typeof(spec.transparency) == "NumberSequence" then
			gradient.Transparency = spec.transparency
		end
	else
		gradient.Color = Theme.gradients.button
	end
	gradient.Parent = inst
	return gradient
end

local function textStrokeThickness(size: number): number
	local ts = Theme.textStroke
	return math.clamp(size * ts.factor, ts.min, ts.max)
end

--- Dunkler Rand um Text. Hat das Objekt schon einen Rahmen (UIStroke Border), nimmt es den alten TextStroke
--- (1 px), sonst einen UIStroke "Contextual" (dicker, runder).
--- STUDIO-TEST: Zwei UIStrokes an einem Objekt werden vermieden; prüfen, ob der Contextual-Rand bei
--- TextTransparency-Animationen (Ausblenden) mit verschwindet.
local function addTextOutline(inst: any, spec: any, hasBorder: boolean): UIStroke?
	local color: Color3 = Theme.textStroke.color
	local thickness: number? = nil
	local transparency: number = Theme.textStroke.transparency
	if typeof(spec) == "Color3" then
		color = spec
	elseif type(spec) == "table" then
		color = spec.color or color
		thickness = spec.thickness
		transparency = spec.transparency or transparency
	end
	if hasBorder then
		inst.TextStrokeColor3 = color
		inst.TextStrokeTransparency = math.max(transparency, 0.1)
		return nil
	end
	local existing = inst:FindFirstChild("TextOutline")
	if existing and existing:IsA("UIStroke") then
		existing:Destroy()
	end
	local stroke = Instance.new("UIStroke")
	stroke.Name = "TextOutline"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Color = color
	stroke.Thickness = thickness or textStrokeThickness(inst.TextSize)
	stroke.Transparency = transparency
	stroke.Parent = inst
	return stroke
end

local HEAVY_FONTS: { [Enum.Font]: boolean } = {
	[Enum.Font.GothamBold] = true,
	[Enum.Font.GothamBlack] = true,
	[Enum.Font.FredokaOne] = true,
	[Enum.Font.SourceSansBold] = true,
	[Enum.Font.Bangers] = true,
	[Enum.Font.LuckiestGuy] = true,
}

--- true, wenn ein Text automatisch einen Rand bekommt (fett, hell, ab Theme.textStroke.minSize).
local function wantsAutoOutline(inst: any): boolean
	if not Kit.Settings.textOutline then
		return false
	end
	if not HEAVY_FONTS[inst.Font] then
		return false
	end
	if not inst.TextScaled and inst.TextSize < Theme.textStroke.minSize then
		return false
	end
	if inst.TextTransparency > 0.5 then
		return false
	end
	return Theme.luminance(inst.TextColor3) > 0.55
end

local function addPadding(inst: Instance, spec: any)
	local p = Instance.new("UIPadding")
	local l, r, t, b = 0, 0, 0, 0
	if type(spec) == "number" then
		l, r, t, b = spec, spec, spec, spec
	elseif type(spec) == "table" then
		l = spec.l or spec.x or 0
		r = spec.r or spec.x or 0
		t = spec.t or spec.y or 0
		b = spec.b or spec.y or 0
	end
	p.PaddingLeft = UDim.new(0, l)
	p.PaddingRight = UDim.new(0, r)
	p.PaddingTop = UDim.new(0, t)
	p.PaddingBottom = UDim.new(0, b)
	p.Parent = inst
end

local function addList(inst: Instance, spec: any): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	local s: any = if type(spec) == "table" then spec else {}
	layout.FillDirection = if s.dir == "H" then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	layout.Padding = UDim.new(0, s.gap or 0)
	if s.ha then
		layout.HorizontalAlignment = H_ALIGN[s.ha] or Enum.HorizontalAlignment.Left
	end
	if s.va then
		layout.VerticalAlignment = V_ALIGN[s.va] or Enum.VerticalAlignment.Top
	end
	if s.wrap then
		layout.Wraps = true
	end
	layout.Parent = inst
	return layout
end

local function addGrid(inst: Instance, spec: any): UIGridLayout
	local layout = Instance.new("UIGridLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	local s: any = if type(spec) == "table" then spec else {}
	local cell: Vector2 = s.cell or Vector2.new(Theme.sizes.cardWidth, Theme.sizes.cardHeight)
	local gap: number = s.gap or Theme.spacing.s
	layout.CellSize = UDim2.fromOffset(cell.X, cell.Y)
	layout.CellPadding = UDim2.fromOffset(gap, gap)
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = H_ALIGN[s.ha or "Left"] or Enum.HorizontalAlignment.Left
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.Parent = inst
	return layout
end

--- Baut eine Instanz. `props` setzt Eigenschaften (Schlüssel = Eigenschaftsname) plus die Zusatz-Schlüssel
--- corner, stroke, pad, list, grid, onClick. Ohne BackgroundColor3 ist der Hintergrund durchsichtig.
function Kit.new(className: string, props: { [string]: any }?, parent: Instance?): any
	local inst: any = Instance.new(className)
	local p: { [string]: any } = props or {}
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
		if p.BackgroundTransparency == nil and p.BackgroundColor3 == nil then
			inst.BackgroundTransparency = 1
		end
	end
	if className == "TextLabel" or className == "TextButton" or className == "TextBox" then
		inst.Font = Theme.font.regular
		inst.TextColor3 = Theme.colors.text
		inst.TextSize = Theme.textSize.body
		inst.Text = ""
		if className == "TextLabel" then
			inst.TextXAlignment = Enum.TextXAlignment.Left
		end
		if className == "TextButton" then
			inst.AutoButtonColor = false
		end
		if className == "TextBox" then
			inst.ClearTextOnFocus = false
			inst.TextXAlignment = Enum.TextXAlignment.Left
		end
	elseif className == "ScrollingFrame" then
		inst.ScrollBarThickness = 8
		inst.ScrollBarImageColor3 = Theme.colors.panelLight
		inst.CanvasSize = UDim2.new()
	end
	for key, value in p do
		if not SPECIAL_KEYS[key] then
			inst[key] = value
		end
	end
	if p.corner then
		addCorner(inst, p.corner)
	end
	if p.stroke then
		addStroke(inst, p.stroke)
	end
	if p.gradient then
		addGradient(inst, p.gradient)
	end
	if className == "TextLabel" or className == "TextButton" then
		local spec = p.textStroke
		if spec == nil and wantsAutoOutline(inst) then
			spec = true
		end
		if spec ~= nil and spec ~= false then
			addTextOutline(inst, spec, p.stroke ~= nil)
		end
	end
	if p.pad then
		addPadding(inst, p.pad)
	end
	if p.list then
		addList(inst, p.list)
	end
	if p.grid then
		addGrid(inst, p.grid)
	end
	if p.onClick and inst:IsA("GuiButton") then
		local onClick = p.onClick
		-- Kit spielt den Klick hier selbst: der allgemeine Haken im SoundController lässt diesen Knopf aus.
		inst:SetAttribute("AutoClickSound", false)
		inst.Activated:Connect(function(...)
			-- Klick-Sound: SoundController (Config/Sounds "click"), verzögert und in pcall; fehlt er: still.
			local client = script.Parent and script.Parent.Parent
			local controllers = client and client:FindFirstChild("Controllers")
			local soundModule = controllers and controllers:FindFirstChild("SoundController")
			if soundModule ~= nil and soundModule:IsA("ModuleScript") then
				local ok, sound = pcall(require, soundModule :: ModuleScript)
				if ok and type(sound) == "table" and type(sound.click) == "function" then
					pcall(sound.click)
				end
			end
			onClick(...)
		end)
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local FULL = UDim2.fromScale(1, 1)

--- Entfernt alle Kinder, die keine Layout-/Hilfsobjekte sind (UIListLayout, UIGridLayout, UIPadding ...).
function Kit.clear(container: Instance)
	for _, child in container:GetChildren() do
		if not child:IsA("UIBase") then
			child:Destroy()
		end
	end
end

--- Text-Rand nachträglich setzen (spec wie bei Kit.new textStroke; false entfernt ihn).
function Kit.outline(textObject: GuiObject, spec: any?)
	local obj: any = textObject
	local existing = obj:FindFirstChild("TextOutline")
	if spec == false then
		if existing then
			existing:Destroy()
		end
		obj.TextStrokeTransparency = 1
		return
	end
	local hasBorder = false
	for _, child in obj:GetChildren() do
		if child:IsA("UIStroke") and child.Name ~= "TextOutline" and child.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
			hasBorder = true
		end
	end
	addTextOutline(obj, if spec == nil then true else spec, hasBorder)
end

--- Farbverlauf nachträglich setzen (spec wie bei Kit.new gradient). Rückgabe: UIGradient.
function Kit.gradient(guiObject: Instance, spec: any?): UIGradient
	return addGradient(guiObject, if spec == nil then true else spec)
end

-- Ein UIScale pro Objekt für Federn und Aufspringen (zwei UIScales am selben Objekt vermeiden).
local function motionScale(obj: Instance): UIScale
	local existing = obj:FindFirstChild("PressScale") or obj:FindFirstChild("PopScale")
	if existing and existing:IsA("UIScale") then
		return existing
	end
	local created = Instance.new("UIScale")
	created.Name = "PressScale"
	created.Parent = obj
	return created
end

--- Hover/Drücken-Federung für einen beliebigen Knopf (UIScale "PressScale"). Auf dem Handy nur Drücken
--- (MouseEnter feuert dort beim Tippen und MouseLeave oft nicht).
--- Glanz-Sweep (links -> rechts) wie im neuen UIStyle-Kit. Nur für Knöpfe mit sichtbarer Fläche.
local function addSweep(button: GuiButton): (() -> ())?
	local visible = button.BackgroundTransparency < 0.6
		or (button:IsA("ImageButton") and button.Image ~= "" and button.ImageTransparency < 0.6)
	if not visible then
		return nil
	end
	local overlay = Instance.new("Frame")
	overlay.Name = "Sweep"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.new(1, 1, 1)
	overlay.BorderSizePixel = 0
	overlay.Active = false
	overlay.ZIndex = button.ZIndex + 5
	local corner = button:FindFirstChildOfClass("UICorner")
	if corner then
		corner:Clone().Parent = overlay
	end
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 20
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.315, 1),
		NumberSequenceKeypoint.new(0.34, 0.6),
		NumberSequenceKeypoint.new(0.365, 1),
		NumberSequenceKeypoint.new(0.4, 1),
		NumberSequenceKeypoint.new(0.5, 0.25),
		NumberSequenceKeypoint.new(0.6, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Offset = Vector2.new(-1, 0)
	gradient.Parent = overlay
	overlay.Parent = button
	local playing: Tween? = nil
	return function()
		if playing then
			playing:Cancel()
		end
		gradient.Offset = Vector2.new(-1, 0)
		playing = TweenService:Create(gradient, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
			Offset = Vector2.new(1, 0),
		})
		playing:Play()
	end
end

function Kit.bounce(button: GuiButton, hoverScale: number?, pressScale: number?)
	if not Kit.Settings.buttonBounce or button:GetAttribute("KitBounce") == true then
		return
	end
	button:SetAttribute("KitBounce", true)
	local sweep = addSweep(button)
	local scale = motionScale(button)
	local hover = false
	local down = false
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local up = hoverScale or Theme.anim.hoverScale
	local press = pressScale or Theme.anim.pressScale
	local function go()
		local target = 1
		if button:GetAttribute("Disabled") == true then
			target = 1
		elseif down then
			target = press
		elseif hover and not touch then
			target = up
		end
		TweenService:Create(scale, TweenInfo.new(Theme.anim.fast, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = target })
			:Play()
	end
	button.MouseEnter:Connect(function()
		hover = true
		if sweep and not touch and button:GetAttribute("Disabled") ~= true then
			sweep()
		end
		go()
	end)
	button.MouseLeave:Connect(function()
		hover = false
		down = false
		go()
	end)
	button.MouseButton1Down:Connect(function()
		down = true
		if sweep and touch and button:GetAttribute("Disabled") ~= true then
			sweep()
		end
		go()
	end)
	button.MouseButton1Up:Connect(function()
		down = false
		go()
	end)
	button.Activated:Connect(function()
		down = false
		if touch then
			hover = false
		end
		go()
	end)
end

--- Lässt ein GuiObject aufspringen (von `from` auf 1, Back-Easing). Nutzt denselben UIScale wie Kit.bounce.
function Kit.popIn(guiObject: GuiObject, from: number?, seconds: number?)
	local s = motionScale(guiObject)
	s.Scale = from or Theme.anim.popFrom
	TweenService:Create(s, TweenInfo.new(seconds or Theme.anim.pop, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
end

---------------------------------------------------------------------------
-- Zahlen und Zeiten
---------------------------------------------------------------------------
Kit.fmt = {
	int = function(value: number): string
		return Luck.formatInteger(value)
	end,
	large = function(value: number): string
		return Luck.formatLarge(value)
	end,
	luck = function(value: number): string
		return Luck.formatLuck(value)
	end,
	percent = function(probability: number): string
		return Luck.formatPercent(probability)
	end,
	oneIn = function(probability: number): string
		return Luck.formatOneIn(probability)
	end,
	mult = function(value: number): string
		return Luck.formatMultiplier(value)
	end,
	--- 75 -> "1:15", 3700 -> "1:01:40"
	duration = function(seconds: number): string
		local s = math.max(0, math.floor(seconds))
		local h = s // 3600
		local m = (s % 3600) // 60
		local sec = s % 60
		if h > 0 then
			return string.format("%d:%02d:%02d", h, m, sec)
		end
		return string.format("%d:%02d", m, sec)
	end,
	--- 200000 -> "2 T 7 Std", 5000 -> "1 Std 23 Min", 90 -> "1 Min"
	longDuration = function(seconds: number): string
		local s = math.max(0, math.floor(seconds))
		local d = s // 86400
		local h = (s % 86400) // 3600
		local m = (s % 3600) // 60
		if d > 0 then
			return string.format("%d d %d h", d, h)
		elseif h > 0 then
			return string.format("%d h %d min", h, m)
		end
		return string.format("%d min", math.max(m, 1))
	end,
}

---------------------------------------------------------------------------
-- Gemeinsame Taktung (Farbwechsel, Drehen, 3D-Warteschlange)
---------------------------------------------------------------------------

type RainbowTarget = { obj: Instance, prop: string, offset: number, dead: boolean }
local rainbowTargets: { RainbowTarget } = {}
local rainbowClock = 0

--- Lässt eine Farb-Eigenschaft (z. B. UIStroke.Color, TextLabel.TextColor3) im Regenbogen laufen.
--- Wird automatisch beendet, wenn das Objekt (oder ein Vorfahre) zerstört wird.
--- Rückgabe: Funktion, die den Farbwechsel sofort beendet (z. B. wenn eine wiederverwendete Karte nicht mehr Regenbogen ist).
function Kit.rainbow(obj: Instance, prop: string, offset: number?): () -> ()
	local record: RainbowTarget = { obj = obj, prop = prop, offset = offset or 0, dead = false }
	table.insert(rainbowTargets, record)
	local target: any = obj
	target[prop] = Theme.rainbowColor(os.clock(), offset)
	return function()
		record.dead = true
	end
end

-- Takt (Heartbeat) für Farbwechsel, Drehen, Glanz; unten gesetzt (Kit.shine braucht ihn auch ohne DinoMenus).
local ensureTick: () -> ()

-- Glanz (drehender Verlauf auf einem UIStroke oder Frame), z. B. Karten ab Legendär.
type ShineTarget = { gradient: UIGradient, owner: Instance, speed: number, dead: boolean, shown: boolean }
local shineTargets: { ShineTarget } = {}

--- Glanz: hängt einen hellen, drehenden Verlauf an `target` (UIStroke oder GuiObject). `color` = Grundfarbe.
--- Rückgabe: Funktion, die den Glanz entfernt.
function Kit.shine(target: Instance, color: Color3?, speed: number?): () -> ()
	local base = color or Color3.new(1, 1, 1)
	local gradient = Instance.new("UIGradient")
	gradient.Name = "Shine"
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, base),
		ColorSequenceKeypoint.new(0.42, base),
		ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.58, base),
		ColorSequenceKeypoint.new(1, base),
	})
	gradient.Parent = target
	local owner: Instance = target
	if target:IsA("UIStroke") and target.Parent then
		owner = target.Parent :: Instance
	end
	local record: ShineTarget = { gradient = gradient, owner = owner, speed = speed or Kit.Settings.shineSpeed, dead = false, shown = true }
	if Kit.Settings.shine then
		table.insert(shineTargets, record)
		ensureTick()
	end
	return function()
		record.dead = true
		gradient:Destroy()
	end
end

--- true, wenn das GuiObject und alle GuiObject-Vorfahren sichtbar sind (ohne Bildschirmgrösse zu prüfen).
local function isShown(obj: Instance): boolean
	local node: Instance? = obj
	local depth = 0
	while node and depth < 40 do
		if node:IsA("GuiObject") and not (node :: GuiObject).Visible then
			return false
		end
		if node:IsA("ScreenGui") then
			return (node :: ScreenGui).Enabled
		end
		node = node.Parent
		depth += 1
	end
	return false
end
Kit.isShown = isShown

type ViewportHandle = {
	frame: ViewportFrame,
	camera: Camera,
	model: Model?,
	center: Vector3,
	radius: number,
	angle: number,
	fit: number,
	token: number,
	spin: boolean,
	destroyed: boolean,
	rainbowModel: boolean,
	setDino: (dinoId: string, variant: string?, silhouette: boolean?) -> (),
	setSpin: (value: boolean) -> (),
	destroy: () -> (),
}

local buildQueue: { { handle: ViewportHandle, token: number, dinoId: string, variant: string, silhouette: boolean, detail: string } } =
	{}
local spinning: { [ViewportHandle]: boolean } = {}
local rainbowModels: { [ViewportHandle]: boolean } = {}
local tickConnection: RBXScriptConnection? = nil
local tickAccumulator = 0

-- STUDIO-TEST: Kamera-Abstand (Kit.Settings.cameraFit/cameraFov/cameraDirection) mit echten Modellen prüfen:
-- grosse Sauropoden und kleine Raptoren sollen in der Karte ganz sichtbar sein, ohne am Rand abgeschnitten zu werden.
local function applyCamera(handle: ViewportHandle)
	local dir = CFrame.Angles(0, handle.angle, 0):VectorToWorldSpace(Kit.Settings.cameraDirection.Unit)
	local fov = handle.camera.FieldOfView
	-- Bei hochformatigen Feldern ist der waagerechte Blickwinkel der engere: danach richten.
	local size = handle.frame.AbsoluteSize
	local aspect = if size.Y > 0 then size.X / size.Y else 1
	local halfAngle = math.atan(math.tan(math.rad(fov / 2)) * math.min(1, aspect))
	local distance = handle.radius / math.sin(math.max(halfAngle, 0.05)) * handle.fit
	handle.camera.CFrame = CFrame.lookAt(handle.center + dir * distance, handle.center)
end

local function paintSilhouette(model: Model)
	local color = Theme.colors.silhouette
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local part: BasePart = d
			if part.Transparency < 1 then
				part.Color = color
				part.Material = Enum.Material.SmoothPlastic
				part.Transparency = 0
				part.Reflectance = 0
			end
		elseif d:IsA("Light") or d:IsA("ParticleEmitter") or (d:IsA("Texture") and d.Name == "DinoScales") then
			d:Destroy()
		end
	end
end

local function buildInto(job: { handle: ViewportHandle, token: number, dinoId: string, variant: string, silhouette: boolean, detail: string })
	local handle = job.handle
	if handle.destroyed or job.token ~= handle.token or not handle.frame:IsDescendantOf(game) then
		return
	end
	if handle.model then
		handle.model:Destroy()
		handle.model = nil
	end
	handle.rainbowModel = false
	rainbowModels[handle] = nil
	local ok, built = pcall(function()
		return DinoBuilder.build(job.dinoId, {
			variant = if job.silhouette then "None" else job.variant,
			scale = 1,
			detail = job.detail,
			animated = false,
			anchored = true,
			castShadow = false,
		})
	end)
	if not ok then
		warn(`[Kit] Dino-Vorschau '{job.dinoId}' fehlgeschlagen: {built}`)
		return
	end
	local model: Model = built :: Model
	if job.silhouette then
		paintSilhouette(model)
	end
	model:PivotTo(CFrame.new(0, 0, 0))
	model.Parent = handle.frame
	local boxCFrame, boxSize = model:GetBoundingBox()
	handle.center = boxCFrame.Position
	handle.radius = math.max(boxSize.Magnitude / 2, 0.5)
	handle.model = model
	applyCamera(handle)
	if job.variant == "Rainbow" and not job.silhouette then
		handle.rainbowModel = true
		rainbowModels[handle] = true
	end
end

local function tick(dt: number)
	-- 1) 3D-Warteschlange
	if #buildQueue > 0 then
		local perFrame = if Kit.isMobile() then Kit.Settings.buildsPerFrameTouch else Kit.Settings.buildsPerFramePc
		local startedAt = os.clock()
		local built = 0
		while #buildQueue > 0 and built < perFrame do
			local job = table.remove(buildQueue, 1)
			if job then
				buildInto(job)
				built += 1
			end
			if os.clock() - startedAt > Kit.Settings.buildBudgetSeconds then
				break
			end
		end
	end
	-- 2) Drehen
	for handle in spinning do
		if handle.destroyed or not handle.frame:IsDescendantOf(game) then
			spinning[handle] = nil
		elseif handle.model and isShown(handle.frame) then
			handle.angle += dt * Kit.Settings.spinSpeed
			applyCamera(handle)
		end
	end
	-- 2b) Glanz drehen (jedes Frame, nur sichtbare; Sichtbarkeit wird unten mit 10 Hz geprüft)
	if #shineTargets > 0 then
		local now = os.clock()
		for _, shine in shineTargets do
			if shine.shown and not shine.dead then
				shine.gradient.Rotation = (now * shine.speed * 360) % 360
			end
		end
	end
	-- 3) Farbwechsel (10 Hz)
	tickAccumulator += dt
	if tickAccumulator >= 0.1 then
		tickAccumulator = 0
		rainbowClock = os.clock()
		local s = 1
		while s <= #shineTargets do
			local shine = shineTargets[s]
			if shine.dead or shine.gradient.Parent == nil or not shine.owner:IsDescendantOf(game) then
				table.remove(shineTargets, s)
			else
				shine.shown = isShown(shine.owner)
				s += 1
			end
		end
		local i = 1
		while i <= #rainbowTargets do
			local target = rainbowTargets[i]
			if target.dead or not target.obj:IsDescendantOf(game) then
				table.remove(rainbowTargets, i)
			else
				local targetObject: any = target.obj
				targetObject[target.prop] = Theme.rainbowColor(rainbowClock, target.offset)
				i += 1
			end
		end
		local shownCount = 0
		for handle in rainbowModels do
			if handle.destroyed or not handle.frame:IsDescendantOf(game) or handle.model == nil then
				rainbowModels[handle] = nil
			elseif shownCount < 8 and isShown(handle.frame) then
				shownCount += 1
				pcall(DinoBuilder.setHueShift, handle.model, (rainbowClock * 0.2) % 1)
			end
		end
	end
end

ensureTick = function()
	if tickConnection == nil then
		tickConnection = RunService.Heartbeat:Connect(tick)
	end
end

---------------------------------------------------------------------------
-- ScreenGui und Ebenen
---------------------------------------------------------------------------

local function ensureGui(): ScreenGui
	local existing = guiRoot
	if existing and existing.Parent then
		return existing
	end
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "DinoMenus"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = Theme.displayOrder
	-- IgnoreGuiInset bleibt false: Roblox-Leiste oben (Menü, Chat) wird nie überdeckt.
	gui.Parent = playerGui

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui

	local scaleObj = Instance.new("UIScale")
	scaleObj.Parent = root

	guiRoot = gui
	rootFrame = root
	uiScale = scaleObj
	table.clear(layerFrames)

	-- Meldungen (Toasts) in einem eigenen ScreenGui ganz oben (Theme.toastDisplayOrder = 100), damit Level-Up,
	-- Kauf-Ergebnis usw. auch über dem Zieh-Fenster und dem Kampf sichtbar sind (ABGLEICH V5).
	local oldToastGui = toastGui
	if oldToastGui then
		oldToastGui:Destroy()
	end
	local tGui = Instance.new("ScreenGui")
	tGui.Name = "DinoToasts"
	tGui.ResetOnSpawn = false
	tGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	tGui.DisplayOrder = Theme.toastDisplayOrder
	tGui.Parent = playerGui
	local tRoot = Instance.new("Frame")
	tRoot.Name = "Root"
	tRoot.BackgroundTransparency = 1
	tRoot.BorderSizePixel = 0
	tRoot.Size = UDim2.fromScale(1, 1)
	tRoot.Parent = tGui
	local tScale = Instance.new("UIScale")
	tScale.Parent = tRoot
	toastGui = tGui
	toastRoot = tRoot
	toastScale = tScale

	for name, order in Theme.layers do
		local layer = Instance.new("Frame")
		layer.Name = name
		layer.BackgroundTransparency = 1
		layer.BorderSizePixel = 0
		layer.Size = FULL
		layer.ZIndex = order
		layer.Parent = if name == "toasts" then tRoot else root
		layerFrames[name] = layer
	end

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateScale)
	updateScale()
	ensureTick()
	return gui
end

--- Das Menü-ScreenGui (wird beim ersten Aufruf angelegt).
function Kit.getGui(): ScreenGui
	return ensureGui()
end

--- Ebene im Menü-ScreenGui: "hud", "windows", "overlay", "toasts", "tooltip".
function Kit.getLayer(name: string): Frame
	ensureGui()
	local layer = layerFrames[name]
	if layer == nil then
		error(`[Kit] Unbekannte Ebene '{name}'`)
	end
	return layer
end

---------------------------------------------------------------------------
-- Knöpfe
---------------------------------------------------------------------------

type ButtonStyle = { bg: Color3, text: Color3, transparency: number, stroke: Color3? }

local function buttonStyle(name: string): ButtonStyle
	local c = Theme.colors
	if name == "primary" then
		return { bg = c.accent, text = c.text, transparency = 0 }
	elseif name == "success" then
		return { bg = c.success, text = c.text, transparency = 0 }
	elseif name == "danger" then
		return { bg = c.danger, text = c.text, transparency = 0 }
	elseif name == "info" then
		return { bg = c.info, text = c.text, transparency = 0 }
	elseif name == "ghost" then
		return { bg = c.panelLight, text = c.text, transparency = 0.35 }
	end
	return { bg = c.secondary, text = c.text, transparency = 0 }
end
Kit.buttonStyle = buttonStyle

type ButtonState = { style: ButtonStyle, hover: boolean, down: boolean, paint: () -> () }
local buttonStates: { [Instance]: ButtonState } = setmetatable({}, { __mode = "k" }) :: any

--- Knopf im Roblox-Stil: runde Ecken, dicker dunkler Rand, Verlauf, weisse Schrift mit Rand (FredokaOne),
--- federt beim Hover/Drücken. opts: parent, text, onClick, style ("primary"|"secondary"|"success"|"danger"|"info"|"ghost"),
--- size (UDim2) | width/height (Zahlen), textSize, layoutOrder, position, anchor, name, enabled (Standard true),
--- bold (false = Textschrift statt Titelschrift), font, icon (Emoji/Icon-Name vor dem Text), round (Pillenform).
function Kit.button(opts: { [string]: any }): TextButton
	local styleName: string = opts.style or "secondary"
	local style = buttonStyle(styleName)
	local size: UDim2 = opts.size or UDim2.fromOffset(opts.width or 120, opts.height or Theme.sizes.buttonHeight)
	local text: string = opts.text or ""
	if opts.icon then
		local _, emoji = Theme.icon(opts.icon)
		local prefix = if string.match(opts.icon, "^%a+$") then emoji else opts.icon
		text = if text ~= "" then prefix .. " " .. text else prefix
	end
	local btn: TextButton = Kit.new("TextButton", {
		Name = opts.name or "Button",
		Size = size,
		Position = opts.position,
		AnchorPoint = opts.anchor,
		LayoutOrder = opts.layoutOrder or 0,
		BackgroundColor3 = style.bg,
		BackgroundTransparency = style.transparency,
		Text = text,
		TextColor3 = style.text,
		TextSize = opts.textSize or Theme.textSize.body + 1,
		Font = opts.font or (if opts.bold == false then Theme.font.regular else Theme.font.title),
		TextWrapped = true,
		AutoButtonColor = false,
		ZIndex = opts.zIndex or 1,
		corner = if opts.round then Theme.corner.round else Theme.corner.m,
		stroke = { color = Theme.colors.outline, thickness = Theme.strokeWidth.button },
		gradient = Theme.gradients.button,
		textStroke = { color = Theme.colors.outline },
	}, opts.parent)

	local state: ButtonState = { style = style, hover = false, down = false, paint = function() end }
	local function paint()
		local disabled = btn:GetAttribute("Disabled") == true
		if disabled then
			btn.BackgroundColor3 = Theme.colors.disabled
			btn.BackgroundTransparency = 0
			btn.TextColor3 = Theme.colors.disabledText
			return
		end
		local color = state.style.bg
		if state.down then
			color = color:Lerp(Color3.new(0, 0, 0), 0.15)
		elseif state.hover then
			color = color:Lerp(Color3.new(1, 1, 1), 0.14)
		end
		btn.BackgroundColor3 = color
		btn.BackgroundTransparency = if state.hover or state.down then math.min(state.style.transparency, 0.2) else state.style.transparency
		btn.TextColor3 = state.style.text
	end
	state.paint = paint
	buttonStates[btn] = state

	btn.MouseEnter:Connect(function()
		state.hover = true
		paint()
	end)
	btn.MouseLeave:Connect(function()
		state.hover = false
		state.down = false
		paint()
	end)
	btn.MouseButton1Down:Connect(function()
		state.down = true
		paint()
	end)
	btn.MouseButton1Up:Connect(function()
		state.down = false
		paint()
	end)
	if opts.enabled == false then
		btn:SetAttribute("Disabled", true)
	end
	paint()
	Kit.bounce(btn)

	local onClick = opts.onClick
	if onClick then
		-- Kit spielt den Klick hier selbst: der allgemeine Haken im SoundController lässt diesen Knopf aus.
		btn:SetAttribute("AutoClickSound", false)
		btn.Activated:Connect(function()
			if btn:GetAttribute("Disabled") == true then
				return
			end
			-- Klick-Sound: SoundController (Config/Sounds "click"), verzögert und in pcall; fehlt er: still.
			local client = script.Parent and script.Parent.Parent
			local controllers = client and client:FindFirstChild("Controllers")
			local soundModule = controllers and controllers:FindFirstChild("SoundController")
			if soundModule ~= nil and soundModule:IsA("ModuleScript") then
				local ok, sound = pcall(require, soundModule :: ModuleScript)
				if ok and type(sound) == "table" and type(sound.click) == "function" then
					pcall(sound.click)
				end
			end
			onClick()
		end)
	end
	return btn
end

--- Ändert einen Knopf: opts.text, opts.enabled, opts.style.
function Kit.setButton(btn: TextButton, opts: { text: string?, enabled: boolean?, style: string? })
	local state = buttonStates[btn]
	if opts.text ~= nil then
		btn.Text = opts.text
	end
	if opts.style ~= nil and state then
		state.style = buttonStyle(opts.style)
	end
	if opts.enabled ~= nil then
		btn:SetAttribute("Disabled", if opts.enabled then nil else true)
	end
	if state then
		state.paint()
	end
end

---------------------------------------------------------------------------
-- Kleine Bausteine
---------------------------------------------------------------------------

--- Textfeld. opts: parent, text, textSize, color, bold, align ("Left"|"Center"|"Right"), valign, wrap (Standard true),
--- size (UDim2; ohne Angabe: volle Breite, Höhe automatisch), position, layoutOrder, name, rich, anchor, zIndex,
--- title (Titelschrift FredokaOne, z. B. grosse Zahlen), font, outline (Text-Rand erzwingen/abschalten: true/false).
function Kit.label(opts: { [string]: any }): TextLabel
	local wrap = opts.wrap ~= false
	local textSize: number = opts.textSize or Theme.textSize.body
	local label: TextLabel = Kit.new("TextLabel", {
		Name = opts.name or "Label",
		Text = opts.text or "",
		TextSize = textSize,
		TextColor3 = opts.color or Theme.colors.text,
		Font = opts.font or (if opts.title then Theme.font.title elseif opts.bold then Theme.font.bold else Theme.font.regular),
		textStroke = opts.outline,
		TextWrapped = wrap,
		RichText = opts.rich == true,
		TextXAlignment = Enum.TextXAlignment[opts.align or "Left"],
		TextYAlignment = Enum.TextYAlignment[opts.valign or "Center"],
		Size = opts.size or (if wrap then UDim2.new(1, 0, 0, 0) else UDim2.new(1, 0, 0, textSize + 6)),
		AutomaticSize = if opts.size == nil and wrap then Enum.AutomaticSize.Y else Enum.AutomaticSize.None,
		Position = opts.position,
		AnchorPoint = opts.anchor,
		LayoutOrder = opts.layoutOrder or 0,
		ZIndex = opts.zIndex or 1,
		TextTruncate = if opts.truncate then Enum.TextTruncate.AtEnd else Enum.TextTruncate.None,
	}, opts.parent)
	return label
end

--- Kleine Marke (z. B. "Team", "Gold"). Grösse passt sich dem Text an.
function Kit.pill(parent: Instance, text: string, color: Color3?, textColor: Color3?): Frame
	local bg = color or Theme.colors.panelLight
	local frame: Frame = Kit.new("Frame", {
		Name = "Pill",
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		BackgroundColor3 = bg,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = 1.5 },
		pad = { l = 7, r = 7, t = 2, b = 2 },
	}, parent)
	Kit.new("TextLabel", {
		Name = "Text",
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		Text = text,
		TextSize = Theme.textSize.tiny,
		Font = Theme.font.title,
		TextColor3 = textColor or Theme.colors.textDark,
	}, frame)
	return frame
end

--- Überschrift in einer Liste.
function Kit.header(parent: Instance, text: string, layoutOrder: number?): TextLabel
	return Kit.label({
		parent = parent,
		name = "Header",
		text = text,
		textSize = Theme.textSize.large,
		title = true,
		color = Theme.colors.text,
		layoutOrder = layoutOrder or 0,
	})
end

--- Zeile "Name ........ Wert" (z. B. Stats). Rückgabe: (Zeile, Wert-Label).
function Kit.statRow(parent: Instance, labelText: string, valueText: string, valueColor: Color3?, layoutOrder: number?): (Frame, TextLabel)
	local row: Frame = Kit.new("Frame", {
		Name = "StatRow",
		Size = UDim2.new(1, 0, 0, 24),
		LayoutOrder = layoutOrder or 0,
	}, parent)
	Kit.new("TextLabel", {
		Name = "Name",
		Size = UDim2.new(0.55, 0, 1, 0),
		Text = labelText,
		TextColor3 = Theme.colors.textDim,
		TextSize = Theme.textSize.small + 1,
	}, row)
	local value: TextLabel = Kit.new("TextLabel", {
		Name = "Value",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0.45, 0, 1, 0),
		Text = valueText,
		TextColor3 = valueColor or Theme.colors.text,
		TextSize = Theme.textSize.small + 1,
		Font = Theme.font.bold,
		TextXAlignment = Enum.TextXAlignment.Right,
	}, row)
	return row, value
end

--- Scrollbare Liste (senkrecht). opts: parent, size, position, gap, pad, name, layoutOrder, color (Hintergrund).
function Kit.scrollList(opts: { [string]: any }): ScrollingFrame
	local list: ScrollingFrame = Kit.new("ScrollingFrame", {
		Name = opts.name or "List",
		Size = opts.size or FULL,
		Position = opts.position,
		LayoutOrder = opts.layoutOrder or 0,
		BackgroundColor3 = opts.color,
		BackgroundTransparency = if opts.color then 0 else 1,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		list = { dir = "V", gap = opts.gap or Theme.spacing.s },
		pad = opts.pad,
		corner = if opts.color then Theme.corner.m else nil,
		stroke = if opts.color then { color = Theme.colors.stroke, thickness = Theme.strokeWidth.thin } else nil,
	}, opts.parent)
	return list
end

--- Scrollbares Gitter (feste Zellgrösse, bricht automatisch um). opts: parent, size, position, cell (Vector2), gap, pad, name.
function Kit.scrollGrid(opts: { [string]: any }): ScrollingFrame
	local grid: ScrollingFrame = Kit.new("ScrollingFrame", {
		Name = opts.name or "Grid",
		Size = opts.size or FULL,
		Position = opts.position,
		LayoutOrder = opts.layoutOrder or 0,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		grid = { cell = opts.cell, gap = opts.gap or Theme.spacing.s, ha = opts.ha },
		pad = opts.pad,
	}, opts.parent)
	return grid
end

--- Fortschrittsbalken. opts: parent, size, position, value (0..1), color, text, layoutOrder, height.
--- Rückgabe: { frame, set = function(value, text?), setColor = function(color) }.
function Kit.progress(opts: { [string]: any }): any
	local track: Frame = Kit.new("Frame", {
		Name = "Progress",
		Size = opts.size or UDim2.new(1, 0, 0, opts.height or 20),
		Position = opts.position,
		LayoutOrder = opts.layoutOrder or 0,
		BackgroundColor3 = Theme.colors.panelDark,
		BackgroundTransparency = 0,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = Theme.strokeWidth.thin },
		ClipsDescendants = true,
	}, opts.parent)
	local fill: Frame = Kit.new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(math.clamp(opts.value or 0, 0, 1), 1),
		BackgroundColor3 = opts.color or Theme.colors.success,
		BackgroundTransparency = 0,
		corner = Theme.corner.round,
		gradient = Theme.gradients.button,
	}, track)
	local label: TextLabel = Kit.new("TextLabel", {
		Name = "Text",
		Size = FULL,
		Text = opts.text or "",
		TextSize = Theme.textSize.small,
		Font = Theme.font.title,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
		textStroke = { thickness = 1.5 },
	}, track)
	local handle: any = { frame = track }
	handle.set = function(value: number, text: string?)
		fill.Size = UDim2.fromScale(math.clamp(value, 0, 1), 1)
		if text ~= nil then
			label.Text = text
		end
	end
	handle.setColor = function(color: Color3)
		fill.BackgroundColor3 = color
	end
	return handle
end

--- Eingabefeld. opts: parent, placeholder, size, position, onChanged(text), onSubmit(text), maxLength, layoutOrder.
--- Rückgabe: { frame, box, getText = function, setText = function(text) }.
function Kit.textBox(opts: { [string]: any }): any
	local frame: Frame = Kit.new("Frame", {
		Name = "TextBox",
		Size = opts.size or UDim2.new(1, 0, 0, Theme.sizes.buttonHeightSmall),
		Position = opts.position,
		LayoutOrder = opts.layoutOrder or 0,
		BackgroundColor3 = Theme.colors.panelDark,
		BackgroundTransparency = 0,
		corner = Theme.corner.m,
		stroke = { color = Theme.colors.outline, thickness = Theme.strokeWidth.thin },
	}, opts.parent)
	local box: TextBox = Kit.new("TextBox", {
		Name = "Input",
		Size = UDim2.new(1, -16, 1, 0),
		Position = UDim2.fromOffset(8, 0),
		PlaceholderText = opts.placeholder or "",
		PlaceholderColor3 = Theme.colors.textDim,
		Text = "",
		TextSize = Theme.textSize.body,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		MultiLine = false,
	}, frame)
	if opts.maxLength then
		box:GetPropertyChangedSignal("Text"):Connect(function()
			-- Zeichen zählen (nicht Bytes): Umlaute sind 2 Bytes lang.
			local length = utf8.len(box.Text)
			if length ~= nil and length > opts.maxLength then
				local cut = utf8.offset(box.Text, opts.maxLength + 1)
				box.Text = string.sub(box.Text, 1, (cut or (#box.Text + 1)) - 1)
			end
		end)
	end
	if opts.onChanged then
		box:GetPropertyChangedSignal("Text"):Connect(function()
			opts.onChanged(box.Text)
		end)
	end
	if opts.onSubmit then
		box.FocusLost:Connect(function(enterPressed: boolean)
			if enterPressed then
				opts.onSubmit(box.Text)
			end
		end)
	end
	return {
		frame = frame,
		box = box,
		getText = function(): string
			return box.Text
		end,
		setText = function(text: string)
			box.Text = text
		end,
	}
end

--- Umschalt-Marke für Filter. opts: parent, text, color, selected, onToggle(selected), layoutOrder, width, height.
--- Rückgabe: { frame, set = function(bool), get = function() }.
function Kit.chip(opts: { [string]: any }): any
	local accent: Color3 = opts.color or Theme.colors.accent
	local selected: boolean = opts.selected == true
	local btn: TextButton = Kit.new("TextButton", {
		Name = "Chip",
		AutomaticSize = if opts.width then Enum.AutomaticSize.None else Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(opts.width or 0, opts.height or 34),
		LayoutOrder = opts.layoutOrder or 0,
		BackgroundColor3 = Theme.colors.panelLight,
		BackgroundTransparency = 0,
		Text = opts.text or "",
		TextSize = Theme.textSize.small,
		Font = Theme.font.title,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = Theme.strokeWidth.thin },
		gradient = Theme.gradients.button,
		textStroke = { color = Theme.colors.outline },
		pad = { l = 12, r = 12 },
	}, opts.parent)
	local handle: any = { frame = btn }
	local function paint()
		btn.TextColor3 = Theme.colors.text
		if selected then
			btn.BackgroundColor3 = accent
			btn.BackgroundTransparency = 0
		else
			btn.BackgroundColor3 = Theme.colors.panelLight
			btn.BackgroundTransparency = 0.25
		end
	end
	paint()
	Kit.bounce(btn)
	btn.Activated:Connect(function()
		selected = not selected
		paint()
		if opts.onToggle then
			opts.onToggle(selected)
		end
	end)
	handle.set = function(value: boolean)
		selected = value
		paint()
	end
	handle.get = function(): boolean
		return selected
	end
	return handle
end

--- Reiter. opts: parent, items = { { id, text } ... }, selected (id), onSelect(id), size, position, layoutOrder, height.
--- Rückgabe: { frame, select = function(id, silent?), getSelected, setBadge = function(id, text?) }.
function Kit.tabs(opts: { [string]: any }): any
	local frame: ScrollingFrame = Kit.new("ScrollingFrame", {
		Name = "Tabs",
		Size = opts.size or UDim2.new(1, 0, 0, opts.height or Theme.sizes.tabHeight),
		Position = opts.position,
		LayoutOrder = opts.layoutOrder or 0,
		ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 0,
		list = { dir = "H", gap = Theme.spacing.s, va = "Center" },
		pad = { l = 4, r = 4 },
	}, opts.parent)
	local buttons: { [string]: TextButton } = {}
	local badges: { [string]: TextLabel } = {}
	local current: string? = opts.selected
	local handle: any = { frame = frame }

	local function paint()
		for id, btn in buttons do
			local active = id == current
			btn.BackgroundColor3 = if active then Theme.colors.accent else Theme.colors.panelLight
			btn.BackgroundTransparency = if active then 0 else 0.2
			btn.TextColor3 = Theme.colors.text
		end
	end

	for index, item in opts.items do
		local text: string = item.text
		if item.icon then
			local _, emoji = Theme.icon(item.icon)
			local prefix = if string.match(item.icon, "^%a+$") then emoji else item.icon
			text = prefix .. " " .. text
		end
		local btn: TextButton = Kit.new("TextButton", {
			Name = "Tab_" .. item.id,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, opts.height and opts.height - 6 or Theme.sizes.tabHeight - 6),
			LayoutOrder = index,
			BackgroundColor3 = Theme.colors.panelLight,
			BackgroundTransparency = 0.2,
			Text = text,
			TextSize = Theme.textSize.body,
			Font = Theme.font.title,
			corner = Theme.corner.m,
			stroke = { color = Theme.colors.outline, thickness = Theme.strokeWidth.thin },
			gradient = Theme.gradients.button,
			textStroke = { color = Theme.colors.outline },
			pad = { l = 14, r = 14 },
		}, frame)
		Kit.bounce(btn)
		local badge: TextLabel = Kit.new("TextLabel", {
			Name = "Badge",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 2, 0, -2),
			Size = UDim2.fromOffset(20, 20),
			BackgroundColor3 = Theme.colors.danger,
			BackgroundTransparency = 0,
			Text = "!",
			TextSize = Theme.textSize.tiny + 1,
			Font = Theme.font.title,
			TextXAlignment = Enum.TextXAlignment.Center,
			Visible = false,
			ZIndex = 3,
			corner = Theme.corner.round,
			stroke = { color = Theme.colors.outline, thickness = 2 },
		}, btn)
		buttons[item.id] = btn
		badges[item.id] = badge
		btn.Activated:Connect(function()
			if current ~= item.id then
				current = item.id
				paint()
				if opts.onSelect then
					opts.onSelect(item.id)
				end
			end
		end)
	end
	paint()

	handle.select = function(id: string, silent: boolean?)
		current = id
		paint()
		if not silent and opts.onSelect then
			opts.onSelect(id)
		end
	end
	handle.getSelected = function(): string?
		return current
	end
	handle.setBadge = function(id: string, text: string?)
		local badge = badges[id]
		if badge then
			badge.Visible = text ~= nil
			if text ~= nil then
				badge.Text = text
			end
		end
	end
	return handle
end

--- Schalter "Text ... [an/aus]". opts: parent, label, value, onChanged(value), layoutOrder, description.
--- Rückgabe: { frame, set = function(bool), get = function() }.
function Kit.toggle(opts: { [string]: any }): any
	local value: boolean = opts.value == true
	local row: Frame = Kit.new("Frame", {
		Name = "Toggle",
		Size = UDim2.new(1, 0, 0, if opts.description then 58 else Theme.sizes.rowHeight),
		LayoutOrder = opts.layoutOrder or 0,
		BackgroundColor3 = Theme.colors.panel,
		BackgroundTransparency = 0,
		corner = Theme.corner.m,
		stroke = { color = Theme.colors.stroke, thickness = Theme.strokeWidth.thin },
	}, opts.parent)
	Kit.new("TextLabel", {
		Name = "Label",
		Position = UDim2.fromOffset(12, if opts.description then 6 else 0),
		Size = UDim2.new(1, -90, 0, if opts.description then 22 else Theme.sizes.rowHeight),
		Text = opts.label or "",
		TextSize = Theme.textSize.body,
		Font = Theme.font.bold,
	}, row)
	if opts.description then
		Kit.new("TextLabel", {
			Name = "Description",
			Position = UDim2.fromOffset(12, 28),
			Size = UDim2.new(1, -90, 0, 22),
			Text = opts.description,
			TextSize = Theme.textSize.small,
			TextColor3 = Theme.colors.textDim,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, row)
	end
	local switch: TextButton = Kit.new("TextButton", {
		Name = "Switch",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(62, 34),
		BackgroundColor3 = Theme.colors.disabled,
		BackgroundTransparency = 0,
		Text = "",
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = Theme.strokeWidth.thin },
		gradient = Theme.gradients.button,
	}, row)
	local knob: Frame = Kit.new("Frame", {
		Name = "Knob",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(26, 26),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = 2 },
	}, switch)
	local function paint()
		switch.BackgroundColor3 = if value then Theme.colors.success else Theme.colors.disabled
		knob.Position = if value then UDim2.new(1, -29, 0.5, 0) else UDim2.new(0, 3, 0.5, 0)
	end
	paint()
	switch.Activated:Connect(function()
		value = not value
		paint()
		if opts.onChanged then
			opts.onChanged(value)
		end
	end)
	local handle: any = { frame = row }
	handle.set = function(v: boolean)
		value = v
		paint()
	end
	handle.get = function(): boolean
		return value
	end
	return handle
end

--- Regler. opts: parent, label, min, max, step, value, onChanged(value), format(value) -> text, layoutOrder.
--- Rückgabe: { frame, set = function(value), get = function() }.
function Kit.slider(opts: { [string]: any }): any
	local minV: number = opts.min or 0
	local maxV: number = opts.max or 1
	local step: number = opts.step or 0
	local value: number = math.clamp(opts.value or minV, minV, maxV)
	local format = opts.format or function(v: number): string
		return tostring(math.floor(v * 100 + 0.5)) .. " %"
	end
	local row: Frame = Kit.new("Frame", {
		Name = "Slider",
		Size = UDim2.new(1, 0, 0, 66),
		LayoutOrder = opts.layoutOrder or 0,
		BackgroundColor3 = Theme.colors.panel,
		BackgroundTransparency = 0,
		corner = Theme.corner.m,
		stroke = { color = Theme.colors.stroke, thickness = Theme.strokeWidth.thin },
	}, opts.parent)
	Kit.new("TextLabel", {
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.new(0.6, 0, 0, 22),
		Text = opts.label or "",
		Font = Theme.font.title,
	}, row)
	local valueLabel: TextLabel = Kit.new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 6),
		Size = UDim2.new(0.35, 0, 0, 22),
		Text = format(value),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Theme.colors.textDim,
	}, row)
	local bar: TextButton = Kit.new("TextButton", {
		Name = "Bar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.new(1, -28, 0, 16),
		BackgroundColor3 = Theme.colors.panelDark,
		BackgroundTransparency = 0,
		Text = "",
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = Theme.strokeWidth.thin },
	}, row)
	local fill: Frame = Kit.new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.colors.accent,
		BackgroundTransparency = 0,
		corner = Theme.corner.round,
		gradient = Theme.gradients.button,
	}, bar)
	local knob: Frame = Kit.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = 2 },
		ZIndex = 2,
	}, bar)
	local function paint()
		local t = if maxV > minV then (value - minV) / (maxV - minV) else 0
		fill.Size = UDim2.fromScale(t, 1)
		knob.Position = UDim2.new(t, 0, 0.5, 0)
		valueLabel.Text = format(value)
	end
	paint()

	local dragging = false
	local function setFromX(x: number)
		local width = bar.AbsoluteSize.X
		if width < 1 then
			return
		end
		local t = math.clamp((x - bar.AbsolutePosition.X) / width, 0, 1)
		local v = minV + t * (maxV - minV)
		if step > 0 then
			v = minV + math.floor((v - minV) / step + 0.5) * step
		end
		v = math.clamp(v, minV, maxV)
		if v ~= value then
			value = v
			paint()
			if opts.onChanged then
				opts.onChanged(value)
			end
		end
	end
	bar.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if
			dragging
			and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch)
		then
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	local handle: any = { frame = row }
	handle.set = function(v: number)
		value = math.clamp(v, minV, maxV)
		paint()
	end
	handle.get = function(): number
		return value
	end
	return handle
end

---------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------

local tooltipFrame: Frame? = nil
local tooltipLabel: TextLabel? = nil
local tooltipOwner: Instance? = nil
local tooltipToken = 0

local function ensureTooltip()
	if tooltipFrame then
		return
	end
	local layer = Kit.getLayer("tooltip")
	local frame: Frame = Kit.new("Frame", {
		Name = "Tooltip",
		Visible = false,
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		BackgroundColor3 = Theme.colors.panelDark,
		BackgroundTransparency = 0.02,
		corner = Theme.corner.m,
		stroke = { color = Theme.colors.outline, thickness = Theme.strokeWidth.thin },
		pad = 10,
		ZIndex = 5,
	}, layer)
	Kit.new("UISizeConstraint", { MaxSize = Vector2.new(300, 600) }, frame)
	local label: TextLabel = Kit.new("TextLabel", {
		Name = "Text",
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		TextWrapped = true,
		TextSize = Theme.textSize.small + 1,
		RichText = true,
		ZIndex = 6,
	}, frame)
	tooltipFrame = frame
	tooltipLabel = label
end

--- Tooltip sofort verstecken.
function Kit.hideTooltip()
	tooltipOwner = nil
	tooltipToken += 1
	if tooltipFrame then
		tooltipFrame.Visible = false
	end
end

--- STUDIO-TEST: Position mit UIScale (Handy 0.8, PC 1.0, 4K bis 1.4) und am Bildschirmrand prüfen.
--- Tooltip unter (oder über) einem GuiObject zeigen. Text darf RichText enthalten (<b>, <font color=...>).
function Kit.showTooltip(text: string, target: GuiObject)
	if Kit.Settings.tooltips ~= true then
		return
	end
	ensureTooltip()
	local frame = tooltipFrame :: Frame
	local label = tooltipLabel :: TextLabel
	label.Text = text
	frame.Position = UDim2.fromOffset(-5000, -5000) -- ausserhalb, bis die automatische Grösse feststeht
	frame.Visible = true
	tooltipOwner = target
	tooltipToken += 1
	local token = tooltipToken
	task.spawn(function()
		RunService.RenderStepped:Wait()
		if token ~= tooltipToken or target.Parent == nil then
			return
		end
		local root = rootFrame :: Frame
		-- Beide Positionen liegen im selben Bildschirm-Raum, darum stimmt der Unterschied.
		local rel = (target.AbsolutePosition - root.AbsolutePosition) / currentScale
		local targetSize = target.AbsoluteSize / currentScale
		local tipSize = frame.AbsoluteSize / currentScale
		local x = rel.X
		local y = rel.Y + targetSize.Y + 6
		if y + tipSize.Y > viewportSize.Y - 6 then
			y = rel.Y - tipSize.Y - 6
		end
		x = math.clamp(x, 6, math.max(6, viewportSize.X - tipSize.X - 6))
		y = math.max(y, 6)
		frame.Position = UDim2.fromOffset(x, y)
	end)
end

--- Hängt einen Tooltip an ein GuiObject: Maus darüber (PC) oder langes Drücken (Handy).
--- `content` ist ein Text oder eine Funktion, die den Text liefert (nil oder "" = nichts zeigen).
function Kit.tooltip(target: GuiObject, content: string | (() -> string?))
	local function getText(): string?
		if type(content) == "function" then
			return (content :: () -> string?)()
		end
		return content :: string
	end
	local hovering = false
	-- Wird das Ziel zerstört (Liste neu gebaut), kommt kein MouseLeave mehr: Tooltip selbst verstecken.
	target.Destroying:Connect(function()
		hovering = false
		if tooltipOwner == target then
			Kit.hideTooltip()
		end
	end)
	target.MouseEnter:Connect(function()
		hovering = true
		task.delay(Kit.Settings.tooltipDelay, function()
			if hovering and target.Parent then
				local text = getText()
				if text and text ~= "" then
					Kit.showTooltip(text, target)
				end
			end
		end)
	end)
	target.MouseLeave:Connect(function()
		hovering = false
		if tooltipOwner == target then
			Kit.hideTooltip()
		end
	end)
	-- Handy: Finger halten
	local holdToken = 0
	target.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			holdToken += 1
			local token = holdToken
			task.delay(Kit.Settings.tooltipTouchHold, function()
				if token == holdToken and target.Parent then
					local text = getText()
					if text and text ~= "" then
						Kit.showTooltip(text, target)
						task.delay(2.5, function()
							if tooltipOwner == target then
								Kit.hideTooltip()
							end
						end)
					end
				end
			end)
		end
	end)
	target.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			holdToken += 1
		end
	end)
end

---------------------------------------------------------------------------
-- Benachrichtigungen (Toast)
---------------------------------------------------------------------------

local toastContainer: Frame? = nil
local activeToasts: { CanvasGroup } = {}
local lastToastText = ""
local lastToastAt = 0

--- 13.12.2026: Meldungen im Stil des neuen Kit (UIStyle/Theme, Palette Urwald & Bernstein, 4 Farben): Verlauf in der
--- Farbe der Art, dunkle Kontur, Glanzstreifen, Icon links, weisse Schrift mit Kontur. Ohne UIStyle: alter Stil.
local styleTheme: any = nil
local styleButton: any = nil
local function toastStyle(kind: string?): any
	if styleTheme == nil then
		local ok, theme, button = pcall(function()
			local folder = script.Parent.Parent:WaitForChild("UIStyle", 2)
			return require(folder:WaitForChild("Theme") :: ModuleScript),
				require(folder:WaitForChild("Kit"):WaitForChild("Button") :: ModuleScript)
		end)
		styleTheme = if ok and type(theme) == "table" then theme else false
		styleButton = if ok and type(button) == "table" then button else false
	end
	if styleTheme == false then
		return nil
	end
	local T = styleTheme
	local pairOf, icon
	if kind == "success" then
		pairOf, icon = T.families.green, "check"
	elseif kind == "champion" then
		pairOf, icon = T.families.amber, "trophy"
	elseif kind == "warning" then
		pairOf, icon = T.families.amber, "warning"
	elseif kind == "error" or kind == "danger" then
		pairOf, icon = T.buttons.deny, "warning"
	else
		pairOf, icon = T.families.blue, "info"
	end
	return { top = pairOf.top, bottom = pairOf.bottom, icon = icon, outline = T.colors.outline, font = T.fonts.title }
end

--- 16.12.2026 (Wunsch des Nutzers): Meldung in Design A/B (UI/ToastStyles). false = nicht gebaut (altes Aussehen).
local toastStyles: any = nil
local function newToast(container: Frame, text: string, kind: string?, seconds: number): boolean
	local styleName = Kit.Settings.toastStyle
	if styleName ~= "A" and styleName ~= "B" then
		return false
	end
	if toastStyles == nil then
		local module = script.Parent:FindFirstChild("ToastStyles")
		local ok, result = pcall(function()
			return if module then require(module :: ModuleScript) else nil
		end)
		toastStyles = if ok and type(result) == "table" then result else false
	end
	if toastStyles == false then
		return false
	end
	local ok, toast, duration = pcall(toastStyles.build, styleName, container, text, kind, seconds)
	if not ok or typeof(toast) ~= "Instance" then
		if not ok then
			warn(`[Kit] Meldung ({styleName}) fehlgeschlagen: {toast}`)
		end
		return false
	end
	local group = toast :: CanvasGroup
	local festive = toastStyles.isFestive(text, kind)
	table.insert(activeToasts, group)
	TweenService:Create(group, TweenInfo.new(Theme.anim.normal), { GroupTransparency = 0 }):Play()
	Kit.popIn(group, if festive then 0.55 else 0.8, if festive then Theme.anim.pop + 0.1 else Theme.anim.normal + 0.05)
	task.delay(tonumber(duration) or seconds, function()
		if group.Parent == nil then
			return
		end
		local tween = TweenService:Create(group, TweenInfo.new(Theme.anim.slow), { GroupTransparency = 1 })
		tween.Completed:Connect(function()
			local index = table.find(activeToasts, group)
			if index then
				table.remove(activeToasts, index)
			end
			group:Destroy()
		end)
		tween:Play()
	end)
	return true
end

--- 16.12.2026: Design der Meldungen umschalten ("A" | "B" | "alt"), gilt für neue Meldungen.
function Kit.setToastStyle(styleName: string)
	Kit.Settings.toastStyle = styleName
end

--- Kurze Meldung oben in der Mitte. kind: "info" (Standard), "success", "error", "warning"; 16.12.2026 auch
--- "unlock" / "celebrate" / "reward" (festlich). Freischaltungen als "success" erkennt UI/ToastStyles am Text.
function Kit.toast(text: string, kind: string?, seconds: number?)
	if text == "" then
		return
	end
	local now = os.clock()
	if text == lastToastText and now - lastToastAt < 1 then
		return
	end
	lastToastText = text
	lastToastAt = now
	seconds = math.max((seconds or Kit.Settings.toastSeconds) * Kit.Settings.toastTimeFactor, Kit.Settings.toastMinSeconds) -- 19.12.2026

	if toastContainer == nil or toastContainer.Parent == nil then
		local layer = Kit.getLayer("toasts")
		-- 16.12.2026: 440 breit (festliche Meldungen in Design A/B sind 430 + Rand)
		toastContainer = Kit.new("Frame", {
			Name = "ToastContainer",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, Kit.Settings.toastTop),
			Size = UDim2.fromOffset(440, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			list = { dir = "V", gap = 6, ha = "Center" },
		}, layer)
		Kit.new("UISizeConstraint", { MaxSize = Vector2.new(440, 2000) }, toastContainer)
	end
	local container = toastContainer :: Frame
	while #activeToasts >= Kit.Settings.maxToasts do
		local oldest = table.remove(activeToasts, 1)
		if oldest then
			oldest:Destroy()
		end
	end

	-- 16.12.2026 (Wunsch des Nutzers): neue Designs A/B aus UI/ToastStyles; bei Fehler weiter mit altem Stil.
	if newToast(container, text, kind, seconds or Kit.Settings.toastSeconds) then
		return
	end

	local style = toastStyle(kind)
	if style then
		local toast: CanvasGroup = Kit.new("CanvasGroup", {
			Name = "Toast",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			GroupTransparency = 1,
			pad = 3, -- Platz für die Kontur (CanvasGroup schneidet ab)
		}, container)
		local body: Frame = Kit.new("Frame", {
			Name = "Body",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0,
			corner = 8,
			stroke = { color = style.outline, thickness = 3 },
		}, toast)
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90
		gradient.Color = ColorSequence.new(style.top, style.bottom)
		gradient.Parent = body
		Kit.new("Frame", {
			Name = "Gloss",
			Position = UDim2.fromOffset(6, 4),
			Size = UDim2.new(1, -12, 0, 8),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.72,
			corner = 4,
		}, body)
		if styleButton then
			pcall(styleButton.icon, style.icon, 30, body, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 10, 0.5, 0),
				ZIndex = 3,
			})
		end
		Kit.new("TextLabel", {
			Name = "Text",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Text = text,
			TextWrapped = true,
			TextSize = Theme.textSize.body + 1,
			Font = style.font,
			TextColor3 = Color3.new(1, 1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
			textStroke = { color = style.outline },
			pad = { l = 46, r = 16, t = 10, b = 10 },
		}, body)
		table.insert(activeToasts, toast)
		TweenService:Create(toast, TweenInfo.new(Theme.anim.normal), { GroupTransparency = 0 }):Play()
		Kit.popIn(toast, 0.75, Theme.anim.normal + 0.05)
		task.delay(seconds or Kit.Settings.toastSeconds, function()
			if toast.Parent == nil then
				return
			end
			local tween = TweenService:Create(toast, TweenInfo.new(Theme.anim.slow), { GroupTransparency = 1 })
			tween.Completed:Connect(function()
				local index = table.find(activeToasts, toast)
				if index then
					table.remove(activeToasts, index)
				end
				toast:Destroy()
			end)
			tween:Play()
		end)
		return
	end

	local color = Theme.kindColor(kind)
	local toast: CanvasGroup = Kit.new("CanvasGroup", {
		Name = "Toast",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.colors.panelDark:Lerp(color, 0.25),
		BackgroundTransparency = 0.02,
		GroupTransparency = 1,
		corner = Theme.corner.l,
		stroke = { color = color, thickness = 3 },
	}, container)
	Kit.new("TextLabel", {
		Name = "Text",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = text,
		TextWrapped = true,
		TextSize = Theme.textSize.body,
		Font = Theme.font.bold,
		TextXAlignment = Enum.TextXAlignment.Center,
		textStroke = { color = Theme.colors.outline },
		pad = { l = 16, r = 16, t = 10, b = 10 },
	}, toast)
	table.insert(activeToasts, toast)

	TweenService:Create(toast, TweenInfo.new(Theme.anim.normal), { GroupTransparency = 0 }):Play()
	Kit.popIn(toast, 0.75, Theme.anim.normal + 0.05)
	task.delay(seconds or Kit.Settings.toastSeconds, function()
		if toast.Parent == nil then
			return
		end
		local tween = TweenService:Create(toast, TweenInfo.new(Theme.anim.slow), { GroupTransparency = 1 })
		tween.Completed:Connect(function()
			local index = table.find(activeToasts, toast)
			if index then
				table.remove(activeToasts, index)
			end
			toast:Destroy()
		end)
		tween:Play()
	end)
end

---------------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------------

type WindowHandle = {
	frame: Frame,
	dim: TextButton,
	content: Frame,
	headerRight: Frame,
	titleLabel: TextLabel,
	open: () -> (),
	close: () -> (),
	isOpen: () -> boolean,
	setTitle: (text: string) -> (),
	destroy: () -> (),
}

local openWindows: { [WindowHandle]: boolean } = {}

--- Schliesst alle offenen Kit-Fenster (ausser `except`).
function Kit.closeAllWindows(except: WindowHandle?)
	local list: { WindowHandle } = {}
	for window in openWindows do
		if window ~= except then
			table.insert(list, window)
		end
	end
	for _, window in list do
		window.close()
	end
end

--- Fenster mit Titel-Band und grossem rotem Schliessen-Knopf (X), springt beim Öffnen auf (Pop-in).
--- opts: title, width, height (Höchstgrösse in virtuellen Pixeln), onOpen, onClose,
--- closeOnDim (Standard true: Tippen neben das Fenster schliesst), layer (Standard "windows"),
--- icon (Icon-Name aus Config/UiIcons oder Emoji vor dem Titel), color (Farbe des Titel-Bands, Standard Theme.colors.header).
--- Der Inhalt kommt in `win.content` (Frame unter der Titelleiste, mit Rand 12). `win.headerRight` ist ein Frame
--- rechts in der Titelleiste für kleine Knöpfe.
--- Blätter- und Wurzel-Ecken (UIStyle Theme.decor) HINTER dem Fenster. Das Fenster schneidet ab (ClipsDescendants),
--- darum liegt die Deko in einem Geschwister-Rahmen mit gleicher Grösse, gleicher Grössen-Grenze und gleichem Pop.
local DecorTheme = require(script.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Theme") :: ModuleScript) :: any
local function addWindowDecor(dim: GuiObject, frame: Frame, pop: UIScale, maxW: number, maxH: number)
	local d = DecorTheme.decor
	if not d or not d.enabled then
		return
	end
	local box: Frame = Kit.new("Frame", {
		Name = "WindowDecor",
		AnchorPoint = frame.AnchorPoint,
		Position = frame.Position,
		Size = frame.Size,
		ZIndex = 0,
		Active = false,
	}, dim)
	Kit.new("UISizeConstraint", { MaxSize = Vector2.new(maxW, maxH) }, box)
	local scale: UIScale = Kit.new("UIScale", { Scale = pop.Scale }, box)
	pop:GetPropertyChangedSignal("Scale"):Connect(function()
		scale.Scale = pop.Scale
	end)
	frame:GetPropertyChangedSignal("Size"):Connect(function()
		box.Size = frame.Size
	end)
	local k = d.corner
	local images = {}
	for _, spot in {
		{ "DecorTL", d.topLeft, Vector2.new(k, k), UDim2.fromScale(0, 0) },
		{ "DecorTR", d.topRight, Vector2.new(1 - k, k), UDim2.fromScale(1, 0) },
		{ "DecorBL", d.bottomLeft, Vector2.new(k, 1 - k), UDim2.fromScale(0, 1) },
		{ "DecorBR", d.bottomRight, Vector2.new(1 - k, 1 - k), UDim2.fromScale(1, 1) },
	} do
		table.insert(images, Kit.new("ImageLabel", {
			Name = spot[1],
			Image = spot[2],
			ImageTransparency = d.transparency,
			BackgroundTransparency = 1,
			AnchorPoint = spot[3],
			Position = spot[4],
			ZIndex = 0,
		}, box))
	end
	-- Grösse wie im neuen Kit: kürzere Seite * scale, begrenzt (in Fenster-Pixeln, ohne Pop)
	local function resize()
		local abs = box.AbsoluteSize / math.max(scale.Scale, 0.01)
		local s = math.clamp(math.min(abs.X, abs.Y) * d.scale, d.minSize, d.maxSize)
		for _, img in images do
			img.Size = UDim2.fromOffset(s, s)
		end
	end
	box:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	resize()
end

function Kit.window(opts: { [string]: any }): WindowHandle
	local layer = Kit.getLayer(opts.layer or "windows")
	local maxW: number = opts.width or Theme.sizes.windowMaxWidth
	local maxH: number = opts.height or Theme.sizes.windowMaxHeight

	local dim: TextButton = Kit.new("TextButton", {
		Name = (opts.name or opts.title or "Window") .. "Dim",
		Size = FULL,
		BackgroundColor3 = Theme.colors.overlay,
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Visible = false,
		Active = true,
	}, layer)
	local frame: Frame = Kit.new("Frame", {
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.95, 0, 0.94, 0),
		BackgroundColor3 = Theme.colors.window,
		BackgroundTransparency = 0,
		Active = true,
		ClipsDescendants = true,
		corner = Theme.corner.l,
		stroke = { color = Theme.colors.outline, thickness = Theme.strokeWidth.window },
		gradient = Theme.sequence(Color3.new(1, 1, 1), Color3.fromRGB(170, 175, 195)),
	}, dim)
	Kit.new("UISizeConstraint", { MaxSize = Vector2.new(maxW, maxH) }, frame)
	local pop: UIScale = Kit.new("UIScale", { Scale = 1 }, frame)
	addWindowDecor(dim, frame, pop, maxW, maxH)

	-- Titel-Band: oben runde Ecken (wie das Fenster), unten gerade (Füllstück), darunter eine dunkle Linie.
	local bandColor: Color3 = opts.color or Theme.colors.header
	local header: Frame = Kit.new("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, Theme.sizes.headerHeight),
		BackgroundColor3 = bandColor,
		BackgroundTransparency = 0,
		corner = Theme.corner.l,
		gradient = Theme.sequence(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 210)),
	}, frame)
	Kit.new("Frame", {
		Name = "HeaderFill",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0.5, 0),
		BackgroundColor3 = bandColor,
		BackgroundTransparency = 0,
		gradient = Theme.sequence(Color3.fromRGB(228, 228, 233), Color3.fromRGB(200, 200, 210)),
	}, header)
	Kit.new("Frame", {
		Name = "HeaderLine",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = Theme.colors.outline,
		BackgroundTransparency = 0,
		ZIndex = 2,
	}, header)
	local titleText: string = opts.title or ""
	local iconPrefix = ""
	if opts.icon then
		local _, emoji = Theme.icon(opts.icon)
		iconPrefix = (if string.match(opts.icon, "^%a+$") then emoji else opts.icon) .. " "
	end
	local titleLabel: TextLabel = Kit.new("TextLabel", {
		Name = "Title",
		Position = UDim2.fromOffset(18, 0),
		Size = UDim2.new(1, -150, 1, -3),
		Text = iconPrefix .. titleText,
		TextSize = Theme.textSize.title,
		Font = Theme.font.title,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 2,
		textStroke = { color = Theme.colors.outline, thickness = 3 },
	}, header)
	local headerRight: Frame = Kit.new("Frame", {
		Name = "HeaderRight",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -(Theme.sizes.closeButton + 16), 0.5, -1),
		Size = UDim2.fromOffset(0, 40),
		AutomaticSize = Enum.AutomaticSize.X,
		list = { dir = "H", gap = 6, ha = "Right", va = "Center" },
		ZIndex = 2,
	}, header)

	local content: Frame = Kit.new("Frame", {
		Name = "Content",
		Position = UDim2.fromOffset(0, Theme.sizes.headerHeight),
		Size = UDim2.new(1, 0, 1, -Theme.sizes.headerHeight),
		pad = Theme.spacing.m,
	}, frame)

	local win: any = {}
	local isOpen = false

	local closeSize = Theme.sizes.closeButton - 8
	local closeButton: TextButton = Kit.new("TextButton", {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, -1),
		Size = UDim2.fromOffset(closeSize, closeSize),
		BackgroundColor3 = Theme.colors.danger,
		BackgroundTransparency = 0,
		Text = "X",
		TextSize = Theme.textSize.header + 2,
		Font = Theme.font.title,
		corner = Theme.corner.m,
		stroke = { color = Theme.colors.outline, thickness = Theme.strokeWidth.button },
		gradient = Theme.gradients.button,
		textStroke = { color = Theme.colors.outline },
		ZIndex = 3,
	}, header)
	Kit.bounce(closeButton, 1.1, 0.9)

	win.frame = frame
	win.dim = dim
	win.content = content
	win.headerRight = headerRight
	win.titleLabel = titleLabel

	win.isOpen = function(): boolean
		return isOpen
	end
	win.setTitle = function(text: string)
		titleLabel.Text = iconPrefix .. text
	end
	win.open = function()
		if isOpen then
			return
		end
		isOpen = true
		openWindows[win] = true
		Kit.hideTooltip()
		dim.Visible = true
		dim.BackgroundTransparency = 1
		pop.Scale = Theme.anim.popFrom
		TweenService:Create(dim, TweenInfo.new(Theme.anim.fast), { BackgroundTransparency = 0.45 }):Play()
		TweenService:Create(pop, TweenInfo.new(Theme.anim.pop, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
			:Play()
		if opts.onOpen then
			task.spawn(opts.onOpen)
		end
		if UserInputService.GamepadEnabled then
			task.defer(function()
				for _, d in content:GetDescendants() do
					if d:IsA("GuiButton") and (d :: GuiButton).Selectable then
						GuiService.SelectedObject = d :: GuiButton
						break
					end
				end
			end)
		end
	end
	win.close = function()
		if not isOpen then
			return
		end
		isOpen = false
		openWindows[win] = nil
		Kit.hideTooltip()
		dim.Visible = false
		if opts.onClose then
			task.spawn(opts.onClose)
		end
	end
	win.destroy = function()
		isOpen = false
		openWindows[win] = nil
		dim:Destroy()
	end

	closeButton.Activated:Connect(function()
		win.close()
	end)
	closeButton.MouseEnter:Connect(function()
		closeButton.BackgroundColor3 = Theme.colors.danger:Lerp(Color3.new(1, 1, 1), 0.18)
	end)
	closeButton.MouseLeave:Connect(function()
		closeButton.BackgroundColor3 = Theme.colors.danger
	end)
	if opts.closeOnDim ~= false then
		dim.Activated:Connect(function()
			win.close()
		end)
	end
	return win :: WindowHandle
end

---------------------------------------------------------------------------
-- Bestätigungsdialog
---------------------------------------------------------------------------

--- STUDIO-TEST: Sehr lange Inhalte wachsen mit (kein Scrollen). Lange Listen darum in `build` in einen ScrollingFrame legen.
--- Modaler Dialog. opts: title, message (Text) oder lines = { Text ... }, confirmText (Standard "OK"),
--- cancelText (Standard "Abbrechen", nil bei alert), kind ("primary" | "danger" | "success"), onConfirm, onCancel,
--- build = function(container: Frame) (eigener Inhalt zwischen Text und Knöpfen), confirmEnabled (Standard true).
--- Rückgabe: { close = function, frame, content, setConfirmEnabled = function(bool), setMessage = function(text) }.
function Kit.confirm(opts: { [string]: any }): any
	local layer = Kit.getLayer("overlay")
	local dim: TextButton = Kit.new("TextButton", {
		Name = "ConfirmDim",
		Size = FULL,
		BackgroundColor3 = Theme.colors.overlay,
		BackgroundTransparency = 0.35,
		Text = "",
		AutoButtonColor = false,
		Active = true,
	}, layer)
	local frame: Frame = Kit.new("Frame", {
		Name = "Confirm",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.92, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.colors.window,
		BackgroundTransparency = 0,
		Active = true,
		corner = Theme.corner.l,
		stroke = { color = Theme.colors.outline, thickness = Theme.strokeWidth.window },
		gradient = Theme.sequence(Color3.new(1, 1, 1), Color3.fromRGB(170, 175, 195)),
		pad = Theme.spacing.l,
		list = { dir = "V", gap = Theme.spacing.m },
	}, dim)
	Kit.new("UISizeConstraint", { MaxSize = Vector2.new(opts.width or 460, 4000) }, frame)
	Kit.popIn(frame)

	Kit.label({
		parent = frame,
		name = "Title",
		text = opts.title or "Confirm",
		textSize = Theme.textSize.header + 2,
		title = true,
		align = "Center",
		color = if opts.kind == "danger" then Theme.colors.danger:Lerp(Color3.new(1, 1, 1), 0.35) else Theme.colors.text,
		outline = { color = Theme.colors.outline, thickness = 3 },
		layoutOrder = 1,
	})
	local messageLabel: TextLabel? = nil
	local message: string? = opts.message
	if opts.lines then
		message = table.concat(opts.lines, "\n")
	end
	if message and message ~= "" then
		messageLabel = Kit.label({
			parent = frame,
			name = "Message",
			text = message,
			textSize = Theme.textSize.body,
			color = Theme.colors.textDim,
			align = if opts.lines then "Left" else "Center",
			layoutOrder = 2,
		})
	end
	local custom: Frame = Kit.new("Frame", {
		Name = "Custom",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 3,
		list = { dir = "V", gap = Theme.spacing.s },
	}, frame)
	if opts.build then
		opts.build(custom)
	end
	local buttons: Frame = Kit.new("Frame", {
		Name = "Buttons",
		Size = UDim2.new(1, 0, 0, Theme.sizes.buttonHeight + 4),
		LayoutOrder = 4,
		list = { dir = "H", gap = Theme.spacing.m, ha = "Center" },
	}, frame)

	local handle: any = { frame = frame, content = custom }
	local closed = false
	handle.close = function()
		if closed then
			return
		end
		closed = true
		dim:Destroy()
	end
	handle.setMessage = function(text: string)
		if messageLabel then
			messageLabel.Text = text
		end
	end

	local hasCancel = opts.cancelText ~= false and opts.alert ~= true
	local buttonWidth = if hasCancel then UDim2.new(0.5, -6, 1, 0) else UDim2.new(0.6, 0, 1, 0)
	if hasCancel then
		Kit.button({
			parent = buttons,
			text = opts.cancelText or "Cancel",
			style = "secondary",
			size = buttonWidth,
			layoutOrder = 1,
			onClick = function()
				handle.close()
				if opts.onCancel then
					opts.onCancel()
				end
			end,
		})
	end
	local confirmButton = Kit.button({
		parent = buttons,
		text = opts.confirmText or "OK",
		style = opts.kind or "primary",
		size = buttonWidth,
		layoutOrder = 2,
		enabled = opts.confirmEnabled ~= false,
		onClick = function()
			handle.close()
			if opts.onConfirm then
				opts.onConfirm()
			end
		end,
	})
	handle.confirmButton = confirmButton
	handle.setConfirmEnabled = function(enabled: boolean)
		Kit.setButton(confirmButton, { enabled = enabled })
	end
	return handle
end

--- Hinweis mit einem OK-Knopf. opts: title, message, lines, confirmText, onConfirm.
function Kit.alert(opts: { [string]: any }): any
	local copy: { [string]: any } = table.clone(opts)
	copy.alert = true
	copy.cancelText = false
	return Kit.confirm(copy)
end

---------------------------------------------------------------------------
-- Dino: Name, 3D-Vorschau, Karte
---------------------------------------------------------------------------

--- Anzeigename einer Dino- oder Hybrid-ID. (Fehler-Runde C, docs/ABGLEICH.md V4: Fantasy-Zweig entfernt.)
function Kit.dinoName(dinoId: string): string
	local dino = DinosConfig.byId[dinoId]
	if dino then
		return dino.displayName
	end
	local hybrid = HybridsConfig.byId[dinoId]
	if hybrid then
		return hybrid.displayName
	end
	return dinoId
end

--- 3D-Vorschau (ViewportFrame) eines Dinos über DinoBuilder. Das Modell wird in einer Warteschlange gebaut
--- (wenige pro Frame), damit viele Karten nicht ruckeln.
--- opts: parent, dinoId, variant ("None"), silhouette (nur dunkler Umriss), spin (dreht sich langsam),
--- detail ("low" Standard, "full" für grosse Ansicht), size, position, zIndex, layoutOrder, fit (Abstand, Standard 0.85),
--- priority (true = vorn in die Warteschlange).
--- Rückgabe: { frame, setDino = function(dinoId, variant?, silhouette?), setSpin = function(bool), destroy = function }.
function Kit.dinoViewport(opts: { [string]: any }): ViewportHandle
	ensureGui()
	local vp: ViewportFrame = Kit.new("ViewportFrame", {
		Name = "DinoViewport",
		Size = opts.size or FULL,
		Position = opts.position,
		AnchorPoint = opts.anchor,
		LayoutOrder = opts.layoutOrder or 0,
		ZIndex = opts.zIndex or 1,
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(150, 150, 165),
		LightColor = Color3.fromRGB(255, 250, 240),
		LightDirection = Vector3.new(-1, -1.2, -0.8),
	}, opts.parent)
	local camera = Instance.new("Camera")
	camera.FieldOfView = Kit.Settings.cameraFov
	camera.Parent = vp
	vp.CurrentCamera = camera

	local handle: any = {
		frame = vp,
		camera = camera,
		model = nil,
		center = Vector3.new(0, 1, 0),
		radius = 4,
		angle = 0,
		fit = opts.fit or Kit.Settings.cameraFit,
		token = 0,
		spin = opts.spin == true,
		destroyed = false,
		rainbowModel = false,
	}
	local detail: string = opts.detail or "low"
	local priority: boolean = opts.priority == true

	handle.setDino = function(dinoId: string, variant: string?, silhouette: boolean?)
		handle.token += 1
		local job = {
			handle = handle,
			token = handle.token,
			dinoId = dinoId,
			variant = variant or "None",
			silhouette = silhouette == true,
			detail = detail,
		}
		if priority then
			table.insert(buildQueue, 1, job)
		else
			table.insert(buildQueue, job)
		end
		ensureTick()
	end
	handle.setSpin = function(value: boolean)
		handle.spin = value
		if value then
			spinning[handle] = true
		else
			spinning[handle] = nil
		end
	end
	handle.destroy = function()
		handle.destroyed = true
		handle.token += 1
		spinning[handle] = nil
		rainbowModels[handle] = nil
		vp:Destroy()
	end

	if handle.spin then
		spinning[handle] = true
	end
	if opts.dinoId then
		handle.setDino(opts.dinoId, opts.variant, opts.silhouette)
	end
	return handle :: ViewportHandle
end

local FLAG_PILLS = {
	{ key = "vault", text = "Vault", color = Color3.fromRGB(150, 150, 170) },
	{ key = "inTeam", text = "Team", color = Color3.fromRGB(240, 120, 70) },
	{ key = "companion", text = "Pet", color = Color3.fromRGB(110, 210, 140) },
	{ key = "inPark", text = "Park", color = Color3.fromRGB(110, 170, 250) },
	{ key = "inTrade", text = "Trade", color = Color3.fromRGB(230, 200, 90) },
	{ key = "locked", text = "Protected", color = Color3.fromRGB(190, 190, 205) },
	{ key = "favorite", text = "Fav", color = Color3.fromRGB(255, 210, 90) },
}

--- Dino-Karte. opts:
---   parent, dino (Tabelle: dinoId, name?, rarity, variant, level, fossilized, isHybrid, uid, und optional die Flags
---   inTeam, companion, inPark, inTrade, locked, favorite), onClick(dino), selected, dimmed, small (kleinere Karte),
---   silhouette (Lexikon: nicht gefunden: Umriss, "???"), hiddenName (Text statt Name, z. B. "???"), subtitle (eigene Zeile),
---   showFlags (Standard true), layoutOrder, name, width, height.
--- Rückgabe: { frame (TextButton), update = function(dino), setSelected = function(bool), setDimmed = function(bool),
---            destroy = function, dino }.
function Kit.dinoCard(opts: { [string]: any }): any
	local small: boolean = opts.small == true
	local width: number = opts.width or (if small then Theme.sizes.cardWidthSmall else Theme.sizes.cardWidth)
	local height: number = opts.height or (if small then Theme.sizes.cardHeightSmall else Theme.sizes.cardHeight)
	local dino: any = opts.dino or {}
	local silhouette: boolean = opts.silhouette == true
	local viewportHeight = math.floor(height * 0.6)

	local rarity: string = dino.rarity or "Common"
	local card: TextButton = Kit.new("TextButton", {
		Name = opts.name or "DinoCard",
		Size = UDim2.fromOffset(width, height),
		LayoutOrder = opts.layoutOrder or 0,
		BackgroundColor3 = if silhouette then Theme.colors.silhouetteBg else Theme.rarityDark(rarity),
		BackgroundTransparency = 0,
		Text = "",
		AutoButtonColor = false,
		ClipsDescendants = true,
		corner = Theme.corner.m,
		gradient = Theme.sequence(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 165)),
	}, opts.parent)
	local stroke: UIStroke = Kit.new("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
		Color = if silhouette then Theme.colors.stroke else Theme.rarityColor(rarity),
		Thickness = if silhouette then 2 else Theme.rarityStroke(rarity),
	}, card)

	local modelArea: Frame = Kit.new("Frame", {
		Name = "ModelArea",
		Position = UDim2.fromOffset(3, 3),
		Size = UDim2.new(1, -6, 0, viewportHeight),
		BackgroundColor3 = if silhouette then Theme.colors.silhouetteBg else Theme.colors.panelDark,
		BackgroundTransparency = if silhouette then 0.2 else 0.6,
		corner = Theme.corner.s,
		ClipsDescendants = true,
	}, card)

	local viewport: any = nil
	local fallbackLabel: TextLabel? = nil
	local lastModelKey = ""

	local levelLabel: TextLabel = Kit.new("TextLabel", {
		Name = "Level",
		Position = UDim2.fromOffset(6, 5),
		Size = UDim2.fromOffset(60, 16),
		Text = "",
		TextSize = Theme.textSize.small,
		Font = Theme.font.title,
		ZIndex = 4,
		textStroke = { thickness = 1.5 },
	}, card)
	-- uiview 08.12.2026: lange Variantennamen ("Diamond") liefen auf kleinen Karten links über "Lv 12".
	-- Jetzt: Platz rechts neben dem Level (ab x 50), Text schrumpft bis auf 9 px statt überzulaufen.
	local variantLabel: TextLabel = Kit.new("TextLabel", {
		Name = "Variant",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 5),
		Size = UDim2.fromOffset(math.max(20, width - 56), 16),
		Text = "",
		TextSize = Theme.textSize.small,
		TextScaled = true,
		Font = Theme.font.title,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 4,
		textStroke = { thickness = 1.5 },
	}, card)
	Kit.new("UITextSizeConstraint", { MaxTextSize = Theme.textSize.small, MinTextSize = 9 }, variantLabel)
	local flagsFrame: Frame = Kit.new("Frame", {
		Name = "Flags",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 6, 0, viewportHeight - 2),
		Size = UDim2.new(1, -12, 0, 14),
		list = { dir = "H", gap = 3, va = "Bottom" },
		ZIndex = 4,
	}, card)
	local nameLabel: TextLabel = Kit.new("TextLabel", {
		Name = "Name",
		Position = UDim2.fromOffset(6, viewportHeight + 5),
		Size = UDim2.new(1, -12, 0, 18),
		Text = "",
		TextSize = if small then Theme.textSize.small else Theme.textSize.body - 1,
		Font = Theme.font.bold,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 4,
		textStroke = { thickness = 1.5 },
	}, card)
	local rarityLabel: TextLabel = Kit.new("TextLabel", {
		Name = "Rarity",
		Position = UDim2.fromOffset(6, viewportHeight + 5 + 17),
		Size = UDim2.new(1, -12, 0, 16),
		Text = "",
		TextSize = Theme.textSize.small - 1,
		Font = Theme.font.title,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 4,
		textStroke = { thickness = 1.5 },
	}, card)
	local selectedOverlay: Frame = Kit.new("Frame", {
		Name = "Selected",
		Size = FULL,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.82,
		Visible = false,
		ZIndex = 8,
		corner = Theme.corner.m,
	}, card)
	local dimOverlay: Frame = Kit.new("Frame", {
		Name = "Dim",
		Size = FULL,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.55,
		Visible = false,
		ZIndex = 9,
	}, card)

	-- Farbwechsel nur, solange er gebraucht wird (Karten werden wiederverwendet: Secret -> normal muss ihn beenden).
	local rainbowStrokeStop: (() -> ())? = nil
	local rainbowRarityStop: (() -> ())? = nil
	local rainbowVariantStop: (() -> ())? = nil
	-- Glanz am Rahmen ab Legendär (nicht Secret: der läuft im Regenbogen)
	local shineStop: (() -> ())? = nil
	local shineRarity: string? = nil
	local selected = opts.selected == true

	local function setRainbow(current: (() -> ())?, wanted: boolean, obj: Instance, prop: string): (() -> ())?
		if wanted then
			if current == nil then
				return Kit.rainbow(obj, prop)
			end
			return current
		end
		if current ~= nil then
			current()
		end
		return nil
	end

	local function applyStroke()
		if selected then
			rainbowStrokeStop = setRainbow(rainbowStrokeStop, false, stroke, "Color")
			stroke.Color = Color3.new(1, 1, 1)
			stroke.Thickness = 4
		else
			stroke.Color = if silhouette then Theme.colors.stroke else Theme.rarityColor(dino.rarity or "Common")
			stroke.Thickness = if silhouette then 2 else Theme.rarityStroke(dino.rarity or "Common")
			rainbowStrokeStop = setRainbow(rainbowStrokeStop, not silhouette and Theme.isRainbowRarity(dino.rarity), stroke, "Color")
		end
		local r: string = dino.rarity or "Common"
		local wantShine = not selected and not silhouette and Theme.rarityGlow(r) and not Theme.isRainbowRarity(r)
		if wantShine then
			if shineStop == nil or shineRarity ~= r then
				if shineStop then
					shineStop()
				end
				shineStop = Kit.shine(stroke, Theme.rarityColor(r))
				shineRarity = r
			end
			-- Der Verlauf färbt den Rahmen (Seltenheitsfarbe mit weissem Lichtstreifen): Grundfarbe weiss.
			stroke.Color = Color3.new(1, 1, 1)
		elseif shineStop then
			shineStop()
			shineStop = nil
			shineRarity = nil
		end
	end

	local function refresh()
		local r: string = dino.rarity or "Common"
		card.BackgroundColor3 = if silhouette then Theme.colors.silhouetteBg else Theme.rarityDark(r)
		if silhouette then
			nameLabel.Text = opts.hiddenName or "???"
			nameLabel.TextColor3 = Theme.colors.textDim
			rarityLabel.Text = opts.subtitle or ""
			rarityLabel.TextColor3 = Theme.colors.textDim
			levelLabel.Text = ""
			variantLabel.Text = ""
			rainbowRarityStop = setRainbow(rainbowRarityStop, false, rarityLabel, "TextColor3")
			rainbowVariantStop = setRainbow(rainbowVariantStop, false, variantLabel, "TextColor3")
		else
			nameLabel.Text = opts.hiddenName or dino.name or Kit.dinoName(dino.dinoId or "")
			nameLabel.TextColor3 = Theme.colors.text
			rarityLabel.Text = opts.subtitle or Theme.rarityName(r)
			rarityLabel.TextColor3 = Theme.rarityColor(r)
			rainbowRarityStop = setRainbow(rainbowRarityStop, opts.subtitle == nil and Theme.isRainbowRarity(r), rarityLabel, "TextColor3")
			if opts.showLevel == false or dino.level == nil then
				levelLabel.Text = ""
			else
				levelLabel.Text = "Lv " .. tostring(dino.level)
			end
			levelLabel.TextColor3 = Theme.colors.text
			local variant: string = dino.variant or "None"
			if dino.fossilized then
				variantLabel.Text = if variant ~= "None" then variant .. " F" else "Fossil"
			elseif variant ~= "None" then
				variantLabel.Text = Theme.variantName(variant)
			else
				variantLabel.Text = ""
			end
			variantLabel.TextColor3 = Theme.variantTextColor(variant)
			rainbowVariantStop = setRainbow(rainbowVariantStop, variant == "Rainbow", variantLabel, "TextColor3")
		end
		-- Flags
		for _, child in flagsFrame:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		if opts.showFlags ~= false and not silhouette then
			local shown = 0
			for index, flag in FLAG_PILLS do
				if dino[flag.key] and shown < 2 then
					shown += 1
					local pill = Kit.pill(flagsFrame, flag.text, flag.color)
					pill.LayoutOrder = index
				end
			end
		end
		applyStroke()
		-- Modell
		local key = (dino.dinoId or "") .. "|" .. (dino.variant or "None") .. "|" .. tostring(silhouette)
		if key ~= lastModelKey and dino.dinoId then
			lastModelKey = key
			if Kit.Settings.use3D then
				if fallbackLabel then
					fallbackLabel:Destroy()
					fallbackLabel = nil
				end
				if viewport == nil then
					viewport = Kit.dinoViewport({
						parent = modelArea,
						zIndex = 2,
						detail = "low",
					})
				end
				viewport.setDino(dino.dinoId, dino.variant, silhouette)
			else
				-- Einfache Karte ohne 3D: Buchstabe des Namens (bei Wiederverwendung wird er aktualisiert)
				local letter = string.upper(string.sub(Kit.dinoName(dino.dinoId), 1, 1))
				if fallbackLabel == nil then
					fallbackLabel = Kit.new("TextLabel", {
						Size = FULL,
						Text = "",
						TextSize = Theme.textSize.huge,
						Font = Theme.font.black,
						TextXAlignment = Enum.TextXAlignment.Center,
						ZIndex = 2,
					}, modelArea)
				end
				local label = fallbackLabel :: TextLabel
				label.Text = if silhouette then "?" else letter
				label.TextColor3 = if silhouette then Theme.colors.textDim else Theme.rarityColor(dino.rarity or "Common")
			end
		end
	end
	refresh()

	selectedOverlay.Visible = selected
	dimOverlay.Visible = opts.dimmed == true

	local handle: any = { frame = card, dino = dino }
	handle.update = function(newDino: any)
		dino = newDino
		handle.dino = newDino
		refresh()
	end
	handle.setSelected = function(value: boolean)
		selected = value
		selectedOverlay.Visible = value
		applyStroke()
	end
	handle.setDimmed = function(value: boolean)
		dimOverlay.Visible = value
	end
	handle.destroy = function()
		if viewport then
			viewport.destroy()
		end
		card:Destroy()
	end
	if opts.onClick then
		Kit.bounce(card, 1.04, 0.96)
		card.Activated:Connect(function()
			opts.onClick(dino)
		end)
	end
	return handle
end

---------------------------------------------------------------------------
-- Raster mit Seiten
---------------------------------------------------------------------------

--- Raster mit Seiten für viele Einträge (Dino-Karten). opts:
---   parent, size, position, cell (Vector2, Standard Kartengrösse), gap, pageSize (Standard je Gerät), layoutOrder,
---   build = function(container: ScrollingFrame, item, index) -> Instance | { frame, destroy }?  (erzeugt EINE Zelle),
---   emptyText (Text bei leerer Liste).
--- Rückgabe: { frame, scroll, setItems = function(items, keepPage?), refresh, setPage, getPage, getPageCount, getItems }.
function Kit.pagedGrid(opts: { [string]: any }): any
	local frame: Frame = Kit.new("Frame", {
		Name = "PagedGrid",
		Size = opts.size or FULL,
		Position = opts.position,
		LayoutOrder = opts.layoutOrder or 0,
	}, opts.parent)
	local navHeight = 40
	local scroll: ScrollingFrame = Kit.new("ScrollingFrame", {
		Name = "Scroll",
		Size = UDim2.new(1, 0, 1, -navHeight - 4),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		grid = { cell = opts.cell, gap = opts.gap or Theme.spacing.s },
		pad = { l = 2, r = 8, t = 2, b = 4 },
	}, frame)
	local emptyLabel: TextLabel = Kit.new("TextLabel", {
		Name = "Empty",
		Size = UDim2.new(1, 0, 1, -navHeight),
		Text = opts.emptyText or "Nothing found.",
		TextColor3 = Theme.colors.textDim,
		TextSize = Theme.textSize.large,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	}, frame)
	local nav: Frame = Kit.new("Frame", {
		Name = "Nav",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, navHeight),
		list = { dir = "H", gap = Theme.spacing.m, ha = "Center", va = "Center" },
	}, frame)

	local items: { any } = {}
	local page = 1
	local handle: any = { frame = frame, scroll = scroll }

	local function pageSize(): number
		return opts.pageSize or (if Kit.isMobile() then Kit.Settings.pageSizeTouch else Kit.Settings.pageSizePc)
	end
	local function pageCount(): number
		return math.max(1, math.ceil(#items / pageSize()))
	end

	local pageLabel: TextLabel
	local prevButton: TextButton
	local nextButton: TextButton

	local function render()
		Kit.clear(scroll)
		local count = pageCount()
		page = math.clamp(page, 1, count)
		local size = pageSize()
		local first = (page - 1) * size + 1
		local last = math.min(#items, page * size)
		for index = first, last do
			opts.build(scroll, items[index], index)
		end
		scroll.CanvasPosition = Vector2.new(0, 0)
		emptyLabel.Visible = #items == 0
		nav.Visible = count > 1
		scroll.Size = if count > 1 then UDim2.new(1, 0, 1, -navHeight - 4) else FULL
		pageLabel.Text = `Page {page} / {count}`
		Kit.setButton(prevButton, { enabled = page > 1 })
		Kit.setButton(nextButton, { enabled = page < count })
	end

	prevButton = Kit.button({
		parent = nav,
		text = "<",
		width = 56,
		height = 36,
		layoutOrder = 1,
		onClick = function()
			page -= 1
			render()
		end,
	})
	pageLabel = Kit.new("TextLabel", {
		Name = "PageLabel",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(120, 36),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Theme.font.bold,
		TextColor3 = Theme.colors.textDim,
	}, nav)
	nextButton = Kit.button({
		parent = nav,
		text = ">",
		width = 56,
		height = 36,
		layoutOrder = 3,
		onClick = function()
			page += 1
			render()
		end,
	})

	handle.setItems = function(newItems: { any }, keepPage: boolean?)
		items = newItems
		if not keepPage then
			page = 1
		end
		render()
	end
	handle.refresh = function()
		render()
	end
	handle.setPage = function(n: number)
		page = n
		render()
	end
	handle.getPage = function(): number
		return page
	end
	handle.getPageCount = pageCount
	handle.getItems = function(): { any }
		return items
	end
	render()
	return handle
end


---------------------------------------------------------------------------
-- Roblox-Stil: Icons, runde Menü-Knöpfe, Pillen, Konfetti (UI-Stil-Runde 08.12.2026)
---------------------------------------------------------------------------

--- Icon: Bild (Asset-ID aus Config/UiIcons) oder Emoji als Text. opts: parent, name (Icon-Name) oder emoji,
--- size (Zahl oder UDim2), position, anchor, zIndex, layoutOrder, textSize. Rückgabe: ImageLabel oder TextLabel.
function Kit.icon(opts: { [string]: any }): GuiObject
	local asset: string? = nil
	local emoji: string = opts.emoji or "•"
	if opts.name then
		asset, emoji = Theme.icon(opts.name)
	end
	local size: UDim2 = if typeof(opts.size) == "UDim2"
		then opts.size
		else UDim2.fromOffset(opts.size or 32, opts.size or 32)
	if asset then
		return Kit.new("ImageLabel", {
			Name = "Icon",
			Image = asset,
			Size = size,
			Position = opts.position,
			AnchorPoint = opts.anchor,
			ZIndex = opts.zIndex or 1,
			LayoutOrder = opts.layoutOrder or 0,
			ScaleType = Enum.ScaleType.Fit,
		}, opts.parent)
	end
	return Kit.new("TextLabel", {
		Name = "Icon",
		Text = emoji,
		Size = size,
		Position = opts.position,
		AnchorPoint = opts.anchor,
		ZIndex = opts.zIndex or 1,
		LayoutOrder = opts.layoutOrder or 0,
		TextScaled = opts.textSize == nil,
		TextSize = opts.textSize or 24,
		Font = Theme.font.title,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		textStroke = false,
	}, opts.parent)
end

--- Grosser runder Menü-Knopf mit Icon und kurzer Beschriftung (HUD-Leiste links).
--- opts: parent, icon (Icon-Name/Emoji), text (kurz), color, size (Standard Theme.sizes.hudSideButton), onClick,
--- layoutOrder, position, anchor, name, zIndex, round (true: ganz rund statt abgerundetes Quadrat).
--- Rückgabe: { frame (TextButton), label, icon, setBadge = function(text?), setText = function(text) }.
function Kit.iconButton(opts: { [string]: any }): any
	local size: number = opts.size or Theme.sizes.hudSideButton
	local color: Color3 = opts.color or Theme.colors.info
	local btn: TextButton = Kit.new("TextButton", {
		Name = opts.name or "IconButton",
		Size = UDim2.fromOffset(size, size),
		Position = opts.position,
		AnchorPoint = opts.anchor,
		LayoutOrder = opts.layoutOrder or 0,
		BackgroundColor3 = color,
		BackgroundTransparency = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = opts.zIndex or 1,
		corner = if opts.round then Theme.corner.round else Theme.corner.l,
		stroke = { color = Theme.colors.outline, thickness = Theme.strokeWidth.button },
		gradient = Theme.gradients.button,
	}, opts.parent)
	local iconName: string = opts.icon or "star"
	local iconObj = Kit.icon({
		parent = btn,
		name = if string.match(iconName, "^%a+$") then iconName else nil,
		emoji = if string.match(iconName, "^%a+$") then nil else iconName,
		size = UDim2.fromScale(0.62, 0.62),
		position = UDim2.fromScale(0.5, if opts.text then 0.42 else 0.5),
		anchor = Vector2.new(0.5, 0.5),
		zIndex = (opts.zIndex or 1) + 1,
	})
	local label: TextLabel? = nil
	if opts.text then
		label = Kit.new("TextLabel", {
			Name = "Caption",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, 6),
			Size = UDim2.new(1, 14, 0, 18),
			Text = opts.text,
			TextSize = Theme.textSize.small,
			Font = Theme.font.title,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = (opts.zIndex or 1) + 2,
			textStroke = { thickness = 2 },
		}, btn)
	end
	local badge: TextLabel = Kit.new("TextLabel", {
		Name = "Badge",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 6, 0, -6),
		Size = UDim2.fromOffset(22, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Theme.colors.danger,
		BackgroundTransparency = 0,
		Text = "!",
		TextSize = Theme.textSize.small,
		Font = Theme.font.title,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		ZIndex = (opts.zIndex or 1) + 3,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = 2 },
		pad = { l = 4, r = 4 },
	}, btn)
	Kit.bounce(btn, 1.08, 0.9)
	if opts.onClick then
		local onClick = opts.onClick
		btn:SetAttribute("AutoClickSound", false)
		btn.Activated:Connect(function()
			local client = script.Parent and script.Parent.Parent
			local controllers = client and client:FindFirstChild("Controllers")
			local soundModule = controllers and controllers:FindFirstChild("SoundController")
			if soundModule ~= nil and soundModule:IsA("ModuleScript") then
				local ok, sound = pcall(require, soundModule :: ModuleScript)
				if ok and type(sound) == "table" and type(sound.click) == "function" then
					pcall(sound.click)
				end
			end
			onClick()
		end)
	end
	local handle: any = { frame = btn, label = label, icon = iconObj, badge = badge }
	handle.setBadge = function(text: string?)
		badge.Visible = text ~= nil
		if text ~= nil then
			badge.Text = text
		end
	end
	handle.setText = function(text: string)
		if label then
			label.Text = text
		end
	end
	return handle
end

--- Pille mit Icon links und grosser Zahl (HUD oben: Fossilien, Glück, Rebirths).
--- opts: parent, icon (Icon-Name/Emoji), text, color (Farbe des Icon-Kreises), width (Standard 160),
--- height (Standard Theme.sizes.hudPillHeight), onClick (ganze Pille), plus (true: grüner "+"-Knopf rechts),
--- onPlus, layoutOrder, position, anchor, name, textColor.
--- Rückgabe: { frame, label, setText = function(text), setColor = function(Color3), plus }.
function Kit.statPill(opts: { [string]: any }): any
	local height: number = opts.height or Theme.sizes.hudPillHeight
	local color: Color3 = opts.color or Theme.colors.currency
	local frame: TextButton = Kit.new("TextButton", {
		Name = opts.name or "StatPill",
		Size = UDim2.fromOffset(opts.width or 160, height),
		Position = opts.position,
		AnchorPoint = opts.anchor,
		LayoutOrder = opts.layoutOrder or 0,
		BackgroundColor3 = Theme.colors.panelDark,
		BackgroundTransparency = 0.1,
		Text = "",
		AutoButtonColor = false,
		Active = opts.onClick ~= nil,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = Theme.strokeWidth.button },
		pad = { l = height + 4, r = if opts.plus then height + 2 else 14 },
	}, opts.parent)
	local circle: Frame = Kit.new("Frame", {
		Name = "IconCircle",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, -height - 8, 0.5, 0),
		Size = UDim2.fromOffset(height + 4, height + 4),
		BackgroundColor3 = color,
		BackgroundTransparency = 0,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = Theme.strokeWidth.button },
		gradient = Theme.gradients.button,
		ZIndex = 2,
	}, frame)
	Kit.icon({
		parent = circle,
		name = if opts.icon and string.match(opts.icon, "^%a+$") then opts.icon else nil,
		emoji = if opts.icon and not string.match(opts.icon, "^%a+$") then opts.icon else nil,
		size = UDim2.fromScale(0.7, 0.7),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		zIndex = 3,
	})
	local label: TextLabel = Kit.new("TextLabel", {
		Name = "Value",
		Size = UDim2.fromScale(1, 1),
		Text = opts.text or "",
		TextXAlignment = Enum.TextXAlignment.Center,
		TextScaled = false,
		TextSize = math.floor(height * 0.55),
		Font = Theme.font.title,
		TextColor3 = opts.textColor or Theme.colors.text,
		ZIndex = 2,
		textStroke = { thickness = 2 },
	}, frame)
	local plus: TextButton? = nil
	if opts.plus then
		plus = Kit.new("TextButton", {
			Name = "Plus",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, height - 2, 0.5, 0),
			Size = UDim2.fromOffset(height - 6, height - 6),
			BackgroundColor3 = Theme.colors.success,
			BackgroundTransparency = 0,
			Text = "+",
			TextSize = math.floor(height * 0.7),
			Font = Theme.font.title,
			AutoButtonColor = false,
			ZIndex = 3,
			corner = Theme.corner.round,
			stroke = { color = Theme.colors.outline, thickness = 2 },
			gradient = Theme.gradients.button,
			textStroke = { color = Theme.colors.outline },
		}, frame)
		Kit.bounce(plus :: TextButton, 1.12, 0.88)
		if opts.onPlus then
			(plus :: TextButton).Activated:Connect(opts.onPlus)
		end
	end
	if opts.onClick then
		Kit.bounce(frame, 1.04, 0.95)
		frame.Activated:Connect(opts.onClick)
	end
	local handle: any = { frame = frame, label = label, plus = plus, circle = circle }
	handle.setText = function(text: string)
		label.Text = text
	end
	handle.setColor = function(c: Color3)
		circle.BackgroundColor3 = c
	end
	handle.setTextColor = function(c: Color3)
		label.TextColor3 = c
	end
	handle.setIcon = function(icon: string)
		local old = circle:FindFirstChild("Icon")
		if old then
			old:Destroy()
		end
		Kit.icon({
			parent = circle,
			name = if string.match(icon, "^%a+$") then icon else nil,
			emoji = if string.match(icon, "^%a+$") then nil else icon,
			size = UDim2.fromScale(0.7, 0.7),
			position = UDim2.fromScale(0.5, 0.5),
			anchor = Vector2.new(0.5, 0.5),
			zIndex = 3,
		})
	end
	return handle
end

--- Pulsieren (z. B. "abholbar"): federt alle `period` Sekunden kurz auf `amount`. Rückgabe: Funktion zum Beenden.
function Kit.pulse(guiObject: GuiObject, amount: number?, period: number?): () -> ()
	local running = true
	local scale = motionScale(guiObject)
	local up = amount or 1.1
	local every = period or 1.1
	task.spawn(function()
		while running and guiObject.Parent do
			if math.abs(scale.Scale - 1) < 0.02 and isShown(guiObject) then
				TweenService:Create(scale, TweenInfo.new(every * 0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, 0, true), {
					Scale = up,
				}):Play()
			end
			task.wait(every)
		end
	end)
	return function()
		running = false
	end
end

--- Höhe der Roblox-Leiste oben (virtuelle px des Menüs). Für ScreenGuis mit IgnoreGuiInset = true.
--- STUDIO-TEST: GuiService.TopbarInset (neue Leiste, 58) bzw. GetGuiInset (alte, 36).
function Kit.topInset(): number
	local ok, inset = pcall(function()
		return (GuiService :: any).TopbarInset
	end)
	if ok and typeof(inset) == "Rect" and inset.Max.Y > 0 then
		return inset.Max.Y / currentScale
	end
	local topLeft = GuiService:GetGuiInset()
	return topLeft.Y / currentScale
end

local CONFETTI_COLORS = {
	Color3.fromRGB(255, 80, 80),
	Color3.fromRGB(255, 200, 40),
	Color3.fromRGB(80, 220, 100),
	Color3.fromRGB(60, 170, 255),
	Color3.fromRGB(190, 110, 255),
	Color3.fromRGB(255, 120, 210),
}

--- Konfetti und Funkeln (seltene Züge, Rebirth, Belohnungen). opts: parent (Standard: Meldungs-Ebene über allem),
--- count (Standard Kit.Settings.confettiCount), colors ({Color3}), seconds, stars (Anzahl Funkel-Sterne, Standard 10),
--- origin (Vector2 in Anteilen, Standard oben verteilt). Löscht sich selbst.
--- STUDIO-TEST: Leistung auf schwachen Handys (60 Frames + 10 Sterne als Tweens).
function Kit.confetti(opts: { [string]: any }?)
	local o: { [string]: any } = opts or {}
	local parent: Instance = o.parent or Kit.getLayer("toasts")
	local count: number = o.count or Kit.Settings.confettiCount
	local colors: { Color3 } = o.colors or CONFETTI_COLORS
	local seconds: number = o.seconds or Kit.Settings.confettiSeconds
	local holder: Frame = Kit.new("Frame", {
		Name = "Confetti",
		Size = FULL,
		ZIndex = 50,
		ClipsDescendants = true,
	}, parent)
	local rng = Random.new()
	for i = 1, count do
		local startX = if o.origin then o.origin.X + rng:NextNumber(-0.08, 0.08) else rng:NextNumber(0, 1)
		local startY = if o.origin then o.origin.Y else rng:NextNumber(-0.15, -0.02)
		local piece: Frame = Kit.new("Frame", {
			Name = "Piece",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(startX, startY),
			Size = UDim2.fromOffset(rng:NextInteger(7, 11), rng:NextInteger(12, 18)),
			BackgroundColor3 = colors[(i % #colors) + 1],
			BackgroundTransparency = 0,
			Rotation = rng:NextNumber(0, 360),
			ZIndex = 51,
			corner = 2,
		}, holder)
		local fall = seconds * rng:NextNumber(0.7, 1.1)
		local endX = startX + rng:NextNumber(-0.18, 0.18)
		TweenService:Create(piece, TweenInfo.new(fall, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromScale(endX, 1.1),
			Rotation = piece.Rotation + rng:NextNumber(-540, 540),
		}):Play()
	end
	local stars: number = o.stars or 10
	for _ = 1, stars do
		local star: TextLabel = Kit.new("TextLabel", {
			Name = "Sparkle",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(rng:NextNumber(0.2, 0.8), rng:NextNumber(0.2, 0.7)),
			Size = UDim2.fromOffset(40, 40),
			Text = "✦",
			TextSize = rng:NextInteger(22, 40),
			Font = Theme.font.title,
			TextColor3 = Color3.fromRGB(255, 250, 210),
			TextTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 52,
			textStroke = false,
		}, holder)
		local delayTime = rng:NextNumber(0, seconds * 0.6)
		task.delay(delayTime, function()
			if star.Parent == nil then
				return
			end
			local tween = TweenService:Create(star, TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, 0, true), {
				TextTransparency = 0,
				Rotation = 45,
			})
			tween:Play()
		end)
	end
	task.delay(seconds * 1.2 + 0.2, function()
		holder:Destroy()
	end)
end

return Kit
