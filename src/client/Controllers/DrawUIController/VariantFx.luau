--!strict
--[[
	DrawUIController/VariantFx.luau – Varianten-Effekte (Agent 25).

	Die Variante kommt als zusätzlicher Effekt auf die Zieh-Animation obendrauf (Prompt, "Varianten").
	Das Modell selbst färbt DinoBuilder.applyVariant (nur Farbe/Material). Hier kommen die 2D-Effekte dazu,
	die im ViewportFrame nicht gehen (Partikel), und ein Rahmen in der Varianten-Farbe:

	| Variante | Effekt hier                                                        |
	|----------|--------------------------------------------------------------------|
	| Gold     | goldene Glitzerfunken, Gold-Rahmen mit Schimmer                     |
	| Diamond  | weiss-blaue Funkel-Sterne, Glanz-Streifen über die Karte            |
	| Shadow   | schwarzer Rauch um die Karte, dunkler Rahmen                        |
	| Neon     | pulsierende Leuchtlinien an den Kartenkanten                        |
	| Galaxy   | Sterne in der Karte, Nebel-Rahmen                                   |
	| Rainbow  | ständiger Farbwechsel (DinoBuilder.setHueShift in CardView.step),  |
	|          | Regenbogen-Rahmen und bunte Funken                                  |

	VariantFx.apply(ctx)  einmal nach dem Aufdecken; alles bleibt, bis die Karte zerstört wird.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Gui = require(script.Parent:WaitForChild("Gui") :: ModuleScript)
local Fx = require(script.Parent:WaitForChild("Fx") :: ModuleScript)

local Config: any = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)

local VariantFx = {}

local rng = Random.new()

local NEON_A = Color3.fromRGB(0, 255, 170)
local NEON_B = Color3.fromRGB(255, 50, 210)

--- Rahmen um die Karte (hinter der Karte, etwas grösser) mit wanderndem Farbverlauf.
local function ring(layer: Frame, color: Color3, sequence: ColorSequence?, rotate: boolean): (Frame, UIStroke)
	local frame: Frame = Gui.new("Frame", {
		Name = "VariantRing",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1.06, 1.045),
		BackgroundTransparency = 1,
		Parent = layer,
	})
	-- 12.12.2026 (Wunsch des Nutzers): Ei-Kino hat keine Karte mehr, darum ovaler Ring um den Dino statt Rechteck
	local oval = Instance.new("UICorner")
	oval.CornerRadius = UDim.new(0.5, 0)
	oval.Parent = frame
	local stroke = Gui.stroke(frame, Color3.new(1, 1, 1), 5, 0)
	local gradient = Gui.gradient(stroke, sequence or ColorSequence.new({
		ColorSequenceKeypoint.new(0, color),
		ColorSequenceKeypoint.new(0.45, color),
		ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.55, color),
		ColorSequenceKeypoint.new(1, color),
	}), 30)
	local time = 0
	Fx.addUpdater(function(dt: number): boolean
		if frame.Parent == nil then
			return false
		end
		time += dt
		if rotate then
			gradient.Rotation = (time * 80) % 360
		else
			gradient.Offset = Vector2.new(((time * 0.6) % 2) - 1, 0)
		end
		local abs = layer.AbsoluteSize
		stroke.Thickness = math.clamp(abs.X * 0.02, 2, 8)
		return true
	end)
	return frame, stroke
end

--- Kurzer Schriftzug über der Karte ("GOLD-VARIANTE!"), Roblox-Stil: weiss mit Varianten-Verlauf und dickem
--- dunklem Rand, leicht schräg.
local function intro(ctx: any, color: Color3, rainbow: boolean)
	local text = string.upper(tostring(ctx.card.variantName or ctx.card.variant)) .. "-VARIANTE!"
	local label = Gui.label({
		Name = "VariantTitle",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, -0.015),
		Size = UDim2.fromScale(1.3, 0.095),
		Rotation = 3,
		Text = text,
		TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Settings.fontTitle,
		ZIndex = 10,
		Parent = ctx.holderFront,
	})
	Gui.textSize(label, 44, 8)
	Gui.outline(label, 3)
	Gui.gradient(
		label,
		if rainbow
			then Gui.rainbowSequence()
			else ColorSequence.new(Gui.lighten(color, 0.6), color),
		if rainbow then 0 else 90
	)
	local scale: UIScale = Gui.new("UIScale", { Scale = 0.3, Parent = label })
	Gui.tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end

