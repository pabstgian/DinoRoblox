--!strict
--[[
	Eggs.luau – Eier der Eier-Tribüne (Neubau, 09.12.2026). Laden mit:

	    local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)

	Entscheide des Nutzers (09.12.2026, Vorschlag freigegeben):
	- 4 Zeitalter = 4 Stufen der Eier-Tribüne. Ab Spielstart sind ALLE 28 Eier sichtbar.
	- Pro Zeitalter 7 Eier: 4 Münzen-Eier ("Coins"), 2 Fossil-Eier ("Fossils"), 1 Spezial-Ei ("Special", kostet
	  Fossilien, goldener Rahmen und Schild "SPECIAL").
	- Nicht freigeschaltete Eier zeigen "Locked". Freischalten über 3 Trainer und 1 Boss je Zeitalter (Arena).
	- 1 Ei = 1 Dino. Es gibt KEIN Gratis-Ziehen mehr: alle Eier kosten (Münzen oder Fossilien).
	- Seltenheiten in den Eiern: Gewöhnlich, Selten, Episch, Legendär, Mythisch. Secret gibt es nur im Spezial-Ei.
	- Alle 124 Arten liegen in einem Ei (Nachtrag 09.12.2026). Arten je Standard-Ei: Trias 3, Jura 4 (Jura_4: 5),
	  Kreide 8, 9, 8, 9, 9, 6, Eiszeit 4, 4, 5, 5, 5, 5. Hybride gibt es nur aus der Fusion, nie aus Eiern.
	  Ungewöhnlich zieht nie mehr (die ID bleibt für alte Spielstände und Hybride).
	- Rebirth (22.12.2026): Trainer-/Boss-Siege und Eier bleiben. Trainer werden je Rebirth etwas stärker
	  (Trainers.rebirthScale). Rebirth ist in jedem Zeitalter möglich (nicht erst nach dem Eiszeit-Boss).

	Ziehen (Server, DrawService): zuerst die Seltenheit (seit 10.12.2026 FESTE Chancen je Platz, Eggs.fixedOdds; nur
	gekauftes Glück verschiebt sie, Packs.eggOdds), dann eine Art dieser Seltenheit aus dem Ei. Fehlt die gewürfelte
	Seltenheit im Ei, gilt die nächste vorhandene DARUNTER, sonst die nächste DARÜBER (Fossil-Eier haben kein
	Gewöhnlich; das Spezial-Ei liefert seit 13.12.2026 mindestens Episch). Varianten: feste Chancen, im Spezial-Ei ×
	variantMultipliers. Die Seltenheit einer Art steht in Data/DinoStats.luau und muss Eggs.rarityPlan entsprechen.

	Freischalten (Fortschritt je Durchgang, Profil): progress[Zeitalter] = 0..4 (0 = nichts, 1..3 = Trainer 1..3
	besiegt, 4 = Boss besiegt; Trainer nur der Reihe nach). Ein Zeitalter ist offen, wenn es Trias ist oder der Boss
	des vorigen Zeitalters besiegt ist. In einem offenen Zeitalter ist jedes Ei mit unlockStep <= progress offen:

	    Platz      1   2   3   4   5   6   7
	    unlockStep 0   1   2   3   2   3   4      (0 = sobald das Zeitalter offen ist, 4 = Boss)

	Vertrag Map <-> Spiellogik:
	- Map baut je Ei ein Model mit Attributen `EggId`, `PackId` (= EggId), `Age`, `EggSlot`, `EggKind`. Die Map liest
	  optional `price` und `currency`.
	- Server setzt das Spieler-Attribut `UnlockedEggs` (Text, Ids mit Komma getrennt, Eggs.encodeUnlocked). Der Client
	  blendet bei allen anderen Eiern "Locked" ein. `Eggs.isUnlocked(player, eggId)` liest das Attribut.
	- Kauf: ProximityPrompt `EggBuyPrompt` mit `LobbyAction = "EggBuy"` und `PackId = EggId` → Client →
	  Remote `Draw.BuyPack(eggId)`.
	- Ids, `age`, `tier`, `slot`, `kind`, `color`, `accent`, `displayName` bleiben stabil.
]]

export type EggKind = "Coins" | "Fossils" | "Special"

export type EggInfo = {
	id: string,
	--- Zeitalter-Id aus Map.ages ("Trias", "Jura", "Kreide", "Eiszeit")
	age: string,
	--- Stufe der Tribüne (1 = unten = Trias)
	tier: number,
	--- Platz innerhalb der Stufe, 1..7
	slot: number,
	kind: EggKind,
	displayName: string,
	--- Schalenfarbe (Platzhalter, bis echte Modelle da sind)
	color: Color3,
	--- Zweitfarbe für Flecken/Streifen
	accent: Color3,
	--- Währung: "Coins" (Münzen) oder "Fossils" (Fossilien)
	currency: string,
	--- Preis für 1 Ei in `currency` (ganze Zahl). Rebirth-Trait "Packs günstiger" wirkt darauf.
	price: number,
	--- Dino-IDs im Ei (Standard-Ei: 3–5, Spezial-Ei: 7)
	pool: { string },
	--- Faktor auf das eigene Gesamtglück (nur Seltenheit, nie Varianten)
	luckMultiplier: number,
	--- Faktor auf den Deckel pro Karte (Luck.rarityMaxProbability) für Economy.packCapRarities
	capMultiplier: number,
	--- Fortschritt im Zeitalter, ab dem das Ei offen ist (0 = Zeitalter offen, 1..3 = Trainer, 4 = Boss)
	unlockStep: number,
	--- Faktor je Variante (nur Spezial-Ei; sonst leer). Stapelt mit den Rebirth-Traits.
	variantMultipliers: { [string]: number },
	--- true = Secret kann kommen (nur Spezial-Ei)
	allowSecret: boolean,
}

--- Fortschritt eines Durchgangs: [Zeitalter] = 0..4 (fehlend = 0).
export type Progress = { [string]: number }

local Eggs = {}

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

--- Name des Spieler-Attributs mit den offenen Eiern.
Eggs.ATTRIBUTE = "UnlockedEggs"

--- Trainer je Zeitalter (Schritt 1..3), danach der Boss (Schritt 4).
Eggs.TRAINER_COUNT = 3
Eggs.BOSS_STEP = 4

--- Reihenfolge der Zeitalter (= Tribünen-Stufen, = Map.ages).
Eggs.ageOrder = { "Trias", "Jura", "Kreide", "Eiszeit" }

--- Arten in Platz-Reihenfolge je Stufe.
Eggs.kindsPerTier = { "Coins", "Coins", "Coins", "Coins", "Fossils", "Fossils", "Special" } :: { EggKind }

--- Freischalt-Schritt je Platz (siehe oben).
Eggs.unlockStepBySlot = { 0, 1, 2, 3, 2, 3, 4 }

