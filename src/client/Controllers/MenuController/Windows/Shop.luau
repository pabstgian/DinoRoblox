--!nonstrict
--[[
	Windows/Shop.luau – Shop und Robux-Käufe (Agent 28).

	Reiter: Pässe (Gamepasses), Pet-Plätze, Glück (2x-Pass, Glückstrank), Fossilien (Zweitwährung), Packs (mit Fossilien).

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

	Remotes: Monetization.GetStatus/StatusChanged/RequestPurchase/GetOddsForPurchase/UsePotion/PurchaseResult,
	         Monetization.GetBoosts/Boosts (Shop-Ausbau 08.12.2026, über State "boosts"),
	         Draw.GetOdds (Packs), Draw.BuyPack, Draw.Notice (nur Pack-Fehler).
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
	packNoticeCodes = { insufficientFunds = true, packFull = true, invalidPack = true, inventoryFull = true, notLoaded = true },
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
	local packCache = nil -- Antwort von Draw.GetOdds (Packs)
	local packLoading = false
	local packFailed = false -- letzter Ladeversuch gescheitert: nicht automatisch wiederholen (nur per Knopf)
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
	-- Packs (Zweitwährung)
	---------------------------------------------------------------------------
	local function showPackOdds(pack)
		showOddsDialog({
			displayName = pack.name or pack.id,
			note = "Chancen pro Karte in diesem Pack (mit deinem aktuellen Glück).",
			packs = { { id = pack.id, displayName = pack.name, cardCount = pack.cardCount, luckMultiplier = pack.luckMultiplier, rarities = pack.rarities } },
		}, nil)
	end

	local function buyPack(pack)
		-- Welten-System (07.12.2026): Packs nur für offene Portale (Server prüft trotzdem, Draw.Notice portalLocked)
		local openPortals = {}
		for _, portalId in Portals.order do
			if not ctx.WorldLock.isLocked(portalId) then
				table.insert(openPortals, portalId)
			end
		end
		if #openPortals == 0 then
			openPortals = { Portals.order[1] }
		end
		local chosen = openPortals[1]
		local chips = {}
		local dialog
		dialog = Kit.confirm({
			title = `{Theme.emoji("pack")} {pack.name or pack.id}`,
			lines = {
				`{pack.cardCount or "?"} Karten · {Theme.emoji("luck")} ×{tostring(pack.luckMultiplier or 1)}`,
				if pack.portalChoice then "Wähle das Portal:" else "Das Portal wählt das Spiel.",
			},
			confirmText = `{Theme.emoji("currency")} {Kit.fmt.int(pack.price or 0)}`,
			kind = "primary",
			build = function(container)
				if pack.portalChoice then
					local row = Kit.new("Frame", {
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						list = { dir = "H", gap = 6, wrap = true },
					}, container)
					for index, portalId in openPortals do
						local def = Portals.byId[portalId]
						chips[portalId] = Kit.chip({
							parent = row,
							text = if def then def.displayName else portalId,
							selected = portalId == chosen,
							height = 40,
							layoutOrder = index,
							onToggle = function(on)
								if on then
									chosen = portalId
								else
									chosen = portalId -- mindestens ein Portal bleibt gewählt
								end
								for otherId, chip in chips do
									chip.set(otherId == chosen)
								end
							end,
						})
					end
				end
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
				Remotes.fire("Draw", "BuyPack", pack.id, chosen)
				Kit.toast("Pack wird geöffnet ...", "info")
			end,
		})
		return dialog
	end

	local function loadPacks()
		if packLoading then
			return
		end
		packLoading = true
		packFailed = false
		task.spawn(function()
			local ok, response = Remotes.invoke("Draw", "GetOdds", Portals.order[1])
			packLoading = false
			if ok and type(response) == "table" and type(response.packs) == "table" then
				packCache = response
			else
				packFailed = true
			end
			if win.isOpen() and currentTab == "packs" then
				handle.render()
			end
		end)
	end

	local function packTile(parent, pack, order: number, balance: number)
		local tile, nameLabel, infoLabel, nameY = tileShell(parent, "Pack_" .. tostring(pack.id), order, "pack", "pink")
		nameLabel.Text = pack.name or pack.id
		infoLabel.Text = `{pack.cardCount or "?"} Karten · {Theme.emoji("luck")} ×{tostring(pack.luckMultiplier or 1)}`
		infoLabel.Font = Theme.font.bold
		infoLabel.TextSize = Theme.textSize.body
		infoLabel.TextColor3 = Theme.colors.text
		Kit.outline(infoLabel)
		tileHint(tile, nameY, pack.description)
		local price = pack.price or 0
		local affordable = balance >= price
		tileButton(tile, `{Theme.emoji("currency")} {Kit.fmt.int(price)}`, if affordable then "primary" else "secondary", affordable, function()
			buyPack(pack)
		end)
		oddsButton(tile, function()
			showPackOdds(pack)
		end)
		return tile
	end

	local function renderPacks()
		if packCache == nil then
			if packFailed then
				stateMessage("Die Packs konnten gerade nicht geladen werden.", function()
					loadPacks()
					handle.render()
				end)
			else
				stateMessage("Packs werden geladen ...", nil)
				loadPacks()
			end
			return
		end
		hintLine(`{Theme.emoji("currency")} Packs kosten {currencyNameText()} – kein Robux.`, 0, "Die Chancen siehst du vor dem Kauf (%).")
		local balance = State.getCurrency()
		local grid = tileGrid(1)
		for index, pack in packCache.packs do
			packTile(grid, pack, index, balance)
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

	function handle.render()
		if list == nil then
			return
		end
		Kit.clear(list)
		table.clear(tickers)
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
	end

	---------------------------------------------------------------------------
	-- Aufbau
	---------------------------------------------------------------------------
	local content = win.content
	-- Kontostand oben rechts in der Titelleiste (Pille mit Fossilien-Icon)
	balancePill = Kit.statPill({
		parent = win.headerRight,
		name = "Balance",
		icon = "currency",
		color = Theme.colors.currency,
		text = "0",
		width = if compact then 120 else 150,
		height = 36,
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
		if currentTab == "packs" or currentTab == "currency" then
			handle.render()
		else
			updateBalance()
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

	handle.open = function(args)
		packCache = nil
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
