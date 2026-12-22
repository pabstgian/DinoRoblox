--!strict
--[[
	UIStyle/Theme.luau – Stil-System «Sonniges Urzeittal» (Neubau Phase 1, 08.12.2026).
	Stil der Menüs: helle mintgrüne Flächen (19.12.2026, davor dunkles Blaugrau), leuchtende Kopfleisten mit feiner
	Noppenstruktur, helle Innenkanten und eine klare, dunkle Kontur.

	Die EINZIGE Quelle für Farben, Schriften, Konturen, Ecken, Abstände, Animationszeiten, Zahlen-Abkürzung und
	Geräte-Skalierung des neuen UI. Kein Fenster und kein Agent erfindet eigene Farben: fehlt ein Wert, hier
	ergänzen (und in docs/Stil-Guide.md eintragen). Kurzregeln: docs/Stil-Guide.md.

	    local Theme = require(Client.UIStyle.Theme)
	    frame.BackgroundColor3 = Theme.colors.panelTop
	    gradient.Color = Theme.sequence(Theme.buttons.confirm)       -- { top, bottom } -> ColorSequence
	    label.Text = Theme.abbreviate(1300)                           -- "1,3K"

	Alle Grössen sind "virtuelle Pixel": Kit legt einen UIScale über das ganze UI (Theme.computeScale), damit
	Knöpfe auf dem Handy daumengross und auf dem PC nicht riesig sind.

	Der Python-Nachbau tools/uiview/neu/theme.py liest diese Datei per Regex. Darum: Farben immer als
	`hex("#RRGGBB")`, Zahlen als einfache Literale, ein Wert pro Zeile.
	Lädt nichts (keine Config), damit es überall und sofort verfügbar ist.
]]

local Theme = {}

Theme.name = "Sunny Primeval Valley"

--- "#RRGGBB" -> Color3.
local function hex(value: string): Color3
	return Color3.fromHex(value)
end
Theme.hex = hex

export type Pair = { top: Color3, bottom: Color3 }

local function pair(top: string, bottom: string): Pair
	return { top = hex(top), bottom = hex(bottom) }
end

---------------------------------------------------------------------------
-- UI-Farben (Auftrag "Stil-System", Tabelle UI-Farben)
---------------------------------------------------------------------------
Theme.colors = {
	-- Tafel, eingesetzte Flächen und Konturen
	outline = hex("#0C0C18"),
	-- 19.12.2026 (Wunsch des Nutzers): wieder helles Mint wie am 12.12.; davor Dunkelblau #24283E / #131521
	panelTop = hex("#D8F5E8"),
	panelBottom = hex("#B5E6CF"),
	seasonTop = hex("#66203B"),
	seasonBottom = hex("#31192F"),
	field = hex("#72B897"), -- davor #17192B
	fieldStroke = hex("#5E9E80"), -- davor #505675
	-- Leere Schiene hinter Fortschritts-Balken (Füllung muss sich abheben)
	trackTop = hex("#2F6B50"),
	trackBottom = hex("#4B8C6E"),
	text = hex("#FFFFFF"),
	textDim = hex("#E6F3EC"), -- davor #C7D0EC
	textOnLight = hex("#101426"),
	dim = hex("#06140F"), -- davor #07091B
	-- Interaktions-Akzent (Map-Regel: Bernstein, auch für UI-Hinweise "hier passiert etwas")
	accent = hex("#FFC531"),
	-- Glanz und Lichter
	white = hex("#FFFFFF"),
	-- Abzeichen: roter Punkt mit Zahl
	badge = hex("#FF2D55"),
	-- Ausgerüstet / erledigt (grüner Haken)
	check = hex("#5BE05B"),
	-- Level-Abzeichen (Gold)
	level = hex("#FFC531"),
	-- Werte auf Karten: Schaden (Schwert) und Leben (Herz)
	damage = hex("#FF8A3D"),
	health = hex("#FF4D6D"),
	-- Glück (Kleeblatt) im HUD
	luck = hex("#7CF25A"),
	-- Währungen
	coins = hex("#FFD23F"),
	fossils = hex("#DDF3F7"),
	robux = hex("#FFFFFF"),
	-- Silhouette für noch unbekannte Dinos
	silhouette = hex("#0D0E12"),
}

