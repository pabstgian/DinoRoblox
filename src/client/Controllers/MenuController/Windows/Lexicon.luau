--!nonstrict
-- Die Leiste filtert nach Seltenheit, der Atlas links nach Zeitalter.
-- Die Sammelbelohnung zählt immer das ganze Seltenheits-Set, auch bei aktivem Zeitalter.
-- Entdeckungen, Varianten und Freigaben kommen ausschliesslich vom Server.

local UIStyle = script.Parent.Parent.Parent.Parent:WaitForChild("UIStyle")
local Kit = require(UIStyle:WaitForChild("Kit") :: ModuleScript)
local Theme = require(UIStyle:WaitForChild("Theme") :: ModuleScript)
local LexiconDetail =
	require(UIStyle:WaitForChild("Screens"):WaitForChild("Rebirth"):WaitForChild("LexiconDetail") :: ModuleScript)
-- 13.12.2026 Index-Belohnung je Seltenheit (Config/IndexRewards, Controllers/IndexRewardController)
local IndexRewards = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("IndexRewards") :: ModuleScript
)

local SETTINGS = {
	size = Vector2.new(780, 500),
	hybridTab = { id = "Hybrids", text = "Hybrids" },
	retrySeconds = { 2.5, 5, 10 },
	loadingText = "Loading index …",
	failedText = "The index could not be loaded. Please open it again later.",
}

local C = Theme.colors
local ALL = "All"
local ERAS = {
	[ALL] = { "lexicon", "blue" },
	Trias = { "eggBasic", "amber" },
	Jura = { "park", "green" },
	Kreide = { "meteor", "progress" },
	Eiszeit = { "diamond", "blue" },
	Hybrids = { "dna", "social" },
}

-- Die Höhe begrenzt die Schrift auch bei abweichendem UIScale.
local function caption(parent, name, text, y, height, color)
	return Kit.text({
		Name = name,
		text = text,
		font = "title",
		color = color or C.text,
		TextScaled = true,
		textStroke = math.clamp(height * 0.1, 1.3, 2.4),
		Position = UDim2.fromOffset(4, y),
		Size = UDim2.new(1, -8, 0, height),
		ZIndex = 5,
	}, parent)
end

local function inset(parent, name, x, y, w, h)
	return Kit.new("Frame", {
		Name = name,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = C.white,
		gradient = { top = C.field, bottom = Theme.shade(C.field, 0.66) },
		corner = Theme.corner.card,
		stroke = { color = C.outline, thickness = Theme.stroke.field },
	}, parent)
