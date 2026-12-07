--!strict
--[[
	BattleUIController/Lobby.luau – das Fenster "Kampf" (Kampf-Lobby, Agent 26).

	- Modus wählen: 1v1, Freundeskampf, Boss-Raid (Reiter; Namen aus Config.Battle.modes).
	- Team-Anzeige: die 3 Dinos des Kampf-Teams (Reihenfolge = Kampf-Reihenfolge) und ob das Team
	  kampfbereit ist. Ist es das nicht, steht der Grund vom Server da (z. B. "Du brauchst
	  mindestens 3 Dinos …") und die Start-Knöpfe sind gesperrt.
	- Warte-Status: Suche mit Zeit, offene Herausforderung mit Restzeit, Raid-Warteraum mit
	  Mitspielern und Countdown.
	- Siegesanimation wählen (Config.Battle.victoryAnimations).

	Dieses Modul zeigt nur an. Alle Anfragen gehen über die Rückruf-Funktionen in ctx an init.luau.
]]

local Players = game:GetService("Players")

local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Util = require(script.Parent:WaitForChild("Util") :: ModuleScript)

local BattleShared = Util.loadShared("Battle")
local Rules = BattleShared.Rules
local BattleConfig = Util.Config.Battle

local C = Settings.colors
local T = Settings.texts
local TS = Settings.textSize

local MODE_ORDER = { "Ranked1v1", "Friendly", "BossRaid" }

local LocalPlayer = Players.LocalPlayer

local Lobby = {}
Lobby.__index = Lobby

--[[
	ctx = {
		onJoin(modeKey), onLeave(), onInvite(userId), onCancelInvite(), onTeamChange(), onAutoTeam(),
		onVictoryAnimation(id), onClose(), onModeChanged(modeKey)?
	}
]]
function Lobby.new(parent: Instance, ctx: any): any
	local self: any = setmetatable({}, Lobby)
	self.ctx = ctx
	self.bin = Util.newBin()
	self.state = {
		mode = "Ranked1v1",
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
		BackgroundTransparency = 0.45,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = parent,
	})
	overlay:SetAttribute("AutoClickSound", false) -- Hintergrund-Fänger: kein Klick-Sound (Fehler-Runde C)
	self.overlay = overlay

	local window: Frame = Util.create("Frame", {
		Name = "Window",
		BackgroundColor3 = C.window,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.94, 0.92),
		Parent = overlay,
	})
	Util.corner(window, 16)
	Util.stroke(window, C.accent, 2, 0.2)
	Util.sizeLimit(window, Vector2.new(300, 280), Vector2.new(860, 600))
	Util.padding(window, 12)
	self.window = window

	-- Titel
	Util.label(T.lobbyTitle, {
		Font = Settings.fonts.title,
		Size = UDim2.new(1, -60, 0.1, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.accent,
		Parent = window,
	}, TS.title)
	local closeButton = Util.button("X", {
		Name = "Close",
		BackgroundColor3 = C.buttonBad,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 48, 0.1, 0),
	}, function()
		ctx.onClose()
	end)
	closeButton.Parent = window

	-- Reiter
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
		local button = Util.button(Util.modeName(modeKey), {
			Name = modeKey,
			BackgroundColor3 = C.buttonNeutral,
			Size = UDim2.new(1 / #MODE_ORDER, -6, 1, 0),
			LayoutOrder = index,
			Parent = tabs,
		}, function()
			self:setMode(modeKey)
		end)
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
	local teamPanel: Frame = Util.create("Frame", {
		Name = "Team",
		BackgroundColor3 = C.panel,
		Parent = body,
	})
	Util.corner(teamPanel, 12)
	Util.padding(teamPanel, 8)
	self.teamPanel = teamPanel
	local modePanel: Frame = Util.create("Frame", {
		Name = "Mode",
		BackgroundColor3 = C.panel,
		Parent = body,
	})
	Util.corner(modePanel, 12)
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
	Util.label(T.victoryTitle, {
		Size = UDim2.fromScale(0.22, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.textDim,
		Parent = footer,
	}, TS.small)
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
		Parent = window,
	}, TS.small)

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
	self.overlay.Visible = true
	self:render()
end

function Lobby:hide()
	self.overlay.Visible = false
end

function Lobby:isVisible(): boolean
	return self.overlay.Visible
end

function Lobby:setMode(modeKey: string)
	local key = BattleConfig.resolveMode(modeKey)
	if key == nil then
		return
	end
	self.state.mode = key
	self:render()
	if type(self.ctx.onModeChanged) == "function" then
		self.ctx.onModeChanged(key)
	end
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
		if not child:IsA("UIPadding") and not child:IsA("UICorner") and not child:IsA("UIStroke") then
			child:Destroy()
		end
	end
end

