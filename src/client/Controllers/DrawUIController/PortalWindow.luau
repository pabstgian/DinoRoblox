--!strict
--[[
	DrawUIController/PortalWindow.luau – Portal-Fenster (Agent 25).

	VERALTET (Eier statt Packs 09.12.2026): Es gibt kein Gratis-Ziehen und kein Portal-Fenster mehr. init.luau lädt
	dieses Modul nicht mehr; gezogen wird über die Eier im Shop (MenuController/Windows/Shop.luau). Die Datei bleibt
	nur als Vorlage liegen und kann gelöscht werden.

	Ein Fenster für alle 4 Portale (Trias, Jura, Kreide, Eiszeit). Inhalt:
	  - Kopf: Portal-Name, Zeitalter, Knopf "Chancen" (Roblox-Regel: immer gut erreichbar), Schliessen
	  - Glück: Gesamtglück gross + jede Quelle einzeln (Basis, Siege, Serie, 2× Glück, Trank,
	    Event) und "noch X Siege bis ×Y" (Prompt: alles jederzeit sichtbar)
	  - Chancen pro Karte mit dem eigenen Glück (Kurzfassung)
	  - Ziehen-Knopf mit Cooldown-Balken und Restzeit (Server-Zeit, nur Anzeige)
	  - Triple / Fast / Auto Open: Status, Schalter (Auto Open, Schnell-Show) oder "Freischalten"
	  - Inventar-Warnung (voll / fast voll) mit «Verkaufen» und «Plätze kaufen»
	  - "Letzte Züge" (auch Auto Open)
	  - Welten-System (07.12.2026): gesperrtes Portal zeigt über Ziehen-Knopf und Gamepässen eine Sperre mit
	    Worlds.texts.lockedLong (setLock); die Glück-Liste hat eine Zeile "Rebirth-Faktor" (nur ab 1 Rebirth)
	  - Shop-Ausbau 08.12.2026: Glück-Liste zeigt auch Glück-Pass 2×/3× (gamepassKey) bzw. "2× Glück gratis",
	    die Trank-Stufe, Max-Glück, Server-Glück / "Nach dem Einschlag" (mit Restzeit) und einen Hinweis, wenn der
	    Boost-Deckel griff (boostCapped). Reihenfolge nach `order` der Aufschlüsselung (sonst Luck.stacking.order).
	    Die Liste scrollt, falls sie nicht mehr in das Feld passt.
	  - Etappen (mega fast-paced 08.12.2026): bei Welt-Portalen eine Leiste unter dem Kopf mit Reitern I / II / III
	    (Worlds.texts.stageChoice, ctrl.getStageInfo -> setStages). Gesperrte Reiter zeigen "Ab X Glück" und lassen
	    sich nicht wählen (ctrl.selectStage gibt dann nur den Hinweis). Rechts der Etappen-Bonus (stageBonusText).
	    Das Fenster wird dafür um die Leiste höher (applyLayout); Event-Portale ohne Etappen behalten die alte Grösse.
	    Die Glück-Zeile "Siege" heisst jetzt "Siege und Züge" (erspieltes Glück aus beidem).
	  - UI-Stil-Runde 08.12.2026 (Roblox-Simulator-Stil, nur Darstellung): Titel-Band in Portal-Farbe, dicke dunkle
	    Ränder (Settings.colors.outline), Etappen als grosse runde Reiter (gesperrt grau mit 🔒 und "Ab X Glück"),
	    grosser Knopf "🎲 ZIEHEN", Chancen kompakt (Seltenheit farbig, "1 zu N" gross), Knöpfe mindestens 44 px,
	    Pop-in beim Öffnen.

	Das Fenster liest den Zustand nur über ctrl (init.luau) und schickt nichts selbst.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Gui = require(script.Parent:WaitForChild("Gui") :: ModuleScript)
local OddsPanel = require(script.Parent:WaitForChild("OddsPanel") :: ModuleScript)

local Config: any = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)
local Luck = Config.Luck
local Monetization = Config.Monetization

local C = Settings.colors
local SIZE = Settings.windowSize

--- Etappen-Leiste (mega fast-paced 08.12.2026): Höhe und Abstand darunter (Pixel). Das Fenster wird mit Leiste um
--- STAGE_BAR_HEIGHT + STAGE_BAR_GAP höher (Skalierung siehe rescale).
-- STUDIO-TEST: Handy quer: Fenster mit Leiste (Höhe + 52) noch gut lesbar und ganz sichtbar (minScale 0,5)?
-- UI-Stil-Runde 08.12.2026: Leiste 58 hoch (runde Reiter 48 hoch, Daumen-Regel ≥ 44 px), Fenster also + 66.
local STAGE_BAR_HEIGHT = 58
local STAGE_BAR_GAP = 8
--- Breite der Etappen-Reiter, Abstand, linker Rand (nach "Etappe wählen").
local STAGE_TAB_WIDTH = 150
local STAGE_TAB_GAP = 8
local STAGE_TABS_LEFT = 100

--- Höhen der rechten Spalte (UI-Stil-Runde 08.12.2026): Inventar-Zeile 52 (Knöpfe 44), "Letzte Züge" 56.
local INVENTORY_HEIGHT = 52
local FEED_HEIGHT = 56

--- Icon vor dem Gamepass-Namen (UI-Stil-Runde 08.12.2026).
local PASS_ICONS: { [string]: string } = {
	TripleOpen = "🃏",
	FastOpen = "⚡",
	AutoOpen = "🔁",
}

local PortalWindow = {}

local ctrl: any = nil
local ui: { [string]: any } = {}
local portalId: string? = nil
local feed: { any } = {}
--- Etappen-IDs der Reiter 1..3 (setStages).
local stageIds: { [number]: string } = {}

---------------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------------

local function panel(props: { [string]: any }): Frame
	local base: { [string]: any } = {
		BackgroundColor3 = C.panel,
		BorderSizePixel = 0,
	}
	for key, value in props do
		base[key] = value
	end
	local frame: Frame = Gui.new("Frame", base)
	Gui.corner(frame, Settings.corner.m)
	return frame
end

--- Feld im Roblox-Stil (UI-Stil-Runde 08.12.2026): dunkler Rand und leichter Verlauf (oben hell, unten dunkler).
local function framed(frame: Frame, thickness: number?): Frame
	Gui.stroke(frame, C.outline, thickness or 2.5, 0)
	Gui.gradient(frame, ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 205, 220)), 90)
	return frame
end

