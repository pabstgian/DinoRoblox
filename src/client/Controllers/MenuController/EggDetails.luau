--!nonstrict
-- The detail menu is a view of one server quote. It never rolls or purchases a dinosaur.
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local Modules = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Modules")
local DinoBuilder = require(Modules:WaitForChild("DinoBuilder"))
local EggModel = require(Modules:WaitForChild("EggModel"))
local UIStyle = script.Parent.Parent.Parent:WaitForChild("UIStyle")
local UI = require(UIStyle:WaitForChild("Kit"))
local Aura = require(UIStyle:WaitForChild("Aura"))
local Discoveries = require(UIStyle:WaitForChild("EggDiscoveries"))
local Style = UI.Theme
local colors = Style.colors
local white, black, ink = colors.white, Color3.new(), colors.outline
local center = Vector2.new(0.5, 0.5)
local full = UDim2.fromScale(1, 1)
local rgb = Color3.fromRGB
local EggDetails = {}

local function place(obj, x, y, w, h)
	obj.Position = UDim2.fromOffset(math.round(x), math.round(y))
	obj.Size = UDim2.fromOffset(math.round(w), math.round(h))
end

local function label(parent, name, text, cap, color, align)
	local txt = UI.text({
		Name = name, text = text, color = color or white, font = "title", align = align,
		TextWrapped = false, TextScaled = true, textStroke = math.clamp(cap * 0.105, 1.4, 2.6),
		ZIndex = 6, Size = full,
	}, parent)
	UI.new("UITextSizeConstraint", { MaxTextSize = math.floor(cap * 1.5), MinTextSize = 1 }, txt)
	return txt
end

-- The hero and its tile agree. The full odds page retains four
-- decimal places past the first significant digit, including very rare rolls.
local function chance(p, precise)
	if not p then return "…" end
	if p <= 0 then return "0%" end
	local percent = p * 100
	local digits = math.clamp((if precise then 4 else 1) - math.min(0, math.floor(math.log10(percent))), if precise then 4 else 2, 15)
	local value = string.format("%." .. digits .. "f", percent)
	return value:gsub("0+$", ""):gsub("%.$", ""):gsub("%.", ",") .. "%"
end

local hidden = ColorSequence.new(rgb(136, 145, 163), rgb(55, 59, 78))
local function fillFor(rarity)
	local base = Style.rarityColor(rarity)
	local card = Style.cardColors(rarity)
	if rarity == "Common" then base = base:Lerp(Style.families.collect.top, 0.3) end
	if rarity == "Secret" then base = card.top:Lerp(Style.variants.Galaxy.color, 0.4) end
	return ColorSequence.new(base:Lerp(white, 0.28), card.bottom:Lerp(base, 0.22))
end

local function portrait(parent, hero)
	local radius = if hero then 13 else 9
	local face = UI.new("Frame", {
		Name = if hero then "Spotlight" else "Portrait", BackgroundColor3 = white, corner = radius,
		AnchorPoint = if not hero then center else nil, Position = if not hero then UDim2.fromScale(0.5, 0.5) else nil,
		Size = full, stroke = { color = ink, thickness = if hero then 2.5 else 1.8 },
	}, parent)
	local gradient = UI.new("UIGradient", { Color = hidden, Rotation = 90 }, face)
	local edge = UI.new("UIStroke", {
		Name = "Rim", Color = white, Transparency = 0.62, Thickness = 1.5,
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
	}, face)
	-- Small, static highlights. No motion or textures behind the silhouette.
	UI.new("Frame", {
		Name = "Shine", Size = full, BackgroundColor3 = white, corner = radius,
		gradient = { rotation = 29, transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.57, 1),
			NumberSequenceKeypoint.new(0.575, 0.9), NumberSequenceKeypoint.new(0.67, 0.9),
			NumberSequenceKeypoint.new(0.675, 1), NumberSequenceKeypoint.new(0.71, 1),
			NumberSequenceKeypoint.new(0.715, 0.93), NumberSequenceKeypoint.new(0.75, 0.93),
			NumberSequenceKeypoint.new(0.755, 1), NumberSequenceKeypoint.new(1, 1),
		}) },
	}, face)
	local stage = UI.new("Frame", { Name = "Stage", ZIndex = 2 }, face)
	if hero then Aura.glow(stage, white, 0.45, 1) end
	local shadow = Aura.glow(stage, ink, 0.55, 2)
	shadow.Size = UDim2.fromScale(0.64, 0.12)
	shadow.Position = UDim2.fromScale(0.5, 0.91)
	local art = UI.new("ViewportFrame", {
		Name = "Dino", Size = full, ImageColor3 = black, ZIndex = 3,
		Ambient = rgb(199, 201, 213), LightColor = rgb(255, 250, 238),
		LightDirection = Vector3.new(-0.4, -1, -0.6),
	}, stage)
	art.CurrentCamera = UI.new("Camera", { FieldOfView = 30 }, art)
	return { face = face, stage = stage, art = art, gradient = gradient, edge = edge }
