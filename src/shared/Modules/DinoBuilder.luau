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
	        fossil = false,          -- fossilisiert: Modell um Config.Leveling.fossilize.modelScaleBonus grösser (+5 %)
	        nameplate = false,       -- true: Grössenschild über dem Kopf (Name, Seltenheit, Variante, Level), siehe unten
	        ownerUserId = 123,       -- optional, nur Attribut (für Live-Wachstum / Effekte auf dem Client)
	        uid = "abc",             -- optional, nur Attribut (Dino-Instanz im Spielstand)
	        cframe = CFrame.new(0, 0, 0), parent = workspace,
	    })

	Grössenschild (Prompt: "Grössenschild über dem Kopf"): BillboardGui "Nameplate" am Root, Text wie Karte und
	Park-Sockel (Grössen-Label der Seltenheit, Name, Seltenheit · Variante · Lv). Global abschaltbar über
	DinoBuilder.Settings.nameplate.enabled, pro Aufruf über opts.nameplate. Nachträglich:
	DinoBuilder.setNameplate(model, true/false), DinoBuilder.updateNameplate(model) (nach Level-/Fossil-Änderung).

	Live-Wachstum: DinoBuilder.tweenScale(model, scale, seconds?) wächst sanft auf eine neue Grösse
	(Level-Up, Fossilisieren). DinoBuilder.setScale bricht ein laufendes Wachsen ab.
	Jedes gebaute Modell trägt den CollectionService-Tag "DinoModel" und die Attribute DinoId, ModelId, Scale,
	Variant, Level (falls übergeben), Fossil, Rarity (falls übergeben), OwnerUserId/Uid (falls übergeben).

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

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = script.Parent.Parent
local ModelData = require(script.Parent.Parent.ModelData)
local DinoArt = require(script.Parent.DinoArt)
local DinoFits = require(script.Parent.DinoFits)
local DinoSkin = require(script.Parent.DinoSkin)
local DinoIvory = require(script.Parent.DinoIvory)

