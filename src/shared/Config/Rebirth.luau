--!strict
--[[
	Rebirth.luau – Rebirth für das ganze Konto (Designer-Entscheid 07.12.2026).

	Wird NICHT in Config/init.luau eingetragen (Ordnerregel). Direkt laden:

	    local Rebirth = require(game:GetService("ReplicatedStorage").Shared.Config.Rebirth)

	ACHTUNG: Config/Luck.luau lädt dieses Modul (Rebirth-Faktor). Hier darum NIE Luck oder Worlds laden
	(Kreis-Abhängigkeit).

	Bedingungen (geprüft vom SERVER im RebirthService):
	  1. Eier statt Packs 09.12.2026: KEINE Zeitalter-Bedingung mehr (requiredWorld = ""). Rebirth geht in jedem
	     Zeitalter, kein Boss nötig. (Bis 09.12.2026: letzte Etappe "Eiszeit_3" offen.)
	  2. Das erspielte Glück hat den Deckel der aktuellen Stufe erreicht:
	     Luck.getEarnedLuck(luckWins, r, luckDraws) >= Luck.capFor(r) (Siege UND Züge, mega fast-paced 08.12.2026).
	  3. Der Preis in Fossilien (Rebirth.getPrice(r)) ist bezahlt.

	Welle E 08.12.2026 (NEUBAU_ENTSCHEIDE.md, ersetzt "alle Dinos weg"):
	Zurückgesetzt: die Münzen (auf 0), das LEVEL aller Dinos und Hybride (auf 1, XP 0), die Glücks-Siege
	(battle.luckWins), die Glücks-Züge (rebirth.draws), der Zeitalter-Fortschritt (Eier statt Packs 09.12.2026:
	profile.ageProgress = {}, Trainer und Bosse neu, Eier wieder nur Trias_1, Teleport nach Trias über AgeService)
	und die Siegesserie (battle.winStreak). Das erspielte Glück beginnt mit dem Start-Glück (Rebirth.luckBonus).
	Bleibt: ALLE Dinos und Hybride (Inventar, Team, Pets, Park, Favoriten, Sperren), Lexikon, Fossilien minus Preis,
	Trophäen, Fossil-Trophäen, Traits, Gamepässe und Käufe, Statistiken, Saison-Pass, Inventar- und Pet-Plätze,
	Tränke, Briefkasten (mailbox). Gratis-Dinos gehen NICHT mehr zurück in den Briefkasten (sie sind ja noch da).

	Feste Chancen 10.12.2026 (Entscheid des Nutzers): Belohnung ist jetzt der MÜNZ-FAKTOR (Rebirth.getCoinFactor,
	wirkt in Data.addCoins). Glück gibt der Rebirth nicht mehr; Bedingung sind Rebirth-Punkte aus Siegen und Eiern
	(Luck.luckPerWin/luckPerDraw/capFor, Bedarf ×4) und der Fossilien-Preis. Der Abschnitt unten ist der alte Stand.
	Belohnung bis 10.12.2026 NUR Glück (kein Stärke-Bonus, keine Sterne, kein Level-Maximum):
	  - Rebirth-Faktor F = (1 + luckFactorPerRebirth) ^ r (mega fast-paced 08.12.2026: prozentual, ×1,25 pro
	    Rebirth). F wirkt GENAU EINMAL: als Faktor im Produkt von Luck.compute (auf das ganze Grundglück). Das Tempo
	    bis zum Deckel (Glück pro Sieg/Zug) hat KEIN F mehr (vorher wirkte F vor dem Deckel doppelt).
	  - Höherer Deckel: Luck.capFor(r) = maxEarnedLuck × min((1 + capPerRebirth) ^ r, capMaxFactor), auch prozentual.
	  - Welle E 08.12.2026: Start-Glück = luckBonus.startShare × capFor(r) (Luck.startLuckFor).
	  Weil das Tempo gleich bleibt und der Deckel wächst, dauert jeder Durchgang etwas länger. Welle E (Simulation
	  08.12.2026, Kurz): 12 / 14 / 20 / 29 / 35 / 47 Min.; das Tempo bestimmt vor allem der Preis in Fossilien.
	  Werte und Simulation: docs/balancing.md 17 und 22.

	Ablauf und Netzwerk: docs/systeme/Rebirth.md.
]]

local Rebirth = {}

