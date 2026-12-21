--!nonstrict
--[[
	Windows/Inventory.luau – Inventar (Agent 28; Phase 2 UI im Stil "Sonniges Urzeittal": Agent INVENTAR, 09.12.2026).

	Aufbau nach Referenz 04_Inventar (UIStyle/Kit):
	  Tafel "Inventar" (Familie Sammeln, Rucksack-Icon schräg über dem Rand), rechts "99/100" (rot, wenn voll), X
	  Suchfeld + Tränke + Sortieren (Seltenste / Beste / Level / Neueste) + Filter (Seltenheit, Zeitalter, Varianten,
	  Hybride, Favoriten; roter Punkt = Anzahl aktiver Filter). Die Texte weichen bei Platzmangel den Icons.
	  Raster aus Karten (UIStyle/Screens/Inventar/DinoGrid + DinoCards): Seltenheits-Hintergrund, Aura ab Legendär,
	  Level oben links, Schaden/Leben, Varianten-Abzeichen, grüner Haken = als Pet ausgerüstet, Marken links (Team,
	  Favorit, Schutz, Fossil). Die Spaltenzahl passt sich der Breite an. Nur sichtbare Karten
	  werden gebaut (Ring-Puffer), auf schwachen Handys ohne 3D.
	  Fuss: "Mehr Platz" (blau, Preis in Fossilien), "Beste ausrüsten" (grün, Server wählt), "Verkaufen" (rot).
	Karte antippen: Detail-Tafel (UIStyle/Screens/Inventar/DinoDetail) mit Team, Pet, Favorit, Schutz, Fossil, Verkaufen.

	12.12.2026: "Verkaufen" startet den AUSWAHL-MODUS: Dinos einzeln antippen (grüner Haken), Shift-Klick = Bereich,
	Ctrl-Klick = einzeln, "Alle" = alle sichtbaren. Leiste unten mit Anzahl, Erlös und "Verkaufen (N)" (Bestätigung,
	Warnung bei wertvollen). Derselbe Modus dient zum VERFÜTTERN (Knopf "Füttern" in der Detail-Tafel, Remote
	Inventory.Feed, XP aus Config/Leveling.feed). Filter: Seltenheit und Variante (mit Anzahl), Hybride, Favoriten,
	Zeitalter. Sortierung: Seltenste, Beste (Kampfwert), Level, Neueste. Der Server prüft jede uid.

	Remotes: Inventory.GetInventory/Update/PreviewSell/Sell/SetLocked/SetFavorite/BuySlots, Companion.EquipBest
	(docs/systeme/Inventory.md, Companions.md). Öffnen: ctx.open("Inventory", { select = uid? })
]]

local UIStyle = script.Parent.Parent.Parent.Parent.UIStyle
local NewKit = require(UIStyle.Kit)
local Theme = require(UIStyle.Theme)
local Screens = UIStyle.Screens.Inventar
local DinoCards = require(Screens.DinoCards)
local DinoGrid = require(Screens.DinoGrid)
local DinoDetail = require(Screens.DinoDetail)
local Dialog = require(Screens.Dialog)

-- Offene Werte (Standard, leicht änderbar)
local SETTINGS = {
	--- Wunschgrösse der Tafel (virtuelle Pixel; Panel.fit verkleinert auf kleinen Bildschirmen).
	panelSize = Vector2.new(780, 500), -- 13.12.2026: gleich gross wie der Shop (Wunsch des Nutzers); vorher 1000 × 640
	--- Wunschbreite einer Karte (PC / Handy). Das Raster rundet auf ganze Spalten und füllt die Breite.
	cardWidth = 110,
	cardWidthCompact = 90,
	searchDebounce = 0.2,
	--- Leiste: Erst bei Platzmangel auf reine Symbole umstellen.
	sortWidth = 150,
	filterWidth = 115,
	potionWidth = 128,
	iconButton = 46,
	--- Fuss-Knöpfe (Breite PC / Handy) und Textgrösse auf dem Handy.
	footerWidths = { slots = 220, best = 270, sell = 210 },
	footerWidthsCompact = { slots = 184, best = 226, sell = 176 },
	footerTextCompact = 19,
	--- Filter-Fenster: Grösse einer Marke (PC / Handy).
	chip = Vector2.new(128, 34),
	chipCompact = Vector2.new(116, 32),
	--- Mehrfach-Verkauf: Grösse der Seltenheits-Knöpfe (PC / Handy, 4 pro Reihe).
	bulkChip = Vector2.new(136, 34),
	bulkChipCompact = Vector2.new(128, 30),
	--- Mehrfach-Verkauf: Standard-Seltenheiten, "Je Art den besten behalten" an, Wartezeit bis zur Vorschau.
	bulkDefaultRarities = { "Common", "Uncommon" },
	bulkKeepBest = true,
	bulkPreviewDelay = 0.3,
	--- Falls der Schnappschuss maxSellPerRequest nicht schickt.
	maxSellFallback = 500,
}

-- 12.12.2026: "Zeitalter" entfernt, "Beste" (Kampfwert) dazu. "Seltenste" = Seltenheit, dann Variante.
local SORTS = {
	{ id = "rarity", text = "Rarest" },
	{ id = "best", text = "Best" },
	{ id = "level", text = "Level" },
	{ id = "new", text = "Newest" },
}

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local SharedFolder = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = SharedFolder:WaitForChild("Config")
local VariantsConfig = require(ConfigFolder:WaitForChild("Variants"))
local LevelingConfig = require(ConfigFolder:WaitForChild("Leveling"))
local GameData = require(SharedFolder:WaitForChild("Data"))

-- 12.12.2026: Varianten im Filter, von häufig nach selten (Config/Variants order: Gold 1 … Galaxy 6).
local VARIANT_IDS: { string } = {}
for _, def in VariantsConfig.list do
	if def.id ~= "None" then
		table.insert(VARIANT_IDS, def.id)
	end
