--!nonstrict
--[[
	EggPreviewController.luau – Eier-Vorschau in der Welt (Agent STORE, Neubau Phase 2, 09.12.2026).

	Läuft der Spieler zu einem Ei auf der Eier-Tribüne, erscheint rechts eine Tafel im Stil des neuen UI
	(UIStyle/Kit): Name des Eis, Preis mit Währung, Art (Münzen-, Fossil-, Spezial-Ei), bei gesperrten Eiern ein
	roter Streifen mit dem Hinweis aus WorldLock ("Besiege Trainer 2 in Kreide") und ein Raster aller Dinos im Ei
	(Kit.card: 3D-Bild über DinoBuilder, Name, Seltenheit in Seltenheitsfarbe, Kartenfarbe nach Seltenheit) mit
	einem Feld für die Zieh-Chance. Sortiert von Gewöhnlich bis Secret; Secret gibt es nur im Spezial-Ei.

	Auslöser: ProximityPromptService.PromptShown / PromptHidden für den Prompt "EggBuyPrompt" (Attribut
	LobbyAction = "EggBuy", EggId/PackId; MapService/Regions/LobbyDetail/EggDisplays.luau). Roblox zeigt pro Taste
	nur den nächsten Prompt (Exclusivity OnePerButton): das ist das "aktuelle" Ei. Geht der Spieler weg
	(PromptHidden), verschwindet die Tafel. Solange keine Ei-Modelle da sind (Map enabled = false), feuert nichts
	und der Controller tut nichts (die Tafel wird erst beim ersten Ei gebaut).

	Die Tafel verdeckt die Kamera nicht: rechts am Rand, PC mittig, Handy oben rechts und über dem Sprung-Knopf
	(Joystick links bleibt frei). Kein Abdunkeln, kein Blur, kein Menü: eigenes ScreenGui "EggPreview" im Menü-Band
	(DisplayOrder 11, unter offenen Tafeln 16). Versteckt sich, solange ein Menü, das Zieh-Fenster oder ein Kampf
	offen ist. Antippen einer Karte öffnet das Ei im Shop. Der Ei-Prompt selbst öffnet seit 10.12.2026 direkt 1 Ei
	(E, MenuController); mit Triple Open hängt dieser Controller einen zweiten Prompt an (T = 3 Eier, Abschnitt Prompts).

	Daten: Config/Eggs.luau (welche Arten in welchem Ei, Preis, Art), Seltenheit aus Data/DinoStats
	(Data.getRarity, Ersatz Eggs.rarityPlan), Name aus Config/Dinos. Der Client zeigt nur an.

	ZIEH-CHANCEN (seit 10.12.2026 sichtbar): Grundchance pro Dino aus derselben Formel, mit der der Server würfelt
	(Config/Packs.eggOdds mit Glück 1, Pool Packs.defaultPool, ohne Traits), geteilt durch die Arten dieser
	Seltenheit im Ei. Einzige Stelle: `EggPreviewController.chanceOf(eggId, dinoId)` weiter unten.

	    EggPreviewController.show(eggId)   Vorschau zeigen (auch für Tests ohne Map)
	    EggPreviewController.hide()
	    EggPreviewController.isShown()
	    EggPreviewController.chanceOf(eggId, dinoId) -> number? (0..1)
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EggModel = require(Shared:WaitForChild("Modules"):WaitForChild("EggModel") :: ModuleScript)
local ConfigFolder = Shared:WaitForChild("Config")
local Eggs = require(ConfigFolder:WaitForChild("Eggs") :: ModuleScript)
local Dinos = require(ConfigFolder:WaitForChild("Dinos") :: ModuleScript)
local Data = require(Shared:WaitForChild("Data") :: ModuleScript)
local Packs = require(ConfigFolder:WaitForChild("Packs") :: ModuleScript)

local Client = script.Parent.Parent
local UIStyle = Client:WaitForChild("UIStyle")
local Theme = require(UIStyle:WaitForChild("Theme") :: ModuleScript)
local Kit = require(UIStyle:WaitForChild("Kit") :: ModuleScript)
local WorldLock = require(Client:WaitForChild("UI"):WaitForChild("WorldLock") :: ModuleScript)

local localPlayer = Players.LocalPlayer

local EggPreviewController = {}

---------------------------------------------------------------------------
-- Einstellungen (leicht änderbar). Masse in virtuellen Pixeln (Theme.computeScale).
---------------------------------------------------------------------------
local SETTINGS = {
	--- Prompt der Ei-Tribüne (Config/MapLook/Lobby `eggs.action` / `eggs.promptName`).
	promptAction = "EggBuy",
	promptName = "EggBuyPrompt",
	--- 10.12.2026: zweiter Prompt für 3 Eier (nur mit Triple Open), MenuController SETTINGS.eggTripleAction.
	tripleAction = "EggTriple",
	tripleName = "EggTriplePrompt",
	tripleText = "3 Eier öffnen",
	tripleKey = Enum.KeyCode.T,
	tripleGamepadKey = Enum.KeyCode.ButtonY,
	--- Menü-Band 10–19, unter offenen Tafeln (Theme.displayOrder.menus = 16) und über dem HUD (10).
	displayOrder = Theme.displayOrder.hud + 1,
	--- Karten (PC / Handy quer) und Spalten. Handy: 4 bis 6 Spalten nach Anzahl Arten (bis 12 Arten in 2 Reihen).
	card = Vector2.new(100, 124),
	cardCompact = Vector2.new(62, 76),
	columns = 3,
	columnsCompact = 6,
	columnsMinCompact = 4,
	gap = 8,
	gapCompact = 4,
	--- Kopfleiste, Ei-Icon (ragt links oben hinaus), Rand innen.
	header = 54,
	headerCompact = 40,
	icon = 70,
	iconCompact = 50,
	iconOverhang = 14,
	iconOverhangCompact = 10,
	--- Platz rechts in der Kopfleiste für den Preis.
	priceReserve = 104,
	priceReserveCompact = 84,
	pad = 10,
	padCompact = 6,
	--- Sperr-Streifen (gesperrtes Ei).
	lockHeight = 44,
	lockHeightCompact = 26,
	--- Abstand zum Bildschirmrand. Handy: unten Platz für den Sprung-Knopf (rechts unten), oben für die Roblox-Leiste.
	-- STUDIO-TEST: Sprung-Knopf (Roblox, Handy quer ~70 px bei -95/-90) wirklich frei? HUD-Knöpfe rechts frei?
	marginRight = 16,
	marginRightCompact = 8,
	marginTop = 70,
	marginTopCompact = 2,
	bottomReserve = 70,
	bottomReserveCompact = 96,
	--- Text im Chancen-Feld, wenn chanceOf nil liefert (Ei oder Dino unbekannt).
	chancePlaceholder = "?%",
	--- Kurz warten, bevor die Tafel nach PromptHidden verschwindet (Wechsel zum Nachbar-Ei ohne Flackern).
	hideDelay = 0.15,
	--- Wie oft geprüft wird, ob ein Menü/Kampf die Vorschau verdeckt (Sekunden).
	checkEvery = 0.3,
	--- Texte.
	kindRibbon = { Coins = "MÜNZEN-EI", Fossils = "FOSSIL-EI", Special = "SPEZIAL-EI" },
	lockedTitle = "Gesperrt",
}

---------------------------------------------------------------------------
-- ZIEH-CHANCE: einzige Stelle für die Prozente der Vorschau
---------------------------------------------------------------------------

--- Zieh-Chance eines Dinos in einem Ei als Anteil (0..1) oder nil (= Platzhalter "?%").
--- Grundchance (Glück 1, ohne Traits): Packs.eggOdds -> Chance der Seltenheit, geteilt durch die Arten dieser
--- Seltenheit im Pool des Eis. Je Ei einmal gerechnet. Alle Anzeigen der Vorschau gehen nur über diese Funktion.
local chanceCache: { [string]: { [string]: number } } = {}
function EggPreviewController.chanceOf(eggId: string, dinoId: string): number?
	local cached = chanceCache[eggId]
	if cached == nil then
		local egg = Eggs.get(eggId)
		if egg == nil then
			return nil
		end
		local ok, result = pcall(function()
			local pool = Packs.defaultPool(egg)
			local odds = Packs.eggOdds(1, egg, pool, nil)
			local perDino: { [string]: number } = {}
			for rarityId, list in pool do
				local count = #list
				local p = odds[rarityId] or 0
				if count > 0 then
					for _, id in list do
						perDino[id] = p / count
					end
				end
			end
			return perDino
		end)
		if not ok then
			warn(`[EggPreview] Chancen für {eggId} nicht berechnet: {result}`)
			return nil
		end
		cached = result
		chanceCache[eggId] = result
	end
	return cached[dinoId]
end

--- Text im Chancen-Feld ("12,5%", "0,04%", sonst Platzhalter).
local function chanceText(p: number?): string
	if type(p) ~= "number" or p ~= p or p < 0 then
		return SETTINGS.chancePlaceholder
	end
	local percent = p * 100
	local text
	if percent >= 10 then
		text = string.format("%.0f", percent)
	elseif percent >= 1 then
		text = string.format("%.1f", percent)
	elseif percent >= 0.01 then
		text = string.format("%.2f", percent)
	elseif percent >= 0.001 then
		text = string.format("%.3f", percent)
	elseif p > 0 then
		return "1/" .. Theme.abbreviate(1 / p) -- sehr selten (Mythisch, Secret): "1/150M"
	else
		return "0%"
	end
	return (string.gsub(text, "%.", ",")) .. "%"
end

---------------------------------------------------------------------------
-- Daten
---------------------------------------------------------------------------
type Species = { dinoId: string, name: string, rarity: string }

local function dinoName(dinoId: string): string
	local def = Dinos.byId and Dinos.byId[dinoId]
	return if def and type(def.displayName) == "string" then def.displayName else dinoId
end

local function rarityOf(dinoId: string): string
	local ok, rarity = pcall(Data.getRarity, dinoId)
	if ok and type(rarity) == "string" and Theme.rarities[rarity] then
		return rarity
	end
	local planned = Eggs.rarityPlan and Eggs.rarityPlan[dinoId]
	return if type(planned) == "string" then planned else "Common"
end

--- Alle Arten eines Eis, sortiert von Gewöhnlich bis Secret (gleich: Name). Secret nur im Spezial-Ei.
function EggPreviewController.speciesOf(eggId: string): { Species }
	local info = Eggs.get(eggId)
	local list: { Species } = {}
	if info == nil then
		return list
	end
	local secretAllowed = info.kind == "Special" or info.allowSecret == true
	for _, dinoId in info.pool do
		local rarity = rarityOf(dinoId)
		if rarity ~= "Secret" or secretAllowed then
			table.insert(list, { dinoId = dinoId, name = dinoName(dinoId), rarity = rarity })
		end
	end
	table.sort(list, function(a, b)
		local oa, ob = Theme.rarity(a.rarity).order, Theme.rarity(b.rarity).order
		if oa ~= ob then
			return oa < ob
		end
		return a.name < b.name
	end)
	return list
end

---------------------------------------------------------------------------
-- Andere Controller (verzögert, pcall; fehlen sie, gilt "nicht offen")
---------------------------------------------------------------------------
local function controller(name: string): any
	local module = script.Parent:FindFirstChild(name)
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	return if ok and type(result) == "table" then result else nil
end

local function isOpen(name: string): boolean
	local c = controller(name)
	if c == nil or type(c.isOpen) ~= "function" then
		return false
	end
	local ok, result = pcall(c.isOpen)
	return ok and result == true
end

--- true, wenn die Vorschau gerade nicht stören darf (Menü, Zieh-Fenster, Kampf).
local function blocked(): boolean
	if localPlayer:GetAttribute("InBattle") == true then
		return true
	end
	return isOpen("MenuController") or isOpen("DrawUIController") or isOpen("BattleUIController")
end

---------------------------------------------------------------------------
-- Tafel (wird beim ersten Ei gebaut)
---------------------------------------------------------------------------
type Ui = {
	gui: ScreenGui,
	root: Frame,
	scale: UIScale,
	holder: Frame,
	open: UIScale,
	shell: Frame,
	header: Frame,
	headerGradient: UIGradient,
	iconHolder: Frame,
	iconCircle: Frame,
	iconGradient: UIGradient,
	iconStroke: UIStroke,
	ribbon: Frame,
	ribbonText: TextLabel,
	title: TextLabel,
	price: Frame,
	priceIcon: TextLabel,
	priceText: TextLabel,
	lock: Frame,
	lockText: TextLabel,
	grid: ScrollingFrame,
	layout: UIGridLayout,
	special: UIStroke,
	cards: { any },
	pills: { TextLabel },
}

local ui: Ui? = nil
local currentEgg: string? = nil
local shown = false
local viewport = Vector2.new(1280, 720)
local rainbowStop: (() -> ())? = nil

local function compact(): boolean
	return Theme.isCompact(viewport)
end

local function openShop(eggId: string)
	local menu = controller("MenuController")
	if menu and type(menu.open) == "function" then
		pcall(menu.open, "Shop", { tab = "packs", egg = eggId })
	end
end

local function buildUi(): Ui
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "EggPreview"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = SETTINGS.displayOrder
	gui.IgnoreGuiInset = false
	gui.Enabled = true
	gui.Parent = playerGui

	local root: Frame = Kit.new("Frame", { Name = "Root", Size = UDim2.fromScale(1, 1) }, gui)
	local scale = Instance.new("UIScale")
	scale.Name = "DeviceScale"
	scale.Parent = root

	local holder: Frame = Kit.new("Frame", { Name = "Preview", Visible = false, ZIndex = 2 }, root)
	local open = Instance.new("UIScale")
	open.Name = "Open"
	open.Parent = holder

	local shell: Frame = Kit.new("Frame", {
		Name = "Shell",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 2,
		corner = Theme.corner.panel,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.panel },
		gradient = { top = Theme.colors.panelTop, bottom = Theme.colors.panelBottom },
	}, holder)
	-- Spezial-Ei: zweiter, goldener Rand (Regenbogen läuft darüber)
	local special = Instance.new("UIStroke")
	special.Name = "Special"
	special.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	special.Color = Theme.colors.white
	special.Thickness = 0
	special.Parent = shell

	local header: Frame = Kit.new("Frame", {
		Name = "Header",
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 3,
		corner = Theme.corner.panel,
	}, shell)
	local headerGradient = Instance.new("UIGradient")
	headerGradient.Rotation = 90
	headerGradient.Color = Theme.sequence(Theme.families.economy)
	headerGradient.Parent = header
	-- untere Kante der Kopfleiste gerade (wie Kit.panel)
	local square: Frame = Kit.new("Frame", {
		Name = "Square",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, Theme.corner.panel),
		BackgroundColor3 = Theme.families.economy.bottom,
		BackgroundTransparency = 0,
		ZIndex = 3,
	}, header)
	local _ = square
	Kit.new("Frame", {
		Name = "Divider",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 2),
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = Theme.colors.outline,
		BackgroundTransparency = 0,
		ZIndex = 5,
	}, header)
	local title: TextLabel = Kit.text({
		Name = "Title",
		text = "",
		font = "title",
		size = Theme.textSize.large + 2,
		align = "Left",
		TextScaled = true,
		ZIndex = 6,
	}, header)
	local titleLimit = Instance.new("UITextSizeConstraint")
	titleLimit.Name = "Limit"
	titleLimit.MaxTextSize = Theme.textSize.large + 2
	titleLimit.MinTextSize = 11
	titleLimit.Parent = title

	-- Preis rechts in der Kopfleiste (Währungs-Icon + Zahl)
	local price: Frame = Kit.new("Frame", {
		Name = "Price",
		AnchorPoint = Vector2.new(1, 0.5),
		Size = UDim2.fromOffset(0, 34),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 6,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
		gradient = { top = Theme.colors.panelTop, bottom = Theme.colors.field },
		list = { dir = "H", gap = 4, va = "Center" },
		pad = { l = 6, r = 10 },
	}, header)
	local priceIcon = Kit.icon("coins", 26, price, { Name = "CurrencyIcon", LayoutOrder = 1, ZIndex = 7 }) :: any
	local priceText: TextLabel = Kit.text({
		Name = "Value",
		text = "",
		font = "number",
		size = Theme.textSize.body + 3,
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 2,
		ZIndex = 7,
	}, price)

	-- Ei-Icon (schräg, ragt links oben hinaus) mit Band "MÜNZEN-EI"
	local iconHolder: Frame = Kit.new("Frame", { Name = "IconHolder", ZIndex = 8 }, holder)
	local iconCircle: Frame = Kit.new("Frame", {
		Name = "Egg",
		Size = UDim2.fromScale(1, 1),
		Rotation = Theme.sizes.headerIconTilt,
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 8,
		corner = Theme.corner.round,
	}, iconHolder)
	local iconStroke = Kit.new("UIStroke", {
		Name = "Outline",
		Color = Theme.colors.outline,
		Thickness = Theme.stroke.button,
	}, iconCircle)
	local iconGradient = Instance.new("UIGradient")
	iconGradient.Rotation = 90
	iconGradient.Parent = iconCircle
	Kit.icon("🥚", 40, iconCircle, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.48),
		Size = UDim2.fromScale(0.72, 0.72),
		ZIndex = 9,
	})
	local ribbon: Frame = Kit.new("Frame", {
		Name = "Ribbon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 1, -2),
		Size = UDim2.new(1, 22, 0, 20),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 10,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = 2 },
	}, iconHolder)
	local ribbonGradient = Instance.new("UIGradient")
	ribbonGradient.Name = "Fill"
	ribbonGradient.Rotation = 90
	ribbonGradient.Parent = ribbon
	local ribbonText: TextLabel = Kit.text({
		Name = "Text",
		text = "",
		font = "title",
		size = Theme.textSize.tiny,
		Size = UDim2.new(1, -6, 1, 0),
		Position = UDim2.fromOffset(3, 0),
		TextScaled = true,
		ZIndex = 11,
	}, ribbon)
	local ribbonLimit = Instance.new("UITextSizeConstraint")
	ribbonLimit.MaxTextSize = Theme.textSize.small
	ribbonLimit.MinTextSize = 7
	ribbonLimit.Parent = ribbonText

	-- Sperr-Streifen (rot, Schloss + WorldLock-Hinweis)
	local lock: Frame = Kit.new("Frame", {
		Name = "Lock",
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 4,
		Visible = false,
		corner = Theme.corner.field,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
		gradient = Theme.buttons.deny,
	}, shell)
	Kit.icon("lock", 26, lock, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 6, 0.5, 0),
		ZIndex = 5,
	})
	local lockText: TextLabel = Kit.text({
		Name = "Text",
		text = "",
		size = Theme.textSize.small + 1,
		align = "Left",
		Position = UDim2.fromOffset(36, 2),
		Size = UDim2.new(1, -42, 1, -4),
		TextWrapped = true,
		TextScaled = true,
		ZIndex = 5,
	}, lock)
	local lockLimit = Instance.new("UITextSizeConstraint")
	lockLimit.MaxTextSize = Theme.textSize.small + 1
	lockLimit.MinTextSize = 9
	lockLimit.Parent = lockText

	-- Raster der Dinos (scrollt nur, wenn es nicht passt)
	local grid: ScrollingFrame = Kit.new("ScrollingFrame", {
		Name = "Dinos",
		BackgroundTransparency = 1,
		ZIndex = 4,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Theme.colors.fieldStroke,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ClipsDescendants = true,
	}, shell)
	local layout = Instance.new("UIGridLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = grid
	-- Platz für die Aura der Legendär/Mythisch/Secret-Karten (ragt 10 px hinaus)
	Kit.new("UIPadding", {
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 4),
	}, grid)

	return {
		gui = gui,
		root = root,
		scale = scale,
		holder = holder,
		open = open,
		shell = shell,
		header = header,
		headerGradient = headerGradient,
		iconHolder = iconHolder,
		iconCircle = iconCircle,
		iconGradient = iconGradient,
		iconStroke = iconStroke,
		ribbon = ribbon,
		ribbonText = ribbonText,
		title = title,
		price = price,
		priceIcon = priceIcon,
		priceText = priceText,
		lock = lock,
		lockText = lockText,
		grid = grid,
		layout = layout,
		special = special,
		cards = {},
		pills = {},
	}
