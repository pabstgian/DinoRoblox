--!nonstrict
--[[
	MenuController/Hud.luau – HUD der Lobby (Agent 28), Neubau Phase 2 UI 09.12.2026.

	Gebaut mit dem neuen Baukasten (UIStyle/Kit, Band "hud" = DisplayOrder 10), Stil "Sonniges Urzeittal".
	Das Menü sitzt links in zwei Spalten. Auf dem Handy bleiben die unteren Zeilen für Glück,
	Münzen und Fossilien frei. In der Mitte führen die Zeitalter-Leiste zur Trainerliste und
	der rote Knopf zum Kampf. LuckBarController richtet sich an AgeProgress und RebirthReady aus.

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
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local RebirthConfig = require(ConfigFolder:WaitForChild("Rebirth") :: ModuleScript)
local Companions = require(ConfigFolder:WaitForChild("Companions") :: ModuleScript)
local LuckConfig = require(ConfigFolder:WaitForChild("Luck") :: ModuleScript)
local WorldLock = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("WorldLock") :: ModuleScript)
local BoostInfo = require(script.Parent:WaitForChild("BoostInfo") :: ModuleScript) -- Shop-Ausbau 08.12.2026
local UIKit = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript)
-- 16.12.2026 (Wunsch des Nutzers): Währungs-Anzeige unten links (Münzen, Glück, Fossilien)
local CurrencyHud = require(script.Parent:WaitForChild("CurrencyHud") :: ModuleScript)

local Theme = UIKit.Theme
local C = Theme.colors

-- Offene Werte (Standard, leicht änderbar). Masse in virtuellen Pixeln.
local SETTINGS = {
	margin = Theme.device.margin,
	-- Beschriftungen sind im unteren Rand der Kacheln verankert.
	sideButton = Theme.sizes.hudSideButton,
	sideButtonCompact = Theme.sizes.hudSideButtonCompact,
	sideColumns = 2,
	sideButtonTouch = 47,
	sideGapTouchY = 11,
	sideGapTouchX = 10,
	touchGridMaxScale = 1.2,
	--- 19.12.2026 (Wunsch des Nutzers): linke Icons am Handy ganz an den Rand. Abstand zum Rand (virtuelle px) und so viel
	--- Platz (echte px) bleibt bei Handys mit Kamera-Aussparung frei; den Rest des sicheren Rands nutzen die Icons.
	touchEdge = 3,
	touchNotchRoom = 34,
	touchGridMinScale = 0.75,
	touchLuckTagRoom = 20,
	touchBottomScale = 0.85,
	touchFightScale = 0.85,
	touchProgressScale = 0.8,
	sideGapX = 14,
	sideGapXCompact = 12,
	sideGapY = 16,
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
	progressWidth = 310, -- Zeitalter-Fortschrittsbalken über KÄMPFEN
	progressWidthCompact = 254,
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
	--- 16.12.2026 (Wunsch des Nutzers): Währungs-Anzeige unten links (CurrencyHud.luau, Vorlage
	--- waehrung_anzeige.png): unten links Münzen, rechts daneben Fossilien, darüber Glück ("×1", wie das alte
	--- Glück-Feld). true = ersetzt Glück-Feld, Münz- und Fossil-Pille (nur ausgeblendet, Code bleibt).
	--- false = altes Bild. keepCoinPill = true zeigt die alte Münz-Pille zusätzlich (rechts neben den Fossilien).
	currencyHud = true,
	keepCoinPill = false,
	currencyRowHeight = 36,
	currencyRowHeightCompact = 30,
	currencyCoinWidth = 146,
	currencyCoinWidthCompact = 110,
	currencyFossilWidth = 136,
	currencyFossilWidthCompact = 96,
	currencyLuckWidth = 178,
	currencyLuckWidthCompact = 148,
	currencyStackGap = 4,
	currencyLuckLift = 6, -- 16.12.2026 (Wunsch des Nutzers): Glück-Zeile ein kleines Stück höher
	--- 16.12.2026 (Wunsch des Nutzers, Vorlage rebirth_knopf_prozent.png): Rebirth-Knopf mit Prozent oben rechts
	--- (Fortschritt zum nächsten Rebirth: Glück jetzt / benötigt, State "rebirth".progress), heller Füllstand im
	--- Knopf, bei 100 % pulsiert die Zahl (gold) und der Füllstand, Glanz alle readySweepEvery s.
	rebirthPercentScale = 0.29, -- Schriftgrösse relativ zur Knopfgrösse
	rebirthFillTransparency = 0.62,
	rebirthFillTransparencyFull = 0.3,
	rebirthPulseScale = 1.2,
	rebirthPulseHalf = 0.45,
}

