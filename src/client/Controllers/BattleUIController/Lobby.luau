--!strict
--[[
	BattleUIController/Lobby.luau – das Fenster "Kampf" (Kampf-Lobby, Agent 26).

	- Modus wählen: Trainer, 1v1, Freundeskampf, Boss-Raid (Reiter; Namen aus Config.Battle.modes).
	- Eier statt Packs 09.12.2026: Reiter "Trainer" (erster Reiter, Standard): die 4 Kämpfe eines Zeitalters
	  (Trainer 1–3, Boss) mit Name und Team aus Config/Trainers.luau (verzögert über UI/WorldLock), Stand aus dem
	  Spieler-Attribut AgeProgress (✔ besiegt, nächster Kampf, 🔒). Nur der nächste Kampf hat "Kämpfen"
	  (ctx.onStartTrainer(age, step) -> Remote Battle.StartTrainer). Zeitalter-Knöpfe oben (gesperrte mit 🔒);
	  Start = Attribut Age, sonst das höchste offene Zeitalter (WorldLock.currentAge). Der Modus "Trainer" muss
	  NICHT in Config.Battle.modes stehen (Name aus Settings.texts.trainerTab).
	- Team-Anzeige: die 3 Dinos des Kampf-Teams (Reihenfolge = Kampf-Reihenfolge) und ob das Team
	  kampfbereit ist. Ist es das nicht, steht der Grund vom Server da (z. B. "Du brauchst
	  mindestens 3 Dinos …") und die Start-Knöpfe sind gesperrt.
	- Warte-Status: Suche mit Zeit, offene Herausforderung mit Restzeit, Raid-Warteraum mit
	  Mitspielern und Countdown.
	- Siegesanimation wählen (Config.Battle.victoryAnimations).

	Dieses Modul zeigt nur an. Alle Anfragen gehen über die Rückruf-Funktionen in ctx an init.luau.
	Aussehen (UI-Stil-Runde 08.12.2026): Fenster und Panels mit dickem dunklem Rand und Verlauf, Titel mit
	Icon, grosses rotes X, Reiter mit Icons (aktiv gelb), Knöpfe im Kit-Stil (Util.button), springt auf.
]]

local Players = game:GetService("Players")

local uiFolder = script.Parent.Parent.Parent:WaitForChild("UI")
local WorldLock = require(uiFolder:WaitForChild("WorldLock") :: ModuleScript) :: any

local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Util = require(script.Parent:WaitForChild("Util") :: ModuleScript)

local BattleShared = Util.loadShared("Battle")
local Rules = BattleShared.Rules
local BattleConfig = Util.Config.Battle

local C = Settings.colors
local T = Settings.texts
local TS = Settings.textSize
local ST = Settings.style

--- Eier statt Packs 09.12.2026: Trainer-Kämpfe (PvE, Fortschritt im Zeitalter) als eigener Reiter.
local TRAINER_MODE = "Trainer"
local MODE_ORDER = { TRAINER_MODE, "Ranked1v1", "Friendly", "BossRaid" }
--- Icon je Modus (Reiter und Überschrift).
local MODE_ICON: { [string]: string } = { Trainer = "trainer", Ranked1v1 = "battle", Friendly = "friend", BossRaid = "raid" }

local function modeTitle(modeKey: string): string
	local icon = Util.icon(MODE_ICON[modeKey] or "")
	local name = if modeKey == TRAINER_MODE then T.trainerTab else Util.modeName(modeKey)
	return if icon ~= "" then `{icon} {name}` else name
end

--- Modus-Schlüssel ("Ranked" -> "Ranked1v1"); "Trainer" auch ohne Eintrag in Config.Battle.modes.
local function resolveMode(modeKey: string): string?
	if modeKey == TRAINER_MODE then
		return TRAINER_MODE
	end
	return BattleConfig.resolveMode(modeKey)
end

local LocalPlayer = Players.LocalPlayer

local Lobby = {}
Lobby.__index = Lobby

--[[
	ctx = {
		onJoin(modeKey), onLeave(), onInvite(userId), onCancelInvite(), onTeamChange(), onAutoTeam(),
		onVictoryAnimation(id), onClose(), onModeChanged(modeKey)?, onStartTrainer(age, step)
	}
]]
function Lobby.new(parent: Instance, ctx: any): any
	local self: any = setmetatable({}, Lobby)
	self.ctx = ctx
	self.bin = Util.newBin()
	self.state = {
		mode = TRAINER_MODE,
		--- Eier statt Packs 09.12.2026: gewähltes Zeitalter im Reiter "Trainer" (nil = WorldLock.currentAge()).
		trainerAge = nil :: string?,
		team = {} :: { any },
		teamOk = false,
		teamMessage = "",
		searching = false,
		searchSince = nil :: number?,
		searchMode = nil :: string?,
		raid = nil :: any,
		outgoingInvite = nil :: any,
		message = nil :: string?,
		messageColor = C.textDim,
		victoryAnimation = nil :: string?,
		busy = false,
	}
	self.timerLabels = {} :: { [string]: TextLabel }

	local overlay: TextButton = Util.create("TextButton", {
		Name = "BattleLobby",
		AutoButtonColor = false,
		Text = "",
		BackgroundColor3 = C.overlay,
		BackgroundTransparency = 0.4,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = parent,
	})
	overlay:SetAttribute("AutoClickSound", false) -- Hintergrund-Fänger: kein Klick-Sound (Fehler-Runde C)
	self.overlay = overlay

	local window = Util.panel({
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.94, 0.92),
		Parent = overlay,
	}, { color = C.window, corner = ST.corner.xl, stroke = ST.stroke.window })
	Util.sizeLimit(window, Vector2.new(300, 280), Vector2.new(860, 600))
	Util.padding(window, 12)
	self.window = window

	-- Titel mit Icon und grosses rotes X
	Util.label(`{Util.icon("battle")} {T.lobbyTitle}`, {
		Font = Settings.fonts.title,
		Size = UDim2.new(1, -60, 0.1, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		outline = 3,
		Parent = window,
	}, TS.title)
	local closeButton = Util.button("✖", {
		Name = "Close",
		BackgroundColor3 = C.buttonBad,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 6, 0, -6),
		Size = UDim2.fromOffset(46, 46),
		ZIndex = 5,
	}, function()
		ctx.onClose()
	end, TS.title)
	local closeCorner = closeButton:FindFirstChildOfClass("UICorner")
	if closeCorner ~= nil then
		closeCorner.CornerRadius = UDim.new(0.5, 0)
	end
	closeButton.Parent = window

	-- Reiter (mit Icons; aktiv = gelb)
	local tabs: Frame = Util.create("Frame", {
		Name = "Tabs",
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0, 0.12),
		Size = UDim2.fromScale(1, 0.1),
		Parent = window,
	})
	Util.list(tabs, Enum.FillDirection.Horizontal, 8)
	self.tabButtons = {} :: { [string]: TextButton }
	for index, modeKey in MODE_ORDER do
		local button = Util.button(modeTitle(modeKey), {
			Name = modeKey,
			BackgroundColor3 = C.buttonNeutral,
			Size = UDim2.new(1 / #MODE_ORDER, -6, 1, 0),
			LayoutOrder = index,
			Parent = tabs,
		}, function()
			self:setMode(modeKey)
		end)
		Util.sizeLimit(button, Vector2.new(0, 40), Vector2.new(math.huge, math.huge))
		self.tabButtons[modeKey] = button
	end

	-- Inhalt: Team + Modus
	local body: Frame = Util.create("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0, 0.24),
		Size = UDim2.fromScale(1, 0.55),
		Parent = window,
	})
	self.body = body
	local teamPanel = Util.panel({
		Name = "Team",
		Parent = body,
	}, { color = C.panel, corner = ST.corner.l, stroke = ST.stroke.card })
	Util.padding(teamPanel, 8)
	self.teamPanel = teamPanel
	local modePanel = Util.panel({
		Name = "Mode",
		Parent = body,
	}, { color = C.panel, corner = ST.corner.l, stroke = ST.stroke.card })
	Util.padding(modePanel, 8)
	self.modePanel = modePanel

	-- Siegesanimation
	local footer: Frame = Util.create("Frame", {
		Name = "Victory",
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0, 0.81),
		Size = UDim2.fromScale(1, 0.12),
		Parent = window,
	})
	Util.label(`{Util.icon("victory")} {T.victoryTitle}`, {
		Font = Settings.fonts.title,
		Size = UDim2.fromScale(0.22, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.textDim,
		outline = 1.5,
		Parent = footer,
	}, TS.small + 2)
	local scroller: ScrollingFrame = Util.create("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromScale(0.23, 0),
		Size = UDim2.fromScale(0.77, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 4,
		Parent = footer,
	})
	Util.list(scroller, Enum.FillDirection.Horizontal, 6)
	self.victoryButtons = {} :: { [string]: TextButton }
	for index, def in BattleConfig.victoryAnimations do
		local button = Util.button(def.displayName, {
			Name = def.id,
			BackgroundColor3 = C.buttonNeutral,
			Size = UDim2.new(0, 150, 1, -8),
			LayoutOrder = index,
			Parent = scroller,
		}, function()
			ctx.onVictoryAnimation(def.id)
		end, TS.small)
		self.victoryButtons[def.id] = button
	end

	-- Meldung
	self.messageLabel = Util.label("", {
		Name = "Message",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0.06),
		TextColor3 = C.textDim,
		outline = 1.5,
		Parent = window,
	}, TS.small + 1)

	-- Eier statt Packs 09.12.2026: Fortschritt (AgeProgress, Age) ändert sich -> Trainer-Liste neu zeichnen
	self.bin.add(WorldLock.onChanged(function()
		if self.state.mode == TRAINER_MODE and self:isVisible() then
			self:render()
		end
	end))

	self.bin.add(window:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_layout()
	end))
	self.bin.add(Players.PlayerAdded:Connect(function()
		if self.state.mode == "Friendly" and self:isVisible() then
			self:render()
		end
	end))
	self.bin.add(Players.PlayerRemoving:Connect(function()
		if self.state.mode == "Friendly" and self:isVisible() then
			task.defer(function()
				self:render()
			end)
		end
	end))

	self:_layout()
	self:render()
	return self
