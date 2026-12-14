--!strict
--[[
	PlaytimeRewards.luau – Spielzeit-Belohnungen (Designer-Entscheid "fast-paced", 07.12.2026).

	Wird NICHT in Config/init.luau eingetragen (Ordnerregel). Direkt laden:

	    local PlaytimeRewards = require(game:GetService("ReplicatedStorage").Shared.Config.PlaytimeRewards)

	Regeln (Server entscheidet alles, Doku: docs/systeme/PlaytimeRewards.md):
	- Welle E 08.12.2026 (NEUBAU_ENTSCHEIDE.md "Spielzeit-Belohnungen", ersetzt die UTC-Tag-Stufen): Die Zeit
	  zählt PRO SERVER-SITZUNG, gemessen vom Server. Nach `minutes` Minuten AKTIVER Spielzeit in der Sitzung gibt
	  es je eine Belohnung. Aktiv = Eingabe oder Bewegung in den letzten `afkSeconds` Sekunden.
	- Schutz gegen Rejoin-Farm (`session.resumeSeconds`): Wer innerhalb dieser Zeit wieder beitritt (auch auf
	  einem anderen Server), macht in DERSELBEN Sitzung weiter (Sekunden und Abgeholtes bleiben). Erst nach
	  längerer Pause beginnt eine neue Sitzung bei 0. Verdiente, nicht abgeholte Belohnungen der alten Sitzung
	  kommen dann ins Abhol-Fach (ausser dem Sitzungs-Pass, der gilt nur auf dem Server, auf dem man ihn holt).
	- Belohnungen werden abgeholt (Knopf "Abholen"). Nichts geht verloren: Dinos, die wegen vollem
	  Inventar nicht passen, liegen im Abhol-Fach, bis Platz frei ist.
	- Die Simulation (tools/sim/progression.py) liest `rewards` direkt aus dieser Datei. Nur Zahlen, Texte
	  und Tabellen-Literale verwenden (keine Funktionsaufrufe in `rewards`).

	Arten (`kind`):
	- "Coins"     Münzen (Hauptwährung): `amount` oder `petSeconds` × Pet-Münzen/s des Spielers
	              (CompanionService.getCoinsPerSecond), der grössere Wert. So bleibt die Belohnung später spürbar.
	- "Dino"      zufällige Art der Seltenheit `rarity` aus den offenen Zonen, Variante None, Level 1.
	- "Potion"    Glückstrank: `seconds` Wirkzeit auf `potionId` (Standard Luck.potion.id), sofort aktiv
	              (Data.addPotionTime). Läuft schon einer, verlängert sich die Zeit.
	- "Currency"  `amount` Zweitwährung (Fossilien).
	- "Boost"     Gratis-Gamepass AUF ZEIT: wirkt `seconds` lang wie der Gamepass `passKey`
	              ("Luck2x", "FastOpen", "AutoOpen" oder "TripleOpen", Schlüssel aus Monetization.luau). Kein echter Besitz:
	              gespeichert als Trank-Eintrag `boostPotionPrefix .. passKey` (profile.potions, expiresAt).
	- "SessionPass" Welle E: zufälliger Gamepass aus `sessionPass.pool`, den der Spieler NICHT besitzt. Gilt bis
	              zum Verlassen des Servers (MonetizationService, nur im Arbeitsspeicher, nie gespeichert, nicht
	              handelbar, kein Abhol-Fach). Besitzt er alle: `sessionPass.fallbackAmount` Fossilien.
]]

export type Reward = {
	--- Aktive Spielminuten des Tages, ab denen die Belohnung abholbar ist.
	minutes: number,
	kind: string,
	rarity: string?,
	potionId: string?,
	passKey: string?,
	seconds: number?,
	amount: number?,
	--- Welle E 08.12.2026: "Coins": so viele Sekunden Pet-Einkommen, wenn das mehr ist als amount.
	petSeconds: number?,
	--- Welle E 08.12.2026: grosses Feld ("OP") in der Leiste.
	big: boolean?,
	--- Kurzer Text für Leiste und Meldung (Deutsch).
	label: string,
}

local PlaytimeRewards = {}

--- An/aus (false = keine Zählung, keine Leiste).
PlaytimeRewards.enabled = true