--- Menü-Kacheln (Reihenfolge = Anordnung). color = Lichtakzent aus Theme.families bzw. Theme.buttons.
--- 10.12.2026: Kachelfarbe kontrastiert mit dem Icon (Inventar gelb, weil der Rucksack blau ist).
--- 10.12.2026: ohne "Fuser" (nur an der Fusions-Maschine, Zone "Lab") und ohne "Mehr".
local SIDE_BUTTONS = {
	{ id = "Shop", label = "Shop", icon = "shop", color = "economy", window = "Shop" },
	{ id = "Inventory", label = "Inventory", icon = "inventory", color = "yellow", window = "Inventory" },
	{ id = "Team", label = "Team", icon = "team", color = "social", window = "Team" },
	{ id = "Lexicon", label = "Index", icon = "lexicon", color = "amber", window = "Lexicon" },
	{ id = "Trade", label = "Trade", icon = "trade", color = "social", window = "Trade" }, -- 13.12.2026 lila wie Team (vorher "purple")
	{ id = "Rebirth", label = "Rebirth", icon = "rebirth", color = "collect", window = "Rebirth" },
	{ id = "Playtime", label = "Reward", icon = "gift", color = "economy", action = "playtime" },
	{ id = "Settings", label = "Settings", icon = "settings", color = "progress", window = "Settings" },
}

--- Auswahlfeld des Knopfs "Mehr". Ein Punkt an einem dieser Fenster zeigt auch einen Punkt am Knopf "Mehr".
local MENU_ENTRIES = {
	{ id = "SeasonPass", text = "Season Pass", icon = "season" },
	{ id = "Leaderboards", text = "Leaderboards", icon = "leaderboards" },
	{ id = "Park", text = "Parks", icon = "park" },
}

