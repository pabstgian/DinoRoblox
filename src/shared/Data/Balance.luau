--!strict
-- Balancing-Regeln von Agent 2 (Stats & Fakten). Nach diesen Regeln wurden alle Basiswerte erzeugt.
-- Die Kampf-Konstanten unter Balance.Battle sind EMPFEHLUNGEN für das Kampfsystem (Agent 16);
-- wenn die Config von Agent 1 eigene Werte hat, gelten diese. Begründungen: docs/balancing.md.

local Types = require(script.Parent.Types)
local DinoStats = require(script.Parent.DinoStats)
local HybridStats = require(script.Parent.HybridStats)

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

-- Kampfwert-Ziel der Hybrid-VORLAGE relativ zu einem normalen Dino gleicher Seltenheit (Stand vor 07.12.2026,
-- Duell-Gleichwert-Einheiten von Agent 2). Darauf kommt seit 07.12.2026 der Hybrid-Faktor (HybridStatFactor).
Balance.HybridRatingTarget = { statBonus = 1.1, mechanic = 1.05 }

-- Designer-Entscheid 07.12.2026 ("fast-paced": zwei Dinos + etwas Zweitwährung = ein VIEL stärkerer Hybrid):
-- HP, Angriff und Verteidigung jedes Hybrids = Vorlage seiner Seltenheit × HybridStatFactor (Tempo nicht).
-- Die Vorlage ist der Hybrid von Agent 2 (Durchschnitt der Eltern-Vorlagen mit shape, Ziel HybridRatingTarget),
-- umgerechnet auf die Seltenheit des selteneren Elternteils wie bei den hochgestuften Dinos. 1.165 entspricht
-- etwa 33 Level (Level-Faktor 1.165) und ergibt im Kampfwert (Balance.getCombatRating) ×1,56–1,85 des stärkeren
-- Elternteils, Median ×1,71 (tools/sim/audit.py, Abschnitt 4). Im Duellmodell bleibt Hybrid gegen Hybrid gleich
-- lang (skalenfrei), nur gegen normale Dinos endet der Kampf schneller.
Balance.HybridStatFactor = 1.165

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
-- 11.12.2026 (Wunsch des Nutzers): Varianten deutlich stärker. Faktor auf HP/Angriff/Verteidigung = 1 + Bonus:
-- Gold ×1,5, Shiny (id Diamond) ×2, Rainbow ×2,5, Shadow ×3, Neon ×4, Galaxy ×5. Vorher +2 % bis +12 %.
-- Wirkt überall mit: Leveling.computeStats (Kampfwerte), getCombatRating (× m³), strengthValue (Matchmaking),
-- BattleService.Fighters (Ersatzwerte). Tempo bleibt unverändert.
-- 13.12.2026 (Wunsch des Nutzers: "Rainbow, Gold, Shadow und so weiter ein bisschen schwächer"): jeder Bonus × 0,8.
-- Werte-Faktor jetzt Gold ×1,4, Shiny ×1,8, Rainbow ×2,2, Shadow ×2,6, Neon ×3,4, Galaxy ×4,2 (Kampfwert ∝ Faktor³:
-- Galaxy ×74 statt ×125, Gold ×2,7 statt ×3,4).
-- 13.12.2026 (später, "nochmal 20 % schwächer"): jeder Bonus nochmals × 0,8. Werte-Faktor jetzt Gold ×1,32,
-- Shiny ×1,64, Rainbow ×1,96, Shadow ×2,28, Neon ×2,92, Galaxy ×3,56 (Kampfwert: Galaxy ×45, Gold ×2,3).
--- 15.12.2026 (Wunsch des Nutzers: Glück-Varianten zu stark, Lucky-Team skippt Trainer): jeder Bonus × 0,75 (ein Viertel schwächer, Wunsch des Nutzers).
Balance.VariantStatBonus = { None = 0, Gold = 0.24, Diamond = 0.48, Rainbow = 0.72, Shadow = 0.96, Neon = 1.44, Galaxy = 1.92 } :: { [string]: number }

