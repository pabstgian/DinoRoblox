--!nonstrict
--[[
	UIStyle/Screens/Store/Parts.luau – Bausteine der Store-Fenster (Agent STORE, Neubau Phase 2, 09.12.2026).

	Gebaut auf UIStyle/Kit (Theme, Bonbon-Knöpfe, Tafeln). Benutzt von MenuController/Windows/Shop.luau,
	MenuController/EggShop.luau, MenuController/Purchase.luau und Windows/SeasonPass.luau. Der Client zeigt nur an:
	jeder Kauf geht über den Aufrufer (Monetization.RequestPurchase bzw. Draw.BuyPack).

	    Parts.banner(opts)    breites farbiges Angebots-Banner (Bilder links, Titel, Wirkung, grüner Kauf-Knopf rechts,
	                          runder "%"-Knopf für die Chancen). Referenz 03_Store: Starter-Pack (Regenbogen), Server-Boost.
	    Parts.section(...)    Abschnitts-Titel in der Liste ("Server-Glück", "Gamepässe" ...)
	    Parts.strip(...)      dunkles Feld mit Pillen (Glück, Boosts, Trank-Vorrat, Server-Glück, Meteor)
	    Parts.pill(...)       runde Pille mit Icon und Text
	    Parts.sheet(opts)     Tafel im Band "dialogs" (über offenen Menüs) mit Scroll-Liste und Fuss-Knöpfen
	    Parts.line(...)       Textzeile in einer Liste
	    Parts.oddsTable(...)  Chancen-Tabelle: Seltenheit in Seltenheitsfarbe, Spalten rechtsbündig
	    Parts.robux(price)    "99" (Robux-Icon steht im Knopf)
]]

local Client = script.Parent.Parent.Parent.Parent
local UIStyle = Client:WaitForChild("UIStyle")
local Theme = require(UIStyle:WaitForChild("Theme") :: ModuleScript)
local Kit = require(UIStyle:WaitForChild("Kit") :: ModuleScript)

local Parts = {}

--- Masse (virtuelle Pixel). Kompakt = Handy quer (Theme.isCompact).
Parts.SETTINGS = {
	bannerHeight = 124,
	bannerHeightCompact = 96,
	bannerCorner = 16,
	bannerStudsTransparency = 0.9,
	bannerGlossTransparency = 0.82,
	itemBox = 96, -- Bild-Kasten links (Höhe - 28)
	buyWidth = 168,
	buyWidthCompact = 128,
	buyHeight = 58,
	buyHeightCompact = 46,
	infoSize = 44,
	infoSizeCompact = 38,
	titleSize = 28,
	titleSizeCompact = 21,
	effectSize = 26,
	effectSizeCompact = 19,
	subtitleSize = 15,
	subtitleSizeCompact = 12,
	signText = "OP-WERT!",
	ownedText = "Besitzt du",
	sectionHeight = 34,
	sectionHeightCompact = 28,
	pillHeight = 36,
	pillHeightCompact = 30,
}

local SET = Parts.SETTINGS

local function compact(): boolean
	return Kit.isCompact()
end

--- "R$ 99" ohne R$ (das Robux-Icon steht im Knopf): ganze Zahl mit Apostroph.
function Parts.robux(price: number?): string
	local n = tonumber(price)
	if n == nil or n <= 0 then
		return "?"
	end
	return Theme.integer(n)
end

---------------------------------------------------------------------------
-- Pille
---------------------------------------------------------------------------

