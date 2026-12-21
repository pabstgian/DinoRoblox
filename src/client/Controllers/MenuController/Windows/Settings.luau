--!nonstrict
--[[
	Windows/Settings.luau – Einstellungen (Agent 28).

	20.12.2026: Alle Einstellungen werden gespeichert (Controllers/SettingsSaveController, Server
	PlayerSettingsService), ausser dem Spiel-Modus Handy/PC (Wahl auf dem Ladebildschirm). Die Standardwerte stehen in
	State.luau (DEFAULT_SETTINGS) und sind zugleich die Werte beim Spielstart.

	Wirkung:
	  Lautstärke (Gesamt, Musik, Effekte)
	                          State-Einstellungen "masterVolume", "musicVolume", "sfxVolume" (0..1, Schlüssel aus
	                          Config/Sounds.settingsKeys). Der SoundController hört auf State.on("settings") und
	                          setzt die SoundGroups sofort (live, auch während des Ziehens am Regler).
	                          Standard: Config/Sounds.defaultVolume (Gesamt 1.0, Musik 0.5, Effekte 0.9).
	  Menü-Grösse             Kit.Settings.targetHeight* (Zielhöhe = Standard / Faktor) + Kit.refreshLayout()
	  Spiel-Modus             DeviceMode.set("phone" | "pc") (Leistung; wirkt sofort in der ganzen Welt)
	  3D-Vorschau in Karten   Kit.Settings.use3D (gilt für neu gebaute Karten; Liste neu öffnen)
	  (Tooltips: 12.12.2026 entfernt, Kit.Settings.tooltips = false)
	  Benachrichtigungen      State-Einstellung "notifications" (Meldungen der Menüs; Kampf und Ziehen haben eigene)
	  Pets anzeigen           CompanionController.setEnabled / setShowOthers (falls der Controller da ist)
	  Weihnachts-Schmuck      "christmasOutfits" (ChristmasDecor.setEnabled über SettingsSaveController), nur während des Events
	  Siegesanimation         Battle.SetVictoryAnimation (Server speichert pro Spieler)
	  Kampf-Einladungen       Battle.SetInvitesEnabled (Server speichert pro Spieler, Stand aus Battle.GetState)
	Handelsanfragen annehmen steht im Handelsfenster (TradeService speichert es).

	Öffnen: ctx.open("Settings")
	UI-Stil-Runde 08.12.2026: Fenster-Symbol, Abschnitte als Panels mit Rand, Überschriften und Regler mit Symbol.
]]

-- Offene Werte (Standard, leicht änderbar)
local SETTINGS = {
	scaleMin = 0.8,
	scaleMax = 1.3,
	scaleStep = 0.05,
	--- Wartezeit, bis eine Änderung der Menü-Grösse angewendet wird (der Regler soll nicht bei jedem Pixel neu layouten).
	scaleApplyDelay = 0.15,
	--- Schritt der Lautstärke-Regler (0.05 = 5 %).
	volumeStep = 0.05,
	--- Ersatz, falls Config/Sounds fehlt (gleiche Werte wie Config/Sounds.defaultVolume und settingsKeys).
	fallbackVolume = { master = 1, music = 0.5, sfx = 0.9 },
	fallbackVolumeKeys = { master = "masterVolume", music = "musicVolume", sfx = "sfxVolume" },
}

--- Lautstärke-Regler in dieser Reihenfolge (kind wie SoundController.setVolume / Config/Sounds.settingsKeys).
local VOLUME_ROWS = {
	{ kind = "master", label = "Total" },
	{ kind = "music", label = "Music" },
	{ kind = "sfx", label = "Effects" },
}

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Christmas = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Christmas") :: ModuleScript) :: any

--- Config/Sounds (Standard-Lautstärken, Einstellungs-Schlüssel). Fehlt es: SETTINGS.fallback*.
local function loadSoundConfig(): any
	local ok, result = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Sounds") :: ModuleScript)
	end)
	if ok and type(result) == "table" then
		return result
	end
	return nil
end

