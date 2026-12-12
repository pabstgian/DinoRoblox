--!strict
--[[
	BattleUIController/Lobby.luau – Fenster "KAMPF" (P2-UI Kampf 09.12.2026: neu im Stil "Sonniges Urzeittal",
	UIStyle/Kit, Familie progress = rot; Masse und Texte Settings.kampf.lobby/texts; Nachbau
	tools/uiview/neu/screens_kampf.py).

	Aufbau: Kit.panel "KAMPF" im Kit-Band "battle" (eigene Abdunkelung, damit Verstecken für die Suche kein
	Schliessen auslöst). Links Reiter (Trainer, Rangkampf, Freunde, Boss-Raid). Rechts oben DEIN TEAM: drei
	grosse Plätze (Kit-Karten), "Beste wählen" und Siegesanimation. Darunter (Handy: daneben) der Inhalt des Reiters:
	- Rangkampf: DEINE DINOS als Karten-Raster. Tippe einen Team-Platz, dann einen Dino (Server prüft: SetTeam).
	  Fuss-Knopf GEGNER SUCHEN -> Ladebildschirm (Flow.search) bis zum Kampf oder Abbrechen.
	- Trainer: Zeitalter-Knöpfe und die 4 Kämpfe (Trainer 1–3, Boss) mit Team-Vorschau und Belohnung. Kämpfen
	  darf man nur gegen den nächsten (WorldLock.nextFight); Fuss-Knopf "KÄMPFEN: <Name>".
	- Freunde: Spieler auf dem Server mit "Herausfordern"; offene Herausforderung mit Zeit und ZURÜCKZIEHEN.
	- Boss-Raid: Infos, Mitspieler im Warteraum, Start-Zeit; RAID BEITRETEN / WARTERAUM VERLASSEN.
	Meldungen (setMessage) stehen unten rechts im Fenster.

	ctx = { onJoin(modeKey), onLeave(), onInvite(userId), onCancelInvite(), onTeamChange(), onAutoTeam(),
	        onSetTeam(uids), onVictoryAnimation(id), onClose(), onModeChanged(modeKey)?, onStartTrainer(age, step) }
	state (von init.luau gesetzt): team (Einträge { uid, dinoId, name, level, rarity, variant } je Platz),
	inventory (Inventar-Liste), teamOk, searching, searchSince, searchMode, raid, outgoingInvite, busy,
	victoryAnimation; eigene Felder mode, trainerAge, message, messageColor.
	Öffentlich (unverändert): show, hide, isVisible, setMode, setTrainerAge, setState, setMessage, render,
	update(now), destroy.
]]

local Players = game:GetService("Players")

local uiFolder = script.Parent.Parent.Parent:WaitForChild("UI")
local WorldLock = require(uiFolder:WaitForChild("WorldLock") :: ModuleScript) :: any
local Kit = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript) :: any

local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Util = require(script.Parent:WaitForChild("Util") :: ModuleScript)
local Flow = require(script.Parent:WaitForChild("Flow") :: ModuleScript)

local BattleShared = Util.loadShared("Battle")
local Rules = BattleShared.Rules
local BattleConfig = Util.Config.Battle

local Theme = Kit.Theme
local TC = Theme.colors
local T = Settings.texts
local K = Settings.kampf
local KL = K.lobby
local KT = K.texts

local TRAINER_MODE = "Trainer"
local MODE_ORDER = { TRAINER_MODE, "Ranked1v1", "Friendly", "BossRaid" }
--- Reiter: Text, Farbe (Theme-Familie/Knopf) und Emoji je Modus.
local TABS: { [string]: { text: string, color: string, icon: string } } = {
	Trainer = { text = KT.tabTrainer, color = "economy", icon = "🏅" },
	Ranked1v1 = { text = KT.tabRanked, color = "blue", icon = "⚔️" }, -- 12.12.2026 max. 4 Farben (vorher "progress")
	Friendly = { text = KT.tabFriendly, color = "social", icon = "🤝" },
	BossRaid = { text = KT.tabRaid, color = "blue", icon = "👹" }, -- 12.12.2026 max. 4 Farben (vorher "robux")
}

local function resolveMode(modeKey: string): string?
	if modeKey == TRAINER_MODE then
		return TRAINER_MODE
	end
	return BattleConfig.resolveMode(modeKey)
end

local LocalPlayer = Players.LocalPlayer

local Lobby = {}
Lobby.__index = Lobby

