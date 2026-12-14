--!nonstrict
--[[
	Windows/Lexicon.luau – Lexikon (Index) im Stil «Sonniges Urzeittal» (Phase 2 UI, 09.12.2026, Agent REBIRTH).

	Nach Referenz 07_Index (nur Aufbau übernommen):
	  - Tafel mit blauer Kopfleiste (Theme.menuFamily.Index = "collect"), Buch-Icon schräg, rechts "47/174 gefunden"
	    (progress.total.entriesFound / entries vom Server).
	  - Rechts NEBEN der Tafel eine senkrechte Reiter-Spalte (Kit.tabs vertical): je Seltenheit ein Reiter in ihrer
	    Farbe (nur Seltenheiten, die im Katalog vorkommen: Gewöhnlich, Selten, Episch, Legendär, Mythisch, Secret)
	    und "Hybride". PC: Fortschritt "12/28" klein im Reiter.
	  - Oben im Inhalt ein Balken in der Reiterfarbe ("Episch: 12/28 gefunden"), darunter das Raster (Kit.grid,
	    Kit.card wiederverwendet). Gefunden: Bild + Name mit weissen Strahlen dahinter. Nicht gefunden: dunkle
	    Silhouette mit "?", Name "???", Strahlen.
	  - Klick auf eine Karte: Detail-Tafel (UIStyle/Screens/Rebirth/LexiconDetail.luau, Band "dialogs").
	Hinweis zur Geheimhaltung: Die Reiter verraten die Seltenheit auch nicht gefundener Einträge (Wunsch des
	Neubau-Prompts "Tabs je Seltenheit"). Name, Werte, Eltern und Fakt bleiben verborgen (docs/systeme/Lexicon.md).

	Daten (nur lesen, der Server entscheidet): Lexicon.GetCatalog (einmal), Lexicon.GetCollection (Masken als buffer,
	1 Byte je Eintrag), Lexicon.NewEntry (Bits setzen). Seltenheit und Namen aus den geteilten Modulen (Shared.Data,
	Config.Dinos/Hybrids). Ruheständler (entry.retired) nur, wenn gefunden.
	Öffnen: ctx.open("Lexicon", { category = "Epic" | "Hybrids" | ... }) (category = Reiter-ID; Zeitalter-IDs von
	früher werden ignoriert). API: open, close, isOpen.
	Bild ohne Studio: tools/uiview/neu/screens_rebirth.py (lexikon, lexikon_detail).
]]

local UIStyle = script.Parent.Parent.Parent.Parent:WaitForChild("UIStyle")
local Kit = require(UIStyle:WaitForChild("Kit") :: ModuleScript)
local Theme = require(UIStyle:WaitForChild("Theme") :: ModuleScript)
local LexiconDetail =
	require(UIStyle:WaitForChild("Screens"):WaitForChild("Rebirth"):WaitForChild("LexiconDetail") :: ModuleScript)
-- 13.12.2026 Index-Belohnung je Seltenheit (Config/IndexRewards, Controllers/IndexRewardController)
local IndexRewards = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("IndexRewards") :: ModuleScript
)

-- Offene Werte (virtuelle Pixel, leicht änderbar). "Compact" = Handy quer (Kit.isCompact).
local SETTINGS = {
	--- Tafel ohne Reiter. Die Breite wird so begrenzt, dass Tafel + Reiter auf den Bildschirm passen.
	size = Vector2.new(780, 500), -- 11.12.2026: gleich gross wie der Shop (Wunsch des Nutzers)
	tabSize = Vector2.new(176, 46),
	tabSizeCompact = Vector2.new(160, 32),
	--- Karten im Raster: etwas grösser als im Inventar (wie die Referenz), Handy wie das Inventar (Theme).
	cell = Vector2.new(144, 176),
	--- Abstand Tafel -> Reiter und Abstand der Reiter unter der Kopfleiste.
	tabGap = 6,
	tabTop = 6,
	--- Fortschritt im Reiter nur am PC (auf dem Handy zu eng, dort steht er im Balken oben).
	tabProgressCompact = false,
	progressHeightCompact = 22,
	hybridTab = { id = "Hybrids", text = "Hybride" },
	--- Wiederholung, falls der Server die Anfrage wegen Tempolimit mit nil beantwortet (Sekunden).
	retrySeconds = { 2.5, 5, 10 },
	loadingText = "Lade Lexikon ...",
	failedText = "Das Lexikon konnte nicht geladen werden. Bitte öffne es später noch einmal.",
	--- 13.12.2026 Index-Belohnung je Stufe: Knopf "Abholen" rechts neben dem Balken, darunter die Belohnung.
	rewardRowHeight = 38,
	rewardRowHeightCompact = 30,
	rewardButtonWidth = 150,
	rewardButtonWidthCompact = 118,
	rewardLineHeight = 24,
	rewardLineHeightCompact = 18,
}

