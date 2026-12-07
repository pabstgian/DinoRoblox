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

--- Kosten einer Fusion in Zweitwährung. Beide Eltern-Dinos werden verbraucht.
Economy.fusionCost = 250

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
-- etwas besser als das kleinere. Legendär ist pro Karte bei 2 % gedeckelt (Luck.rarityMaxProbability).
-- Preise unverändert (offen, Designer-Entscheid 4): gemessen an den neuen Fossilien-Einnahmen sind sie hoch.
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
		priceCurrency = 600,
		cardCount = 3,
		luckMultiplier = 100,
		portalChoice = true,
	},
	{
		id = "BigPack",
		displayName = "Grosses Pack",
		priceCurrency = 2500,
		cardCount = 5,
		luckMultiplier = 400,
		portalChoice = true,
	},
	{
		id = "MegaPack",
		displayName = "Mega-Pack",
		priceCurrency = 10000,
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
