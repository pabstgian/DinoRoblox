--!nonstrict
--[[
	PlaytimeController – Spielzeit-Belohnungen (fast-paced 07.12.2026). Doku: docs/systeme/PlaytimeRewards.md,
	Menüs: docs/systeme/Menus.md (Abschnitt "Spielzeit-Belohnungen").

	Der Client zeigt nur an. Zählen, Sitzung, Abhol-Fach und Vergeben macht PlaytimeService auf dem Server.

	Neubau Phase 2 UI 09.12.2026 (Referenz 02_Spielzeit-Belohnungen, Neubau-Prompt "2. Spielzeit-Belohnungen"):
	- Tafel aus dem neuen Baukasten (UIStyle/Kit.panel, Band "menus", Familie Theme.menuFamily.Playtime = "economy"):
	  6 kleine Felder in 2 Reihen und rechts 1 grosses Feld über beide Reihen, markiert mit "OP" (60 Min.,
	  zufälliger Gamepass bis zum Verlassen des Servers). Jedes Feld hat eine eigene Farbe mit Noppen-Muster, oben die
	  Zeit, in der Mitte ein grosses Icon, darunter die Menge und unten den Status-Knopf:
	    "Abgeholt" (orange, Theme.buttons.amber)   "Abholen" (grün, holt genau dieses Feld: Playtime.Claim(minutes))
	    Countdown (grau, nur das nächste Feld)      "Gesperrt" (rot, spätere Felder)
	- Kopfleiste rechts: "Alle überspringen" mit Robux-Preis (Playtime.SkipAll). Der Server verlangt vorher die
	  Chancen (Antwort "oddsRequired"): sie erscheinen im Chancen-Dialog der Menüs (MenuController.showOdds), danach
	  wird SkipAll noch einmal aufgerufen und Roblox öffnet das Kauf-Fenster.
	- Fusszeile: Spielzeit der Sitzung bzw. "Pausiert – beweg dich!" bzw. allDoneText, Faktor des Gamepasses
	  "Spielzeit ×2", Abhol-Fach und "Abholen (N)" für alles Bereite (Playtime.Claim("all")).
	- Kein eigener Knopf am Bildschirmrand mehr: der HUD-Knopf "Belohnung" (MenuController/Hud.luau) öffnet die Tafel
	  und zeigt Countdown und roten Punkt (PlaytimeController.summary()).
	- Fehler behoben: die alte Leiste zeigte "🌙 0:00", wenn alles abgeholt war (State.dayEndsIn gibt es seit Welle E
	  nicht mehr, der Countdown lief auf 0). Jetzt steht dort allDoneText bzw. "Fertig".
	- Der Countdown läuft lokal weiter; der Server schickt den Stand (Playtime.State) bei jeder Änderung und alle
	  `stateSyncSeconds`. Eingaben werden gedrosselt gemeldet (Playtime.Activity, höchstens alle
	  `activityReportSeconds`).

	Öffentlich (mit PUNKT):
	    PlaytimeController.getState(): { ... }?   letzter Stand vom Server
	    PlaytimeController.claim()                Abhol-Fach + alle bereiten Belohnungen
	    PlaytimeController.open() / close() / toggle() / isOpen()
	    PlaytimeController.summary()              { count, text, state } für den HUD-Knopf
	                                              state: "loading" | "off" | "ready" | "counting" | "paused" | "done"
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local PlaytimeController = {}

local localPlayer = Players.LocalPlayer
local controllersFolder = script.Parent

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local PlaytimeRewards: any = require(ConfigFolder:WaitForChild("PlaytimeRewards") :: ModuleScript)
-- Meldungen (toast) weiter über das bisherige Kit (eigenes ScreenGui "DinoToasts", DisplayOrder 100)
local OldKit: any = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Kit") :: ModuleScript)
-- Neuer Baukasten (Neubau Phase 2 UI)
local Kit: any = require(script.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript)
local Theme: any = Kit.Theme

local function optionalConfig(name: string): any
	local module = ConfigFolder:FindFirstChild(name)
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			return result
		end
	end
	return {}
end
local Monetization: any = optionalConfig("Monetization")
local Economy: any = optionalConfig("Economy")

local SYSTEM = "Playtime"

local uiConfig: { [string]: any } = if type(PlaytimeRewards.ui) == "table" then PlaytimeRewards.ui else {}
local texts: { [string]: any } = if type(PlaytimeRewards.texts) == "table" then PlaytimeRewards.texts else {}
local sounds: { [string]: any } = if type(PlaytimeRewards.sounds) == "table" then PlaytimeRewards.sounds else {}

local REPORT_SECONDS = math.max(tonumber(PlaytimeRewards.activityReportSeconds) or 20, 5)
local REFRESH_SECONDS = math.max(tonumber(uiConfig.refreshSeconds) or 0.5, 0.1)

---------------------------------------------------------------------------
-- Offene Werte (Standard, leicht änderbar). Masse in virtuellen Pixeln (UIStyle-Skalierung).
---------------------------------------------------------------------------
local SETTINGS = {
	--- Wunschgrösse der Tafel (Panel.fit verkleinert auf dem Handy).
	panelSize = Vector2.new(780, 500), -- 13.12.2026: gleich gross wie der Shop (Wunsch des Nutzers); davor 1060 × 620
	--- 13.12.2026: senkrechte Reiter rechts neben der Tafel (wie der Index), Abstand und Höhe unter der Kopfleiste.
	tabSize = Vector2.new(210, 62), -- 13.12.2026: grösser, damit man die Reiter sieht (vorher 176 × 46)
	tabSizeCompact = Vector2.new(160, 40),
	tabGap = 6,
	tabTop = 6,
	--- 13.12.2026 (Wunsch des Nutzers): Login-Serie unten im Fenster. Anteil an der Höhe des Inhalts, Höhe der
	--- Abschnitts-Überschriften, Breite des grossen Feldes (Tag 7) im Verhältnis zu den kleinen.
	dailyShare = 0.42,
	sectionHeader = 34,
	sectionHeaderCompact = 24,
	--- 13.12.2026: Überschriften (Spielzeit / Täglich mit Serie) um so viel nach oben in den Rand geschoben;
	--- beide Raster beginnen gleich hoch und sind gleich gross
	sectionLift = 8,
	sectionLiftCompact = 4,
	dailyBigFactor = 1.5,
	--- Breite des grossen Feldes rechts (PC / Handy quer).
	bigWidth = 220, -- 13.12.2026: kleinere Tafel (vorher 300)
	bigWidthCompact = 196,
	--- Abstand zwischen den Feldern.
	gap = 16,
	gapCompact = 8,
	--- Fusszeile (Spielzeit, Abhol-Fach, "Abholen (N)").
	bottomHeight = 44,
	bottomHeightCompact = 30,
	claimAllWidth = 220,
	claimAllWidthCompact = 160,
	--- Knopf "Alle überspringen" in der Kopfleiste.
	skipWidth = 268,
	skipWidthCompact = 206,
	skipHeight = 46,
	skipHeightCompact = 36,
	--- 22.12.2026 (Wunsch des Nutzers): Farbe nach Art der Belohnung, damit sich das Icon abhebt (vorher der Reihe nach:
	--- blauer Knochen auf blauem Feld). Münzen wechseln ab; Dinos haben die Farbe ihrer Seltenheit.
	coinColors = { "collect", "green", "progress" },
	kindColors = { Currency = "amber", Boost = "social", Potion = "green", SessionPass = "economy" },
	--- Noppen auf den Feldern (Deckkraft = 1 - Wert).
	tileStudsTransparency = 0.86,
	--- Regenbogen des grossen Feldes: Grad pro Sekunde.
	bigSpinSpeed = 20,
}

--- Icon je Belohnungs-Art (Name aus Config/UiIcons oder Emoji). Boosts: je Gamepass eigenes Icon.
local KIND_ICONS: { [string]: string } = {
	Coins = "coins",
	Potion = "luckPotion",
	Currency = "currency",
	Boost = "boost",
	SessionPass = "season", -- 22.12.2026: Season Pass (Bild wie die Kachel im HUD)
	Dino = "dino",
}
local PASS_ICONS: { [string]: string } = {
	TripleOpen = "tripleOpen",
	AutoOpen = "draw",
	FastOpen = "speed",
	Luck2x = "luck",
}

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

local function fill(template: any, values: { [string]: any }?): string
	if type(template) ~= "string" then
		return ""
	end
	local map = values or {}
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		local value = map[key]
		if value == nil then
			return "{" .. key .. "}"
		end
		return tostring(value)
	end))
end

local function t(key: string, values: { [string]: any }?): string
	return fill(texts[key] or key, values)
end

--- 75 -> "1:15", 3700 -> "1:01:40"
local function duration(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local h = s // 3600
	local m = (s % 3600) // 60
	local sec = s % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, sec)
	end
	return string.format("%d:%02d", m, sec)
end

local controllerCache: { [string]: any } = {}

--- Anderen Controller verzögert laden (nil, wenn er fehlt oder kaputt ist).
local function getController(name: string): any
	local cached = controllerCache[name]
	if cached ~= nil then
		return cached
	end
	local module = controllersFolder:FindFirstChild(name)
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, controller = pcall(require, module :: ModuleScript)
	if ok and type(controller) == "table" then
		controllerCache[name] = controller
		return controller
	end
	return nil
end

local function playSound(key: any)
	if type(key) ~= "string" or key == "" then
		return
	end
	local sound = getController("SoundController")
	if sound and type(sound.play) == "function" then
		pcall(sound.play, key)
	end
end

local function toast(text: string, kind: string?, seconds: number?)
	pcall(OldKit.toast, text, kind, seconds)
end

--- Remote über Shared.Net. Wartet beim ersten Mal bis zu 30 s: nur aus eigenem Thread aufrufen.
local function getRemote(kind: string, name: string): any
	local ok, remote = pcall(if kind == "func" then Net.func else Net.event, SYSTEM, name)
	if ok then
		return remote
	end
	warn(`[Playtime] Remote {SYSTEM}.{name} fehlt: {tostring(remote)}`)
	return nil
