--!strict
--[[
	DrawUIController/CardView.luau – eine gezogene Karte (Agent 25).

	Vorderseite: 3D-Vorschau (DinoBuilder im ViewportFrame, detail "low", animated = false), Name,
	Zeitalter, Seltenheit (Farbe + Rahmen), Grössenschild, Variante, NEU-Abzeichen, Stats (HP, Angriff,
	Verteidigung, Tempo, Level), Spezialfähigkeit und ein kurzer Fakt.
	Rückseite: Portal-Farbe mit Fragezeichen (für das Aufdecken).

	Die Zahlen kommen aus Shared.Config.Leveling.getStats (gleiche Formel wie der Server) für Level 1.
	Der Server hat die Karte schon gespeichert; hier wird nur angezeigt.

	    local view = CardView.new(cardPayload, { portal = "Kreide" })
	    view.frame.Parent = holder
	    view:flip(0.4)          -- wartet (im Sequenz-Thread aufrufen)
	    view:finish()           -- sofort Endzustand (Überspringen)
	    view:step(dt)           -- jede Frame: Kamera drehen, Regenbogen
	    view:destroy()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Gui = require(script.Parent:WaitForChild("Gui") :: ModuleScript)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config: any = require(Shared:WaitForChild("Config") :: ModuleScript)
local DinoBuilder: any = require(Shared:WaitForChild("Modules"):WaitForChild("DinoBuilder") :: ModuleScript)
local GameData: any = nil
do
	local ok, result = pcall(function()
		return require(Shared:WaitForChild("Data") :: ModuleScript)
	end)
	if ok then
		GameData = result
	end
end

local C = Settings.colors

local CardView = {}
CardView.__index = CardView

export type CardView = {
	frame: Frame,
	front: Frame,
	back: Frame,
	stroke: UIStroke,
	viewport: ViewportFrame,
	camera: Camera,
	model: Model?,
	card: any,
	faceUp: boolean,
	spin: boolean,
	angle: number,
	zoom: number,
	zoomTarget: number,
	rise: number,
	distance: number,
	center: Vector3,
	height: number,
	rainbowTimer: number,
	tweens: { Tween },
	connections: { RBXScriptConnection },
	destroyed: boolean,

	flip: (self: CardView, seconds: number) -> (),
	setFaceUp: (self: CardView, up: boolean) -> (),
	finish: (self: CardView) -> (),
	step: (self: CardView, dt: number) -> (),
	setSpin: (self: CardView, on: boolean) -> (),
	setZoom: (self: CardView, zoom: number) -> (),
	setRise: (self: CardView, t: number) -> (),
	destroy: (self: CardView) -> (),
}

---------------------------------------------------------------------------
-- Daten der Karte
---------------------------------------------------------------------------

local function rarityColor(card: any): Color3
	if typeof(card.color) == "Color3" then
		return card.color
	end
	local def = Config.Rarities.get(card.rarity or "Common")
	return if def then def.color else C.muted
end

local function variantColor(variantId: string): Color3
	local def = Config.Variants.get(variantId)
	return if def then def.color else Color3.new(1, 1, 1)
end

--- Kampfwerte auf Level 1 (gleiche Formel wie der Server: Config.Leveling.getStats).
local function statsFor(card: any): { [string]: number }?
	local ok, stats = pcall(function()
		return Config.Leveling.getStats({
			dinoId = card.dinoId,
			level = 1,
			variant = card.variant,
			fossilized = false,
		})
	end)
	if ok and type(stats) == "table" then
		return stats
	end
	return nil
end

local function specialName(dinoId: string): string?
	if GameData == nil then
		return nil
	end
	local ok, special = pcall(GameData.getSpecial, dinoId)
	if ok and type(special) == "table" and type(special.name) == "string" then
		return special.name
	end
	return nil
end

local function factText(dinoId: string): string?
	if GameData == nil then
		return nil
	end
	local ok, fact = pcall(GameData.getFact, dinoId)
	if ok and type(fact) == "string" and fact ~= "" then
		return fact
	end
	return nil
end

local function eraText(card: any, portalId: string?): string
	local def = Config.Dinos.get(card.dinoId)
	local pid = if def then def.portal else portalId
	local portal = if pid then Config.Portals.get(pid) else nil
	return if portal then portal.eraName else ""
end

---------------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------------

local function smallLabel(parent: Instance, props: { [string]: any }, maxSize: number): TextLabel
	local base: { [string]: any } = {
		TextScaled = true,
		Parent = parent,
	}
	for key, value in props do
		base[key] = value
	end
	local label = Gui.label(base)
	Gui.textSize(label, maxSize, 6)
	return label
end

local function buildBack(frame: Frame, portalId: string?): Frame
	local portalColor = (if portalId then Settings.portalColors[portalId] else nil) or C.panelLight
	local back: Frame = Gui.new("Frame", {
		Name = "Back",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = portalColor,
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = frame,
	})
	Gui.corner(back, 14)
	Gui.gradient(back, ColorSequence.new({
		ColorSequenceKeypoint.new(0, Gui.lighten(portalColor, 0.25)),
		ColorSequenceKeypoint.new(1, Gui.darken(portalColor, 0.55)),
	}), 60)
	-- Rauten-Muster aus wenigen Blöcken (Klotz-Stil)
	for row = 0, 3 do
		for col = 0, 2 do
			Gui.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.2 + col * 0.3, 0.14 + row * 0.24),
				Size = UDim2.fromScale(0.12, 0.08),
				Rotation = 45,
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.85,
				BorderSizePixel = 0,
				Parent = back,
			})
		end
	end
	local mark = smallLabel(back, {
		Name = "Mark",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.47),
		Size = UDim2.fromScale(0.7, 0.4),
		Text = "?",
		Font = Enum.Font.FredokaOne,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, 200)
	Gui.new("UIStroke", { Color = Gui.darken(portalColor, 0.6), Thickness = 3, Parent = mark })
	local portal = if portalId then Config.Portals.get(portalId) else nil
	smallLabel(back, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.95),
		Size = UDim2.fromScale(0.86, 0.08),
		Text = if portal then string.upper(portal.displayName) else "DINO-KARTE",
		TextXAlignment = Enum.TextXAlignment.Center,
	}, 28)
	return back