--- Runde Pille: Icon + Text. opts: parent, name, icon, text, color (Paar | nil = dunkles Feld), width (nil = automatisch),
--- height, layoutOrder, textColor. Rückgabe: { frame, label, setText, setColor, setIcon }.
function Parts.pill(opts: { [string]: any }): any
	local h = opts.height or (if compact() then SET.pillHeightCompact else SET.pillHeight)
	local colors = opts.color or { top = Theme.colors.panelTop, bottom = Theme.colors.field }
	local frame: Frame = Kit.new("Frame", {
		Name = opts.name or "Pill",
		Size = UDim2.fromOffset(opts.width or 0, h),
		AutomaticSize = if opts.width then Enum.AutomaticSize.None else Enum.AutomaticSize.X,
		LayoutOrder = opts.layoutOrder or 0,
		Position = opts.position,
		AnchorPoint = opts.anchor,
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = opts.zIndex or 2,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
		list = { dir = "H", gap = 4, ha = if opts.width then "Center" else "Left", va = "Center" },
		pad = { l = 6, r = 12 },
	}, opts.parent)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = Theme.sequence(colors)
	gradient.Parent = frame
	local icon: GuiObject? = nil
	local function setIcon(name: string?)
		if icon then
			icon:Destroy()
			icon = nil
		end
		if name then
			icon = Kit.icon(name, math.floor(h * 0.78), frame, { LayoutOrder = 1, ZIndex = (opts.zIndex or 2) + 1 })
		end
	end
	setIcon(opts.icon)
	local label: TextLabel = Kit.text({
		Name = "Text",
		text = opts.text or "",
		font = "number",
		size = math.floor(h * 0.5),
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 2,
		ZIndex = (opts.zIndex or 2) + 1,
		TextColor3 = opts.textColor or Theme.colors.text,
	}, frame)
	return {
		frame = frame,
		label = label,
		setText = function(text: string)
			label.Text = text
		end,
		setColor = function(pair: any)
			gradient.Color = Theme.sequence(pair or { top = Theme.colors.panelTop, bottom = Theme.colors.field })
		end,
		setIcon = setIcon,
	}
end

---------------------------------------------------------------------------
-- Abschnitt und Feld
---------------------------------------------------------------------------

--- Abschnitts-Titel (Icon + LuckiestGuy) über einer Banner-Gruppe. Rückgabe: Frame (Name "Section_<id>").
function Parts.section(parent: Instance, id: string, icon: string?, title: string, order: number): Frame
	local h = if compact() then SET.sectionHeightCompact else SET.sectionHeight
	local frame: Frame = Kit.new("Frame", {
		Name = "Section_" .. id,
		Size = UDim2.new(1, -8, 0, h),
		LayoutOrder = order,
		list = { dir = "H", gap = 6, va = "Center" },
		pad = { l = 6 },
	}, parent)
	if icon then
		Kit.icon(icon, h, frame, { LayoutOrder = 1 })
	end
	Kit.text({
		Name = "Title",
		text = title,
		font = "title",
		size = math.floor(h * 0.78),
		align = "Left",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 2,
	}, frame)
	return frame
end

--- Dunkles Feld (Kopf eines Abschnitts) mit waagrechter, umbrechender Liste für Pillen und Knöpfe.
function Parts.strip(parent: Instance, name: string, order: number): Frame
	local frame: Frame = Kit.new("Frame", {
		Name = name,
		Size = UDim2.new(1, -8, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = order,
		BackgroundColor3 = Theme.colors.field,
		BackgroundTransparency = 0.1,
		corner = Theme.corner.field,
		stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
		pad = { l = 10, r = 10, t = 8, b = 8 },
		list = { dir = "H", gap = 10, va = "Center" },
	}, parent)
	local layout = frame:FindFirstChildOfClass("UIListLayout")
	if layout then
		layout.Wraps = true
	end
	return frame
end

---------------------------------------------------------------------------
-- Banner
---------------------------------------------------------------------------

--- Bild-Kasten (hell, runde Ecken, dicke Kontur) mit grossem Icon und optional Zahl darunter ("+500").
local function itemBox(parent: Instance, size: number, spec: any, order: number, z: number): Frame
	local box: Frame = Kit.new("Frame", {
		Name = "Item" .. order,
		Size = UDim2.fromOffset(size, size),
		LayoutOrder = order,
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = z,
		corner = Theme.corner.card + 2,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
		gradient = { top = Theme.colors.white, bottom = Theme.shade(spec.boxColor or Theme.colors.accent, 1.45) },
	}, parent)
	local hasAmount = type(spec.amount) == "string" and spec.amount ~= ""
	Kit.icon(spec.icon or "gift", math.floor(size * (if hasAmount then 0.58 else 0.72)), box, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, if hasAmount then 0.4 else 0.5),
		ZIndex = z + 1,
	})
	if hasAmount then
		Kit.text({
			Name = "Amount",
			text = spec.amount,
			font = "title",
			size = math.floor(size * 0.24),
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -2),
			Size = UDim2.new(1, -6, 0, math.floor(size * 0.3)),
			TextScaled = true,
			ZIndex = z + 2,
		}, box)
	end
	return box
