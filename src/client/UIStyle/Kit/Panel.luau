--!strict
--[[
	UIStyle/Kit/Panel.luau – Tafel mit Kopfleiste (Auftrag "Schrift und Formen").

	Aufbau einer Tafel (virtuelle Pixel):
	  Holder   unsichtbarer Rahmen in Tafelgrösse, mittig, UIScale "Open" (Öffnen/Schliessen)
	  Shell    Tafel mit heller Innenkante und dunkler Aussenkontur
	  Header   Kopfleiste in Familienfarbe (collect/economy/social/progress) mit Noppen, unten gerade Kante
	  Icon     grosses, schräges Icon, ragt links oben über den Rand
	  Title    Fredoka, weiss mit Kontur; rechts optional Info ("99/100") und der rote X-Knopf über der Ecke
	  Body     Inhalt (für den Aufrufer)
	  Footer   Bonbon-Knöpfe, die über die Unterkante hängen (wie Referenz 04_Inventar)
	Öffnen/Schliessen mit Abdunkeln und Blur (Fx.open/close). Passt sich der Bildschirmgrösse an (Handy).

	    local panel = Kit.panel({ title = "Inventar", icon = "inventory", family = "collect",
	        size = Vector2.new(780, 500), info = "99/100", infoIcon = "inventory",
	        footer = { { text = "Verkaufen", color = "deny", onClick = sell } } })
	    panel.open()   panel.close()   panel.body  -- Inhalt hier hinein
]]

local Base = require(script.Parent.Base)
local Fx = require(script.Parent.Fx)
local Button = require(script.Parent.Button)
local Theme = require(script.Parent.Parent.Theme)
local TopLift = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("TopLift") :: ModuleScript) :: any

local Panel = {}

---------------------------------------------------------------------------
-- Noppen-Muster
---------------------------------------------------------------------------

--- Blätter- und Wurzel-Ecken (Theme.decor) hinter einer Tafel `holder` der Grösse `size`. Legt die vier Bilder einmal
--- an und passt bei jedem Aufruf Grösse an. ZIndex 1 = hinter der Tafel (Geschwister mit ZIndex >= 2).
function Panel.decor(holder: GuiObject, size: Vector2)
	local d = Theme.decor
	if not d or not d.enabled then
		return
	end
	local s = math.clamp(math.min(size.X, size.Y) * d.scale, d.minSize, d.maxSize)
	local k = d.corner
	local spots = {
		{ "DecorTL", d.topLeft, Vector2.new(k, k), UDim2.fromScale(0, 0) },
		{ "DecorTR", d.topRight, Vector2.new(1 - k, k), UDim2.fromScale(1, 0) },
		{ "DecorBL", d.bottomLeft, Vector2.new(k, 1 - k), UDim2.fromScale(0, 1) },
		{ "DecorBR", d.bottomRight, Vector2.new(1 - k, 1 - k), UDim2.fromScale(1, 1) },
	}
	for _, spot in spots do
		local name, image, anchor, pos = spot[1], spot[2], spot[3], spot[4]
		local img = holder:FindFirstChild(name) :: ImageLabel?
		if not img then
			img = Base.new("ImageLabel", {
				Name = name,
				Image = image,
				ImageTransparency = d.transparency,
				AnchorPoint = anchor,
				Position = pos,
				ZIndex = 1,
				Active = false,
			}, holder)
		end
		(img :: ImageLabel).Size = UDim2.fromOffset(s, s)
	end
end