---------------------------------------------------------------------------
-- Kopfleisten-Familien (je Menüart eine Farbe)
---------------------------------------------------------------------------
Theme.families = {
	collect = pair("#57D7FF", "#2573E7"),
	economy = pair("#52CFFF", "#255BDB"),
	social = pair("#BF89FF", "#7630E5"),
	progress = pair("#FF9160", "#ED2E48"),
	blue = pair("#52D4FF", "#2477EC"),
	purple = pair("#9F82FF", "#5341E2"),
	green = pair("#96ED51", "#2BA44C"),
	amber = pair("#FFE55A", "#FF901F"),
	yellow = pair("#FFE35E", "#FF9624"),
	season = pair("#FF963E", "#ED214C"),
	christmas = pair("#FF5A5F", "#B8141F"), -- Weihnachts-Shop (21.12.2026)
}

--- Welche Familie hat welches Menü (Phase 2 hält sich daran).
Theme.menuFamily = {
	Inventory = "yellow", -- blauer Rucksack braucht Kontrast
	Team = "social",
	Index = "blue",
	Fuser = "purple",
	Store = "economy",
	Playtime = "economy",
	Trade = "social",
	Rebirth = "collect",
	Traits = "purple",
	Battle = "progress",
	Settings = "progress",
}

---------------------------------------------------------------------------
-- Button-Farben (Bonbon-Knöpfe)
---------------------------------------------------------------------------
Theme.buttons = {
	confirm = pair("#C9FF4B", "#50CE1B"),
	deny = pair("#FF7760", "#F42839"),
	robux = pair("#D7FF35", "#7DDD0C"),
	info = pair("#5BDBFF", "#2681F3"),
	inactive = pair("#969EB4", "#535973"),
	amber = pair("#FFE758", "#FF901B"),
}

--- Bonbon-Aufbau: Lippe = untere Farbe mal lipFactor; Glanzstreifen oben.
Theme.candy = {
	lipHeight = 4,
	lipFactor = 0.65,
	glossTransparency = 0.76,
	shadowOffset = 3,
	shadowTransparency = 0.63,
	glossHeight = 0.44,
	glossInset = 2,
	iconGap = 6,
}

---------------------------------------------------------------------------
-- Seltenheiten (Karten, Rahmen, Tabs, Ansagen)
---------------------------------------------------------------------------
export type RarityStyle = {
	id: string,
	name: string,
	order: number,
	color: Color3,
	effect: string, -- "none" | "gloss" | "sweep" | "goldPulse" | "redSparks" | "rainbow"
}

local function rarity(id: string, name: string, order: number, color: string, effect: string): RarityStyle
	return { id = id, name = name, order = order, color = hex(color), effect = effect }
end

Theme.rarities = {
	Common = rarity("Common", "Common", 1, "#C4CAD3", "none"),
	Uncommon = rarity("Uncommon", "Uncommon", 2, "#5BE05B", "none"),
	Rare = rarity("Rare", "Rare", 3, "#3FA9FF", "gloss"),
	Epic = rarity("Epic", "Epic", 4, "#B05CFF", "sweep"),
	Legendary = rarity("Legendary", "Legendary", 5, "#FFB020", "goldPulse"),
	Mythic = rarity("Mythic", "Mythic", 6, "#FF3D6E", "redSparks"),
	Secret = rarity("Secret", "Secret", 7, "#0F0F14", "rainbow"),
	Godly = rarity("Godly", "Godly", 8, "#FFE28C", "goldPulse"),
} :: { [string]: RarityStyle }

--- Reihenfolge von häufig nach selten.
Theme.rarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret", "Godly" }

--- Trait-Seltenheiten nutzen dieselben Farben (Common = Gewöhnlich, Rare = Selten, Epic = Episch,
--- Legendär = Legendär). Schlüssel = Trait-Seltenheit, Wert = Seltenheits-ID oben.
Theme.traitRarities = {
	Common = "Common",
	Rare = "Rare",
	Epic = "Epic",
	Legendary = "Legendary",
}