export type BuildOptions = {
	variant: string?,
	level: number?,
	rarity: string?,
	scale: number?,
	detail: string?,
	animated: boolean?,
	anchored: boolean?,
	aura: boolean?, -- false: ohne Limited-/Secret-Aura
	castShadow: boolean?,
	fossil: boolean?,
	nameplate: boolean?,
	ownerUserId: number?,
	uid: string?,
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
	fossilScaleBonus = 0.05,
	--- CollectionService-Tag an jedem gebauten Modell (Live-Wachstum, Fossil-Effekt).
	tag = "DinoModel",
	--- Live-Wachstum (tweenScale): Dauer in Sekunden und Kurve (Back = kurz über das Ziel hinaus).
	growSeconds = 0.9,
	growEasing = Enum.EasingStyle.Back,
	--- Grössenschild über dem Kopf. enabled = false schaltet es überall ab (auch wenn opts.nameplate = true).
	-- STUDIO-TEST: Grösse, Abstand über dem Kopf und Lesbarkeit auf dem Handy.
	nameplate = {
		enabled = true,
		--- Ab dieser Distanz (Studs) ausgeblendet.
		maxDistance = 70,
		--- Abstand über der Modell-Oberkante in Studs (13.12.2026: 1.2 -> 0.5, Wunsch: "nicht zu hoch").
		margin = 0.8,
		--- 19.12.2026 (Wunsch des Nutzers: Schild kleiner, verdeckte den Dino): vorher 220, Schrift 22 / 14 / 15.
		width = 150,
		--- 13.12.2026: Schild im UI-Stil (Wunsch des Nutzers: "schön lesbar, wie unser Stil"): kein dunkler Kasten
		--- mehr, sondern weisser Name mit dunkler Kontur (Schrift wie die UI) und darunter eine farbige Pille in der
		--- Farbe der Seltenheit (Seltenheit · Variante · Lv). Grössen in Pixeln.
		styled = true,
		styleFont = Enum.Font.FredokaOne,
		outline = Color3.fromRGB(13, 14, 18),
		nameSize = 15,
		tagSize = 10,
		sizeLabelSize = 10,
		lineHeight = 18,
		textSize = 14,
		font = Enum.Font.GothamMedium,
		textColor = Color3.fromRGB(240, 240, 245),
		background = Color3.fromRGB(18, 22, 30),
		backgroundTransparency = 0.25,
		--- Grössen-Label der Seltenheit (Config.Rarities.sizeLabel, z.B. "RIESIG") als erste Zeile.
		showSizeLabel = false, -- 19.12.2026: aus, damit das Schild klein bleibt
		--- Text hinter dem Namen eines fossilisierten Dinos (leer = nichts).
		fossilSuffix = " · Fossil",
	},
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
	-- Glossy gold with distinct light and shadow planes in world and viewport lighting.
	Gold = {
		material = Enum.Material.SmoothPlastic,
		-- 16.12.2026 (Wunsch des Nutzers: Gold auf dem gelben Boden fast unsichtbar, "Helligkeit runter"):
		-- dunkleres, satteres Gold, weniger Glanz. Vorher g 255/205/50, gl 255/236/140, gd 238/168/30, gdd 190/120/15,
		-- b 255/232/160, bd 230/190/100, w 255/248/215, reflectance 0.16.
		reflectance = 0.08,
		colors = {
			g = Color3.fromRGB(222, 158, 28),
			gl = Color3.fromRGB(240, 196, 84),
			gd = Color3.fromRGB(190, 122, 16),
			gdd = Color3.fromRGB(140, 82, 10),
			b = Color3.fromRGB(236, 196, 112),
			bd = Color3.fromRGB(196, 150, 70),
			w = Color3.fromRGB(246, 228, 180),
		},
		keep = { k = true, am = true, p = true, pd = true },
	},
	-- 12.12.2026 (Wunsch des Nutzers): Shiny hell-perlmutt statt blass durchsichtig (Glitzer: VariantLook)
	Diamond = {
		material = Enum.Material.SmoothPlastic, -- Glas wirkt im ViewportFrame grau
		transparency = 0,
		reflectance = 0.25,
		tint = Color3.fromRGB(240, 253, 255),
		tintAmount = 0.9,
		neonRoles = { gl = true }, -- helle Stellen glühen weiss-blau (Glanz)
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
		darken = 0.2, -- 12.12.2026 (Wunsch des Nutzers): dunkler Körper, Neon-Linien stechen mehr heraus (vorher 0.3)
		neonRoles = { gd = true, gdd = true, am = true },
		keep = { k = true, w = true, p = true, pd = true },
	},
	Galaxy = {
		colors = {
			-- 21.12.2026 (Wunsch des Nutzers: klar anders als Shadow): Weltall-Blau, Magenta-Nebel und Cyan statt Violett
			g = Color3.fromRGB(26, 38, 128),
			gl = Color3.fromRGB(48, 88, 206),
			gd = Color3.fromRGB(104, 32, 156),
			gdd = Color3.fromRGB(12, 10, 50),
			b = Color3.fromRGB(160, 74, 206),
			bd = Color3.fromRGB(106, 42, 166),
			w = Color3.fromRGB(240, 240, 255),
			am = Color3.fromRGB(120, 240, 255),
		},
		-- 12.12.2026 (Wunsch des Nutzers): Nebel-Streifen leuchten (vorher nur das Maul)
		neonRoles = { am = true, gl = true },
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

--- Faktor des Fossil-Bonus (1.05 = +5 %) aus Config.Leveling.fossilize.modelScaleBonus.
function DinoBuilder.fossilFactor(): number
	local cfg = getConfig()
	local fossilize = cfg and cfg.Leveling and cfg.Leveling.fossilize
	local bonus = if fossilize and type(fossilize.modelScaleBonus) == "number"
		then fossilize.modelScaleBonus
		else DinoBuilder.Settings.fossilScaleBonus
	return 1 + bonus
end

--- Grössenfaktor aus Level, Seltenheit und Dino (1 = Gewöhnlich Level 1, Modell wie gebaut).
--- dinoId (optional): zusätzlicher Faktor aus Config.ModelSizes (zentral änderbar).
--- fossil (optional): fossilisierte Dinos sind um Config.Leveling.fossilize.modelScaleBonus grösser.
function DinoBuilder.scaleFor(level: number?, rarity: string?, dinoId: string?, fossil: boolean?): number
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
			-- getLevelScale(level, true) rechnet den Fossil-Bonus selbst ein (gleich wie LevelingService)
			s *= cfg.Leveling.getLevelScale(level, fossil == true)
		else
			local st = DinoBuilder.Settings
			local t = math.clamp((level - 1) / math.max(st.maxLevel - 1, 1), 0, 1)
			s *= 1 + st.levelMaxGrowth * t ^ st.levelCurve
			if fossil == true then
				s *= DinoBuilder.fossilFactor()
			end
		end
	elseif fossil == true then
		s *= DinoBuilder.fossilFactor()
	end
	return s
end

-------------------------------------------------------------------------------- ID auflösen
local warned: { [string]: boolean } = {}

-- Gibt die ID zurück, deren Daten gebaut werden, und ob es ein Ersatz ist.
local function resolveId(id: string): (string, boolean)
	-- 20.12.2026: Drachen haben ihr eigenes Modell (Config/Dragons, Spalte model), bis dahin das ihrer Dino-Art
	local Dragons = (require :: any)(((script.Parent :: Instance).Parent :: Instance):WaitForChild("Config"):WaitForChild("Dragons"))
	local dragonDino = Dragons.dinoOf(id)
	if dragonDino ~= nil then
		local own = Dragons.modelOf(id)
		if own ~= nil and ModelData.has(own) then
			return own, false
		end
		id = dragonDino
	end
	if ModelData.has(id) then
		return id, false
	end
	local replacement: string? = nil
	-- Fehler-Runde C (docs/ABGLEICH.md V4): Ersatz über den Basis-Dino eines Fantasy-Dinos entfernt.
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
	-- 21.12.2026: "S" = Kugel (Bommel und Zuckerguss der Weihnachts-Dinos)
	p.Shape = if shape == "S" then Enum.PartType.Ball else Enum.PartType.Block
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
	local textured = DinoSkin.includes(def.id)
	model.Name = def.id
	local low = detail == "low"
	local supports = if low then DinoFits.supports[def.id] else nil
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
		if not (supports and supports[row[1] :: string]) and not DinoArt.include(row[1], row[2], lod, low) then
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
		if textured then DinoIvory.mark(part, def.id, role, jointName) end
		part.Parent = model
		local list = groups[jointName]
		if not list then
			list = {}
			groups[jointName] = list
		end
		table.insert(list, part)
	end

	DinoArt.finish(model, groups, jointCF, def, low, setupPart, supports and supports.faceDetails)
	DinoFits.apply(model, def.id, scale)
	if textured then DinoSkin.finish(def, groups, low, scale) end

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
	local scale = o.scale or DinoBuilder.scaleFor(o.level, o.rarity, dinoId, o.fossil)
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
	if o.level then
		model:SetAttribute("Level", o.level)
	end
	if o.rarity then
		model:SetAttribute("Rarity", o.rarity)
	end
	model:SetAttribute("Fossil", o.fossil == true)
	if o.ownerUserId then
		model:SetAttribute("OwnerUserId", o.ownerUserId)
	end
	if o.uid then
		model:SetAttribute("Uid", o.uid)
	end
	local root = model.PrimaryPart
	if root then
		root.Anchored = if o.anchored == nil then true else o.anchored
	end
	DinoBuilder.applyVariant(model, o.variant or "None")
	if animated and detail == "full" and (dinoId == "Aureon" or dinoId == "Malgrath") then
		local angel = dinoId == "Aureon"
		for _, name in { "WingTipL", "WingTipR" } do
			local wing = model:FindFirstChild(name)
			if wing and wing:IsA("BasePart") then
				local sparks = Instance.new("ParticleEmitter")
				sparks.Name = if angel then "Starlight" else "Cinders"
				sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
				sparks.Color = if angel then ColorSequence.new(Color3.fromRGB(139, 252, 255), Color3.fromRGB(255, 212, 91))
					else ColorSequence.new(Color3.fromRGB(255, 167, 59), Color3.fromRGB(255, 22, 12))
				sparks.Rate = if angel then 8 else 13
				sparks.LightEmission = 1
				sparks.LightInfluence = 0
				sparks.Lifetime = NumberRange.new(0.6, 1.3)
				sparks.Speed = NumberRange.new(0.3 * scale, 0.8 * scale)
				sparks.SpreadAngle = Vector2.new(145, 145)
				sparks.Acceleration = Vector3.new(0, (if angel then -1.6 else 3.6) * scale, 0)
				sparks.RotSpeed = NumberRange.new(-120, 120)
				sparks.Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.27, scale * (if angel then 0.55 else 0.38)),
					NumberSequenceKeypoint.new(1, 0),
				})
				sparks.Parent = wing
			end
		end
	end
	if o.nameplate == true then
		DinoBuilder.setNameplate(model, true)
	end
	pcall(function()
		CollectionService:AddTag(model, DinoBuilder.Settings.tag)
	end)
	if o.cframe then
		model:PivotTo(o.cframe)
	end
	if o.parent then
		model.Parent = o.parent
	end
	-- 18.12.2026: Limited-Dinos (Shop-Paket) tragen ihre Aura aus Shared.Modules.SpecialFx (nur Client, volle Details)
	-- 18.12.2026: auch die 5 Secret-Ei-Dinos (Config/SecretEggs) tragen ihre Aura
	if o.aura ~= false and animated and detail == "full" and RunService:IsClient() and (DinoBuilder.isLimited(dinoId) or DinoBuilder.SECRET_EGG_AURA[dinoId] == true) then
		local okFx, SpecialFx = pcall(require, (script.Parent :: Instance):FindFirstChild("SpecialFx") :: ModuleScript)
		if okFx and type(SpecialFx) == "table" then
			local okAura, handle = pcall(SpecialFx.aura, model, dinoId)
			if okAura and handle then
				model.Destroying:Once(function()
					pcall(handle.Destroy)
				end)
			else
				warn("[DinoBuilder] Limited-Aura " .. dinoId .. ": " .. tostring(handle))
			end
		end
	end
	return model