--- false = Rebirth aus (Fenster zeigt "noch nicht verfügbar", Server lehnt ab).
Rebirth.enabled = true

--- Rebirth-Faktor pro Rebirth, PROZENTUAL: F = (1 + luckFactorPerRebirth) ^ Anzahl.
--- mega fast-paced 08.12.2026 (Designer: "Glück soll sich prozentual stacken", Start-Vorschlag 0,5, "lieber kleiner
--- und dafür viele Rebirths"): 0,5 -> 0,25 (×1,25 / ×1,56 / ×1,95 / ×2,44 ... ×9,3 nach 10 Rebirths).
--- Mit 0,5 wäre das Glück nach 10 Rebirths ×58 (Mythisch und Secret schnell an ihren Deckeln). OFFEN, Standard
--- aus der Simulation (docs/balancing.md 17).
-- 15.12.2026 (Wunsch des Nutzers): Glück linear: 1. Rebirth ×2, dann ×3, ×4, ×5 …
Rebirth.luckFactorPerRebirth = 1

--[[
	Rebirth-Bonus (Entscheide des Nutzers 10.12.2026: "Rebirths sollten einen globalen Geldmultiplier machen.",
	"25 % mehr Geld und 15 % mehr Fossilien. Wenn ich von Rebirth 1 auf 2 gehe, wird es um 25 % erhöht."):
	Seit den festen Ei-Chancen gibt der Rebirth KEIN Glück mehr, sondern mehr Münzen und Fossilien. Jeder Rebirth
	legt dieselben Prozentpunkte drauf (linear):
	    Münz-Faktor   = 1 + 0,25 × Rebirths   (×1,25 / ×1,5 / ×1,75 / ×2 ... ×3,5 nach 10 Rebirths)
	    Fossil-Faktor = 1 + 0,15 × Rebirths   (×1,15 / ×1,3 / ×1,45 / ×1,6 ... ×2,5 nach 10 Rebirths)
	Münzen: Data.addCoins mit einem Grund aus coinFactorReasons (Kämpfe, Trainer, Raids, Pets auch offline,
	Spielzeit). Fossilien: Data.addCurrency mit einem Grund aus fossilFactorReasons (Kämpfe, Raids, Trainer,
	Spielzeit). Nicht auf Verkäufe, Käufe mit Robux, Saison-Pass, Rückerstattungen oder Admin-Gutschriften.
]]
Rebirth.coinFactorPerRebirth = 0.25
Rebirth.fossilFactorPerRebirth = 0.15
Rebirth.fossilFactorReasons = {
	battle = true,
	raid = true,
	trainer = true,
	playtime = true,
} :: { [string]: boolean }
Rebirth.coinFactorReasons = {
	battle = true,
	raid = true,
	trainer = true,
	pets = true,
	petsOffline = true,
	offline = true,
	playtime = true,
} :: { [string]: boolean }

--- Zeitalter, das offen sein muss (Zeitalter-ID aus Config/Eggs.luau ageOrder; offen = Boss davor besiegt).
--- nil oder "" = keine Bedingung. Eier statt Packs 09.12.2026 (Entscheid: Rebirth in jedem Zeitalter möglich,
--- kein Boss nötig): "Eiszeit_3" -> "".
Rebirth.requiredWorld = ""

--- Höchstzahl Rebirths (Schutz für Spielstand und Bestenliste). Danach ist kein Rebirth mehr möglich.
Rebirth.maxCount = 999

--- Preis in Fossilien (profile.currency) für den Rebirth Nummer count + 1:
---     Preis = base × (1 + linear × count) × growth ^ count, gerundet auf roundTo, höchstens max.
--- mega fast-paced 08.12.2026 (docs/balancing.md 17): Der 1. Rebirth muss nach 15 Min. bezahlbar sein. Ein neuer
--- Spieler verdient in 15 Min. rund 200–250 Fossilien (Verkauf doppelter Episch, 100 aus der Spielzeit-Belohnung
--- nach 15 Min., Siege). Danach wächst der Preis moderat und bindet weiter einen Teil des Überschusses.
--- Vorher 5'000 / 5'500 / 6'000 ... (Durchgänge von Tagen). OFFEN, Standard aus der Simulation.
--- Welle E 08.12.2026: die Spielzeit-Belohnung nach 15 Min. ist jetzt 50 Fossilien (pro Sitzung), Preise unverändert.
--- Balancing C2 08.12.2026 (Designer: "die nächsten Rebirths zunehmend länger", docs/balancing.md 20): linear
--- 0.3 -> 0.4. Preise 150 / 230 / 310 / 420 / 530 ... (vorher 150 / 210 / 280 / 360 / 450). Durchgänge (Kurz)
--- 12 / 10 / 12 / 21 / 30 / 30 / 32 / 45 / 43 / 60 Min. statt 12 / 10 / 12 / 20 / 16 / 20 / 25 / 31 / 42 / 44.
Rebirth.price = {
	base = 0, -- 15.12.2026 (Wunsch des Nutzers): Rebirth kostet keine Fossilien (Knochen) mehr, vorher 500
	linear = 0.4, -- C2 08.12.2026, vorher 0.3
	growth = 1.08,
	roundTo = 10,
	max = 1000000000,
}

--[[
	Welle E 08.12.2026 (Designer-Entscheid "Glück wird zurückgesetzt, aber mit Bonus", NEUBAU_ENTSCHEIDE.md):
	START-GLÜCK. Nach dem Rebirth Nummer r beginnt das erspielte Glück nicht bei 0, sondern bei
	    Start-Glück(r) = startShare × Luck.capFor(r), gerundet auf roundTo (r = 0: 0).
	Es zählt wie Glück aus Siegen und Zügen (Luck.getEarnedLuck), also für den Deckel. (Bis 09.12.2026 öffnete es
	auch Zonen; seit "Eier statt Packs" öffnen sich Zeitalter nur über Trainer und Bosse, docs/systeme/Trainer.md.)
	Begründung (docs/balancing.md 22): Die Dinos bleiben jetzt (auf Level 1). Ein voller Neustart bei Glück 1 würde
	die gesammelten Karten im ersten Moment entwerten und jeden Durchgang mit denselben 2–3 Min. "Trias I leer
	ziehen" beginnen. Ein fester Anteil am Deckel wächst mit dem Deckel mit (das Ziel "jeder Durchgang etwas länger"
	bleibt, weil 90 % neu zu erspielen sind), ist in der Anzeige gut lesbar ("Glück-Basis 1 -> 226") und lässt
	sich mit EINER Zahl stellen. Bewusst KEIN zweiter Rebirth-Faktor: der wächst schon (luckFactorPerRebirth).
	OFFEN, Standard aus der Simulation.
]]
Rebirth.luckBonus = {
	--- false = kein Start-Glück (Glück nach dem Rebirth wieder 0 wie vor Welle E).
	--- Feste Chancen 10.12.2026: aus (Rebirths sollen länger dauern, jeder Durchgang startet bei 0 Punkten).
	enabled = false,
	--- Anteil am Deckel der neuen Stufe (0.1 = 10 %). Höchstens maxShare.
	startShare = 0.1,
	maxShare = 0.5,
	--- Rundung (Anzeige, Glück-Einheiten).
	roundTo = 10,
}

