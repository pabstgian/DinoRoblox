--!strict
--[[
	Shared/Modules/VariantLook.luau – 12.12.2026 (Wunsch des Nutzers): Varianten sollen am GANZEN Modell sofort
	auffallen ("richtig krass"), nicht nur eine andere Farbe haben.

	DinoBuilder.applyVariant setzt Farbe/Material und ruft danach VariantLook.decorate(model, variantId) auf:
	  - Funkel-Punkte (kleine Neon-Kugeln auf dem Körper): Gold-Glanz, Shiny-Glitzer, Galaxy-Sterne, Shadow-Glut. Sie
	    sind echte Teile und darum auch in ViewportFrames (Karten, Ei-Show) sichtbar; auf dem Client funkeln sie.
	  - Partikel-Aura (Körper-Partikel, grosse Aura-Schicht, aufsteigende Boden-Aura), PointLight und Highlight.
	    Partikel und Highlight wirken nur in der Welt (Begleiter, Arena, Park). Im ViewportFrame bleiben sie
	    wirkungslos; dort sorgt die 2D-Aura der Karten (UIStyle.Kit.VariantFrame) und VariantFx für den Effekt.
	  - Tag "VariantLook": der VariantLookController (Client) schaltet Aura/Highlight nach Abstand ein und aus,
	    lässt Rainbow/Neon/Shadow-Highlights pulsieren und hält höchstens VariantLook.maxHighlights an.

	Stärke wächst mit der Seltenheit der Variante (Config.Variants order: Gold 1, Shiny 2, Rainbow 3, Shadow 4,
	Neon 5, Galaxy 6): mehr Partikel, grössere Aura, helleres Licht.

	Texturen: nur eingebaute Roblox-Partikeltexturen (rbxasset://textures/particles/...), keine neuen Bilder.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local VariantLook = {}

VariantLook.TAG = "VariantLook"
VariantLook.FOLDER = "VariantLook"
VariantLook.HIGHLIGHT = "VariantLookHighlight"
--- Höchstens so viele Varianten-Highlights gleichzeitig an (Roblox zeigt max. 31 Highlights).
VariantLook.maxHighlights = 18
--- Weiter weg (Studs) schaltet der Controller Aura und Licht ab.
VariantLook.auraDistance = 170

local TEX = {
	sparkles = "rbxasset://textures/particles/sparkles_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	fire = "rbxasset://textures/particles/fire_main.dds",
	sparks = "rbxasset://textures/particles/fire_sparks_main.dds",
	glow = "rbxasset://textures/particles/forcefield_glow_main.dds",
	-- 12.12.2026 (Wunsch des Nutzers): Sprite-Sheets aus dem VFX-Ordner (grau, 4x4, werden eingefärbt)
	flame = "rbxassetid://116586219741741", -- umbral-flame.gif: kleine Flammen
	electric = "rbxassetid://139612652256753", -- electrified-violet.gif: Blitz-Knistern
}
VariantLook.TEXTURES = TEX

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function seq(...: Color3): ColorSequence
	local list = { ... }
	if #list == 1 then
		return ColorSequence.new(list[1])
	end
	local keys = {}
	for i, c in list do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#list - 1), c))
	end
	return ColorSequence.new(keys)
end

local function rainbowSeq(): ColorSequence
	local keys = {}
	for i = 0, 6 do
		table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 0.85, 1)))
	end
	return ColorSequence.new(keys)
end
VariantLook.rainbowSequence = rainbowSeq

--- Farben pro Variante (auch für UI: Karten-Rahmen, Ei-Show).
VariantLook.colors = {
	Gold = { main = rgb(255, 200, 40), light = rgb(255, 240, 160), dark = rgb(170, 105, 10), glow = rgb(255, 210, 70) },
	Diamond = { main = rgb(150, 235, 255), light = rgb(255, 255, 255), dark = rgb(60, 150, 210), glow = rgb(200, 245, 255) },
	Rainbow = { main = rgb(255, 90, 170), light = rgb(255, 255, 255), dark = rgb(120, 40, 160), glow = rgb(255, 255, 255) },
	Shadow = { main = rgb(150, 70, 255), light = rgb(210, 170, 255), dark = rgb(8, 5, 14), glow = rgb(140, 60, 255) },
	Neon = { main = rgb(0, 255, 170), light = rgb(190, 255, 235), dark = rgb(0, 90, 70), glow = rgb(0, 255, 170), alt = rgb(255, 50, 210) },
	-- 21.12.2026: blau/cyan/pink statt violett (Shadow ist violett)
	Galaxy = { main = rgb(84, 110, 255), light = rgb(200, 225, 255), dark = rgb(8, 12, 52), glow = rgb(90, 130, 255), alt = rgb(255, 90, 215) },
} :: { [string]: { [string]: Color3 } }

local DEFAULT_ORDER: { [string]: number } = { Gold = 1, Diamond = 2, Rainbow = 3, Shadow = 4, Neon = 5, Galaxy = 6 }

local configCache: any = nil
local function variantsConfig(): any
	if configCache == nil then
		configCache = false
		pcall(function()
			local shared = ReplicatedStorage:FindFirstChild("Shared")
			local config = shared and shared:FindFirstChild("Config")
			if config then
				local c: any = require(config :: any)
				configCache = c.Variants or false
			end
		end)
	end
	return if configCache == false then nil else configCache
end

--- Rang der Variante 1 (häufigste) .. 6 (seltenste), 0 für None/unbekannt. Aus Config.Variants (order).
function VariantLook.tier(variantId: string?): number
	if type(variantId) ~= "string" or variantId == "None" then
		return 0
	end
	local cfg = variantsConfig()
	local def = cfg and cfg.get and cfg.get(variantId)
	if def and type(def.order) == "number" then
		return def.order
	end
	return DEFAULT_ORDER[variantId] or 0
