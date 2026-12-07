--!strict
--[[
	DinoBuilder – baut aus den Daten in Shared.ModelData ein animierbares Klotz-Modell.

	    local DinoBuilder = require(ReplicatedStorage.Shared.Modules.DinoBuilder)
	    local model = DinoBuilder.build("TyrannosaurusRex", {
	        variant = "Gold",        -- None, Gold, Diamond, Shadow, Neon, Galaxy, Rainbow
	        level = 25,              -- Wachstum über Config.Leveling.getLevelScale
	        rarity = "Legendary",    -- Grösse über Config.Rarities[...].modelScale
	        -- scale = 1.5,          -- statt level/rarity: fester Faktor (1 = Gewöhnlich Level 1 ≈ Spielergrösse)
	        detail = "full",         -- "full" (Karte/Kampf) oder "low" (Begleiter/Park: ohne Zähne, Schuppenlinien ...)
	        animated = true,         -- true: Motor6D-Rig + AnimationController; false: alles verankert, ohne Gelenke
	        anchored = true,         -- Root verankert (Begleiter bewegt man per PivotTo)
	        cframe = CFrame.new(0, 0, 0), parent = workspace,
	    })

	Modell-Aufbau:
	- PrimaryPart "Root" (unsichtbar) liegt am Boden unter der Modellmitte. model:PivotTo(cf) stellt den Dino
	  mit den Füssen auf cf. Der Dino schaut nach -Z (LookVector).
	- Je Gelenk (Body, Neck, Head, Jaw, Tail1.., LegUpperL ...) wird das grösste Teil der Gruppe zum Träger und
	  bekommt den Gelenk-Namen. Ein Motor6D gleichen Namens sitzt darin (Part0 = Träger des Eltern-Gelenks).
	  Alle anderen Teile der Gruppe hängen per Weld am Träger. Gelenk-Achsen sind am Modell ausgerichtet
	  (X rechts, Y oben, Z hinten): Kiefer öffnen = Drehung um X.
	- Jedes sichtbare Teil hat das Attribut "Role" (Farbrolle g, gl, gd, gdd, b, bd, p, pd, w, k, am).

	Varianten: DinoBuilder.applyVariant(model, id) ändert nur Farbe/Material (Form bleibt).
	Regenbogen: DinoBuilder.setHueShift(model, shift 0..1) jede Frame aufrufen (macht die Zieh-UI).
	Effekte (Glitzern, Rauch, Sterne) baut die Zieh-UI auf das fertige Modell.
]]

local Shared = script.Parent.Parent
local ModelData = require(script.Parent.Parent.ModelData)

export type BuildOptions = {
	variant: string?,
	level: number?,
	rarity: string?,
	scale: number?,
	detail: string?,
	animated: boolean?,
	anchored: boolean?,
	castShadow: boolean?,
	cframe: CFrame?,
	parent: Instance?,
}

local DinoBuilder = {}

--- Einstellungen (alle offen, leicht änderbar).
DinoBuilder.Settings = {
	-- Lage der Spitze einer CornerWedgePart in Teil-Koordinaten (Anteil der Grösse). Die Pyramiden-Zähne
	-- werden so verschoben, dass die Spitze mittig sitzt. IN STUDIO PRÜFEN: wirken Zahnspitzen versetzt,
	-- Vorzeichen von X/Z umdrehen.
	cornerWedgeApex = Vector3.new(0.5, 0.5, -0.5),
	-- Nur Teile ab diesem Volumen (Studs³ bei Massstab 1) werfen Schatten.
	shadowMinVolume = 2.5,
	material = Enum.Material.SmoothPlastic,
	-- true: Vorlage einmal bauen, klonen und mit Model:ScaleTo skalieren (schnell).
	-- false: jedes Mal direkt im Zielmassstab bauen (falls ScaleTo Probleme macht).
	useScaleTo = true,
	-- Platzhalter-Modell, wenn es für eine ID noch keine Daten gibt (Entwicklung).
	fallbackId = "TyrannosaurusRex",
	-- Fallbacks, falls Shared.Config fehlt
	rarityScale = { Common = 1.0, Uncommon = 1.15, Rare = 1.35, Epic = 1.6, Legendary = 2.0, Mythic = 2.6, Secret = 3.3 },
	levelMaxGrowth = 0.6,
	levelCurve = 0.5,
	maxLevel = 999,
}