function Lobby.new(_parent: Instance, ctx: any): any
	local self: any = setmetatable({}, Lobby)
	self.ctx = ctx
	self.state = {
		mode = TRAINER_MODE,
		trainerAge = nil :: string?,
		team = {} :: { any },
		inventory = {} :: { any },
		teamOk = false,
		teamMessage = "",
		searching = false,
		searchSince = nil :: number?,
		searchMode = nil :: string?,
		raid = nil :: any,
		outgoingInvite = nil :: any,
		message = nil :: string?,
		messageColor = TC.textDim,
		victoryAnimation = nil :: string?,
		busy = false,
	}
	self.shown = false
	self.pickSlot = nil :: number?
	self.timerLabels = {} :: { [string]: TextLabel }
	self.gridCards = {} :: { [string]: any }
	self.gridKey = ""
	self.teamKey = ""
	self.connections = {} :: { any }
	local compact = Kit.isCompact()
	self.compact = compact
	local function pick(pc: number, small: number): number
		return if compact then small else pc
	end
	self.pick = pick

	-- eigene Abdunkelung + Halter (Verstecken für die Suche löst kein Schliessen aus)
	local overlay: TextButton = Kit.new("TextButton", {
		Name = "KampfLobby",
		Text = "",
		AutoButtonColor = false,
		Position = UDim2.fromOffset(-2000, -2000),
		Size = UDim2.new(1, 4000, 1, 4000),
		BackgroundColor3 = TC.dim,
		BackgroundTransparency = Theme.anim.dimTransparency,
		Visible = false,
		ZIndex = 5,
		textStroke = false,
	}, Kit.screen("battle"))
	overlay:SetAttribute("AutoClickSound", false)
	self.overlay = overlay
	local holder: Frame = Kit.new("Frame", {
		Name = "Holder",
		Position = UDim2.fromOffset(2000, 2000),
		Size = UDim2.new(1, -4000, 1, -4000),
		ZIndex = 6,
	}, overlay)
	self.holder = holder

	local panel = Kit.panel({
		name = "Kampf",
		title = KT.title,
		icon = "battle",
		family = "progress",
		size = Vector2.new(KL.width, KL.height),
		parent = holder,
		onClose = function()
			ctx.onClose()
		end,
		footer = {
			{ name = "Main", text = KT.searchButton, color = "confirm", size = Vector2.new(KL.footerButtonWidth, Theme.sizes.buttonHeight), onClick = function()
				self:_mainAction()
			end },
		},
	})
	self.panel = panel
	self.mainButton = panel.buttons[1]
	local body = panel.body

	-- Reiter links
	local tabItems = {}
	for _, key in MODE_ORDER do
		local def = TABS[key]
		-- Handy: ohne Emoji, damit "RANGKAMPF" in den schmalen Reiter passt
		table.insert(tabItems, { id = key, text = def.text, color = def.color, icon = if compact then nil else def.icon })
	end
	self.tabs = Kit.tabs({
		parent = body,
		items = tabItems,
		vertical = true,
		size = Vector2.new(pick(KL.tabWidth, KL.tabWidthCompact), pick(KL.tabHeight, KL.tabHeightCompact)),
		selected = self.state.mode,
		onSelect = function(id: string)
			if id ~= self.state.mode then
				self:setMode(id)
			end
		end,
	})
	local tabsWidth = pick(KL.tabWidth, KL.tabWidthCompact) + 12
	local gap = pick(KL.gap, KL.gapCompact)

	-- rechte Fläche
	local area: Frame = Kit.new("Frame", {
		Name = "Area",
		Position = UDim2.fromOffset(tabsWidth + gap, 0),
		Size = UDim2.new(1, -tabsWidth - gap, 1, 0),
		ZIndex = 5,
	}, body)
	self.area = area

	-- DEIN TEAM
	local cardW, cardH = pick(KL.teamCardWidth, KL.teamCardWidthCompact), pick(KL.teamCardHeight, KL.teamCardHeightCompact)
	local headingSize = pick(KL.headingSize, KL.headingSizeCompact)
	local teamWidth = 3 * cardW + 2 * gap
	local team: Frame = Kit.new("Frame", {
		Name = "Team",
		Size = UDim2.fromOffset(if compact then teamWidth else 0, 0),
		ZIndex = 5,
	}, area)
	team.Size = if compact
		then UDim2.new(0, teamWidth, 1, -KL.messageHeight)
		else UDim2.new(1, 0, 0, headingSize + 4 + cardH)
	self.teamFrame = team
	Kit.text({
		Name = "Heading",
		text = KT.team,
		font = "title",
		size = headingSize,
		align = "Left",
		Size = UDim2.new(0, teamWidth, 0, headingSize + 2),
		ZIndex = 6,
	}, team)
	local slots: Frame = Kit.new("Frame", {
		Name = "Slots",
		Position = UDim2.fromOffset(0, headingSize + 4),
		Size = UDim2.fromOffset(teamWidth, cardH),
		ZIndex = 6,
		list = { dir = "H", gap = gap, va = "Top" },
	}, team)
	self.slotsFrame = slots
	self.cardW, self.cardH = cardW, cardH
	-- Knöpfe neben (PC) bzw. unter (Handy) den Plätzen
	local side: Frame = Kit.new("Frame", {
		Name = "Side",
		Position = if compact
			then UDim2.fromOffset(0, headingSize + 4 + cardH + gap)
			else UDim2.fromOffset(teamWidth + gap * 2, headingSize + 4),
		Size = if compact
			then UDim2.fromOffset(teamWidth, 120)
			else UDim2.new(1, -teamWidth - gap * 2, 0, cardH),
		ZIndex = 6,
		list = { dir = "V", gap = gap, ha = if compact then "Center" else "Left" },
	}, team)
	self.autoButton = Kit.button({
		name = "Auto",
		text = KT.teamAuto,
		icon = "⭐",
		color = "amber",
		size = Vector2.new(pick(KL.autoButtonWidth, KL.autoButtonWidthCompact), pick(Theme.sizes.buttonHeightSmall, 34)),
		parent = side,
		layoutOrder = 1,
		onClick = function()
			if not self.state.busy then
				self.pickSlot = nil
				ctx.onAutoTeam()
			end
		end,
	})
	if not compact then
		self.victoryButton = Kit.button({
			name = "Victory",
			text = "",
			icon = "🎉",
			color = "info",
			size = Vector2.new(KL.autoButtonWidth + 60, Theme.sizes.buttonHeightSmall),
			textSize = 15,
			parent = side,
			layoutOrder = 2,
			onClick = function()
				self:_nextVictoryAnimation()
			end,
		})
		self.teamHint = Kit.text({
			Name = "Hint",
			text = KT.teamHint,
			size = 14,
			color = TC.textDim,
			align = "Left",
			TextWrapped = true,
			Size = UDim2.new(1, 0, 0, 36),
			LayoutOrder = 3,
			ZIndex = 7,
		}, side)
	end

	-- Inhalt des Reiters
	local content: Frame = Kit.new("Frame", {
		Name = "Content",
		Position = if compact
			then UDim2.fromOffset(teamWidth + gap + 2, 0)
			else UDim2.fromOffset(0, headingSize + 4 + cardH + gap),
		Size = if compact
			then UDim2.new(1, -teamWidth - gap - 2, 1, -KL.messageHeight)
			else UDim2.new(1, 0, 1, -(headingSize + 4 + cardH + gap) - KL.messageHeight),
		ZIndex = 5,
	}, area)
	self.content = content
	self.messageLabel = Kit.text({
		Name = "Message",
		text = "",
		size = pick(15, 12),
		color = TC.textDim,
		align = "Right",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.new(1, 0, 0, KL.messageHeight),
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 6,
	}, area)

	-- Ladebildschirm "Suche Gegner"
	self.search = Flow.search({
		onCancel = function()
			ctx.onLeave()
		end,
	})

	-- Fortschritt (AgeProgress, Age) ändert sich -> Trainer-Liste neu zeichnen
	table.insert(self.connections, WorldLock.onChanged(function()
		if self.state.mode == TRAINER_MODE and self:isVisible() then
			self:render()
		end
	end))
	local function friendsChanged()
		if self.state.mode == "Friendly" and self:isVisible() then
			task.defer(function()
				self:render()
			end)
		end
	end
	table.insert(self.connections, Players.PlayerAdded:Connect(friendsChanged))
	table.insert(self.connections, Players.PlayerRemoving:Connect(friendsChanged))
	return self
