--!strict
--[[
	DrawUIController/CardView.luau – eine gezogene Karte (Agent 25).

	Vorderseite (UI-Stil-Runde 08.12.2026, Roblox-Stil, weniger Text): Name oben gross, 3D-Vorschau
	(DinoBuilder im ViewportFrame, detail "low", animated = false), Variante, NEU-Abzeichen, Grössenschild,
	4 Werte als Icon + grosse Zahl (HP, Angriff, Verteidigung, Tempo), Spezialfähigkeit und unten ein breites
	Seltenheits-Band (Name in Seltenheits-Farbe, springt beim Aufdecken auf). Hintergrund im Seltenheits-Verlauf,
	dicker Rahmen in Seltenheits-Farbe (Glanz ab Legendär setzt RarityShow.aura).
	Rückseite: Portal-Farbe mit Fragezeichen (für das Aufdecken).

	Die Zahlen kommen aus Shared.Config.Leveling.getStats (gleiche Formel wie der Server) für Level 1.
	Der Server hat die Karte schon gespeichert; hier wird nur angezeigt.

	Ei-Kino 11.12.2026: CardView.new(card, { dinoOnly = true, eggColor = c, eggAccent = a }) zeigt KEINE Karte mehr.
	Rückseite = gerendertes Ei (Blender-Bild, mit Ei-Farbe eingefärbt, view.eggImage / view.eggGlow für EggShow),
	Vorderseite = nur der 3D-Dino (durchsichtiger ViewportFrame) mit Name, Seltenheits-Band, Variante und NEU-Schild.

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
local Animations = require(Shared:WaitForChild("Animations") :: ModuleScript)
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
	rarityBand: Frame,
	bandScale: UIScale,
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
	setPose: (self: CardView, rise: number, zoom: number, angle: number) -> (),
	setLabelsVisible: (self: CardView, on: boolean) -> (),
	popLabels: (self: CardView) -> (),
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
			playerOwned = true,
			egg = card.egg, -- 15.12.2026: Ei-Bonus auch auf der Zieh-Karte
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

---------------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------------

--- TextScaled-Label mit Höchstgrösse; outline > 0 = dunkler Text-Rand (UIStroke "TextOutline", skaliert mit
--- der Kartengrösse, siehe CardView.new).
local function smallLabel(parent: Instance, props: { [string]: any }, maxSize: number, outline: number?): TextLabel
	local base: { [string]: any } = {
		TextScaled = true,
		Parent = parent,
	}
	for key, value in props do
		base[key] = value
	end
	local label = Gui.label(base)
	Gui.textSize(label, maxSize, 6)
	if outline ~= nil and outline > 0 then
		Gui.outline(label, outline)
	end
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
	Gui.corner(back, Settings.corner.l)
	Gui.gradient(back, ColorSequence.new({
		ColorSequenceKeypoint.new(0, Gui.lighten(portalColor, 0.25)),
		ColorSequenceKeypoint.new(1, Gui.darken(portalColor, 0.55)),
	}), 60)
	-- Innenrahmen (Karten-Rücken im Roblox-Stil)
	local inset: Frame = Gui.new("Frame", {
		Name = "Inset",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.86, 0.91),
		BackgroundTransparency = 1,
		Parent = back,
	})
	Gui.corner(inset, Settings.corner.m)
	Gui.stroke(inset, Color3.new(1, 1, 1), 2, 0.45)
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
		Font = Settings.fontTitle,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, 200)
	Gui.outline(mark, 4, Gui.darken(portalColor, 0.65))
	local portal = if portalId then Config.Portals.get(portalId) else nil
	smallLabel(back, {
		Name = "Portal",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.94),
		Size = UDim2.fromScale(0.8, 0.08),
		Text = if portal then string.upper(portal.displayName) else "DINO CARD",
		Font = Settings.fontTitle,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, 28, 2)
	return back
end

--- Werte als Icon + grosse Zahl (weniger Text).
local STAT_ICONS: { [string]: string } = {
	hp = "❤️",
	attack = "⚔️",
	defense = "🛡️",
	speed = "⚡",
}