end

local function statCell(parent: Instance, order: number, title: string, value: string)
	local cell: Frame = Gui.new("Frame", {
		LayoutOrder = order,
		BackgroundColor3 = C.panelLight,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Parent = parent,
	})
	Gui.corner(cell, 6)
	smallLabel(cell, {
		Position = UDim2.fromScale(0.06, 0.04),
		Size = UDim2.fromScale(0.88, 0.42),
		Text = title,
		TextColor3 = C.muted,
		Font = Settings.fontRegular,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, 16)
	smallLabel(cell, {
		Position = UDim2.fromScale(0.06, 0.44),
		Size = UDim2.fromScale(0.88, 0.52),
		Text = value,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, 22)
end

local function buildFront(frame: Frame, card: any, portalId: string?): (Frame, ViewportFrame)
	local color = rarityColor(card)
	local Luck = Config.Luck
	local front: Frame = Gui.new("Frame", {
		Name = "Front",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 4,
		Parent = frame,
	})

	-- Kopf: Seltenheit + Grössenschild
	local head: Frame = Gui.new("Frame", {
		Name = "Head",
		Position = UDim2.fromScale(0, 0),
		Size = UDim2.fromScale(1, 0.1),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Parent = front,
	})
	Gui.corner(head, 14)
	Gui.gradient(head, ColorSequence.new(Gui.lighten(color, 0.25), Gui.darken(color, 0.25)), 90)
	smallLabel(head, {
		Name = "Rarity",
		Position = UDim2.fromScale(0.05, 0.12),
		Size = UDim2.fromScale(0.55, 0.76),
		Text = string.upper(card.rarityName or card.rarity or ""),
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.FredokaOne,
	}, 30)
	if type(card.sizeLabel) == "string" and card.sizeLabel ~= "" then
		local badge = smallLabel(head, {
			Name = "SizeLabel",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromScale(0.96, 0.5),
			Size = UDim2.fromScale(0.36, 0.64),
			Text = card.sizeLabel,
			BackgroundTransparency = 0.25,
			BackgroundColor3 = Color3.new(0, 0, 0),
			TextXAlignment = Enum.TextXAlignment.Center,
		}, 18)
		Gui.corner(badge, 6)
	end

	-- 3D-Vorschau
	local viewport: ViewportFrame = Gui.new("ViewportFrame", {
		Name = "Preview",
		Position = UDim2.fromScale(0.05, 0.115),
		Size = UDim2.fromScale(0.9, 0.46),
		BackgroundColor3 = Gui.darken(color, 0.65),
		BorderSizePixel = 0,
		Ambient = Settings.viewport.ambient,
		LightColor = Settings.viewport.lightColor,
		LightDirection = Settings.viewport.lightDirection,
		Parent = front,
	})
	-- Kein UIGradient am ViewportFrame: er würde auch den Dino einfärben.
	Gui.corner(viewport, 10)

	local variant = card.variant or "None"
	if variant ~= "None" then
		local vColor = variantColor(variant)
		local vBadge = smallLabel(front, {
			Name = "Variant",
			Position = UDim2.fromScale(0.07, 0.125),
			Size = UDim2.fromScale(0.4, 0.055),
			Text = string.upper(card.variantName or variant),
			TextColor3 = if variant == "Shadow" then Color3.fromRGB(220, 200, 255) else Gui.darken(vColor, 0.75),
			BackgroundColor3 = if variant == "Shadow" then Color3.fromRGB(30, 22, 40) else vColor,
			BackgroundTransparency = 0.05,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
		}, 18)
		Gui.corner(vBadge, 6)
		if variant == "Rainbow" then
			vBadge.BackgroundColor3 = Color3.new(1, 1, 1)
			vBadge.TextColor3 = Color3.fromRGB(40, 30, 60)
			Gui.gradient(vBadge, Gui.rainbowSequence(), 0)
		end
	end
	if card.isNewSpecies or card.isNewEntry then
		local isVariantEntry = (not card.isNewSpecies) and variant ~= "None"
		local newBadge = smallLabel(front, {
			Name = "New",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(0.93, 0.125),
			Size = UDim2.fromScale(if isVariantEntry then 0.42 else 0.2, 0.055),
			Text = if isVariantEntry then "NEUE VARIANTE" else "NEU!",
			BackgroundColor3 = C.bad,
			BackgroundTransparency = 0,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
		}, 18)
		Gui.corner(newBadge, 6)
	end

	-- Name und Zeitalter
	smallLabel(front, {
		Name = "DinoName",
		Position = UDim2.fromScale(0.05, 0.585),
		Size = UDim2.fromScale(0.9, 0.075),
		Text = card.name or card.dinoId or "?",
		Font = Enum.Font.FredokaOne,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, 34)
	smallLabel(front, {
		Name = "Era",
		Position = UDim2.fromScale(0.05, 0.66),
		Size = UDim2.fromScale(0.9, 0.035),
		Text = eraText(card, portalId),
		TextColor3 = C.muted,
		Font = Settings.fontRegular,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, 16)

	-- Stats
	local grid: Frame = Gui.new("Frame", {
		Name = "Stats",
		Position = UDim2.fromScale(0.05, 0.705),
		Size = UDim2.fromScale(0.9, 0.165),
		BackgroundTransparency = 1,
		Parent = front,
	})
	Gui.new("UIGridLayout", {
		CellSize = UDim2.new(0.32, 0, 0.47, 0),
		CellPadding = UDim2.new(0.02, 0, 0.06, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Parent = grid,
	})
	local stats = statsFor(card)
	local function num(value: number?): string
		if value == nil then
			return "–"
		end
		return Luck.formatInteger(value)
	end
	statCell(grid, 1, "HP", num(stats and stats.hp))
	statCell(grid, 2, "Angriff", num(stats and stats.attack))
	statCell(grid, 3, "Verteidigung", num(stats and stats.defense))
	statCell(grid, 4, "Tempo", num(stats and stats.speed))
	statCell(grid, 5, "Level", tostring(card.level or 1))
	statCell(grid, 6, "Variante", if variant == "None" then "–" else (card.variantName or variant))

	local special = specialName(card.dinoId)
	smallLabel(front, {
		Name = "Special",
		Position = UDim2.fromScale(0.05, 0.878),
		Size = UDim2.fromScale(0.9, 0.04),
		Text = if special then `Spezial: {special}` else "",
		TextColor3 = Gui.lighten(color, 0.3),
		TextXAlignment = Enum.TextXAlignment.Center,
	}, 18)
	local fact = factText(card.dinoId)
	smallLabel(front, {
		Name = "Fact",
		Position = UDim2.fromScale(0.06, 0.92),
		Size = UDim2.fromScale(0.88, 0.07),
		Text = fact or "",
		TextColor3 = C.muted,
		Font = Settings.fontRegular,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
	}, 13)

	return front, viewport
end

---------------------------------------------------------------------------
-- Kamera
---------------------------------------------------------------------------

--- Abstand, damit der ganze Dino bei jeder Drehung ins Bild passt (Ecken des Begrenzungsquaders).
local function fitDistance(size: Vector3, aspect: number): number
	local vs = Settings.viewport
	local tanV = math.tan(math.rad(vs.fieldOfView / 2))
	local tanH = tanV * math.max(aspect, 0.2)
	local half = size / 2
	local corners = {}
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				table.insert(corners, Vector3.new(half.X * sx, half.Y * sy, half.Z * sz))
			end
		end
	end
	local best = 1
	for step = 0, 7 do
		local dir = (CFrame.Angles(0, math.rad(step * 45), 0) * vs.viewDirection).Unit
		local forward = -dir
		local right = forward:Cross(Vector3.yAxis).Unit
		local up = right:Cross(forward)
		for _, p in corners do
			local x = math.abs(p:Dot(right))
			local y = math.abs(p:Dot(up))
			local toward = p:Dot(dir)
			local need = toward + math.max(x / tanH, y / tanV)
			if need > best then
				best = need
			end
		end
	end
	return best * vs.distanceFactor
end

local function updateCamera(self: CardView)
	local dir = (CFrame.Angles(0, math.rad(self.angle), 0) * Settings.viewport.viewDirection).Unit
	local lift = Vector3.new(0, (1 - self.rise) * self.height * 1.4, 0)
	local target = self.center + lift
	self.camera.CFrame = CFrame.lookAt(target + dir * self.distance * self.zoom, target)
end

local function refit(self: CardView)
	local model = self.model
	if model == nil then
		return
	end
	local abs = self.viewport.AbsoluteSize
	local aspect = if abs.Y > 1 then abs.X / abs.Y else 1.3
	local cf, size = model:GetBoundingBox()
	self.center = cf.Position
	self.height = size.Y
	self.distance = fitDistance(size, aspect)
	updateCamera(self)
end

---------------------------------------------------------------------------
-- Öffentlich
---------------------------------------------------------------------------

function CardView.new(card: any, opts: { portal: string? }?): CardView
	local portalId = (opts and opts.portal) or card.portal

	local frame: Frame = Gui.new("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.panel,
		BorderSizePixel = 0,
		ZIndex = 2,
	})
	Gui.corner(frame, 14)
	local stroke = Gui.stroke(frame, Color3.fromRGB(230, 230, 240), 3, 0)

	local back = buildBack(frame, portalId)
	local front, viewport = buildFront(frame, card, portalId)

	local camera: Camera = Gui.new("Camera", {
		FieldOfView = Settings.viewport.fieldOfView,
		Parent = viewport,
	})
	viewport.CurrentCamera = camera

	local self: CardView = setmetatable({
		frame = frame,
		front = front,
		back = back,
		stroke = stroke,
		viewport = viewport,
		camera = camera,
		model = nil,
		card = card,
		faceUp = false,
		spin = false,
		angle = 0,
		zoom = 1,
		zoomTarget = 1,
		rise = 1,
		distance = 10,
		center = Vector3.zero,
		height = 4,
		rainbowTimer = 0,
		tweens = {},
		connections = {},
		destroyed = false,
	}, CardView) :: any

	-- Dino-Modell (schon jetzt bauen, damit das Aufdecken nicht ruckelt)
	local ok, model = pcall(function()
		return DinoBuilder.build(card.dinoId, {
			detail = "low",
			variant = card.variant or "None",
			animated = false,
			scale = 1,
			castShadow = false,
		})
	end)
	if ok and typeof(model) == "Instance" then
		self.model = model :: Model
		;(model :: Model).Parent = viewport
	else
		warn(`[DrawUI] Modell für {tostring(card.dinoId)} nicht gebaut: {tostring(model)}`)
		smallLabel(viewport, {
			Size = UDim2.fromScale(1, 1),
			Text = "?",
			TextXAlignment = Enum.TextXAlignment.Center,
		}, 80)
	end

	-- Rahmen-Dicke passt sich der Kartengrösse an; Kamera neu einpassen
	table.insert(self.connections, frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		stroke.Thickness = math.clamp(frame.AbsoluteSize.X * 0.018, 2, 7)
	end))
	table.insert(self.connections, viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		refit(self)
	end))
	refit(self)
	return self
end

function CardView.setFaceUp(self: CardView, up: boolean)
	self.faceUp = up
	self.front.Visible = up
	self.back.Visible = not up
	if up then
		self.stroke.Color = rarityColor(self.card)
	end
end

--- Dreht die Karte um (Breite auf 0, Seite wechseln, zurück). Wartet `seconds`.
function CardView.flip(self: CardView, seconds: number)
	if self.destroyed then
		return
	end
	local half = math.max(seconds / 2, 0.01)
	local tweenA = TweenService:Create(self.frame, TweenInfo.new(half, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = UDim2.fromScale(0, 1) })
	table.insert(self.tweens, tweenA)
	tweenA:Play()
	task.wait(half)
	self:setFaceUp(not self.faceUp)
	local tweenB = TweenService:Create(self.frame, TweenInfo.new(half, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromScale(1, 1) })
	table.insert(self.tweens, tweenB)
	tweenB:Play()
	task.wait(half)
end

--- Endzustand sofort (Überspringen): Vorderseite, volle Grösse, Dino sichtbar.
function CardView.finish(self: CardView)
	for _, tween in self.tweens do
		tween:Cancel()
	end
	table.clear(self.tweens)
	if self.destroyed then
		return
	end
	self.frame.Size = UDim2.fromScale(1, 1)
	self.frame.Rotation = 0
	self.rise = 1
	self.zoom = 1
	self.zoomTarget = 1
	self:setFaceUp(true)
	updateCamera(self)
end

function CardView.setSpin(self: CardView, on: boolean)
	self.spin = on
end

--- Kamera-Zoom (kleiner = näher). Wird weich angefahren.
function CardView.setZoom(self: CardView, zoom: number)
	self.zoomTarget = zoom
end

--- Aufsteigen aus dem Krater: 0 = Dino unter dem Bildrand, 1 = normal.
function CardView.setRise(self: CardView, t: number)
	self.rise = math.clamp(t, 0, 1)
	updateCamera(self)
end

function CardView.step(self: CardView, dt: number)
	if self.destroyed or not self.faceUp then
		return
	end
	local changed = false
	if self.spin then
		self.angle = (self.angle + Settings.viewport.spinDegreesPerSecond * dt) % 360
		changed = true
	end
	if math.abs(self.zoom - self.zoomTarget) > 0.001 then
		self.zoom += (self.zoomTarget - self.zoom) * math.clamp(dt * 8, 0, 1)
		changed = true
	end
	if changed then
		updateCamera(self)
	end
	local model = self.model
	if model and self.card.variant == "Rainbow" then
		-- STUDIO-TEST: Kosten von setHueShift bei 20 Hz auf dem Handy prüfen (sonst rainbowHz senken)
		self.rainbowTimer += dt
		if self.rainbowTimer >= 1 / Settings.viewport.rainbowHz then
			self.rainbowTimer = 0
			pcall(DinoBuilder.setHueShift, model, (os.clock() * Settings.viewport.rainbowSpeed) % 1)
		end
	end
end

function CardView.destroy(self: CardView)
	if self.destroyed then
		return
	end
	self.destroyed = true
	for _, tween in self.tweens do
		tween:Cancel()
	end
	for _, connection in self.connections do
		connection:Disconnect()
	end
	self.frame:Destroy()
end

--- Farbe der Seltenheit einer Karte (auch für andere Module).
CardView.rarityColor = rarityColor
CardView.variantColor = variantColor

return CardView
