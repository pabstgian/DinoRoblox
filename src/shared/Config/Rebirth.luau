--!strict
--[[
	Rebirth.luau – Rebirth für das ganze Konto (Designer-Entscheid 07.12.2026).

	Wird NICHT in Config/init.luau eingetragen (Ordnerregel). Direkt laden:

	    local Rebirth = require(game:GetService("ReplicatedStorage").Shared.Config.Rebirth)

	ACHTUNG: Config/Luck.luau lädt dieses Modul (Rebirth-Faktor). Hier darum NIE Luck oder Worlds laden
	(Kreis-Abhängigkeit).

	Bedingungen (alle drei, geprüft vom SERVER im RebirthService):
	  1. Die letzte Welt (requiredWorld = Eiszeit) ist offen (Config/Worlds.luau).
	  2. Das erspielte Glück hat den Deckel der aktuellen Stufe erreicht: Luck.getEarnedLuck(luckWins, r) >= Luck.capFor(r).
	  3. Der Preis in Fossilien (Rebirth.getPrice(r)) ist bezahlt.

	Zurückgesetzt: ALLE Dinos (Inventar, Team, Begleiter, Park; ohne Tresor, ohne Ausnahme für gekaufte oder
	Secret-Dinos), damit alle Level, die Glücks-Siege (battle.luckWins), die Welten (zurück auf startWorld) und
	die Siegesserie (battle.winStreak).
	Bleibt: Lexikon, Fossilien minus Preis, Trophäen, Fossil-Trophäen, Gamepässe, Statistiken, Saison-Pass,
	Inventar- und Begleiterplätze, Tränke, Briefkasten (mailbox, wird erst nach dem Rebirth abgeholt).

	Belohnung NUR Glück (kein Stärke-Bonus, keine Sterne, kein Level-Maximum):
	  - Rebirth-Faktor F = 1 + luckFactorPerRebirth × r  (Standard ×1,5 / ×2 / ×2,5 ...). F wirkt dauerhaft auf
	    das Glück aus Siegen (jeder Sieg zählt F-fach) und auf das Begleiter-Glück. Die Basis (1) und die
	    Zeit-Boni (Serie, Gamepass, Trank, Event) bleiben ohne Faktor. Formel: Config/Luck.luau (Luck.compute).
	  - Höherer Deckel: Luck.capFor(r) = maxEarnedLuck × (1 + capPerRebirth × r).
	  Weil der Faktor schneller wächst als der Deckel (0,5 > capPerRebirth), braucht jeder Durchgang weniger
	  Siege: Siege bis Deckel = capFor(r) / (luckPerWin × F). Werte und Simulation: docs/balancing.md 16.

	Ablauf und Netzwerk: docs/systeme/Rebirth.md.
]]

local Rebirth = {}

--- false = Rebirth aus (Fenster zeigt "noch nicht verfügbar", Server lehnt ab).
Rebirth.enabled = true

--- Rebirth-Faktor pro Rebirth (F = 1 + luckFactorPerRebirth × Anzahl). Designer-Entscheid: 0,5.
Rebirth.luckFactorPerRebirth = 0.5

--- Welt, die offen sein muss (letzte Welt). nil oder "" = keine Welten-Bedingung.
Rebirth.requiredWorld = "Eiszeit"

--- Höchstzahl Rebirths (Schutz für Spielstand und Bestenliste). Danach ist kein Rebirth mehr möglich.
Rebirth.maxCount = 999

