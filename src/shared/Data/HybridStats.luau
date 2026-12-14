--!strict
-- AUTOMATISCH ERZEUGT (Agent 2, Stats & Fakten). Werte hier anpassen; Begründungen in docs/balancing.md.

-- Basiswerte auf Level 1. Der Passiv-Effekt (passive) kommt im Kampf dazu und ist NICHT in hp/attack/defense/speed eingerechnet.
-- passive.id / passive.type = Typ-Schlüssel aus SpecialTypes.luau. Eltern und Namen stehen in der Config von Agent 1.
--
-- Regeln (Designer-Entscheid 07.12.2026, "fast-paced": ein Hybrid ist VIEL stärker als seine Eltern):
-- - Seltenheit = Seltenheit des selteneren Elternteils, auch Mythisch und Secret (vorher höchstens Legendär).
--   Stand 09.12.2026 (Eier): 20 Secret, 11 Mythisch, 16 Legendär, 1 Episch, 1 Selten, 1 Gewöhnlich
--   (vorher 20 Secret, 8 Mythisch, 1 Legendär, 17 Episch, 2 Selten, 2 Gewöhnlich).
-- - Vorlage = der Hybrid von Agent 2 (Durchschnitt der Eltern-Vorlagen mit shape, Kampfwert 1,10 × bzw. 1,05 ×
--   eines normalen Dinos gleicher Seltenheit), bei neuer Seltenheit umgerechnet wie Dreadnokylus (docs/balancing.md 13.1):
--   Angriff/Verteidigung × StatMultiplier-Verhältnis, HP × (StatMultiplier × HpRarityFactor)-Verhältnis,
--   Tempo +Balance.SpeedPerRarityStep je Stufe.
-- - Hybrid-Faktor: HP, Angriff und Verteidigung der Vorlage × Balance.HybridStatFactor (1,165), Tempo bleibt.
--   HP auf 10 gerundet, Angriff/Verteidigung/Tempo auf ganze Zahlen. Rollen und shape bleiben erhalten.
-- - special.power = Balance.Special.basePower[Seltenheit] − typeCost + hybridPowerBonus (0,1); Effekt-Parameter der
--   Spezial nach den Stufen-Formeln (docs/balancing.md 2, PARAM_RULES in tools/sim/audit.py). Passiv-Parameter sind
--   nicht stufenabhängig und blieben gleich.
-- - Ergebnis (Kampfwert Balance.getCombatRating, StatBonus eingerechnet, gleiches Level): jeder Hybrid ×1,56–1,85
--   seines stärkeren Elternteils, Median ×1,71. Prüfung: python -I tools/sim/audit.py (Abschnitt 4).
-- Die Zeile "-- 07.12.2026: …" über jedem Hybrid nennt die Werte davor.
-- Eier statt Packs (09.12.2026): Die Eltern haben jetzt die Seltenheit aus Config/Eggs.luau `Eggs.rarityPlan`
--   (Data/DinoStats.luau). 20 Hybride bekamen dadurch nach der Regel oben eine höhere Seltenheit (seltenerer
--   Elternteil) und wurden wie Dreadnokylus umgerechnet; die Zeile "-- 09.12.2026 (Eier): …" über dem Hybrid nennt
--   die Werte davor. Zeitalter-Tags = Zeitalter beider Eltern; nach den Umzügen (Eggs.movedDinos) angepasst bei
--   Dilophoraptor, Ichthyoraptor (Jura → Trias), Yutyraptor, Troodactyl (Kreide → Eiszeit) und Shonichthys (nur Trias).
--   Ergebnis (audit.py Abschnitt 4): jeder Hybrid ×1,57–1,84 seines stärkeren Elternteils, Median ×1,71.
-- Hybride 51-100 (14.12.2026): Eltern aus den 77 Dinos, die vorher nie Elternteil waren. Werte nach denselben Regeln:
--   Eltern auf die Hybrid-Seltenheit umgerechnet und gemittelt, dann HP × k und Angriff/Verteidigung × √k × 1,08 so,
--   dass der Kampfwert ×1,59–1,81 des stärkeren Elternteils ist (Ziel je Hybrid 1,60–1,80); special.power und
--   Effekt-Parameter nach Seltenheit wie oben. Ergebnis für alle 100: ×1,57–1,84, Median ×1,70 (audit.py).

local Types = require(script.Parent.Types)