end

--- Nebeneinander (Querformat) oder untereinander (Hochformat).
function Lobby:_layout()
	local size = self.window.AbsoluteSize
	if size.X >= size.Y * 1.1 then
		self.teamPanel.Position = UDim2.fromScale(0, 0)
		self.teamPanel.Size = UDim2.new(0.4, -6, 1, 0)
		self.modePanel.Position = UDim2.new(0.4, 6, 0, 0)
		self.modePanel.Size = UDim2.new(0.6, -6, 1, 0)
	else
		self.teamPanel.Position = UDim2.fromScale(0, 0)
		self.teamPanel.Size = UDim2.new(1, 0, 0.42, -4)
		self.modePanel.Position = UDim2.new(0, 0, 0.42, 4)
		self.modePanel.Size = UDim2.new(1, 0, 0.58, -4)
	end
end

function Lobby:show()
	local wasVisible = self.overlay.Visible
	self.overlay.Visible = true
	self:render()
	if not wasVisible then
		Util.popIn(self.window)
	end
end

function Lobby:hide()
	self.overlay.Visible = false
end

function Lobby:isVisible(): boolean
	return self.overlay.Visible
end

function Lobby:setMode(modeKey: string)
	local key = resolveMode(modeKey)
	if key == nil then
		return
	end
	self.state.mode = key
	self:render()
	if type(self.ctx.onModeChanged) == "function" then
		self.ctx.onModeChanged(key)
	end
