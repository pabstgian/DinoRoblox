--!nonstrict
--[[
	Windows/Shop.luau – Shop und Robux-Käufe (Agent 28).

	Reiter: Pässe (Gamepasses), Begleiter-Plätze, Glück (2x-Pass, Glückstrank), Fossilien (Zweitwährung), Packs (mit Fossilien).

	Shop-Ausbau 08.12.2026: Die Reiter kommen aus Config/Monetization `ui.tabs` (Gamepässe, Tränke & Boosts, Fossilien,
	Server, Packs). Alte Reiter-IDs gehen über `ui.tabAliases` weiter (slots -> passes, luck -> boosts). Angebote werden nach
	`tab` gefiltert und nach `order` sortiert, Preise in Robux (`priceRobux`) kommen aus dem Status (Server, aus der Config).
	Zustände je Angebot: Im Besitz, "Wird bestätigt …" (`pending`), Nicht verfügbar (`available = false`), gesperrt mit
	`blockedText` und Countdown bis `availableAt` (Meteor-Abklingzeit). Reiter "Tränke & Boosts" zeigt oben Glück, aktive
	Boosts mit Restzeit, Glückstrank-Vorrat ("Glückstrank benutzen", Remote Monetization.UsePotion) und Rebirth-Skip-Guthaben;
	Reiter "Server" zeigt aktuelles Server-Glück, "Nach dem Einschlag", "Meteor bereit in …" und den Hinweis
	`texts.serverEndsNote`. Fehlende Felder (Server-Teil noch alt) werden abgefangen.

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
	rowHeight = 92,
	--- Gamepass-Schlüssel je Reiter (Rest der Gamepasses landet in "Pässe").
	luckPassKey = "Luck2x",
	slotPassPrefix = "CompanionSlots",
	fossilProductPrefix = "Fossils",
	potionProductPrefix = "LuckPotion", -- Shop-Ausbau 08.12.2026: Ersatz-Regel, falls ein Angebot kein `tab` hat
	--- Anzeige für Preise.
	robuxText = "Robux",
	--- Wie oft die Trank-Anzeige aktualisiert wird (Sekunden).
	tickSeconds = 1,
	--- Fehlercodes von Draw.Notice, die im Shop als Hinweis erscheinen sollen.
	packNoticeCodes = { insufficientFunds = true, packFull = true, invalidPack = true, inventoryFull = true, notLoaded = true },
	--- Shop-Ausbau 08.12.2026: Sound beim Öffnen (Config/Monetization.sounds.shopOpen, sonst dieser Platz).
	shopOpenSound = "shopOpen",
	--- Reihenfolge für Angebote ohne `order`.
	defaultOrder = 1000,
}

--- Shop-Ausbau 08.12.2026: Reiter-Ersatz, falls Config/Monetization.ui.tabs fehlt (lokaler Standard, gleiche IDs).
local DEFAULT_TABS = {
	{ id = "passes", text = "Gamepässe" },
	{ id = "boosts", text = "Tränke & Boosts" },
	{ id = "currency", text = "Fossilien" },
	{ id = "server", text = "Server" },
	{ id = "packs", text = "Packs" },
}
local DEFAULT_ALIASES = { slots = "passes", luck = "boosts" }

local uiConfig = if type(Monetization.ui) == "table" then Monetization.ui else {}
local soundConfig = if type(Monetization.sounds) == "table" then Monetization.sounds else {}

local TABS = {}
if type(uiConfig.tabs) == "table" then
	for _, entry in uiConfig.tabs do
		if type(entry) == "table" and type(entry.id) == "string" then
			table.insert(TABS, { id = entry.id, text = tostring(entry.text or entry.id) })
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
	local balanceLabel = nil
	local packCache = nil -- Antwort von Draw.GetOdds (Packs)
	local packLoading = false
	local packFailed = false -- letzter Ladeversuch gescheitert: nicht automatisch wiederholen (nur per Knopf)
	local tickToken = 0
	local potionLabel = nil
	local potionButton = nil
	--- Shop-Ausbau 08.12.2026: Funktionen, die jede Sekunde (und bei neuen Daten) laufen: Restzeiten, Countdowns.
	local tickers = {}
	local refreshQueued = false

	local win = Kit.window({
		title = "Shop",
		name = "Shop",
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

	---------------------------------------------------------------------------
	-- Angebots-Zeilen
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
			return `{Kit.fmt.int(price)} {SETTINGS.robuxText}`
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

	local function offerRow(parent, offer, order)
		local row = Kit.new("Frame", {
			Name = "Offer_" .. tostring(offer.key),
			Size = UDim2.new(1, 0, 0, SETTINGS.rowHeight),
			LayoutOrder = order,
			BackgroundColor3 = Theme.colors.panel,
			BackgroundTransparency = 0,
			corner = Theme.corner.m,
		}, parent)
		local buttonWidth = if compact then 120 else 150
		Kit.new("TextLabel", {
			Name = "Name",
			Position = UDim2.fromOffset(12, 8),
			Size = UDim2.new(1, -(buttonWidth + 36), 0, 24),
			Text = offer.displayName or offer.key,
			Font = Theme.font.bold,
			TextSize = Theme.textSize.large,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, row)
		local blocked, blockedText, blockedAt = blockedInfo(offer)
		local description = Kit.new("TextLabel", {
			Name = "Description",
			Position = UDim2.fromOffset(12, 34),
			Size = UDim2.new(1, -(buttonWidth + 36), 0, if blocked then 30 else 48),
			Text = offer.description or "",
			TextColor3 = Theme.colors.textDim,
			TextSize = Theme.textSize.small + 1,
			TextWrapped = true,
			TextTruncate = if blocked then Enum.TextTruncate.AtEnd else Enum.TextTruncate.None,
			TextYAlignment = Enum.TextYAlignment.Top,
		}, row)

		local owned = offer.owned == true
		local pending = offer.pending == true -- Shop-Ausbau 08.12.2026: Kauf da, Roblox-Bestätigung fehlt noch
		local unavailable = offer.available == false
		local text = priceText(offer)
		local style = "primary"
		local enabled = true
		if owned then
			text = "Im Besitz"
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
			text = if blockedAt then `Bereit in {Kit.fmt.duration(Util.secondsUntil(blockedAt))}` else "Gesperrt"
			style = "secondary"
			enabled = false
		end
		local buy = Kit.button({
			parent = row,
			text = text,
			style = style,
			width = buttonWidth,
			height = 40,
			position = UDim2.new(1, -12, 0, 10),
			anchor = Vector2.new(1, 0),
			enabled = enabled,
			textSize = Theme.textSize.small + 1,
			onClick = function()
				purchase(offer)
			end,
		})
		if pending then
			Kit.tooltip(buy, BoostInfo.text("pendingConfirmation", { name = offer.displayName or offer.key }))
		elseif unavailable then
			Kit.tooltip(buy, "Dieses Angebot ist noch nicht freigeschaltet.")
		end
		-- Shop-Ausbau 08.12.2026: Sperr-Hinweis unter der Beschreibung, mit Countdown bis availableAt
		if blocked and not owned and not pending and not unavailable then
			local blockedLabel = Kit.new("TextLabel", {
				Name = "Blocked",
				Position = UDim2.fromOffset(12, 66),
				Size = UDim2.new(1, -(buttonWidth + 36), 0, 20),
				Text = blockedText or "",
				TextColor3 = Theme.colors.warning,
				TextSize = Theme.textSize.small,
				Font = Theme.font.bold,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}, row)
			Kit.tooltip(blockedLabel, blockedText or "")
			if blockedAt then
				local done = false
				table.insert(tickers, function()
					if done or buy.Parent == nil then
						return
					end
					local stillBlocked, newText, at = blockedInfo(offer)
					if stillBlocked then
						blockedLabel.Text = newText or ""
						Kit.setButton(buy, { text = if at then `Bereit in {Kit.fmt.duration(Util.secondsUntil(at))}` else "Gesperrt" })
					else
						-- Abklingzeit vorbei: wieder kaufbar (Server prüft trotzdem), Status neu holen
						done = true
						blockedLabel.Visible = false
						description.Size = UDim2.new(1, -(buttonWidth + 36), 0, 48)
						description.TextTruncate = Enum.TextTruncate.None
						Kit.setButton(buy, { text = priceText(offer), style = "primary", enabled = true })
						queueRefresh()
					end
				end)
			end
		end
		if offer.currencyAmount then
			Kit.new("TextLabel", {
				Position = UDim2.new(1, -12, 0, 50),
				AnchorPoint = Vector2.new(1, 0),
				Size = UDim2.fromOffset(buttonWidth, 14),
				Text = `+{Kit.fmt.int(offer.currencyAmount)} {currencyNameText()}`,
				TextColor3 = Theme.colors.currency,
				TextSize = Theme.textSize.tiny + 1,
				TextXAlignment = Enum.TextXAlignment.Right,
			}, row)
		end
		if offer.showsOdds then
			local oddsButton = Kit.button({
				parent = row,
				text = "Chancen ansehen",
				style = "ghost",
				width = buttonWidth,
				height = 24,
				position = UDim2.new(1, -12, 1, -4),
				anchor = Vector2.new(1, 1),
				textSize = Theme.textSize.small,
				onClick = function()
					showOddsOnly(offer)
				end,
			})
			oddsButton.Visible = true
		end
		return row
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

	local function isSlotPass(offer)
		return offer.kind == "gamepass" and string.sub(tostring(offer.key), 1, #SETTINGS.slotPassPrefix) == SETTINGS.slotPassPrefix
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
			-- alle Gamepässe (auch luckPassKey und Begleiter-Plätze, früher eigene Reiter) unter "Gamepässe"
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
			title = `{pack.name or pack.id} kaufen?`,
			lines = {
				`{pack.cardCount or "?"} Karten, Glück ×{tostring(pack.luckMultiplier or 1)}.`,
				`Preis: {Kit.fmt.int(pack.price or 0)} {currencyNameText()}.`,
				if pack.portalChoice then "Wähle das Portal für dein Pack:" else "Das Portal wird vom Spiel gewählt.",
			},
			confirmText = "Kaufen",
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
					text = "Chancen ansehen",
					style = "ghost",
					width = 200,
					height = 32,
					textSize = Theme.textSize.small + 1,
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

	local function renderPacks()
		if packCache == nil then
			local label = Kit.label({
				parent = list,
				text = if packFailed then "Die Packs konnten gerade nicht geladen werden." else "Packs werden geladen ...",
				color = Theme.colors.textDim,
				align = "Center",
				layoutOrder = 1,
			})
			label.Size = UDim2.new(1, 0, 0, 60)
			label.AutomaticSize = Enum.AutomaticSize.None
			if packFailed then
				Kit.button({
					parent = list,
					text = "Neu laden",
					width = 160,
					layoutOrder = 2,
					onClick = function()
						loadPacks()
						handle.render()
					end,
				})
			else
				loadPacks()
			end
			return
		end
		Kit.label({
			parent = list,
			text = "Packs bezahlst du mit Fossilien (kein Robux). Die Chancen siehst du vor dem Kauf.",
			color = Theme.colors.textDim,
			layoutOrder = 0,
		})
		local balance, currencyName = State.getCurrency()
		for index, pack in packCache.packs do
			local row = Kit.new("Frame", {
				Name = "Pack_" .. tostring(pack.id),
				Size = UDim2.new(1, 0, 0, SETTINGS.rowHeight),
				LayoutOrder = index,
				BackgroundColor3 = Theme.colors.panel,
				BackgroundTransparency = 0,
				corner = Theme.corner.m,
			}, list)
			local buttonWidth = if compact then 120 else 150
			Kit.new("TextLabel", {
				Position = UDim2.fromOffset(12, 8),
				Size = UDim2.new(1, -(buttonWidth + 36), 0, 24),
				Text = pack.name or pack.id,
				Font = Theme.font.bold,
				TextSize = Theme.textSize.large,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}, row)
			Kit.new("TextLabel", {
				Position = UDim2.fromOffset(12, 34),
				Size = UDim2.new(1, -(buttonWidth + 36), 0, 48),
				Text = `{pack.description or ""}\n{pack.cardCount or "?"} Karten, Glück ×{tostring(pack.luckMultiplier or 1)}`,
				TextColor3 = Theme.colors.textDim,
				TextSize = Theme.textSize.small + 1,
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
			}, row)
			local price = pack.price or 0
			local affordable = balance >= price
			Kit.button({
				parent = row,
				text = `{Kit.fmt.int(price)} {currencyName}`,
				style = if affordable then "primary" else "secondary",
				width = buttonWidth,
				height = 40,
				position = UDim2.new(1, -12, 0, 10),
				anchor = Vector2.new(1, 0),
				textSize = Theme.textSize.small + 1,
				enabled = affordable,
				onClick = function()
					buyPack(pack)
				end,
			})
			Kit.button({
				parent = row,
				text = "Chancen ansehen",
				style = "ghost",
				width = buttonWidth,
				height = 26,
				position = UDim2.new(1, -12, 1, -8),
				anchor = Vector2.new(1, 1),
				textSize = Theme.textSize.small,
				onClick = function()
					showPackOdds(pack)
				end,
			})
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
			potionLabel.Text = "Glückstrank-Vorrat: –"
			if potionButton then
				Kit.setButton(potionButton, { enabled = false })
			end
			return
		end
		local stock = tonumber(potion.stock) or 0
		local duration = tonumber(potion.durationSeconds)
		local text = `Glückstrank-Vorrat ({BoostInfo.mult(potion.multiplier or 2)}`
		if duration and duration > 0 then
			text ..= `, je {Kit.fmt.longDuration(duration)}`
		end
		text ..= `): {Kit.fmt.int(stock)}`
		potionLabel.Text = text
		if potionButton then
			Kit.setButton(potionButton, { enabled = stock > 0 })
		end
	end

	--- Kopf-Kasten (dunkles Feld oben in der Liste).
	local function headerBox(name)
		return Kit.new("Frame", {
			Name = name,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 0,
			BackgroundColor3 = Theme.colors.panelDark,
			BackgroundTransparency = 0,
			corner = Theme.corner.m,
			pad = 10,
			list = { dir = "V", gap = 4 },
		}, list)
	end

	--- Shop-Ausbau 08.12.2026: Reiter "Tränke & Boosts" – Glück, aktive Boosts mit Restzeit, Trank-Vorrat, Rebirth-Skips.
	local function renderLuckHeader()
		local box = headerBox("LuckInfo")
		local luckLabel = Kit.new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 26),
			Text = "",
			Font = Theme.font.bold,
			TextSize = Theme.textSize.large,
			TextColor3 = Theme.colors.luck,
			LayoutOrder = 1,
		}, box)
		Kit.label({
			parent = box,
			text = "Aktive Boosts",
			textSize = Theme.textSize.small,
			bold = true,
			color = Theme.colors.textDim,
			wrap = false,
			layoutOrder = 2,
		})
		local activeLabel = Kit.label({
			parent = box,
			text = "",
			textSize = Theme.textSize.small + 1,
			color = Theme.colors.text,
			layoutOrder = 3,
		})
		local cappedLabel = Kit.label({
			parent = box,
			text = BoostInfo.cappedText(),
			textSize = Theme.textSize.small,
			color = Theme.colors.warning,
			layoutOrder = 4,
		})
		cappedLabel.Visible = false
		local potionRow = Kit.new("Frame", {
			Name = "Potion",
			Size = UDim2.new(1, 0, 0, 34),
			LayoutOrder = 5,
		}, box)
		local buttonWidth = if compact then 170 else 200
		potionLabel = Kit.new("TextLabel", {
			Size = UDim2.new(1, -(buttonWidth + 10), 1, 0),
			Text = "",
			TextColor3 = Theme.colors.text,
			TextSize = Theme.textSize.small + 1,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, potionRow)
		potionButton = Kit.button({
			parent = potionRow,
			text = "Glückstrank benutzen",
			style = "success",
			width = buttonWidth,
			height = 30,
			position = UDim2.new(1, 0, 0.5, 0),
			anchor = Vector2.new(1, 0.5),
			textSize = Theme.textSize.small + 1,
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
		local skipsLabel = Kit.label({
			parent = box,
			text = "",
			textSize = Theme.textSize.small + 1,
			color = Theme.colors.currency,
			layoutOrder = 6,
		})
		skipsLabel.Visible = false

		table.insert(tickers, function()
			if box.Parent == nil then
				return
			end
			local luck = State.get("luck")
			local luckText = if type(luck) == "table" and luck.totalText
				then luck.totalText
				elseif type(luck) == "table" and luck.total ~= nil then Kit.fmt.luck(luck.total)
				else "–"
			luckLabel.Text = `Dein Glück: {luckText}`
			local boosts = BoostInfo.active()
			if #boosts == 0 then
				activeLabel.Text = "Gerade ist kein Boost aktiv."
				activeLabel.TextColor3 = Theme.colors.textDim
			else
				local lines = {}
				for _, boost in boosts do
					table.insert(lines, `• {boost.label} {boost.multiplierText} – noch {Kit.fmt.duration(boost.remaining)}`)
				end
				activeLabel.Text = table.concat(lines, "\n")
				activeLabel.TextColor3 = Theme.colors.text
			end
			cappedLabel.Visible = BoostInfo.capped()
			local status = State.get("monetization")
			local skips = if type(status) == "table" then tonumber(status.rebirthSkips) else nil
			skipsLabel.Visible = skips ~= nil
			if skips ~= nil then
				skipsLabel.Text = `Rebirth ohne Fossilien: {Kit.fmt.int(skips)} übrig`
			end
			updatePotion()
		end)
	end

	--- Shop-Ausbau 08.12.2026: Reiter "Server" – Server-Glück (Faktor, Restzeit), "Nach dem Einschlag", Meteor bereit in …
	local function renderServerHeader()
		local box = headerBox("ServerInfo")
		local serverLabel = Kit.new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 26),
			Text = "",
			Font = Theme.font.bold,
			TextSize = Theme.textSize.large,
			TextColor3 = Theme.colors.luck,
			TextTruncate = Enum.TextTruncate.AtEnd,
			LayoutOrder = 1,
		}, box)
		local tiersLabel = Kit.label({
			parent = box,
			text = "",
			textSize = Theme.textSize.small,
			color = Theme.colors.textDim,
			layoutOrder = 2,
		})
		tiersLabel.Visible = false
		local afterglowLabel = Kit.label({
			parent = box,
			text = "",
			textSize = Theme.textSize.small + 1,
			color = Theme.colors.luck,
			layoutOrder = 3,
		})
		afterglowLabel.Visible = false
		local youLabel = Kit.label({
			parent = box,
			text = "",
			textSize = Theme.textSize.small + 1,
			color = Theme.colors.text,
			layoutOrder = 4,
		})
		youLabel.Visible = false
		local meteorLabel = Kit.label({
			parent = box,
			text = "",
			textSize = Theme.textSize.small + 1,
			bold = true,
			color = Theme.colors.accent,
			layoutOrder = 5,
		})
		Kit.label({
			parent = box,
			text = BoostInfo.text("serverEndsNote"),
			textSize = Theme.textSize.small,
			color = Theme.colors.textDim,
			layoutOrder = 6,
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
			-- Server-Glück (höchste aktive Stufe)
			local serverLuck = if type(boosts.serverLuck) == "table" then boosts.serverLuck else {}
			local mult = tonumber(serverLuck.multiplier) or 1
			local left = Util.secondsUntil(tonumber(serverLuck.expiresAt))
			if mult > 1 and left > 0 then
				serverLabel.Text = `{BoostInfo.text("serverLuckLabel")} {BoostInfo.mult(mult)} für alle – noch {Kit.fmt.duration(left)}`
				serverLabel.TextColor3 = Theme.colors.luck
			else
				serverLabel.Text = `Gerade kein {BoostInfo.text("serverLuckLabel")} aktiv.`
				serverLabel.TextColor3 = Theme.colors.textDim
			end
			-- Weitere Stufen (z. B. ×2 läuft nach ×5 weiter)
			local tierLines = {}
			if type(serverLuck.tiers) == "table" then
				for _, tier in serverLuck.tiers do
					if type(tier) == "table" then
						local tierLeft = Util.secondsUntil(tonumber(tier.expiresAt))
						local tierMult = tonumber(tier.multiplier) or 1
						if tierLeft > 0 and tierMult > 1 and tierMult ~= mult then
							table.insert(tierLines, `{BoostInfo.mult(tierMult)} läuft noch {Kit.fmt.duration(tierLeft)}`)
						end
					end
				end
			end
			tiersLabel.Visible = #tierLines > 0
			tiersLabel.Text = table.concat(tierLines, " · ")
			-- Nach dem Einschlag
			local afterglow = if type(boosts.afterglow) == "table" then boosts.afterglow else {}
			local glowMult = tonumber(afterglow.multiplier) or 1
			local glowLeft = Util.secondsUntil(tonumber(afterglow.expiresAt))
			afterglowLabel.Visible = glowMult > 1 and glowLeft > 0
			if afterglowLabel.Visible then
				local text = `{BoostInfo.text("afterglowLabel")}: {BoostInfo.mult(glowMult)} – noch {Kit.fmt.duration(glowLeft)}`
				if afterglow.appliesToYou == false then
					text ..= " (gilt nicht für den Käufer)"
				end
				afterglowLabel.Text = text
			end
			-- Was für dich gilt
			local yourMult = tonumber(boosts.serverMultiplier) or 1
			local yourLeft = Util.secondsUntil(tonumber(boosts.serverExpiresAt))
			youLabel.Visible = yourMult > 1 and yourLeft > 0
			if youLabel.Visible then
				local source = if boosts.serverSource == "afterglow"
					then BoostInfo.text("afterglowLabel")
					else BoostInfo.text("serverLuckLabel")
				youLabel.Text = `Für dich gilt gerade: {BoostInfo.mult(yourMult)} ({source})`
			end
			-- Meteor
			local nuke = if type(boosts.nuke) == "table" then boosts.nuke else nil
			if nuke == nil then
				meteorLabel.Text = "Meteor-Nuke: Stand unbekannt."
				meteorLabel.TextColor3 = Theme.colors.textDim
			elseif type(nuke.active) == "table" then
				local endsIn = Util.secondsUntil(tonumber(nuke.active.endsAt))
				local buyer = if type(nuke.active.buyerName) == "string" then ` von {nuke.active.buyerName}` else ""
				meteorLabel.Text = if endsIn > 0
					then `Meteor{buyer} schlägt ein! Dinos wachen in {Kit.fmt.duration(endsIn)} wieder auf.`
					else `Meteor{buyer} ist eingeschlagen.`
				meteorLabel.TextColor3 = Theme.colors.danger
			else
				local readyIn = Util.secondsUntil(tonumber(nuke.readyAt))
				local text = if readyIn > 0 then `Nächster Meteor bereit in {Kit.fmt.duration(readyIn)}` else "Meteor bereit!"
				local queued = tonumber(nuke.queued) or 0
				if queued > 0 then
					text ..= ` · {Kit.fmt.int(queued)} in der Warteschlange`
				end
				meteorLabel.Text = text
				meteorLabel.TextColor3 = if readyIn > 0 then Theme.colors.textDim else Theme.colors.accent
			end
		end)
	end

	local function renderOfferTab(tabId)
		potionLabel = nil
		potionButton = nil
		if State.get("monetization") == nil then
			local label = Kit.label({
				parent = list,
				text = "Der Shop ist gerade nicht erreichbar. Bitte versuche es gleich noch einmal.",
				color = Theme.colors.textDim,
				align = "Center",
				layoutOrder = 1,
			})
			label.Size = UDim2.new(1, 0, 0, 60)
			label.AutomaticSize = Enum.AutomaticSize.None
			Kit.button({
				parent = list,
				text = "Neu laden",
				width = 160,
				layoutOrder = 2,
				onClick = function()
					task.spawn(State.refreshMonetization)
				end,
			})
			return
		end
		if tabId == "passes" then
			-- Begleiter-Plätze (früher eigener Reiter "slots")
			local companions = State.get("companions")
			local slots = companions and companions.slots or "?"
			Kit.label({
				parent = list,
				text = `Du hast {slots} Begleiter-Plätze. Es zählt die höchste gekaufte Stufe (nicht addiert).`,
				color = Theme.colors.textDim,
				layoutOrder = 0,
			})
		elseif tabId == "boosts" then
			renderLuckHeader()
		elseif tabId == "server" then
			renderServerHeader()
		elseif tabId == "currency" then
			local _, currencyName = State.getCurrency()
			Kit.label({
				parent = list,
				text = `Mit {currencyName} kaufst du Packs und fusionierst im DNA-Labor.`,
				color = Theme.colors.textDim,
				layoutOrder = 0,
			})
		end
		local offers = offersFor(tabId)
		if #offers == 0 then
			Kit.label({
				parent = list,
				text = "Hier gibt es noch keine Angebote.",
				color = Theme.colors.textDim,
				layoutOrder = 1,
			})
		end
		for index, offer in offers do
			offerRow(list, offer, index)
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
			renderPacks()
		else
			renderOfferTab(currentTab)
		end
		runTickers()
		if balanceLabel then
			local balance, currencyName = State.getCurrency()
			balanceLabel.Text = `{Kit.fmt.int(balance)} {currencyName}`
		end
	end

	---------------------------------------------------------------------------
	-- Aufbau
	---------------------------------------------------------------------------
	local content = win.content
	balanceLabel = Kit.new("TextLabel", {
		Name = "Balance",
		Size = UDim2.fromOffset(170, 36),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Right,
		Font = Theme.font.bold,
		TextColor3 = Theme.colors.currency,
		TextSize = Theme.textSize.body,
	}, win.headerRight)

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
		position = UDim2.fromOffset(0, Theme.sizes.tabHeight + 6),
		size = UDim2.new(1, 0, 1, -(Theme.sizes.tabHeight + 6)),
		gap = 8,
		pad = { r = 8 },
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
		elseif balanceLabel then
			local balance, currencyName = State.getCurrency()
			balanceLabel.Text = `{Kit.fmt.int(balance)} {currencyName}`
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
