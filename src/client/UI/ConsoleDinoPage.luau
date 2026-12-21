--!strict
-- Dino-Katalog und Einzelbearbeitung im Entwicklerpanel. Der Server liefert
-- nur bearbeitbare Exemplare. Für Änderungen gilt ausschließlich die UID.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Leveling = require(Shared:WaitForChild("Config"):WaitForChild("Leveling") :: ModuleScript)
local Kit = require(script.Parent:WaitForChild("Kit") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("Theme") :: ModuleScript)

local Page = {}
local PAGE_SIZE = 5
local CENTER = Enum.TextXAlignment.Center
local RIGHT = Enum.TextXAlignment.Right

type Row = {
	key: string, species: any, level: number, xp: number, variant: number,
	fossilized: boolean, egg: string?, search: string, order: number,
}

local function fold(s: string): string
	return (string.lower(s):gsub("Ä", "ä"):gsub("Ö", "ö"):gsub("Ü", "ü"):gsub("#", ""))
end

local function rowsFor(cat: any, edit: boolean): { Row }
	local rows: { Row } = {}
	-- Die Indizes enthalten Verweise in die Originaltabellen. Nur die
	-- Ergebnisliste sortieren, niemals dinos oder variants verändern.
	for i, data in (if edit then cat.ownedDinos else cat.dinos) do
		local species = if edit then cat.dinos[data[2]] else data
		local variant = if edit then data[5] else 1
		local key = if edit then data[1] else data.id
		local fossil = edit and data[6] == true
		local search = table.concat({
			species.name, species.id, species.portal, species.rarity, Theme.rarityName(species.rarity),
			key, if edit then cat.variants[variant].name else "", if fossil then "Fossil" else "",
		}, " ")
		table.insert(rows, {
			key = key, species = species, variant = variant, search = fold(search), order = i,
			level = if edit then data[3] else 1, xp = if edit then data[4] else 0,
			fossilized = fossil, egg = if edit then data[7] else nil,
		})
	end
	return rows
end

local function fit(label: TextLabel, max: number)
	label.TextWrapped = false
	label.TextScaled = true
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = 11
	constraint.MaxTextSize = max
	constraint.Parent = label
end

local function portrait(ui: any, parent: Instance, row: Row, variant: string, large: boolean)
	local base = Theme.rarityColor(row.species.rarity)
	local inset = if large then 12 else 4
	local w, h = if large then 116 else 51, if large then 100 else 39
	local frame = ui.box(parent, inset, inset, w, h, ui.colors.text, if large then 12 else 7)
	ui.gradient(frame, base:Lerp(ui.colors.text, 0.31), base:Lerp(ui.colors.bg, 0.4))
	local handle = Kit.dinoViewport({
		parent = frame, dinoId = row.species.id, variant = variant, priority = large,
		fit = 0.78, detail = if large and not Kit.isMobile() then "full" else "low",
	})
	frame.Destroying:Connect(handle.destroy)
	return handle
end

local function integer(field: TextBox, low: number, high: number): number?
	if not field.Text:match("^%d+$") then return nil end
	local n = tonumber(field.Text)
	return if n and n >= low and n <= high then n else nil
end