end

--- Eier statt Packs 09.12.2026: Zeitalter im Reiter "Trainer" wählen (nil = aktuelles Zeitalter). Zeichnet nicht neu.
function Lobby:setTrainerAge(age: string?)
	self.state.trainerAge = if type(age) == "string" then WorldLock.ageOf(age) else nil
end

--- Zeitalter, dessen Kämpfe der Reiter "Trainer" zeigt.
function Lobby:_trainerAge(): string
	local chosen = self.state.trainerAge
	if type(chosen) == "string" then
		return chosen
	end
	return WorldLock.currentAge()
end

--- Teile des Zustands ersetzen und neu zeichnen.
function Lobby:setState(patch: { [string]: any })
	for key, value in patch do
		self.state[key] = value
	end
	self:render()
end

--- Eine Zeile Rückmeldung unten im Fenster (nil = leer).
function Lobby:setMessage(text: string?, color: Color3?)
	self.state.message = text
	self.state.messageColor = color or C.textDim
	self.messageLabel.Text = text or ""
	self.messageLabel.TextColor3 = self.state.messageColor
end

---------------------------------------------------------------------------
-- Zeichnen
---------------------------------------------------------------------------

local function clearChildren(frame: Instance)
	for _, child in frame:GetChildren() do
		if
			not child:IsA("UIPadding")
			and not child:IsA("UICorner")
			and not child:IsA("UIStroke")
			and not child:IsA("UIGradient")
		then
			child:Destroy()
		end
	end
