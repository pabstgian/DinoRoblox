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
	  - Kampf-Plätze seit 11.12.2026 aus dem Creator Store (Wunsch des Nutzers): bevorzugt Pro Sound Effects und
	    APM Music (von Roblox lizenziert, frei für jedes Spiel), sonst freie Uploads ohne erkennbare Spiel-/Film-Rips.
	    Ausgewählt nach Name und Beschreibung, NICHT angehört: bitte im Studio anhören und bei Bedarf tauschen.
	  - Lobby-, Menü- und Zieh-UI-Plätze seit 11.12.2026 ebenso aus dem Creator Store (gleiche Regeln, ebenfalls NICHT
	    angehört). Quelle steht beim Platz in Klammern.
	  - Noch leer: rebirthCharge (wird im Code noch nirgends abgespielt). Nichts erfinden.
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
	--- Effekte: nach so vielen Sekunden abbrechen (kürzt lange Sounds), mit Ausblenden über fadeSeconds (Standard 0.5).
	maxSeconds: number?,
	fadeSeconds: number?,
	--- Effekte: Höhen um so viele Dezibel dämpfen (macht einen scharfen Ton weich).
	highCut: number?,
	--- Effekte: Nachhall in Sekunden (der Ton klingt länger aus).
	reverb: number?,
	--- true = Baustein (Countdown-Töne): kein eigener Eintrag in der Sound-Liste der Test-Konsole.
	hidden: boolean?,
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
--- Herzschlag (Platz lowHp), sobald der eigene Dino unter diesem Anteil seiner Leben fällt.
--- 22.12.2026 (Wunsch des Nutzers): kein Herzpochen bei wenig Leben mehr, 0 = aus (vorher 0.25).
Sounds.lowHpShare = 0

Sounds.autoClick = {
	enabled = true,
	attribute = "AutoClickSound",
}

---------------------------------------------------------------------------
-- Plätze (Schlüssel = Name im Code). Alle IDs leer = stumm, bis der Designer sie einträgt.
---------------------------------------------------------------------------

