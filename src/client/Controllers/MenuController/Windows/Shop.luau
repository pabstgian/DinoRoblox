--!nonstrict
--[[
	Windows/Shop.luau – Shop und Robux-Käufe (Agent 28).

	Reiter: Pässe (Gamepasses), Begleiter-Plätze, Glück (2x-Pass, Glückstrank), Fossilien (Zweitwährung), Packs (mit Fossilien).

	Sicherheit: Der Client meldet nie "gekauft". `Monetization.RequestPurchase(key)` bittet den Server, das Roblox-Kauffenster
	zu öffnen; Gutschriften kommen nur über ProcessReceipt (docs/systeme/Monetization.md).
	Roblox-Regel: Bei bezahlten Zufallsitems müssen die Chancen VOR dem Kauf sichtbar sein. Angebote mit `showsOdds`
	zeigen darum zuerst die Chancen (Monetization.GetOddsForPurchase) und fragen dann; der Server verlangt das ausserdem
	(Antwort `oddsRequired`, die hier ebenfalls abgefangen wird).

	Remotes: Monetization.GetStatus/StatusChanged/RequestPurchase/GetOddsForPurchase/UsePotion/PurchaseResult,
	         Draw.GetOdds (Packs), Draw.BuyPack, Draw.Notice (nur Pack-Fehler).
	Öffnen: ctx.open("Shop", { tab = "passes" | "slots" | "luck" | "currency" | "packs" })
]]

local SETTINGS = {
	rowHeight = 92,
	--- Gamepass-Schlüssel je Reiter (Rest der Gamepasses landet in "Pässe").
	luckPassKey = "Luck2x",
	slotPassPrefix = "CompanionSlots",
	fossilProductPrefix = "Fossils",
	--- Anzeige für Preise.
	robuxText = "Robux",
	--- Wie oft die Trank-Anzeige aktualisiert wird (Sekunden).
	tickSeconds = 1,
	--- Fehlercodes von Draw.Notice, die im Shop als Hinweis erscheinen sollen.
	packNoticeCodes = { insufficientFunds = true, packFull = true, invalidPack = true, inventoryFull = true, notLoaded = true },
}

local TABS = {
	{ id = "passes", text = "Pässe" },
	{ id = "slots", text = "Begleiter-Plätze" },
	{ id = "luck", text = "Glück" },
	{ id = "currency", text = "Fossilien" },
	{ id = "packs", text = "Packs" },
}

