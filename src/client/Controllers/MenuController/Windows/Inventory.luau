--!nonstrict
--[[
	Windows/Inventory.luau – Inventar-Fenster (Agent 28).

	Raster aller Dinos mit Suche, Filter (Seltenheit, Varianten, Hybride, Favoriten) und Sortierung,
	Detail-Ansicht (Stats, Level, Spezial) mit Aktionen: Verkaufen, Fossilisieren, als Begleiter setzen,
	ins Team, Favorit, Sperren. Dazu "Mehrfach verkaufen" (Filter-Verkauf, Server entscheidet).

	Remotes: Inventory.GetInventory/Update/PreviewSell/Sell/SellFiltered/SetLocked/SetFavorite (docs/systeme/Inventory.md)
	Öffnen: ctx.open("Inventory", { select = uid? })
]]

-- Offene Werte (Standard, leicht änderbar)
local SETTINGS = {
	detailWidth = 330,
	detailWidthMin = 280,
	searchWidth = 210,
	searchDebounce = 0.25,
	--- Standard-Seltenheiten im Dialog "Mehrfach verkaufen" (nur die untersten).
	bulkDefaultRarities = { "Common", "Uncommon" },
	--- Wartezeit nach einer Änderung im Verkaufs-Dialog, bevor die Vorschau gefragt wird.
	bulkPreviewDelay = 0.35,
}

local SORTS = {
	{ id = "rarity", text = "Seltenheit" },
	{ id = "level", text = "Level" },
	{ id = "new", text = "Neueste" },
	{ id = "name", text = "Name" },
}

