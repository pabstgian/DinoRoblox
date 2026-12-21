--!strict
--[[
	UIStyle/Kit/Grid.luau – Raster mit Kartenwiederverwendung (virtuell) und einfache Scrollliste.

	Kit.grid: Es gibt nur so viele Karten, wie sichtbar sind (plus eine Reihe Puffer). Beim Scrollen wandert eine
	Reihe, die oben verschwindet, nach unten (Ring-Puffer: Index % Pool). Nur diese Karten bekommen neue Daten,
	die anderen bleiben unberührt. So scrollt das Inventar auch mit hunderten Dinos flüssig, und es gibt nie mehr
	als ein paar Dutzend 3D-Bilder.

	Die Scroll-Lage wird über einen Anker-Frame in absoluten Pixeln gemessen und in virtuelle Pixel umgerechnet.
	Damit stimmt die Rechnung unabhängig davon, wie UIScale (Gerät, Öffnen-Animation) auf CanvasPosition wirkt.

	    local grid = Kit.grid({ parent = body, cell = Vector2.new(124, 152), makeCell = function(parent)
	        return Kit.card({ parent = parent, onClick = onCard })
	    end })
	    grid.setItems(dinos)
]]

local Base = require(script.Parent.Base)
local Theme = require(script.Parent.Parent.Theme)

local Grid = {}

export type Cell = { button: GuiObject, set: (item: any) -> () }

export type GridHandle = {
	frame: ScrollingFrame,
	setItems: (items: { any }) -> (),
	getItems: () -> { any },
	refresh: () -> (),
	scrollToTop: () -> (),
	columns: () -> number,
	destroy: () -> (),
}

local ANCHOR_HEIGHT = 100

--- Virtuelles Raster. opts: parent, size (UDim2), position, cell (Vector2), gap, pad, makeCell(parent) -> Cell,
--- emptyText, zIndex.
function Grid.new(opts: { [string]: any }): GridHandle
	local cell: Vector2 = opts.cell or Vector2.new(Theme.sizes.cardWidth, Theme.sizes.cardHeight)
	local gap: number = opts.gap or Theme.sizes.cardGap
	local pad: number = opts.pad or Theme.spacing.s
	local items: { any } = {}
	local pool: { Cell } = {}
	local slotIndex: { [number]: number } = {}
	local cols = 1

	local scroll: ScrollingFrame = Base.new("ScrollingFrame", {
		Name = "Grid",
		Size = opts.size or UDim2.fromScale(1, 1),
		Position = opts.position,
		BackgroundTransparency = 1,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = Theme.colors.fieldStroke,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		ZIndex = opts.zIndex or 1,
	}, opts.parent)
	local anchor: Frame = Base.new("Frame", {
		Name = "Anchor",
		Size = UDim2.fromOffset(1, ANCHOR_HEIGHT),
		BackgroundTransparency = 1,
	}, scroll)
	local empty: TextLabel = Base.text({
		Name = "Empty",
		text = opts.emptyText or "There is nothing here yet.",
		size = Theme.textSize.large,
		Size = UDim2.new(1, 0, 0, 80),
		Visible = false,
		ZIndex = (opts.zIndex or 1) + 1,
	}, scroll)

	local function refresh()
		local k = anchor.AbsoluteSize.Y / ANCHOR_HEIGHT
		if k <= 0 then
			return
		end
		local w = scroll.AbsoluteWindowSize.X / k
		local h = scroll.AbsoluteWindowSize.Y / k
		cols = math.max(1, math.floor((w - 2 * pad + gap) / (cell.X + gap)))
		local rowH = cell.Y + gap
		local rows = math.ceil(#items / cols)
		scroll.CanvasSize = UDim2.fromOffset(0, math.max(0, 2 * pad + rows * rowH - gap))
		empty.Visible = #items == 0
		local scrollY = (scroll.AbsolutePosition.Y - anchor.AbsolutePosition.Y) / k
		local first = math.max(0, math.floor((scrollY - pad) / rowH))
		local visibleRows = math.ceil(h / rowH) + 1
		local need = cols * visibleRows
		while #pool < need do
			local made: Cell = opts.makeCell(scroll)
			made.button.Visible = false
			table.insert(pool, made)
		end
		local x0 = math.floor((w - (cols * (cell.X + gap) - gap)) / 2)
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
				c.button.Position = UDim2.fromOffset(x0 + col * (cell.X + gap), pad + row * rowH)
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
		scroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(refresh),
		anchor:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh),
	}

	return {
		frame = scroll,
		setItems = function(list: { any })
			items = list
			table.clear(slotIndex) -- alle sichtbaren Karten neu befüllen (Karte behält ihr 3D-Modell bei gleichem Dino)
			refresh()
		end,
		getItems = function()
			return items
		end,
		refresh = refresh,
		scrollToTop = function()
			scroll.CanvasPosition = Vector2.zero
		end,
		columns = function()
			return cols
		end,
		destroy = function()
			for _, c in connections do
				c:Disconnect()
			end
			scroll:Destroy()
		end,
	}
end

--- Einfache senkrechte Scrollliste (wenige, unterschiedlich hohe Einträge, z. B. Store-Angebote).
function Grid.list(opts: { [string]: any }): ScrollingFrame
	return Base.new("ScrollingFrame", {
		Name = opts.name or "List",
		Size = opts.size or UDim2.fromScale(1, 1),
		Position = opts.position,
		BackgroundTransparency = 1,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = Theme.colors.fieldStroke,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		ZIndex = opts.zIndex or 1,
		list = { dir = "V", gap = opts.gap or Theme.spacing.m, ha = "Center" },
		pad = opts.pad or { l = 4, r = 4, t = 6, b = 6 },
	}, opts.parent)
end

return Grid