--- Farbe eines Werts (Theme.statColor), sonst weiss.
local function statColor(stat: string): Color3
	local theme = Gui.Theme
	if theme and type(theme.statColor) == "function" then
		local ok, value = pcall(theme.statColor, stat)
		if ok and typeof(value) == "Color3" then
			return value
		end
	end
	return C.text
end

local function statCell(parent: Instance, order: number, stat: string, value: string)
	local cell: Frame = Gui.new("Frame", {
		Name = "Stat_" .. stat,
		LayoutOrder = order,
		BackgroundColor3 = C.panelDark,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Parent = parent,
	})
	Gui.corner(cell, Settings.corner.s)
	Gui.stroke(cell, C.outline, 1.5, 0.2)
	smallLabel(cell, {
		Name = "Icon",
		Position = UDim2.fromScale(0.05, 0.05),
		Size = UDim2.fromScale(0.9, 0.38),
		Text = STAT_ICONS[stat] or "•",
		Font = Settings.fontTitle,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, 22)
	smallLabel(cell, {
		Name = "Value",
		Position = UDim2.fromScale(0.04, 0.42),
		Size = UDim2.fromScale(0.92, 0.54),
		Text = value,
		TextColor3 = statColor(stat),
		Font = Settings.fontTitle,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, 30, 1.5)
end

--- Vorderseite. Rückgabe: Vorderseite, 3D-Vorschau, Seltenheits-Band und dessen UIScale (Aufspringen).
local function buildFront(frame: Frame, card: any): (Frame, ViewportFrame, Frame, UIScale)
	local color = rarityColor(card)
	local isSecret = card.rarity == "Secret"
	local Luck = Config.Luck
	local front: Frame = Gui.new("Frame", {
		Name = "Front",
		Size = UDim2.fromScale(1, 1),
		-- dunkle Seltenheits-Farbe mit Verlauf (wie Kit.dinoCard / Theme.rarityDark)
		BackgroundColor3 = C.panelDark:Lerp(color, 0.45),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 4,
		Parent = frame,
	})
	Gui.corner(front, Settings.corner.l)
	Gui.gradient(front, ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 165)), 90)

	-- Name oben, gross
	smallLabel(front, {
		Name = "DinoName",
		Position = UDim2.fromScale(0.05, 0.015),
		Size = UDim2.fromScale(0.9, 0.085),
		Text = card.name or card.dinoId or "?",
		Font = Settings.fontTitle,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, 40, 2)

	-- 3D-Vorschau
	local viewport: ViewportFrame = Gui.new("ViewportFrame", {
		Name = "Preview",
		Position = UDim2.fromScale(0.04, 0.11),
		Size = UDim2.fromScale(0.92, 0.54),
		BackgroundColor3 = Gui.darken(color, 0.62),
		BorderSizePixel = 0,
		Ambient = Settings.viewport.ambient,
		LightColor = Settings.viewport.lightColor,
		LightDirection = Settings.viewport.lightDirection,
		Parent = front,
	})
	-- Kein UIGradient am ViewportFrame: er würde auch den Dino einfärben.
	Gui.corner(viewport, Settings.corner.m)

	local variant = card.variant or "None"
	if variant ~= "None" then
		local vColor = variantColor(variant)
		local vBadge = smallLabel(front, {
			Name = "Variant",
			Position = UDim2.fromScale(0.07, 0.125),
			Size = UDim2.fromScale(0.42, 0.06),
			Text = string.upper(card.variantName or variant),
			TextColor3 = if variant == "Shadow" then Color3.fromRGB(220, 200, 255) else Color3.new(1, 1, 1),
			TextStrokeColor3 = C.outline,
			TextStrokeTransparency = 0.1,
			Font = Settings.fontTitle,
			BackgroundColor3 = if variant == "Shadow" then Color3.fromRGB(30, 22, 40) else vColor,
			BackgroundTransparency = 0,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
		}, 20)
		Gui.corner(vBadge, Settings.corner.s)
		Gui.stroke(vBadge, C.outline, 2, 0)
		if variant == "Rainbow" then
			vBadge.BackgroundColor3 = Color3.new(1, 1, 1)
			Gui.gradient(vBadge, Gui.rainbowSequence(), 0)
		end
	end
	if card.isNewSpecies or card.isNewEntry then
		local isVariantEntry = (not card.isNewSpecies) and variant ~= "None"
		local newBadge = smallLabel(front, {
			Name = "New",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(0.94, 0.12),
			Size = UDim2.fromScale(if isVariantEntry then 0.42 else 0.24, 0.065),
			Rotation = 6,
			Text = if isVariantEntry then "NEW VARIANT" else "NEW!",
			TextStrokeColor3 = C.outline,
			TextStrokeTransparency = 0.1,
			Font = Settings.fontTitle,
			BackgroundColor3 = C.bad,
			BackgroundTransparency = 0,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
		}, 22)
		Gui.corner(newBadge, Settings.corner.s)
		Gui.stroke(newBadge, C.outline, 2, 0)
	end
	-- Grössenschild (GROSS, RIESIG ...) unten in der Vorschau
	if type(card.sizeLabel) == "string" and card.sizeLabel ~= "" then
		local sizeBadge = smallLabel(front, {
			Name = "SizeLabel",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 0.64),
			Size = UDim2.fromScale(0.5, 0.055),
			Text = card.sizeLabel,
			TextColor3 = Gui.lighten(color, 0.35),
			TextStrokeColor3 = C.outline,
			TextStrokeTransparency = 0.1,
			Font = Settings.fontTitle,
			BackgroundColor3 = C.outline,
			BackgroundTransparency = 0.35,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
		}, 18)
		Gui.round(sizeBadge)
	end

	-- Werte: 4 Felder mit Icon und grosser Zahl
	local grid: Frame = Gui.new("Frame", {
		Name = "Stats",
		Position = UDim2.fromScale(0.04, 0.665),
		Size = UDim2.fromScale(0.92, 0.155),
		BackgroundTransparency = 1,
		Parent = front,
	})
	Gui.new("UIGridLayout", {
		CellSize = UDim2.new(0.235, 0, 1, 0),
		CellPadding = UDim2.new(0.02, 0, 0, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Parent = grid,
	})
	local stats = statsFor(card)
	local function num(value: number?): string
		if value == nil then
			return "–"
		end
		return (Luck :: any).formatStat(value)
	end
	statCell(grid, 1, "hp", num(stats and stats.hp))
	statCell(grid, 2, "attack", num(stats and stats.attack))
	statCell(grid, 3, "defense", num(stats and stats.defense))
	statCell(grid, 4, "speed", num(stats and stats.speed))

	local special = specialName(card.dinoId)
	if special then
		smallLabel(front, {
			Name = "Special",
			Position = UDim2.fromScale(0.05, 0.828),
			Size = UDim2.fromScale(0.9, 0.05),
			Text = `✨ {special}`,
			TextColor3 = Gui.lighten(color, 0.45),
			TextXAlignment = Enum.TextXAlignment.Center,
		}, 20, 1.5)
	end

	-- Seltenheits-Band unten: gross und kräftig (springt beim Aufdecken auf, CardView.setFaceUp)
	local band: Frame = Gui.new("Frame", {
		Name = "RarityBand",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.935),
		Size = UDim2.fromScale(0.92, 0.095),
		BackgroundColor3 = if isSecret then Color3.new(1, 1, 1) else color,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = front,
	})
	Gui.corner(band, Settings.corner.m)
	Gui.stroke(band, C.outline, 2.5, 0)
	Gui.gradient(band, if isSecret then Gui.rainbowSequence() else Gui.buttonGradient(), if isSecret then 0 else 90)
	smallLabel(band, {
		Name = "Rarity",
		Position = UDim2.fromScale(0.04, 0.06),
		Size = UDim2.fromScale(0.92, 0.88),
		Text = string.upper(card.rarityName or card.rarity or ""),
		Font = Settings.fontTitle,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, 44, 2.5)
	local bandScale: UIScale = Gui.new("UIScale", { Parent = band })

	return front, viewport, band, bandScale
end

---------------------------------------------------------------------------
-- Ei-Kino 11.12.2026: Ei statt Kartenrücken, Dino ohne Karte
---------------------------------------------------------------------------

--- Ei in 4 Riss-Stufen (2 x 2 Felder zu 512 px) und passendes Riss-Leuchten (gleiches Raster), gerendert in
--- Blender in Graustufen: ImageColor3 färbt die Schale mit der Ei-Farbe, das Leuchten mit der Seltenheits-Farbe.
CardView.EGG_STAGES = "rbxassetid://86502461578460"
CardView.EGG_GLOW = "rbxassetid://130205192998488"
CardView.EGG_CELL = 512

local function buildEggBack(frame: Frame, eggColor: Color3, eggAccent: Color3?): (Frame, ImageLabel, ImageLabel)
	local back: Frame = Gui.new("Frame", {
		Name = "Back",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Parent = frame,
	})
	local egg: ImageLabel = Gui.new("ImageLabel", {
		Name = "Egg",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.9, 0.9),
		BackgroundTransparency = 1,
		Image = CardView.EGG_STAGES,
		ImageRectSize = Vector2.new(CardView.EGG_CELL, CardView.EGG_CELL),
		ImageRectOffset = Vector2.zero,
		ImageColor3 = Color3.new(1, 1, 1),
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = 5,
		Parent = back,
	})
	Gui.new("UIAspectRatioConstraint", { AspectRatio = 1, Parent = egg })
	-- Ei-Farbe oben, Akzent unten (UIGradient färbt nur das Ei, nicht das Leuchten darüber)
	local bottom = eggAccent or Gui.darken(eggColor, 0.25)
	Gui.gradient(egg, ColorSequence.new({
		ColorSequenceKeypoint.new(0, Gui.lighten(eggColor, 0.1)),
		ColorSequenceKeypoint.new(0.55, eggColor),
		ColorSequenceKeypoint.new(1, eggColor:Lerp(bottom, 0.6)),
	}), 90)
	local glow: ImageLabel = Gui.new("ImageLabel", {
		Name = "CrackGlow",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = CardView.EGG_GLOW,
		ImageRectSize = Vector2.new(CardView.EGG_CELL, CardView.EGG_CELL),
		ImageRectOffset = Vector2.zero,
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = 6,
		Parent = egg,
	})
	return back, egg, glow