function Lobby:_renderTeam()
	local panel = self.teamPanel
	clearChildren(panel)
	local state = self.state
	Util.list(panel, Enum.FillDirection.Vertical, 6)
	Util.label(T.yourTeam, {
		Font = Settings.fonts.title,
		Size = UDim2.fromScale(1, 0.13),
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 1,
		Parent = panel,
	}, TS.heading)
	local size: number = BattleConfig.teamSize
	for slot = 1, size do
		local entry = state.team[slot]
		local row: Frame = Util.create("Frame", {
			BackgroundColor3 = C.panelDark,
			Size = UDim2.fromScale(1, 0.14),
			LayoutOrder = 1 + slot,
			Parent = panel,
		})
		Util.corner(row, 8)
		if entry ~= nil then
			Util.stroke(row, Util.rarityColor(entry.rarity), 2, 0.1)
			local variant = Util.variantName(entry.variant)
			local text = `{slot}. {entry.name}  {string.format(T.level, entry.level or 1)}`
			if variant ~= "" then
				text ..= `  ({variant})`
			end
			Util.label(text, {
				Size = UDim2.new(1, -12, 1, 0),
				Position = UDim2.fromOffset(8, 0),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = Util.rarityColor(entry.rarity),
				Parent = row,
			}, TS.normal)
		else
			Util.stroke(row, C.panelLight, 1, 0.3)
			Util.label(`{slot}. {T.teamEmpty}`, {
				Size = UDim2.new(1, -12, 1, 0),
				Position = UDim2.fromOffset(8, 0),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = C.textDim,
				Parent = row,
			}, TS.normal)
		end
	end
	Util.label(if state.teamOk then T.teamReady else (state.teamMessage or ""), {
		Size = UDim2.fromScale(1, 0.15),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = if state.teamOk then C.good else C.bad,
		LayoutOrder = 10,
		Parent = panel,
	}, TS.small)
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
		BackgroundColor3 = if enabled then color else C.buttonNeutral,
		AutoButtonColor = enabled,
		TextTransparency = if enabled then 0 else 0.45,
		Size = UDim2.fromScale(1, 0.2),
		LayoutOrder = order,
		Parent = parent,
	}, function()
		if enabled and not self.state.busy then
			onClick()
		end
	end)
	Util.sizeLimit(button, Vector2.new(0, 40), Vector2.new(math.huge, 64))
	return button
end

function Lobby:_renderMode()
	local panel = self.modePanel
	clearChildren(panel)
	table.clear(self.timerLabels)
	local state = self.state
	local mode = state.mode
	Util.list(panel, Enum.FillDirection.Vertical, 8)
	Util.label(Util.modeName(mode), {
		Font = Settings.fonts.title,
		Size = UDim2.fromScale(1, 0.13),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.accent,
		LayoutOrder = 1,
		Parent = panel,
	}, TS.heading)

	local searchingThis = state.searching and (state.searchMode == nil or state.searchMode == mode)
	local waitingElsewhere = (state.searching and not searchingThis)
		or (state.raid ~= nil and state.raid.joined and mode ~= "BossRaid")
		or (state.outgoingInvite ~= nil and mode ~= "Friendly")

	if mode == "Ranked1v1" then
		infoLabel(panel, T.rankedInfo, 0.3, 2)
		if searchingThis then
			self.timerLabels.search = Util.label("", {
				Size = UDim2.fromScale(1, 0.14),
				TextColor3 = C.warn,
				LayoutOrder = 3,
				Parent = panel,
			}, TS.normal)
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
				Size = UDim2.fromScale(1, 0.14),
				TextColor3 = C.warn,
				LayoutOrder = 3,
				Parent = panel,
			}, TS.normal)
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
				local row: Frame = Util.create("Frame", {
					BackgroundColor3 = C.panelDark,
					Size = UDim2.new(1, -8, 0, 46),
					LayoutOrder = index,
					Parent = list,
				})
				Util.corner(row, 8)
				Util.label(player.DisplayName, {
					Position = UDim2.fromOffset(10, 0),
					Size = UDim2.new(0.6, -10, 1, 0),
					TextXAlignment = Enum.TextXAlignment.Left,
					Parent = row,
				}, TS.normal)
				local userId = player.UserId
				Util.button(T.friendChallenge, {
					BackgroundColor3 = if canChallenge then C.buttonGood else C.buttonNeutral,
					AutoButtonColor = canChallenge,
					TextTransparency = if canChallenge then 0 else 0.45,
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -6, 0.5, 0),
					Size = UDim2.new(0.38, 0, 1, -10),
					Parent = row,
				}, function()
					if canChallenge and not self.state.busy then
						self.ctx.onInvite(userId)
					end
				end, TS.small)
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
				Size = UDim2.fromScale(1, 0.12),
				TextColor3 = C.warn,
				LayoutOrder = 4,
				Parent = panel,
			}, TS.normal)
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
	for modeKey, button in self.tabButtons do
		local active = modeKey == state.mode
		button.BackgroundColor3 = if active then C.tabActive else C.buttonNeutral
		button.TextColor3 = if active then C.window else C.text
	end
	for id, button in self.victoryButtons do
		local chosen = id == state.victoryAnimation
		button.BackgroundColor3 = if chosen then C.tabActive else C.buttonNeutral
		button.TextColor3 = if chosen then C.window else C.text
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
