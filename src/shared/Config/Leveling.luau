--!strict
--[[
	Leveling.luau – Level bis 999, XP-Kurve, Kampfwerte, Modellwachstum, Fossilisieren.

	XP-Kurve: Die ersten Level gehen schnell, höhere Level brauchen deutlich mehr XP.

	    xpForLevel(n) = max(1, floor(baseXp + growth × n ^ exponent))

	  xpForLevel(n) ist die XP-Menge, um von Level n auf Level n+1 aufzusteigen.
	  fast-paced 07.12.2026 (docs/balancing.md 15): base 25 -> 10, growth 0.15 -> 0.12, exponent 1.3 -> 1.34.
	  Damit braucht Level 1 -> 2 10 XP, Level 100 -> 101 67 XP, Level 500 -> 501 506 XP und
	  Level 998 -> 999 1'263 XP. Gesamt bis Level 10: 96 XP (ein Sieg à 120 XP = Level 12),
	  bis Level 100: 3'365 XP (vorher 4'990), bis Level 999: 544'597 XP (vorher 540'702, Grenze bleibt).

	  Mit Economy.xpPerWin = 120 und xpPerLoss = 40 (je Team-Dino) und etwa 50 % Siegen
	  (faires Matchmaking, Ø 80 XP pro Kampf) sind das rund 42 Kämpfe bis Level 100 (Spieler mit
	  30 Min./Tag: ca. Tag 8) und rund 6'800 Kämpfe bis Level 999. OFFEN, nur Standard.
	  Tabelle und Begründung: docs/systeme/Leveling.md. Alle Werte sind hier zentral einstellbar.

	Kampfwerte: Leveling.computeStats(baseStats, level, fossilized, variant, stageFactor?)
	  Wert = Basiswert × Level-Faktor (Balance.levelMultiplier, +0,5 % pro Level, Balance.Level.perLevel)
	                   × Varianten-Faktor (Balance.variantFactor, Shadow/Neon/Galaxy je Seltenheit)
	                   × Fossil-Faktor (fossilize.statMultiplier)
	                   × Etappen-Faktor (mega fast-paced 08.12.2026, Data.getStageStatFactor: Bonus^(1/3) der
	                     Heim-Etappe der Art, Config/Worlds.luau stageBonus; Leveling.getStats rechnet ihn ein)
	                     Eier statt Packs (09.12.2026): jetzt Ei-Faktor = Eggs.statBonusOf(id)^(1/3) des Heim-Eis
	                     (Config/Eggs.luau statBonusBySlot; Hybride: höchster Faktor der Eltern). Name und Aufruf
	                     bleiben (Data.getStageStatFactor, Parameter stageFactor).
	  Tempo skaliert nicht mit Level und Variante (nur mit dem Fossil-Faktor, wenn
	  fossilize.affectsSpeed = true). Reine Funktion: Server (Kampf) und Client (UI) zeigen
	  dieselben Zahlen.

	Modellwachstum: Das Modell wächst beim Level-Up sichtbar, aber gedeckelt.

	    t = (level - 1) / (maxLevel - 1)
	    scale = 1 + maxGrowth × t ^ curve

	  curve < 1 heisst: früh sichtbar viel Wachstum, später flacher.
	  Der Wert wird zusätzlich mit der Seltenheits-Skalierung (Rarities.modelScale)
	  multipliziert (macht der Modell-/Anzeige-Code, z. B. DinoBuilder.scaleFor).
]]

export type Stats = { hp: number, attack: number, defense: number, speed: number }

--- Minimale Form eines Dinos für Leveling.getStats (passt zu Types/Profile DinoInstance).
export type DinoLike = {
	dinoId: string,
	level: number,
	variant: string?,
	fossilized: boolean?,
	egg: string?, -- 13.12.2026: Herkunfts-Ei (Shared.Data.getDinoStatFactor)
}

local Leveling = {}

Leveling.maxLevel = 999
Leveling.startLevel = 1

--- Obergrenze für XP in einem einzelnen addXp-Aufruf (Schutz vor Rechenfehlern anderer Dienste).
--- Der grösste Standardwert ist der Boss-Raid mit 150 XP.
Leveling.maxXpPerCall = 5000

