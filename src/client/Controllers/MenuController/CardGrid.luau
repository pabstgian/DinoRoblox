--!strict
--[[
	MenuController/CardGrid.luau – Raster aus Dino-Karten mit Seiten und Wiederverwendung (Agent 28).

	Unterschied zu Kit.pagedGrid: Wenn sich die Liste ändert (Inventar-Update nach Verkauf, Level-Up ...), werden
	vorhandene Karten wiederverwendet (nur aktualisiert), statt alle 3D-Vorschauen neu zu bauen. Neue Karten
	werden gebaut, entfernte zerstört. Das spart viel Arbeit auf dem Handy.

	    local grid = CardGrid.new(ctx, {
	        parent = frame, size = UDim2.fromScale(1, 1),
	        small = false,                       -- kleine Karten (Standard: Kit.isCompact())
	        keyOf = function(item) return item.uid end,          -- Standard: item.uid
	        onClick = function(item) ... end,
	        isSelected = function(item) return item.uid == selectedUid end,
	        isDimmed = function(item) return false end,
	        cardOptions = function(item) return { silhouette = true } end,   -- zusätzliche Kit.dinoCard-Optionen
	        emptyText = "Keine Dinos.",
	        pageSize = 24,
	    })
	    grid.setItems(list)          -- Liste von Dino-Tabellen (siehe Kit.dinoCard)
	    grid.refreshStates()         -- nur Auswahl/Abdunkelung neu prüfen
	    grid.destroy()
]]

local CardGrid = {}

export type Grid = {
	frame: Frame,
	scroll: ScrollingFrame,
	setItems: (items: { any }, keepPage: boolean?) -> (),
	refreshStates: () -> (),
	getPage: () -> number,
	getPageCount: () -> number,
	setPage: (page: number) -> (),
	getItems: () -> { any },
	destroy: () -> (),
}

-- UI-Stil-Runde 08.12.2026: Seiten-Leiste 44 hoch (Daumen), Seitenzahl gross "1 / 3", Kartenrand nicht abgeschnitten.
local NAV_HEIGHT = 44

