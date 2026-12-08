--!strict
--[[
	Config/Sounds.luau – alle Sound-Plätze des Spiels: Musik, Menü, Kampf, Zieh-UI.

	Wird NICHT in Config/init.luau eingetragen (Ordnerregel Welle 3). Direkt laden:

	    local Sounds = require(game:GetService("ReplicatedStorage").Shared.Config.Sounds)

	Benutzer: SoundController (src/client/Controllers/SoundController) spielt alle Plätze ab
	(seit 07.12.2026 auch Rebirth/Welten: rebirthOpen, rebirthCharge, rebirthDone, worldUnlock, portalLocked);
	DrawUIController/Settings.luau liest die Zieh-Sounds (flip, uncommon, ...) von hier.
	Doku: docs/systeme/Sound.md.

	======================================================================================
	HIER TRÄGT DER DESIGNER DIE SOUND-IDS EIN
	======================================================================================
	  - Jeder Platz in `Sounds.list` hat ein Feld `id`. Format: "rbxassetid://123456789" (Text).
	    Eine reine Zahl (123456789 oder "123456789") geht auch.
	  - Leer ("", 0 oder nil) = stumm: der Platz spielt nichts, ohne Fehler und ohne Warnung.
	  - Alle Plätze sind absichtlich leer: es gibt noch keine Asset-IDs. Nichts erfinden.
	  - Nur Audio verwenden, das das Spiel abspielen darf (eigener Upload der Gruppe/des Besitzers oder
	    freigegeben im Creator Store). Private, fremde Audio-Assets spielt Roblox nicht ab.
	  - `volume` = Grundlautstärke dieses Platzes (0..1, darf etwas über 1 gehen). Sie wird mit der
	    Lautstärke der Gruppe (Musik / Effekte, siehe `defaultVolume`) und der Spieler-Einstellung multipliziert.
	  - Musik (`group = "music"`) läuft in Schleife und bekommt den Tag "Music" (die Secret-Ansage der
	    Zieh-UI hält sie damit kurz an).
	  - Zieh-UI-Plätze (Abschnitt "Zieh-UI"): die Lautstärke kommt aus dem Aufruf in der Zieh-UI mal
	    `drawUIVolume`; das Feld `volume` wird dort nicht benutzt.
]]

export type Entry = {
	--- Asset-ID: "rbxassetid://123" (oder Zahl). Leer = stumm.
	id: (string | number)?,
	--- "music" oder "sfx" (Standard "sfx"). Bestimmt Lautstärke-Gruppe und Verhalten.
	group: string?,
	--- Grundlautstärke (Standard 1).
	volume: number?,
	--- Nur Musik: in Schleife spielen (Standard true).
	looped: boolean?,
	--- Effekte: frühestens nach so vielen Sekunden wieder spielen (gegen Sound-Teppich bei vielen Treffern).
	cooldown: number?,
	--- Effekte: zufällige Tonhöhe ± diesen Anteil (0.08 = ±8 %), damit Wiederholungen nicht gleich klingen.
	pitchVariation: number?,
}

local Sounds = {}

---------------------------------------------------------------------------
-- Lautstärke
---------------------------------------------------------------------------

--- Standard-Lautstärken (0..1), solange der Spieler nichts eingestellt hat.
Sounds.defaultVolume = {
	master = 1,
	music = 0.5,
	sfx = 0.9,
}

--- Schlüssel in den Menü-Einstellungen (MenuController/State: State.get("settings")), Zahl 0..1.
--- Fehlt ein Schlüssel, gilt `defaultVolume`.
Sounds.settingsKeys = {
	master = "masterVolume",
	music = "musicVolume",
	sfx = "sfxVolume",
}

--- Lautstärke aller Zieh-Sounds (DrawUIController, Gui.playSound). Früher DrawUIController Settings.soundVolume.
Sounds.drawUIVolume = 0.6

---------------------------------------------------------------------------
-- Musik
---------------------------------------------------------------------------

Sounds.music = {
	--- Platz für die Lobby (ausserhalb des Kampfes).
	lobbyKey = "lobbyMusic",
	--- Platz für den Kampf (solange das Spieler-Attribut `battleAttribute` true ist).
	battleKey = "battleMusic",
	--- Spieler-Attribut, das BattleService setzt.
	battleAttribute = "InBattle",
	--- Einblenden / Ausblenden beim Wechsel (Sekunden).
	fadeInSeconds = 1.5,
	fadeOutSeconds = 1,
	--- Nach dem Kampf so lange warten, bis die Lobby-Musik wieder einsetzt (Sieg-/Niederlage-Klang hören).
	afterBattleDelaySeconds = 3.5,
	--- Ausblenden der Kampf-Musik, sobald das Ergebnis da ist (Sekunden).
	endOfBattleFadeSeconds = 0.6,
	--- CollectionService-Tag der Musik-Sounds (gleich wie DrawUIController Settings.secret.musicTag).
	tag = "Music",
	--- Neue Lobby-Musik startet erst nach der Secret-Stille der Zieh-UI (SoundService-Attribut DrawSecretSilence).
	waitForSecretSilence = true,
}