local function burst(layer: Frame, colorFn: () -> Color3, count: number)
	Fx.emit(layer, {
		count = count,
		color = colorFn,
		area = { 0.45, 0.4, 0.55, 0.5 },
		speed = { 0.4, 1.0 },
		life = { 0.5, 1.1 },
		size = { 0.015, 0.035 },
		gravity = Vector2.new(0, 0.5),
		shape = "diamond",
		spin = { -270, 270 },
	})
end

local function sparkleLoop(layer: Frame, interval: number, colorFn: () -> Color3, size: { number }?)
	Fx.loopEmit(layer, interval, {
		count = 1,
		color = colorFn,
		area = { 0.02, 0.02, 0.98, 0.98 },
		speed = { 0, 0.03 },
		life = { 0.5, 1.0 },
		size = size or { 0.018, 0.034 },
		shape = "diamond",
		twinkle = 16,
		spin = { -90, 90 },
		zIndex = 6,
	})
end

local APPLY: { [string]: (ctx: any, color: Color3) -> () } = {}

APPLY.Gold = function(ctx: any, color: Color3)
	ring(ctx.holderBack, color, nil, false)
	sparkleLoop(ctx.holderFront, 0.16, function()
		return if rng:NextNumber() < 0.7 then color else Color3.fromRGB(255, 250, 220)
	end)
end

APPLY.Diamond = function(ctx: any, color: Color3)
	ring(ctx.holderBack, color, nil, false)
	sparkleLoop(ctx.holderFront, 0.12, function()
		return if rng:NextNumber() < 0.5 then Color3.new(1, 1, 1) else color
	end, { 0.02, 0.045 })
	-- Glanz-Streifen läuft regelmässig über die Karte
	local clip: Frame = Gui.new("Frame", {
		Name = "Glint",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 5,
		Parent = ctx.holderFront,
	})
	local glint: Frame = Gui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(-0.3, 0.5),
		Size = UDim2.fromScale(0.3, 1.2),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		Parent = clip,
	})
	Gui.gradient(glint, nil, 0, NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	}))
	local time = 0
	Fx.addUpdater(function(dt: number): boolean
		if clip.Parent == nil then
			return false
		end
		time = (time + dt) % 2.4
		local t = math.clamp(time / 0.9, 0, 1)
		glint.Position = UDim2.fromScale(-0.3 + t * 1.6, 0.5)
		return true
	end)
end

APPLY.Shadow = function(ctx: any, _color: Color3)
	ring(ctx.holderBack, Color3.fromRGB(70, 40, 100), nil, false)
	local smoke = function(): Color3
		return Color3.fromRGB(rng:NextInteger(10, 30), rng:NextInteger(5, 20), rng:NextInteger(20, 40))
	end
	Fx.loopEmit(ctx.holderBack, 0.1, {
		count = 1,
		color = smoke,
		area = { -0.08, 0.3, 1.08, 1.05 },
		angle = { -100, -80 },
		speed = { 0.04, 0.12 },
		life = { 1.6, 2.6 },
		size = { 0.07, 0.13 },
		grow = 2.2,
		alpha = 0.85, -- 12.12.2026 (Wunsch des Nutzers): dichterer schwarzer Rauch (vorher 0.6)
		fadeIn = 0.3,
		fadeOut = 0.5,
	})
	Fx.loopEmit(ctx.holderFront, 0.22, {
		count = 1,
		color = smoke,
		area = { -0.05, 0.85, 1.05, 1.05 },
		angle = { -100, -80 },
		speed = { 0.03, 0.08 },
		life = { 1.4, 2.2 },
		size = { 0.06, 0.1 },
		grow = 2,
		alpha = 0.3,
		fadeIn = 0.3,
		fadeOut = 0.5,
	})
