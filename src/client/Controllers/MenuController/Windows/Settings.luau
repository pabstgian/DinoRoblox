--!nonstrict
--[[
	Windows/Settings.luau – Einstellungen (Agent 28).

	Alle Einstellungen gelten nur für diese Sitzung: Es gibt keinen Server-Speicher für Anzeige-Einstellungen
	(nur Handelsanfragen und Siegesanimation haben eine eigene Server-Seite). Die Standardwerte stehen in
	State.luau (DEFAULT_SETTINGS) und sind zugleich die Werte beim Spielstart.

	Wirkung:
	  Lautstärke (Gesamt, Musik, Effekte)
	                          State-Einstellungen "masterVolume", "musicVolume", "sfxVolume" (0..1, Schlüssel aus
	                          Config/Sounds.settingsKeys). Der SoundController hört auf State.on("settings") und
	                          setzt die SoundGroups sofort (live, auch während des Ziehens am Regler).
	                          Standard: Config/Sounds.defaultVolume (Gesamt 1.0, Musik 0.5, Effekte 0.9).
	  Menü-Grösse             Kit.Settings.targetHeight* (Zielhöhe = Standard / Faktor) + Kit.refreshLayout()
	  3D-Vorschau in Karten   Kit.Settings.use3D (gilt für neu gebaute Karten; Liste neu öffnen)
	  Tooltips                Kit.Settings.tooltips
	  Benachrichtigungen      State-Einstellung "notifications" (Meldungen der Menüs; Kampf und Ziehen haben eigene)
	  Pets anzeigen           CompanionController.setEnabled / setShowOthers (falls der Controller da ist)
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
	{ kind = "master", label = "🔊 Gesamt" },
	{ kind = "music", label = "🎵 Musik" },
	{ kind = "sfx", label = "💥 Effekte" },
}

local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
	local Theme = ctx.Theme
	local State = ctx.State
	local Remotes = ctx.Remotes
	local Util = ctx.Util
	local BattleConfig = ctx.Config.Battle

	-- Ausgangswerte der Zielhöhe (vor jeder Änderung durch diese Einstellung)
	local basePc = Kit.Settings.targetHeightPc
	local baseTouch = Kit.Settings.targetHeightTouch

	local win = Kit.window({
		title = "Einstellungen",
		icon = "settings",
		name = "Settings",
		width = 640,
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
				Kit.toast(Util.messageOf(response, "Siegesanimation gespeichert."), "success")
			else
				paintVictory(State.getSetting("victoryAnimation"))
				Kit.toast(Util.messageOf(ok and response or nil, "Das ging gerade nicht."), "warning")
			end
			if victoryInfo then
				local current = State.getSetting("victoryAnimation")
				victoryInfo.Text = if current ~= "" then "Gespeichert." else ""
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
				Kit.toast(Util.messageOf(response, "Gespeichert."), "success")
			else
				if invitesToggle then
					invitesToggle.set(not enabled)
				end
				Kit.toast(Util.messageOf(ok and response or nil, "Das ging gerade nicht."), "warning")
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
	local list = Kit.scrollList({
		parent = win.content,
		size = UDim2.fromScale(1, 1),
		gap = 8,
		pad = { r = 8, b = 8 },
	})
	local order = 0
	local function nextOrder()
		order += 1
		return order
	end

	Kit.label({
		parent = list,
		text = "Gilt für diese Sitzung. Beim nächsten Start gelten wieder die Standardwerte.",
		textSize = Theme.textSize.small + 1,
		color = Theme.colors.textDim,
		layoutOrder = nextOrder(),
	})

	--- UI-Stil-Runde 08.12.2026: Abschnitt = Überschrift mit Symbol + Panel mit Rand (Regler und Schalter darin).
	local function section(icon: string, title: string): Frame
		Kit.header(list, `{icon} {title}`, nextOrder())
		return Kit.new("Frame", {
			Name = "Section",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = nextOrder(),
			-- dunkler als die Zeilen (Kit.toggle/Kit.slider sind selbst Panels in Theme.colors.panel)
			BackgroundColor3 = Theme.colors.panelDark,
			BackgroundTransparency = 0,
			corner = Theme.corner.m,
			stroke = { color = Theme.colors.stroke },
			pad = 10,
			list = { dir = "V", gap = 8 },
		}, list)
	end

	-- Fehler-Runde C: Lautstärke. Wirkt live über den SoundController (State.on("settings")).
	-- STUDIO-TEST: Regler ziehen, während Musik läuft (Musik leiser/lauter ohne Verzögerung); Effekte 0 = stumm,
	-- auch die Zieh-UI-Sounds (SoundService.DrawUISounds hängen an der Effekt-Gruppe).
	local soundSection = section(Theme.emoji("sound"), "Ton")
	for _, row in VOLUME_ROWS do
		local kind = row.kind
		volumeSliders[kind] = Kit.slider({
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

	local displaySection = section("🖥️", "Anzeige")
	Kit.slider({
		parent = displaySection,
		label = "🔍 Menü-Grösse",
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
	Kit.toggle({
		parent = displaySection,
		label = "🦖 3D-Vorschau in Karten",
		description = "Aus: Karten ohne 3D, schneller auf schwachen Handys. Gilt für neu geöffnete Listen.",
		value = State.getSetting("preview3D") ~= false,
		layoutOrder = nextOrder(),
		onChanged = function(value)
			State.setSetting("preview3D", value)
			Kit.Settings.use3D = value
		end,
	})
	Kit.toggle({
		parent = displaySection,
		label = "💬 Tooltips",
		description = "Kurze Erklärung bei Maus darauf oder langem Drücken.",
		value = State.getSetting("tooltips") ~= false,
		layoutOrder = nextOrder(),
		onChanged = function(value)
			State.setSetting("tooltips", value)
			Kit.Settings.tooltips = value
			if not value then
				Kit.hideTooltip()
			end
		end,
	})

	local notifySection = section("🔔", "Meldungen und Pets")
	Kit.toggle({
		parent = notifySection,
		label = "🔔 Benachrichtigungen",
		description = "Level-Aufstieg, Lexikon-Eintrag, Handelsanfrage ...",
		value = State.getSetting("notifications") ~= false,
		layoutOrder = nextOrder(),
		onChanged = function(value)
			State.setSetting("notifications", value)
		end,
	})
	Kit.toggle({
		parent = notifySection,
		label = "🦕 Pets anzeigen",
		description = "Aus: keine Pet-Dinos in der Welt (auch nicht deine eigenen).",
		value = State.getSetting("showOwnCompanions") ~= false,
		layoutOrder = nextOrder(),
		onChanged = function(value)
			State.setSetting("showOwnCompanions", value)
			applyCompanions()
		end,
	})
	Kit.toggle({
		parent = notifySection,
		label = "👥 Pets anderer Spieler",
		description = "Aus: nur deine eigenen. Spart Leistung in vollen Servern.",
		value = State.getSetting("showOtherCompanions") ~= false,
		layoutOrder = nextOrder(),
		onChanged = function(value)
			State.setSetting("showOtherCompanions", value)
			applyCompanions()
		end,
	})

	local battleSection = section(Theme.emoji("battle"), "Kampf")
	Kit.label({
		parent = battleSection,
		text = `{Theme.emoji("trophy")} Siegesanimation (wenn du gewinnst)`,
		textSize = Theme.textSize.small + 1,
		color = Theme.colors.textDim,
		layoutOrder = nextOrder(),
	})
	local victoryRow = Kit.new("Frame", {
		Name = "VictoryRow",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = nextOrder(),
		list = { dir = "H", gap = 6, wrap = true },
	}, battleSection)
	local current = State.getSetting("victoryAnimation")
	for index, def in BattleConfig.victoryAnimations do
		local chip = Kit.chip({
			parent = victoryRow,
			text = def.displayName,
			color = Theme.colors.accent,
			selected = current == def.id,
			layoutOrder = index,
			onToggle = function()
				chooseVictory(def.id)
			end,
		})
		victoryChips[def.id] = chip
	end
	victoryInfo = Kit.label({
		parent = battleSection,
		text = "",
		textSize = Theme.textSize.small,
		color = Theme.colors.textDim,
		layoutOrder = nextOrder(),
	})
	invitesToggle = Kit.toggle({
		parent = battleSection,
		label = "📨 Kampf-Einladungen annehmen",
		description = "Aus: Niemand kann dich zum Freundeskampf herausfordern. Wird gespeichert.",
		value = true,
		layoutOrder = nextOrder(),
		onChanged = function(value)
			setInvites(value)
		end,
	})
	Kit.label({
		parent = battleSection,
		text = `{Theme.emoji("trade")} Handelsanfragen schaltest du im Handelsfenster aus.`,
		textSize = Theme.textSize.small + 1,
		color = Theme.colors.textDim,
		layoutOrder = nextOrder(),
	})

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
