--!nonstrict
--[[
	MenuController/Purchase.luau – Kauf-Ablauf mit Chancen-Anzeige (Agent 28; Neubau Phase 2 Agent STORE, 09.12.2026).

	Gemeinsam für Shop, Ei-Reiter und Saison-Pass. Der Client meldet nie "gekauft": `Monetization.RequestPurchase(key)`
	bittet den Server, das Roblox-Kauffenster zu öffnen. Roblox-Regel: bei bezahlten Zufallsitems müssen die Chancen VOR
	dem Kauf sichtbar sein.

	Neubau Phase 2 (09.12.2026, Wunsch "Robux-Kauf mit einem Klick"): Früher zwei Klicks (erst Chancen-Dialog
	"Weiter zum Kauf", dann Kauf). Jetzt EIN Klick: Angebote mit `showsOdds` holen die Chancen still
	(Monetization.GetOddsForPurchase, der Server merkt sich "Chancen gezeigt", Monetization.oddsConfirmWindowSeconds) und
	fragen danach sofort den Kauf an. Die Chancen bleiben über den runden "%"-Knopf jedes Banners erreichbar
	(purchase.showOnly). Antwortet der Server trotzdem `oddsRequired`, erscheint wie früher der Chancen-Dialog mit
	"Kaufen". SETTINGS.oneClick = false stellt den alten Ablauf (zwei Klicks) wieder her.
	-- STUDIO-TEST: Roblox-Richtlinie für Chancen vor dem Kauf mit dem Nutzer klären (Info-Knopf + stilles Holen).

	Der Chancen-Dialog ist eine Tafel im neuen Stil (UIStyle/Screens/Store/Parts.sheet, Band "dialogs" = DisplayOrder 19),
	damit er über dem neuen Store (Band "menus" = 16) liegt.

	    local purchase = Purchase.new(ctx)
	    purchase.buy(offer)            -- offer = Eintrag aus Monetization-Status (key, showsOdds ...)
	    purchase.showOnly(offer)       -- nur Chancen ansehen ("%"-Knopf)
	    purchase.showDialog(odds, onBuy?)   -- Chancen-Dialog mit fertigem odds
	    purchase.fetchOdds(key), purchase.rowsOf(list), purchase.mapOf(list)

	Shop-Ausbau 08.12.2026: Der Chancen-Dialog zeigt zusätzlich `odds.lines` (Liste Texte) und `odds.withPurchase.luck`.
	Antwort-Codes serverLuckFull, nukeCooldown, nukeBusy, rebirthSkipFull erscheinen als Hinweis; den Text liefert der
	Server (`message`), sonst Config/Monetization.texts.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(script.Parent.Remotes)
local State = require(script.Parent.State)
local Util = require(script.Parent.Util)

local Purchase = {}

local SETTINGS = {
	--- Ein Klick: Chancen still holen, dann sofort kaufen (false = alter Ablauf mit Chancen-Dialog vor dem Kauf).
	oneClick = true,
	--- Chancen-Tafel (virtuelle Pixel).
	sheetWidth = 580,
	sheetHeight = 460,
	--- Shop-Ausbau 08.12.2026: Antwort-Codes, die nur ein Hinweis sind (Angebot gerade gesperrt, kein Fehler).
	hintCodes = { serverLuckFull = true, nukeCooldown = true, nukeBusy = true, rebirthSkipFull = true },
	hintToastSeconds = 5,
	--- Kurze Sperre gegen Doppelklick auf denselben Kauf (Sekunden).
	debounceSeconds = 1.5,
}

--- Shop-Ausbau 08.12.2026: Texte für die Hinweis-Codes, falls der Server keine `message` mitschickt.
local Monetization = (function()
	local ok, result = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Monetization") :: ModuleScript)
	end)
	return if ok and type(result) == "table" then result else {}
end)()

local function hintFallback(code: string, response: any): string
	local texts = if type(Monetization.texts) == "table" then Monetization.texts else {}
	local template = texts[code]
	if type(template) ~= "string" or template == "" then
		return "Das geht gerade nicht. Bitte versuche es später noch einmal."
	end
	local values = {}
	if code == "nukeCooldown" then
		local seconds = Util.secondsUntil(tonumber(response.availableAt))
		values.time = string.format("%d:%02d", seconds // 60, math.floor(seconds % 60))
	elseif code == "serverLuckFull" then
		local serverLuck = if type(Monetization.serverLuck) == "table" then Monetization.serverLuck else {}
		values.minutes = math.floor((tonumber(serverLuck.maxQueuedSeconds) or 3600) / 60)
	elseif code == "rebirthSkipFull" then
		local skip = if type(Monetization.rebirthSkip) == "table" then Monetization.rebirthSkip else {}
		values.count = tonumber(response.count) or tonumber(skip.maxStock) or 10
	end
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		local value = values[key]
		if value == nil then
			return "{" .. key .. "}"
		end
		return tostring(value)
	end))
