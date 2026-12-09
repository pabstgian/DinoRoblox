--!nonstrict
--[[
	UIStyle/Screens/Rebirth/LexiconDetail.luau – Detail-Tafel eines Lexikon-Eintrags (Phase 2 UI, Agent REBIRTH).

	Wird von MenuController/Windows/Lexicon.luau geöffnet (Klick auf eine Karte). Band "dialogs" (19), liegt über
	dem Lexikon. Aufbau: links grosse Karte (Kit.card mit Strahlen; nicht gefunden = Silhouette mit "?"), rechts
	Seltenheit und Zeitalter, Werte auf Level 1, Spezial, Passiv (Hybride), Eltern (Hybride), Fakt; unten die
	Varianten als Chips (gefunden = Farbe der Variante, sonst "?"). Klick auf einen gefundenen Chip zeigt die Karte
	in dieser Variante.

	    local detail = LexiconDetail.new()
	    detail.show({ found = true, dinoId = "Triceratops", name = "Triceratops", rarity = "Epic",
	        number = "#012", category = "Kreide", variants = { { id = "None", have = true }, ... },
	        stats = { hp, attack, defense, speed }, special = { name, description }, passive = { description },
	        parents = { "T-Rex", "Triceratops" }, fact = "..." })
	    detail.close()   detail.isOpen()

	Nur Anzeige (Daten liefert das Lexikon-Fenster aus Katalog, Masken und den geteilten Modulen).
	Bild ohne Studio: tools/uiview/neu/screens_rebirth.py (lexikon_detail).
]]

local UIStyle = script.Parent.Parent.Parent
local Kit = require(UIStyle:WaitForChild("Kit") :: ModuleScript)
local Theme = require(UIStyle:WaitForChild("Theme") :: ModuleScript)

local LexiconDetail = {}

-- Offene Werte (virtuelle Pixel). "Compact" = Handy quer.
LexiconDetail.Settings = {
	size = Vector2.new(640, 420),
	card = Vector2.new(160, 196),
	cardCompact = Vector2.new(112, 138),
	chip = Vector2.new(76, 30),
	chipCompact = Vector2.new(70, 26),
	chipGap = 6,
	hiddenText = "Noch nicht entdeckt. Öffne Eier im Shop, erschaffe Hybride im Fuser oder tausche mit anderen Spielern.",
	statsTitle = "Werte auf Level 1",
	--- Reihenfolge und Icons der Werte (Config/UiIcons).
	stats = { { key = "hp", icon = "hp" }, { key = "attack", icon = "attack" }, { key = "defense", icon = "defense" }, { key = "speed", icon = "speed" } },
}

--- Name der Variante für den Chip ("None" = Normal).
local function variantLabel(id: string): string
	local style = Theme.variant(id)
	if style then
		return `{style.symbol} {style.name}`
	end
	return "Normal"
end