---------------------------------------------------------------------------
-- Effekte
---------------------------------------------------------------------------

Sounds.sfx = {
	--- Höchstens so viele Effekt-Sounds gleichzeitig (weitere fallen still weg).
	maxActive = 24,
	--- Spätestens nach so vielen Sekunden wird ein Effekt-Sound aufgeräumt (falls Ended nie kommt).
	cleanupSeconds = 20,
	--- Mindestabstand zwischen zwei gleichen Effekten, wenn der Platz keinen eigenen `cooldown` hat.
	defaultCooldown = 0.03,
}

--- Beim Start alle Plätze mit ID vorladen (ContentProvider:PreloadAsync), damit der erste Klang nicht hängt.
Sounds.preload = true

--[[
	Klick-Sound für ALLE Knöpfe (Fehler-Runde C), auch ausserhalb von UI/Kit (Kampf-UI, Zieh-UI, Tutorial):
	Der SoundController hängt sich an jeden GuiButton im PlayerGui (Activated) und spielt den Platz "click".
	Ausgelassen werden Knöpfe mit
	  - Attribut `attribute` = false (UI/Kit setzt es dort, wo Kit den Klick selbst spielt; Kombo-Kreise,
	    Block, Super und Vollbild-Fänger der Kampf-/Zieh-UI setzen es, weil sie eigene Sounds haben),
	  - Attribut "Disabled" = true (gesperrter Kit-Knopf).
	enabled = false: nur noch die Kit-Knöpfe klicken (wie vor der Fehler-Runde C).
]]
Sounds.autoClick = {
	enabled = true,
	attribute = "AutoClickSound",
}

---------------------------------------------------------------------------
-- Plätze (Schlüssel = Name im Code). Alle IDs leer = stumm, bis der Designer sie einträgt.
---------------------------------------------------------------------------