--[[
	Welle E 08.12.2026: "Überspringen" mit Robux (Produkt Monetization "RebirthFill", Platzhalter-ID 0). Erfüllt die
	Glück-Anforderung sofort: das erspielte Glück des Durchgangs steht danach am Deckel (Luck.capFor(r)). Zeitalter
	öffnet das nicht (seit 09.12.2026 nur Trainer und Bosse). Der Fossilien-Preis bleibt (dafür gibt es den
	"Rebirth ohne Fossilien" = Produkt RebirthSkip). Remote Rebirth.Skip prüft und öffnet das Kauf-Fenster.
]]
--- Name "luckFill" (nicht "fill": Rebirth.fill ist die Text-Funktion weiter unten).
Rebirth.luckFill = {
	enabled = true,
	productKey = "RebirthFill",
}

--- Trophäen pro Stufe (Data.grantTrophy). Jede Stufe in `trophyCounts` gibt eine Trophäe "Rebirth_<n>".
--- Nicht jede Zahl bis maxCount, damit die Trophäen-Liste (höchstens 500 Einträge) nicht überläuft.
Rebirth.trophyCounts = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 15, 20, 25, 30, 40, 50, 75, 100, 150, 200, 250, 500, 999 }
Rebirth.trophyPrefix = "Rebirth_"
--- Anzeigename der Trophäe. {count} = Stufe.
Rebirth.trophyName = "Rebirth Level {count}"
Rebirth.firstTrophyName = "Reborn"

