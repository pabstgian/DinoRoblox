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
local RunService = game:GetService("RunService")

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
		bar.Image = if Style.studs.enabled then Style.studs.image else ""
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

---------------------------------------------------------------------------
-- Preis-Schild über den Tafeln (16.12.2026, Wunsch des Nutzers)
-- Gerüst vom Server (MapService/LobbyDetail/Stations): Fläche "RewardSign" (Tag RewardSign) und Marker
-- "RewardDinoSpot" (Tag RewardDinoSpot). Hier: Tafel im Spiel-Stil, Preis der Woche, Countdown bis
-- Wochenende und der Preis-Dino (Config/Leaderboards.weekly.showcase). Start-Woche: weekly.launch.
---------------------------------------------------------------------------
type SignView = { part: BasePart, family: string?, header: TextLabel, prize: TextLabel, note: TextLabel,
	timer: TextLabel, headerBar: Frame, banner: Frame, prizeGradient: UIGradient }
local signs: { [BasePart]: SignView } = {}
local dinoSpots: { [BasePart]: { model: Model?, key: string? } } = {}
local DinoBuilder: any = nil
local RarityConfig: any = nil
local VariantConfig: any = nil
do
	local okB, builder = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("DinoBuilder") :: ModuleScript)
	end)
	DinoBuilder = if okB then builder else nil
	local okR, rar = pcall(function()
		return require(ReplicatedStorage.Shared.Config:WaitForChild("Rarities") :: ModuleScript)
	end)
	RarityConfig = if okR then rar else nil
	local okV, var = pcall(function()
		return require(ReplicatedStorage.Shared.Config:WaitForChild("Variants") :: ModuleScript)
	end)
	VariantConfig = if okV then var else nil
end

--- Preis der laufenden Woche: rarity, variant, special, endsAt.
local function currentPrize(): (string, string, boolean, number)
	local week = LeaderboardsConfig.weekOf(os.time())
	local weekly = if type(lastPayload) == "table" and type(lastPayload.weekly) == "table" then lastPayload.weekly else nil
	local launchWeek = if weekly and type(weekly.launchWeek) == "number" then weekly.launchWeek else nil
	local rarity, variant, special = LeaderboardsConfig.weeklyReward(week, launchWeek, launchWeek == nil)
	return rarity, variant, special, LeaderboardsConfig.weekStart(week + 1)
end

local function displayNameOf(config: any, id: string): string
	local def = if config and type(config.get) == "function" then config.get(id) else nil
	return if type(def) == "table" and type(def.displayName) == "string" then def.displayName else id
end

--- 20.12.2026 (Wunsch des Nutzers: "nicht Secret Diamond, einfach Secret und dann der Name von dem Dino"): Ist der
--- Bestenlisten-Dino an (Config/Leaderboards.weeklyDino, Kronarok für die Top 3), zeigt das Schild "SECRET KRONAROK"
--- und diesen Dino auf dem Sockel. Rückgabe: dinoId und Schild-Text, sonst nil.
local function headlineDino(): (string?, string?)
	local wd = LeaderboardsConfig and LeaderboardsConfig.weeklyDino
	if not (type(wd) == "table" and wd.enabled and type(wd.dinoId) == "string") then
		return nil, nil
	end
	local name = wd.dinoId
	pcall(function()
		local Dinos = require(ReplicatedStorage.Shared.Config:WaitForChild("Dinos") :: ModuleScript) :: any
		local def = Dinos.byId and Dinos.byId[wd.dinoId]
		if type(def) == "table" and type(def.displayName) == "string" then
			name = def.displayName
		end
	end)
	return wd.dinoId, string.upper(`{displayNameOf(RarityConfig, "Secret")} {name}`)
end

