--!strict
--[[
	UI/Theme.luau – gemeinsames Aussehen aller Menüs (Agent 28).

	Farben (Seltenheit aus Config.Rarities, Variante aus Config.Variants), Schrift, Abstände, Ecken, Grössen.
	Alle Zahlen sind "virtuelle Pixel": Kit skaliert das ganze Menü mit einem UIScale (Handy grösser als PC),
	damit Knöpfe auf dem Handy gross genug für den Daumen sind.

	    local Theme = require(script.Parent.Parent.UI.Theme)     -- Pfad je nach Ort
	    label.TextColor3 = Theme.colors.text
	    stroke.Color = Theme.rarityColor("Epic")
	    frame.BackgroundColor3 = Theme.variantColor("Gold")

	Nur lesen, nicht ändern (ausser Agent 28). Neue Farben bitte hier ergänzen, nicht in den Fenstern.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Rarities = require(ConfigFolder:WaitForChild("Rarities") :: ModuleScript)
local Variants = require(ConfigFolder:WaitForChild("Variants") :: ModuleScript)

local Theme = {}

---------------------------------------------------------------------------
-- Grundfarben (dunkles Blau, orange Akzent)
---------------------------------------------------------------------------
Theme.colors = {
	-- Flächen
	overlay = Color3.fromRGB(6, 9, 16), -- Abdunkelung hinter Fenstern (mit Transparenz benutzen)
	window = Color3.fromRGB(22, 28, 41),
	header = Color3.fromRGB(32, 41, 60),
	panel = Color3.fromRGB(32, 40, 58),
	panelDark = Color3.fromRGB(24, 30, 44),
	panelLight = Color3.fromRGB(46, 58, 82),
	stroke = Color3.fromRGB(70, 86, 116),
	-- Schrift
	text = Color3.fromRGB(240, 244, 250),
	textDim = Color3.fromRGB(160, 174, 198),
	textDark = Color3.fromRGB(18, 22, 32),
	-- Knöpfe und Zustände
	accent = Color3.fromRGB(255, 160, 40),
	accentDark = Color3.fromRGB(214, 120, 16),
	secondary = Color3.fromRGB(58, 72, 102),
	success = Color3.fromRGB(64, 184, 108),
	danger = Color3.fromRGB(214, 68, 68),
	warning = Color3.fromRGB(240, 192, 60),
	info = Color3.fromRGB(70, 140, 240),
	disabled = Color3.fromRGB(64, 70, 84),
	disabledText = Color3.fromRGB(120, 128, 146),
	-- Dino-Silhouette (nicht gefundene Einträge) und leere Plätze
	silhouette = Color3.fromRGB(10, 12, 18),
	silhouetteBg = Color3.fromRGB(58, 68, 92),
	slotEmpty = Color3.fromRGB(38, 48, 70),
	-- Währung und Glück
	currency = Color3.fromRGB(255, 214, 110),
	luck = Color3.fromRGB(110, 230, 140),
	-- Stats
	statHp = Color3.fromRGB(96, 214, 120),
	statAttack = Color3.fromRGB(240, 100, 90),
	statDefense = Color3.fromRGB(100, 160, 250),
	statSpeed = Color3.fromRGB(250, 214, 90),
	statSpecial = Color3.fromRGB(200, 130, 250),
}

---------------------------------------------------------------------------
-- Schrift
---------------------------------------------------------------------------
Theme.font = {
	regular = Enum.Font.GothamMedium,
	bold = Enum.Font.GothamBold,
	black = Enum.Font.GothamBlack,
	light = Enum.Font.Gotham,
}

Theme.textSize = {
	tiny = 11,
	small = 13,
	body = 16,
	large = 19,
	header = 22,
	title = 26,
	huge = 38,
}

---------------------------------------------------------------------------
-- Abstände, Ecken, Grössen (virtuelle Pixel)
---------------------------------------------------------------------------
Theme.spacing = { xs = 4, s = 8, m = 12, l = 16, xl = 24 }
Theme.corner = { s = 6, m = 10, l = 16, round = 999 }

Theme.sizes = {
	headerHeight = 52,
	buttonHeight = 44, -- Daumen: mindestens 44
	buttonHeightSmall = 36,
	closeButton = 44,
	rowHeight = 48,
	tabHeight = 40,
	windowMaxWidth = 1040,
	windowMaxHeight = 660,
	-- Dino-Karte (Breite, Höhe)
	cardWidth = 124,
	cardHeight = 158,
	cardWidthSmall = 92,
	cardHeightSmall = 118,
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

--- Animationszeiten (Sekunden).
Theme.anim = {
	fast = 0.12,
	normal = 0.2,
	slow = 0.35,
}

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
	return Theme.colors.panelDark:Lerp(base, amount or 0.28)
end

--- Dicke des Kartenrahmens: seltener = dicker.
function Theme.rarityStroke(id: string?): number
	local order = Theme.rarityOrder(id)
	if order >= 6 then
		return 3.5
	elseif order >= 4 then
		return 3
	end
	return 2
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
		return Color3.fromRGB(170, 140, 220)
	elseif id == "Galaxy" then
		return Color3.fromRGB(160, 130, 255)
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

--- Farbe je Toast-/Hinweisart: "info", "success", "error", "warning".
function Theme.kindColor(kind: string?): Color3
	if kind == "success" then
		return Theme.colors.success
	elseif kind == "error" or kind == "danger" then
		return Theme.colors.danger
	elseif kind == "warning" then
		return Theme.colors.warning
	end
	return Theme.colors.info
end

return Theme
