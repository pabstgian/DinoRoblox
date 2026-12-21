--!nonstrict
--[[
	MenuController/ShopArt.luau – gezeichnete Shop-Bilder (19.12.2026, Wunsch des Nutzers).

	Nur Frames, Verläufe, Konturen und vorhandene Icons, keine neuen Bild-IDs.
	ShopArt.draw(name, size, parent, props) -> Frame oder nil (Name unbekannt: dann UI.icon benutzen).
	Namen: potion2, potion5, potion10 (gleiche Flasche, mehr Schein), turbo, fossils3, fossils6, fossilsChest.
	Koordinaten: 100 × 100 Einheiten, immer Mitte des Teils.
]]

local Client = script.Parent.Parent.Parent
local UI = require(Client:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript)
local ink = UI.Theme.colors.outline
local white = Color3.new(1, 1, 1)
local rgb = Color3.fromRGB

local ShopArt = {}

local function newCanvas(size: number, parent: Instance?, props: any?)
	local p = { Name = "Icon", Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1 }
	for k, v in props or {} do
		p[k] = v
	end
	local frame = UI.new("Frame", p, parent)
	local base = frame.ZIndex
	local u = size / 100
	local c = { frame = frame, u = u, z = base }
	--- o: top, bottom (Farben), colors (ColorSequence), corner (0..0.5 der kurzen Seite), rot, z, line (Konturstärke), alpha
	function c.shape(x, y, w, h, o)
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(x / 100, y / 100)
		f.Size = UDim2.fromOffset(w * u, h * u)
		f.Rotation = o.rot or 0
		f.ZIndex = base + (o.z or 0)
		f.BackgroundColor3 = if o.bottom or o.colors then white else (o.top or white)
		f.BackgroundTransparency = o.alpha or 0
		if o.corner then
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(o.corner, 0)
			corner.Parent = f
		end
		if o.bottom or o.colors then
			local g = Instance.new("UIGradient")
			g.Color = o.colors or ColorSequence.new(o.top, o.bottom)
			g.Rotation = o.angle or 90
			g.Parent = f
		end
		if o.line then
			local s = Instance.new("UIStroke")
			s.Color = o.lineColor or ink
			s.Thickness = math.max(1, o.line * u)
			s.Parent = f
		end
		f.Parent = frame
		return f
	end
	--- Strich von a nach b.
	function c.bar(x1, y1, x2, y2, thick, o)
		local dx, dy = x2 - x1, y2 - y1
		o.rot = math.deg(math.atan2(dy, dx))
		return c.shape((x1 + x2) / 2, (y1 + y2) / 2, math.sqrt(dx * dx + dy * dy) + thick * 0.5, thick, o)
	end
	function c.image(name, x, y, s, z, rot)
		return UI.icon(name, s * u, frame, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x / 100, y / 100),
			Rotation = rot or 0,
			ZIndex = base + z,
		})
	end
	return c
end

--- 19.12.2026 (Nutzer): überall dieselbe Glückstrank-Flasche, Farbe je Stärke (Bilder: Config/UiIcons luckPotion, luckPotion5, luckPotion10).
local POTION_ICON = { potion2 = "luckPotion", potion5 = "luckPotion5", potion10 = "luckPotion10" }
--- Schein nur auf den grossen Karten, in kleinen Feldern steht die Flasche allein.
local EFFECT_MIN_SIZE = 80

local draw = {}

local function potion(name: string, rays: boolean?, color: Color3?, stars: number?)
	draw[name] = function(c)
		if color and 100 * c.u >= EFFECT_MIN_SIZE then
			local light = UI.rays(c.frame, rays == true, c.z, color, stars or 3)
			light.AnchorPoint = Vector2.new(0.5, 0.5)
			light.Position = UDim2.fromScale(0.5, 0.55)
			light.Size = UDim2.fromScale(1.35, 1.35)
		end
		c.image(POTION_ICON[name], 50, 50, 96, 4, 0).Name = "Bottle"
	end
end
potion("potion2")
potion("potion5", false, rgb(150, 170, 255), 3)
potion("potion10", true, rgb(255, 222, 90), 5)


-- Turbo: drei Eier auf einmal, davor ein grosser Blitz
function draw.turbo(c)
	for i, y in { 36, 56, 76 } do
		local x = if i == 2 then 2 else 8
		c.bar(x, y, x + 22, y, 5.5, { top = white, corner = 0.5, line = 2.5, z = 1 })
	end
	c.image("eggRare", 30, 58, 60, 2, -14)
	c.image("eggGolden", 76, 58, 60, 2, 14)
	c.image("eggHatch", 53, 46, 78, 3, 0)
	-- Blitz unten rechts, damit die Eier frei bleiben
	local bolt = { { 82, 54, 69, 76 }, { 69, 76, 87, 74 }, { 87, 74, 72, 99 } }
	for _, p in bolt do
		c.bar(p[1], p[2], p[3], p[4], 9, { top = ink, corner = 0.15, line = 4, z = 5 })
	end
	for _, p in bolt do
		c.bar(p[1], p[2], p[3], p[4], 9, { top = rgb(255, 240, 90), corner = 0.15, z = 6 })
	end
end

-- Fossilien-Kiste: Haufen aus drei Schädeln
function draw.fossils3(c)
	c.image("currency", 26, 66, 60, 1, -12)
	c.image("currency", 76, 66, 60, 1, 12)
	c.image("currency", 51, 40, 72, 2, 0)
end

-- Grosser Haufen (sechs Stück)
function draw.fossils6(c)
	c.image("currency", 22, 74, 46, 1, -14)
	c.image("currency", 50, 77, 46, 3, 0)
	c.image("currency", 78, 74, 46, 1, 14)
	c.image("currency", 35, 50, 48, 2, -8)
	c.image("currency", 65, 50, 48, 2, 8)
	c.image("currency", 50, 25, 52, 4, 0)
end

-- Volle Schatzkiste
function draw.fossilsChest(c)
	c.image("currency", 24, 26, 46, 1, -18)
	c.image("currency", 76, 26, 46, 1, 18)
	c.image("currency", 50, 19, 50, 1, 0)
	c.image("chestGold", 50, 60, 78, 2, 0)
	c.image("currency", 20, 82, 36, 3, -12)
	c.image("currency", 80, 82, 36, 3, 12)
end

function ShopArt.has(name: string?): boolean
	return type(name) == "string" and draw[name] ~= nil
end

function ShopArt.draw(name: string, size: number, parent: Instance?, props: any?): Frame?
	local fn = draw[name]
	if fn == nil then
		return nil
	end
	local c = newCanvas(size, parent, props)
	fn(c)
	return c.frame
end

return ShopArt
