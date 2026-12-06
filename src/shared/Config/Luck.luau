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

	  - erspieltes Glück = min(Siege × luckPerWin, maxEarnedLuck)
	  - Begleiter-Glück  = Summe von companionLuck[Seltenheit] aller ausgerüsteten Begleiter

	Wirkung auf die Seltenheit (Luck.rarityProbabilities):

	    Für jede Seltenheit ausser Common:
	        p = (1 / oneIn) × Gesamtglück ^ rarityExponent[Seltenheit]
	    Ist die Summe aller p grösser als maxNonCommonShare, werden alle p gleichmässig
	    herunterskaliert, so dass die Summe genau maxNonCommonShare ist.
	    Common bekommt den Rest (1 - Summe).

	  Bei Gesamtglück = 1 ergeben sich genau die Basis-Chancen aus Rarities.luau.
	  Mit Exponent 1 verdoppelt Gesamtglück 2 alle seltenen Chancen.
]]

local Rarities = require(script.Parent.Rarities)

local Luck = {}

---------------------------------------------------------------------------
-- Grundwerte (OFFEN, Standardwerte)
---------------------------------------------------------------------------

--- Glück ohne alles (Startwert).
Luck.baseLuck = 1.0

--- Glück pro gewonnenem Kampf (additiv zum Basisglück). OFFEN, Standard.
Luck.luckPerWin = 0.01

--- Obergrenze für das erspielte Glück (Siege × luckPerWin). OFFEN, Standard.
Luck.maxEarnedLuck = 20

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

--- Gamepass "2× Glück".
Luck.gamepassMultiplier = 2

--- Glückstrank (Einzelkauf). Faktor wirkt solange der Trank aktiv ist.
Luck.potion = {
	multiplier = 2, -- OFFEN, Standard
	durationSeconds = 30 * 60, -- 30 Minuten laut Prompt
}

---------------------------------------------------------------------------
-- Begleiter: passiver Glücksbonus pro ausgerüstetem Begleiter (additiv).
-- Nach Seltenheit des Begleiter-Dinos. OFFEN, Standardwerte.
---------------------------------------------------------------------------
Luck.companionLuck = {
	Common = 0.005,
	Uncommon = 0.01,
	Rare = 0.02,
	Epic = 0.04,
	Legendary = 0.08,
	Mythic = 0.15,
	Secret = 0.30,
} :: { [string]: number }

---------------------------------------------------------------------------
-- Wirkung auf die Seltenheits-Chancen
---------------------------------------------------------------------------

--- Exponent pro Seltenheit (Common wird nicht verwendet, ist der Rest).
--- 1 = Chance wächst linear mit dem Glück. Grösser = seltenere Stufen profitieren stärker.
Luck.rarityExponent = {
	Uncommon = 1,
	Rare = 1,
	Epic = 1,
	Legendary = 1,
	Mythic = 1,
	Secret = 1,
} :: { [string]: number }

--- Höchster Gesamtanteil aller Seltenheiten ausser Common (Common behält mindestens den Rest).
Luck.maxNonCommonShare = 0.9

---------------------------------------------------------------------------
-- Hook für spätere Events (Events selbst werden NICHT gebaut).
-- Eintrag: [eventId] = Multiplikator, z. B. Luck.eventMultipliers.MeteorEvent = 2
---------------------------------------------------------------------------
Luck.eventMultipliers = {} :: { [string]: number }

---------------------------------------------------------------------------
-- Funktionen
---------------------------------------------------------------------------

--- Erspieltes Glück aus der Gesamtzahl gewonnener Kämpfe.
function Luck.getEarnedLuck(totalWins: number): number
	return math.min(math.max(totalWins, 0) * Luck.luckPerWin, Luck.maxEarnedLuck)
end

--- Serien-Multiplikator für eine Siegesserie (1 = kein Bonus).
function Luck.getStreakMultiplier(streak: number): number
	local result = 1
	for _, tier in Luck.streakTiers do
		if streak >= tier.wins then
			result = tier.multiplier
		end
	end
	return result
end

export type LuckInputs = {
	totalWins: number,
	streak: number,
	companionRarityIds: { string }?,
	hasLuckGamepass: boolean?,
	potionActive: boolean?,
	activeEventIds: { string }?,
}

export type LuckBreakdown = {
	additive: number, -- baseLuck + erspielt + Begleiter
	earned: number,
	companions: number,
	streak: number, -- Multiplikator
	gamepass: number, -- Multiplikator
	potion: number, -- Multiplikator
	event: number, -- Multiplikator
	total: number, -- Gesamtglück
}

--- Berechnet Gesamtglück samt Aufschlüsselung (für die Anzeige "alle aktiven Boni").
--- Der SERVER ruft das auf; der Client zeigt nur das Ergebnis an.
function Luck.compute(inputs: LuckInputs): LuckBreakdown
	local earned = Luck.getEarnedLuck(inputs.totalWins)

	local companions = 0
	if inputs.companionRarityIds then
		for _, rarityId in inputs.companionRarityIds do
			companions += Luck.companionLuck[rarityId] or 0
		end
	end

	local additive = Luck.baseLuck + earned + companions
	local streak = Luck.getStreakMultiplier(inputs.streak)
	local gamepass = if inputs.hasLuckGamepass then Luck.gamepassMultiplier else 1
	local potion = if inputs.potionActive then Luck.potion.multiplier else 1

	local event = 1
	if inputs.activeEventIds then
		for _, eventId in inputs.activeEventIds do
			event *= Luck.eventMultipliers[eventId] or 1
		end
	end

	return {
		additive = additive,
		earned = earned,
		companions = companions,
		streak = streak,
		gamepass = gamepass,
		potion = potion,
		event = event,
		total = additive * streak * gamepass * potion * event,
	}
end

--- Wahrscheinlichkeit jeder Seltenheit (Summe = 1) für ein Gesamtglück.
--- `extraMultiplier` ist optional (z. B. Pack-Bonus aus Economy.packs), wirkt wie mehr Glück.
function Luck.rarityProbabilities(totalLuck: number, extraMultiplier: number?): { [string]: number }
	local luck = math.max(totalLuck * (extraMultiplier or 1), 1)

	local result: { [string]: number } = {}
	local sum = 0
	for _, rarity in Rarities.list do
		if rarity.id ~= "Common" then
			local exponent = Luck.rarityExponent[rarity.id] or 1
			local p = (1 / rarity.oneIn) * luck ^ exponent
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

	result.Common = 1 - sum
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

return Luck