end

-- Like the stand portraits, fit the visible mesh extents, not the off-center pivot.
-- Keep the framing independent of animated panel scale and recompute on resize only.
local angle = CFrame.lookAt(Vector3.zero, Vector3.new(0.75, -0.35, 1))
local function frameModel(slot)
	if not slot.model then return end
	local camera = slot.art.CurrentCamera
	local slopeY = math.tan(math.rad(camera.FieldOfView * 0.5)) / 1.05
	local slopeX = slopeY * slot.stage.Size.X.Offset / math.max(1, slot.stage.Size.Y.Offset)
	if slopeX <= 0 then return end
	local left, right, low, high = math.huge, -math.huge, math.huge, -math.huge
	for _, part in slot.model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.99 then
			local relative = angle:ToObjectSpace(part.CFrame)
			local half = part.Size * 0.5
			for x = -1, 1, 2 do
				for y = -1, 1, 2 do
					for z = -1, 1, 2 do
						local v = relative * Vector3.new(half.X * x, half.Y * y, half.Z * z)
						left = math.min(left, v.X - v.Z * slopeX)
						right = math.max(right, v.X + v.Z * slopeX)
						low = math.min(low, v.Y - v.Z * slopeY)
						high = math.max(high, v.Y + v.Z * slopeY)
					end
				end
			end
		end
	end
	if left == math.huge then return end
	local distance = math.max((right - left) / (2 * slopeX), (high - low) / (2 * slopeY))
	camera.CFrame = angle * CFrame.new((left + right) * 0.5, (low + high) * 0.5, distance)
end

local function loadModel(slot, id, detail)
	if slot.model then slot.model:Destroy() end
	slot.model = nil
	local ok, model = pcall(DinoBuilder.build, id, {
		variant = "None", scale = 1, detail = detail, animated = false, castShadow = false, anchored = true,
	})
	if not ok or not model then
		warn("[EggDetails] Missing model for", id, model)
		return
	end
	model:RemoveTag(DinoBuilder.Settings.tag)
	model:PivotTo(CFrame.new())
	slot.model = model
	frameModel(slot)
	model.Parent = slot.art
end

local function setDiscovered(slot, item, found)
	slot.found = found
	slot.art.ImageColor3 = if found then white else black
	slot.gradient.Color = if found then fillFor(item.rarity) else hidden
end

local function layOutHero(hero, w, h, wide)
	local badge = hero.badge
	if wide then
		local split = math.min(math.floor(w * 0.43), h * 1.3)
		local col = w - split - 9
		place(hero.stage, 3, 3, split - 4, h - 6)
		place(hero.name, split, h * 0.1, col, h * 0.21)
		place(hero.rarity, split, h * 0.33, col, h * 0.15)
		place(badge, split, h * 0.56, col, h * 0.37)
	else
		local nameH = math.clamp(h * 0.1, 18, 34)
		local tagH = math.clamp(h * 0.077, 14, 23)
		local badgeH = math.clamp(h * 0.19, 32, 65)
		local y = 8 + nameH + tagH
		place(hero.name, 8, 5, w - 16, nameH)
		place(hero.rarity, 7, nameH + 6, w - 14, tagH)
		place(hero.stage, 5, y, w - 10, math.max(12, h - y - badgeH - 10))
		place(badge, 8, h - badgeH - 7, w - 16, badgeH)
	end
	frameModel(hero)
