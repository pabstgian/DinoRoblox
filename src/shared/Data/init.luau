--!strict
-- Daten-Modul von Agent 2: Basiswerte, Spezialfähigkeiten und echte Fakten für 124 Dinos
-- (100 aus dem Prompt + 24 Eiszeit-/Känozoikum-Tiere inkl. Beelzebufo), 150 Hybride (51-100 seit 14.12.2026, 101-150 seit 19.12.2026),
-- Katalog der Effekt-Typen und Balancing-Regeln. Seit 07.12.2026 auch der gemeinsame Kampfwert (Data.getCombatRating).
-- Fehler-Runde C (docs/ABGLEICH.md V4): Fantasy-Dinos (FantasyDinos.luau, getFantasyPool, Art "Fantasy") entfernt.
-- Der Designer baut keine; zeitlich limitierte Dinos laufen über Config/Limited.luau.
-- Namen, Portale, Eltern und Seltenheits-Chancen stehen in der Config von Agent 1 (gleiche IDs).

local Types = require(script.Types)
local DinoStats = require(script.DinoStats)
local HybridStats = require(script.HybridStats)
local SpecialTypes = require(script.SpecialTypes)
local Balance = require(script.Balance)
-- 20.12.2026: Drachen rechnen mit den Faktoren ihrer Dino-Art (Config/Dragons)
local Dragons = (require :: any)((script.Parent :: Instance):WaitForChild("Config"):WaitForChild("Dragons"))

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
	-- 18.12.2026 (Entscheid des Nutzers "dann mach 50"): Secret-Kampfwert ×50 gegenüber vorher (2.22), damit jedes
	-- Secret sein Zeitalter und das nächste dominiert und im übernächsten überholt wird. Faktor auf HP/Angriff/
	-- Verteidigung = 2.22 × 50^(1/3) ≈ 8.18 (Kampfwert ∝ Faktor³). Hybride mit Secret-Elternteil ziehen mit.
	Secret = 2.22 * 50 ^ (1 / 3),
	-- No home egg. This includes the late-game progression factor for Godlies.
	Godly = 300,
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
	id = Dragons.sourceOf(id)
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
		-- 15.12.2026 (Wunsch des Nutzers: Hybrid aus Liliensternus + Plateosaurus war schwächer als die Eltern-Klasse):
		-- Ein Hybrid ist mindestens so stark wie sein STÄRKERER Elternteil × HYBRID_STAT_BONUS (Variante kommt danach in
		-- Leveling.computeStats oben drauf). Gemessen am Kampfwert (HP × Angriff × Verteidigung × Faktor³); die Aufteilung
		-- auf HP/Angriff/Verteidigung bleibt die des Hybrids. Nie schwächer als vorher (grösserer der beiden Faktoren).
		local h = HybridStats[id] :: any
		local own = h.hp * h.attack * h.defense
		local hybrids = if modules then modules.Hybrids else nil
		if own > 0 and type(hybrids) == "table" and type(hybrids.get) == "function" then
			local okDef, def = pcall(hybrids.get, id)
			if okDef and type(def) == "table" and type(def.parents) == "table" then
				for _, parentId in def.parents do
					local p = if type(parentId) == "string" then DinoStats[parentId] :: any else nil
					if p ~= nil then
						local parentFactor = Data.getStageStatFactor(parentId)
						local fromParent = HYBRID_STAT_BONUS * parentFactor * ((p.hp * p.attack * p.defense) / own) ^ (1 / 3)
						if fromParent == fromParent and fromParent > factor then
							factor = fromParent
						end
					end
				end
			end
		end
	end
	-- 12.12.2026: Deckel 10 -> 1000. Mit Zeitalter-Faktor (bis ×103) und Seltenheits-Sprung erreicht ein Mythischer aus
	-- dem besten Eiszeit-Ei ~16; mit Deckel 10 wäre er auf Faktor 1 zurückgefallen (schwächster statt stärkster).
	-- 18.12.2026: Deckel 1000 -> 100000 (Secret ×50: Eiszeit-Secret-Hybride erreichen ~1000; darüber fiele der Faktor
	-- auf 1 zurück). Der Deckel fängt nur kaputte Werte (NaN, inf) ab.
	if factor ~= factor or factor <= 0 or factor >= 100000 then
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
--- 19.12.2026 (Wunsch des Nutzers: "Common vom letzten Münz-Ei im ersten Zeitalter stärker, damit sich z. B. Common Shadow
--- lohnt"): In diesen Eiern zählt auch bei Gewöhnlichen das Herkunfts-Ei (sonst nur das Heim-Ei). Dazu EARLY_EGG_POWER.
local COMMON_FROM_SOURCE_EGG: { [string]: boolean } = { Trias_4 = true, Jura_3 = true }

local function dinoStatFactor(id: string, eggId: string?): number
	local factor = Data.getStageStatFactor(id)
	if type(eggId) ~= "string" or type(id) ~= "string" or HybridStats[id] ~= nil then
		return factor
	end
	local entry = DinoStats[id]
	if entry == nil or ((entry :: any).rarity == "Common" and not COMMON_FROM_SOURCE_EGG[eggId]) or (entry :: any).rarity == "Godly" then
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
	if result ~= result or result <= 0 or result >= 100000 then -- 18.12.2026: Deckel 1000 -> 100000 (Secret ×50)
		result = factor
	end
	eggFactorCache[key] = result
	return result
end

--- 15.12.2026 (Wunsch des Nutzers): Dinos aus Knochen-Eiern stärker (HP, Angriff, Verteidigung): Spezial-Ei
--- (Platz 7, auch Limited-Eier aus dem Store) ×2, Fossil-Eier (Platz 5 und 6) ×1,25.
--- 19.12.2026: Platz 7 wirkt nur noch bei Arten ohne normales Heim-Ei (statEggOf unten).
local BONE_EGG_BOOST: { [number]: number } = { [5] = 1.25, [6] = 1.25, [7] = 2 }

local function boneEggBoost(eggId: string?): number
	if type(eggId) ~= "string" then
		return 1
	end
	local modules = loadBonusModules()
	local eggs = if modules then modules.Eggs else nil
	local info = if eggs and eggs.byId then eggs.byId[eggId] else nil
	return if info then BONE_EGG_BOOST[info.slot] or 1 else 1
end

--- 19.12.2026 (Wunsch des Nutzers: "beim ersten Zeitalter sind Dinos vom ersten und zweiten Ei, zum Beispiel Episch, ein
--- wenig zu stark"): Faktor auf den KAMPFWERT von Dinos, die aus diesen Eiern gezogen wurden (wirkt als Faktor^(1/3)
--- auf HP, Angriff und Verteidigung). Gewöhnlich und Selten bleiben gleich, sonst wird der Einstieg zu schwer.
--- Trainer, Bots, Hybride und alle anderen Eier sind nicht betroffen.
local EARLY_EGG_POWER: { [string]: { [string]: number } } = {
	Trias_1 = { Epic = 0.75, Legendary = 0.8, Mythic = 0.8 },
	Trias_2 = { Epic = 0.75, Legendary = 0.8, Mythic = 0.8 },
	-- 19.12.2026: Gewöhnliche aus dem letzten Münz-Ei doppelter Kampfwert (Common Shadow liegt zwischen Legendär und Mythisch)
	Trias_4 = { Common = 2 },
	-- 19.12.2026 (Wunsch des Nutzers: "Rare von Ei 1 im zweiten Zeitalter stärker"): ×1,45, damit bleibt Selten bei jeder
	-- Variante knapp unter Episch aus demselben Ei.
	Jura_1 = { Rare = 1.45 },
	-- 19.12.2026 (Wunsch des Nutzers: "Ei 3 bei Zeitalter 2 Common-Dinos deutlich stärker"): doppelter Kampfwert, dazu zählt
	-- das Herkunfts-Ei (COMMON_FROM_SOURCE_EGG). Bleibt knapp unter Selten aus demselben Ei.
	Jura_3 = { Common = 2 },
}

local function earlyEggFactor(id: string, eggId: string?): number
	local byRarity = if type(eggId) == "string" then EARLY_EGG_POWER[eggId] else nil
	local entry = if byRarity then DinoStats[id] else nil
	if byRarity == nil or entry == nil then
		return 1
	end
	return (byRarity[(entry :: any).rarity] or 1) ^ (1 / 3)
end

--- 19.12.2026 (Wunsch des Nutzers: "ein Triceratops aus dem Spezial-Ei darf nicht viel stärker sein als einer aus dem
--- Münz-Ei, die Werte sollen gleich sein; das Spezial-Ei soll einfach stärkere Dinos haben"): Arten mit einem normalen
--- Heim-Ei rechnen aus dem Spezial-Ei (Platz 7) wie aus dem besten normalen Ei, in dem sie liegen. Gilt auch für schon gezogene Dinos.
--- 19.12.2026 (später, "bei ALLEN Knochen-Eiern gleich stark wie bei den Münz-Eiern"): auch Platz 5 und 6. Arten mit einem
--- Münz-Heim-Ei rechnen aus jedem Knochen-Ei wie aus ihrem besten Münz-Ei. Arten, die es nur in Knochen-Eiern gibt, bleiben.
--- Unverändert: Arten, die es NUR im Spezial-Ei gibt (Secret), und Arten ohne Heim-Ei (Limited, Secret-Eier).
local specialStatEgg: { [string]: string } = {}
local function statEggOf(id: string, eggId: string?): string?
	if type(eggId) ~= "string" or type(id) ~= "string" then
		return eggId
	end
	local modules = loadBonusModules()
	local eggs = if modules then modules.Eggs else nil
	local source = if eggs and eggs.byId then eggs.byId[eggId] else nil
	if source == nil or source.slot < 5 or type(eggs.homeEggOf) ~= "function" then
		return eggId
	end
	local homeId = eggs.homeEggOf(id)
	local home = if homeId then eggs.byId[homeId] else nil
	if home == nil or home.slot == 7 or (home.slot >= 5 and source.slot ~= 7) then
		return eggId
	end
	local lastSlot = if home.slot <= 4 then 4 else 6
	-- Eine Art kann auch in einem besseren normalen Ei liegen (Auffüllen) und ist dort etwas stärker: bestes davon nehmen,
	-- sonst wäre sie aus dem teuren Spezial-Ei schwächer als aus Ei 4 oder 6.
	local cached = specialStatEgg[id]
	if cached ~= nil then
		return cached
	end
	local best = homeId :: string
	local bestFactor = dinoStatFactor(id, best) * boneEggBoost(best) * earlyEggFactor(id, best)
	for slot = 1, lastSlot do
		local egg = eggs.at(home.age, slot)
		if egg ~= nil and table.find(egg.pool, id) ~= nil then
			local factor = dinoStatFactor(id, egg.id) * boneEggBoost(egg.id) * earlyEggFactor(id, egg.id)
			if factor > bestFactor then
				best, bestFactor = egg.id, factor
			end
		end
	end
	specialStatEgg[id] = best
	return best
end

--- 22.12.2026 (Wunsch des Nutzers): der Gratis-Giganotosaurus wächst mit (egg = "Grow_<Zeitalter>", Config/Eggs.growAge).
--- Er rechnet nicht nach seinem Heim-Ei (Kreide), sondern nach dem Spezial-Ei des höchsten offenen Zeitalters. Mit diesem
--- Faktor ist er knapp unter dem Weihnachts-Dino gleicher Seltenheit (Icicle Triceratops) bei gleicher Variante.
local GROW_POWER = 0.97

--- 22.12.2026 (Wunsch des Nutzers): Weihnachts-Dinos je Zeitalter nachgestellt. In Trias alle wie bisher, danach immer etwas
--- stärker als der beste normale Dino ihrer Seltenheit. Nur Santa Rex ist schwächer, in Trias deutlich.
--- Faktor auf HP, Angriff und Verteidigung. Der Gratis-Giganotosaurus wächst wie Icicle Triceratops.
local CHRISTMAS_POWER: { [string]: { [string]: number } } = {
	XmasRaptor = { Trias = 1, Jura = 1.1, Kreide = 1.15, Eiszeit = 1.2 },
	XmasAnky = { Trias = 1, Jura = 1.1, Kreide = 1.2, Eiszeit = 1.25 },
	XmasLongneck = { Trias = 1, Jura = 1.15, Kreide = 1.25, Eiszeit = 1.3 },
	XmasTrike = { Trias = 1, Jura = 1.15, Kreide = 1.3, Eiszeit = 1.4 },
	SantaRex = { Trias = 0.35, Jura = 0.5, Kreide = 0.6, Eiszeit = 0.68 },
}

local function christmasPower(id: string, eggId: string?): number
	local byAge = CHRISTMAS_POWER[id]
	local age = if byAge and type(eggId) == "string" then string.match(eggId, "^(%a+)_") else nil
	return if byAge and age then byAge[age] or 1 else 1
end

local function growStatFactor(id: string, eggId: string?): number?
	local modules = if type(eggId) == "string" then loadBonusModules() else nil
	local eggs = if modules then modules.Eggs else nil
	local age = if eggs and type(eggs.growAge) == "function" then eggs.growAge(eggId) else nil
	local entry = if age then DinoStats[id] else nil
	local bonus = if entry then eggs.eggBonusOf(age .. "_7") else nil
	if entry == nil or type(bonus) ~= "number" then
		return nil
	end
	return (RARITY_POWER[(entry :: any).rarity] or 1) * bonus ^ (1 / 3) * GROW_POWER * (CHRISTMAS_POWER.XmasTrike[age] or 1)
end

function Data.getDinoStatFactor(id: string, eggId: string?): number
	if Dragons.kindOf(id) == "Hybrid" then
		eggId = nil -- wie bei den Dino-Hybriden zählt das Ei nicht
	end
	id = Dragons.sourceOf(id)
	local grown = growStatFactor(id, eggId)
	if grown ~= nil then
		return grown
	end
	eggId = statEggOf(id, eggId)
	return dinoStatFactor(id, eggId) * boneEggBoost(eggId) * earlyEggFactor(id, eggId) * christmasPower(id, eggId)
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
--- 15.12.2026 (Wunsch des Nutzers): Dinos VON SPIELERN aus Jura, Kreide und Eiszeit 5 % stärker (HP, Angriff,
--- Verteidigung). Gilt nicht für Trainer und Bots. Hybride: es zählt, ob ein Elternteil aus diesen Zeitaltern stammt.
local PLAYER_AGE_BOOST: { [string]: number } = { Jura = 1.05, Kreide = 1.05, Eiszeit = 1.05 }
--- 15.12.2026 (Wunsch des Nutzers): Dinos VON SPIELERN aus bestimmten Eiern je Seltenheit stärker (nicht Trainer/Bots,
--- nicht Hybride). Gilt nur für das Heim-Ei der Art. Wird zum Zeitalter-Bonus ADDIERT (z. B. 1 + 0,05 + 0,15 = 1,20).
local PLAYER_EGG_RARITY_BONUS: { [string]: { [string]: number } } = {
	Kreide_4 = { Rare = 0.15, Epic = 0.15, Legendary = 0.15, Mythic = 0.15 },
	Eiszeit_1 = { Common = 0.15, Rare = 0.15, Epic = 0.05, Legendary = 0.15 },
}

function Data.getPlayerBoost(id: string): number
	local shared = (script :: Instance).Parent
	local config = if shared then shared:FindFirstChild("Config") else nil
	local eggsModule = if config then config:FindFirstChild("Eggs") else nil
	local hybridsModule = if config then config:FindFirstChild("Hybrids") else nil
	if eggsModule == nil or hybridsModule == nil or type(id) ~= "string" then
		return 1
	end
	local Eggs = (require :: any)(eggsModule)
	id = Dragons.sourceOf(id)
	local ids = { id }
	if HybridStats[id] ~= nil then
		local ok, def = pcall((require :: any)(hybridsModule).get, id)
		ids = if ok and type(def) == "table" and type(def.parents) == "table" then def.parents else {}
	end
	local best = 1
	for _, dinoId in ids do
		local age = Eggs.ageOf(dinoId)
		best = math.max(best, if age then PLAYER_AGE_BOOST[age] or 1 else 1)
	end
	local bonus = 0
	if HybridStats[id] == nil then
		local byRarity = PLAYER_EGG_RARITY_BONUS[Eggs.homeEggOf(id) or ""]
		local rarity = Data.getRarity(id)
		if byRarity and rarity then
			bonus = byRarity[rarity] or 0
		end
	end
	return best + bonus
end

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
