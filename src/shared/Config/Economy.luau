--!strict
--[[
	Economy.luau – Münzen (Hauptwährung), Fossilien (Zweitwährung), Belohnungen pro Kampf, Fusion, Verkauf, Packs.

	Alle Beträge sind OFFENE Standardwerte und hier zentral änderbar.
	Der SERVER vergibt und zieht alles ab; der Client zeigt nur an.

	Münzen-Wirtschaft (Designer-Entscheid 08.12.2026, docs/balancing.md 18):
	- Münzen = Hauptwährung (Economy.coins): aus dem Verkauf, aus Kämpfen und von den Pets. Der Rebirth setzt sie auf 0.
	- Fossilien = Zweitwährung (Economy.currency): Labor, Rebirth, Spezial-Packs (Welle B). Bleiben beim Rebirth.
	- Welle B 08.12.2026: Packs (Economy.packs, unten): 7 Münzen-Packs (Stufe 1–7) und 3 Spezial-Packs gegen Fossilien.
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
		--- Offline-Einkommen (Designer-Entscheid 08.12.2026, ersetzt "offline nichts" aus Welle A;
		--- docs/systeme/Companions.md): beim nächsten Beitritt gibt es
		---     Münzen = Rate × min(Offline-Sekunden, offlineMaxSeconds) × offlineFactor
		--- Rate = Münzen/s der beim Verlassen ausgerüsteten Pets (Level, Variante, Hybrid, Rebirth-Trait "Münzen"),
		--- höchstens die Rate beim Laden (so rettet nichts Einkommen über einen Rebirth). Zeit = os.time des Servers.
		--- false = aus (alter Stempel bleibt liegen und wirkt nicht).
		offlineEnabled = true,
		offlineFactor = 1,
		--- Höchstens 1 Stunde (Designer).
		offlineMaxSeconds = 3600,
		--- Zusätzlicher Münz-Deckel pro Gutschrift (0 = keiner; die Rate ist schon mit maxPerSecond gedeckelt).
		offlineCap = 0,
		--- Zeitstempel auch während des Spielens so oft neu (Schutz, falls der Server abstürzt, ohne dass
		--- "Verlassen" läuft; dann zählt höchstens diese Zeit doppelt).
		offlineStampSeconds = 60,
		--- Die Meldung "Willkommen zurück" kommt so viele Sekunden nach dem Laden (Oberfläche baut sich noch auf)
		--- und nur ab offlineNoticeMinSeconds Abwesenheit (kurzer Server-Wechsel: nur die schwebende Zahl).
		offlineNoticeDelaySeconds = 6,
		offlineNoticeMinSeconds = 60,
		--- {coins} = gutgeschriebene Münzen, {time} = Abwesenheit ("45 Min.", "1 Std.").
		offlineText = "Willkommen zurück! Deine Pets haben {coins} Münzen verdient ({time}).",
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
-- Welle B 08.12.2026 (Designer-Entscheid "10 Packs", docs/balancing.md 19): gelöst über `capMultiplier` (eigener,
-- höherer Deckel pro Pack für Legendär/Mythisch/Secret). Dazu 7 Münzen-Packs (Stufe 1–7, "Ebenen").
---------------------------------------------------------------------------
export type PackDef = {
	id: string,
	displayName: string,
	--- Welle B 08.12.2026: Währung "Coins" (Münzen, Hauptwährung) oder "Fossils" (Fossilien, Spezial-Packs).
	currency: string,
	--- Preis in Fossilien (Spezial-Packs). Der Saison-Pass rechnet Pack-Belohnungen damit in Fossilien um. Münzen-Packs: 0.
	priceCurrency: number,
	--- Welle B 08.12.2026: Preis in Münzen (Münzen-Packs). Spezial-Packs: 0.
	priceCoins: number,
	cardCount: number,
	luckMultiplier: number,
	--- Welle B 08.12.2026: Faktor auf den Deckel pro Karte (Luck.rarityMaxProbability) der Seltenheiten in
	--- Economy.packCapRarities. 1 = gleiche Deckel wie beim Gratis-Ziehen.
	capMultiplier: number,
	--- true: der Spieler wählt die Etappe (nur offene, Spezial-Packs). false: fester Pool der Stufe (maxStage).
	portalChoice: boolean,
	--- Welle B 08.12.2026, Münzen-Packs: Stufe ("Ebene") 1..7 und letzte Etappe des Pools. Pool = alle Arten der
	--- Etappen bis einschliesslich maxStage (Reihenfolge Worlds.stageOrder, mit geliehenen Arten).
	tier: number?,
	maxStage: string?,
}

--[[
	Welle B 08.12.2026 (Designer-Entscheid "10 Packs", Begründung docs/balancing.md 19, Simulation Abschnitt 14
	"Packs"): 7 Münzen-Packs (Stufe 1–7) + 3 Spezial-Packs gegen Fossilien.

	Münzen-Packs (Hauptwährung, Senke für die Münzen, die der Rebirth sonst auf 0 setzt):
	- Preis je Stufe ×3–×5. Faustregel (Kurz-Spieler, ohne Pack-Käufe gerechnet): Stufe k ist etwa zur Mitte des
	  Durchgangs leistbar, in dem der Münzstand den Preis erreicht: Stufe 1 im 1. Durchgang (Min. 6), Stufe 2 im 4.,
	  Stufe 3 im 8., Stufe 4 im 9., Stufe 5 im 13., Stufe 6 im 17., Stufe 7 ab ca. 20 Rebirths (Mythisch-Pets).
	- Pool an die STUFE gekoppelt (nicht an die Etappen des Spielers): jede Stufe nimmt weitere Etappen dazu, Stufe 7
	  enthält alle 124 Arten. Etappen-Sperren gelten für Packs NICHT (bewusste Abkürzung: "Geld kauft bessere Packs").
	  Hebel: Packs.requireStageUnlocked.
	- Glück × (wirkt vor allem in frühen Durchgängen, solange Mythisch/Secret unter dem Deckel liegen) und Deckel ×
	  (wirkt in späten Durchgängen, wenn das Glück die Deckel ohnehin erreicht).
	Spezial-Packs (Fossilien, bleiben beim Rebirth): Etappe frei wählbar (nur offene), sehr hohes Glück, Deckel ×2/×3/×5.
	IDs SmallPack/BigPack/MegaPack bleiben (Saison-Pass-Belohnungen verweisen darauf). Alle Werte OFFEN.
	Balancing C2 08.12.2026 (docs/balancing.md 20): Stufe 6/7 6 Mio. / 20 Mio. -> 4 Mio. / 12 Mio. (Vorschlag B1).
	Erster Kauf Stufe 7 (Kurz, kaufend) 37,4 -> 20,8 Std. Spielzeit; bis 3 Std. Spielzeit ändert sich nichts.
]]
Economy.packs = {
	-- Münzen-Packs, Stufe 1–7
	{
		id = "CoinPack1",
		displayName = "Knochen-Pack",
		currency = "Coins",
		priceCurrency = 0,
		priceCoins = 7500,
		cardCount = 3,
		luckMultiplier = 3,
		capMultiplier = 1,
		portalChoice = false,
		tier = 1,
		maxStage = "Trias_3",
	},
	{
		id = "CoinPack2",
		displayName = "Stein-Pack",
		currency = "Coins",
		priceCurrency = 0,
		priceCoins = 40000,
		cardCount = 4,
		luckMultiplier = 5,
		capMultiplier = 1,
		portalChoice = false,
		tier = 2,
		maxStage = "Jura_2",
	},
	{
		id = "CoinPack3",
		displayName = "Bronze-Pack",
		currency = "Coins",
		priceCurrency = 0,
		priceCoins = 150000,
		cardCount = 5,
		luckMultiplier = 8,
		capMultiplier = 1.5,
		portalChoice = false,
		tier = 3,
		maxStage = "Kreide_1",
	},
	{
		id = "CoinPack4",
		displayName = "Silber-Pack",
		currency = "Coins",
		priceCurrency = 0,
		priceCoins = 500000,
		cardCount = 6,
		luckMultiplier = 12,
		capMultiplier = 2,
		portalChoice = false,
		tier = 4,
		maxStage = "Kreide_3",
	},
	{
		id = "CoinPack5",
		displayName = "Kristall-Pack",
		currency = "Coins",
		priceCurrency = 0,
		priceCoins = 2000000,
		cardCount = 8,
		luckMultiplier = 20,
		capMultiplier = 3,
		portalChoice = false,
		tier = 5,
		maxStage = "Eiszeit_1",
	},
	{
		id = "CoinPack6",
		displayName = "Vulkan-Pack",
		currency = "Coins",
		priceCurrency = 0,
		priceCoins = 4000000, -- C2 08.12.2026, vorher 6'000'000
		cardCount = 10,
		luckMultiplier = 30,
		capMultiplier = 4,
		portalChoice = false,
		tier = 6,
		maxStage = "Eiszeit_2",
	},
	{
		id = "CoinPack7",
		displayName = "Meteor-Pack",
		currency = "Coins",
		priceCurrency = 0,
		priceCoins = 12000000, -- C2 08.12.2026, vorher 20'000'000
		cardCount = 12,
		luckMultiplier = 50,
		capMultiplier = 5,
		portalChoice = false,
		tier = 7,
		maxStage = "Eiszeit_3",
	},
	-- Spezial-Packs gegen Fossilien (IDs wie bisher)
	{
		id = "SmallPack",
		displayName = "Kleines Fossil-Pack",
		currency = "Fossils",
		priceCurrency = 250,
		priceCoins = 0,
		cardCount = 3,
		luckMultiplier = 100,
		capMultiplier = 2,
		portalChoice = true,
	},
	{
		id = "BigPack",
		displayName = "Grosses Fossil-Pack",
		currency = "Fossils",
		priceCurrency = 1200,
		priceCoins = 0,
		cardCount = 5,
		luckMultiplier = 400,
		capMultiplier = 3,
		portalChoice = true,
	},
	{
		id = "MegaPack",
		displayName = "Mega-Fossil-Pack",
		currency = "Fossils",
		priceCurrency = 5000,
		priceCoins = 0,
		cardCount = 10,
		luckMultiplier = 1000,
		capMultiplier = 5,
		portalChoice = true,
	},
} :: { PackDef }

--- Welle B 08.12.2026: Seltenheiten, deren Deckel pro Karte `capMultiplier` eines Packs anhebt. Episch und häufiger
--- behalten ihre Deckel (sonst würde Episch Gewöhnlich verdrängen). Summe aller Deckel bei ×5: 0,686 < maxNonCommonShare.
Economy.packCapRarities = { "Legendary", "Mythic", "Secret" }

function Economy.getPack(id: string): PackDef?
	for _, pack in Economy.packs do
		if pack.id == id then
			return pack
		end
	end
	return nil
end

return Economy
