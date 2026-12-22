--!strict
--[[
	MatchmakingService/BotTeam.luau – welche Dinos ein Ersatz-Bot mitbringt (Agent 24, neu 22.12.2026).

	Hier wird nur AUSGEWÄHLT: pro Platz ein anderer Dino, der zum Spieler-Dino an diesem Platz passt.
	  - dieselbe Seltenheit, mit Chance bot.rarityShiftChance eine Stufe höher oder tiefer,
	  - eine Art, die von Natur aus etwa so stark ist (also meist aus demselben Zeitalter),
	  - fast dasselbe Level, gleiche Variante (bot.copyVariants), gleich fossilisiert,
	  - Hybrid gegen Hybrid (bot.copyHybrids), Drache gegen Drache, keine Art doppelt.

	Die KAMPFWERTE gleicht danach BattleService/Fighters.matchTo an den Spieler-Dino desselben Platzes an.
	Vorher sollte das allein das Level schaffen. Das ging nicht: Ein Bär aus der Eiszeit hat schon auf Level 1
	über 600'000 HP, ein legendärer Dino aus der Trias nur ein paar Tausend.

	Ergebnis: { { dinoId, level, variant, fossilized }, … } für BattleService.startBattle (Bot-Beschreibung `team`).
	nil bei ungültigem Team (dann baut BattleService selbst ein Ersatz-Team nach dem Gegner).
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

--- Arten bis zu diesem Unterschied (Faktor) der natürlichen Stärke gelten als passend.
local CLOSE_FACTOR = 1.5
--- Gibt es weniger passende Arten, zählen die nächsten dazu (Abwechslung).
local MIN_CHOICES = 4
--- Level des Bot-Dinos: höchstens so viel neben dem des Spieler-Dinos (Anteil).
local LEVEL_SPREAD = 0.05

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

--- Seltenheiten für einen Platz, erste zuerst: evtl. eine Stufe daneben, dann die eigene, dann die Nachbarn als Ersatz.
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
	for _, neighbor in { order[index - 1] or "", order[index + 1] or "" } do
		if neighbor ~= "" then
			table.insert(result, neighbor)
		end
	end
	return result
end

--- Zufällige noch nicht benutzte Art, deren Stärke bei diesem Level nahe an `target` liegt. nil, wenn keine frei ist.
local function pickClose(pool: { string }, used: { [string]: boolean }, like: BotDino, target: number, rng: Random): string?
	local free: { { id: string, distance: number } } = {}
	for _, dinoId in pool do
		if not used[dinoId] then
			local strength = Strength.ofDino({ dinoId = dinoId, level = like.level, variant = like.variant, fossilized = like.fossilized })
			if strength > 0 then
				table.insert(free, { id = dinoId, distance = math.abs(math.log(strength / target)) })
			end
		end
	end
	if #free == 0 then
		return nil
	end
	table.sort(free, function(a, b)
		return if a.distance ~= b.distance then a.distance < b.distance else a.id < b.id
	end)
	local count = 0
	for index, entry in free do
		if index <= MIN_CHOICES or entry.distance <= math.log(CLOSE_FACTOR) then
			count = index
		end
	end
	return free[rng:NextInteger(1, count)].id
end

local function planSlot(reference: any, used: { [string]: boolean }, rng: Random): BotDino?
	local target = Strength.ofDino(reference)
	if target <= 0 then
		return nil
	end
	local botConfig = Config.Matchmaking.bot
	local refLevel: number = if type(reference.level) == "number" and reference.level == reference.level then reference.level else 1
	local bot: BotDino = {
		dinoId = reference.dinoId,
		level = math.clamp(math.floor(refLevel * (1 + (rng:NextNumber() * 2 - 1) * LEVEL_SPREAD) + 0.5), 1, Balance.Level.max),
		variant = if botConfig.copyVariants and type(reference.variant) == "string" then reference.variant else "None",
		fossilized = reference.fossilized == true,
	}
	if bot.fossilized then
		bot.level = math.max(bot.level, math.min(refLevel, Config.Leveling.fossilize.requiredLevel))
	end
	local isHybrid = GameData.getKind(reference.dinoId) == "Hybrid" and botConfig.copyHybrids == true
	local dragon = Dragons.dinoOf(reference.dinoId) ~= nil
	for _, rarity in rarityOrderFor(GameData.getRarity(reference.dinoId) or "Common", rng) do
		for _, hybrid in if isHybrid then { true, false } else { false } do
			local dinoId = pickClose(getPool(hybrid, rarity, dragon), used, bot, target, rng)
			if dinoId ~= nil then
				bot.dinoId = dinoId
				used[dinoId] = true
				return bot
			end
		end
	end
	return bot -- letzter Ausweg: dieselbe Art wie der Spieler
end

--- Baut das Bot-Team. reference = Team-Dinos des Spielers ({ dinoId, level, variant, fossilized, egg }).
function BotTeam.build(reference: { any }, rng: Random?): { BotDino }?
	if type(reference) ~= "table" or #reference ~= Config.Battle.teamSize then
		return nil
	end
	local random = rng or Random.new()
	local team: { BotDino } = {}
	local used: { [string]: boolean } = {}
	for index, dino in reference do
		local bot = planSlot(dino, used, random)
		if bot == nil then
			return nil
		end
		team[index] = bot
	end
	return team
end

return BotTeam