Sounds.list = {
	-- Musik -------------------------------------------------------------
	lobbyMusic = { id = "rbxassetid://120778222364515", group = "music", volume = 0.1, looped = true }, -- Lobby, Menüs, Portale. 20.12.2026: "Ruhiger Urwald" (eigenes Lied, Schleife 36 s), vom Nutzer ausgewählt
	battleMusic = { id = "rbxassetid://96444865274930", group = "music", volume = 0.5, looped = true }, -- solange InBattle = true (APM "Battle Action") -- 21.12.2026: eigener Upload (ElevenLabs), vorher 1839465913

	-- Menü --------------------------------------------------------------
	click = { id = "rbxassetid://97090560838748", volume = 0.1, cooldown = 0.05 }, -- jeder Knopf (UI/Kit selbst, alle anderen über Sounds.autoClick); 22.12.2026 Mausklick des Nutzers, auf seinen Wunsch viel leiser (vorher 0.4)
	menuOpen = { id = "rbxassetid://120313378726672", volume = 0.12, cooldown = 0.15 }, -- Reserve: feine Blase beim Öffnen eines Fensters (ElevenLabs, 03_bubble_3.wav). Einschalten: UIStyle/Theme.sounds.open = "menuOpen" und click leer
	timeTick = { id = "rbxassetid://110948579458469", volume = 0.4, cooldown = 0.05 }, -- Zeitreise: Uhr tickt immer schneller (TimeMachineController/Reise), früher Platz "click"
	purchase = { id = "rbxassetid://4841058426", volume = 0.7 }, -- Kauf erfolgreich (Monetization.PurchaseResult) (CashRegister)
	error = { id = "rbxassetid://9119592127", volume = 0.3, cooldown = 0.3, maxSeconds = 0.4, fadeSeconds = 0.1 }, -- Fehler / Kauf fehlgeschlagen / Hinweis "geht nicht" (PSE Static Rough 17, kurzes Brummen)
	levelUp = { id = "rbxassetid://72113358333237", volume = 0.7, cooldown = 0.5 }, -- Level-Aufstieg eines Dinos (Leveling.LevelUp) (W18_Level_Up_Fanfare)
	fossilize = { id = "rbxassetid://9118693444", volume = 0.7 }, -- Dino fossilisiert (PSE Rocks Tumble 1)
	sell = { id = "rbxassetid://134810204798705", volume = 0.6, cooldown = 0.2 }, -- Dino verkauft (Inventory.Notice "sold") (Cash Register)
	-- Spielzeit-Belohnungen (PlaytimeController, fast-paced 07.12.2026)
	playtimeReady = { id = "rbxassetid://79262913351811", group = "sfx", volume = 0.6, cooldown = 1 }, -- Belohnung ist bereit (Tischglocke "Elevator Bell") -- 21.12.2026: eigener Upload (ElevenLabs), vorher 3270235822
	playtimeClaim = { id = "rbxassetid://9113849492", group = "sfx", volume = 0.7, cooldown = 0.3 }, -- Belohnung abgeholt (PSE Coins Or Keys Jingle 6, wie reward)
	-- Rebirth und Welten (07.12.2026, MenuController/Windows/Rebirth.luau, MenuController/RebirthFx.luau, Zieh-UI)
	-- 15.12.2026 (Wunsch des Nutzers: beim Öffnen kam eine riesige Musik): aus. Vorher rbxassetid://1846631123 (APM "Effect Cue 6")
	rebirthOpen = { id = "", volume = 0.6, cooldown = 0.5 }, -- Rebirth-Fenster öffnet sich
	rebirthCharge = { id = "", volume = 0.7, cooldown = 0.2 }, -- Bestätigung: Knopf wird gehalten (Aufladen, stoppt beim Loslassen); noch nirgends abgespielt
	rebirthDone = { id = "rbxassetid://9042409054", volume = 0.9 }, -- Rebirth ausgeführt (Vollbild-Effekt, Rebirth.Done) (APM "Day Of The Election" Fanfare Sting 2)
	worldUnlock = { id = "rbxassetid://123596991076436", volume = 0.8, cooldown = 1 }, -- neue Welt offen (Rebirth.WorldUnlocked) (APM "Daily Affirmation" Mnemonic 1) -- 21.12.2026: eigener Upload (ElevenLabs), vorher 9048749902
	portalLocked = { id = "rbxassetid://97634084041935", volume = 0.5, cooldown = 0.5, maxSeconds = 1.2, fadeSeconds = 0.3 }, -- gesperrtes Portal benutzt (Portal-Fenster, Draw.Notice portalLocked) (PSE Security Gate 2, Gitter rattelt) -- 21.12.2026: eigener Upload (ElevenLabs), vorher 9118900629
	-- Shop und Server-Käufe (Shop-Ausbau 08.12.2026, Config/Monetization.sounds)
	shopOpen = { id = "rbxassetid://98282044698482", volume = 0.5, cooldown = 0.5 }, -- Shop-Fenster öffnet sich (Music_Box_C5) -- 21.12.2026: eigener Upload (ElevenLabs), vorher 135981601111209
	-- 16.12.2026: statt APM "Cartoon Time 3" (rbxassetid://1844278029) der kurze Pop
	serverLuckAnnounce = { id = "rbxassetid://72264591133889", volume = 0.7, cooldown = 2 }, -- Banner "X hat Server-Glück gekauft!" (alle im Server) (APM "Cartoon Time 3" Link 2)
	meteorFall = { id = "rbxassetid://116150406781332", volume = 0.9, maxSeconds = 1.7, fadeSeconds = 0.35 }, -- Meteor im Anflug (Pfeifen, alle im Server) (Falling whistle sound effect)
	meteorImpact = { id = "rbxassetid://94544146032938", volume = 1, reverb = 3.5 }, -- Meteor-Einschlag (Explosion, Kamera wackelt); 22.12.2026 Wahl des Nutzers: Einschlag A (ElevenLabs), vorher 9114362615
	dinoPetrify = { id = "rbxassetid://9118692384", volume = 0.6, cooldown = 1 }, -- Dinos werden zu Stein / fallen um (PSE Rocks Movement 5)
	dinoRevive = { id = "rbxassetid://87372297282566", volume = 0.6, cooldown = 1 }, -- Dinos stehen wieder auf (Magic Spell 3)
	boostStart = { id = "rbxassetid://114147296286287", volume = 0.6, cooldown = 0.5 }, -- eigener Boost beginnt (Trank, Max-Glück, Server-Glück) (Se_spell_03)
	boostEnd = { id = "rbxassetid://131378858942073", volume = 0.5, cooldown = 0.5 }, -- eigener Boost ist abgelaufen (NightVision_Off)

	-- Kampf (IDs 11.12.2026, Quelle in Klammern; PSE = Pro Sound Effects) --------------------------------
	hit = { id = "rbxassetid://9113572282", volume = 0.45, cooldown = 0.07, pitchVariation = 0.08 }, -- normaler Treffer (PSE Boxing Hits 10)
	hitSpecial = { id = "rbxassetid://9114360785", volume = 0.7, cooldown = 0.1, pitchVariation = 0.05 }, -- Spezial-/Super-Einschlag (PSE Explosion Impacts 1)
	ko = { id = "rbxassetid://106497612204397", volume = 0.8, cooldown = 0.2 }, -- Dino K.O. (PSE Explosion Impacts 2, dumpf) -- 21.12.2026: eigener Upload (ElevenLabs), vorher 9114360994
	block = { id = "rbxassetid://9125819216", volume = 0.7 }, -- Block gelungen (PSE Robot Impact Metal Clangs)
	blockFail = { id = "rbxassetid://126978446770170", volume = 0.45 }, -- Block zu früh / zu spät (PSE Pan Drop, scheppert) -- 21.12.2026: eigener Upload (ElevenLabs), vorher 9117197322
	blockWarning = { id = "rbxassetid://90279464325430", volume = 0.6, cooldown = 0.3 }, -- Vorwarnung: gleich kommt eine Spezial (alarm_beep_warning_01)
	comboPerfect = { id = "rbxassetid://18913132985", volume = 0.6, pitchVariation = 0.03 }, -- Kombo-Kreis "Perfekt" (Coin Ting SFX)
	presentPickup = { id = "rbxassetid://74667080601171", volume = 0.6, pitchVariation = 0.02, cooldown = 0 }, -- Geschenk eingesammelt: sauberes Kling ohne Klappern (22.12.2026, 75_geschenk_kling.wav)
	comboGood = { id = "rbxassetid://90935539711491", volume = 0.5, pitchVariation = 0.03 }, -- Kombo-Kreis "Gut" (Hitsound 7) -- 21.12.2026: eigener Upload (ElevenLabs), vorher 97138601950493
	comboMiss = { id = "rbxassetid://9126283272", volume = 0.4 }, -- Kombo-Kreis "Verpasst" (PSE Wood Swish Ruler Whoosh 13)
	superReady = { id = "rbxassetid://137923550884440", volume = 0.6, cooldown = 1 }, -- eigene Super-Leiste voll (Complete_Epic)
	super = { id = "rbxassetid://9125959352", volume = 0.8, cooldown = 0.5 }, -- Super wird ausgelöst (PSE Slowed Whip Swishes Whomping Whoosh)
	victory = { id = "rbxassetid://1837769150", volume = 0.8 }, -- Sieg (APM "High Score" sting)
	defeat = { id = "rbxassetid://9044413402", volume = 0.6, maxSeconds = 3, fadeSeconds = 0.6 }, -- Niederlage (APM "Depths of Grief" Sting B, 10,4 s; seit 11.12.2026 auf 3 s gekürzt, vor der Lobby-Musik)
	reward = { id = "rbxassetid://9113849492", volume = 0.6 }, -- Ergebnisbildschirm mit Belohnung (PSE Coins Or Keys Jingle 6)
	-- Kampf, neue Plätze 11.12.2026 (BattleUIController, Hud, ComboView) ------------------------------
	battleStart = { id = "rbxassetid://9114630450", volume = 0.5, cooldown = 2 }, -- Kampfbeginn nach dem Countdown (PSE Gong Hit Resonant Trail 3)
	dinoEnter = { id = "rbxassetid://9113980319", volume = 0.5, cooldown = 0.4, pitchVariation = 0.1 }, -- Dino kommt ins Feld (PSE Creature Roar Growl 1, 3,1 s; Growl 4 war nur 0,1 s)
	blockPerfect = { id = "rbxassetid://85343009717356", volume = 0.7 }, -- "Perfekt geblockt" zusätzlich zu block (VC spin chime 4)
	crit = { id = "rbxassetid://9113520887", volume = 0.7, cooldown = 0.1, pitchVariation = 0.06 }, -- kritischer Treffer, zusätzlich zu hit (PSE Body Hit Rubber Glove 7)
	dodge = { id = "rbxassetid://9126283592", volume = 0.5, cooldown = 0.1, pitchVariation = 0.08 }, -- Angriff ausgewichen (PSE Wood Swish Ruler Whoosh 17)
	heal = { id = "rbxassetid://77566342592571", volume = 0.5, cooldown = 0.3 }, -- Heilung (magical UI)
	statusBad = { id = "rbxassetid://9125498766", volume = 0.45, cooldown = 0.4 }, -- Gift, Brand, Blutung, Betäubung, Schwächung (PSE Bubbling Liquid Gurgle)
	statusGood = { id = "rbxassetid://133457364311560", volume = 0.5, cooldown = 0.4 }, -- Schild, Stärkung, Wut, Team-Bonus (Upgradee)
	enrage = { id = "rbxassetid://9113980319", volume = 0.8, cooldown = 2 }, -- Boss wird wütend (gleiches Brüllen, BattleUIController spielt es mit pitch 0.7 tiefer)
	specialWindup = { id = "rbxassetid://9120718279", volume = 0.55, cooldown = 0.3 }, -- Ausholen vor einer Spezial (PSE Whoosh Fast Swish By 1)
	comboAppear = { id = "rbxassetid://112438902160302", volume = 0.3, cooldown = 0.05, pitchVariation = 0.04 }, -- Kombo-Kreis erscheint (MIDI Vibraphone C5, MIT)
	lowHp = { id = "rbxassetid://92237781283224", volume = 0.5, cooldown = 5 }, -- eigener Dino unter lowHpShare Leben (heartbeat sfx fixed)

	-- Zieh-UI (DrawUIController, gleiche Schlüssel wie früher in DrawUIController/Settings.luau) -----
	flip = { id = "rbxassetid://86421556030596" }, -- Karte dreht sich (UnoSfx_Play, Kenney CC0)
	-- Ei-Kino 11.12.2026 (DrawUIController/EggShow): Creator Store, nicht probegehört
	eggCrack = { id = "rbxassetid://9113959343", volume = 0.8, pitchVariation = 0.08 }, -- Riss im Ei (PSE Crack Egg Crunchy 11)
	eggHatch = { id = "rbxassetid://9113959542", volume = 1, maxSeconds = 1.2, fadeSeconds = 0.3 }, -- Schale zerspringt (PSE Crack Egg Crunchy 13)
	whoosh = { id = "rbxassetid://9125648149", volume = 0.8, pitchVariation = 0.06 }, -- Kamera-Zoom "wusch" (PSE Magic Zoom Up Sharp Tubular Whoosh 8)
	-- Ei-Kino 2. Runde (Stufen-System EggShow.TIERS): Creator Store, nicht probegehört
	eggImpact = { id = "rbxassetid://100622884640901", volume = 1, maxSeconds = 1.6, fadeSeconds = 0.5 }, -- Aufplatzen: Bass-Schlag mit Grollen ("soft explosion then a rumble 5", Zelgraz)
	eggSparkle = { id = "rbxassetid://138190748214493", volume = 0.6, pitchVariation = 0.05 }, -- Funkeln nach dem Aufplatzen ("gold magic", Duckzrulz55)
	bannerPop = { id = "rbxassetid://72264591133889", volume = 0.7, pitchVariation = 0.04 }, -- Name und Seltenheits-Band poppen auf ("ui-pop-sound", BIushney)
	uncommon = { id = "rbxassetid://72644163309528" }, -- Ungewöhnlich: Leuchten (Glockenspiel C6)
	rareBeam = { id = "rbxassetid://6465177026" }, -- Selten: "Blauer Strahl mit Sound" (ShieldActivate)
	epicThunder = { id = "rbxassetid://95410087861011" }, -- Episch: Donner (heavy thunder, no copyright)
	legendaryRoar = { id = "rbxassetid://9113980319" }, -- Legendär: "Brüllen" (PSE Creature Roar Growl 1, wie dinoEnter)
	legendaryChoir = { id = "rbxassetid://93480931522119" }, -- Legendär: Chor / Goldstrahl (Heaven Choir 2)
	mythicRumble = { id = "rbxassetid://9113223222" }, -- Mythisch: Grollen, Himmel wird rot (PSE Avalanche Rumble 15)
	mythicImpact = { id = "rbxassetid://9114362615" }, -- Mythisch: Meteor-Einschlag (PSE Explosions 1, wie meteorImpact)
	secretRise = { id = "rbxassetid://140436627117394" }, -- Secret: Regenbogen steigt auf (nach der Stille) (holy2)
	variant = { id = "rbxassetid://3199238931" }, -- Variante (Gold, Diamond, Shadow, Neon) (Pick_up_gem)
	variantRare = { id = "rbxassetid://98423348931022" }, -- seltene Variante (ab Episch) (StackyAssets Crystal Grow)
	-- 16.12.2026 (Wunsch des Nutzers: "hässliche Musik" bei legendär/mythisch und beim Meteor-Ei): statt APM-Musik
	-- "Spinning Around" (rbxassetid://1839881844) nur noch der kurze Pop wie bannerPop
	announce = { id = "rbxassetid://72264591133889", volume = 0.6 }, -- Server-Ansage (Banner) ("ui-pop-sound", BIushney)
	announceSecret = { id = "rbxassetid://9042410252" }, -- Server-Ansage Secret (APM "Global Bulletin" Sting 6)

	-- 22.12.2026: Countdown vor Boss und Meteor (Config/CountdownSounds)
	bossCountdown = { id = "rbxassetid://126577703603048", volume = 1, cooldown = 2 }, -- Stimme "3, 2, 1, Fight!" (ElevenLabs, 73_boss_321fight.wav)
	meteorCountdown = { id = "rbxassetid://136022412305252", volume = 0.8, cooldown = 2 }, -- fünf gleiche Pieptöne, der letzte klingt aus (74_meteor_piep5.wav)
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
