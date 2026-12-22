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
	{ minutes = 5, kind = "Coins", amount = 1250, petSeconds = 60, label = "Coins" },
	-- 19.12.2026 (Wunsch des Nutzers): alle Mengen halbiert (Münzen, Fossilien, Triple Open 30 -> 15 Min.)
	-- Feste Chancen 10.12.2026 (Nutzer: nur gekauftes Glück wirkt): Gratis-Glückstränke 10/25 Min. -> Münzen
	{ minutes = 10, kind = "Coins", amount = 2500, petSeconds = 100, label = "Coins" },
	{ minutes = 15, kind = "Currency", amount = 25, label = "25 fossils" },
	{ minutes = 20, kind = "Coins", amount = 3750, petSeconds = 150, label = "More coins" },
	{ minutes = 25, kind = "Coins", amount = 7500, petSeconds = 300, label = "Lots of coins" },
	{ minutes = 30, kind = "Boost", passKey = "TripleOpen", seconds = 15 * 60, label = "Triple Open free (15 min)" },
	{ minutes = 60, kind = "SessionPass", big = true, label = "Season Pass (until you leave the server)" },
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
	-- 16.12.2026 (Wunsch des Nutzers): + "SeasonPassPremium" = Saison-Pass Premium bis Sitzungsende
	-- (Abgeholtes bleibt, offene Premium-Stufen sind danach wieder gesperrt; SeasonPassService)
	-- 22.12.2026 (Wunsch des Nutzers): bei 60 Minuten gibt es immer den Season Pass, kein Zufall mehr
	pool = { "SeasonPassPremium" },
	fallbackAmount = 250,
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
	title = "Playtime Rewards",
	next = "Next: {label}",
	nextIn = "in {time}",
	nextReady = "ready soon …",
	paused = "Paused – move!",
	-- Welle E 08.12.2026: pro Sitzung, kein Tageswechsel mehr. newDayIn leer, damit die alte Leiste keinen
	-- falschen Countdown zeigt (State.dayEndsIn fällt weg); allDone wie allDoneSession.
	allDone = "All rewards of this session claimed!",
	newDayIn = "",
	--- {done} = verdiente Belohnungen des Tages (abgeholt + bereit), {total} = alle.
	progress = "{done} / {total}",
	claim = "Claim",
	claimCount = "Claim ({count})",
	mailbox = "Abhol-Fach: {count}",
	ready = "Reward ready: {label}",
	--- 12.12.2026: grosses Banner oben, wenn eine Belohnung bereit wird (PlaytimeController, Band "announce").
	bannerTitle = "REWARD READY!",
	bannerBody = "{label}",
	bannerBodyMany = "{count} rewards for you",
	bannerClaim = "CLAIM!",
	gotDino = "{label}: {name}",
	gotDinoNew = "{label}: {name} – new in the index!",
	gotPotion = "{name}: +{minutes} min",
	gotBoost = "{name} free: +{minutes} min",
	gotBoostOwned = "{name}: +{minutes} min (game pass already active)",
	gotCurrency = "+{amount} {currency}",
	gotPerk = "{name} is yours forever!",
	--- Name eines Glückstranks in Meldungen (andere Trank-IDs: die ID selbst).
	potionName = "Luck Potion",
	mailboxLabel = "Mailbox",
	toMailbox = "Inventory full: {label} is in the mailbox.",
	movedToMailbox = "Unclaimed rewards from yesterday are in the mailbox.",
	newDay = "New day: playtime rewards start again.",
	mailboxFull = "Inventory and mailbox are full. Make space in your inventory.",
	inventoryFull = "Inventory full. Make space, then you can empty the mailbox.",
	notReady = "This reward is not ready yet.",
	alreadyClaimed = "Already claimed.",
	nothing = "Nothing to claim right now.",
	failed = "Claiming failed. Please try again later.",
	notLoaded = "Save is still loading …",
	disabled = "Playtime rewards are off right now.",
	tooFast = "Not so fast.",
	invalid = "Invalid request.",
	-- Münzen-Wirtschaft 08.12.2026: Meilensteine über alle Tage (milestones)
	milestoneNext = "{label} in {time}",
	milestoneGot = "Freigeschaltet: {label}!",
	-- Eier statt Packs 09.12.2026: Auto Open kauft ein Ei automatisch (kein Portal-Fenster mehr)
	autoOpenUnlocked = "Auto Open is now unlocked forever. Turn it on at the egg.",
	-- Welle E 08.12.2026: Sitzung, Münzen, Sitzungs-Pass, Alle überspringen
	sessionTitle = "Playtime in this session",
	allDoneSession = "All rewards of this session claimed!",
	newSession = "New session: playtime rewards start again.",
	movedToMailboxSession = "Unclaimed rewards from the last session are in the mailbox.",
	gotCoins = "+{amount} coins",
	gotSessionPass = "{name} free until you leave the server!",
	gotSessionPassFallback = "You already have the Season Pass! Instead: +{amount} {currency}",
	sessionPassActive = "{name} (Sitzung)",
	sessionPassLost = "The session pass only works on the server where you claim it.",
	skipAllLabel = "Skip all",
	skipAllPrice = "{price} R$",
	skipAllDone = "All playtime rewards of this session are ready!",
	skipAllNotNeeded = "All rewards of this session are already ready.",
	skipAllDisabled = "Skip all is not available right now.",
	--- Status der Felder (Referenz: Abgeholt orange, Abholen grün, Countdown grau, Gesperrt rot)
	statusClaimed = "Abgeholt",
	statusReady = "Claim",
	statusLocked = "Locked",
	-- 13.12.2026 (Wunsch des Nutzers): Login-Serie (tägliche Belohnungen)
	windowTitle = "Rewards",
	tabPlaytime = "Spielzeit",
	tabDaily = "Daily",
	dailyTitle = "Daily Rewards",
	dailyDay = "TAG {day}",
	dailyStreak = "Streak: {days} days",
	dailyStreakOne = "Streak: 1 day",
	dailyNewIn = "Next reward in {time}",
	dailyHint = "Come back every day! If you miss a day, the streak starts again at day 1.",
	dailyHintShort = "Come back every day!", -- Handy: der lange Satz wäre dort unlesbar klein
	dailyReady = "Daily reward · Day {day}",
	dailyAlready = "Already claimed today. Come back tomorrow!",
	dailyDone = "Morgen",
	--- unter dem Dino-Bild: die Art ist zufällig, das Bild zeigt eine mögliche
	dailyRandomDino = "random species",
	dailyRandomDragon = "for the dragon world",
	--- 22.12.2026: das Inventar zeigt nur Tiere der eigenen Welt, darum steht dabei, wo ein Tier der anderen Welt wartet
	waitsDragon = "waits for you in the dragon world",
	waitsDino = "waits for you in the dino world",
}

