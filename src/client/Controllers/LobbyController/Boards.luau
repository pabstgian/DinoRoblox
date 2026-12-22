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

type RowLabels = { band: Frame, rank: TextLabel, name: TextLabel, value: TextLabel, avatar: ImageLabel?, medal: UIGradient?, rim: UIStroke? }

type Binding = {
	part: BasePart,
	id: string,
	rows: { RowLabels },
	footer: TextLabel,
	status: TextLabel,
	header: Frame,
	footplate: Frame,
	emblem: ImageLabel,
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

-- This is the in-world sign, not the leaderboard menu. Keep its dark inset
-- independent of the menu panel color and reuse the game's art and title paints.
local Icons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiIcons") :: ModuleScript).assetIds
local PLATES = {
	Playtime = { family = { top = Color3.fromRGB(255, 124, 206), bottom = Color3.fromRGB(214, 48, 146) }, icon = "timer" },
	Coins = { family = Style.families.green, icon = "coinStack" },
	Rank1v1 = { family = Style.families.amber, icon = "battle" },
	RarestDino = { family = Style.families.purple, icon = "diamond" },
} :: { [string]: { family: {top: Color3, bottom: Color3}, icon: string } }
local INK = Style.colors.outline
local IVORY = Color3.fromRGB(255, 246, 220)
local HONEY = Color3.fromRGB(255, 221, 127)
local PANEL = Color3.fromRGB(40, 29, 34)
local BANDS = { Color3.fromRGB(72, 53, 52), Color3.fromRGB(61, 44, 45) }
local PERSONAL = Color3.fromRGB(35, 102, 81)
local GOLD = Style.colors.coins
--- 21.12.2026 (Wunsch des Nutzers): Platz 1 bis 3 als volle Bänder in Gold, Silber und Bronze.
local MEDALS = {
	{ top = Color3.fromRGB(255, 226, 96), bottom = Color3.fromRGB(240, 156, 22), numeral = Color3.fromRGB(255, 225, 85) },
	{ top = Color3.fromRGB(226, 238, 252), bottom = Color3.fromRGB(134, 160, 200), numeral = Color3.fromRGB(231, 241, 255) },
	{ top = Color3.fromRGB(252, 172, 104), bottom = Color3.fromRGB(196, 96, 44), numeral = Color3.fromRGB(255, 166, 91) },
}
local VALUE_COLORS = {
	Playtime = Color3.fromRGB(255, 158, 226),
	Coins = Color3.fromRGB(126, 240, 120),
} :: { [string]: Color3 }
local MINE_RIM = Color3.fromRGB(120, 255, 170)

local function render(binding: Binding, payload: any)
	local text, id = config.text, binding.id
	local pending = type(payload) ~= "table" or payload.ready == false
	local offline = type(payload) == "table" and payload.enabled == false
	local board = if not pending and not offline and type(payload.boards) == "table" then payload.boards[id] else nil
	local entries: {any} = if type(board) == "table" and type(board.entries) == "table" then board.entries else {}
	local unit = if type(board) == "table" and type(board.unitLabel) == "string" then board.unitLabel else ""
	local myId = Players.LocalPlayer.UserId
	local hasScores = #entries > 0
	binding.status.Visible = not hasScores
	if not hasScores then
		binding.status.Text = if offline then text.boardsOff elseif pending then text.boardsLoading else text.boardsEmpty
		binding.emblem.Image = if offline then Icons.lock elseif pending then Icons.timer else Icons.leaderboards
	end

	for i, row in binding.rows do
		local entry = entries[i]
		row.band.Visible = type(entry) == "table"
		if row.band.Visible then
			local rank = if type(entry.rank) == "number" then entry.rank else i
			local medal = MEDALS[rank]
			local mine = entry.userId == myId
			local base = BANDS[1 + (i - 1) % 2]
			row.band.BackgroundColor3 = if medal then Style.colors.white elseif mine then PERSONAL else base
			if row.medal then
				row.medal.Enabled = medal ~= nil
				if medal then
					row.medal.Color = ColorSequence.new(medal.top, medal.bottom)
				end
			end
			if row.rim then
				row.rim.Enabled = medal ~= nil or mine
				row.rim.Color = if mine then MINE_RIM else INK
			end
			if row.avatar then
				local userId = tonumber(entry.userId) or 0
				row.avatar.Image = if userId > 0 then `rbxthumb://type=AvatarHeadShot&id={userId}&w=48&h=48` else ""
			end
			row.rank.Text = tostring(rank)
			row.rank.TextColor3 = if medal then medal.numeral else IVORY
			row.name.Text = if type(entry.name) == "string" then entry.name else "?"
			row.name.TextColor3 = if medal then Style.colors.white elseif mine then config.boards.selfColor else IVORY
			local display = valueText(id, entry.value, entry.display, unit, false)
			-- Keep the two halves of the original long score together: odds above
			-- variant, or tier above points. Never split a word or drop digits.
			if id == "RarestDino" or id == "Rank1v1" then
				display = display:gsub(" · ", "\n", 1)
			end
			row.value.Text = display
			row.value.TextColor3 = if mine or medal then Style.colors.white else VALUE_COLORS[id] or GOLD
		else
			row.rank.Text, row.name.Text, row.value.Text = "", "", ""
		end
	end

	binding.footplate.Visible = not pending and not offline
	if pending or offline then
		binding.footer.Text = ""
		return
	end
	local me = if type(payload.me) == "table" then payload.me[id] else nil
	if type(me) == "table" and type(me.value) == "number" and me.value > 0 then
		local mine = valueText(id, me.value, me.display, unit, true)
		binding.footer.Text = if type(me.rank) == "number" then string.format(text.boardsYouRank, me.rank, mine)
			else string.format(text.boardsYou, mine)
		binding.footer.TextColor3 = HONEY
	else
		binding.footer.Text = text.boardsNote
		binding.footer.TextColor3 = IVORY
	end
end

local function decorate(root: Frame, title: TextLabel, header: Frame, id: string, rows: {RowLabels}, footer: TextLabel, status: TextLabel): (Frame, ImageLabel)
	-- The same five faces can stream back in after a teleport. Reuse every
	-- decorative object and update only data, visibility and colors on refresh.
	local existing = root:FindFirstChild("Footplate")
	if existing and existing:IsA("Frame") then
		return existing, status:FindFirstChild("Emblem") :: ImageLabel
	end
	local plate = PLATES[id] or { family = Style.families.collect, icon = "leaderboards" }
	local function shade(box: Frame, top: Color3, bottom: Color3)
		box.BackgroundColor3 = Style.colors.white
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new(top, bottom)
		g.Rotation = 90
		g.Parent = box
	end
	local function slab(parent: GuiObject, name: string, x: number, y: number, w: number, h: number, color: Color3): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.Size = UDim2.fromScale(w, h)
		f.Position = UDim2.fromScale(x, y)
		f.BorderSizePixel = 0
		f.BackgroundColor3 = color
		f.Parent = parent
		return f
	end
	local function style(label: TextLabel, cap: number, outline: number)
		label.Font = Style.fonts.text
		label.TextColor3 = IVORY
		-- TextWrapped = false disables TextScaled in Studio. Constrain line height at the cell instead.
		label.TextScaled = true
		label.TextStrokeTransparency = 1
		label.BackgroundTransparency = 1
		label.ZIndex = 4
		local limit = label:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint")
		limit.MinTextSize = 8
		limit.MaxTextSize = cap
		limit.Parent = label
		local stroke = Instance.new("UIStroke")
		stroke.Color = INK
		stroke.Thickness = outline
		stroke.Parent = label
	end

	-- Carved recess and a small polished lip under the enamel title.
	shade(root, Color3.fromRGB(61, 39, 34), PANEL)
	local bar = slab(root, "Enamel", 0, 0, 1, .15, INK)
	shade(bar, plate.family.top, plate.family.bottom)
	slab(bar, "Glint", 0, 0, 1, .052, Style.colors.white).BackgroundTransparency = .47
	slab(bar, "Lip", 0, .928, 1, .072, Style.lipColor(plate.family))
	local mount = slab(bar, "IconWell", .029, .08, .17, .78, INK)
	mount.BackgroundTransparency = .31
	local curve = Instance.new("UICorner")
	curve.CornerRadius = UDim.new(.5, 0)
	curve.Parent = mount
	local edge = Instance.new("UIStroke")
	edge.Color = Style.colors.white
	edge.Transparency = .53
	edge.Thickness = 2
	edge.Parent = mount
	local icon = Instance.new("ImageLabel")
	icon.Name = "Category"
	icon.Image = Icons[plate.icon]
	icon.BackgroundTransparency = 1
	icon.Position = UDim2.fromScale(.046, .14)
	icon.Size = UDim2.fromScale(.136, .65)
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Rotation = -8
	icon.ZIndex = 3
	icon.Parent = bar
	title.Position = UDim2.fromScale(.222, .01)
	title.Size = UDim2.fromScale(.754, .084)
	style(title, 60, 5)
	title.TextColor3 = Style.colors.white
	title.TextXAlignment = Enum.TextXAlignment.Center
	-- 21.12.2026: kurze Zeile unter dem Titel, z. B. "Total time played"
	local def = if LeaderboardsConfig and type(LeaderboardsConfig.get) == "function" then LeaderboardsConfig.get(id) else nil
	local subtitle = Instance.new("TextLabel")
	subtitle.Name = "Subtitle"
	subtitle.Text = if type(def) == "table" and type(def.subtitle) == "string" then def.subtitle else ""
	subtitle.Position = UDim2.fromScale(.222, .096)
	subtitle.Size = UDim2.fromScale(.754, .036)
	subtitle.Parent = root
	style(subtitle, 27, 2.2)
	subtitle.TextColor3 = Style.colors.white

	-- Header and data cells share identical gutters, even on the two boards
	-- carrying compound values. Keep long player handles on a single line.
	local wide = id == "RarestDino" or id == "Rank1v1"
	local right = if wide then .56 elseif id == "Coins" then .62 else .69
	local function columns(rank: TextLabel, player: TextLabel, value: TextLabel)
		local y = .525
		rank.Position, rank.Size = UDim2.fromScale(.014, y - .4), UDim2.fromScale(.088, .8)
		rank.TextXAlignment = Enum.TextXAlignment.Center
		player.Position, player.Size = UDim2.fromScale(.218, y - .4), UDim2.fromScale(right - .234, .8)
		player.TextXAlignment = Enum.TextXAlignment.Left
		local height = if wide then .94 else .8
		value.Position, value.Size = UDim2.fromScale(right, y - height / 2), UDim2.fromScale(.974 - right, height)
		value.TextXAlignment = Enum.TextXAlignment.Right
	end
	header.Visible = false -- 21.12.2026: Spalten-Titel weg, der Platz gehört den Zeilen
	local rank = header:FindFirstChild("Rank") :: TextLabel
	local player = header:FindFirstChild("Name") :: TextLabel
	local value = header:FindFirstChild("Value") :: TextLabel
	columns(rank, player, value)
	for _, label in { rank, player, value } do
		style(label, 27, 2)
		label.TextColor3 = HONEY
	end
	local pitch = .745 / #rows
	for i, row in rows do
		local band = row.band
		band.BackgroundTransparency = 0
		band.Position = UDim2.fromScale(.018, .162 + (i - 1) * pitch)
		band.Size = UDim2.fromScale(.964, pitch - .007)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(.175, 0)
		corner.Parent = band
		columns(row.rank, row.name, row.value)
		local medal = Instance.new("UIGradient")
		medal.Name = "Medal"
		medal.Rotation = 90
		medal.Enabled = false
		medal.Parent = band
		local bandRim = Instance.new("UIStroke")
		bandRim.Name = "Rim"
		bandRim.Thickness = 2.5
		bandRim.Color = INK
		bandRim.Enabled = false
		bandRim.Parent = band
		local avatar = Instance.new("ImageLabel")
		avatar.Name = "Avatar"
		avatar.AnchorPoint = Vector2.new(0, .5)
		avatar.Position = UDim2.fromScale(.118, .5)
		avatar.Size = UDim2.fromScale(.084, .86)
		avatar.BackgroundColor3 = PANEL
		avatar.BackgroundTransparency = .35
		avatar.ScaleType = Enum.ScaleType.Fit
		avatar.ZIndex = 3
		avatar.Parent = band
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(.5, 0)
		round.Parent = avatar
		style(row.rank, 34, 2.9)
		style(row.name, 34, 2.45)
		style(row.value, 34, if wide then 1.8 else 2.45)
		row.name.TextTruncate = Enum.TextTruncate.AtEnd
		row.name.AutoLocalize = false
	end

	status.Size = UDim2.fromScale(.84, .16)
	status.Position = UDim2.fromScale(.08, .565)
	style(status, 36, 2.7)
	local emblem = Instance.new("ImageLabel")
	emblem.Name = "Emblem"
	emblem.BackgroundTransparency = 1
	emblem.Size = UDim2.fromScale(.4, 1.28)
	emblem.Position = UDim2.fromScale(.3, -1.41)
	emblem.ScaleType = Enum.ScaleType.Fit
	emblem.Parent = status
	local strip = slab(root, "Footplate", 0, .914, 1, .086, INK)
	shade(strip, Color3.fromRGB(105, 67, 41), Color3.fromRGB(67, 40, 31))
	slab(strip, "GoldEdge", 0, 0, 1, .061, Color3.fromRGB(219, 159, 77))
	footer.Position, footer.Size = UDim2.fromScale(.038, .923), UDim2.fromScale(.924, .068)
	style(footer, 28, 2.1)
	return strip, emblem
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
		if not root or not root:IsA("Frame") then
			return
		end
		local rows: { RowLabels } = {}
		for i = 1, config.boards.rows do
			local row = root:WaitForChild("Row" .. tostring(i), 10)
			local rank = if row then row:FindFirstChild("Rank") else nil
			local name = if row then row:FindFirstChild("Name") else nil
			local value = if row then row:FindFirstChild("Value") else nil
			if not (row and row:IsA("Frame") and rank and name and value and rank:IsA("TextLabel") and name:IsA("TextLabel") and value:IsA("TextLabel")) then
				return
			end
			rows[i] = { band = row, rank = rank, name = name, value = value }
		end
		local footer = root:FindFirstChild("Footer")
		local status = root:FindFirstChild("Status")
		if not (footer and status and footer:IsA("TextLabel") and status:IsA("TextLabel")) then
			return
		end
		if bindings[part] or part.Parent == nil then
			return
		end
		local title = root:FindFirstChild("Title")
		local header = root:FindFirstChild("Header")
		if not (title and title:IsA("TextLabel") and header and header:IsA("Frame")) then
			return
		end
		local strip, emblem = decorate(root, title, header, id, rows, footer, status)
		for _, row in rows do
			row.avatar = row.band:FindFirstChild("Avatar") :: ImageLabel?
			row.medal = row.band:FindFirstChild("Medal") :: UIGradient?
			row.rim = row.band:FindFirstChild("Rim") :: UIStroke?
		end
		local binding: Binding = {
			part = part, id = id, rows = rows, footer = footer, status = status,
			header = header, footplate = strip, emblem = emblem,
		}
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
type SignView = { part: BasePart, family: string?, header: TextLabel, prize: TextLabel,
	timer: TextLabel }
local signs: { [BasePart]: SignView } = {}
local dinoSpots: { [BasePart]: { model: Model?, key: string?, alive: boolean? } } = {}
local Animations: any = nil
local DinoBuilder: any = nil
local RarityConfig: any = nil
local VariantConfig: any = nil
do
	local okB, builder = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("DinoBuilder") :: ModuleScript)
	end)
	DinoBuilder = if okB then builder else nil
	local okA, anim = pcall(function()
		return require(ReplicatedStorage.Shared:WaitForChild("Animations") :: ModuleScript)
	end)
	Animations = if okA then anim else nil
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
		return string.format("%dd %02dh %02dm", d, h, m)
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