end

--- Anzeige-Name eines Gamepasses (Config/Monetization), sonst der Schlüssel.
local function passName(key: any): string
	local byKey = Monetization.gamepassByKey
	local pass = if type(byKey) == "table" and type(key) == "string" then byKey[key] else nil
	if pass and type(pass.displayName) == "string" then
		return pass.displayName
	end
	return tostring(key or "Gamepass")
end

--- Belohnung aus der Config (Ersatzwerte, falls der Server-Stand noch keine Mengen schickt).
local configByMinutes: { [number]: any } = {}
if type(PlaytimeRewards.rewards) == "table" then
	for _, reward in PlaytimeRewards.rewards do
		if type(reward) == "table" and type(reward.minutes) == "number" then
			configByMinutes[reward.minutes] = reward
		end
	end
end

--- Farbpaar eines kleinen Feldes. list = alle Belohnungen (zählt die Münz-Felder davor).
local function tilePair(reward: any, list: { any }): any
	local kind = tostring(reward.kind)
	if kind == "Dino" and type(reward.rarity) == "string" then
		local base: Color3 = Theme.rarity(reward.rarity).color
		return { top = Theme.shade(base, 1.25), bottom = Theme.shade(base, 0.55) }
	end
	local key = SETTINGS.kindColors[kind]
	if key == nil then
		local n = 0
		for _, other in list do
			if other.kind == reward.kind then
				n += 1
			end
			if other == reward then
				break
			end
		end
		key = SETTINGS.coinColors[(math.max(n, 1) - 1) % #SETTINGS.coinColors + 1]
	end
	return Theme.families[key] or Theme.families.collect
end

--- (Menge gross, Name klein) eines Feldes. reward = Eintrag aus Playtime.State.rewards.
local function rewardTexts(reward: any, s: any): (string, string)
	local kind = tostring(reward.kind)
	local config = configByMinutes[tonumber(reward.minutes) or -1] or {}
	if kind == "Coins" then
		local coins = if type(Economy.coins) == "table" then Economy.coins.displayName else nil
		return "+" .. Theme.abbreviate(tonumber(reward.amount) or tonumber(config.amount) or 0), coins or "Coins"
	elseif kind == "Currency" then
		local currency = if type(Economy.currency) == "table" then Economy.currency.displayName else nil
		return "+" .. Theme.abbreviate(tonumber(reward.amount) or tonumber(config.amount) or 0), currency or "Fossils"
	elseif kind == "Potion" then
		local seconds = tonumber(reward.seconds) or tonumber(config.seconds) or 0
		return `{math.floor(seconds / 60 + 0.5)} min`, t("potionName")
	elseif kind == "Boost" then
		local seconds = tonumber(reward.seconds) or tonumber(config.seconds) or 0
		return `{math.floor(seconds / 60 + 0.5)} min`, passName(reward.passKey or config.passKey)
	elseif kind == "SessionPass" then
		local pass = if type(s) == "table" then s.sessionPass else nil
		if type(pass) == "table" and reward.status == "claimed" and type(pass.name) == "string" then
			return pass.name, "until you leave the server"
		end
		return "Season Pass", "until you leave the server" -- 22.12.2026 (Wunsch des Nutzers)
	elseif kind == "Dino" then
		-- 13.12.2026: Login-Serie (Dino einer Seltenheit)
		return tostring(reward.label or "1× Dino"), t(if reward.dragon == true then "dailyRandomDragon" else "dailyRandomDino")
	end
	return tostring(reward.label or kind), ""
end

local function iconOf(reward: any): string
	if reward.kind == "Boost" then
		local config = configByMinutes[tonumber(reward.minutes) or -1] or {}
		return PASS_ICONS[reward.passKey or config.passKey] or KIND_ICONS.Boost
	end
	return KIND_ICONS[tostring(reward.kind)] or "gift"
end

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------

local current: any = nil
--- 12.12.2026: Banner "Belohnung bereit!" (weiter unten gesetzt, open() braucht es schon vorher)
local hideBanner: () -> ()
local receivedAt = 0
local claimRemote: any = nil
local activityRemote: any = nil
local skipRemote: any = nil
local claiming = false
local skipping = false

--- 13.12.2026: 1, wenn die Tagesbelohnung der Login-Serie abholbar ist, sonst 0.
local function dailyReady(s: any): number
	local d = if type(s) == "table" then s.daily else nil
	return if type(d) == "table" and d.enabled == true and d.claimedToday ~= true then 1 else 0
end

--- Gezählte Sekunden der Sitzung jetzt (lokal weitergezählt).
local function liveSeconds(s: any): number
	local elapsed = os.clock() - receivedAt
	return (tonumber(s.seconds) or 0) + (if s.counting == true then elapsed else 0)
end

---------------------------------------------------------------------------
-- Tafel
---------------------------------------------------------------------------

type Tile = {
	frame: Frame,
	minutes: number,
	big: boolean,
	time: TextLabel,
	icon: GuiObject,
	iconName: string,
	amount: TextLabel,
	name: TextLabel,
	status: any, -- Kit.button-Handle
	statusKey: string,
}

type View = {
	panel: any,
	skip: any,
	skipPrice: TextLabel,
	grid: Frame,
	tiles: { Tile },
	tilesKey: string,
	bottom: Frame,
	statusLabel: TextLabel,
	multiplierChip: Frame,
	multiplier: TextLabel,
	mailbox: TextLabel,
	claimAll: any,
}

local view: View? = nil
local claimWhat: (what: any, tile: Tile?) -> ()
local skipAll: (retried: boolean) -> ()

--- Ein Feld bauen. pair = Farbpaar, size = Vector2 (virtuell).
local function buildTile(parent: Frame, reward: any, pair: any, size: Vector2, position: UDim2, big: boolean): Tile
	local compact = Kit.isCompact()
	local w, h = size.X, size.Y
	local radius = Theme.corner.card + 2
	local frame: Frame = Kit.new("Frame", {
		Name = "Tile_" .. tostring(reward.key or reward.minutes),
		Position = position,
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 5,
		corner = radius,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.card },
		gradient = if big then nil else pair,
	}, parent)
	if big then
		-- Grosses Feld: Regenbogen-Verlauf, der sich langsam dreht, darüber eine dunkle Schicht für die Lesbarkeit
		local g = Instance.new("UIGradient")
		g.Name = "Rainbow"
		g.Color = Theme.rainbowSequence()
		g.Rotation = 35
		g.Parent = frame
		Kit.fx.spin(g, SETTINGS.bigSpinSpeed, frame)
		Kit.new("Frame", {
			Name = "Shade",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.colors.dim,
			BackgroundTransparency = 0.72,
			ZIndex = 5,
			corner = radius,
		}, frame)
	end
	Kit.studs(frame, w, h, SETTINGS.tileStudsTransparency, 5)
	-- heller Innenrand
	Kit.new("Frame", {
		Name = "Inner",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -6, 1, -6),
		ZIndex = 6,
		corner = radius - 3,
		stroke = { color = Theme.colors.white, thickness = 2, transparency = 0.6 },
	}, frame)

	-- Senkrechte Aufteilung von unten nach oben: Status-Knopf, Name, Menge; das Icon füllt den Rest unter der Zeit.
	local timeSize = math.floor(math.clamp(h * 0.14, 13, if big then 30 else 24))
	local timeTop = math.floor(h * 0.04)
	local timeBottom = timeTop + timeSize + 2
	local buttonH = math.floor(math.clamp(h * (if big then 0.13 else 0.24), 24, 50))
	local bottomPad = if compact then 5 else 8
	local statusTop = h - bottomPad - buttonH
	local showName = big or not compact -- Handy: kleine Felder zeigen nur die Menge (zu wenig Platz)
	local nameSize = math.floor(math.clamp(h * (if big then 0.05 else 0.075), 10, 16))
	local nameY = statusTop - 3 - (if showName then nameSize + 2 else 0)
	local amountSize = math.floor(math.clamp(h * (if big then 0.08 else 0.12), 12, if big then 30 else 22))
	local amountY = nameY - (amountSize + 2)

	local timeLabel: TextLabel = Kit.text({
		Name = "Time",
		text = if type(reward.timeText) == "string" then reward.timeText else `{reward.minutes} MIN`,
		font = "title",
		size = timeSize,
		Position = UDim2.fromOffset(0, timeTop),
		Size = UDim2.new(1, 0, 0, timeSize + 2),
		ZIndex = 8,
	}, frame)

	-- Icon gross wie in der Referenz; die Menge darf unten ein Stück darüber liegen.
	local iconBottom = amountY + math.floor(amountSize * 0.4)
	local wantIcon = if big then math.min(w * 0.62, h * 0.4) else math.min(h * 0.4, w * 0.8) -- 13.12.2026: nie breiter als das Feld
	local iconSize = math.floor(math.max(16, math.min(wantIcon, iconBottom - timeBottom)))
	local iconName = iconOf(reward)
	local iconAt = UDim2.new(0.5, 0, 0, math.floor((timeBottom + iconBottom) / 2))
	local icon: GuiObject
	if type(reward.previewDino) == "string" then
		-- 22.12.2026 (Wunsch des Nutzers): Bild eines Dinos, den man hier bekommen kann (Tag 7 in Regenbogen)
		local room = math.max(16, iconBottom - timeBottom)
		icon = Kit.portrait(frame, reward.previewDino, reward.variant, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = iconAt,
			Size = UDim2.fromOffset(math.floor(math.min(w - 10, room * 1.5)), room),
			ZIndex = 7,
		})
	else
		icon = Kit.icon(iconName, iconSize, frame, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = iconAt,
			Rotation = if iconName == "tripleOpen" then 0 else -8,
			ZIndex = 8,
		})
	end

	local amountLabel: TextLabel = Kit.text({
		Name = "Amount",
		text = "",
		font = "title",
		size = amountSize,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, amountY),
		Size = UDim2.new(1, -10, 0, amountSize + 2),
		TextScaled = true,
		ZIndex = 8,
	}, frame)
	local amountLimit = Instance.new("UITextSizeConstraint")
	amountLimit.MaxTextSize = amountSize
	amountLimit.MinTextSize = 9
	amountLimit.Parent = amountLabel

	local nameLabel: TextLabel = Kit.text({
		Name = "ItemName",
		text = "",
		font = "text",
		size = nameSize,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, nameY),
		Size = UDim2.new(1, -10, 0, nameSize + 2),
		TextColor3 = Theme.colors.text,
		TextScaled = true,
		ZIndex = 8,
		Visible = showName,
	}, frame)
	local nameLimit = Instance.new("UITextSizeConstraint")
	nameLimit.MaxTextSize = nameSize
	nameLimit.MinTextSize = 8
	nameLimit.Parent = nameLabel

	--- Abholen, wenn dieses Feld bereit ist (Server prüft ohnehin).
	local function claimThis()
		if type(reward.onClaim) == "function" then
			reward.onClaim() -- 13.12.2026: Felder der Login-Serie
			return
		end
		local s = current
		if type(s) ~= "table" or type(s.rewards) ~= "table" then
			return
		end
		for _, entry in s.rewards do
			if type(entry) == "table" and entry.minutes == reward.minutes and entry.status == "ready" then
				-- 22.12.2026 (Wunsch des Nutzers): nur dieses Feld, vorher holte ein Klick alles ab
				claimWhat(reward.minutes, nil)
				return
			end
		end
	end
	local status = Kit.button({
		parent = frame,
		name = "Status",
		text = "",
		color = "inactive",
		size = Vector2.new(w - (if compact then 12 else 18), buttonH),
		anchor = Vector2.new(0.5, 1),
		position = UDim2.new(0.5, 0, 1, -bottomPad),
		textSize = math.floor(math.clamp(buttonH * 0.48, 12, 22)),
		zIndex = 9,
		onClick = claimThis,
	})
	-- Handy: der Status-Knopf ist klein (unter Theme.device.minTouchTarget): das ganze Feld ist Tippfläche.
	local hit: TextButton = Kit.new("TextButton", {
		Name = "Hit",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 7,
		textStroke = false,
	}, frame)
	hit:SetAttribute("AutoClickSound", false)
	hit.Activated:Connect(claimThis)

	if big then
		-- "OP"-Marke (schräg, oben rechts, ragt über den Rand)
		local op: Frame = Kit.new("Frame", {
			Name = "OP",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -16, 0, 14),
			Size = UDim2.fromOffset(if compact then 46 else 62, if compact then 26 else 34),
			Rotation = 12,
			BackgroundColor3 = Theme.colors.white,
			BackgroundTransparency = 0,
			ZIndex = 12,
			corner = Theme.corner.round,
			stroke = { color = Theme.colors.outline, thickness = 3 },
			gradient = Theme.buttons.deny,
		}, frame)
		Kit.text({
			Name = "Text",
			text = "OP",
			font = "title",
			size = if compact then 18 else 24,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 13,
		}, op)
		Kit.fx.pulse(Kit.new("UIScale", { Name = "Pulse" }, op), "Scale", 1, 1.12, 0.6)
	end

	return {
		frame = frame,
		minutes = reward.minutes,
		big = big,
		time = timeLabel,
		icon = icon,
		iconName = iconName,
		amount = amountLabel,
		name = nameLabel,
		status = status,
		statusKey = "",
	}
