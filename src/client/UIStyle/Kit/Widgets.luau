--!strict
--[[
	UIStyle/Kit/Widgets.luau – Slot, Tabs (waagrecht und senkrecht wie Index), Fortschrittsbalken,
	Währungsanzeige, Suchfeld, Bestätigungsfenster ("Bist du sicher?").
]]

local TweenService = game:GetService("TweenService")

local Base = require(script.Parent.Base)
local Fx = require(script.Parent.Fx)
local Button = require(script.Parent.Button)
local Panel = require(script.Parent.Panel)
local Theme = require(script.Parent.Parent.Theme)

local Widgets = {}

-- Nicht interaktive Meldung im Stil der Tutorial-Tafel. Der Rand bleibt auch
-- in einer CanvasGroup (Ansagen mit Ein- und Ausblenden) vollständig sichtbar.
function Widgets.notice(parent: GuiObject, titleSize: number, bodySize: number, compact: boolean?)
	local card = Base.new("Frame", {
		Name = "Notice",
		Position = UDim2.fromOffset(6, if compact then 4 else 10),
		Size = UDim2.new(1, -12, 1, if compact then -8 else -16),
		BackgroundColor3 = Theme.colors.white,
		corner = Theme.corner.panel,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.panel },
		gradient = { top = Theme.colors.panelTop, bottom = Theme.colors.panelBottom },
	}, parent)
	local header = Base.new("Frame", {
		Name = "Header",
		Position = UDim2.fromOffset(7, if compact then 4 else 7),
		Size = UDim2.new(1, -14, 0.45, if compact then 0 else -4),
		BackgroundColor3 = Theme.colors.white,
		corner = Theme.corner.header,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
	}, card)
	local fill = Base.gradient(header, Theme.families.amber)
	Base.new("Frame", {
		Name = "Gloss", Position = UDim2.fromOffset(4, 3),
		Size = UDim2.new(1, -8, 0.26, 0), corner = Theme.corner.header,
		BackgroundColor3 = Theme.colors.white, BackgroundTransparency = Theme.candy.glossTransparency,
	}, header)
	local iconSize = titleSize + (if compact then 12 else 26)
	local title = Base.text({
		Name = "Title", font = "title", size = titleSize, TextScaled = true,
		Position = UDim2.fromOffset(iconSize, 3),
		Size = UDim2.new(1, -iconSize - 8, 1, -6), ZIndex = 2,
	}, header)
	Base.new("UITextSizeConstraint", { MinTextSize = 10, MaxTextSize = titleSize }, title)
	local body = Base.text({
		Name = "Body", size = bodySize, TextScaled = true, TextWrapped = true,
		Position = UDim2.new(0, 10, 0.45, if compact then 5 else 8),
		Size = UDim2.new(1, -20, 0.55, if compact then -7 else -13),
	}, card)
	Base.new("UITextSizeConstraint", { MinTextSize = 10, MaxTextSize = bodySize }, body)
	local icon: GuiObject? = nil
	local function set(heading: string, detail: string, image: string, family: Theme.Pair)
		title.Text = heading
		body.Text = detail
		fill.Color = Theme.sequence(family)
		if icon then icon:Destroy() end
		icon = Button.icon(image, iconSize, header, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, -4, 0.5, 0),
			Rotation = Theme.sizes.headerIconTilt, ZIndex = 3,
		})
	end
	return { card = card, set = set, fill = fill }
end

---------------------------------------------------------------------------
-- Slot (Innenfeld, z. B. Team-Plätze, Fuser-Eingang)
---------------------------------------------------------------------------
export type SlotHandle = { button: TextButton, inner: Frame, setIcon: (name: string?) -> (), clear: () -> () }