local function details(ctx: any, parent: Frame, row: Row, edit: boolean)
	local ui, cat, state = ctx.ui, ctx.catalog, ctx.state
	local c = ui.colors
	local species, variants = row.species, cat.variants
	local variant = if edit then row.variant else state.variant or row.variant
	local fossil = if edit then row.fossilized else state.fossil == true
	local maxLevel = cat.maxDinoLevel
	local maxCount = math.min(cat.freeDinoSlots, cat.maxDinoCount)
	local preview = portrait(ui, parent, row, variants[variant].id, true)
	local selectedName = ui.text(parent, species.name, 140, 10, 236, 28, 21)
	selectedName.Name = "SelectedDino"
	fit(selectedName, 21)
	local meta = Theme.rarityName(species.rarity) .. "  ·  " .. species.portal
	if edit then meta ..= "  ·  #" .. row.key:sub(-6) end
	fit(ui.text(parent, meta, 140, 39, 236, 19, 14, Theme.rarityColor(species.rarity):Lerp(c.text, 0.4)), 14)

	local stats = ui.box(parent, 140, 66, 236, 46, c.bg, 9)
	local values: { TextLabel } = {}
	for i, title in { "HP", "Attack", "Abwehr", "Tempo" } do
		local x = (i - 1) * 59
		ui.text(stats, title, x, 4, 59, 16, 12, c.muted, false, CENTER)
		local value = ui.text(stats, "–", x + 2, 21, 55, 21, 16, c.text, true, CENTER)
		fit(value, 16)
		values[i] = value
	end

	ui.text(parent, "Variant", 12, 125, 220, 20, 14, c.muted)
	ui.text(parent, "Fossil-Bonus", 248, 125, 128, 20, 14, c.muted)
	local variantLabel = ui.text(parent, "", 56, 150, 136, 36, 16, c.text, true, CENTER)
	local fossilButton: TextButton
	local step = if edit then 186 else 125
	local width = if edit then 178 else 114
	local limits = {}
	local function field(title: string, name: string, index: number, initial: number)
		local x = 12 + index * step
		ui.text(parent, title, x, 198, 52, 20, 14)
		limits[index] = ui.text(parent, "", x + 52, 198, width - 52, 20, 13, c.muted, false, RIGHT)
		local box = ui.input(parent, "", x, 224, width - 48, 38, tostring(initial))
		box.Name = name
		box.TextXAlignment = CENTER
		return box
	end
	local level = field("Level", "DinoLevel", 0, if edit then row.level else state.level or 1)
	local xp = field("XP", "DinoXP", 1, if edit then row.xp else state.xp or 0)
	local count = if edit then nil else field("Anzahl", "DinoCount", 2, math.clamp(state.count or 1, 1, math.max(maxCount, 1)))
	limits[0].Text = "1–" .. maxLevel
	if count then limits[2].Text = if maxCount > 1 then "1–" .. maxCount else tostring(maxCount) end
	local hint = ui.text(parent, "", 12, 270, 364, 28, 14, c.muted, false, CENTER)
	fit(hint, 14)
	local submit: TextButton
	local options: any = nil
	local function xpLimit()
		local n = integer(level, 1, maxLevel)
		return if n then math.max(0, Leveling.xpForLevel(n) - 1) else 0
	end

	local function update()
		local n = integer(level, 1, maxLevel)
		local points = integer(xp, 0, xpLimit())
		local copies = if count then integer(count, 1, maxCount) else nil
		local skin = variants[variant]
		local allowedXP = xpLimit()
		limits[1].Text = if allowedXP > 0 then "0–" .. allowedXP else "0"
		variantLabel.Text = skin.name
		variantLabel.TextColor3 = Theme.variantTextColor(skin.id)
		fossilButton.Text = if fossil then "On" else "Off"
		fossilButton.TextColor3 = if fossil then c.gold else c.muted
		local result = if n then Leveling.getStats({
			dinoId = species.id, level = n, variant = skin.id,
			fossilized = fossil, egg = row.egg, playerOwned = true,
		}) else nil
		if result then
			for i, stat in { result.hp, result.attack, result.defense, result.speed } do
				values[i].Text = Kit.fmt.int(stat)
			end
		else
			for _, value in values do value.Text = "–" end
		end

		local issue = nil
		if not n then
			issue = "Level von 1 bis " .. maxLevel .. " eingeben"
		elseif not points then
			issue = "XP für dieses Level: 0 bis " .. xpLimit()
		elseif count and maxCount < 1 then
			issue = "Kein Platz im Inventar"
		elseif count and not copies then
			issue = "Anzahl von 1 bis " .. maxCount .. " eingeben"
		end
		local unchanged = edit and n == row.level and points == row.xp and variant == row.variant and fossil == row.fossilized
		if issue then
			hint.Text = issue
		elseif edit then
			hint.Text = "Aktuell: Level " .. row.level .. "  ·  " .. row.xp .. " XP  ·  " .. variants[row.variant].name
				.. (if row.fossilized then "  ·  Fossil" else "")
		else
			local slots = if cat.freeDinoSlots == 1 then "1 Platz frei" else cat.freeDinoSlots .. " Plätze frei"
			hint.Text = slots .. "  ·  Neue Dinos sind geschützt"
			state.level, state.xp, state.count = n, points, copies
			state.variant, state.fossil = variant, fossil
		end
		hint.TextColor3 = if issue then c.gold else c.muted
		options = if issue or unchanged then nil else { level = n, xp = points, count = copies, variant = skin.id, fossilized = fossil }
		submit.Text = if edit then "Änderungen speichern" elseif copies and copies > 1 then copies .. " Dinos hinzufügen" else "Dino hinzufügen"
		submit.BackgroundTransparency = if options then 0 else 0.6
		submit.TextColor3 = if options then c.text else c.muted
		submit.Interactable = options ~= nil
	end

	local function change(delta: number)
		variant = (variant - 1 + delta) % #variants + 1
		preview.setDino(species.id, variants[variant].id)
		update()
	end
	ui.button(parent, "‹", 12, 150, 38, 36, c.raised, function() change(-1) end, 24).Name = "PreviousVariant"
	ui.button(parent, "›", 198, 150, 38, 36, c.raised, function() change(1) end, 24).Name = "NextVariant"
	fossilButton = ui.button(parent, "", 248, 150, 128, 36, c.raised, function()
		fossil = not fossil
		update()
	end, 16)
	fossilButton.Name = "ToggleFossil"
	local function maxButton(box: TextBox, index: number, getMax: () -> number)
		ui.button(parent, "Max", 12 + index * step + width - 43, 224, 43, 38, c.raised, function()
			box.Text = tostring(getMax())
		end, 13).Name = box.Name .. "Max"
	end
	maxButton(level, 0, function() return maxLevel end)
	maxButton(xp, 1, xpLimit)
	if count then
		maxButton(count, 2, function() return maxCount end)
		count:GetPropertyChangedSignal("Text"):Connect(update)
	end
	if edit then
		ui.button(parent, "Verwerfen", 12, 308, 110, 46, c.raised, function()
			variant, fossil = row.variant, row.fossilized
			level.Text, xp.Text = tostring(row.level), tostring(row.xp)
			preview.setDino(species.id, variants[variant].id)
			update()
		end, 15).Name = "DiscardDino"
	end
	local x = if edit then 130 else 12
	submit = ui.button(parent, "", x, 308, 376 - x, 46, c.blue, function()
		if options then ctx.send(if edit then "editDino" else "giveDino", row.key, options) end
	end, 17)
	submit.Name = if edit then "SaveDino" else "GiveDino"
	level:GetPropertyChangedSignal("Text"):Connect(function()
		if integer(level, 1, maxLevel) and not integer(xp, 0, xpLimit()) then xp.Text = "0" end
		update()
	end)
	xp:GetPropertyChangedSignal("Text"):Connect(update)
	update()