end

-------------------------------------------------------------------------------- Grösse und Wachstum
local growTokens: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function applyScale(model: Model, scale: number)
	if DinoBuilder.Settings.useScaleTo then
		model:ScaleTo(scale)
	end
	model:SetAttribute("Scale", scale)
	-- STUDIO-TEST: ob Model:ScaleTo den Abstand des BillboardGui mitskaliert; hier wird er immer neu gesetzt.
	DinoBuilder.updateNameplateOffset(model)
end

--- Ändert die Grösse eines fertigen Modells sofort (bricht ein laufendes tweenScale ab). scale wie in build().
function DinoBuilder.setScale(model: Model, scale: number)
	growTokens[model] = nil
	applyScale(model, scale)
end

--- Lässt ein fertiges Modell sanft auf eine neue Grösse wachsen (Level-Up, Fossilisieren).
--- Ohne useScaleTo (Modelle im Zielmassstab gebaut) wird nur das Attribut gesetzt: dann neu bauen.
--- onDone (optional) läuft am Ende (nicht, wenn setScale oder ein neues tweenScale dazwischenkommt).
function DinoBuilder.tweenScale(model: Model, scale: number, seconds: number?, onDone: (() -> ())?)
	local settings = DinoBuilder.Settings
	local fromAttr = model:GetAttribute("Scale")
	local from = if type(fromAttr) == "number" then fromAttr else 1
	local duration = seconds or settings.growSeconds
	if not settings.useScaleTo or duration <= 0 or math.abs(scale - from) < 1e-4 then
		DinoBuilder.setScale(model, scale)
		if onDone then
			task.spawn(onDone)
		end
		return
	end
	local token = (growTokens[model] or 0) + 1
	growTokens[model] = token
	local start = os.clock()
	local connection: RBXScriptConnection? = nil
	connection = RunService.Heartbeat:Connect(function()
		if growTokens[model] ~= token then
			if connection then
				connection:Disconnect()
			end
			return
		end
		local alpha = math.clamp((os.clock() - start) / duration, 0, 1)
		local eased = TweenService:GetValue(alpha, settings.growEasing, Enum.EasingDirection.Out)
		local current = from + (scale - from) * eased
		if current > 0.05 then
			pcall(applyScale, model, current)
		end
		if alpha >= 1 then
			if connection then
				connection:Disconnect()
			end
			growTokens[model] = nil
			pcall(applyScale, model, scale)
			if onDone then
				task.spawn(onDone)
			end
		end
	end)