end

function VariantLook.isVariant(variantId: string?): boolean
	return VariantLook.tier(variantId) > 0
end

--- Stärke-Faktor nach Rang (Gold 1,0 … Galaxy 1,75).
function VariantLook.strength(variantId: string?): number
	local t = VariantLook.tier(variantId)
	return if t <= 0 then 0 else 0.85 + 0.15 * t
end

---------------------------------------------------------------------------
-- Partikel-Rezepte. Grössen/Speed in "k" (Körperhöhe / 6), Raten mal Stärke-Faktor.
---------------------------------------------------------------------------
type Recipe = {
	name: string,
	on: string, -- "body" (Körper-Volumen) | "floor" (Boden-Fläche, steigt auf)
	texture: string,
	color: ColorSequence,
	size: { number }, -- Keypoints (Anteile von k), gleichmässig über die Lebenszeit
	transparency: { number },
	rate: number,
	life: { number },
	speed: { number },
	spread: number?,
	lightEmission: number?,
	lightInfluence: number?,
	rotation: { number }?,
	rotSpeed: { number }?,
	accel: number?, -- nach oben (+) / unten (-), in k
	drag: number?,
	zOffset: number?,
	squash: number?,
	flipbook: boolean?, -- Sprite-Sheet 4x4 als Animation abspielen (TEX.flame, TEX.electric)
}

