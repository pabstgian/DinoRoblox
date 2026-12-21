--!strict
--[[
	UIStyle/Kit/CardFrame.luau – Premium-Kartenrahmen aus Shop-Paketen (21.12.2026).
	Limited Dino Pack = "Limited" (Gold/Rubinrot), Season Pack = "Season" (Silber/Violett),
	Skeleton Pack = "Skelett" (Elfenbein/Grün). "Christmas" (Weihnachts-Shop, Rot-Weiss-Gold mit Schnee) hat kein Bild und
	wird aus UI-Teilen gezeichnet (DRAWN).

	Schlichter, glatter Rand ohne Schmuck und ohne Symbol (Wunsch des Nutzers). In Blender modelliert und gerendert:
	tools/uiassets/kartenrahmen.py, Bilder in docs/rahmen/einfach. Je Stil ein hohes (124 × 152) und ein breites
	(240 × 110) Bild mit 8 px Rand ringsum. Der Rand deckt 5 px nach innen und 5 px nach aussen ab.

	Nur Optik. Welcher Rahmen gilt, entscheidet der Server (Spieler-Attribut "CardFrame", MonetizationService/ShopPacks).

	    local stop = CardFrame.apply({ owner = button, face = face, size = Vector2.new(124, 152), id = "Limited" })
	    stop() -- räumt alles weg
]]

local Base = require(script.Parent.Base)
local Fx = require(script.Parent.Fx)

local CardFrame = {}

--- Name des Spieler-Attributs mit dem gewählten Rahmen (nil = keiner).
CardFrame.ATTRIBUTE = "CardFrame"

local MARGIN = 8 -- Bildrand um die Karte (Karten-Pixel)
local TALL, WIDE = Vector2.new(124, 152), Vector2.new(240, 110)
local BASE_LIGHT = 0.94 -- Helligkeit ohne Glanz; der Glanz läuft mit voller Helligkeit darüber
local SHINE_SECONDS = 1.3
local SHINE_EVERY = 4.5

local IMAGES: { [string]: { tall: string, wide: string } } = {
	Limited = { tall = "rbxassetid://120777661977894", wide = "rbxassetid://105400573899474" },
	Season = { tall = "rbxassetid://76294998885656", wide = "rbxassetid://86294344497771" },
	Skelett = { tall = "rbxassetid://116638816402164", wide = "rbxassetid://105310890910081" },
}

--- Farben für die kleine Vorschau im Shop: Metall (hell, mittel, dunkel) und Farbband.
local COLORS: { [string]: { Color3 } } = {
	Limited = { Color3.fromRGB(255, 240, 150), Color3.fromRGB(255, 186, 30), Color3.fromRGB(196, 112, 10), Color3.fromRGB(226, 20, 56) },
	Season = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(196, 204, 222), Color3.fromRGB(120, 128, 156), Color3.fromRGB(132, 52, 236) },
	Skelett = { Color3.fromRGB(255, 252, 232), Color3.fromRGB(226, 212, 176), Color3.fromRGB(150, 130, 96), Color3.fromRGB(66, 186, 84) },
	Christmas = { Color3.fromRGB(255, 246, 196), Color3.fromRGB(255, 201, 60), Color3.fromRGB(206, 134, 22), Color3.fromRGB(208, 28, 42) },
}

--- Rahmen ohne Bild (Weihnachten, 21.12.2026): Ringe von aussen nach innen { Ende in Karten-Pixeln, Farbe }, 5 px ausserhalb
--- der Karte beginnend, wie die gerenderten Bilder.
local DRAWN: { [string]: { { any } } } = {
	Christmas = {
		{ 1, Color3.fromRGB(58, 10, 14) },
		{ 2.8, Color3.fromRGB(255, 208, 78) },
		{ 6.8, Color3.fromRGB(208, 28, 42) },
		{ 8.4, Color3.fromRGB(255, 255, 255) },
		{ 9.4, Color3.fromRGB(150, 20, 30) },
	},
}
--- Schneehaufen auf der Oberkante: { Mitte (Anteil), Breite (Anteil), Höhe in Pixeln }
local SNOW = { { 0.5, 0.97, 7 }, { 0.1, 0.2, 13 }, { 0.3, 0.2, 10 }, { 0.66, 0.24, 11 }, { 0.9, 0.17, 14 } }

local function snow(parent: GuiObject, top: number, factor: number, zIndex: number)
	for i, s in SNOW do
		Base.new("Frame", {
			Name = "Snow" .. i,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(s[1], 0, 0, top),
			Size = UDim2.new(s[2], 0, 0, s[3] * factor),
			BackgroundColor3 = Color3.new(1, 1, 1),
			corner = 999,
			gradient = { top = Color3.new(1, 1, 1), bottom = Color3.fromRGB(206, 228, 244) },
			ZIndex = zIndex,
		}, parent)
	end