end

--- 13.12.2026 (Wunsch des Nutzers): Reiter rechts wie beim Index: "Spielzeit" oder "Täglich", getrennte Ansichten.
local currentTab = "Playtime"
local function applyTab()
	local v: any = view
	if v == nil then
		return
	end
	local s = current
	local dailyOn = type(s) == "table" and type(s.daily) == "table" and s.daily.enabled == true
	local onDaily = dailyOn and currentTab == "Daily"
	v.topHeader.Visible = not onDaily
	v.grid.Visible = not onDaily
	v.bottom.Visible = false -- 13.12.2026: Fusszeile entfernt (Wunsch des Nutzers: beide Reiter gleich gross)
	v.daily.Visible = onDaily
	if v.tabs then
		v.tabs.frame.Visible = dailyOn
	end
	local skip = if type(s) == "table" and type(s.skipAll) == "table" then s.skipAll else nil
	v.skip.button.Visible = not onDaily and skip ~= nil and skip.enabled == true
end

--- 13.12.2026 (Wunsch des Nutzers): Felder der Login-Serie unten im Fenster (gleicher Stil wie die Spielzeit-Felder,
--- Tag 7 als grosses Regenbogen-Feld). Abholen: Playtime.Claim("daily").
local function buildDailyTiles(v: any, size: Vector2, headerH: number, gap: number, lift: number)
	for _, tile in v.dailyTiles do
		tile.frame:Destroy()
	end
	table.clear(v.dailyTiles)
	local s = current
	local daily = if type(s) == "table" and type(s.daily) == "table" then s.daily else nil
	local on = daily ~= nil and daily.enabled == true and type(daily.rewards) == "table"
	v.daily.Visible = on
	if not on then
		return
	end
	local list = daily.rewards
	-- wie bei der Spielzeit: kleine Felder in 2 Reihen, grosses Feld (Tag 7) rechts über beide Reihen
	local compact = Kit.isCompact()
	local rowH = size.Y - headerH + lift -- 13.12.2026: gleich hoch wie das Spielzeit-Raster (vorher - 4)
	local smallCount, bigCount = 0, 0
	for _, reward in list do
		if reward.big == true then
			bigCount += 1
		else
			smallCount += 1
		end
	end
	local bigW = if bigCount > 0 then (if compact then SETTINGS.bigWidthCompact else SETTINGS.bigWidth) else 0
	local columns = math.max(1, math.ceil(smallCount / 2))
	local rows = if smallCount > columns then 2 else 1
	local smallW = math.floor((size.X - bigW - (if bigCount > 0 then gap else 0) - (columns - 1) * gap) / columns)
	local smallH = math.floor((rowH - (rows - 1) * gap) / rows)
	local smallIndex, bigIndex = 0, 0
	for index, reward in list do
		local day = tonumber(reward.day) or index
		local spec = table.clone(reward)
		spec.key = "Day" .. day
		spec.minutes = -day
		spec.timeText = t("dailyDay", { day = day })
		spec.onClaim = function()
			local st = current
			local d = if type(st) == "table" and type(st.daily) == "table" then st.daily else nil
			if d and d.claimedToday ~= true and tonumber(d.day) == day then
				claimWhat("daily", nil)
			end
		end
		local tileSize: Vector2
		local position: UDim2
		if reward.big == true then
			local bigH = math.floor((rowH - (bigCount - 1) * gap) / bigCount)
			tileSize = Vector2.new(bigW, bigH)
			position = UDim2.new(1, -bigW, 0, bigIndex * (bigH + gap))
			bigIndex += 1
		else
			tileSize = Vector2.new(smallW, smallH)
			position = UDim2.fromOffset((smallIndex % columns) * (smallW + gap), (smallIndex // columns) * (smallH + gap))
			smallIndex += 1
		end
		local tile: any = buildTile(v.dailyGrid, spec, tilePair(reward, list), tileSize, position, reward.big == true)
		tile.day = day
		table.insert(v.dailyTiles, tile)
	end
	v.dailyHeader.Size = UDim2.new(1, 0, 0, headerH)
	v.dailyHeader.Position = UDim2.fromOffset(0, -lift)
	v.dailyGrid.Position = UDim2.fromOffset(0, headerH - lift)
	v.dailyGrid.Size = UDim2.fromOffset(size.X, rowH)
end

--- Felder neu bauen, wenn sich Liste oder Platz geändert haben.
local function ensureTiles(v: View, rewards: { any })
	local compact = Kit.isCompact()
	local panelSize = v.panel.size()
	-- Inhalt wie Panel.layout (ohne Fuss-Knöpfe); nicht AbsoluteSize: die Tafel federt beim Öffnen (UIScale "Open").
	local pad = if compact then Theme.spacing.s else Theme.spacing.m
	local headerH = if compact then Theme.sizes.headerHeightCompact else Theme.sizes.headerHeight
	local bodySize = Vector2.new(panelSize.X - 2 * pad - 4, panelSize.Y - headerH - 2 * pad)
	local parts = { if compact then "c" else "p", tostring(math.floor(panelSize.X)), tostring(math.floor(panelSize.Y)) }
	for _, reward in rewards do
		table.insert(parts, `{reward.minutes}:{reward.kind}`)
	end
	-- 13.12.2026: Login-Serie (neu bauen, sobald ihre Liste da ist)
	local dailyState = if type(current) == "table" and type(current.daily) == "table" then current.daily else nil
	table.insert(parts, "d" .. tostring(if dailyState and type(dailyState.rewards) == "table" then #dailyState.rewards else 0))
	if dailyState and type(dailyState.rewards) == "table" then
		for _, reward in dailyState.rewards do
			if type(reward) == "table" and reward.previewDino ~= nil then
				table.insert(parts, tostring(reward.previewDino)) -- neues Zeitalter offen: anderes Bild
			end
		end
	end
	local key = table.concat(parts, ",")
	if key == v.tilesKey then
		return
	end
	v.tilesKey = key
	for _, tile in v.tiles do
		tile.frame:Destroy()
	end
	table.clear(v.tiles)

	local gap = if compact then SETTINGS.gapCompact else SETTINGS.gap
	local bottomH = if compact then SETTINGS.bottomHeightCompact else SETTINGS.bottomHeight
	local gridW = bodySize.X
	-- 13.12.2026: oben Spielzeit (Überschrift, Felder, Fusszeile), unten Login-Serie (Überschrift, 7 Felder)
	-- 13.12.2026: Reiter rechts (Spielzeit / Täglich): beide Ansichten füllen den ganzen Inhalt, applyTab blendet um
	local sectionH = if compact then SETTINGS.sectionHeaderCompact else SETTINGS.sectionHeader
	local lift = if compact then SETTINGS.sectionLiftCompact else SETTINGS.sectionLift
	local gridH = bodySize.Y - sectionH + lift -- 13.12.2026: ohne Fusszeile, Überschrift hochgeschoben (beide Reiter gleich gross)
	v.topHeader.Size = UDim2.new(1, 0, 0, sectionH)
	v.topHeader.Position = UDim2.fromOffset(0, -lift)
	v.grid.Position = UDim2.fromOffset(0, sectionH - lift)
	v.grid.Size = UDim2.fromOffset(gridW, gridH)
	v.daily.Size = UDim2.new(1, 0, 1, 0)
	buildDailyTiles(v, Vector2.new(gridW, bodySize.Y), sectionH, gap, lift)
	applyTab()

	local small, bigs = {}, {}
	for _, reward in rewards do
		if type(reward) == "table" then
			table.insert(if reward.big == true then bigs else small, reward)
		end
	end
	local bigW = if #bigs > 0 then (if compact then SETTINGS.bigWidthCompact else SETTINGS.bigWidth) else 0
	local columns = math.max(1, math.ceil(#small / 2))
	local rows = if #small > columns then 2 else 1
	local smallW = math.floor((gridW - bigW - (if #bigs > 0 then gap else 0) - (columns - 1) * gap) / columns)
	local smallH = math.floor((gridH - (rows - 1) * gap) / rows)
	for index, reward in small do
		local col = (index - 1) % columns
		local row = (index - 1) // columns
		local tile = buildTile(
			v.grid,
			reward,
			tilePair(reward, small),
			Vector2.new(smallW, smallH),
			UDim2.fromOffset(col * (smallW + gap), row * (smallH + gap)),
			false
		)
		table.insert(v.tiles, tile)
	end
	if #bigs > 0 then
		local bigH = math.floor((gridH - (#bigs - 1) * gap) / #bigs)
		for index, reward in bigs do
			local tile = buildTile(
				v.grid,
				reward,
				Theme.families.economy,
				Vector2.new(bigW, bigH),
				UDim2.new(1, -bigW, 0, (index - 1) * (bigH + gap)),
				true
			)
			table.insert(v.tiles, tile)
		end
	end
end

--- Status-Knopf eines Feldes: (Farbe, Text).
local function statusOf(reward: any, s: any, seconds: number): (string, string)
	if reward.status == "claimed" then
		return "amber", if type(reward.statusText) == "string" then reward.statusText else t("statusClaimed")
	elseif reward.status == "ready" then
		return "confirm", if type(reward.statusText) == "string" then reward.statusText else t("statusReady")
	end
	if s.enabled == true and type(s.nextMinutes) == "number" and s.nextMinutes == reward.minutes then
		local remaining = math.max((tonumber(reward.minutes) or 0) * 60 - seconds, 0)
		return "inactive", (if s.afk == true then "⏸ " else "") .. duration(remaining)
	end
	return "deny", t("statusLocked")
end

local function paintTile(tile: Tile, reward: any, s: any, seconds: number)
	local amountText, nameText = rewardTexts(reward, s)
	tile.amount.Text = amountText
	tile.name.Text = nameText
	local color, text = statusOf(reward, s, seconds)
	if tile.statusKey ~= color then
		tile.statusKey = color
		tile.status.setColor(color)
	end
	tile.status.setText(text) -- 22.12.2026 (Wunsch des Nutzers): abgeholte Icons bleichen nicht mehr aus
end

--- Fusszeile: Spielzeit / Pause / alles abgeholt, Faktor, Abhol-Fach, "Abholen (N)".
local function paintBottom(v: View, s: any, seconds: number, count: number, mailboxCount: number)
	local text: string
	local color: Color3 = Theme.colors.text
	if s.enabled ~= true then
		text = t("disabled")
		color = Theme.colors.textDim
	elseif s.afk == true then
		text = t("paused")
		color = Theme.colors.accent
	elseif type(s.nextMinutes) ~= "number" then
		-- Fehler "🌙 0:00" behoben: kein Tages-Countdown mehr (Sitzung). Alles verdient: abholen bzw. fertig.
		if (tonumber(s.readyCount) or 0) > 0 then
			text = t("skipAllNotNeeded")
		else
			text = if type(s.allDoneText) == "string" and s.allDoneText ~= "" then s.allDoneText else t("allDone")
		end
		color = Theme.colors.check
	else
		local title = if type(s.title) == "string" and s.title ~= "" then s.title else t("sessionTitle")
		text = `{title}: {duration(seconds)}`
	end
	v.statusLabel.Text = text
	v.statusLabel.TextColor3 = color

	local multiplier = tonumber(s.rewardMultiplier) or 1
	v.multiplierChip.Visible = multiplier > 1
	v.multiplier.Text = "×" .. tostring(multiplier)

	v.mailbox.Visible = mailboxCount > 0
	v.mailbox.Text = t("mailbox", { count = mailboxCount })

	v.claimAll.button.Visible = count > 0
	if not claiming then
		v.claimAll.setText(if count > 1 then t("claimCount", { count = count }) else t("claim"))
		v.claimAll.setEnabled(true)
	end
end

local function paintSkip(v: View, s: any)
	local skip = if type(s.skipAll) == "table" then s.skipAll else nil
	local enabled = skip ~= nil and skip.enabled == true
	v.skip.button.Visible = enabled and currentTab ~= "Daily" -- 13.12.2026: nur im Reiter "Spielzeit"
	if not enabled then
		return
	end
	v.skip.setText(if type(skip.label) == "string" then skip.label else t("skipAllLabel"))
	local price = tonumber(skip.price) or 0
	v.skipPrice.Text = if price > 0 then `R$ {Theme.integer(price)}` else "R$"
	if not skipping then
		v.skip.setEnabled(skip.available == true)
	end
end

--- 13.12.2026: Login-Serie malen (Status-Knöpfe wie oben, Überschrift mit Serie und Countdown).
local function paintDaily(v: any, s: any)
	local daily = if type(s.daily) == "table" then s.daily else nil
	if daily == nil or daily.enabled ~= true or not v.daily.Visible or type(daily.rewards) ~= "table" then
		return
	end
	local nextIn = math.max((tonumber(daily.nextIn) or 0) - (os.clock() - receivedAt), 0)
	local today = tonumber(daily.day) or 1
	for _, tile in v.dailyTiles do
		for _, reward in daily.rewards do
			if type(reward) == "table" and tonumber(reward.day) == tile.day then
				local amountText, nameText = rewardTexts(reward, s)
				tile.amount.Text = amountText
				tile.name.Text = nameText
				local color, label
				if reward.status == "claimed" then
					color, label = "amber", t("statusClaimed")
				elseif reward.status == "ready" then
					color, label = "confirm", t("statusReady")
				elseif daily.claimedToday == true and tile.day == today + 1 then
					color, label = "inactive", duration(nextIn)
				else
					color, label = "deny", t("statusLocked")
				end
				if tile.statusKey ~= color then
					tile.statusKey = color
					tile.status.setColor(color)
				end
				tile.status.setText(label)
				break
			end
		end
	end
	local streak = math.max(tonumber(daily.streak) or 0, 0)
	v.dailyStreak.Text = if streak == 1 then t("dailyStreakOne") else t("dailyStreak", { days = streak })
	v.dailyCountdown.Text = if daily.claimedToday == true
		then t("dailyNewIn", { time = duration(nextIn) })
		else t(if Kit.isCompact() then "dailyHintShort" else "dailyHint")
end

local function render()
	local v = view
	if v == nil or not v.panel.isOpen() then
		return
	end
	local s = current
	if type(s) ~= "table" or s.loaded ~= true then
		v.statusLabel.Text = t("notLoaded")
		return
	end
	local rewards: { any } = if type(s.rewards) == "table" then s.rewards else {}
	ensureTiles(v, rewards)
	local seconds = liveSeconds(s)
	local mailboxCount = tonumber(s.mailboxCount) or 0
	local count = (tonumber(s.readyCount) or 0) + mailboxCount + dailyReady(s) -- 13.12.2026: + Login-Serie
	for _, tile in v.tiles do
		for _, reward in rewards do
			if type(reward) == "table" and reward.minutes == tile.minutes then
				paintTile(tile, reward, s, seconds)
				break
			end
		end
	end
	paintBottom(v, s, seconds, count, mailboxCount)
	paintSkip(v, s)
	paintDaily(v, s) -- 13.12.2026
	local tabsHandle = (v :: any).tabs
	if tabsHandle then
		local playtimeReady = (tonumber(s.readyCount) or 0) + mailboxCount
		local badges = (v :: any).tabBadges or {}
		if badges.Playtime then
			badges.Playtime.Visible = playtimeReady > 0
		end
		if badges.Daily then
			badges.Daily.Visible = dailyReady(s) > 0
		end
	end
end

local function build(): View
	local compact = Kit.isCompact()
	-- 15.12.2026 (Wunsch des Nutzers: Reiter "Spielzeit"/"Täglich" auf dem Handy abgeschnitten): Tafel + Abstand +
	-- Reiter müssen nebeneinander passen (wie Windows/Lexicon), Tafel und Reiter zusammen mittig.
	local tabW = (if compact then SETTINGS.tabSizeCompact else SETTINGS.tabSize).X
	local vp = Kit.getViewport()
	local room = vp.X - 2 * (Theme.device.margin + Theme.sizes.headerIconOverhang) - SETTINGS.tabGap - tabW
	local panelWant = Vector2.new(math.min(SETTINGS.panelSize.X, math.floor(room)), SETTINGS.panelSize.Y)
	local panel = Kit.panel({
		name = "Playtime",
		title = t("windowTitle"), -- 13.12.2026: 2-in-1 (Spielzeit + Login-Serie); vorher t("title")
		icon = "gift",
		family = Theme.menuFamily.Playtime or "economy",
		size = panelWant,
		onClose = function()
			if GuiService.SelectedObject and view and GuiService.SelectedObject:IsDescendantOf(view.panel.holder) then
				GuiService.SelectedObject = nil
			end
		end,
	})

	-- "Alle überspringen" (Robux) rechts in der Kopfleiste, links vom X
	local rightPad = Theme.sizes.closeButton - Theme.sizes.closeOverhang + Theme.spacing.m
	local skipH = if compact then SETTINGS.skipHeightCompact else SETTINGS.skipHeight
	local skip = Kit.button({
		parent = panel.header,
		name = "SkipAll",
		text = t("skipAllLabel"),
		icon = "⏩",
		color = "robux",
		size = Vector2.new(if compact then SETTINGS.skipWidthCompact else SETTINGS.skipWidth, skipH),
		anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -rightPad, 0.5, 0),
		textSize = if compact then 13 else 17,
		zIndex = 7,
		sound = "buy",
		onClick = function()
			skipAll(false)
		end,
	})
	-- Preis als dunkles Schild im Knopf (wie die Referenz)
	local content = skip.body:FindFirstChild("Content")
	local priceChip: Frame = Kit.new("Frame", {
		Name = "Price",
		Size = UDim2.fromOffset(0, skipH - Theme.candy.lipHeight - (if compact then 10 else 14)),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 3,
		BackgroundColor3 = Theme.colors.field,
		BackgroundTransparency = 0.1,
		ZIndex = 10,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = 2 },
		pad = { l = 7, r = 7 },
	}, content)
	local skipPrice: TextLabel = Kit.text({
		Name = "Text",
		text = "R$",
		font = "number",
		size = if compact then 13 else 16,
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		ZIndex = 11,
	}, priceChip)

	-- Raster (oben) und Fusszeile (unten) im Inhalt
	local grid: Frame = Kit.new("Frame", { Name = "Grid", ZIndex = 5 }, panel.body)
	-- 13.12.2026 (Wunsch des Nutzers): 2-in-1-Fenster wie der Index: oben Spielzeit-Belohnungen, unten Login-Serie
	local sectionH = if compact then SETTINGS.sectionHeaderCompact else SETTINGS.sectionHeader
	local function sectionTitle(parent: Instance, name: string, label: string, iconName: string): Frame
		local row: Frame = Kit.new("Frame", { Name = name, Size = UDim2.new(1, 0, 0, sectionH), ZIndex = 5 }, parent)
		Kit.icon(iconName, sectionH - 4, row, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 2, 0.5, 0),
			ZIndex = 6,
		})
		Kit.text({
			Name = "Title",
			text = label,
			font = "title",
			size = if compact then 16 else 22,
			align = "Left",
			Position = UDim2.fromOffset(sectionH + 6, 0),
			Size = UDim2.new(0.4, 0, 1, 0),
			ZIndex = 6,
		}, row)
		return row
	end
	local topHeader = sectionTitle(panel.body, "PlaytimeHeader", t("title"), "timer")
	local daily: Frame = Kit.new("Frame", {
		Name = "Daily",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 0),
		Visible = false,
		ZIndex = 5,
	}, panel.body)
	local dailyHeader = sectionTitle(daily, "DailyHeader", t("dailyTitle"), "gift")
	local streakChip: Frame = Kit.new("Frame", {
		Name = "Streak",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(if compact then 130 else 190, sectionH - 2),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = 6,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = 2 },
		gradient = Theme.buttons.amber,
	}, dailyHeader)
	local dailyStreak: TextLabel = Kit.text({
		Name = "Text",
		text = "",
		font = "title",
		size = if compact then 13 else 18,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 7,
	}, streakChip)
	local dailyCountdown: TextLabel = Kit.text({
		Name = "Countdown",
		text = "",
		font = "number",
		size = if compact then 12 else 16,
		align = "Right",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -4, 0.5, 0),
		Size = UDim2.new(0.34, 0, 1, 0),
		TextScaled = true,
		ZIndex = 6,
	}, dailyHeader)
	local countdownLimit = Instance.new("UITextSizeConstraint")
	countdownLimit.MaxTextSize = if compact then 12 else 16
	countdownLimit.MinTextSize = 8
	countdownLimit.Parent = dailyCountdown
	local dailyGrid: Frame = Kit.new("Frame", { Name = "DailyGrid", ZIndex = 5 }, daily)
	local bottomH = if compact then SETTINGS.bottomHeightCompact else SETTINGS.bottomHeight
	local bottom: Frame = Kit.new("Frame", {
		Name = "Bottom",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, bottomH),
		BackgroundColor3 = Theme.colors.field,
		BackgroundTransparency = 0.2,
		ZIndex = 5,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
	}, panel.body)
	Kit.icon("timer", bottomH - 8, bottom, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		ZIndex = 6,
	})
	local statusLabel: TextLabel = Kit.text({
		Name = "Status",
		text = "",
		font = "number",
		size = if compact then 14 else 19,
		align = "Left",
		Position = UDim2.fromOffset(bottomH + 6, 0),
		Size = UDim2.new(0.55, -bottomH, 1, 0),
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 6,
	}, bottom)
	-- Faktor des Gamepasses "Spielzeit ×2" als oranges Schild (Frame + Text: nur eine Rand-Kontur je Objekt)
	local multiplierChip: Frame = Kit.new("Frame", {
		Name = "Multiplier",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0.55, 0, 0.5, 0),
		Size = UDim2.fromOffset(if compact then 40 else 52, bottomH - 10),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		Visible = false,
		ZIndex = 6,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = 2 },
		gradient = Theme.buttons.amber,
	}, bottom)
	local multiplier: TextLabel = Kit.text({
		Name = "Text",
		text = "",
		font = "title",
		size = if compact then 14 else 18,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 7,
	}, multiplierChip)
	local claimW = if compact then SETTINGS.claimAllWidthCompact else SETTINGS.claimAllWidth
	local mailbox: TextLabel = Kit.text({
		Name = "Mailbox",
		text = "",
		font = "number",
		size = if compact then 12 else 15,
		align = "Right",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -(claimW + 14), 0.5, 0),
		Size = UDim2.fromOffset(if compact then 110 else 160, bottomH),
		TextColor3 = Theme.colors.accent,
		Visible = false,
		ZIndex = 6,
	}, bottom)
	local claimAll = Kit.button({
		parent = bottom,
		name = "ClaimAll",
		text = t("claim"),
		icon = "gift",
		color = "confirm",
		size = Vector2.new(claimW, bottomH + (if compact then 2 else 4)),
		anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, 2, 0.5, 0),
		textSize = if compact then 14 else 18,
		zIndex = 7,
		onClick = function()
			PlaytimeController.claim()
		end,
	})
	claimAll.button.Visible = false

	-- 13.12.2026 (Wunsch des Nutzers): senkrechte Reiter rechts neben der Tafel (wie der Index)
	panel.holder.Position = UDim2.new(0.5, -(SETTINGS.tabGap + tabW) / 2, 0.5, 0) -- 15.12.2026
	local headerH = if compact then Theme.sizes.headerHeightCompact else Theme.sizes.headerHeight
	local tabs = Kit.tabs({
		parent = panel.holder,
		items = {
			{ id = "Playtime", text = t("tabPlaytime"), color = "economy", icon = "timer" },
			{ id = "Daily", text = t("tabDaily"), color = "amber", icon = "gift" },
		},
		vertical = true,
		size = if compact then SETTINGS.tabSizeCompact else SETTINGS.tabSize,
		-- Rahmen ist 12 breiter als ein Reiter; der gewählte Reiter ragt 12 nach links (an die Tafel)
		position = UDim2.new(1, SETTINGS.tabGap - 12, 0, headerH + SETTINGS.tabTop),
		selected = currentTab,
		onSelect = function(id: string)
			currentTab = id
			applyTab()
			render()
		end,
	})

	-- 13.12.2026: roter Punkt "!" am Reiter, wenn dort etwas abholbar ist (besser sichtbar als kleiner Text)
	local tabBadges: { [string]: GuiObject } = {}
	for _, id in { "Playtime", "Daily" } do
		local tabButton = tabs.frame:FindFirstChild("Tab_" .. id, true)
		if tabButton then
			local badge: Frame = Kit.new("Frame", {
				Name = "ReadyBadge",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, 6, 0, 6),
				Size = UDim2.fromOffset(if compact then 22 else 28, if compact then 22 else 28),
				BackgroundColor3 = Theme.colors.white,
				BackgroundTransparency = 0,
				Visible = false,
				ZIndex = 20,
				corner = Theme.corner.round,
				stroke = { color = Theme.colors.outline, thickness = 2 },
				gradient = Theme.buttons.deny,
			}, tabButton)
			Kit.text({
				Name = "Text",
				text = "!",
				font = "title",
				size = if compact then 14 else 18,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 21,
			}, badge)
			Kit.fx.pulse(Kit.new("UIScale", { Name = "Pulse" }, badge), "Scale", 1, 1.15, 0.6)
			tabBadges[id] = badge
		end
	end

	local v: View = {
		panel = panel,
		skip = skip,
		skipPrice = skipPrice,
		grid = grid,
		tiles = {},
		tilesKey = "",
		bottom = bottom,
		statusLabel = statusLabel,
		multiplierChip = multiplierChip,
		multiplier = multiplier,
		mailbox = mailbox,
		claimAll = claimAll,
		-- 13.12.2026: Login-Serie
		topHeader = topHeader,
		daily = daily,
		dailyHeader = dailyHeader,
		dailyStreak = dailyStreak,
		dailyCountdown = dailyCountdown,
		dailyGrid = dailyGrid,
		dailyTiles = {},
		tabs = tabs,
		tabBadges = tabBadges,
	}
	-- Neuer Platz (Drehen des Handys): render baut die Felder neu, wenn sich die Tafelgrösse geändert hat (tilesKey)
	panel.onResize(function()
		task.defer(render)
	end)
	return v