Sounds.list = {
	-- Musik -------------------------------------------------------------
	lobbyMusic = { id = "", group = "music", volume = 0.5, looped = true }, -- Lobby, Menüs, Portale
	battleMusic = { id = "", group = "music", volume = 0.5, looped = true }, -- solange InBattle = true

	-- Menü --------------------------------------------------------------
	click = { id = "", volume = 0.4, cooldown = 0.05 }, -- jeder Knopf (UI/Kit selbst, alle anderen über Sounds.autoClick)
	purchase = { id = "", volume = 0.7 }, -- Kauf erfolgreich (Monetization.PurchaseResult)
	error = { id = "", volume = 0.5, cooldown = 0.3 }, -- Fehler / Kauf fehlgeschlagen / Hinweis "geht nicht"
	levelUp = { id = "", volume = 0.7, cooldown = 0.5 }, -- Level-Aufstieg eines Dinos (Leveling.LevelUp)
	fossilize = { id = "", volume = 0.7 }, -- Dino fossilisiert
	sell = { id = "", volume = 0.6, cooldown = 0.2 }, -- Dino verkauft (Inventory.Notice "sold")
	-- Spielzeit-Belohnungen (PlaytimeController, fast-paced 07.12.2026)
	playtimeReady = { id = "", group = "sfx", volume = 0.6, cooldown = 1 }, -- Belohnung ist bereit
	playtimeClaim = { id = "", group = "sfx", volume = 0.7, cooldown = 0.3 }, -- Belohnung abgeholt
	-- Rebirth und Welten (07.12.2026, MenuController/Windows/Rebirth.luau, MenuController/RebirthFx.luau, Zieh-UI)
	rebirthOpen = { id = "", volume = 0.6, cooldown = 0.5 }, -- Rebirth-Fenster öffnet sich
	rebirthCharge = { id = "", volume = 0.7, cooldown = 0.2 }, -- Bestätigung: Knopf wird gehalten (Aufladen, stoppt beim Loslassen)
	rebirthDone = { id = "", volume = 0.9 }, -- Rebirth ausgeführt (Vollbild-Effekt, Rebirth.Done)
	worldUnlock = { id = "", volume = 0.8, cooldown = 1 }, -- neue Welt offen (Rebirth.WorldUnlocked)
	portalLocked = { id = "", volume = 0.5, cooldown = 0.5 }, -- gesperrtes Portal benutzt (Portal-Fenster, Draw.Notice portalLocked)
	-- Shop und Server-Käufe (Shop-Ausbau 08.12.2026, Config/Monetization.sounds)
	shopOpen = { id = "", volume = 0.5, cooldown = 0.5 }, -- Shop-Fenster öffnet sich
	serverLuckAnnounce = { id = "", volume = 0.8, cooldown = 2 }, -- Banner "X hat Server-Glück gekauft!" (alle im Server)
	meteorFall = { id = "", volume = 0.9 }, -- Meteor im Anflug (Pfeifen, alle im Server)
	meteorImpact = { id = "", volume = 1 }, -- Meteor-Einschlag (Explosion, Kamera wackelt)
	dinoPetrify = { id = "", volume = 0.6, cooldown = 1 }, -- Dinos werden zu Stein / fallen um
	dinoRevive = { id = "", volume = 0.6, cooldown = 1 }, -- Dinos stehen wieder auf
	boostStart = { id = "", volume = 0.6, cooldown = 0.5 }, -- eigener Boost beginnt (Trank, Max-Glück, Server-Glück)
	boostEnd = { id = "", volume = 0.5, cooldown = 0.5 }, -- eigener Boost ist abgelaufen

	-- Kampf -------------------------------------------------------------
	hit = { id = "", volume = 0.45, cooldown = 0.07, pitchVariation = 0.08 }, -- normaler Treffer
	hitSpecial = { id = "", volume = 0.7, cooldown = 0.1, pitchVariation = 0.05 }, -- Spezial-/Super-Einschlag
	ko = { id = "", volume = 0.7, cooldown = 0.2 }, -- Dino K.O.
	block = { id = "", volume = 0.7 }, -- Block gelungen
	blockFail = { id = "", volume = 0.5 }, -- Block zu früh / zu spät
	blockWarning = { id = "", volume = 0.6, cooldown = 0.3 }, -- Vorwarnung: gleich kommt eine Spezial (blocken!)
	comboPerfect = { id = "", volume = 0.6, pitchVariation = 0.03 }, -- Kombo-Kreis "Perfekt"
	comboGood = { id = "", volume = 0.5, pitchVariation = 0.03 }, -- Kombo-Kreis "Gut"
	comboMiss = { id = "", volume = 0.4 }, -- Kombo-Kreis "Verpasst"
	superReady = { id = "", volume = 0.6, cooldown = 1 }, -- eigene Super-Leiste voll
	super = { id = "", volume = 0.8, cooldown = 0.5 }, -- Super wird ausgelöst
	victory = { id = "", volume = 0.8 }, -- Sieg
	defeat = { id = "", volume = 0.7 }, -- Niederlage
	reward = { id = "", volume = 0.6 }, -- Ergebnisbildschirm mit Belohnung

	-- Zieh-UI (DrawUIController, gleiche Schlüssel wie früher in DrawUIController/Settings.luau) -----
	flip = { id = "" }, -- Karte dreht sich
	uncommon = { id = "" }, -- Ungewöhnlich: Leuchten
	rareBeam = { id = "" }, -- Selten: "Blauer Strahl mit Sound"
	epicThunder = { id = "" }, -- Episch: Donner
	legendaryRoar = { id = "" }, -- Legendär: "Brüllen"
	legendaryChoir = { id = "" }, -- Legendär: Chor / Goldstrahl
	mythicRumble = { id = "" }, -- Mythisch: Grollen, Himmel wird rot
	mythicImpact = { id = "" }, -- Mythisch: Meteor-Einschlag
	secretRise = { id = "" }, -- Secret: Regenbogen steigt auf (nach der Stille)
	variant = { id = "" }, -- Variante (Gold, Diamond, Shadow, Neon)
	variantRare = { id = "" }, -- seltene Variante (ab Episch)
	announce = { id = "" }, -- Server-Ansage (Banner)
	announceSecret = { id = "" }, -- Server-Ansage Secret
} :: { [string]: Entry }

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

--- Macht aus einer Eintragung eine abspielbare SoundId. Leer, 0 oder Unsinn -> "" (stumm).
function Sounds.normalizeId(id: any): string
	if type(id) == "number" then
		if id >= 1 then
			return "rbxassetid://" .. string.format("%d", math.floor(id))
		end
		return ""
	end
	if type(id) ~= "string" then
		return ""
	end
	local trimmed = string.match(id, "^%s*(.-)%s*$") or ""
	if trimmed == "" or trimmed == "0" or trimmed == "rbxassetid://" or trimmed == "rbxassetid://0" then
		return ""
	end
	if string.match(trimmed, "^%d+$") then
		return "rbxassetid://" .. trimmed
	end
	return trimmed
end

--- Abspielbare SoundId eines Platzes ("" = leer oder unbekannt).
function Sounds.assetId(key: string): string
	local entry = Sounds.list[key]
	if entry == nil then
		return ""
	end
	return Sounds.normalizeId(entry.id)
end

--- Eintrag eines Platzes (oder nil).
function Sounds.get(key: string): Entry?
	return Sounds.list[key]
end

return Sounds