end

---------------------------------------------------------------------------
-- Sichtbarkeit und Zustand
---------------------------------------------------------------------------

function Lobby:show()
	local was = self.shown
	self.shown = true
	self.overlay.Visible = true
	if not was and not self.panel.isOpen() then
		self.panel.open()
	end
	-- danach zeichnen: während einer Suche versteckt render das Fenster wieder (Ladebildschirm davor)
	self:render()
end

function Lobby:hide()
	if not self.shown then
		return
	end
	self.shown = false
	self.search.hide()
	if self.panel.isOpen() then
		self.panel.close()
	end
	task.delay(Theme.anim.closeTime or 0.2, function()
		if not self.shown then
			self.overlay.Visible = false
		end
	end)
end

function Lobby:isVisible(): boolean
	return self.shown
end

function Lobby:setMode(modeKey: string)
	local key = resolveMode(modeKey)
	if key == nil then
		return
	end
	self.state.mode = key
	self.pickSlot = nil
	self.tabs.select(key)
	self:render()
	if type(self.ctx.onModeChanged) == "function" then
		self.ctx.onModeChanged(key)
	end
end

--- Zeitalter im Reiter "Trainer" wählen (nil = aktuelles Zeitalter). Zeichnet nicht neu.
function Lobby:setTrainerAge(age: string?)
	self.state.trainerAge = if type(age) == "string" then WorldLock.ageOf(age) else nil
end

function Lobby:_trainerAge(): string
	local chosen = self.state.trainerAge
	if type(chosen) == "string" then
		return chosen
	end
	return WorldLock.currentAge()
end

--- Teile des Zustands ersetzen und neu zeichnen.
function Lobby:setState(partial: { [string]: any })
	for key, value in partial do
		self.state[key] = value
	end
	self:render()
end

function Lobby:setMessage(text: string?, color: Color3?)
	self.state.message = text
	self.state.messageColor = color or TC.textDim
	self.messageLabel.Text = text or ""
	self.messageLabel.TextColor3 = self.state.messageColor
end

---------------------------------------------------------------------------
-- Team
---------------------------------------------------------------------------

local function teamUids(team: { any }): { string }
	local uids = {}
	for slot = 1, BattleConfig.teamSize do
		local entry = team[slot]
		uids[slot] = if type(entry) == "table" and type(entry.uid) == "string" then entry.uid else ""
	end
	return uids
end

--- Dino aus dem Raster in den gewählten (sonst ersten freien) Platz. Steckt er schon im Team: Plätze tauschen.
function Lobby:_pickDino(uid: string)
	if self.state.busy then
		return
	end
	local uids = teamUids(self.state.team)
	local target = self.pickSlot
	if target == nil then
		for slot = 1, BattleConfig.teamSize do
			if uids[slot] == "" then
				target = slot
				break
			end
		end
	end
	if target == nil then
		self:setMessage(KT.teamHint, TC.accent)
		return
	end
	local current = table.find(uids, uid)
	if current ~= nil then
		uids[current] = uids[target]
	end
	uids[target] = uid
	local list = {}
	for _, value in uids do
		if value ~= "" then
			table.insert(list, value)
		end
	end
	self.pickSlot = nil
	if type(self.ctx.onSetTeam) == "function" then
		self.ctx.onSetTeam(list)
	end
end