end

local function ensureView(): View?
	if view then
		return view
	end
	local ok, built = pcall(build)
	if not ok then
		warn(`[Playtime] Tafel konnte nicht gebaut werden: {tostring(built)}`)
		return nil
	end
	view = built
	return built
end

---------------------------------------------------------------------------
-- Öffnen / Schliessen
---------------------------------------------------------------------------

--- Letzter Stand vom Server (nil, solange noch keiner da ist).
function PlaytimeController.getState(): any
	return current
end

function PlaytimeController.isOpen(): boolean
	local v = view
	return v ~= nil and v.panel.isOpen()
end

function PlaytimeController.open(): boolean
	if localPlayer:GetAttribute("InBattle") == true then
		return false
	end
	local s = current
	if type(s) == "table" and s.loaded == true and s.enabled ~= true and (tonumber(s.mailboxCount) or 0) == 0 then
		toast(t("disabled"), "info", 4)
		return false
	end
	local v = ensureView()
	if v == nil then
		return false
	end
	-- 13.12.2026: nur die Tagesbelohnung ist bereit -> gleich den Reiter "Täglich" zeigen
	local tabsHandle = (v :: any).tabs
	if tabsHandle and not v.panel.isOpen() and type(s) == "table" and dailyReady(s) > 0 then
		if (tonumber(s.readyCount) or 0) + (tonumber(s.mailboxCount) or 0) == 0 then
			tabsHandle.select("Daily")
		end
	end
	hideBanner() -- 12.12.2026: Banner "Belohnung bereit!" weg, sobald die Tafel aufgeht
	if not v.panel.isOpen() then
		v.panel.open()
		render()
		-- 22.12.2026: Das Abhol-Fach (war beim Abholen kein Platz) kommt beim Öffnen von selbst, ein eigenes Feld hat es nicht
		if type(s) == "table" and (tonumber(s.mailboxCount) or 0) > 0 then
			claimWhat("mailbox", nil)
		end
		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = v.claimAll.button
		end
	end
	return true
