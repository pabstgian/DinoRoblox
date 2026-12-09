--!nonstrict
--[[
	MenuController/Hud.luau – HUD der Lobby (Agent 28).

	UI-Stil-Runde 08.12.2026 (Runde 2, Designer-Vorgabe, nur Darstellung):
	  Oben Mitte:   Pillen (Kit.statPill) [🦴 Fossilien +] [🪙 Münzen] [🍀 Glück] [♻️ Rebirth N · ×F, nur ab 1 Rebirth]
	                [📦 Plätze, rot wenn voll] [🧪 Trank-Restzeit, nur wenn aktiv]
	                (Tippen öffnet Shop / Rebirth-Fenster / Inventar)
	                Münzen-Pille mit Marke "+X/s" (Münzen der Pets pro Sekunde; grau bei AFK, weg bei 0)
	  Links Mitte:  Menü-Knöpfe (Kit.iconButton, 2 Spalten): Inventar, Team, Shop, Labor, Lexikon, Rebirth, Optionen
	                (Einstellungen) und ☰ "Mehr" -> Auswahlfeld mit Saison-Pass, Handel, Bestenlisten, Parks.
	                2 Spalten statt einer langen Reihe: passt auf das Handy quer und bleibt unter dem Roblox-Chat.
	  Unten Mitte:  grosse Knöpfe [🥚 Eier] [🥊 Kampf]; darüber leuchtet [♻️ Rebirth bereit!] (pulsiert, Glanz am Rand),
	                nur solange das Spieler-Attribut RebirthReady true ist; direkt über den Knöpfen der Fortschritt im
	                Zeitalter ("⚔️ Kreide · Trainer 2/3", Tippen öffnet die Trainer-Liste).
	  Rechts:       frei für Spielzeit (bis 0.42 der Höhe, PlaytimeController) und Boosts (ab 0.45, BoostHud.luau).
	  Eier   -> Shop, Reiter "packs" (Eier des aktuellen Zeitalters, MenuController/EggShop.luau)
	  Kampf  -> BattleUIController.open()
	  Eier statt Packs 09.12.2026: Früher "🎲 Ziehen" mit Auswahlfeld der Portale (DrawUIController.open) und gesperrten
	  Welten "🔒 X 🍀". Gratis-Ziehen und Glücks-Schwellen gibt es nicht mehr; der Fortschritt kommt aus den
	  Spieler-Attributen AgeProgress/Age (UI/WorldLock.luau).

	Alle Zahlen kommen aus State (Server-Schnappschüsse). Das HUD verschwindet im Kampf (Spieler-Attribut "InBattle",
	das der BattleService setzt). Tastenkürzel am PC siehe SETTINGS.keys (nicht, solange ein Textfeld Fokus hat).
	Safe-Area: das Menü-ScreenGui behält IgnoreGuiInset = false und die Standard-ScreenInsets (CoreUISafeInsets),
	darum liegen Leiste und Pillen unter der Roblox-Leiste und neben einer Kamera-Aussparung.

	    local hud = Hud.new(ctx)
	    hud.setBadge("Trade", "2")      -- roter Punkt (Text oder nil)
	    hud.setVisible(false)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local RebirthConfig = require(ConfigFolder:WaitForChild("Rebirth") :: ModuleScript)
local LuckConfig = require(ConfigFolder:WaitForChild("Luck") :: ModuleScript)
local WorldLock = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("WorldLock") :: ModuleScript)
local BoostInfo = require(script.Parent:WaitForChild("BoostInfo") :: ModuleScript) -- Shop-Ausbau 08.12.2026

-- Offene Werte (Standard, leicht änderbar)
local SETTINGS = {
	topY = 6,
	bottomMargin = 10,
	--- Pillen oben (Kit.statPill): Höhe, Abstand (Platz für den überstehenden Icon-Kreis), Breiten (PC / Handy quer).
	pillHeight = 40,
	pillHeightCompact = 32,
	pillGap = 14,
	-- STUDIO-TEST: Passen grosse Zahlen ("999'999", "12 · ×9,31") in die Pillen, auch auf dem Handy quer (844×390)?
	pillWidths = { currency = 170, coins = 150, luck = 140, rebirth = 170, slots = 140, potion = 130 },
	pillWidthsCompact = { currency = 150, coins = 120, luck = 112, rebirth = 140, slots = 112, potion = 104 },
	--- Menü-Knöpfe links (Kit.iconButton): Grösse, Spalten, Abstand (Platz für die Beschriftung unter dem Knopf), Rand.
	--- Handy: 54 virtuelle px (bei UIScale 0,8 rund 43 pt, Daumen-tauglich).
	sideButton = 64,
	sideButtonCompact = 54,
	sideColumns = 2,
	sideGap = 14,
	sideLeft = 12,
	--- Grosse Knöpfe unten Mitte (Ziehen, Kampf).
	mainWidth = 180,
	mainWidthCompact = 150,
	mainHeight = 64,
	mainHeightCompact = 54,
	mainGap = 14,
	--- Knopf "Rebirth bereit!" über den grossen Knöpfen.
	readyWidth = 260,
	readyWidthCompact = 220,
	readyHeight = 52,
	readyHeightCompact = 44,
	popupWidth = 240,
	--- Eier statt Packs 09.12.2026: Fortschritts-Zeile über den grossen Knöpfen (Breite PC / Handy quer).
	progressWidth = 300,
	progressWidthCompact = 250,
	popupButtonHeight = 44,
	--- Tastenkürzel am PC: Fenster-ID -> Taste.
	keys = {
		Inventory = Enum.KeyCode.I,
		Team = Enum.KeyCode.T,
		Shop = Enum.KeyCode.B,
		Lexicon = Enum.KeyCode.L,
		SeasonPass = Enum.KeyCode.P,
		Menu = Enum.KeyCode.M,
	},
	--- Das HUD ausblenden, solange das Spieler-Attribut "InBattle" true ist.
	hideInBattle = true,
	--- Knopf "Rebirth bereit!" (mega fast-paced 08.12.2026): Leuchten = pulsierender Rand (Sekunden pro Halbwelle,
	--- Randdicke von/bis). UI-Stil-Runde 08.12.2026: dazu Kit.pulse (Federn) und Kit.shine (Glanz am Rand).
	readyPulseSeconds = 0.7,
	readyStrokeThin = 3,
	readyStrokeThick = 5,
	readyPulseScale = 1.06,
	readyPulsePeriod = 1.2,
	--- Früher (Knopf in der oberen Leiste): kompakt ersetzte er die Marke "Rebirth N · ×F". Er liegt jetzt unten,
	--- darum bleibt die Marke stehen (false).
	readyHidesRebirthPillCompact = false,
	--- Münzen-Wirtschaft 08.12.2026: schwebende Zahl "+N" an der Münzen-Pille bei jeder Gutschrift/Ausgabe
	--- (State "coinsDelta"). Dauer, Steig-Höhe (virtuelle Pixel) und Gründe ohne Zahl (Pets: dafür gibt es "+X/s").
	coinFloatSeconds = 1.1,
	coinFloatRise = 30,
	coinFloatSkipReasons = { pet = true, sync = true },
}

--- Menü-Knöpfe links (UI-Stil-Runde 08.12.2026): Icon (UiIcons), kurze Beschriftung, Farbe (Theme.colors-Schlüssel).
local SIDE_BUTTONS = {
	{ id = "Inventory", text = "Inventar", icon = "inventory", color = "info", window = "Inventory" },
	{ id = "Team", text = "Team", icon = "team", color = "danger", window = "Team" },
	{ id = "Shop", text = "Shop", icon = "shop", color = "accent", window = "Shop" },
	{ id = "Lab", text = "Labor", icon = "lab", color = "success", window = "Lab" },
	{ id = "Lexicon", text = "Lexikon", icon = "lexicon", color = "purple", window = "Lexicon" },
	{ id = "Rebirth", text = "Rebirth", icon = "rebirth", color = "rebirth", window = "Rebirth" },
	{ id = "Settings", text = "Optionen", icon = "settings", color = "secondary", window = "Settings" },
	{ id = "Menu", text = "Mehr", icon = "menu", color = "secondary", action = "menu" },
}

--- Grosse Knöpfe unten Mitte.
local MAIN_BUTTONS = {
	-- Eier statt Packs 09.12.2026: id bleibt "Draw" (Badge, Name "Bar_Draw"), öffnet aber den Eier-Reiter des Shops
	{ id = "Draw", text = "Eier", icon = "🥚", style = "primary", action = "eggs" },
	{ id = "Battle", text = "Kampf", icon = "battle", style = "info", action = "battle" },
}

--- Auswahlfeld des Knopfs "Mehr" (☰). Ein Punkt an einem dieser Fenster zeigt auch einen Punkt am Knopf "Mehr".
local MENU_ENTRIES = {
	{ id = "SeasonPass", text = "Saison-Pass", icon = "season" },
	{ id = "Trade", text = "Handel", icon = "trade" },
	{ id = "Leaderboards", text = "Bestenlisten", icon = "leaderboards" },
	{ id = "Park", text = "Parks", icon = "park" },
}

local Hud = {}

function Hud.new(ctx)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local State = ctx.State
	local Util = ctx.Util

	local localPlayer = Players.LocalPlayer
	local compact = Kit.isCompact()
	local layer = Kit.getLayer("hud")

	local handle = {}
	local badges = {}
	local barBadges = {}
	local popupBadges = {}
	local barButtons = {}
	local popup = nil
	local catcher = nil
	local popupKind = nil
	local potionToken = 0
	local alive = true

	---------------------------------------------------------------------------
	-- Hilfen
	---------------------------------------------------------------------------
	local function applyBadge(label, text)
		if label == nil or label.Parent == nil then
			return
		end
		label.Visible = text ~= nil
		if text ~= nil then
			label.Text = text
		end
	end

	--- Roter Punkt oben rechts an einem Knopf (wie Kit.iconButton: rund, dunkler Rand, wächst mit dem Text).
	local function addBadge(parent)
		return Kit.new("TextLabel", {
			Name = "Badge",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 6, 0, -6),
			Size = UDim2.fromOffset(22, 22),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = Theme.colors.danger,
			BackgroundTransparency = 0,
			Text = "!",
			TextSize = Theme.textSize.small,
			Font = Theme.font.title,
			TextXAlignment = Enum.TextXAlignment.Center,
			Visible = false,
			ZIndex = 5,
			corner = Theme.corner.round,
			stroke = { color = Theme.colors.outline, thickness = 2 },
			pad = { l = 4, r = 4 },
		}, parent)
	end

	local function keyHint(id: string): string?
		local key = SETTINGS.keys[id]
		if key and not Kit.isMobile() then
			return `Taste {key.Name}`
		end
		return nil
	end

	---------------------------------------------------------------------------
	-- Obere Leiste: Fossilien, Münzen, Glück, Rebirth, Plätze, Trank (Kit.statPill)
	---------------------------------------------------------------------------
	local pillHeight = if compact then SETTINGS.pillHeightCompact else SETTINGS.pillHeight
	local widths = if compact then SETTINGS.pillWidthsCompact else SETTINGS.pillWidths
	local topBar = Kit.new("Frame", {
		Name = "TopBar",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, SETTINGS.topY),
		Size = UDim2.fromOffset(0, pillHeight + 4),
		AutomaticSize = Enum.AutomaticSize.X,
		list = { dir = "H", gap = SETTINGS.pillGap, va = "Center", ha = "Center" },
		pad = { l = 6 },
	}, layer)

	local function makePill(name: string, order: number, icon: string, color: Color3, width: number, onClick, plus: boolean?)
		local pill = Kit.statPill({
			parent = topBar,
			name = name,
			icon = icon,
			color = color,
			text = "–",
			width = width,
			height = pillHeight,
			layoutOrder = order,
			onClick = onClick,
			plus = plus == true,
			onPlus = if plus then onClick else nil,
		})
		return pill
	end

	local currencyPill = makePill("Currency", 1, "currency", Theme.colors.currency, widths.currency, function()
		ctx.open("Shop", { tab = "currency" })
	end, true)
	-- NEU Münzen (Runde 2, 08.12.2026): Wert aus dem Client-State-Feld "coins" (führt ein anderer Agent ein).
	-- Icon über Config/UiIcons "coins" (Emoji 🪙, später Bild-Asset möglich).
	local coinsPill = makePill("Coins", 2, "coins", Theme.colors.accent, widths.coins, nil)
	-- Pets geben Münzen (08.12.2026): kleine Marke "+X/s" oben rechts an der Münzen-Pille (spart Platz auf dem Handy;
	-- oben statt unten, weil offene Fenster den Bereich unter den Pillen überdecken).
	-- Quelle: Spieler-Attribut "PetCoinsPerSecond" (live), sonst State "companions".coinsPerSecond; fehlt beides: 0.
	-- 0 -> ausgeblendet, earning == false (AFK) -> grau.
	-- STUDIO-TEST: Marke ragt halb über die Pille (in den Bereich der Roblox-Leiste); prüfen, dass nichts verdeckt wird.
	local rateBadge = Kit.new("TextLabel", {
		Name = "PetRate",
		AnchorPoint = Vector2.new(1, 0.5),
		-- die Pille hat rechts 14 px Innenabstand (UIPadding gilt auch für diese Marke)
		Position = UDim2.new(1, 10, 0, 0),
		Size = UDim2.fromOffset(0, if compact then 18 else 20),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Theme.colors.success,
		BackgroundTransparency = 0,
		Text = "",
		TextSize = if compact then Theme.textSize.small - 1 else Theme.textSize.small,
		Font = Theme.font.title,
		ZIndex = 4,
		Visible = false,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = Theme.strokeWidth.thin },
		pad = { l = 6, r = 6 },
		textStroke = { thickness = 1.5 },
	}, coinsPill.frame)

	--- Münzen pro Sekunde der Pets und ob sie pausiert sind (AFK).
	local function petRate(): (number, boolean)
		local companions = State.get("companions")
		local rate = tonumber(localPlayer:GetAttribute("PetCoinsPerSecond"))
		if rate == nil and type(companions) == "table" then
			rate = tonumber(companions.coinsPerSecond)
		end
		if rate == nil or rate ~= rate or rate < 0 then
			rate = 0
		end
		local paused = type(companions) == "table" and companions.earning == false
		return rate :: number, paused
	end
	local luckPill = makePill("Luck", 3, "luck", Theme.colors.luck, widths.luck, function()
		ctx.open("Shop", { tab = "luck" })
	end)
	-- Rebirth (07.12.2026): "2 · ×2", nur ab 1 Rebirth. Liest die Spieler-Attribute Rebirths/RebirthFactor.
	-- STUDIO-TEST: Handy quer mit Trank UND Rebirth (6 Pillen oben): passt die Leiste noch neben die Roblox-Knöpfe?
	local rebirthPill = makePill("Rebirth", 4, "rebirth", Theme.colors.rebirth, widths.rebirth, function()
		ctx.open("Rebirth")
	end)
	rebirthPill.frame.Visible = false
	local slotsPill = makePill("Slots", 5, "slots", Theme.colors.info, widths.slots, function()
		ctx.open("Inventory")
	end)
	local potionPill = makePill("Potion", 6, "potion", Theme.colors.purple, widths.potion, function()
		ctx.open("Shop", { tab = "luck" })
	end)
	potionPill.frame.Visible = false

	Kit.tooltip(currencyPill.frame, function()
		local _, name = State.getCurrency()
		return `{name}: deine Zweitwährung. Tippen öffnet den Shop.`
	end)
	Kit.tooltip(coinsPill.frame, function()
		local okName, _, name = pcall(State.getCoins)
		local coinsName = if okName and type(name) == "string" then name else "Münzen"
		local rate, paused = petRate()
		if rate <= 0 then
			return coinsName
		end
		if paused then
			return `{coinsName} · deine Pets pausieren (AFK)`
		end
		return `{coinsName} · deine Pets: +{Kit.fmt.large(rate)} pro Sekunde`
	end)
	-- Shop-Ausbau 08.12.2026: Tooltip zeigt die wirkenden Glück-Faktoren einzeln (Reihenfolge `order` der
	-- Aufschlüsselung bzw. Luck.stacking.order) und den Hinweis, wenn der Boost-Deckel griff.
	local LUCK_FACTOR_NAMES = {
		streak = "Serie",
		rebirth = "Rebirth",
		gamepass = "Glück-Pass",
		playtimeBoost = "2× Glück gratis",
		potion = "Glückstrank",
		maxLuck = "Max-Glück",
		server = "Server-Glück",
		event = "Event",
	}
	local function luckTooltip(): string
		local lines = {
			"Dein Glück beim Öffnen von Eiern. Es erhöht nur die Chance auf seltene Dinos. Alle Faktoren werden multipliziert.",
		}
		local luck = State.get("luck")
		if type(luck) ~= "table" then
			return lines[1]
		end
		-- Shop-Ausbau 08.12.2026 (multiplikativ): Grundglück, danach alle Faktoren
		if tonumber(luck.additive) then
			-- mega fast-paced 08.12.2026: Züge zählen auch (erspieltes Glück aus Siegen und Zügen)
			-- 08.12.2026: Pets geben kein Glück mehr (nur Münzen), daher nicht mehr in der Aufzählung.
			table.insert(lines, `Grundglück (Basis + Siege + Züge): {LuckConfig.formatLuck(tonumber(luck.additive))}`)
		end
		local stacking = if type(LuckConfig.stacking) == "table" then LuckConfig.stacking else {}
		local order = if type(luck.order) == "table" then luck.order else stacking.order
		for _, factor in (if type(order) == "table" then order else {}) do
			local name = LUCK_FACTOR_NAMES[factor]
			local value = tonumber(luck[factor])
			if name and value and value > 1 then
				if factor == "server" then
					name = if luck.serverSource == "afterglow" then BoostInfo.text("afterglowLabel") else BoostInfo.text("serverLuckLabel")
				elseif factor == "playtimeBoost" then
					name = BoostInfo.text("luckBoostLabel")
				end
				table.insert(lines, `{name}: {BoostInfo.mult(value)}`)
			end
		end
		if BoostInfo.capped() then
			table.insert(lines, BoostInfo.cappedText())
		end
		return table.concat(lines, "\n")
	end
	Kit.tooltip(luckPill.frame, luckTooltip)
	Kit.tooltip(slotsPill.frame, "Belegte / alle Plätze im Inventar")
	Kit.tooltip(potionPill.frame, "Restzeit des Glückstranks")
	Kit.tooltip(rebirthPill.frame, "Deine Rebirths und der Rebirth-Faktor (multipliziert dein Glück). Tippen öffnet das Rebirth-Fenster.")

	--- Grosse Zahl kurz: bis 999'999 ganz ("12'345"), darüber "1,23 Mio." (Config/Luck.formatLarge).
	local function shortNumber(value: number): string
		return Kit.fmt.large(math.max(0, value))
	end

	local function refreshCurrency()
		local amount = State.getCurrency()
		currencyPill.setText(shortNumber(amount))
	end

	-- Münzen-Wirtschaft 08.12.2026: Stand aus State "coins" (Remote Inventory.Coins und Inventar-Schnappschuss,
	-- State.getCoins). Fehlt er oder ist er keine Zahl, steht 0 da (nichts darf abstürzen).
	local function refreshCoins()
		local ok, value = pcall(State.getCoins)
		if not ok then
			ok, value = pcall(State.get, "coins")
		end
		local amount = if ok and type(value) == "number" and value == value then value else 0
		coinsPill.setText(shortNumber(amount))
	end

	--- Schwebende Zahl "+N" / "-N" über dem Münzen-Stand, steigt auf und verblasst (State "coinsDelta").
	local function floatCoins(payload)
		if type(payload) ~= "table" then
			return
		end
		local delta = tonumber(payload.delta)
		if delta == nil or delta ~= delta or delta == 0 or SETTINGS.coinFloatSkipReasons[tostring(payload.reason)] then
			return
		end
		local label = Kit.new("TextLabel", {
			Name = "CoinFloat",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(0, 24),
			AutomaticSize = Enum.AutomaticSize.X,
			Text = (if delta > 0 then "+" else "-") .. Kit.fmt.large(math.abs(delta)),
			Font = Theme.font.title,
			TextSize = Theme.textSize.large,
			TextColor3 = if delta > 0 then Theme.colors.success else Theme.colors.danger,
			ZIndex = 6,
			textStroke = { color = Theme.colors.outline, thickness = 2 },
		}, coinsPill.frame)
		local info = TweenInfo.new(SETTINGS.coinFloatSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(label, info, {
			Position = UDim2.new(0.5, 0, 0.5, -SETTINGS.coinFloatRise),
			TextTransparency = 1,
		}):Play()
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke then
			TweenService:Create(stroke, info, { Transparency = 1 }):Play()
		end
		task.delay(SETTINGS.coinFloatSeconds + 0.05, function()
			label:Destroy()
		end)
	end

	local function refreshPetRate()
		local rate, paused = petRate()
		rateBadge.Visible = rate > 0
		rateBadge.Text = `+{Kit.fmt.large(rate)}/s`
		rateBadge.BackgroundColor3 = if paused then Theme.colors.disabled else Theme.colors.success
		rateBadge.TextColor3 = if paused then Theme.colors.disabledText else Theme.colors.text
	end

	local function refreshSlots()
		local inventory = State.get("inventory")
		if type(inventory) ~= "table" then
			return
		end
		slotsPill.setText(`{inventory.used or 0}/{inventory.slots or 0}`)
		slotsPill.setTextColor(if inventory.full then Theme.colors.danger else Theme.colors.text)
		slotsPill.setColor(if inventory.full then Theme.colors.danger else Theme.colors.info)
		handle.setBadge("Inventory", if inventory.full then "!" else nil)
	end

	local function potionInfo()
		local luck = State.get("luck")
		if type(luck) == "table" and luck.potionActive and luck.potionExpiresAt then
			return true, luck.potionExpiresAt
		end
		local status = State.get("monetization")
		local potion = if type(status) == "table" then status.luckPotion else nil
		if type(potion) == "table" and potion.active and potion.expiresAt then
			return true, potion.expiresAt
		end
		return false, nil
	end

	local function refreshPotion()
		potionToken += 1
		local token = potionToken
		local active, expiresAt = potionInfo()
		if not active or Util.secondsUntil(expiresAt) <= 0 then
			potionPill.frame.Visible = false
			return
		end
		potionPill.frame.Visible = true
		task.spawn(function()
			while alive and token == potionToken do
				local remaining = Util.secondsUntil(expiresAt)
				if remaining <= 0 then
					potionPill.frame.Visible = false
					return
				end
				potionPill.setText(Kit.fmt.duration(remaining))
				task.wait(1)
			end
		end)
	end

	--- Rebirth-Faktor kurz für die Marke. mega fast-paced 08.12.2026: F = 1,25^r wächst schnell (×1,95 nach 3, ×9,31
	--- nach 10, über ×1'000 ab 31 Rebirths): bis ×999 wie überall ("×1,95"), darüber "×70'065" bzw. "×4,91 Mrd.",
	--- ganz gross wissenschaftlich, damit die Marke nicht überläuft.
	local function factorText(factor: number): string
		if factor < 1000 then
			return LuckConfig.formatMultiplier(factor)
		end
		if factor >= 1e15 then
			return "×" .. (string.gsub(string.format("%.1e", factor), "%.", ",", 1))
		end
		return "×" .. LuckConfig.formatLarge(factor)
	end

	local readyShown = false

	local function refreshRebirth()
		local count = localPlayer:GetAttribute("Rebirths")
		if type(count) ~= "number" or count < 1 then
			rebirthPill.frame.Visible = false
			return
		end
		-- Handy: solange "Rebirth bereit!" leuchtet, ersetzt er diese Marke (Platz in der oberen Leiste)
		if compact and SETTINGS.readyHidesRebirthPillCompact and readyShown then
			rebirthPill.frame.Visible = false
			return
		end
		local factor = localPlayer:GetAttribute("RebirthFactor")
		if type(factor) ~= "number" then
			factor = RebirthConfig.getLuckFactor(count)
		end
		-- UI-Stil-Runde 08.12.2026: kurz "2 · ×2" (das Wort "Rebirth" zeigt das ♻️-Symbol; RebirthConfig.texts.hudLabel
		-- steht im Tooltip-Text oben).
		rebirthPill.setText(`{LuckConfig.formatInteger(count)} · {factorText(factor)}`)
		rebirthPill.frame.Visible = true
	end

	local function refreshLuck()
		local luck = State.get("luck")
		if type(luck) == "table" then
			local text = luck.totalText
			if text == nil and luck.total ~= nil then
				text = Kit.fmt.luck(luck.total)
			end
			luckPill.setText(text or "–")
		end
		refreshPotion()
	end

	---------------------------------------------------------------------------
	-- Auswahlfeld (Portale, Menü "Mehr")
	---------------------------------------------------------------------------
	local function closePopup()
		popupKind = nil
		if popup then
			popup.Visible = false
		end
		if catcher then
			catcher.Visible = false
		end
	end

	local function ensurePopup()
		if popup ~= nil then
			return
		end
		catcher = Kit.new("TextButton", {
			Name = "PopupCatcher",
			Size = UDim2.fromScale(1, 1),
			Text = "",
			Visible = false,
			ZIndex = 1,
			Active = true,
		}, layer)
		catcher.Activated:Connect(closePopup)
		popup = Kit.new("Frame", {
			Name = "Popup",
			AnchorPoint = Vector2.new(0.5, 1),
			Size = UDim2.fromOffset(SETTINGS.popupWidth, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = Theme.colors.window,
			BackgroundTransparency = 0,
			Visible = false,
			ZIndex = 3,
			corner = Theme.corner.m,
			stroke = { color = Theme.colors.outline, thickness = Theme.strokeWidth.button },
			gradient = Theme.gradients.panel,
			pad = 8,
			list = { dir = "V", gap = 6 },
		}, layer)
	end

	--- Zeigt das Auswahlfeld am Knopf `anchor`: "menu" rechts neben dem Knopf links (Mehr), sonst über dem Knopf.
	local function openPopup(kind: string, anchor, entries, onPick)
		ensurePopup()
		if popupKind == kind and popup.Visible then
			closePopup()
			return
		end
		Kit.clear(popup)
		table.clear(popupBadges)
		for index, entry in entries do
			local button = Kit.button({
				parent = popup,
				text = entry.text,
				icon = entry.icon,
				style = entry.style or "secondary",
				size = UDim2.new(1, 0, 0, SETTINGS.popupButtonHeight),
				layoutOrder = index,
				zIndex = 4,
				textSize = Theme.textSize.body,
				onClick = function()
					closePopup()
					onPick(entry)
				end,
			})
			local badge = addBadge(button)
			badge.ZIndex = 6
			popupBadges[entry.id] = badge
			applyBadge(badge, badges[entry.id])
		end
		-- Position: am Knopf, innerhalb des Bildschirms
		-- STUDIO-TEST: AbsolutePosition/UIScale-Umrechnung auf Handy und PC prüfen (Feld muss am Knopf stehen).
		local scale = Kit.getScale()
		local rel = (anchor.AbsolutePosition - layer.AbsolutePosition) / scale
		local size = anchor.AbsoluteSize / scale
		local viewport = Kit.getViewport()
		if kind == "menu" then
			-- rechts neben dem Knopf "Mehr" (Leiste links), vertikal im Bild gehalten (Höhe geschätzt)
			local halfHeight = (#entries * (SETTINGS.popupButtonHeight + 6) + 16) / 2
			local y = math.clamp(rel.Y + size.Y / 2, halfHeight + 6, math.max(halfHeight + 6, viewport.Y - halfHeight - 6))
			popup.AnchorPoint = Vector2.new(0, 0.5)
			popup.Position = UDim2.fromOffset(rel.X + size.X + 14, y)
		else
			local half = SETTINGS.popupWidth / 2 + 6
			local x = math.clamp(rel.X + size.X / 2, half, math.max(half, viewport.X - half))
			popup.AnchorPoint = Vector2.new(0.5, 1)
			popup.Position = UDim2.fromOffset(x, rel.Y - 10)
		end
		popupKind = kind
		catcher.Visible = true
		popup.Visible = true
	end

	---------------------------------------------------------------------------
	-- Knopf-Aktionen (links und unten)
	---------------------------------------------------------------------------
	local function onBarAction(button, anchor)
		if button.window then
			ctx.open(button.window)
		elseif button.action == "eggs" or button.action == "draw" then
			-- Eier statt Packs 09.12.2026: Eier-Reiter des Shops im aktuellen Zeitalter (kein Portal-Auswahlfeld mehr)
			if not ctx.open("Shop", { tab = "packs", age = WorldLock.currentAge() }) then
				Kit.toast("Der Shop ist gerade nicht verfügbar.", "warning")
			end
		elseif button.action == "battle" then
			ctx.closeAll()
			if not ctx.callController("BattleUIController", "open") then
				Kit.toast("Das Kampf-Fenster ist noch nicht verfügbar.", "warning")
			end
		elseif button.action == "menu" then
			openPopup("menu", anchor, MENU_ENTRIES, function(entry)
				ctx.open(entry.id)
			end)
		end
	end

	---------------------------------------------------------------------------
	-- Leiste links: runde Menü-Knöpfe (2 Spalten, mittig vertikal)
	---------------------------------------------------------------------------
	local sideSize = if compact then SETTINGS.sideButtonCompact else SETTINGS.sideButton
	local sideRows = math.ceil(#SIDE_BUTTONS / SETTINGS.sideColumns)
	local sideBar = Kit.new("Frame", {
		Name = "SideBar",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, SETTINGS.sideLeft, 0.5, 0),
		Size = UDim2.fromOffset(
			SETTINGS.sideColumns * sideSize + (SETTINGS.sideColumns - 1) * SETTINGS.sideGap,
			sideRows * sideSize + (sideRows - 1) * SETTINGS.sideGap
		),
		ZIndex = 2,
		grid = { cell = Vector2.new(sideSize, sideSize), gap = SETTINGS.sideGap },
	}, layer)

	for index, def in SIDE_BUTTONS do
		local entry
		entry = Kit.iconButton({
			parent = sideBar,
			name = "Side_" .. def.id,
			icon = def.icon,
			text = def.text,
			color = Theme.colors[def.color] or Theme.colors.info,
			size = sideSize,
			layoutOrder = index,
			zIndex = 2,
			onClick = function()
				onBarAction(def, entry.frame)
			end,
		})
		barButtons[def.id] = entry.frame
		barBadges[def.id] = entry.badge
		local hint = if def.window then keyHint(def.window) elseif def.action == "menu" then keyHint("Menu") else nil
		Kit.tooltip(entry.frame, if hint then `{def.text} ({hint})` else def.text)
	end

	---------------------------------------------------------------------------
	-- Unten Mitte: "Rebirth bereit!" (nur wenn möglich) über [Ziehen] [Kampf]
	---------------------------------------------------------------------------
	local bottomArea = Kit.new("Frame", {
		Name = "BottomArea",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -SETTINGS.bottomMargin),
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		ZIndex = 2,
		list = { dir = "V", gap = 12, ha = "Center", va = "Bottom" },
	}, layer)

	-- mega fast-paced 08.12.2026: "Rebirth bereit!" – leuchtender Knopf, nur solange das Spieler-Attribut RebirthReady
	-- true ist (RebirthService: alle Bedingungen erfüllt; Kampf/Handel/Ziehung sperren erst beim Druck). Tippen öffnet
	-- das Rebirth-Fenster (wie die Rebirth-Marke).
	-- UI-Stil-Runde 08.12.2026: liegt jetzt über den grossen Knöpfen unten (Theme.colors.rebirth), pulsiert (Kit.pulse,
	-- UIScale, ändert die Lage der anderen Knöpfe nicht) und hat Glanz am Rand (Kit.shine).
	-- STUDIO-TEST: Leuchten gut sichtbar, aber nicht störend? Nichts springt beim Pulsieren?
	local readyColor: Color3 = Theme.colors.rebirth or Theme.colors.accent
	local readyButton = Kit.new("TextButton", {
		Name = "RebirthReady",
		Size = UDim2.fromOffset(
			if compact then SETTINGS.readyWidthCompact else SETTINGS.readyWidth,
			if compact then SETTINGS.readyHeightCompact else SETTINGS.readyHeight
		),
		LayoutOrder = 1,
		BackgroundColor3 = readyColor,
		BackgroundTransparency = 0,
		AutoButtonColor = false,
		Text = `{Theme.emoji("rebirth")} {RebirthConfig.texts.hudReadyLabel}`,
		Font = Theme.font.title,
		TextSize = if compact then Theme.textSize.large else Theme.textSize.header,
		TextColor3 = Theme.colors.text,
		Visible = false,
		ZIndex = 2,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = SETTINGS.readyStrokeThin },
		gradient = Theme.gradients.button,
		onClick = function()
			ctx.open("Rebirth")
		end,
	}, bottomArea)
	Kit.bounce(readyButton)
	Kit.tooltip(readyButton, "Alle Bedingungen für den Rebirth sind erfüllt. Tippen öffnet das Rebirth-Fenster.")
	local readyStroke: UIStroke? = nil
	for _, child in readyButton:GetChildren() do
		if child:IsA("UIStroke") and child.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
			readyStroke = child
			break
		end
	end
	local readyTween: Tween? = nil
	local stopReadyPulse: (() -> ())? = nil
	local stopReadyShine: (() -> ())? = nil

	-- Eier statt Packs 09.12.2026: Fortschritt im Zeitalter ("⚔️ Kreide · Trainer 2/3", UI/WorldLock.luau) über den
	-- grossen Knöpfen. Ersetzt die alte Anzeige von Welt/Etappe und Glücks-Schwellen. Tippen: Trainer-Liste.
	-- STUDIO-TEST: Lesbar über den Knöpfen, auch mit "Rebirth bereit!" darüber (Handy quer)?
	local progressButton = Kit.new("TextButton", {
		Name = "AgeProgress",
		Size = UDim2.fromOffset(if compact then SETTINGS.progressWidthCompact else SETTINGS.progressWidth, if compact then 26 else 30),
		LayoutOrder = 2,
		BackgroundColor3 = Theme.colors.panelDark,
		BackgroundTransparency = 0.15,
		AutoButtonColor = false,
		Text = "",
		Font = Theme.font.title,
		TextSize = if compact then Theme.textSize.small + 1 else Theme.textSize.body,
		TextColor3 = Theme.colors.text,
		ZIndex = 2,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = 2 },
		textStroke = { color = Theme.colors.outline, thickness = 1.5 },
		onClick = function()
			if not ctx.callController("BattleUIController", "openTrainer", WorldLock.currentAge()) then
				Kit.toast("Die Trainer-Liste ist gerade nicht verfügbar.", "warning")
			end
		end,
	}, bottomArea)
	Kit.bounce(progressButton)
	local function refreshProgress()
		progressButton.Text = `{Theme.emoji("battle")} {WorldLock.progressText()}`
	end
	Kit.tooltip(progressButton, function()
		local age = WorldLock.currentAge()
		local nextStep = WorldLock.nextFight(age)
		if nextStep == nil then
			return `{age}: alle Trainer und der Boss besiegt. Tippen öffnet die Trainer-Liste.`
		end
		return `Nächster Kampf: {WorldLock.fightLabel(age, nextStep, true)}. Trainer öffnen neue Eier, der Boss das nächste Zeitalter.`
	end)

	local bottomBar = Kit.new("Frame", {
		Name = "BottomBar",
		Size = UDim2.fromOffset(0, if compact then SETTINGS.mainHeightCompact else SETTINGS.mainHeight),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 3,
		ZIndex = 2,
		list = { dir = "H", gap = SETTINGS.mainGap, va = "Center", ha = "Center" },
	}, bottomArea)

	for index, def in MAIN_BUTTONS do
		local frame
		frame = Kit.button({
			parent = bottomBar,
			text = def.text,
			icon = def.icon,
			style = def.style,
			width = if compact then SETTINGS.mainWidthCompact else SETTINGS.mainWidth,
			height = if compact then SETTINGS.mainHeightCompact else SETTINGS.mainHeight,
			textSize = if compact then Theme.textSize.large else Theme.textSize.header,
			layoutOrder = index,
			zIndex = 2,
			name = "Bar_" .. def.id,
			onClick = function()
				onBarAction(def, frame)
			end,
		})
		barButtons[def.id] = frame
		barBadges[def.id] = addBadge(frame)
	end

	--- Leuchten des Knopfs "Rebirth bereit!": Rand pulsiert (Dicke, hell), Glanz läuft am Rand, der Knopf federt.
	--- Läuft nur, solange er sichtbar ist.
	local function setReadyGlow(on: boolean)
		if readyTween then
			readyTween:Cancel()
			readyTween = nil
		end
		if stopReadyPulse then
			stopReadyPulse()
			stopReadyPulse = nil
		end
		if stopReadyShine then
			stopReadyShine()
			stopReadyShine = nil
		end
		if readyStroke == nil then
			return
		end
		readyStroke.Thickness = SETTINGS.readyStrokeThin
		readyStroke.Transparency = 0
		readyStroke.Color = if on then Theme.colors.text else Theme.colors.outline
		if on then
			local tween = TweenService:Create(
				readyStroke,
				TweenInfo.new(SETTINGS.readyPulseSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ Thickness = SETTINGS.readyStrokeThick }
			)
			tween:Play()
			readyTween = tween
			stopReadyShine = Kit.shine(readyStroke, readyColor:Lerp(Theme.colors.text, 0.35))
			stopReadyPulse = Kit.pulse(readyButton, SETTINGS.readyPulseScale, SETTINGS.readyPulsePeriod)
		end
	end

	local function refreshReady()
		local ready = localPlayer:GetAttribute("RebirthReady") == true
		if ready ~= readyShown then
			readyShown = ready
			readyButton.Visible = ready
			setReadyGlow(ready)
		end
		refreshRebirth()
	end

	---------------------------------------------------------------------------
	-- Öffentliche Funktionen
	---------------------------------------------------------------------------
	--- Roter Punkt an einem Fenster-Knopf (id = Fenster-ID, z. B. "Trade", "SeasonPass"). text = nil entfernt ihn.
	function handle.setBadge(id: string, text: string?)
		badges[id] = text
		applyBadge(barBadges[id], text)
		applyBadge(popupBadges[id], text)
		local any = false
		for _, entry in MENU_ENTRIES do
			if badges[entry.id] then
				any = true
				break
			end
		end
		applyBadge(barBadges.Menu, if any then "!" else nil)
	end

	function handle.setVisible(visible: boolean)
		topBar.Visible = visible
		sideBar.Visible = visible
		bottomArea.Visible = visible
		if not visible then
			closePopup()
		end
	end

	function handle.closePopup()
		closePopup()
	end

	function handle.destroy()
		alive = false
		setReadyGlow(false)
		topBar:Destroy()
		sideBar:Destroy()
		bottomArea:Destroy()
		if popup then
			popup:Destroy()
		end
		if catcher then
			catcher:Destroy()
		end
	end

	---------------------------------------------------------------------------
	-- Verdrahtung
	---------------------------------------------------------------------------
	State.on("inventory", function()
		refreshCurrency()
		refreshSlots()
	end)
	State.on("coins", refreshCoins)
	State.on("coinsDelta", floatCoins)
	State.on("companions", refreshPetRate)
	localPlayer:GetAttributeChangedSignal("PetCoinsPerSecond"):Connect(refreshPetRate)
	State.on("luck", refreshLuck)
	State.on("monetization", refreshPotion)
	localPlayer:GetAttributeChangedSignal("Rebirths"):Connect(refreshRebirth)
	localPlayer:GetAttributeChangedSignal("RebirthFactor"):Connect(refreshRebirth)
	-- mega fast-paced 08.12.2026: Knopf "Rebirth bereit!" (Attribut RebirthReady, setzt der RebirthService)
	localPlayer:GetAttributeChangedSignal("RebirthReady"):Connect(refreshReady)
	refreshCurrency()
	refreshCoins()
	refreshPetRate()
	refreshSlots()
	refreshLuck()
	refreshRebirth()
	refreshReady()
	refreshProgress()
	WorldLock.onChanged(refreshProgress)

	-- Kampf: HUD weg, Fenster zu
	if SETTINGS.hideInBattle then
		local function updateBattle()
			local inBattle = localPlayer:GetAttribute("InBattle") == true
			handle.setVisible(not inBattle)
			if inBattle then
				ctx.closeAll()
			end
		end
		-- STUDIO-TEST: Attribut "InBattle" (setzt BattleService) prüfen; fehlt es, bleibt das HUD einfach sichtbar.
		localPlayer:GetAttributeChangedSignal("InBattle"):Connect(updateBattle)
		updateBattle()
	end

	-- Tastenkürzel (PC)
	local keyToWindow = {}
	for id, key in SETTINGS.keys do
		keyToWindow[key] = id
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		if UserInputService:GetFocusedTextBox() ~= nil or not topBar.Visible then
			return
		end
		local id = keyToWindow[input.KeyCode]
		if id == nil then
			return
		end
		if id == "Menu" then
			onBarAction({ action = "menu" }, barButtons.Menu)
		else
			ctx.toggle(id)
		end
	end)

	return handle
end

return Hud