function Lobby:_renderTeam()
	local state = self.state
	local key = {}
	for slot = 1, BattleConfig.teamSize do
		local entry = state.team[slot]
		table.insert(key, if type(entry) == "table" then `{entry.uid}:{entry.level}` else "-")
	end
	table.insert(key, tostring(self.pickSlot))
	local keyText = table.concat(key, ",")
	if keyText == self.teamKey then
		return
	end
	self.teamKey = keyText
	Kit.clear(self.slotsFrame)
	for slot = 1, BattleConfig.teamSize do
		local entry = state.team[slot]
		local selected = self.pickSlot == slot
		local function onClick()
			self.pickSlot = if self.pickSlot == slot then nil else slot
			self:render()
		end
		if type(entry) == "table" and type(entry.dinoId) == "string" then
			Kit.card({
				parent = self.slotsFrame,
				layoutOrder = slot,
				size = Vector2.new(self.cardW, self.cardH),
				onClick = onClick,
				item = {
					uid = entry.uid,
					dinoId = entry.dinoId,
					name = entry.name,
					rarity = entry.rarity,
					variant = entry.variant,
					level = entry.level,
					selected = selected,
				},
			})
		else
			local empty: TextButton = Kit.new("TextButton", {
				Name = "Empty" .. slot,
				Text = "",
				AutoButtonColor = false,
				Size = UDim2.fromOffset(self.cardW, self.cardH),
				LayoutOrder = slot,
				BackgroundColor3 = TC.field,
				BackgroundTransparency = 0,
				ZIndex = 7,
				corner = Theme.corner.card,
				stroke = { color = if selected then TC.accent else TC.outline, thickness = Theme.stroke.card },
				textStroke = false,
			}, self.slotsFrame)
			Kit.new("Frame", {
				Name = "Inner",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(1, -8, 1, -8),
				ZIndex = 7,
				corner = Theme.corner.card - 3,
				stroke = { color = TC.fieldStroke, thickness = Theme.stroke.field },
			}, empty)
			Kit.text({ text = "+", font = "title", size = math.floor(self.cardW * 0.4), color = TC.fieldStroke, Size = UDim2.new(1, 0, 0.7, 0), ZIndex = 8 }, empty)
			Kit.text({ text = KT.teamEmpty, size = 14, color = TC.textDim, Position = UDim2.fromScale(0, 0.62), Size = UDim2.new(1, 0, 0.25, 0), ZIndex = 8 }, empty)
			empty.Activated:Connect(onClick)
		end
	end
end