end

APPLY.Neon = function(ctx: any, color: Color3)
	ring(ctx.holderBack, color, ColorSequence.new({
		ColorSequenceKeypoint.new(0, NEON_A),
		ColorSequenceKeypoint.new(0.5, NEON_B),
		ColorSequenceKeypoint.new(1, NEON_A),
	}), true)
	-- Leuchtlinien an den Kanten
	local lines: { Frame } = {}
	local specs = {
		{ UDim2.fromScale(0.5, 0.005), UDim2.fromScale(0.86, 0.012) },
		{ UDim2.fromScale(0.5, 0.995), UDim2.fromScale(0.86, 0.012) },
		{ UDim2.fromScale(0.005, 0.5), UDim2.fromScale(0.018, 0.86) },
		{ UDim2.fromScale(0.995, 0.5), UDim2.fromScale(0.018, 0.86) },
		{ UDim2.fromScale(0.5, 0.585), UDim2.fromScale(0.9, 0.006) },
	}
	for index, spec in specs do
		local line: Frame = Gui.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = spec[1],
			Size = spec[2],
			BackgroundColor3 = if index % 2 == 0 then NEON_B else NEON_A,
			BorderSizePixel = 0,
			ZIndex = 6,
			Parent = ctx.holderFront,
		})
		Gui.round(line)
		table.insert(lines, line)
	end
	local time = 0
	local holder = ctx.holderFront
	Fx.addUpdater(function(dt: number): boolean
		if holder.Parent == nil then
			return false
		end
		time += dt
		for index, line in lines do
			local wave = 0.5 + 0.5 * math.sin(time * 4 + index * 1.3)
			line.BackgroundTransparency = 0.05 + 0.65 * (1 - wave)
			line.BackgroundColor3 = NEON_A:Lerp(NEON_B, 0.5 + 0.5 * math.sin(time * 1.5 + index))
		end
		return true
	end)
end

APPLY.Galaxy = function(ctx: any, color: Color3)
	ring(ctx.holderBack, color, ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(90, 40, 200)),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(40, 120, 255)),
		ColorSequenceKeypoint.new(0.7, Color3.fromRGB(230, 80, 220)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(90, 40, 200)),
	}), true)
	-- Sterne in der Karte
	Fx.loopEmit(ctx.holderFront, 0.07, {
		count = 1,
		color = function()
			local roll = rng:NextNumber()
			if roll < 0.7 then
				return Color3.new(1, 1, 1)
			elseif roll < 0.85 then
				return Color3.fromRGB(170, 200, 255)
			end
			return Color3.fromRGB(255, 190, 250)
		end,
		area = { 0.03, 0.03, 0.97, 0.97 },
		speed = { 0, 0.01 },
		life = { 1.2, 2.4 },
		size = { 0.005, 0.012 },
		twinkle = 7,
		alpha = 0.95,
		zIndex = 6,
	})
	-- Sternschnuppe ab und zu
	Fx.loopEmit(ctx.holderFront, 1.6, {
		count = 1,
		color = Color3.new(1, 1, 1),
		area = { 0.1, 0.05, 0.6, 0.3 },
		angle = { 25, 40 },
		speed = { 0.8, 1.1 },
		life = { 0.4, 0.6 },
		size = { 0.006, 0.009 },
		shape = "streak",
		zIndex = 6,
	})
end

APPLY.Rainbow = function(ctx: any, _color: Color3)
	ring(ctx.holderBack, Color3.new(1, 1, 1), Gui.rainbowSequence(), true)
	sparkleLoop(ctx.holderFront, 0.1, function()
		return Color3.fromHSV(rng:NextNumber(), 0.8, 1)
	end)
end

