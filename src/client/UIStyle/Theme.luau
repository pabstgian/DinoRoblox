--!strict
--[[
	UIStyle/Theme.luau – Stil-System «Sonniges Urzeittal» (Neubau Phase 1, 08.12.2026).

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

Theme.name = "Sonniges Urzeittal"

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
	-- Kontur aller Rahmen und Texte
	outline = hex("#14141F"),
	-- Tafel: Verlauf oben -> unten
	panelTop = hex("#2A2F5B"),
	panelBottom = hex("#1F2347"),
	-- Innenfelder, Slots, Suchfeld und ihre innere Kontur
	field = hex("#161A36"),
	fieldStroke = hex("#3B4380"),
	-- Text: immer weiss mit Kontur
	text = hex("#FFFFFF"),
	textDim = hex("#B9C0E8"), -- Nebentext (Platzhalter im Suchfeld, Hinweise)
	textOnLight = hex("#14141F"), -- nur auf sehr hellen Flächen ohne Kontur (selten)
	-- Abdunkeln hinter offenen Menüs
	dim = hex("#0A0C1C"),
	-- Interaktions-Akzent (Map-Regel: Bernstein, auch für UI-Hinweise "hier passiert etwas")
	accent = hex("#FFB627"),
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
	fossils = hex("#E8D8B0"),
	robux = hex("#FFFFFF"),
	-- Nicht gefundene Dinos (Index): Silhouette und Strahlen dahinter
	silhouette = hex("#0C0D18"),
	rays = hex("#FFFFFF"),
}

---------------------------------------------------------------------------
-- Kopfleisten-Familien (je Menüart eine Farbe)
---------------------------------------------------------------------------
Theme.families = {
	collect = pair("#4FC3FF", "#1E7BFF"), -- Sammeln: Inventar, Index, Fuser
	economy = pair("#FFC531", "#FF8A00"), -- Wirtschaft: Store, Belohnungen
	social = pair("#8CF03C", "#2FB52F"), -- Sozial: Handel
	progress = pair("#FF5C7A", "#E0123C"), -- Fortschritt: Rebirth, Traits, Kampf
}

--- Welche Familie hat welches Menü (Phase 2 hält sich daran).
Theme.menuFamily = {
	Inventory = "collect",
	Index = "collect",
	Fuser = "collect",
	Store = "economy",
	Playtime = "economy",
	Trade = "social",
	Rebirth = "progress",
	Traits = "progress",
	Battle = "progress",
}

---------------------------------------------------------------------------
-- Button-Farben (Bonbon-Knöpfe)
---------------------------------------------------------------------------
Theme.buttons = {
	confirm = pair("#8CF03C", "#2FB52F"), -- Bestätigen, Kaufen, Abholen
	deny = pair("#FF5C7A", "#E0123C"), -- Ablehnen, Schliessen, Verkaufen, Gesperrt
	robux = pair("#C77DFF", "#7B2FF7"), -- mit Robux: Skip, Reroll, Kaufen
	info = pair("#4FC3FF", "#1E7BFF"), -- Info, Zusatz (Mehr Platz)
	inactive = pair("#B9BEC9", "#7D8494"), -- inaktiv, Timer läuft
	amber = pair("#FFC531", "#FF8A00"), -- "Abgeholt" (Spielzeit), Hinweis-Knöpfe
}

--- Bonbon-Aufbau: Lippe = untere Farbe mal lipFactor; Glanzstreifen oben.
Theme.candy = {
	lipHeight = 5, -- dunkle Unterkante ("Lippe") in virtuellen Pixeln
	lipFactor = 0.62, -- Lippe = untere Verlaufsfarbe * Faktor
	glossTransparency = 0.55, -- Glanzstreifen oben (weiss), Deckkraft 45 %
	glossHeight = 0.42, -- Anteil der Knopfhöhe
	glossInset = 5, -- Abstand des Glanzstreifens vom Rand
	iconGap = 6, -- Abstand Icon -> Text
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
	Common = rarity("Common", "Gewöhnlich", 1, "#C4CAD3", "none"),
	Uncommon = rarity("Uncommon", "Ungewöhnlich", 2, "#5BE05B", "none"),
	Rare = rarity("Rare", "Selten", 3, "#3FA9FF", "gloss"),
	Epic = rarity("Epic", "Episch", 4, "#B05CFF", "sweep"),
	Legendary = rarity("Legendary", "Legendär", 5, "#FFB020", "goldPulse"),
	Mythic = rarity("Mythic", "Mythisch", 6, "#FF3D6E", "redSparks"),
	Secret = rarity("Secret", "Secret", 7, "#0F0F14", "rainbow"),
} :: { [string]: RarityStyle }

--- Reihenfolge von häufig nach selten.
Theme.rarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }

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
	raysCount = 6, -- Secret/Index: Balken hinter dem Bild (je Balken 2 Strahlen)
	raysTransparency = 0.55, -- Strahlen in der Mitte
	raysSpeed = 25, -- Grad pro Sekunde
	glitter = 6, -- Secret: Glitzer-Sterne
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
	Diamond = variant("Diamond", "Diamond", "#8FE9FF", "#C8F4FF", "◆"),
	Shadow = variant("Shadow", "Shadow", "#5B3E8A", "#8A7AA8", "☾"),
	Neon = variant("Neon", "Neon", "#2BFFB0", "#A8FFE0", "⚡"),
	Galaxy = variant("Galaxy", "Galaxy", "#7B4DFF", "#B8A4FF", "✦"),
	Rainbow = variant("Rainbow", "Rainbow", "#FF5CA8", "#FFFFFF", "❖"), -- Tönung läuft im Regenbogen
} :: { [string]: VariantStyle }

