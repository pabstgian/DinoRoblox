--!strict
--[[
	Economy.luau – Zweitwährung, Belohnungen pro Kampf, Fusion, Verkauf, Packs.

	Alle Beträge sind OFFENE Standardwerte und hier zentral änderbar.
	Der SERVER vergibt und zieht alles ab; der Client zeigt nur an.
]]

local Economy = {}

--- Zweitwährung. Name ist offen; Standard "Fossilien" (passt zu "Fossilisieren").
Economy.currency = {
	id = "Fossils",
	displayName = "Fossilien",
	displayNameSingular = "Fossil",
}

---------------------------------------------------------------------------
-- Belohnungen pro Kampf (1v1)
---------------------------------------------------------------------------

--- Zweitwährung pro Sieg: bewusst sehr wenig.
Economy.currencyPerWin = 2
Economy.currencyPerLoss = 0

--- XP, die JEDER Dino des Teams pro Kampf bekommt (Kurve: Leveling.luau).
Economy.xpPerWin = 120
Economy.xpPerLoss = 40

---------------------------------------------------------------------------
-- Fusion (DNA-Labor)
---------------------------------------------------------------------------

--- Kosten einer Fusion in Zweitwährung, nach der Seltenheit des SELTENEREN Elternteils (= Seltenheit des
--- Hybrids, Designer-Entscheid a). Beide Eltern-Dinos werden verbraucht.
--- fast-paced 07.12.2026 (docs/balancing.md 15): ersetzt den festen Preis Economy.fusionCost = 250.
--- "ein bisschen" Zweitwährung: Gewöhnlich/Ungewöhnlich in der ersten Sitzung, Legendär nach wenigen Sitzungen.
--- Event-Haken bleibt Lab.costMultiplier (Lab.luau). OFFEN, Standardwerte.
Economy.fusionCostByRarity = {
	Common = 25,
	Uncommon = 50,
	Rare = 100,
	Epic = 200,
	Legendary = 400,
	Mythic = 1000,
	Secret = 2500,
} :: { [string]: number }

--- Seltenheits-Reihenfolge für getFusionCost (häufig -> selten).
local RARITY_ORDER = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }

--- Die seltenere von zwei Seltenheiten (unbekannte zählen wie Common).
function Economy.rarerRarity(rarityA: string?, rarityB: string?): string
	local best, bestIndex = "Common", 1
	for index, id in RARITY_ORDER do
		if (id == rarityA or id == rarityB) and index > bestIndex then
			best, bestIndex = id, index
		end
	end
	return best
end

--- Fusionskosten (ohne Lab.costMultiplier) für zwei Eltern-Seltenheiten: Preis der selteneren.
function Economy.getFusionCost(rarityA: string?, rarityB: string?): number
	local price = Economy.fusionCostByRarity[Economy.rarerRarity(rarityA, rarityB)] or 0
	if type(price) ~= "number" or price ~= price or price < 0 then
		return 0
	end
	return price
end

---------------------------------------------------------------------------
-- Verkauf von Dinos (bei vollem Inventar). In Zweitwährung.
---------------------------------------------------------------------------