---------------------------------------------------------------------------
-- 12.12.2026 (Wunsch des Nutzers): eigene Varianten-Show nach dem Schlüpfen ("man checkt fast nicht, dass es
-- Gold/Shiny/Rainbow ist"). Je seltener (Config.Variants order), desto krasser:
--   Gold     Gold-Blitz, 1 Ring, Funken, Banner
--   Shiny    + kurzer Freeze, 2 Ringe, weisser Blitz
--   Rainbow  + Regenbogen-Strahlen, mehr Funken
--   Shadow   + Bildschirm wird schwarz, violette Blitze schlagen ein, schwarzer Rauch
--   Neon     + Stroboskop grün/pink, 3 Ringe
--   Galaxy   + Weltall-Himmel mit Sternenfeld, 3 Ringe, grösster Ruck
-- Sound folgt später (Nutzer macht die Sounds selbst). Bei Mehrfach-Ziehen im Raster nur die kleine Version.
---------------------------------------------------------------------------
local SHOW: { [string]: { [string]: any } } = {
	Gold = { flash = 0.5, freeze = 0, rings = 1, rays = false, shake = 6, burst = 40 },
	Diamond = { flash = 0.7, freeze = 0.08, rings = 2, rays = false, shake = 8, burst = 50 },
	Rainbow = { flash = 0.75, freeze = 0.1, rings = 2, rays = true, shake = 10, burst = 64 },
	Shadow = { flash = 0.85, freeze = 0.14, rings = 2, rays = true, shake = 13, burst = 64, dark = true, lightning = 4 },
	Neon = { flash = 0.85, freeze = 0.14, rings = 3, rays = true, shake = 15, burst = 76, strobe = 4 },
	Galaxy = { flash = 1, freeze = 0.2, rings = 3, rays = true, shake = 18, burst = 96, space = true },
}

local BANNER: { [string]: ColorSequence } = {
	Gold = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 250, 215)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 205, 50)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(215, 140, 20)),
	}),
	Diamond = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(190, 245, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(90, 200, 255)),
	}),
	Shadow = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(225, 190, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(150, 70, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 20, 110)),
	}),
	Neon = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 255, 170)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(200, 255, 240)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 50, 210)),
	}),
	Galaxy = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(120, 180, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(170, 100, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 110, 230)),
	}),
}

local function variantColorFn(variant: string, color: Color3): () -> Color3
	if variant == "Rainbow" then
		return function()
			return Color3.fromHSV(rng:NextNumber(), 0.8, 1)
		end
	elseif variant == "Neon" then
		return function()
			return if rng:NextNumber() < 0.5 then NEON_A else NEON_B
		end
	elseif variant == "Galaxy" then
		return function()
			local r = rng:NextNumber()
			return if r < 0.5 then Color3.new(1, 1, 1) elseif r < 0.75 then Color3.fromRGB(150, 110, 255) else Color3.fromRGB(255, 140, 235)
		end
	elseif variant == "Shadow" then
		return function()
			return if rng:NextNumber() < 0.55 then Color3.fromRGB(170, 90, 255) else Color3.fromRGB(14, 6, 24)
		end
	end
	return function()
		return Gui.lighten(color, rng:NextNumber(0, 0.6))
	end
end

--- Runder, weicher Schein hinter dem Dino (bleibt, bis der Platz verschwindet).
local function roundGlow(layer: GuiObject, color: Color3, scale: number)
	local holder = Fx.glow(layer, color, scale, 0.5)
	for _, d in holder:GetDescendants() do
		if d:IsA("UICorner") then
			d.CornerRadius = UDim.new(0.5, 0)
		end
	end
end