end

--- Breites Angebots-Banner. opts:
---   parent, name, layoutOrder, width (Listenbreite, für die Noppen), color (Theme-Paar) | rainbow = true,
---   items = { { icon, amount?, boxColor? } } (mehrere: mit "+" verbunden), title, subtitle, effect (gross, z. B. "×1 → ×2"),
---   effectColor, sign (Schild schräg, z. B. "OP-WERT!"), price (Robux), buyText (statt Preis), buyIcon ("robux"),
---   buyColor ("confirm"), onBuy(), onInfo() (zeigt runden "%"-Knopf), infoText ("%").
--- Rückgabe: { frame, buy (Candy), info (Candy?), setState(mode, text?), setSubtitle(text), setEffect(text) }
---   mode: "buy" | "owned" | "pending" | "locked" | "timer" | "off" | "free"
function Parts.banner(opts: { [string]: any }): any
	local c = compact()
	local h = opts.height or (if c then SET.bannerHeightCompact else SET.bannerHeight)
	local width = opts.width or 760
	local z = 2
	local colors = opts.color or Theme.buttons.info
	local frame: Frame = Kit.new("Frame", {
		Name = opts.name or "Banner",
		Size = UDim2.new(1, -8, 0, h),
		LayoutOrder = opts.layoutOrder or 0,
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = z,
		corner = SET.bannerCorner,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.panel },
	}, opts.parent)
	local fill = Instance.new("UIGradient")
	fill.Name = "Fill"
	if opts.rainbow then
		fill.Color = Theme.rainbowSequence()
		fill.Rotation = 0
	else
		fill.Color = Theme.sequence(colors)
		fill.Rotation = 90
	end
	fill.Parent = frame
	Kit.studs(frame, width - 8, h, SET.bannerStudsTransparency, z)
	-- Glanz oben
	local gloss: Frame = Kit.new("Frame", {
		Name = "Gloss",
		Position = UDim2.fromOffset(6, 4),
		Size = UDim2.new(1, -12, 0.38, 0),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = SET.bannerGlossTransparency,
		ZIndex = z,
		corner = SET.bannerCorner - 4,
	}, frame)
	Kit.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0, 1) }, gloss)

	-- Bilder links (mehrere mit "+")
	local boxSize = h - 28
	local items: { any } = opts.items or { { icon = opts.icon or "gift" } }
	local row: Frame = Kit.new("Frame", {
		Name = "Items",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.5, 0),
		Size = UDim2.fromOffset(0, boxSize),
		AutomaticSize = Enum.AutomaticSize.X,
		ZIndex = z + 1,
		list = { dir = "H", gap = 4, va = "Center" },
	}, frame)
	for i, spec in items do
		if i > 1 then
			Kit.text({
				Name = "Plus" .. i,
				text = "+",
				font = "title",
				size = math.floor(boxSize * 0.42),
				Size = UDim2.fromOffset(math.floor(boxSize * 0.3), boxSize),
				LayoutOrder = i * 2 - 1,
				ZIndex = z + 2,
			}, row)
		end
		itemBox(row, boxSize, spec, i * 2, z + 2)
	end
	local itemsW = #items * boxSize + (#items - 1) * (math.floor(boxSize * 0.3) + 8)

	-- Kauf-Knopf rechts, "%" daneben
	local buyW = if c then SET.buyWidthCompact else SET.buyWidth
	local buyH = if c then SET.buyHeightCompact else SET.buyHeight
	local buy = Kit.button({
		name = "Buy",
		text = opts.buyText or Parts.robux(opts.price),
		icon = if opts.buyText then opts.buyIcon else (opts.buyIcon or "robux"),
		color = opts.buyColor or "confirm",
		size = Vector2.new(buyW, buyH),
		anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -14, 0.5, 0),
		parent = frame,
		zIndex = z + 3,
		sound = "click",
		onClick = function()
			if opts.onBuy then
				opts.onBuy()
			end
		end,
	})
	local rightUsed = buyW + 14
	local info = nil
	if opts.onInfo then
		local s = if c then SET.infoSizeCompact else SET.infoSize
		info = Kit.button({
			name = "Odds",
			text = opts.infoText or "%",
			color = "info",
			round = true,
			size = Vector2.new(s, s),
			anchor = Vector2.new(1, 0.5),
			position = UDim2.new(1, -(rightUsed + 8), 0.5, 0),
			parent = frame,
			zIndex = z + 3,
			onClick = opts.onInfo,
		})
		rightUsed += s + 8
	end
	-- Besitzt du (statt Kauf-Knopf)
	local owned: Frame = Kit.new("Frame", {
		Name = "Owned",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(buyW, buyH - 6),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = z + 3,
		Visible = false,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
		gradient = { top = Theme.colors.panelTop, bottom = Theme.colors.field },
		list = { dir = "H", gap = 4, ha = "Center", va = "Center" },
	}, frame)
	Kit.icon("check", math.floor((buyH - 6) * 0.6), owned, { LayoutOrder = 1, ZIndex = z + 4 })
	local ownedLabel: TextLabel = Kit.text({
		Name = "Text",
		text = SET.ownedText,
		font = "title",
		size = if c then Theme.textSize.body else Theme.textSize.body + 3,
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 2,
		ZIndex = z + 4,
		TextColor3 = Theme.colors.check,
	}, owned)

	-- Text in der Mitte
	local textX = 14 + itemsW + 14
	local textW = -(textX + rightUsed + 10)
	local titleSize = if c then SET.titleSizeCompact else SET.titleSize
	local effectSize = if c then SET.effectSizeCompact else SET.effectSize
	local subSize = if c then SET.subtitleSizeCompact else SET.subtitleSize
	local column: Frame = Kit.new("Frame", {
		Name = "Text",
		Position = UDim2.fromOffset(textX, 8),
		Size = UDim2.new(1, textW, 1, -16),
		ZIndex = z + 1,
		list = { dir = "V", gap = 0, va = "Center" },
	}, frame)
	local title: TextLabel = Kit.text({
		Name = "Title",
		text = opts.title or "",
		font = "title",
		size = titleSize,
		align = "Left",
		Size = UDim2.new(1, 0, 0, titleSize + 4),
		TextScaled = true,
		LayoutOrder = 1,
		ZIndex = z + 2,
	}, column)
	local titleLimit = Instance.new("UITextSizeConstraint")
	titleLimit.MaxTextSize = titleSize
	titleLimit.MinTextSize = 12
	titleLimit.Parent = title
	local effect: TextLabel = Kit.text({
		Name = "Effect",
		text = opts.effect or "",
		font = "title",
		size = effectSize,
		align = "Left",
		Size = UDim2.new(1, 0, 0, effectSize + 4),
		LayoutOrder = 2,
		ZIndex = z + 2,
		TextColor3 = opts.effectColor or Theme.colors.text,
		Visible = (opts.effect or "") ~= "",
	}, column)
	local subtitle: TextLabel = Kit.text({
		Name = "Subtitle",
		text = opts.subtitle or "",
		size = subSize,
		align = "Left",
		Size = UDim2.new(1, 0, 0, subSize * 2 + 4),
		TextWrapped = true,
		TextScaled = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		LayoutOrder = 3,
		ZIndex = z + 2,
		Visible = (opts.subtitle or "") ~= "",
	}, column)
	local subLimit = Instance.new("UITextSizeConstraint")
	subLimit.MaxTextSize = subSize
	subLimit.MinTextSize = 9
	subLimit.Parent = subtitle

	-- Schild "OP-WERT!" (schräg, oben über den Bildern)
	if opts.sign then
		local sign: Frame = Kit.new("Frame", {
			Name = "Sign",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, textX + 60, 0, 4),
			Size = UDim2.fromOffset(if c then 96 else 120, if c then 24 else 30),
			Rotation = -6,
			BackgroundColor3 = Theme.colors.white,
			BackgroundTransparency = 0,
			ZIndex = z + 5,
			corner = Theme.corner.round,
			stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
			gradient = Theme.buttons.deny,
		}, frame)
		Kit.text({
			Name = "Text",
			text = opts.sign,
			font = "title",
			size = if c then Theme.textSize.body else Theme.textSize.large - 4,
			Size = UDim2.fromScale(1, 1),
			ZIndex = z + 6,
		}, sign)
	end

	local function setState(mode: string, text: string?)
		owned.Visible = mode == "owned" or mode == "free"
		buy.button.Visible = not owned.Visible
		if mode == "owned" then
			ownedLabel.Text = text or SET.ownedText
		elseif mode == "free" then
			ownedLabel.Text = text or "Freigeschaltet"
		elseif mode == "buy" then
			buy.setText(text or opts.buyText or Parts.robux(opts.price))
			buy.setEnabled(true)
		else
			-- pending, locked, timer, off: grauer Knopf mit Text
			buy.setText(text or "–")
			buy.setEnabled(false)
		end
	end

	return {
		frame = frame,
		buy = buy,
		info = info,
		setState = setState,
		setTitle = function(text: string)
			title.Text = text
		end,
		setSubtitle = function(text: string)
			subtitle.Text = text
			subtitle.Visible = text ~= ""
		end,
		setEffect = function(text: string)
			effect.Text = text
			effect.Visible = text ~= ""
		end,
	}
