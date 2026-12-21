--!strict
--[[
	DrawUIController/VariantBackdrop.luau – krasser Hintergrund für Rainbow, Shadow, Neon und Galaxy (19.12.2026, Wunsch
	des Nutzers: "auch wenn es ein Common-Dino ist").

	VariantBackdrop.show(ctx, sprite)  Vollbild hinter dem Dino (Ebene ctx.sky), sobald die Variante erscheint (EggShow:
	                                   Knall der Verwandlung oder Endzustand nach Überspringen). Bleibt, bis die Bühne
	                                   schliesst (Reveal.dismiss leert die Ebene) oder der Dino ins Raster umzieht.
	VariantBackdrop.clear(ctx)         Vollbild weg (Umzug ins Raster)
	VariantBackdrop.cell(ctx)          kleine Fassung hinter einem Dino im Raster
	VariantBackdrop.tint(variant)      Leitfarbe oder nil

	Secret und Godly behalten ihren eigenen Himmel. Nur Bilder aus EggShow.SHEETS und der Licht-Kreis von dort.
]]

local UserInputService = game:GetService("UserInputService")

local Gui = require(script.Parent:WaitForChild("Gui") :: ModuleScript)
local Fx = require(script.Parent:WaitForChild("Fx") :: ModuleScript)

local VariantBackdrop = {}

local RADIAL = "rbxassetid://123953802071786" -- wie EggShow.RADIAL
local WHITE = Color3.new(1, 1, 1)
local MID = Vector2.new(0.5, 0.5)
--- Mitte des Dinos in der Ebene ctx.sky (1,2-mal so gross wie der Bildschirm).
local CENTER = UDim2.fromScale(0.5, 0.475)
local NAME = "VariantBackdrop"
local CELL_NAME = "VariantCell"
local rng = Random.new()
local rgb = Color3.fromRGB

type Look = {
	tint: Color3,
	sky: { Color3 }, -- oben, Mitte, unten
	skyAlpha: number,
	rays: { Color3 },
	raySpeed: number, -- Grad pro Sekunde
	glow: Color3,
}

local LOOKS: { [string]: Look } = {
	Rainbow = {
		tint = WHITE,
		sky = { rgb(120, 40, 160), rgb(40, 70, 170), rgb(20, 120, 130) },
		skyAlpha = 0.04,
		rays = { rgb(255, 70, 90), rgb(255, 170, 40), rgb(255, 240, 70), rgb(80, 240, 120), rgb(60, 190, 255), rgb(190, 90, 255) },
		raySpeed = 16,
		glow = WHITE,
	},
	Shadow = {
		tint = rgb(140, 70, 255),
		sky = { rgb(6, 2, 14), rgb(44, 12, 84), rgb(10, 3, 22) },
		skyAlpha = 0.02,
		rays = { rgb(120, 50, 230), rgb(60, 15, 130) },
		raySpeed = -9,
		glow = rgb(170, 90, 255),
	},
	Neon = {
		tint = rgb(0, 255, 170),
		sky = { rgb(6, 4, 30), rgb(50, 8, 84), rgb(4, 40, 54) },
		skyAlpha = 0.03,
		rays = { rgb(0, 255, 170), rgb(255, 50, 210), rgb(50, 210, 255) },
		raySpeed = 22,
		glow = rgb(60, 255, 190),
	},
	Galaxy = {
		tint = rgb(90, 130, 255), -- 21.12.2026: blauer (vorher violett wie Shadow)
		sky = { rgb(4, 8, 40), rgb(28, 44, 150), rgb(70, 14, 96) },
		skyAlpha = 0.02,
		rays = { rgb(90, 130, 255), rgb(255, 100, 215), rgb(90, 225, 255) },
		raySpeed = 7,
		glow = rgb(120, 160, 255),
	},
}

local function lookOf(ctx: any): (Look?, string)
	local variant = tostring(ctx.card.variant)
	return LOOKS[variant], variant
end

function VariantBackdrop.tint(variant: string?): Color3?
	local look = if variant then LOOKS[variant] else nil
	return if look then look.tint else nil
end