local function countdownText(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local d = seconds // 86400
	local h = (seconds % 86400) // 3600
	local m = (seconds % 3600) // 60
	local s = seconds % 60
	if d > 0 then
		return string.format("%dT %02dh %02dm", d, h, m)
	end
	return string.format("%02d:%02d:%02d", h, m, s)
end

local function outlined(label: TextLabel, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness
	stroke.Color = Style.colors.outline
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = label
end

local function signLabel(parent: Instance, name: string, text: string, pos: UDim2, size: UDim2, color: Color3, stroke: number, maxSize: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = pos
	label.Size = size
	label.Font = Style.fonts.title
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.ZIndex = 5
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxSize
	limit.Parent = label
	outlined(label, stroke)
	label.Parent = parent
	return label
end

local function gradientOf(frame: GuiObject, top: Color3, bottom: Color3): UIGradient
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(top, bottom)
	g.Rotation = 90
	g.Parent = frame
	return g
end

-- 16.12.2026 (Wunsch des Nutzers: "richtiges Schild, Holzstil, passend zu unserem Stil"): Holzoptik ohne neue Bilder.
-- Planken, Fugen, Maserung und Nägel sind Frames mit Verläufen; die Schrift bleibt weiss mit dicker dunkler Kontur.
-- Den 3D-Rahmen (Balken, Kopfleiste, Pfosten) baut der Server (LobbyDetail/Stations.rewardSign).
local WOOD = {
	light = Color3.fromRGB(222, 168, 104),
	mid = Color3.fromRGB(190, 132, 74),
	dark = Color3.fromRGB(146, 94, 52),
	seam = Color3.fromRGB(74, 44, 24),
	grain = Color3.fromRGB(122, 76, 40),
	shine = Color3.fromRGB(255, 230, 178),
	boxTop = Color3.fromRGB(112, 72, 42),
	boxBottom = Color3.fromRGB(76, 46, 26),
	nail = Color3.fromRGB(96, 88, 82),
	nailShine = Color3.fromRGB(232, 226, 212),
	caption = Color3.fromRGB(255, 216, 150),
}

local function guiFrame(parent: Instance, name: string, pos: UDim2, size: UDim2, color: Color3, z: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Position = pos
	frame.Size = size
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.ZIndex = z
	frame.Parent = parent
	return frame
end

local function rounded(frame: GuiObject, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = frame
end

--- Nagelkopf: runder dunkler Knopf mit Kontur und hellem Glanzpunkt.
local function nail(parent: Instance, pos: UDim2, sizePx: number, z: number)
	local head = guiFrame(parent, "Nail", pos, UDim2.fromOffset(sizePx, sizePx), WOOD.nail, z)
	head.AnchorPoint = Vector2.new(0.5, 0.5)
	rounded(head, UDim.new(0.5, 0))
	local edge = Instance.new("UIStroke")
	edge.Thickness = 3
	edge.Color = Style.colors.outline
	edge.Parent = head
	local shine = guiFrame(head, "Shine", UDim2.fromScale(0.2, 0.16), UDim2.fromScale(0.38, 0.38), WOOD.nailShine, z + 1)
	rounded(shine, UDim.new(0.5, 0))
end

--- Eine Planke: Holz-Verlauf (`tint` 0 hell .. 1 dunkel), helle Oberkante, Maserung, Nägel an beiden Enden und
--- optional eine Stoss-Fuge bei `joint` (0..1, ohne Nägel, damit der Text frei bleibt). Die Fugen zwischen den Planken zeigt der dunkle Untergrund.
local function plank(parent: Instance, name: string, y: number, h: number, tint: number, seed: number, joint: number?, z: number): Frame
	local board = guiFrame(parent, name, UDim2.fromScale(0, y), UDim2.fromScale(1, h), Color3.new(1, 1, 1), z)
	rounded(board, UDim.new(0, 12))
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WOOD.light:Lerp(WOOD.dark, tint)),
		ColorSequenceKeypoint.new(0.55, WOOD.mid:Lerp(WOOD.dark, tint)),
		ColorSequenceKeypoint.new(1, WOOD.dark:Lerp(WOOD.seam, tint * 0.5)),
	})
	g.Rotation = 90
	g.Parent = board
	local shine = guiFrame(board, "Shine", UDim2.new(0, 14, 0, 3), UDim2.new(1, -28, 0, 5), WOOD.shine, z + 1)
	shine.BackgroundTransparency = 0.5
	rounded(shine, UDim.new(0.5, 0))
	for k = 1, 3 do
		local gx = (seed * 0.31 + k * 0.27) % 0.72 + 0.04
		local gy = 0.28 + ((seed + k) % 3) * 0.22
		local line = guiFrame(board, "Grain", UDim2.fromScale(gx, gy), UDim2.new(0.12 + 0.05 * ((seed + k) % 3), 0, 0, 4), WOOD.grain, z + 1)
		line.BackgroundTransparency = 0.55
		rounded(line, UDim.new(0.5, 0))
	end
	if joint then
		local seam = guiFrame(board, "Joint", UDim2.fromScale(joint, 0), UDim2.new(0, 6, 1, 0), WOOD.seam, z + 1)
		seam.AnchorPoint = Vector2.new(0.5, 0)
		seam.BackgroundTransparency = 0.25
	end
	nail(board, UDim2.new(0, 22, 0.5, 0), 22, z + 2)
	nail(board, UDim2.new(1, -22, 0.5, 0), 22, z + 2)
	return board
end

local function buildSign(part: BasePart)
	if signs[part] then
		return
	end
	local width = (part:GetAttribute("SignWidth") :: number?) or part.Size.X
	local height = (part:GetAttribute("SignHeight") :: number?) or part.Size.Y
	local gui = Instance.new("SurfaceGui")
	gui.Name = "RewardGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.15 -- leicht vom Licht beeinflusst, wirkt mehr wie Holz als wie ein Bildschirm
	gui.MaxDistance = 260
	gui.ClipsDescendants = false
	local px = Vector2.new(width * 40, height * 40)

	-- Untergrund (dunkle Fugen zwischen den Planken), dicker dunkler Rand wie im Spiel-Stil
	local panel = guiFrame(gui, "Panel", UDim2.fromScale(0.5, 0.5), UDim2.new(1, -12, 1, -12), WOOD.seam, 1)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	rounded(panel, UDim.new(0, 20))
	local edge = Instance.new("UIStroke")
	edge.Thickness = 6
	edge.Color = Style.colors.outline
	edge.Parent = panel
	local boards = guiFrame(panel, "Boards", UDim2.fromOffset(6, 6), UDim2.new(1, -12, 1, -12), WOOD.seam, 1)
	boards.BackgroundTransparency = 1

	-- Header-Planke (dunkler) mit gemaltem Banner in der Familien-Farbe (updateSigns) und Titel
	local headerBar = plank(boards, "Header", 0, 0.29, 0.55, 1, nil, 2)
	local banner = guiFrame(headerBar, "Banner", UDim2.fromScale(0.5, 0.52), UDim2.fromScale(0.58, 0.78), Color3.new(1, 1, 1), 5)
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	rounded(banner, UDim.new(0, 26))
	local bannerEdge = Instance.new("UIStroke")
	bannerEdge.Thickness = 7
	bannerEdge.Color = Style.colors.outline
	bannerEdge.Parent = banner
	local studs = Instance.new("ImageLabel")
	studs.Name = "Studs"
	studs.BackgroundTransparency = 1
	studs.Image = if Style.studs.enabled then Style.studs.image else ""
	studs.ImageTransparency = Style.studs.headerTransparency
	studs.ScaleType = Enum.ScaleType.Tile
	studs.TileSize = UDim2.fromOffset(70, 70)
	studs.Size = UDim2.fromScale(1, 1)
	studs.ZIndex = 6
	studs.Parent = banner
	rounded(studs, UDim.new(0, 26))
	nail(banner, UDim2.new(0, 26, 0.5, 0), 22, 7)
	nail(banner, UDim2.new(1, -26, 0.5, 0), 22, 7)
	local header = signLabel(banner, "Title", "", UDim2.fromScale(0.07, 0.08), UDim2.fromScale(0.86, 0.84), Color3.new(1, 1, 1), 7, 92)
	header.ZIndex = 8

	-- Drei Planken für den Inhalt, Stoss-Fugen versetzt
	local rowTop, gap = 0.305, 0.012
	local rowH = (1 - rowTop - 2 * gap) / 3
	for i, joint in { 0.22, 0.47, 0.31 } do
		plank(boards, "Plank" .. i, rowTop + (i - 1) * (rowH + gap), rowH, 0.12 * ((i + 1) % 3), i + 3, joint, 2)
	end

	-- Inhalt: links Preis, rechts Countdown
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromScale(0.03, 0.33)
	body.Size = UDim2.fromScale(0.94, 0.64)
	body.ZIndex = 6
	body.Parent = panel
	signLabel(body, "Top", "TOP 3 WIN A", UDim2.fromScale(0, 0.14), UDim2.fromScale(0.62, 0.28), Color3.new(1, 1, 1), 5, 64).ZIndex = 7
	local prize = signLabel(body, "Prize", "", UDim2.fromScale(0, 0.44), UDim2.fromScale(0.62, 0.5), Color3.new(1, 1, 1), 8, 140)
	prize.ZIndex = 7
	local prizeGradient = Instance.new("UIGradient")
	prizeGradient.Rotation = 0
	prizeGradient.Parent = prize
	local note = signLabel(body, "Note", "", UDim2.fromScale(0, 0.73), UDim2.fromScale(0.62, 0.24), Style.colors.coins, 5, 58)
	note.Visible = false -- 16.12.2026: Zusatzzeile weg (Wunsch des Nutzers), Text sitzt tiefer

	-- Countdown-Box aus dunklem Holz mit heller Innenkante und Nägeln in den Ecken
	local clock = guiFrame(body, "Countdown", UDim2.fromScale(1, 0.5), UDim2.fromScale(0.35, 0.9), Color3.new(1, 1, 1), 7)
	clock.AnchorPoint = Vector2.new(1, 0.5)
	gradientOf(clock, WOOD.boxTop, WOOD.boxBottom)
	rounded(clock, UDim.new(0, 30))
	local clockStroke = Instance.new("UIStroke")
	clockStroke.Thickness = 8
	clockStroke.Color = Style.colors.outline
	clockStroke.Parent = clock
	local inset = guiFrame(clock, "Inset", UDim2.fromScale(0.5, 0.5), UDim2.new(1, -22, 1, -22), WOOD.boxTop, 8)
	inset.AnchorPoint = Vector2.new(0.5, 0.5)
	inset.BackgroundTransparency = 1
	rounded(inset, UDim.new(0, 22))
	local insetStroke = Instance.new("UIStroke")
	insetStroke.Thickness = 3
	insetStroke.Color = WOOD.light
	insetStroke.Transparency = 0.45
	insetStroke.Parent = inset
	for _, corner in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
		nail(clock, UDim2.new(corner.X, if corner.X == 0 then 26 else -26, corner.Y, if corner.Y == 0 then 26 else -26), 18, 9)
	end
	signLabel(clock, "Caption", "LEFT", UDim2.fromScale(0.08, 0.06), UDim2.fromScale(0.84, 0.3), WOOD.caption, 4, 60).ZIndex = 10
	local timer = signLabel(clock, "Time", "", UDim2.fromScale(0.06, 0.36), UDim2.fromScale(0.88, 0.5), Color3.new(1, 1, 1), 6, 96)
	timer.ZIndex = 10

	-- Blätter an den oberen Ecken (wie bei den Fenstern), auf der Header-Planke
	local decor = Style.decor
	if decor and decor.enabled then
		for _, item in { { decor.topLeft, Vector2.new(0, 0), UDim2.fromOffset(-8, -12) }, { decor.topRight, Vector2.new(1, 0), UDim2.new(1, 8, 0, -12) } } do
			local leaf = Instance.new("ImageLabel")
			leaf.Name = "Leaf"
			leaf.BackgroundTransparency = 1
			leaf.Image = item[1]
			leaf.AnchorPoint = item[2]
			leaf.Position = item[3]
			leaf.Size = UDim2.fromOffset(math.floor(px.Y * 0.4), math.floor(px.Y * 0.4))
			leaf.ZIndex = 12
			leaf.Parent = panel
		end
	end

	gui.Parent = part
	signs[part] = { part = part, family = nil, header = header, prize = prize, note = note, timer = timer,
		headerBar = headerBar, banner = banner, prizeGradient = prizeGradient }
end

local function updateSigns()
	if next(signs) == nil then
		return
	end
	local rarity, variant, special, endsAt = currentPrize()
	local family = if special then "purple" else "amber"
	local variantText = displayNameOf(VariantConfig, variant)
	local rarityText = displayNameOf(RarityConfig, rarity)
	local left = countdownText(endsAt - os.time())
	for part, view in signs do
		if part.Parent == nil then
			signs[part] = nil
			continue
		end
		if view.family ~= family then
			view.family = family
			local colors = Style.families[family]
			-- Holzstil: nur das gemalte Banner auf der Header-Planke trägt die Familien-Farbe
			local old = view.banner:FindFirstChildOfClass("UIGradient")
			if old then
				old:Destroy()
			end
			gradientOf(view.banner, colors.top, colors.bottom)
			view.header.Text = if special then "LAUNCH WEEK" else "WEEKLY PRIZE"
			local _, headline = headlineDino()
			view.prize.Text = headline or string.upper(`{variantText} {rarityText}-Dino!`)
			view.prizeGradient.Color = if special
				then ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(140, 240, 255)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 150, 240)),
				})
				else ColorSequence.new(Color3.fromRGB(255, 232, 90), Color3.fromRGB(255, 170, 40))
			view.note.Text = if special then "First week only!" else "On every leaderboard, new every week"
		end
		view.timer.Text = left
	end
