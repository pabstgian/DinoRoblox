--!nonstrict
--[[
	MeteorLoot – 3D-Beute im Meteoriten-Krater (Wunsch des Nutzers): Tränke und Gamepass sehen 3D so aus wie ihre
	UI-Icons (Config/UiIcons: potion = eckiger Erlenmeyerkolben mit Korken, pass = Ticket). Nur Teile, keine Assets.

	MeteorLoot.kinds        Luck (grün, Kleeblätter), Coins (gold, Münzen), Bones (weiß-blau, Knochen), Gamepass
	MeteorLoot.POTIONS      Farb-Vorgaben je Trank (liquid, glass, cork, aura1, aura2) – hier die Farben ändern
	MeteorLoot.buildPotion(colors, scale?)  beliebige Farben: { liquid = Color3, glass = Color3?, cork = Color3?, aura1/aura2 = Color3? }
	MeteorLoot.buildPass(scale?)            Gamepass-Ticket (golden, Stern)
	MeteorLoot.build(kind, scale?) -> Model  Pivot = Mitte, Vorderseite zeigt nach -Z, Attribut LootKind.

	Das Modell steht still; Drehen/Schweben macht der Aufrufer. Aura (Funken, Glow, Licht) hängt am Modell.
]]

local MeteorLoot = {}

MeteorLoot.kinds = { "Luck", "Coins", "Bones", "Gamepass" }

-- Partikel-Bilder: nur vorhandene UI-Icons (Config/UiIcons). Fehlt eins, bleiben die Funken.
local ICONS = {
	clover = "rbxassetid://82394411292575", -- luckBoost
	coins = "rbxassetid://140052729387639", -- coins
	bones = "rbxassetid://124247822370429", -- currency (Knochen)
}
do
	local ok, icons = pcall(function()
		return require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("UiIcons"))
	end)
	if ok and type(icons) == "table" and type(icons.assetIds) == "table" then
		ICONS.clover = icons.assetIds.luckBoost or ICONS.clover
		ICONS.coins = icons.assetIds.coins or ICONS.coins
		ICONS.bones = icons.assetIds.currency or ICONS.bones
	end
end

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local BALL, BLOCK, CYL = Enum.PartType.Ball, Enum.PartType.Block, Enum.PartType.Cylinder
-- Zylinder liegen in Roblox auf der X-Achse: stehend = um Z drehen
local UP = CFrame.Angles(0, 0, math.rad(90))