--- Verbindliche Gelenk-Namen (je nach Bauplan ist nur ein Teil davon vorhanden).
DinoBuilder.JOINT_NAMES = {
	"Root", "Body", "Neck", "Neck2", "Neck3", "Neck4", "Head", "Jaw",
	"Tail1", "Tail2", "Tail3", "Tail4",
	"ArmUpperL", "ArmUpperR", "ArmLowerL", "ArmLowerR",
	"LegUpperL", "LegUpperR", "LegLowerL", "LegLowerR", "FootL", "FootR",
	"FrontUpperL", "FrontUpperR", "FrontLowerL", "FrontLowerR", "FrontFootL", "FrontFootR",
	"WingL", "WingR", "WingTipL", "WingTipR",
	"FlipperFrontL", "FlipperFrontR", "FlipperBackL", "FlipperBackR",
}

-- Varianten: nur Farbe/Material. Rollen ohne Eintrag in colors behalten ihre Grundfarbe.
DinoBuilder.VariantStyles = {
	Gold = {
		material = Enum.Material.Metal,
		reflectance = 0.25,
		colors = {
			g = Color3.fromRGB(255, 196, 54),
			gl = Color3.fromRGB(255, 225, 120),
			gd = Color3.fromRGB(214, 150, 30),
			gdd = Color3.fromRGB(160, 105, 20),
			b = Color3.fromRGB(255, 232, 160),
			bd = Color3.fromRGB(230, 190, 100),
			w = Color3.fromRGB(255, 248, 215),
		},
		keep = { k = true, am = true, p = true, pd = true },
	},
	Diamond = {
		material = Enum.Material.Glass,
		transparency = 0.25,
		reflectance = 0.1,
		tint = Color3.fromRGB(175, 238, 255),
		tintAmount = 0.75,
		keep = { k = true, am = true, p = true, pd = true },
	},
	Shadow = {
		colors = {
			g = Color3.fromRGB(24, 21, 30),
			gl = Color3.fromRGB(44, 38, 54),
			gd = Color3.fromRGB(13, 12, 17),
			gdd = Color3.fromRGB(7, 7, 10),
			b = Color3.fromRGB(36, 33, 44),
			bd = Color3.fromRGB(26, 24, 32),
			p = Color3.fromRGB(90, 15, 35),
			pd = Color3.fromRGB(50, 8, 20),
			w = Color3.fromRGB(190, 190, 205),
			k = Color3.fromRGB(255, 40, 60),
			am = Color3.fromRGB(220, 25, 50),
		},
		neonRoles = { am = true },
	},
	Neon = {
		darken = 0.3,
		neonRoles = { gd = true, gdd = true, am = true },
		keep = { k = true, w = true, p = true, pd = true },
	},
	Galaxy = {
		colors = {
			g = Color3.fromRGB(30, 18, 82),
			gl = Color3.fromRGB(90, 46, 160),
			gd = Color3.fromRGB(16, 10, 52),
			gdd = Color3.fromRGB(8, 5, 30),
			b = Color3.fromRGB(64, 50, 128),
			bd = Color3.fromRGB(46, 34, 100),
			w = Color3.fromRGB(240, 240, 255),
			am = Color3.fromRGB(150, 230, 255),
		},
		neonRoles = { am = true },
	},
	Rainbow = {
		rainbow = true,
		keep = { k = true, w = true, p = true, pd = true },
	},
}

-------------------------------------------------------------------------------- Konfig (optional)
local configCache: any = nil
local configLoaded = false
local function getConfig(): any
	if not configLoaded then
		configLoaded = true
		local m = Shared:FindFirstChild("Config")
		if m then
			local ok, result = pcall(require, m :: ModuleScript)
			if ok then
				configCache = result
			end
		end
	end
	return configCache
end

