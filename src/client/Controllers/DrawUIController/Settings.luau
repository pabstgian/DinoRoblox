--!strict
--[[
	DrawUIController/Settings.luau – Konstanten der Zieh-UI (Agent 25).

	Alle Werte sind Standardwerte (OFFEN) und hier zentral änderbar. Die Spielwerte selbst (Cooldown,
	Chancen, Glück) kommen NICHT von hier, sondern vom Server bzw. aus Shared.Config.
	Liste der offenen Werte: docs/systeme/DrawUI.md, Abschnitt "Offene Werte".
]]

local Settings = {}

--- Veraltet (Eier statt Packs 09.12.2026): Zonen-Name der Lobby "Portal_" .. portalId. Der Controller meldet keine
--- Portal-Zonen mehr an (kein Portal-Fenster); bleibt für alte Leser stehen.
Settings.zonePrefix = "Portal_"

--- Veraltet (09.12.2026, siehe zonePrefix). So lange wartete der Controller beim Start auf das Modul LobbyController (Sekunden). Fehlt es, bleibt
--- das Fenster über DrawUIController.open(portalId) erreichbar (LobbyController ruft das ohne Anmeldung
--- ohnehin als Ersatz-Aktion auf).
Settings.lobbyControllerWaitSeconds = 10

--- DisplayOrder der ScreenGuis (höher = weiter vorne).
--- Regel für alle ScreenGuis in src/client: Menüs 10–19, Zieh-UI 20–29, Kampf-UI 30–39 (Kampf liegt vorne).
--- Fehler-Runde 07.12.2026: vorher 20/40/50/60/65, damit lagen Zieh-Show, Ansagen und Hinweise über dem Kampf.
Settings.displayOrder = {
	window = 20,
	reveal = 22,
	odds = 24, -- Chancen-Anzeige: auch über der Zieh-Show (Kauf aus einem Hinweis heraus)
	banners = 26,
	hud = 28,
}

--- Logische Grösse des Portal-Fensters (Pixel bei UIScale 1). Wird auf den Bildschirm skaliert.
Settings.windowSize = Vector2.new(760, 560)
--- Rand zum Bildschirmrand (Pixel), Grenzen der Skalierung.
Settings.windowMargin = 24
Settings.minScale = 0.5
Settings.maxScale = 1.3

--- So lange bleibt der Ziehen-Knopf nach einem Klick gesperrt, wenn der Server nicht antwortet
--- (Sekunden). Der Server antwortet bei Spam (Rate-Limit) gar nicht.
Settings.pendingTimeoutSeconds = 2.5
--- Auto-Open-Knopf nach einem Klick so lange gesperrt (Sekunden), bis der Server-Zustand kommt.
Settings.autoPendingSeconds = 1.5
--- 16.12.2026 (Wunsch des Nutzers, Doppel-Öffnen): "Nochmal öffnen" nimmt erst so lange nach dem Ende der Show und
--- nach dem letzten Weiter-/Überspringen-Druck (Klick, Leertaste, Enter, A) einen Klick an (Sekunden). Wer schnell
--- weiterklickt, kauft so nie aus Versehen das nächste Ei.
Settings.againArmSeconds = 0.35 -- 22.12.2026: vorher 0.7 (Nutzer: schnelles Klicken öffnete nichts)
--- 16.12.2026: Ei-Prompt (E = 1 Ei, T = 3 Eier) ist während der Enthüllung aus und so lange danach gesperrt (Sekunden).
Settings.promptGraceSeconds = 0.6
--- 16.12.2026: Auto Open stoppt sofort, wenn der Spieler vom Ei weggeht: Prüfabstand (Sekunden). Grenze in Studs:
--- Config.Draw.autoOpen.maxEggDistance (der Server prüft dieselbe Grenze).
Settings.autoAwayCheckSeconds = 0.25
--- Klick kurz vor Ende des Cooldowns (bzw. Server meldet "cooldown" mit so wenig Restzeit): der Zug
--- wird gemerkt und genau einmal gesendet, sobald der Cooldown vorbei ist (Sekunden). 0 = aus.
Settings.cooldownRetryMaxSeconds = 0.5

--- Zieh-Animation: Dauer-Faktor pro Modus (1 = volle Länge).
Settings.speed = {
	normal = 1,
	--- Schnell-Modus (nur mit Gamepass Fast Open, abschaltbar) und Warteschlange.
	fast = 0.35,
	--- Legendär und seltener laufen auch im Schnell-Modus mindestens so lang (Ereignis-Gefühl).
	fastMinForEvent = 0.6,
}

--- Schnell-Modus bei Fast Open standardmässig an?
Settings.fastModeDefault = true

