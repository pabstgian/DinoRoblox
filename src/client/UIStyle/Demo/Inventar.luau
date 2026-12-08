--!strict
--[[
	UIStyle/Demo/Inventar.luau – Beispielfenster "Inventar" nach Referenz 04_Inventar (Kontrollpunkt Phase 1).
	Nur Anzeige mit Beispiel-Dinos (Demo/Data), keine Remotes, ändert nichts am Spielstand.
	Öffnen: Entwickler-Schalter UIStyle/DevDemo.client.luau (Studio, Taste F6).

	Aufbau: Tafel "Inventar" (Familie Sammeln, Rucksack-Icon, Platz "99/100"), Suchfeld + Sortieren, Raster mit
	Kartenwiederverwendung, unten "Mehr Platz" (blau, Fossilien-Preis), "Beste ausrüsten" (grün), "Verkaufen" (rot).
]]

local UIStyle = script.Parent.Parent
local Kit = require(UIStyle.Kit)
local Theme = require(UIStyle.Theme)
local Data = require(script.Parent.Data)

local Inventar = {}

local SORTS = {
	{ id = "rarity", text = "Seltenheit" },
	{ id = "level", text = "Level" },
	{ id = "era", text = "Zeitalter" },
}
local EXTRA_SLOTS = 25
local EXTRA_PRICE = 250

local panel: any = nil
local grid: any = nil
local all: { any } = {}
local limit = Data.limit
local query = ""
local sortIndex = 1
local sortButton: any = nil

local function visibleItems(): { any }
	if query == "" then
		return all
	end
	local q = string.lower(query)
	local out = {}
	for _, item in all do
		if string.find(string.lower(item.name), q, 1, true) then
			table.insert(out, item)
		end
	end
	return out
end

local function refresh()
	panel.setInfo(Theme.integer(#all) .. "/" .. Theme.integer(limit))
	grid.setItems(visibleItems())
end

local function equipBest()
	Data.sort(all, "rarity")
	for i, item in all do
		item.equipped = i <= 5
	end
	Kit.sound("claim")
	refresh()
end

local function sell()
	local count = 0
	for _, item in all do
		if item.rarity == "Common" and not item.equipped then
			count += 1
		end
	end
	Kit.confirm({
		title = "BIST DU SICHER?",
		text = `{count} gewöhnliche Dinos verkaufen? Ausgerüstete bleiben.`,
		yesText = "Verkaufen",
		yesColor = "deny",
		icon = "sell",
		onYes = function()
			local keep = {}
			for _, item in all do
				if item.rarity ~= "Common" or item.equipped then
					table.insert(keep, item)
				end
			end
			all = keep
			Kit.sound("sell")
			refresh()
		end,
	})
end

local function moreSpace()
	Kit.confirm({
		title = "MEHR PLATZ?",
		text = `+{EXTRA_SLOTS} Plätze für {EXTRA_PRICE} Fossilien.`,
		yesText = "Kaufen",
		family = "collect",
		icon = "slots",
		onYes = function()
			limit += EXTRA_SLOTS
			Kit.sound("buy")
			refresh()
		end,
	})
end

local function build()
	if #all == 0 then
		all = Data.build(99)
	end
	panel = Kit.panel({
		name = "Inventar",
		title = "Inventar",
		icon = "inventory",
		family = Theme.menuFamily.Inventory,
		size = Vector2.new(820, 540),
		info = "",
		infoIcon = "inventory",
		footer = {
			{
				text = "Mehr Platz",
				icon = "slots",
				color = "info",
				size = Vector2.new(210, Theme.sizes.buttonHeight),
				pill = { icon = "currency", text = Theme.integer(EXTRA_PRICE) },
				onClick = moreSpace,
			},
			{
				text = "Beste ausrüsten",
				icon = "check",
				color = "confirm",
				size = Vector2.new(260, Theme.sizes.buttonHeight),
				onClick = equipBest,
			},
			{
				text = "Verkaufen",
				icon = "sell",
				color = "deny",
				size = Vector2.new(200, Theme.sizes.buttonHeight),
				sound = "click",
				onClick = sell,
			},
		},
	})
	local body = panel.body
	local compact = Kit.isCompact()
	local barH = if compact then Theme.sizes.searchHeightCompact else Theme.sizes.searchHeight
	local sortW = if compact then 150 else 180
	Kit.search({
		parent = body,
		height = barH,
		size = UDim2.new(1, -sortW - Theme.spacing.s, 0, barH),
		placeholder = "Suchen ...",
		onChanged = function(text: string)
			query = text
			if grid then
				grid.scrollToTop()
				refresh()
			end
		end,
	})
	sortButton = Kit.button({
		name = "Sort",
		text = SORTS[1].text,
		icon = "sort",
		color = "info",
		size = Vector2.new(sortW, barH + Theme.candy.lipHeight),
		anchor = Vector2.new(1, 0),
		position = UDim2.new(1, 0, 0, -2),
		textSize = Theme.textSize.body,
		parent = body,
		onClick = function()
			sortIndex = sortIndex % #SORTS + 1
			sortButton.setText(SORTS[sortIndex].text)
			Data.sort(all, SORTS[sortIndex].id)
			grid.scrollToTop()
			refresh()
		end,
	})
	local field = Kit.new("Frame", {
		Name = "Field",
		Position = UDim2.fromOffset(0, barH + Theme.spacing.s),
		Size = UDim2.new(1, 0, 1, -barH - Theme.spacing.s),
		BackgroundColor3 = Theme.colors.field,
		BackgroundTransparency = 0.15,
		corner = Theme.corner.field,
		stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
	}, body)
	local cell = if compact
		then Vector2.new(Theme.sizes.cardWidthCompact, Theme.sizes.cardHeightCompact)
		else Vector2.new(Theme.sizes.cardWidth, Theme.sizes.cardHeight)
	grid = Kit.grid({
		parent = field,
		size = UDim2.new(1, -4, 1, -4),
		position = UDim2.fromOffset(2, 2),
		cell = cell,
		pad = Theme.spacing.s + 2,
		emptyText = "Keine Dinos gefunden.",
		makeCell = function(parent: Instance)
			return Kit.card({
				parent = parent,
				size = cell,
				onClick = function(item: any)
					item.equipped = not item.equipped
					refresh()
				end,
			})
		end,
	})
	refresh()
end

--- Öffnet das Beispiel-Inventar (baut es beim ersten Mal).
function Inventar.open()
	if panel == nil then
		build()
	end
	panel.open()
end

function Inventar.close()
	if panel then
		panel.close()
	end
end

function Inventar.isOpen(): boolean
	return panel ~= nil and panel.isOpen()
end

function Inventar.toggle()
	if Inventar.isOpen() then
		Inventar.close()
	else
		Inventar.open()
	end
end

--- Mehr Beispiel-Dinos (Leistungstest Raster, z. B. 600).
function Inventar.setCount(count: number)
	all = Data.build(count)
	if panel then
		refresh()
	end
end

return Inventar