--- Baut ein Karten-Raster. `ctx` enthält Kit und Theme (siehe MenuController/init.luau).
function CardGrid.new(ctx: any, opts: { [string]: any }): Grid
	local Kit = ctx.Kit
	local Theme = ctx.Theme

	local small: boolean = opts.small
	if small == nil then
		small = Kit.isCompact()
	end
	local cellWidth: number = if small then Theme.sizes.cardWidthSmall else Theme.sizes.cardWidth
	local cellHeight: number = if small then Theme.sizes.cardHeightSmall else Theme.sizes.cardHeight
	local keyOf: (item: any) -> string = opts.keyOf
		or function(item: any): string
			return tostring(item.uid)
		end

	local frame: Frame = Kit.new("Frame", {
		Name = "CardGrid",
		Size = opts.size or UDim2.fromScale(1, 1),
		Position = opts.position,
		LayoutOrder = opts.layoutOrder or 0,
	}, opts.parent)
	local scroll: ScrollingFrame = Kit.new("ScrollingFrame", {
		Name = "Scroll",
		Size = UDim2.new(1, 0, 1, -NAV_HEIGHT - 4),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		grid = { cell = Vector2.new(cellWidth, cellHeight), gap = Theme.spacing.s },
		pad = { l = 5, r = 8, t = 5, b = 5 },
	}, frame)
	local emptyLabel: TextLabel = Kit.new("TextLabel", {
		Name = "Empty",
		Size = UDim2.new(1, 0, 1, -NAV_HEIGHT),
		Text = opts.emptyText or "Nichts gefunden.",
		TextColor3 = Theme.colors.textDim,
		TextSize = Theme.textSize.large,
		Font = Theme.font.title,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = true,
		Visible = false,
	}, frame)
	local nav: Frame = Kit.new("Frame", {
		Name = "Nav",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, NAV_HEIGHT),
		list = { dir = "H", gap = Theme.spacing.m, ha = "Center", va = "Center" },
	}, frame)

	local items: { any } = {}
	local page = 1
	local cards: { [string]: { handle: any, item: any } } = {}
	local grid: any = { frame = frame, scroll = scroll }

	local function pageSize(): number
		if opts.pageSize then
			return opts.pageSize
		end
		if Kit.isMobile() or small then
			return Kit.Settings.pageSizeTouch
		end
		return Kit.Settings.pageSizePc
	end
	local function pageCount(): number
		return math.max(1, math.ceil(#items / pageSize()))
	end

	local pageLabel: TextLabel
	local prevButton: TextButton
	local nextButton: TextButton

	local function applyStates(entry: { handle: any, item: any })
		local selected = false
		if opts.isSelected then
			selected = opts.isSelected(entry.item) == true
		end
		entry.handle.setSelected(selected)
		local dimmed = false
		if opts.isDimmed then
			dimmed = opts.isDimmed(entry.item) == true
		end
		entry.handle.setDimmed(dimmed)
	end

	local function render()
		local count = pageCount()
		page = math.clamp(page, 1, count)
		local size = pageSize()
		local first = (page - 1) * size + 1
		local last = math.min(#items, page * size)

		local wanted: { [string]: boolean } = {}
		for index = first, last do
			wanted[keyOf(items[index])] = true
		end
		for key, entry in cards do
			if not wanted[key] then
				entry.handle.destroy()
				cards[key] = nil
			end
		end
		local order = 0
		for index = first, last do
			local item = items[index]
			local key = keyOf(item)
			order += 1
			local entry = cards[key]
			if entry then
				entry.item = item
				entry.handle.update(item)
				entry.handle.frame.LayoutOrder = order
			else
				local cardOpts: { [string]: any } = {
					parent = scroll,
					dino = item,
					small = small,
					layoutOrder = order,
					name = "Card_" .. key,
					onClick = function(current: any)
						if opts.onClick then
							opts.onClick(current)
						end
					end,
				}
				if opts.cardOptions then
					local extra = opts.cardOptions(item)
					if type(extra) == "table" then
						for name, value in extra do
							cardOpts[name] = value
						end
					end
				end
				local handle = Kit.dinoCard(cardOpts)
				entry = { handle = handle, item = item }
				cards[key] = entry
			end
			applyStates(entry :: any)
		end
		emptyLabel.Visible = #items == 0
		nav.Visible = count > 1
		scroll.Size = if count > 1 then UDim2.new(1, 0, 1, -NAV_HEIGHT - 4) else UDim2.fromScale(1, 1)
		pageLabel.Text = `{page} / {count}`
		Kit.setButton(prevButton, { enabled = page > 1 })
		Kit.setButton(nextButton, { enabled = page < count })
	end

	prevButton = Kit.button({
		parent = nav,
		text = "<",
		width = 64,
		height = 40,
		textSize = Theme.textSize.large,
		layoutOrder = 1,
		onClick = function()
			page -= 1
			scroll.CanvasPosition = Vector2.new(0, 0)
			render()
		end,
	})
	pageLabel = Kit.new("TextLabel", {
		Name = "PageLabel",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(90, 40),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Theme.font.title,
		TextSize = Theme.textSize.large,
		TextColor3 = Theme.colors.text,
	}, nav)
	nextButton = Kit.button({
		parent = nav,
		text = ">",
		width = 64,
		height = 40,
		textSize = Theme.textSize.large,
		layoutOrder = 3,
		onClick = function()
			page += 1
			scroll.CanvasPosition = Vector2.new(0, 0)
			render()
		end,
	})

	grid.setItems = function(newItems: { any }, keepPage: boolean?)
		items = newItems
		if not keepPage then
			page = 1
			scroll.CanvasPosition = Vector2.new(0, 0)
		end
		render()
	end
	grid.refreshStates = function()
		for _, entry in cards do
			applyStates(entry)
		end
	end
	grid.getPage = function(): number
		return page
	end
	grid.getPageCount = pageCount
	grid.setPage = function(newPage: number)
		page = newPage
		render()
	end
	grid.getItems = function(): { any }
		return items
	end
	grid.destroy = function()
		for key, entry in cards do
			entry.handle.destroy()
			cards[key] = nil
		end
		frame:Destroy()
	end

	render()
	return grid :: Grid
end

return CardGrid
