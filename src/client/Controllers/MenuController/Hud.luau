--!nonstrict
--[[
	MenuController/Hud.luau – HUD der Lobby (Agent 28), Neubau Phase 2 UI 09.12.2026.

	Gebaut mit dem neuen Baukasten (UIStyle/Kit, Band "hud" = DisplayOrder 10), Stil "Sonniges Urzeittal".
	Neubau-Prompt "HUD (immer sichtbar)":
	  Glück         Kleeblatt, Glückszahl (State "luck".totalText), Serien-Multiplikator (luck.streak) als Pille
	  Währungen     Münzen (State "coins", Marke "+X/s" der Pets, schwebende "+N" bei Gutschrift) und Fossilien
	  Menü-Knöpfe   runde Knöpfe mit Icon, Beschriftung und rotem Punkt: Store, Inventar, Team, Index, Handel,
	                Rebirth, Belohnung (Spielzeit, PlaytimeController), Mehr (Saison-Pass, Fuser, Bestenlisten,
	                Parks, Optionen)
	  Unten Mitte   grosser roter Knopf "KÄMPFEN" (BattleUIController.open), darüber der Fortschritt im Zeitalter
	                ("⚔️ Kreide · Trainer 2/3", UI/WorldLock, Tippen: Trainer-Liste) und, nur wenn möglich,
	                "Rebirth bereit!" (Spieler-Attribut RebirthReady, pulsiert)
	  Oben          aktive Boosts mit Restzeit (BoostHud.luau, gleiches Band)

	Lage (virtuelle Pixel, UIStyle-Skalierung):
	  PC (Maus/Tastatur)   Glück und darunter Münzen + Fossilien unten links (wie der Prompt), Menü-Knöpfe in
	                       2 Spalten links Mitte.
	  Handy/Tablet (Touch) Unten links liegt der Roblox-Joystick: dort bleibt alles frei (SETTINGS.joystickZone).
	                       Glück, Münzen und Fossilien stehen in einer Reihe oben links, die Menü-Knöpfe in
	                       4 Spalten × 2 Reihen darunter; Boosts oben rechts (BoostHud).
	  Wechselt die Art (Handy gedreht, Fenstergrösse), wird das HUD neu aufgebaut.

	Alle Zahlen kommen aus State (Server-Schnappschüsse); der Client zeigt nur an. Im Kampf (Spieler-Attribut
	"InBattle") ist das HUD weg. Solange ein Fenster des alten Kits (ScreenGui "DinoMenus", gleiche DisplayOrder 10)
	offen ist, blendet sich das HUD aus, damit es nie darüber liegt. Tafeln des neuen Kits liegen im Band "menus"
	(16) mit Abdunkeln darüber. Tastenkürzel am PC siehe SETTINGS.keys (nicht, solange ein Textfeld Fokus hat).

	    local hud = Hud.new(ctx)
	    hud.setBadge("Trade", "2")      -- roter Punkt (Text oder nil)
	    hud.setVisible(false)
	    hud.closePopup()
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
local UIKit = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript)

local Theme = UIKit.Theme
local C = Theme.colors

-- Offene Werte (Standard, leicht änderbar). Masse in virtuellen Pixeln.
local SETTINGS = {
	margin = Theme.device.margin,
	--- Menü-Knöpfe (rund). Handy: 52 (>= Theme.device.minTouchTarget).
	sideButton = Theme.sizes.hudSideButton,
	sideButtonCompact = 52,
	sideColumns = 2, -- PC: 2 Spalten × 5 Reihen, links Mitte (Referenz: Kacheln 2 Spalten)
	sideColumnsTouch = 5, -- Touch: 5 Spalten × 2 Reihen, oben links unter Glück/Währungen
	sideGapX = 10,
	sideGapXCompact = 8,
	sideGapY = 20, -- Platz für die Beschriftung unter der Kachel
	sideGapYCompact = 14,
	--- Währungen und Glück
	currencyWidth = 160,
	currencyWidthCompact = 116,
	currencyHeight = 40,
	currencyHeightCompact = 32,
	luckWidth = 250,
	luckWidthCompact = 190,
	luckHeight = 62,
	luckHeightCompact = 44,
	--- Unten Mitte
	fightWidth = Theme.sizes.fightButtonWidth,
	fightWidthCompact = 190,
	fightHeight = Theme.sizes.fightButtonHeight,
	fightHeightCompact = 60,
	progressWidth = 340, -- Zeitalter-Fortschrittsbalken über KÄMPFEN
	progressWidthCompact = 260,
	progressHeight = 34,
	progressHeightCompact = 28,
	readyWidth = 270,
	readyWidthCompact = 220,
	readyHeight = 52,
	readyHeightCompact = 42,
	bottomGap = 10,
	--- Auswahlfeld "Mehr"
	popupWidth = 230,
	popupButtonHeight = 46,
	--- Touch: Bereich unten links (Breite, Höhe ab Unterkante), in dem nichts liegen darf (Roblox-Joystick).
	-- STUDIO-TEST: auf echten Handys prüfen (DynamicThumbstick erscheint dort, wo der Daumen aufsetzt).
	joystickZone = Vector2.new(250, 165),
	--- Tastenkürzel am PC: Fenster-ID -> Taste.
	keys = {
		Inventory = Enum.KeyCode.I,
		Team = Enum.KeyCode.T,
		Shop = Enum.KeyCode.B,
		Lexicon = Enum.KeyCode.L,
		SeasonPass = Enum.KeyCode.P,
	},
	--- Das HUD ausblenden, solange das Spieler-Attribut "InBattle" true ist.
	hideInBattle = true,
	--- "Rebirth bereit!": Federn (UIScale 1 .. readyPulseScale, Halbwelle in s) und Glanz alle readySweepEvery s.
	readyPulseScale = 1.06,
	readyPulseHalf = 0.6,
	readySweepEvery = 2.2,
	--- Münzen-Wirtschaft 08.12.2026: schwebende Zahl "+N" an den Münzen bei jeder Gutschrift/Ausgabe
	--- (State "coinsDelta"). Dauer, Steig-Höhe und Gründe ohne Zahl (Pets: dafür gibt es "+X/s").
	coinFloatSeconds = 1.1,
	coinFloatRise = 34,
	coinFloatSkipReasons = { pet = true, sync = true },
	--- Takt für Spielzeit-Knopf, Sichtbarkeit und Glanz (Sekunden).
	tickSeconds = 0.5,
}

--- Menü-Kacheln (Reihenfolge = Anordnung). color = Theme.families- oder Theme.buttons-Schlüssel.
--- 10.12.2026: Kachelfarbe kontrastiert mit dem Icon (Inventar gelb, weil der Rucksack blau ist).
--- 10.12.2026: ohne "Fuser" (nur an der Fusions-Maschine, Zone "Lab") und ohne "Mehr".
local SIDE_BUTTONS = {
	{ id = "Shop", label = "Store", icon = "shop", color = "economy", window = "Shop" },
	{ id = "Inventory", label = "Inventar", icon = "inventory", color = "yellow", window = "Inventory" },
	{ id = "Team", label = "Team", icon = "team", color = "social", window = "Team" },
	{ id = "Lexicon", label = "Index", icon = "lexicon", color = "amber", window = "Lexicon" },
	{ id = "Trade", label = "Handel", icon = "trade", color = "purple", window = "Trade" },
	{ id = "Rebirth", label = "Rebirth", icon = "rebirth", color = "collect", window = "Rebirth" },
	{ id = "Playtime", label = "Belohnung", icon = "gift", color = "economy", action = "playtime" },
	{ id = "Settings", label = "Optionen", icon = "settings", color = "progress", window = "Settings" },
}

--- Auswahlfeld des Knopfs "Mehr". Ein Punkt an einem dieser Fenster zeigt auch einen Punkt am Knopf "Mehr".
local MENU_ENTRIES = {
	{ id = "SeasonPass", text = "Saison-Pass", icon = "season" },
	{ id = "Leaderboards", text = "Bestenlisten", icon = "leaderboards" },
	{ id = "Park", text = "Parks", icon = "park" },
}

--- Shop-Ausbau 08.12.2026: Namen der Glück-Faktoren im Tooltip (Reihenfolge `order` der Aufschlüsselung).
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

local Hud = {}

function Hud.new(ctx)
	local OldKit = ctx.Kit -- Tooltips und Meldungen (bisheriges Kit, eigenes ScreenGui)
	local State = ctx.State

	local localPlayer = Players.LocalPlayer
	local root = UIKit.screen("hud")
	local holder: Frame = UIKit.new("Frame", { Name = "Hud", Size = UDim2.fromScale(1, 1) }, root)

	local handle = {}
	local badges: { [string]: string? } = {}
	local badgeViews: { [string]: any } = {}
	local popupBadgeViews: { [string]: any } = {}
	local ui: any = nil
	local modeKey = ""
	local alive = true
	local wantVisible = true
	local popup: Frame? = nil
	local catcher: TextButton? = nil
	local popupKind: string? = nil
	local readyShown = false
	local readyStop: (() -> ())? = nil
	local lastReadySweep = 0

	---------------------------------------------------------------------------
	-- Hilfen
	---------------------------------------------------------------------------
	local function pairOf(key: string): any
		return Theme.families[key] or Theme.buttons[key] or Theme.buttons.info
	end

	--- Roter Punkt mit Text ("!", "3") oben rechts an `parent` (wie Kit.badge, aber mit beliebigem Text).
	local function makeBadge(parent: GuiObject)
		local size = Theme.sizes.badge
		local frame: Frame = UIKit.new("Frame", {
			Name = "Badge",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -size * 0.25, 0, size * 0.25),
			Size = UDim2.fromOffset(size, size),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = C.badge,
			BackgroundTransparency = 0,
			ZIndex = 30,
			corner = Theme.corner.badge,
			stroke = { color = C.outline, thickness = Theme.stroke.badge },
			pad = { l = 6, r = 6 },
			Visible = false,
		}, parent)
		local label: TextLabel = UIKit.text({
			Name = "Count",
			text = "",
			size = Theme.textSize.small,
			font = "number",
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			ZIndex = 31,
		}, frame)
		local current: string? = nil
		local view = { frame = frame }
		function view.set(text: string?)
			local show = text ~= nil and text ~= ""
			frame.Visible = show
			if show then
				label.Text = text :: string
				if text ~= current then
					UIKit.fx.pop(frame)
				end
			end
			current = if show then text else nil
		end
		return view
	end

	local function keyHint(id: string): string?
		local key = SETTINGS.keys[id]
		if key and not UIKit.isTouch() then
			return `Taste {key.Name}`
		end
		return nil
	end

	local function tooltip(target: GuiObject, content: any)
		-- STUDIO-TEST: Tooltip-Ebene liegt im alten ScreenGui "DinoMenus" (DisplayOrder 10, wie das HUD-Band)
		pcall(OldKit.tooltip, target, content)
	end

	local function toast(text: string, kind: string?)
		pcall(OldKit.toast, text, kind)
	end

	--- Unsichtbare Klickfläche über einem Anzeige-Element (Währung, Glück) mit Federn.
	local function clickable(frame: GuiObject, onClick: () -> ())
		local hit: TextButton = UIKit.new("TextButton", {
			Name = "Hit",
			Text = "",
			AutoButtonColor = false,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 20,
			textStroke = false,
		}, frame)
		UIKit.fx.interactive(hit, frame, nil)
		hit.Activated:Connect(function()
			UIKit.sound("click")
			onClick()
		end)
		return hit
	end

	---------------------------------------------------------------------------
	-- Werte (State)
	---------------------------------------------------------------------------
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

	local function coinsAmount(): number
		local ok, value = pcall(State.getCoins)
		if not ok then
			ok, value = pcall(State.get, "coins")
		end
		return if ok and type(value) == "number" and value == value then value else 0
	end

	--- Glückszahl kurz: bis 999 wie überall (Config/Luck.formatLuck, "1,25"), darüber abgekürzt ("1,3K").
	local function luckText(luck: any): string
		local total = tonumber(luck.total)
		-- Feste Chancen 10.12.2026: Glück ist nur noch gekauftes Glück, Anzeige als Faktor ("×1", "×2")
		if LuckConfig.onlyPurchasedLuck == true and total then
			return LuckConfig.formatMultiplier(total)
		end
		if total and total >= 1000 then
			return Theme.abbreviate(total)
		end
		if type(luck.totalText) == "string" then
			return luck.totalText
		end
		return if total then LuckConfig.formatLuck(total) else "–"
	end

	--- Rebirth-Faktor kurz (mega fast-paced 08.12.2026: F wächst schnell, darüber abgekürzt).
	local function factorText(factor: number): string
		if factor < 1000 then
			return LuckConfig.formatMultiplier(factor)
		end
		return "×" .. Theme.abbreviate(factor)
	end

	local function luckTooltip(): string
		local lines = {
			"Die Ei-Chancen sind fest. Nur gekauftes Glück (Glück-Pass, Glückstrank, Max-Glück, Server-Glück) erhöht die Chance auf seltene Dinos. Siege geben kein Glück.",
		}
		local luck = State.get("luck")
		if type(luck) ~= "table" then
			return lines[1]
		end
		if tonumber(luck.additive) and LuckConfig.onlyPurchasedLuck ~= true then
			table.insert(lines, `Grundglück (Basis + Siege + Züge): {LuckConfig.formatLuck(tonumber(luck.additive))}`)
		end
		local stacking = if type(LuckConfig.stacking) == "table" then LuckConfig.stacking else {}
		local order = if type(luck.order) == "table" then luck.order else stacking.order
		for _, factor in (if type(order) == "table" then order else {}) do
			local name = LUCK_FACTOR_NAMES[factor]
			local value = tonumber(luck[factor])
			if name and value and value > 1 then
				if factor == "server" then
					name = if luck.serverSource == "afterglow"
						then BoostInfo.text("afterglowLabel")
						else BoostInfo.text("serverLuckLabel")
				elseif factor == "playtimeBoost" then
					name = BoostInfo.text("luckBoostLabel")
				end
				table.insert(lines, `{name}: {BoostInfo.mult(value)}`)
			end
		end
		local streakCount = tonumber(luck.streakCount) or 0
		if streakCount > 0 and LuckConfig.onlyPurchasedLuck ~= true then
			table.insert(lines, `Serie: {streakCount} Siege in Folge`)
		end
		local rebirths = localPlayer:GetAttribute("Rebirths")
		if type(rebirths) == "number" and rebirths > 0 then
			local factor = localPlayer:GetAttribute("RebirthFactor")
			if type(factor) ~= "number" then
				factor = RebirthConfig.getCoinFactor(rebirths)
			end
			table.insert(lines, `Rebirths: {LuckConfig.formatInteger(rebirths)} (Münzen {factorText(factor)})`)
		end
		if BoostInfo.capped() then
			table.insert(lines, BoostInfo.cappedText())
		end
		return table.concat(lines, "\n")
	end

	---------------------------------------------------------------------------
	-- Auswahlfeld "Mehr"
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
		local c: TextButton = UIKit.new("TextButton", {
			Name = "PopupCatcher",
			Text = "",
			AutoButtonColor = false,
			Size = UDim2.fromScale(1, 1),
			Visible = false,
			ZIndex = 40,
			textStroke = false,
		}, holder)
		c:SetAttribute("AutoClickSound", false)
		c.Activated:Connect(closePopup)
		catcher = c
		popup = UIKit.new("Frame", {
			Name = "Popup",
			Size = UDim2.fromOffset(SETTINGS.popupWidth, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = C.white,
			BackgroundTransparency = 0,
			Visible = false,
			ZIndex = 41,
			corner = Theme.corner.panel,
			stroke = { color = C.outline, thickness = Theme.stroke.panel },
			gradient = { top = C.panelTop, bottom = C.panelBottom },
			pad = 10,
			list = { dir = "V", gap = 8, ha = "Center" },
		}, holder)
	end

	--- Zeigt das Auswahlfeld rechts neben dem Knopf `anchor` (vertikal im Bild gehalten).
	local function openPopup(kind: string, anchor: GuiObject, entries, onPick)
		ensurePopup()
		local frame = popup :: Frame
		if popupKind == kind and frame.Visible then
			closePopup()
			return
		end
		UIKit.clear(frame)
		table.clear(popupBadgeViews)
		for index, entry in entries do
			local button = UIKit.button({
				parent = frame,
				name = "Entry_" .. entry.id,
				text = entry.text,
				icon = entry.icon,
				color = "info",
				size = Vector2.new(SETTINGS.popupWidth - 20, SETTINGS.popupButtonHeight),
				layoutOrder = index,
				textSize = Theme.textSize.body + 1,
				onClick = function()
					closePopup()
					onPick(entry)
				end,
			})
			local badge = makeBadge(button.button)
			popupBadgeViews[entry.id] = badge
			badge.set(badges[entry.id])
		end
		-- STUDIO-TEST: AbsolutePosition/UIScale-Umrechnung auf Handy und PC prüfen (Feld muss am Knopf stehen).
		local scale = math.max(UIKit.getScale(), 0.01)
		local rel = (anchor.AbsolutePosition - holder.AbsolutePosition) / scale
		local size = anchor.AbsoluteSize / scale
		local viewport = UIKit.getViewport()
		local halfHeight = (#entries * (SETTINGS.popupButtonHeight + 8) + 12) / 2
		local y = math.clamp(rel.Y + size.Y / 2, halfHeight + 6, math.max(halfHeight + 6, viewport.Y - halfHeight - 6))
		frame.AnchorPoint = Vector2.new(0, 0.5)
		frame.Position = UDim2.fromOffset(rel.X + size.X + 14, y)
		popupKind = kind
		if catcher then
			catcher.Visible = true
		end
		frame.Visible = true
		-- nur Federsprung (Fx.open würde Blur zählen; das Feld schliesst ohne Fx.close)
		UIKit.fx.pop(frame, 0.85)
		UIKit.sound("open")
	end

	---------------------------------------------------------------------------
	-- Aktionen
	---------------------------------------------------------------------------
	local function openPlaytime()
		ctx.closeAll()
		if not ctx.callController("PlaytimeController", "toggle") then
			toast("Die Spielzeit-Belohnungen sind gerade nicht verfügbar.", "warning")
		end
	end

	local function openBattle()
		ctx.closeAll()
		ctx.callController("PlaytimeController", "close")
		if not ctx.callController("BattleUIController", "open") then
			toast("Das Kampf-Fenster ist noch nicht verfügbar.", "warning")
		end
	end

	local function onSideAction(def, anchor: GuiObject)
		if def.window then
			ctx.callController("PlaytimeController", "close")
			ctx.open(def.window)
		elseif def.action == "playtime" then
			openPlaytime()
		elseif def.action == "menu" then
			openPopup("menu", anchor, MENU_ENTRIES, function(entry)
				ctx.callController("PlaytimeController", "close")
				ctx.open(entry.id)
			end)
		end
	end

	---------------------------------------------------------------------------
	-- Aufbau (je Art: PC oder Touch, normal oder kompakt)
	---------------------------------------------------------------------------
	local function metrics()
		local compact = UIKit.isCompact()
		local touch = UIKit.isTouch()
		local function pick(normal: number, small: number): number
			return if compact then small else normal
		end
		return {
			compact = compact,
			touch = touch,
			margin = SETTINGS.margin,
			button = pick(SETTINGS.sideButton, SETTINGS.sideButtonCompact),
			cols = if touch then SETTINGS.sideColumnsTouch else SETTINGS.sideColumns,
			gapX = pick(SETTINGS.sideGapX, SETTINGS.sideGapXCompact),
			gapY = pick(SETTINGS.sideGapY, SETTINGS.sideGapYCompact),
			currencyW = pick(SETTINGS.currencyWidth, SETTINGS.currencyWidthCompact),
			currencyH = pick(SETTINGS.currencyHeight, SETTINGS.currencyHeightCompact),
			luckW = pick(SETTINGS.luckWidth, SETTINGS.luckWidthCompact),
			luckH = pick(SETTINGS.luckHeight, SETTINGS.luckHeightCompact),
			fightW = pick(SETTINGS.fightWidth, SETTINGS.fightWidthCompact),
			fightH = pick(SETTINGS.fightHeight, SETTINGS.fightHeightCompact),
			progressW = pick(SETTINGS.progressWidth, SETTINGS.progressWidthCompact),
			progressH = pick(SETTINGS.progressHeight, SETTINGS.progressHeightCompact),
			readyW = pick(SETTINGS.readyWidth, SETTINGS.readyWidthCompact),
			readyH = pick(SETTINGS.readyHeight, SETTINGS.readyHeightCompact),
		}
	end

	local function buildLuck(parent: Instance, m, anchor: Vector2, position: UDim2)
		local h = m.luckH
		local frame: Frame = UIKit.new("Frame", {
			Name = "Luck",
			AnchorPoint = anchor,
			Position = position,
			Size = UDim2.fromOffset(m.luckW, h),
			BackgroundColor3 = C.white,
			BackgroundTransparency = 0,
			ZIndex = 2,
			corner = Theme.corner.button,
			stroke = { color = C.outline, thickness = Theme.stroke.button },
			gradient = Theme.families.progress, -- Glück = Koralle (grünes Kleeblatt gut sichtbar)
		}, parent)
		UIKit.studs(frame, m.luckW, h, Theme.studs.buttonTransparency, 2, Theme.corner.button)
		UIKit.icon("luck", math.floor(h * 1.25), frame, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, h * 0.3, 0.5, 0),
			Rotation = -10,
			ZIndex = 4,
		})
		local value: TextLabel = UIKit.text({
			Name = "Value",
			text = "–",
			font = "title",
			size = math.floor(h * 0.58),
			align = "Left",
			color = C.text,
			Position = UDim2.fromOffset(h * 0.95, -math.floor(h * 0.1)),
			Size = UDim2.new(1, -h * 0.95 - h * 1.25, 1, 0),
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 4,
		}, frame)
		UIKit.text({
			Name = "Caption",
			text = "Glück",
			font = "text",
			size = Theme.textSize.tiny,
			align = "Left",
			Position = UDim2.new(0, h * 0.97, 1, -math.floor(h * 0.3)),
			Size = UDim2.fromOffset(60, 12),
			ZIndex = 4,
		}, frame)
		local streak: Frame = UIKit.new("Frame", {
			Name = "Streak",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 2),
			Size = UDim2.fromOffset(math.floor(h * 1.15), math.floor(h * 0.6)),
			BackgroundColor3 = C.white,
			BackgroundTransparency = 0,
			ZIndex = 4,
			corner = Theme.corner.button,
			stroke = { color = C.outline, thickness = 2 },
		}, frame)
		local streakGradient = Instance.new("UIGradient")
		streakGradient.Rotation = 90
		streakGradient.Color = Theme.sequence(Theme.buttons.inactive)
		streakGradient.Parent = streak
		local streakText: TextLabel = UIKit.text({
			Name = "Text",
			text = "×1",
			font = "number",
			size = math.floor(h * 0.36),
			Size = UDim2.fromScale(1, 1),
			ZIndex = 5,
		}, streak)
		UIKit.text({
			Name = "Tag",
			text = "SERIE",
			font = "title",
			size = math.max(9, math.floor(h * 0.2)),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, -1),
			Size = UDim2.fromOffset(0, 12),
			AutomaticSize = Enum.AutomaticSize.X,
			ZIndex = 6,
		}, streak)
		clickable(frame, function()
			ctx.callController("PlaytimeController", "close")
			ctx.open("Shop", { tab = "luck" })
		end)
		tooltip(frame, luckTooltip)
		return { frame = frame, value = value, streak = streakGradient, streakText = streakText }
	end

	local function buildCurrency(parent: Instance, m, name: string, icon: string, anchor: Vector2, position: UDim2)
		local widget = UIKit.currency({
			parent = parent,
			name = name,
			icon = icon,
			fill = if icon == "coins" then "collect" else "social", -- Münzen Königsblau, Fossilien Violett
			value = 0,
			size = Vector2.new(m.currencyW, m.currencyH),
			anchor = anchor,
			position = position,
		})
		widget.frame.ZIndex = 2
		return widget
	end

	local function build()
		local m = metrics()
		local margin = m.margin
		local n = #SIDE_BUTTONS
		local rows = math.ceil(n / m.cols)
		local gridW = m.cols * m.button + (m.cols - 1) * m.gapX
		local gridH = rows * m.button + (rows - 1) * m.gapY

		local container: Frame = UIKit.new("Frame", { Name = "Layout", Size = UDim2.fromScale(1, 1) }, holder)
		local made: any = { container = container, metrics = m, side = {} }

		-- Glück und Währungen
		local currencyOverhang = m.currencyH * 0.25
		local luckOverhang = m.luckH * 0.33
		if m.touch then
			-- Touch: eine Reihe oben links (unten links bleibt für den Joystick frei)
			made.luck = buildLuck(container, m, Vector2.new(0, 0), UDim2.fromOffset(margin + luckOverhang, margin))
			local x = margin + luckOverhang + m.luckW + 12 + currencyOverhang
			local y = margin + m.luckH / 2
			made.coins = buildCurrency(container, m, "Coins", "coins", Vector2.new(0, 0.5), UDim2.fromOffset(x, y))
			x += m.currencyW + 12 + currencyOverhang
			made.fossils = buildCurrency(container, m, "Fossils", "currency", Vector2.new(0, 0.5), UDim2.fromOffset(x, y))
		else
			-- PC: unten links, Glück über Münzen + Fossilien (Prompt)
			made.coins = buildCurrency(
				container,
				m,
				"Coins",
				"coins",
				Vector2.new(0, 1),
				UDim2.new(0, margin + currencyOverhang, 1, -margin)
			)
			made.fossils = buildCurrency(
				container,
				m,
				"Fossils",
				"currency",
				Vector2.new(0, 1),
				UDim2.new(0, margin + 2 * currencyOverhang + m.currencyW + 12, 1, -margin)
			)
			made.luck = buildLuck(
				container,
				m,
				Vector2.new(0, 1),
				UDim2.new(0, margin + luckOverhang, 1, -(margin + m.currencyH + 12))
			)
		end
		clickable(made.fossils.frame, function()
			ctx.callController("PlaytimeController", "close")
			ctx.open("Shop", { tab = "currency" })
		end)
		tooltip(made.fossils.frame, function()
			local _, name = State.getCurrency()
			return `{name}: deine Zweitwährung. Tippen öffnet den Store.`
		end)
		tooltip(made.coins.frame, function()
			local rate, paused = petRate()
			if rate <= 0 then
				return "Münzen"
			end
			if paused then
				return "Münzen · deine Pets pausieren (AFK)"
			end
			return `Münzen · deine Pets: +{Theme.abbreviate(rate)} pro Sekunde`
		end)
		-- Pets geben Münzen: kleine Marke "+X/s" oben rechts an den Münzen (grau bei AFK, weg bei 0)
		made.petRate = UIKit.new("Frame", {
			Name = "PetRate",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 6, 0, 0),
			Size = UDim2.fromOffset(0, if m.compact then 18 else 20),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = C.white,
			BackgroundTransparency = 0,
			Visible = false,
			ZIndex = 6,
			corner = Theme.corner.round,
			stroke = { color = C.outline, thickness = 2 },
			pad = { l = 6, r = 6 },
		}, made.coins.frame)
		made.petRateText = UIKit.text({
			Name = "Text",
			text = "",
			font = "number",
			size = if m.compact then 12 else 14,
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			ZIndex = 7,
		}, made.petRate)
		made.petRateGradient = Instance.new("UIGradient")
		made.petRateGradient.Rotation = 90
		made.petRateGradient.Color = Theme.sequence(Theme.buttons.confirm)
		made.petRateGradient.Parent = made.petRate

		-- Menü-Knöpfe
		local grid: Frame
		if m.touch then
			grid = UIKit.new("Frame", {
				Name = "Menu",
				Position = UDim2.fromOffset(margin + 2, margin + m.luckH + 12),
				Size = UDim2.fromOffset(gridW, gridH),
				ZIndex = 2,
			}, container)
		else
			grid = UIKit.new("Frame", {
				Name = "Menu",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, margin + 4, 0.5, -24),
				Size = UDim2.fromOffset(gridW, gridH),
				ZIndex = 2,
			}, container)
		end
		for index, def in SIDE_BUTTONS do
			local col = (index - 1) % m.cols
			local row = (index - 1) // m.cols
			local entry
			entry = UIKit.roundButton({
				parent = grid,
				name = "Side_" .. def.id,
				icon = def.icon,
				label = def.label,
				color = pairOf(def.color),
				size = m.button,
				position = UDim2.fromOffset(col * (m.button + m.gapX), row * (m.button + m.gapY)),
				zIndex = 2,
				onClick = function()
					onSideAction(def, entry.button)
				end,
			})
			local badge = makeBadge(entry.button)
			made.side[def.id] = { handle = entry, badge = badge, caption = entry.button:FindFirstChild("Caption") }
			badgeViews[def.id] = badge
			local hint = if def.window then keyHint(def.window) elseif def.action == "menu" then keyHint("Menu") else nil
			tooltip(entry.button, if hint then `{def.label} ({hint})` else def.label)
		end

		-- Unten Mitte: KÄMPFEN, darüber Zeitalter-Fortschritt und "Rebirth bereit!"
		local fight = UIKit.button({
			parent = container,
			name = "Fight",
			text = "KÄMPFEN",
			icon = "battle",
			color = "deny",
			size = Vector2.new(m.fightW, m.fightH),
			textSize = math.floor(m.fightH * 0.46),
			anchor = Vector2.new(0.5, 1),
			position = UDim2.new(0.5, 0, 1, -margin),
			zIndex = 2,
			onClick = openBattle,
		})
		made.fight = fight
		badgeViews.Battle = makeBadge(fight.button)
		tooltip(fight.button, "Kampf: Trainer und Boss deines Zeitalters")

		-- Zeitalter-Fortschrittsbalken (Referenz: dunkle Schiene, orange Füllung mit Noppen, Text mittig,
		-- Icon ragt links über den Rand). 3 Trainer + Boss = 4 Abschnitte (Striche).
		local progressBottom = margin + m.fightH + SETTINGS.bottomGap
		local progress: TextButton = UIKit.new("TextButton", {
			Name = "AgeProgress",
			Text = "",
			AutoButtonColor = false,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -progressBottom),
			Size = UDim2.fromOffset(m.progressW, m.progressH),
			BackgroundColor3 = C.field,
			BackgroundTransparency = 0,
			ZIndex = 2,
			corner = Theme.corner.button,
			stroke = { color = C.outline, thickness = Theme.stroke.button },
			textStroke = false,
		}, container)
		local fill: Frame = UIKit.new("Frame", {
			Name = "Fill",
			Position = UDim2.fromOffset(3, 3),
			Size = UDim2.new(0, 0, 1, -6),
			BackgroundColor3 = C.white,
			BackgroundTransparency = 0,
			ZIndex = 3,
			corner = math.max(2, Theme.corner.button - 2),
			gradient = Theme.buttons.amber,
		}, progress)
		UIKit.studs(fill, m.progressW, m.progressH, Theme.studs.buttonTransparency, 3, Theme.corner.button - 2)
		for i = 1, 3 do
			UIKit.new("Frame", {
				Name = "Tick" .. i,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(i / 4, 0, 0.5, 0),
				Size = UDim2.new(0, 2, 1, -8),
				BackgroundColor3 = C.outline,
				BackgroundTransparency = 0.35,
				ZIndex = 4,
			}, progress)
		end
		UIKit.icon("battle", math.floor(m.progressH * 1.35), progress, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, 2, 0.5, -2),
			Rotation = -12,
			ZIndex = 6,
		})
		made.progressFill = fill
		made.progressLabel = UIKit.text({
			Name = "Label",
			text = "",
			font = "title",
			size = math.floor(m.progressH * 0.52),
			Size = UDim2.fromScale(1, 1),
			ZIndex = 5,
		}, progress)
		UIKit.fx.interactive(progress, progress, nil)
		progress.Activated:Connect(function()
			UIKit.sound("click")
			if not ctx.callController("BattleUIController", "openTrainer", WorldLock.currentAge()) then
				toast("Die Trainer-Liste ist gerade nicht verfügbar.", "warning")
			end
		end)
		tooltip(progress, function()
			local age = WorldLock.currentAge()
			local nextStep = WorldLock.nextFight(age)
			if nextStep == nil then
				return `{age}: alle Trainer und der Boss besiegt. Tippen öffnet die Trainer-Liste.`
			end
			return `Nächster Kampf: {WorldLock.fightLabel(age, nextStep, true)}. Trainer öffnen neue Eier, der Boss das nächste Zeitalter.`
		end)
		made.progress = progress

		local ready = UIKit.button({
			parent = container,
			name = "RebirthReady",
			text = RebirthConfig.texts.hudReadyLabel,
			icon = "rebirth",
			color = "amber",
			size = Vector2.new(m.readyW, m.readyH),
			textSize = math.floor(m.readyH * 0.44),
			anchor = Vector2.new(0.5, 1),
			position = UDim2.new(0.5, 0, 1, -(progressBottom + m.progressH + SETTINGS.bottomGap)),
			zIndex = 2,
			onClick = function()
				ctx.callController("PlaytimeController", "close")
				ctx.open("Rebirth")
			end,
		})
		ready.button.Visible = false
		made.readyPulse = UIKit.new("UIScale", { Name = "Pulse" }, ready.button)
		tooltip(ready.button, "Alle Bedingungen für den Rebirth sind erfüllt. Tippen öffnet das Rebirth-Fenster.")
		made.ready = ready
		return made
	end

	---------------------------------------------------------------------------
	-- Anzeigen
	---------------------------------------------------------------------------
	local function refreshCurrency()
		if ui then
			local amount = State.getCurrency()
			ui.fossils.set(amount)
		end
	end

	local function refreshCoins()
		if ui then
			ui.coins.set(coinsAmount())
		end
	end

	local function refreshPetRate()
		if ui == nil then
			return
		end
		local rate, paused = petRate()
		ui.petRate.Visible = rate > 0
		ui.petRateText.Text = `+{Theme.abbreviate(rate)}/s`
		ui.petRateGradient.Color = Theme.sequence(if paused then Theme.buttons.inactive else Theme.buttons.confirm)
	end

	local function refreshLuck()
		if ui == nil then
			return
		end
		local luck = State.get("luck")
		if type(luck) ~= "table" then
			return
		end
		ui.luck.value.Text = luckText(luck)
		local streak = tonumber(luck.streak) or 1
		ui.luck.streakText.Text = LuckConfig.formatMultiplier(streak)
		ui.luck.streak.Color = Theme.sequence(if streak > 1 then Theme.buttons.amber else Theme.buttons.inactive)
	end

	local function refreshSlots()
		local inventory = State.get("inventory")
		if type(inventory) ~= "table" then
			return
		end
		handle.setBadge("Inventory", if inventory.full then "!" else nil)
	end

	local function refreshProgress()
		if ui then
			ui.progressLabel.Text = WorldLock.progressText()
			local fraction = WorldLock.progressFraction()
			ui.progressFill.Size = UDim2.new(fraction, if fraction > 0 then -6 * fraction else 0, 1, -6)
			ui.progressFill.Visible = fraction > 0
		end
	end

	local function setReadyGlow(on: boolean)
		if readyStop then
			readyStop()
			readyStop = nil
		end
		if ui == nil then
			return
		end
		ui.readyPulse.Scale = 1
		if on then
			readyStop = UIKit.fx.pulse(ui.readyPulse, "Scale", 1, SETTINGS.readyPulseScale, SETTINGS.readyPulseHalf)
		end
	end

	local function refreshReady()
		local isReady = localPlayer:GetAttribute("RebirthReady") == true
		readyShown = isReady
		if ui then
			ui.ready.button.Visible = isReady
		end
		setReadyGlow(isReady)
	end

	--- 12.12.2026: Spielzeit-Belohnung bereit -> Knopf "Belohnung" wackelt alle 2 s und ein goldener Ring geht
	--- immer wieder vom Knopf aus (gut sichtbar, auch ohne die Zahl im roten Punkt zu lesen).
	local attention: { button: GuiObject, stops: { () -> () }, ring: Frame }? = nil
	local function setPlaytimeAttention(button: GuiObject?, on: boolean)
		local current = attention
		if current ~= nil and (not on or current.button ~= button) then
			attention = nil
			for _, stop in current.stops do
				pcall(stop)
			end
			current.ring:Destroy()
			if current.button.Parent then
				current.button.Rotation = 0
			end
		end
		if not on or button == nil or attention ~= nil or button.Parent == nil then
			return
		end
		local ring: Frame = UIKit.new("Frame", {
			Name = "PlaytimeReadyRing",
			AnchorPoint = button.AnchorPoint,
			Position = button.Position,
			Size = button.Size,
			ZIndex = math.max(button.ZIndex - 1, 1),
			corner = 18,
		}, button.Parent)
		local ringStroke = UIKit.new("UIStroke", { Thickness = 5, Color = C.luck }, ring)
		local ringScale = UIKit.new("UIScale", { Name = "Ring" }, ring)
		local stops: { () -> () } = {}
		-- Ring: wächst von 1 auf 1,45 und verblasst, alle 1,2 s neu
		table.insert(stops, UIKit.fx.animate(ring, function(now)
			local t = (now % 1.2) / 1.2
			ringScale.Scale = 1 + 0.45 * t
			ringStroke.Transparency = 0.1 + 0.9 * t
		end))
		-- Wackeln: 0,6 s schütteln, dann 1,4 s Ruhe
		table.insert(stops, UIKit.fx.animate(button, function(now)
			local phase = now % 2
			button.Rotation = if phase < 0.6 then math.sin(phase * math.pi * 8) * 10 * (1 - phase / 0.6) else 0
		end))
		attention = { button = button, stops = stops, ring = ring }
	end

	--- Spielzeit-Knopf: Countdown / "Abholen" als Beschriftung, Zahl im roten Punkt (PlaytimeController.summary).
	local function refreshPlaytime()
		if ui == nil then
			return
		end
		local entry = ui.side.Playtime
		if entry == nil then
			return
		end
		-- ctx.callController gibt nur "aufgerufen" zurück: Ergebnis direkt vom Controller holen
		local playtime = ctx.getController("PlaytimeController")
		local called, summary = false, nil
		if playtime and type(playtime.summary) == "function" then
			called, summary = pcall(playtime.summary)
		end
		local caption: TextLabel? = entry.caption
		if not called or type(summary) ~= "table" then
			if caption then
				caption.Text = "Belohnung"
			end
			return
		end
		local count = tonumber(summary.count) or 0
		handle.setBadge("Playtime", if count > 0 then tostring(count) else nil)
		setPlaytimeAttention(entry.handle and entry.handle.button, count > 0)
		if caption then
			caption.Text = if type(summary.text) == "string" and summary.text ~= "" then summary.text else "Belohnung"
			caption.TextColor3 = if summary.state == "ready"
				then C.luck
				elseif summary.state == "paused" then C.accent
				else C.text
		end
	end

	--- Schwebende Zahl "+N" / "-N" über den Münzen, steigt auf und verblasst (State "coinsDelta").
	local function floatCoins(payload)
		if ui == nil or type(payload) ~= "table" then
			return
		end
		local delta = tonumber(payload.delta)
		if delta == nil or delta ~= delta or delta == 0 or SETTINGS.coinFloatSkipReasons[tostring(payload.reason)] then
			return
		end
		local label: TextLabel = UIKit.text({
			Name = "CoinFloat",
			text = (if delta > 0 then "+" else "-") .. Theme.abbreviate(math.abs(delta)),
			font = "title",
			size = Theme.textSize.large,
			color = if delta > 0 then C.check else C.badge,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(0, 26),
			AutomaticSize = Enum.AutomaticSize.X,
			ZIndex = 8,
		}, ui.coins.frame)
		local info = TweenInfo.new(SETTINGS.coinFloatSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		-- Touch (Münzen oben): Zahl fällt nach unten ins Bild; PC (unten): steigt auf
		local rise = if ui.metrics.touch then SETTINGS.coinFloatRise else -SETTINGS.coinFloatRise
		TweenService:Create(label, info, {
			Position = UDim2.new(0.5, 0, 0.5, rise),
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

	local function refreshAll()
		refreshCurrency()
		refreshCoins()
		refreshPetRate()
		refreshLuck()
		refreshSlots()
		refreshProgress()
		refreshReady()
		refreshPlaytime()
		for id, view in badgeViews do
			view.set(badges[id])
		end
		handle.setBadge("Menu", nil) -- Sammelpunkt neu berechnen
	end

	--- Baut das HUD (neu), wenn sich die Art (PC/Touch, kompakt) geändert hat.
	local function rebuildIfNeeded()
		local key = `{UIKit.isTouch()}:{UIKit.isCompact()}`
		if key == modeKey and ui ~= nil then
			return
		end
		modeKey = key
		closePopup()
		if ui then
			ui.container:Destroy()
		end
		table.clear(badgeViews)
		ui = build()
		refreshAll()
	end

	---------------------------------------------------------------------------
	-- Sichtbarkeit
	---------------------------------------------------------------------------
	--- true, solange ein Fenster des alten Kits offen ist (gleiche DisplayOrder wie das HUD-Band: nie darüber).
	local function oldWindowOpen(): boolean
		local ok, open = pcall(function(): boolean
			for _, layerName in { "windows", "overlay" } do
				local layer = OldKit.getLayer(layerName)
				for _, child in layer:GetChildren() do
					if child:IsA("GuiObject") and child.Visible then
						return true
					end
				end
			end
			return false
		end)
		return ok and open == true
	end

	local function applyVisible()
		local visible = wantVisible and not oldWindowOpen()
		if holder.Visible ~= visible then
			holder.Visible = visible
			if not visible then
				closePopup()
			end
		end
	end

	---------------------------------------------------------------------------
	-- Öffentliche Funktionen
	---------------------------------------------------------------------------
	--- Roter Punkt an einem Knopf (id = Fenster-ID wie "Trade", "SeasonPass", "Inventory", "Playtime", "Battle").
	--- text = nil entfernt ihn. Fenster im Auswahlfeld "Mehr" zeigen zusätzlich "!" am Knopf "Mehr".
	function handle.setBadge(id: string, text: string?)
		if id ~= "Menu" then
			badges[id] = text
			local view = badgeViews[id]
			if view then
				view.set(text)
			end
			local popupView = popupBadgeViews[id]
			if popupView then
				popupView.set(text)
			end
		end
		local any = false
		for _, entry in MENU_ENTRIES do
			if badges[entry.id] then
				any = true
				break
			end
		end
		local menuView = badgeViews.Menu
		if menuView then
			menuView.set(if any then "!" else nil)
		end
	end

	function handle.setVisible(visible: boolean)
		wantVisible = visible ~= false
		applyVisible()
	end

	function handle.closePopup()
		closePopup()
	end

	function handle.destroy()
		alive = false
		setReadyGlow(false)
		holder:Destroy()
	end

	---------------------------------------------------------------------------
	-- Verdrahtung
	---------------------------------------------------------------------------
	rebuildIfNeeded()
	UIKit.onViewport(function()
		if alive then
			rebuildIfNeeded()
		end
	end)

	State.on("inventory", function()
		refreshCurrency()
		refreshSlots()
	end)
	State.on("coins", refreshCoins)
	State.on("coinsDelta", floatCoins)
	State.on("companions", refreshPetRate)
	localPlayer:GetAttributeChangedSignal("PetCoinsPerSecond"):Connect(refreshPetRate)
	State.on("luck", refreshLuck)
	-- mega fast-paced 08.12.2026: Knopf "Rebirth bereit!" (Attribut RebirthReady, setzt der RebirthService)
	localPlayer:GetAttributeChangedSignal("RebirthReady"):Connect(refreshReady)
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

	-- Takt: Spielzeit-Knopf, Sichtbarkeit (alte Fenster), Glanz am "Rebirth bereit!"
	task.spawn(function()
		while alive do
			task.wait(SETTINGS.tickSeconds)
			local ok, err = pcall(function()
				applyVisible()
				refreshPlaytime()
				if readyShown and ui and os.clock() - lastReadySweep >= SETTINGS.readySweepEvery then
					lastReadySweep = os.clock()
					ui.ready.sweep()
				end
			end)
			if not ok then
				warn(`[Menü] HUD-Takt: {err}`)
				task.wait(5)
			end
		end
	end)

	-- Tastenkürzel (PC)
	local keyToWindow = {}
	for id, key in SETTINGS.keys do
		keyToWindow[key] = id
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		if UserInputService:GetFocusedTextBox() ~= nil or not holder.Visible then
			return
		end
		local id = keyToWindow[input.KeyCode]
		if id == nil then
			return
		end
		if id == "Menu" then
			local menu = ui and ui.side.Menu
			if menu then
				onSideAction({ action = "menu" }, menu.handle.button)
			end
		else
			ctx.callController("PlaytimeController", "close")
			ctx.toggle(id)
		end
	end)

	return handle
end

return Hud
