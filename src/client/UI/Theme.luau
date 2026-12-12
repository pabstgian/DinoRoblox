--!strict
--[[
	UI/Theme.luau – gemeinsames Aussehen aller Menüs (Agent 28, UI-Stil-Runde 08.12.2026: Roblox-Stil).

	Stil: kräftige Farben, dicke dunkle Ränder, leichter Farbverlauf, runde Ecken, fette verspielte Schrift
	(FredokaOne für Titel und grosse Zahlen, GothamBold für Text), Texte mit dunklem Rand.
	Farben (Seltenheit aus Config.Rarities, Variante aus Config.Variants), Schrift, Abstände, Ecken, Grössen.
	Alle Zahlen sind "virtuelle Pixel": Kit skaliert das ganze Menü mit einem UIScale (Handy grösser als PC),
	damit Knöpfe auf dem Handy gross genug für den Daumen sind.

	    local Theme = require(script.Parent.Parent.UI.Theme)     -- Pfad je nach Ort
	    label.TextColor3 = Theme.colors.text
	    stroke.Color = Theme.rarityColor("Epic")
	    frame.BackgroundColor3 = Theme.variantColor("Gold")

	Nur lesen, nicht ändern (ausser Agent 28 / UI-Stil). Neue Farben bitte hier ergänzen, nicht in den Fenstern.
	Stil-Regeln: docs/systeme/Menus.md Abschnitt 2a.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Rarities = require(ConfigFolder:WaitForChild("Rarities") :: ModuleScript)
local Variants = require(ConfigFolder:WaitForChild("Variants") :: ModuleScript)
local UiIcons = require(ConfigFolder:WaitForChild("UiIcons") :: ModuleScript)

local Theme = {}

---------------------------------------------------------------------------
-- Grundfarben (neuer Look 10.12.2026 wie UIStyle/Theme: Schiefer-Tafeln, blaue Kopfleiste, fast schwarzer Rand)
---------------------------------------------------------------------------
Theme.colors = {
	-- Flächen
	overlay = Color3.fromRGB(7, 8, 12), -- 11.12.2026 neutraler Schiefer (wie UIStyle/Theme) -- Abdunkelung hinter Fenstern (mit Transparenz benutzen)
	window = Color3.fromRGB(216, 245, 232), -- 12.12.2026 Mint (Bild 03, Wunsch des Nutzers) (davor 99, 109, 148; ursprünglich 44, 49, 66) -- Fensterfläche (oben, Verlauf nach windowDark)
	windowDark = Color3.fromRGB(181, 230, 207), -- davor 74, 82, 116
	header = Color3.fromRGB(255, 210, 74), -- Titel-Band (Bernstein, Palette «Urwald & Bernstein»)
	headerDark = Color3.fromRGB(255, 148, 14),
	panel = Color3.fromRGB(198, 238, 219), -- davor 88, 97, 133
	panelDark = Color3.fromRGB(114, 184, 151), -- davor 48, 54, 77
	panelLight = Color3.fromRGB(94, 158, 128), -- davor 138, 148, 184
	stroke = Color3.fromRGB(94, 158, 128), -- davor 138, 148, 184; Rand von Feldern und Listen
	outline = Color3.fromRGB(13, 14, 18), -- dicker Rand von Knöpfen, Fenstern und Schrift
	-- Schrift
	text = Color3.fromRGB(255, 255, 255),
	textDim = Color3.fromRGB(198, 203, 218),
	textDark = Color3.fromRGB(13, 14, 18),
	-- Knöpfe und Zustände
	accent = Color3.fromRGB(255, 188, 30), -- Haupt-Knopf (gelb-orange)
	accentDark = Color3.fromRGB(232, 128, 14),
	secondary = Color3.fromRGB(124, 129, 146),
	success = Color3.fromRGB(70, 208, 84),
	danger = Color3.fromRGB(240, 62, 62),
	warning = Color3.fromRGB(255, 208, 40),
	info = Color3.fromRGB(40, 156, 255),
	purple = Color3.fromRGB(164, 88, 255),
	pink = Color3.fromRGB(255, 96, 196),
	disabled = Color3.fromRGB(124, 129, 146),
	disabledText = Color3.fromRGB(214, 217, 226),
	-- Dino-Silhouette (nicht gefundene Einträge) und leere Plätze
	silhouette = Color3.fromRGB(10, 12, 18),
	silhouetteBg = Color3.fromRGB(181, 230, 207), -- davor 104, 114, 152
	slotEmpty = Color3.fromRGB(114, 184, 151), -- davor 48, 54, 77
	-- Währung und Glück
	currency = Color3.fromRGB(255, 214, 72),
	luck = Color3.fromRGB(96, 240, 120),
	rebirth = Color3.fromRGB(190, 120, 255),
	hybrid = Color3.fromRGB(40, 210, 200),
	-- Kampf (eigene / gegnerische Seite) und Ranglisten-Plätze
	ally = Color3.fromRGB(50, 160, 255),
	enemy = Color3.fromRGB(255, 76, 64),
	gold = Color3.fromRGB(255, 200, 40),
	silver = Color3.fromRGB(200, 210, 225),
	bronze = Color3.fromRGB(215, 130, 70),
	-- Stats
	statHp = Color3.fromRGB(96, 226, 110),
	statAttack = Color3.fromRGB(255, 96, 86),
	statDefense = Color3.fromRGB(90, 170, 255),
	statSpeed = Color3.fromRGB(255, 220, 70),
	statSpecial = Color3.fromRGB(206, 130, 255),
}

---------------------------------------------------------------------------
-- Schrift: ein Font für Titel und grosse Zahlen (FredokaOne), einer für Text (Gotham, fett)
---------------------------------------------------------------------------
Theme.font = {
	regular = Enum.Font.GothamBold, -- normaler Text (fett, Roblox-Stil)
	bold = Enum.Font.GothamBold,
	black = Enum.Font.FredokaOne, -- Titel, Zahlen, Knopf-Beschriftung gross
	title = Enum.Font.FredokaOne,
	number = Enum.Font.FredokaOne,
	light = Enum.Font.GothamMedium, -- lange Erklärungen (selten)
}

Theme.textSize = {
	tiny = 12,
	small = 14,
	body = 17,
	large = 21,
	header = 24,
	title = 30,
	huge = 42,
}

--- Text-Rand (UIStroke "Contextual" auf Text): ab dieser Schriftgrösse, Dicke je Grösse.
Theme.textStroke = {
	minSize = 15, -- kleinere Schrift ohne Rand (wird sonst matschig)
	color = Color3.fromRGB(13, 14, 18),
	transparency = 0,
	--- Dicke = clamp(TextSize * factor, min, max)
	factor = 0.09,
	min = 1.5,
	max = 3.5,
}

---------------------------------------------------------------------------
-- Abstände, Ecken, Grössen (virtuelle Pixel)
---------------------------------------------------------------------------
Theme.spacing = { xs = 4, s = 8, m = 12, l = 16, xl = 24 }
Theme.corner = { s = 6, m = 6, l = 8, xl = 10, round = 999 } -- fast eckig wie die Referenz

--- Rand-Dicken (UIStroke Border).
Theme.strokeWidth = {
	thin = 2,
	button = 3,
	window = 4,
	card = 3,
}

Theme.sizes = {
	headerHeight = 58,
	buttonHeight = 48, -- Daumen: mindestens 44
	buttonHeightSmall = 40,
	closeButton = 50,
	rowHeight = 50,
	tabHeight = 44,
	windowMaxWidth = 1040,
	windowMaxHeight = 660,
	-- Dino-Karte (Breite, Höhe)
	cardWidth = 124,
	cardHeight = 158,
	cardWidthSmall = 92,
	cardHeightSmall = 118,
	-- HUD (Hud.luau, BoostHud.luau): runde Menü-Knöpfe links, Pillen oben
	hudSideButton = 64,
	hudPillHeight = 40,
}

--- ZIndex der Ebenen im Menü-ScreenGui (Kit). Höher = weiter vorn.
Theme.layers = {
	hud = 1,
	windows = 5,
	overlay = 10,
	toasts = 15,
	tooltip = 20,
}

--- DisplayOrder des Menü-ScreenGui. Regel für alle ScreenGuis in src/client: Menüs 10–19, Zieh-UI 20–29,
--- Kampf-UI 30–39 (DrawUIController/Settings, BattleUIController/Settings, LobbyController 12),
--- Meldungen (Toasts) 100 über allem (Theme.toastDisplayOrder).
Theme.displayOrder = 10

--- DisplayOrder des eigenen Toast-ScreenGui "DinoToasts" (Kit.toast). Liegt über allen anderen UIs, damit
--- Level-Up, Kauf-Ergebnis und Fossil-Meldung auch im Zieh-Fenster und im Kampf sichtbar sind (ABGLEICH V5).
Theme.toastDisplayOrder = 100

--- Animationszeiten (Sekunden) und Skalierungen für Hover/Drücken/Pop-in.
Theme.anim = {
	fast = 0.12,
	normal = 0.2,
	slow = 0.35,
	pop = 0.28, -- Fenster/Dialog springt auf (Back-Easing)
	popFrom = 0.6, -- Start-Grösse beim Aufspringen
	hoverScale = 1.07,
	pressScale = 0.93,
}

---------------------------------------------------------------------------
-- Farbverläufe (UIGradient multipliziert die Hintergrundfarbe: oben hell, unten dunkler)
---------------------------------------------------------------------------

--- Verlauf für Knöpfe: oben volle Farbe, unten etwas dunkler.
Theme.gradients = {
	button = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(240, 240, 240)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 190, 190)),
	}),
	panel = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(205, 205, 205)),
	}),
}

