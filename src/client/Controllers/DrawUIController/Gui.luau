--!strict
--[[
	DrawUIController/Gui.luau – private UI-Helfer der Zieh-UI (Agent 25).

	Baut die Elemente der Zieh-UI. Nur Instanzen erzeugen, keine Spiel-Logik.
	UI-Stil-Runde 08.12.2026 (Roblox-Stil wie UI/Kit): Gui.button hat runde Ecken, dicken dunklen Rand
	(Settings.colors.outline, 3), Verlauf, FredokaOne-Schrift mit dunklem Rand und federt (Kit.bounce).
	Gui.stroke / Gui.gradient / Gui.corner auf einem Gui.button ändern dessen eigenen Rand/Verlauf/Ecken
	(kein zweites UIStroke/UIGradient/UICorner). Neu: Gui.outline (Text-Rand), Gui.Kit / Gui.Theme (gemeinsame
	Bausteine, Gui.Kit kann nil sein, wenn UI/Kit nicht lädt).
]]

local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)

local Gui = {}

local C = Settings.colors

-- Gemeinsame Bausteine (src/client/UI). Kit verzögerungsfrei, aber geschützt laden: fehlt es, bleibt die
-- Zieh-UI mit den eigenen Helfern lauffähig.
local function loadUiModule(name: string): any
	local controllers = script.Parent and script.Parent.Parent
	local client = controllers and controllers.Parent
	local uiFolder = client and client:FindFirstChild("UI")
	local module = uiFolder and uiFolder:FindFirstChild(name)
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module :: ModuleScript)
	if ok and type(result) == "table" then
		return result
	end
	warn(`[DrawUI] UI/{name} nicht geladen: {tostring(result)}`)
	return nil
end

--- UI/Kit (Kit.shine, Kit.confetti, Kit.bounce, Kit.popIn ...) oder nil.
Gui.Kit = loadUiModule("Kit") :: any
--- UI/Theme (Theme.rarityColor, Theme.emoji ...) oder nil.
Gui.Theme = loadUiModule("Theme") :: any

--- Seltenheits-Farbe über Theme (Config.Rarities); Ersatz, falls Theme fehlt.
function Gui.rarityColor(rarity: string?, fallback: Color3?): Color3
	local theme = Gui.Theme
	if theme and type(theme.rarityColor) == "function" and rarity ~= nil then
		local ok, color = pcall(theme.rarityColor, rarity)
		if ok and typeof(color) == "Color3" then
			return color
		end
	end
	return fallback or C.muted
end

--- Emoji eines Icon-Namens aus Config/UiIcons (über Theme), sonst `fallback`.
function Gui.emoji(name: string, fallback: string?): string
	local theme = Gui.Theme
	if theme and type(theme.emoji) == "function" then
		local ok, emoji = pcall(theme.emoji, name)
		if ok and type(emoji) == "string" and emoji ~= "" then
			return emoji
		end
	end
	return fallback or ""
end

--- Helligkeit 0..1 (für die Wahl "heller Text bekommt dunklen Rand").
local function luminance(color: Color3): number
	return 0.299 * color.R + 0.587 * color.G + 0.114 * color.B
end
Gui.luminance = luminance

--- Erzeugt eine Instanz mit Eigenschaften. props.Parent wird zuletzt gesetzt.
function Gui.new(className: string, props: { [string]: any }?, children: { Instance }?): any
	local inst: any = Instance.new(className)
	local parent: Instance? = nil
	if props then
		for key, value in props do
			if key == "Parent" then
				parent = value
			else
				inst[key] = value
			end
		end
	end
	if children then
		for _, child in children do
			child.Parent = inst
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

--- Runde Ecken. Hat das Objekt schon ein UICorner (z. B. ein Gui.button), wird dieses geändert.
function Gui.corner(parent: Instance, radius: number?): UICorner
	local existing = parent:FindFirstChildOfClass("UICorner")
	if existing then
		existing.CornerRadius = UDim.new(0, radius or 10)
		return existing
	end
	return Gui.new("UICorner", { CornerRadius = UDim.new(0, radius or 10), Parent = parent })
end

--- Runde Ecken als Anteil (1 = Kreis).
function Gui.round(parent: Instance): UICorner
	local existing = parent:FindFirstChildOfClass("UICorner")
	if existing then
		existing.CornerRadius = UDim.new(1, 0)
		return existing
	end
	return Gui.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = parent })
end

--- Rahmen (UIStroke Border). Hat das Objekt schon einen Rahmen (z. B. ein Gui.button), wird dieser geändert
--- und zurückgegeben (Roblox zeigt nur einen Rahmen pro Objekt).
function Gui.stroke(parent: Instance, color: Color3?, thickness: number?, transparency: number?): UIStroke
	for _, child in parent:GetChildren() do
		if child:IsA("UIStroke") and child.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
			child.Color = color or C.stroke
			child.Thickness = thickness or 2
			child.Transparency = transparency or 0
			return child
		end
	end
	return Gui.new("UIStroke", {
		Color = color or C.stroke,
		Thickness = thickness or 2,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
		Parent = parent,
	})
