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
Rebirth.luckFactorPerRebirth = 0.25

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
	base = 500, -- Feste Chancen 10.12.2026 (Nutzer: Rebirth soll länger dauern): 150 -> 500 (ca. 40 Min. Kampf-Fossilien)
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
Rebirth.trophyName = "Rebirth-Stufe {count}"
Rebirth.firstTrophyName = "Wiedergeboren"

--- Zähler in profile.stats (Statistik; der Rebirth selbst steht in profile.rebirth.count).
Rebirth.statKey = "rebirths"

--- Auslösen und Schutz gegen Doppelklicks. mega fast-paced 08.12.2026 (Designer: "Rebirth mit einem Druck"):
--- kein Halten, kein zweiter Dialog, kein Token mehr. Der Client ruft EIN Remote (Rebirth.Request). Der Server
--- schützt mit der Sperre pro Spieler (busy), dem Mindestabstand und dem Remote-Limit (1 pro Sekunde).
Rebirth.confirm = {
	--- 0 = ein Druck (kein Halten). Bleibt als Feld, damit ältere Anzeigen nicht brechen.
	holdSeconds = 0,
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
	subtitle = "Fang neu an und verdiene dauerhaft mehr Münzen und Fossilien.",
	buttonLabel = "Rebirth",
	--- Knopf im Fenster (ein Druck). {factor} = neuer Faktor.
	buttonReadyLabel = "Rebirth jetzt ({factor})",
	--- Kleiner Knopf im HUD, sobald ein Rebirth möglich ist (leuchtet).
	hudReadyLabel = "Rebirth bereit!",
	-- Welle E 08.12.2026: Dinos bleiben (Level 1), Münzen weg
	confirmWarning = "Deine Münzen sind danach weg und alle Dinos fallen auf Level 1. Das kann nicht rückgängig gemacht werden.",
	--- Welle E 08.12.2026: Bestätigungsfenster (Client zeigt es vor Rebirth.Request, NEUBAU_ENTSCHEIDE.md).
	confirmTitle = "BIST DU SICHER?",
	confirmYes = "Ja, Rebirth",
	confirmNo = "Abbrechen",
	confirmLosesTitle = "Du verlierst",
	confirmKeepsTitle = "Du behältst",
	--- Knopf "Überspringen" (Robux). {price} = Robux-Preis.
	skipLabel = "Überspringen",
	skipPriceLabel = "{price} R$",
	skipHint = "Füllt deine Rebirth-Punkte sofort auf. Der Fossilien-Preis bleibt.",
	--- Fortschrittsbalken: {current}/{required}.
	progressLabel = "Rebirth-Punkte {current} / {required}",
	doneTitle = "Rebirth {count}!",
	doneBody = "Du verdienst jetzt {factor} Münzen und {fossilFactor} Fossilien. Nächster Rebirth: {cap} Punkte.",
	hudLabel = "Rebirth {count} · {factor}",
	factorName = "Münz-Faktor",
	conditionWorld = "Zeitalter offen", -- Eier statt Packs 09.12.2026: nur angezeigt, wenn requiredWorld gesetzt ist
	conditionCap = "Rebirth-Punkte voll",
	conditionPrice = "{price} {currency}",
	--- Was verloren geht (rot im Fenster).
	-- Welle E 08.12.2026 (NEUBAU_ENTSCHEIDE.md): Dinos und Hybride bleiben, fallen auf Level 1. Münzen weg,
	-- Fossilien bleiben, Glück zurück mit Start-Glück. Eier statt Packs 09.12.2026: Trainer, Bosse und Eier zurück.
	loses = {
		"Alle Münzen (Fossilien bleiben)", -- Münzen-Wirtschaft 08.12.2026
		"Die Level deiner Dinos: alle fallen auf Level 1 zurück",
		"Deine Rebirth-Punkte (aus Siegen und Eiern)",
		"Deine Siegesserie",
		"Besiegte Trainer und Bosse: du startest wieder in Trias, offen ist nur das erste Ei",
	},
	--- Was bleibt.
	keeps = {
		"Alle Dinos und Hybride (auf Level 1), Team, Pets und Park",
		"Lexikon (alle gefundenen Dinos und Varianten)",
		"Deine Traits (Rebirth-Boni, für immer)", -- Welle D 08.12.2026
		"Fossilien (minus Preis)",
		"Trophäen und Fossil-Trophäen",
		"Gamepässe, Käufe, Tränke und Saison-Pass",
		"Statistiken und Bestenlisten",
		"Inventar- und Pet-Plätze (ab Rebirth 10: 1 Pet-Platz mehr)",
		"Briefkasten: was darin liegt, holst du nach dem Rebirth ab",
	},
	--- Was man bekommt. {factor}, {cap}, {start} werden gefüllt.
	gains = {
		"Münz-Faktor {factor} auf alle Münzen, für immer", -- Feste Chancen 10.12.2026 (vorher Glück-Faktor)
		"Fossil-Faktor {fossilFactor} auf Fossilien aus Kämpfen, Trainern und Spielzeit, für immer",
		"Nächster Rebirth braucht {cap} Punkte",
		"Start-Glück {start}: du beginnst nicht bei null", -- nur mit Rebirth.luckBonus.enabled (seit 10.12.2026 aus)
		"Trophäe und Platz in der Bestenliste \"Rebirths\"",
		"1 Trait aus 3 zur Wahl, bleibt für immer", -- Welle D 08.12.2026 (Config/Traits.luau)
	},
	--- Welle E 08.12.2026: Zeilen der Vorschau "Vorher -> Nachher" (Rebirth.State.preview, Reihenfolge = Anzeige).
	preview = {
		luckBase = "Glück-Basis",
		factor = "Münz-Faktor",
		fossilFactor = "Fossil-Faktor",
		startLuck = "Start-Glück",
		cap = "Rebirth-Punkte nötig",
		coins = "Münzen",
		fossils = "Fossilien",
		zone = "Zeitalter", -- Eier statt Packs 09.12.2026: höchstes offenes Zeitalter -> Trias
		dinoLevel = "Höchstes Dino-Level",
		petCoins = "Pet-Münzen/s",
		petLuck = "Pet-Glück",
		traits = "Traits",
	},
	mailboxHint = "Dinos im Briefkasten bleiben erhalten. Hol sie nach dem Rebirth ab.",
	--- {count} = Gratis-Dinos aus der Spielzeit, die zurück in den Briefkasten gehen.
	--- Welle E 08.12.2026: Dinos bleiben beim Rebirth, darum geht nichts mehr zurück (count immer 0, Text bleibt
	--- für alte Anzeigen).
	giftHint = "{count} Gratis-Dino(s) aus der Spielzeit gehen zurück in den Briefkasten.",
}