end

--- Karte i (wiederverwendet) mit Chancen-Feld im freien Werte-Streifen der Kit-Karte (0,60 bis 0,71 der Höhe).
local function cardAt(u: Ui, index: number, size: Vector2): (any, TextLabel)
	local card = u.cards[index]
	if card == nil then
		card = Kit.card({
			parent = u.grid,
			size = size,
			layoutOrder = index,
			onClick = function()
				local egg = currentEgg
				if egg then
					openShop(egg)
				end
			end,
		})
		u.cards[index] = card
		-- kleine Handy-Karten: Seltenheits-Text ("Gewöhnlich") verkleinert sich statt über den Rand zu laufen
		local face = card.button:FindFirstChild("Face")
		local rarityLabel = face and face:FindFirstChild("Rarity")
		if rarityLabel and rarityLabel:IsA("TextLabel") then
			rarityLabel.TextScaled = true
			local rarityLimit = Instance.new("UITextSizeConstraint")
			rarityLimit.MaxTextSize = Theme.textSize.tiny + 1
			rarityLimit.MinTextSize = 7
			rarityLimit.Parent = rarityLabel
		end
		local pill: Frame = Kit.new("Frame", {
			Name = "Chance",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.655),
			Size = UDim2.fromScale(0.64, 0.115),
			BackgroundColor3 = Theme.colors.field,
			BackgroundTransparency = 0.1,
			ZIndex = 12,
			corner = Theme.corner.round,
			stroke = { color = Theme.colors.outline, thickness = 2 },
		}, card.button)
		local label: TextLabel = Kit.text({
			Name = "Value",
			text = SETTINGS.chancePlaceholder,
			font = "number",
			size = Theme.textSize.small,
			Size = UDim2.fromScale(1, 1),
			TextScaled = true,
			ZIndex = 13,
		}, pill)
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = Theme.textSize.small
		limit.MinTextSize = 8
		limit.Parent = label
		u.pills[index] = label
	end
	card.button.Size = UDim2.fromOffset(size.X, size.Y)
	return card, u.pills[index]
