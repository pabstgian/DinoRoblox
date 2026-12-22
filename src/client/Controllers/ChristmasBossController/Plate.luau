--!strict
--[[
	Plate – die zwei Tafeln der Weihnachts-Bosse (21.12.2026): grosse Ansage oben Mitte mit Countdown und JOIN-Knopf,
	kleine Tafel für Kampf, Ei-Öffnen und Angemeldete. Nur Aufbau und Setzen, den Ablauf macht ChristmasBossController.
	22.12.2026: für beide Bosse dieselben Tafeln, Plate.paint setzt Bild und Farben (LOOKS).
]]
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Theme: any = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Theme") :: ModuleScript)

local Plate = {}
Plate.W, Plate.H = 590, 116
Plate.MINI_W, Plate.MINI_H = 300, 60

local C = Theme.colors
local gold, green = Theme.families.amber, Theme.buttons.confirm
local red = { top = Color3.fromHex("FF5A5F"), bottom = Color3.fromHex("B8141F") }
local night = Color3.fromHex("5A0E1C")
local frost = Color3.fromHex("D9F4FF")
-- Farben der Tafel und des Bild-Kreises, Kamera auf den Kopf (Modell 10 Studs lang)
local LOOKS: { [string]: any } = {
	dino = {
		id = "SantaClausRex", plate = { top = red.top, bottom = night }, disc = { top = frost, bottom = Theme.families.blue.top },
		center = Vector3.new(0, 4.4, -3.4), from = Vector3.new(-0.62, 0.1, -1), distance = 17,
	},
	dragon = {
		id = "KrampusDragon", plate = { top = Color3.fromHex("E2571B"), bottom = Color3.fromHex("2B0B1E") },
		disc = { top = Color3.fromHex("FFE3A6"), bottom = Color3.fromHex("E0641C") },
		center = Vector3.new(-0.65, 4.75, -3.3), from = Vector3.new(-0.66, 0.06, -1), distance = 19,
	},
}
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

--- Schneedecke auf der Oberkante: ein weicher, zusammenhängender Umriss aus runden Hügeln (22.12.2026, Wunsch des Nutzers:
--- die Zapfen unten sahen wie Tropfen aus). Erst alle dunklen Umrisse, dann alles Weisse darüber = keine Nähte.
--- { Anfang, Breite (Anteile der Kante), Höhe über und Tiefe unter der Oberkante }
local DRIFTS = {
	{ 0, 1, 4, 5 }, { 0.03, 0.17, 9, 6 }, { 0.15, 0.13, 6, 8 }, { 0.3, 0.2, 7, 6 }, { 0.45, 0.12, 10, 7 },
	{ 0.6, 0.16, 6, 8 }, { 0.72, 0.2, 9, 6 }, { 0.86, 0.12, 6, 8 },
}
local function snowCap(frame: Frame, w: number, inset: number, size: number)
	local long = w - 2 * inset
	for layer = 1, 2 do
		local grow = if layer == 1 then 2 else 0
		for _, d in DRIFTS do
			local up, tall = d[3] * size, (d[3] + d[4]) * size
			local part = box(frame, "Snow", inset + d[1] * long - grow, -up - grow, d[2] * long + 2 * grow, tall + 2 * grow,
				if layer == 1 then C.outline else C.white, math.ceil(tall / 2 + grow), 4)
			if layer == 2 then
				gradient(part, { top = C.white, bottom = frost })
			end
		end
	end
end