local fantasyCache: any = nil
local fantasyLoaded = false
local function getFantasy(): any
	if not fantasyLoaded then
		fantasyLoaded = true
		local data = Shared:FindFirstChild("Data")
		local m = data and data:FindFirstChild("FantasyDinos")
		if m then
			local ok, result = pcall(require, m :: ModuleScript)
			if ok then
				fantasyCache = result
			end
		end
	end
	return fantasyCache
end

--- Grössenfaktor aus Level, Seltenheit und Dino (1 = Gewöhnlich Level 1, Modell wie gebaut).
--- dinoId (optional): zusätzlicher Faktor aus Config.ModelSizes (zentral änderbar).
function DinoBuilder.scaleFor(level: number?, rarity: string?, dinoId: string?): number
	local s = 1
	local cfg = getConfig()
	if dinoId and cfg and cfg.ModelSizes and cfg.ModelSizes.get then
		s *= cfg.ModelSizes.get(dinoId)
	end
	if rarity then
		local def: any = nil
		if cfg and cfg.Rarities and cfg.Rarities.get then
			def = cfg.Rarities.get(rarity)
		end
		if def and def.modelScale then
			s *= def.modelScale
		else
			s *= (DinoBuilder.Settings.rarityScale :: any)[rarity] or 1
		end
	end
	if level then
		if cfg and cfg.Leveling and cfg.Leveling.getLevelScale then
			s *= cfg.Leveling.getLevelScale(level)
		else
			local st = DinoBuilder.Settings
			local t = math.clamp((level - 1) / math.max(st.maxLevel - 1, 1), 0, 1)
			s *= 1 + st.levelMaxGrowth * t ^ st.levelCurve
		end
	end
	return s
end

-------------------------------------------------------------------------------- ID auflösen
local warned: { [string]: boolean } = {}

-- Gibt die ID zurück, deren Daten gebaut werden, und ob es ein Ersatz ist.
local function resolveId(id: string): (string, boolean)
	if ModelData.has(id) then
		return id, false
	end
	local replacement: string? = nil
	local fantasy = getFantasy()
	if fantasy and fantasy[id] and fantasy[id].baseDinoId and ModelData.has(fantasy[id].baseDinoId) then
		replacement = fantasy[id].baseDinoId
	end
	if not replacement then
		local cfg = getConfig()
		local hybrid = cfg and cfg.Hybrids and cfg.Hybrids.get and cfg.Hybrids.get(id)
		if hybrid and hybrid.parents then
			for _, parentId in hybrid.parents do
				if ModelData.has(parentId) then
					replacement = parentId
					break
				end
			end
		end
	end
	local chosen = replacement or DinoBuilder.Settings.fallbackId
	if not warned[id] then
		warned[id] = true
		warn(("[DinoBuilder] Kein Modell für '%s' – benutze Platzhalter '%s'"):format(id, chosen))
	end
	return chosen, true
end

-------------------------------------------------------------------------------- Bauen
local function newPart(shape: string): BasePart
	if shape == "W" then
		return Instance.new("WedgePart")
	elseif shape == "P" then
		return Instance.new("CornerWedgePart")
	end
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Block
	return p
end