return function(ctx)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local State = ctx.State
	local Remotes = ctx.Remotes
	local Util = ctx.Util
	local Portals = ctx.Config.Portals
	local Rarities = ctx.Config.Rarities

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

	local currentTab = "passes"
	local tabs = nil
	local list = nil
	local balanceLabel = nil
	local packCache = nil -- Antwort von Draw.GetOdds (Packs)
	local packLoading = false
	local packFailed = false -- letzter Ladeversuch gescheitert: nicht automatisch wiederholen (nur per Knopf)
	local tickToken = 0
	local potionLabel = nil
	local potionButton = nil

	local win = Kit.window({
		title = "Shop",
		name = "Shop",
		onOpen = function()
			task.spawn(function()
				State.refreshMonetization()
				State.refreshInventory()
				State.refreshLuck()
				State.refreshCompanions()
			end)
		end,
	})
	local handle = {}

	---------------------------------------------------------------------------
	-- Angebots-Zeilen
	---------------------------------------------------------------------------
	local function priceText(offer)
		if offer.priceRobux and offer.priceRobux > 0 then
			return `{Kit.fmt.int(offer.priceRobux)} {SETTINGS.robuxText}`
		end
		return "Preis folgt"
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
		Kit.new("TextLabel", {
			Name = "Description",
			Position = UDim2.fromOffset(12, 34),
			Size = UDim2.new(1, -(buttonWidth + 36), 0, 48),
			Text = offer.description or "",
			TextColor3 = Theme.colors.textDim,
			TextSize = Theme.textSize.small + 1,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
		}, row)

		local owned = offer.owned == true
		local unavailable = offer.available == false
		local text = priceText(offer)
		local style = "primary"
		local enabled = true
		if owned then
			text = "Im Besitz"
			style = "success"
			enabled = false
		elseif unavailable then
			text = "Nicht verfügbar"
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
		if unavailable then
			Kit.tooltip(buy, "Dieses Angebot ist noch nicht freigeschaltet.")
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
			local offer = table.clone(pass)
			offer.kind = "gamepass"
			if filter(offer) then
				table.insert(result, offer)
			end
		end
		for _, product in status.products or {} do
			local offer = table.clone(product)
			offer.kind = "product"
			if filter(offer) then
				table.insert(result, offer)
			end
		end
		return result
	end

	local function isSlotPass(offer)
		return offer.kind == "gamepass" and string.sub(offer.key, 1, #SETTINGS.slotPassPrefix) == SETTINGS.slotPassPrefix
	end

	local filters = {
		passes = function(offer)
			return offer.kind == "gamepass" and offer.key ~= SETTINGS.luckPassKey and not isSlotPass(offer)
		end,
		slots = isSlotPass,
		luck = function(offer)
			return offer.key == SETTINGS.luckPassKey or offer.key == "LuckPotion30" or string.sub(offer.key, 1, 10) == "LuckPotion"
		end,
		currency = function(offer)
			return offer.kind == "product" and string.sub(offer.key, 1, #SETTINGS.fossilProductPrefix) == SETTINGS.fossilProductPrefix
		end,
	}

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
	local function updatePotion()
		if potionLabel == nil or potionLabel.Parent == nil then
			return
		end
		local status = State.get("monetization")
		local potion = status and status.luckPotion
		if potion == nil then
			potionLabel.Text = "Glückstrank: –"
			return
		end
		local remaining = Util.secondsUntil(potion.expiresAt)
		local stock = potion.stock or 0
		local text
		if potion.active and remaining > 0 then
			text = `Glückstrank aktiv: noch {Kit.fmt.duration(remaining)} (Glück ×{tostring(potion.multiplier or 2)})`
		else
			text = "Glückstrank: nicht aktiv"
		end
		text ..= `   |   Vorrat: {stock}`
		potionLabel.Text = text
		if potionButton then
			Kit.setButton(potionButton, { enabled = stock > 0 })
		end
	end

	local function renderLuckHeader()
		local box = Kit.new("Frame", {
			Name = "LuckInfo",
			Size = UDim2.new(1, 0, 0, 114),
			LayoutOrder = 0,
			BackgroundColor3 = Theme.colors.panelDark,
			BackgroundTransparency = 0,
			corner = Theme.corner.m,
			pad = 10,
			list = { dir = "V", gap = 4 },
		}, list)
		local luck = State.get("luck")
		local luckText = if luck and luck.totalText then luck.totalText else "–"
		Kit.new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 26),
			Text = `Dein Glück: {luckText}`,
			Font = Theme.font.bold,
			TextSize = Theme.textSize.large,
			TextColor3 = Theme.colors.luck,
			LayoutOrder = 1,
		}, box)
		potionLabel = Kit.new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 22),
			Text = "",
			TextColor3 = Theme.colors.text,
			TextSize = Theme.textSize.small + 1,
			LayoutOrder = 2,
		}, box)
		potionButton = Kit.button({
			parent = box,
			text = "Glückstrank benutzen",
			style = "success",
			width = 200,
			height = 30,
			layoutOrder = 3,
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
		updatePotion()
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
		if tabId == "slots" then
			local companions = State.get("companions")
			local slots = companions and companions.slots or "?"
			Kit.label({
				parent = list,
				text = `Du hast {slots} Begleiter-Plätze. Es zählt die höchste gekaufte Stufe (nicht addiert).`,
				color = Theme.colors.textDim,
				layoutOrder = 0,
			})
		elseif tabId == "luck" then
			renderLuckHeader()
		elseif tabId == "currency" then
			local _, currencyName = State.getCurrency()
			Kit.label({
				parent = list,
				text = `Mit {currencyName} kaufst du Packs und fusionierst im DNA-Labor.`,
				color = Theme.colors.textDim,
				layoutOrder = 0,
			})
		end
		local offers = collectOffers(filters[tabId])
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
		if currentTab == "packs" then
			potionLabel = nil
			potionButton = nil
			renderPacks()
		else
			renderOfferTab(currentTab)
		end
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
		selected = "passes",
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
	State.on("luck", function()
		if win.isOpen() and currentTab == "luck" then
			handle.render()
		end
	end)
	State.on("companions", function()
		if win.isOpen() and currentTab == "slots" then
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
		local valid = false
		for _, entry in TABS do
			if entry.id == tab then
				valid = true
			end
		end
		currentTab = if valid then tab else "passes"
		tabs.select(currentTab, true)
		win.open()
		handle.render()
		tickToken += 1
		local mine = tickToken
		task.spawn(function()
			while win.isOpen() and mine == tickToken do
				updatePotion()
				task.wait(SETTINGS.tickSeconds)
			end
		end)
	end
	handle.close = win.close
	handle.isOpen = win.isOpen
	return handle
end