end

-- Measure the same font used by the Kit. Treat an icon and its label as one
-- centered unit even for a one-digit balance or an abbreviated large price.
local function group(icon, caption, text, width, height)
	local gap = if width < 100 then 3 else 7
	local iconSize = math.floor(math.min(width * 0.24, height * 0.79))
	local free = math.max(5, width - iconSize - gap - math.min(18, width * 0.12))
	local fontSize = math.floor(math.min(30, height * 0.67))
	local bounds = TextService:GetTextSize(text, fontSize, Style.fonts.title, Vector2.new(4000, height))
	if bounds.X > free then
		fontSize = math.max(6, math.floor(fontSize * free / bounds.X))
		bounds = TextService:GetTextSize(text, fontSize, Style.fonts.title, Vector2.new(4000, height))
	end
	local labelWidth = math.min(free + 4, math.ceil(bounds.X) + 3)
	local x = (width - iconSize - gap - labelWidth) * 0.5
	place(icon, x, (height - iconSize) * 0.5, iconSize, iconSize)
	place(caption, x + iconSize + gap, 0, labelWidth, height)
	caption.TextScaled = false
	caption.TextSize = fontSize
	caption.Text = text
end

local function action(parent, name, onClick)
	local button = UI.button({
		parent = parent, name = name, text = "", onClick = onClick, shadow = false, studs = false,
	})
	-- Custom content scales to the space reserved for each action. Keep the kit's
	-- input feedback, disabled state, glint, shadow and sound handling.
	local caption = label(button.body, "Action", "", 23)
	local icon
	local function set(text, image, enabled, color)
		if image ~= button.image then
			if icon then icon:Destroy() end
			icon = UI.icon(image, 24, button.body, { ZIndex = 6 })
			button.image = image
		end
		local width = button.button.Size.X.Offset
		local height = button.body.Size.Y.Offset + button.button.Size.Y.Offset
		group(icon, caption, text, width, height)
		button.setColor(color)
		button.setEnabled(enabled)
	end
	return { instance = button.button, set = set }
end

local function list(parent, name)
	local scroll = UI.new("ScrollingFrame", {
		Name = name, Size = UDim2.fromOffset(0, 0), Active = true, ClipsDescendants = true, ScrollBarThickness = 7,
		ScrollBarImageColor3 = colors.textDim, VerticalScrollBarInset = Enum.ScrollBarInset.None,
	}, parent)
	-- The native frame owns input. Its thumb fades out when idle on touch,
	-- so draw the position cue in the same virtual units as our explicit layout.
	local track = UI.new("Frame", {
		Name = name .. "Track", BackgroundColor3 = colors.panelTop, Visible = false, corner = 8, ZIndex = 3,
	}, parent)
	local thumb = UI.new("Frame", {
		Name = "Thumb", BackgroundColor3 = rgb(143, 197, 255), corner = 8, ZIndex = 4,
	}, track)
	local function update()
		local extent, height = scroll.CanvasSize.Y.Offset, scroll.Size.Y.Offset
		local persistent = UI.isTouch() or height < 180
		scroll.ScrollBarImageTransparency = if persistent then 1 else 0
		track.Visible = persistent and scroll.Visible and height > 0 and extent > height + 1
		if not track.Visible then return end
		local fraction = math.clamp(height / extent, 0.14, 1)
		local progress = math.clamp(scroll.CanvasPosition.Y / (extent - height), 0, 1)
		track.Position = UDim2.new(1, -10, 0, scroll.Position.Y.Offset + 3)
		track.Size = UDim2.fromOffset(6, height - 8)
		thumb.Position = UDim2.fromScale(0, (1 - fraction) * progress)
		thumb.Size = UDim2.fromScale(1, fraction)
	end
	scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(update)
	return scroll, update
end