local function part(parent: Instance, name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, transparency: number?, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = parent
	return p
end

--- Flache Scheibe, Vorderseite nach -Z (Dicke thickness, Durchmesser width x height).
local function disc(parent: Instance, name: string, width: number, height: number, thickness: number, cf: CFrame, color: Color3, transparency: number?, material: Enum.Material?): Part
	return part(parent, name, CYL, Vector3.new(thickness, height, width), cf * CFrame.Angles(0, math.rad(90), 0), color, transparency, material)
end

--- Stehender Zylinder (Achse = Y).
local function column(parent: Instance, name: string, height: number, diameter: number, cf: CFrame, color: Color3, transparency: number?, material: Enum.Material?): Part
	return part(parent, name, CYL, Vector3.new(height, diameter, diameter), cf * UP, color, transparency, material)
end

--- Beliebiges Dreieck (Punkte mit gleichem Z) aus zwei Dünnen Keilen, Dicke in Z.
local function triangle(parent: Instance, name: string, a: Vector3, b: Vector3, c: Vector3, thick: number, color: Color3, material: Enum.Material?)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	for i = 1, 2 do
		local w = Instance.new("WedgePart")
		w.Name = name
		w.Color = color
		w.Material = material or Enum.Material.SmoothPlastic
		w.Anchored, w.CanCollide, w.CanQuery, w.CanTouch, w.CastShadow = true, false, false, false, false
		if i == 1 then
			w.Size = Vector3.new(thick, height, math.abs(ab:Dot(back)))
			w.CFrame = CFrame.fromMatrix((a + b) / 2, right, up, back)
		else
			w.Size = Vector3.new(thick, height, math.abs(ac:Dot(back)))
			w.CFrame = CFrame.fromMatrix((a + c) / 2, -right, up, -back)
		end
		w.Parent = parent
	end
end

--- Fünfzackiger Stern, Mitte (cx, cy), Außenradius R, Dicke in Z, Spitze nach oben. z = Mitte der Platte.
local function star(parent: Instance, name: string, cx: number, cy: number, z: number, R: number, thick: number, color: Color3, material: Enum.Material?)
	local ri = R * 0.4
	local function pt(r: number, deg: number): Vector3
		local a = math.rad(deg)
		return Vector3.new(cx + r * math.cos(a), cy + r * math.sin(a), z)
	end
	local center = Vector3.new(cx, cy, z)
	for k = 0, 4 do
		local tip = 90 + 72 * k
		local v1, v2 = pt(ri, tip - 36), pt(ri, tip + 36)
		triangle(parent, name, pt(R, tip), v1, v2, thick, color, material)
		triangle(parent, name, center, v1, v2, thick, color, material)
	end
end

-- Aura (Funken, Glow, Licht) in zwei Farben ------------------------------------------------------------

--- style: "clover" = Kleeblätter steigen auf, "coins" = Münzen steigen auf, "bones" = Knochen steigen auf, "gold" = goldene Funken steigen auf, nil = Standard.
local function addAura(model: Model, center: CFrame, size: Vector3, c1: Color3, c2: Color3, scale: number, style: string?)
	-- Tränke: Effekte halb so groß (Wunsch des Nutzers); Gamepass ("gold") bleibt wie er war.
	if style ~= "gold" then
		scale = scale * 0.5
	end
	local folder = Instance.new("Folder")
	folder.Name = "LootAura"
	local host = part(folder, "AuraHost", BLOCK, size * 0.9, center, c1, 1)

	local glow = Instance.new("ParticleEmitter")
	glow.Name = "LootGlow"
	glow.Texture = "rbxasset://textures/particles/forcefield_glow_main.dds"
	glow.Color = ColorSequence.new(c1, c2)
	glow.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3 * scale), NumberSequenceKeypoint.new(0.5, 5 * scale), NumberSequenceKeypoint.new(1, 6 * scale) })
	glow.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 1) })
	glow.Rate = 6
	glow.Lifetime = NumberRange.new(1.4, 2)
	glow.Speed = NumberRange.new(0.2, 0.5)
	glow.LightEmission = 1
	glow.LightInfluence = 0
	glow.ZOffset = -1
	glow.Parent = host

	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "LootSparkle"
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(c2, c1)
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2 * scale), NumberSequenceKeypoint.new(0.4, 0.8 * scale), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.3) })
	sparkle.Rate = 22
	sparkle.Lifetime = NumberRange.new(0.8, 1.5)
	sparkle.Speed = NumberRange.new(1 * scale, 3 * scale)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Acceleration = Vector3.new(0, 1.2 * scale, 0)
	sparkle.RotSpeed = NumberRange.new(-120, 120)
	sparkle.LightEmission = 1
	sparkle.LightInfluence = 0
	sparkle.Parent = host

	if style == "clover" or style == "coins" or style == "bones" then
		sparkle.Rate = 8
		local rise = Instance.new("ParticleEmitter")
		rise.Name = "LootRise"
		rise.Texture = if style == "clover" then ICONS.clover elseif style == "bones" then ICONS.bones else ICONS.coins
		rise.Color = ColorSequence.new(Color3.new(1, 1, 1))
		rise.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.15, 0.6 * scale), NumberSequenceKeypoint.new(0.75, 0.55 * scale), NumberSequenceKeypoint.new(1, 0) })
		rise.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0), NumberSequenceKeypoint.new(1, 1) })
		rise.Rate = 3
		rise.Lifetime = NumberRange.new(2.4, 3.2)
		rise.Speed = NumberRange.new(1.6 * scale, 2.6 * scale)
		rise.EmissionDirection = Enum.NormalId.Top
		rise.SpreadAngle = Vector2.new(22, 22)
		rise.Acceleration = Vector3.new(0, 0.4 * scale, 0)
		rise.Rotation = NumberRange.new(-25, 25)
		rise.RotSpeed = NumberRange.new(-70, 70)
		rise.LightEmission = 0.25
		rise.LightInfluence = 0
		rise.Parent = host
	elseif style == "gold" then
		sparkle.Rate = 34
		sparkle.Color = ColorSequence.new(rgb(255, 232, 130), rgb(255, 186, 40))
		local rise = Instance.new("ParticleEmitter")
		rise.Name = "LootGoldRise"
		rise.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		rise.Color = ColorSequence.new(rgb(255, 240, 150), rgb(255, 190, 40))
		rise.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.9 * scale), NumberSequenceKeypoint.new(1, 0) })
		rise.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0.1), NumberSequenceKeypoint.new(1, 1) })
		rise.Rate = 18
		rise.Lifetime = NumberRange.new(1.8, 2.8)
		rise.Speed = NumberRange.new(2 * scale, 3.6 * scale)
		rise.EmissionDirection = Enum.NormalId.Top
		rise.SpreadAngle = Vector2.new(25, 25)
		rise.RotSpeed = NumberRange.new(-150, 150)
		rise.LightEmission = 1
		rise.LightInfluence = 0
		rise.Parent = host
	end

	local light = Instance.new("PointLight")
	light.Name = "LootLight"
	light.Color = c1
	light.Brightness = 1.6
	light.Range = 12 * scale
	light.Shadows = false
	light.Parent = host

	folder.Parent = model
