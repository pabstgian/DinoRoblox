--!strict
--[[
	UIStyle/Kit/Base.luau – Grundlagen des Baukastens: Instanzen bauen, ScreenGuis pro DisplayOrder-Band,
	Geräte-Skalierung, Text mit Kontur, Sound-Hooks. Wird von Kit/init.luau zusammengeführt; direkt nur von den
	anderen Kit-Modulen benutzt.

	Alle Masse sind virtuelle Pixel (Theme.computeScale). Ein ScreenGui pro Band (Base.screen) mit einem
	Root-Frame, der den UIScale trägt.
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local DeviceMode = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("DeviceMode") :: ModuleScript)

local Theme = require(script.Parent.Parent.Theme)

local Base = {}
Base.Theme = Theme

---------------------------------------------------------------------------
-- Einstellungen (leicht änderbar)
---------------------------------------------------------------------------
Base.Settings = {
	--- 3D-Dino-Bilder in Karten (false = nur Emoji-Platzhalter, schneller auf sehr schwachen Handys)
	use3D = true,
	--- Vorlagen-Modelle je Dino im Speicher (danach wird das älteste verworfen)
	templateCache = 48,
	--- neue 3D-Bilder pro Frame (PC / Handy) und Zeitbudget pro Frame
	buildsPerFramePc = 3,
	buildsPerFrameTouch = 1,
	buildBudgetSeconds = 0.006,
	--- Dauer-Effekte (Aura, Funken, Strahlen, Regenbogen) an/aus
	effects = true,
	--- Noppen-Ersatz aus Frames, wenn Theme.studs.image leer ist
	studsFallback = true,
	--- höchstens so viele sichtbare Karten mit Dauer-Effekt gleichzeitig (Leistung)
	maxAnimatedCards = 40,
}

---------------------------------------------------------------------------
-- Gerät und Skalierung
---------------------------------------------------------------------------

--- Input affordances such as the joystick's safe area always use real hardware.
function Base.isTouch(): boolean
	if not UserInputService.TouchEnabled then
		return false
	end
	-- Studio: Im Geräte-Simulator hängt immer eine Tastatur dran, trotzdem soll es aussehen wie auf dem echten Handy
	return not UserInputService.KeyboardEnabled or game:GetService("RunService"):IsStudio()
end

function Base.isMobile(): boolean
	return DeviceMode.isPhone()
end

type Screen = { gui: ScreenGui, root: Frame, scale: UIScale }

local screens: { [string]: Screen } = {}
local currentScale = 1
local menuScale = 1
local viewport = Vector2.new(1280, 720)
local viewportListeners: { (Vector2) -> () } = {}

local function applyScale(screen: Screen)
	local size = screen.gui.AbsoluteSize
	if size.X < 1 or size.Y < 1 then
		return
	end
	local base = Theme.computeScale(size, Base.isMobile())
	-- Den Platz für Menüs mit festen Bedienelementen beim Vergrössern erhalten.
	local limit = math.max(base, math.min(size.X / 660, size.Y / 360))
	local s = math.min(base * menuScale, limit)
	screen.scale.Scale = s
	screen.root.Size = UDim2.fromScale(1 / s, 1 / s)
	local changed = math.abs(s - currentScale) > 1e-4 or (size / s - viewport).Magnitude > 0.5
	currentScale = s
	viewport = size / s
	if changed then
		for _, fn in viewportListeners do
			task.spawn(fn, viewport)
		end
	end
end

--- ScreenGui eines Bandes (Theme.displayOrder: "hud", "menus", "dialogs" ...). Wird beim ersten Aufruf
--- angelegt. Rückgabe: Root-Frame (virtuelle Pixel, mit UIScale).
function Base.screen(band: string): Frame
	local existing = screens[band]
	if existing and existing.gui.Parent then
		return existing.root
	end
	local order = (Theme.displayOrder :: any)[band]
	assert(type(order) == "number", `[UIStyle] unbekanntes DisplayOrder-Band "{band}"`)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "UIStyle_" .. band
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = order
	-- IgnoreGuiInset bleibt false: die Roblox-Leiste oben wird nie überdeckt (Abdunkeln ragt per Offset darüber).
	gui.IgnoreGuiInset = false
	gui.Parent = playerGui

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Name = "DeviceScale"
	scale.Parent = root

	local screen: Screen = { gui = gui, root = root, scale = scale }
	screens[band] = screen
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		applyScale(screen)
	end)
	applyScale(screen)
	return root
end

function Base.setMenuScale(value: number)
	menuScale = math.clamp(value, 0.8, 1.3)
	for _, screen in screens do
		if screen.gui.Parent then
			applyScale(screen)
		end
	end
end

DeviceMode.onChanged(function()
	Base.setMenuScale(menuScale)
end)

--- Aktueller UIScale-Faktor.
function Base.getScale(): number
	return currentScale
end