--- Zwei-Farben-Verlauf (oben -> unten) als ColorSequence.
function Theme.sequence(top: Color3, bottom: Color3): ColorSequence
	return ColorSequence.new(top, bottom)
end

---------------------------------------------------------------------------
-- Icons (Config/UiIcons: Asset-ID, sonst Emoji)
---------------------------------------------------------------------------

--- Icon nach Name ("shop", "inventory", ...). Rückgabe: (assetId oder nil, Emoji).
function Theme.icon(name: string): (string?, string)
	local asset = UiIcons.assetIds[name]
	local emoji = UiIcons.emoji[name] or "•"
	if asset ~= nil and asset ~= "" then
		return asset, emoji
	end
	return nil, emoji
end

--- Nur das Emoji (für Texte wie "🛒 Shop").
function Theme.emoji(name: string): string
	return UiIcons.emoji[name] or ""
end

---------------------------------------------------------------------------
-- Seltenheit und Variante
---------------------------------------------------------------------------

--- Farbe der Seltenheit (Config.Rarities). Unbekannt: grau.
function Theme.rarityColor(id: string?): Color3
	local def = if id then Rarities.byId[id] else nil
	if def then
		return def.color
	end
	return Theme.colors.textDim
end

--- Anzeigename der Seltenheit (Gewöhnlich, Ungewöhnlich, Selten, Episch, Legendär, Mythisch, Secret).
function Theme.rarityName(id: string?): string
	local def = if id then Rarities.byId[id] else nil
	if def then
		return def.displayName
	end
	return "?"