--- VERALTET seit 10.12.2026 (feste Chancen, Eggs.fixedOdds): Glück-Faktor und Deckel-Faktor je Platz. Bleiben nur
--- für alte Leser (PackInfo.luckMultiplier/capMultiplier); die Chancen-Formel liest sie nicht mehr.
Eggs.luckMultiplierBySlot = { 1, 2, 4, 8, 25, 60, 100 }
Eggs.capMultiplierBySlot = { 1, 1, 1.5, 2, 3, 4, 5 }

--[[
	FESTE CHANCEN je Platz (Entscheid des Nutzers 10.12.2026: "Es sind fixe Chancen ... Die bleiben immer gleich.").
	Gleich in allen 4 Zeitaltern. Siege, Serie, Rebirth, Pets und Spielzeit ändern sie NICHT mehr. Einzige Ausnahme:
	gekauftes Glück (Glück-Pässe, Glückstränke, Max-Glück, Server-Glück; Luck.compute, Packs.eggOdds). Summe je Zeile 1.
	Fehlt eine Seltenheit im Ei, geht ihr Anteil an die nächste vorhandene darunter (sonst darüber, Packs.resolveRarity):
	Fossil-Eier haben keine gewöhnlichen Arten, ihr Gewöhnlich-Anteil wird zu Selten.
	Varianten (Gold, Shiny, Rainbow, Shadow, Neon, Galaxy) sind davon NICHT betroffen (Variants, unverändert).

	    Platz        Gew.   Selten  Episch  Legendär  Mythisch  Secret
	    1 Münzen     70 %   25 %    4,5 %   0,45 %    0,05 %    –
	    2 Münzen     60 %   30 %    8,5 %   1,3 %     0,2 %     –
	    3 Münzen     50 %   34 %    13 %    2,5 %     0,5 %     –
	    4 Münzen     40 %   36 %    19 %    4 %       1 %       –
	    5 Fossil     30 %   45,5 %  18 %    5 %       1,5 %     –
	    6 Fossil     20 %   47,5 %  22 %    7,5 %     3 %       –
	    7 Spezial    –      –       55 %    35 %      9,9 %     0,1 %
	13.12.2026 (Wunsch des Nutzers): Fossil-Eier etwas seltener Episch/Legendär/Mythisch (vorher 5: 23/7/2 %,
	6: 28/10/4 %, der Rest geht zu Selten). Spezial-Ei: schlechteste Seltenheit Episch statt Legendär (vorher
	Legendär 80 %, Mythisch 19,9 %); dafür bekommt es die epischen Arten seines Zeitalters (unten bei den Pools).
]]
--- 15.12.2026 (Wunsch des Nutzers): feste Chancen je Platz. Epic/Legendär/Mythisch angehoben (Platz 1: 6 % / 1 % / 0,2 %),
--- Secret im Spezial-Ei 0,5 %. Selten (Rare) nimmt den Rest, Gewöhnlich bleibt wie bisher.
--- 15.12.2026 (später, Wunsch des Nutzers: "Legendäre, Mythische und Secret ein wenig seltener"): diese drei ×0,7.
--- Der frei gewordene Anteil geht je zur Hälfte an Selten und Episch (Spezial-Ei ohne Selten: ganz an Episch).
--- Vorher: 1 { 0.70, 0.228, 0.06, 0.01, 0.002 }, 2 { 0.60, 0.275, 0.10, 0.02, 0.005 }, 3 { 0.50, 0.29, 0.16, 0.04, 0.01 },
--- 4 { 0.40, 0.30, 0.22, 0.06, 0.02 }, 5 { 0.30, 0.38, 0.24, 0.06, 0.02 }, 6 { 0.20, 0.38, 0.28, 0.10, 0.04 },
--- 7 { Epic 0.525, Legendary 0.35, Mythic 0.12, Secret 0.005 } (Reihenfolge Gew., Selten, Episch, Legendär, Mythisch).
--- 16.12.2026 (Wunsch des Nutzers: "die krassen Dinos aus den Eiern ein wenig seltener", ein Kollege zieht mit ×8 Glück
--- aus Rebirths zu oft sehr gute Dinos): Episch, Legendär, Mythisch und Secret je ×0,7 (−30 %). Gewöhnlich bleibt gleich,
--- der frei gewordene Anteil geht an Selten (Spezial-Ei ohne Selten: an Episch, die schlechteste Seltenheit dort).
--- Dazu wirkt Glück auf die Eier jetzt mit abnehmendem Ertrag (Luck.eggBoostExponent, Luck.maxBoostedShare).
--- Vorher: 1 { 0.70, 0.2298, 0.0618, 0.007, 0.0014 }, 2 { 0.60, 0.27875, 0.10375, 0.014, 0.0035 },
--- 3 { 0.50, 0.2975, 0.1675, 0.028, 0.007 }, 4 { 0.40, 0.312, 0.232, 0.042, 0.014 }, 5 { 0.30, 0.392, 0.252, 0.042, 0.014 },
--- 6 { 0.20, 0.401, 0.301, 0.07, 0.028 }, 7 { Epic 0.6675, Legendary 0.245, Mythic 0.084, Secret 0.0035 }
--- (Reihenfolge Gew., Selten, Episch, Legendär, Mythisch).
Eggs.fixedOdds = {
	{ Common = 0.70, Rare = 0.25086, Epic = 0.04326, Legendary = 0.0049, Mythic = 0.00098, Secret = 0 },
	{ Common = 0.60, Rare = 0.315125, Epic = 0.072625, Legendary = 0.0098, Mythic = 0.00245, Secret = 0 },
	{ Common = 0.50, Rare = 0.35825, Epic = 0.11725, Legendary = 0.0196, Mythic = 0.0049, Secret = 0 },
	{ Common = 0.40, Rare = 0.3984, Epic = 0.1624, Legendary = 0.0294, Mythic = 0.0098, Secret = 0 },
	{ Common = 0.30, Rare = 0.4844, Epic = 0.1764, Legendary = 0.0294, Mythic = 0.0098, Secret = 0 },
	{ Common = 0.20, Rare = 0.5207, Epic = 0.2107, Legendary = 0.049, Mythic = 0.0196, Secret = 0 },
	{ Common = 0, Rare = 0, Epic = 0.76725, Legendary = 0.1715, Mythic = 0.0588, Secret = 0.00245 },
} :: { { [string]: number } }

