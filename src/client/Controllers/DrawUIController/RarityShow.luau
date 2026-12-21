--!strict
--[[
	DrawUIController/RarityShow.luau – die 7 Zieh-Animationen (Agent 25). Je seltener, desto krasser
	(Prompt, Abschnitt "Seltenheiten"):

	| Seltenheit   | Show                                                                        | Dauer* |
	|--------------|-----------------------------------------------------------------------------|--------|
	| Gewöhnlich   | Die Karte dreht sich                                                        | ~1 s   |
	| Ungewöhnlich | Grünes Leuchten                                                             | ~1,8 s |
	| Selten       | Blauer Strahl mit Sound                                                     | ~2,6 s |
	| Episch       | Bildschirm wird dunkel, lila Blitze                                         | ~3,8 s |
	| Legendär     | Goldstrahl, Kamerawackeln, Zeitlupe, Brüllen                                | ~5,5 s |
	| Mythisch     | Himmel wird rot, Meteor schlägt ein, der Dino steigt aus dem Krater         | ~7,5 s |
	| Secret       | Die Musik stoppt, Regenbogenstrahl (ganzer Server über die Server-Ansage)    | ~9 s   |
	* bei normalem Tempo; Schnell-Modus siehe Settings.speed.

	RarityShow.play(ctx)   Aufbau + Aufdecken (läuft im Sequenz-Thread von Reveal, darf abgebrochen werden)
	RarityShow.quick(ctx)  nur Aufdecken (Karten am Platz im Raster)
	RarityShow.aura(ctx)   dauerhafter Schein hinter der Karte, solange sie zu sehen ist
	RarityShow.title(ctx)  Schriftzug "EPISCH!" usw. (ab Episch), einmal pro Karte

	Kontext (ctx) kommt von Reveal.luau:
	  ctx.tween(inst, s, props, style?, dir?)  Dauer wird mit ctx.speed multipliziert, beim Überspringen abgebrochen
	  ctx.wait(s)                             wartet s × ctx.speed
	  ctx.animate(s, fn(alpha))               jede Frame, s × ctx.speed
	  ctx.maid                                Vorübergehendes (Licht, Zeitlupe, Strahlen) – wird am Ende der Show
	                                          und beim Überspringen aufgeräumt
	Fx.*-Funktionen rechnen NICHT mit ctx.speed; dort wird die Dauer hier umgerechnet.
]]

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local Gui = require(script.Parent:WaitForChild("Gui") :: ModuleScript)
local Fx = require(script.Parent:WaitForChild("Fx") :: ModuleScript)

local RarityShow = {}

local rng = Random.new()

-- Ersatzfarben, falls UI/Theme fehlt (sonst Theme.rarityColor = Config.Rarities, UI-Stil-Runde 08.12.2026)
local COLORS = {
	Common = Color3.fromRGB(200, 205, 215),
	Uncommon = Color3.fromRGB(80, 220, 110),
	Rare = Color3.fromRGB(60, 150, 255),
	Epic = Color3.fromRGB(175, 90, 255),
	Legendary = Color3.fromRGB(255, 200, 50),
	Mythic = Color3.fromRGB(240, 50, 40),
	Secret = Color3.fromRGB(255, 255, 255),
}

local TITLES = {
	Epic = "EPISCH!",
	Legendary = "LEGENDARY!",
	Mythic = "MYTHISCH!",
	Secret = "SECRET!",
}

--- Hintergrund-Dunkelheit der Bühne im Ruhezustand (Reveal benutzt denselben Wert).
RarityShow.BASE_DIM = 0.35

local function color(ctx: any): Color3
	local rarity = ctx.card.rarity
	return Gui.rarityColor(rarity, (COLORS :: any)[rarity] or COLORS.Common)
end

--- Konfetti und Funkeln ab Legendär (Kit.confetti), Mythisch/Secret mehr. Effekt-Farben je Seltenheit.
local CONFETTI: { [string]: { count: number, stars: number, seconds: number } } = {
	Legendary = { count = 50, stars = 10, seconds = 2.4 },
	Mythic = { count = 80, stars = 16, seconds = 2.8 },
	Secret = { count = 120, stars = 24, seconds = 3.2 },
}