--- Ab so vielen wartenden Ergebnissen läuft die Show automatisch schnell.
Settings.queueFastThreshold = 2
--- Höchstens so viele grosse Shows warten; weitere kleine Ergebnisse gehen nur in die Liste.
Settings.maxQueuedReveals = 6

--- Auto Open: Ergebnisse unter dieser Seltenheit (order) erscheinen nur in der Liste
--- "Letzte Züge" und im Auto-Hinweis, ab dieser Seltenheit kommt die grosse Show. 1 = jedes Ei (22.12.2026, Wunsch des
--- Nutzers; vorher 4 = Episch). Der Server kauft das nächste Ei erst, wenn die Show fertig ist (Remote AutoShown).
Settings.autoBigRevealFromOrder = 1
--- So lange bleibt die Bühne zwischen zwei Auto-Eiern höchstens leer stehen (Sekunden), sonst geht sie zu.
Settings.autoGapSeconds = 1.5

--- So lange bleibt ein fertig gezeigtes Ergebnis stehen, bevor es von selbst weitergeht (Sekunden).
--- nil = wartet auf den Spieler.
Settings.hold = {
	manual = nil :: number?, -- manueller Zug: wartet auf "Weiter" / "Nochmal"
	fastLow = 1.2, -- Schnell-Modus, Gewöhnlich bis Selten
	auto = 1, -- grosse Show aus Auto Open (21.12.2026, Wunsch des Nutzers: nach einer Sekunde weiter, vorher 4)
	pack = nil :: number?,
}

--- Mehrere Karten (Triple Open, Packs): Ab dieser Seltenheit (order) kommt die Karte für ihre Show
--- in die Bildmitte; darunter dreht sie sich am Platz. 3 = Selten.
Settings.spotlightFromOrder = 3
--- Pause zwischen zwei Karten, die am Platz aufgedeckt werden (Sekunden, vor Tempo-Faktor).
Settings.multiFlipGap = 0.18
--- Wie lange eine Karte nach ihrer Show in der Mitte stehen bleibt, bevor sie zurück in die Reihe geht.
Settings.spotlightHoldSeconds = 1.4
--- Höchstens so viele Karten pro Reihe im Raster. Welle C 08.12.2026: 5 -> 6, damit das Meteor-Pack (12 Karten)
--- in 2 Reihen zu 6 passt statt in 3 kleinen Reihen (Reveal.layoutGrid wählt die Spaltenzahl mit den grössten Karten).
Settings.gridMaxPerRow = 6

--- 3D-Vorschau in der Karte.
Settings.viewport = {
	fieldOfView = 35,
	--- Drehung der Kamera um den Dino (Grad pro Sekunde). Nur die Karte in der Mitte dreht sich.
	spinDegreesPerSecond = 28,
	--- Blickrichtung (vorne-links-oben). Der Dino schaut nach -Z.
	viewDirection = Vector3.new(-0.75, 0.32, -1),
	--- Ei-Kino (Dino ohne Karte): Kamera fast auf Höhe des Dinos, leicht von unten (wirkt mächtiger), und näher dran.
	hatchViewDirection = Vector3.new(-0.75, 0.04, -1),
	hatchDistanceFactor = 0.9,
	--- Abstand-Faktor (> 1 = weiter weg). -- STUDIO-TEST: Rahmen prüfen
	distanceFactor = 1.05,
	ambient = Color3.fromRGB(170, 170, 180),
	lightColor = Color3.fromRGB(255, 250, 240),
	lightDirection = Vector3.new(-0.6, -1, -0.4),
	--- Regenbogen-Variante: Farbwechsel so oft pro Sekunde (setHueShift über alle Teile).
	rainbowHz = 20,
	rainbowSpeed = 0.2,
}

--- Karten-Seitenverhältnis (Breite / Höhe).
Settings.cardAspect = 0.68

--- Ei-Kino 11.12.2026 (EggShow): keine Karte mehr, das Ei schlüpft und der Dino erscheint direkt.
--- Seitenverhältnis der Bühne in der Mitte und der Felder im Raster (Breite / Höhe).
Settings.hatchAspect = 1
Settings.hatchGridAspect = 0.85
--- Jede Show endet spätestens nach so vielen Sekunden (danach sofort Endzustand wie beim Überspringen).
Settings.maxShowSeconds = 10