end

--- Chance "1 zu N", den Preis-Dino in seinem Heim-Ei zu ziehen (ohne Glück): Seltenheit im Ei-Platz / Arten dieser
--- Seltenheit im Ei × Varianten-Chance. nil, wenn etwas fehlt. 16.12.2026 (Wunsch des Nutzers).
local function oddsText(dinoId: string, variant: string, special: boolean): string?
	-- Fester Text aus der Config hat Vorrang (Wunsch des Nutzers: "1 zu 100000")
	local show = LeaderboardsConfig.weekly.showcase or {}
	local fixed = if special then show.launchOdds else show.normalOdds
	if type(fixed) == "string" and fixed ~= "" then
		return fixed
	end
	local ok, result = pcall(function(): string?
		local Eggs = require(ReplicatedStorage.Shared.Config:WaitForChild("Eggs") :: ModuleScript) :: any
		local eggId = Eggs.homeEggOf(dinoId)
		local egg = if eggId then Eggs.get(eggId) else nil
		local rarity = Eggs.rarityPlan[dinoId]
		if egg == nil or rarity == nil then
			return nil
		end
		local same = 0
		for _, id in egg.pool do
			if Eggs.rarityPlan[id] == rarity then
				same += 1
			end
		end
		-- 16.12.2026 (Wunsch des Nutzers: Anzeige = echte Chance): dieselbe Formel wie der Server (Packs.eggOdds mit
		-- Glück 1, Rückgriff im Pool) und die Varianten-Faktoren des Eis (Spezial-Ei: Shiny ×3 usw., Packs.variantMultipliers).
		-- Vorher Eggs.oddsForSlot und Varianten ohne Ei-Faktor (Shiny Secret T-Rex zeigte darum 3× zu selten).
		local Packs = require(ReplicatedStorage.Shared.Config:WaitForChild("Packs") :: ModuleScript) :: any
		local rarityChance = (Packs.eggOdds(1, egg, nil, nil) or {})[rarity] or 0
		local variantChance = (VariantConfig.getProbabilities(Packs.variantMultipliers(egg, nil)) or {})[variant] or 0
		local p = rarityChance / math.max(same, 1) * variantChance
		if p <= 0 then
			return nil
		end
		return `Chance: 1 in {formatNumber(1 / p)}\nin the {egg.displayName}`
	end)
	return if ok then result else nil