--- Kartenfläche: Seltenheitsfarbe Richtung Tafel gemischt (oben heller, unten dunkler), damit Name und
--- Seltenheits-Text (aufgehellt, siehe rarityTextLighten) darauf lesbar bleiben.
Theme.card = {
	base = hex("#131521"), -- dunkler Grund der Karten (unabhängig von der Tafelfarbe)
	bgTopMix = 0.25, -- Anteil Tafelfarbe oben
	bgBottomMix = 0.62, -- Anteil Tafelfarbe unten
	innerStroke = 2, -- heller Innenrand in Seltenheitsfarbe
	rarityTextLighten = 0.4, -- Seltenheits-Text auf der Karte: so weit Richtung Weiss (sonst zu wenig Kontrast)
	secretTop = hex("#2A2140"), -- Secret: fast schwarz mit violettem Schimmer
	secretBottom = hex("#0F0F14"),
	-- Effekt-Werte
	glossTransparency = 0.78, -- Selten: fester Glanz oben
	sweepEvery = 2.6, -- Episch: Sekunden zwischen zwei Glanz-Sweeps
	pulseTime = 1.1, -- Legendär/Mythisch: halbe Puls-Periode
	auraSize = 10, -- Aura ragt so weit über die Karte
	auraMin = 0.35, -- Aura-Transparenz (kräftig)
	auraMax = 0.8, -- Aura-Transparenz (schwach)
	sparks = 5, -- Mythisch: Funken pro Karte
	sparkTime = 1.4, -- Sekunden je Funken-Aufstieg
	rainbowSpeed = 0.25, -- Regenbogen-Umläufe pro Sekunde (Rand)
}

---------------------------------------------------------------------------
-- Varianten-Abzeichen (kleines Abzeichen in der Kartenecke + Tönung des Dino-Bildes, nie andere Kartenform)
---------------------------------------------------------------------------
export type VariantStyle = { id: string, name: string, color: Color3, tint: Color3, symbol: string }

local function variant(id: string, name: string, color: string, tint: string, symbol: string): VariantStyle
	return { id = id, name = name, color = hex(color), tint = hex(tint), symbol = symbol }
end

Theme.variants = {
	Gold = variant("Gold", "Gold", "#FFC531", "#FFE08A", "★"),
	Diamond = variant("Diamond", "Shiny", "#8FE9FF", "#C8F4FF", "◆"),
	Shadow = variant("Shadow", "Shadow", "#5B3E8A", "#8A7AA8", "☾"),
	Neon = variant("Neon", "Neon", "#2BFFB0", "#A8FFE0", "⚡"),
	Galaxy = variant("Galaxy", "Galaxy", "#7B4DFF", "#B8A4FF", "✦"),
	Rainbow = variant("Rainbow", "Rainbow", "#FF5CA8", "#FFFFFF", "❖"), -- Tönung läuft im Regenbogen
} :: { [string]: VariantStyle }

---------------------------------------------------------------------------
-- Schriften
---------------------------------------------------------------------------
Theme.fonts = {
	title = Enum.Font.FredokaOne, -- Titel, Knopf-Beschriftung (Referenz: runde, fette Schrift)
	text = Enum.Font.FredokaOne, -- Text
	number = Enum.Font.FredokaOne, -- Zahlen
}

Theme.textSize = {
	tiny = 12,
	small = 14,
	body = 17,
	button = 22,
	large = 24,
	title = 34,
	huge = 48,
}

--- Text-Kontur: Dicke je Schriftgrösse = clamp(size * factor, min, max). Immer colors.outline.
Theme.textStroke = {
	factor = 0.107,
	min = 1.35,
	max = 3.6,
}

---------------------------------------------------------------------------
-- Konturen, Ecken, Abstände
---------------------------------------------------------------------------
Theme.stroke = {
	panel = 4, -- Tafeln
	button = 2.25, -- Buttons
	card = 3, -- Karten, Slots
	field = 2, -- innere Kontur von Feldern (colors.fieldStroke)
	badge = 2, -- roter Punkt
}

Theme.corner = {
	panel = 16,
	header = 12,
	button = 9,
	card = 10,
	field = 10,
	badge = 999,
	round = 999,
}

Theme.spacing = {
	xs = 4,
	s = 8,
	m = 12,
	l = 16,
	xl = 24,
}

