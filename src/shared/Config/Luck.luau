--!strict
--[[
	Luck.luau – Glück, Serien-Glück, Boni und wie Glück die Seltenheits-Chancen verschiebt.

	REGEL: Glück wirkt NUR auf die Seltenheit, NIE auf die Variante (siehe Variants.luau).

	Glückszahl (Gesamtglück, wird in der UI angezeigt):

	    Gesamtglück = (baseLuck + erspieltes Glück + Begleiter-Glück)
	                  × Serien-Multiplikator
	                  × Gamepass 2×          (falls gekauft)
	                  × Glückstrank          (falls aktiv)
	                  × Event-Multiplikatoren (Produkt aller aktiven, Standard: keine)
	    höchstens maxTotalLuck

	  - F = Rebirth-Faktor = 1 + 0,5 × Rebirths (Config/Rebirth.luau, Designer-Entscheid 07.12.2026)
	  - erspieltes Glück = min(Glücks-Siege × luckPerWin × F, Luck.capFor(rebirths))   (capFor(0) = maxEarnedLuck)
	  - Begleiter-Glück  = Summe von companionLuck[Seltenheit] aller ausgerüsteten Begleiter
	                       (liefert CompanionService.getLuckBonus), höchstens maxCompanionLuck, dann × F
	  - Welten-Glück (Config/Worlds.luau) = baseLuck + erspieltes Glück + Begleiter-Glück (= `permanent`,
	    ohne Serie, Gamepass, Trank und Event)

	Wirkung auf die Seltenheit (Luck.rarityProbabilities):

	    Für jede Seltenheit ausser Common:
	        p = min( (1 / oneIn) × G ^ rarityExponent[Seltenheit],  rarityMaxProbability[Seltenheit] )
	    G = Gesamtglück × Pack-Faktor (mindestens 1).
	    Common bekommt den Rest (1 - Summe).

	  - Bei Gesamtglück 1 ergeben sich genau die Basis-Chancen aus Rarities.luau.
	  - fast-paced 07.12.2026: Legendär, Mythisch und Secret haben Exponent 1 (doppeltes Glück =
	    doppelte Chance, bis zum Deckel). Ungewöhnlich bis Episch haben Exponenten kleiner als 1
	    (2 ^ 0.7 = ×1,62 bei Episch) und erreichen ihre Deckel schnell.
	  - Die Deckel (rarityMaxProbability) summieren sich auf 0,618 < 1. Darum ist die Summe aller
	    Chancen nie grösser als 1 und Common behält immer mindestens ~38 %.
	  - maxNonCommonShare ist eine zusätzliche Sicherung (greift nur, wenn jemand die Deckel so
	    ändert, dass ihre Summe über 0,9 liegt).

	Erwartete Züge bis zum ersten Treffer und die Herleitung: docs/systeme/Draw.md.
]]

local Rarities = require(script.Parent.Rarities)
-- Rebirth-Faktor (Rebirth.luau lädt Luck NICHT, keine Kreis-Abhängigkeit).
local Rebirth = require(script.Parent.Rebirth)

local Luck = {}

---------------------------------------------------------------------------
-- Grundwerte (OFFEN, Standardwerte von Agent 15)
---------------------------------------------------------------------------

--- Glück ohne alles (Startwert).
Luck.baseLuck = 1

--- Glück pro gewonnenem Kampf (additiv). Zählt profile.battle.luckWins. OFFEN, Standard.
--- fast-paced 07.12.2026 (docs/balancing.md 15): 1 -> 50. Jeder Sieg ist ein spürbarer Schub
--- (der erste Sieg macht aus Glück 1 Glück 51: Legendär von 1 zu 5'000 auf den Deckel 1 zu 143),
--- Kämpfen lohnt sich für die Zieh-Chancen.
Luck.luckPerWin = 50

--- Deckel für das erspielte Glück bei 0 Rebirths (in Glück, nicht in Siegen). NICHT entfernen.
--- Gelesen wird der Deckel immer über Luck.capFor(rebirths); dieser Wert ist capFor(0).
--- fast-paced 07.12.2026: 5'000 (= 5'000 Siege à 1) -> 1'500 (= 30 Siege à 50). Ein Spieler mit
--- 30 Min./Tag erreicht ihn laut Simulation an Tag 11 (Ziel 1–2 Wochen, docs/balancing.md 15). OFFEN, Standard.
Luck.maxEarnedLuck = 1500

