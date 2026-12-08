--!strict
--[[
	PlaytimeRewards.luau – Spielzeit-Belohnungen (Designer-Entscheid "fast-paced", 07.12.2026).

	Wird NICHT in Config/init.luau eingetragen (Ordnerregel). Direkt laden:

	    local PlaytimeRewards = require(game:GetService("ReplicatedStorage").Shared.Config.PlaytimeRewards)

	Regeln (Server entscheidet alles, Doku: docs/systeme/PlaytimeRewards.md):
	- Pro Spieltag (UTC-Tag, os.time() // dayLengthSeconds) gibt es nach `minutes` Minuten AKTIVER Spielzeit
	  je eine Belohnung. Aktiv = Eingabe oder Bewegung in den letzten `afkSeconds` Sekunden.
	- Der Zähler setzt sich nur beim Wechsel des UTC-Tages zurück, nicht beim Neubeitritt (sonst Rejoin-Farm).
	- Belohnungen werden abgeholt (Knopf "Abholen"). Nichts geht verloren: Dinos, die wegen vollem
	  Inventar nicht passen, liegen im Abhol-Fach, bis Platz frei ist. Nicht abgeholte Belohnungen eines
	  alten Tages kommen beim Tageswechsel ins Abhol-Fach.
	- Die Simulation (tools/sim/progression.py) liest `rewards` direkt aus dieser Datei. Nur Zahlen, Texte
	  und Tabellen-Literale verwenden (keine Funktionsaufrufe in `rewards`).

	Arten (`kind`):
	- "Dino"      zufällige Art der Seltenheit `rarity` aus allen Portalen (Config.Portals, gefiltert nach
	              Config.Limited), Variante None, Level 1.
	- "Potion"    Glückstrank: `seconds` Wirkzeit auf `potionId` (Standard Luck.potion.id), sofort aktiv
	              (Data.addPotionTime). Läuft schon einer, verlängert sich die Zeit.
	- "Currency"  `amount` Zweitwährung (Fossilien).
	- "Boost"     Gratis-Gamepass AUF ZEIT: wirkt `seconds` lang wie der Gamepass `passKey`
	              ("Luck2x" oder "FastOpen", Schlüssel aus Monetization.luau). Kein echter Besitz: gespeichert
	              als Trank-Eintrag `boostPotionPrefix .. passKey` (profile.potions, expiresAt).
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
	--- Kurzer Text für Leiste und Meldung (Deutsch).
	label: string,
}

local PlaytimeRewards = {}

--- An/aus (false = keine Zählung, keine Leiste).
PlaytimeRewards.enabled = true

--- Belohnungen, aufsteigend nach `minutes`. OFFEN, Standardwerte (docs/balancing.md 15).
PlaytimeRewards.rewards = {
	{ minutes = 3, kind = "Dino", rarity = "Rare", label = "Seltener Dino" },
	{ minutes = 5, kind = "Potion", potionId = "LuckPotion", seconds = 30 * 60, label = "Glückstrank (30 Min.)" },
	{ minutes = 10, kind = "Dino", rarity = "Epic", label = "Epischer Dino" },
	{ minutes = 15, kind = "Currency", amount = 100, label = "100 Fossilien" },
	{ minutes = 20, kind = "Boost", passKey = "Luck2x", seconds = 15 * 60, label = "2× Glück gratis (15 Min.)" },
	{ minutes = 25, kind = "Currency", amount = 300, label = "300 Fossilien" },
	{ minutes = 30, kind = "Dino", rarity = "Legendary", label = "Legendärer Dino" },
} :: { Reward }

--- Münzen-Wirtschaft 08.12.2026 (Designer): einmalige Meilensteine nach AKTIVER Spielzeit über ALLE Tage zusammen
--- (profile.playtime.total, nicht pro Tag). Werden automatisch vergeben, sobald erreicht (kein Abholen nötig, nichts
--- kann verloren gehen). Art "Unlock": dauerhafte Freischaltung `unlock` im Profil (profile.unlocks, KEIN
--- Gamepass-Besitz, bleibt beim Rebirth). "AutoOpen" schaltet die Auto-Ziehen-Wirkung frei (DrawService). OFFEN.
export type Milestone = {
	id: string,
	--- Aktive Spielminuten über alle Tage.
	minutes: number,
	kind: string,
	unlock: string?,
	label: string,
}

PlaytimeRewards.milestones = {
	{ id = "AutoOpen", minutes = 60, kind = "Unlock", unlock = "AutoOpen", label = "Auto-Ziehen gratis (für immer)" },
} :: { Milestone }

--- Länge eines Spieltags in Sekunden (UTC). Tag = os.time() // dayLengthSeconds.
PlaytimeRewards.dayLengthSeconds = 86400

--- Spielzeit zählt nur, wenn die letzte Eingabe/Bewegung höchstens so lange her ist (AFK-Erkennung, grob).
PlaytimeRewards.afkSeconds = 5 * 60

--- Präfix der Trank-ID für Zeit-Boosts (z. B. "Boost_Luck2x"). Nur Buchstaben, Ziffern, Unterstrich.
PlaytimeRewards.boostPotionPrefix = "Boost_"

--- Gamepass-Schlüssel, die als Zeit-Boost erlaubt sind.
PlaytimeRewards.allowedBoostPasses = { "Luck2x", "FastOpen" }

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
	allDone = "Alle Belohnungen für heute!",
	newDayIn = "Neue in {time}",
	--- {done} = verdiente Belohnungen des Tages (abgeholt + bereit), {total} = alle.
	progress = "{done} / {total}",
	claim = "Abholen",
	claimCount = "Abholen ({count})",
	mailbox = "Abhol-Fach: {count}",
	ready = "Belohnung bereit: {label}",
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
	autoOpenUnlocked = "Auto-Ziehen ist jetzt für immer frei. Schalte es im Portal-Fenster ein.",
}

return PlaytimeRewards
