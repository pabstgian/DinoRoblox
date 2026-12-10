--!strict
--[[
	UIStyle/Kit/Panel.luau – Tafel mit Kopfleiste (Auftrag "Schrift und Formen").

	Aufbau einer Tafel (virtuelle Pixel):
	  Holder   unsichtbarer Rahmen in Tafelgrösse, mittig, UIScale "Open" (Öffnen/Schliessen)
	  Shell    Tafel: Verlauf #2A2F5B -> #1F2347, Ecken 18, Kontur 4 px #14141F, Noppen 8 %
	  Header   Kopfleiste in Familienfarbe (collect/economy/social/progress) mit Noppen, unten gerade Kante
	  Icon     grosses, schräges Icon, ragt links oben über den Rand
	  Title    LuckiestGuy, weiss mit Kontur; rechts optional Info ("99/100") und der rote X-Knopf über der Ecke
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
function Panel.fit(want: Vector2, hasFooter: boolean): Vector2
	local vp = Base.getViewport()
	local m = Theme.device.margin
	local sz = Theme.sizes
	local top = sz.headerIconOverhang
	local bottom = if hasFooter then sz.buttonHeight * sz.footerOverhang else 0
	local maxW = vp.X - 2 * (m + sz.headerIconOverhang)
	local maxH = vp.Y - 2 * m - top - bottom
	return Vector2.new(math.floor(math.min(want.X, maxW)), math.floor(math.min(want.Y, maxH)))
end

--- Baut eine Tafel (versteckt). opts: name, title, icon, family, size (Vector2), info, infoIcon,
--- footer = { Candy-Optionen }, onClose(), band ("menus"), closeOnDim (true), parent (statt Band-Root).
function Panel.new(opts: { [string]: any }): PanelHandle
	local family: Theme.Pair = (Theme.families :: any)[opts.family or "collect"] or Theme.families.collect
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
	local shell: Frame = Base.new("Frame", {
		Name = "Shell",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 2,
		corner = Theme.corner.panel,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.panel },
		gradient = { top = Theme.colors.panelTop, bottom = Theme.colors.panelBottom },
	}, holder)
	local header: Frame = Base.new("Frame", {
		Name = "Header",
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 3,
		corner = Theme.corner.panel,
		gradient = family,
	}, shell)
	-- untere Ecken der Kopfleiste gerade machen (Verlauf läuft passend weiter)
	local squareH = Theme.corner.panel
	local square: Frame = Base.new("Frame", {
		Name = "Square",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, squareH),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 3,
	}, header)
	local squareGradient = Base.gradient(square, family)
	local divider: Frame = Base.new("Frame", {
		Name = "Divider",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 2),
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = Theme.colors.outline,
		BackgroundTransparency = 0,
		ZIndex = 5,
	}, header)
	local _ = divider

	local iconHolder: Frame = Base.new("Frame", { Name = "IconHolder", ZIndex = 8 }, holder)
	local icon: GuiObject? = nil
	local title: TextLabel = Base.text({
		Name = "Title",
		text = opts.title or "",
		font = "title",
		size = Theme.textSize.title,
		align = "Left",
		ZIndex = 6,
	}, header)
	local info: TextLabel = Base.text({
		Name = "Info",
		text = opts.info or "",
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

	local function layout()
		local size = Panel.fit(want, hasFooter)
		local compact = Base.isCompact()
		local headerH, iconSize = headerMetrics(compact)
		currentSize = size
		holder.Size = UDim2.fromOffset(size.X, size.Y)
		header.Size = UDim2.new(1, 0, 0, headerH)
		-- Verlauf des geraden Stücks = Ausschnitt des Kopfleisten-Verlaufs
		local fromT = (headerH - squareH) / headerH
		squareGradient.Color = ColorSequence.new(family.top:Lerp(family.bottom, fromT), family.bottom)
		Panel.studs(header, size.X, headerH, Theme.studs.headerTransparency, 4)
		Panel.studs(shell, size.X, size.Y, Theme.studs.transparency, 2)
		Panel.decor(holder, size)
		-- Icon (schräg, ragt links oben hinaus)
		if icon then
			icon:Destroy()
		end
		iconHolder.Size = UDim2.fromOffset(iconSize, iconSize)
		iconHolder.Position = UDim2.fromOffset(-sz.headerIconOverhang, -sz.headerIconOverhang)
		if opts.icon then
			local made = Button.icon(opts.icon, iconSize, iconHolder, {
				Rotation = sz.headerIconTilt,
				ZIndex = 8,
			})
			icon = made
		end
		local titleX = if opts.icon then iconSize - sz.headerIconOverhang + Theme.spacing.s else Theme.spacing.l
		title.Position = UDim2.fromOffset(titleX, 0)
		title.Size = UDim2.new(0.6, -titleX, 1, -2)
		title.TextSize = if compact then Theme.textSize.large + 4 else Theme.textSize.title
		local rightPad = sz.closeButton - sz.closeOverhang + Theme.spacing.m
		info.Position = UDim2.new(1, -rightPad, 0.5, 0)
		info.Size = UDim2.new(0.35, 0, 1, 0)
		info.TextSize = if compact then Theme.textSize.body + 2 else Theme.textSize.large
		if opts.infoIcon and infoIcon == nil then
			infoIcon = Button.icon(opts.infoIcon, 30, header, { AnchorPoint = Vector2.new(1, 0.5), ZIndex = 6 })
		end
		if infoIcon then
			local textW = info.TextBounds.X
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
	info:GetPropertyChangedSignal("TextBounds"):Connect(function()
		local ic = infoIcon
		if ic then
			local rightPad = sz.closeButton - sz.closeOverhang + Theme.spacing.m
			ic.Position = UDim2.new(1, -rightPad - info.TextBounds.X - 6, 0.5, 0)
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
			holder:Destroy()
			if dim then
				dim:Destroy()
			end
		end,
	}
	return handle
end

return Panel