--- Füllt `parent` (Grösse w × h) mit dem Noppen-Muster. Hochgeladene Kachel (Theme.studs.image) oder Ersatz
--- aus runden Frames (höchstens Theme.studs.fallbackMax). Rückgabe: Container.
function Panel.studs(parent: GuiObject, w: number, h: number, transparency: number?, zIndex: number?, radius: number?): Frame
	local s = Theme.studs
	local old = parent:FindFirstChild("Studs")
	if old then
		local existing = old:FindFirstChild("Tile")
		if existing and existing:IsA("ImageLabel") and s.enabled and existing.Image == s.image then
			existing.ImageTransparency = transparency or s.transparency
			return old :: Frame
		end
		old:Destroy()
	end
	local container: Frame = Base.new("Frame", {
		Name = "Studs",
		Size = UDim2.fromScale(1, 1),
		ZIndex = zIndex or 1,
	}, parent)
	if not s.enabled then
		return container
	end
	local t = transparency or s.transparency
	if s.image ~= "" then
		Base.new("ImageLabel", {
			Name = "Tile",
			Size = UDim2.fromScale(1, 1),
			Image = s.image,
			ImageTransparency = t,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(s.tile, s.tile),
			ZIndex = zIndex or 1,
			corner = radius or Theme.corner.panel,
		}, container)
		return container
	end
	if not Base.Settings.studsFallback then
		return container
	end
	-- STUDIO-TEST: Ersatz-Noppen aus Frames; mit hochgeladener Kachel (Theme.studs.image) billiger und schöner
	local cols = math.max(0, math.floor((w - s.size) / s.tile))
	local rows = math.max(0, math.floor((h - s.size) / s.tile))
	local x0 = (w - cols * s.tile) / 2
	local y0 = (h - rows * s.tile) / 2
	local made = 0
	for r = 0, rows do
		for c = 0, cols do
			if made >= s.fallbackMax then
				return container
			end
			Base.new("Frame", {
				Name = "Stud",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(x0 + c * s.tile, y0 + r * s.tile),
				Size = UDim2.fromOffset(s.size, s.size),
				BackgroundColor3 = Theme.colors.white,
				BackgroundTransparency = t,
				ZIndex = zIndex or 1,
				corner = Theme.corner.round,
			}, container)
			made += 1
		end
	end
	return container
end

---------------------------------------------------------------------------
-- Tafel
---------------------------------------------------------------------------
export type PanelHandle = {
	holder: Frame,
	shell: Frame,
	header: Frame,
	body: Frame,
	footer: Frame?,
	buttons: { any },
	closeButton: any,
	size: () -> Vector2,
	compact: () -> boolean,
	setTitle: (text: string) -> (),
	setInfo: (text: string) -> (),
	open: () -> (),
	close: () -> (),
	hide: () -> (),
	isOpen: () -> boolean,
	onResize: (fn: (Vector2) -> ()) -> (),
	destroy: () -> (),
}

--- Masse der Kopfleiste je nach Platz.
local function headerMetrics(compact: boolean): (number, number)
	local sz = Theme.sizes
	if compact then
		return sz.headerHeightCompact, sz.headerIconCompact
	end
	return sz.headerHeight, sz.headerIcon
end

--- Tafelgrösse an den Bildschirm anpassen (Überstände von Icon, X und Fuss-Knöpfen einrechnen).
--- margin: eigener Rand (virtuell, sonst Theme.device.margin). 15.12.2026: Kampf-Fenster am Handy enger am Rand.
function Panel.fit(want: Vector2, hasFooter: boolean, margin: number?): Vector2
	local vp = Base.getViewport()
	local m = margin or Theme.device.margin
	local sz = Theme.sizes
	local top = sz.headerIconOverhang
	local bottom = if hasFooter then sz.buttonHeight * sz.footerOverhang else 0
	local maxW = vp.X - 2 * (m + sz.headerIconOverhang)
	local maxH = vp.Y - 2 * m - top - bottom
	return Vector2.new(math.floor(math.min(want.X, maxW)), math.floor(math.min(want.Y, maxH)))
end

--- 22.12.2026 (Wunsch des Nutzers: "am Handy alles ein bisschen kleiner und tiefer"): die ganze Tafel samt Inhalt wird am
--- Handy und Tablet verkleinert und steht mittig unter der Roblox-Leiste. Shop und Season Pass bleiben wie sie sind.
local PHONE_SCALE: { [string]: number } = {
	Store = 1, SeasonPass = 1,
	Rebirth = 0.8, Trade = 0.8,
	Team = 0.84, Lexicon = 0.84, Inventory = 0.84,
}
local PHONE_SCALE_OTHER = 0.88
local function phoneScale(name: string?): number
	if not Base.isMobile() then
		return 1
	end
	return PHONE_SCALE[name or ""] or PHONE_SCALE_OTHER
