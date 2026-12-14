--!strict
--[[
	Draw.luau – Ziehen: Triple/Auto/Fast Open, Ansagen, Texte, Inventar.

	Der SERVER prüft Kauf-Abstand, Inventarplatz und Gamepass-Besitz. Der Client zeigt an.
	Chancen: siehe Packs.luau (Eier), Rarities.luau, Variants.luau, Luck.luau.

	Eier statt Packs 09.12.2026: Es gibt KEIN Gratis-Ziehen mehr. Gezogen wird nur noch über Eier (Config/Eggs.luau,
	1 Ei = 1 Dino). Triple Open = 3 Eier pro Kauf, Auto Open = dasselbe Ei automatisch immer wieder kaufen, Fast Open =
	kürzerer Kauf-Abstand (Packs.purchaseCooldownSeconds / Packs.fastOpenCooldownSeconds). Die alten Zieh-Cooldowns
	unten bleiben nur für Werkzeuge (tools/sim) stehen und wirken im Spiel nicht mehr.
]]

local Draw = {}

--- Veraltet (Eier statt Packs 09.12.2026): Gratis-Zug alle N Sekunden. Es gibt kein Gratis-Ziehen mehr; der Kauf-
--- Abstand der Eier steht in Packs.purchaseCooldownSeconds. Bleibt für tools/sim.
Draw.cooldownSeconds = 3

--- Veraltet (09.12.2026): Fast Open beim Gratis-Zug. Jetzt Packs.fastOpenCooldownSeconds. Bleibt für tools/sim.
Draw.fastOpenCooldownSeconds = 1

--- Veraltet (09.12.2026): Toleranz des Gratis-Zugs. Jetzt Packs.cooldownToleranceSeconds.
Draw.cooldownToleranceSeconds = 0.15

--- Eier pro Kauf ohne Triple Open (1 Ei = 1 Dino).
Draw.cardsPerDraw = 1

--- Triple Open (Gamepass): Eier pro Kauf (3 × Preis). Auto Open kauft mit dem Pass ebenfalls 3 auf einmal.
Draw.tripleOpenCardsPerDraw = 3

--- Veraltet (09.12.2026): Teil-Zug beim Gratis-Ziehen. Ei-Käufe sind unteilbar: Ist nicht Platz für ALLE Eier
--- eines Kaufs frei, wird nichts gekauft (Code packFull). Nur Auto Open kauft mit Triple Open weniger Eier, wenn
--- Geld oder Platz nur für 1–2 reichen.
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