-- STUDIO-TEST: Konfetti (bis 120 Teile + 24 Sterne) auf schwachen Handys flüssig? Sonst count senken.
local function confetti(ctx: any)
	local rarity = ctx.card.rarity
	local spec = CONFETTI[rarity]
	local kit = Gui.Kit
	if spec == nil or kit == nil or type(kit.confetti) ~= "function" then
		return
	end
	local c = color(ctx)
	local colors: { Color3 }? = nil
	if rarity == "Legendary" then
		colors = { c, Gui.lighten(c, 0.5), Color3.new(1, 1, 1), Gui.darken(c, 0.2) }
	elseif rarity == "Mythic" then
		colors = { c, Color3.fromRGB(255, 140, 40), Gui.lighten(c, 0.5), Color3.fromRGB(255, 220, 120) }
	end
	-- löscht sich selbst; liegt in der Schriftzug-Ebene über der Karte (wird beim Weitergehen geleert)
	local ok, err = pcall(kit.confetti, {
		parent = ctx.titleLayer,
		count = spec.count,
		stars = spec.stars,
		seconds = spec.seconds,
		colors = colors,
	})
	if not ok then
		warn(`[DrawUI] Konfetti: {err}`)
	end
end

--- Glanz ab Legendär: heller Lichtstreifen läuft um den Kartenrahmen (Kit.shine, wie Kit.dinoCard).
--- Einmal pro Karte; der Verlauf färbt den Rahmen, darum Grundfarbe weiss.
local function shineStroke(ctx: any, c: Color3)
	local kit = Gui.Kit
	local stroke: UIStroke = ctx.view.stroke
	if kit == nil or type(kit.shine) ~= "function" then
		return
	end
	if stroke:FindFirstChild("Shine") == nil then
		local ok = pcall(kit.shine, stroke, c)
		if not ok then
			return
		end
	end
	stroke.Color = Color3.new(1, 1, 1)
end

local function rainbowColor(offset: number): Color3
	return Color3.fromHSV((os.clock() * 0.35 + offset) % 1, 0.75, 1)
end

--- Karte umdrehen (Tempo-Faktor beachten). Wartet.
local function flip(ctx: any, seconds: number)
	Gui.playSound("flip", 0.6)
	ctx.view:flip(seconds * ctx.speed)
end

--- Hintergrund weich auf eine Dunkelheit fahren.
local function dim(ctx: any, transparency: number, seconds: number)
	ctx.tween(ctx.bg, seconds, { BackgroundTransparency = transparency })
end

--- Schriftzug ab Episch (einmal pro Karte, bleibt bis die Karte weggeht).
function RarityShow.title(ctx: any)
	local text = (TITLES :: any)[ctx.card.rarity]
	if text == nil or ctx.titleShown or not ctx.spotlight then
		return
	end
	ctx.titleShown = true
	local isSecret = ctx.card.rarity == "Secret"
	if not ctx.view.dinoOnly then
		Fx.bigText(ctx.titleLayer, text, color(ctx), 0.09, if isSecret then Gui.rainbowSequence() else nil)
	end
	confetti(ctx)
end

---------------------------------------------------------------------------
-- 1 Gewöhnlich: Die Karte dreht sich
---------------------------------------------------------------------------
local function showCommon(ctx: any)
	local frame = ctx.view.frame
	ctx.tween(frame, 0.15, { Rotation = -8 })
	ctx.wait(0.15)
	ctx.tween(frame, 0.55, { Rotation = 360 })
	flip(ctx, 0.55)
	frame.Rotation = 0
end

---------------------------------------------------------------------------
-- 2 Ungewöhnlich: Grünes Leuchten
---------------------------------------------------------------------------
local function showUncommon(ctx: any)
	local c = color(ctx)
	ctx.maid:give(Fx.glow(ctx.holderBack, c, 1.45, 0.3))
	Gui.playSound("uncommon", 0.7)
	for _ = 1, 3 do
		Fx.emit(ctx.holderFront, {
			count = 8,
			color = Gui.lighten(c, 0.3),
			area = { 0.05, 0.6, 0.95, 1 },
			angle = { -110, -70 },
			speed = { 0.25, 0.5 },
			life = { 0.6, 1.1 },
			size = { 0.015, 0.035 },
			shape = "diamond",
			alpha = 0.9,
		})
		ctx.wait(0.3)
	end
	ctx.tween(ctx.view.frame, 0.2, { Rotation = 4 })
	ctx.wait(0.2)
	ctx.tween(ctx.view.frame, 0.1, { Rotation = 0 })
	flip(ctx, 0.5)
	Fx.flash(ctx.holderFront, c, 0.4 * ctx.speed, 0.6)