end

-------------------------------------------------------------------------------- Grössenschild
--- 18.12.2026: Limited-Dinos aus dem Shop-Paket (Config/Limited.luau) zeigen das Schild "LIMITED".
--- 18.12.2026 Secret-Ei-Dinos mit Aura aus Shared.Modules.SpecialFx (kein LIMITED-Schild).
DinoBuilder.SECRET_EGG_AURA = { Sternschwinge = true, Solarphoenix = true, Korallviathan = true, Chronodon = true, Aurorasaurus = true }
-- 20.12.2026: Kronarok (Bestenlisten-Belohnung) trägt die Kronen-Aura aus SpecialFx (kein LIMITED-Schild)
DinoBuilder.SECRET_EGG_AURA.Kronarok = true
-- 21.12.2026: die 5 Weihnachts-Dinos (Auren in Modules/XmasAuras)
-- 22.12.2026: dazu die 5 Weihnachts-Drachen
for _, dino in { "XmasRaptor", "XmasAnky", "XmasLongneck", "XmasTrike", "SantaRex", "XmasDragonGinger", "XmasDragonSnow", "XmasDragonCandy", "XmasDragonIce", "XmasDragonKrampus" } do
	DinoBuilder.SECRET_EGG_AURA[dino] = true
end
-- 21.12.2026: die 5 Drachen aus den Secret-Eiern (Auren in Modules/DragonAuras; die Limited-Drachen laufen über isLimited)
for _, dino in { "Sternschwinge", "Solarphoenix", "Korallviathan", "Chronodon", "Aurorasaurus" } do
	DinoBuilder.SECRET_EGG_AURA["Dragon_" .. dino] = true