local function setupPart(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
end

local function buildModel(def: ModelData.ModelDef, detail: string, animated: boolean, scale: number, castShadow: boolean): Model
	local settings = DinoBuilder.Settings
	local model = Instance.new("Model")
	model.Name = def.id
	local low = detail == "low"
	local palette = def.palette

	local root = Instance.new("Part")
	root.Name = "Root"
	setupPart(root)
	root.Size = Vector3.new(0.6, 0.6, 0.6) * scale
	root.Transparency = 1
	root.CastShadow = false
	root.CFrame = CFrame.identity
	root.Parent = model

	local jointCF: { [string]: CFrame } = {}
	local jointParent: { [string]: string } = {}
	local jointOrder: { string } = {}
	for _, j in def.joints do
		local name = j[1] :: string
		jointCF[name] = CFrame.new((j[3] :: number) * scale, (j[4] :: number) * scale, (j[5] :: number) * scale)
		jointParent[name] = j[2] :: string
		table.insert(jointOrder, name)
	end

	local groups: { [string]: { BasePart } } = {}
	local apex = settings.cornerWedgeApex
	local shadowMin = settings.shadowMinVolume * scale * scale * scale
	for _, row in def.parts do
		local lod = row[5] :: number
		if low and lod > 1 then
			continue
		end
		local shape = row[4] :: string
		local size = row[6] :: { number }
		local pos = row[7] :: { number }
		local quat = row[8] :: { number }?
		local jointName = row[2] :: string
		local role = row[3] :: string
		local part = newPart(shape)
		part.Name = row[1] :: string
		setupPart(part)
		local sz = Vector3.new(size[1], size[2], size[3]) * scale
		part.Size = sz
		local offset: CFrame
		if quat then
			offset = CFrame.new(pos[1] * scale, pos[2] * scale, pos[3] * scale, quat[1], quat[2], quat[3], quat[4])
		else
			offset = CFrame.new(pos[1] * scale, pos[2] * scale, pos[3] * scale)
		end
		local cf = (jointCF[jointName] or CFrame.identity) * offset
		if shape == "P" then
			-- CornerWedge hat die Spitze an einer Ecke: so verschieben, dass sie mittig über der Basis liegt
			cf = cf * CFrame.new(-apex.X * sz.X, 0, -apex.Z * sz.Z)
		end
		part.CFrame = cf
		local c = palette[role]
		part.Color = if c then Color3.new(c[1], c[2], c[3]) else Color3.new(1, 0, 1)
		local mat = (row :: any).mat
		if type(mat) == "string" then
			part:SetAttribute("BaseMaterial", mat)
			local ok, enumMat = pcall(function()
				return (Enum.Material :: any)[mat]
			end)
			part.Material = if ok and enumMat then enumMat else settings.material
		else
			part.Material = settings.material
		end
		part.CastShadow = castShadow and (sz.X * sz.Y * sz.Z) >= shadowMin
		part:SetAttribute("Role", role)
		part.Parent = model
		local list = groups[jointName]
		if not list then
			list = {}
			groups[jointName] = list
		end
		table.insert(list, part)
	end

	if animated then
		-- 1) Träger je Gelenk = grösstes Teil der Gruppe, bekommt den Gelenk-Namen
		local anchors: { [string]: BasePart } = { Root = root }
		for _, jointName in jointOrder do
			if jointName == "Root" then
				continue
			end
			local best: BasePart? = nil
			local bestVol = -1
			local list = groups[jointName]
			if list then
				for _, p in list do
					local v = p.Size.X * p.Size.Y * p.Size.Z
					if v > bestVol then
						bestVol = v
						best = p
					end
				end
			end
			if not best then
				local dummy = Instance.new("Part")
				setupPart(dummy)
				dummy.Size = Vector3.new(0.2, 0.2, 0.2) * scale
				dummy.Transparency = 1
				dummy.CastShadow = false
				dummy.CFrame = jointCF[jointName]
				dummy.Parent = model
				best = dummy
			end
			local anchor = best :: BasePart
			anchor:SetAttribute("PartName", anchor.Name)
			anchor.Name = jointName
			anchors[jointName] = anchor
		end
		-- 2) Motor6D je Gelenk (Drehpunkt = Gelenk-Position, Achsen am Modell ausgerichtet) + Welds
		for _, jointName in jointOrder do
			if jointName == "Root" then
				continue
			end
			local anchor = anchors[jointName]
			local part0 = anchors[jointParent[jointName]] or root
			local jcf = jointCF[jointName]
			local motor = Instance.new("Motor6D")
			motor.Name = jointName
			motor.Part0 = part0
			motor.Part1 = anchor
			motor.C0 = part0.CFrame:Inverse() * jcf
			motor.C1 = anchor.CFrame:Inverse() * jcf
			motor.Parent = anchor
			local list = groups[jointName]
			if list then
				for _, p in list do
					if p ~= anchor then
						local weld = Instance.new("Weld")
						weld.Part0 = anchor
						weld.Part1 = p
						weld.C0 = anchor.CFrame:Inverse() * p.CFrame
						weld.C1 = CFrame.identity
						weld.Parent = p
					end
				end
			end
		end
		for _, child in model:GetChildren() do
			if child:IsA("BasePart") and child ~= root then
				child.Anchored = false
			end
		end
		local controller = Instance.new("AnimationController")
		controller.Name = "AnimationController"
		controller.Parent = model
		local animator = Instance.new("Animator")
		animator.Parent = controller
	end

	model.PrimaryPart = root
	model:SetAttribute("BodyPlan", def.bodyPlan)
	return model