--- Auto Open (Gamepass): kauft dasselbe Ei automatisch immer wieder, auch wenn der Spieler nichts tut.
--- Stoppt mit Hinweis bei Geldmangel (autoStoppedFunds), vollem Inventar (autoStoppedFull), gesperrtem Ei
--- (autoStoppedLocked, z. B. nach einem Rebirth) oder ohne Pass (autoStoppedPass).
Draw.autoOpen = {
	--- Läuft nur mit Gamepass "AutoOpen" (Monetization.luau).
	requiresGamepass = true,
	--- Auto Open stoppt mit Hinweis, sobald das Inventar voll ist.
	stopWhenInventoryFull = true,
	--- Kürzeste Pause zwischen zwei automatischen Käufen (Sekunden, Schutz).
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
--- Eier statt Packs 09.12.2026: Codes und Werte in docs/systeme/Draw.md (Abschnitt Notice-Codes).
Draw.messages = {
	--- Draw.RequestDraw (Gratis-Zug) gibt es nicht mehr: der Server lehnt immer damit ab.
	noFreeDraw = "Ziehen geht jetzt über die Eier.",
	inventoryFull = "Dein Inventar ist voll! Verkaufe Dinos oder hol dir mehr Plätze.",
	notLoaded = "Dein Spielstand lädt noch. Einen Moment bitte.",
	noAutoPass = "Für Auto Open brauchst du den Gamepass «Auto Open».",
	--- Triple Open: 3 Eier auf einmal nur mit dem Gamepass.
	noTriplePass = "Für 3 Eier auf einmal brauchst du den Gamepass «Triple Open».",
	autoStoppedFull = "Auto Open gestoppt: Dein Inventar ist voll.",
	autoStoppedPass = "Auto Open gestoppt: Gamepass fehlt.",
	--- {currency} = "Münzen"/"Fossilien", {price} = Preis für 1 Ei.
	autoStoppedFunds = "Auto Open gestoppt: Nicht genug {currency}.",
	autoStoppedLocked = "Auto Open gestoppt: Dieses Ei ist gesperrt.",
	autoStoppedError = "Auto Open gestoppt.",
	invalidEgg = "Dieses Ei gibt es nicht.",
	--- {egg} = Name des Eis, {hint} = was fehlt (Packs.lockedText), z. B. "Besiege Trainer 2 in Jura."
	eggLocked = "{egg} ist noch gesperrt. {hint}",
	--- 13.12.2026: Ei eines anderen Zeitalters ({egg}, {age} = Zeitalter des Eis)
	wrongAge = "{egg} kannst du erst in {age} öffnen. Geh durch das Portal dorthin.", -- 13.12.2026: nur noch spätere Zeitalter gesperrt
	--- {currency} = "Münzen"/"Fossilien", {price} = Gesamtpreis des Kaufs.
	insufficientFunds = "Nicht genug {currency}: Du brauchst {price}.",
	--- {count} = Eier des Kaufs (= nötige freie Plätze).
	packFull = "Für {count} Ei(er) brauchst du {count} freie Plätze.",
	tooFast = "Nicht so schnell!",
	failed = "Das hat nicht geklappt. Versuch es nochmal.",
	--- Veraltet (09.12.2026, keine Etappen-/Portal-Sperre und keine Packs mehr). Bleiben für ältere Client-Stände.
	invalidPack = "Dieses Ei gibt es nicht.",
	portalLocked = "{portal} ist noch gesperrt.",
	cooldown = "Kurz warten.",
} :: { [string]: string }


--- Inventar (Anzahl Karten, die ein Spieler halten kann). OFFEN, Standard.
--- Fehler-Runde 07.12.2026 (docs/balancing.md 13.2, Befund 9): startSlots 50 -> 100, gamepassExtraSlots 100 -> 150.
--- Bei 50 war das Inventar beim Dauerziehen alle 1,8 Min. voll. Bestehende Profile wachsen beim nächsten
--- Beitritt auf den neuen Wert (MonetizationService setzt das Ziel, Data.setInventorySlots schrumpft nie).
Draw.inventory = {
	--- 13.12.2026 (Wunsch des Nutzers): Inventar-Limit 1000 (vorher 100). Bestehende Profile hebt
	--- MonetizationService.refreshEffects beim nächsten Beitritt an (Plätze schrumpfen nie).
	startSlots = 1000,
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
	--[[
		Welle E 08.12.2026 (Regel-Umbau): "Mehr Platz" für Fossilien. Weil Dinos beim Rebirth jetzt bleiben,
		wächst das Inventar über die Rebirths. Jede Stufe gibt slotsPerStep Plätze dauerhaft (auch nach
		Rebirth), Preis = prices[Stufe]. Nach der letzten Stufe ist Schluss (maxSteps = #prices).
		Gekaufte Stufen stehen in profile.extra.Shop.slotUpgrades; MonetizationService rechnet sie ins
		Inventar-Ziel ein, damit ein später gekaufter Gamepass sie nicht überdeckt. OFFEN (OPEN_VALUES).
		Remote: Inventory.BuySlots (InventoryService), Stand in Inventory.GetInventory -> slotUpgrade.
	]]
	slotUpgrade = {
		enabled = true,
		slotsPerStep = 25,
		prices = { 40, 80, 150, 250, 400, 600, 900, 1300, 1800, 2500 },
	},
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
	companion = "Pets kannst du nicht verkaufen.",
	inPark = "Dinos im Park kannst du nicht verkaufen.",
	tooMany = "Zu viele Dinos auf einmal (höchstens {max}).",
	notLoaded = "Dein Spielstand lädt noch. Einen Moment bitte.",
	tooFast = "Nicht so schnell!",
	failed = "Das hat nicht geklappt. Versuch es nochmal.",
	--- Welle E 08.12.2026: "Mehr Platz" (Inventory.BuySlots)
	slotsTitle = "Mehr Platz",
	slotsButton = "+{slots} Plätze für {price} {currency}",
	slotsMaxButton = "Alle Stufen gekauft",
	slotsBought = "+{slots} Plätze! Du hast jetzt {total} Plätze.",
	slotsMax = "Du hast schon alle Platz-Stufen gekauft.",
	slotsNoFunds = "Dafür brauchst du {price} {currency}.",
	slotsDisabled = "Mehr Platz gibt es gerade nicht.",
	slotsLimit = "Mehr Plätze gehen nicht.",
	--- 12.12.2026: Verfüttern (Inventory.Feed)
	fed = "{count} Dino(s) verfüttert: +{xp} XP für {name} (jetzt Level {level})!",
	feedNothing = "Wähle zuerst Dinos zum Verfüttern.",
	feedTargetMissing = "Den Dino, der gefüttert werden soll, gibt es nicht mehr.",
	feedTargetMax = "{name} ist schon auf dem höchsten Level.",
	feedTargetBusy = "{name} steckt gerade in einem Handel.",
	feedSelf = "Ein Dino kann sich nicht selbst fressen.",
	feedTrading = "Während eines Handels kannst du nichts verfüttern.",
	feedBlocked = "{name} kann nicht verfüttert werden (Team, Pet, Park, Favorit oder gesperrt).",
} :: { [string]: string }

--- Veraltet (09.12.2026): Gratis-Zug-Cooldown abhängig von Fast Open. Ei-Käufe: Packs.purchaseCooldown.
function Draw.getCooldownSeconds(hasFastOpen: boolean): number
	if hasFastOpen then
		return Draw.fastOpenCooldownSeconds
	end
	return Draw.cooldownSeconds
end

--- Eier pro Kauf abhängig vom Besitz von Triple Open (1 oder 3).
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

--- Welle E 08.12.2026: nächste "Mehr Platz"-Stufe nach `bought` gekauften Stufen.
--- Rückgabe: (Preis, Plätze) oder (nil, 0), wenn alles gekauft oder abgeschaltet ist.
function Draw.getSlotUpgrade(bought: number): (number?, number)
	local cfg = Draw.inventory.slotUpgrade
	if cfg == nil or not cfg.enabled then
		return nil, 0
	end
	local step = math.max(math.floor(tonumber(bought) or 0), 0) + 1
	local price = cfg.prices[step]
	if price == nil then
		return nil, 0
	end
	return price, cfg.slotsPerStep
end

--- Welle E 08.12.2026: Summe der Plätze aus `bought` gekauften Stufen (für das Inventar-Ziel).
function Draw.getBoughtSlots(bought: number): number
	local cfg = Draw.inventory.slotUpgrade
	if cfg == nil then
		return 0
	end
	local steps = math.clamp(math.floor(tonumber(bought) or 0), 0, #cfg.prices)
	return steps * cfg.slotsPerStep
end

return Draw