--- 19.12.2026 (Wunsch des Nutzers: "ein Common Neon soll im Team mithalten können"): Shadow, Neon und Galaxy verstärken
--- niedrige Seltenheiten mehr. Faktor auf den Varianten-Bonus oben, je Seltenheit; ohne Eintrag (ab Legendär) ×1.
--- Gold, Shiny und Rainbow bleiben für alle gleich. Die Reihenfolge bei gleicher Variante bleibt erhalten
--- (Gewöhnlich < Selten < Episch < Legendär < Mythisch).
Balance.VariantRarityBoost = {
	Common = 2,
	Uncommon = 1.8,
	Rare = 1.6,
	Epic = 1.25,
} :: { [string]: number }
Balance.VariantRarityBoosted = { Shadow = true, Neon = true, Galaxy = true } :: { [string]: boolean }

--- Faktor einer Variante auf HP, Angriff und Verteidigung. rarity = Seltenheit der Art (nil = ohne Staffelung).
function Balance.variantFactor(variant: string?, rarity: string?): number
	local id = variant or "None"
	local bonus = Balance.VariantStatBonus[id] or 0
	if rarity ~= nil and Balance.VariantRarityBoosted[id] then
		bonus *= Balance.VariantRarityBoost[rarity] or 1
	end
	return 1 + bonus
end

-- Hybrid-Faktor im Stärkewert, nur noch ERSATZ: Seit 07.12.2026 bekommt jeder Hybrid seinen eigenen Faktor aus dem
-- Kampfwert (Balance.hybridStrengthFactor, ×1,17–1,23). 1.2 = Median dieser Faktoren (vorher fest 1.04, als
-- Hybride nur 5–10 % über normalen Dinos gleicher Seltenheit lagen).
Balance.HybridStrengthFactor = 1.2

-- Stärke-Gleichwert je Seltenheit (aus dem Kampfmodell berechnet): ein Dino dieser Seltenheit auf Level 1 ist
-- im Duell so stark wie ein Gewöhnlich-Dino mit diesem Level-Faktor (Legendär 1.68 ≈ Gewöhnlich Level 137 bei perLevel 0.005).
Balance.RarityStrength = { Common = 1, Uncommon = 1.151, Rare = 1.322, Epic = 1.474, Legendary = 1.683, Mythic = 1.943, Secret = 2.184, Godly = 4.5 } :: { [string]: number }

--[[
	KAMPFWERT (gemeinsam für Server, Client und tools/sim/audit.py; alle drei liefern dieselbe Zahl)

	Modell wie docs/balancing.md 1: relativer Kampfwert gegen einen festen Referenzgegner (Angriff 100,
	Verteidigung 100) = HP × ausgeteilter Schaden pro Sekunde / erlittener Schaden pro Sekunde.

	    HP, A, V, T  = Basiswerte (Level 1) × (1 + StatBonus-Passiv des Hybrids); T zusätzlich × Fossil-Tempo-Faktor
	    Takt         = clamp(baseInterval × 100 / T, Battle.minAttackInterval, Battle.maxAttackInterval)
	    Krit         = 1 + Battle.baseCritChance × (Battle.critMultiplier − 1)                    (= 1,025)
	    Spezial      = power × comboFactor × (1 + superMultiplier × Kreise × superPointsPerCircle / superBarPoints)
	                   × blockFactor / Ladezeit                  (Kreise, Ladezeit: Config.Rarities der Seltenheit)
	    Schaden      = A × A / (A + refDefense) × (Krit / Takt + Spezial)
	    Kampfwert(1) = HP × Schaden × (refAttack + V) / (refAttack × refAttack)
	    Kampfwert    = Kampfwert(1) × m³,   m = Level-Faktor × (1 + Varianten-Bonus) × Fossil-Faktor

	m ist derselbe Faktor wie in Leveling.computeStats (HP, Angriff, Verteidigung). Im Duellmodell A²/(A+V) wächst
	damit HP, Treffer-Schaden und Haltbarkeit je um m, also der Kampfwert um m³ (zwei gleiche Dinos, einer mit ×m:
	genau m³). Deshalb ist RarityStrength ≈ (Kampfwert-Median / Gewöhnlich-Median)^(1/3).
	Mechanik-Passive (Ausweichen, Rückschaden, Erstschlag …) sind nicht eingerechnet, nur StatBonus.
	Gemeint als Vergleichszahl (z. B. Eltern gegen Hybrid im Labor), nicht als Anzeige-Wert.
]]
Balance.CombatRating = {
	referenceAttack = 100,
	referenceDefense = 100,
	baseInterval = 1.8, -- Config.Battle.autoAttackIntervalSeconds (Stand 07.12.2026)
	comboFactor = 0.7, -- mittlerer Kombo-Faktor eines Durchschnitts-Spielers
	superMultiplier = 2.5, -- Super = 2,5 × Spezial
	superPointsPerCircle = 6, -- mittlere Super-Punkte pro Kreis (Perfekt 10, Gut 5)
	superBarPoints = 100,
	blockFactor = 0.75, -- die Hälfte der Blocks gelingt (−50 % Schaden)
}

