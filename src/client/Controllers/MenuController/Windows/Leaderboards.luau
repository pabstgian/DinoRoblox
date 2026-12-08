--!nonstrict
--[[
	Windows/Leaderboards.luau – Bestenlisten (Agent 28).

	Zeigt die Listen des Servers. Der Client rechnet nichts: Rang, Wert und Namen kommen fertig aus
	`Leaderboard.GetBoards` bzw. dem Ereignis `Leaderboard.Updated` (docs/systeme/Leaderboards.md).

	Welle C 08.12.2026 (UI für Welle B, Spezifikation docs/systeme/Leaderboards.md "UI-Spezifikation"):
	- Reiter aus `payload.order` (9 Listen) mit Icon je Liste.
	- Umschalter "Allzeit" / "Woche" in der Titelleiste (`payload.boards` bzw. `payload.weekly.boards`).
	  `weekly.enabled == false` oder kein `weekly`: Wochen-Knopf grau, Tippen zeigt einen Hinweis.
	- Wert-Spalte: `entry.display`, sonst `Leaderboards.formatValue` (Config, gleiche Regel wie der Server), sonst
	  die Zahl mit Einheit. "Dein Wert" ebenso aus `me[id]` (Allzeit: value/display/rank, Woche:
	  weekValue/weekDisplay/weekRank).
	- Wochen-Ansicht: Kopf mit `weekly.label` und Countdown bis `weekly.endsAt` (läuft jede Sekunde), Hinweis
	  `weekly.rewardText` für die Plätze 1 bis `weekly.rewardPlaces` (diese Zeilen mit Pokal), darunter
	  "Gewinner der Vorwoche" aus `weekly.lastWinners` (falls vorhanden).

	Remotes: Leaderboard.GetBoards (nil bei Tempolimit -> später erneut), Leaderboard.Updated.
	Öffnen: ctx.open("Leaderboards", { board = "Wins"?, mode = "all" | "week"? })
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--- Welle C 08.12.2026: Config/Leaderboards (nicht in Config/init) für formatValue und Texte. Fehlt sie: ohne.
local LeaderboardsConfig = (function()
	local ok, result = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Leaderboards") :: ModuleScript)
	end)
	if ok and type(result) == "table" then
		return result
	end
	warn(`[Leaderboards] Config/Leaderboards nicht geladen: {result}`)
	return nil
end)()

-- Offene Werte (Standard, leicht änderbar)
local SETTINGS = {
	rowHeight = 40,
	--- Mindestabstand zwischen zwei Abfragen beim Öffnen (Sekunden); der Server begrenzt auf 0,5/s.
	minFetchGap = 4,
	--- Wiederholung, wenn der Server nil liefert oder die Listen noch nicht bereit sind (Sekunden).
	retrySeconds = { 3, 6, 12 },
	--- UI-Stil-Runde 08.12.2026: Farben der Plätze 1-3 als Theme-Schlüssel (Gold, Silber, Bronze) und Medaillen.
	rankColorKeys = { "currency", "textDim", "accentDark" },
	rankMedals = { "🥇", "🥈", "🥉" },
	--- Welle C 08.12.2026: Kopf-Kasten (feste Höhe, damit die Liste darunter nicht überlappt).
	headerHeight = 90,
	headerHeightCompact = 86,
	--- Umschalter Allzeit/Woche in der Titelleiste.
	modeChipWidth = 132,
	modeChipWidthCompact = 112,
	modeChipHeight = 36,
	--- Countdown: Takt (Sekunden).
	tickSeconds = 1,
	--- Breite der Wert-Spalte (PC / Handy).
	valueWidth = 320,
	valueWidthCompact = 240,
}

--- Symbol im Reiter je Liste (Config/UiIcons-Name oder Emoji; unbekannte Listen: ohne Symbol).
local BOARD_ICONS = {
	Wins = "trophy",
	RarestDino = "💎",
	Coins = "coins",
	WinRate = "perfect",
	Battles = "battle",
	Packs = "pack",
	Collection = "lexicon",
	Level = "star",
	Rebirths = "rebirth",
}

--- Anzeigenamen, falls der Server keinen displayName mitschickt.
local FALLBACK_NAMES = {
	Wins = "Meiste Siege",
	RarestDino = "Seltenster Dino",
	Coins = "Meiste Münzen",
	WinRate = "Beste Siegquote",
	Battles = "Meiste Kämpfe",
	Packs = "Meiste Packs",
	Collection = "Seltenste Sammlung",
	Level = "Höchstes Dino-Level",
	Rebirths = "Meiste Rebirths",
}

--- Welle C 08.12.2026: Texte der Anzeige. {x} = Platzhalter.
local TEXTS = {
	modeAll = "Allzeit",
	modeWeek = "Woche",
	weekOff = "Die Wochen-Listen sind gerade ausgeschaltet.",
	weekMissing = "Die Wochen-Listen sind noch nicht da. Schau gleich noch einmal vorbei.",
	endsIn = "endet in {time}",
	closing = "wird gerade abgeschlossen …",
	reward = "Platz 1–{places}: {reward}",
	yourValue = "Dein Wert: {value}",
	yourWeekValue = "Deine Woche: {value}",
	rank = "Rang {rank}",
	notTop = "nicht in den Top {count}",
	lastWinners = "Gewinner der Vorwoche",
	noLastWinners = "Letzte Woche gab es hier keine Gewinner.",
	empty = "Noch keine Einträge.",
	emptyWeek = "Diese Woche noch keine Einträge. Spiel jetzt und hol dir Platz 1!",
	championTip = "Wochen-Champion: Platz 1 bis {places} gewinnen am Montag einen Preis (Abhol-Fach).",
}

local function fill(template: string, values: { [string]: any }): string
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		local value = values[key]
		return if value == nil then "{" .. key .. "}" else tostring(value)
	end))
