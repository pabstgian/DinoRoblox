--!nonstrict
--[[
	Windows/Team.luau – Kampf-Team und Pets (Agent 28; Phase 2 UI im Stil "Sonniges Urzeittal": Agent INVENTAR,
	09.12.2026). Gleiche Tafel und Karten wie das Inventar (UIStyle/Kit, Screens/Inventar/DinoCards + DinoGrid).

	Reiter (in der Kopfleiste): "Kampf-Team" (rot) und "Pets" (gelb).

	Kampf-Team: 3 Plätze, Reihenfolge = Kampf-Reihenfolge (Platz 1 kämpft zuerst). PC: Plätze untereinander links
	(Karte, runde Nummer, Knöpfe hoch / X / runter), Handy: nebeneinander (Knöpfe links / X / rechts darunter).
	Tippen auf einen Platz wählt ihn (gelber Rand), Tippen auf eine Karte im Raster setzt den Dino dorthin (oder hängt
	ihn an); Dinos im Team sind im Raster grün mit Haken, nochmal tippen nimmt sie heraus. Jede Änderung wird sofort
	mit Battle.SetTeam gespeichert (nacheinander, Anfragen überholen sich nicht); der Server prüft (Kampf, Handel,
	Besitz). Fuss: "Vorschlag" setzt die stärksten Dinos (UI/TeamSuggest, wie im Tutorial).

	Pets: Pillen "Pets x/y" und "+Münzen/s" (Pausiert bei AFK), Raster mit allen Dinos, ausgerüstete zuerst (grün mit
	Haken). Tippen rüstet aus oder legt ab (Companion.Equip/Unequip). Fuss: "Beste ausrüsten" (Companion.EquipBest,
	der Server wählt) und "Mehr Plätze" (Shop, Reiter slots).

	Öffnen: ctx.open("Team", { tab = "team" | "companions", pick = uid? })
]]

local Players = game:GetService("Players")

local UIStyle = script.Parent.Parent.Parent.Parent.UIStyle
local NewKit = require(UIStyle.Kit)
local Theme = require(UIStyle.Theme)
local Screens = UIStyle.Screens.Inventar
local DinoCards = require(Screens.DinoCards)
local DinoGrid = require(Screens.DinoGrid)

local SETTINGS = {
	teamSize = 3, -- Config.Battle.teamSize (nur Anzeige; der Server prüft)
	--- 12.12.2026: Tafel höher (640 -> 720) und Statuszeile schmaler (40 -> 32): die 3 Team-Karten links werden
	--- auf dem PC ca. 20 % grösser (vorher ca. 117 × 144, jetzt ca. 142 × 175). Panel.fit verkleinert auf kleinen Bildschirmen.
	panelSize = Vector2.new(1000, 720),
	--- Breite der linken Spalte mit den Plätzen (PC), Statuszeile (PC / Handy)
	leftWidth = 240,
	statusHeight = 32,
	statusHeightCompact = 18,
	--- Knöpfe an den Plätzen (PC: Spalte rechts der Karte, Handy: Reihe darunter)
	slotButton = 44,
	slotButtonCompact = 30,
	--- Wunschbreite der Karten im Raster (PC / Handy)
	cardWidth = 150,
	cardWidthCompact = 92,
	--- Reiter in der Kopfleiste
	tab = Vector2.new(176, 44),
	tabCompact = Vector2.new(136, 38),
	--- Fuss-Knöpfe
	suggestWidth = 230,
	bestWidth = 260,
	moreWidth = 220,
	sortWidth = 170,
	infoPillWidth = 190,
	infoPillHeight = 38,
	searchDebounce = 0.2,
}

