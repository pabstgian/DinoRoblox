--!nonstrict
--[[
	MenuController/EggShop.luau – Eier-Reiter im Store (Umbau "Eier statt Packs" 09.12.2026; Neubau Phase 2 Agent STORE).

	28 Eier: 4 Zeitalter × 7 (Platz 1–4 Münzen, 5–6 Fossilien, 7 Spezial-Ei), Daten in Config/Eggs.luau. Neuer Stil
	(UIStyle/Kit, UIStyle/Screens/Store/Parts):
	  - oben ein Feld mit den 4 Zeitaltern als Bonbon-Knöpfe (gesperrte mit 🔒), dem Fortschritt ("Kreide · Trainer 2/3")
	    und dem Knopf "Trainer & Boss" (BattleUIController.openTrainer)
	  - je Zeitalter 7 Ei-Kacheln: Band (Münzen/Fossil/SPECIAL), runder "%"-Knopf, Ei-Kreis in den Ei-Farben, Name,
	    Glück ×, Arten, Preis-Knopf in der richtigen Währung, "Dir fehlen …" bzw. was das Ei öffnet
	    (WorldLock.eggLockShort/eggLockText). Spezial-Ei mit Goldrand. Läuft Auto Open, trägt die Kachel "AUTO".
	  - Klick auf Preis oder "%" öffnet das Ei-Fenster (Parts.sheet, Band "dialogs"): Chancen pro Ei mit dem eigenen
	    Glück (vor dem Kauf), Inhalt als Dino-Karten (Kit.card, nach Seltenheit), Varianten (Spezial-Ei), unten
	    "Öffnen" ×1, ×3 (nur mit Triple Open, sonst Kauf-Angebot) und Auto Open (ohne Pass: Kauf-Angebot).
	    Gesperrte Eier zeigen Chancen und Inhalt, aber keinen Kauf.
	Eier kosten Münzen oder Fossilien (kein Robux). Der Server prüft alles (Draw.BuyPack).

	Remotes (Vertrag mit DrawService, Brief "Eier statt Packs"):
	    Draw.GetPacks()        -> { eggs = { EggView }, packs = (gleich), ages = { { id, open, step } }, currencyNames,
	                              tripleOpen, luckText?, coins?, fossils? }
	    Draw.GetOdds(eggId)    -> EggView (wenn GetPacks keine Chancen hatte)
	    Draw.BuyPack(eggId, count?)   count 1 oder 3
	    EggView = { id, age, tier, slot, kind, displayName, currency, price, unlocked, unlockStep, luckMultiplier,
	                capMultiplier, odds = { [rarityId] = { p, oneIn, capped } }, pool = { { dinoId, name, rarity } },
	                variants = { [variantId] = p } }
	Auto Open und Gamepässe: DrawUIController.getState() / setAutoOpen(on, eggId); Gamepass-Kauf über ctx.purchase.

	    local eggs = EggShop.new(ctx, { isShown = fn() -> bool, rerender = fn(keepScroll) })
	    eggs.openEgg(eggId?, age?) öffnet nur das Ei-Fenster (lädt Chancen frisch); ohne eggId das erste Ei des
	                              Zeitalters. Seit 10.12.2026 der einzige Weg im Spiel: der Store hat keinen Eier-Reiter mehr.
	    eggs.focus(args)          args aus Shop.open: { age?, egg? } (Ei-Prompt, DrawUIController.open)
	    eggs.render(list, width)  Inhalt des Reiters in die Scroll-Liste bauen (width = Listenbreite)
	    eggs.paint()              Knöpfe nach Kontostand / Auto Open neu setzen (ohne Neuaufbau)
	    eggs.invalidate()         beim Öffnen des Stores: Liste neu laden
	    eggs.closeDialog()
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Eggs = require(ConfigFolder:WaitForChild("Eggs") :: ModuleScript)

local Client = script.Parent.Parent.Parent
local UIStyle = Client:WaitForChild("UIStyle")
local UI = require(UIStyle:WaitForChild("Kit") :: ModuleScript)
local Parts = require(UIStyle:WaitForChild("Screens"):WaitForChild("Store"):WaitForChild("Parts") :: ModuleScript)
local Style = UI.Theme

local localPlayer = Players.LocalPlayer

-- Offene Werte (Standard, leicht änderbar). Virtuelle Pixel.
local SETTINGS = {
	--- Kacheln (Breite, Höhe; kompakt = Handy quer) und Abstand.
	tileWidth = 188,
	tileHeight = 252,
	tileWidthCompact = 172,
	tileHeightCompact = 214,
	tileGap = 12,
	egg = 76,
	eggCompact = 56,
	buttonHeight = 48,
	buttonHeightCompact = 42,
	--- Zeitalter-Knöpfe oben.
	ageButton = Vector2.new(130, 42),
	ageButtonCompact = Vector2.new(104, 36),
	ageColors = { Trias = "amber", Jura = "confirm", Kreide = "info", Eiszeit = "robux" },
	--- Ei-Fenster (Parts.sheet) und die Inhalts-Karten darin.
	dialogWidth = 680,
	dialogHeight = 540,
	contentCard = Vector2.new(96, 118),
	contentCardCompact = Vector2.new(76, 94),
	--- Band oben links und Text im Ei-Fenster.
	kindTags = { Coins = "MÜNZEN", Fossils = "FOSSIL", Special = "SPECIAL" },
	kindColors = { Coins = "confirm", Fossils = "info", Special = "amber" },
	kindNames = { Coins = "Münzen-Ei", Fossils = "Fossil-Ei", Special = "Spezial-Ei" },
	--- Nach einer Änderung von AgeProgress/UnlockedEggs so lange warten, dann neu laden (Sekunden, bündelt Änderungen).
	reloadDelaySeconds = 0.4,
	--- Gamepass-Schlüssel (Config/Monetization).
	triplePassKey = "TripleOpen",
	autoPassKey = "AutoOpen",
}

local EggShop = {}

function EggShop.new(ctx, hooks)
	local Kit = ctx.Kit -- alter Kit: Formatierung (Kit.fmt), Meldungen (Kit.toast), Dino-Namen
	local State = ctx.State
	local Remotes = ctx.Remotes
	local WorldLock = ctx.WorldLock
	local Dinos = ctx.Config.Dinos
	local Rarities = ctx.Config.Rarities

	local cache = nil -- Antwort von Draw.GetPacks
	local loading = false
	local failed = false
	local reloadQueued = false
	local selectedAge: string? = nil -- nil = aktuelles Zeitalter (WorldLock.currentAge)
	local pendingEgg: string? = nil -- Ei-Fenster öffnen, sobald die Liste da ist
	local tiles = {}
	local dialog = nil -- offenes Ei-Fenster { eggId, sheet, refresh }
	local reloadToken = 0
	local afterLoad = {} -- Aufrufe, sobald Draw.GetPacks geantwortet hat (openEgg)

	local function isShown(): boolean
		return hooks.isShown() == true
	end

	local function compact(): boolean
		return UI.isCompact()
	end

	---------------------------------------------------------------------------
	-- Daten
	---------------------------------------------------------------------------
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

	local function currencyIcon(currency: string?): string
		return if currency == "Coins" then "coins" else "currency"
	end

	local function currencyEmoji(currency: string?): string
		return if currency == "Coins" then "💰" else "🦴"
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
		return Style.abbreviate((tonumber(view.price) or 0) * (count or 1))
	end

	local function isAutoHere(view): boolean
		local s = drawState()
		return s.autoOpen == true and s.autoEgg == view.id
	end

	--- Inhalt eines Eis: { { dinoId, name, rarity } } vom Server, sonst aus Config/Eggs + Dinos. Sortiert nach Seltenheit.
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
		table.sort(result, function(a, b)
			local oa, ob = Style.rarity(a.rarity).order, Style.rarity(b.rarity).order
			if oa ~= ob then
				return oa < ob
			end
			return a.name < b.name
		end)
		return result
	end

	---------------------------------------------------------------------------
	-- Laden
	---------------------------------------------------------------------------
	local load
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
			local waiting = afterLoad
			afterLoad = {}
			for _, fn in waiting do
				task.spawn(fn)
			end
			if reloadQueued then
				reloadQueued = false
				load()
			end
		end)
	end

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

	--- Chancen-Zeilen für Parts.oddsTable: Seltenheit, Prozent, "1 zu N" (✨ = Höchstwert greift).
	local function oddsRowsOf(view)
		local rows = {}
		for key, entry in view.odds do
			local rarityId = if type(entry) == "table" and type(entry.id) == "string" then entry.id else key
			local p = if type(entry) == "table" then tonumber(entry.p or entry.probability) else tonumber(entry)
			local def = if type(rarityId) == "string" and Rarities then Rarities.byId[rarityId] else nil
			local drawable = def == nil or def.drawable ~= false
			if type(rarityId) == "string" and p and p > 0 and drawable then
				local oneInValue = if type(entry) == "table" then tonumber(entry.oneIn) else nil
				local oneIn = if oneInValue and oneInValue > 0 then `1 zu {Kit.fmt.int(math.floor(oneInValue + 0.5))}` else Kit.fmt.oneIn(p)
				local capped = type(entry) == "table" and entry.capped == true
				table.insert(rows, {
					id = rarityId,
					name = Style.rarity(rarityId).name,
					values = { Kit.fmt.percent(p), if capped then `{oneIn} ✨` else oneIn },
					highlight = if capped then 2 else nil,
				})
			end
		end
		table.sort(rows, function(a, b)
			return Style.rarity(a.id).order < Style.rarity(b.id).order
		end)
		return rows
	end

	--- Inhalt als Dino-Karten (Raster, wächst mit).
	local function contentGrid(list, view, order: number)
		local size = if compact() then SETTINGS.contentCardCompact else SETTINGS.contentCard
		local grid: Frame = UI.new("Frame", {
			Name = "Contents",
			Size = UDim2.new(1, -4, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = order,
			grid = { cell = size, gap = 8, ha = "Center" },
			pad = { t = 10, b = 10 },
		}, list)
		for index, entry in contentsOf(view) do
			local card = UI.card({
				parent = grid,
				size = size,
				layoutOrder = index,
				item = { uid = view.id .. "_" .. entry.dinoId, dinoId = entry.dinoId, name = entry.name, rarity = entry.rarity },
			})
			Parts.fitRarity(card)
		end
	end

	local function variantLines(list, view, order: number): number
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
		Parts.line(list, "Varianten (pro Ei)", order, { title = true, color = Style.colors.accent, size = 20 })
		order += 1
		for _, row in rows do
			local v = Style.variant(row.id)
			Parts.line(list, `{v and v.symbol or "•"} {v and v.name or row.id}: {Kit.fmt.oneIn(row.p)}`, order, {
				color = if v then v.color:Lerp(Style.colors.white, 0.35) else nil,
			})
			order += 1
		end
		return order
	end

	local function fillDialog(list, view, unlocked: boolean)
		UI.clear(list)
		local order = 1
		local price = tonumber(view.price) or 0
		local balance = balanceOf(view.currency)
		Parts.line(list, `{view.age} · {SETTINGS.kindNames[view.kind] or "Ei"} · 1 Dino pro Ei`, order, { color = Style.colors.textDim })
		order += 1
		Parts.line(
			list,
			`Preis: {currencyEmoji(view.currency)} {Kit.fmt.int(price)} {currencyName(view.currency)}  ·  Du hast {Kit.fmt.large(balance)}`,
			order,
			{ size = Style.textSize.body + 1 }
		)
		order += 1
		if not unlocked then
			Parts.line(list, `🔒 {WorldLock.eggLockText(view.id, true)}`, order, { color = Style.buttons.deny.top, title = true, size = 20 })
			order += 1
		elseif balance < price then
			Parts.line(list, `Dir fehlen {currencyEmoji(view.currency)} {Kit.fmt.large(price - balance)}`, order, {
				color = Style.buttons.deny.top,
			})
			order += 1
		end
		local luckText = if cache and type(cache.luckText) == "string" then cache.luckText else nil
		Parts.line(
			list,
			if luckText
				then `🍀 Dein Glück: {luckText}  ·  Ei {Kit.fmt.mult(view.luckMultiplier or 1)}`
				else `🍀 Glück dieses Eis: {Kit.fmt.mult(view.luckMultiplier or 1)}`,
			order,
			{ color = Style.colors.luck, title = true, size = 20 }
		)
		order += 1
		Parts.line(list, "Chance pro Ei (mit deinem Glück)", order, { color = Style.colors.accent, title = true, size = 22 })
		order += 1
		if type(view.odds) == "table" then
			order = Parts.oddsTable(list, oddsRowsOf(view), { "Chance", "1 zu …" }, order)
			if (tonumber(view.capMultiplier) or 1) > 1 then
				Parts.line(list, `✨ Höchstwerte {Kit.fmt.mult(view.capMultiplier)}: seltene Dinos können hier öfter kommen.`, order, {
					color = Style.colors.accent,
					size = Style.textSize.small + 1,
				})
				order += 1
			end
		else
			Parts.line(list, "Chancen werden geladen …", order, { color = Style.colors.textDim })
			order += 1
		end
		local contents = contentsOf(view)
		Parts.line(list, `Inhalt ({#contents} Arten)`, order, { color = Style.colors.accent, title = true, size = 22 })
		order += 1
		contentGrid(list, view, order)
		order += 1
		variantLines(list, view, order)
	end

	local function closeDialog()
		if dialog then
			local old = dialog
			dialog = nil
			pcall(old.sheet.close)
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

	local function openDialog(view)
		closeDialog()
		local state = { view = view, unlocked = isUnlocked(view) }
		local entry = { eggId = view.id }

		local function canBuy(count: number): boolean
			local v = state.view
			return state.unlocked and type(v.odds) == "table" and balanceOf(v.currency) >= (tonumber(v.price) or 0) * count
		end

		local footer = {
			{
				name = "Open",
				text = "Öffnen " .. priceShort(view),
				icon = currencyIcon(view.currency),
				color = "confirm",
				size = Vector2.new(if compact() then 170 else 210, Style.sizes.buttonHeight),
				onClick = function(sheet)
					if canBuy(1) then
						dialog = nil
						sheet.close()
						buy(state.view, 1)
					end
				end,
			},
			{
				name = "Triple",
				text = if hasTriple() then "×3 " .. priceShort(view, 3) else "×3 🔒",
				color = if hasTriple() then "confirm" else "robux",
				size = Vector2.new(if compact() then 130 else 170, Style.sizes.buttonHeight),
				onClick = function(sheet)
					if not hasTriple() then
						buyPass(SETTINGS.triplePassKey, "Triple Open")
					elseif canBuy(3) then
						dialog = nil
						sheet.close()
						buy(state.view, 3)
					end
				end,
			},
			{
				name = "Auto",
				text = "Auto",
				icon = "rebirth",
				color = "info",
				size = Vector2.new(if compact() then 120 else 150, Style.sizes.buttonHeight),
				onClick = function(sheet)
					local s = drawState()
					if s.hasAutoOpen ~= true then
						buyPass(SETTINGS.autoPassKey, "Auto Open")
						return
					end
					local on = not isAutoHere(state.view)
					if on and not state.unlocked then
						Kit.toast(WorldLock.eggLockText(state.view.id, true), "warning")
						return
					end
					ctx.callController("DrawUIController", "setAutoOpen", on, state.view.id)
					if on then
						Kit.toast(`Auto Open: {state.view.displayName}`, "info", 2)
						dialog = nil
						sheet.close()
					end
				end,
			},
		}
		local sheet = Parts.sheet({
			name = "Egg",
			title = view.displayName,
			icon = "🥚",
			family = if view.kind == "Special" then "progress" else "economy",
			size = Vector2.new(SETTINGS.dialogWidth, SETTINGS.dialogHeight),
			footer = footer,
			onClose = function()
				if dialog == entry then
					dialog = nil
				end
			end,
		})
		entry.sheet = sheet

		entry.refresh = function()
			state.unlocked = isUnlocked(state.view)
			local buttons = sheet.buttons
			local open, triple, auto = buttons[1], buttons[2], buttons[3]
			if open then
				open.setText(if state.unlocked then "Öffnen " .. priceShort(state.view) else "🔒 Gesperrt")
				open.setEnabled(canBuy(1))
			end
			if triple and hasTriple() then
				triple.setText("×3 " .. priceShort(state.view, 3))
				triple.setEnabled(canBuy(3))
			end
			if auto then
				local s = drawState()
				if s.hasAutoOpen ~= true then
					auto.setText("Auto 🔒")
					auto.setColor("robux")
				else
					local here = isAutoHere(state.view)
					auto.setText(if here then "Auto: an" else "Auto")
					auto.setColor(if here then "confirm" else "info")
				end
			end
			fillDialog(sheet.list, state.view, state.unlocked)
		end
		dialog = entry
		entry.refresh()

		-- Chancen fehlen (alter Server, Ersatz-Liste): einzeln holen; bis dahin kein Kauf
		if type(view.odds) ~= "table" then
			task.spawn(function()
				local fresh = fetchOdds(view.id)
				if dialog ~= entry then
					return
				end
				if fresh and type(fresh.odds) == "table" then
					state.view = fresh
					entry.refresh()
				else
					UI.clear(sheet.list)
					Parts.line(sheet.list, "Die Chancen konnten nicht geladen werden. Ohne Chancen kein Kauf. Versuch es gleich nochmal.", 1, {
						color = Style.colors.accent,
					})
				end
			end)
		end
	end

	---------------------------------------------------------------------------
	-- Kacheln
	---------------------------------------------------------------------------
	local function paintTile(entry)
		local view = entry.view
		local price = tonumber(view.price) or 0
		local balance = balanceOf(view.currency)
		local unlocked = isUnlocked(view)
		local affordable = unlocked and balance >= price
		if unlocked then
			entry.button.setText(priceShort(view))
		else
			entry.button.setText("Locked")
		end
		-- Währungs-Icon nur zeigen, wenn das Ei offen ist (bei "Locked" ohne Icon)
		local content = entry.button.label and entry.button.label.Parent
		local icon = content and content:FindFirstChild("Icon")
		if icon then
			icon.Visible = unlocked
		end
		-- grün = leistbar; sonst grau (Klick öffnet trotzdem das Ei-Fenster)
		entry.button.setColor(if affordable then "confirm" else "inactive")
		if not unlocked then
			entry.missing.Text = WorldLock.eggLockText(view.id)
			entry.missing.TextColor3 = Style.buttons.deny.top
		elseif not affordable then
			entry.missing.Text = `Dir fehlen {currencyEmoji(view.currency)} {Kit.fmt.large(price - balance)}`
			entry.missing.TextColor3 = Style.buttons.deny.top
		else
			entry.missing.Text = ""
		end
		entry.shade.Visible = not unlocked
		entry.auto.Visible = isAutoHere(view)
	end

	local function tile(parent, view, order: number)
		local c = compact()
		local special = view.kind == "Special"
		local w = if c then SETTINGS.tileWidthCompact else SETTINGS.tileWidth
		local h = if c then SETTINGS.tileHeightCompact else SETTINGS.tileHeight
		local eggSize = if c then SETTINGS.eggCompact else SETTINGS.egg
		local frame: Frame = UI.new("Frame", {
			Name = "Egg_" .. tostring(view.id),
			LayoutOrder = order,
			BackgroundColor3 = Style.colors.white,
			BackgroundTransparency = 0,
			ZIndex = 2,
			corner = Style.corner.card + 2,
			stroke = {
				color = if special then Style.colors.level else Style.colors.outline,
				thickness = if special then Style.stroke.panel else Style.stroke.card,
			},
			gradient = { top = Style.colors.panelTop, bottom = Style.colors.panelBottom },
		}, parent)
		UI.studs(frame, w, h, Style.studs.transparency, 2)
		-- Band oben links
		local tag: Frame = UI.new("Frame", {
			Name = "Kind",
			Position = UDim2.fromOffset(8, 8),
			Size = UDim2.fromOffset(if c then 66 else 78, 22),
			BackgroundColor3 = Style.colors.white,
			BackgroundTransparency = 0,
			ZIndex = 5,
			corner = Style.corner.round,
			stroke = { color = Style.colors.outline, thickness = 2 },
			gradient = Style.buttons[SETTINGS.kindColors[view.kind] or "info"],
		}, frame)
		local tagText = UI.text({
			Name = "Text",
			text = SETTINGS.kindTags[view.kind] or "EI",
			font = "title",
			size = Style.textSize.small,
			Size = UDim2.new(1, -8, 1, 0),
			Position = UDim2.fromOffset(4, 0),
			TextScaled = true,
			ZIndex = 6,
		}, tag)
		local tagLimit = Instance.new("UITextSizeConstraint")
		tagLimit.MaxTextSize = Style.textSize.small
		tagLimit.MinTextSize = 8
		tagLimit.Parent = tagText
		-- AUTO (Auto Open läuft an diesem Ei)
		local auto: Frame = UI.new("Frame", {
			Name = "Auto",
			Position = UDim2.fromOffset(8, 34),
			Size = UDim2.fromOffset(56, 20),
			BackgroundColor3 = Style.colors.white,
			BackgroundTransparency = 0,
			ZIndex = 5,
			Visible = false,
			corner = Style.corner.round,
			stroke = { color = Style.colors.outline, thickness = 2 },
			gradient = Style.buttons.confirm,
		}, frame)
		UI.text({ Name = "Text", text = "AUTO", font = "title", size = Style.textSize.tiny, Size = UDim2.fromScale(1, 1), ZIndex = 6 }, auto)
		-- "%" (Chancen und Inhalt)
		UI.button({
			name = "Odds",
			text = "%",
			color = "info",
			round = true,
			size = Vector2.new(if c then 36 else 40, if c then 36 else 40),
			anchor = Vector2.new(1, 0),
			position = UDim2.new(1, -6, 0, 6),
			parent = frame,
			zIndex = 6,
			onClick = function()
				openDialog(view)
			end,
		})
		-- Ei-Kreis in den Farben des Eis (Platzhalter, bis echte Ei-Bilder da sind)
		local circle: Frame = UI.new("Frame", {
			Name = "EggCircle",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, if c then 14 else 18),
			Size = UDim2.fromOffset(eggSize, eggSize),
			BackgroundColor3 = Style.colors.white,
			BackgroundTransparency = 0,
			ZIndex = 3,
			corner = Style.corner.round,
			stroke = { color = if special then Style.colors.level else Style.colors.outline, thickness = Style.stroke.button },
			gradient = { top = Style.colors.white:Lerp(view.color or Style.colors.accent, 0.45), bottom = view.accent or view.color or Style.colors.accent },
		}, frame)
		UI.icon("🥚", math.floor(eggSize * 0.7), circle, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			ZIndex = 4,
		})
		local y = (if c then 14 else 18) + eggSize + 4
		local name = UI.text({
			Name = "Name",
			text = tostring(view.displayName),
			font = "title",
			size = if c then Style.textSize.body else Style.textSize.body + 3,
			Position = UDim2.fromOffset(8, y),
			Size = UDim2.new(1, -16, 0, 24),
			TextScaled = true,
			ZIndex = 4,
			TextColor3 = if special then Style.colors.level else Style.colors.text,
		}, frame)
		local nameLimit = Instance.new("UITextSizeConstraint")
		nameLimit.MaxTextSize = if c then Style.textSize.body else Style.textSize.body + 3
		nameLimit.MinTextSize = 10
		nameLimit.Parent = name
		y += 24
		local count = #contentsOf(view)
		UI.text({
			Name = "Info",
			text = `🍀 {Kit.fmt.mult(view.luckMultiplier or 1)} · {count} Arten`,
			size = Style.textSize.small + 1,
			Position = UDim2.fromOffset(8, y),
			Size = UDim2.new(1, -16, 0, 18),
			ZIndex = 4,
		}, frame)
		y += 18
		local capMultiplier = tonumber(view.capMultiplier) or 1
		UI.text({
			Name = "Cap",
			text = if special then "✨ Secret möglich" elseif capMultiplier > 1 then `✨ Höchstwerte {Kit.fmt.mult(capMultiplier)}` else "",
			size = Style.textSize.small,
			color = Style.colors.accent,
			Position = UDim2.fromOffset(8, y),
			Size = UDim2.new(1, -16, 0, 16),
			ZIndex = 4,
		}, frame)
		local buttonH = if c then SETTINGS.buttonHeightCompact else SETTINGS.buttonHeight
		local missing = UI.text({
			Name = "Missing",
			text = "",
			size = Style.textSize.small,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -(10 + buttonH)),
			Size = UDim2.new(1, -12, 0, 28),
			TextWrapped = true,
			TextScaled = true,
			TextYAlignment = Enum.TextYAlignment.Bottom,
			ZIndex = 4,
		}, frame)
		local missingLimit = Instance.new("UITextSizeConstraint")
		missingLimit.MaxTextSize = Style.textSize.small
		missingLimit.MinTextSize = 8
		missingLimit.Parent = missing
		local button = UI.button({
			name = "Buy",
			text = "",
			icon = currencyIcon(view.currency),
			color = "confirm",
			size = Vector2.new(w - 20, buttonH),
			anchor = Vector2.new(0.5, 1),
			position = UDim2.new(0.5, 0, 1, -8),
			parent = frame,
			zIndex = 6,
			onClick = function()
				openDialog(view)
			end,
		})
		-- gesperrt: Kachel abdunkeln (Knopf bleibt klickbar und zeigt, was das Ei öffnet)
		local shade: Frame = UI.new("Frame", {
			Name = "Locked",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Style.colors.dim,
			BackgroundTransparency = 0.45,
			ZIndex = 5,
			Visible = false,
			corner = Style.corner.card + 2,
		}, frame)
		local entry = { view = view, tile = frame, button = button, missing = missing, auto = auto, shade = shade }
		table.insert(tiles, entry)
		paintTile(entry)
		return frame
	end

	---------------------------------------------------------------------------
	-- Reiter
	---------------------------------------------------------------------------
	local function header(list, age: string)
		local c = compact()
		local strip = Parts.strip(list, "Ages", 0)
		local size = if c then SETTINGS.ageButtonCompact else SETTINGS.ageButton
		for index, ageId in Eggs.ageOrder do
			local id = ageId
			local open = isAgeOpen(id)
			local selected = id == age
			local color = Style.buttons[SETTINGS.ageColors[id] or "info"]
			local button = UI.button({
				name = "Age_" .. id,
				text = if open then id else id .. " 🔒",
				color = if selected then color else { top = Style.shade(color.top, 0.6), bottom = Style.shade(color.bottom, 0.6) },
				size = Vector2.new(size.X, if selected then size.Y + 6 else size.Y),
				parent = strip,
				layoutOrder = index,
				textSize = if c then Style.textSize.body - 1 else Style.textSize.body + 1,
				onClick = function()
					if selectedAge ~= id then
						selectedAge = id
						hooks.rerender(false)
					end
					if not open then
						Kit.toast(WorldLock.lockedLong(id), "info", 3)
					end
				end,
			})
			local _ = button
		end
		local progress = UI.text({
			Name = "Progress",
			text = `⚔ {WorldLock.progressText(age)}`,
			font = "title",
			size = if c then Style.textSize.body else Style.textSize.body + 3,
			align = "Left",
			Size = UDim2.fromOffset(if c then 200 else 260, size.Y),
			TextScaled = true,
			LayoutOrder = 10,
		}, strip)
		local progressLimit = Instance.new("UITextSizeConstraint")
		progressLimit.MaxTextSize = if c then Style.textSize.body else Style.textSize.body + 3
		progressLimit.MinTextSize = 10
		progressLimit.Parent = progress
		UI.button({
			name = "Trainer",
			text = "Trainer & Boss",
			icon = "battle",
			color = "deny",
			size = Vector2.new(if c then 170 else 210, size.Y),
			parent = strip,
			layoutOrder = 11,
			textSize = if c then Style.textSize.body - 1 else Style.textSize.body + 1,
			onClick = function()
				local opened = ctx.callController("BattleUIController", "openTrainer", age)
				if not opened then
					Kit.toast("Die Kampf-Arena ist gerade nicht erreichbar.", "warning")
				end
			end,
		})
	end

	local handle = {}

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

	function handle.invalidate()
		cache = nil
		failed = false
	end

	--- Nur das Ei-Fenster öffnen (ohne Liste). eggId fehlt: erstes Ei von `age` bzw. vom aktuellen Zeitalter.
	function handle.openEgg(eggId: string?, age: string?): boolean
		local info = if type(eggId) == "string" then Eggs.get(eggId) else nil
		if info == nil then
			local wantedAge = if type(age) == "string" and Eggs.ageIndex(age) ~= nil then age else WorldLock.currentAge()
			if Eggs.ageIndex(wantedAge) == nil then
				wantedAge = Eggs.ageOrder[1]
			end
			info = Eggs.at(wantedAge, 1) or Eggs.forAge(wantedAge)[1]
		end
		if info == nil then
			return false
		end
		selectedAge = info.age
		local wanted = info.id
		table.insert(afterLoad, function()
			for _, view in eggsOfAge(info.age) do
				if view.id == wanted then
					openDialog(view)
					return
				end
			end
		end)
		-- Chancen hängen am Glück: jedes Mal frisch holen
		cache = nil
		failed = false
		load()
		return true
	end

	function handle.render(list, width: number?)
		table.clear(tiles)
		if cache == nil and not failed and not loading then
			load()
		end
		local c = compact()
		local age = currentAge()
		header(list, age)
		local luckText = if cache and type(cache.luckText) == "string" then cache.luckText else nil
		Parts.line(
			list,
			if luckText
				then `🍀 Dein Glück: {luckText}   ·   1 Ei = 1 Dino. Eier kosten Münzen oder Fossilien, kein Robux.`
				else "🥚 1 Ei = 1 Dino. Eier kosten Münzen oder Fossilien, kein Robux.",
			1,
			{ color = Style.colors.textDim, size = Style.textSize.small + 1 }
		)
		if cache == nil and failed then
			Parts.line(list, "Die Eier konnten gerade nicht vom Server geladen werden. Chancen holt das Ei-Fenster einzeln.", 2, {
				color = Style.colors.accent,
				size = Style.textSize.small,
			})
		end
		local cell = if c
			then Vector2.new(SETTINGS.tileWidthCompact, SETTINGS.tileHeightCompact)
			else Vector2.new(SETTINGS.tileWidth, SETTINGS.tileHeight)
		local grid: Frame = UI.new("Frame", {
			Name = "Eggs_" .. age,
			Size = UDim2.new(1, -8, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 3,
			grid = { cell = cell, gap = SETTINGS.tileGap, ha = "Center" },
			pad = { t = 4, b = 4 },
		}, list)
		local _ = width
		local views = eggsOfAge(age)
		for index, view in views do
			tile(grid, view, index)
		end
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

	function handle.paint()
		for _, entry in tiles do
			if entry.tile.Parent ~= nil then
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

	Remotes.listen("Draw", "AutoOpenState", function()
		task.delay(0.1, handle.paint)
	end)
	Remotes.listen("Draw", "State", function()
		task.delay(0.1, handle.paint)
	end)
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
