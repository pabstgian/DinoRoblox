--!strict
--[[
	Plate – die zwei Tafeln des Weihnachts-Bosses (21.12.2026): grosse Ansage oben Mitte mit Countdown und JOIN-Knopf,
	kleine Tafel für Kampf, Ei-Öffnen und Angemeldete. Nur Aufbau und Setzen, den Ablauf macht ChristmasBossController.
]]
local Theme: any = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Theme") :: ModuleScript)

local Plate = {}
Plate.W, Plate.H = 590, 116
Plate.MINI_W, Plate.MINI_H = 300, 60

local C = Theme.colors
local gold, green = Theme.families.amber, Theme.buttons.confirm
local red = { top = Color3.fromHex("FF5A5F"), bottom = Color3.fromHex("B8141F") }
local night = Color3.fromHex("5A0E1C")
local frost = Color3.fromHex("D9F4FF")
local Z = 5

local function new(class: string, props: { [string]: any }, parent: Instance): any
	local item: any = Instance.new(class)
	for key, value in props do
		item[key] = value
	end
	item.Parent = parent
	return item
end

local function box(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3?, radius: number?, z: number?): Frame
	local frame = new("Frame", {
		Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BorderSizePixel = 0,
		BackgroundColor3 = color or C.white, BackgroundTransparency = if color then 0 else 1, ZIndex = z or 2,
	}, parent)
	if radius then
		new("UICorner", { CornerRadius = UDim.new(0, radius) }, frame)
	end
	return frame
end

local function outline(parent: Instance, width: number, color: Color3?): UIStroke
	return new("UIStroke", { Color = color or C.outline, Thickness = width, LineJoinMode = Enum.LineJoinMode.Round,
		ApplyStrokeMode = if parent:IsA("TextLabel") then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border }, parent)
end

local function gradient(parent: Instance, pair: any, rotation: number?): UIGradient
	return new("UIGradient", { Rotation = rotation or 90, Color = ColorSequence.new(pair.top, pair.bottom) }, parent)
end

local function label(parent: Instance, name: string, x: number, y: number, w: number, h: number, size: number, center: boolean?): TextLabel
	local text = new("TextLabel", {
		Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1,
		Font = Theme.fonts.title, TextColor3 = C.white, TextScaled = true, Text = "", AutoLocalize = false,
		TextXAlignment = if center then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left, ZIndex = Z,
	}, parent)
	outline(text, math.clamp(size * 0.09, 1.6, 3.4))
	new("UITextSizeConstraint", { MaxTextSize = size }, text)
	return text
end

-- Tafel: dunkles Rot, Goldrand, Schneekante oben mit Eiszapfen
local function base(gui: Instance, name: string, w: number, h: number, radius: number, icicles: number): (Frame, UIScale)
	local frame = box(gui, name, 0, 0, w, h, C.white, radius, 1)
	frame.Visible = false
	outline(frame, 3.5)
	gradient(frame, { top = red.top, bottom = night }, 78)
	local rim = box(frame, "Rim", 2, 2, w - 4, h - 4, nil, radius - 2, 3)
	gradient(outline(rim, 2.5, C.white), gold)
	if Theme.studs.enabled then
		local studs = new("ImageLabel", {
			Name = "Studs", BackgroundTransparency = 1, Image = Theme.studs.image, ImageTransparency = 0.86,
			ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(Theme.studs.tile, Theme.studs.tile),
			Size = UDim2.fromScale(1, 1), ZIndex = 2,
		}, frame)
		new("UICorner", { CornerRadius = UDim.new(0, radius) }, studs)
	end
	-- Schnee liegt unten auf der Kante, Zapfen hängen darunter
	local snow = box(frame, "Snow", 14, h - 5, w - 28, 9, C.white, 5, 6)
	outline(snow, 2)
	for i = 1, icicles do
		local size = 9 + (i * 5) % 8
		local tip = box(frame, "Icicle", 14 + (i - 0.5) * (w - 28) / icicles - 3, h + 3, 6, size, frost, 3, 5)
		outline(tip, 1.5)
	end
	return frame, new("UIScale", {}, frame)
end