end

--- Grösse und Lage der Tafel nach Bildschirm und Anzahl Arten.
local function layoutUi(u: Ui, count: number, locked: boolean)
	local c = compact()
	local cardSize = if c then SETTINGS.cardCompact else SETTINGS.card
	local minColumns = if c then SETTINGS.columnsMinCompact else SETTINGS.columns
	local maxColumns = math.clamp(count, minColumns, if c then SETTINGS.columnsCompact else SETTINGS.columns)
	local columns = maxColumns
	local gap = if c then SETTINGS.gapCompact else SETTINGS.gap
	local pad = if c then SETTINGS.padCompact else SETTINGS.pad
	local headerH = if c then SETTINGS.headerCompact else SETTINGS.header
	local iconSize = if c then SETTINGS.iconCompact else SETTINGS.icon
	local overhang = if c then SETTINGS.iconOverhangCompact else SETTINGS.iconOverhang
	local lockH = if locked then (if c then SETTINGS.lockHeightCompact else SETTINGS.lockHeight) + pad else 0
	local rows = math.max(1, math.ceil(count / maxColumns))
	local gridW = maxColumns * cardSize.X + (maxColumns - 1) * gap
	local gridH = rows * cardSize.Y + (rows - 1) * gap + 8
	local width = gridW + 2 * pad + 6
	local wantH = headerH + pad + lockH + gridH + pad

	local marginRight = if c then SETTINGS.marginRightCompact else SETTINGS.marginRight
	local top = (if c then SETTINGS.marginTopCompact else SETTINGS.marginTop) + overhang
	local bottom = if c then SETTINGS.bottomReserveCompact else SETTINGS.bottomReserve
	local maxH = math.max(headerH + pad + lockH + cardSize.Y + pad, viewport.Y - top - bottom)
	local height = math.min(wantH, maxH)

	u.holder.Size = UDim2.fromOffset(width, height)
	if c then
		u.holder.AnchorPoint = Vector2.new(1, 0)
		u.holder.Position = UDim2.new(1, -marginRight, 0, top)
	else
		-- PC: rechts, senkrecht mittig im freien Bereich
		u.holder.AnchorPoint = Vector2.new(1, 0.5)
		local centre = top + (viewport.Y - top - bottom) / 2
		u.holder.Position = UDim2.new(1, -marginRight, 0, math.max(top + height / 2, centre))
	end

	u.header.Size = UDim2.new(1, 0, 0, headerH)
	u.iconHolder.Size = UDim2.fromOffset(iconSize, iconSize)
	u.iconHolder.Position = UDim2.fromOffset(-overhang, -overhang)
	local titleX = iconSize - overhang + (if c then 6 else 10)
	u.price.Position = UDim2.new(1, -pad, 0.5, 0)
	u.price.Size = UDim2.fromOffset(0, if c then 28 else 34)
	u.priceText.TextSize = if c then Theme.textSize.body else Theme.textSize.body + 3
	-- fester Platz für den Preis (bis "999K"), damit der Titel nie darunter läuft
	local priceW = if c then SETTINGS.priceReserveCompact else SETTINGS.priceReserve
	u.title.Position = UDim2.fromOffset(titleX, 0)
	u.title.Size = UDim2.new(1, -titleX - priceW - pad - 6, 1, -2)
	local limit = u.title:FindFirstChild("Limit") :: UITextSizeConstraint?
	if limit then
		limit.MaxTextSize = if c then Theme.textSize.body + 3 else Theme.textSize.large + 2
	end
	u.ribbon.Size = UDim2.new(1, if c then 14 else 22, 0, if c then 16 else 20)

	local y = headerH + pad
	u.lock.Visible = locked
	if locked then
		local h = if c then SETTINGS.lockHeightCompact else SETTINGS.lockHeight
		u.lock.Position = UDim2.fromOffset(pad, y)
		u.lock.Size = UDim2.new(1, -2 * pad, 0, h)
		y += h + pad
	end
	u.grid.Position = UDim2.fromOffset(pad, y - 4)
	u.grid.Size = UDim2.new(1, -2 * pad, 1, -(y - 4) - pad + 4)
	u.layout.CellSize = UDim2.fromOffset(cardSize.X, cardSize.Y)
	u.layout.CellPadding = UDim2.fromOffset(gap, gap)
	-- Noppen nur neu, wenn sich die Grösse ändert (Ersatz-Noppen sind viele Frames)
	local key = `{width}x{height}x{headerH}`
	if u.shell:GetAttribute("StudsFor") ~= key then
		u.shell:SetAttribute("StudsFor", key)
		Kit.studs(u.shell, width, height, Theme.studs.transparency, 2)
		Kit.studs(u.header, width, headerH, Theme.studs.headerTransparency, 4)
	end
	local _ = columns
