--!strict
--[[
	Draw.luau – Ziehen: Cooldowns, Triple/Auto/Fast Open, Inventar.

	Der SERVER prüft Cooldown, Inventarplatz und Gamepass-Besitz. Der Client zeigt an.
	Chancen: siehe Rarities.luau, Variants.luau, Luck.luau.
]]

local Draw = {}

--- Gratis-Zug alle N Sekunden (Standard).
Draw.cooldownSeconds = 3

--- Fast Open (Gamepass): kürzerer Cooldown pro Zug.
Draw.fastOpenCooldownSeconds = 1

--- Der Server akzeptiert Züge minimal früher (Netzwerk-Schwankung). Sekunden.
Draw.cooldownToleranceSeconds = 0.15

--- Karten pro Zug ohne Triple Open.
Draw.cardsPerDraw = 1

--- Triple Open (Gamepass): Karten pro Zug.
Draw.tripleOpenCardsPerDraw = 3

--- true: Sind weniger Plätze frei als Karten pro Zug (Triple Open), werden so viele Karten
--- gezogen, wie Platz haben (mit Hinweis). false: Zug wird abgelehnt. Bei 0 freien Plätzen
--- wird nie gezogen.
Draw.allowPartialDraw = true

--- Ab dieser Seltenheit wird nach dem Zug sofort gespeichert (task.spawn(Data.saveNow)).
Draw.saveNowFromRarity = "Epic"

--- Wie lange der Server einen Gamepass-Besitz zwischenspeichert (Sekunden). Ein Kauf im Spiel
--- (MonetizationService.PassChanged) leert den Zwischenspeicher sofort.
Draw.passCacheSeconds = 30

--- Höchstens so viele Zieh-Anfragen pro Sekunde nimmt der Server an (Schutz gegen Spam;
--- der Cooldown gilt zusätzlich).
Draw.requestsPerSecond = 5

--- Glück-Anzeige: der Server prüft in diesem Abstand, ob sich das Glück geändert hat
--- (z. B. Trank abgelaufen), und schickt dann ein Update.
Draw.luckUpdateIntervalSeconds = 2

--- Auto Open (Gamepass): zieht automatisch weiter, auch wenn der Spieler nichts tut.
Draw.autoOpen = {
	--- Läuft nur mit Gamepass "AutoOpen" (Monetization.luau).
	requiresGamepass = true,
	--- Auto Open stoppt mit Hinweis, sobald das Inventar voll ist.
	stopWhenInventoryFull = true,
	--- Kürzeste Pause zwischen zwei automatischen Zügen (Sekunden, Schutz).
	minWaitSeconds = 0.1,
}

--- Server-Ansagen (ab Seltenheiten mit Rarities.serverAnnouncement = true).
Draw.announcements = {
	--- Mindestabstand zwischen zwei Ansagen (Sekunden). Secret kommt immer sofort.
	minIntervalSeconds = 2.5,
	--- Wie lange der Client eine Ansage zeigt (Empfehlung an die UI).
	displaySeconds = 6,
	--- Höchstens so viele Ansagen warten; danach werden die ältesten LEGENDÄREN gebündelt.
	maxQueue = 12,
	--- Ab so vielen wartenden Ansagen werden alle wartenden Legendären zu einer gebündelt.
	bundleThreshold = 4,
	--- So viele Namen nennt eine gebündelte Ansage höchstens ("… und 3 weitere").
	bundleMaxNames = 4,
	--- Vorlage gebündelt. {count}, {rarity}, {names} werden ersetzt.
	bundleTemplate = "{count} {rarity} Züge: {names}!",
	--- Vorlage für "und N weitere" am Ende einer gebündelten Namensliste.
	bundleMoreTemplate = " und {count} weitere",
	--- Mehrzahl-Wort für gebündelte Ansagen je Seltenheit.
	pluralNames = {
		Legendary = "LEGENDÄRE",
		Mythic = "MYTHISCHE",
		Secret = "SECRET",
	} :: { [string]: string },
}