-- 21.12.2026 (vom Nutzer gewählt: Version 1 "Nacht + Gold"): Nachthimmel mit goldenem Rahmen, Sternen und Titel-Band.
-- Alles Frames mit Verläufen, keine Bilder. Den 3D-Rahmen aus Holz baut der Server (LobbyDetail/Stations.rewardSign).
local NIGHT = {
	top = Color3.fromRGB(38, 30, 110),
	mid = Color3.fromRGB(78, 40, 150),
	bottom = Color3.fromRGB(24, 18, 72),
	edge = Color3.fromRGB(18, 12, 48),
	gold = Color3.fromRGB(255, 196, 60),
	bandTop = Color3.fromRGB(255, 222, 92),
	bandBottom = Color3.fromRGB(255, 164, 30),
	prizeTop = Color3.fromRGB(255, 244, 150),
	prizeBottom = Color3.fromRGB(255, 196, 50),
	boxTop = Color3.fromRGB(28, 20, 82),
	boxBottom = Color3.fromRGB(16, 12, 52),
	caption = Color3.fromRGB(255, 216, 120),
	stars = { Color3.fromRGB(255, 220, 130), Color3.fromRGB(200, 210, 255) },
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

local function edged(frame: GuiObject, thickness: number, color: Color3)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness
	stroke.Color = color
	stroke.Parent = frame
end

--- Rand innerhalb einer Fläche (durchsichtiger Rahmen mit Kontur).
local function innerBorder(parent: GuiObject, insetPx: number, radius: number, thickness: number, z: number)
	local frame = guiFrame(parent, "Border", UDim2.fromScale(0.5, 0.5), UDim2.new(1, -2 * insetPx, 1, -2 * insetPx), Color3.new(1, 1, 1), z)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	rounded(frame, UDim.new(0, radius))
	edged(frame, thickness, NIGHT.gold)
end

--- Heller Glanz auf der oberen Hälfte.
local function gloss(parent: GuiObject, pos: UDim2, size: UDim2, radius: number, from: number, to: number, z: number)
	local shine = guiFrame(parent, "Gloss", pos, size, Color3.new(1, 1, 1), z)
	rounded(shine, UDim.new(0, radius))
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Transparency = NumberSequence.new(from, to)
	g.Parent = shine
end

local function buildSign(part: BasePart)
	if signs[part] then
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "RewardGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.05
	gui.MaxDistance = 260
	gui.ClipsDescendants = false

	-- Nachthimmel
	local panel = guiFrame(gui, "Panel", UDim2.fromScale(0.5, 0.5), UDim2.new(1, -10, 1, -10), Color3.new(1, 1, 1), 1)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	rounded(panel, UDim.new(0, 28))
	edged(panel, 6, NIGHT.edge)
	local sky = Instance.new("UIGradient")
	sky.Rotation = 90
	sky.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, NIGHT.top),
		ColorSequenceKeypoint.new(0.5, NIGHT.mid),
		ColorSequenceKeypoint.new(1, NIGHT.bottom),
	})
	sky.Parent = panel
	-- schräge helle Streifen: ein Rahmen, ein Verlauf mit harten Stufen
	local rays = guiFrame(panel, "Rays", UDim2.new(), UDim2.fromScale(1, 1), Color3.new(1, 1, 1), 1)
	rounded(rays, UDim.new(0, 28))
	local steps = {}
	local count = 9
	for i = 0, count - 1 do
		local value = if i % 2 == 1 then 0.95 else 1
		table.insert(steps, NumberSequenceKeypoint.new(if i == 0 then 0 else i / count + 0.001, value))
		table.insert(steps, NumberSequenceKeypoint.new((i + 1) / count, value))
	end
	local rayGradient = Instance.new("UIGradient")
	rayGradient.Rotation = 28
	rayGradient.Transparency = NumberSequence.new(steps)
	rayGradient.Parent = rays
	innerBorder(panel, 13, 20, 7, 3)
	gloss(panel, UDim2.fromOffset(24, 22), UDim2.new(1, -48, 0.3, 0), 16, 0.78, 1, 2)
	local random = Random.new(12)
	for _ = 1, 38 do
		local px = random:NextInteger(4, 11)
		local star = guiFrame(panel, "Star", UDim2.fromScale(random:NextNumber(0.03, 0.97), random:NextNumber(0.07, 0.93)), UDim2.fromOffset(px, px), NIGHT.stars[random:NextInteger(1, 2)], 2)
		star.Rotation = 45
		star.BackgroundTransparency = random:NextNumber(0.1, 0.55)
	end

	-- Titel-Band
	local band = guiFrame(panel, "Banner", UDim2.fromScale(0.5, 0.055), UDim2.fromScale(0.5, 0.27), Color3.new(1, 1, 1), 5)
	band.AnchorPoint = Vector2.new(0.5, 0)
	gradientOf(band, NIGHT.bandTop, NIGHT.bandBottom)
	rounded(band, UDim.new(0, 30))
	edged(band, 7, NIGHT.edge)
	gloss(band, UDim2.new(0, 14, 0, 9), UDim2.new(1, -28, 0.36, 0), 18, 0.5, 0.9, 6)
	local function text(parent: Instance, name: string, value: string, pos: UDim2, size: UDim2, color: Color3, stroke: number, maxSize: number, z: number): TextLabel
		local label = signLabel(parent, name, value, pos, size, color, stroke, maxSize)
		label.ZIndex = z
		label.Font = Enum.Font.LuckiestGuy
		local outline = label:FindFirstChildOfClass("UIStroke")
		if outline then
			outline.Color = NIGHT.edge
		end
		return label
	end
	local WHITE = Color3.new(1, 1, 1)
	local header = text(band, "Title", "", UDim2.fromScale(0.06, 0.09), UDim2.fromScale(0.88, 0.82), WHITE, 8, 92, 8)

	-- links der Preis, rechts der Countdown
	text(panel, "Top", "TOP 3 WIN A", UDim2.fromScale(0.04, 0.41), UDim2.fromScale(0.59, 0.2), WHITE, 7, 72, 7)
	local prize = text(panel, "Prize", "", UDim2.fromScale(0.035, 0.61), UDim2.fromScale(0.6, 0.36), WHITE, 7, 140, 7)
	local prizeGradient = Instance.new("UIGradient")
	prizeGradient.Rotation = 90
	prizeGradient.Color = ColorSequence.new(NIGHT.prizeTop, NIGHT.prizeBottom)
	prizeGradient.Parent = prize
	local clock = guiFrame(panel, "Countdown", UDim2.fromScale(0.965, 0.65), UDim2.fromScale(0.31, 0.52), WHITE, 6)
	clock.AnchorPoint = Vector2.new(1, 0.5)
	gradientOf(clock, NIGHT.boxTop, NIGHT.boxBottom)
	rounded(clock, UDim.new(0, 30))
	edged(clock, 7, NIGHT.edge)
	innerBorder(clock, 10, 22, 4, 7)
	text(clock, "Caption", "ENDS IN", UDim2.fromScale(0.1, 0.14), UDim2.fromScale(0.8, 0.3), NIGHT.caption, 4, 58, 9)
	local timer = text(clock, "Time", "", UDim2.fromScale(0.07, 0.44), UDim2.fromScale(0.86, 0.48), WHITE, 6, 96, 9)

	gui.Parent = part
	signs[part] = { part = part, family = nil, header = header, prize = prize, timer = timer }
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
			view.header.Text = if special then "LAUNCH WEEK" else "WEEKLY PRIZE"
			local _, headline = headlineDino()
			view.prize.Text = headline or string.upper(`{variantText} {rarityText}-Dino!`)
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
	-- 22.12.2026 (Wunsch des Nutzers: "lebende Animationen"): ruhiges Atmen, Schwanz schwingt nach, Kopf schaut leicht.
	-- Werte für Animations "Idle" (Animations/Profiles), nur für diesen Dino.
	idle = {
		breathe = 0.04, plantFeet = true, shift = 0.4, idleTempo = 1.25,
		tailWagIdle = 0.2, tailLag = 0.9, tailBreath = 0.08,
		look = 0.16, neckIdle = 0.045, jawIdle = 0.06, armIdle = 0.06,
	},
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
		entry.alive = nil
		entry.key = key
		local ok, model = pcall(DinoBuilder.build, dinoId, {
			variant = variant, scale = 1, detail = "full", animated = Animations ~= nil, anchored = true, nameplate = false, aura = false,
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
			local near = model ~= nil and model.Parent ~= nil and (camera.CFrame.Position - spot.Position).Magnitude < SHOWCASE.spinDistance
			-- 22.12.2026: lebt nur in der Nähe; ausserhalb des Bildes und am Handy spart Animations selbst
			if model and Animations and near ~= (entry.alive == true) then
				entry.alive = near
				if near then
					pcall(Animations.play, model, "Idle", { profile = SHOWCASE.idle, fadeIn = 0.8 })
					pcall(Animations.setUpdateInterval, model, 1 / SHOWCASE.spinHz)
				else
					pcall(Animations.stop, model)
				end
			end
			if model and near then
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
