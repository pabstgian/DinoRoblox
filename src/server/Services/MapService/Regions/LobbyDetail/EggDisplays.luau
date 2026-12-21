--!strict
--[[
	LobbyDetail/EggDisplays – die 28 Eier der Eier-Tribüne (09.12.2026). Gebaut von LobbyDetail/Stations (Station
	EggShop), in jeder Zeitalter-Kopie gleich: Stufe k = Map.ages[k], je Stufe Platz 1..7 aus Config/Eggs.luau
	(Vertrag der Spiellogik, nur gelesen: Name, Art, Farben, Preis, Währung). Fehlt Config/Eggs, stehen Platzhalter
	mit gleichen Teilen da.

	Je Ei ein Model "EggDisplay_<EggId>" (MeshSlot "EggDisplay", ModelStreamingMode Atomic, Fx "EggDisplay",
	Attribute EggId, PackId, Age, EggSlot, EggKind) im Ordner "EggDisplays". Rahmen: Mitte der Scheibe auf der Stufe,
	lokal -Z zur Bogen-Mitte (zum Platz). Teile:
	  Scheibe      Rand "EggRim" (Zweitfarbe des Eis, tiefer), Scheibe "EggDisc" (Boden-Farbe des Zeitalters der
	               Stufe), 3 Würfel "EggRimBit" auf dem Rand. Spezial-Ei: goldener Ring "EggGoldRing" darunter.
	  Nest         Mulde "EggNestBowl", Zweig-Ring aus "EggTwig"
	  Ei           Model "Egg_<EggId>" (MeshSlot "Egg", Fx "Egg", gleiche Attribute): Schale "EggShell" (Block mit
	               SpecialMesh Sphere), Muster je Art (Münzen-Ei 3 Tupfen, Fossil-Ei 2 Streifen + 1 Tupfen, Spezial-Ei
	               leuchtendes Band + 2 Tupfen + Aura "EggAura", Licht und Funkeln)
	  Spezial-Ei   Kronenschild "EggSpecialSign" ("SPECIAL") direkt am Preisschild
	  Preis        Schild "EggPrice" vor der Scheibe (Name, Preis aus Config/Eggs, sonst "?"). Seit 10.12.2026 steht
	               hinter der Zahl das UI-Icon der Währung (ImageLabel "PriceIcon", Config/UiIcons "coins" bzw.
	               "currency" wie im HUD), statt der Münze/des Fossils aus Teilen daneben
	  Schloss      Symbol auf dem Preisschild (linke Kante): Körper "EggLock", Schlüsselloch "EggLockHole", Bügel aus
	               3 Teilen ("EggShackle"); bis 10.12.2026 ein Schild "Locked" vor dem Ei
	  Kauf-Punkt   Marker "EggPrompt" (PackId, EggId) mit ProximityPrompt "EggBuyPrompt" (nur live, Attribute PackId,
	               EggId, LobbyAction = "EggBuy"; E öffnet 1 Ei, MenuController)
	  Kollision    unsichtbarer Zylinder "EggCollider" über Scheibe und Ei (seit 10.12.2026; Modell und Ei selbst
	               ohne Kollision). Nur Roblox, nicht im Python-Port (unsichtbar).
	Fertige Ei-Modelle (Ei + Nest + Scheibe aus einem Stück, assets/eggs/pc/<EggId>.glb, in Studio importiert):
	Liegt unter ServerStorage/MapModels/Eggs ein Model (oder MeshPart) mit dem Namen der EggId, ersetzt eine Kopie
	davon Scheibe, Nest und Ei ("EggRim", "EggDisc", "EggRimBit", "EggGoldRing", "EggNestBowl", "EggTwig" und das
	Model "Egg_<EggId>"). Die Kopie heisst "EggModel_<EggId>" (MeshSlot "EggModel"), wird so skaliert, dass die
	grösste waagrechte Kante = Scheiben-Durchmesser ist, steht mit der Unterkante auf der Stufe, Blick lokal -Z zum
	Platz (wie das Modell in Studio nach -Z schaut). Jedes Teil bekommt OpenColor / LockedColor (gesperrt dunkler).
	Licht und Funkeln des Spezial-Eis hängen dann am grössten Teil der Kopie. Preisschild, Schloss, Kauf-Punkt und
	das Kronenschild des Spezial-Eis am Preisschild bleiben. Fehlt das Modell, bleiben die Platzhalter.
	Gesperrt / offen pro Spieler (LobbyFxController, Spieler-Attribut UnlockedEggs über Eggs.isUnlocked): Teile mit
	OpenColor / LockedColor wechseln die Farbe, Teile mit OpenTransparency / LockedTransparency die Sichtbarkeit
	(Schloss nur gesperrt, Aura nur offen), Lichter und Partikel nur offen. Der Server baut den gesperrten Zustand.
	Masse: Config/Map.luau eggs und getLayout().tribune.slots, Aussehen: Config/MapLook/Lobby.luau eggs.
	Python-Port: tools/mapview/detail_lobby.py (egg_displays).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Parent.Contracts)
local Kit = require(script.Parent.Kit)

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")

--- Bild-ID eines UI-Icons (Config/UiIcons, gleiche Bilder wie im HUD), sonst nil.
local uiIconIds: any = nil
local function uiIcon(name: string): string?
	if uiIconIds == nil then
		local module = ConfigFolder:FindFirstChild("UiIcons")
		local ok, result = pcall(function()
			return if module ~= nil and module:IsA("ModuleScript") then (require :: any)(module) else nil
		end)
		uiIconIds = if ok and type(result) == "table" and type(result.assetIds) == "table" then result.assetIds else false
	end
	local id = if uiIconIds then uiIconIds[name] else nil
	return if type(id) == "string" and id ~= "" then id else nil
end

local Look = Kit.Look
local WHITE, BLACK = Kit.WHITE, Kit.BLACK
local NEON = Kit.NEON
local V3 = Vector3.new

local EggDisplays = {}

--- Teile der Platzhalter, die ein fertiges Ei-Modell ersetzt (gleich wie EGG_PLACEHOLDER_PARTS in detail_lobby.py).
local PLACEHOLDER_PARTS = {
	EggRim = true,
	EggDisc = true,
	EggRimBit = true,
	EggNestBowl = true,
	EggTwig = true,
	EggShell = true,
	EggSpot = true,
	EggBand = true,
	EggAura = true,
	EggGoldRing = true,
}
--- Gesperrt: Farben des Modells so viel Richtung dieses Dunkel (wie eggmodels.world_faces dim_to).
local MODEL_LOCKED = Color3.fromRGB(18, 18, 24)
local SHELL_LOCKED = Color3.fromRGB(5, 5, 5)

--- Arten je Platz, falls Config/Eggs fehlt (gleich wie Eggs.kindsPerTier).
local KINDS = { "Coins", "Coins", "Coins", "Coins", "Fossils", "Fossils", "Special" }

export type EggData = {
	id: string,
	age: string,
	slot: number,
	kind: string,
	name: string,
	color: Color3,
	accent: Color3,
	currency: string,
	priceText: string,
}

local eggsModule: any = nil
local function eggsConfig(): any
	if eggsModule == nil then
		local ok, result = pcall(function()
			return require(ConfigFolder:WaitForChild("Eggs", 5) :: ModuleScript)
		end)
		eggsModule = if ok and type(result) == "table" then result else false
		if not ok then
			warn(`[Map] Config/Eggs fehlt, Eier-Tribüne mit Platzhaltern: {result}`)
		end
	end
	return if eggsModule then eggsModule else nil
end

--- Preis kurz: 250, 5000, 30K, 1,5M.
function EggDisplays.formatPrice(value: number): string
	local function short(v: number, suffix: string): string
		if v == math.floor(v) then
			return string.format("%d%s", v, suffix)
		end
		return (string.gsub(string.format("%.1f%s", v, suffix), "%.", ","))
	end
	if value >= 1e9 then -- 20.12.2026: Preise der Drachenwelt (gleiche Kürzel wie Theme.abbreviate)
		return short(math.floor(value / 1e8) / 10, "B")
	elseif value >= 1e6 then
		return short(math.floor(value / 1e5) / 10, "M")
	elseif value >= 1e4 then
		return short(math.floor(value / 1e2) / 10, "K")
	end
	return string.format("%d", math.floor(value))
end

--- Daten eines Eis (Config/Eggs, sonst Platzhalter).
function EggDisplays.data(age: string, slot: number, fallback: Color3, fallbackAccent: Color3): EggData
	local id = `{age}_{slot}`
	local info: any = nil
	local mod = eggsConfig()
	if mod and type(mod.get) == "function" then
		local ok, result = pcall(mod.get, id)
		if ok and type(result) == "table" then
			info = result
		end
	end
	local kind = if info and type(info.kind) == "string" then info.kind else (KINDS[slot] or "Coins")
	local price = if info then info.price else nil
	local currency = if info and type(info.currency) == "string" then info.currency elseif kind == "Coins" then "Coins" else "Fossils"
	return {
		id = id,
		age = age,
		slot = slot,
		kind = kind,
		name = if info and type(info.displayName) == "string" then info.displayName else id,
		color = if info and typeof(info.color) == "Color3" then info.color else fallback,
		accent = if info and typeof(info.accent) == "Color3" then info.accent else fallbackAccent,
		currency = currency,
		priceText = if type(price) == "number" then EggDisplays.formatPrice(price) else Look.text.priceUnknown,
	}
end

--- Radius einer Ei-Ellipse (Breite w, Höhe h) in der Höhe y über der Mitte.
local function eggRadius(w: number, h: number, y: number): number
	return w / 2 * math.sqrt(math.max(0, 1 - (y / (h / 2)) ^ 2))
end

--- Grauwert (Helligkeit wie das Auge sie sieht), damit gesperrte Teile keine Farbe mehr zeigen.
local function grey(color: Color3): Color3
	local l = color.R * 0.299 + color.G * 0.587 + color.B * 0.114
	return Color3.new(l, l, l)
end

--- Farbe offen / gesperrt (gebaut wird gesperrt). Gesperrt immer ohne Farbe (10.12.2026, Wunsch des Nutzers:
--- vorher behielten bunte Ei-Modelle halb abgedunkelt ihren Farbton, z. B. das Wasserfall-Ei grün).
local function lockColor(part: BasePart, open: Color3, locked: Color3)
	locked = grey(locked)
	part:SetAttribute("OpenColor", open)
	part:SetAttribute("LockedColor", locked)
	part.Color = locked
end

--- Sichtbarkeit offen / gesperrt (gebaut wird gesperrt).
local function lockShow(part: BasePart, open: number, locked: number)
	part:SetAttribute("OpenTransparency", open)
	part:SetAttribute("LockedTransparency", locked)
	part.Transparency = locked
	for _, child in part:GetChildren() do
		if child:IsA("SurfaceGui") then
			child.Enabled = locked < 1
		end
	end
end

--- Vorlage des fertigen Ei-Modells (ServerStorage/MapModels/Eggs/<EggId>), sonst nil. In den Drachen-Arenen
--- (eggSet, gesetzt von SkyWorldBuilder.buildStations) zuerst das Drachen-Ei aus Config/DragonEggs (19.12.2026).
local function modelTemplate(eggId: string, eggSet: string?): Instance?
	if eggSet then
		local dragon = (require(ConfigFolder:WaitForChild("DragonEggs") :: ModuleScript) :: any).template(eggSet, eggId)
		if dragon then
			return dragon
		end
	end
	local root = ServerStorage:FindFirstChild("MapModels")
	local folder = root and root:FindFirstChild("Eggs")
	local template = folder and folder:FindFirstChild(eggId)
	if template and (template:IsA("Model") or template:IsA("BasePart")) then
		return template
	end
	return nil
end

--- Kopie des Ei-Modells, skaliert auf den Scheiben-Durchmesser D. Rückgabe: Model, Höhe (Studs), Versatz des
--- Drehpunkts gegenüber der Mitte der Unterkante (zum Hinstellen mit PivotTo).
local function scaledModel(template: Instance, eggId: string, D: number): (Model?, number, CFrame)
	local model: Model
	if template:IsA("Model") then
		model = template:Clone()
	else
		model = Instance.new("Model")
		local part = template:Clone()
		part.Parent = model
		model.PrimaryPart = part :: BasePart
	end
	-- Drachen-Eier haben ihre Farben schon; finish würde sie mit denen des Dino-Eis übermalen
	if not template:GetAttribute("DragonEgg") then
		require(ReplicatedStorage.Shared.Modules.EggModel).finish(model, eggId)
	end
	model.Name = "EggModel_" .. eggId
	local _, size = model:GetBoundingBox()
	local base = math.max(size.X, size.Z)
	if base <= 0.01 then
		model:Destroy()
		return nil, 0, CFrame.identity
	end
	model:ScaleTo(model:GetScale() * D / base)
	local bbCf, bbSize = model:GetBoundingBox()
	local bottom = bbCf * CFrame.new(0, -bbSize.Y / 2, 0)
	return model, bbSize.Y, bottom:ToObjectSpace(model:GetPivot())
end

-- Start dark until the local player has an unlock state. Keep the original
-- finish so the same pieces can switch back without changing the model.
local function lockShell(part: BasePart)
	local open = part:GetAttribute("OpenColor")
	lockColor(part, if typeof(open) == "Color3" then open else part.Color, SHELL_LOCKED)
	if part.Material ~= Enum.Material.SmoothPlastic then
		part:SetAttribute("OpenMaterial", part.Material.Name)
		part.Material = Enum.Material.SmoothPlastic
	end
	if part.Reflectance ~= 0 then
		part:SetAttribute("OpenReflectance", part.Reflectance)
		part.Reflectance = 0
	end
	if part.Transparency > 0 and part.Transparency < 1 then
		lockShow(part, part.Transparency, 0)
	end
end

-- Keep the silhouette on the stand's copy only. An occluded outline leaves the
-- original materials and the player's locked/unlocked colours untouched.
local function outlineShell(body: Instance)
	local outline = Instance.new("Highlight")
	outline.Name = "EggOutline"
	outline.Enabled = false
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.FillTransparency = 1
	outline.OutlineColor = Color3.new(0, 0, 0)
	outline.OutlineTransparency = 0
	outline.Parent = body
end

local function setEggAttributes(inst: Instance, d: EggData, tier: number)
	inst:SetAttribute("EggId", d.id)
	inst:SetAttribute("PackId", d.id)
	inst:SetAttribute("Age", d.age)
	inst:SetAttribute("EggSlot", d.slot)
	inst:SetAttribute("EggKind", d.kind)
	inst:SetAttribute("Tier", tier)
end

-- A fixed canvas keeps the outline and lettering proportional on all four tiers.
local function specialSign(c: Blocks.Ctx, priceCf: CFrame, priceWidth: number, priceHeight: number)
	local width = priceWidth * 1.22
	local height = width * 300 / 800
	local sign = Blocks.part(c, "EggSpecialSign", priceCf * CFrame.new(0, priceHeight / 2 + height * 0.418, -0.14),
		V3(width, height, 0.05), WHITE, Kit.deco(Enum.Material.SmoothPlastic))
	sign.Transparency = 1
	sign.CanQuery = false
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(800, 300)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.Parent = sign

	local rgb = Color3.fromRGB
	local ink = rgb(35, 13, 55)
	local function shade(item: GuiObject, a: Color3, b: Color3)
		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Color = ColorSequence.new(a, b)
		grad.Parent = item
	end
	local function plate(name: string, w: number, h: number, y: number, radius: number, color: Color3, z: number)
		local panel = Instance.new("Frame")
		panel.Name = name
		panel.AnchorPoint = Vector2.new(0.5, 0.5)
		panel.Position = UDim2.fromOffset(400, y)
		panel.Size = UDim2.fromOffset(w, h)
		panel.BackgroundColor3 = color
		panel.BorderSizePixel = 0
		panel.ZIndex = z
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, radius)
		corner.Parent = panel
		panel.Parent = gui
		return panel
	end
	plate("Outline", 760, 208, 184, 72, ink, 1)
	plate("Bevel", 736, 181, 185, 61, rgb(187, 76, 18), 2)
	shade(plate("Gold", 736, 174, 175, 60, WHITE, 3), rgb(255, 250, 170), rgb(255, 164, 20))
	plate("Inset", 710, 148, 175, 50, ink, 4)
	shade(plate("Enamel", 694, 132, 175, 43, WHITE, 5), rgb(154, 69, 231), rgb(67, 21, 131))

	local label = Instance.new("TextLabel")
	label.Name = "Title"
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(144, 116)
	label.Size = UDim2.fromOffset(512, 159)
	label.Text = Look.text.specialSign
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.TextColor3 = WHITE
	label.ZIndex = 6
	local border = Instance.new("UIStroke")
	border.Color = ink
	border.Thickness = 7
	border.Parent = label
	shade(label, WHITE, rgb(255, 215, 77))
	label.Parent = gui

	for _, side in {-1, 1} do
		local star = plate("Spark", 48, 48, 175, 7, WHITE, 6)
		star.Position = UDim2.fromOffset(400 + side * 298, 175)
		star.Rotation = 45
		shade(star, rgb(255, 253, 185), rgb(255, 176, 10))
		local edge = Instance.new("UIStroke")
		edge.Color = ink
		edge.Thickness = 5
		edge.Parent = star
	end
	local crown = uiIcon("crown")
	if crown then
		local crest = Instance.new("ImageLabel")
		crest.Name = "Crown"
		crest.BackgroundTransparency = 1
		crest.Position = UDim2.fromOffset(334, 0)
		crest.Size = UDim2.fromOffset(132, 121)
		crest.ScaleType = Enum.ScaleType.Fit
		crest.Image = crown
		crest.ZIndex = 7
		crest.Parent = gui
	end