end

-- Trank (UI-Icon "potion": eckiger Erlenmeyerkolben, orangener Korken, hellblaues Glas, farbige Flüssigkeit) ----------

--- Farben je Trank. liquid/glass/cork frei wählbar; aura1/aura2 für Funken und Glow (Standard = liquid / hell).
MeteorLoot.POTIONS = {
	-- particle: "clover" (Glück), "coins" (Geld) – steigen als Bild auf
	Luck = { liquid = rgb(70, 215, 70), aura1 = rgb(124, 242, 90), aura2 = rgb(230, 255, 200), particle = "clover" },
	Bones = { liquid = rgb(215, 240, 250), cork = rgb(226, 208, 168), aura1 = rgb(190, 235, 255), aura2 = rgb(255, 255, 255), particle = "bones" },
	Coins = { liquid = rgb(255, 214, 60), cork = rgb(150, 90, 40), aura1 = rgb(255, 210, 63), aura2 = rgb(255, 245, 190), particle = "coins" },
}

local GLASS = rgb(190, 228, 255)
local CORK = rgb(248, 156, 30)

-- Kolben-Maße (Studs, Mitte y = 0). Konus von BODY_BOTTOM (breit) bis BODY_TOP (schmal), dann Hals, Rand, Korken.
local BODY_BOTTOM, BODY_TOP = -1.75, 0.55
local R_BOTTOM, R_TOP = 1.65, 0.52
local SLICES = 40
local NECK_TOP = 1.6
local LIQUID_LEVEL = -0.15
local WALL = 0.14

local function bodyRadius(y: number): number
	local t = (y - BODY_BOTTOM) / (BODY_TOP - BODY_BOTTOM)
	return R_BOTTOM + (R_TOP - R_BOTTOM) * t
end

