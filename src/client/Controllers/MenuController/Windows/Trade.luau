--!nonstrict
--[[
	Windows/Trade.luau – Handelsfenster (Agent 28).

	Zwei Teile in einem Fenster:
	  1. Anfragen: Spieler im Server, eingehende/ausgehende Anfragen, Einstellung "Handelsanfragen annehmen", Verlauf.
	  2. Handel: eigenes Angebot und Angebot des Partners (Dino-Karten), "Bereit", Sperrzeit-Countdown, "Bestätigen"
	     (beide müssen), "Abbrechen".

	Der Server entscheidet alles (docs/systeme/Trade.md). Die UI zeichnet jeden `SessionState` einfach neu.
	"Bereit" und "Bestätigen" schicken immer die `revision` aus dem zuletzt empfangenen Zustand mit.

	Remotes (System Trade): SendRequest, CancelRequest, RespondRequest, AddDino, RemoveDino, SetReady, Confirm, Cancel,
	SetRequestsEnabled, GetState, GetHistory; Events RequestReceived, RequestClosed, SessionState, SessionClosed, Notice.

	Dieses Fenster wird beim Start vorgebaut (MenuController: PRELOAD), damit Anfragen auch ankommen, wenn es nie
	geöffnet wurde. Eingehende Anfragen erscheinen als Dialog (Annehmen / Ablehnen).
	Öffnen: ctx.open("Trade")
]]

local Players = game:GetService("Players")

local SETTINGS = {
	--- Countdown-Anzeige: Aktualisierung in Sekunden.
	tickSeconds = 0.2,
	--- Dialog für eingehende Anfragen automatisch schliessen, wenn die Anfrage abläuft (Sicherheitsaufschlag in s).
	requestDialogGrace = 0,
	--- Standard, falls der Server maxPerSide nicht schickt.
	defaultMaxPerSide = 12,
	panelGap = 10,
	bottomBarHeight = 52,
	--- Höhe der scrollbaren Liste in Hinweisfenstern (Verlauf, Abschluss), in virtuellen Pixeln.
	dialogListHeight = 300,
}

