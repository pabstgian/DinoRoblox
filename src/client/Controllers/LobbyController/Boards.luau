--!strict
--[[
	Boards – füllt die Bestenlisten-Tafeln der Lobby mit den Daten des LeaderboardService.

	Der Server baut nur das Gerüst (LobbyService/BoardHall.luau): Tafel-Teil mit Tag "LobbyBoard",
	Attribut BoardId ("Wins", "Collection", "Level") und SurfaceGui "BoardGui" > "Root" mit
	"Row1".."RowN" (je "Rank", "Name", "Value"), "Footer" und "Status".

	Welle C 08.12.2026: 9 Tafeln (Welle B). Wert-Spalte und Fusszeile zeigen `display` ("Secret · Rainbow",
	"87,5 %"), sonst Leaderboards.formatValue, sonst die Zahl. Die Tafeln zeigen die Allzeit-Listen; die
	Wochen-Listen stehen im Menü-Fenster (Windows/Leaderboards.luau).

	Daten: Net.func("Leaderboard", "GetBoards") einmal beim Start (Wiederholung, bis der Server bereit
	ist), danach nur noch das Ereignis Net.event("Leaderboard", "Updated") (ca. alle 5 Minuten).
	Das ist Weg A aus docs/systeme/Leaderboards.md. Der Client löst keinen DataStore-Zugriff aus.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Style = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Theme") :: ModuleScript)
local Boards = {}

type RowLabels = { rank: TextLabel, name: TextLabel, value: TextLabel }

type Binding = {
	part: BasePart,
	id: string,
	rows: { RowLabels },
	footer: TextLabel,
	status: TextLabel,
}

local bindings: { [BasePart]: Binding } = {}
local lastPayload: any = nil
local config: any = nil

--- Welle C 08.12.2026: Config/Leaderboards (formatValue) für Werte ohne `display` (alter Server). Fehlt sie: Zahl.
local LeaderboardsConfig: any = nil
do
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local configFolder = if shared then shared:FindFirstChild("Config") else nil
	local module = if configFolder then configFolder:FindFirstChild("Leaderboards") else nil
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			LeaderboardsConfig = result
		end
	end
end

--- 12345 -> "12'345" (Schweizer Schreibweise wie im Prompt).
local function formatNumber(n: number): string
	local text = tostring(math.floor(n + 0.5))
	local reversed = string.reverse(text)
	local grouped = string.gsub(reversed, "(%d%d%d)", "%1'")
	grouped = string.reverse(grouped)
	if string.sub(grouped, 1, 1) == "'" then
		grouped = string.sub(grouped, 2)
	end
	return grouped
end

--- Welle C 08.12.2026: Anzeige eines Werts. `display` vom Server ("Secret · Rainbow", "87,5 %"), sonst
--- Leaderboards.formatValue (gleiche Regel), sonst die Zahl. `withUnit`: Einheit hinter die Zahl (Fusszeile).
local function valueText(boardId: string, value: any, display: any, unit: string, withUnit: boolean): string
	if type(display) == "string" and display ~= "" then
		return display
	end
	if type(value) ~= "number" then
		return ""
	end
	if LeaderboardsConfig and type(LeaderboardsConfig.formatValue) == "function" then
		local ok, formatted = pcall(LeaderboardsConfig.formatValue, boardId, value)
		if ok and type(formatted) == "string" and formatted ~= "" then
			return formatted
		end
	end
	local text = formatNumber(value)
	if withUnit and unit ~= "" then
		text ..= " " .. unit
	end
	return text
end

local function render(binding: Binding, payload: any)
	local b = config.boards
	local text = config.text
	local rows = binding.rows

	local function clearRows()
		binding.footer.Text = ""
		for _, row in rows do
			if row.rank.Parent and row.rank.Parent:IsA("GuiObject") then row.rank.Parent.Visible = false end
			row.rank.Text = ""
			row.name.Text = ""
			row.value.Text = ""
		end
	end

	if type(payload) ~= "table" then
		clearRows()
		binding.status.Text = text.boardsLoading
		binding.status.Visible = true
		return
	end
	if payload.enabled == false then
		clearRows()
		binding.status.Text = text.boardsOff
		binding.status.Visible = true
		return
	end
	if payload.ready == false then
		clearRows()
		binding.status.Text = text.boardsLoading
		binding.status.Visible = true
		return
	end

	local board = if type(payload.boards) == "table" then payload.boards[binding.id] else nil
	local entries: { any } = if type(board) == "table" and type(board.entries) == "table" then board.entries else {}
	local unit = if type(board) == "table" and type(board.unitLabel) == "string" then board.unitLabel else ""
	local myId = Players.LocalPlayer.UserId

	if #entries == 0 then
		clearRows()
		binding.status.Text = text.boardsEmpty
		binding.status.Visible = true
	else
		binding.status.Visible = false
		for i, row in rows do
			local entry = entries[i]
			if row.rank.Parent and row.rank.Parent:IsA("GuiObject") then row.rank.Parent.Visible = true end
			if type(entry) == "table" then
				local rank = if type(entry.rank) == "number" then entry.rank else i
				row.rank.Text = "#" .. tostring(rank)
				row.rank.TextColor3 = b.rankColors[rank] or b.mutedColor
				row.name.Text = if type(entry.name) == "string" then entry.name else "?"
				row.name.TextColor3 = if entry.userId == myId then b.selfColor else b.textColor
				-- Welle C 08.12.2026: `display` statt Punktzahl/Promille (Seltenster Dino, Siegquote)
				row.value.Text = valueText(binding.id, entry.value, entry.display, unit, false)
				row.value.TextColor3 = if entry.userId == myId then b.selfColor else Style.colors.coins
			else
				row.rank.Text = "-"
				row.rank.TextColor3 = b.mutedColor
				row.name.Text = ""
				row.value.Text = ""
			end
		end
	end

	-- Fusszeile: eigener Wert und Rang
	local me = if type(payload.me) == "table" then payload.me[binding.id] else nil
	if type(me) == "table" and type(me.value) == "number" and me.value > 0 then
		local mine = valueText(binding.id, me.value, me.display, unit, true)
		if type(me.rank) == "number" then
			binding.footer.Text = string.format(text.boardsYouRank, me.rank, mine)
		else
			binding.footer.Text = string.format(text.boardsYou, mine)
		end
	else
		binding.footer.Text = text.boardsNote
	end
end

--- Welle C 08.12.2026: Listen mit Text-Werten ("Mythisch · Rainbow") brauchen eine breitere Wert-Spalte. Das Gerüst
--- vom Server (BoardHall.luau) hat Name 0.18 + 0.5 und Wert 0.69 + 0.28; dort fiel der Text auf die kleinste
--- Schrift (12) und lief in die Namen. Hier: Name schmaler (lange Namen enden mit "…"), Wert breiter.
-- STUDIO-TEST: "Mythisch · Rainbow" auf der 10-Studs-Tafel lesbar? Namen bis ca. 10 Zeichen ohne "…"?
local WIDE_VALUE = {
	formats = { rarity = true } :: { [string]: boolean },
	nameWidth = 0.38,
	valueX = 0.57,
	valueWidth = 0.4,
}

local function widenValueColumn(boardId: string, root: Instance, rows: { RowLabels })
	if not (LeaderboardsConfig and type(LeaderboardsConfig.get) == "function") then
		return
	end
	local ok, def = pcall(LeaderboardsConfig.get, boardId)
	if not (ok and type(def) == "table" and WIDE_VALUE.formats[def.format]) then
		return
	end
	local function resize(name: Instance?, value: Instance?)
		if name and name:IsA("GuiObject") then
			name.Size = UDim2.fromScale(WIDE_VALUE.nameWidth, name.Size.Y.Scale)
		end
		if value and value:IsA("GuiObject") then
			value.Position = UDim2.fromScale(WIDE_VALUE.valueX, value.Position.Y.Scale)
			value.Size = UDim2.fromScale(WIDE_VALUE.valueWidth, value.Size.Y.Scale)
		end
	end
	local header = root:FindFirstChild("Header")
	if header then
		resize(header:FindFirstChild("Name"), header:FindFirstChild("Value"))
	end
	for _, row in rows do
		resize(row.name, row.value)
	end
end

-- Dasselbe Farbschema wie im Fenster. Der Server liefert weiterhin nur das Gerüst.
local function decorate(root: Instance, rows: { RowLabels }, footer: TextLabel, status: TextLabel)
	if not root:IsA("Frame") or root:FindFirstChild("StandingsGradient") then return end
	local colors = Style.colors
	local function shade(frame: GuiObject, top: Color3, bottom: Color3)
		frame.BackgroundColor3 = colors.white
		frame.BackgroundTransparency = 0
		local g = Instance.new("UIGradient")
		g.Name = "StandingsGradient"
		g.Color = ColorSequence.new(top, bottom)
		g.Rotation = 90
		g.Parent = frame
	end
	local function style(label: TextLabel, cap: number, outline: number)
		label.Font = Style.fonts.text
		label.TextColor3 = colors.white
		label.TextScaled = true
		local limit = label:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint")
		limit.MinTextSize = 8
		limit.MaxTextSize = cap
		limit.Parent = label
		label.TextStrokeTransparency = 1
		local border = Instance.new("UIStroke")
		border.Thickness = outline
		border.Color = colors.outline
		border.Parent = label
	end
	shade(root, colors.panelTop, colors.panelBottom)
	local title = root:FindFirstChild("Title")
	if title and title:IsA("TextLabel") then
		title.BackgroundTransparency = 1
		title.ZIndex = 4
		title.Size = UDim2.fromScale(.94,.103)
		title.Position = UDim2.fromScale(.03,0)
		style(title, 38, 3.5)
		local bar = Instance.new("ImageLabel")
		bar.Name = "Studs"
		bar.Image = Style.studs.image
		bar.ImageTransparency = Style.studs.headerTransparency
		bar.ScaleType = Enum.ScaleType.Tile
		bar.TileSize = UDim2.fromOffset(58,58)
		bar.Size = UDim2.fromScale(1,.105)
		bar.BorderSizePixel = 0
		shade(bar, Style.families.collect.top, Style.families.collect.bottom)
		bar.Parent = root
	end
	local header = root:FindFirstChild("Header")
	if header then
		for _, item in header:GetChildren() do
			if item:IsA("TextLabel") then
				style(item, 18, 1.5)
				item.TextColor3 = colors.textDim
			end
		end
	end
	for i, row in rows do
		local band = row.rank.Parent
		if band and band:IsA("Frame") then
			band.BackgroundColor3 = if i%2 == 1 then colors.field else colors.panelBottom
			band.BackgroundTransparency = .09
			band.Size = UDim2.fromScale(.96,.70/#rows)
			band.Position = UDim2.fromScale(.02,.154 + (i-1)*.765/#rows)
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(.16, 0)
			corner.Parent = band
		end
		for _, label in {row.rank,row.name,row.value} do
			style(label, 23, 1.8)
		end
	end
	style(footer, 20, 1.7)
	footer.TextColor3 = colors.coins
	footer.Position = UDim2.fromScale(.04,.92)
	footer.Size = UDim2.fromScale(.92,.08)
	style(status, 26, 2.4)
	status.Size = UDim2.fromScale(.84,.25)
	status.Position = UDim2.fromScale(.08,.41)
end

local function bind(part: BasePart)
	if bindings[part] then
		return
	end
	local id = part:GetAttribute("BoardId")
	if type(id) ~= "string" then
		return
	end
	task.spawn(function()
		local gui = part:WaitForChild("BoardGui", 15)
		local root = if gui then gui:WaitForChild("Root", 15) else nil
		if not root then
			return
		end
		local rows: { RowLabels } = {}
		for i = 1, config.boards.rows do
			local row = root:WaitForChild("Row" .. tostring(i), 10)
			local rank = if row then row:FindFirstChild("Rank") else nil
			local name = if row then row:FindFirstChild("Name") else nil
			local value = if row then row:FindFirstChild("Value") else nil
			if not (rank and name and value and rank:IsA("TextLabel") and name:IsA("TextLabel") and value:IsA("TextLabel")) then
				return
			end
			rows[i] = { rank = rank, name = name, value = value }
		end
		local footer = root:FindFirstChild("Footer")
		local status = root:FindFirstChild("Status")
		if not (footer and status and footer:IsA("TextLabel") and status:IsA("TextLabel")) then
			return
		end
		if bindings[part] or part.Parent == nil then
			return
		end
		widenValueColumn(id, root, rows)
		decorate(root, rows, footer, status)
		local binding: Binding = { part = part, id = id, rows = rows, footer = footer, status = status }
		bindings[part] = binding
		render(binding, lastPayload)
	end)
end

local function apply(payload: any)
	lastPayload = payload
	for _, binding in bindings do
		render(binding, payload)
	end
end

--- Startet die Anzeige. `Net` = Shared.Net, `lobbyConfig` = Config/Lobby.luau.
function Boards.start(Net: any, lobbyConfig: any)
	config = lobbyConfig

	CollectionService:GetInstanceAddedSignal("LobbyBoard"):Connect(function(inst: Instance)
		if inst:IsA("BasePart") then
			bind(inst)
		end
	end)
	CollectionService:GetInstanceRemovedSignal("LobbyBoard"):Connect(function(inst: Instance)
		if inst:IsA("BasePart") then
			bindings[inst] = nil
		end
	end)
	for _, inst in CollectionService:GetTagged("LobbyBoard") do
		if inst:IsA("BasePart") then
			bind(inst)
		end
	end

	task.spawn(function()
		-- Ereignis zuerst verbinden (verpasst nichts), danach Anfrage mit Wiederholung
		local okEvent, updated = pcall(Net.event, "Leaderboard", "Updated")
		if okEvent then
			(updated :: RemoteEvent).OnClientEvent:Connect(apply)
		else
			warn("[LobbyController] Bestenlisten-Ereignis nicht gefunden (LeaderboardService fehlt?).")
		end
		local okFunc, getBoards = pcall(Net.func, "Leaderboard", "GetBoards")
		if not okFunc then
			warn("[LobbyController] Bestenlisten-Abfrage nicht gefunden (LeaderboardService fehlt?).")
			return
		end
		for attempt = 1, config.client.boardsRetries do
			local ok, payload = pcall(function()
				return (getBoards :: RemoteFunction):InvokeServer()
			end)
			if ok and type(payload) == "table" then
				apply(payload)
				if payload.ready ~= false then
					return
				end
			end
			task.wait(config.client.boardsRetryDelay * attempt)
		end
	end)
end

return Boards
