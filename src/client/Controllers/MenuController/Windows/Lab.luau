--!nonstrict
--[[
	Windows/Lab.luau – Hybrid-Fuser (Menü am Fuser-Gerät in der Lobby) im Stil «Sonniges Urzeittal»
	(Phase 2 UI, 09.12.2026, Agent REBIRTH). Vorher: DNA-Labor (Agent 28).

	Aufbau (Tafel mit blauer Kopfleiste, Theme.menuFamily.Fuser = "collect", DNA-Icon schräg):
	  links  Bühne: [Dino 1] + [Partner] -> [Hybrid]. Leere Plätze sind Kit.slot ("+"), gefüllte Plätze Kit.card.
	         Der Hybrid ist eine Karte mit Strahlen; noch nicht entdeckt = dunkle Silhouette mit "?" und "???".
	         Darunter Name, "Beide Dinos werden verbraucht" (bzw. Sperrgrund in Rot), unten "Du hast ..." und der
	         grüne Knopf "Kaufen" mit dem Fossilien-Preis in der Pille.
	  rechts Liste (Kit.grid mit Kit.card): Schritt 1 alle eigenen Dinos, die in irgendeinem Rezept vorkommen
	         (mit passendem Partner im Inventar zuerst). Ist Dino 1 gewählt, zeigt die Liste NUR Partner, die mit ihm
	         einen Hybriden ergeben. Gibt es keinen: freundlicher Hinweis, welche Arten fehlen.
	Klick auf einen gefüllten Platz (oder die gewählte Karte) nimmt den Dino wieder heraus.

	Der Server entscheidet alles mit Wert: Lab.Preview (Hybrid, Preis, Warnungen, Sperrgründe, previewKey),
	Lab.Fuse(uidA, uidB, previewKey). Die Rezept-Tabelle (Config.Hybrids) filtert hier nur die Liste.
	Hohe Warnungen (z. B. Dino im Team) fragen vorher mit Kit.confirm nach.
	Fusions-Animation: UIStyle/Screens/Rebirth/FuseFx.luau (einfache Fassung; Haken FuseFx.custom für die grosse
	Animation später).

	Remotes: Lab.GetInfo, Lab.Preview, Lab.Fuse, Lab.Fused (dedupliziert über fusionNumber).
	Öffnen: ctx.open("Lab"). API: open, close, isOpen.
	Bild ohne Studio: tools/uiview/neu/screens_rebirth.py (fuser, fuser_partner, fuser_fusion).
]]

local UIStyle = script.Parent.Parent.Parent.Parent:WaitForChild("UIStyle")
local Kit = require(UIStyle:WaitForChild("Kit") :: ModuleScript)
local Theme = require(UIStyle:WaitForChild("Theme") :: ModuleScript)
local FuseFx = require(UIStyle:WaitForChild("Screens"):WaitForChild("Rebirth"):WaitForChild("FuseFx") :: ModuleScript)