local function sizes(list: { number }, k: number): NumberSequence
	local keys = {}
	for i, v in list do
		table.insert(keys, NumberSequenceKeypoint.new((i - 1) / math.max(#list - 1, 1), v * k))
	end
	if #keys == 1 then
		table.insert(keys, NumberSequenceKeypoint.new(1, list[1] * k))
	end
	return NumberSequence.new(keys)
end

local function plain(list: { number }): NumberSequence
	local keys = {}
	for i, v in list do
		table.insert(keys, NumberSequenceKeypoint.new((i - 1) / math.max(#list - 1, 1), v))
	end
	if #keys == 1 then
		table.insert(keys, NumberSequenceKeypoint.new(1, list[1]))
	end
	return NumberSequence.new(keys)
end

local C = VariantLook.colors

local RECIPES: { [string]: { Recipe } } = {
	Gold = {
		{ name = "GoldAura", on = "body", texture = TEX.glow, color = seq(C.Gold.glow, rgb(255, 170, 30)),
			size = { 2.2, 3.4, 4.2 }, transparency = { 1, 0.86, 1 }, rate = 5, life = { 1.2, 1.8 }, speed = { 0.4, 1 },
			lightEmission = 0.3, lightInfluence = 0, accel = 0.6, zOffset = -1 }, -- 16.12.2026: schwächer (vorher 0.72, 7, 1)
		{ name = "GoldSparkle", on = "body", texture = TEX.sparkles, color = seq(rgb(255, 250, 210), C.Gold.main),
			size = { 0.2, 0.55, 0 }, transparency = { 0, 0, 0.3 }, rate = 14, life = { 0.7, 1.3 }, speed = { 0.8, 2 },
			spread = 180, lightEmission = 0.5, lightInfluence = 0, rotSpeed = { -180, 180 }, accel = 0.8 },
		{ name = "GoldRise", on = "floor", texture = TEX.sparkles, color = seq(C.Gold.main, rgb(255, 245, 190)),
			size = { 0.35, 0.25, 0 }, transparency = { 0.1, 0, 1 }, rate = 14, life = { 1.2, 1.8 }, speed = { 2.5, 4.5 },
			lightEmission = 1, lightInfluence = 0, squash = -0.8 },
	},
	Diamond = {
		{ name = "ShinyAura", on = "body", texture = TEX.glow, color = seq(rgb(255, 255, 255), C.Diamond.main),
			size = { 2.4, 3.6, 4.4 }, transparency = { 1, 0.7, 1 }, rate = 8, life = { 1.2, 1.8 }, speed = { 0.3, 0.8 },
			lightEmission = 1, lightInfluence = 0, zOffset = -1 },
		{ name = "ShinyTwinkle", on = "body", texture = TEX.sparkles, color = seq(rgb(255, 255, 255), rgb(190, 245, 255)),
			size = { 0, 0.9, 0 }, transparency = { 0, 0, 0.2 }, rate = 38, life = { 0.5, 0.9 }, speed = { 0, 0.4 },
			spread = 180, lightEmission = 1, lightInfluence = 0, rotation = { 0, 360 }, rotSpeed = { -90, 90 } },
		{ name = "ShinyRise", on = "floor", texture = TEX.sparkles, color = seq(rgb(220, 250, 255), C.Diamond.main),
			size = { 0.3, 0.3, 0 }, transparency = { 0.1, 0, 1 }, rate = 16, life = { 1.2, 1.8 }, speed = { 2.5, 4.5 },
			lightEmission = 1, lightInfluence = 0, squash = -0.8 },
	},
	Rainbow = {
		{ name = "RainbowAura", on = "body", texture = TEX.glow, color = rainbowSeq(),
			size = { 2.6, 4, 5 }, transparency = { 1, 0.62, 1 }, rate = 10, life = { 1.4, 2 }, speed = { 0.4, 1 },
			lightEmission = 1, lightInfluence = 0, accel = 0.5, zOffset = -1 },
		{ name = "RainbowSparkle", on = "body", texture = TEX.sparkles, color = rainbowSeq(),
			size = { 0.25, 0.7, 0 }, transparency = { 0, 0, 0.2 }, rate = 42, life = { 0.8, 1.4 }, speed = { 1, 2.5 },
			spread = 180, lightEmission = 1, lightInfluence = 0, rotSpeed = { -200, 200 }, accel = 0.6 },
		{ name = "RainbowRise", on = "floor", texture = TEX.glow, color = rainbowSeq(),
			size = { 0.6, 0.9, 0.2 }, transparency = { 0.3, 0.2, 1 }, rate = 22, life = { 1, 1.6 }, speed = { 3, 5.5 },
			lightEmission = 1, lightInfluence = 0, squash = -1.2 },
		-- kleine Regenbogen-Flammen am Boden
		{ name = "RainbowFlames", on = "floor", texture = TEX.flame, flipbook = true, color = rainbowSeq(),
			size = { 1.4, 2, 1 }, transparency = { 0.3, 0.05, 1 }, rate = 12, life = { 0.7, 1 }, speed = { 0.6, 1.2 },
			lightEmission = 0.8, lightInfluence = 0 },
	},
	Shadow = {
		-- schwarzer Rauch um den ganzen Körper (dunkel, nicht leuchtend)
		{ name = "ShadowSmoke", on = "body", texture = TEX.fire, color = seq(rgb(6, 2, 12), rgb(34, 12, 56)),
			size = { 1.4, 3, 4.4 }, transparency = { 1, 0.05, 1 }, rate = 30, life = { 1.4, 2.2 }, speed = { 1, 2.4 },
			spread = 180, lightEmission = 0, lightInfluence = 0, rotation = { 0, 360 }, rotSpeed = { -40, 40 }, accel = 0.7 },
		-- violettes Glühen dahinter
		{ name = "ShadowGlow", on = "body", texture = TEX.glow, color = seq(C.Shadow.glow, rgb(90, 20, 200)),
			size = { 1.8, 2.8, 3.4 }, transparency = { 1, 0.88, 1 }, rate = 5, life = { 1.2, 1.8 }, speed = { 0.2, 0.6 },
			lightEmission = 0.5, lightInfluence = 0, zOffset = -2 },
		-- violette Glut-Funken, die aufsteigen
		{ name = "ShadowEmbers", on = "body", texture = TEX.sparks, color = seq(rgb(200, 120, 255), rgb(120, 30, 220)),
			size = { 0.35, 0.25, 0 }, transparency = { 0, 0, 0.4 }, rate = 24, life = { 1, 1.8 }, speed = { 1.5, 3 },
			spread = 40, lightEmission = 1, lightInfluence = 0, accel = 1.2 },
		-- schwarzer Nebel am Boden, quillt nach aussen und oben
		{ name = "ShadowPool", on = "floor", texture = TEX.fire, color = seq(rgb(4, 2, 8), rgb(26, 8, 44)),
			size = { 1.8, 3.4, 5 }, transparency = { 1, 0.05, 1 }, rate = 16, life = { 1.8, 2.6 }, speed = { 0.8, 2 },
			spread = 70, lightEmission = 0, lightInfluence = 0, rotation = { 0, 360 }, rotSpeed = { -30, 30 } },
		-- kleine lila Flammen am ganzen Körper und am Boden
		{ name = "ShadowFlames", on = "body", texture = TEX.flame, flipbook = true, color = seq(rgb(190, 110, 255), rgb(110, 30, 230)),
			size = { 1.1, 1.5, 0.8 }, transparency = { 0.5, 0.3, 1 }, rate = 9, life = { 0.6, 1 }, speed = { 0.8, 1.6 },
			lightEmission = 0.15, lightInfluence = 0 },
		{ name = "ShadowFloorFlames", on = "floor", texture = TEX.flame, flipbook = true, color = seq(rgb(170, 80, 255), rgb(80, 10, 200)),
			size = { 1.3, 1.8, 0.9 }, transparency = { 0.5, 0.3, 1 }, rate = 7, life = { 0.7, 1.1 }, speed = { 0.6, 1.2 },
			lightEmission = 0.15, lightInfluence = 0 },
	},
	Neon = {
		{ name = "NeonAura", on = "body", texture = TEX.glow, color = seq(C.Neon.main, C.Neon.alt, C.Neon.main),
			size = { 2.6, 4, 5 }, transparency = { 1, 0.55, 1 }, rate = 12, life = { 1, 1.6 }, speed = { 0.3, 0.8 },
			lightEmission = 1, lightInfluence = 0, zOffset = -1 },
		-- elektrische Funken in alle Richtungen
		{ name = "NeonSparks", on = "body", texture = TEX.sparks, color = seq(C.Neon.main, rgb(230, 255, 250)),
			size = { 0.4, 0.2, 0 }, transparency = { 0, 0, 0.3 }, rate = 46, life = { 0.25, 0.55 }, speed = { 6, 11 },
			spread = 180, lightEmission = 1, lightInfluence = 0, drag = 4, squash = -1.5 },
		{ name = "NeonSparksB", on = "body", texture = TEX.sparks, color = seq(C.Neon.alt, rgb(255, 220, 250)),
			size = { 0.4, 0.2, 0 }, transparency = { 0, 0, 0.3 }, rate = 26, life = { 0.25, 0.55 }, speed = { 6, 11 },
			spread = 180, lightEmission = 1, lightInfluence = 0, drag = 4, squash = -1.5 },
		-- Leuchtlinien, die vom Boden hochschiessen
		{ name = "NeonRise", on = "floor", texture = TEX.glow, color = seq(C.Neon.main, C.Neon.alt),
			size = { 0.45, 0.45, 0.1 }, transparency = { 0.1, 0, 1 }, rate = 26, life = { 0.7, 1.1 }, speed = { 6, 9 },
			lightEmission = 1, lightInfluence = 0, squash = -2.5 },
		-- grüne Neon-Flammen am Boden und Blitz-Knistern am Körper
		{ name = "NeonFlames", on = "floor", texture = TEX.flame, flipbook = true, color = seq(C.Neon.main, rgb(120, 255, 220)),
			size = { 1.6, 2.2, 1 }, transparency = { 0.25, 0, 1 }, rate = 14, life = { 0.6, 1 }, speed = { 0.8, 1.6 },
			lightEmission = 0.7, lightInfluence = 0 },
		{ name = "NeonZap", on = "body", texture = TEX.electric, flipbook = true, color = seq(rgb(200, 255, 240), C.Neon.main),
			size = { 1.6, 2, 1.6 }, transparency = { 0.2, 0, 1 }, rate = 7, life = { 0.25, 0.45 }, speed = { 0, 0.3 },
			spread = 180, lightEmission = 1, lightInfluence = 0, rotation = { 0, 360 } },
	},
	Galaxy = {
		-- 21.12.2026 (Wunsch des Nutzers): mehr Weltall, viel mehr Teilchen, aber weniger grelles Licht (Arena war zu hell).
		-- Drei Nebelwolken in Blau, Magenta und Cyan, dahinter; keine Flammen mehr (die hat Shadow).
		{ name = "GalaxyNebulaBlue", on = "body", texture = TEX.smoke, color = seq(rgb(40, 70, 230), rgb(70, 130, 255)),
			size = { 2, 4, 5.6 }, transparency = { 1, 0.66, 1 }, rate = 5, life = { 2.2, 3.2 }, speed = { 0.3, 0.9 },
			spread = 180, lightEmission = 0.25, lightInfluence = 0, rotation = { 0, 360 }, rotSpeed = { -50, 50 }, zOffset = -1 },
		{ name = "GalaxyNebulaPink", on = "body", texture = TEX.smoke, color = seq(rgb(230, 50, 200), rgb(150, 40, 220)),
			size = { 1.8, 3.4, 4.8 }, transparency = { 1, 0.68, 1 }, rate = 4, life = { 2.2, 3.2 }, speed = { 0.3, 0.9 },
			spread = 180, lightEmission = 0.25, lightInfluence = 0, rotation = { 0, 360 }, rotSpeed = { -50, 50 }, zOffset = -1.3 },
		{ name = "GalaxyNebulaCyan", on = "body", texture = TEX.smoke, color = seq(rgb(40, 200, 255), rgb(40, 110, 230)),
			size = { 1.4, 2.8, 4 }, transparency = { 1, 0.72, 1 }, rate = 3, life = { 2, 2.8 }, speed = { 0.4, 1 },
			spread = 180, lightEmission = 0.25, lightInfluence = 0, rotation = { 0, 360 }, rotSpeed = { -50, 50 }, zOffset = -1 },
		{ name = "GalaxyGlow", on = "body", texture = TEX.glow, color = seq(C.Galaxy.glow, C.Galaxy.alt),
			size = { 2.6, 4, 5 }, transparency = { 1, 0.88, 1 }, rate = 4, life = { 1.4, 2 }, speed = { 0.2, 0.5 },
			lightEmission = 0.4, lightInfluence = 0, zOffset = -2 },
		-- Sternenfeld: viele kleine Sterne und einzelne grosse, die aufblitzen
		{ name = "GalaxyStars", on = "body", texture = TEX.sparkles, color = seq(rgb(255, 255, 255), rgb(170, 220, 255), rgb(255, 180, 240)),
			size = { 0, 0.5, 0 }, transparency = { 0, 0, 0.1 }, rate = 85, life = { 0.7, 1.4 }, speed = { 0, 0.7 },
			spread = 180, lightEmission = 0.8, lightInfluence = 0, rotation = { 0, 360 } },
		{ name = "GalaxyBigStars", on = "body", texture = TEX.sparkles, color = seq(rgb(255, 255, 255), rgb(130, 220, 255)),
			size = { 0, 1.5, 0 }, transparency = { 0, 0, 0.2 }, rate = 7, life = { 0.5, 0.9 }, speed = { 0, 0.3 },
			spread = 180, lightEmission = 0.8, lightInfluence = 0, rotation = { 0, 360 }, rotSpeed = { -60, 60 }, zOffset = 0.5 },
		-- Sternschnuppen
		{ name = "GalaxyComets", on = "body", texture = TEX.sparks, color = seq(rgb(255, 255, 255), rgb(90, 200, 255), rgb(255, 110, 220)),
			size = { 0.45, 0.25, 0 }, transparency = { 0, 0, 0.5 }, rate = 14, life = { 0.5, 0.9 }, speed = { 8, 13 },
			spread = 180, lightEmission = 0.9, lightInfluence = 0, squash = -2.8 },
		-- Sternenstaub vom Boden und Nebel zu den Füssen
		{ name = "GalaxyRise", on = "floor", texture = TEX.sparkles, color = seq(rgb(120, 230, 255), rgb(120, 140, 255), rgb(255, 110, 220)),
			size = { 0.35, 0.5, 0 }, transparency = { 0.1, 0, 0.6 }, rate = 34, life = { 1.2, 2 }, speed = { 2, 4.5 },
			lightEmission = 0.8, lightInfluence = 0, rotation = { 0, 360 }, rotSpeed = { -120, 120 } },
		{ name = "GalaxyFloorNebula", on = "floor", texture = TEX.smoke, color = seq(rgb(50, 60, 220), rgb(210, 50, 200)),
			size = { 1.6, 3, 4.2 }, transparency = { 1, 0.7, 1 }, rate = 5, life = { 1.8, 2.8 }, speed = { 0.4, 1 },
			spread = 70, lightEmission = 0.2, lightInfluence = 0, rotation = { 0, 360 }, rotSpeed = { -30, 30 } },
	},
}
VariantLook.RECIPES = RECIPES

--- Highlight je Variante (Umriss + leichte Füllung). Rainbow/Neon/Galaxy animiert der Controller.
local HIGHLIGHTS: { [string]: { fill: Color3, fillT: number, outline: Color3, outlineT: number } } = {
	-- 16.12.2026: dunkler Bernstein-Umriss statt hellgelb, damit Gold sich vom gelben Boden abhebt; kaum Füllung
	Gold = { fill = rgb(255, 210, 60), fillT = 0.94, outline = rgb(120, 70, 10), outlineT = 0.2 },
	Diamond = { fill = rgb(230, 250, 255), fillT = 0.78, outline = rgb(255, 255, 255), outlineT = 0.05 },
	Rainbow = { fill = rgb(255, 255, 255), fillT = 0.88, outline = rgb(255, 80, 160), outlineT = 0 },
	Shadow = { fill = rgb(0, 0, 0), fillT = 0.55, outline = rgb(130, 60, 200), outlineT = 0.35 },
	Neon = { fill = rgb(0, 255, 170), fillT = 0.7, outline = rgb(0, 255, 170), outlineT = 0 },
	Galaxy = { fill = rgb(30, 40, 150), fillT = 0.82, outline = rgb(110, 200, 255), outlineT = 0.1 },
}
VariantLook.HIGHLIGHTS = HIGHLIGHTS

local LIGHTS: { [string]: { color: Color3, brightness: number, range: number } } = {
	Gold = { color = rgb(255, 200, 80), brightness = 0.6, range = 8 }, -- 16.12.2026: vorher 1.6 / 11
	Diamond = { color = rgb(200, 240, 255), brightness = 1.6, range = 11 },
	Rainbow = { color = rgb(255, 160, 220), brightness = 2, range = 12 },
	Shadow = { color = rgb(150, 60, 255), brightness = 0.6, range = 8 },
	Neon = { color = rgb(0, 255, 170), brightness = 3, range = 14 },
	Galaxy = { color = rgb(90, 130, 255), brightness = 0.6, range = 10 }, -- 21.12.2026: vorher 3 / 15, in der Arena zu hell
}

--- Funkel-Punkte auf dem Körper (echte Teile, auch im ViewportFrame sichtbar).
local SPECKS: { [string]: { count: number, size: number, colors: { Color3 } } } = {
	Gold = { count = 14, size = 0.1, colors = { rgb(255, 250, 220), rgb(255, 230, 130) } },
	Diamond = { count = 24, size = 0.11, colors = { rgb(255, 255, 255), rgb(210, 250, 255) } },
	Galaxy = { count = 68, size = 0.1, colors = { rgb(255, 255, 255), rgb(255, 255, 255), rgb(120, 230, 255), rgb(255, 130, 225) } },
	Shadow = { count = 8, size = 0.06, colors = { rgb(190, 110, 255) } },
}

---------------------------------------------------------------------------
-- Bauen
---------------------------------------------------------------------------
-- 17.12.2026 (Performance): Funkel-Tweens je Modell. Feste Schlüssel (schwache Instanz-Schlüssel verlieren in Roblox
-- Einträge); aufgeräumt bei clear() und Destroying des Modells.
local speckTweens: { [Model]: { Tween } } = {}

local function clear(model: Model)
	speckTweens[model] = nil -- 17.12.2026
	local folder = model:FindFirstChild(VariantLook.FOLDER)
	if folder then
		folder:Destroy()
	end
	local hl = model:FindFirstChild(VariantLook.HIGHLIGHT)
	if hl then
		hl:Destroy()
	end
	model:SetAttribute("VariantLook", nil)
	pcall(function()
		CollectionService:RemoveTag(model, VariantLook.TAG)
	end)
end

local function fxPart(name: string, cf: CFrame, size: Vector3, root: BasePart?, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Block
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.CastShadow = false
	if root then
		p.Anchored = false
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = p
		weld.Parent = p
	else
		p.Anchored = true
	end
	p.Parent = parent
	return p
end

local function emitter(recipe: Recipe, host: BasePart, k: number, strength: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = recipe.name
	e.Texture = recipe.texture
	e.Color = recipe.color
	e.Size = sizes(recipe.size, k)
	e.Transparency = plain(recipe.transparency)
	e.Rate = recipe.rate * strength
	e.Lifetime = NumberRange.new(recipe.life[1], recipe.life[2])
	e.Speed = NumberRange.new(recipe.speed[1] * k, recipe.speed[2] * k)
	local spread = recipe.spread or 12
	e.SpreadAngle = Vector2.new(spread, spread)
	e.LightEmission = recipe.lightEmission or 0
	e.LightInfluence = recipe.lightInfluence or 0
	if recipe.rotation then
		e.Rotation = NumberRange.new(recipe.rotation[1], recipe.rotation[2])
	end
	if recipe.rotSpeed then
		e.RotSpeed = NumberRange.new(recipe.rotSpeed[1], recipe.rotSpeed[2])
	end
	if recipe.accel then
		e.Acceleration = Vector3.new(0, recipe.accel * k, 0)
	end
	e.Drag = recipe.drag or 0
	e.ZOffset = (recipe.zOffset or 0) * k
	if recipe.squash then
		e.Squash = NumberSequence.new(recipe.squash)
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
	end
	if recipe.flipbook then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookMode = Enum.ParticleFlipbookMode.Loop
		e.FlipbookFramerate = NumberRange.new(18, 26)
		e.FlipbookStartRandom = true
	end
	e.EmissionDirection = Enum.NormalId.Top
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	e.Parent = host
	return e
end

local function rolePartsOf(model: Model): { BasePart }
	local out = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.5 then
			local role = d:GetAttribute("Role")
			if role == "g" or role == "gl" or role == "gd" or role == "gdd" or role == "b" or role == "bd" then
				table.insert(out, d)
			end
		end
	end
	return out
end

local FACES = { Vector3.xAxis, -Vector3.xAxis, Vector3.yAxis, Vector3.zAxis, -Vector3.zAxis }

local function addSpecks(model: Model, folder: Instance, variantId: string, k: number)
	local spec = SPECKS[variantId]
	if not spec then
		return
	end
	local parts = rolePartsOf(model)
	if #parts == 0 then
		return
	end
	-- grössere Teile häufiger wählen (Fläche)
	local weights = {}
	local total = 0
	for i, p in parts do
		local s = p.Size
		local w = s.X * s.Y + s.Y * s.Z + s.X * s.Z
		weights[i] = w
		total += w
	end
	local rng = Random.new(#parts * 7919 + spec.count)
	local client = RunService:IsClient()
	for _ = 1, spec.count do
		local pick = rng:NextNumber() * total
		local host = parts[#parts]
		for j, w in weights do
			pick -= w
			if pick <= 0 then
				host = parts[j]
				break
			end
		end
		-- Punkt auf einer Seitenfläche (nicht unten)
		local half = host.Size / 2
		local n = FACES[rng:NextInteger(1, #FACES)]
		local offset = Vector3.new(
			if n.X ~= 0 then n.X * half.X else rng:NextNumber(-0.85, 0.85) * half.X,
			if n.Y ~= 0 then n.Y * half.Y else rng:NextNumber(-0.85, 0.85) * half.Y,
			if n.Z ~= 0 then n.Z * half.Z else rng:NextNumber(-0.85, 0.85) * half.Z
		)
		local d = spec.size * k * rng:NextNumber(0.6, 1.3)
		local speck = Instance.new("Part")
		speck.Name = "Speck"
		speck.Shape = Enum.PartType.Ball
		speck.Material = Enum.Material.Neon
		speck.Color = spec.colors[rng:NextInteger(1, #spec.colors)]
		speck.Size = Vector3.new(d, d, d)
		speck.CFrame = host.CFrame * CFrame.new(offset)
		speck.CanCollide = false
		speck.CanTouch = false
		speck.CanQuery = false
		speck.Massless = true
		speck.CastShadow = false
		if host.Anchored then
			speck.Anchored = true
		else
			speck.Anchored = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = host
			weld.Part1 = speck
			weld.Parent = speck
		end
		speck.Parent = folder
		if client then
			-- funkeln: Grösse pulsiert (läuft in der Engine, kein Skript pro Frame)
			local info = TweenInfo.new(rng:NextNumber(0.35, 0.9), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, rng:NextNumber(0, 1.2))
			local small = d * 0.15
			local tween = TweenService:Create(speck, info, { Size = Vector3.new(small, small, small) })
			tween:Play()
			-- 17.12.2026 (Performance): merken, damit VariantLook.setSpecks sie weit weg von der Kamera pausieren kann
			local list = speckTweens[model]
			if list == nil then
				list = {}
				speckTweens[model] = list
				model.Destroying:Once(function()
					speckTweens[model] = nil
				end)
			end
			table.insert(list :: { Tween }, tween)
		end
	end
end

--- 21.12.2026 (Wunsch des Nutzers: "mehr Galaxy"): zwei schräge Umlaufbahnen mit Lichtspur um den Dino. Jede Bahn ist ein
--- winziges unsichtbares Teil in der Mitte (vergrössert die Modell-Box nicht), das VariantLook.step dreht; am Rand laufen
--- zwei "Planeten" mit Schweif und Sternenstaub. Nur in der Welt sichtbar (Trails und Partikel fehlen im ViewportFrame).
local ORBITS = {
	{ tilt = CFrame.Angles(math.rad(16), 0, math.rad(12)), speed = 1.7, colors = { rgb(150, 240, 255), rgb(70, 120, 255), rgb(150, 50, 230) } },
	{ tilt = CFrame.Angles(math.rad(-20), 0, math.rad(-24)), speed = -1.25, colors = { rgb(255, 180, 240), rgb(240, 70, 210), rgb(70, 80, 240) } },
}

local function addOrbits(folder: Instance, cf: CFrame, size: Vector3, root: BasePart?, k: number)
	if root == nil then
		return
	end
	local radius = math.min((size.X + size.Z) / 4 * 1.15, size.Y * 1.25)
	for i, orbit in ORBITS do
		local disc = Instance.new("Part")
		disc.Name = "GalaxyOrbit"
		disc.Size = Vector3.new(0.2, 0.2, 0.2)
		disc.Transparency = 1
		disc.CanCollide = false
		disc.CanTouch = false
		disc.CanQuery = false
		disc.CastShadow = false
		disc.Massless = true
		disc.Anchored = false
		disc.CFrame = cf * orbit.tilt
		local weld = Instance.new("Weld")
		weld.Name = "Orbit"
		weld.Part0 = root
		weld.Part1 = disc
		weld.C0 = root.CFrame:ToObjectSpace(disc.CFrame)
		weld:SetAttribute("Base", weld.C0.Rotation)
		weld:SetAttribute("Speed", orbit.speed)
		weld.Parent = disc
		for side = 0, 1 do
			local dir = CFrame.Angles(0, side * math.pi, 0)
			local r = radius * (if i == 1 then 1 else 0.86)
			local inner = Instance.new("Attachment")
			inner.CFrame = dir * CFrame.new(r - 0.16 * k, 0, 0)
			inner.Parent = disc
			local outer = Instance.new("Attachment")
			outer.CFrame = dir * CFrame.new(r + 0.16 * k, 0, 0)
			outer.Parent = disc
			local trail = Instance.new("Trail")
			trail.Name = "GalaxyTrail"
			trail.Attachment0 = inner
			trail.Attachment1 = outer
			trail.Color = seq(table.unpack(orbit.colors))
			trail.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.1),
				NumberSequenceKeypoint.new(0.6, 0.55),
				NumberSequenceKeypoint.new(1, 1),
			})
			trail.WidthScale = NumberSequence.new(1, 0.15)
			trail.Lifetime = 1.1
			trail.MinLength = 0.05
			trail.FaceCamera = true
			trail.LightEmission = 0.6
			trail.LightInfluence = 0
			trail.Parent = disc
			local planet = Instance.new("ParticleEmitter")
			planet.Name = "GalaxyPlanet"
			planet.Texture = TEX.glow
			planet.Color = ColorSequence.new(orbit.colors[1])
			planet.Size = NumberSequence.new(0.9 * k)
			planet.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0.25),
				NumberSequenceKeypoint.new(1, 1),
			})
			planet.Rate = 9
			planet.Lifetime = NumberRange.new(0.35)
			planet.Speed = NumberRange.new(0)
			planet.LightEmission = 0.8
			planet.LightInfluence = 0
			planet.LockedToPart = true
			planet.Parent = inner
			local dust = Instance.new("ParticleEmitter")
			dust.Name = "GalaxyDust"
			dust.Texture = TEX.sparkles
			dust.Color = seq(rgb(255, 255, 255), orbit.colors[2])
			dust.Size = NumberSequence.new(0.45 * k, 0)
			dust.Rate = 16
			dust.Lifetime = NumberRange.new(0.6, 1.1)
			dust.Speed = NumberRange.new(0.1 * k, 0.6 * k)
			dust.SpreadAngle = Vector2.new(180, 180)
			dust.Rotation = NumberRange.new(0, 360)
			dust.LightEmission = 0.8
			dust.LightInfluence = 0
			dust.Parent = inner
		end
		disc.Parent = folder
	end
end

--- Varianten-Look auf ein fertiges Dino-Modell legen (nach Farbe/Material). None entfernt alles.
function VariantLook.decorate(model: Model, variantId: string)
	clear(model)
	if not VariantLook.isVariant(variantId) or RECIPES[variantId] == nil then
		return
	end
	local okBox, boxCf, boxSize = pcall(function()
		return model:GetBoundingBox()
	end)
	if not okBox then
		return
	end
	local cf: CFrame = boxCf
	local size: Vector3 = boxSize
	local k = math.max(size.Y, 0.5) / 6
	local strength = VariantLook.strength(variantId)
	local root = model.PrimaryPart

	local folder = Instance.new("Folder")
	folder.Name = VariantLook.FOLDER

	addSpecks(model, folder, variantId, k)

	local body = fxPart("AuraBody", cf, size * 0.8, root, folder)
	local floorSize = Vector3.new(size.X * 1.1, 0.1, size.Z * 1.1)
	local floor = fxPart("AuraFloor", cf * CFrame.new(0, -size.Y / 2 + 0.05, 0), floorSize, root, folder)
	for _, recipe in RECIPES[variantId] do
		emitter(recipe, if recipe.on == "floor" then floor else body, k, strength)
	end
	if variantId == "Galaxy" then
		addOrbits(folder, cf, size, root, k)
	end
	local light = LIGHTS[variantId]
	if light then
		local l = Instance.new("PointLight")
		l.Name = "AuraLight"
		l.Color = light.color
		l.Brightness = light.brightness * strength
		l.Range = light.range * math.max(k, 0.6)
		l.Shadows = false
		l.Parent = body
	end
	folder.Parent = model

	local h = HIGHLIGHTS[variantId]
	if h then
		local hl = Instance.new("Highlight")
		hl.Name = VariantLook.HIGHLIGHT
		hl.FillColor = h.fill
		hl.FillTransparency = h.fillT
		hl.OutlineColor = h.outline
		hl.OutlineTransparency = h.outlineT
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Enabled = false -- der Controller schaltet die nächsten ein (Limit, nur in der Welt)
		hl.Parent = model
	end
	model:SetAttribute("VariantLook", variantId)
	pcall(function()
		CollectionService:AddTag(model, VariantLook.TAG)
	end)
end

--- 17.12.2026 (Wunsch des Nutzers: Performance ohne Qualitätsverlust): Funkel-Tweens eines Modells pausieren
--- (on = false) oder weiterlaufen lassen. Der Controller pausiert nur sehr weit weg von der Kamera (unsichtbar).
--- Gibt false zurück, solange noch Tweens in ihrer Verzögerung stecken (Pause wirkt dort nicht): dann später erneut rufen.
function VariantLook.setSpecks(model: Model, on: boolean): boolean
	local list = speckTweens[model]
	if list == nil then
		return true
	end
	local done = true
	for _, tween in list do
		local state = tween.PlaybackState
		if on then
			if state == Enum.PlaybackState.Paused then
				tween:Play()
			end
		elseif state == Enum.PlaybackState.Playing then
			tween:Pause()
		elseif state == Enum.PlaybackState.Delayed then
			done = false
		end
	end
	return done
end

--- Schaltet Aura (Partikel + Licht) eines Modells an/aus (Controller: Abstand, Leistung).
function VariantLook.setAura(model: Model, on: boolean)
	local folder = model:FindFirstChild(VariantLook.FOLDER)
	if not folder then
		return
	end
	for _, d in folder:GetDescendants() do
		if d:IsA("ParticleEmitter") or d:IsA("PointLight") or d:IsA("Trail") then
			d.Enabled = on
		end
	end
end

--- Animation pro Frame für Highlight-Farben (Controller, nur Welt-Modelle). t = os.clock().
function VariantLook.step(model: Model, variantId: string, t: number)
	if variantId == "Galaxy" then -- Umlaufbahnen drehen (Position aus C0 behalten, damit Model:ScaleTo stimmt)
		local folder = model:FindFirstChild(VariantLook.FOLDER)
		if folder then
			for _, disc in folder:GetChildren() do
				local weld = if disc.Name == "GalaxyOrbit" then disc:FindFirstChild("Orbit") else nil
				if weld and weld:IsA("Weld") then
					local base = weld:GetAttribute("Base")
					local speed = weld:GetAttribute("Speed")
					if typeof(base) == "CFrame" and type(speed) == "number" then
						weld.C0 = CFrame.new(weld.C0.Position) * base * CFrame.Angles(0, (t * speed) % (2 * math.pi), 0)
					end
				end
			end
		end
	end
	local hl = model:FindFirstChild(VariantLook.HIGHLIGHT)
	if not (hl and hl:IsA("Highlight") and hl.Enabled) then
		return
	end
	if variantId == "Rainbow" then
		hl.OutlineColor = Color3.fromHSV((t * 0.35) % 1, 0.85, 1)
		hl.FillColor = Color3.fromHSV((t * 0.35 + 0.5) % 1, 0.6, 1)
	elseif variantId == "Neon" then
		local w = 0.5 + 0.5 * math.sin(t * 5)
		hl.OutlineColor = C.Neon.main:Lerp(C.Neon.alt, 0.5 + 0.5 * math.sin(t * 1.3))
		hl.FillTransparency = 0.55 + 0.3 * w
	elseif variantId == "Shadow" then
		hl.OutlineTransparency = 0.35 + 0.25 * (0.5 + 0.5 * math.sin(t * 3))
	elseif variantId == "Galaxy" then
		hl.OutlineColor = rgb(110, 200, 255):Lerp(rgb(255, 110, 230), 0.5 + 0.5 * math.sin(t * 1.7))
	elseif variantId == "Gold" or variantId == "Diamond" then
		hl.OutlineTransparency = 0.05 + 0.3 * (0.5 + 0.5 * math.sin(t * 2.4))
	end
end

local shinyColors: { [string]: Color3 } = {
	-- 21.12.2026 (Wunsch des Nutzers): fast weiss, nur ein Hauch Blau
	g = Color3.fromRGB(215, 223, 227), gl = Color3.fromRGB(226, 238, 242),
	gd = Color3.fromRGB(181, 195, 203), gdd = Color3.fromRGB(146, 158, 171),
	b = Color3.fromRGB(240, 243, 245), bd = Color3.fromRGB(204, 213, 219),
}

-- Nur einmal beim Bau. Mehrere Begleiter teilen sich wenige Studs Boden,
-- deshalb keine überlappenden Lichtquellen oder grossen additiven Flächen.
--- 21.12.2026 (Wunsch des Nutzers): gleicher Look in Lobby und Park; Shiny leuchtet dabei sichtbar.
function VariantLook.soften(model: Model, variant: string)
	if variant == "None" then return end
	local shiny = variant == "Diamond"
	local galaxy = variant == "Galaxy" -- 21.12.2026 (Wunsch des Nutzers): auch in der Lobby klar als Galaxy erkennbar
	local fx = model:FindFirstChild("VariantLook")
	if fx then
		for _, obj in fx:GetDescendants() do
			if obj:IsA("PointLight") then
				if shiny then
					obj.Brightness = .7
					obj.Color = obj.Color:Lerp(Color3.new(1, 1, 1), .7)
				else
					obj:Destroy()
				end
			elseif galaxy and obj:IsA("ParticleEmitter") then
				local cloud = obj.Name:find("Nebula") or obj.Name:find("Glow")
				obj.Rate *= if cloud then .5 else .6
				obj.LightEmission = math.min(obj.LightEmission, if cloud then .15 else .7)
				local keys = {}
				for _, key in obj.Transparency.Keypoints do
					table.insert(keys, NumberSequenceKeypoint.new(key.Time, 1 - (1 - key.Value) * (if cloud then .6 else .85)))
				end
				obj.Transparency = NumberSequence.new(keys)
			elseif obj:IsA("ParticleEmitter") then
				local haze = obj.Name:find("Aura") or obj.Name:find("Glow") or obj.Name:find("Nebula")
				obj.Rate *= if haze then .08 elseif shiny then .88 else .24
				obj.LightEmission = math.min(obj.LightEmission, if haze then .08 elseif shiny then .85 else .3)
				if shiny then -- Funken weisser
					local colors = {}
					for _, key in obj.Color.Keypoints do
						table.insert(colors, ColorSequenceKeypoint.new(key.Time, key.Value:Lerp(Color3.new(1, 1, 1), .7)))
					end
					obj.Color = ColorSequence.new(colors)
				end
				local keys = {}
				for _, key in obj.Transparency.Keypoints do
					local opacity = (1 - key.Value) * (if haze then .18 elseif shiny then .95 else .56)
					table.insert(keys, NumberSequenceKeypoint.new(key.Time, 1 - opacity))
				end
				obj.Transparency = NumberSequence.new(keys)
			elseif obj:IsA("BasePart") and obj.Name == "Speck" then
				if not shiny and not galaxy then
					obj.Material = Enum.Material.SmoothPlastic
					obj.Transparency = .28
				end
			end
		end
	end
	local hl = model:FindFirstChild("VariantLookHighlight")
	if hl and hl:IsA("Highlight") then
		if shiny then
			hl.FillColor = Color3.fromRGB(235, 245, 249)
		end
		hl.FillTransparency = if shiny then .84 else math.max(.94, hl.FillTransparency)
		hl.OutlineTransparency = if galaxy then .35 else .53
	end
	-- Eisblau mit unterscheidbaren Rücken-, Flanken- und Bauchtönen.
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") or part:GetAttribute("FaceInk") then continue end
		local role = part:GetAttribute("Role")
		if not role then continue end
		if variant == "Diamond" and role ~= "am" and role ~= "k" and role ~= "p" and role ~= "pd" then
			local shade = shinyColors[role]
			if shade then part.Color = shade end
			-- helle Stellen glühen eisblau
			part.Material = if role == "gl" then Enum.Material.Neon else Enum.Material.SmoothPlastic
			part.Reflectance = .08
			part.Transparency = 0
		elseif part.Material == Enum.Material.Neon and role ~= "am" then
			part.Material = Enum.Material.SmoothPlastic
		end
	end
end

return VariantLook