return function(ctx)
	local Kit = ctx.Kit
	local UI = require(script.Parent.Parent.Parent.Parent.UIStyle.Kit)
	local C = UI.Theme.colors
	local State = ctx.State
	local Remotes = ctx.Remotes
	local Util = ctx.Util
	local BattleConfig = ctx.Config.Battle

	-- Ausgangswerte der Zielhöhe (vor jeder Änderung durch diese Einstellung)
	-- 20.12.2026: SettingsSaveController kann die gespeicherte Grösse schon angewendet haben und merkt sich die Ausgangswerte
	local basePc = Kit.Settings.baseHeightPc or Kit.Settings.targetHeightPc
	local baseTouch = Kit.Settings.baseHeightTouch or Kit.Settings.targetHeightTouch

	local win = UI.panel({
		title = "Settings",
		icon = "settings",
		name = "Settings",
		family = "social",
		size = Vector2.new(660, 510),
	})
	local handle = {}

	local victoryChips = {}
	local victoryInfo = nil
	local victoryBusy = false
	local scaleToken = 0
	local invitesToggle = nil
	local invitesBusy = false
	--- kind -> Regler (Kit.slider-Handle), zum Nachziehen beim Öffnen.
	local volumeSliders = {}

	local soundConfig = loadSoundConfig()
	local volumeKeys = (soundConfig and type(soundConfig.settingsKeys) == "table" and soundConfig.settingsKeys)
		or SETTINGS.fallbackVolumeKeys
	local volumeDefaults = (soundConfig and type(soundConfig.defaultVolume) == "table" and soundConfig.defaultVolume)
		or SETTINGS.fallbackVolume

	--- Aktuelle Lautstärke: Menü-Einstellung, sonst SoundController, sonst Standard aus Config/Sounds.
	local function currentVolume(kind: string): number
		local key = volumeKeys[kind]
		local stored = if type(key) == "string" then State.getSetting(key) else nil
		if type(stored) == "number" then
			return math.clamp(stored, 0, 1)
		end
		local controller = ctx.getController("SoundController")
		if controller ~= nil and type(controller.getVolume) == "function" then
			local ok, value = pcall(controller.getVolume, kind)
			if ok and type(value) == "number" then
				return math.clamp(value, 0, 1)
			end
		end
		return tonumber(volumeDefaults[kind]) or SETTINGS.fallbackVolume[kind] or 1
	end

	--- Speichert die Lautstärke über State.setSetting; der SoundController wendet sie sofort an.
	local function setVolume(kind: string, value: number)
		local key = volumeKeys[kind]
		if type(key) ~= "string" then
			return
		end
		State.setSetting(key, math.clamp(value, 0, 1))
	end

	local function applyScale(scale: number)
		Kit.Settings.targetHeightPc = basePc / scale
		Kit.Settings.targetHeightTouch = baseTouch / scale
		Kit.refreshLayout()
		require(script.Parent.Parent.Parent.Parent.UIStyle.Kit.Base).setMenuScale(scale)
	end

	local function applyCompanions()
		local controller = ctx.getController("CompanionController")
		if controller == nil then
			return
		end
		local enabled = State.getSetting("showOwnCompanions") ~= false
		local others = State.getSetting("showOtherCompanions") ~= false
		pcall(function()
			if controller.setEnabled then
				controller.setEnabled(enabled)
			end
			if controller.setShowOthers then
				controller.setShowOthers(others)
			end
		end)
	end

	local function paintVictory(selectedId: string?)
		for id, chip in victoryChips do
			chip.set(id == selectedId)
		end
	end

	local function chooseVictory(id: string)
		if victoryBusy then
			paintVictory(State.getSetting("victoryAnimation"))
			return
		end
		victoryBusy = true
		paintVictory(id)
		task.spawn(function()
			local ok, response = Remotes.invoke("Battle", "SetVictoryAnimation", id)
			victoryBusy = false
			if ok and type(response) == "table" and response.ok == true then
				local current = response.victoryAnimation or id
				State.setSetting("victoryAnimation", current)
				paintVictory(current)
				Kit.toast(Util.messageOf(response, "Victory animation saved."), "success")
			else
				paintVictory(State.getSetting("victoryAnimation"))
				Kit.toast(Util.messageOf(ok and response or nil, "That didn't work just now."), "warning")
			end
			if victoryInfo then
				local current = State.getSetting("victoryAnimation")
				victoryInfo.Text = if current ~= "" then "Saved." else ""
			end
		end)
	end

	-- Fehler-Runde 07.12.2026: "Kampf-Einladungen annehmen". Der Server speichert es und prüft es bei jeder
	-- Einladung (BattleService.onInviteFriend). Der Schalter zeigt bis zur Antwort den alten Stand.
	local function setInvites(enabled: boolean)
		if invitesBusy then
			if invitesToggle then
				invitesToggle.set(not enabled)
			end
			return
		end
		invitesBusy = true
		task.spawn(function()
			local ok, response = Remotes.invoke("Battle", "SetInvitesEnabled", enabled)
			invitesBusy = false
			if ok and type(response) == "table" and response.ok == true then
				Kit.toast(Util.messageOf(response, "Saved."), "success")
			else
				if invitesToggle then
					invitesToggle.set(not enabled)
				end
				Kit.toast(Util.messageOf(ok and response or nil, "That didn't work just now."), "warning")
			end
		end)
	end

	local function refreshInvites()
		task.spawn(function()
			local ok, response = Remotes.invoke("Battle", "GetState")
			if ok and type(response) == "table" and type(response.invitesEnabled) == "boolean" and invitesToggle and not invitesBusy then
				invitesToggle.set(response.invitesEnabled)
			end
		end)
	end

	---------------------------------------------------------------------------
	-- Aufbau
	---------------------------------------------------------------------------
	local pages, tabs = {}, {}
	local function selectPage(index)
		for i, page in pages do
			page.Visible = i == index
			tabs[i].setColor(if page.Visible then "amber" else "inactive")
		end
	end

	local function section(title)
		local index = #pages + 1
		local tab = UI.button({
			name = title, parent = win.body, text = title, textSize = 19,
			size = Vector2.new(132, 46), position = UDim2.new((index - 1) / 4, 5, 0, 5),
			color = "inactive", onClick = function() selectPage(index) end,
		})
		tab.button.Size = UDim2.new(0.25, -10, 0, 46)
		tabs[index] = tab
		local page = UI.new("ScrollingFrame", {
			Name = title .. "Page", Position = UDim2.fromOffset(0, 62),
			Size = UDim2.new(1, 0, 1, -62), AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 5, Visible = false,
			pad = { l = 6, r = 10, t = 5, b = 10 }, list = { dir = "V", gap = 10 },
		}, win.body)
		pages[index] = page
		return page
	end

	local order = 0
	local function nextOrder()
		order += 1
		return order
	end

	local function caption(parent, text)
		return UI.text({
			text = text, size = 16, color = C.textDim, LayoutOrder = nextOrder(),
			Size = UDim2.new(1, 0, 0, 24), textStroke = 1.5,
		}, parent)
	end

	local function slider(opts)
		local handle = Kit.slider(opts)
		local row = handle.frame
		row.Size = UDim2.new(1, 0, 0, 84)
		row.BackgroundColor3 = C.panelTop
		local bar = row.Bar
		bar.BackgroundColor3 = C.field
		bar.Position = UDim2.new(0.5, 0, 1, -16)
		bar.Size = UDim2.new(1, -46, 0, 18)
		for _, child in row:GetChildren() do
			if child:IsA("TextLabel") then
				local right = child.TextXAlignment == Enum.TextXAlignment.Right
				child.Position = UDim2.new(if right then 1 else 0, if right then -17 else 17, 0, 11)
				child.TextSize = 21
				child.TextColor3 = if right then C.coins else C.text
			end
		end
		return handle
	end

	local function switch(opts)
		local row = UI.new("Frame", {
			Name = "Option", Size = UDim2.new(1, 0, 0, 82), LayoutOrder = opts.layoutOrder,
			BackgroundColor3 = C.panelTop, corner = 10, stroke = { color = C.fieldStroke, thickness = 2 },
		}, opts.parent)
		local function line(text, y, height, size, color)
			local label = UI.text({
				text = text, align = "Left", color = color, TextScaled = true, TextWrapped = true,
				Size = UDim2.new(1, -134, 0, height), Position = UDim2.fromOffset(14, y),
				textStroke = 1.6,
			}, row)
			UI.new("UITextSizeConstraint", { MaxTextSize = size }, label)
		end
		line(opts.label, 8, 26, 21, C.text)
		line(opts.description, 34, 39, 16, C.textDim)
		local enabled, button
		local function set(value)
			enabled = value
			button.setText(if value then "On" else "Off")
			button.setColor(if value then "confirm" else "deny")
		end
		button = UI.button({
			name = "Toggle", parent = row, text = "On", size = Vector2.new(86, 44),
			position = UDim2.new(1, -14, 0.5, 0), anchor = Vector2.new(1, 0.5),
			onClick = function()
				set(not enabled)
				opts.onChanged(enabled)
			end,
		})
		set(opts.value)
		return { set = set }
	end

	-- Fehler-Runde C: Lautstärke. Wirkt live über den SoundController (State.on("settings")).
	-- STUDIO-TEST: Regler ziehen, während Musik läuft (Musik leiser/lauter ohne Verzögerung); Effekte 0 = stumm,
	-- auch die Zieh-UI-Sounds (SoundService.DrawUISounds hängen an der Effekt-Gruppe).
	local soundSection = section("Ton")
	for _, row in VOLUME_ROWS do
		local kind = row.kind
		volumeSliders[kind] = slider({
			parent = soundSection,
			label = row.label,
			min = 0,
			max = 1,
			step = SETTINGS.volumeStep,
			value = currentVolume(kind),
			layoutOrder = nextOrder(),
			format = function(value)
				return tostring(math.floor(value * 100 + 0.5)) .. " %"
			end,
			onChanged = function(value)
				setVolume(kind, value)
			end,
		})
	end

	caption(soundSection, "Your settings are saved.")

	local displaySection = section("Anzeige")

	-- 20.12.2026 (Wunsch des Nutzers): Spiel-Modus wie auf dem Startbildschirm (Shared/Modules/DeviceMode), wirkt sofort
	do
		local DeviceMode = require(ReplicatedStorage.Shared.Modules.DeviceMode)
		local modeRow = UI.new("Frame", {
			Name = "ModeRow", Size = UDim2.new(1, 0, 0, 82), LayoutOrder = nextOrder(),
			BackgroundColor3 = C.panelTop, corner = 10, stroke = { color = C.fieldStroke, thickness = 2 },
		}, displaySection)
		local modeTitle = UI.text({
			text = "Spiel-Modus", align = "Left", size = 21, Position = UDim2.fromOffset(14, 8),
			Size = UDim2.new(1, -254, 0, 26), textStroke = 1.6,
		}, modeRow)
		modeTitle.Name = "Title"
		local modeInfo = UI.text({
			text = "", align = "Left", color = C.textDim, TextScaled = true, TextWrapped = true,
			Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -254, 0, 39), textStroke = 1.6,
		}, modeRow)
		UI.new("UITextSizeConstraint", { MaxTextSize = 16 }, modeInfo)
		local modeButtons = {}
		local function paintMode()
			local mode = DeviceMode.get()
			local selected = if DeviceMode.hasExplicitChoice() then mode else "auto"
			for id, button in modeButtons do
				button.setColor(if id == selected then "confirm" else "inactive")
			end
			modeInfo.Text = if selected == "auto" then (if mode == "phone" then "Automatic · Mobile" else "Automatic · PC") elseif mode == "phone" then "Smoother, less decoration." else "Full graphics with all effects."
		end
		for i, entry in { { id = "auto", text = "Auto" }, { id = "phone", text = "Mobile" }, { id = "pc", text = "PC" } } do
			modeButtons[entry.id] = UI.button({
				name = entry.id, parent = modeRow, text = entry.text, color = "inactive", textSize = 17,
				size = Vector2.new(70, 46), anchor = Vector2.new(1, 0.5),
				position = UDim2.new(1, -14 - (3 - i) * 76, 0.5, 0),
				onClick = function()
					if entry.id == "auto" then DeviceMode.useAutomatic() else DeviceMode.set(entry.id) end
				end,
			})
		end
		DeviceMode.onChosen(paintMode)
		paintMode()
	end

	slider({
		parent = displaySection,
		label = "Menu size",
		min = SETTINGS.scaleMin,
		max = SETTINGS.scaleMax,
		step = SETTINGS.scaleStep,
		value = State.getSetting("menuScale") or 1,
		layoutOrder = nextOrder(),
		format = function(value)
			return tostring(math.floor(value * 100 + 0.5)) .. " %"
		end,
		onChanged = function(value)
			State.setSetting("menuScale", value)
			scaleToken += 1
			local mine = scaleToken
			task.delay(SETTINGS.scaleApplyDelay, function()
				if mine == scaleToken then
					applyScale(value)
				end
			end)
		end,
	})
	switch({
		parent = displaySection,
		label = "3D preview in cards",
		description = "Shows moving dinos the next time you open the cards.",
		value = State.getSetting("preview3D") ~= false,
		layoutOrder = nextOrder(),
		onChanged = function(value)
			State.setSetting("preview3D", value)
			Kit.Settings.use3D = value
			UI.Settings.use3D = value
		end,
	})

	caption(displaySection, "The size adapts to your screen.")

	local notifySection = section("Spiel")
	switch({
		parent = notifySection,
		label = "Notifications",
		description = "Shows new levels, index entries and trade requests.",
		value = State.getSetting("notifications") ~= false,
		layoutOrder = nextOrder(),
		onChanged = function(value)
			State.setSetting("notifications", value)
		end,
	})
	switch({
		parent = notifySection,
		label = "Show pets",
		description = "Shows all companions in the world.",
		value = State.getSetting("showOwnCompanions") ~= false,
		layoutOrder = nextOrder(),
		onChanged = function(value)
			State.setSetting("showOwnCompanions", value)
			applyCompanions()
		end,
	})
	switch({
		parent = notifySection,
		label = "Other players' pets",
		description = "Turn off other companions on full servers.",
		value = State.getSetting("showOtherCompanions") ~= false,
		layoutOrder = nextOrder(),
		onChanged = function(value)
			State.setSetting("showOtherCompanions", value)
			applyCompanions()
		end,
	})
	-- 21.12.2026: nur solange das Weihnachts-Event läuft
	if Christmas.isActive() then
		switch({
			parent = notifySection,
			label = "Christmas outfits",
			description = "Dinos wear hats, scarves and lights.",
			value = State.getSetting("christmasOutfits") ~= false,
			layoutOrder = nextOrder(),
			onChanged = function(value)
				State.setSetting("christmasOutfits", value)
			end,
		})
	end

	local battleSection = section("Battle")
	UI.text({
		text = "Victory animation", size = 22, align = "Left",
		Size = UDim2.new(1, 0, 0, 27), LayoutOrder = nextOrder(),
	}, battleSection)
	local shortNames = {
		RoarShockwave = "Roars", StompDust = "Stampfen", BoneFireworks = "Feuerwerk",
		Meteor = "Meteor", CrownDrop = "Krone", VictoryDance = "Victory Dance",
	}
	local current = State.getSetting("victoryAnimation")
	local row
	for index, def in BattleConfig.victoryAnimations do
		local col = (index - 1) % 3
		if col == 0 then
			row = UI.new("Frame", {
				Name = "VictoryRow", Size = UDim2.new(1, 0, 0, 45), LayoutOrder = nextOrder(),
			}, battleSection)
		end
		local chip = UI.button({
			name = def.id, parent = row, text = shortNames[def.id] or def.displayName,
			color = if current == def.id then "confirm" else "inactive",
			position = UDim2.new(col / 3, 5, 0, 0), size = Vector2.new(140, 45),
			textSize = 18, onClick = function() chooseVictory(def.id) end,
		})
		chip.button.Size = UDim2.new(1 / 3, -10, 1, 0)
		victoryChips[def.id] = { set = function(selected)
			chip.setColor(if selected then "confirm" else "inactive")
		end }
	end
	victoryInfo = caption(battleSection, "")
	invitesToggle = switch({
		parent = battleSection,
		label = "Accept battle invites",
		description = "Allows challenges from friends. Is saved.",
		value = true,
		layoutOrder = nextOrder(),
		onChanged = function(value)
			setInvites(value)
		end,
	})
	caption(battleSection, "You manage trade requests in the trade window.")
	selectPage(1)

	handle.open = function()
		win.open()
		-- STUDIO-TEST: Der Controller kann nach dem ersten Öffnen erst später laden; Wirkung hier erneut setzen.
		applyCompanions()
		paintVictory(State.getSetting("victoryAnimation"))
		refreshInvites()
		-- Lautstärke kann sich ausserhalb geändert haben (SoundController.setVolume).
		for kind, slider in volumeSliders do
			slider.set(currentVolume(kind))
		end
	end
	handle.close = function()
		win.close()
	end
	handle.isOpen = win.isOpen
	return handle
end
