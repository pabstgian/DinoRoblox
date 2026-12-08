--!nonstrict
--[[
	Windows/Lab.luau – DNA-Labor (Agent 28).

	Zwei Eltern-Dinos wählen, Vorschau vom Server (entsteht ein Hybrid? Kosten, Warnungen, Sperrgründe), bestätigen,
	Fusion. Beim ERSTEN Mal eines Hybriden läuft eine Enthüllungs-Animation (Silhouette -> Blitz -> Modell).

	UI-Stil-Runde 08.12.2026 (Roblox-Stil): links die Dino-Liste, rechts die Fusions-Bühne: zwei grosse Eltern-Plätze
	mit "+" dazwischen, darunter ein Pfeil und das Ergebnis in der Mitte (Hybrid-Karte, "?" vorher, "✖" ohne Hybrid),
	Stat-Marken des Hybrids. Unten fest: Kosten als grosse Zahl (Pille), "Du hast …" und der grosse Knopf "Fusion!".
	Lange Erklärungen (Preisliste je Seltenheit) stehen im Tooltip der Kosten-Pille.

	Der Client nimmt keine Rezepte oder Kosten an: alles kommt aus Lab.Preview / Lab.Fuse (docs/systeme/Lab.md).
	Die Fusion läuft nur mit dem `previewKey` der Vorschau (Server prüft alles neu).

	Remotes: Lab.GetInfo, Lab.Preview, Lab.Fuse, Lab.Fused.
	Öffnen: ctx.open("Lab")
]]

local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local SETTINGS = {
	searchWidth = 190,
	--- Wartezeit nach einer Änderung, bevor die Vorschau neu gefragt wird (Inventar-Updates).
	previewDelay = 0.4,
	--- Linke Spalte (Dino-Liste) als Anteil der Breite (kompakt / sonst).
	leftWidthCompact = 0.46,
	leftWidth = 0.5,
	--- Karten der Fusions-Bühne (virtuelle Pixel): Eltern und Ergebnis, kompakt = Handy quer.
	parentCard = Vector2.new(132, 168),
	parentCardCompact = Vector2.new(96, 122),
	resultCard = Vector2.new(148, 188),
	resultCardCompact = Vector2.new(104, 132),
	--- Feste Leiste unten (Kosten, Guthaben, Knopf "Fusion!").
	footerHeight = 68,
	footerHeightCompact = 58,
	--- Enthüllungs-Animation (Sekunden). OFFEN: Länge und Stärke nach Gefühl in Studio anpassen.
	reveal = {
		fadeIn = 0.35,
		shakeSeconds = 1.7,
		shakeStrength = 7, -- Pixel
		flashSeconds = 0.45,
		textDelay = 0.5,
		skipAfter = 0.9, -- Tippen überspringt erst nach so vielen Sekunden
	},
}