end

-- Nur die HUD-Ebene ausblenden. Die ScreenGui selbst gehört auch den
-- Schlüpfszenen und dem Kampf. Zwei Menüs können sich beim Wechsel überlappen.
local visibleMenus: { [GuiObject]: boolean } = {}
local restoreHud = false
local function setMenuVisible(holder: GuiObject, visible: boolean)
	if visible == (visibleMenus[holder] == true) then
		return
	end
	local hud = Base.screen("hud")
	if visible then
		if next(visibleMenus) == nil then
			restoreHud = hud.Visible
			hud.Visible = false
		end
		visibleMenus[holder] = true
	else
		visibleMenus[holder] = nil
		if next(visibleMenus) == nil and restoreHud then
			hud.Visible = true
		end
	end
end

--- Baut eine Tafel (versteckt). opts: name, title, icon, family, size (Vector2), info, infoIcon,
--- footer = { Candy-Optionen }, onClose(), band ("menus"), closeOnDim (true), parent (statt Band-Root),
--- topSpace = Platz, den der Aufrufer über der Tafel braucht (virtuell, z. B. Banner).
--- tall = true: auf Handy und Tablet die ganze Höhe nutzen, auch die der Roblox-Leiste (Team, Park).
function Panel.new(opts: { [string]: any }): PanelHandle
	local family: Theme.Pair = (Theme.families :: any)[opts.family or "collect"] or Theme.families.collect
	local seasonal = opts.name == "SeasonPass"
	local want: Vector2 = opts.size or Vector2.new(760, 480)
	local hasFooter = opts.footer ~= nil and #opts.footer > 0
	local root: Instance = opts.parent or Base.screen(opts.band or "menus")
	local sz = Theme.sizes
	local isOpen = false
	local resizeListeners: { (Vector2) -> () } = {}

	local dim = if opts.parent then nil else Fx.dim(root, 1)
	local holder: Frame = Base.new("Frame", {
		Name = "Panel_" .. (opts.name or opts.title or "Tafel"),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		ZIndex = 2,
		Visible = false,
	}, root)
	local primary = not opts.parent and (opts.band or "menus") == "menus"
	if primary then
		holder:GetPropertyChangedSignal("Visible"):Connect(function()
			setMenuVisible(holder, holder.Visible)
		end)
	end
	local shell: Frame = Base.new("Frame", {
		Name = "Shell",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		-- 22.12.2026 (Wunsch des Nutzers): fängt Klicks auf freie Stellen und Karten ab. Ohne Active ging der Klick durch
		-- die Tafel auf die Abdunkelung dahinter und schloss das Fenster.
		Active = true,
		ZIndex = 2,
		corner = Theme.corner.panel,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.panel },
		gradient = if seasonal then { top = Theme.colors.seasonTop, bottom = Theme.colors.seasonBottom }
			else { top = Theme.colors.panelTop, bottom = Theme.colors.panelBottom },
	}, holder)
	Base.new("UIShadow", {
		Name = "Shadow",
		Color = Theme.colors.dim,
		Transparency = 0.38,
		Offset = UDim2.fromOffset(0, 8),
		BlurRadius = UDim.new(0, 18),
	}, shell)
	Base.new("UIStroke", {
		Name = "InnerRim",
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		Color = if seasonal then Theme.colors.accent else Theme.colors.white,
		Thickness = if seasonal then 2 else 1.5,
		Transparency = if seasonal then 0.06 else 0.84,
		ZIndex = 2,
	}, shell)
	local header: Frame = Base.new("Frame", {
		Name = "Header",
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 3,
		corner = Theme.corner.panel,
		gradient = family,
	}, shell)
	local headerCorner = header:FindFirstChildOfClass("UICorner") :: UICorner
	headerCorner.BottomLeftRadius = UDim.new()
	headerCorner.BottomRightRadius = UDim.new()
	-- Zwei schräge Reflexe auf dem Mittelteil. Überschrift und Zähler bleiben frei.
	Base.new("Frame", {
		Name = "Reflection",
		Position = UDim2.fromScale(0.43, 0),
		Size = UDim2.fromScale(0.3, 1),
		BackgroundColor3 = Theme.colors.white,
		ZIndex = 5,
		gradient = {
			rotation = 24,
			transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.18, 1),
				NumberSequenceKeypoint.new(0.185, 0.84),
				NumberSequenceKeypoint.new(0.44, 0.84),
				NumberSequenceKeypoint.new(0.445, 1),
				NumberSequenceKeypoint.new(0.505, 1),
				NumberSequenceKeypoint.new(0.51, 0.88),
				NumberSequenceKeypoint.new(0.62, 0.88),
				NumberSequenceKeypoint.new(0.625, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
		},
	}, header)
	Base.new("UIStroke", {
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		Color = Theme.colors.white,
		Thickness = 2,
		Transparency = 0.72,
	}, header)
	Base.new("Frame", {
		Name = "Divider",
		Position = UDim2.new(0, 0, 1, -1),
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = if seasonal then Theme.colors.accent else Theme.colors.outline,
		ZIndex = 5,
	}, header)

	local iconHolder: Frame = Base.new("Frame", { Name = "IconHolder", Active = true, ZIndex = 8 }, holder)
	local icon = if opts.icon then Button.icon(opts.icon, sz.headerIcon, iconHolder, {
		Rotation = sz.headerIconTilt, ZIndex = 8,
	}) else nil
	local title: TextLabel = Base.text({
		Name = "Title",
		text = opts.title or "",
		font = "title",
		size = Theme.textSize.title,
		TextScaled = true,
		AnchorPoint = Vector2.new(0, 0.5),
		align = "Left",
		ZIndex = 6,
	}, header)
	Base.gradient(title, { top = Theme.colors.white, bottom = Theme.colors.white:Lerp(family.top, 0.24) })
	local info: TextLabel = Base.text({
		Name = "Info",
		text = opts.info or "",
		TextScaled = true,
		font = "number",
		size = Theme.textSize.large,
		align = "Right",
		AnchorPoint = Vector2.new(1, 0.5),
		ZIndex = 6,
		Visible = (opts.info or "") ~= "",
	}, header)
	local infoIcon: GuiObject? = nil

	local handle: PanelHandle

	local closeButton = Button.close({
		parent = holder,
		anchor = Vector2.new(1, 0),
		position = UDim2.new(1, sz.closeOverhang, 0, -sz.closeOverhang),
		zIndex = 9,
		onClick = function()
			handle.close()
		end,
	})

	local body: Frame = Base.new("Frame", { Name = "Body", ZIndex = 4 }, shell)

	local footer: Frame? = nil
	local buttons: { any } = {}
	if hasFooter then
		local f: Frame = Base.new("Frame", {
			Name = "Footer",
			Active = true,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.new(1, -40, 0, sz.buttonHeight),
			ZIndex = 9,
			list = { dir = "H", gap = Theme.spacing.m, ha = "Center", va = "Center" },
		}, holder)
		footer = f
		for i, spec in opts.footer do
			local o = table.clone(spec)
			o.parent = f
			o.layoutOrder = i
			o.zIndex = 9
			table.insert(buttons, Button.candy(o))
		end
	end

	local currentSize = Vector2.zero

	-- 19.12.2026 (Wunsch des Nutzers): Auf Handy und Tablet rückt die Tafel nach oben in die Höhe der Roblox-Leiste
	-- (UI/TopLift). Verschoben wird über den AnchorPoint, weil manche Fenster holder.Position selbst setzen.
	-- Rückgabe: so weit (virtuell) müssen Icon und Titel nach rechts, damit die Roblox-Knöpfe sie nicht verdecken.
	local function place(headerH: number, iconSize: number): number
		local parent = holder.Parent
		if not parent or not parent:IsA("GuiObject") or currentSize.Y < 1 then
			return 0
		end
		local s = Base.getScale()
		local small = phoneScale(opts.name)
		local pos = holder.Position
		local origin, area = parent.AbsolutePosition, parent.AbsoluteSize
		local height = currentSize.Y * s * small
		local centerY = origin.Y + area.Y * pos.Y.Scale + pos.Y.Offset * s
		local space = math.max(if opts.icon then (iconSize - headerH) / 2 else 0, opts.topSpace or 0) * s * small
		local anchorY = 0.5
		if small < 1 then
			-- verkleinerte Tafel: mittig, nur hoch, wenn sie unten nicht auf den Bildschirm passt
			local under = ((if hasFooter then sz.buttonHeight * sz.footerOverhang else 0) + 4) * s * small
			local over = centerY + height / 2 + under - Base.getViewport().Y * s
			local free = centerY - height / 2 - space + TopLift.windowLift()
			anchorY = 0.5 + math.clamp(over, 0, math.max(0, free)) / height
		else
			anchorY = TopLift.anchorY(centerY, height, space, area.Y)
		end
		holder.AnchorPoint = Vector2.new(0.5, anchorY)
		if centerY - anchorY * height >= 0 then
			return 0 -- Kopfleiste liegt unter der Roblox-Leiste
		end
		local left = origin.X + area.X * pos.X.Scale + pos.X.Offset * s - currentSize.X * s * small / 2
		return math.max(0, (TopLift.buttonsRight() - left) / (s * small))
	end

	local function layout()
		local compact = Base.isCompact()
		local desired = want
		if primary and not compact and want == Vector2.new(780, 500) then
			local vp = Base.getViewport()
			desired = Vector2.new(math.clamp(vp.X * 0.76, 780, 980), math.clamp(vp.Y * 0.79, 500, 600))
		end
		local size = Panel.fit(desired, hasFooter, opts.margin)
		local headerH, iconSize = headerMetrics(compact)
		-- 19.12.2026 (Wunsch des Nutzers: Team und Park am Handy höher)
		-- 19.12.2026 (Wunsch des Nutzers: Fenster etwas tiefer, dafür höher): gilt für alle grossen Fenster, nicht nur `tall`
		local lift = if primary and (opts.tall or want.Y >= 450) then TopLift.windowLift() / Base.getScale() else 0
		if lift > 0 then
			local over = math.max(if opts.icon then (iconSize - headerH) / 2 else 0, opts.topSpace or 0)
			local under = (if hasFooter then sz.buttonHeight * sz.footerOverhang else 0) + 12
			local room = Base.getViewport().Y + lift - over - under
			size = Vector2.new(size.X, math.floor(math.max(size.Y, math.min(desired.Y, room))))
		end
		currentSize = size
		local small = phoneScale(opts.name)
		if holder:GetAttribute("OpenScale") ~= small then
			holder:SetAttribute("OpenScale", small)
			Base.uiScale(holder, "Open").Scale = small
		end
		holder.Size = UDim2.fromOffset(size.X, size.Y)
		header.Size = UDim2.new(1, 0, 0, headerH)
		Panel.studs(header, size.X, headerH, Theme.studs.headerTransparency, 4)
		Panel.studs(shell, size.X, size.Y, Theme.studs.transparency, 2)
		if seasonal then
			Panel.decor(holder, size)
		end
		closeButton.button.Position = UDim2.new(1, sz.closeOverhang, 0, math.floor((headerH - sz.closeButton) / 2))
		iconHolder.Size = UDim2.fromOffset(iconSize, iconSize)
		local indent = place(headerH, iconSize)
		if indent > 0 and opts.icon then
			indent += sz.headerIconOverhang -- das Icon ragt nicht mehr über die Kante, sondern steht neben den Knöpfen
		end
		iconHolder.Position = UDim2.fromOffset(indent - sz.headerIconOverhang + 6, math.floor((headerH - iconSize) / 2))
		if icon then
			icon.Size = UDim2.fromOffset(iconSize, iconSize)
			if icon:IsA("TextLabel") then
				icon.TextSize = math.floor(iconSize * 0.82)
			end
		end
		local titleX = if opts.icon then iconSize - sz.headerIconOverhang + Theme.spacing.s else Theme.spacing.l
		title.Position = UDim2.new(0, indent + titleX + 5, 0.5, -1)
		local titleSize = if compact then Theme.textSize.large + 4 else Theme.textSize.title + 6
		title.Size = UDim2.new(if indent > 0 then 0.6 else 0.55, -indent - titleX - 5, 0, titleSize)
		local rightPad = sz.closeButton - sz.closeOverhang + Theme.spacing.m
		info.Position = UDim2.new(1, -rightPad, 0.5, 0)
		info.Size = UDim2.new(0.40, -rightPad, 0, if compact then Theme.textSize.body + 2 else Theme.textSize.large)
		if opts.infoIcon and infoIcon == nil then
			infoIcon = Button.icon(opts.infoIcon, 30, header, { AnchorPoint = Vector2.new(1, 0.5), ZIndex = 6 })
		end
		if infoIcon then
			local textW = info.TextBounds.X / math.max(Base.getScale() * small, 0.01)
			infoIcon.Position = UDim2.new(1, -rightPad - textW - 6, 0.5, 0)
			infoIcon.Visible = info.Visible
		end
		-- Inhalt und Fuss
		local pad = if compact then Theme.spacing.s else Theme.spacing.m
		local footerInside = if hasFooter then sz.buttonHeight * (1 - sz.footerOverhang) + pad else 0
		body.Position = UDim2.fromOffset(pad + 2, headerH + pad)
		body.Size = UDim2.new(1, -2 * pad - 4, 1, -headerH - 2 * pad - footerInside)
		local f = footer
		if f then
			f.Position = UDim2.new(0.5, 0, 1, sz.buttonHeight * (sz.footerOverhang - 0.5))
		end
		for _, fn in resizeListeners do
			task.spawn(fn, size)
		end
	end

	local unsubscribe = Base.onViewport(function()
		if holder.Parent then
			layout()
		end
	end)
	layout()
	-- Aufrufer verschieben die Tafel zum Teil erst nach dem Bauen.
	holder:GetPropertyChangedSignal("Position"):Connect(layout)
	info:GetPropertyChangedSignal("TextBounds"):Connect(function()
		local ic = infoIcon
		if ic then
			local rightPad = sz.closeButton - sz.closeOverhang + Theme.spacing.m
			-- TextBounds ist in Bildschirmpixeln, auch während der Öffnungsanimation.
			local scale = header.AbsoluteSize.X / math.max(1, currentSize.X)
			ic.Position = UDim2.new(1, -rightPad - info.TextBounds.X / math.max(0.01, scale) - 6, 0.5, 0)
		end
	end)

	if dim and opts.closeOnDim ~= false then
		dim.Activated:Connect(function()
			if isOpen then
				handle.close()
			end
		end)
	end

	handle = {
		holder = holder,
		shell = shell,
		header = header,
		body = body,
		footer = footer,
		buttons = buttons,
		closeButton = closeButton,
		size = function()
			return currentSize
		end,
		compact = function()
			return Base.isCompact()
		end,
		setTitle = function(text: string)
			title.Text = text
		end,
		setInfo = function(text: string)
			info.Text = text
			info.Visible = text ~= ""
			if infoIcon then
				infoIcon.Visible = info.Visible
			end
		end,
		open = function()
			if isOpen then
				return
			end
			isOpen = true
			layout()
			Fx.open(holder, dim)
		end,
		close = function()
			if not isOpen then
				return
			end
			isOpen = false
			Fx.close(holder, dim)
			if opts.onClose then
				task.spawn(opts.onClose)
			end
		end,
		--- Sofort ausblenden, ohne onClose und ohne Abklingen. Gibt den Blur-Zähler frei (Fx.release).
		hide = function()
			if not isOpen then
				holder.Visible = false
				if dim then
					dim.Visible = false
				end
				return
			end
			isOpen = false
			Fx.release()
			holder.Visible = false
			if dim then
				dim.Visible = false
			end
		end,
		isOpen = function()
			return isOpen
		end,
		onResize = function(fn: (Vector2) -> ())
			table.insert(resizeListeners, fn)
		end,
		destroy = function()
			unsubscribe()
			setMenuVisible(holder, false)
			holder:Destroy()
			if dim then
				dim:Destroy()
			end
		end,
	}
	return handle
end

return Panel
