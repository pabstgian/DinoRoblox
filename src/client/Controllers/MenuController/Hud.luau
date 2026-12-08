--!nonstrict
--[[
	MenuController/Hud.luau – HUD-Leiste (Agent 28).

	Oben Mitte:  [Währung] [Glück] [Dino-Plätze] [Trank-Restzeit, nur wenn aktiv] [Rebirth N · ×F, nur ab 1 Rebirth]
	             [Rebirth bereit!, leuchtet, nur solange das Spieler-Attribut RebirthReady true ist]
	             (Tippen öffnet Shop / Inventar / Rebirth-Fenster)
	Unten Mitte: [Ziehen] [Kampf] [Inventar] [Team] [Shop] [Menü]
	  Ziehen -> kleines Auswahlfeld mit den Portalen -> DrawUIController.open(portalId)
	  Kampf  -> BattleUIController.open()
	  Menü   -> Auswahlfeld mit Saison-Pass, Handel, DNA-Labor, Lexikon, Bestenlisten, Parks, Rebirth, Einstellungen
	  Gesperrte Portale (Spieler-Attribut WorldsUnlocked, UI/WorldLock.luau) stehen im Auswahlfeld mit "Ab X Glück".

	Alle Zahlen kommen aus State (Server-Schnappschüsse). Das HUD verschwindet im Kampf (Spieler-Attribut "InBattle",
	das der BattleService setzt). Tastenkürzel am PC siehe SETTINGS.keys (nicht, solange ein Textfeld Fokus hat).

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
	bottomMargin = 8,
	buttonWidth = 92,
	buttonWidthCompact = 78,
	buttonHeight = 50,
	buttonHeightCompact = 44,
	pillHeight = 32,
	pillHeightCompact = 28,
	popupWidth = 230,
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
	--- Randdicke von/bis). Kompakt (Handy) ersetzt er die Marke "Rebirth N · ×F", solange er sichtbar ist (Platz).
	readyPulseSeconds = 0.7,
	readyStrokeThin = 2,
	readyStrokeThick = 4.5,
	readyHidesRebirthPillCompact = true,
}

local BAR_BUTTONS = {
	{ id = "Draw", text = "Ziehen", style = "primary", action = "draw" },
	{ id = "Battle", text = "Kampf", style = "danger", action = "battle" },
	{ id = "Inventory", text = "Inventar", style = "secondary", window = "Inventory" },
	{ id = "Team", text = "Team", style = "secondary", window = "Team" },
	{ id = "Shop", text = "Shop", style = "success", window = "Shop" },
	{ id = "Menu", text = "Menü", style = "secondary", action = "menu" },
}