--- Slot. opts: parent, size (Zahl), position, anchor, layoutOrder, icon (Name/Emoji; Standard "+"), onClick.
function Widgets.slot(opts: { [string]: any }): SlotHandle
	local s = opts.size or Theme.sizes.slot
	local button: TextButton = Base.new("TextButton", {
		Name = opts.name or "Slot",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromOffset(s, s),
		Position = opts.position,
		AnchorPoint = opts.anchor,
		LayoutOrder = opts.layoutOrder or 0,
		BackgroundColor3 = Theme.colors.field,
		BackgroundTransparency = 0,
		corner = Theme.corner.card,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.card },
		textStroke = false,
	}, opts.parent)
	button:SetAttribute("AutoClickSound", false)
	local inner: Frame = Base.new("Frame", {
		Name = "Inner",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -6, 1, -6),
		corner = Theme.corner.card - 3,
		stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
	}, button)
	local content: Frame = Base.new("Frame", { Name = "Content", Size = UDim2.fromScale(1, 1), ZIndex = 2 }, button)
	local function setIcon(name: string?)
		Base.clear(content)
		local icon = name or "+"
		local g = Button.icon(icon, math.floor(s * 0.5), content, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			ZIndex = 2,
		})
		if name == nil then
			local t: any = g
			t.TextColor3 = Theme.colors.fieldStroke
		end
	end
	setIcon(opts.icon)
	local play = Fx.sweep(button, Theme.corner.card, 5)
	Fx.interactive(button, button, play)
	button.Activated:Connect(function()
		Base.sound("click")
		if opts.onClick then
			opts.onClick()
		end
	end)
	return {
		button = button,
		inner = content,
		setIcon = setIcon,
		clear = function()
			setIcon(nil)
		end,
	}
end

---------------------------------------------------------------------------
-- Tabs
---------------------------------------------------------------------------
export type TabsHandle = { frame: Frame, select: (id: string) -> (), getSelected: () -> string?, setProgress: (id: string, text: string) -> () }

--- Farbpaar eines Tabs: Seltenheits-ID, Familien-/Button-Name oder Paar.
function Widgets.tabColors(color: any): Theme.Pair
	if type(color) == "table" and color.top then
		return color
	end
	if type(color) == "string" then
		if color == "Secret" then
			return { top = Theme.hex("#5A5A6E"), bottom = Theme.card.secretBottom }
		end
		local r = Theme.rarities[color]
		if r then
			return { top = Theme.shade(r.color, 1.25), bottom = Theme.shade(r.color, 0.78) }
		end
		local b = (Theme.buttons :: any)[color] or (Theme.families :: any)[color]
		if b then
			return b
		end
	end
	return Theme.buttons.info
end

