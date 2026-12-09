--!nonstrict
--[[
	Windows/Shop.luau – Store und Robux-Käufe (Agent 28; Neubau Phase 2 Agent STORE, 09.12.2026).

	Neubau Phase 2 (Neubau-Prompt Abschnitt "3. Store", Referenz 03_Store): Tafel im neuen Stil (UIStyle/Kit,
	Familie "economy" = Bernstein-Kopf, Korb-Icon schräg über dem Rand, roter X). Links zwei Reiter (Angebote, Eier) und
	der Kontostand (Glück, Münzen, Fossilien). Rechts eine Scroll-Liste mit breiten farbigen Bannern (Bilder links,
	Titel und Wirkung in der Mitte, grüner Kauf-Knopf mit Robux-Preis rechts, runder "%"-Knopf für die Chancen;
	UIStyle/Screens/Store/Parts.banner). Reihenfolge von oben nach dem Prompt:
	  1. Starter-Pack (Regenbogen, Schild "OP-WERT!") – nur wenn der Server ein Angebot "Starter…" schickt
	  2. Server-Glück ("Glück für alle im Server ×1 → ×2") und Meteor-Nuke, darüber Server-Glück und Meteor-Stand
	  3. Glückstränke und Boosts, darüber Glück, aktive Boosts, Trank-Vorrat ("Trinken") und Rebirth-Skips
	  4. Zweitwährung (Fossilien-Pakete)
	  5. alle Gamepässe (im Besitz: "Besitzt du"; Auto Open aus der Spielzeit: "Freigeschaltet")
	  6. Saison-Pass Premium
	Robux-Kauf mit EINEM Klick (MenuController/Purchase.luau, Chancen still geholt); die Chancen bleiben über den
	"%"-Knopf erreichbar. Reiter "Eier": MenuController/EggShop.luau (28 Eier, 4 Zeitalter × 7, Münzen/Fossilien).

	Zustände je Angebot (wie Shop-Ausbau 08.12.2026): Im Besitz, "Wird bestätigt …" (`pending`), Nicht verfügbar
	(`available = false`), gesperrt mit `blockedText` und Countdown bis `availableAt` (Meteor-Abklingzeit).

	Sicherheit: Der Client meldet nie "gekauft". `Monetization.RequestPurchase(key)` bittet den Server, das
	Roblox-Kauffenster zu öffnen; Gutschriften kommen nur über ProcessReceipt (docs/systeme/Monetization.md).

	Remotes: Monetization.GetStatus/StatusChanged/RequestPurchase/GetOddsForPurchase/UsePotion/PurchaseResult,
	         Monetization.GetBoosts/Boosts (über State "boosts"), Draw.GetPacks/GetOdds/BuyPack/AutoOpenState (EggShop).
	Öffnen (unverändert): ctx.open("Shop", { tab = "passes" | "boosts" | "currency" | "server" | "packs" })
	        "slots", "luck" (ui.tabAliases), "eggs", "eier" sind Kürzel. "passes"/"boosts"/"currency"/"server"/"seasonPass"
	        öffnen den Reiter "Angebote" und scrollen zum Abschnitt. { tab = "packs", age = "Jura" } bzw.
	        { tab = "packs", egg = "Jura_5" } (Ei-Prompt, DrawUIController.open) öffnet das Zeitalter bzw. das Ei-Fenster.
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
	--- Tafelgrösse (virtuelle Pixel, Höchstwerte; Kit.panel passt sie dem Bildschirm an).
	windowWidth = 1040,
	windowHeight = 660,
	--- linke Spalte (Reiter + Kontostand)
	columnWidth = 180,
	columnWidthCompact = 140,
	columnGap = 10,
	--- Angebots-Prefixe (Ersatz-Regeln, falls ein Angebot kein `tab` hat)
	slotPassPrefix = "CompanionSlots",
	fossilProductPrefix = "Fossils",
	potionProductPrefix = "LuckPotion",
	starterPrefix = "Starter",
	--- Wie oft Restzeiten aktualisiert werden (Sekunden).
	tickSeconds = 1,
	--- Sound beim Öffnen (Config/Monetization.sounds.shopOpen, sonst dieser Platz).
	shopOpenSound = "shopOpen",
	--- Reihenfolge für Angebote ohne `order`.
	defaultOrder = 1000,
	--- Aktive Boosts als Pillen im Glück-Feld.
	boostPills = 4,
}

--- Abschnitte des Reiters "Angebote" in der Reihenfolge des Prompts (Reiter-IDs aus Config/Monetization `ui.tabs`).
--- color: Theme-Paar des Banners (nur Theme-Farben), icon: Config/UiIcons-Name.
local SECTIONS = {
	{ id = "starter", title = "Starter-Pack", icon = "gift" },
	{ id = "server", title = "Server-Glück", icon = "boost", color = "info" },
	{ id = "boosts", title = "Glück & Boosts", icon = "luck", color = "robux" },
	{ id = "currency", title = "Fossilien", icon = "currency", color = "amber" },
	{ id = "passes", title = "Gamepässe", icon = "pass", color = "progress" },
	{ id = "seasonPass", title = "Saison-Pass", icon = "season", color = "amber" },
}
local SECTION_BY_ID = {}
for _, s in SECTIONS do
	SECTION_BY_ID[s.id] = s
end

local OFFERS_TAB = "offers"
local EGG_TAB = "packs"
local TAB_ITEMS = {
	{ id = OFFERS_TAB, text = "Angebote", icon = "shop", color = "amber" },
	{ id = EGG_TAB, text = "Eier", icon = "🥚", color = "confirm" },
}
local DEFAULT_ALIASES = { slots = "passes", luck = "boosts" }
local EXTRA_ALIASES = { eggs = EGG_TAB, eier = EGG_TAB }

local uiConfig = if type(Monetization.ui) == "table" then Monetization.ui else {}
local soundConfig = if type(Monetization.sounds) == "table" then Monetization.sounds else {}
local TAB_ALIASES = table.clone(if type(uiConfig.tabAliases) == "table" then uiConfig.tabAliases else DEFAULT_ALIASES)
for alias, target in EXTRA_ALIASES do
	if TAB_ALIASES[alias] == nil then
		TAB_ALIASES[alias] = target
	end
end

--- Theme-Paar eines Abschnitts (Knopf-Farben oder Kopfleisten-Familien).
local function pairOf(name: string?): any
	if name == nil then
		return Style.buttons.info
	end
	return Style.buttons[name] or Style.families[name] or Style.buttons.info
end

return function(ctx)
	local Kit = ctx.Kit -- alter Kit: nur Formatierung (Kit.fmt) und Meldungen (Kit.toast, DisplayOrder 100)
	local State = ctx.State
	local Remotes = ctx.Remotes
	local Util = ctx.Util

	local BoostInfo = require(script.Parent.Parent:WaitForChild("BoostInfo") :: ModuleScript)
	local EggShop = require(script.Parent.Parent:WaitForChild("EggShop") :: ModuleScript)

	local Purchase = ctx.purchase
	local currentTab = OFFERS_TAB
	local jumpTo: string? = nil
	local tickers = {}
	local refreshQueued = false
	local tickToken = 0
	local eggShop = nil
	local handle = {}

	---------------------------------------------------------------------------
	-- Tafel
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
	local column: Frame = UI.new("Frame", { Name = "Column", ZIndex = 4 }, body)
	local startCompact = UI.isCompact()
	local tabs = UI.tabs({
		parent = column,
		items = TAB_ITEMS,
		vertical = true,
		size = Vector2.new(
			if startCompact then SETTINGS.columnWidthCompact else SETTINGS.columnWidth,
			if startCompact then Style.sizes.buttonHeightSmall else Style.sizes.tabHeight
		),
		selected = currentTab,
		onSelect = function(id)
			if currentTab ~= id then
				currentTab = id
				handle.render(false)
			end
		end,
	})
	-- Kit.tabs (senkrecht) ist 12 px breiter als die Reiter und rechtsbündig: so endet der Rahmen an der Spalte
	tabs.frame.Position = UDim2.fromOffset(-12, 0)
	local wallet: Frame = UI.new("Frame", {
		Name = "Wallet",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = 4,
		list = { dir = "V", gap = 6, ha = "Center", va = "Bottom" },
	}, column)
	local luckPill, coinsPill, fossilsPill
	local list: ScrollingFrame = UI.scrollList({ parent = body, gap = 12, pad = { l = 4, r = 10, t = 14, b = 14 }, zIndex = 4 })

	local function listWidth(): number
		local size = panel.size()
		local compact = panel.compact()
		local pad = if compact then Style.spacing.s else Style.spacing.m
		local bodyW = size.X - 2 * pad - 4
		local colW = if compact then SETTINGS.columnWidthCompact else SETTINGS.columnWidth
		return bodyW - colW - SETTINGS.columnGap - 14
	end

	local function layout()
		local compact = panel.compact()
		local colW = if compact then SETTINGS.columnWidthCompact else SETTINGS.columnWidth
		column.Size = UDim2.new(0, colW, 1, 0)
		list.Position = UDim2.fromOffset(colW + SETTINGS.columnGap, 0)
		list.Size = UDim2.new(1, -(colW + SETTINGS.columnGap), 1, 0)
		UI.clear(wallet)
		local pillW = colW - 8
		luckPill = Parts.pill({ parent = wallet, name = "Luck", icon = "luck", text = "–", width = pillW, layoutOrder = 1 })
		coinsPill = Parts.pill({ parent = wallet, name = "Coins", icon = "coins", text = "0", width = pillW, layoutOrder = 2 })
		fossilsPill = Parts.pill({ parent = wallet, name = "Fossils", icon = "currency", text = "0", width = pillW, layoutOrder = 3 })
	end

	local function updateBalance()
		if coinsPill then
			coinsPill.setText(Style.abbreviate((State.getCoins())))
		end
		if fossilsPill then
			fossilsPill.setText(Style.abbreviate((State.getCurrency())))
		end
		if luckPill then
			local luck = State.get("luck")
			local text = if type(luck) == "table" and type(luck.totalText) == "string"
				then luck.totalText
				elseif type(luck) == "table" and luck.total ~= nil then Kit.fmt.luck(luck.total)
				else "–"
			luckPill.setText(text)
		end
	end

	local function runTickers()
		for _, fn in tickers do
			local ok, err = pcall(fn)
			if not ok then
				warn(`[Shop] Anzeige: {err}`)
			end
		end
		updateBalance()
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

	--- Abschnitt eines Angebots: Starter zuerst, dann `tab` vom Server/aus der Config, sonst alte Regeln.
	local function sectionOf(offer): string?
		local key = tostring(offer.key)
		if string.sub(key, 1, #SETTINGS.starterPrefix) == SETTINGS.starterPrefix then
			return "starter"
		end
		local tab = offer.tab
		if type(tab) ~= "string" then
			local def = configDef(offer)
			tab = if def and type(def.tab) == "string" then def.tab else nil
		end
		if type(tab) == "string" then
			tab = TAB_ALIASES[tab] or tab
			return if SECTION_BY_ID[tab] then tab else nil
		end
		if offer.kind == "gamepass" then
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

	local function orderOf(offer): number
		local order = tonumber(offer.order)
		if order == nil then
			local def = configDef(offer)
			order = if def then tonumber(def.order) else nil
		end
		return order or SETTINGS.defaultOrder
	end

	--- Bild links (Config/UiIcons-Name oder Emoji) und Zahl darunter. Mehrere Bilder ("+" dazwischen, z. B. Starter-Pack):
	--- Feld `items = { { icon, amount } }` im Angebot vom Server oder in Config/Monetization.
	local function itemsOf(offer, sectionId: string)
		local key = string.lower(tostring(offer.key))
		local def = configDef(offer)
		local listed = if type(offer.items) == "table" then offer.items elseif def and type(def.items) == "table" then def.items else nil
		if listed and #listed > 0 then
			local section = SECTION_BY_ID[sectionId]
			local boxColor = pairOf(section and section.color).top
			local out = {}
			for _, entry in listed do
				if type(entry) == "table" then
					table.insert(out, {
						icon = if type(entry.icon) == "string" then entry.icon else "gift",
						amount = if type(entry.amount) == "string" then entry.amount else nil,
						boxColor = boxColor,
					})
				end
			end
			if #out > 0 then
				return out
			end
		end
		local icon = if type(offer.icon) == "string" and offer.icon ~= ""
			then offer.icon
			elseif def and type(def.icon) == "string" and def.icon ~= "" then def.icon
			else nil
		local function has(word: string): boolean
			return string.find(key, word, 1, true) ~= nil
		end
		if icon == nil then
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
				icon = "meteor"
			elseif has("luck") then
				icon = "luck"
			elseif has("companion") then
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
				icon = "season"
			else
				icon = SECTION_BY_ID[sectionId] and SECTION_BY_ID[sectionId].icon or "gift"
			end
		end
		local amount: string? = nil
		if offer.currencyAmount then
			amount = "+" .. Style.abbreviate(tonumber(offer.currencyAmount) or 0)
		elseif tonumber(offer.seconds) then
			amount = Kit.fmt.longDuration(tonumber(offer.seconds))
		elseif string.match(key, "slots(%d+)$") then
			amount = "+" .. string.match(key, "slots(%d+)$")
		end
		local section = SECTION_BY_ID[sectionId]
		local pair = pairOf(section and section.color)
		return { { icon = icon, amount = amount, boxColor = pair.top } }
	end

	--- Wirkung gross in der Mitte ("×1 → ×2" für alle, "×5 Glück", "Danach ×2 für alle").
	local function effectOf(offer, sectionId: string): (string?, Color3?)
		local mult = tonumber(offer.multiplier)
		if offer.grantKind == "serverLuck" and mult then
			-- Referenz: "Glück für alle ×1 → ×2"; läuft schon gleich viel oder mehr: "×2 für alle +15 Min"
			local boosts = State.get("boosts")
			local serverLuck = if type(boosts) == "table" and type(boosts.serverLuck) == "table" then boosts.serverLuck else {}
			local now = 1
			if Util.secondsUntil(tonumber(serverLuck.expiresAt)) > 0 then
				now = math.max(1, tonumber(serverLuck.multiplier) or 1)
			end
			if now < mult then
				return `{BoostInfo.mult(now)} → {BoostInfo.mult(mult)} für alle`, Style.colors.luck
			end
			local seconds = tonumber(offer.seconds)
			return `{BoostInfo.mult(mult)} für alle{if seconds then " +" .. Kit.fmt.longDuration(seconds) else ""}`, Style.colors.luck
		elseif offer.grantKind == "meteorNuke" and mult then
			return `Danach {BoostInfo.mult(mult)} für alle`, Style.colors.luck
		elseif offer.grantKind == "potion" and mult then
			return `{BoostInfo.mult(mult)} Glück`, Style.colors.luck
		elseif offer.grantKind == "maxLuck" then
			return "Höchstes Glück", Style.colors.luck
		elseif sectionId == "currency" and offer.currencyAmount then
			return `{Kit.fmt.int(tonumber(offer.currencyAmount) or 0)} Fossilien`, Style.colors.fossils
		end
		return nil, nil
	end

	local function offerBanner(offer, sectionId: string, order: number)
		local section = SECTION_BY_ID[sectionId]
		local isStarter = sectionId == "starter"
		local effect, effectColor = effectOf(offer, sectionId)
		-- Starter-Pack wie in der Referenz ohne Beschreibung (Platz für die Bilder mit "+"; Schild statt Text)
		local description = if type(offer.description) == "string" and not isStarter then offer.description else ""
		local color = if offer.grantKind == "meteorNuke" then Style.buttons.deny else pairOf(section and section.color)
		local banner = Parts.banner({
			parent = list,
			name = "Offer_" .. tostring(offer.key),
			layoutOrder = order,
			width = listWidth(),
			color = color,
			rainbow = isStarter,
			sign = if isStarter then Parts.SETTINGS.signText else nil,
			items = itemsOf(offer, sectionId),
			title = offer.displayName or tostring(offer.key),
			subtitle = description,
			effect = effect,
			effectColor = effectColor,
			price = priceOf(offer),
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
			banner.setState("owned")
		elseif freeUnlocked then
			banner.setState("free", "Freigeschaltet")
			banner.setSubtitle("Auto Open hast du schon über die Spielzeit freigeschaltet.")
		elseif offer.pending == true then
			banner.setState("pending", "Wird bestätigt …")
			banner.setSubtitle(BoostInfo.text("pendingConfirmation", { name = offer.displayName or offer.key }))
		elseif offer.available == false then
			banner.setState("off", "Bald")
			banner.setSubtitle("Dieses Angebot ist noch nicht freigeschaltet.")
		elseif blocked then
			banner.setState(if blockedAt then "timer" else "locked", if blockedAt
				then `⏱ {Kit.fmt.duration(Util.secondsUntil(blockedAt))}`
				else "🔒 Gesperrt")
			banner.setSubtitle(blockedText or "")
			if blockedAt then
				local done = false
				table.insert(tickers, function()
					if done or banner.frame.Parent == nil then
						return
					end
					local still, text, at = blockedInfo(offer)
					if still then
						banner.setSubtitle(text or "")
						banner.setState(if at then "timer" else "locked", if at then `⏱ {Kit.fmt.duration(Util.secondsUntil(at))}` else "🔒 Gesperrt")
					else
						done = true
						banner.setSubtitle(description)
						banner.setState("buy")
						queueRefresh()
					end
				end)
			end
		end
		return banner
	end

	---------------------------------------------------------------------------
	-- Kopf-Felder (Glück/Boosts, Server)
	---------------------------------------------------------------------------
	local function luckStrip(order: number)
		local strip = Parts.strip(list, "LuckInfo", order)
		local boostPills = {}
		for index = 1, SETTINGS.boostPills do
			local pill = Parts.pill({ parent = strip, name = "Boost" .. index, icon = "luck", text = "", layoutOrder = index })
			pill.frame.Visible = false
			boostPills[index] = pill
		end
		local none = UI.text({
			Name = "None",
			text = "Kein Boost aktiv",
			size = Style.textSize.body,
			color = Style.colors.textDim,
			Size = UDim2.fromOffset(150, 32),
			LayoutOrder = 9,
		}, strip)
		local capped = UI.text({
			Name = "Capped",
			text = "⚠ " .. BoostInfo.cappedText(),
			size = Style.textSize.small,
			color = Style.colors.accent,
			Size = UDim2.new(1, 0, 0, 20),
			LayoutOrder = 10,
			Visible = false,
		}, strip)
		local potion = Parts.pill({ parent = strip, name = "PotionStock", icon = "potion", text = "–", layoutOrder = 20 })
		local drink = UI.button({
			name = "Drink",
			text = "Trinken",
			icon = "potion",
			color = "confirm",
			size = Vector2.new(150, 40),
			parent = strip,
			layoutOrder = 21,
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
		drink.button.LayoutOrder = 21
		local skips = Parts.pill({ parent = strip, name = "RebirthSkips", icon = "rebirth", text = "0", layoutOrder = 22 })
		skips.frame.Visible = false

		table.insert(tickers, function()
			if strip.Parent == nil then
				return
			end
			local boosts = BoostInfo.active()
			for index, pill in boostPills do
				local boost = boosts[index]
				pill.frame.Visible = boost ~= nil
				if boost then
					local icon = BoostInfo.look(boost.id)
					pill.setIcon(icon)
					pill.setText(`{boost.multiplierText} · {Kit.fmt.duration(boost.remaining)}`)
				end
			end
			none.Visible = #boosts == 0
			capped.Visible = BoostInfo.capped()
			local status = State.get("monetization")
			local stock = if type(status) == "table" and type(status.luckPotion) == "table" then tonumber(status.luckPotion.stock) else nil
			potion.setText(if stock then `{Kit.fmt.int(stock)} im Vorrat` else "–")
			drink.setEnabled(stock ~= nil and stock > 0)
			local count = if type(status) == "table" then tonumber(status.rebirthSkips) else nil
			skips.frame.Visible = count ~= nil
			if count ~= nil then
				skips.setText(`{Kit.fmt.int(count)} Skips`)
			end
		end)
	end

	local function serverStrip(order: number)
		local strip = Parts.strip(list, "ServerInfo", order)
		local serverPill = Parts.pill({ parent = strip, name = "ServerLuck", icon = "boost", text = "–", layoutOrder = 1 })
		local meteorPill = Parts.pill({ parent = strip, name = "Meteor", icon = "meteor", text = "–", layoutOrder = 2 })
		local detail = UI.text({
			Name = "Detail",
			text = "",
			size = Style.textSize.small + 1,
			align = "Left",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextWrapped = true,
			LayoutOrder = 3,
		}, strip)
		UI.text({
			Name = "Note",
			text = BoostInfo.text("serverEndsNote"),
			size = Style.textSize.small,
			align = "Left",
			color = Style.colors.textDim,
			Size = UDim2.new(1, 0, 0, 18),
			LayoutOrder = 4,
		}, strip)

		table.insert(tickers, function()
			if strip.Parent == nil then
				return
			end
			local boosts = State.get("boosts")
			if type(boosts) ~= "table" then
				local status = State.get("monetization")
				boosts = if type(status) == "table" and type(status.boosts) == "table" then status.boosts else {}
			end
			local lines = {}
			local serverLuck = if type(boosts.serverLuck) == "table" then boosts.serverLuck else {}
			local mult = tonumber(serverLuck.multiplier) or 1
			local left = Util.secondsUntil(tonumber(serverLuck.expiresAt))
			if mult > 1 and left > 0 then
				serverPill.setText(`{BoostInfo.mult(mult)} · {Kit.fmt.duration(left)}`)
				serverPill.setColor(Style.buttons.info)
			else
				serverPill.setText(`{BoostInfo.text("serverLuckLabel")}: ×1`)
				serverPill.setColor(nil)
			end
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
			local nuke = if type(boosts.nuke) == "table" then boosts.nuke else nil
			if nuke == nil then
				meteorPill.setText("Meteor: ?")
				meteorPill.setColor(nil)
			elseif type(nuke.active) == "table" then
				local endsIn = Util.secondsUntil(tonumber(nuke.active.endsAt))
				local buyer = if type(nuke.active.buyerName) == "string" then ` von {nuke.active.buyerName}` else ""
				meteorPill.setText(if endsIn > 0 then Kit.fmt.duration(endsIn) else "💥")
				meteorPill.setColor(Style.buttons.deny)
				table.insert(lines, if endsIn > 0
					then `Meteor{buyer} schlägt ein! Dinos wachen in {Kit.fmt.duration(endsIn)} wieder auf.`
					else `Meteor{buyer} ist eingeschlagen.`)
			else
				local readyIn = Util.secondsUntil(tonumber(nuke.readyAt))
				meteorPill.setText(if readyIn > 0 then `Meteor in {Kit.fmt.duration(readyIn)}` else "Meteor bereit!")
				meteorPill.setColor(if readyIn > 0 then nil else Style.buttons.amber)
				local queued = tonumber(nuke.queued) or 0
				if queued > 0 then
					table.insert(lines, `☄️ {Kit.fmt.int(queued)} in der Warteschlange`)
				end
			end
			detail.Text = table.concat(lines, "\n")
			detail.Visible = #lines > 0
		end)
	end

	local function message(text: string, order: number, onRetry)
		Parts.line(list, text, order, { color = Style.colors.textDim, align = "Center", size = Style.textSize.body + 1 })
		if onRetry then
			local retry = UI.button({ text = "Neu laden", color = "info", size = Vector2.new(200, 48), parent = list, onClick = onRetry })
			retry.button.LayoutOrder = order + 1
		end
	end

	local function renderOffers()
		if State.get("monetization") == nil then
			message("Der Store ist gerade nicht erreichbar. Versuch es gleich noch einmal.", 1, function()
				task.spawn(State.refreshMonetization)
			end)
			return
		end
		local bySection = {}
		for _, offer in collectOffers() do
			local id = sectionOf(offer)
			if id then
				bySection[id] = bySection[id] or {}
				table.insert(bySection[id], offer)
			end
		end
		local order = 0
		for _, section in SECTIONS do
			local offers = bySection[section.id]
			local hasHeader = section.id == "server" or section.id == "boosts"
			if (offers and #offers > 0) or hasHeader then
				order += 10
				Parts.section(list, section.id, section.icon, section.title, order)
				if section.id == "server" then
					order += 1
					serverStrip(order)
				elseif section.id == "boosts" then
					order += 1
					luckStrip(order)
				elseif section.id == "passes" then
					local companions = State.get("companions")
					order += 1
					Parts.line(list, `Pet-Plätze: {companions and companions.slots or "?"} (es zählt die höchste gekaufte Stufe)`, order, {
						color = Style.colors.textDim,
						size = Style.textSize.small + 1,
					})
				end
				table.sort(offers or {}, function(a, b)
					local oa, ob = orderOf(a), orderOf(b)
					if oa ~= ob then
						return oa < ob
					end
					if a.kind ~= b.kind then
						return a.kind == "gamepass"
					end
					return tostring(a.key) < tostring(b.key)
				end)
				for _, offer in offers or {} do
					order += 1
					offerBanner(offer, section.id, order)
				end
			end
		end
	end

	--- Scrollt zum Abschnitt `id` (nach dem Aufbau; AutomaticCanvasSize rechnet erst im nächsten Frame).
	local function scrollToSection(id: string)
		task.defer(function()
			task.wait()
			local target = list:FindFirstChild("Section_" .. id)
			if target and target:IsA("GuiObject") then
				-- STUDIO-TEST: CanvasPosition in unskalierten Pixeln (UIScale der Tafel), darum durch den Faktor teilen
				local scale = math.max(UI.getScale(), 0.01)
				local y = (target.AbsolutePosition.Y - list.AbsolutePosition.Y) / scale + list.CanvasPosition.Y - 6
				list.CanvasPosition = Vector2.new(0, math.max(0, y))
			end
		end)
	end

	--- Inhalt neu bauen. keepScroll: Scroll-Stelle behalten (Nachladen der Eier, neuer Status).
	function handle.render(keepScroll: boolean?)
		local scroll = if keepScroll then list.CanvasPosition else nil
		UI.clear(list)
		table.clear(tickers)
		if currentTab == EGG_TAB then
			eggShop.render(list, listWidth())
		else
			renderOffers()
		end
		runTickers()
		if scroll then
			task.defer(function()
				list.CanvasPosition = scroll
			end)
		elseif jumpTo then
			local id = jumpTo
			jumpTo = nil
			scrollToSection(id)
		else
			list.CanvasPosition = Vector2.zero
		end
	end

	eggShop = EggShop.new(ctx, {
		isShown = function()
			return panel.isOpen() and currentTab == EGG_TAB
		end,
		rerender = function(keepScroll)
			handle.render(keepScroll)
		end,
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
		if panel.isOpen() and currentTab == OFFERS_TAB then
			handle.render(true)
		end
	end)
	State.on("inventory", function()
		if not panel.isOpen() then
			return
		end
		updateBalance()
		if currentTab == EGG_TAB then
			eggShop.paint()
		end
	end)
	State.on("coins", function()
		if not panel.isOpen() then
			return
		end
		updateBalance()
		if currentTab == EGG_TAB then
			eggShop.paint()
		end
	end)
	State.on("luck", function()
		if panel.isOpen() then
			runTickers()
		end
	end)
	State.on("boosts", function()
		if panel.isOpen() then
			runTickers()
		end
	end)
	State.on("companions", function()
		if panel.isOpen() and currentTab == OFFERS_TAB then
			handle.render(true)
		end
	end)

	handle.open = function(args)
		eggShop.invalidate()
		eggShop.focus(args)
		local tab = if args and type(args.tab) == "string" then args.tab else nil
		if tab ~= nil and TAB_ALIASES[tab] ~= nil then
			tab = TAB_ALIASES[tab]
		end
		if tab == EGG_TAB then
			currentTab = EGG_TAB
		elseif tab ~= nil and SECTION_BY_ID[tab] then
			currentTab = OFFERS_TAB
			jumpTo = tab
		elseif tab ~= nil then
			currentTab = OFFERS_TAB
		end
		tabs.select(currentTab)
		local wasOpen = panel.isOpen()
		panel.open()
		handle.render(false)
		task.spawn(function()
			State.refreshMonetization()
			State.refreshInventory()
			State.refreshLuck()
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