end

--- 1 (Gewöhnlich) bis 7 (Secret); unbekannt 0.
function Theme.rarityOrder(id: string?): number
	local def = if id then Rarities.byId[id] else nil
	if def then
		return def.order
	end
	return 0
end

--- Dunklere Version der Seltenheits-Farbe (Kartenhintergrund).
function Theme.rarityDark(id: string?, amount: number?): Color3
	local base = Theme.rarityColor(id)
	return Theme.colors.panelDark:Lerp(base, amount or 0.42)
end

--- Dicke des Kartenrahmens: seltener = dicker.
function Theme.rarityStroke(id: string?): number
	local order = Theme.rarityOrder(id)
	if order >= 6 then
		return 4.5
	elseif order >= 4 then
		return 3.5
	end
	return 3
end

--- true für Seltenheiten mit Glanz/Glow (Legendär und höher).
function Theme.rarityGlow(id: string?): boolean
	return Theme.rarityOrder(id) >= 5
end

--- Verlauf für Kartenflächen einer Seltenheit (oben hell, unten dunkel).
function Theme.rarityGradient(id: string?): ColorSequence
	local base = Theme.rarityColor(id)
	return ColorSequence.new(base:Lerp(Color3.new(1, 1, 1), 0.15), Theme.colors.panelDark:Lerp(base, 0.3))