end

function Lobby:_renderTeam()
	local panel = self.teamPanel
	clearChildren(panel)
	local state = self.state
	Util.list(panel, Enum.FillDirection.Vertical, 6)
	Util.label(`{Util.icon("team")} {T.yourTeam}`, {
		Font = Settings.fonts.title,
		Size = UDim2.fromScale(1, 0.13),
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 1,
		outline = 2.5,
		Parent = panel,
	}, TS.heading)
	local size: number = BattleConfig.teamSize
	for slot = 1, size do
		local entry = state.team[slot]
		local row = Util.panel({
			Size = UDim2.fromScale(1, 0.14),
			LayoutOrder = 1 + slot,
			Parent = panel,
		}, {
			color = C.panelDark,
			corner = ST.corner.m,
			stroke = if entry ~= nil then ST.stroke.card else ST.stroke.thin,
			strokeColor = if entry ~= nil then Util.rarityColor(entry.rarity) else C.stroke,
		})
		if entry ~= nil then
			local variant = Util.variantName(entry.variant)
			local text = `{slot}. {entry.name}  {string.format(T.level, entry.level or 1)}`
			if variant ~= "" then
				text ..= `  ({variant})`
			end
			Util.label(text, {
				Font = Settings.fonts.title,
				Size = UDim2.new(1, -12, 1, 0),
				Position = UDim2.fromOffset(8, 0),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = Util.rarityColor(entry.rarity),
				outline = 2,
				Parent = row,
			}, TS.normal)
		else
			Util.label(`{slot}. {T.teamEmpty}`, {
				Size = UDim2.new(1, -12, 1, 0),
				Position = UDim2.fromOffset(8, 0),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = C.textDim,
				Parent = row,
			}, TS.normal)
		end
	end
	Util.label(
		if state.teamOk then `{Util.icon("check")} {T.teamReady}` else (state.teamMessage or ""),
		{
			Size = UDim2.fromScale(1, 0.15),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if state.teamOk then C.good else C.bad,
			LayoutOrder = 10,
			outline = 1.5,
			Parent = panel,
		},
		TS.small + 1
	)
	local buttons: Frame = Util.create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0.14),
		LayoutOrder = 11,
		Parent = panel,
	})
	Util.button(T.teamChange, {
		BackgroundColor3 = C.button,
		Size = UDim2.new(0.5, -3, 1, 0),
		Parent = buttons,
	}, function()
		self.ctx.onTeamChange()
	end, TS.small)
	Util.button(T.teamAuto, {
		BackgroundColor3 = C.buttonNeutral,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0.5, -3, 1, 0),
		Parent = buttons,
	}, function()
		if not self.state.busy then
			self.ctx.onAutoTeam()
		end
	end, TS.small)
