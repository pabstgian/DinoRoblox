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