end

--- true für Seltenheiten mit Regenbogen-Rahmen (Secret).
function Theme.isRainbowRarity(id: string?): boolean
	return id == "Secret"
end

--- Farbe der Variante (Config.Variants). "None": weiss.
function Theme.variantColor(id: string?): Color3
	local def = if id then Variants.byId[id] else nil
	if def then
		return def.color
	end
	return Color3.new(1, 1, 1)
end

--- Anzeigename der Variante ("Normal", "Gold", "Diamond", ...).
function Theme.variantName(id: string?): string
	local def = if id then Variants.byId[id] else nil
	if def then
		return def.displayName
	end
	return "Normal"
end

--- Varianten-Farbe ist für die Anzeige zu dunkel (Shadow): hellere Version für Schrift.
function Theme.variantTextColor(id: string?): Color3
	if id == "Shadow" then
		return Color3.fromRGB(190, 160, 240)
	elseif id == "Galaxy" then
		return Color3.fromRGB(180, 150, 255)
	end
	return Theme.variantColor(id)
end

--- true für Varianten mit Farbwechsel (Rainbow).
function Theme.isRainbowVariant(id: string?): boolean
	return id == "Rainbow"
end

--- Regenbogenfarbe für Zeit `t` in Sekunden (für Rahmen und Schrift von Secret und Rainbow).
function Theme.rainbowColor(t: number, offset: number?): Color3
	return Color3.fromHSV(((t * 0.25) + (offset or 0)) % 1, 0.7, 1)
end

--- Textfarbe einer Stat-Art: "hp", "attack", "defense", "speed", "special".
function Theme.statColor(stat: string): Color3
	if stat == "hp" then
		return Theme.colors.statHp
	elseif stat == "attack" then
		return Theme.colors.statAttack
	elseif stat == "defense" then
		return Theme.colors.statDefense
	elseif stat == "speed" then
		return Theme.colors.statSpeed
	end
	return Theme.colors.statSpecial
end

--- Deutsche Namen der Stats.
Theme.statNames = {
	hp = "HP",
	attack = "Angriff",
	defense = "Verteidigung",
	speed = "Tempo",
	special = "Spezial",
}

--- Farbe je Toast-/Hinweisart: "info", "success", "error", "warning", "champion" (Welle C 08.12.2026: Gold,
--- Wochen-Champion).
function Theme.kindColor(kind: string?): Color3
	if kind == "success" then
		return Theme.colors.success
	elseif kind == "champion" then
		return Theme.colors.currency
	elseif kind == "error" or kind == "danger" then
		return Theme.colors.danger
	elseif kind == "warning" then
		return Theme.colors.warning
	end
	return Theme.colors.info
end

--- Helligkeit einer Farbe 0..1 (für die Wahl Text-Rand ja/nein).
function Theme.luminance(color: Color3): number
	return 0.299 * color.R + 0.587 * color.G + 0.114 * color.B
end

return Theme