end

local templates: { [string]: Model } = {}

--- Baut ein Dino-Modell (siehe Kopf der Datei für Optionen).
function DinoBuilder.build(dinoId: string, opts: BuildOptions?): Model
	local o: BuildOptions = opts or {}
	local detail = o.detail or "full"
	local animated = if o.animated == nil then true else o.animated
	local castShadow = if o.castShadow == nil then true else o.castShadow
	local modelId, isReplacement = resolveId(dinoId)
	local def = ModelData.get(modelId)
	if not def then
		error("[DinoBuilder] Keine Modell-Daten für " .. dinoId)
	end
	local scale = o.scale or DinoBuilder.scaleFor(o.level, o.rarity, dinoId)
	local model: Model
	if DinoBuilder.Settings.useScaleTo then
		local key = ("%s|%s|%s|%s"):format(modelId, detail, tostring(animated), tostring(castShadow))
		local template = templates[key]
		if not template then
			template = buildModel(def, detail, animated :: boolean, 1, castShadow :: boolean)
			templates[key] = template
		end
		model = template:Clone()
		if math.abs(scale - 1) > 1e-3 then
			model:ScaleTo(scale)
		end
	else
		model = buildModel(def, detail, animated :: boolean, scale, castShadow :: boolean)
	end
	model.Name = dinoId
	model:SetAttribute("DinoId", dinoId)
	model:SetAttribute("ModelId", modelId)
	model:SetAttribute("Detail", detail)
	model:SetAttribute("Scale", scale)
	if isReplacement then
		model:SetAttribute("MissingModel", true)
	end
	local root = model.PrimaryPart
	if root then
		root.Anchored = if o.anchored == nil then true else o.anchored
	end
	DinoBuilder.applyVariant(model, o.variant or "None")
	if o.cframe then
		model:PivotTo(o.cframe)
	end
	if o.parent then
		model.Parent = o.parent
	end
	return model
end

--- Ändert die Grösse eines fertigen Modells (z.B. beim Level-Up). scale wie in build().
function DinoBuilder.setScale(model: Model, scale: number)
	if DinoBuilder.Settings.useScaleTo then
		model:ScaleTo(scale)
	end
	model:SetAttribute("Scale", scale)
end

--- Motor6D eines Gelenks (z.B. "Jaw") oder nil.
function DinoBuilder.getJoint(model: Model, jointName: string): Motor6D?
	local carrier = model:FindFirstChild(jointName)
	if carrier then
		local m = carrier:FindFirstChild(jointName)
		if m and m:IsA("Motor6D") then
			return m
		end
	end
	return nil
end

--- Alle Gelenke eines Modells: { [Name] = Motor6D }.
function DinoBuilder.getJoints(model: Model): { [string]: Motor6D }
	local out: { [string]: Motor6D } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			out[d.Name] = d
		end
	end
	return out
end

--- Vorlagen-Cache leeren (z.B. nach Hot-Reload der Daten in Studio).
function DinoBuilder.clearCache()
	for _, m in templates do
		m:Destroy()
	end
	table.clear(templates)
end

-------------------------------------------------------------------------------- Varianten
local function basePalette(model: Model): { [string]: { number } }?
	local id = model:GetAttribute("ModelId")
	local def = ModelData.get(if type(id) == "string" then id else model.Name)
	return if def then def.palette else nil
end

local function forEachRolePart(model: Model, fn: (BasePart, string) -> ())
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local role = d:GetAttribute("Role")
			if type(role) == "string" then
				fn(d, role)
			end
		end
	end