end

local function infoLabel(parent: Instance, text: string, heightScale: number, order: number): TextLabel
	return Util.label(text, {
		Size = UDim2.fromScale(1, heightScale),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = C.textDim,
		LayoutOrder = order,
		Parent = parent,
	}, TS.normal)
end

function Lobby:_mainButton(parent: Instance, text: string, color: Color3, enabled: boolean, order: number, onClick: () -> ()): TextButton
	local button = Util.button(text, {
		BackgroundColor3 = if enabled then color else C.disabled,
		AutoButtonColor = enabled,
		TextColor3 = if enabled then C.text else C.disabledText,
		Size = UDim2.fromScale(1, 0.2),
		LayoutOrder = order,
		Parent = parent,
	}, function()
		if enabled and not self.state.busy then
			onClick()
		end
	end, TS.button + 4)
	if not enabled then
		-- gesperrt: Kit.bounce federt dann nicht (nur Anzeige; der Klick prüft weiter `enabled`)
		button:SetAttribute("Disabled", true)
	end
	Util.sizeLimit(button, Vector2.new(0, 48), Vector2.new(math.huge, 68))
	return button
end

---------------------------------------------------------------------------
-- Reiter "Trainer" (Eier statt Packs 09.12.2026)
---------------------------------------------------------------------------

--- Name und Seltenheit eines Team-Dinos für die Vorschau.
local function previewText(dino: any): (string, Color3)
	local dinoId = if type(dino) == "table" then dino.dinoId else nil
	local name = Util.dinoName(dinoId)
	local level = if type(dino) == "table" then tonumber(dino.level) else nil
	local variant = if type(dino) == "table" then Util.variantName(dino.variant) else ""
	local text = if level ~= nil then `{name} {string.format(T.level, level)}` else name
	if variant ~= "" then
		text ..= ` ({variant})`
	end
	local rarity = if type(dinoId) == "string" then WorldLock.Eggs.rarityPlan[dinoId] else nil
	return text, if rarity ~= nil then Util.rarityColor(rarity) else C.text
end