--- Tabs. opts: parent, items = { { id, text, color, icon?, progress? } }, vertical (Index-Spalte rechts),
--- size (Vector2 eines Tabs), position, anchor, selected (id), onSelect(id).
function Widgets.tabs(opts: { [string]: any }): TabsHandle
	local vertical = opts.vertical == true
	local tabSize: Vector2 = opts.size
		or (if vertical then Vector2.new(Theme.sizes.tabWidthVertical, Theme.sizes.tabHeight) else Vector2.new(140, Theme.sizes.tabHeight))
	local frame: Frame = Base.new("Frame", {
		Name = "Tabs",
		Position = opts.position,
		AnchorPoint = opts.anchor,
		Size = if vertical
			then UDim2.fromOffset(tabSize.X + 12, (tabSize.Y + 6) * #opts.items)
			else UDim2.fromOffset((tabSize.X + 8) * #opts.items, tabSize.Y + 8),
		list = { dir = if vertical then "V" else "H", gap = if vertical then 6 else 8, ha = if vertical then "Right" else "Left" },
	}, opts.parent)
	local tabs: { [string]: any } = {}
	local progress: { [string]: TextLabel } = {}
	local selected: string? = nil

	local function apply()
		for id, t in tabs do
			local on = id == selected
			local colors = Widgets.tabColors(t.spec.color)
			t.candy.setColor(if on then colors else { top = Theme.colors.panelTop, bottom = Theme.colors.field })
			t.candy.label.TextColor3 = if on then Theme.colors.text else Theme.colors.textDim
			local icon = t.candy.body:FindFirstChild("Icon", true)
			if icon and icon:IsA("ImageLabel") then
				icon.ImageTransparency = if on then 0 else 0.27
			end
			-- Der Auswahlwechsel verändert die Breite bzw. Höhe nur bei explizitem grow.
			local grow = if on then opts.grow or 0 else 0
			t.candy.button.Size = if vertical
				then UDim2.fromOffset(tabSize.X - 4 + grow, tabSize.Y)
				else UDim2.fromOffset(tabSize.X, tabSize.Y - 8 + grow)
		end
	end

	local function select(id: string)
		if selected == id then
			return
		end
		selected = id
		apply()
		if opts.onSelect then
			task.spawn(opts.onSelect, id)
		end
	end

	for i, spec in opts.items do
		local candy = Button.candy({
			name = "Tab_" .. spec.id,
			text = spec.text,
			icon = spec.icon,
			color = Widgets.tabColors(spec.color),
			size = tabSize,
			textSize = if vertical then Theme.textSize.body + 3 else Theme.textSize.body + 1,
			parent = frame,
			layoutOrder = i,
			onClick = function()
				select(spec.id)
			end,
		})
		local icon = candy.body:FindFirstChild("Icon", true)
		local reserved = if icon and icon:IsA("GuiObject") then icon.Size.X.Offset + Theme.candy.iconGap else 0
		candy.label.AutomaticSize = Enum.AutomaticSize.None
		candy.label.Size = UDim2.new(1, -reserved, 0, math.min(candy.label.TextSize, tabSize.Y - 13))
		candy.label.TextScaled = true
		tabs[spec.id] = { candy = candy, spec = spec }
		if spec.progress then
			progress[spec.id] = Base.text({
				Name = "Progress",
				text = spec.progress,
				font = "number",
				size = Theme.textSize.tiny,
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -8, 1, -2),
				Size = UDim2.fromOffset(60, 14),
				align = "Right",
				ZIndex = 8,
			}, candy.body)
		end
	end
	selected = opts.selected or (opts.items[1] and opts.items[1].id)
	apply()

	return {
		frame = frame,
		select = select,
		getSelected = function()
			return selected
		end,
		setProgress = function(id: string, text: string)
			local label = progress[id]
			if label then
				label.Text = text
			end
		end,
	}
end

---------------------------------------------------------------------------
-- Fortschrittsbalken
---------------------------------------------------------------------------
export type ProgressHandle = { frame: Frame, set: (value: number, max: number, text: string?) -> () }

--- Fortschrittsbalken. opts: parent, size (UDim2), position, anchor, color (Paar/Name, Standard grün),
--- value, max, text (Standard "value/max"), layoutOrder.
function Widgets.progress(opts: { [string]: any }): ProgressHandle
	local colors = Widgets.tabColors(opts.color or "confirm")
	local frame: Frame = Base.new("Frame", {
		Name = opts.name or "Progress",
		Size = opts.size or UDim2.new(1, 0, 0, Theme.sizes.progressHeight),
		Position = opts.position,
		AnchorPoint = opts.anchor,
		LayoutOrder = opts.layoutOrder or 0,
		BackgroundColor3 = Theme.colors.white,
		gradient = { top = Theme.colors.trackTop, bottom = Theme.colors.trackBottom },
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.field },
	}, opts.parent)
	local fill: Frame = Base.new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		corner = Theme.corner.round,
		gradient = colors,
		ZIndex = 2,
	}, frame)
	Base.new("UIStroke", {
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		Color = Theme.colors.white,
		Transparency = 0.55,
		Thickness = 1.5,
	}, fill)
	if Theme.studs.enabled and Theme.studs.image ~= "" then
		Base.new("ImageLabel", {
			Name = "Studs",
			Size = UDim2.fromScale(1, 1),
			Image = Theme.studs.image,
			ImageTransparency = Theme.studs.buttonTransparency,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(Theme.studs.tile, Theme.studs.tile),
			ZIndex = 3,
			corner = Theme.corner.round,
		}, fill)
	end
	local label: TextLabel = Base.text({
		Name = "Text",
		font = "number",
		size = math.floor(Theme.sizes.progressHeight * 0.62),
		Size = UDim2.new(1, -8, 0.8, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		TextScaled = true,
		ZIndex = 4,
	}, frame)
	local function set(value: number, max: number, text: string?)
		local f = if max > 0 then math.clamp(value / max, 0, 1) else 0
		TweenService:Create(fill, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromScale(f, 1),
		}):Play()
		fill.Visible = f > 0.001
		label.Text = text or (Theme.integer(value) .. "/" .. Theme.integer(max))
	end
	set(opts.value or 0, opts.max or 1, opts.text)
	return { frame = frame, set = set }
