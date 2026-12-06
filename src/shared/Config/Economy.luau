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

Economy.sellPrice = {
	Common = 1,
	Uncommon = 3,
	Rare = 10,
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

--- Verkaufspreis eines Dinos (mindestens 1).
function Economy.getSellPrice(rarityId: string, variantId: string, isHybrid: boolean): number
	local base = Economy.sellPrice[rarityId] or 0
	local variant = Economy.variantSellMultiplier[variantId] or 1
	local hybrid = if isHybrid then Economy.hybridSellMultiplier else 1
	return math.max(1, math.floor(base * variant * hybrid))
end

---------------------------------------------------------------------------
-- Packs (mit Zweitwährung gekauft: "bessere Packs").
-- luckMultiplier wirkt wie mehr Glück NUR auf die Seltenheit (Luck.rarityProbabilities,
-- Parameter extraMultiplier). Varianten bleiben unverändert.
-- Der Spieler wählt beim Kauf das Portal (portalChoice).
-- Die Chancen jedes Packs müssen vor dem Kauf sichtbar sein.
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
		luckMultiplier = 1.5,
		portalChoice = true,
	},
	{
		id = "BigPack",
		displayName = "Grosses Pack",
		priceCurrency = 2500,
		cardCount = 5,
		luckMultiplier = 2.5,
		portalChoice = true,
	},
	{
		id = "MegaPack",
		displayName = "Mega-Pack",
		priceCurrency = 10000,
		cardCount = 10,
		luckMultiplier = 4,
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
