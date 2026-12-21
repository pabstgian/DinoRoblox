--!nonstrict
-- Only the server's catalog is actionable. Local config supplies the artwork and roster.
local Shared = game:GetService("ReplicatedStorage").Shared
local Eggs = require(Shared.Config.Eggs)
local Dinos = require(Shared.Config.Dinos)
local Rarities = require(Shared.Config.Rarities)
local EggModel = require(Shared.Modules.EggModel)
local Kit = require(script.Parent:WaitForChild("Kit"))

local ConsoleEggPage = {}
local center, right = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local kinds = { Coins = "Coin Egg", Fossils = "Fossil-Ei", Special = "Spezial-Ei" }
local pageSize = 3

local function key(value)
	return (value:lower():gsub("Ä", "a"):gsub("Ö", "o"):gsub("Ü", "u")
		:gsub("ä", "a"):gsub("ö", "o"):gsub("ü", "u"):gsub("ß", "ss"):gsub("[%s%p]", ""))
end

local function speciesName(id)
	local def = Dinos.get(id)
	return if def then def.displayName else id
end

local function layer(parent, name, x, y, w, h)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Size, frame.Position = UDim2.fromOffset(w, h), UDim2.fromOffset(x, y)
	frame.Parent = parent
	return frame
end

local function contents(ctx, parent, egg)
	local ui, state = ctx.ui, ctx.state
	local c = ui.colors
	local pool = egg.pool
	local pages = math.ceil(#pool / pageSize)
	local cards = layer(parent, "EggContents", 12, 150, 364, 98)
	ui.text(parent, `Inhalt  ·  {#pool} Arten`, 12, 113, 206, 29, 15)
	local counter = ui.text(parent, "", 286, 113, 58, 29, 13, c.muted, true, center)
	local function turn(page)
		cards:ClearAllChildren()
		state.eggPage = (page - 1) % pages + 1
		counter.Text = `{state.eggPage} / {pages}`
		local start = (state.eggPage - 1) * pageSize
		local count = math.min(pageSize, #pool - start)
		for i = 1, count do
			local id = pool[start + i]
			local rarity = Rarities.get(Eggs.rarityPlan[id])
			local tint = if rarity then rarity.color else c.muted
			local x = (pageSize - count) * 62 + (i - 1) * 124
			local tile = ui.box(cards, x, 0, 116, 98, Color3.new(1, 1, 1), 10, c.panel:Lerp(tint, 0.62))
			tile.Name = "Species_" .. id
			ui.gradient(tile, c.raised:Lerp(tint, 0.43), c.bg:Lerp(tint, 0.12))
			-- Kit queues only the visible trio and skips detached viewports after a page change.
			local portrait = Kit.dinoViewport({
				parent = tile, dinoId = id, detail = "low", spin = false, fit = 0.83,
				position = UDim2.fromOffset(4, 2), size = UDim2.fromOffset(108, 60),
			})
			tile.Destroying:Connect(portrait.destroy)
			local name = ui.text(tile, speciesName(id), 3, 61, 110, 18, 12, c.text, true, center)
			name.TextScaled = true
			name.TextWrapped = false
			local limit = Instance.new("UITextSizeConstraint")
			limit.MaxTextSize = 12
			limit.Parent = name
			if rarity then
				ui.text(tile, rarity.displayName, 3, 77, 110, 17, 11, tint:Lerp(c.text, 0.43), true, center)
			end
		end
	end
	if pages > 1 then
		ui.button(parent, "‹", 254, 113, 32, 29, c.raised, function() turn(state.eggPage - 1) end, 22).Name = "EggPrevious"
		ui.button(parent, "›", 344, 113, 32, 29, c.raised, function() turn(state.eggPage + 1) end, 22).Name = "EggNext"
	end
	turn(state.eggPage or 1)
end

local function details(ctx, parent, row)
	local ui = ctx.ui
	local c = ui.colors
	parent:ClearAllChildren()
	if not row then
		ui.text(parent, "Kein passendes Ei", 12, 151, 364, 28, 19, c.text, true, center)
		ui.text(parent, "Ändere die Suche oder das Biom.", 12, 183, 364, 22, 14, c.muted, false, center)
		return
	end
	local egg, item = row.egg, row.item
	local hero = ui.box(parent, 12, 12, 364, 92, Color3.new(1, 1, 1), 11, c.line)
	ui.gradient(hero, c.raised:Lerp(egg.color, 0.58), c.bg).Rotation = 22
	EggModel.mount(layer(hero, "SelectedShell", 3, 1, 90, 90), item.id)
	ui.text(hero, `{item.age}   /   Platz {item.slot}   /   {kinds[item.kind]}`, 102, 9, 255, 19, 13, c.muted)
	ui.text(hero, item.name, 102, 30, 255, 28, 21).Name = "SelectedEgg"
	local status = if item.unlocked then "Im Spiel freigeschaltet" else "Gesperrt  ·  Test möglich"
	ui.text(hero, status, 102, 62, 255, 20, 13, if item.unlocked then c.green else c.gold)
	contents(ctx, parent, egg)
	local slots = ctx.catalog.freeDinoSlots
	local single = ctx.catalog.progressOnly == true
	ui.text(parent, "Kostenlos testen", 12, 257, 167, 21, 14, c.accent)
	if slots then
		ui.text(parent, if slots == 1 then "1 Platz frei" else `{slots} Plätze frei`,
			184, 257, 192, 21, 13, if slots < (if single then 1 else 3) then c.gold else c.muted, true, right).Name = "FreeSlots"
	end
	ui.text(parent, "Die Dinos bleiben in deinem Inventar.", 12, 278, 364, 19, 13, c.muted, false)
	for i, amount in (if single then { 1 } else { 1, 3 }) do
		local full = slots and slots < amount
		local color = if full then c.raised elseif amount == 1 then c.blue else c.teal
		local action = ui.button(parent, `{amount}× öffnen`, 12 + (i - 1) * 187, 307, if single then 364 else 177, 47,
			color, function()
				if full then
					ctx.status(if amount == 1 then "Du brauchst 1 freien Platz." else "Du brauchst 3 freie Plätze.", false)
					return
				end
				ctx.send("openEgg", item.id, amount)
			end, 17)
		if full then action.TextColor3 = c.muted end
		action.Name = "OpenEgg" .. amount
	end
end

function ConsoleEggPage.render(ctx)
	local ui, state = ctx.ui, ctx.state
	local c = ui.colors
	local left = ui.box(ctx.parent, 0, 0, 330, 366, c.panel, 12, c.line)
	local panel = ui.box(ctx.parent, 344, 0, 388, 366, c.panel, 12, c.line)
	local detail = layer(panel, "EggDetails", 0, 0, 388, 366)
	local input = ui.input(left, "Ei oder Dino suchen", 12, 11, 264, 36, state.eggQuery or "")
	input.Name = "EggSearch"
	ui.button(left, "×", 282, 11, 36, 36, c.raised, function()
		input.Text = ""
	end, 20).Name = "ClearEggSearch"
	local list = Instance.new("ScrollingFrame")
	list.Name = "EggList"
	list.Position, list.Size = UDim2.fromOffset(10, 91), UDim2.fromOffset(310, 264)
	list.BackgroundTransparency, list.BorderSizePixel = 1, 0
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness, list.ScrollBarImageColor3 = 4, c.muted
	list.Parent = left

	local rows, tabs = {}, {}
	local shown, initialized
	local function selectRow(row, query)
		local oldPage = state.eggPage
		if shown then shown.stroke.Enabled = false end
		if row then row.stroke.Enabled = true end
		if row and (state.eggId ~= row.item.id or query) then
			state.eggId, state.eggPage = row.item.id, 1
			-- For a species search open directly on the matching portrait.
			local match = query or key(input.Text)
			if match ~= "" then
				for i, alias in row.species do
					if alias:find(match, 1, true) then
						state.eggPage = math.ceil(i / pageSize)
						break
					end
				end
			end
		end
		if initialized and row == shown and oldPage == state.eggPage then return end
		shown, initialized = row, true
		details(ctx, detail, row)
	end

	for _, item in ctx.catalog.eggs or {} do
		local egg = Eggs.get(item.id)
		if not egg or #egg.pool == 0 then continue end
		local aliases = {}
		for i, id in egg.pool do aliases[i] = key(speciesName(id)) .. " " .. key(id) end
		local keywords = { key(item.name), key(item.id), key(kinds[item.kind]), table.concat(aliases, " ") }
		local row = { item = item, egg = egg, species = aliases, search = table.concat(keywords, " ") }
		local button = ui.button(list, "", 2, 0, 298, 32, c.raised, function() selectRow(row) end)
		button.Name = "Egg_" .. item.id
		local slot = ui.box(button, 6, 5, 22, 22, egg.color:Lerp(c.text, 0.42), 6)
		ui.text(slot, tostring(item.slot), 0, 0, 22, 22, 13, c.bg, true, center)
		ui.text(button, item.name, 37, 0, 193, 32, 14)
		ui.text(button, item.age, 230, 0, 58, 32, 12, c.muted, false, right)
		row.button, row.stroke = button, ui.stroke(button, c.accent, 1.5)
		row.stroke.Enabled = false
		table.insert(rows, row)
	end

	local function filter(changed)
		local query = key(input.Text)
		state.eggQuery = input.Text
		for age, tab in tabs do
			tab.button.TextColor3 = if age == state.eggAge then c.accent else c.muted
			tab.stroke.Enabled = age == state.eggAge
		end
		local count, selected, first, index = 0, nil, nil, 0
		for _, row in rows do
			local visible = (state.eggAge == "All" or state.eggAge == row.item.age)
				and row.search:find(query, 1, true) ~= nil
			row.button.Visible = visible
			if visible then
				first = first or row
				if state.eggId == row.item.id then selected, index = row, count end
				row.button.Position = UDim2.fromOffset(2, 2 + count * 38)
				count += 1
			end
		end
		list.CanvasSize = UDim2.fromOffset(0, math.max(0, count * 38 - 2))
		list.CanvasPosition = Vector2.new(0, math.max(0, index - 6) * 38)
		selectRow(selected or first, if changed then query else nil)
	end

	state.eggAge = state.eggAge or "All"
	local ages = { "All", table.unpack(Eggs.ageOrder) }
	local width = (306 - (#ages - 1) * 6) / #ages
	for i, age in ages do
		local tab = ui.button(left, age, 12 + (i - 1) * (width + 6), 55, width, 29, c.raised, function()
			state.eggAge = age
			filter(true)
		end, 12)
		tab.Name = "EggAge_" .. age
		local border = ui.stroke(tab, c.accent)
		tabs[age] = { button = tab, stroke = border }
	end
	input:GetPropertyChangedSignal("Text"):Connect(function() filter(true) end)
	filter(false)
end

return ConsoleEggPage
