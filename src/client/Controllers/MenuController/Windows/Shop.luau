--!nonstrict
--[[
	Windows/Shop.luau – Store und Robux-Käufe (Agent 28; Neubau Phase 2 Agent STORE, 09.12.2026).

	Neubau 10.12.2026 nach Vorlage des Spielers: links Reiter-Kacheln (Icon + Name, eigene Farbe), rechts ein Raster
	aus hohen Angebots-Karten (UIStyle/Screens/Store/Parts.offerCard: Bild auf leuchtendem Strahlen-Hintergrund in
	Stufen-Farbe, rotes "LIMITED TIME ONLY", Stufen-Schild, Name, grüner Robux-Knopf). ALLES kostet Robux.
	Reiter (Config/Monetization ui.tabs): Packs (Starter/Advanced/Premium), Limited (Spezial-Eier), Eier (Fossil-Eier),
	Boosts (Tränke, Max-Glück, Server-Glück, Meteor, Rebirth-Skip), Knochen (Fossilien), Münzen, Pässe (Gamepässe).
	Im Reiter Boosts steht oben "Trinken", wenn Glückstränke im Vorrat sind. Der Kontostand unten links im HUD bleibt
	sichtbar (Tafel nicht bildschirmfüllend).

	Robux-Kauf mit EINEM Klick (MenuController/Purchase.luau, Chancen still geholt); die Chancen bleiben über den
	"%"-Knopf der Karte erreichbar. Eier gegen Münzen/Fossilien kauft man an den Eiern in der Welt:
	{ tab = "packs", egg = … } öffnet nur das Ei-Fenster (MenuController/EggShop.openEgg), die Store-Tafel bleibt zu.

	Zustände je Angebot: Im Besitz (auch Starter Pack nach dem Kauf), "Wird bestätigt …" (`pending`), Nicht verfügbar
	(`available = false`), gesperrt mit `blockedText` und Countdown bis `availableAt` (Meteor-Abklingzeit).

	Sicherheit: Der Client meldet nie "gekauft". `Monetization.RequestPurchase(key)` bittet den Server, das
	Roblox-Kauffenster zu öffnen; Gutschriften kommen nur über ProcessReceipt (docs/systeme/Monetization.md).

	Remotes: Monetization.GetStatus/StatusChanged/RequestPurchase/GetOddsForPurchase/UsePotion/PurchaseResult,
	         Monetization.GetBoosts/Boosts (über State "boosts"), Draw.GetPacks/GetOdds/BuyPack/AutoOpenState (EggShop).
	Öffnen: ctx.open("Shop", { tab = "bundles" | "limited" | "eggs" | "boosts" | "currency" | "coins" | "passes" })
	        Kürzel aus ui.tabAliases ("slots", "luck", "server", "starter", "eier"). { tab = "packs", egg = "Jura_5" }
	        (Ei-Prompt) öffnet nur das Ei-Fenster; "packs" ohne egg/age öffnet den Reiter Eier.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

--- Config/Monetization (Reiter, Texte, Sounds, Angebote). Fehlt sie: Standardwerte unten.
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

local Client = script.Parent.Parent.Parent.Parent
local UIStyle = Client:WaitForChild("UIStyle")
local UI = require(UIStyle:WaitForChild("Kit") :: ModuleScript)
local Parts = require(UIStyle:WaitForChild("Screens"):WaitForChild("Store"):WaitForChild("Parts") :: ModuleScript)
local Style = UI.Theme

local SETTINGS = {
	--- Tafelgrösse (virtuelle Pixel, Höchstwerte; Kit.panel passt sie dem Bildschirm an). Klein genug, dass der
	--- Kontostand unten links im HUD frei bleibt.
	windowWidth = 780,
	windowHeight = 500,
	--- Abstand Reiter-Spalte -> Raster, Abstand der Karten
	columnGap = 12,
	cardGap = 12,
	headerHeight = 40,
	headerHeightCompact = 32,
	--- Wie oft Restzeiten aktualisiert werden (Sekunden).
	tickSeconds = 1,
	--- Sound beim Öffnen (Config/Monetization.sounds.shopOpen, sonst dieser Platz).
	shopOpenSound = "shopOpen",
	--- Reihenfolge für Angebote ohne `order`.
	defaultOrder = 1000,
	--- Text, wenn Config/Monetization ui.limitedText fehlt.
	limitedText = "LIMITED TIME ONLY",
}

local EGG_TAB = "packs"
local DEFAULT_TABS = {
	{ id = "bundles", text = "Packs", icon = "chestGold", color = "social" },
	{ id = "limited", text = "Limited", icon = "limitedStar", color = "progress" },
	{ id = "eggs", text = "Eier", icon = "eggRare", color = "amber" },
	{ id = "boosts", text = "Boosts", icon = "luckPotion", color = "collect" },
	{ id = "currency", text = "Knochen", icon = "currency", color = "economy" },
	{ id = "coins", text = "Münzen", icon = "coinStack", color = "green" },
	{ id = "passes", text = "Pässe", icon = "premiumPass", color = "yellow" },
}
local DEFAULT_ALIASES = { slots = "passes", luck = "boosts", server = "boosts", starter = "bundles", eier = "eggs" }

local uiConfig = if type(Monetization.ui) == "table" then Monetization.ui else {}
local soundConfig = if type(Monetization.sounds) == "table" then Monetization.sounds else {}
local TABS = if type(uiConfig.tabs) == "table" and #uiConfig.tabs > 0 and uiConfig.tabs[1].icon ~= nil then uiConfig.tabs else DEFAULT_TABS
local TAB_BY_ID = {}
for _, t in TABS do
	TAB_BY_ID[t.id] = t
end
local TAB_ALIASES = if type(uiConfig.tabAliases) == "table" then uiConfig.tabAliases else DEFAULT_ALIASES
local LIMITED_TEXT = if type(uiConfig.limitedText) == "string" then uiConfig.limitedText else SETTINGS.limitedText

--- Theme-Paar einer Reiter-Farbe (Familie oder Knopf-Farbe).
local function pairOf(name: string?): any
	if name == nil then
		return Style.buttons.info
	end
	return Style.families[name] or Style.buttons[name] or Style.buttons.info
end

--- Kartenfarbe nach Preis (Config ui.tierByPrice), wenn das Angebot keine `tier` hat.
local function tierByPrice(price: number?): string
	local p = tonumber(price) or 0
	for _, step in (if type(uiConfig.tierByPrice) == "table" then uiConfig.tierByPrice else {}) do
		if p <= (tonumber(step.maxRobux) or math.huge) then
			return step.tier
		end
	end
	if p < 80 then
		return "Common"
	elseif p < 200 then
		return "Rare"
	elseif p < 500 then
		return "Epic"
	elseif p < 1500 then
		return "Legendary"
	end
	return "Mythic"
end

return function(ctx)
	local Kit = ctx.Kit -- alter Kit: nur Formatierung (Kit.fmt) und Meldungen (Kit.toast, DisplayOrder 100)
	local State = ctx.State
	local Remotes = ctx.Remotes
	local Util = ctx.Util

	local BoostInfo = require(script.Parent.Parent:WaitForChild("BoostInfo") :: ModuleScript)
	local EggShop = require(script.Parent.Parent:WaitForChild("EggShop") :: ModuleScript)

	local Purchase = ctx.purchase
	local currentTab: string = TABS[1].id
	local tickers = {}
	local refreshQueued = false
	local tickToken = 0
	local eggShop = nil
	local handle = {}

	---------------------------------------------------------------------------
	-- Tafel: Reiter links, Kopfzeile und Karten-Raster rechts
	---------------------------------------------------------------------------
	local panel
	panel = UI.panel({
		name = "Store",
		title = "Store",
		icon = "shop",
		family = Style.menuFamily.Store or "economy",
		size = Vector2.new(SETTINGS.windowWidth, SETTINGS.windowHeight),
		onClose = function()
			tickToken += 1
			if eggShop then
				eggShop.closeDialog()
			end
		end,
	})
	local body = panel.body

	local column: ScrollingFrame = UI.new("ScrollingFrame", {
		Name = "Tabs",
		BackgroundTransparency = 1,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 0,
		ZIndex = 3,
		list = { dir = "V", gap = 2, ha = "Center" },
		pad = { l = 2, r = 2, t = 4, b = 4 },
	}, body)

	local right: Frame = UI.new("Frame", {
		Name = "Right",
		BackgroundColor3 = Style.colors.field,
		BackgroundTransparency = 0.25,
		ZIndex = 2,
		corner = Style.corner.field,
		stroke = { color = Style.colors.fieldStroke, thickness = Style.stroke.field },
	}, body)

	local header: Frame = UI.new("Frame", {
		Name = "Header",
		Position = UDim2.fromOffset(10, 6),
		ZIndex = 3,
		list = { dir = "H", gap = 8, va = "Center" },
	}, right)
	local headerIcon: GuiObject? = nil
	local headerTitle: TextLabel = UI.text({
		Name = "Title",
		text = "",
		font = "title",
		size = 24,
		align = "Left",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 2,
		ZIndex = 4,
	}, header)
	local headerLimited: TextLabel = UI.text({
		Name = "Limited",
		text = LIMITED_TEXT,
		font = "title",
		size = 16,
		color = Parts.SETTINGS.limitedColor,
		align = "Left",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 3,
		ZIndex = 4,
		textStroke = false,
	}, header)
	UI.new("UIStroke", { Color = Style.colors.white, Thickness = 2, LineJoinMode = Enum.LineJoinMode.Round }, headerLimited)
	-- Trank-Vorrat (nur im Reiter Boosts, nur mit Vorrat): rechts in der Kopfzeile
	local drinkHolder: Frame = UI.new("Frame", {
		Name = "Drink",
		AnchorPoint = Vector2.new(1, 0),
		ZIndex = 4,
		Visible = false,
		list = { dir = "H", gap = 6, va = "Center", ha = "Right" },
	}, right)
	local stockPill = Parts.pill({ parent = drinkHolder, name = "Stock", icon = "potion", text = "–", layoutOrder = 1, height = 30 })
	local drink = UI.button({
		name = "DrinkButton",
		text = "Trinken",
		color = "confirm",
		size = Vector2.new(110, 34),
		parent = drinkHolder,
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
	drink.button.LayoutOrder = 2

	local gridFrame: ScrollingFrame = UI.new("ScrollingFrame", {
		Name = "Offers",
		BackgroundTransparency = 1,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = Style.colors.fieldStroke,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		ZIndex = 3,
		pad = { l = 6, r = 6, t = 10, b = 12 },
	}, right)
	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gridLayout.Parent = gridFrame

	local tabButtons = {}

	local function cardSize(): Vector2
		local c = UI.isCompact()
		local set = Parts.SETTINGS
		return Vector2.new(if c then set.cardWidthCompact else set.cardWidth, if c then set.cardHeightCompact else set.cardHeight)
	end

	local function layout()
		local c = UI.isCompact()
		local set = Parts.SETTINGS
		local colW = if c then set.tabWidthCompact else set.tabWidth
		local headH = if c then SETTINGS.headerHeightCompact else SETTINGS.headerHeight
		column.Position = UDim2.fromOffset(0, 0)
		column.Size = UDim2.new(0, colW + 8, 1, 0)
		right.Position = UDim2.fromOffset(colW + 8 + SETTINGS.columnGap, 0)
		right.Size = UDim2.new(1, -(colW + 8 + SETTINGS.columnGap), 1, 0)
		header.Size = UDim2.new(1, -20, 0, headH)
		headerTitle.TextSize = if c then 19 else 24
		drinkHolder.Position = UDim2.new(1, -10, 0, 6)
		drinkHolder.Size = UDim2.new(0, 260, 0, headH)
		gridFrame.Position = UDim2.fromOffset(0, headH + 8)
		gridFrame.Size = UDim2.new(1, 0, 1, -(headH + 8))
		local size = cardSize()
		gridLayout.CellSize = UDim2.fromOffset(size.X, size.Y)
		gridLayout.CellPadding = UDim2.fromOffset(SETTINGS.cardGap, SETTINGS.cardGap)
	end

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
	-- Angebote
	---------------------------------------------------------------------------
	local function configDef(offer)
		if offer.kind == "gamepass" then
			return if type(Monetization.gamepassByKey) == "table" then Monetization.gamepassByKey[offer.key] else nil
		end
		return if type(Monetization.productByKey) == "table" then Monetization.productByKey[offer.key] else nil
	end

	local function priceOf(offer): number?
		local price = tonumber(offer.priceRobux)
		if price == nil then
			local def = configDef(offer)
			price = if def then tonumber(def.priceRobux) else nil
		end
		return price
	end

	--- (gesperrt, Text, availableAt?). Liegt availableAt in der Vergangenheit, ist es wieder frei.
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

	local function collectOffers()
		local status = State.get("monetization")
		local result = {}
		if status == nil then
			return result
		end
		for _, pass in status.gamepasses or {} do
			if type(pass) == "table" and pass.key ~= nil then
				local offer = table.clone(pass)
				offer.kind = "gamepass"
				table.insert(result, offer)
			end
		end
		for _, product in status.products or {} do
			if type(product) == "table" and product.key ~= nil then
				local offer = table.clone(product)
				offer.kind = "product"
				table.insert(result, offer)
			end
		end
		return result
	end

	--- Reiter eines Angebots: `tab` vom Server/aus der Config (mit Kürzeln), Gamepässe ohne Reiter -> Pässe.
	local function tabOf(offer): string?
		local tab = offer.tab
		if type(tab) ~= "string" then
			local def = configDef(offer)
			tab = if def and type(def.tab) == "string" then def.tab else nil
		end
		if type(tab) == "string" then
			tab = TAB_ALIASES[tab] or tab
			return if TAB_BY_ID[tab] then tab else nil
		end
		if offer.kind == "gamepass" then
			return "passes"
		end
		return nil
	end

	local function orderOf(offer): number
		local order = tonumber(offer.order)
		if order == nil then
			local def = configDef(offer)
			order = if def then tonumber(def.order) else nil
		end
		return order or SETTINGS.defaultOrder
	end

	--- Bild der Karte: `icon` vom Server/aus der Config, sonst nach dem Schlüssel geraten.
	local function iconOf(offer): string
		local def = configDef(offer)
		if type(offer.icon) == "string" and offer.icon ~= "" then
			return offer.icon
		elseif def and type(def.icon) == "string" and def.icon ~= "" then
			return def.icon
		end
		local key = string.lower(tostring(offer.key))
		local function has(word: string): boolean
			return string.find(key, word, 1, true) ~= nil
		end
		if has("rebirth") then
			return "rebirth"
		elseif has("fossil") then
			return "currency"
		elseif has("potion10") then
			return "luckBoost"
		elseif has("potion") then
			return "luckPotion"
		elseif has("maxluck") then
			return "star"
		elseif has("serverluck") then
			return "boost"
		elseif has("meteor") or has("nuke") then
			return "meteor"
		elseif has("luck") then
			return "luck"
		elseif has("companion") then
			return "slots"
		elseif has("inventory") then
			return "inventory"
		elseif has("vip") then
			return "crown"
		elseif has("open") then
			return "eggHatch"
		elseif has("xp") then
			return "xp"
		elseif has("playtime") then
			return "timer"
		elseif has("season") then
			return "season"
		end
		return "gift"
	end

	--- Kleines Schild oben rechts ("×3", "+25K", "30 Min.") und Kurztext der Karte.
	local function badgeAndText(offer): (string?, string)
		local contents = if type(offer.contents) == "table" then offer.contents else nil
		local description = if type(offer.description) == "string" then offer.description else ""
		if offer.grantKind == "coins" and contents and tonumber(contents.coins) then
			local amount = tonumber(contents.coins) :: number
			return "+" .. Style.abbreviate(amount), `{Kit.fmt.int(amount)} Münzen (wächst mit deinem Zeitalter).`
		elseif offer.grantKind == "eggs" and contents then
			local count = tonumber(contents.eggs) or 1
			local name = contents.eggName or "Ei"
			return `×{count}`, `{count}× {name}. Öffnet sich nach dem Kauf von selbst.`
		elseif offer.grantKind == "bundle" and contents then
			local parts = {}
			if (tonumber(contents.coins) or 0) > 0 then
				table.insert(parts, `{Style.abbreviate(tonumber(contents.coins) :: number)} Münzen`)
			end
			if (tonumber(contents.fossils) or 0) > 0 then
				table.insert(parts, `{Kit.fmt.int(tonumber(contents.fossils) :: number)} Fossilien`)
			end
			if tonumber(contents.potionMultiplier) then
				table.insert(parts, `Trank {BoostInfo.mult(tonumber(contents.potionMultiplier) :: number)}`)
			end
			if tonumber(contents.maxLuckSeconds) then
				table.insert(parts, "Max-Glück")
			end
			if tonumber(contents.eggs) then
				table.insert(parts, `{contents.eggs}× {contents.eggName or "Ei"}`)
			end
			local text = table.concat(parts, " + ")
			if offer.oncePerPlayer then
				text ..= ". Nur einmal!"
			end
			return nil, if text ~= "" then text else description
		elseif offer.currencyAmount then
			return "+" .. Style.abbreviate(tonumber(offer.currencyAmount) or 0), description
		elseif tonumber(offer.seconds) then
			return Kit.fmt.longDuration(tonumber(offer.seconds)), description
		end
		local slots = string.match(string.lower(tostring(offer.key)), "slots(%d+)$")
		if slots then
			return "+" .. slots, description
		end
		return nil, description
	end

	local function offerCard(offer, order: number)
		local price = priceOf(offer)
		local def = configDef(offer)
		local tier = offer.tier or (def and def.tier) or tierByPrice(price)
		if offer.grantKind == "meteorNuke" then
			tier = "Mythic"
		end
		local badge, text = badgeAndText(offer)
		local card = Parts.offerCard({
			parent = gridFrame,
			name = "Offer_" .. tostring(offer.key),
			layoutOrder = order,
			tier = tier,
			icon = iconOf(offer),
			badge = badge,
			title = offer.displayName or tostring(offer.key),
			subtitle = text,
			limitedText = LIMITED_TEXT,
			price = price,
			onBuy = function()
				Purchase.buy(offer)
			end,
			onInfo = if offer.showsOdds
				then function()
					Purchase.showOnly(offer)
				end
				else nil,
		})
		local owned = offer.owned == true
		local freeUnlocked = not owned and offer.key == "AutoOpen" and autoOpenUnlocked()
		local blocked, blockedText, blockedAt = blockedInfo(offer)
		if owned then
			card.setState("owned")
			if offer.oncePerPlayer then
				card.setSubtitle((type(Monetization.texts) == "table" and Monetization.texts.oncePerPlayer) or text)
			end
		elseif freeUnlocked then
			card.setState("free", "Frei")
			card.setSubtitle("Auto Open hast du schon über die Spielzeit freigeschaltet.")
		elseif offer.pending == true then
			card.setState("pending", "Prüfe …")
			card.setSubtitle(BoostInfo.text("pendingConfirmation", { name = offer.displayName or offer.key }))
		elseif offer.available == false then
			-- Noch ohne Produkt-ID (Creator Hub): Preis grau zeigen, Kauf geht noch nicht
			card.setState("off", Parts.robux(price))
		elseif blocked then
			card.setState(if blockedAt then "timer" else "locked", if blockedAt
				then `⏱ {Kit.fmt.duration(Util.secondsUntil(blockedAt))}`
				else "🔒")
			card.setSubtitle(blockedText or "")
			if blockedAt then
				local done = false
				table.insert(tickers, function()
					if done or card.frame.Parent == nil then
						return
					end
					local still, nowText, at = blockedInfo(offer)
					if still then
						card.setSubtitle(nowText or "")
						card.setState(if at then "timer" else "locked", if at then `⏱ {Kit.fmt.duration(Util.secondsUntil(at))}` else "🔒")
					else
						done = true
						card.setSubtitle(text)
						card.setState("buy")
						queueRefresh()
					end
				end)
			end
		end
		return card
	end

	local function message(text: string, onRetry)
		local holder: Frame = UI.new("Frame", { Name = "Message", LayoutOrder = 1, ZIndex = 3 }, gridFrame)
		UI.text({
			Name = "Text",
			text = text,
			size = Style.textSize.body + 1,
			color = Style.colors.textDim,
			Size = UDim2.new(1, -8, 0.6, 0),
			TextWrapped = true,
			ZIndex = 4,
		}, holder)
		if onRetry then
			UI.button({
				text = "Neu laden",
				color = "info",
				size = Vector2.new(150, 40),
				anchor = Vector2.new(0.5, 1),
				position = UDim2.new(0.5, 0, 1, -4),
				parent = holder,
				onClick = onRetry,
			})
		end
	end

	local function paintHeader()
		local tab = TAB_BY_ID[currentTab]
		headerTitle.Text = if tab then tab.text else ""
		if headerIcon then
			headerIcon:Destroy()
			headerIcon = nil
		end
		if tab and tab.icon then
			headerIcon = UI.icon(tab.icon, if UI.isCompact() then 28 else 34, header, { LayoutOrder = 1, ZIndex = 4 })
		end
		for id, t in tabButtons do
			t.setSelected(id == currentTab)
		end
		-- Trank-Vorrat nur im Reiter Boosts
		table.insert(tickers, function()
			local status = State.get("monetization")
			local stock = if type(status) == "table" and type(status.luckPotion) == "table" then tonumber(status.luckPotion.stock) else nil
			drinkHolder.Visible = currentTab == "boosts" and stock ~= nil and stock > 0
			stockPill.setText(if stock then `{Kit.fmt.int(stock)} im Vorrat` else "–")
		end)
	end

	local function renderOffers()
		if State.get("monetization") == nil then
			message("Der Store ist gerade nicht erreichbar. Versuch es gleich noch einmal.", function()
				task.spawn(State.refreshMonetization)
			end)
			return
		end
		local offers = {}
		for _, offer in collectOffers() do
			if tabOf(offer) == currentTab then
				table.insert(offers, offer)
			end
		end
		table.sort(offers, function(a, b)
			local oa, ob = orderOf(a), orderOf(b)
			if oa ~= ob then
				return oa < ob
			end
			if a.kind ~= b.kind then
				return a.kind == "gamepass"
			end
			return tostring(a.key) < tostring(b.key)
		end)
		if #offers == 0 then
			message("Hier gibt es gerade keine Angebote.")
			return
		end
		for i, offer in offers do
			offerCard(offer, i)
		end
	end

	--- Inhalt neu bauen. keepScroll: Scroll-Stelle behalten (neuer Status).
	function handle.render(keepScroll: boolean?)
		local scroll = if keepScroll then gridFrame.CanvasPosition else nil
		for _, child in gridFrame:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		table.clear(tickers)
		paintHeader()
		renderOffers()
		runTickers()
		if scroll then
			task.defer(function()
				gridFrame.CanvasPosition = scroll
			end)
		else
			gridFrame.CanvasPosition = Vector2.zero
		end
	end

	local function selectTab(id: string)
		if TAB_BY_ID[id] == nil then
			return
		end
		currentTab = id
		if panel.isOpen() then
			handle.render(false)
		end
	end

	-- Reiter-Kacheln
	for i, tab in TABS do
		tabButtons[tab.id] = Parts.categoryTab({
			parent = column,
			name = "Tab_" .. tab.id,
			text = tab.text,
			icon = tab.icon,
			color = pairOf(tab.color),
			layoutOrder = i,
			onClick = function()
				selectTab(tab.id)
			end,
		})
	end

	-- Eier-Liste gibt es im Store nicht mehr; EggShop liefert nur noch das Ei-Fenster (openEgg)
	eggShop = EggShop.new(ctx, {
		isShown = function()
			return false
		end,
		rerender = function() end,
	})

	-- Neu aufbauen nur, wenn sich die Tafelgrösse ändert (Panel meldet sich auch bei jedem Öffnen)
	local lastSize = panel.size()
	panel.onResize(function(size)
		if size == lastSize then
			return
		end
		lastSize = size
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
	-- Kontostand ändert sich: Kauf-Knöpfe im offenen Ei-Fenster nachführen
	State.on("inventory", function()
		eggShop.paint()
	end)
	State.on("coins", function()
		eggShop.paint()
	end)
	State.on("boosts", function()
		if panel.isOpen() then
			runTickers()
		end
	end)
	State.on("companions", function()
		if panel.isOpen() then
			handle.render(true)
		end
	end)

	handle.open = function(args)
		local tab = if args and type(args.tab) == "string" then args.tab else nil
		if tab == EGG_TAB then
			-- Ei-Prompt: nur das Ei-Fenster, ohne Store-Tafel
			if (args.egg ~= nil or args.age ~= nil) and eggShop.openEgg(args.egg, args.age) then
				return
			end
			tab = "eggs"
		end
		if tab ~= nil and TAB_ALIASES[tab] ~= nil then
			tab = TAB_ALIASES[tab]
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
			State.refreshInventory()
			State.refreshCompanions()
			if State.refreshBoosts then
				State.refreshBoosts()
			end
		end)
		if not wasOpen then
			local soundKey = if type(soundConfig.shopOpen) == "string" then soundConfig.shopOpen else SETTINGS.shopOpenSound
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
		return panel.isOpen()
	end
	return handle
end