end

---------------------------------------------------------------------------
-- Währungsanzeige
---------------------------------------------------------------------------
export type CurrencyHandle = { frame: Frame, set: (value: number) -> () }

--- Währung als Pille: grosses Icon links (ragt hinaus), abgekürzte Zahl. opts: parent, icon ("coins"|"currency"|
--- "luck"|...), value, size (Vector2), position, anchor, layoutOrder, color (Zahlfarbe), suffix (z. B. "x1,5"),
--- fill (Theme.buttons-/families-Name oder Paar: farbiger Balken mit Noppen wie Referenz; ohne: dunkel).
function Widgets.currency(opts: { [string]: any }): CurrencyHandle
	local size: Vector2 = opts.size or Vector2.new(170, 40)
	local frame: Frame = Base.new("Frame", {
		Name = opts.name or "Currency",
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = opts.position,
		AnchorPoint = opts.anchor,
		LayoutOrder = opts.layoutOrder or 0,
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		corner = Theme.corner.button,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
		gradient = if opts.fill then Widgets.tabColors(opts.fill) else { top = Theme.colors.panelTop, bottom = Theme.colors.field },
	}, opts.parent)
	if Theme.studs.enabled and Theme.studs.image ~= "" then
		Base.new("ImageLabel", {
			Name = "Studs",
			Size = UDim2.fromScale(1, 1),
			Image = Theme.studs.image,
			ImageTransparency = if opts.fill then Theme.studs.buttonTransparency else Theme.studs.transparency,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(Theme.studs.tile, Theme.studs.tile),
			ZIndex = 2,
			corner = Theme.corner.button,
		}, frame)
	end
	local iconSize = math.floor(size.Y * 1.15)
	Button.icon(opts.icon or "coins", iconSize, frame, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, size.Y * 0.35, 0.5, 0),
		ZIndex = 3,
	})
	local label: TextLabel = Base.text({
		Name = "Value",
		font = "number",
		size = math.floor(size.Y * 0.62),
		align = "Left",
		Position = UDim2.fromOffset(size.Y * 0.95, 0),
		Size = UDim2.new(1, -size.Y * 1.05, 1, 0),
		TextColor3 = opts.color or Theme.colors.text,
		ZIndex = 3,
	}, frame)
	local function set(value: number)
		label.Text = Theme.abbreviate(value) .. (if opts.suffix then " " .. opts.suffix else "")
	end
	set(opts.value or 0)
	return { frame = frame, set = set }
end

---------------------------------------------------------------------------
-- Suchfeld
---------------------------------------------------------------------------
export type SearchHandle = { frame: Frame, box: TextBox, get: () -> string }

--- Suchfeld (Innenfeld) mit Lupe rechts. opts: parent, size (UDim2), position, placeholder, onChanged(text).
function Widgets.search(opts: { [string]: any }): SearchHandle
	local h = opts.height or Theme.sizes.searchHeight
	local frame: Frame = Base.new("Frame", {
		Name = "Search",
		Size = opts.size or UDim2.new(1, 0, 0, h),
		Position = opts.position,
		LayoutOrder = opts.layoutOrder or 0,
		BackgroundColor3 = Theme.colors.field,
		BackgroundTransparency = 0,
		corner = Theme.corner.field,
		stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
	}, opts.parent)
	local box: TextBox = Base.new("TextBox", {
		Name = "Box",
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -h - 16, 1, 0),
		PlaceholderText = opts.placeholder or "Search ...",
		PlaceholderColor3 = Theme.colors.textDim,
		Font = Theme.fonts.text,
		TextSize = math.floor(h * 0.5),
		TextColor3 = Theme.colors.text,
		ZIndex = 2,
	}, frame)
	Button.icon("search", math.floor(h * 0.72), frame, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		ZIndex = 2,
	})
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if opts.onChanged then
			opts.onChanged(box.Text)
		end
	end)
	return {
		frame = frame,
		box = box,
		get = function()
			return box.Text
		end,
	}
