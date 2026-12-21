--!nonstrict
--[[
	UIStyle/Screens/Inventar/DinoGrid.luau – Virtuelles Raster mit mitwachsenden Karten (Phase 2 UI, Agent INVENTAR,
	09.12.2026).

	Wie Kit.grid (Ring-Puffer: nur sichtbare Zellen plus eine Reihe Puffer; eine Reihe, die oben verschwindet, wandert
	nach unten und bekommt neue Daten; Scroll-Lage über einen Anker-Frame, unabhängig von UIScale), aber die Zellen
	wachsen mit dem Fenster:
	  Spalten   = gerundet ((Innenbreite + Abstand) / (Wunschbreite + Abstand)), begrenzt auf minColumns..maxColumns
	  Zellbreite = Innenbreite verteilt auf die Spalten (Karten füllen die ganze Breite), Höhe = Breite × aspect
	  Innenbreite = Breite − reservierte Scrollleiste − 2 × Rand
	Die Scrollleiste hat immer ihren Platz (DinoGrid.SCROLLBAR), damit nichts springt, wenn sie erscheint.
	So hat das Inventar auf dem PC grosse Karten (5 Spalten wie Referenz 04_Inventar) und auf dem Handy mehr kleine.
	Mit hunderten Dinos gibt es trotzdem nur ein paar Dutzend Karten (und höchstens so viele 3D-Bilder).

	    local grid = DinoGrid.new({ parent = field, targetWidth = 172, makeCell = function(parent)
	        return DinoCards.cell({ parent = parent, onClick = open })
	    end, emptyText = "Keine Dinos gefunden." })
	    grid.setItems(dinos, keepScroll)   grid.refreshStates()   grid.scrollToTop()   grid.columns()
]]

local UIStyle = script.Parent.Parent.Parent
local Kit = require(UIStyle.Kit)
local Theme = require(UIStyle.Theme)

local DinoGrid = {}

local ANCHOR_HEIGHT = 100
--- Rechts reservierte Breite für die Scrollleiste (Leiste 8 + Luft).
DinoGrid.SCROLLBAR = 10

--- Spalten und Zellbreite für eine Rasterbreite `w` (virtuelle Pixel). Gleiche Formel im Python-Nachbau.
function DinoGrid.metrics(w: number, targetWidth: number, gap: number, pad: number, minColumns: number?, maxColumns: number?): (number, number)
	local inner = w - DinoGrid.SCROLLBAR - 2 * pad
	local cols = math.floor((inner + gap) / (targetWidth + gap) + 0.5)
	cols = math.max(minColumns or 1, math.min(maxColumns or 99, cols))
	cols = math.max(1, cols)
	local cellW = math.floor((inner - (cols - 1) * gap) / cols)
	return cols, cellW
end