--- Virtuelle Bildschirmgrösse (nach UIScale).
function Base.getViewport(): Vector2
	return viewport
end

--- true auf knappem Platz (Handy quer).
function Base.isCompact(): boolean
	return Theme.isCompact(viewport)
end

--- Meldet sich bei Grössenänderung an. Rückgabe: Abmelden.
function Base.onViewport(fn: (Vector2) -> ()): () -> ()
	table.insert(viewportListeners, fn)
	return function()
		local i = table.find(viewportListeners, fn)
		if i then
			table.remove(viewportListeners, i)
		end
	end
end

---------------------------------------------------------------------------
-- Instanzen
---------------------------------------------------------------------------

local SPECIAL: { [string]: boolean } = {
	corner = true,
	stroke = true,
	gradient = true,
	pad = true,
	list = true,
	grid = true,
	textStroke = true,
	scale = true,
}

local ALIGN_H: { [string]: Enum.HorizontalAlignment } = {
	Left = Enum.HorizontalAlignment.Left,
	Center = Enum.HorizontalAlignment.Center,
	Right = Enum.HorizontalAlignment.Right,
}
local ALIGN_V: { [string]: Enum.VerticalAlignment } = {
	Top = Enum.VerticalAlignment.Top,
	Center = Enum.VerticalAlignment.Center,
	Bottom = Enum.VerticalAlignment.Bottom,
}