-- Keep the odds scroll independent of the roster, so changing tabs never loses
-- the selected species or its position. Only rebuild when a new quote arrives.
local function oddsRows(scroll, rows, variants)
	UI.clear(scroll)
	local y = 2
	local function note(text, color, size)
		local textLabel = label(scroll, "Note", text, size, color, "Left")
		textLabel.Position = UDim2.fromOffset(6, y)
		textLabel.Size = UDim2.new(1, -18, 0, size + 5)
		y += size + 9
	end
	local function add(row, color)
		local band = UI.new("Frame", {
			Name = row.id, Position = UDim2.fromOffset(4, y), Size = UDim2.new(1, -17, 0, 32),
			BackgroundColor3 = white, corner = 7,
			gradient = { rotation = 0, color = ColorSequence.new(ink:Lerp(color, 0.42), colors.panelTop) },
		}, scroll)
		local name = label(band, "Rarity", row.name, 17, color, "Left")
		name.Position, name.Size = UDim2.new(0, 7, 0.16, 0), UDim2.new(0.36, -8, 0.68, 0)
		local p = label(band, "Percent", chance(row.p, true), 17)
		p.Position, p.Size = UDim2.fromScale(0.37, 0.16), UDim2.fromScale(0.32, 0.68)
		local oneIn = label(band, "OneIn", row.oneIn, 16, if row.capped then colors.accent else colors.textDim, "Right")
		oneIn.Position, oneIn.Size = UDim2.fromScale(0.7, 0.16), UDim2.new(0.3, -7, 0.68, 0)
		y += 37
	end
	if #rows == 0 then
		note("No odds available", colors.textDim, 16)
	else
		note("Rarity with your luck", colors.accent, 17)
		local capped = false
		for _, row in rows do
			add(row, Style.rarityTextColor(row.id))
			capped = capped or row.capped
		end
		if capped then note("Golden values have reached the cap.", colors.accent, 15) end
		if #variants > 0 then
			note("Variants per egg", colors.accent, 17)
			for _, row in variants do add(row, row.color) end
		end
		note("Rounded values may not add up to exactly 100%.", colors.textDim, 13)
	end
	scroll.CanvasSize = UDim2.fromOffset(0, y + 3)
end

local function layoutCards(scroll, cards, selected, w, h)
	local gap = if w < 360 then 6 else 8
	local count = #cards
	local maxColumns = math.clamp(math.floor((w - 19 + gap) / (47 + gap)), 1, if count > 20 then 6 else 5)
	local ideal = math.ceil(math.sqrt(math.max(1, count) * w / (math.max(1, h) * 1.22)))
	local rows = math.max(1, math.ceil(count / math.min(ideal, maxColumns)))
	local perRow = math.floor(count / rows)
	local extra = count % rows
	local columns = math.max(1, math.ceil(count / rows))
	local tileW = math.floor((w - 19 + gap) / columns) - gap
	local visibleRows = math.clamp(math.floor((h - 10 + gap) / (48 + gap)), 1, rows)
	local targetH = math.floor((h - 10 + gap) / visibleRows) - gap
	local tileH = math.min(targetH, math.floor(math.max(48, tileW * 1.06)))
	tileW = math.min(tileW, math.floor(tileH * (if h < 170 then 2 else 1.6)))
	local contentH = rows * (tileH + gap) - gap
	local y0 = math.max(5, math.floor((h - contentH) / 2))
	-- Distribute spare slots across the bottom rows. No orphan row for
	-- nineteen species (5/5/5/4), thirteen species (5/4/4), etc.
	local row, col = 0, 0
	for _, card in cards do
		local n = perRow + (if row < extra then 1 else 0)
		local x0 = math.floor((w - 9 - (n * (tileW + gap) - gap)) / 2)
		local x = x0 + col * (tileW + gap)
		local y = y0 + row * (tileH + gap)
		col += 1
		if col == n then row += 1; col = 0 end
		place(card.button, x, y, tileW, tileH)
		local pHeight = math.clamp(tileH * 0.27, 13, 24)
		place(card.stage, 3, 2, tileW - 6, tileH - pHeight - 5)
		place(card.odds, 3, tileH - pHeight - 2, tileW - 6, pHeight)
		frameModel(card)
	end
	local extent = y0 + contentH + 5
	scroll.CanvasSize = UDim2.fromOffset(0, extent)
	local target = cards[selected]
	if target then
		local middle = target.button.Position.Y.Offset + tileH / 2
		local offset = math.clamp(middle - h / 2, 0, math.max(0, extent - h))
		scroll.CanvasPosition = Vector2.new(0, offset)
	end
