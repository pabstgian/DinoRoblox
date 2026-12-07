--!strict
-- Daten-Modul von Agent 2: Basiswerte, Spezialfähigkeiten und echte Fakten für 124 Dinos
-- (100 aus dem Prompt + 24 Eiszeit-/Känozoikum-Tiere inkl. Beelzebufo), 100 Hybride, Fantasy-Dinos (derzeit leer),
-- Katalog der Effekt-Typen und Balancing-Regeln.
-- Namen, Portale, Eltern und Seltenheits-Chancen stehen in der Config von Agent 1 (gleiche IDs).

local Types = require(script.Types)
local DinoStats = require(script.DinoStats)
local HybridStats = require(script.HybridStats)
local FantasyDinos = require(script.FantasyDinos)
local SpecialTypes = require(script.SpecialTypes)
local Balance = require(script.Balance)

export type Special = Types.Special
export type Passive = Types.Passive
export type DinoStat = Types.DinoStat
export type HybridStat = Types.HybridStat
export type FantasyDino = Types.FantasyDino
export type Stats = Types.Stats

local Data = {
	DinoStats = DinoStats,
	HybridStats = HybridStats,
	FantasyDinos = FantasyDinos,
	SpecialTypes = SpecialTypes,
	Balance = Balance,
}

-- "Dino", "Hybrid", "Fantasy" oder nil, wenn die ID unbekannt ist.
function Data.getKind(id: string): string?
	if DinoStats[id] then
		return "Dino"
	elseif HybridStats[id] then
		return "Hybrid"
	elseif FantasyDinos[id] then
		return "Fantasy"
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
	local f = FantasyDinos[id]
	if f then
		return { hp = f.stats.hp, attack = f.stats.attack, defense = f.stats.defense, speed = f.stats.speed }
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
	local f = FantasyDinos[id]
	return if f then f.rarity else nil
end

function Data.getSpecial(id: string): Types.Special?
	local e = DinoStats[id] or HybridStats[id]
	if e then
		return e.special
	end
	local f = FantasyDinos[id]
	return if f then f.special else nil
end

-- Nur Hybride haben ein Passiv.
function Data.getPassive(id: string): Types.Passive?
	local h = HybridStats[id]
	return if h then h.passive else nil
end

function Data.getFact(id: string): string?
	local e = DinoStats[id] or HybridStats[id]
	if e then
		return e.fact
	end
	local f = FantasyDinos[id]
	return if f then f.fact else nil
end

function Data.getTags(id: string): { string }?
	local e = DinoStats[id] or HybridStats[id]
	if e then
		return e.tags
	end
	local f = FantasyDinos[id]
	return if f then f.tags else nil
end

-- Alle Fantasy-Dinos eines Portals mit einer Seltenheit ("Mythic" oder "Secret").
function Data.getFantasyPool(portal: string, rarity: string): { string }
	local ids = {}
	for id, f in FantasyDinos do
		if f.portal == portal and f.rarity == rarity then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

return Data