---------------------------------------------------------------------------
-- Schriften
---------------------------------------------------------------------------
Theme.fonts = {
	title = Enum.Font.LuckiestGuy, -- Titel, Knopf-Beschriftung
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

--- Text-Kontur: Dicke je Schriftgrösse = clamp(size * factor, min, max). Immer #14141F.
Theme.textStroke = {
	factor = 0.12,
	min = 1.5,
	max = 4,
}

---------------------------------------------------------------------------
-- Konturen, Ecken, Abstände
---------------------------------------------------------------------------
Theme.stroke = {
	panel = 4, -- Tafeln
	button = 3, -- Buttons
	card = 3, -- Karten, Slots
	field = 2, -- innere Kontur von Feldern (#3B4380)
	badge = 2, -- roter Punkt
}

Theme.corner = {
	panel = 18,
	header = 14,
	button = 12,
	card = 12,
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
	headerHeight = 62, -- Kopfleiste der Tafel
	headerHeightCompact = 50,
	headerIcon = 84, -- grosses schräges Icon (ragt über den Rand)
	headerIconCompact = 64,
	headerIconTilt = -12, -- Grad
	headerIconOverhang = 18, -- so weit ragt das Icon links und oben hinaus
	closeButton = 46, -- roter X-Knopf (ragt über die Ecke)
	closeOverhang = 10,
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
	hudSideButton = 66, -- runde Menü-Knöpfe links
	hudSideButtonCompact = 54,
	fightButtonWidth = 230,
	fightButtonHeight = 74,
}

--- Noppen-Muster der Tafeln (wie Klötzchen), etwa 8 % Deckkraft.
--- image: hochgeladene Kachel (weisse Noppe, 64×64). Leer = Ersatz aus Frames (gedeckelt, siehe Kit).
Theme.studs = {
	image = "",
	tile = 30, -- Abstand der Noppen
	size = 14, -- Durchmesser einer Noppe
	transparency = 0.92, -- 8 % Deckkraft
	headerTransparency = 0.85, -- auf der Kopfleiste etwas deutlicher
	fallbackMax = 360, -- höchstens so viele Ersatz-Noppen pro Tafel
}

---------------------------------------------------------------------------
-- Bewegung und Gefühl
---------------------------------------------------------------------------
Theme.anim = {
	sweepTime = 0.35, -- Glanz-Sweep beim Drüberfahren
	sweepWidth = 0.14, -- Breite des Lichtstreifens (Anteil)
	sweepAngle = 20, -- Schräge in Grad
	sweepTransparency = 0.45, -- Lichtstreifen: 55 % Deckkraft in der Mitte
	hoverScale = 1.04, -- +4 % beim Drüberfahren
	hoverTime = 0.12,
	pressScale = 0.94, -- Drücken: 94 %
	pressTime = 0.07,
	releaseTime = 0.28, -- Loslassen: Federeffekt (Back-Easing)
	openFrom = 0.85, -- Menü öffnen: 85 % -> 100 % mit Überschwingen
	openTime = 0.32,
	closeTo = 0.9, -- Schliessen ist schneller als Öffnen
	closeTime = 0.16,
	dimTransparency = 0.45, -- Abdunkeln hinter offenem Menü
	blurSize = 14, -- Unschärfe der Welt hinter offenem Menü
	badgePop = 0.25,
}

---------------------------------------------------------------------------
-- Sound-Rollen -> Plätze in Config/Sounds (leer = still). SoundController wie heute.
---------------------------------------------------------------------------
Theme.sounds = {
	click = "click",
	open = "", -- STUDIO-TEST: eigener Platz "menuOpen" fehlt in Config/Sounds (offen)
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
	touchMaxScale = 1.3,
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
		return math.clamp(screen.Y / d.touchTargetHeight, d.touchMinScale, d.touchMaxScale)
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
		top = base:Lerp(Theme.colors.panelBottom, Theme.card.bgTopMix),
		bottom = base:Lerp(Theme.colors.panelBottom, Theme.card.bgBottomMix),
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