end

local function attachOdds(model: Model, text: string?)
	if text == nil then
		return
	end
	local root = model.PrimaryPart
	if root == nil then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "OddsTag"
	gui.Size = UDim2.fromScale(9.1, 1.82)
	gui.StudsOffsetWorldSpace = Vector3.new(0, model:GetExtentsSize().Y + 1.8, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 220
	gui.Adornee = root
	local box = Instance.new("Frame")
	box.Size = UDim2.fromScale(1, 1)
	box.BorderSizePixel = 0
	box.Parent = gui
	gradientOf(box, Style.colors.panelTop, Style.colors.panelBottom)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = box
	local edge = Instance.new("UIStroke")
	edge.Thickness = 3
	edge.Color = Style.colors.outline
	edge.Parent = box
	local label = signLabel(box, "Odds", text, UDim2.fromScale(0.05, 0.08), UDim2.fromScale(0.9, 0.84), Color3.new(1, 1, 1), 2, 40)
	label.TextWrapped = true
	gui.Parent = root
end

---------------------------------------------------------------------------
-- Preis-Dino "krasser" (16.12.2026, Wunsch des Nutzers): keine Outline (VariantLook-Highlight weg, nur bei diesem
-- Dino, auch wenn es später wieder auftaucht), dazu helles Licht, Funkeln am Körper, aufsteigende Funken und ein
-- Lichtkegel vom Sockel. Keine neuen Bilder: eingebaute Partikel-Textur. VariantLook selbst bleibt unverändert.
---------------------------------------------------------------------------
local SHOWCASE = {
	sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	spinSpeed = 0.3, -- rad/s, eine Runde in ca. 21 s
	spinDistance = 170, -- nur so nah an der Kamera wird gedreht
	spinHz = 30, -- höchstens so oft pro Sekunde
	shiny = { light = Color3.fromRGB(205, 248, 255), a = Color3.fromRGB(120, 228, 255), b = Color3.fromRGB(255, 255, 255) },
	normal = { light = Color3.fromRGB(255, 228, 160), a = Color3.fromRGB(255, 200, 80), b = Color3.fromRGB(255, 250, 225) },
}

--- Entfernt jedes Highlight (Outline) am Preis-Dino, jetzt und später (VariantLookController schaltet nur vorhandene).
local function stripHighlight(model: Model)
	for _, item in model:GetDescendants() do
		if item:IsA("Highlight") then
			item:Destroy()
		end
	end
	model.DescendantAdded:Connect(function(item: Instance)
		if item:IsA("Highlight") then
			task.defer(function()
				if item.Parent then
					item:Destroy()
				end
			end)
		end
	end)
end

local function fxPart(name: string, cf: CFrame, size: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	part.CFrame = cf
	part.Parent = parent
	return part
end

--- Licht, Funkeln und Lichtkegel. Die Teile hängen im Modell und drehen mit; der Kegel steht auf der Drehachse.
local function addShowcaseFx(model: Model, spot: BasePart, special: boolean)
	local tone = if special then SHOWCASE.shiny else SHOWCASE.normal
	local boxCf, size = model:GetBoundingBox()

	-- Funkeln am Körper + helles Licht
	local body = fxPart("ShowcaseBody", boxCf, Vector3.new(math.max(size.X * 0.8, 1), math.max(size.Y * 0.8, 1), math.max(size.Z * 0.8, 1)), model)
	local light = Instance.new("PointLight")
	light.Name = "ShowcaseLight"
	light.Color = tone.light
	light.Brightness = 2.6
	light.Range = math.clamp(size.Y * 1.7, 14, 26)
	light.Shadows = false
	light.Parent = body
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "ShowcaseSparkle"
	sparkle.Texture = SHOWCASE.sparkle
	sparkle.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	sparkle.Color = ColorSequence.new(tone.a, tone.b)
	sparkle.LightEmission = 1
	sparkle.LightInfluence = 0
	sparkle.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.35, 1.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparkle.Lifetime = NumberRange.new(0.7, 1.4)
	sparkle.Rate = 16
	sparkle.Speed = NumberRange.new(0.2, 1)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Rotation = NumberRange.new(0, 360)
	sparkle.RotSpeed = NumberRange.new(-120, 120)
	sparkle.Parent = body

	-- Aufsteigende Funken vom Sockel und Lichtkegel (zwei Strahlen, immer zur Kamera gedreht)
	local base = fxPart("ShowcaseBase", spot.CFrame * CFrame.new(0, 0.15, 0), Vector3.new(10, 0.2, 10), model)
	local rise = Instance.new("ParticleEmitter")
	rise.Name = "ShowcaseRise"
	rise.Texture = SHOWCASE.sparkle
	rise.EmissionDirection = Enum.NormalId.Top
	rise.Color = ColorSequence.new(tone.b, tone.a)
	rise.LightEmission = 1
	rise.LightInfluence = 0
	rise.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(1, 0),
	})
	rise.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	rise.Lifetime = NumberRange.new(1.6, 2.6)
	rise.Rate = 10
	rise.Speed = NumberRange.new(2, 4)
	rise.Acceleration = Vector3.new(0, 1.5, 0)
	rise.SpreadAngle = Vector2.new(8, 8)
	rise.Parent = base
	local bottom = Instance.new("Attachment")
	bottom.Name = "BeamBottom"
	bottom.Parent = base
	local topAtt = Instance.new("Attachment")
	topAtt.Name = "BeamTop"
	topAtt.Position = Vector3.new(0, size.Y + 7, 0)
	topAtt.Parent = base
	for _, spec in { { "ShowcaseCone", 12, 4, 0.62 }, { "ShowcaseCore", 4.5, 1.2, 0.4 } } do
		local beam = Instance.new("Beam")
		beam.Name = spec[1] :: string
		beam.Attachment0 = bottom
		beam.Attachment1 = topAtt
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Width0 = spec[2] :: number
		beam.Width1 = spec[3] :: number
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Color = ColorSequence.new(tone.a, tone.b)
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, spec[4] :: number),
			NumberSequenceKeypoint.new(0.6, 0.88),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.Parent = base
	end
