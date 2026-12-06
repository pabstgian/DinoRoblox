--!strict
-- AUTOMATISCH ERZEUGT (Agent 2, Stats & Fakten). Werte hier anpassen; Begründungen in docs/balancing.md.

-- Endliche Liste aller Effekt-Typen, die das Kampfsystem umsetzen muss.
-- usage: "Special" = aktive Spezialfähigkeit (special.type), "Passive" = Hybrid-Passiv (passive.id).
-- Gemeinsame Regeln:
--   * Normaler Treffer: Schaden = A * A / (A + D)  (A = Angriff Angreifer, D = Verteidigung Ziel), siehe Balance.normalHitDamage.
--   * Spezial: Schaden = power * normaler Treffer * Kombo-Faktor (Mittel der Kreis-Bewertungen aus Config.Battle.ratings);
--     geblockt: * (1 - Config.Battle.block.damageReduction).
--   * Prozentwerte sind Anteile (0.25 = 25 %). Gleiche Effekte stapeln nicht, der stärkere zählt.
--   * trigger 'onHit' = bei normalen Angriffen; 'aura' = solange der Nutzer auf dem Feld steht.

local Types = require(script.Parent.Types)

local SpecialTypes: { [string]: Types.SpecialTypeInfo } = {
	Strike = {
		usage = { "Special" },
		description = "Reiner Schadenstreffer. Schaden = power × Schaden eines normalen Treffers × Kombo-Faktor.",
		params = {},
	},
	Heal = {
		usage = { "Special" },
		description = "Treffer mit power, danach heilt sich der Nutzer um pctMaxHp seiner maximalen HP (nie über das Maximum).",
		params = {
			pctMaxHp = "Anteil der max. HP, 0.10–0.20",
		},
	},
	Shield = {
		usage = { "Special" },
		description = "Treffer mit power, danach nimmt der Nutzer für duration Sekunden pct weniger Schaden (gilt auch gegen Spezials, stapelt nicht mit sich selbst).",
		params = {
			pct = "Schadensreduktion, 0.35–0.55",
			duration = "Sekunden, 3",
		},
	},
	Buff = {
		usage = { "Special" },
		description = "Treffer mit power, danach steigt ein eigener Wert für duration Sekunden um pct.",
		params = {
			stat = "'attack' | 'defense' | 'speed'",
			pct = "Erhöhung, 0.20–0.40",
			duration = "Sekunden, 6",
		},
	},
	MultiHit = {
		usage = { "Special", "Passive" },
		description = "Spezial: power wird gleichmässig auf hits Einzeltreffer verteilt (Kombo-Faktor gilt für alle). Passiv: mit Wahrscheinlichkeit chance trifft ein Angriff des Bereichs scope hits-mal mit je multEach des normalen Schadens.",
		params = {
			hits = "Anzahl Treffer, 2–5",
			scope = "nur Passiv: 'normal' | 'special'",
			multEach = "nur Passiv: Schadensfaktor je Treffer",
			chance = "nur Passiv: 0–1",
		},
	},
	ArmorPierce = {
		usage = { "Special", "Passive" },
		description = "Ignoriert pct der gegnerischen Verteidigung. Spezial: nur für diesen Treffer. Passiv: für alle Angriffe im Bereich scope.",
		params = {
			pct = "ignorierter Anteil der Verteidigung, 0.30–0.65",
			scope = "nur Passiv: 'all' | 'normal' | 'special'",
		},
	},
	Bleed = {
		usage = { "Special", "Passive" },
		description = "Schaden über Zeit: jede Sekunde pctOfAttackPerSec × Angriff des Verursachers, ignoriert Verteidigung, für duration Sekunden. Erneutes Auslösen frischt die Dauer auf (kein Stapeln). Spezial: nach dem Treffer. Passiv: bei trigger mit Wahrscheinlichkeit chance.",
		params = {
			kind = "'Bleed' | 'Poison' | 'Burn' (nur Optik/Text)",
			pctOfAttackPerSec = "0.05–0.08",
			duration = "Sekunden, 3–7",
			trigger = "nur Passiv: 'onHit'",
			chance = "nur Passiv: 0–1",
		},
	},
	Stun = {
		usage = { "Special", "Passive" },
		description = "Betäubt den Gegner für duration Sekunden: keine normalen Angriffe, die Spezial-Ladung pausiert. Blocken bleibt möglich. Danach 3 Sekunden Immunität gegen erneute Betäubung.",
		params = {
			duration = "Sekunden, 0.8–1.6",
			trigger = "nur Passiv: 'onHit'",
			chance = "nur Passiv: 0–1",
		},
	},
	Slow = {
		usage = { "Special", "Passive" },
		description = "Senkt das Tempo des Gegners um pct. Spezial/onHit: für duration Sekunden (kein Stapeln, stärkster Wert gilt). aura: solange der Nutzer auf dem Feld steht.",
		params = {
			pct = "0.10–0.40",
			duration = "Sekunden (nicht bei aura)",
			trigger = "nur Passiv: 'onHit' | 'aura'",
			chance = "nur Passiv bei onHit: 0–1",
		},
	},
	Weaken = {
		usage = { "Special", "Passive" },
		description = "Senkt einen Wert des Gegners (stat) um pct. Spezial: für duration Sekunden. aura: solange der Nutzer auf dem Feld steht.",
		params = {
			stat = "'attack' | 'defense'",
			pct = "0.10–0.40",
			duration = "Sekunden (nicht bei aura)",
			trigger = "nur Passiv: 'onHit' | 'aura'",
			chance = "nur Passiv bei onHit: 0–1",
		},
	},
	EnergySteal = {
		usage = { "Special", "Passive" },
		description = "Der Gegner verliert pct seiner Spezial-Ladung (Anteil der vollen Leiste), der Nutzer erhält dieselbe Menge.",
		params = {
			pct = "Anteil der vollen Ladung, Spezial 0.30–0.50, Passiv 0.05–0.10",
			trigger = "nur Passiv: 'onHit'",
		},
	},
	StatBonus = {
		usage = { "Passive" },
		description = "Dauerhafte prozentuale Änderung der Werte (auch negativ) während des ganzen Kampfes.",
		params = {
			stats = "Tabelle { hp?, attack?, defense?, speed? } mit Anteilen, z.B. { attack = 0.15 }",
		},
	},
	FirstHitBonus = {
		usage = { "Passive" },
		description = "Der erste normale Angriff nach dem Betreten des Feldes macht mult-fachen Schaden. alwaysFirst = true: dieser Angriff kommt sofort, vor dem ersten Angriff des Gegners.",
		params = {
			mult = "Schadensfaktor, 1.25–2.5",
			alwaysFirst = "optional, boolean",
		},
	},
	ArenaBonus = {
		usage = { "Passive" },
		description = "Werte-Bonus, wenn die Kampf-Arena einen der genannten Arena-Typen hat.",
		params = {
			arenas = "Liste von Arena-Typen, z.B. { 'Wasser' }",
			stats = "Tabelle { hp?, attack?, defense?, speed? }",
		},
	},
	TypeBonus = {
		usage = { "Passive" },
		description = "Mehr Schaden gegen Gegner, die mindestens einen der Tags in vsTags haben (Dino-Tags, z.B. 'Wasser', 'Trias').",
		params = {
			vsTags = "Liste von Tags",
			damagePct = "Schadensbonus, 0.30–0.35",
		},
	},
	TeamSynergy = {
		usage = { "Passive" },
		description = "Bonus für jedes ANDERE Team-Mitglied, das ALLE Tags in requireTags hat (höchstens maxMembers zählen). Gilt den ganzen Kampf.",
		params = {
			requireTags = "Liste von Tags, alle müssen passen",
			perMember = "Tabelle { hp?, attack?, defense?, speed? } pro passendem Mitglied",
			maxMembers = "2",
		},
	},
	TeamBuff = {
		usage = { "Passive" },
		description = "Wenn der Nutzer das Feld betritt, erhält das ganze eigene Team (auch spätere Dinos) für den Rest des Kampfes den Bonus. Derselbe Hybrid-Typ zählt nur einmal.",
		params = {
			stats = "Tabelle { attack?, defense? }",
		},
	},
	Dodge = {
		usage = { "Passive" },
		description = "Wahrscheinlichkeit, einem normalen Angriff komplett auszuweichen. Spezialfähigkeiten können nicht ausgewichen werden (dort zählt das Blocken).",
		params = {
			chance = "0.20–0.30",
		},
	},
	Crit = {
		usage = { "Passive" },
		description = "Erhöht die Krit-Chance (Grundwert siehe Balance.Battle.baseCritChance) um chanceBonus.",
		params = {
			chanceBonus = "0.20",
		},
	},
	PeriodicStrike = {
		usage = { "Passive" },
		description = "Jeder everyN-te normale Angriff ist ein Sonderangriff mit mult-fachem Schaden.",
		params = {
			everyN = "3–4",
			mult = "1.6–2.0",
		},
	},
	DamageBonus = {
		usage = { "Passive" },
		description = "Mehr Schaden im Bereich scope.",
		params = {
			scope = "'normal' | 'special' | 'all'",
			pct = "0.20–0.30",
		},
	},
	Reflect = {
		usage = { "Passive" },
		description = "Rückschaden: der Angreifer erhält pct des Schadens, den der Nutzer erleidet (nach Verteidigung). trigger 'normal' = nur bei normalen Angriffen, 'any' = auch bei Spezials. Rückschaden kann nicht reflektiert werden. Gegner mit Ranged lösen keinen Rückschaden aus.",
		params = {
			trigger = "'normal' | 'any'",
			pct = "0.10–0.25",
		},
	},
	LowHpRage = {
		usage = { "Passive" },
		description = "Sobald die HP unter hpThreshold der max. HP fallen, gelten die Boni (bleiben bis zum K.O.).",
		params = {
			hpThreshold = "Anteil, 0.35",
			stats = "Tabelle { attack?, speed?, defense? }",
		},
	},
	ChargeSpeed = {
		usage = { "Passive" },
		description = "Die Spezial-Ladung füllt sich pct schneller (Ladezeit / (1 + pct)).",
		params = {
			pct = "0.25",
		},
	},
	Regen = {
		usage = { "Passive" },
		description = "Heilt alle interval Sekunden pctMaxHpPerTick der max. HP. Mit arenas nur in diesen Arena-Typen.",
		params = {
			pctMaxHpPerTick = "0.01–0.06",
			interval = "Sekunden, 1–10",
			arenas = "optional, Liste von Arena-Typen",
		},
	},
	Stacking = {
		usage = { "Passive" },
		description = "Ein Wert steigt im Kampf schrittweise: trigger 'time' alle interval Sekunden, 'onHitTaken' bei jedem erlittenen Treffer. Höchstens maxStacks Stufen, gilt bis zum K.O.",
		params = {
			trigger = "'time' | 'onHitTaken'",
			interval = "Sekunden (nur bei time)",
			stats = "Tabelle pro Stufe, z.B. { defense = 0.04 }",
			maxStacks = "10",
		},
	},
	BlockBonus = {
		usage = { "Passive" },
		description = "Verbessert das Blocken: blockReduction ersetzt die normale Block-Reduktion (Standard 0.5), warningExtraSec verlängert die rote Vorwarnung vor gegnerischen Spezials.",
		params = {
			blockReduction = "optional, z.B. 0.70",
			warningExtraSec = "optional, Sekunden, z.B. 0.6",
		},
	},
	ComboAssist = {
		usage = { "Passive" },
		description = "Die Treffer-Fenster der Kombo-Kreise sind um windowPct grösser (leichter zu treffen). Die Kreis-Anzahl bleibt gleich.",
		params = {
			windowPct = "0.30",
		},
	},
	Resist = {
		usage = { "Passive" },
		description = "Widerstand gegen bestimmte Effekte: 'Slow' (Tempo-Senkung), 'Stun', 'Bleed', 'Weaken' werden um pct abgeschwächt (1.0 = immun). 'Crit': der Extraschaden kritischer Treffer gegen den Nutzer sinkt um pct.",
		params = {
			kinds = "Liste aus 'Slow' | 'Stun' | 'Bleed' | 'Weaken' | 'Crit'",
			pct = "0.5–1.0",
		},
	},
	OnKOHeal = {
		usage = { "Passive" },
		description = "Wenn der Nutzer einen Gegner K.O. schlägt, heilen der Nutzer und alle lebenden Dinos seines Teams pctMaxHp ihrer max. HP.",
		params = {
			trigger = "'enemyKO'",
			pctMaxHp = "0.25",
		},
	},
	Ranged = {
		usage = { "Passive" },
		description = "Fernangriff: beim Betreten des Feldes sofort ein freier normaler Angriff mit openingHitMult, und seine Angriffe lösen keinen Rückschaden (Reflect) aus.",
		params = {
			openingHitMult = "Schadensfaktor des Eröffnungstreffers, 1.0",
			ignoresReflect = "boolean",
		},
	},
}

return SpecialTypes