local function luckRow(parent: Instance, order: number): (TextLabel, TextLabel)
	local frame: Frame = Gui.new("Frame", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	local name = Gui.label({
		Size = UDim2.new(0.62, 0, 1, 0),
		TextSize = 15,
		Font = Settings.font,
		TextColor3 = C.muted,
		Parent = frame,
	})
	local value = Gui.label({
		Position = UDim2.fromScale(0.62, 0),
		Size = UDim2.new(0.38, 0, 1, 0),
		TextSize = 19,
		Font = Settings.fontTitle,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = frame,
	})
	Gui.outline(value, 1.5)
	return name, value
end

--- Hex-Farbe für RichText (<font color="#RRGGBB">).
local function hex(color: Color3): string
	return string.format("#%02X%02X%02X", math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
end

local function passChip(parent: Instance, order: number, key: string): any
	local button = Gui.button({
		Name = key,
		LayoutOrder = order,
		Size = UDim2.new(0.32, 0, 1, 0),
		BackgroundColor3 = C.panelLight,
		TextColor3 = C.text,
		Text = "",
		Parent = parent,
	}, function()
		PortalWindow.onPassClicked(key)
	end)
	-- Rand des Knopfs (Gui.button "ButtonStroke") übernehmen: dunkel, Dicke 3; setPasses färbt ihn grün, wenn an.
	local stroke = Gui.stroke(button, C.outline, Settings.strokeWidth.button, 0)
	local name = (Monetization.gamepassByKey[key] and Monetization.gamepassByKey[key].displayName) or key
	local title = Gui.label({
		Position = UDim2.fromOffset(6, 5),
		Size = UDim2.new(1, -12, 0, 24),
		TextSize = 18,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Settings.fontTitle,
		Text = if PASS_ICONS[key] then `{PASS_ICONS[key]} {name}` else name,
		Parent = button,
	})
	Gui.textSize(title, 18, 10)
	Gui.outline(title, 2)
	local state = Gui.label({
		Position = UDim2.fromOffset(6, 30),
		Size = UDim2.new(1, -12, 1, -34),
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Settings.font,
		TextColor3 = C.muted,
		Parent = button,
	})
	Gui.textSize(state, 14, 9)
	state.TextScaled = true
	Gui.outline(state, 1.2)
	return { button = button, stroke = stroke, title = title, state = state }
end

local function build(screenParent: Instance)
	local screen: ScreenGui = Gui.new("ScreenGui", {
		Name = "DrawPortal",
		DisplayOrder = Settings.displayOrder.window,
		IgnoreGuiInset = false,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
		Parent = screenParent,
	})
	ui.screen = screen

	local main = panel({
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(SIZE.X, SIZE.Y),
		BackgroundColor3 = C.background,
		Parent = screen,
	})
	-- UI-Stil-Runde 08.12.2026: Fenster wie Kit.window (Ecken l, dicker dunkler Rand, Verlauf)
	Gui.corner(main, Settings.corner.l)
	ui.mainStroke = Gui.stroke(main, C.outline, Settings.strokeWidth.window, 0)
	Gui.gradient(main, ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 175, 195)), 90)
	ui.main = main
	ui.scale = Gui.new("UIScale", { Parent = main })
	ui.layoutOffset = 0 -- mega fast-paced 08.12.2026: Höhe der Etappen-Leiste (0 = keine), siehe applyLayout
	local function rescale()
		local abs = screen.AbsoluteSize
		local margin = Settings.windowMargin
		local height = SIZE.Y + (ui.layoutOffset or 0)
		ui.scale.Scale = math.clamp(
			math.min((abs.X - margin * 2) / SIZE.X, (abs.Y - margin * 2) / height),
			Settings.minScale,
			Settings.maxScale
		)
	end
	ui.rescale = rescale
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	rescale()

	-- Kopf: Titel-Band in Portal-Farbe (setPortal färbt die Verläufe). Oben rund, unten gerade, dunkle Linie.
	local head = panel({
		Name = "Head",
		Size = UDim2.new(1, 0, 0, 64),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = main,
	})
	Gui.corner(head, Settings.corner.l)
	ui.headGradient = Gui.gradient(head, ColorSequence.new(C.header, C.headerDark), 90)
	local headFill: Frame = Gui.new("Frame", {
		Name = "HeaderFill",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0.5, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Parent = head,
	})
	ui.headFillGradient = Gui.gradient(headFill, ColorSequence.new(C.header, C.headerDark), 90)
	Gui.new("Frame", {
		Name = "HeaderLine",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = C.outline,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = head,
	})
	ui.title = Gui.label({
		Position = UDim2.fromOffset(18, 3),
		Size = UDim2.new(1, -260, 0, 38),
		Text = "Portal",
		TextSize = 32,
		Font = Settings.fontTitle,
		ZIndex = 2,
		Parent = head,
	})
	Gui.outline(ui.title, 3)
	ui.era = Gui.label({
		Position = UDim2.fromOffset(19, 40),
		Size = UDim2.new(1, -260, 0, 18),
		Text = "",
		TextSize = 14,
		TextScaled = true,
		TextColor3 = C.text,
		TextTransparency = 0.1,
		Font = Settings.font,
		ZIndex = 2,
		Parent = head,
	})
	Gui.textSize(ui.era, 14, 9)
	Gui.outline(ui.era, 1.5)
	ui.oddsButton = Gui.button({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -72, 0.5, -1),
		Size = UDim2.fromOffset(150, 46),
		Text = "📊 Chancen",
		TextSize = 20,
		BackgroundColor3 = C.accent,
		ZIndex = 2,
		Parent = head,
	}, function()
		if portalId then
			ctrl.openOdds(portalId)
		end
	end)
	ui.closeButton = Gui.button({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, -1),
		Size = UDim2.fromOffset(48, 48),
		Text = "X",
		TextSize = 26,
		BackgroundColor3 = C.bad,
		TextColor3 = C.text,
		ZIndex = 2,
		Parent = head,
	}, function()
		ctrl.close()
	end)

	-- Etappen-Leiste (mega fast-paced 08.12.2026): Etappe I / II / III der Welt wählen. Gesperrte Etappen zeigen
	-- "Ab X Glück" und lassen sich nicht wählen. Nur bei Welt-Portalen sichtbar (applyLayout schiebt den Rest nach unten).
	-- STUDIO-TEST: Reiter gut tippbar (146 × 38 px), gewählter Reiter klar erkennbar (Portal-Farbe, gelber Rand)?
	local stageBar = panel({
		Name = "Stages",
		Position = UDim2.fromOffset(16, 76),
		Size = UDim2.new(1, -32, 0, STAGE_BAR_HEIGHT),
		BackgroundColor3 = C.panelDark,
		Visible = false,
		Parent = main,
	})
	framed(stageBar)
	ui.stageBar = stageBar
	ui.stageCaption = Gui.label({
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.fromOffset(STAGE_TABS_LEFT - 18, STAGE_BAR_HEIGHT),
		Text = "Etappe wählen",
		TextSize = 16,
		Font = Settings.fontTitle,
		TextColor3 = C.text,
		Parent = stageBar,
	})
	Gui.textSize(ui.stageCaption, 16, 9)
	ui.stageCaption.TextScaled = true
	Gui.outline(ui.stageCaption, 1.5)
	ui.stageTabs = {}
	for index = 1, 3 do
		-- Grosser runder Reiter (Pillenform): oben die Etappe gross ("II"), darunter kurz der Zustand
		local tab = Gui.button({
			Name = "Stage" .. index,
			Position = UDim2.fromOffset(STAGE_TABS_LEFT + (index - 1) * (STAGE_TAB_WIDTH + STAGE_TAB_GAP), 5),
			Size = UDim2.fromOffset(STAGE_TAB_WIDTH, STAGE_BAR_HEIGHT - 10),
			BackgroundColor3 = C.panelLight,
			TextColor3 = C.text,
			Text = "",
			Parent = stageBar,
		}, function()
			PortalWindow.onStageClicked(index)
		end)
		Gui.round(tab)
		-- Rand des Knopfs (Gui.button) unverändert übernehmen; für die Wahl nur Farbe und Dicke ändern
		local stroke: UIStroke? = nil
		for _, child in tab:GetChildren() do
			if child:IsA("UIStroke") and child.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
				stroke = child
				break
			end
		end
		if stroke == nil then
			stroke = Gui.stroke(tab, C.outline, 2, 0)
		end
		local name = Gui.label({
			Name = "StageName",
			Position = UDim2.fromOffset(8, 1),
			Size = UDim2.new(1, -16, 0, 26),
			Text = "",
			TextSize = 26,
			TextXAlignment = Enum.TextXAlignment.Center,
			Font = Settings.fontTitle,
			Parent = tab,
		})
		Gui.outline(name, 2.5)
		local sub = Gui.label({
			Name = "StageState",
			Position = UDim2.fromOffset(10, 26),
			Size = UDim2.new(1, -20, 1, -29),
			Text = "",
			TextSize = 13,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			Font = Settings.font,
			TextColor3 = C.muted,
			Parent = tab,
		})
		Gui.textSize(sub, 13, 8)
		Gui.outline(sub, 1.2)
		local border = stroke :: UIStroke
		ui.stageTabs[index] = { button = tab, stroke = border, thickness = border.Thickness, color = border.Color, name = name, sub = sub }
	end
	local bonusLeft = STAGE_TABS_LEFT + 3 * (STAGE_TAB_WIDTH + STAGE_TAB_GAP) + 4
	ui.stageBonus = Gui.label({
		Position = UDim2.fromOffset(bonusLeft, 0),
		Size = UDim2.new(1, -(bonusLeft + 10), 1, 0),
		Text = "",
		TextSize = 14,
		TextScaled = true,
		TextColor3 = C.luck,
		Font = Settings.font,
		Parent = stageBar,
	})
	Gui.textSize(ui.stageBonus, 14, 9)
	Gui.outline(ui.stageBonus, 1.2)

	-- Glück (links)
	local luck = panel({
		Name = "Luck",
		Position = UDim2.fromOffset(16, 76),
		Size = UDim2.fromOffset(300, SIZE.Y - 92),
		Parent = main,
	})
	framed(luck)
	ui.luckPanel = luck
	local luckTitle = Gui.label({
		Position = UDim2.fromOffset(16, 8),
		Size = UDim2.new(1, -32, 0, 22),
		Text = "🍀 DEIN GLÜCK",
		TextSize = 18,
		Font = Settings.fontTitle,
		Parent = luck,
	})
	Gui.outline(luckTitle, 2)
	ui.luckTotal = Gui.label({
		Position = UDim2.fromOffset(16, 30),
		Size = UDim2.new(1, -32, 0, 54),
		Text = "1",
		TextSize = 50,
		TextColor3 = C.luck,
		Font = Settings.fontTitle,
		Parent = luck,
	})
	Gui.outline(ui.luckTotal, 3.5)
	-- Shop-Ausbau 08.12.2026: ScrollingFrame statt Frame (mehr Zeilen: Max-Glück, Server-Glück, Deckel-Hinweis)
	-- STUDIO-TEST: Scrollbalken rechts überdeckt die Werte nicht? Ohne Boosts sollte nichts scrollen.
	local rows: ScrollingFrame = Gui.new("ScrollingFrame", {
		Position = UDim2.fromOffset(16, 88),
		Size = UDim2.new(1, -32, 1, -150),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.muted,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = luck,
	})
	Gui.list(rows, Enum.FillDirection.Vertical, 2)
	ui.luckRows = {}
	for index, key in { "base", "wins", "companions", "rebirth", "additive", "streak", "gamepass", "playtimeBoost", "potion", "maxLuck", "server", "event", "capped" } do
		local name, value = luckRow(rows, index)
		ui.luckRows[key] = { name = name, value = value, frame = name.Parent }
	end
	-- Shop-Ausbau 08.12.2026: neue Zeilen erst sichtbar, wenn der Faktor wirkt
	for _, key in { "playtimeBoost", "maxLuck", "server", "capped" } do
		ui.luckRows[key].frame.Visible = false
	end
	ui.luckRows.capped.name.TextColor3 = C.warning
	-- Rebirth-Zeile (07.12.2026): zweizeilig "Rebirth-Faktor / multipliziert dein Glück" (Shop-Ausbau 08.12.2026:
	-- Faktor im Produkt), nur ab 1 Rebirth sichtbar.
	-- STUDIO-TEST: Passt die Liste mit Rebirth- UND Event-Zeile noch über den Hinweis unten (Höhe 318 px)?
	do
		local row = ui.luckRows.rebirth
		row.frame.Size = UDim2.new(1, 0, 0, 34)
		row.name.RichText = true
		row.name.TextSize = 15
		row.frame.Visible = false
	end
	-- mega fast-paced 08.12.2026: "Siege und Züge" zweizeilig (Zahl der Siege und Züge klein darunter)
	-- STUDIO-TEST: zweite Zeile "12 Siege · 340 Züge" passt in die Namensspalte (62 %)?
	do
		local row = ui.luckRows.wins
		row.frame.Size = UDim2.new(1, 0, 0, 34)
		row.name.RichText = true
		row.name.TextSize = 15
	end
	ui.streakHint = Gui.label({
		LayoutOrder = 2000, -- Shop-Ausbau 08.12.2026: nach allen Zeilen (Reihenfolge siehe applyRowOrder)
		Size = UDim2.new(1, 0, 0, 40),
		Text = "",
		TextSize = 14,
		TextColor3 = C.luck,
		Font = Settings.font,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = rows,
	})
	Gui.outline(ui.streakHint, 1.2)
	local luckNote = Gui.label({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -10),
		Size = UDim2.new(1, -32, 0, 48),
		Text = "Glück wirkt nur auf die Seltenheit. Die Varianten-Chancen sind fest.",
		TextSize = 13,
		TextColor3 = C.muted,
		Font = Settings.font,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		Parent = luck,
	})
	Gui.outline(luckNote, 1)

	-- Rechte Spalte
	local right: Frame = Gui.new("Frame", {
		Name = "Right",
		Position = UDim2.fromOffset(332, 76),
		Size = UDim2.fromOffset(SIZE.X - 348, SIZE.Y - 92),
		BackgroundTransparency = 1,
		Parent = main,
	})
	ui.right = right
	Gui.list(right, Enum.FillDirection.Vertical, 8)

	-- Chancen kurz
	-- Höhen der rechten Spalte (468 px): 170 + 80 + 64 + 52 + 56 + 4 × 8 Abstand = 454
	-- (UI-Stil-Runde 08.12.2026: Inventar 52 und "Letzte Züge" 56 statt 36 / 72, Summe gleich)
	local odds = panel({ Name = "Odds", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 170), Parent = right })
	framed(odds)
	-- mega fast-paced 08.12.2026: Titel nennt die Etappe (setOdds, odds.stageName)
	ui.oddsTitle = Gui.label({
		Position = UDim2.fromOffset(14, 4),
		Size = UDim2.new(1, -28, 0, 21),
		Text = "🎲 Chancen pro Karte",
		TextSize = 16,
		Font = Settings.fontTitle,
		Parent = odds,
	})
	Gui.outline(ui.oddsTitle, 1.5)
	local oddsList: Frame = Gui.new("Frame", {
		Position = UDim2.fromOffset(14, 27),
		Size = UDim2.new(1, -28, 1, -31),
		BackgroundTransparency = 1,
		Parent = odds,
	})
	Gui.list(oddsList, Enum.FillDirection.Vertical, 0)
	ui.oddsRows = {}
	for index, rarity in Config.Rarities.list do
		local frame: Frame = Gui.new("Frame", {
			LayoutOrder = index,
			Size = UDim2.new(1, 0, 0, 19),
			BackgroundTransparency = 1,
			Parent = oddsList,
		})
		-- UI-Stil-Runde 08.12.2026: Seltenheit farbig (Theme.rarityColor), "1 zu N" gross, Prozent klein rechts
		local rarityName = Gui.label({
			Size = UDim2.new(0.36, 0, 1, 0),
			Text = rarity.displayName,
			TextColor3 = Gui.rarityColor(rarity.id, rarity.color),
			TextSize = 16,
			Font = Settings.fontTitle,
			Parent = frame,
		})
		Gui.outline(rarityName, 1.5)
		local value = Gui.label({
			Position = UDim2.fromScale(0.36, 0),
			Size = UDim2.new(0.42, 0, 1, 0),
			Text = "…",
			TextSize = 17,
			Font = Settings.fontTitle,
			TextXAlignment = Enum.TextXAlignment.Right,
			Parent = frame,
		})
		-- mega fast-paced 08.12.2026: "1 zu N (Höchstwert)" ist länger -> verkleinern statt umbrechen
		Gui.textSize(value, 17, 9)
		value.TextScaled = true
		Gui.outline(value, 1.5)
		local percent = Gui.label({
			Position = UDim2.fromScale(0.79, 0),
			Size = UDim2.new(0.21, 0, 1, 0),
			Text = "",
			TextSize = 12,
			Font = Settings.font,
			TextColor3 = C.muted,
			TextXAlignment = Enum.TextXAlignment.Right,
			Parent = frame,
		})
		Gui.textSize(percent, 12, 8)
		percent.TextScaled = true
		ui.oddsRows[rarity.id] = { value = value, percent = percent }
	end

	-- Ziehen
	local draw = Gui.button({
		Name = "Draw",
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 80),
		Text = "",
		ClipsDescendants = true,
		Parent = right,
	}, function()
		if portalId then
			ctrl.requestDraw(portalId)
		end
	end)
	ui.drawButton = draw
	Gui.corner(draw, Settings.corner.l)
	ui.drawFill = Gui.new("Frame", {
		Name = "Cooldown",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = C.outline,
		BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
		Parent = draw,
	})
	Gui.corner(ui.drawFill, Settings.corner.l)
	-- UI-Stil-Runde 08.12.2026: weisse Titelschrift mit dickem dunklem Rand, "🎲" davor (update)
	ui.drawLabel = Gui.label({
		Position = UDim2.fromOffset(8, 5),
		Size = UDim2.new(1, -16, 0, 44),
		Text = "🎲 ZIEHEN",
		TextSize = 38,
		TextScaled = true,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Settings.fontTitle,
		Parent = draw,
	})
	Gui.textSize(ui.drawLabel, 38, 16)
	Gui.outline(ui.drawLabel, 3.5)
	ui.drawSub = Gui.label({
		Position = UDim2.fromOffset(8, 50),
		Size = UDim2.new(1, -16, 0, 22),
		Text = "",
		TextSize = 15,
		TextScaled = true,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Settings.font,
		Parent = draw,
	})
	Gui.textSize(ui.drawSub, 15, 9)
	Gui.outline(ui.drawSub, 1.5)

	-- Gamepässe
	local passes: Frame = Gui.new("Frame", {
		Name = "Passes",
		LayoutOrder = 3,
		Size = UDim2.new(1, 0, 0, 64),
		BackgroundTransparency = 1,
		Parent = right,
	})
	Gui.list(passes, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Center)
	ui.chips = {
		TripleOpen = passChip(passes, 1, "TripleOpen"),
		FastOpen = passChip(passes, 2, "FastOpen"),
		AutoOpen = passChip(passes, 3, "AutoOpen"),
	}

	-- Inventar
	local inventory = panel({ Name = "Inventory", LayoutOrder = 4, Size = UDim2.new(1, 0, 0, INVENTORY_HEIGHT), Parent = right })
	framed(inventory)
	ui.inventoryLabel = Gui.label({
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -250, 1, 0),
		Text = "",
		TextSize = 15,
		TextScaled = true,
		Font = Settings.font,
		Parent = inventory,
	})
	Gui.textSize(ui.inventoryLabel, 16, 9)
	Gui.outline(ui.inventoryLabel, 1.2)
	ui.sellButton = Gui.button({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -128, 0.5, 0),
		Size = UDim2.fromOffset(112, 44),
		Text = "💰 Verkaufen",
		TextSize = 15,
		BackgroundColor3 = C.secondary,
		TextColor3 = C.text,
		Parent = inventory,
	}, function()
		ctrl.openInventory()
	end)
	ui.slotsButton = Gui.button({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(116, 44),
		Text = "📦 Plätze",
		TextSize = 16,
		BackgroundColor3 = C.good,
		TextColor3 = C.text,
		Parent = inventory,
	}, function()
		ctrl.buySlots()
	end)
	ui.inventoryPanel = inventory

	-- Sperre (Welten-System): liegt über Ziehen-Knopf und Gamepass-Feldern (rechte Spalte, y 254 bis 406)
	-- und fängt Klicks ab. Der Server lehnt gesperrte Portale ohnehin ab (Draw.Notice portalLocked).
	-- STUDIO-TEST: Lage über Ziehen-Knopf (80) + Abstand (8) + Gamepässen (64) prüfen.
	local lockTop = 76 + 170 + 8
	ui.lockTop = lockTop -- mega fast-paced 08.12.2026: plus Etappen-Leiste (applyLayout)
	local lock: TextButton = Gui.new("TextButton", {
		Name = "Lock",
		Position = UDim2.fromOffset(332, lockTop),
		Size = UDim2.fromOffset(SIZE.X - 348, 80 + 8 + 64),
		BackgroundColor3 = C.panelDark,
		BackgroundTransparency = 0.04,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Text = "",
		ZIndex = 5,
		Visible = false,
		Parent = main,
	})
	lock:SetAttribute("AutoClickSound", false)
	Gui.corner(lock, Settings.corner.l)
	Gui.stroke(lock, C.bad, Settings.strokeWidth.button, 0)
	lock.Activated:Connect(function()
		if portalId then
			ctrl.onLockedClicked(portalId)
		end
	end)
	-- Schloss: runder dunkler Kreis mit 🔒 (UI-Stil-Runde 08.12.2026)
	local icon: Frame = Gui.new("Frame", {
		Name = "Icon",
		Position = UDim2.fromOffset(14, 14),
		Size = UDim2.fromOffset(64, 64),
		BackgroundColor3 = C.outline,
		BorderSizePixel = 0,
		ZIndex = 6,
		Parent = lock,
	})
	Gui.round(icon)
	Gui.stroke(icon, C.bad, Settings.strokeWidth.button, 0)
	Gui.label({
		Name = "Emoji",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.7, 0.7),
		Text = "🔒",
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Settings.fontTitle,
		ZIndex = 7,
		Parent = icon,
	})
	ui.lockTitle = Gui.label({
		Position = UDim2.fromOffset(92, 10),
		Size = UDim2.new(1, -106, 0, 36),
		Text = "GESPERRT",
		TextSize = 32,
		TextColor3 = C.bad,
		Font = Settings.fontTitle,
		ZIndex = 6,
		Parent = lock,
	})
	Gui.outline(ui.lockTitle, 3)
	ui.lockText = Gui.label({
		Position = UDim2.fromOffset(92, 48),
		Size = UDim2.new(1, -106, 0, 44),
		Text = "",
		TextSize = 16,
		TextScaled = true,
		Font = Settings.font,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 6,
		Parent = lock,
	})
	Gui.textSize(ui.lockText, 16, 10)
	Gui.outline(ui.lockText, 1.5)
	ui.lockHint = Gui.label({
		Position = UDim2.fromOffset(16, 98),
		Size = UDim2.new(1, -32, 0, 46),
		Text = "",
		TextSize = 13,
		TextScaled = true,
		TextColor3 = C.muted,
		Font = Settings.font,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 6,
		Parent = lock,
	})
	Gui.textSize(ui.lockHint, 13, 9)
	Gui.outline(ui.lockHint, 1)
	ui.lock = lock

	-- Letzte Züge
	local feedPanel = panel({ Name = "Feed", LayoutOrder = 5, Size = UDim2.new(1, 0, 0, FEED_HEIGHT), Parent = right })
	framed(feedPanel)
	local feedTitle = Gui.label({
		Position = UDim2.fromOffset(12, 2),
		Size = UDim2.new(1, -24, 0, 16),
		Text = "🕘 Letzte Züge",
		TextSize = 13,
		Font = Settings.fontTitle,
		TextColor3 = C.muted,
		Parent = feedPanel,
	})
	Gui.outline(feedTitle, 1)
	local feedRow: Frame = Gui.new("Frame", {
		Position = UDim2.fromOffset(10, 19),
		Size = UDim2.new(1, -20, 1, -24),
		BackgroundTransparency = 1,
		Parent = feedPanel,
	})
	Gui.list(feedRow, Enum.FillDirection.Horizontal, 5)
	ui.feedRow = feedRow