--- Ruhiger Schneefall in der Tafel, hinter Text und Knöpfen. Läuft nur, solange die Tafel zu sehen ist.
local function snowfall(frame: Frame, w: number, h: number, count: number)
	local sky = box(frame, "Snowfall", 4, 4, w - 8, h - 8, nil, nil, 3)
	sky.ClipsDescendants = true
	local flakes = {}
	local random = Random.new(w)
	for i = 1, count do
		local d = random:NextInteger(3, 6)
		local dot = box(sky, "Flake", 0, 0, d, d, C.white, d, 3)
		dot.BackgroundTransparency = if d > 4 then 0.35 else 0.55
		-- gleichmässig verteilte Spalten, kleine Flocken fallen langsamer
		table.insert(flakes, { dot = dot, x = (i - 0.5 + random:NextNumber(-0.35, 0.35)) / count, y = random:NextNumber(), speed = 5 + d * 2.2, sway = random:NextNumber(3, 7), phase = random:NextNumber(0, 6) })
	end
	local link: RBXScriptConnection? = nil
	local wait = 0
	local function step(dt: number)
		wait += dt
		if wait < 1 / 30 then
			return
		end
		local now, tall = os.clock(), h + 4
		for _, f in flakes do
			f.y = (f.y + f.speed * wait / tall) % 1
			f.dot.Position = UDim2.fromOffset(f.x * (w - 8) + math.sin(now * 0.8 + f.phase) * f.sway, f.y * tall - 8)
		end
		wait = 0
	end
	local function update()
		if frame.Visible and link == nil then
			link = RunService.Heartbeat:Connect(step)
		elseif not frame.Visible and link ~= nil then
			link:Disconnect()
			link = nil
		end
	end
	frame:GetPropertyChangedSignal("Visible"):Connect(update)
	frame.Destroying:Connect(function()
		if link then
			link:Disconnect()
		end
	end)
	step(1)
	update()
end

-- Tafel: dunkles Rot, Goldrand, Schneedecke oben, ruhiger Schneefall dahinter
local function base(gui: Instance, name: string, w: number, h: number, radius: number, flakes: number): (Frame, UIScale, UIGradient)
	local frame = box(gui, name, 0, 0, w, h, C.white, radius, 1)
	frame.Visible = false
	outline(frame, 3.5)
	local back = gradient(frame, LOOKS.dino.plate, 78)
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
	snowfall(frame, w, h, flakes)
	snowCap(frame, w, radius - 2, if h > 80 then 1 else 0.62)
	return frame, new("UIScale", {}, frame), back
end

local function badge(parent: Instance, d: number): (any, UIGradient)
	local ring = box(parent, "Boss", 0, 0, d, d, C.white, math.floor(d / 2), 6)
	gradient(ring, gold)
	outline(ring, 3)
	local inner = box(ring, "Face", 5, 5, d - 10, d - 10, C.white, math.floor(d / 2), 6)
	local disc = gradient(inner, LOOKS.dino.disc)
	-- Kopf des Bosses, etwas grösser als der Ring: Mütze und Eisgeweih schauen heraus (gefüllt von Plate.paint)
	local picture = new("ViewportFrame", {
		Name = "Picture", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.43),
		Size = UDim2.fromScale(1.34, 1.34), Ambient = Color3.fromRGB(176, 180, 196), LightColor = Color3.fromRGB(255, 246, 230),
		LightDirection = Vector3.new(0.5, -0.9, 0.9), ZIndex = 8,
	}, ring)
	local camera = new("Camera", { FieldOfView = 20 }, picture)
	picture.CurrentCamera = camera
	return ring, disc
end

--- Kopf des Bosses als starres Modell (Länge 10 Studs, vorne = -Z), nur Kopf, Kiefer und Hals.
function Plate.headModel(id: string): Model
	local Boss: any = require(script.Parent.Parent.Parent:WaitForChild("Raids"):WaitForChild("Boss") :: ModuleScript)
	local full: Model = Boss.build(id, 10)
	full:PivotTo(CFrame.identity)
	local holder: { [Instance]: Instance } = {}
	local jointName: { [Instance]: string } = {}
	for _, item in full:GetDescendants() do
		if item:IsA("Motor6D") and item.Part1 then
			jointName[item.Part1] = item.Name
		elseif item:IsA("Weld") and item.Part1 and item.Part0 then
			holder[item.Part1] = item.Part0
		end
	end
	local keep = { Head = true, Jaw = true, Neck = true, Neck2 = true }
	local head = Instance.new("Model")
	head.Name = "BossHead"
	for _, item in full:GetDescendants() do
		if item:IsA("BasePart") and item.Transparency < 0.95 then
			local at: Instance? = item
			for _ = 1, 6 do
				if at == nil or jointName[at] then
					break
				end
				at = holder[at]
			end
			if at and keep[jointName[at]] then
				local copy = item:Clone()
				for _, child in copy:GetChildren() do
					if child:IsA("BasePart") or child:IsA("JointInstance") or child:IsA("Attachment") then
						child:Destroy()
					end
				end
				copy.Anchored = true
				copy.Parent = head
			end
		end
	end
	full:Destroy()
	return head
