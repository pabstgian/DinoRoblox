--!strict
--[[
	Economy.luau – Münzen (Hauptwährung), Fossilien (Zweitwährung), Belohnungen pro Kampf, Fusion, Verkauf, Packs.

	Alle Beträge sind OFFENE Standardwerte und hier zentral änderbar.
	Der SERVER vergibt und zieht alles ab; der Client zeigt nur an.

	Münzen-Wirtschaft (Designer-Entscheid 08.12.2026, docs/balancing.md 18):
	- Münzen = Hauptwährung (Economy.coins): aus dem Verkauf, aus Kämpfen und von den Pets. Der Rebirth setzt sie auf 0.
	- Fossilien = Zweitwährung (Economy.currency): Labor, Rebirth, Spezial-Packs (Welle B). Bleiben beim Rebirth.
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

--- Zweitwährung (Fossilien) pro Kampf.
--- Münzen-Wirtschaft 08.12.2026: 2 / 0 -> 100 / 30. Der Verkauf bringt jetzt Münzen statt Fossilien; die Fossilien
--- aus dem Verkauf (Episch-Doppelte, vorher 97 % aller Fossilien) fallen weg. Kämpfe ersetzen sie ("Siege führen
--- schneller zum Rebirth"): ca. 13 Fossilien pro Minute im Mix, etwa so viel wie vorher mit Verkauf. Simulation:
--- Rebirth-Durchgänge (Kurz) 12 / 10 / 12 / 20 / 16 / 20 / 25 / 31 / 42 / 44 Min. statt 15 / 16 / 19 / 22 / 27 / ...
--- Begründung: docs/balancing.md 18.3. OFFEN.
Economy.currencyPerWin = 100
Economy.currencyPerLoss = 30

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
-- Münzen (Hauptwährung, Designer-Entscheid 08.12.2026, docs/balancing.md 18)
-- Server: Data.addCoins / Data.spendCoins / Data.getCoins (src/server/Data/init.luau), Profilfeld `coins`.
-- Verkauf (InventoryService) und Kämpfe (BattleService) lesen diesen Block; `petIncome` gehört den Pets
-- (CompanionService, Wirtschaft-Agent A2). Alle Werte OFFEN.
---------------------------------------------------------------------------

Economy.coins = {
	id = "Coins",
	displayName = "Münzen",
	displayNameSingular = "Münze",

	--- Verkaufspreis in Münzen je Seltenheit (vor Variante und Hybrid). Kräftig gestaffelt: jede Stufe ist
	--- 4–20-mal so viel wert wie die vorige. Ersetzt die Fossilien-Preise (bis 08.12.2026: 0 / 0 / 0 / 40 / 200 /
	--- 1'200 / 8'000 Fossilien). Gewöhnlich bringt jetzt auch etwas: Verkaufen lohnt sich immer.
	sellPrice = {
		Common = 5,
		Uncommon = 20,
		Rare = 80,
		Epic = 300,
		Legendary = 2500,
		Mythic = 50000,
		Secret = 1000000,
	} :: { [string]: number },

	--- Faktor auf den Verkaufspreis je Variante (gleiche Staffel wie bisher bei den Fossilien).
	variantMultiplier = {
		None = 1,
		Gold = 2,
		Diamond = 4,
		Shadow = 8,
		Neon = 15,
		Galaxy = 30,
		Rainbow = 60,
	} :: { [string]: number },

	--- Faktor auf den Verkaufspreis für Hybride.
	hybridMultiplier = 2,

	--- Münzen pro Kampf ("Kämpfen soll sich klar lohnen"). Nur belohnte Kämpfe (gleiche Regeln wie Fossilien und
	--- XP: Freundeskampf ohne Belohnung, Aufgeben, AFK, Tagesgrenzen; Config/Battle.luau). raid = Boss-Raid gewonnen,
	--- raidLoss = Boss-Raid verloren. Ein Sieg ist etwa so viel wert wie 7 verkaufte Episch-Karten; eine Minute Kampf
	--- (ca. 0,4 Kämpfe) bringt so etwa gleich viele Münzen wie eine Minute Ziehen und Verkaufen am Anfang eines
	--- Durchgangs, dazu Glück, Fossilien und XP.
	battleReward = {
		win = 2000,
		loss = 500,
		raid = 5000,
		raidLoss = 1000,
	},

	--- Kampf-Münzen wachsen mit den Pets mit: ein Kampf bringt mindestens `battleReward`, sonst so viele Münzen,
	--- wie die ausgerüsteten Pets in dieser Zeit verdienen (Sekunden × Münzen/s, serverseitig aus dem Profil,
	--- CompanionService.getCoinsPerSecond). Ein Kampf dauert ca. 150 s; ein Sieg zahlt 3 Min. Pet-Einkommen, also mehr
	--- als die Pets in derselben Zeit. Ohne diese Kopplung wären Kampf-Münzen ab ca. 30 Min. bedeutungslos
	--- (Simulation: Pets nach 1 Std. ca. 5'600/Min., Kampf 250/Min.). 0 = Kopplung aus. OFFEN.
	battlePetSeconds = {
		win = 180,
		loss = 45,
		raid = 450,
		raidLoss = 90,
	},

	--- Haken für spätere Events: Faktor auf alle Münzen aus Verkauf und Kampf (1 = aus).
	eventMultiplier = 1,

	--- Pets (Welle A 08.12.2026, Pets-Agent A2; Formel: Config/Companions.luau getPetIncome, Gutschrift:
	--- CompanionService). Münzen pro Sekunde je ausgerüstetem Pet, nur bei aktiver Spielzeit (nicht AFK):
	---     baseByRarity[Seltenheit] × min(1 + perLevel × (Level − 1), maxLevelFactor) × variantMultiplier × (Hybrid: hybridMultiplier)
	--- Gestaffelt wie der Verkauf: ein Pet verdient seinen eigenen Verkaufspreis in 10 s (Gewöhnlich) bis 400 s
	--- (Secret). 3 frühe Pets (Gewöhnlich bis Selten) bringen ca. 2–5 Münzen/s, also rund ein Drittel bis die Hälfte
	--- dessen, was eine Minute Kampf oder Ziehen bringt (ca. 8/s); sie laufen beim Kämpfen und Ziehen mit. Alle Werte OFFEN.
	petIncome = {
		baseByRarity = {
			Common = 0.5,
			Uncommon = 1,
			Rare = 2.5,
			Epic = 6,
			Legendary = 25,
			Mythic = 250,
			Secret = 2500,
		} :: { [string]: number },
		--- +2 % je Level über 1 (Level 10 ×1,18, Level 50 ×1,98, Level 100 ×2,98). maxLevelFactor = Schutz (0 = aus).
		perLevel = 0.02,
		maxLevelFactor = 25,
		--- Faktor je Variante (sanfter als beim Verkauf, weil ein Pet dauerhaft läuft).
		variantMultiplier = {
			None = 1,
			Gold = 1.5,
			Diamond = 2,
			Shadow = 3,
			Neon = 5,
			Galaxy = 8,
			Rainbow = 12,
		} :: { [string]: number },
		--- Hybride geben mehr (gleich wie beim Verkauf).
		hybridMultiplier = 2,
		--- Gutschrift alle tickSeconds Sekunden (Server). Höchstens maxElapsedSeconds pro Gutschrift (Deckel gegen
		--- Ruckler und Zeitsprünge), höchstens maxPerSecond für alle Pets eines Spielers zusammen (Schutz gegen Konfig-Fehler).
		tickSeconds = 5,
		maxElapsedSeconds = 15,
		maxPerSecond = 10000000,
		--- Offline (Entscheid Welle A, docs/systeme/Companions.md): offlineCap = 0 = offline gibt es NICHTS.
		--- Wird offlineCap > 0 gesetzt: beim nächsten Laden höchstens offlineCap Münzen =
		--- min(abwesende Sekunden (höchstens offlineMaxSeconds) × Rate beim Verlassen × offlineFactor, offlineCap).
		offlineCap = 0,
		offlineFactor = 0.1,
		offlineMaxSeconds = 8 * 3600,
	},
}

--- Verkaufspreis eines Dinos in MÜNZEN (ganze Zahl >= 0). Münzen-Wirtschaft 08.12.2026: vorher Fossilien.
--- Ohne Event-Faktor (den rechnet der Verkauf dazu, InventoryService.getSellPrice).
function Economy.getSellPrice(rarityId: string, variantId: string, isHybrid: boolean): number
	local coins = Economy.coins
	local base = coins.sellPrice[rarityId] or 0
	local variant = coins.variantMultiplier[variantId] or 1
	local hybrid = if isHybrid then coins.hybridMultiplier else 1
	local price = math.floor(base * variant * hybrid)
	if price ~= price or price < 0 or price == math.huge then
		return 0
	end
	return price
end

--- Münzen für ein Kampfergebnis (ohne Event-Faktor). kind = "win" | "loss" | "raid" | "raidLoss".
--- petCoinsPerSecond (optional, serverseitig berechnet): Pet-Einkommen des Spielers; Ergebnis ist dann
--- max(battleReward[kind], battlePetSeconds[kind] × petCoinsPerSecond).
function Economy.getBattleCoins(kind: string, petCoinsPerSecond: number?): number
	local function clean(value: any): number
		if type(value) ~= "number" or value ~= value or value < 0 or value == math.huge then
			return 0
		end
		return value
	end
	local flat = clean((Economy.coins.battleReward :: any)[kind])
	local rate = clean(petCoinsPerSecond)
	local seconds = clean(((Economy.coins :: any).battlePetSeconds or {})[kind])
	return math.floor(math.max(flat, rate * seconds))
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