end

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
	local panel, grid, bar, detail, statusLabel
	local layoutSize, compact
	local tabs, atlas, rail, preview, rewardBox, rewardButton, rewardLine, rewardTitle
	local detailButton
	local selectedIndex: number? = nil
	local era = ALL
	local filter = ALL
	local catalog = nil
	local masks: { [number]: number } = {}
	local progress = nil
	local loading = false
	local failed = false
	local currentTab: string? = nil -- Belohnungsstufe zum aktuell gezeigten Dino
	local wantedTab: string? = nil
	local tabOrder: { any } = {}
	local tabIndices: { [string]: { number } } = {}
	local claiming = false
	local rewardConnected = false
	local refresh, showDetail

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
		if id == ALL then
			return "Everything"
		end
		if id == SETTINGS.hybridTab.id then
			return SETTINGS.hybridTab.text
		end
		return Theme.rarity(id).name
	end

	-- STUDIO-TEST: `buffer` über RemoteFunction (laut Roblox unterstützt, hier nie in Studio gelaufen); Tabelle als Ersatz.
	local function decodeMasks(raw: any, entryCount: number)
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
		if id == ALL then
			for _, tab in tabOrder do
				local f, t = tabCount(tab.id)
				found += f
				total += t
			end
			return found, total
		end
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

	local function refreshReward()
		if not rewardButton then
			return
		end
		local tiers = rewardTiers()
		for id, button in tabs do
			local t = tiers[id]
			button.Ready.Visible = IndexRewards.enabled == true and IndexRewards.byId[id] ~= nil
				and type(t) == "table" and t.complete == true and t.claimed ~= true
		end
		local def = IndexRewards.byId[currentTab or ""]
		local visible = IndexRewards.enabled == true and def ~= nil and catalog ~= nil
		local item = preview.get()
		rewardBox.Visible = visible or item ~= nil
		rewardButton.button.Visible = visible
		detailButton.button.Visible = not visible
		Kit.clear(rewardLine)
		if not visible then
			if item then
				rewardTitle.Text = string.format("#%03d  ·  %s", item.index, categoryName(item.entry.category))
				rewardTitle.TextColor3 = Theme.rarityTextColor(item.rarity)
				local slotCount = item.entry.slots or #(catalog.variants or { "None" })
				local collected = 0
				for slot = 1, slotCount do
					if bit32.btest(masks[item.index] or 0, bit32.lshift(1, slot - 1)) then
						collected += 1
					end
				end
				caption(rewardLine, "Variants", "Variants  " .. collected .. "/" .. slotCount,
					(rewardLine.Size.Y.Offset - 18) / 2, 18)
			end
			return
		end
		local found, total = tabCount(currentTab)
		rewardTitle.Text = tabText(currentTab) .. "   " .. found .. "/" .. total
		rewardTitle.TextColor3 = if currentTab == ALL then C.text elseif currentTab == SETTINGS.hybridTab.id
			then HYBRID_COLORS.top else Theme.rarityTextColor(currentTab)
		-- 21.12.2026: bis zu 6 Belohnungen: Münzen und Fossilien in einer Zeile (kurze Zahlen)
		local rows = { { def.rewards[1], def.rewards[2] } }
		for i = 3, #def.rewards do
			table.insert(rows, { def.rewards[i] })
		end
		local n = #rows
		local rowHeight = math.min(if compact then 21 else 28, math.floor(rewardLine.Size.Y.Offset / math.max(n, 1)))
		local start = math.floor((rewardLine.Size.Y.Offset - n * rowHeight) / 2)
		for i, row in rows do
			for k, reward in row do
				local line = Kit.new("Frame", {
					Name = "Reward" .. i .. "_" .. k,
					Position = UDim2.new((k - 1) / #row, 0, 0, start + (i - 1) * rowHeight),
					Size = UDim2.new(1 / #row, 0, 0, rowHeight),
				}, rewardLine)
				local iconSize = rowHeight - 1
				if reward.icon then
					Kit.icon(reward.icon, iconSize, line)
				end
				local textH = math.min(rowHeight - 2, if compact then 15 else 18)
				-- zwei in einer Zeile: nur die Zahl, das Icon sagt den Rest
				local value = if #row > 1 then string.match(reward.text, "^%S+") or reward.text else reward.text
				local label = caption(line, "Value", value, (rowHeight - textH) / 2, textH)
				label.TextXAlignment = Enum.TextXAlignment.Left
				label.Position = UDim2.new(0, iconSize + 6, 0.5, -textH / 2)
				label.Size = UDim2.new(1, -iconSize - 6, 0, textH)
			end
		end
		-- Knopf: abholbar (grün, Glanz), abgeholt (bernstein), sonst gesperrt (grau)
		local t = tiers[currentTab or ""]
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

	--- 22.12.2026 (Wunsch des Nutzers): jeder Dino aus der Belohnung bekommt den grossen Bildschirm wie der Gratis-Dino,
	--- einer nach dem anderen. done() zeigt danach das Belohnungs-Fenster.
	local function revealDinos(dinos, index, done)
		local dino = dinos[index]
		if dino == nil then
			done()
			return
		end
		local function nextOne()
			revealDinos(dinos, index + 1, done)
		end
		local tags = {}
		if dino.hybrid == true then
			table.insert(tags, "HYBRID")
		elseif type(dino.variant) == "string" and dino.variant ~= "None" then
			local ok, name = pcall(function()
				return require(game:GetService("ReplicatedStorage").Shared.Config).Variants.get(dino.variant).displayName
			end)
			table.insert(tags, string.upper(if ok and type(name) == "string" then name else dino.variant))
		end
		table.insert(tags, string.upper(tostring(dino.rarity)))
		local ok, shown = pcall(function()
			return require(UIStyle:WaitForChild("DinoReveal")).show({
				dinoId = dino.dinoId,
				variant = dino.variant,
				title = "DINO REWARD!",
				name = dino.name,
				tags = tags,
				buttonText = if index < #dinos then "NEXT" else "AWESOME!",
				onClose = nextOne,
			})
		end)
		if not ok or shown ~= true then
			toast(`You got: {tostring(dino.name)}!`, "success")
			nextOne()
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
				revealDinos(if result.ok == true and type(result.dinos) == "table" then result.dinos else {}, 1, function()
					local shown = result.ok == true
						and def ~= nil
						and type(Kit.reward) == "function"
						and pcall(Kit.reward, {
							title = "INDEX REWARD!",
							icon = "lexicon",
							rewards = def.rewards,
							text = result.message,
						})
					if not shown then
						toast(result.message or IndexRewards.texts.failed, if result.ok then "success" else "warning")
					end
				end)
			end
			refreshReward()
		end)
	end

	-- Das Raster bleibt virtualisiert. Im rechten Steckbrief steht nur ein zusätzliches Modell.
	local function focus(item)
		-- 21.12.2026: Reiter "All" ohne angeklickten Dino zeigt die Belohnung für wirklich alles
		currentTab = if item and (filter ~= ALL or selectedIndex ~= nil) then tabOfEntry(item.entry) else filter
		preview.set(item)
		refreshReward()
	end

	local function filterItems()
		local groups = {}
		local candidates = {}
		for index, entry in catalog.entries do
			if counts(index) and (filter == ALL or tabOfEntry(entry) == filter) then
				local key = entry.category
				local group = groups[key]
				if not group then
					group = { found = 0, total = 0 }
					groups[key] = group
				end
				group.total += 1
				if isFound(index) then
					group.found += 1
				end
				table.insert(candidates, index)
			end
		end
		if not groups[era] then
			era = ALL
		end
		local items = {}
		local focusItem, firstFound
		local n = 0
		for _, index in candidates do
			local entry = catalog.entries[index]
			if era == ALL or era == entry.category then
				local found = isFound(index)
				local item = {
					uid = entry.id, dinoId = entry.id, index = index, entry = entry,
					found = found, rarity = rarityOf(entry), silhouette = not found,
					name = if found then dinoName(entry.id) else nil,
				}
				table.insert(items, item)
				if selectedIndex == index then
					focusItem = item
				end
				if found then
					n += 1
					firstFound = firstFound or item
				end
			end
		end
		return items, n, groups, focusItem or firstFound or items[1]
	end

	refresh = function()
		if not grid then
			if statusLabel then
				statusLabel.Text = if failed then SETTINGS.failedText else SETTINGS.loadingText
			end
			return
		end
		statusLabel.Visible = catalog == nil or failed
		if statusLabel.Visible then
			statusLabel.Text = if failed then SETTINGS.failedText else SETTINGS.loadingText
			return
		end
		local items, found, groups, active = filterItems()
		local foundAll, totalAll = 0, 0
		for _, tab in tabOrder do
			local f, t = tabCount(tab.id)
			foundAll += f
			totalAll += t
		end
		local total = progress and progress.total
		if type(total) == "table" and total.entries then
			foundAll, totalAll = tonumber(total.entriesFound) or foundAll, tonumber(total.entries) or totalAll
		end
		panel.setInfo(Kit.integer(foundAll) .. "/" .. Kit.integer(totalAll) .. " found")
		for id, button in tabs do
			local selected = id == filter
			button.Outline.Color = if selected then C.white else C.outline
			button.BackgroundColor3 = if selected then C.white else C.field
			button.UIGradient.Enabled = selected
			button.Caption.TextColor3 = if selected or id == ALL then C.text
				elseif id == SETTINGS.hybridTab.id then HYBRID_COLORS.top else Theme.rarityTextColor(id)
		end
		for id, button in atlas do
			local group = groups[id]
			local selected = id == era
			button.Outline.Color = if selected then C.white else C.outline
			button.Outline.Thickness = if selected then 3 else 1.5
			button.BackgroundColor3 = if selected then C.white else C.textDim:Lerp(C.field, 0.32)
			if id ~= ALL then
				button.Count.Text = if group then group.found .. "/" .. group.total else "–"
				button.Active = group ~= nil
				button.Selectable = group ~= nil
				button.UIGradient.Enabled = group ~= nil
				if not group then
					button.BackgroundColor3 = C.field
				end
			end
		end
		local title = if era ~= ALL then categoryName(era) elseif filter ~= ALL then tabText(filter) else "All dinos"
		bar.set(found, math.max(#items, 1), title .. "   " .. found .. "/" .. #items)
		grid.setItems(items)
		focus(active)
	end

	local function choose(id, isEra)
		if isEra then
			era = id
		else
			filter, era = id, ALL
			rail.CanvasPosition = Vector2.zero
		end
		selectedIndex = nil
		grid.scrollToTop()
		refresh()
	end

	local function selector(parent, id, text, color, x, y, w, h, isEra)
		local button = Kit.new("TextButton", {
			Name = (if isEra then "Era_" else "Tab_") .. id,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, h),
			BackgroundColor3 = C.white,
			corner = Theme.corner.button,
			stroke = { color = C.outline, thickness = 2 },
			gradient = color,
			textStroke = false,
		}, parent)
		button:SetAttribute("AutoClickSound", false)
		local titleH = if compact then 15 else 18
		local titleTop = (h - titleH) / 2
		if isEra then
			local iconSize = math.min(h - 6, if compact then 28 else 40)
			local icon = (ERAS[id] or ERAS[ALL])[1]
			Kit.icon(icon, iconSize, button, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 4, 0.5, 0),
				Rotation = -6,
			})
			local hasCount = id ~= ALL
			local insetX = iconSize + 7
			local title = caption(button, "Caption", text, 0, titleH)
			title.Position = UDim2.new(0, insetX, 0, if hasCount then titleTop - 7 else titleTop)
			title.Size = UDim2.new(1, -insetX - 5, 0, titleH)
			if hasCount then
				local count = caption(button, "Count", "", 0, 13)
				count.Position = UDim2.new(0, insetX, 0, titleTop + titleH - 6)
				count.Size = UDim2.new(1, -insetX - 5, 0, 13)
			end
		else
			caption(button, "Caption", text, titleTop, titleH)
			local ready = Kit.new("Frame", {
				Name = "Ready", Visible = false, ZIndex = 8,
				Position = UDim2.new(1, -12, 0, -5),
				Size = UDim2.fromOffset(17, 17),
				BackgroundColor3 = C.badge, corner = 999, stroke = { color = C.outline, thickness = 2 },
			}, button)
			caption(ready, "Mark", "!", 2, 13)
		end
		Kit.fx.interactive(button)
		button.Activated:Connect(function()
			if button.Active then
				Kit.sound("click")
				choose(id, isEra)
			end
		end)
		return button
	end

	showDetail = function(item)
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

	-- Das Raster wird nur bei einer echten Grössenänderung neu angelegt, nicht beim Öffnen.
	local function layout()
		local dimensions = panel.body.Size
		local size = panel.size()
		local w = math.floor(size.X * dimensions.X.Scale + dimensions.X.Offset)
		local h = math.floor(size.Y * dimensions.Y.Scale + dimensions.Y.Offset)
		local nextSize = Vector2.new(w, h)
		if layoutSize == nextSize and compact == Kit.isCompact() then
			return
		end
		compact = Kit.isCompact()
		layoutSize = nextSize
		if grid then
			grid.destroy()
			preview.destroy()
			grid, preview, rewardButton = nil, nil, nil
		end
		local body = panel.body
		Kit.clear(body)
		statusLabel = Kit.text({
			Name = "Status", text = SETTINGS.loadingText,
			size = if compact then 16 else 22, TextWrapped = true,
			Size = UDim2.fromScale(1, 1), ZIndex = 20,
			BackgroundColor3 = C.field, BackgroundTransparency = 0.08,
			corner = Theme.corner.card,
		}, body)
		if not catalog then
			layoutSize = nil
			return
		end

		local gap = if compact then 8 else 11
		local filterH = if compact then 33 else 40
		local top = filterH + gap
		local height = h - top
		local sideW = math.min(if compact then 178 else 200, math.floor(w * 0.29))
		local railW = math.min(if compact then 109 else 127, math.floor(w * 0.18))
		local middleW = w - railW - sideW - gap * 2
		local barH = if compact then 26 else 36
		local fieldH = height - gap - barH
		local field = inset(body, "Field", railW + gap, top, middleW, fieldH)
		local pad = if compact then 6 else 8
		local tileGap = if compact then 6 else 9
		local cols = math.clamp(math.floor((middleW - pad * 2 - 9 + tileGap) / (76 + tileGap)), 2, 5)
		local tileW = math.floor((middleW - pad * 2 - 11 - tileGap * (cols - 1)) / cols)
		local rows = math.max(1, math.floor((fieldH - 2 * pad + tileGap) / (tileW * 0.79 + tileGap)))
		local tileH = math.min(math.floor(tileW * 1.2), math.floor((fieldH - 2 * pad + tileGap) / rows) - tileGap)
		local cell = Vector2.new(tileW, tileH)

		tabs = {}
		local tabCountWithAll = #tabOrder + 1
		local spacing = if compact then 5 else 7
		local unit = (w + spacing) / tabCountWithAll
		for i = 0, tabCountWithAll - 1 do
			local tab = if i == 0 then nil else tabOrder[i]
			local id = if tab then tab.id else ALL
			local text = if tab then tab.text else "All"
			local color = if tab then Kit.tabColors(tab.color) else Theme.families.blue
			local x = math.floor(i * unit)
			tabs[id] = selector(body, id, text, color, x, 0, math.floor((i + 1) * unit) - spacing - x, filterH, false)
		end

		rail = Kit.new("ScrollingFrame", {
			Name = "Eras",
			Position = UDim2.fromOffset(-3, top - 3),
			Size = UDim2.fromOffset(railW + 8, height + 6),
			ScrollBarThickness = 2, ScrollBarImageColor3 = C.textDim,
			ElasticBehavior = Enum.ElasticBehavior.Never,
		}, body)
		atlas = {}
		local categories = catalog.categories or {}
		local rowCount = #categories + 1
		local stride = math.max(46, (height + gap) / rowCount)
		rail.CanvasSize = UDim2.fromOffset(0, math.ceil(stride * rowCount - gap) + 6)
		for i = 0, rowCount - 1 do
			local category = if i == 0 then nil else categories[i]
			local id = if category then category.id else ALL
			local text = if category then category.displayName or id else "Total"
			local color = Theme.families[(ERAS[id] or ERAS[ALL])[2]]
			atlas[id] = selector(rail, id, text, color, 3, 3 + math.floor(i * stride),
				railW, math.floor(stride - gap), true)
		end

		bar = Kit.progress({
			name = "TabProgress", parent = body,
			size = UDim2.fromOffset(middleW, barH),
			position = UDim2.fromOffset(railW + gap, h - barH),
			value = 0, max = 1, text = "",
		})
		local rightX = w - sideW
		local claimH = if compact then 35 else 46
		local rewardH = if compact then 134 else 186
		local previewH = math.max(60, height - rewardH - gap)
		preview = Kit.card({
			parent = body, size = Vector2.new(sideW, previewH), index = true,
			position = UDim2.fromOffset(rightX, top), onClick = showDetail,
		})
		preview.button.Name = "Preview"

		local rewardTop = top + previewH + gap
		local available = h - rewardTop
		rewardBox = inset(body, "TierReward", rightX, rewardTop, sideW, available)
		local headingH = if compact then 16 else 21
		rewardTitle = caption(rewardBox, "Tier", "", 4, headingH)
		rewardLine = Kit.new("Frame", {
			Name = "RewardLine",
			Position = UDim2.fromOffset(10, 5 + headingH),
			Size = UDim2.new(1, -20, 0, available - headingH - claimH - 17),
		}, rewardBox)
		rewardButton = Kit.button({
			name = "ClaimReward", parent = rewardBox, text = IndexRewards.texts.locked,
			icon = "gift", color = "confirm", size = Vector2.new(sideW - 16, claimH),
			textSize = if compact then 15 else 19,
			anchor = Vector2.new(0.5, 1), position = UDim2.new(0.5, 0, 1, -7),
			sound = "claim", onClick = claimCurrent,
		})
		rewardButton.setEnabled(false)
		detailButton = Kit.button({
			name = "OpenDetails", parent = rewardBox, text = "Details",
			icon = "lexicon", color = "info", size = Vector2.new(sideW - 16, claimH),
			textSize = if compact then 15 else 19,
			anchor = Vector2.new(0.5, 1), position = UDim2.new(0.5, 0, 1, -7),
			onClick = function()
				local item = preview.get()
				if item then
					showDetail(item)
				end
			end,
		})
		grid = Kit.grid({
			parent = field, cell = cell, gap = tileGap, pad = pad, emptyText = "",
			makeCell = function(parent)
				return Kit.card({
					parent = parent, size = cell, index = true,
					onClick = function(item)
						selectedIndex = item.index
						focus(item)
						showDetail(item)
					end,
				})
			end,
		})
		refresh()
	end

	local function build()
		Kit.screen("menus")
		panel = Kit.panel({
			name = "Lexicon", title = "Index", icon = "lexicon",
			family = Theme.menuFamily.Index, size = SETTINGS.size, info = "",
			onClose = function()
				if detail then
					detail.close()
				end
			end,
		})
		panel.onResize(layout)
		layout()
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
					indexCatalog()
					if wantedTab and tabIndices[wantedTab] then
						filter, era = wantedTab, ALL
					end
					wantedTab = nil
					layout()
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
		if catalog and wantedTab and tabIndices[wantedTab] then
			choose(wantedTab, false)
		end
		if catalog then
			wantedTab = nil
		end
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