function Lobby:_nextVictoryAnimation()
	local list = BattleConfig.victoryAnimations
	if self.state.busy or type(list) ~= "table" or #list == 0 then
		return
	end
	local index = 0
	for i, def in list do
		if def.id == self.state.victoryAnimation then
			index = i
		end
	end
	local nextDef = list[index % #list + 1]
	self.ctx.onVictoryAnimation(nextDef.id)
end

---------------------------------------------------------------------------
-- Inhalt je Reiter
---------------------------------------------------------------------------

local function heading(parent: Instance, text: string, size: number, order: number?): TextLabel
	return Kit.text({
		Name = "Heading",
		text = text,
		font = "title",
		size = size,
		align = "Left",
		Size = UDim2.new(1, 0, 0, size + 2),
		LayoutOrder = order or 0,
		ZIndex = 6,
	}, parent)
end

local function infoText(parent: Instance, text: string, size: number, height: number, order: number): TextLabel
	return Kit.text({
		Name = "Info",
		text = text,
		size = size,
		color = TC.textDim,
		align = "Left",
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Size = UDim2.new(1, 0, 0, height),
		LayoutOrder = order,
		ZIndex = 6,
	}, parent)
end

--- Rangkampf: Raster DEINE DINOS (Karten werden je uid wiederverwendet).
function Lobby:_renderGrid()
	local pick = self.pick
	local content = self.content
	local grid = content:FindFirstChild("Grid") :: ScrollingFrame?
	local cw, ch = pick(KL.gridCardWidth, KL.gridCardWidthCompact), pick(KL.gridCardHeight, KL.gridCardHeightCompact)
	if grid == nil then
		Kit.clear(content)
		self.gridCards = {}
		self.gridKey = ""
		heading(content, KT.yourDinos, pick(KL.headingSize, KL.headingSizeCompact))
		local top = pick(KL.headingSize, KL.headingSizeCompact) + 4
		local made: ScrollingFrame = Kit.new("ScrollingFrame", {
			Name = "Grid",
			Position = UDim2.fromOffset(0, top),
			Size = UDim2.new(1, 0, 1, -top),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 6,
			ScrollBarImageColor3 = TC.fieldStroke,
			BorderSizePixel = 0,
			ZIndex = 6,
			grid = { cell = Vector2.new(cw, ch), gap = pick(KL.gap, KL.gapCompact) },
			pad = { l = 4, r = 10, t = 4, b = 4 },
		}, content)
		grid = made
	end
	local list: ScrollingFrame = grid :: ScrollingFrame
	local inventory = self.state.inventory
	local inTeam: { [string]: boolean } = {}
	for _, entry in self.state.team do
		if type(entry) == "table" and type(entry.uid) == "string" then
			inTeam[entry.uid] = true
		end
	end
	local keyParts = {}
	for _, dino in inventory do
		if type(dino) == "table" and dino.inTrade ~= true then
			table.insert(keyParts, `{dino.uid}:{dino.level}`)
		end
	end
	local key = table.concat(keyParts, ",")
	if key ~= self.gridKey then
		self.gridKey = key
		for _, card in self.gridCards do
			card.destroy()
		end
		self.gridCards = {}
		local empty = list:FindFirstChild("Empty")
		if empty then
			empty:Destroy()
		end
		local order = 0
		for _, dino in inventory do
			if type(dino) == "table" and type(dino.uid) == "string" and dino.inTrade ~= true then
				order += 1
				local uid = dino.uid
				self.gridCards[uid] = Kit.card({
					parent = list,
					layoutOrder = order,
					size = Vector2.new(cw, ch),
					onClick = function()
						self:_pickDino(uid)
					end,
					item = {
						uid = uid,
						dinoId = dino.dinoId,
						name = dino.name,
						rarity = dino.rarity,
						variant = dino.variant,
						level = dino.level,
					},
				})
			end
		end
		if order == 0 then
			Kit.text({ Name = "Empty", text = KT.noDinos, size = 16, color = TC.textDim, TextWrapped = true, ZIndex = 7 }, list)
		end
	end
	for uid, card in self.gridCards do
		card.setEquipped(inTeam[uid] == true)
	end
end

--- Breite der Inhaltsfläche in virtuellen Pixeln (aus der Tafelgrösse, wie Kit.panel sie rechnet).
function Lobby:_contentWidth(): number
	local pick = self.pick
	local size = self.panel.size()
	local pad = if self.compact then Theme.spacing.s else Theme.spacing.m
	local gap = pick(KL.gap, KL.gapCompact)
	local areaW = size.X - 2 * pad - 4 - (pick(KL.tabWidth, KL.tabWidthCompact) + 12) - gap
	if self.compact then
		return areaW - (3 * self.cardW + 2 * gap) - gap - 2
	end
	return areaW
end

--- Trainer: Zeitalter-Knöpfe, 4 Kämpfe.
function Lobby:_renderTrainer(blocked: boolean)
	local pick = self.pick
	local content = self.content
	Kit.clear(content)
	self.gridCards = {}
	self.gridKey = ""
	local age = self:_trainerAge()
	local chipH = pick(KL.ageChipHeight, KL.ageChipHeightCompact)
	local ages: Frame = Kit.new("Frame", {
		Name = "Ages",
		Size = UDim2.new(1, 0, 0, chipH + 4),
		ZIndex = 6,
		list = { dir = "H", gap = pick(8, 4) },
	}, content)
	local order = WorldLock.Eggs.ageOrder
	local chipGap = pick(8, 4)
	local chipW = math.floor((self:_contentWidth() + chipGap) / #order) - chipGap
	for index, id in order do
		local open = WorldLock.isAgeOpen(id)
		local active = id == age
		Kit.button({
			name = "Age_" .. id,
			text = if open then WorldLock.ageName(id) else "🔒 " .. WorldLock.ageName(id),
			color = if active then "amber" elseif open then "info" else "inactive",
			size = Vector2.new(chipW, chipH),
			textSize = pick(16, 12),
			parent = ages,
			layoutOrder = index,
			onClick = function()
				if not active then
					self.state.trainerAge = id
					self:render()
				end
			end,
		})
	end
	local rows: Frame = Kit.new("Frame", {
		Name = "Rows",
		Position = UDim2.fromOffset(0, chipH + pick(10, 6)),
		Size = UDim2.new(1, 0, 1, -(chipH + pick(10, 6))),
		ZIndex = 6,
		list = { dir = "V", gap = pick(6, 4) },
	}, content)
	if not WorldLock.isAgeOpen(age) then
		infoText(rows, WorldLock.lockedLong(age), pick(16, 12), 60, 1)
		return
	end
	for step = 1, WorldLock.Eggs.BOSS_STEP do
		self:_trainerRow(rows, age, step, not blocked)
	end
end

function Lobby:_trainerRow(list: Instance, age: string, step: number, canFight: boolean)
	local pick = self.pick
	local compact = self.compact
	local done = WorldLock.step(age) >= step
	local isNext = WorldLock.nextFight(age) == step
	local isBoss = step >= WorldLock.Eggs.BOSS_STEP
	local fight = WorldLock.fight(age, step)
	local h = pick(KL.trainerRowHeight, KL.trainerRowHeightCompact)
	local row: Frame = Kit.new("Frame", {
		Name = "Fight_" .. step,
		Size = UDim2.new(1, -4, 0, h),
		LayoutOrder = step,
		BackgroundColor3 = if isBoss then Color3.fromHex("#5A2328") else TC.field, -- 12.12.2026 Boss dunkelrot statt lila (max. 4 Farben)
		BackgroundTransparency = 0,
		ZIndex = 6,
		corner = Theme.corner.field,
		stroke = {
			color = if isNext then TC.accent elseif done then TC.check else TC.outline,
			thickness = if isNext then Theme.stroke.button else Theme.stroke.field,
		},
	}, list)
	local iconSize = h - pick(12, 8)
	local icon: Frame = Kit.new("Frame", {
		Name = "Icon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 6, 0.5, 0),
		Size = UDim2.fromOffset(iconSize, iconSize),
		BackgroundColor3 = TC.white,
		BackgroundTransparency = 0,
		ZIndex = 7,
		corner = Theme.corner.round,
		stroke = { color = TC.outline, thickness = 2 },
		gradient = if isBoss then Theme.buttons.deny else Theme.buttons.amber, -- 12.12.2026 vorher robux (lila)
	}, row)
	Kit.text({ text = if isBoss then "👑" else tostring(step), font = "title", size = math.floor(iconSize * 0.55), Size = UDim2.fromScale(1, 1), ZIndex = 8 }, icon)
	local textX = iconSize + 14
	local buttonW = pick(KL.fightButtonWidth, KL.fightButtonWidthCompact)
	local label = if type(fight) == "table" and type(fight.name) == "string"
		then (if isBoss then `{KT.boss} · {fight.name}` else `{string.format(KT.trainerStep, step)} · {fight.name}`)
		else WorldLock.fightLabel(age, step, true)
	Kit.text({
		Name = "Title",
		text = label,
		font = "title",
		size = pick(17, 13),
		color = if isBoss then TC.accent elseif done or isNext then TC.text else TC.textDim,
		align = "Left",
		Position = UDim2.fromOffset(textX, if compact then 0 else 4),
		Size = UDim2.new(1, -textX - buttonW - 12, if compact then 1 else 0.5, if compact then 0 else -4),
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 7,
	}, row)
	if not compact then
		-- Team-Vorschau (Seltenheitsfarbe) und Belohnung
		local parts = {}
		local members = if type(fight) == "table" and type(fight.team) == "table" then fight.team else {}
		for _, dino in members do
			local name = Util.dinoName(dino.dinoId)
			table.insert(parts, if dino.level ~= nil then `{name} {dino.level}` else name)
		end
		local reward = if type(fight) == "table" and type(fight.reward) == "table" then fight.reward else nil
		-- 11.12.2026: Belohnung mit den Bildern aus Config/UiIcons (Münzen, Knochen) statt Emoji
		local rewardParts = {}
		if reward ~= nil then
			if (tonumber(reward.coins) or 0) > 0 then
				table.insert(rewardParts, { "coins", tonumber(reward.coins) or 0, TC.coins })
			end
			if (tonumber(reward.fossils) or 0) > 0 then
				table.insert(rewardParts, { "currency", tonumber(reward.fossils) or 0, TC.fossils })
			end
		end
		Kit.text({
			Name = "Team",
			text = if #parts > 0 then table.concat(parts, " · ") else T.trainerTeamUnknown,
			size = 13,
			color = TC.textDim,
			align = "Left",
			Position = UDim2.new(0, textX, 0.5, 0),
			Size = UDim2.new(1, -textX - buttonW - 140, 0.5, -4),
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 7,
		}, row)
		local rewardBox: Frame = Kit.new("Frame", {
			Name = "Reward",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -buttonW - 16, 0.5, 0),
			Size = UDim2.new(0, 150, 0.5, -4),
			BackgroundTransparency = 1,
			ZIndex = 7,
		}, row)
		Kit.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 4),
		}, rewardBox)
		for index, part in rewardParts do
			Kit.icon(part[1], 18, rewardBox, { LayoutOrder = index * 2 - 1, ZIndex = 7 })
			Kit.text({
				Name = "Value" .. index,
				text = Kit.abbreviate(part[2]),
				font = "number",
				size = 14,
				color = part[3],
				align = "Left",
				Size = UDim2.new(0, 44, 1, 0),
				LayoutOrder = index * 2,
				ZIndex = 7,
			}, rewardBox)
		end
	end
	if isNext then
		Kit.button({
			name = "Fight",
			text = KT.trainerFight,
			color = if canFight then "confirm" else "inactive",
			size = Vector2.new(buttonW, h - pick(12, 6)),
			textSize = pick(18, 13),
			anchor = Vector2.new(1, 0.5),
			position = UDim2.new(1, -6, 0.5, 0),
			parent = row,
			zIndex = 8,
			onClick = function()
				if canFight and not self.state.busy then
					self.ctx.onStartTrainer(age, step)
				end
			end,
		})
	else
		Kit.text({
			Name = "State",
			text = if done then "✔ " .. T.trainerDone else "🔒 " .. T.trainerLocked,
			font = "title",
			size = pick(15, 12),
			color = if done then TC.check else TC.textDim,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -6, 0.5, 0),
			Size = UDim2.new(0, buttonW, 1, 0),
			ZIndex = 7,
		}, row)
	end