end
DinoBuilder.LIMITED_LABEL = "LIMITED"
DinoBuilder.LIMITED_COLOR = Color3.fromRGB(255, 64, 160)
local limitedConfig: any = nil
function DinoBuilder.isLimited(dinoId: string?): boolean
	if type(dinoId) ~= "string" then
		return false
	end
	if limitedConfig == nil then
		limitedConfig = false
		local shared = (script.Parent :: Instance).Parent
		local config = if shared then shared:FindFirstChild("Config") else nil
		local m = if config then config:FindFirstChild("Limited") else nil
		if m and m:IsA("ModuleScript") then
			local ok, result = pcall(require, m)
			if ok and type(result) == "table" and type(result.isShopDino) == "function" then
				limitedConfig = result
			end
		end
	end
	return limitedConfig ~= false and limitedConfig.isShopDino(dinoId) == true
end

local function displayNameOf(dinoId: string): string
	local cfg = getConfig()
	if cfg then
		local dino = cfg.Dinos and cfg.Dinos.get and cfg.Dinos.get(dinoId)
		if dino and dino.displayName then
			return dino.displayName
		end
		local hybrid = cfg.Hybrids and cfg.Hybrids.get and cfg.Hybrids.get(dinoId)
		if hybrid and hybrid.displayName then
			return hybrid.displayName
		end
	end
	return dinoId
end

local function hexOf(c: Color3): string
	return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