end

function PlaytimeController.close()
	local v = view
	if v and v.panel.isOpen() then
		v.panel.close()
	end
end

function PlaytimeController.toggle()
	if PlaytimeController.isOpen() then
		PlaytimeController.close()
	else
		PlaytimeController.open()
	end
end

--- Kurzstand für den HUD-Knopf "Belohnung": count = abholbar (inkl. Abhol-Fach), text = Beschriftung.
function PlaytimeController.summary(): { count: number, text: string, state: string }
	local s = current
	if type(s) ~= "table" or s.loaded ~= true then
		return { count = 0, text = "", state = "loading" }
	end
	local mailboxCount = tonumber(s.mailboxCount) or 0
	local count = (if s.enabled == true then tonumber(s.readyCount) or 0 else 0) + mailboxCount + dailyReady(s)
	if count > 0 then
		return { count = count, text = t("claim"), state = "ready" }
	end
	if s.enabled ~= true then
		return { count = 0, text = "", state = "off" }
	end
	if type(s.nextMinutes) == "number" then
		local remaining = math.max(s.nextMinutes * 60 - liveSeconds(s), 0)
		if s.afk == true then
			return { count = 0, text = "⏸ " .. duration(remaining), state = "paused" }
		end
		return { count = 0, text = duration(remaining), state = "counting" }
	end
	-- Fehler "🌙 0:00" behoben: alles abgeholt = fertig (kein Tages-Countdown mehr)
	return { count = 0, text = "Done", state = "done" }
