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

local Companions = require(game:GetService("ReplicatedStorage").Shared.Config.Companions)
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
	panelSize = Vector2.new(780, 570), -- 13.12.2026: etwas höher als der Shop (500 -> 570), damit die Karten grösser werden (Wunsch des Nutzers); vorher 1000 × 720
	--- 19.12.2026 (Wunsch des Nutzers): am Handy breiter und ganz hoch; ab `stackedWidth` stehen die Plätze wie am PC
	--- untereinander, damit rechts mehr Platz für die Auswahl bleibt.
	panelSizeCompact = Vector2.new(980, 570),
	stackedWidth = 620,
	--- Breite der linken Spalte mit den Plätzen (PC), Statuszeile (PC / Handy)
	leftWidth = 240,
	statusHeight = 32,
	statusHeightCompact = 18,
	--- Knöpfe an den Plätzen (PC: Spalte rechts der Karte, Handy: Reihe darunter)
	slotButton = 44,
	slotButtonCompact = 30,
	--- Abstand zwischen den 3 Plätzen (PC)
	slotGapPc = 6,
	--- 13.12.2026: grosser Platz 1 (PC): Breite der linken Spalte, Knopfgrösse an den kleinen Plätzen 2 und 3
	--- 13.12.2026 (später, Variante B): 3 gleich grosse flache Plätze untereinander; Spalte 340 -> 290, damit rechts
	--- 3 Dinos pro Reihe Platz haben
	leftWidthBig = 290,
	--- Dino-Auswahl rechts auf dem PC: fest so viele Karten pro Reihe
	gridColumnsPc = 3,
	slotButtonSmall = 34,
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
		size = if compact then SETTINGS.panelSizeCompact else SETTINGS.panelSize,
		tall = true,
		footer = {
			{
				name = "Suggest",
				text = "Suggestion",
				icon = "star",
				color = "confirm",
				size = Vector2.new(SETTINGS.suggestWidth, Theme.sizes.buttonHeight),
				onClick = function()
					suggestTeam()
				end,
			},
			{
				name = "EquipBest",
				text = "Equip best",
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
				text = "More slots",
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
			{ id = "team", text = "Battle Team", icon = "battle", color = "progress" },
			{ id = "companions", text = "Pets", icon = "coins", color = "economy" },
		},
		size = if compact then SETTINGS.tabCompact else SETTINGS.tab,
		-- 13.12.2026: beide Reiter gleich gross und mittig in der Kopfleiste (vorher ragte der gewählte nach unten);
		-- der gewählte ist hell, der andere abgedunkelt
		grow = 0,
		anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -(Theme.sizes.closeButton - Theme.sizes.closeOverhang + Theme.spacing.m), 0.5, 8),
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
			placeholder = "Search ...",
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
			text = "Rarity",
			icon = "sort",
			color = "info",
			size = Vector2.new(SETTINGS.sortWidth, h), -- 13.12.2026: gleich hoch wie das Suchfeld (vorher h + Lippe)
			anchor = Vector2.new(1, 0),
			position = UDim2.new(1, 0, 0, 0),
			textSize = Theme.textSize.body,
			onClick = function()
				sortByLevelTab[tabId] = not sortByLevelTab[tabId]
				sortCandy.setText(if sortByLevelTab[tabId] then "Level" else "Rarity")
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
					toast(text or "The team could not be saved.", "warning")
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
			toast(`For a suggestion you need {TEAM_SIZE} dinos that are not in a trade.`, "warning")
			return
		end
		if TeamSuggest.isSame(teamList(), picks) then
			toast("Your team already has your strongest dinos.", "info")
			return
		end
		pickUid = nil
		activeSlot = nil
		saveTeam(picks, "Team set: your strongest dinos.")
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
					then "Your best dinos are already equipped."
					else "Your best dinos are equipped!"
				toast(if type(text) == "string" and text ~= "" then text else fallback, "success")
				task.spawn(State.refreshInventory)
				State.refreshCompanions()
			else
				toast(if type(text) == "string" and text ~= "" then text else "That's not possible right now.", "warning")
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
			toast("Your team is full. First tap the slot you want to replace.", "warning")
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
	-- 13.12.2026: Statuszeile über den Plätzen entfernt (Wunsch des Nutzers: die orange Meldung stört);
	-- der Platz geht an die Karten, die dadurch etwas grösser werden
	local statusH = 0
	local row = compact and bodySize.X < SETTINGS.stackedWidth -- Plätze nebeneinander (nur Hochformat)
	local slotBtn = if compact then SETTINGS.slotButtonCompact else SETTINGS.slotButton
	local slotGap = if compact then 6 else Theme.spacing.s
	local cardH, cardW, leftW
	local pcSlots: { any } = {}
	if row then
		cardH = math.floor(bodyH - statusH - 4 - slotBtn - 6)
		cardW = math.floor(cardH / DinoCards.ASPECT)
		leftW = TEAM_SIZE * cardW + (TEAM_SIZE - 1) * slotGap
	else
		-- 13.12.2026 (Wunsch des Nutzers: "grosser Platz 1"): Platz 1 kämpft zuerst und ist gross, die anderen
		-- Plätze stehen klein nebeneinander darunter. Jeder Platz hat seine 3 Knöpfe (hoch / X / runter) rechts
		-- daneben. Links unter den Plätzen ist kein Fuss-Knopf (der sitzt in der Mitte), darum dürfen die Plätze
		-- bis fast an den Tafelrand reichen. Die Dino-Liste rechts wird dafür schmaler.
		-- 13.12.2026 (Wunsch des Nutzers, Variante B): alle Plätze gleich gross als flache Karten untereinander
		-- (Bild links, Werte rechts, DinoCards wide). Reihenfolge = Kampf-Reihenfolge.
		slotGap = SETTINGS.slotGapPc
		local extraH = if compact then 0 else Theme.sizes.buttonHeight * (1 - Theme.sizes.footerOverhang)
		local totalH = bodyH + extraH - statusH - Theme.spacing.s
		leftW = SETTINGS.leftWidthBig
		local rowH = math.floor((totalH - (TEAM_SIZE - 1) * (slotGap + 4)) / TEAM_SIZE)
		-- 13.12.2026 (Wunsch des Nutzers: "Dinos nach oben und unten verschieben wie vorher"): rechts neben der Karte
		-- eine schmale Spalte mit Hoch/Runter (SETTINGS.slotButtonSmall)
		local w = leftW - 14 - 10 - (SETTINGS.slotButtonSmall + 8)
		local h = math.floor(w * DinoCards.WIDE_ASPECT)
		if h > rowH then
			h = rowH
			w = math.floor(h / DinoCards.WIDE_ASPECT)
		end
		cardH, cardW = h, w
		if compact then
			leftW = 14 + w + 10 + SETTINGS.slotButtonSmall + 8 -- nicht breiter als nötig
		end
		slotBtn = math.max(24, math.min(SETTINGS.slotButtonSmall, math.floor((h - 2 * 6) / 3)))
		local top = statusH + Theme.spacing.s
		for index = 1, TEAM_SIZE do
			pcSlots[index] = {
				x = 0,
				y = top + (index - 1) * (rowH + slotGap + 4),
				w = w,
				h = h,
				btn = slotBtn,
				frameW = leftW,
			}
		end
	end

	local statusLabel: TextLabel = NewKit.text({
		Name = "Status",
		text = "",
		size = if compact then Theme.textSize.small else Theme.textSize.small + 2,
		align = "Left",
		Size = UDim2.fromOffset(leftW, statusH),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Center,
		Visible = false, -- 13.12.2026: ausgeblendet (siehe statusH)
	}, teamFrame)

	local slotWidgets: { any } = {}
	for index = 1, TEAM_SIZE do
		local cW, cH, sb = cardW, cardH, slotBtn
		local x, y
		if row then
			x = (index - 1) * (cW + slotGap)
			y = statusH + 4
		else
			-- 13.12.2026: Masse pro Platz (Platz 1 gross, die anderen klein darunter)
			local g = pcSlots[index]
			x, y, cW, cH, sb = g.x, g.y, g.w, g.h, g.btn
		end
		local frame: Frame = NewKit.new("Frame", {
			Name = "Slot" .. index,
			Position = UDim2.fromOffset(x, y),
			Size = if row
				then UDim2.fromOffset(cW, cH + 6 + sb)
				else UDim2.fromOffset(pcSlots[index].frameW, cH + 4),
		}, teamFrame)
		local cardX = if row then 0 else 14
		local cell = DinoCards.cell({
			parent = frame,
			width = cW,
			wide = not row, -- 13.12.2026: flache Karten auf dem PC (Variante B)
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
			Size = UDim2.fromOffset(cW, cH),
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
			size = math.floor(cH * (if row then 0.4 else 0.5)),
			color = Theme.colors.white,
			Size = UDim2.new(1, 0, 0.75, 0),
		}, empty)
		NewKit.text({
			Name = "Caption",
			text = "Choose dino",
			size = Theme.textSize.small,
			color = Theme.colors.textDim,
			AnchorPoint = Vector2.new(0, 1),
			-- 13.12.2026: an den kleinen Plätzen 2 und 3 über der Nummer, damit sie den Text nicht verdeckt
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
			Position = UDim2.fromOffset(cardX + 8, cH - 8), -- unten links (oben links sitzt das Level)
			Size = UDim2.fromOffset(30, 30),
			-- Verlauf würde auch die Zahl einfärben: darum eine glatte Farbe
			BackgroundColor3 = Theme.buttons.info.bottom,
			BackgroundTransparency = 0,
			corner = Theme.corner.round,
			stroke = { color = Theme.colors.outline, thickness = Theme.stroke.badge + 1 },
			ZIndex = 20,
		}, frame)
		-- 13.12.2026 (Wunsch des Nutzers): keine Pfeil-Knöpfe mehr, nur ein schöner roter X-Knopf wie oben rechts in
		-- der Kopfleiste (Kit.closeButton). PC: auf der Ecke oben rechts der Karte; Handy: mittig unter der Karte.
		local half = math.floor(sb / 2)
		local removeButton = NewKit.closeButton({
			parent = frame,
			size = sb,
			anchor = Vector2.new(0.5, 0.5),
			position = if row
				then UDim2.fromOffset(math.floor(cW / 2), cH + 6 + half)
				else UDim2.fromOffset(cardX + cW - half + 4, half - 4),
			zIndex = 25,
			onClick = function()
				removeSlot(index)
			end,
		})
		local buttons = { removeButton }
		-- 13.12.2026: Hoch/Runter wieder da (PC: Spalte rechts der Karte; Handy: links und rechts vom X)
		-- PC: grössere Knöpfe mit gut lesbaren Pfeilen (▲ ▼), so hoch, dass beide neben die Karte passen
		local arrowSize = if row then sb else math.max(26, math.min(38, math.floor((cH - 8) / 2)))
		for _, spec in { { text = "▲", delta = -1 }, { text = "▼", delta = 1 } } do
			local bx, by
			if row then
				bx = math.floor(cW / 2) + spec.delta * (sb + 6) - half
				by = cH + 6
			else
				bx = cardX + cW + 10
				local gap = 8
				local top = math.floor((cH - (2 * arrowSize + gap)) / 2)
				by = if spec.delta < 0 then top else top + arrowSize + gap
			end
			table.insert(
				buttons,
				NewKit.button({
					parent = frame,
					name = if spec.delta < 0 then "MoveUp" else "MoveDown",
					text = if row then (if spec.delta < 0 then "◀" else "▶") else spec.text,
					textSize = math.floor(arrowSize * 0.6),
					color = "info",
					size = Vector2.new(arrowSize, arrowSize),
					position = UDim2.fromOffset(bx, by),
					onClick = function()
						moveSlot(index, spec.delta)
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
			-- 13.12.2026: nur noch der rote X-Knopf; auf leeren Plätzen ausgeblendet
			local remove = w.buttons[1]
			remove.button.Visible = dino ~= nil
			-- 13.12.2026: Hoch/Runter nur, wenn es in diese Richtung einen Dino zum Tauschen gibt
			local up, down = w.buttons[2], w.buttons[3]
			up.button.Visible = dino ~= nil and index > 1
			down.button.Visible = dino ~= nil and index < #team
		end
	end

	renderStatus = function()
		local team = teamList()
		local status = State.get("teamStatus")
		if pickUid then
			local dino = State.getDino(pickUid)
			local who = if dino then DinoCards.name(dino) else "the dino"
			statusLabel.Text = `Tap the slot for {who}.`
			statusLabel.TextColor3 = Theme.colors.accent
		elseif activeSlot then
			statusLabel.Text = `Slot {activeSlot}: tap a dino.`
			statusLabel.TextColor3 = Theme.colors.accent
		elseif status and status.ok == false and type(status.message) == "string" and status.message ~= "" then
			statusLabel.Text = status.message
			statusLabel.TextColor3 = Theme.colors.damage
		elseif #team >= TEAM_SIZE then
			statusLabel.Text = "✔ Team complete! Slot 1 fights first."
			statusLabel.TextColor3 = Theme.colors.check
		else
			statusLabel.Text = `Choose {TEAM_SIZE} dinos ({#team}/{TEAM_SIZE})`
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
		minColumns = if compact then nil else SETTINGS.gridColumnsPc, -- 13.12.2026: 3 pro Reihe (Variante B)
		maxColumns = if compact then nil else SETTINGS.gridColumnsPc,
		pad = Theme.spacing.s + 2,
		emptyText = "No dinos found.",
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
		emptyText = "No dinos found.",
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
			petIncomeLabel.Text = "Paused"
			petIncomeLabel.TextColor3 = Theme.colors.textDim
		else
			petIncomeLabel.Text = `+{if rate < 1000 then Companions.formatRate(rate) else NewKit.abbreviate(rate)}/s`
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