end

--- Vorderseite ohne Karte: grosser durchsichtiger 3D-Bereich, darunter Name und Seltenheits-Band.
local function buildDinoFront(frame: Frame, card: any): (Frame, ViewportFrame, Frame, UIScale)
	local color = rarityColor(card)
	local isSecret = card.rarity == "Secret"
	local front: Frame = Gui.new("Frame", {
		Name = "Front",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 4,
		Parent = frame,
	})
	-- 3D-Bereich grösser als der Platz (ragt seitlich und oben hinaus): der Dino wirkt grösser, Schwanz und Kopf
	-- werden beim Drehen nicht abgeschnitten
	local viewport: ViewportFrame = Gui.new("ViewportFrame", {
		Name = "Preview",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, .245),
		Size = UDim2.fromScale(1, .63),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Ambient = Color3.fromRGB(194,192,212),
		LightColor = Settings.viewport.lightColor,
		LightDirection = Vector3.new(.35,-.92,.5),
		Parent = front,
	})
	local variant = card.variant or "None"
	-- Keep the lettering on three fixed baselines, even with a new variant.
	local function headline(parent: Instance, name: string, text: string, y: number, h: number, hue: Color3, limit: number, ink: number): TextLabel
		local label = smallLabel(parent, {
			Name = name, AnchorPoint = Vector2.new(.5,.5),
			Position = UDim2.fromScale(.5,y), Size = UDim2.fromScale(.97,h),
			Text = text, TextColor3 = hue,
			TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4,
		},limit,ink)
		label.FontFace = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.Heavy)
		Gui.outline(label,ink,Color3.fromHex("090912"))
		return label
	end
	local nameText = card.name or card.dinoId or "?"
	local name = headline(front,"DinoName",nameText,.075,.128,Color3.new(1,1,1),68,4.6)
	Gui.gradient(name,ColorSequence.new(Color3.new(1,1,1),color:Lerp(Color3.new(1,1,1),.63)),90)
	local band = Gui.new("Frame",{
		Name = "RarityBand", AnchorPoint = Vector2.new(.5,.5),
		Position = UDim2.fromScale(.5,.19), Size = UDim2.fromScale(.95,.076),
		BackgroundTransparency = 1, ZIndex = 3, Parent = front,
	})
	local subtitle = card.rarityName or card.rarity or ""
	local rarity = headline(band,"Rarity",subtitle,.5,1,color:Lerp(Color3.new(1,1,1),.47),38,2.9)
	if variant ~= "None" then
		local v = Config.Variants.get(variant)
		local tag = card.variantName or (v and v.displayName) or variant
		local hue = if variant == "Shadow" then Color3.fromRGB(214,181,255) else variantColor(variant):Lerp(Color3.new(1,1,1),.12)
		rarity.RichText = true
		rarity.Text = `<font color="#{hue:ToHex()}">{tag}</font>  ·  {subtitle}`
	end
	if isSecret then
		rarity.TextColor3 = Color3.new(1,1,1)
		Gui.gradient(rarity, Gui.rainbowSequence(),0)
	end
	local isNew = card.isNewSpecies or card.isNewEntry
	local odds = headline(front,"Odds",if isNew then "NEW!" else "",.935,.079,Color3.fromHex("86FF8C"),36,2.8)
	odds.RichText = true
	local bandScale: UIScale = Gui.new("UIScale", { Parent = band })
	return front, viewport, band, bandScale
