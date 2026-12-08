--!strict
-- Daten-Modul von Agent 2: Basiswerte, Spezialfähigkeiten und echte Fakten für 124 Dinos
-- (100 aus dem Prompt + 24 Eiszeit-/Känozoikum-Tiere inkl. Beelzebufo), 50 Hybride,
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
	mega fast-paced 08.12.2026: Etappen-Bonus (Config/Worlds.luau stageBonus) als Faktor auf HP, Angriff und
	Verteidigung = Bonus^(1/3) der Heim-Etappe der Art (Hybride: höchste Etappe ihrer Eltern). Etappe I ×1,
	II ×1,1^(1/3), III ×1,25^(1/3); im Kampfwert (∝ Faktor³) also ×1 / ×1,1 / ×1,25.
	Config wird erst beim ersten Aufruf geladen (keine Kreis-Abhängigkeit). Fehlt etwas: 1.
	Wirkt über Leveling.getStats (Kampf, Anzeige), BattleService/Fighters (Ersatzweg) und den Stärkewert im
	Matchmaking. Data.getCombatRating bleibt der Grund-Kampfwert der Art (wie tools/sim/audit.py).
]]
local stageModules: any = nil
local stageFactorCache: { [string]: number } = {}
function Data.getStageStatFactor(id: string): number
	if type(id) ~= "string" then
		return 1
	end
	local cached = stageFactorCache[id]
	if cached ~= nil then
		return cached
	end
	if stageModules == nil then
		stageModules = false
		local shared = (script :: Instance).Parent
		local configFolder = if shared then shared:FindFirstChild("Config") else nil
		local worldsModule = if configFolder then configFolder:FindFirstChild("Worlds") else nil
		local hybridsModule = if configFolder then configFolder:FindFirstChild("Hybrids") else nil
		if worldsModule ~= nil and worldsModule:IsA("ModuleScript") then
			local okWorlds, worlds = pcall(require, worldsModule :: ModuleScript)
			local okHybrids, hybrids = false, nil
			if hybridsModule ~= nil and hybridsModule:IsA("ModuleScript") then
				okHybrids, hybrids = pcall(require, hybridsModule :: ModuleScript)
			end
			if okWorlds and type(worlds) == "table" and type((worlds :: any).getHomeStage) == "function" then
				stageModules = { Worlds = worlds, Hybrids = if okHybrids then hybrids else nil }
			end
		end
	end
	local factor = 1
	if stageModules then
		local parents: { string }? = nil
		local hybrids = stageModules.Hybrids
		if HybridStats[id] ~= nil and type(hybrids) == "table" and type(hybrids.get) == "function" then
			local okDef, def = pcall(hybrids.get, id)
			if okDef and type(def) == "table" and type(def.parents) == "table" then
				parents = def.parents
			end
		end
		local okFactor, value = pcall(function()
			return stageModules.Worlds.getStageStatFactor(stageModules.Worlds.getHomeStage(id, parents))
		end)
		if okFactor and type(value) == "number" and value == value and value > 0 and value < 10 then
			factor = value
		end
	end
	stageFactorCache[id] = factor
	return factor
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