-- Offene Werte (virtuelle Pixel, leicht änderbar). "Compact" = Handy quer (Kit.isCompact).
local SETTINGS = {
	size = Vector2.new(780, 500), -- 11.12.2026: gleich gross wie der Shop (Wunsch des Nutzers)
	--- Breite der linken Spalte (Bühne, Infos, Knopf).
	stageWidth = 516,
	stageWidthCompact = 352,
	--- Karten der Bühne (Eltern und Hybrid gleich gross, der Hybrid hat Strahlen).
	card = Vector2.new(140, 174),
	cardCompact = Vector2.new(88, 110),
	glyphWidth = 30,
	glyphWidthCompact = 24,
	stagePad = 10,
	stagePadCompact = 6,
	columnGap = 12,
	columnGapCompact = 8,
	listTitleHeight = 26,
	listTitleHeightCompact = 20,
	buttonSize = Vector2.new(220, 52),
	buttonSizeCompact = Vector2.new(170, 44),
	pillSpace = 13,
	--- Wartezeit nach einer Inventar-Änderung, bevor die Vorschau neu gefragt wird.
	previewDelay = 0.4,
	texts = {
		title = "Hybrid-Fuser",
		buy = "Kaufen",
		consumes = "Beide Dinos werden verbraucht",
		pickFirst = "Wähle deinen ersten Dino",
		pickPartner = "Wähle einen Partner",
		listFirst = "Deine Dinos",
		listPartner = "Passt zu %s",
		checking = "Der Fuser prüft ...",
		noHybrid = "Diese zwei ergeben keinen Hybriden.",
		unreachable = "Der Fuser ist gerade nicht erreichbar.",
		emptyFirst = "Du hast noch keinen Dino, der zu einem Hybriden passt. Öffne Eier im Shop!",
		--- Nennt nur die Zahl der fehlenden Arten, keine Namen (Rezepte zeigt erst die Vorschau, docs/systeme/Lab.md).
		noPartner = "Kein passender Partner im Inventar. %s passt zu %s, die du noch nicht hast. Öffne Eier und sammle weiter!",
		noPartnerShort = "Kein passender Partner im Inventar.",
		hidden = "???",
		have = "Du hast",
		confirmTitle = "BIST DU SICHER?",
		confirmYes = "Ja, fusionieren",
		changed = "Ein Dino hat sich geändert. Bitte prüfe die Vorschau noch einmal.",
		hybridsCannot = "Hybride können nicht noch einmal fusioniert werden.",
	},
}

