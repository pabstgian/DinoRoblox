--!nonstrict
--[[
	MenuController/EggShop.luau – Eier-Reiter im Shop (Umbau "Eier statt Packs", 09.12.2026).

	Ersetzt die Packs (Welle C). 28 Eier: 4 Zeitalter × 7 (Platz 1–4 Münzen, 5–6 Fossilien, 7 Spezial-Ei), Daten in
	Config/Eggs.luau. Der Reiter zeigt:
	  - oben die 4 Zeitalter als Chips (gesperrte mit 🔒) und den Fortschritt ("Kreide · Trainer 2/3") mit dem Knopf
	    "Trainer & Boss" (BattleUIController.openTrainer)
	  - je Zeitalter 7 Ei-Kacheln: Name, Glück ×, Höchstwerte, Arten, Preis in der richtigen Währung, "Dir fehlen …"
	    bzw. was das Ei öffnet ("🔒 Trainer 2", WorldLock.eggLockShort). Spezial-Ei mit Goldrahmen und Schild "SPECIAL".
	    Läuft Auto Open an einem Ei, trägt die Kachel die Marke "AUTO".
	  - Klick auf eine Kachel (Preis-Knopf oder "%") öffnet IMMER zuerst das Ei-Fenster: Chancen pro Ei mit dem
	    eigenen Glück (Pflicht vor dem Kauf), Inhalt (Arten mit Seltenheit), beim Spezial-Ei die Varianten, dazu
	    Kaufen ×1, ×3 (nur mit Triple Open, sonst Kauf-Angebot) und der Schalter Auto Open (ohne Pass: Kauf-Angebot).
	    Gesperrte Eier zeigen Chancen und Inhalt, aber keinen Kauf.

	Namen, Preise, Inhalte und Chancen kommen zur Laufzeit vom Server (Draw.GetPacks, Draw.GetOdds) bzw. aus
	Config/Eggs.luau (Ersatz, solange der Server alt ist). Nichts ist hier fest eingetragen.

	Remotes (Vertrag mit DrawService, Brief "Eier statt Packs"):
	    Draw.GetPacks()        -> { eggs = { EggView }, packs = (gleich), ages = { { id, open, step } }, currencyNames,
	                              tripleOpen, purchaseCooldownSeconds, luck?, luckText? }
	    Draw.GetOdds(eggId)    -> EggView (wenn GetPacks keine Chancen hatte)
	    Draw.BuyPack(eggId, count?)   count 1 oder 3
	    EggView = { id, age, tier, slot, kind, displayName, currency, price, basePrice, unlocked, unlockStep,
	                luckMultiplier, capMultiplier, cardCount, odds = { [rarityId] = { p, oneIn, capped } },
	                pool = { { dinoId, name, rarity } }, variants = { [variantId] = p } }
	Auto Open und Gamepässe: DrawUIController.getState() / setAutoOpen(on, eggId); Gamepass-Kauf über ctx.purchase.
	Spieler-Attribute (über ctx.WorldLock): UnlockedEggs, AgeProgress, Age.

	    local eggs = EggShop.new(ctx, { isShown = fn() -> bool, rerender = fn(keepScroll) })
	    eggs.focus(args)        args aus Shop.open: { age?, egg?, odds? } (Ei-Prompt, DrawUIController.open)
	    eggs.render(list)       Inhalt des Reiters in die Scroll-Liste bauen
	    eggs.paint()            Knöpfe nach Kontostand / Auto Open neu setzen (ohne Neuaufbau)
	    eggs.invalidate()       beim Öffnen des Shops: Liste neu laden
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Eggs = require(ConfigFolder:WaitForChild("Eggs") :: ModuleScript)

local localPlayer = Players.LocalPlayer

-- Offene Werte (Standard, leicht änderbar)
local SETTINGS = {
	--- Kacheln (Breite wie die übrigen Shop-Kacheln, Höhe eigen), Icon-Kreis, Knopfhöhe am Handy.
	tileWidth = 220,
	tileWidthCompact = 184,
	tileHeight = 240,
	tileHeightCompact = 214,
	tileGap = 10,
	icon = 60,
	iconCompact = 46,
	buttonHeight = 44,
	buttonHeightCompact = 40,
	--- Zeitalter-Chips oben.
	ageChipHeight = 38,
	--- Ei-Fenster: Breite, Höhe der Liste (Chancen + Inhalt).
	-- STUDIO-TEST: Ei-Fenster am Handy quer: passt die Liste (150 px) mit Knöpfen auf den Bildschirm?
	dialogWidth = 560,
	listHeight = 250,
	listHeightCompact = 150,
	--- Rahmen und Schild des Spezial-Eis.
	specialStroke = 4,
	specialText = "SPECIAL",
	--- Text für "Dir fehlen …".
	missingColor = Color3.fromRGB(255, 140, 140),
	--- Farbe der Zeitalter-Chips (nur Anzeige).
	ageColors = {
		Trias = Color3.fromRGB(214, 120, 60),
		Jura = Color3.fromRGB(70, 170, 95),
		Kreide = Color3.fromRGB(80, 130, 220),
		Eiszeit = Color3.fromRGB(140, 210, 240),
	},
	--- Kurzname der Ei-Art auf der Marke oben links.
	kindTags = { Coins = "Münzen", Fossils = "Fossil", Special = "SPECIAL" },
	--- Art im Ei-Fenster.
	kindNames = { Coins = "Münzen-Ei", Fossils = "Fossil-Ei", Special = "Spezial-Ei" },
	--- Nach einer Änderung von AgeProgress/UnlockedEggs so lange warten, dann neu laden (Sekunden, bündelt Änderungen).
	reloadDelaySeconds = 0.4,
	--- Gamepass-Schlüssel (Config/Monetization).
	triplePassKey = "TripleOpen",
	autoPassKey = "AutoOpen",
}

local EggShop = {}

function EggShop.new(ctx, hooks)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local State = ctx.State
	local Remotes = ctx.Remotes
	local WorldLock = ctx.WorldLock
	local Dinos = ctx.Config.Dinos
	local Rarities = ctx.Config.Rarities
	local C = Theme.colors
	local compact = Kit.isCompact()

	local cache = nil -- Antwort von Draw.GetPacks
	local loading = false
	local failed = false
	local reloadQueued = false
	local selectedAge: string? = nil -- nil = aktuelles Zeitalter (WorldLock.currentAge)
	local pendingEgg: string? = nil -- Ei-Fenster öffnen, sobald die Liste da ist
	local tiles = {}
	local dialog = nil -- offenes Ei-Fenster { eggId, handle, refresh }
	local reloadToken = 0

	local function isShown(): boolean
		return hooks.isShown() == true
	end

	---------------------------------------------------------------------------
	-- Daten
	---------------------------------------------------------------------------

	--- Zustand der Zieh-UI (Auto Open, Gamepässe). Fehlt sie: alles aus.
	local function drawState()
		local draw = ctx.getController("DrawUIController")
		if draw ~= nil and type(draw.getState) == "function" then
			local ok, result = pcall(draw.getState)
			if ok and type(result) == "table" then
				return result
			end
		end
		return {}
	end

	local function hasTriple(): boolean
		if cache and cache.tripleOpen ~= nil then
			return cache.tripleOpen == true
		end
		return drawState().hasTripleOpen == true
	end

	--- EggView vom Server, ergänzt um fehlende Felder aus Config/Eggs (alter Server, Laden).
	local function viewOf(raw)
		local info = Eggs.get(raw.id)
		if info == nil then
			return nil
		end
		local view = table.clone(raw)
		view.age = view.age or info.age
		view.slot = tonumber(view.slot) or info.slot
		view.kind = view.kind or info.kind
		view.displayName = if type(view.displayName) == "string" and view.displayName ~= "" then view.displayName else info.displayName
		view.currency = view.currency or info.currency
		view.price = tonumber(view.price) or info.price
		view.luckMultiplier = tonumber(view.luckMultiplier) or info.luckMultiplier
		view.capMultiplier = tonumber(view.capMultiplier) or info.capMultiplier
		view.unlockStep = tonumber(view.unlockStep) or info.unlockStep
		view.color = info.color
		view.accent = info.accent
		return view
	end

	--- Ersatz ohne Server-Liste: Eier aus Config/Eggs (ohne Chancen; die holt das Ei-Fenster mit GetOdds).
	local function localView(info)
		return {
			id = info.id,
			age = info.age,
			slot = info.slot,
			kind = info.kind,
			displayName = info.displayName,
			currency = info.currency,
			price = info.price,
			luckMultiplier = info.luckMultiplier,
			capMultiplier = info.capMultiplier,
			unlockStep = info.unlockStep,
			color = info.color,
			accent = info.accent,
			localOnly = true,
		}
	end

	--- Alle Eier eines Zeitalters (Platz 1..7).
	local function eggsOfAge(age: string)
		local result = {}
		local source = if cache then (cache.eggs or cache.packs) else nil
		if type(source) == "table" then
			for _, raw in source do
				if type(raw) == "table" and type(raw.id) == "string" then
					local view = viewOf(raw)
					if view and view.age == age then
						table.insert(result, view)
					end
				end
			end
		end
		if #result == 0 then
			for _, info in Eggs.forAge(age) do
				table.insert(result, localView(info))
			end
		end
		table.sort(result, function(a, b)
			return (a.slot or 0) < (b.slot or 0)
		end)
		return result
	end

	--- Offen? Attribut UnlockedEggs (live), sonst Server-Feld, sonst aus AgeProgress.
	local function isUnlocked(view): boolean
		if type(localPlayer:GetAttribute(WorldLock.attributes.eggs)) == "string" then
			return WorldLock.isEggUnlocked(view.id)
		end
		if type(view.unlocked) == "boolean" then
			return view.unlocked
		end
		return WorldLock.isEggUnlocked(view.id)
	end

	--- Zeitalter offen? Attribut AgeProgress, sonst Server-Liste `ages`, sonst offen.
	local function isAgeOpen(age: string): boolean
		if WorldLock.progress() ~= nil then
			return WorldLock.isAgeOpen(age)
		end
		if cache and type(cache.ages) == "table" then
			for _, entry in cache.ages do
				if type(entry) == "table" and entry.id == age then
					return entry.open ~= false
				end
			end
		end
		return true
	end

	local function currentAge(): string
		local age = selectedAge or WorldLock.currentAge()
		return if Eggs.ageIndex(age) then age else Eggs.ageOrder[1]
	end

	--- Kontostand einer Währung: live aus State, sonst aus der letzten Antwort.
	local function balanceOf(currency: string?): number
		if currency == "Coins" then
			if State.get("coins") ~= nil then
				return (State.getCoins())
			end
			return tonumber(cache and cache.coins) or 0
		end
		if State.get("inventory") ~= nil then
			return (State.getCurrency())
		end
		return tonumber(cache and cache.fossils) or 0
	end

	local function currencyEmoji(currency: string?): string
		return if currency == "Coins" then Theme.emoji("coins") else Theme.emoji("currency")
	end

	local function currencyName(currency: string?): string
		local names = cache and cache.currencyNames
		if type(names) == "table" and type(names[currency]) == "string" then
			return names[currency]
		end
		if currency == "Coins" then
			local _, name = State.getCoins()
			return name
		end
		local _, name = State.getCurrency()
		return name
	end

	local function priceShort(view, count: number?): string
		return `{currencyEmoji(view.currency)} {Kit.fmt.large((tonumber(view.price) or 0) * (count or 1))}`
	end

	local function isAutoHere(view): boolean
		local s = drawState()
		return s.autoOpen == true and s.autoEgg == view.id
	end

	--- Inhalt eines Eis: { { dinoId, name, rarity } } vom Server, sonst aus Config/Eggs + Dinos.
	local function contentsOf(view)
		local result = {}
		if type(view.pool) == "table" and #view.pool > 0 and type(view.pool[1]) == "table" then
			for _, entry in view.pool do
				if type(entry) == "table" and type(entry.dinoId) == "string" then
					table.insert(result, {
						dinoId = entry.dinoId,
						name = if type(entry.name) == "string" then entry.name else Kit.dinoName(entry.dinoId),
						rarity = entry.rarity or Eggs.rarityPlan[entry.dinoId],
					})
				end
			end
		end
		if #result == 0 then
			local info = Eggs.get(view.id)
			for _, dinoId in (if info then info.pool else {}) do
				local def = Dinos.byId and Dinos.byId[dinoId]
				table.insert(result, {
					dinoId = dinoId,
					name = Kit.dinoName(dinoId),
					rarity = Eggs.rarityPlan[dinoId] or (def and def.rarity),
				})
			end
		end
		return result
	end

	---------------------------------------------------------------------------
	-- Laden
	---------------------------------------------------------------------------

	local load

	--- Lädt die Liste (Draw.GetPacks). Die alte Liste bleibt sichtbar, bis die neue da ist.
	load = function()
		if loading then
			reloadQueued = true
			return
		end
		loading = true
		failed = false
		task.spawn(function()
			local ok, response = Remotes.invoke("Draw", "GetPacks")
			loading = false
			if ok and type(response) == "table" and (type(response.eggs) == "table" or type(response.packs) == "table") then
				cache = response
			elseif cache == nil then
				failed = true
			end
			if isShown() then
				hooks.rerender(true)
			end
			if reloadQueued then
				reloadQueued = false
				load()
			end
		end)
	end

	--- Ein Ei vom Server (GetOdds) für das Ei-Fenster, wenn die Liste keine Chancen hatte.
	local function fetchOdds(eggId: string)
		local ok, response = Remotes.invoke("Draw", "GetOdds", eggId)
		if ok and type(response) == "table" and type(response.odds) == "table" then
			return viewOf(response) or response
		end
		return nil
	end

	---------------------------------------------------------------------------
	-- Ei-Fenster (Chancen, Inhalt, Kaufen, Auto Open)
	---------------------------------------------------------------------------

	local function line(parent, text: string, order: number, color: Color3?, bold: boolean?, size: number?)
		return Kit.label({
			parent = parent,
			text = text,
			color = color or C.text,
			bold = bold,
			title = bold == true and size ~= nil and size >= Theme.textSize.body,
			textSize = size or Theme.textSize.small + 1,
			layoutOrder = order,
		})
	end

	--- Chancen-Zeilen: Seltenheit farbig, Prozent und "1 zu N". capped = Höchstwert greift.
	local function oddsRows(parent, view, order: number): number
		local rows = {}
		for key, entry in view.odds do
			-- Vertrag: { [rarityId] = { p, oneIn, capped } }; alte Listen { { id, probability } } gehen auch
			local rarityId = if type(entry) == "table" and type(entry.id) == "string" then entry.id else key
			local p = if type(entry) == "table" then tonumber(entry.p or entry.probability) else tonumber(entry)
			-- Ungewöhnlich (drawable = false, Config/Rarities) zieht nie: nicht zeigen
			local def = if type(rarityId) == "string" and Rarities then Rarities.byId[rarityId] else nil
			local drawable = def == nil or def.drawable ~= false
			if type(rarityId) == "string" and p and p > 0 and drawable then
				table.insert(rows, {
					id = rarityId,
					p = p,
					oneIn = if type(entry) == "table" then tonumber(entry.oneIn) else nil,
					capped = type(entry) == "table" and entry.capped == true,
				})
			end
		end
		table.sort(rows, function(a, b)
			return Theme.rarityOrder(a.id) < Theme.rarityOrder(b.id)
		end)
		for index, row in rows do
			local strip = Kit.new("Frame", {
				Name = "Odds_" .. row.id,
				Size = UDim2.new(1, 0, 0, 26),
				LayoutOrder = order,
				BackgroundColor3 = C.panel,
				BackgroundTransparency = if index % 2 == 1 then 0.2 else 0.6,
				corner = Theme.corner.s,
			}, parent)
			order += 1
			local nameLabel = Kit.new("TextLabel", {
				Position = UDim2.fromOffset(8, 0),
				Size = UDim2.new(0.42, -8, 1, 0),
				Text = Theme.rarityName(row.id),
				TextColor3 = Theme.rarityColor(row.id),
				Font = Theme.font.title,
				TextSize = Theme.textSize.body,
				TextTruncate = Enum.TextTruncate.AtEnd,
				textStroke = { color = C.outline, thickness = 1.5 },
			}, strip)
			if Theme.isRainbowRarity(row.id) then
				Kit.rainbow(nameLabel, "TextColor3")
			end
			Kit.new("TextLabel", {
				Position = UDim2.new(0.42, 0, 0, 0),
				Size = UDim2.new(0.26, -8, 1, 0),
				Text = Kit.fmt.percent(row.p),
				Font = Theme.font.bold,
				TextSize = Theme.textSize.small + 1,
				TextXAlignment = Enum.TextXAlignment.Right,
			}, strip)
			local oneIn = if row.oneIn and row.oneIn > 0 then `1 zu {Kit.fmt.int(math.floor(row.oneIn + 0.5))}` else Kit.fmt.oneIn(row.p)
			Kit.new("TextLabel", {
				Position = UDim2.new(0.68, 0, 0, 0),
				Size = UDim2.new(0.32, -8, 1, 0),
				Text = if row.capped then `{oneIn} ✨` else oneIn,
				Font = Theme.font.bold,
				TextSize = Theme.textSize.small + 1,
				TextColor3 = if row.capped then C.warning else C.text,
				TextXAlignment = Enum.TextXAlignment.Right,
			}, strip)
		end
		return order
	end

	--- Inhalt: je Seltenheit eine Zeile "Selten: A, B, C".
	local function contentRows(parent, view, order: number): number
		local byRarity = {}
		local rarityIds = {}
		for _, entry in contentsOf(view) do
			local rarity = entry.rarity or "Common"
			if byRarity[rarity] == nil then
				byRarity[rarity] = {}
				table.insert(rarityIds, rarity)
			end
			table.insert(byRarity[rarity], entry.name)
		end
		table.sort(rarityIds, function(a, b)
			return Theme.rarityOrder(a) < Theme.rarityOrder(b)
		end)
		for _, rarity in rarityIds do
			local names = byRarity[rarity]
			table.sort(names)
			local row = Kit.new("Frame", {
				Name = "Content_" .. rarity,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				LayoutOrder = order,
			}, parent)
			order += 1
			local tag = Kit.new("TextLabel", {
				Name = "Rarity",
				Size = UDim2.fromOffset(if compact then 86 else 100, 22),
				BackgroundColor3 = Theme.rarityColor(rarity),
				BackgroundTransparency = 0,
				Text = Theme.rarityName(rarity),
				Font = Theme.font.title,
				TextSize = Theme.textSize.small,
				TextColor3 = C.text,
				TextXAlignment = Enum.TextXAlignment.Center,
				corner = Theme.corner.round,
				stroke = { color = C.outline, thickness = 1.5 },
				textStroke = { color = C.outline, thickness = 1.5 },
			}, row)
			if Theme.isRainbowRarity(rarity) then
				Kit.rainbow(tag, "BackgroundColor3")
			end
			local tagWidth = (if compact then 86 else 100) + 8
			local label = Kit.label({
				parent = row,
				name = "Names",
				text = table.concat(names, ", "),
				textSize = Theme.textSize.small + 1,
				bold = true,
				color = C.text,
				size = UDim2.new(1, -tagWidth, 0, 0),
				position = UDim2.fromOffset(tagWidth, 2),
			})
			label.AutomaticSize = Enum.AutomaticSize.Y
		end
		return order
	end

	--- Varianten (nur wenn der Server sie schickt, z. B. Spezial-Ei): "Gold 1 zu 40".
	local function variantRows(parent, view, order: number): number
		if type(view.variants) ~= "table" then
			return order
		end
		local rows = {}
		for variantId, p in view.variants do
			local probability = tonumber(if type(p) == "table" then p.p else p)
			if variantId ~= "None" and probability and probability > 0 then
				table.insert(rows, { id = variantId, p = probability })
			end
		end
		if #rows == 0 then
			return order
		end
		table.sort(rows, function(a, b)
			return a.p > b.p
		end)
		line(parent, "Varianten (pro Ei)", order, C.accent, true, Theme.textSize.body)
		order += 1
		for _, row in rows do
			local label = line(parent, `{Theme.variantName(row.id)}: {Kit.fmt.oneIn(row.p)}`, order, Theme.variantTextColor(row.id), true)
			order += 1
			if row.id == "Rainbow" then
				Kit.rainbow(label, "TextColor3")
			end
		end
		return order
	end

	--- Füllt die Liste im Ei-Fenster (Chancen, Inhalt, Varianten).
	local function fillDialogList(box, view)
		Kit.clear(box)
		local order = 1
		local luckText = if cache and type(cache.luckText) == "string" then cache.luckText else nil
		if luckText then
			line(box, `{Theme.emoji("luck")} Dein Glück: {luckText}  ·  Ei {Kit.fmt.mult(view.luckMultiplier or 1)}`, order, C.luck, true, Theme.textSize.body)
		else
			line(box, `{Theme.emoji("luck")} Glück dieses Eis: {Kit.fmt.mult(view.luckMultiplier or 1)}`, order, C.luck, true, Theme.textSize.body)
		end
		order += 1
		line(box, "Chance pro Ei (mit deinem Glück)", order, C.accent, true, Theme.textSize.large)
		order += 1
		if type(view.odds) == "table" then
			order = oddsRows(box, view, order)
			if (tonumber(view.capMultiplier) or 1) > 1 then
				line(box, `✨ Höchstwerte {Kit.fmt.mult(view.capMultiplier)}: seltene Dinos können hier öfter kommen.`, order, C.warning)
				order += 1
			end
		else
			line(box, "Chancen werden geladen …", order, C.textDim, true)
			order += 1
		end
		local contents = contentsOf(view)
		line(box, `Inhalt ({#contents} Arten)`, order, C.accent, true, Theme.textSize.large)
		order += 1
		order = contentRows(box, view, order)
		variantRows(box, view, order)
	end

	local function closeDialog()
		if dialog then
			local old = dialog
			dialog = nil
			pcall(old.handle.close)
		end
	end

	local function buy(view, count: number)
		task.spawn(function()
			if count > 1 then
				Remotes.fire("Draw", "BuyPack", view.id, count)
			else
				Remotes.fire("Draw", "BuyPack", view.id)
			end
		end)
	end

	local function buyPass(key: string, name: string)
		if ctx.purchase and type(ctx.purchase.buy) == "function" then
			ctx.purchase.buy({ key = key, kind = "gamepass", displayName = name })
		end
	end

	--- Ei-Fenster. view = EggView (Liste oder Ersatz).
	local function openDialog(view)
		closeDialog()
		local unlocked = isUnlocked(view)
		local special = view.kind == "Special"
		local price = tonumber(view.price) or 0
		local function infoLines()
			local balance = balanceOf(view.currency)
			local lines = {
				`{view.age} · {SETTINGS.kindNames[view.kind] or "Ei"} · 1 Dino pro Ei`,
				`Preis: {currencyEmoji(view.currency)} {Kit.fmt.int(price)} {currencyName(view.currency)}  ·  Du hast {Kit.fmt.large(balance)}`,
			}
			if not unlocked then
				table.insert(lines, `{Theme.emoji("lock")} {WorldLock.eggLockText(view.id, true)}`)
			elseif balance < price then
				table.insert(lines, `Dir fehlen {currencyEmoji(view.currency)} {Kit.fmt.large(price - balance)}`)
			end
			return lines
		end

		local box = nil
		local tripleButton = nil
		local autoChip = nil
		local state = { view = view }

		local function canBuy(count: number): boolean
			return unlocked and type(state.view.odds) == "table" and balanceOf(view.currency) >= price * count
		end

		local handle = Kit.confirm({
			title = `🥚 {view.displayName}`,
			lines = infoLines(),
			width = SETTINGS.dialogWidth,
			cancelText = "Zurück",
			confirmText = if unlocked then `Öffnen · {priceShort(view)}` else `{Theme.emoji("lock")} Gesperrt`,
			kind = "success",
			confirmEnabled = canBuy(1),
			build = function(container)
				if special then
					local sign = Kit.new("TextLabel", {
						Name = "Special",
						Size = UDim2.new(1, 0, 0, 30),
						LayoutOrder = 0,
						BackgroundColor3 = C.gold,
						BackgroundTransparency = 0,
						Text = `✨ {SETTINGS.specialText} ✨`,
						Font = Theme.font.black,
						TextSize = Theme.textSize.large,
						TextColor3 = C.text,
						TextXAlignment = Enum.TextXAlignment.Center,
						corner = Theme.corner.round,
						stroke = { color = C.outline, thickness = Theme.strokeWidth.button },
						textStroke = { color = C.outline, thickness = 2 },
						gradient = Theme.gradients.button,
					}, container)
					Kit.tooltip(sign, "Nur im Spezial-Ei: das Secret dieses Zeitalters und seltene Varianten öfter.")
				end
				box = Kit.new("ScrollingFrame", {
					Name = "EggOdds",
					Size = UDim2.new(1, 0, 0, if compact then SETTINGS.listHeightCompact else SETTINGS.listHeight),
					LayoutOrder = 1,
					BackgroundColor3 = C.panelDark,
					BackgroundTransparency = 0,
					AutomaticCanvasSize = Enum.AutomaticSize.Y,
					ScrollingDirection = Enum.ScrollingDirection.Y,
					corner = Theme.corner.m,
					stroke = { color = if special then C.gold else C.stroke, thickness = if special then 2.5 else 1.5 },
					pad = { l = 8, r = 12, t = 8, b = 8 },
					list = { dir = "V", gap = 3 },
				}, container)
				fillDialogList(box, view)
				-- Zeile: ×3 (Triple Open) und Auto Open
				local row = Kit.new("Frame", {
					Name = "Extra",
					Size = UDim2.new(1, 0, 0, 44),
					LayoutOrder = 2,
					list = { dir = "H", gap = 10, ha = "Center", va = "Center" },
				}, container)
				if hasTriple() then
					tripleButton = Kit.button({
						parent = row,
						name = "Triple",
						text = `×3 · {priceShort(view, 3)}`,
						style = "success",
						width = if compact then 170 else 200,
						height = 42,
						layoutOrder = 1,
						enabled = canBuy(3),
						onClick = function()
							closeDialog()
							buy(view, 3)
						end,
					})
				else
					tripleButton = Kit.button({
						parent = row,
						name = "Triple",
						text = `×3 {Theme.emoji("lock")} Triple Open`,
						style = "info",
						width = if compact then 170 else 200,
						height = 42,
						layoutOrder = 1,
						onClick = function()
							buyPass(SETTINGS.triplePassKey, "Triple Open")
						end,
					})
					Kit.tooltip(tripleButton, "Mit dem Gamepass Triple Open öffnest du 3 Eier auf einmal (3 × Preis).")
				end
				local s = drawState()
				local hasAuto = s.hasAutoOpen == true
				autoChip = Kit.chip({
					parent = row,
					text = if hasAuto then "🔁 Auto Open" else `🔁 Auto Open {Theme.emoji("lock")}`,
					color = C.success,
					selected = isAutoHere(view),
					height = 42,
					layoutOrder = 2,
					onToggle = function(on)
						if not hasAuto then
							autoChip.set(false)
							buyPass(SETTINGS.autoPassKey, "Auto Open")
							return
						end
						if on and not unlocked then
							autoChip.set(false)
							Kit.toast(WorldLock.eggLockText(view.id, true), "warning")
							return
						end
						ctx.callController("DrawUIController", "setAutoOpen", on, view.id)
						if on then
							Kit.toast(`Auto Open: {view.displayName}`, "info", 2)
							closeDialog()
						end
					end,
				})
				Kit.tooltip(
					autoChip.frame,
					if hasAuto
						then "Kauft dieses Ei immer wieder (stoppt bei zu wenig Geld oder vollem Inventar)."
						else "Mit dem Gamepass Auto Open kauft das Spiel dieses Ei automatisch immer wieder."
				)
			end,
			onConfirm = function()
				dialog = nil
				buy(view, 1)
			end,
			onCancel = function()
				dialog = nil
			end,
		})

		local entry = { eggId = view.id, handle = handle }
		entry.refresh = function()
			unlocked = isUnlocked(state.view)
			handle.setMessage(table.concat(infoLines(), "\n"))
			handle.setConfirmEnabled(canBuy(1))
			Kit.setButton(handle.confirmButton, {
				text = if unlocked then `Öffnen · {priceShort(state.view)}` else `{Theme.emoji("lock")} Gesperrt`,
			})
			if tripleButton and hasTriple() then
				Kit.setButton(tripleButton, { text = `×3 · {priceShort(state.view, 3)}`, enabled = canBuy(3) })
			end
			if autoChip then
				autoChip.set(isAutoHere(view))
			end
		end
		dialog = entry

		-- Chancen fehlen (alter Server, Ersatz-Liste): einzeln holen; bis dahin kein Kauf
		if type(view.odds) ~= "table" then
			task.spawn(function()
				local fresh = fetchOdds(view.id)
				if dialog ~= entry then
					return
				end
				if fresh and type(fresh.odds) == "table" then
					state.view = fresh
					price = tonumber(fresh.price) or price
					if box and box.Parent then
						fillDialogList(box, fresh)
					end
				elseif box and box.Parent then
					Kit.clear(box)
					line(box, "Die Chancen konnten nicht geladen werden. Ohne Chancen kein Kauf. Versuch es gleich nochmal.", 1, C.warning, true)
				end
				entry.refresh()
			end)
		end
	end

	---------------------------------------------------------------------------
	-- Kacheln
	---------------------------------------------------------------------------

	--- Knopf, Fehlbetrag, Sperre und Auto-Marke einer Kachel nach dem aktuellen Stand setzen (ohne Neuaufbau).
	local function paintTile(entry)
		local view = entry.view
		local price = tonumber(view.price) or 0
		local balance = balanceOf(view.currency)
		local unlocked = isUnlocked(view)
		local affordable = unlocked and balance >= price
		Kit.setButton(entry.button, {
			text = if unlocked then priceShort(view) else `{Theme.emoji("lock")} {WorldLock.eggLockShort(view.id)}`,
			-- grün = Kauf mit Spielwährung; nicht leistbar/gesperrt grau (Klick öffnet trotzdem das Ei-Fenster)
			style = if affordable then "success" else "secondary",
		})
		if not unlocked then
			entry.missing.Text = WorldLock.eggLockText(view.id)
			entry.missing.TextColor3 = C.warning
		elseif not affordable then
			entry.missing.Text = `Dir fehlen {currencyEmoji(view.currency)} {Kit.fmt.large(price - balance)}`
			entry.missing.TextColor3 = SETTINGS.missingColor
		else
			entry.missing.Text = ""
		end
		entry.tile.BackgroundColor3 = if unlocked then C.panel else C.panelDark
		entry.auto.Visible = isAutoHere(view)
	end

	local function tile(parent, view, order: number)
		local special = view.kind == "Special"
		local color = view.color or C.pink
		local iconSize = if compact then SETTINGS.iconCompact else SETTINGS.icon
		local frame = Kit.new("Frame", {
			Name = "Egg_" .. tostring(view.id),
			LayoutOrder = order,
			BackgroundColor3 = C.panel,
			BackgroundTransparency = 0,
			corner = Theme.corner.m,
			stroke = if special
				then { color = C.gold, thickness = SETTINGS.specialStroke }
				else { color = C.stroke, thickness = Theme.strokeWidth.thin },
			gradient = Theme.gradients.panel,
		}, parent)
		-- Marke oben links: Art ("Münzen", "Fossil") bzw. Schild "SPECIAL" in Gold
		local tag = Kit.new("TextLabel", {
			Name = "Kind",
			Position = UDim2.fromOffset(6, 6),
			Size = UDim2.fromOffset(if compact then 64 else 76, 22),
			BackgroundColor3 = if special then C.gold elseif view.currency == "Coins" then C.currency else C.purple,
			BackgroundTransparency = 0,
			Text = SETTINGS.kindTags[view.kind] or "Ei",
			Font = Theme.font.title,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
			corner = Theme.corner.round,
			stroke = { color = C.outline, thickness = 2 },
			gradient = Theme.gradients.button,
			pad = { l = 6, r = 6, t = 2, b = 2 },
			textStroke = { color = C.outline },
		}, frame)
		Kit.new("UITextSizeConstraint", { MaxTextSize = Theme.textSize.small, MinTextSize = 9 }, tag)
		-- Marke "AUTO" (Auto Open läuft an diesem Ei), unten links neben dem "%"-Knopf versteckt
		local auto = Kit.new("TextLabel", {
			Name = "Auto",
			Position = UDim2.fromOffset(6, 32),
			Size = UDim2.fromOffset(if compact then 52 else 60, 20),
			BackgroundColor3 = C.success,
			BackgroundTransparency = 0,
			Text = "🔁 AUTO",
			Font = Theme.font.title,
			TextScaled = true,
			ZIndex = 3,
			Visible = false,
			corner = Theme.corner.round,
			stroke = { color = C.outline, thickness = 1.5 },
			textStroke = { color = C.outline },
		}, frame)
		Kit.new("UITextSizeConstraint", { MaxTextSize = Theme.textSize.tiny + 1, MinTextSize = 8 }, auto)
		-- Ei-Kreis in der Schalenfarbe (Platzhalter, bis echte Ei-Bilder da sind)
		local circle = Kit.new("Frame", {
			Name = "IconCircle",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 8),
			Size = UDim2.fromOffset(iconSize, iconSize),
			BackgroundColor3 = color,
			BackgroundTransparency = 0,
			corner = Theme.corner.round,
			stroke = { color = if special then C.gold else C.outline, thickness = Theme.strokeWidth.button },
			gradient = Theme.sequence(Color3.new(1, 1, 1), view.accent or color),
		}, frame)
		Kit.icon({
			parent = circle,
			emoji = "🥚",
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
			Text = tostring(view.displayName),
			Font = Theme.font.title,
			TextSize = nameSize,
			TextScaled = true,
			TextColor3 = if special then C.gold else C.text,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
			textStroke = { color = C.outline, thickness = 1.5 },
		}, frame)
		Kit.new("UITextSizeConstraint", { MaxTextSize = nameSize, MinTextSize = 11 }, nameLabel)
		y += 22
		local count = #contentsOf(view)
		local info = Kit.new("TextLabel", {
			Name = "Info",
			Position = UDim2.fromOffset(8, y),
			Size = UDim2.new(1, -16, 0, 20),
			Text = `{Theme.emoji("luck")} {Kit.fmt.mult(view.luckMultiplier or 1)} · {count} Arten`,
			Font = Theme.font.bold,
			TextSize = Theme.textSize.body,
			TextScaled = true,
			TextColor3 = C.text,
			TextXAlignment = Enum.TextXAlignment.Center,
		}, frame)
		Kit.new("UITextSizeConstraint", { MaxTextSize = Theme.textSize.body, MinTextSize = 10 }, info)
		Kit.outline(info)
		y += 20
		local capMultiplier = tonumber(view.capMultiplier) or 1
		Kit.new("TextLabel", {
			Name = "Cap",
			Position = UDim2.fromOffset(8, y),
			Size = UDim2.new(1, -16, 0, 16),
			Text = if special then "✨ Secret möglich" elseif capMultiplier > 1 then `✨ Höchstwerte {Kit.fmt.mult(capMultiplier)}` else "",
			Font = Theme.font.bold,
			TextSize = Theme.textSize.small,
			TextColor3 = C.warning,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, frame)
		local buttonHeight = if compact then SETTINGS.buttonHeightCompact else SETTINGS.buttonHeight
		local missing = Kit.new("TextLabel", {
			Name = "Missing",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -(8 + buttonHeight + 2)),
			Size = UDim2.new(1, -12, 0, 30),
			Text = "",
			Font = Theme.font.bold,
			TextSize = Theme.textSize.small,
			TextScaled = true,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Bottom,
		}, frame)
		Kit.new("UITextSizeConstraint", { MaxTextSize = Theme.textSize.small, MinTextSize = 9 }, missing)
		local button = Kit.button({
			parent = frame,
			name = "Buy",
			text = " ",
			style = "success",
			size = UDim2.new(1, -16, 0, buttonHeight),
			position = UDim2.new(0.5, 0, 1, -8),
			anchor = Vector2.new(0.5, 1),
			textSize = Theme.textSize.body + 1,
			onClick = function()
				openDialog(view)
			end,
		})
		Kit.tooltip(button, function()
			if not isUnlocked(view) then
				return WorldLock.eggLockText(view.id, true)
			end
			return `{currencyEmoji(view.currency)} {Kit.fmt.int(tonumber(view.price) or 0)} {currencyName(view.currency)} – Chancen und Inhalt ansehen`
		end)
		local odds = Kit.button({
			parent = frame,
			name = "Odds",
			text = "%",
			style = "info",
			size = UDim2.fromOffset(40, 40),
			position = UDim2.new(1, -6, 0, 6),
			anchor = Vector2.new(1, 0),
			round = true,
			textSize = Theme.textSize.large,
			zIndex = 3,
			onClick = function()
				openDialog(view)
			end,
		})
		Kit.tooltip(odds, "Chancen und Inhalt ansehen")
		local entry = { view = view, tile = frame, button = button, missing = missing, auto = auto }
		table.insert(tiles, entry)
		paintTile(entry)
		return frame
	end

	---------------------------------------------------------------------------
	-- Reiter
	---------------------------------------------------------------------------

	--- Kopf: Zeitalter-Chips, Fortschritt, Knopf "Trainer & Boss".
	local function header(list, age: string)
		local box = Kit.new("Frame", {
			Name = "Ages",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 0,
			BackgroundColor3 = C.panelDark,
			BackgroundTransparency = 0,
			corner = Theme.corner.m,
			stroke = { color = C.stroke },
			pad = 8,
			list = { dir = "V", gap = 6 },
		}, list)
		local row = Kit.new("Frame", {
			Name = "Chips",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 1,
			list = { dir = "H", gap = 6, va = "Center", wrap = true },
		}, box)
		local chips = {}
		for index, ageId in Eggs.ageOrder do
			local id = ageId
			local open = isAgeOpen(id)
			chips[id] = Kit.chip({
				parent = row,
				text = if open then id else `{id} {Theme.emoji("lock")}`,
				color = SETTINGS.ageColors[id],
				selected = id == age,
				height = SETTINGS.ageChipHeight,
				layoutOrder = index,
				onToggle = function()
					for otherId, chip in chips do
						chip.set(otherId == id)
					end
					if selectedAge ~= id then
						selectedAge = id
						hooks.rerender(false)
					end
				end,
			})
			if not open then
				Kit.tooltip(chips[id].frame, WorldLock.lockedLong(id))
			end
		end
		local progressRow = Kit.new("Frame", {
			Name = "Progress",
			Size = UDim2.new(1, 0, 0, 40),
			LayoutOrder = 2,
		}, box)
		local buttonWidth = if compact then 160 else 190
		local progress = Kit.new("TextLabel", {
			Name = "Text",
			Size = UDim2.new(1, -(buttonWidth + 8), 1, 0),
			Text = `{Theme.emoji("battle")} {WorldLock.progressText(age)}`,
			Font = Theme.font.title,
			TextSize = Theme.textSize.body + 1,
			TextScaled = true,
			TextColor3 = C.text,
			TextXAlignment = Enum.TextXAlignment.Left,
			textStroke = { color = C.outline, thickness = 1.5 },
		}, progressRow)
		Kit.new("UITextSizeConstraint", { MaxTextSize = Theme.textSize.body + 1, MinTextSize = 10 }, progress)
		local nextStep = WorldLock.nextFight(age)
		if nextStep ~= nil then
			Kit.tooltip(progress, `Nächster Kampf: {WorldLock.fightLabel(age, nextStep, true)}. Trainer öffnen neue Eier, der Boss das nächste Zeitalter.`)
		end
		Kit.button({
			parent = progressRow,
			name = "Trainer",
			text = `{Theme.emoji("battle")} Trainer & Boss`,
			style = "primary",
			width = buttonWidth,
			height = 38,
			anchor = Vector2.new(1, 0.5),
			position = UDim2.new(1, 0, 0.5, 0),
			textSize = Theme.textSize.body,
			onClick = function()
				local opened = ctx.callController("BattleUIController", "openTrainer", age)
				if not opened then
					Kit.toast("Die Kampf-Arena ist gerade nicht erreichbar.", "warning")
				end
			end,
		})
	end

	local handle = {}

	--- Wunsch aus Shop.open: Zeitalter wählen, Ei-Fenster öffnen (nach dem Laden).
	function handle.focus(args)
		if type(args) ~= "table" then
			return
		end
		local egg = if type(args.egg) == "string" then Eggs.get(args.egg) else nil
		if egg ~= nil then
			selectedAge = egg.age
			pendingEgg = egg.id
		elseif type(args.age) == "string" and Eggs.ageIndex(args.age) ~= nil then
			selectedAge = args.age
		end
	end

	--- Beim Öffnen des Shops: neu laden (Preise, offen/gesperrt, Glück).
	function handle.invalidate()
		cache = nil
		failed = false
	end

	function handle.render(list)
		table.clear(tiles)
		if cache == nil and not failed and not loading then
			load()
		end
		local age = currentAge()
		header(list, age)
		local luckText = if cache and type(cache.luckText) == "string" then cache.luckText else nil
		Kit.label({
			parent = list,
			text = if luckText
				then `{Theme.emoji("luck")} Dein Glück: {luckText}   ·   1 Ei = 1 Dino. Eier kosten Münzen oder Fossilien, kein Robux.`
				else "🥚 1 Ei = 1 Dino. Eier kosten Münzen oder Fossilien, kein Robux.",
			textSize = Theme.textSize.small + 1,
			bold = true,
			color = C.textDim,
			layoutOrder = 1,
		})
		if cache == nil and failed then
			Kit.label({
				parent = list,
				text = "Die Eier konnten gerade nicht vom Server geladen werden. Chancen holt das Ei-Fenster einzeln.",
				textSize = Theme.textSize.small,
				bold = true,
				color = C.warning,
				layoutOrder = 2,
			})
		end
		local cell = if compact
			then Vector2.new(SETTINGS.tileWidthCompact, SETTINGS.tileHeightCompact)
			else Vector2.new(SETTINGS.tileWidth, SETTINGS.tileHeight)
		local grid = Kit.new("Frame", {
			Name = "Eggs_" .. age,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 3,
			grid = { cell = cell, gap = SETTINGS.tileGap, ha = "Center" },
			pad = { l = 3, r = 3, t = 3, b = 3 },
		}, list)
		local views = eggsOfAge(age)
		for index, view in views do
			tile(grid, view, index)
		end
		-- Ei-Fenster aus dem Prompt / DrawUIController.open(eggId): erst mit Server-Daten (Chancen), sonst Ersatz
		if pendingEgg ~= nil and (cache ~= nil or failed) then
			local wanted = pendingEgg
			pendingEgg = nil
			for _, view in views do
				if view.id == wanted then
					task.defer(openDialog, view)
					break
				end
			end
		end
	end

	--- Knöpfe nach Kontostand / Auto Open / Freischaltung neu setzen (ohne Neuaufbau).
	function handle.paint()
		for _, entry in tiles do
			if entry.button.Parent ~= nil then
				paintTile(entry)
			end
		end
		if dialog and dialog.refresh then
			pcall(dialog.refresh)
		end
	end

	function handle.closeDialog()
		closeDialog()
	end

	-- Auto Open an/aus (Server): Marken und Ei-Fenster nachziehen (DrawUIController hat den Zustand dann schon).
	Remotes.listen("Draw", "AutoOpenState", function()
		task.delay(0.1, handle.paint)
	end)
	Remotes.listen("Draw", "State", function()
		task.delay(0.1, handle.paint)
	end)
	-- Trainer besiegt / Rebirth: Eier gehen auf oder zu -> Server-Liste neu laden (gebündelt)
	WorldLock.onChanged(function()
		reloadToken += 1
		local mine = reloadToken
		task.delay(SETTINGS.reloadDelaySeconds, function()
			if mine ~= reloadToken then
				return
			end
			if isShown() then
				load()
				hooks.rerender(true)
			else
				cache = nil
			end
		end)
	end)

	return handle
end

return EggShop
