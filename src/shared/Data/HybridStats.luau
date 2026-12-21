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
-- Hybride 101-150 (19.12.2026): vor allem Arten, die vorher nur in einem Hybrid vorkamen; oft eine seltene Art mit einer
--   gewöhnlichen oder seltenen, damit man auf mehreren Wegen zu einem Hybrid kommt. Werte nach denselben Regeln,
--   Kampfwert ×1,56–1,77 des stärkeren Elternteils (Ziel 1,64–1,77; Maiabear 1,60 und Cryolosaber 1,56, weil ihre
--   Eltern DireBear und Sabertooth später erhöht wurden).
--   Verteilung der 50: 1 Secret, 12 Mythisch, 20 Legendär, 13 Episch, 4 Selten.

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
			description = "Charges with its horns first and then bites with full force.",
			power = 4.3,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "FirstHitBonus",
			type = "FirstHitBonus",
			description = "Its first normal attack after entering the field deals double damage.",
			params = { mult = 2 },
		},
		fact = "Fantasy hybrid of Tyrannosaurus rex and Triceratops, known for: double first attack, strong bite. Mixed creatures like this never existed in real life.",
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
			description = "Rushes in and bites twice at lightning speed.",
			power = 4.3,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Attack and speed are increased by 15%.",
			params = { stats = { attack = 0.15, speed = 0.15 } },
		},
		fact = "Fantasy hybrid of Velociraptor and Tyrannosaurus rex, known for: fast with high bite damage. Mixed creatures like this never existed in real life.",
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
			name = "Flood Bite",
			description = "A mighty bite from the water that slows the enemy.",
			power = 3.9,
			type = "Slow",
			params = { pct = 0.4, duration = 4 },
		},
		passive = {
			id = "ArenaBonus",
			type = "ArenaBonus",
			description = "In water arenas its attack is increased by 25%.",
			params = { arenas = { "Wasser" }, stats = { attack = 0.25 } },
		},
		fact = "Fantasy hybrid of Spinosaurus and Tyrannosaurus rex, known for: high attack, bonus in water arenas. Mixed creatures like this never existed in real life.",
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
			name = "Armored Jaw",
			description = "A club strike followed by a bite stuns the enemy.",
			power = 3.8,
			type = "Stun",
			params = { duration = 1.6 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Defense +20% and attack +15%.",
			params = { stats = { defense = 0.2, attack = 0.15 } },
		},
		fact = "Fantasy hybrid of Ankylosaurus and Tyrannosaurus rex, known for: high defense and high attack. Mixed creatures like this never existed in real life.",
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
			name = "Claw Dive",
			description = "Dives from the air and hits with its sickle claws.",
			power = 3.5,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "Dodge",
			type = "Dodge",
			description = "Flies and dodges 25% of all normal attacks.",
			params = { chance = 0.25 },
		},
		fact = "Fantasy hybrid of Velociraptor and Pteranodon, known for: flies, very fast, dodges often. Mixed creatures like this never existed in real life.",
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
			name = "Horn Sprint",
			description = "Starts like lightning and rams the enemy with its horns.",
			power = 3.5,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "FirstHitBonus",
			type = "FirstHitBonus",
			description = "Always attacks first after entering the field, the first hit deals 25% more damage.",
			params = { mult = 1.25, alwaysFirst = true },
		},
		fact = "Fantasy hybrid of Carnotaurus and Velociraptor, known for: always attacks first. Mixed creatures like this never existed in real life.",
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
			name = "Claw Storm",
			description = "Strikes four times with giant claws and jaws.",
			power = 4.3,
			type = "MultiHit",
			params = { hits = 4 },
		},
		passive = {
			id = "MultiHit",
			type = "MultiHit",
			description = "Every normal attack hits twice for 60% damage each.",
			params = { scope = "normal", hits = 2, multEach = 0.6, chance = 1 },
		},
		fact = "Fantasy hybrid of Therizinosaurus and Tyrannosaurus rex, known for: two hits per attack. Mixed creatures like this never existed in real life.",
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
			name = "Venom Splash",
			description = "A quick venom bite that weakens the enemy bit by bit.",
			power = 3.6,
			type = "Bleed",
			params = { kind = "Poison", pctOfAttackPerSec = 0.06, duration = 6.5 },
		},
		passive = {
			id = "Bleed",
			type = "Bleed",
			description = "35% chance that a normal attack poisons the enemy.",
			params = { trigger = "onHit", chance = 0.35, kind = "Poison", pctOfAttackPerSec = 0.05, duration = 3 },
		},
		fact = "Fantasy hybrid of Dilophosaurus and Velociraptor, known for: poison attacks at high speed. Mixed creatures like this never existed in real life.",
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
			name = "Feather Storm",
			description = "Whirls with fluffed-up feathers and hits three times.",
			power = 3.5,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "Resist",
			type = "Resist",
			description = "Cold-proof: can't be slowed.",
			params = { kinds = { "Slow" }, pct = 1 },
		},
		fact = "Fantasy hybrid of Yutyrannus and Velociraptor, known for: feathered, cold-proof, fast. Mixed creatures like this never existed in real life.",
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
			name = "Premonition",
			description = "Senses the next attack and protects itself.",
			power = 2.4,
			type = "Shield",
			params = { pct = 0.41, duration = 3 },
		},
		passive = {
			id = "BlockBonus",
			type = "BlockBonus",
			description = "Enemy specials flash 0.6 seconds earlier.",
			params = { warningExtraSec = 0.6 },
		},
		fact = "Fantasy hybrid of Troodon and Pterodactylus, known for: sees enemy specials earlier. Mixed creatures like this never existed in real life.",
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
			name = "Spike Bite",
			description = "A bite followed by a spiked tail strike, the enemy bleeds.",
			power = 4,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 7 },
		},
		passive = {
			id = "Reflect",
			type = "Reflect",
			description = "Reflects 15% of the damage taken back at the attacker.",
			params = { trigger = "any", pct = 0.15 },
		},
		fact = "Fantasy hybrid of Stegosaurus and Tyrannosaurus rex, known for: reflect damage. Mixed creatures like this never existed in real life.",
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
			name = "Club Sprint",
			description = "Sprints in and strikes with its club tail, the enemy is stunned for a moment.",
			power = 3,
			type = "Stun",
			params = { duration = 1.4 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Defense +30% and speed +25%.",
			params = { stats = { defense = 0.3, speed = 0.25 } },
		},
		fact = "Fantasy hybrid of Ankylosaurus and Velociraptor, known for: fast armor with a club tail. Mixed creatures like this never existed in real life.",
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
			name = "Armor Wave",
			description = "Dives behind its armored sail and takes less damage for a moment.",
			power = 3.4,
			type = "Shield",
			params = { pct = 0.5, duration = 3 },
		},
		passive = {
			id = "ArenaBonus",
			type = "ArenaBonus",
			description = "In water arenas: defense +20% and attack +15%.",
			params = { arenas = { "Wasser" }, stats = { defense = 0.2, attack = 0.15 } },
		},
		fact = "Fantasy hybrid of Spinosaurus and Ankylosaurus, known for: armored sail, strong in water arenas. Mixed creatures like this never existed in real life.",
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
			name = "Horn Arrow",
			description = "Shoots forward and pierces the defense with its horns.",
			power = 3.2,
			type = "ArmorPierce",
			params = { pct = 0.55 },
		},
		passive = {
			id = "PeriodicStrike",
			type = "PeriodicStrike",
			description = "Every 3rd normal attack is a fast horn attack with 60% more damage.",
			params = { everyN = 3, mult = 1.6 },
		},
		fact = "Fantasy hybrid of Triceratops and Velociraptor, known for: fast horn attack. Mixed creatures like this never existed in real life.",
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
			description = "First a headbutt, then a powerful bite.",
			power = 4.3,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "MultiHit",
			type = "MultiHit",
			description = "35% chance of headbutt plus bite: two hits for 75% damage each.",
			params = { scope = "normal", hits = 2, multEach = 0.75, chance = 0.35 },
		},
		fact = "Fantasy hybrid of Pachycephalosaurus and Tyrannosaurus rex, known for: headbutt plus bite. Mixed creatures like this never existed in real life.",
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
			name = "Claw Shield",
			description = "Crosses claws and horns in front of its body and takes less damage for a moment.",
			power = 3,
			type = "Shield",
			params = { pct = 0.47, duration = 3 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Defense is increased by 30%.",
			params = { stats = { defense = 0.3 } },
		},
		fact = "Fantasy hybrid of Therizinosaurus and Triceratops, known for: high defense. Mixed creatures like this never existed in real life.",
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
			name = "Thumb Stab",
			description = "Stabs its thumb spike right into the gap in the defense.",
			power = 4,
			type = "ArmorPierce",
			params = { pct = 0.65 },
		},
		passive = {
			id = "Crit",
			type = "Crit",
			description = "Critical hits are 20 percentage points more likely.",
			params = { chanceBonus = 0.2 },
		},
		fact = "Fantasy hybrid of Iguanodon and Tyrannosaurus rex, known for: higher crit chance. Mixed creatures like this never existed in real life.",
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
			description = "Dives from great height and bites on impact.",
			power = 4.3,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "DamageBonus",
			type = "DamageBonus",
			description = "Dive: its special ability deals 30% more damage.",
			params = { scope = "special", pct = 0.3 },
		},
		fact = "Fantasy hybrid of Pteranodon and Tyrannosaurus rex, known for: dive special. Mixed creatures like this never existed in real life.",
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
			name = "Skyquake",
			description = "Lands on the enemy with full force, stunning it for a moment.",
			power = 3.8,
			type = "Stun",
			params = { duration = 1.6 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "HP is increased by 30%.",
			params = { stats = { hp = 0.3 } },
		},
		fact = "Fantasy hybrid of Quetzalcoatlus and Tyrannosaurus rex, known for: giant flyer with lots of HP. Mixed creatures like this never existed in real life.",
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
			name = "Tide Bite",
			description = "A bite with the power of the tides that heals it.",
			power = 3.7,
			type = "Heal",
			params = { pctMaxHp = 0.19 },
		},
		passive = {
			id = "Regen",
			type = "Regen",
			description = "In water arenas it heals 2% of its max HP every second.",
			params = { arenas = { "Wasser" }, pctMaxHpPerTick = 0.02, interval = 1 },
		},
		fact = "Fantasy hybrid of Mosasaurus and Tyrannosaurus rex, known for: heals in water arenas. Mixed creatures like this never existed in real life.",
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
			description = "Grabs the enemy and rolls, slowing it heavily.",
			power = 3.9,
			type = "Slow",
			params = { pct = 0.4, duration = 4 },
		},
		passive = {
			id = "Slow",
			type = "Slow",
			description = "Every normal attack slows the enemy by 10% for 2 seconds.",
			params = { trigger = "onHit", chance = 1, pct = 0.1, duration = 2 },
		},
		fact = "Fantasy hybrid of Sarcosuchus and Tyrannosaurus rex, known for: bite slows. Mixed creatures like this never existed in real life.",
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
			name = "Swamp Hunter",
			description = "Snaps from an ambush and breaks through the defense.",
			power = 3.6,
			type = "ArmorPierce",
			params = { pct = 0.6 },
		},
		passive = {
			id = "TypeBonus",
			type = "TypeBonus",
			description = "Deals 30% more damage to water dinos.",
			params = { vsTags = { "Wasser" }, damagePct = 0.3 },
		},
		fact = "Fantasy hybrid of Deinosuchus and Spinosaurus, known for: bonus against water dinos. Mixed creatures like this never existed in real life.",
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
			name = "Abyss Jaws",
			description = "Giant jaws snap up from the deep.",
			power = 3.9,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "DamageBonus",
			type = "DamageBonus",
			description = "Giant bite: normal attacks deal 25% more damage.",
			params = { scope = "normal", pct = 0.25 },
		},
		fact = "Fantasy hybrid of Liopleurodon and Giganotosaurus, known for: sea monster with a giant bite. Mixed creatures like this never existed in real life.",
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
			name = "Titan Wave",
			description = "A mighty wave knocks the enemy over for a moment.",
			power = 3.4,
			type = "Stun",
			params = { duration = 1.5 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "HP is increased by 30%.",
			params = { stats = { hp = 0.3 } },
		},
		fact = "Fantasy hybrid of Kronosaurus and Spinosaurus, known for: water titan with lots of HP. Mixed creatures like this never existed in real life.",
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
			name = "Crest Flash",
			description = "Dazzles with its head crest and heavily weakens the enemy's attack.",
			power = 3.1,
			type = "Weaken",
			params = { stat = "attack", pct = 0.3, duration = 5 },
		},
		passive = {
			id = "Weaken",
			type = "Weaken",
			description = "While it is on the field, the enemy's attack is lowered by 12%.",
			params = { trigger = "aura", stat = "attack", pct = 0.12 },
		},
		fact = "Fantasy hybrid of Tapejara and Velociraptor, known for: lowers the enemy's attack. Mixed creatures like this never existed in real life.",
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
			description = "Jumps, flutters up and hits twice from above.",
			power = 3.2,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "PeriodicStrike",
			type = "PeriodicStrike",
			description = "Every 3rd normal attack is a jump and flying attack with 60% more damage.",
			params = { everyN = 3, mult = 1.6 },
		},
		fact = "Fantasy hybrid of Archaeopteryx and Deinonychus, known for: jump and flying attack. Mixed creatures like this never existed in real life.",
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
			description = "Shoots at the enemy like a torpedo.",
			power = 3.5,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Speed is increased by 30%.",
			params = { stats = { speed = 0.3 } },
		},
		fact = "Fantasy hybrid of Ichthyosaurus and Velociraptor, known for: fastest swimmer. Mixed creatures like this never existed in real life.",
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
			name = "Primal Bite",
			description = "A primeval bite that makes the enemy bleed for a long time.",
			power = 4,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 7 },
		},
		passive = {
			id = "FirstHitBonus",
			type = "FirstHitBonus",
			description = "Its first normal attack after entering the field deals 150% more damage.",
			params = { mult = 2.5 },
		},
		fact = "Fantasy hybrid of Postosuchus and Tyrannosaurus rex, known for: very strong first bite. Mixed creatures like this never existed in real life.",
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
			name = "Double Wave",
			description = "Two waves in a row, each with a bite.",
			power = 3.9,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "MultiHit",
			type = "MultiHit",
			description = "Its special ability hits a second time for 60% damage.",
			params = { scope = "special", hits = 2, multEach = 0.6, chance = 1 },
		},
		fact = "Fantasy hybrid of Baryonyx and Mosasaurus, known for: special hits twice. Mixed creatures like this never existed in real life.",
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
			name = "Longneck Bite",
			description = "Bites through the defense from a distance with its long neck.",
			power = 4,
			type = "ArmorPierce",
			params = { pct = 0.65 },
		},
		passive = {
			id = "Ranged",
			type = "Ranged",
			description = "Ranged bite: attacks right away when entering the field, its attacks trigger no reflect damage.",
			params = { openingHitMult = 1, ignoresReflect = true },
		},
		fact = "Fantasy hybrid of Plesiosaurus and Tyrannosaurus rex, known for: ranged bite. Mixed creatures like this never existed in real life.",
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
			name = "Spike Horn",
			description = "A thrust with horns and tail spikes, the enemy bleeds.",
			power = 3.6,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 6.5 },
		},
		passive = {
			id = "Reflect",
			type = "Reflect",
			description = "Reflects 15% of the damage taken back at the attacker.",
			params = { trigger = "any", pct = 0.15 },
		},
		fact = "Fantasy hybrid of Stegosaurus and Triceratops, known for: reflect damage. Mixed creatures like this never existed in real life.",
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
			name = "Fortress Ram",
			description = "Rams the enemy and then digs into its armor.",
			power = 3,
			type = "Shield",
			params = { pct = 0.47, duration = 3 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Defense +40%, but speed −10%.",
			params = { stats = { defense = 0.4, speed = -0.1 } },
		},
		fact = "Fantasy hybrid of Ankylosaurus and Triceratops, known for: very high defense. Mixed creatures like this never existed in real life.",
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
			name = "Armor Mountain",
			description = "Becomes an armored mountain and takes much less damage for a moment.",
			power = 3,
			type = "Shield",
			params = { pct = 0.47, duration = 3 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "HP and defense are increased by 20%.",
			params = { stats = { hp = 0.2, defense = 0.2 } },
		},
		fact = "Fantasy hybrid of Dreadnoughtus and Ankylosaurus, known for: armored giant. Mixed creatures like this never existed in real life.",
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
			name = "Horn Skull",
			description = "A thrust with its horned skull, the enemy is stunned for a long time.",
			power = 3,
			type = "Stun",
			params = { duration = 1.4 },
		},
		passive = {
			id = "Stun",
			type = "Stun",
			description = "30% chance that a normal attack stuns the enemy for 0.8 seconds.",
			params = { trigger = "onHit", chance = 0.3, duration = 0.8 },
		},
		fact = "Fantasy hybrid of Pachycephalosaurus and Triceratops, known for: stuns often. Mixed creatures like this never existed in real life.",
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
			name = "Spiked Club",
			description = "A strike with the club tail and a thrust with the spiked frill, the enemy bleeds.",
			power = 3.2,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 6 },
		},
		passive = {
			id = "Stun",
			type = "Stun",
			description = "Club tail: 20% chance that a normal attack stuns the enemy for 0.8 seconds.",
			params = { trigger = "onHit", chance = 0.2, duration = 0.8 },
		},
		fact = "Fantasy hybrid of Styracosaurus and Ankylosaurus, known for: spiked frill and club tail. Mixed creatures like this never existed in real life.",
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
			name = "Fighting Back",
			description = "Fights back with all its strength and attacks much harder for a short time.",
			power = 3,
			type = "Buff",
			params = { stat = "attack", pct = 0.32, duration = 6 },
		},
		passive = {
			id = "Stacking",
			type = "Stacking",
			description = "Every hit taken raises its attack by 3% (up to 10 times).",
			params = { trigger = "onHitTaken", stats = { attack = 0.03 }, maxStacks = 10 },
		},
		fact = "Fantasy hybrid of Protoceratops and Velociraptor, known for: stronger when attacked. Mixed creatures like this never existed in real life.",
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
			description = "Whips with its spiky neck, the enemy bleeds.",
			power = 3.6,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 6.5 },
		},
		passive = {
			id = "Reflect",
			type = "Reflect",
			description = "Neck spikes: reflects 15% of the damage taken back at the attacker.",
			params = { trigger = "any", pct = 0.15 },
		},
		fact = "Fantasy hybrid of Amargasaurus and Diplodocus, known for: reflect damage. Mixed creatures like this never existed in real life.",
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
			description = "Strikes from a great distance with its extremely long neck.",
			power = 4.3,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "Ranged",
			type = "Ranged",
			description = "Ranged attack: attacks right away when entering the field, its attacks trigger no reflect damage.",
			params = { openingHitMult = 1, ignoresReflect = true },
		},
		fact = "Fantasy hybrid of Mamenchisaurus and Brachiosaurus, known for: ranged attack. Mixed creatures like this never existed in real life.",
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
			name = "Armored Neck",
			description = "Pulls in its armored neck and takes less damage for a moment.",
			power = 3,
			type = "Shield",
			params = { pct = 0.47, duration = 3 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "HP +15% and defense +20%.",
			params = { stats = { hp = 0.15, defense = 0.2 } },
		},
		fact = "Fantasy hybrid of Saltasaurus and Ankylosaurus, known for: armored longneck. Mixed creatures like this never existed in real life.",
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
			name = "Energy Theft",
			description = "Snatches a large part of the enemy's special energy.",
			power = 1.9,
			type = "EnergySteal",
			params = { pct = 0.3 },
		},
		passive = {
			id = "EnergySteal",
			type = "EnergySteal",
			description = "Every normal attack steals 8% of the enemy's special charge.",
			params = { trigger = "onHit", pct = 0.08 },
		},
		fact = "Fantasy hybrid of Gallimimus and Oviraptor, known for: very fast, steals special energy. Mixed creatures like this never existed in real life.",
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
			name = "Giant Claws",
			description = "Strikes three times with its giant claws.",
			power = 3.5,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "DamageBonus",
			type = "DamageBonus",
			description = "Giant claws: all attacks deal 20% more damage.",
			params = { scope = "all", pct = 0.2 },
		},
		fact = "Fantasy hybrid of Deinocheirus and Therizinosaurus, known for: giant claws, high damage. Mixed creatures like this never existed in real life.",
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
			description = "Calls its primeval ancestors and becomes tougher for a moment.",
			power = 3.8,
			type = "Buff",
			params = { stat = "defense", pct = 0.38, duration = 6 },
		},
		passive = {
			id = "TeamSynergy",
			type = "TeamSynergy",
			description = "For every other Triassic dino in the team: HP +6% and defense +6%.",
			params = { requireTags = { "Trias" }, perMember = { hp = 0.06, defense = 0.06 }, maxMembers = 2 },
		},
		fact = "Fantasy hybrid of Plateosaurus and Brachiosaurus, known for: bonus with Triassic dinos in the team. Mixed creatures like this never existed in real life.",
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
			name = "Neck Harpoon",
			description = "Shoots its long neck forward like a harpoon.",
			power = 3.6,
			type = "ArmorPierce",
			params = { pct = 0.6 },
		},
		passive = {
			id = "Ranged",
			type = "Ranged",
			description = "Ranged attack: attacks right away when entering the field, its attacks trigger no reflect damage.",
			params = { openingHitMult = 1, ignoresReflect = true },
		},
		fact = "Fantasy hybrid of Tanystropheus and Plesiosaurus, known for: ranged attack. Mixed creatures like this never existed in real life.",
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
			name = "Whale Wave",
			description = "A giant wave knocks the enemy over for a moment.",
			power = 3.8,
			type = "Stun",
			params = { duration = 1.6 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "HP is increased by 30%.",
			params = { stats = { hp = 0.3 } },
		},
		fact = "Fantasy hybrid of Shonisaurus and Ichthyosaurus, known for: lots of HP. Mixed creatures like this never existed in real life.",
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
			name = "Spiked Armor",
			description = "Digs into its spiked armor and takes less damage for a moment.",
			power = 3,
			type = "Shield",
			params = { pct = 0.47, duration = 3 },
		},
		passive = {
			id = "Reflect",
			type = "Reflect",
			description = "Spiked armor: reflects 15% of the damage taken back at the attacker.",
			params = { trigger = "any", pct = 0.15 },
		},
		fact = "Fantasy hybrid of Desmatosuchus and Ankylosaurus, known for: reflect damage. Mixed creatures like this never existed in real life.",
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
			description = "A bite with a heated sail, the enemy keeps burning.",
			power = 4,
			type = "Bleed",
			params = { kind = "Burn", pctOfAttackPerSec = 0.06, duration = 7 },
		},
		passive = {
			id = "ChargeSpeed",
			type = "ChargeSpeed",
			description = "Its special ability charges 25% faster.",
			params = { pct = 0.25 },
		},
		fact = "Fantasy hybrid of Dimetrodon and Tyrannosaurus rex, known for: special charges faster. Mixed creatures like this never existed in real life.",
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
			name = "Dwarf Storm",
			description = "Scurries around the enemy and bites three times.",
			power = 4.3,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "Dodge",
			type = "Dodge",
			description = "Small and nimble: dodges 25% of all normal attacks.",
			params = { chance = 0.25 },
		},
		fact = "Fantasy hybrid of Compsognathus and Tyrannosaurus rex, known for: small, fast, dodges. Mixed creatures like this never existed in real life.",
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
			name = "Glide Bite",
			description = "Glides in from above and snaps with its long snout.",
			power = 3.9,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "Dodge",
			type = "Dodge",
			description = "Flies and dodges 20% of all normal attacks.",
			params = { chance = 0.2 },
		},
		fact = "Fantasy hybrid of Microraptor and Spinosaurus, known for: flying spino. Mixed creatures like this never existed in real life.",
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
			name = "Flash Flood",
			description = "Dives from the air into the water and sweeps the enemy along.",
			power = 3.9,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "ArenaBonus",
			type = "ArenaBonus",
			description = "In air and water arenas, attack and defense are increased by 15%.",
			params = { arenas = { "Luft", "Wasser" }, stats = { attack = 0.15, defense = 0.15 } },
		},
		fact = "Fantasy hybrid of Quetzalcoatlus and Mosasaurus, known for: bonus in air and water. Mixed creatures like this never existed in real life.",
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
			name = "Tower Bite",
			description = "Bites from high above with full force.",
			power = 4.3,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "HP +30% and attack +25%.",
			params = { stats = { hp = 0.3, attack = 0.25 } },
		},
		fact = "Fantasy hybrid of Brachiosaurus and Tyrannosaurus rex, known for: giant HP and a strong bite. Mixed creatures like this never existed in real life.",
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
			name = "River Hunt",
			description = "Snaps out of the water three times with its crocodile snout.",
			power = 3.2,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Sturdy all-rounder: HP, attack and defense +10%.",
			params = { stats = { hp = 0.1, attack = 0.1, defense = 0.1 } },
		},
		fact = "Fantasy hybrid of Megalosaurus and Suchomimus, known for: sturdy all-rounder. Mixed creatures like this never existed in real life.",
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
			name = "Tyrant Strike",
			description = "Two tyrant jaws strike with full force.",
			power = 3.5,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "MultiHit",
			type = "MultiHit",
			description = "35% chance of a double bite: two hits for 75% damage each.",
			params = { scope = "normal", hits = 2, multEach = 0.75, chance = 0.35 },
		},
		fact = "Fantasy hybrid of Daspletosaurus and Gorgosaurus, known for: chance of a double bite. Mixed creatures like this never existed in real life.",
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
			name = "Crest Ram",
			description = "A thrust with its bone crest, the enemy gets slower.",
			power = 2.8,
			type = "Slow",
			params = { pct = 0.325, duration = 4 },
		},
		passive = {
			id = "Slow",
			type = "Slow",
			description = "While it is on the field, the enemy's speed is lowered by 12%.",
			params = { trigger = "aura", pct = 0.12 },
		},
		fact = "Fantasy hybrid of Sinraptor and Monolophosaurus, known for: lowers the enemy's speed. Mixed creatures like this never existed in real life.",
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
			name = "Sickle Hunt",
			description = "Hunts the enemy and tears deep wounds with its sickle claw.",
			power = 3.2,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 6 },
		},
		passive = {
			id = "TeamSynergy",
			type = "TeamSynergy",
			description = "For every other carnivore in the team: attack +6% and speed +6%.",
			params = { requireTags = { "Fleischfresser" }, perMember = { attack = 0.06, speed = 0.06 }, maxMembers = 2 },
		},
		fact = "Fantasy hybrid of Albertosaurus and Utahraptor, known for: bonus for every carnivore in the team. Mixed creatures like this never existed in real life.",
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
			name = "Choir Song",
			description = "Calls through both hollow crests and attacks much harder for a short time.",
			power = 2.4,
			type = "Buff",
			params = { stat = "attack", pct = 0.26, duration = 6 },
		},
		passive = {
			id = "TeamBuff",
			type = "TeamBuff",
			description = "Its call when entering the field: attack and defense of the whole team +8%.",
			params = { stats = { attack = 0.08, defense = 0.08 } },
		},
		fact = "Fantasy hybrid of Corythosaurus and Parasaurolophus, known for: team attack and defense. Mixed creatures like this never existed in real life.",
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
			name = "Giant's Calm",
			description = "Stomps, gathers strength and heals.",
			power = 2.9,
			type = "Heal",
			params = { pctMaxHp = 0.16 },
		},
		passive = {
			id = "Regen",
			type = "Regen",
			description = "Heals 2% of its max HP every 3 seconds.",
			params = { pctMaxHpPerTick = 0.02, interval = 3 },
		},
		fact = "Fantasy hybrid of Supersaurus and Camarasaurus, known for: regenerates HP in battle. Mixed creatures like this never existed in real life.",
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
			name = "Nest Guard",
			description = "Stands guard in front of the nest and takes less damage for a moment.",
			power = 2.4,
			type = "Shield",
			params = { pct = 0.41, duration = 3 },
		},
		passive = {
			id = "OnKOHeal",
			type = "OnKOHeal",
			description = "When it knocks out an enemy, it and its whole team heal 20% of their max HP.",
			params = { trigger = "enemyKO", pctMaxHp = 0.2 },
		},
		fact = "Fantasy hybrid of Maiasaura and Edmontosaurus, known for: heals the team after a knockout. Mixed creatures like this never existed in real life.",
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
			name = "Spike Row",
			description = "A swing with spiked tail and shoulder thorns, the enemy bleeds.",
			power = 2.6,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 5 },
		},
		passive = {
			id = "Reflect",
			type = "Reflect",
			description = "Reflects 15% of the damage taken back at the attacker.",
			params = { trigger = "any", pct = 0.15 },
		},
		fact = "Fantasy hybrid of Huayangosaurus and Kentrosaurus, known for: reflect damage. Mixed creatures like this never existed in real life.",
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
			name = "Herd Shield",
			description = "Presses close to the herd and takes less damage for a moment.",
			power = 1.8,
			type = "Shield",
			params = { pct = 0.35, duration = 3 },
		},
		passive = {
			id = "Regen",
			type = "Regen",
			description = "Every 10 seconds it heals 5% of its max HP.",
			params = { pctMaxHpPerTick = 0.05, interval = 10 },
		},
		fact = "Fantasy hybrid of Mussaurus and Melanorosaurus, known for: HP rises every 10 seconds. Mixed creatures like this never existed in real life.",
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
			name = "Glide Claws",
			description = "Glides in and strikes three times with claws and beak.",
			power = 3.5,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "Dodge",
			type = "Dodge",
			description = "Glides and dodges 25% of all normal attacks.",
			params = { chance = 0.25 },
		},
		fact = "Fantasy hybrid of Rhamphorhynchus and Utahraptor, known for: high dodge chance. Mixed creatures like this never existed in real life.",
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
			name = "Abyss Maw",
			description = "Shoots up from the deep and snaps with shark teeth and whale jaws.",
			power = 4.3,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "Regen",
			type = "Regen",
			description = "In water arenas it heals 2% of its max HP every second.",
			params = { arenas = { "Wasser" }, pctMaxHpPerTick = 0.02, interval = 1 },
		},
		fact = "Fantasy hybrid of Basilosaurus and Megalodon, known for: sea titan, heals in water arenas. Mixed creatures like this never existed in real life.",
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
			description = "Stomps with giant legs and strikes with its tusks, the enemy is stunned for a moment.",
			power = 3.4,
			type = "Stun",
			params = { duration = 1.5 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Giant HP: +20%.",
			params = { stats = { hp = 0.2 } },
		},
		fact = "Fantasy hybrid of Brontosaurus and Mammoth, known for: tusked giant with huge HP. Mixed creatures like this never existed in real life.",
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
			name = "Saber Tusks",
			description = "The saber teeth sink deep through any defense.",
			power = 3.6,
			type = "ArmorPierce",
			params = { pct = 0.6 },
		},
		passive = {
			id = "DamageBonus",
			type = "DamageBonus",
			description = "Saber bite: normal attacks deal 25% more damage.",
			params = { scope = "normal", pct = 0.25 },
		},
		fact = "Fantasy hybrid of Carcharodontosaurus and Sabertooth, known for: saber bite, more damage with normal attacks. Mixed creatures like this never existed in real life.",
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
			name = "Pack Chase",
			description = "Charges in like a wolf pack and bites three times.",
			power = 3.9,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "FirstHitBonus",
			type = "FirstHitBonus",
			description = "Always attacks first after entering the field, the first hit deals 25% more damage.",
			params = { mult = 1.25, alwaysFirst = true },
		},
		fact = "Fantasy hybrid of Allosaurus and Direwolf, known for: pack hunter, always attacks first. Mixed creatures like this never existed in real life.",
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
			name = "Strangling Wave",
			description = "Wraps its long body around the enemy, slowing it heavily.",
			power = 3.5,
			type = "Slow",
			params = { pct = 0.375, duration = 4 },
		},
		passive = {
			id = "Slow",
			type = "Slow",
			description = "Every normal attack slows the enemy by 10% for 2 seconds.",
			params = { trigger = "onHit", chance = 1, pct = 0.1, duration = 2 },
		},
		fact = "Fantasy hybrid of Elasmosaurus and Titanoboa, known for: stranglehold from the water, slows. Mixed creatures like this never existed in real life.",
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
			name = "Venom Leap",
			description = "Leaps at the enemy, frog poison and monitor bite last for a long time.",
			power = 2.9,
			type = "Bleed",
			params = { kind = "Poison", pctOfAttackPerSec = 0.06, duration = 5.5 },
		},
		passive = {
			id = "Bleed",
			type = "Bleed",
			description = "35% chance that a normal attack poisons the enemy.",
			params = { trigger = "onHit", chance = 0.35, kind = "Poison", pctOfAttackPerSec = 0.05, duration = 3 },
		},
		fact = "Fantasy hybrid of Beelzebufo and Megalania, known for: venom bite, bleeding over time. Mixed creatures like this never existed in real life.",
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
			name = "Griffin Dive",
			description = "Dives with folded wings and strikes with its beak.",
			power = 3.5,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "FirstHitBonus",
			type = "FirstHitBonus",
			description = "Its first normal attack after entering the field deals double damage.",
			params = { mult = 2 },
		},
		fact = "Fantasy hybrid of Dimorphodon and Argentavis, known for: dive attack, double first hit. Mixed creatures like this never existed in real life.",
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
			name = "Ice Torpedo",
			description = "Shoots through the water like a torpedo and snaps twice.",
			power = 3.5,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "ArenaBonus",
			type = "ArenaBonus",
			description = "In water arenas: speed +25% and attack +10%.",
			params = { arenas = { "Wasser" }, stats = { speed = 0.25, attack = 0.1 } },
		},
		fact = "Fantasy hybrid of Nothosaurus and Kairuku, known for: fastest swimmer, bonus in water arenas. Mixed creatures like this never existed in real life.",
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
			name = "Gizzard Break",
			description = "Pecks up a few stones, eats and heals.",
			power = 1.7,
			type = "Heal",
			params = { pctMaxHp = 0.1 },
		},
		passive = {
			id = "Resist",
			type = "Resist",
			description = "Tough beak: critical hits against it deal only half as much extra damage.",
			params = { kinds = { "Crit" }, pct = 0.5 },
		},
		fact = "Fantasy hybrid of Psittacosaurus and Dodo, known for: tough beak, crits against it are weaker. Mixed creatures like this never existed in real life.",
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
			name = "Double Kick",
			description = "Jumps high and kicks twice with its hind legs.",
			power = 2.3,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Speed +20%.",
			params = { stats = { speed = 0.2 } },
		},
		fact = "Fantasy hybrid of Eoraptor and Procoptodon, known for: jump kicks, very fast. Mixed creatures like this never existed in real life.",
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
			name = "Chest Beating",
			description = "Drums on its chest and rams with its spiky skull, the enemy is stunned for a moment.",
			power = 3,
			type = "Stun",
			params = { duration = 1.4 },
		},
		passive = {
			id = "Stun",
			type = "Stun",
			description = "20% chance that a normal attack stuns the enemy for 0.8 seconds.",
			params = { trigger = "onHit", chance = 0.2, duration = 0.8 },
		},
		fact = "Fantasy hybrid of Stygimoloch and Gigantopithecus, known for: chest beating and headbutts stun. Mixed creatures like this never existed in real life.",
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
			name = "Claw Neck",
			description = "Rears up and strikes with its neck and giant claws.",
			power = 3.5,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "HP +15% and defense +10%.",
			params = { stats = { hp = 0.15, defense = 0.1 } },
		},
		fact = "Fantasy hybrid of Apatosaurus and Megatherium, known for: giant claws and a long neck, lots of HP. Mixed creatures like this never existed in real life.",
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
			name = "Sail Sun",
			description = "Warms its back sail in the sun and gets faster for a moment.",
			power = 2.4,
			type = "Buff",
			params = { stat = "speed", pct = 0.26, duration = 6 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Speed +15% and attack +10%.",
			params = { stats = { speed = 0.15, attack = 0.1 } },
		},
		fact = "Fantasy hybrid of Ouranosaurus and Chalicotherium, known for: back sail and hook claws, more speed. Mixed creatures like this never existed in real life.",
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
			name = "Frost Horn",
			description = "A thrust with its furry horn and nose pad, the enemy is stunned for a moment.",
			power = 2.7,
			type = "Stun",
			params = { duration = 1.3 },
		},
		passive = {
			id = "Resist",
			type = "Resist",
			description = "Cold-proof: can't be slowed.",
			params = { kinds = { "Slow" }, pct = 1 },
		},
		fact = "Fantasy hybrid of Woolly Rhino and Pachyrhinosaurus, known for: cold-proof, horn strike stuns. Mixed creatures like this never existed in real life.",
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
			name = "Antler Crown",
			description = "Thrusts its antlers and splendid frill through the defense.",
			power = 2.9,
			type = "ArmorPierce",
			params = { pct = 0.5 },
		},
		passive = {
			id = "ChargeSpeed",
			type = "ChargeSpeed",
			description = "Its special ability charges 25% faster.",
			params = { pct = 0.25 },
		},
		fact = "Fantasy hybrid of Kosmoceratops and Megaloceros, known for: splendid frill with antlers, special charges faster. Mixed creatures like this never existed in real life.",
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
			name = "Jaw Breaker",
			description = "A giant bite that weakens the enemy's defense.",
			power = 2.8,
			type = "Weaken",
			params = { stat = "defense", pct = 0.275, duration = 5 },
		},
		passive = {
			id = "Weaken",
			type = "Weaken",
			description = "While it is on the field, the enemy's defense is lowered by 12%.",
			params = { trigger = "aura", stat = "defense", pct = 0.12 },
		},
		fact = "Fantasy hybrid of Mapusaurus and Andrewsarchus, known for: giant jaws, bite lowers defense. Mixed creatures like this never existed in real life.",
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
			name = "Claw Whirl",
			description = "Whirls around the enemy and hits four times with claws and jaws.",
			power = 3.2,
			type = "MultiHit",
			params = { hits = 4 },
		},
		passive = {
			id = "MultiHit",
			type = "MultiHit",
			description = "Every normal attack hits twice for 60% damage each.",
			params = { scope = "normal", hits = 2, multEach = 0.6, chance = 1 },
		},
		fact = "Fantasy hybrid of Thylacoleo and Coelophysis, known for: fast multi-hits with claws. Mixed creatures like this never existed in real life.",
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
			name = "Burrow Bash",
			description = "Digs itself into a rage and attacks much harder for a short time.",
			power = 2.4,
			type = "Buff",
			params = { stat = "attack", pct = 0.26, duration = 6 },
		},
		passive = {
			id = "Stacking",
			type = "Stacking",
			description = "Every hit taken raises its attack by 3% (up to 10 times).",
			params = { trigger = "onHitTaken", stats = { attack = 0.03 }, maxStacks = 10 },
		},
		fact = "Fantasy hybrid of Pachyrhinosaurus and Daeodon, known for: stronger when attacked. Mixed creatures like this never existed in real life.",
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
			name = "Bear Hug",
			description = "Grabs the enemy with its paws and bites, the enemy is stunned for a moment.",
			power = 3,
			type = "Stun",
			params = { duration = 1.4 },
		},
		passive = {
			id = "LowHpRage",
			type = "LowHpRage",
			description = "Below 35% HP: attack +30% and speed +10%.",
			params = { hpThreshold = 0.35, stats = { attack = 0.3, speed = 0.1 } },
		},
		fact = "Fantasy hybrid of Acrocanthosaurus and Dire Bear, known for: bear strength, gets stronger at low HP. Mixed creatures like this never existed in real life.",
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
			name = "Armor Ball",
			description = "Pulls back under its domed shell and takes less damage for a moment.",
			power = 2.4,
			type = "Shield",
			params = { pct = 0.41, duration = 3 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Defense +25%.",
			params = { stats = { defense = 0.25 } },
		},
		fact = "Fantasy hybrid of Euoplocephalus and Doedicurus, known for: club tail, very high defense. Mixed creatures like this never existed in real life.",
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
			name = "Beaver Dam",
			description = "Builds a dam out of its armor and takes less damage for a moment.",
			power = 1.8,
			type = "Shield",
			params = { pct = 0.35, duration = 3 },
		},
		passive = {
			id = "BlockBonus",
			type = "BlockBonus",
			description = "Blocking stops 70% of the damage instead of 50%.",
			params = { blockReduction = 0.7 },
		},
		fact = "Fantasy hybrid of Nodosaurus and Castoroides, known for: beaver armor, blocking works better. Mixed creatures like this never existed in real life.",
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
			name = "Thorn Frill",
			description = "Rams with its giant frill and shoulder spikes, the enemy bleeds.",
			power = 2.6,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 5 },
		},
		passive = {
			id = "Reflect",
			type = "Reflect",
			description = "Reflects 20% of the damage from normal attacks back at the attacker.",
			params = { trigger = "normal", pct = 0.2 },
		},
		fact = "Fantasy hybrid of Torosaurus and Gigantspinosaurus, known for: giant frill and shoulder spikes, reflects damage. Mixed creatures like this never existed in real life.",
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
			name = "Scale Wall",
			description = "Raises its scale plates and takes less damage for a moment.",
			power = 3,
			type = "Shield",
			params = { pct = 0.47, duration = 3 },
		},
		passive = {
			id = "Stacking",
			type = "Stacking",
			description = "Every 5 seconds its defense rises by 4% (up to 10 times).",
			params = { trigger = "time", interval = 5, stats = { defense = 0.04 }, maxStacks = 10 },
		},
		fact = "Fantasy hybrid of Scelidosaurus and Liliensternus, known for: scale armor, defense rises during battle. Mixed creatures like this never existed in real life.",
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
			description = "Thrusts its nose horn and ice crest right into the gap in the defense.",
			power = 3.2,
			type = "ArmorPierce",
			params = { pct = 0.55 },
		},
		passive = {
			id = "ArmorPierce",
			type = "ArmorPierce",
			description = "Normal attacks ignore 30% of the enemy's defense.",
			params = { scope = "normal", pct = 0.3 },
		},
		fact = "Fantasy hybrid of Ceratosaurus and Cryolophosaurus, known for: horn crest, ignores part of the defense. Mixed creatures like this never existed in real life.",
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
			name = "Crest Chase",
			description = "Charges in with a glowing crest and bites three times.",
			power = 3.2,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "ComboAssist",
			type = "ComboAssist",
			description = "The combo circles are 30% easier to hit.",
			params = { windowPct = 0.3 },
		},
		fact = "Fantasy hybrid of Yangchuanosaurus and Guanlong, known for: combo pattern easier to hit. Mixed creatures like this never existed in real life.",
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
			name = "Poison Slime",
			description = "Spits sticky poison slime, the enemy's attack drops.",
			power = 2.8,
			type = "Weaken",
			params = { stat = "attack", pct = 0.275, duration = 5 },
		},
		passive = {
			id = "Weaken",
			type = "Weaken",
			description = "While it is on the field, the enemy's attack is lowered by 12%.",
			params = { trigger = "aura", stat = "attack", pct = 0.12 },
		},
		fact = "Fantasy hybrid of Majungasaurus and Beelzebufo, known for: poison slime lowers the enemy's attack. Mixed creatures like this never existed in real life.",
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
			name = "Titan Step",
			description = "A step that makes the earth shake, the enemy is stunned for a moment.",
			power = 3,
			type = "Stun",
			params = { duration = 1.4 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "HP +30%, but speed -10%.",
			params = { stats = { hp = 0.3, speed = -0.1 } },
		},
		fact = "Fantasy hybrid of Argentinosaurus and Paraceratherium, known for: giant HP, very slow. Mixed creatures like this never existed in real life.",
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
			name = "Strangling Neck",
			description = "Wraps its neck around the enemy and robs it of special energy.",
			power = 3.5,
			type = "EnergySteal",
			params = { pct = 0.45 },
		},
		passive = {
			id = "EnergySteal",
			type = "EnergySteal",
			description = "Every normal attack steals 8% of the enemy's special charge.",
			params = { trigger = "onHit", pct = 0.08 },
		},
		fact = "Fantasy hybrid of Barosaurus and Titanoboa, known for: strangling neck steals special energy. Mixed creatures like this never existed in real life.",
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
			name = "Lion Paw",
			description = "Strikes with its thumb claw and bites after, the enemy is stunned for a moment.",
			power = 3,
			type = "Stun",
			params = { duration = 1.4 },
		},
		passive = {
			id = "Stun",
			type = "Stun",
			description = "20% chance that a normal attack stuns the enemy for 0.8 seconds.",
			params = { trigger = "onHit", chance = 0.2, duration = 0.8 },
		},
		fact = "Fantasy hybrid of Torvosaurus and Thylacoleo, known for: paw sometimes stuns. Mixed creatures like this never existed in real life.",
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
			name = "Antler Bite",
			description = "Lowers its giant antlers, rams and bites with its tyrant jaws.",
			power = 3.5,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "FirstHitBonus",
			type = "FirstHitBonus",
			description = "Its first normal attack after entering the field deals double damage.",
			params = { mult = 2 },
		},
		fact = "Fantasy hybrid of Tarbosaurus and Megaloceros, known for: antlered tyrant, double first hit. Mixed creatures like this never existed in real life.",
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
			name = "Primal Monitor Bite",
			description = "A venomous monitor bite that weakens the enemy bit by bit.",
			power = 3.2,
			type = "Bleed",
			params = { kind = "Poison", pctOfAttackPerSec = 0.06, duration = 6 },
		},
		passive = {
			id = "TypeBonus",
			type = "TypeBonus",
			description = "Deals 30% more damage to Triassic dinos.",
			params = { vsTags = { "Trias" }, damagePct = 0.3 },
		},
		fact = "Fantasy hybrid of Herrerasaurus and Megalania, known for: strong against Triassic dinos. Mixed creatures like this never existed in real life.",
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
			name = "Flutter Bite",
			description = "Flutters up and snaps twice with its jagged teeth.",
			power = 2.9,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "Crit",
			type = "Crit",
			description = "Critical hits are 20 percentage points more likely.",
			params = { chanceBonus = 0.2 },
		},
		fact = "Fantasy hybrid of Eudimorphodon and Staurikosaurus, known for: fast, higher crit chance. Mixed creatures like this never existed in real life.",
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
			name = "Saber Shark",
			description = "Shark jaws and saber teeth bite at once, the enemy bleeds for a long time.",
			power = 4,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 7 },
		},
		passive = {
			id = "Bleed",
			type = "Bleed",
			description = "35% chance that a normal attack makes the enemy bleed.",
			params = { trigger = "onHit", chance = 0.35, kind = "Bleed", pctOfAttackPerSec = 0.05, duration = 3 },
		},
		fact = "Fantasy hybrid of Sabertooth and Megalodon, known for: teeth of shark and saber cat, bites cause bleeding. Mixed creatures like this never existed in real life.",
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
			name = "Thorn Bite",
			description = "A bite followed by a spiked tail strike, the enemy bleeds.",
			power = 3.6,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 6.5 },
		},
		passive = {
			id = "Reflect",
			type = "Reflect",
			description = "Reflects 20% of the damage from normal attacks back at the attacker.",
			params = { trigger = "normal", pct = 0.2 },
		},
		fact = "Fantasy hybrid of Allosaurus and Kentrosaurus, known for: shoulder spikes, reflects bite damage. Mixed creatures like this never existed in real life.",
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
			description = "Boxes with both fists and kicks after: three hits.",
			power = 3.5,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "MultiHit",
			type = "MultiHit",
			description = "35% chance of a double strike: two hits for 75% damage each.",
			params = { scope = "normal", hits = 2, multEach = 0.75, chance = 0.35 },
		},
		fact = "Fantasy hybrid of Procoptodon and Gigantopithecus, known for: boxing combo, often two hits per attack. Mixed creatures like this never existed in real life.",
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
			name = "Armored Back",
			description = "Turns its armored back to the enemy and takes less damage for a moment.",
			power = 3,
			type = "Shield",
			params = { pct = 0.47, duration = 3 },
		},
		passive = {
			id = "Stacking",
			type = "Stacking",
			description = "Every hit taken raises its defense by 4% (up to 10 times).",
			params = { trigger = "onHitTaken", stats = { defense = 0.04 }, maxStacks = 10 },
		},
		fact = "Fantasy hybrid of Doedicurus and Megatherium, known for: armored sloth, defense rises when hit. Mixed creatures like this never existed in real life.",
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
			name = "Fish Spear",
			description = "Thrusts its long neck through the defense from above.",
			power = 2.9,
			type = "ArmorPierce",
			params = { pct = 0.5 },
		},
		passive = {
			id = "Ranged",
			type = "Ranged",
			description = "Ranged attack: attacks right away when entering the field, its attacks trigger no reflect damage.",
			params = { openingHitMult = 1, ignoresReflect = true },
		},
		fact = "Fantasy hybrid of Elasmosaurus and Rhamphorhynchus, known for: ranged attack from the air. Mixed creatures like this never existed in real life.",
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
			name = "Beak Strike",
			description = "A hard strike with its duck bill, followed by a bite.",
			power = 3.2,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "Resist",
			type = "Resist",
			description = "Tough: slowing, stuns and bleeding are only half as strong.",
			params = { kinds = { "Slow", "Stun", "Bleed" }, pct = 0.5 },
		},
		fact = "Fantasy hybrid of Edmontosaurus and Gorgosaurus, known for: tough hunter, effects are weaker on it. Mixed creatures like this never existed in real life.",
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
			description = "Rushes ahead with both crests and snaps three times.",
			power = 3.5,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Speed +25%, but HP -10%.",
			params = { stats = { speed = 0.25, hp = -0.1 } },
		},
		fact = "Fantasy hybrid of Coelophysis and Liliensternus, known for: extremely fast, low HP. Mixed creatures like this never existed in real life.",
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
			name = "Peck Whirl",
			description = "Scurries around the enemy and pecks twice.",
			power = 2.3,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "Dodge",
			type = "Dodge",
			description = "Small and nimble: dodges 25% of all normal attacks.",
			params = { chance = 0.25 },
		},
		fact = "Fantasy hybrid of Dodo and Eoraptor, known for: nimble pecker, dodges often. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Trias", "Eiszeit" },
	},
	-- 101. Dimetrodon + Staurikosaurus: Sonnensegel, lädt die Spezialfähigkeit schnell
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Mythisch umgerechnet, HP/A/V auf Faktor ×1,73 gegen den stärkeren Elternteil.
	Dimetrostaurus = {
		rarity = "Mythic",
		hp = 3050,
		attack = 209,
		defense = 169,
		speed = 124,
		special = {
			id = "Segelschnitt",
			name = "Sail Slash",
			description = "Sweeps its sharp sail spikes across the enemy, which then bleeds.",
			power = 3.6,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 6.5 },
		},
		passive = {
			id = "ChargeSpeed",
			type = "ChargeSpeed",
			description = "Its special ability charges 25% faster.",
			params = { pct = 0.25 },
		},
		fact = "Fantasy hybrid of Dimetrodon and Staurikosaurus, known for: sun sail, charges the special quickly. Mixed creatures like this never existed in real life.",
		diet = "Fleisch",
		tags = { "Land", "Trias", "Fleischfresser" },
	},
	-- 102. Dilophosaurus + Melanorosaurus: Riesenkragen schreckt ab, Gift wirkt lange
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Mythisch umgerechnet, HP/A/V auf Faktor ×1,69 gegen den stärkeren Elternteil.
	Dilonorosaurus = {
		rarity = "Mythic",
		hp = 3720,
		attack = 179,
		defense = 180,
		speed = 121,
		special = {
			id = "Kragengift",
			name = "Frill Venom",
			description = "Opens its frill and spits venom that lasts for a long time.",
			power = 3.6,
			type = "Bleed",
			params = { kind = "Poison", pctOfAttackPerSec = 0.06, duration = 6.5 },
		},
		passive = {
			id = "Weaken",
			type = "Weaken",
			description = "While it is on the field, the enemy's attack is lowered by 12%.",
			params = { trigger = "aura", stat = "attack", pct = 0.12 },
		},
		fact = "Fantasy hybrid of Dilophosaurus and Melanorosaurus, known for: giant frill scares enemies, poison lasts long. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Trias" },
	},
	-- 103. Postosuchus + Mussaurus: kurze Beine, riesiger Biss
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Mythisch umgerechnet, HP/A/V auf Faktor ×1,66 gegen den stärkeren Elternteil.
	Mussosuchus = {
		rarity = "Mythic",
		hp = 3380,
		attack = 196,
		defense = 180,
		speed = 108,
		special = {
			id = "GrosskopfBiss",
			name = "Grosskopf-Biss",
			description = "Waddles in and bites with its far too big head.",
			power = 3.9,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "DamageBonus",
			type = "DamageBonus",
			description = "Giant bite: normal attacks deal 25% more damage.",
			params = { scope = "normal", pct = 0.25 },
		},
		fact = "Fantasy hybrid of Postosuchus and Mussaurus, known for: short legs, giant bite. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Trias", "Riese" },
	},
	-- 104. Tanystropheus + Eudimorphodon: Fernangriff mit dem Harpunenhals aus der Luft
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Mythisch umgerechnet, HP/A/V auf Faktor ×1,76 gegen den stärkeren Elternteil.
	Tanymorphodon = {
		rarity = "Mythic",
		hp = 3390,
		attack = 198,
		defense = 182,
		speed = 128,
		special = {
			id = "Luftharpune",
			name = "Air Harpoon",
			description = "Shoots its long neck through the defense from the air.",
			power = 3.6,
			type = "ArmorPierce",
			params = { pct = 0.6 },
		},
		passive = {
			id = "Ranged",
			type = "Ranged",
			description = "Ranged attack: attacks right away when entering the field, its attacks trigger no reflect damage.",
			params = { openingHitMult = 1, ignoresReflect = true },
		},
		fact = "Fantasy hybrid of Tanystropheus and Eudimorphodon, known for: ranged attack from the air with its harpoon neck. Mixed creatures like this never existed in real life.",
		diet = "Fisch",
		tags = { "Land", "Luft", "Trias", "Fleischfresser" },
	},
	-- 105. Shonisaurus + Dimorphodon: fliegender Riesenfisch, stark in Luft und Wasser
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Secret umgerechnet, HP/A/V auf Faktor ×1,71 gegen den stärkeren Elternteil.
	Shonimorphodon = {
		rarity = "Secret",
		hp = 4410,
		attack = 197,
		defense = 194,
		speed = 122,
		special = {
			id = "Himmelswelle",
			name = "Sky Wave",
			description = "Jumps high and splashes down on the enemy, stunning it for a moment.",
			power = 3.8,
			type = "Stun",
			params = { duration = 1.6 },
		},
		passive = {
			id = "ArenaBonus",
			type = "ArenaBonus",
			description = "In air and water arenas, attack and defense are increased by 15%.",
			params = { arenas = { "Luft", "Wasser" }, stats = { attack = 0.15, defense = 0.15 } },
		},
		fact = "Fantasy hybrid of Shonisaurus and Dimorphodon, known for: flying giant fish, strong in air and water. Mixed creatures like this never existed in real life.",
		diet = "Fleisch",
		tags = { "Luft", "Wasser", "Trias", "Fleischfresser", "Riese" },
	},
	-- 106. Herrerasaurus + Huayangosaurus: flinker Stachelräuber, Rückschaden bei Bissen
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,66 gegen den stärkeren Elternteil.
	Huayarrerasaurus = {
		rarity = "Legendary",
		hp = 2680,
		attack = 182,
		defense = 164,
		speed = 105,
		special = {
			id = "Stachelwirbel",
			name = "Spike Spin",
			description = "Spins and hits three times with plates and tail spikes.",
			power = 3.5,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "Reflect",
			type = "Reflect",
			description = "Reflects 20% of the damage from normal attacks back at the attacker.",
			params = { trigger = "normal", pct = 0.2 },
		},
		fact = "Fantasy hybrid of Herrerasaurus and Huayangosaurus, known for: nimble spiked raider, reflects bite damage. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Trias", "Jura" },
	},
	-- 107. Plateosaurus + Gigantspinosaurus: riesige Schulterstacheln, scharfe Daumenklauen
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,76 gegen den stärkeren Elternteil.
	Gigantoplateus = {
		rarity = "Legendary",
		hp = 3150,
		attack = 167,
		defense = 185,
		speed = 106,
		special = {
			id = "Sichelschwung",
			name = "Sickle Swing",
			description = "Rears up and strikes through the defense with its thumb claws.",
			power = 3.2,
			type = "ArmorPierce",
			params = { pct = 0.55 },
		},
		passive = {
			id = "Reflect",
			type = "Reflect",
			description = "Shoulder spikes: reflects 15% of the damage taken back at the attacker.",
			params = { trigger = "any", pct = 0.15 },
		},
		fact = "Fantasy hybrid of Plateosaurus and Gigantspinosaurus, known for: giant shoulder spikes, sharp thumb claws. Mixed creatures like this never existed in real life.",
		diet = "Pflanzen",
		tags = { "Land", "Trias", "Jura" },
	},
	-- 108. Desmatosuchus + Scelidosaurus: Stachelzaun, kaum zu durchbrechen
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,72 gegen den stärkeren Elternteil.
	Desmatoscelis = {
		rarity = "Epic",
		hp = 2700,
		attack = 136,
		defense = 171,
		speed = 96,
		special = {
			id = "Dornenwall",
			name = "Thorn Wall",
			description = "Raises its spike fence and takes less damage for a moment.",
			power = 2.7,
			type = "Shield",
			params = { pct = 0.44, duration = 3 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Defense is increased by 30%.",
			params = { stats = { defense = 0.3 } },
		},
		fact = "Fantasy hybrid of Desmatosuchus and Scelidosaurus, known for: spike fence, almost impossible to break. Mixed creatures like this never existed in real life.",
		diet = "Pflanzen",
		tags = { "Land", "Trias" },
	},
	-- 109. Nothosaurus + Pterodactylus: Fischer aus der Luft, weicht aus
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,69 gegen den stärkeren Elternteil.
	Nothodactylus = {
		rarity = "Legendary",
		hp = 2690,
		attack = 175,
		defense = 159,
		speed = 125,
		special = {
			id = "Tauchsturz",
			name = "Plunge Dive",
			description = "Dives into its target with folded wings and bites.",
			power = 3.5,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "Dodge",
			type = "Dodge",
			description = "Flies and dodges 20% of all normal attacks.",
			params = { chance = 0.2 },
		},
		fact = "Fantasy hybrid of Nothosaurus and Pterodactylus, known for: fisher from the sky, dodges. Mixed creatures like this never existed in real life.",
		diet = "Fleisch",
		tags = { "Luft", "Wasser", "Trias", "Jura", "Fleischfresser" },
	},
	-- 110. Diplodocus + Guanlong: Drachen-Langhals, sein Ruf stärkt das Team
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Mythisch umgerechnet, HP/A/V auf Faktor ×1,63 gegen den stärkeren Elternteil.
	Guanlodocus = {
		rarity = "Mythic",
		hp = 3800,
		attack = 179,
		defense = 177,
		speed = 118,
		special = {
			id = "Drachentanz",
			name = "Dragon Dance",
			description = "Dances like a dragon and attacks much harder for a short time.",
			power = 3.4,
			type = "Buff",
			params = { stat = "attack", pct = 0.35, duration = 6 },
		},
		passive = {
			id = "TeamBuff",
			type = "TeamBuff",
			description = "Its call when entering the field: attack and defense of the whole team +8%.",
			params = { stats = { attack = 0.08, defense = 0.08 } },
		},
		fact = "Fantasy hybrid of Diplodocus and Guanlong, known for: dragon longneck, its call strengthens the team. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Jura", "Riese" },
	},
	-- 111. Liopleurodon + Nodosaurus: gepanzerter Meeresräuber, wird bei Treffern härter
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Mythisch umgerechnet, HP/A/V auf Faktor ×1,73 gegen den stärkeren Elternteil.
	Nodopleurodon = {
		rarity = "Mythic",
		hp = 3540,
		attack = 193,
		defense = 208,
		speed = 101,
		special = {
			id = "Panzertorpedo",
			name = "Armored Torpedo",
			description = "Rams the enemy like a torpedo and then takes less damage for a moment.",
			power = 3.4,
			type = "Shield",
			params = { pct = 0.5, duration = 3 },
		},
		passive = {
			id = "Stacking",
			type = "Stacking",
			description = "Every hit taken raises its defense by 4% (up to 10 times).",
			params = { trigger = "onHitTaken", stats = { defense = 0.04 }, maxStacks = 10 },
		},
		fact = "Fantasy hybrid of Liopleurodon and Nodosaurus, known for: armored sea raider, gets tougher when hit. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Wasser", "Jura", "Kreide", "Riese" },
	},
	-- 112. Brontosaurus + Compsognathus: rennender Langhals, sehr schnell
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,70 gegen den stärkeren Elternteil.
	Compsobronto = {
		rarity = "Legendary",
		hp = 2840,
		attack = 156,
		defense = 153,
		speed = 114,
		special = {
			id = "Halspeitsche",
			name = "Neck Whip",
			description = "Runs past and strikes twice with its long neck.",
			power = 3.5,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Speed is increased by 30%.",
			params = { stats = { speed = 0.3 } },
		},
		fact = "Fantasy hybrid of Brontosaurus and Compsognathus, known for: running longneck, very fast. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Jura", "Riese" },
	},
	-- 113. Apatosaurus + Ouranosaurus: Riesensegel, heilt sich mit der Zeit
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,65 gegen den stärkeren Elternteil.
	Apatouranus = {
		rarity = "Legendary",
		hp = 3240,
		attack = 169,
		defense = 162,
		speed = 115,
		special = {
			id = "Segelruhe",
			name = "Sail Rest",
			description = "Warms up at its big sail and heals.",
			power = 2.9,
			type = "Heal",
			params = { pctMaxHp = 0.16 },
		},
		passive = {
			id = "Regen",
			type = "Regen",
			description = "Heals 2% of its max HP every 3 seconds.",
			params = { interval = 3, pctMaxHpPerTick = 0.02 },
		},
		fact = "Fantasy hybrid of Apatosaurus and Ouranosaurus, known for: giant sail, heals over time. Mixed creatures like this never existed in real life.",
		diet = "Pflanzen",
		tags = { "Land", "Jura", "Kreide", "Riese" },
	},
	-- 114. Supersaurus + Torosaurus: riesige HP, Nackenschild hoch oben
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,74 gegen den stärkeren Elternteil.
	Supertorosaurus = {
		rarity = "Legendary",
		hp = 3110,
		attack = 153,
		defense = 176,
		speed = 97,
		special = {
			id = "Turmschild",
			name = "Tower Shield",
			description = "Holds its neck shield in front and takes less damage for a moment.",
			power = 3,
			type = "Shield",
			params = { pct = 0.47, duration = 3 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "HP is increased by 30%.",
			params = { stats = { hp = 0.3 } },
		},
		fact = "Fantasy hybrid of Supersaurus and Torosaurus, known for: giant HP, neck shield high above. Mixed creatures like this never existed in real life.",
		diet = "Pflanzen",
		tags = { "Land", "Jura", "Kreide", "Riese" },
	},
	-- 115. Barosaurus + Stygimoloch: Kopfstoss aus grosser Höhe, betäubt manchmal
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,71 gegen den stärkeren Elternteil.
	Barogimoloch = {
		rarity = "Epic",
		hp = 2510,
		attack = 168,
		defense = 155,
		speed = 97,
		special = {
			id = "Fallkopf",
			name = "Falling Head",
			description = "Drops its domed head from way up high, the enemy is stunned for a moment.",
			power = 2.7,
			type = "Stun",
			params = { duration = 1.3 },
		},
		passive = {
			id = "Stun",
			type = "Stun",
			description = "20% chance that a normal attack stuns the enemy for 0.8 seconds.",
			params = { trigger = "onHit", duration = 0.8, chance = 0.2 },
		},
		fact = "Fantasy hybrid of Barosaurus and Stygimoloch, known for: headbutt from great height, sometimes stuns. Mixed creatures like this never existed in real life.",
		diet = "Pflanzen",
		tags = { "Land", "Jura", "Kreide", "Riese" },
	},
	-- 116. Mamenchisaurus + Microraptor: Langhals mit Federbeinen, weicht aus
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,67 gegen den stärkeren Elternteil.
	Mamenchiraptor = {
		rarity = "Epic",
		hp = 2710,
		attack = 151,
		defense = 144,
		speed = 110,
		special = {
			id = "Federpeitsche",
			name = "Feather Whip",
			description = "Whips with its long feathers and slows the enemy.",
			power = 2.8,
			type = "Slow",
			params = { pct = 0.325, duration = 4 },
		},
		passive = {
			id = "Dodge",
			type = "Dodge",
			description = "Whirls up its feathers and dodges 20% of all normal attacks.",
			params = { chance = 0.2 },
		},
		fact = "Fantasy hybrid of Mamenchisaurus and Microraptor, known for: longneck with feathered legs, dodges. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Jura", "Kreide", "Riese" },
	},
	-- 117. Camarasaurus + Amargasaurus: Stachelmähne, Effekte wirken schwächer
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Selten umgerechnet, HP/A/V auf Faktor ×1,76 gegen den stärkeren Elternteil.
	Camargasaurus = {
		rarity = "Rare",
		hp = 2420,
		attack = 140,
		defense = 149,
		speed = 96,
		special = {
			id = "Dornennicken",
			name = "Thorn Nod",
			description = "Nods with its spiky mane and intimidates, the enemy's attack drops.",
			power = 2.5,
			type = "Weaken",
			params = { stat = "attack", pct = 0.25, duration = 5 },
		},
		passive = {
			id = "Resist",
			type = "Resist",
			description = "Tough: slowing, stuns and bleeding are only half as strong.",
			params = { kinds = { "Slow", "Stun", "Bleed" }, pct = 0.5 },
		},
		fact = "Fantasy hybrid of Camarasaurus and Amargasaurus, known for: spiky mane, effects are weaker on it. Mixed creatures like this never existed in real life.",
		diet = "Pflanzen",
		tags = { "Land", "Jura", "Kreide", "Riese" },
	},
	-- 118. Monolophosaurus + Oviraptor: stolzer Hahn, höhere Krit-Chance
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Selten umgerechnet, HP/A/V auf Faktor ×1,72 gegen den stärkeren Elternteil.
	Monoviraptor = {
		rarity = "Rare",
		hp = 2100,
		attack = 146,
		defense = 119,
		speed = 134,
		special = {
			id = "Hahnenkampf",
			name = "Rooster Fight",
			description = "Jumps high and quickly kicks and pecks twice.",
			power = 2.9,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "Crit",
			type = "Crit",
			description = "Critical hits are 20 percentage points more likely.",
			params = { chanceBonus = 0.2 },
		},
		fact = "Fantasy hybrid of Monolophosaurus and Oviraptor, known for: proud rooster, higher crit chance. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Jura", "Kreide" },
	},
	-- 119. Sinraptor + Psittacosaurus: Papageienschnabel knackt die Abwehr
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,68 gegen den stärkeren Elternteil.
	Psittasinraptor = {
		rarity = "Epic",
		hp = 2340,
		attack = 162,
		defense = 144,
		speed = 123,
		special = {
			id = "Nussknacker",
			name = "Nutcracker",
			description = "Its strong beak cracks the defense like a nut.",
			power = 2.9,
			type = "ArmorPierce",
			params = { pct = 0.5 },
		},
		passive = {
			id = "ArmorPierce",
			type = "ArmorPierce",
			description = "Normal attacks ignore 30% of the enemy's defense.",
			params = { scope = "normal", pct = 0.3 },
		},
		fact = "Fantasy hybrid of Sinraptor and Psittacosaurus, known for: parrot beak cracks the defense. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Jura", "Kreide" },
	},
	-- 120. Yangchuanosaurus + Tapejara: leuchtender Segelkamm senkt die Verteidigung
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,64 gegen den stärkeren Elternteil.
	Yangjara = {
		rarity = "Epic",
		hp = 2400,
		attack = 162,
		defense = 134,
		speed = 116,
		special = {
			id = "Kammsegel",
			name = "Crest Sail",
			description = "Swings its glowing crest and weakens the enemy's attack.",
			power = 2.8,
			type = "Weaken",
			params = { stat = "attack", pct = 0.275, duration = 5 },
		},
		passive = {
			id = "Weaken",
			type = "Weaken",
			description = "While it is on the field, the enemy's defense is lowered by 12%.",
			params = { trigger = "aura", stat = "defense", pct = 0.12 },
		},
		fact = "Fantasy hybrid of Yangchuanosaurus and Tapejara, known for: glowing sail crest lowers the defense. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Jura", "Kreide" },
	},
	-- 121. Archaeopteryx + Protoceratops: vierbeiniger Greif, springt und flattert
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,74 gegen den stärkeren Elternteil.
	Archaeotops = {
		rarity = "Epic",
		hp = 2550,
		attack = 152,
		defense = 142,
		speed = 122,
		special = {
			id = "Fluegelramme",
			name = "Wing Ram",
			description = "Runs off, flaps its wings and rams the enemy.",
			power = 3.2,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "PeriodicStrike",
			type = "PeriodicStrike",
			description = "Every 3rd normal attack is a jump and flying attack with 60% more damage.",
			params = { everyN = 3, mult = 1.6 },
		},
		fact = "Fantasy hybrid of Archaeopteryx and Protoceratops, known for: four-legged griffin, jumps and flutters. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Luft", "Jura", "Kreide" },
	},
	-- 122. Megalosaurus + Iguanodon: Dolchdaumen, Treffer bluten manchmal
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,69 gegen den stärkeren Elternteil.
	Iguanalosaurus = {
		rarity = "Epic",
		hp = 2530,
		attack = 159,
		defense = 159,
		speed = 111,
		special = {
			id = "Dolchdaumen",
			name = "Dagger Thumb",
			description = "Stabs with its thumb daggers, the enemy bleeds.",
			power = 2.9,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 5.5 },
		},
		passive = {
			id = "Bleed",
			type = "Bleed",
			description = "35% chance that a normal attack makes the enemy bleed.",
			params = { trigger = "onHit", kind = "Bleed", pctOfAttackPerSec = 0.05, duration = 3, chance = 0.35 },
		},
		fact = "Fantasy hybrid of Megalosaurus and Iguanodon, known for: dagger thumbs, hits sometimes cause bleeding. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Jura", "Kreide" },
	},
	-- 123. Ceratosaurus + Kosmoceratops: Hornkrone, wütend bei wenig HP
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,66 gegen den stärkeren Elternteil.
	Kosmoceratosaurus = {
		rarity = "Legendary",
		hp = 2700,
		attack = 175,
		defense = 169,
		speed = 115,
		special = {
			id = "Kronenstoss",
			name = "Crown Thrust",
			description = "Lowers its horn crown and thrusts with full force.",
			power = 3.5,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "LowHpRage",
			type = "LowHpRage",
			description = "Below 35% HP: attack +30% and speed +10%.",
			params = { hpThreshold = 0.35, stats = { attack = 0.3, speed = 0.1 } },
		},
		fact = "Fantasy hybrid of Ceratosaurus and Kosmoceratops, known for: horn crown, furious at low HP. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Jura", "Kreide" },
	},
	-- 124. Torvosaurus + Euoplocephalus: Keulenschwanz betäubt manchmal
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,76 gegen den stärkeren Elternteil.
	Torvoplocephalus = {
		rarity = "Legendary",
		hp = 3050,
		attack = 185,
		defense = 179,
		speed = 97,
		special = {
			id = "Abrissbirne",
			name = "Wrecking Ball",
			description = "Swings its club tail like a wrecking ball, the enemy is stunned for a moment.",
			power = 3,
			type = "Stun",
			params = { duration = 1.4 },
		},
		passive = {
			id = "Stun",
			type = "Stun",
			description = "Club tail: 20% chance that a normal attack stuns the enemy for 0.8 seconds.",
			params = { trigger = "onHit", duration = 0.8, chance = 0.2 },
		},
		fact = "Fantasy hybrid of Torvosaurus and Euoplocephalus, known for: club tail sometimes stuns. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Jura", "Kreide", "Riese" },
	},
	-- 125. Mammoth + Gallimimus: Mammut auf Stelzenbeinen, kältefest
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Mythisch umgerechnet, HP/A/V auf Faktor ×1,71 gegen den stärkeren Elternteil.
	Gallimammoth = {
		rarity = "Mythic",
		hp = 3890,
		attack = 181,
		defense = 178,
		speed = 122,
		special = {
			id = "Eisruessel",
			name = "Ice Trunk",
			description = "Runs in and strikes with its cold trunk, the enemy gets slower.",
			power = 3.5,
			type = "Slow",
			params = { pct = 0.375, duration = 4 },
		},
		passive = {
			id = "Resist",
			type = "Resist",
			description = "Cold-proof: can't be slowed.",
			params = { kinds = { "Slow" }, pct = 1 },
		},
		fact = "Fantasy hybrid of Mammoth and Gallimimus, known for: mammoth on stilt legs, cold-proof. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Eiszeit", "Riese" },
	},
	-- 126. Basilosaurus + Castoroides: Wal mit Biberschwanz, heilt im Wasser
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Mythisch umgerechnet, HP/A/V auf Faktor ×1,67 gegen den stärkeren Elternteil.
	Basilocastor = {
		rarity = "Mythic",
		hp = 3770,
		attack = 178,
		defense = 191,
		speed = 119,
		special = {
			id = "Schwanzklatscher",
			name = "Tail Slapper",
			description = "Slaps the enemy with its broad tail, stunning it for a moment.",
			power = 3.4,
			type = "Stun",
			params = { duration = 1.5 },
		},
		passive = {
			id = "Regen",
			type = "Regen",
			description = "In water arenas it heals 2% of its max HP every second.",
			params = { interval = 1, pctMaxHpPerTick = 0.02, arenas = { "Wasser" } },
		},
		fact = "Fantasy hybrid of Basilosaurus and Castoroides, known for: whale with a beaver tail, heals in water. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Wasser", "Eiszeit", "Riese" },
	},
	-- 127. Giganotosaurus + Kairuku: Riesenpinguin, schnell im Wasser
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Mythisch umgerechnet, HP/A/V auf Faktor ×1,77 gegen den stärkeren Elternteil.
	Giganokairuku = {
		rarity = "Mythic",
		hp = 3360,
		attack = 204,
		defense = 166,
		speed = 123,
		special = {
			id = "Bauchrutscher",
			name = "Belly Slide",
			description = "Slides in on its belly and snaps with its giant jaws.",
			power = 3.9,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "ArenaBonus",
			type = "ArenaBonus",
			description = "In water arenas: speed +25% and attack +10%.",
			params = { arenas = { "Wasser" }, stats = { speed = 0.25, attack = 0.1 } },
		},
		fact = "Fantasy hybrid of Giganotosaurus and Kairuku, known for: giant penguin, fast in water. Mixed creatures like this never existed in real life.",
		diet = "Fleisch",
		tags = { "Land", "Wasser", "Kreide", "Eiszeit", "Fleischfresser", "Riese" },
	},
	-- 128. Carcharodontosaurus + Saltasaurus: Land-Hai, starke Spezialfähigkeit
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Mythisch umgerechnet, HP/A/V auf Faktor ×1,72 gegen den stärkeren Elternteil.
	Carcharosalta = {
		rarity = "Mythic",
		hp = 3870,
		attack = 190,
		defense = 179,
		speed = 101,
		special = {
			id = "LandhaiBiss",
			name = "Landhai-Biss",
			description = "Plows in like a shark and bites, the enemy bleeds.",
			power = 3.6,
			type = "Bleed",
			params = { kind = "Bleed", pctOfAttackPerSec = 0.06, duration = 6.5 },
		},
		passive = {
			id = "DamageBonus",
			type = "DamageBonus",
			description = "Shark jaws: its special ability deals 30% more damage.",
			params = { scope = "special", pct = 0.3 },
		},
		fact = "Fantasy hybrid of Carcharodontosaurus and Saltasaurus, known for: land shark, strong special ability. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Riese" },
	},
	-- 129. Dire Bear + Maiasaura: Bärenmutter, heilt das Team nach einem K.O.
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,60 gegen den stärkeren Elternteil.
	Maiabear = {
		rarity = "Legendary",
		hp = 5310,
		attack = 230,
		defense = 198,
		speed = 99,
		special = {
			id = "Mutterpranke",
			name = "Mother's Paw",
			description = "Stands guard, strikes and takes less damage for a moment.",
			power = 3,
			type = "Shield",
			params = { pct = 0.47, duration = 3 },
		},
		passive = {
			id = "OnKOHeal",
			type = "OnKOHeal",
			description = "When it knocks out an enemy, it and its whole team heal 20% of their max HP.",
			params = { trigger = "enemyKO", pctMaxHp = 0.2 },
		},
		fact = "Fantasy hybrid of Dire Bear and Maiasaura, known for: mother bear, heals the team after a knockout. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Eiszeit" },
	},
	-- 130. Direwolf + Deinonychus: Rudeljäger, stärker mit Fleischfressern im Team
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,63 gegen den stärkeren Elternteil.
	Direnychus = {
		rarity = "Legendary",
		hp = 2760,
		attack = 171,
		defense = 144,
		speed = 138,
		special = {
			id = "Sichelrudel",
			name = "Sickle Pack",
			description = "Leaps in and strikes three times with sickle claws and teeth.",
			power = 3.5,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "TeamSynergy",
			type = "TeamSynergy",
			description = "For every other carnivore in the team: attack +6% and speed +6%.",
			params = { requireTags = { "Fleischfresser" }, perMember = { attack = 0.06, speed = 0.06 }, maxMembers = 2 },
		},
		fact = "Fantasy hybrid of Direwolf and Deinonychus, known for: pack hunter, stronger with carnivores in the team. Mixed creatures like this never existed in real life.",
		diet = "Fleisch",
		tags = { "Land", "Kreide", "Eiszeit", "Fleischfresser" },
	},
	-- 131. Argentavis + Baryonyx: Riesenfischer der Lüfte, greift zuerst an
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,73 gegen den stärkeren Elternteil.
	Argentonyx = {
		rarity = "Legendary",
		hp = 2780,
		attack = 180,
		defense = 160,
		speed = 128,
		special = {
			id = "Hakengriff",
			name = "Hook Grip",
			description = "Grabs with its hook claws and tears special energy from the enemy.",
			power = 3.1,
			type = "EnergySteal",
			params = { pct = 0.42 },
		},
		passive = {
			id = "FirstHitBonus",
			type = "FirstHitBonus",
			description = "Always attacks first after entering the field, the first hit deals 25% more damage.",
			params = { mult = 1.25, alwaysFirst = true },
		},
		fact = "Fantasy hybrid of Argentavis and Baryonyx, known for: giant fisher of the skies, attacks first. Mixed creatures like this never existed in real life.",
		diet = "Fleisch",
		tags = { "Land", "Luft", "Kreide", "Eiszeit", "Fleischfresser", "Riese" },
	},
	-- 132. Paraceratherium + Parasaurolophus: hört jede Gefahr früh, trompetet laut
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,69 gegen den stärkeren Elternteil.
	Paracerolophus = {
		rarity = "Legendary",
		hp = 3280,
		attack = 167,
		defense = 169,
		speed = 102,
		special = {
			id = "Posaunenstoss",
			name = "Trombone Blast",
			description = "Trumpets so loudly that the enemy's defense drops.",
			power = 3.1,
			type = "Weaken",
			params = { stat = "defense", pct = 0.3, duration = 5 },
		},
		passive = {
			id = "BlockBonus",
			type = "BlockBonus",
			description = "Enemy specials flash 0.6 seconds earlier.",
			params = { warningExtraSec = 0.6 },
		},
		fact = "Fantasy hybrid of Paraceratherium and Parasaurolophus, known for: hears every danger early, trumpets loudly. Mixed creatures like this never existed in real life.",
		diet = "Pflanzen",
		tags = { "Land", "Kreide", "Eiszeit", "Riese" },
	},
	-- 133. Yutyrannus + Woolly Rhino: Schneetyrann, rammt mit dem Riesenhorn
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,65 gegen den stärkeren Elternteil.
	Yutyrhino = {
		rarity = "Legendary",
		hp = 2790,
		attack = 169,
		defense = 184,
		speed = 105,
		special = {
			id = "Schneepflug",
			name = "Snow Plow",
			description = "Plows through any defense with its giant horn first.",
			power = 3.2,
			type = "ArmorPierce",
			params = { pct = 0.55 },
		},
		passive = {
			id = "PeriodicStrike",
			type = "PeriodicStrike",
			description = "Every 3rd normal attack is a fast horn attack with 60% more damage.",
			params = { everyN = 3, mult = 1.6 },
		},
		fact = "Fantasy hybrid of Yutyrannus and Woolly Rhino, known for: snow tyrant, rams with its giant horn. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Eiszeit", "Riese" },
	},
	-- 134. Tarbosaurus + Daeodon: wilder Keiler, wird bei Treffern wütender
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,75 gegen den stärkeren Elternteil.
	Tarbodaeon = {
		rarity = "Legendary",
		hp = 3040,
		attack = 185,
		defense = 170,
		speed = 106,
		special = {
			id = "Keilerwut",
			name = "Boar Rage",
			description = "Scrapes and snorts and attacks much harder for a short time.",
			power = 3,
			type = "Buff",
			params = { stat = "attack", pct = 0.32, duration = 6 },
		},
		passive = {
			id = "Stacking",
			type = "Stacking",
			description = "Every hit taken raises its attack by 3% (up to 10 times).",
			params = { trigger = "onHitTaken", stats = { attack = 0.03 }, maxStacks = 10 },
		},
		fact = "Fantasy hybrid of Tarbosaurus and Daeodon, known for: wild boar, gets angrier when hit. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Eiszeit", "Riese" },
	},
	-- 135. Daspletosaurus + Chalicotherium: lange Hakenarme, viel Schaden
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,71 gegen den stärkeren Elternteil.
	Daspletotherium = {
		rarity = "Legendary",
		hp = 3170,
		attack = 176,
		defense = 165,
		speed = 96,
		special = {
			id = "Hakenhieb",
			name = "Hook Punch",
			description = "Strikes first with its left, then with its right hook arm.",
			power = 3.5,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "DamageBonus",
			type = "DamageBonus",
			description = "Giant claws: all attacks deal 20% more damage.",
			params = { scope = "all", pct = 0.2 },
		},
		fact = "Fantasy hybrid of Daspletosaurus and Chalicotherium, known for: long hook arms, lots of damage. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Eiszeit", "Riese" },
	},
	-- 136. Acrocanthosaurus + Corythosaurus: Helm und Segel, blockt mehr Schaden ab
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,66 gegen den stärkeren Elternteil.
	Acrorythosaurus = {
		rarity = "Legendary",
		hp = 2840,
		attack = 171,
		defense = 175,
		speed = 112,
		special = {
			id = "HelmbuschRuf",
			name = "Helmbusch-Ruf",
			description = "Raises its helmet and sail and intimidates, the enemy's attack drops.",
			power = 3.1,
			type = "Weaken",
			params = { stat = "attack", pct = 0.3, duration = 5 },
		},
		passive = {
			id = "BlockBonus",
			type = "BlockBonus",
			description = "Blocking stops 70% of the damage instead of 50%.",
			params = { blockReduction = 0.7 },
		},
		fact = "Fantasy hybrid of Acrocanthosaurus and Corythosaurus, known for: helmet and sail, blocks more damage. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Riese" },
	},
	-- 137. Argentinosaurus + Doedicurus: wandernde Festung, wird immer härter
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,77 gegen den stärkeren Elternteil.
	Argentidurus = {
		rarity = "Legendary",
		hp = 3480,
		attack = 161,
		defense = 183,
		speed = 95,
		special = {
			id = "Morgenstern",
			name = "Morning Star",
			description = "Swings its spiked tail like a morning star, the enemy is stunned for a moment.",
			power = 3,
			type = "Stun",
			params = { duration = 1.4 },
		},
		passive = {
			id = "Stacking",
			type = "Stacking",
			description = "Every 5 seconds its defense rises by 4% (up to 10 times).",
			params = { trigger = "time", interval = 5, stats = { defense = 0.04 }, maxStacks = 10 },
		},
		fact = "Fantasy hybrid of Argentinosaurus and Doedicurus, known for: walking fortress, gets tougher and tougher. Mixed creatures like this never existed in real life.",
		diet = "Pflanzen",
		tags = { "Land", "Kreide", "Eiszeit", "Riese" },
	},
	-- 138. Deinosuchus + Troodon: Sprint-Krokodil mit Nachtaugen
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,72 gegen den stärkeren Elternteil.
	Troodosuchus = {
		rarity = "Legendary",
		hp = 2750,
		attack = 182,
		defense = 154,
		speed = 124,
		special = {
			id = "Nachtjagd",
			name = "Night Hunt",
			description = "Sees everything in the dark, sprints off and snaps.",
			power = 3.5,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "Crit",
			type = "Crit",
			description = "Critical hits are 20 percentage points more likely.",
			params = { chanceBonus = 0.2 },
		},
		fact = "Fantasy hybrid of Deinosuchus and Troodon, known for: sprinting crocodile with night eyes. Mixed creatures like this never existed in real life.",
		diet = "Fleisch",
		tags = { "Land", "Wasser", "Kreide", "Eiszeit", "Fleischfresser", "Riese" },
	},
	-- 139. Suchomimus + Styracosaurus: Stachelsonne, stark gegen Wasser-Dinos
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Selten umgerechnet, HP/A/V auf Faktor ×1,68 gegen den stärkeren Elternteil.
	Styracomimus = {
		rarity = "Rare",
		hp = 2070,
		attack = 158,
		defense = 140,
		speed = 102,
		special = {
			id = "Sonnenstachel",
			name = "Sun Spike",
			description = "Thrusts its ring of spikes and long snout through the defense.",
			power = 2.6,
			type = "ArmorPierce",
			params = { pct = 0.45 },
		},
		passive = {
			id = "TypeBonus",
			type = "TypeBonus",
			description = "Deals 30% more damage to water dinos.",
			params = { vsTags = { "Wasser" }, damagePct = 0.3 },
		},
		fact = "Fantasy hybrid of Suchomimus and Styracosaurus, known for: spiky sun, strong against water dinos. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Wasser", "Kreide", "Riese" },
	},
	-- 140. Majungasaurus + Procoptodon: hüpfender Boxer, schlägt oft doppelt
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Selten umgerechnet, HP/A/V auf Faktor ×1,63 gegen den stärkeren Elternteil.
	Majungodon = {
		rarity = "Rare",
		hp = 2150,
		attack = 143,
		defense = 125,
		speed = 118,
		special = {
			id = "Huepfkonter",
			name = "Hop Counter",
			description = "Hops in, boxes and bites right after.",
			power = 2.9,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "MultiHit",
			type = "MultiHit",
			description = "35% chance of a double strike: two hits for 75% damage each.",
			params = { scope = "normal", hits = 2, multEach = 0.75, chance = 0.35 },
		},
		fact = "Fantasy hybrid of Majungasaurus and Procoptodon, known for: hopping boxer, often hits twice. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Eiszeit" },
	},
	-- 141. Albertosaurus + Carnotaurus: Kampfstier, erster Treffer doppelt
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,73 gegen den stärkeren Elternteil.
	Albertotaurus = {
		rarity = "Epic",
		hp = 2510,
		attack = 156,
		defense = 136,
		speed = 133,
		special = {
			id = "Stierlauf",
			name = "Bull Run",
			description = "Scrapes its foot and charges with lowered horns.",
			power = 3.2,
			type = "Strike",
			params = {},
		},
		passive = {
			id = "FirstHitBonus",
			type = "FirstHitBonus",
			description = "Its first normal attack after entering the field deals double damage.",
			params = { mult = 2 },
		},
		fact = "Fantasy hybrid of Albertosaurus and Carnotaurus, known for: fighting bull, double first hit. Mixed creatures like this never existed in real life.",
		diet = "Fleisch",
		tags = { "Land", "Kreide", "Fleischfresser", "Riese" },
	},
	-- 142. Kronosaurus + Kentrosaurus: schwimmender Seeigel, wirft Schaden zurück
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,70 gegen den stärkeren Elternteil.
	Kronokentrus = {
		rarity = "Epic",
		hp = 2130,
		attack = 186,
		defense = 146,
		speed = 101,
		special = {
			id = "Speerflut",
			name = "Spear Flood",
			description = "Whirls through the water and hits three times with its long spikes.",
			power = 3.2,
			type = "MultiHit",
			params = { hits = 3 },
		},
		passive = {
			id = "Reflect",
			type = "Reflect",
			description = "Reflects 15% of the damage taken back at the attacker.",
			params = { trigger = "any", pct = 0.15 },
		},
		fact = "Fantasy hybrid of Kronosaurus and Kentrosaurus, known for: swimming sea urchin, reflects damage. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Wasser", "Jura", "Kreide", "Riese" },
	},
	-- 143. Sarcosuchus + Edmontosaurus: Löffelschnabel, Treffer verlangsamen
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,66 gegen den stärkeren Elternteil.
	Edmontosuchus = {
		rarity = "Epic",
		hp = 2920,
		attack = 139,
		defense = 179,
		speed = 93,
		special = {
			id = "Schlammschaufel",
			name = "Mud Shovel",
			description = "Shovels a load of mud at the enemy, which gets slower.",
			power = 2.8,
			type = "Slow",
			params = { pct = 0.325, duration = 4 },
		},
		passive = {
			id = "Slow",
			type = "Slow",
			description = "Every normal attack slows the enemy by 10% for 2 seconds.",
			params = { trigger = "onHit", pct = 0.1, duration = 2, chance = 1 },
		},
		fact = "Fantasy hybrid of Sarcosuchus and Edmontosaurus, known for: spoon bill, hits slow the enemy. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Wasser", "Kreide", "Eiszeit", "Riese" },
	},
	-- 144. Dreadnoughtus + Pachyrhinosaurus: lebender Rammbock, viel HP und Verteidigung
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,76 gegen den stärkeren Elternteil.
	Dreadnorhinus = {
		rarity = "Epic",
		hp = 2830,
		attack = 131,
		defense = 162,
		speed = 90,
		special = {
			id = "Ambossramme",
			name = "Anvil Ram",
			description = "Rams with its bony boss, the enemy is stunned for a moment.",
			power = 2.7,
			type = "Stun",
			params = { duration = 1.3 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "HP +15% and defense +20%.",
			params = { stats = { hp = 0.15, defense = 0.2 } },
		},
		fact = "Fantasy hybrid of Dreadnoughtus and Pachyrhinosaurus, known for: living battering ram, lots of HP and defense. Mixed creatures like this never existed in real life.",
		diet = "Pflanzen",
		tags = { "Land", "Kreide", "Eiszeit", "Riese" },
	},
	-- 145. Mapusaurus + Gigantopithecus: Riesenaffe mit Raubkiefer, starke Fäuste
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,71 gegen den stärkeren Elternteil.
	Mapupithecus = {
		rarity = "Legendary",
		hp = 2410,
		attack = 171,
		defense = 155,
		speed = 107,
		special = {
			id = "Faustbeben",
			name = "Fist Quake",
			description = "Hammers the ground with both fists, the enemy is stunned for a moment.",
			power = 3,
			type = "Stun",
			params = { duration = 1.4 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Defense +20% and attack +15%.",
			params = { stats = { attack = 0.15, defense = 0.2 } },
		},
		fact = "Fantasy hybrid of Mapusaurus and Gigantopithecus, known for: giant ape with a predator's jaw, strong fists. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Eiszeit", "Riese" },
	},
	-- 146. Andrewsarchus + Quetzalcoatlus: Flügel-Wolf, stiehlt Spezial-Energie
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Legendär umgerechnet, HP/A/V auf Faktor ×1,67 gegen den stärkeren Elternteil.
	Quetzarchus = {
		rarity = "Legendary",
		hp = 2570,
		attack = 193,
		defense = 167,
		speed = 106,
		special = {
			id = "Heulsturz",
			name = "Howl Dive",
			description = "Howls, dives down and robs the enemy of special energy.",
			power = 3.1,
			type = "EnergySteal",
			params = { pct = 0.42 },
		},
		passive = {
			id = "EnergySteal",
			type = "EnergySteal",
			description = "Every normal attack steals 8% of the enemy's special charge.",
			params = { trigger = "onHit", pct = 0.08 },
		},
		fact = "Fantasy hybrid of Andrewsarchus and Quetzalcoatlus, known for: winged wolf, steals special energy. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Luft", "Kreide", "Eiszeit", "Riese" },
	},
	-- 147. Cryolophosaurus + Sabertooth: Eiskatze, bremst Gegner mit Kälte
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Mythisch umgerechnet, HP/A/V auf Faktor ×1,56 gegen den stärkeren Elternteil.
	Cryolosaber = {
		rarity = "Mythic",
		hp = 5490,
		attack = 231,
		defense = 204,
		speed = 109,
		special = {
			id = "Eiszapfenbiss",
			name = "Icicle Bite",
			description = "Bites with ice-cold saber teeth, the enemy is slowed heavily.",
			power = 3.5,
			type = "Slow",
			params = { pct = 0.375, duration = 4 },
		},
		passive = {
			id = "Slow",
			type = "Slow",
			description = "While it is on the field, the enemy's speed is lowered by 12%.",
			params = { trigger = "aura", pct = 0.12 },
		},
		fact = "Fantasy hybrid of Cryolophosaurus and Sabertooth, known for: ice cat, slows enemies with cold. Mixed creatures like this never existed in real life.",
		diet = "Fleisch",
		tags = { "Land", "Eiszeit", "Fleischfresser" },
	},
	-- 148. Deinocheirus + Dodo: kugelrund mit Riesenpranken, heilt sich
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,73 gegen den stärkeren Elternteil.
	Dodocheirus = {
		rarity = "Epic",
		hp = 3030,
		attack = 149,
		defense = 170,
		speed = 100,
		special = {
			id = "Federkuscheln",
			name = "Feather Cuddle",
			description = "Fluffs up, cuddles in and heals.",
			power = 2.6,
			type = "Heal",
			params = { pctMaxHp = 0.145 },
		},
		passive = {
			id = "Regen",
			type = "Regen",
			description = "Every 10 seconds it heals 5% of its max HP.",
			params = { interval = 10, pctMaxHpPerTick = 0.05 },
		},
		fact = "Fantasy hybrid of Deinocheirus and Dodo, known for: round as a ball with giant paws, heals itself. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Kreide", "Eiszeit", "Riese" },
	},
	-- 149. Plesiosaurus + Eoraptor: Wasserläufer mit Paddeln, sehr flink
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Episch umgerechnet, HP/A/V auf Faktor ×1,68 gegen den stärkeren Elternteil.
	Plesioraptor = {
		rarity = "Epic",
		hp = 2110,
		attack = 149,
		defense = 134,
		speed = 121,
		special = {
			id = "Paddelwirbel",
			name = "Paddle Whirl",
			description = "Whirls around and slaps twice with its paddles.",
			power = 3.2,
			type = "MultiHit",
			params = { hits = 2 },
		},
		passive = {
			id = "StatBonus",
			type = "StatBonus",
			description = "Speed +15% and attack +10%.",
			params = { stats = { speed = 0.15, attack = 0.1 } },
		},
		fact = "Fantasy hybrid of Plesiosaurus and Eoraptor, known for: water runner with paddles, very nimble. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Wasser", "Trias", "Jura" },
	},
	-- 150. Beelzebufo + Stegosaurus: Giftkröte mit Plattenkamm, vergiftet oft
	-- 19.12.2026: neu (Hybride 101-150). Vorlage = Mittel beider Eltern auf Mythisch umgerechnet, HP/A/V auf Faktor ×1,64 gegen den stärkeren Elternteil.
	Stegobufo = {
		rarity = "Mythic",
		hp = 3360,
		attack = 200,
		defense = 177,
		speed = 109,
		special = {
			id = "Kroetenhagel",
			name = "Toad Hail",
			description = "Jumps high and sprays venom on landing that lasts for a long time.",
			power = 3.6,
			type = "Bleed",
			params = { kind = "Poison", pctOfAttackPerSec = 0.06, duration = 6.5 },
		},
		passive = {
			id = "Bleed",
			type = "Bleed",
			description = "35% chance that a normal attack poisons the enemy.",
			params = { trigger = "onHit", kind = "Poison", pctOfAttackPerSec = 0.05, duration = 3, chance = 0.35 },
		},
		fact = "Fantasy hybrid of Beelzebufo and Stegosaurus, known for: poison toad with a plated crest, poisons often. Mixed creatures like this never existed in real life.",
		diet = "Allesfresser",
		tags = { "Land", "Jura", "Kreide" },
	},
}

return HybridStats
