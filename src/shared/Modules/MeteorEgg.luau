--!nonstrict
--[[
	MeteorEgg – Ei im Meteoriten-Krater (15.12.2026, Wunsch des Nutzers).

	Das Ei ist ein schlichtes Mesh-Ei aus dem Spiel (MeteorEgg.baseEgg, ReplicatedStorage/EggModels/<EggId> bzw. im Studio
	ServerStorage/MapModels/Eggs/<EggId>): nur die Schale und die Muster-Gruppe (Wellen), kein Kopf, kein Schmuck, kein
	Sockel/Nest/Rand. Ein Kern hinter der Schale schliesst die kleinen Löcher. Schale und Muster haben je Stufe eigene
	Farben; Rainbow wechselt die Farben.

	Stufen (MeteorEgg.kinds), häufig nach selten:
		None     weißes Ei   = Dino aus deinem besten aktuellen Ei, normal
		Gold     goldenes Ei = dasselbe Ei, Variante Gold
		Diamond  (Shiny), Rainbow, Shadow, Neon, Galaxy: dasselbe mit der jeweiligen Variante

	MeteorEgg.build(eggId, kind, scale?) -> Model. Pivot = Mitte des Eis. Attribute: EggId, EggKind.
	Effekte: Gold, Shiny, Rainbow, Shadow, Neon, Galaxy bekommen dieselbe Varianten-Optik wie die Dinos (VariantLook.decorate:
	Funkel-Punkte, Partikel-Aura, Licht, Umriss). Das Ei im Workspace aufstellen, den Rest macht VariantLookController.
	Rainbow: MeteorEgg.animate(model) lässt die Schale im Farbkreis laufen (nur im Client aufrufen).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local EggModel = require(script.Parent:WaitForChild("EggModel"))
local Variants = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("Variants"))

local MeteorEgg = {}

MeteorEgg.kinds = { "None", "Gold", "Diamond", "Rainbow", "Shadow", "Neon", "Galaxy" }

local MATERIAL = {
	Neon = Enum.Material.Neon,
}

--- Farben der Muster-Teile (zweite Mesh-Gruppe, z. B. Wellen/Flecken) je Stufe: a = hell/Akzent, b = Gegenfarbe.
local PATTERN = {
	None = { a = Color3.fromRGB(200, 215, 240), b = Color3.fromRGB(150, 165, 205) },
	Gold = { a = Color3.fromRGB(255, 244, 160), b = Color3.fromRGB(205, 120, 15) },
	-- Shiny: weißes Eis mit blauen Wellen. Neon: knallgrün mit Pink und Gelb. Damit sind beide klar unterscheidbar.
	Diamond = { a = Color3.fromRGB(255, 255, 255), b = Color3.fromRGB(20, 110, 235) },
	-- Rainbow: Regenbogenfarben (Rot, Grün, Blau, volle Sättigung), im Spiel läuft der Farbkreis
	Rainbow = { a = Color3.fromHSV(0.33, 1, 1), b = Color3.fromHSV(0.66, 1, 1) },
	-- Shadow: schwarz mit Violett. Galaxy: tiefblau mit Pink und Cyan (Sterne in der Aura). Damit klar unterscheidbar.
	Shadow = { a = Color3.fromRGB(205, 120, 255), b = Color3.fromRGB(95, 30, 170) },
	Neon = { a = Color3.fromRGB(255, 40, 200), b = Color3.fromRGB(255, 245, 60) },
	Galaxy = { a = Color3.fromRGB(255, 110, 230), b = Color3.fromRGB(80, 215, 255) },
}

--- Schalenfarbe je Stufe (überschreibt die UI-Farbe aus Config/Variants, damit die Eier unterscheidbar sind).
local SHELL = {
	None = Color3.fromRGB(255, 255, 255),
	Gold = Color3.fromRGB(255, 195, 40),
	-- Shiny: kräftiges Eisblau (Normal ist weiß), damit beide sofort unterscheidbar sind
	Diamond = Color3.fromRGB(70, 205, 255),
	Rainbow = Color3.fromHSV(0, 1, 1),
	Shadow = Color3.fromRGB(52, 32, 84), -- dunkles Violett, hebt sich vom schwarzen Rauch ab
	Neon = Color3.fromRGB(40, 255, 90),
	Galaxy = Color3.fromRGB(45, 30, 165),
}

--- Startfarbe der Schale je Stufe. Rainbow wird im Spiel animiert, hier die Startfarbe.
local function tintOf(kind: string): Color3
	return SHELL[kind] or Color3.new(1, 1, 1)
end

local function VariantLookRainbow(): ColorSequence
	local keys = {}
	for i = 0, 6 do
		table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 0.85, 1)))
	end
	return ColorSequence.new(keys)
end

local function luminance(c: Color3): number
	return c.R * 0.299 + c.G * 0.587 + c.B * 0.114
end