--- Farbe des Hybrid-Reiters: aus der Neon-Variante (DNA-Grün), damit keine neue Farbe nötig ist.
local HYBRID_COLORS = {
	top = Theme.shade(Theme.variants.Neon.color, 1.1),
	bottom = Theme.shade(Theme.variants.Neon.color, 0.62),
}

return function(ctx)
	local Remotes = ctx.Remotes
	local OldKit = ctx.Kit -- Namen (Kit.dinoName) und Meldungen (Toasts)
	local DinoInfo = ctx.DinoInfo
	local Data = ctx.Config.Data
	local HybridsConfig = ctx.Config.Hybrids

	local handle = {}
	local panel = nil
	local tabs = nil
	local grid = nil
	local bar = nil
	local statusLabel = nil
	local detail = nil
	local compact = false
	local tabSize = SETTINGS.tabSize

	local catalog = nil
	local masks: { [number]: number } = {}
	local progress = nil
	local loading = false
	local failed = false
	local currentTab: string? = nil
	local wantedTab: string? = nil
	local tabOrder: { any } = {} -- { id, text, color }
	local tabIndices: { [string]: { number } } = {}
	-- 13.12.2026 Index-Belohnung je Stufe
	local rewardButton = nil
	local rewardLine = nil
	local rewardLineHeight = SETTINGS.rewardLineHeight
	local tabBadges: { [string]: any } = {}
	local claiming = false
	local rewardConnected = false

	---------------------------------------------------------------------------
	-- Daten
	---------------------------------------------------------------------------
	local function dinoName(id: string): string
		if OldKit and type(OldKit.dinoName) == "function" then
			return OldKit.dinoName(id)
		end
		return id
	end

	local function rarityOf(entry): string
		return Data.getRarity(entry.id) or "Common"
	end

	local function tabOfEntry(entry): string
		if entry.kind == "Hybrid" or entry.category == "Hybrids" then
			return SETTINGS.hybridTab.id
		end
		return rarityOf(entry)
	end

	local function tabColor(id: string): any
		if id == SETTINGS.hybridTab.id then
			return HYBRID_COLORS
		end
		return id
	end

	local function tabText(id: string): string
		if id == SETTINGS.hybridTab.id then
			return SETTINGS.hybridTab.text
		end
		return Theme.rarity(id).name
	end

	-- STUDIO-TEST: `buffer` über RemoteFunction (laut Roblox unterstützt, hier nie in Studio gelaufen); Tabelle als Ersatz.
	local function decodeMasks(raw, entryCount: number)
		local result: { [number]: number } = {}
		if typeof(raw) == "buffer" then
			local length = buffer.len(raw)
			for index = 1, entryCount do
				result[index] = if index - 1 < length then buffer.readu8(raw, index - 1) else 0
			end
		elseif type(raw) == "table" then
			for index = 1, entryCount do
				result[index] = tonumber(raw[index]) or 0
			end
		end
		return result
	end

	local function isFound(index: number): boolean
		return (masks[index] or 0) ~= 0
	end

	--- Zählt einen Eintrag mit? Ruheständler nur, wenn gefunden.
	local function counts(index: number): boolean
		local entry = catalog.entries[index]
		return entry.retired ~= true or isFound(index)
	end

	--- found, total eines Reiters.
	local function tabCount(id: string): (number, number)
		local found, total = 0, 0
		for _, index in tabIndices[id] or {} do
			if counts(index) then
				total += 1
				if isFound(index) then
					found += 1
				end
			end
		end
		return found, total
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

	--- Reiter und Einträge je Reiter aus dem Katalog (einmal).
	local function indexCatalog()
		tabIndices = {}
		for index, entry in catalog.entries do
			local id = tabOfEntry(entry)
			tabIndices[id] = tabIndices[id] or {}
			table.insert(tabIndices[id], index)
		end
		tabOrder = {}
		for _, rarity in Theme.rarityOrder do
			if tabIndices[rarity] then
				table.insert(tabOrder, { id = rarity, text = tabText(rarity), color = tabColor(rarity) })
			end
		end
		if tabIndices[SETTINGS.hybridTab.id] then
			local id = SETTINGS.hybridTab.id
			table.insert(tabOrder, { id = id, text = tabText(id), color = tabColor(id) })
		end
	end

	---------------------------------------------------------------------------
	-- Anzeigen
	---------------------------------------------------------------------------
	local function setBarColor(color: any)
		local fill = bar.frame:FindFirstChild("Fill")
		local gradient = fill and fill:FindFirstChildOfClass("UIGradient")
		if gradient then
			gradient.Color = Theme.sequence(Kit.tabColors(color))
		end
	end

	local function buildItems(): { any }
		local items = {}
		for _, index in tabIndices[currentTab or ""] or {} do
			if counts(index) then
				local entry = catalog.entries[index]
				local found = isFound(index)
				table.insert(items, {
					uid = entry.id,
					dinoId = entry.id,
					name = if found then dinoName(entry.id) else nil,
					rarity = rarityOf(entry),
					rays = true,
					silhouette = not found,
					index = index,
					entry = entry,
					found = found,
				})
			end
		end
		return items
	end

	---------------------------------------------------------------------------
	-- 13.12.2026 Index-Belohnung je Stufe (alle Dinos einer Seltenheit gefunden -> Belohnung, einmal pro Stufe).
	-- Der Server entscheidet (IndexRewardService); Stand und Abholen über Controllers/IndexRewardController.
	---------------------------------------------------------------------------
	local function rewardController()
		local getController = ctx.getController
		return if type(getController) == "function" then getController("IndexRewardController") else nil
	end

	local function rewardTiers(): { [string]: any }
		local controller = rewardController()
		local state = if controller then controller.getState() else nil
		return if type(state) == "table" and type(state.tiers) == "table" then state.tiers else {}
	end

	local function toast(text: string?, kind: string?)
		if type(text) == "string" and text ~= "" and OldKit and type(OldKit.toast) == "function" then
			OldKit.toast(text, kind or "info")
		end
	end

	--- Roter Punkt "!" am Reiter, solange die Belohnung abholbar ist.
	local function setTabBadge(id: string, on: boolean)
		local badge = tabBadges[id]
		if badge == nil then
			local button = if on and tabs then tabs.frame:FindFirstChild("Tab_" .. id) else nil
			if button == nil then
				return
			end
			badge = Kit.badge(button, 0)
			tabBadges[id] = badge
		end
		badge.set(if on then 1 else 0)
		local label = badge.frame:FindFirstChild("Count")
		if on and label then
			label.Text = "!"
		end
	end

	local function refreshReward()
		if rewardButton == nil then
			return
		end
		local tiers = rewardTiers()
		for _, tab in tabOrder do
			local t = tiers[tab.id]
			setTabBadge(
				tab.id,
				type(t) == "table" and t.complete == true and t.claimed ~= true and IndexRewards.byId[tab.id] ~= nil
			)
		end
		local def = IndexRewards.byId[currentTab or ""]
		local visible = IndexRewards.enabled == true and def ~= nil and catalog ~= nil
		rewardButton.button.Visible = visible
		rewardLine.Visible = visible
		if not visible then
			return
		end
		-- Belohnungs-Zeile: "Belohnung:" + Icon und Text je Belohnung
		Kit.clear(rewardLine)
		local size = rewardLineHeight
		local textSize = math.floor(size * 0.75)
		Kit.text({
			Name = "Prefix",
			text = IndexRewards.texts.rewardPrefix,
			size = textSize,
			color = Theme.colors.textDim,
			Size = UDim2.fromOffset(0, size),
			AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = 0,
		}, rewardLine)
		for i, reward in def.rewards do
			local chip = Kit.new("Frame", {
				Name = "Reward" .. i,
				Size = UDim2.fromOffset(0, size),
				AutomaticSize = Enum.AutomaticSize.X,
				LayoutOrder = i,
				list = { dir = "H", gap = 4, va = "Center" },
			}, rewardLine)
			if reward.icon then
				Kit.icon(reward.icon, size, chip, { LayoutOrder = 1 })
			end
			Kit.text({
				Name = "Text",
				text = reward.text,
				size = textSize,
				Size = UDim2.fromOffset(0, size),
				AutomaticSize = Enum.AutomaticSize.X,
				LayoutOrder = 2,
			}, chip)
		end
		-- Knopf: abholbar (grün, Glanz), abgeholt (bernstein), sonst gesperrt (grau)
		local t = tiers[currentTab or ""]
		local found, total = tabCount(currentTab or "")
		local claimed = type(t) == "table" and t.claimed == true
		local complete = if type(t) == "table" then t.complete == true else (total > 0 and found >= total)
		if claimed then
			rewardButton.setColor("amber")
			rewardButton.setEnabled(true)
			rewardButton.setText(IndexRewards.texts.claimed)
		elseif complete then
			rewardButton.setColor("confirm")
			rewardButton.setEnabled(not claiming)
			rewardButton.setText(IndexRewards.texts.claim)
			rewardButton.sweep()
		else
			rewardButton.setEnabled(false)
			rewardButton.setText(IndexRewards.texts.locked)
		end
	end

	local function claimCurrent()
		local id = currentTab
		local controller = rewardController()
		if claiming or controller == nil or id == nil or IndexRewards.byId[id] == nil then
			return
		end
		local t = rewardTiers()[id]
		if type(t) == "table" and t.claimed == true then
			toast(IndexRewards.texts.alreadyClaimed, "info")
			return
		elseif type(t) ~= "table" or t.complete ~= true then
			toast(IndexRewards.texts.notComplete, "warning")
			return
		end
		claiming = true
		rewardButton.setEnabled(false)
		task.spawn(function()
			local result = controller.claim(id)
			claiming = false
			if type(result) == "table" then
				-- 13.12.2026: Belohnungs-Fenster im neuen Stil (Kit.reward) statt Meldung
				local def = IndexRewards.byId[id]
				local shown = result.ok == true
					and def ~= nil
					and type(Kit.reward) == "function"
					and pcall(Kit.reward, {
						title = "INDEX-BELOHNUNG!",
						icon = "lexicon",
						rewards = def.rewards,
						text = result.message,
					})
				if not shown then
					toast(result.message or IndexRewards.texts.failed, if result.ok then "success" else "warning")
				end
			end
			refreshReward()
		end)
	end

	local function refresh()
		if panel == nil then
			return
		end
		if catalog == nil or tabs == nil then
			statusLabel.Visible = true
			statusLabel.Text = if failed then SETTINGS.failedText else SETTINGS.loadingText
			bar.set(0, 1, "")
			grid.setItems({})
			return
		end
		statusLabel.Visible = false
		-- Kopfzeile: gefundene Einträge (Server), sonst selbst gezählt
		local total = progress and progress.total
		local foundAll, totalAll = 0, 0
		for _, tab in tabOrder do
			local f, t = tabCount(tab.id)
			foundAll += f
			totalAll += t
			if not compact or SETTINGS.tabProgressCompact then
				tabs.setProgress(tab.id, `{f}/{t}`)
			end
		end
		if type(total) == "table" and total.entries then
			foundAll, totalAll = tonumber(total.entriesFound) or foundAll, tonumber(total.entries) or totalAll
		end
		panel.setInfo(`{Kit.integer(foundAll)}/{Kit.integer(totalAll)} gefunden`)
		-- Balken des Reiters
		local f, t = tabCount(currentTab or "")
		setBarColor(tabColor(currentTab or ""))
		bar.set(f, math.max(t, 1), `{tabText(currentTab or "")}: {f}/{t} gefunden`)
		grid.setItems(buildItems())
		refreshReward()
	end

	local function buildTabs()
		if tabs or panel == nil or catalog == nil then
			return
		end
		indexCatalog()
		if #tabOrder == 0 then
			return
		end
		currentTab = tabOrder[1].id
		if wantedTab and tabIndices[wantedTab] then
			currentTab = wantedTab
		end
		local items = {}
		for _, tab in tabOrder do
			table.insert(items, {
				id = tab.id,
				text = tab.text,
				color = tab.color,
				progress = if not compact or SETTINGS.tabProgressCompact then "" else nil,
			})
		end
		local headerH = if compact then Theme.sizes.headerHeightCompact else Theme.sizes.headerHeight
		tabs = Kit.tabs({
			parent = panel.holder,
			items = items,
			vertical = true,
			size = tabSize,
			-- Rahmen ist 12 breiter als ein Reiter; der gewählte Reiter ragt 12 nach links (an die Tafel)
			position = UDim2.new(1, SETTINGS.tabGap - 12, 0, headerH + SETTINGS.tabTop),
			selected = currentTab,
			onSelect = function(id: string)
				currentTab = id
				if grid then
					grid.scrollToTop()
				end
				refresh()
			end,
		})
	end

	local function showDetail(item)
		if detail == nil then
			detail = LexiconDetail.new()
		end
		local entry = item.entry
		local mask = masks[item.index] or 0
		local variantIds = if catalog.variants then catalog.variants else { "None" }
		if entry.slots == 1 then
			variantIds = { variantIds[1] or "None" } -- Hybrid: nur der eine Platz
		end
		local variants = {}
		for k, id in variantIds do
			table.insert(variants, { id = id, have = bit32.btest(mask, bit32.lshift(1, k - 1)) })
		end
		local info: { [string]: any } = {
			found = item.found,
			dinoId = entry.id,
			name = if item.found then dinoName(entry.id) else nil,
			rarity = rarityOf(entry),
			number = string.format("#%03d", item.index),
			category = categoryName(entry.category),
			variants = variants,
		}
		if item.found then
			local d = DinoInfo.get({ dinoId = entry.id, level = 1, variant = "None", fossilized = false })
			info.stats = d.stats
			info.special = d.special
			info.passive = d.passive
			info.fact = d.fact
			local def = HybridsConfig.byId[entry.id]
			if def and def.parents then
				local names = {}
				for _, parentId in def.parents do
					table.insert(names, dinoName(parentId))
				end
				info.parents = names
			end
		end
		detail.show(info)
	end

	---------------------------------------------------------------------------
	-- Laden
	---------------------------------------------------------------------------
	local function applyCollection(response): boolean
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

	local function load(attempt: number)
		if loading then
			return
		end
		loading = true
		failed = false
		task.spawn(function()
			if catalog == nil then
				local ok, response = Remotes.invoke("Lexicon", "GetCatalog")
				if ok and type(response) == "table" and type(response.entries) == "table" then
					catalog = response
					buildTabs()
				end
			end
			if catalog ~= nil then
				local ok, response = Remotes.invoke("Lexicon", "GetCollection")
				if ok and applyCollection(response) then
					loading = false
					refresh()
					return
				end
			end
			loading = false
			local delay = SETTINGS.retrySeconds[attempt]
			if delay and handle.isOpen() then
				task.delay(delay, function()
					if handle.isOpen() and (catalog == nil or progress == nil) then
						load(attempt + 1)
					end
				end)
			elseif handle.isOpen() then
				failed = true
				refresh()
				if OldKit and type(OldKit.toast) == "function" then
					OldKit.toast(SETTINGS.failedText, "warning")
				end
			end
		end)
	end

	---------------------------------------------------------------------------
	-- Aufbau (beim ersten Öffnen, dann ist die Bildschirmgrösse bekannt)
	---------------------------------------------------------------------------
	local function build()
		Kit.screen("menus")
		compact = Kit.isCompact()
		tabSize = if compact then SETTINGS.tabSizeCompact else SETTINGS.tabSize
		-- Tafel + Abstand + Reiter müssen nebeneinander passen (Rand und Icon-Überstand wie Panel.fit)
		local vp = Kit.getViewport()
		local room = vp.X - 2 * (Theme.device.margin + Theme.sizes.headerIconOverhang) - SETTINGS.tabGap - tabSize.X
		local want = Vector2.new(math.min(SETTINGS.size.X, math.floor(room)), SETTINGS.size.Y)
		panel = Kit.panel({
			name = "Lexicon",
			title = "Lexikon",
			icon = "lexicon",
			family = Theme.menuFamily.Index,
			size = want,
			info = "",
			onClose = function()
				if detail then
					detail.close()
				end
			end,
		})
		-- Tafel und Reiter zusammen mittig
		panel.holder.Position = UDim2.new(0.5, -(SETTINGS.tabGap + tabSize.X) / 2, 0.5, 0)
		-- STUDIO-TEST: Bildschirm drehen/Fenstergrösse ändern, während das Lexikon offen ist (Breite bleibt vom Aufbau)

		local body = panel.body
		local barH = if compact then SETTINGS.progressHeightCompact else Theme.sizes.progressHeight
		-- 13.12.2026 Index-Belohnung: Zeile mit Balken + Knopf "Abholen", darunter die Belohnung der Stufe
		local rowH = if compact then SETTINGS.rewardRowHeightCompact else SETTINGS.rewardRowHeight
		local buttonW = if compact then SETTINGS.rewardButtonWidthCompact else SETTINGS.rewardButtonWidth
		rewardLineHeight = if compact then SETTINGS.rewardLineHeightCompact else SETTINGS.rewardLineHeight
		bar = Kit.progress({
			name = "TabProgress",
			parent = body,
			size = UDim2.new(1, -(buttonW + 16), 0, barH),
			position = UDim2.fromOffset(4, 2 + math.floor((rowH - barH) / 2)),
			value = 0,
			max = 1,
			text = "",
		})
		rewardButton = Kit.button({
			name = "ClaimReward",
			parent = body,
			text = IndexRewards.texts.locked,
			icon = "gift",
			color = "confirm",
			size = Vector2.new(buttonW, rowH),
			anchor = Vector2.new(1, 0),
			position = UDim2.new(1, -4, 0, 0),
			sound = "claim",
			onClick = claimCurrent,
		})
		rewardButton.setEnabled(false)
		rewardLine = Kit.new("Frame", {
			Name = "RewardLine",
			Position = UDim2.fromOffset(6, rowH + 4),
			Size = UDim2.new(1, -12, 0, rewardLineHeight),
			list = { dir = "H", gap = 12, va = "Center" },
		}, body)
		local fieldTop = rowH + rewardLineHeight + (if compact then 8 else 12)
		local field = Kit.new("Frame", {
			Name = "Field",
			Position = UDim2.fromOffset(0, fieldTop),
			Size = UDim2.new(1, 0, 1, -fieldTop),
			BackgroundColor3 = Theme.colors.field,
			BackgroundTransparency = 0.15,
			corner = Theme.corner.field,
			stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
		}, body)
		local cell = if compact then Vector2.new(Theme.sizes.cardWidthCompact, Theme.sizes.cardHeightCompact) else SETTINGS.cell
		grid = Kit.grid({
			parent = field,
			size = UDim2.new(1, -4, 1, -4),
			position = UDim2.fromOffset(2, 2),
			cell = cell,
			pad = Theme.spacing.s + 2,
			emptyText = "",
			makeCell = function(parent: Instance)
				return Kit.card({
					parent = parent,
					size = cell,
					onClick = showDetail,
				})
			end,
		})
		statusLabel = Kit.text({
			Name = "Status",
			text = SETTINGS.loadingText,
			size = Theme.textSize.large,
			color = Theme.colors.textDim,
			Size = UDim2.new(1, -24, 0, 80),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			TextWrapped = true,
			ZIndex = 5,
		}, field)
		buildTabs()
	end

	-- Neu-Einträge: Masken aktuell halten (idempotent, Bits setzen).
	Remotes.listen("Lexicon", "NewEntry", function(payload)
		if type(payload) ~= "table" or catalog == nil then
			return
		end
		local changed = false
		for _, added in payload.entries or {} do
			if type(added) == "table" and type(added.index) == "number" then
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
		if changed and handle.isOpen() then
			refresh()
		end
	end)

	handle.open = function(args)
		if type(args) == "table" and type(args.category) == "string" then
			wantedTab = args.category
		end
		if panel == nil then
			build()
		end
		if tabs and wantedTab and tabIndices[wantedTab] then
			tabs.select(wantedTab)
			currentTab = wantedTab
		end
		wantedTab = nil
		panel.open()
		refresh()
		-- 13.12.2026 Index-Belohnung: Stand frisch holen (setzt Knopf und Reiter-Punkte)
		local controller = rewardController()
		if controller then
			if not rewardConnected and type(controller.onChanged) == "function" then
				rewardConnected = true
				controller.onChanged(function()
					if handle.isOpen() then
						refreshReward()
					end
				end)
			end
			task.spawn(controller.refresh)
		end
		if catalog == nil or progress == nil then
			load(1)
		else
			-- Auffrischen im Hintergrund (Handel, Fuser ...), ohne zu blockieren.
			task.spawn(function()
				local ok, response = Remotes.invoke("Lexicon", "GetCollection")
				if ok and applyCollection(response) and handle.isOpen() then
					refresh()
				end
			end)
		end
	end
	handle.close = function()
		if detail then
			detail.close()
		end
		if panel then
			panel.close()
		end
	end
	handle.isOpen = function()
		return panel ~= nil and panel.isOpen()
	end
	return handle
end