return function(ctx)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local State = ctx.State
	local Remotes = ctx.Remotes
	local Util = ctx.Util
	local CardGrid = ctx.CardGrid
	local DinoPanel = ctx.DinoPanel

	local compact = Kit.isCompact()

	local slotUids = { nil, nil } -- uid A, uid B
	local activeSlot = 1
	local preview = nil
	local previewError = nil
	local previewLoading = false
	local previewToken = 0
	local info = nil -- Lab.GetInfo
	local fusing = false
	local lastShownFusion = nil
	local search = ""

	local FUSE_TEXT = `{Theme.emoji("dna")} Fusion!`

	local handle = {}
	local win = nil
	win = Kit.window({
		title = "DNA-Labor",
		name = "Lab",
		icon = "lab",
		onOpen = function()
			task.spawn(function()
				State.refreshInventory()
				local ok, response = Remotes.invoke("Lab", "GetInfo")
				if ok and type(response) == "table" and response.ok ~= false then
					info = response
					if win and win.isOpen() then
						handle.renderRight()
					end
				end
			end)
		end,
	})
	local grid = nil
	local rightScroll = nil
	local costPill = nil
	local haveLabel = nil
	local fuseButton = nil

	local function currencyName(): string
		local _, name = State.getCurrency()
		return if info and info.currencyName then info.currencyName else name
	end

	--- Lange Preis-Erklärung (Tooltip der Kosten-Pille).
	local function costHint(): string
		if info and type(info.costRows) == "table" and #info.costRows > 0 then
			-- fast-paced 07.12.2026: Preis nach der Seltenheit des selteneren Elternteils (= Seltenheit des Hybrids).
			local parts = {}
			for _, row in info.costRows do
				table.insert(parts, `{row.rarityName or row.rarity} {Kit.fmt.int(row.cost or 0)}`)
			end
			return `Fusion kostet {currencyName()} je nach Seltenheit des Hybrids: {table.concat(parts, " · ")}.`
		elseif info and info.cost then
			return `Eine Fusion kostet {Kit.fmt.int(info.cost)} {currencyName()}.`
		end
		return "Wähle zwei Dinos. Nur bestimmte Kombinationen ergeben einen Hybriden."
	end

	---------------------------------------------------------------------------
	-- Vorschau
	---------------------------------------------------------------------------
	local function requestPreview()
		previewToken += 1
		local mine = previewToken
		preview = nil
		previewError = nil
		if slotUids[1] == nil or slotUids[2] == nil then
			previewLoading = false
			handle.renderRight()
			return
		end
		previewLoading = true
		handle.renderRight()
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
					previewError = Util.messageOf(response, "Die Vorschau ist gerade nicht möglich.")
				end
			else
				previewError = "Das Labor ist gerade nicht erreichbar."
			end
			handle.renderRight()
		end)
	end

	local function refreshGridStates()
		if grid then
			grid.refreshStates()
		end
	end

	local function setSlot(index: number, uid: string?)
		slotUids[index] = uid
		refreshGridStates()
		requestPreview()
	end

	local function onPick(dino)
		if dino.isHybrid then
			Kit.toast("Hybride können nicht noch einmal fusioniert werden.", "warning")
			return
		end
		if slotUids[1] == dino.uid then
			activeSlot = 1
			setSlot(1, nil)
			return
		elseif slotUids[2] == dino.uid then
			activeSlot = 2
			setSlot(2, nil)
			return
		end
		local target
		if slotUids[1] == nil then
			target = 1
		elseif slotUids[2] == nil then
			target = 2
		else
			target = activeSlot
		end
		slotUids[target] = dino.uid
		activeSlot = if target == 1 then 2 else 1
		refreshGridStates()
		requestPreview()
	end

	---------------------------------------------------------------------------
	-- Enthüllung / Ergebnis
	---------------------------------------------------------------------------
	local function playReveal(result)
		local hybrid = result.hybrid
		local layer = Kit.getLayer("overlay")
		local cfg = SETTINGS.reveal
		local rarity = hybrid.rarity or "Common"
		local color = Theme.rarityColor(rarity)

		local root = Kit.new("TextButton", {
			Name = "LabReveal",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.colors.overlay,
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			Active = true,
			ZIndex = 20,
		}, layer)
		TweenService:Create(root, TweenInfo.new(cfg.fadeIn), { BackgroundTransparency = 0.05 }):Play()

		-- STUDIO-TEST: Enthüllung auf Handy-Quer (ca. 487 hoch) und PC prüfen: Bühne, Titel, Text und "Weiter" dürfen sich nicht überlappen.
		-- Aufteilung nach der echten Bildschirmhöhe: oben die Bühne, unten Titel, Text und Knopf (nichts überlappt).
		local viewportHeight = Kit.getViewport().Y
		local footerHeight = if compact then 150 else 190
		local stageHeight = math.clamp(viewportHeight - footerHeight - 28, 120, if compact then 220 else 320)
		local stageWidth = math.min(math.floor(stageHeight * 1.2), if compact then 260 else 380)
		local stagePosition = UDim2.new(0.5, 0, 0, 14)
		local stage = Kit.new("Frame", {
			Name = "Stage",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = stagePosition,
			Size = UDim2.fromOffset(stageWidth, stageHeight),
			ZIndex = 21,
		}, root)
		local glow = Kit.new("Frame", {
			Name = "Glow",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.2, 0.2),
			BackgroundColor3 = color,
			BackgroundTransparency = 0.6,
			ZIndex = 21,
			corner = Theme.corner.round,
		}, stage)
		local viewport = Kit.dinoViewport({
			parent = stage,
			dinoId = hybrid.dinoId,
			variant = "None",
			silhouette = true,
			detail = if Kit.isMobile() then "low" else "full",
			priority = true,
			fit = 0.9,
			zIndex = 22,
		})

		local footer = Kit.new("Frame", {
			Name = "Footer",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -12),
			Size = UDim2.new(0.9, 0, 0, footerHeight),
			ZIndex = 23,
			list = { dir = "V", gap = 6, ha = "Center" },
		}, root)
		local title = Kit.new("TextLabel", {
			Name = "Title",
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, 40),
			Text = "Ein neuer Hybrid entsteht ...",
			Font = Theme.font.title,
			TextSize = if compact then Theme.textSize.header else Theme.textSize.title + 4,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 23,
			textStroke = { color = Theme.colors.outline, thickness = 3 },
		}, footer)
		local details = Kit.new("TextLabel", {
			Name = "Details",
			LayoutOrder = 2,
			Size = UDim2.new(0.9, 0, 0, footerHeight - 40 - 48 - 12),
			Text = "",
			TextWrapped = true,
			Font = Theme.font.bold,
			TextSize = if compact then Theme.textSize.small + 1 else Theme.textSize.body,
			TextColor3 = Theme.colors.textDim,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextTransparency = 1,
			ZIndex = 23,
		}, footer)
		local flash = Kit.new("Frame", {
			Name = "Flash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1), -- Effekt-Farbe (Blitz)
			BackgroundTransparency = 1,
			ZIndex = 30,
		}, root)
		local closeButton = Kit.button({
			parent = footer,
			text = "Weiter",
			style = "primary",
			width = 200,
			height = 48,
			textSize = Theme.textSize.large,
			layoutOrder = 3,
			zIndex = 24,
		})
		closeButton.Visible = false

		local finished = false
		local alive = true
		local startedAt = os.clock()

		local function finishNow()
			if finished then
				return
			end
			finished = true
			viewport.setDino(hybrid.dinoId, "None", false)
			viewport.setSpin(true)
			glow.Size = UDim2.fromScale(0.9, 0.9)
			glow.BackgroundTransparency = 0.85
			stage.Position = stagePosition
			title.Text = `{hybrid.name or "Neuer Hybrid"}!`
			title.TextColor3 = color
			if Theme.isRainbowRarity(rarity) then
				Kit.rainbow(title, "TextColor3")
			end
			Kit.popIn(title, 0.5, Theme.anim.slow)
			local lines = {}
			table.insert(lines, `{hybrid.rarityName or Theme.rarityName(rarity)}`)
			if type(hybrid.strength) == "string" and hybrid.strength ~= "" then
				table.insert(lines, hybrid.strength)
			end
			if result.newLexiconEntry then
				table.insert(lines, `{Theme.emoji("lexicon")} Neu im Lexikon!`)
			end
			details.Text = table.concat(lines, "\n")
			details.TextTransparency = 0
			closeButton.Visible = true
			-- Neuer Hybrid: Konfetti (Meldungs-Ebene über allem)
			Kit.confetti({ stars = 14 })
		end

		local function close()
			alive = false
			viewport.destroy()
			root:Destroy()
		end
		closeButton.Activated:Connect(close)
		root.Activated:Connect(function()
			if not finished and os.clock() - startedAt > cfg.skipAfter then
				finishNow()
			end
		end)

		task.spawn(function()
			task.wait(cfg.fadeIn)
			-- Schütteln und Leuchten wachsen lassen
			local shakeStart = os.clock()
			local basePos = stage.Position
			local growTween = TweenService:Create(glow, TweenInfo.new(cfg.shakeSeconds, Enum.EasingStyle.Quad), {
				Size = UDim2.fromScale(1.15, 1.15),
				BackgroundTransparency = 0.25,
			})
			growTween:Play()
			while alive and not finished and os.clock() - shakeStart < cfg.shakeSeconds do
				local t = (os.clock() - shakeStart) / cfg.shakeSeconds
				local strength = cfg.shakeStrength * t
				stage.Position = basePos + UDim2.fromOffset(math.random(-100, 100) / 100 * strength, math.random(-100, 100) / 100 * strength)
				RunService.RenderStepped:Wait()
			end
			if not alive or finished then
				return
			end
			stage.Position = basePos
			-- Blitz: weiss auf, Modell tauschen, weiss ab
			TweenService:Create(flash, TweenInfo.new(cfg.flashSeconds * 0.4), { BackgroundTransparency = 0 }):Play()
			task.wait(cfg.flashSeconds * 0.4)
			if not alive then
				return
			end
			finishNow()
			TweenService:Create(flash, TweenInfo.new(cfg.flashSeconds), { BackgroundTransparency = 1 }):Play()
		end)
	end

	local function showSimpleResult(result)
		local hybrid = result.hybrid
		local lines = { `{hybrid.name or "Hybrid"} · {hybrid.rarityName or Theme.rarityName(hybrid.rarity)}` }
		if type(hybrid.strength) == "string" then
			table.insert(lines, hybrid.strength)
		end
		if result.newLexiconEntry then
			table.insert(lines, `{Theme.emoji("lexicon")} Neu im Lexikon!`)
		end
		if result.currencyBalance then
			table.insert(lines, `{Theme.emoji("currency")} {Kit.fmt.int(result.currencyBalance)} {result.currencyName or currencyName()}`)
		end
		Kit.alert({
			title = `{Theme.emoji("dna")} Fusion geschafft!`,
			lines = lines,
			kind = "success",
			build = function(container)
				local holder = Kit.new("Frame", {
					Size = UDim2.new(1, 0, 0, Theme.sizes.cardHeight + 6),
					list = { dir = "H", ha = "Center" },
				}, container)
				Kit.dinoCard({
					parent = holder,
					dino = {
						dinoId = hybrid.dinoId,
						rarity = hybrid.rarity,
						variant = hybrid.variant or "None",
						level = hybrid.level or 1,
						isHybrid = true,
					},
				})
			end,
		})
	end

	local function onFused(result)
		if type(result) ~= "table" or result.ok ~= true or type(result.hybrid) ~= "table" then
			return
		end
		if result.fusionNumber ~= nil and result.fusionNumber == lastShownFusion then
			return
		end
		lastShownFusion = result.fusionNumber
		fusing = false
		slotUids = { nil, nil }
		activeSlot = 1
		preview = nil
		previewError = nil
		if info and result.currencyBalance then
			info.currencyBalance = result.currencyBalance
		end
		task.spawn(State.refreshInventory)
		if result.firstTime then
			playReveal(result)
		else
			showSimpleResult(result)
		end
		if win.isOpen() then
			refreshGridStates()
			handle.renderRight()
		end
	end

	---------------------------------------------------------------------------
	-- Fusionieren
	---------------------------------------------------------------------------
	local function doFuse()
		if fusing or preview == nil or not preview.canFuse then
			return
		end
		local uidA, uidB, key = slotUids[1], slotUids[2], preview.previewKey
		local lines = {}
		table.insert(lines, preview.consumesText or "Beide Eltern werden verbraucht.")
		for _, warning in preview.warnings or {} do
			if warning.severity == "high" then
				table.insert(lines, "Achtung: " .. tostring(warning.text))
			end
		end
		table.insert(lines, `Kosten: {Theme.emoji("currency")} {Kit.fmt.int(preview.cost or 0)} {preview.currencyName or currencyName()}`)
		local comparison = preview.hybrid and preview.hybrid.comparison
		if type(comparison) == "table" and type(comparison.text) == "string" then
			table.insert(lines, comparison.text)
		end
		table.insert(lines, "Das kann nicht rückgängig gemacht werden.")
		Kit.confirm({
			title = `{(preview.hybrid and preview.hybrid.name) or "Hybrid"} erschaffen?`,
			lines = lines,
			confirmText = FUSE_TEXT,
			kind = "primary",
			onConfirm = function()
				if fusing then
					return
				end
				fusing = true
				handle.renderRight()
				task.spawn(function()
					local ok, result = Remotes.invoke("Lab", "Fuse", uidA, uidB, key)
					if ok and type(result) == "table" and result.ok == true then
						onFused(result)
						return
					end
					fusing = false
					if ok and type(result) == "table" then
						if result.preview then
							preview = result.preview
							Kit.toast("Ein Elternteil hat sich geändert. Bitte prüfe die Vorschau noch einmal.", "warning", 5)
						else
							Kit.alert({ title = "Fusion nicht möglich", message = Util.messageOf(result) })
						end
					else
						Kit.toast("Das Labor ist gerade nicht erreichbar.", "error")
					end
					handle.renderRight()
				end)
			end,
		})
	end

	---------------------------------------------------------------------------
	-- Rechte Seite: Fusions-Bühne (Eltern + Eltern -> Ergebnis), unten Kosten und Knopf
	---------------------------------------------------------------------------
	local function cardSize(result: boolean): Vector2
		if result then
			return if compact then SETTINGS.resultCardCompact else SETTINGS.resultCard
		end
		return if compact then SETTINGS.parentCardCompact else SETTINGS.parentCard
	end

	--- Leerer Platz: Fläche mit dickem Rand, grosses Zeichen, optional eine kurze Zeile unten.
	local function emptySlot(parent, size: Vector2, symbol: string, caption: string?, highlight: boolean, symbolColor: Color3?)
		local box = Kit.new("TextButton", {
			Name = "Empty",
			Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundColor3 = Theme.colors.slotEmpty,
			BackgroundTransparency = 0,
			Text = "",
			AutoButtonColor = false,
			corner = Theme.corner.m,
			stroke = {
				color = if highlight then Theme.colors.accent else Theme.colors.stroke,
				thickness = Theme.strokeWidth.card,
			},
		}, parent)
		Kit.new("TextLabel", {
			Name = "Symbol",
			Size = UDim2.new(1, 0, 1, if caption then -24 else 0),
			Text = symbol,
			Font = Theme.font.title,
			TextSize = Theme.textSize.huge + 6,
			TextColor3 = symbolColor or (if highlight then Theme.colors.accent else Theme.colors.textDim),
			TextXAlignment = Enum.TextXAlignment.Center,
		}, box)
		if caption then
			Kit.new("TextLabel", {
				Name = "Caption",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 4, 1, -8),
				Size = UDim2.new(1, -8, 0, 18),
				Text = caption,
				TextSize = Theme.textSize.small,
				Font = Theme.font.bold,
				TextColor3 = if highlight then Theme.colors.accent else Theme.colors.textDim,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}, box)
		end
		return box
	end

	local function parentSlot(parent, index: number, order: number)
		local uid = slotUids[index]
		local dino = if uid then State.getDino(uid) else nil
		local size = cardSize(false)
		local waiting = slotUids[1] == nil or slotUids[2] == nil
		local holder = Kit.new("Frame", {
			Name = "Parent" .. index,
			Size = UDim2.fromOffset(size.X, size.Y),
			LayoutOrder = order,
		}, parent)
		if dino then
			Kit.dinoCard({
				parent = holder,
				dino = dino,
				small = compact,
				width = size.X,
				height = size.Y,
				showFlags = false,
				onClick = function()
					activeSlot = index
					setSlot(index, nil)
				end,
			})
			-- Rotes X oben rechts: Tippen auf die Karte nimmt den Dino wieder heraus
			Kit.new("TextLabel", {
				Name = "Remove",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, 6, 0, -6),
				Size = UDim2.fromOffset(26, 26),
				BackgroundColor3 = Theme.colors.danger,
				BackgroundTransparency = 0,
				Text = "X",
				TextSize = Theme.textSize.body,
				Font = Theme.font.title,
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 12,
				corner = Theme.corner.round,
				stroke = { color = Theme.colors.outline, thickness = 2 },
			}, holder)
		else
			local box = emptySlot(holder, size, "+", "Dino wählen", activeSlot == index and waiting, nil)
			Kit.bounce(box)
			box.Activated:Connect(function()
				activeSlot = index
				handle.renderRight()
			end)
		end
	end

	local function resultSlot(parent)
		local size = cardSize(true)
		local holder = Kit.new("Frame", {
			Name = "Result",
			Size = UDim2.fromOffset(size.X, size.Y),
			LayoutOrder = 1,
		}, parent)
		if preview and preview.hasHybrid and preview.hybrid then
			local hybrid = preview.hybrid
			Kit.dinoCard({
				parent = holder,
				dino = {
					dinoId = hybrid.dinoId,
					name = hybrid.name,
					rarity = hybrid.rarity,
					variant = hybrid.variant or "None",
					level = hybrid.level or 1,
					isHybrid = true,
				},
				small = compact,
				width = size.X,
				height = size.Y,
				showFlags = false,
			})
			if hybrid.firstTime then
				local badge = Kit.pill(holder, "NEU!", Theme.colors.luck)
				badge.AnchorPoint = Vector2.new(0.5, 0.5)
				badge.Position = UDim2.new(0.5, 0, 0, 0)
				badge.ZIndex = 12
				Kit.tooltip(badge, "Erster Hybrid dieser Art!")
			end
		else
			local symbol = "?"
			local color = nil
			if previewLoading then
				symbol = "…"
			elseif previewError or (preview and not preview.hasHybrid) then
				symbol = "✖"
				color = Theme.colors.danger
			end
			emptySlot(holder, size, symbol, nil, false, color)
		end
	end

	--- Leiste unten: Kosten (grosse Zahl), Guthaben, Knopf.
	local function updateFooter()
		if costPill == nil or haveLabel == nil or fuseButton == nil then
			return
		end
		local balance = if preview and preview.currencyBalance
			then preview.currencyBalance
			elseif info and info.currencyBalance then info.currencyBalance
			else (State.getCurrency())
		haveLabel.Text = `Du hast\n{Theme.emoji("currency")} {Kit.fmt.int(balance or 0)}`
		local costColor = Theme.colors.text
		if preview and preview.hasHybrid then
			costPill.setText(Kit.fmt.int(preview.cost or 0))
			if preview.canAfford == false then
				costColor = Theme.colors.danger
			end
		elseif info and info.cost and not (type(info.costRows) == "table" and #info.costRows > 0) then
			costPill.setText(Kit.fmt.int(info.cost))
		else
			costPill.setText("–")
		end
		costPill.label.TextColor3 = costColor
		local canFuse = preview ~= nil and preview.canFuse == true and not fusing and not previewLoading
		Kit.setButton(fuseButton, { text = if fusing then "…" else FUSE_TEXT, enabled = canFuse })
	end

	function handle.renderRight()
		if rightScroll == nil then
			return
		end
		Kit.clear(rightScroll)
		local order = 0
		local function nextOrder()
			order += 1
			return order
		end

		-- Eltern: [A] + [B]
		local parentSize = cardSize(false)
		local slotsRow = Kit.new("Frame", {
			Name = "Parents",
			Size = UDim2.new(1, 0, 0, parentSize.Y + 10),
			LayoutOrder = nextOrder(),
			list = { dir = "H", gap = 10, ha = "Center", va = "Center" },
		}, rightScroll)
		parentSlot(slotsRow, 1, 1)
		Kit.new("TextLabel", {
			Name = "Plus",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(40, parentSize.Y),
			Text = "+",
			Font = Theme.font.title,
			TextSize = Theme.textSize.huge + 6,
			TextColor3 = Theme.colors.accent,
			TextXAlignment = Enum.TextXAlignment.Center,
		}, slotsRow)
		parentSlot(slotsRow, 2, 3)

		-- Pfeil und Ergebnis in der Mitte
		Kit.new("TextLabel", {
			Name = "Arrow",
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, 0, 0, if compact then 20 else 28),
			Text = "▼",
			Font = Theme.font.title,
			TextSize = if compact then Theme.textSize.large else Theme.textSize.title,
			TextColor3 = Theme.colors.accent,
			TextXAlignment = Enum.TextXAlignment.Center,
		}, rightScroll)
		local resultRow = Kit.new("Frame", {
			Name = "ResultRow",
			Size = UDim2.new(1, 0, 0, cardSize(true).Y + 10),
			LayoutOrder = nextOrder(),
			list = { dir = "H", ha = "Center", va = "Center" },
		}, rightScroll)
		resultSlot(resultRow)

		-- Kurzer Zustand unter dem Ergebnis
		local status = nil
		local statusColor = Theme.colors.textDim
		if previewLoading then
			status = "Das Labor prüft ..."
		elseif previewError then
			status = previewError
			statusColor = Theme.colors.warning
		elseif preview and not preview.hasHybrid then
			status = preview.message or "Diese Kombination ergibt keinen Hybriden."
			statusColor = Theme.colors.warning
		elseif preview == nil and (slotUids[1] == nil or slotUids[2] == nil) then
			status = "Wähle 2 Dinos aus der Liste."
		end
		if status then
			Kit.label({
				parent = rightScroll,
				text = status,
				textSize = Theme.textSize.body,
				bold = true,
				color = statusColor,
				align = "Center",
				layoutOrder = nextOrder(),
			})
		end

		if preview and preview.hasHybrid and preview.hybrid then
			local hybrid = preview.hybrid
			if hybrid.stats then
				DinoPanel.statChips(ctx, rightScroll, hybrid.stats, nextOrder())
			end
			if type(hybrid.strength) == "string" then
				Kit.label({
					parent = rightScroll,
					text = hybrid.strength,
					textSize = Theme.textSize.small + 1,
					bold = true,
					align = "Center",
					color = Theme.colors.text,
					layoutOrder = nextOrder(),
				})
			end
			if hybrid.special and hybrid.special.name then
				Kit.label({
					parent = rightScroll,
					text = `✨ {hybrid.special.name}: {hybrid.special.description or ""}`,
					textSize = Theme.textSize.small,
					color = Theme.statColor("special"),
					layoutOrder = nextOrder(),
				})
			end
			if hybrid.passive and hybrid.passive.description then
				Kit.label({
					parent = rightScroll,
					text = `Passiv: {hybrid.passive.description}`,
					textSize = Theme.textSize.small,
					color = Theme.colors.luck,
					layoutOrder = nextOrder(),
				})
			end
			-- Stärke-Vergleich Eltern gegen Hybrid (fast-paced 07.12.2026, Werte vom Server).
			-- STUDIO-TEST: Platz im kompakten Layout (Handy) prüfen.
			local comparison = hybrid.comparison
			if type(comparison) == "table" then
				if type(comparison.text) == "string" then
					Kit.label({
						parent = rightScroll,
						text = comparison.text,
						textSize = Theme.textSize.small + 1,
						color = if comparison.hybridWeakerNow then Theme.colors.warning else Theme.colors.success,
						bold = true,
						align = "Center",
						layoutOrder = nextOrder(),
					})
				end
				if type(comparison.sameLevelText) == "string" and comparison.hybridWeakerNow then
					Kit.label({
						parent = rightScroll,
						text = comparison.sameLevelText,
						textSize = Theme.textSize.small,
						color = Theme.colors.textDim,
						align = "Center",
						layoutOrder = nextOrder(),
					})
				end
				if type(comparison.parents) == "table" and type(comparison.hybridRating) == "number" then
					local parts = {}
					for _, row in comparison.parents do
						table.insert(parts, `{row.name} (Lv {row.level}) {Kit.fmt.int(row.rating or 0)}`)
					end
					Kit.label({
						parent = rightScroll,
						text = `Kampfwert: {table.concat(parts, " · ")}  ->  {hybrid.name} (Lv {hybrid.level or 1}) {Kit.fmt.int(comparison.hybridRating)}`,
						textSize = Theme.textSize.small,
						color = Theme.colors.textDim,
						layoutOrder = nextOrder(),
					})
				end
			end
			if type(preview.consumesText) == "string" then
				Kit.label({
					parent = rightScroll,
					text = preview.consumesText,
					textSize = Theme.textSize.small,
					color = Theme.colors.textDim,
					align = "Center",
					layoutOrder = nextOrder(),
				})
			end
		end
		if preview then
			for _, warning in preview.warnings or {} do
				Kit.label({
					parent = rightScroll,
					text = (if warning.severity == "high" then "⚠ " else "Hinweis: ") .. tostring(warning.text),
					textSize = Theme.textSize.small + 1,
					color = if warning.severity == "high" then Theme.colors.danger else Theme.colors.textDim,
					bold = warning.severity == "high",
					layoutOrder = nextOrder(),
				})
			end
			for _, blocker in preview.blockers or {} do
				Kit.label({
					parent = rightScroll,
					text = `{Theme.emoji("lock")} {tostring(blocker.text)}`,
					textSize = Theme.textSize.small + 1,
					bold = true,
					color = Theme.colors.warning,
					layoutOrder = nextOrder(),
				})
			end
		end

		updateFooter()
	end

	---------------------------------------------------------------------------
	-- Aufbau
	---------------------------------------------------------------------------
	local content = win.content
	local leftWidth = if compact then SETTINGS.leftWidthCompact else SETTINGS.leftWidth
	local searchRow = Kit.new("Frame", {
		Name = "SearchRow",
		Size = UDim2.new(leftWidth, -6, 0, 40),
		list = { dir = "H", gap = 8, va = "Center" },
	}, content)
	Kit.textBox({
		parent = searchRow,
		placeholder = "🔍 Suchen ...",
		size = UDim2.fromOffset(if compact then 130 else SETTINGS.searchWidth, 40),
		maxLength = 30,
		onChanged = function(text)
			search = text
			task.delay(0.25, function()
				if search == text and handle.refreshList then
					handle.refreshList()
				end
			end)
		end,
	})
	local hint = Kit.label({
		parent = searchRow,
		text = `{Theme.emoji("dna")} 2 Dinos wählen`,
		textSize = Theme.textSize.small + 1,
		bold = true,
		color = Theme.colors.textDim,
		wrap = false,
		truncate = true,
		layoutOrder = 2,
	})
	hint.Size = UDim2.new(1, -((if compact then 130 else SETTINGS.searchWidth) + 8), 0, 40)
	Kit.tooltip(hint, "Tippe Dinos in der Liste an. Hybride kannst du nicht noch einmal fusionieren.")
	grid = CardGrid.new(ctx, {
		parent = content,
		position = UDim2.fromOffset(0, 46),
		size = UDim2.new(leftWidth, -6, 1, -46),
		small = true,
		emptyText = "Keine Dinos gefunden.",
		onClick = onPick,
		isSelected = function(item)
			return item.uid == slotUids[1] or item.uid == slotUids[2]
		end,
		isDimmed = function(item)
			return item.isHybrid == true
		end,
	})

	local footerHeight = if compact then SETTINGS.footerHeightCompact else SETTINGS.footerHeight
	local rightPanel = Kit.new("Frame", {
		Name = "Stage",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(1 - leftWidth, -6, 1, 0),
		BackgroundColor3 = Theme.colors.panel,
		BackgroundTransparency = 0,
		corner = Theme.corner.m,
		stroke = { color = Theme.colors.stroke },
	}, content)
	rightScroll = Kit.new("ScrollingFrame", {
		Name = "Right",
		Size = UDim2.new(1, 0, 1, -footerHeight),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		pad = { l = 10, r = 10, t = 12, b = 10 },
		list = { dir = "V", gap = 8, ha = "Center" },
	}, rightPanel)
	local footer = Kit.new("Frame", {
		Name = "Footer",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, footerHeight),
		BackgroundColor3 = Theme.colors.panelDark,
		BackgroundTransparency = 0,
		corner = Theme.corner.m,
		stroke = { color = Theme.colors.stroke },
		list = { dir = "H", gap = 10, ha = "Center", va = "Center" },
		pad = { l = 12, r = 10 },
	}, rightPanel)
	costPill = Kit.statPill({
		parent = footer,
		name = "Cost",
		icon = "currency",
		color = Theme.colors.currency,
		text = "–",
		width = if compact then 124 else 150,
		height = if compact then 42 else 48,
		layoutOrder = 1,
	})
	Kit.tooltip(costPill.frame, costHint)
	haveLabel = Kit.new("TextLabel", {
		Name = "Have",
		Size = UDim2.fromOffset(if compact then 80 else 96, 44),
		LayoutOrder = 2,
		Text = "",
		TextSize = Theme.textSize.small,
		Font = Theme.font.bold,
		TextColor3 = Theme.colors.textDim,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, footer)
	fuseButton = Kit.button({
		parent = footer,
		name = "Fuse",
		text = FUSE_TEXT,
		style = "primary",
		width = if compact then 140 else 170,
		height = if compact then 46 else 52,
		textSize = if compact then Theme.textSize.large else Theme.textSize.header,
		layoutOrder = 3,
		enabled = false,
		onClick = doFuse,
	})

	function handle.refreshList()
		local list = table.clone(State.getDinos())
		local needle = string.lower(search)
		if needle ~= "" then
			local filtered = {}
			for _, dino in list do
				local name = string.lower(dino.name or Kit.dinoName(dino.dinoId or ""))
				if string.find(name, needle, 1, true) then
					table.insert(filtered, dino)
				end
			end
			list = filtered
		end
		Util.sortStable(list, function(a, b)
			if (a.isHybrid == true) ~= (b.isHybrid == true) then
				return not a.isHybrid
			end
			if (a.rarityOrder or 0) ~= (b.rarityOrder or 0) then
				return (a.rarityOrder or 0) > (b.rarityOrder or 0)
			end
			return (a.level or 1) > (b.level or 1)
		end)
		grid.setItems(list, true)
	end

	local pendingPreview = false
	State.on("inventory", function()
		if not win.isOpen() then
			return
		end
		handle.refreshList()
		-- Eltern, die nicht mehr existieren, entfernen; sonst Vorschau auffrischen (Level, Schutz ...).
		local changed = false
		for index = 1, 2 do
			local uid = slotUids[index]
			if uid and State.getDino(uid) == nil then
				slotUids[index] = nil
				changed = true
			end
		end
		if changed or (slotUids[1] and slotUids[2] and not fusing) then
			if not pendingPreview then
				pendingPreview = true
				task.delay(SETTINGS.previewDelay, function()
					pendingPreview = false
					if win.isOpen() and not fusing then
						requestPreview()
					end
				end)
			end
		end
	end)

	Remotes.listen("Lab", "Fused", onFused)

	handle.open = function()
		win.open()
		handle.refreshList()
		handle.renderRight()
	end
	handle.close = win.close
	handle.isOpen = win.isOpen
	return handle
end