--- 12.12.2026: Allgemeiner XP-Faktor für Dinos (×1,5 = +50 %, stärkeres Leveling). Wirkt auf die Dino-XP jedes
--- Kampfs (BattleService, multiplikativ mit Event, Gamepass und Rebirth-Trait), nicht auf Season-Pass-XP. 1.0 = aus.
--- 15.12.2026 (Wunsch des Nutzers): allgemeines Leveln +30 % (1.5 -> 1.95).
Leveling.xpMultiplier = 1.95

--- 15.12.2026: zusätzlicher XP-Faktor je Arena/Zeitalter (Gesamtwert, nicht aufaddiert): Jura +20 %,
--- Kreide +30 %, Eiszeit +50 %. Trainer-Kämpfe: Zeitalter des Trainers, sonst das aktuelle des Spielers.
Leveling.arenaXpBonus = { Trias = 1, Jura = 1.2, Kreide = 1.3, Eiszeit = 1.5 } :: { [string]: number }

--- XP-Kurve (OFFEN, Standardwerte).
--- fast-paced 07.12.2026 (docs/balancing.md 15): base 25 -> 10, growth 0.15 -> 0.12, exponent 1.3 -> 1.34.
--- Frühe Level sind billig (ein Sieg mit 120 XP bringt einen neuen Dino von Level 1 auf ca. 12), Level 100
--- nach ca. 1 Woche bei 30 Min./Tag. Gesamt bis 999 ungefähr wie vorher (Langzeitziel bleibt).
Leveling.xpCurve = {
	baseXp = 10,
	growth = 0.12,
	exponent = 1.34,
}

--- Modellwachstum (OFFEN, Standardwerte).
Leveling.modelGrowth = {
	--- Zusätzliche Skalierung bei Max-Level (0.6 = +60 %).
	maxGrowth = 0.6,
	--- Kurvenform, < 1 = früh schneller sichtbar.
	curve = 0.5,
	--- Härtere Obergrenze der Level-Skalierung (Sicherheitsdeckel).
	maxScale = 1.6,
}

--- Fossilisieren (Prestige): Dino auf Max-Level -> permanente Trophäe + dauerhafter Bonus.
Leveling.fossilize = {
	requiredLevel = 999,
	--- Dauerhafter Bonus auf die Kampfwerte des fossilisierten Dinos (1.10 = +10 %). OFFEN.
	statMultiplier = 1.10,
	--- Gilt der Bonus auch fürs Tempo? (Tempo skaliert sonst nie.) OFFEN.
	affectsSpeed = true,
	--- Zusätzlich sichtbares Modellwachstum (0.05 = +5 %). OFFEN.
	modelScaleBonus = 0.05,
	--- Der Dino behält sein Level und bleibt spielbar (kein Zurücksetzen). OFFEN.
	resetsLevel = false,
	--- Der Dino bekommt eine permanente Trophäe (Park / Lexikon).
	grantsTrophy = true,
	--- Trophäen-ID = Präfix + Dino-ID (z. B. "Fossil_TyrannosaurusRex"). Nur Buchstaben, Ziffern, Unterstrich.
	trophyPrefix = "Fossil_",
	--- So lange gilt die Bestätigung (zweiter Schritt) nach der Vorschau, in Sekunden.
	confirmSeconds = 30,
}

---------------------------------------------------------------------------
-- Kurve
---------------------------------------------------------------------------

--- Level als ganze Zahl >= 1 (NaN und Kommazahlen werden bereinigt).
local function sanitizeLevel(level: number): number
	if level ~= level then
		return Leveling.startLevel
	end
	return math.max(math.floor(level), Leveling.startLevel)
end

--- XP, um von Level `level` auf `level + 1` aufzusteigen.
--- Bei Max-Level (oder höher) gibt es nichts mehr zu gewinnen: 0.
--- Sonst immer >= 1 (damit Schleifen über Level nie hängen bleiben).
function Leveling.xpForLevel(level: number): number
	local n = sanitizeLevel(level)
	if n >= Leveling.maxLevel then
		return 0
	end
	local curve = Leveling.xpCurve
	return math.max(1, math.floor(curve.baseXp + curve.growth * n ^ curve.exponent))
end

--- Gesamt-XP, die nötig sind, um Level `level` zu erreichen (Level 1 = 0 XP).
function Leveling.totalXpToReach(level: number): number
	local total = 0
	for n = 1, math.min(sanitizeLevel(level), Leveling.maxLevel) - 1 do
		total += Leveling.xpForLevel(n)
	end
	return total
end