end

function Page.render(ctx: any, edit: boolean)
	local ui, state, cat = ctx.ui, ctx.state, ctx.catalog
	local c = ui.colors
	if not cat.dinos or not cat.variants or (edit and not cat.ownedDinos) then
		ui.text(ctx.parent, "Deine Dinos werden geladen.", 0, 162, 732, 42, 18, c.muted, true, CENTER)
		return
	end
	local rows = rowsFor(cat, edit)
	local browser = ui.box(ctx.parent, 0, 0, 330, 366, c.panel, 12, c.line)
	local search = ui.input(browser, if edit then "Name, Variante, ID" else "Name, Ära, Seltenheit", 12, 12, 188, 36, state.search or "")
	search.Name = "DinoSearch"
	local list = ui.box(browser, 12, 57, 306, 255, c.panel, 0)
	local detail = ui.box(ctx.parent, 344, 0, 388, 366, c.panel, 12, c.line)
	local counter = ui.text(browser, "", 62, 320, 208, 34, 14, c.muted, true, CENTER)
	local sort: TextButton
	local results: { Row } = {}
	local page, pages = 1, 1
	local marks: { [string]: UIStroke } = {}
	local displayed: Row? = nil
	local function selectRow(row: Row?)
		for key, mark in marks do mark.Enabled = row ~= nil and key == row.key end
		if row and row == displayed then return end
		displayed = row
		for _, child in detail:GetChildren() do
			if child:IsA("GuiObject") then child:Destroy() end
		end
		if row then
			state.selected = row.key
			details(ctx, detail, row, edit)
		else
			local empty = edit and #rows == 0
			ui.text(detail, if empty then "Kein bearbeitbarer Dino" else "Keine Treffer", 12, 148, 364, 32, 20, c.text, true, CENTER)
			ui.text(detail, if empty then "Füge zuerst einen Dino hinzu." else "Ändere den Suchbegriff.", 12, 184, 364, 26, 15, c.muted, false, CENTER)
		end
	end

	local function showPage(index: number)
		page = (index - 1) % pages + 1
		counter.Text = page .. " / " .. pages .. "  ·  " .. #results .. " Treffer"
		list:ClearAllChildren()
		table.clear(marks)
		local selected = nil
		local first = (page - 1) * PAGE_SIZE + 1
		for i = first, math.min(first + PAGE_SIZE - 1, #results) do
			local row = results[i]
			local species = row.species
			local skin = cat.variants[row.variant]
			local tile = ui.button(list, "", 0, (i - first) * 52, 306, 47, c.raised, function()
				selectRow(row)
			end)
			tile.Name = "Dino_" .. row.key
			marks[row.key] = ui.stroke(tile, c.accent, 2)
			portrait(ui, tile, row, skin.id, false)
			fit(ui.text(tile, species.name, 64, 3, 232, 21, 16), 16)
			local label = if edit then "Lv. " .. row.level .. "  ·  " .. skin.name .. (if row.fossilized then "  ·  Fossil" else "")
				else Theme.rarityName(species.rarity)
			fit(ui.text(tile, label, 64, 24, 157, 19, 13, Theme.rarityColor(species.rarity):Lerp(c.text, 0.42)), 13)
			local tag = if edit then "#" .. row.key:sub(-6) else species.portal
			ui.text(tile, tag, 224, 24, 72, 19, 13, c.muted, false, RIGHT)
			if state.selected == row.key then selected = row end
		end
		selectRow(selected or results[first])
	end

	local function filter()
		local terms = string.split(fold(search.Text), " ")
		state.search = search.Text
		table.clear(results)
		local index = 1
		for _, row in rows do
			local matches = true
			for _, term in terms do
				if not row.search:find(term, 1, true) then matches = false break end
			end
			if matches then
				table.insert(results, row)
				if state.selected == row.key then index = #results end
			end
		end
		pages = math.max(1, math.ceil(#results / PAGE_SIZE))
		showPage(math.ceil(index / PAGE_SIZE))
	end
	local function sortRows()
		sort.Text = if state.byPower then (if edit then "Level" else "Selten") else (if edit then "Neu" else "A–Z")
		table.sort(rows, function(a, b)
			if state.byPower then
				local aRank = if edit then a.level else Theme.rarityOrder(a.species.rarity)
				local bRank = if edit then b.level else Theme.rarityOrder(b.species.rarity)
				if aRank ~= bRank then return aRank > bRank end
			end
			if not edit and a.species.name ~= b.species.name then return a.species.name < b.species.name end
			return a.order < b.order
		end)
		filter()
	end
	ui.button(browser, "×", 206, 12, 36, 36, c.raised, function() search.Text = "" end, 20).Name = "ClearDinoSearch"
	sort = ui.button(browser, "", 248, 12, 70, 36, c.raised, function()
		state.byPower = not state.byPower
		state.selected = nil
		sortRows()
	end, 14)
	sort.Name = "SortDinos"
	ui.button(browser, "‹", 12, 320, 44, 34, c.raised, function() showPage(page - 1) end, 23).Name = "PreviousDinos"
	ui.button(browser, "›", 274, 320, 44, 34, c.raised, function() showPage(page + 1) end, 23).Name = "NextDinos"
	search:GetPropertyChangedSignal("Text"):Connect(filter)
	sortRows()
end

return Page