--- Meldungen für Fehlercodes (Server-Antwort, Client zeigt sie an).
Rebirth.messages = {
	disabled = "Rebirth ist noch nicht verfügbar.",
	notLoaded = "Dein Spielstand ist noch nicht geladen.",
	worldLocked = "Öffne zuerst das nötige Zeitalter.", -- nur bei gesetztem requiredWorld
	capNotReached = "Sammle zuerst genug Rebirth-Punkte (Siege und geöffnete Eier).",
	insufficientFunds = "Dir fehlen noch Fossilien.",
	inBattle = "Nicht während eines Kampfs.",
	inTrade = "Nicht während eines Handels.",
	drawing = "Gerade läuft eine Ziehung oder Auto-Öffnen. Stopp Auto-Öffnen und warte 2 Sekunden, dann geht der Rebirth.",
	busy = "Einen Moment, der Rebirth läuft schon.",
	tokenInvalid = "Bestätigung ungültig. Bitte nochmal.", -- alt (Prepare/Confirm), nur noch für alte Clients
	tokenExpired = "Bestätigung abgelaufen. Bitte nochmal.", -- alt
	tooFast = "Bitte warte kurz.",
	maxReached = "Du hast die höchste Rebirth-Stufe erreicht.",
	-- Welle D 08.12.2026: offenes Trait-Angebot sperrt den nächsten Rebirth
	traitPending = "Wähle zuerst deinen Trait. Danach geht der nächste Rebirth.",
	failed = "Rebirth fehlgeschlagen. Es wurde nichts geändert.",
	-- Welle E 08.12.2026: Pack-Kauf läuft (Sperre wie beim Ziehen), Überspringen
	buying = "Gerade läuft ein Kauf. Warte kurz, dann geht der Rebirth.",
	skipNotNeeded = "Deine Rebirth-Punkte sind schon voll. Überspringen brauchst du nicht.",
	skipDisabled = "Überspringen ist gerade nicht verfügbar.",
	skipDone = "Rebirth-Punkte aufgefüllt! Der Rebirth ist bereit, sobald du die Fossilien hast.",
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
	local value = (1 + per) ^ finiteCount(count)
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
	local value = 1 + per * finiteCount(count)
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