end

local function applyScale(u: Ui)
	local size = u.gui.AbsoluteSize
	if size.X < 1 or size.Y < 1 then
		return
	end
	local s = Theme.computeScale(size, Kit.isTouch())
	u.scale.Scale = s
	u.root.Size = UDim2.fromScale(1 / s, 1 / s)
	viewport = size / s
end

local function stopRainbow()
	local stop = rainbowStop
	rainbowStop = nil
	if stop then
		stop()
	end
end

--- Füllt die Tafel für ein Ei.
local function fill(u: Ui, eggId: string)
	local info = Eggs.get(eggId)
	if info == nil then
		return false
	end
	local list = EggPreviewController.speciesOf(eggId)
	local unlocked = WorldLock.isEggUnlocked(eggId)
	local isSpecial = info.kind == "Special"
	local c = compact()

	u.title.Text = info.displayName
	u.priceText.Text = Theme.abbreviate(tonumber(info.price) or 0)
	-- Währungs-Icon neu (Kit.icon: Bild aus Config/UiIcons, sonst Emoji)
	local oldIcon: any = u.priceIcon
	if oldIcon then
		oldIcon:Destroy()
	end
	u.priceIcon = Kit.icon(if info.currency == "Coins" then "coins" else "currency", if c then 22 else 26, u.price, {
		Name = "CurrencyIcon",
		LayoutOrder = 1,
		ZIndex = 7,
	}) :: any
	u.iconGradient.Color = ColorSequence.new(Theme.colors.white:Lerp(info.color, 0.45), info.accent or info.color)
	u.iconStroke.Color = if isSpecial then Theme.colors.level else Theme.colors.outline
	u.iconStroke.Thickness = if isSpecial then Theme.stroke.panel else Theme.stroke.button
	u.ribbonText.Text = SETTINGS.kindRibbon[info.kind] or "EI"
	local ribbonFill = u.ribbon:FindFirstChild("Fill") :: UIGradient?
	if ribbonFill then
		local p = if isSpecial then Theme.buttons.amber elseif info.currency == "Coins" then Theme.buttons.confirm else Theme.buttons.info
		ribbonFill.Color = Theme.sequence(p)
	end
	u.headerGradient.Color = Theme.sequence(if isSpecial then Theme.families.progress else Theme.families.economy)
	local square = u.header:FindFirstChild("Square") :: Frame?
	if square then
		square.BackgroundColor3 = (if isSpecial then Theme.families.progress else Theme.families.economy).bottom
	end

	-- Spezial-Ei: Regenbogen-Rand und Regenbogen-Band
	stopRainbow()
	u.special.Thickness = if isSpecial then 3 else 0
	u.special.Color = if Kit.Settings.effects then Theme.colors.white else Theme.colors.level
	if isSpecial and Kit.Settings.effects then
		local stops = {}
		table.insert(stops, Kit.fx.rainbow(u.special, u.holder))
		rainbowStop = function()
			for _, stop in stops do
				stop()
			end
		end
	end

	u.lockText.Text = if unlocked then "" else `{SETTINGS.lockedTitle}: {WorldLock.eggLockText(eggId, true)}`
	layoutUi(u, #list, not unlocked)

	local cardSize = if c then SETTINGS.cardCompact else SETTINGS.card
	for index, species in list do
		local card, pill = cardAt(u, index, cardSize)
		card.set({
			uid = eggId .. "_" .. species.dinoId,
			dinoId = species.dinoId,
			name = species.name,
			rarity = species.rarity,
		})
		pill.Text = chanceText(EggPreviewController.chanceOf(eggId, species.dinoId))
	end
	for index = #list + 1, #u.cards do
		u.cards[index].set(nil)
	end
	u.grid.CanvasPosition = Vector2.zero
	return true
end

local function getUi(): Ui
	local existing = ui
	if existing and existing.gui.Parent then
		return existing
	end
	local made = buildUi()
	ui = made
	applyScale(made)
	made.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		applyScale(made)
		if shown and currentEgg then
			fill(made, currentEgg)
		end
	end)
	return made
