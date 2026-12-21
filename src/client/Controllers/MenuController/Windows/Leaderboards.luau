--!nonstrict
-- The wall and this menu share the server's scores, ranks, units and order.
-- MenuController opens this window from the Leaderboards station or the HUD.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UI = require(script.Parent.Parent.Parent.Parent.UIStyle.Kit)
local Style, C = UI.Theme, UI.Theme.colors
local ok, config = pcall(function()
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Leaderboards"))
end)
local Config = if ok and type(config) == "table" then config else nil
local SETTINGS = { minFetchGap = 4, retrySeconds = { 3, 6, 12 }, tickSeconds = 1 }

-- Keep short labels confined to the selector. Data, descriptions and board
-- headings use the server's localized text, including newly added categories.
local TYPES = {
	Playtime = { "timer", "Playtime", "Playtime" },
	Coins = { "coins", "Coins", "Most Coins" },
	Rank1v1 = { "battle", "1v1 Rank", "1v1 Rank" },
	RarestDino = { "diamond", "Rarity", "Rarest Dino" },
	Wins = { "trophy", "Wins", "Most Wins" },
	WinRate = { "perfect", "Win Rate", "Best Win Rate" },
	Battles = { "battle", "Battles", "Most Battles" },
	Packs = { "pack", "Packs", "Most Packs" },
	Collection = { "lexicon", "Collection", "Rarest Collection" },
	Level = { "star", "Dino Level", "Highest Dino Level" },
	Rebirths = { "rebirth", "Rebirths", "Most Rebirths" },
}
-- Match the full-width podium bands and bare numerals on the outdoor boards.
local MEDALS = {
	{ top = Color3.fromRGB(255, 226, 96), bottom = Color3.fromRGB(240, 156, 22), numeral = Color3.fromRGB(255, 225, 85) },
	{ top = Color3.fromRGB(226, 238, 252), bottom = Color3.fromRGB(134, 160, 200), numeral = Color3.fromRGB(231, 241, 255) },
	{ top = Color3.fromRGB(252, 172, 104), bottom = Color3.fromRGB(196, 96, 44), numeral = Color3.fromRGB(255, 166, 91) },
}

local function line(parent, name, text, pos, size, cap, align, color)
	local label = UI.text({
		Name = name, text = text, size = cap, color = color or C.white, align = align or "Left",
		Position = pos, Size = size, TextScaled = true,
		TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6,
	}, parent)
	UI.new("UITextSizeConstraint", { MinTextSize = 10, MaxTextSize = cap }, label)
	return label
end

local function face(parent, userId, x, size)
	local id = tonumber(userId) or 0
	if id <= 0 then return end
	UI.new("ImageLabel", {
		Name = "Avatar", Image = `rbxthumb://type=AvatarHeadShot&id={id}&w=48&h=48`,
		AnchorPoint = Vector2.new(0,.5), Position = UDim2.new(0,x,.5,0), Size = UDim2.fromOffset(size,size),
		BackgroundColor3 = C.panelTop, corner = 999, stroke = {color=C.outline, thickness=1.5}, ZIndex = 6,
	}, parent)
end