end

---------------------------------------------------------------------------
-- Kamera
---------------------------------------------------------------------------

local function fitDistance(size: Vector3, aspect: number, viewDirection: Vector3?): number
	local vs = Settings.viewport
	local baseDirection = viewDirection or vs.viewDirection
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
		local dir = (CFrame.Angles(0, math.rad(step * 45), 0) * baseDirection).Unit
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

local function viewDirectionOf(self: CardView): Vector3
	local vs = Settings.viewport
	return if self.dinoOnly and vs.hatchViewDirection then vs.hatchViewDirection else vs.viewDirection
end

-- The viewport can be square, narrow in the multi-open grid, or wide in
-- the spotlight. Fit the projected silhouette instead of the entire turntable.
local function fitHatch(self: CardView, dir: Vector3, aspect: number): number
	local model = self.model :: Model
	local up = Vector3.yAxis
	local right = up:Cross(dir).Unit
	up = dir:Cross(right)
	local tanV = math.tan(math.rad(self.camera.FieldOfView * .5))
	local tanH = tanV * math.max(aspect, .25)
	local need = .1
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") or part.Transparency >= 1 then continue end
		local cf, half = part.CFrame, part.Size * .5
		local rel = cf.Position - self.center
		for _, normal in {dir+right/tanH, dir-right/tanH, dir+up/tanV, dir-up/tanV} do
			local q = cf:VectorToObjectSpace(normal)
			need = math.max(need, normal:Dot(rel) + math.abs(q.X)*half.X + math.abs(q.Y)*half.Y + math.abs(q.Z)*half.Z)
		end
	end
	return need
