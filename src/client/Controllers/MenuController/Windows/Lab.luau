--!nonstrict
--[[
	Windows/Lab.luau – DNA-Labor (Agent 28).

	Zwei Eltern-Dinos wählen, Vorschau vom Server (entsteht ein Hybrid? Kosten, Warnungen, Sperrgründe), bestätigen,
	Fusion. Beim ERSTEN Mal eines Hybriden läuft eine Enthüllungs-Animation (Silhouette -> Blitz -> Modell).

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

	local handle = {}
	local win = nil
	win = Kit.window({
		title = "DNA-Labor",
		name = "Lab",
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

	local function currencyName(): string
		local _, name = State.getCurrency()
		return if info and info.currencyName then info.currencyName else name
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
			BackgroundColor3 = Color3.fromRGB(4, 8, 14),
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
			corner = 9999,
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
			Size = UDim2.new(1, 0, 0, 36),
			Text = "Ein neuer Hybrid entsteht ...",
			Font = Theme.font.black,
			TextSize = if compact then Theme.textSize.large else Theme.textSize.title,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 23,
		}, footer)
		local details = Kit.new("TextLabel", {
			Name = "Details",
			LayoutOrder = 2,
			Size = UDim2.new(0.9, 0, 0, footerHeight - 36 - 44 - 12),
			Text = "",
			TextWrapped = true,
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
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 1,
			ZIndex = 30,
		}, root)
		local closeButton = Kit.button({
			parent = footer,
			text = "Weiter",
			style = "primary",
			width = 180,
			height = 44,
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
			local lines = {}
			table.insert(lines, `{hybrid.rarityName or Theme.rarityName(rarity)}`)
			if type(hybrid.strength) == "string" and hybrid.strength ~= "" then
				table.insert(lines, hybrid.strength)
			end
			if result.newLexiconEntry then
				table.insert(lines, "Neu im Lexikon!")
			end
			details.Text = table.concat(lines, "\n")
			details.TextTransparency = 0
			closeButton.Visible = true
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
		local lines = { `Fusion erfolgreich: {hybrid.name or "Hybrid"} ({hybrid.rarityName or Theme.rarityName(hybrid.rarity)})` }
		if type(hybrid.strength) == "string" then
			table.insert(lines, hybrid.strength)
		end
		if result.newLexiconEntry then
			table.insert(lines, "Neu im Lexikon!")
		end
		if result.currencyBalance then
			table.insert(lines, `Guthaben: {Kit.fmt.int(result.currencyBalance)} {result.currencyName or currencyName()}`)
		end
		Kit.alert({
			title = "Fusion abgeschlossen",
			lines = lines,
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
		table.insert(lines, `Kosten: {Kit.fmt.int(preview.cost or 0)} {preview.currencyName or currencyName()}.`)
		local comparison = preview.hybrid and preview.hybrid.comparison
		if type(comparison) == "table" and type(comparison.text) == "string" then
			table.insert(lines, comparison.text)
		end
		table.insert(lines, "Das kann nicht rückgängig gemacht werden.")
		Kit.confirm({
			title = `{(preview.hybrid and preview.hybrid.name) or "Hybrid"} erschaffen?`,
			lines = lines,
			confirmText = "Fusionieren",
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
	-- Rechte Seite (Eltern, Vorschau, Kosten, Knopf)
	---------------------------------------------------------------------------
	local function parentSlot(parent, index: number, order: number)
		local uid = slotUids[index]
		local dino = if uid then State.getDino(uid) else nil
		local width = if compact then Theme.sizes.cardWidthSmall else Theme.sizes.cardWidth
		local height = if compact then Theme.sizes.cardHeightSmall else Theme.sizes.cardHeight
		local holder = Kit.new("Frame", {
			Name = "Parent" .. index,
			Size = UDim2.fromOffset(width + 8, height + 32),
			LayoutOrder = order,
		}, parent)
		Kit.new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 22),
			Text = if index == 1 then "Elternteil A" else "Elternteil B",
			TextSize = Theme.textSize.small,
			Font = Theme.font.bold,
			TextColor3 = if activeSlot == index and (slotUids[1] == nil or slotUids[2] == nil) then Theme.colors.accent else Theme.colors.textDim,
			TextXAlignment = Enum.TextXAlignment.Center,
		}, holder)
		if dino then
			local card = Kit.dinoCard({
				parent = holder,
				dino = dino,
				small = compact,
				showFlags = false,
				onClick = function()
					activeSlot = index
					setSlot(index, nil)
				end,
			})
			card.frame.Position = UDim2.fromOffset(4, 24)
		else
			local empty = Kit.new("TextButton", {
				Position = UDim2.fromOffset(4, 24),
				Size = UDim2.fromOffset(width, height),
				BackgroundColor3 = Theme.colors.slotEmpty,
				BackgroundTransparency = 0,
				Text = "Dino aus der Liste wählen",
				TextWrapped = true,
				TextSize = Theme.textSize.small,
				TextColor3 = Theme.colors.textDim,
				corner = Theme.corner.m,
			}, holder)
			empty.Activated:Connect(function()
				activeSlot = index
				handle.renderRight()
			end)
		end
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

		local costText
		if info and type(info.costRows) == "table" and #info.costRows > 0 then
			-- fast-paced 07.12.2026: Preis nach der Seltenheit des selteneren Elternteils (= Seltenheit des Hybrids).
			local parts = {}
			for _, row in info.costRows do
				table.insert(parts, `{row.rarityName or row.rarity} {Kit.fmt.int(row.cost or 0)}`)
			end
			costText = `Fusion kostet {currencyName()} je nach Seltenheit des Hybrids: {table.concat(parts, " · ")}. Du hast {Kit.fmt.int(info.currencyBalance or (State.getCurrency()))}.`
		elseif info and info.cost then
			costText = `Eine Fusion kostet {Kit.fmt.int(info.cost)} {currencyName()}. Du hast {Kit.fmt.int(info.currencyBalance or (State.getCurrency()))}.`
		else
			costText = "Wähle zwei Dinos. Nur bestimmte Kombinationen ergeben einen Hybriden."
		end
		Kit.label({
			parent = rightScroll,
			text = costText,
			color = Theme.colors.textDim,
			textSize = Theme.textSize.small + 1,
			layoutOrder = nextOrder(),
		})

		local slotsRow = Kit.new("Frame", {
			Name = "Parents",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = nextOrder(),
			list = { dir = "H", gap = 12, ha = "Center" },
		}, rightScroll)
		parentSlot(slotsRow, 1, 1)
		Kit.new("TextLabel", {
			LayoutOrder = 2,
			Size = UDim2.fromOffset(28, if compact then 118 else 158),
			Text = "+",
			Font = Theme.font.black,
			TextSize = Theme.textSize.huge,
			TextColor3 = Theme.colors.textDim,
			TextXAlignment = Enum.TextXAlignment.Center,
		}, slotsRow)
		parentSlot(slotsRow, 2, 3)

		if previewLoading then
			Kit.label({
				parent = rightScroll,
				text = "Das Labor prüft die Kombination ...",
				color = Theme.colors.textDim,
				align = "Center",
				layoutOrder = nextOrder(),
			})
		elseif previewError then
			Kit.label({
				parent = rightScroll,
				text = previewError,
				color = Theme.colors.warning,
				align = "Center",
				layoutOrder = nextOrder(),
			})
		elseif preview then
			if preview.hasHybrid and preview.hybrid then
				local hybrid = preview.hybrid
				local box = Kit.new("Frame", {
					Name = "Result",
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					LayoutOrder = nextOrder(),
					BackgroundColor3 = Theme.colors.panelDark,
					BackgroundTransparency = 0,
					corner = Theme.corner.m,
					pad = 10,
					list = { dir = "V", gap = 6 },
				}, rightScroll)
				local top = Kit.new("Frame", {
					Size = UDim2.new(1, 0, 0, if compact then 124 else 164),
					LayoutOrder = 1,
				}, box)
				Kit.dinoCard({
					parent = top,
					dino = {
						dinoId = hybrid.dinoId,
						name = hybrid.name,
						rarity = hybrid.rarity,
						variant = hybrid.variant or "None",
						level = hybrid.level or 1,
						isHybrid = true,
					},
					small = compact,
					showFlags = false,
				})
				local sideInfo = Kit.new("Frame", {
					Position = UDim2.fromOffset((if compact then Theme.sizes.cardWidthSmall else Theme.sizes.cardWidth) + 12, 0),
					Size = UDim2.new(1, -((if compact then Theme.sizes.cardWidthSmall else Theme.sizes.cardWidth) + 12), 1, 0),
					list = { dir = "V", gap = 2 },
				}, top)
				if hybrid.stats then
					Kit.statRow(sideInfo, Theme.statNames.hp, Kit.fmt.int(hybrid.stats.hp or 0), Theme.statColor("hp"), 1)
					Kit.statRow(sideInfo, Theme.statNames.attack, Kit.fmt.int(hybrid.stats.attack or 0), Theme.statColor("attack"), 2)
					Kit.statRow(sideInfo, Theme.statNames.defense, Kit.fmt.int(hybrid.stats.defense or 0), Theme.statColor("defense"), 3)
					Kit.statRow(sideInfo, Theme.statNames.speed, Kit.fmt.int(hybrid.stats.speed or 0), Theme.statColor("speed"), 4)
				end
				if hybrid.firstTime then
					Kit.pill(sideInfo, "Erster Hybrid dieser Art!", Theme.colors.luck).LayoutOrder = 5
				end
				if type(hybrid.strength) == "string" then
					Kit.label({
						parent = box,
						text = hybrid.strength,
						textSize = Theme.textSize.small + 1,
						color = Theme.colors.text,
						layoutOrder = 2,
					})
				end
				if hybrid.special and hybrid.special.name then
					Kit.label({
						parent = box,
						text = `{hybrid.special.name}: {hybrid.special.description or ""}`,
						textSize = Theme.textSize.small,
						color = Theme.statColor("special"),
						layoutOrder = 3,
					})
				end
				if hybrid.passive and hybrid.passive.description then
					Kit.label({
						parent = box,
						text = `Passiv: {hybrid.passive.description}`,
						textSize = Theme.textSize.small,
						color = Theme.colors.luck,
						layoutOrder = 4,
					})
				end
				-- Stärke-Vergleich Eltern gegen Hybrid (fast-paced 07.12.2026, Werte vom Server).
				-- STUDIO-TEST: Platz im kompakten Layout (Handy) prüfen.
				local comparison = hybrid.comparison
				if type(comparison) == "table" then
					if type(comparison.text) == "string" then
						Kit.label({
							parent = box,
							text = comparison.text,
							textSize = Theme.textSize.small + 1,
							color = if comparison.hybridWeakerNow then Theme.colors.warning else Theme.colors.success,
							bold = true,
							layoutOrder = 5,
						})
					end
					if type(comparison.sameLevelText) == "string" and comparison.hybridWeakerNow then
						Kit.label({
							parent = box,
							text = comparison.sameLevelText,
							textSize = Theme.textSize.small,
							color = Theme.colors.textDim,
							layoutOrder = 6,
						})
					end
					if type(comparison.parents) == "table" and type(comparison.hybridRating) == "number" then
						local parts = {}
						for _, row in comparison.parents do
							table.insert(parts, `{row.name} (Lv. {row.level}) {Kit.fmt.int(row.rating or 0)}`)
						end
						Kit.label({
							parent = box,
							text = `Kampfwert: {table.concat(parts, " · ")}  ->  {hybrid.name} (Lv. {hybrid.level or 1}) {Kit.fmt.int(comparison.hybridRating)}`,
							textSize = Theme.textSize.small,
							color = Theme.colors.textDim,
							layoutOrder = 7,
						})
					end
				end
			else
				Kit.label({
					parent = rightScroll,
					text = preview.message or "Diese Kombination ergibt keinen Hybriden.",
					color = Theme.colors.warning,
					bold = true,
					align = "Center",
					layoutOrder = nextOrder(),
				})
			end

			-- Kosten und Verbrauch
			if preview.hasHybrid then
				local afford = preview.canAfford ~= false
				Kit.label({
					parent = rightScroll,
					text = `Kosten: {Kit.fmt.int(preview.cost or 0)} {preview.currencyName or currencyName()}   |   Du hast: {Kit.fmt.int(preview.currencyBalance or 0)}`,
					color = if afford then Theme.colors.currency else Theme.colors.danger,
					bold = true,
					layoutOrder = nextOrder(),
				})
				if type(preview.consumesText) == "string" then
					Kit.label({
						parent = rightScroll,
						text = preview.consumesText,
						textSize = Theme.textSize.small + 1,
						color = Theme.colors.textDim,
						layoutOrder = nextOrder(),
					})
				end
			end
			for _, warning in preview.warnings or {} do
				Kit.label({
					parent = rightScroll,
					text = (if warning.severity == "high" then "Achtung: " else "Hinweis: ") .. tostring(warning.text),
					textSize = Theme.textSize.small + 1,
					color = if warning.severity == "high" then Theme.colors.danger else Theme.colors.textDim,
					bold = warning.severity == "high",
					layoutOrder = nextOrder(),
				})
			end
			for _, blocker in preview.blockers or {} do
				Kit.label({
					parent = rightScroll,
					text = "Geht nicht: " .. tostring(blocker.text),
					textSize = Theme.textSize.small + 1,
					color = Theme.colors.warning,
					layoutOrder = nextOrder(),
				})
			end
		end

		local canFuse = preview ~= nil and preview.canFuse == true and not fusing and not previewLoading
		Kit.button({
			parent = rightScroll,
			text = if fusing then "Fusion läuft ..." else "Fusionieren",
			style = "primary",
			width = 220,
			height = 48,
			layoutOrder = nextOrder(),
			enabled = canFuse,
			onClick = doFuse,
		})
	end

	---------------------------------------------------------------------------
	-- Aufbau
	---------------------------------------------------------------------------
	local content = win.content
	local leftWidth = if compact then 0.46 else 0.52
	local searchRow = Kit.new("Frame", {
		Name = "SearchRow",
		Size = UDim2.new(leftWidth, -6, 0, 36),
		list = { dir = "H", gap = 8, va = "Center" },
	}, content)
	Kit.textBox({
		parent = searchRow,
		placeholder = "Suchen ...",
		size = UDim2.fromOffset(if compact then 130 else SETTINGS.searchWidth, 36),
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
	grid = CardGrid.new(ctx, {
		parent = content,
		position = UDim2.fromOffset(0, 42),
		size = UDim2.new(leftWidth, -6, 1, -42),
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
	rightScroll = Kit.new("ScrollingFrame", {
		Name = "Right",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(1 - leftWidth, -6, 1, 0),
		BackgroundColor3 = Theme.colors.panel,
		BackgroundTransparency = 0,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		corner = Theme.corner.m,
		pad = 10,
		list = { dir = "V", gap = 8, ha = "Center" },
	}, content)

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