--[[
	12.12.2026: VERFÜTTERN – überzählige Dinos in einen anderen Dino geben, der bekommt XP (Inventar, Auswahl-Modus).
	XP eines verfütterten Dinos = xpByRarity[Seltenheit] × Varianten-Faktor × (Hybrid: hybridMultiplier)
	                             + keepXpShare × seine bisher gesammelten XP (alle Level zusammen).
	Zum Vergleich: ein Kampf-Sieg gibt 180 XP (120 × 1,5), Level 1 -> 100 braucht 3'365 XP.
	Der verfütterte Dino ist weg (wie verkauft, gleiche Schutz-Regeln: nicht Team, Pet, Park, Favorit, gesperrt, Handel).
]]
Leveling.feed = {
	xpByRarity = {
		Common = 15,
		Uncommon = 40,
		Rare = 120,
		Epic = 400,
		Legendary = 1500,
		Mythic = 6000,
		Secret = 30000,
		Godly = 75000,
	} :: { [string]: number },
	variantMultiplier = {
		None = 1,
		Gold = 2,
		Diamond = 3,
		Rainbow = 5,
		Shadow = 8,
		Neon = 12,
		Galaxy = 20,
	} :: { [string]: number },
	hybridMultiplier = 1.5,
	keepXpShare = 0.5,
	--- Höchstens so viele XP pro Fütterung (Schutz vor Rechenfehlern; Level 999 braucht ca. 545'000 XP gesamt).
	maxXpPerFeed = 2000000,
}

--- XP, die ein Dino beim Verfüttern bringt (ganze Zahl >= 0). Client (Vorschau) und Server rechnen gleich.
function Leveling.feedXp(rarity: string?, variant: string?, isHybrid: boolean?, level: number?, xp: number?): number
	local cfg = Leveling.feed
	local base = cfg.xpByRarity[rarity or "Common"] or cfg.xpByRarity.Common
	local mult = cfg.variantMultiplier[variant or "None"] or 1
	if isHybrid == true then
		mult *= cfg.hybridMultiplier
	end
	local collected = Leveling.totalXpToReach(level or 1) + math.max(tonumber(xp) or 0, 0)
	local total = base * mult + cfg.keepXpShare * collected
	if total ~= total or total < 0 then
		return 0
	end
	return math.floor(math.min(total, cfg.maxXpPerFeed))
end

--- Level und Rest-XP aus einer Gesamt-XP-Zahl. Gibt (level, xpIntoLevel) zurück.
function Leveling.levelFromTotalXp(totalXp: number): (number, number)
	local level = Leveling.startLevel
	local remaining = if totalXp ~= totalXp then 0 else math.max(totalXp, 0)
	while level < Leveling.maxLevel do
		local need = Leveling.xpForLevel(level)
		if remaining < need then
			break
		end
		remaining -= need
		level += 1
	end
	if level >= Leveling.maxLevel then
		remaining = 0
	end
	return level, remaining
end

--- Wendet XP auf (level, xp) an. `xp` = XP innerhalb des aktuellen Levels (wie im Profil).
--- Mehrere Level-Ups auf einmal sind möglich, Deckel bei maxLevel (dort ist xp = 0).
--- Gibt (newLevel, newXp) zurück. Rechnet nur, ändert nichts.
function Leveling.applyXp(level: number, xp: number, amount: number): (number, number)
	local newLevel = math.clamp(sanitizeLevel(level), Leveling.startLevel, Leveling.maxLevel)
	local newXp = if xp ~= xp then 0 else math.max(xp, 0)
	if amount == amount and amount > 0 then
		newXp += amount
	end
	while newLevel < Leveling.maxLevel do
		local need = Leveling.xpForLevel(newLevel)
		if newXp < need then
			break
		end
		newXp -= need
		newLevel += 1
	end
	if newLevel >= Leveling.maxLevel then
		newXp = 0
	end
	return newLevel, math.floor(newXp)
end

---------------------------------------------------------------------------
-- Kampfwerte (rein, Server und Client)
---------------------------------------------------------------------------

local balanceModule: any = nil
local function getBalance(): any
	if balanceModule == nil then
		local shared = (script.Parent :: Instance).Parent :: Instance
		local dataFolder = shared:FindFirstChild("Data")
		local module = if dataFolder then dataFolder:FindFirstChild("Balance") else nil
		assert(module and module:IsA("ModuleScript"), "[Leveling] Shared.Data.Balance nicht gefunden")
		balanceModule = (require :: any)(module)
	end
	return balanceModule
end

local dataModule: any = nil
local function getData(): any
	if dataModule == nil then
		local shared = (script.Parent :: Instance).Parent :: Instance
		local module = shared:FindFirstChild("Data")
		assert(module and module:IsA("ModuleScript"), "[Leveling] Shared.Data nicht gefunden")
		dataModule = (require :: any)(module)
	end
	return dataModule
end

--- Kampfwerte aus Basiswerten (Level 1). Reine Funktion.
--- fossilized und variant dürfen nil sein (= nicht fossilisiert, keine Variante).
function Leveling.computeStats(
	baseStats: Stats,
	level: number,
	fossilized: boolean?,
	variant: string?,
	stageFactor: number?,
	rarity: string? -- 19.12.2026: Seltenheit der Art, für den gestaffelten Varianten-Bonus (Balance.variantFactor)
): Stats
	local balance = getBalance()
	local levelFactor: number = balance.levelMultiplier(sanitizeLevel(level))
	local variantFactor: number = balance.variantFactor(variant, rarity)
	local fossilFactor = if fossilized == true then Leveling.fossilize.statMultiplier else 1
	-- mega fast-paced 08.12.2026: Etappen-Faktor (1, wenn nicht angegeben); seit 09.12.2026 der Ei-Faktor (Eggs.statBonusOf)
	local stage = if type(stageFactor) == "number" and stageFactor == stageFactor and stageFactor > 0
		then stageFactor
		else 1
	local mainFactor = levelFactor * variantFactor * fossilFactor * stage
	local speedFactor = if Leveling.fossilize.affectsSpeed then fossilFactor else 1
	return {
		hp = math.floor(baseStats.hp * mainFactor + 0.5),
		attack = math.floor(baseStats.attack * mainFactor + 0.5),
		defense = math.floor(baseStats.defense * mainFactor + 0.5),
		speed = math.floor(baseStats.speed * speedFactor + 0.5),
	}
end

--- Kampfwerte eines Dinos (Dino oder Hybrid) inkl. Level, Variante, Fossil-Bonus und Etappen-Bonus (seit 09.12.2026 Ei-Bonus)
--- (mega fast-paced 08.12.2026). Passiv-Effekte der Hybride sind NICHT eingerechnet (die wertet das
--- Kampfsystem aus). Unbekannte ID: nil.
function Leveling.getStats(dino: DinoLike): Stats?
	local data = getData()
	local base = data.getBaseStats(dino.dinoId)
	if base == nil then
		return nil
	end
	-- 13.12.2026: mit Herkunfts-Ei (Data.getDinoStatFactor)
	local stageFactor = if type(data.getDinoStatFactor) == "function"
		then data.getDinoStatFactor(dino.dinoId, dino.egg)
		elseif type(data.getStageStatFactor) == "function" then data.getStageStatFactor(dino.dinoId)
		else 1
	-- 15.12.2026: Spieler-Dinos aus Jura/Kreide/Eiszeit +5 % (nur wenn der Aufrufer playerOwned setzt)
	if (dino :: any).playerOwned == true and type(data.getPlayerBoost) == "function" then
		stageFactor *= data.getPlayerBoost(dino.dinoId)
	end
	return Leveling.computeStats(base, dino.level, dino.fossilized, dino.variant, stageFactor, data.getRarity(dino.dinoId))
end

---------------------------------------------------------------------------
-- Modellwachstum
---------------------------------------------------------------------------

--- Skalierungsfaktor des Modells durch das Level (>= 1, gedeckelt).
--- Optional `fossilized = true`: zusätzlich der Fossil-Bonus (fossilize.modelScaleBonus).
--- DinoBuilder.scaleFor(level, rarity, dinoId, fossil) ruft getLevelScale(level, fossil) auf (Fehler-Runde B,
--- 07.12.2026): Begleiter, Park und Kampf zeigen fossilisierte Dinos damit 5 % grösser.
function Leveling.getLevelScale(level: number, fossilized: boolean?): number
	local growth = Leveling.modelGrowth
	local span = math.max(Leveling.maxLevel - 1, 1)
	local t = math.clamp((sanitizeLevel(level) - 1) / span, 0, 1)
	local scale = math.max(1, math.min(1 + growth.maxGrowth * t ^ growth.curve, growth.maxScale))
	if fossilized == true then
		scale *= 1 + Leveling.fossilize.modelScaleBonus
	end
	return scale
end

return Leveling