end
table.sort(VARIANT_IDS, function(a, b)
	return (VariantsConfig.byId[a].order or 0) < (VariantsConfig.byId[b].order or 0)
end)

--- Kampfwert eines Dinos (Sortierung "Beste"), je uid + Level zwischengespeichert.
local ratingCache: { [string]: number } = {}
local function ratingOf(d): number
	local key = `{d.uid}|{d.level}|{d.variant}|{d.fossilized}|{d.egg}`
	local cached = ratingCache[key]
	if cached then
		return cached
	end
	local ok, value = pcall(GameData.getCombatRating, d.dinoId, d.level, d.variant, d.fossilized == true)
	local rating = if ok and type(value) == "number" then value else 0
	-- 12.12.2026: Ei- und Zeitalter-Bonus (Eggs.statBonusOf) mitrechnen: Faktor^(1/3) auf 3 Werte = Faktor³
	-- 13.12.2026: mit Herkunfts-Ei (GameData.getDinoStatFactor)
	local okFactor, factor = pcall(GameData.getDinoStatFactor or GameData.getStageStatFactor, d.dinoId, d.egg)
	if okFactor and type(factor) == "number" and factor > 0 then
		rating *= factor ^ 3
	end
	ratingCache[key] = rating
	return rating
end

local function ctrlDown(): boolean
	return UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
end
local function shiftDown(): boolean
	return UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
end

local OFF = { top = Theme.colors.fieldStroke, bottom = Theme.colors.field }