--- Zähler in profile.stats (Statistik; der Rebirth selbst steht in profile.rebirth.count).
Rebirth.statKey = "rebirths"

--- Auslösen und Schutz gegen Doppelklicks. mega fast-paced 08.12.2026 (Designer: "Rebirth mit einem Druck"):
--- kein Halten, kein zweiter Dialog, kein Token mehr. Der Client ruft EIN Remote (Rebirth.Request). Der Server
--- schützt mit der Sperre pro Spieler (busy), dem Mindestabstand und dem Remote-Limit (1 pro Sekunde).
Rebirth.confirm = {
	--- So lange muss man «Rebirth» in der Warnung gedrückt halten (19.12.2026, Wunsch des Nutzers; vorher 0).
	holdSeconds = 1,
	--- Mindestabstand zwischen zwei Rebirths desselben Spielers (Sekunden). Ein Doppelklick löst nur EINEN aus.
	cooldownSeconds = 5,
}

--- Anzeige (Client). DisplayOrder-Bänder: Menüs 10–19, Zieh-UI 20–29, Kampf 30–39, Toasts 100.
Rebirth.ui = {
	--- Das Rebirth-Fenster liegt im Menü-ScreenGui (DinoMenus, DisplayOrder 10).
	menuId = "Rebirth",
	--- Vollbild-Effekt nach dem Rebirth (über den Menüs, unter Zieh-UI und Toasts).
	effectDisplayOrder = 18,
	--- Effekt "Neue Welt offen" (Lobby-Hinweis über Menüs, unter dem Rebirth-Effekt).
	worldEffectDisplayOrder = 17,
	--- Dauer des Rebirth-Effekts (Sekunden).
	effectSeconds = 3,
}