local function loop(root: Instance, fn: (elapsed: number) -> ())
	local t = 0
	Fx.addUpdater(function(dt: number): boolean
		if root.Parent == nil then
			return false
		end
		t += dt
		fn(t)
		return true
	end)
end

--- Drehende Strahlen: lange Balken durch die Mitte mit weichen Kanten.
local function rays(parent: Instance, colors: { Color3 }, size: number, count: number, width: number, alpha: number, speed: number, position: UDim2, zIndex: number): Frame
	local holder: Frame = Gui.new("Frame", {
		Name = "Rays",
		AnchorPoint = MID,
		Position = position,
		Size = UDim2.fromScale(size, size),
		BackgroundTransparency = 1,
		ZIndex = zIndex,
		Parent = parent,
	})
	Gui.new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height, Parent = holder })
	local fade = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 1 - alpha),
		NumberSequenceKeypoint.new(1, 1),
	})
	for i = 1, count do
		local beam: Frame = Gui.new("Frame", {
			AnchorPoint = MID,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(if i % 2 == 0 then width * 0.55 else width, 1),
			Rotation = (i - 1) * 180 / count,
			BackgroundColor3 = colors[(i - 1) % #colors + 1],
			BorderSizePixel = 0,
			Parent = holder,
		})
		Gui.new("UIGradient", { Transparency = fade, Parent = beam })
	end
	loop(holder, function(t: number)
		holder.Rotation = t * speed
	end)
	return holder
end

local function glow(parent: Instance, color: Color3, size: number, alpha: number, position: UDim2, zIndex: number): ImageLabel
	local image: ImageLabel = Gui.new("ImageLabel", {
		Name = "Glow",
		AnchorPoint = MID,
		Position = position,
		Size = UDim2.fromScale(size, size),
		BackgroundTransparency = 1,
		Image = RADIAL,
		ImageColor3 = color,
		ImageTransparency = 1 - alpha,
		ZIndex = zIndex,
		Parent = parent,
	})
	Gui.new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height, Parent = image })
	return image
end