return function(ctx)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local State = ctx.State
	local Remotes = ctx.Remotes
	local Util = ctx.Util
	local CardGrid = ctx.CardGrid
	local DinoPanel = ctx.DinoPanel

	local Rarities = ctx.Config.Rarities
	local compact = Kit.isCompact()

	local selectedUid: string? = nil
	local search = ""
	local rarityFilter: { [string]: boolean } = {}
	local onlyVariants, onlyHybrids, onlyFavorites = false, false, false
	local sortIndex = 1
	local dirty = true
	local panel = nil
	local detailWindow = nil
	local detailPanel = nil
	local grid = nil
	local sortButton = nil
	local slotLabel = nil
	local countLabel = nil

	local win = Kit.window({
		title = "Inventar",
		name = "Inventory",
		onOpen = function()
			task.spawn(State.refreshInventory)
		end,
	})
	local handle = {}

	---------------------------------------------------------------------------
	-- Liste filtern und sortieren
	---------------------------------------------------------------------------
	local function anyRarityFilter(): boolean
		for _, on in rarityFilter do
			if on then
				return true
			end
		end
		return false
	end

	local function buildList(): { any }
		local result = {}
		local useRarity = anyRarityFilter()
		local needle = string.lower(search)
		for _, dino in State.getDinos() do
			local ok = true
			if needle ~= "" then
				local name = string.lower(dino.name or Kit.dinoName(dino.dinoId or ""))
				if not string.find(name, needle, 1, true) then
					ok = false
				end
			end
			if ok and useRarity and not rarityFilter[dino.rarity] then
				ok = false
			end
			if ok and onlyVariants and (dino.variant or "None") == "None" then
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
		Util.sortStable(result, function(a, b)
			if sort == "level" then
				if (a.level or 1) ~= (b.level or 1) then
					return (a.level or 1) > (b.level or 1)
				end
				return (a.rarityOrder or 0) > (b.rarityOrder or 0)
			elseif sort == "new" then
				return (a.obtainedAt or 0) > (b.obtainedAt or 0)
			elseif sort == "name" then
				return string.lower(a.name or "") < string.lower(b.name or "")
			end
			if (a.rarityOrder or 0) ~= (b.rarityOrder or 0) then
				return (a.rarityOrder or 0) > (b.rarityOrder or 0)
			end
			return (a.level or 1) > (b.level or 1)
		end)
		return result
	end

	local function updateHeader()
		local inventory = State.get("inventory")
		if slotLabel and inventory then
			slotLabel.Text = `{inventory.used or 0} / {inventory.slots or 0} Plätze`
			slotLabel.TextColor3 = if inventory.full then Theme.colors.danger else Theme.colors.textDim
		end
	end

	local function refreshList(keepPage: boolean?)
		if grid == nil then
			return
		end
		local list = buildList()
		grid.setItems(list, keepPage)
		if countLabel then
			local total = #State.getDinos()
			countLabel.Text = if #list == total then `{total} Dinos` else `{#list} von {total} Dinos`
		end
		updateHeader()
		local selected = if selectedUid then State.getDino(selectedUid) else nil
		if selected == nil then
			selectedUid = nil
		end
		if panel then
			panel.show(selected)
		end
		if detailPanel and detailWindow and detailWindow.isOpen() then
			detailPanel.show(selected)
			if selected == nil then
				detailWindow.close()
			end
		end
	end

	local function select(dino)
		selectedUid = dino.uid
		if grid then
			grid.refreshStates()
		end
		if compact then
			if detailWindow == nil then
				detailWindow = Kit.window({
					title = "Dino",
					name = "DinoDetails",
					layer = "overlay",
					width = 470,
					height = 620,
				})
				detailPanel = DinoPanel.new(ctx, {
					parent = detailWindow.content,
					size = UDim2.fromScale(1, 1),
				})
			end
			detailPanel.show(State.getDino(dino.uid))
			detailWindow.open()
		elseif panel then
			panel.show(State.getDino(dino.uid))
		end
	end

	---------------------------------------------------------------------------
	-- Mehrfach verkaufen (Filter-Verkauf)
	---------------------------------------------------------------------------
	local function openBulkSell()
		local chosen: { [string]: boolean } = {}
		for _, id in SETTINGS.bulkDefaultRarities do
			chosen[id] = true
		end
		local infoLabel = nil
		local dialog = nil
		local token = 0
		local lastFilter = nil

		local function currentFilter()
			local list = {}
			for _, def in Rarities.list do
				if chosen[def.id] then
					table.insert(list, def.id)
				end
			end
			return { rarities = list, variants = { "None" }, includeHybrids = false, keepLeveled = true }
		end

		local function queryPreview()
			token += 1
			local mine = token
			local filter = currentFilter()
			lastFilter = filter
			if #filter.rarities == 0 then
				infoLabel.Text = "Wähle mindestens eine Seltenheit."
				dialog.setConfirmEnabled(false)
				return
			end
			infoLabel.Text = "Prüfe ..."
			dialog.setConfirmEnabled(false)
			task.delay(SETTINGS.bulkPreviewDelay, function()
				if mine ~= token then
					return
				end
				local ok, preview = Remotes.invoke("Inventory", "PreviewSell", "filter", filter)
				if mine ~= token or infoLabel == nil or infoLabel.Parent == nil then
					return
				end
				if ok and type(preview) == "table" then
					local count = preview.count or 0
					local _, currencyName = State.getCurrency()
					currencyName = preview.currencyName or currencyName
					if count > 0 then
						local total = tonumber(preview.total) or 0
						if total > 0 then
							infoLabel.Text = `{Kit.fmt.int(count)} Dinos werden verkauft, du bekommst {Kit.fmt.int(total)} {currencyName}.`
						else
							-- Gewöhnlich bis Selten bringen keine Fossilien: Verkauf macht nur Platz frei.
							infoLabel.Text = `{Kit.fmt.int(count)} Dinos werden freigegeben. Das macht Platz, bringt aber keine {currencyName}.`
						end
						dialog.setConfirmEnabled(true)
					else
						infoLabel.Text = "Keine passenden Dinos zum Verkaufen."
					end
				else
					infoLabel.Text = "Die Vorschau ist gerade nicht möglich."
				end
			end)
		end

		dialog = Kit.confirm({
			title = "Mehrfach verkaufen",
			message = "Verkauft alle Dinos der gewählten Seltenheiten. Dinos mit Variante, Hybride, Dinos mit Level über 1 und geschützte Dinos (Team, Begleiter, Park, Favorit, gesperrt) bleiben erhalten.",
			confirmText = "Verkaufen",
			kind = "danger",
			confirmEnabled = false,
			width = 520,
			build = function(container)
				local row = Kit.new("Frame", {
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					list = { dir = "H", gap = 6, wrap = true },
				}, container)
				for index, def in Rarities.list do
					Kit.chip({
						parent = row,
						text = def.displayName,
						color = def.color,
						selected = chosen[def.id] == true,
						layoutOrder = index,
						onToggle = function(on)
							chosen[def.id] = on
							queryPreview()
						end,
					})
				end
				infoLabel = Kit.label({
					parent = container,
					text = "",
					color = Theme.colors.currency,
					bold = true,
				})
			end,
			onConfirm = function()
				if lastFilter then
					Remotes.fire("Inventory", "SellFiltered", lastFilter)
				end
			end,
		})
		queryPreview()
	end

	---------------------------------------------------------------------------
	-- Aufbau
	---------------------------------------------------------------------------
	local content = win.content
	local toolbarHeight = 36 + 6 + 34
	local toolbar = Kit.new("Frame", {
		Name = "Toolbar",
		Size = UDim2.new(1, 0, 0, toolbarHeight),
		list = { dir = "V", gap = 6 },
	}, content)

	local row1 = Kit.new("Frame", {
		Name = "Row1",
		Size = UDim2.new(1, 0, 0, 36),
		LayoutOrder = 1,
		list = { dir = "H", gap = 8, va = "Center" },
	}, toolbar)
	Kit.textBox({
		parent = row1,
		placeholder = "Suchen ...",
		size = UDim2.fromOffset(if compact then 150 else SETTINGS.searchWidth, 36),
		layoutOrder = 1,
		maxLength = 30,
		onChanged = function(text)
			search = text
			task.delay(SETTINGS.searchDebounce, function()
				if search == text then
					refreshList()
				end
			end)
		end,
	})
	sortButton = Kit.button({
		parent = row1,
		text = "Sortierung: " .. SORTS[1].text,
		width = if compact then 150 else 190,
		height = 36,
		layoutOrder = 2,
		textSize = Theme.textSize.small + 1,
		onClick = function()
			sortIndex = sortIndex % #SORTS + 1
			Kit.setButton(sortButton, { text = "Sortierung: " .. SORTS[sortIndex].text })
			refreshList()
		end,
	})
	Kit.button({
		parent = row1,
		text = "Mehrfach verkaufen",
		style = "danger",
		width = if compact then 150 else 170,
		height = 36,
		layoutOrder = 3,
		textSize = Theme.textSize.small + 1,
		onClick = openBulkSell,
	})
	countLabel = Kit.new("TextLabel", {
		Name = "Count",
		Size = UDim2.fromOffset(120, 36),
		LayoutOrder = 4,
		Text = "",
		TextColor3 = Theme.colors.textDim,
		TextSize = Theme.textSize.small + 1,
	}, row1)

	-- Platz-Anzeige oben rechts in der Titelleiste
	slotLabel = Kit.new("TextLabel", {
		Name = "Slots",
		Size = UDim2.fromOffset(130, 36),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Right,
		Font = Theme.font.bold,
		TextColor3 = Theme.colors.textDim,
		TextSize = Theme.textSize.body,
	}, win.headerRight)

	local chipRow = Kit.new("ScrollingFrame", {
		Name = "Chips",
		Size = UDim2.new(1, 0, 0, 34),
		LayoutOrder = 2,
		ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollBarThickness = 0,
		list = { dir = "H", gap = 6, va = "Center" },
	}, toolbar)
	for index, def in Rarities.list do
		Kit.chip({
			parent = chipRow,
			text = def.displayName,
			color = def.color,
			layoutOrder = index,
			onToggle = function(on)
				rarityFilter[def.id] = on
				refreshList()
			end,
		})
	end
	Kit.chip({
		parent = chipRow,
		text = "Varianten",
		color = Theme.colors.warning,
		layoutOrder = 20,
		onToggle = function(on)
			onlyVariants = on
			refreshList()
		end,
	})
	Kit.chip({
		parent = chipRow,
		text = "Hybride",
		color = Color3.fromRGB(110, 220, 230),
		layoutOrder = 21,
		onToggle = function(on)
			onlyHybrids = on
			refreshList()
		end,
	})
	Kit.chip({
		parent = chipRow,
		text = "Favoriten",
		color = Color3.fromRGB(255, 210, 90),
		layoutOrder = 22,
		onToggle = function(on)
			onlyFavorites = on
			refreshList()
		end,
	})

	local body = Kit.new("Frame", {
		Name = "Body",
		Position = UDim2.fromOffset(0, toolbarHeight + 6),
		Size = UDim2.new(1, 0, 1, -(toolbarHeight + 6)),
	}, content)

	local detailWidth = math.clamp(math.floor(Kit.getViewport().X * 0.3), SETTINGS.detailWidthMin, SETTINGS.detailWidth)
	if compact then
		grid = CardGrid.new(ctx, {
			parent = body,
			size = UDim2.fromScale(1, 1),
			small = true,
			emptyText = "Keine Dinos gefunden.",
			onClick = select,
			isSelected = function(item)
				return item.uid == selectedUid
			end,
		})
	else
		grid = CardGrid.new(ctx, {
			parent = body,
			size = UDim2.new(1, -(detailWidth + 10), 1, 0),
			small = false,
			emptyText = "Keine Dinos gefunden.",
			onClick = select,
			isSelected = function(item)
				return item.uid == selectedUid
			end,
		})
		panel = DinoPanel.new(ctx, {
			parent = body,
			position = UDim2.new(1, -detailWidth, 0, 0),
			size = UDim2.new(0, detailWidth, 1, 0),
		})
	end

	State.on("inventory", function()
		if win.isOpen() then
			refreshList(true)
		else
			dirty = true
		end
	end)
	State.on("team", function()
		if win.isOpen() and panel then
			panel.refresh()
		end
	end)

	handle.open = function(args)
		if args and type(args.select) == "string" then
			selectedUid = args.select
		end
		win.open()
		if dirty then
			dirty = false
		end
		refreshList()
		if selectedUid and State.getDino(selectedUid) and compact == false and panel then
			panel.show(State.getDino(selectedUid))
		end
	end
	handle.close = function()
		win.close()
		if detailWindow then
			detailWindow.close()
		end
	end
	handle.isOpen = win.isOpen
	return handle
end
