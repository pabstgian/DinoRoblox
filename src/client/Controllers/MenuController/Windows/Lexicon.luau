--!nonstrict
--[[
	Windows/Lexicon.luau – Dino-Lexikon (Agent 28).

	Sammelbuch aller Dinos und Hybride mit je 7 Varianten. Nicht gefundene Einträge zeigen nur die
	Silhouette, "???", die Nummer und das Zeitalter (keine Seltenheit, keine Werte, keine Eltern; docs/systeme/Lexicon.md).
	Gefundene Einträge zeigen Modell, Name, Seltenheit, Werte, Fakt, Hybrid-Eltern und die gefundenen Varianten.

	Remotes: Lexicon.GetCatalog (einmal), Lexicon.GetCollection (Masken als buffer, 1 Byte je Eintrag), Lexicon.NewEntry.
	Die Nummer (`#001`) ist `index`; die ID des Eintrags wird NIE angezeigt (nur für die Silhouette gebraucht).
	Öffnen: ctx.open("Lexicon", { category = "Jura"? })
	UI-Stil-Runde 08.12.2026: Fenster-Symbol, Prozent-Pille oben rechts, Reiter mit Symbol, Detail mit Wert-Chips.
	Eier statt Packs 09.12.2026 (Katalog-Format 3, LexiconService/Catalog.luau): Arten ohne Ei (`entry.retired`, stehen
	am Ende des Katalogs; zurzeit keine, Eggs.retiredDinos ist leer) zeigt die Liste nur, wenn sie gefunden sind. Hinweis für
	nicht entdeckte Einträge nennt die Eier statt der Portale.
]]

local SETTINGS = {
	searchWidth = 180,
	--- Wiederholung, falls der Server die Anfrage wegen Tempolimit mit nil beantwortet (Sekunden).
	retrySeconds = { 2.5, 5, 10 },
	detailWidth = 600,
	detailHeight = 600,
	variantTileWidth = 74,
}