end

---------------------------------------------------------------------------
-- 3 Selten: Blauer Strahl mit Sound
---------------------------------------------------------------------------
local function showRare(ctx: any)
	local c = color(ctx)
	dim(ctx, 0.2, 0.3)
	local beam = ctx.maid:give(Fx.beam(ctx.fxBack, c, 0.18, 0.45 * ctx.speed, 1))
	Gui.playSound("rareBeam", 0.9)
	ctx.maid:give(Fx.shake(ctx.holder, 4, 1.2 * ctx.speed))
	for _ = 1, 4 do
		Fx.emit(ctx.fxBack, {
			count = 10,
			color = Gui.lighten(c, 0.4),
			area = { 0.45, 0, 0.55, 0.2 },
			angle = { 85, 95 },
			speed = { 0.9, 1.4 },
			life = { 0.4, 0.7 },
			size = { 0.006, 0.012 },
			shape = "streak",
			alpha = 0.9,
		})
		ctx.wait(0.3)
	end
	Fx.flash(ctx.fxFront, c, 0.5 * ctx.speed, 0.7)
	Fx.shockwave(ctx.fxFront, c, 0.6 * ctx.speed, 1.2)
	flip(ctx, 0.5)
	ctx.tween(beam, 0.4, { Size = UDim2.fromScale(0, 1) })
	dim(ctx, RarityShow.BASE_DIM, 0.4)
	ctx.wait(0.3)
end

---------------------------------------------------------------------------
-- 4 Episch: Bildschirm wird dunkel, lila Blitze
---------------------------------------------------------------------------
local function showEpic(ctx: any)
	local c = color(ctx)
	dim(ctx, 0.03, 0.45)
	ctx.wait(0.55)
	ctx.maid:give(Fx.glow(ctx.holderBack, c, 1.5, 0.22))
	for strike = 1, 4 do
		local x0 = rng:NextNumber(0.1, 0.9)
		local x1 = 0.5 + rng:NextNumber(-0.12, 0.12)
		Fx.lightning(ctx.fxFront, Vector2.new(x0, 0), Vector2.new(x1, 0.5 + rng:NextNumber(-0.1, 0.1)), c, 0.35, 4 + strike)
		Fx.flash(ctx.fxFront, c, 0.3, 0.35)
		Gui.playSound("epicThunder", 0.8, 0.9 + strike * 0.05)
		ctx.maid:give(Fx.shake(ctx.root, 6 + strike * 2, 0.25))
		ctx.wait(0.38 + rng:NextNumber(0, 0.15))
	end
	ctx.wait(0.25)
	-- letzter, grosser Blitz direkt in die Karte
	Fx.lightning(ctx.fxFront, Vector2.new(0.5, 0), Vector2.new(0.5, 0.5), Gui.lighten(c, 0.3), 0.5, 10)
	Fx.flash(ctx.fxFront, Gui.lighten(c, 0.6), 0.6 * ctx.speed, 0.95)
	Fx.shockwave(ctx.fxFront, c, 0.7 * ctx.speed, 1.8)
	ctx.maid:give(Fx.shake(ctx.root, 14, 0.4))
	flip(ctx, 0.45)
	RarityShow.title(ctx)
	dim(ctx, RarityShow.BASE_DIM - 0.1, 0.6)
	ctx.wait(0.5)
end

