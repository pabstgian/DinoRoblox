--!strict
-- Daten-Modul von Agent 2: Basiswerte, Spezialfähigkeiten und echte Fakten für 124 Dinos
-- (100 aus dem Prompt + 24 Eiszeit-/Känozoikum-Tiere inkl. Beelzebufo), 100 Hybride (51-100 seit 14.12.2026),
-- Katalog der Effekt-Typen und Balancing-Regeln. Seit 07.12.2026 auch der gemeinsame Kampfwert (Data.getCombatRating).
-- Fehler-Runde C (docs/ABGLEICH.md V4): Fantasy-Dinos (FantasyDinos.luau, getFantasyPool, Art "Fantasy") entfernt.
-- Der Designer baut keine; zeitlich limitierte Dinos laufen über Config/Limited.luau.
-- Namen, Portale, Eltern und Seltenheits-Chancen stehen in der Config von Agent 1 (gleiche IDs).

local Types = require(script.Types)
local DinoStats = require(script.DinoStats)
local HybridStats = require(script.HybridStats)
local SpecialTypes = require(script.SpecialTypes)
local Balance = require(script.Balance)

export type Special = Types.Special
export type Passive = Types.Passive
export type DinoStat = Types.DinoStat
export type HybridStat = Types.HybridStat
export type Stats = Types.Stats

local Data = {
	DinoStats = DinoStats,
	HybridStats = HybridStats,
	SpecialTypes = SpecialTypes,
	Balance = Balance,
}

-- "Dino", "Hybrid" oder nil, wenn die ID unbekannt ist.
function Data.getKind(id: string): string?
	if DinoStats[id] then
		return "Dino"
	elseif HybridStats[id] then
		return "Hybrid"
	end
	return nil
end

-- Basiswerte (Level 1) für jede ID. Bei Hybriden ohne Passiv-Effekt.
function Data.getBaseStats(id: string): Types.Stats?
	local d = DinoStats[id]
	if d then
		return { hp = d.hp, attack = d.attack, defense = d.defense, speed = d.speed }
	end
	local h = HybridStats[id]
	if h then
		return { hp = h.hp, attack = h.attack, defense = h.defense, speed = h.speed }
	end
	return nil
end

--[[
	Stärke-Bonus der Art als Faktor auf HP, Angriff und Verteidigung (Name bleibt getStageStatFactor, damit die
	Aufrufer gleich bleiben).

	Eier statt Packs (09.12.2026, Designer-Entscheid): Der Bonus kommt aus dem Heim-Ei der Art,
	Config/Eggs.luau `Eggs.statBonusOf(id)` (Ei-Platz × Zeitalter, siehe dort; Arten ohne Ei ×1).
	Faktor = Bonus^(1/3); im Kampfwert (∝ Faktor³) also ×Bonus. Hybride: höchster Faktor ihrer Eltern
	(Config.Hybrids.get(id).parents). Vorher (mega fast-paced 08.12.2026): Bonus der Heim-Etappe aus
	Config/Worlds.luau stageBonus (Etappe I/II/III); Worlds wird hier nicht mehr gelesen.
	Config wird erst beim ersten Aufruf geladen (Eggs.luau lädt nichts, Hybrids.luau lädt Data nicht; trotzdem
	verzögert, damit Data beim Laden keine Config braucht). Fehlt etwas: 1.
	Wirkt über Leveling.getStats (Kampf, Anzeige), BattleService/Fighters (Ersatzweg) und den Stärkewert im
	Matchmaking. Data.getCombatRating bleibt der Grund-Kampfwert der Art (wie tools/sim/audit.py).
]]
local bonusModules: any = nil
local stageFactorCache: { [string]: number } = {}

local function loadBonusModules(): any
	if bonusModules ~= nil then
		return bonusModules
	end
	bonusModules = false
	local shared = (script :: Instance).Parent
	local configFolder = if shared then shared:FindFirstChild("Config") else nil
	local eggsModule = if configFolder then configFolder:FindFirstChild("Eggs") else nil
	local hybridsModule = if configFolder then configFolder:FindFirstChild("Hybrids") else nil
	if eggsModule ~= nil and eggsModule:IsA("ModuleScript") then
		local okEggs, eggs = pcall(require, eggsModule :: ModuleScript)
		local okHybrids, hybrids = false, nil
		if hybridsModule ~= nil and hybridsModule:IsA("ModuleScript") then
			okHybrids, hybrids = pcall(require, hybridsModule :: ModuleScript)
		end
		if okEggs and type(eggs) == "table" and type((eggs :: any).statBonusOf) == "function" then
			bonusModules = { Eggs = eggs, Hybrids = if okHybrids then hybrids else nil }
		end
	end
	return bonusModules
