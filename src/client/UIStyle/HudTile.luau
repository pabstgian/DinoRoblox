--!nonstrict
--[[
	UIStyle/HudTile.luau – die HUD-Kachel (22.12.2026, Wunsch des Nutzers: rechts genau die gleichen Knöpfe wie links).
	Links baut MenuController/Hud damit Shop, Inventar, Team …; rechts Free Dino, Season Pass, Christmas, Codes, Friends und
	unten rechts Reindeer und Sleigh. Aussehen und Masse stehen nur hier.

	    HudTile.metrics()                              { button, gapX, gapY, cols, compact, touch } in virtuellen Pixeln
	    HudTile.new(parent, def, m, position, onClick) def = { name, label, icon, color, upright? }
	        -> { button, body, icon, caption, sweep, side, setAccent(farbe, stärke?), setCaption(text, farbe?) }
	    HudTile.note(tile, text, color?)               Schrift oben rechts auf der Kachel (wie die Prozente am Rebirth)
	    HudTile.pill(tile, color)                      grosses farbiges Schild oben rechts für eine Zahl -> frame, label
	    HudTile.key(tile, text)                        Taste oben links (nur PC)
	    HudTile.fit(root, side)                        Faktor, mit dem eine Kachel so gross ist wie links
	    HudTile.dock(root)                             Raster rechts: add(id, reihe, tile), show(id, sichtbar)

	Das Raster rechts beginnt am PC auf der Höhe der linken Kacheln, mit offener Tutorial-Tafel darunter. Es bleibt in
	der Ei-Vorschau stehen und ist nur im Kampf weg.
]]

local Players = game:GetService("Players")

local UI = require(script.Parent:WaitForChild("Kit"))
local Theme = UI.Theme
local C = Theme.colors

local HudTile = {}

local SIZES = {
	button = Theme.sizes.hudSideButton,
	buttonCompact = Theme.sizes.hudSideButtonCompact,
	buttonTouch = 47,
	gapX = 14, gapXCompact = 12, gapXTouch = 10,
	gapY = 16, gapYCompact = 14, gapYTouch = 11,
	cols = 2,
}
local DOCK = {
	--- Rand rechts und Abstand unter der Tutorial-Tafel
	margin = 16, marginTouch = 12, gap = 14,
	--- Oberkante am Handy (Anteil der Höhe), falls darüber nichts steht: dort liegt der Meteor-Timer
	topTouch = 0.122,
	--- tiefer geht es am Handy nicht (Sprungtaste); mit der Tutorial-Tafel darf die erste Reihe etwas tiefer
	bottomTouch = 0.68, bottomTouchFirst = 0.8,
}

function HudTile.metrics()
	local compact, touch = UI.isCompact(), UI.isTouch()
	local function pick(normal, small, thumb)
		return if touch then thumb elseif compact then small else normal
	end
	return {
		compact = compact, touch = touch, cols = SIZES.cols,
		button = pick(SIZES.button, SIZES.buttonCompact, SIZES.buttonTouch),
		gapX = pick(SIZES.gapX, SIZES.gapXCompact, SIZES.gapXTouch),
		gapY = pick(SIZES.gapY, SIZES.gapYCompact, SIZES.gapYTouch),
	}
end

local function pairOf(color)
	return if type(color) == "table" then color else Theme.families[color] or Theme.buttons[color] or Theme.buttons.info
end

local function shade(accent, strength)
	return C.panelTop:Lerp(accent.top, strength), C.panelBottom:Lerp(accent.bottom, math.max(0, strength - 0.36))
end