end

---------------------------------------------------------------------------
-- Meldungen
---------------------------------------------------------------------------

--- Welle C 08.12.2026: Meldungen zum Wochen-Champion (Bestenlisten) erkennt der Client am Anfang des Textes
--- (Config/Leaderboards weekly.texts.label). Sie erscheinen gold, mit Pokal und länger.
local CHAMPION = {
	label = "Weekly Champion",
	seconds = 9,
	emoji = "🏆",
}
do
	local config = optionalConfig("Leaderboards")
	local label = if type(config.weekly) == "table" and type(config.weekly.texts) == "table"
		then config.weekly.texts.label
		else nil
	if type(label) == "string" and label ~= "" then
		CHAMPION.label = label
	end
end

local function toastAll(list: any, kind: string)
	if type(list) ~= "table" then
		return
	end
	for _, message in list do
		if type(message) == "string" and message ~= "" then
			if string.sub(message, 1, #CHAMPION.label) == CHAMPION.label then
				toast(`{CHAMPION.emoji} {message}`, "champion", CHAMPION.seconds)
			else
				toast(message, kind, 5)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Banner "Belohnung bereit!" (12.12.2026)
---------------------------------------------------------------------------
-- 22.12.2026 (Wunsch des Nutzers, Entwurf A "Schatztruhe"): runde goldene Leiste, links ragt eine leuchtende Goldtruhe
-- heraus und hüpft leicht. Oben in der Mitte (Band "hud", unter den Menüs), fällt mit Feder herein. Knopf
-- "ABHOLEN!" holt die eine bereite Belohnung ab (bei mehreren geht die Tafel auf), ein Tipp auf das Banner öffnet die Tafel. Verschwindet nach
-- BANNER.seconds, beim Abholen oder wenn die Tafel aufgeht.
local BANNER = {
	seconds = 8, -- 19.12.2026 (Wunsch des Nutzers: kürzer): vorher 15
	size = Vector2.new(448, 74), -- nur die Leiste, die Truhe ragt links heraus (22.12.2026 breiter, vorher 396 / 272)
	sizeCompact = Vector2.new(310, 54),
	chest = 1.3, -- Grösse der Truhe im Verhältnis zur Leistenhöhe
	chestOut = 0.42, -- so weit ragt sie links heraus (Anteil der Leistenhöhe)
	top = 14, -- Platz für die Truhe über der Leiste
	topCompact = 10,
	buttonW = 122,
	buttonWCompact = 92,
	scale = (require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("NoticeScale") :: ModuleScript) :: any) :: number, -- 19.12.2026 (Wunsch des Nutzers): etwas kleiner
}
local banner: { frame: Frame, scale: UIScale, stops: { () -> () }, token: number }? = nil
local bannerToken = 0
--- 12.12.2026: Im Kampf kein Banner. Wird dort etwas bereit, merkt es sich die Texte und zeigt das Banner erst,
--- wenn der Kampf UND der Ergebnis-Bildschirm vorbei sind (plus afterBattleDelay Sekunden).
local pendingLabels: { string }? = nil
local bannerLabels: { string }? = nil
local afterBattleDelay = 1.5
local afterBattleToken = 0

--- true im Kampf oder solange die Kampf-Ansicht (mit Ergebnis-Bildschirm) offen ist.
local function battleBusy(): boolean
	if localPlayer:GetAttribute("InBattle") == true then
		return true
	end
	local module = script.Parent:FindFirstChild("BattleUIController")
	if module then
		local ok, busy = pcall(function()
			local controller = require(module :: ModuleScript)
			return controller.isInBattleView ~= nil and controller.isInBattleView() == true
		end)
		return ok and busy == true
	end
	return false
end

--- 19.12.2026 (Wunsch des Nutzers: Belohnungs- und Meteor-Anzeige dürfen sich nicht überlappen): Beide stehen oben in
--- der Mitte. Solange die grosse Meteor-Anzeige oder eine Server-Ansage dort steht, wartet das Belohnungs-Banner.
local TOP_FLAGS = { "DinosaurrMeteorHeadline", "DinosaurrAnnouncementActive" }
local function topBusy(): boolean
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return false
	end
	for _, name in TOP_FLAGS do
		if playerGui:GetAttribute(name) == true then
			return true
		end
	end
	return false
end

--- 22.12.2026 (Meldung des Nutzers: Tränke und "REWARD READY!" überlappen): Solange dieses Attribut am PlayerGui steht,
--- ist die Leiste der Tränke und Boosts weg (MenuController/BoostHud).
local function flagBanner(on: boolean)
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui then
		playerGui:SetAttribute("DinosaurrRewardReady", if on then true else nil)
	end
end

function hideBanner()
	local b = banner
	banner = nil
	if b == nil then
		return
	end
	for _, stop in b.stops do
		pcall(stop)
	end
	local frame = b.frame
	local tween = TweenService:Create(
		b.scale,
		TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Scale = 0 }
	)
	tween.Completed:Connect(function()
		frame:Destroy()
		if banner == nil then -- sonst steht schon das nächste Banner da
			flagBanner(false)
		end
	end)
	tween:Play()
end

