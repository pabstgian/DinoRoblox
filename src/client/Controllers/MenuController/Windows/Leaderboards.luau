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
	rowHeight = 48,
	minFetchGap = 4,
	retrySeconds = { 3, 6, 12 },
	tickSeconds = 1,
}

local UI = require(script.Parent.Parent.Parent.Parent.UIStyle.Kit)
local Style = UI.Theme
local C = Style.colors
local MEDALS = { Color3.fromHex("FFCE38"), Color3.fromHex("B4D3F4"), Color3.fromHex("ED9155") }
local ICONS = {
	Wins = "trophy", RarestDino = "diamond", Coins = "coins", WinRate = "perfect",
	Battles = "battle", Packs = "pack", Collection = "lexicon", Level = "star", Rebirths = "rebirth",
}
local SHORT = {
	Wins = "Siege", RarestDino = "Seltenheit", Coins = "Münzen", WinRate = "Siegquote",
	Battles = "Kämpfe", Packs = "Packs", Collection = "Sammlung", Level = "Dino-Level", Rebirths = "Rebirths",
}

-- Skalierbare Einzelzeilen mit festen Spaltengrenzen.
local function line(parent, name, text, pos, size, cap, align, color)
	local label = UI.text({
		Name = name, text = text, size = cap, color = color or C.text, align = align or "Left",
		Position = pos, Size = size, TextScaled = true, TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6,
	}, parent)
	UI.new("UITextSizeConstraint", { MinTextSize = 10, MaxTextSize = cap }, label)
	return label