local function bigShow(ctx: any, variant: string, color: Color3, isRainbow: boolean)
	local cfg = SHOW[variant]
	if cfg == nil then
		return
	end
	local holder = ctx.holder
	local function alive(): boolean
		return holder ~= nil and holder.Parent ~= nil
	end
	local fast = ctx.skipped == true
	local main = if variant == "Shadow" then Color3.fromRGB(150, 70, 255) elseif isRainbow then Color3.fromHSV(rng:NextNumber(), 0.8, 1) else color
	local colorFn = variantColorFn(variant, color)

	-- 1) Freeze + Blitz in der Variantenfarbe (Shadow: erst schwarz)
	if cfg.dark then
		Fx.flash(ctx.fxFront, Color3.new(0, 0, 0), 0.6, 0.9)
		Gui.tween(ctx.bg, 0.2, { BackgroundTransparency = 0.12 })
	elseif cfg.space then
		ctx.sky.BackgroundColor3 = Color3.fromRGB(14, 6, 42)
		Gui.tween(ctx.sky, 0.35, { BackgroundTransparency = 0.15 })
		Fx.flash(ctx.fxFront, Color3.new(1, 1, 1), 0.7, cfg.flash)
	else
		Fx.flash(ctx.fxFront, Gui.lighten(main, 0.35), 0.55, cfg.flash)
	end
	if cfg.freeze > 0 and not fast then
		Fx.timeScale = 0.03
		task.wait(cfg.freeze)
		Fx.timeScale = 1
	end
	if not alive() then
		return
	end
	if cfg.dark then
		Fx.flash(ctx.fxFront, main, 0.45, 0.55)
	end

	-- 2) Weltall: Sternenfeld über den ganzen Bildschirm (Galaxy)
	if cfg.space then
		local space: Frame = Gui.new("Frame", { Name = "VariantSpace", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = ctx.fxBack })
		Fx.loopEmit(space, 0.05, {
			count = 2,
			color = colorFn,
			area = { 0, 0, 1, 1 },
			speed = { 0, 0.02 },
			life = { 1.2, 2.4 },
			size = { 0.004, 0.011 },
			twinkle = 8,
			zIndex = 2,
		})
		Fx.loopEmit(space, 0.5, {
			count = 1,
			color = Color3.new(1, 1, 1),
			area = { 0, 0, 0.7, 0.4 },
			angle = { 20, 40 },
			speed = { 1, 1.4 },
			life = { 0.5, 0.7 },
			size = { 0.006, 0.009 },
			shape = "streak",
			zIndex = 2,
		})
	end

	-- 3) Strahlen hinter dem Dino (bleiben)
	if cfg.rays then
		local rayColor = if variant == "Shadow" then Color3.fromRGB(110, 40, 200) else main
		local rayFn: ((number, number) -> Color3)? = nil
		if isRainbow then
			rayFn = function(index: number, time: number): Color3
				return Color3.fromHSV((time * 0.3 + index / 12) % 1, 0.75, 1)
			end
		elseif variant == "Neon" then
			rayFn = function(index: number, _time: number): Color3
				return if index % 2 == 0 then NEON_A else NEON_B
			end
		elseif variant == "Galaxy" then
			local galaxyRays = { Color3.fromRGB(150, 110, 255), Color3.fromRGB(80, 160, 255), Color3.fromRGB(255, 120, 230) }
			rayFn = function(index: number, _time: number): Color3
				return galaxyRays[(index % 3) + 1]
			end
		end
		Fx.rays(ctx.holderBack, rayColor, 12, 28, if variant == "Shadow" then 0.6 else 0.45, rayFn)
	end
	roundGlow(ctx.holderBack, if variant == "Shadow" then Color3.fromRGB(110, 30, 220) else main, 1.1 + 0.03 * cfg.shake)

	-- 4) Ringe (Schockwellen)
	for i = 1, cfg.rings do
		if not alive() then
			return
		end
		local ringColor = if isRainbow then Color3.fromHSV((i * 0.33) % 1, 0.8, 1)
			elseif variant == "Neon" then (if i % 2 == 0 then NEON_B else NEON_A)
			else main
		Fx.shockwave(ctx.fxFront, ringColor, 0.75, 2 + i * 0.7, Vector2.new(0.5, 0.47))
		if i == 1 then
			-- 5) Ruck + Partikelsturm aus der Mitte
			if not fast then
				Fx.shake(ctx.root, cfg.shake, 0.5)
			end
			Fx.emit(ctx.fxFront, {
				count = cfg.burst,
				color = colorFn,
				area = { 0.44, 0.38, 0.56, 0.56 },
				speed = { 0.5, 1.5 },
				life = { 0.7, 1.4 },
				size = { 0.008, 0.026 },
				gravity = Vector2.new(0, 0.35),
				shape = "diamond",
				spin = { -300, 300 },
				zIndex = 30,
			})
			-- 6) Banner gross in der Variantenfarbe
			local name = string.upper(tostring(ctx.card.variantName or variant)) .. "!"
			-- ohne Seltenheits-Titel oben (RarityShow.title liegt schon im titleLayer) ganz oben, sonst darunter
			local titleShown = ctx.titleLayer ~= nil and #ctx.titleLayer:GetChildren() > 0
			local banner = Fx.bigText(ctx.titleLayer, name, main, if titleShown then 0.2 else 0.09, if isRainbow then Gui.rainbowSequence() else BANNER[variant])
			if variant == "Shadow" then
				local outline = banner:FindFirstChildOfClass("UIStroke")
				if outline then
					outline.Color = Color3.fromRGB(10, 4, 18)
				end
			end
		end
		task.wait(0.12)
	end

	-- 7) Shadow: violette Blitze schlagen ein
	for i = 1, (cfg.lightning or 0) do
		if not alive() then
			return
		end
		local x = rng:NextNumber(0.2, 0.8)
		Fx.lightning(ctx.fxFront, Vector2.new(x, -0.02), Vector2.new(0.5 + rng:NextNumber(-0.06, 0.06), 0.48), Color3.fromRGB(190, 120, 255), 0.3)
		Fx.flash(ctx.fxFront, Color3.fromRGB(120, 50, 220), 0.2, 0.3)
		task.wait(0.11)
	end

	-- 8) Neon: Stroboskop grün/pink
	for i = 1, (cfg.strobe or 0) do
		if not alive() then
			return
		end
		Fx.flash(ctx.fxFront, if i % 2 == 0 then NEON_B else NEON_A, 0.12, 0.45)
		task.wait(0.09)
	end

	-- Abdunkeln langsam zurück (Shadow), Weltall bleibt bis zum Schliessen
	if cfg.dark and alive() then
		task.wait(0.6)
		if alive() then
			Gui.tween(ctx.bg, 0.8, { BackgroundTransparency = 0.35 })
		end
	end