--- Belohnungen, aufsteigend nach `minutes`. Welle E 08.12.2026: Tabelle aus NEUBAU_ENTSCHEIDE.md (pro Sitzung).
--- Vorher (UTC-Tag): 3 Selten, 5 Trank 30 Min., 10 Episch, 15 100 Fossilien, 20 2× Glück 15 Min., 25 300 Fossilien,
--- 30 Legendär. Mengen OFFEN, Standard aus der Simulation (docs/balancing.md 22).
--- Fossilien bei 15 Min.: 50 statt 100. Der Rebirth-Preis in Fossilien bestimmt das Tempo (Fossilien nur aus
--- Kämpfen, ca. 13 pro Spielminute); mit 100 wäre der 2. Durchgang kürzer als der 1. (Simulation: 12 -> 10 Min.).
PlaytimeRewards.rewards = {
	{ minutes = 5, kind = "Coins", amount = 2500, petSeconds = 120, label = "Münzen" },
	-- Feste Chancen 10.12.2026 (Nutzer: nur gekauftes Glück wirkt): Gratis-Glückstränke 10/25 Min. -> Münzen
	{ minutes = 10, kind = "Coins", amount = 5000, petSeconds = 200, label = "Münzen" },
	{ minutes = 15, kind = "Currency", amount = 50, label = "50 Fossilien" },
	{ minutes = 20, kind = "Coins", amount = 7500, petSeconds = 300, label = "Mehr Münzen" },
	{ minutes = 25, kind = "Coins", amount = 15000, petSeconds = 600, label = "Viele Münzen" },
	{ minutes = 30, kind = "Boost", passKey = "TripleOpen", seconds = 30 * 60, label = "Triple Open gratis (30 Min.)" },
	{ minutes = 60, kind = "SessionPass", big = true, label = "Zufälliger Gamepass (bis du den Server verlässt)" },
} :: { Reward }

--- Münzen-Wirtschaft 08.12.2026 (Designer): einmalige Meilensteine nach AKTIVER Spielzeit über ALLE Tage zusammen
--- (profile.playtime.total, nicht pro Tag). Werden automatisch vergeben, sobald erreicht (kein Abholen nötig, nichts
--- kann verloren gehen). Art "Unlock": dauerhafte Freischaltung `unlock` im Profil (profile.unlocks, KEIN
--- Gamepass-Besitz, bleibt beim Rebirth). "AutoOpen" schaltet die Auto-Open-Wirkung frei (DrawService; seit
--- 09.12.2026 = Auto-Kauf eines Eis). OFFEN.
export type Milestone = {
	id: string,
	--- Aktive Spielminuten über alle Tage.
	minutes: number,
	kind: string,
	unlock: string?,
	label: string,
}

--- Welle E 08.12.2026: LEER. Die neue Tabelle gibt "Auto Open 30 Minuten gratis" pro Sitzung (rewards, 30 Min.);
--- ein "Auto-Ziehen für immer" nach 60 Min. würde diese Belohnung entwerten. Schon vergebene Freischaltungen
--- (profile.unlocks.AutoOpen) bleiben gültig (DrawService). Vorher:
---     { id = "AutoOpen", minutes = 60, kind = "Unlock", unlock = "AutoOpen", label = "Auto-Ziehen gratis (für immer)" }
--- OFFEN (docs/systeme/PlaytimeRewards.md).
PlaytimeRewards.milestones = {} :: { Milestone }

--- Welle E 08.12.2026: Sitzung (pro Server-Sitzung, Schutz gegen Rejoin-Farm, docs/systeme/Sicherheit.md).
---   resumeSeconds  Wer innerhalb so vieler Sekunden nach dem letzten Speichern der Spielzeit wieder beitritt (auch
---                  auf einem anderen Server), macht in derselben Sitzung weiter. 0 = jeder Beitritt ist eine neue
---                  Sitzung (Rejoin-Farm möglich, nicht empfohlen). OFFEN, Standard 30 Min.
---   maxSeconds     Deckel der gezählten Sekunden einer Sitzung (Schutz, mindestens die letzte Stufe).
PlaytimeRewards.session = {
	resumeSeconds = 30 * 60,
	maxSeconds = 24 * 60 * 60,
}