function MeteorLoot.buildPotion(colors: { [string]: Color3 }, scale: number?): Model
	local liquid = colors.liquid
	local glass = colors.glass or GLASS
	local cork = colors.cork or CORK
	local model = Instance.new("Model")
	model.Name = "MeteorLoot_Potion"

	local h = (BODY_TOP - BODY_BOTTOM) / SLICES
	local liquidBright = liquid:Lerp(Color3.new(1, 1, 1), 0.35)
	local liquidDeep = liquid:Lerp(Color3.new(0, 0, 0), 0.12)
	for i = 1, SLICES do
		local y0 = BODY_BOTTOM + (i - 1) * h
		local ym = y0 + h / 2
		local r = bodyRadius(ym)
		-- unten leicht abgerundet
		if i == 1 then r = r * 0.9 end
		if i == 2 then r = r * 0.97 end
		-- Glas
		column(model, "Glass", h, r * 2, CFrame.new(0, ym, 0), glass, 0.68, Enum.Material.Glass)
		-- Flüssigkeit bis LIQUID_LEVEL
		if y0 + h <= LIQUID_LEVEL + 0.001 then
			column(model, "Liquid", h * 1.001, (r - WALL) * 2, CFrame.new(0, ym, 0), liquid, 0, Enum.Material.SmoothPlastic)
		end
	end
	-- Flüssigkeitsoberfläche (helle Kappe) auf Höhe LIQUID_LEVEL
	local topR = bodyRadius(LIQUID_LEVEL - h / 2) - WALL
	column(model, "LiquidTop", 0.06, topR * 2, CFrame.new(0, LIQUID_LEVEL + 0.03, 0), liquidBright, 0, Enum.Material.SmoothPlastic)

	-- Hals (Glas) + Kork-Stopfen im Hals
	local neckH = NECK_TOP - BODY_TOP
	column(model, "Neck", neckH, R_TOP * 2 - 0.02, CFrame.new(0, BODY_TOP + neckH / 2, 0), glass, 0.68, Enum.Material.Glass)
	column(model, "NeckRim", 0.22, 1.5, CFrame.new(0, NECK_TOP - 0.02, 0), glass:Lerp(Color3.new(1, 1, 1), 0.35), 0.15)
	column(model, "NeckRimBase", 0.1, 1.3, CFrame.new(0, NECK_TOP - 0.22, 0), glass, 0.35)
	column(model, "Plug", 0.5, 0.78, CFrame.new(0, NECK_TOP + 0.05, 0), cork:Lerp(Color3.new(0, 0, 0), 0.2))

	-- Korken: orangener Würfel mit hellerer Oberseite und Kanten
	local corkY = NECK_TOP + 0.5
	part(model, "Cork", BLOCK, Vector3.new(1.0, 0.85, 1.0), CFrame.new(0, corkY, 0), cork)
	part(model, "CorkTop", BLOCK, Vector3.new(1.0, 0.14, 1.0), CFrame.new(0, corkY + 0.5, 0), cork:Lerp(Color3.new(1, 1, 1), 0.4))
	part(model, "CorkShade", BLOCK, Vector3.new(1.02, 0.14, 1.02), CFrame.new(0, corkY - 0.35, 0), cork:Lerp(Color3.new(0, 0, 0), 0.25))

	-- Glanzlichter auf dem Glas (Vorderseite nach -Z)
	local frontR = bodyRadius(0.1) + 0.02
	-- (Bildschirm-links liegt +X, weil die Vorderseite nach -Z zeigt)
	local gy = -0.95
	local gx = bodyRadius(gy) * 0.8
	local gz = math.sqrt(math.max(bodyRadius(gy) ^ 2 - gx ^ 2, 0.01)) + 0.03
	disc(model, "Glint", 0.2, 1.15, 0.06, CFrame.new(gx, gy, -gz) * CFrame.Angles(0, math.rad(-35), math.rad(26)), Color3.new(1, 1, 1), 0.15)
	disc(model, "Glint2", 0.17, 0.17, 0.06, CFrame.new(gx * 0.92, gy + 0.85, -(gz - 0.05)), Color3.new(1, 1, 1), 0.15)
	-- helle Facette in der Flüssigkeit (wie im Icon)
	local f = bodyRadius(-1.0) - WALL
	triangle(model, "LiquidFacet", Vector3.new(-0.2, -1.55, -(f - 0.1)), Vector3.new(0.5, -0.9, -(f - 0.1)), Vector3.new(0.7, -1.55, -(f - 0.1)), 0.05, liquidBright, Enum.Material.Neon)

	-- Pivot ohne Drehung, Mitte des Körpers
	model.WorldPivot = CFrame.identity
	local cf, size = model:GetBoundingBox()
	cf = CFrame.new(cf.Position)
	model.WorldPivot = cf

	local s = scale or 1
	addAura(model, cf, size, colors.aura1 or liquid, colors.aura2 or liquidBright, s, colors.particle)
	if s ~= 1 then
		model:ScaleTo(s)
	end
	return model