--- Schalenfarbe mit der ursprünglichen Helligkeit der Schalen-Gruppe (hell/dunkel bleibt erhalten).
local function shade(tint: Color3, ratio: number): Color3
	if ratio <= 1 then
		return tint:Lerp(Color3.new(), 1 - ratio)
	end
	return tint:Lerp(Color3.new(1, 1, 1), math.min(1, ratio - 1))
end

local function template(eggId: string): Instance?
	local shared = ReplicatedStorage:FindFirstChild("EggModels")
	local found = shared and shared:FindFirstChild(eggId)
	if found then
		return found
	end
	local root = ServerStorage:FindFirstChild("MapModels")
	local eggs = root and root:FindFirstChild("Eggs")
	return eggs and eggs:FindFirstChild(eggId)
end

--- Mesh-Ei, dessen Schale als einfaches Ei für alle Stufen dient (geschlossene Form, ohne Loch für den Kopf).
MeteorEgg.baseEgg = "Jura_3"

--- Dino-Aura kräftiger machen (Wunsch des Nutzers: erkennbarer, "krass", ohne Lichtstrahl): die Partikel aus
--- VariantLook.decorate werden größer, dichter und schneller, das Licht heller. Das Ei ist klein (ca. 3 Studs), die
--- Dino-Aura ist auf Dino-Größe (6 Studs) abgestimmt.
-- Große Wolken (Rauch/Nebel) kaum vergrößern, sonst verdecken sie das Ei; Funken und Glitzer deutlich mehr.
local BOOST = {
	cloud = { size = 1.15, rate = 1, speed = 1.2 }, -- smoke (Galaxy-Nebel)
	dark = { size = 0.55, rate = 0.35, speed = 1 }, -- fire_main (Shadow-Rauch, schwarz: das Ei muss erkennbar bleiben)
	glow = { size = 1.3, rate = 1.3, speed = 1.15 }, -- forcefield_glow
	spark = { size = 1.9, rate = 1.7, speed = 1.4 }, -- sparkles, sparks, Flammen, Blitze
	light = 1.3,
}

local function boostKind(texture: string): { size: number, rate: number, speed: number }
	if texture:find("fire_main", 1, true) then
		return BOOST.dark
	end
	if texture:find("smoke", 1, true) then
		return BOOST.cloud
	end
	if texture:find("forcefield_glow", 1, true) then
		return BOOST.glow
	end
	return BOOST.spark
end

local function scaleSequence(seq: NumberSequence, mul: number): NumberSequence
	local keys = {}
	for _, k in seq.Keypoints do
		table.insert(keys, NumberSequenceKeypoint.new(k.Time, k.Value * mul, k.Envelope * mul))
	end
	return NumberSequence.new(keys)
end

--- Aura und Muster der Stufe aufs Ei legen. Das Ei bleibt klein; Erkennbarkeit kommt aus Partikeln, Licht und
--- unterschiedlichen Farbwelten je Stufe (kein Lichtstrahl, Wunsch des Nutzers 15.12.2026).
local function boostAura(model: Model)
	local folder = model:FindFirstChild("VariantLook")
	if folder == nil then
		return
	end
	for _, d in folder:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			local b = boostKind(d.Texture)
			d.Size = scaleSequence(d.Size, b.size)
			d.Rate *= b.rate
			d.Speed = NumberRange.new(d.Speed.Min * b.speed, d.Speed.Max * b.speed)
		elseif d:IsA("PointLight") then
			d.Brightness *= BOOST.light
			d.Range *= 1.8
		end
	end
end