end

--- Farben und Bild dieses Bosses einsetzen (key = "dino" | "dragon"). Jeder Kopf wird nur einmal gebaut, nebenbei.
function Plate.paint(view: any, key: string)
	if view.painted == key then
		return
	end
	view.painted = key
	local look = LOOKS[key]
	for _, item in view.backs do
		item.Color = ColorSequence.new(look.plate.top, look.plate.bottom)
	end
	for _, item in view.discs do
		item.Color = ColorSequence.new(look.disc.top, look.disc.bottom)
	end
	local pictures = { view.face.Picture, view.miniFace.Picture }
	for _, picture in pictures do
		picture.CurrentCamera.CFrame = CFrame.lookAt(look.center + look.from.Unit * look.distance, look.center)
	end
	local function show()
		for other, heads in view.heads do
			for i, head in heads do
				head.Parent = if other == view.painted then pictures[i] else nil
			end
		end
	end
	if view.heads[key] then
		show()
		return
	end
	view.heads[key] = {}
	show()
	task.spawn(function()
		local ok, head = pcall(Plate.headModel, look.id)
		if not ok then
			warn("[ChristmasBoss] Bild: " .. tostring(head))
			return
		end
		view.heads[key] = { head, head:Clone() }
		show()
	end)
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
	local phone = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	local frame, scale, back = base(gui, "Panel", W, H, 22, if phone then 12 else 20)
	frame.AnchorPoint = Vector2.new(0.5, 0)
	local face, disc = badge(frame, 92)
	face.Position = UDim2.fromOffset(-20, 10)
	local title = label(frame, "Title", 84, 9, 330, 40, 36)
	gradient(title, { top = Color3.fromHex("FFFCC0"), bottom = gold.top })
	local sub = label(frame, "Sub", 85, 50, 330, 24, 20)
	local fill = meter(frame, 85, 84, 326, 13)
	local join = button(frame, "Join", W - 162, 16, 146, 62, "JOIN!", 36, green)
	local pulse = new("UIScale", {}, join)
	local info = label(frame, "Info", W - 166, 82, 154, 22, 17, true)
	local close = button(frame, "Close", W - 20, -14, 36, 36, "X", 21, Theme.buttons.deny)

	local mini, miniScale, miniBack = base(gui, "Compact", MW, MH, 16, if phone then 6 else 9)
	local miniFace, miniDisc = badge(mini, 52)
	miniFace.Position = UDim2.fromOffset(-14, 3)
	local miniTitle = label(mini, "Title", 44, 5, 166, 24, 20)
	local miniTime = label(mini, "Time", MW - 88, 5, 78, 24, 23, true)
	miniTime.TextColor3 = gold.top
	local miniFill = meter(mini, 45, 36, MW - 60, 10)
	local miniJoin = button(mini, "Join", MW - 96, 7, 86, 44, "JOIN!", 23, green)

	return {
		frame = frame, scale = scale, title = title, sub = sub, fill = fill, join = join, pulse = pulse, info = info, close = close,
		face = face, miniFace = miniFace, mini = mini, miniScale = miniScale, miniTitle = miniTitle, miniTime = miniTime, miniFill = miniFill, miniJoin = miniJoin,
		backs = { back, miniBack }, discs = { disc, miniDisc }, heads = {}, painted = nil,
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