-- Kampfwert aus Zahlen (reine Rechnung, Level 1). bonus = StatBonus-Passiv { hp?, attack?, defense?, speed? } oder nil.
function Balance.combatRating(
	stats: Types.Stats,
	chargeSeconds: number,
	comboCircles: number,
	power: number,
	bonus: { [string]: number }?
): number
	local model = Balance.CombatRating
	local battle = Balance.Battle
	local b: { [string]: number } = bonus or {}
	local hp = stats.hp * (1 + (b.hp or 0))
	local attack = stats.attack * (1 + (b.attack or 0))
	local defense = stats.defense * (1 + (b.defense or 0))
	local speed = stats.speed * (1 + (b.speed or 0))
	local interval = math.clamp(model.baseInterval * 100 / speed, battle.minAttackInterval, battle.maxAttackInterval)
	local crit = 1 + battle.baseCritChance * (battle.critMultiplier - 1)
	local special = power
		* model.comboFactor
		* (1 + model.superMultiplier * comboCircles * model.superPointsPerCircle / model.superBarPoints)
		* model.blockFactor
		/ chargeSeconds
	local out = attack * attack / (attack + model.referenceDefense) * (crit / interval + special)
	return hp * out * (model.referenceAttack + defense) / (model.referenceAttack * model.referenceAttack)
end

-- Config-Module (Rarities, Leveling) erst beim ersten Aufruf laden: Config.Leveling lädt seinerseits Balance verzögert.
local configModules: any = nil
local function getConfigModules(): any
	if configModules == nil then
		local shared = (script.Parent :: Instance).Parent :: Instance
		local configFolder = shared:FindFirstChild("Config")
		assert(configFolder ~= nil, "[Balance] Shared.Config nicht gefunden")
		local rarities = configFolder:FindFirstChild("Rarities")
		local leveling = configFolder:FindFirstChild("Leveling")
		assert(rarities ~= nil and leveling ~= nil, "[Balance] Config.Rarities/Config.Leveling nicht gefunden")
		configModules = {
			Rarities = (require :: any)(rarities),
			Leveling = (require :: any)(leveling),
		}
	end
	return configModules
end

local function finiteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

--[[
	Kampfwert eines Dinos oder Hybrids (Formel oben). level = nil → 1, variant = nil → "None",
	fossilized = nil → false. nil bei unbekannter ID (oder Seltenheit ohne Eintrag in Config.Rarities).
	Data.getCombatRating leitet hierher weiter.
]]
-- STUDIO-TEST: getCombatRating("Rexatops") = 20992.4967, ("TyrannosaurusRex", 999, "Rainbow", true) = 5049553.5905
-- (weitere Werte: python -I tools/sim/audit.py, Abschnitt 5), auf Server UND Client gleich.
function Balance.getCombatRating(id: string, level: number?, variant: string?, fossilized: boolean?): number?
	if type(id) ~= "string" then
		return nil
	end
	local entry: any = DinoStats[id] or HybridStats[id]
	if entry == nil then
		return nil
	end
	local config = getConfigModules()
	local rarityDef = config.Rarities.byId[entry.rarity]
	if rarityDef == nil then
		return nil
	end
	local bonus: { [string]: number }? = nil
	local passive = if HybridStats[id] ~= nil then entry.passive else nil
	if passive ~= nil and passive.type == "StatBonus" and type(passive.params) == "table" then
		bonus = passive.params.stats
	end

	local levelFactor = Balance.levelMultiplier(if finiteNumber(level) then (level :: number) else 1)
	local variantFactor = Balance.variantFactor(if type(variant) == "string" then variant else "None", entry.rarity)
	local fossilFactor = 1
	local speedFactor = 1
	if fossilized == true then
		local fossil = config.Leveling.fossilize
		fossilFactor = fossil.statMultiplier
		if fossil.affectsSpeed == true then
			speedFactor = fossilFactor
		end
	end
	local m = levelFactor * variantFactor * fossilFactor

	local stats: Types.Stats = {
		hp = entry.hp,
		attack = entry.attack,
		defense = entry.defense,
		speed = entry.speed * speedFactor,
	}
	local base = Balance.combatRating(stats, rarityDef.specialChargeSeconds, rarityDef.comboCircles, entry.special.power, bonus)
	return base * m * m * m