end

--- Ein Ei-Ensemble. `frame` = Mitte der Scheibe auf der Stufe (Rahmen der Region), lokal -Z zum Platz.
local function buildOne(rc: Contracts.RegionCtx, st: Kit.Style, folder: Instance, frame: CFrame, s: any, tier: number, d: EggData, ground: Color3)
	local cfg = rc.config
	local eg = cfg.eggs
	local le = Look.eggs
	local lc = le.colors
	local col = st.col
	local model = Kit.model(folder, "EggDisplay_" .. d.id, "EggDisplay")
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	setEggAttributes(model, d, tier)
	local c = Blocks.sub(rc.blocks, model, frame)
	local D, k = s.disc, s.scale
	-- Fertiges Ei-Modell (falls importiert): vorher auf den Scheiben-Durchmesser skalieren
	local modules = ReplicatedStorage.Shared:FindFirstChild("Modules")
	-- 14.12.2026 (Wunsch des Nutzers: "bei der Tribüne sieht man keine Eier"): Die "DetailedEggShell"-Hülle brauchte
	-- ein Client-Skript, das im aktiven EggPreviewController fehlt (nur noch in ServerStorage.NoppenStand_20261214),
	-- darum blieb die Tribüne leer. Jetzt stehen die echten Ei-Modelle da, die auch das Ei-Kino beim Öffnen zeigt
	-- (ServerStorage/MapModels/Eggs, für den Client kopiert von EggModelService). Gesperrt ist nur die Schale schwarz,
	-- offen in ihren Farben. Nur wenn ein Modell fehlt: Block-Ei aus Shared/Modules/EggModel.
	local template = modelTemplate(d.id, (rc :: any).eggSet)
	local eggModuleScript = if template == nil and modules then modules:FindFirstChild("EggModel") else nil
	local detailed = false
	local eggMesh: Model?, meshH, meshOffset = nil, 0, CFrame.identity
	if template then
		local ok, m, h, off = pcall(scaledModel, template, d.id, D)
		if ok and m then
			eggMesh, meshH, meshOffset = m, h, off
		elseif not ok then
			warn(`[Map] Ei-Modell {d.id} nicht nutzbar: {m}`)
		end
	end
	local special = s.special
	local dimK = le.lockedDim
	local function dim(color: Color3): Color3
		return color:Lerp(BLACK, dimK)
	end
	local plain = Enum.Material.SmoothPlastic
	local h = eg.discHeight * k
	local rimTop = h - le.rimDrop * k
	local gold = col.gold
	local frameW = eg.specialFrame

	-- Scheibe (Spezial-Ei: goldener Ring darunter)
	if special then
		local ring = Kit.cylY(c, "EggGoldRing", 0, 0, rimTop * 0.75, 0, D + 2 * frameW, gold, Kit.solid(Blocks.material(Look.materials.metal), { shadow = false }))
		lockColor(ring, gold, dim(gold))
	end
	local rim = Kit.cylY(c, "EggRim", 0, 0, rimTop, 0, D, d.accent, Kit.solid(plain, { shadow = false }))
	lockColor(rim, d.accent, dim(d.accent))
	local disc = Kit.cylY(c, "EggDisc", 0, 0, h, 0, D * (1 - 2 * le.rim), ground, Kit.solid(plain, { shadow = false }))
	lockColor(disc, ground, dim(ground))
	local bit = le.rimBit * D
	local rb = D / 2 - le.rim * D / 2
	for i = 1, le.rimBits do
		local a = math.rad(-50 + (i - 1) * 85)
		local bc = if i % 2 == 1 then d.accent:Lerp(WHITE, 0.35) else d.accent:Lerp(BLACK, 0.2)
		local cube = Blocks.part(
			c,
			"EggRimBit",
			CFrame.new(math.sin(a) * rb, rimTop + bit / 2, math.cos(a) * rb) * CFrame.Angles(0, a + 0.4, 0),
			V3(bit, bit, bit),
			bc,
			Kit.deco(plain)
		)
		lockColor(cube, bc, dim(bc))
	end

	-- Nest: Mulde und Zweig-Ring
	local nest = le.nest
	local bowlH = le.bowl * k
	local bowl = Kit.cylY(c, "EggNestBowl", 0, h, h + bowlH, 0, (nest[1] + nest[2]) / 2 * D, lc.bowl, Kit.deco(Enum.Material.Wood))
	lockColor(bowl, lc.bowl, dim(lc.bowl))
	local nTwig = math.max(3, math.floor(le.twigs))
	local rTwig = (nest[1] + nest[2]) / 4 * D
	local twigLen = 2 * (nest[1] / 2 * D) * math.sin(math.pi / nTwig) + 0.3 * k
	local twigD = (nest[1] - nest[2]) / 2 * D
	local twigH = nest[3] * D
	for j = 1, nTwig do
		local a = (j - 1) * 2 * math.pi / nTwig + 0.3
		local tilt = if j % 2 == 0 then 0.18 else -0.12
		local tc = if j % 2 == 0 then lc.nestAlt else lc.nest
		local twig = Blocks.part(
			c,
			"EggTwig",
			CFrame.Angles(0, a, 0) * CFrame.new(0, h + twigH / 2, rTwig) * CFrame.Angles(tilt, 0, 0),
			V3(twigLen, twigH, twigD),
			tc,
			Kit.deco(Enum.Material.Wood)
		)
		lockColor(twig, tc, dim(tc))
	end

	-- Ei-Masse
	local ew, eh = le.egg[1] * D, le.egg[2] * D
	local cy = h + bowlH + le.hover * k + eh / 2
	local top = cy + eh / 2

	-- Ei (schwebt und dreht sich auf dem Client, nur offen)
	local eggModel = Kit.model(model, "Egg_" .. d.id, "Egg")
	setEggAttributes(eggModel, d, tier)
	local ectx = Blocks.sub(c, eggModel)
	local shell = Kit.ellipsoid(ectx, "EggShell", CFrame.new(0, cy, 0), V3(ew, eh, ew), d.color, Kit.deco(plain))
	shell.Reflectance = le.reflectance
	lockShell(shell)
	local spotD = le.spot * D
	local function spot(i: number, y: number)
		local ang = tier * 1.3 + d.slot * 1.7 + (i - 1) * 2.1
		local rr = eggRadius(ew, eh, y) - 0.1 * k
		local part = Kit.ball(ectx, "EggSpot", V3(math.cos(ang) * rr, cy + y, math.sin(ang) * rr), spotD, d.accent, Kit.deco(plain))
		lockShell(part)
	end
	local function band(y: number, neon: boolean)
		local bh = le.band * D
		local part = Kit.cylY(ectx, "EggBand", 0, cy + y - bh / 2, cy + y + bh / 2, 0, 2 * eggRadius(ew, eh, y) + 0.12 * k, d.accent, Kit.deco(if neon then NEON else plain))
		lockShell(part)
	end
	if d.kind == "Special" then
		band(0, true)
		spot(1, -eh / 2 * 0.5)
		spot(2, eh / 2 * 0.55)
	elseif d.kind == "Fossils" then
		band(-eh / 2 * 0.25, false)
		band(eh / 2 * 0.3, false)
		spot(1, eh / 2 * 0.65)
	else
		spot(1, -eh / 2 * 0.45)
		spot(2, eh / 2 * 0.1)
		spot(3, eh / 2 * 0.55)
	end
	if special then
		local sp = le.special
		local aura = Kit.ellipsoid(ectx, "EggAura", CFrame.new(0, cy, 0), V3(ew * sp.aura, eh * sp.aura, ew * sp.aura), d.color, Kit.deco(NEON))
		lockShow(aura, 0.82, 1)
		local light = Kit.light(shell, d.color, sp.light[1], sp.light[2])
		light.Enabled = false
		local emitter = Kit.emitter(shell, "eggSparkle")
		if emitter then
			emitter.Enabled = false
		end
	end
	eggModel.WorldPivot = c.origin * CFrame.new(0, cy, 0)
	-- Ei aus Shared/Modules/EggModel statt der einfachen Schale (14.12.2026, siehe oben)
	if eggModuleScript and eggModuleScript:IsA("ModuleScript") then
		local ok, built = pcall(function()
			local EM = (require :: any)(eggModuleScript)
			local m = EM.build(d.id, "World")
			local _, size = m:GetBoundingBox()
			if size.Y > 0.01 then
				m:ScaleTo(m:GetScale() * eh * 1.05 / size.Y)
			end
			local bbCf = m:GetBoundingBox()
			m:PivotTo(c.origin * CFrame.new(0, cy, 0) * bbCf:ToObjectSpace(m:GetPivot()).Rotation)
			local bb2 = m:GetBoundingBox()
			m:PivotTo(m:GetPivot() + ((c.origin * CFrame.new(0, cy, 0)).Position - bb2.Position))
			return m
		end)
		if ok and built then
			local biggest: BasePart? = nil
			for _, inst in built:GetDescendants() do
				if inst:IsA("BasePart") then
					lockShell(inst)
					if biggest == nil or inst.Size.Magnitude > (biggest :: BasePart).Size.Magnitude then
						biggest = inst
					end
				end
			end
			-- Licht und Funkeln (Spezial-Ei) von der Schale an das Modell, dann Schale und Muster weg
			if biggest then
				for _, inst in shell:GetChildren() do
					if inst:IsA("Light") or inst:IsA("ParticleEmitter") then
						inst.Parent = biggest
					end
				end
			end
			for _, inst in eggModel:GetChildren() do
				if inst:IsA("BasePart") and (inst.Name == "EggShell" or inst.Name == "EggSpot" or inst.Name == "EggBand") then
					inst:Destroy()
				end
			end
			built.Name = "EggBody"
			built.Parent = eggModel
		elseif not ok then
			warn(`[Map] Ei {d.id}: EggModel nicht gebaut: {built}`)
		end
	end
	Kit.fx(eggModel, "Egg", { Phase = tier * 1.3 + d.slot * 0.7, EggId = d.id })

	-- Preisschild vor der Scheibe (leicht nach hinten geneigt). Hinter der Zahl das UI-Icon der Währung
	-- (10.12.2026, Auftrag des Nutzers: gleiche Münze / gleicher Knochen wie im HUD statt der 3D-Münze daneben).
	local pw, ph = le.price[1] * k, le.price[2] * k
	local tilt = math.rad(le.priceTilt)
	local pz = -(s.footprint / 2 + 0.6 * k)
	local signCf = CFrame.new(0, ph / 2 * math.cos(tilt) + 0.2, pz) * CFrame.Angles(tilt, 0, 0)
	local PPS = 40
	local ps = le.priceStyle
	local priceSign = Blocks.sign(c, "EggPrice", signCf, V3(pw, ph, 0.25), ps.panelBottom, {
		Kit.line(d.name, ps.name, 1, "FredokaOne"),
		Kit.line(d.priceText, ps.price, 1.3, "LuckiestGuy"),
	}, WHITE, PPS)
	Kit.decoSign(priceSign)
	if special then
		specialSign(c, signCf, pw, ph)
	end
	-- Schild im UI-Stil (10.12.2026, Wunsch des Nutzers: simpler, schöner, zum Stil): das Teil selbst unsichtbar,
	-- die SurfaceGui zeichnet eine abgerundete Tafel wie die HUD-Fenster (Verlauf Urwald-Grün, dunkle Kontur,
	-- dünne Bernstein-Linie innen). Name klein in Creme, Preis gross in Bernstein.
	priceSign.Transparency = 1
	do
		local sg = priceSign:FindFirstChild("SignGui")
		local inner = sg and sg:FindFirstChild("Holder")
		if sg and inner then
			local panel = Instance.new("Frame")
			panel.Name = "Panel"
			panel.AnchorPoint = Vector2.new(0.5, 0.5)
			panel.Position = UDim2.fromScale(0.5, 0.5)
			panel.Size = UDim2.new(1, -ps.inset * 2, 1, -ps.inset * 2)
			panel.BackgroundColor3 = WHITE
			panel.BorderSizePixel = 0
			panel.Parent = sg
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(ps.corner, 0)
			corner.Parent = panel
			local gradient = Instance.new("UIGradient")
			gradient.Rotation = 90
			gradient.Color = if special then ColorSequence.new(Color3.fromRGB(62, 29, 96), Color3.fromRGB(31, 14, 52)) else ColorSequence.new(ps.panelTop, ps.panelBottom)
			gradient.Parent = panel
			local stroke = Instance.new("UIStroke")
			stroke.Color = if special then Color3.fromRGB(35, 13, 55) else ps.outline
			stroke.Thickness = ps.outlineWidth
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			stroke.Parent = panel
			local rim = Instance.new("Frame")
			rim.Name = "Rim"
			rim.BackgroundTransparency = 1
			rim.AnchorPoint = Vector2.new(0.5, 0.5)
			rim.Position = UDim2.fromScale(0.5, 0.5)
			rim.Size = UDim2.new(1, -ps.rimInset * 2, 1, -ps.rimInset * 2)
			rim.Parent = panel
			local rimCorner = Instance.new("UICorner")
			rimCorner.CornerRadius = UDim.new(ps.corner, 0)
			rimCorner.Parent = rim
			local rimStroke = Instance.new("UIStroke")
			rimStroke.Color = ps.rim
			rimStroke.Thickness = ps.rimWidth
			rimStroke.Transparency = if special then 0.05 else ps.rimTransparency
			rimStroke.Parent = rim
			inner.ZIndex = 2
			inner.Parent = panel
			-- seitlich mehr Luft, damit lange Namen nicht an der Bernstein-Linie kleben (Schrift skaliert kleiner)
			local pad = inner:FindFirstChildOfClass("UIPadding")
			if pad then
				pad.PaddingLeft = UDim.new(ps.textPadX, 0)
				pad.PaddingRight = UDim.new(ps.textPadX, 0)
			end
			for _, label in inner:GetDescendants() do
				if label:IsA("TextLabel") then
					label.TextStrokeColor3 = ps.outline
					label.ZIndex = 2
				end
			end
		end
	end
	local priceIcon = uiIcon(if (d :: any).scales then (if d.currency == "Coins" then "dragonScales" else "dragonCrystals") elseif d.currency == "Coins" then "coins" else "currency")
	local gui = priceSign:FindFirstChild("SignGui")
	local holder = gui and gui:FindFirstChild("Holder", true)
	local priceLabel = holder and holder:FindFirstChild("Line2")
	if priceIcon ~= nil and holder ~= nil and priceLabel ~= nil and priceLabel:IsA("TextLabel") then
		-- Zeile 2 wird eine Reihe: Zahl (feste Schriftgrösse, Breite nach Text) + quadratisches Icon, mittig
		local rowPx = ph * PPS * 0.84 * 1.3 / 2.3
		local row = Instance.new("Frame")
		row.Name = "PriceRow"
		row.LayoutOrder = priceLabel.LayoutOrder
		row.BackgroundTransparency = 1
		row.Size = priceLabel.Size
		local rowLayout = Instance.new("UIListLayout")
		rowLayout.FillDirection = Enum.FillDirection.Horizontal
		rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
		rowLayout.Padding = UDim.new(0, math.floor(rowPx * 0.12))
		rowLayout.Parent = row
		priceLabel.TextScaled = false
		priceLabel.TextSize = math.floor(rowPx * 0.9)
		priceLabel.AutomaticSize = Enum.AutomaticSize.X
		priceLabel.Size = UDim2.new(0, 0, 1, 0)
		priceLabel.LayoutOrder = 1
		priceLabel.Parent = row
		local image = Instance.new("ImageLabel")
		image.Name = "PriceIcon"
		image.LayoutOrder = 2
		image.BackgroundTransparency = 1
		image.Image = priceIcon
		image.ScaleType = Enum.ScaleType.Fit
		image.Size = UDim2.fromOffset(math.floor(rowPx * 1.05), math.floor(rowPx * 1.05))
		image:SetAttribute("Currency", d.currency)
		image.Parent = row
		row.Parent = holder
	end

	-- Schloss auf dem Preisschild (10.12.2026): statt Körper, Schlüsselloch und Bügel aus Teilen nun das UI-Icon
	-- "lock" als runde Plakette, Mitte genau auf der oberen Ecke der Tafel (deckt den Namen nicht ab; eigenes, fast
	-- unsichtbares Teil, damit der Client es wie
	-- bisher über LockedTransparency ein- und ausblendet: SurfaceGui nur, solange Transparenz < 1).
	local lockIcon = uiIcon("lock")
	local lb = le.lockBadge * k
	local lockCf = signCf * CFrame.new(-pw / 2, ph / 2, -0.2)
	local badge = Blocks.part(c, "EggLock", lockCf, V3(lb, lb, 0.05), ps.panelBottom, Kit.deco(plain))
	local badgeGui = Instance.new("SurfaceGui")
	badgeGui.Name = "LockGui"
	badgeGui.Face = Enum.NormalId.Front
	badgeGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	badgeGui.PixelsPerStud = PPS
	badgeGui.LightInfluence = 0
	badgeGui.Parent = badge
	local disc = Instance.new("Frame")
	disc.Name = "Disc"
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.Size = UDim2.fromScale(0.9, 0.9)
	disc.BackgroundColor3 = ps.lockDisc
	disc.Parent = badgeGui
	local discCorner = Instance.new("UICorner")
	discCorner.CornerRadius = UDim.new(0.5, 0)
	discCorner.Parent = disc
	local discStroke = Instance.new("UIStroke")
	discStroke.Color = ps.outline
	discStroke.Thickness = ps.outlineWidth
	discStroke.Parent = disc
	if lockIcon then
		local icon = Instance.new("ImageLabel")
		icon.Name = "LockIcon"
		icon.BackgroundTransparency = 1
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.Size = UDim2.fromScale(0.72, 0.72)
		icon.ScaleType = Enum.ScaleType.Fit
		icon.Image = lockIcon
		icon.Parent = disc
	end
	lockShow(badge, 1, 0.999)

	-- Kauf-Punkt (bleibt stehen, während das Ei schwebt)
	local marker = Blocks.marker(c, "EggPrompt", CFrame.new(0, 3, pz - 1.2 * k))
	marker:SetAttribute("PackId", d.id)
	marker:SetAttribute("EggId", d.id)
	if rc.live then
		-- STUDIO-TEST: Kauf-Prompts (8 Studs) der Nachbar-Eier und der Zonen-Prompt am Fuss stören sich nicht?
		local promptCfg = table.clone(cfg.prompt)
		promptCfg.maxActivationDistance = le.promptDistance
		local prompt = Blocks.prompt(marker, d.name, le.actionText, promptCfg, le.promptName)
		prompt:SetAttribute("PackId", d.id)
		prompt:SetAttribute("EggId", d.id)
		prompt:SetAttribute("LobbyAction", le.action)
	end

	-- Fertiges Ei-Modell statt Scheibe, Nest und Ei (Licht und Funkeln des Spezial-Eis ziehen um)
	if eggMesh then
		local biggest: BasePart? = nil
		local dimK2 = le.lockedDim
		-- The imported model includes its pedestal. Group just the same parts
		-- used in the hatch reveal, so touching materials share one contour.
		local EggModel = require(ReplicatedStorage.Shared.Modules.EggModel)
		local body = Instance.new("Model")
		body.Name = "EggBody"
		body.Parent = eggMesh
		for _, inst in eggMesh:GetDescendants() do
			if inst:IsA("BasePart") then
				inst.Anchored = true
				inst.CanCollide = false
				inst.CanTouch = false
				inst.CanQuery = false
				inst.CastShadow = false
				if EggModel.isDisplayPart(inst.Name) then
					lockColor(inst, inst.Color, inst.Color:Lerp(MODEL_LOCKED, dimK2))
					if inst.Name:sub(1, 2) == "Fx" then
						lockShow(inst, inst.Transparency, 1)
					end
				else
					lockShell(inst)
					local node = inst.Parent
					if node and node.Parent == eggMesh and node.Name == inst.Name .. "_Node" then
						node.Parent = body
					else
						inst.Parent = body
					end
				end
				if biggest == nil or inst.Size.Magnitude > (biggest :: BasePart).Size.Magnitude then
					biggest = inst
				end
			end
		end
		eggMesh:PivotTo(c.origin * meshOffset)
		Kit.slot(eggMesh, "EggModel")
		setEggAttributes(eggMesh, d, tier)
		if biggest then
			for _, inst in eggModel:GetDescendants() do
				if inst:IsA("Light") or inst:IsA("ParticleEmitter") then
					inst.Parent = biggest
				end
			end
		end
		for _, inst in model:GetChildren() do
			if inst:IsA("BasePart") and PLACEHOLDER_PARTS[inst.Name] then
				inst:Destroy()
			end
		end
		eggModel:Destroy()
		outlineShell(body)
		eggMesh.Parent = model
	else
		outlineShell(eggModel:FindFirstChild("EggBody") or shell)
	end

	-- Kollision (10.12.2026, Wunsch des Nutzers: nicht durch Eier laufen): unsichtbarer Zylinder über Scheibe und Ei.
	-- Modell und Ei selbst bleiben ohne Kollision (viele MeshParts, Ei dreht sich). CanQuery aus: Sichtlinie des
	-- Kauf-Prompts und Klicks gehen durch.
	local colliderH = math.max(if eggMesh then meshH else top, h) + le.colliderExtra * k
	local collider = Kit.cylY(c, "EggCollider", 0, 0, colliderH, 0, D * le.colliderWidth, ground, Kit.solid(plain, { shadow = false }))
	collider.Transparency = 1
	collider.CanCollide = true
	collider.CanQuery = false
	collider.CanTouch = false

	model.WorldPivot = c.origin
	Kit.fx(model, "EggDisplay", { EggId = d.id })
	if detailed then
		eggModel:SetAttribute("ShellHeight", eh)
		CollectionService:AddTag(eggModel, "DetailedEggShell")
	end
