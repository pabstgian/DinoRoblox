--!strict
--[[
	MatchmakingService/BotTeam.luau – Team eines Ersatz-Bots nach dem Stärkewert (Agent 24).

	Der Bot bekommt ein Team, das so stark ist wie das des Spielers (Zielwert kommt vom Aufrufer,
	schon mit der Zufalls-Streuung Config.Matchmaking.bot.strengthVariance):
	  - pro Platz ein zufälliger Dino derselben Seltenheit wie der Spieler-Dino an diesem Platz,
	    mit Chance bot.rarityShiftChance eine Stufe höher oder tiefer (glaubwürdiger, keine Kopie),
	  - Hybrid an denselben Plätzen wie beim Spieler (bot.copyHybrids), gleiche Variante
	    (bot.copyVariants), fossilisiert nur, wenn der Spieler-Dino es ist und das Level reicht,
	  - das Level wird so gewählt, dass die Stärke des Platzes passt. Rundungs- und Grenzfehler
	    gleichen die folgenden Plätze aus.
	  - keine Dino-Art doppelt im Bot-Team.

	Ergebnis: { { dinoId, level, variant, fossilized }, … } für BattleService.startBattle
	(Bot-Beschreibung `team`). nil, wenn kein vollständiges Team möglich ist (dann baut
	BattleService selbst ein Ersatz-Team nach dem Gegner).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function requireChild(parent: Instance, name: string): any
	return (require :: any)(parent:WaitForChild(name))
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = requireChild(Shared, "Config")
local GameData = requireChild(Shared, "Data")

local Strength = requireChild(script.Parent, "Strength")

local Balance = GameData.Balance

local BotTeam = {}

export type BotDino = {
	dinoId: string,
	level: number,
	variant: string,
	fossilized: boolean,
}

--- Dino-IDs je Art ("D" = Dino, "H" = Hybrid) und Seltenheit, sortiert (einmal gebaut).
local poolCache: { [string]: { string } } = {}

local function getPool(isHybrid: boolean, rarity: string): { string }
	local key = (if isHybrid then "H:" else "D:") .. rarity
	local cached = poolCache[key]
	if cached ~= nil then
		return cached
	end
	local source = if isHybrid then GameData.HybridStats else GameData.DinoStats
	local list: { string } = {}
	for dinoId, entry in source do
		if type(entry) == "table" and entry.rarity == rarity and GameData.getKind(dinoId) ~= nil then
			table.insert(list, dinoId)
		end
	end
	table.sort(list)
	poolCache[key] = list
	return list
end

--- Zufällige noch nicht benutzte ID aus einer Liste. nil, wenn keine frei ist.
local function pickUnused(pool: { string }, used: { [string]: boolean }, rng: Random): string?
	local free: { string } = {}
	for _, dinoId in pool do
		if not used[dinoId] then
			table.insert(free, dinoId)
		end
	end
	if #free == 0 then
		return nil
	end
	return free[rng:NextInteger(1, #free)]
end

--- Seltenheiten, die für einen Platz probiert werden (erste zuerst). Die eigene Seltenheit steht
--- immer am Ende als sichere Wahl.
local function rarityOrderFor(rarity: string, rng: Random): { string }
	local order: { string } = Balance.RarityOrder
	local index = table.find(order, rarity)
	if index == nil then
		return { rarity }
	end
	local result: { string } = {}
	if rng:NextNumber() < Config.Matchmaking.bot.rarityShiftChance then
		local step = if rng:NextNumber() < 0.5 then -1 else 1
		local shifted = order[index + step] or order[index - step]
		if shifted ~= nil then
			table.insert(result, shifted)
		end
	end
	table.insert(result, rarity)
	return result
end

--[[
	Eine Dino-Art für einen Platz: Level so, dass die Stärke `target` möglichst genau trifft.
	Ist der Spieler-Dino fossilisiert, werden "fossilisiert" (erst ab dem Fossil-Level möglich) und
	"nicht fossilisiert" verglichen; das genauere gewinnt.
	`mustFit` = true: nur annehmen, wenn das nötige Level zwischen 1 und Max liegt (für die
	verschobene Seltenheit). Rückgabe: (Dino, Stärke) oder nil.
]]
local function tryCandidate(
	dinoId: string,
	variant: string,
	fossilized: boolean,
	target: number,
	mustFit: boolean
): (BotDino?, number)
	local required: number = Config.Leveling.fossilize.requiredLevel
	local options: { boolean } = if fossilized then { true, false } else { false }
	local best: BotDino? = nil
	local bestStrength = 0
	local bestError = math.huge
	for _, fossil in options do
		local level, strength, inRange = Strength.levelFor(dinoId, variant, fossil, target)
		if level ~= nil and fossil and level < required then
			-- Fossilisieren geht erst ab dem Fossil-Level.
			level = required
			strength = Strength.ofDino({ dinoId = dinoId, level = required, variant = variant, fossilized = true })
			inRange = false
		end
		if level ~= nil and (inRange or not mustFit) then
			local deviation = math.abs(strength - target)
			if deviation < bestError then
				bestError = deviation
				bestStrength = strength
				best = {
					dinoId = dinoId,
					level = level,
					variant = variant,
					fossilized = fossil,
				}
			end
		end
	end
	return best, bestStrength
end

local function planSlot(reference: any, target: number, used: { [string]: boolean }, rng: Random): (BotDino?, number)
	local botConfig = Config.Matchmaking.bot
	local refRarity: string = GameData.getRarity(reference.dinoId) or "Common"
	local refHybrid = GameData.getKind(reference.dinoId) == "Hybrid"
	local variant: string = if botConfig.copyVariants and type(reference.variant) == "string"
		then reference.variant
		else "None"
	local fossilized = reference.fossilized == true

	local kinds: { boolean } = if refHybrid and botConfig.copyHybrids then { true, false } else { false }
	local rarities = rarityOrderFor(refRarity, rng)
	for rarityIndex, rarity in rarities do
		local isOwnRarity = rarityIndex == #rarities
		for _, isHybrid in kinds do
			local dinoId = pickUnused(getPool(isHybrid, rarity), used, rng)
			if dinoId ~= nil then
				local dino, strength = tryCandidate(dinoId, variant, fossilized, target, not isOwnRarity)
				if dino ~= nil then
					used[dinoId] = true
					return dino, strength
				end
			end
		end
	end

	-- Letzter Ausweg (alle Arten der Seltenheit schon im Team): dieselbe Art wie der Spieler.
	local dino, strength = tryCandidate(reference.dinoId, variant, fossilized, target, false)
	if dino ~= nil then
		used[dino.dinoId] = true
	end
	return dino, strength
end

--[[
	Baut das Bot-Team. reference = Team-Dinos des Spielers ({ dinoId, level, variant, fossilized }),
	targetStrength = gewünschte Team-Stärke des Bots. Rückgabe nil, wenn das nicht geht.
]]
function BotTeam.build(reference: { any }, targetStrength: number, rng: Random?): { BotDino }?
	local size: number = Config.Battle.teamSize
	if type(reference) ~= "table" or #reference ~= size then
		return nil
	end
	if type(targetStrength) ~= "number" or targetStrength ~= targetStrength or targetStrength <= 0 then
		return nil
	end
	local random = rng or Random.new()

	local refStrengths: { number } = {}
	local remainingRef = 0
	for index, dino in reference do
		local value = Strength.ofDino(dino)
		if value <= 0 then
			return nil
		end
		refStrengths[index] = value
		remainingRef += value
	end

	local team: { BotDino } = {}
	local used: { [string]: boolean } = {}
	local remainingTarget = targetStrength
	for index, dino in reference do
		-- Anteil dieses Platzes am Rest: Abweichungen früherer Plätze werden ausgeglichen.
		local share = refStrengths[index] / math.max(remainingRef, 1e-6)
		local slotTarget = math.max(remainingTarget * share, 1)
		local botDino, achieved = planSlot(dino, slotTarget, used, random)
		if botDino == nil then
			return nil
		end
		team[index] = botDino
		remainingTarget -= achieved
		remainingRef -= refStrengths[index]
	end
	return team
end

return BotTeam