end

--- Varianten-Effekt auf die aufgedeckte Karte legen (einmal pro Karte).
function VariantFx.apply(ctx: any)
	local variant = ctx.card.variant
	if type(variant) ~= "string" or variant == "None" or ctx.variantApplied then
		return
	end
	ctx.variantApplied = true
	local def = Config.Variants.get(variant)
	local color: Color3 = if def then def.color else Color3.new(1, 1, 1)
	local order = if def then def.order else 1
	local isRainbow = variant == "Rainbow"

	-- 12.12.2026 (Wunsch des Nutzers): grosse Show bei der Einzelkarte in der Bildmitte, sonst der kleine Schriftzug
	if ctx.spotlight then
		task.spawn(function()
			local ok, err = pcall(bigShow, ctx, variant, color, isRainbow)
			Fx.timeScale = 1
			if not ok then
				warn("[DrawUI] Varianten-Show: " .. tostring(err))
			end
		end)
	else
		intro(ctx, if variant == "Shadow" then Color3.fromRGB(200, 170, 255) else color, isRainbow)
	end
	Gui.playSound(if order >= 4 then "variantRare" else "variant", 0.9)
	burst(ctx.holderFront, function()
		if isRainbow then
			return Color3.fromHSV(rng:NextNumber(), 0.8, 1)
		end
		return Gui.lighten(color, rng:NextNumber(0, 0.5))
	end, 14 + order * 6)

	local fn = APPLY[variant]
	if fn then
		fn(ctx, color)
	end
end

return VariantFx