--- eggId = das Ei, aus dem der Dino kommt (Attribut EggId, für den Reward). Die Form ist immer das schlichte Ei.
function MeteorEgg.build(eggId: string?, kind: string?, scale: number?): Model
	local id = eggId or "Trias_1"
	local key = if kind ~= nil and Variants.byId[kind] ~= nil then kind else "None"
	local shellId = MeteorEgg.baseEgg
	local source = template(shellId)
	assert(source, "MeteorEgg: Ei-Modell fehlt: " .. shellId)

	local model = source:Clone()
	model.Name = "MeteorEgg_" .. id

	for _, descendant in model:GetDescendants() do
		if descendant:IsA("PackageLink") or descendant:IsA("Script") or descendant:IsA("LocalScript") then
			descendant:Destroy()
		end
	end
	-- Sockel, Nest, Rand, Effekt-Teile raus: nur das Ei bleibt.
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and EggModel.isDisplayPart(part.Name) then
			local node = part.Parent
			part:Destroy()
			if node ~= model and node:IsA("Model") and #node:GetChildren() == 0 then
				node:Destroy()
			end
		end
	end

	local groups, main = EggModel.shellStyle(shellId)
	-- Schlichtes Ei (Wunsch des Nutzers): nur Egg_*-Teile (Schale, Flecken, Risse). Kopf, Hals, Schmuck und Glanzpunkte
	-- fallen weg. Die Schale hat an den Flecken/Rissen Löcher: diese Teile bekommen die Schalenfarbe, damit das Ei
	-- geschlossen und einfarbig aussieht.
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and (part.Name:match("^Egg_(.+)$") == nil or part.Name == "Egg_gloss") then
			local node = part.Parent
			part:Destroy()
			if node ~= model and node:IsA("Model") and #node:GetChildren() == 0 then
				node:Destroy()
			end
		end
	end
	local tint = tintOf(key)
	local material = MATERIAL[key]
	local pattern = PATTERN[key]
	local mainLum = if main ~= nil then math.max(luminance(main), 0.001) else 1
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
			part.CastShadow = false
			local group = part.Name:match("^Egg_(.+)$") or part.Name
			local original = groups and groups[group]
			if original ~= nil then
				-- Schale: Farbe der Stufe mit der Helligkeit der Schalen-Gruppe
				local ratio = luminance(original) / mainLum
				part.Color = shade(tint, ratio)
				if key == "Rainbow" then
					part:SetAttribute("RainbowRatio", ratio)
				end
			elseif part.Name:match("^Egg_") ~= nil then
				-- Muster-Teile (z. B. Wellen, Flecken): erste Gruppe Farbe A, Gruppen mit Zahl (wave2) Farbe B
				local second = group:match("%d+$") ~= nil
				part.Color = if second then pattern.b else pattern.a
				if key == "Rainbow" then
					part:SetAttribute("RainbowRatio", 1)
					part:SetAttribute("RainbowOffset", if second then 0.66 else 0.33)
				end
			end
			if material ~= nil and part.Name:match("^Egg_") ~= nil then
				part.Material = material
			end
		end
	end

	-- Innerer Kern: die Schale hat kleine Löcher; dahinter liegt ein Ei-Kern in Schalenfarbe, damit sie geschlossen wirken.
	do
		local coreCf, coreSize = model:GetBoundingBox()
		local core = Instance.new("Part")
		core.Name = "Egg_core"
		core.Shape = Enum.PartType.Ball
		core.Size = coreSize * 0.9
		core.CFrame = coreCf
		core.Anchored, core.CanCollide, core.CanQuery, core.CanTouch, core.CastShadow = true, false, false, false, false
		core.Material = material or Enum.Material.SmoothPlastic
		core.Color = shade(tint, 0.9)
		if key == "Rainbow" then
			core:SetAttribute("RainbowRatio", 0.9)
		end
		core.Parent = model
	end

	local cf, size = model:GetBoundingBox()
	model.WorldPivot = cf
	model:SetAttribute("EggId", id)
	model:SetAttribute("EggKind", key)
	if scale ~= nil and scale ~= 1 then
		model:ScaleTo(scale)
	end

	-- Dino-Effekte (Wunsch des Nutzers): gleiche Funkel-Punkte, Partikel-Aura, Licht und Umriss wie bei den Dino-Varianten.
	-- VariantLook.decorate legt sie an und setzt den Tag "VariantLook" (VariantLookController schaltet sie in der Welt
	-- nach Abstand). Funkel-Punkte sitzen auf Teilen mit Role "g"; die Aura hängt per Weld am PrimaryPart.
	if key ~= "None" then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part:SetAttribute("Role", "g")
				if model.PrimaryPart == nil then
					model.PrimaryPart = part
				end
			end
		end
		local lookModule = script.Parent:FindFirstChild("VariantLook")
		if lookModule then
			local okLook, look = pcall(require, lookModule)
			if okLook and type(look) == "table" and type(look.decorate) == "function" then
				local okDecorate, err = pcall(look.decorate, model, key)
				if not okDecorate then
					warn("[MeteorEgg] VariantLook: " .. tostring(err))
				end
			end
		end
	end

	boostAura(model)
	if key == "Rainbow" and RunService:IsClient() then
		MeteorEgg.animate(model) -- Farbwechsel, endet mit dem Modell
	end
	return model
end

--- Rainbow-Schale im Farbkreis laufen lassen. Gibt die Verbindung zurück (endet, wenn das Modell zerstört wird).
function MeteorEgg.animate(model: Model): RBXScriptConnection?
	local parts = {}
	for _, part in model:GetDescendants() do
		local ratio = if part:IsA("BasePart") then part:GetAttribute("RainbowRatio") else nil
		if ratio ~= nil then
			table.insert(parts, { part = part, ratio = ratio, offset = part:GetAttribute("RainbowOffset") or 0 })
		end
	end
	if #parts == 0 then
		return nil
	end
	local connection
	connection = RunService.Heartbeat:Connect(function()
		if model.Parent == nil then
			connection:Disconnect()
			return
		end
		local t = os.clock() * 0.25
		for _, entry in parts do
			entry.part.Color = shade(Color3.fromHSV((t + entry.offset) % 1, 1, 1), entry.ratio)
		end
	end)
	return connection
end

return MeteorEgg