end

function EggDetails.new(opts)
	local view, contents = opts.view, opts.contents
	local selected = 1
	for index, item in contents do
		if item.dinoId == opts.dinoId then selected = index end
	end
	local panel
	panel = UI.panel({
		name = "Egg", band = "menus", size = Vector2.new(920, 562), title = view.displayName,
		family = if view.kind == "Special" then "progress" else "economy",
		onClose = function()
			opts.onClose()
			task.delay(Style.anim.closeTime + 0.05, panel.destroy)
		end,
	})
	local header = panel.header
	local egg = UI.new("Frame", { Name = "EggArt", ZIndex = 7 }, header)
	local shell = EggModel.mount(egg, EggModel.idHere(view.id), 7)
	local mystery = UI.text({
		Name = "Mystery", text = "?", font = "title", color = rgb(255, 248, 222), textStroke = 2,
		AnchorPoint = center, Position = UDim2.fromScale(0.5, 0.51), Size = UDim2.fromScale(0.55, 0.55),
		TextScaled = true, TextWrapped = false, ZIndex = shell.ZIndex + 1, Visible = false,
	}, egg)
	local purse = UI.new("Frame", {
		Name = "Wallet", corner = 9, BackgroundColor3 = ink, BackgroundTransparency = 0.42, ZIndex = 7,
	}, header)
	local coin = UI.icon(opts.currencyIcon, 27, purse, { ZIndex = 7 })
	local balance = label(purse, "Balance", "", 22)
	local body = panel.body
	local hero = portrait(body, true)
	hero.name = label(hero.face, "Species", "???", 29)
	hero.rarity = label(hero.face, "Rarity", "Undiscovered", 19)
	hero.badge = UI.new("Frame", {
		Name = "Chance", BackgroundColor3 = ink, BackgroundTransparency = 0.19, corner = 9, ZIndex = 4,
	}, hero.face)
	local chanceLabel = label(hero.badge, "Caption", "Odds per egg", 16, colors.textDim)
	chanceLabel.Position, chanceLabel.Size = UDim2.fromScale(0.04, 0.06), UDim2.fromScale(0.92, 0.35)
	hero.odds = label(hero.badge, "Percent", "…", 27, rgb(255, 230, 94))
	hero.odds.Position, hero.odds.Size = UDim2.fromScale(0.04, 0.41), UDim2.fromScale(0.92, 0.51)
	local browser = UI.new("Frame", {
		Name = "Collection", BackgroundColor3 = ink, BackgroundTransparency = 0.15, corner = 12,
		stroke = { color = colors.fieldStroke, thickness = 1.5 },
	}, body)
	local grid, updateRoster = list(browser, "Roster")
	local odds, updateOdds = list(browser, "Odds")
	local tabs = {}
	local function updateChance()
		local item = contents[selected]
		hero.odds.Text = chance(item and item.p, odds.Visible)
	end
	local function switch(showOdds)
		grid.Visible, odds.Visible = not showOdds, showOdds
		if grid.Size.Y.Offset > 0 then
			updateRoster()
			updateOdds()
		end
		updateChance()
		for index, tab in tabs do
			local selectedTab = (index == 2) == showOdds
			tab.glow.Enabled = selectedTab
			tab.button.BackgroundColor3 = if selectedTab then white else colors.panelTop
			tab.title.TextColor3 = if selectedTab then white else colors.textDim
			tab.edge.Transparency = if selectedTab then 0.47 else 0.92
		end
	end
	for index, title in { "Dinos (" .. #contents .. ")", "Odds" } do
		local button = UI.new("TextButton", {
			Name = if index == 1 then "Dinos" else "Rates", corner = 8,
			BackgroundColor3 = white, textStroke = false,
		}, browser)
		local glow = UI.new("UIGradient", { Color = Style.sequence(Style.buttons.info), Rotation = 90 }, button)
		local edge = UI.new("UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border, BorderStrokePosition = Enum.BorderStrokePosition.Inner,
			Color = white, Thickness = 1.5,
		}, button)
		local text = label(button, "Title", title, 20)
		text.Position, text.Size = UDim2.fromScale(0.05, 0.14), UDim2.fromScale(0.9, 0.72)
		button.Activated:Connect(function()
			UI.sound("click")
			switch(index == 2)
		end)
		tabs[index] = { button = button, glow = glow, edge = edge, title = text }
	end
	switch(false)

	local cards = {}
	local function show(index)
		if not contents[index] then return end
		selected = index
		for i, card in cards do
			local chosen = index == i
			card.edge.Color = if chosen then rgb(255, 230, 80) else white
			card.edge.Transparency = if chosen then 0 else 0.61
			card.edge.Thickness = if chosen then 3.5 else 1.3
			card.face.Outline.Color = if chosen then rgb(255, 160, 27) else ink
		end
		local item = contents[index]
		local found = Discoveries.isFound(item.dinoId)
		setDiscovered(hero, item, found)
		hero.name.Text = if found then item.name else "???"
		hero.rarity.Text = if found then Style.rarity(item.rarity).name else "Undiscovered"
		hero.rarity.TextColor3 = if found then Style.rarityTextColor(item.rarity) else colors.textDim
		updateChance()
		if hero.id ~= item.dinoId then
			hero.id = item.dinoId
			loadModel(hero, item.dinoId, "full")
		end
	end
	for index, item in contents do
		local button = UI.new("TextButton", { Name = "Card_" .. index, textStroke = false }, grid)
		local card = portrait(button, false)
		card.button = button
		card.odds = label(card.face, "Percent", "…", 18)
		cards[index] = card
		setDiscovered(card, item, Discoveries.isFound(item.dinoId))
		UI.fx.interactive(button, card.face, nil)
		button.Activated:Connect(function()
			if panel.isOpen() and index ~= selected then
				UI.sound("click")
				show(index)
			end
		end)
	end

	local status = label(body, "Status", "", 18, colors.textDim, "Left")
	local luck = label(body, "Luck", "", 18, colors.luck, "Right")
	local clover = UI.icon("luck", 22, body, { ZIndex = 6 })
	local open = action(body, "Open", function() opts.onOpen(1) end)
	local triple = action(body, "Triple", function() opts.onOpen(3) end)
	local auto = action(body, "Auto", opts.onAuto)
	local current
	local function repaint(state)
		current = state
		local w = panel.size().X
		local narrow = w < 440
		group(coin, balance, state.balance, purse.Size.X.Offset, purse.Size.Y.Offset)
		shell.ImageColor3 = if state.unlocked then white else black
		mystery.Visible = not state.unlocked
		status.TextColor3 = if state.message then rgb(255, 156, 112) else colors.textDim
		status.Text = state.message or (require(game:GetService("ReplicatedStorage").Shared.Config.AgeNames).of(state.age) .. "  ·  " .. state.kind)
		luck.Text = if state.luck then "Your luck ×" .. state.luck else "Luck …"
		local solo = (if w < 490 then "×1  " else "Open  ") .. state.price
		local multi = if state.hasTriple then "×3  " .. state.triplePrice elseif narrow then "×3" else "Open ×3"
		open.set(solo, opts.currencyIcon, state.single, "confirm")
		triple.set(multi, if state.hasTriple then opts.currencyIcon else "lock",
			state.unlocked and state.ready and (not state.hasTriple or state.triple), "amber")
		auto.set(if state.active then "Stop" else "Auto", if state.hasAuto then "rebirth" else "lock",
			state.active or (state.ready and state.unlocked), if state.active then "deny" else "info")
	end

	local function layout(size)
		local w, h = size.X + body.Size.X.Offset, size.Y + body.Size.Y.Offset
		local short = h < 310
		local stacked = w < 450 and h > 300
		local gap = if short or stacked then 8 else 12
		local headerH = header.Size.Y.Offset
		local purseW = math.min(156, math.floor(size.X * 0.29))
		local purseH = headerH - 20
		local purseX = size.X - Style.sizes.closeButton + Style.sizes.closeOverhang - 9 - purseW
		place(purse, purseX, 10, purseW, purseH)
		egg.Visible = w > 340
		local eggSize = if egg.Visible then headerH - 2 else 0
		place(egg, 4, 1, eggSize, eggSize)
		header.Title.AnchorPoint = Vector2.zero
		place(header.Title, eggSize + 9, 10, purseX - eggSize - 16, headerH - 20)

		local buttonH = if short or stacked then 43 else 54
		local footerY = h - buttonH - 2
		local innerWidth = w - 6 - 2 * gap
		local first = math.floor(innerWidth * (if stacked then 0.38 else 0.39))
		local second = math.floor(innerWidth * 0.34)
		place(open.instance, 3, footerY, first, buttonH)
		place(triple.instance, 3 + first + gap, footerY, second, buttonH)
		place(auto.instance, 3 + first + second + 2 * gap, footerY, innerWidth - first - second, buttonH)

		local line = if short then 18 else 22
		local statusY = footerY - line - math.ceil(gap * 0.75)
		local twoLines = w < 385
		local hMain = statusY - (if twoLines then line else 0) - math.floor(gap * 0.7)
		local split = if twoLines then 3 else math.max(w - 187, math.floor(w * 0.57))
		place(status, 3, statusY - (if twoLines then line else 0), if twoLines then w - 6 else split - 9, line)
		place(clover, split, statusY, line, line)
		place(luck, split + line + 3, statusY, w - split - line - 6, line)
		luck.TextXAlignment = Enum.TextXAlignment.Left
		local heroW = if stacked then w - 4 else math.floor(w * 0.33)
		local heroH = if stacked then math.floor(hMain * 0.32) else hMain - 3
		local browserX = if stacked then 2 else 2 + heroW + gap
		local browserY = if stacked then 2 + heroH + gap else 2
		local browserW, browserH = w - browserX - 2, hMain - browserY - 1
		place(hero.face, 2, 2, heroW, heroH)
		layOutHero(hero, heroW, heroH, stacked)
		place(browser, browserX, browserY, browserW, browserH)
		local tabH = if short then 30 elseif stacked then 35 else 40
		local tabW = math.floor((browserW - 18) / 2)
		for i, tab in tabs do
			place(tab.button, 6 + (i - 1) * (tabW + 6), 5, tabW, tabH)
		end
		local scrollW, scrollH = browserW - 5, browserH - tabH - 11
		place(grid, 3, 8 + tabH, scrollW, scrollH)
		place(odds, 3, 8 + tabH, scrollW, scrollH)
		layoutCards(grid, cards, selected, scrollW, scrollH)
		updateRoster()
		updateOdds()
		if current then repaint(current) end
	end
	panel.onResize(layout)
	layout(panel.size())

	local function loadCards()
		local limit = if UI.isTouch() then UI.Settings.buildsPerFrameTouch else UI.Settings.buildsPerFramePc
		local done, start = 0, os.clock()
		for index, item in contents do
			if done >= limit or os.clock() - start > UI.Settings.buildBudgetSeconds then
				RunService.Heartbeat:Wait()
				done, start = 0, os.clock()
			end
			if not panel.isOpen() then return end
			loadModel(cards[index], item.dinoId, "low")
			done += 1
		end
		-- EggDiscoveries is subscribed by the stand and may still be loading.
		-- Poll the in-memory cache only while this panel exists. Never query inventory.
		while panel.isOpen() do
			for index, item in contents do
				local found = Discoveries.isFound(item.dinoId)
				if cards[index].found ~= found then
					setDiscovered(cards[index], item, found)
					if index == selected then show(selected) end
				end
			end
			task.wait(0.45)
		end
	end

	return {
		update = repaint,
		setOdds = function(rows, variants)
			for index, item in contents do
				cards[index].odds.Text = chance(item.p, false)
			end
			updateChance()
			oddsRows(odds, rows, variants)
			updateOdds()
		end,
		open = function()
			panel.open()
			show(selected)
			task.defer(loadCards)
		end,
		close = panel.close,
	}
end

return EggDetails
