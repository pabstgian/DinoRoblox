--!nonstrict
--[[
	Windows/Shop.luau – Shop und Robux-Käufe (Agent 28).

	Reiter: Pässe (Gamepasses), Pet-Plätze, Glück (2x-Pass, Glückstrank), Fossilien (Zweitwährung), Packs (Münzen und Fossilien, Welle C).

	Shop-Ausbau 08.12.2026: Die Reiter kommen aus Config/Monetization `ui.tabs` (Gamepässe, Tränke & Boosts, Fossilien,
	Server, Packs). Alte Reiter-IDs gehen über `ui.tabAliases` weiter (slots -> passes, luck -> boosts). Angebote werden nach
	`tab` gefiltert und nach `order` sortiert, Preise in Robux (`priceRobux`) kommen aus dem Status (Server, aus der Config).
	Zustände je Angebot: Im Besitz, "Wird bestätigt …" (`pending`), Nicht verfügbar (`available = false`), gesperrt mit
	`blockedText` und Countdown bis `availableAt` (Meteor-Abklingzeit). Reiter "Tränke & Boosts" zeigt oben Glück, aktive
	Boosts mit Restzeit, Glückstrank-Vorrat ("Trinken", Remote Monetization.UsePotion) und Rebirth-Skip-Guthaben;
	Reiter "Server" zeigt aktuelles Server-Glück, "Nach dem Einschlag", "Meteor bereit in …" und den Hinweis
	`texts.serverEndsNote`. Fehlende Felder (Server-Teil noch alt) werden abgefangen.

	UI-Stil-Runde 08.12.2026 (Roblox-Stil): Angebote als Kacheln im Raster (runder Icon-Kreis, Name, eine kurze Zeile,
	grosser Preis-Knopf "R$ 99", runder "%"-Knopf für die Chancen); die Beschreibung steht im Tooltip. Fossilien-Pakete
	zeigen die Menge gross ("🦴 +500"). Kopf-Kästen mit Pillen (Glück, aktive Boosts, Trank-Vorrat, Server-Glück, Meteor).
	Kontostand oben rechts als Pille. Reiter mit Icons.

	Sicherheit: Der Client meldet nie "gekauft". `Monetization.RequestPurchase(key)` bittet den Server, das Roblox-Kauffenster
	zu öffnen; Gutschriften kommen nur über ProcessReceipt (docs/systeme/Monetization.md).
	Roblox-Regel: Bei bezahlten Zufallsitems müssen die Chancen VOR dem Kauf sichtbar sein. Angebote mit `showsOdds`
	zeigen darum zuerst die Chancen (Monetization.GetOddsForPurchase) und fragen dann; der Server verlangt das ausserdem
	(Antwort `oddsRequired`, die hier ebenfalls abgefangen wird).

	Welle C 08.12.2026 (Reiter Packs): Liste aus Draw.GetPacks(stageId?). Zwei Gruppen aus `groups`: Münzen-Packs
	Stufe 1–7 (Pool hängt an der Stufe, Etappe egal) und Spezial-Packs gegen Fossilien (Etappe wählbar, `portalChoice`;
	Chips für alle offenen Etappen, Wechsel lädt die Chancen neu). Jede Kachel: Stufe, Name, Karten, Glück ×,
	Höchstwerte ×, Pool, Preis in der richtigen Währung (`currency`), "Dir fehlen …" bzw. `lockedText`. Kauf über
	Draw.BuyPack(packId) bzw. Draw.BuyPack(packId, stageId) nach einer Bestätigung. Kontostand: Münzen- und
	Fossilien-Pille oben rechts. Nach jedem Pack-Kauf (Draw.Result, source "Pack") lädt die Liste neu.

	Remotes: Monetization.GetStatus/StatusChanged/RequestPurchase/GetOddsForPurchase/UsePotion/PurchaseResult,
	         Monetization.GetBoosts/Boosts (Shop-Ausbau 08.12.2026, über State "boosts"),
	         Draw.GetPacks (Packs, Welle C), Draw.BuyPack, Draw.Notice (nur Pack-Fehler), Draw.Result (nur neu laden).
	Öffnen: ctx.open("Shop", { tab = "passes" | "slots" | "luck" | "currency" | "packs" })
	        Shop-Ausbau 08.12.2026: neu auch "boosts" | "server"; "slots" und "luck" sind Kürzel (ui.tabAliases).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

--- Shop-Ausbau 08.12.2026: Config/Monetization (Reiter, Texte, Sounds, Angebote). Fehlt sie: Standardwerte unten.
local Monetization = (function()
	local ok, result = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Monetization") :: ModuleScript)
	end)
	if ok and type(result) == "table" then
		return result
	end
	warn(`[Shop] Config/Monetization nicht geladen: {result}`)
	return {}
end)()

local SETTINGS = {
	--- Fenstergrösse (virtuelle Pixel, Höchstwerte).
	windowWidth = 1000,
	windowHeight = 640,
	--- Angebots-Kacheln (Breite, Höhe, Abstand, Icon-Kreis, Knopfhöhe); kompakt = Handy quer.
	tileWidth = 220,
	tileHeight = 200,
	tileWidthCompact = 184,
	tileHeightCompact = 188,
	tileGap = 10,
	tileIcon = 64,
	tileIconCompact = 52,
	tileButtonHeight = 44,
	--- Aktive Boosts im Kopf des Reiters "Tränke & Boosts" (Pillen).
	boostPills = 4,
	--- Gamepass-Schlüssel je Reiter (Rest der Gamepasses landet in "Pässe").
	luckPassKey = "Luck2x",
	slotPassPrefix = "CompanionSlots",
	fossilProductPrefix = "Fossils",
	potionProductPrefix = "LuckPotion", -- Shop-Ausbau 08.12.2026: Ersatz-Regel, falls ein Angebot kein `tab` hat
	--- Anzeige für Preise ("R$ 99").
	robuxPrefix = "R$",
	--- Wie oft die Trank-Anzeige aktualisiert wird (Sekunden).
	tickSeconds = 1,
	--- Fehlercodes von Draw.Notice, die im Shop als Hinweis erscheinen sollen.
	packNoticeCodes = {
		insufficientFunds = true,
		packFull = true,
		invalidPack = true,
		inventoryFull = true,
		notLoaded = true,
		tooFast = true, -- Welle C 08.12.2026
		portalLocked = true, -- Welle C: Etappe (noch) nicht frei
		invalidPortal = true, -- Welle C: Etappe fehlt oder ist falsch
	},
	--- Welle C 08.12.2026: Packs (Draw.GetPacks). Kachelhöhe, Icon-Kreis, Knopfhöhe am Handy, Etappen-Chips.
	packTileHeight = 252,
	packTileHeightCompact = 222,
	packIcon = 56,
	packIconCompact = 44,
	packButtonHeightCompact = 40,
	stageChipHeight = 36,
	--- Welle C: Farbe je Pack-Stufe (tier 1–7); Spezial-Packs ohne Stufe nehmen Theme.colors.purple.
	tierColors = {
		[1] = Color3.fromRGB(236, 222, 190), -- Knochen
		[2] = Color3.fromRGB(150, 156, 170), -- Stein
		[3] = Color3.fromRGB(205, 127, 50), -- Bronze
		[4] = Color3.fromRGB(200, 210, 225), -- Silber
		[5] = Color3.fromRGB(90, 210, 240), -- Kristall
		[6] = Color3.fromRGB(240, 90, 40), -- Vulkan
		[7] = Color3.fromRGB(170, 90, 240), -- Meteor
	},
	--- Welle C: Farbe der Etappen-Chips je Welt (Worlds.worldOf).
	worldColors = {
		Trias = Color3.fromRGB(214, 120, 60),
		Jura = Color3.fromRGB(70, 170, 95),
		Kreide = Color3.fromRGB(80, 130, 220),
		Eiszeit = Color3.fromRGB(140, 210, 240),
	},
	--- Welle C: Textfarbe für "Dir fehlen …".
	missingColor = Color3.fromRGB(255, 140, 140),
	--- Shop-Ausbau 08.12.2026: Sound beim Öffnen (Config/Monetization.sounds.shopOpen, sonst dieser Platz).
	shopOpenSound = "shopOpen",
	--- Reihenfolge für Angebote ohne `order`.
	defaultOrder = 1000,
}

--- UI-Stil 08.12.2026: Icon je Reiter (Config/UiIcons-Name) und Farbe des Icon-Kreises (Theme.colors-Schlüssel).
local TAB_ICONS = { passes = "pass", boosts = "potion", currency = "currency", server = "boost", packs = "pack" }
local ICON_COLORS = {
	luck = "luck",
	potion = "purple",
	star = "accent",
	boost = "info",
	currency = "currency",
	rebirth = "rebirth",
	slots = "info",
	inventory = "info",
	draw = "pink",
	timer = "warning",
	pass = "accent",
	pack = "pink",
}

--- Shop-Ausbau 08.12.2026: Reiter-Ersatz, falls Config/Monetization.ui.tabs fehlt (lokaler Standard, gleiche IDs).
local DEFAULT_TABS = {
	{ id = "passes", text = "Gamepässe", icon = "pass" },
	{ id = "boosts", text = "Tränke & Boosts", icon = "potion" },
	{ id = "currency", text = "Fossilien", icon = "currency" },
	{ id = "server", text = "Server", icon = "boost" },
	{ id = "packs", text = "Packs", icon = "pack" },
}
local DEFAULT_ALIASES = { slots = "passes", luck = "boosts" }

local uiConfig = if type(Monetization.ui) == "table" then Monetization.ui else {}
local soundConfig = if type(Monetization.sounds) == "table" then Monetization.sounds else {}

local TABS = {}
if type(uiConfig.tabs) == "table" then
	for _, entry in uiConfig.tabs do
		if type(entry) == "table" and type(entry.id) == "string" then
			local icon = if type(entry.icon) == "string" then entry.icon else TAB_ICONS[entry.id]
			table.insert(TABS, { id = entry.id, text = tostring(entry.text or entry.id), icon = icon })
		end
	end
end
if #TABS == 0 then
	TABS = DEFAULT_TABS
end
local TAB_ALIASES = if type(uiConfig.tabAliases) == "table" then uiConfig.tabAliases else DEFAULT_ALIASES

local function isTab(id: any): boolean
	for _, entry in TABS do
		if entry.id == id then
			return true
		end
	end
	return false
end

return function(ctx)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local State = ctx.State
	local Remotes = ctx.Remotes
	local Util = ctx.Util
	local Portals = ctx.Config.Portals
	local Rarities = ctx.Config.Rarities

	-- Shop-Ausbau 08.12.2026: aktive Boosts (gemeinsam mit der HUD-Leiste)
	local BoostInfo = require(script.Parent.Parent:WaitForChild("BoostInfo") :: ModuleScript)
	-- UI-Stil 08.12.2026: Boost-Pillen wie in der HUD-Leiste
	local BoostHud = require(script.Parent.Parent:WaitForChild("BoostHud") :: ModuleScript)

	local compact = Kit.isCompact()
	local Purchase = ctx.purchase
	local purchase = Purchase.buy
	local showOddsOnly = Purchase.showOnly
	local showOddsDialog = Purchase.showDialog
	local rowsOf = Purchase.rowsOf
	local mapOf = Purchase.mapOf

	local function currencyNameText(): string
		local _, name = State.getCurrency()
		return name
	end

	local currentTab = TABS[1].id
	local tabs = nil
	local list = nil
	local balancePill = nil
	local coinsPill = nil -- Welle C 08.12.2026: Münzen-Stand neben den Fossilien
	local packCache = nil -- Welle C 08.12.2026: Antwort von Draw.GetPacks
	local packLoading = false
	local packFailed = false -- letzter Ladeversuch gescheitert: nicht automatisch wiederholen (nur per Knopf)
	local packStage = nil -- Welle C: gewählte Etappe für Packs mit `portalChoice` (nil = Server wählt die höchste offene)
	local packReloadQueued = false -- Welle C: neue Etappe gewählt, während noch geladen wird
	local packTiles = {} -- Welle C: Pack-Kacheln (für Kontostand-Änderungen ohne neues Aufbauen)
	local tickToken = 0
	local potionLabel = nil
	local potionButton = nil
	local potionStock = nil
	--- Shop-Ausbau 08.12.2026: Funktionen, die jede Sekunde (und bei neuen Daten) laufen: Restzeiten, Countdowns.
	local tickers = {}
	local refreshQueued = false

	local win = Kit.window({
		title = "Shop",
		name = "Shop",
		icon = "shop",
		width = SETTINGS.windowWidth,
		height = SETTINGS.windowHeight,
		onOpen = function()
			task.spawn(function()
				State.refreshMonetization()
				State.refreshInventory()
				State.refreshLuck()
				State.refreshCompanions()
				if State.refreshBoosts then
					State.refreshBoosts() -- Shop-Ausbau 08.12.2026
				end
			end)
		end,
	})
	local handle = {}

	local function runTickers()
		for _, fn in tickers do
			local ok, err = pcall(fn)
			if not ok then
				warn(`[Shop] Anzeige: {err}`)
			end
		end
	end

	--- Status neu holen, wenn ein Countdown abgelaufen ist (höchstens einmal gleichzeitig).
	local function queueRefresh()
		if refreshQueued then
			return
		end
		refreshQueued = true
		task.delay(1.5, function()
			refreshQueued = false
			State.refreshMonetization()
		end)
	end

	local function updateBalance()
		if balancePill then
			local balance = State.getCurrency()
			balancePill.setText(Kit.fmt.int(balance))
		end
		if coinsPill then
			local coins = State.getCoins()
			coinsPill.setText(Kit.fmt.large(coins))
		end
	end

	---------------------------------------------------------------------------
	-- Angebots-Kacheln
	---------------------------------------------------------------------------
	--- Shop-Ausbau 08.12.2026: Eintrag aus Config/Monetization (Ersatz für fehlende Status-Felder).
	local function configDef(offer)
		if offer.kind == "gamepass" then
			return if type(Monetization.gamepassByKey) == "table" then Monetization.gamepassByKey[offer.key] else nil
		end
		return if type(Monetization.productByKey) == "table" then Monetization.productByKey[offer.key] else nil
	end

	local function priceText(offer)
		local price = tonumber(offer.priceRobux)
		if price == nil then
			local def = configDef(offer)
			price = if def then tonumber(def.priceRobux) else nil
		end
		if price and price > 0 then
			return `{SETTINGS.robuxPrefix} {Kit.fmt.int(price)}`
		end
		return "Preis folgt"
	end

	--- Shop-Ausbau 08.12.2026: gesperrtes Angebot (Meteor-Abklingzeit, Server-Glück voll, Rebirth-Skips voll ...).
	--- Rückgabe: (gesperrt, Text, availableAt?). Liegt availableAt in der Vergangenheit, ist es wieder frei.
	local function blockedInfo(offer)
		if offer.blockedCode == nil and offer.blockedText == nil then
			return false, nil, nil
		end
		local at = tonumber(offer.availableAt)
		if at ~= nil and Util.secondsUntil(at) <= 0 then
			return false, nil, nil
		end
		local text
		if offer.blockedCode == "nukeCooldown" and at ~= nil then
			-- Countdown live (der Server-Text enthält die Zeit vom Sende-Zeitpunkt)
			text = BoostInfo.text("nukeCooldown", { time = Kit.fmt.duration(Util.secondsUntil(at)) })
		elseif type(offer.blockedText) == "string" and offer.blockedText ~= "" then
			text = offer.blockedText
		elseif type(offer.blockedCode) == "string" then
			text = BoostInfo.text(offer.blockedCode, {})
		else
			text = "Gerade nicht kaufbar."
		end
		return true, text, at
	end

	local function isSlotPass(offer)
		return offer.kind == "gamepass" and string.sub(tostring(offer.key), 1, #SETTINGS.slotPassPrefix) == SETTINGS.slotPassPrefix
	end

	--- UI-Stil 08.12.2026: Icon eines Angebots (Config/UiIcons-Name oder Emoji) und Farbe des Icon-Kreises.
	--- Zuerst `icon` vom Server/aus der Config, sonst nach dem Schlüssel, sonst das Icon des Reiters.
	local function offerLook(offer, tabId): (string, string)
		local def = configDef(offer)
		local icon = if type(offer.icon) == "string" and offer.icon ~= ""
			then offer.icon
			elseif def and type(def.icon) == "string" and def.icon ~= "" then def.icon
			else nil
		if icon == nil then
			local key = string.lower(tostring(offer.key))
			local function has(word: string): boolean
				return string.find(key, word, 1, true) ~= nil
			end
			if has("rebirth") then
				icon = "rebirth"
			elseif has("fossil") then
				icon = "currency"
			elseif has("potion") then
				icon = "potion"
			elseif has("maxluck") then
				icon = "star"
			elseif has("serverluck") then
				icon = "boost"
			elseif has("meteor") or has("nuke") then
				icon = "☄️"
			elseif has("luck") then
				icon = "luck"
			elseif isSlotPass(offer) or has("companion") then
				icon = "slots"
			elseif has("inventory") then
				icon = "inventory"
			elseif has("vip") then
				icon = "star"
			elseif has("open") then
				icon = "draw"
			elseif has("xp") then
				icon = "star"
			elseif has("playtime") then
				icon = "timer"
			elseif has("season") then
				icon = "pass"
			else
				icon = TAB_ICONS[tabId] or "gift"
			end
		end
		local iconName = icon :: string
		local colorKey = ICON_COLORS[iconName] or (if iconName == "☄️" then "danger" else "info")
		return iconName, colorKey
	end

	local function isIconName(icon: string): boolean
		return string.match(icon, "^%a+$") ~= nil
	end

	--- Raster für Kacheln (Zeile in der Liste, wächst mit dem Inhalt).
	-- STUDIO-TEST: UIGridLayout in einem Frame mit AutomaticSize Y innerhalb der Scroll-Liste: Höhe wächst mit?
	local function tileGrid(order: number)
		local cell = if compact
			then Vector2.new(SETTINGS.tileWidthCompact, SETTINGS.tileHeightCompact)
			else Vector2.new(SETTINGS.tileWidth, SETTINGS.tileHeight)
		return Kit.new("Frame", {
			Name = "Tiles",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = order,
			grid = { cell = cell, gap = SETTINGS.tileGap, ha = "Center" },
			pad = { l = 3, r = 3, t = 3, b = 3 },
		}, list)
	end

	--- Grundgerüst einer Kachel: Fläche mit Rand, Icon-Kreis oben, Name, eine Info-Zeile.
	--- Rückgabe: (Kachel, Name-Label, Info-Label, y der Info-Zeile).
	local function tileShell(parent, name: string, order: number, iconName: string, colorKey: string)
		local tile = Kit.new("Frame", {
			Name = name,
			LayoutOrder = order,
			BackgroundColor3 = Theme.colors.panel,
			BackgroundTransparency = 0,
			corner = Theme.corner.m,
			stroke = { color = Theme.colors.stroke, thickness = Theme.strokeWidth.thin },
			gradient = Theme.gradients.panel,
		}, parent)
		local iconSize = if compact then SETTINGS.tileIconCompact else SETTINGS.tileIcon
		local circle = Kit.new("Frame", {
			Name = "IconCircle",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 10),
			Size = UDim2.fromOffset(iconSize, iconSize),
			BackgroundColor3 = Theme.colors[colorKey] or Theme.colors.info,
			BackgroundTransparency = 0,
			corner = Theme.corner.round,
			stroke = { color = Theme.colors.outline, thickness = Theme.strokeWidth.button },
			gradient = Theme.gradients.button,
		}, tile)
		Kit.icon({
			parent = circle,
			name = if isIconName(iconName) then iconName else nil,
			emoji = if isIconName(iconName) then nil else iconName,
			size = UDim2.fromScale(0.68, 0.68),
			position = UDim2.fromScale(0.5, 0.5),
			anchor = Vector2.new(0.5, 0.5),
			zIndex = 2,
		})
		local nameY = 10 + iconSize + 6
		local nameSize = if compact then Theme.textSize.body else Theme.textSize.body + 2
		-- uiview-Prüfung 08.12.2026: lange Namen ("Glückstrank ×10 (15 Min.)") wurden abgeschnitten; jetzt
		-- verkleinert sich die Schrift bis 12 px (TextScaled + Grenze), statt "…" zu zeigen.
		local nameLabel = Kit.new("TextLabel", {
			Name = "Name",
			Position = UDim2.fromOffset(8, nameY),
			Size = UDim2.new(1, -16, 0, 22),
			Text = " ",
			Font = Theme.font.title,
			TextSize = nameSize,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, tile)
		Kit.new("UITextSizeConstraint", { MaxTextSize = nameSize, MinTextSize = 12 }, nameLabel)
		local infoY = nameY + 24
		local infoLabel = Kit.new("TextLabel", {
			Name = "Info",
			Position = UDim2.fromOffset(8, infoY),
			Size = UDim2.new(1, -16, 0, 36),
			Text = "",
			TextColor3 = Theme.colors.textDim,
			TextSize = Theme.textSize.small,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, tile)
		return tile, nameLabel, infoLabel, nameY
	end

	--- Tooltip mit dem langen Text über Name und Info-Zeile (nicht über Knöpfe, damit sich Tooltips nicht streiten).
	local function tileHint(tile, y: number, text: any)
		if type(text) ~= "string" or text == "" then
			return
		end
		local area = Kit.new("Frame", {
			Name = "Hint",
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, 62),
			ZIndex = 2,
		}, tile)
		Kit.tooltip(area, text)
	end

	--- Runder "%"-Knopf oben rechts in der Kachel (Chancen ansehen).
	local function oddsButton(tile, onClick)
		local btn = Kit.button({
			parent = tile,
			name = "Odds",
			text = "%",
			style = "info",
			size = UDim2.fromOffset(40, 40),
			position = UDim2.new(1, -6, 0, 6),
			anchor = Vector2.new(1, 0),
			round = true,
			textSize = Theme.textSize.large,
			zIndex = 3,
			onClick = onClick,
		})
		Kit.tooltip(btn, "Chancen ansehen")
		return btn
	end

	--- Grosser Knopf unten in der Kachel.
	local function tileButton(tile, text: string, style: string, enabled: boolean, onClick)
		return Kit.button({
			parent = tile,
			name = "Buy",
			text = text,
			style = style,
			size = UDim2.new(1, -16, 0, SETTINGS.tileButtonHeight),
			position = UDim2.new(0.5, 0, 1, -8),
			anchor = Vector2.new(0.5, 1),
			enabled = enabled,
			textSize = Theme.textSize.body + 1,
			onClick = onClick,
		})
	end

	--- Beschreibung für die Info-Zeile auf etwa 2 Zeilen kürzen (an einer Wortgrenze, mit "…").
	--- Der volle Text steht im Tooltip (tileHint). uiview-Prüfung 08.12.2026: lange Beschreibungen
	--- ("Max-Glück", "Rebirth ohne Fossilien") liefen sonst über den Preis-Knopf.
	-- STUDIO-TEST: Zeichen pro Zeile geschätzt (GothamBold ≈ 0,6 × Schriftgrösse); bei Bedarf charWidth anpassen.
	local function shortDescription(text: string): string
		local charWidth = Theme.textSize.small * 0.6
		local width = (if compact then SETTINGS.tileWidthCompact else SETTINGS.tileWidth) - 16
		local maxChars = math.max(12, math.floor(width / charWidth) * 2 - 4)
		local length = utf8.len(text) or #text
		if length <= maxChars then
			return text
		end
		local cutAt = utf8.offset(text, maxChars + 1) or (#text + 1)
		local cut = string.sub(text, 1, cutAt - 1)
		local trimmed = string.match(cut, "^(.*)%s") or cut
		if string.match(trimmed, "[%.!]$") then
			return trimmed
		end
		trimmed = string.gsub(trimmed, "[%s,;:%(%-]+$", "")
		return trimmed .. "…"
	end

	--- Münzen-Wirtschaft 08.12.2026: Auto-Ziehen ist aus der Spielzeit freigeschaltet
	--- (DrawUIController.getState().autoOpenUnlocked). Defensiv: fehlt der Controller oder das Feld, gilt false
	--- und der Gamepass bleibt wie bisher kaufbar.
	local function autoOpenUnlocked(): boolean
		local ok, result = pcall(function()
			local draw = ctx.getController("DrawUIController")
			if draw == nil or type(draw.getState) ~= "function" then
				return false
			end
			local drawState = draw.getState()
			return type(drawState) == "table" and drawState.autoOpenUnlocked == true
		end)
		return ok and result == true
	end

	local function offerTile(parent, offer, order, tabId)
		local iconName, colorKey = offerLook(offer, tabId)
		local tile, nameLabel, infoLabel, nameY = tileShell(parent, "Offer_" .. tostring(offer.key), order, iconName, colorKey)
		nameLabel.Text = offer.displayName or offer.key
		local description = if type(offer.description) == "string" then offer.description else ""
		local shortText = shortDescription(description)
		infoLabel.Text = shortText
		tileHint(tile, nameY, if description ~= "" then `{offer.displayName or offer.key}\n{description}` else nil)

		local blocked, blockedText, blockedAt = blockedInfo(offer)
		local owned = offer.owned == true
		-- Gamepass "AutoOpen" nicht mehr verkaufen, wenn Auto-Ziehen schon aus der Spielzeit freigeschaltet ist
		local freeUnlocked = not owned and offer.key == "AutoOpen" and autoOpenUnlocked()
		local pending = offer.pending == true -- Shop-Ausbau 08.12.2026: Kauf da, Roblox-Bestätigung fehlt noch
		local unavailable = offer.available == false
		local text = priceText(offer)
		local style = "primary"
		local enabled = true
		if owned then
			text = `{Theme.emoji("check")} Im Besitz`
			style = "success"
			enabled = false
		elseif freeUnlocked then
			text = `{Theme.emoji("check")} Freigeschaltet`
			style = "success"
			enabled = false
		elseif pending then
			text = "Wird bestätigt …"
			style = "info"
			enabled = false
		elseif unavailable then
			text = "Nicht verfügbar"
			style = "secondary"
			enabled = false
		elseif blocked then
			text = if blockedAt
				then `{Theme.emoji("timer")} {Kit.fmt.duration(Util.secondsUntil(blockedAt))}`
				else `{Theme.emoji("lock")} Gesperrt`
			style = "secondary"
			enabled = false
		end
		local buy = tileButton(tile, text, style, enabled, function()
			purchase(offer)
		end)
		if freeUnlocked then
			Kit.tooltip(buy, "Auto-Ziehen hast du schon über die Spielzeit freigeschaltet.")
		elseif pending then
			Kit.tooltip(buy, BoostInfo.text("pendingConfirmation", { name = offer.displayName or offer.key }))
		elseif unavailable then
			Kit.tooltip(buy, "Dieses Angebot ist noch nicht freigeschaltet.")
		end

		--- Info-Zeile wieder als Beschreibung (klein, gedimmt) bzw. als grosse Fossilien-Menge.
		local function showNormalInfo()
			if offer.currencyAmount then
				infoLabel.Text = `{Theme.emoji("currency")} +{Kit.fmt.int(offer.currencyAmount)}`
				infoLabel.Font = Theme.font.title
				infoLabel.TextSize = Theme.textSize.header
				infoLabel.TextColor3 = Theme.colors.currency
				Kit.outline(infoLabel)
			else
				infoLabel.Text = shortText
				infoLabel.Font = Theme.font.regular
				infoLabel.TextSize = Theme.textSize.small
				infoLabel.TextColor3 = Theme.colors.textDim
			end
		end

		-- Shop-Ausbau 08.12.2026: Sperr-Hinweis statt der Info-Zeile, mit Countdown bis availableAt
		if blocked and not owned and not freeUnlocked and not pending and not unavailable then
			infoLabel.Text = blockedText or ""
			infoLabel.Font = Theme.font.bold
			infoLabel.TextColor3 = Theme.colors.warning
			if blockedAt then
				local done = false
				table.insert(tickers, function()
					if done or buy.Parent == nil then
						return
					end
					local stillBlocked, newText, at = blockedInfo(offer)
					if stillBlocked then
						infoLabel.Text = newText or ""
						Kit.setButton(buy, {
							text = if at then `{Theme.emoji("timer")} {Kit.fmt.duration(Util.secondsUntil(at))}` else `{Theme.emoji("lock")} Gesperrt`,
						})
					else
						-- Abklingzeit vorbei: wieder kaufbar (Server prüft trotzdem), Status neu holen
						done = true
						showNormalInfo()
						Kit.setButton(buy, { text = priceText(offer), style = "primary", enabled = true })
						queueRefresh()
					end
				end)
			end
		else
			showNormalInfo()
		end
		if offer.showsOdds then
			oddsButton(tile, function()
				showOddsOnly(offer)
			end)
		end
		return tile
	end

	local function collectOffers(filter)
		local status = State.get("monetization")
		local result = {}
		if status == nil then
			return result
		end
		for _, pass in status.gamepasses or {} do
			if type(pass) == "table" and pass.key ~= nil then
				local offer = table.clone(pass)
				offer.kind = "gamepass"
				if filter(offer) then
					table.insert(result, offer)
				end
			end
		end
		for _, product in status.products or {} do
			if type(product) == "table" and product.key ~= nil then
				local offer = table.clone(product)
				offer.kind = "product"
				if filter(offer) then
					table.insert(result, offer)
				end
			end
		end
		return result
	end

	--- Shop-Ausbau 08.12.2026: Reiter eines Angebots. Zuerst `tab` vom Server, dann Config/Monetization, sonst die
	--- alten Regeln (Gamepass -> Pässe, Fossilien-Pakete -> Fossilien, Glückstränke -> Tränke & Boosts).
	local function offerTab(offer): string?
		if type(offer.tab) == "string" then
			return offer.tab
		end
		local def = configDef(offer)
		if def and type(def.tab) == "string" then
			return def.tab
		end
		local key = tostring(offer.key)
		if offer.kind == "gamepass" then
			-- alle Gamepässe (auch luckPassKey und Pet-Plätze, früher eigene Reiter) unter "Gamepässe"
			return "passes"
		end
		if string.sub(key, 1, #SETTINGS.fossilProductPrefix) == SETTINGS.fossilProductPrefix then
			return "currency"
		end
		if string.sub(key, 1, #SETTINGS.potionProductPrefix) == SETTINGS.potionProductPrefix then
			return "boosts"
		end
		return nil
	end

	local function offerOrder(offer): number
		local order = tonumber(offer.order)
		if order == nil then
			local def = configDef(offer)
			order = if def then tonumber(def.order) else nil
		end
		return order or SETTINGS.defaultOrder
	end

	--- Angebote eines Reiters, sortiert nach `order` (gleich: Gamepässe zuerst, dann Schlüssel).
	local function offersFor(tabId)
		local offers = collectOffers(function(offer)
			return offerTab(offer) == tabId
		end)
		table.sort(offers, function(a, b)
			local oa, ob = offerOrder(a), offerOrder(b)
			if oa ~= ob then
				return oa < ob
			end
			if a.kind ~= b.kind then
				return a.kind == "gamepass"
			end
			return tostring(a.key) < tostring(b.key)
		end)
		return offers
	end

	--- Kurze Hinweis-Zeile (klein, gedimmt) oben in der Liste.
	local function hintLine(text: string, order: number, tooltip: string?)
		local label = Kit.label({
			parent = list,
			text = text,
			textSize = Theme.textSize.small + 1,
			bold = true,
			color = Theme.colors.textDim,
			layoutOrder = order,
		})
		if tooltip then
			Kit.tooltip(label, tooltip)
		end
		return label
	end

	--- Platzhalter (lädt, Fehler, leer) mit optionalem Knopf "Neu laden".
	local function stateMessage(text: string, onRetry)
		local label = Kit.label({
			parent = list,
			text = text,
			color = Theme.colors.textDim,
			align = "Center",
			bold = true,
			layoutOrder = 1,
		})
		label.Size = UDim2.new(1, 0, 0, 60)
		label.AutomaticSize = Enum.AutomaticSize.None
		if onRetry then
			Kit.button({
				parent = list,
				text = "Neu laden",
				style = "primary",
				width = 180,
				layoutOrder = 2,
				onClick = onRetry,
			})
		end
	end

	---------------------------------------------------------------------------
	-- Packs (Welle C 08.12.2026: Draw.GetPacks, Münzen-Packs Stufe 1–7 und Spezial-Packs gegen Fossilien)
	---------------------------------------------------------------------------
	--- Kontostand einer Pack-Währung: live aus State (Münzen, Fossilien), sonst aus der letzten GetPacks-Antwort.
	local function packBalance(currency: string?): number
		if currency == "Coins" then
			if State.get("coins") ~= nil then
				return (State.getCoins())
			end
			return tonumber(packCache and packCache.coins) or 0
		end
		if State.get("inventory") ~= nil then
			return (State.getCurrency())
		end
		return tonumber(packCache and packCache.fossils) or 0
	end

	--- Emoji der Währung eines Packs (Münzen 🪙, Fossilien 🦴).
	local function packCurrencyEmoji(currency: string?): string
		return if currency == "Coins" then Theme.emoji("coins") else Theme.emoji("currency")
	end

	--- Name der Währung ("Münzen" / "Fossilien") aus der Antwort, sonst Ersatz.
	local function packCurrencyName(pack): string
		if type(pack.currencyName) == "string" and pack.currencyName ~= "" then
			return pack.currencyName
		end
		local names = packCache and packCache.currencyNames
		if type(names) == "table" and type(names[pack.currency]) == "string" then
			return names[pack.currency]
		end
		return if pack.currency == "Coins" then "Münzen" else "Fossilien"
	end

	--- Farbe des Icon-Kreises und der Stufen-Marke (Münzen-Packs je Stufe, Spezial-Packs lila).
	local function packColor(pack): Color3
		if pack.currency == "Coins" then
			return SETTINGS.tierColors[tonumber(pack.tier) or 0] or Theme.colors.pink
		end
		return Theme.colors.purple
	end

	local function showPackOdds(pack)
		local lines = {}
		if type(pack.poolText) == "string" and pack.poolText ~= "" then
			local poolLine = `Pool: {pack.poolText}`
			if pack.portalChoice and packCache and type(packCache.stageName) == "string" then
				poolLine = `Pool: {packCache.stageName} (gewählte Etappe)`
			end
			table.insert(lines, poolLine)
		end
		if type(pack.capNote) == "string" and pack.capNote ~= "" then
			table.insert(lines, pack.capNote)
		end
		showOddsDialog({
			displayName = pack.name or pack.id,
			note = (packCache and packCache.note) or "Chancen pro Karte in diesem Pack (mit deinem aktuellen Glück).",
			lines = lines,
			currentLuck = packCache and tonumber(packCache.luck) or nil,
			packs = { {
				id = pack.id,
				displayName = pack.name,
				cardCount = pack.cardCount,
				luckMultiplier = pack.luckMultiplier,
				rarities = pack.rarities,
			} },
		}, nil)
	end

	--- Kauf mit Bestätigung. Münzen-Packs ohne Etappe (Pool hängt an der Stufe), Spezial-Packs mit der gewählten
	--- Etappe (packStage). Antwort: Draw.Result (Enthüllung) oder Draw.Notice (Hinweis unten).
	local function buyPack(pack)
		local emoji = packCurrencyEmoji(pack.currency)
		local price = tonumber(pack.price) or 0
		local stageId = if pack.portalChoice then (packStage or (packCache and packCache.stage)) else nil
		local lines = {}
		local first = `{pack.cardCount or "?"} Karten · {Theme.emoji("luck")} Glück {pack.luckMultiplierText or Kit.fmt.mult(pack.luckMultiplier or 1)}`
		if type(pack.tierName) == "string" then
			first = `{pack.tierName} · {first}`
		end
		table.insert(lines, first)
		if stageId then
			table.insert(lines, `Etappe: {ctx.WorldLock.Worlds.stageName(stageId)}`)
		elseif type(pack.poolText) == "string" then
			table.insert(lines, `Dinos: {pack.poolText}`)
		end
		table.insert(lines, `Preis: {emoji} {pack.priceText or Kit.fmt.int(price)} {packCurrencyName(pack)}`)
		return Kit.confirm({
			title = `{Theme.emoji("pack")} {pack.name or pack.id}`,
			lines = lines,
			confirmText = `{emoji} {pack.priceShort or Kit.fmt.int(price)}`,
			kind = "primary",
			build = function(container)
				Kit.button({
					parent = container,
					text = "% Chancen",
					style = "info",
					width = 170,
					height = 40,
					textSize = Theme.textSize.body,
					onClick = function()
						showPackOdds(pack)
					end,
				})
			end,
			onConfirm = function()
				if stageId then
					Remotes.fire("Draw", "BuyPack", pack.id, stageId)
				else
					Remotes.fire("Draw", "BuyPack", pack.id)
				end
				Kit.toast("Pack wird geöffnet ...", "info")
			end,
		})
	end

	--- Lädt die Pack-Liste (Draw.GetPacks). `stageId` = Etappe für die Chancen der Spezial-Packs (nil = Server wählt).
	--- Die alte Liste bleibt sichtbar, bis die neue da ist (kein Flackern nach jedem Kauf).
	local function loadPacks(stageId: string?)
		if packLoading then
			packReloadQueued = true
			return
		end
		packLoading = true
		packFailed = false
		task.spawn(function()
			local ok, response = Remotes.invoke("Draw", "GetPacks", stageId)
			packLoading = false
			if ok and type(response) == "table" and type(response.packs) == "table" then
				packCache = response
				if type(response.stage) == "string" then
					packStage = response.stage
				end
			elseif packCache == nil then
				packFailed = true
			end
			if win.isOpen() and currentTab == "packs" then
				handle.render(true)
			end
			if packReloadQueued then
				packReloadQueued = false
				loadPacks(packStage)
			end
		end)
	end

	--- Knopf, Fehlbetrag und Sperre einer Pack-Kachel nach dem aktuellen Kontostand setzen (ohne Neuaufbau).
	local function paintPackTile(entry)
		local pack = entry.pack
		local price = tonumber(pack.price) or 0
		local balance = packBalance(pack.currency)
		local emoji = packCurrencyEmoji(pack.currency)
		local locked = pack.locked == true
		local affordable = not locked and balance >= price
		Kit.setButton(entry.button, {
			text = if locked then `{Theme.emoji("lock")} Gesperrt` else `{emoji} {pack.priceShort or Kit.fmt.int(price)}`,
			-- grün = Kauf mit Spielwährung (gelb bleibt Robux); der Münzen-Emoji ist auf Gelb kaum zu sehen
			style = if affordable then "success" else "secondary",
			enabled = affordable,
		})
		if locked then
			-- kurz über dem Knopf ("Erst ab Eiszeit III"), der ganze Satz (`lockedText`) im Tooltip des Knopfs
			entry.missing.Text = if type(pack.maxStage) == "string"
				then `Erst ab {ctx.WorldLock.Worlds.stageName(pack.maxStage)}`
				else tostring(pack.lockedText or "Noch gesperrt.")
			entry.missing.TextColor3 = Theme.colors.warning
		elseif not affordable then
			entry.missing.Text = `Dir fehlen {emoji} {Kit.fmt.large(price - balance)}`
			entry.missing.TextColor3 = SETTINGS.missingColor
		else
			entry.missing.Text = ""
		end
	end

	local function refreshPackTiles()
		for _, entry in packTiles do
			if entry.button.Parent ~= nil then
				paintPackTile(entry)
			end
		end
	end

	--- Eine Pack-Kachel: Stufen-Marke, Icon, Name, Karten und Glück, Höchstwerte, Pool, Fehlbetrag, Preis-Knopf, "%".
	local function packTile(parent, pack, order: number)
		local color = packColor(pack)
		local iconSize = if compact then SETTINGS.packIconCompact else SETTINGS.packIcon
		local tile = Kit.new("Frame", {
			Name = "Pack_" .. tostring(pack.id),
			LayoutOrder = order,
			-- gesperrt: dunkle Kachel mit dunklem Rand (Knopf "🔒 Gesperrt", Grund darüber)
			BackgroundColor3 = if pack.locked then Theme.colors.panelDark else Theme.colors.panel,
			BackgroundTransparency = 0,
			corner = Theme.corner.m,
			stroke = { color = if pack.locked then Theme.colors.outline else Theme.colors.stroke, thickness = Theme.strokeWidth.thin },
			gradient = Theme.gradients.panel,
		}, parent)
		-- Stufen-Marke oben links ("Stufe 3" bzw. "Spezial")
		local tag = Kit.new("TextLabel", {
			Name = "Tier",
			Position = UDim2.fromOffset(6, 6),
			Size = UDim2.fromOffset(if compact then 60 else 72, 22),
			BackgroundColor3 = color,
			BackgroundTransparency = 0,
			Text = tostring(pack.tierName or "Spezial"),
			Font = Theme.font.title,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
			corner = Theme.corner.round,
			stroke = { color = Theme.colors.outline, thickness = 2 },
			gradient = Theme.gradients.button,
			pad = { l = 6, r = 6, t = 2, b = 2 },
			textStroke = { color = Theme.colors.outline },
		}, tile)
		Kit.new("UITextSizeConstraint", { MaxTextSize = Theme.textSize.small, MinTextSize = 9 }, tag)
		-- Icon-Kreis
		local circle = Kit.new("Frame", {
			Name = "IconCircle",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 8),
			Size = UDim2.fromOffset(iconSize, iconSize),
			BackgroundColor3 = color,
			BackgroundTransparency = 0,
			corner = Theme.corner.round,
			stroke = { color = Theme.colors.outline, thickness = Theme.strokeWidth.button },
			gradient = Theme.gradients.button,
		}, tile)
		Kit.icon({
			parent = circle,
			name = "pack",
			size = UDim2.fromScale(0.66, 0.66),
			position = UDim2.fromScale(0.5, 0.5),
			anchor = Vector2.new(0.5, 0.5),
			zIndex = 2,
		})
		local y = 8 + iconSize + 4
		local nameSize = if compact then Theme.textSize.body else Theme.textSize.body + 2
		local nameLabel = Kit.new("TextLabel", {
			Name = "Name",
			Position = UDim2.fromOffset(8, y),
			Size = UDim2.new(1, -16, 0, 22),
			Text = tostring(pack.name or pack.id),
			Font = Theme.font.title,
			TextSize = nameSize,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, tile)
		Kit.new("UITextSizeConstraint", { MaxTextSize = nameSize, MinTextSize = 12 }, nameLabel)
		y += 22
		-- Karten und Glück-Faktor
		local info = Kit.new("TextLabel", {
			Name = "Info",
			Position = UDim2.fromOffset(8, y),
			Size = UDim2.new(1, -16, 0, 20),
			Text = `{pack.cardCount or "?"} Karten · {Theme.emoji("luck")} {pack.luckMultiplierText or Kit.fmt.mult(pack.luckMultiplier or 1)}`,
			Font = Theme.font.bold,
			TextSize = Theme.textSize.body,
			TextScaled = true,
			TextColor3 = Theme.colors.text,
			TextXAlignment = Enum.TextXAlignment.Center,
		}, tile)
		Kit.new("UITextSizeConstraint", { MaxTextSize = Theme.textSize.body, MinTextSize = 11 }, info)
		Kit.outline(info)
		y += 20
		-- Höchstwerte (nur wenn > 1), langer Text im Tooltip
		local capText = if (tonumber(pack.capMultiplier) or 1) > 1 then `✨ Höchstwerte {pack.capMultiplierText or ""}` else ""
		local cap = Kit.new("TextLabel", {
			Name = "Cap",
			Position = UDim2.fromOffset(8, y),
			Size = UDim2.new(1, -16, 0, 16),
			Text = capText,
			Font = Theme.font.bold,
			TextSize = Theme.textSize.small,
			TextColor3 = Theme.colors.warning,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, tile)
		if type(pack.capNote) == "string" and pack.capNote ~= "" then
			Kit.tooltip(cap, pack.capNote)
		end
		y += 17
		-- Pool ("Trias I bis Kreide I (67 Arten)"; Spezial-Packs: gewählte Etappe)
		local poolText = tostring(pack.poolText or "")
		if pack.portalChoice and packCache and type(packCache.stageName) == "string" then
			poolText = `Etappe: {packCache.stageName}`
		end
		local poolHeight = 34 -- zwei Zeilen (auch am Handy)
		Kit.new("TextLabel", {
			Name = "Pool",
			Position = UDim2.fromOffset(8, y),
			Size = UDim2.new(1, -16, 0, poolHeight),
			Text = poolText,
			TextColor3 = Theme.colors.textDim,
			TextSize = Theme.textSize.small,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, tile)
		-- Langer Text (Beschreibung) im Tooltip über Name und Info
		tileHint(tile, 8 + iconSize + 4, pack.description)
		-- Fehlbetrag bzw. Sperre direkt über dem Knopf
		local buttonHeight = if compact then SETTINGS.packButtonHeightCompact else SETTINGS.tileButtonHeight
		local missing = Kit.new("TextLabel", {
			Name = "Missing",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -(8 + buttonHeight + 2)),
			Size = UDim2.new(1, -12, 0, 16),
			Text = "",
			Font = Theme.font.bold,
			TextSize = Theme.textSize.small,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Center,
		}, tile)
		Kit.new("UITextSizeConstraint", { MaxTextSize = Theme.textSize.small, MinTextSize = 9 }, missing)
		local button = Kit.button({
			parent = tile,
			name = "Buy",
			text = " ",
			style = "success",
			size = UDim2.new(1, -16, 0, buttonHeight),
			position = UDim2.new(0.5, 0, 1, -8),
			anchor = Vector2.new(0.5, 1),
			textSize = Theme.textSize.body + 1,
			onClick = function()
				buyPack(pack)
			end,
		})
		Kit.tooltip(button, function()
			if pack.locked and type(pack.lockedText) == "string" then
				return pack.lockedText
			end
			return `{packCurrencyEmoji(pack.currency)} {pack.priceText or Kit.fmt.int(tonumber(pack.price) or 0)} {packCurrencyName(pack)}`
		end)
		oddsButton(tile, function()
			showPackOdds(pack)
		end)
		local entry = { pack = pack, button = button, missing = missing }
		table.insert(packTiles, entry)
		paintPackTile(entry)
		return tile
	end

	--- Gruppen-Titel ("Packs gegen Münzen") mit Währungs-Symbol.
	local function groupTitle(text: string, currency: string?, order: number)
		local label = Kit.label({
			parent = list,
			text = `{packCurrencyEmoji(currency)} {text}`,
			title = true,
			textSize = Theme.textSize.large,
			wrap = false,
			layoutOrder = order,
		})
		label.Name = "GroupTitle"
		return label
	end

	--- Etappen-Wahl der Spezial-Packs: Chips für alle offenen Etappen (Farbe der Welt). Wechsel lädt neu.
	local function stageChooser(order: number)
		local Worlds = ctx.WorldLock.Worlds
		local row = Kit.new("Frame", {
			Name = "StageChoice",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = order,
			list = { dir = "H", gap = 6, va = "Center", wrap = true },
			pad = { l = 4, r = 4, t = 2, b = 2 },
		}, list)
		local label = Kit.label({
			parent = row,
			text = Worlds.texts.stageChoice or "Etappe wählen",
			bold = true,
			textSize = Theme.textSize.small + 1,
			color = Theme.colors.textDim,
			wrap = false,
			layoutOrder = 0,
		})
		label.Size = UDim2.fromOffset(if compact then 104 else 120, SETTINGS.stageChipHeight)
		local selected = packStage or (packCache and packCache.stage)
		local chips = {}
		local index = 0
		for _, stageId in Worlds.stageOrder do
			if not ctx.WorldLock.isLocked(stageId) then
				index += 1
				local id = stageId
				chips[id] = Kit.chip({
					parent = row,
					text = Worlds.stageName(id),
					color = SETTINGS.worldColors[Worlds.worldOf(id)],
					selected = id == selected,
					height = SETTINGS.stageChipHeight,
					layoutOrder = index,
					onToggle = function()
						for otherId, chip in chips do
							chip.set(otherId == id)
						end
						if id ~= packStage then
							packStage = id
							loadPacks(id)
						end
					end,
				})
			end
		end
		return row
	end

	local function renderPacks()
		table.clear(packTiles)
		if packCache == nil then
			if packFailed then
				stateMessage("Die Packs konnten gerade nicht geladen werden.", function()
					packFailed = false
					handle.render() -- zeigt "wird geladen" und startet das Laden
				end)
			else
				stateMessage("Packs werden geladen ...", nil)
				if not packLoading then
					loadPacks(packStage)
				end
			end
			return
		end
		local luckText = if type(packCache.luckText) == "string" then packCache.luckText else Kit.fmt.luck(tonumber(packCache.luck) or 1)
		hintLine(
			`{Theme.emoji("luck")} Dein Glück: {luckText}   ·   Packs kosten Münzen oder Fossilien, kein Robux.`,
			0,
			"Die Chancen siehst du vor dem Kauf (%). Der Glück-Faktor des Packs wirkt auf dein Glück."
		)
		-- Gruppen in der Reihenfolge des Servers (Münzen-Packs, dann Spezial-Packs)
		local groups = if type(packCache.groups) == "table" and #packCache.groups > 0
			then packCache.groups
			else {
				{ id = "coins", title = "Packs gegen Münzen", currency = "Coins" },
				{ id = "fossils", title = "Spezial-Packs gegen Fossilien", currency = "Fossils" },
			}
		local order = 1
		for _, group in groups do
			local packs = {}
			for _, pack in packCache.packs do
				local kind = pack.kind or (if pack.currency == "Coins" then "coins" else "fossils")
				if kind == group.id then
					table.insert(packs, pack)
				end
			end
			if #packs > 0 then
				table.sort(packs, function(a, b)
					return (tonumber(a.order) or 0) < (tonumber(b.order) or 0)
				end)
				groupTitle(tostring(group.title or group.id), group.currency, order)
				order += 1
				local choice = false
				for _, pack in packs do
					choice = choice or pack.portalChoice == true
				end
				if choice then
					stageChooser(order)
					order += 1
				end
				local cell = if compact
					then Vector2.new(SETTINGS.tileWidthCompact, SETTINGS.packTileHeightCompact)
					else Vector2.new(SETTINGS.tileWidth, SETTINGS.packTileHeight)
				local grid = Kit.new("Frame", {
					Name = "Packs_" .. tostring(group.id),
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					LayoutOrder = order,
					grid = { cell = cell, gap = SETTINGS.tileGap, ha = "Center" },
					pad = { l = 3, r = 3, t = 3, b = 3 },
				}, list)
				order += 1
				for index, pack in packs do
					packTile(grid, pack, index)
				end
			end
		end
	end

	---------------------------------------------------------------------------
	-- Reiter-Inhalte
	---------------------------------------------------------------------------
	--- Glückstrank-Vorrat (Monetization-Status `luckPotion`, Vorrat "LuckPotion"). Aktive Tränke stehen in der
	--- Boost-Liste darüber (Shop-Ausbau 08.12.2026).
	local function updatePotion()
		if potionLabel == nil or potionLabel.Parent == nil then
			return
		end
		local status = State.get("monetization")
		local potion = status and status.luckPotion
		if type(potion) ~= "table" then
			if potionStock then
				potionStock.setText("–")
			end
			potionLabel.Text = ""
			if potionButton then
				Kit.setButton(potionButton, { enabled = false })
			end
			return
		end
		local stock = tonumber(potion.stock) or 0
		local duration = tonumber(potion.durationSeconds)
		local text = BoostInfo.mult(potion.multiplier or 2)
		if duration and duration > 0 then
			text ..= ` · {Kit.fmt.longDuration(duration)}`
		end
		potionLabel.Text = text
		if potionStock then
			potionStock.setText(Kit.fmt.int(stock))
		end
		if potionButton then
			Kit.setButton(potionButton, { enabled = stock > 0 })
		end
	end

	--- Kopf-Kasten (dunkles Feld mit Rand oben in der Liste).
	local function headerBox(name)
		return Kit.new("Frame", {
			Name = name,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 0,
			BackgroundColor3 = Theme.colors.panelDark,
			BackgroundTransparency = 0,
			corner = Theme.corner.m,
			stroke = { color = Theme.colors.stroke },
			pad = 10,
			list = { dir = "V", gap = 8 },
		}, list)
	end

	--- Zeile im Kopf-Kasten für Pillen (bricht um; links 6 px Platz, weil der Icon-Kreis übersteht).
	local function pillRow(box, name: string, order: number)
		return Kit.new("Frame", {
			Name = name,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = order,
			list = { dir = "H", gap = 14, va = "Center", wrap = true },
			pad = { l = 6, t = 2, b = 2 },
		}, box)
	end

	--- Shop-Ausbau 08.12.2026: Reiter "Tränke & Boosts" – Glück, aktive Boosts mit Restzeit, Trank-Vorrat, Rebirth-Skips.
	local function renderLuckHeader()
		local box = headerBox("LuckInfo")
		local top = pillRow(box, "Top", 1)
		local luckPill = Kit.statPill({
			parent = top,
			name = "Luck",
			icon = "luck",
			color = Theme.colors.luck,
			text = "–",
			width = if compact then 150 else 180,
			height = 48,
			layoutOrder = 1,
		})
		Kit.tooltip(luckPill.frame, "Dein Glück (alles zusammen)")
		local boostPills = {}
		for index = 1, SETTINGS.boostPills do
			local entry = BoostHud.makePill(Kit, Theme, {
				parent = top,
				name = "Boost" .. index,
				width = if compact then 124 else 140,
				height = 40,
				layoutOrder = 10 + index,
			})
			entry.frame.Visible = false
			boostPills[index] = entry
		end
		local noneLabel = Kit.label({
			parent = top,
			text = "Kein Boost aktiv",
			textSize = Theme.textSize.small + 1,
			bold = true,
			color = Theme.colors.textDim,
			wrap = false,
			layoutOrder = 30,
		})
		noneLabel.Size = UDim2.fromOffset(150, 40)
		local moreLabel = Kit.label({
			parent = top,
			text = "",
			textSize = Theme.textSize.body,
			title = true,
			wrap = false,
			layoutOrder = 31,
		})
		moreLabel.Size = UDim2.fromOffset(44, 40)
		local cappedLabel = Kit.label({
			parent = box,
			text = "⚠ " .. BoostInfo.cappedText(),
			textSize = Theme.textSize.small,
			bold = true,
			color = Theme.colors.warning,
			layoutOrder = 2,
		})
		cappedLabel.Visible = false

		local potionRow = pillRow(box, "Potion", 3)
		potionStock = Kit.statPill({
			parent = potionRow,
			name = "PotionStock",
			icon = "potion",
			color = Theme.colors.purple,
			text = "–",
			width = 110,
			height = 44,
			layoutOrder = 1,
		})
		Kit.tooltip(potionStock.frame, "Glückstränke im Vorrat")
		potionLabel = Kit.new("TextLabel", {
			Name = "PotionInfo",
			Size = UDim2.fromOffset(if compact then 96 else 130, 44),
			Text = "",
			TextColor3 = Theme.colors.textDim,
			TextSize = Theme.textSize.small + 1,
			Font = Theme.font.bold,
			TextWrapped = true,
			LayoutOrder = 2,
		}, potionRow)
		potionButton = Kit.button({
			parent = potionRow,
			text = "Trinken",
			icon = "potion",
			style = "success",
			width = if compact then 140 else 160,
			height = 44,
			layoutOrder = 3,
			onClick = function()
				task.spawn(function()
					local ok, response = Remotes.invoke("Monetization", "UsePotion")
					if ok and type(response) == "table" and response.ok ~= false and response.code ~= "noStock" then
						Kit.toast("Glückstrank aktiviert!", "success")
					else
						Kit.toast(Util.messageOf(response, "Du hast keinen Glückstrank im Vorrat."), "warning")
					end
				end)
			end,
		})
		local skipsPill = Kit.statPill({
			parent = potionRow,
			name = "RebirthSkips",
			icon = "rebirth",
			color = Theme.colors.rebirth,
			text = "0",
			width = 100,
			height = 44,
			layoutOrder = 4,
		})
		Kit.tooltip(skipsPill.frame, "Rebirth ohne Fossilien (übrig)")
		skipsPill.frame.Visible = false

		table.insert(tickers, function()
			if box.Parent == nil then
				return
			end
			local luck = State.get("luck")
			local luckText = if type(luck) == "table" and luck.totalText
				then luck.totalText
				elseif type(luck) == "table" and luck.total ~= nil then Kit.fmt.luck(luck.total)
				else "–"
			luckPill.setText(luckText)
			local boosts = BoostInfo.active()
			for index, entry in boostPills do
				local boost = boosts[index]
				entry.frame.Visible = boost ~= nil
				if boost then
					entry.set(boost)
				end
			end
			noneLabel.Visible = #boosts == 0
			local more = #boosts - #boostPills
			moreLabel.Visible = more > 0
			if more > 0 then
				moreLabel.Text = `+{more}`
			end
			cappedLabel.Visible = BoostInfo.capped()
			local status = State.get("monetization")
			local skips = if type(status) == "table" then tonumber(status.rebirthSkips) else nil
			skipsPill.frame.Visible = skips ~= nil
			if skips ~= nil then
				skipsPill.setText(Kit.fmt.int(skips))
			end
			updatePotion()
		end)
	end

	--- Shop-Ausbau 08.12.2026: Reiter "Server" – Server-Glück (Faktor, Restzeit), "Nach dem Einschlag", Meteor bereit in …
	local function renderServerHeader()
		local box = headerBox("ServerInfo")
		local top = pillRow(box, "Top", 1)
		local serverPill = Kit.statPill({
			parent = top,
			name = "ServerLuck",
			icon = "boost",
			color = Theme.colors.info,
			text = "–",
			width = if compact then 190 else 230,
			height = 48,
			layoutOrder = 1,
		})
		Kit.tooltip(serverPill.frame, `{BoostInfo.text("serverLuckLabel")}: gilt für alle im Server`)
		local meteorPill = Kit.statPill({
			parent = top,
			name = "Meteor",
			icon = "☄️",
			color = Theme.colors.danger,
			text = "–",
			width = if compact then 150 else 170,
			height = 48,
			layoutOrder = 2,
		})
		local meteorTip = "Meteor-Nuke"
		Kit.tooltip(meteorPill.frame, function()
			return meteorTip
		end)
		local detailLabel = Kit.label({
			parent = box,
			text = "",
			textSize = Theme.textSize.small + 1,
			bold = true,
			color = Theme.colors.text,
			layoutOrder = 2,
		})
		detailLabel.Visible = false
		Kit.label({
			parent = box,
			text = BoostInfo.text("serverEndsNote"),
			textSize = Theme.textSize.small,
			color = Theme.colors.textDim,
			layoutOrder = 3,
		})

		table.insert(tickers, function()
			if box.Parent == nil then
				return
			end
			local boosts = State.get("boosts")
			if type(boosts) ~= "table" then
				local status = State.get("monetization")
				boosts = if type(status) == "table" and type(status.boosts) == "table" then status.boosts else {}
			end
			local lines = {}
			-- Server-Glück (höchste aktive Stufe)
			local serverLuck = if type(boosts.serverLuck) == "table" then boosts.serverLuck else {}
			local mult = tonumber(serverLuck.multiplier) or 1
			local left = Util.secondsUntil(tonumber(serverLuck.expiresAt))
			if mult > 1 and left > 0 then
				serverPill.setText(`{BoostInfo.mult(mult)} · {Kit.fmt.duration(left)}`)
				serverPill.setColor(Theme.colors.info)
			else
				serverPill.setText("–")
				serverPill.setColor(Theme.colors.disabled)
			end
			-- Weitere Stufen (z. B. ×2 läuft nach ×5 weiter)
			if type(serverLuck.tiers) == "table" then
				for _, tier in serverLuck.tiers do
					if type(tier) == "table" then
						local tierLeft = Util.secondsUntil(tonumber(tier.expiresAt))
						local tierMult = tonumber(tier.multiplier) or 1
						if tierLeft > 0 and tierMult > 1 and tierMult ~= mult then
							table.insert(lines, `{BoostInfo.mult(tierMult)} danach noch {Kit.fmt.duration(tierLeft)}`)
						end
					end
				end
			end
			-- Nach dem Einschlag
			local afterglow = if type(boosts.afterglow) == "table" then boosts.afterglow else {}
			local glowMult = tonumber(afterglow.multiplier) or 1
			local glowLeft = Util.secondsUntil(tonumber(afterglow.expiresAt))
			if glowMult > 1 and glowLeft > 0 then
				local text = `{BoostInfo.text("afterglowLabel")}: {BoostInfo.mult(glowMult)} · {Kit.fmt.duration(glowLeft)}`
				if afterglow.appliesToYou == false then
					text ..= " (nicht für den Käufer)"
				end
				table.insert(lines, text)
			end
			-- Was für dich gilt
			local yourMult = tonumber(boosts.serverMultiplier) or 1
			local yourLeft = Util.secondsUntil(tonumber(boosts.serverExpiresAt))
			if yourMult > 1 and yourLeft > 0 then
				local source = if boosts.serverSource == "afterglow"
					then BoostInfo.text("afterglowLabel")
					else BoostInfo.text("serverLuckLabel")
				table.insert(lines, `Für dich: {BoostInfo.mult(yourMult)} ({source})`)
			end
			-- Meteor
			local nuke = if type(boosts.nuke) == "table" then boosts.nuke else nil
			if nuke == nil then
				meteorPill.setText("?")
				meteorPill.setColor(Theme.colors.disabled)
				meteorTip = "Meteor-Nuke: Stand unbekannt."
			elseif type(nuke.active) == "table" then
				local endsIn = Util.secondsUntil(tonumber(nuke.active.endsAt))
				local buyer = if type(nuke.active.buyerName) == "string" then ` von {nuke.active.buyerName}` else ""
				meteorPill.setText(if endsIn > 0 then Kit.fmt.duration(endsIn) else "💥")
				meteorPill.setColor(Theme.colors.danger)
				meteorTip = if endsIn > 0
					then `Meteor{buyer} schlägt ein! Dinos wachen in {Kit.fmt.duration(endsIn)} wieder auf.`
					else `Meteor{buyer} ist eingeschlagen.`
				table.insert(lines, meteorTip)
			else
				local readyIn = Util.secondsUntil(tonumber(nuke.readyAt))
				meteorPill.setText(if readyIn > 0 then Kit.fmt.duration(readyIn) else "Bereit!")
				meteorPill.setColor(if readyIn > 0 then Theme.colors.disabled else Theme.colors.accent)
				meteorTip = if readyIn > 0 then `Nächster Meteor bereit in {Kit.fmt.duration(readyIn)}` else "Meteor bereit!"
				local queued = tonumber(nuke.queued) or 0
				if queued > 0 then
					table.insert(lines, `☄️ {Kit.fmt.int(queued)} in der Warteschlange`)
				end
			end
			detailLabel.Visible = #lines > 0
			detailLabel.Text = table.concat(lines, "\n")
		end)
	end

	local function renderOfferTab(tabId)
		potionLabel = nil
		potionButton = nil
		potionStock = nil
		if State.get("monetization") == nil then
			stateMessage("Der Shop ist gerade nicht erreichbar. Versuch es gleich noch einmal.", function()
				task.spawn(State.refreshMonetization)
			end)
			return
		end
		if tabId == "passes" then
			-- Pet-Plätze (früher eigener Reiter "slots")
			local companions = State.get("companions")
			local slots = companions and companions.slots or "?"
			hintLine(
				`{Theme.emoji("slots")} Pet-Plätze: {slots}`,
				0,
				"Es zählt die höchste gekaufte Stufe (nicht addiert)."
			)
		elseif tabId == "boosts" then
			renderLuckHeader()
		elseif tabId == "server" then
			renderServerHeader()
		elseif tabId == "currency" then
			hintLine(`{Theme.emoji("currency")} {currencyNameText()}: für Packs und das DNA-Labor`, 0, nil)
		end
		local offers = offersFor(tabId)
		if #offers == 0 then
			hintLine("Hier gibt es noch keine Angebote.", 1, nil)
			return
		end
		local grid = tileGrid(2)
		for index, offer in offers do
			offerTile(grid, offer, index, tabId)
		end
	end

	--- Welle C 08.12.2026: `keepScroll` behält die Scroll-Stelle (z. B. nach dem Nachladen der Packs).
	function handle.render(keepScroll: boolean?)
		if list == nil then
			return
		end
		local scroll = if keepScroll then list.CanvasPosition else nil
		Kit.clear(list)
		table.clear(tickers)
		table.clear(packTiles)
		if currentTab == "packs" then
			potionLabel = nil
			potionButton = nil
			potionStock = nil
			renderPacks()
		else
			renderOfferTab(currentTab)
		end
		runTickers()
		updateBalance()
		if scroll then
			-- STUDIO-TEST: Die Liste wächst über AutomaticCanvasSize erst im nächsten Frame; darum verzögert setzen.
			task.defer(function()
				if list then
					list.CanvasPosition = scroll
				end
			end)
		end
	end

	---------------------------------------------------------------------------
	-- Aufbau
	---------------------------------------------------------------------------
	local content = win.content
	-- Kontostand oben rechts in der Titelleiste: Münzen (Welle C 08.12.2026) und Fossilien als Pillen
	coinsPill = Kit.statPill({
		parent = win.headerRight,
		name = "Coins",
		icon = "coins",
		color = Theme.colors.currency,
		text = "0",
		width = if compact then 124 else 150,
		height = 36,
		layoutOrder = 1,
	})
	Kit.tooltip(coinsPill.frame, function()
		local coins, name = State.getCoins()
		return `{name}: {Kit.fmt.int(coins)}`
	end)
	balancePill = Kit.statPill({
		parent = win.headerRight,
		name = "Balance",
		icon = "currency",
		color = Theme.colors.currency,
		text = "0",
		width = if compact then 124 else 150,
		height = 36,
		layoutOrder = 2,
	})
	Kit.tooltip(balancePill.frame, function()
		return currencyNameText()
	end)

	tabs = Kit.tabs({
		parent = content,
		items = TABS,
		selected = currentTab,
		onSelect = function(id)
			currentTab = id
			handle.render()
		end,
	})
	list = Kit.scrollList({
		parent = content,
		position = UDim2.fromOffset(0, Theme.sizes.tabHeight + 8),
		size = UDim2.new(1, 0, 1, -(Theme.sizes.tabHeight + 8)),
		gap = 10,
		pad = { r = 8, t = 2, b = 6 },
	})

	State.on("monetization", function()
		if win.isOpen() then
			handle.render()
		end
	end)
	State.on("inventory", function()
		if not win.isOpen() then
			return
		end
		if currentTab == "currency" then
			handle.render()
		else
			-- Welle C 08.12.2026: Packs bauen sich nicht neu auf, nur Knöpfe und "Dir fehlen …" ändern sich
			updateBalance()
			if currentTab == "packs" then
				refreshPackTiles()
			end
		end
	end)
	-- Welle C 08.12.2026: Münzen ändern Kontostand und Pack-Knöpfe
	State.on("coins", function()
		if not win.isOpen() then
			return
		end
		updateBalance()
		if currentTab == "packs" then
			refreshPackTiles()
		end
	end)
	-- Shop-Ausbau 08.12.2026: Glück und Server-Boosts ändern nur den Kopf (kein Neuaufbau der Liste)
	State.on("luck", function()
		if win.isOpen() and currentTab == "boosts" then
			runTickers()
		end
	end)
	State.on("boosts", function()
		if win.isOpen() and (currentTab == "server" or currentTab == "boosts") then
			runTickers()
		end
	end)
	State.on("companions", function()
		if win.isOpen() and currentTab == "passes" then
			handle.render()
		end
	end)

	-- Fehler beim Pack-Kauf (Draw.Notice) nur zeigen, solange der Shop offen ist.
	Remotes.listen("Draw", "Notice", function(info)
		if win.isOpen() and type(info) == "table" and SETTINGS.packNoticeCodes[info.code] and type(info.message) == "string" then
			Kit.toast(info.message, "warning")
		end
	end)
	-- Welle C 08.12.2026: nach einem Pack-Kauf Packs neu laden (Preise, gesperrt, "Dir fehlen …" bleiben aktuell)
	Remotes.listen("Draw", "Result", function(result)
		if win.isOpen() and currentTab == "packs" and type(result) == "table" and result.source == "Pack" then
			loadPacks(packStage)
		end
	end)

	handle.open = function(args)
		packCache = nil -- Welle C: `packStage` bleibt (gewählte Etappe)
		packFailed = false
		local tab = if args and type(args.tab) == "string" then args.tab else currentTab
		-- Shop-Ausbau 08.12.2026: alte Reiter-IDs (slots, luck) auf die neuen umleiten
		if not isTab(tab) and type(TAB_ALIASES[tab]) == "string" then
			tab = TAB_ALIASES[tab]
		end
		currentTab = if isTab(tab) then tab else TABS[1].id
		tabs.select(currentTab, true)
		local wasOpen = win.isOpen()
		win.open()
		handle.render()
		-- Shop-Ausbau 08.12.2026: Sound beim Öffnen (SoundController, verzögert und in pcall über ctx.callController)
		if not wasOpen then
			local soundKey = if type(soundConfig.shopOpen) == "string" then soundConfig.shopOpen else SETTINGS.shopOpenSound
			ctx.callController("SoundController", "play", soundKey)
		end
		tickToken += 1
		local mine = tickToken
		task.spawn(function()
			while win.isOpen() and mine == tickToken do
				runTickers()
				task.wait(SETTINGS.tickSeconds)
			end
		end)
	end
	handle.close = win.close
	handle.isOpen = win.isOpen
	return handle
end