end

---------------------------------------------------------------------------
-- Anzeige
---------------------------------------------------------------------------

local function setRow(key: string, name: string?, value: string?, color: Color3?)
	local row = ui.luckRows[key]
	if row == nil then
		return
	end
	if name == nil then
		row.frame.Visible = false
		return
	end
	row.frame.Visible = true
	row.name.Text = name
	row.value.Text = value or ""
	row.value.TextColor3 = color or C.text
end

--- Shop-Ausbau 08.12.2026: Faktor aus Luck.stacking.order -> Zeile der Glück-Liste.
local ROW_FOR_FACTOR: { [string]: string } = {
	base = "base",
	earned = "wins",
	companions = "companions",
	streak = "streak",
	rebirth = "rebirth",
	gamepass = "gamepass",
	playtimeBoost = "playtimeBoost",
	potion = "potion",
	maxLuck = "maxLuck",
	server = "server",
	event = "event",
}

--- Shop-Ausbau 08.12.2026: Zeilen in der Reihenfolge `order` (Aufschlüsselung) bzw. Luck.stacking.order.
--- "Zusammen" (Grundglück) steht direkt vor "Serie"; Deckel-Hinweis ganz unten. Designer-Vorgabe 08.12.2026:
--- ab "Serie" werden alle Zeilen multipliziert (auch der Rebirth-Faktor).
local function applyRowOrder(order: any)
	local list: any = order
	if type(list) ~= "table" then
		local stacking: any = Luck.stacking
		list = if type(stacking) == "table" then stacking.order else nil
	end
	if type(list) ~= "table" then
		return
	end
	local rows = ui.luckRows
	for index, factor in list do
		local key = ROW_FOR_FACTOR[tostring(factor)]
		local row = if key then rows[key] else nil
		if row then
			row.frame.LayoutOrder = index * 10
			if key == "streak" then
				rows.additive.frame.LayoutOrder = index * 10 - 5
			end
		end
	end
	rows.capped.frame.LayoutOrder = 1000