--- Sounds der Seltenheiten und Varianten. Die IDs stehen NICHT mehr hier, sondern zentral in
--- src/shared/Config/Sounds.luau (Abschnitt "Zieh-UI", gleiche Schlüssel: flip, uncommon, rareBeam,
--- epicThunder, legendaryRoar, legendaryChoir, mythicRumble, mythicImpact, secretRise, variant, variantRare,
--- announce, announceSecret). Gui.playSound(key) liest Settings.sounds[key]; leer = stumm.
local function loadSoundConfig(): any
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local shared = ReplicatedStorage:WaitForChild("Shared", 10)
	local configFolder = shared and shared:WaitForChild("Config", 10)
	local module = configFolder and configFolder:WaitForChild("Sounds", 10)
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module :: ModuleScript)
	if ok and type(result) == "table" then
		return result
	end
	return nil
end

local SoundConfig: any = loadSoundConfig()

Settings.sounds = {} :: { [string]: string }
if SoundConfig ~= nil and type(SoundConfig.list) == "table" and type(SoundConfig.assetId) == "function" then
	for key in SoundConfig.list do
		Settings.sounds[key] = SoundConfig.assetId(key)
	end
end
--- Lautstärke aller Zieh-Sounds (aus Config/Sounds.drawUIVolume, Standard 0,6). Die Effekt-Lautstärke des
--- Spielers wirkt zusätzlich über die SoundGroup des SoundControllers.
Settings.soundVolume = if SoundConfig ~= nil and type(SoundConfig.drawUIVolume) == "number"
	then SoundConfig.drawUIVolume :: number
	else 0.6

--- Server-Ansagen (Banner).
Settings.banners = {
	--- sichtbar gleichzeitig (Lobby / im Kampf)
	maxVisible = 3,
	maxVisibleInBattle = 2,
	--- höchstens so viele warten, ältere fallen weg (der Server bündelt ohnehin)
	maxQueued = 10,
	--- Anzeigedauer, falls der Server keine schickt (Sekunden)
	defaultSeconds = 4,
	--- Eigene Ansage erst nach der eigenen Show zeigen, höchstens so lange zurückhalten (Sekunden)
	ownHoldMaxSeconds = 30,
	--- 19.12.2026 (Wunsch des Nutzers: "viel zu gross auf Handy und PC"): vorher 560 × 92, im Kampf 300
	width = 330,
	height = 56,
	--- Handy: zusätzlich dieser Faktor
	phoneScale = 0.8,
	battleWidth = 230,
	battleHeight = 56,
}

--- Secret: Regenbogenstrahl in der Welt und Musik-Stopp (für alle Spieler auf dem Server).
Settings.secret = {
	beamSeconds = 14,
	beamHeight = 600,
	beamWidth = 10,
	--- So lange bleibt die Musik still (Sekunden), danach läuft sie weiter.
	musicPauseSeconds = 12,
	--- Im Kampf die Musik nicht anhalten (Kampf-Musik gehört Agent 26).
	stopMusicInBattle = false,
	--- Name des Tags (CollectionService) bzw. Attributs, an dem Musik erkannt wird, zusätzlich zu
	--- allen laufenden Loop-Sounds in SoundService.
	musicTag = "Music",
}

--- Kleine Hinweise (Toasts).
Settings.toast = {
	seconds = 2.5, -- 19.12.2026 (Wunsch des Nutzers: kürzer): vorher 3.5
	actionSeconds = 5, -- vorher 7
	maxVisible = 3,
	--- Gleicher Text innerhalb dieser Zeit wird nicht doppelt gezeigt.
	dedupeSeconds = 1.5,
}

--- Liste "Letzte Züge" im Fenster.
Settings.feedSize = 8

--- Chancen: neu laden, wenn sich das Glück geändert hat, frühestens nach so vielen Sekunden.
Settings.oddsRefreshSeconds = 2

--- Farben der Portale (Kopfzeile, Kartenrücken).
Settings.portalColors = {
	Trias = Color3.fromRGB(214, 120, 60),
	Jura = Color3.fromRGB(70, 170, 95),
	Kreide = Color3.fromRGB(80, 130, 220),
	Eiszeit = Color3.fromRGB(140, 210, 240),
} :: { [string]: Color3 }

