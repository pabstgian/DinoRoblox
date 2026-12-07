--!nonstrict
--[[
	Windows/Settings.luau – Einstellungen (Agent 28).

	Alle Einstellungen gelten nur für diese Sitzung: Es gibt keinen Server-Speicher für Anzeige-Einstellungen
	(nur Handelsanfragen und Siegesanimation haben eine eigene Server-Seite). Die Standardwerte stehen in
	State.luau (DEFAULT_SETTINGS) und sind zugleich die Werte beim Spielstart.

	Wirkung:
	  Menü-Grösse             Kit.Settings.targetHeight* (Zielhöhe = Standard / Faktor) + Kit.refreshLayout()
	  3D-Vorschau in Karten   Kit.Settings.use3D (gilt für neu gebaute Karten; Liste neu öffnen)
	  Tooltips                Kit.Settings.tooltips
	  Benachrichtigungen      State-Einstellung "notifications" (Meldungen der Menüs; Kampf und Ziehen haben eigene)
	  Begleiter anzeigen      CompanionController.setEnabled / setShowOthers (falls der Controller da ist)
	  Siegesanimation         Battle.SetVictoryAnimation (Server speichert pro Spieler)
	  Kampf-Einladungen       Battle.SetInvitesEnabled (Server speichert pro Spieler, Stand aus Battle.GetState)
	Handelsanfragen annehmen steht im Handelsfenster (TradeService speichert es).

	Öffnen: ctx.open("Settings")
]]

-- Offene Werte (Standard, leicht änderbar)
local SETTINGS = {
	scaleMin = 0.8,
	scaleMax = 1.3,
	scaleStep = 0.05,
	--- Wartezeit, bis eine Änderung der Menü-Grösse angewendet wird (der Regler soll nicht bei jedem Pixel neu layouten).
	scaleApplyDelay = 0.15,
}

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
		text = "Diese Einstellungen gelten für diese Sitzung. Beim nächsten Spielstart gelten wieder die Standardwerte.",
		textSize = Theme.textSize.small + 1,
		color = Theme.colors.textDim,
		layoutOrder = nextOrder(),
	})

	Kit.header(list, "Anzeige", nextOrder())
	Kit.slider({
		parent = list,
		label = "Menü-Grösse",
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
		parent = list,
		label = "3D-Vorschau in den Karten",
		description = "Aus: einfache Karten ohne 3D. Schneller auf schwachen Handys. Gilt für neu geöffnete Listen.",
		value = State.getSetting("preview3D") ~= false,
		layoutOrder = nextOrder(),
		onChanged = function(value)
			State.setSetting("preview3D", value)
			Kit.Settings.use3D = value
		end,
	})
	Kit.toggle({
		parent = list,
		label = "Tooltips",
		description = "Kurze Erklärungen, wenn du mit der Maus verweilst oder lange drückst.",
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

	Kit.header(list, "Meldungen und Begleiter", nextOrder())
	Kit.toggle({
		parent = list,
		label = "Benachrichtigungen",
		description = "Meldungen wie Level-Aufstieg, Lexikon-Eintrag oder Handelsanfrage.",
		value = State.getSetting("notifications") ~= false,
		layoutOrder = nextOrder(),
		onChanged = function(value)
			State.setSetting("notifications", value)
		end,
	})
	Kit.toggle({
		parent = list,
		label = "Begleiter anzeigen",
		description = "Aus: keine Begleiter-Dinos in der Welt (auch nicht deine eigenen).",
		value = State.getSetting("showOwnCompanions") ~= false,
		layoutOrder = nextOrder(),
		onChanged = function(value)
			State.setSetting("showOwnCompanions", value)
			applyCompanions()
		end,
	})
	Kit.toggle({
		parent = list,
		label = "Begleiter anderer Spieler",
		description = "Aus: nur deine eigenen Begleiter. Spart Leistung in vollen Servern.",
		value = State.getSetting("showOtherCompanions") ~= false,
		layoutOrder = nextOrder(),
		onChanged = function(value)
			State.setSetting("showOtherCompanions", value)
			applyCompanions()
		end,
	})

	Kit.header(list, "Kampf", nextOrder())
	Kit.label({
		parent = list,
		text = "Siegesanimation: Das zeigt der Kampf, wenn du gewinnst.",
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
	}, list)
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
		parent = list,
		text = "",
		textSize = Theme.textSize.small,
		color = Theme.colors.textDim,
		layoutOrder = nextOrder(),
	})
	invitesToggle = Kit.toggle({
		parent = list,
		label = "Kampf-Einladungen annehmen",
		description = "Aus: Niemand kann dich zum Freundeskampf herausfordern. Wird gespeichert.",
		value = true,
		layoutOrder = nextOrder(),
		onChanged = function(value)
			setInvites(value)
		end,
	})
	Kit.label({
		parent = list,
		text = "Handelsanfragen kannst du im Handelsfenster ausschalten.",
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
	end
	handle.close = function()
		win.close()
	end
	handle.isOpen = win.isOpen
	return handle
end