end

--- Dunkler Text-Rand (UIStroke "Contextual", Name "TextOutline"); vorhandener wird geändert.
--- thickness Standard 2, color Standard Settings.colors.outline.
function Gui.outline(textObject: Instance, thickness: number?, color: Color3?, transparency: number?): UIStroke
	local existing = textObject:FindFirstChild("TextOutline")
	if existing and existing:IsA("UIStroke") then
		existing.Thickness = thickness or 2
		existing.Color = color or C.outline
		existing.Transparency = transparency or 0
		return existing
	end
	return Gui.new("UIStroke", {
		Name = "TextOutline",
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		LineJoinMode = Enum.LineJoinMode.Round,
		Thickness = thickness or 2,
		Color = color or C.outline,
		Transparency = transparency or 0,
		Parent = textObject,
	})
end

function Gui.padding(parent: Instance, px: number, py: number?): UIPadding
	local y = py or px
	return Gui.new("UIPadding", {
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
		PaddingTop = UDim.new(0, y),
		PaddingBottom = UDim.new(0, y),
		Parent = parent,
	})
end

function Gui.list(parent: Instance, direction: Enum.FillDirection?, gap: number?, hAlign: Enum.HorizontalAlignment?, vAlign: Enum.VerticalAlignment?): UIListLayout
	return Gui.new("UIListLayout", {
		FillDirection = direction or Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap or 6),
		HorizontalAlignment = hAlign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = vAlign or Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = parent,
	})
end

function Gui.gradient(parent: Instance, color: ColorSequence?, rotation: number?, transparency: NumberSequence?): UIGradient
	-- Ein Gui.button hat schon einen Verlauf: diesen ändern statt einen zweiten anzuhängen.
	local existing = parent:FindFirstChild("ButtonGradient")
	if existing and existing:IsA("UIGradient") then
		existing.Color = color or ColorSequence.new(Color3.new(1, 1, 1))
		existing.Rotation = rotation or 0
		existing.Transparency = transparency or NumberSequence.new(0)
		return existing
	end
	return Gui.new("UIGradient", {
		Color = color or ColorSequence.new(Color3.new(1, 1, 1)),
		Rotation = rotation or 0,
		Transparency = transparency or NumberSequence.new(0),
		Parent = parent,
	})
end

function Gui.textSize(parent: Instance, maxSize: number, minSize: number?): UITextSizeConstraint
	return Gui.new("UITextSizeConstraint", {
		MaxTextSize = maxSize,
		MinTextSize = minSize or 8,
		Parent = parent,
	})
end

--- Text-Label. props überschreiben die Standards.
function Gui.label(props: { [string]: any }): TextLabel
	local base: { [string]: any } = {
		BackgroundTransparency = 1,
		Font = Settings.font,
		TextColor3 = C.text,
		TextScaled = false,
		TextSize = 18,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		Text = "",
		BorderSizePixel = 0,
	}
	for key, value in props do
		base[key] = value
	end
	return Gui.new("TextLabel", base)
end

--- Verlauf der Knöpfe (oben volle Farbe, unten dunkler; wie Theme.gradients.button).
local function buttonGradient(): ColorSequence
	local theme = Gui.Theme
	if theme and type(theme.gradients) == "table" and typeof(theme.gradients.button) == "ColorSequence" then
		return theme.gradients.button
	end
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(240, 240, 240)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 190, 190)),
	})
end
Gui.buttonGradient = buttonGradient

--- Knopf im Roblox-Stil (wie Kit.button): runde Ecken, dicker dunkler Rand "ButtonStroke" (3), Verlauf
--- "ButtonGradient", weisse FredokaOne-Schrift mit dunklem Rand, federt beim Hover/Drücken.
--- onClick wird über Activated aufgerufen (Maus, Touch, Controller). props überschreiben die Standards.
function Gui.button(props: { [string]: any }, onClick: (() -> ())?): TextButton
	local base: { [string]: any } = {
		BackgroundColor3 = C.button,
		TextColor3 = C.text,
		Font = Settings.fontTitle,
		TextSize = 20,
		TextWrapped = true,
		AutoButtonColor = true,
		BorderSizePixel = 0,
		Selectable = true,
		Text = "",
	}
	for key, value in props do
		base[key] = value
	end
	-- Heller Text bekommt einen dunklen Rand (TextStroke, weil der Knopf schon einen Rahmen-UIStroke hat)
	if props.TextStrokeTransparency == nil then
		local textColor: Color3 = base.TextColor3
		base.TextStrokeColor3 = props.TextStrokeColor3 or C.outline
		base.TextStrokeTransparency = if luminance(textColor) > 0.55 then 0.05 else 1
	end
	local button: TextButton = Gui.new("TextButton", base)
	Gui.new("UICorner", { CornerRadius = UDim.new(0, Settings.corner.m), Parent = button })
	Gui.new("UIStroke", {
		Name = "ButtonStroke",
		Color = C.outline,
		Thickness = Settings.strokeWidth.button,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
		Parent = button,
	})
	Gui.new("UIGradient", { Name = "ButtonGradient", Color = buttonGradient(), Rotation = 90, Parent = button })
	local kit = Gui.Kit
	local bounced = false
	if kit and type(kit.bounce) == "function" then
		bounced = pcall(kit.bounce, button)
	end
	if not bounced then
		local scale: UIScale = Gui.new("UIScale", { Name = "PressScale", Parent = button })
		button.MouseButton1Down:Connect(function()
			TweenService:Create(scale, TweenInfo.new(0.06), { Scale = 0.93 }):Play()
		end)
		local function release()
			TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
		button.MouseButton1Up:Connect(release)
		button.MouseLeave:Connect(release)
	end
	if onClick then
		button.Activated:Connect(function()
			onClick()
		end)
	end
	return button