--- Texte. {count} = Anzahl Rebirths, {factor} = "×1,5", {cap} = Deckel, {price} = Preis, {currency} = "Fossilien".
Rebirth.texts = {
	title = "Rebirth",
	subtitle = "Start all over – for permanently more luck and money.",
	buttonLabel = "Rebirth",
	--- Knopf im Fenster (ein Druck). {factor} = neuer Faktor.
	buttonReadyLabel = "Rebirth now ({factor})",
	--- Kleiner Knopf im HUD, sobald ein Rebirth möglich ist (leuchtet).
	hudReadyLabel = "Rebirth ready!",
	-- Welle E 08.12.2026: Dinos bleiben (Level 1), Münzen weg
	-- 19.12.2026 (Wunsch des Nutzers): Dinos im Park bleiben
	confirmWarning = "You will lose all your dinos! Want to keep some? Display them in the park now.",
	--- {saved} = ausgestellte Dinos, {capacity} = Plätze im Park.
	confirmPark = "Saved in the park: {saved} of {capacity}",
	confirmPark0 = "No dino saved in the park yet!",
	confirmParkButton = "To the park",
	confirmHold = "Rebirth (halten)",
	--- Welle E 08.12.2026: Bestätigungsfenster (Client zeigt es vor Rebirth.Request, NEUBAU_ENTSCHEIDE.md).
	confirmTitle = "ARE YOU SURE?",
	confirmYes = "Yes, rebirth",
	confirmNo = "Back",
	confirmLosesTitle = "You lose",
	confirmKeepsTitle = "You keep",
	--- Knopf "Überspringen" (Robux). {price} = Robux-Preis.
	skipLabel = "Skip",
	skipPriceLabel = "{price} R$",
	skipHint = "Fills your rebirth points right away.",
	--- Fortschrittsbalken: {current}/{required}.
	progressLabel = "Rebirth points {current} / {required}",
	doneTitle = "Rebirth {count}!",
	doneBody = "You now earn {factor} coins and {fossilFactor} fossils, and your luck is higher. Next rebirth: {cap} points.",
	hudLabel = "Rebirth {count} · {factor}",
	factorName = "Coin Factor",
	conditionWorld = "Era open", -- Eier statt Packs 09.12.2026: nur angezeigt, wenn requiredWorld gesetzt ist
	conditionCap = "Rebirth points full",
	conditionPrice = "{price} {currency}",
	--- Was verloren geht (rot im Fenster).
	-- Welle E 08.12.2026 (NEUBAU_ENTSCHEIDE.md): Dinos und Hybride bleiben, fallen auf Level 1. Münzen weg,
	-- Fossilien bleiben, Glück zurück mit Start-Glück. Eier statt Packs 09.12.2026: Trainer, Bosse und Eier zurück.
	loses = {
		"All coins (fossils stay)", -- Münzen-Wirtschaft 08.12.2026
		"All dinos and hybrids that are not in the park, your team and your pets",
		"Your park upgrades",
		"Your rebirth points (from wins and eggs)",
		"Your win streak",
		"Defeated trainers and bosses: you start in the Triassic again, only the first egg is open",
	},
	--- Was bleibt.
	keeps = {
		"Dinos that are in the park (level 1, locked until their era is open again)", -- 19.12.2026
		"Dinos opened with Robux (in the vault until their era is open again)",
		"Index (all dinos and variants you found)",
		"Your traits (rebirth bonuses, forever)", -- Welle D 08.12.2026
		"Fossils (minus the price)",
		"Trophies and fossil trophies",
		"Game passes, purchases, potions and season pass",
		"Stats and leaderboards",
		"Inventory and pet slots (from rebirth 10: 1 more pet slot)",
		"Mailbox: you claim what is in it after the rebirth",
	},
	--- Was man bekommt. {factor}, {cap}, {start} werden gefüllt.
	gains = {
		"Luck factor {luckFactor} for rarer dinos, forever",
		"Coin factor {factor} on all coins, forever", -- Feste Chancen 10.12.2026 (vorher Glück-Faktor)
		"Fossil factor {fossilFactor} on fossils from battles, trainers and playtime, forever",
		"Next rebirth needs {cap} points",
		"Starting luck {start}: you don't start at zero", -- nur mit Rebirth.luckBonus.enabled (seit 10.12.2026 aus)
		"Trophy and a place on the \"Rebirths\" leaderboard",
		"Choose 1 of 3 traits, stays forever", -- Welle D 08.12.2026 (Config/Traits.luau)
	},
	--- Welle E 08.12.2026: Zeilen der Vorschau "Vorher -> Nachher" (Rebirth.State.preview, Reihenfolge = Anzeige).
	preview = {
		luck = "Luck factor",
		luckBase = "Luck base",
		factor = "Geld-Faktor",
		fossilFactor = "Fossil-Faktor",
		startLuck = "Starting luck",
		cap = "Rebirth points needed",
		coins = "Coins",
		fossils = "Fossils",
		zone = "Zeitalter", -- Eier statt Packs 09.12.2026: höchstes offenes Zeitalter -> Trias
		dinoLevel = "Dinos",
		petCoins = "Pet coins/s",
		petLuck = "Pet luck",
		traits = "Traits",
	},
	mailboxHint = "Dinos in the mailbox are kept. Claim them after the rebirth.",
	--- {count} = Gratis-Dinos aus der Spielzeit, die zurück in den Briefkasten gehen.
	--- Welle E 08.12.2026: Dinos bleiben beim Rebirth, darum geht nichts mehr zurück (count immer 0, Text bleibt
	--- für alte Anzeigen).
	giftHint = "{count} free dino(s) from playtime go back to the mailbox.",
}

--- Meldungen für Fehlercodes (Server-Antwort, Client zeigt sie an).
Rebirth.messages = {
	disabled = "Rebirth is not available yet.",
	notLoaded = "Your save is not loaded yet.",
	worldLocked = "Open the required era first.", -- nur bei gesetztem requiredWorld
	capNotReached = "Collect enough rebirth points first (wins and opened eggs).",
	insufficientFunds = "You still need more fossils.",
	inBattle = "Not during a battle.",
	dragonWorld = "Go back to the lobby to rebirth.", -- 21.12.2026: Drachenwelt hat ein eigenes Konto
	inTrade = "Not during a trade.",
	drawing = "A draw or Auto Open is running right now. Stop Auto Open and wait 2 seconds, then you can rebirth.",
	busy = "One moment, the rebirth is already running.",
	tokenInvalid = "Confirmation invalid. Please try again.", -- alt (Prepare/Confirm), nur noch für alte Clients
	tokenExpired = "Confirmation expired. Please try again.", -- alt
	tooFast = "Please wait a moment.",
	maxReached = "You reached the highest rebirth level.",
	-- Welle D 08.12.2026: offenes Trait-Angebot sperrt den nächsten Rebirth
	traitPending = "Choose your trait first. Then you can do the next rebirth.",
	failed = "Rebirth failed. Nothing was changed.",
	-- Welle E 08.12.2026: Pack-Kauf läuft (Sperre wie beim Ziehen), Überspringen
	buying = "A purchase is running right now. Wait a moment, then you can rebirth.",
	skipNotNeeded = "Your rebirth points are already full. You don't need to skip.",
	skipDisabled = "Skipping is not available right now.",
	skipDone = "Rebirth points filled! The rebirth is ready as soon as you have the fossils.",
}

