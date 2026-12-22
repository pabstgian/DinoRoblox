--!strict
--[[
	Luck.luau – Glück, Serien-Glück, Boni und wie Glück die Seltenheits-Chancen verschiebt.

	REGEL: Glück wirkt NUR auf die Seltenheit, NIE auf die Variante (siehe Variants.luau).

	20.12.2026 (Wunsch des Nutzers, gilt vor allem Älteren weiter unten): Glück wird nur noch ADDIERT, nichts wird
	multipliziert, und es gibt keine Obergrenze ×30 mehr. Gesamtglück = Rebirth + Glück-Pass + alle aktiven Tränke
	(×2, ×5, ×10 zählen zusammen) + Max-Glück + Server-Glück + Event, mindestens 1, dazu +0,1 mit Freunden im Server.
	Beispiel: 2 Rebirths (×3) und ein ×2-Trank = ×5. Nur gleiche Pässe/Server-Glück: der höhere Wert zählt.
	Rechnung: Luck.addFactors und Luck.compute (onlyPurchasedLuck).

	Glückszahl (Gesamtglück, wird in der UI angezeigt). Shop-Ausbau 08.12.2026, Designer-Vorgabe:
	Glück stapelt sich PROZENTUAL, also multiplikativ. Alle Faktoren werden miteinander multipliziert,
	nie addiert. Reihenfolge = Luck.stacking.order:

	    Gesamtglück = (baseLuck + erspieltes Glück)    -- Grundglück (additiv; Begleiter-Glück entfällt seit Welle A)
	                  × Serie           (Luck.streakTiers)
	                  × Rebirth         (F = Rebirth.getLuckFactor(r), Config/Rebirth.luau)
	                  × Gamepass        (2× oder 3× Glück; Stufen derselben Art ersetzen sich: es zählt der höchste)
	                  × Spielzeit-Boost (Gratis "2× Glück" aus den Spielzeit-Belohnungen, eigener Faktor)
	                  × Glückstrank     (höchste aktive Stufe: ×2 / ×5 / ×10, Luck.potionTiers)
	                  × Max-Glück       (×2, solange aktiv; dazu zählt das erspielte Glück als voll)
	                  × Server-Glück    (höchstes aktives: ×2 / ×5 oder "Nach dem Einschlag" ×2)
	                  × Event           (Produkt aller aktiven Event-Faktoren, Standard: keine)
	    Deckel: jeder Faktor höchstens Luck.stacking.caps[...] (Schutz gegen Konfig-Fehler und endloses
	    Stapeln derselben Art), Gesamtglück höchstens maxTotalLuck. Der eigentliche Deckel pro Karte sind die
	    Seltenheits-Deckel rarityMaxProbability (unten). Luck.stacking.maxBoostProduct ist aus (0).
	    Verschiedene Arten multiplizieren sich: 2×-Pass + Gratis-Boost + Trank ×5 = ×20.

	  - F = Rebirth-Faktor (Config/Rebirth.luau, getLuckFactor) = (1 + p) ^ r. Er wirkt GENAU EINMAL, als Faktor
	    im Produkt (mega fast-paced 08.12.2026; vorher zusätzlich als Tempo der Siege, also vor dem Deckel doppelt).
	  - erspieltes Glück = Luck.getEarnedLuck(Glücks-Siege, rebirths, Glücks-Züge)
	                     = min(Siege × luckPerWin + Züge × luckPerDraw, Luck.capFor(r)), OHNE F.
	    Glücks-Züge = Züge am Portal im laufenden Durchgang (profile.rebirth.draws, beim Rebirth auf 0).
	  - Begleiter-Glück  = ENTFÄLLT seit Welle A 08.12.2026 (Designer-Entscheid): Die ausgerüsteten Dinos heissen
	                       "Pets" und geben nur Münzen (Config/Companions.luau, Economy.coins.petIncome). compute
	                       setzt den Summanden immer auf 0; die Eingaben companionLuck/companionRarityIds werden
	                       ignoriert, die Felder companions/companionsRaw bleiben (0) für alte Leser.
	  - Pet-Glück (Welle E 08.12.2026, NEUBAU_ENTSCHEIDE.md "Pets geben Münzen UND Glück"): FAKTOR
	                       × (1 + petLuckPercent / 100) nach dem Rebirth-Faktor, Deckel Luck.stacking.caps.pets (×2).
	                       Prozent je Pet: Config/Companions.luau (petLuck, Profile je Art). Zählt nicht für die Zonen
	                       (Luck.petLuckCountsForWorlds).
	  - Start-Glück (Welle E 08.12.2026): nach dem Rebirth beginnt das erspielte Glück bei Luck.startLuckFor(r)
	                       (Config/Rebirth.luau luckBonus), nicht bei 0.
	  - Max-Glück (Robux, Shop-Ausbau 08.12.2026): erspieltes Glück = Luck.capFor(rebirths), solange es wirkt.
	    "Echt unendlich" geht nicht; der Deckel der Stufe ist das Höchste, was Siege geben können.
	  - Welten-Glück (Config/Worlds.luau) = (baseLuck + erspieltes Glück) × F (= `permanent`,
	    dauerhaft; ohne Serie, Gamepass, Spielzeit-Boost, Trank, Max-Glück, Server-Glück und Event. Max-Glück
	    öffnet keine Welt und erfüllt keine Rebirth-Bedingung)

	Wirkung auf die Seltenheit (Luck.rarityProbabilities):

	    Für jede Seltenheit ausser Common:
	        p = min( (1 / oneIn) × G ^ rarityExponent[Seltenheit],  rarityMaxProbability[Seltenheit] )
	    G = Gesamtglück × Pack-Faktor (mindestens 1).
	    Common bekommt den Rest (1 - Summe).

	  - Eier statt Packs (09.12.2026, Designer-Entscheid): Nur ziehbare Seltenheiten bekommen eine Chance
	    (Rarities.isDrawable). Ungewöhnlich (drawable = false) hat immer 0, Secret (specialOnly) nur mit dem
	    dritten Parameter allowSecret = true (Spezial-Ei, Config/Eggs.luau allowSecret), sonst 0. Die Schlüssel
	    stehen trotzdem mit 0 in der Tabelle (alte Leser rechnen ohne `or 0`). Selten: Grund-Chance 1 zu 5
	    (Rarities.luau), Deckel 0,5 (vorher Ungewöhnlich 0,30 + Selten 0,25).

	  - Bei Gesamtglück 1 ergeben sich genau die Basis-Chancen aus Rarities.luau.
	  - fast-paced 07.12.2026: Legendär, Mythisch und Secret haben Exponent 1 (doppeltes Glück =
	    doppelte Chance, bis zum Deckel). Ungewöhnlich bis Episch haben Exponenten kleiner als 1
	    (2 ^ 0.7 = ×1,62 bei Episch) und erreichen ihre Deckel schnell.
	  - Die Deckel (rarityMaxProbability) summieren sich auf 0,567 < 1 (Eier 09.12.2026; vorher 0,618). Darum ist
	    die Summe aller Chancen nie grösser als 1 und Common behält immer mindestens ~43 % (vorher ~38 %).
	    Pack-/Ei-Deckel (capMultiplier) heben einzelne Deckel an; dann greift maxNonCommonShare.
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
--- fast-paced 07.12.2026 (docs/balancing.md 15): 1 -> 50. mega fast-paced 08.12.2026 (docs/balancing.md 17):
--- 50 -> 250. Ein Kampf dauert samt Suche ca. 150 s; in dieser Zeit zieht man ca. 47 Karten (= 470 Glück).
--- Ein Kampf bringt im Schnitt (50 % Siege) 125 Glück, dazu Fossilien, XP und die Serie: Ziehen ist für die
--- Welten etwas schneller, Kämpfen bleibt für Team und Serie wichtig.
--- Münzen-Wirtschaft 08.12.2026 (Designer: "Mehr Glück aus dem Kampf, Siege führen schneller zum Rebirth,
--- Kämpfen soll sich klar lohnen", docs/balancing.md 18): 250 -> 1'000. Ein Kampf (150 s, 50 % Siege) bringt im
--- Schnitt 500 Glück, gleich viel Ziehen ca. 470: Kämpfen ist für das Glück jetzt mindestens gleichauf und bringt
--- dazu Münzen, Fossilien, XP und die Serie. Ein Sieg ist am Anfang 2/3 des Deckels (1'500), nach 9 Rebirths
--- (Deckel 7'500) noch 13 %. OFFEN, Standard.
--- Feste Chancen 10.12.2026: zählt nur noch als REBIRTH-PUNKTE (kein Glück mehr). Nutzer: "Es sollte schwieriger sein,
--- Rebirths zu bekommen." 1'000 -> 250 (ein Sieg ist am Anfang 4 % statt 2/3 des Bedarfs). OFFEN.
Luck.luckPerWin = 250

--- mega fast-paced 08.12.2026 (Designer: "Das Glück pro Sieg und pro Zug so wählen, dass die Kurve passt"):
--- Glück pro ZUG am Portal (Gratis-Zug, Auto Open; ein Zug zählt einmal, auch mit Triple Open). Packs zählen
--- nicht. Zählt profile.rebirth.draws (im Durchgang). Mit 50 % Ziehen (ca. 9,4 Züge pro Spielminute) und 50 %
--- Kämpfen kommt ein neuer Spieler auf ca. 105 Glück pro Minute: Deckel 1'500 nach ca. 14 Min. OFFEN, Standard.
Luck.luckPerDraw = 10

--- Deckel für das erspielte Glück bei 0 Rebirths (in Glück, nicht in Siegen). NICHT entfernen.
--- Gelesen wird der Deckel immer über Luck.capFor(rebirths); dieser Wert ist capFor(0).
--- fast-paced 07.12.2026: 5'000 -> 1'500. mega fast-paced 08.12.2026: bleibt 1'500, wird jetzt aber vor allem
--- über Züge erreicht (1. Rebirth nach ca. 14 Min., docs/balancing.md 17). OFFEN, Standard.
--- Feste Chancen 10.12.2026: Bedarf an Rebirth-Punkten bei 0 Rebirths, 1'500 -> 6'000 (z. B. 15 Siege + 225 Eier oder
--- 24 Siege allein oder 600 Eier allein). Der erste Rebirth dauert so etwa 3- bis 4-mal so lange. OFFEN.
-- 15.12.2026 (Wunsch des Nutzers): Rebirth-Bedarf durch 3 (vorher 6000); danach 2000 -> 2500 (= capTable[1])
Luck.maxEarnedLuck = 2500

--- Rebirth: so stark wächst der Deckel pro Rebirth, PROZENTUAL (mega fast-paced 08.12.2026, Designer:
--- "der Deckel wächst ebenfalls prozentual"): capFor(r) = maxEarnedLuck × min((1 + capPerRebirth) ^ r, capMaxFactor).
--- Vorher linear +25 % von 1'500 pro Rebirth. Weil F das Tempo nicht mehr erhöht, bestimmt der Deckel die Länge
--- eines Durchgangs: 0,2 = jeder Durchgang ca. 20 % länger (15 / 18 / 22 / 26 / 31 ... Min.). OFFEN, Standard.
-- 15.12.2026 (Wunsch des Nutzers): fester Aufschlag statt Prozent (capStepPerRebirth), darum 0.2 -> 0.
Luck.capPerRebirth = 0

--- 15.12.2026 (Wunsch des Nutzers "2000 -> 2500 -> ..."): so viele Rebirth-Punkte braucht jeder weitere Rebirth
--- MEHR (fester Aufschlag): capFor(r) = (maxEarnedLuck + capStepPerRebirth × r) × Prozent-Teil oben.
--- 500 = 2'000 / 2'500 / 3'000 / 3'500 ... Hier zentral ändern. 0 = kein fester Aufschlag.
Luck.capStepPerRebirth = 500

--- 15.12.2026 (Wunsch des Nutzers, vor dem Veröffentlichen): feste Rebirth-Punkte je Rebirth. Eintrag i = Bedarf für den
--- i-ten Rebirth (bei i-1 Rebirths): 1. Rebirth 2'500, 2. 4'000, 3. 6'000, 4. 8'000, 5. 10'000. Danach jeder weitere
--- capTableStepAfter mehr (11. Rebirth: 10'000 + 6 × 2'000 ...). Leer = alte Formel (maxEarnedLuck + capStepPerRebirth).
-- 22.12.2026: Dinos und Arena bleiben jetzt beim Rebirth, jeder Durchgang geht also schneller. Darum steigt der Bedarf
-- deutlich stärker (vorher 2'500 / 4'000 / 6'000 / 8'000 / 10'000, danach +2'000).
Luck.capTable = { 2500, 5000, 8000, 12000, 17000, 23000, 30000, 38000, 47000, 57000 }
Luck.capTableStepAfter = 10000

--- Höchster Deckel-Faktor (mega fast-paced 08.12.2026): Ab hier wächst der Deckel nicht mehr, ein Durchgang dauert
--- dann höchstens ca. 15 Min. × capMaxFactor (Designer: Abstand wächst bis zu einem Deckel von ca. 60–90 Min.).
--- Der Rebirth-Faktor F wächst weiter (das Glück steigt also weiter prozentual). OFFEN, Standard.
Luck.capMaxFactor = 5

--- Obergrenze für das Begleiter-Glück. Welle A 08.12.2026: 20'000 -> 0, Pets geben kein Glück mehr. Das Feld
--- bleibt (0) nur für alte Leser (DrawService/RebirthService deckeln damit, tools/sim liest es).
--- Welle E 08.12.2026: Pets geben wieder Glück, aber als FAKTOR (Luck.compute Eingabe petLuckPercent, Deckel
--- Luck.stacking.caps.pets), nicht mehr additiv. Dieses Feld bleibt 0.
Luck.maxCompanionLuck = 0

--- Welle E 08.12.2026: true = das Pet-Glück zählt auch für das Welten-Glück (Zonen öffnen, `permanent`).
--- Standard false: Zonen öffnen nur über erspieltes Glück und den Rebirth-Faktor (Pets wechseln ist kein
--- Abkürzer durch die Zonen, Schwellen bleiben wie simuliert). OFFEN.
Luck.petLuckCountsForWorlds = false

--- Obergrenze für das Gesamtglück (Schutz; Pack-Faktoren wirken zusätzlich).
Luck.maxTotalLuck = 1000000

--[[
	Feste Chancen 10.12.2026 (Entscheid des Nutzers): "Wenn du gewinnst, bekommst du kein Glück mehr. Es sind fixe
	Chancen." Einzige Ausnahme (Nutzer-Entscheid): GEKAUFTES Glück (Glück-Pässe 2×/3×, Glückstränke, Max-Glück,
	Server-Glück; dazu der Event-Haken). Gratis-Glück fällt weg: Siege, Züge, Serie, Rebirth-Faktor, Pet-Glück und
	der Gratis-Boost aus der Spielzeit. Siege und geöffnete Eier zählen nur noch als Rebirth-Punkte (luckPerWin,
	luckPerDraw, capFor: Namen bleiben, Bedeutung "Rebirth-Punkte").
	onlyPurchasedLuck  true = Luck.compute gibt als `total` nur das gekaufte Glück zurück.
	maxEggBoost        höchstens so viel gekauftes Glück wirkt auf die Ei-Chancen (Legendär und besser × B,
	                   Packs.rarityProbabilities). Alles gekauft: 3 × 10 × 2 × 5 = 300, gedeckelt auf 30. OFFEN.
]]
Luck.onlyPurchasedLuck = true
Luck.maxEggBoost = 1000000 -- 20.12.2026 (Wunsch des Nutzers): keine Obergrenze mehr (vorher 30), nur noch Rechenschutz
--- Gekauftes Glück ×B macht Seltenheiten ab boostFromRarity (Legendär und besser; im Spezial-Ei ab Mythisch) B-mal so
--- häufig. Zusammen höchstens maxBoostedShare pro Ei (sonst wirkt weniger als ×B). Der Rest verteilt sich wie vorher. OFFEN.
Luck.boostFromRarity = "Legendary"
--- 16.12.2026 (Wunsch des Nutzers: Rebirth und Glück sollen sich lohnen, aber mit ×8 Glück kommen die krassen Dinos zu
--- oft): vorher 0.6. Legendär und besser zusammen höchstens 40 % pro Ei.
--- 20.12.2026 (Wunsch des Nutzers): Deckel von 40 % auf 50 %.
Luck.maxBoostedShare = 0.5
--- 16.12.2026 (Wunsch des Nutzers, gleicher Anlass): abnehmender Ertrag. Gekauftes Glück und Rebirth-Glück ×B wirken auf
--- die Ei-Chancen als B ^ eggBoostExponent: ×2 -> ×1,8, ×8 -> ×5,86, ×30 -> ×18 (Deckel maxBoostedShare greift vorher).
--- 1 = linear wie vorher (×8 -> ×8). Die angezeigte Glückszahl bleibt B; die Chancen-Anzeigen rechnen mit derselben
--- Formel (Packs.rarityProbabilities). OFFEN.
--- 20.12.2026 (Wunsch des Nutzers): 0.85 -> 0.9. Jetzt ×2 -> ×1,87, ×5 -> ×4,26, ×10 -> ×7,94.
Luck.eggBoostExponent = 0.9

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

--- Gamepass "2× Glück" (verdoppelt die Glückszahl). Die Simulation (tools/sim) liest diesen Wert.
Luck.gamepassMultiplier = 2

--- Shop-Ausbau 08.12.2026: Glück-Gamepässe (Schlüssel aus Config/Monetization.luau) und ihr Faktor.
--- Stufen derselben Art: es zählt der HÖCHSTE besessene Pass (3× + 2× = ×3, 3× ist das Upgrade).
--- OFFEN, Standard (Designer: sollen sich auch die beiden Pässe multiplizieren, ×6?).
Luck.gamepassMultipliers = {
	Luck2x = 2,
	Luck3x = 3,
} :: { [string]: number }

--- Shop-Ausbau 08.12.2026 (Designer-Vorgabe multiplikativ): Gratis-Zeit-Boost "2× Glück" aus den
--- Spielzeit-Belohnungen (Trank-Eintrag PlaytimeRewards.boostPotionPrefix .. "Luck2x"). Eigener Faktor im
--- Produkt, multipliziert sich auch mit dem Gamepass (vorher: zählte wie der Pass und stapelte nicht).
Luck.playtimeBoostMultiplier = 2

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

--- Shop-Ausbau 08.12.2026: Trank-Stufen (Trank-ID im Spielstand -> Faktor). Jede Stufe hat ihren eigenen
--- Zeitzähler (profile.potions[id].expiresAt). Es zählt die HÖCHSTE aktive Stufe, Stufen multiplizieren
--- sich nicht; ein weiterer Trank derselben Stufe verlängert die Zeit. Die IDs aus potion.potionIds
--- zählen als Stufe ×potion.multiplier. Die Wirkzeit pro Kauf steht beim Produkt (Config/Monetization.luau).
Luck.potionTiers = {
	{ id = "LuckPotion", multiplier = 2 },
	{ id = "LuckPotionX5", multiplier = 5 },
	{ id = "LuckPotionX10", multiplier = 10 },
}

--- Shop-Ausbau 08.12.2026: "Max-Glück" (Designer: "unendlich Glück"). Solange der Trank-Eintrag `id` wirkt,
--- zählt das erspielte Glück als voll (Luck.capFor(rebirths)) und das Gesamtglück × multiplier.
--- Echt unendlich geht nicht (Seltenheits-Deckel, maxTotalLuck). Wirkzeit: Produkt in Config/Monetization.luau.
Luck.maxLuck = {
	id = "MaxLuck",
	multiplier = 2,
}

--[[
	Shop-Ausbau 08.12.2026: Reihenfolge und Deckel aller Glücks-Faktoren (Luck.compute). Designer-Vorgabe:
	alle Faktoren werden MULTIPLIZIERT (prozentual stapeln), nur Basis und Siegglück werden zum Grundglück
	addiert (Begleiter-Glück entfällt seit Welle A 08.12.2026, "companions" darum nicht mehr in order).
	  order           Reihenfolge in Formel und Aufschlüsselung (Anzeige):
	                  Grundglück (base + earned) × streak × rebirth × gamepass × playtimeBoost
	                  × potion × maxLuck × server × event
	  caps[...]       höchster Wert pro Faktor (Schutz gegen Konfig-Fehler und endloses Stapeln derselben Art).
	                  Der Rebirth-Faktor hat keinen eigenen Deckel (maxTotalLuck schützt).
	  maxBoostProduct 0 = aus. > 0: gamepass × playtimeBoost × potion × maxLuck × server × event höchstens so viel.
	                  Aus, weil der Deckel pro Karte über rarityMaxProbability läuft (Designer-Vorgabe).
	Beispiel alles gekauft und aktiv: 3 × 2 × 10 × 2 × 5 = ×600 auf das Grundglück; ab Glück ~150'000 liegt auch
	Secret am Deckel (1 zu 3'000, ab ~50'000), Mythisch schon ab ~30'000 (1 zu 100). OFFEN, Standardwerte.
]]
--- 20.12.2026 (Wunsch des Nutzers): mindestens ein Freund im selben Server = +10 % (zählt als +0,1 dazu).
Luck.friendMultiplier = 1.1

Luck.stacking = {
	order = {
		"base",
		"earned",
		"streak",
		"rebirth",
		"pets", -- Welle E 08.12.2026: Pet-Glück (Companions.petLuck), Deckel caps.pets
		"gamepass",
		"playtimeBoost",
		"potion",
		"maxLuck",
		"server",
		"event",
		"friends", -- 20.12.2026: Freund im selben Server (Luck.friendMultiplier)
	},
	caps = {
		-- Welle E 08.12.2026: alle Pets zusammen höchstens ×2 (+100 %). Der Wert in Prozent steht in
		-- Companions.petLuck.maxPercent; der kleinere Deckel gilt.
		pets = 2,
		gamepass = 3,
		playtimeBoost = 2,
		potion = 17, -- 20.12.2026: Summe aller Trank-Stufen (2 + 5 + 10)
		maxLuck = 2,
		server = 5,
		event = 10,
		friends = 1.1,
	} :: { [string]: number },
	maxBoostProduct = 0,
}

---------------------------------------------------------------------------
-- Begleiter-Glück: ENTFÄLLT seit Welle A 08.12.2026 (Designer-Entscheid "Pets geben NUR Münzen").
-- Vorher Common 1, Uncommon 2, Rare 5, Epic 15, Legendary 40, Mythic 150, Secret 500 (additiv).
-- Alle Werte 0, die Tabelle bleibt nur für alte Leser (tools/sim/luau_values.py). Luck.compute liest sie nicht.
---------------------------------------------------------------------------
Luck.companionLuck = {
	Common = 0,
	Uncommon = 0,
	Rare = 0,
	Epic = 0,
	Legendary = 0,
	Mythic = 0,
	Secret = 0,
} :: { [string]: number }

---------------------------------------------------------------------------
-- Wirkung auf die Seltenheits-Chancen
---------------------------------------------------------------------------

--- Exponent pro Seltenheit (Common wird nicht verwendet, ist der Rest). Uncommon wird seit 09.12.2026 (Eier) nicht
--- mehr gezogen; der Wert bleibt nur für alte Leser.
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
--- Episch und Legendär sind nach wenigen Zügen am Deckel: die Deckel bestimmen, wann sie fallen (Ziel 2–3 bzw.
--- 10–15 Min.). Gratis-Züge bleiben unter den Mythisch/Secret-Deckeln; diese begrenzen vor allem Packs.
--- mega fast-paced 08.12.2026: Mit dem prozentualen Rebirth-Faktor erreichen Vielspieler nach vielen Rebirths die
--- Deckel auch beim Gratis-Ziehen. Der Secret-Deckel hält Secret dann selten (Anzeige "1 zu N (Höchstwert)",
--- Luck.formatOneIn mit capped). Secret 0.001 -> 0.00025: erstes Secret nach 5–10 Std. (Kurz, ohne Käufe), danach
-- auch bei riesigem Glück höchstens 1 zu 4'000 (Gratis-Ziehen: etwa 1 Secret pro 7 Std. Spielzeit). docs/balancing.md 17.
--- Balancing C2 08.12.2026 (Designer: Secret "ein wenig mehr accessible", docs/balancing.md 20): Deckel 0.00025 ->
--- 1 / 3000. Wirkt erst bei hohem Glück (Rebirth-Lauf, Packs): erstes Secret mit Rebirth Kurz 6,9 -> 6,2 Std.,
--- Secret nach 10 Std. 68 % -> 75 %; am Deckel etwa 1 Secret pro 5 Std. Gratis-Ziehen. Ohne Rebirth unverändert.
--- Eier statt Packs 09.12.2026 (Designer-Entscheid): Uncommon 0.30 -> 0 (zieht nie mehr), Rare 0.25 -> 0.5 (Selten
--- nimmt Ungewöhnlich auf: Grund-Chance 1 zu 5, Deckel ab ca. Glück 5). Summe 0,567 < maxNonCommonShare 0,9. OFFEN.
Luck.rarityMaxProbability = {
	Uncommon = 0, -- Eier 09.12.2026: vorher 0.30 (Ungewöhnlich zieht nie mehr, Rarities.drawable = false)
	Rare = 0.5, -- Eier 09.12.2026: vorher 0.25
	Epic = 0.05, -- höchstens 1 zu 20
	Legendary = 0.007, -- höchstens 1 zu 143
	Mythic = 0.01, -- höchstens 1 zu 100
	Secret = 1 / 3000, -- höchstens 1 zu 3'000 (C2 08.12.2026, vorher 0.00025 = 1 zu 4'000; davor 0.001)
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

--- Deckel für das erspielte Glück bei `rebirths` Rebirths. capFor(0) = Luck.maxEarnedLuck.
--- mega fast-paced 08.12.2026: prozentual, maxEarnedLuck × min((1 + capPerRebirth) ^ r, capMaxFactor), ganzzahlig.
--- 15.12.2026: plus fester Aufschlag pro Rebirth (capStepPerRebirth): (maxEarnedLuck + step × r) × Prozent-Teil.
function Luck.capFor(rebirths: number?): number
	local count = math.max(math.floor(finite(rebirths, 0)), 0)
	-- 15.12.2026: feste Tabelle (Luck.capTable), danach fester Aufschlag capTableStepAfter
	local table_ = Luck.capTable
	if type(table_) == "table" and #table_ > 0 then
		local n = #table_
		if count < n then
			return math.floor(finite(table_[count + 1], Luck.maxEarnedLuck))
		end
		local last = finite(table_[n], Luck.maxEarnedLuck)
		local after = math.max(finite(Luck.capTableStepAfter, 0), 0)
		return math.floor(math.min(last + after * (count - n + 1), 1e15) + 0.5)
	end
	local perRebirth = math.max(finite(Luck.capPerRebirth, 0), 0)
	local maxFactor = math.max(finite(Luck.capMaxFactor, math.huge), 1)
	local factor = math.min((1 + perRebirth) ^ count, maxFactor)
	local step = math.max(finite(Luck.capStepPerRebirth, 0), 0)
	local base = Luck.maxEarnedLuck + step * count
	return math.floor(math.min(base * finite(factor, 1), 1e15) + 0.5)
end

--- Rebirth-Faktor nach `rebirths` Rebirths (Config/Rebirth.luau, getLuckFactor). Faktor im Produkt von
--- Luck.compute (multipliziert das Grundglück). mega fast-paced 08.12.2026: NICHT mehr im Tempo (getEarnedLuck).
function Luck.getRebirthMultiplier(rebirths: number?): number
	return math.max(finite(Rebirth.getLuckFactor(rebirths), 1), 1)
end

--- Welle E 08.12.2026: Start-Glück nach `rebirths` Rebirths (Config/Rebirth.luau luckBonus):
--- startShare × capFor(r), gerundet auf roundTo, höchstens maxShare × capFor(r). 0 bei 0 Rebirths oder aus.
--- Es zählt im erspielten Glück mit (getEarnedLuck), also auch für Deckel, Zonen und Rebirth-Bedingung.
function Luck.startLuckFor(rebirths: number?): number
	local count = math.max(math.floor(finite(rebirths, 0)), 0)
	local bonus = (Rebirth :: any).luckBonus
	if count <= 0 or type(bonus) ~= "table" or bonus.enabled ~= true then
		return 0
	end
	local maxShare = math.clamp(finite(bonus.maxShare, 1), 0, 1)
	local share = math.clamp(finite(bonus.startShare, 0), 0, maxShare)
	local cap = Luck.capFor(count)
	local step = math.max(math.floor(finite(bonus.roundTo, 1)), 1)
	local value = math.floor(share * cap / step + 0.5) * step
	return math.clamp(value, 0, cap)
end

--- Erspieltes Glück aus Glücks-Siegen und Glücks-Zügen (mega fast-paced 08.12.2026):
--- Start-Glück + Siege × luckPerWin + Züge × luckPerDraw, gedeckelt mit Luck.capFor(rebirths). OHNE
--- Rebirth-Faktor (F wirkt nur im Produkt von Luck.compute). `draws` nil = 0 (alte Aufrufer).
--- Welle E 08.12.2026: Start-Glück (Luck.startLuckFor) zählt mit, sobald rebirths >= 1.
function Luck.getEarnedLuck(totalWins: number, rebirths: number?, draws: number?): number
	local wins = math.max(finite(totalWins, 0), 0)
	local pulls = math.max(finite(draws, 0), 0)
	local raw = Luck.startLuckFor(rebirths) + wins * Luck.luckPerWin + pulls * math.max(finite(Luck.luckPerDraw, 0), 0)
	return math.min(raw, Luck.capFor(rebirths))
end

--- Glück, das im Durchgang noch fehlt, bis der Deckel erreicht ist (ohne Start-Glück). Für Anzeige und Simulation.
local function missingForCap(rebirths: number?): number
	return math.max(Luck.capFor(rebirths) - Luck.startLuckFor(rebirths), 0)
end

--- Glücks-Siege, die bei `rebirths` Rebirths den Deckel allein (ohne Züge) erreichen. Für Anzeige und Simulation.
--- Welle E 08.12.2026: ohne den Teil, den das Start-Glück schon abdeckt.
function Luck.winsForCap(rebirths: number?): number
	local perWin = Luck.luckPerWin
	if perWin <= 0 then
		return math.huge
	end
	return math.ceil(missingForCap(rebirths) / perWin - 1e-9)
end

--- Züge, die bei `rebirths` Rebirths den Deckel allein (ohne Siege) erreichen (mega fast-paced 08.12.2026).
function Luck.drawsForCap(rebirths: number?): number
	local perDraw = math.max(finite(Luck.luckPerDraw, 0), 0)
	if perDraw <= 0 then
		return math.huge
	end
	return math.ceil(missingForCap(rebirths) / perDraw - 1e-9)
end

--- Welle E 08.12.2026 (Überspringen): so viele Glücks-Siege braucht es, damit das erspielte Glück mit den
--- vorhandenen Zügen den Deckel erreicht (0 = schon erreicht). Für Data (rebirth.fillLuck).
function Luck.winsToFill(totalWins: number, rebirths: number?, draws: number?): number
	local perWin = Luck.luckPerWin
	if perWin <= 0 then
		return 0
	end
	local wins = math.max(finite(totalWins, 0), 0)
	local pulls = math.max(finite(draws, 0), 0)
	local have = Luck.startLuckFor(rebirths) + wins * perWin + pulls * math.max(finite(Luck.luckPerDraw, 0), 0)
	local missing = Luck.capFor(rebirths) - have
	if missing <= 1e-9 then
		return 0
	end
	return math.ceil(missing / perWin - 1e-9)
end

--- true, wenn das erspielte Glück den Deckel der aktuellen Stufe erreicht hat (Rebirth-Bedingung).
function Luck.isCapReached(totalWins: number, rebirths: number?, draws: number?): boolean
	return Luck.getEarnedLuck(totalWins, rebirths, draws) >= Luck.capFor(rebirths) - 1e-9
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
	--- mega fast-paced 08.12.2026: Glücks-Züge im Durchgang (profile.rebirth.draws). nil = 0.
	luckDraws: number?,
	streak: number,
	--- VERALTET (Welle A 08.12.2026, Pets geben kein Glück): wird ignoriert, alte Aufrufer bleiben gültig.
	companionLuck: number?,
	--- VERALTET (Welle A 08.12.2026): wird ignoriert.
	companionRarityIds: { string }?,
	hasLuckGamepass: boolean?,
	potionActive: boolean?,
	activeEventIds: { string }?,
	--- 20.12.2026: Freund im selben Server = Luck.friendMultiplier, sonst 1.
	friendMultiplier: number?,
	--- Shop-Ausbau 08.12.2026 (alle optional, alte Aufrufer bleiben gültig):
	--- Faktor des höchsten Glück-Gamepasses (2/3). Hat Vorrang vor hasLuckGamepass.
	gamepassMultiplier: number?,
	--- Gratis-Zeit-Boost "2× Glück" aktiv (eigener Faktor Luck.playtimeBoostMultiplier).
	playtimeBoostActive: boolean?,
	--- Faktor der höchsten aktiven Trank-Stufe (2/5/10). Hat Vorrang vor potionActive.
	potionMultiplier: number?,
	--- Max-Glück aktiv: erspieltes Glück = Deckel der Stufe, dazu × Luck.maxLuck.multiplier.
	maxLuckActive: boolean?,
	--- Server-Glück (höchstes aktives Server-Glück oder "Nach dem Einschlag"), 1 = keins.
	serverMultiplier: number?,
	--- Welle E 08.12.2026: Pet-Glück in Prozent (CompanionService.getLuckBonus, schon mit
	--- Companions.petLuck.maxPercent gedeckelt). Faktor = 1 + Prozent / 100, höchstens Luck.stacking.caps.pets.
	petLuckPercent: number?,
}

export type LuckBreakdown = {
	base: number, -- baseLuck
	additive: number, -- Grundglück: baseLuck + erspielt (mit Max-Glück: Deckel), ohne Faktoren
	earned: number, -- erspieltes Glück aus Siegen und Zügen (ohne F, gedeckelt; mit Max-Glück = Deckel)
	companions: number, -- Begleiter-Glück: seit Welle A 08.12.2026 immer 0 (Feld bleibt für alte Leser)
	streak: number, -- Multiplikator
	gamepass: number, -- Multiplikator
	potion: number, -- Multiplikator
	event: number, -- Multiplikator
	friends: number, -- 20.12.2026: 1.1 mit Freund im Server, sonst 1
	total: number, -- Gesamtglück
	--- Rebirth (07.12.2026): Anzahl, Faktor F, Deckel der Stufe, Begleiter-Glück ohne F,
	--- dauerhaftes Glück (Welten-Glück, Config/Worlds.luau).
	rebirths: number,
	rebirth: number,
	earnedCap: number,
	companionsRaw: number,
	permanent: number,
	--- Shop-Ausbau 08.12.2026: Spielzeit-Boost-, Max-Glück- und Server-Faktor, Produkt ALLER Faktoren
	--- (Serie × Rebirth × Gamepass × Spielzeit-Boost × Trank × Max-Glück × Server × Event), ob der (abgeschaltete)
	--- Deckel maxBoostProduct gegriffen hat, erspieltes Glück OHNE Max-Glück.
	playtimeBoost: number,
	maxLuck: number,
	maxLuckActive: boolean,
	server: number,
	boostProduct: number,
	boostCapped: boolean,
	earnedReal: number,
	--- Welle E 08.12.2026: Pet-Faktor (1 = keine Pets), Pet-Glück in Prozent (gedeckelt), Start-Glück im
	--- erspielten Glück.
	pets: number,
	petLuckPercent: number,
	startLuck: number,
}

--- Faktor >= 1, höchstens Luck.stacking.caps[name] (fehlt der Deckel: ohne Deckel).
local function capFactor(name: string, value: any): number
	local v = math.max(finite(value, 1), 1)
	local stacking = Luck.stacking
	local cap = if type(stacking) == "table" and type(stacking.caps) == "table" then stacking.caps[name] else nil
	if type(cap) == "number" and cap == cap and cap >= 1 then
		v = math.min(v, cap)
	end
	return v
end
Luck.capFactor = capFactor

--- Faktor des höchsten besessenen Glück-Gamepasses. owned = { [passKey] = true }. 1 = keiner.
--- (Der Gratis-Zeit-Boost ist seit der Designer-Vorgabe "multiplikativ" ein eigener Faktor: playtimeBoost.)
function Luck.getGamepassMultiplier(owned: { [string]: boolean }?): number
	local best = 1
	if type(owned) == "table" then
		for key, multiplier in Luck.gamepassMultipliers do
			if owned[key] == true then
				best = math.max(best, finite(multiplier, 1))
			end
		end
	end
	return capFactor("gamepass", best)
end

--- Alle gerade aktiven Trank-Stufen, stärkste zuerst. expiries = { [potionId] = Ablaufzeit (Server-Unixzeit) },
--- now = os.time(). Die alten IDs in Luck.potion.potionIds sind derselbe ×2-Trank und zählen einmal.
function Luck.getActivePotions(expiries: { [string]: number }, now: number): { { id: string, multiplier: number, expiresAt: number } }
	local list = {}
	for _, tier in Luck.potionTiers do
		local ids = if table.find(Luck.potion.potionIds, tier.id) then Luck.potion.potionIds else { tier.id }
		local expiry = 0
		for _, id in ids do
			expiry = math.max(expiry, finite(expiries[id], 0))
		end
		if expiry > now then
			table.insert(list, { id = tier.id, multiplier = finite(tier.multiplier, 1), expiresAt = expiry })
		end
	end
	table.sort(list, function(a, b)
		return a.multiplier > b.multiplier
	end)
	return list
end

--- 20.12.2026 (Wunsch des Nutzers): verschiedene Tränke zählen zusammen (×2 und ×5 = ×7).
--- Rückgabe: (Summe, früheste Ablaufzeit der aktiven Tränke, ID des stärksten) oder (1, 0, nil).
function Luck.getPotionTier(expiries: { [string]: number }, now: number): (number, number, string?)
	local active = Luck.getActivePotions(expiries, now)
	if #active == 0 then
		return 1, 0, nil
	end
	local sum, expiry = 0, math.huge
	for _, potion in active do
		sum += potion.multiplier
		expiry = math.min(expiry, potion.expiresAt)
	end
	return capFactor("potion", sum), expiry, active[1].id
end

--- 20.12.2026 (Wunsch des Nutzers): Glück wird addiert. Faktoren von 1 (nichts aktiv) zählen nicht mit; ist gar
--- nichts aktiv, ist das Ergebnis 1.
function Luck.addFactors(factors: { number }): number
	local sum = 0
	for _, value in factors do
		local v = finite(value, 1)
		if v > 1 then
			sum += v
		end
	end
	return math.max(sum, 1)
end

--- Alle Trank-IDs, die Glück geben (Stufen, alte Ersatz-IDs und Max-Glück), ohne Doppelte.
function Luck.getLuckPotionIds(): { string }
	local list: { string } = {}
	local function add(id: any)
		if type(id) == "string" and table.find(list, id) == nil then
			table.insert(list, id)
		end
	end
	for _, id in Luck.potion.potionIds do
		add(id)
	end
	for _, tier in Luck.potionTiers do
		add(tier.id)
	end
	add(Luck.maxLuck.id)
	return list
end

--- Berechnet Gesamtglück samt Aufschlüsselung (für die Anzeige "alle aktiven Boni").
--- Der SERVER ruft das auf; der Client zeigt nur das Ergebnis an.
function Luck.compute(inputs: LuckInputs): LuckBreakdown
	local rebirths = Rebirth.normalizeCount(inputs.rebirths)
	local factor = Luck.getRebirthMultiplier(rebirths)
	local earnedReal = Luck.getEarnedLuck(inputs.totalWins, rebirths, inputs.luckDraws)
	-- Shop-Ausbau 08.12.2026: Max-Glück = erspieltes Glück zählt als voll (Deckel der Stufe).
	local maxLuckActive = inputs.maxLuckActive == true
	local earned = if maxLuckActive then math.max(earnedReal, Luck.capFor(rebirths)) else earnedReal

	-- Welle A 08.12.2026 (Designer-Entscheid): Pets (vorher Begleiter) geben KEIN Glück mehr. Die Eingaben
	-- companionLuck/companionRarityIds werden ignoriert; die Felder bleiben 0 für alte Leser der Aufschlüsselung.
	local companionsRaw = 0
	local companions = 0

	-- Grundglück: nur Basis und Siegglück werden addiert.
	local additive = Luck.baseLuck + earned
	local streak = Luck.getStreakMultiplier(inputs.streak)
	-- Alle Faktoren mit Deckel (Luck.stacking.caps), Reihenfolge Luck.stacking.order. Sie werden MULTIPLIZIERT.
	local gamepass = capFactor(
		"gamepass",
		if inputs.gamepassMultiplier ~= nil
			then inputs.gamepassMultiplier
			elseif inputs.hasLuckGamepass then Luck.gamepassMultiplier
			else 1
	)
	local playtimeBoost = if inputs.playtimeBoostActive == true
		then capFactor("playtimeBoost", Luck.playtimeBoostMultiplier)
		else 1
	local potion = capFactor(
		"potion",
		if inputs.potionMultiplier ~= nil
			then inputs.potionMultiplier
			elseif inputs.potionActive then Luck.potion.multiplier
			else 1
	)
	local maxLuck = if maxLuckActive then capFactor("maxLuck", Luck.maxLuck.multiplier) else 1
	local server = capFactor("server", inputs.serverMultiplier)
	-- Welle E 08.12.2026: Pet-Glück als Faktor (Deckel caps.pets)
	local petPercent = math.max(finite(inputs.petLuckPercent, 0), 0)
	local pets = capFactor("pets", 1 + petPercent / 100)
	petPercent = (pets - 1) * 100

	local event = 1
	if inputs.activeEventIds then
		for _, eventId in inputs.activeEventIds do
			local multiplier = finite(Luck.eventMultipliers[eventId], 1)
			if multiplier > 0 then
				event *= multiplier
			end
		end
	end
	event = capFactor("event", event)
	local friends = capFactor("friends", inputs.friendMultiplier)

	-- Gekaufte/zeitweise Faktoren. Optionaler Deckel maxBoostProduct (Standard 0 = aus, der Deckel pro Karte
	-- läuft über rarityMaxProbability).
	local boosts = gamepass * playtimeBoost * potion * maxLuck * server * event
	local maxProduct = finite(Luck.stacking.maxBoostProduct, 0)
	local boostCapped = false
	if maxProduct >= 1 and boosts > maxProduct then
		boosts = maxProduct
		boostCapped = true
	end
	-- Produkt ALLER Faktoren (Serie und Rebirth ohne Deckel, maxTotalLuck schützt). Welle E: Pets dazu.
	local boostProduct = streak * factor * pets * boosts

	local total = finite(additive * boostProduct, Luck.baseLuck)
	total = math.clamp(total, 1, Luck.maxTotalLuck)
	-- Feste Chancen 10.12.2026 (Entscheid des Nutzers): Gratis-Glück (erspielt, Serie, Rebirth, Pets, Spielzeit)
	-- zählt NICHT mehr. Gesamtglück = nur gekauftes Glück (Pass × Trank × Max-Glück × Server × Event), 1 = nichts
	-- gekauft, höchstens Luck.maxEggBoost. Die Felder oben bleiben für alte Leser (Rebirth-Fortschritt).
	if Luck.onlyPurchasedLuck == true then
		-- 15.12.2026: Rebirth-Glück zählt. 20.12.2026 (Wunsch des Nutzers): alles addieren, nichts multiplizieren.
		local sum = Luck.addFactors({ factor, gamepass, potion, maxLuck, server, event }) + (friends - 1)
		total = math.clamp(finite(sum, 1), 1, math.max(finite(Luck.maxEggBoost, 1), 1))
		boostProduct = total
		-- Gratis-Faktoren in der Aufschlüsselung als ×1 melden (HUD zeigt sie dann nicht mehr)
		streak = 1
		pets = 1
		petPercent = 0
		playtimeBoost = 1
	end

	return {
		base = Luck.baseLuck,
		additive = additive,
		earned = earned,
		companions = companions,
		streak = streak,
		gamepass = gamepass,
		potion = potion,
		event = event,
		friends = friends,
		total = total,
		rebirths = rebirths,
		rebirth = factor,
		earnedCap = Luck.capFor(rebirths),
		companionsRaw = companionsRaw,
		-- Welten-Glück: dauerhaft (Grundglück ohne Max-Glück) × Rebirth-Faktor. Eine Welt soll nicht durch einen
		-- Kauf oder Zeit-Boost aufgehen.
		-- Welle E 08.12.2026: Pet-Glück nur mit Luck.petLuckCountsForWorlds (Standard aus).
		permanent = finite(
			(Luck.baseLuck + earnedReal) * factor * (if Luck.petLuckCountsForWorlds == true then pets else 1),
			Luck.baseLuck
		),
		playtimeBoost = playtimeBoost,
		maxLuck = maxLuck,
		maxLuckActive = maxLuckActive,
		server = server,
		boostProduct = boostProduct,
		boostCapped = boostCapped,
		earnedReal = earnedReal,
		pets = pets,
		petLuckPercent = petPercent,
		startLuck = Luck.startLuckFor(rebirths),
	}
end

--- Wahrscheinlichkeit jeder Seltenheit (Summe = 1) für ein Gesamtglück.
--- `extraMultiplier` ist optional (Pack-/Ei-Faktor luckMultiplier), wirkt wie mehr Glück.
--- `allowSecret` ist optional (Eier 09.12.2026): true = Secret kann kommen (Spezial-Ei, Eggs allowSecret);
--- nil/false = Secret 0. Nicht ziehbare Seltenheiten (Ungewöhnlich) sind immer 0 (Rarities.isDrawable).
--- Alte Aufrufer mit zwei Parametern bleiben gültig (dann ohne Secret und ohne Ungewöhnlich).
function Luck.rarityProbabilities(totalLuck: number, extraMultiplier: number?, allowSecret: boolean?): { [string]: number }
	local extra = math.max(finite(extraMultiplier, 1), 0)
	local luck = finite(finite(totalLuck, 1) * extra, 1)
	-- Pack-Faktoren dürfen über maxTotalLuck hinaus wirken, aber nie ins Unendliche.
	luck = math.clamp(luck, 1, Luck.maxTotalLuck * 100)

	local result: { [string]: number } = {}
	local sum = 0
	for _, rarity in Rarities.list do
		if rarity.id ~= "Common" then
			local p = 0
			if Rarities.isDrawable(rarity.id, allowSecret == true) then
				local exponent = finite(Luck.rarityExponent[rarity.id], 1)
				local cap = math.clamp(finite(Luck.rarityMaxProbability[rarity.id], 1), 0, 1)
				p = math.min((1 / rarity.oneIn) * luck ^ exponent, cap)
				p = math.max(finite(p, 0), 0)
			end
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
--- 20.12.2026: Kampfwerte (HP, Angriff, Schaden). Unter 1 Milliarde die ganze Zahl, darüber kurz: "1,25B", "51,0B".
function Luck.formatStat(value: number): string
	local n = math.abs(tonumber(value) or 0)
	if n ~= n or n < 1e9 or n == math.huge then
		return Luck.formatInteger(value)
	end
	local suffixes = { "B", "T", "Qa", "Qi" }
	local index = 1
	n /= 1e9
	while n >= 1000 and index < #suffixes do
		n /= 1000
		index += 1
	end
	local digits = if n < 10 then 2 elseif n < 100 then 1 else 0
	local scale = 10 ^ digits
	local text = string.gsub(string.format(`%.{digits}f`, math.floor(n * scale + 1e-6) / scale), "%.", ",")
	return (if value < 0 then "-" else "") .. text .. suffixes[index]
end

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
--- mega fast-paced 08.12.2026: capped = true hängt " (Höchstwert)" an (Seltenheits-Deckel erreicht: mehr Glück
--- macht diese Seltenheit nicht häufiger).
function Luck.formatOneIn(probability: number, capped: boolean?): string
	local p = finite(probability, 0)
	if p <= 0 then
		return "nie"
	end
	if p >= 1 then
		return "immer"
	end
	local text = "1 zu " .. Luck.formatLarge(1 / p)
	if capped == true then
		text ..= Luck.cappedSuffix
	end
	return text
end

--- Zusatz für "1 zu N" am Seltenheits-Deckel (mega fast-paced 08.12.2026).
Luck.cappedSuffix = " (max)"

--- mega fast-paced 08.12.2026: Welche Seltenheiten sind bei diesem Glück an ihrem Deckel (rarityMaxProbability)?
--- { [rarityId] = true }. Gleiche Rechnung wie Luck.rarityProbabilities (Eier 09.12.2026: nur ziehbare Seltenheiten,
--- Secret nur mit allowSecret = true).
function Luck.cappedRarities(totalLuck: number, extraMultiplier: number?, allowSecret: boolean?): { [string]: boolean }
	local extra = math.max(finite(extraMultiplier, 1), 0)
	local luck = math.clamp(finite(finite(totalLuck, 1) * extra, 1), 1, Luck.maxTotalLuck * 100)
	local result: { [string]: boolean } = {}
	for _, rarity in Rarities.list do
		if rarity.id ~= "Common" and Rarities.isDrawable(rarity.id, allowSecret == true) then
			local exponent = finite(Luck.rarityExponent[rarity.id], 1)
			local cap = math.clamp(finite(Luck.rarityMaxProbability[rarity.id], 1), 0, 1)
			if (1 / rarity.oneIn) * luck ^ exponent >= cap then
				result[rarity.id] = true
			end
		end
	end
	return result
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