end

--[[
	19.12.2026 (Wunsch des Nutzers: "man fällt zwischen die Eier und ist stuck"): Die Taschen zwischen den Eiern und der
	Stufen-Wand dahinter sind unsichtbar gefüllt ("EggGapFill"), so hoch wie die Ei-Kollision. Wer von der Stufe darüber
	kommt, läuft oben drüber und springt vorne runter. Vorne vor den Eiern und in den Treppen-Gängen bleibt alles frei.
	Nur Roblox, nicht im Python-Port (unsichtbar).
]]
local function fillGaps(rc: Contracts.RegionCtx, st: Kit.Style, folder: Instance, T: any)
	local ctx = Blocks.sub(rc.blocks, folder)
	local cx, cz = T.center.x, T.center.z
	local widthShare = Look.eggs.colliderWidth
	local heights: { [string]: number } = {}
	for _, model in folder:GetChildren() do
		local collider = model:FindFirstChild("EggCollider", true)
		if collider and collider:IsA("BasePart") then
			local tierIndex, slotIndex = model:GetAttribute("FillTier"), model:GetAttribute("FillSlot")
			if tierIndex and slotIndex then
				heights[`{tierIndex}_{slotIndex}`] = collider.Size.X
			end
		end
	end
	for k, row in T.slots do
		local tier = T.tiers[k]
		for slot, s in row do
			local height = heights[`{k}_{slot}`]
			if height then
				local a0, a1 = s.span[1], s.span[2]
				-- äusserste Eier: bis zum Rand der Tribüne
				if a0 < -T.halfAngle + 0.03 then
					a0 = -T.halfAngle
				end
				if a1 > T.halfAngle - 0.03 then
					a1 = T.halfAngle
				end
				local r0 = s.radius - s.disc * widthShare * 0.25
				local r1 = tier.back + 0.5
				local angle, r = (a0 + a1) / 2, (r0 + r1) / 2
				local cf = CFrame.new(cx + math.sin(angle) * r, tier.top + height / 2, cz - math.cos(angle) * r) * CFrame.Angles(0, math.pi - angle, 0)
				local length = 2 * r * math.sin((a1 - a0) / 2) + 0.2
				local fill = Blocks.part(ctx, "EggGapFill", cf, Vector3.new(length, height, r1 - r0), st.col.stone, Kit.solid(st.mat.stone, { shadow = false }))
				fill.Transparency = 1
				fill.CanCollide = true
				fill.CanQuery = false
				fill.CanTouch = false
			end
		end
	end