--- 13.12.2026 (Wunsch des Nutzers): Login-Serie. Eine Belohnung pro Tag (UTC-Tag, Wechsel um 01:00 Winterzeit
--- Schweiz), 7 Tage im Kreis. Wer einen Tag auslässt, beginnt wieder bei Tag 1. Gleiche Arten (`kind`) wie oben, aber
--- ohne `minutes`; der Gamepass "Spielzeit ×2" wirkt hier nicht. `big` = grosses Regenbogen-Feld (Tag 7).
--- Belohnungen OFFEN (Platzhalter, vom Nutzer noch festzulegen). Fenster: oben Spielzeit, unten diese Reihe.
PlaytimeRewards.daily = {
	enabled = true,
	rewards = {
		{ kind = "Coins", amount = 5000, petSeconds = 300, label = "Coins" },
		{ kind = "Currency", amount = 75, label = "75 fossils" },
		{ kind = "Boost", passKey = "TripleOpen", seconds = 30 * 60, label = "Triple Open free (30 min)" },
		{ kind = "Coins", amount = 15000, petSeconds = 900, label = "Lots of coins" },
		-- 22.12.2026 (Wunsch des Nutzers): Tag 5 Rainbow Mythic Dino, Tag 7 Rainbow Mythic Drache; best = aus dem höchsten
		-- offenen Zeitalter, dragon = Drache aus dem höchsten offenen Tempel
		{ kind = "Dino", rarity = "Mythic", variant = "Rainbow", best = true, label = "Rainbow Mythic dino" },
		{ kind = "Currency", amount = 200, label = "200 fossils" },
		{ kind = "Dino", rarity = "Mythic", variant = "Rainbow", best = true, dragon = true, big = true, label = "Rainbow Mythic dragon" },
	},
}

return PlaytimeRewards