end

local function toColor(c: { number }?): Color3
	if not c then
		return Color3.new(1, 0, 1)
	end
	return Color3.new(c[1], c[2], c[3])
end

--- Wendet eine Variante an (None, Gold, Diamond, Shadow, Neon, Galaxy, Rainbow). Nur Farbe/Material.
function DinoBuilder.applyVariant(model: Model, variantId: string)
	local palette = basePalette(model)
	if not palette then
		return
	end
	local style: any = (DinoBuilder.VariantStyles :: any)[variantId]
	if variantId ~= "None" and not style then
		warn("[DinoBuilder] Unbekannte Variante " .. tostring(variantId))
		variantId = "None"
	end
	local settings = DinoBuilder.Settings
	local mainH, mainS = toColor(palette.g):ToHSV()
	if mainS < 0.15 then
		mainH = 0.5
	end
	local neonA = Color3.fromHSV(mainH, 0.85, 1)
	local neonB = Color3.fromHSV((mainH + 0.5) % 1, 0.85, 1)

	-- Regenbogen: Lage entlang der Körperlänge (0..1) einmal merken
	local pivot = model:GetPivot()
	local length = 1
	if style and style.rainbow then
		local def = ModelData.get(tostring(model:GetAttribute("ModelId") or model.Name))
		local sc = model:GetAttribute("Scale")
		length = (if def then def.size[3] else 10) * (if type(sc) == "number" then sc else 1)
	end

	forEachRolePart(model, function(part, role)
		local base = toColor(palette[role])
		local baseMat = part:GetAttribute("BaseMaterial")
		local mat: Enum.Material = settings.material
		if type(baseMat) == "string" then
			local ok, m = pcall(function()
				return (Enum.Material :: any)[baseMat]
			end)
			if ok and m then
				mat = m
			end
		end
		local color = base
		local transparency = 0
		local reflectance = 0
		if style then
			local keep = style.keep and style.keep[role]
			if not keep then
				if style.colors and style.colors[role] then
					color = style.colors[role]
				end
				if style.tint then
					color = base:Lerp(style.tint, style.tintAmount or 0.5)
				end
				if style.darken then
					color = Color3.new(base.R * style.darken, base.G * style.darken, base.B * style.darken)
				end
				if style.material then
					mat = style.material
				end
				transparency = style.transparency or 0
				reflectance = style.reflectance or 0
			elseif style.colors and style.colors[role] then
				color = style.colors[role]
			end
			if style.neonRoles and style.neonRoles[role] then
				mat = Enum.Material.Neon
				if variantId == "Neon" then
					color = if role == "gdd" then neonB else neonA
				end
			end
			if style.rainbow then
				local rel = pivot:PointToObjectSpace(part.Position)
				part:SetAttribute("RainbowT", math.clamp(0.5 - rel.Z / length, 0, 1))
			end
		end
		part.Color = color
		part.Material = mat
		part.Transparency = transparency
		part.Reflectance = reflectance
	end)
	model:SetAttribute("Variant", variantId)
	if style and style.rainbow then
		DinoBuilder.setHueShift(model, 0)
	end
end

--- Regenbogen-Hook: verschiebt den Farbton aller Teile (shift 0..1). Die Zieh-UI ruft das z.B. jede Frame
--- mit (os.clock() * 0.2) % 1 auf. Augen, Zähne und Maul behalten ihre Farbe.
function DinoBuilder.setHueShift(model: Model, shift: number)
	local palette = basePalette(model)
	if not palette then
		return
	end
	local keep = (DinoBuilder.VariantStyles :: any).Rainbow.keep
	forEachRolePart(model, function(part, role)
		if keep[role] then
			return
		end
		local _, s, v = toColor(palette[role]):ToHSV()
		local t = part:GetAttribute("RainbowT")
		local hue = ((if type(t) == "number" then t else 0) * 0.8 + shift) % 1
		part.Color = Color3.fromHSV(hue, math.max(0.55, s), math.max(0.55, v))
	end)
end

return DinoBuilder
