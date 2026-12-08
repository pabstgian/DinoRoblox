--!strict
--[[
	UIStyle/Demo/Baukasten.luau – Musterseite des Baukastens (Kontrollpunkt Phase 1): alle Button-Farben, alle
	sieben Seltenheits-Karten, Fortschrittsbalken, Währungen, Slot, runder HUD-Knopf mit rotem Punkt, Tabs und
	das Bestätigungsfenster. Öffnen: Entwickler-Schalter (Studio, Taste F7).
]]

local UIStyle = script.Parent.Parent
local Kit = require(UIStyle.Kit)
local Theme = require(UIStyle.Theme)
local Data = require(script.Parent.Data)

local Baukasten = {}

local panel: any = nil

--- Beispiel-Karte je Seltenheit (erste passende aus Demo/Data, Gewöhnlich mit Level 1).
local function cardItems(): { any }
	local out = {}
	for _, rarityId in Theme.rarityOrder do
		for i, b in Data.base do
			if b.rarity == rarityId then
				local item = table.clone(b)
				item.uid = "R" .. i
				table.insert(out, item)
				break
			end
		end
	end
	return out
end

--- Abschnitt mit Titel und umbrechender Zeile. Rückgabe: Zeile.
local function section(list: Instance, order: number, title: string, height: number): Frame
	Kit.text({
		Name = "Title" .. order,
		text = title,
		font = "title",
		size = Theme.textSize.large - 2,
		align = "Left",
		Size = UDim2.new(1, 0, 0, 28),
		LayoutOrder = order * 2 - 1,
	}, list)
	local row: Frame = Kit.new("Frame", {
		Name = "Row" .. order,
		Size = UDim2.new(1, 0, 0, height),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = order * 2,
		list = { dir = "H", gap = Theme.spacing.m, va = "Center" },
		pad = { l = 14, r = 6, t = 8, b = 10 },
	}, list)
	local layout = row:FindFirstChildOfClass("UIListLayout")
	if layout then
		layout.Wraps = true
	end
	return row
end

local function build()
	panel = Kit.panel({
		name = "Baukasten",
		title = "Baukasten",
		icon = "🧰",
		family = "economy",
		size = Vector2.new(1040, 640),
		info = "Sonniges Urzeittal",
	})
	local list = Kit.scrollList({ parent = panel.body, gap = 2, pad = { l = 2, r = 10, t = 2, b = 8 } })
	local listLayout = list:FindFirstChildOfClass("UIListLayout")
	if listLayout then
		listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	end

	-- 1) Buttons in allen Farben
	local buttons = section(list, 1, "Buttons", Theme.sizes.buttonHeight + 16)
	local h = Theme.sizes.buttonHeight
	Kit.button({ parent = buttons, layoutOrder = 1, text = "Kaufen", icon = "check", color = "confirm", size = Vector2.new(170, h) })
	Kit.button({ parent = buttons, layoutOrder = 2, text = "Verkaufen", icon = "sell", color = "deny", size = Vector2.new(190, h) })
	Kit.button({ parent = buttons, layoutOrder = 3, text = "Reroll R$40", icon = "🎲", color = "robux", size = Vector2.new(210, h) })
	Kit.button({
		parent = buttons,
		layoutOrder = 4,
		text = "Mehr Platz",
		icon = "slots",
		color = "info",
		size = Vector2.new(200, h),
		pill = { icon = "currency", text = "250" },
	})
	local timer = Kit.button({ parent = buttons, layoutOrder = 5, text = "4:59", icon = "timer", color = "inactive", size = Vector2.new(130, h) })
	timer.setEnabled(false)
	Kit.button({ parent = buttons, layoutOrder = 6, text = "Abgeholt", icon = "check", color = "amber", size = Vector2.new(170, h) })
	local round = Kit.roundButton({ parent = buttons, layoutOrder = 7, icon = "shop", label = "Store", color = Theme.families.economy })
	round.setBadge(3)

	-- 2) Karten in allen sieben Seltenheiten
	local cards = section(list, 2, "Karten", Theme.sizes.cardHeight + 16)
	for i, item in cardItems() do
		Kit.card({ parent = cards, layoutOrder = i, item = item })
	end

	-- 3) Bausteine
	local parts = section(list, 3, "Bausteine", 110)
	local bar = Kit.new("Frame", { Name = "Bars", Size = UDim2.fromOffset(300, 96), LayoutOrder = 1 }, parts)
	Kit.progress({ parent = bar, size = UDim2.new(1, 0, 0, Theme.sizes.progressHeight), value = 100, max = 500 })
	Kit.currency({ parent = bar, icon = "coins", value = 1300, size = Vector2.new(140, 38), position = UDim2.fromOffset(14, 48) })
	Kit.currency({ parent = bar, icon = "currency", value = 10000, size = Vector2.new(130, 38), position = UDim2.fromOffset(170, 48) })
	Kit.slot({ parent = parts, layoutOrder = 2, size = 90 })
	Kit.slot({ parent = parts, layoutOrder = 3, size = 90, icon = "dino" })
	Kit.tabs({
		parent = parts,
		layoutOrder = 4,
		vertical = true,
		size = Vector2.new(150, 40),
		items = {
			{ id = "Common", text = "Gewöhnlich", color = "Common" },
			{ id = "Epic", text = "Episch", color = "Epic", progress = "3/12" },
			{ id = "Secret", text = "Secret", color = "Secret" },
		},
		selected = "Epic",
	})
	Kit.button({
		parent = parts,
		layoutOrder = 5,
		text = "Bist du sicher?",
		color = "deny",
		size = Vector2.new(220, h),
		onClick = Baukasten.confirm,
	})
end

--- Öffnet das Bestätigungsfenster als Beispiel (Rebirth-Text).
function Baukasten.confirm()
	Kit.confirm({
		title = "BIST DU SICHER?",
		text = "Rebirth setzt deinen Fortschritt zurück.",
		loses = { "Münzen", "Glück (mit Bonus)", "Zonen (zurück zu Trias I)" },
		keeps = { "Dinos und Hybride", "Fossilien", "Traits und Käufe" },
		yesText = "Ja, Rebirth",
		icon = "rebirth",
	})
end

function Baukasten.open()
	if panel == nil then
		build()
	end
	panel.open()
end

function Baukasten.close()
	if panel then
		panel.close()
	end
end

function Baukasten.isOpen(): boolean
	return panel ~= nil and panel.isOpen()
end

function Baukasten.toggle()
	if Baukasten.isOpen() then
		Baukasten.close()
	else
		Baukasten.open()
	end
end

return Baukasten