--- 19.12.2026 (Meldung des Nutzers: Text springt beim Grösser- und Kleinerwerden): Schriftgrösse und Zeilenumbruch werden
--- EINMAL berechnet und bleiben dann fest (kein TextScaled/TextWrapped, das brach bei jedem Puls anders um).
local function fitBannerText(label: TextLabel, width: number, height: number, maxLines: number, maxSize: number)
	local service = game:GetService("TextService")
	-- 22.12.2026 (Meldung des Nutzers: der Knopf verdeckt "BEREIT"): Roblox übersetzt den Text erst beim Zeichnen, "BELOHNUNG
	-- BEREIT!" ist viel länger als "REWARD READY!". Darum die übersetzte Fassung messen. Ihr Text bleibt, wie er ist (mit
	-- eigenen Umbrüchen fände Roblox die Übersetzung nicht mehr).
	local okShown, shownText = pcall(function()
		return (label :: any).LocalizedText
	end)
	if okShown and type(shownText) == "string" and shownText ~= "" and shownText ~= label.Text then
		local wide = (service :: any):GetTextSize(shownText, 100, label.Font, Vector2.new(100000, 100000)).X
		label.TextScaled = false
		label.TextWrapped = false
		label.TextSize = math.max(math.floor(math.min(width * 0.94 / (math.max(wide, 1) / 100), height / 1.05, maxSize)), 8)
		return
	end
	local words = string.split(label.Text, " ")
	local function measure(text: string): number
		return math.max((service :: any):GetTextSize(text, 100, label.Font, Vector2.new(100000, 100000)).X, 1)
	end
	local bestText, bestSize = label.Text, 0
	for lines = 1, math.min(maxLines, #words) do
		-- gierig umbrechen: schmalste Breite, bei der `lines` Zeilen reichen
		local low, high = 1, measure(label.Text)
		local text = label.Text
		for _ = 1, 12 do
			local limit = (low + high) / 2
			local rows: { string } = {}
			local row = ""
			for _, word in words do
				local nextRow = if row == "" then word else row .. " " .. word
				if row ~= "" and measure(nextRow) > limit then
					table.insert(rows, row)
					row = word
				else
					row = nextRow
				end
			end
			table.insert(rows, row)
			local widest = 0
			for _, r in rows do
				widest = math.max(widest, measure(r))
			end
			if #rows <= lines and widest <= limit + 0.5 then
				high = limit
				text = table.concat(rows, "\n")
			else
				low = limit
			end
		end
		local widest = 0
		for _, r in string.split(text, "\n") do
			widest = math.max(widest, measure(r))
		end
		local size = math.min(width * 0.94 / (widest / 100), height / lines / 1.05, maxSize)
		if size > bestSize + 0.5 then
			bestText, bestSize = text, size
		end
	end
	label.TextScaled = false
	label.TextWrapped = false
	label.Text = bestText
	label.TextSize = math.max(math.floor(bestSize), 8)
end

local function showBanner(labels: { string })
	hideBanner()
	bannerLabels = labels
	local ok, err = pcall(function()
		local root = Kit.screen("hud")
		local compact = Kit.isCompact() or Kit.getViewport().Y < 520 -- 15.12.2026: Handy sicher erkennen
		local size = if compact then BANNER.sizeCompact else BANNER.size
		local top = if compact then BANNER.topCompact else BANNER.top
		-- 19.12.2026: in die freie Mitte der Roblox-Leiste (UI/TopLift, echte Pixel -> virtuelle Pixel)
		local TopLift = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("TopLift") :: ModuleScript) :: any
		top += 4 - TopLift.get() / math.max(Kit.getScale(), 0.1)
		local C = Theme.colors
		-- Leiste etwas nach rechts, damit Truhe und Leiste zusammen in der Mitte stehen
		local shift = math.floor(size.Y * BANNER.chestOut / 2)
		local frame = Kit.new("TextButton", {
			Name = "PlaytimeReadyBanner",
			AutoButtonColor = false,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, shift, 0, top),
			Size = UDim2.fromOffset(size.X, size.Y),
			ZIndex = 50,
			textStroke = false,
		}, root)
		local scale = Kit.new("UIScale", { Name = "Open", Scale = 0 }, frame)
		local stops: { () -> () } = {}

		Kit.new("Frame", {
			Name = "Shadow",
			Position = UDim2.fromOffset(-4, 3),
			Size = UDim2.new(1, 8, 1, 6),
			BackgroundColor3 = C.outline,
			BackgroundTransparency = 0.6,
			ZIndex = 49,
			corner = Theme.corner.round,
		}, frame)
		Kit.new("Frame", {
			Name = "Bar",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.white,
			ZIndex = 50,
			corner = Theme.corner.round,
			stroke = { color = C.outline, thickness = 4 },
			gradient = { top = Theme.families.amber.top, bottom = Theme.families.amber.bottom },
		}, frame)
		Kit.new("Frame", {
			Name = "Rim",
			Position = UDim2.fromOffset(3, 3),
			Size = UDim2.new(1, -6, 1, -6),
			ZIndex = 51,
			corner = Theme.corner.round,
			stroke = { color = Color3.fromRGB(255, 246, 184), thickness = 2 },
		}, frame)

		-- Truhe mit Lichtschein, hüpft alle 1,6 s
		local iconSize = math.floor(size.Y * BANNER.chest)
		local chestX = iconSize / 2 - math.floor(size.Y * BANNER.chestOut)
		local light = Kit.new("ImageLabel", {
			Name = "Glow",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, chestX, 0.5, 0),
			Size = UDim2.fromOffset(iconSize * 1.7, iconSize * 1.7),
			Image = "rbxassetid://123953802071786", -- weicher Lichtkreis wie EggShow.RADIAL
			ImageColor3 = Color3.fromRGB(255, 240, 140),
			ImageTransparency = 0.25,
			ZIndex = 52,
		}, frame)
		table.insert(stops, Kit.fx.pulse(light, "ImageTransparency", 0.15, 0.45, 0.8))
		local icon = Kit.icon("chestGold", iconSize, frame, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, chestX, 0.5, -2),
			ZIndex = 53,
		})
		table.insert(stops, Kit.fx.animate(icon, function(now)
			local phase = (now % 1.6) / 0.5
			local hop = if phase < 1 then math.sin(phase * math.pi) else 0
			icon.Position = UDim2.new(0, chestX, 0.5, -2 - hop * size.Y * 0.1)
			icon.Rotation = if phase < 1 then math.sin(phase * math.pi * 2) * 6 else 0
		end))

		local buttonW = if compact then BANNER.buttonWCompact else BANNER.buttonW
		local textLeft = math.floor(chestX + iconSize / 2) + 8
		local textWidth = size.X - textLeft - buttonW - 22
		local count = #labels
		local body = if count > 1
			then t("bannerBodyMany", { count = count })
			else t("bannerBody", { label = labels[1] or "" })
		local titleLabel = Kit.text({
			Name = "Title",
			text = t("bannerTitle"),
			font = "title",
			size = if compact then Theme.textSize.large else Theme.textSize.title,
			align = "Left",
			Position = UDim2.new(0, textLeft, 0, if compact then 7 else 10),
			Size = UDim2.new(0, textWidth, 0.5, if compact then -4 else -6),
			ZIndex = 52,
		}, frame)
		fitBannerText(titleLabel, textWidth, size.Y * 0.5 - (if compact then 4 else 6), 1, 26)
		local bodyLabel = Kit.text({
			Name = "Body",
			text = body,
			font = "title",
			size = if compact then Theme.textSize.small else Theme.textSize.body,
			align = "Left",
			Position = UDim2.new(0, textLeft, 0.5, 2),
			Size = UDim2.new(0, textWidth, 0.5, if compact then -8 else -12),
			ZIndex = 52,
		}, frame)
		fitBannerText(bodyLabel, textWidth, size.Y * 0.5 - (if compact then 8 else 12), 2, 17)

		local claimButton = Kit.button({
			parent = frame,
			name = "Claim",
			text = t("bannerClaim"),
			color = "confirm",
			sound = "claim",
			size = Vector2.new(buttonW, math.floor(size.Y * 0.62)),
			round = true,
			textSize = if compact then 14 else 19,
			anchor = Vector2.new(1, 0.5),
			position = UDim2.new(1, -12, 0.5, 0),
			zIndex = 53,
			onClick = function()
				hideBanner()
				PlaytimeController.claim()
			end,
		})
		fitBannerText(claimButton.label, buttonW - 20, size.Y * 0.5, 1, if compact then 14 else 19)
		local buttonPulse = Kit.new("UIScale", { Name = "Attention" }, claimButton.body)
		table.insert(stops, Kit.fx.pulse(buttonPulse, "Scale", 1, 1.05, 0.6))

		frame.Activated:Connect(function()
			hideBanner()
			PlaytimeController.open()
		end)

		bannerToken += 1
		local token = bannerToken
		banner = { frame = frame, scale = scale, stops = stops, token = token }
		flagBanner(true)

		-- Hereinfallen mit Feder, danach sanftes Pulsieren
		frame.Position = UDim2.new(0.5, shift, 0, -size.Y)
		TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = BANNER.scale })
			:Play()
		local drop = TweenService:Create(
			frame,
			TweenInfo.new(0.55, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out),
			{ Position = UDim2.new(0.5, shift, 0, top) }
		)
		drop.Completed:Connect(function()
			if banner ~= nil and banner.token == token then
				pcall(claimButton.sweep)
			end
		end)
		drop:Play()

		task.delay(BANNER.seconds, function()
			if banner ~= nil and banner.token == token then
				hideBanner()
			end
		end)
	end)
	if not ok then
		warn(`[Playtime] Banner fehlgeschlagen: {tostring(err)}`)
		hideBanner()
		for _, label in labels do
			toast(t("ready", { label = label }), "success", 8)
		end
	end
end

--- Neuer Stand vom Server (Playtime.State, GetState, Claim-Antwort).
local function applyState(s: any)
	if type(s) ~= "table" then
		return
	end
	current = s
	receivedAt = os.clock()
	toastAll(s.messages, "info") -- neue Sitzung, Abhol-Fach, Auslieferung beim Beitreten
	if type(s.newlyReady) == "table" and #s.newlyReady > 0 then
		-- 12.12.2026: grosses Banner statt kleiner Meldung (vorher toast "Belohnung bereit: …")
		local labels: { string } = {}
		for _, label in s.newlyReady do
			if type(label) == "string" then
				table.insert(labels, label)
			end
		end
		if #labels > 0 and (battleBusy() or topBusy()) then
			-- 12.12.2026: im Kampf nur merken (kein Banner, kein Sound), nach dem Kampf zeigen
			local merged = pendingLabels or {}
			for _, label in labels do
				if not table.find(merged, label) then
					table.insert(merged, label)
				end
			end
			pendingLabels = merged
		else
			if #labels > 0 and not PlaytimeController.isOpen() then
				showBanner(labels)
			end
			playSound(sounds.ready)
		end
	elseif banner ~= nil or pendingLabels ~= nil then
		-- Alles abgeholt (auch über die Tafel): Banner weg
		local ready = (if s.enabled == true then tonumber(s.readyCount) or 0 else 0)
			+ (tonumber(s.mailboxCount) or 0)
			+ dailyReady(s) -- 13.12.2026
		if ready <= 0 then
			pendingLabels = nil
			hideBanner()
		end
	end
	render()