--- UICorner (Radius in virtuellen Pixeln, 999 = rund).
function Base.corner(inst: Instance, radius: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = if radius >= 999 then UDim.new(0.5, 0) else UDim.new(0, radius)
	c.Parent = inst
	return c
end

--- UIStroke als Rand. spec: Color3 | { color, thickness, transparency }.
function Base.stroke(inst: Instance, spec: any): UIStroke
	local s = Instance.new("UIStroke")
	s.Name = "Outline"
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.LineJoinMode = Enum.LineJoinMode.Round
	if typeof(spec) == "Color3" then
		s.Color = spec
		s.Thickness = Theme.stroke.button
	else
		s.Color = spec.color or Theme.colors.outline
		s.Thickness = spec.thickness or Theme.stroke.button
		s.Transparency = spec.transparency or 0
	end
	s.Parent = inst
	return s
end

--- UIGradient. spec: Theme-Paar {top, bottom} (senkrecht) | ColorSequence | { color, rotation, transparency }.
function Base.gradient(inst: Instance, spec: any): UIGradient
	local g = Instance.new("UIGradient")
	if typeof(spec) == "ColorSequence" then
		g.Color = spec
		g.Rotation = 90
	elseif type(spec) == "table" and spec.top ~= nil then
		g.Color = ColorSequence.new(spec.top, spec.bottom)
		g.Rotation = 90
	elseif type(spec) == "table" then
		if spec.color then
			g.Color = spec.color
		end
		if spec.transparency then
			g.Transparency = spec.transparency
		end
		g.Rotation = spec.rotation or 90
	end
	g.Parent = inst
	return g
end

--- Text-Kontur (UIStroke "Contextual", immer #14141F). thickness = nil -> nach Schriftgrösse.
function Base.textOutline(inst: Instance, thickness: number?, color: Color3?): UIStroke
	local label: any = inst
	local s = Instance.new("UIStroke")
	s.Name = "TextOutline"
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Color = color or Theme.colors.outline
	s.Thickness = thickness or Theme.textStrokeFor(label.TextSize)
	s.Parent = inst
	return s
end

--- Baut eine Instanz. Zusatz-Schlüssel: corner, stroke, gradient, pad (Zahl | {l,r,t,b}),
--- list = { dir = "V"|"H", gap, ha, va }, grid = { cell = Vector2, gap }, textStroke = false | Zahl,
--- scale = Name eines UIScale (z. B. "Motion").
function Base.new(className: string, props: { [string]: any }?, parent: Instance?): any
	local inst: any = Instance.new(className)
	local p = props or {}
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
		if p.BackgroundColor3 == nil and p.BackgroundTransparency == nil then
			inst.BackgroundTransparency = 1
		end
	end
	local isText = className == "TextLabel" or className == "TextButton" or className == "TextBox"
	if isText then
		inst.Font = Theme.fonts.text
		inst.TextColor3 = Theme.colors.text
		inst.TextSize = Theme.textSize.body
		inst.Text = ""
		if className == "TextButton" then
			inst.AutoButtonColor = false
		end
		if className == "TextBox" then
			inst.ClearTextOnFocus = false
			inst.TextXAlignment = Enum.TextXAlignment.Left
		end
	elseif className == "ImageButton" then
		inst.AutoButtonColor = false
	elseif className == "ScrollingFrame" then
		inst.ScrollBarThickness = 8
		inst.ScrollBarImageColor3 = Theme.colors.fieldStroke
		inst.CanvasSize = UDim2.new()
		inst.ScrollingDirection = Enum.ScrollingDirection.Y
	end
	for key, value in p do
		if not SPECIAL[key] then
			inst[key] = value
		end
	end
	if p.corner then
		Base.corner(inst, p.corner)
	end
	if p.stroke then
		Base.stroke(inst, p.stroke)
	end
	if p.gradient then
		Base.gradient(inst, p.gradient)
	end
	if isText and className ~= "TextBox" and p.textStroke ~= false then
		Base.textOutline(inst, if type(p.textStroke) == "number" then p.textStroke else nil)
	end
	if p.pad then
		local pad = Instance.new("UIPadding")
		local v = p.pad
		if type(v) == "number" then
			v = { l = v, r = v, t = v, b = v }
		end
		pad.PaddingLeft = UDim.new(0, v.l or 0)
		pad.PaddingRight = UDim.new(0, v.r or 0)
		pad.PaddingTop = UDim.new(0, v.t or 0)
		pad.PaddingBottom = UDim.new(0, v.b or 0)
		pad.Parent = inst
	end
	if p.list then
		local l = Instance.new("UIListLayout")
		local spec = p.list
		l.FillDirection = if spec.dir == "H" then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
		l.Padding = UDim.new(0, spec.gap or 0)
		l.HorizontalAlignment = ALIGN_H[spec.ha or "Left"]
		l.VerticalAlignment = ALIGN_V[spec.va or "Top"]
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Parent = inst
	end
	if p.grid then
		local g = Instance.new("UIGridLayout")
		local spec = p.grid
		g.CellSize = UDim2.fromOffset(spec.cell.X, spec.cell.Y)
		g.CellPadding = UDim2.fromOffset(spec.gap or 0, spec.gap or 0)
		g.SortOrder = Enum.SortOrder.LayoutOrder
		g.HorizontalAlignment = ALIGN_H[spec.ha or "Left"]
		g.Parent = inst
	end
	if p.scale then
		local s = Instance.new("UIScale")
		s.Name = p.scale
		s.Parent = inst
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

--- Text mit Kontur. opts: text, size, font ("title" | "text" | "number"), color, align ("Left"|"Center"|"Right"),
--- plus beliebige Eigenschaften (Size, Position, AnchorPoint, ...).
function Base.text(opts: { [string]: any }, parent: Instance?): TextLabel
	local props: { [string]: any } = {}
	for k, v in opts do
		if k ~= "text" and k ~= "size" and k ~= "font" and k ~= "color" and k ~= "align" then
			props[k] = v
		end
	end
	props.Text = opts.text or ""
	props.TextSize = opts.size or Theme.textSize.body
	props.Font = (Theme.fonts :: any)[opts.font or "text"] or Theme.fonts.text
	props.TextColor3 = opts.color or props.TextColor3 or Theme.colors.text
	props.TextXAlignment = (Enum.TextXAlignment :: any)[opts.align or "Center"]
	return Base.new("TextLabel", props, parent)
end

--- Entfernt alle Kinder ausser Layout-Hilfen (UIListLayout, UIPadding ...).
function Base.clear(container: Instance)
	for _, child in container:GetChildren() do
		if not child:IsA("UIBase") then
			child:Destroy()
		end
	end
end

--- UIScale mit Namen (z. B. "Motion" für Hover/Druck, "Open" für Öffnen) holen oder anlegen.
function Base.uiScale(inst: Instance, name: string): UIScale
	local existing = inst:FindFirstChild(name)
	if existing and existing:IsA("UIScale") then
		return existing
	end
	local s = Instance.new("UIScale")
	s.Name = name
	s.Parent = inst
	return s
end

---------------------------------------------------------------------------
-- Sound-Hooks (SoundController wie heute: verzögert, pcall, leerer Platz = still)
---------------------------------------------------------------------------
local soundController: any = nil
local soundLookedUp = false

local function getSound(): any
	if soundController ~= nil or soundLookedUp then
		return soundController
	end
	-- UIStyle liegt neben Controllers (StarterPlayerScripts.Client)
	local uiStyle = script.Parent.Parent
	local client = uiStyle.Parent
	local controllers = client and client:FindFirstChild("Controllers")
	local module = controllers and controllers:FindFirstChild("SoundController")
	if module == nil then
		return nil -- noch nicht geladen: später nochmals versuchen
	end
	soundLookedUp = true
	if module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			soundController = result
		end
	end
	return soundController
end

--- Spielt eine Sound-Rolle aus Theme.sounds ("click", "open", "close", "claim", "buy", "sell", "error").
function Base.sound(role: string)
	local key = (Theme.sounds :: any)[role]
	if type(key) ~= "string" or key == "" then
		return
	end
	local sc = getSound()
	if sc and type(sc.play) == "function" then
		pcall(sc.play, key)
	end
end

---------------------------------------------------------------------------
-- Zahlen
---------------------------------------------------------------------------
Base.abbreviate = Theme.abbreviate
Base.integer = Theme.integer

return Base