--- Text des Grössenschilds (RichText) wie Karte und Park-Sockel: Grössen-Label, Name, Seltenheit · Variante · Lv.
--- Gibt (text, Zeilenzahl) zurück. Auch für andere Schilder nutzbar (z.B. Park-Sockel).
function DinoBuilder.nameplateText(dinoId: string, info: { rarity: string?, variant: string?, level: number?, fossil: boolean? }): (string, number)
	local cfg = getConfig()
	local np = DinoBuilder.Settings.nameplate
	local rarityDef: any = nil
	if info.rarity and cfg and cfg.Rarities and cfg.Rarities.get then
		rarityDef = cfg.Rarities.get(info.rarity)
	end
	local color = if rarityDef and rarityDef.color then rarityDef.color else Color3.new(1, 1, 1)
	local colorHex = hexOf(color)
	local lines: { string } = {}
	if np.showSizeLabel and DinoBuilder.isLimited(dinoId) then
		table.insert(lines, `<b><font color="{hexOf(DinoBuilder.LIMITED_COLOR)}">{DinoBuilder.LIMITED_LABEL}</font></b>`)
	elseif np.showSizeLabel and rarityDef and type(rarityDef.sizeLabel) == "string" and rarityDef.sizeLabel ~= "" then
		table.insert(lines, `<b><font color="{colorHex}">{rarityDef.sizeLabel}</font></b>`)
	end
	local name = displayNameOf(dinoId)
	if info.fossil == true and np.fossilSuffix ~= "" then
		name ..= np.fossilSuffix
	end
	table.insert(lines, `<b>{name}</b>`)
	local parts: { string } = {}
	if rarityDef then
		table.insert(parts, `<font color="{colorHex}">{rarityDef.displayName or info.rarity}</font>`)
	elseif info.rarity then
		table.insert(parts, info.rarity)
	end
	local variant = info.variant
	if variant and variant ~= "None" then
		local vdef = cfg and cfg.Variants and cfg.Variants.get and cfg.Variants.get(variant)
		table.insert(parts, if vdef and vdef.displayName then vdef.displayName else variant)
	end
	if info.level then
		table.insert(parts, `Lv {info.level}`)
	end
	if #parts > 0 then
		table.insert(lines, table.concat(parts, " · "))
	end
	return table.concat(lines, "\n"), #lines
end

--- Höhe des Modells (Oberkante über dem Root) bei der aktuellen Grösse.
local function modelHeight(model: Model): number
	local id = model:GetAttribute("ModelId")
	local def = ModelData.get(if type(id) == "string" then id else model.Name)
	local sc = model:GetAttribute("Scale")
	local s = if type(sc) == "number" then sc else 1
	return (if def then def.size[2] else 6) * s
end

--- Setzt den Abstand des Grössenschilds nach einer Grössenänderung neu (macht setScale/tweenScale selbst).
function DinoBuilder.updateNameplateOffset(model: Model)
	local gui = model:FindFirstChild("Nameplate")
	if gui and gui:IsA("BillboardGui") then
		gui.StudsOffsetWorldSpace = Vector3.new(0, modelHeight(model) + DinoBuilder.Settings.nameplate.margin, 0)
	end
end

--- 13.12.2026: Teile des Schilds (Grössen-Label, Name, Farbe, Zeile "Seltenheit · Variante · Lv") ohne RichText.
local function nameplateParts(dinoId: string, info: { rarity: string?, variant: string?, level: number?, fossil: boolean? })
	local cfg = getConfig()
	local np = DinoBuilder.Settings.nameplate
	local rarityDef: any = nil
	if info.rarity and cfg and cfg.Rarities and cfg.Rarities.get then
		rarityDef = cfg.Rarities.get(info.rarity)
	end
	local sizeLabel = nil
	if np.showSizeLabel and rarityDef and type(rarityDef.sizeLabel) == "string" and rarityDef.sizeLabel ~= "" then
		sizeLabel = rarityDef.sizeLabel
	end
	if np.showSizeLabel and DinoBuilder.isLimited(dinoId) then
		sizeLabel = DinoBuilder.LIMITED_LABEL -- 18.12.2026: Limited-Dino (Shop-Paket)
	end
	local name = displayNameOf(dinoId)
	if info.fossil == true and np.fossilSuffix ~= "" then
		name ..= np.fossilSuffix
	end
	local parts: { string } = {}
	if rarityDef then
		table.insert(parts, tostring(rarityDef.displayName or info.rarity))
	elseif info.rarity then
		table.insert(parts, info.rarity)
	end
	local variant = info.variant
	if variant and variant ~= "None" then
		local vdef = cfg and cfg.Variants and cfg.Variants.get and cfg.Variants.get(variant)
		table.insert(parts, if vdef and vdef.displayName then vdef.displayName else variant)
	end
	if info.level then
		table.insert(parts, `Lv {info.level}`)
	end
	return {
		sizeLabel = sizeLabel,
		name = name,
		color = if rarityDef and rarityDef.color then rarityDef.color else Color3.fromRGB(120, 130, 145),
		detail = if #parts > 0 then table.concat(parts, " · ") else nil,
	}
