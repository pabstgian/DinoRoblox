--!nonstrict
--[[
	Windows/Team.luau – Team-Auswahl und Pets (Agent 28).

	Reiter "Kampf-Team": 3 Plätze, Reihenfolge = Kampf-Reihenfolge (Platz 1 kämpft zuerst). Tippen auf einen Platz wählt
	ihn, Tippen auf einen Dino aus der Liste setzt ihn dorthin (oder hängt ihn hinten an). Pfeile verschieben, X entfernt.
	Jede Änderung wird sofort mit Battle.SetTeam gespeichert; der Server prüft (Kampf, Handel, Besitz).
	Knopf "Vorschlag" (Fehler-Runde C): setzt die stärksten Dinos aus dem Inventar (UI/TeamSuggest.luau, dieselbe
	Logik wie "Vorschlag übernehmen" im Tutorial): Seltenheit, dann Level; Dinos im Handel nicht.

	Reiter "Pets": Dinos, die dir in der Lobby folgen und Münzen bringen (kein Glück mehr, 08.12.2026). Tippen auf einen
	Dino rüstet ihn aus oder legt
	ihn ab (Companion.Equip / Unequip). Plätze kommen vom Server (3 gratis, mehr über den Shop).

	UI-Stil-Runde 08.12.2026 (Roblox-Stil): drei grosse Plätze mit runder Nummer (1, 2, 3) oben links, Karte, darunter
	Knöpfe < X >. Leere Plätze mit grossem "+". Kurze Statuszeile. Leiste mit Suche, Sortier-Knopf und "⭐ Vorschlag".
	Pets-Reiter: Pillen für Plätze und Münzen pro Sekunde ("+X Münzen/s", "Pausiert" bei AFK), Knopf "Mehr Plätze" (Shop).

	Öffnen: ctx.open("Team", { tab = "team" | "companions", pick = uid? })
]]

local Players = game:GetService("Players")

local SETTINGS = {
	teamSize = 3, -- Config.Battle.teamSize (nur Anzeige; der Server prüft)
	searchWidth = 200,
	companionRowHeight = 150,
	--- Breite des Knopfs "Vorschlag" (Handy / sonst).
	suggestWidthCompact = 120,
	suggestWidth = 150,
	--- Höhe der Leisten-Knöpfe und der Knöpfe unter den Team-Plätzen (Handy / sonst).
	toolbarHeight = 44,
	toolbarHeightCompact = 40,
	slotButtonHeight = 40,
	slotButtonHeightCompact = 36,
}