--- opts: parent, size (UDim2), position, zIndex, name, targetWidth (Zahl oder function() -> Zahl), aspect (Höhe/Breite,
--- Standard Kartenform), gap, pad, minColumns, maxColumns, makeCell(parent) -> { button, set(item), setWidth?(w),
--- refresh?() }, emptyText.
function DinoGrid.new(opts: { [string]: any })
	local gap: number = opts.gap or Theme.sizes.cardGap
	local pad: number = opts.pad or Theme.spacing.s
	local aspect: number = opts.aspect or (Theme.sizes.cardHeight / Theme.sizes.cardWidth)
	local items: { any } = {}
	local pool: { any } = {}
	local slotIndex: { [number]: number } = {}
	local cols, cellW, cellH = 1, 0, 0
	local appliedW = -1
	local lastNeed = 0

	local scroll: ScrollingFrame = Kit.new("ScrollingFrame", {
		Name = opts.name or "DinoGrid",
		Size = opts.size or UDim2.fromScale(1, 1),
		Position = opts.position or UDim2.new(),
		BackgroundTransparency = 1,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = Theme.colors.fieldStroke,
		VerticalScrollBarInset = Enum.ScrollBarInset.None,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ClipsDescendants = true,
		ZIndex = opts.zIndex or 1,
	}, opts.parent)
	local anchor: Frame = Kit.new("Frame", {
		Name = "Anchor",
		Size = UDim2.fromOffset(1, ANCHOR_HEIGHT),
		BackgroundTransparency = 1,
	}, scroll)
	local empty: TextLabel = Kit.text({
		Name = "Empty",
		text = opts.emptyText or "There is nothing here yet.",
		size = Theme.textSize.body + 1,
		color = Theme.colors.textDim,
		Position = UDim2.fromOffset(10, 16),
		Size = UDim2.new(1, -20, 0, 60),
		TextWrapped = true,
		Visible = false,
		ZIndex = (opts.zIndex or 1) + 1,
	}, scroll)

	local function targetWidth(): number
		local t = opts.targetWidth
		if type(t) == "function" then
			return t()
		end
		return t or Theme.sizes.cardWidth
	end

	local function refresh()
		local k = anchor.AbsoluteSize.Y / ANCHOR_HEIGHT
		if k <= 0 then
			return
		end
		local w = scroll.AbsoluteSize.X / k
		local h = scroll.AbsoluteSize.Y / k
		if w < 20 or h < 20 then
			return
		end
		cols, cellW = DinoGrid.metrics(w, targetWidth(), gap, pad, opts.minColumns, opts.maxColumns)
		cellH = math.floor(cellW * aspect)
		local rowH = cellH + gap
		local rows = math.ceil(#items / cols)
		scroll.CanvasSize = UDim2.fromOffset(0, math.max(0, 2 * pad + rows * rowH - gap))
		empty.Visible = #items == 0
		local scrollY = (scroll.AbsolutePosition.Y - anchor.AbsolutePosition.Y) / k
		local first = math.max(0, math.floor((scrollY - pad) / rowH))
		local visibleRows = math.ceil(h / rowH) + 1
		local need = cols * visibleRows
		if need ~= lastNeed then
			lastNeed = need
			table.clear(slotIndex)
		end
		while #pool < need do
			local made = opts.makeCell(scroll)
			made.button.Visible = false
			table.insert(pool, made)
			appliedW = -1
		end
		if cellW ~= appliedW then
			appliedW = cellW
			for _, c in pool do
				if c.setWidth then
					c.setWidth(cellW)
				end
			end
		end
		local inner = w - DinoGrid.SCROLLBAR - 2 * pad
		local x0 = pad + math.floor((inner - (cols * (cellW + gap) - gap)) / 2)
		local used: { [number]: boolean } = {}
		for index = first * cols, first * cols + need - 1 do
			local slot = (index % need) + 1
			local item = items[index + 1]
			local c = pool[slot]
			used[slot] = true
			if item == nil then
				c.button.Visible = false
				slotIndex[slot] = nil
			else
				if slotIndex[slot] ~= index then
					slotIndex[slot] = index
					c.set(item)
				end
				local row = index // cols
				local col = index % cols
				c.button.Position = UDim2.fromOffset(x0 + col * (cellW + gap), pad + row * rowH)
				c.button.Visible = true
			end
		end
		for slot, c in pool do
			if not used[slot] then
				c.button.Visible = false
				slotIndex[slot] = nil
			end
		end
	end

	local connections = {
		scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(refresh),
		scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh),
		anchor:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh),
	}

	return {
		frame = scroll,
		--- Neue Liste. keepScroll = true: Scroll-Lage bleibt (z. B. nach einem Inventar-Update).
		setItems = function(list: { any }, keepScroll: boolean?)
			items = list
			table.clear(slotIndex) -- alle sichtbaren Zellen neu befüllen (Karte behält ihr 3D-Modell bei gleichem Dino)
			if not keepScroll then
				scroll.CanvasPosition = Vector2.zero
			end
			refresh()
		end,
		getItems = function()
			return items
		end,
		--- Nur Zustand der sichtbaren Zellen neu (gewählt, abgedunkelt, Marken), ohne neue Daten.
		refreshStates = function()
			for slot, c in pool do
				if slotIndex[slot] ~= nil and c.refresh then
					c.refresh()
				end
			end
		end,
		refresh = refresh,
		scrollToTop = function()
			scroll.CanvasPosition = Vector2.zero
		end,
		columns = function()
			return cols
		end,
		cellSize = function()
			return Vector2.new(cellW, cellH)
		end,
		setEmptyText = function(text: string)
			empty.Text = text
		end,
		destroy = function()
			for _, c in connections do
				c:Disconnect()
			end
			scroll:Destroy()
		end,
	}
end

return DinoGrid
