--!strict
--[[
	UIStyle/Kit/VariantFrame.luau – 12.12.2026 (Wunsch des Nutzers): Varianten-Look auf Karten.

	Die Seltenheit bleibt Kartenfarbe und innerer Rand (Theme.cardColors). Die Variante kommt AUSSEN dazu, damit
	beides lesbar bleibt:
	  - Rahmen um die Karte (UIStroke mit UIGradient), animiert pro Variante:
	      Gold     Gold-Rahmen mit wanderndem Glanz        Shiny   weiss-blauer Rahmen, schneller Glanz
	      Rainbow  drehender Regenbogen                    Shadow  schwarz-violett, flackert
	      Neon     grün/pink, drehend und pulsierend       Galaxy  lila/blau/pink, drehend, mit Sternen
	    ab Rainbow (Rang 3) zusätzlich ein weicher äusserer Schein
	  - leichter Schimmer in Variantenfarbe über dem Kartenhintergrund (läuft langsam durch)
	  - 2D-Aura im Bildbereich (Partikel gehen im ViewportFrame nicht): Glitzer, Sterne, Rauch, Funken
	Stärke wächst mit dem Rang der Variante (VariantLook.tier).

	    local stop = VariantFrame.apply({ owner = button, card = button, face = face, image = imageArea,
	                                      variant = "Galaxy", corner = 12 })
	    stop() -- räumt alles weg
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fx = require(script.Parent.Fx)

local VariantFrame = {}

local lookModule: any = nil
local function look(): any
	if lookModule == nil then
		lookModule = false
		local ok, result = pcall(function()
			return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("VariantLook") :: ModuleScript)
		end)
		if ok then
			lookModule = result
		end
	end
	return if lookModule == false then nil else lookModule
end

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function seq(list: { Color3 }): ColorSequence
	local keys = {}
	for i, c in list do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#list - 1), c))
	end
	return ColorSequence.new(keys)
end

local function rainbow(): ColorSequence
	local keys = {}
	for i = 0, 6 do
		table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 0.8, 1)))
	end
	return ColorSequence.new(keys)
end

type Style = {
	border: ColorSequence,
	mode: string, -- "sweep" | "spin" | "flicker"
	speed: number,
	shimmer: Color3,
	particle: string, -- "sparkle" | "star" | "smoke" | "spark"
	colors: { Color3 },
}

local STYLES: { [string]: Style } = {
	Gold = {
		border = seq({ rgb(170, 105, 10), rgb(255, 200, 40), rgb(255, 250, 215), rgb(255, 200, 40), rgb(170, 105, 10) }),
		mode = "sweep", speed = 0.55, shimmer = rgb(255, 210, 70), particle = "sparkle",
		colors = { rgb(255, 225, 110), rgb(255, 250, 220), rgb(255, 190, 40) },
	},
	Diamond = {
		border = seq({ rgb(90, 190, 240), rgb(220, 250, 255), rgb(255, 255, 255), rgb(150, 235, 255), rgb(90, 190, 240) }),
		mode = "sweep", speed = 0.9, shimmer = rgb(210, 245, 255), particle = "sparkle",
		colors = { rgb(255, 255, 255), rgb(200, 245, 255), rgb(255, 255, 255) },
	},
	Rainbow = {
		border = rainbow(), mode = "spin", speed = 140, shimmer = rgb(255, 150, 220), particle = "sparkle",
		colors = {},
	},
	Shadow = {
		border = seq({ rgb(10, 5, 18), rgb(150, 70, 255), rgb(20, 8, 34), rgb(190, 120, 255), rgb(10, 5, 18) }),
		mode = "flicker", speed = 60, shimmer = rgb(40, 10, 70), particle = "smoke",
		colors = { rgb(12, 6, 22), rgb(30, 12, 50), rgb(6, 2, 12) },
	},
	Neon = {
		border = seq({ rgb(0, 255, 170), rgb(255, 50, 210), rgb(0, 255, 170), rgb(255, 50, 210), rgb(0, 255, 170) }),
		mode = "spin", speed = 200, shimmer = rgb(0, 255, 170), particle = "spark",
		colors = { rgb(0, 255, 170), rgb(255, 50, 210), rgb(200, 255, 240) },
	},
	Galaxy = {
		border = seq({ rgb(90, 40, 200), rgb(60, 140, 255), rgb(230, 80, 220), rgb(130, 80, 255), rgb(90, 40, 200) }),
		mode = "spin", speed = 90, shimmer = rgb(80, 40, 190), particle = "star",
		colors = { rgb(255, 255, 255), rgb(200, 220, 255), rgb(255, 200, 250) },
	},
}
VariantFrame.STYLES = STYLES