return function(ctx)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local State = ctx.State
	local Util = ctx.Util
	local CardGrid = ctx.CardGrid

	local compact = Kit.isCompact()
	local TEAM_SIZE = ctx.Config.Battle.teamSize or SETTINGS.teamSize

	local currentTab = "team"
	local activeSlot: number? = nil
	local pickUid: string? = nil
	-- Suche und Sortierung gelten je Reiter (jeder Reiter hat sein eigenes Suchfeld und seinen eigenen Knopf)
	local searchByTab = { team = "", companions = "" }
	local sortByLevelTab = { team = false, companions = false }
	local saving = false
	local queuedList = nil
	local queuedSuccessText = nil
	local TeamSuggest = ctx.TeamSuggest

	local barHeight = if compact then SETTINGS.toolbarHeightCompact else SETTINGS.toolbarHeight

	local win = Kit.window({
		title = "Team",
		name = "Team",
		icon = "team",
		onOpen = function()
			task.spawn(function()
				State.refreshTeam()
				State.refreshCompanions()
				State.refreshInventory()
			end)
		end,
	})
	local handle = {}

	local tabs = nil
	local teamFrame = nil
	local companionFrame = nil
	local statusLabel = nil
	local slotsFrame = nil
	local teamGrid = nil
	local companionGrid = nil
	local companionRow = nil
	local companionSlotsPill = nil
	local companionIncomePill = nil

	---------------------------------------------------------------------------
	-- Hilfen
	---------------------------------------------------------------------------
	--- Münzen pro Sekunde der Pets (08.12.2026): zuerst State "companions".coinsPerSecond, sonst das
	--- Spieler-Attribut "PetCoinsPerSecond", sonst 0. earning == false (AFK) -> "Pausiert", grau.
	local function updateIncomePill()
		if companionIncomePill == nil then
			return
		end
		local companions = State.get("companions") or {}
		local rate = tonumber(companions.coinsPerSecond)
		if rate == nil then
			rate = tonumber(Players.LocalPlayer:GetAttribute("PetCoinsPerSecond"))
		end
		if rate == nil or rate ~= rate or rate < 0 then
			rate = 0
		end
		if companions.earning == false then
			companionIncomePill.setText("Pausiert")
			companionIncomePill.label.TextColor3 = Theme.colors.textDim
		else
			companionIncomePill.setText(`+{Kit.fmt.large(rate)} Münzen/s`)
			companionIncomePill.label.TextColor3 = Theme.colors.text
		end
	end

	local function sortedDinos(tabId: string): { any }
		local list = table.clone(State.getDinos())
		local sortByLevel = sortByLevelTab[tabId] == true
		local needle = string.lower(searchByTab[tabId] or "")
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
			if sortByLevel then
				if (a.level or 1) ~= (b.level or 1) then
					return (a.level or 1) > (b.level or 1)
				end
			end
			if (a.rarityOrder or 0) ~= (b.rarityOrder or 0) then
				return (a.rarityOrder or 0) > (b.rarityOrder or 0)
			end
			return (a.level or 1) > (b.level or 1)
		end)
		return list
	end

	local function teamList(): { string }
		return State.get("team") or {}
	end

	---------------------------------------------------------------------------
	-- Team speichern (nacheinander, damit sich Anfragen nicht überholen)
	---------------------------------------------------------------------------
	--- successText (optional): Meldung, sobald genau diese Liste gespeichert ist (Knopf "Vorschlag").
	local function saveTeam(list: { string }, successText: string?)
		State.set("team", list) -- sofort anzeigen; der Server-Antwort gilt am Ende
		if saving then
			queuedList = list
			queuedSuccessText = successText
			return
		end
		saving = true
		task.spawn(function()
			local toSend = list
			local doneText = successText
			while toSend do
				queuedList = nil
				queuedSuccessText = nil
				local ok, text = ctx.actions.setTeam(toSend)
				if not ok then
					Kit.toast(text or "Das Team konnte nicht gespeichert werden.", "warning")
					queuedList = nil
					queuedSuccessText = nil
					State.refreshTeam()
					break
				end
				if doneText ~= nil and queuedList == nil then
					Kit.toast(doneText, "success")
				end
				toSend = queuedList
				doneText = queuedSuccessText
			end
			saving = false
		end)
	end

	--- Knopf "Vorschlag": die stärksten Dinos (UI/TeamSuggest), Platz 1 = stärkster.
	local function suggestTeam()
		local picks = if TeamSuggest then TeamSuggest.pick(State.getDinos(), TEAM_SIZE) else {}
		if #picks < TEAM_SIZE then
			Kit.toast(`Für einen Vorschlag brauchst du {TEAM_SIZE} Dinos, die nicht im Handel sind.`, "warning")
			return
		end
		if TeamSuggest.isSame(teamList(), picks) then
			Kit.toast("Dein Team besteht schon aus deinen stärksten Dinos.", "info")
			return
		end
		pickUid = nil
		activeSlot = nil
		saveTeam(picks, "Team gesetzt: deine stärksten Dinos.")
	end

	---------------------------------------------------------------------------
	-- Reiter Kampf-Team
	---------------------------------------------------------------------------
	local renderSlots

	local function onPickDino(dino)
		local team = table.clone(teamList())
		local existing = table.find(team, dino.uid)
		if existing then
			table.remove(team, existing)
			activeSlot = nil
			saveTeam(team)
			return
		end
		if activeSlot and activeSlot <= #team then
			team[activeSlot] = dino.uid
			activeSlot = nil
			saveTeam(team)
		elseif #team < TEAM_SIZE then
			table.insert(team, dino.uid)
			activeSlot = nil
			saveTeam(team)
		else
			Kit.toast("Dein Team ist voll. Tippe zuerst auf den Platz, den du ersetzen willst.", "warning")
		end
	end

	local function onSlotTapped(index: number)
		local team = table.clone(teamList())
		if pickUid then
			-- Aus dem Inventar: dieser Dino soll diesen Platz bekommen.
			local existing = table.find(team, pickUid)
			if existing then
				table.remove(team, existing)
			end
			local slot = math.min(index, #team + 1)
			if team[slot] then
				team[slot] = pickUid
			else
				table.insert(team, pickUid)
			end
			pickUid = nil
			activeSlot = nil
			saveTeam(team)
			return
		end
		if activeSlot == index then
			activeSlot = nil
		else
			activeSlot = index
		end
		renderSlots()
		if teamGrid then
			teamGrid.refreshStates()
		end
	end

	local function moveSlot(index: number, delta: number)
		local team = table.clone(teamList())
		local other = index + delta
		if other < 1 or other > #team then
			return
		end
		team[index], team[other] = team[other], team[index]
		activeSlot = nil
		saveTeam(team)
	end

	local function removeSlot(index: number)
		local team = table.clone(teamList())
		table.remove(team, index)
		activeSlot = nil
		saveTeam(team)
	end

	local cardW = if compact then Theme.sizes.cardWidthSmall else Theme.sizes.cardWidth
	local cardH = if compact then Theme.sizes.cardHeightSmall else Theme.sizes.cardHeight
	local slotButtonHeight = if compact then SETTINGS.slotButtonHeightCompact else SETTINGS.slotButtonHeight
	local slotW = cardW + 12
	local slotH = 6 + cardH + 6 + slotButtonHeight + 8

	--- Runde Nummer oben links am Platz (1 = kämpft zuerst).
	local function numberBadge(parent, index: number, active: boolean)
		local badge = Kit.new("TextLabel", {
			Name = "Number",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(8, 8),
			Size = UDim2.fromOffset(32, 32),
			BackgroundColor3 = if active then Theme.colors.accent else Theme.colors.info,
			BackgroundTransparency = 0,
			Text = tostring(index),
			TextSize = Theme.textSize.large,
			Font = Theme.font.title,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 12,
			corner = Theme.corner.round,
			stroke = { color = Theme.colors.outline, thickness = Theme.strokeWidth.button },
		}, parent)
		Kit.tooltip(badge, if index == 1 then "Platz 1: kämpft zuerst" else `Platz {index}`)
		return badge
	end

	renderSlots = function()
		if slotsFrame == nil then
			return
		end
		Kit.clear(slotsFrame)
		local team = teamList()
		for index = 1, TEAM_SIZE do
			local uid = team[index]
			local dino = if uid then State.getDino(uid) else nil
			local active = activeSlot == index
			local slot = Kit.new("Frame", {
				Name = "Slot" .. index,
				Size = UDim2.fromOffset(slotW, slotH),
				LayoutOrder = index,
				BackgroundColor3 = if active then Theme.colors.panelLight else Theme.colors.panel,
				BackgroundTransparency = 0,
				corner = Theme.corner.m,
				stroke = {
					color = if active then Theme.colors.accent else Theme.colors.stroke,
					thickness = if active then Theme.strokeWidth.card else Theme.strokeWidth.thin,
				},
			}, slotsFrame)
			if dino then
				local card = Kit.dinoCard({
					parent = slot,
					dino = dino,
					small = compact,
					showFlags = false,
					onClick = function()
						onSlotTapped(index)
					end,
				})
				card.frame.Position = UDim2.fromOffset(6, 6)
				local buttons = Kit.new("Frame", {
					Name = "Buttons",
					Position = UDim2.new(0, 6, 0, 6 + cardH + 6),
					Size = UDim2.new(1, -12, 0, slotButtonHeight),
					list = { dir = "H", gap = 4, ha = "Center" },
				}, slot)
				local w = math.floor((cardW - 8) / 3)
				Kit.button({
					parent = buttons,
					text = "<",
					width = w,
					height = slotButtonHeight,
					textSize = Theme.textSize.large,
					layoutOrder = 1,
					enabled = index > 1,
					onClick = function()
						moveSlot(index, -1)
					end,
				})
				Kit.button({
					parent = buttons,
					text = "X",
					style = "danger",
					width = w,
					height = slotButtonHeight,
					textSize = Theme.textSize.large,
					layoutOrder = 2,
					onClick = function()
						removeSlot(index)
					end,
				})
				Kit.button({
					parent = buttons,
					text = ">",
					width = w,
					height = slotButtonHeight,
					textSize = Theme.textSize.large,
					layoutOrder = 3,
					enabled = index < #team,
					onClick = function()
						moveSlot(index, 1)
					end,
				})
			else
				-- Leerer Platz: grosses "+" (Tippen wählt den Platz)
				local empty = Kit.new("TextButton", {
					Name = "Empty",
					Position = UDim2.fromOffset(6, 6),
					Size = UDim2.fromOffset(cardW, cardH + 6 + slotButtonHeight),
					BackgroundColor3 = Theme.colors.slotEmpty,
					BackgroundTransparency = 0,
					Text = "",
					AutoButtonColor = false,
					corner = Theme.corner.m,
					stroke = {
						color = if active then Theme.colors.accent else Theme.colors.stroke,
						thickness = Theme.strokeWidth.card,
					},
				}, slot)
				Kit.new("TextLabel", {
					Name = "Plus",
					Size = UDim2.new(1, 0, 1, -26),
					Text = "+",
					Font = Theme.font.title,
					TextSize = Theme.textSize.huge + 6,
					TextColor3 = if active then Theme.colors.accent else Theme.colors.textDim,
					TextXAlignment = Enum.TextXAlignment.Center,
				}, empty)
				Kit.new("TextLabel", {
					Name = "Caption",
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(0, 4, 1, -8),
					Size = UDim2.new(1, -8, 0, 18),
					Text = "Dino wählen",
					TextSize = Theme.textSize.small,
					Font = Theme.font.bold,
					TextColor3 = if active then Theme.colors.accent else Theme.colors.textDim,
					TextXAlignment = Enum.TextXAlignment.Center,
					TextTruncate = Enum.TextTruncate.AtEnd,
				}, empty)
				Kit.bounce(empty)
				empty.Activated:Connect(function()
					onSlotTapped(index)
				end)
			end
			numberBadge(slot, index, active)
		end
	end

	local function renderStatus()
		if statusLabel == nil then
			return
		end
		local team = teamList()
		local status = State.get("teamStatus")
		if pickUid then
			local dino = State.getDino(pickUid)
			local who = "der Dino"
			if dino then
				who = dino.name or Kit.dinoName(dino.dinoId or "")
			end
			statusLabel.Text = `Tippe auf den Platz für {who}.`
			statusLabel.TextColor3 = Theme.colors.accent
		elseif status and status.ok == false and type(status.message) == "string" and status.message ~= "" then
			statusLabel.Text = status.message
			statusLabel.TextColor3 = Theme.colors.warning
		elseif #team >= TEAM_SIZE then
			statusLabel.Text = `{Theme.emoji("check")} Team komplett! Platz 1 kämpft zuerst.`
			statusLabel.TextColor3 = Theme.colors.success
		else
			statusLabel.Text = `Wähle {TEAM_SIZE} Dinos ({#team} / {TEAM_SIZE})`
			statusLabel.TextColor3 = Theme.colors.textDim
		end
	end

	local function refreshTeamTab()
		renderStatus()
		renderSlots()
		if teamGrid then
			teamGrid.setItems(sortedDinos("team"), true)
		end
	end

	---------------------------------------------------------------------------
	-- Reiter Pets
	---------------------------------------------------------------------------
	local function renderCompanions()
		if companionRow == nil then
			return
		end
		Kit.clear(companionRow)
		local companions = State.get("companions") or {}
		local uids = companions.uids or {}
		local slots = companions.slots or 0
		if companionSlotsPill then
			companionSlotsPill.setText(`{#uids} / {slots}`)
		end
		updateIncomePill()
		for index, uid in uids do
			local dino = State.getDino(uid)
			if dino then
				local card = Kit.dinoCard({
					parent = companionRow,
					dino = dino,
					small = true,
					showFlags = false,
					layoutOrder = index,
					onClick = function(current)
						ctx.actions.toggleCompanion(current)
					end,
				})
				card.frame.Size = UDim2.fromOffset(Theme.sizes.cardWidthSmall, Theme.sizes.cardHeightSmall)
			end
		end
		for index = #uids + 1, math.min(slots, #uids + 3) do
			local empty = Kit.new("Frame", {
				Name = "FreeSlot",
				Size = UDim2.fromOffset(Theme.sizes.cardWidthSmall, Theme.sizes.cardHeightSmall),
				LayoutOrder = index,
				BackgroundColor3 = Theme.colors.slotEmpty,
				BackgroundTransparency = 0,
				corner = Theme.corner.m,
				stroke = { color = Theme.colors.stroke, thickness = Theme.strokeWidth.card },
			}, companionRow)
			Kit.new("TextLabel", {
				Size = UDim2.new(1, 0, 1, -22),
				Text = "+",
				Font = Theme.font.title,
				TextSize = Theme.textSize.huge,
				TextColor3 = Theme.colors.textDim,
				TextXAlignment = Enum.TextXAlignment.Center,
			}, empty)
			Kit.new("TextLabel", {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 0, 1, -6),
				Size = UDim2.new(1, 0, 0, 16),
				Text = "Frei",
				TextSize = Theme.textSize.small,
				Font = Theme.font.bold,
				TextColor3 = Theme.colors.textDim,
				TextXAlignment = Enum.TextXAlignment.Center,
			}, empty)
		end
	end

	local function refreshCompanionTab()
		renderCompanions()
		if companionGrid then
			companionGrid.setItems(sortedDinos("companions"), true)
		end
	end

	local function refreshCurrent()
		if currentTab == "team" then
			refreshTeamTab()
		else
			refreshCompanionTab()
		end
	end

	---------------------------------------------------------------------------
	-- Aufbau
	---------------------------------------------------------------------------
	local content = win.content
	tabs = Kit.tabs({
		parent = content,
		items = {
			{ id = "team", text = "Kampf-Team", icon = "battle" },
			{ id = "companions", text = "Pets", icon = "coins" },
		},
		selected = "team",
		onSelect = function(id)
			currentTab = id
			teamFrame.Visible = id == "team"
			companionFrame.Visible = id == "companions"
			refreshCurrent()
		end,
	})

	local bodyY = Theme.sizes.tabHeight + 8
	teamFrame = Kit.new("Frame", {
		Name = "TeamTab",
		Position = UDim2.fromOffset(0, bodyY),
		Size = UDim2.new(1, 0, 1, -bodyY),
	}, content)
	companionFrame = Kit.new("Frame", {
		Name = "CompanionTab",
		Position = UDim2.fromOffset(0, bodyY),
		Size = UDim2.new(1, 0, 1, -bodyY),
		Visible = false,
	}, content)

	local function buildToolbar(parent, tabId: string, onChange)
		local bar = Kit.new("Frame", {
			Name = "Toolbar",
			Size = UDim2.new(1, 0, 0, barHeight),
			list = { dir = "H", gap = 8, va = "Center" },
		}, parent)
		Kit.textBox({
			parent = bar,
			placeholder = "🔍 Suchen ...",
			size = UDim2.fromOffset(if compact then 140 else SETTINGS.searchWidth, barHeight),
			layoutOrder = 1,
			maxLength = 30,
			onChanged = function(text)
				searchByTab[tabId] = text
				task.delay(0.25, function()
					if searchByTab[tabId] == text then
						onChange()
					end
				end)
			end,
		})
		local sortButton
		sortButton = Kit.button({
			parent = bar,
			text = "🔃 Seltenheit",
			width = if compact then 130 else 160,
			height = barHeight,
			layoutOrder = 2,
			textSize = Theme.textSize.body,
			onClick = function()
				sortByLevelTab[tabId] = not sortByLevelTab[tabId]
				Kit.setButton(sortButton, { text = if sortByLevelTab[tabId] then "🔃 Level" else "🔃 Seltenheit" })
				onChange()
			end,
		})
		Kit.tooltip(sortButton, "Sortierung wechseln")
		return bar
	end

	-- Team-Reiter
	-- STUDIO-TEST: Handy-Layout (kompakt) prüfen: links Plätze, rechts Liste; die Seitenleiste der Liste muss sichtbar bleiben.
	-- Handy (kompakt): links Status und Plätze, rechts Suche und Liste. Sonst: oben Status und Plätze (mittig), darunter die Liste.
	local slotGap = 10
	local slotsWidth = TEAM_SIZE * slotW + (TEAM_SIZE - 1) * slotGap
	local leftWidth = 3 * (Theme.sizes.cardWidthSmall + 12) + 2 * slotGap
	statusLabel = Kit.label({
		parent = teamFrame,
		text = "",
		textSize = if compact then Theme.textSize.small + 1 else Theme.textSize.body,
		bold = true,
		wrap = true,
		align = if compact then "Left" else "Center",
		size = if compact then UDim2.fromOffset(leftWidth, 40) else UDim2.new(1, 0, 0, 24),
	})
	statusLabel.TextYAlignment = if compact then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center
	local slotsY = if compact then 46 else 32
	slotsFrame = Kit.new("Frame", {
		Name = "Slots",
		Position = UDim2.fromOffset(0, slotsY),
		Size = if compact then UDim2.fromOffset(math.max(leftWidth, slotsWidth), slotH) else UDim2.new(1, 0, 0, slotH),
		list = { dir = "H", gap = slotGap, va = "Top", ha = if compact then "Left" else "Center" },
	}, teamFrame)
	local gridTop = if compact then 0 else slotsY + slotH + 10
	local gridLeft = if compact then leftWidth + 12 else 0
	local teamToolbar = buildToolbar(teamFrame, "team", function()
		refreshTeamTab()
	end)
	teamToolbar.Position = UDim2.fromOffset(gridLeft, gridTop)
	if compact then
		teamToolbar.Size = UDim2.new(1, -gridLeft, 0, barHeight)
	end
	-- Fehler-Runde C: Team-Vorschlag (nur im Team-Reiter).
	-- STUDIO-TEST: Handy (kompakt): Suchfeld + Sortierung + Vorschlag müssen in die Leiste rechts passen.
	local suggestButton = Kit.button({
		parent = teamToolbar,
		text = "Vorschlag",
		icon = "star",
		style = "success",
		width = if compact then SETTINGS.suggestWidthCompact else SETTINGS.suggestWidth,
		height = barHeight,
		layoutOrder = 3,
		textSize = Theme.textSize.body,
		onClick = suggestTeam,
	})
	Kit.tooltip(suggestButton, "Setzt deine stärksten Dinos ins Team")
	teamGrid = CardGrid.new(ctx, {
		parent = teamFrame,
		position = UDim2.fromOffset(gridLeft, gridTop + barHeight + 6),
		size = UDim2.new(1, -gridLeft, 1, -(gridTop + barHeight + 6)),
		small = true,
		emptyText = "Keine Dinos gefunden.",
		onClick = onPickDino,
		isSelected = function(item)
			return table.find(teamList(), item.uid) ~= nil
		end,
	})

	-- Pets-Reiter
	-- Handy (kompakt): links Pillen und ausgerüstete Pets (umbrechend), rechts Suche und Liste.
	local infoRow = Kit.new("Frame", {
		Name = "Info",
		Size = if compact then UDim2.fromOffset(leftWidth, 0) else UDim2.new(1, -170, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		list = { dir = "H", gap = 14, va = "Center", wrap = true },
		pad = { l = 6 },
	}, companionFrame)
	companionSlotsPill = Kit.statPill({
		parent = infoRow,
		name = "CompanionSlots",
		icon = "slots",
		color = Theme.colors.info,
		text = "0 / 0",
		width = if compact then 110 else 130,
		height = 38,
		layoutOrder = 1,
	})
	Kit.tooltip(companionSlotsPill.frame, "Pets / Plätze")
	-- Pets geben nur Münzen (08.12.2026): "+X Münzen/s" statt Glück-Bonus.
	-- STUDIO-TEST: Breite für "+1,2K Münzen/s" prüfen (Text 0,55 × Höhe).
	companionIncomePill = Kit.statPill({
		parent = infoRow,
		name = "CompanionCoins",
		icon = "coins",
		color = Theme.colors.accent,
		text = "+0 Münzen/s",
		width = if compact then 170 else 190,
		height = 38,
		layoutOrder = 2,
	})
	Kit.tooltip(companionIncomePill.frame, "Münzen pro Sekunde von deinen Pets (pausiert, wenn du AFK bist)")
	Players.LocalPlayer:GetAttributeChangedSignal("PetCoinsPerSecond"):Connect(function()
		if win.isOpen() and currentTab == "companions" then
			updateIncomePill()
		end
	end)
	Kit.button({
		parent = companionFrame,
		text = "Mehr Plätze",
		icon = "shop",
		style = "primary",
		position = if compact then UDim2.fromOffset(0, 44) else UDim2.new(1, 0, 0, 0),
		anchor = if compact then Vector2.new(0, 0) else Vector2.new(1, 0),
		width = 160,
		height = 40,
		textSize = Theme.textSize.body,
		onClick = function()
			ctx.open("Shop", { tab = "slots" })
		end,
	})
	companionRow = Kit.new("ScrollingFrame", {
		Name = "CompanionRow",
		Position = UDim2.fromOffset(0, if compact then 92 else 46),
		Size = if compact then UDim2.new(0, leftWidth, 1, -92) else UDim2.new(1, 0, 0, SETTINGS.companionRowHeight - 20),
		ScrollingDirection = if compact then Enum.ScrollingDirection.Y else Enum.ScrollingDirection.X,
		AutomaticCanvasSize = if compact then Enum.AutomaticSize.Y else Enum.AutomaticSize.X,
		ScrollBarThickness = 4,
		list = if compact then { dir = "H", gap = 8, va = "Top", wrap = true } else { dir = "H", gap = 8, va = "Center" },
		pad = { l = 2, t = 2 },
	}, companionFrame)
	local companionGridTop = if compact then 0 else 46 + SETTINGS.companionRowHeight - 12
	local companionGridLeft = if compact then leftWidth + 12 else 0
	local companionToolbar = buildToolbar(companionFrame, "companions", function()
		refreshCompanionTab()
	end)
	companionToolbar.Position = UDim2.fromOffset(companionGridLeft, companionGridTop)
	if compact then
		companionToolbar.Size = UDim2.new(1, -companionGridLeft, 0, barHeight)
	end
	companionGrid = CardGrid.new(ctx, {
		parent = companionFrame,
		position = UDim2.fromOffset(companionGridLeft, companionGridTop + barHeight + 6),
		size = UDim2.new(1, -companionGridLeft, 1, -(companionGridTop + barHeight + 6)),
		small = true,
		emptyText = "Keine Dinos gefunden.",
		onClick = function(dino)
			ctx.actions.toggleCompanion(dino)
		end,
		isSelected = function(item)
			return item.companion == true
		end,
	})

	State.on("team", function()
		if win.isOpen() and currentTab == "team" then
			refreshTeamTab()
		end
	end)
	State.on("teamStatus", function()
		if win.isOpen() and currentTab == "team" then
			renderStatus()
		end
	end)
	State.on("inventory", function()
		if win.isOpen() then
			refreshCurrent()
		end
	end)
	State.on("companions", function()
		if win.isOpen() and currentTab == "companions" then
			refreshCompanionTab()
		end
	end)

	handle.open = function(args)
		local tab = if args and args.tab == "companions" then "companions" else "team"
		pickUid = if args and type(args.pick) == "string" then args.pick else nil
		activeSlot = nil
		currentTab = tab
		tabs.select(tab, true)
		teamFrame.Visible = tab == "team"
		companionFrame.Visible = tab == "companions"
		win.open()
		refreshCurrent()
	end
	handle.close = win.close
	handle.isOpen = win.isOpen
	return handle
end