--- Eine Zeile: Bezeichnung mit Name, Team-Vorschau, Belohnung, rechts Zustand oder "Kämpfen".
function Lobby:_trainerRow(list: Instance, age: string, step: number, order: number, canFight: boolean)
	local open = WorldLock.isAgeOpen(age)
	local done = open and WorldLock.step(age) >= step
	local isNext = open and WorldLock.nextFight(age) == step
	local fight = WorldLock.fight(age, step)
	local row = Util.panel({
		Name = "Fight_" .. step,
		Size = UDim2.new(1, -8, 0, Settings.trainer.rowHeight),
		LayoutOrder = order,
		Parent = list,
	}, {
		color = C.panelDark,
		corner = ST.corner.m,
		stroke = if isNext then ST.stroke.card else ST.stroke.thin,
		strokeColor = if isNext then C.tabActive elseif done then C.good else C.stroke,
	})
	local textWidth = 1 - Settings.trainer.buttonWidth
	Util.label(WorldLock.fightLabel(age, step, true), {
		Font = Settings.fonts.title,
		Position = UDim2.fromOffset(10, 4),
		Size = UDim2.new(textWidth, -14, 0.36, -4),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = if done or isNext then C.text else C.textDim,
		outline = 2,
		Parent = row,
	}, TS.normal + 2)
	-- Team-Vorschau (feste Teams aus Config/Trainers; fehlt die Datei, nur ein Hinweis)
	local team: Frame = Util.create("Frame", {
		Name = "Team",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0.36, 0),
		Size = UDim2.new(textWidth, -14, 0.34, 0),
		Parent = row,
	})
	Util.list(team, Enum.FillDirection.Horizontal, 6)
	local members = if type(fight) == "table" and type(fight.team) == "table" then fight.team else {}
	if #members == 0 then
		Util.label(T.trainerTeamUnknown, {
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.textDim,
			Parent = team,
		}, TS.small)
	end
	for index, dino in members do
		local text, color = previewText(dino)
		Util.label(text, {
			Size = UDim2.new(1 / #members, -4, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = color,
			LayoutOrder = index,
			outline = 1.5,
			Parent = team,
		}, TS.small)
	end
	-- Belohnung beim Sieg (einmal je Durchgang; Werte aus Config/Trainers)
	local reward = if type(fight) == "table" and type(fight.reward) == "table" then fight.reward else nil
	local parts = {}
	if reward ~= nil and (tonumber(reward.coins) or 0) > 0 then
		table.insert(parts, `{Util.icon("coins")} {Util.formatNumber(reward.coins)}`)
	end
	if reward ~= nil and (tonumber(reward.fossils) or 0) > 0 then
		table.insert(parts, `{Util.icon("currency")} {Util.formatNumber(reward.fossils)}`)
	end
	local info = if step >= WorldLock.Eggs.BOSS_STEP then T.trainerBossInfo else T.trainerInfo
	if #parts > 0 then
		info = `{T.trainerReward} {table.concat(parts, "  ")}  ·  {info}`
	end
	Util.label(info, {
		Position = UDim2.new(0, 10, 0.7, 0),
		Size = UDim2.new(textWidth, -14, 0.28, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.textDim,
		Parent = row,
	}, TS.small)
	-- rechts: Zustand bzw. "Kämpfen"
	local buttonProps: { [string]: any } = {
		Name = "Action",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.new(Settings.trainer.buttonWidth, -8, 0.62, 0),
		Parent = row,
	}
	if isNext then
		local enabled = canFight
		buttonProps.BackgroundColor3 = if enabled then C.buttonGood else C.disabled
		buttonProps.AutoButtonColor = enabled
		buttonProps.TextColor3 = if enabled then C.text else C.disabledText
		local button = Util.button(`{Util.icon("battle")} {T.trainerFight}`, buttonProps, function()
			if enabled and not self.state.busy and type(self.ctx.onStartTrainer) == "function" then
				self.ctx.onStartTrainer(age, step)
			end
		end, TS.button)
		if not enabled then
			button:SetAttribute("Disabled", true)
		end
	else
		Util.label(if done then `{Util.icon("check")} {T.trainerDone}` else `🔒 {T.trainerLocked}`, {
			Font = Settings.fonts.title,
			AnchorPoint = buttonProps.AnchorPoint,
			Position = buttonProps.Position,
			Size = buttonProps.Size,
			TextColor3 = if done then C.good else C.textDim,
			outline = 2,
			Parent = row,
		}, TS.normal)
	end
end

--- Reiter "Trainer": Zeitalter-Knöpfe, Fortschritt, Liste der 4 Kämpfe.
function Lobby:_renderTrainer(panel: Instance, blocked: boolean)
	local state = self.state
	local age = self:_trainerAge()
	local ages: Frame = Util.create("Frame", {
		Name = "Ages",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0.1),
		LayoutOrder = 2,
		Parent = panel,
	})
	Util.list(ages, Enum.FillDirection.Horizontal, 6)
	local order = WorldLock.Eggs.ageOrder
	for index, id in order do
		local open = WorldLock.isAgeOpen(id)
		local active = id == age
		local button = Util.button(if open then id else `🔒 {id}`, {
			Name = "Age_" .. id,
			BackgroundColor3 = if active then C.tabActive elseif open then C.buttonNeutral else C.disabled,
			AutoButtonColor = not active,
			TextColor3 = if open or active then C.text else C.disabledText,
			Size = UDim2.new(1 / #order, -5, 1, 0),
			LayoutOrder = index,
			Parent = ages,
		}, function()
			if not active then
				self.state.trainerAge = id
				self:render()
			end
		end, TS.small + 2)
		Util.sizeLimit(button, Vector2.new(0, 30), Vector2.new(math.huge, math.huge))
	end
	local open = WorldLock.isAgeOpen(age)
	Util.label(if open then `{Util.icon("team")} {WorldLock.progressText(age)}` else `🔒 {WorldLock.lockedLong(age)}`, {
		Size = UDim2.fromScale(1, 0.08),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = if open then C.accent else C.warn,
		LayoutOrder = 3,
		outline = 1.5,
		Parent = panel,
	}, TS.small + 2)
	local list: ScrollingFrame = Util.create("ScrollingFrame", {
		Name = "Fights",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 0.62),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		LayoutOrder = 4,
		Parent = panel,
	})
	Util.list(list, Enum.FillDirection.Vertical, 6)
	local canFight = state.teamOk and not blocked and open
	for step = 1, WorldLock.Eggs.BOSS_STEP do
		self:_trainerRow(list, age, step, step, canFight)
	end
end

function Lobby:_renderMode()
	local panel = self.modePanel
	clearChildren(panel)
	table.clear(self.timerLabels)
	local state = self.state
	local mode = state.mode
	Util.list(panel, Enum.FillDirection.Vertical, 8)
	Util.label(modeTitle(mode), {
		Font = Settings.fonts.title,
		Size = UDim2.fromScale(1, 0.13),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.accent,
		LayoutOrder = 1,
		outline = 2.5,
		Parent = panel,
	}, TS.heading)

	local searchingThis = state.searching and (state.searchMode == nil or state.searchMode == mode)
	local waitingElsewhere = (state.searching and not searchingThis)
		or (state.raid ~= nil and state.raid.joined and mode ~= "BossRaid")
		or (state.outgoingInvite ~= nil and mode ~= "Friendly")

	if mode == TRAINER_MODE then
		-- jede andere Warteschlange (Suche, Raid, Einladung) sperrt den Trainer-Kampf
		self:_renderTrainer(panel, state.searching or (state.raid ~= nil and state.raid.joined) or state.outgoingInvite ~= nil)
	elseif mode == "Ranked1v1" then
		infoLabel(panel, T.rankedInfo, 0.3, 2)
		if searchingThis then
			self.timerLabels.search = Util.label("", {
				Font = Settings.fonts.title,
				Size = UDim2.fromScale(1, 0.14),
				TextColor3 = C.warn,
				LayoutOrder = 3,
				outline = 2,
				Parent = panel,
			}, TS.normal + 2)
			self:_mainButton(panel, T.searchCancel, C.buttonBad, true, 4, function()
				self.ctx.onLeave()
			end)
		else
			self:_mainButton(panel, T.searchStart, C.buttonGood, state.teamOk and not waitingElsewhere, 4, function()
				self.ctx.onJoin("Ranked1v1")
			end)
		end
	elseif mode == "Friendly" then
		infoLabel(panel, T.friendInfo, 0.2, 2)
		local invite = state.outgoingInvite
		if invite ~= nil then
			self.timerLabels.invite = Util.label("", {
				Font = Settings.fonts.title,
				Size = UDim2.fromScale(1, 0.14),
				TextColor3 = C.warn,
				LayoutOrder = 3,
				outline = 2,
				Parent = panel,
			}, TS.normal + 2)
			self:_mainButton(panel, T.friendCancel, C.buttonBad, true, 4, function()
				self.ctx.onCancelInvite()
			end)
		else
			local list: ScrollingFrame = Util.create("ScrollingFrame", {
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Size = UDim2.fromScale(1, 0.58),
				CanvasSize = UDim2.new(),
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				ScrollBarThickness = 6,
				LayoutOrder = 3,
				Parent = panel,
			})
			Util.list(list, Enum.FillDirection.Vertical, 4)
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
				Util.label(T.friendNoPlayers, {
					Size = UDim2.new(1, -8, 0, 40),
					TextColor3 = C.textDim,
					Parent = list,
				}, TS.normal)
			end
			local canChallenge = state.teamOk and not waitingElsewhere
			for index, player in others do
				local row = Util.panel({
					Size = UDim2.new(1, -8, 0, 52),
					LayoutOrder = index,
					Parent = list,
				}, { color = C.panelDark, corner = ST.corner.m, stroke = ST.stroke.thin })
				Util.label(player.DisplayName, {
					Font = Settings.fonts.title,
					Position = UDim2.fromOffset(10, 0),
					Size = UDim2.new(0.6, -10, 1, 0),
					TextXAlignment = Enum.TextXAlignment.Left,
					Parent = row,
				}, TS.normal)
				local userId = player.UserId
				local challenge = Util.button(`{Util.icon("battle")} {T.friendChallenge}`, {
					BackgroundColor3 = if canChallenge then C.buttonGood else C.disabled,
					AutoButtonColor = canChallenge,
					TextColor3 = if canChallenge then C.text else C.disabledText,
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -6, 0.5, 0),
					Size = UDim2.new(0.38, 0, 1, -10),
					Parent = row,
				}, function()
					if canChallenge and not self.state.busy then
						self.ctx.onInvite(userId)
					end
				end, TS.small + 2)
				if not canChallenge then
					challenge:SetAttribute("Disabled", true)
				end
			end
		end
	elseif mode == "BossRaid" then
		local raidConfig = BattleConfig.bossRaid
		local bossNames = {}
		for _, boss in raidConfig.bosses do
			table.insert(bossNames, boss.displayName)
		end
		infoLabel(
			panel,
			string.format(T.raidInfo, raidConfig.minPlayers, raidConfig.maxPlayers)
				.. "\n"
				.. string.format(T.raidBosses, table.concat(bossNames, ", ")),
			0.26,
			2
		)
		local raid = state.raid
		local inRaid = (raid ~= nil and raid.joined) or searchingThis
		if inRaid then
			if raid ~= nil and type(raid.players) == "table" then
				local names = {}
				for _, member in raid.players do
					table.insert(names, tostring(member.name))
				end
				Util.label(table.concat(names, ", "), {
					Size = UDim2.fromScale(1, 0.14),
					TextXAlignment = Enum.TextXAlignment.Left,
					LayoutOrder = 3,
					Parent = panel,
				}, TS.normal)
			end
			self.timerLabels.raid = Util.label("", {
				Font = Settings.fonts.title,
				Size = UDim2.fromScale(1, 0.12),
				TextColor3 = C.warn,
				LayoutOrder = 4,
				outline = 2,
				Parent = panel,
			}, TS.normal + 2)
			self:_mainButton(panel, T.raidLeave, C.buttonBad, true, 5, function()
				self.ctx.onLeave()
			end)
		else
			self:_mainButton(panel, T.raidJoin, C.buttonGood, state.teamOk and not waitingElsewhere, 5, function()
				self.ctx.onJoin("BossRaid")
			end)
		end
	end
end

function Lobby:render()
	local state = self.state
	-- Roblox-Stil: aktiver Reiter / gewählte Animation gelb, Schrift immer weiss mit dunklem Rand
	for modeKey, button in self.tabButtons do
		local active = modeKey == state.mode
		button.BackgroundColor3 = if active then C.tabActive else C.buttonNeutral
		button.TextColor3 = C.text
	end
	for id, button in self.victoryButtons do
		local chosen = id == state.victoryAnimation
		button.BackgroundColor3 = if chosen then C.tabActive else C.buttonNeutral
		button.TextColor3 = C.text
	end
	self:_renderTeam()
	self:_renderMode()
	self.messageLabel.Text = state.message or ""
	self.messageLabel.TextColor3 = state.messageColor or C.textDim
	self:update(Rules.now())
end

--- Zeiten in den Warte-Anzeigen (mehrmals pro Sekunde).
function Lobby:update(now: number)
	local state = self.state
	local search = self.timerLabels.search
	if search ~= nil then
		local since = state.searchSince or now
		search.Text = string.format(T.searching, Util.formatTime(now - since))
	end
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
	self.bin.clean()
	self.overlay:Destroy()
end

return Lobby
