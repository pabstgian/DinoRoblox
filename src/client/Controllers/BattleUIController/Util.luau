--!strict
--[[
	BattleUIController/Util.luau – kleine, private UI-Helfer der Kampf-UI (Agent 26).

	Solange UI/Kit.luau (Agent 28) fehlt, baut die Kampf-UI ihre Fenster, Knöpfe und Balken hiermit.
	Ausserdem: Namen und Farben aus Shared.Config (Dino, Hybrid, Boss, Seltenheit, Variante, Modus),
	Zahl- und Zeitformat, ein einfacher Aufräum-Behälter (Bin).
]]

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

local C = Settings.colors
local T = Settings.texts

local Util = {}

Util.Config = Config
Util.GameData = GameData
Util.loadShared = loadShared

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
		Parent = parent,
	})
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

--- Textfeld (TextScaled, mit Höchstgrösse). Zusätzliche Eigenschaften überschreiben die Standards.
function Util.label(text: string, props: { [string]: any }?, maxText: number?): TextLabel
	local label: TextLabel = Util.create("TextLabel", {
		BackgroundTransparency = 1,
		Font = Settings.fonts.body,
		TextColor3 = C.text,
		TextScaled = true,
		TextWrapped = true,
		Text = text,
		Size = UDim2.fromScale(1, 1),
	})
	if props ~= nil then
		local parent = props.Parent
		for key, value in props do
			if key ~= "Parent" then
				(label :: any)[key] = value
			end
		end
		Util.create("UITextSizeConstraint", { MaxTextSize = maxText or Settings.textSize.normal, MinTextSize = 6, Parent = label })
		if parent ~= nil then
			label.Parent = parent
		end
	else
		Util.create("UITextSizeConstraint", { MaxTextSize = maxText or Settings.textSize.normal, MinTextSize = 6, Parent = label })
	end
	return label
end

--- Knopf mit runden Ecken. onClick läuft in einem eigenen Thread (darf warten).
function Util.button(text: string, props: { [string]: any }?, onClick: (() -> ())?, maxText: number?): TextButton
	local button: TextButton = Util.create("TextButton", {
		BackgroundColor3 = C.button,
		AutoButtonColor = true,
		Font = Settings.fonts.title,
		TextColor3 = C.text,
		TextScaled = true,
		Text = text,
		Size = UDim2.new(1, 0, 0, 44),
	})
	Util.corner(button, 10)
	Util.create("UITextSizeConstraint", { MaxTextSize = maxText or Settings.textSize.button, MinTextSize = 8, Parent = button })
	Util.create("UIPadding", {
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 4),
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
	anchor?, layoutOrder?, parent?, corner? }. set() bewegt den Balken weich (HP mit Nachlauf),
	setInstant() setzt ihn sofort (für Werte, die jede Frame neu gerechnet werden).
]]
function Util.bar(opts: { [string]: any }): Bar
	local frame: Frame = Util.create("Frame", {
		BackgroundColor3 = C.barBack,
		BorderSizePixel = 0,
		Size = opts.size or UDim2.fromScale(1, 1),
		Position = opts.position or UDim2.new(),
		AnchorPoint = opts.anchor or Vector2.zero,
		LayoutOrder = opts.layoutOrder or 0,
		ClipsDescendants = false,
	})
	local radius = opts.corner or 6
	Util.corner(frame, radius)
	local trail: Frame? = nil
	if opts.trail ~= nil then
		local t: Frame = Util.create("Frame", {
			BackgroundColor3 = opts.trail,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
			Parent = frame,
		})
		Util.corner(t, radius)
		trail = t
	end
	local fill: Frame = Util.create("Frame", {
		BackgroundColor3 = opts.color or C.good,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = frame,
	})
	Util.corner(fill, radius)
	local label: TextLabel? = nil
	if opts.text then
		label = Util.label("", {
			Font = Settings.fonts.number,
			TextStrokeTransparency = 0.35,
			ZIndex = 3,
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
function Util.specialName(dino: any): string
	if type(dino) ~= "table" then
		return T.special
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
	return T.special
end

--- Anzeigename eines Modus ("Ranked1v1" -> "1v1").
function Util.modeName(modeKey: string?): string
	local key = if type(modeKey) == "string" then Config.Battle.resolveMode(modeKey) else nil
	if key ~= nil then
		return (Config.Battle.modes :: any)[key].displayName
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