return function(ctx)
	local OldKit = ctx.Kit
	local State = ctx.State
	local TeamSuggest = ctx.TeamSuggest

	DinoCards.configure({
		preview3D = function()
			return State.getSetting("preview3D") ~= false
		end,
	})

	local compact = NewKit.isCompact()
	local TEAM_SIZE = ctx.Config.Battle.teamSize or SETTINGS.teamSize

	local currentTab = "team"
	local activeSlot: number? = nil
	local pickUid: string? = nil
	local searchByTab = { team = "", companions = "" }
	local sortByLevelTab = { team = false, companions = false }
	local saving = false
	local queuedList = nil
	local queuedSuccessText = nil
	local handle = {}

	local function toast(text: string, kind: string?)
		OldKit.toast(text, kind or "info")
	end

	---------------------------------------------------------------------------
	-- Tafel
	---------------------------------------------------------------------------
	local suggestTeam, equipBest -- unten
	local panel = NewKit.panel({
		name = "Team",
		title = "Team",
		icon = "team",
		family = Theme.menuFamily.Team or Theme.menuFamily.Inventory,
		size = SETTINGS.panelSize,
		footer = {
			{
				name = "Suggest",
				text = "Vorschlag",
				icon = "star",
				color = "confirm",
				size = Vector2.new(SETTINGS.suggestWidth, Theme.sizes.buttonHeight),
				onClick = function()
					suggestTeam()
				end,
			},
			{
				name = "EquipBest",
				text = "Beste ausrüsten",
				icon = "check",
				color = "confirm",
				size = Vector2.new(SETTINGS.bestWidth, Theme.sizes.buttonHeight),
				textSize = if compact then 19 else nil,
				onClick = function()
					equipBest()
				end,
			},
			{
				name = "MorePets",
				text = "Mehr Plätze",
				icon = "slots",
				color = "info",
				size = Vector2.new(SETTINGS.moreWidth, Theme.sizes.buttonHeight),
				onClick = function()
					ctx.open("Shop", { tab = "slots" })
				end,
			},
		},
	})
	local suggestButton, bestButton, moreButton = panel.buttons[1], panel.buttons[2], panel.buttons[3]
	local body: Frame = panel.body

	local teamFrame: Frame = NewKit.new("Frame", { Name = "TeamTab", Size = UDim2.fromScale(1, 1) }, body)
	local petFrame: Frame = NewKit.new("Frame", { Name = "PetTab", Size = UDim2.fromScale(1, 1), Visible = false }, body)

	local refreshCurrent
	local function showTab(id: string)
		currentTab = id
		teamFrame.Visible = id == "team"
		petFrame.Visible = id == "companions"
		suggestButton.button.Visible = id == "team"
		bestButton.button.Visible = id == "companions"
		moreButton.button.Visible = id == "companions"
		refreshCurrent()
	end

	local tabs = NewKit.tabs({
		parent = panel.header,
		items = {
			{ id = "team", text = "Kampf-Team", icon = "battle", color = "progress" },
			{ id = "companions", text = "Pets", icon = "coins", color = "economy" },
		},
		size = if compact then SETTINGS.tabCompact else SETTINGS.tab,
		anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -(Theme.sizes.closeButton - Theme.sizes.closeOverhang + Theme.spacing.m), 0.5, 4),
		selected = "team",
		onSelect = function(id)
			if id ~= currentTab then
				showTab(id)
			end
		end,
	})
	tabs.frame.ZIndex = 7

	---------------------------------------------------------------------------
	-- Hilfen
	---------------------------------------------------------------------------
	local function sortedDinos(tabId: string): { any }
		local needle = string.lower(searchByTab[tabId] or "")
		local byLevel = sortByLevelTab[tabId] == true
		local list = {}
		for _, dino in State.getDinos() do
			if needle == "" or string.find(string.lower(DinoCards.name(dino)), needle, 1, true) then
				table.insert(list, dino)
			end
		end
		local petsFirst = tabId == "companions"
		table.sort(list, function(a, b)
			if petsFirst and (a.companion == true) ~= (b.companion == true) then
				return a.companion == true
			end
			local la, lb = a.level or 1, b.level or 1
			if byLevel and la ~= lb then
				return la > lb
			end
			if (a.rarityOrder or 0) ~= (b.rarityOrder or 0) then
				return (a.rarityOrder or 0) > (b.rarityOrder or 0)
			end
			if la ~= lb then
				return la > lb
			end
			return tostring(a.uid) < tostring(b.uid)
		end)
		return list
	end

	local function teamList(): { string }
		return State.get("team") or {}
	end

	--- Leiste: Suche + Sortieren (nur PC; auf dem Handy ist dafür kein Platz).
	local function toolbar(parent: Instance, tabId: string, x: number, width: UDim, onChange: () -> ())
		local h = Theme.sizes.searchHeight
		local lip = Theme.candy.lipHeight
		local bar: Frame = NewKit.new("Frame", {
			Name = "Toolbar",
			Position = UDim2.fromOffset(x, 0),
			Size = UDim2.new(width.Scale, width.Offset, 0, h),
		}, parent)
		NewKit.search({
			parent = bar,
			height = h,
			size = UDim2.new(1, -(SETTINGS.sortWidth + Theme.spacing.s), 0, h),
			placeholder = "Suchen ...",
			onChanged = function(text)
				searchByTab[tabId] = text
				task.delay(SETTINGS.searchDebounce, function()
					if searchByTab[tabId] == text then
						onChange()
					end
				end)
			end,
		})
		local sortCandy
		sortCandy = NewKit.button({
			parent = bar,
			name = "Sort",
			text = "Seltenheit",
			icon = "sort",
			color = "info",
			size = Vector2.new(SETTINGS.sortWidth, h + lip),
			anchor = Vector2.new(1, 0),
			position = UDim2.new(1, 0, 0, -2),
			textSize = Theme.textSize.body,
			onClick = function()
				sortByLevelTab[tabId] = not sortByLevelTab[tabId]
				sortCandy.setText(if sortByLevelTab[tabId] then "Level" else "Seltenheit")
				onChange()
			end,
		})
		return bar
	end

	---------------------------------------------------------------------------
	-- Team speichern (nacheinander, damit sich Anfragen nicht überholen)
	---------------------------------------------------------------------------
	--- successText (optional): Meldung, sobald genau diese Liste gespeichert ist (Knopf "Vorschlag").
	local function saveTeam(list: { string }, successText: string?)
		State.set("team", list) -- sofort anzeigen; die Server-Antwort gilt am Ende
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
					toast(text or "Das Team konnte nicht gespeichert werden.", "warning")
					queuedList = nil
					queuedSuccessText = nil
					State.refreshTeam()
					break
				end
				if doneText ~= nil and queuedList == nil then
					toast(doneText, "success")
				end
				toSend = queuedList
				doneText = queuedSuccessText
			end
			saving = false
		end)
	end

	suggestTeam = function()
		local picks = if TeamSuggest then TeamSuggest.pick(State.getDinos(), TEAM_SIZE) else {}
		if #picks < TEAM_SIZE then
			toast(`Für einen Vorschlag brauchst du {TEAM_SIZE} Dinos, die nicht im Handel sind.`, "warning")
			return
		end
		if TeamSuggest.isSame(teamList(), picks) then
			toast("Dein Team besteht schon aus deinen stärksten Dinos.", "info")
			return
		end
		pickUid = nil
		activeSlot = nil
		saveTeam(picks, "Team gesetzt: deine stärksten Dinos.")
	end

	local equipping = false
	equipBest = function()
		if equipping then
			return
		end
		equipping = true
		task.spawn(function()
			local ok, success, code, text = ctx.Remotes.invoke("Companion", "EquipBest")
			equipping = false
			if ok and success == true then
				NewKit.sound("claim")
				local fallback = if code == "same"
					then "Deine besten Dinos sind schon ausgerüstet."
					else "Deine besten Dinos sind ausgerüstet!"
				toast(if type(text) == "string" and text ~= "" then text else fallback, "success")
				task.spawn(State.refreshInventory)
				State.refreshCompanions()
			else
				toast(if type(text) == "string" and text ~= "" then text else "Das geht gerade nicht.", "warning")
			end
		end)
	end

	---------------------------------------------------------------------------
	-- Reiter Kampf-Team
	---------------------------------------------------------------------------
	local renderSlots, renderStatus
	local teamGrid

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
			toast("Dein Team ist voll. Tippe zuerst auf den Platz, den du ersetzen willst.", "warning")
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
		activeSlot = if activeSlot == index then nil else index
		renderSlots()
		renderStatus()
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
		if team[index] == nil then
			return
		end
		table.remove(team, index)
		activeSlot = nil
		saveTeam(team)
	end

	-- Masse der Plätze
	local bodySize = panel.size()
	local pad = if compact then Theme.spacing.s else Theme.spacing.m
	local headerH = if compact then Theme.sizes.headerHeightCompact else Theme.sizes.headerHeight
	local bodyH = bodySize.Y - headerH - 2 * pad - (Theme.sizes.buttonHeight * (1 - Theme.sizes.footerOverhang) + pad)
	local statusH = if compact then SETTINGS.statusHeightCompact else SETTINGS.statusHeight
	local slotBtn = if compact then SETTINGS.slotButtonCompact else SETTINGS.slotButton
	local slotGap = if compact then 6 else Theme.spacing.s
	local cardH, cardW, leftW
	if compact then
		cardH = math.floor(bodyH - statusH - 4 - slotBtn - 6)
		cardW = math.floor(cardH / DinoCards.ASPECT)
		leftW = TEAM_SIZE * cardW + (TEAM_SIZE - 1) * slotGap
	else
		local rowH = math.floor((bodyH - statusH - Theme.spacing.s - (TEAM_SIZE - 1) * slotGap) / TEAM_SIZE)
		cardH = rowH - 4
		cardW = math.floor(cardH / DinoCards.ASPECT)
		leftW = SETTINGS.leftWidth
	end

	local statusLabel: TextLabel = NewKit.text({
		Name = "Status",
		text = "",
		size = if compact then Theme.textSize.small else Theme.textSize.small + 2,
		align = "Left",
		Size = UDim2.fromOffset(leftW, statusH),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Center,
	}, teamFrame)

	local slotWidgets: { any } = {}
	for index = 1, TEAM_SIZE do
		local x, y
		if compact then
			x = (index - 1) * (cardW + slotGap)
			y = statusH + 4
		else
			x = 0
			y = statusH + Theme.spacing.s + (index - 1) * (cardH + 4 + slotGap)
		end
		local frame: Frame = NewKit.new("Frame", {
			Name = "Slot" .. index,
			Position = UDim2.fromOffset(x, y),
			Size = if compact
				then UDim2.fromOffset(cardW, cardH + 6 + slotBtn)
				else UDim2.fromOffset(leftW, cardH + 4),
		}, teamFrame)
		local cardX = if compact then 0 else 14
		local cell = DinoCards.cell({
			parent = frame,
			width = cardW,
			flags = false,
			showEquipped = false,
			onClick = function()
				onSlotTapped(index)
			end,
		})
		cell.button.Position = UDim2.fromOffset(cardX, 0)
		local empty: TextButton = NewKit.new("TextButton", {
			Name = "Empty",
			Text = "",
			Position = UDim2.fromOffset(cardX, 0),
			Size = UDim2.fromOffset(cardW, cardH),
			BackgroundColor3 = Theme.colors.field,
			BackgroundTransparency = 0,
			corner = Theme.corner.card,
			textStroke = false,
		}, frame)
		local emptyStroke = Instance.new("UIStroke")
		emptyStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		emptyStroke.Color = Theme.colors.fieldStroke
		emptyStroke.Thickness = Theme.stroke.card
		emptyStroke.Parent = empty
		NewKit.text({
			Name = "Plus",
			text = "+",
			font = "title",
			size = math.floor(cardH * 0.4),
			color = Theme.colors.fieldStroke,
			Size = UDim2.new(1, 0, 0.75, 0),
		}, empty)
		NewKit.text({
			Name = "Caption",
			text = "Dino wählen",
			size = Theme.textSize.small,
			color = Theme.colors.textDim,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, -8),
			Size = UDim2.new(1, 0, 0, 18),
		}, empty)
		NewKit.fx.interactive(empty, empty, nil)
		empty.Activated:Connect(function()
			NewKit.sound("click")
			onSlotTapped(index)
		end)
		local badge: TextLabel = NewKit.text({
			Name = "Number",
			text = tostring(index),
			font = "title",
			size = Theme.textSize.body + 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(cardX + 8, cardH - 8), -- unten links (oben links sitzt das Level)
			Size = UDim2.fromOffset(30, 30),
			BackgroundColor3 = Theme.colors.white,
			BackgroundTransparency = 0,
			corner = Theme.corner.round,
			stroke = { color = Theme.colors.outline, thickness = Theme.stroke.badge + 1 },
			gradient = Theme.buttons.info,
			ZIndex = 20,
		}, frame)
		local buttons = {}
		local specs = if compact
			then {
				{ icon = "⬅️", delta = -1 },
				{ text = "X", remove = true },
				{ icon = "➡️", delta = 1 },
			}
			else {
				{ icon = "⬆️", delta = -1 },
				{ text = "X", remove = true },
				{ icon = "⬇️", delta = 1 },
			}
		for i, spec in specs do
			local bx, by
			if compact then
				local bw = math.floor((cardW - 2 * 4) / 3)
				bx, by = (i - 1) * (bw + 4), cardH + 6
				spec.size = Vector2.new(bw, slotBtn)
			else
				local total = 3 * slotBtn + 2 * 6
				bx = cardX + cardW + 10
				by = math.floor((cardH - total) / 2) + (i - 1) * (slotBtn + 6)
				spec.size = Vector2.new(slotBtn, slotBtn)
			end
			table.insert(
				buttons,
				NewKit.button({
					parent = frame,
					name = if spec.remove then "Remove" else "Move",
					text = spec.text,
					icon = spec.icon,
					color = if spec.remove then "deny" else "info",
					size = spec.size,
					position = UDim2.fromOffset(bx, by),
					textSize = if spec.remove then math.floor(slotBtn * 0.5) else nil,
					onClick = function()
						if spec.remove then
							removeSlot(index)
						else
							moveSlot(index, spec.delta)
						end
					end,
				})
			)
		end
		slotWidgets[index] = { frame = frame, cell = cell, empty = empty, emptyStroke = emptyStroke, badge = badge, buttons = buttons }
	end

	renderSlots = function()
		local team = teamList()
		for index, w in slotWidgets do
			local uid = team[index]
			local dino = if uid then State.getDino(uid) else nil
			local active = activeSlot == index
			w.cell.button.Visible = dino ~= nil
			if dino then
				w.cell.set(dino)
			end
			w.empty.Visible = dino == nil
			w.emptyStroke.Color = if active then Theme.colors.accent else Theme.colors.fieldStroke
			w.emptyStroke.Thickness = if active then 4 else Theme.stroke.card
			local cardFace = w.cell.card.button:FindFirstChild("Face")
			local outline = cardFace and cardFace:FindFirstChild("Outline")
			if outline and outline:IsA("UIStroke") then
				outline.Color = if active then Theme.colors.accent else Theme.colors.outline
				outline.Thickness = if active then 5 else Theme.stroke.card
			end
			local up, remove, down = w.buttons[1], w.buttons[2], w.buttons[3]
			up.setEnabled(dino ~= nil and index > 1)
			remove.setEnabled(dino ~= nil)
			down.setEnabled(dino ~= nil and index < #team)
		end
	end

	renderStatus = function()
		local team = teamList()
		local status = State.get("teamStatus")
		if pickUid then
			local dino = State.getDino(pickUid)
			local who = if dino then DinoCards.name(dino) else "den Dino"
			statusLabel.Text = `Tippe auf den Platz für {who}.`
			statusLabel.TextColor3 = Theme.colors.accent
		elseif activeSlot then
			statusLabel.Text = `Platz {activeSlot}: tippe auf einen Dino.`
			statusLabel.TextColor3 = Theme.colors.accent
		elseif status and status.ok == false and type(status.message) == "string" and status.message ~= "" then
			statusLabel.Text = status.message
			statusLabel.TextColor3 = Theme.colors.damage
		elseif #team >= TEAM_SIZE then
			statusLabel.Text = "✔ Team komplett! Platz 1 kämpft zuerst."
			statusLabel.TextColor3 = Theme.colors.check
		else
			statusLabel.Text = `Wähle {TEAM_SIZE} Dinos ({#team}/{TEAM_SIZE})`
			statusLabel.TextColor3 = Theme.colors.textDim
		end
	end

	-- Raster rechts
	local gridX = leftW + Theme.spacing.m
	local gridTop = 0
	local refreshTeamTab
	if not compact then
		toolbar(teamFrame, "team", gridX, UDim.new(1, -gridX), function()
			refreshTeamTab()
		end)
		gridTop = Theme.sizes.searchHeight + Theme.spacing.s
	end
	local function gridField(parent: Instance, x: number, top: number): Frame
		return NewKit.new("Frame", {
			Name = "Field",
			Position = UDim2.fromOffset(x, top),
			Size = UDim2.new(1, -x, 1, -top),
			BackgroundColor3 = Theme.colors.field,
			BackgroundTransparency = 0.15,
			corner = Theme.corner.field,
			stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
		}, parent)
	end
	local teamField = gridField(teamFrame, gridX, gridTop)
	teamGrid = DinoGrid.new({
		parent = teamField,
		position = UDim2.fromOffset(2, 2),
		size = UDim2.new(1, -4, 1, -4),
		targetWidth = if compact then SETTINGS.cardWidthCompact else SETTINGS.cardWidth,
		pad = Theme.spacing.s + 2,
		emptyText = "Keine Dinos gefunden.",
		makeCell = function(parent)
			return DinoCards.cell({
				parent = parent,
				showEquipped = false,
				onClick = onPickDino,
				state = function(dino)
					return { selected = table.find(teamList(), dino.uid) ~= nil }
				end,
			})
		end,
	})

	refreshTeamTab = function(keepScroll: boolean?)
		renderStatus()
		renderSlots()
		teamGrid.setItems(sortedDinos("team"), keepScroll)
	end

	---------------------------------------------------------------------------
	-- Reiter Pets
	---------------------------------------------------------------------------
	local pillH = if compact then 32 else SETTINGS.infoPillHeight
	local function infoPill(parent: Instance, icon: string, x: number, width: number)
		local frame: Frame = NewKit.new("Frame", {
			Name = "Pill",
			Position = UDim2.fromOffset(x + pillH * 0.4, 0),
			Size = UDim2.fromOffset(width, pillH),
			BackgroundColor3 = Theme.colors.white,
			BackgroundTransparency = 0,
			corner = Theme.corner.round,
			stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
			gradient = { top = Theme.colors.panelTop, bottom = Theme.colors.field },
		}, parent)
		NewKit.icon(icon, math.floor(pillH * 1.1), frame, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, 0, 0.5, 0),
			ZIndex = 3,
		})
		local label: TextLabel = NewKit.text({
			Name = "Value",
			font = "number",
			size = math.floor(pillH * 0.52),
			align = "Left",
			Position = UDim2.fromOffset(pillH * 0.7, 0),
			Size = UDim2.new(1, -pillH * 0.8, 1, 0),
			ZIndex = 3,
		}, frame)
		return label
	end
	local pillW = if compact then 150 else SETTINGS.infoPillWidth
	local petSlotsLabel = infoPill(petFrame, "slots", 0, pillW)
	local petIncomeLabel = infoPill(petFrame, "coins", pillW + pillH * 0.4 + Theme.spacing.l, pillW + 30)

	local petTop = pillH + Theme.spacing.s
	local refreshCompanionTab
	if not compact then
		local x = 2 * pillW + 30 + 2 * Theme.spacing.l + pillH
		toolbar(petFrame, "companions", x, UDim.new(1, -x), function()
			refreshCompanionTab()
		end)
		petTop = Theme.sizes.searchHeight + Theme.spacing.s
	end
	local petField = gridField(petFrame, 0, petTop)
	local petGrid = DinoGrid.new({
		parent = petField,
		position = UDim2.fromOffset(2, 2),
		size = UDim2.new(1, -4, 1, -4),
		targetWidth = if compact then SETTINGS.cardWidthCompact else SETTINGS.cardWidth,
		pad = Theme.spacing.s + 2,
		emptyText = "Keine Dinos gefunden.",
		makeCell = function(parent)
			return DinoCards.cell({
				parent = parent,
				showEquipped = false,
				onClick = function(dino)
					ctx.actions.toggleCompanion(State.getDino(dino.uid) or dino)
				end,
				state = function(dino)
					return { selected = dino.companion == true }
				end,
			})
		end,
	})

	--- Münzen pro Sekunde der Pets: State "companions".coinsPerSecond, sonst Attribut "PetCoinsPerSecond".
	local function updatePetPills()
		local companions = State.get("companions") or {}
		local uids = companions.uids or {}
		petSlotsLabel.Text = `{#uids}/{companions.slots or 0} Pets`
		local rate = tonumber(companions.coinsPerSecond)
		if rate == nil then
			rate = tonumber(Players.LocalPlayer:GetAttribute("PetCoinsPerSecond"))
		end
		if rate == nil or rate ~= rate or rate < 0 then
			rate = 0
		end
		if companions.earning == false then
			petIncomeLabel.Text = "Pausiert"
			petIncomeLabel.TextColor3 = Theme.colors.textDim
		else
			petIncomeLabel.Text = `+{NewKit.abbreviate(rate)}/s`
			petIncomeLabel.TextColor3 = Theme.colors.coins
		end
	end

	refreshCompanionTab = function(keepScroll: boolean?)
		updatePetPills()
		petGrid.setItems(sortedDinos("companions"), keepScroll)
	end

	refreshCurrent = function(keepScroll: boolean?)
		if currentTab == "team" then
			refreshTeamTab(keepScroll)
		else
			refreshCompanionTab(keepScroll)
		end
	end

	DinoCards.onLowPerformance(function()
		teamGrid.setItems(teamGrid.getItems(), true)
		petGrid.setItems(petGrid.getItems(), true)
	end)

	---------------------------------------------------------------------------
	-- Zustand
	---------------------------------------------------------------------------
	Players.LocalPlayer:GetAttributeChangedSignal("PetCoinsPerSecond"):Connect(function()
		if panel.isOpen() and currentTab == "companions" then
			updatePetPills()
		end
	end)
	State.on("team", function()
		if panel.isOpen() and currentTab == "team" then
			renderStatus()
			renderSlots()
			teamGrid.refreshStates()
		end
	end)
	State.on("teamStatus", function()
		if panel.isOpen() and currentTab == "team" then
			renderStatus()
		end
	end)
	State.on("inventory", function()
		if panel.isOpen() then
			refreshCurrent(true)
		end
	end)
	State.on("companions", function()
		if panel.isOpen() and currentTab == "companions" then
			refreshCompanionTab(true)
		end
	end)

	handle.open = function(args)
		local tab = if args and args.tab == "companions" then "companions" else "team"
		pickUid = if args and type(args.pick) == "string" then args.pick else nil
		activeSlot = nil
		panel.open()
		currentTab = tab -- onSelect der Reiter sieht dann keinen Wechsel
		tabs.select(tab)
		showTab(tab)
		DinoCards.measure()
		task.spawn(function()
			State.refreshTeam()
			State.refreshCompanions()
			State.refreshInventory()
		end)
	end
	handle.close = panel.close
	handle.isOpen = panel.isOpen
	return handle
end