--- Welle E 08.12.2026: Sitzungs-Pass (Art "SessionPass", 60 Min., grosses Feld "OP").
---   pool            Gamepass-Schlüssel (Monetization.gamepasses), aus denen gewürfelt wird (gleich wahrscheinlich).
---                   Nur Pässe, die der Spieler NICHT besitzt und die keine dauerhafte Wirkung im Spielstand haben
---                   (Inventar-/Pet-Plätze fehlen absichtlich, "Spielzeit ×2" wirkt nach 60 Min. nicht mehr, VIP-Lounge
---                   gehört zum Lobby-Neubau).
---   fallbackAmount  Fossilien, wenn der Spieler alle Pässe aus dem Pool besitzt.
PlaytimeRewards.sessionPass = {
	-- Feste Chancen 10.12.2026: ohne Luck2x/Luck3x (Gratis-Glück gibt es nicht mehr)
	pool = { "TripleOpen", "AutoOpen", "FastOpen", "DoubleFossils", "DoubleXp", "RebirthDiscount" },
	fallbackAmount = 500,
}

--- Welle E 08.12.2026: "Alle überspringen" (Robux, Produkt Monetization "PlaytimeSkipAll", Platzhalter-ID 0). Setzt die
--- Sitzung auf die letzte Stufe: alle Belohnungen sind sofort abholbar (auch der Sitzungs-Pass).
PlaytimeRewards.skipAll = {
	enabled = true,
	productKey = "PlaytimeSkipAll",
}

--- VERALTET seit Welle E 08.12.2026 (Sitzung statt UTC-Tag). Bleibt nur, damit alte Leser nicht brechen.
PlaytimeRewards.dayLengthSeconds = 86400

--- Spielzeit zählt nur, wenn die letzte Eingabe/Bewegung höchstens so lange her ist (AFK-Erkennung, grob).
PlaytimeRewards.afkSeconds = 5 * 60

--- Präfix der Trank-ID für Zeit-Boosts (z. B. "Boost_Luck2x"). Nur Buchstaben, Ziffern, Unterstrich.
PlaytimeRewards.boostPotionPrefix = "Boost_"

--- Gamepass-Schlüssel, die als Zeit-Boost erlaubt sind.
--- Welle E 08.12.2026: "AutoOpen" dazu (Auto Open 30 Min. gratis, DrawService wertet den Eintrag wie den Pass).
--- Welle F 09.12.2026: "TripleOpen" dazu (Triple Open 30 Min. gratis, 3 Eier auf einmal).
PlaytimeRewards.allowedBoostPasses = { "Luck2x", "FastOpen", "AutoOpen", "TripleOpen" }

--- Höchstens so viele Einträge im Abhol-Fach (Schutz; volle Fächer nehmen nichts mehr an, ältere bleiben).
PlaytimeRewards.mailboxMax = 50

--- Trank-ID des Glückstranks, falls eine Belohnung keine `potionId` nennt (= Luck.potion.id).
PlaytimeRewards.defaultPotionId = "LuckPotion"

---------------------------------------------------------------------------
-- Ergänzt von PlaytimeService/PlaytimeController (fast-paced 07.12.2026): Intervalle, Anzeige, Texte.
-- OFFEN, Standardwerte. Der Block `rewards` oben bleibt unverändert (Simulation).
---------------------------------------------------------------------------

--- Server: so oft wird gezählt (Sekunden). Ein Takt zählt höchstens `maxTickSeconds` (Server-Hänger).
PlaytimeRewards.tickSeconds = 1
PlaytimeRewards.maxTickSeconds = 5

--- Server: so oft werden die gezählten Sekunden per Data.update ins Profil geschrieben (Sekunden).
--- Zusätzlich beim Abholen und beim Verlassen (ProfileReleasing). Verlust bei Absturz: höchstens so viel
--- plus das Autosave-Intervall des Spielstands.
PlaytimeRewards.saveIntervalSeconds = 30

--- Server: so oft bekommt der Client den Stand auch ohne Änderung (Abgleich des Countdowns, Sekunden).
PlaytimeRewards.stateSyncSeconds = 30

--- Server: Bewegungs-Prüfung des HumanoidRootPart alle `movementCheckSeconds` Sekunden. Weiter als
--- `movementMinStuds` bewegt = aktiv.
PlaytimeRewards.movementCheckSeconds = 5
PlaytimeRewards.movementMinStuds = 2

--- Client: Eingaben höchstens so oft melden (Sekunden, Remote Playtime.Activity).
PlaytimeRewards.activityReportSeconds = 20
--- Server: erlaubte Activity-Meldungen pro Sekunde (Net.rateLimit; 0.1 = eine alle 10 s).
PlaytimeRewards.activityRatePerSecond = 0.1
--- Server: erlaubte Claim-/GetState-Anfragen pro Sekunde (Net.rateLimit).
PlaytimeRewards.claimRatePerSecond = 2
PlaytimeRewards.getStateRatePerSecond = 2