end

function Gui.tween(inst: Instance, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
	local tween = TweenService:Create(
		inst,
		TweenInfo.new(math.max(seconds, 0), style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out),
		props
	)
	tween:Play()
	return tween
end

--- Regenbogen-Farbverlauf (für Secret, Rainbow).
function Gui.rainbowSequence(offset: number?): ColorSequence
	local o = offset or 0
	local keys = {}
	for i = 0, 6 do
		local t = i / 6
		table.insert(keys, ColorSequenceKeypoint.new(t, Color3.fromHSV((t + o) % 1, 0.85, 1)))
	end
	return ColorSequence.new(keys)
end

--- Farbe heller (amount 0..1 Richtung Weiss).
function Gui.lighten(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

function Gui.darken(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

--- Sekunden als Text: 0.8 -> "0,8 s", 75 -> "1:15".
function Gui.formatSeconds(seconds: number): string
	local s = math.max(seconds, 0)
	if s < 10 then
		return (string.gsub(string.format("%.1f s", s), "%.", ","))
	end
	local total = math.floor(s + 0.5)
	local minutes = total // 60
	local rest = total % 60
	if minutes >= 60 then
		return string.format("%d:%02d:%02d", minutes // 60, minutes % 60, rest)
	end
	return string.format("%d:%02d", minutes, rest)
end

local soundFolder: Folder? = nil

--- Spielt einen Sound aus Settings.sounds (leer = stumm). Nur lokal.
function Gui.playSound(key: string, volume: number?, pitch: number?)
	local id = (Settings.sounds :: any)[key]
	if type(id) ~= "string" or id == "" then
		return
	end
	if soundFolder == nil or soundFolder.Parent == nil then
		soundFolder = Gui.new("Folder", { Name = "DrawUISounds", Parent = SoundService })
	end
	local sound: Sound = Gui.new("Sound", {
		SoundId = id,
		Volume = (volume or 1) * Settings.soundVolume,
		PlaybackSpeed = pitch or 1,
		Parent = soundFolder,
	})
	sound.Ended:Connect(function()
		sound:Destroy()
	end)
	sound:Play()
	task.delay(15, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

--- Kleine Aufräumhilfe: sammelt Verbindungen, Instanzen, Tweens und Funktionen.
export type Maid = {
	give: (self: Maid, item: any) -> any,
	clean: (self: Maid) -> (),
}

local MaidClass = {}
MaidClass.__index = MaidClass

function Gui.maid(): Maid
	return setmetatable({ _items = {} }, MaidClass) :: any
end

function MaidClass.give(self: any, item: any): any
	table.insert(self._items, item)
	return item
end

function MaidClass.clean(self: any)
	local items = self._items
	self._items = {}
	for index = #items, 1, -1 do
		local item = items[index]
		local kind = typeof(item)
		if kind == "RBXScriptConnection" then
			item:Disconnect()
		elseif kind == "Instance" then
			if item:IsA("Tween") then
				item:Cancel()
			end
			item:Destroy()
		elseif kind == "function" then
			local ok, err = pcall(item)
			if not ok then
				warn(`[DrawUI] Aufräumen: {err}`)
			end
		elseif kind == "thread" then
			pcall(task.cancel, item)
		end
	end
end

--- Einfaches Signal (Callbacks).
export type Signal = {
	Connect: (self: Signal, fn: (...any) -> ()) -> { Disconnect: (any) -> () },
	Fire: (self: Signal, ...any) -> (),
}

function Gui.signal(): Signal
	local handlers: { [number]: (...any) -> () } = {}
	local nextId = 0
	local signal = {}
	function signal.Connect(_self: any, fn: (...any) -> ())
		nextId += 1
		local id = nextId
		handlers[id] = fn
		return {
			Disconnect = function()
				handlers[id] = nil
			end,
		}
	end
	function signal.Fire(_self: any, ...: any)
		for _, fn in handlers do
			task.spawn(fn, ...)
		end
	end
	return signal :: any
end

return Gui