function LexiconDetail.new()
	local S = LexiconDetail.Settings
	local panel = nil
	local compact = false

	local function ensure()
		if panel ~= nil then
			return
		end
		Kit.screen("dialogs")
		compact = Kit.isCompact()
		panel = Kit.panel({
			name = "LexiconDetail",
			title = "",
			icon = "lexicon",
			family = Theme.menuFamily.Index,
			band = "dialogs",
			size = S.size,
			info = "",
		})
	end

	local function line(parent: Instance, order: number, text: string, size: number, color: Color3?, font: string?)
		return Kit.text({
			Name = "Line" .. order,
			text = text,
			font = font or "text",
			size = size,
			color = color,
			align = "Left",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextWrapped = true,
			LayoutOrder = order,
		}, parent)
	end

	local function show(info: { [string]: any })
		ensure()
		local body = panel.body
		Kit.clear(body)
		local found = info.found == true
		panel.setTitle(if found then tostring(info.name or "?") else "???")
		panel.setInfo(tostring(info.number or ""))

		local cardSize = if compact then S.cardCompact else S.card
		local chipSize = if compact then S.chipCompact else S.chip
		local item = {
			uid = info.dinoId,
			dinoId = info.dinoId,
			name = info.name,
			rarity = info.rarity,
			variant = "None",
			rays = true,
			silhouette = not found,
		}
		local card = Kit.card({ parent = body, size = cardSize, position = UDim2.fromOffset(0, 0), item = item })

		-- rechts: Text (scrollt, falls ein Fakt lang ist)
		local variantsH = 22 + chipSize.Y + 8
		local right = Kit.scrollList({
			parent = body,
			name = "Info",
			position = UDim2.fromOffset(cardSize.X + 14, 0),
			size = UDim2.new(1, -(cardSize.X + 14), 1, -variantsH - 6),
			gap = if compact then 4 else 6,
			pad = { l = 2, r = 10, t = 2, b = 2 },
		})
		local order = 0
		local function nextOrder(): number
			order += 1
			return order
		end
		if found then
			local rarityName = Theme.rarity(info.rarity).name
			local head = line(right, nextOrder(), `{rarityName} · {tostring(info.category or "")}`, if compact then 17 else 20,
				Theme.rarityTextColor(info.rarity), "title")
			if info.rarity == "Secret" then
				Kit.fx.rainbowColor(head, "TextColor3")
			end
			if type(info.stats) == "table" then
				line(right, nextOrder(), S.statsTitle, Theme.textSize.small, Theme.colors.textDim)
				local chips = Kit.new("Frame", {
					Name = "Stats",
					Size = UDim2.new(1, 0, 0, 28),
					LayoutOrder = nextOrder(),
					list = { dir = "H", gap = 6, va = "Center" },
				}, right)
				for i, spec in S.stats do
					local value = info.stats[spec.key]
					if value ~= nil then
						local chip = Kit.new("Frame", {
							Name = "Stat_" .. spec.key,
							Size = UDim2.fromOffset(0, 26),
							AutomaticSize = Enum.AutomaticSize.X,
							LayoutOrder = i,
							BackgroundColor3 = Theme.colors.field,
							BackgroundTransparency = 0,
							corner = Theme.corner.round,
							stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
							list = { dir = "H", gap = 3, va = "Center" },
							pad = { l = 6, r = 8 },
						}, chips)
						Kit.icon(spec.icon, 18, chip, { LayoutOrder = 1 })
						Kit.text({
							Name = "Value",
							text = Kit.abbreviate(value),
							font = "number",
							size = Theme.textSize.small + 1,
							Size = UDim2.new(0, 0, 1, 0),
							AutomaticSize = Enum.AutomaticSize.X,
							LayoutOrder = 2,
						}, chip)
					end
				end
			end
			if type(info.special) == "table" and info.special.name then
				line(right, nextOrder(), `✨ {info.special.name}: {tostring(info.special.description or "")}`, Theme.textSize.small + 1)
			end
			if type(info.passive) == "table" and info.passive.description then
				line(right, nextOrder(), `🍀 Passiv: {info.passive.description}`, Theme.textSize.small + 1, Theme.colors.luck)
			end
			if type(info.parents) == "table" and #info.parents > 0 then
				line(right, nextOrder(), `🧬 Aus {table.concat(info.parents, " + ")}`, Theme.textSize.small + 1)
			end
			if type(info.fact) == "string" and info.fact ~= "" then
				line(right, nextOrder(), info.fact, Theme.textSize.small, Theme.colors.textDim)
			end
		else
			line(right, nextOrder(), tostring(info.category or ""), if compact then 17 else 20, Theme.colors.text, "title")
			line(right, nextOrder(), S.hiddenText, Theme.textSize.small + 1, Theme.colors.textDim)
		end

		-- unten: Varianten
		local variants = if type(info.variants) == "table" then info.variants else {}
		local have = 0
		for _, v in variants do
			if v.have then
				have += 1
			end
		end
		Kit.text({
			Name = "VariantsTitle",
			text = `Varianten {have}/{#variants}`,
			font = "title",
			size = Theme.textSize.body,
			align = "Left",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, -(chipSize.Y + 6)),
			Size = UDim2.new(1, 0, 0, 22),
		}, body)
		local row = Kit.new("Frame", {
			Name = "Variants",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, -2),
			Size = UDim2.new(1, 0, 0, chipSize.Y),
			list = { dir = "H", gap = S.chipGap, va = "Center" },
		}, body)
		for i, v in variants do
			local style = Theme.variant(v.id)
			local color = if style then style.color else Theme.colors.fieldStroke
			local chip = Kit.new("TextButton", {
				Name = "Variant_" .. tostring(v.id),
				Text = "",
				AutoButtonColor = false,
				Size = UDim2.fromOffset(chipSize.X, chipSize.Y),
				LayoutOrder = i,
				BackgroundColor3 = if v.have then color else Theme.colors.field,
				BackgroundTransparency = 0,
				corner = Theme.corner.round,
				stroke = { color = Theme.colors.outline, thickness = 2 },
				textStroke = false,
			}, row)
			chip:SetAttribute("AutoClickSound", false)
			local label = Kit.text({
				Name = "Label",
				text = if v.have then variantLabel(v.id) else "?",
				size = 13,
				color = if v.have then Theme.colors.text else Theme.colors.textDim,
				Size = UDim2.new(1, -8, 1, 0),
				Position = UDim2.fromOffset(4, 0),
				TextScaled = true,
			}, chip)
			local limit = Instance.new("UITextSizeConstraint")
			limit.MaxTextSize = 13
			limit.MinTextSize = 8
			limit.Parent = label
			if v.have then
				if v.id == "Rainbow" then
					Kit.fx.rainbowColor(chip, "BackgroundColor3")
				end
				chip.Activated:Connect(function()
					Kit.sound("click")
					local copy = table.clone(item)
					copy.variant = v.id
					card.set(copy)
				end)
			end
		end
		panel.open()
	end

	return {
		show = show,
		close = function()
			if panel then
				panel.close()
			end
		end,
		isOpen = function()
			return panel ~= nil and panel.isOpen()
		end,
	}
end

return LexiconDetail