return function(ctx)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local State = ctx.State
	local Remotes = ctx.Remotes
	local Util = ctx.Util
	local CardGrid = ctx.CardGrid

	local compact = Kit.isCompact()
	local localPlayer = Players.LocalPlayer

	-- Zustand
	local requestsEnabled = true
	local incoming: { [number]: any } = {} -- fromUserId -> { request, expiresAtClock, dialog }
	local outgoing = nil -- { request, expiresAtClock }
	local session = nil
	local sessionClock = 0 -- os.clock() beim Empfang des Zustands
	local maxPerSide = SETTINGS.defaultMaxPerSide
	local busy = false -- eine Anfrage an den Server läuft
	local tickToken = 0
	local lastClosedResult = nil

	local win = nil
	local handle = {}
	local lobbyFrame = nil
	local sessionFrame = nil
	local playerList = nil
	local incomingList = nil
	local outgoingBox = nil
	local requestsToggle = nil
	local bannerLabel = nil
	local youTitle, partnerTitle = nil, nil
	local youGrid, partnerGrid = nil, nil
	local youStatus, partnerStatus = nil, nil
	local readyButton, confirmButton, addButton, cancelButton = nil, nil, nil, nil
	local picker = nil -- { window, grid, ... }

	local function incomingCount(): number
		local n = 0
		for _ in incoming do
			n += 1
		end
		return n
	end

	local function updateBadge()
		if ctx.setBadge then
			local count = incomingCount()
			if session then
				ctx.setBadge("Trade", "!")
			elseif count > 0 then
				ctx.setBadge("Trade", tostring(count))
			else
				ctx.setBadge("Trade", nil)
			end
		end
	end

	---------------------------------------------------------------------------
	-- Hilfen
	---------------------------------------------------------------------------
	local function toCardDino(d, index)
		return {
			uid = d.uid or `{d.dinoId}|{d.variant}|{index}`,
			dinoId = d.dinoId,
			name = d.name,
			rarity = d.rarity,
			variant = d.variant or "None",
			level = d.level,
			fossilized = d.fossilized,
			isHybrid = d.isHybrid,
			inTeam = d.inTeam,
			companion = d.isCompanion,
			inPark = d.inPark,
		}
	end

	local function mapDinos(list)
		local result = {}
		for index, d in list or {} do
			table.insert(result, toCardDino(d, index))
		end
		return result
	end

	local function dinoLine(d): string
		local text = `{d.name or d.dinoId} ({d.rarityName or Theme.rarityName(d.rarity)}`
		if d.variant and d.variant ~= "None" then
			text ..= `, {d.variantName or d.variant}`
		end
		text ..= `, Lv {d.level or 1})`
		return text
	end

	local function call(name: string, ...)
		local ok, response = Remotes.invoke("Trade", name, ...)
		if ok and type(response) == "table" then
			return response
		end
		return nil
	end

	--- Ruft einen Handels-Befehl auf und zeigt bei Fehler den Server-Text. Rückgabe: Antwort oder nil.
	local function command(name: string, ...)
		local response = call(name, ...)
		if response == nil then
			Kit.toast("Handel gerade nicht erreichbar.", "error")
			return nil
		end
		if response.ok ~= true then
			Kit.toast(Util.messageOf(response), "warning")
		end
		return response
	end

	---------------------------------------------------------------------------
	-- Anfragen
	---------------------------------------------------------------------------
	local renderLobby
	local renderSession
	local showMode

	local function respond(fromUserId: number, accept: boolean)
		local entry = incoming[fromUserId]
		if entry and entry.dialog then
			entry.dialog.close()
			entry.dialog = nil
		end
		task.spawn(function()
			local response = command("RespondRequest", fromUserId, accept)
			incoming[fromUserId] = nil
			updateBadge()
			if renderLobby then
				renderLobby()
			end
			if response and response.ok == true and accept then
				-- Der Handel öffnet sich über SessionState.
				Kit.toast("Handel gestartet.", "success")
			end
		end)
	end

	local function showRequestDialog(request)
		if State.getSetting("notifications") == false then
			return
		end
		local entry = incoming[request.fromUserId]
		if entry == nil or entry.dialog ~= nil then
			return
		end
		local who = request.fromDisplayName or request.fromName or "Ein Spieler"
		if request.fromName and request.fromDisplayName and request.fromName ~= request.fromDisplayName then
			who = `{request.fromDisplayName} (@{request.fromName})`
		end
		entry.dialog = Kit.confirm({
			title = "Handelsanfrage",
			message = `{who} möchte mit dir handeln. Du kannst vorher in Ruhe prüfen, nichts passiert ohne deine Bestätigung.`,
			confirmText = "Annehmen",
			cancelText = "Ablehnen",
			kind = "success",
			onConfirm = function()
				entry.dialog = nil
				respond(request.fromUserId, true)
			end,
			onCancel = function()
				entry.dialog = nil
				respond(request.fromUserId, false)
			end,
		})
		task.delay((request.expiresIn or 30) + SETTINGS.requestDialogGrace, function()
			local current = incoming[request.fromUserId]
			if current == entry and entry.dialog then
				entry.dialog.close()
				entry.dialog = nil
			end
		end)
	end

	local function addIncoming(request)
		if type(request) ~= "table" or type(request.fromUserId) ~= "number" then
			return
		end
		incoming[request.fromUserId] = {
			request = request,
			expiresAtClock = os.clock() + (request.expiresIn or 30),
			dialog = nil,
		}
		updateBadge()
		Kit.toast(`Handelsanfrage von {request.fromDisplayName or request.fromName or "einem Spieler"}.`, "info", 5)
		showRequestDialog(request)
		if renderLobby and win and win.isOpen() then
			renderLobby()
		end
	end

	local function removeRequest(info)
		if type(info) ~= "table" then
			return
		end
		local userId = info.userId
		if info.direction == "incoming" then
			local entry = incoming[userId]
			if entry and entry.dialog then
				entry.dialog.close()
			end
			incoming[userId] = nil
		else
			outgoing = nil
		end
		updateBadge()
		if type(info.message) == "string" and info.message ~= "" then
			Kit.toast(info.message, if info.reason == "accepted" then "success" else "info")
		end
		if renderLobby and win and win.isOpen() then
			renderLobby()
		end
	end

	---------------------------------------------------------------------------
	-- Lobby-Ansicht (Anfragen)
	---------------------------------------------------------------------------
	local function otherPlayers()
		local list = {}
		for _, player in Players:GetPlayers() do
			if player ~= localPlayer then
				table.insert(list, player)
			end
		end
		table.sort(list, function(a, b)
			return string.lower(a.DisplayName) < string.lower(b.DisplayName)
		end)
		return list
	end

	renderLobby = function()
		if playerList == nil then
			return
		end
		-- Spieler
		Kit.clear(playerList)
		local players = otherPlayers()
		if #players == 0 then
			Kit.label({
				parent = playerList,
				text = "Gerade ist kein anderer Spieler im Server.",
				color = Theme.colors.textDim,
				layoutOrder = 1,
			})
		end
		for index, player in players do
			local row = Kit.new("Frame", {
				Name = "Player_" .. player.UserId,
				Size = UDim2.new(1, 0, 0, 52),
				LayoutOrder = index,
				BackgroundColor3 = Theme.colors.panel,
				BackgroundTransparency = 0,
				corner = Theme.corner.s + 2,
			}, playerList)
			Kit.new("TextLabel", {
				Position = UDim2.fromOffset(10, 6),
				Size = UDim2.new(1, -170, 0, 22),
				Text = player.DisplayName,
				Font = Theme.font.bold,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}, row)
			Kit.new("TextLabel", {
				Position = UDim2.fromOffset(10, 28),
				Size = UDim2.new(1, -170, 0, 18),
				Text = "@" .. player.Name,
				TextSize = Theme.textSize.small,
				TextColor3 = Theme.colors.textDim,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}, row)
			local pending = outgoing ~= nil and outgoing.request.toUserId == player.UserId
			local blocked = outgoing ~= nil and not pending
			Kit.button({
				parent = row,
				text = if pending then "Wartet ..." elseif blocked then "Anfrage offen" else "Handel anfragen",
				style = if pending or blocked then "secondary" else "primary",
				width = 150,
				height = 38,
				position = UDim2.new(1, -8, 0.5, 0),
				anchor = Vector2.new(1, 0.5),
				enabled = not pending and not blocked,
				textSize = Theme.textSize.small + 1,
				onClick = function()
					task.spawn(function()
						local response = command("SendRequest", player.UserId)
						if response and response.ok == true then
							if type(response.request) == "table" then
								outgoing = { request = response.request, expiresAtClock = os.clock() + (response.request.expiresIn or 30) }
							end
							Kit.toast(Util.messageOf(response, "Anfrage gesendet."), "success")
							renderLobby()
						end
					end)
				end,
			})
		end

		-- Eingehende Anfragen
		Kit.clear(incomingList)
		local order = 0
		for userId, entry in incoming do
			order += 1
			local request = entry.request
			local row = Kit.new("Frame", {
				Size = UDim2.new(1, 0, 0, 74),
				LayoutOrder = order,
				BackgroundColor3 = Theme.colors.panel,
				BackgroundTransparency = 0,
				corner = Theme.corner.s + 2,
			}, incomingList)
			Kit.new("TextLabel", {
				Position = UDim2.fromOffset(10, 6),
				Size = UDim2.new(1, -20, 0, 22),
				Text = `{request.fromDisplayName or request.fromName} möchte handeln`,
				Font = Theme.font.bold,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}, row)
			local buttons = Kit.new("Frame", {
				Position = UDim2.fromOffset(10, 32),
				Size = UDim2.new(1, -20, 0, 36),
				list = { dir = "H", gap = 8 },
			}, row)
			Kit.button({
				parent = buttons,
				text = "Annehmen",
				style = "success",
				width = 120,
				height = 36,
				layoutOrder = 1,
				onClick = function()
					respond(userId, true)
				end,
			})
			Kit.button({
				parent = buttons,
				text = "Ablehnen",
				style = "danger",
				width = 120,
				height = 36,
				layoutOrder = 2,
				onClick = function()
					respond(userId, false)
				end,
			})
		end
		if order == 0 then
			Kit.label({
				parent = incomingList,
				text = "Keine eingehenden Anfragen.",
				color = Theme.colors.textDim,
				layoutOrder = 1,
			})
		end

		-- Ausgehende Anfrage
		Kit.clear(outgoingBox)
		if outgoing then
			outgoingBox.Visible = true
			local request = outgoing.request
			Kit.new("TextLabel", {
				Position = UDim2.fromOffset(10, 0),
				Size = UDim2.new(1, -170, 1, 0),
				Text = `Anfrage an {request.toDisplayName or request.toName} läuft ...`,
				TextWrapped = true,
				TextSize = Theme.textSize.small + 1,
			}, outgoingBox)
			Kit.button({
				parent = outgoingBox,
				text = "Zurückziehen",
				style = "secondary",
				width = 150,
				height = 34,
				position = UDim2.new(1, -8, 0.5, 0),
				anchor = Vector2.new(1, 0.5),
				textSize = Theme.textSize.small + 1,
				onClick = function()
					task.spawn(function()
						local response = command("CancelRequest")
						if response and response.ok == true then
							outgoing = nil
							renderLobby()
						end
					end)
				end,
			})
		else
			outgoingBox.Visible = false
		end
		if requestsToggle then
			requestsToggle.set(requestsEnabled)
		end
	end

	--- Hinweisfenster mit scrollbarer Liste (lange Listen schieben den OK-Knopf sonst aus dem Bild).
	local function showLines(title: string, lines: { string })
		local height = math.min(SETTINGS.dialogListHeight, math.floor(Kit.getViewport().Y * 0.5))
		Kit.alert({
			title = title,
			width = 520,
			build = function(container)
				local box = Kit.scrollList({
					parent = container,
					size = UDim2.new(1, 0, 0, height),
					gap = 4,
					pad = { r = 6 },
				})
				for index, text in lines do
					Kit.label({
						parent = box,
						text = text,
						textSize = Theme.textSize.small + 1,
						color = Theme.colors.textDim,
						layoutOrder = index,
					})
				end
			end,
		})
	end

	local function showHistory()
		task.spawn(function()
			local response = call("GetHistory")
			if response == nil or response.ok ~= true then
				Kit.toast("Der Verlauf ist gerade nicht erreichbar.", "warning")
				return
			end
			local lines = {}
			for _, entry in response.history or {} do
				local given = {}
				for _, d in entry.given or {} do
					table.insert(given, dinoLine(d))
				end
				local received = {}
				for _, d in entry.received or {} do
					table.insert(received, dinoLine(d))
				end
				table.insert(lines, `{Util.agoText(entry.at)} mit {entry.partnerName or "?"}:`)
				table.insert(lines, `  Gegeben: {if #given > 0 then table.concat(given, ", ") else "nichts"}`)
				table.insert(lines, `  Bekommen: {if #received > 0 then table.concat(received, ", ") else "nichts"}`)
			end
			if #lines == 0 then
				lines = { "Noch keine Handel." }
			end
			showLines("Letzte Handel", lines)
		end)
	end

	---------------------------------------------------------------------------
	-- Dino-Auswahl für das eigene Angebot
	---------------------------------------------------------------------------
	local function offeredUids(): { [string]: boolean }
		local set = {}
		if session and session.you then
			for _, d in session.you.dinos or {} do
				if d.uid then
					set[d.uid] = true
				end
			end
		end
		return set
	end

	local function openPicker()
		if picker == nil then
			local window = Kit.window({
				title = "Dino zum Angebot hinzufügen",
				name = "TradePicker",
				layer = "overlay",
				width = 760,
				height = 560,
			})
			local grid = CardGrid.new(ctx, {
				parent = window.content,
				size = UDim2.fromScale(1, 1),
				small = true,
				emptyText = "Keine Dinos im Inventar.",
				onClick = function(dino)
					if offeredUids()[dino.uid] then
						return
					end
					task.spawn(function()
						command("AddDino", dino.uid)
					end)
				end,
				isSelected = function(item)
					return offeredUids()[item.uid] == true
				end,
				isDimmed = function(item)
					return item.companion == true or item.inPark == true or item.inTrade == true
				end,
			})
			picker = { window = window, grid = grid }
		end
		local list = table.clone(State.getDinos())
		picker.grid.setItems(list)
		picker.window.open()
		task.spawn(State.refreshInventory)
	end

	---------------------------------------------------------------------------
	-- Handels-Ansicht
	---------------------------------------------------------------------------
	local function remainingText(): (string, boolean)
		if session == nil then
			return "", false
		end
		local phase = session.phase
		if phase == "Editing" then
			return "Legt Dinos ins Angebot und drückt \"Bereit\". Ihr könnt jederzeit abbrechen.", false
		elseif phase == "Locked" then
			local left = math.max(0, (session.lockEndsAt or 0) - workspace:GetServerTimeNow())
			return `Beide bereit. Sperrzeit: noch {math.ceil(left)} s (zum Prüfen)`, true
		elseif phase == "Confirming" then
			local left = math.max(0, (session.confirmRemaining or 0) - (os.clock() - sessionClock))
			return `Bitte bestätigen: noch {math.ceil(left)} s`, true
		elseif phase == "Executing" then
			return "Der Handel wird ausgeführt ...", false
		end
		return "", false
	end

	local function updateBanner()
		if bannerLabel == nil or session == nil then
			return
		end
		local text, urgent = remainingText()
		if session.isGift then
			text ..= "   |   Geschenk: eine Seite bekommt nichts zurück!"
		end
		if session.you and session.you.hasSpace == false then
			text ..= "   |   Dein Inventar hat zu wenig Platz."
		end
		if session.partner and session.partner.hasSpace == false then
			text ..= `   |   {session.partner.displayName or "Partner"} hat zu wenig Platz.`
		end
		bannerLabel.Text = text
		bannerLabel.TextColor3 = if urgent then Theme.colors.warning else Theme.colors.text
	end

	local function sideStatus(side): string
		local parts = {}
		if side.ready then
			table.insert(parts, "Bereit")
		end
		if side.confirmed then
			table.insert(parts, "Bestätigt")
		end
		if #parts == 0 then
			return "wählt noch"
		end
		return table.concat(parts, ", ")
	end

	renderSession = function()
		if sessionFrame == nil or session == nil then
			return
		end
		local you = session.you or {}
		local partner = session.partner or {}
		local phase = session.phase
		maxPerSide = session.maxPerSide or maxPerSide
		youTitle.Text = `Dein Angebot ({you.count or #(you.dinos or {})} / {maxPerSide})`
		partnerTitle.Text = `{partner.displayName or partner.name or "Partner"} ({partner.count or #(partner.dinos or {})} / {maxPerSide})`
		youStatus.Text = sideStatus(you)
		youStatus.TextColor3 = if you.ready or you.confirmed then Theme.colors.success else Theme.colors.textDim
		partnerStatus.Text = sideStatus(partner)
		partnerStatus.TextColor3 = if partner.ready or partner.confirmed then Theme.colors.success else Theme.colors.textDim
		youGrid.setItems(mapDinos(you.dinos), true)
		partnerGrid.setItems(mapDinos(partner.dinos), true)
		if picker then
			picker.grid.refreshStates()
		end

		local editing = phase == "Editing"
		Kit.setButton(addButton, { enabled = editing })
		Kit.setButton(readyButton, {
			text = if you.ready then "Bereit zurücknehmen" else "Bereit",
			style = if you.ready then "secondary" else "success",
			enabled = phase == "Editing" or ((phase == "Locked" or phase == "Confirming") and you.ready == true),
		})
		local canConfirm = phase == "Confirming" and not you.confirmed
		Kit.setButton(confirmButton, {
			text = if you.confirmed then "Warte auf Partner ..." else "Bestätigen",
			enabled = canConfirm,
			style = "primary",
		})
		Kit.setButton(cancelButton, { enabled = phase ~= "Executing" })
		updateBanner()
	end

	local function applySession(newSession)
		session = newSession
		sessionClock = os.clock()
		updateBadge()
		if win then
			showMode()
		end
	end

	showMode = function()
		if lobbyFrame == nil then
			return
		end
		local inSession = session ~= nil
		lobbyFrame.Visible = not inSession
		sessionFrame.Visible = inSession
		if inSession then
			renderSession()
		else
			renderLobby()
		end
	end

	---------------------------------------------------------------------------
	-- Aufbau
	---------------------------------------------------------------------------
	win = Kit.window({
		title = "Handel",
		icon = "trade",
		name = "Trade",
		width = 980,
		height = 640,
		onOpen = function()
			task.spawn(function()
				local response = call("GetState")
				if response and response.ok ~= false then
					requestsEnabled = response.requestsEnabled ~= false
					maxPerSide = response.maxPerSide or maxPerSide
					for userId, entry in incoming do
						if entry.dialog then
							entry.dialog.close()
						end
						incoming[userId] = nil
					end
					for _, request in response.incoming or {} do
						if type(request) == "table" and type(request.fromUserId) == "number" then
							incoming[request.fromUserId] = {
								request = request,
								expiresAtClock = os.clock() + (request.expiresIn or 30),
							}
						end
					end
					if type(response.outgoing) == "table" and response.outgoing.toUserId then
						outgoing = { request = response.outgoing, expiresAtClock = os.clock() + (response.outgoing.expiresIn or 30) }
					else
						outgoing = nil
					end
					applySession(response.session)
				end
				showMode()
			end)
		end,
		onClose = function()
			if picker then
				picker.window.close()
			end
			if session then
				Kit.toast("Der Handel läuft noch. Öffne \"Handel\" wieder oder brich ihn ab.", "info", 5)
			end
		end,
	})
	local content = win.content

	-- Verlauf-Knopf in der Titelleiste
	Kit.button({
		parent = win.headerRight,
		text = "Verlauf",
		style = "ghost",
		width = 100,
		height = 36,
		textSize = Theme.textSize.small + 1,
		onClick = showHistory,
	})

	-- Lobby
	lobbyFrame = Kit.new("Frame", { Name = "Lobby", Size = UDim2.fromScale(1, 1) }, content)
	local leftWidth = if compact then 0.5 else 0.52
	Kit.new("TextLabel", {
		Size = UDim2.new(leftWidth, -6, 0, 26),
		Text = "Spieler im Server",
		Font = Theme.font.black,
		TextSize = Theme.textSize.large,
	}, lobbyFrame)
	playerList = Kit.scrollList({
		parent = lobbyFrame,
		position = UDim2.fromOffset(0, 32),
		size = UDim2.new(leftWidth, -6, 1, -32),
		gap = 6,
		pad = { r = 6 },
	})
	local right = Kit.new("Frame", {
		Name = "Right",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(1 - leftWidth, -6, 1, 0),
	}, lobbyFrame)
	Kit.new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 26),
		Text = "Anfragen",
		Font = Theme.font.black,
		TextSize = Theme.textSize.large,
	}, right)
	outgoingBox = Kit.new("Frame", {
		Name = "Outgoing",
		Position = UDim2.fromOffset(0, 32),
		Size = UDim2.new(1, 0, 0, 46),
		BackgroundColor3 = Theme.colors.panelDark,
		BackgroundTransparency = 0,
		corner = Theme.corner.s + 2,
		Visible = false,
	}, right)
	incomingList = Kit.scrollList({
		parent = right,
		position = UDim2.fromOffset(0, 84),
		size = UDim2.new(1, 0, 1, -84 - 62),
		gap = 6,
		pad = { r = 6 },
	})
	requestsToggle = Kit.toggle({
		parent = right,
		label = "Handelsanfragen annehmen",
		value = true,
		onChanged = function(value)
			task.spawn(function()
				local response = call("SetRequestsEnabled", value)
				if response and response.ok == true then
					requestsEnabled = value
				else
					Kit.toast(Util.messageOf(response, "Das konnte nicht gespeichert werden."), "warning")
					requestsToggle.set(requestsEnabled)
				end
			end)
		end,
	})
	requestsToggle.frame.AnchorPoint = Vector2.new(0, 1)
	requestsToggle.frame.Position = UDim2.fromScale(0, 1)

	-- Handel
	sessionFrame = Kit.new("Frame", { Name = "Session", Size = UDim2.fromScale(1, 1), Visible = false }, content)
	bannerLabel = Kit.new("TextLabel", {
		Name = "Banner",
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundColor3 = Theme.colors.panelDark,
		BackgroundTransparency = 0,
		Text = "",
		TextSize = Theme.textSize.small + 1,
		Font = Theme.font.bold,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		corner = Theme.corner.s + 2,
	}, sessionFrame)
	local panelsTop = 46
	local bottom = SETTINGS.bottomBarHeight
	local function buildSide(anchorLeft: boolean)
		local panel = Kit.new("Frame", {
			Name = if anchorLeft then "YouPanel" else "PartnerPanel",
			AnchorPoint = Vector2.new(if anchorLeft then 0 else 1, 0),
			Position = UDim2.new(if anchorLeft then 0 else 1, 0, 0, panelsTop),
			Size = UDim2.new(0.5, -SETTINGS.panelGap / 2, 1, -(panelsTop + bottom + 6)),
			BackgroundColor3 = Theme.colors.panel,
			BackgroundTransparency = 0,
			corner = Theme.corner.m,
			stroke = Theme.colors.stroke,
		}, sessionFrame)
		local title = Kit.new("TextLabel", {
			Position = UDim2.fromOffset(10, 4),
			Size = UDim2.new(0.6, -10, 0, 24),
			Text = "",
			Font = Theme.font.bold,
			TextSize = Theme.textSize.body,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, panel)
		local status = Kit.new("TextLabel", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 4),
			Size = UDim2.new(0.4, -10, 0, 24),
			Text = "",
			TextXAlignment = Enum.TextXAlignment.Right,
			TextSize = Theme.textSize.small + 1,
			Font = Theme.font.bold,
		}, panel)
		local grid = CardGrid.new(ctx, {
			parent = panel,
			position = UDim2.fromOffset(6, 32),
			size = UDim2.new(1, -12, 1, -38),
			small = true,
			pageSize = 12,
			keyOf = function(item)
				return item.uid
			end,
			emptyText = if anchorLeft then "Dein Angebot ist leer." else "Noch nichts angeboten.",
			onClick = if anchorLeft
				then function(item)
					if session and session.phase == "Editing" then
						task.spawn(function()
							command("RemoveDino", item.uid)
						end)
					end
				end
				else nil,
		})
		return title, status, grid
	end
	youTitle, youStatus, youGrid = buildSide(true)
	partnerTitle, partnerStatus, partnerGrid = buildSide(false)

	local bar = Kit.new("Frame", {
		Name = "Bar",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, bottom),
		list = { dir = "H", gap = 8, ha = "Center", va = "Center" },
	}, sessionFrame)
	addButton = Kit.button({
		parent = bar,
		text = "Dino hinzufügen",
		style = "info",
		width = if compact then 130 else 170,
		height = 44,
		layoutOrder = 1,
		textSize = Theme.textSize.small + 1,
		onClick = openPicker,
	})
	readyButton = Kit.button({
		parent = bar,
		text = "Bereit",
		style = "success",
		width = if compact then 130 else 170,
		height = 44,
		layoutOrder = 2,
		textSize = Theme.textSize.small + 1,
		onClick = function()
			if session == nil then
				return
			end
			local want = not (session.you and session.you.ready)
			local revision = session.revision
			task.spawn(function()
				command("SetReady", want, revision)
			end)
		end,
	})
	confirmButton = Kit.button({
		parent = bar,
		text = "Bestätigen",
		style = "primary",
		width = if compact then 130 else 170,
		height = 44,
		layoutOrder = 3,
		enabled = false,
		textSize = Theme.textSize.small + 1,
		onClick = function()
			if session == nil then
				return
			end
			local revision = session.revision
			task.spawn(function()
				command("Confirm", revision)
			end)
		end,
	})
	cancelButton = Kit.button({
		parent = bar,
		text = "Abbrechen",
		style = "danger",
		width = if compact then 120 else 150,
		height = 44,
		layoutOrder = 4,
		textSize = Theme.textSize.small + 1,
		onClick = function()
			task.spawn(function()
				command("Cancel")
			end)
		end,
	})

	---------------------------------------------------------------------------
	-- Ereignisse vom Server
	---------------------------------------------------------------------------
	Remotes.listen("Trade", "RequestReceived", addIncoming)
	Remotes.listen("Trade", "RequestClosed", removeRequest)
	Remotes.listen("Trade", "SessionState", function(state)
		if type(state) ~= "table" then
			return
		end
		local wasInSession = session ~= nil
		applySession(state)
		if not wasInSession then
			-- Handel hat begonnen: Fenster öffnen (schliesst andere Menüs).
			outgoing = nil
			for userId, entry in incoming do
				if entry.dialog then
					entry.dialog.close()
				end
				incoming[userId] = nil
			end
			updateBadge()
			ctx.open("Trade")
		end
	end)
	Remotes.listen("Trade", "SessionClosed", function(info)
		applySession(nil)
		if type(info) ~= "table" then
			return
		end
		if info.result == "completed" then
			local lines = { Util.messageOf(info, "Der Handel ist abgeschlossen.") }
			if type(info.given) == "table" and #info.given > 0 then
				table.insert(lines, "Du hast gegeben:")
				for _, d in info.given do
					table.insert(lines, "  " .. dinoLine(d))
				end
			end
			if type(info.received) == "table" and #info.received > 0 then
				table.insert(lines, "Du hast bekommen:")
				for _, d in info.received do
					table.insert(lines, "  " .. dinoLine(d))
				end
			end
			showLines("Handel abgeschlossen", lines)
			task.spawn(State.refreshInventory)
		else
			Kit.toast(Util.messageOf(info, "Der Handel wurde beendet."), if info.result == "pending" then "warning" else "info", 6)
		end
		lastClosedResult = info
		if picker then
			picker.window.close()
		end
	end)
	Remotes.listen("Trade", "Notice", function(info)
		if type(info) == "table" and type(info.message) == "string" then
			Kit.toast(info.message, "info", 5)
		end
	end)

	Players.PlayerAdded:Connect(function()
		if win.isOpen() and session == nil then
			renderLobby()
		end
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(function()
			if win.isOpen() and session == nil then
				renderLobby()
			end
		end)
	end)
	State.on("inventory", function()
		if win.isOpen() and picker and picker.window.isOpen() then
			picker.grid.setItems(table.clone(State.getDinos()), true)
		end
	end)

	handle.open = function()
		win.open()
		showMode()
		tickToken += 1
		local mine = tickToken
		task.spawn(function()
			while win.isOpen() and mine == tickToken do
				if session then
					updateBanner()
				end
				task.wait(SETTINGS.tickSeconds)
			end
		end)
	end
	handle.close = win.close
	handle.isOpen = win.isOpen
	return handle
end