end

local function remainingText(expiresAt: any): string?
	local at = tonumber(expiresAt)
	if at == nil then
		return nil
	end
	return Gui.formatSeconds(math.max(at - Workspace:GetServerTimeNow(), 0))
end

--- Glück-Aufschlüsselung anzeigen (Felder siehe docs/systeme/Draw.md).
function PortalWindow.setLuck(b: any)
	if ui.luckTotal == nil then
		return
	end
	if type(b) ~= "table" then
		ui.luckTotal.Text = "…"
		return
	end
	ui.luckTotal.Text = tostring(b.totalText or Luck.formatLuck(b.total or 1))
	setRow("base", "Basis", Luck.formatLuck(b.base or 1))
	-- Siege: Deckel der aktuellen Rebirth-Stufe (earnedCap); der Server meldet capReached (Rebirth, 07.12.2026)
	-- mega fast-paced 08.12.2026: erspieltes Glück aus Siegen UND Zügen (b.wins = beides, luckWins/luckDraws = Zahl).
	-- Zweizeilig: "Siege und Züge" und klein darunter die Zahlen bzw. "Maximum".
	local winCount = tonumber(b.luckWins) or 0
	local drawCount = tonumber(b.luckDraws) or 0
	local winsDetail = `{Luck.formatInteger(winCount)} {if winCount == 1 then "Sieg" else "Siege"} · {Luck.formatInteger(drawCount)} {if drawCount == 1 then "Zug" else "Züge"}`
	local capReached = if b.capReached ~= nil then b.capReached == true else (b.wins or 0) >= (b.earnedCap or math.huge)
	if b.maxLuckActive == true then
		winsDetail = "voll (Max-Glück)" -- Shop-Ausbau 08.12.2026: Max-Glück zählt die Siege als voll
	elseif capReached then
		winsDetail = "Maximum erreicht"
	end
	local winsName = `Siege und Züge<br/><font size="12" color="{hex(C.muted)}">{winsDetail}</font>`
	setRow("wins", winsName, "+" .. Luck.formatLuck(b.wins or 0), if (b.wins or 0) > 0 then C.good else C.muted)
	-- Welle A 08.12.2026: Pets geben nur noch Münzen, kein Glück -> Zeile immer ausgeblendet (Schlüssel bleibt für alte Server).
	setRow("companions", nil)
	-- Rebirth-Faktor: nur ab 1 Rebirth. Shop-Ausbau 08.12.2026: Faktor im Produkt (multipliziert das Grundglück)
	if (tonumber(b.rebirths) or 0) > 0 then
		local factorText = if type(b.rebirthText) == "string" and b.rebirthText ~= ""
			then b.rebirthText
			else Luck.formatMultiplier(tonumber(b.rebirth) or 1)
		setRow(
			"rebirth",
			`Rebirth-Faktor<br/><font size="12" color="{hex(C.muted)}">multipliziert dein Glück</font>`,
			factorText,
			C.good
		)
	else
		setRow("rebirth", nil)
	end
	setRow("additive", "Zusammen", Luck.formatLuck(b.additive or 1))
	local streakCount = b.streakCount or 0
	setRow(
		"streak",
		`Serie: {streakCount} {if streakCount == 1 then "Sieg" else "Siege"} in Folge`,
		Luck.formatMultiplier(b.streak or 1),
		if (b.streak or 1) > 1 then C.good else C.muted
	)
	-- Shop-Ausbau 08.12.2026: Glück-Pass 2×/3× (gamepassKey, der höchste zählt). Der Gratis-Boost "2× Glück" ist
	-- seit der Designer-Vorgabe "multiplikativ" eine eigene Zeile (playtimeBoost) und stapelt mit dem Pass.
	local gamepassFactor = tonumber(b.gamepass) or 1
	local passActive = gamepassFactor > 1
	local passDef = if type(b.gamepassKey) == "string" then Monetization.gamepassByKey[b.gamepassKey] else nil
	local passName = if passDef then `{passDef.displayName} (Gamepass)` else "Glück-Pass (Gamepass)"
	setRow(
		"gamepass",
		passName,
		if passActive then Luck.formatMultiplier(gamepassFactor) else "–",
		if passActive then C.good else C.muted
	)
	local playtimeFactor = tonumber(b.playtimeBoost) or (if b.luckBoostActive == true then 2 else 1)
	if b.luckBoostActive == true and playtimeFactor > 1 then
		local left = remainingText(b.luckBoostExpiresAt)
		local label = if type(Monetization.texts) == "table" and Monetization.texts.luckBoostLabel then Monetization.texts.luckBoostLabel else "2× Glück gratis"
		setRow("playtimeBoost", if left then `{label} ({left})` else label, Luck.formatMultiplier(playtimeFactor), C.good)
	else
		setRow("playtimeBoost", nil)
	end
	if b.potionActive then
		local remaining = (b.potionExpiresAt or 0) - Workspace:GetServerTimeNow()
		setRow("potion", `Glückstrank ({Gui.formatSeconds(math.max(remaining, 0))})`, Luck.formatMultiplier(b.potion or 2), C.good)
	else
		setRow("potion", "Glückstrank", "–", C.muted)
	end
	-- Shop-Ausbau 08.12.2026: Max-Glück (Siege zählen voll, dazu ×2)
	if b.maxLuckActive == true then
		local left = remainingText(b.maxLuckExpiresAt)
		local label = if type(Monetization.texts) == "table" and Monetization.texts.maxLuckLabel then Monetization.texts.maxLuckLabel else "Max-Glück"
		setRow("maxLuck", if left then `{label} ({left})` else label, Luck.formatMultiplier(tonumber(b.maxLuck) or 2), C.good)
	else
		setRow("maxLuck", nil)
	end
	-- Shop-Ausbau 08.12.2026: Server-Glück bzw. "Nach dem Einschlag" (gilt für alle im Server)
	local serverFactor = tonumber(b.server) or 1
	if serverFactor > 1 then
		local texts: any = if type(Monetization.texts) == "table" then Monetization.texts else {}
		local label = if b.serverSource == "afterglow"
			then (texts.afterglowLabel or "Nach dem Einschlag")
			else (texts.serverLuckLabel or "Server-Glück")
		local left = remainingText(b.serverExpiresAt)
		setRow("server", if left then `{label} ({left})` else label, Luck.formatMultiplier(serverFactor), C.good)
	else
		setRow("server", nil)
	end
	if (b.event or 1) ~= 1 then
		setRow("event", "Event", Luck.formatMultiplier(b.event), C.good)
	else
		setRow("event", nil)
	end
	-- Shop-Ausbau 08.12.2026: Deckel für alle gekauften Faktoren zusammen (Luck.stacking.maxBoostProduct)
	if b.boostCapped == true then
		local stacking: any = Luck.stacking
		local maxProduct = if type(stacking) == "table" then tonumber(stacking.maxBoostProduct) else nil
		setRow("capped", "Boost-Deckel erreicht", if maxProduct then `max. {Luck.formatMultiplier(maxProduct)}` else "", C.accent)
	else
		setRow("capped", nil)
	end
	applyRowOrder(b.order)
	if b.nextStreakWins and b.nextStreakMultiplier then
		local missing = math.max(b.nextStreakWins - streakCount, 0)
		ui.streakHint.Text = `Noch {missing} {if missing == 1 then "Sieg" else "Siege"} in Folge bis {Luck.formatMultiplier(b.nextStreakMultiplier)}. Eine Niederlage setzt die Serie zurück.`
	else
		ui.streakHint.Text = "Höchste Serien-Stufe erreicht!"
	end