end

--[[
	Seltenheits-Sprung (11.12.2026, Wunsch des Nutzers: "der Sprung von Common zu Rare, Episch, Legendär, Mythisch soll
	viel höher sein"): zusätzlicher Faktor auf HP, Angriff und Verteidigung je Seltenheit der Art (Hybride: ihre eigene
	Seltenheit). Im Kampfwert (∝ Faktor³) zusammen mit Balance.StatMultiplier etwa: Selten ×4, Episch ×10,
	Legendär ×25, Mythisch ×70 eines Gewöhnlichen (vorher ×2,6 / ×3,5 / ×5 / ×8,5). Wirkt wie der Ei-Bonus über
	getStageStatFactor (Kampf, Anzeige, Trainer-Teams, Matchmaking).
]]
local RARITY_POWER: { [string]: number } = {
	Common = 1,
	Uncommon = 1.07,
	Rare = 1.15,
	Epic = 1.42,
	Legendary = 1.71,
	Mythic = 2.02,
	Secret = 2.22,
}

--- 14.12.2026 (Wunsch des Nutzers): Hybride 15 % stärker. Faktor auf HP, Angriff und Verteidigung (wie RARITY_POWER).
local HYBRID_STAT_BONUS = 1.15

--- Faktor (Bonus^(1/3)) einer normalen Art aus ihrem Heim-Ei; 1 bei Fehlern oder Arten ohne Ei.
local function eggFactorOf(eggs: any, dinoId: string): number
	local ok, bonus = pcall(eggs.statBonusOf, dinoId)
	if ok and type(bonus) == "number" and bonus == bonus and bonus > 0 and bonus < 1e9 then -- 14.12.2026: Deckel 1e5 -> 1e9 (Preis-Bonus) -- 12.12.2026: Deckel 1000 -> 100000 (Zeitalter-Faktor bis ×103 × Spezial ×8)
		return bonus ^ (1 / 3)
	end
	return 1
end

function Data.getStageStatFactor(id: string): number
	if type(id) ~= "string" then
		return 1
	end
	local cached = stageFactorCache[id]
	if cached ~= nil then
		return cached
	end
	local modules = loadBonusModules()
	local factor = 1
	if modules then
		if HybridStats[id] ~= nil then
			-- Hybrid: höchster Faktor der Eltern (wie vorher die höchste Eltern-Etappe)
			local hybrids = modules.Hybrids
			if type(hybrids) == "table" and type(hybrids.get) == "function" then
				local okDef, def = pcall(hybrids.get, id)
				if okDef and type(def) == "table" and type(def.parents) == "table" then
					for _, parentId in def.parents do
						if type(parentId) == "string" then
							factor = math.max(factor, eggFactorOf(modules.Eggs, parentId))
						end
					end
				end
			end
		elseif DinoStats[id] ~= nil then
			factor = eggFactorOf(modules.Eggs, id)
		end
	end
	-- 11.12.2026: Seltenheits-Sprung (RARITY_POWER oben)
	local entry = DinoStats[id] or HybridStats[id]
	local rarityPower = if entry ~= nil then RARITY_POWER[(entry :: any).rarity] else nil
	if type(rarityPower) == "number" then
		factor *= rarityPower
	end
	-- 14.12.2026: Hybride 15 % stärker (HYBRID_STAT_BONUS oben)
	if HybridStats[id] ~= nil then
		factor *= HYBRID_STAT_BONUS
	end
	-- 12.12.2026: Deckel 10 -> 1000. Mit Zeitalter-Faktor (bis ×103) und Seltenheits-Sprung erreicht ein Mythischer aus
	-- dem besten Eiszeit-Ei ~16; mit Deckel 10 wäre er auf Faktor 1 zurückgefallen (schwächster statt stärkster).
	if factor ~= factor or factor <= 0 or factor >= 1000 then
		factor = 1
	end
	stageFactorCache[id] = factor
	return factor
