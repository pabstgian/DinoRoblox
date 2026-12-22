--!strict
--[[
	BattleUIController/Lobby.luau – Fenster "KAMPF" (P2-UI Kampf 09.12.2026: neu im Stil "Sonniges Urzeittal",
	UIStyle/Kit, Familie progress = rot; Masse und Texte Settings.kampf.lobby/texts; Nachbau
	tools/uiview/neu/screens_kampf.py).

	Aufbau: Kit.panel "KAMPF" im Kit-Band "battle" (eigene Abdunkelung, damit Verstecken für die Suche kein
	Schliessen auslöst). Links drei grosse Modus-Karten (Trainer, Rangkampf, Freunde). Rechts DEIN TEAM: drei
	grosse Plätze (Kit-Karten), "Beste wählen" und Siegesanimation. Darüber oder darunter (Handy: daneben) der Inhalt des Reiters:
	- Rangkampf: DEINE DINOS als Karten-Raster. Tippe einen Team-Platz, dann einen Dino (Server prüft: SetTeam).
	  Fuss-Knopf GEGNER SUCHEN -> Ladebildschirm (Flow.search) bis zum Kampf oder Abbrechen.
	- Trainer: Zeitleiste pro Zeitalter mit vier R15-Porträts (Trainer 1–3, Boss) mit Team-Vorschau und Belohnung. Kämpfen
	  darf man gegen den nächsten Gegner und alle bereits besiegten Gegner.
	- Freunde: Spieler auf dem Server mit "Herausfordern"; offene Herausforderung mit Zeit und ZURÜCKZIEHEN.
	- Boss-Raid: seit 22.12.2026 nicht mehr hier (Wunsch des Nutzers), setMode("BossRaid") öffnet das eigene Raid-Fenster.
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
local TrainerRig = require(script.Parent:WaitForChild("TrainerRig") :: ModuleScript) :: any
local Rivals = require(script.Parent:WaitForChild("Rivals") :: ModuleScript) :: any
local Flow = require(script.Parent:WaitForChild("Flow") :: ModuleScript)
-- 20.12.2026: eigener Rang im 1 gegen 1 (Attribut "RankPoints" vom BattleService)
local LeaderboardsConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Leaderboards") :: ModuleScript) :: any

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
local MODE_ORDER = { TRAINER_MODE, "Ranked1v1", "Friendly" }
--- Modus-Karten links: Name, Farbe (Theme-Familie) und Bild je Modus.
local MODES: { [string]: { text: string, family: string, icon: string } } = {
	Trainer = { text = KT.tabTrainer, family = "blue", icon = "battle" },
	Ranked1v1 = { text = KT.tabRanked, family = "progress", icon = "trophy" },
	Friendly = { text = KT.tabFriendly, family = "social", icon = "friend" },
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
		name = "Battle",
		title = KT.title,
		icon = "battle",
		family = "progress",
		-- 15.12.2026 (Wunsch des Nutzers, Handy): breiter und enger am Rand, damit alles grösser wird
		size = Vector2.new(pick(KL.width, KL.widthCompact), KL.height),
		margin = if compact then KL.marginCompact else nil,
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
	local body = Kit.new("Frame", { Name = "LobbyContent", ZIndex = 5 }, panel.body)

	-- Modus-Karten links
	self:_buildModes(body)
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

	-- Feste Grösse der Teamkarten berücksichtigen. Auf schmalen Handys steht das Team
	-- unter der Route. Bei wenig Höhe bleiben die beiden Bereiche nebeneinander.
	local fit = Kit.new("UIScale", {}, body)
	local function layout(size: Vector2)
		local rect = panel.body.Size
		local w, h = size.X + rect.X.Offset, size.Y + rect.Y.Offset
		local stacked = compact and h >= 370 and w < 790
		local minW = if stacked then 524 elseif compact then 790 else 834
		local minH = if stacked then 395 elseif compact then 200 else 440
		local scale = math.min(1, w / minW, h / minH)
		fit.Scale = scale
		w, h = math.floor(w / scale), math.floor(h / scale)
		body.Size = UDim2.fromOffset(w, h)
		self:_layoutModes(tabsWidth, h, gap)
		local areaW = w - tabsWidth - gap
		local trainer = self.state.mode == TRAINER_MODE
		local beside = compact and not stacked
		local teamH = headingSize + 4 + cardH + (if stacked then gap + 34 else 0)
		local left = if beside then teamWidth + gap + 2 else 0
		local top = if beside then 0 else teamH + gap
		local available = h - KL.messageHeight
		team.Position = UDim2.fromOffset(if stacked then (areaW - teamWidth) / 2 else 0,
			if trainer and not beside then available - teamH else 0)
		content.Position = UDim2.fromOffset(left, if trainer then 0 else top)
		content.Size = UDim2.fromOffset(areaW - left, available - top)
	end
	self.layout = layout
	panel.onResize(function(size: Vector2)
		layout(size)
		if self.shown then self:render() end
	end)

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
		if self:isVisible() then
			task.defer(function()
				if self.state.mode == "Friendly" then
					self:render()
				else
					self:_renderModes(self.state.mode)
				end
			end)
		end
	end
	table.insert(self.connections, Players.PlayerAdded:Connect(friendsChanged))
	table.insert(self.connections, Players.PlayerRemoving:Connect(friendsChanged))
	return self
end

---------------------------------------------------------------------------
-- Modus-Karten (22.12.2026, Wunsch des Nutzers: man soll sofort sehen, dass es Rangkampf und Freunde gibt)
---------------------------------------------------------------------------

local function fitLabel(parent: Instance, name: string, cap: number, z: number): TextLabel
	local label = Kit.text({ Name = name, text = "", font = "title", size = cap, TextScaled = true, TextWrapped = false, ZIndex = z }, parent)
	Kit.new("UITextSizeConstraint", { MinTextSize = 7, MaxTextSize = cap }, label)
	return label
end

--- Drei bunte Karten: grosses Bild, grosser Name, kurze Zeile. Die gewählte hat einen goldenen Rahmen und einen Pfeil
--- zum Inhalt; über die anderen läuft ab und zu ein Glanz.
function Lobby:_buildModes(body: Instance)
	self.modeCards = {} :: { [string]: any }
	for index, key in MODE_ORDER do
		local def = MODES[key]
		local pair = Theme.families[def.family]
		local card: TextButton = Kit.new("TextButton", {
			Name = "Mode_" .. key,
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = TC.white,
			BackgroundTransparency = 0,
			ZIndex = 6,
			corner = Theme.corner.panel,
			stroke = { color = TC.outline, thickness = 3 },
			gradient = pair,
			textStroke = false,
		}, body)
		local face: Frame = Kit.new("Frame", {
			Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 6,
		}, card)
		local rays = Kit.rays(face, false, 6, pair.top:Lerp(TC.white, 0.6), 0)
		rays.AnchorPoint = Vector2.new(0.5, 0.5)
		local icon = Kit.icon(def.icon, 60, face, { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 8 })
		local name = fitLabel(face, "ModeName", 27, 9)
		name.Text = def.text
		local pill: Frame = Kit.new("Frame", {
			Name = "Info", AnchorPoint = Vector2.new(0.5, 1), BackgroundColor3 = TC.outline, BackgroundTransparency = 0.35, ZIndex = 8, corner = Theme.corner.round,
		}, face)
		local info = fitLabel(pill, "Text", 17, 9)
		info.Position, info.Size = UDim2.new(0, 5, 0.06, 0), UDim2.new(1, -10, 0.88, 0)
		local rim: Frame = Kit.new("Frame", {
			Name = "Selected", Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), BackgroundTransparency = 1, ZIndex = 11, Visible = false,
			corner = Theme.corner.panel - 3, stroke = { color = TC.accent, thickness = 4 },
		}, card)
		local sweep = Kit.fx.sweep(card, Theme.corner.panel, 10)
		Kit.fx.interactive(card, nil, sweep)
		local nextSweep = 0
		Kit.fx.animate(card, function(now: number)
			icon.Rotation = 4 * math.sin(now * 2 + index)
			if nextSweep == 0 then
				nextSweep = now + 0.6 + index * 0.35
			elseif now >= nextSweep then
				nextSweep = now + 4.2
				if key ~= self.state.mode then
					sweep(0.9)
				end
			end
		end)
		card.Activated:Connect(function()
			if key ~= self.state.mode then
				self:setMode(key)
			end
		end)
		self.modeCards[key] = { card = card, rays = rays, icon = icon, name = name, pill = pill, info = info, rim = rim }
	end
end

--- Karten füllen die ganze Höhe. Hoch: Bild oben, Text darunter. Flach (Handy): Bild links, Text rechts.
function Lobby:_layoutModes(width: number, height: number, gap: number)
	local cardW = width - 10
	local cardH = math.floor((height - 2 * gap - 4) / #MODE_ORDER)
	local tall = cardH >= 96
	for index, key in MODE_ORDER do
		local c = self.modeCards[key]
		c.card.Position = UDim2.fromOffset(2, 2 + (index - 1) * (cardH + gap))
		c.card.Size = UDim2.fromOffset(cardW, cardH)
		local size = if tall then math.min(math.floor(cardH * 0.52), 84) else math.min(cardH - 14, 46)
		local iconAt = if tall then UDim2.new(0.5, 0, 0, 5 + size / 2) else UDim2.new(0, 6 + size / 2, 0.5, 0)
		c.icon.Size, c.icon.Position = UDim2.fromOffset(size, size), iconAt
		c.rays.Position = iconAt
		local textX = if tall then 6 else size + 7
		local nameH = if tall then 30 else math.floor(cardH * 0.44)
		local pillH = if tall then 26 else math.floor(cardH * 0.32)
		local bottom = if tall then 8 else math.floor(cardH * 0.11)
		c.name.Position = UDim2.new(0, textX, 1, -bottom - pillH - nameH - 2)
		c.name.Size = UDim2.new(1, -textX - (if tall then 6 else 4), 0, nameH)
		c.pill.Position = UDim2.new(0.5, (textX - 6) / 2, 1, -bottom)
		c.pill.Size = UDim2.new(1, -textX - (if tall then 14 else 6), 0, pillH)
	end
end

function Lobby:_renderModes(mode: string)
	for key, c in self.modeCards do
		local on = key == mode
		c.rim.Visible = on
	end
	local age = WorldLock.highestOpenAge()
	local done, steps = WorldLock.step(age), WorldLock.Eggs.BOSS_STEP
	self.modeCards[TRAINER_MODE].info.Text = if done >= steps then KT.cardTrainerDone else string.format(KT.cardTrainer, done, steps)
	local points = math.max(math.floor(tonumber(LocalPlayer:GetAttribute("RankPoints")) or 0), 0)
	local tier = LeaderboardsConfig.tierOf(points)
	local ranked = self.modeCards.Ranked1v1
	ranked.info.Text = string.format(KT.cardRanked, tier.name, LeaderboardsConfig.groupDigits(points))
	ranked.info.TextColor3 = tier.color:Lerp(TC.white, 0.25)
	local others = #Players:GetPlayers() - 1
	self.modeCards.Friendly.info.Text = if others <= 0 then KT.cardFriendsNone elseif others == 1 then KT.cardFriendsOne else string.format(KT.cardFriends, others)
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

--- 15.12.2026: true, wenn das Layout (Handy/PC) nicht mehr zum Bildschirm passt (init.luau baut dann neu).
function Lobby:needsRebuild(): boolean
	return Kit.isCompact() ~= self.compact
end

function Lobby:hide()
	if not self.shown then
		return
	end
	self.shown = false
	-- 15.12.2026 (Wunsch des Nutzers): beim nächsten Öffnen wieder das neueste Zeitalter zeigen
	self.state.trainerAge = nil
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
	if key == "BossRaid" then
		-- Boss-Raid hat sein eigenes Fenster (alte Aufrufe landen dort)
		(require(script.Parent.Parent:WaitForChild("RaidController") :: ModuleScript) :: any).open()
		return
	end
	self.state.mode = key
	self.pickSlot = nil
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
	-- 15.12.2026 (Wunsch des Nutzers): neuestes offenes Zeitalter statt der Welt, in der man steht
	return WorldLock.highestOpenAge()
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
		if type(dino) == "table" and dino.inTrade ~= true and dino.vault == nil then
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
			if type(dino) == "table" and type(dino.uid) == "string" and dino.inTrade ~= true and dino.vault == nil then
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

-- Vorschau und Startknopf beziehen sich auf dasselbe Porträt.
local function line(parent: Instance, name: string, value: string, pos: UDim2, size: UDim2, cap: number, color: Color3): TextLabel
	local label = Kit.text({
		Name = name, text = value, font = "title", size = cap, color = color,
		Position = pos, Size = size, TextScaled = true, TextWrapped = false, ZIndex = 12,
	}, parent)
	Kit.new("UITextSizeConstraint", { MinTextSize = 8, MaxTextSize = cap }, label)
	return label
end

local function preview(parent: Frame, age: string, step: number, small: boolean)
	Kit.clear(parent)
	local fight = WorldLock.fight(age, step) or {}
	local reward = fight.reward or {}
	local trainers = WorldLock.trainers()
	local replay = step <= WorldLock.step(age)
	local coins = if trainers then trainers.rewardCoins(fight) else 0
	if replay and trainers then
		coins = math.floor(coins * trainers.replayRewardShare + 0.5)
	end
	local fossils = if replay then 0 else reward.fossils
	-- 20.12.2026: Belohnungen der Drachenwelt (Config/Dragons, gleiche Faktoren wie der Server)
	local Dragons = require(game:GetService("ReplicatedStorage").Shared.Config.Dragons) :: any
	if Dragons.isActive(Players.LocalPlayer) then
		coins *= Dragons.trainerCoinFactor(age)
		fossils = (tonumber(fossils) or 0) * Dragons.fossilFactor
	end
	local rewards = Kit.new("Frame", {
		Name = "Rewards", Size = UDim2.fromScale(.47, .51), Position = UDim2.fromScale(.51, .01),
		ZIndex = 10, list = { dir = "H", gap = 3, ha = "Right", va = "Center" },
	}, parent)
	for index, item in { { "coins", coins, TC.coins }, { "currency", fossils, TC.fossils } } do
		if (tonumber(item[2]) or 0) > 0 then
			Kit.icon(item[1], if small then 16 else 22, rewards, { LayoutOrder = index * 2, ZIndex = 12 })
			local amount = line(rewards, "Amount", Kit.abbreviate(item[2]), UDim2.new(),
				UDim2.new(0, if small then 43 else 60, 1, 0), if small then 14 else 19, item[3])
			amount.TextXAlignment = Enum.TextXAlignment.Left
			amount.LayoutOrder = index * 2 + 1
		end
	end
	local title = line(parent, "Title", fight.name or WorldLock.fightLabel(age, step, false),
		UDim2.fromScale(.02, .01), UDim2.fromScale(.49, .49), if small then 15 else 20, TC.text)
	title.TextXAlignment = Enum.TextXAlignment.Left
	local roster = {}
	for _, member in fight.team or {} do
		local level = if member.level then " " .. member.level else ""
		table.insert(roster, Util.dinoName(member.dinoId) .. level)
	end
	local summary = if not WorldLock.isAgeOpen(age) then WorldLock.lockedNotice(age)
		elseif #roster > 0 then table.concat(roster, "   ·   ") else T.trainerTeamUnknown
	local team = line(parent, "Team", summary, UDim2.fromScale(.02, .5), UDim2.fromScale(.96, .45),
		if small then 13 else 16, TC.textDim)
	team.TextXAlignment = Enum.TextXAlignment.Left
end

function Lobby:_renderTrainer()
	local content = self.content
	local age = self:_trainerAge()
	local order = WorldLock.Eggs.ageOrder
	local steps = WorldLock.Eggs.BOSS_STEP
	local done = WorldLock.step(age)
	local current = if WorldLock.isAgeOpen(age) then WorldLock.nextFight(age) else nil
	local width, height = content.Size.X.Offset, content.Size.Y.Offset
	local key = { age, tostring(width), tostring(height), tostring(Players.LocalPlayer:GetAttribute("InDrachenwelt")) }
	for _, id in order do
		table.insert(key, if WorldLock.isAgeOpen(id) then tostring(WorldLock.step(id)) else "-")
	end
	-- Nicht bei jeder Team- oder Netzwerkänderung vier R15-Modelle neu klonen.
	local signature = table.concat(key, "/")
	if content:GetAttribute("RouteKey") == signature and content:FindFirstChild("Timeline") then return end
	content:SetAttribute("RouteKey", signature)
	Kit.clear(content)
	self.gridCards = {}
	self.gridKey = ""
	local small = width < 560 or height < 230
	local gap = if small then 7 else 12
	-- 15.12.2026 (Wunsch des Nutzers): Zeitalter-Knöpfe am Handy grösser (vorher 30 hoch, Schrift 13)
	local chipH = if self.compact then 36 elseif small then 30 else 39
	local chipText = if self.compact then 16 elseif small then 13 else 19
	local chipW = math.floor((width + gap) / #order) - gap
	local ages = Kit.new("Frame", {
		Name = "Ages", Size = UDim2.new(1, 0, 0, chipH),
		ZIndex = 6, list = { dir = "H", gap = gap },
	}, content)
	for index, id in order do
		local open = WorldLock.isAgeOpen(id)
		Kit.button({
			name = "Age_" .. id, text = WorldLock.ageName(id),
			icon = if not open then "lock" elseif WorldLock.step(id) >= steps then "check" else nil,
			color = if id == age then "amber" elseif open then "info" else "inactive",
			size = Vector2.new(chipW, chipH), textSize = chipText,
			parent = ages, layoutOrder = index,
			onClick = function()
				self:setTrainerAge(id)
				self:render()
			end,
		})
	end

	local detailH = if small then 44 else 58
	local detail = Kit.new("Frame", {
		Name = "Opponent", BackgroundColor3 = TC.field, corner = Theme.corner.field,
		stroke = { color = TC.outline, thickness = 2 }, ZIndex = 7,
		Position = UDim2.new(0, 1, 1, -detailH), Size = UDim2.new(1, -2, 0, detailH),
	}, content)
	local trackH = height - chipH - detailH
	local track = Kit.new("Frame", {
		Name = "Timeline", Position = UDim2.fromOffset(0, chipH),
		Size = UDim2.new(1, 0, 0, trackH), ZIndex = 6,
	}, content)
	local slot = width / steps
	local captionH = if small then 19 else 26
	local diameter = math.floor(math.min(slot * .71, trackH - captionH - (if small then 17 else 27), 122))
	local mid = math.floor((trackH - captionH) / 2)
	local selected = current or (if done >= steps then steps else 1)
	-- Bei einer Änderung der Fenstergrösse die Auswahl behalten, nach einem Sieg weitergehen.
	local previous = self.trainerSelection
	if previous and previous.age == age and previous.done == done and previous.current == current then
		selected = previous.step
	end
	local rings = {}
	local function selectStep(step: number)
		self.trainerSelection = { age = age, step = step, done = done, current = current }
		for i, ring in rings do ring.Visible = i == step end
		preview(detail, age, step, small)
	end

	for step = 1, steps do
		local fight = WorldLock.fight(age, step) or {}
		local boss = step == steps
		local cleared, active = step <= done, step == current
		local x = (step - .5) / steps
		local tone = if cleared then "confirm" elseif active then "amber" elseif boss then "deny" else "inactive"
		if step > 1 then
			local rail = Kit.new("Frame", {
				Name = "Rail", AnchorPoint = Vector2.new(1, .5), Position = UDim2.new(x, 0, 0, mid),
				Size = UDim2.new(1 / steps, 0, 0, if small then 7 else 12), BackgroundColor3 = TC.white,
				gradient = if done >= step - 1 then Theme.buttons.confirm else Theme.buttons.inactive,
				stroke = { color = TC.outline, thickness = 2 }, ZIndex = 6,
			}, track)
			local arrow = if small then 9 else 14
			for _, sign in { -1, 1 } do
				Kit.new("Frame", {
					Name = "Arrow", AnchorPoint = Vector2.new(.5, .5),
					Position = UDim2.new(.5, 0, .5, sign * arrow * .25), Rotation = -sign * 45,
					Size = UDim2.fromOffset(arrow, if small then 3 else 5),
					BackgroundColor3 = TC.outline, corner = 2, ZIndex = 7,
				}, rail)
			end
		end
		local hit = Kit.new("TextButton", {
			Name = "Fight_" .. step, Text = "", AutoButtonColor = false, textStroke = false,
			Position = UDim2.fromScale((step - 1) / steps, 0), Size = UDim2.fromScale(1 / steps, 1),
			ZIndex = 8,
		}, track)
		local disc = Kit.new("Frame", {
			Name = "Medal", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.new(.5, 0, 0, mid),
			Size = UDim2.fromOffset(diameter, diameter), corner = Theme.corner.round, ZIndex = 9,
			BackgroundColor3 = TC.white, gradient = Theme.buttons[tone],
			stroke = { color = TC.outline, thickness = 3 },
		}, hit)
		rings[step] = Kit.new("Frame", {
			Name = "Selected", Position = UDim2.fromOffset(-4, -4), Size = UDim2.new(1, 8, 1, 8),
			stroke = { color = TC.accent, thickness = if small then 3 else 5 },
			corner = Theme.corner.round, ZIndex = 10,
		}, disc)
		-- 14.12.2026 (Wunsch des Nutzers): gewählter Trainer deutlicher -> weicher Schein aus zwei Ringen.
		local glow = if small then 4 else 7
		for layer, transparency in { .45, .75 } do
			local grow = glow * layer
			Kit.new("Frame", {
				Name = "Glow", Position = UDim2.fromOffset(-grow, -grow), Size = UDim2.new(1, 2 * grow, 1, 2 * grow),
				stroke = { color = TC.accent, thickness = glow, transparency = transparency },
				corner = Theme.corner.round, ZIndex = 10,
			}, rings[step])
		end
		local inset = if small then 4 else 7
		local portrait = Kit.new("Frame", {
			Name = "Portrait", Position = UDim2.fromOffset(inset, inset),
			Size = UDim2.new(1, -2 * inset, 1, -2 * inset), corner = Theme.corner.round,
			BackgroundColor3 = TC.field, stroke = { color = TC.outline, thickness = 2 }, ZIndex = 10,
		}, disc)
		local name = fight.name or WorldLock.fightLabel(age, step, false)
		local short = name:match("%S+$") or name
		local initial = line(portrait, "Initial", short:sub(1, 1), UDim2.new(), UDim2.fromScale(1, 1), 22, TC.text)
		if fight.id and Rivals[fight.id] then
			TrainerRig.portrait(portrait, fight.id)
			local viewport = portrait:FindFirstChildWhichIsA("ViewportFrame")
			if viewport then
				local function loaded()
					if viewport.CurrentCamera then
						initial.Visible = false
						viewport.ImageTransparency = if cleared or active then 0 else .12
					end
				end
				viewport:GetPropertyChangedSignal("CurrentCamera"):Connect(loaded)
				loaded()
			end
		end
		local badgeSize = if small then 19 else 28
		local function badge(side: number, palette: string, w: number)
			return Kit.new("Frame", {
				Name = "Badge", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(side, .83),
				Size = UDim2.fromOffset(w, badgeSize), BackgroundColor3 = TC.white,
				gradient = Theme.buttons[palette], corner = Theme.corner.round,
				stroke = { color = TC.outline, thickness = 2 }, ZIndex = 12,
			}, disc)
		end
		local number = badge(if boss then .26 else .12, if boss then "deny" else tone,
			if boss then badgeSize * 2 else badgeSize)
		line(number, "Step", if boss then "BOSS" else tostring(step), UDim2.new(), UDim2.fromScale(1, 1),
			if small then 12 else 17, TC.text)
		local status = badge(.88, tone, badgeSize)
		Kit.icon(if cleared then "check" elseif active then "battle" else "lock", badgeSize - 4, status,
			{ Position = UDim2.fromOffset(2, 2), ZIndex = 13 })
		line(hit, "Name", short, UDim2.new(0, 2, 0, mid + diameter / 2 + (if small then 4 else 8)),
			UDim2.new(1, -4, 0, captionH), if small then 15 else 22,
			if active then TC.accent elseif cleared then TC.check else TC.text)
		hit.Activated:Connect(function()
			selectStep(step)
			self:render()
		end)
	end
	selectStep(selected)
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

--- Fuss-Knopf je Reiter (Text, Farbe, an/aus).
function Lobby:_renderMain(mode: string, waitingElsewhere: boolean, searchingThis: boolean)
	local state = self.state
	local button = self.mainButton
	local visible = true
	local text, color, enabled = KT.searchButton, "confirm", true
	self.mainAction = nil :: any
	if mode == TRAINER_MODE then
		local age = self:_trainerAge()
		local step = self.trainerSelection.step
		local replay = step <= WorldLock.step(age)
		if not WorldLock.isAgeOpen(age) then
			text, color, enabled = KT.trainerLockedAge, "inactive", false
		elseif not replay and step ~= WorldLock.nextFight(age) then
			text, color, enabled = T.trainerLocked, "inactive", false
		else
			local fight = WorldLock.fight(age, step)
			local name = if type(fight) == "table" and type(fight.name) == "string" then fight.name else WorldLock.fightLabel(age, step, false)
			local short = name:match("%S+$") or name
			text = if replay then KT.trainerReplay .. ": " .. short else string.format(KT.trainerFooter, short)
			enabled = state.teamOk and not waitingElsewhere
			self.mainAction = function()
				self.ctx.onStartTrainer(age, step)
			end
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
	end
	button.button.Visible = visible
	button.setText(text)
	local width = math.clamp((utf8.len(text) or #text) * KL.footerCharWidth + 56, KL.footerButtonWidth, KL.footerButtonMaxWidth)
	button.button.Size = UDim2.fromOffset(math.min(width, self.panel.size().X - 16), Theme.sizes.buttonHeight)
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
	self.layout(self.panel.size())
	self:_renderModes(mode)

	local searchingThis = state.searching and (state.searchMode == nil or state.searchMode == mode)
	local waitingElsewhere = (state.searching and not searchingThis)
		or (state.raid ~= nil and state.raid.joined)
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
		self.teamHint.Text = if self.pickSlot ~= nil then KT.teamHint
			elseif state.teamOk then T.teamReady
			else (state.teamMessage or KT.teamHint)
		self.teamHint.TextColor3 = if self.pickSlot ~= nil then TC.accent elseif state.teamOk then TC.check else TC.textDim
	end
	self.autoButton.setEnabled(not state.busy)

	if mode == TRAINER_MODE then
		self:_renderTrainer()
		local age = self:_trainerAge()
		self.panel.setInfo(if WorldLock.isAgeOpen(age) then string.format(KT.trainerProgress, WorldLock.step(age)) else "")
	elseif mode == "Ranked1v1" then
		self:_renderGrid()
		local points = tonumber(Players.LocalPlayer:GetAttribute("RankPoints")) or 0
		self.panel.setInfo("Your rank: " .. LeaderboardsConfig.formatRank(points))
	else
		self:_renderFriendly(state.teamOk and not waitingElsewhere)
		self.panel.setInfo("")
	end
	-- Nach dem Wechsel weg vom Rangkampf ein neues Raster beim Zurückkommen
	if mode ~= "Ranked1v1" then
		self.gridKey = ""
	end
	self:_renderMain(mode, waitingElsewhere, searchingThis)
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