end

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


	local payload = nil
	local currentBoard: string? = nil
	local mode = "all" -- "all" | "week" (Welle C 08.12.2026)
	local lastFetch = -1000
	local fetching = false
	local tabs = {}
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

	local win = UI.panel({
		title = "Bestenlisten", icon = "trophy", name = "Leaderboards",
		family = "collect", size = Vector2.new(860, 572),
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
		if #order == 0 and LeaderboardsConfig then order = LeaderboardsConfig.order end
		if not table.find(order, currentBoard) then currentBoard = order[1] end
		local signature = table.concat(order, ",")
		if signature ~= tabsBuiltFor then
			UI.clear(tabsHolder)
			table.clear(tabs)
			tabsBuiltFor = signature
			for i, id in order do
				local button = UI.new("TextButton", {
					Name = id, LayoutOrder = i, Size = UDim2.new(1, 0, 0, 42), Text = "", textStroke = false,
					BackgroundColor3 = C.field, corner = 8, stroke = {color = C.outline, thickness = 2},
				}, tabsHolder)
				local icon = ICONS[id]
				if icon then
					UI.icon(icon, 27, button, {Position = UDim2.new(0,8,.5,0), AnchorPoint = Vector2.new(0,.5), Rotation = -7, ZIndex = 4})
				end
				local inset = if icon then 42 else 11
				local label = line(button, "Caption", SHORT[id] or boardName(id),
					UDim2.new(0,inset,.5,-13), UDim2.new(1,-inset-8,0,26), 19)
				tabs[id] = {button = button, label = label}
				button.Activated:Connect(function()
					if currentBoard == id then return end
					UI.sound("click")
					currentBoard = id
					list.CanvasPosition = Vector2.zero
					handle.render()
				end)
			end
		end
		for id, tab in tabs do
			local active = currentBoard == id
			tab.button.BackgroundColor3 = if active then C.level else C.field
			tab.label.TextColor3 = if active then C.white else C.textDim
			tab.button.AutoButtonColor = not active
		end
	end

	local function paintModeChips()
		for id, chip in modeChips do
			chip.setColor(if id == mode then "amber" elseif id == "week" and not weeklyAvailable() then "inactive" else "info")
		end
	end

	local function setMode(newMode: string)
		if newMode == "week" and not weeklyAvailable() then
			local w = weekly()
			Kit.toast(if w and w.enabled == false then TEXTS.weekOff else TEXTS.weekMissing, "info")
			newMode = "all"
		end
		mode = newMode
		list.CanvasPosition = Vector2.zero
		handle.render()
	end

	local function setStatus(text: string?, color: Color3?)
		if text and text ~= "" then
			statusLabel.Text = text
			statusLabel.TextColor3 = color or C.textDim
			statusLabel.Visible = true
		else
			statusLabel.Visible = false
		end
	end

	--- Kopfzeile der Wochen-Ansicht: "📅 Woche vom … · endet in …" (läuft jede Sekunde).
	local function updateCountdown()
		if mode ~= "week" or infoLabel == nil or not payload or payload.enabled == false then
			return
		end
		local w = weekly()
		if w == nil then
			return
		end
		local label = if type(w.label) == "string" then w.label else "Diese Woche"
		local left = Util.secondsUntil(tonumber(w.endsAt))
		local timeText = if left > 0 then fill(TEXTS.endsIn, { time = Kit.fmt.longDuration(left) }) else TEXTS.closing
		infoLabel.Text = `{label} · {timeText}`
	end

	---------------------------------------------------------------------------
	-- Zeilen
	---------------------------------------------------------------------------
	local function addRow(boardId: string, board, entry, index: number, opts)
		opts = opts or {}
		local isMe = localPlayer ~= nil and entry.userId == localPlayer.UserId
		local rank = tonumber(entry.rank) or index
		local rewarded = opts.rewardPlaces ~= nil and rank <= opts.rewardPlaces
		local medal = MEDALS[rank]
		local accent = if isMe then C.luck elseif rewarded then C.coins else medal
		local row = UI.new("Frame", {
			Name = (opts.prefix or "Row_") .. tostring(rank),
			Size = UDim2.new(1, 0, 0, SETTINGS.rowHeight),
			LayoutOrder = (opts.orderBase or 0) + index,
			BackgroundColor3 = if accent then C.field:Lerp(accent, .14) elseif index%2 == 0 then C.panelBottom else C.field,
			corner = 9, stroke = {color = if isMe then C.luck else C.outline, thickness = 2},
		}, list)
		local badge = UI.new("Frame", {
			Name = "Place", Size = UDim2.fromOffset(46, 32), Position = UDim2.fromOffset(8, 8),
			BackgroundColor3 = medal or C.panelTop, corner = 7,
			stroke = { color = C.outline, thickness = 2 },
			gradient = {top = C.white, bottom = Color3.fromRGB(196, 196, 203)},
		}, row)
		line(badge, "Rank", `#{rank}`, UDim2.fromOffset(3,0), UDim2.new(1,-6,1,0), 19, "Center")
		local start = if rewarded then 96 else 66
		if rewarded then
			local trophy = UI.icon("trophy", 24, row, {Position=UDim2.fromOffset(62,12)})
			Kit.tooltip(trophy, fill(TEXTS.championTip, { places = opts.rewardPlaces }))
		end
		local name = line(row, "Player", tostring(entry.name or "Unbekannt"), UDim2.fromOffset(start,0),
			UDim2.new(.57,-start-6,1,0), 20, "Left", if isMe then C.luck else C.white)
		Kit.tooltip(name, tostring(entry.name or "Unbekannt"))
		line(row, "Value", valueText(boardId, board, entry.value, entry.display), UDim2.fromScale(.57,0),
			UDim2.new(.43,-14,1,0), 21, "Right", if isMe then C.luck else medal or C.coins)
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
		sectionLabel(title, orderBase, C.coins)
		local winners = last.boards[boardId]
		if type(winners) ~= "table" or #winners == 0 then
			local none = Kit.label({
				parent = list,
				text = TEXTS.noLastWinners,
				textSize = Theme.textSize.small + 1,
				color = C.textDim,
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
		UI.clear(list)
		rebuildTabs()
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
		if mode == "week" and not weeklyAvailable() then
			mode = "all"
		end
		paintModeChips()
		if payload.enabled == false then
			infoLabel.Text = if currentBoard then boardName(currentBoard) else "Bestenlisten"
			meLabel.Text = ""
			emptyLabel.Text = if game:GetService("RunService"):IsStudio()
				then "Die Rangliste ist im Studio deaktiviert."
				else "Die Rangliste ist gerade nicht verfügbar."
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
			infoLabel.TextColor3 = C.white
			infoLabel.Font = Style.fonts.text
			local rewardText = if type(w.rewardText) == "string" and w.rewardText ~= "" then w.rewardText else "Wochen-Champion"
			if payload.ready == false then
				setStatus("Die Listen werden gerade zum ersten Mal berechnet. Schau gleich noch einmal vorbei.", Theme.colors.warning)
			else
				setStatus(`{Theme.emoji("trophy")} {fill(TEXTS.reward, { places = rewardPlaces, reward = rewardText })}`, C.coins)
			end
		else
			infoLabel.Text = boardName(id)
			infoLabel.TextColor3 = C.text
			infoLabel.Font = Style.fonts.text
			if payload.ready == false then
				setStatus("Die Listen werden gerade zum ersten Mal berechnet. Schau gleich noch einmal vorbei.", Theme.colors.warning)
			elseif payload.stale then
				setStatus(`Die Liste ist nicht ganz aktuell (Stand {Util.agoText(payload.updatedAt)}).`, Theme.colors.warning)
			else
				setStatus(`Stand: {Util.agoText(payload.updatedAt)}`, C.textDim)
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
					color = C.textDim,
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
	local body = win.body
	local title = win.header:FindFirstChild("Title")
	if title then
		title.TextScaled = true
		UI.new("UITextSizeConstraint", {MaxTextSize = 34}, title)
	end
	local switch = UI.new("Frame", {
		Name = "Period", AnchorPoint = Vector2.new(1,.5), Position = UDim2.new(1,-57,.5,0),
		Size = UDim2.fromOffset(214,40), ZIndex = 9,
	}, win.header)
	for i, item in { {"all",TEXTS.modeAll}, {"week",TEXTS.modeWeek} } do
		modeChips[item[1]] = UI.button({
			parent = switch, name = item[1], text = item[2], size = Vector2.new(101,36),
			position = UDim2.fromOffset((i-1)*112,2), textSize = 18,
			color = if i == 1 then "amber" else "info",
			onClick = function() setMode(item[1]) end,
		})
	end
	tabsHolder = UI.new("ScrollingFrame", {
		Name = "Categories", Size = UDim2.new(.235,0,1,0), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4, pad = {l=3,r=9,t=3,b=6}, list = {dir="V",gap=7},
	}, body)
	local content = UI.new("Frame", {
		Name = "Standings", Position = UDim2.new(.235,6,0,0), Size = UDim2.new(.765,-6,1,0),
		BackgroundColor3 = C.field, BackgroundTransparency = .38, corner = 12,
		stroke = {color = C.outline, thickness = 2},
	}, body)
	infoLabel = line(content, "Board", "", UDim2.fromOffset(14,4), UDim2.new(1,-28,0,28), 23)
	Kit.tooltip(infoLabel, function() return if infoTip ~= "" then infoTip else nil end)
	statusLabel = line(content, "Status", "", UDim2.fromOffset(14,32), UDim2.new(1,-28,0,21), 15)
	list = UI.new("ScrollingFrame", {
		Name = "Rows", Position = UDim2.fromOffset(7,57), Size = UDim2.new(1,-14,1,-107),
		ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y,
		pad = {l=4,r=10,t=3,b=6}, list = {dir="V",gap=6},
	}, content)
	meLabel = line(content, "Personal", "", UDim2.new(0,10,1,-44), UDim2.new(1,-20,0,36), 18, "Center", C.luck)
	emptyLabel = UI.text({
		Name = "Empty", Position = UDim2.fromScale(.07,.52), Size = UDim2.fromScale(.86,.22),
		TextScaled = true, TextWrapped = true, color = C.textDim, size = 20,
	}, content)
	UI.new("UITextSizeConstraint", {MaxTextSize = 20}, emptyLabel)
	local trophy = UI.icon("trophy", 52, content, {Name = "EmptyCup", AnchorPoint = Vector2.new(.5,1),
		Position = UDim2.fromScale(.5,.51), Rotation = -9, Visible = false})
	emptyLabel:GetPropertyChangedSignal("Visible"):Connect(function()
		trophy.Visible = emptyLabel.Visible
	end)
	win.onResize(function(size)
		local chipScale = switch:FindFirstChildOfClass("UIScale") or UI.new("UIScale",{},switch)
		chipScale.Scale = math.clamp((size.X * .41 - 60)/214,.55,1)
		if title then title.Size = UDim2.new(1,-(title.Position.X.Offset + 69 + math.ceil(chipScale.Scale*214)),1,-2) end
	end)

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
		end
		if args and (args.mode == "all" or args.mode == "week") then
			mode = args.mode
		end
		win.open()
		list.CanvasPosition = Vector2.zero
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