end

--[[
	Herkunfts-Ei (13.12.2026, Wunsch des Nutzers: "im gleichen Zeitalter soll ein Episch aus dem besseren Ei besser
	sein als aus dem schlechteren Ei; Gewöhnliche sind bei beiden Eiern gleich stark"). Ein Ei enthält auch Arten aus
	dem Ei davor (Auffüllen), die bisher nur den Bonus ihres Heim-Eis hatten. Gezogene Dinos merken sich ihr Ei
	(DinoInstance.egg); ab Selten gilt der grössere Bonus aus Heim-Ei und Herkunfts-Ei (Eggs.eggBonusOf), als
	(Bonus-Verhältnis)^(1/3) auf HP, Angriff und Verteidigung wie getStageStatFactor. Ohne egg (alte Dinos, Hybride,
	Trainer, Bots): wie getStageStatFactor.
]]
local eggFactorCache: { [string]: number } = {}

function Data.getDinoStatFactor(id: string, eggId: string?): number
	local factor = Data.getStageStatFactor(id)
	if type(eggId) ~= "string" or type(id) ~= "string" or HybridStats[id] ~= nil then
		return factor
	end
	local entry = DinoStats[id]
	if entry == nil or (entry :: any).rarity == "Common" then
		return factor
	end
	local key = id .. "|" .. eggId
	local cached = eggFactorCache[key]
	if cached ~= nil then
		return cached
	end
	local result = factor
	local modules = loadBonusModules()
	local eggs = if modules then modules.Eggs else nil
	if eggs and type(eggs.eggBonusOf) == "function" then
		local okHome, home = pcall(eggs.statBonusOf, id)
		local okSource, source = pcall(eggs.eggBonusOf, eggId)
		if okHome and okSource and type(home) == "number" and type(source) == "number" and home > 0 and source > home and source < 1e9 then
			result = factor * (source / home) ^ (1 / 3)
		end
	end
	if result ~= result or result <= 0 or result >= 1000 then
		result = factor
	end
	eggFactorCache[key] = result
	return result
end

-- Kampfwerte auf einem bestimmten Level.
function Data.getStatsAtLevel(id: string, level: number): Types.Stats?
	local base = Data.getBaseStats(id)
	if base == nil then
		return nil
	end
	return Balance.statsAtLevel(base, level)
end

function Data.getRarity(id: string): string?
	local e = DinoStats[id] or HybridStats[id]
	if e then
		return e.rarity
	end
	return nil
end

function Data.getSpecial(id: string): Types.Special?
	local e = DinoStats[id] or HybridStats[id]
	if e then
		return e.special
	end
	return nil
end

-- Nur Hybride haben ein Passiv.
function Data.getPassive(id: string): Types.Passive?
	local h = HybridStats[id]
	return if h then h.passive else nil
end

--[[
	Kampfwert (reine Funktion, Server und Client gleich): Formel in Balance.luau (Abschnitt KAMPFWERT),
	dieselbe Zahl wie `rating` in tools/sim/audit.py. Basiswerte inkl. StatBonus-Passiv, Spezial-power,
	Ladezeit und Kreise der Seltenheit (Config.Rarities); Level, Variante und Fossil wie Leveling.computeStats
	als Faktor m auf HP/Angriff/Verteidigung, im Kampfwert × m³ (Fossil-Tempo direkt im Tempo).
	Zum Vergleichen gedacht (z. B. Eltern gegen Hybrid). nil bei unbekannter ID.
]]
function Data.getCombatRating(id: string, level: number?, variant: string?, fossilized: boolean?): number?
	return Balance.getCombatRating(id, level, variant, fossilized)
end

-- Hybrid-Faktor im Stärkewert (Matchmaking): (Kampfwert / Median der normalen Dinos gleicher Seltenheit)^(1/3).
-- nil bei normalen Dinos und unbekannten IDs.
function Data.getHybridStrengthFactor(id: string): number?
	return Balance.hybridStrengthFactor(id)
end

function Data.getFact(id: string): string?
	local e = DinoStats[id] or HybridStats[id]
	if e then
		return e.fact
	end
	return nil
end

function Data.getTags(id: string): { string }?
	local e = DinoStats[id] or HybridStats[id]
	if e then
		return e.tags
	end
	return nil
end

return Data