local MENU_ENTRIES = {
	{ id = "SeasonPass", text = "Saison-Pass" },
	{ id = "Trade", text = "Handel" },
	{ id = "Lab", text = "DNA-Labor" },
	{ id = "Lexicon", text = "Lexikon" },
	{ id = "Leaderboards", text = "Bestenlisten" },
	{ id = "Park", text = "Parks" },
	{ id = "Rebirth", text = "Rebirth" },
	{ id = "Settings", text = "Einstellungen" },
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

	local function addBadge(parent)
		return Kit.new("TextLabel", {
			Name = "Badge",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 2, 0, -5),
			Size = UDim2.fromOffset(22, 22),
			BackgroundColor3 = Theme.colors.danger,
			BackgroundTransparency = 0,
			Text = "!",
			TextSize = Theme.textSize.small,
			Font = Theme.font.bold,
			TextXAlignment = Enum.TextXAlignment.Center,
			Visible = false,
			ZIndex = 5,
			corner = Theme.corner.round,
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
	-- Obere Leiste: Währung, Glück, Plätze, Trank
	---------------------------------------------------------------------------
	local topBar = Kit.new("Frame", {
		Name = "TopBar",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, SETTINGS.topY),
		Size = UDim2.fromOffset(0, if compact then SETTINGS.pillHeightCompact else SETTINGS.pillHeight),
		AutomaticSize = Enum.AutomaticSize.X,
		list = { dir = "H", gap = 6, va = "Center", ha = "Center" },
	}, layer)

	local function makePill(name: string, order: number, textColor: Color3, onClick)
		local pill = Kit.new("TextButton", {
			Name = name,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, if compact then SETTINGS.pillHeightCompact else SETTINGS.pillHeight),
			LayoutOrder = order,
			BackgroundColor3 = Theme.colors.panelDark,
			BackgroundTransparency = 0.12,
			Text = "",
			corner = Theme.corner.round,
			stroke = { color = Theme.colors.stroke, thickness = 1.5 },
			pad = { l = 12, r = 12 },
		}, topBar)
		local label = Kit.new("TextLabel", {
			Name = "Text",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromScale(0, 1),
			Text = "",
			TextSize = if compact then Theme.textSize.small else Theme.textSize.body - 1,
			Font = Theme.font.bold,
			TextColor3 = textColor,
		}, pill)
		pill.Activated:Connect(onClick)
		return pill, label
	end

	local currencyPill, currencyLabel = makePill("Currency", 1, Theme.colors.currency, function()
		ctx.open("Shop", { tab = "currency" })
	end)
	local luckPill, luckLabel = makePill("Luck", 2, Theme.colors.luck, function()
		ctx.open("Shop", { tab = "luck" })
	end)
	local slotsPill, slotsLabel = makePill("Slots", 3, Theme.colors.text, function()
		ctx.open("Inventory")
	end)
	local potionPill, potionLabel = makePill("Potion", 4, Theme.colors.luck, function()
		ctx.open("Shop", { tab = "luck" })
	end)
	potionPill.Visible = false
	-- Rebirth (07.12.2026): "Rebirth 2 · ×2", nur ab 1 Rebirth. Liest die Spieler-Attribute Rebirths/RebirthFactor.
	-- STUDIO-TEST: Handy quer mit Trank UND Rebirth (5 Marken oben): passt die Leiste noch neben die Roblox-Knöpfe?
	local rebirthPill, rebirthLabel = makePill("Rebirth", 5, Theme.colors.accent, function()
		ctx.open("Rebirth")
	end)
	rebirthPill.Visible = false
	-- mega fast-paced 08.12.2026: "Rebirth bereit!" – leuchtender Knopf, nur solange das Spieler-Attribut RebirthReady
	-- true ist (RebirthService: alle Bedingungen erfüllt; Kampf/Handel/Ziehung sperren erst beim Druck). Tippen öffnet
	-- das Rebirth-Fenster (wie die Rebirth-Marke). Liegt in der oberen Leiste (LayoutOrder 6) und ändert die Lage der
	-- anderen Marken nicht; das Leuchten ist ein pulsierender Rand (UIStroke, ändert die Grösse nicht).
	-- STUDIO-TEST: Leuchten gut sichtbar, aber nicht störend? Leiste bleibt mittig, nichts springt beim Pulsieren?
	-- Handy quer: ersetzt die Marke "Rebirth N · ×F", solange er sichtbar ist (passt die Leiste noch?).
	local readyColor: Color3 = Theme.colors.rebirth or Theme.colors.accent
	local readyPill, readyLabel = makePill("RebirthReady", 6, Theme.colors.text, function()
		ctx.open("Rebirth")
	end)
	readyPill.Visible = false
	readyPill.BackgroundColor3 = readyColor:Lerp(Theme.colors.panelDark, 0.35)
	readyLabel.Text = RebirthConfig.texts.hudReadyLabel
	local readyStroke: UIStroke? = nil
	for _, child in readyPill:GetChildren() do
		if child:IsA("UIStroke") and child.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
			readyStroke = child
			break
		end
	end
	if readyStroke then
		readyStroke.Color = readyColor
		readyStroke.Thickness = SETTINGS.readyStrokeThin
	end
	local readyTween: Tween? = nil
	local readyShown = false
	currencyLabel.Text = "– Fossilien"
	luckLabel.Text = "Glück –"
	slotsLabel.Text = "– Dinos"

	Kit.tooltip(currencyPill, "Deine Zweitwährung. Tippen öffnet den Shop.")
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
			"Dein Glück beim Ziehen. Es erhöht nur die Chance auf seltene Dinos. Alle Faktoren werden multipliziert.",
		}
		local luck = State.get("luck")
		if type(luck) ~= "table" then
			return lines[1]
		end
		-- Shop-Ausbau 08.12.2026 (multiplikativ): Grundglück, danach alle Faktoren
		if tonumber(luck.additive) then
			-- mega fast-paced 08.12.2026: Züge zählen auch (erspieltes Glück aus Siegen und Zügen)
			table.insert(lines, `Grundglück (Basis + Siege + Züge + Begleiter): {LuckConfig.formatLuck(tonumber(luck.additive))}`)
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
	Kit.tooltip(luckPill, luckTooltip)
	Kit.tooltip(slotsPill, "Belegte und freie Plätze im Inventar.")
	Kit.tooltip(potionPill, "Restzeit des Glückstranks.")
	Kit.tooltip(rebirthPill, "Deine Rebirths und der Rebirth-Faktor (multipliziert dein Glück). Tippen öffnet das Rebirth-Fenster.")
	Kit.tooltip(readyPill, "Alle Bedingungen für den Rebirth sind erfüllt. Tippen öffnet das Rebirth-Fenster.")

	local function refreshCurrency()
		local amount, name = State.getCurrency()
		currencyLabel.Text = `{Kit.fmt.int(amount)} {name}`
	end

	local function refreshSlots()
		local inventory = State.get("inventory")
		if type(inventory) ~= "table" then
			return
		end
		slotsLabel.Text = `{inventory.used or 0} / {inventory.slots or 0} Dinos`
		slotsLabel.TextColor3 = if inventory.full then Theme.colors.danger else Theme.colors.text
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
			potionPill.Visible = false
			return
		end
		potionPill.Visible = true
		task.spawn(function()
			while alive and token == potionToken do
				local remaining = Util.secondsUntil(expiresAt)
				if remaining <= 0 then
					potionPill.Visible = false
					return
				end
				potionLabel.Text = `Trank {Kit.fmt.duration(remaining)}`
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

	local function refreshRebirth()
		local count = localPlayer:GetAttribute("Rebirths")
		if type(count) ~= "number" or count < 1 then
			rebirthPill.Visible = false
			return
		end
		-- Handy: solange "Rebirth bereit!" leuchtet, ersetzt er diese Marke (Platz in der oberen Leiste)
		if compact and SETTINGS.readyHidesRebirthPillCompact and readyShown then
			rebirthPill.Visible = false
			return
		end
		local factor = localPlayer:GetAttribute("RebirthFactor")
		if type(factor) ~= "number" then
			factor = RebirthConfig.getLuckFactor(count)
		end
		rebirthLabel.Text = RebirthConfig.fill(RebirthConfig.texts.hudLabel, {
			count = LuckConfig.formatInteger(count),
			factor = factorText(factor),
		})
		rebirthPill.Visible = true
	end

	--- Leuchten des Knopfs "Rebirth bereit!": Rand pulsiert (Dicke und Farbe), Tween läuft nur, solange er sichtbar ist.
	local function setReadyGlow(on: boolean)
		if readyTween then
			readyTween:Cancel()
			readyTween = nil
		end
		if readyStroke == nil then
			return
		end
		readyStroke.Thickness = SETTINGS.readyStrokeThin
		readyStroke.Color = readyColor
		readyStroke.Transparency = 0
		if on then
			local tween = TweenService:Create(
				readyStroke,
				TweenInfo.new(SETTINGS.readyPulseSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{
					Thickness = SETTINGS.readyStrokeThick,
					Color = readyColor:Lerp(Color3.new(1, 1, 1), 0.6),
				}
			)
			tween:Play()
			readyTween = tween
		end
	end

	local function refreshReady()
		local ready = localPlayer:GetAttribute("RebirthReady") == true
		if ready ~= readyShown then
			readyShown = ready
			readyPill.Visible = ready
			setReadyGlow(ready)
		end
		refreshRebirth()
	end

	local function refreshLuck()
		local luck = State.get("luck")
		if type(luck) == "table" then
			local text = luck.totalText
			if text == nil and luck.total ~= nil then
				text = Kit.fmt.luck(luck.total)
			end
			luckLabel.Text = `Glück {text or "–"}`
		end
		refreshPotion()
	end

	---------------------------------------------------------------------------
	-- Auswahlfeld (Portale, Menü)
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
			BackgroundTransparency = 0.02,
			Visible = false,
			ZIndex = 2,
			corner = Theme.corner.m,
			stroke = { color = Theme.colors.stroke, thickness = 2 },
			pad = 8,
			list = { dir = "V", gap = 6 },
		}, layer)
	end

	--- Zeigt das Auswahlfeld über `anchor` (Knopf in der unteren Leiste).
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
				style = entry.style or "secondary",
				size = UDim2.new(1, 0, 0, SETTINGS.popupButtonHeight),
				layoutOrder = index,
				zIndex = 3,
				onClick = function()
					closePopup()
					onPick(entry)
				end,
			})
			local badge = addBadge(button)
			badge.ZIndex = 5
			popupBadges[entry.id] = badge
			applyBadge(badge, badges[entry.id])
		end
		-- Position: über dem Knopf, innerhalb des Bildschirms
		-- STUDIO-TEST: AbsolutePosition/UIScale-Umrechnung auf Handy und PC prüfen (Feld muss über dem Knopf stehen).
		local scale = Kit.getScale()
		local rel = (anchor.AbsolutePosition - layer.AbsolutePosition) / scale
		local size = anchor.AbsoluteSize / scale
		local viewport = Kit.getViewport()
		local half = SETTINGS.popupWidth / 2 + 6
		local x = math.clamp(rel.X + size.X / 2, half, math.max(half, viewport.X - half))
		popup.Position = UDim2.fromOffset(x, rel.Y - 8)
		popupKind = kind
		catcher.Visible = true
		popup.Visible = true
	end

	---------------------------------------------------------------------------
	-- Untere Leiste
	---------------------------------------------------------------------------
	local bottomBar = Kit.new("Frame", {
		Name = "BottomBar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -SETTINGS.bottomMargin),
		Size = UDim2.fromOffset(0, if compact then SETTINGS.buttonHeightCompact else SETTINGS.buttonHeight),
		AutomaticSize = Enum.AutomaticSize.X,
		ZIndex = 2,
		list = { dir = "H", gap = 6, va = "Center", ha = "Center" },
	}, layer)

	local function onBarAction(button, anchor)
		if button.window then
			ctx.open(button.window)
		elseif button.action == "draw" then
			local entries = {}
			for _, portal in ctx.Config.Portals.list do
				-- Gesperrte Welt: sichtbar, aber mit Schwelle (das Portal-Fenster zeigt die Sperre ausführlich)
				local locked = WorldLock.isLocked(portal.id)
				table.insert(entries, {
					id = portal.id,
					text = if locked
						then `{portal.displayName or portal.id} · {WorldLock.lockedShort(portal.id)}`
						else portal.displayName or portal.id,
					style = if locked then "ghost" else nil,
				})
			end
			if #entries == 1 then
				ctx.closeAll()
				ctx.callController("DrawUIController", "open", entries[1].id)
				return
			end
			openPopup("draw", anchor, entries, function(entry)
				ctx.closeAll()
				if not ctx.callController("DrawUIController", "open", entry.id) then
					Kit.toast("Das Zieh-Fenster ist noch nicht verfügbar.", "warning")
				end
			end)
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

	for index, button in BAR_BUTTONS do
		local frame
		frame = Kit.button({
			parent = bottomBar,
			text = button.text,
			style = button.style,
			width = if compact then SETTINGS.buttonWidthCompact else SETTINGS.buttonWidth,
			height = if compact then SETTINGS.buttonHeightCompact else SETTINGS.buttonHeight,
			textSize = if compact then Theme.textSize.small + 1 else Theme.textSize.body,
			layoutOrder = index,
			zIndex = 2,
			name = "Bar_" .. button.id,
			onClick = function()
				onBarAction(button, frame)
			end,
		})
		barButtons[button.id] = frame
		barBadges[button.id] = addBadge(frame)
		local hint = if button.window then keyHint(button.window) elseif button.action == "menu" then keyHint("Menu") else nil
		if hint then
			Kit.tooltip(frame, hint)
		end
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
		bottomBar.Visible = visible
		if not visible then
			closePopup()
		end
	end

	function handle.closePopup()
		closePopup()
	end

	function handle.destroy()
		alive = false
		if readyTween then
			readyTween:Cancel()
			readyTween = nil
		end
		topBar:Destroy()
		bottomBar:Destroy()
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
	State.on("luck", refreshLuck)
	State.on("monetization", refreshPotion)
	localPlayer:GetAttributeChangedSignal("Rebirths"):Connect(refreshRebirth)
	localPlayer:GetAttributeChangedSignal("RebirthFactor"):Connect(refreshRebirth)
	-- mega fast-paced 08.12.2026: Knopf "Rebirth bereit!" (Attribut RebirthReady, setzt der RebirthService)
	localPlayer:GetAttributeChangedSignal("RebirthReady"):Connect(refreshReady)
	refreshCurrency()
	refreshSlots()
	refreshLuck()
	refreshRebirth()
	refreshReady()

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