--- Fehler-Runde 07.12.2026 (docs/balancing.md 13.2, Befund 1): Common 1 -> 0, Uncommon 3 -> 0, Rare 10 -> 0.
--- Vorher kamen 99 % der Fossilien aus dem Verkauf (Normalspieler Tag 30: ca. 115'000). Gewöhnlich bis
--- Selten werden jetzt nur "freigegeben" (Platz frei machen), Episch und seltener behalten kleine Preise.
Economy.sellPrice = {
	Common = 0,
	Uncommon = 0,
	Rare = 0,
	Epic = 40,
	Legendary = 200,
	Mythic = 1200,
	Secret = 8000,
} :: { [string]: number }

--- Faktor auf den Verkaufspreis je Variante.
Economy.variantSellMultiplier = {
	None = 1,
	Gold = 2,
	Diamond = 4,
	Shadow = 8,
	Neon = 15,
	Galaxy = 30,
	Rainbow = 60,
} :: { [string]: number }

--- Faktor auf den Verkaufspreis für Hybride.
Economy.hybridSellMultiplier = 2

--- Verkaufspreis eines Dinos (mindestens 0). 0 = "freigeben": Der Verkauf bleibt erlaubt und macht Platz,
--- bringt aber keine Fossilien. (Bis 07.12.2026 mindestens 1; damit liess sich Verkaufen nicht abschalten.)
function Economy.getSellPrice(rarityId: string, variantId: string, isHybrid: boolean): number
	local base = Economy.sellPrice[rarityId] or 0
	local variant = Economy.variantSellMultiplier[variantId] or 1
	local hybrid = if isHybrid then Economy.hybridSellMultiplier else 1
	local price = math.floor(base * variant * hybrid)
	if price ~= price or price < 0 then
		return 0
	end
	return price
end

---------------------------------------------------------------------------
-- Packs (mit Zweitwährung gekauft: "bessere Packs").
-- luckMultiplier wirkt wie mehr Glück NUR auf die Seltenheit (Luck.rarityProbabilities,
-- Parameter extraMultiplier). Varianten bleiben unverändert.
-- Der Spieler wählt beim Kauf das Portal (portalChoice).
-- Die Chancen jedes Packs müssen vor dem Kauf sichtbar sein.
-- Fehler-Runde 07.12.2026 (docs/balancing.md 13.2, Befund 5 und 14): Glück ×1.5 / ×2.5 / ×4 -> ×100 / ×400 / ×1'000.
-- Vorher war ein Mega-Pack 2 Min. Gratis-Ziehen wert. Jetzt zielen die Packs auf Mythisch/Secret (Mega-Pack
-- bei Glück 481 = 2,2 Std. Gratis-Ziehen für Mythisch). Die Staffelung macht jedes grössere Pack pro Fossil
-- etwas besser als das kleinere (gilt nur unter den Deckeln, siehe unten). Deckel pro Karte: Luck.rarityMaxProbability.
-- fast-paced 07.12.2026 (docs/balancing.md 15): Preise 600 / 2'500 / 10'000 -> 250 / 1'200 / 5'000. Ein Spieler mit
-- 30 Min./Tag kann das Kleine Pack in der ersten Sitzung kaufen (Spielzeit-Belohnungen), das Mega-Pack nach
-- ca. 5 Tagen (wer spart) bzw. ca. 10 Tagen (wer auch fusioniert). Verkaufspreise unverändert.
-- OFFEN (Designer): Ab Glück ca. 300 liegen alle Pack-Karten am Mythisch-Deckel, ab ca. 1'500 auch am Secret-Deckel.
-- Dann zählt nur der Preis pro Karte (83 / 240 / 500), und das Kleine Pack ist pro Fossil am besten. Siehe balancing.md 15.4.
---------------------------------------------------------------------------
export type PackDef = {
	id: string,
	displayName: string,
	priceCurrency: number,
	cardCount: number,
	luckMultiplier: number,
	portalChoice: boolean,
}

Economy.packs = {
	{
		id = "SmallPack",
		displayName = "Kleines Pack",
		priceCurrency = 250,
		cardCount = 3,
		luckMultiplier = 100,
		portalChoice = true,
	},
	{
		id = "BigPack",
		displayName = "Grosses Pack",
		priceCurrency = 1200,
		cardCount = 5,
		luckMultiplier = 400,
		portalChoice = true,
	},
	{
		id = "MegaPack",
		displayName = "Mega-Pack",
		priceCurrency = 5000,
		cardCount = 10,
		luckMultiplier = 1000,
		portalChoice = true,
	},
} :: { PackDef }

function Economy.getPack(id: string): PackDef?
	for _, pack in Economy.packs do
		if pack.id == id then
			return pack
		end
	end
	return nil
end

return Economy
