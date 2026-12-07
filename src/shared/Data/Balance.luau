--!strict
-- Balancing-Regeln von Agent 2 (Stats & Fakten). Nach diesen Regeln wurden alle Basiswerte erzeugt.
-- Die Kampf-Konstanten unter Balance.Battle sind EMPFEHLUNGEN für das Kampfsystem (Agent 16);
-- wenn die Config von Agent 1 eigene Werte hat, gelten diese. Begründungen: docs/balancing.md.

local Types = require(script.Parent.Types)

local Balance = {}

Balance.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }

-- Faktor auf Angriff und Verteidigung je Seltenheit (Grundlage der Basiswerte, Level 1).
Balance.StatMultiplier = { Common = 1, Uncommon = 1.1, Rare = 1.21, Epic = 1.33, Legendary = 1.46, Mythic = 1.61, Secret = 1.77 } :: { [string]: number }

-- HP bekommen zusätzlich diesen Faktor (seltene Dinos haben stärkere Spezials; so bleibt die Kampfdauer gleich).
Balance.HpRarityFactor = { Common = 1, Uncommon = 1.07, Rare = 1.142, Epic = 1.167, Legendary = 1.238, Mythic = 1.326, Secret = 1.371 } :: { [string]: number }

-- Tempo steigt pro Seltenheitsstufe nur um wenige Punkte (Tempo skaliert nicht mit dem Level).
Balance.SpeedPerRarityStep = 3

-- HP eines ausgewogenen Gewöhnlich-Dinos auf Level 1 (Bezugswert: Angriff 100, Verteidigung 100, Tempo 100).
Balance.ReferenceHp = 1350

-- Kampfwert-Ziel der Hybride relativ zu einem normalen Dino gleicher Seltenheit (die nächste Seltenheitsstufe liegt bei ca. 1.12–1.19).
Balance.HybridRatingTarget = { statBonus = 1.1, mechanic = 1.05 }

-- Spezial-Stärke. Ladezeiten und Kreis-Anzahl stehen in der Config (Rarities.specialChargeSeconds / comboCircles);
-- die Werte hier wurden auf diese Config abgestimmt (5/5/5.5/6/6.5/7/8 s, 3/3/4/4/5/6/7 Kreise,
-- Battle.autoAttackIntervalSeconds 1.8, Kombo-Faktoren 1.0/0.65/0.25, Super 2.5x).
Balance.Special = {
	-- Grundstärke (power) eines reinen Strike je Seltenheit; Effekt-Typen kosten etwas Stärke (typeCost).
	basePower = { Common = 2.2, Uncommon = 2.5, Rare = 2.8, Epic = 3.1, Legendary = 3.4, Mythic = 3.8, Secret = 4.2 } :: { [string]: number },
	typeCost = { Strike = 0, MultiHit = 0, ArmorPierce = 0.3, Bleed = 0.3, Stun = 0.5, Slow = 0.4, Weaken = 0.4, Heal = 0.6, Shield = 0.5, Buff = 0.5, EnergySteal = 0.4 } :: { [string]: number },
	hybridPowerBonus = 0.1,
}

-- Ergänzende Empfehlungen für das Kampfsystem, die NICHT in der Config stehen (offene Werte, siehe docs/balancing.md).
Balance.Battle = {
	minAttackInterval = 0.8, -- Untergrenze für den Angriffstakt (Sekunden)
	maxAttackInterval = 3.0, -- Obergrenze
	baseCritChance = 0.05,
	critMultiplier = 1.5,
	stunImmunitySec = 3, -- nach einer Betäubung so lange keine neue
	arenaTypes = { "Land", "Wasser", "Luft" }, -- für ArenaBonus/Regen; ein Typ pro Kampf
}