--- Shop-Ausbau 08.12.2026: Namen der Glück-Faktoren im Tooltip (Reihenfolge `order` der Aufschlüsselung).
local LUCK_FACTOR_NAMES = {
	streak = "Serie",
	rebirth = "Rebirth",
	gamepass = "Luck Pass",
	playtimeBoost = "2× luck free",
	potion = "Luck Potion",
	maxLuck = "Max Luck",
	server = "Server Luck",
	event = "Event",
	friends = "With friends",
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
	local lastRebirthSweep = 0 -- 16.12.2026

	---------------------------------------------------------------------------
	-- Hilfen
	---------------------------------------------------------------------------
	local function pairOf(key: string): any
		return Theme.families[key] or Theme.buttons[key] or Theme.buttons.info
	end

	local makeBadge = UIKit.textBadge

	local function keyHint(id: string): string?
		local key = SETTINGS.keys[id]
		if key and not UIKit.isTouch() then
			return `Key {key.Name}`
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
			"Luck raises your chance of rare dinos. Everything is added together: rebirth, Luck Pass, all potions and server luck. With friends on the server you get +10%.",
		}
		local luck = State.get("luck")
		if type(luck) ~= "table" then
			return lines[1]
		end
		if tonumber(luck.additive) and LuckConfig.onlyPurchasedLuck ~= true then
			table.insert(lines, `Base luck (base + wins + draws): {LuckConfig.formatLuck(tonumber(luck.additive))}`)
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
			table.insert(lines, `Streak: {streakCount} wins in a row`)
		end
		local rebirths = localPlayer:GetAttribute("Rebirths")
		if type(rebirths) == "number" and rebirths > 0 then
			local factor = localPlayer:GetAttribute("RebirthFactor")
			if type(factor) ~= "number" then
				factor = RebirthConfig.getCoinFactor(rebirths)
			end
			table.insert(lines, `Rebirths: {LuckConfig.formatInteger(rebirths)} (coins {factorText(factor)})`)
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
			toast("The playtime rewards are not available right now.", "warning")
		end
	end

	local function openBattle()
		ctx.closeAll()
		ctx.callController("PlaytimeController", "close")
		if not ctx.callController("BattleUIController", "open") then
			toast("The battle window is not available yet.", "warning")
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
		local bottomScale = if touch then SETTINGS.touchBottomScale else 1
		local fightScale = if touch then SETTINGS.touchFightScale else 1
		local progressScale = if touch then SETTINGS.touchProgressScale else 1
		local function pickScaled(normal: number, small: number, factor: number): number
			return math.floor(pick(normal, small) * factor + 0.5)
		end
		return {
			compact = compact,
			touch = touch,
			margin = SETTINGS.margin,
			button = if touch then SETTINGS.sideButtonTouch else pick(SETTINGS.sideButton, SETTINGS.sideButtonCompact),
			cols = SETTINGS.sideColumns,
			gapX = if touch then SETTINGS.sideGapTouchX else pick(SETTINGS.sideGapX, SETTINGS.sideGapXCompact),
			gapY = if touch then SETTINGS.sideGapTouchY else pick(SETTINGS.sideGapY, SETTINGS.sideGapYCompact),
			currencyW = pickScaled(SETTINGS.currencyWidth, SETTINGS.currencyWidthCompact, bottomScale),
			currencyH = pickScaled(SETTINGS.currencyHeight, SETTINGS.currencyHeightCompact, bottomScale),
			luckW = pickScaled(SETTINGS.luckWidth, SETTINGS.luckWidthCompact, bottomScale),
			luckH = pickScaled(SETTINGS.luckHeight, SETTINGS.luckHeightCompact, bottomScale),
			fightW = pickScaled(SETTINGS.fightWidth, SETTINGS.fightWidthCompact, fightScale),
			fightH = pickScaled(SETTINGS.fightHeight, SETTINGS.fightHeightCompact, fightScale),
			progressW = pickScaled(SETTINGS.progressWidth, SETTINGS.progressWidthCompact, progressScale),
			progressH = pickScaled(SETTINGS.progressHeight, SETTINGS.progressHeightCompact, progressScale),
			readyW = pick(SETTINGS.readyWidth, SETTINGS.readyWidthCompact),
			readyH = pick(SETTINGS.readyHeight, SETTINGS.readyHeightCompact),
		}
	end

	-- Nur echte Serienboni gehören neben den Glückswert. Der Auslauf folgt dem Text.
	local function buildLuck(parent: Instance, m, anchor: Vector2, position: UDim2)
		local h, width = m.luckH, m.luckW
		local left = math.round(h * 1.22)
		local pad = math.round(h * 0.24)
		local frame: Frame = UIKit.new("Frame", {
			Name = "Luck",
			AnchorPoint = anchor,
			Position = position,
			Size = UDim2.fromOffset(width, h),
			ZIndex = 2,
		}, parent)
		local start = math.round(h * 0.44)
		UIKit.new("Frame", {
			Name = "Bar",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, start, 0.5, 0),
			Size = UDim2.new(1, -start, 0.82, 0),
			BackgroundColor3 = C.white,
			BackgroundTransparency = 0,
			corner = math.round(h * 0.3),
			gradient = {
				rotation = 0,
				color = ColorSequence.new(Color3.fromHex("113828"), C.outline),
				transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.1),
					NumberSequenceKeypoint.new(0.64, 0.24),
					NumberSequenceKeypoint.new(1, 1),
				}),
			},
			ZIndex = 2,
		}, frame)
		local icon = UIKit.icon("luckBoost", math.round(h * 1.35), frame, {
			Name = "Icon",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, math.round(h * 0.5), 0.5, 0),
			ZIndex = 4,
		})
		local function numberLabel(name: string, top: Color3, bottom: Color3): TextLabel
			return UIKit.text({
				Name = name, font = "number", align = "Left",
				color = C.white, gradient = { top = top, bottom = bottom },
				TextWrapped = false, ZIndex = 4,
			}, frame)
		end
		local value = numberLabel("Value", Color3.fromHex("D7FF86"), Color3.fromHex("4BEE3F"))
		local streak = numberLabel("Streak", Color3.fromHex("FFF697"), Color3.fromHex("FFAA28"))
		-- Schrift und Kontur in derselben Skala wie das Kleeblatt berechnen.
		local function fit(label: TextLabel, text: string, x: number, maxWidth: number, ratio: number): number
			local size = math.round(h * ratio)
			local bounds = TextService:GetTextSize(text, size, label.Font, Vector2.new(2048, 128))
			local w = math.min(maxWidth, math.ceil(bounds.X) + 3)
			if bounds.X + 2 > w then
				size = math.max(1, math.floor(size * (w - 2) / bounds.X))
			end
			label.Text = text
			label.TextSize = size
			label.TextOutline.Thickness = math.max(1.2, size * 0.093)
			label.Position = UDim2.fromOffset(x, 0)
			label.Size = UDim2.fromOffset(w, h)
			return x + w
		end
		local function set(text: string, multiplier: number)
			local bonus = if multiplier > 1 then "Streak " .. LuckConfig.formatMultiplier(multiplier) else ""
			if value.Text == text and streak.Text == bonus then return end
			if value.Text ~= "" and value.Text ~= text then UIKit.fx.pop(icon) end
			streak.Visible = bonus ~= ""
			local available = width - left - pad
			local right = fit(value, text, left, if streak.Visible then math.floor(available * 0.41) else available, 0.82)
			if streak.Visible then
				right = fit(streak, bonus, right + pad, width - right - 2 * pad, 0.53)
			else
				streak.Text = ""
			end
			frame.Size = UDim2.fromOffset(math.min(width, right + 2 * pad), h)
		end
		set("×1", 1)
		clickable(frame, function()
			ctx.callController("PlaytimeController", "close")
			ctx.open("Shop", { tab = "luck" })
		end)
		tooltip(frame, luckTooltip)
		return { frame = frame, set = set }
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

	--- 16.12.2026 (Wunsch des Nutzers): Prozent oben rechts und Füllstand am Menü-Knopf "Rebirth".
	local function decorateRebirth(entry, badge, buttonSize: number)
		local button: GuiObject = entry.button
		local body: GuiObject = entry.body
		local fill: Frame = UIKit.new("Frame", {
			Name = "RebirthFill",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.fromScale(1, 0),
			BackgroundColor3 = C.white,
			BackgroundTransparency = SETTINGS.rebirthFillTransparency,
			ZIndex = body.ZIndex,
			corner = Theme.corner.button,
			Visible = false,
		}, body)
		local percent: TextLabel = UIKit.text({
			Name = "RebirthPercent",
			text = "0%",
			font = "title",
			size = math.floor(buttonSize * SETTINGS.rebirthPercentScale),
			color = C.white,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 4, 0, 3),
			Size = UDim2.fromOffset(0, math.floor(buttonSize * 0.42)),
			AutomaticSize = Enum.AutomaticSize.X,
			Rotation = -5,
			ZIndex = button.ZIndex + 9,
			textStroke = math.max(2, math.floor(buttonSize * 0.05)),
		}, button)
		local labelScale = UIKit.new("UIScale", { Name = "RebirthPulse" }, percent)
		-- roter Punkt nach oben links (oben rechts steht die Prozentzahl; wie in der Vorlage)
		if badge and badge.frame then
			local s = badge.frame.Size.Y.Offset
			badge.frame.Position = UDim2.new(0, s * 0.25, 0, s * 0.25)
		end
		return { fill = fill, percent = percent, labelScale = labelScale, sweep = entry.sweep, full = nil, stop = nil }
	end

	-- Gleiche dunkle Fassung für alle Icons. Nur das Motiv und sein Lichtakzent wechseln.
	local function shortcut(parent, def, m, position)
		local side = m.button
		local radius = math.round(side * 0.18)
		local accent = pairOf(def.color)
		local button = UIKit.new("TextButton", {
			Name = "Side_" .. def.id,
			Position = position,
			Size = UDim2.fromOffset(side, side),
			ZIndex = 2,
			textStroke = false,
		}, parent)
		button:SetAttribute("AutoClickSound", false)
		local body = UIKit.new("Frame", {
			Name = "Body",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.fromScale(1, 0.93),
			BackgroundColor3 = C.white,
			BackgroundTransparency = 0.22,
			gradient = { top = C.panelTop:Lerp(accent.top, 0.36), bottom = C.panelBottom },
			corner = radius,
			stroke = { color = C.outline, thickness = Theme.stroke.button },
		}, button)
		UIKit.new("Frame", {
			Name = "Rim",
			Position = UDim2.fromOffset(2, 2),
			Size = UDim2.new(1, -4, 1, -4),
			corner = radius - 2,
			stroke = { color = C.white, thickness = 2, transparency = 0.76 },
		}, body)
		local icon = UIKit.icon(def.icon, math.floor(side * 0.88), button, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.36),
			Rotation = if def.id == "Playtime" then 0 else -5,
			ZIndex = 4,
		})
		local caption = UIKit.text({
			Name = "Caption",
			text = def.label,
			font = "title",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.88),
			Size = UDim2.new(1, m.gapX - 6, 0, math.round(side * 0.31)),
			TextScaled = true,
			textStroke = math.max(1.7, side * 0.038),
			ZIndex = 5,
		}, button)
		local sweep = UIKit.fx.sweep(body, radius)
		UIKit.fx.interactive(button, button, sweep)
		button.Activated:Connect(function()
			UIKit.sound("click")
			onSideAction(def, button)
		end)
		return { button = button, body = body, icon = icon, caption = caption, sweep = sweep }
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
		do
			-- PC und Touch (15.12.2026): unten links, Glück über Münzen + Fossilien (Prompt)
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
			if not SETTINGS.currencyHud then
				made.luck = buildLuck(container, m, Vector2.new(0, 1), UDim2.new(0, margin, 1, -(margin + m.currencyH + 12)))
			end
		end
		clickable(made.fossils.frame, function()
			ctx.callController("PlaytimeController", "close")
			ctx.open("Shop", { tab = "currency" })
		end)
		tooltip(made.fossils.frame, function()
			local _, name = State.getCurrency()
			return `{name}: your second currency. Tap to open the shop.`
		end)
		tooltip(made.coins.frame, function()
			local rate, paused = petRate()
			local _, coinName = State.getCoins()
			if rate <= 0 then
				return coinName
			end
			if paused then
				return `{coinName} · your pets are paused (AFK)`
			end
			return `{coinName} · your pets: +{Companions.formatRate(rate)} per second`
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

		-- 16.12.2026 (Wunsch des Nutzers): Währungs-Anzeige unten links: Münzen, rechts daneben Fossilien, darüber
		-- Glück. Optional bleibt die alte Münzanzeige rechts (SETTINGS.keepCoinPill).
		--- Linker Rand der Icons (virtuelle px). Am Handy in den sicheren Rand hinein, bis auf touchNotchRoom.
		local function gridLeft(): number
			if not m.touch then
				return margin + 4
			end
			local ok, inset = pcall(function(): number
				local service = game:GetService("GuiService")
				return service:GetInsetArea(Enum.ScreenInsets.CoreUISafeInsets).Min.X - service:GetInsetArea(Enum.ScreenInsets.None).Min.X
			end)
			local free = if ok and type(inset) == "number" then math.max(inset - SETTINGS.touchNotchRoom, 0) else 0
			return SETTINGS.touchEdge - free / math.max(UIKit.getScale(), 0.01)
		end
		if SETTINGS.currencyHud then
			local bottomFactor = if m.touch then SETTINGS.touchBottomScale else 1
			local function px(normal: number, small: number): number
				return math.floor((if m.compact then small else normal) * bottomFactor + 0.5)
			end
			local rowH = px(SETTINGS.currencyRowHeight, SETTINGS.currencyRowHeightCompact)
			local coinW = px(SETTINGS.currencyCoinWidth, SETTINGS.currencyCoinWidthCompact)
			local fossilW = px(SETTINGS.currencyFossilWidth, SETTINGS.currencyFossilWidthCompact)
			local luckW = px(SETTINGS.currencyLuckWidth, SETTINGS.currencyLuckWidthCompact)
			local gap = SETTINGS.currencyStackGap
			local currencyParent = container
			if m.touch then
				-- 19.12.2026 (Wunsch des Nutzers): ganz unten links in der Ecke, gleicher linker Rand wie die Icons. Der
				-- Joystick liegt dort auch, darum fängt die Anzeige am Handy keine Berührungen ab (kein clickable unten).
				local width = coinW + fossilW + 2 * gap
				local dock = UIKit.new("Frame", {
					Name = "Wallet", AnchorPoint = Vector2.new(0, 1),
					Size = UDim2.fromOffset(width + margin, 2 * rowH + gap + SETTINGS.currencyLuckLift + margin),
					ZIndex = 2,
				}, container)
				local fit = UIKit.new("UIScale", {}, dock)
				local function placeWallet()
					local scale = math.max(UIKit.getScale(), 0.01)
					local available = container.AbsoluteSize.X / (2 * scale) - m.progressW * 0.5 - 24
					local edge = gridLeft()
					fit.Scale = math.clamp((available - edge) / width, 0.73, 1)
					-- margin ist der Innenabstand des Docks; abziehen, damit die Anzeige selbst am Rand sitzt
					dock.Position = UDim2.new(0, math.round(edge + 3 - margin * fit.Scale), 1, math.round(margin * fit.Scale) - 4)
				end
				container:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeWallet)
				placeWallet()
				currencyParent = dock
			end
			local function one(id: string, icon: string, width: number, position: UDim2)
				return CurrencyHud.new({
					parent = currencyParent,
					name = "Currency_" .. id,
					rowHeight = rowH,
					width = width,
					gap = 0,
					anchor = Vector2.new(0, 1),
					position = position,
					zIndex = 2,
					rows = { { id = id, icon = icon } },
				})
			end
			made.luck = buildLuck(
				currencyParent,
				{ luckW = luckW, luckH = rowH },
				Vector2.new(0, 1),
				UDim2.new(0, margin, 1, -(margin + rowH + gap + SETTINGS.currencyLuckLift))
			)
			local parts = {
				Coins = one("Coins", "coins", coinW, UDim2.new(0, margin, 1, -margin)),
				Fossils = one("Fossils", "currency", fossilW, UDim2.new(0, margin + coinW + 2 * gap, 1, -margin)),
			}
			local stack = {
				height = 2 * rowH + gap + SETTINGS.currencyLuckLift,
				rows = { Coins = parts.Coins.rows.Coins, Fossils = parts.Fossils.rows.Fossils },
			}
			function stack.set(id: string, value: number)
				local part = parts[id]
				if part then
					part.set(id, value)
				end
			end
			made.stack = stack
			local tints = { Coins = C.coins, Fossils = C.fossils }
			for id, row in stack.rows do
				local offset = math.round(rowH * 1.2)
				local label = row.label
				label.AnchorPoint = Vector2.new(0, 0.5)
				label.Position = UDim2.new(0, offset, 0.5, 0)
				label.Size = UDim2.new(1, -(offset + 3), 0.8, 0)
				label.TextColor3 = tints[id]
				label.TextTruncate = Enum.TextTruncate.None
				label.TextScaled = true
			end
			made.fossils.frame.Visible = false
			if SETTINGS.keepCoinPill then
				made.coins.frame.Position =
					UDim2.new(0, margin + coinW + fossilW + 4 * gap + currencyOverhang, 1, -margin)
			else
				made.coins.frame.Visible = false
				-- Einnahmen neben dem Glückswert, schwebende "+N" bleiben an den Münzen.
				made.petRate.Parent = stack.rows.Coins.frame
				made.petRate.AnchorPoint = Vector2.new(0, 0.5)
				made.petRate.Position = UDim2.fromOffset(luckW + gap, -rowH / 2 - gap - SETTINGS.currencyLuckLift)
				made.petRate.AutomaticSize = Enum.AutomaticSize.None
				made.petRate.Size = UDim2.fromOffset(coinW + fossilW + gap - luckW, math.floor(rowH * 0.64))
				made.petRateText.AutomaticSize = Enum.AutomaticSize.None
				made.petRateText.AnchorPoint = Vector2.new(0.5, 0.5)
				made.petRateText.Position = UDim2.fromScale(0.5, 0.5)
				made.petRateText.Size = UDim2.fromScale(1, 0.73)
				made.petRateText.TextScaled = true
				made.coinFloatParent = stack.rows.Coins.frame
			end
			if not m.touch then
				clickable(stack.rows.Coins.frame, function()
					ctx.callController("PlaytimeController", "close")
					ctx.open("Shop")
				end)
				clickable(stack.rows.Fossils.frame, function()
					ctx.callController("PlaytimeController", "close")
					ctx.open("Shop", { tab = "currency" })
				end)
			end
			tooltip(stack.rows.Coins.frame, function()
				local _, name = State.getCoins()
				return `{name}. Tap to open the shop.`
			end)
			tooltip(stack.rows.Fossils.frame, function()
				local _, name = State.getCurrency()
				return `{name}: your second currency. Tap to open the shop.`
			end)
		end

		-- Zwei Spalten behalten. Auf flachen Bildschirmen die gesamte Gruppe einpassen,
		-- damit die letzte Reihe weder das Guthaben noch die Anzeige darüber verdeckt.
		local grid = UIKit.new("Frame", {
			Name = "Menu",
			Size = UDim2.fromOffset(gridW, gridH),
			ZIndex = 2,
		}, container)
		local gridScale = UIKit.new("UIScale", { Name = "FitScale" }, grid)
		local reserved = if made.stack then made.stack.height else m.currencyH + 12 + m.luckH + luckOverhang
		if m.touch then
			local gui = container:FindFirstAncestorOfClass("ScreenGui")
			if gui then
				gui.ClipToDeviceSafeArea = false -- sonst schneidet Roblox die Icons im Rand neben der Aussparung ab
			end
		end
		local function placeGrid()
			local height = container.AbsoluteSize.Y / math.max(UIKit.getScale(), 0.01)
			local bottom = height - margin * 2 - reserved - SETTINGS.touchLuckTagRoom
			local maxScale = if m.touch then SETTINGS.touchGridMaxScale else 1
			local scale = math.clamp((bottom - margin) / gridH, SETTINGS.touchGridMinScale, maxScale)
			gridScale.Scale = scale
			local top = if m.touch then margin else math.min((height - gridH * scale) / 2 - 24, bottom - gridH * scale)
			grid.Position = UDim2.fromOffset(math.round(gridLeft()), math.max(margin, math.round(top)))
		end
		container:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeGrid)
		placeGrid()
		for index, def in SIDE_BUTTONS do
			local col = (index - 1) % m.cols
			local row = (index - 1) // m.cols
			local position = UDim2.fromOffset(col * (m.button + m.gapX), row * (m.button + m.gapY))
			local entry = shortcut(grid, def, m, position)
			local badge = makeBadge(entry.button, m.button)
			made.side[def.id] = { handle = entry, badge = badge, caption = entry.caption }
			if def.id == "Rebirth" then
				made.rebirth = decorateRebirth(entry, badge, m.button) -- 16.12.2026 (Wunsch des Nutzers)
			end
			badgeViews[def.id] = badge
			local hint = if def.window then keyHint(def.window) elseif def.action == "menu" then keyHint("Menu") else nil
			tooltip(entry.button, if hint then `{def.label} ({hint})` else def.label)
		end

		-- Unten Mitte: KÄMPFEN, darüber Zeitalter-Fortschritt und "Rebirth bereit!"
		local fight = UIKit.button({
			parent = container,
			name = "Fight",
			text = "FIGHT",
			icon = "battle",
			iconScale = 0.78,
			iconRotation = -8,
			color = "deny",
			size = Vector2.new(m.fightW, m.fightH),
			textSize = math.floor(m.fightH * 0.46),
			anchor = Vector2.new(0.5, 1),
			position = UDim2.new(0.5, 0, 1, -margin),
			zIndex = 2,
			onClick = openBattle,
		})
		local swordWidth = math.floor((m.fightH - Theme.candy.lipHeight) * 0.78)
		fight.label.AutomaticSize = Enum.AutomaticSize.None
		fight.label.Size = UDim2.fromOffset(m.fightW - swordWidth - Theme.candy.iconGap - 18, math.floor(m.fightH * 0.46))
		fight.label.TextScaled = true
		made.fight = fight
		badgeViews.Battle = makeBadge(fight.button)
		tooltip(fight.button, "Battle: trainers and boss of your era")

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
			BackgroundColor3 = C.white,
			gradient = { top = C.panelTop, bottom = C.field },
			ZIndex = 2,
			corner = Theme.corner.round,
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
			corner = Theme.corner.round,
			gradient = Theme.buttons.amber,
		}, progress)
		UIKit.studs(fill, m.progressW, m.progressH, Theme.studs.buttonTransparency, 3, Theme.corner.round)
		for i = 1, 3 do
			UIKit.new("Frame", {
				Name = "Tick" .. i,
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(i / 4, 0, 1, -2),
				Size = UDim2.fromOffset(4, 4),
				BackgroundColor3 = C.white,
				BackgroundTransparency = 0.52,
				corner = 2,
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
			size = math.floor(m.progressH * 0.56),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, m.progressH * 0.78, 0.5, 0),
			Size = UDim2.new(1, -m.progressH * 1.2, 0.56, 0),
			TextScaled = true,
			ZIndex = 5,
		}, progress)
		UIKit.fx.interactive(progress, progress, nil)
		progress.Activated:Connect(function()
			UIKit.sound("click")
			if not ctx.callController("BattleUIController", "openTrainer", WorldLock.currentAge()) then
				toast("The trainer list is not available right now.", "warning")
			end
		end)
		tooltip(progress, function()
			local age = WorldLock.currentAge()
			local nextStep = WorldLock.nextFight(age)
			if nextStep == nil then
				return `{require(game:GetService("ReplicatedStorage").Shared.Config.AgeNames).of(age)}: all trainers and the boss defeated. Tap to open the trainer list.`
			end
			return `Next battle: {WorldLock.fightLabel(age, nextStep, true)}. Trainers open new eggs, the boss opens the next era.`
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
		tooltip(ready.button, "All conditions for the rebirth are met. Tap to open the rebirth window.")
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
			if ui.stack then
				ui.stack.set("Fossils", tonumber(amount) or 0) -- 16.12.2026
			end
		end
	end

	local function refreshCoins()
		if ui then
			ui.coins.set(coinsAmount())
			if ui.stack then
				ui.stack.set("Coins", coinsAmount()) -- 16.12.2026
			end
		end
	end

	--- 16.12.2026 (Wunsch des Nutzers): Fortschritt zum nächsten Rebirth 0..1 (Glück jetzt / benötigt, Server-Zustand).
	local function rebirthRatio(): number
		if localPlayer:GetAttribute("RebirthReady") == true then
			return 1
		end
		local state = State.get("rebirth")
		if type(state) ~= "table" then
			return 0
		end
		local progress = state.progress
		local ratio = if type(progress) == "table" then tonumber(progress.ratio) else nil
		if ratio == nil then
			local cap, earned = tonumber(state.cap), tonumber(state.earned)
			ratio = if cap and earned then (if cap <= 0 then 1 else earned / cap) else 0
		end
		if ratio ~= ratio then
			return 0
		end
		return math.clamp(ratio :: number, 0, 1)
	end

	local function stopRebirthPulse(view)
		if view and view.stop then
			view.stop()
			view.stop = nil
		end
	end

	local function refreshRebirthButton()
		local view = ui and ui.rebirth
		if view == nil then
			return
		end
		local ratio = rebirthRatio()
		local pct = math.floor(ratio * 100 + 1e-6)
		if ratio < 1 then
			pct = math.min(pct, 99) -- 100 % erst, wenn es wirklich reicht
		end
		view.percent.Text = `{pct}%`
		view.fill.Visible = ratio > 0
		view.fill.Size = UDim2.fromScale(1, ratio)
		local full = ratio >= 1
		if full ~= view.full then
			view.full = full
			stopRebirthPulse(view)
			view.labelScale.Scale = 1
			view.fill.BackgroundTransparency = SETTINGS.rebirthFillTransparency
			view.percent.TextColor3 = if full then C.coins else C.white
			if full then
				local stopA = UIKit.fx.pulse(view.labelScale, "Scale", 1, SETTINGS.rebirthPulseScale, SETTINGS.rebirthPulseHalf)
				local stopB = UIKit.fx.pulse(
					view.fill,
					"BackgroundTransparency",
					SETTINGS.rebirthFillTransparency,
					SETTINGS.rebirthFillTransparencyFull,
					SETTINGS.rebirthPulseHalf
				)
				view.stop = function()
					stopA()
					stopB()
				end
				UIKit.fx.pop(view.percent, 0.5)
			end
		end
	end

	local function refreshPetRate()
		if ui == nil then
			return
		end
		local rate, paused = petRate()
		ui.petRate.Visible = rate > 0
		ui.petRateText.Text = `+{if rate < 1000 then Companions.formatRate(rate) else Theme.abbreviate(rate)}/s`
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
		ui.luck.set(luckText(luck), tonumber(luck.streak) or 1)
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
			ui.progressLabel.Text = WorldLock.progressShort()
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
		refreshRebirthButton() -- 16.12.2026
		if ui then
			ui.ready.button.Visible = isReady
		end
		setReadyGlow(isReady)
	end

	--- 12.12.2026: Spielzeit-Belohnung bereit -> Knopf "Belohnung" wackelt alle 2 s und ein goldener Ring geht
	--- immer wieder vom Knopf aus (gut sichtbar, auch ohne die Zahl im roten Punkt zu lesen).
	-- 14.12.2026 (Wunsch des Nutzers): kein grüner Ring mehr um den Knopf (er sass als Viereck neben dem runden
	-- Knopf). Es bleibt das Wackeln; die Zahl im roten Punkt zeigt, dass etwas bereit ist.
	local attention: { button: GuiObject, stops: { () -> () } }? = nil
	local function setPlaytimeAttention(button: GuiObject?, on: boolean)
		local current = attention
		if current ~= nil and (not on or current.button ~= button) then
			attention = nil
			for _, stop in current.stops do
				pcall(stop)
			end
			if current.button.Parent then
				current.button.Rotation = 0
			end
		end
		if not on or button == nil or attention ~= nil or button.Parent == nil then
			return
		end
		local stops: { () -> () } = {}
		-- Wackeln: 0,6 s schütteln, dann 1,4 s Ruhe
		table.insert(stops, UIKit.fx.animate(button, function(now)
			local phase = now % 2
			button.Rotation = if phase < 0.6 then math.sin(phase * math.pi * 8) * 10 * (1 - phase / 0.6) else 0
		end))
		attention = { button = button, stops = stops }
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
				caption.Text = "Reward"
			end
			return
		end
		local count = tonumber(summary.count) or 0
		handle.setBadge("Playtime", if count > 0 then tostring(count) else nil)
		setPlaytimeAttention(entry.handle and entry.handle.icon, count > 0)
		if caption then
			caption.Text = if type(summary.text) == "string" and summary.text ~= "" then summary.text else "Reward"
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
		}, ui.coinFloatParent or ui.coins.frame) -- 16.12.2026: neue Münz-Zeile, falls die Pille aus ist
		local info = TweenInfo.new(SETTINGS.coinFloatSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		-- Auf allen Geräten sitzt die Münzanzeige am unteren Rand.
		local rise = -SETTINGS.coinFloatRise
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
		refreshRebirthButton() -- 16.12.2026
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
			stopRebirthPulse(ui.rebirth) -- 16.12.2026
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
		stopRebirthPulse(ui and ui.rebirth) -- 16.12.2026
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
	-- 16.12.2026 (Wunsch des Nutzers): Prozent am Rebirth-Knopf und Glück in der Währungs-Anzeige
	State.on("rebirth", refreshRebirthButton)
	-- mega fast-paced 08.12.2026: Knopf "Rebirth bereit!" (Attribut RebirthReady, setzt der RebirthService)
	localPlayer:GetAttributeChangedSignal("RebirthReady"):Connect(refreshReady)
	WorldLock.onChanged(refreshProgress)

	-- Kampf: HUD weg, Fenster zu
	if SETTINGS.hideInBattle then
		local function updateBattle()
			local inBattle = localPlayer:GetAttribute("InBattle") == true
			-- 19.12.2026 (Wunsch des Nutzers): Der Server setzt InBattle schon beim Kampfende zurück. Die Icons kamen dann
			-- schon während SIEG!/NIEDERLAGE und Ergebnis. Erst zeigen, wenn die Kampf-Ansicht zu ist (BattleViewOpen).
			handle.setVisible(not inBattle and localPlayer:GetAttribute("BattleViewOpen") ~= true)
			if inBattle then
				ctx.closeAll()
			end
		end
		-- STUDIO-TEST: Attribut "InBattle" (setzt BattleService) prüfen; fehlt es, bleibt das HUD einfach sichtbar.
		localPlayer:GetAttributeChangedSignal("InBattle"):Connect(updateBattle)
		localPlayer:GetAttributeChangedSignal("BattleViewOpen"):Connect(updateBattle)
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
				-- 16.12.2026: Glanz am Rebirth-Knopf bei 100 %
				if ui and ui.rebirth and ui.rebirth.full and os.clock() - lastRebirthSweep >= SETTINGS.readySweepEvery then
					lastRebirthSweep = os.clock()
					pcall(ui.rebirth.sweep)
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
