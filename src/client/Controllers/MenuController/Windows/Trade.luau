--!nonstrict
--[[
	Windows/Trade.luau – Handelsfenster (Agent 28; Phase 2 UI im Stil "Sonniges Urzeittal": Agent INVENTAR,
	09.12.2026, nach Referenz 05_Handel).

	Eine Tafel "Handel" (Familie Sozial, grün) mit zwei Ansichten:
	  Lobby (kein Handel offen): links Spieler im Server (Avatar, Anzeigename, @Name, "Anfragen"), rechts Anfragen
	  (eigene laufende Anfrage mit "Zurück", eingehende mit Haken / X), unten "Anfragen an/aus" und "Verlauf".
	  Handel: zwei Hälften wie in der Referenz. Jede Hälfte: Avatar, Anzeigename, @Name, Status-Pille (Bereit,
	  Anzahl n/12) und das Inventar des Spielers als Kartenraster. Angebotene Dinos sind grün mit Haken und stehen
	  vorne. Links (du): Karte antippen legt den Dino ins Angebot oder nimmt ihn heraus; nicht erlaubte Dinos (Schutz,
	  Pet, Park, je nach Config/Trade) sind abgedunkelt. Rechts (Partner): nur ansehen; die Liste kommt vom Server
	  (Trade.GetPartnerDinos: Dinos, die der Partner anbieten darf). In der Mitte der Tausch-Pfeil.
	  Fuss: "Annehmen" (grün, = Bereit; danach "Warte ..." und nochmal tippen = zurücknehmen), "Ablehnen" (rot,
	  bricht den Handel ab, nichts wird übertragen).
	Sind beide bereit, sperrt der Server das Angebot (Locked, Countdown) und öffnet sich das Prüf-Fenster: beide
	Seiten gross ("Du gibst" / "Du bekommst"), Countdown, "Bestätigen" (erst nach der Sperrzeit) und "Zurück"
	(nimmt Bereit zurück). Danach ändert sich nichts mehr; der Server führt den Tausch aus.

	Der Server entscheidet alles (docs/systeme/Trade.md): keine Verdopplung, Abbruch überträgt nichts. Die UI zeichnet
	jeden SessionState neu; "Annehmen" (SetReady) und "Bestätigen" (Confirm) schicken die zuletzt empfangene
	`revision` mit.

	Remotes (System Trade): SendRequest, CancelRequest, RespondRequest, AddDino, RemoveDino, SetReady, Confirm, Cancel,
	SetRequestsEnabled, GetState, GetHistory, GetPartnerDinos (neu, nur lesen); Events RequestReceived, RequestClosed,
	SessionState, SessionClosed, Notice.

	Dieses Fenster wird beim Start vorgebaut (MenuController: PRELOAD), damit Anfragen auch ankommen, wenn es nie
	geöffnet wurde. Eingehende Anfragen erscheinen als kleines Fenster (Annehmen / Ablehnen).
	Öffnen: ctx.open("Trade")
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIStyle = script.Parent.Parent.Parent.Parent.UIStyle
local NewKit = require(UIStyle.Kit)
local Theme = require(UIStyle.Theme)
local Screens = UIStyle.Screens.Inventar
local DinoCards = require(Screens.DinoCards)
local DinoGrid = require(Screens.DinoGrid)
local Dialog = require(Screens.Dialog)

local TradeConfig =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Trade") :: ModuleScript)

local SETTINGS = {
	--- Countdown-Anzeige: Aktualisierung in Sekunden.
	tickSeconds = 0.2,
	--- Fenster für eingehende Anfragen schliessen, wenn die Anfrage abläuft (Sicherheitsaufschlag in s).
	requestDialogGrace = 0,
	--- Standard, falls der Server maxPerSide nicht schickt.
	defaultMaxPerSide = 12,
	--- Wunschgrösse der Tafel (Panel.fit verkleinert auf kleinen Bildschirmen).
	panelSize = Vector2.new(780, 500), -- 11.12.2026: gleich gross wie der Shop (Wunsch des Nutzers)
	--- Handel: Abstand der Hälften (Platz für den Tausch-Pfeil), Kopfzeile je Seite (Avatar), Feld-Überschrift.
	middleGap = 56,
	middleGapCompact = 40,
	sideHead = 56,
	sideHeadCompact = 38,
	fieldLabel = 30,
	--- Wunschbreite der Karten (PC / Handy); PC ergibt 4 Spalten je Seite wie in der Referenz.
	cardWidth = 124,
	cardWidthCompact = 76,
	swapSize = 58,
	swapSizeCompact = 44,
	statusPill = Vector2.new(170, 34),
	statusPillCompact = Vector2.new(112, 26),
	footerWidth = 190, -- 11.12.2026: Fenster wie Shop (780 x 500), zwei Knöpfe nebeneinander
	footerWidthCompact = 170,
	--- Lobby
	lobbySplit = 0.55,
	lobbyTitle = 30,
	lobbyTitleCompact = 24,
	rowHeight = 64,
	rowHeightCompact = 50,
	rowButton = Vector2.new(170, 44),
	rowButtonCompact = Vector2.new(124, 36),
	lobbyBottom = 52,
	lobbyBottomCompact = 40,
	toggleWidth = 228, -- 11.12.2026: Fenster wie Shop (780 x 500), beide Knöpfe passen mit Abstand in die rechte Spalte
	toggleWidthCompact = 180,
	historyWidth = 158,
	historyWidthCompact = 124,
	--- Prüf-Fenster (beide bereit)
	confirmWidth = 940,
	confirmContent = 400,
	confirmCard = 150,
	confirmCardCompact = 84,
	--- Partner-Inventar höchstens so oft neu holen (Sekunden).
	partnerRefetch = 1.5,
}

local OFF = { top = Theme.colors.fieldStroke, bottom = Theme.colors.field }

return function(ctx)
	local OldKit = ctx.Kit
	local State = ctx.State
	local Remotes = ctx.Remotes
	local Util = ctx.Util

	DinoCards.configure({
		preview3D = function()
			return State.getSetting("preview3D") ~= false
		end,
	})

	local compact = NewKit.isCompact()
	local localPlayer = Players.LocalPlayer

	-- Zustand
	local requestsEnabled = true
	local incoming: { [number]: any } = {} -- fromUserId -> { request, expiresAtClock, dialog }
	local outgoing = nil -- { request, expiresAtClock }
	local session = nil
	local sessionClock = 0 -- os.clock() beim Empfang des Zustands
	local maxPerSide = SETTINGS.defaultMaxPerSide
	local tickToken = 0
	local myOffered: { [string]: boolean } = {}
	local partnerOffered: { [string]: boolean } = {}
	local partnerAll: { any } = {}
	local partnerKnown: { [string]: boolean } = {}
	local partnerSessionId = nil
	local partnerFetching = false
	local partnerFetchedAt = 0
	local confirmDialog = nil -- Prüf-Fenster
	local handle = {}

	local function toast(text: string, kind: string?, seconds: number?)
		OldKit.toast(text, kind or "info", seconds)
	end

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
	local function dinoLine(d): string
		local rarity = d.rarityName or (Theme.rarity(d.rarity or "Common") or {}).name or d.rarity or "?"
		local text = `{d.name or d.dinoId} ({rarity}`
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
			toast("Trading can't be reached right now.", "error")
			return nil
		end
		if response.ok ~= true then
			toast(Util.messageOf(response), "warning")
		end
		return response
	end

	local function message(code: string, ...): string
		local text = TradeConfig.messages and TradeConfig.messages[code]
		if type(text) ~= "string" then
			return "That's not possible right now."
		end
		if select("#", ...) > 0 then
			local ok, formatted = pcall(string.format, text, ...)
			return if ok then formatted else text
		end
		return text
	end

	--- Rundes Avatar-Bild (Roblox-Kopfbild; kein eigenes Asset).
	local function avatar(parent: Instance, userId: number?, size: number, position: UDim2, anchor: Vector2?)
		local image: ImageLabel = NewKit.new("ImageLabel", {
			Name = "Avatar",
			Image = if type(userId) == "number" and userId > 0
				then `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150`
				else "",
			Size = UDim2.fromOffset(size, size),
			Position = position,
			AnchorPoint = anchor or Vector2.zero,
			BackgroundColor3 = Theme.colors.fieldStroke,
			BackgroundTransparency = 0,
			ScaleType = Enum.ScaleType.Crop,
			corner = Theme.corner.round,
			stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
		}, parent)
		return image
	end

	--- Anzeigename + @Name (zwei Zeilen) ab x, Höhe h.
	local function nameBlock(parent: Instance, x: number, rightPad: number, display: string, user: string, big: boolean)
		local nameLabel: TextLabel = NewKit.text({
			Name = "DisplayName",
			text = display,
			font = "title",
			size = if big then (if compact then 18 else 24) else (if compact then 16 else 20),
			align = "Left",
			Position = UDim2.new(0, x, 0, 0),
			Size = UDim2.new(1, -(x + rightPad), 0.58, 0),
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextYAlignment = Enum.TextYAlignment.Bottom,
		}, parent)
		local userLabel: TextLabel = NewKit.text({
			Name = "UserName",
			text = "@" .. user,
			size = if compact then 13 else 15,
			color = Theme.colors.textDim,
			align = "Left",
			Position = UDim2.new(0, x, 0.58, 0),
			Size = UDim2.new(1, -(x + rightPad), 0.42, 0),
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextYAlignment = Enum.TextYAlignment.Top,
		}, parent)
		return nameLabel, userLabel
	end

	---------------------------------------------------------------------------
	-- Tafel
	---------------------------------------------------------------------------
	local onAccept, onDecline, closeConfirm -- unten
	local footerW = if compact then SETTINGS.footerWidthCompact else SETTINGS.footerWidth
	local panel = NewKit.panel({
		name = "Trade",
		title = "Trade",
		icon = "trade",
		family = Theme.menuFamily.Trade,
		size = SETTINGS.panelSize,
		footer = {
			{
				name = "Accept",
				text = "Accept",
				icon = "check",
				color = "confirm",
				size = Vector2.new(footerW, Theme.sizes.buttonHeight),
				onClick = function()
					onAccept()
				end,
			},
			{
				name = "Decline",
				text = "Decline",
				icon = "close",
				color = "deny",
				size = Vector2.new(footerW, Theme.sizes.buttonHeight),
				onClick = function()
					onDecline()
				end,
			},
		},
		onClose = function()
			closeConfirm()
			if session then
				toast("The trade is still running. Open \"Trade\" again or decline.", "info", 5)
			end
		end,
	})
	local acceptButton, declineButton = panel.buttons[1], panel.buttons[2]
	local body: Frame = panel.body
	local infoLabel = panel.header:FindFirstChild("Info")

	-- Die Lobby hat keine Fuss-Knöpfe: sie nutzt auch den Platz, den die Tafel für den Fuss freihält.
	local footerInside = Theme.sizes.buttonHeight * (1 - Theme.sizes.footerOverhang)
		+ (if compact then Theme.spacing.s else Theme.spacing.m)
	local lobbyFrame: Frame = NewKit.new("Frame", { Name = "Lobby", Size = UDim2.new(1, 0, 1, footerInside) }, body)
	local sessionFrame: Frame = NewKit.new("Frame", { Name = "Session", Size = UDim2.fromScale(1, 1), Visible = false }, body)

	local renderLobby, renderSession, showMode

	---------------------------------------------------------------------------
	-- Anfragen
	---------------------------------------------------------------------------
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
			renderLobby()
			if response and response.ok == true and accept then
				-- Der Handel öffnet sich über SessionState.
				toast("Trade started.", "success")
			end
		end)
	end

	local function whoText(request): string
		local who = request.fromDisplayName or request.fromName or "A player"
		if request.fromName and request.fromDisplayName and request.fromName ~= request.fromDisplayName then
			who = `{request.fromDisplayName} (@{request.fromName})`
		end
		return who
	end

	local function showRequestDialog(request)
		if State.getSetting("notifications") == false then
			return
		end
		local entry = incoming[request.fromUserId]
		if entry == nil or entry.dialog ~= nil then
			return
		end
		entry.dialog = Dialog.open({
			name = "TradeRequest",
			title = "TRADE REQUEST",
			icon = "trade",
			family = "social",
			lines = {
				`{whoText(request)} wants to trade with you.`,
				{ text = "Nothing happens without your confirmation.", color = Theme.colors.textDim, size = Theme.textSize.body },
			},
			yes = { text = "Accept", color = "confirm", icon = "check" },
			no = { text = "Decline", color = "deny", icon = "close" },
			onYes = function()
				entry.dialog = nil
				respond(request.fromUserId, true)
			end,
			onNo = function()
				entry.dialog = nil
				respond(request.fromUserId, false)
			end,
		})
		task.delay((request.expiresIn or 30) + SETTINGS.requestDialogGrace, function()
			local current = incoming[request.fromUserId]
			if current == entry and entry.dialog then
				entry.dialog.close() -- abgelaufen: ohne Antwort schliessen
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
		toast(`Trade request from {request.fromDisplayName or request.fromName or "a player"}.`, "info", 5)
		showRequestDialog(request)
		if panel.isOpen() then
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
			toast(info.message, if info.reason == "accepted" then "success" else "info")
		end
		if panel.isOpen() then
			renderLobby()
		end
	end

	---------------------------------------------------------------------------
	-- Lobby
	---------------------------------------------------------------------------
	local titleH = if compact then SETTINGS.lobbyTitleCompact else SETTINGS.lobbyTitle
	local rowH = if compact then SETTINGS.rowHeightCompact else SETTINGS.rowHeight
	local rowButton = if compact then SETTINGS.rowButtonCompact else SETTINGS.rowButton
	local bottomH = if compact then SETTINGS.lobbyBottomCompact else SETTINGS.lobbyBottom
	local gapM = Theme.spacing.m

	local function columnTitle(parent: Instance, text: string)
		NewKit.text({
			Name = "Title",
			text = text,
			font = "title",
			size = if compact then 18 else 22,
			align = "Left",
			Position = UDim2.fromOffset(4, 0),
			Size = UDim2.new(1, -4, 0, titleH),
		}, parent)
	end
	local function fieldFrame(parent: Instance, top: number, bottom: number): Frame
		return NewKit.new("Frame", {
			Name = "Field",
			Position = UDim2.fromOffset(0, top),
			Size = UDim2.new(1, 0, 1, -(top + bottom)),
			BackgroundColor3 = Theme.colors.field,
			BackgroundTransparency = 0.15,
			corner = Theme.corner.field,
			stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
		}, parent)
	end

	local leftCol: Frame = NewKit.new("Frame", {
		Name = "Players",
		Size = UDim2.new(SETTINGS.lobbySplit, -gapM / 2, 1, 0),
	}, lobbyFrame)
	columnTitle(leftCol, "Players on the server")
	local playerList: ScrollingFrame = NewKit.scrollList({
		parent = fieldFrame(leftCol, titleH + 4, 0),
		name = "List",
		size = UDim2.fromScale(1, 1),
		gap = Theme.spacing.s,
		pad = { l = 8, r = 12, t = 8, b = 8 },
	})

	local rightCol: Frame = NewKit.new("Frame", {
		Name = "Requests",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(1 - SETTINGS.lobbySplit, -gapM / 2, 1, 0),
	}, lobbyFrame)
	columnTitle(rightCol, "Request")
	local requestList: ScrollingFrame = NewKit.scrollList({
		parent = fieldFrame(rightCol, titleH + 4, bottomH + Theme.spacing.s),
		name = "List",
		size = UDim2.fromScale(1, 1),
		gap = Theme.spacing.s,
		pad = { l = 8, r = 12, t = 8, b = 8 },
	})
	local toggleW = if compact then SETTINGS.toggleWidthCompact else SETTINGS.toggleWidth
	local historyW = if compact then SETTINGS.historyWidthCompact else SETTINGS.historyWidth
	local requestsToggle
	requestsToggle = NewKit.button({
		parent = rightCol,
		name = "RequestsToggle",
		text = "✔ Requests on",
		color = "confirm",
		size = Vector2.new(toggleW, bottomH),
		anchor = Vector2.new(0, 1),
		position = UDim2.new(0, 0, 1, 0),
		textSize = if compact then 16 else 19,
		onClick = function()
			local want = not requestsEnabled
			task.spawn(function()
				local response = call("SetRequestsEnabled", want)
				if response and response.ok == true then
					requestsEnabled = want
					renderLobby()
				else
					toast(Util.messageOf(response, "That could not be saved."), "warning")
				end
			end)
		end,
	})
	local showHistory -- unten
	NewKit.button({
		parent = rightCol,
		name = "History",
		text = "History",
		icon = "timer",
		color = "info",
		size = Vector2.new(historyW, bottomH),
		anchor = Vector2.new(1, 1),
		position = UDim2.new(1, 0, 1, 0),
		textSize = if compact then 16 else 19,
		onClick = function()
			showHistory()
		end,
	})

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

	--- Zeile in einer Lobby-Liste: Hintergrund, Avatar, Namen. Rechts Platz für `rightW` Pixel Knöpfe.
	local function row(parent: Instance, order: number, userId: number?, display: string, user: string, rightW: number): Frame
		local frame: Frame = NewKit.new("Frame", {
			Name = "Row",
			Size = UDim2.new(1, 0, 0, rowH),
			LayoutOrder = order,
			BackgroundColor3 = Theme.colors.panelTop,
			BackgroundTransparency = 0,
			corner = Theme.corner.field,
			stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
		}, parent)
		local size = rowH - 12
		avatar(frame, userId, size, UDim2.new(0, 8, 0.5, 0), Vector2.new(0, 0.5))
		local block: Frame = NewKit.new("Frame", {
			Name = "Names",
			Position = UDim2.fromOffset(size + 18, 4),
			Size = UDim2.new(1, -(size + 18), 1, -8),
		}, frame)
		nameBlock(block, 0, rightW + 12, display, user, false)
		return frame
	end

	local function emptyText(parent: Instance, text: string, order: number)
		NewKit.text({
			Name = "Empty",
			text = text,
			size = Theme.textSize.body,
			color = Theme.colors.textDim,
			Size = UDim2.new(1, 0, 0, 40),
			TextWrapped = true,
			LayoutOrder = order,
		}, parent)
	end

	renderLobby = function()
		-- Spieler
		NewKit.clear(playerList)
		local players = otherPlayers()
		if #players == 0 then
			emptyText(playerList, "There is no other player on the server right now.", 1)
		end
		for index, player in players do
			local frame = row(playerList, index, player.UserId, player.DisplayName, player.Name, rowButton.X)
			local pending = outgoing ~= nil and outgoing.request.toUserId == player.UserId
			local blocked = outgoing ~= nil and not pending
			local candy = NewKit.button({
				parent = frame,
				name = "Request",
				text = if pending then "Waiting ..." else "Request",
				icon = if pending then nil else "trade",
				color = if pending or blocked then "inactive" else "confirm",
				size = rowButton,
				anchor = Vector2.new(1, 0.5),
				position = UDim2.new(1, -10, 0.5, -2),
				textSize = if compact then 15 else 18,
				onClick = function()
					task.spawn(function()
						local response = command("SendRequest", player.UserId)
						if response and response.ok == true then
							if type(response.request) == "table" then
								outgoing = {
									request = response.request,
									expiresAtClock = os.clock() + (response.request.expiresIn or 30),
								}
							end
							toast(Util.messageOf(response, "Request sent."), "success")
							renderLobby()
						end
					end)
				end,
			})
			candy.setEnabled(not pending and not blocked)
		end

		-- Anfragen: eigene zuerst, dann eingehende
		NewKit.clear(requestList)
		local order = 0
		if outgoing then
			order += 1
			local request = outgoing.request
			local frame = row(
				requestList,
				order,
				request.toUserId,
				`An {request.toDisplayName or request.toName or "?"}`,
				`{request.toName or "?"} · wartet ...`,
				rowButton.X
			)
			NewKit.button({
				parent = frame,
				name = "Withdraw",
				text = "Back",
				color = "info",
				size = rowButton,
				anchor = Vector2.new(1, 0.5),
				position = UDim2.new(1, -10, 0.5, -2),
				textSize = if compact then 15 else 18,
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
		end
		local entries = {}
		for userId, entry in incoming do
			table.insert(entries, { userId = userId, entry = entry })
		end
		table.sort(entries, function(a, b)
			return a.entry.expiresAtClock < b.entry.expiresAtClock
		end)
		local small = rowButton.Y
		for _, item in entries do
			order += 1
			local request = item.entry.request
			local frame = row(
				requestList,
				order,
				item.userId,
				request.fromDisplayName or request.fromName or "?",
				`{request.fromName or "?"} · wants to trade`,
				2 * small + 8
			)
			NewKit.button({
				parent = frame,
				name = "Accept",
				icon = "check",
				color = "confirm",
				size = Vector2.new(small, small),
				anchor = Vector2.new(1, 0.5),
				position = UDim2.new(1, -(10 + small + 8), 0.5, -2),
				onClick = function()
					respond(item.userId, true)
				end,
			})
			NewKit.button({
				parent = frame,
				name = "Decline",
				text = "X",
				color = "deny",
				size = Vector2.new(small, small),
				anchor = Vector2.new(1, 0.5),
				position = UDim2.new(1, -10, 0.5, -2),
				textSize = math.floor(small * 0.5),
				onClick = function()
					respond(item.userId, false)
				end,
			})
		end
		if order == 0 then
			emptyText(requestList, "No requests. Tap \"Request\" on the left.", 1)
		end
		requestsToggle.setText(if requestsEnabled then "✔ Requests on" else "Requests off")
		requestsToggle.setColor(if requestsEnabled then "confirm" else "inactive")
	end

	showHistory = function()
		task.spawn(function()
			local response = call("GetHistory")
			if response == nil or response.ok ~= true then
				toast("The history can't be reached right now.", "warning")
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
				table.insert(lines, { text = `{Util.agoText(entry.at)} with {entry.partnerName or "?"}`, font = "title", align = "Left" })
				table.insert(lines, {
					text = `Given: {if #given > 0 then table.concat(given, ", ") else "nichts"}`,
					color = Theme.colors.textDim,
					size = Theme.textSize.body,
					align = "Left",
				})
				table.insert(lines, {
					text = `Received: {if #received > 0 then table.concat(received, ", ") else "nichts"}`,
					color = Theme.colors.textDim,
					size = Theme.textSize.body,
					align = "Left",
				})
			end
			if #lines == 0 then
				lines = { "No trades yet." }
			end
			Dialog.alert({ title = "HISTORY", icon = "trade", family = "social", width = 600, lines = lines })
		end)
	end

	---------------------------------------------------------------------------
	-- Handel: zwei Hälften
	---------------------------------------------------------------------------
	local headH = if compact then SETTINGS.sideHeadCompact else SETTINGS.sideHead
	local gap = if compact then SETTINGS.middleGapCompact else SETTINGS.middleGap
	local pillSize = if compact then SETTINGS.statusPillCompact else SETTINGS.statusPill
	local cardW = if compact then SETTINGS.cardWidthCompact else SETTINGS.cardWidth

	--- Grund (Text, Icon), warum ein eigener Dino nicht ins Angebot darf (wie dinoProblem im Server), oder nil.
	local function blockReason(d): (string?, string?)
		if myOffered[d.uid] then
			return nil, nil
		end
		if d.locked == true then
			return message("dinoLocked"), "lock"
		end
		if TradeConfig.blockCompanionDinos and (d.companion == true or d.isCompanion == true) then
			return message("dinoIsCompanion"), "coins"
		end
		if TradeConfig.blockParkDinos and d.inPark == true then
			return message("dinoInPark"), "park"
		end
		if TradeConfig.blockTeamDinos and d.inTeam == true then
			return message("dinoInTeam"), "team"
		end
		return nil, nil
	end

	local function onMyCard(d)
		if session == nil then
			return
		end
		if session.phase ~= "Editing" then
			toast("The offer is locked. Tap \"Back\" in the check window to change something.", "info")
			return
		end
		if myOffered[d.uid] then
			task.spawn(command, "RemoveDino", d.uid)
			return
		end
		local reason = blockReason(d)
		if reason then
			toast(reason, "warning")
			return
		end
		local you = session.you or {}
		if (you.count or #(you.dinos or {})) >= maxPerSide then
			toast(message("tooMany", maxPerSide), "warning")
			return
		end
		task.spawn(command, "AddDino", d.uid)
	end

	--- 21.12.2026: Kartenrahmen des Partners (Spieler-Attribut vom Server)
	local function partnerFrame(): string?
		local other = Players:GetPlayerByUserId(tonumber(session and session.partner and session.partner.userId) or 0)
		return if other then other:GetAttribute("CardFrame") else nil
	end

	local function buildSide(isYou: boolean)
		local frame: Frame = NewKit.new("Frame", {
			Name = if isYou then "You" else "Partner",
			AnchorPoint = Vector2.new(if isYou then 0 else 1, 0),
			Position = UDim2.fromScale(if isYou then 0 else 1, 0),
			Size = UDim2.new(0.5, -gap / 2, 1, 0),
		}, sessionFrame)
		local av = avatar(frame, nil, headH - 4, UDim2.fromOffset(0, 2))
		local head: Frame = NewKit.new("Frame", {
			Name = "Head",
			Position = UDim2.fromOffset(headH + 6, 0),
			Size = UDim2.new(1, -(headH + 6), 0, headH),
		}, frame)
		local nameLabel, userLabel = nameBlock(head, 0, pillSize.X + 8, "", "", true)
		local pill: Frame = NewKit.new("Frame", {
			Name = "Status",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0, headH / 2),
			Size = UDim2.fromOffset(pillSize.X, pillSize.Y),
			BackgroundColor3 = Theme.colors.panelTop,
			BackgroundTransparency = 0,
			corner = Theme.corner.round,
			stroke = { color = Theme.colors.outline, thickness = Theme.stroke.badge },
		}, frame)
		local pillText: TextLabel = NewKit.text({
			Name = "Text",
			text = "",
			font = "title",
			size = if compact then 14 else 18,
			Size = UDim2.fromScale(1, 1),
		}, pill)
		local field: Frame = NewKit.new("Frame", {
			Name = "Field",
			Position = UDim2.fromOffset(0, headH + 4),
			Size = UDim2.new(1, 0, 1, -(headH + 4)),
			BackgroundColor3 = Theme.colors.field,
			BackgroundTransparency = 0.15,
			corner = Theme.corner.field,
			stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
		}, frame)
		local gridTop = 2
		if not compact then
			NewKit.text({
				Name = "Label",
				text = "Inventory",
				font = "title",
				size = 20,
				align = "Left",
				Position = UDim2.fromOffset(12, 4),
				Size = UDim2.new(1, -24, 0, SETTINGS.fieldLabel - 4),
			}, field)
			gridTop = SETTINGS.fieldLabel
		end
		local grid = DinoGrid.new({
			parent = field,
			position = UDim2.fromOffset(2, gridTop),
			size = UDim2.new(1, -4, 1, -(gridTop + 2)),
			targetWidth = cardW,
			pad = Theme.spacing.s,
			emptyText = if isYou then "No dinos." else "Loading inventory ...",
			makeCell = function(parent)
				return DinoCards.cell({
					parent = parent,
					showEquipped = false,
					frameOf = if isYou then nil else partnerFrame,
					onClick = if isYou then onMyCard else nil,
					state = function(d)
						if isYou then
							local reason, icon = blockReason(d)
							return { selected = myOffered[d.uid] == true, dimmed = reason ~= nil, dimIcon = icon }
						end
						return { selected = partnerOffered[d.uid] == true }
					end,
				})
			end,
		})
		return { frame = frame, avatar = av, name = nameLabel, user = userLabel, pill = pill, pillText = pillText, grid = grid }
	end
	local youSide = buildSide(true)
	local partnerSide = buildSide(false)

	-- Tausch-Pfeil in der Mitte (STUDIO-TEST: Zeichen ⇄ in LuckiestGuy, sonst Ersatzschrift)
	local swapSize = if compact then SETTINGS.swapSizeCompact else SETTINGS.swapSize
	local swap: Frame = NewKit.new("Frame", {
		Name = "Swap",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, headH / 2),
		Size = UDim2.fromOffset(swapSize, swapSize),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 5,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
		gradient = Theme.families.social,
	}, sessionFrame)
	NewKit.text({
		Name = "Arrows",
		text = "⇄",
		font = "title",
		size = math.floor(swapSize * 0.62),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 6,
	}, swap)

	--- Uids einer Seite als Menge.
	local function uidSet(side): { [string]: boolean }
		local set = {}
		for _, d in (side and side.dinos) or {} do
			if type(d.uid) == "string" then
				set[d.uid] = true
			end
		end
		return set
	end

	local function stronger(a, b): boolean
		local ra, rb = tonumber(a.rarityOrder) or 0, tonumber(b.rarityOrder) or 0
		if ra ~= rb then
			return ra > rb
		end
		local la, lb = tonumber(a.level) or 1, tonumber(b.level) or 1
		if la ~= lb then
			return la > lb
		end
		return tostring(a.uid) < tostring(b.uid)
	end

	--- Liste einer Seite: angebotene zuerst (in Angebots-Reihenfolge), dann der Rest nach Stärke.
	local function sideList(offeredViews: { any }, all: { any }, fromInventory: boolean): { any }
		local list, seen = {}, {}
		for _, view in offeredViews do
			if type(view.uid) == "string" and not seen[view.uid] then
				seen[view.uid] = true
				table.insert(list, if fromInventory then (State.getDino(view.uid) or view) else view)
			end
		end
		local rest = {}
		for _, d in all do
			if type(d.uid) == "string" and not seen[d.uid] then
				seen[d.uid] = true
				table.insert(rest, d)
			end
		end
		table.sort(rest, stronger)
		table.move(rest, 1, #rest, #list + 1, list)
		return list
	end

	local function fetchPartner()
		if session == nil or partnerFetching then
			return
		end
		partnerFetching = true
		partnerFetchedAt = os.clock()
		task.spawn(function()
			local response = call("GetPartnerDinos")
			partnerFetching = false
			if session == nil then
				return
			end
			if response and response.ok == true and type(response.dinos) == "table" then
				partnerAll = response.dinos
				partnerSessionId = response.sessionId or session.sessionId
				table.clear(partnerKnown)
				for _, d in partnerAll do
					if type(d.uid) == "string" then
						partnerKnown[d.uid] = true
					end
				end
				renderSession()
			else
				partnerSessionId = session.sessionId -- kein neuer Versuch bei jedem Zustand
				partnerSide.grid.setEmptyText("Nothing offered yet.")
			end
		end)
	end

	local function remaining(): (string, boolean)
		if session == nil then
			return "", false
		end
		local phase = session.phase
		if phase == "Locked" then
			local left
			if session.lockRemaining ~= nil then
				left = session.lockRemaining - (os.clock() - sessionClock)
			else
				left = (session.lockEndsAt or 0) - workspace:GetServerTimeNow()
			end
			return `Check: {math.max(0, math.ceil(left))} s left`, true
		elseif phase == "Confirming" then
			local left = math.max(0, (session.confirmRemaining or 0) - (os.clock() - sessionClock))
			return `Confirm: {math.ceil(left)} s left`, true
		elseif phase == "Executing" then
			return "Trading ...", false
		end
		return "", false
	end

	--- Warnungen (Geschenk, zu wenig Platz) als kurze Texte.
	local function warnings(): { string }
		local list = {}
		if session == nil then
			return list
		end
		local you, partner = session.you or {}, session.partner or {}
		if session.isGift then
			if (you.count or #(you.dinos or {})) > 0 then
				table.insert(list, "Gift: You get nothing back!")
			else
				table.insert(list, "Gift: You give nothing for it.")
			end
		end
		if you.hasSpace == false then
			table.insert(list, "Your inventory doesn't have enough space.")
		end
		if partner.hasSpace == false then
			table.insert(list, `{partner.displayName or "Your partner"} doesn't have enough space.`)
		end
		return list
	end

	local function updateInfo()
		if session == nil then
			panel.setInfo("")
			return
		end
		local text, urgent = remaining()
		local warn = warnings()
		if text == "" and #warn > 0 then
			text = "⚠ " .. (if string.find(warn[1], "Platz") then "No space" else "Gift")
			urgent = true
		end
		panel.setInfo(text)
		if infoLabel and infoLabel:IsA("TextLabel") then
			infoLabel.TextColor3 = if urgent then Theme.colors.accent else Theme.colors.text
		end
	end

	local function sideHeader(w, side, userId: number?, fallbackDisplay: string, fallbackName: string)
		w.name.Text = side.displayName or fallbackDisplay
		w.user.Text = "@" .. (side.name or fallbackName)
		local wantImage = if type(userId) == "number" and userId > 0
			then `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150`
			else ""
		if w.avatar.Image ~= wantImage then
			w.avatar.Image = wantImage
		end
		local count = side.count or #(side.dinos or {})
		local ready = side.ready == true or side.confirmed == true
		w.pillText.Text = if ready then `✔ Ready · {count}/{maxPerSide}` else `{count}/{maxPerSide}`
		w.pill.BackgroundColor3 = if ready then Theme.colors.check else Theme.colors.panelTop
	end

	---------------------------------------------------------------------------
	-- Prüf-Fenster (beide bereit: Locked / Confirming)
	---------------------------------------------------------------------------
	local confirmParts = nil -- { countdown, warn, give, get }

	closeConfirm = function()
		if confirmDialog then
			local d = confirmDialog
			confirmDialog = nil
			confirmParts = nil
			d.close()
		end
	end

	local function updateConfirm()
		if confirmDialog == nil or confirmParts == nil or session == nil then
			return
		end
		local text = remaining()
		confirmParts.countdown.Text = text
		local you = session.you or {}
		local canConfirm = session.phase == "Confirming" and you.confirmed ~= true
		confirmDialog.setYesEnabled(canConfirm)
		confirmDialog.setYesText(
			if you.confirmed == true then "Wait ..." elseif session.phase == "Locked" then "Check ..." else "Confirm"
		)
	end

	local function renderConfirm()
		if confirmDialog == nil or confirmParts == nil or session == nil then
			return
		end
		confirmParts.give.setItems(sideList((session.you or {}).dinos or {}, {}, true), true)
		confirmParts.get.setItems(sideList((session.partner or {}).dinos or {}, {}, false), true)
		local warn = warnings()
		confirmParts.warn.Text = if #warn > 0 then "⚠ " .. table.concat(warn, "  ") else "After this nothing can be changed."
		confirmParts.warn.TextColor3 = if #warn > 0 then Theme.colors.accent else Theme.colors.textDim
		updateConfirm()
	end

	local function openConfirm()
		if confirmDialog ~= nil then
			renderConfirm()
			return
		end
		local bigCard = if compact then SETTINGS.confirmCardCompact else SETTINGS.confirmCard
		local parts: any = {}
		confirmDialog = Dialog.open({
			name = "TradeConfirm",
			title = "CHECK TRADE",
			icon = "trade",
			family = "social",
			width = SETTINGS.confirmWidth,
			height = SETTINGS.confirmContent,
			closeOnYes = false,
			yes = { text = "Check ...", color = "confirm", icon = "check", width = 240, enabled = false },
			no = { text = "Back", color = "info", icon = false, width = 200 },
			onYes = function()
				if session == nil then
					return
				end
				local revision = session.revision
				task.spawn(command, "Confirm", revision)
			end,
			onNo = function()
				-- "Zurück" oder X: Bereit zurücknehmen (Angebot wieder offen)
				confirmDialog = nil
				confirmParts = nil
				if session and (session.phase == "Locked" or session.phase == "Confirming") then
					local revision = session.revision
					task.spawn(command, "SetReady", false, revision)
				end
			end,
			build = function(area)
				local topH = if compact then 22 else 30
				parts.countdown = NewKit.text({
					Name = "Countdown",
					text = "",
					font = "title",
					size = if compact then 18 else 24,
					color = Theme.colors.accent,
					Size = UDim2.new(1, 0, 0, topH),
				}, area)
				parts.warn = NewKit.text({
					Name = "Warning",
					text = "",
					size = if compact then 13 else 16,
					color = Theme.colors.textDim,
					Position = UDim2.fromOffset(0, topH),
					Size = UDim2.new(1, 0, 0, topH - 6),
					TextTruncate = Enum.TextTruncate.AtEnd,
				}, area)
				local top = 2 * topH
				local half = gap / 2
				local function column(isGive: boolean)
					local col: Frame = NewKit.new("Frame", {
						Name = if isGive then "Give" else "Get",
						AnchorPoint = Vector2.new(if isGive then 0 else 1, 0),
						Position = UDim2.new(if isGive then 0 else 1, 0, 0, top),
						Size = UDim2.new(0.5, -half, 1, -top),
						BackgroundColor3 = Theme.colors.field,
						BackgroundTransparency = 0.15,
						corner = Theme.corner.field,
						stroke = {
							color = if isGive then Theme.buttons.deny.bottom else Theme.buttons.confirm.bottom,
							thickness = 3,
						},
					}, area)
					local labelH = if compact then 22 else 30
					NewKit.text({
						Name = "Label",
						text = if isGive then "You give" else "You get",
						font = "title",
						size = if compact then 16 else 20,
						color = if isGive then Theme.buttons.deny.top else Theme.buttons.confirm.top,
						align = "Left",
						Position = UDim2.fromOffset(12, 2),
						Size = UDim2.new(1, -24, 0, labelH - 2),
					}, col)
					return DinoGrid.new({
						parent = col,
						position = UDim2.fromOffset(2, labelH),
						size = UDim2.new(1, -4, 1, -(labelH + 2)),
						targetWidth = bigCard,
						pad = Theme.spacing.s,
						emptyText = "Nothing",
						makeCell = function(parent)
							return DinoCards.cell({ parent = parent, showEquipped = false, flags = false, frameOf = if isGive then nil else partnerFrame })
						end,
					})
				end
				parts.give = column(true)
				parts.get = column(false)
				local mid: Frame = NewKit.new("Frame", {
					Name = "Swap",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, 0, 0.5, top / 2),
					Size = UDim2.fromOffset(swapSize, swapSize),
					BackgroundColor3 = Theme.colors.white,
					BackgroundTransparency = 0,
					ZIndex = 5,
					corner = Theme.corner.round,
					stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
					gradient = Theme.families.social,
				}, area)
				NewKit.text({
					Name = "Arrows",
					text = "⇄",
					font = "title",
					size = math.floor(swapSize * 0.62),
					Size = UDim2.fromScale(1, 1),
					ZIndex = 6,
				}, mid)
			end,
		})
		confirmParts = parts
		renderConfirm()
	end

	---------------------------------------------------------------------------
	-- Handel zeichnen
	---------------------------------------------------------------------------
	renderSession = function()
		if session == nil then
			return
		end
		local you = session.you or {}
		local partner = session.partner or {}
		local phase = session.phase
		maxPerSide = session.maxPerSide or maxPerSide
		myOffered = uidSet(you)
		partnerOffered = uidSet(partner)

		sideHeader(youSide, you, localPlayer.UserId, localPlayer.DisplayName, localPlayer.Name)
		sideHeader(partnerSide, partner, partner.userId, partner.displayName or "Partner", partner.name or "?")

		youSide.grid.setItems(sideList(you.dinos or {}, State.getDinos(), true), true)
		if partnerSessionId ~= session.sessionId then
			partnerAll = {}
			table.clear(partnerKnown)
			partnerSide.grid.setEmptyText("Loading inventory ...")
			fetchPartner()
		else
			for uid in partnerOffered do
				if not partnerKnown[uid] and os.clock() - partnerFetchedAt > SETTINGS.partnerRefetch then
					fetchPartner()
					break
				end
			end
		end
		partnerSide.grid.setItems(sideList(partner.dinos or {}, partnerAll, false), true)

		-- Fuss
		local editing = phase == "Editing"
		if you.ready == true and editing then
			acceptButton.setText("Wait ...")
			acceptButton.setColor("amber")
			acceptButton.setEnabled(true)
		elseif editing then
			acceptButton.setText("Accept")
			acceptButton.setColor("confirm")
			acceptButton.setEnabled(true)
		else
			acceptButton.setText(if phase == "Executing" then "Trading ..." else "Check")
			acceptButton.setColor(if phase == "Executing" then "inactive" else "confirm")
			acceptButton.setEnabled(phase ~= "Executing")
		end
		declineButton.setEnabled(phase ~= "Executing")
		updateInfo()

		-- Prüf-Fenster
		if panel.isOpen() and (phase == "Locked" or phase == "Confirming") then
			openConfirm()
		else
			closeConfirm()
		end
	end

	showMode = function()
		local inSession = session ~= nil
		lobbyFrame.Visible = not inSession
		sessionFrame.Visible = inSession
		acceptButton.button.Visible = inSession
		declineButton.button.Visible = inSession
		if inSession then
			renderSession()
		else
			closeConfirm()
			panel.setInfo("")
			renderLobby()
		end
	end

	local function applySession(newSession)
		session = newSession
		sessionClock = os.clock()
		updateBadge()
		showMode()
	end

	onAccept = function()
		if session == nil then
			return
		end
		local phase = session.phase
		local revision = session.revision
		if phase == "Editing" then
			local want = not (session.you and session.you.ready == true)
			task.spawn(command, "SetReady", want, revision)
		elseif phase == "Locked" or phase == "Confirming" then
			openConfirm()
		end
	end

	onDecline = function()
		if session == nil or session.phase == "Executing" then
			return
		end
		task.spawn(command, "Cancel")
	end

	DinoCards.onLowPerformance(function()
		youSide.grid.setItems(youSide.grid.getItems(), true)
		partnerSide.grid.setItems(partnerSide.grid.getItems(), true)
	end)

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
		partnerAll = {}
		partnerSessionId = nil
		table.clear(partnerKnown)
		if type(info) ~= "table" then
			return
		end
		if info.result == "completed" then
			local lines: { any } = { { text = Util.messageOf(info, "The trade is complete."), font = "title" } }
			if type(info.given) == "table" and #info.given > 0 then
				table.insert(lines, { text = "You gave:", color = Theme.buttons.deny.top })
				for _, d in info.given do
					table.insert(lines, { text = dinoLine(d), size = Theme.textSize.body, color = Theme.colors.textDim })
				end
			end
			if type(info.received) == "table" and #info.received > 0 then
				table.insert(lines, { text = "You got:", color = Theme.buttons.confirm.top })
				for _, d in info.received do
					table.insert(lines, { text = dinoLine(d), size = Theme.textSize.body, color = Theme.colors.textDim })
				end
			end
			NewKit.sound("claim")
			Dialog.alert({ title = "TRADE DONE", icon = "trade", family = "social", width = 560, lines = lines })
			task.spawn(State.refreshInventory)
		else
			toast(Util.messageOf(info, "The trade has ended."), if info.result == "pending" then "warning" else "info", 6)
		end
	end)
	Remotes.listen("Trade", "Notice", function(info)
		if type(info) == "table" and type(info.message) == "string" then
			toast(info.message, "info", 5)
		end
	end)

	Players.PlayerAdded:Connect(function()
		if panel.isOpen() and session == nil then
			renderLobby()
		end
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(function()
			if panel.isOpen() and session == nil then
				renderLobby()
			end
		end)
	end)
	State.on("inventory", function()
		if panel.isOpen() and session ~= nil then
			youSide.grid.setItems(sideList((session.you or {}).dinos or {}, State.getDinos(), true), true)
		end
	end)

	local function loadState()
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
					outgoing = {
						request = response.outgoing,
						expiresAtClock = os.clock() + (response.outgoing.expiresIn or 30),
					}
				else
					outgoing = nil
				end
				applySession(response.session)
			else
				showMode()
			end
		end)
	end

	handle.open = function()
		panel.open()
		showMode()
		loadState()
		DinoCards.measure()
		task.spawn(State.refreshInventory)
		tickToken += 1
		local mine = tickToken
		task.spawn(function()
			while panel.isOpen() and mine == tickToken do
				if session then
					updateInfo()
					updateConfirm()
				end
				task.wait(SETTINGS.tickSeconds)
			end
		end)
	end
	handle.close = function()
		closeConfirm()
		panel.close()
	end
	handle.isOpen = panel.isOpen
	return handle
end