---------------------------------------------------------------------------
-- 5 Legendär: Goldstrahl, Kamerawackeln, Zeitlupe, Brüllen
---------------------------------------------------------------------------
local function showLegendary(ctx: any)
	local c = color(ctx)
	dim(ctx, 0.12, 0.4)
	local rays = ctx.maid:give(Fx.rays(ctx.fxBack, c, 10, 40, 0.45))
	local beam = ctx.maid:give(Fx.beam(ctx.fxBack, c, 0.32, 0.6 * ctx.speed, 1))
	Gui.playSound("legendaryChoir", 0.8)
	-- Kamerawackeln steigt an
	ctx.maid:give(Fx.shake(ctx.root, 3, 0.6 * ctx.speed, false))
	local goldRain = ctx.maid:give(Fx.loopEmit(ctx.fxBack, 0.08, {
		count = 3,
		color = function()
			return Gui.lighten(c, rng:NextNumber(0, 0.5))
		end,
		area = { 0.2, -0.05, 0.8, 0.1 },
		angle = { 80, 100 },
		speed = { 0.3, 0.6 },
		life = { 1.2, 2 },
		size = { 0.008, 0.018 },
		shape = "diamond",
		spin = { -180, 180 },
		twinkle = 12,
	}))
	ctx.wait(0.6)
	ctx.maid:give(Fx.shake(ctx.root, 7, 0.8 * ctx.speed, false))
	ctx.wait(0.8)

	-- Zeitlupe: Partikel und Strahlen fast stehend, die Karte schwebt langsam heran
	ctx.setTimeScale(0.2)
	ctx.tween(ctx.holderScale, 1.5, { Scale = 1.18 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	ctx.tween(ctx.view.frame, 1.5, { Rotation = -5 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	ctx.wait(1.5)
	ctx.setTimeScale(1)

	-- Brüllen
	Gui.playSound("legendaryRoar", 1)
	Fx.flash(ctx.fxFront, Gui.lighten(c, 0.5), 0.7 * ctx.speed, 1)
	Fx.shockwave(ctx.fxFront, c, 0.8 * ctx.speed, 2.4)
	local fxFront = ctx.fxFront
	task.delay(0.15 * ctx.speed, function()
		if fxFront.Parent then
			Fx.shockwave(fxFront, Gui.lighten(c, 0.4), 0.8 * ctx.speed, 1.8)
		end
	end)
	ctx.maid:give(Fx.shake(ctx.root, 16, 0.7))
	ctx.view.frame.Rotation = 0
	flip(ctx, 0.35)
	-- Brüll-Ruck: Kamera kurz nah heran (Kiefer-Animation folgt mit Shared.Animations, Agent 34)
	ctx.view:setZoom(0.78)
	RarityShow.title(ctx)
	Fx.emit(ctx.fxFront, {
		count = 40,
		color = function()
			return Gui.lighten(c, rng:NextNumber(0, 0.6))
		end,
		area = { 0.48, 0.45, 0.52, 0.55 },
		speed = { 0.4, 1.1 },
		life = { 0.6, 1.3 },
		size = { 0.008, 0.02 },
		gravity = Vector2.new(0, 0.6),
		shape = "diamond",
	})
	ctx.wait(0.35)
	ctx.view:setZoom(1)
	ctx.tween(ctx.holderScale, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
	pcall(task.cancel, goldRain)
	ctx.tween(beam, 0.6, { Size = UDim2.fromScale(0, 1) })
	ctx.tween(rays, 0.6, { Size = UDim2.fromScale(1.4, 1.4) })
	dim(ctx, RarityShow.BASE_DIM - 0.1, 0.6)
	ctx.wait(0.6)
end

---------------------------------------------------------------------------
-- 6 Mythisch: Himmel wird rot, Meteor, Dino steigt aus dem Krater
---------------------------------------------------------------------------
local function showMythic(ctx: any)
	local c = color(ctx)
	-- Karte erst beim Einschlag zeigen
	ctx.holder.Visible = false
	ctx.maid:give(function()
		ctx.holder.Visible = true
	end)

	-- Himmel wird rot: Bühne + echte Welt dahinter (lokaler Farbfilter)
	ctx.sky.BackgroundColor3 = Color3.new(1, 1, 1)
	Gui.gradient(ctx.sky, ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(60, 0, 0)),
		ColorSequenceKeypoint.new(0.6, Color3.fromRGB(190, 30, 15)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 110, 30)),
	}), 90)
	ctx.tween(ctx.sky, 1.0, { BackgroundTransparency = 0.05 })
	dim(ctx, 0.6, 1.0)
	-- STUDIO-TEST: Farbfilter in Lighting (nur lokal) – prüfen, ob andere Systeme Lighting überschreiben
	local tint: ColorCorrectionEffect = ctx.maid:give(Gui.new("ColorCorrectionEffect", {
		Name = "DrawUIMythicSky",
		TintColor = Color3.new(1, 1, 1),
		Saturation = 0,
		Parent = Lighting,
	}))
	ctx.tween(tint, 1.0, { TintColor = Color3.fromRGB(255, 120, 110), Saturation = 0.2 })
	Gui.playSound("mythicRumble", 1)
	ctx.maid:give(Fx.shake(ctx.root, 3, 2.4 * ctx.speed, false))
	local embers = ctx.maid:give(Fx.loopEmit(ctx.fxBack, 0.06, {
		count = 2,
		color = function()
			return Color3.fromRGB(255, rng:NextInteger(80, 180), 30)
		end,
		area = { 0, 0.9, 1, 1.05 },
		angle = { -100, -80 },
		speed = { 0.15, 0.4 },
		life = { 1.5, 2.6 },
		size = { 0.005, 0.012 },
		twinkle = 9,
	}))
	ctx.wait(1.4)

	-- Meteor
	local impactDone = false
	local impactAt = Vector2.new(0.5, 0.62)
	ctx.maid:give(Fx.meteor(ctx.fxFront, Vector2.new(1.08, -0.12), impactAt, 1.1 * ctx.speed, function()
		impactDone = true
	end))
	local waited = 0
	while not impactDone and waited < 3 do
		waited += task.wait()
	end

	-- Einschlag
	Gui.playSound("mythicImpact", 1)
	Fx.flash(ctx.fxFront, Color3.fromRGB(255, 240, 220), 0.9 * ctx.speed, 1)
	Fx.shockwave(ctx.fxFront, Color3.fromRGB(255, 120, 40), 0.9 * ctx.speed, 2.6, impactAt)
	Fx.shockwave(ctx.fxFront, c, 1.1 * ctx.speed, 1.8, impactAt)
	ctx.maid:give(Fx.shake(ctx.root, 20, 0.9))
	Fx.emit(ctx.fxFront, {
		count = 36,
		color = function()
			return Color3.fromRGB(rng:NextInteger(90, 140), rng:NextInteger(50, 80), 40)
		end,
		area = { impactAt.X - 0.02, impactAt.Y - 0.01, impactAt.X + 0.02, impactAt.Y + 0.01 },
		angle = { -160, -20 },
		speed = { 0.5, 1.3 },
		life = { 0.6, 1.2 },
		size = { 0.01, 0.03 },
		gravity = Vector2.new(0, 2.2),
		shape = "square",
		spin = { -360, 360 },
	})

	-- Karte offen zeigen, Dino steigt im Bild aus dem Krater
	ctx.holder.Visible = true
	ctx.view:finish()
	ctx.view:setRise(0)
	-- STUDIO-TEST: 2D-Krater als Kind des ViewportFrames liegt über dem 3D-Bild
	local crater = ctx.maid:give(Fx.crater(ctx.view.viewport, Vector2.new(0.5, 0.9), 0.85))
	crater.ZIndex = 5
	RarityShow.title(ctx)
	Fx.emit(ctx.view.viewport, {
		count = 20,
		color = Color3.fromRGB(110, 80, 60),
		area = { 0.3, 0.85, 0.7, 0.95 },
		angle = { -130, -50 },
		speed = { 0.2, 0.5 },
		life = { 0.6, 1.1 },
		size = { 0.03, 0.07 },
		grow = 2,
		alpha = 0.6,
	})
	ctx.animate(1.6, function(alpha: number)
		ctx.view:setRise(1 - (1 - alpha) ^ 3)
	end)
	pcall(task.cancel, embers)
	ctx.tween(crater, 0.8, { BackgroundTransparency = 1 })
	ctx.tween(tint, 1.2, { TintColor = Color3.fromRGB(255, 225, 220), Saturation = 0 })
	ctx.tween(ctx.sky, 1.2, { BackgroundTransparency = 0.55 })
	dim(ctx, RarityShow.BASE_DIM - 0.1, 1.0)
	ctx.wait(1.0)
end

---------------------------------------------------------------------------
-- 7 Secret: Die Musik stoppt, Regenbogenstrahl
---------------------------------------------------------------------------
local function showSecret(ctx: any)
	-- Musik stoppt (für den ganzen Server zusätzlich über die Server-Ansage)
	ctx.stopMusic()
	dim(ctx, 0, 0.35)
	ctx.tween(ctx.holderScale, 0.4, { Scale = 0.85 })
	ctx.wait(1.4) -- Stille

	Gui.playSound("secretRise", 1)
	-- Regenbogen-Himmel
	ctx.sky.BackgroundColor3 = Color3.new(1, 1, 1)
	local skyGradient: UIGradient = Gui.gradient(ctx.sky, Gui.rainbowSequence(), 45)
	ctx.tween(ctx.sky, 1.2, { BackgroundTransparency = 0.78 })
	-- Regenbogenstrahl
	local beam: Frame = ctx.maid:give(Gui.new("Frame", {
		Name = "RainbowBeam",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(0.28, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Parent = ctx.fxBack,
	}))
	local beamGradient = Gui.gradient(beam, Gui.rainbowSequence(), 0, NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.25, 0.25),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(0.75, 0.25),
		NumberSequenceKeypoint.new(1, 0.9),
	}))
	ctx.tween(beam, 0.7, { Size = UDim2.fromScale(0.28, 1) }, Enum.EasingStyle.Quint)
	ctx.maid:give(Fx.rays(ctx.fxBack, Color3.new(1, 1, 1), 14, 30, 0.5, function(index: number, time: number): Color3
		return Color3.fromHSV((index / 14 + time * 0.3) % 1, 0.75, 1)
	end))
	local spinTime = 0
	Fx.addUpdater(function(_dt: number, sdt: number): boolean
		if skyGradient.Parent == nil then
			return false
		end
		spinTime += sdt
		if beam.Parent ~= nil then
			beamGradient.Offset = Vector2.new(math.sin(spinTime * 2) * 0.25, 0)
		end
		skyGradient.Rotation = (45 + spinTime * 40) % 360
		return true
	end)
	ctx.maid:give(Fx.shake(ctx.root, 5, 2.4 * ctx.speed, false))
	local sparkles = ctx.maid:give(Fx.loopEmit(ctx.fxFront, 0.05, {
		count = 3,
		color = function()
			return rainbowColor(rng:NextNumber())
		end,
		area = { 0.35, 0, 0.65, 1 },
		angle = { -100, -80 },
		speed = { 0.1, 0.5 },
		life = { 0.8, 1.6 },
		size = { 0.006, 0.016 },
		shape = "diamond",
		twinkle = 14,
	}))
	ctx.wait(1.6)
	ctx.tween(ctx.holderScale, 0.9, { Scale = 1.22 }, Enum.EasingStyle.Sine)
	ctx.maid:give(Fx.shake(ctx.root, 10, 0.9 * ctx.speed, false))
	ctx.wait(0.9)

	Fx.flash(ctx.fxFront, Color3.new(1, 1, 1), 1.0 * ctx.speed, 1)
	Fx.shockwave(ctx.fxFront, Color3.new(1, 1, 1), 1.0 * ctx.speed, 2.8)
	ctx.maid:give(Fx.shake(ctx.root, 18, 0.8))
	flip(ctx, 0.35)
	RarityShow.title(ctx)
	Fx.emit(ctx.fxFront, {
		count = 60,
		color = function()
			return rainbowColor(rng:NextNumber())
		end,
		area = { 0.48, 0.45, 0.52, 0.55 },
		speed = { 0.4, 1.3 },
		life = { 0.8, 1.6 },
		size = { 0.008, 0.022 },
		gravity = Vector2.new(0, 0.5),
		shape = "diamond",
		spin = { -200, 200 },
	})
	ctx.wait(0.6)
	pcall(task.cancel, sparkles)
	ctx.tween(ctx.holderScale, 0.6, { Scale = 1 }, Enum.EasingStyle.Back)
	ctx.tween(beam, 1.0, { Size = UDim2.fromScale(0, 1) })
	dim(ctx, 0.2, 1.0)
	ctx.wait(1.0)