return function(ctx)
	local Kit, Remotes, Util = ctx.Kit, ctx.Remotes, ctx.Util
	local localPlayer = Players.LocalPlayer
	local payload, currentBoard, mode = nil, nil, "all"
	local lastFetch, fetching, tickToken, revision = -1000, false, 0, 0
	local tabs, modeChips, tabsBuiltFor = {}, {}, nil
	local handle = {}
	local win = UI.panel({
		title = "Leaderboards", icon = "trophy", name = "Leaderboards",
		family = "collect", size = Vector2.new(942, 612),
	})
	local body = win.body
	local title = win.header:FindFirstChild("Title")
	if title then
		title.TextScaled = true
		UI.new("UITextSizeConstraint", {MaxTextSize = 36}, title)
	end
	local switch = UI.new("Frame", {
		Name = "Period", Size = UDim2.fromOffset(250,44), ZIndex = 9,
	}, win.header)
	local chipScale = UI.new("UIScale", {}, switch)
	local categories = UI.new("ScrollingFrame", {
		Name = "Categories", ScrollBarThickness = 4, pad = {l=4,r=7,t=4,b=7},
	}, body)
	local tabLayout = UI.new("UIListLayout", {
		Padding = UDim.new(0,7), SortOrder = Enum.SortOrder.LayoutOrder,
	}, categories)
	local content = UI.new("Frame", {
		Name = "Standings", BackgroundColor3 = C.field, BackgroundTransparency = .22,
		corner = 12, stroke = {color=C.fieldStroke, thickness=2},
	}, body)
	local head = UI.new("Frame", {
		Name = "Summary", BackgroundColor3 = C.white, gradient = Style.families.blue,
		corner = 11, stroke = {color=C.outline, thickness=2},
	}, content)
	local heading = line(head, "Board", "", UDim2.new(), UDim2.new(), 25)
	local status = line(head, "Status", "", UDim2.new(), UDim2.new(), 17, "Right", C.textDim)
	local infoTip = ""
	Kit.tooltip(heading, function() return if infoTip ~= "" then infoTip else nil end)

	local list = UI.new("ScrollingFrame", {
		Name = "Rows", ScrollBarThickness = 5, AutomaticCanvasSize = Enum.AutomaticSize.Y,
		pad = {l=4,r=9,t=3,b=5}, list = {dir="V", gap=6},
	}, content)
	local personal = UI.new("Frame", {
		Name = "Personal", BackgroundColor3 = C.white, gradient = Style.families.green,
		corner = 11, stroke = {color=C.outline, thickness=2},
	}, content)
	local yourRank = line(personal, "Rank", "", UDim2.new(), UDim2.new(), 21)
	local yourValue = line(personal, "Value", "", UDim2.new(), UDim2.new(), 22, "Right", C.coins)
	local empty = UI.new("Frame", {Name = "Empty", Visible = false}, content)
	UI.icon("trophy", 44, empty, {AnchorPoint=Vector2.new(.5,1),Position=UDim2.fromScale(.5,.49),Rotation=-9})
	local message = line(empty,"Message","",UDim2.fromScale(.03,.53),UDim2.fromScale(.94,.41),21,"Center")
	message.TextWrapped = true

	local narrow, compact, rowHeight, tabWidth = false, false, 52, 190
	local function weekly()
		return if payload and type(payload.weekly) == "table" then payload.weekly else nil
	end
	local function weeklyAvailable()
		local w = weekly()
		return w ~= nil and w.enabled ~= false and type(w.boards) == "table"
	end
	local function boardName(id)
		local board = payload and payload.boards and payload.boards[id]
		return (board and board.displayName) or (TYPES[id] and TYPES[id][3]) or id
	end
	local function boardOrder()
		local boards = payload and payload.boards
		if type(boards) ~= "table" then return {} end
		local order = {}
		local requested = if type(payload.order) == "table" then payload.order else {}
		for _, id in requested do
			if boards[id] then table.insert(order, id) end
		end
		if #order == 0 then
			for id in boards do table.insert(order, id) end
			table.sort(order)
		end
		return order
	end

	local function valueText(id, board, value, display)
		if type(display) == "string" and display ~= "" then return display end
		if Config and type(value) == "number" then
			local success, formatted = pcall(Config.formatValue, id, value)
			if success and type(formatted) == "string" and formatted ~= "" then return formatted end
		end
		local unit = board and board.unitLabel
		local n = Kit.fmt.int(tonumber(value) or 0)
		return if unit and unit ~= "" then `{n} {unit}` else n
	end
	local function score(label, id, value, longRow)
		-- Keep tier/points and odds/variant together even on small phones.
		local wide = id == "RarestDino" or id == "Rank1v1"
		label.Text = if wide and not longRow then value:gsub(" · ", "\n", 1) else value
		label.TextScaled = true
	end

	local function rebuildTabs()
		local order = boardOrder()
		if not currentBoard or (payload and not table.find(order, currentBoard)) then currentBoard = order[1] end
		local signature = table.concat(order, ",") .. tostring(tabWidth) .. tostring(narrow)
		if signature ~= tabsBuiltFor then
			tabsBuiltFor = signature
			UI.clear(categories)
			table.clear(tabs)
			for i, id in order do
				local def = TYPES[id]
				local button = UI.button({
					name = id, parent = categories, layoutOrder = i, text = "", color = "info",
					size = Vector2.new(tabWidth, if narrow then 46 elseif compact then 42 else 44), shadow = false,
					onClick = function()
						if currentBoard == id then return end
						currentBoard = id
						list.CanvasPosition = Vector2.zero
						handle.render()
					end,
				})
				local icon = if def then def[1] else "leaderboards"
				UI.icon(icon, 30, button.button, {Position=UDim2.new(0,7,.5,-1), AnchorPoint=Vector2.new(0,.5),Rotation=-6,ZIndex=6})
				local text = if def then def[2] else boardName(id)
				line(button.button,"Caption",text,UDim2.fromOffset(43,-1),UDim2.new(1,-49,1,0),20)
				tabs[id] = button
			end
		end
		for id, tab in tabs do tab.setColor(if currentBoard == id then "amber" else "info") end
		for id, chip in modeChips do
			chip.setColor(if id == "week" and not weeklyAvailable() then "inactive" elseif id == mode then "amber" else "info")
		end
	end

	for index, period in { "all", "week" } do
		modeChips[period] = UI.button({
			parent=switch, name=period, text=if period == "all" then "All Time" else "Weekly",
			size=Vector2.new(119,42), position=UDim2.fromOffset((index-1)*130,0), textSize=21,
			color=if index == 1 then "amber" else "info",
			onClick = function()
				if period == "week" and not weeklyAvailable() then
					local w = weekly()
					Kit.toast(if w and w.enabled == false then "Weekly boards are disabled." else "Weekly boards are not ready yet.", "info")
					return
				end
				mode = period
				list.CanvasPosition = Vector2.zero
				handle.render()
			end,
		})
	end

	local function countdown()
		if mode ~= "week" or not weeklyAvailable() or payload.enabled == false or not currentBoard then return end
		local w = weekly()
		local left = Util.secondsUntil(tonumber(w.endsAt))
		local when = if left > 0 then "Ends in " .. Kit.fmt.longDuration(left) else "Finalizing…"
		local label = if type(w.label) == "string" then w.label else "This week"
		heading.Text = `{label}   •   {when}`
	end

	local function addRow(id, def, entry, index, places, previous)
		local rank = tonumber(entry.rank) or index
		local mine = localPlayer and entry.userId == localPlayer.UserId
		local medal = MEDALS[rank]
		local rewarded = places and rank <= places
		local row = UI.new("Frame", {
			Name = (if previous then "Winner_" else "Row_") .. rank,
			LayoutOrder = (if previous then 1000 else 0) + index, Size = UDim2.new(1,0,0,rowHeight),
			BackgroundColor3 = if medal then C.white elseif mine then (C.trackTop or Color3.fromRGB(47,107,80)) elseif index % 2 == 0 then C.field else C.panelBottom,
			corner = 9, gradient = medal,
			stroke = {color=if mine then C.luck else C.outline, thickness=if mine then 3 else 1.5, transparency=if mine or medal then 0 else .64},
		}, list)
		local avatar = if narrow then 30 elseif compact then 34 else 40
		local rankWidth = if narrow then 34 elseif compact then 43 else 51
		line(row, "Rank", tostring(rank), UDim2.new(), UDim2.new(0,rankWidth,1,0),
			if narrow then 20 else 27, "Center", if medal then medal.numeral else C.textDim)
		face(row, entry.userId, rankWidth, avatar)
		local start = rankWidth + avatar + (if narrow then 7 else 12)
		if rewarded then
			local trophy = UI.icon("trophy", 20, row, {
				Position=UDim2.new(0,rankWidth + avatar - 14,1,-22), ZIndex=7, Rotation=9,
			})
			Kit.tooltip(trophy, `The top {places} players receive a weekly prize in their mailbox on Monday.`)
		end
		local split = if id == "RarestDino" or id == "Rank1v1" then .55 else .61
		local name = line(row, "Player", tostring(entry.name or "Unknown"),
			UDim2.fromOffset(start,0), if narrow then UDim2.new(1,-start-6,.48,0) else UDim2.new(split,-start-7,1,0),
			if narrow then 17 elseif compact then 19 else 23, "Left", if mine then C.luck else C.white)
		name.AutoLocalize = false
		Kit.tooltip(name, name.Text)
		local value = line(row, "Value", "",
			if narrow then UDim2.new(0,start,.46,0) else UDim2.fromScale(split,0),
			if narrow then UDim2.new(1,-start-6,.53,0) else UDim2.new(1-split,-12,1,0),
			if narrow then 16 elseif compact then 19 else 23, if narrow then "Left" else "Right",
			if medal then C.white elseif mine then C.luck else C.coins)
		local display = valueText(id, def, entry.value, entry.display)
		score(value, id, display, narrow and win.size().X >= 380)
		Kit.tooltip(value, display)
	end

	local function note(name, text, order)
		local label = line(list, name, text, UDim2.new(), UDim2.new(1,0,0,if narrow then 48 else 35),
			19, "Center", if name == "LastWinners" then C.coins else C.textDim)
		label.LayoutOrder = order
		label.TextWrapped = true
	end

	local function renderLastWinners(id, def, w)
		local last = w.lastWinners
		if type(last) ~= "table" or type(last.boards) ~= "table" then return end
		local caption = "Last week's winners"
		if type(last.label) == "string" and last.label ~= "" then caption ..= "   •   " .. last.label end
		note("LastWinners", caption, 1000)
		local winners = last.boards[id]
		if type(winners) ~= "table" or #winners == 0 then
			note("NoWinners", "No winners last week.", 1001)
			return
		end
		for index, entry in winners do
			if type(entry) == "table" then addRow(id,def,entry,index,nil,true) end
		end
	end

	function handle.render()
		UI.clear(list)
		if payload and mode == "week" and not weeklyAvailable() then mode = "all" end
		rebuildTabs()
		local id = currentBoard
		heading.Text = if id then boardName(id) else "Leaderboards"
		infoTip, status.Text = "", ""
		status.TextColor3 = C.textDim
		empty.Visible = true
		personal.Visible = false
		if not payload then
			message.Text = if fetching then "Loading leaderboards…" else "Leaderboards unavailable. Please try again."
			return
		end
		if payload.enabled == false then
			message.Text = if game:GetService("RunService"):IsStudio() then "Leaderboards are disabled in Studio." else "Leaderboards are unavailable."
			return
		end
		local w = weekly()
		local base = id and payload.boards and payload.boards[id]
		local board = if mode == "week" then w.boards[id] else base
		if not board then
			message.Text = "No entries yet."
			return
		end
		local def, entries = base or board, board.entries or {}
		infoTip = tostring(def.description or "")
		local mine = payload.me and payload.me[id]
		if type(mine) == "table" then
			local value, display, rank = mine.value, mine.display, mine.rank
			if mode == "week" then value, display, rank = mine.weekValue, mine.weekDisplay, mine.weekRank end
			local top = if mode == "week" then #entries else tonumber(payload.topCount) or 100
			yourRank.Text = if rank then `You   #{rank}` elseif top > 0 then `You   •   Outside top {top}` else "You"
			score(yourValue, id, valueText(id, def, value, display))
			personal.Visible = true
		end

		local noPrize = def.noPrize or board.noPrize
		local places = nil
		if mode == "week" then
			countdown()
			if noPrize then
				status.Text = "This board has no weekly prize."
			else
				places = tonumber(w.rewardPlaces) or 3
				local reward = if type(w.rewardText) == "string" and w.rewardText ~= "" then w.rewardText else "Weekly Champion"
				status.Text = `Top {places}   •   {reward}`
				status.TextColor3 = C.coins
			end
		else
			status.Text = `Updated {Util.agoText(payload.updatedAt)}`
			if payload.stale then
				status.Text = `Delayed   •   {Util.agoText(payload.updatedAt)}`
				status.TextColor3 = C.coins
			end
		end
		if payload.ready == false then
			status.Text, status.TextColor3 = "Calculating rankings…", C.coins
		end
		empty.Visible = false
		for index, entry in entries do
			if type(entry) == "table" then addRow(id,def,entry,index,places,false) end
		end
		if #entries == 0 then
			if mode == "week" then
				note("EmptyWeek", "No entries yet this week. Be the first!", 1)
			else
				message.Text = if payload.ready == false then "Preparing the first rankings…" else "No entries yet."
				empty.Visible = true
			end
		end
		if mode == "week" and not noPrize then renderLastWinners(id,def,w) end
	end

	-- At portrait widths the full category selector scrolls across the top.
	-- Landscape keeps both the selector and scores independently scrollable.
	local function layout(size)
		local wasNarrow, wasCompact, oldWidth = narrow, compact, tabWidth
		narrow = size.X < 565
		compact = win.compact()
		local w = size.X - (if compact then 20 else 28)
		tabWidth = if narrow then 142 elseif compact then 145 else 192
		rowHeight = if narrow then 64 elseif compact then 46 else 53
		local top = if narrow then 111 else 0
		local left = if narrow then 0 else tabWidth + 20
		switch.Parent = if narrow then body else win.header
		chipScale.Scale = if narrow then math.min(1, (w-8)/250) else 1
		switch.AnchorPoint = if narrow then Vector2.new(.5,0) else Vector2.new(1,.5)
		switch.Position = if narrow then UDim2.new(.5,0,0,1) else UDim2.new(1,-65,.5,0)
		if title then title.Size = UDim2.new(1,-title.Position.X.Offset - (if narrow then 62 else 327),1,-5) end
		categories.Position = UDim2.fromOffset(0, if narrow then 50 else 0)
		categories.Size = if narrow then UDim2.new(1,0,0,56) else UDim2.new(0,tabWidth + 12,1,0)
		categories.ScrollingDirection = if narrow then Enum.ScrollingDirection.X else Enum.ScrollingDirection.Y
		categories.AutomaticCanvasSize = if narrow then Enum.AutomaticSize.X else Enum.AutomaticSize.Y
		tabLayout.FillDirection = if narrow then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
		content.Position = UDim2.fromOffset(left,top)
		content.Size = UDim2.new(1,-left,1,-top)
		local headH, footH = if narrow then 58 elseif compact then 42 else 52, if compact then 41 else 50
		head.Size = UDim2.new(1,0,0,headH)
		heading.Position = UDim2.fromOffset(10,0)
		heading.Size = if narrow then UDim2.new(1,-20,.53,0) else UDim2.new(.53,-12,1,0)
		status.Position = if narrow then UDim2.new(0,10,.52,0) else UDim2.fromScale(.53,0)
		status.Size = if narrow then UDim2.new(1,-20,.45,0) else UDim2.new(.47,-11,1,0)
		status.TextXAlignment = if narrow then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
		status.TextWrapped = true
		list.Position = UDim2.fromOffset(3,headH+4)
		list.Size = UDim2.new(1,-6,1,-headH-footH-8)
		empty.Position, empty.Size = list.Position, list.Size
		personal.Position, personal.Size = UDim2.new(0,0,1,-footH), UDim2.new(1,0,0,footH)
		yourRank.Position, yourRank.Size = UDim2.fromOffset(11,0), UDim2.new(.46,-14,1,0)
		yourValue.Position, yourValue.Size = UDim2.fromScale(.46,0), UDim2.new(.54,-11,1,0)
		if oldWidth ~= tabWidth or wasCompact ~= compact or wasNarrow ~= narrow then
			categories.CanvasPosition = Vector2.zero
			if win.isOpen() then handle.render() end
		end
	end
	win.onResize(layout)
	layout(win.size())

	-- A delayed fetch must not overwrite a newer push from the server.
	local function fetch(attempt)
		if fetching then return end
		fetching = true
		lastFetch = os.clock()
		local started = revision
		task.spawn(function()
			local success, response = Remotes.invoke("Leaderboard", "GetBoards")
			fetching = false
			if revision ~= started then return end
			if success and type(response) == "table" then payload = response end
			if not win.isOpen() then return end
			handle.render()
			local delay = SETTINGS.retrySeconds[attempt]
			if delay and (not payload or payload.ready == false) then
				task.delay(delay, function()
					if win.isOpen() and revision == started then fetch(attempt + 1) end
				end)
			end
		end)
	end

	Remotes.listen("Leaderboard", "Updated", function(update)
		if type(update) ~= "table" then return end
		revision += 1
		payload = update
		if win.isOpen() then handle.render() end
	end)

	handle.open = function(args)
		if args and type(args.board) == "string" then currentBoard = args.board end
		if args and (args.mode == "all" or args.mode == "week") then mode = args.mode end
		win.open()
		list.CanvasPosition = Vector2.zero
		if payload == nil or os.clock() - lastFetch > SETTINGS.minFetchGap then fetch(1) end
		handle.render()
		tickToken += 1
		local token = tickToken
		task.spawn(function()
			while win.isOpen() and token == tickToken do
				countdown()
				task.wait(SETTINGS.tickSeconds)
			end
		end)
	end
	handle.close = function() win.close() end
	handle.isOpen = win.isOpen
	return handle
end
