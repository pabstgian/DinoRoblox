--!nonstrict
--[[
	Windows/Inventory.luau – Inventar (Agent 28; Phase 2 UI im Stil "Sonniges Urzeittal": Agent INVENTAR, 09.12.2026).

	Aufbau nach Referenz 04_Inventar (UIStyle/Kit):
	  Tafel "Inventar" (Familie Sammeln, Rucksack-Icon schräg über dem Rand), rechts "99/100" (rot, wenn voll), X
	  Suchfeld + Sortieren (Seltenheit / Level / Zeitalter / Neueste) + Filter (Seltenheit, Zeitalter, Varianten,
	  Hybride, Favoriten; roter Punkt = Anzahl aktiver Filter). Auf dem Handy liegt diese Leiste in der Kopfleiste
	  (nur Icons), damit das Raster mehr Höhe hat.
	  Raster aus Karten (UIStyle/Screens/Inventar/DinoGrid + DinoCards): Seltenheits-Hintergrund, Aura ab Legendär,
	  Level oben links, Schaden/Leben, Varianten-Abzeichen, grüner Haken = als Pet ausgerüstet, Marken links (Team,
	  Favorit, Schutz, Fossil). Karten wachsen mit dem Fenster (PC 5 Spalten wie die Referenz). Nur sichtbare Karten
	  werden gebaut (Ring-Puffer), auf schwachen Handys ohne 3D.
	  Fuss: "Mehr Platz" (blau, Preis in Fossilien), "Beste ausrüsten" (grün, Server wählt), "Verkaufen" (rot).
	Karte antippen: Detail-Tafel (UIStyle/Screens/Inventar/DinoDetail) mit Team, Pet, Favorit, Schutz, Fossil, Verkaufen.

	"Verkaufen" (mehrere): Seltenheiten wählen, "Je Art den besten behalten" (Standard an). Der Client wählt die uids
	aus dem Schnappschuss (nur verkaufbare, ohne Varianten, Hybride, Fossile), der Server prüft jede (Inventory.Sell,
	alles oder nichts). Der alte Filter keepLeveled ("Level über 1 behalten") ist ersetzt: Seit dem Rebirth-Umbau fallen
	alle Dinos beim Rebirth auf Level 1, das Level sagt also nichts mehr über den Wert. "Je Art den besten behalten"
	schützt stattdessen das beste Exemplar jeder Art (Lexikon, Labor-Zutaten, Team-Kandidaten).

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
	panelSize = Vector2.new(1000, 640),
	--- Wunschbreite einer Karte (PC / Handy). Das Raster rundet auf ganze Spalten und füllt die Breite.
	cardWidth = 172,
	cardWidthCompact = 100,
	searchDebounce = 0.2,
	--- Leiste: Breite Sortieren / Filter (PC), Handy: quadratische Icon-Knöpfe.
	sortWidth = 176,
	filterWidth = 132,
	iconButton = 40,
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

local SORTS = {
	{ id = "rarity", text = "Seltenheit" },
	{ id = "level", text = "Level" },
	{ id = "era", text = "Zeitalter" },
	{ id = "new", text = "Neueste" },
}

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
	local onlyVariants, onlyHybrids, onlyFavorites = false, false, false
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
	local panel = NewKit.panel({
		name = "Inventory",
		title = "Inventar",
		icon = "inventory",
		family = Theme.menuFamily.Inventory,
		size = SETTINGS.panelSize,
		info = "0/0",
		infoIcon = "inventory",
		footer = {
			{
				name = "MoreSpace",
				text = "Mehr Platz",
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
				text = "Beste ausrüsten",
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
				text = "Verkaufen",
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
	local detail = DinoDetail.new(ctx)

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
		for _, set in { rarityFilter, eraFilter } do
			for _, on in set do
				if on then
					n += 1
				end
			end
		end
		for _, on in { onlyVariants, onlyHybrids, onlyFavorites } do
			if on then
				n += 1
			end
		end
		return n
	end

	local function variantRank(d): number
		return if (d.variant or "None") ~= "None" then 1 else 0
	end

	local function buildList(): { any }
		local result = {}
		local useRarity = anySet(rarityFilter)
		local useEra = anySet(eraFilter)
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
			if ok and onlyVariants and variantRank(dino) == 0 then
				ok = false
			end
			if ok and onlyHybrids and not dino.isHybrid then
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
			elseif sort == "era" then
				local ea, eb = DinoCards.eraOrder(a), DinoCards.eraOrder(b)
				if ea ~= eb then
					return ea < eb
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
	local barH = if compact then Theme.sizes.searchHeightCompact else Theme.sizes.searchHeight
	local lip = Theme.candy.lipHeight
	local gapS = Theme.spacing.s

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
		if not compact then
			sortCandy.setText(SORTS[sortIndex].text)
		else
			toast(`Sortiert nach {SORTS[sortIndex].text}`, "info")
		end
		refreshList()
		grid.scrollToTop()
	end

	local togglePopover -- unten
	if compact then
		-- Handy: Leiste in der Kopfleiste (zwischen Titel und "99/100"), nur Icons
		local bar: Frame = NewKit.new("Frame", {
			Name = "Toolbar",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 196, 0.5, 0),
			Size = UDim2.new(1, -196 - 168, 0, SETTINGS.iconButton),
			ZIndex = 7,
		}, panel.header)
		local w = SETTINGS.iconButton
		NewKit.search({
			parent = bar,
			height = barH,
			size = UDim2.new(1, -2 * (w + 6), 0, barH),
			position = UDim2.new(0, 0, 0.5, -barH / 2),
			placeholder = "Suchen ...",
			onChanged = onSearch,
		})
		sortCandy = NewKit.button({
			parent = bar,
			name = "Sort",
			icon = "sort",
			color = "info",
			size = Vector2.new(w, w),
			anchor = Vector2.new(1, 0.5),
			position = UDim2.new(1, -(w + 6), 0.5, 0),
			onClick = cycleSort,
		})
		filterCandy = NewKit.button({
			parent = bar,
			name = "Filter",
			icon = "🔽",
			color = "amber",
			size = Vector2.new(w, w),
			anchor = Vector2.new(1, 0.5),
			position = UDim2.new(1, 0, 0.5, 0),
			onClick = function()
				togglePopover()
			end,
		})
	else
		NewKit.search({
			parent = body,
			height = barH,
			size = UDim2.new(1, -(SETTINGS.sortWidth + SETTINGS.filterWidth + 2 * gapS), 0, barH),
			placeholder = "Suchen ...",
			onChanged = onSearch,
		})
		sortCandy = NewKit.button({
			parent = body,
			name = "Sort",
			text = SORTS[1].text,
			icon = "sort",
			color = "info",
			size = Vector2.new(SETTINGS.sortWidth, barH + lip),
			anchor = Vector2.new(1, 0),
			position = UDim2.new(1, -(SETTINGS.filterWidth + gapS), 0, -2),
			textSize = Theme.textSize.body,
			onClick = cycleSort,
		})
		filterCandy = NewKit.button({
			parent = body,
			name = "Filter",
			text = "Filter",
			icon = "🔽",
			color = "amber",
			size = Vector2.new(SETTINGS.filterWidth, barH + lip),
			anchor = Vector2.new(1, 0),
			position = UDim2.new(1, 0, 0, -2),
			textSize = Theme.textSize.body,
			onClick = function()
				togglePopover()
			end,
		})
	end

	---------------------------------------------------------------------------
	-- Raster
	---------------------------------------------------------------------------
	local fieldTop = if compact then 0 else barH + gapS
	local field: Frame = NewKit.new("Frame", {
		Name = "Field",
		Position = UDim2.fromOffset(0, fieldTop),
		Size = UDim2.new(1, 0, 1, -fieldTop),
		BackgroundColor3 = Theme.colors.field,
		BackgroundTransparency = 0.15,
		corner = Theme.corner.field,
		stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
	}, body)
	grid = DinoGrid.new({
		parent = field,
		position = UDim2.fromOffset(2, 2),
		size = UDim2.new(1, -4, 1, -4),
		targetWidth = if compact then SETTINGS.cardWidthCompact else SETTINGS.cardWidth,
		pad = gapS + 2,
		emptyText = "Keine Dinos gefunden.",
		makeCell = function(parent)
			return DinoCards.cell({
				parent = parent,
				onClick = function(dino)
					detail.show(State.getDino(dino.uid) or dino)
				end,
			})
		end,
	})
	DinoCards.onLowPerformance(function()
		grid.setItems(grid.getItems(), true)
	end)

	---------------------------------------------------------------------------
	-- Filter-Fenster
	---------------------------------------------------------------------------
	local chipSize = if compact then SETTINGS.chipCompact else SETTINGS.chip
	local popW = 24 + 4 * chipSize.X + 3 * 6
	local popTop = if compact
		then Theme.sizes.headerHeightCompact + 4
		else Theme.sizes.headerHeight + Theme.spacing.m + barH + 6
	-- endet über den Fuss-Knöpfen (die liegen über der Tafel)
	local popH =
		math.min(250, panel.size().Y - popTop - 12 - Theme.sizes.buttonHeight * (1 - Theme.sizes.footerOverhang))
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
		Position = UDim2.new(1, -14, 0, popTop),
		Size = UDim2.fromOffset(popW, popH),
		BackgroundColor3 = Theme.colors.panelBottom,
		BackgroundTransparency = 0,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 6,
		ZIndex = 20,
		Visible = false,
		corner = Theme.corner.field,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
		list = { dir = "V", gap = 6 },
		pad = { l = 12, r = 12, t = 10, b = 12 },
	}, panel.shell)
	local chips: { any } = {}

	local function section(text: string, order: number)
		NewKit.text({
			Name = "Section",
			text = text,
			font = "title",
			size = Theme.textSize.small + 1,
			color = Theme.colors.textDim,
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
			grid = { cell = chipSize, gap = 6 },
		}, popover)
	end
	local function chip(parent: Instance, text: string, colorOn: any, order: number, get: () -> boolean, toggle: () -> ())
		local candy
		candy = NewKit.button({
			parent = parent,
			text = text,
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
		table.insert(chips, function()
			candy.setColor(if get() then colorOn else OFF)
		end)
	end

	section("Seltenheit", 1)
	local rarityRow = chipRow(2)
	for i, id in Theme.rarityOrder do
		chip(rarityRow, Theme.rarity(id).name, NewKit.tabColors(id), i, function()
			return rarityFilter[id] == true
		end, function()
			rarityFilter[id] = not rarityFilter[id]
		end)
	end
	section("Zeitalter", 3)
	local eraRow = chipRow(4)
	for i, era in DinoCards.ERAS do
		chip(eraRow, era, Theme.buttons.amber, i, function()
			return eraFilter[era] == true
		end, function()
			eraFilter[era] = not eraFilter[era]
		end)
	end
	section("Nur", 5)
	local onlyRow = chipRow(6)
	chip(onlyRow, "✨ Varianten", Theme.buttons.robux, 1, function()
		return onlyVariants
	end, function()
		onlyVariants = not onlyVariants
	end)
	chip(onlyRow, "🧬 Hybride", Theme.buttons.info, 2, function()
		return onlyHybrids
	end, function()
		onlyHybrids = not onlyHybrids
	end)
	chip(onlyRow, "⭐ Favoriten", Theme.buttons.amber, 3, function()
		return onlyFavorites
	end, function()
		onlyFavorites = not onlyFavorites
	end)
	NewKit.button({
		parent = onlyRow,
		text = "Alle",
		icon = "close",
		color = "deny",
		size = chipSize,
		textSize = Theme.textSize.small + 1,
		layoutOrder = 4,
		zIndex = 22,
		onClick = function()
			table.clear(rarityFilter)
			table.clear(eraFilter)
			onlyVariants, onlyHybrids, onlyFavorites = false, false, false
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
		panel.setInfo(`{NewKit.integer(used)}/{NewKit.integer(slots)}`)
		if infoLabel and infoLabel:IsA("TextLabel") then
			infoLabel.TextColor3 = if inventory.full == true then Theme.colors.badge else Theme.colors.text
		end
		local up = slotUpgrade()
		if type(up) ~= "table" or up.enabled ~= true then
			slotsButton.setText("Mehr Platz")
			setPillText("–")
			slotsButton.setColor("inactive")
		elseif up.maxed == true or up.nextPrice == nil then
			slotsButton.setText("Voll")
			setPillText("MAX")
			slotsButton.setColor("inactive")
		else
			slotsButton.setText("Mehr Platz")
			setPillText(NewKit.integer(up.nextPrice))
			slotsButton.setColor("info")
		end
	end

	refreshList = function(keepScroll: boolean?)
		grid.setItems(buildList(), keepScroll)
		updateHeader()
		grid.setEmptyText(if #State.getDinos() == 0 then "Noch keine Dinos. Öffne Eier!" else "Keine Dinos gefunden.")
	end

	---------------------------------------------------------------------------
	-- Fuss-Knöpfe
	---------------------------------------------------------------------------
	buySlots = function()
		local up = slotUpgrade()
		if type(up) ~= "table" or up.enabled ~= true then
			toast("Mehr Platz gibt es gerade nicht.", "info")
			return
		end
		if up.maxed == true or up.nextPrice == nil then
			toast("Du hast schon alle Plätze gekauft.", "info")
			return
		end
		local have, name = State.getCurrency()
		local currencyName = up.currencyName or name
		if up.canAfford == false then
			toast(`Dir fehlen {currencyName}: {NewKit.integer(up.nextPrice)} nötig, du hast {NewKit.integer(have)}.`, "warning")
			return
		end
		Dialog.open({
			name = "BuySlots",
			title = "MEHR PLATZ",
			icon = "slots",
			family = "collect",
			lines = {
				`+{NewKit.integer(up.nextSlots or 0)} Plätze für {NewKit.integer(up.nextPrice)} {currencyName}?`,
				{ text = `Du hast {NewKit.integer(have)} {currencyName}.`, color = Theme.colors.textDim },
			},
			yes = { text = "Kaufen", color = "confirm", icon = "check", sound = "buy" },
			no = { text = "Abbrechen", color = "deny" },
			onYes = function()
				local ok, result = Remotes.invoke("Inventory", "BuySlots")
				if ok and type(result) == "table" and result.ok == true then
					toast(result.message or "Mehr Platz gekauft!", "success")
				else
					local text = if ok and type(result) == "table" then result.message else nil
					toast(text or "Das hat nicht geklappt.", "warning")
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
					then "Deine besten Dinos sind schon ausgerüstet."
					else "Deine besten Dinos sind ausgerüstet!"
				toast(if type(text) == "string" and text ~= "" then text else fallback, "success")
				task.spawn(State.refreshCompanions)
				State.refreshInventory()
			else
				toast(if type(text) == "string" and text ~= "" then text else "Das geht gerade nicht.", "warning")
			end
		end)
	end

	--- Wert eines Exemplars innerhalb seiner Art (Variante, Fossil, Level).
	local function keepScore(d): number
		return variantRank(d) * 100000 + (if d.fossilized then 50000 else 0) + (d.level or 1) * 10 + (if d.favorite then 5 else 0)
	end

	--- uids für den Mehrfach-Verkauf (nur Anzeige-Auswahl; der Server prüft jede uid).
	local function bulkCandidates(chosen: { [string]: boolean }, keepBest: boolean): { string }
		local dinos = State.getDinos()
		local best: { [string]: any } = {}
		if keepBest then
			for _, d in dinos do
				local b = best[d.dinoId]
				if b == nil or keepScore(d) > keepScore(b) then
					best[d.dinoId] = d
				end
			end
		end
		local pool = {}
		for _, d in dinos do
			if
				chosen[d.rarity]
				and d.sellable ~= false
				and variantRank(d) == 0
				and not d.isHybrid
				and not d.fossilized
				and not (keepBest and best[d.dinoId] == d)
			then
				table.insert(pool, d)
			end
		end
		table.sort(pool, function(a, b)
			if (a.rarityOrder or 0) ~= (b.rarityOrder or 0) then
				return (a.rarityOrder or 0) < (b.rarityOrder or 0)
			end
			if (a.level or 1) ~= (b.level or 1) then
				return (a.level or 1) < (b.level or 1)
			end
			return tostring(a.uid) < tostring(b.uid)
		end)
		local inventory = State.get("inventory")
		local max = (if type(inventory) == "table" then tonumber(inventory.maxSellPerRequest) else nil)
			or SETTINGS.maxSellFallback
		local uids = {}
		for i = 1, math.min(#pool, max) do
			table.insert(uids, pool[i].uid)
		end
		return uids
	end

	openBulkSell = function()
		togglePopover(false)
		local chosen: { [string]: boolean } = {}
		for _, id in SETTINGS.bulkDefaultRarities do
			chosen[id] = true
		end
		local keepBest = SETTINGS.bulkKeepBest
		local uids: { string } = {}
		local token = 0
		local previewLabel: TextLabel
		local dialog
		-- Masse (PC / Handy): Seltenheits-Knöpfe 4 pro Reihe, "Je Art ..." darunter, Vorschau unten
		local bulkChip = if compact then SETTINGS.bulkChipCompact else SETTINGS.bulkChip
		local rowsH = 2 * bulkChip.Y + 6
		local keepGap = if compact then 6 else 8
		local keepH = if compact then 36 else 40
		local previewH = if compact then 26 else 30
		local bulkLines: { any } = if compact
			then {
				{ text = "Sicher: Varianten, Hybride, Fossile, Team, Pets, Park, Favoriten, Gesperrte.", color = Theme.colors.textDim },
			}
			else {
				"Wähle die Seltenheiten, die weg dürfen.",
				{
					text = "Sicher bleiben: Varianten, Hybride, Fossile, Team, Pets, Park, Favoriten, Gesperrte.",
					color = Theme.colors.textDim,
					size = Theme.textSize.small + 1,
				},
			}

		local function query()
			token += 1
			local mine = token
			uids = bulkCandidates(chosen, keepBest)
			dialog.setYesEnabled(false)
			if #uids == 0 then
				previewLabel.Text = "Keine passenden Dinos."
				return
			end
			previewLabel.Text = `{NewKit.integer(#uids)} Dinos ...`
			task.delay(SETTINGS.bulkPreviewDelay, function()
				if mine ~= token or not dialog.isOpen() then
					return
				end
				local ok, preview = Remotes.invoke("Inventory", "PreviewSell", "uids", uids)
				if mine ~= token or not dialog.isOpen() then
					return
				end
				if ok and type(preview) == "table" and (tonumber(preview.count) or 0) > 0 then
					local count = tonumber(preview.count) or 0
					local total = tonumber(preview.total) or 0
					previewLabel.Text = if total > 0
						then `{NewKit.integer(count)} Dinos  →  💰 +{NewKit.integer(total)}`
						else `{NewKit.integer(count)} Dinos (nur Platz, keine Münzen)`
					dialog.setYesEnabled(count == #uids)
					if count ~= #uids then
						previewLabel.Text ..= "  · Liste veraltet, bitte kurz warten"
						task.spawn(State.refreshInventory)
					end
				elseif ok and type(preview) == "table" then
					previewLabel.Text = "Keine passenden Dinos."
				else
					previewLabel.Text = "Die Vorschau ist gerade nicht möglich."
				end
			end)
		end

		dialog = Dialog.open({
			name = "BulkSell",
			title = "VERKAUFEN",
			icon = "sell",
			family = "progress",
			width = 600,
			lines = bulkLines,
			textSize = if compact then Theme.textSize.small else nil,
			height = rowsH + keepGap + keepH + (if compact then 4 else 8) + previewH,
			yes = { text = "Verkaufen", color = "deny", icon = "sell", sound = "sell", enabled = false },
			no = { text = "Abbrechen", color = "info" },
			onYes = function()
				if #uids > 0 then
					Remotes.fire("Inventory", "Sell", uids)
				end
			end,
			build = function(area)
				local rows: Frame = NewKit.new("Frame", {
					Name = "Rarities",
					Size = UDim2.new(1, 0, 0, rowsH),
					grid = { cell = bulkChip, gap = 6, ha = "Center" },
				}, area)
				for i, id in Theme.rarityOrder do
					local candy
					local colors = NewKit.tabColors(id)
					candy = NewKit.button({
						parent = rows,
						text = Theme.rarity(id).name,
						color = if chosen[id] then colors else OFF,
						size = bulkChip,
						textSize = if compact then Theme.textSize.small - 1 else Theme.textSize.small,
						layoutOrder = i,
						onClick = function()
							chosen[id] = not chosen[id]
							candy.setColor(if chosen[id] then colors else OFF)
							query()
						end,
					})
				end
				local keepCandy
				keepCandy = NewKit.button({
					parent = area,
					name = "KeepBest",
					text = "Je Art den besten behalten",
					color = if keepBest then "confirm" else OFF,
					size = Vector2.new(if compact then 300 else 340, keepH),
					textSize = Theme.textSize.small + 2,
					anchor = Vector2.new(0.5, 0),
					position = UDim2.new(0.5, 0, 0, rowsH + keepGap),
					onClick = function()
						keepBest = not keepBest
						keepCandy.setColor(if keepBest then "confirm" else OFF)
						keepCandy.setText(if keepBest then "✔ Je Art den besten behalten" else "Je Art den besten behalten")
						query()
					end,
				})
				if keepBest then
					keepCandy.setText("✔ Je Art den besten behalten")
				end
				previewLabel = NewKit.text({
					Name = "Preview",
					text = "",
					font = "title",
					size = if compact then Theme.textSize.body + 1 else Theme.textSize.large - 2,
					color = Theme.colors.coins,
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, 0),
					Size = UDim2.new(1, 0, 0, previewH),
				}, area)
			end,
		})
		query()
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
		togglePopover(false)
		detail.close()
		panel.close()
	end
	handle.isOpen = panel.isOpen
	return handle
end
