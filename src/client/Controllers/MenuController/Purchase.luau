--!nonstrict
--[[
	MenuController/Purchase.luau – Kauf-Ablauf mit Chancen-Anzeige (Agent 28).

	Gemeinsam für Shop und Saison-Pass. Der Client meldet nie "gekauft": `Monetization.RequestPurchase(key)` bittet den
	Server, das Roblox-Kauffenster zu öffnen. Roblox-Regel: bei bezahlten Zufallsitems müssen die Chancen VOR dem Kauf
	sichtbar sein. Angebote mit `showsOdds` zeigen darum zuerst die Chancen (Monetization.GetOddsForPurchase) und fragen
	dann; der Server verlangt das ausserdem (Antwort `oddsRequired`, wird hier ebenfalls abgefangen).

	    local purchase = Purchase.new(ctx)
	    purchase.buy(offer)            -- offer = Eintrag aus Monetization-Status (key, showsOdds ...)
	    purchase.showOnly(offer)       -- nur Chancen ansehen
	    purchase.showDialog(odds, onBuy?)   -- Chancen-Dialog mit fertigem odds (z. B. Pack-Chancen)

	Shop-Ausbau 08.12.2026: Der Chancen-Dialog zeigt zusätzlich `odds.lines` (Liste Texte, z. B. bei
	"Spielzeit-Belohnungen ×2") und `odds.withPurchase.luck`. Neue Antwort-Codes von RequestPurchase
	(serverLuckFull, nukeCooldown, nukeBusy, rebirthSkipFull) erscheinen als Hinweis; den Text liefert der Server
	(`message`), sonst Config/Monetization.texts.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(script.Parent.Remotes)
local State = require(script.Parent.State)
local Util = require(script.Parent.Util)

local Purchase = {}

local SETTINGS = {
	oddsDialogWidth = 540,
	oddsListHeight = 300,
	oddsListHeightCompact = 200,
	--- Shop-Ausbau 08.12.2026: Antwort-Codes, die nur ein Hinweis sind (Angebot gerade gesperrt, kein Fehler).
	hintCodes = { serverLuckFull = true, nukeCooldown = true, nukeBusy = true, rebirthSkipFull = true },
	hintToastSeconds = 5,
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

function Purchase.new(ctx)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local Rarities = ctx.Config.Rarities
	local compact = Kit.isCompact()

	---------------------------------------------------------------------------
	-- Chancen-Dialog
	---------------------------------------------------------------------------
	local function currencyNameText(): string
		local _, name = State.getCurrency()
		return name
	end

	local function rarityName(id: string, fallback: string?): string
		local def = Rarities.byId[id]
		if def then
			return def.displayName
		end
		return fallback or id
	end

	local function addOddsTable(parent, order, rows, columns)
		-- rows: { { id, name } ... } ; columns: { { title, map = { [id] = probability } } ... }
		-- UI-Stil-Runde 08.12.2026: Kopfzeile klein, Zeilen als Streifen (abwechselnd hinterlegt), Seltenheit farbig
		-- in der Titelschrift, Werte fett rechts.
		local header = Kit.new("Frame", {
			Size = UDim2.new(1, 0, 0, 22),
			LayoutOrder = order,
		}, parent)
		local nameWidth = 0.36
		Kit.new("TextLabel", {
			Position = UDim2.fromOffset(8, 0),
			Size = UDim2.new(nameWidth, -8, 1, 0),
			Text = "Seltenheit",
			Font = Theme.font.bold,
			TextColor3 = Theme.colors.textDim,
			TextSize = Theme.textSize.small,
		}, header)
		for index, column in columns do
			Kit.new("TextLabel", {
				Position = UDim2.new(nameWidth + (index - 1) * ((1 - nameWidth) / #columns), 0, 0, 0),
				Size = UDim2.new((1 - nameWidth) / #columns, -8, 1, 0),
				Text = column.title,
				Font = Theme.font.bold,
				TextColor3 = Theme.colors.textDim,
				TextSize = Theme.textSize.small,
				TextXAlignment = Enum.TextXAlignment.Right,
			}, header)
		end
		for rowIndex, row in rows do
			local line = Kit.new("Frame", {
				Size = UDim2.new(1, 0, 0, 26),
				LayoutOrder = order + rowIndex,
				BackgroundColor3 = Theme.colors.panel,
				BackgroundTransparency = if rowIndex % 2 == 1 then 0.2 else 0.6,
				corner = Theme.corner.s,
			}, parent)
			local nameLabel = Kit.new("TextLabel", {
				Position = UDim2.fromOffset(8, 0),
				Size = UDim2.new(nameWidth, -8, 1, 0),
				Text = row.name,
				TextColor3 = Theme.rarityColor(row.id),
				Font = Theme.font.title,
				TextSize = Theme.textSize.body,
				TextTruncate = Enum.TextTruncate.AtEnd,
				textStroke = { color = Theme.colors.outline, thickness = 1.5 },
			}, line)
			if Theme.isRainbowRarity(row.id) then
				Kit.rainbow(nameLabel, "TextColor3")
			end
			for index, column in columns do
				local probability = column.map[row.id]
				Kit.new("TextLabel", {
					Position = UDim2.new(nameWidth + (index - 1) * ((1 - nameWidth) / #columns), 0, 0, 0),
					Size = UDim2.new((1 - nameWidth) / #columns, -8, 1, 0),
					Text = if probability then Kit.fmt.oneIn(probability) else "–",
					Font = Theme.font.bold,
					TextSize = Theme.textSize.small + 1,
					TextXAlignment = Enum.TextXAlignment.Right,
				}, line)
			end
		end
		return order + #rows + 1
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

	--- Baut den Inhalt des Chancen-Dialogs. odds = Antwort von Monetization.GetOddsForPurchase / oddsRequired.
	local function buildOddsContent(container, odds)
		local box = Kit.new("ScrollingFrame", {
			Name = "OddsList",
			Size = UDim2.new(1, 0, 0, if compact then SETTINGS.oddsListHeightCompact else SETTINGS.oddsListHeight),
			BackgroundColor3 = Theme.colors.panelDark,
			BackgroundTransparency = 0,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			corner = Theme.corner.m,
			stroke = { color = Theme.colors.stroke },
			pad = { l = 8, r = 12, t = 8, b = 8 },
			list = { dir = "V", gap = 3 },
		}, container)
		local order = 1
		local function line(text, color, bold, size)
			local label = Kit.label({
				parent = box,
				text = text,
				color = color or Theme.colors.text,
				bold = bold,
				-- Überschriften (gross, fett) in der Titelschrift
				title = bold == true and size ~= nil and size >= Theme.textSize.body,
				textSize = size or Theme.textSize.small + 1,
				layoutOrder = order,
			})
			order += 1
			return label
		end
		if type(odds.note) == "string" and odds.note ~= "" then
			line(odds.note, Theme.colors.textDim)
		end
		-- Shop-Ausbau 08.12.2026: zusätzliche Textzeilen vom Server (z. B. "Spielzeit-Belohnungen ×2")
		if type(odds.lines) == "table" then
			for _, text in odds.lines do
				if type(text) == "string" and text ~= "" then
					line(text, Theme.colors.text)
				end
			end
		end
		if odds.currentLuck then
			line(`{Theme.emoji("luck")} Dein Glück: {Kit.fmt.luck(odds.currentLuck)}`, Theme.colors.luck, true, Theme.textSize.body)
		end
		-- Shop-Ausbau 08.12.2026: Glück mit dem Kauf (optional)
		local luckWithPurchase = if type(odds.withPurchase) == "table" then tonumber(odds.withPurchase.luck) else nil
		if luckWithPurchase then
			line(`{Theme.emoji("luck")} Mit Kauf: {Kit.fmt.luck(luckWithPurchase)}`, Theme.colors.luck, true, Theme.textSize.body)
		end
		line("Chance pro Karte (1 zu ...)", Theme.colors.accent, true, Theme.textSize.large)
		local columns = {}
		if odds.base then
			table.insert(columns, { title = "Basis", map = mapOf(odds.base) })
		end
		if odds.current then
			table.insert(columns, { title = "Jetzt", map = mapOf(odds.current) })
		end
		if odds.withPurchase and odds.withPurchase.rarities then
			table.insert(columns, { title = "Mit Kauf", map = mapOf(odds.withPurchase.rarities) })
		end
		local rows = rowsOf(odds.current or odds.base or (odds.withPurchase and odds.withPurchase.rarities))
		if #columns > 0 and #rows > 0 then
			order = addOddsTable(box, order, rows, columns)
		end
		if type(odds.packs) == "table" then
			for _, pack in odds.packs do
				line(
					`{pack.displayName or pack.id}: {pack.cardCount or "?"} Karten, Glück ×{tostring(pack.luckMultiplier or 1)}`,
					Theme.colors.accent,
					true,
					Theme.textSize.body
				)
				local packRows = rowsOf(pack.rarities)
				if #packRows > 0 then
					order = addOddsTable(box, order, packRows, { { title = "Chance", map = mapOf(pack.rarities) } })
				end
			end
		end
		if type(odds.variants) == "table" and #odds.variants > 0 then
			line("Varianten (fest, Glück ändert sie nie)", Theme.colors.accent, true, Theme.textSize.body)
			for _, variant in odds.variants do
				if type(variant) == "table" and variant.probability then
					local label = line(
						`{variant.displayName or variant.id}: {Kit.fmt.oneIn(variant.probability)}`,
						Theme.variantTextColor(variant.id)
					)
					if variant.id == "Rainbow" then
						Kit.rainbow(label, "TextColor3")
					end
				end
			end
		end
		if type(odds.portalNote) == "string" and odds.portalNote ~= "" then
			line(odds.portalNote, Theme.colors.textDim)
		end
	end

	--- Zeigt die Chancen. onBuy (optional): Funktion, die nach "Weiter zum Kauf" läuft.
	local function showOddsDialog(odds, onBuy)
		local options = {
			title = `{Theme.emoji("draw")} {odds.displayName or odds.key or "Angebot"}`,
			width = SETTINGS.oddsDialogWidth,
			build = function(container)
				buildOddsContent(container, odds)
			end,
		}
		if onBuy then
			options.confirmText = "Weiter zum Kauf"
			options.kind = "primary"
			options.onConfirm = onBuy
			options.cancelText = "Zurück"
			Kit.confirm(options)
		else
			options.confirmText = "OK"
			Kit.alert(options)
		end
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
			-- Shop-Ausbau 08.12.2026: Angebot gerade gesperrt (Server-Glück voll, Meteor-Abklingzeit/unterwegs,
			-- Rebirth-Skips voll). Hinweis statt Fehler; Shop-Status neu holen (zeigt die Sperre mit Countdown).
			Kit.toast(Util.messageOf(response, hintFallback(code, response)), "info", SETTINGS.hintToastSeconds)
			task.spawn(State.refreshMonetization)
		else
			Kit.toast(Util.messageOf(response, "Kaufen ist gerade nicht möglich."), "warning")
			errorSound()
		end
	end

	local function purchase(offer)
		task.spawn(function()
			if offer.showsOdds then
				local odds = fetchOdds(offer.key)
				if odds then
					showOddsDialog(odds, function()
						task.spawn(request, offer.key, true)
					end)
					return
				end
			end
			request(offer.key, false)
		end)
	end

	local function showOddsOnly(offer)
		task.spawn(function()
			local odds = fetchOdds(offer.key)
			if odds then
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