--- Gleiche dunkle Fassung für alle Icons. Nur das Motiv und sein Lichtakzent wechseln.
function HudTile.new(parent, def, m, position, onClick)
	local side = m.button
	local radius = math.round(side * 0.18)
	local top, bottom = shade(pairOf(def.color), 0.36)
	local button = UI.new("TextButton", {
		Name = def.name,
		Position = position,
		Size = UDim2.fromOffset(side, side),
		ZIndex = 2,
		textStroke = false,
	}, parent)
	button:SetAttribute("AutoClickSound", false)
	local body = UI.new("Frame", {
		Name = "Body",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromScale(1, 0.93),
		BackgroundColor3 = C.white,
		BackgroundTransparency = 0.22,
		gradient = { top = top, bottom = bottom },
		corner = radius,
		stroke = { color = C.outline, thickness = Theme.stroke.button },
	}, button)
	local gradient = body:FindFirstChildOfClass("UIGradient")
	UI.new("Frame", {
		Name = "Rim",
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		corner = radius - 2,
		stroke = { color = C.white, thickness = 2, transparency = 0.76 },
	}, body)
	local icon = UI.icon(def.icon, math.floor(side * 0.88), button, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Rotation = if def.upright then 0 else -5,
		ZIndex = 4,
	})
	local caption = UI.text({
		Name = "Caption",
		text = def.label,
		font = "title",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.88),
		Size = UDim2.new(1, m.gapX - 6, 0, math.round(side * 0.31)),
		TextScaled = true,
		textStroke = math.max(1.7, side * 0.038),
		ZIndex = 5,
	}, button)
	local sweep = UI.fx.sweep(body, radius)
	UI.fx.interactive(button, button, sweep)
	local tile = { button = button, body = body, icon = icon, caption = caption, sweep = sweep, side = side }
	button.Activated:Connect(function()
		UI.sound("click")
		if onClick then
			onClick(button)
		end
	end)
	--- Lichtakzent wechseln. strength: 0.36 = normal, grösser = kräftig gefärbt (an, abholen).
	function tile.setAccent(color, strength)
		local a, b = shade(pairOf(color), strength or 0.36)
		gradient.Color = ColorSequence.new(a, b)
	end
	function tile.setCaption(text, color)
		caption.Text = text
		caption.TextColor3 = color or C.text
	end
	return tile
end

function HudTile.note(tile, text, color)
	local side = tile.side
	return UI.text({
		Name = "Note", text = text, font = "title", size = math.floor(side * 0.29), color = color or C.white,
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 4, 0, 3), Size = UDim2.fromOffset(0, math.floor(side * 0.42)),
		AutomaticSize = Enum.AutomaticSize.X, Rotation = -5, ZIndex = 11, textStroke = math.max(2, math.floor(side * 0.05)),
	}, tile.button)
end

--- 22.12.2026 (Wunsch des Nutzers: die Zahl der Geschenke war kaum zu sehen): Schild mit fester Farbe, wächst mit der Zahl
--- nach links.
function HudTile.pill(tile, color)
	local side = tile.side
	local h, pad = math.round(side * 0.42), math.round(side * 0.13)
	local pair = pairOf(color)
	local frame = UI.new("Frame", {
		Name = "Pill", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, math.round(side * 0.13), 0, math.round(side * 0.05)),
		Size = UDim2.fromOffset(0, h), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.white, BackgroundTransparency = 0,
		gradient = { top = pair.top, bottom = pair.bottom }, corner = math.round(h / 2),
		stroke = { color = C.outline, thickness = math.max(2, side * 0.045) }, ZIndex = 11,
	}, tile.button)
	UI.new("UISizeConstraint", { MinSize = Vector2.new(h, h) }, frame)
	UI.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center }, frame)
	UI.new("UIPadding", { PaddingLeft = UDim.new(0, pad), PaddingRight = UDim.new(0, pad) }, frame)
	local label = UI.text({
		Name = "Text", text = "", font = "title", size = math.round(side * 0.35), color = C.white, Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X, ZIndex = 12, textStroke = math.max(2, side * 0.045),
	}, frame)
	return frame, label
end

function HudTile.key(tile, text)
	local s = math.round(tile.side * 0.34)
	local cap = UI.new("Frame", {
		Name = "Key", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(s * 0.2, s * 0.3), Size = UDim2.fromOffset(s, s),
		BackgroundColor3 = C.white, gradient = { top = Color3.fromHex("#3B4262"), bottom = Color3.fromHex("#1B1F33") }, corner = math.round(s * 0.28),
		stroke = { color = C.outline, thickness = 2 }, ZIndex = 11,
	}, tile.button)
	UI.text({
		Name = "Text", text = text, font = "title", color = C.white, TextScaled = true, textStroke = 1.5,
		Position = UDim2.fromScale(0.1, 0.12), Size = UDim2.fromScale(0.8, 0.76), ZIndex = 12,
	}, cap)
	return cap
end

--- Raster links (MenuController/Hud)
local function leftMenu(root)
	local hud = root:FindFirstChild("Hud")
	local layout = hud and hud:FindFirstChild("Layout")
	return layout and layout:FindFirstChild("Menu")
