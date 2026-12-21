--!strict
--[[
	MatchmakingService/BotTeam.luau – Team eines Ersatz-Bots nach dem Stärkewert (Agent 24).

	Der Bot bekommt ein Team, das so stark ist wie das des Spielers (Zielwert kommt vom Aufrufer,
	schon mit der Zufalls-Streuung Config.Matchmaking.bot.strengthVariance):
	  - pro Platz ein zufälliger Dino derselben Seltenheit wie der Spieler-Dino an diesem Platz,
	    mit Chance bot.rarityShiftChance eine Stufe höher oder tiefer (glaubwürdiger, keine Kopie),
	  - Hybrid an denselben Plätzen wie beim Spieler (bot.copyHybrids; seit 07.12.2026 mit eigenem Stärke-Faktor
	    pro Hybrid, der Bot bevorzugt einen Hybriden, dessen nötiges Level passt), gleiche Variante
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
local Dragons = requireChild(Shared:WaitForChild("Config"), "Dragons")

local BotTeam = {}

export type BotDino = {
	dinoId: string,
	level: number,
	variant: string,
	fossilized: boolean,
}

--- Dino-IDs je Art ("D" = Dino, "H" = Hybrid) und Seltenheit, sortiert (einmal gebaut).
local poolCache: { [string]: { string } } = {}

--- dragon (20.12.2026): Drachen statt Dinos (Gegner eines Drachen-Teams), gibt es nur mit Config/Dragons.live.
local function getPool(isHybrid: boolean, rarity: string, dragon: boolean?): { string }
	if dragon and not isHybrid then
		local dragons = poolCache["R:" .. rarity]
		if dragons == nil then
			dragons = {}
			for _, dinoId in getPool(false, rarity) do
				table.insert(dragons, Dragons.idFor(dinoId))
			end
			poolCache["R:" .. rarity] = dragons
		end
		return dragons
	end
	local key = (if isHybrid then "H:" else "D:") .. rarity
	local cached = poolCache[key]
	if cached ~= nil then
		return cached
	end
	local source = if isHybrid then GameData.HybridStats else GameData.DinoStats
	local list: { string } = {}
	for dinoId, entry in source do
		if type(entry) == "table" and entry.rarity == rarity and rarity ~= "Godly" and entry.limited ~= true and GameData.getKind(dinoId) ~= nil then -- 18.12.2026: keine Limited-Dinos (Shop) in Bot-Teams
			table.insert(list, dinoId)
		end
	end
	table.sort(list)
	poolCache[key] = list
	return list
end

--[[
	Zufällige noch nicht benutzte ID aus einer Liste. nil, wenn keine frei ist.
	fits (optional): IDs, für die fits(id) true ist, werden bevorzugt (nur wenn es keine gibt, alle freien).
	Seit 07.12.2026 hat jeder Hybrid seinen eigenen Stärke-Faktor (×1,17–1,23); so nimmt der Bot einen Hybriden,
	dessen nötiges Level zwischen 1 und Max liegt, statt bei Level 1 über dem Ziel zu landen.
]]
local function pickUnused(pool: { string }, used: { [string]: boolean }, rng: Random, fits: ((string) -> boolean)?): string?
	local free: { string } = {}
	local fitting: { string } = {}
	for _, dinoId in pool do
		if not used[dinoId] then
			table.insert(free, dinoId)
			if fits ~= nil and fits(dinoId) then
				table.insert(fitting, dinoId)
			end
		end
	end
	local list = if #fitting > 0 then fitting else free
	if #list == 0 then
		return nil
	end
	return list[rng:NextInteger(1, #list)]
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
	local refDragon = Dragons.dinoOf(reference.dinoId) ~= nil
	local variant: string = if botConfig.copyVariants and type(reference.variant) == "string"
		then reference.variant
		else "None"
	local fossilized = reference.fossilized == true

	local kinds: { boolean } = if refHybrid and botConfig.copyHybrids then { true, false } else { false }
	local rarities = rarityOrderFor(refRarity, rng)
	-- Passt das nötige Level (ohne Fossil) zwischen 1 und Max? Bei normalen Dinos einer Seltenheit für alle gleich,
	-- bei Hybriden je nach Hybrid-Faktor verschieden.
	local function fits(dinoId: string): boolean
		local _, _, inRange = Strength.levelFor(dinoId, variant, false, target)
		return inRange
	end
	local chosen: BotDino? = nil
	local chosenStrength = 0
	for rarityIndex, rarity in rarities do
		local isOwnRarity = rarityIndex == #rarities
		for _, isHybrid in kinds do
			local dinoId = pickUnused(getPool(isHybrid, rarity, refDragon), used, rng, if isHybrid then fits else nil)
			if dinoId ~= nil then
				local dino, strength = tryCandidate(dinoId, variant, fossilized, target, not isOwnRarity)
				if dino ~= nil then
					chosen, chosenStrength = dino, strength
					break
				end
			end
		end
		if chosen ~= nil then
			break
		end
	end

	-- Letzter Ausweg (alle Arten der Seltenheit schon im Team): dieselbe Art wie der Spieler.
	if chosen == nil then
		chosen, chosenStrength = tryCandidate(reference.dinoId, variant, fossilized, target, false)
	end

	-- Seit 07.12.2026: Bleibt der Platz trotz Level 1 bzw. Max deutlich neben dem Ziel (z. B. zweiter
	-- Legendär-Hybrid auf Level 990, es gibt nur einen Legendär-Hybriden, ein normaler Legendär-Dino ist ~20 %
	-- schwächer), nimmt der Bot eine Stufe höher bzw. tiefer, wenn das genauer passt.
	local maxDeviation: number = tonumber(botConfig.maxSlotDeviation) or 0.03
	if chosen ~= nil and target > 0 and math.abs(chosenStrength - target) / target > maxDeviation then
		local order: { string } = Balance.RarityOrder
		local index = table.find(order, refRarity)
		local neighbor = if index == nil then nil elseif chosenStrength < target then order[index + 1] else order[index - 1]
		if neighbor ~= nil then
			for _, isHybrid in kinds do
				local dinoId = pickUnused(getPool(isHybrid, neighbor, refDragon), used, rng, if isHybrid then fits else nil)
				if dinoId ~= nil then
					local dino, strength = tryCandidate(dinoId, variant, fossilized, target, true)
					if dino ~= nil and math.abs(strength - target) < math.abs(chosenStrength - target) then
						chosen, chosenStrength = dino, strength
						break
					end
				end
			end
		end
	end

	if chosen ~= nil then
		used[chosen.dinoId] = true
	end
	return chosen, chosenStrength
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