end

--- Freunde: Spieler auf dem Server.
function Lobby:_renderFriendly(canChallenge: boolean)
	local pick = self.pick
	local content = self.content
	Kit.clear(content)
	self.gridCards = {}
	self.gridKey = ""
	local stack: Frame = Kit.new("Frame", { Name = "Stack", Size = UDim2.fromScale(1, 1), ZIndex = 6, list = { dir = "V", gap = 6 } }, content)
	infoText(stack, T.friendInfo, pick(15, 12), pick(40, 30), 1)
	local invite = self.state.outgoingInvite
	if invite ~= nil then
		self.timerLabels.invite = Kit.text({
			Name = "Waiting",
			text = "",
			font = "title",
			size = pick(20, 14),
			color = TC.accent,
			align = "Left",
			Size = UDim2.new(1, 0, 0, pick(28, 20)),
			LayoutOrder = 2,
			ZIndex = 6,
		}, stack)
		return
	end
	local list: ScrollingFrame = Kit.new("ScrollingFrame", {
		Name = "Players",
		Size = UDim2.new(1, 0, 1, -pick(46, 36)),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		BorderSizePixel = 0,
		LayoutOrder = 3,
		ZIndex = 6,
		list = { dir = "V", gap = 6 },
		pad = { r = 10 },
	}, stack)
	local others = {}
	for _, player in Players:GetPlayers() do
		if player ~= LocalPlayer then
			table.insert(others, player)
		end
	end
	table.sort(others, function(a: Player, b: Player): boolean
		return a.DisplayName:lower() < b.DisplayName:lower()
	end)
	if #others == 0 then
		infoText(list, T.friendNoPlayers, pick(16, 12), 40, 1)
	end
	for index, player in others do
		local h = pick(48, 36)
		local row: Frame = Kit.new("Frame", {
			Name = "Player",
			Size = UDim2.new(1, -4, 0, h),
			LayoutOrder = index,
			BackgroundColor3 = TC.field,
			BackgroundTransparency = 0,
			ZIndex = 7,
			corner = Theme.corner.field,
			stroke = { color = TC.outline, thickness = Theme.stroke.field },
		}, list)
		Kit.text({
			text = player.DisplayName,
			font = "title",
			size = pick(17, 13),
			align = "Left",
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -170, 1, 0),
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 8,
		}, row)
		local userId = player.UserId
		Kit.button({
			name = "Challenge",
			text = KT.friendChallenge,
			color = if canChallenge then "info" else "inactive",
			size = Vector2.new(pick(150, 116), h - 8),
			textSize = pick(16, 12),
			anchor = Vector2.new(1, 0.5),
			position = UDim2.new(1, -5, 0.5, 0),
			parent = row,
			zIndex = 9,
			onClick = function()
				if canChallenge and not self.state.busy then
					self.ctx.onInvite(userId)
				end
			end,
		})
	end