--- Höchstwerte pro Abhol-Fach-Eintrag (Schutz; gleichartige Einträge werden zusammengelegt).
PlaytimeRewards.mailboxEntryMaxCount = 1000

--- Leiste am linken Bildschirmrand (eigenes ScreenGui, DisplayOrder im Menü-Band 10–19, siehe
--- docs/SCHNITTSTELLEN.md "DisplayOrder-Regel"). Masse in virtuellen Pixeln (Kit-Skalierung).
PlaytimeRewards.ui = {
	displayOrder = 13,
	--- Links, etwas über der Mitte: frei von HUD oben/unten (MenuController), Auto-Open-Anzeige unten links
	--- (DrawUIController/Hud), Chat oben links, Tutorial-Tafel rechts.
	anchor = Vector2.new(0, 0.5),
	position = UDim2.new(0, 12, 0.45, 0),
	width = 236,
	widthCompact = 200,
	--- Leiste ausblenden, solange ein Kit-Fenster, das Zieh-Fenster oder die Kampf-UI offen ist.
	hideWhenWindowOpen = true,
	--- Takt des lokalen Countdowns (Sekunden).
	refreshSeconds = 0.5,
}

--- Sound-Plätze in Config/Sounds.luau (SoundController.play).
PlaytimeRewards.sounds = {
	ready = "playtimeReady",
	claim = "playtimeClaim",
}