end

---------------------------------------------------------------------------
-- Abholen und "Alle überspringen" (Server prüft und vergibt)
---------------------------------------------------------------------------

claimWhat = function(what: any, _tile: Tile?)
	local remote = claimRemote
	if claiming or remote == nil then
		return
	end
	claiming = true
	local v = view
	if v then
		v.claimAll.setEnabled(false)
	end
	task.spawn(function()
		local ok, response = pcall(function(): any
			return remote:InvokeServer(what)
		end)
		claiming = false
		if not ok or type(response) ~= "table" then
			toast(t("failed"), "error")
			playSound("error")
			render()
			return
		end
		local granted = if type(response.granted) == "table" then response.granted else {}
		-- 13.12.2026: Belohnungs-Fenster (Kit.reward: Strahlen, Icon, Menge, "Super!") statt kleiner Meldungen
		local shown = false
		if #granted > 0 and type(Kit.reward) == "function" then
			shown = pcall(Kit.reward, { title = "REWARD!", icon = "gift", texts = granted })
		end
		if not shown then
			toastAll(granted, "success")
		end
		if response.ok == true and #granted > 0 then
			playSound(sounds.claim)
			-- Feld federt kurz (Rückmeldung)
			local vv = view
			if vv then
				for _, tile in vv.tiles do
					if what == "all" or tile.minutes == what then
						Kit.fx.pop(tile.frame, 0.85)
					end
				end
				-- 13.12.2026: Feld der Login-Serie federt
				if what == "daily" or what == "all" then
					for _, tile in vv.dailyTiles do
						if tile.statusKey == "confirm" then
							Kit.fx.pop(tile.frame, 0.85)
						end
					end
				end
			end
		end
		if response.code ~= "ok" and type(response.message) == "string" and response.message ~= "" then
			toast(response.message, if response.ok == true then "warning" else "error", 5)
			if response.ok ~= true then
				playSound("error")
			end
		end
		if type(response.state) == "table" then
			-- Meldungen stecken schon in `granted`
			response.state.messages = nil
			applyState(response.state)
		else
			render()
		end
	end)
end

--- Knopf im Banner. 22.12.2026 (Wunsch des Nutzers: nie alles auf einmal): Ist genau eine Belohnung bereit, wird sie
--- abgeholt, bei mehreren geht das Fenster auf und man holt jede einzeln.
function PlaytimeController.claim()
	local s = current
	if type(s) ~= "table" then
		return
	end
	local ready: { any } = {}
	if s.enabled == true and type(s.rewards) == "table" then
		for _, entry in s.rewards do
			if type(entry) == "table" and entry.status == "ready" then
				table.insert(ready, entry.minutes)
			end
		end
	end
	if dailyReady(s) > 0 then
		table.insert(ready, "daily")
	end
	if #ready == 1 then
		claimWhat(ready[1], nil)
	else
		PlaytimeController.open()
	end
end

--- Chancen zeigen (Roblox-Regel vor bezahltem Zufall): Chancen-Dialog der Menüs, sonst einfache Bestätigung.
local function showOdds(odds: any, onBuy: () -> ())
	local menu = getController("MenuController")
	if menu and type(menu.showOdds) == "function" then
		-- Die Tafel geht zu: der Chancen-Dialog liegt (altes Kit) im ScreenGui "DinoMenus" unter dem Menü-Band.
		PlaytimeController.close()
		local ok, shown = pcall(menu.showOdds, odds, onBuy)
		if ok and shown == true then
			return
		end
	end
	-- STUDIO-TEST: Ersatz ohne Tabelle (nur Hinweistext), falls MenuController.showOdds fehlt.
	Kit.confirm({
		title = tostring(odds.displayName or t("skipAllLabel")),
		icon = "🎲",
		family = "economy",
		text = tostring(odds.note or ""),
		yesText = "Continue to purchase",
		yesColor = "robux",
		noText = "Back",
		onYes = onBuy,
	})
end

skipAll = function(retried: boolean)
	if skipping then
		return
	end
	skipping = true
	local v = view
	if v then
		v.skip.setEnabled(false)
	end
	task.spawn(function()
		local remote = skipRemote or getRemote("func", "SkipAll")
		skipRemote = remote
		local ok, response = false, nil
		if remote then
			ok, response = pcall(function(): any
				return remote:InvokeServer()
			end)
		end
		skipping = false
		render()
		if not ok or type(response) ~= "table" then
			toast(t("skipAllDisabled"), "error")
			playSound("error")
			return
		end
		local code = response.code
		if code == "oddsRequired" and not retried then
			if type(response.odds) == "table" then
				showOdds(response.odds, function()
					skipAll(true)
				end)
			else
				toast("The odds could not be loaded. Please try again.", "warning")
			end
		elseif code == "prompted" or (response.ok == true and code == nil) then
			toast("The Roblox purchase window was opened.", "info")
		elseif code == "simulated" then
			toast("Purchase simulated (Studio test only).", "info")
		elseif response.ok ~= true then
			local message = if type(response.message) == "string" and response.message ~= ""
				then response.message
				else t("skipAllDisabled")
			toast(message, "warning", 5)
			playSound("error")
		end
	end)
end

---------------------------------------------------------------------------
-- Eingaben melden (gedrosselt)
---------------------------------------------------------------------------

local lastActivitySent = -math.huge

local function reportActivity()
	local now = os.clock()
	if now - lastActivitySent < REPORT_SECONDS then
		return
	end
	local remote = activityRemote
	if remote == nil then
		return
	end
	lastActivitySent = now
	remote:FireServer()
end

local MOVE_INPUTS: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.MouseMovement] = true,
	[Enum.UserInputType.MouseWheel] = true,
	[Enum.UserInputType.Touch] = true,
	[Enum.UserInputType.Gamepad1] = true,
}

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------

function PlaytimeController:Init() end

function PlaytimeController:Start()
	UserInputService.InputBegan:Connect(function()
		reportActivity()
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if MOVE_INPUTS[input.UserInputType] then
			reportActivity()
		end
	end)

	--- Gemerktes Banner zeigen, sobald Kampf und Anzeigen oben vorbei sind und noch etwas abzuholen ist.
	local function showPending()
		local labels = pendingLabels
		if labels == nil or battleBusy() or topBusy() then
			return
		end
		pendingLabels = nil
		local s = current
		local ready = if type(s) == "table"
			then (if s.enabled == true then tonumber(s.readyCount) or 0 else 0)
				+ (tonumber(s.mailboxCount) or 0)
				+ dailyReady(s)
			else 0
		if #labels > 0 and ready > 0 and not PlaytimeController.isOpen() then
			showBanner(labels)
			playSound(sounds.ready)
		end
	end

	-- Kampf: Tafel zu. 12.12.2026: ein offenes Banner verschwindet und kommt nach dem Kampf wieder
	-- (erst wenn auch der Ergebnis-Bildschirm zu ist).
	localPlayer:GetAttributeChangedSignal("InBattle"):Connect(function()
		afterBattleToken += 1
		if localPlayer:GetAttribute("InBattle") == true then
			PlaytimeController.close()
			if banner ~= nil then
				pendingLabels = bannerLabels or pendingLabels or {}
				hideBanner()
			end
			return
		end
		local token = afterBattleToken
		task.spawn(function()
			while (battleBusy() or topBusy()) and token == afterBattleToken do
				task.wait(0.5)
			end
			task.wait(afterBattleDelay)
			if token ~= afterBattleToken then
				return
			end
			showPending()
		end)
	end)

	-- 19.12.2026: Meteor-Anzeige oder Server-Ansage oben: offenes Banner weg, danach wieder zeigen
	task.spawn(function()
		local playerGui = localPlayer:WaitForChild("PlayerGui")
		local topToken = 0
		local function onTopChanged()
			topToken += 1
			if topBusy() then
				if banner ~= nil then
					pendingLabels = bannerLabels or pendingLabels or {}
					hideBanner()
				end
				return
			end
			local token = topToken
			task.delay(0.6, function()
				if token == topToken then
					showPending()
				end
			end)
		end
		for _, name in TOP_FLAGS do
			playerGui:GetAttributeChangedSignal(name):Connect(onTopChanged)
		end
		onTopChanged()
	end)

	task.spawn(function()
		local stateRemote = getRemote("event", "State")
		if stateRemote then
			stateRemote.OnClientEvent:Connect(function(payload: any)
				local applied, err = pcall(applyState, payload)
				if not applied then
					warn(`[Playtime] State: {tostring(err)}`)
				end
			end)
		end
		activityRemote = getRemote("event", "Activity")
		claimRemote = getRemote("func", "Claim")
		local getState = getRemote("func", "GetState")
		if getState == nil then
			return
		end
		-- Erster Stand (danach kommen alle Änderungen als Playtime.State). Bei Fehler kurz erneut fragen.
		for _ = 1, 5 do
			local fetched, payload = pcall(function(): any
				return getState:InvokeServer()
			end)
			if fetched and type(payload) == "table" then
				applyState(payload)
				return
			end
			task.wait(5)
		end
	end)

	-- Lokaler Countdown. Öffnet ein Menü-Fenster (Lobby-Zone o. ä.), geht die Tafel zu (keine zwei Tafeln übereinander).
	task.spawn(function()
		while true do
			task.wait(REFRESH_SECONDS)
			if PlaytimeController.isOpen() then
				local menu = getController("MenuController")
				if menu and type(menu.isOpen) == "function" then
					local ok, open = pcall(menu.isOpen)
					if ok and open == true then
						PlaytimeController.close()
					end
				end
			end
			local rendered, err = pcall(render)
			if not rendered then
				warn(`[Playtime] Anzeige: {tostring(err)}`)
				task.wait(5)
			end
		end
	end)
end

return PlaytimeController
