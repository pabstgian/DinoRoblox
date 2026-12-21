--!strict
--[[
	ArenaDetail/Board – grosse Anzeigetafel über der Südtribüne, Bildschirm zeigt nach Norden (Arena, Glaswand, Lobby).

	Nur Modell und Platz für die Anzeige, KEINE Daten-Anbindung (Stufe B). Model "Scoreboard":
	  BoardLeg, BoardBeam, BoardBrace    Gestell hinter der Südtribüne
	  BoardHousing                       Gehäuse (MeshSlot "Scoreboard")
	  ArenaScreen                        Bildschirm mit SurfaceGui "ScreenGui" (Face Front):
	                                       Holder/Top/Left, Holder/Top/Vs, Holder/Top/Right, Holder/Status
	  BoardStrip, BoardCrown, BoardSide, BoardBack   Leuchtleisten, Krone mit Titel, Seitenflächen in Zeitalter-Farbe
	Attribute an ArenaScreen: ArenaScreen = true, ScreenSlot = "Main", ScreenMode = "Idle" ("Live", "Replay").
	Später schreibt der Kampf/die Wiederholung die Texte (Left, Right, Status) und setzt ScreenMode.
	Ausbau 19.12.2026 (Upscale, 13 Teile): BoardFrame (Rahmen um den Bildschirm), BoardCorner (Ecken), BoardGable
	(Schultern neben der Krone), BoardCrest (Leiste über dem Titel), BoardFin (Spitzen auf den Seitenflächen).
	Werte: Config/MapLook/Arena.luau board. Python-Nachbau (Stand vor dem Ausbau): detail_arena.py build_board.
]]

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local Util = require(script.Parent.Util)

local Board = {}

local V3 = Vector3.new
local WHITE = Color3.new(1, 1, 1)
local STROKE = Color3.fromRGB(20, 20, 31)

local function label(parent: Instance, name: string, text: string, color: Color3, font: Enum.Font, size: UDim2, order: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.LayoutOrder = order
	l.BackgroundTransparency = 1
	l.Size = size
	l.Text = text
	l.TextColor3 = color
	l.TextStrokeColor3 = STROKE
	l.TextStrokeTransparency = 0
	l.Font = font
	l.TextScaled = true
	l.TextWrapped = true
	l.Parent = parent
	return l
end

local function surface(part: BasePart, name: string, pixelsPerStud: number): (SurfaceGui, Frame)
	local gui = Instance.new("SurfaceGui")
	gui.Name = name
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud
	gui.LightInfluence = 0
	gui.ClipsDescendants = true
	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.Parent = gui
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.08, 0)
	padding.PaddingBottom = UDim.new(0.08, 0)
	padding.PaddingLeft = UDim.new(0.04, 0)
	padding.PaddingRight = UDim.new(0.04, 0)
	padding.Parent = holder
	gui.Parent = part
	return gui, holder
end

local function list(parent: Instance, direction: Enum.FillDirection)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = direction
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = parent
end