--- Rahmen-Verlauf einer Variante (z. B. für Abzeichen). nil bei None.
function VariantFrame.sequence(variantId: string?): ColorSequence?
	local s = if variantId then STYLES[variantId] else nil
	return if s then s.border else nil
end

local function tierOf(variantId: string): number
	local L = look()
	if L and L.tier then
		return L.tier(variantId)
	end
	local fallback = { Gold = 1, Diamond = 2, Rainbow = 3, Shadow = 4, Neon = 5, Galaxy = 6 }
	return fallback[variantId] or 1
end

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

--- Legt den Varianten-Look an. Rückgabe: Stopp-Funktion (räumt Animationen und Objekte weg).
function VariantFrame.apply(opts: { [string]: any }): () -> ()
	local variantId: string = opts.variant
	local style = STYLES[variantId]
	if style == nil then
		return function() end
	end
	local owner: Instance = opts.owner or opts.card
	local card: GuiObject = opts.card
	local face: GuiObject? = opts.face
	local image: GuiObject? = opts.image
	local corner: number = opts.corner or 12
	local tier = tierOf(variantId)
	local made: { Instance } = {}
	local stops: { () -> () } = {}

	-- 1) Rahmen aussen
	local pad = if tier >= 4 then 5 else 4
	local border = new("Frame", {
		Name = "VariantBorder",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, pad * 2, 1, pad * 2),
		BackgroundTransparency = 1,
		ZIndex = 2,
	}, card)
	table.insert(made, border)
	new("UICorner", { CornerRadius = UDim.new(0, corner + pad) }, border)
	local stroke = new("UIStroke", {
		Color = Color3.new(1, 1, 1),
		Thickness = if tier >= 4 then 4 else 3.5,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
	}, border)
	local gradient = new("UIGradient", { Color = style.border }, stroke)

	-- weicher äusserer Schein ab Rang 3
	local glowStroke: UIStroke? = nil
	local glowGradient: UIGradient? = nil
	if tier >= 3 then
		local gpad = pad + 5
		local glow = new("Frame", {
			Name = "VariantGlow",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, gpad * 2, 1, gpad * 2),
			BackgroundTransparency = 1,
			ZIndex = 1,
		}, card)
		table.insert(made, glow)
		new("UICorner", { CornerRadius = UDim.new(0, corner + gpad) }, glow)
		glowStroke = new("UIStroke", {
			Color = Color3.new(1, 1, 1),
			Thickness = 6,
			Transparency = 0.55,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}, glow)
		glowGradient = new("UIGradient", { Color = style.border }, glowStroke)
	end

	-- 2) Schimmer über dem Kartenhintergrund (unter Bild und Texten)
	local shimmerGradient: UIGradient? = nil
	if face then
		local shimmer = new("Frame", {
			Name = "VariantShimmer",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = style.shimmer,
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			ZIndex = 3,
		}, face)
		table.insert(made, shimmer)
		new("UICorner", { CornerRadius = UDim.new(0, corner) }, shimmer)
		local base = if variantId == "Shadow" then 0.45 else 0.62
		shimmerGradient = new("UIGradient", {
			Rotation = 35,
			Color = if variantId == "Rainbow" then rainbow() else ColorSequence.new(style.shimmer),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, base + 0.25),
				NumberSequenceKeypoint.new(0.4, base + 0.2),
				NumberSequenceKeypoint.new(0.5, base),
				NumberSequenceKeypoint.new(0.6, base + 0.2),
				NumberSequenceKeypoint.new(1, base + 0.3),
			}),
		}, shimmer)
	end

	-- 3) 2D-Aura im Bildbereich
	local bits: { { obj: GuiObject, x: number, phase: number, speed: number, size: number } } = {}
	if image then
		local layer = new("Frame", {
			Name = "VariantAura",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = if style.particle == "smoke" then 5 else 7,
		}, image)
		table.insert(made, layer)
		local count = 5 + tier * 2
		for i = 1, count do
			local colors = style.colors
			local color = if #colors > 0 then colors[(i % #colors) + 1] else Color3.fromHSV((i / count) % 1, 0.8, 1)
			local obj: GuiObject
			local size: number
			if style.particle == "smoke" then
				size = 0.22 + (i % 3) * 0.06
				obj = new("Frame", {
					Name = "Bit",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Size = UDim2.fromScale(size, size),
					SizeConstraint = Enum.SizeConstraint.RelativeXX,
					BackgroundColor3 = color,
					BackgroundTransparency = 0.4,
					BorderSizePixel = 0,
					ZIndex = 5,
				}, layer)
				new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, obj)
			elseif style.particle == "spark" then
				size = 0.06
				obj = new("Frame", {
					Name = "Bit",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Size = UDim2.new(0, 3, size * 2.5, 0),
					BackgroundColor3 = color,
					BorderSizePixel = 0,
					ZIndex = 7,
				}, layer)
				new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, obj)
			else
				size = if style.particle == "star" then 0.06 + (i % 3) * 0.025 else 0.1 + (i % 3) * 0.04
				obj = new("TextLabel", {
					Name = "Bit",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Size = UDim2.fromScale(size, size),
					SizeConstraint = Enum.SizeConstraint.RelativeXX,
					BackgroundTransparency = 1,
					Text = if style.particle == "star" and i % 2 == 0 then "•" else "✦",
					TextScaled = true,
					TextColor3 = color,
					Font = Enum.Font.GothamBold,
					ZIndex = 7,
				}, layer)
			end
			table.insert(bits, { obj = obj, x = ((i * 0.618) % 1) * 0.84 + 0.08, phase = (i * 0.37) % 1, speed = 0.35 + (i % 4) * 0.08, size = size })
		end
	end

	local rainbowBits = variantId == "Rainbow"
	table.insert(stops, Fx.animate(owner, function(now: number)
		-- Rahmen
		if style.mode == "spin" then
			gradient.Rotation = (now * style.speed) % 360
		elseif style.mode == "sweep" then
			gradient.Rotation = 35
			gradient.Offset = Vector2.new(((now * style.speed) % 2.4) - 1.2, 0)
		else -- flicker (Shadow)
			gradient.Rotation = (now * style.speed) % 360
			stroke.Transparency = 0.1 * (0.5 + 0.5 * math.sin(now * 13)) + 0.15 * math.max(0, math.sin(now * 2.3))
		end
		if variantId == "Neon" then
			stroke.Thickness = 3.5 + 1.2 * (0.5 + 0.5 * math.sin(now * 6))
		end
		local gs = glowStroke
		local gg = glowGradient
		if gs and gg then
			gg.Rotation = gradient.Rotation
			gg.Offset = gradient.Offset
			gs.Transparency = 0.45 + 0.3 * (0.5 + 0.5 * math.sin(now * 2.2))
		end
		-- Schimmer läuft schräg durch
		local sg = shimmerGradient
		if sg then
			sg.Offset = Vector2.new(((now * 0.25) % 2) - 1, 0)
		end
		-- 2D-Aura
		for i, b in bits do
			local t = (now * b.speed + b.phase) % 1
			local obj = b.obj
			if style.particle == "smoke" then
				-- Rauch steigt hinter dem Dino auf, wird grösser und blasser
				obj.Position = UDim2.fromScale(b.x + math.sin(now + i) * 0.04, 1.02 - t * 0.9)
				local s = b.size * (0.6 + t * 0.9)
				obj.Size = UDim2.fromScale(s, s)
				obj.BackgroundTransparency = 0.25 + 0.75 * t
			elseif style.particle == "spark" then
				-- Funken schiessen hoch
				obj.Position = UDim2.fromScale(b.x, 1 - t * 1.1)
				obj.BackgroundTransparency = t * t
			else
				-- Glitzer/Sterne: an fester Stelle funkeln (Galaxy) oder langsam steigen
				local y = if style.particle == "star" then ((b.phase * 1.7) % 0.9) + 0.05 else 0.95 - t * 0.85
				obj.Position = UDim2.fromScale(b.x, y)
				local tw = math.sin(t * math.pi)
				local label = obj :: TextLabel
				label.TextTransparency = 1 - tw
				label.Rotation = t * 90
				if rainbowBits then
					label.TextColor3 = Color3.fromHSV((now * 0.3 + i * 0.13) % 1, 0.8, 1)
				end
			end
		end
	end))

	return function()
		for _, stop in stops do
			stop()
		end
		table.clear(stops)
		for _, inst in made do
			inst:Destroy()
		end
		table.clear(made)
	end
end

return VariantFrame