end

--- Boss-Raid: Infos, Warteraum.
function Lobby:_renderRaid(inRaid: boolean)
	local pick = self.pick
	local content = self.content
	Kit.clear(content)
	self.gridCards = {}
	self.gridKey = ""
	local stack: Frame = Kit.new("Frame", { Name = "Stack", Size = UDim2.fromScale(1, 1), ZIndex = 6, list = { dir = "V", gap = 6 } }, content)
	local raidConfig = BattleConfig.bossRaid
	local bossNames = {}
	for _, boss in raidConfig.bosses do
		table.insert(bossNames, boss.displayName)
	end
	infoText(stack, string.format(T.raidInfo, raidConfig.minPlayers, raidConfig.maxPlayers), pick(16, 12), pick(24, 18), 1)
	infoText(stack, string.format(T.raidBosses, table.concat(bossNames, ", ")), pick(14, 11), pick(40, 30), 2)
	if not inRaid then
		return
	end
	local raid = self.state.raid
	local members: Frame = Kit.new("Frame", {
		Name = "Members",
		Size = UDim2.new(1, 0, 0, pick(40, 30)),
		LayoutOrder = 3,
		ZIndex = 6,
		list = { dir = "H", gap = 6, va = "Center" },
	}, stack)
	if raid ~= nil and type(raid.players) == "table" then
		for index, member in raid.players do
			local chip: Frame = Kit.new("Frame", {
				Size = UDim2.fromOffset(0, pick(34, 26)),
				AutomaticSize = Enum.AutomaticSize.X,
				LayoutOrder = index,
				BackgroundColor3 = TC.field,
				BackgroundTransparency = 0,
				ZIndex = 7,
				corner = Theme.corner.round,
				stroke = { color = TC.outline, thickness = 2 },
				pad = { l = 12, r = 12 },
			}, members)
			Kit.text({ text = tostring(member.name), size = pick(15, 12), Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 8 }, chip)
		end
	end
	self.timerLabels.raid = Kit.text({
		Name = "Timer",
		text = "",
		font = "title",
		size = pick(20, 14),
		color = TC.accent,
		align = "Left",
		Size = UDim2.new(1, 0, 0, pick(28, 20)),
		LayoutOrder = 4,
		ZIndex = 6,
	}, stack)
end