end

--- 13.12.2026: baut den Inhalt des Schilds im UI-Stil neu auf (Name gross mit Kontur, farbige Pille darunter).
local function buildStyledNameplate(gui: BillboardGui, p: any)
	local np = DinoBuilder.Settings.nameplate
	gui:ClearAllChildren()
	local function stroke(parent: Instance, thickness: number, border: boolean?)
		local st = Instance.new("UIStroke")
		st.Color = np.outline
		st.Thickness = thickness
		st.LineJoinMode = Enum.LineJoinMode.Round
		if border then
			st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		end
		st.Parent = parent
	end
	local function label(name: string, text: string, size: number, color: Color3, order: number, thickness: number)
		local l = Instance.new("TextLabel")
		l.Name = name
		l.BackgroundTransparency = 1
		l.Font = np.styleFont
		l.TextSize = size
		l.TextColor3 = color
		l.Text = text
		l.Size = UDim2.new(1, 0, 0, size + 4)
		l.LayoutOrder = order
		stroke(l, thickness)
		l.Parent = gui
		return l
	end
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 1)
	layout.Parent = gui
	local h = 0
	if p.sizeLabel then
		label("SizeLabel", p.sizeLabel, np.sizeLabelSize, p.color, 1, 1.5)
		h += np.sizeLabelSize + 5
	end
	label("Name", p.name, np.nameSize, Color3.new(1, 1, 1), 2, 2.5)
	h += np.nameSize + 5
	if p.detail then
		local pillH = np.tagSize + 8
		-- Breite aus der Textbreite (AutomaticSize schnitt den Text in der BillboardGui ab)
		local okSize, textSize = pcall(function()
			return game:GetService("TextService"):GetTextSize(p.detail, np.tagSize, np.styleFont, Vector2.new(1000, 100))
		end)
		local textW = if okSize then textSize.X else #p.detail * np.tagSize * 0.55
		local pill = Instance.new("Frame")
		pill.Name = "Tag"
		pill.LayoutOrder = 3
		pill.Size = UDim2.fromOffset(math.ceil(textW) + 24, pillH)
		pill.BackgroundColor3 = p.color
		pill.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = pill
		stroke(pill, 2, true)
		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(175, 175, 175))
		grad.Parent = pill
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft = UDim.new(0, 8)
		padding.PaddingRight = UDim.new(0, 8)
		padding.Parent = pill
		local t = Instance.new("TextLabel")
		t.Name = "Text"
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = np.styleFont
		t.TextSize = np.tagSize
		t.TextColor3 = Color3.new(1, 1, 1)
		t.Text = p.detail
		stroke(t, 1.5)
		t.Parent = pill
		pill.Parent = gui
		h += pillH + 3
	end
	gui.Size = UDim2.fromOffset(math.max(np.width, (gui:FindFirstChild("Tag") and gui.Tag.Size.X.Offset or 0) + 8), h + 4)
end