Theme.sizes = {
	headerHeight = 60, -- Kopfleiste der Tafel
	headerHeightCompact = 50,
	headerIcon = 84, -- grosses schräges Icon (ragt über den Rand)
	headerIconCompact = 64,
	headerIconTilt = -12, -- Grad
	headerIconOverhang = 18, -- so weit ragt das Icon links und oben hinaus
	closeButton = 44, -- roter X-Knopf (Referenz: eckig, innen rechts in der Kopfleiste)
	closeOverhang = -8, -- negativ = so weit innen (Referenz), positiv = ragt über die Ecke
	buttonHeight = 52, -- Daumen: mindestens 44
	buttonHeightSmall = 42,
	footerOverhang = 0.55, -- Fuss-Knöpfe hängen zu diesem Anteil unter der Tafel
	searchHeight = 40,
	searchHeightCompact = 34,
	tabHeight = 46,
	tabWidthVertical = 150,
	progressHeight = 26,
	badge = 24, -- roter Punkt
	cardWidth = 124,
	cardHeight = 152,
	cardWidthCompact = 104,
	cardHeightCompact = 128,
	cardGap = 10,
	slot = 96,
	hudSideButton = 66, -- Menü-Kacheln links (Referenz: eckige Kacheln 2 Spalten, Icon schräg)
	hudSideButtonCompact = 54,
	fightButtonWidth = 230,
	fightButtonHeight = 74,
}

--- Noppen-Muster der Tafeln, Knöpfe und Kacheln (Referenz: Raster kleiner Quadrate, hell und dunkel gemischt).
--- image: Kachel 256×256 mit 8×8 Noppen, Weiss/Schwarz mit Alpha (tools/uiassets/prep.py). tile = Kachelgrösse.
--- Blätter- und Wurzel-Ecken an Fenstern (Palette «Urwald & Bernstein», 10.12.2026). Bilder: tools/uiassets/decor.py
--- (Blätter aus dem Free Icon Pack, Ranken/Wurzeln im gleichen Stil gezeichnet). Liegen HINTER der Tafel, damit
--- nichts Bedienbares verdeckt wird; sichtbar ist der Teil ausserhalb der Kanten.
Theme.decor = {
	enabled = true,
	topLeft = "rbxassetid://107704587551140",
	topRight = "rbxassetid://139200977319964",
	bottomLeft = "rbxassetid://88747573787761",
	bottomRight = "rbxassetid://117123397900612",
	corner = 0.322, -- Lage der Fensterecke im Bild (Anteil)
	scale = 0.32, -- Bildgrösse = kürzere Fensterseite * scale ...
	minSize = 92, -- ... aber mindestens / höchstens so viele virtuelle Pixel
	maxSize = 175,
	transparency = 0,
}

Theme.studs = {
	enabled = false, -- Textur aufbewahren, Oberfläche vorerst glatt lassen.
	image = "rbxassetid://90947853841147",
	tile = 112, -- Kachel (8 Noppen) in virtuellen Pixeln, also 14 px je Noppe
	size = 14, -- Durchmesser einer Noppe (nur Ersatz ohne Bild)
	transparency = 0.91, -- Tafel-Körper: dezent
	headerTransparency = 0.43, -- Kopfleiste: deutlich
	buttonTransparency = 0.60, -- Knöpfe und HUD-Kacheln
	fallbackMax = 360, -- höchstens so viele Ersatz-Noppen pro Tafel
}

---------------------------------------------------------------------------
-- Bewegung und Gefühl
---------------------------------------------------------------------------
Theme.anim = {
	sweepTime = 0.45, -- Glanz-Sweep beim Drüberfahren (links -> rechts)
	sweepWidth = 0.2, -- Breite des Hauptstreifens (Anteil)
	sweepAngle = 20, -- Schräge in Grad
	sweepTransparency = 0.25, -- Hauptstreifen: 75 % Deckkraft in der Mitte
	sweepTrail = 0.6, -- schmaler zweiter Streifen davor (Transparenz in der Mitte; 1 = aus)
	hoverScale = 1.045, -- +4,5 % beim Drüberfahren (Pop mit Überschwingen)
	hoverTime = 0.12, -- Zurück beim Verlassen
	hoverPopTime = 0.22, -- Aufpoppen beim Drüberfahren (Back-Easing)
	iconHoverTilt = 10, -- Icon kippt beim Drüberfahren um so viele Grad ...
	iconHoverScale = 1.12, -- ... und wächst zusätzlich
	pressScale = 0.94, -- Drücken: 94 %
	pressTime = 0.07,
	releaseTime = 0.28, -- Loslassen: Federeffekt (Back-Easing)
	openFrom = 0.85, -- Menü öffnen: 85 % -> 100 % mit Überschwingen
	openTime = 0.32,
	closeTo = 0.9, -- Schliessen ist schneller als Öffnen
	closeTime = 0.16,
	dimTransparency = 0.59, -- Abdunkeln hinter offenem Menü
	blurSize = 21, -- Unschärfe der Welt hinter offenem Menü
	badgePop = 0.25,
}