local HybridStats: { [string]: Types.HybridStat } = {
	-- 1. Tyrannosaurus rex + Triceratops: erster Angriff doppelt, starker Biss
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2340, A 159, V 149, T 101, power 3,5.
	Rexatops = {
		rarity = "Secret",
		hp = 3660,
		attack = 225,
		defense = 210,
		speed = 107,
		special = {
			id = "HornbissAnsturm",
			name = "Hornbiss-Ansturm",
			description = "Stürmt mit den Hörnern voran und beisst dann mit voller Kraft zu.",
			power = 4.3,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "FirstHitBonus",
			type = "FirstHitBonus",
			description = "Sein erster normaler Angriff nach dem Betreten des Feldes macht doppelten Schaden.",
			params = { mult = 2 },
		},
		fact = "Fantasie-Hybrid aus Tyrannosaurus rex und Triceratops, steht für: erster Angriff doppelt, starker Biss. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Riese" },
	},
	-- 2. Velociraptor + Tyrannosaurus rex: schnell und hoher Biss-Schaden
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 1930, A 154, V 124, T 122, power 3,5.
	Raptorex = {
		rarity = "Secret",
		hp = 3020,
		attack = 218,
		defense = 175,
		speed = 128,
		special = {
			id = "TurboBiss",
			name = "Turbo-Biss",
			description = "Rast heran und beisst zweimal blitzschnell zu.",
			power = 4.3,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Angriff und Tempo sind um 15 % erhöht.",
			params = { stats = { attack = 0.15, speed = 0.15 } },
		},
		fact = "Fantasie-Hybrid aus Velociraptor und Tyrannosaurus rex, steht für: schnell und hoher Biss-Schaden. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 3. Spinosaurus + Tyrannosaurus rex: hoher Angriff, Bonus in Wasser-Arenen
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 1940, A 184, V 139, T 104, power 3,1, Slow.pct 0,35.
	Spinorex = {
		rarity = "Secret",
		hp = 3030,
		attack = 260,
		defense = 196,
		speed = 110,
		special = {
			id = "Flutbiss",
			name = "Flutbiss",
			description = "Ein mächtiger Biss aus dem Wasser, der den Gegner verlangsamt.",
			power = 3.9,
			type = "Slow",
			params = { pct = 0.4, duration = 4 },
		},
		passive = {
			id = "ArenaBonus",
			type = "ArenaBonus",
			description = "In Wasser-Arenen ist sein Angriff um 25 % erhöht.",
			params = { arenas = { "Wasser" }, stats = { attack = 0.25 } },
		},
		fact = "Fantasie-Hybrid aus Spinosaurus und Tyrannosaurus rex, steht für: hoher Angriff, Bonus in Wasser-Arenen. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Wasser", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 4. Ankylosaurus + Tyrannosaurus rex: hohe Verteidigung und hoher Angriff
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 1970, A 149, V 153, T 102, power 3, Stun.duration 1,4.
	Ankyrex = {
		rarity = "Secret",
		hp = 3080,
		attack = 210,
		defense = 216,
		speed = 108,
		special = {
			id = "Panzerkiefer",
			name = "Panzerkiefer",
			description = "Ein Keulenschlag gefolgt von einem Biss betäubt den Gegner.",
			power = 3.8,
			type = "Stun",
			params = { duration = 1.6 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Verteidigung +20 % und Angriff +15 %.",
			params = { stats = { defense = 0.2, attack = 0.15 } },
		},
		fact = "Fantasie-Hybrid aus Ankylosaurus und Tyrannosaurus rex, steht für: hohe Verteidigung und hoher Angriff. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Riese" },
	},
	-- 5. Velociraptor + Pteranodon: fliegt, sehr schnell, weicht oft aus
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Episch, HP 1890, A 137, V 114, T 150, power 3,2.
	-- 09.12.2026 (Eier): Episch → Legendär (seltenerer Elternteil Velociraptor jetzt Legendär), umgerechnet wie Dreadnokylus; vorher Episch, HP 2200, A 160, V 133, T 150, power 3,2.
	Raptoryx = {
		rarity = "Legendary",
		hp = 2560,
		attack = 176,
		defense = 146,
		speed = 153,
		special = {
			id = "Krallensturzflug",
			name = "Krallensturzflug",
			description = "Stürzt aus der Luft herab und trifft mit den Sichelkrallen.",
			power = 3.5,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "Dodge",
			type = "Dodge",
			description = "Fliegt und weicht 25 % aller normalen Angriffe aus.",
			params = { chance = 0.25 },
		},
		fact = "Fantasie-Hybrid aus Velociraptor und Pteranodon, steht für: fliegt, sehr schnell, weicht oft aus. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Luft", "Kreide", "Fleischfresser" },
	},
	-- 8. Carnotaurus + Velociraptor: greift immer zuerst an
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Episch, HP 1970, A 138, V 118, T 136, power 3,2.
	-- 09.12.2026 (Eier): Episch → Legendär (seltenerer Elternteil Velociraptor jetzt Legendär), umgerechnet wie Dreadnokylus; vorher Episch, HP 2300, A 161, V 137, T 136, power 3,2.
	Carnoraptor = {
		rarity = "Legendary",
		hp = 2680,
		attack = 177,
		defense = 150,
		speed = 139,
		special = {
			id = "Hornsprint",
			name = "Hornsprint",
			description = "Startet blitzartig und rammt den Gegner mit den Hörnern.",
			power = 3.5,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "FirstHitBonus",
			type = "FirstHitBonus",
			description = "Greift nach dem Betreten des Feldes immer zuerst an, der erste Treffer macht 25 % mehr Schaden.",
			params = { mult = 1.25, alwaysFirst = true },
		},
		fact = "Fantasie-Hybrid aus Carnotaurus und Velociraptor, steht für: greift immer zuerst an. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Kreide", "Fleischfresser" },
	},
	-- 9. Therizinosaurus + Tyrannosaurus rex: zwei Treffer pro Angriff
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2120, A 173, V 141, T 102, power 3,5.
	Therizorex = {
		rarity = "Secret",
		hp = 3320,
		attack = 244,
		defense = 199,
		speed = 108,
		special = {
			id = "Klauensturm",
			name = "Klauensturm",
			description = "Schlägt mit Riesenklauen und Kiefer viermal zu.",
			power = 4.3,
			type = "MultiHit",
			params = { hits = 4 },
		},
		passive = {
			id = "MultiHit",
			type = "MultiHit",
			description = "Jeder normale Angriff trifft zweimal mit je 60 % Schaden.",
			params = { scope = "normal", hits = 2, multEach = 0.6, chance = 1 },
		},
		fact = "Fantasie-Hybrid aus Therizinosaurus und Tyrannosaurus rex, steht für: zwei Treffer pro Angriff. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Riese" },
	},
	-- 10. Dilophosaurus + Velociraptor: Giftangriffe mit hohem Tempo
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Episch, HP 2010, A 131, V 115, T 151, power 2,9.
	-- 09.12.2026 (Eier): Episch → Mythisch (seltenerer Elternteil Dilophosaurus jetzt Mythisch), umgerechnet wie Dreadnokylus; vorher Episch, HP 2340, A 153, V 134, T 151, power 2,9, Bleed duration 5,5.
	Dilophoraptor = {
		rarity = "Mythic",
		hp = 3220,
		attack = 185,
		defense = 162,
		speed = 157,
		special = {
			id = "Giftspritzer",
			name = "Giftspritzer",
			description = "Ein schneller Giftbiss, der den Gegner nach und nach schwächt.",
			power = 3.6,
			type = "Bleed",
			params = { kind = "Poison", pctOfAttackPerSec = 0.06, duration = 6.5 },
		},
		passive = {
			id = "Bleed",
			type = "Bleed",
			description = "35 % Chance, dass ein normaler Angriff den Gegner vergiftet.",
			params = { trigger = "onHit", chance = 0.35, kind = "Poison", pctOfAttackPerSec = 0.05, duration = 3 },
		},
		fact = "Fantasie-Hybrid aus Dilophosaurus und Velociraptor, steht für: Giftangriffe mit hohem Tempo. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Trias", "Kreide", "Fleischfresser" },
	},
	-- 21. Yutyrannus + Velociraptor: gefiedert, kältefest, schnell
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Episch, HP 1910, A 137, V 128, T 136, power 3,2.
	-- 09.12.2026 (Eier): Episch → Legendär (seltenerer Elternteil Yutyrannus jetzt Legendär und Velociraptor jetzt Legendär), umgerechnet wie Dreadnokylus; vorher Episch, HP 2230, A 160, V 149, T 136, power 3,2.
	Yutyraptor = {
		rarity = "Legendary",
		hp = 2600,
		attack = 176,
		defense = 164,
		speed = 139,
		special = {
			id = "Federsturm",
			name = "Federsturm",
			description = "Wirbelt mit aufgeplustertem Gefieder und trifft dreimal.",
			power = 3.5,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "Resist",
			type = "Resist",
			description = "Kältefest: Kann nicht verlangsamt werden.",
			params = { kinds = { "Slow" }, pct = 1 },
		},
		fact = "Fantasie-Hybrid aus Yutyrannus und Velociraptor, steht für: gefiedert, kältefest, schnell. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Kreide", "Eiszeit", "Fleischfresser", "Riese" },
	},
	-- 27. Troodon + Pterodactylus: sieht gegnerische Spezials früher
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Gewöhnlich, HP 1260, A 103, V 89, T 126, power 1,8.
	-- 09.12.2026 (Eier): Gewöhnlich → Selten (seltenerer Elternteil Troodon jetzt Selten und Pterodactylus jetzt Selten), umgerechnet wie Dreadnokylus; vorher Gewöhnlich, HP 1470, A 120, V 104, T 126, power 1,8, Shield pct 0,35.
	Troodactyl = {
		rarity = "Rare",
		hp = 2030,
		attack = 145,
		defense = 126,
		speed = 132,
		special = {
			id = "Vorahnung",
			name = "Vorahnung",
			description = "Ahnt den nächsten Angriff voraus und schützt sich.",
			power = 2.4,
			type = "Shield",
			params = { pct = 0.41, duration = 3 },
		},
		passive = {
			id = "BlockBonus",
			type = "BlockBonus",
			description = "Gegnerische Spezialfähigkeiten blitzen 0,6 Sekunden früher auf.",
			params = { warningExtraSec = 0.6 },
		},
		fact = "Fantasie-Hybrid aus Troodon und Pterodactylus, steht für: sieht gegnerische Spezials früher. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Luft", "Jura", "Eiszeit", "Fleischfresser" },
	},
	-- 31. Stegosaurus + Tyrannosaurus rex: Rückschaden
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2340, A 158, V 144, T 107, power 3,2, Bleed.duration 6.
	Stegorex = {
		rarity = "Secret",
		hp = 3660,
		attack = 223,
		defense = 203,
		speed = 113,
		special = {
			id = "Stachelbiss",
			name = "Stachelbiss",
			description = "Ein Biss mit Stachelschwanz-Nachschlag, der Gegner blutet.",
			power = 4,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 7 },
		},
		passive = {
			id = "Reflect",
			type = "Reflect",
			description = "Wirft 15 % des erlittenen Schadens auf den Angreifer zurück.",
			params = { trigger = "any", pct = 0.15 },
		},
		fact = "Fantasie-Hybrid aus Stegosaurus und Tyrannosaurus rex, steht für: Rückschaden. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Jura", "Kreide", "Riese" },
	},
	-- 32. Ankylosaurus + Velociraptor: schneller Panzer mit Keulenschwanz
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Episch, HP 1900, A 124, V 134, T 117, power 2,7.
	-- 09.12.2026 (Eier): Episch → Legendär (seltenerer Elternteil Ankylosaurus jetzt Legendär und Velociraptor jetzt Legendär), umgerechnet wie Dreadnokylus; vorher Episch, HP 2210, A 144, V 156, T 117, power 2,7, Stun duration 1,3.
	Ankyraptor = {
		rarity = "Legendary",
		hp = 2570,
		attack = 158,
		defense = 171,
		speed = 120,
		special = {
			id = "Keulensprint",
			name = "Keulensprint",
			description = "Sprintet heran und schlägt mit dem Keulenschwanz zu, der Gegner ist kurz betäubt.",
			power = 3,
			type = "Stun",
			params = { duration = 1.4 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Verteidigung +30 % und Tempo +25 %.",
			params = { stats = { defense = 0.3, speed = 0.25 } },
		},
		fact = "Fantasie-Hybrid aus Ankylosaurus und Velociraptor, steht für: schneller Panzer mit Keulenschwanz. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide" },
	},
	-- 33. Spinosaurus + Ankylosaurus: Panzer-Segel, stark in Wasser-Arenen
	-- 07.12.2026: Legendär → Mythisch (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2180, A 162, V 163, T 101, power 3, Shield.pct 0,47.
	Spinokylus = {
		rarity = "Mythic",
		hp = 3000,
		attack = 208,
		defense = 209,
		speed = 104,
		special = {
			id = "Panzerwelle",
			name = "Panzerwelle",
			description = "Taucht hinter dem Panzer-Segel ab und nimmt kurz weniger Schaden.",
			power = 3.4,
			type = "Shield",
			params = { pct = 0.5, duration = 3 },
		},
		passive = {
			id = "ArenaBonus",
			type = "ArenaBonus",
			description = "In Wasser-Arenen sind Verteidigung +20 % und Angriff +15 %.",
			params = { arenas = { "Wasser" }, stats = { defense = 0.2, attack = 0.15 } },
		},
		fact = "Fantasie-Hybrid aus Spinosaurus und Ankylosaurus, steht für: Panzer-Segel, stark in Wasser-Arenen. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Wasser", "Kreide", "Riese" },
	},
	-- 34. Triceratops + Velociraptor: schnelle Hornattacke
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Episch, HP 2200, A 127, V 131, T 126, power 2,9.
	-- 09.12.2026 (Eier): Episch → Legendär (seltenerer Elternteil Triceratops jetzt Legendär und Velociraptor jetzt Legendär), umgerechnet wie Dreadnokylus; vorher Episch, HP 2560, A 148, V 153, T 126, power 2,9, ArmorPierce pct 0,5.
	Triceraptor = {
		rarity = "Legendary",
		hp = 2980,
		attack = 162,
		defense = 168,
		speed = 129,
		special = {
			id = "Hornpfeil",
			name = "Hornpfeil",
			description = "Schiesst nach vorn und durchbohrt mit den Hörnern die Abwehr.",
			power = 3.2,
			type = "ArmorPierce",
			params = { pct = 0.55 },
		},
		passive = {
			id = "PeriodicStrike",
			type = "PeriodicStrike",
			description = "Jeder 3. normale Angriff ist eine schnelle Hornattacke mit 60 % mehr Schaden.",
			params = { everyN = 3, mult = 1.6 },
		},
		fact = "Fantasie-Hybrid aus Triceratops und Velociraptor, steht für: schnelle Hornattacke. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Riese" },
	},
	-- 36. Pachycephalosaurus + Tyrannosaurus rex: Kopfstoss plus Biss
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2020, A 177, V 147, T 102, power 3,5.
	Pachyrex = {
		rarity = "Secret",
		hp = 3160,
		attack = 250,
		defense = 208,
		speed = 108,
		special = {
			id = "KopfnussBiss",
			name = "Kopfnuss-Biss",
			description = "Erst ein Kopfstoss, dann ein kräftiger Biss.",
			power = 4.3,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "MultiHit",
			type = "MultiHit",
			description = "35 % Chance auf Kopfstoss plus Biss: zwei Treffer mit je 75 % Schaden.",
			params = { scope = "normal", hits = 2, multEach = 0.75, chance = 0.35 },
		},
		fact = "Fantasie-Hybrid aus Pachycephalosaurus und Tyrannosaurus rex, steht für: Kopfstoss plus Biss. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Riese" },
	},
	-- 39. Therizinosaurus + Triceratops: hohe Verteidigung
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Episch, HP 2140, A 133, V 134, T 96, power 2,7.
	-- 09.12.2026 (Eier): Episch → Legendär (seltenerer Elternteil Therizinosaurus jetzt Legendär und Triceratops jetzt Legendär), umgerechnet wie Dreadnokylus; vorher Episch, HP 2490, A 155, V 156, T 96, power 2,7, Shield pct 0,44.
	Therizitops = {
		rarity = "Legendary",
		hp = 2900,
		attack = 170,
		defense = 171,
		speed = 99,
		special = {
			id = "Klauenschild",
			name = "Klauenschild",
			description = "Kreuzt Klauen und Hörner vor dem Körper und nimmt kurz weniger Schaden.",
			power = 3,
			type = "Shield",
			params = { pct = 0.47, duration = 3 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Verteidigung ist um 30 % erhöht.",
			params = { stats = { defense = 0.3 } },
		},
		fact = "Fantasie-Hybrid aus Therizinosaurus und Triceratops, steht für: hohe Verteidigung. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Kreide", "Riese" },
	},
	-- 45. Iguanodon + Tyrannosaurus rex: höhere Krit-Chance
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2160, A 163, V 152, T 109, power 3,2, ArmorPierce.pct 0,55.
	Iguanorex = {
		rarity = "Secret",
		hp = 3380,
		attack = 230,
		defense = 215,
		speed = 115,
		special = {
			id = "Daumenstich",
			name = "Daumenstich",
			description = "Sticht mit dem Daumenstachel genau in die Lücke der Abwehr.",
			power = 4,
			type = "ArmorPierce",
			params = { pct = 0.65 },
		},
		passive = {
			id = "Crit",
			type = "Crit",
			description = "Kritische Treffer sind um 20 Prozentpunkte wahrscheinlicher.",
			params = { chanceBonus = 0.2 },
		},
		fact = "Fantasie-Hybrid aus Iguanodon und Tyrannosaurus rex, steht für: höhere Krit-Chance. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Riese" },
	},
	-- 46. Pteranodon + Tyrannosaurus rex: Sturzflug-Spezial
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2110, A 165, V 138, T 122, power 3,5.
	Pterorex = {
		rarity = "Secret",
		hp = 3300,
		attack = 233,
		defense = 195,
		speed = 128,
		special = {
			id = "SturzflugBiss",
			name = "Sturzflug-Biss",
			description = "Stürzt aus grosser Höhe und beisst im Aufprall zu.",
			power = 4.3,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "DamageBonus",
			type = "DamageBonus",
			description = "Sturzflug: seine Spezialfähigkeit macht 30 % mehr Schaden.",
			params = { scope = "special", pct = 0.3 },
		},
		fact = "Fantasie-Hybrid aus Pteranodon und Tyrannosaurus rex, steht für: Sturzflug-Spezial. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Luft", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 47. Quetzalcoatlus + Tyrannosaurus rex: riesiger Flieger mit viel HP
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 1980, A 160, V 133, T 102, power 3, Stun.duration 1,4.
	Quetzarex = {
		rarity = "Secret",
		hp = 3100,
		attack = 226,
		defense = 188,
		speed = 108,
		special = {
			id = "Himmelsbeben",
			name = "Himmelsbeben",
			description = "Landet mit voller Wucht auf dem Gegner, der kurz betäubt ist.",
			power = 3.8,
			type = "Stun",
			params = { duration = 1.6 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "HP sind um 30 % erhöht.",
			params = { stats = { hp = 0.3 } },
		},
		fact = "Fantasie-Hybrid aus Quetzalcoatlus und Tyrannosaurus rex, steht für: riesiger Flieger mit viel HP. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Luft", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 48. Mosasaurus + Tyrannosaurus rex: heilt sich in Wasser-Arenen
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2140, A 169, V 145, T 105, power 2,9, Heal.pctMaxHp 0,16.
	Mosarex = {
		rarity = "Secret",
		hp = 3350,
		attack = 239,
		defense = 205,
		speed = 111,
		special = {
			id = "Gezeitenbiss",
			name = "Gezeitenbiss",
			description = "Ein Biss mit der Kraft der Gezeiten, der ihn dabei heilt.",
			power = 3.7,
			type = "Heal",
			params = { pctMaxHp = 0.19 },
		},
		passive = {
			id = "Regen",
			type = "Regen",
			description = "In Wasser-Arenen heilt er jede Sekunde 2 % seiner max. HP.",
			params = { arenas = { "Wasser" }, pctMaxHpPerTick = 0.02, interval = 1 },
		},
		fact = "Fantasie-Hybrid aus Mosasaurus und Tyrannosaurus rex, steht für: heilt sich in Wasser-Arenen. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Wasser", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 49. Sarcosuchus + Tyrannosaurus rex: Biss verlangsamt
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2440, A 151, V 162, T 99, power 3,1, Slow.pct 0,35.
	Sarcorex = {
		rarity = "Secret",
		hp = 3820,
		attack = 213,
		defense = 229,
		speed = 105,
		special = {
			id = "TodesrollenBiss",
			name = "Todesrollen-Biss",
			description = "Packt zu und rollt sich, der Gegner wird stark verlangsamt.",
			power = 3.9,
			type = "Slow",
			params = { pct = 0.4, duration = 4 },
		},
		passive = {
			id = "Slow",
			type = "Slow",
			description = "Jeder normale Angriff verlangsamt den Gegner 2 Sekunden um 10 %.",
			params = { trigger = "onHit", chance = 1, pct = 0.1, duration = 2 },
		},
		fact = "Fantasie-Hybrid aus Sarcosuchus und Tyrannosaurus rex, steht für: Biss verlangsamt. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Wasser", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 50. Deinosuchus + Spinosaurus: Bonus gegen Wasser-Dinos
	-- 07.12.2026: Legendär → Mythisch (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2090, A 174, V 141, T 104, power 3,2, ArmorPierce.pct 0,55.
	Deinospinus = {
		rarity = "Mythic",
		hp = 2880,
		attack = 224,
		defense = 181,
		speed = 107,
		special = {
			id = "Sumpfjaeger",
			name = "Sumpfjäger",
			description = "Schnappt aus dem Hinterhalt zu und durchbricht die Abwehr.",
			power = 3.6,
			type = "ArmorPierce",
			params = { pct = 0.6 },
		},
		passive = {
			id = "TypeBonus",
			type = "TypeBonus",
			description = "Macht 30 % mehr Schaden gegen Wasser-Dinos.",
			params = { vsTags = { "Wasser" }, damagePct = 0.3 },
		},
		fact = "Fantasie-Hybrid aus Deinosuchus und Spinosaurus, steht für: Bonus gegen Wasser-Dinos. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Wasser", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 51. Liopleurodon + Giganotosaurus: Meeresmonster mit Riesenbiss
	-- 07.12.2026: Legendär → Mythisch (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2210, A 167, V 142, T 103, power 3,5.
	Liogiga = {
		rarity = "Mythic",
		hp = 3040,
		attack = 215,
		defense = 182,
		speed = 106,
		special = {
			id = "Abgrundkiefer",
			name = "Abgrundkiefer",
			description = "Riesige Kiefer schnappen aus der Tiefe zu.",
			power = 3.9,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "DamageBonus",
			type = "DamageBonus",
			description = "Riesenbiss: normale Angriffe machen 25 % mehr Schaden.",
			params = { scope = "normal", pct = 0.25 },
		},
		fact = "Fantasie-Hybrid aus Liopleurodon und Giganotosaurus, steht für: Meeresmonster mit Riesenbiss. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Wasser", "Jura", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 52. Kronosaurus + Spinosaurus: Wasser-Titan mit viel HP
	-- 07.12.2026: Legendär → Mythisch (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 1900, A 165, V 131, T 103, power 3, Stun.duration 1,4.
	Kronospinus = {
		rarity = "Mythic",
		hp = 2610,
		attack = 212,
		defense = 168,
		speed = 106,
		special = {
			id = "Titanenwelle",
			name = "Titanenwelle",
			description = "Eine gewaltige Welle wirft den Gegner kurz um.",
			power = 3.4,
			type = "Stun",
			params = { duration = 1.5 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "HP sind um 30 % erhöht.",
			params = { stats = { hp = 0.3 } },
		},
		fact = "Fantasie-Hybrid aus Kronosaurus und Spinosaurus, steht für: Wasser-Titan mit viel HP. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Wasser", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 53. Tapejara + Velociraptor: senkt gegnerischen Angriff
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Episch, HP 2010, A 137, V 115, T 136, power 2,8.
	-- 09.12.2026 (Eier): Episch → Legendär (seltenerer Elternteil Velociraptor jetzt Legendär), umgerechnet wie Dreadnokylus; vorher Episch, HP 2340, A 160, V 134, T 136, power 2,8, Weaken pct 0,275.
	Tapejaraptor = {
		rarity = "Legendary",
		hp = 2730,
		attack = 176,
		defense = 147,
		speed = 139,
		special = {
			id = "Kammblitz",
			name = "Kammblitz",
			description = "Blendet mit dem Kopfkamm und schwächt den Angriff des Gegners stark.",
			power = 3.1,
			type = "Weaken",
			params = { stat = "attack", pct = 0.3, duration = 5 },
		},
		passive = {
			id = "Weaken",
			type = "Weaken",
			description = "Solange er auf dem Feld steht, ist der Angriff des Gegners um 12 % gesenkt.",
			params = { trigger = "aura", stat = "attack", pct = 0.12 },
		},
		fact = "Fantasie-Hybrid aus Tapejara und Velociraptor, steht für: senkt gegnerischen Angriff. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Luft", "Kreide" },
	},
	-- 56. Archaeopteryx + Deinonychus: Sprung- und Flugangriff
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Selten, HP 1840, A 124, V 100, T 131, power 2,9.
	-- 09.12.2026 (Eier): Selten → Episch (seltenerer Elternteil Archaeopteryx jetzt Episch), umgerechnet wie Dreadnokylus; vorher Selten, HP 2140, A 144, V 117, T 131, power 2,9.
	Archaeonychus = {
		rarity = "Epic",
		hp = 2400,
		attack = 158,
		defense = 129,
		speed = 134,
		special = {
			id = "UrvogelSprung",
			name = "Urvogel-Sprung",
			description = "Springt, flattert hoch und trifft zweimal von oben.",
			power = 3.2,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "PeriodicStrike",
			type = "PeriodicStrike",
			description = "Jeder 3. normale Angriff ist ein Sprung- und Flugangriff mit 60 % mehr Schaden.",
			params = { everyN = 3, mult = 1.6 },
		},
		fact = "Fantasie-Hybrid aus Archaeopteryx und Deinonychus, steht für: Sprung- und Flugangriff. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Luft", "Jura", "Kreide", "Fleischfresser" },
	},
	-- 57. Ichthyosaurus + Velociraptor: schnellster Schwimmer
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Episch, HP 1840, A 135, V 113, T 136, power 3,2.
	-- 09.12.2026 (Eier): Episch → Legendär (seltenerer Elternteil Velociraptor jetzt Legendär), umgerechnet wie Dreadnokylus; vorher Episch, HP 2140, A 157, V 132, T 136, power 3,2.
	Ichthyoraptor = {
		rarity = "Legendary",
		hp = 2490,
		attack = 172,
		defense = 145,
		speed = 139,
		special = {
			id = "Torpedo",
			name = "Torpedo",
			description = "Schiesst wie ein Torpedo auf den Gegner zu.",
			power = 3.5,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Tempo ist um 30 % erhöht.",
			params = { stats = { speed = 0.3 } },
		},
		fact = "Fantasie-Hybrid aus Ichthyosaurus und Velociraptor, steht für: schnellster Schwimmer. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Wasser", "Trias", "Kreide", "Fleischfresser" },
	},
	-- 58. Postosuchus + Tyrannosaurus rex: sehr starker erster Biss
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2160, A 170, V 143, T 101, power 3,2, Bleed.duration 6.
	Postorex = {
		rarity = "Secret",
		hp = 3380,
		attack = 240,
		defense = 202,
		speed = 107,
		special = {
			id = "Urbiss",
			name = "Urbiss",
			description = "Ein urzeitlicher Biss, der den Gegner lange bluten lässt.",
			power = 4,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 7 },
		},
		passive = {
			id = "FirstHitBonus",
			type = "FirstHitBonus",
			description = "Sein erster normaler Angriff nach dem Betreten des Feldes macht 150 % mehr Schaden.",
			params = { mult = 2.5 },
		},
		fact = "Fantasie-Hybrid aus Postosuchus und Tyrannosaurus rex, steht für: sehr starker erster Biss. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Trias", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 59. Baryonyx + Mosasaurus: Spezial trifft doppelt
	-- 07.12.2026: Legendär → Mythisch (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2150, A 163, V 151, T 110, power 3,5.
	Baryosaurus = {
		rarity = "Mythic",
		hp = 2960,
		attack = 209,
		defense = 194,
		speed = 113,
		special = {
			id = "Doppelwelle",
			name = "Doppelwelle",
			description = "Zwei Wellen hintereinander, jede mit Biss.",
			power = 3.9,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "MultiHit",
			type = "MultiHit",
			description = "Seine Spezialfähigkeit trifft ein zweites Mal mit 60 % Schaden.",
			params = { scope = "special", hits = 2, multEach = 0.6, chance = 1 },
		},
		fact = "Fantasie-Hybrid aus Baryonyx und Mosasaurus, steht für: Spezial trifft doppelt. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Wasser", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 60. Plesiosaurus + Tyrannosaurus rex: Fernbiss
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2150, A 165, V 151, T 108, power 3,2, ArmorPierce.pct 0,55.
	Plesiorex = {
		rarity = "Secret",
		hp = 3360,
		attack = 233,
		defense = 213,
		speed = 114,
		special = {
			id = "Langhalsbiss",
			name = "Langhalsbiss",
			description = "Beisst mit dem langen Hals aus der Distanz durch die Abwehr.",
			power = 4,
			type = "ArmorPierce",
			params = { pct = 0.65 },
		},
		passive = {
			id = "Ranged",
			type = "Ranged",
			description = "Fernbiss: greift beim Betreten des Feldes sofort an, seine Angriffe lösen keinen Rückschaden aus.",
			params = { openingHitMult = 1, ignoresReflect = true },
		},
		fact = "Fantasie-Hybrid aus Plesiosaurus und Tyrannosaurus rex, steht für: Fernbiss. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Wasser", "Jura", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 61. Stegosaurus + Triceratops: Rückschaden
	-- 07.12.2026: Legendär → Mythisch (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2720, A 140, V 157, T 104, power 3,2, Bleed.duration 6.
	Stegotops = {
		rarity = "Mythic",
		hp = 3740,
		attack = 180,
		defense = 202,
		speed = 107,
		special = {
			id = "Stachelhorn",
			name = "Stachelhorn",
			description = "Ein Stoss mit Hörnern und Schwanzstacheln, der Gegner blutet.",
			power = 3.6,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 6.5 },
		},
		passive = {
			id = "Reflect",
			type = "Reflect",
			description = "Wirft 15 % des erlittenen Schadens auf den Angreifer zurück.",
			params = { trigger = "any", pct = 0.15 },
		},
		fact = "Fantasie-Hybrid aus Stegosaurus und Triceratops, steht für: Rückschaden. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Jura", "Kreide", "Riese" },
	},
	-- 62. Ankylosaurus + Triceratops: sehr hohe Verteidigung
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Episch, HP 2280, A 121, V 154, T 95, power 2,7.
	-- 09.12.2026 (Eier): Episch → Legendär (seltenerer Elternteil Ankylosaurus jetzt Legendär und Triceratops jetzt Legendär), umgerechnet wie Dreadnokylus; vorher Episch, HP 2660, A 141, V 179, T 95, power 2,7, Shield pct 0,44.
	Ankylotops = {
		rarity = "Legendary",
		hp = 3100,
		attack = 155,
		defense = 196,
		speed = 98,
		special = {
			id = "Festungsramme",
			name = "Festungsramme",
			description = "Rammt den Gegner und verschanzt sich danach im Panzer.",
			power = 3,
			type = "Shield",
			params = { pct = 0.47, duration = 3 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Verteidigung +40 %, dafür Tempo −10 %.",
			params = { stats = { defense = 0.4, speed = -0.1 } },
		},
		fact = "Fantasie-Hybrid aus Ankylosaurus und Triceratops, steht für: sehr hohe Verteidigung. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Kreide", "Riese" },
	},
	-- 65. Dreadnoughtus + Ankylosaurus: gepanzerter Riese
	-- Agent 36: auf Legendär gehoben, weil Dreadnoughtus seit 07.12.2026 Legendär ist (Regel: Seltenheit des
	-- selteneren Elternteils). Umrechnung wie bei den hochgestuften Dinos: A/V × 1,46/1,33, HP × (1,46 × 1,238)/(1,33 × 1,167),
	-- Tempo +3, power 3,4 − 0,5 + 0,1, Shield 0,35 + 0,03 × 4. Vorher Episch: HP 2400, A 111, V 142, T 93, power 2,7, Shield 0,44.
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2790, A 122, V 156, T 96, power 3.
	Dreadnokylus = {
		rarity = "Legendary",
		hp = 3250,
		attack = 142,
		defense = 182,
		speed = 96,
		special = {
			id = "Panzerberg",
			name = "Panzerberg",
			description = "Wird zum gepanzerten Berg und nimmt kurz viel weniger Schaden.",
			power = 3,
			type = "Shield",
			params = { pct = 0.47, duration = 3 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "HP und Verteidigung sind um 20 % erhöht.",
			params = { stats = { hp = 0.2, defense = 0.2 } },
		},
		fact = "Fantasie-Hybrid aus Dreadnoughtus und Ankylosaurus, steht für: gepanzerter Riese. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Kreide", "Riese" },
	},
	-- 68. Pachycephalosaurus + Triceratops: betäubt oft
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Episch, HP 2120, A 140, V 140, T 95, power 2,7.
	-- 09.12.2026 (Eier): Episch → Legendär (seltenerer Elternteil Triceratops jetzt Legendär), umgerechnet wie Dreadnokylus; vorher Episch, HP 2470, A 163, V 163, T 95, power 2,7, Stun duration 1,3.
	Pachytops = {
		rarity = "Legendary",
		hp = 2880,
		attack = 179,
		defense = 179,
		speed = 98,
		special = {
			id = "Hornschaedel",
			name = "Hornschädel",
			description = "Ein Stoss mit Hornschädel, der Gegner ist lange betäubt.",
			power = 3,
			type = "Stun",
			params = { duration = 1.4 },
		},
		passive = {
			id = "Stun",
			type = "Stun",
			description = "30 % Chance, dass ein normaler Angriff den Gegner 0,8 Sekunden betäubt.",
			params = { trigger = "onHit", chance = 0.3, duration = 0.8 },
		},
		fact = "Fantasie-Hybrid aus Pachycephalosaurus und Triceratops, steht für: betäubt oft. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Kreide", "Riese" },
	},
	-- 70. Styracosaurus + Ankylosaurus: Stachelkragen und Keulenschwanz
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Episch, HP 1900, A 143, V 159, T 98, power 2,9.
	-- 09.12.2026 (Eier): Episch → Legendär (seltenerer Elternteil Ankylosaurus jetzt Legendär), umgerechnet wie Dreadnokylus; vorher Episch, HP 2210, A 167, V 185, T 98, power 2,9, Bleed duration 5,5.
	Styracokylus = {
		rarity = "Legendary",
		hp = 2570,
		attack = 183,
		defense = 203,
		speed = 101,
		special = {
			id = "Stachelkeule",
			name = "Stachelkeule",
			description = "Ein Hieb mit dem Keulenschwanz und ein Stoss mit dem Stachelkragen, der Gegner blutet.",
			power = 3.2,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 6 },
		},
		passive = {
			id = "Stun",
			type = "Stun",
			description = "Keulenschwanz: 20 % Chance, dass ein normaler Angriff den Gegner 0,8 Sekunden betäubt.",
			params = { trigger = "onHit", chance = 0.2, duration = 0.8 },
		},
		fact = "Fantasie-Hybrid aus Styracosaurus und Ankylosaurus, steht für: Stachelkragen und Keulenschwanz. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Kreide" },
	},
	-- 74. Protoceratops + Velociraptor: stärker, wenn er angegriffen wird
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Episch, HP 1960, A 139, V 130, T 123, power 2,7.
	-- 09.12.2026 (Eier): Episch → Legendär (seltenerer Elternteil Velociraptor jetzt Legendär), umgerechnet wie Dreadnokylus; vorher Episch, HP 2280, A 162, V 151, T 123, power 2,7, Buff pct 0,29.
	Protoraptor = {
		rarity = "Legendary",
		hp = 2660,
		attack = 178,
		defense = 166,
		speed = 126,
		special = {
			id = "Gegenwehr",
			name = "Gegenwehr",
			description = "Wehrt sich mit aller Kraft und greift kurz deutlich stärker an.",
			power = 3,
			type = "Buff",
			params = { stat = "attack", pct = 0.32, duration = 6 },
		},
		passive = {
			id = "Stacking",
			type = "Stacking",
			description = "Jeder erlittene Treffer erhöht seinen Angriff um 3 % (bis zu 10-mal).",
			params = { trigger = "onHitTaken", stats = { attack = 0.03 }, maxStacks = 10 },
		},
		fact = "Fantasie-Hybrid aus Protoceratops und Velociraptor, steht für: stärker, wenn er angegriffen wird. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide" },
	},
	-- 76. Amargasaurus + Diplodocus: Rückschaden
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Episch, HP 2300, A 131, V 140, T 99, power 2,9.
	-- 09.12.2026 (Eier): Episch → Mythisch (seltenerer Elternteil Diplodocus jetzt Mythisch), umgerechnet wie Dreadnokylus; vorher Episch, HP 2680, A 153, V 163, T 99, power 2,9, Bleed duration 5,5.
	Amargadocus = {
		rarity = "Mythic",
		hp = 3690,
		attack = 185,
		defense = 197,
		speed = 105,
		special = {
			id = "StachelhalsPeitsche",
			name = "Stachelhals-Peitsche",
			description = "Peitscht mit dem stacheligen Hals, der Gegner blutet.",
			power = 3.6,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 6.5 },
		},
		passive = {
			id = "Reflect",
			type = "Reflect",
			description = "Halsstacheln: wirft 15 % des erlittenen Schadens auf den Angreifer zurück.",
			params = { trigger = "any", pct = 0.15 },
		},
		fact = "Fantasie-Hybrid aus Amargasaurus und Diplodocus, steht für: Rückschaden. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Jura", "Kreide", "Riese" },
	},
	-- 77. Mamenchisaurus + Brachiosaurus: Fernangriff
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2800, A 143, V 156, T 92, power 3,5.
	Mamenchibrachio = {
		rarity = "Secret",
		hp = 4380,
		attack = 202,
		defense = 220,
		speed = 98,
		special = {
			id = "FernhalsSchlag",
			name = "Fernhals-Schlag",
			description = "Schlägt mit dem extrem langen Hals aus grosser Entfernung zu.",
			power = 4.3,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "Ranged",
			type = "Ranged",
			description = "Fernangriff: greift beim Betreten des Feldes sofort an, seine Angriffe lösen keinen Rückschaden aus.",
			params = { openingHitMult = 1, ignoresReflect = true },
		},
		fact = "Fantasie-Hybrid aus Mamenchisaurus und Brachiosaurus, steht für: Fernangriff. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Jura", "Riese" },
	},
	-- 80. Saltasaurus + Ankylosaurus: gepanzerter Langhals
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Episch, HP 2220, A 119, V 143, T 94, power 2,7.
	-- 09.12.2026 (Eier): Episch → Legendär (seltenerer Elternteil Ankylosaurus jetzt Legendär), umgerechnet wie Dreadnokylus; vorher Episch, HP 2590, A 139, V 167, T 94, power 2,7, Shield pct 0,44.
	Saltakylus = {
		rarity = "Legendary",
		hp = 3020,
		attack = 153,
		defense = 183,
		speed = 97,
		special = {
			id = "Panzerhals",
			name = "Panzerhals",
			description = "Zieht den gepanzerten Hals ein und nimmt kurz weniger Schaden.",
			power = 3,
			type = "Shield",
			params = { pct = 0.47, duration = 3 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "HP +15 % und Verteidigung +20 %.",
			params = { stats = { hp = 0.15, defense = 0.2 } },
		},
		fact = "Fantasie-Hybrid aus Saltasaurus und Ankylosaurus, steht für: gepanzerter Langhals. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Kreide" },
	},
	-- 82. Gallimimus + Oviraptor: sehr schnell, stiehlt Spezial-Energie
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Gewöhnlich, HP 1290, A 97, V 82, T 147, power 1,9.
	Gallovi = {
		rarity = "Common",
		hp = 1500,
		attack = 113,
		defense = 96,
		speed = 147,
		special = {
			id = "Energieklau",
			name = "Energieklau",
			description = "Schnappt dem Gegner einen grossen Teil seiner Spezial-Energie weg.",
			power = 1.9,
			type = "EnergySteal",
			params = { pct = 0.3 },
		},
		passive = {
			id = "EnergySteal",
			type = "EnergySteal",
			description = "Jeder normale Angriff stiehlt 8 % der gegnerischen Spezial-Ladung.",
			params = { trigger = "onHit", pct = 0.08 },
		},
		fact = "Fantasie-Hybrid aus Gallimimus und Oviraptor, steht für: sehr schnell, stiehlt Spezial-Energie. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide" },
	},
	-- 83. Deinocheirus + Therizinosaurus: Riesenklauen, hoher Schaden
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Episch, HP 2240, A 137, V 138, T 93, power 3,2.
	-- 09.12.2026 (Eier): Episch → Legendär (seltenerer Elternteil Therizinosaurus jetzt Legendär), umgerechnet wie Dreadnokylus; vorher Episch, HP 2610, A 160, V 161, T 93, power 3,2.
	Deinotheri = {
		rarity = "Legendary",
		hp = 3040,
		attack = 176,
		defense = 177,
		speed = 96,
		special = {
			id = "Riesenklauen",
			name = "Riesenklauen",
			description = "Schlägt dreimal mit den riesigen Klauen zu.",
			power = 3.5,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "DamageBonus",
			type = "DamageBonus",
			description = "Riesenklauen: alle Angriffe machen 20 % mehr Schaden.",
			params = { scope = "all", pct = 0.2 },
		},
		fact = "Fantasie-Hybrid aus Deinocheirus und Therizinosaurus, steht für: Riesenklauen, hoher Schaden. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Riese" },
	},
	-- 87. Plateosaurus + Brachiosaurus: Bonus mit Trias-Dinos im Team
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2570, A 147, V 152, T 104, power 3, Buff.pct 0,32.
	Plateobrachio = {
		rarity = "Secret",
		hp = 4020,
		attack = 208,
		defense = 215,
		speed = 110,
		special = {
			id = "UrahnenRuf",
			name = "Urahnen-Ruf",
			description = "Ruft seine urzeitlichen Vorfahren und wird kurz widerstandsfähiger.",
			power = 3.8,
			type = "Buff",
			params = { stat = "defense", pct = 0.38, duration = 6 },
		},
		passive = {
			id = "TeamSynergy",
			type = "TeamSynergy",
			description = "Für jeden anderen Trias-Dino im Team: HP +6 % und Verteidigung +6 %.",
			params = { requireTags = { "Trias" }, perMember = { hp = 0.06, defense = 0.06 }, maxMembers = 2 },
		},
		fact = "Fantasie-Hybrid aus Plateosaurus und Brachiosaurus, steht für: Bonus mit Trias-Dinos im Team. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Trias", "Jura", "Riese" },
	},
	-- 91. Tanystropheus + Plesiosaurus: Fernangriff
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Selten, HP 1760, A 128, V 127, T 106, power 2,6.
	-- 09.12.2026 (Eier): Selten → Mythisch (seltenerer Elternteil Tanystropheus jetzt Mythisch), umgerechnet wie Dreadnokylus; vorher Selten, HP 2050, A 149, V 148, T 106, power 2,6, ArmorPierce pct 0,45.
	Tanyplesio = {
		rarity = "Mythic",
		hp = 3170,
		attack = 198,
		defense = 197,
		speed = 115,
		special = {
			id = "Halsharpune",
			name = "Halsharpune",
			description = "Schiesst den langen Hals wie eine Harpune nach vorn.",
			power = 3.6,
			type = "ArmorPierce",
			params = { pct = 0.6 },
		},
		passive = {
			id = "Ranged",
			type = "Ranged",
			description = "Fernangriff: greift beim Betreten des Feldes sofort an, seine Angriffe lösen keinen Rückschaden aus.",
			params = { openingHitMult = 1, ignoresReflect = true },
		},
		fact = "Fantasie-Hybrid aus Tanystropheus und Plesiosaurus, steht für: Fernangriff. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fisch",
		tags = { "Land", "Wasser", "Trias", "Jura", "Fleischfresser" },
	},
	-- 93. Shonisaurus + Ichthyosaurus: viel HP
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2450, A 135, V 128, T 115, power 3, Stun.duration 1,4.
	Shonichthys = {
		rarity = "Secret",
		hp = 3830,
		attack = 191,
		defense = 181,
		speed = 121,
		special = {
			id = "Walwelle",
			name = "Walwelle",
			description = "Eine riesige Welle wirft den Gegner kurz um.",
			power = 3.8,
			type = "Stun",
			params = { duration = 1.6 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "HP sind um 30 % erhöht.",
			params = { stats = { hp = 0.3 } },
		},
		fact = "Fantasie-Hybrid aus Shonisaurus und Ichthyosaurus, steht für: viel HP. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fisch",
		tags = { "Wasser", "Trias", "Fleischfresser", "Riese" },
	},
	-- 94. Desmatosuchus + Ankylosaurus: Rückschaden
	-- 07.12.2026: HP/A/V × 1,165 (Hybrid-Faktor); vorher Episch, HP 2270, A 127, V 161, T 96, power 2,7.
	-- 09.12.2026 (Eier): Episch → Legendär (seltenerer Elternteil Ankylosaurus jetzt Legendär), umgerechnet wie Dreadnokylus; vorher Episch, HP 2640, A 148, V 188, T 96, power 2,7, Shield pct 0,44.
	Desmatokylus = {
		rarity = "Legendary",
		hp = 3070,
		attack = 162,
		defense = 206,
		speed = 99,
		special = {
			id = "Stachelpanzer",
			name = "Stachelpanzer",
			description = "Verschanzt sich im Stachelpanzer und nimmt kurz weniger Schaden.",
			power = 3,
			type = "Shield",
			params = { pct = 0.47, duration = 3 },
		},
		passive = {
			id = "Reflect",
			type = "Reflect",
			description = "Stachelpanzer: wirft 15 % des erlittenen Schadens auf den Angreifer zurück.",
			params = { trigger = "any", pct = 0.15 },
		},
		fact = "Fantasie-Hybrid aus Desmatosuchus und Ankylosaurus, steht für: Rückschaden. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Trias", "Kreide" },
	},
	-- 95. Dimetrodon + Tyrannosaurus rex: Spezial lädt schneller
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2080, A 172, V 144, T 105, power 3,2, Bleed.duration 6.
	Dimetrorex = {
		rarity = "Secret",
		hp = 3250,
		attack = 243,
		defense = 203,
		speed = 111,
		special = {
			id = "SegelglutBiss",
			name = "Segelglut-Biss",
			description = "Ein Biss mit aufgeheiztem Segel, der Gegner brennt nach.",
			power = 4,
			type = "Bleed",
			params = { kind = "Burn", pctOfAttackPerSec = 0.06, duration = 7 },
		},
		passive = {
			id = "ChargeSpeed",
			type = "ChargeSpeed",
			description = "Seine Spezialfähigkeit lädt 25 % schneller.",
			params = { pct = 0.25 },
		},
		fact = "Fantasie-Hybrid aus Dimetrodon und Tyrannosaurus rex, steht für: Spezial lädt schneller. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Trias", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 97. Compsognathus + Tyrannosaurus rex: klein, schnell, weicht aus
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 1830, A 171, V 143, T 138, power 3,5.
	Compsorex = {
		rarity = "Secret",
		hp = 2860,
		attack = 242,
		defense = 202,
		speed = 144,
		special = {
			id = "Zwergensturm",
			name = "Zwergensturm",
			description = "Wuselt um den Gegner und beisst dreimal zu.",
			power = 4.3,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "Dodge",
			type = "Dodge",
			description = "Klein und flink: weicht 25 % aller normalen Angriffe aus.",
			params = { chance = 0.25 },
		},
		fact = "Fantasie-Hybrid aus Compsognathus und Tyrannosaurus rex, steht für: klein, schnell, weicht aus. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Jura", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 98. Microraptor + Spinosaurus: fliegender Spino
	-- 07.12.2026: Legendär → Mythisch (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 1990, A 171, V 140, T 120, power 3,5.
	Microspinus = {
		rarity = "Mythic",
		hp = 2740,
		attack = 220,
		defense = 180,
		speed = 123,
		special = {
			id = "Gleitbiss",
			name = "Gleitbiss",
			description = "Gleitet von oben heran und schnappt mit der langen Schnauze zu.",
			power = 3.9,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "Dodge",
			type = "Dodge",
			description = "Fliegt und weicht 20 % aller normalen Angriffe aus.",
			params = { chance = 0.2 },
		},
		fact = "Fantasie-Hybrid aus Microraptor und Spinosaurus, steht für: fliegender Spino. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Wasser", "Luft", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 99. Quetzalcoatlus + Mosasaurus: Bonus in Luft und Wasser
	-- 07.12.2026: Legendär → Mythisch (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2100, A 172, V 144, T 102, power 3,5.
	Quetzamosa = {
		rarity = "Mythic",
		hp = 2890,
		attack = 221,
		defense = 185,
		speed = 105,
		special = {
			id = "Sturzflut",
			name = "Sturzflut",
			description = "Stürzt aus der Luft ins Wasser und reisst den Gegner mit.",
			power = 3.9,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "ArenaBonus",
			type = "ArenaBonus",
			description = "In Luft- und Wasser-Arenen sind Angriff und Verteidigung um 15 % erhöht.",
			params = { arenas = { "Luft", "Wasser" }, stats = { attack = 0.15, defense = 0.15 } },
		},
		fact = "Fantasie-Hybrid aus Quetzalcoatlus und Mosasaurus, steht für: Bonus in Luft und Wasser. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Wasser", "Luft", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 100. Brachiosaurus + Tyrannosaurus rex: riesige HP und starker Biss
	-- 07.12.2026: Legendär → Secret (seltenerer Elternteil), HP/A/V × 1,165 (Hybrid-Faktor); vorher Legendär, HP 2170, A 139, V 88, T 93, power 3,5.
	Brachirex = {
		rarity = "Secret",
		hp = 3390,
		attack = 196,
		defense = 124,
		speed = 99,
		special = {
			id = "Turmbiss",
			name = "Turmbiss",
			description = "Beisst von hoch oben mit voller Kraft zu.",
			power = 4.3,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "HP +30 % und Angriff +25 %.",
			params = { stats = { hp = 0.3, attack = 0.25 } },
		},
		fact = "Fantasie-Hybrid aus Brachiosaurus und Tyrannosaurus rex, steht für: riesige HP und starker Biss. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Jura", "Kreide", "Riese" },
	},
	-- 51. Megalosaurus + Suchomimus: robuster Allrounder
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,76 gegen den stärkeren Elternteil.
	Megalosuchus = {
		rarity = "Epic",
		hp = 2190,
		attack = 151,
		defense = 143,
		speed = 110,
		special = {
			id = "Flussjagd",
			name = "Flussjagd",
			description = "Schnappt mit der Krokodilschnauze dreimal aus dem Wasser zu.",
			power = 3.2,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Robuster Allrounder: HP, Angriff und Verteidigung +10 %.",
			params = { stats = { hp = 0.1, attack = 0.1, defense = 0.1 } },
		},
		fact = "Fantasie-Hybrid aus Megalosaurus und Suchomimus, steht für: robuster Allrounder. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Wasser", "Jura", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 52. Daspletosaurus + Gorgosaurus: Chance auf Doppelbiss
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,6 gegen den stärkeren Elternteil.
	Daspletogorgo = {
		rarity = "Legendary",
		hp = 2600,
		attack = 187,
		defense = 151,
		speed = 116,
		special = {
			id = "Tyrannenstoss",
			name = "Tyrannenstoss",
			description = "Zwei Tyrannenkiefer schlagen mit voller Wucht zu.",
			power = 3.5,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "MultiHit",
			type = "MultiHit",
			description = "35 % Chance auf Doppelbiss: zwei Treffer mit je 75 % Schaden.",
			params = { scope = "normal", hits = 2, multEach = 0.75, chance = 0.35 },
		},
		fact = "Fantasie-Hybrid aus Daspletosaurus und Gorgosaurus, steht für: Chance auf Doppelbiss. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 53. Sinraptor + Monolophosaurus: senkt das gegnerische Tempo
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,77 gegen den stärkeren Elternteil.
	Sinolophus = {
		rarity = "Epic",
		hp = 2450,
		attack = 163,
		defense = 146,
		speed = 124,
		special = {
			id = "Kammramme",
			name = "Kammramme",
			description = "Ein Stoss mit dem Knochenkamm, der Gegner wird langsamer.",
			power = 2.8,
			type = "Slow",
			params = { pct = 0.325, duration = 4 },
		},
		passive = {
			id = "Slow",
			type = "Slow",
			description = "Solange er auf dem Feld steht, ist das Tempo des Gegners um 12 % gesenkt.",
			params = { trigger = "aura", pct = 0.12 },
		},
		fact = "Fantasie-Hybrid aus Sinraptor und Monolophosaurus, steht für: senkt das gegnerische Tempo. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Jura", "Fleischfresser" },
	},
	-- 54. Albertosaurus + Utahraptor: Bonus für jeden Fleischfresser im Team
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,74 gegen den stärkeren Elternteil.
	Albertoraptor = {
		rarity = "Legendary",
		hp = 2890,
		attack = 180,
		defense = 155,
		speed = 118,
		special = {
			id = "Sichelhetze",
			name = "Sichelhetze",
			description = "Jagt den Gegner und reisst mit der Sichelkralle tiefe Wunden.",
			power = 3.2,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 6 },
		},
		passive = {
			id = "TeamSynergy",
			type = "TeamSynergy",
			description = "Für jeden anderen Fleischfresser im Team: Angriff +6 % und Tempo +6 %.",
			params = { requireTags = { "Fleischfresser" }, perMember = { attack = 0.06, speed = 0.06 }, maxMembers = 2 },
		},
		fact = "Fantasie-Hybrid aus Albertosaurus und Utahraptor, steht für: Bonus für jeden Fleischfresser im Team. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 55. Corythosaurus + Parasaurolophus: Team-Angriff und -Verteidigung
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Selten umgerechnet, HP/A/V auf Faktor ×1,68 gegen den stärkeren Elternteil.
	Coryparasaur = {
		rarity = "Rare",
		hp = 2220,
		attack = 144,
		defense = 146,
		speed = 104,
		special = {
			id = "Chorgesang",
			name = "Chorgesang",
			description = "Ruft durch beide Hohlkämme und greift kurz deutlich stärker an.",
			power = 2.4,
			type = "Buff",
			params = { stat = "attack", pct = 0.26, duration = 6 },
		},
		passive = {
			id = "TeamBuff",
			type = "TeamBuff",
			description = "Sein Ruf beim Betreten des Feldes: Angriff und Verteidigung des ganzen Teams +8 %.",
			params = { stats = { attack = 0.08, defense = 0.08 } },
		},
		fact = "Fantasie-Hybrid aus Corythosaurus und Parasaurolophus, steht für: Team-Angriff und -Verteidigung. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Kreide" },
	},
	-- 56. Supersaurus + Camarasaurus: regeneriert HP im Kampf
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,68 gegen den stärkeren Elternteil.
	Supercamarus = {
		rarity = "Legendary",
		hp = 3610,
		attack = 166,
		defense = 176,
		speed = 93,
		special = {
			id = "Riesenruhe",
			name = "Riesenruhe",
			description = "Stampft auf, sammelt Kraft und heilt sich dabei.",
			power = 2.9,
			type = "Heal",
			params = { pctMaxHp = 0.16 },
		},
		passive = {
			id = "Regen",
			type = "Regen",
			description = "Heilt alle 3 Sekunden 2 % seiner max. HP.",
			params = { pctMaxHpPerTick = 0.02, interval = 3 },
		},
		fact = "Fantasie-Hybrid aus Supersaurus und Camarasaurus, steht für: regeneriert HP im Kampf. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Jura", "Riese" },
	},
	-- 57. Maiasaura + Edmontosaurus: heilt das Team bei einem K.O.
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Selten umgerechnet, HP/A/V auf Faktor ×1,73 gegen den stärkeren Elternteil.
	Maiamontus = {
		rarity = "Rare",
		hp = 2640,
		attack = 128,
		defense = 165,
		speed = 90,
		special = {
			id = "Nestwache",
			name = "Nestwache",
			description = "Stellt sich schützend vor das Nest und nimmt kurz weniger Schaden.",
			power = 2.4,
			type = "Shield",
			params = { pct = 0.41, duration = 3 },
		},
		passive = {
			id = "OnKOHeal",
			type = "OnKOHeal",
			description = "Schlägt er einen Gegner K.O., heilen er und sein ganzes Team 20 % ihrer max. HP.",
			params = { trigger = "enemyKO", pctMaxHp = 0.2 },
		},
		fact = "Fantasie-Hybrid aus Maiasaura und Edmontosaurus, steht für: heilt das Team bei einem K.O.. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Kreide", "Eiszeit", "Riese" },
	},
	-- 58. Huayangosaurus + Kentrosaurus: Rückschaden
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Selten umgerechnet, HP/A/V auf Faktor ×1,69 gegen den stärkeren Elternteil.
	Huayangokentrus = {
		rarity = "Rare",
		hp = 1980,
		attack = 158,
		defense = 139,
		speed = 102,
		special = {
			id = "Stachelreihe",
			name = "Stachelreihe",
			description = "Ein Schwung mit Stachelschwanz und Schulterdornen, der Gegner blutet.",
			power = 2.6,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 5 },
		},
		passive = {
			id = "Reflect",
			type = "Reflect",
			description = "Wirft 15 % des erlittenen Schadens auf den Angreifer zurück.",
			params = { trigger = "any", pct = 0.15 },
		},
		fact = "Fantasie-Hybrid aus Huayangosaurus und Kentrosaurus, steht für: Rückschaden. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Jura" },
	},
	-- 59. Mussaurus + Melanorosaurus: HP steigt alle 10 Sekunden
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Gewöhnlich umgerechnet, HP/A/V auf Faktor ×1,77 gegen den stärkeren Elternteil.
	Mussanorus = {
		rarity = "Common",
		hp = 1870,
		attack = 114,
		defense = 121,
		speed = 90,
		special = {
			id = "Herdenschild",
			name = "Herdenschild",
			description = "Drängt sich an die Herde und nimmt kurz weniger Schaden.",
			power = 1.8,
			type = "Shield",
			params = { pct = 0.35, duration = 3 },
		},
		passive = {
			id = "Regen",
			type = "Regen",
			description = "Alle 10 Sekunden heilt er 5 % seiner max. HP.",
			params = { pctMaxHpPerTick = 0.05, interval = 10 },
		},
		fact = "Fantasie-Hybrid aus Mussaurus und Melanorosaurus, steht für: HP steigt alle 10 Sekunden. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Trias" },
	},
	-- 60. Rhamphorhynchus + Utahraptor: hohe Ausweichchance
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,75 gegen den stärkeren Elternteil.
	Rhamphoraptor = {
		rarity = "Legendary",
		hp = 2830,
		attack = 179,
		defense = 154,
		speed = 118,
		special = {
			id = "Gleitkrallen",
			name = "Gleitkrallen",
			description = "Gleitet heran und schlägt dreimal mit Krallen und Schnabel zu.",
			power = 3.5,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "Dodge",
			type = "Dodge",
			description = "Gleitet und weicht 25 % aller normalen Angriffe aus.",
			params = { chance = 0.25 },
		},
		fact = "Fantasie-Hybrid aus Rhamphorhynchus und Utahraptor, steht für: hohe Ausweichchance. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Luft", "Jura", "Kreide", "Fleischfresser" },
	},
	-- 61. Basilosaurus + Megalodon: Meeres-Titan, heilt sich in Wasser-Arenen
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Secret umgerechnet, HP/A/V auf Faktor ×1,77 gegen den stärkeren Elternteil.
	Basilodon = {
		rarity = "Secret",
		hp = 3610,
		attack = 230,
		defense = 183,
		speed = 124,
		special = {
			id = "Abgrundrachen",
			name = "Abgrundrachen",
			description = "Schiesst aus der Tiefe und schnappt mit Haizähnen und Walkiefer zu.",
			power = 4.3,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "Regen",
			type = "Regen",
			description = "In Wasser-Arenen heilt er jede Sekunde 2 % seiner max. HP.",
			params = { arenas = { "Wasser" }, pctMaxHpPerTick = 0.02, interval = 1 },
		},
		fact = "Fantasie-Hybrid aus Basilosaurus und Megalodon, steht für: Meeres-Titan, heilt sich in Wasser-Arenen. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Wasser", "Eiszeit", "Fleischfresser", "Riese" },
	},
	-- 62. Brontosaurus + Mammoth: Stosszahn-Riese mit riesigen HP
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Mythisch umgerechnet, HP/A/V auf Faktor ×1,78 gegen den stärkeren Elternteil.
	Brontomammoth = {
		rarity = "Mythic",
		hp = 4110,
		attack = 169,
		defense = 192,
		speed = 95,
		special = {
			id = "StosszahnBeben",
			name = "Stosszahn-Beben",
			description = "Stampft mit Riesenbeinen und schlägt mit den Stosszähnen zu, der Gegner ist kurz betäubt.",
			power = 3.4,
			type = "Stun",
			params = { duration = 1.5 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Riesige HP: +20 %.",
			params = { stats = { hp = 0.2 } },
		},
		fact = "Fantasie-Hybrid aus Brontosaurus und Mammoth, steht für: Stosszahn-Riese mit riesigen HP. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Jura", "Eiszeit", "Riese" },
	},
	-- 63. Carcharodontosaurus + Sabertooth: Säbelbiss, mehr Schaden bei normalen Angriffen
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Mythisch umgerechnet, HP/A/V auf Faktor ×1,68 gegen den stärkeren Elternteil.
	Carcharosaber = {
		rarity = "Mythic",
		hp = 3120,
		attack = 217,
		defense = 179,
		speed = 104,
		special = {
			id = "Saebelhauer",
			name = "Säbelhauer",
			description = "Die Säbelzähne dringen tief durch jede Abwehr.",
			power = 3.6,
			type = "ArmorPierce",
			params = { pct = 0.6 },
		},
		passive = {
			id = "DamageBonus",
			type = "DamageBonus",
			description = "Säbelbiss: normale Angriffe machen 25 % mehr Schaden.",
			params = { scope = "normal", pct = 0.25 },
		},
		fact = "Fantasie-Hybrid aus Carcharodontosaurus und Sabertooth, steht für: Säbelbiss, mehr Schaden bei normalen Angriffen. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Kreide", "Eiszeit", "Fleischfresser", "Riese" },
	},
	-- 64. Allosaurus + Direwolf: Rudeljäger, greift immer zuerst an
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Mythisch umgerechnet, HP/A/V auf Faktor ×1,66 gegen den stärkeren Elternteil.
	Allowolf = {
		rarity = "Mythic",
		hp = 3440,
		attack = 183,
		defense = 175,
		speed = 128,
		special = {
			id = "Rudelhatz",
			name = "Rudelhatz",
			description = "Hetzt wie ein Wolfsrudel heran und beisst dreimal zu.",
			power = 3.9,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "FirstHitBonus",
			type = "FirstHitBonus",
			description = "Greift nach dem Betreten des Feldes immer zuerst an, der erste Treffer macht 25 % mehr Schaden.",
			params = { mult = 1.25, alwaysFirst = true },
		},
		fact = "Fantasie-Hybrid aus Allosaurus und Direwolf, steht für: Rudeljäger, greift immer zuerst an. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Jura", "Eiszeit", "Fleischfresser", "Riese" },
	},
	-- 65. Elasmosaurus + Titanoboa: Würgegriff aus dem Wasser, verlangsamt
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Mythisch umgerechnet, HP/A/V auf Faktor ×1,75 gegen den stärkeren Elternteil.
	Elasmoboa = {
		rarity = "Mythic",
		hp = 3430,
		attack = 196,
		defense = 188,
		speed = 113,
		special = {
			id = "Wuergewelle",
			name = "Würgewelle",
			description = "Schlingt den langen Körper um den Gegner, der stark verlangsamt wird.",
			power = 3.5,
			type = "Slow",
			params = { pct = 0.375, duration = 4 },
		},
		passive = {
			id = "Slow",
			type = "Slow",
			description = "Jeder normale Angriff verlangsamt den Gegner 2 Sekunden um 10 %.",
			params = { trigger = "onHit", chance = 1, pct = 0.1, duration = 2 },
		},
		fact = "Fantasie-Hybrid aus Elasmosaurus und Titanoboa, steht für: Würgegriff aus dem Wasser, verlangsamt. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fisch",
		tags = { "Land", "Wasser", "Eiszeit", "Fleischfresser", "Riese" },
	},
	-- 66. Beelzebufo + Megalania: Giftbiss, Blutung über Zeit
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,61 gegen den stärkeren Elternteil.
	Beelzelania = {
		rarity = "Epic",
		hp = 2210,
		attack = 182,
		defense = 145,
		speed = 100,
		special = {
			id = "Giftsprung",
			name = "Giftsprung",
			description = "Springt den Gegner an, Froschgift und Waranbiss wirken lange nach.",
			power = 2.9,
			type = "Bleed",
			params = { kind = "Poison", pctOfAttackPerSec = 0.06, duration = 5.5 },
		},
		passive = {
			id = "Bleed",
			type = "Bleed",
			description = "35 % Chance, dass ein normaler Angriff den Gegner vergiftet.",
			params = { trigger = "onHit", chance = 0.35, kind = "Poison", pctOfAttackPerSec = 0.05, duration = 3 },
		},
		fact = "Fantasie-Hybrid aus Beelzebufo und Megalania, steht für: Giftbiss, Blutung über Zeit. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Kreide", "Eiszeit", "Fleischfresser" },
	},
	-- 67. Dimorphodon + Argentavis: Sturzflug, erster Treffer doppelt
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,65 gegen den stärkeren Elternteil.
	Dimorphavis = {
		rarity = "Legendary",
		hp = 2770,
		attack = 170,
		defense = 142,
		speed = 140,
		special = {
			id = "Greifensturz",
			name = "Greifensturz",
			description = "Stürzt mit angelegten Flügeln herab und schlägt mit dem Schnabel zu.",
			power = 3.5,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "FirstHitBonus",
			type = "FirstHitBonus",
			description = "Sein erster normaler Angriff nach dem Betreten des Feldes macht doppelten Schaden.",
			params = { mult = 2 },
		},
		fact = "Fantasie-Hybrid aus Dimorphodon und Argentavis, steht für: Sturzflug, erster Treffer doppelt. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Luft", "Trias", "Eiszeit", "Fleischfresser", "Riese" },
	},
	-- 68. Nothosaurus + Kairuku: schnellster Schwimmer, Bonus in Wasser-Arenen
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,6 gegen den stärkeren Elternteil.
	Nothoruku = {
		rarity = "Legendary",
		hp = 2770,
		attack = 168,
		defense = 152,
		speed = 125,
		special = {
			id = "Eistorpedo",
			name = "Eistorpedo",
			description = "Schiesst wie ein Torpedo durchs Wasser und schnappt zweimal zu.",
			power = 3.5,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "ArenaBonus",
			type = "ArenaBonus",
			description = "In Wasser-Arenen: Tempo +25 % und Angriff +10 %.",
			params = { arenas = { "Wasser" }, stats = { speed = 0.25, attack = 0.1 } },
		},
		fact = "Fantasie-Hybrid aus Nothosaurus und Kairuku, steht für: schnellster Schwimmer, Bonus in Wasser-Arenen. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fisch",
		tags = { "Land", "Wasser", "Trias", "Eiszeit", "Fleischfresser" },
	},
	-- 69. Psittacosaurus + Dodo: zäher Schnabel, Krits gegen ihn schwächer
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Gewöhnlich umgerechnet, HP/A/V auf Faktor ×1,8 gegen den stärkeren Elternteil.
	Psittadodo = {
		rarity = "Common",
		hp = 1720,
		attack = 123,
		defense = 110,
		speed = 114,
		special = {
			id = "Kropfpause",
			name = "Kropfpause",
			description = "Pickt ein paar Steine auf, frisst und heilt sich.",
			power = 1.7,
			type = "Heal",
			params = { pctMaxHp = 0.1 },
		},
		passive = {
			id = "Resist",
			type = "Resist",
			description = "Zäher Schnabel: kritische Treffer gegen ihn machen nur halb so viel Extraschaden.",
			params = { kinds = { "Crit" }, pct = 0.5 },
		},
		fact = "Fantasie-Hybrid aus Psittacosaurus und Dodo, steht für: zäher Schnabel, Krits gegen ihn schwächer. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Kreide", "Eiszeit" },
	},
	-- 70. Eoraptor + Procoptodon: Sprungtritte, sehr schnell
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Gewöhnlich umgerechnet, HP/A/V auf Faktor ×1,77 gegen den stärkeren Elternteil.
	Eocoptodon = {
		rarity = "Common",
		hp = 1470,
		attack = 118,
		defense = 95,
		speed = 124,
		special = {
			id = "Doppeltritt",
			name = "Doppeltritt",
			description = "Springt hoch und tritt zweimal mit den Hinterbeinen zu.",
			power = 2.3,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Tempo +20 %.",
			params = { stats = { speed = 0.2 } },
		},
		fact = "Fantasie-Hybrid aus Eoraptor und Procoptodon, steht für: Sprungtritte, sehr schnell. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Trias", "Eiszeit" },
	},
	-- 71. Stygimoloch + Gigantopithecus: Brustklopfen und Kopfstoss betäuben
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,74 gegen den stärkeren Elternteil.
	Stygipithecus = {
		rarity = "Legendary",
		hp = 2650,
		attack = 192,
		defense = 170,
		speed = 110,
		special = {
			id = "Brustklopfen",
			name = "Brustklopfen",
			description = "Trommelt auf die Brust und rammt mit dem Stachelschädel, der Gegner ist kurz betäubt.",
			power = 3,
			type = "Stun",
			params = { duration = 1.4 },
		},
		passive = {
			id = "Stun",
			type = "Stun",
			description = "20 % Chance, dass ein normaler Angriff den Gegner 0,8 Sekunden betäubt.",
			params = { trigger = "onHit", chance = 0.2, duration = 0.8 },
		},
		fact = "Fantasie-Hybrid aus Stygimoloch und Gigantopithecus, steht für: Brustklopfen und Kopfstoss betäuben. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Kreide", "Eiszeit" },
	},
	-- 72. Apatosaurus + Megatherium: Riesenkrallen und Langhals, viel HP
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,76 gegen den stärkeren Elternteil.
	Apatotherium = {
		rarity = "Legendary",
		hp = 3570,
		attack = 149,
		defense = 164,
		speed = 89,
		special = {
			id = "Krallenhals",
			name = "Krallenhals",
			description = "Richtet sich auf und schlägt mit Hals und Riesenkrallen zu.",
			power = 3.5,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "HP +15 % und Verteidigung +10 %.",
			params = { stats = { hp = 0.15, defense = 0.1 } },
		},
		fact = "Fantasie-Hybrid aus Apatosaurus und Megatherium, steht für: Riesenkrallen und Langhals, viel HP. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Jura", "Eiszeit", "Riese" },
	},
	-- 73. Ouranosaurus + Chalicotherium: Rückensegel und Hakenklauen, mehr Tempo
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Selten umgerechnet, HP/A/V auf Faktor ×1,76 gegen den stärkeren Elternteil.
	Ouranotherium = {
		rarity = "Rare",
		hp = 2190,
		attack = 131,
		defense = 125,
		speed = 112,
		special = {
			id = "Segelsonne",
			name = "Segelsonne",
			description = "Wärmt das Rückensegel in der Sonne und wird kurz schneller.",
			power = 2.4,
			type = "Buff",
			params = { stat = "speed", pct = 0.26, duration = 6 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Tempo +15 % und Angriff +10 %.",
			params = { stats = { speed = 0.15, attack = 0.1 } },
		},
		fact = "Fantasie-Hybrid aus Ouranosaurus und Chalicotherium, steht für: Rückensegel und Hakenklauen, mehr Tempo. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Kreide", "Eiszeit" },
	},
	-- 74. Woolly Rhino + Pachyrhinosaurus: kältefest, Hornstoss betäubt
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,64 gegen den stärkeren Elternteil.
	Woollyrhinosaurus = {
		rarity = "Epic",
		hp = 2780,
		attack = 144,
		defense = 186,
		speed = 92,
		special = {
			id = "Frosthorn",
			name = "Frosthorn",
			description = "Ein Stoss mit Fellhorn und Nasenpolster, der Gegner ist kurz betäubt.",
			power = 2.7,
			type = "Stun",
			params = { duration = 1.3 },
		},
		passive = {
			id = "Resist",
			type = "Resist",
			description = "Kältefest: Kann nicht verlangsamt werden.",
			params = { kinds = { "Slow" }, pct = 1 },
		},
		fact = "Fantasie-Hybrid aus Woolly Rhino und Pachyrhinosaurus, steht für: kältefest, Hornstoss betäubt. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Eiszeit" },
	},
	-- 75. Kosmoceratops + Megaloceros: Prunkkragen mit Geweih, Spezial lädt schneller
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,71 gegen den stärkeren Elternteil.
	Kosmoceros = {
		rarity = "Epic",
		hp = 2420,
		attack = 162,
		defense = 156,
		speed = 109,
		special = {
			id = "Geweihkrone",
			name = "Geweihkrone",
			description = "Stösst mit Geweih und Prunkkragen durch die Abwehr.",
			power = 2.9,
			type = "ArmorPierce",
			params = { pct = 0.5 },
		},
		passive = {
			id = "ChargeSpeed",
			type = "ChargeSpeed",
			description = "Seine Spezialfähigkeit lädt 25 % schneller.",
			params = { pct = 0.25 },
		},
		fact = "Fantasie-Hybrid aus Kosmoceratops und Megaloceros, steht für: Prunkkragen mit Geweih, Spezial lädt schneller. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Kreide", "Eiszeit" },
	},
	-- 76. Mapusaurus + Andrewsarchus: Riesenkiefer, Biss senkt Verteidigung
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,69 gegen den stärkeren Elternteil.
	Mapusarchus = {
		rarity = "Epic",
		hp = 2410,
		attack = 169,
		defense = 149,
		speed = 103,
		special = {
			id = "Kieferbruch",
			name = "Kieferbruch",
			description = "Ein Riesenbiss, der die Verteidigung des Gegners schwächt.",
			power = 2.8,
			type = "Weaken",
			params = { stat = "defense", pct = 0.275, duration = 5 },
		},
		passive = {
			id = "Weaken",
			type = "Weaken",
			description = "Solange er auf dem Feld steht, ist die Verteidigung des Gegners um 12 % gesenkt.",
			params = { trigger = "aura", stat = "defense", pct = 0.12 },
		},
		fact = "Fantasie-Hybrid aus Mapusaurus und Andrewsarchus, steht für: Riesenkiefer, Biss senkt Verteidigung. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Eiszeit", "Riese" },
	},
	-- 77. Thylacoleo + Coelophysis: schnelle Mehrfachtreffer mit Krallen
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,6 gegen den stärkeren Elternteil.
	Thylacophysis = {
		rarity = "Epic",
		hp = 2270,
		attack = 166,
		defense = 136,
		speed = 117,
		special = {
			id = "Krallenwirbel",
			name = "Krallenwirbel",
			description = "Wirbelt um den Gegner und trifft viermal mit Krallen und Kiefer.",
			power = 3.2,
			type = "MultiHit",
			params = { hits = 4 },
		},
		passive = {
			id = "MultiHit",
			type = "MultiHit",
			description = "Jeder normale Angriff trifft zweimal mit je 60 % Schaden.",
			params = { scope = "normal", hits = 2, multEach = 0.6, chance = 1 },
		},
		fact = "Fantasie-Hybrid aus Thylacoleo und Coelophysis, steht für: schnelle Mehrfachtreffer mit Krallen. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Trias", "Eiszeit", "Fleischfresser" },
	},
	-- 78. Pachyrhinosaurus + Daeodon: stärker, wenn er angegriffen wird
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Selten umgerechnet, HP/A/V auf Faktor ×1,77 gegen den stärkeren Elternteil.
	Pachyrhinodon = {
		rarity = "Rare",
		hp = 2590,
		attack = 136,
		defense = 159,
		speed = 95,
		special = {
			id = "Wuehlstoss",
			name = "Wühlstoss",
			description = "Wühlt sich in Rage und greift kurz deutlich stärker an.",
			power = 2.4,
			type = "Buff",
			params = { stat = "attack", pct = 0.26, duration = 6 },
		},
		passive = {
			id = "Stacking",
			type = "Stacking",
			description = "Jeder erlittene Treffer erhöht seinen Angriff um 3 % (bis zu 10-mal).",
			params = { trigger = "onHitTaken", stats = { attack = 0.03 }, maxStacks = 10 },
		},
		fact = "Fantasie-Hybrid aus Pachyrhinosaurus und Daeodon, steht für: stärker, wenn er angegriffen wird. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Eiszeit" },
	},
	-- 79. Acrocanthosaurus + Dire Bear: Bärenkraft, wird bei wenig HP stärker
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,7 gegen den stärkeren Elternteil.
	Acrobear = {
		rarity = "Legendary",
		hp = 2780,
		attack = 185,
		defense = 170,
		speed = 106,
		special = {
			id = "Baerenumarmung",
			name = "Bärenumarmung",
			description = "Packt den Gegner mit den Pranken und beisst zu, der Gegner ist kurz betäubt.",
			power = 3,
			type = "Stun",
			params = { duration = 1.4 },
		},
		passive = {
			id = "LowHpRage",
			type = "LowHpRage",
			description = "Unter 35 % HP: Angriff +30 % und Tempo +10 %.",
			params = { hpThreshold = 0.35, stats = { attack = 0.3, speed = 0.1 } },
		},
		fact = "Fantasie-Hybrid aus Acrocanthosaurus und Dire Bear, steht für: Bärenkraft, wird bei wenig HP stärker. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Eiszeit", "Riese" },
	},
	-- 80. Euoplocephalus + Doedicurus: Keulenschwanz, sehr hohe Verteidigung
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Selten umgerechnet, HP/A/V auf Faktor ×1,59 gegen den stärkeren Elternteil.
	Euoplocurus = {
		rarity = "Rare",
		hp = 2220,
		attack = 129,
		defense = 153,
		speed = 90,
		special = {
			id = "Panzerkugel",
			name = "Panzerkugel",
			description = "Zieht sich unter den Kuppelpanzer zurück und nimmt kurz weniger Schaden.",
			power = 2.4,
			type = "Shield",
			params = { pct = 0.41, duration = 3 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Verteidigung +25 %.",
			params = { stats = { defense = 0.25 } },
		},
		fact = "Fantasie-Hybrid aus Euoplocephalus und Doedicurus, steht für: Keulenschwanz, sehr hohe Verteidigung. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Kreide", "Eiszeit" },
	},
	-- 81. Nodosaurus + Castoroides: Biber-Panzer, Blocken wirkt stärker
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Gewöhnlich umgerechnet, HP/A/V auf Faktor ×1,62 gegen den stärkeren Elternteil.
	Nodocastor = {
		rarity = "Common",
		hp = 1840,
		attack = 105,
		defense = 139,
		speed = 83,
		special = {
			id = "Biberdamm",
			name = "Biberdamm",
			description = "Baut sich aus dem Panzer einen Damm und nimmt kurz weniger Schaden.",
			power = 1.8,
			type = "Shield",
			params = { pct = 0.35, duration = 3 },
		},
		passive = {
			id = "BlockBonus",
			type = "BlockBonus",
			description = "Blocken hält 70 % statt 50 % des Schadens ab.",
			params = { blockReduction = 0.7 },
		},
		fact = "Fantasie-Hybrid aus Nodosaurus und Castoroides, steht für: Biber-Panzer, Blocken wirkt stärker. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Wasser", "Kreide", "Eiszeit" },
	},
	-- 82. Torosaurus + Gigantspinosaurus: Riesenkragen und Schulterstacheln, Rückschaden
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Selten umgerechnet, HP/A/V auf Faktor ×1,62 gegen den stärkeren Elternteil.
	Torospinus = {
		rarity = "Rare",
		hp = 2410,
		attack = 129,
		defense = 162,
		speed = 92,
		special = {
			id = "Dornenkragen",
			name = "Dornenkragen",
			description = "Rammt mit Riesenkragen und Schulterstacheln, der Gegner blutet.",
			power = 2.6,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 5 },
		},
		passive = {
			id = "Reflect",
			type = "Reflect",
			description = "Wirft 20 % des Schadens aus normalen Angriffen auf den Angreifer zurück.",
			params = { trigger = "normal", pct = 0.2 },
		},
		fact = "Fantasie-Hybrid aus Torosaurus und Gigantspinosaurus, steht für: Riesenkragen und Schulterstacheln, Rückschaden. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Jura", "Kreide", "Riese" },
	},
	-- 83. Scelidosaurus + Liliensternus: Schuppenpanzer, Verteidigung steigt im Kampf
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,63 gegen den stärkeren Elternteil.
	Scelidostern = {
		rarity = "Legendary",
		hp = 3200,
		attack = 166,
		defense = 185,
		speed = 104,
		special = {
			id = "Schuppenwall",
			name = "Schuppenwall",
			description = "Stellt die Schuppenplatten auf und nimmt kurz weniger Schaden.",
			power = 3,
			type = "Shield",
			params = { pct = 0.47, duration = 3 },
		},
		passive = {
			id = "Stacking",
			type = "Stacking",
			description = "Alle 5 Sekunden steigt seine Verteidigung um 4 % (bis zu 10-mal).",
			params = { trigger = "time", interval = 5, stats = { defense = 0.04 }, maxStacks = 10 },
		},
		fact = "Fantasie-Hybrid aus Scelidosaurus und Liliensternus, steht für: Schuppenpanzer, Verteidigung steigt im Kampf. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Trias" },
	},
	-- 84. Ceratosaurus + Cryolophosaurus: Hornkamm, ignoriert einen Teil der Verteidigung
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,65 gegen den stärkeren Elternteil.
	Ceratolophus = {
		rarity = "Legendary",
		hp = 2890,
		attack = 171,
		defense = 171,
		speed = 112,
		special = {
			id = "HornkammStoss",
			name = "Hornkamm-Stoss",
			description = "Stösst mit Nasenhorn und Eiskamm genau in die Lücke der Abwehr.",
			power = 3.2,
			type = "ArmorPierce",
			params = { pct = 0.55 },
		},
		passive = {
			id = "ArmorPierce",
			type = "ArmorPierce",
			description = "Normale Angriffe ignorieren 30 % der gegnerischen Verteidigung.",
			params = { scope = "normal", pct = 0.3 },
		},
		fact = "Fantasie-Hybrid aus Ceratosaurus und Cryolophosaurus, steht für: Hornkamm, ignoriert einen Teil der Verteidigung. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Jura", "Eiszeit", "Fleischfresser" },
	},
	-- 85. Yangchuanosaurus + Guanlong: Kombo-Muster leichter zu treffen
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,66 gegen den stärkeren Elternteil.
	Yanglong = {
		rarity = "Epic",
		hp = 2310,
		attack = 161,
		defense = 137,
		speed = 115,
		special = {
			id = "Kammhatz",
			name = "Kammhatz",
			description = "Hetzt mit leuchtendem Kamm heran und beisst dreimal zu.",
			power = 3.2,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "ComboAssist",
			type = "ComboAssist",
			description = "Die Kombo-Kreise sind 30 % leichter zu treffen.",
			params = { windowPct = 0.3 },
		},
		fact = "Fantasie-Hybrid aus Yangchuanosaurus und Guanlong, steht für: Kombo-Muster leichter zu treffen. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Jura", "Fleischfresser" },
	},
	-- 86. Majungasaurus + Beelzebufo: Giftschleim senkt gegnerischen Angriff
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,81 gegen den stärkeren Elternteil.
	Majungabufo = {
		rarity = "Epic",
		hp = 2570,
		attack = 174,
		defense = 151,
		speed = 103,
		special = {
			id = "Giftschleim",
			name = "Giftschleim",
			description = "Spuckt zähen Giftschleim, der Angriff des Gegners sinkt.",
			power = 2.8,
			type = "Weaken",
			params = { stat = "attack", pct = 0.275, duration = 5 },
		},
		passive = {
			id = "Weaken",
			type = "Weaken",
			description = "Solange er auf dem Feld steht, ist der Angriff des Gegners um 12 % gesenkt.",
			params = { trigger = "aura", stat = "attack", pct = 0.12 },
		},
		fact = "Fantasie-Hybrid aus Majungasaurus und Beelzebufo, steht für: Giftschleim senkt gegnerischen Angriff. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Kreide", "Fleischfresser" },
	},
	-- 87. Argentinosaurus + Paraceratherium: riesige HP, sehr langsam
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,65 gegen den stärkeren Elternteil.
	Argentitherium = {
		rarity = "Legendary",
		hp = 3340,
		attack = 151,
		defense = 160,
		speed = 92,
		special = {
			id = "Titanenschritt",
			name = "Titanenschritt",
			description = "Ein Schritt, der die Erde beben lässt, der Gegner ist kurz betäubt.",
			power = 3,
			type = "Stun",
			params = { duration = 1.4 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "HP +30 %, dafür Tempo -10 %.",
			params = { stats = { hp = 0.3, speed = -0.1 } },
		},
		fact = "Fantasie-Hybrid aus Argentinosaurus und Paraceratherium, steht für: riesige HP, sehr langsam. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Kreide", "Eiszeit", "Riese" },
	},
	-- 88. Barosaurus + Titanoboa: Würgehals stiehlt Spezial-Energie
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Mythisch umgerechnet, HP/A/V auf Faktor ×1,77 gegen den stärkeren Elternteil.
	Baroboa = {
		rarity = "Mythic",
		hp = 3720,
		attack = 189,
		defense = 192,
		speed = 106,
		special = {
			id = "Wuergehals",
			name = "Würgehals",
			description = "Schlingt den Hals um den Gegner und raubt ihm Spezial-Energie.",
			power = 3.5,
			type = "EnergySteal",
			params = { pct = 0.45 },
		},
		passive = {
			id = "EnergySteal",
			type = "EnergySteal",
			description = "Jeder normale Angriff stiehlt 8 % der gegnerischen Spezial-Ladung.",
			params = { trigger = "onHit", pct = 0.08 },
		},
		fact = "Fantasie-Hybrid aus Barosaurus und Titanoboa, steht für: Würgehals stiehlt Spezial-Energie. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Wasser", "Jura", "Eiszeit", "Riese" },
	},
	-- 89. Torvosaurus + Thylacoleo: Pranke betäubt manchmal
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,63 gegen den stärkeren Elternteil.
	Torvoleo = {
		rarity = "Legendary",
		hp = 2600,
		attack = 203,
		defense = 161,
		speed = 101,
		special = {
			id = "Loewenpranke",
			name = "Löwenpranke",
			description = "Schlägt mit der Daumenpranke zu und beisst nach, der Gegner ist kurz betäubt.",
			power = 3,
			type = "Stun",
			params = { duration = 1.4 },
		},
		passive = {
			id = "Stun",
			type = "Stun",
			description = "20 % Chance, dass ein normaler Angriff den Gegner 0,8 Sekunden betäubt.",
			params = { trigger = "onHit", chance = 0.2, duration = 0.8 },
		},
		fact = "Fantasie-Hybrid aus Torvosaurus und Thylacoleo, steht für: Pranke betäubt manchmal. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Jura", "Eiszeit", "Fleischfresser", "Riese" },
	},
	-- 90. Tarbosaurus + Megaloceros: Geweih-Tyrann, erster Treffer doppelt
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,67 gegen den stärkeren Elternteil.
	Tarboceros = {
		rarity = "Legendary",
		hp = 2830,
		attack = 184,
		defense = 162,
		speed = 105,
		special = {
			id = "Geweihbiss",
			name = "Geweihbiss",
			description = "Senkt das Riesengeweih, rammt und beisst mit dem Tyrannenkiefer zu.",
			power = 3.5,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "FirstHitBonus",
			type = "FirstHitBonus",
			description = "Sein erster normaler Angriff nach dem Betreten des Feldes macht doppelten Schaden.",
			params = { mult = 2 },
		},
		fact = "Fantasie-Hybrid aus Tarbosaurus und Megaloceros, steht für: Geweih-Tyrann, erster Treffer doppelt. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Eiszeit", "Riese" },
	},
	-- 91. Herrerasaurus + Megalania: stark gegen Trias-Dinos
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,64 gegen den stärkeren Elternteil.
	Herreralania = {
		rarity = "Legendary",
		hp = 2560,
		attack = 197,
		defense = 159,
		speed = 102,
		special = {
			id = "Urwaranbiss",
			name = "Urwaranbiss",
			description = "Ein giftiger Waranbiss, der den Gegner nach und nach schwächt.",
			power = 3.2,
			type = "Bleed",
			params = { kind = "Poison", pctOfAttackPerSec = 0.06, duration = 6 },
		},
		passive = {
			id = "TypeBonus",
			type = "TypeBonus",
			description = "Macht 30 % mehr Schaden gegen Trias-Dinos.",
			params = { vsTags = { "Trias" }, damagePct = 0.3 },
		},
		fact = "Fantasie-Hybrid aus Herrerasaurus und Megalania, steht für: stark gegen Trias-Dinos. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Trias", "Eiszeit", "Fleischfresser" },
	},
	-- 92. Eudimorphodon + Staurikosaurus: schnell, höhere Krit-Chance
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Selten umgerechnet, HP/A/V auf Faktor ×1,78 gegen den stärkeren Elternteil.
	Eudistaurus = {
		rarity = "Rare",
		hp = 2150,
		attack = 148,
		defense = 122,
		speed = 130,
		special = {
			id = "Flatterbiss",
			name = "Flatterbiss",
			description = "Flattert hoch und schnappt zweimal mit dem Zackengebiss zu.",
			power = 2.9,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "Crit",
			type = "Crit",
			description = "Kritische Treffer sind um 20 Prozentpunkte wahrscheinlicher.",
			params = { chanceBonus = 0.2 },
		},
		fact = "Fantasie-Hybrid aus Eudimorphodon und Staurikosaurus, steht für: schnell, höhere Krit-Chance. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Luft", "Trias", "Fleischfresser" },
	},
	-- 93. Sabertooth + Megalodon: Zähne von Hai und Säbelkatze, Bisse bluten
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Secret umgerechnet, HP/A/V auf Faktor ×1,79 gegen den stärkeren Elternteil.
	Saberdon = {
		rarity = "Secret",
		hp = 3420,
		attack = 253,
		defense = 197,
		speed = 108,
		special = {
			id = "Saebelhai",
			name = "Säbelhai",
			description = "Hai-Kiefer und Säbelzähne beissen zugleich, der Gegner blutet lange.",
			power = 4,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 7 },
		},
		passive = {
			id = "Bleed",
			type = "Bleed",
			description = "35 % Chance, dass ein normaler Angriff den Gegner bluten lässt.",
			params = { trigger = "onHit", chance = 0.35, kind = "Bleed", pctOfAttackPerSec = 0.05, duration = 3 },
		},
		fact = "Fantasie-Hybrid aus Sabertooth und Megalodon, steht für: Zähne von Hai und Säbelkatze, Bisse bluten. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Wasser", "Eiszeit", "Fleischfresser", "Riese" },
	},
	-- 94. Allosaurus + Kentrosaurus: Schulterstacheln, Rückschaden bei Bissen
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Mythisch umgerechnet, HP/A/V auf Faktor ×1,65 gegen den stärkeren Elternteil.
	Allokentrus = {
		rarity = "Mythic",
		hp = 3220,
		attack = 205,
		defense = 182,
		speed = 111,
		special = {
			id = "Dornenbiss",
			name = "Dornenbiss",
			description = "Ein Biss mit Stachelschwanz-Nachschlag, der Gegner blutet.",
			power = 3.6,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 6.5 },
		},
		passive = {
			id = "Reflect",
			type = "Reflect",
			description = "Wirft 20 % des Schadens aus normalen Angriffen auf den Angreifer zurück.",
			params = { trigger = "normal", pct = 0.2 },
		},
		fact = "Fantasie-Hybrid aus Allosaurus und Kentrosaurus, steht für: Schulterstacheln, Rückschaden bei Bissen. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Jura", "Riese" },
	},
	-- 95. Procoptodon + Gigantopithecus: Box-Kombo, oft zwei Treffer pro Angriff
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,62 gegen den stärkeren Elternteil.
	Procopithecus = {
		rarity = "Legendary",
		hp = 2650,
		attack = 171,
		defense = 154,
		speed = 126,
		special = {
			id = "BoxKombo",
			name = "Box-Kombo",
			description = "Boxt mit beiden Fäusten und tritt nach: drei Treffer.",
			power = 3.5,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "MultiHit",
			type = "MultiHit",
			description = "35 % Chance auf Doppelschlag: zwei Treffer mit je 75 % Schaden.",
			params = { scope = "normal", hits = 2, multEach = 0.75, chance = 0.35 },
		},
		fact = "Fantasie-Hybrid aus Procoptodon und Gigantopithecus, steht für: Box-Kombo, oft zwei Treffer pro Angriff. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Eiszeit" },
	},
	-- 96. Doedicurus + Megatherium: Panzer-Faultier, Verteidigung steigt bei Treffern
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,68 gegen den stärkeren Elternteil.
	Doeditherium = {
		rarity = "Legendary",
		hp = 3620,
		attack = 159,
		defense = 182,
		speed = 94,
		special = {
			id = "Panzerruecken",
			name = "Panzerrücken",
			description = "Dreht den Rückenpanzer zum Gegner und nimmt kurz weniger Schaden.",
			power = 3,
			type = "Shield",
			params = { pct = 0.47, duration = 3 },
		},
		passive = {
			id = "Stacking",
			type = "Stacking",
			description = "Jeder erlittene Treffer erhöht seine Verteidigung um 4 % (bis zu 10-mal).",
			params = { trigger = "onHitTaken", stats = { defense = 0.04 }, maxStacks = 10 },
		},
		fact = "Fantasie-Hybrid aus Doedicurus und Megatherium, steht für: Panzer-Faultier, Verteidigung steigt bei Treffern. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Pflanzen",
		tags = { "Land", "Eiszeit", "Riese" },
	},
	-- 97. Elasmosaurus + Rhamphorhynchus: Fernangriff aus der Luft
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,65 gegen den stärkeren Elternteil.
	Elasmorhynchus = {
		rarity = "Epic",
		hp = 2540,
		attack = 156,
		defense = 144,
		speed = 120,
		special = {
			id = "Fischspeer",
			name = "Fischspeer",
			description = "Stösst mit dem langen Hals von oben herab durch die Abwehr.",
			power = 2.9,
			type = "ArmorPierce",
			params = { pct = 0.5 },
		},
		passive = {
			id = "Ranged",
			type = "Ranged",
			description = "Fernangriff: greift beim Betreten des Feldes sofort an, seine Angriffe lösen keinen Rückschaden aus.",
			params = { openingHitMult = 1, ignoresReflect = true },
		},
		fact = "Fantasie-Hybrid aus Elasmosaurus und Rhamphorhynchus, steht für: Fernangriff aus der Luft. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fisch",
		tags = { "Wasser", "Luft", "Jura", "Eiszeit", "Fleischfresser", "Riese" },
	},
	-- 98. Edmontosaurus + Gorgosaurus: zäher Jäger, Effekte wirken schwächer
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,76 gegen den stärkeren Elternteil.
	Edmontogorgo = {
		rarity = "Epic",
		hp = 2690,
		attack = 150,
		defense = 158,
		speed = 113,
		special = {
			id = "Schnabelhieb",
			name = "Schnabelhieb",
			description = "Ein harter Hieb mit dem Entenschnabel, gefolgt von einem Biss.",
			power = 3.2,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "Resist",
			type = "Resist",
			description = "Zäh: Verlangsamung, Betäubung und Blutung wirken nur halb so stark.",
			params = { kinds = { "Slow", "Stun", "Bleed" }, pct = 0.5 },
		},
		fact = "Fantasie-Hybrid aus Edmontosaurus und Gorgosaurus, steht für: zäher Jäger, Effekte wirken schwächer. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Eiszeit", "Riese" },
	},
	-- 99. Coelophysis + Liliensternus: extrem schnell, wenig HP
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,66 gegen den stärkeren Elternteil.
	Coelosternus = {
		rarity = "Legendary",
		hp = 2940,
		attack = 166,
		defense = 159,
		speed = 123,
		special = {
			id = "DoppelkammHatz",
			name = "Doppelkamm-Hatz",
			description = "Rast mit beiden Kämmen voran und schnappt dreimal zu.",
			power = 3.5,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Tempo +25 %, dafür HP -10 %.",
			params = { stats = { speed = 0.25, hp = -0.1 } },
		},
		fact = "Fantasie-Hybrid aus Coelophysis und Liliensternus, steht für: extrem schnell, wenig HP. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Fleisch",
		tags = { "Land", "Trias", "Fleischfresser" },
	},
	-- 100. Dodo + Eoraptor: flinker Picker, weicht oft aus
	-- 14.12.2026: neu (Hybride 51-100). Vorlage = Mittel beider Eltern auf Gewöhnlich umgerechnet, HP/A/V auf Faktor ×1,79 gegen den stärkeren Elternteil.
	Dodoraptor = {
		rarity = "Common",
		hp = 1610,
		attack = 117,
		defense = 105,
		speed = 113,
		special = {
			id = "Pickwirbel",
			name = "Pickwirbel",
			description = "Wuselt um den Gegner und pickt zweimal zu.",
			power = 2.3,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "Dodge",
			type = "Dodge",
			description = "Klein und flink: weicht 25 % aller normalen Angriffe aus.",
			params = { chance = 0.25 },
		},
		fact = "Fantasie-Hybrid aus Dodo und Eoraptor, steht für: flinker Picker, weicht oft aus. Solche Mischwesen gab es in Wirklichkeit nie.",
		diet = "Allesfresser",
		tags = { "Land", "Trias", "Eiszeit" },
	},
}

return HybridStats