end

local function updateCamera(self: CardView)
	local dir = (CFrame.Angles(0, math.rad(self.angle), 0) * viewDirectionOf(self)).Unit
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
	local state = self :: any
	if self.dinoOnly and state.lastAspect and math.abs(state.lastAspect - aspect) < .015 then return end
	state.lastAspect = aspect
	local cf, size = model:GetBoundingBox()
	self.center = cf.Position
	self.height = size.Y
	if self.dinoOnly then
		local need = 0
		for _, degrees in {-18, 0, 18} do
			local dir = (CFrame.Angles(0,math.rad(degrees),0) * viewDirectionOf(self)).Unit
			need = math.max(need, fitHatch(self, dir, aspect))
		end
		self.distance = need * 1.09
	else
		self.distance = fitDistance(size, aspect, viewDirectionOf(self))
	end
	updateCamera(self)
end

---------------------------------------------------------------------------
-- Öffentlich
---------------------------------------------------------------------------

function CardView.new(card: any, opts: { fullDetail: boolean?, portal: string?, dinoOnly: boolean?, eggColor: Color3?, eggAccent: Color3? }?): CardView
	local portalId = (opts and opts.portal) or card.portal
	local dinoOnly = opts ~= nil and opts.dinoOnly == true

	local frame: Frame = Gui.new("Frame", {
		Name = if dinoOnly then "Hatch" else "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.panelDark,
		BackgroundTransparency = if dinoOnly then 1 else 0,
		BorderSizePixel = 0,
		ZIndex = 2,
	})
	Gui.corner(frame, Settings.corner.l)
	-- Rahmen: hell auf der Rückseite, Seltenheits-Farbe auf der Vorderseite (setFaceUp).
	-- Ei-Kino: unsichtbar (bleibt da, weil RarityShow.aura/VariantFx ihn färben).
	local stroke = Gui.stroke(frame, Color3.fromRGB(230, 230, 240), 3, if dinoOnly then 1 else 0)

	local back, front, viewport, band, bandScale
	local eggImage: ImageLabel? = nil
	local eggGlow: ImageLabel? = nil
	if dinoOnly then
		local fallback = (if portalId then Settings.portalColors[portalId] else nil) or Color3.fromRGB(236, 228, 210)
		back, eggImage, eggGlow = buildEggBack(frame, (opts :: any).eggColor or fallback, (opts :: any).eggAccent)
		front, viewport, band, bandScale = buildDinoFront(frame, card)
	else
		back = buildBack(frame, portalId)
		front, viewport, band, bandScale = buildFront(frame, card)
	end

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
		rarityBand = band,
		bandScale = bandScale,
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
		dinoOnly = dinoOnly,
		eggImage = eggImage,
		eggGlow = eggGlow,
	}, CardView) :: any

	-- Dino-Modell (schon jetzt bauen, damit das Aufdecken nicht ruckelt)
	local ok, model = pcall(function()
		return DinoBuilder.build(card.dinoId, {
			detail = if opts and opts.fullDetail then "full" else "low",
			variant = card.variant or "None",
			animated = dinoOnly,
			scale = 1,
			castShadow = false,
		})
	end)
	if ok and typeof(model) == "Instance" then
		self.model = model :: Model
		local parent: Instance = viewport
		if dinoOnly then
			local world = Instance.new("WorldModel")
			world.Parent = viewport
			parent = world
			self.model:RemoveTag(DinoBuilder.Settings.tag)
		end
		self.model.Parent = parent
	else
		warn(`[DrawUI] Modell für {tostring(card.dinoId)} nicht gebaut: {tostring(model)}`)
		smallLabel(viewport, {
			Size = UDim2.fromScale(1, 1),
			Text = "?",
			TextXAlignment = Enum.TextXAlignment.Center,
		}, 80)
	end

	-- Rahmen- und Text-Rand-Dicke passen sich der Kartengrösse an (kleine Karten im Raster: dünner);
	-- Kamera neu einpassen
	local textOutlines: { { stroke: UIStroke, base: number } } = {}
	for _, descendant in frame:GetDescendants() do
		if descendant:IsA("UIStroke") and descendant.Name == "TextOutline" then
			table.insert(textOutlines, { stroke = descendant, base = descendant.Thickness })
		end
	end
	local function resizeStrokes()
		local width = frame.AbsoluteSize.X
		if width < 1 then
			return
		end
		stroke.Thickness = math.clamp(width * 0.018, 2, 7)
		local factor = math.clamp(width / (if dinoOnly then 420 else 320), 0.45, 1.3)
		for _, item in textOutlines do
			item.stroke.Thickness = math.max(item.base * factor, 1)
		end
	end
	table.insert(self.connections, frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(resizeStrokes))
	table.insert(self.connections, viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		refit(self)
	end))
	refit(self)
	return self