--- Texte (Deutsch). {Platzhalter} füllt der Server bzw. die Leiste.
PlaytimeRewards.texts = {
	title = "Spielzeit-Belohnungen",
	next = "Nächste: {label}",
	nextIn = "in {time}",
	nextReady = "gleich bereit …",
	paused = "Pausiert – beweg dich!",
	-- Welle E 08.12.2026: pro Sitzung, kein Tageswechsel mehr. newDayIn leer, damit die alte Leiste keinen
	-- falschen Countdown zeigt (State.dayEndsIn fällt weg); allDone wie allDoneSession.
	allDone = "Alle Belohnungen dieser Sitzung abgeholt!",
	newDayIn = "",
	--- {done} = verdiente Belohnungen des Tages (abgeholt + bereit), {total} = alle.
	progress = "{done} / {total}",
	claim = "Abholen",
	claimCount = "Abholen ({count})",
	mailbox = "Abhol-Fach: {count}",
	ready = "Belohnung bereit: {label}",
	--- 12.12.2026: grosses Banner oben, wenn eine Belohnung bereit wird (PlaytimeController, Band "announce").
	bannerTitle = "BELOHNUNG BEREIT!",
	bannerBody = "{label} wartet auf dich",
	bannerBodyMany = "{count} Belohnungen warten auf dich",
	bannerClaim = "ABHOLEN!",
	gotDino = "{label}: {name}",
	gotDinoNew = "{label}: {name} – neu im Lexikon!",
	gotPotion = "{name}: +{minutes} Min.",
	gotBoost = "{name} gratis: +{minutes} Min.",
	gotBoostOwned = "{name}: +{minutes} Min. (Gamepass schon aktiv)",
	gotCurrency = "+{amount} {currency}",
	--- Name eines Glückstranks in Meldungen (andere Trank-IDs: die ID selbst).
	potionName = "Glückstrank",
	mailboxLabel = "Abhol-Fach",
	toMailbox = "Inventar voll: {label} liegt im Abhol-Fach.",
	movedToMailbox = "Nicht abgeholte Belohnungen von gestern liegen im Abhol-Fach.",
	newDay = "Neuer Tag: Spielzeit-Belohnungen starten neu.",
	mailboxFull = "Inventar und Abhol-Fach sind voll. Mach Platz im Inventar.",
	inventoryFull = "Inventar voll. Mach Platz, dann kannst du das Abhol-Fach leeren.",
	notReady = "Diese Belohnung ist noch nicht bereit.",
	alreadyClaimed = "Schon abgeholt.",
	nothing = "Gerade nichts zum Abholen.",
	failed = "Abholen fehlgeschlagen. Bitte später nochmal.",
	notLoaded = "Spielstand lädt noch …",
	disabled = "Spielzeit-Belohnungen sind gerade aus.",
	tooFast = "Nicht so schnell.",
	invalid = "Ungültige Anfrage.",
	-- Münzen-Wirtschaft 08.12.2026: Meilensteine über alle Tage (milestones)
	milestoneNext = "{label} in {time}",
	milestoneGot = "Freigeschaltet: {label}!",
	-- Eier statt Packs 09.12.2026: Auto Open kauft ein Ei automatisch (kein Portal-Fenster mehr)
	autoOpenUnlocked = "Auto Open ist jetzt für immer frei. Schalte es am Ei ein.",
	-- Welle E 08.12.2026: Sitzung, Münzen, Sitzungs-Pass, Alle überspringen
	sessionTitle = "Spielzeit in dieser Sitzung",
	allDoneSession = "Alle Belohnungen dieser Sitzung abgeholt!",
	newSession = "Neue Sitzung: Spielzeit-Belohnungen starten neu.",
	movedToMailboxSession = "Nicht abgeholte Belohnungen der letzten Sitzung liegen im Abhol-Fach.",
	gotCoins = "+{amount} Münzen",
	gotSessionPass = "{name} gratis, bis du den Server verlässt!",
	gotSessionPassFallback = "Du hast schon alle Pässe! Dafür: +{amount} {currency}",
	sessionPassActive = "{name} (Sitzung)",
	sessionPassLost = "Der Sitzungs-Pass gilt nur auf dem Server, auf dem du ihn holst.",
	skipAllLabel = "Alle überspringen",
	skipAllPrice = "{price} R$",
	skipAllDone = "Alle Spielzeit-Belohnungen dieser Sitzung sind bereit!",
	skipAllNotNeeded = "Alle Belohnungen dieser Sitzung sind schon bereit.",
	skipAllDisabled = "Alle überspringen ist gerade nicht verfügbar.",
	--- Status der Felder (Referenz: Abgeholt orange, Abholen grün, Countdown grau, Gesperrt rot)
	statusClaimed = "Abgeholt",
	statusReady = "Abholen",
	statusLocked = "Gesperrt",
	-- 13.12.2026 (Wunsch des Nutzers): Login-Serie (tägliche Belohnungen)
	windowTitle = "Belohnungen",
	tabPlaytime = "Spielzeit",
	tabDaily = "Täglich",
	dailyTitle = "Tägliche Belohnungen",
	dailyDay = "TAG {day}",
	dailyStreak = "Serie: {days} Tage",
	dailyStreakOne = "Serie: 1 Tag",
	dailyNewIn = "Nächste Belohnung in {time}",
	dailyHint = "Komm jeden Tag! Verpasst du einen Tag, beginnt die Serie wieder bei Tag 1.",
	dailyReady = "Tägliche Belohnung (Tag {day})",
	dailyAlready = "Heute schon abgeholt. Komm morgen wieder!",
	dailyDone = "Morgen",
}

--- 13.12.2026 (Wunsch des Nutzers): Login-Serie. Eine Belohnung pro Tag (UTC-Tag, Wechsel um 01:00 Winterzeit
--- Schweiz), 7 Tage im Kreis. Wer einen Tag auslässt, beginnt wieder bei Tag 1. Gleiche Arten (`kind`) wie oben, aber
--- ohne `minutes`; der Gamepass "Spielzeit ×2" wirkt hier nicht. `big` = grosses Regenbogen-Feld (Tag 7).
--- Belohnungen OFFEN (Platzhalter, vom Nutzer noch festzulegen). Fenster: oben Spielzeit, unten diese Reihe.
PlaytimeRewards.daily = {
	enabled = true,
	rewards = {
		{ kind = "Coins", amount = 5000, petSeconds = 300, label = "Münzen" },
		{ kind = "Currency", amount = 75, label = "75 Fossilien" },
		{ kind = "Boost", passKey = "TripleOpen", seconds = 30 * 60, label = "Triple Open gratis (30 Min.)" },
		{ kind = "Coins", amount = 15000, petSeconds = 900, label = "Viele Münzen" },
		{ kind = "Dino", rarity = "Rare", label = "Seltener Dino" },
		{ kind = "Currency", amount = 200, label = "200 Fossilien" },
		{ kind = "Dino", rarity = "Legendary", big = true, label = "Legendärer Dino" },
	},
}

return PlaytimeRewards