end

--- Preis-Dino auf dem Sockel. Wird neu gebaut, wenn der Preis wechselt (Start-Woche vorbei).
local function updateDinos()
	if DinoBuilder == nil or next(dinoSpots) == nil then
		return
	end
	local _, variant, special = currentPrize()
	local show = LeaderboardsConfig.weekly.showcase or {}
	local dinoId = if special then (show.launch or "TyrannosaurusRex") else (show.normal or "Triceratops")
	-- 20.12.2026: Bestenlisten-Dino (Kronarok) hat Vorrang, ohne Variante (kein Shiny), Hinweis statt Chance
	local headline = headlineDino()
	if headline then
		dinoId, variant = headline, "None"
	end
	local key = `{dinoId}|{variant}`
	for spot, entry in dinoSpots do
		if spot.Parent == nil then
			if entry.model then
				entry.model:Destroy()
			end
			dinoSpots[spot] = nil
			continue
		end
		if entry.key == key and entry.model and entry.model.Parent then
			continue
		end
		if entry.model then
			entry.model:Destroy()
			entry.model = nil
		end
		entry.key = key
		local ok, model = pcall(DinoBuilder.build, dinoId, {
			variant = variant, scale = 1, detail = "full", animated = false, anchored = true, nameplate = false,
		})
		if not ok or model == nil then
			warn(`[LobbyController] Preis-Dino {dinoId} nicht gebaut: {tostring(model)}`)
			continue
		end
		local size = (model :: Model):GetExtentsSize()
		local target = tonumber(show.height) or 11
		pcall(DinoBuilder.setScale, model, target / math.max(size.Y, 0.1))
		for _, item in (model :: Model):GetDescendants() do
			if item:IsA("BasePart") then
				item.CanCollide = false
				item.CanQuery = false
				item.CanTouch = false
			end
		end
		model.Name = "RewardDino"
		model:PivotTo(spot.CFrame * CFrame.Angles(0, -0.9, 0))
		stripHighlight(model :: Model)
		attachOdds(model, if headline then "Only for the weekly Top 3!" else oddsText(dinoId, variant, special))
		local okFx, fxErr = pcall(addShowcaseFx, model :: Model, spot, special)
		if not okFx then
			warn(`[LobbyController] Preis-Dino-Effekte: {fxErr}`)
		end
		model.Parent = spot.Parent
		entry.model = model
	end