--- Preis in Fossilien (profile.currency) für den Rebirth Nummer count + 1:
---     Preis = base × (1 + linear × count) × growth ^ count, gerundet auf roundTo, höchstens max.
--- Standard: 5'000 / 5'500 / 6'000 / 6'500 ... (+500 pro Rebirth). OFFEN, Standard aus der Simulation
--- (docs/balancing.md 16): Der Preis bindet den Fossilien-Überschuss (Kurz-Spieler ohne Rebirth ~91'000 an Tag 90,
--- mit Rebirth ~1'500), bleibt für Kurz-Spieler bis zum 5. Rebirth unter dem Verdienst eines Durchgangs (jeder
--- Durchgang wird kürzer: 10 / 8,3 / 7,5 / 7 / 6,7 Tage). Stärkeres Wachstum (linear 0,2 oder growth 1,1)
--- macht Kurz-Durchgänge ab dem 4.–5. Rebirth wieder länger.
Rebirth.price = {
	base = 5000,
	linear = 0.1,
	growth = 1,
	roundTo = 500,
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

--- Bestätigung und Schutz gegen Doppelklicks.
Rebirth.confirm = {
	--- So lange muss der Knopf gehalten werden (Client). 0 = zweiter Klick statt Halten.
	holdSeconds = 2,
	--- So lange gilt ein Bestätigungs-Token vom Server (Prepare -> Confirm).
	tokenSeconds = 30,
	--- Mindestabstand zwischen zwei Rebirths desselben Spielers (Sekunden).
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
	confirmLabel = "Halten zum Bestätigen",
	confirmClickLabel = "Nochmal klicken zum Bestätigen",
	confirmWarning = "ALLE deine Dinos sind danach weg. Das kann nicht rückgängig gemacht werden.",
	doneTitle = "Rebirth {count}!",
	doneBody = "Dein Glück zählt jetzt {factor}. Neuer Glück-Deckel: {cap}.",
	hudLabel = "Rebirth {count} · {factor}",
	factorName = "Rebirth-Faktor",
	conditionWorld = "Eiszeit-Portal offen",
	conditionCap = "Glück-Deckel erreicht",
	conditionPrice = "{price} {currency}",
	--- Was verloren geht (rot im Fenster).
	loses = {
		"ALLE Dinos: Inventar, Team, Begleiter und Park",
		"Auch gekaufte, Secret- und geschützte Dinos",
		"Alle Level deiner Dinos",
		"Glück aus Siegen (Glücks-Siege)",
		"Deine Siegesserie",
		"Die Welten: du startest wieder im Trias-Portal",
	},
	--- Was bleibt.
	keeps = {
		"Lexikon (alle gefundenen Dinos und Varianten)",
		"Fossilien (minus Preis)",
		"Trophäen und Fossil-Trophäen",
		"Gamepässe, Tränke und Saison-Pass",
		"Statistiken und Bestenlisten",
		"Inventar- und Begleiterplätze",
		"Briefkasten: Dinos darin holst du nach dem Rebirth ab",
	},
	--- Was man bekommt. {factor}, {cap} werden gefüllt.
	gains = {
		"Rebirth-Faktor {factor} auf Glück aus Siegen und Begleitern, für immer",
		"Höherer Glück-Deckel: {cap}",
		"Trophäe und Platz in der Bestenliste \"Rebirths\"",
	},
	mailboxHint = "Dinos im Briefkasten bleiben erhalten. Hol sie nach dem Rebirth ab.",
}

--- Meldungen für Fehlercodes (Server-Antwort, Client zeigt sie an).
Rebirth.messages = {
	disabled = "Rebirth ist noch nicht verfügbar.",
	notLoaded = "Dein Spielstand ist noch nicht geladen.",
	worldLocked = "Öffne zuerst das Eiszeit-Portal.",
	capNotReached = "Erreiche zuerst deinen Glück-Deckel.",
	insufficientFunds = "Dir fehlen noch Fossilien.",
	inBattle = "Nicht während eines Kampfs.",
	inTrade = "Nicht während eines Handels.",
	drawing = "Nicht während einer Ziehung oder Auto-Öffnen.",
	busy = "Einen Moment, der Rebirth läuft schon.",
	tokenInvalid = "Bestätigung ungültig. Bitte nochmal.",
	tokenExpired = "Bestätigung abgelaufen. Bitte nochmal.",
	tooFast = "Bitte warte kurz.",
	maxReached = "Du hast die höchste Rebirth-Stufe erreicht.",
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

--- Rebirth-Faktor nach `count` Rebirths (1 bei 0 Rebirths).
function Rebirth.getLuckFactor(count: number?): number
	local per = Rebirth.luckFactorPerRebirth
	if type(per) ~= "number" or per ~= per or per < 0 then
		per = 0
	end
	return 1 + per * finiteCount(count)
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