end

---------------------------------------------------------------------------
-- Bestätigungsfenster "Bist du sicher?"
---------------------------------------------------------------------------

--- Modales Bestätigungsfenster (Band "dialogs", über allen Tafeln). opts:
---   title ("BIST DU SICHER?"), text, loses = { "Münzen", ... }, keeps = { "Dinos", ... },
---   yesText ("Ja"), noText ("Abbrechen"), yesColor ("confirm"), family ("progress"), icon,
---   onYes(), onNo(). Öffnet sich sofort; schliesst sich nach der Wahl und räumt auf.
function Widgets.confirm(opts: { [string]: any }): any
	local hasLists = opts.loses ~= nil or opts.keeps ~= nil
	local panel: any = nil
	local decided = false
	local function finish(yes: boolean)
		if decided then
			return
		end
		decided = true
		if panel.isOpen() then
			panel.close()
		end
		task.delay(Theme.anim.closeTime + 0.05, function()
			panel.destroy()
		end)
		local fn = if yes then opts.onYes else opts.onNo
		if fn then
			task.spawn(fn)
		end
	end
	panel = Panel.new({
		name = "Confirm",
		title = opts.title or "ARE YOU SURE?",
		icon = opts.icon or "⚠️",
		family = opts.family or "progress",
		band = "dialogs",
		size = Vector2.new(if hasLists then 560 else 480, if hasLists then 330 else 230),
		closeOnDim = false,
		footer = {
			{
				text = opts.yesText or "Yes",
				icon = "check",
				color = opts.yesColor or "confirm",
				size = Vector2.new(200, Theme.sizes.buttonHeight),
				onClick = function()
					finish(true)
				end,
			},
			{
				text = opts.noText or "Cancel",
				color = "deny",
				size = Vector2.new(200, Theme.sizes.buttonHeight),
				onClick = function()
					finish(false)
				end,
			},
		},
		onClose = function()
			finish(false) -- X-Knopf = Abbrechen
		end,
	})
	local body = panel.body
	Base.text({
		Name = "Message",
		text = opts.text or "",
		size = Theme.textSize.large - 2,
		Size = UDim2.new(1, -16, 0, if hasLists then 40 else 70),
		Position = UDim2.fromOffset(8, 4),
		TextWrapped = true,
	}, body)
	if hasLists then
		local function column(titleText: string, entries: { string }, colors: Theme.Pair, x: number)
			local col: Frame = Base.new("Frame", {
				Name = "Column",
				Position = UDim2.new(x, if x > 0 then 6 else 0, 0, 50),
				Size = UDim2.new(0.5, -6, 1, -54),
				BackgroundColor3 = Theme.colors.field,
				BackgroundTransparency = 0,
				corner = Theme.corner.field,
				stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
				pad = { l = 10, r = 10, t = 6, b = 6 },
				list = { dir = "V", gap = 2 },
			}, body)
			Base.text({
				Name = "Head",
				text = titleText,
				font = "title",
				size = Theme.textSize.body + 1,
				align = "Left",
				TextColor3 = colors.top,
				Size = UDim2.new(1, 0, 0, 24),
				LayoutOrder = 0,
			}, col)
			for i, e in entries do
				Base.text({
					Name = "Entry",
					text = "• " .. e,
					size = Theme.textSize.body - 1,
					align = "Left",
					Size = UDim2.new(1, 0, 0, 20),
					LayoutOrder = i,
				}, col)
			end
		end
		column("You lose", opts.loses or {}, Theme.buttons.deny, 0)
		column("You keep", opts.keeps or {}, Theme.buttons.confirm, 0.5)
	end
	panel.open()
	return panel
end

return Widgets