--- 16.12.2026 (später, Wunsch des Nutzers: "in den ersten 3 Zeitaltern alle Münz-Eier" wieder höher): In diesen
--- Zeitaltern behalten die Münz-Eier (Platz 1–4) die Grundchancen von VOR der Senkung heute (Werte unten = alte
--- Eggs.fixedOdds). Eiszeit-Münz-Eier, alle Fossil- und Spezial-Eier: Eggs.fixedOdds (×0,7 ab Episch).
--- Der abnehmende Ertrag beim Glück (Luck.eggBoostExponent, Luck.maxBoostedShare) gilt überall.
Eggs.fixedOddsByAge = {
	Trias = {} :: { [number]: { [string]: number } },
	Jura = {} :: { [number]: { [string]: number } },
	Kreide = {} :: { [number]: { [string]: number } },
} :: { [string]: { [number]: { [string]: number } } }
do
	local earlyCoinOdds: { { [string]: number } } = {
		{ Common = 0.70, Rare = 0.2298, Epic = 0.0618, Legendary = 0.007, Mythic = 0.0014, Secret = 0 },
		{ Common = 0.60, Rare = 0.27875, Epic = 0.10375, Legendary = 0.014, Mythic = 0.0035, Secret = 0 },
		{ Common = 0.50, Rare = 0.2975, Epic = 0.1675, Legendary = 0.028, Mythic = 0.007, Secret = 0 },
		{ Common = 0.40, Rare = 0.312, Epic = 0.232, Legendary = 0.042, Mythic = 0.014, Secret = 0 },
	}
	for _, byAge in Eggs.fixedOddsByAge do
		for slot, row in earlyCoinOdds do
			byAge[slot] = table.clone(row)
		end
	end
end

--- Feste Chancen eines Platzes (Kopie, fehlender Platz = Platz 1). age (optional, 16.12.2026): Zeitalter des Eis;
--- hat es eigene Werte (Eggs.fixedOddsByAge), gelten diese.
function Eggs.oddsForSlot(slot: number, age: string?): { [string]: number }
	local byAge = if type(age) == "string" then Eggs.fixedOddsByAge[age] else nil
	local row = if byAge then byAge[slot] else nil
	return table.clone(row or Eggs.fixedOdds[slot] or Eggs.fixedOdds[1])
end