end

function HudTile.fit(root, side)
	local menu = leftMenu(root)
	local scale = menu and menu:FindFirstChild("FitScale")
	return (if scale then scale.Scale else 1) * HudTile.metrics().button / side
end

local function tutorialPanel(player)
	local gui = player.PlayerGui:FindFirstChild("DinoTutorial")
	local root = gui and gui:IsA("ScreenGui") and gui.Enabled and gui:FindFirstChild("Root")
	local panel = root and root.Visible and root:FindFirstChild("Panel")
	return if panel and panel.Visible and panel.AbsoluteSize.Y > 10 then panel else nil
end

local docks = {}
function HudTile.dock(root)
	local existing = docks[root]
	if existing then
		return existing
	end
	local player = Players.LocalPlayer
	local m = HudTile.metrics()
	local side = m.button
	local frame = UI.new("Frame", {
		Name = "RightMenu", AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(2 * side + m.gapX, side), ZIndex = 2,
	}, root)
	local fit = UI.new("UIScale", { Name = "FitScale" }, frame)
	local entries = {}
	local dock = { frame = frame, metrics = m }

	local function layout()
		if player:GetAttribute("InBattle") == true or player:GetAttribute("BattleViewOpen") == true then
			frame.Visible = false
			return
		end
		local touch = UI.isTouch()
		local scale = math.max(UI.getScale(), 0.01)
		local height = root.AbsoluteSize.Y / scale
		local k = HudTile.fit(root, side)
		local tile, cell = side * k, (side + m.gapY) * k
		local tutorial = tutorialPanel(player)
		local top
		if tutorial then
			top = (tutorial.AbsolutePosition.Y + tutorial.AbsoluteSize.Y - root.AbsolutePosition.Y) / scale + DOCK.gap
		elseif touch then
			top = height * DOCK.topTouch
		else
			local menu = leftMenu(root)
			top = if menu then menu.Position.Y.Offset else height * 0.26
		end
		local limit = if touch then height * DOCK.bottomTouch else height - 12
		local rows = math.floor((limit - top - tile) / cell) + 1
		if rows < 1 then
			rows = if touch and top + tile > height * DOCK.bottomTouchFirst then 0 else 1
			top = math.min(top, height - tile - 12)
		end
		local list = {}
		for _, entry in entries do
			if entry.shown then
				table.insert(list, entry)
			else
				entry.tile.button.Visible = false
			end
		end
		table.sort(list, function(a, b)
			return a.order < b.order
		end)
		-- Passt es am Handy nicht untereinander (Aufgaben-Tafel offen), wächst das Raster nach links
		local columns = if touch and rows > 0 then math.max(2, math.ceil(#list / rows)) else 2
		for i, entry in list do
			local row, column = (i - 1) // columns, (i - 1) % columns
			column += math.max(0, (row + 1) * columns - #list) -- eine angefangene Reihe steht am Rand
			column -= columns - 2
			entry.tile.button.Position = UDim2.fromOffset(column * (side + m.gapX), row * (side + m.gapY))
			entry.tile.button.Visible = row < rows
		end
		fit.Scale = k
		frame.Position = UDim2.new(1, -(if touch then DOCK.marginTouch else DOCK.margin), 0, math.round(top))
		frame.Visible = rows > 0
	end
	dock.layout = layout

	function dock.add(id, orderIndex, tile)
		entries[id] = { order = orderIndex, tile = tile, shown = false }
		tile.button.Visible = false
	end
	function dock.show(id, visible)
		local entry = entries[id]
		if entry and entry.shown ~= (visible == true) then
			entry.shown = visible == true
			layout()
		end
	end

	for _, name in { "InBattle", "BattleViewOpen" } do
		player:GetAttributeChangedSignal(name):Connect(layout)
	end
	UI.onViewport(layout)
	docks[root] = dock
	-- Die Tutorial-Tafel kommt, wächst und geht: regelmässig nachziehen (billig)
	task.spawn(function()
		while frame.Parent do
			local ok, err = pcall(layout)
			if not ok then
				warn("[HudTile] " .. tostring(err))
				task.wait(5)
			end
			task.wait(0.25)
		end
		docks[root] = nil
	end)
	return dock
end

return HudTile