end

return function(ctx)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local Remotes = ctx.Remotes
	local Util = ctx.Util

	local localPlayer = Players.LocalPlayer
	local compact = Kit.isCompact()

	local payload = nil
	local currentBoard: string? = nil
	local mode = "all" -- "all" | "week" (Welle C 08.12.2026)
	local lastFetch = -1000
	local fetching = false
	local tabs = nil
	local tabsBuiltFor = ""
	local infoLabel = nil
	local infoTip = ""
	local meLabel = nil
	local statusLabel = nil
	local list = nil
	local emptyLabel = nil
	local tabsHolder = nil
	local modeChips = {}
	local tickToken = 0

	local win = Kit.window({
		title = "Bestenlisten",
		icon = "leaderboards",
		name = "Leaderboards",
	})
	local handle = {}

	---------------------------------------------------------------------------
	-- Daten
	---------------------------------------------------------------------------
	local function weekly()
		return if payload and type(payload.weekly) == "table" then payload.weekly else nil
	end

	--- true, wenn die Wochen-Ansicht benutzbar ist.
	local function weeklyAvailable(): boolean
		local w = weekly()
		return w ~= nil and w.enabled ~= false and type(w.boards) == "table"
	end

	local function boardName(id: string): string
		local board = payload and payload.boards and payload.boards[id]
		return (board and board.displayName) or FALLBACK_NAMES[id] or id
	end

	local function boardOrder(): { string }
		local result = {}
		if payload and type(payload.order) == "table" then
			for _, id in payload.order do
				if payload.boards and payload.boards[id] then
					table.insert(result, id)
				end
			end
		end
		if #result == 0 and payload and payload.boards then
			for id in payload.boards do
				table.insert(result, id)
			end
			table.sort(result)
		end
		return result
	end

	--- Anzeige eines Werts: `display` vom Server, sonst formatValue (Config), sonst Zahl mit Einheit.
	local function valueText(boardId: string?, board, value, display): string
		if type(display) == "string" and display ~= "" then
			return display
		end
		if LeaderboardsConfig and boardId and type(value) == "number" then
			local ok, formatted = pcall(LeaderboardsConfig.formatValue, boardId, value)
			if ok and type(formatted) == "string" and formatted ~= "" then
				return formatted
			end
		end
		local unit = board and board.unitLabel
		local text = Kit.fmt.int(tonumber(value) or 0)
		if unit and unit ~= "" then
			return `{text} {unit}`
		end
		return text
	end

	---------------------------------------------------------------------------
	-- Reiter und Umschalter
	---------------------------------------------------------------------------
	local function rebuildTabs()
		local order = boardOrder()
		local signature = table.concat(order, ",")
		if signature == tabsBuiltFor then
			return
		end
		tabsBuiltFor = signature
		if tabs then
			tabs.frame:Destroy()
			tabs = nil
		end
		if #order == 0 then
			return
		end
		if currentBoard == nil or table.find(order, currentBoard) == nil then
			currentBoard = order[1]
		end
		local items = {}
		for _, id in order do
			table.insert(items, { id = id, text = boardName(id), icon = BOARD_ICONS[id] })
		end
		tabs = Kit.tabs({
			parent = tabsHolder,
			items = items,
			selected = currentBoard,
			onSelect = function(id)
				currentBoard = id
				handle.render()
			end,
		})
	end

	--- Umschalter Allzeit/Woche einfärben (Woche grau, wenn nicht verfügbar).
	local function paintModeChips()
		local available = weeklyAvailable()
		for id, chip in modeChips do
			chip.set(id == mode)
			if id == "week" and not available then
				chip.frame.BackgroundColor3 = Theme.colors.disabled
				chip.frame.BackgroundTransparency = 0
				chip.frame.TextColor3 = Theme.colors.disabledText
			end
		end
	end

	local function setMode(newMode: string)
		if newMode == "week" and not weeklyAvailable() then
			local w = weekly()
			Kit.toast(if w and w.enabled == false then TEXTS.weekOff else TEXTS.weekMissing, "info")
			newMode = "all"
		end
		mode = newMode
		paintModeChips()
		handle.render()
	end

	local function setStatus(text: string?, color: Color3?)
		if text and text ~= "" then
			statusLabel.Text = text
			statusLabel.TextColor3 = color or Theme.colors.textDim
			statusLabel.Visible = true
		else
			statusLabel.Visible = false
		end
	end

	--- Kopfzeile der Wochen-Ansicht: "📅 Woche vom … · endet in …" (läuft jede Sekunde).
	local function updateCountdown()
		if mode ~= "week" or infoLabel == nil then
			return
		end
		local w = weekly()
		if w == nil then
			return
		end
		local label = if type(w.label) == "string" then w.label else "Diese Woche"
		local left = Util.secondsUntil(tonumber(w.endsAt))
		local timeText = if left > 0 then fill(TEXTS.endsIn, { time = Kit.fmt.longDuration(left) }) else TEXTS.closing
		infoLabel.Text = `📅 {label} · {timeText}`
	end

	---------------------------------------------------------------------------
	-- Zeilen
	---------------------------------------------------------------------------
	local function addRow(boardId: string, board, entry, index: number, opts)
		opts = opts or {}
		local isMe = localPlayer ~= nil and entry.userId == localPlayer.UserId
		local rank = tonumber(entry.rank) or index
		local rewarded = opts.rewardPlaces ~= nil and rank <= opts.rewardPlaces
		local background = if isMe then Theme.colors.accentDark elseif rewarded then Theme.colors.currency else Theme.colors.panel
		local row = Kit.new("Frame", {
			Name = (opts.prefix or "Row_") .. tostring(rank),
			Size = UDim2.new(1, 0, 0, SETTINGS.rowHeight),
			LayoutOrder = (opts.orderBase or 0) + index,
			BackgroundColor3 = background,
			BackgroundTransparency = if isMe then 0.25 elseif rewarded then 0.72 else (if index % 2 == 0 then 0.35 else 0.1),
			corner = Theme.corner.s + 2,
			stroke = if isMe
				then { color = Theme.colors.accent, thickness = 1.5 }
				elseif rewarded then { color = Theme.colors.currency, thickness = 1.5 }
				else nil,
		}, list)
		local rankKey = SETTINGS.rankColorKeys[rank]
		local rankColor = if rankKey then Theme.colors[rankKey] else Theme.colors.textDim
		local medal = SETTINGS.rankMedals[rank]
		Kit.new("TextLabel", {
			Name = "Rank",
			Position = UDim2.fromOffset(10, 0),
			Size = UDim2.fromOffset(58, SETTINGS.rowHeight),
			Text = if medal then `{medal} {rank}` else "#" .. tostring(rank),
			TextSize = if rank <= 3 then Theme.textSize.large else Theme.textSize.body,
			Font = if rank <= 3 then Theme.font.black else Theme.font.bold,
			TextColor3 = rankColor,
		}, row)
		-- Welle C 08.12.2026: breiter für Texte wie "Secret · Rainbow · Hybrid" (sonst sehr klein bzw. umgebrochen)
		local valueWidth = if compact then SETTINGS.valueWidthCompact else SETTINGS.valueWidth
		local trophyWidth = if rewarded then 30 else 0
		local nameX = 72 + (if rewarded then trophyWidth + 4 else 0)
		Kit.new("TextLabel", {
			Name = "Name",
			Position = UDim2.fromOffset(nameX, 0),
			Size = UDim2.new(1, -(nameX + valueWidth + 18), 1, 0),
			Text = tostring(entry.name or "Unbekannt"),
			TextSize = Theme.textSize.body,
			Font = if isMe then Theme.font.bold else Theme.font.regular,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, row)
		if rewarded then
			-- Wochen-Ansicht: Plätze mit Belohnung (Pokal direkt vor dem Namen)
			local trophy = Kit.new("TextLabel", {
				Name = "Trophy",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 72, 0.5, 0),
				Size = UDim2.fromOffset(trophyWidth, trophyWidth),
				Text = Theme.emoji("trophy"),
				TextScaled = true,
				TextXAlignment = Enum.TextXAlignment.Center,
			}, row)
			Kit.tooltip(trophy, fill(TEXTS.championTip, { places = opts.rewardPlaces }))
		end
		-- Welle C 08.12.2026: Text ("Secret · Rainbow", "87,5 %") statt Zahl; lange Texte verkleinern sich.
		local value = Kit.new("TextLabel", {
			Name = "Value",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 0),
			Size = UDim2.fromOffset(valueWidth, SETTINGS.rowHeight),
			Text = valueText(boardId, board, entry.value, entry.display),
			TextSize = Theme.textSize.large,
			TextScaled = true,
			Font = Theme.font.number,
			TextColor3 = Theme.colors.currency,
			TextXAlignment = Enum.TextXAlignment.Right,
			pad = { t = 7, b = 7 },
		}, row)
		Kit.new("UITextSizeConstraint", { MaxTextSize = Theme.textSize.large, MinTextSize = 12 }, value)
	end

	--- Abschnitts-Titel in der Liste (z. B. "Gewinner der Vorwoche").
	local function sectionLabel(text: string, order: number, color: Color3?)
		local label = Kit.label({
			parent = list,
			text = text,
			title = true,
			textSize = Theme.textSize.body + 1,
			color = color or Theme.colors.text,
			wrap = false,
			layoutOrder = order,
		})
		label.Size = UDim2.new(1, 0, 0, 30)
		return label
	end

	--- "Gewinner der Vorwoche" der aktuellen Liste (Top 3 + Gleichstand).
	local function renderLastWinners(boardId: string, board, orderBase: number)
		local w = weekly()
		local last = w and w.lastWinners
		if type(last) ~= "table" or type(last.boards) ~= "table" then
			return
		end
		local title = `{Theme.emoji("trophy")} {TEXTS.lastWinners}`
		if type(last.label) == "string" and last.label ~= "" then
			title ..= ` · {last.label}`
		end
		sectionLabel(title, orderBase, Theme.colors.currency)
		local winners = last.boards[boardId]
		if type(winners) ~= "table" or #winners == 0 then
			local none = Kit.label({
				parent = list,
				text = TEXTS.noLastWinners,
				textSize = Theme.textSize.small + 1,
				color = Theme.colors.textDim,
				layoutOrder = orderBase + 1,
			})
			none.Name = "NoWinners"
			return
		end
		for index, entry in winners do
			if type(entry) == "table" then
				addRow(boardId, board, entry, index, { orderBase = orderBase, prefix = "Winner_" })
			end
		end
	end

	---------------------------------------------------------------------------
	-- Anzeige
	---------------------------------------------------------------------------
	function handle.render()
		if list == nil then
			return
		end
		Kit.clear(list)
		emptyLabel.Visible = false
		infoTip = ""
		if payload == nil then
			infoLabel.Text = ""
			meLabel.Text = ""
			emptyLabel.Text = if fetching then "Lade Bestenlisten ..." else "Die Bestenlisten sind gerade nicht erreichbar."
			emptyLabel.Visible = true
			setStatus(nil)
			return
		end
		rebuildTabs()
		if mode == "week" and not weeklyAvailable() then
			mode = "all"
		end
		paintModeChips()
		if payload.enabled == false then
			infoLabel.Text = ""
			meLabel.Text = ""
			local reason = if type(payload.reason) == "string" and payload.reason ~= "" then `\n{payload.reason}` else ""
			emptyLabel.Text = "Die Bestenlisten sind im Moment ausgeschaltet." .. reason
			emptyLabel.Visible = true
			setStatus(nil)
			return
		end
		local id = currentBoard
		local allTime = if id and payload.boards then payload.boards[id] else nil
		local w = weekly()
		local week = if mode == "week" and w and id then w.boards[id] else nil
		local board = if mode == "week" then week else allTime
		if id == nil or board == nil then
			infoLabel.Text = ""
			meLabel.Text = ""
			setStatus(nil)
			emptyLabel.Text = TEXTS.empty
			emptyLabel.Visible = true
			return
		end
		-- Texte (Name, Beschreibung, Einheit) kommen aus der Allzeit-Liste, falls die Wochen-Liste sie nicht hat
		local def = allTime or board
		infoTip = tostring(def.description or "")

		-- Dein Wert und Rang
		local mine = if payload.me and id then payload.me[id] else nil
		if type(mine) == "table" then
			local value, display, rank, template
			if mode == "week" then
				value, display, rank, template = mine.weekValue, mine.weekDisplay, mine.weekRank, TEXTS.yourWeekValue
			else
				value, display, rank, template = mine.value, mine.display, mine.rank, TEXTS.yourValue
			end
			local topCount = if mode == "week"
				then #(board.entries or {})
				else (tonumber(payload.topCount) or 100)
			local rankText = if rank then fill(TEXTS.rank, { rank = rank }) else fill(TEXTS.notTop, { count = math.max(topCount, 1) })
			meLabel.Text = `{fill(template, { value = valueText(id, def, value, display) })}   ·   {rankText}`
		else
			meLabel.Text = ""
		end

		local rewardPlaces = nil
		if mode == "week" then
			rewardPlaces = tonumber(w.rewardPlaces) or 3
			updateCountdown()
			infoLabel.TextColor3 = Theme.colors.text
			infoLabel.Font = Theme.font.bold
			local rewardText = if type(w.rewardText) == "string" and w.rewardText ~= "" then w.rewardText else "Wochen-Champion"
			if payload.ready == false then
				setStatus("Die Listen werden gerade zum ersten Mal berechnet. Schau gleich noch einmal vorbei.", Theme.colors.warning)
			else
				setStatus(`{Theme.emoji("trophy")} {fill(TEXTS.reward, { places = rewardPlaces, reward = rewardText })}`, Theme.colors.currency)
			end
		else
			infoLabel.Text = infoTip
			infoLabel.TextColor3 = Theme.colors.textDim
			infoLabel.Font = Theme.font.regular
			if payload.ready == false then
				setStatus("Die Listen werden gerade zum ersten Mal berechnet. Schau gleich noch einmal vorbei.", Theme.colors.warning)
			elseif payload.stale then
				setStatus(`Die Liste ist nicht ganz aktuell (Stand {Util.agoText(payload.updatedAt)}).`, Theme.colors.warning)
			else
				setStatus(`Stand: {Util.agoText(payload.updatedAt)}`, Theme.colors.textDim)
			end
		end

		local entries = board.entries or {}
		for index, entry in entries do
			if type(entry) == "table" then
				addRow(id, def, entry, index, { rewardPlaces = rewardPlaces })
			end
		end
		if mode == "week" then
			renderLastWinners(id, def, 1000)
		end
		if #entries == 0 then
			if mode == "week" then
				-- Hinweis als Zeile oben in der Liste (darunter stehen evtl. die Gewinner der Vorwoche)
				local hint = Kit.label({
					parent = list,
					text = TEXTS.emptyWeek,
					color = Theme.colors.textDim,
					bold = true,
					align = "Center",
					layoutOrder = 1,
				})
				hint.Name = "EmptyWeek"
			else
				emptyLabel.Text = TEXTS.empty
				emptyLabel.Visible = true
			end
		end
	end

	---------------------------------------------------------------------------
	-- Laden
	---------------------------------------------------------------------------
	local function fetch(attempt: number)
		if fetching then
			return
		end
		fetching = true
		lastFetch = os.clock()
		task.spawn(function()
			local ok, response = Remotes.invoke("Leaderboard", "GetBoards")
			fetching = false
			if ok and type(response) == "table" then
				payload = response
				if win.isOpen() then
					handle.render()
				end
				if response.ready == false then
					local delay = SETTINGS.retrySeconds[attempt]
					if delay then
						task.delay(delay, function()
							if win.isOpen() then
								fetch(attempt + 1)
							end
						end)
					end
				end
				return
			end
			if win.isOpen() then
				handle.render()
				local delay = SETTINGS.retrySeconds[attempt]
				if delay then
					task.delay(delay, function()
						if win.isOpen() and payload == nil then
							fetch(attempt + 1)
						end
					end)
				end
			end
		end)
	end

	---------------------------------------------------------------------------
	-- Aufbau
	---------------------------------------------------------------------------
	local content = win.content
	tabsHolder = Kit.new("Frame", {
		Name = "TabsHolder",
		Size = UDim2.new(1, 0, 0, Theme.sizes.tabHeight),
		list = { dir = "V", gap = 0 },
	}, content)

	-- Welle C 08.12.2026: Umschalter Allzeit / Woche in der Titelleiste
	local chipWidth = if compact then SETTINGS.modeChipWidthCompact else SETTINGS.modeChipWidth
	for index, item in { { id = "all", text = `🏆 {TEXTS.modeAll}` }, { id = "week", text = `📅 {TEXTS.modeWeek}` } } do
		local itemId = item.id
		modeChips[itemId] = Kit.chip({
			parent = win.headerRight,
			text = item.text,
			selected = itemId == mode,
			width = chipWidth,
			height = SETTINGS.modeChipHeight,
			layoutOrder = index,
			onToggle = function()
				if itemId ~= mode then
					setMode(itemId)
				else
					paintModeChips()
				end
			end,
		})
	end

	local top = Theme.sizes.tabHeight + 6
	-- Feste Höhe (Beschreibung bzw. Woche + Countdown, "Dein Wert", Stand bzw. Belohnung), damit die Liste
	-- darunter nicht überlappt.
	local headerHeight = if compact then SETTINGS.headerHeightCompact else SETTINGS.headerHeight
	local header = Kit.new("Frame", {
		Name = "Header",
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 0, headerHeight),
		BackgroundColor3 = Theme.colors.panelDark,
		BackgroundTransparency = 0,
		corner = Theme.corner.m,
		pad = { l = 10, r = 10, t = 8, b = 8 },
		list = { dir = "V", gap = 3 },
		ClipsDescendants = true,
	}, content)
	infoLabel = Kit.label({
		parent = header,
		text = "",
		textSize = Theme.textSize.small + 1,
		color = Theme.colors.textDim,
		size = UDim2.new(1, 0, 0, 20),
		truncate = true,
		layoutOrder = 1,
	})
	-- Voller Text der Beschreibung (die Zeile ist gekürzt)
	Kit.tooltip(infoLabel, function()
		return if infoTip ~= "" then infoTip else nil
	end)
	meLabel = Kit.label({
		parent = header,
		text = "",
		bold = true,
		color = Theme.colors.accent,
		wrap = false,
		truncate = true,
		layoutOrder = 2,
	})
	statusLabel = Kit.label({
		parent = header,
		text = "",
		textSize = Theme.textSize.small,
		color = Theme.colors.textDim,
		wrap = false,
		truncate = true,
		bold = true,
		layoutOrder = 3,
	})

	local listTop = top + headerHeight + 6
	list = Kit.scrollList({
		parent = content,
		position = UDim2.fromOffset(0, listTop),
		size = UDim2.new(1, 0, 1, -listTop),
		gap = 4,
		pad = { r = 6, b = 4 },
	})
	emptyLabel = Kit.new("TextLabel", {
		Name = "Empty",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.62, 0),
		Size = UDim2.new(0.8, 0, 0, 80),
		Text = "",
		TextColor3 = Theme.colors.textDim,
		TextSize = Theme.textSize.large,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	}, content)

	Remotes.listen("Leaderboard", "Updated", function(update)
		if type(update) ~= "table" then
			return
		end
		payload = update
		if win.isOpen() then
			handle.render()
		end
	end)

	handle.open = function(args)
		if args and type(args.board) == "string" then
			currentBoard = args.board
			if tabs then
				tabs.select(currentBoard, true)
			end
		end
		if args and (args.mode == "all" or args.mode == "week") then
			mode = args.mode
		end
		win.open()
		if payload == nil or os.clock() - lastFetch > SETTINGS.minFetchGap then
			fetch(1)
		end
		handle.render()
		-- Welle C 08.12.2026: Countdown der Wochen-Ansicht (nur solange das Fenster offen ist)
		tickToken += 1
		local mine = tickToken
		task.spawn(function()
			while win.isOpen() and mine == tickToken do
				updateCountdown()
				task.wait(SETTINGS.tickSeconds)
			end
		end)
	end
	handle.close = function()
		win.close()
	end
	handle.isOpen = win.isOpen
	return handle
end