--- Stärke-Bonus der Art nach ihrem Heim-Ei (Kampfwert-Faktor, ersetzt den Etappen-Bonus aus Worlds.stageBonus).
--- Secret-Arten (nur Spezial-Ei) haben den Spezial-Platz. Wirkt als Bonus^(1/3) auf HP, Angriff und Verteidigung
--- (Shared.Data.getStageStatFactor).
--- Verlauf: 09.12.2026 { 1, 1, 1.1, 1.1, 1.25, 1.25, 1.25 }; 11.12.2026 ("je krasser das Ei, nochmal viel stärker",
--- nur in Studio geändert) { 1, 1.25, 1.6, 2, 3, 4, 5 }; 12.12.2026 ("ein 300er-Ei ist fast gleich stark wie ein
--- 80000er-Ei, der Unterschied soll grösser sein"): Münz-Eier 1 / 1,7 / 2,9 / 5, Fossil-Eier 3,5 / 6, Spezial 8.
--- Ein Gewöhnlicher aus dem teuersten Münz-Ei ist damit 5× so stark wie einer aus dem billigsten (Werte je ×1,7).
Eggs.statBonusBySlot = { 1, 1.7, 2.9, 5, 3.5, 6, 8 }

--[[
	12.12.2026 (Designer-Wunsch): ZEITALTER-FAKTOR. Dinos eines späteren Zeitalters sind bei gleicher Seltenheit und
	gleichem Level deutlich stärker, damit man die alten Pets nach und nach ersetzt. Faktor auf den Kampfwert,
	zusätzlich zum Ei-Platz (statBonusOf = statBonusBySlot[Platz] × ageStatBonus[Zeitalter]); im Kampf wirkt er wie
	der Ei-Bonus als Faktor^(1/3) auf HP, Angriff und Verteidigung. Gilt für Spieler-Dinos, Hybride (höchster Faktor
	der Eltern), Trainer und Bosse (ihre Arten stammen aus dem eigenen Zeitalter) und den Stärkewert im Matchmaking.
	Kalibrierung (docs/systeme/Trainer.md 6.5, mit dem Seltenheits-Sprung aus Shared/Data RARITY_POWER): Trainer 1
	eines neuen Zeitalters = 3 × Boss davor (13.12.2026, mit Trainers.ageScale; die alten Pets schaffen ihn nur mit viel
	Leveln), ab Trainer 2 geht es praktisch nur mit den neuen Pets. Schritt je Zeitalter gleichmässig ×12,5.
]]
--- 13.12.2026 ("Trainer und Bosse im neuen Zeitalter noch viel stärker, Scaling, Ei-Dinos auch stärker"):
--- vorher { 1, 6, 29, 220 } (Trainer 1 ≈ 1,1 × Boss davor), dann { 1, 11, 96, 1300 }.
--- 13.12.2026 (später, "von Zeitalter zu Zeitalter immer 2,5 × stärker"): je Zeitalter genau ×12,5. Ein Dino aus
--- dem billigsten Ei des neuen Zeitalters (Platz 1, ×1) ist damit immer 2,5 × so stark wie aus dem besten Münz-Ei des
--- alten (Platz 4, ×5): 12,5 / 5 = 2,5. Gleicher Platz: ×12,5 je Zeitalter. Trainer: zusätzlich Trainers.ageScale.
--- 14.12.2026: wird unten aus den Preisen berechnet (nach Eggs.prices); vorher { 1, 12.5, 156.25, 1953.125 }.
Eggs.ageStatBonus = {} :: { [string]: number }

--- Preise je Zeitalter und Platz 1..7 (Platz 1–4 Münzen, 5–7 Fossilien). Startwerte, OFFEN.
Eggs.prices = {
	Trias = { 100, 400, 1500, 5000, 20, 50, 250 },
	Jura = { 3000, 10000, 30000, 80000, 60, 150, 600 },
	Kreide = { 50000, 150000, 400000, 1000000, 150, 400, 1500 },
	Eiszeit = { 500000, 1500000, 4000000, 10000000, 400, 1000, 4000 },
} :: { [string]: { number } }

--[[
	14.12.2026 (Wunsch des Nutzers: "Exponential Scaling. Ein Episch aus dem 3000er-Ei soll nicht stärker sein als ein
	Selten aus dem 30'000er-Ei"): Ei-Bonus (Kampfwert-Faktor) der Münz-Eier wächst mit dem Preis:
	    Bonus = (Preis / Preis von Platz 1) ^ statPriceExponent
	0,65: 10-facher Preis = Kampfwert ×4,5 (jeder Wert ×1,65). Gemessen (Studio, 14.12.2026) braucht der stärkste
	Episch gegen den schwächsten Selten im ganzen Spiel ×4,2 (Basiswerte ×2,2, Seltenheits-Sprung ×1,9).
	Fossil- und Spezial-Eier behalten ihren Platz zwischen den Münz-Eiern: Bonus = Bonus(Platz 4) ^ (log alt / log 5)
	mit den alten Werten 3,5 / 6 / 8 bei 5 für Platz 4.
	Zeitalter-Faktor wie bisher: billigstes Ei des neuen Zeitalters = 2,5 × teuerstes Münz-Ei des alten.
	Vorher: statBonusBySlot { 1, 1.7, 2.9, 5, 3.5, 6, 8 } in jedem Zeitalter, ageStatBonus { 1, 12.5, 156.25, 1953.125 }.
]]
Eggs.statPriceExponent = 0.8 -- 15.12.2026 (Wunsch des Nutzers): 0.65 -> 0.8, Ei-Abstand grösser
Eggs.ageStepOverBestCoinEgg = 2.5

local OLD_TOP_BONUS = 5
local FOSSIL_SHARE: { [number]: number } = {
	[5] = math.log(3.5) / math.log(OLD_TOP_BONUS),
	[6] = math.log(6) / math.log(OLD_TOP_BONUS),
	[7] = math.log(8) / math.log(OLD_TOP_BONUS),
}

--- Ei-Bonus je Zeitalter und Platz 1..7 (ohne Zeitalter-Faktor).
Eggs.slotStatBonus = {} :: { [string]: { number } }
for age, prices in Eggs.prices do
	local first = prices[1]
	local bonus: { number } = {}
	for slot = 1, 4 do
		bonus[slot] = (prices[slot] / first) ^ Eggs.statPriceExponent
	end
	for slot = 5, 7 do
		bonus[slot] = bonus[4] ^ FOSSIL_SHARE[slot]
	end
	Eggs.slotStatBonus[age] = bonus
end

do
	local running = 1
	for index, age in Eggs.ageOrder do
		if index > 1 then
			local previous = Eggs.slotStatBonus[Eggs.ageOrder[index - 1]]
			running *= Eggs.ageStepOverBestCoinEgg * (if previous then previous[4] else OLD_TOP_BONUS)
		end
		Eggs.ageStatBonus[age] = running
	end
end

--- Bonus eines Ei-Platzes inkl. Zeitalter-Faktor.
local function slotBonusOf(info: any): number
	local byAge = Eggs.slotStatBonus[info.age]
	local slotBonus = if byAge then byAge[info.slot] else nil
	return (slotBonus or Eggs.statBonusBySlot[info.slot] or 1) * (Eggs.ageStatBonus[info.age] or 1)
end

--- Namen der Eier (vom Nutzer freigegeben 09.12.2026, docs/Eier_Forma_Prompts.md). Platz 1..7.
Eggs.names = {
	Trias = { "Bone Crusher Egg", "Sandstorm Egg", "Claw Egg", "Ember Tooth Egg", "Amber Egg", "Primal Spiral Egg", "Desert Emperor Egg" },
	Jura = { "Jungle Eye Egg", "Poison Vine Egg", "Waterfall Egg", "Titan Neck Egg", "Primal Track Egg", "Spiked Armor Egg", "Emerald Titan Egg" },
	Kreide = { "Blossom Storm Egg", "Ash Rain Egg", "Three-Horn Ram Egg", "Lava Heart Egg", "Skeleton Lord Egg", "Storm Wing Egg", "Volcano Emperor Egg" },
	Eiszeit = { "Avalanche Egg", "Frostbite Egg", "Mammoth Egg", "Sabertooth Egg", "Eternal Ice Egg", "Aurora Egg", "Glacier Emperor Egg" },
} :: { [string]: { string } }

--- Varianten im Spezial-Ei: Gold und Shiny ×3, Rainbow, Shadow, Neon, Galaxy ×5 (Variants.multiplierOf deckelt bei ×10).
Eggs.specialVariantMultipliers = {
	Gold = 3,
	Diamond = 3, -- Anzeige "Shiny"
	Rainbow = 5,
	Shadow = 5,
	Neon = 5,
	Galaxy = 5,
} :: { [string]: number }

--- Startmünzen eines neuen Spielers (es gibt kein Gratis-Ziehen mehr): 3 × Trias-Ei 1 für ein erstes Team. OFFEN.
Eggs.startCoins = 300

--- Alte Pack-IDs (Saison-Pass, alte Spielstände) → Platz im höchsten offenen Zeitalter des Spielers.
Eggs.legacyPackSlots = {
	SmallPack = 5,
	BigPack = 6,
	MegaPack = 7,
} :: { [string]: number }

--- Inhalt je Ei: Dino-IDs von langweilig nach krass (freigegeben vom Nutzer 09.12.2026).
--- Themen-Abgleich 09.12.2026 (Namen aus docs/Eier_Forma_Prompts.md): nur Tausch gleicher Seltenheit innerhalb eines
--- Zeitalters, damit Inhalt und Ei-Thema passen (Titanenhals = Langhälse, Dreihorn-Ramm = Horn-Dinos, Sturmflügel =
--- Flugsaurier, Mammut-Ei, Säbelzahn-Ei). Eggs.rarityPlan bleibt gleich.
--- Standard-Eier (Platz 1..6): jede Art liegt in genau EINEM Ei (120 Arten). Spezial-Ei (Platz 7): die 7 krassesten
--- des Zeitalters, davon 1 Secret, das es NUR im Spezial-Ei gibt (4 Arten). Zusammen alle 124 Arten.
--- Nachtrag 09.12.2026 (Entscheid des Nutzers): Die 20 Arten, die zuerst ohne Ei waren (Barosaurus und 19 aus der
--- Kreide), liegen jetzt auch in Eiern. Dadurch haben die Kreide-Eier 6–9 Arten statt 5 und Jura_4 hat 5.
local pools: { [string]: { { string } } } = {
	Trias = {
		{ "Melanorosaurus", "Eudimorphodon", "Herrerasaurus" },
		{ "Mussaurus", "Coelophysis", "Liliensternus" },
		{ "Staurikosaurus", "Desmatosuchus", "Dilophosaurus" },
		{ "Eoraptor", "Plateosaurus", "Postosuchus" },
		{ "Dimorphodon", "Ichthyosaurus", "Dimetrodon" },
		{ "Scelidosaurus", "Nothosaurus", "Tanystropheus" },
		-- 19.12.2026 (Wunsch des Nutzers: "Spezial-Eier brauchen an sich stärkere Dinos, nicht höhere Werte"): Platz 7 hat
		-- in jedem Zeitalter den Secret und je Seltenheit die stärksten Arten (Kampfwert aus ihrem Heim-Ei, bis zu 3).
		{ "Shonisaurus", "Tanystropheus", "Postosuchus", "Dimetrodon", "Nothosaurus", "Plateosaurus", "Ichthyosaurus", "Desmatosuchus" },
	},
	Jura = {
		{ "Huayangosaurus", "Monolophosaurus", "Sinraptor", "Ceratosaurus" },
		{ "Gigantspinosaurus", "Compsognathus", "Yangchuanosaurus", "Brontosaurus" },
		{ "Guanlong", "Rhamphorhynchus", "Plesiosaurus", "Liopleurodon" },
		{ "Camarasaurus", "Barosaurus", "Mamenchisaurus", "Supersaurus", "Diplodocus" },
		{ "Pterodactylus", "Archaeopteryx", "Torvosaurus", "Allosaurus" },
		{ "Kentrosaurus", "Megalosaurus", "Apatosaurus", "Stegosaurus" },
		{ "Brachiosaurus", "Stegosaurus", "Diplodocus", "Allosaurus", "Apatosaurus", "Supersaurus", "Torvosaurus", "Megalosaurus", "Mamenchisaurus", "Archaeopteryx" },
	},
	Kreide = {
		{ "Saltasaurus", "Oviraptor", "Maiasaura", "Psittacosaurus", "Corythosaurus", "Ouranosaurus", "Pachycephalosaurus", "Velociraptor" },
		{ "Gallimimus", "Nodosaurus", "Parasaurolophus", "Suchomimus", "Beelzebufo", "Baryonyx", "Deinocheirus", "Utahraptor", "Therizinosaurus" },
		{ "Protoceratops", "Kosmoceratops", "Torosaurus", "Styracosaurus", "Stygimoloch", "Carnotaurus", "Triceratops", "Giganotosaurus" },
		{ "Iguanodon", "Euoplocephalus", "Amargasaurus", "Majungasaurus", "Mapusaurus", "Dreadnoughtus", "Acrocanthosaurus", "Ankylosaurus", "Spinosaurus" },
		{ "Albertosaurus", "Deinonychus", "Gorgosaurus", "Kronosaurus", "Sarcosuchus", "Daspletosaurus", "Tarbosaurus", "Deinosuchus", "Mosasaurus" },
		{ "Microraptor", "Tapejara", "Pteranodon", "Argentinosaurus", "Quetzalcoatlus", "Carcharodontosaurus" },
		{ "TyrannosaurusRex", "Carcharodontosaurus", "Mosasaurus", "Spinosaurus", "Argentinosaurus", "Quetzalcoatlus", "Ankylosaurus", "Pteranodon", "Sarcosuchus", "Dreadnoughtus" },
	},
	Eiszeit = {
		{ "Dodo", "Chalicotherium", "Megaloceros", "Direwolf" },
		{ "Castoroides", "Doedicurus", "Megalania", "Gigantopithecus" },
		{ "Kairuku", "Daeodon", "Thylacoleo", "Megatherium", "Mammoth" },
		{ "Procoptodon", "Edmontosaurus", "WoollyRhino", "DireBear", "Sabertooth" },
		{ "Pachyrhinosaurus", "Andrewsarchus", "Cryolophosaurus", "Argentavis", "Titanoboa" },
		{ "Troodon", "Elasmosaurus", "Yutyrannus", "Paraceratherium", "Basilosaurus" },
		{ "Megalodon", "Sabertooth", "Basilosaurus", "Titanoboa", "Paraceratherium", "Yutyrannus", "DireBear", "Elasmosaurus", "WoollyRhino", "Cryolophosaurus" },
	},
}

--- Mindestens so viele Dinos je Ei (Designer, 09.12.2026: "pro Ei 5 oder mehr"). Fehlende kommen aus den anderen
--- normalen Eiern des eigenen Zeitalters: zuerst aus den Nachbar-Eiern (kleinster Abstand des Platzes, damit die
--- Stärke ähnlich bleibt), bei Gleichstand das billigere Ei zuerst. Es wird nichts entfernt, das Spezial-Ei
--- (Platz 7) gibt nichts ab und bekommt nichts. Heim-Ei und Stärke-Bonus einer Art bleiben wie vorher: sie
--- kommen aus `basePools` (Stand vor dem Auffüllen).
Eggs.minPoolSize = 5

local basePools: { [string]: { { string } } } = {}
for age, tiers in pools do
	local copy: { { string } } = {}
	for slot, pool in tiers do
		copy[slot] = table.clone(pool)
	end
	basePools[age] = copy
end

local function topUpPools(tiers: { { string } }, base: { { string } })
	for slot, pool in tiers do
		if Eggs.kindsPerTier[slot] ~= "Special" then
			local have: { [string]: boolean } = {}
			for _, id in pool do
				have[id] = true
			end
			local cands: { { id: string, distance: number, slot: number, order: number } } = {}
			for otherSlot, otherPool in base do
				if otherSlot ~= slot and Eggs.kindsPerTier[otherSlot] ~= "Special" then
					for order, id in otherPool do
						if not have[id] then
							have[id] = true
							table.insert(cands, { id = id, distance = math.abs(otherSlot - slot), slot = otherSlot, order = order })
						end
					end
				end
			end
			table.sort(cands, function(a, b)
				if a.distance ~= b.distance then
					return a.distance < b.distance
				end
				if a.slot ~= b.slot then
					return a.slot < b.slot
				end
				return a.order < b.order
			end)
			local k = 1
			while #pool < Eggs.minPoolSize and k <= #cands do
				table.insert(pool, cands[k].id)
				k += 1
			end
		end
	end
end

--- 19.12.2026 (Wunsch des Nutzers: "bei allen Knochen-Eiern gleiche Werte wie bei den Münz-Eiern, dafür müssen stärkere
--- Dinos vorkommen"): das günstigste Knochen-Ei (Platz 5) hat zusätzlich die stärksten Arten aus dem besten Münz-Ei
--- (Platz 4) und damit keine Gewöhnlichen mehr. Heim-Ei dieser Arten bleibt das Münz-Ei (basePools oben ist schon kopiert).
local BONE_EGG_EXTRA: { [string]: { string } } = {
	Trias = { "Plateosaurus", "Postosuchus" },
	Jura = { "Mamenchisaurus", "Supersaurus", "Diplodocus" },
	Kreide = { "Ankylosaurus" },
	Eiszeit = { "WoollyRhino", "DireBear", "Sabertooth" },
}
for age, ids in BONE_EGG_EXTRA do
	for _, id in ids do
		table.insert(pools[age][5], id)
	end
end

for age, tiers in pools do
	topUpPools(tiers, basePools[age])
end

--- Geplante Seltenheit je Art (Quelle für Data/DinoStats.luau; Check: tools/sim/progression.py).
--- Seltenheit = Platz im Ei. Uncommon zieht nie mehr. Secret nur im Spezial-Ei.
Eggs.rarityPlan = {
	-- Trias
	Melanorosaurus = "Common", Eudimorphodon = "Rare", Herrerasaurus = "Legendary", Mussaurus = "Common",
	Coelophysis = "Epic", Liliensternus = "Legendary", Staurikosaurus = "Common", Desmatosuchus = "Epic",
	Dilophosaurus = "Mythic", Eoraptor = "Common", Plateosaurus = "Legendary", Postosuchus = "Mythic",
	Dimorphodon = "Rare", Ichthyosaurus = "Epic", Dimetrodon = "Mythic", Scelidosaurus = "Rare",
	Nothosaurus = "Legendary", Tanystropheus = "Mythic", Shonisaurus = "Secret",
	-- Jura
	Huayangosaurus = "Common", Monolophosaurus = "Rare", Sinraptor = "Epic", Ceratosaurus = "Legendary",
	Gigantspinosaurus = "Common", Compsognathus = "Rare", Yangchuanosaurus = "Epic", Brontosaurus = "Legendary",
	Camarasaurus = "Common", Pterodactylus = "Rare", Mamenchisaurus = "Epic", Stegosaurus = "Mythic",
	Guanlong = "Common", Archaeopteryx = "Epic", Supersaurus = "Legendary", Allosaurus = "Mythic",
	Rhamphorhynchus = "Rare", Plesiosaurus = "Epic", Torvosaurus = "Legendary", Liopleurodon = "Mythic",
	Kentrosaurus = "Rare", Megalosaurus = "Epic", Apatosaurus = "Legendary", Diplodocus = "Mythic",
	Brachiosaurus = "Secret",
	-- Kreide
	Saltasaurus = "Common", Protoceratops = "Common", Microraptor = "Rare", Pachycephalosaurus = "Epic",
	Velociraptor = "Legendary", Gallimimus = "Common", Tapejara = "Rare", Baryonyx = "Epic",
	Deinocheirus = "Epic", Therizinosaurus = "Legendary", Oviraptor = "Common", Amargasaurus = "Rare",
	Carnotaurus = "Epic", Ankylosaurus = "Legendary", Giganotosaurus = "Mythic", Iguanodon = "Common",
	Styracosaurus = "Rare", Pteranodon = "Epic", Triceratops = "Legendary", Spinosaurus = "Mythic",
	Deinonychus = "Rare", Kronosaurus = "Epic", Sarcosuchus = "Epic", Deinosuchus = "Legendary",
	Mosasaurus = "Mythic", Parasaurolophus = "Rare", Dreadnoughtus = "Epic", Argentinosaurus = "Legendary",
	Quetzalcoatlus = "Legendary", Carcharodontosaurus = "Mythic", TyrannosaurusRex = "Secret",
	-- Eiszeit
	Dodo = "Common", Chalicotherium = "Rare", Megaloceros = "Epic", Direwolf = "Legendary",
	Castoroides = "Common", Doedicurus = "Rare", Megalania = "Epic", Gigantopithecus = "Legendary",
	Kairuku = "Common", Daeodon = "Rare", Thylacoleo = "Epic", Megatherium = "Legendary",
	Sabertooth = "Mythic", Procoptodon = "Common", Edmontosaurus = "Rare", WoollyRhino = "Epic",
	DireBear = "Legendary", Mammoth = "Mythic", Pachyrhinosaurus = "Rare", Andrewsarchus = "Epic",
	Cryolophosaurus = "Epic", Argentavis = "Legendary", Titanoboa = "Mythic", Troodon = "Rare",
	Elasmosaurus = "Epic", Yutyrannus = "Legendary", Paraceratherium = "Legendary", Basilosaurus = "Mythic",
	Megalodon = "Secret",
	-- Nachtrag 09.12.2026 (Entscheid des Nutzers: auch die 20 Arten ohne Ei in die Eier verteilen)
	Barosaurus = "Rare",
	Maiasaura = "Common", Psittacosaurus = "Common", Corythosaurus = "Rare", Ouranosaurus = "Rare",
	Nodosaurus = "Common", Suchomimus = "Rare", Beelzebufo = "Epic", Utahraptor = "Legendary",
	Kosmoceratops = "Common", Torosaurus = "Rare", Stygimoloch = "Epic",
	Euoplocephalus = "Common", Majungasaurus = "Rare", Mapusaurus = "Epic", Acrocanthosaurus = "Legendary",
	Albertosaurus = "Rare", Gorgosaurus = "Epic", Daspletosaurus = "Legendary", Tarbosaurus = "Legendary",
} :: { [string]: string }

--- Arten ohne Ei. Seit dem Nachtrag 09.12.2026 leer (alle 124 Arten liegen in einem Ei). Bleibt als Haken:
--- Arten hier bleiben in alten Spielständen gültig, werden aber nie gezogen.
Eggs.retiredDinos = {} :: { string }

--- Arten, die in ein anderes Zeitalter umziehen (Config/Dinos.luau portal, Portals.luau, Tags in DinoStats).
Eggs.movedDinos = {
	Dilophosaurus = "Trias", -- vorher Jura
	Dimorphodon = "Trias", -- vorher Jura
	Ichthyosaurus = "Trias", -- vorher Jura
	Scelidosaurus = "Trias", -- vorher Jura
	Edmontosaurus = "Eiszeit", -- vorher Kreide
	Pachyrhinosaurus = "Eiszeit", -- vorher Kreide
	Cryolophosaurus = "Eiszeit", -- vorher Jura
	Troodon = "Eiszeit", -- vorher Kreide
	Elasmosaurus = "Eiszeit", -- vorher Kreide
	Yutyrannus = "Eiszeit", -- vorher Kreide
} :: { [string]: string }

--- Platzhalter-Farben je Zeitalter (Platz 1..7). Spiellogik/Stil darf sie ändern.
local palette: { [string]: { { string } } } = {
	Trias = {
		{ "#F2E2C4", "#C98A5A" }, { "#E9B07A", "#9C5A3C" }, { "#D9774B", "#F2D16B" }, { "#B5482F", "#F7C59F" },
		{ "#8E6B4F", "#E8D3A8" }, { "#6E4B8B", "#F2A65A" }, { "#FFD24A", "#FFF4C2" },
	},
	Jura = {
		{ "#CFEFB0", "#5AAE3A" }, { "#7ED957", "#2F7D32" }, { "#39C4FF", "#BFF0FF" }, { "#2E8B57", "#F2E86B" },
		{ "#1F6F8B", "#7FE0C6" }, { "#5B3E8E", "#8CE36B" }, { "#FFD24A", "#FFF4C2" },
	},
	Kreide = {
		{ "#E8C9B0", "#8A5A44" }, { "#F28C6B", "#5A4E4A" }, { "#FF8A3D", "#3E3434" }, { "#F7A8C8", "#6B8E3A" },
		{ "#3E3434", "#FF5A1F" }, { "#7A1F2B", "#FFB347" }, { "#FFD24A", "#FFF4C2" },
	},
	Eiszeit = {
		{ "#F4FAFF", "#A9CFEA" }, { "#BFE3FF", "#5C8FC4" }, { "#8FB8D8", "#FFFFFF" }, { "#6FA3D9", "#E8F4FF" },
		{ "#2F4E7A", "#9FE4FF" }, { "#5D3FA6", "#C8F4FF" }, { "#FFD24A", "#FFF4C2" },
	},
}

local kindNames: { [EggKind]: string } = { Coins = "Egg", Fossils = "Fossil Egg", Special = "Special Egg" }

--- Alle Eier, Stufe für Stufe, Platz für Platz. Id: "<Zeitalter>_<Platz>", z. B. "Trias_1", "Eiszeit_7".
Eggs.list = {} :: { EggInfo }
Eggs.byId = {} :: { [string]: EggInfo }

--- Heim-Ei je Art (Standard-Ei; Secret-Arten: Spezial-Ei).
local homeEgg: { [string]: string } = {}

for tier, age in Eggs.ageOrder do
	for slot, kind in Eggs.kindsPerTier do
		local colors = palette[age][slot]
		local isSpecial = kind == "Special"
		local info: EggInfo = {
			id = `{age}_{slot}`,
			age = age,
			tier = tier,
			slot = slot,
			kind = kind,
			displayName = Eggs.names[age][slot] or (if isSpecial then `{age} {kindNames[kind]}` else `{age}-{kindNames[kind]} {slot}`),
			color = hex(colors[1]),
			accent = hex(colors[2]),
			currency = if kind == "Coins" then "Coins" else "Fossils",
			price = Eggs.prices[age][slot],
			pool = table.clone(pools[age][slot]),
			luckMultiplier = Eggs.luckMultiplierBySlot[slot],
			capMultiplier = Eggs.capMultiplierBySlot[slot],
			unlockStep = Eggs.unlockStepBySlot[slot],
			variantMultipliers = if isSpecial then table.clone(Eggs.specialVariantMultipliers) else {},
			allowSecret = isSpecial,
		}
		table.insert(Eggs.list, info)
		Eggs.byId[info.id] = info
		-- Heim-Ei aus dem Stand vor dem Auffüllen (basePools), damit aufgefüllte Arten ihr Ei behalten
		for _, dinoId in basePools[age][slot] do
			if not isSpecial then
				homeEgg[dinoId] = info.id
			elseif homeEgg[dinoId] == nil and Eggs.rarityPlan[dinoId] == "Secret" then
				homeEgg[dinoId] = info.id
			end
		end
	end
end

--- 16.12.2026 (Wunsch des Nutzers): Saison-Pass-Eier. Nur im Pass (nicht im Shop, nicht im Meteor, nicht in Eggs.list).
--- Welches echte Ei geöffnet wird, entscheidet DrawService.grantPassEgg / getPassEggPreview; Vorschau-Modelle:
--- EggModel.buildPassEgg(kind). Hybrid: garantierter Hybrid, mindestens ein Elternteil im Pool des besten offenen Eis.
Eggs.passEggs = {
	Coin = { displayName = "Coin Egg", description = "Your highest open Coin Egg" },
	Fossil = { displayName = "Fossil Egg", description = "Your highest open Fossil Egg" },
	Special = { displayName = "Special Egg", description = "Special Egg of your highest era" },
	Premium = { displayName = "Premium Egg", description = "Your best open egg" },
	Hybrid = { displayName = "Hybrid Egg", description = "A guaranteed hybrid from your best egg" },
}

function Eggs.get(eggId: string): EggInfo?
	if type(eggId) ~= "string" then
		return nil
	end
	return Eggs.byId[eggId]
end

--- Eier einer Stufe (Zeitalter) in Platz-Reihenfolge.
function Eggs.forAge(age: string): { EggInfo }
	local out = {}
	for _, info in Eggs.list do
		if info.age == age then
			table.insert(out, info)
		end
	end
	return out
end

--- Ei eines Zeitalters auf einem Platz ("Kreide", 5 -> Kreide_5) oder nil.
function Eggs.at(age: string, slot: number): EggInfo?
	return Eggs.byId[`{age}_{slot}`]
end

--- Position eines Zeitalters (1..4) oder nil.
function Eggs.ageIndex(age: string): number?
	return table.find(Eggs.ageOrder, age)
end

-- 20.12.2026: Drachen (Config/Dragons) haben das Heim-Ei, Zeitalter und den Bonus ihrer Dino-Art.
local Dragons = (require :: any)(script.Parent:WaitForChild("Dragons"))

--- Heim-Ei einer Art (Id) oder nil (Art ohne Ei, z. B. Eggs.retiredDinos).
function Eggs.homeEggOf(dinoId: string): string?
	return homeEgg[Dragons.sourceOf(dinoId)]
end

--- Zeitalter einer Art nach ihrem Heim-Ei oder nil.
function Eggs.ageOf(dinoId: string): string?
	local id = homeEgg[Dragons.sourceOf(dinoId)]
	local info = if id then Eggs.byId[id] else nil
	return if info then info.age else nil
end

--- Stärke-Bonus (Kampfwert-Faktor) einer Art nach ihrem Heim-Ei: Ei-Platz × Zeitalter (ageStatBonus,
--- 12.12.2026); 1 für Arten ohne Ei.
function Eggs.statBonusOf(dinoId: string): number
	local id = homeEgg[Dragons.sourceOf(dinoId)]
	local info = if id then Eggs.byId[id] else nil
	if info == nil then
		return 1
	end
	return slotBonusOf(info)
end

--- 13.12.2026 (Wunsch des Nutzers: "ein Episch aus dem besseren Ei soll besser sein als aus dem schlechteren Ei"):
--- Bonus eines Ei-Platzes (statBonusBySlot × ageStatBonus) oder nil. Shared.Data.getDinoStatFactor nimmt für
--- gezogene Dinos (Feld egg) den grösseren Wert aus Heim-Ei und Herkunfts-Ei (ausser Gewöhnlich).
function Eggs.eggBonusOf(eggId: string?): number?
	local info = if type(eggId) == "string" then Eggs.byId[eggId] else nil
	if info == nil then
		return nil
	end
	return slotBonusOf(info)
end

--- true, wenn die Art in keinem Ei mehr liegt.
function Eggs.isRetired(dinoId: string): boolean
	return homeEgg[dinoId] == nil
end

local function stepOf(progress: Progress?, age: string): number
	local value = if progress then progress[age] else nil
	if type(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(math.floor(value), 0, Eggs.BOSS_STEP)
end
Eggs.stepOf = stepOf

--- true, wenn das Zeitalter in diesem Durchgang offen ist (Trias immer; sonst Boss des vorigen Zeitalters besiegt).
function Eggs.isAgeOpen(progress: Progress?, age: string): boolean
	local index = Eggs.ageIndex(age)
	if index == nil then
		return false
	end
	if index == 1 then
		return true
	end
	return stepOf(progress, Eggs.ageOrder[index - 1]) >= Eggs.BOSS_STEP
end

--- Höchstes offenes Zeitalter (mindestens "Trias").
--- 15.12.2026 Tresor (Wunsch des Nutzers): Mit Robux geöffnete Dinos (dino.paid) bleiben beim Rebirth, sind aber
--- gesperrt, bis das Zeitalter ihres Eis wieder offen ist. Rückgabe: dieses Zeitalter, sonst nil (frei).
--- 18.12.2026 (Wunsch des Nutzers: "Roblox Dinos sollten bei Rebirth immer eine Arena vorher zur Verfügung gestellt
--- werden"): frei schon eine Arena früher, also sobald das Zeitalter VOR dem Ei-Zeitalter offen ist (Kreide-Dino ab Jura).
--- Trias- und Jura-Dinos sind damit immer frei. Rückgabe: Zeitalter, ab dem er frei wird, sonst nil (frei).
--- 21.12.2026 (Wunsch des Nutzers): die Park-Sperre gibt es nicht mehr (Park-Dinos liegen nicht im Inventar).
--- savedAgeIndex braucht nur noch die einmalige Umstellung alter Spielstände (Data/Migrations).
function Eggs.savedAgeIndex(dino: any): number?
	local info = if type(dino.egg) == "string" then Eggs.byId[dino.egg] else nil
	local age = if info then info.age else Eggs.ageOf(dino.dinoId)
	if age ~= nil then
		return Eggs.ageIndex(age)
	end
	local module = script.Parent:FindFirstChild("Hybrids")
	local ok, hybrids = pcall(require, module)
	local def = if ok and type(hybrids) == "table" then hybrids.byId[dino.dinoId] else nil
	local best: number? = nil
	for _, parent in (if def then def.parents else {}) do
		local parentAge = Eggs.ageOf(parent)
		local index = if parentAge then Eggs.ageIndex(parentAge) else nil
		if index ~= nil and (best == nil or index > best) then
			best = index
		end
	end
	return best
end

function Eggs.vaultAge(dino: any, progress: Progress?): string?
	-- 21.12.2026: Kronarok (Bestenlisten-Preis) ist nie gesperrt, Santa Rex (Weihnachts-Ei, wächst mit) auch nicht
	if type(dino) == "table" and (dino.dinoId == "Kronarok" or dino.dinoId == "SantaRex") then
		return nil
	end
	-- 20.12.2026: Drachen sind frei, solange die Drachenwelt in diesem Durchgang offen ist (letzter Boss besiegt).
	if type(dino) == "table" and Dragons.dinoOf(dino.dinoId) ~= nil then
		local open = Eggs.stepOf(progress, Eggs.ageOrder[#Eggs.ageOrder]) >= Eggs.BOSS_STEP
		return if open then nil else Dragons.vaultLabel
	end
	if type(dino) ~= "table" or dino.paid ~= true or type(dino.egg) ~= "string" then
		return nil
	end
	local info = Eggs.byId[dino.egg]
	local index = if info then Eggs.ageIndex(info.age) else nil
	if info == nil or index == nil or index <= 1 then
		return nil
	end
	local unlockAge = Eggs.ageOrder[index - 1]
	if Eggs.isAgeOpen(progress, unlockAge) then
		return nil
	end
	return unlockAge
end

--- 22.12.2026 (Wunsch des Nutzers): einzelne Dinos (der Gratis-Dino, Config/FreeDino) wachsen mit dem Spieler. Ihr Feld
--- egg ist dann kein Ei, sondern "Grow_<Zeitalter>". Der Spielstand stellt es nach (Config/Christmas.growDinos), Stärke:
--- Shared/Data.getDinoStatFactor, Münzen: Config/Companions. Rückgabe: dieses Zeitalter oder nil (normales Ei).
Eggs.growPrefix = "Grow_"
function Eggs.growAge(eggId: any): string?
	if type(eggId) ~= "string" or string.sub(eggId, 1, #Eggs.growPrefix) ~= Eggs.growPrefix then
		return nil
	end
	local age = string.sub(eggId, #Eggs.growPrefix + 1)
	return if Eggs.ageIndex(age) ~= nil then age else Eggs.ageOrder[1]
end

function Eggs.highestOpenAge(progress: Progress?): string
	local best = Eggs.ageOrder[1]
	for _, age in Eggs.ageOrder do
		if Eggs.isAgeOpen(progress, age) then
			best = age
		end
	end
	return best
end

--- Nächster offener Kampf in einem Zeitalter: 1..3 = Trainer, 4 = Boss, nil = alles besiegt oder Zeitalter zu.
function Eggs.nextFight(progress: Progress?, age: string): number?
	if not Eggs.isAgeOpen(progress, age) then
		return nil
	end
	local step = stepOf(progress, age)
	return if step < Eggs.BOSS_STEP then step + 1 else nil
end

--- true, wenn das Ei mit diesem Fortschritt offen ist.
function Eggs.isUnlockedIn(progress: Progress?, eggId: string): boolean
	local info = Eggs.byId[eggId]
	if info == nil or not Eggs.isAgeOpen(progress, info.age) then
		return false
	end
	return stepOf(progress, info.age) >= info.unlockStep
end

--- Alle offenen Ei-Ids (Reihenfolge wie Eggs.list).
function Eggs.unlockedIds(progress: Progress?): { string }
	local out = {}
	for _, info in Eggs.list do
		if Eggs.isUnlockedIn(progress, info.id) then
			table.insert(out, info.id)
		end
	end
	return out
end

--- Wert für das Spieler-Attribut `UnlockedEggs` ("Trias_1,Trias_2").
function Eggs.encodeUnlocked(ids: { string }): string
	return table.concat(ids, ",")
end

--- Ei für eine alte Pack-ID (SmallPack/BigPack/MegaPack) im höchsten offenen Zeitalter, sonst nil.
function Eggs.fromLegacyPack(packId: string, progress: Progress?): EggInfo?
	local slot = Eggs.legacyPackSlots[packId]
	if slot == nil then
		return nil
	end
	return Eggs.at(Eggs.highestOpenAge(progress), slot)
end

--- Liest das Spieler-Attribut `UnlockedEggs` (vom Server gesetzt).
function Eggs.isUnlocked(player: Player, eggId: string): boolean
	local raw = player:GetAttribute(Eggs.ATTRIBUTE)
	if type(raw) ~= "string" or raw == "" then
		return false
	end
	for id in string.gmatch(raw, "[^,]+") do
		if id == eggId then
			return true
		end
	end
	return false
end

return Eggs
