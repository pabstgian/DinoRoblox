--!strict
--[[
	BoardHall – die Halle mit den drei Bestenlisten-Tafeln (Siege, Sammlung, Level).

	Der Server baut nur das Gerüst: Tafel-Quader mit SurfaceGui, Titel, Kopfzeile, Platzhalter-Zeilen.
	Die Daten füllt jeder Client selbst (LobbyController/Boards.luau) aus dem Payload des
	LeaderboardService (Weg A in docs/systeme/Leaderboards.md). So braucht die Lobby keinen Server-Code,
	der Texte setzt, und es entsteht kein DataStore-Zugriff durch Clients.

	Namen im SurfaceGui (Vertrag mit dem Client):
	  BoardGui > Root > Title, Header, Row1..RowN (je Rank, Name, Value), Footer, Status
	Tafel-Teil: Tag "LobbyBoard", Attribut BoardId = "Wins" | "Collection" | "Level".
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = require(script.Parent.Build)

local Leaderboards = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Leaderboards") :: ModuleScript
) :: any

local BoardHall = {}

local V3 = Vector3.new
local NEON = Enum.Material.Neon

local function label(parent: Instance, name: string, text: string, size: UDim2, position: UDim2): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = position
	l.Text = text
	l.Font = Enum.Font.GothamBold
	l.TextSize = 24
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.Parent = parent
	return l
end

--- SurfaceGui-Gerüst einer Tafel.
local function buildBoardGui(part: BasePart, boardDef: any, bcfg: any, text: any)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "BoardGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = bcfg.pixelsPerStud
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.ClipsDescendants = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = bcfg.background
	root.BorderSizePixel = 0
	root.Parent = gui

	local accent: Color3 = bcfg.accent[boardDef.id] or Color3.fromRGB(240, 200, 80)

	local title = label(root, "Title", boardDef.displayName, UDim2.fromScale(1, 0.105), UDim2.fromScale(0, 0))
	title.BackgroundTransparency = 0
	title.BackgroundColor3 = accent
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextXAlignment = Enum.TextXAlignment.Center
	local titlePadding = Instance.new("UIPadding")
	titlePadding.PaddingTop = UDim.new(0.12, 0)
	titlePadding.PaddingBottom = UDim.new(0.12, 0)
	titlePadding.Parent = title

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundTransparency = 1
	header.Size = UDim2.fromScale(1, 0.045)
	header.Position = UDim2.fromScale(0, 0.105)
	header.Parent = root
	local muted: Color3 = bcfg.mutedColor
	local h1 = label(header, "Rank", "#", UDim2.fromScale(0.14, 1), UDim2.fromScale(0.03, 0))
	local h2 = label(header, "Name", "Spieler", UDim2.fromScale(0.5, 1), UDim2.fromScale(0.18, 0))
	local h3 = label(header, "Value", boardDef.unitLabel, UDim2.fromScale(0.28, 1), UDim2.fromScale(0.69, 0))
	for _, h in { h1, h2, h3 } do
		h.TextSize = 18
		h.TextColor3 = muted
	end
	h3.TextXAlignment = Enum.TextXAlignment.Right

	local rows: number = bcfg.rows
	local rowTop = 0.15
	local rowHeight = 0.77 / rows
	for i = 1, rows do
		local row = Instance.new("Frame")
		row.Name = "Row" .. tostring(i)
		row.BorderSizePixel = 0
		row.BackgroundColor3 = if i % 2 == 1 then bcfg.rowA else bcfg.rowB
		row.Size = UDim2.fromScale(1, rowHeight)
		row.Position = UDim2.fromScale(0, rowTop + (i - 1) * rowHeight)
		row.Parent = root
		local rank = label(row, "Rank", "-", UDim2.fromScale(0.14, 1), UDim2.fromScale(0.03, 0))
		local name = label(row, "Name", "", UDim2.fromScale(0.5, 1), UDim2.fromScale(0.18, 0))
		local value = label(row, "Value", "", UDim2.fromScale(0.28, 1), UDim2.fromScale(0.69, 0))
		rank.TextSize = 28
		rank.TextColor3 = muted
		rank.Font = Enum.Font.GothamBlack
		name.TextSize = 26
		name.TextColor3 = bcfg.textColor
		name.TextTruncate = Enum.TextTruncate.AtEnd
		value.TextSize = 26
		value.TextColor3 = bcfg.textColor
		value.TextXAlignment = Enum.TextXAlignment.Right
	end

	local footer = label(root, "Footer", text.boardsNote, UDim2.fromScale(1, 0.08), UDim2.fromScale(0, 0.92))
	footer.TextSize = 20
	footer.TextColor3 = muted
	footer.TextXAlignment = Enum.TextXAlignment.Center

	local status = label(root, "Status", text.boardsLoading, UDim2.fromScale(0.9, 0.77), UDim2.fromScale(0.05, 0.15))
	status.TextSize = 30
	status.TextWrapped = true
	status.TextColor3 = bcfg.textColor
	status.TextXAlignment = Enum.TextXAlignment.Center
	status.ZIndex = 5

	gui.Parent = part
end

function BoardHall.build(ctx: Build.Ctx, def: any, info: any, config: any, rng: Random): Vector3?
	local c = config.colors
	local b = config.boards
	local wallColor = Color3.fromRGB(46, 50, 66)

	-- Rebirth 07.12.2026: vierte Tafel "Rebirths". Halle wächst mit der Zahl der Tafeln (3 Tafeln = alte Breite 44).
	-- STUDIO-TEST: Mit 4 Tafeln ist die Halle 58 Studs breit (vorher 44). Prüfen, dass sie keine Nachbarzone
	-- (Lobby.luau, Zonen-Positionen) überdeckt; sonst Lobby.boards.spacing/size verkleinern.
	local wallWidth = math.max(44, b.spacing * #Leaderboards.order + 2)
	local half = wallWidth / 2

	Build.box(ctx, "Plinth", V3(0, 0, 0), V3(wallWidth + 2, 1.2, 12), c.stoneDark)
	Build.box(ctx, "Steps", V3(0, 0, -7.5), V3(wallWidth - 2, 0.6, 3), c.stone)
	Build.box(ctx, "Wall", V3(0, 1.2, 4.5), V3(wallWidth, 24, 2), wallColor)

	local boardBottom = 3.2
	local x0 = -b.spacing * (#Leaderboards.order - 1) / 2
	for i, boardId in Leaderboards.order do
		local boardDef = Leaderboards.byId[boardId]
		local x = x0 + (i - 1) * b.spacing
		local accent: Color3 = b.accent[boardId] or c.gold

		Build.box(ctx, "Frame", V3(x, boardBottom - 0.9, 3.25), V3(b.size.X + 1.8, b.size.Y + 1.8, 0.5), accent, nil, { shadow = false })
		local board = Build.box(ctx, "Board_" .. boardId, V3(x, boardBottom, 2.8), V3(b.size.X, b.size.Y, 0.4), b.background, nil, { shadow = false })
		board:SetAttribute("BoardId", boardId)
		buildBoardGui(board, boardDef, b, config.text)
		CollectionService:AddTag(board, "LobbyBoard")

		-- kleiner Pokal vor jeder Tafel
		Build.box(ctx, "TrophyBase", V3(x, 1.2, -3), V3(2, 0.6, 2), c.gold, nil, { shadow = false })
		Build.box(ctx, "TrophyStem", V3(x, 1.8, -3), V3(0.7, 1.6, 0.7), c.gold, nil, { shadow = false })
		Build.box(ctx, "TrophyCup", V3(x, 3.4, -3), V3(2, 1.4, 2), c.gold, nil, { shadow = false, reflectance = 0.2 })
	end

	-- Seitenpfeiler mit leuchtender Kappe
	for _, side in { -1, 1 } do
		Build.box(ctx, "Pillar", V3((half + 1.5) * side, 1.2, 3.5), V3(3, 26, 3), c.stoneDark)
		local cap = Build.box(ctx, "PillarCap", V3((half + 1.5) * side, 27.2, 3.5), V3(3.6, 1, 3.6), c.gold, NEON, { collide = false, shadow = false })
		Build.light(cap, c.gold, 24, 1)
	end

	-- Titelschild über den Tafeln
	Build.sign(ctx, "Sign", V3(0, 21.5, 3), V3(26, 3.4, 0.5), Color3.fromRGB(26, 28, 40), {
		{ text = info.name, color = c.gold, weight = 2 },
		{ text = info.sub, color = Color3.fromRGB(235, 235, 240), weight = 1, font = Enum.Font.GothamBold },
	}, { pixelsPerStud = 30 })
	return nil
end

return BoardHall