--- Texte, die der Ziehdienst an den Spieler schickt (Draw.Notice). {…} wird ersetzt.
Draw.messages = {
	cooldown = "Kurz warten – das Portal lädt noch.",
	inventoryFull = "Dein Inventar ist voll! Verkaufe Dinos oder hol dir mehr Plätze.",
	partialDraw = "Inventar fast voll: nur {drawn} von {wanted} Karten gezogen.",
	invalidPortal = "Dieses Portal gibt es nicht.",
	--- Rebirth/Welten 07.12.2026: Portal noch gesperrt (Config/Worlds.luau). {portal} = Name, {luck} = Schwelle.
	portalLocked = "{portal} ist noch gesperrt. Es öffnet sich ab {luck} Glück.", -- {portal} = Etappe, z. B. "Jura II" (mega fast-paced 08.12.2026)
	notLoaded = "Dein Spielstand lädt noch. Einen Moment bitte.",
	noAutoPass = "Für Auto Open brauchst du den Gamepass «Auto Open».",
	autoStoppedFull = "Auto Open gestoppt: Dein Inventar ist voll.",
	autoStoppedPass = "Auto Open gestoppt: Gamepass fehlt.",
	autoStoppedError = "Auto Open gestoppt.",
	invalidPack = "Dieses Pack gibt es nicht.",
	insufficientFunds = "Nicht genug {currency}: Du brauchst {price}.",
	packFull = "Für dieses Pack brauchst du {count} freie Plätze.",
	tooFast = "Nicht so schnell!",
	failed = "Das hat nicht geklappt. Versuch es nochmal.",
} :: { [string]: string }


--- Inventar (Anzahl Karten, die ein Spieler halten kann). OFFEN, Standard.
--- Fehler-Runde 07.12.2026 (docs/balancing.md 13.2, Befund 9): startSlots 50 -> 100, gamepassExtraSlots 100 -> 150.
--- Bei 50 war das Inventar beim Dauerziehen alle 1,8 Min. voll. Bestehende Profile wachsen beim nächsten
--- Beitritt auf den neuen Wert (MonetizationService setzt das Ziel, Data.setInventorySlots schrumpft nie).
Draw.inventory = {
	startSlots = 100,
	--- Zusätzliche Plätze durch den Gamepass "Mehr Inventarplätze".
	gamepassExtraSlots = 150,
	--- Höchstens so viele Dinos pro Verkaufs-Anfrage (InventoryService).
	maxSellPerRequest = 500,
	--- Verkauf nach Filter: Dinos mit Level > 1 oder fossilisierte standardmässig behalten.
	sellFilterKeepLeveled = true,
	--- Inventar-Update an den Client wird so lange gesammelt (Sekunden), damit Auto Open
	--- nicht pro Karte ein ganzes Inventar schickt.
	updateDebounceSeconds = 0.3,
	--- Anfragen pro Sekunde an den InventoryService (Verkaufen, Sperren, Favorit).
	requestsPerSecond = 6,
}

--- Texte des InventoryService (Inventory.Notice). {…} wird ersetzt.
Draw.inventoryMessages = {
	sold = "{count} Dino(s) verkauft für {earned} {currency}.",
	--- Verkauf ohne Erlös (Gewöhnlich bis Selten bringen seit 07.12.2026 keine Fossilien).
	soldFree = "{count} Dino(s) freigegeben. Platz frei, keine {currency}.",
	nothingToSell = "Nichts zu verkaufen.",
	notOwned = "Diesen Dino hast du nicht.",
	inTrade = "Dieser Dino steckt gerade in einem Handel.",
	trading = "Während eines Handels kannst du nichts verkaufen.",
	locked = "Gesperrte Dinos kannst du nicht verkaufen.",
	favorite = "Favoriten kannst du nicht verkaufen.",
	inTeam = "Dinos im Kampf-Team kannst du nicht verkaufen.",
	companion = "Begleiter kannst du nicht verkaufen.",
	inPark = "Dinos im Park kannst du nicht verkaufen.",
	tooMany = "Zu viele Dinos auf einmal (höchstens {max}).",
	notLoaded = "Dein Spielstand lädt noch. Einen Moment bitte.",
	tooFast = "Nicht so schnell!",
	failed = "Das hat nicht geklappt. Versuch es nochmal.",
} :: { [string]: string }

--- Cooldown abhängig vom Besitz von Fast Open.
function Draw.getCooldownSeconds(hasFastOpen: boolean): number
	if hasFastOpen then
		return Draw.fastOpenCooldownSeconds
	end
	return Draw.cooldownSeconds
end

--- Karten pro Zug abhängig vom Besitz von Triple Open.
function Draw.getCardsPerDraw(hasTripleOpen: boolean): number
	if hasTripleOpen then
		return Draw.tripleOpenCardsPerDraw
	end
	return Draw.cardsPerDraw
end

--- Inventargrösse abhängig vom Gamepass.
function Draw.getInventorySlots(hasInventoryGamepass: boolean): number
	if hasInventoryGamepass then
		return Draw.inventory.startSlots + Draw.inventory.gamepassExtraSlots
	end
	return Draw.inventory.startSlots
end

return Draw