local function badge(parent: Instance, d: number): Frame
	local ring = box(parent, "Santa", 0, 0, d, d, C.white, math.floor(d / 2), 6)
	gradient(ring, gold)
	outline(ring, 3)
	local inner = box(ring, "Face", 5, 5, d - 10, d - 10, C.white, math.floor(d / 2), 6)
	gradient(inner, { top = frost, bottom = Theme.families.blue.top })
	new("TextLabel", { Name = "Rex", BackgroundTransparency = 1, Size = UDim2.fromScale(0.74, 0.74), Position = UDim2.fromScale(0.13, 0.25),
		Text = "🦖", TextScaled = true, Font = Enum.Font.GothamBold, TextColor3 = C.white, ZIndex = 7 }, ring)
	new("TextLabel", { Name = "Hat", BackgroundTransparency = 1, Size = UDim2.fromScale(0.62, 0.62), Position = UDim2.fromScale(0.4, -0.2),
		Text = "🎅", TextScaled = true, Font = Enum.Font.GothamBold, TextColor3 = C.white, Rotation = 14, ZIndex = 8 }, ring)
	return ring
end

local function meter(parent: Instance, x: number, y: number, w: number, h: number): Frame
	local track = box(parent, "Bar", x, y, w, h, C.dim, math.floor(h / 2), 4)
	outline(track, 1.5)
	local fill = box(track, "Fill", 0, 0, w, h, C.white, math.floor(h / 2), 5)
	fill.Size = UDim2.fromScale(1, 1)
	gradient(fill, gold, 0)
	return fill
end

local function button(parent: Instance, name: string, x: number, y: number, w: number, h: number, text: string, size: number, pair: any): any
	local node: TextButton = new("TextButton", {
		Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Text = "", BackgroundColor3 = C.white,
		BorderSizePixel = 0, AutoButtonColor = true, ZIndex = 7,
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 13) }, node)
	outline(node, 3)
	gradient(node, pair)
	local shine = box(node, "Shine", 6, 4, w - 12, math.floor(h * 0.3), C.white, 6, 7)
	shine.BackgroundTransparency = 0.72
	local title = label(node, "Title", 5, 3, w - 10, h - 6, size, true)
	title.ZIndex = 8
	title.Text = text
	return node
end

function Plate.build(gui: Instance): any
	local W, H, MW, MH = Plate.W, Plate.H, Plate.MINI_W, Plate.MINI_H
	local frame, scale = base(gui, "Panel", W, H, 22, 13)
	frame.AnchorPoint = Vector2.new(0.5, 0)
	local face = badge(frame, 92)
	face.Position = UDim2.fromOffset(-20, 10)
	local title = label(frame, "Title", 84, 9, 330, 40, 36)
	gradient(title, { top = Color3.fromHex("FFFCC0"), bottom = gold.top })
	local sub = label(frame, "Sub", 85, 50, 330, 24, 20)
	local fill = meter(frame, 85, 84, 326, 13)
	local join = button(frame, "Join", W - 162, 16, 146, 62, "JOIN!", 36, green)
	local pulse = new("UIScale", {}, join)
	local info = label(frame, "Info", W - 166, 82, 154, 22, 17, true)
	local close = button(frame, "Close", W - 20, -14, 36, 36, "X", 21, Theme.buttons.deny)

	local mini, miniScale = base(gui, "Compact", MW, MH, 16, 7)
	local miniFace = badge(mini, 52)
	miniFace.Position = UDim2.fromOffset(-14, 3)
	local miniTitle = label(mini, "Title", 44, 5, 166, 24, 20)
	local miniTime = label(mini, "Time", MW - 88, 5, 78, 24, 23, true)
	miniTime.TextColor3 = gold.top
	local miniFill = meter(mini, 45, 36, MW - 60, 10)
	local miniJoin = button(mini, "Join", MW - 96, 7, 86, 44, "JOIN!", 23, green)

	return {
		frame = frame, scale = scale, title = title, sub = sub, fill = fill, join = join, pulse = pulse, info = info, close = close,
		mini = mini, miniScale = miniScale, miniTitle = miniTitle, miniTime = miniTime, miniFill = miniFill, miniJoin = miniJoin,
	}
end

--- Kleine Tafel mit oder ohne JOIN-Knopf
function Plate.compactJoin(view: any, on: boolean)
	view.miniJoin.Visible = on
	view.miniTime.Position = UDim2.fromOffset(if on then 146 else Plate.MINI_W - 88, 5)
	view.miniTime.Size = UDim2.fromOffset(if on then 54 else 78, 24)
	view.miniTitle.Size = UDim2.fromOffset(if on then 100 else 166, 24)
	local track = view.miniFill.Parent :: Frame
	track.Size = UDim2.fromOffset(if on then 154 else Plate.MINI_W - 60, 10)
end

return Plate
