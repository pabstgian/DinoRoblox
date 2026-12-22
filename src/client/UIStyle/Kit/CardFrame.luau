--!strict
--[[
	UIStyle/Kit/CardFrame.luau – Premium-Kartenrahmen aus Shop-Paketen.
	Limited Dino Pack = "Limited" (Gold, Rubine), Season Pack = "Season" (Silber, Kristalle),
	Skeleton Pack = "Skelett" (Knochen, Hörner, Giftsteine), Weihnachts-Shop = "Christmas" (Zuckerstange, Schnee, Stechpalme).

	22.12.2026 (Wunsch des Nutzers: "viel krasser", Zwischending aus dem verzierten und dem schlichten Rahmen): in Blender
	modelliert und gerendert. Modell tools/uiassets/kartenrahmen.py, Ablauf kartenrahmen_krass.py, Bilder docs/rahmen/krass.
	Je Stil ein hohes (124 × 152) und ein breites (240 × 110) Bild mit 24 px Rand ringsum. Die Leiste liegt etwa 7 px
	innerhalb und 6 px ausserhalb der Karte, der Schmuck ragt weiter hinaus. Darum verkleinert Kit/Card die Karte im
	Rahmen (CardFrame.FACE_SCALE), so stossen Nachbarkarten nicht zusammen.
	Darüber: ein weicher Glanz alle paar Sekunden und funkelnde Steine.

	Nur Optik. Welcher Rahmen gilt, entscheidet der Server (Spieler-Attribut "CardFrame", MonetizationService/ShopPacks).

	    local stop = CardFrame.apply({ owner = button, face = face, size = Vector2.new(124, 152), id = "Limited" })
	    stop() -- räumt alles weg
]]

local Base = require(script.Parent.Base)
local Fx = require(script.Parent.Fx)
local Aura = require(script.Parent.Parent.Aura)

local CardFrame = {}

--- Name des Spieler-Attributs mit dem gewählten Rahmen (nil = keiner).
CardFrame.ATTRIBUTE = "CardFrame"
--- Grösse der Karte im Rahmen (Anteil), damit der Schmuck in den Platz der Karte passt.
CardFrame.FACE_SCALE = 0.84
--- Grösse von Aura und Varianten-Rand dahinter: etwas grösser, damit sie rings um den Rahmen sichtbar bleiben.
CardFrame.BACK_SCALE = 0.89

local MARGIN = 24 -- Bildrand um die Karte (Karten-Pixel)
local TALL, WIDE = Vector2.new(124, 152), Vector2.new(240, 110)
local BASE_LIGHT = 0.92 -- Helligkeit ohne Glanz; der Glanz läuft mit voller Helligkeit darüber
local SHINE_SECONDS = 1.3
local SHINE_EVERY = 4.5
local TWINKLE_SECONDS = 0.9 -- so lange funkelt ein Stein
local TWINKLE_SIZE = 0.17 -- Anteil der Bildhöhe

type Look = { tall: string, wide: string, twinkle: Color3 }
local LOOKS: { [string]: Look } = {
	Limited = { tall = "rbxassetid://116973158881804", wide = "rbxassetid://105651208292146", twinkle = Color3.fromRGB(255, 226, 150) },
	Season = { tall = "rbxassetid://138332924963036", wide = "rbxassetid://125378890344082", twinkle = Color3.fromRGB(170, 235, 255) },
	Skelett = { tall = "rbxassetid://100463124975099", wide = "rbxassetid://85113589533206", twinkle = Color3.fromRGB(200, 255, 140) },
	Christmas = { tall = "rbxassetid://95597334088547", wide = "rbxassetid://123629911032485", twinkle = Color3.fromRGB(255, 240, 200) },
}

--- Reihenfolge der funkelnden Steine: { links/rechts, oben/unten } (0 bis 1 über die Karte)
local STONES = { { 0, 0 }, { 1, 1 }, { 0.5, 0 }, { 0, 1 }, { 1, 0 }, { 0.5, 1 } }

function CardFrame.has(id: any): boolean
	return type(id) == "string" and LOOKS[id] ~= nil
end

--- Legt den Rahmen auf `face`. Rückgabe: Stopp-Funktion.
function CardFrame.apply(opts: { [string]: any }): () -> ()
	local look = LOOKS[opts.id]
	if look == nil then
		return function() end
	end
	local size: Vector2 = opts.size
	local isWide = size.X / math.max(size.Y, 1) > 1.3
	local card = if isWide then WIDE else TALL
	local full = card + Vector2.new(2 * MARGIN, 2 * MARGIN)

	local function layer(name: string, layerSize: UDim2, z: number, light: number, parent: Instance): ImageLabel
		return Base.new("ImageLabel", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = layerSize,
			BackgroundTransparency = 1,
			Image = if isWide then look.wide else look.tall,
			ImageColor3 = Color3.new(light, light, light),
			ScaleType = Enum.ScaleType.Stretch,
			ZIndex = z,
		}, parent)
	end
	-- über dem Bild, unter Level, Abzeichen und Texten
	local frame = layer("PremiumFrame", UDim2.fromScale(full.X / card.X, full.Y / card.Y), 9, BASE_LIGHT, opts.face)
	local shine = layer("Shine", UDim2.fromScale(1, 1), 1, 1, frame)
	shine.Visible = false
	local light = Instance.new("UIGradient")
	light.Rotation = 30
	light.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.36, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(0.64, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	light.Parent = shine

	local star = Aura.glint(frame, Vector3.new(0.5, 0.5, TWINKLE_SIZE), look.twinkle, 2)
	star.Visible = false
	local offset = math.random() * 10 -- nicht alle Karten gleichzeitig

	local stop = Fx.animate(opts.owner or frame, function(now: number)
		local t = ((now + offset) % SHINE_EVERY) / SHINE_SECONDS
		shine.Visible = t < 1
		if t < 1 then
			light.Offset = Vector2.new(-1 + 2 * t, 0)
		end
		local beat = (now + offset) / TWINKLE_SECONDS
		local stone = STONES[math.floor(beat) % #STONES + 1]
		local grow = math.sin((beat % 1) * math.pi)
		star.Visible = grow > 0.05
		star.Position = UDim2.fromScale(
			(MARGIN + 1 + (card.X - 2) * stone[1]) / full.X,
			(MARGIN + 1 + (card.Y - 2) * stone[2]) / full.Y
		)
		star.Size = UDim2.fromScale(TWINKLE_SIZE * 0.86 * grow, TWINKLE_SIZE * grow)
	end)

	return function()
		stop()
		frame:Destroy()
	end
end

return CardFrame