---------------------------------------------------------------------------
-- Sound-Rollen -> Plätze in Config/Sounds (leer = still). SoundController wie heute.
---------------------------------------------------------------------------
Theme.sounds = {
	click = "click",
	open = "", -- 22.12.2026: Reserve "menuOpen" (leise Blase), falls der leise Mausklick nicht gefällt
	close = "",
	claim = "playtimeClaim",
	buy = "purchase",
	sell = "sell",
	error = "error",
}

---------------------------------------------------------------------------
-- DisplayOrder-Bänder (Regel für alle ScreenGuis, docs/SCHNITTSTELLEN.md)
---------------------------------------------------------------------------
Theme.displayOrder = {
	hud = 10, -- neues HUD (ersetzt in Phase 2 "DinoMenus" 10)
	menus = 16, -- offene Tafeln mit Abdunkeln (Band Menüs 10–19)
	dialogs = 19, -- "Bist du sicher?" über den Tafeln
	draw = 20, -- Band Ziehen 20–29
	drawTop = 23, -- über der Zieh-Show (22), unter der Chancen-Anzeige (24)
	battle = 30, -- Band Kampf 30–39
	announce = 40, -- Band Ansagen 40–49
	toasts = 100,
}

---------------------------------------------------------------------------
-- Geräte-Skalierung (Handy und PC)
---------------------------------------------------------------------------
Theme.device = {
	-- UIScale = Bildschirmhöhe (ohne Roblox-Leiste) / targetHeight, begrenzt
	pcTargetHeight = 760,
	pcMinScale = 0.75,
	pcMaxScale = 1.6,
	touchTargetHeight = 360,
	touchMinScale = 0.7,
	-- 15.12.2026 (Wunsch des Nutzers): iPad genau wie Handy. Vorher 1.3: auf dem iPad blieb die virtuelle Fläche
	-- viel grösser (alles wirkte klein). Jetzt gilt auch dort Bildschirmhöhe / 360, aber höchstens Breite /
	-- touchTargetWidth: das iPad (4:3) bleibt so mindestens so breit wie ein Handy quer und nichts überlappt.
	touchTargetWidth = 760,
	touchMaxScale = 3.2,
	-- virtuelle Grösse, unter der Fenster kompakt werden (Handy quer)
	compactWidth = 900,
	compactHeight = 470,
	-- Rand um Tafeln (virtuell)
	margin = 12,
	-- kleinstes Daumen-Ziel (virtuell, auf dem Handy etwa 44 echte Pixel)
	minTouchTarget = 46,
}

--- UIScale für eine Bildschirmgrösse (ScreenGui.AbsoluteSize). touch = Handy/Tablet ohne Tastatur.
function Theme.computeScale(screen: Vector2, touch: boolean): number
	local d = Theme.device
	if screen.Y < 1 then
		return 1
	end
	if touch then
		local s = math.min(screen.Y / d.touchTargetHeight, screen.X / d.touchTargetWidth)
		return math.clamp(s, d.touchMinScale, d.touchMaxScale)
	end
	return math.clamp(screen.Y / d.pcTargetHeight, d.pcMinScale, d.pcMaxScale)
end

--- true, wenn die virtuelle Grösse knapp ist (Handy quer).
function Theme.isCompact(viewport: Vector2): boolean
	return viewport.X < Theme.device.compactWidth or viewport.Y < Theme.device.compactHeight
end

---------------------------------------------------------------------------
-- Helfer
---------------------------------------------------------------------------

--- Zwei-Farben-Verlauf (oben -> unten bei UIGradient.Rotation = 90).
function Theme.sequence(p: Pair): ColorSequence
	return ColorSequence.new(p.top, p.bottom)
end

--- Farbe abdunkeln (factor < 1) oder aufhellen (factor > 1, Richtung Weiss).
function Theme.shade(color: Color3, factor: number): Color3
	if factor <= 1 then
		return Color3.new(color.R * factor, color.G * factor, color.B * factor)
	end
	return color:Lerp(Color3.new(1, 1, 1), math.clamp(factor - 1, 0, 1))
end

