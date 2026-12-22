--!nonstrict
--[[
	Windows/Shop.luau – Shop-Neubau 18.12.2026 (Auftrag des Nutzers, Vorlage referenzen/bilder/2026-12-18/shop-vorlage).

	Links die Kategorien aus Config/ShopPacks, rechts Pakete und Einzelangebote.
	Alle Breiten sind virtuelle Pixel, unabhängig von der aktuellen Fensteranimation.

	Alles kostet Robux. Der Client meldet nie "gekauft": Purchase.buy(offer) bittet den Server um das Kauf-Fenster
	(MenuController/Purchase.luau, Chancen vorher still geholt; "%"-Knopf zeigt sie). Paket-Zustände kommen vom Server
	(Monetization-Status: products[i].pack, blockedCode/blockedText, owned).

	Öffnen: ctx.open("Shop", { tab = "featured" | "passes" | "potions" | "server" | "coins" | "fossils" | "eggs" | "season" })
	        alte Reiter-IDs: Config/ShopPacks.tabAliases. { tab = "packs", egg = … } öffnet nur das Ei-Fenster.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local function safeRequire(name: string): any
	local ok, result = pcall(function()
		return require(ConfigFolder:WaitForChild(name) :: ModuleScript)
	end)
	if ok and type(result) == "table" then
		return result
	end
	warn(`[Shop] Config/{name} nicht geladen: {result}`)
	return {}
end
local Monetization = safeRequire("Monetization")
local Packs = safeRequire("ShopPacks")

local Client = script.Parent.Parent.Parent.Parent
local UIStyle = Client:WaitForChild("UIStyle")
local UI = require(UIStyle:WaitForChild("Kit") :: ModuleScript)
local Parts = require(UIStyle:WaitForChild("Screens"):WaitForChild("Store"):WaitForChild("Parts") :: ModuleScript)
local CategoryTabs = require(UIStyle:WaitForChild("Screens"):WaitForChild("Store"):WaitForChild("CategoryTabs") :: ModuleScript)
local Style = UI.Theme

--- 18.12.2026: UIGradient multipliziert mit BackgroundColor3 -> bei Verlauf Grundfarbe weiss, sonst wird alles dunkel.
local function newUI(className: string, props: any?, parent: Instance?): any
	if type(props) == "table" and props.gradient ~= nil and props.BackgroundTransparency ~= 1 then
		props.BackgroundColor3 = Color3.new(1, 1, 1)
	end
	return UI.new(className, props, parent)
end

local EggModel = (function()
	local ok, result = pcall(function()
		return require(ReplicatedStorage.Shared:WaitForChild("Modules"):WaitForChild("EggModel") :: ModuleScript)
	end)
	return if ok then result else nil
end)()

local DinoBuilder = (function()
	local ok, result = pcall(function()
		return require(ReplicatedStorage.Shared:WaitForChild("Modules"):WaitForChild("DinoBuilder", 5) :: ModuleScript)
	end)
	return if ok and type(result) == "table" then result else nil
end)()
local Dragons = require(ConfigFolder:WaitForChild("Dragons") :: ModuleScript) :: any

local function inDragonWorld(): boolean
	return Dragons.isActive(game:GetService("Players").LocalPlayer) == true
end

local ShopArt = (function()
	local ok, result = pcall(function()
		return require(script.Parent.Parent:WaitForChild("ShopArt", 5) :: ModuleScript)
	end)
	return if ok and type(result) == "table" then result else nil
end)()

--- 21.12.2026: In der Drachenwelt zeigen alle Münz-Bilder Dragon Scales und alle Fossil-Bilder Dragon Crystals.
local DRAGON_ICONS = {
	coins = "dragonScales",
	moneyBag = "dragonScales",
	coinStack = "dragonScales",
	currency = "dragonCrystals",
	chestSilver = "fossils6",
	chestGold = "fossilsChest",
}

--- Gezeichnetes Bild (ShopArt), sonst das normale Icon.
local function picture(name: string, size: number, parent: Instance, props: any): GuiObject
	if inDragonWorld() then
		name = DRAGON_ICONS[name] or name
	end
	if ShopArt and ShopArt.has(name) then
		return ShopArt.draw(name, size, parent, props)
	end
	return UI.icon(name, size, parent, props)
end

--- Paket-Inhalt "potion": Bild je nach Stärke (×2 / ×5 / ×10).
local function itemIcon(item): string
	if item.kind == "potion" then
		local m = string.match(item.text or "", "×(%d+) %(")
		return if m == "10" then "potion10" elseif m == "5" then "potion5" else "potion2"
	end
	return item.icon or "gift"
end

local CardFrame = require(script.Parent.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit"):WaitForChild("CardFrame") :: ModuleScript)

local GameData = (function()
	local ok, result = pcall(function()
		return require(ReplicatedStorage.Shared:WaitForChild("Data", 5) :: ModuleScript)
	end)
	return if ok and type(result) == "table" then result else nil
end)()

--- 22.12.2026 (Wunsch des Nutzers: Rahmen-Vorschau schöner): Hintergrund und Schein hinter der Karte im Rahmen.
local FRAME_LOOK = {
	Limited = { top = Color3.fromRGB(176, 24, 62), bottom = Color3.fromRGB(62, 8, 34), glow = Color3.fromRGB(255, 214, 92), dino = "Mechatyrann" },
	Skelett = { top = Color3.fromRGB(58, 128, 78), bottom = Color3.fromRGB(16, 44, 34), glow = Color3.fromRGB(250, 246, 206), dino = "Triceratops" },
	Season = { top = Color3.fromRGB(122, 66, 204), bottom = Color3.fromRGB(38, 20, 88), glow = Color3.fromRGB(226, 232, 255), dino = "Triceratops" },
}

local SETTINGS = {
	--- Pakete mit Kartenrahmen sind höher: die Karte im Rahmen soll gross genug sein.
	frameExtra = 44,
	frameExtraCompact = 36,
	windowWidth = 780, -- gleich gross wie Inventar/Handel (Wunsch des Nutzers 13.12.2026)
	windowHeight = 500,
	tabWidth = 140,
	tabWidthCompact = 104,
	columnGap = 10,
	-- 21.12.2026 höher: die Bilder in den Kästchen sollen gross genug sein (Wunsch des Nutzers)
	featuredHeight = 190,
	featuredHeightCompact = 164,
	cardGap = 12,
	scrollPadding = 10,
	scrollbar = 6,
	tickSeconds = 1,
	--- Secret-Bühne (Reiter "Eier")
	-- 19.12.2026 höher: der Dino soll gross zu sehen sein (Wunsch des Nutzers)
	stageHeight = 244, -- 21.12.2026: Höhe je Ei, alle 5 stehen untereinander
	stageHeightCompact = 200,
	--- Limited-Paket: so lange ist jeder Limited-Dino zu sehen, dann kommt der nächste (Sekunden).
	limitedSeconds = 2.2,
	stageDinoYaw = -55,
	shopOpenSound = "shopOpen",
	--- Pakete mit laufendem Regenbogenrand (Nutzer 19.12.2026: nur das Limited-Paket)
	rainbowPacks = { LimitedPack = true },
	amber = Style.colors.accent,
	amberLight = Style.colors.accent:Lerp(Style.colors.white, 0.42),
	badgeRed = Style.colors.badge,
	badgeAmber = Style.families.amber.bottom,
}

local TABS = if type(Packs.tabs) == "table" and #Packs.tabs > 0 then Packs.tabs else { { id = "featured", text = "Packs", icon = "gift", color = "fern" } }
local TAB_BY_ID = {}
for _, t in TABS do
	TAB_BY_ID[t.id] = t
end
local ALIASES = if type(Packs.tabAliases) == "table" then Packs.tabAliases else {}
local THEMES = if type(Packs.themes) == "table" then Packs.themes else {}
local HIDDEN = if type(Packs.hidden) == "table" then Packs.hidden else {}
local CARD_BADGES = if type(Packs.cardBadges) == "table" then Packs.cardBadges else {}
local TAB_OF_CONFIG = if type(Packs.tabOfConfig) == "table" then Packs.tabOfConfig else {}

local function themeOf(name: string?): any
	return THEMES[name or "fern"] or THEMES.fern or {
		top = Color3.fromRGB(76, 160, 70),
		bottom = Color3.fromRGB(34, 92, 40),
		edge = Color3.fromRGB(22, 58, 26),
		accent = Color3.fromRGB(178, 236, 104),
	}
end

--- Reiter -> Kartenthema der Raster-Karten.
local TAB_THEME = { passes = "amber", potions = "berry", server = "teal", coins = "sun", fossils = "clay", eggs = "night", season = "violet" }

local function fmtTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local d = seconds // 86400
	local h = (seconds % 86400) // 3600
	local m = (seconds % 3600) // 60
	local s = seconds % 60
	if d > 0 then
		return string.format("%dd %02d:%02d:%02d", d, h, m, s)
	end
	return string.format("%02d:%02d:%02d", h, m, s)
end

---------------------------------------------------------------------------
-- Gemeinsame Details für Paket- und Rasterkarten
---------------------------------------------------------------------------

local ink = Style.colors.outline
local white = Style.colors.white

local function finishCard(card: Frame, theme, size: Vector2)
	UI.studs(card, size.X, size.Y, 0.72, 5, 12)
	newUI("Frame", {
		Name = "Bevel",
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		BackgroundTransparency = 1,
		ZIndex = 6,
		corner = 10,
		stroke = { color = theme.accent, thickness = 2, transparency = 0.32 },
	}, card)
end

local function ribbon(parent, text, color, pos, width, height)
	local badge = newUI("Frame", {
		Name = "Ribbon",
		Position = pos,
		Size = UDim2.fromOffset(width, height),
		ZIndex = 12,
		corner = 6,
		stroke = { color = ink, thickness = 2 },
		gradient = { top = color:Lerp(white, 0.28), bottom = color },
	}, parent)
	UI.text({
		Name = "Text",
		text = text,
		font = "title",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -8, 0, height - 8),
		TextScaled = true,
		textStroke = 1.5,
		ZIndex = 13,
	}, badge)
	return badge
end

-- Die längste Zeile entscheidet über die Schriftgrösse. Nur an Leerzeichen
-- oder hinter Bindestrichen umbrechen, z. B. „Saison-“ und „Rahmen“.
local function rewardCaption(text: string, width: number, maxSize: number)
	local function measure(line: string)
		return TextService:GetTextSize(line, maxSize, Style.fonts.title, Vector2.new(4096, 128)).X
	end
	local longest = measure(text)
	local best = text
	if longest > width then
		for i in text:gmatch("[ %-]()") do
			local left = text:sub(1, i - 1):gsub(" $", "")
			local right = text:sub(i)
			local span = math.max(measure(left), measure(right))
			if span < longest then
				best, longest = left .. "\n" .. right, span
			end
		end
	end
	return best, math.max(1, math.floor(maxSize * math.min(1, width / math.max(longest, 1))))
end

--- Kamera so nah wie möglich: misst jedes Teil, damit das Modell die Fläche füllt und nichts abgeschnitten wird.
local function fitCamera(vp: ViewportFrame, model: Model, aspect: number, yaw: number, pitch: number?)
	local cam = vp.CurrentCamera or Instance.new("Camera")
	cam.FieldOfView = 30
	cam.Parent = vp
	vp.CurrentCamera = cam
	local pivot = model:GetBoundingBox().Position
	local dir = (CFrame.Angles(0, math.rad(yaw), 0) * Vector3.new(0, pitch or 0.12, -1)).Unit
	local view = CFrame.lookAt(pivot + dir, pivot)
	local points = {}
	local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local rel = view:ToObjectSpace(part.CFrame)
			local half = part.Size * 0.5
			local r, u, l = rel.RightVector * half.X, rel.UpVector * half.Y, rel.LookVector * half.Z
			local ex = math.abs(r.X) + math.abs(u.X) + math.abs(l.X)
			local ey = math.abs(r.Y) + math.abs(u.Y) + math.abs(l.Y)
			local ez = math.abs(r.Z) + math.abs(u.Z) + math.abs(l.Z)
			minX, maxX = math.min(minX, rel.X - ex), math.max(maxX, rel.X + ex)
			minY, maxY = math.min(minY, rel.Y - ey), math.max(maxY, rel.Y + ey)
			table.insert(points, { pos = rel.Position, ex = ex, ey = ey, ez = ez })
		end
	end
	if #points == 0 then
		return
	end
	local cx, cy = (minX + maxX) * 0.5, (minY + maxY) * 0.5
	local tanV = math.tan(math.rad(cam.FieldOfView * 0.5))
	local tanH = tanV * aspect
	local back = 0
	-- Mitte so verschieben, dass links/rechts und oben/unten gleich viel Abstand brauchen (Perspektive).
	for _ = 1, 6 do
		local left, right, down, up = -math.huge, -math.huge, -math.huge, -math.huge
		for _, p in points do
			local front = p.pos.Z + p.ez
			left = math.max(left, front + (cx - p.pos.X + p.ex) / tanH)
			right = math.max(right, front + (p.pos.X - cx + p.ex) / tanH)
			down = math.max(down, front + (cy - p.pos.Y + p.ey) / tanV)
			up = math.max(up, front + (p.pos.Y - cy + p.ey) / tanV)
		end
		back = math.max(left, right, down, up)
		cx += (right - left) * 0.5 * tanH
		cy += (up - down) * 0.5 * tanV
	end
	cam.CFrame = view * CFrame.new(cx, cy, back + 0.3)
end

--- Hybrid-Ei als echtes Modell (gleiches Ei wie im Saison-Pass). false = Modell fehlt, dann Icon.
local function mountHybridEgg(parent: GuiObject, size: number, props: any): boolean
	if EggModel == nil or type(EggModel.buildPassEgg) ~= "function" then
		return false
	end
	local ok, model = pcall(EggModel.buildPassEgg, "Hybrid")
	if not ok or typeof(model) ~= "Instance" then
		return false
	end
	local vp = Instance.new("ViewportFrame")
	vp.Name = "HybridEgg"
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromOffset(size, size)
	vp.Ambient = Color3.fromRGB(190, 186, 205)
	vp.LightColor = Color3.fromRGB(255, 245, 222)
	vp.LightDirection = Vector3.new(-0.47, -0.72, 0.6)
	for k, v in props do
		(vp :: any)[k] = v
	end
	model:PivotTo(CFrame.identity)
	model.Parent = vp
	local extents = model:GetExtentsSize()
	local center = model:GetBoundingBox().Position
	fitCamera(vp, model, 1, 18, 0.12)
	-- 19.12.2026: Ei ganz sichtbar und klarer: Schale kräftiger, Helix dreht sich, Glanzlicht vorne.
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Name == "Egg_egg" then
			part.Transparency = 0.58
			part.Color = Color3.fromRGB(96, 246, 214)
		end
	end
	-- Die Schale ist durchsichtig und in klein kaum zu sehen: dunkle Ei-Fläche mit hellem Rand dahinter.
	local cam = vp.CurrentCamera :: Camera
	local near = (cam.CFrame.Position - center).Magnitude
	local far = near + math.max(extents.X, extents.Z) * 0.6
	local grow = far / near
	local offset = cam.CFrame:PointToObjectSpace(center)
	for i, look in { { 1.04, Color3.fromRGB(58, 28, 150) }, { 1.19, Color3.fromRGB(240, 253, 255) } } do
		local disc = Instance.new("Part")
		disc.Name = "EggBack"
		disc.Anchored = true
		disc.Material = Enum.Material.SmoothPlastic
		disc.Color = look[2] :: Color3
		disc.Size = Vector3.new(extents.X * grow * (look[1] :: number), extents.Y * grow * (1 + ((look[1] :: number) - 1) * 0.8), 0.1)
		disc.CFrame = cam.CFrame * CFrame.new(offset.X * grow, offset.Y * grow, -far - (i - 1) * 0.6)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = disc
		disc.Parent = vp
	end
	-- Glanzlicht oben links auf der Schale
	local front = near - extents.Z * 0.62
	local shine = Instance.new("Part")
	shine.Name = "EggShine"
	shine.Anchored = true
	shine.Material = Enum.Material.Neon
	shine.Color = Color3.new(1, 1, 1)
	shine.Transparency = 0.25
	shine.Size = Vector3.new(extents.X * 0.13, extents.Y * 0.2, 0.04)
	shine.CFrame = cam.CFrame * CFrame.new(offset.X - extents.X * 0.22, offset.Y + extents.Y * 0.2, -front) * CFrame.Angles(0, 0, math.rad(-24))
	local round = Instance.new("SpecialMesh")
	round.MeshType = Enum.MeshType.Sphere
	round.Parent = shine
	shine.Parent = vp
	-- fitCamera rechnet grosszügig: bei 26 Grad füllt das Ei samt hellem Rand rund 90 % der Höhe, nichts ist abgeschnitten.
	cam.FieldOfView = 26
	vp.Parent = parent
	local okPass, PassEgg = pcall(function()
		return require(ReplicatedStorage.Shared.Modules:FindFirstChild("PassEgg") :: ModuleScript) :: any
	end)
	if okPass and type(PassEgg) == "table" and type(PassEgg.animate) == "function" then
		pcall(PassEgg.animate, model)
	end
	return true
end

--- 21.12.2026: echte Dino-/Drachen-Modelle in Karten. Vorlagen werden gemerkt, der Shop zeichnet oft neu.
local modelCache: { [string]: Model } = {}
local function modelView(parent: Instance, dinoId: string, width: number, height: number, props: any): ViewportFrame?
	if DinoBuilder == nil then
		return nil
	end
	local template = modelCache[dinoId]
	if template == nil then
		local ok, m = pcall(DinoBuilder.build, dinoId, { animated = false, anchored = true, scale = 1, detail = "full" })
		if not ok or typeof(m) ~= "Instance" then
			warn(`[Shop] Modell {dinoId}: {m}`)
			return nil
		end
		template = m
		modelCache[dinoId] = m
	end
	local p = {
		Name = "Model",
		Size = UDim2.fromOffset(width, height),
		BackgroundTransparency = 1,
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(0.3, -0.6, 1),
		Ambient = Color3.fromRGB(225, 225, 238),
	}
	for k, v in props do
		p[k] = v
	end
	local vp: ViewportFrame = newUI("ViewportFrame", p, parent)
	local model = (template :: Model):Clone()
	model.Parent = vp
	fitCamera(vp, model, width / height, SETTINGS.stageDinoYaw)
	return vp
end

--- Die Limited-Dinos des Pakets, in der Drachenwelt die Limited-Drachen.
local function limitedIds(): { string }
	local Limited = safeRequire("Limited")
	local ids = if type(Limited.shopDinos) == "function" then table.clone(Limited.shopDinos()) else {}
	if inDragonWorld() then
		for i, id in ids do
			ids[i] = Dragons.idFor(id) or id
		end
	end
	return ids
end

--- Zeigt die Limited-Dinos nacheinander. shift = Versatz, damit zwei Bilder nie denselben zeigen.
local function limitedShow(parent: Instance, width: number, height: number, props: any, shift: number): boolean
	local ids = limitedIds()
	if #ids == 0 or DinoBuilder == nil then
		return false
	end
	local p = { Name = "Limited", Size = UDim2.fromOffset(width, height), BackgroundTransparency = 1 }
	for k, v in props do
		p[k] = v
	end
	local holder: Frame = newUI("Frame", p, parent)
	local views = {}
	local current = 0
	local function step(now: number)
		local index = (math.floor(now / SETTINGS.limitedSeconds) + shift) % #ids + 1
		if index == current then
			return
		end
		current = index
		if views[index] == nil then
			views[index] = modelView(holder, ids[index], width, height, {}) or false
		end
		for i, view in views do
			if view then
				view.Visible = i == index
			end
		end
	end
	step(os.clock())
	UI.fx.animate(holder, step)
	return true
end

return function(ctx)
	local Kit = ctx.Kit -- alter Kit: Meldungen (Kit.toast) und Formatierung
	local State = ctx.State
	local Util = ctx.Util
	local EggShop = require(script.Parent.Parent:WaitForChild("EggShop") :: ModuleScript)
	local Purchase = ctx.purchase

	local currentTab: string = TABS[1].id
	local tickers = {}
	local tickToken = 0
	local handle = {}
	local eggShop = nil
	local stage = nil -- Secret-Bühne (unten gebaut)

	local function compact(): boolean
		return UI.isCompact()
	end

	---------------------------------------------------------------------------
	-- Tafel
	---------------------------------------------------------------------------
	local panel = UI.panel({
		name = "Store",
		title = "Shop",
		icon = "shop",
		family = Style.menuFamily.Store or "economy",
		size = Vector2.new(SETTINGS.windowWidth, SETTINGS.windowHeight),
		onClose = function()
			tickToken += 1
			if stage then
				stage.hide()
			end
			if eggShop then
				eggShop.closeDialog()
			end
		end,
	})
	local body = panel.body

	local tabs = CategoryTabs(panel, TABS, function(id)
		currentTab = id
		if panel.isOpen() then
			handle.render(false)
		end
	end)

	-- Das Angebot bleibt als zusammenhängende Fläche neben der Navigation.
	local right: Frame = newUI("Frame", {
		Name = "Right",
		ZIndex = 2,
		corner = 14,
		stroke = { color = ink, thickness = 3 },
		gradient = { top = Style.colors.panelTop, bottom = Style.colors.field },
	}, body)
	local header: Frame = newUI("Frame", {
		Name = "Header",
		Position = UDim2.fromOffset(12, 6),
		ZIndex = 4,
		list = { dir = "H", gap = 8, va = "Center" },
	}, right)
	local headerIcon: GuiObject? = nil
	local headerTitle: TextLabel = UI.text({
		Name = "Title",
		text = "",
		font = "title",
		size = 26,
		color = SETTINGS.amberLight,
		align = "Left",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 2,
		ZIndex = 5,
	}, header)
	local headerNote: TextLabel = UI.text({
		Name = "Note",
		text = "",
		size = 14,
		color = Style.colors.textDim,
		textStroke = 1.3,
		align = "Right",
		Size = UDim2.new(0, 0, 0, 15),
		TextScaled = true,
		LayoutOrder = 3,
		ZIndex = 5,
	}, header)
	newUI("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }, headerNote)

	local scroll: ScrollingFrame = newUI("ScrollingFrame", {
		Name = "Offers",
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = SETTINGS.scrollbar,
		ScrollBarImageColor3 = SETTINGS.amber,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		ZIndex = 4,
		pad = { l = SETTINGS.scrollPadding, r = SETTINGS.scrollPadding, t = 5, b = 12 },
	}, right)
	local listLayout = Instance.new("UIListLayout")
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Padding = UDim.new(0, SETTINGS.cardGap)
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.Parent = scroll

	local cardWidth = 0
	local function layout()
		local c = compact()
		local colW = if c then SETTINGS.tabWidthCompact else SETTINGS.tabWidth
		tabs.layout(colW, c)
		right.Position = UDim2.fromOffset(colW + SETTINGS.columnGap, 0)
		right.Size = UDim2.new(1, -(colW + SETTINGS.columnGap), 1, 0)
		-- AbsoluteSize enthält UIScale und den Öffnungs-Tween. Die innere
		-- Kartenbreite leitet sich stattdessen direkt von der Panelgrösse ab.
		local bodyW = panel.size().X * body.Size.X.Scale + body.Size.X.Offset
		local rightW = bodyW - colW - SETTINGS.columnGap
		cardWidth = math.floor(rightW - 2 * SETTINGS.scrollPadding - SETTINGS.scrollbar - 8)
		local headH = if c then 27 else 32
		header.Size = UDim2.new(1, -24, 0, headH)
		headerTitle.TextSize = if c then 20 else 24
		headerNote.Visible = rightW >= 500
		scroll.Position = UDim2.fromOffset(0, headH + 11)
		scroll.Size = UDim2.new(1, 0, 1, -(headH + 11))
	end

	---------------------------------------------------------------------------
	-- Angebote aus dem Server-Status
	---------------------------------------------------------------------------
	local function status()
		return State.get("monetization")
	end

	local stateOf -- unten
	local function offersOfTab(tabId: string)
		local st = status()
		local result = {}
		if st == nil then
			return result
		end
		for _, pass in st.gamepasses or {} do
			if type(pass) == "table" and pass.key and not HIDDEN[pass.key] and tabId == "passes" then
				local o = table.clone(pass)
				o.kind = "gamepass"
				table.insert(result, o)
			end
		 end
		for _, product in st.products or {} do
			if type(product) == "table" and product.key and not HIDDEN[product.key] then
				local o = table.clone(product)
				o.kind = "product"
				local pack = o.pack
				if tabId == "featured" then
					if type(pack) == "table" and pack.featured then
						table.insert(result, o)
					end
				elseif tabId == "season" and o.key == "SeasonPack" then
					table.insert(result, o)
				elseif (type(pack) ~= "table" or not pack.featured) and TAB_OF_CONFIG[o.tab or ""] == tabId then
					table.insert(result, o)
				end
			end
		end
		-- Reihenfolge: kaufbar, gesperrt (Zeitfenster), bald, gekauft
		local RANK = { buy = 0, off = 0, pending = 1, locked = 2, soon = 3, owned = 4 }
		local rankOf = {}
		for _, o in result do
			rankOf[o] = RANK[(stateOf(o))] or 0
		end
		table.sort(result, function(a, b)
			if rankOf[a] ~= rankOf[b] then
				return rankOf[a] < rankOf[b]
			end
			local pa = if type(a.pack) == "table" then a.pack.order else nil
			local pb = if type(b.pack) == "table" then b.pack.order else nil
			local oa = tonumber(pa or a.order) or 1000
			local ob = tonumber(pb or b.order) or 1000
			if a.key == "SeasonPack" then
				oa = -1
			end
			if b.key == "SeasonPack" then
				ob = -1
			end
			if oa ~= ob then
				return oa < ob
			end
			return tostring(a.key) < tostring(b.key)
		end)
		return result
	end

	--- Zustand eines Angebots: "buy" | "owned" | "soon" | "locked" | "off" | "pending" und Text.
	function stateOf(offer): (string, string?)
		if offer.owned == true then
			return "owned", "Owned"
		end
		if offer.pending == true then
			return "pending", "Checking …"
		end
		if offer.blockedCode == "comingSoon" then
			return "soon", "SOON"
		end
		if offer.blockedCode == "perksOwned" or offer.blockedCode == "seasonOwned" or offer.blockedCode == "oncePerPlayer" then
			return "owned", "Owned"
		end
		if offer.blockedCode ~= nil then
			local at = tonumber(offer.availableAt)
			if at == nil or Util.secondsUntil(at) > 0 then
				return "locked", offer.blockedText
			end
		end
		if offer.available == false then
			return "off", "Coming soon"
		end
		return "buy", nil
	end

	local function buy(offer)
		Purchase.buy(offer)
	end

	--- Preisknopf (Bonbon). Gibt den Knopf zurück.
	local function priceButton(parent: Instance, offer, size: Vector2, z: number, onBuy: (() -> ())?)
		local st, text = stateOf(offer)
		local price = tonumber(offer.priceRobux)
		local label = if st == "buy" then Parts.robux(price)
			elseif st == "owned" then "Owned"
			elseif st == "soon" then "SOON"
			elseif st == "pending" then "Checking …"
			elseif st == "off" then "Coming soon" -- 22.12.2026: Produkt noch nicht angelegt
			else "Locked"
		local button = UI.button({
			name = "Buy",
			text = label,
			icon = if st == "buy" then "robux" elseif st == "owned" then "check" elseif st == "locked" then "lock" else nil,
			color = if st == "buy" then "robux" elseif st == "owned" then "amber" else "inactive",
			textSize = if st == "buy" then math.min(23, math.floor(size.Y * 0.45)) else math.min(17, math.floor(size.X / 7.5)),
			size = size,
			parent = parent,
			zIndex = z,
			sound = "buy",
			onClick = function()
				if st == "buy" then
					if onBuy then
						onBuy()
					else
						buy(offer)
					end
				elseif st == "locked" or st == "soon" then
					Kit.toast(text or "Not for sale right now.", "info")
				elseif st == "off" then
					Kit.toast("This offer is not available yet.", "info")
				end
			end,
		})
		return button, st, text
	end

	--- Taste mit dem Wort "Odds" (21.12.2026 überall: Roblox verlangt ein Wort, ein Zeichen wie "%" reicht nicht).
	local function oddsButton(parent: Instance, offer, pos: UDim2, z: number, label: string, width: number?, onClick: (() -> ())?)
		if not offer.showsOdds then
			return
		end
		local b: TextButton = newUI("TextButton", {
			Name = "Odds",
			AnchorPoint = Vector2.new(1, 0),
			Position = pos,
			Size = UDim2.fromOffset(width or 90, 28),
			Text = "",
			ZIndex = z,
			corner = 9,
			gradient = Style.buttons.info,
			stroke = { color = ink, thickness = 2 },
		}, parent)
		UI.text({
			Name = "Label",
			text = label,
			font = "title",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -10, 0, 18),
			TextScaled = true,
			textStroke = 1.5,
			ZIndex = z + 1,
		}, b)
		UI.fx.interactive(b)
		b.Activated:Connect(onClick or function()
			Purchase.showOnly(offer)
		end)
	end

	local function glow(parent: GuiObject, color: Color3, z: number, stars: number): Frame
		local light = UI.rays(parent, false, z, color, stars)
		light.Position = UDim2.fromScale(0.5, 0.5)
		light.SizeConstraint = Enum.SizeConstraint.RelativeXY
		light.Size = UDim2.fromScale(1, 1)
		return light
	end

	--- Laufender Regenbogenrand um eine Paketkarte (SETTINGS.rainbowPacks).
	local RAINBOW = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 84, 84)),
		ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 196, 60)),
		ColorSequenceKeypoint.new(0.34, Color3.fromRGB(120, 232, 90)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(70, 220, 255)),
		ColorSequenceKeypoint.new(0.67, Color3.fromRGB(110, 120, 255)),
		ColorSequenceKeypoint.new(0.84, Color3.fromRGB(240, 100, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 84, 84)),
	})
	local function rainbowEdge(card: Frame)
		local bevel = card:FindFirstChild("Bevel")
		local stroke = bevel and bevel:FindFirstChildOfClass("UIStroke")
		if stroke == nil then
			return
		end
		stroke.Color = white
		stroke.Thickness = 4
		stroke.Transparency = 0
		local gradient = Instance.new("UIGradient")
		gradient.Color = RAINBOW
		gradient.Parent = stroke
		UI.fx.animate(bevel, function(now)
			gradient.Rotation = (now * 60) % 360
		end)
	end

	local function contentBox(parent, item, order, width, height, theme)
		local box = newUI("Frame", {
			Name = "Item" .. order,
			LayoutOrder = order,
			Size = UDim2.fromOffset(width, height),
			ZIndex = 9,
			corner = 8,
			stroke = { color = theme.accent, thickness = 1.5, transparency = 0.2 },
			gradient = { top = theme.edge:Lerp(theme.bottom, 0.55), bottom = theme.edge },
		}, parent)
		local captionH = if compact() then 27 else 32
		local maxSize = if compact() then 12 else 14
		local text, size = rewardCaption(item.text or "", width - 10, maxSize)
		local iconSize = math.min(width - 6, height - captionH - 8)
		local place = {
			ZIndex = 10,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, -captionH / 2),
		}
		local isHybrid = string.find(item.text or "", "Hybrid Egg", 1, true) ~= nil
		if type(item.frame) == "string" and CardFrame.has(item.frame) then
			-- 22.12.2026: echte Dino-Karte im echten Rahmen (wie im Inventar), dahinter Farbe und Strahlen des Rahmens
			local look = FRAME_LOOK[item.frame] or FRAME_LOOK.Limited
			local shade = box:FindFirstChildOfClass("UIGradient")
			if shade then
				shade.Color = ColorSequence.new(look.top, look.bottom)
			end
			local roomH = height - captionH - 4
			local middle = UDim2.new(0.5, 0, 0, 2 + roomH / 2)
			local light = glow(box, look.glow, 9, 5)
			light.Position = middle
			light.Size = UDim2.fromOffset(width - 6, roomH)
			local dino = look.dino
			if item.frame == "Limited" and #limitedIds() > 0 and not table.find(limitedIds(), dino) then
				dino = limitedIds()[1]
			end
			if inDragonWorld() then
				dino = Dragons.idFor(dino) or dino
			end
			local base = Vector2.new(Style.sizes.cardWidth, Style.sizes.cardHeight)
			local holder = newUI("Frame", {
				Name = "FrameArt",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = middle,
				Size = UDim2.fromOffset(base.X, base.Y),
				ZIndex = 10,
			}, box)
			newUI("UIScale", { Scale = math.max(0.2, math.min((roomH - 12) / base.Y, (width - 18) / base.X)) }, holder)
			local shownDino = Dragons.dinoOf(dino)
			local card = UI.card({
				parent = holder,
				item = {
					dinoId = dino,
					name = if shownDino then Dragons.nameFor(shownDino) else dino,
					rarity = (GameData and GameData.getRarity(dino)) or "Legendary",
					frame = item.frame,
				},
			})
			card.button.Active = false
			card.button.Interactable = false
			UI.fx.animate(holder, function(now)
				holder.Rotation = 2.5 * math.sin(now * 1.3)
			end)
		elseif item.kind == "limitedDino" and limitedShow(box, width - 6, iconSize, place, 2) then
			-- Modelle der Limited-Dinos statt Stern
		elseif type(item.eggId) == "string" and EggModel and type(EggModel.mount) == "function" then
			local ok, vp = pcall(EggModel.mount, box, item.eggId, place.ZIndex)
			if ok and vp then
				vp.AnchorPoint = place.AnchorPoint
				vp.Position = place.Position
				vp.Size = UDim2.fromOffset(iconSize + 4, iconSize + 4)
			else
				picture(itemIcon(item), iconSize, box, place)
			end
		elseif not (isHybrid and mountHybridEgg(box, iconSize + 14, place)) then
			picture(itemIcon(item), iconSize, box, place)
		end
		UI.text({
			Name = "Text",
			text = text,
			size = size,
			Position = UDim2.new(0, 2, 1, -captionH - 3),
			Size = UDim2.new(1, -4, 0, captionH),
			TextWrapped = false,
			ZIndex = 10,
			textStroke = math.max(1, size * 0.1),
		}, box)
		if item.soon then
			ribbon(box, "SOON", SETTINGS.badgeRed, UDim2.fromOffset(4, 3), math.min(width - 8, 42), 17)
		end
		return box
	end

	-- Pakete: Illustration, Inhalt und Preis belegen jeweils eine eigene Spalte.
	local function packCard(offer, order: number, spotlightTheme: string?)
		local pack = offer.pack or {}
		local theme = themeOf(spotlightTheme or pack.theme)
		local c = compact()
		local narrow = cardWidth < 480
		local artSize = if narrow then 82 elseif c then 106 else 110
		local midX = artSize + 14
		local buyW = if narrow then 102 elseif c then 116 else 128
		local midW = cardWidth - midX - buyW - 26
		local list = if type(pack.items) == "table" then pack.items else {}
		local gap = if c then 6 else 8
		local capacity = math.max(1, math.floor((midW + gap) / (66 + gap)))
		local rows = math.max(1, math.ceil(#list / capacity))
		local columns = math.max(1, math.ceil(#list / rows))
		local baseH = if c then SETTINGS.featuredHeightCompact else SETTINGS.featuredHeight
		-- Der Hinweis zum nächsten Zeitalter braucht im gesperrten Zustand
		-- mehr Platz als der Preis. Das Feld wächst nur für lange Hinweise.
		local state, reason = stateOf(offer)
		if state == "locked" and reason and #reason > 46 then
			baseH += if c then 30 else 22
		end
		for _, item in list do
			if type(item.frame) == "string" and CardFrame.has(item.frame) then
				baseH += if c then SETTINGS.frameExtraCompact else SETTINGS.frameExtra
				break
			end
		end
		local itemsY = if c then 55 else 62
		local boxH = baseH - itemsY - 14
		local h = baseH + (rows - 1) * (boxH + gap)
		local card = newUI("Frame", {
			Name = if spotlightTheme then "Offer_" .. offer.key else "Pack_" .. offer.key,
			LayoutOrder = order,
			Size = UDim2.fromOffset(cardWidth, h),
			ZIndex = 5,
			corner = 12,
			stroke = { color = ink, thickness = 3 },
			gradient = { top = theme.top:Lerp(theme.accent, 0.25), bottom = theme.bottom },
		}, scroll)
		finishCard(card, theme, Vector2.new(cardWidth, h))
		if SETTINGS.rainbowPacks[offer.key] then
			rainbowEdge(card)
		end

		local badges = if type(pack.badges) == "table" then pack.badges else { CARD_BADGES[offer.key] }
		local art: Frame = newUI("Frame", {
			Name = "Art",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 7, 0.5, if badges[1] then 12 else 0),
			Size = UDim2.fromOffset(artSize, artSize),
			ZIndex = 6,
		}, card)
		local light = glow(art, theme.accent:Lerp(white, 0.55), 6, 3)
		light.Size = UDim2.new(1, 8, 1, 8)
		local shown = false
		if EggModel and type(pack.eggIds) == "table" and #pack.eggIds > 0 and type(EggModel.mount) == "function" then
			-- Zeitalter-Paket: 1–2 echte Münz-Ei-Modelle
			local ids = pack.eggIds
			local positions = if #ids > 1 then { UDim2.fromScale(0.3, 0.55), UDim2.fromScale(0.7, 0.48) } else { UDim2.fromScale(0.5, 0.52) }
			for i = 1, math.min(#ids, 2) do
				local ok, vp = pcall(EggModel.mount, art, ids[i], 8)
				if ok and vp then
					vp.AnchorPoint = Vector2.new(0.5, 0.5)
					vp.Position = positions[i]
					vp.Size = if #ids > 1 then UDim2.fromScale(0.62, 0.8) else UDim2.fromScale(0.92, 0.92)
					shown = true
				end
			end
			if shown and #ids == 1 then
				-- zweites Ei leicht versetzt dahinter (gleiches Modell)
				local ok, vp = pcall(EggModel.mount, art, ids[1], 7)
				if ok and vp then
					vp.AnchorPoint = Vector2.new(0.5, 0.5)
					vp.Position = UDim2.fromScale(0.74, 0.62)
					vp.Size = UDim2.fromScale(0.55, 0.55)
				end
				local first = art:FindFirstChildOfClass("ViewportFrame")
				if first then
					first.Position = UDim2.fromScale(0.42, 0.5)
					first.Size = UDim2.fromScale(0.85, 0.85)
				end
			end
		end
		if offer.key == "LimitedPack" then
			shown = limitedShow(art, artSize + 4, artSize, { ZIndex = 8, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) }, 0)
		end
		if not shown then
			local icon = if spotlightTheme then "luckBoost" else pack.icon or "gift"
			picture(icon, math.floor(artSize * (if ShopArt and ShopArt.has(icon) then 0.94 else 0.82)), art, {
				ZIndex = 8,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
			})
		end
		if badges[1] then
			ribbon(card, badges[1], SETTINGS.badgeRed, UDim2.fromOffset(10, 10), artSize - 6, if c then 22 else 24)
		end

		local mid = newUI("Frame", {
			Name = "Middle",
			Position = UDim2.fromOffset(midX, 0),
			Size = UDim2.fromOffset(midW, h),
			ZIndex = 7,
		}, card)
		UI.text({
			Name = "Title",
			text = pack.title or offer.displayName or offer.key,
			font = "title",
			align = "Left",
			Position = UDim2.fromOffset(0, if spotlightTheme then 21 else 9),
			Size = UDim2.new(1, 0, 0, if c then 23 else 28),
			TextScaled = true,
			textStroke = if c then 2.4 else 3,
			ZIndex = 8,
		}, mid)
		if spotlightTheme then
			UI.text({
				Name = "Desc",
				text = offer.description or "",
				size = if c then 14 else 16,
				align = "Left",
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
				Position = UDim2.fromOffset(0, 56),
				Size = UDim2.new(1, 0, 1, -66),
				ZIndex = 8,
			}, mid)
		else
			UI.text({
				Name = "Subtitle",
				text = pack.subtitle or "",
				color = white,
				align = "Left",
				Position = UDim2.fromOffset(0, if c then 33 else 38),
				Size = UDim2.new(1, 0, 0, if c then 14 else 16),
				TextScaled = true,
				textStroke = 1.6,
				ZIndex = 8,
			}, mid)
		end
		if #list > 0 then
			local items = newUI("Frame", {
				Name = "Items",
				Position = UDim2.fromOffset(0, itemsY),
				Size = UDim2.new(1, 0, 1, -(itemsY + 14)),
				ZIndex = 8,
			}, mid)
			local boxW = math.floor((midW - gap * (columns - 1)) / columns)
			for i, item in list do
				local box = contentBox(items, item, i, boxW, boxH, theme)
				box.Position = UDim2.fromOffset(((i - 1) % columns) * (boxW + gap), math.floor((i - 1) / columns) * (boxH + gap))
			end
		end

		local side = newUI("Frame", {
			Name = "Side",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -13, 0, 12),
			Size = UDim2.new(0, buyW, 1, -26),
			ZIndex = 8,
		}, card)
		local btnH = if c then 44 else 50
		local button, st, why = priceButton(side, offer, Vector2.new(buyW, btnH), 10)
		button.button.AnchorPoint = Vector2.new(0.5, 1)
		button.button.Position = UDim2.fromScale(0.5, 1)

		local infoY = 0
		local half = math.floor((buyW - 6) / 2)
		if offer.showsOdds then
			oddsButton(side, offer, UDim2.fromScale(1, 0), 13, "Odds", if badges[2] then half else buyW)
			infoY = 34
		end
		if badges[2] then
			ribbon(side, badges[2], SETTINGS.badgeAmber, UDim2.fromOffset(0, 0), if offer.showsOdds then half else buyW, 28)
			infoY = 34
		end
		local endsAt = tonumber(pack.endsAt)
		if endsAt and st ~= "owned" then
			local timer = UI.text({
				Name = "Timer",
				text = "",
				font = "number",
				size = if c then 13 else 16,
				color = SETTINGS.amberLight,
				TextScaled = true,
				Position = UDim2.fromOffset(0, infoY),
				Size = UDim2.new(1, 0, 0, 16),
				ZIndex = 9,
			}, side)
			local function tick()
				local left = Util.secondsUntil(endsAt)
				timer.Text = if left > 0 then fmtTime(left) else "ended"
			end
			tick()
			table.insert(tickers, tick)
			infoY += 20
		end
		if st == "locked" or st == "soon" then
			local reasonLabel = UI.text({
				Name = "Why",
				text = if st == "soon" then "Coming soon!" else (why or ""),
				TextScaled = true,
				Position = UDim2.fromOffset(0, infoY),
				Size = UDim2.new(1, 0, 1, -(infoY + btnH + 8)),
				TextWrapped = true,
				ZIndex = 9,
				textStroke = 1.4,
			}, side)
			newUI("UITextSizeConstraint", { MaxTextSize = 13 }, reasonLabel)
		end
		if st == "soon" then
			local g = card:FindFirstChildOfClass("UIGradient")
			g.Color = ColorSequence.new(theme.top:Lerp(Style.buttons.inactive.top, 0.55), theme.bottom:Lerp(Style.buttons.inactive.bottom, 0.55))
		end
		return card
	end

	local ICON_BY_KEY = {
		Luck2x = "luck",
		Luck3x = "luckBoost",
		TripleOpen = "tripleOpen",
		AutoOpen = "timer",
		FastOpen = "speed",
		DoubleFossils = "currency",
		DoubleXp = "xp",
		VipLounge = "crown",
		InventorySlots = "inventory",
		InventoryPlus = "inventory",
		ParkPlus = "park",
		CompanionSlots5 = "slots",
		CompanionSlots10 = "slots",
		CompanionSlots20 = "slots",
		PlaytimeDouble = "calendar",
		RebirthDiscount = "rebirth",
		LuckPotion2x15 = "potion2",
		AdLuck2x5 = "potion2",
		LuckPotion5x15 = "potion5",
		LuckPotion10x15 = "potion10",
		ServerLuck2x = "boost",
		FossilsSmall = "currency",
		FossilsMedium = "fossils3",
		FossilsLarge = "chestSilver",
		FossilsHuge = "chestGold",
		SecretEgg1 = "eggGolden",
		SecretEgg3 = "eggRare",
		SecretEgg10 = "eggHatch",
		SeasonPassPremium = "premiumPass",
		SeasonPassSkip = "skip",
	}

	--- Raster-Karte (Pässe, Tränke, Fossilien, Server-Glück, Eier, Saison).
	local function gridCard(parent: Instance, offer, order: number, themeName: string, size: Vector2)
		local theme = themeOf(themeName)
		local c = compact()
		local card = newUI("Frame", {
			Name = "Offer_" .. tostring(offer.key),
			LayoutOrder = order,
			Size = UDim2.fromOffset(size.X, size.Y),
			ZIndex = 5,
			corner = 12,
			stroke = { color = ink, thickness = 3 },
			gradient = { top = theme.top:Lerp(theme.accent, 0.25), bottom = theme.bottom },
		}, parent)
		finishCard(card, theme, size)
		local artH = (if c then 71 else 90) + math.max(0, size.Y - (if c then 199 else 237)) -- höhere Karten: mehr Bild
		local art = newUI("Frame", {
			Name = "Art",
			Position = UDim2.fromOffset(8, 4),
			Size = UDim2.new(1, -16, 0, artH),
			ZIndex = 7,
		}, card)
		local badge = CARD_BADGES[offer.key] -- 20.12.2026 (Wunsch des Nutzers): keine Rabatt-Schilder "SPARE …" mehr
		local flagged = badge ~= nil -- 22.12.2026 (Wunsch des Nutzers): kein "×2"/"+500" mehr in der Ecke, es steht im Text
		-- Motiv und Schein teilen sich die freie Fläche unter den Schildern.
		local top = if flagged then 25 else 0
		local center = (artH + top) * 0.5
		local room = artH - top
		local light = glow(art, theme.accent:Lerp(white, 0.55), 6, 2)
		light.Position = UDim2.new(0.5, 0, 0, center)
		light.Size = UDim2.fromOffset(math.min(size.X - 20, room * 1.68), room + 6)
		local iconName = ICON_BY_KEY[offer.key] or offer.icon or "gift"
		-- Tränke und Fossilien grösser (Wunsch des Nutzers 19.12.2026); die Schilder sitzen in den Ecken daneben.
		local big = themeName == "berry" or themeName == "clay" or themeName == "sun"
		if big then
			center = artH * 0.54
			light.Position = UDim2.new(0.5, 0, 0, center)
		end
		local icon = picture(iconName, math.floor(if big then artH * 0.96 else room * 0.9), art, {
			ZIndex = 8,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = light.Position,
		})
		UI.fx.animate(icon, function(now)
			icon.Position = UDim2.new(0.5, 0, 0, center + 1.5 * math.sin(now * 1.8 + order))
		end)
		if badge then
			local badgeW = math.min(size.X - 22, 18 + 7 * utf8.len(badge))
			ribbon(card, badge, SETTINGS.badgeRed, UDim2.fromOffset(7, 7), badgeW, 22)
		end
		oddsButton(card, offer, UDim2.new(1, -7, 0, artH - 26), 12, "Odds", 54)
		local titleH = if c then 18 else 21
		local descY = artH + titleH + 13
		local btnH = if c then 44 else 48
		UI.text({
			Name = "Title",
			text = offer.displayName or tostring(offer.key),
			font = "title",
			Position = UDim2.fromOffset(8, artH + 7),
			Size = UDim2.new(1, -16, 0, titleH),
			TextScaled = true,
			textStroke = if c then 1.9 else 2.4,
			ZIndex = 8,
		}, card)
		local st, why = stateOf(offer)
		local desc = if st == "locked" or st == "soon" then (why or "Coming soon!") else (offer.description or "")
		local description = UI.text({
			Name = "Desc",
			text = desc,
			TextScaled = true,
			Position = UDim2.fromOffset(9, descY),
			Size = UDim2.new(1, -18, 1, -(descY + btnH + 17)),
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			ZIndex = 8,
			textStroke = 1.3,
		}, card)
		newUI("UITextSizeConstraint", { MinTextSize = 9, MaxTextSize = if c then 13 else 15 }, description)
		local button = priceButton(card, offer, Vector2.new(size.X - 22, btnH), 10)
		button.button.AnchorPoint = Vector2.new(0.5, 1)
		button.button.Position = UDim2.new(0.5, 0, 1, -10)
	end

	local function noteBar(text: string, order: number, buttonText: string?, onClick: (() -> ())?)
		local bar: Frame = newUI("Frame", {
			Name = "Note" .. order,
			LayoutOrder = order,
			Size = UDim2.fromOffset(cardWidth, 52),
			ZIndex = 5,
			corner = 10,
			stroke = { color = Style.colors.fieldStroke, thickness = 2 },
			gradient = { top = Style.colors.panelTop, bottom = Style.colors.panelBottom },
		}, scroll)
		UI.text({
			Name = "Text",
			text = text,
			size = if compact() then 13 else 16,
			align = "Left",
			Position = UDim2.fromOffset(14, 0),
			Size = UDim2.new(1, if buttonText then -190 else -28, 1, 0),
			TextWrapped = true,
			ZIndex = 6,
		}, bar)
		if buttonText and onClick then
			UI.button({
				name = "Go",
				text = buttonText,
				color = "amber",
				size = Vector2.new(160, 36),
				anchor = Vector2.new(1, 0.5),
				position = UDim2.new(1, -10, 0.5, -2),
				parent = bar,
				zIndex = 7,
				onClick = onClick,
			})
		end
		return bar
	end

	local function message(text: string)
		noteBar(text, 1, "Reload", function()
			task.spawn(State.refreshMonetization)
		end)
	end

	local function gridHolder(order: number, count: number): (Frame, Vector2)
		local gap = SETTINGS.cardGap
		local cols = math.clamp(math.floor((cardWidth + gap) / (154 + gap)), 1, math.min(3, count))
		local size = Vector2.new(math.floor((cardWidth - (cols - 1) * gap) / cols), (if compact() then 199 else 237) + (if currentTab == "potions" and not compact() then 46 else 0))
		local holder = newUI("Frame", {
			Name = "Grid",
			LayoutOrder = order,
			Size = UDim2.fromOffset(cardWidth, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			ZIndex = 5,
			grid = { cell = size, gap = gap, ha = "Center" },
		}, scroll)
		return holder, size
	end

	local function bagCount(): number
		local st = status()
		local bag = if type(st) == "table" then st.potionBag else nil
		local n = 0
		if type(bag) == "table" then
			for _, e in bag.entries or {} do
				n += tonumber(e.count) or 0
			end
		end
		return n
	end

	local function openPotions()
		local ok = pcall(function()
			local PotionBag = require(script.Parent.Parent:WaitForChild("PotionBag") :: ModuleScript)
			PotionBag.open(ctx)
		end)
		if not ok then
			Kit.toast("You can find your potions in the inventory.", "info")
		end
	end

	---------------------------------------------------------------------------
	-- Secret-Eier (Reiter "Eier"): je Ei eine Karte mit dem Ei (3D, animiert), seinem Secret-Dino und Kauf-Knöpfen.
	-- Bleiben zwischen Neuzeichnen bestehen (Ei-Modelle sind gross: 1400–2150 Teile).
	---------------------------------------------------------------------------
	local STAGE_LOOK = {
		-- 18.12.2026 hell (Nutzer: "viel zu dunkel"): Ei und Dino müssen sich abheben
		Schwarzloch = { top = Color3.fromRGB(214, 170, 255), bottom = Color3.fromRGB(150, 96, 230), glow = Color3.fromRGB(255, 236, 120), dinoYaw = -40, dinoPitch = 0.75 }, -- Flügel von oben zeigen
		Sonne = { top = Color3.fromRGB(255, 226, 140), bottom = Color3.fromRGB(255, 150, 80), glow = Color3.fromRGB(255, 255, 210) },
		Muschel = { top = Color3.fromRGB(170, 246, 240), bottom = Color3.fromRGB(90, 196, 220), glow = Color3.fromRGB(255, 220, 240) },
		Sanduhr = { top = Color3.fromRGB(170, 200, 255), bottom = Color3.fromRGB(100, 130, 236), glow = Color3.fromRGB(255, 236, 150) },
		Polarlicht = { top = Color3.fromRGB(190, 255, 236), bottom = Color3.fromRGB(110, 200, 240), glow = Color3.fromRGB(255, 255, 255) },
	}
	local SecretCfg = (function()
		local ok, result = pcall(function()
			return require(ConfigFolder:WaitForChild("SecretEggs", 5) :: ModuleScript)
		end)
		return if ok and type(result) == "table" then result else nil
	end)()
	local SecretEggModule = (function()
		local ok, result = pcall(function()
			return require(ReplicatedStorage.Shared.Modules:WaitForChild("SecretEgg", 5) :: ModuleScript)
		end)
		return if ok and type(result) == "table" then result else nil
	end)()

	-- 21.12.2026: in der Drachenwelt steckt der Secret-Drache im Ei (Config/Dragons)
	local function secretOf(egg: any): (string, string)
		local dragonId = if inDragonWorld() then Dragons.idFor(egg.secret) else nil
		return dragonId or egg.secret, if dragonId then Dragons.nameFor(egg.secret) else egg.secret
	end

	--- 21.12.2026 (Wunsch des Nutzers): eine Karte je Secret-Ei, alle untereinander, jede mit eigenen Kauf-Knöpfen.
	local choosing = false
	--- Dem Server zuerst sagen, um welches Ei es geht, dann `fn`. Sperre: ein Kauf nach dem anderen.
	local function withEgg(eggId: string, holdSeconds: number, fn: () -> ())
		if choosing then
			return
		end
		choosing = true
		task.spawn(function()
			local done, text = false, nil
			for _ = 1, 3 do
				local ok, res = ctx.Remotes.invoke("Monetization", "SetSecretChoice", eggId)
				local answer = if type(res) == "table" then res else {}
				if ok and answer.ok then
					done = true
					break
				end
				text = answer.message
				if answer.code ~= "rateLimited" then
					break
				end
				task.wait(0.35)
			end
			if done then
				fn()
				task.wait(holdSeconds)
			else
				Kit.toast(text or "Buying is not possible right now.", "error")
			end
			choosing = false
		end)
	end

	local function buildEggCard(egg)
		local s = { near = false, loaded = false, conn = nil, eggModel = nil, dinoModel = nil, dinoId = nil, dinoAspect = 1.5, offersKey = nil }
		local look = STAGE_LOOK[egg.model] or STAGE_LOOK.Schwarzloch
		local frame: Frame = newUI("Frame", {
			Name = "SecretStage_" .. egg.id,
			BackgroundTransparency = 0,
			ZIndex = 5,
			corner = 18,
			ClipsDescendants = true,
			stroke = { color = SETTINGS.amber, thickness = 4 },
			gradient = { top = look.top, bottom = look.bottom },
		})
		frame:SetAttribute("KeepOnRender", true)
		s.frame = frame
		local stageLight: Frame? = nil
		local function viewport(name: string, z: number, lightX: number): ViewportFrame
			return newUI("ViewportFrame", {
				Name = name,
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				LightColor = Color3.fromRGB(255, 255, 255),
				LightDirection = Vector3.new(lightX, -0.6, 1),
				Ambient = Color3.fromRGB(235, 235, 245),
				ZIndex = z,
			}, frame)
		end
		local eggVp = viewport("Egg", 7, -0.3)
		local dinoVp = viewport("Dino", 6, 0.3)
		local title: TextLabel = UI.text({
			Name = "Title",
			text = string.upper(egg.displayName or egg.id),
			font = "title",
			align = "Left",
			TextScaled = true,
			ZIndex = 10,
			textStroke = 3,
		}, frame)
		local pct = if SecretCfg.basePercent then SecretCfg.basePercent.secret else 5
		local sub: TextLabel = UI.text({
			Name = "Sub",
			text = `{pct}% chance of a Secret`,
			align = "Left",
			color = SETTINGS.amberLight,
			TextScaled = true,
			ZIndex = 10,
			textStroke = 2,
		}, frame)
		-- 19.12.2026 (Wunsch des Nutzers): Glücks-Faktor gegenüber dem normalen Spezial-Ei
		local times = 0
		if type(SecretCfg.timesNormal) == "function" then
			local okTimes, value = pcall(SecretCfg.timesNormal)
			times = if okTimes and type(value) == "number" then value else 0
		end
		local luckBox: Frame = newUI("Frame", {
			Name = "LuckBox",
			Visible = times > 1,
			ZIndex = 9,
			corner = 10,
			stroke = { color = ink, thickness = 2.5 },
			gradient = Style.buttons.confirm,
		}, frame)
		UI.text({
			Name = "Big",
			text = `{times}× MORE LUCK`,
			font = "title",
			Position = UDim2.new(0, 6, 0, 4),
			Size = UDim2.new(1, -12, 0.56, -4),
			TextScaled = true,
			textStroke = 2.4,
			ZIndex = 10,
		}, luckBox)
		UI.text({
			Name = "Small",
			text = "for Secret than in the normal Special Egg",
			Position = UDim2.new(0, 6, 0.56, 1),
			Size = UDim2.new(1, -12, 0.44, -6),
			TextScaled = true,
			textStroke = 1.5,
			ZIndex = 10,
		}, luckBox)
		-- Beschriftung am Dino: er steckt nur vielleicht im Ei
		local maybe = ribbon(frame, "CAN BE INSIDE", SETTINGS.badgeAmber, UDim2.fromOffset(0, 0), 126, 22)
		maybe.Name = "Maybe"
		maybe.AnchorPoint = Vector2.new(0.5, 0)
		local dinoName: TextLabel = UI.text({
			Name = "DinoName",
			text = "",
			font = "title",
			AnchorPoint = Vector2.new(0.5, 1),
			TextScaled = true,
			textStroke = 2,
			ZIndex = 10,
		}, frame)
		local row: Frame = newUI("Frame", {
			Name = "Buy",
			AnchorPoint = Vector2.new(0, 1),
			ZIndex = 11,
		}, frame)

		local function aim()
			if s.eggModel then
				fitCamera(eggVp, s.eggModel, 1, 0)
			end
			if s.dinoModel then
				fitCamera(dinoVp, s.dinoModel, s.dinoAspect, look.dinoYaw or SETTINGS.stageDinoYaw, look.dinoPitch)
			end
		end

		--- Modelle bauen (Ei 1400–2150 Teile): erst, wenn die Karte in die Nähe des Bildes kommt.
		function s.load()
			s.loaded = true
			if s.eggModel == nil and SecretEggModule and type(SecretEggModule.build) == "function" then
				local ok, m = pcall(SecretEggModule.build, false, egg.model)
				if ok and typeof(m) == "Instance" then
					s.eggModel = m
					m.Parent = eggVp
				else
					warn(`[Shop] Secret-Ei {egg.id}: {m}`)
				end
			end
			local id = secretOf(egg)
			if s.dinoId ~= id and DinoBuilder and type(egg.secret) == "string" then
				if s.dinoModel then
					s.dinoModel:Destroy()
					s.dinoModel = nil
				end
				local ok, m = pcall(DinoBuilder.build, id, { animated = false, anchored = true, scale = 1, detail = "full", rarity = "Secret" })
				if ok and typeof(m) == "Instance" then
					s.dinoModel = m
					s.dinoId = id
					m.Parent = dinoVp
				end
			end
			aim()
		end

		function s.animate(on: boolean)
			if on and s.conn == nil and s.eggModel and type(SecretEggModule.animate) == "function" then
				local ok, conn = pcall(SecretEggModule.animate, s.eggModel)
				if ok and typeof(conn) == "RBXScriptConnection" then
					s.conn = conn
				end
			elseif not on and s.conn then
				s.conn:Disconnect()
				s.conn = nil
			end
		end

		--- Kauf-Knöpfe 1× / 3× / 10× und "Odds". Nur neu bauen, wenn sich etwas geändert hat.
		local function paintOffers(offers, width: number, height: number)
			local keys = { width, height }
			for _, offer in offers do
				table.insert(keys, `{offer.key}:{offer.priceRobux}:{(stateOf(offer))}`)
			end
			local signature = table.concat(keys, "|")
			if signature == s.offersKey then
				return
			end
			s.offersKey = signature
			row:ClearAllChildren()
			if #offers == 0 then
				return
			end
			local oddsW, gap = if offers[1].showsOdds then 62 else 0, 10
			local buttonW = math.floor((width - oddsW - gap * (#offers - (if oddsW > 0 then 0 else 1))) / #offers)
			-- 21.12.2026 (Wunsch des Nutzers): Ersparnis gegenüber Einzelkäufen, gerechnet aus dem Preis für 1 Ei
			local tagW = if buttonW < 130 then 46 else 62 -- Handy: schmaler, damit "SAVE …" daneben passt
			local single = 0
			for _, offer in offers do
				if string.match(offer.key, "%d+$") == "1" then
					single = tonumber(offer.priceRobux) or 0
				end
			end
			for i, offer in offers do
				local button = priceButton(row, offer, Vector2.new(buttonW, height), 12, function()
					withEgg(egg.id, 1.5, function()
						buy(offer)
					end)
				end)
				button.button.Position = UDim2.fromOffset((i - 1) * (buttonW + gap), 0)
				local n = tonumber(string.match(offer.key, "%d+$")) or 1
				ribbon(row, if n == 1 then "1 EGG" else `{n} EGGS`, SETTINGS.badgeAmber, UDim2.fromOffset((i - 1) * (buttonW + gap) + 5, -11), tagW, 19)
				local saved = single * n - (tonumber(offer.priceRobux) or 0)
				if n > 1 and single > 0 and saved > 0 then
					local room = buttonW - tagW - 13
					local long = room >= 112
					local saveW = if long then 112 else math.min(room, 72)
					local save = ribbon(row, if long then `SAVE {saved} ROBUX` else `SAVE {saved}`, SETTINGS.badgeRed, UDim2.fromOffset((i - 1) * (buttonW + gap) + buttonW - saveW - 5, -11), saveW, 19)
					save.Name = "Save"
				end
			end
			if oddsW > 0 then
				oddsButton(row, offers[1], UDim2.new(1, 0, 0, math.floor((height - 32) / 2)), 13, "Odds", oddsW, function()
					withEgg(egg.id, 0.6, function()
						Purchase.showOnly(offers[1])
					end)
				end)
			end
		end

		function s.show(order: number, offers)
			local c = compact()
			local height = if c then SETTINGS.stageHeightCompact else SETTINGS.stageHeight
			local rowH = if c then 40 else 46
			local artHeight = height - rowH - 24
			frame.Size = UDim2.fromOffset(cardWidth, height)
			local eggSize = math.min(cardWidth * 0.36, artHeight + 6)
			local dinoW, dinoH = cardWidth * 0.32, artHeight - 48
			eggVp.Size = UDim2.fromOffset(eggSize, eggSize)
			eggVp.Position = UDim2.fromOffset(cardWidth * 0.5, artHeight * 0.5 + 5)
			dinoVp.Size = UDim2.fromOffset(dinoW, dinoH)
			dinoVp.Position = UDim2.fromOffset(cardWidth * 0.825, 32 + dinoH * 0.5)
			maybe.Position = UDim2.fromOffset(cardWidth * 0.825, 9)
			dinoName.Position = UDim2.fromOffset(cardWidth * 0.825, artHeight - 1) -- über den Schildern der Kauf-Knöpfe
			dinoName.Size = UDim2.fromOffset(dinoW, if c then 18 else 22)
			local left = cardWidth * 0.32 - 14
			title.Position = UDim2.fromOffset(14, 10)
			title.Size = UDim2.fromOffset(left, if c then 26 else 34)
			sub.Position = UDim2.fromOffset(14, if c then 38 else 47)
			sub.Size = UDim2.fromOffset(left, if c then 14 else 17)
			luckBox.Position = UDim2.fromOffset(14, if c then 60 else 76)
			luckBox.Size = UDim2.fromOffset(left, if c then 46 else 60)
			row.Position = UDim2.new(0, 14, 1, -12)
			row.Size = UDim2.new(1, -28, 0, rowH)
			paintOffers(offers, cardWidth - 28, rowH)
			dinoName.Text = `{select(2, secretOf(egg)) or "?"} · {pct}%`
			if stageLight == nil then
				stageLight = glow(frame, look.glow, 5, 4)
				stageLight.Position = UDim2.fromOffset(cardWidth * 0.5, artHeight * 0.5)
				stageLight.Size = UDim2.fromOffset(cardWidth * 0.7, artHeight + 20)
			end
			local aspect = dinoW / dinoH
			if aspect ~= s.dinoAspect then
				s.dinoAspect = aspect
				aim()
			end
			if s.loaded and s.dinoId ~= secretOf(egg) then
				s.loaded = false -- Welt gewechselt: anderer Secret
			end
			frame.LayoutOrder = order
			frame.Parent = scroll
		end

		function s.hide()
			s.animate(false)
			if stageLight then
				stageLight:Destroy()
				stageLight = nil
			end
			frame.Parent = nil
		end
		return s
	end

	--- Alle Secret-Eier untereinander. Nur Karten im Bild laufen animiert (Handy: nur die mittlere).
	local function buildStage()
		if SecretCfg == nil or type(SecretCfg.list) ~= "table" or #SecretCfg.list == 0 then
			return nil
		end
		local cards = {}
		for _, egg in SecretCfg.list do
			table.insert(cards, buildEggCard(egg))
		end
		local group = { visible = false }
		local loading = false

		local function update()
			if not group.visible then
				return
			end
			local top, height = scroll.AbsolutePosition.Y, scroll.AbsoluteSize.Y
			local best, bestShare = nil, 0
			local shares = {}
			for i, card in cards do
				local y, h = card.frame.AbsolutePosition.Y, math.max(card.frame.AbsoluteSize.Y, 1)
				shares[i] = (math.min(y + h, top + height) - math.max(y, top)) / h
				card.near = shares[i] > -0.6
				if shares[i] > bestShare then
					best, bestShare = i, shares[i]
				end
			end
			for i, card in cards do
				card.animate(card.loaded and (i == best or (not compact() and shares[i] >= 0.35)))
			end
			if loading then
				return
			end
			loading = true
			task.spawn(function()
				-- ein Modell pro Bild, von oben nach unten: kein Ruckler beim Öffnen
				for _, card in cards do
					if group.visible and card.near and not card.loaded then
						task.wait()
						local ok, err = pcall(card.load)
						if not ok then
							warn(`[Shop] Secret-Ei: {err}`)
						end
						group.dirty = true
					end
				end
				loading = false
				if group.dirty then
					group.dirty = false
					update()
				end
			end)
		end
		scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(update)

		function group.show(order: number, offers): number
			group.visible = true
			for i, card in cards do
				card.show(order + i - 1, offers)
			end
			table.insert(tickers, update)
			task.defer(update)
			return order + #cards
		end

		function group.hide()
			group.visible = false
			for _, card in cards do
				card.hide()
			end
		end
		return group
	end

	local NOTES = {
		featured = "The clock shows the time left. Potions go to your inventory.",
		passes = "Forever. Works right after you buy it.",
		potions = "You can use your potions in the inventory.",
		server = "For everyone on the server. Every purchase adds more time.",
		coins = "Coins for eggs. You get exactly the amount on the card.",
		fossils = "Fossils for eggs, rebirths and more.",
		eggs = "Reduced price when you buy 3 or 10 eggs. Tap Odds to see the chances.",
		season = "Season pass: premium track and levels.",
	}

	local function renderTab()
		if status() == nil then
			message("The shop can't be reached right now. Try again in a moment.")
			return
		end
		local offers = offersOfTab(currentTab)
		local order = 1
		if currentTab == "eggs" then
			if stage == nil then
				stage = buildStage()
			end
			if stage then
				local rest, secret = {}, {}
				for _, offer in offers do
					table.insert(if string.find(offer.key, "^SecretEgg%d+$") then secret else rest, offer)
				end
				order = stage.show(order, secret)
				offers = rest
				if #offers == 0 then
					return
				end
			end
		elseif stage then
			stage.hide()
		end
		if currentTab == "potions" then
			local n = bagCount()
			noteBar(if n > 0 then `You have {n} potions in stock.` else "Potions you buy go to your stock.", order, "My Potions", openPotions)
			order += 1
		end
		if #offers == 0 then
			noteBar("There are no offers here right now.", order)
			return
		end
		if currentTab == "featured" then
			for _, offer in offers do
				packCard(offer, order)
				order += 1
			end
			return
		end
		if currentTab == "server" and #offers == 1 then
			packCard(offers[1], order, TAB_THEME.server)
			return
		end
		local count = 0
		for _, offer in offers do
			if type(offer.pack) ~= "table" or not offer.pack.featured then
				count += 1
			end
		end
		local grid, cellSize
		for _, offer in offers do
			if type(offer.pack) == "table" and offer.pack.featured then
				packCard(offer, order)
				order += 1
			else
				if grid == nil then
					grid, cellSize = gridHolder(order, count)
					order += 1
				end
				gridCard(grid, offer, order, TAB_THEME[currentTab] or "fern", cellSize)
				order += 1
			end
		end
	end

	local function paintHeader()
		local tab = TAB_BY_ID[currentTab]
		headerTitle.Text = if tab then tab.text else ""
		headerNote.Text = NOTES[currentTab] or ""
		if headerIcon then
			headerIcon:Destroy()
			headerIcon = nil
		end
		if tab and tab.icon then
			headerIcon = UI.icon(tab.icon, if compact() then 24 else 28, header, { LayoutOrder = 1, ZIndex = 5 })
		end
		tabs.select(currentTab)
	end

	local function runTickers()
		for _, fn in tickers do
			local ok, err = pcall(fn)
			if not ok then
				warn(`[Shop] Anzeige: {err}`)
			end
		end
	end

	function handle.render(keepScroll: boolean?)
		local pos = if keepScroll then scroll.CanvasPosition else nil
		for _, child in scroll:GetChildren() do
			if child:IsA("GuiObject") and child:GetAttribute("KeepOnRender") ~= true then
				child:Destroy()
			end
		end
		table.clear(tickers)
		paintHeader()
		local ok, err = pcall(renderTab)
		if not ok then
			warn(`[Shop] Reiter {currentTab}: {err}`)
		end
		runTickers()
		if pos then
			task.defer(function()
				scroll.CanvasPosition = pos
			end)
		else
			scroll.CanvasPosition = Vector2.zero
		end
	end

	-- Ei-Fenster (Ei-Prompts in der Welt öffnen es über den Shop)
	eggShop = EggShop.new(ctx, {
		isShown = function()
			return false
		end,
		rerender = function() end,
	})

	local lastSize, lastBody = panel.size(), body.Size
	panel.onResize(function(size)
		if size == lastSize and body.Size == lastBody then
			return
		end
		lastSize, lastBody = size, body.Size
		layout()
		if panel.isOpen() then
			handle.render(true)
		end
	end)
	layout()

	State.on("monetization", function()
		if panel.isOpen() then
			handle.render(true)
		end
	end)
	State.on("inventory", function()
		eggShop.paint()
	end)
	State.on("coins", function()
		eggShop.paint()
	end)

	handle.open = function(args)
		local tab = if args and type(args.tab) == "string" then args.tab else nil
		if tab == "packs" and args and (args.egg ~= nil or args.age ~= nil) then
			if eggShop.openEgg(args.egg, args.age, args.dinoId) then
				return
			end
		end
		if tab ~= nil and TAB_BY_ID[tab] == nil and ALIASES[tab] ~= nil then
			tab = ALIASES[tab]
		end
		if tab ~= nil and TAB_BY_ID[tab] then
			currentTab = tab
		end
		local wasOpen = panel.isOpen()
		panel.open()
		layout()
		handle.render(false)
		task.spawn(function()
			State.refreshMonetization()
		end)
		if not wasOpen then
			-- 20.12.2026: Funnel "Shop" (Server FunnelService)
			task.spawn(ctx.Remotes.fire, "Funnel", "ShopOpened")
			local soundKey = if type(Monetization.sounds) == "table" and type(Monetization.sounds.shopOpen) == "string"
				then Monetization.sounds.shopOpen
				else SETTINGS.shopOpenSound
			ctx.callController("SoundController", "play", soundKey)
		end
		tickToken += 1
		local mine = tickToken
		task.spawn(function()
			while panel.isOpen() and mine == tickToken do
				runTickers()
				task.wait(SETTINGS.tickSeconds)
			end
		end)
	end
	handle.close = function()
		eggShop.closeDialog()
		panel.close()
	end
	handle.isOpen = function()
		return panel.isOpen() or eggShop.isOpen()
	end
	return handle
end