--- Schreibt den Text des Grössenschilds neu aus den Attributen (Level, Fossil, Variant, Rarity).
function DinoBuilder.updateNameplate(model: Model)
	local gui = model:FindFirstChild("Nameplate")
	if not gui or not gui:IsA("BillboardGui") then
		return
	end
	local np = DinoBuilder.Settings.nameplate
	if np.styled then
		local dinoId = model:GetAttribute("DinoId")
		local level = model:GetAttribute("Level")
		local rarity = model:GetAttribute("Rarity")
		local variant = model:GetAttribute("Variant")
		buildStyledNameplate(gui, nameplateParts(if type(dinoId) == "string" then dinoId else model.Name, {
			rarity = if type(rarity) == "string" then rarity else nil,
			variant = if type(variant) == "string" then variant else nil,
			level = if type(level) == "number" then level else nil,
			fossil = model:GetAttribute("Fossil") == true,
		}))
		DinoBuilder.updateNameplateOffset(model)
		return
	end
	local dinoId = model:GetAttribute("DinoId")
	local level = model:GetAttribute("Level")
	local rarity = model:GetAttribute("Rarity")
	local variant = model:GetAttribute("Variant")
	local text, lines = DinoBuilder.nameplateText(if type(dinoId) == "string" then dinoId else model.Name, {
		rarity = if type(rarity) == "string" then rarity else nil,
		variant = if type(variant) == "string" then variant else nil,
		level = if type(level) == "number" then level else nil,
		fossil = model:GetAttribute("Fossil") == true,
	})
	gui.Size = UDim2.fromOffset(np.width, np.lineHeight * lines + 10)
	local label = gui:FindFirstChild("Text")
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
	DinoBuilder.updateNameplateOffset(model)
end

--- Grössenschild an- oder abschalten. Schaltet DinoBuilder.Settings.nameplate.enabled es ab, passiert nichts.
function DinoBuilder.setNameplate(model: Model, enabled: boolean)
	local existing = model:FindFirstChild("Nameplate")
	local np = DinoBuilder.Settings.nameplate
	if not enabled or not np.enabled then
		if existing then
			existing:Destroy()
		end
		return
	end
	if existing then
		DinoBuilder.updateNameplate(model)
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "Nameplate"
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = np.maxDistance
	gui.Active = false
	gui.Adornee = model.PrimaryPart
	gui.SizeOffset = Vector2.new(0, 0.5) -- 19.12.2026: Unterkante am Ankerpunkt, sonst hängt das halbe Schild im Dino
	if np.styled then
		gui.Parent = model
		DinoBuilder.updateNameplate(model)
		return
	end
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = np.background
	label.BackgroundTransparency = np.backgroundTransparency
	label.BorderSizePixel = 0
	label.RichText = true
	label.Font = np.font
	label.TextSize = np.textSize
	label.TextColor3 = np.textColor
	label.TextWrapped = true
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = label
	gui.Parent = model
	DinoBuilder.updateNameplate(model)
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
			if type(role) == "string" and not d:GetAttribute("FaceInk") then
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
		local color = if style then base else (part:GetAttribute("SkinColor") :: Color3?) or DinoArt.color(role, base)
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
		if not style or (style.keep and style.keep[role]) then
			local finish = part:GetAttribute("IvoryFinish")
			if type(finish) == "number" and mat ~= Enum.Material.Neon then
				color, reflectance = DinoIvory.polish(finish, color)
				mat = Enum.Material.Marble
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
	-- 12.12.2026 (Wunsch des Nutzers): Variante am ganzen Modell (Funkel-Punkte, Partikel-Aura, Licht, Umriss)
	local lookModule = script.Parent:FindFirstChild("VariantLook")
	if lookModule and lookModule:IsA("ModuleScript") then
		local okLook, look = pcall(require, lookModule)
		if okLook and type(look) == "table" and type(look.decorate) == "function" then
			local okDecorate, err = pcall(look.decorate, model, variantId)
			if not okDecorate then
				warn("[DinoBuilder] VariantLook: " .. tostring(err))
			end
		end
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
		-- 12.12.2026 (Wunsch des Nutzers): kräftiger Regenbogen (vorher min. 0.55 / 0.55)
		part.Color = Color3.fromHSV(hue, math.max(0.8, s), math.max(0.92, v))
	end)
end

return DinoBuilder