return function(ctx)
	local State = ctx.State
	local Remotes = ctx.Remotes
	local Util = ctx.Util
	local OldKit = ctx.Kit -- Toasts (Band 100) und Dino-Namen
	local HybridsConfig = ctx.Config.Hybrids
	local T = SETTINGS.texts

	local handle = {}
	local panel = nil
	local compact = false
	local built = false

	local slotUids: { string? } = { nil, nil }
	local preview = nil
	local previewError: string? = nil
	local previewLoading = false
	local previewToken = 0
	local info = nil -- Lab.GetInfo
	local fusing = false
	local lastShownFusion = nil

	-- Aufbau-Teile
	local places = {} -- [1], [2], [3] = { holder, slot, card }
	local nameLabel, lineLabel, haveLabel, buyButton
	local listTitle, grid, hintLabel

	---------------------------------------------------------------------------
	-- Hilfen
	---------------------------------------------------------------------------
	local function toast(text: string, kind: string?)
		if OldKit and type(OldKit.toast) == "function" then
			OldKit.toast(text, kind or "warning")
		end
	end

	local function dinoName(id: string): string
		if OldKit and type(OldKit.dinoName) == "function" then
			return OldKit.dinoName(id)
		end
		return id
	end

	local function nameOf(dino): string
		return tostring(dino.name or dinoName(dino.dinoId or "?"))
	end

	local function red(): Color3
		return Kit.tabColors("deny").top
	end

	local function setPill(candy, text: string)
		local pill = candy.button:FindFirstChild("Pill")
		local price = pill and pill:FindFirstChild("Price")
		if price and price:IsA("TextLabel") then
			price.Text = text
		end
	end

	--- Rezept-Partner je Art: partners[artA][artB] = Hybrid (nur zum Filtern, der Server entscheidet).
	local partners: { [string]: { [string]: any } } = {}
	for _, def in HybridsConfig.list do
		local p = def.parents
		if type(p) == "table" and p[1] and p[2] and p[1] ~= p[2] then
			partners[p[1]] = partners[p[1]] or {}
			partners[p[2]] = partners[p[2]] or {}
			partners[p[1]][p[2]] = def
			partners[p[2]][p[1]] = def
		end
	end

	local function canPair(a, b): boolean
		if a == nil or b == nil or a.uid == b.uid or a.isHybrid or b.isHybrid then
			return false
		end
		return HybridsConfig.getHybridFor(a.dinoId, b.dinoId) ~= nil
	end

	local function cardItem(dino, selected: boolean?)
		return {
			uid = dino.uid,
			dinoId = dino.dinoId,
			name = nameOf(dino),
			rarity = dino.rarity,
			variant = dino.variant,
			level = dino.level,
			selected = selected == true,
			dino = dino,
		}
	end

	local function balance(): number
		if preview and preview.currencyBalance then
			return preview.currencyBalance
		elseif info and info.currencyBalance then
			return info.currencyBalance
		end
		return (State.getCurrency())
	end

	---------------------------------------------------------------------------
	-- Vorschau (Server)
	---------------------------------------------------------------------------
	local render -- vorwärts

	local function requestPreview()
		previewToken += 1
		local mine = previewToken
		preview = nil
		previewError = nil
		if slotUids[1] == nil or slotUids[2] == nil then
			previewLoading = false
			render()
			return
		end
		previewLoading = true
		render()
		local uidA, uidB = slotUids[1], slotUids[2]
		task.spawn(function()
			local ok, response = Remotes.invoke("Lab", "Preview", uidA, uidB)
			if mine ~= previewToken then
				return
			end
			previewLoading = false
			if ok and type(response) == "table" then
				if response.ok == true then
					preview = response
				else
					previewError = Util.messageOf(response, T.unreachable)
				end
			else
				previewError = T.unreachable
			end
			render()
		end)
	end

	local function setSlot(index: number, uid: string?)
		slotUids[index] = uid
		if index == 1 and uid == nil then
			slotUids[2] = nil
		end
		if grid then
			grid.scrollToTop()
		end
		requestPreview()
	end

	local function onPick(item)
		local dino = item and item.dino
		if dino == nil or fusing then
			return
		end
		if dino.isHybrid then
			toast(T.hybridsCannot)
			return
		end
		if slotUids[1] == dino.uid then
			setSlot(1, nil)
		elseif slotUids[2] == dino.uid then
			setSlot(2, nil)
		elseif slotUids[1] == nil then
			setSlot(1, dino.uid)
		else
			setSlot(2, dino.uid) -- ersetzt einen gewählten Partner
		end
	end

	---------------------------------------------------------------------------
	-- Fusion
	---------------------------------------------------------------------------
	local function onFused(result)
		if type(result) ~= "table" or result.ok ~= true or type(result.hybrid) ~= "table" then
			return
		end
		if result.fusionNumber ~= nil and result.fusionNumber == lastShownFusion then
			return
		end
		lastShownFusion = result.fusionNumber
		fusing = false
		-- Startpunkte und Karten der Eltern für die Animation merken, dann leeren
		local fromA = places[1] and places[1].card.button
		local fromB = places[2] and places[2].card.button
		local itemA = places[1] and places[1].card.get()
		local itemB = places[2] and places[2].card.get()
		slotUids = { nil, nil }
		preview = nil
		previewError = nil
		if info and result.currencyBalance then
			info.currencyBalance = result.currencyBalance
		end
		task.spawn(State.refreshInventory)
		if handle.isOpen() then
			FuseFx.play({
				parent = panel.holder,
				width = panel.size().X,
				fromA = fromA,
				fromB = fromB,
				itemA = itemA,
				itemB = itemB,
				hybrid = result.hybrid,
				firstTime = result.firstTime == true,
				newLexiconEntry = result.newLexiconEntry == true,
				onDone = function()
					if handle.isOpen() then
						render()
					end
				end,
			})
			render()
		else
			toast(`{tostring(result.hybrid.name or "Hybrid")} ist fertig!`, "success")
		end
	end

	local function sendFuse()
		if fusing or preview == nil then
			return
		end
		local uidA, uidB, key = slotUids[1], slotUids[2], preview.previewKey
		fusing = true
		render()
		task.spawn(function()
			local ok, result = Remotes.invoke("Lab", "Fuse", uidA, uidB, key)
			if ok and type(result) == "table" and result.ok == true then
				onFused(result)
				return
			end
			fusing = false
			if ok and type(result) == "table" then
				if type(result.preview) == "table" then
					preview = result.preview
					toast(T.changed)
				else
					toast(Util.messageOf(result, T.unreachable), "error")
				end
			else
				toast(T.unreachable, "error")
			end
			render()
		end)
	end

	local function onBuy()
		if fusing then
			return
		end
		if preview == nil or preview.canFuse ~= true then
			local reason = previewError
				or (preview and preview.blockers and preview.blockers[1] and preview.blockers[1].text)
				or (preview and preview.message)
				or (if slotUids[1] == nil then T.pickFirst else T.pickPartner)
			toast(tostring(reason))
			return
		end
		local high = {}
		for _, warning in preview.warnings or {} do
			if warning.severity == "high" then
				table.insert(high, tostring(warning.text))
			end
		end
		if #high == 0 then
			sendFuse()
			return
		end
		local a, b = State.getDino(slotUids[1]), State.getDino(slotUids[2])
		local loses = {}
		for _, d in { a, b } do
			if d then
				table.insert(loses, `{nameOf(d)} (Lv {d.level or 1})`)
			end
		end
		table.insert(loses, `{Kit.integer(preview.cost or 0)} {preview.currencyName or "Fossilien"}`)
		local hybrid = preview.hybrid or {}
		local discovered = if hybrid.discovered ~= nil then hybrid.discovered else not hybrid.firstTime
		Kit.confirm({
			title = T.confirmTitle,
			text = table.concat(high, " "),
			loses = loses,
			keeps = { if discovered then tostring(hybrid.name or "Hybrid") else "Neuer Hybrid" },
			yesText = T.confirmYes,
			yesColor = "confirm",
			family = Theme.menuFamily.Fuser,
			icon = "dna",
			onYes = sendFuse,
		})
	end

	---------------------------------------------------------------------------
	-- Anzeigen
	---------------------------------------------------------------------------
	local function showPlace(index: number, item, icon: string?)
		local place = places[index]
		if item then
			place.slot.button.Visible = false
			place.card.button.Visible = true
			place.card.set(item)
		else
			place.card.button.Visible = false
			place.slot.button.Visible = true
			place.slot.setIcon(icon)
		end
	end

	local function listItems(): ({ any }, string?)
		local all = State.getDinos()
		local a = if slotUids[1] then State.getDino(slotUids[1]) else nil
		local items = {}
		if a == nil then
			-- Schritt 1: Arten, die in einem Rezept vorkommen; mit Partner im Inventar zuerst
			local owned: { [string]: number } = {}
			for _, d in all do
				if not d.isHybrid then
					owned[d.dinoId] = (owned[d.dinoId] or 0) + 1
				end
			end
			local list = {}
			for _, d in all do
				if not d.isHybrid and partners[d.dinoId] then
					local has = false
					for other in partners[d.dinoId] do
						if (owned[other] or 0) > 0 then
							has = true
							break
						end
					end
					table.insert(list, { dino = d, has = has })
				end
			end
			Util.sortStable(list, function(x, y)
				if x.has ~= y.has then
					return x.has
				end
				if (x.dino.rarityOrder or 0) ~= (y.dino.rarityOrder or 0) then
					return (x.dino.rarityOrder or 0) > (y.dino.rarityOrder or 0)
				end
				return (x.dino.level or 1) > (y.dino.level or 1)
			end)
			for _, row in list do
				table.insert(items, cardItem(row.dino))
			end
			return items, if #items == 0 then T.emptyFirst else nil
		end
		-- Schritt 2: nur passende Partner
		local list = {}
		for _, d in all do
			if canPair(a, d) then
				table.insert(list, d)
			end
		end
		Util.sortStable(list, function(x, y)
			if (x.rarityOrder or 0) ~= (y.rarityOrder or 0) then
				return (x.rarityOrder or 0) > (y.rarityOrder or 0)
			end
			return (x.level or 1) > (y.level or 1)
		end)
		table.insert(items, cardItem(a, true)) -- Dino 1 bleibt vorne (Klick = herausnehmen)
		for _, d in list do
			table.insert(items, cardItem(d, d.uid == slotUids[2]))
		end
		if #list == 0 then
			local missing = 0
			for _ in partners[a.dinoId] or {} do
				missing += 1
			end
			if missing == 0 then
				return items, T.noPartnerShort
			end
			return items, string.format(T.noPartner, nameOf(a), if missing == 1 then "1 Art" else `{missing} Arten`)
		end
		return items, nil
	end

	render = function()
		if not built then
			return
		end
		local a = if slotUids[1] then State.getDino(slotUids[1]) else nil
		local b = if slotUids[2] then State.getDino(slotUids[2]) else nil
		showPlace(1, if a then cardItem(a) else nil, nil)
		showPlace(2, if b then cardItem(b) else nil, nil)

		-- Hybrid-Platz und Texte
		local hybrid = preview and preview.hasHybrid and preview.hybrid or nil
		local title, line, lineColor = "", "", Theme.colors.textDim
		if hybrid then
			local discovered = if hybrid.discovered ~= nil then hybrid.discovered == true else hybrid.firstTime ~= true
			showPlace(3, {
				uid = "preview",
				dinoId = hybrid.dinoId,
				name = hybrid.name,
				rarity = hybrid.rarity,
				variant = hybrid.variant,
				level = if discovered then hybrid.level else nil,
				rays = true,
				silhouette = not discovered,
			})
			title = if discovered then tostring(hybrid.name or "Hybrid") else T.hidden
			line = T.consumes
		else
			showPlace(3, nil, if previewLoading then "…" elseif preview or previewError then "✖" else "?")
			if previewLoading then
				title = T.checking
			elseif previewError then
				title, line, lineColor = T.noHybrid, previewError, red()
			elseif preview then
				title = T.noHybrid
				line = tostring(preview.message or "")
			elseif a == nil then
				title = T.pickFirst
			else
				title = T.pickPartner
			end
		end
		if preview then
			local blocker = preview.blockers and preview.blockers[1]
			local high = nil
			for _, warning in preview.warnings or {} do
				if warning.severity == "high" then
					high = warning
					break
				end
			end
			if blocker then
				line, lineColor = tostring(blocker.text), red()
			elseif high then
				line, lineColor = `{T.consumes}. {tostring(high.text)}`, Theme.colors.accent
			end
		end
		nameLabel.Text = title
		lineLabel.Text = line
		lineLabel.TextColor3 = lineColor

		-- Preis, Guthaben, Knopf
		local have = balance()
		-- Ohne Vorschau nur ein fester Preis (gibt es Preise je Seltenheit, steht "–" bis zur Vorschau)
		local fixed = info and info.cost and not (type(info.costRows) == "table" and #info.costRows > 0)
		local cost = if hybrid then preview.cost elseif fixed then info.cost else nil
		setPill(buyButton, if cost then Kit.integer(cost) else "–")
		local short = hybrid ~= nil and preview.canAfford == false
		haveLabel.Text = `{T.have} {Kit.integer(have or 0)}`
		haveLabel.TextColor3 = if short then red() else Theme.colors.text
		local ready = preview ~= nil and preview.canFuse == true and not fusing and not previewLoading
		buyButton.setText(if fusing then "…" else T.buy)
		buyButton.setColor(if ready then "confirm" else "inactive")

		-- Liste
		local items, hint = listItems()
		grid.setItems(items)
		hintLabel.Text = hint or ""
		hintLabel.Visible = hint ~= nil and #items <= 1
		if a then
			listTitle.Text = string.format(T.listPartner, nameOf(a))
		else
			listTitle.Text = T.listFirst
		end
	end

	---------------------------------------------------------------------------
	-- Aufbau (beim ersten Öffnen)
	---------------------------------------------------------------------------
	local function build()
		Kit.screen("menus")
		compact = Kit.isCompact()
		panel = Kit.panel({
			name = "Lab",
			title = T.title,
			icon = "dna",
			family = Theme.menuFamily.Fuser,
			size = SETTINGS.size,
			info = "",
			onClose = function()
				slotUids = { nil, nil }
				preview = nil
				previewError = nil
			end,
		})
		local body = panel.body
		local stageW = if compact then SETTINGS.stageWidthCompact else SETTINGS.stageWidth
		local card = if compact then SETTINGS.cardCompact else SETTINGS.card
		local glyphW = if compact then SETTINGS.glyphWidthCompact else SETTINGS.glyphWidth
		local pad = if compact then SETTINGS.stagePadCompact else SETTINGS.stagePad
		local gap = if compact then SETTINGS.columnGapCompact else SETTINGS.columnGap
		local buttonSize = if compact then SETTINGS.buttonSizeCompact else SETTINGS.buttonSize

		-- links: Bühne
		local left = Kit.new("Frame", { Name = "Left", Size = UDim2.new(0, stageW, 1, 0) }, body)
		local stage = Kit.new("Frame", {
			Name = "Stage",
			Size = UDim2.new(1, 0, 0, card.Y + 2 * pad),
			BackgroundColor3 = Theme.colors.field,
			BackgroundTransparency = 0.15,
			corner = Theme.corner.field,
			stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
			list = { dir = "H", gap = 4, ha = "Center", va = "Center" },
		}, left)
		local function glyph(order: number, text: string)
			Kit.text({
				Name = "Glyph" .. order,
				text = text,
				font = "title",
				size = if compact then Theme.textSize.large else Theme.textSize.title,
				color = Theme.colors.accent,
				Size = UDim2.fromOffset(glyphW, card.Y),
				LayoutOrder = order,
			}, stage)
		end
		for index = 1, 3 do
			local holder = Kit.new("Frame", {
				Name = "Place" .. index,
				Size = UDim2.fromOffset(card.X, card.Y),
				LayoutOrder = index * 2 - 1,
			}, stage)
			local slot = Kit.slot({
				name = "Empty",
				parent = holder,
				size = card.X,
				onClick = function()
					if index == 1 and slotUids[1] then
						setSlot(1, nil)
					elseif index == 2 and slotUids[2] then
						setSlot(2, nil)
					end
				end,
			})
			slot.button.Size = UDim2.fromOffset(card.X, card.Y)
			local cardHandle = Kit.card({
				parent = holder,
				size = card,
				onClick = function()
					if index < 3 and not fusing then
						setSlot(index, nil)
					end
				end,
			})
			cardHandle.button.Visible = false
			places[index] = { holder = holder, slot = slot, card = cardHandle }
		end
		glyph(2, "+")
		glyph(4, "=")
		-- STUDIO-TEST: "=" statt Pfeil (Pfeil-Zeichen fehlen in LuckiestGuy evtl.); bei Bedarf Icon nehmen.

		-- Texte unter der Bühne
		local textTop = card.Y + 2 * pad + (if compact then 4 else 10)
		nameLabel = Kit.text({
			Name = "HybridName",
			text = "",
			font = "title",
			size = if compact then Theme.textSize.body + 3 else Theme.textSize.large + 2,
			Position = UDim2.fromOffset(0, textTop),
			Size = UDim2.new(1, 0, 0, if compact then 22 else 32),
			TextScaled = true,
		}, left)
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = if compact then Theme.textSize.body + 3 else Theme.textSize.large + 2
		limit.MinTextSize = 10
		limit.Parent = nameLabel
		lineLabel = Kit.text({
			Name = "Line",
			text = "",
			size = if compact then Theme.textSize.small else Theme.textSize.body,
			color = Theme.colors.textDim,
			Position = UDim2.fromOffset(0, textTop + (if compact then 22 else 34)),
			Size = UDim2.new(1, 0, 0, if compact then 32 else 44),
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
		}, left)

		-- unten: Guthaben links, Kaufen rechts (Preis in der Pille)
		haveLabel = Kit.text({
			Name = "Have",
			text = "",
			font = "number",
			size = if compact then Theme.textSize.body else Theme.textSize.large - 2,
			align = "Left",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 34, 1, -SETTINGS.pillSpace - (buttonSize.Y - 30) / 2),
			Size = UDim2.new(1, -(buttonSize.X + 44), 0, 30),
		}, left)
		Kit.icon("currency", if compact then 24 else 28, left, {
			Name = "HaveIcon",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 2, 1, -SETTINGS.pillSpace - (buttonSize.Y - 30) / 2),
		})
		buyButton = Kit.button({
			name = "BuyButton",
			text = T.buy,
			icon = "dna",
			color = "inactive",
			size = buttonSize,
			anchor = Vector2.new(1, 1),
			position = UDim2.new(1, -4, 1, -SETTINGS.pillSpace),
			pill = { icon = "currency", text = "–" },
			parent = left,
			onClick = onBuy,
		})

		-- rechts: Liste
		local right = Kit.new("Frame", {
			Name = "Right",
			Position = UDim2.fromOffset(stageW + gap, 0),
			Size = UDim2.new(1, -(stageW + gap), 1, 0),
		}, body)
		local titleH = if compact then SETTINGS.listTitleHeightCompact else SETTINGS.listTitleHeight
		listTitle = Kit.text({
			Name = "ListTitle",
			text = T.listFirst,
			font = "title",
			size = if compact then Theme.textSize.body else Theme.textSize.large - 4,
			align = "Left",
			Position = UDim2.fromOffset(4, 0),
			Size = UDim2.new(1, -8, 0, titleH),
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, right)
		local field = Kit.new("Frame", {
			Name = "Field",
			Position = UDim2.fromOffset(0, titleH + 4),
			Size = UDim2.new(1, 0, 1, -(titleH + 4)),
			BackgroundColor3 = Theme.colors.field,
			BackgroundTransparency = 0.15,
			corner = Theme.corner.field,
			stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
		}, right)
		local cell = if compact
			then Vector2.new(Theme.sizes.cardWidthCompact, Theme.sizes.cardHeightCompact)
			else Vector2.new(Theme.sizes.cardWidth, Theme.sizes.cardHeight)
		grid = Kit.grid({
			parent = field,
			size = UDim2.new(1, -4, 1, -4),
			position = UDim2.fromOffset(2, 2),
			cell = cell,
			pad = Theme.spacing.s,
			emptyText = "",
			makeCell = function(parent: Instance)
				return Kit.card({ parent = parent, size = cell, onClick = onPick })
			end,
		})
		hintLabel = Kit.text({
			Name = "Hint",
			text = "",
			size = if compact then Theme.textSize.body else Theme.textSize.large - 2,
			color = Theme.colors.textDim,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -10),
			Size = UDim2.new(1, -24, 0.5, -10),
			TextWrapped = true,
			ZIndex = 5,
			Visible = false,
		}, field)
		built = true
	end

	local pendingPreview = false
	State.on("inventory", function()
		if not handle.isOpen() then
			return
		end
		-- Dinos, die nicht mehr existieren, herausnehmen; sonst Vorschau auffrischen (Level, Schutz ...)
		local changed = false
		for index = 1, 2 do
			local uid = slotUids[index]
			if uid and State.getDino(uid) == nil then
				slotUids[index] = nil
				changed = true
			end
		end
		if slotUids[1] == nil then
			slotUids[2] = nil
		end
		render()
		if (changed or (slotUids[1] and slotUids[2])) and not fusing and not pendingPreview then
			pendingPreview = true
			task.delay(SETTINGS.previewDelay, function()
				pendingPreview = false
				if handle.isOpen() and not fusing then
					requestPreview()
				end
			end)
		end
	end)

	Remotes.listen("Lab", "Fused", onFused)

	handle.open = function()
		if not built then
			build()
		end
		panel.open()
		render()
		task.spawn(function()
			State.refreshInventory()
			local ok, response = Remotes.invoke("Lab", "GetInfo")
			if ok and type(response) == "table" and response.ok ~= false then
				info = response
				if handle.isOpen() then
					render()
				end
			end
		end)
	end
	handle.close = function()
		if panel then
			panel.close()
		end
	end
	handle.isOpen = function()
		return panel ~= nil and panel.isOpen()
	end
	return handle
end