end

--- Kleine Vorschau (Shop-Kästchen, 21.12.2026): derselbe Rahmen mit extra breitem Rand, damit man ihn gut sieht.
--- Gezeichnet statt Bild, weil das Bild in klein nur eine dünne Linie ergibt. rim = Randbreite in Pixeln.
function CardFrame.preview(face: GuiObject, id: string, rim: number, corner: number)
	local colors = COLORS[id]
	if colors == nil then
		return
	end
	local dark = Color3.fromRGB(34, 16, 14)
	local metal = ColorSequence.new({
		ColorSequenceKeypoint.new(0, colors[1]),
		ColorSequenceKeypoint.new(0.45, colors[2]),
		ColorSequenceKeypoint.new(0.8, colors[3]),
		ColorSequenceKeypoint.new(1, colors[2]),
	})
	-- von aussen nach innen: { Ende (Anteil), Farbe }
	local start = 0
	for i, ring in { { 0.12, dark }, { 0.44, metal }, { 0.76, colors[4] }, { 0.92, metal }, { 1, dark } } :: { { any } } do
		local inset = rim * ring[1]
		local isMetal = typeof(ring[2]) == "ColorSequence"
		local frame = Base.new("Frame", {
			Name = "Ring" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -2 * inset, 1, -2 * inset),
			BackgroundTransparency = 1,
			ZIndex = 9,
			corner = math.max(2, corner - inset),
			stroke = { color = if isMetal then Color3.new(1, 1, 1) else ring[2], thickness = inset - start + 0.4 },
		}, face)
		if isMetal then
			local gradient = Instance.new("UIGradient")
			gradient.Color = ring[2]
			gradient.Rotation = 55
			gradient.Parent = frame:FindFirstChildOfClass("UIStroke")
		end
		start = inset
	end
	if DRAWN[id] then
		snow(face, -rim * 0.3, rim / 8, 10)
	end
end

function CardFrame.has(id: any): boolean
	return type(id) == "string" and (IMAGES[id] ~= nil or DRAWN[id] ~= nil)
end

--- Gezeichneter Rahmen (steht still, darum ohne Dauer-Effekt).
local function applyDrawn(opts: { [string]: any }, rings: { { any } }): () -> ()
	local frame: Frame = Base.new("Frame", {
		Name = "PremiumFrame",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 9,
	}, opts.face)
	local corner = tonumber(opts.corner) or 10
	local start = 0
	for i, ring in rings do
		local inset = ring[1] :: number
		Base.new("Frame", {
			Name = "Ring" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 10 - 2 * inset, 1, 10 - 2 * inset),
			BackgroundTransparency = 1,
			corner = math.max(2, corner + 5 - inset),
			stroke = { color = ring[2], thickness = inset - start + 0.3 },
		}, frame)
		start = inset
	end
	snow(frame, -8, 1, 2)
	return function()
		frame:Destroy()
	end
end

--- Legt den Rahmen auf `face`. Rückgabe: Stopp-Funktion.
function CardFrame.apply(opts: { [string]: any }): () -> ()
	local drawn = DRAWN[opts.id]
	if drawn then
		return applyDrawn(opts, drawn)
	end
	local images = IMAGES[opts.id]
	if images == nil then
		return function() end
	end
	local size: Vector2 = opts.size
	local isWide = size.X / math.max(size.Y, 1) > 1.3
	local made = if isWide then WIDE else TALL

	local function layer(name: string, z: number, parent: Instance, light: number): ImageLabel
		return Base.new("ImageLabel", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = if name == "PremiumFrame"
				then UDim2.fromScale((made.X + 2 * MARGIN) / made.X, (made.Y + 2 * MARGIN) / made.Y)
				else UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = if isWide then images.wide else images.tall,
			ImageColor3 = Color3.new(light, light, light),
			ScaleType = Enum.ScaleType.Stretch,
			ZIndex = z,
		}, parent)
	end
	local frame = layer("PremiumFrame", 9, opts.face, BASE_LIGHT) -- über dem Bild, unter Level, Abzeichen und Texten
	local shine = layer("Shine", 1, frame, 1)
	shine.Visible = false
	local gradient = Base.gradient(shine, {
		rotation = 30,
		transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.36, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(0.64, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})

	-- ruhiger Glanz: alle paar Sekunden ein weiches Licht quer über den Rand
	local stop = Fx.animate(opts.owner or frame, function(now: number)
		local t = (now % SHINE_EVERY) / SHINE_SECONDS
		shine.Visible = t < 1
		if t < 1 then
			gradient.Offset = Vector2.new(-1 + 2 * t, 0)
		end
	end)

	return function()
		stop()
		frame:Destroy()
	end
end

return CardFrame