end

--- Store-Bausteine (neuer Stil). Fehlen sie, gibt es keinen Dialog (Kauf geht trotzdem).
local Parts = (function()
	local ok, result = pcall(function()
		local client = script.Parent.Parent.Parent
		return require(client:WaitForChild("UIStyle"):WaitForChild("Screens"):WaitForChild("Store"):WaitForChild("Parts") :: ModuleScript)
	end)
	if ok and type(result) == "table" then
		return result
	end
	warn(`[Purchase] Store-Bausteine nicht geladen: {result}`)
	return nil
end)()

function Purchase.new(ctx)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local Rarities = ctx.Config.Rarities
	local lastRequest: { [string]: number } = {}

	---------------------------------------------------------------------------
	-- Chancen
	---------------------------------------------------------------------------
	local function rarityName(id: string, fallback: string?): string
		local def = Rarities.byId[id]
		if def then
			return def.displayName
		end
		return fallback or id
	end

	local function mapOf(listOfOdds)
		local map = {}
		if type(listOfOdds) == "table" then
			for _, entry in listOfOdds do
				if type(entry) == "table" and entry.id then
					map[entry.id] = entry.probability
				end
			end
		end
		return map
	end

	local function rowsOf(listOfOdds)
		local rows = {}
		if type(listOfOdds) == "table" then
			for _, entry in listOfOdds do
				if type(entry) == "table" and entry.id then
					table.insert(rows, { id = entry.id, name = rarityName(entry.id, entry.displayName or entry.name) })
				end
			end
		end
		return rows
	end

	--- Füllt die Liste der Chancen-Tafel. odds = Antwort von Monetization.GetOddsForPurchase / oddsRequired.
	local function fillOdds(list, odds)
		local order = 1
		local function line(text: string, color: Color3?, title: boolean?, size: number?)
			Parts.line(list, text, order, { color = color, title = title, size = size })
			order += 1
		end
		if type(odds.note) == "string" and odds.note ~= "" then
			line(odds.note, Theme.colors.textDim)
		end
		if type(odds.lines) == "table" then
			for _, text in odds.lines do
				if type(text) == "string" and text ~= "" then
					line(text)
				end
			end
		end
		if odds.currentLuck then
			line(`🍀 Dein Glück: {Kit.fmt.luck(odds.currentLuck)}`, Theme.colors.luck, true, 20)
		end
		local luckWithPurchase = if type(odds.withPurchase) == "table" then tonumber(odds.withPurchase.luck) else nil
		if luckWithPurchase then
			line(`🍀 Mit Kauf: {Kit.fmt.luck(luckWithPurchase)}`, Theme.colors.luck, true, 20)
		end
		local columns, maps = {}, {}
		if odds.base then
			table.insert(columns, "Basis")
			table.insert(maps, mapOf(odds.base))
		end
		if odds.current then
			table.insert(columns, "Jetzt")
			table.insert(maps, mapOf(odds.current))
		end
		if odds.withPurchase and odds.withPurchase.rarities then
			table.insert(columns, "Mit Kauf")
			table.insert(maps, mapOf(odds.withPurchase.rarities))
		end
		local rows = rowsOf(odds.current or odds.base or (odds.withPurchase and odds.withPurchase.rarities))
		if #columns > 0 and #rows > 0 then
			line("Chance pro Dino (1 zu …)", Theme.colors.accent, true, 22)
			for _, row in rows do
				row.values = {}
				for i, map in maps do
					local p = map[row.id]
					row.values[i] = if p then Kit.fmt.oneIn(p) else "–"
				end
				row.highlight = if #maps > 1 then #maps else nil
			end
			order = Parts.oddsTable(list, rows, columns, order)
		end
		if type(odds.packs) == "table" then
			for _, pack in odds.packs do
				line(`{pack.displayName or pack.id}: Glück ×{tostring(pack.luckMultiplier or 1)}`, Theme.colors.accent, true, 20)
				local packRows = rowsOf(pack.rarities)
				local map = mapOf(pack.rarities)
				for _, row in packRows do
					row.values = { if map[row.id] then Kit.fmt.oneIn(map[row.id]) else "–" }
				end
				if #packRows > 0 then
					order = Parts.oddsTable(list, packRows, { "Chance" }, order)
				end
			end
		end
		if type(odds.variants) == "table" and #odds.variants > 0 then
			line("Varianten (fest, Glück ändert sie nie)", Theme.colors.accent, true, 20)
			for _, variant in odds.variants do
				if type(variant) == "table" and variant.probability then
					line(`{variant.displayName or variant.id}: {Kit.fmt.oneIn(variant.probability)}`, Theme.variantTextColor(variant.id))
				end
			end
		end
		if type(odds.portalNote) == "string" and odds.portalNote ~= "" then
			line(odds.portalNote, Theme.colors.textDim)
		end
	end

	--- Zeigt die Chancen. onBuy (optional): Knopf "Kaufen" (Robux) unten; sonst nur "OK".
	local function showOddsDialog(odds, onBuy)
		if Parts == nil then
			if onBuy then
				onBuy()
			end
			return
		end
		local footer
		if onBuy then
			footer = {
				{
					text = "Kaufen",
					icon = "robux",
					color = "confirm",
					size = Vector2.new(200, 52),
					onClick = function(sheet)
						sheet.close()
						onBuy()
					end,
				},
				{
					text = "Zurück",
					color = "deny",
					size = Vector2.new(180, 52),
					onClick = function(sheet)
						sheet.close()
					end,
				},
			}
		else
			footer = {
				{
					text = "OK",
					icon = "check",
					color = "confirm",
					size = Vector2.new(180, 52),
					onClick = function(sheet)
						sheet.close()
					end,
				},
			}
		end
		local sheet = Parts.sheet({
			name = "Odds",
			title = odds.displayName or odds.key or "Chancen",
			icon = "draw",
			family = "economy",
			size = Vector2.new(SETTINGS.sheetWidth, SETTINGS.sheetHeight),
			footer = footer,
		})
		fillOdds(sheet.list, odds)
	end

	local function fetchOdds(key)
		local ok, response = Remotes.invoke("Monetization", "GetOddsForPurchase", key)
		if ok and type(response) == "table" and type(response.odds) == "table" then
			return response.odds
		end
		return nil
	end

	---------------------------------------------------------------------------
	-- Kaufen
	---------------------------------------------------------------------------
	--- Fehler-Sound (SoundController, verzögert, pcall). Das Kauf-Ergebnis (Sound "purchase") kommt mit
	--- Monetization.PurchaseResult in MenuController/init.luau.
	local function errorSound()
		if type(ctx.callController) == "function" then
			ctx.callController("SoundController", "play", "error")
		end
	end

	local function request(key, retried)
		local ok, response = Remotes.invoke("Monetization", "RequestPurchase", key)
		if not ok or type(response) ~= "table" then
			Kit.toast("Kaufen ist gerade nicht möglich.", "error")
			errorSound()
			return
		end
		local code = response.code
		if code == "oddsRequired" and not retried then
			local odds = response.odds or fetchOdds(key)
			if odds then
				showOddsDialog(odds, function()
					task.spawn(request, key, true)
				end)
			else
				Kit.toast("Die Chancen konnten nicht geladen werden. Bitte versuche es noch einmal.", "warning")
				errorSound()
			end
		elseif code == "prompted" then
			Kit.toast("Das Kauffenster von Roblox wurde geöffnet.", "info")
		elseif code == "simulated" then
			Kit.toast("Kauf simuliert (nur Studio-Test).", "info")
		elseif SETTINGS.hintCodes[code] then
			Kit.toast(Util.messageOf(response, hintFallback(code, response)), "info", SETTINGS.hintToastSeconds)
			task.spawn(State.refreshMonetization)
		else
			Kit.toast(Util.messageOf(response, "Kaufen ist gerade nicht möglich."), "warning")
			errorSound()
		end
	end

	local function purchase(offer)
		local key = offer and offer.key
		if type(key) ~= "string" then
			return
		end
		local now = os.clock()
		if lastRequest[key] and now - lastRequest[key] < SETTINGS.debounceSeconds then
			return
		end
		lastRequest[key] = now
		task.spawn(function()
			if offer.showsOdds then
				if SETTINGS.oneClick then
					-- Ein Klick: Chancen still holen (Server merkt "gezeigt"), dann sofort kaufen. Fehlen sie,
					-- fragt der Server mit oddsRequired nach und der Dialog erscheint (request oben).
					fetchOdds(key)
					request(key, false)
					return
				end
				local odds = fetchOdds(key)
				if odds then
					showOddsDialog(odds, function()
						task.spawn(request, key, true)
					end)
					return
				end
			end
			request(key, false)
		end)
	end

	local function showOddsOnly(offer)
		task.spawn(function()
			local odds = fetchOdds(offer.key)
			if odds then
				if odds.displayName == nil then
					odds.displayName = offer.displayName
				end
				showOddsDialog(odds, nil)
			else
				Kit.toast("Für dieses Angebot gibt es keine Zufalls-Chancen.", "info")
			end
		end)
	end

	return {
		buy = purchase,
		showOnly = showOddsOnly,
		showDialog = showOddsDialog,
		fetchOdds = fetchOdds,
		rowsOf = rowsOf,
		mapOf = mapOf,
	}
end

return Purchase