--- Lippe (dunkle Unterkante) eines Bonbon-Knopfes.
function Theme.lipColor(p: Pair): Color3
	return Theme.shade(p.bottom, Theme.candy.lipFactor)
end

--- Stil einer Seltenheit (unbekannt: Gewöhnlich).
function Theme.rarity(id: string?): RarityStyle
	return (if id then Theme.rarities[id] else nil) or Theme.rarities.Common
end

--- Farbe einer Seltenheit.
function Theme.rarityColor(id: string?): Color3
	return Theme.rarity(id).color
end

--- Lesbare Textfarbe einer Seltenheit (Secret ist fast schwarz: dann weiss, Regenbogen macht Kit).
function Theme.rarityTextColor(id: string?): Color3
	if id == "Secret" then
		return Theme.colors.white
	end
	return Theme.rarity(id).color:Lerp(Theme.colors.white, Theme.card.rarityTextLighten)
end

--- Kartenfläche einer Seltenheit als Paar (oben, unten).
function Theme.cardColors(id: string?): Pair
	if id == "Secret" then
		return { top = Theme.card.secretTop, bottom = Theme.card.secretBottom }
	end
	local base = Theme.rarityColor(id)
	return {
		top = base:Lerp(Theme.card.base, Theme.card.bgTopMix),
		bottom = base:Lerp(Theme.card.base, Theme.card.bgBottomMix),
	}
end

--- Stil einer Trait-Seltenheit (Common/Rare/Epic/Legendary) über die Seltenheitsfarben.
function Theme.traitRarity(id: string?): RarityStyle
	local mapped = if id then Theme.traitRarities[id] else nil
	return Theme.rarity(mapped or id)
end

--- Varianten-Abzeichen (nil bei "None"/unbekannt).
function Theme.variant(id: string?): VariantStyle?
	if id == nil or id == "None" then
		return nil
	end
	return Theme.variants[id]
end

--- Regenbogenfarbe (Secret-Rand, Rainbow-Variante) zur Zeit t.
function Theme.rainbowColor(t: number, offset: number?): Color3
	return Color3.fromHSV(((t * Theme.card.rainbowSpeed) + (offset or 0)) % 1, 0.75, 1)
end

--- Regenbogen als ColorSequence (für UIGradient auf Rand und Strahlen).
function Theme.rainbowSequence(): ColorSequence
	local keys = {}
	for i = 0, 6 do
		table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 0.75, 1)))
	end
	return ColorSequence.new(keys)
end

--- Kontur-Dicke für Text einer Grösse.
function Theme.textStrokeFor(size: number): number
	local s = Theme.textStroke
	return math.clamp(size * s.factor, s.min, s.max)
end

---------------------------------------------------------------------------
-- Zahlen-Abkürzung: 999 -> "999", 1'300 -> "1,3K", 10'000 -> "10K", 5'100'000 -> "5,1M".
-- Abgerundet (nie mehr anzeigen, als man hat). Eine Nachkommastelle unter 10, sonst keine.
---------------------------------------------------------------------------
Theme.numberSuffixes = { "K", "M", "B", "T", "Qa", "Qi" }

function Theme.abbreviate(value: number): string
	local n = tonumber(value) or 0
	if n ~= n or n == math.huge or n == -math.huge then
		return "0"
	end
	local sign = if n < 0 then "-" else ""
	n = math.abs(n)
	if n < 1000 then
		return sign .. tostring(math.floor(n))
	end
	local index = 0
	while n >= 1000 and index < #Theme.numberSuffixes do
		n /= 1000
		index += 1
	end
	local text: string
	if n < 10 then
		local tenths = math.floor(n * 10 + 1e-9)
		if tenths % 10 == 0 then
			text = tostring(tenths // 10)
		else
			text = string.format("%d,%d", tenths // 10, tenths % 10)
		end
	else
		text = tostring(math.floor(n + 1e-9))
	end
	return sign .. text .. Theme.numberSuffixes[index]
end

--- Ganze Zahl mit Apostroph-Tausendern (für genaue Werte, z. B. "99/100", "12'500").
function Theme.integer(value: number): string
	local n = math.floor(math.abs(tonumber(value) or 0))
	local s = tostring(n)
	local out = s:reverse():gsub("(%d%d%d)", "%1'"):reverse()
	if out:sub(1, 1) == "'" then
		out = out:sub(2)
	end
	return (if (tonumber(value) or 0) < 0 then "-" else "") .. out
end

return Theme