-- Level-Skalierung: HP, Angriff und Verteidigung wachsen linear um 0,5 % des Level-1-Werts pro Level.
-- Level 1 = x1.00, Level 10 = x1.045, Level 100 = x1.495, Level 500 = x3.495, Level 999 = x5.99. Tempo bleibt gleich.
-- Fehler-Runde 07.12.2026: 0.02 -> 0.005 (docs/balancing.md 13.2, Befund 6). Bei 0.02 wirkte das Level bis x20.96
-- und die Seltenheit nur bis x2.18: Ein neuer Legendär brauchte beim Normalspieler Level 193, bis er mithielt.
-- Jetzt ist Legendär Level 1 so stark wie Gewöhnlich Level 137.
Balance.Level = {
	max = 999,
	perLevel = 0.005,
	speedScales = false,
}

function Balance.levelMultiplier(level: number): number
	local l = math.clamp(math.floor(level), 1, Balance.Level.max)
	return 1 + Balance.Level.perLevel * (l - 1)
end

-- Kampfwerte eines Dinos auf einem Level (stats = Basiswerte auf Level 1).
function Balance.statsAtLevel(stats: Types.Stats, level: number): Types.Stats
	local m = Balance.levelMultiplier(level)
	return {
		hp = math.floor(stats.hp * m + 0.5),
		attack = math.floor(stats.attack * m + 0.5),
		defense = math.floor(stats.defense * m + 0.5),
		speed = stats.speed,
	}
end

-- Sekunden zwischen zwei normalen Angriffen. baseInterval = Config.Battle.autoAttackIntervalSeconds (Tempo 100).
function Balance.attackInterval(speed: number, baseInterval: number): number
	local b = Balance.Battle
	return math.clamp(baseInterval * 100 / math.max(speed, 1), b.minAttackInterval, b.maxAttackInterval)
end

-- Schaden eines normalen Treffers (vor Krit, Boni und Block). Skaliert sauber mit dem Level,
-- weil Angriff und Verteidigung gleich wachsen.
function Balance.normalHitDamage(attack: number, defense: number): number
	if attack <= 0 then
		return 0
	end
	return attack * attack / (attack + math.max(defense, 0))
end

-- Offener Wert (Empfehlung): Varianten sind laut Prompt Teil des Stärkewerts. Vorschlag: kleiner Bonus auf
-- HP/Angriff/Verteidigung. Wenn Varianten rein optisch bleiben sollen, alle Werte auf 0 setzen.
Balance.VariantStatBonus = { None = 0, Gold = 0.02, Diamond = 0.04, Shadow = 0.06, Neon = 0.08, Galaxy = 0.10, Rainbow = 0.12 } :: { [string]: number }

-- Hybride liegen im Kampfwert ca. 5–10 % über normalen Dinos gleicher Seltenheit (≈ +4 % im Stärkewert).
Balance.HybridStrengthFactor = 1.04

-- Stärke-Gleichwert je Seltenheit (aus dem Kampfmodell berechnet): ein Dino dieser Seltenheit auf Level 1 ist
-- im Duell so stark wie ein Gewöhnlich-Dino mit diesem Level-Faktor (Legendär 1.68 ≈ Gewöhnlich Level 137 bei perLevel 0.005).
Balance.RarityStrength = { Common = 1, Uncommon = 1.151, Rare = 1.322, Epic = 1.474, Legendary = 1.683, Mythic = 1.943, Secret = 2.184 } :: { [string]: number }

-- Vorschlag für den versteckten Stärkewert eines Dinos (Matchmaking, Agent 24). Proportional zur echten
-- Kampfstärke, daher bedeutet 500 gegen 501 wirklich nur 0,2 % Unterschied. Team-Stärke = Summe der 3 Dinos.
function Balance.strengthValue(rarity: string, level: number, isHybrid: boolean, variant: string?): number
	local r = Balance.RarityStrength[rarity] or 1
	local v = Balance.VariantStatBonus[variant or "None"] or 0
	local h = if isHybrid then Balance.HybridStrengthFactor else 1
	return 100 * r * Balance.levelMultiplier(level) * (1 + v) * h
end

return Balance