return function(ctx)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local State = ctx.State
	local Remotes = ctx.Remotes
	local Util = ctx.Util
	local CardGrid = ctx.CardGrid
	local DinoInfo = ctx.DinoInfo
	local Data = ctx.Config.Data
	local HybridsConfig = ctx.Config.Hybrids
	local VariantsConfig = ctx.Config.Variants

	local compact = Kit.isCompact()

	local catalog = nil
	local masks: { [number]: number } = {}
	local progress = nil
	local loading = false
	local currentCategory = "all"
	local onlyFound, onlyMissing = false, false
	local search = ""
	local grid = nil
	local tabs = nil
	local progressBar = nil
	local progressLabel = nil
	local detailWindow = nil
	local detail = nil -- { viewport, nameLabel, ... }

	local tabsHolder = nil
	local percentPill = nil

	local win = Kit.window({
		title = "Lexikon",
		icon = "lexicon",
		name = "Lexicon",
		onClose = function()
			if detailWindow then
				detailWindow.close()
			end
		end,
	})
	local handle = {}

	---------------------------------------------------------------------------
	-- Daten laden und dekodieren
	---------------------------------------------------------------------------
	local function variantCount(): number
		return if catalog and catalog.variants then #catalog.variants else 7
	end

	-- STUDIO-TEST: `buffer` über RemoteFunction (laut Roblox unterstützt, hier nie in Studio gelaufen); Tabelle als Ersatz.
	local function decodeMasks(raw, entryCount: number)
		local result: { [number]: number } = {}
		if typeof(raw) == "buffer" then
			local length = buffer.len(raw)
			for index = 1, entryCount do
				if index - 1 < length then
					result[index] = buffer.readu8(raw, index - 1)
				else
					result[index] = 0
				end
			end
		elseif type(raw) == "table" then
			for index = 1, entryCount do
				result[index] = tonumber(raw[index]) or 0
			end
		end
		return result
	end

	local function entryFound(index: number): boolean
		return (masks[index] or 0) ~= 0
	end

	--- Varianten-Plätze eines Eintrags: Hybride haben nur einen (None), siehe Katalog-Feld `slots`.
	local function entryVariantCount(index: number): number
		local entry = catalog and catalog.entries and catalog.entries[index]
		if entry and entry.slots == 1 then
			return 1
		end
		return variantCount()
	end

	local function foundVariants(index: number): number
		local mask = masks[index] or 0
		local count = 0
		for k = 1, entryVariantCount(index) do
			if bit32.btest(mask, bit32.lshift(1, k - 1)) then
				count += 1
			end
		end
		return count
	end

	local function categoryName(id: string?): string
		if catalog and catalog.categories then
			for _, category in catalog.categories do
				if category.id == id then
					return category.displayName or category.id
				end
			end
		end
		return id or ""
	end

	local function numberText(index: number): string
		return string.format("#%03d", index)
	end

	---------------------------------------------------------------------------
	-- Liste
	---------------------------------------------------------------------------
	local function entryRarity(entry): string?
		return Data.getRarity(entry.id)
	end

	local function buildItems(): { any }
		local items = {}
		if catalog == nil then
			return items
		end
		local needle = string.lower(search)
		for index, entry in catalog.entries do
			local found = entryFound(index)
			local pass = currentCategory == "all" or entry.category == currentCategory
			-- Eier 09.12.2026: Ruheständler (keine Art mehr in einem Ei) nur zeigen, wenn gefunden
			if pass and entry.retired == true and not found then
				pass = false
			end
			if pass and onlyFound and not found then
				pass = false
			end
			if pass and onlyMissing and found then
				pass = false
			end
			if pass and needle ~= "" then
				-- Suche nur in Namen gefundener Einträge (nicht gefundene bleiben geheim).
				if not found or not string.find(string.lower(Kit.dinoName(entry.id)), needle, 1, true) then
					pass = false
				end
			end
			if pass then
				table.insert(items, {
					uid = `{entry.id}|{if found then "1" else "0"}`,
					dinoId = entry.id,
					rarity = if found then entryRarity(entry) else nil,
					variant = "None",
					level = nil,
					entry = entry,
					index = index,
					found = found,
				})
			end
		end
		return items
	end

	local function updateProgress()
		if progressBar == nil then
			return
		end
		local total = progress and progress.total
		if total then
			progressBar.set(math.clamp((total.found or 0) / math.max(total.total or 1, 1), 0, 1), `{Kit.fmt.int(total.found or 0)} / {Kit.fmt.int(total.total or 0)} Varianten`)
			progressLabel.Text = `{Theme.emoji("lexicon")} {total.entriesFound or 0} / {total.entries or 0} Einträge entdeckt`
			if percentPill then
				percentPill.setText(`{tostring(total.percent or 0)} %`)
			end
		end
	end

	local function refreshList(keepPage: boolean?)
		if grid then
			grid.setItems(buildItems(), keepPage)
		end
		updateProgress()
	end

	---------------------------------------------------------------------------
	-- Detail
	---------------------------------------------------------------------------
	local function ensureDetail()
		if detailWindow ~= nil then
			return
		end
		detailWindow = Kit.window({
			title = "Eintrag",
			name = "LexiconDetail",
			layer = "overlay",
			width = SETTINGS.detailWidth,
			height = SETTINGS.detailHeight,
		})
		local scroll = Kit.new("ScrollingFrame", {
			Name = "DetailScroll",
			Size = UDim2.fromScale(1, 1),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			pad = { r = 6 },
			list = { dir = "V", gap = 8 },
		}, detailWindow.content)
		local previewFrame = Kit.new("Frame", {
			Name = "Preview",
			Size = UDim2.new(1, 0, 0, if compact then 150 else 210),
			LayoutOrder = 1,
			BackgroundColor3 = Theme.colors.panelDark,
			BackgroundTransparency = 0,
			corner = Theme.corner.m,
			stroke = { color = Theme.colors.stroke, thickness = Theme.strokeWidth.card },
			ClipsDescendants = true,
		}, scroll)
		local viewport = Kit.dinoViewport({
			parent = previewFrame,
			spin = true,
			priority = true,
			detail = if Kit.isMobile() then "low" else "full",
			fit = 0.95,
		})
		local info = Kit.new("Frame", {
			Name = "Info",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 2,
			list = { dir = "V", gap = 6 },
		}, scroll)
		detail = { scroll = scroll, viewport = viewport, previewFrame = previewFrame, info = info }
	end

	local function showDetail(item)
		ensureDetail()
		local entry = item.entry
		local index = item.index
		local found = item.found
		local info = detail.info
		Kit.clear(info)
		local order = 0
		local function nextOrder()
			order += 1
			return order
		end

		local previewStroke = detail.previewFrame:FindFirstChildOfClass("UIStroke")
		if not found then
			detailWindow.setTitle("Unbekanntes Tier")
			detail.viewport.setDino(entry.id, "None", true)
			if previewStroke then
				previewStroke.Color = Theme.colors.stroke
			end
			Kit.label({
				parent = info,
				text = "???",
				textSize = Theme.textSize.title,
				title = true,
				align = "Center",
				layoutOrder = nextOrder(),
			})
			Kit.label({
				parent = info,
				text = `{numberText(index)}   |   {categoryName(entry.category)}`,
				color = Theme.colors.textDim,
				layoutOrder = nextOrder(),
			})
			Kit.label({
				parent = info,
				text = "Noch nicht entdeckt. Öffne Eier im Shop, erschaffe Hybride im DNA-Labor oder tausche mit anderen Spielern.",
				color = Theme.colors.textDim,
				layoutOrder = nextOrder(),
			})
			detailWindow.open()
			return
		end

		local rarity = entryRarity(entry) or "Common"
		local name = Kit.dinoName(entry.id)
		local mask = masks[index] or 0
		local variants = if catalog.variants then catalog.variants else { "None" }
		if entry.slots == 1 then
			-- Hybrid: nur der eine Platz (Variante None).
			variants = { variants[1] or "None" }
		end
		local shownVariant = "None"
		if not bit32.btest(mask, 1) then
			for k, variantId in variants do
				if bit32.btest(mask, bit32.lshift(1, k - 1)) then
					shownVariant = variantId
					break
				end
			end
		end

		detailWindow.setTitle(name)
		detail.viewport.setDino(entry.id, shownVariant, false)
		if previewStroke then
			previewStroke.Color = Theme.rarityColor(rarity)
		end
		local nameLabel = Kit.label({
			parent = info,
			text = name,
			textSize = Theme.textSize.title,
			title = true,
			align = "Center",
			color = Theme.rarityColor(rarity),
			outline = { color = Theme.colors.outline },
			layoutOrder = nextOrder(),
		})
		if Theme.isRainbowRarity(rarity) then
			Kit.rainbow(nameLabel, "TextColor3")
		end
		local pills = Kit.new("Frame", {
			Size = UDim2.new(1, 0, 0, 22),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = nextOrder(),
			list = { dir = "H", gap = 5, wrap = true, ha = "Center" },
		}, info)
		local rarityPill = Kit.pill(pills, Theme.rarityName(rarity), Theme.rarityColor(rarity))
		if Theme.isRainbowRarity(rarity) then
			Kit.rainbow(rarityPill, "BackgroundColor3")
		end
		Kit.pill(pills, numberText(index), Theme.colors.panelLight, Theme.colors.text)
		Kit.pill(pills, categoryName(entry.category), Theme.colors.panelLight, Theme.colors.text)
		if entry.kind == "Hybrid" then
			Kit.pill(pills, `{Theme.emoji("dna")} Hybrid`, Theme.colors.info)
		end

		local dinoInfo = DinoInfo.get({ dinoId = entry.id, level = 1, variant = "None", fossilized = false })
		if dinoInfo.stats then
			-- Werte als Chips (Symbol + Zahl), wie im Dino-Panel
			Kit.label({
				parent = info,
				text = "Werte auf Lv 1",
				textSize = Theme.textSize.small,
				color = Theme.colors.textDim,
				align = "Center",
				layoutOrder = nextOrder(),
			})
			ctx.DinoPanel.statChips(ctx, info, dinoInfo.stats, nextOrder())
		end
		if dinoInfo.special and dinoInfo.special.name then
			Kit.label({
				parent = info,
				text = `{DinoInfo.statIcons.special} {dinoInfo.special.name}: {dinoInfo.special.description or ""}`,
				textSize = Theme.textSize.small + 1,
				color = Theme.statColor("special"),
				layoutOrder = nextOrder(),
			})
		end
		if dinoInfo.passive and dinoInfo.passive.description then
			Kit.label({
				parent = info,
				text = `{Theme.emoji("luck")} Passiv: {dinoInfo.passive.description}`,
				textSize = Theme.textSize.small + 1,
				color = Theme.colors.luck,
				layoutOrder = nextOrder(),
			})
		end
		local hybridDef = HybridsConfig.byId[entry.id]
		if hybridDef and hybridDef.parents then
			local names = {}
			for _, parentId in hybridDef.parents do
				table.insert(names, Kit.dinoName(parentId))
			end
			Kit.label({
				parent = info,
				text = `{Theme.emoji("dna")} Entsteht aus: {table.concat(names, " + ")}`,
				textSize = Theme.textSize.small + 1,
				color = Theme.colors.text,
				layoutOrder = nextOrder(),
			})
		end
		if dinoInfo.fact then
			Kit.label({
				parent = info,
				text = dinoInfo.fact,
				textSize = Theme.textSize.small,
				color = Theme.colors.textDim,
				layoutOrder = nextOrder(),
			})
		end

		-- Varianten
		Kit.label({
			parent = info,
			text = `Varianten  {foundVariants(index)} / {#variants}`,
			title = true,
			textSize = Theme.textSize.large,
			layoutOrder = nextOrder(),
		})
		local row = Kit.new("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = nextOrder(),
			list = { dir = "H", gap = 6, wrap = true },
		}, info)
		for k, variantId in variants do
			local have = bit32.btest(mask, bit32.lshift(1, k - 1))
			local def = VariantsConfig.byId[variantId]
			local tile = Kit.new("TextButton", {
				Name = "Variant_" .. variantId,
				Size = UDim2.fromOffset(SETTINGS.variantTileWidth, 40),
				LayoutOrder = k,
				BackgroundColor3 = if have then Theme.colors.panelLight else Theme.colors.silhouetteBg,
				BackgroundTransparency = if have then 0 else 0.3,
				Text = if have then (if def then def.displayName else variantId) else "?",
				TextSize = Theme.textSize.small,
				Font = Theme.font.bold,
				TextColor3 = if have then Theme.variantTextColor(variantId) else Theme.colors.textDim,
				corner = Theme.corner.s + 2,
				stroke = { color = if have then Theme.variantTextColor(variantId) else Theme.colors.stroke, thickness = 1.5 },
			}, row)
			if have then
				if variantId == "Rainbow" then
					Kit.rainbow(tile, "TextColor3")
				end
				tile.Activated:Connect(function()
					detail.viewport.setDino(entry.id, variantId, false)
				end)
			end
		end
		detailWindow.open()
	end

	---------------------------------------------------------------------------
	-- Laden
	---------------------------------------------------------------------------
	local function applyCollection(response)
		if type(response) ~= "table" then
			return false
		end
		if catalog then
			masks = decodeMasks(response.masks, #catalog.entries)
		end
		if type(response.progress) == "table" then
			progress = response.progress
		end
		return true
	end

	--- Symbol im Reiter: Hybride 🧬, Zeitalter (Portale) 🦕.
	local function categoryIcon(id: string): string
		return if id == "Hybrids" then "dna" else "🦕"
	end

	local function rebuildTabs()
		if tabs == nil or tabsHolder == nil or catalog == nil then
			return
		end
		-- Reiter ersetzen: alter Frame weg, neuer mit den Kategorien des Katalogs
		tabs.frame:Destroy()
		local items = { { id = "all", text = "Alle", icon = "lexicon" } }
		for _, category in catalog.categories or {} do
			table.insert(items, { id = category.id, text = category.displayName or category.id, icon = categoryIcon(category.id) })
		end
		tabs = Kit.tabs({
			parent = tabsHolder,
			items = items,
			selected = currentCategory,
			layoutOrder = 1,
			onSelect = function(id)
				currentCategory = id
				refreshList()
			end,
		})
	end

	local function load(attempt: number)
		if loading then
			return
		end
		loading = true
		task.spawn(function()
			if catalog == nil then
				local ok, response = Remotes.invoke("Lexicon", "GetCatalog")
				if ok and type(response) == "table" and type(response.entries) == "table" then
					catalog = response
					rebuildTabs()
				end
			end
			if catalog ~= nil then
				local ok, response = Remotes.invoke("Lexicon", "GetCollection")
				if ok and applyCollection(response) then
					loading = false
					refreshList()
					return
				end
			end
			loading = false
			local delay = SETTINGS.retrySeconds[attempt]
			if delay and win.isOpen() then
				task.delay(delay, function()
					if win.isOpen() and (catalog == nil or progress == nil) then
						load(attempt + 1)
					end
				end)
			elseif win.isOpen() then
				Kit.toast("Das Lexikon konnte nicht geladen werden. Bitte öffne es später noch einmal.", "warning")
			end
		end)
	end

	---------------------------------------------------------------------------
	-- Aufbau
	---------------------------------------------------------------------------
	local content = win.content

	percentPill = Kit.statPill({
		parent = win.headerRight,
		icon = "trophy",
		text = "0 %",
		color = Theme.colors.success,
		width = if compact then 96 else 120,
		name = "LexiconPercent",
	})
	progressBar = Kit.progress({
		parent = content,
		size = UDim2.new(1, 0, 0, 24),
		value = 0,
		color = Theme.colors.success,
		text = "",
	})
	progressBar.frame.LayoutOrder = 0
	progressLabel = Kit.new("TextLabel", {
		Name = "EntryCount",
		Position = UDim2.fromOffset(0, 28),
		Size = UDim2.new(1, 0, 0, 18),
		Text = "",
		Font = Theme.font.bold,
		TextColor3 = Theme.colors.textDim,
		TextSize = Theme.textSize.small,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, content)

	tabsHolder = Kit.new("Frame", {
		Name = "TabsHolder",
		Position = UDim2.fromOffset(0, 50),
		Size = UDim2.new(1, 0, 0, Theme.sizes.tabHeight),
		list = { dir = "V", gap = 0 },
	}, content)
	tabs = Kit.tabs({
		parent = tabsHolder,
		items = { { id = "all", text = "Alle", icon = "lexicon" } },
		selected = "all",
		layoutOrder = 1,
		onSelect = function(id)
			currentCategory = id
			refreshList()
		end,
	})

	local filterRow = Kit.new("Frame", {
		Name = "Filters",
		Position = UDim2.fromOffset(0, 50 + Theme.sizes.tabHeight + 4),
		Size = UDim2.new(1, 0, 0, 34),
		list = { dir = "H", gap = 8, va = "Center" },
	}, content)
	Kit.textBox({
		parent = filterRow,
		placeholder = "🔍 Suchen ...",
		size = UDim2.fromOffset(if compact then 150 else SETTINGS.searchWidth, 34),
		layoutOrder = 1,
		maxLength = 30,
		onChanged = function(text)
			search = text
			task.delay(0.25, function()
				if search == text then
					refreshList()
				end
			end)
		end,
	})
	local foundChip, missingChip
	foundChip = Kit.chip({
		parent = filterRow,
		text = `{Theme.emoji("check")} Entdeckt`,
		color = Theme.colors.success,
		layoutOrder = 2,
		onToggle = function(on)
			onlyFound = on
			if on then
				onlyMissing = false
				missingChip.set(false)
			end
			refreshList()
		end,
	})
	missingChip = Kit.chip({
		parent = filterRow,
		text = "❓ Fehlt",
		color = Theme.colors.warning,
		layoutOrder = 3,
		onToggle = function(on)
			onlyMissing = on
			if on then
				onlyFound = false
				foundChip.set(false)
			end
			refreshList()
		end,
	})

	local gridTop = 50 + Theme.sizes.tabHeight + 4 + 34 + 6
	grid = CardGrid.new(ctx, {
		parent = content,
		position = UDim2.fromOffset(0, gridTop),
		size = UDim2.new(1, 0, 1, -gridTop),
		small = compact,
		emptyText = "Hier ist noch nichts.",
		keyOf = function(item)
			return item.uid
		end,
		cardOptions = function(item)
			if item.found then
				return { showLevel = false, showFlags = false }
			end
			return {
				silhouette = true,
				hiddenName = "???",
				subtitle = `{numberText(item.index)}  {categoryName(item.entry.category)}`,
				showFlags = false,
			}
		end,
		onClick = function(item)
			showDetail(item)
		end,
	})

	-- Neu-Einträge: Masken aktuell halten (idempotent, Bits setzen).
	Remotes.listen("Lexicon", "NewEntry", function(payload)
		if type(payload) ~= "table" or catalog == nil then
			return
		end
		local changed = false
		for _, added in payload.entries or {} do
			if type(added.index) == "number" then
				local k = table.find(catalog.variants or {}, added.variant)
				if k then
					masks[added.index] = bit32.bor(masks[added.index] or 0, bit32.lshift(1, k - 1))
					changed = true
				end
			end
		end
		if type(payload.progress) == "table" then
			progress = payload.progress
			changed = true
		end
		if changed and win.isOpen() then
			refreshList(true)
		end
	end)

	handle.open = function(args)
		if args and type(args.category) == "string" then
			currentCategory = args.category
			if tabs then
				tabs.select(currentCategory, true)
			end
		end
		win.open()
		refreshList()
		if catalog == nil or progress == nil then
			load(1)
		else
			-- Auffrischen im Hintergrund (Handel, Labor ...), ohne zu blockieren.
			task.spawn(function()
				local ok, response = Remotes.invoke("Lexicon", "GetCollection")
				if ok and applyCollection(response) and win.isOpen() then
					refreshList(true)
				end
			end)
		end
	end
	handle.close = function()
		win.close()
	end
	handle.isOpen = win.isOpen
	return handle
end