end

local function startRewardSign()
	for _, inst in CollectionService:GetTagged("RewardSign") do
		if inst:IsA("BasePart") then
			buildSign(inst)
		end
	end
	CollectionService:GetInstanceAddedSignal("RewardSign"):Connect(function(inst: Instance)
		if inst:IsA("BasePart") then
			buildSign(inst)
			updateSigns()
		end
	end)
	local function addSpot(inst: Instance)
		if inst:IsA("BasePart") and dinoSpots[inst] == nil then
			dinoSpots[inst] = {}
		end
	end
	for _, inst in CollectionService:GetTagged("RewardDinoSpot") do
		addSpot(inst)
	end
	CollectionService:GetInstanceAddedSignal("RewardDinoSpot"):Connect(function(inst: Instance)
		addSpot(inst)
		task.defer(updateDinos)
	end)
	updateSigns()
	updateDinos()
	-- Countdown jede Sekunde, Preis-Wechsel (Wochenende) gleich mit
	task.spawn(function()
		while true do
			task.wait(1)
			updateSigns()
			updateDinos()
		end
	end)
	-- 16.12.2026: Dino dreht sich langsam ganz herum (nur in der Nähe der Kamera, höchstens SHOWCASE.spinHz pro Sekunde)
	-- 17.12.2026 (Wunsch des Nutzers: Performance ohne Qualitätsverlust): ausserhalb des Kamerabilds nicht drehen
	-- (Kugel-gegen-Sichtkegel-Test mit Zuschlag). Der Winkel hängt nur von der Zeit ab: im Bild stimmt er sofort.
	local function dinoOutOfView(camera: Camera, center: Vector3, radius: number): boolean
		local rel = camera.CFrame:PointToObjectSpace(center)
		local depth = -rel.Z
		if depth < -radius then
			return true
		end
		local view = camera.ViewportSize
		local tanV = math.tan(math.rad(camera.FieldOfView) / 2)
		local tanH = tanV * (if view.Y > 0 then view.X / view.Y else 1)
		return (math.abs(rel.X) - depth * tanH) / math.sqrt(1 + tanH * tanH) > radius
			or (math.abs(rel.Y) - depth * tanV) / math.sqrt(1 + tanV * tanV) > radius
	end
	local dinoRadius: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
	local function radiusOf(model: Model, spot: BasePart): number
		local r = dinoRadius[model]
		if r == nil then
			local cf, size = model:GetBoundingBox()
			r = (size.Magnitude / 2 + (cf.Position - spot.Position).Magnitude + 2) * 1.25
			dinoRadius[model] = r
		end
		return r :: number
	end
	local lastSpin = 0
	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		local t = os.clock()
		if camera == nil or t - lastSpin < 1 / SHOWCASE.spinHz then
			return
		end
		lastSpin = t
		for spot, entry in dinoSpots do
			local model = entry.model
			if model and model.Parent and (camera.CFrame.Position - spot.Position).Magnitude < SHOWCASE.spinDistance then
				if not dinoOutOfView(camera, spot.Position, radiusOf(model, spot)) then -- 17.12.2026
					model:PivotTo(spot.CFrame * CFrame.Angles(0, -0.9 + t * SHOWCASE.spinSpeed, 0))
				end
			end
		end
	end)
end

local function apply(payload: any)
	lastPayload = payload
	for _, binding in bindings do
		render(binding, payload)
	end
	for _, view in signs do
		view.family = nil -- Preis neu zeichnen (Start-Woche kann jetzt bekannt sein)
	end
	updateSigns()
	updateDinos()
end

--- Startet die Anzeige. `Net` = Shared.Net, `lobbyConfig` = Config/Lobby.luau.
function Boards.start(Net: any, lobbyConfig: any)
	config = lobbyConfig
	if LeaderboardsConfig and type(LeaderboardsConfig.weeklyReward) == "function" then
		task.spawn(startRewardSign)
	end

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