end

local SHOWS: { [string]: (any) -> () } = {
	Common = showCommon,
	Uncommon = showUncommon,
	Rare = showRare,
	Epic = showEpic,
	Legendary = showLegendary,
	Mythic = showMythic,
	Secret = showSecret,
}

--- Spielt die Show der Seltenheit der Karte (Aufbau + Aufdecken). Im Sequenz-Thread aufrufen.
function RarityShow.play(ctx: any)
	local fn = SHOWS[ctx.card.rarity] or showCommon
	fn(ctx)
end

--- Nur Aufdecken ohne Aufbau (Karten am Platz im Raster, Schnell-Modus).
function RarityShow.quick(ctx: any)
	local order = tonumber(ctx.card.rarityOrder) or 1
	if order >= 2 then
		Fx.flash(ctx.holderFront, color(ctx), 0.35 * ctx.speed, 0.6)
	end
	flip(ctx, 0.4)
end

--- Dauerhafter Schein hinter der Karte (solange sie zu sehen ist). Wird mit der Karte zerstört.
function RarityShow.aura(ctx: any)
	local rarity = ctx.card.rarity
	local c = color(ctx)
	local layer: Frame = ctx.holderBack
	local big = ctx.spotlight
	local function raySize(spot: number, grid: number): UDim2
		local s = if big then spot else grid
		return UDim2.fromScale(s, s)
	end
	if rarity == "Common" then
		return
	elseif rarity == "Uncommon" or rarity == "Rare" then
		Fx.glow(layer, c, 1.25, 1.2)
	elseif rarity == "Epic" then
		Fx.glow(layer, c, 1.3, 0.9)
		Fx.rays(layer, c, 6, 12, 0.25).Size = raySize(1.8, 1.4)
	elseif rarity == "Legendary" then
		shineStroke(ctx, c)
		Fx.glow(layer, c, 1.3, 0.8)
		Fx.rays(layer, c, 9, 18, 0.35).Size = raySize(2, 1.5)
		Fx.loopEmit(layer, 0.2, {
			count = 1,
			color = Gui.lighten(c, 0.4),
			area = { 0, -0.05, 1, 0.1 },
			angle = { 85, 95 },
			speed = { 0.15, 0.3 },
			life = { 1.5, 2.5 },
			size = { 0.01, 0.02 },
			shape = "diamond",
			twinkle = 10,
		})
	elseif rarity == "Mythic" then
		shineStroke(ctx, c)
		Fx.glow(layer, c, 1.35, 0.7)
		Fx.rays(layer, c, 9, 22, 0.35).Size = raySize(2, 1.5)
		Fx.loopEmit(layer, 0.1, {
			count = 1,
			color = function()
				return Color3.fromRGB(255, rng:NextInteger(80, 170), 30)
			end,
			area = { 0, 0.95, 1, 1.05 },
			angle = { -100, -80 },
			speed = { 0.1, 0.3 },
			life = { 1.2, 2.2 },
			size = { 0.008, 0.015 },
			twinkle = 9,
		})
	elseif rarity == "Secret" then
		Fx.glow(layer, Color3.new(1, 1, 1), 1.35, 0.6)
		Fx.rays(layer, Color3.new(1, 1, 1), 12, 25, 0.4, function(index: number, time: number): Color3
			return Color3.fromHSV((index / 12 + time * 0.25) % 1, 0.7, 1)
		end).Size = raySize(2.1, 1.5)
		-- Regenbogen-Rahmen der Karte (einmal pro Karte; aura läuft nach dem Raster-Rückweg erneut)
		local view = ctx.view
		local stroke: UIStroke = view.stroke
		stroke.Color = Color3.new(1, 1, 1)
		if stroke:FindFirstChild("RainbowRing") == nil then
			local gradient = Gui.gradient(stroke, Gui.rainbowSequence(), 0)
			gradient.Name = "RainbowRing"
			local spin = 0
			Fx.addUpdater(function(dt: number): boolean
				if gradient.Parent == nil or view.destroyed then
					return false
				end
				spin += dt * 90
				gradient.Rotation = spin % 360
				return true
			end)
		end
	end
end

--- Läuft fn(alpha 0..1) jede Frame über seconds × speed. Wartet (im Sequenz-Thread aufrufen).
function RarityShow.animate(speed: number, seconds: number, fn: (alpha: number) -> ())
	local duration = math.max(seconds * speed, 0.001)
	local elapsed = 0
	while elapsed < duration do
		elapsed += RunService.RenderStepped:Wait()
		fn(math.clamp(elapsed / duration, 0, 1))
	end
end

return RarityShow
