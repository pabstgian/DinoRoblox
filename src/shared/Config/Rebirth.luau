--!strict
--[[
	Rebirth.luau – Rebirth für das ganze Konto (Designer-Entscheid 07.12.2026).

	Wird NICHT in Config/init.luau eingetragen (Ordnerregel). Direkt laden:

	    local Rebirth = require(game:GetService("ReplicatedStorage").Shared.Config.Rebirth)

	ACHTUNG: Config/Luck.luau lädt dieses Modul (Rebirth-Faktor). Hier darum NIE Luck oder Worlds laden
	(Kreis-Abhängigkeit).

	Bedingungen (alle drei, geprüft vom SERVER im RebirthService):
	  1. Die letzte Etappe (requiredWorld = Eiszeit III, "Eiszeit_3") ist offen (Config/Worlds.luau).
	  2. Das erspielte Glück hat den Deckel der aktuellen Stufe erreicht:
	     Luck.getEarnedLuck(luckWins, r, luckDraws) >= Luck.capFor(r) (Siege UND Züge, mega fast-paced 08.12.2026).
	  3. Der Preis in Fossilien (Rebirth.getPrice(r)) ist bezahlt.

	Zurückgesetzt: ALLE Dinos (Inventar, Team, Begleiter, Park; ohne Tresor, ohne Ausnahme für gekaufte oder
	Secret-Dinos), damit alle Level, die Glücks-Siege (battle.luckWins), die Glücks-Züge (rebirth.draws), die
	Welten (zurück auf Trias I, Worlds.startStage) und die Siegesserie (battle.winStreak).
	Gratis-Dinos aus den Spielzeit-Belohnungen, die im laufenden Durchgang abgeholt wurden, gehen zurück in den
	Briefkasten (mega fast-paced 08.12.2026, docs/systeme/Rebirth.md).
	Bleibt: Lexikon, Fossilien minus Preis, Trophäen, Fossil-Trophäen, Gamepässe, Statistiken, Saison-Pass,
	Inventar- und Begleiterplätze, Tränke, Briefkasten (mailbox, wird erst nach dem Rebirth abgeholt).

	Belohnung NUR Glück (kein Stärke-Bonus, keine Sterne, kein Level-Maximum):
	  - Rebirth-Faktor F = (1 + luckFactorPerRebirth) ^ r (mega fast-paced 08.12.2026: prozentual, ×1,25 pro
	    Rebirth). F wirkt GENAU EINMAL: als Faktor im Produkt von Luck.compute (auf das ganze Grundglück). Das Tempo
	    bis zum Deckel (Glück pro Sieg/Zug) hat KEIN F mehr (vorher wirkte F vor dem Deckel doppelt).
	  - Höherer Deckel: Luck.capFor(r) = maxEarnedLuck × min((1 + capPerRebirth) ^ r, capMaxFactor), auch prozentual.
	  Weil das Tempo gleich bleibt und der Deckel wächst, dauert jeder Durchgang etwas länger (15 / 18 / 22 / 26 ...
	  Min., höchstens ca. 75 Min.). Werte und Simulation: docs/balancing.md 17.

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

--- Etappe, die offen sein muss (letzte Etappe der letzten Welt, Config/Worlds.luau). Auch eine Welt-ID ist
--- erlaubt (dann zählt deren Etappe I). nil oder "" = keine Welten-Bedingung.
Rebirth.requiredWorld = "Eiszeit_3"

--- Höchstzahl Rebirths (Schutz für Spielstand und Bestenliste). Danach ist kein Rebirth mehr möglich.
Rebirth.maxCount = 999

--- Preis in Fossilien (profile.currency) für den Rebirth Nummer count + 1:
---     Preis = base × (1 + linear × count) × growth ^ count, gerundet auf roundTo, höchstens max.
--- mega fast-paced 08.12.2026 (docs/balancing.md 17): Der 1. Rebirth muss nach 15 Min. bezahlbar sein. Ein neuer
--- Spieler verdient in 15 Min. rund 200–250 Fossilien (Verkauf doppelter Episch, 100 aus der Spielzeit-Belohnung
--- nach 15 Min., Siege). Danach wächst der Preis moderat und bindet weiter einen Teil des Überschusses.
--- Vorher 5'000 / 5'500 / 6'000 ... (Durchgänge von Tagen). OFFEN, Standard aus der Simulation.
--- Balancing C2 08.12.2026 (Designer: "die nächsten Rebirths zunehmend länger", docs/balancing.md 20): linear
--- 0.3 -> 0.4. Preise 150 / 230 / 310 / 420 / 530 ... (vorher 150 / 210 / 280 / 360 / 450). Durchgänge (Kurz)
--- 12 / 10 / 12 / 21 / 30 / 30 / 32 / 45 / 43 / 60 Min. statt 12 / 10 / 12 / 20 / 16 / 20 / 25 / 31 / 42 / 44.
Rebirth.price = {
	base = 150,
	linear = 0.4, -- C2 08.12.2026, vorher 0.3
	growth = 1.08,
	roundTo = 10,
	max = 1000000000,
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
	subtitle = "Fang neu an und werde dauerhaft glücklicher.",
	buttonLabel = "Rebirth",
	--- Knopf im Fenster (ein Druck). {factor} = neuer Faktor.
	buttonReadyLabel = "Rebirth jetzt ({factor})",
	--- Kleiner Knopf im HUD, sobald ein Rebirth möglich ist (leuchtet).
	hudReadyLabel = "Rebirth bereit!",
	confirmWarning = "ALLE deine Dinos sind danach weg. Das kann nicht rückgängig gemacht werden.",
	doneTitle = "Rebirth {count}!",
	doneBody = "Dein Glück zählt jetzt {factor}. Neuer Glück-Deckel: {cap}.",
	hudLabel = "Rebirth {count} · {factor}",
	factorName = "Rebirth-Faktor",
	conditionWorld = "Eiszeit III offen",
	conditionCap = "Glück-Deckel erreicht",
	conditionPrice = "{price} {currency}",
	--- Was verloren geht (rot im Fenster).
	loses = {
		"ALLE Dinos: Inventar, Team, Pets und Park",
		"Auch gekaufte, Secret- und geschützte Dinos",
		"Alle Level deiner Dinos",
		"Alle Münzen (Fossilien bleiben)", -- Münzen-Wirtschaft 08.12.2026
		"Erspieltes Glück aus Siegen und Zügen",
		"Deine Siegesserie",
		"Die Welten: du startest wieder in Trias I",
	},
	--- Was bleibt.
	keeps = {
		"Lexikon (alle gefundenen Dinos und Varianten)",
		"Deine Traits (Rebirth-Boni, für immer)", -- Welle D 08.12.2026
		"Fossilien (minus Preis)",
		"Trophäen und Fossil-Trophäen",
		"Gamepässe, Tränke und Saison-Pass",
		"Auto-Ziehen aus der Spielzeit (einmal freigeschaltet)", -- Münzen-Wirtschaft 08.12.2026
		"Statistiken und Bestenlisten",
		"Inventar- und Pet-Plätze (ab Rebirth 10: 1 Pet-Platz mehr)",
		"Briefkasten: Dinos darin holst du nach dem Rebirth ab",
		"Gratis-Dinos aus der Spielzeit, die du noch hast: kommen einmal zurück (Briefkasten)",
	},
	--- Was man bekommt. {factor}, {cap} werden gefüllt.
	gains = {
		"Rebirth-Faktor {factor} auf dein ganzes Glück, für immer",
		"Höherer Glück-Deckel: {cap}",
		"Trophäe und Platz in der Bestenliste \"Rebirths\"",
		"1 Trait aus 3 zur Wahl, bleibt für immer", -- Welle D 08.12.2026 (Config/Traits.luau)
	},
	mailboxHint = "Dinos im Briefkasten bleiben erhalten. Hol sie nach dem Rebirth ab.",
	--- {count} = Gratis-Dinos aus der Spielzeit, die zurück in den Briefkasten gehen.
	giftHint = "{count} Gratis-Dino(s) aus der Spielzeit gehen zurück in den Briefkasten.",
}

--- Meldungen für Fehlercodes (Server-Antwort, Client zeigt sie an).
Rebirth.messages = {
	disabled = "Rebirth ist noch nicht verfügbar.",
	notLoaded = "Dein Spielstand ist noch nicht geladen.",
	worldLocked = "Öffne zuerst Eiszeit III.",
	capNotReached = "Erreiche zuerst deinen Glück-Deckel.",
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