end

---------------------------------------------------------------------------
-- Tafel über den Menüs (Chancen, Ei-Fenster)
---------------------------------------------------------------------------

--- Tafel im Band "dialogs" mit Scroll-Liste. opts: name, title, icon, family ("economy"), size (Vector2),
--- footer = { Candy-Optionen } (onClick bekommt nichts; zum Schliessen sheet.close()), onClose().
--- Rückgabe: { panel, list (ScrollingFrame), close(), isOpen() }. Wird nach dem Schliessen zerstört.
function Parts.sheet(opts: { [string]: any }): any
	local panel = nil
	local closed = false
	local footer = {}
	local sheet: any = {}
	for i, spec in opts.footer or {} do
		local o = table.clone(spec)
		local fn = spec.onClick
		o.onClick = function()
			if fn then
				fn(sheet)
			end
		end
		footer[i] = o
	end
	panel = Kit.panel({
		name = opts.name or "Sheet",
		title = opts.title or "",
		icon = opts.icon,
		family = opts.family or "economy",
		band = "dialogs",
		size = opts.size or Vector2.new(560, 420),
		footer = if #footer > 0 then footer else nil,
		onClose = function()
			if closed then
				return
			end
			closed = true
			task.delay(Theme.anim.closeTime + 0.05, function()
				panel.destroy()
			end)
			if opts.onClose then
				task.spawn(opts.onClose)
			end
		end,
	})
	local list = Kit.scrollList({ parent = panel.body, gap = 4, pad = { l = 6, r = 10, t = 6, b = 6 } })
	local layout = list:FindFirstChildOfClass("UIListLayout")
	if layout then
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	end
	list.BackgroundColor3 = Theme.colors.field
	list.BackgroundTransparency = 0.15
	Kit.new("UICorner", { CornerRadius = UDim.new(0, Theme.corner.field) }, list)
	Kit.new("UIStroke", { Color = Theme.colors.fieldStroke, Thickness = Theme.stroke.field }, list)
	sheet.panel = panel
	sheet.list = list
	sheet.buttons = panel.buttons
	sheet.close = function()
		if panel.isOpen() then
			panel.close()
		end
	end
	sheet.isOpen = function()
		return not closed and panel.isOpen()
	end
	panel.open()
	return sheet