---------------------------------------------------------------------------
-- Formeln (Client und Server gleich)
---------------------------------------------------------------------------

local function finiteCount(value: any): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return 0
	end
	return math.clamp(math.floor(value), 0, Rebirth.maxCount)
end
Rebirth.normalizeCount = finiteCount

--- Rebirth-Faktor nach `count` Rebirths (1 bei 0 Rebirths). mega fast-paced 08.12.2026: prozentual,
--- F = (1 + luckFactorPerRebirth) ^ count (vorher 1 + 0,5 × count).
function Rebirth.getLuckFactor(count: number?): number
	local per = Rebirth.luckFactorPerRebirth
	if type(per) ~= "number" or per ~= per or per < 0 then
		per = 0
	end
	local value = 1 + per * finiteCount(count)
	if value ~= value or value == math.huge then
		return 1
	end
	return value
end

--- Münz-Faktor nach `count` Rebirths (1 bei 0 Rebirths): 1 + coinFactorPerRebirth × count (Feste Chancen 10.12.2026).
function Rebirth.getCoinFactor(count: number?): number
	local per = Rebirth.coinFactorPerRebirth
	if type(per) ~= "number" or per ~= per or per < 0 then
		per = 0
	end
	-- 15.12.2026 (Wunsch des Nutzers): Geld ×1,25 je Rebirth (×1,25, ×1,56, ×1,95 …)
	local value = (1 + per) ^ finiteCount(count)
	if value ~= value or value == math.huge then
		return 1
	end
	return value
end

--- Fossil-Faktor nach `count` Rebirths (1 bei 0 Rebirths): 1 + fossilFactorPerRebirth × count (10.12.2026).
function Rebirth.getFossilFactor(count: number?): number
	local per = Rebirth.fossilFactorPerRebirth
	if type(per) ~= "number" or per ~= per or per < 0 then
		per = 0
	end
	local value = 1 + per * finiteCount(count)
	if value ~= value or value == math.huge then
		return 1
	end
	return value
end

--- true, wenn der Fossil-Faktor für diesen Grund von Data.addCurrency gilt.
function Rebirth.fossilFactorApplies(reason: string?): boolean
	return type(reason) == "string" and Rebirth.fossilFactorReasons[reason] == true
end

--- true, wenn der Münz-Faktor für diesen Grund von Data.addCoins gilt.
function Rebirth.coinFactorApplies(reason: string?): boolean
	return type(reason) == "string" and Rebirth.coinFactorReasons[reason] == true
end

--- Preis in Fossilien für den nächsten Rebirth, wenn schon `count` Rebirths gemacht sind.
function Rebirth.getPrice(count: number?): number
	local n = finiteCount(count)
	local p = Rebirth.price
	local value = p.base * (1 + p.linear * n) * (p.growth ^ n)
	if value ~= value or value < 0 then
		value = 0
	end
	local step = math.max(math.floor(p.roundTo), 1)
	value = math.floor(value / step + 0.5) * step
	return math.clamp(value, 0, p.max)
end

--- Trophäe für die Stufe `count` (nil, wenn diese Stufe keine Trophäe hat).
function Rebirth.trophyFor(count: number): (string?, string?)
	local n = finiteCount(count)
	if n < 1 or table.find(Rebirth.trophyCounts, n) == nil then
		return nil, nil
	end
	local name = if n == 1 then Rebirth.firstTrophyName else (string.gsub(Rebirth.trophyName, "{count}", tostring(n)))
	return Rebirth.trophyPrefix .. tostring(n), name
end

--- Text mit Platzhaltern füllen (wie Worlds.fill).
function Rebirth.fill(template: string, values: { [string]: any }?): string
	local map = values or {}
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		local value = map[key]
		if value == nil then
			return "{" .. key .. "}"
		end
		return tostring(value)
	end))
end

return Rebirth