function Board.build(K: Util.Kit, ctx: Blocks.Ctx): BasePart
	local b = K.look.board
	local a, A = K.a, K.A
	local st = a.stands
	local g = K.ground
	local W, H, dep = b.width, b.height, b.depth
	local zb = A.inner.zMax + K.wt + st.southRows * st.rowDepth + b.behind
	local x0 = K.c.x
	local bot = b.bottom
	local leg = b.leg
	local zl = zb + dep + leg / 2
	local concrete = Util.tone(K.concrete, -0.1)

	local model = Instance.new("Model")
	model.Name = "Scoreboard"
	model:SetAttribute("MeshSlot", "Scoreboard")
	model.Parent = ctx.parent
	local c = Blocks.sub(ctx, model)

	-- Gestell
	for _, side in { -1, 1 } do
		Util.part(c, "BoardLeg", CFrame.new(x0 + side * b.legX, (g + bot + H / 2) / 2, zl), V3(leg, bot + H / 2 - g, leg), concrete, {
			material = K.mConc,
			shadow = true,
		})
	end
	Util.part(c, "BoardBeam", CFrame.new(x0, bot - 2, zl), V3(2 * b.legX + leg, 3, 3), concrete, { material = K.mConc })
	local hy0, hy1 = 30, bot - 3.5
	local span = 2 * b.legX
	local ang = math.atan2(hy1 - hy0, span)
	for _, side in { -1, 1 } do
		Util.part(
			c,
			"BoardBrace",
			CFrame.new(x0, (hy0 + hy1) / 2, zl) * CFrame.Angles(0, 0, side * ang),
			V3(math.sqrt(span * span + (hy1 - hy0) ^ 2), 1.2, 1.2),
			K.metal,
			{ material = "Metal" }
		)
	end

	-- Gehäuse und Bildschirm
	local yc = bot + H / 2
	Util.part(c, "BoardHousing", CFrame.new(x0, yc, zb + dep / 2), V3(W + 4, H + 4, dep), b.housing, {
		material = "Metal",
		mesh = "Scoreboard",
		shadow = true,
	})
	local inset = b.screenInset
	local screen = Util.part(c, "ArenaScreen", CFrame.new(x0, yc, zb - 0.2), V3(W - 2 * inset, H - 2 * inset, 0.4), b.background)
	screen:SetAttribute("ArenaScreen", true)
	screen:SetAttribute("ScreenSlot", "Main")
	screen:SetAttribute("ScreenMode", "Idle")
	local _, holder = surface(screen, "ScreenGui", b.pixelsPerStud)
	list(holder, Enum.FillDirection.Vertical)
	local top = Instance.new("Frame")
	top.Name = "Top"
	top.LayoutOrder = 1
	top.BackgroundTransparency = 1
	top.Size = UDim2.fromScale(1, 1.3 / 2.1)
	top.Parent = holder
	list(top, Enum.FillDirection.Horizontal)
	local big = Blocks.font("LuckiestGuy")
	label(top, "Left", b.left, WHITE, big, UDim2.fromScale(0.42, 1), 1)
	label(top, "Vs", b.vs, K.trim, big, UDim2.fromScale(0.16, 0.8), 2)
	label(top, "Right", b.right, WHITE, big, UDim2.fromScale(0.42, 1), 3)
	label(holder, "Status", b.modeText.Idle, K.trim, Blocks.font("FredokaOne"), UDim2.fromScale(1, 0.8 / 2.1), 2)

	-- Leuchtleisten, Krone, Seiten, Rückwand
	for _, yy in { bot - 2 + 0.4, bot + H + 2 - 0.4 } do
		Util.part(c, "BoardStrip", CFrame.new(x0, yy, zb - 0.3), V3(W + 4, 0.8, 0.6), K.trim, { material = "Neon" })
	end
	local crown = Util.part(c, "BoardCrown", CFrame.new(x0, bot + H + 2 + 3.5, zb + dep / 2), V3(44, 7, 2), K.banner, {
		mesh = "ScoreboardCrown",
	})
	local _, crownHolder = surface(crown, "TitleGui", b.pixelsPerStud)
	list(crownHolder, Enum.FillDirection.Vertical)
	label(crownHolder, "Title", b.title, WHITE, big, UDim2.fromScale(1, 1), 1)
	for _, side in { -1, 1 } do
		Util.part(c, "BoardSide", CFrame.new(x0 + side * (W / 2 + 2 + 2.5), yc, zb + dep / 2), V3(5, H * 0.7, dep + 1), K.banner, {
			shadow = true,
		})
	end
	-- Ausbau: Rahmen liegt auf dem Rand des Gehäuses, der Bildschirm (W - 2 * inset) bleibt frei
	local frameColor = Util.tone(K.banner, -0.12)
	for _, yy in { bot + 0.3, bot + H - 0.3 } do
		Util.part(c, "BoardFrame", CFrame.new(x0, yy, zb - 0.6), V3(W - 2, 2.6, 1.4), frameColor)
	end
	for _, side in { -1, 1 } do
		local fx = x0 + side * (W / 2 + 0.3)
		Util.part(c, "BoardFrame", CFrame.new(fx, yc, zb - 0.6), V3(2.8, H - 3, 1.2), frameColor)
		for _, yy in { bot + 0.4, bot + H - 0.4 } do
			Util.part(c, "BoardCorner", CFrame.new(fx, yy, zb - 0.8), V3(5, 5, 2.2), K.trim)
		end
		Util.part(c, "BoardGable", Util.fromAxes(V3(x0 + side * 27.5, bot + H + 2 + 3, zb + dep / 2), V3(0, 0, side), V3(0, 1, 0)), V3(1.8, 6, 11), Util.tone(K.banner, -0.2), {
			shape = "Wedge",
		})
		Util.part(c, "BoardFin", Util.fromAxes(V3(x0 + side * (W / 2 + 4.5), yc + H * 0.35 + 3.5, zb + dep / 2), V3(0, 0, side), V3(0, 1, 0)), V3(dep + 1, 7, 5), K.trim, {
			shape = "Wedge",
		})
	end
	Util.part(c, "BoardCrest", CFrame.new(x0, bot + H + 2 + 7.5, zb + dep / 2), V3(46, 1.2, 3), K.trim)
	Util.part(c, "BoardBack", CFrame.new(x0, yc, zb + dep + 0.2), V3(W, H, 0.4), Util.tone(K.banner, -0.2))
	return screen
end

return Board
