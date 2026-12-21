--!strict
--[[
	Economy.luau – Münzen (Hauptwährung), Fossilien (Zweitwährung), Belohnungen pro Kampf, Fusion, Verkauf.

	Alle Beträge sind OFFENE Standardwerte und hier zentral änderbar.
	Der SERVER vergibt und zieht alles ab; der Client zeigt nur an.

	Münzen-Wirtschaft (Designer-Entscheid 08.12.2026, docs/balancing.md 18):
	- Münzen = Hauptwährung (Economy.coins): aus dem Verkauf, aus Kämpfen und von den Pets. Der Rebirth setzt sie auf 0.
	- Fossilien = Zweitwährung (Economy.currency): Labor, Rebirth, Fossil-Eier und Spezial-Eier. Bleiben beim Rebirth.
	- Eier statt Packs 09.12.2026: Ei-Preise stehen in Config/Eggs.luau (Economy.packs ist leer, siehe unten).
]]

-- Eier statt Packs 09.12.2026: Ei-Werte für Economy.getPack (Eggs.luau lädt nichts, kein Kreis)
local Eggs = require(script.Parent.Eggs)

local Economy = {}

--- Zweitwährung. Name ist offen; Standard "Fossilien" (passt zu "Fossilisieren").
Economy.currency = {
	id = "Fossils",
	displayName = "Fossils",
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
--- 10.12.2026: Niederlage = 10 % des Siegs (vorher 30), "ein bisschen, aber lang nicht so viel".
--- 11.12.2026 (Wunsch des Nutzers: "ein Match und dann 10-mal das Knochen-Ei öffnen ... viel weniger"): 100 / 10 -> 10 / 1.
--- Ein Fossil-Ei (Trias 20) kostet jetzt etwa 2 Siege. Trainer-Belohnungen (Config/Trainers) bleiben.
--- 19.12.2026 (Wunsch des Nutzers: Belohnung für Sieg und Niederlage 30 % weniger): 10 / 1 -> 7 / 0,7.
--- Gerundet wird erst nach allen Faktoren (BattleService).
Economy.currencyPerWin = 7
Economy.currencyPerLoss = 0.7
--- 19.12.2026 (Wunsch des Nutzers: "Knochen bei Rangkampf auch bekommen"): Im Rangkampf wachsen die Fossilien mit dem
--- höchsten offenen Zeitalter des Spielers. Vorher überall 10 / 1, ab Jura kaum spürbar (billigstes Knochen-Ei
--- 20 / 60 / 150 / 400). Faktor auf currencyPerWin und currencyPerLoss; Trainer und Raid bleiben gleich.
--- Sieg: Trias 7, Jura 14, Kreide 28, Eiszeit 70. Niederlage: 1 / 1 / 3 / 7.
Economy.rankedFossilMultiplier = { Trias = 1, Jura = 2, Kreide = 4, Eiszeit = 10 } :: { [string]: number }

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
-- 15.12.2026 (Wunsch des Nutzers): nur Mythisch und Geheim billiger; Bezahlt wird mit Lab.costMultiplier 0,7:
-- Gewöhnlich 18 / Ungewöhnlich 35 / Selten 70 / Episch 140 / Legendär 280 / Mythisch 400 / Geheim 800 (vorher 700 / 1750).
Economy.fusionCostByRarity = {
	Common = 25,
	Uncommon = 50,
	Rare = 100,
	Epic = 200,
	Legendary = 400,
	Mythic = 571,
	Secret = 1143,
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
	displayName = "Coins",
	displayNameSingular = "Coin",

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
		Shadow = 15,
		Neon = 30,
		Galaxy = 60,
		Rainbow = 8,
	} :: { [string]: number },

	--- Faktor auf den Verkaufspreis für Hybride.
	hybridMultiplier = 2,

	--- Münzen pro Kampf ("Kämpfen soll sich klar lohnen"). Nur belohnte Kämpfe (gleiche Regeln wie Fossilien und
	--- XP: Freundeskampf ohne Belohnung, Aufgeben, AFK, Tagesgrenzen; Config/Battle.luau). raid = Boss-Raid gewonnen,
	--- raidLoss = Boss-Raid verloren. Ein Sieg ist etwa so viel wert wie 7 verkaufte Episch-Karten; eine Minute Kampf
	--- (ca. 0,4 Kämpfe) bringt so etwa gleich viele Münzen wie eine Minute Ziehen und Verkaufen am Anfang eines
	--- Durchgangs, dazu Glück, Fossilien und XP.
	--- 10.12.2026: loss = 10 % von win (vorher 500 = 25 %); gilt auch für verlorene Trainer-Kämpfe.
	battleReward = {
		-- 19.12.2026 (Wunsch des Nutzers): alle 30 % weniger (vorher 2000 / 200 / 5000 / 1000)
		win = 1400,
		loss = 140,
		raid = 3500,
		raidLoss = 700,
	},

	--- Kampf-Münzen wachsen mit den Pets mit: ein Kampf bringt mindestens `battleReward`, sonst so viele Münzen,
	--- wie die ausgerüsteten Pets in dieser Zeit verdienen (Sekunden × Münzen/s, serverseitig aus dem Profil,
	--- CompanionService.getCoinsPerSecond). Ein Kampf dauert ca. 150 s; ein Sieg zahlt 3 Min. Pet-Einkommen, also mehr
	--- als die Pets in derselben Zeit. Ohne diese Kopplung wären Kampf-Münzen ab ca. 30 Min. bedeutungslos
	--- (Simulation: Pets nach 1 Std. ca. 5'600/Min., Kampf 250/Min.). 0 = Kopplung aus. OFFEN.
	--- 13.12.2026: Pet-Einkommen ×5 (petIncome.incomeMultiplier). Damit die Kampf-Münzen gleich bleiben, sind diese
	--- Sekunden durch 5 geteilt (vorher win 180, loss 18, raid 450, raidLoss 90).
	battlePetSeconds = {
		-- 19.12.2026 (Wunsch des Nutzers): alle 30 % weniger (vorher 36 / 3,6 / 90 / 18)
		win = 25.2,
		loss = 2.52, -- 10.12.2026: 10 % von win
		raid = 63,
		raidLoss = 12.6,
	},

	--- Haken für spätere Events: Faktor auf alle Münzen aus Verkauf und Kampf (1 = aus).
	eventMultiplier = 1,

	--- Drei gewöhnliche Pets auf Level 1 verdienen zusammen den Listenpreis ihres Eis in 20 aktiven Sekunden.
	--- In aktuellen Eiern folgen auf Common direkt Rare, Epic und Legendary. Uncommon ist nur für Altbestände.
	petIncome = {
		secondsPerEgg = 18.18, -- 15.12.2026 (Wunsch des Nutzers): Pet-Einnahmen +10 % (vorher 20)
		--- 15.12.2026 (Wunsch des Nutzers: im Jura viel zu viele Münzen, mit mythischen Pets 5000-6000/s bei Eiern um
		--- 30'000): Pet-Einkommen je Zeitalter des Herkunfts-Eis (bei Hybriden das Ei des Elternteils). Fehlt = 1.
		--- Ab Jura alle Zeitalter gleich, sonst bringt das erste Kreide-Ei plötzlich das Doppelte des letzten Jura-Eis.
		ageFactor = { Jura = 0.3, Kreide = 0.3, Eiszeit = 0.3 },
		referenceTeamSize = 3,
		rarityFactor = {
			Common = 1,
			Uncommon = 1.025,
			Rare = 1.05,
			Epic = 1.10,
			Legendary = 1.15,
			Mythic = 1.20,
			Secret = 1.25,
		} :: { [string]: number },
		--- Nur für alte Arten ohne Herkunfts- oder Heim-Ei.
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
			Shadow = 5,
			Neon = 8,
			Galaxy = 12,
			Rainbow = 3,
		} :: { [string]: number },
		--- Hybride geben mehr (gleich wie beim Verkauf).
		hybridMultiplier = 2,
		--- Alter ×5-Faktor nur für denselben Altbestand. Für Eier gilt secondsPerEgg.
		incomeMultiplier = 5,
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
		offlineText = "Welcome back! Your pets earned {coins} coins ({time}).",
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
-- Packs -> Eier (Neubau "Eier statt Packs", 09.12.2026)
-- Die 10 Packs (7 Münzen-Packs Stufe 1–7, 3 Spezial-Packs gegen Fossilien, Welle B 08.12.2026) sind entfallen.
-- Preise, Währung, Pool, Glück- und Deckel-Faktor stehen jetzt je Ei in Config/Eggs.luau (Quelle der Wahrheit),
-- die Chancen-Formel in Config/Packs.luau (Adapter über die Eier, Packs.eggOdds). Hier bleiben nur
-- Economy.packCapRarities und ein kompatibles Economy.getPack. Begründung der alten Werte: Git-Geschichte und
-- docs/balancing.md 19.
---------------------------------------------------------------------------
export type PackDef = {
	id: string,
	displayName: string,
	--- "Coins" (Münzen) oder "Fossils" (Fossilien)
	currency: string,
	--- Preis in Fossilien (Fossil-Eier, Spezial-Ei), sonst 0
	priceCurrency: number,
	--- Preis in Münzen (Münzen-Eier), sonst 0
	priceCoins: number,
	--- immer 1 (1 Ei = 1 Dino)
	cardCount: number,
	luckMultiplier: number,
	--- Faktor auf den Deckel pro Karte (Luck.rarityMaxProbability) der Seltenheiten in Economy.packCapRarities
	capMultiplier: number,
	--- immer false (Eier haben einen festen Pool)
	portalChoice: boolean,
	--- Stufe der Tribüne (1 = Trias), maxStage veraltet (immer nil)
	tier: number?,
	maxStage: string?,
}

--- Veraltet (09.12.2026): LEER. Bleibt nur, damit Werkzeuge, die das Feld lesen (tools/sim, tools/uiview), nicht
--- abbrechen. Die Eier stehen in Config/Eggs.luau.
Economy.packs = {} :: { PackDef }

--- Welle B 08.12.2026: Seltenheiten, deren Deckel pro Karte `capMultiplier` eines Eis (früher Packs) anhebt.
--- Episch und häufiger behalten ihre Deckel (sonst würde Episch Gewöhnlich verdrängen).
Economy.packCapRarities = { "Legendary", "Mythic", "Secret" }

--- Kompatibel (09.12.2026): Ei als PackDef (Werte aus Config/Eggs.luau) oder nil. Nur Ei-Ids ("Trias_5");
--- alte Pack-IDs (SmallPack/BigPack/MegaPack) übersetzt Eggs.fromLegacyPack mit dem Fortschritt des Spielers.
function Economy.getPack(id: string): PackDef?
	local egg = Eggs.get(id)
	if egg == nil then
		return nil
	end
	local coins = egg.currency == "Coins"
	return {
		id = egg.id,
		displayName = egg.displayName,
		currency = egg.currency,
		priceCurrency = if coins then 0 else egg.price,
		priceCoins = if coins then egg.price else 0,
		cardCount = 1,
		luckMultiplier = egg.luckMultiplier,
		capMultiplier = egg.capMultiplier,
		portalChoice = false,
		tier = egg.tier,
		maxStage = nil,
	}
end

return Economy