return function(ctx)
	local OldKit = ctx.Kit
	local State = ctx.State
	local Remotes = ctx.Remotes

	DinoCards.configure({
		preview3D = function()
			return State.getSetting("preview3D") ~= false
		end,
	})

	local compact = NewKit.isCompact()
	local search = ""
	local rarityFilter: { [string]: boolean } = {}
	local eraFilter: { [string]: boolean } = {}
	local variantFilter: { [string]: boolean } = {} -- 12.12.2026: "None" = Normal, sonst Varianten-ID
	local onlyHybrids, onlyFavorites = false, false
	local sortIndex = 1
	local handle = {}

	local function toast(text: string, kind: string?)
		OldKit.toast(text, kind or "info")
	end

	---------------------------------------------------------------------------
	-- Tafel
	---------------------------------------------------------------------------
	local widths = if compact then SETTINGS.footerWidthsCompact else SETTINGS.footerWidths
	local footerText = if compact then SETTINGS.footerTextCompact else nil
	local buySlots, equipBest, openBulkSell -- unten definiert
	local startFeed, cellState, onCardClick -- 12.12.2026: Auswahl-Modus, unten definiert
	local panel = NewKit.panel({
		name = "Inventory",
		title = "Inventory",
		icon = "inventory",
		family = Theme.menuFamily.Inventory,
		size = SETTINGS.panelSize,
		info = "0/0",
		footer = {
			{
				name = "MoreSpace",
				text = "More Space",
				icon = "slots",
				color = "info",
				size = Vector2.new(widths.slots, Theme.sizes.buttonHeight),
				textSize = footerText,
				pill = { icon = "currency", text = "–" },
				onClick = function()
					buySlots()
				end,
			},
			{
				name = "EquipBest",
				text = "Equip best",
				icon = "check",
				color = "confirm",
				size = Vector2.new(widths.best, Theme.sizes.buttonHeight),
				textSize = footerText,
				onClick = function()
					equipBest()
				end,
			},
			{
				name = "Sell",
				text = "Sell",
				icon = "sell",
				color = "deny",
				size = Vector2.new(widths.sell, Theme.sizes.buttonHeight),
				textSize = footerText,
				onClick = function()
					openBulkSell()
				end,
			},
		},
	})
	local slotsButton = panel.buttons[1]
	local body: Frame = panel.body
	local infoLabel = panel.header:FindFirstChild("Info")
	local capacity = NewKit.new("Frame", {
		Name = "Capacity",
		AnchorPoint = Vector2.new(1, .5),
		Size = UDim2.fromOffset(120, 7),
		BackgroundColor3 = Theme.colors.field,
		BackgroundTransparency = 0,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = 2 },
		ZIndex = 6,
	}, panel.header)
	local capacityFill = NewKit.new("Frame", {
		Name = "Used",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.colors.check,
		BackgroundTransparency = 0,
		corner = Theme.corner.round,
		ZIndex = 7,
	}, capacity)
	local detail = DinoDetail.new(ctx) -- 14.12.2026: Füttern-Knopf entfernt

	---------------------------------------------------------------------------
	-- Liste filtern und sortieren
	---------------------------------------------------------------------------
	local function anySet(set: { [string]: boolean }): boolean
		for _, on in set do
			if on then
				return true
			end
		end
		return false
	end

	local function activeFilters(): number
		local n = 0
		for _, set in { rarityFilter, variantFilter, eraFilter } do
			for _, on in set do
				if on then
					n += 1
				end
			end
		end
		for _, on in { onlyHybrids, onlyFavorites } do
			if on then
				n += 1
			end
		end
		return n
	end

	--- 0 = keine Variante, sonst Seltenheit der Variante (Gold 1 … Galaxy 6, Config/Variants order).
	local function variantRank(d): number
		local def = VariantsConfig.byId[d.variant or "None"]
		return if def ~= nil and def.id ~= "None" then math.max(def.order or 1, 1) else 0
	end

	local function buildList(): { any }
		local result = {}
		local useRarity = anySet(rarityFilter)
		local useEra = anySet(eraFilter)
		local useVariant = anySet(variantFilter)
		local needle = string.lower(search)
		for _, dino in State.getDinos() do
			local ok = true
			if needle ~= "" and not string.find(string.lower(DinoCards.name(dino)), needle, 1, true) then
				ok = false
			end
			if ok and useRarity and not rarityFilter[dino.rarity] then
				ok = false
			end
			if ok and useEra and not eraFilter[DinoCards.era(dino) or ""] then
				ok = false
			end
			if ok and useVariant and not variantFilter[dino.variant or "None"] then
				ok = false
			end
			if ok and onlyHybrids and not DinoCards.isHybrid(dino) then
				ok = false
			end
			if ok and onlyFavorites and not dino.favorite then
				ok = false
			end
			if ok then
				table.insert(result, dino)
			end
		end
		local sort = SORTS[sortIndex].id
		table.sort(result, function(a, b)
			local ra, rb = a.rarityOrder or 0, b.rarityOrder or 0
			local la, lb = a.level or 1, b.level or 1
			if sort == "level" then
				if la ~= lb then
					return la > lb
				end
			elseif sort == "best" then
				local pa, pb = ratingOf(a), ratingOf(b)
				if pa ~= pb then
					return pa > pb
				end
			elseif sort == "new" then
				local oa, ob = a.obtainedAt or 0, b.obtainedAt or 0
				if oa ~= ob then
					return oa > ob
				end
			end
			if ra ~= rb then
				return ra > rb
			end
			local va, vb = variantRank(a), variantRank(b)
			if va ~= vb then
				return va > vb
			end
			if la ~= lb then
				return la > lb
			end
			return tostring(a.uid) < tostring(b.uid)
		end)
		return result
	end

	---------------------------------------------------------------------------
	-- Leiste: Suche, Sortieren, Filter
	---------------------------------------------------------------------------
	local grid
	local refreshList
	local sortCandy, filterCandy
	local barH = SETTINGS.iconButton
	local gapS = 12
	local iconOnly = false

	local function onSearch(text: string)
		search = text
		task.delay(SETTINGS.searchDebounce, function()
			if search == text then
				refreshList()
			end
		end)
	end

	local function cycleSort()
		sortIndex = sortIndex % #SORTS + 1
		if not iconOnly then
			sortCandy.setText(SORTS[sortIndex].text)
		else
			toast(`Sorted by {SORTS[sortIndex].text}`, "info")
		end
		refreshList()
		grid.scrollToTop()
	end

	local togglePopover -- unten
	-- Shop-Neubau 18.12.2026: "Tränke" (Vorrat + aktive Tränke), Fenster MenuController/PotionBag
	local function openPotions()
		local ok, err = pcall(function()
			require(script.Parent.Parent:WaitForChild("PotionBag") :: ModuleScript).open(ctx)
		end)
		if not ok then
			warn(`[Inventar] Tränke: {err}`)
		end
	end
	-- 21.12.2026: Kartenrahmen aus Shop-Paketen, Fenster MenuController/FrameBag
	local function openFrames()
		local ok, err = pcall(function()
			require(script.Parent.Parent:WaitForChild("FrameBag") :: ModuleScript).open(ctx)
		end)
		if not ok then
			warn(`[Inventar] Rahmen: {err}`)
		end
	end
	local bar = NewKit.new("Frame", {
		Name = "Toolbar",
		Size = UDim2.new(1, 0, 0, barH),
		ZIndex = 7,
	}, body)
	local searchBox = NewKit.search({
		parent = bar,
		height = barH - 4,
		position = UDim2.fromOffset(0, 2),
		placeholder = "Search dino …",
		onChanged = onSearch,
	})
	local function tool(name: string, icon: string?, color: string, onClick: () -> ())
		return NewKit.button({
			parent = bar,
			name = name,
			icon = icon,
			color = color,
			size = Vector2.new(barH, barH),
			anchor = Vector2.new(1, 0),
			textSize = 19,
			onClick = onClick,
		})
	end
	local potionCandy = tool("Potions", "luckPotion", "confirm", openPotions)
	sortCandy = tool("Sort", "sort", "info", cycleSort)
	filterCandy = tool("Filter", nil, "amber", function()
		togglePopover()
	end)
	local frameCandy = tool("Frames", nil, "deny", openFrames)
	do -- Symbol: kleine Karte mit Goldrahmen und Stein
		local mini = NewKit.new("Frame", {
			Name = "MiniFrame",
			Size = UDim2.fromOffset(17, 22),
			LayoutOrder = 1,
			ZIndex = frameCandy.label.ZIndex,
			BackgroundColor3 = Color3.fromRGB(70, 26, 92),
			BackgroundTransparency = 0,
			corner = 3,
			stroke = { color = Color3.fromRGB(255, 214, 90), thickness = 3 },
		}, frameCandy.label.Parent)
		NewKit.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(7, 7),
			Rotation = 45,
			BackgroundColor3 = Theme.colors.white,
			BackgroundTransparency = 0,
			ZIndex = mini.ZIndex + 1,
		}, mini)
	end
	-- Gleiches Filtersymbol auf allen Geräten, unabhängig vom Emoji-Zeichensatz.
	local funnel = NewKit.new("Frame", {
		Name = "Funnel",
		Size = UDim2.fromOffset(24, 22),
		LayoutOrder = 1,
		ZIndex = filterCandy.label.ZIndex,
	}, filterCandy.label.Parent)
	for i, width in { 22, 15, 8 } do
		NewKit.new("Frame", {
			AnchorPoint = Vector2.new(.5, .5),
			Position = UDim2.new(.5, 0, .5, (i - 2) * 7),
			Size = UDim2.fromOffset(width, 4),
			BackgroundColor3 = Theme.colors.white,
			BackgroundTransparency = 0,
			corner = 2,
			ZIndex = funnel.ZIndex,
			stroke = { color = Theme.colors.outline, thickness = 1.5 },
		}, funnel)
	end
	local function fitToolbar(width: number)
		iconOnly = width < SETTINGS.potionWidth + SETTINGS.sortWidth + SETTINGS.filterWidth + barH + 4 * gapS + 205
		local right = 0
		local function place(control, fullWidth: number, label: string)
			local w = if iconOnly then barH else fullWidth
			control.button.Size = UDim2.fromOffset(w, barH)
			control.button.Position = UDim2.new(1, -right, 0, 0)
			control.setText(if iconOnly then "" else label)
			right += w + gapS
		end
		place(filterCandy, SETTINGS.filterWidth, "Filter")
		place(sortCandy, SETTINGS.sortWidth, SORTS[sortIndex].text)
		place(potionCandy, SETTINGS.potionWidth, "Potions")
		place(frameCandy, barH, "")
		searchBox.frame.Size = UDim2.new(1, -right, 0, barH - 4)
		searchBox.box.PlaceholderText = if width - right < 200 then "Search …" else "Search dino …"
	end

	---------------------------------------------------------------------------
	-- Raster
	---------------------------------------------------------------------------
	local fieldTop = barH + 10
	local field: Frame = NewKit.new("Frame", {
		Name = "Field",
		Position = UDim2.fromOffset(0, fieldTop),
		Size = UDim2.new(1, 0, 1, -fieldTop),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		gradient = { top = Theme.colors.field, bottom = Theme.colors.fieldStroke },
		corner = Theme.corner.field,
		stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
	}, body)
	grid = DinoGrid.new({
		parent = field,
		position = UDim2.fromOffset(2, 2),
		size = UDim2.new(1, -4, 1, -4),
		targetWidth = function()
			return if panel.compact() then SETTINGS.cardWidthCompact else SETTINGS.cardWidth
		end,
		gap = 14,
		pad = 10,
		emptyText = "No dinos found.",
		makeCell = function(parent)
			return DinoCards.cell({
				parent = parent,
				onClick = function(dino)
					onCardClick(dino)
				end,
				state = function(dino)
					return cellState(dino)
				end,
			})
		end,
	})
	grid.frame.ScrollBarImageColor3 = Theme.families.collect.top
	DinoCards.onLowPerformance(function()
		grid.setItems(grid.getItems(), true)
	end)

	---------------------------------------------------------------------------
	-- Filter-Fenster
	---------------------------------------------------------------------------
	local chipSize = if compact then SETTINGS.chipCompact else SETTINGS.chip
	local popW = 36 + 4 * chipSize.X + 3 * 12
	local catcher: TextButton = NewKit.new("TextButton", {
		Name = "PopoverCatcher",
		Text = "",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 19,
		Visible = false,
		textStroke = false,
	}, panel.shell)
	local popover: ScrollingFrame = NewKit.new("ScrollingFrame", {
		Name = "FilterPopover",
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = Theme.colors.panelBottom,
		BackgroundTransparency = 0,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 6,
		ZIndex = 20,
		Visible = false,
		corner = Theme.corner.field,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
		list = { dir = "V", gap = 10 },
		pad = { l = 12, r = 12, t = 10, b = 12 },
	}, panel.shell)
	-- Schmale Fenster: Chips umbrechen lassen und die Fussleiste als Gruppe skalieren.
	local footer = panel.footer
	local fit = Instance.new("UIScale")
	fit.Parent = footer
	local wanted = widths.slots + widths.best + widths.sell + 2 * Theme.spacing.m + 12
	footer.Size = UDim2.fromOffset(wanted, Theme.sizes.buttonHeight)
	local function fitControls(size: Vector2)
		-- Unter dem ersten Knopf ragt zusätzlich die Preismarke heraus.
		panel.holder.Position = UDim2.new(.5, 0, .5, -14)
		fit.Scale = math.clamp((size.X - 24) / wanted, .1, 1)
		local pad = if panel.compact() then Theme.spacing.s else Theme.spacing.m
		fitToolbar(size.X - 2 * pad - 4)
		if infoLabel and infoLabel:IsA("TextLabel") then
			local x = infoLabel.Position.X
			infoLabel.Position = UDim2.new(x.Scale, x.Offset, .5, -5)
			capacity.Position = UDim2.new(x.Scale, x.Offset, .5, if panel.compact() then 12 else 15)
			capacity.Size = UDim2.fromOffset(math.min(120, math.floor(size.X * .24)), 7)
		end
		local top = (if panel.compact() then Theme.sizes.headerHeightCompact else Theme.sizes.headerHeight) + Theme.spacing.m + fieldTop
		local free = size.Y - top - Theme.sizes.buttonHeight * (1 - Theme.sizes.footerOverhang) - 16
		popover.Position = UDim2.new(1, -14, 0, top)
		popover.Size = UDim2.fromOffset(math.min(popW, size.X - 28), math.max(42, math.min(340, free)))
	end
	fitControls(panel.size())
	panel.onResize(fitControls)
	local chips: { any } = {}

	local function section(text: string, order: number)
		NewKit.text({
			Name = "Section",
			text = text,
			font = "title",
			size = Theme.textSize.small + 1,
			color = Theme.families.collect.top,
			align = "Left",
			Size = UDim2.new(1, 0, 0, 18),
			LayoutOrder = order,
			ZIndex = 21,
		}, popover)
	end
	local function chipRow(order: number): Frame
		return NewKit.new("Frame", {
			Name = "Row",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = order,
			ZIndex = 21,
			grid = { cell = chipSize, gap = 12 },
		}, popover)
	end
	-- 12.12.2026: Marken zeigen die Anzahl passender Dinos ("Gold 3"), damit man sieht, was es gibt.
	local counts: { [string]: number } = {}
	local function chip(
		parent: Instance,
		text: string,
		colorOn: any,
		order: number,
		get: () -> boolean,
		toggle: () -> (),
		countKey: string?
	)
		local function label(): string
			if countKey == nil then
				return text
			end
			return `{text} {counts[countKey] or 0}`
		end
		local candy
		candy = NewKit.button({
			parent = parent,
			text = label(),
			color = if get() then colorOn else OFF,
			size = chipSize,
			textSize = Theme.textSize.small + 1,
			layoutOrder = order,
			zIndex = 22,
			onClick = function()
				toggle()
				candy.setColor(if get() then colorOn else OFF)
				filterCandy.setBadge(activeFilters())
				refreshList()
				grid.scrollToTop()
			end,
		})
		local caption = candy.label
		caption.AutomaticSize = Enum.AutomaticSize.None
		caption.Size = UDim2.new(1, -2, 1, -4)
		caption.TextScaled = true
		NewKit.new("UITextSizeConstraint", { MaxTextSize = Theme.textSize.small + 1 }, caption)
		table.insert(chips, function()
			candy.setColor(if get() then colorOn else OFF)
			candy.setText(label())
		end)
	end

	local function updateCounts()
		table.clear(counts)
		for _, d in State.getDinos() do
			local r = "r:" .. tostring(d.rarity)
			local v = "v:" .. tostring(d.variant or "None")
			counts[r] = (counts[r] or 0) + 1
			counts[v] = (counts[v] or 0) + 1
			if DinoCards.isHybrid(d) then
				counts.hybrid = (counts.hybrid or 0) + 1
			end
			if d.favorite then
				counts.favorite = (counts.favorite or 0) + 1
			end
		end
		for _, update in chips do
			update()
		end
	end

	-- 12.12.2026: Seltenheit und Variante je von selten nach häufig (seltenste oben links), Zeitalter am Schluss.
	section("Rarity", 1)
	local rarityRow = chipRow(2)
	for i = #Theme.rarityOrder, 1, -1 do
		local id = Theme.rarityOrder[i]
		chip(rarityRow, Theme.rarity(id).name, NewKit.tabColors(id), #Theme.rarityOrder - i + 1, function()
			return rarityFilter[id] == true
		end, function()
			rarityFilter[id] = not rarityFilter[id]
		end, "r:" .. id)
	end
	section("Variant", 3)
	local variantRow = chipRow(4)
	for i = #VARIANT_IDS, 1, -1 do
		local id = VARIANT_IDS[i]
		local style = Theme.variant(id)
		local colors = if style then { top = style.tint, bottom = style.color } else Theme.buttons.robux
		local name = if style then `{style.symbol} {style.name}` else id
		chip(variantRow, name, colors, #VARIANT_IDS - i + 1, function()
			return variantFilter[id] == true
		end, function()
			variantFilter[id] = not variantFilter[id]
		end, "v:" .. id)
	end
	chip(variantRow, "Normal", Theme.buttons.inactive, #VARIANT_IDS + 1, function()
		return variantFilter.None == true
	end, function()
		variantFilter.None = not variantFilter.None
	end, "v:None")
	section("Eigenschaften", 5)
	local onlyRow = chipRow(6)
	chip(onlyRow, "Hybrids", Theme.buttons.info, 1, function()
		return onlyHybrids
	end, function()
		onlyHybrids = not onlyHybrids
	end, "hybrid")
	chip(onlyRow, "Favoriten", Theme.buttons.amber, 2, function()
		return onlyFavorites
	end, function()
		onlyFavorites = not onlyFavorites
	end, "favorite")
	section("Zeitalter", 7)
	local eraRow = chipRow(8)
	for i, era in DinoCards.ERAS do
		chip(eraRow, era, Theme.buttons.amber, i, function()
			return eraFilter[era] == true
		end, function()
			eraFilter[era] = not eraFilter[era]
		end)
	end
	NewKit.button({
		parent = onlyRow,
		text = "Clear",
		icon = "close",
		color = "deny",
		size = chipSize,
		textSize = Theme.textSize.small + 1,
		layoutOrder = 3,
		zIndex = 22,
		onClick = function()
			table.clear(rarityFilter)
			table.clear(eraFilter)
			table.clear(variantFilter)
			onlyHybrids, onlyFavorites = false, false
			for _, update in chips do
				update()
			end
			filterCandy.setBadge(0)
			refreshList()
			grid.scrollToTop()
		end,
	})

	togglePopover = function(force: boolean?)
		local show = if force ~= nil then force else not popover.Visible
		popover.Visible = show
		catcher.Visible = show
	end
	catcher.Activated:Connect(function()
		togglePopover(false)
	end)

	---------------------------------------------------------------------------
	-- Kopf und Fuss aktualisieren
	---------------------------------------------------------------------------
	local function setPillText(text: string)
		local pill = slotsButton.button:FindFirstChild("Pill")
		local price = pill and pill:FindFirstChild("Price")
		if price and price:IsA("TextLabel") then
			price.Text = text
		end
	end

	local function slotUpgrade(): any
		local inventory = State.get("inventory")
		return if type(inventory) == "table" then inventory.slotUpgrade else nil
	end

	local function updateHeader()
		local inventory = State.get("inventory")
		if type(inventory) ~= "table" then
			return
		end
		local used = tonumber(inventory.used) or #State.getDinos()
		local slots = tonumber(inventory.slots) or 0
		panel.setInfo(`{NewKit.integer(used)} / {NewKit.integer(slots)}`)
		capacity.Visible = slots > 0
		capacityFill.Size = UDim2.fromScale(math.clamp(used / math.max(1, slots), 0, 1), 1)
		capacityFill.BackgroundColor3 = if inventory.full == true then Theme.colors.badge else Theme.buttons.confirm.top
		if infoLabel and infoLabel:IsA("TextLabel") then
			infoLabel.TextColor3 = if inventory.full == true then Theme.colors.badge else Theme.colors.text
		end
		local up = slotUpgrade()
		if type(up) ~= "table" or up.enabled ~= true then
			slotsButton.setText("More Space")
			setPillText("–")
			slotsButton.setColor("inactive")
		elseif up.maxed == true or up.nextPrice == nil then
			slotsButton.setText("Voll")
			setPillText("MAX")
			slotsButton.setColor("inactive")
		else
			slotsButton.setText("More Space")
			setPillText(NewKit.integer(up.nextPrice))
			slotsButton.setColor("info")
		end
	end

	refreshList = function(keepScroll: boolean?)
		grid.setEmptyText(if #State.getDinos() == 0 then "Open an egg for your first dino!" else "No matching dinos found.")
		grid.setItems(buildList(), keepScroll)
		updateHeader()
		updateCounts()
		if handle.pruneSelection then
			handle.pruneSelection()
		end
	end

	---------------------------------------------------------------------------
	-- Fuss-Knöpfe
	---------------------------------------------------------------------------
	buySlots = function()
		local up = slotUpgrade()
		if type(up) ~= "table" or up.enabled ~= true then
			toast("There is no more space available right now.", "info")
			return
		end
		if up.maxed == true or up.nextPrice == nil then
			toast("You already bought all slots.", "info")
			return
		end
		local have, name = State.getCurrency()
		local currencyName = up.currencyName or name
		if up.canAfford == false then
			toast(`You don't have enough {currencyName}: {NewKit.integer(up.nextPrice)} needed, you have {NewKit.integer(have)}.`, "warning")
			return
		end
		Dialog.open({
			name = "BuySlots",
			title = "MORE SPACE",
			icon = "slots",
			family = "collect",
			lines = {
				`+{NewKit.integer(up.nextSlots or 0)} slots for {NewKit.integer(up.nextPrice)} {currencyName}?`,
				{ text = `You have {NewKit.integer(have)} {currencyName}.`, color = Theme.colors.textDim },
			},
			yes = { text = "Buy", color = "confirm", icon = "check", sound = "buy" },
			no = { text = "Cancel", color = "deny" },
			onYes = function()
				local ok, result = Remotes.invoke("Inventory", "BuySlots")
				if ok and type(result) == "table" and result.ok == true then
					toast(result.message or "More space bought!", "success")
				else
					local text = if ok and type(result) == "table" then result.message else nil
					toast(text or "That didn't work.", "warning")
				end
				State.refreshInventory()
			end,
		})
	end

	local equipping = false
	equipBest = function()
		if equipping then
			return
		end
		equipping = true
		task.spawn(function()
			local ok, success, code, text = Remotes.invoke("Companion", "EquipBest")
			equipping = false
			if ok and success == true then
				NewKit.sound("claim")
				local fallback = if code == "same"
					then "Your best dinos are already equipped."
					else "Your best dinos are equipped!"
				toast(if type(text) == "string" and text ~= "" then text else fallback, "success")
				task.spawn(State.refreshCompanions)
				State.refreshInventory()
			else
				toast(if type(text) == "string" and text ~= "" then text else "That's not possible right now.", "warning")
			end
		end)
	end

	---------------------------------------------------------------------------
	-- Auswahl-Modus (12.12.2026): Verkaufen und Verfüttern
	---------------------------------------------------------------------------
	-- mode = nil (normal) | "sell" | "feed". Im Auswahl-Modus:
	--   Klick oder Ctrl-Klick   Dino an/aus (grüne Fläche mit Haken oben rechts)
	--   Shift-Klick             alle Dinos zwischen dem zuletzt angeklickten und diesem dazu (Ctrl+Shift genauso)
	--   "Alle"                  alle sichtbaren (Filter gelten), die weg dürfen
	-- Ausserhalb: Ctrl- oder Shift-Klick auf eine Karte startet den Verkaufs-Modus mit diesem Dino.
	-- Geschützte Dinos (Team, Pet, Park, Favorit, gesperrt, Handel) sind dunkel mit Schloss und nicht wählbar.
	-- Füttern: Knopf "Füttern" in der Detail-Tafel; der gefütterte Dino ist mit 🍖 markiert.
	local mode: string? = nil
	local feedTarget: string? = nil
	local selected: { [string]: boolean } = {}
	local anchorUid: string? = nil
	local selBarH = if compact then 50 else 60
	local DinoInfo = ctx.DinoInfo

	local function maxPerRequest(): number
		local inventory = State.get("inventory")
		return (if type(inventory) == "table" then tonumber(inventory.maxSellPerRequest) else nil) or SETTINGS.maxSellFallback
	end

	--- nil = darf gewählt werden, sonst Grund.
	local function blockOf(d): string?
		if mode == "feed" and d.uid == feedTarget then
			return "target"
		end
		if d.sellable == false then
			return d.blockReason or "locked"
		end
		return nil
	end

	local function selectedList(): { any }
		local list = {}
		for uid in selected do
			local d = State.getDino(uid)
			if d ~= nil and blockOf(d) == nil then
				table.insert(list, d)
			end
		end
		return list
	end

	-- Im Auswahlmodus bleibt das Raster stehen. Der Platz der Fussleiste
	-- reicht auch im Querformat für die Auswahl und die drei Aktionen.
	local selectBar: Frame = NewKit.new("Frame", {
		Name = "SelectBar",
		AnchorPoint = Vector2.new(.5, .5),
		Position = footer.Position,
		Size = UDim2.fromOffset(wanted, selBarH),
		BackgroundColor3 = Theme.colors.panelBottom,
		BackgroundTransparency = 0,
		Visible = false,
		ZIndex = 8,
		corner = Theme.corner.field,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
	}, panel.holder)
	local selectionScale = Instance.new("UIScale")
	selectionScale.Parent = selectBar
	local function fitSelection()
		selectBar.Position = footer.Position
		selectionScale.Scale = fit.Scale
	end
	fitSelection()
	panel.onResize(fitSelection)
	local widthsBar = if compact then { all = 84, cancel = 108, go = 174 } else { all = 94, cancel = 128, go = 205 }
	local buttonH = selBarH - 14
	local infoLabel2: TextLabel = NewKit.text({
		Name = "Info",
		text = "",
		font = "title",
		size = if compact then Theme.textSize.body else Theme.textSize.large - 2,
		align = "Left",
		Position = UDim2.new(0, 12, 0, if compact then 4 else 6),
		Size = UDim2.new(1, -(widthsBar.all + widthsBar.cancel + widthsBar.go + 54), 0, if compact then 24 else 28),
		TextScaled = true,
		ZIndex = 9,
	}, selectBar)
	NewKit.text({
		Name = "Hint",
		text = if compact
			then "Tap to select"
			else "Click to select  ·  Shift for ranges",
		size = Theme.textSize.small,
		color = Theme.colors.textDim,
		align = "Left",
		Position = UDim2.new(0, 12, 1, if compact then -20 else -24),
		Size = UDim2.new(1, -(widthsBar.all + widthsBar.cancel + widthsBar.go + 54), 0, 18),
		TextScaled = true,
		ZIndex = 9,
	}, selectBar)

	local updateBar, setMode -- unten
	local goButton = NewKit.button({
		parent = selectBar,
		name = "Go",
		text = "Sell",
		icon = "sell",
		color = "deny",
		size = Vector2.new(widthsBar.go, buttonH),
		textSize = if compact then Theme.textSize.small + 2 else Theme.textSize.body + 1,
		anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -8, 0.5, 0),
		zIndex = 9,
		onClick = function()
			if mode == "sell" then
				handle.confirmSell()
			elseif mode == "feed" then
				handle.confirmFeed()
			end
		end,
	})
	NewKit.button({
		parent = selectBar,
		name = "Cancel",
		text = "Cancel",
		color = "inactive",
		size = Vector2.new(widthsBar.cancel, buttonH),
		textSize = if compact then Theme.textSize.small + 1 else Theme.textSize.body,
		anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -(22 + widthsBar.go), 0.5, 0),
		zIndex = 9,
		onClick = function()
			setMode(nil)
		end,
	})
	NewKit.button({
		parent = selectBar,
		name = "All",
		text = "All",
		icon = "check",
		color = "info",
		size = Vector2.new(widthsBar.all, buttonH),
		textSize = if compact then Theme.textSize.small + 1 else Theme.textSize.body,
		anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -(36 + widthsBar.go + widthsBar.cancel), 0.5, 0),
		zIndex = 9,
		onClick = function()
			-- alle sichtbaren wählen; sind schon alle gewählt: keine
			local items = grid.getItems()
			local all = true
			for _, d in items do
				if blockOf(d) == nil and not selected[d.uid] then
					all = false
					break
				end
			end
			for _, d in items do
				if blockOf(d) == nil then
					selected[d.uid] = if all then nil else true
				end
			end
			grid.refreshStates()
			updateBar()
		end,
	})

	updateBar = function()
		if mode == nil then
			return
		end
		local list = selectedList()
		local n = #list
		if mode == "sell" then
			local total = 0
			for _, d in list do
				total += tonumber(d.sellPrice) or 0
			end
			infoLabel2.Text = if n == 0
				then "Choose dinos to sell"
				else `{NewKit.integer(n)} selected  ·  {require(game:GetService("ReplicatedStorage").Shared.Config.UiIcons).emoji.coins} +{NewKit.integer(total)}`
			goButton.setText(if n > 0 then `Sell ({n})` else "Sell")
		else
			local target = if feedTarget then State.getDino(feedTarget) else nil
			local name = if target then DinoCards.name(target) else "?"
			local xp = 0
			for _, d in list do
				xp += LevelingConfig.feedXp(d.rarity, d.variant, DinoCards.isHybrid(d), d.level, d.xp)
			end
			infoLabel2.Text = if n == 0
				then `🍖 Choose food for {name}`
				else `🍖 {NewKit.integer(n)} for {name}  ·  +{NewKit.integer(xp)} XP`
			goButton.setText(if n > 0 then `Feed ({n})` else "Feed")
		end
		goButton.setEnabled(n > 0)
	end

	setMode = function(newMode: string?, target: string?)
		mode = newMode
		feedTarget = if newMode == "feed" then target else nil
		table.clear(selected)
		anchorUid = nil
		togglePopover(false)
		selectBar.Visible = mode ~= nil
		footer.Visible = mode == nil
		if mode == "feed" then
			goButton.setColor("confirm")
		else
			goButton.setColor("deny")
		end
		grid.refreshStates()
		updateBar()
	end

	--- Zustand einer Karte im Auswahl-Modus (DinoCards.cell opts.state).
	cellState = function(d)
		if mode == nil then
			return nil
		end
		if selected[d.uid] then
			return { selected = true }
		end
		local reason = blockOf(d)
		if reason == "target" then
			return { dimmed = true, dimIcon = "🍖" }
		elseif reason ~= nil then
			return { dimmed = true, dimIcon = "lock" }
		end
		return nil
	end

	--- Klick auf eine Karte (normal: Detail; Auswahl-Modus: wählen).
	onCardClick = function(dino)
		local d = State.getDino(dino.uid) or dino
		if mode == nil then
			if not (ctrlDown() or shiftDown()) then
				detail.show(d)
				return
			end
			setMode("sell")
		end
		local reason = blockOf(d)
		if reason ~= nil then
			if reason ~= "target" then
				local sentence = if DinoInfo and DinoInfo.blockSentence
					then DinoInfo.blockSentence(DinoCards.name(d), reason)
					else "This dino is protected."
				toast(sentence, "warning")
			end
			return
		end
		if shiftDown() and anchorUid ~= nil and anchorUid ~= d.uid then
			local items = grid.getItems()
			local from, to
			for i, item in items do
				if item.uid == anchorUid then
					from = i
				end
				if item.uid == d.uid then
					to = i
				end
			end
			if from and to then
				for i = math.min(from, to), math.max(from, to) do
					local item = items[i]
					if blockOf(item) == nil then
						selected[item.uid] = true
					end
				end
			else
				selected[d.uid] = true
			end
		else
			selected[d.uid] = if selected[d.uid] then nil else true
		end
		anchorUid = d.uid
		grid.refreshStates()
		updateBar()
	end

	--- Dinos, die eine Warnung verdienen (Varianten, Hybride, ab Legendär, Level über 1).
	local function valuableCount(list: { any }): number
		local n = 0
		for _, d in list do
			local rank = table.find(Theme.rarityOrder, d.rarity) or 1
			if variantRank(d) > 0 or DinoCards.isHybrid(d) or d.fossilized or rank >= 5 then
				n += 1
			end
		end
		return n
	end

	handle.confirmSell = function()
		local list = selectedList()
		if #list == 0 then
			return
		end
		local total = 0
		local uids = {}
		for _, d in list do
			total += tonumber(d.sellPrice) or 0
			table.insert(uids, d.uid)
		end
		local lines: { any } = {
			if total > 0
				then `Sell {NewKit.integer(#uids)} dinos for {require(game:GetService("ReplicatedStorage").Shared.Config.UiIcons).emoji.coins} {NewKit.integer(total)}?`
				else `Release {NewKit.integer(#uids)} dinos? (space only, no coins)`,
		}
		local valuable = valuableCount(list)
		if valuable > 0 then
			table.insert(lines, {
				text = `Careful: {valuable} valuable ones included (variant, hybrid, fossil or Legendary and up).`,
				color = Theme.colors.badge,
			})
		end
		Dialog.open({
			name = "SellSelected",
			title = "SELL",
			icon = "sell",
			family = "progress",
			lines = lines,
			yes = { text = "Sell", color = "deny", icon = "sell", sound = "sell" },
			no = { text = "Cancel", color = "info" },
			onYes = function()
				local max = maxPerRequest()
				for first = 1, #uids, max do
					local chunk = {}
					for i = first, math.min(first + max - 1, #uids) do
						table.insert(chunk, uids[i])
					end
					Remotes.fire("Inventory", "Sell", chunk)
				end
				setMode(nil)
			end,
		})
	end

	handle.confirmFeed = function()
		local target = if feedTarget then State.getDino(feedTarget) else nil
		if target == nil then
			toast("The dino you wanted to feed is gone.", "warning")
			setMode(nil)
			return
		end
		local list = selectedList()
		if #list == 0 then
			return
		end
		if #list > maxPerRequest() then
			toast(`At most {maxPerRequest()} dinos at once.`, "warning")
			return
		end
		local xp = 0
		local uids = {}
		for _, d in list do
			xp += LevelingConfig.feedXp(d.rarity, d.variant, DinoCards.isHybrid(d), d.level, d.xp)
			table.insert(uids, d.uid)
		end
		local name = DinoCards.name(target)
		local lines: { any } = {
			`Feed {NewKit.integer(#uids)} dinos to {name}?`,
			{ text = `+{NewKit.integer(xp)} XP for {name}. The dinos you feed will be gone.`, color = Theme.colors.textDim },
		}
		local valuable = valuableCount(list)
		if valuable > 0 then
			table.insert(lines, {
				text = `Careful: {valuable} valuable ones included (variant, hybrid, fossil or Legendary and up).`,
				color = Theme.colors.badge,
			})
		end
		local targetUid = feedTarget
		Dialog.open({
			name = "FeedSelected",
			title = "FEED",
			icon = "🍖",
			family = "collect",
			lines = lines,
			yes = { text = "Feed", color = "confirm", icon = "check", sound = "claim" },
			no = { text = "Cancel", color = "info" },
			onYes = function()
				setMode(nil)
				task.spawn(function()
					local ok, result = Remotes.invoke("Inventory", "Feed", targetUid, uids)
					if not ok then
						toast("Feeding didn't work. Try again.", "warning")
					elseif type(result) == "table" and result.ok == true then
						NewKit.sound("claim")
					end
					State.refreshInventory()
				end)
			end,
		})
	end

	startFeed = function(dino)
		detail.close()
		setMode("feed", dino.uid)
	end

	openBulkSell = function()
		setMode(if mode == "sell" then nil else "sell")
	end

	--- Nach einem Inventar-Update: verschwundene Dinos aus der Auswahl, Ziel weg = Modus aus.
	handle.pruneSelection = function()
		if mode == nil then
			return
		end
		if mode == "feed" and (feedTarget == nil or State.getDino(feedTarget) == nil) then
			setMode(nil)
			return
		end
		for uid in table.clone(selected) do
			if State.getDino(uid) == nil then
				selected[uid] = nil
			end
		end
		grid.refreshStates()
		updateBar()
	end

	---------------------------------------------------------------------------
	-- Zustand
	---------------------------------------------------------------------------
	State.on("inventory", function()
		if panel.isOpen() then
			refreshList(true)
			detail.refresh()
		end
	end)
	State.on("team", function()
		if panel.isOpen() then
			grid.refreshStates()
			detail.refresh()
		end
	end)

	handle.open = function(args)
		togglePopover(false)
		panel.open()
		refreshList()
		task.spawn(State.refreshInventory)
		DinoCards.measure()
		if args and type(args.select) == "string" then
			local dino = State.getDino(args.select)
			if dino then
				detail.show(dino)
			end
		end
	end
	handle.close = function()
		setMode(nil)
		togglePopover(false)
		detail.close()
		panel.close()
	end
	handle.isOpen = panel.isOpen
	return handle
end