end

-- Median des Kampfwerts (Level 1) aller normalen Dinos einer Seltenheit (Mittel der beiden mittleren bei gerader Anzahl).
local medianCache: { [string]: number } = {}
local function medianDinoRating(rarity: string): number?
	local cached = medianCache[rarity]
	if cached ~= nil then
		return cached
	end
	local values: { number } = {}
	for dinoId, entry in DinoStats do
		if entry.rarity == rarity and (entry :: any).limited ~= true then -- 18.12.2026: Limited-Dinos (Shop) zählen nicht
			local value = Balance.getCombatRating(dinoId)
			if value ~= nil then
				table.insert(values, value)
			end
		end
	end
	local n = #values
	if n == 0 then
		return nil
	end
	table.sort(values)
	local half = math.floor(n / 2)
	local median = if n % 2 == 1 then values[half + 1] else (values[half] + values[half + 1]) / 2
	medianCache[rarity] = median
	return median
end

--[[
	Hybrid-Faktor im Stärkewert (Matchmaking), pro Hybrid aus dem Kampfwert:
	    (Kampfwert des Hybrids / Median-Kampfwert der normalen Dinos seiner Seltenheit)^(1/3)
	Die dritte Wurzel macht aus dem Kampfwert (∝ m³) wieder einen Werte-Faktor wie RarityStrength und Level-Faktor.
	nil bei unbekannter ID oder normalem Dino. Ergebnis wird gemerkt.
]]
local hybridFactorCache: { [string]: number } = {}
function Balance.hybridStrengthFactor(id: string): number?
	if type(id) ~= "string" or HybridStats[id] == nil then
		return nil
	end
	local cached = hybridFactorCache[id]
	if cached ~= nil then
		return cached
	end
	local rating = Balance.getCombatRating(id)
	local median = medianDinoRating(HybridStats[id].rarity)
	local factor = Balance.HybridStrengthFactor
	if rating ~= nil and median ~= nil and median > 0 then
		factor = (rating / median) ^ (1 / 3)
	end
	hybridFactorCache[id] = factor
	return factor
end

-- Vorschlag für den versteckten Stärkewert eines Dinos (Matchmaking, Agent 24). Proportional zur echten
-- Kampfstärke, daher bedeutet 500 gegen 501 wirklich nur 0,2 % Unterschied. Team-Stärke = Summe der 3 Dinos.
-- hybridFactor (optional, seit 07.12.2026): Faktor des einzelnen Hybrids (Balance.hybridStrengthFactor);
-- fehlt er, gilt bei Hybriden der Ersatz Balance.HybridStrengthFactor.
function Balance.strengthValue(rarity: string, level: number, isHybrid: boolean, variant: string?, hybridFactor: number?): number
	local r = Balance.RarityStrength[rarity] or 1
	local v = Balance.variantFactor(variant, rarity) -- 19.12.2026: je Seltenheit gestaffelt
	local h = 1
	if isHybrid then
		h = if hybridFactor ~= nil and finiteNumber(hybridFactor) and hybridFactor > 0
			then hybridFactor
			else Balance.HybridStrengthFactor
	end
	return 100 * r * Balance.levelMultiplier(level) * v * h
end

return Balance
