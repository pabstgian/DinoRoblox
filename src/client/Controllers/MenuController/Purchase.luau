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
	    purchase.fetchOdds(key)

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
	sheetHeight = 430,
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
		return "That's not possible right now. Please try again later."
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
	local lastRequest: { [string]: number } = {}

	---------------------------------------------------------------------------
	-- Chancen
	---------------------------------------------------------------------------
	--- Füllt die Chancen-Tafel (22.12.2026 neu, Wunsch des Nutzers): je Ei ein Reiter, links das Ei, rechts Name und
	--- normale Chancen, unten ein Satz. odds = Antwort von Monetization.GetOddsForPurchase / oddsRequired.
	local function fillOdds(panel, odds)
		local Kit = require(script.Parent.Parent.Parent.UIStyle.Kit) :: any -- neuer Stil (ctx.Kit ist der alte Baukasten ohne Kit.text)
		local Theme = Kit.Theme
		local views = if type(odds.eggs) == "table" then odds.eggs else {}
		local body = panel.body
		-- Handy: Reiter und Zeilen flacher, kein zweiter Titel unter dem Reiter, damit man die Liste sieht
		local compact = Kit.isCompact()
		local tabH = if compact then 34 else 44
		local hintH = if compact then 18 else 22
		local titleH = if compact and #views > 1 then 0 else 32
		local top = if #views > 1 then tabH + 4 else 0
		local content = Kit.new("Frame", {
			Name = "Egg",
			Position = UDim2.fromOffset(0, top),
			Size = UDim2.new(1, 0, 1, -top - hintH - (if compact then 4 else 10)),
			BackgroundTransparency = 1,
		}, body)
		local hint = Kit.text({
			Name = "Hint",
			text = odds.hint or "",
			font = "title",
			size = 18,
			TextScaled = true,
			color = Theme.colors.luck,
			textStroke = 1.8,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.new(1, -8, 0, hintH),
		}, body)

		local function show(view)
			content:ClearAllChildren()
			hint.Text = view.hint or odds.hint or ""
			local left = 0
			if view.eggId or view.icon then
				left = 150
				local box = Kit.new("Frame", {
					Name = "Picture",
					Size = UDim2.new(0, left - 10, 1, 0),
					BackgroundColor3 = Theme.colors.field,
					BackgroundTransparency = 0,
					corner = Theme.corner.field,
					stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
				}, content)
				if view.eggId then
					task.spawn(function()
						local EggModel = require(ReplicatedStorage.Shared.Modules.EggModel) :: any
						local egg = EggModel.mount(box, if view.dragon then EggModel.idHere(view.eggId) else view.eggId, 5)
						egg.SizeConstraint = Enum.SizeConstraint.RelativeXX -- quadratisch, sonst sind die Seiten abgeschnitten
						egg.Size, egg.Position = UDim2.fromScale(1.12, 1.12), UDim2.fromScale(0.5, 0.5)
					end)
				else
					Kit.icon(view.icon, 116, box, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 5 })
				end
			end
			Kit.text({
				Name = "Title",
				text = view.name or "",
				font = "title",
				size = 24,
				TextScaled = true,
				align = "Left",
				textStroke = 2.2,
				Position = UDim2.fromOffset(left + 4, 0),
				Size = UDim2.new(1, -left - 8, 0, 28),
				Visible = titleH > 0,
			}, content)
			local list = Kit.scrollList({
				parent = content,
				position = UDim2.fromOffset(left, titleH),
				size = UDim2.new(1, -left, 1, -titleH),
				gap = if compact then 4 else 7,
				pad = { l = 3, r = 3, t = 2, b = 3 },
			})
			local rows = {}
			for _, row in view.rows or {} do
				table.insert(rows, { id = row.id, name = row.name, values = { row.text } })
			end
			Parts.oddsTable(list, rows, { view.column or "Chance per egg" }, 1, view.first)
		end

		if #views > 1 then
			local items, byId = {}, {}
			for _, view in views do
				table.insert(items, { id = view.id, text = view.name })
				byId[view.id] = view
			end
			local width = panel.size().X - 2 * Theme.spacing.m - 4
			Kit.tabs({
				parent = body,
				items = items,
				size = Vector2.new(math.floor((width + 8) / #items) - 8, tabH),
				onSelect = function(id)
					show(byId[id])
				end,
			})
		end
		if views[1] then
			show(views[1])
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
					text = "Buy",
					icon = "robux",
					color = "confirm",
					size = Vector2.new(200, 52),
					onClick = function(sheet)
						sheet.close()
						onBuy()
					end,
				},
				{
					text = "Back",
					color = "deny",
					size = Vector2.new(180, 52),
					onClick = function(sheet)
						sheet.close()
					end,
				},
			}
		elseif not (require(script.Parent.Parent.Parent.UIStyle.Kit) :: any).isCompact() then
			-- am Handy ohne Fuss: dort schliesst das X, der Platz gehört der Liste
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
			title = "Odds",
			icon = "eggRare",
			family = "economy",
			size = Vector2.new(SETTINGS.sheetWidth, SETTINGS.sheetHeight),
			footer = footer,
			plain = true,
		})
		fillOdds(sheet.panel, odds)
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
			Kit.toast("Buying is not possible right now.", "error")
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
				Kit.toast("The odds could not be loaded. Please try again.", "warning")
				errorSound()
			end
		elseif code == "prompted" then
			Kit.toast("The Roblox purchase window was opened.", "info")
		elseif code == "simulated" then
			Kit.toast("Purchase simulated (Studio test only).", "info")
		elseif SETTINGS.hintCodes[code] then
			Kit.toast(Util.messageOf(response, hintFallback(code, response)), "info", SETTINGS.hintToastSeconds)
			task.spawn(State.refreshMonetization)
		else
			Kit.toast(Util.messageOf(response, "Buying is not possible right now."), "warning")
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
				Kit.toast("This offer has no random odds.", "info")
			end
		end)
	end

	return {
		buy = purchase,
		showOnly = showOddsOnly,
		showDialog = showOddsDialog,
		fetchOdds = fetchOdds,
	}
end

return Purchase