end

local function animateIn(u: Ui)
	local a = Theme.anim
	u.holder.Visible = true
	u.open.Scale = a.openFrom
	TweenService:Create(u.open, TweenInfo.new(a.openTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

local function animateOut(u: Ui)
	local a = Theme.anim
	local tween = TweenService:Create(u.open, TweenInfo.new(a.closeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Scale = a.closeTo,
	})
	tween.Completed:Connect(function()
		if not shown then
			u.holder.Visible = false
			u.open.Scale = 1
		end
	end)
	tween:Play()
end

---------------------------------------------------------------------------
-- Öffentliche Funktionen
---------------------------------------------------------------------------

--- Zeigt die Vorschau für ein Ei (nichts, wenn die ID unbekannt ist).
function EggPreviewController.show(eggId: string)
	if Eggs.get(eggId) == nil then
		return
	end
	local u = getUi()
	local same = shown and currentEgg == eggId
	if not same then EggModel.preload(eggId) end
	currentEgg = eggId
	if not fill(u, eggId) then
		return
	end
	if blocked() then
		-- Menü/Kampf offen: merken, Anzeige folgt, sobald es frei ist (Prüf-Schleife)
		shown = false
		u.holder.Visible = false
		return
	end
	if not same then
		shown = true
		animateIn(u)
	end
end

function EggPreviewController.hide()
	currentEgg = nil
	if not shown then
		return
	end
	shown = false
	stopRainbow()
	local u = ui
	if u then
		animateOut(u)
	end
end

function EggPreviewController.isShown(): boolean
	return shown
end

---------------------------------------------------------------------------
-- Prompts
---------------------------------------------------------------------------
local activePrompt: ProximityPrompt? = nil
local hideToken = 0

--[[
	Taste T = 3 Eier (10.12.2026, Wunsch des Nutzers): nur mit Triple Open (Gamepass oder Zeit-Boost, Stand vom
	Server über DrawUIController.hasTripleOpen). Dann legt der Client neben den Ei-Prompt des nächsten Eis einen
	eigenen, nur lokal sichtbaren Prompt (Taste T, Handy: antippen) mit LobbyAction "EggTriple"; ausgelöst kauft der
	MenuController 3 Eier. Ohne Pass gibt es den Prompt nicht. Der Server prüft den Pass noch einmal (noTriplePass).
]]
local triplePrompt: ProximityPrompt? = nil
local drawModule: any = nil

local function drawController(): any
	if drawModule == nil then
		local module = script.Parent:FindFirstChild("DrawUIController")
		local ok, result = false, nil
		if module and module:IsA("ModuleScript") then
			ok, result = pcall(require, module)
		end
		drawModule = if ok and type(result) == "table" then result else false
	end
	return if drawModule then drawModule else nil
end

local function hasTripleOpen(): boolean
	local draw = drawController()
	if draw == nil or type(draw.hasTripleOpen) ~= "function" then
		return false
	end
	local ok, result = pcall(draw.hasTripleOpen)
	return ok and result == true
end

local function removeTriple()
	local old = triplePrompt
	triplePrompt = nil
	if old then
		old:Destroy()
	end
end

--- T-Prompt an den Ei-Prompt `prompt` hängen (oder entfernen, wenn kein Triple Open).
local function placeTriple(prompt: ProximityPrompt)
	if not hasTripleOpen() then
		removeTriple()
		return
	end
	local anchor = prompt.Parent
	if anchor == nil then
		removeTriple()
		return
	end
	if triplePrompt and triplePrompt.Parent == anchor then
		return
	end
	removeTriple()
	local p = Instance.new("ProximityPrompt")
	p.Name = SETTINGS.tripleName
	p.ActionText = SETTINGS.tripleText
	p.ObjectText = prompt.ObjectText
	p.KeyboardKeyCode = SETTINGS.tripleKey
	p.GamepadKeyCode = SETTINGS.tripleGamepadKey
	p.MaxActivationDistance = prompt.MaxActivationDistance
	p.RequiresLineOfSight = prompt.RequiresLineOfSight
	p.HoldDuration = prompt.HoldDuration
	p.Exclusivity = prompt.Exclusivity
	p.Style = prompt.Style
	p:SetAttribute("LobbyAction", SETTINGS.tripleAction)
	p:SetAttribute("PackId", prompt:GetAttribute("PackId"))
	p:SetAttribute("EggId", prompt:GetAttribute("EggId"))
	p.Parent = anchor
	triplePrompt = p
end

local function eggIdOf(prompt: ProximityPrompt): string?
	local id = prompt:GetAttribute("EggId") or prompt:GetAttribute("PackId")
	if type(id) ~= "string" then
		local parent = prompt.Parent
		id = parent and (parent:GetAttribute("EggId") or parent:GetAttribute("PackId"))
	end
	return if type(id) == "string" and Eggs.get(id) ~= nil then id else nil
end

local function isEggPrompt(prompt: ProximityPrompt): boolean
	return prompt:GetAttribute("LobbyAction") == SETTINGS.promptAction or prompt.Name == SETTINGS.promptName
end

local function onShown(prompt: ProximityPrompt)
	if not isEggPrompt(prompt) then
		return
	end
	local eggId = eggIdOf(prompt)
	if eggId == nil then
		return
	end
	activePrompt = prompt
	hideToken += 1
	placeTriple(prompt)
	EggPreviewController.show(eggId)
end

local function onHidden(prompt: ProximityPrompt)
	if prompt ~= activePrompt then
		return
	end
	activePrompt = nil
	hideToken += 1
	local mine = hideToken
	task.delay(SETTINGS.hideDelay, function()
		if mine == hideToken and activePrompt == nil then
			removeTriple()
			EggPreviewController.hide()
		end
	end)
end

--- Menü/Kampf auf: verstecken; wieder zu und Prompt noch da: zeigen. Läuft nur, solange ein Ei-Prompt aktiv ist.
local function watch()
	while true do
		task.wait(SETTINGS.checkEvery)
		local prompt = activePrompt
		if prompt ~= nil then
			if prompt.Parent == nil or not prompt.Enabled then
				activePrompt = nil
				removeTriple()
				EggPreviewController.hide()
			else
				-- Triple Open eben gekauft (oder abgelaufen): T-Prompt nachziehen
				placeTriple(prompt)
			end
			if activePrompt ~= nil and currentEgg ~= nil then
				local u = ui
				if blocked() then
					if shown and u then
						shown = false
						u.holder.Visible = false
					end
				elseif not shown and u then
					shown = true
					fill(u, currentEgg)
					animateIn(u)
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Lebenszyklus (Main.client.luau)
---------------------------------------------------------------------------
function EggPreviewController:Init() end

function EggPreviewController:Start()
	ProximityPromptService.PromptShown:Connect(function(prompt)
		onShown(prompt)
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		onHidden(prompt)
	end)
	-- Freischaltungen (Trainer besiegt): Sperr-Streifen nachziehen
	WorldLock.onChanged(function()
		local u = ui
		if shown and u and currentEgg then
			fill(u, currentEgg)
		end
	end)
	task.spawn(watch)
end

return EggPreviewController