end

--- Sperre des Portals (Welten-System). info = { locked, long, hint } oder nil (= offen).
function PortalWindow.setLock(info: any)
	if ui.lock == nil then
		return
	end
	local locked = type(info) == "table" and info.locked == true
	ui.lock.Visible = locked
	if locked then
		ui.lockText.Text = tostring(info.long or "")
		ui.lockHint.Text = tostring(info.hint or "")
	end
end

--- Fenster mit oder ohne Etappen-Leiste (mega fast-paced 08.12.2026): Glück-Feld, rechte Spalte und Sperre rücken um
--- die Leiste nach unten, das Fenster wird so viel höher.
local function applyLayout(withStages: boolean)
	local offset = if withStages then STAGE_BAR_HEIGHT + STAGE_BAR_GAP else 0
	ui.stageBar.Visible = withStages
	if ui.layoutOffset == offset then
		return
	end
	ui.layoutOffset = offset
	ui.main.Size = UDim2.fromOffset(SIZE.X, SIZE.Y + offset)
	ui.luckPanel.Position = UDim2.fromOffset(16, 76 + offset)
	ui.right.Position = UDim2.fromOffset(332, 76 + offset)
	ui.lock.Position = UDim2.fromOffset(332, ui.lockTop + offset)
	ui.rescale()