--- Allgemeine Farben der Oberfläche.
Settings.colors = {
	background = Color3.fromRGB(18, 20, 28),
	panel = Color3.fromRGB(216, 245, 232), -- 19.12.2026 Mint (davor 30, 33, 45)
	panelLight = Color3.fromRGB(114, 184, 151), -- davor 44, 48, 64
	stroke = Color3.fromRGB(70, 76, 98),
	text = Color3.fromRGB(240, 242, 248),
	muted = Color3.fromRGB(160, 166, 185),
	accent = Color3.fromRGB(255, 196, 40),
	good = Color3.fromRGB(80, 200, 100),
	bad = Color3.fromRGB(235, 70, 70),
	button = Color3.fromRGB(255, 170, 30),
	buttonText = Color3.fromRGB(30, 20, 5),
	locked = Color3.fromRGB(90, 95, 115),
	-- UI-Stil-Runde 08.12.2026 (Roblox-Stil): weitere Farben aus Theme (Ersatzwerte = Theme-Werte, falls Theme fehlt)
	outline = Color3.fromRGB(13, 14, 18), -- 11.12.2026 an UIStyle angeglichen (vorher Blau) -- dicker dunkler Rand von Knöpfen, Karten und Schrift
	panelDark = Color3.fromRGB(181, 230, 207), -- 12.12.2026 Mint (Bild 03, Wunsch des Nutzers), davor 74, 82, 116
	header = Color3.fromRGB(255, 210, 74),
	headerDark = Color3.fromRGB(255, 148, 14),
	windowDark = Color3.fromRGB(181, 230, 207), -- davor 74, 82, 116
	accentDark = Color3.fromRGB(232, 128, 14),
	secondary = Color3.fromRGB(124, 129, 146),
	warning = Color3.fromRGB(255, 208, 40),
	info = Color3.fromRGB(40, 156, 255),
	purple = Color3.fromRGB(164, 88, 255),
	disabledText = Color3.fromRGB(206, 210, 222),
	textDark = Color3.fromRGB(13, 14, 18),
	currency = Color3.fromRGB(255, 214, 72),
	luck = Color3.fromRGB(96, 240, 120),
}

--- Schriften: Text GothamBold (Theme.font.bold/regular), Titel und grosse Zahlen FredokaOne (Theme.font.title).
Settings.font = Enum.Font.GothamBold
Settings.fontRegular = Enum.Font.GothamMedium
Settings.fontTitle = Enum.Font.FredokaOne

--- Ecken und Rand-Dicken (virtuelle Pixel, aus Theme.corner / Theme.strokeWidth übernommen).
Settings.corner = { s = 8, m = 12, l = 18, xl = 24 }
Settings.strokeWidth = { thin = 2, button = 3, window = 4, card = 3 }

--- Farben an das gemeinsame Aussehen der Menüs angleichen (src/client/UI/Theme.luau, Agent 28), falls
--- vorhanden. Fehlt Theme, gelten die Farben oben.
Settings.useThemeColors = true

local THEME_MAP: { [string]: string } = {
	background = "window",
	panel = "panel",
	panelLight = "panelLight",
	stroke = "stroke",
	text = "text",
	muted = "textDim",
	accent = "accent",
	button = "accent",
	buttonText = "textDark",
	good = "success",
	bad = "danger",
	locked = "disabled",
	-- UI-Stil-Runde 08.12.2026
	outline = "outline",
	panelDark = "panelDark",
	header = "header",
	headerDark = "headerDark",
	windowDark = "windowDark",
	accentDark = "accentDark",
	secondary = "secondary",
	warning = "warning",
	info = "info",
	purple = "purple",
	disabledText = "disabledText",
	textDark = "textDark",
	currency = "currency",
	luck = "luck",
}

--- Schrift-Schlüssel (eigener Name -> Theme.font-Name).
local THEME_FONTS: { [string]: string } = {
	font = "bold",
	fontRegular = "regular",
	fontTitle = "title",
}

local function adoptTheme()
	local controllers = script.Parent and script.Parent.Parent
	local client = controllers and controllers.Parent
	local uiFolder = client and client:FindFirstChild("UI")
	local themeModule = uiFolder and uiFolder:FindFirstChild("Theme")
	if themeModule == nil or not themeModule:IsA("ModuleScript") then
		return
	end
	local ok, theme = pcall(require, themeModule :: ModuleScript)
	if not ok or type(theme) ~= "table" or type((theme :: any).colors) ~= "table" then
		return
	end
	local colors = (theme :: any).colors
	for own, theirs in THEME_MAP do
		local value = colors[theirs]
		if typeof(value) == "Color3" then
			(Settings.colors :: any)[own] = value
		end
	end
	local fonts = (theme :: any).font
	if type(fonts) == "table" then
		for own, theirs in THEME_FONTS do
			local value = fonts[theirs]
			if typeof(value) == "EnumItem" then
				(Settings :: any)[own] = value
			end
		end
	end
	local corners = (theme :: any).corner
	if type(corners) == "table" then
		for _, key in { "s", "m", "l", "xl" } do
			if type(corners[key]) == "number" then
				(Settings.corner :: any)[key] = corners[key]
			end
		end
	end
	local widths = (theme :: any).strokeWidth
	if type(widths) == "table" then
		for _, key in { "thin", "button", "window", "card" } do
			if type(widths[key]) == "number" then
				(Settings.strokeWidth :: any)[key] = widths[key]
			end
		end
	end
end

if Settings.useThemeColors then
	adoptTheme()
end

return Settings