end

function CardView.setFaceUp(self: CardView, up: boolean)
	local wasUp = self.faceUp
	self.faceUp = up
	self.front.Visible = up
	self.back.Visible = not up
	if up then
		self.stroke.Color = rarityColor(self.card)
		if not wasUp and not self.destroyed then
			if self.dinoOnly and self.model then
				Animations.play(self.model,"Idle")
			end
			-- Seltenheits-Band springt auf ("Stempel")
			self.bandScale.Scale = 0.3
			local tween = TweenService:Create(
				self.bandScale,
				TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1 }
			)
			table.insert(self.tweens, tween)
			tween:Play()
		end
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
	self.bandScale.Scale = 1
	self.rise = 1
	self.zoom = 1
	self.zoomTarget = 1
	self:setFaceUp(true)
	if self.dinoOnly then
		self:setLabelsVisible(true)
		self.angle = 0
		for _, descendant in self.front:GetDescendants() do
			if descendant:IsA("UIScale") and descendant.Name == "PopScale" then
				descendant.Scale = 1
			end
		end
		self.bandScale.Scale = 1
	end
	updateCamera(self)
end

function CardView.setSpin(self: CardView, on: boolean)
	self.spin = on
	if self.dinoOnly and not on then self:setPose(1,1,0) end
end

