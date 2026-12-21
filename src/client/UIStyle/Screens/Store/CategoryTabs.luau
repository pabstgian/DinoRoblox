--!nonstrict
-- Die Shop-Reiter teilen sich einen Hintergrund und genau einen Auswahlmarker.
local UI = require(script.Parent.Parent.Parent.Kit)
local Style = UI.Theme
local colors = Style.colors
local amber = Style.buttons.amber
local ink = colors.outline
local inset = 4

local function makeMarker()
	local marker = UI.new("Frame", {
		Name = "Selected",
		Position = UDim2.fromOffset(inset, 3),
		Size = UDim2.new(1, -2 * inset, 1, -6),
		BackgroundColor3 = amber.bottom:Lerp(ink, 0.26),
		corner = 9,
		stroke = { color = ink, thickness = 2 },
	})
	-- Spitze zum Angebot, mit der Fläche über dem inneren Teil der Kontur.
	UI.new("Frame", {
		Name = "Tip",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Rotation = 45,
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = colors.accent,
		corner = 3,
		stroke = { color = ink, thickness = 2 },
	}, marker)
	UI.new("Frame", {
		Name = "Face",
		Size = UDim2.new(1, 0, 1, -4),
		BackgroundColor3 = colors.white,
		ZIndex = 2,
		corner = 9,
		gradient = ColorSequence.new({
			ColorSequenceKeypoint.new(0, amber.top:Lerp(colors.white, 0.65)),
			ColorSequenceKeypoint.new(0.09, amber.top),
			ColorSequenceKeypoint.new(0.55, colors.accent),
			ColorSequenceKeypoint.new(1, amber.bottom),
		}),
	}, marker)
	return marker
end

return function(panel, items, onSelect)
	local column = UI.new("Frame", {
		Name = "TabColumn",
		BackgroundColor3 = colors.white,
		ZIndex = 3,
		corner = 14,
		stroke = { color = ink, thickness = Style.stroke.card },
		gradient = {
			-- 19.12.2026 (Wunsch des Nutzers): Mint statt Dunkelblau
			top = colors.field,
			bottom = colors.fieldStroke,
		},
	}, panel.body)
	local list = UI.new("ScrollingFrame", {
		Name = "Tabs",
		Position = UDim2.fromOffset(0, inset),
		ScrollBarThickness = 0,
		ElasticBehavior = Enum.ElasticBehavior.Never,
	}, column)
	-- Roblox blendet den Scrollbalken auf Touch-Geräten aus, sobald die Liste stillsteht.
	local track = UI.new("Frame", {
		Name = "Track",
		Position = UDim2.new(1, -6, 0, 12),
		Size = UDim2.new(0, 3, 1, -24),
		BackgroundColor3 = ink,
		BackgroundTransparency = 0.6,
		corner = Style.corner.round,
	}, column)
	local thumb = UI.new("Frame", {
		Name = "Thumb",
		BackgroundColor3 = colors.panelTop,
		corner = Style.corner.round,
	}, track)
	local function updateThumb()
		local height = list.AbsoluteCanvasSize.Y
		if track.Visible and height > 0 then
			thumb.Position = UDim2.fromScale(0, list.CanvasPosition.Y / height)
		end
	end
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(updateThumb)
	local marker = makeMarker()
	local rows = {}
	local active
	local visibleRows = #items

	for order, item in items do
		local button = UI.new("TextButton", {
			Name = "Tab_" .. item.id,
			LayoutOrder = order,
			textStroke = false,
		}, list)
		if order > 1 then
			UI.new("Frame", {
				Name = "Divider",
				Position = UDim2.fromOffset(10, 0),
				Size = UDim2.new(1, -20, 0, 1),
				BackgroundColor3 = colors.white,
				BackgroundTransparency = 0.7,
			}, button)
		end
		local content = UI.new("Frame", {
			Name = "Content",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			ZIndex = 3,
		}, button)
		local icon = UI.icon(item.icon, 32, content, { AnchorPoint = Vector2.new(0.5, 0.5) })
		local label = UI.text({
			Name = "Label",
			text = item.text,
			font = "title",
			AnchorPoint = Vector2.new(0, 0.5),
			TextScaled = true,
			textStroke = 1.7,
		}, content)
		rows[item.id] = { button = button, icon = icon, label = label }

		UI.fx.interactive(button, content)
		button.Activated:Connect(function()
			UI.sound("click")
			onSelect(item.id)
		end)
	end

	-- CanvasPosition ist in Bildschirmpixeln. Beim Öffnen skaliert die Tafel samt
	-- Scrollbereich, auch wenn sich die virtuelle Fenstergrösse nicht ändert.
	local function reveal()
		if not active or visibleRows == #items or not panel.isOpen() then
			return
		end
		local height = list.AbsoluteCanvasSize.Y / #items
		local order = active.button.LayoutOrder
		local minY = math.max(0, order - visibleRows) * height
		local maxY = (order - 1) * height
		list.CanvasPosition = Vector2.new(0, math.clamp(list.CanvasPosition.Y, minY, maxY))
		updateThumb()
	end
	list:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(reveal)

	local function layout(width: number, compact: boolean)
		local body = panel.body.Size.Y
		local viewHeight = math.max(1, panel.size().Y * body.Scale + body.Offset - 2 * inset)
		-- Beim Öffnen nur ganze Zeilen zeigen, auch auf flachen Handy-Bildschirmen.
		visibleRows = math.clamp(math.floor(viewHeight / Style.device.minTouchTarget), 1, #items)
		local rowHeight = viewHeight / visibleRows
		local scrolls = visibleRows < #items
		column.Size = UDim2.new(0, width, 1, 0)
		-- Platz für die Spitze neben der Spalte bzw. innen neben dem Scrollbalken.
		list.Size = UDim2.new(1, if scrolls then 0 else 8, 1, -2 * inset)
		list.CanvasSize = UDim2.fromOffset(0, rowHeight * #items)
		track.Visible = scrolls
		thumb.Size = UDim2.fromScale(1, visibleRows / #items)
		marker.Tip.Position = UDim2.new(1, if scrolls then -6 else -3, 0.5, -1)
		for _, row in rows do
			local button, label, icon = row.button, row.label, row.icon
			button.Position = UDim2.fromOffset(0, (button.LayoutOrder - 1) * rowHeight)
			button.Size = UDim2.fromOffset(width - (if scrolls then 8 else 0), rowHeight)
			local iconSize = if compact then math.clamp(rowHeight - 26, 21, 30) else 32
			icon.Size = UDim2.fromOffset(iconSize, iconSize)
			icon.Position = if compact then UDim2.new(0.5, 0, 0.5, -8) else UDim2.new(0, 24, 0.5, -1)
			if icon:IsA("TextLabel") then
				icon.TextSize = math.floor(iconSize * 0.86)
			end
			label.TextXAlignment = if compact then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
			label.Position = if compact then UDim2.new(0, 7, 0.5, iconSize / 2 - 1) else UDim2.new(0, 45, 0.5, -1)
			label.Size = if compact then UDim2.new(1, -14, 0, 15) else UDim2.new(1, -54, 0, 19)
		end
		reveal()
	end

	local function select(id: string)
		local row = rows[id]
		if not row or row == active then
			return
		end
		if active then
			active.label.TextColor3 = colors.text
			active.label.TextOutline.Enabled = true
		end
		active = row
		marker.Parent = row.button
		row.label.TextColor3 = ink
		row.label.TextOutline.Enabled = false
		reveal()
	end

	return { layout = layout, select = select }
end