end

--- Textzeile in einer Liste (Höhe nach Inhalt). opts: color, size, title (LuckiestGuy), align.
function Parts.line(parent: Instance, text: string, order: number, opts: { [string]: any }?): TextLabel
	local o = opts or {}
	local label: TextLabel = Kit.text({
		Name = "Line" .. order,
		text = text,
		font = if o.title then "title" else "text",
		size = o.size or Theme.textSize.body,
		align = o.align or "Left",
		color = o.color,
		Size = UDim2.new(1, -4, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		LayoutOrder = order,
	}, parent)
	return label
end

--- Seltenheits-Text einer kleinen Kit.card passt sich der Breite an ("Ungewöhnlich" auf schmalen Karten).
function Parts.fitRarity(card: any, maxSize: number?)
	local face = card and card.button and card.button:FindFirstChild("Face")
	local label = face and face:FindFirstChild("Rarity")
	if label and label:IsA("TextLabel") then
		label.TextScaled = true
		local limit = label:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = maxSize or 13
		limit.MinTextSize = 7
		limit.Parent = label
	end
end

--- Chancen-Tabelle. rows = { { id = Seltenheit, name, values = { Text je Spalte }, highlight? } },
--- columns = { Titel je Spalte }. Rückgabe: nächste LayoutOrder.
function Parts.oddsTable(parent: Instance, rows: { any }, columns: { string }, order: number): number
	local nameW = 0.38
	local colW = (1 - nameW) / math.max(1, #columns)
	local head: Frame = Kit.new("Frame", { Name = "OddsHead" .. order, Size = UDim2.new(1, -4, 0, 22), LayoutOrder = order }, parent)
	Kit.text({
		Name = "Rarity",
		text = "Seltenheit",
		size = Theme.textSize.small,
		align = "Left",
		color = Theme.colors.textDim,
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.new(nameW, -8, 1, 0),
	}, head)
	for i, titleText in columns do
		Kit.text({
			Name = "Col" .. i,
			text = titleText,
			size = Theme.textSize.small,
			align = "Right",
			color = Theme.colors.textDim,
			Position = UDim2.new(nameW + (i - 1) * colW, 0, 0, 0),
			Size = UDim2.new(colW, -8, 1, 0),
		}, head)
	end
	for index, row in rows do
		local style = Theme.rarity(row.id)
		local strip: Frame = Kit.new("Frame", {
			Name = "Odds_" .. tostring(row.id),
			Size = UDim2.new(1, -4, 0, 30),
			LayoutOrder = order + index,
			BackgroundColor3 = Theme.colors.white,
			BackgroundTransparency = 0,
			corner = Theme.corner.field,
			stroke = { color = Theme.colors.outline, thickness = 2 },
		}, parent)
		local pair = Theme.cardColors(row.id)
		Kit.new("UIGradient", { Rotation = 0, Color = ColorSequence.new(pair.top, Theme.colors.field) }, strip)
		local nameLabel: TextLabel = Kit.text({
			Name = "Name",
			text = row.name or style.name,
			font = "title",
			size = Theme.textSize.body + 1,
			align = "Left",
			color = Theme.rarityTextColor(row.id),
			Position = UDim2.fromOffset(10, 0),
			Size = UDim2.new(nameW, -10, 1, 0),
			ZIndex = 2,
		}, strip)
		if row.id == "Secret" then
			Kit.new("UIGradient", { Name = "Rainbow", Color = Theme.rainbowSequence() }, nameLabel)
		end
		for i, value in row.values or {} do
			Kit.text({
				Name = "Value" .. i,
				text = tostring(value),
				font = "number",
				size = Theme.textSize.body,
				align = "Right",
				color = if row.highlight == i then Theme.colors.accent else Theme.colors.text,
				Position = UDim2.new(nameW + (i - 1) * colW, 0, 0, 0),
				Size = UDim2.new(colW, -8, 1, 0),
				ZIndex = 2,
			}, strip)
		end
	end
	return order + #rows + 1
end

return Parts