--- Funkelnde Sterne über die ganze Fläche.
local function stars(parent: Instance, count: number, colors: { Color3 }, zIndex: number)
	local list: { { frame: Frame, phase: number, rate: number } } = {}
	for i = 1, count do
		local px = rng:NextInteger(2, 6)
		local star: Frame = Gui.new("Frame", {
			Name = "Star",
			AnchorPoint = MID,
			Position = UDim2.fromScale(rng:NextNumber(0.02, 0.98), rng:NextNumber(0.02, 0.98)),
			Size = UDim2.fromOffset(px, px),
			Rotation = 45,
			BackgroundColor3 = colors[(i - 1) % #colors + 1],
			BorderSizePixel = 0,
			ZIndex = zIndex,
			Parent = parent,
		})
		table.insert(list, { frame = star, phase = rng:NextNumber(0, math.pi * 2), rate = rng:NextNumber(1.5, 5) })
	end
	loop(parent, function(t: number)
		for _, star in list do
			star.frame.BackgroundTransparency = 0.45 + 0.45 * math.sin(t * star.rate + star.phase)
		end
	end)
end

--- Neon-Boden: Linien laufen auf den Betrachter zu, Fächer zum Horizont.
local function neonFloor(parent: Instance, zIndex: number)
	local horizon = 0.7
	local lines: { Frame } = {}
	for i = 1, 8 do
		lines[i] = Gui.new("Frame", {
			Name = "GridLine",
			AnchorPoint = MID,
			Size = UDim2.new(1, 0, 0, 2),
			BackgroundColor3 = if i % 2 == 0 then rgb(255, 50, 210) else rgb(0, 255, 190),
			BorderSizePixel = 0,
			ZIndex = zIndex,
			Parent = parent,
		})
	end
	for i = -5, 5 do
		local pivot: Frame = Gui.new("Frame", {
			Name = "GridFan",
			AnchorPoint = MID,
			Position = UDim2.fromScale(0.5, horizon),
			Size = UDim2.fromScale(2.6, 2.6),
			BackgroundTransparency = 1,
			Rotation = i * 14,
			ZIndex = zIndex,
			Parent = parent,
		})
		Gui.new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height, Parent = pivot })
		Gui.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0, 2, 0.5, 0),
			BackgroundColor3 = rgb(50, 210, 255),
			BackgroundTransparency = 0.45,
			BorderSizePixel = 0,
			Parent = pivot,
		})
	end
	loop(parent, function(t: number)
		for i, line in lines do
			local u = (t * 0.16 + i / #lines) % 1
			line.Position = UDim2.fromScale(0.5, horizon + (1 - horizon) * u ^ 2.2)
			line.Size = UDim2.new(1, 0, 0, 1 + math.floor(u * 5))
			line.BackgroundTransparency = 0.85 - 0.65 * u
		end
	end)
end

type SpriteFn = (parent: GuiObject, key: string, opts: any) -> ImageLabel

--- Vollbild-Hintergrund der Variante. Mehrfach aufrufbar (baut nur einmal).
function VariantBackdrop.show(ctx: any, sprite: SpriteFn)
	local look, variant = lookOf(ctx)
	local sky: Frame? = ctx.sky
	if look == nil or not ctx.spotlight or sky == nil or sky:FindFirstChild(NAME) then
		return
	end
	if ctx.card.rarity == "Secret" or ctx.card.rarity == "Godly" then
		return
	end
	local few = UserInputService.TouchEnabled -- Handy: weniger Teile
	local root: Frame = Gui.new("Frame", {
		Name = NAME,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = sky,
	})
	local gradient: UIGradient = Gui.gradient(root, ColorSequence.new({
		ColorSequenceKeypoint.new(0, look.sky[1]),
		ColorSequenceKeypoint.new(0.5, look.sky[2]),
		ColorSequenceKeypoint.new(1, look.sky[3]),
	}), 90)
	Gui.tween(root, 0.35, { BackgroundTransparency = look.skyAlpha })

	local beams = rays(root, look.rays, 2.3, if few then 9 else 12, 0.13, if variant == "Rainbow" then 0.85 elseif variant == "Galaxy" then 0.35 else 0.6, look.raySpeed, CENTER, 2)
	local grow: UIScale = Gui.new("UIScale", { Scale = 0.1, Parent = beams })
	Gui.tween(grow, 0.6, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local light = glow(root, look.glow, 1.1, 0.75, CENTER, 4)
	loop(light, function(t: number)
		local s = 1.1 + 0.07 * math.sin(t * 2.4)
		light.Size = UDim2.fromScale(s, s)
	end)

	if variant == "Rainbow" then
		loop(root, function(t: number)
			gradient.Rotation = 90 + t * 30
			light.ImageColor3 = Color3.fromHSV((t * 0.3) % 1, 0.45, 1)
		end)
		Fx.loopEmit(root, if few then 0.16 else 0.09, {
			count = 2, color = function() return Color3.fromHSV(rng:NextNumber(), 0.8, 1) end,
			area = { 0, -0.05, 1, 0 }, angle = { 75, 105 }, speed = { 0.2, 0.45 }, life = { 2, 3 },
			size = { 0.01, 0.022 }, shape = "square", spin = { -240, 240 }, zIndex = 5,
		})
	elseif variant == "Shadow" then
		sprite(root, "wisps", { size = 1.7, position = CENTER, color = rgb(150, 80, 255), transparency = 0.45, loop = true, zIndex = 3 })
		for _, x in { 0.2, 0.8 } do
			sprite(root, "flame", { size = 0.75, anchor = Vector2.new(0.5, 1), position = UDim2.fromScale(x, 0.95), color = rgb(150, 70, 255), transparency = 0.1, loop = true, zIndex = 4 })
		end
		Fx.loopEmit(root, if few then 0.22 else 0.12, {
			count = 2, color = function() return rgb(rng:NextInteger(30, 80), 10, rng:NextInteger(70, 140)) end,
			area = { 0, 0.85, 1, 1 }, angle = { -115, -65 }, speed = { 0.12, 0.3 }, life = { 1.8, 3 },
			size = { 0.03, 0.06 }, grow = 2, alpha = 0.28, zIndex = 5,
		})
		Fx.loopEmit(root, if few then 0.2 else 0.1, {
			count = 1, color = rgb(200, 140, 255), area = { 0.05, 0.6, 0.95, 1 }, angle = { -110, -70 },
			speed = { 0.15, 0.35 }, life = { 1, 2 }, size = { 0.005, 0.012 }, shape = "diamond", twinkle = 9, zIndex = 6,
		})
	elseif variant == "Neon" then
		neonFloor(root, 3)
		local colors = look.rays
		local nextBolt = 0
		loop(root, function(t: number)
			if t >= nextBolt then
				nextBolt = t + rng:NextNumber(0.25, 0.6) * (if few then 1.6 else 1)
				local left = rng:NextNumber() < 0.5
				local x = if left then rng:NextNumber(0.1, 0.3) else rng:NextNumber(0.7, 0.9)
				sprite(root, "electric", { size = rng:NextNumber(0.35, 0.6), position = UDim2.fromScale(x, rng:NextNumber(0.15, 0.65)), color = colors[rng:NextInteger(1, #colors)], zIndex = 5 })
			end
		end)
		Fx.loopEmit(root, if few then 0.14 else 0.07, {
			count = 1, color = function() return colors[rng:NextInteger(1, #colors)] end,
			area = { 0, 1, 1, 1.05 }, angle = { -92, -88 }, speed = { 0.6, 1.2 }, life = { 0.8, 1.4 },
			size = { 0.008, 0.014 }, shape = "streak", zIndex = 5,
		})
	else -- Galaxy
		stars(root, if few then 34 else 70, { WHITE, rgb(255, 190, 240), rgb(170, 210, 255) }, 3)
		-- Spirale: zwei Arme aus weichen Lichtern, dreht langsam
		local spiral: Frame = Gui.new("Frame", {
			Name = "Spiral", AnchorPoint = MID, Position = CENTER, Size = UDim2.fromScale(1.25, 1.25),
			BackgroundTransparency = 1, ZIndex = 3, Parent = root,
		})
		Gui.new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height, Parent = spiral })
		local steps = if few then 9 else 14
		for arm = 0, 1 do
			for i = 1, steps do
				local u = i / steps
				local angle = arm * math.pi + u * 4.2
				local radius = 0.08 + 0.42 * u
				glow(spiral, rgb(255, 150, 235):Lerp(rgb(80, 140, 255), u), 0.34 - 0.14 * u, 0.75 - 0.35 * u,
					UDim2.fromScale(0.5 + radius * math.cos(angle), 0.5 + radius * math.sin(angle)), 1)
			end
		end
		loop(spiral, function(t: number)
			spiral.Rotation = t * -18
		end)
		glow(root, rgb(255, 90, 200), 0.9, 0.45, UDim2.fromScale(0.2, 0.25), 2)
		glow(root, rgb(70, 130, 255), 1, 0.45, UDim2.fromScale(0.82, 0.72), 2)
		Fx.loopEmit(root, 0.7, {
			count = 1, color = WHITE, area = { 0.2, 0, 1, 0.35 }, angle = { 148, 156 }, speed = { 1, 1.6 },
			life = { 0.5, 0.8 }, size = { 0.014, 0.022 }, shape = "streak", zIndex = 5,
		})
	end
end

function VariantBackdrop.clear(ctx: any)
	local sky: Frame? = ctx.sky
	local old = if sky then sky:FindFirstChild(NAME) else nil
	if old then
		old:Destroy()
	end
end

--- Kleine Fassung hinter dem Dino im Raster.
function VariantBackdrop.cell(ctx: any)
	local look = lookOf(ctx)
	local back: Frame? = ctx.holderBack
	if look == nil or ctx.spotlight or back == nil or back.Parent == nil or back:FindFirstChild(CELL_NAME) then
		return
	end
	local root: Frame = Gui.new("Frame", {
		Name = CELL_NAME,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = back,
	})
	local middle = UDim2.fromScale(0.5, 0.5)
	glow(root, look.glow, 1.35, 0.7, middle, 1)
	rays(root, look.rays, 1.3, 8, 0.08, 0.7, look.raySpeed * 2, middle, 2)
end

return VariantBackdrop