end

--- Alle Eier der Tribüne (Stufe k = Map.ages[k]) in den Ordner "EggDisplays" unter `parent`.
function EggDisplays.build(rc: Contracts.RegionCtx, st: Kit.Style, parent: Instance)
	local cfg = rc.config
	local T = rc.layout.tribune
	local folder = Instance.new("Folder")
	folder.Name = "EggDisplays"
	folder.Parent = parent
	for k, row in T.slots do
		local age = cfg.ages[k]
		if age then
			local theme = cfg.getTheme(age.id)
			local ground = if theme and typeof(theme.ground) == "Color3" then theme.ground else st.col.plaza
			for slot = 1, #cfg.eggs.cells do
				local s = row[slot]
				if s then
					local d = EggDisplays.data(age.id, slot, st.col.stoneLight, st.col.accent)
					-- Drachen-Arenen: eigener Name auf Schild und Prompt (Config/DragonEggs), Preis bleibt
					local eggSet = (rc :: any).eggSet
					if eggSet then
						d.name = (require(ConfigFolder:WaitForChild("DragonEggs") :: ModuleScript) :: any).displayName(eggSet, d.id) or d.name
						-- 20.12.2026: Preis der Drachenwelt, sobald dort Drachen drin sind (Config/Dragons)
						local Dragons = require(ConfigFolder:WaitForChild("Dragons") :: ModuleScript) :: any
						;(d :: any).scales = Dragons.live == true -- 21.12.2026: Dragon Scales statt Münze
						local eggs = eggsConfig()
						local info = if Dragons.live and eggs then eggs.get(d.id) else nil
						if info and type(info.price) == "number" then
							d.priceText = EggDisplays.formatPrice(info.price * Dragons.moneyFactor(info.currency))
						end
					end
					local frame = CFrame.new(s.x, T.tiers[k].top, s.z) * CFrame.Angles(0, math.rad(s.face), 0)
					local ok, err = pcall(buildOne, rc, st, folder, frame, s, k, d, ground)
					if not ok then
						warn(`[Map] {rc.age.id}: Ei {d.id} fehlgeschlagen: {err}`)
					end
					local built = folder:FindFirstChild("EggDisplay_" .. d.id)
					if built then
						built:SetAttribute("FillTier", k)
						built:SetAttribute("FillSlot", slot)
					end
				end
			end
		end
	end
	local okFill, errFill = pcall(fillGaps, rc, st, folder, T)
	if not okFill then
		warn(`[Map] {rc.age.id}: EggGapFill fehlgeschlagen: {errFill}`)
	end
end

return EggDisplays