--- Fuss-Knopf je Reiter (Text, Farbe, an/aus).
function Lobby:_renderMain(mode: string, waitingElsewhere: boolean, searchingThis: boolean, inRaid: boolean)
	local state = self.state
	local button = self.mainButton
	local visible = true
	local text, color, enabled = KT.searchButton, "confirm", true
	self.mainAction = nil :: any
	if mode == TRAINER_MODE then
		-- 12.12.2026 (Wunsch des Nutzers): kein zweiter "Kämpfen"-Knopf unten, die Kampf-Karte rechts hat ihn schon
		visible = false
		local age = self:_trainerAge()
		local step = if WorldLock.isAgeOpen(age) then WorldLock.nextFight(age) else nil
		if step ~= nil then
			local fight = WorldLock.fight(age, step)
			local name = if type(fight) == "table" and type(fight.name) == "string" then fight.name else WorldLock.fightLabel(age, step, false)
			text = string.format(KT.trainerFooter, name)
			enabled = state.teamOk and not waitingElsewhere
			self.mainAction = function()
				self.ctx.onStartTrainer(age, step)
			end
		else
			text, color, enabled = (if WorldLock.isAgeOpen(age) then KT.trainerAllDone else KT.trainerLockedAge), "inactive", false
		end
	elseif mode == "Ranked1v1" then
		if searchingThis then
			text, color = KT.searchCancel, "deny"
			self.mainAction = function()
				self.ctx.onLeave()
			end
		else
			enabled = state.teamOk and not waitingElsewhere
			self.mainAction = function()
				self.ctx.onJoin("Ranked1v1")
			end
		end
	elseif mode == "Friendly" then
		if state.outgoingInvite ~= nil then
			text, color = KT.friendCancel, "deny"
			self.mainAction = function()
				self.ctx.onCancelInvite()
			end
		else
			visible = false
		end
	elseif mode == "BossRaid" then
		if inRaid then
			text, color = KT.raidLeave, "deny"
			self.mainAction = function()
				self.ctx.onLeave()
			end
		else
			text = KT.raidJoin
			enabled = state.teamOk and not waitingElsewhere
			self.mainAction = function()
				self.ctx.onJoin("BossRaid")
			end
		end
	end
	button.button.Visible = visible
	button.setText(text)
	local width = math.clamp((utf8.len(text) or #text) * KL.footerCharWidth + 56, KL.footerButtonWidth, KL.footerButtonMaxWidth)
	button.button.Size = UDim2.fromOffset(width, Theme.sizes.buttonHeight)
	button.setColor(color)
	button.setEnabled(enabled and not state.busy)
end

function Lobby:_mainAction()
	if self.state.busy then
		return
	end
	local action = self.mainAction
	if action ~= nil then
		action()
	end
end

function Lobby:render()
	local state = self.state
	local mode = state.mode
	self.timerLabels = {}
	self.tabs.select(mode)

	local searchingThis = state.searching and (state.searchMode == nil or state.searchMode == mode)
	local inRaid = (state.raid ~= nil and state.raid.joined) or (state.searching and state.searchMode == "BossRaid")
	local waitingElsewhere = (state.searching and not searchingThis)
		or (state.raid ~= nil and state.raid.joined and mode ~= "BossRaid")
		or (state.outgoingInvite ~= nil and mode ~= "Friendly")

	self:_renderTeam()
	if self.victoryButton ~= nil then
		local name = "?"
		for _, def in BattleConfig.victoryAnimations do
			if def.id == (state.victoryAnimation or BattleConfig.defaultVictoryAnimationId) then
				name = def.displayName
			end
		end
		self.victoryButton.setText(name)
	end
	if self.teamHint ~= nil then
		self.teamHint.Text = if self.pickSlot ~= nil then KT.teamHint elseif state.teamOk then T.teamReady else (state.teamMessage or KT.teamHint)
		self.teamHint.TextColor3 = if self.pickSlot ~= nil then TC.accent elseif state.teamOk then TC.check else TC.textDim
	end
	self.autoButton.setEnabled(not state.busy)

	if mode == TRAINER_MODE then
		self:_renderTrainer(state.searching or (state.raid ~= nil and state.raid.joined) or state.outgoingInvite ~= nil)
		local age = self:_trainerAge()
		self.panel.setInfo(if WorldLock.isAgeOpen(age) then string.format(KT.trainerProgress, WorldLock.step(age)) else "")
	elseif mode == "Ranked1v1" then
		self:_renderGrid()
		self.panel.setInfo("")
	elseif mode == "Friendly" then
		self:_renderFriendly(state.teamOk and not waitingElsewhere)
		self.panel.setInfo("")
	else
		self:_renderRaid(inRaid)
		self.panel.setInfo("")
	end
	-- Nach dem Wechsel weg vom Rangkampf ein neues Raster beim Zurückkommen
	if mode ~= "Ranked1v1" then
		self.gridKey = ""
	end
	self:_renderMain(mode, waitingElsewhere, searchingThis, inRaid)
	self:setMessage(state.message, state.messageColor)

	-- Ladebildschirm während der 1v1-Suche (Fenster solange versteckt)
	local showSearch = self.shown and state.searching and (state.searchMode == nil or state.searchMode == "Ranked1v1")
	if showSearch then
		self.panel.holder.Visible = false
		self.overlay.BackgroundTransparency = 1
		self.search.show(state.searchSince or Rules.now())
	else
		self.search.hide()
		self.overlay.BackgroundTransparency = Theme.anim.dimTransparency
		if self.shown and self.panel.isOpen() then
			self.panel.holder.Visible = true
		end
	end
	self:update(Rules.now())
end

--- Zeiten in den Warte-Anzeigen (mehrmals pro Sekunde).
function Lobby:update(now: number)
	local state = self.state
	self.search.update(now)
	local inviteLabel = self.timerLabels.invite
	local invite = state.outgoingInvite
	if inviteLabel ~= nil and invite ~= nil then
		local left = math.max((invite.expiresAt or now) - now, 0)
		inviteLabel.Text = string.format(T.friendWaiting, invite.toName or "?", Util.formatTime(left))
	end
	local raidLabel = self.timerLabels.raid
	if raidLabel ~= nil then
		local raid = state.raid
		if raid ~= nil and raid.joined then
			local count = if type(raid.players) == "table" then #raid.players else 0
			if raid.startsAt ~= nil then
				raidLabel.Text = string.format(T.raidStartsIn, Util.formatTime(math.max(raid.startsAt - now, 0)), count, raid.maxPlayers or 0)
			else
				raidLabel.Text = string.format(T.raidWaitingFor, count, raid.maxPlayers or 0, raid.minPlayers or 0)
			end
		else
			raidLabel.Text = string.format(T.raidWaiting, Util.formatTime(now - (state.searchSince or now)))
		end
	end
end

function Lobby:destroy()
	for _, connection in self.connections do
		if typeof(connection) == "RBXScriptConnection" then
			connection:Disconnect()
		elseif type(connection) == "function" then
			connection()
		end
	end
	self.search.destroy()
	self.panel.destroy()
	self.overlay:Destroy()
end

return Lobby