end

--[[
	Etappen-Reiter (mega fast-paced 08.12.2026). info = ctrl.getStageInfo(portalId):
	{ title, bonusText?, stages = { { id, name, roman, stage, locked, lockedText?, selected, autoHere } } }
	oder nil (Portal ohne Etappen: Leiste weg).
]]
function PortalWindow.setStages(info: any)
	if ui.stageBar == nil then
		return
	end
	local stages = if type(info) == "table" and type(info.stages) == "table" then info.stages else nil
	applyLayout(stages ~= nil and #stages > 0)
	table.clear(stageIds)
	if stages == nil then
		return
	end
	ui.stageCaption.Text = tostring(info.title or "Etappe")
	local color = Settings.portalColors[portalId or ""] or C.accent
	for index, tab in ui.stageTabs do
		local stage = stages[index]
		tab.button.Visible = stage ~= nil
		if stage ~= nil then
			stageIds[index] = tostring(stage.id)
			local locked = stage.locked == true
			local selected = stage.selected == true and not locked
			-- UI-Stil-Runde 08.12.2026: Reiter zeigt die Etappe gross als Zahl ("II"); die Welt steht im Titel
			tab.name.Text = tostring(stage.roman or stage.name or stage.id)
			if locked then
				tab.sub.Text = "🔒 " .. tostring(stage.lockedText or "Gesperrt")
				tab.sub.TextColor3 = C.disabledText
			elseif stage.autoHere == true then
				tab.sub.Text = "🔁 Auto Open"
				tab.sub.TextColor3 = C.luck
			else
				tab.sub.Text = if selected then "✔ Gewählt" else "Offen"
				tab.sub.TextColor3 = if selected then C.text else C.luck
			end
			tab.name.TextColor3 = if locked then C.disabledText else C.text
			-- gewählt: Portal-Farbe und gelber Rand; gesperrt: grau; offen: blau
			tab.button.BackgroundColor3 = if selected then color elseif locked then C.locked else C.panelLight
			tab.button.AutoButtonColor = not locked and not selected
			tab.stroke.Color = if selected then C.accent else tab.color
			tab.stroke.Thickness = if selected then tab.thickness + 1.5 else tab.thickness
		end
	end
	ui.stageBonus.Text = tostring(info.bonusText or "")
end

--- Klick auf Reiter `index` (1..3): Etappe wählen lassen (ctrl prüft Sperre und gibt den Hinweis).
function PortalWindow.onStageClicked(index: number)
	local id = stageIds[index]
	if id ~= nil then
		ctrl.selectStage(id)
	end
end

--- Kurzfassung der Chancen (Draw.GetOdds).
function PortalWindow.setOdds(odds: any)
	if ui.oddsRows == nil then
		return
	end
	-- mega fast-paced 08.12.2026: Etappe im Titel ("Chancen pro Karte · Jura II (mit deinem Glück)")
	if ui.oddsTitle then
		local stageName = if type(odds) == "table" and type(odds.stageName) == "string" then odds.stageName else nil
		-- UI-Stil-Runde 08.12.2026: kurz ("🎲 Chancen · Jura II"); die Werte enthalten dein Glück schon
		ui.oddsTitle.Text = if stageName then `🎲 Chancen · {stageName}` else "🎲 Chancen pro Karte"
	end
	local byId: { [string]: any } = {}
	if type(odds) == "table" and type(odds.rarities) == "table" then
		for _, rarity in odds.rarities do
			byId[rarity.id] = rarity
		end
	end
	for id, row in ui.oddsRows do
		local rarity = byId[id]
		if rarity and type(rarity.current) == "table" then
			row.value.Text = tostring(rarity.current.text or "…")
			row.percent.Text = tostring(rarity.current.percent or "")
		else
			row.value.Text = "…"
			row.percent.Text = ""
		end
	end
end

function PortalWindow.setPortal(id: string)
	portalId = id
	local portal = Config.Portals.get(id)
	local color = Settings.portalColors[id] or C.panelLight
	ui.title.Text = if portal then portal.displayName else id
	ui.era.Text = if portal then `{portal.eraName} · {portal.eraText}` else ""
	-- UI-Stil-Runde 08.12.2026: Titel-Band in Portal-Farbe (oben heller, unten dunkler); Fensterrand bleibt dunkel
	local light = Gui.lighten(color, 0.12)
	local dark = Gui.darken(color, 0.3)
	ui.headGradient.Color = ColorSequence.new(light, dark)
	ui.headFillGradient.Color = ColorSequence.new(light:Lerp(dark, 0.5), dark)
	ui.mainStroke.Color = C.outline
	PortalWindow.setOdds(nil)
end

--- Gamepass-Anzeige aus dem Zustand des Controllers.
function PortalWindow.setPasses(state: any)
	if ui.chips == nil then
		return
	end
	local function price(key: string): string
		local def = Monetization.gamepassByKey[key]
		return if def then `{Luck.formatInteger(def.priceRobux)} Robux` else ""
	end
	-- UI-Stil-Runde 08.12.2026: nicht gekauft = lila Kauf-Knopf mit Preis; an = grün; aus = blau. Rand immer dunkel.
	local function locked(chip: any, key: string)
		chip.state.Text = `🛒 {price(key)}`
		chip.state.TextColor3 = C.currency
		chip.stroke.Color = C.outline
		chip.button.BackgroundColor3 = C.purple
	end
	local function active(chip: any, text: string, on: boolean)
		chip.state.Text = text
		chip.state.TextColor3 = C.text
		chip.stroke.Color = C.outline
		chip.button.BackgroundColor3 = if on then C.good else C.panelLight
	end

	local triple = ui.chips.TripleOpen
	if state.hasTripleOpen then
		active(triple, `✔ {state.cardsPerDraw or 3} Karten pro Zug`, true)
	else
		locked(triple, "TripleOpen")
	end

	local fast = ui.chips.FastOpen
	if state.hasFastOpen then
		active(fast, `1 Zug pro {Gui.formatSeconds(state.cooldownSeconds or 1)} · Schnell-Show: {if ctrl.isFastMode() then "AN" else "AUS"}`, ctrl.isFastMode())
	else
		locked(fast, "FastOpen")
	end

	local auto = ui.chips.AutoOpen
	if state.hasAutoOpen then
		local text: string
		local on = state.autoOpen == true
		if state.autoPending then
			text = "…"
		elseif on and state.autoHere == true then
			-- mega fast-paced 08.12.2026: autoPortal ist eine Etappen-ID; ctrl vergleicht mit der gewählten Etappe
			text = "AN – tippen zum Stoppen"
		elseif on then
			local where = if type(state.autoName) == "string" and state.autoName ~= "" then state.autoName else "anderen Portal"
			text = `Läuft: {where} – hierher wechseln`
		else
			text = "AUS – tippen zum Starten"
		end
		active(auto, text, on)
	else
		locked(auto, "AutoOpen")
	end
end

function PortalWindow.setInventory(free: number?, slots: number?, cardsPerDraw: number?)
	if ui.inventoryLabel == nil then
		return
	end
	if free == nil then
		ui.inventoryLabel.Text = "🎒 …"
		ui.inventoryLabel.TextColor3 = C.muted
		ui.sellButton.Visible = false
		ui.slotsButton.Visible = false
		return
	end
	local per = cardsPerDraw or 1
	local slotsText = if slots then ` von {Luck.formatInteger(slots)}` else ""
	if free <= 0 then
		ui.inventoryLabel.Text = "🎒 Inventar voll!"
		ui.inventoryLabel.TextColor3 = C.bad
	elseif free < per then
		ui.inventoryLabel.Text = `🎒 Fast voll: {free} {if free == 1 then "Platz" else "Plätze"} frei`
		ui.inventoryLabel.TextColor3 = C.warning
	else
		ui.inventoryLabel.Text = `🎒 {Luck.formatInteger(free)} frei{slotsText}`
		ui.inventoryLabel.TextColor3 = C.text
	end
	local warn = free < math.max(per, 5)
	ui.sellButton.Visible = warn
	ui.slotsButton.Visible = warn
end

--- Karten in die Liste "Letzte Züge" (neueste links).
function PortalWindow.addFeed(cards: { any })
	for _, card in cards do
		table.insert(feed, 1, card)
	end
	while #feed > Settings.feedSize do
		table.remove(feed)
	end
	if ui.feedRow == nil then
		return
	end
	for _, child in ui.feedRow:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for index, card in feed do
		local color = if typeof(card.color) == "Color3" then card.color else C.muted
		-- UI-Stil-Runde 08.12.2026: Kachel in Seltenheits-Farbe, dunkler Rand, Name weiss mit Rand
		local tile: Frame = Gui.new("Frame", {
			LayoutOrder = index,
			Size = UDim2.new(1 / Settings.feedSize, -5, 1, 0),
			BackgroundColor3 = Gui.darken(color, 0.25),
			BorderSizePixel = 0,
			Parent = ui.feedRow,
		})
		Gui.corner(tile, Settings.corner.s)
		Gui.stroke(tile, C.outline, 2, 0)
		Gui.gradient(tile, Gui.buttonGradient(), 90)
		local label = Gui.label({
			Position = UDim2.fromOffset(3, 2),
			Size = UDim2.new(1, -6, 1, -4),
			Text = tostring(card.name or card.dinoId or "?"),
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			Font = Settings.fontTitle,
			Parent = tile,
		})
		Gui.textSize(label, 13, 6)
		Gui.outline(label, 1.2)
		local variant = card.variant
		if type(variant) == "string" and variant ~= "None" then
			local def = Config.Variants.get(variant)
			local stripe: Frame = Gui.new("Frame", {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.new(1, 0, 0, 5),
				BackgroundColor3 = if def then def.color else Color3.new(1, 1, 1),
				BorderSizePixel = 0,
				Parent = tile,
			})
			if variant == "Rainbow" then
				Gui.gradient(stripe, Gui.rainbowSequence(), 0)
			end
		end
	end
end

--- Icon vor dem Text des Ziehen-Knopfs (UI-Stil-Runde 08.12.2026; Texte kommen aus ctrl.getDrawButtonState).
local DRAW_ICONS: { [string]: string } = {
	["ZIEHEN"] = "🎲",
	["GESPERRT"] = "🔒",
	["AUTO OPEN LÄUFT"] = "🔁",
}

--- Jede Frame (solange offen): Ziehen-Knopf und Trank-Restzeit.
local potionTimer = 0
function PortalWindow.update(dt: number)
	if portalId == nil or ui.drawButton == nil then
		return
	end
	local state = ctrl.getDrawButtonState(portalId)
	if type(state) == "table" then
		-- UI-Stil-Runde 08.12.2026: Icon vor dem Text ("🎲 ZIEHEN"), weisse Schrift mit Rand auf Gelb bzw. Grau
		local label = tostring(state.label or "ZIEHEN")
		local icon = DRAW_ICONS[label]
		ui.drawLabel.Text = if icon then `{icon} {label}` else label
		ui.drawSub.Text = state.sub or ""
		ui.drawButton.BackgroundColor3 = if state.enabled then C.button else C.locked
		ui.drawButton.AutoButtonColor = state.enabled == true
		ui.drawLabel.TextColor3 = if state.enabled then C.text else C.disabledText
		ui.drawSub.TextColor3 = if state.enabled then C.text else C.disabledText
		ui.drawFill.Size = UDim2.fromScale(math.clamp(1 - (state.progress or 1), 0, 1), 1)
	end
	potionTimer += dt
	if potionTimer >= 1 then
		potionTimer = 0
		local luck = ctrl.getLuck()
		-- Shop-Ausbau 08.12.2026: auch Max-Glück, Server-Glück und Gratis-Boost haben eine Restzeit
		if
			type(luck) == "table"
			and (luck.potionActive or luck.maxLuckActive or luck.luckBoostActive or (tonumber(luck.server) or 1) > 1)
		then
			PortalWindow.setLuck(luck)
		end
	end
end

--- Klick auf einen Gamepass-Chip.
function PortalWindow.onPassClicked(key: string)
	local state = ctrl.getState()
	if key == "TripleOpen" then
		if not state.hasTripleOpen then
			ctrl.purchase(key)
		end
	elseif key == "FastOpen" then
		if state.hasFastOpen then
			ctrl.setFastMode(not ctrl.isFastMode())
		else
			ctrl.purchase(key)
		end
	elseif key == "AutoOpen" then
		if state.hasAutoOpen then
			-- mega fast-paced 08.12.2026: läuft es an der gewählten Etappe? (ctrl schickt die Etappen-ID)
			local running = state.autoOpen == true and state.autoHere == true
			ctrl.setAutoOpen(not running, portalId)
		else
			ctrl.purchase(key)
		end
	end
end

---------------------------------------------------------------------------
-- Öffentlich
---------------------------------------------------------------------------

function PortalWindow.init(screenParent: Instance, controller: any)
	ctrl = controller
	build(screenParent)
end

function PortalWindow.show(on: boolean)
	if ui.screen then
		local wasOpen = ui.screen.Enabled
		ui.screen.Enabled = on
		-- UI-Stil-Runde 08.12.2026: Pop-in beim Öffnen über den vorhandenen UIScale (rescale-Wert als Ziel).
		-- STUDIO-TEST: Pop-in ruckelfrei; danach stimmt die Grösse (rescale bei Bildschirm-Änderung überschreibt).
		if on and not wasOpen and ui.scale and ui.rescale then
			ui.rescale()
			local target = ui.scale.Scale
			ui.scale.Scale = target * 0.82
			Gui.tween(ui.scale, 0.28, { Scale = target }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		end
	end
	if not on then
		OddsPanel.hide()
	end
end

function PortalWindow.getDrawButton(): TextButton?
	return ui.drawButton
end

function PortalWindow.getPortal(): string?
	return portalId
end

function PortalWindow.getScreen(): ScreenGui?
	return ui.screen
end

return PortalWindow