end

-- Gamepass-Ticket (golden, abgerundet, Stern) ---------------------------------------------------------------

local function roundedCard(parent: Instance, name: string, w: number, h: number, t: number, rad: number, cf: CFrame, color: Color3, material: Enum.Material?)
	part(parent, name, BLOCK, Vector3.new(w - 2 * rad, h, t), cf, color, 0, material)
	part(parent, name, BLOCK, Vector3.new(w, h - 2 * rad, t), cf, color, 0, material)
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			disc(parent, name, rad * 2, rad * 2, t, cf * CFrame.new(sx * (w / 2 - rad), sy * (h / 2 - rad), 0), color, 0, material)
		end
	end
end

function MeteorLoot.buildPass(scale: number?): Model
	local model = Instance.new("Model")
	model.Name = "MeteorLoot_Gamepass"
	local W, H, T = 4.6, 2.9, 0.36
	local rim, face, panel = rgb(214, 128, 14), rgb(255, 216, 84), rgb(255, 186, 44)
	local front = -T / 2 -- Vorderseite (-Z)

	roundedCard(model, "Rim", W, H, T, 0.4, CFrame.new(0, 0, 0), rim)
	roundedCard(model, "Face", W - 0.3, H - 0.3, T + 0.08, 0.32, CFrame.new(0, 0, 0), face)

	-- Innenfeld links der Perforation
	local perfX = 1.55
	local px0, px1 = -W / 2 + 0.5, perfX - 0.3
	roundedCard(model, "Panel", px1 - px0, H - 0.9, T + 0.14, 0.25, CFrame.new((px0 + px1) / 2, 0, 0), panel)

	-- Stern mit dunklerem Rand
	local cx, cy = (px0 + px1) / 2, 0.02
	local zStar = front - 0.07 - 0.05
	star(model, "StarOutline", cx, cy, front - 0.1, 0.98, 0.06, rgb(224, 128, 8))
	star(model, "Star", cx, cy, zStar - 0.02, 0.8, 0.12, rgb(255, 232, 130), Enum.Material.Neon)

	-- Perforation (Punktreihe) und Kerben am Rand
	for i = -5, 5 do
		disc(model, "Perforation", 0.13, 0.13, T + 0.2, CFrame.new(perfX, i * 0.24, 0), rim)
	end
	for _, sy in { -1, 1 } do
		disc(model, "Notch", 0.5, 0.5, T + 0.1, CFrame.new(perfX, sy * (H / 2), 0), rim)
	end

	-- Abrissteil rechts: drei kleine Lichter
	for i = -1, 1 do
		disc(model, "StubDot", 0.22, 0.22, T + 0.16, CFrame.new((perfX + W / 2 - 0.15) / 2 + 0.05, i * 0.55, 0), rgb(255, 245, 190), 0, Enum.Material.Neon)
	end

	model.WorldPivot = CFrame.identity
	local cf, size = model:GetBoundingBox()
	cf = CFrame.new(cf.Position)
	model.WorldPivot = cf

	local s = scale or 1
	addAura(model, cf, size, rgb(255, 180, 50), rgb(255, 245, 190), s, "gold")
	if s ~= 1 then
		model:ScaleTo(s)
	end
	return model
end

function MeteorLoot.build(kind: string, scale: number?): Model
	local model
	if MeteorLoot.POTIONS[kind] ~= nil then
		model = MeteorLoot.buildPotion(MeteorLoot.POTIONS[kind], scale)
	elseif kind == "Gamepass" then
		model = MeteorLoot.buildPass(scale)
	else
		error("MeteorLoot: unbekannte Art: " .. tostring(kind))
	end
	model.Name = "MeteorLoot_" .. kind
	model:SetAttribute("LootKind", kind)
	return model
end

return MeteorLoot
