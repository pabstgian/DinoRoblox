--!nonstrict
--[[
	Windows/Leaderboards.luau – Bestenlisten (Agent 28).

	Zeigt die Listen des Servers (Siege, Sammlung, Level). Der Client rechnet nichts: Rang, Wert und Namen kommen
	fertig aus `Leaderboard.GetBoards` bzw. dem Ereignis `Leaderboard.Updated` (docs/systeme/Leaderboards.md).

	Remotes: Leaderboard.GetBoards (nil bei Tempolimit -> später erneut), Leaderboard.Updated.
	Öffnen: ctx.open("Leaderboards", { board = "Wins"? })
]]

local Players = game:GetService("Players")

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
}

--- Symbol im Reiter je Liste (unbekannte Listen: ohne Symbol).
local BOARD_ICONS = {
	Wins = "trophy",
	Collection = "lexicon",
	Level = "star",
}

--- Anzeigenamen, falls der Server keinen displayName mitschickt.
local FALLBACK_NAMES = {
	Wins = "Meiste Siege",
	Collection = "Seltenste Sammlung",
	Level = "Höchstes Dino-Level",
}

return function(ctx)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local Remotes = ctx.Remotes
	local Util = ctx.Util

	local localPlayer = Players.LocalPlayer
	local compact = Kit.isCompact()

	local payload = nil
	local currentBoard: string? = nil
	local lastFetch = -1000
	local fetching = false
	local tabs = nil
	local tabsBuiltFor = ""
	local infoLabel = nil
	local meLabel = nil
	local statusLabel = nil
	local list = nil
	local emptyLabel = nil
	local tabsHolder = nil

	local win = Kit.window({
		title = "Bestenlisten",
		icon = "leaderboards",
		name = "Leaderboards",
	})
	local handle = {}

	---------------------------------------------------------------------------
	-- Anzeige
	---------------------------------------------------------------------------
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

	local function setStatus(text: string?, color: Color3?)
		if text and text ~= "" then
			statusLabel.Text = text
			statusLabel.TextColor3 = color or Theme.colors.textDim
			statusLabel.Visible = true
		else
			statusLabel.Visible = false
		end
	end

	local function valueText(board, value): string
		local unit = board and board.unitLabel
		local text = Kit.fmt.int(value or 0)
		if unit and unit ~= "" then
			return `{text} {unit}`
		end
		return text
	end

	local function addRow(board, entry, index: number)
		local isMe = localPlayer ~= nil and entry.userId == localPlayer.UserId
		local row = Kit.new("Frame", {
			Name = "Row_" .. tostring(entry.rank or index),
			Size = UDim2.new(1, 0, 0, SETTINGS.rowHeight),
			LayoutOrder = index,
			BackgroundColor3 = if isMe then Theme.colors.accentDark else Theme.colors.panel,
			BackgroundTransparency = if isMe then 0.25 else (if index % 2 == 0 then 0.35 else 0.1),
			corner = Theme.corner.s + 2,
			stroke = if isMe then { color = Theme.colors.accent, thickness = 1.5 } else nil,
		}, list)
		local rank = entry.rank or index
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
		Kit.new("TextLabel", {
			Name = "Name",
			Position = UDim2.fromOffset(72, 0),
			Size = UDim2.new(1, if compact then -200 else -260, 1, 0),
			Text = tostring(entry.name or "Unbekannt"),
			TextSize = Theme.textSize.body,
			Font = if isMe then Theme.font.bold else Theme.font.regular,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, row)
		Kit.new("TextLabel", {
			Name = "Value",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 0),
			Size = UDim2.fromOffset(if compact then 120 else 180, SETTINGS.rowHeight),
			Text = valueText(board, entry.value),
			TextSize = Theme.textSize.large,
			Font = Theme.font.number,
			TextColor3 = Theme.colors.currency,
			TextXAlignment = Enum.TextXAlignment.Right,
		}, row)
	end

	function handle.render()
		if list == nil then
			return
		end
		Kit.clear(list)
		emptyLabel.Visible = false
		if payload == nil then
			infoLabel.Text = ""
			meLabel.Text = ""
			emptyLabel.Text = if fetching then "Lade Bestenlisten ..." else "Die Bestenlisten sind gerade nicht erreichbar."
			emptyLabel.Visible = true
			setStatus(nil)
			return
		end
		rebuildTabs()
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
		local board = if id and payload.boards then payload.boards[id] else nil
		if board == nil then
			emptyLabel.Text = "Noch keine Einträge."
			emptyLabel.Visible = true
			return
		end
		infoLabel.Text = board.description or ""

		local mine = if payload.me and id then payload.me[id] else nil
		if mine then
			local rankText = if mine.rank then `Rang {mine.rank}` else "nicht in den Top " .. tostring(payload.topCount or 100)
			meLabel.Text = `Dein Wert: {valueText(board, mine.value)}   |   {rankText}`
		else
			meLabel.Text = ""
		end

		if payload.ready == false then
			setStatus("Die Listen werden gerade zum ersten Mal berechnet. Schau gleich noch einmal vorbei.", Theme.colors.warning)
		elseif payload.stale then
			setStatus(`Die Liste ist nicht ganz aktuell (Stand {Util.agoText(payload.updatedAt)}).`, Theme.colors.warning)
		else
			setStatus(`Stand: {Util.agoText(payload.updatedAt)}`, Theme.colors.textDim)
		end

		local entries = board.entries or {}
		if #entries == 0 then
			emptyLabel.Text = "Noch keine Einträge."
			emptyLabel.Visible = true
			return
		end
		for index, entry in entries do
			addRow(board, entry, index)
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

	local top = Theme.sizes.tabHeight + 6
	-- Feste Höhe (Beschreibung 1-2 Zeilen, "Dein Wert", Stand), damit die Liste darunter nicht überlappt.
	local headerHeight = if compact then 104 else 88
	local header = Kit.new("Frame", {
		Name = "Header",
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 0, headerHeight),
		BackgroundColor3 = Theme.colors.panelDark,
		BackgroundTransparency = 0,
		corner = Theme.corner.m,
		pad = 10,
		list = { dir = "V", gap = 4 },
		ClipsDescendants = true,
	}, content)
	infoLabel = Kit.label({
		parent = header,
		text = "",
		textSize = Theme.textSize.small + 1,
		color = Theme.colors.textDim,
		size = UDim2.new(1, 0, 0, if compact then 34 else 18),
		truncate = true,
		layoutOrder = 1,
	})
	meLabel = Kit.label({
		parent = header,
		text = "",
		bold = true,
		color = Theme.colors.accent,
		wrap = false,
		layoutOrder = 2,
	})
	statusLabel = Kit.label({
		parent = header,
		text = "",
		textSize = Theme.textSize.small,
		color = Theme.colors.textDim,
		wrap = false,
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
		win.open()
		if payload == nil or os.clock() - lastFetch > SETTINGS.minFetchGap then
			fetch(1)
		end
		handle.render()
	end
	handle.close = function()
		win.close()
	end
	handle.isOpen = win.isOpen
	return handle
end