--- Rebirth: so viel Deckel kommt pro Rebirth dazu, als Anteil von maxEarnedLuck.
--- Rebirth-System 07.12.2026 (docs/balancing.md 16): 1 (ohne Wirkung) -> 0,25, also +375 Glück pro Rebirth
--- (1'500 / 1'875 / 2'250 / ...). Muss KLEINER als Rebirth.luckFactorPerRebirth (0,5) bleiben, sonst wird
--- ein Durchgang nicht schneller: Siege bis Deckel = capFor(r) / (luckPerWin × F) = 30 / 25 / 22,5 / 21 / 20 ...
--- OFFEN, Standard aus der Simulation.
Luck.capPerRebirth = 0.25

--- Obergrenze für das Begleiter-Glück (Schutz gegen Fehler in anderen Diensten).
Luck.maxCompanionLuck = 20000

--- Obergrenze für das Gesamtglück (Schutz; Pack-Faktoren wirken zusätzlich).
Luck.maxTotalLuck = 1000000

---------------------------------------------------------------------------
-- Serien-Glück: Siege in Folge. Eine Niederlage setzt die Serie zurück.
-- Aufsteigend nach `wins` sortiert. Es gilt die höchste erreichte Stufe.
---------------------------------------------------------------------------
export type StreakTier = { wins: number, multiplier: number }

Luck.streakTiers = {
	{ wins = 3, multiplier = 1.2 },
	{ wins = 5, multiplier = 1.5 },
	{ wins = 10, multiplier = 2 },
	{ wins = 20, multiplier = 3 },
} :: { StreakTier }

---------------------------------------------------------------------------
-- Robux-Boni
---------------------------------------------------------------------------

--- Gamepass "2× Glück" (verdoppelt die Glückszahl).
Luck.gamepassMultiplier = 2

--- Glückstrank (Einzelkauf). Faktor wirkt solange der Trank aktiv ist.
--- potionIds: Trank-IDs im Spielstand (profile.potions), die als Glückstrank zählen.
--- Mehrere aktive Glückstränke stapeln sich NICHT (Faktor wirkt einmal); Kauf verlängert die Zeit.
Luck.potion = {
	multiplier = 2, -- OFFEN, Standard
	durationSeconds = 30 * 60, -- 30 Minuten laut Prompt
	--- Trank-ID im Spielstand, unter der MonetizationService den Kauf gutschreibt.
	id = "LuckPotion",
	--- Alle IDs, die als Glückstrank zählen (id + Ersatz-Schreibweisen, falls ein Dienst eine
	--- andere benutzt). Die erste aktive zählt.
	potionIds = { "LuckPotion", "Luck", "LuckPotion30" },
}

---------------------------------------------------------------------------
-- Begleiter: passiver Glücksbonus pro ausgerüstetem Begleiter (additiv).
-- Nach Seltenheit des Begleiter-Dinos. OFFEN, Standardwerte.
---------------------------------------------------------------------------
Luck.companionLuck = {
	Common = 1,
	Uncommon = 2,
	Rare = 5,
	Epic = 15,
	Legendary = 40,
	Mythic = 150,
	Secret = 500,
} :: { [string]: number }

---------------------------------------------------------------------------
-- Wirkung auf die Seltenheits-Chancen
---------------------------------------------------------------------------

--- Exponent pro Seltenheit (Common wird nicht verwendet, ist der Rest).
--- Chance = Basis × Glück ^ Exponent. Kleiner Exponent = Glück wirkt schwächer.
--- fast-paced 07.12.2026 (docs/balancing.md 15): Legendär, Mythisch und Secret haben Exponent 1, also
--- "doppeltes Glück = doppelte Chance" (gut lesbar). Vorher Legendary 0.72, Mythic 0.8, Secret 0.7.
Luck.rarityExponent = {
	Uncommon = 0.5,
	Rare = 0.6,
	Epic = 0.7,
	Legendary = 1,
	Mythic = 1,
	Secret = 1,
} :: { [string]: number }

--- Höchste Chance pro Seltenheit (Deckel). Summe muss unter maxNonCommonShare bleiben.
--- fast-paced 07.12.2026: Epic 0.10 -> 0.05, Legendary 0.02 -> 0.007, Mythic 0.001 -> 0.01, Secret 0.0001 -> 0.001.
--- Episch und Legendär sind ab dem ersten Sieg am Deckel: die Deckel bestimmen, wann sie fallen (Ziel 2–3 bzw.
--- 10–15 Min.). Gratis-Züge bleiben unter den Mythisch/Secret-Deckeln; diese begrenzen vor allem Packs.
Luck.rarityMaxProbability = {
	Uncommon = 0.30,
	Rare = 0.25,
	Epic = 0.05, -- höchstens 1 zu 20
	Legendary = 0.007, -- höchstens 1 zu 143
	Mythic = 0.01, -- höchstens 1 zu 100
	Secret = 0.001, -- höchstens 1 zu 1'000
} :: { [string]: number }

--- Sicherung: höchster Gesamtanteil aller Seltenheiten ausser Common.
Luck.maxNonCommonShare = 0.9

---------------------------------------------------------------------------
-- Hook für spätere Events (Events selbst werden NICHT gebaut).
-- Eintrag: [eventId] = Multiplikator, z. B. Luck.eventMultipliers.MeteorEvent = 2
-- Aktiv geschaltet wird ein Event auf dem Server: DrawService.setEventActive(eventId, true).
---------------------------------------------------------------------------
Luck.eventMultipliers = {} :: { [string]: number }

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

--- Endliche Zahl oder `default` (fängt nil, NaN, ±inf und Nicht-Zahlen ab).
local function finite(value: any, default: number): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return default
	end
	return value
end
Luck.finite = finite

---------------------------------------------------------------------------
-- Funktionen
---------------------------------------------------------------------------

--- Deckel für das erspielte Glück bei `rebirths` Rebirths (fast-paced 07.12.2026, Haken für das Rebirth-System).
--- capFor(0) = Luck.maxEarnedLuck. Jeder Rebirth hebt den Deckel um capPerRebirth × maxEarnedLuck.
function Luck.capFor(rebirths: number?): number
	local count = math.max(math.floor(finite(rebirths, 0)), 0)
	local perRebirth = math.max(finite(Luck.capPerRebirth, 0), 0)
	return Luck.maxEarnedLuck * (1 + perRebirth * count)
end

--- Rebirth-Faktor nach `rebirths` Rebirths (1 + 0,5 × r, Config/Rebirth.luau). Wirkt auf Siege und Begleiter.
function Luck.getRebirthMultiplier(rebirths: number?): number
	return math.max(finite(Rebirth.getLuckFactor(rebirths), 1), 1)
end

--- Erspieltes Glück aus der Zahl der Glücks-Siege: Siege × luckPerWin × Rebirth-Faktor,
--- gedeckelt mit Luck.capFor(rebirths) (Standard 0 Rebirths).
function Luck.getEarnedLuck(totalWins: number, rebirths: number?): number
	local wins = math.max(finite(totalWins, 0), 0)
	return math.min(wins * Luck.luckPerWin * Luck.getRebirthMultiplier(rebirths), Luck.capFor(rebirths))
end

--- Glücks-Siege, die bei `rebirths` Rebirths den Deckel erreichen (aufgerundet). Für Anzeige und Simulation.
function Luck.winsForCap(rebirths: number?): number
	local perWin = Luck.luckPerWin * Luck.getRebirthMultiplier(rebirths)
	if perWin <= 0 then
		return math.huge
	end
	return math.ceil(Luck.capFor(rebirths) / perWin - 1e-9)
end

--- true, wenn das erspielte Glück den Deckel der aktuellen Stufe erreicht hat (Rebirth-Bedingung).
function Luck.isCapReached(totalWins: number, rebirths: number?): boolean
	return Luck.getEarnedLuck(totalWins, rebirths) >= Luck.capFor(rebirths) - 1e-9
end

--- Serien-Multiplikator für eine Siegesserie (1 = kein Bonus).
function Luck.getStreakMultiplier(streak: number): number
	local value = finite(streak, 0)
	local result = 1
	for _, tier in Luck.streakTiers do
		if value >= tier.wins then
			result = tier.multiplier
		end
	end
	return result
end

--- Nächste Serien-Stufe (für die Anzeige "noch X Siege bis ×Y") oder nil.
function Luck.getNextStreakTier(streak: number): StreakTier?
	local value = finite(streak, 0)
	for _, tier in Luck.streakTiers do
		if value < tier.wins then
			return tier
		end
	end
	return nil
end

export type LuckInputs = {
	totalWins: number,
	--- Anzahl Rebirths (für Luck.capFor). nil = 0. Haken für das Rebirth-System.
	rebirths: number?,
	streak: number,
	--- Begleiter-Glück als fertige Zahl (CompanionService.getLuckBonus). Hat Vorrang.
	companionLuck: number?,
	--- Alternativ: Seltenheiten der ausgerüsteten Begleiter (wird mit companionLuck[] summiert).
	companionRarityIds: { string }?,
	hasLuckGamepass: boolean?,
	potionActive: boolean?,
	activeEventIds: { string }?,
}

export type LuckBreakdown = {
	base: number, -- baseLuck
	additive: number, -- baseLuck + erspielt + Begleiter (= permanent)
	earned: number, -- mit Rebirth-Faktor, gedeckelt
	companions: number, -- mit Rebirth-Faktor
	streak: number, -- Multiplikator
	gamepass: number, -- Multiplikator
	potion: number, -- Multiplikator
	event: number, -- Multiplikator
	total: number, -- Gesamtglück
	--- Rebirth (07.12.2026): Anzahl, Faktor F, Deckel der Stufe, Begleiter-Glück ohne F,
	--- dauerhaftes Glück (Welten-Glück, Config/Worlds.luau).
	rebirths: number,
	rebirth: number,
	earnedCap: number,
	companionsRaw: number,
	permanent: number,
}

--- Berechnet Gesamtglück samt Aufschlüsselung (für die Anzeige "alle aktiven Boni").
--- Der SERVER ruft das auf; der Client zeigt nur das Ergebnis an.
function Luck.compute(inputs: LuckInputs): LuckBreakdown
	local rebirths = Rebirth.normalizeCount(inputs.rebirths)
	local factor = Luck.getRebirthMultiplier(rebirths)
	local earned = Luck.getEarnedLuck(inputs.totalWins, rebirths)

	local companionsRaw = 0
	if inputs.companionLuck ~= nil then
		companionsRaw = math.max(finite(inputs.companionLuck, 0), 0)
	elseif inputs.companionRarityIds then
		for _, rarityId in inputs.companionRarityIds do
			companionsRaw += Luck.companionLuck[rarityId] or 0
		end
	end
	companionsRaw = math.min(companionsRaw, Luck.maxCompanionLuck)
	local companions = companionsRaw * factor

	local additive = Luck.baseLuck + earned + companions
	local streak = Luck.getStreakMultiplier(inputs.streak)
	local gamepass = if inputs.hasLuckGamepass then Luck.gamepassMultiplier else 1
	local potion = if inputs.potionActive then Luck.potion.multiplier else 1

	local event = 1
	if inputs.activeEventIds then
		for _, eventId in inputs.activeEventIds do
			local multiplier = finite(Luck.eventMultipliers[eventId], 1)
			if multiplier > 0 then
				event *= multiplier
			end
		end
	end

	local total = finite(additive * streak * gamepass * potion * event, Luck.baseLuck)
	total = math.clamp(total, 1, Luck.maxTotalLuck)

	return {
		base = Luck.baseLuck,
		additive = additive,
		earned = earned,
		companions = companions,
		streak = streak,
		gamepass = gamepass,
		potion = potion,
		event = event,
		total = total,
		rebirths = rebirths,
		rebirth = factor,
		earnedCap = Luck.capFor(rebirths),
		companionsRaw = companionsRaw,
		permanent = additive,
	}
end

--- Wahrscheinlichkeit jeder Seltenheit (Summe = 1) für ein Gesamtglück.
--- `extraMultiplier` ist optional (Pack-Faktor aus Packs.luau), wirkt wie mehr Glück.
function Luck.rarityProbabilities(totalLuck: number, extraMultiplier: number?): { [string]: number }
	local extra = math.max(finite(extraMultiplier, 1), 0)
	local luck = finite(finite(totalLuck, 1) * extra, 1)
	-- Pack-Faktoren dürfen über maxTotalLuck hinaus wirken, aber nie ins Unendliche.
	luck = math.clamp(luck, 1, Luck.maxTotalLuck * 100)

	local result: { [string]: number } = {}
	local sum = 0
	for _, rarity in Rarities.list do
		if rarity.id ~= "Common" then
			local exponent = finite(Luck.rarityExponent[rarity.id], 1)
			local cap = math.clamp(finite(Luck.rarityMaxProbability[rarity.id], 1), 0, 1)
			local p = math.min((1 / rarity.oneIn) * luck ^ exponent, cap)
			p = math.max(finite(p, 0), 0)
			result[rarity.id] = p
			sum += p
		end
	end

	if sum > Luck.maxNonCommonShare then
		local scale = Luck.maxNonCommonShare / sum
		for id, p in result do
			result[id] = p * scale
		end
		sum = Luck.maxNonCommonShare
	end

	result.Common = math.max(1 - sum, 0)
	return result
end

--- Wählt eine Seltenheit für einen Zufallswurf `roll` in [0, 1).
--- Läuft von selten nach häufig; Common ist der Rest.
function Luck.pickRarity(probabilities: { [string]: number }, roll: number): string
	local acc = 0
	for i = #Rarities.list, 2, -1 do
		local id = Rarities.list[i].id
		acc += probabilities[id] or 0
		if roll < acc then
			return id
		end
	end
	return "Common"
end

---------------------------------------------------------------------------
-- Anzeige (Client und Server gleich, damit Zahlen überall gleich aussehen)
-- Deutsch, Tausendertrennung mit Apostroph, Dezimalkomma.
---------------------------------------------------------------------------

--- Ganze Zahl mit Apostroph-Trennung: 3000000 -> "3'000'000".
function Luck.formatInteger(value: number): string
	local n = finite(value, 0)
	local text = string.format("%.0f", n)
	local sign = ""
	if string.sub(text, 1, 1) == "-" then
		sign = "-"
		text = string.sub(text, 2)
	end
	local out = ""
	local len = #text
	for i = 1, len do
		out ..= string.sub(text, i, i)
		local remaining = len - i
		if remaining > 0 and remaining % 3 == 0 then
			out ..= "'"
		end
	end
	return sign .. out
end

--- Zahl mit höchstens `decimals` Nachkommastellen, Komma, ohne Nullen am Ende: 1.50 -> "1,5".
local function formatDecimal(value: number, decimals: number): string
	local text = string.format("%." .. tostring(decimals) .. "f", value)
	if string.find(text, ".", 1, true) then
		text = (string.gsub(text, "0+$", ""))
		text = (string.gsub(text, "%.$", ""))
	end
	local intPart, fracPart = string.match(text, "^(-?%d+)%.?(%d*)$")
	if intPart == nil then
		return text
	end
	local result = Luck.formatInteger(tonumber(intPart) or 0)
	if fracPart ~= nil and fracPart ~= "" then
		result ..= "," .. fracPart
	end
	return result
end

--- Etwa 3 gültige Stellen: 1.234 -> "1,23", 12.34 -> "12,3", 661716 -> "661'716".
local function formatSignificant(value: number): string
	if value >= 100 then
		return Luck.formatInteger(math.floor(value + 0.5))
	elseif value >= 10 then
		return formatDecimal(value, 1)
	end
	return formatDecimal(value, 2)
end

local LARGE_UNITS = {
	{ size = 1e12, name = "Bio." },
	{ size = 1e9, name = "Mrd." },
	{ size = 1e6, name = "Mio." },
}

--- Grosse Zahl lesbar: 3e9 -> "3 Mrd.", 1.5e6 -> "1,5 Mio.", 300000 -> "300'000".
function Luck.formatLarge(value: number): string
	local n = finite(value, 0)
	for _, unit in LARGE_UNITS do
		-- 999'960 soll "1 Mio." werden, nicht "1'000'000" bzw. "1'000 Mio."
		if n >= unit.size * 0.9995 then
			return formatSignificant(n / unit.size) .. " " .. unit.name
		end
	end
	if n >= 1000 then
		return Luck.formatInteger(math.floor(n + 0.5))
	end
	return formatSignificant(n)
end

--- Chance als "1 zu N": 1/3e9 -> "1 zu 3 Mrd.", 0.5 -> "1 zu 2", 0 -> "nie".
function Luck.formatOneIn(probability: number): string
	local p = finite(probability, 0)
	if p <= 0 then
		return "nie"
	end
	if p >= 1 then
		return "immer"
	end
	return "1 zu " .. Luck.formatLarge(1 / p)
end

--- Chance in Prozent: 0.889 -> "88,9 %", 0.000003 -> "0,0003 %".
function Luck.formatPercent(probability: number): string
	local p = math.clamp(finite(probability, 0), 0, 1) * 100
	if p == 0 then
		return "0 %"
	end
	if p >= 1 then
		return formatDecimal(p, 1) .. " %"
	end
	-- kleine Werte: 2 gültige Stellen
	local decimals = math.clamp(math.ceil(-math.log10(p)) + 1, 2, 12)
	return formatDecimal(p, decimals) .. " %"
end

--- Glückszahl für die Anzeige: 1 -> "1", 1.2 -> "1,2", 33612 -> "33'612", 1.34e6 -> "1,34 Mio.".
function Luck.formatLuck(value: number): string
	local n = finite(value, 1)
	if n < 10 then
		return formatDecimal(n, 2)
	end
	return Luck.formatLarge(n)
end

--- Multiplikator für die Anzeige: 1.5 -> "×1,5".
function Luck.formatMultiplier(value: number): string
	return "×" .. formatDecimal(finite(value, 1), 2)
end

return Luck