--- Kamera-Zoom (kleiner = näher). Wird weich angefahren.
function CardView.setZoom(self: CardView, zoom: number)
	self.zoomTarget = zoom
end

--- Kamera direkt setzen (Ei-Kino, Aufpoppen des Dinos): rise über 1 hebt den Dino im Bild an (Sprung), zoom ohne
--- weiches Anfahren, angle in Grad.
function CardView.setPose(self: CardView, rise: number, zoom: number, angle: number)
	self.rise = rise
	self.zoom = zoom
	self.zoomTarget = zoom
	self.angle = angle % 360
	updateCamera(self)
end

--- Ei-Kino: Name, Seltenheits-Band und Abzeichen (Variante, NEU) der Vorderseite. Sie erscheinen erst nach den
--- Schalen-Splittern (EggShow revealLabels), nicht schon dahinter.
local LABEL_NAMES = { "DinoName", "RarityBand", "Odds", "Variant", "New" }

function CardView.setLabelsVisible(self: CardView, on: boolean)
	for _, name in LABEL_NAMES do
		local label = self.front:FindFirstChild(name)
		if label and label:IsA("GuiObject") then
			label.Visible = on
		end
	end
end

--- Labels einblenden mit knackigem Pop (von klein mit Überschwingen auf normal, leicht versetzt).
function CardView.popLabels(self: CardView)
	if self.destroyed then
		return
	end
	self:setLabelsVisible(true)
	for index, name in LABEL_NAMES do
		local label = self.front:FindFirstChild(name)
		if label and label:IsA("GuiObject") then
			local scale: UIScale? = if name == "RarityBand" then self.bandScale else label:FindFirstChild("PopScale") :: UIScale?
			if scale == nil then
				scale = Gui.new("UIScale", { Name = "PopScale", Parent = label })
			end
			local s = scale :: UIScale
			s.Scale = 0.62
			local tween = TweenService:Create(
				s,
				TweenInfo.new(0.23, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, (index - 1) * 0.045),
				{ Scale = 1 }
			)
			table.insert(self.tweens, tween)
			tween:Play()
		end
	end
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
		if self.dinoOnly then
			-- Hold the face in view after the landing.
			local state = self :: any
			state.idle = (state.idle or 0) + dt
			local t = state.idle
			self.angle = 17 * math.sin(t * .83)
			self.rise = 1 + .012 * math.sin(t * 2.6)
		else
			self.angle = (self.angle + Settings.viewport.spinDegreesPerSecond * dt) % 360
		end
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
	if model and self.card.variant == "Rainbow" and not (self :: any).variantHidden then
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
