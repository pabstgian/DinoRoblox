--!strict
--[[
	BattleService/Fighters.luau – macht aus Dinos (Profil-Einträge, Bot-Vorgaben, Boss-Vorlage)
	die Kämpfer-Vorgaben für die Kampf-Engine.

	Eine Kämpfer-Vorgabe ist eine MOMENTAUFNAHME beim Kampfstart. Was danach mit dem Dino im
	Profil passiert (Level-Up, Verkauf …), ändert den laufenden Kampf nicht.

	Werte: LevelingService.getStats(dino) (Agent 19). Fehlt der Dienst, rechnet dieses Modul selbst
	mit Shared.Data.Balance (Level, Variante) und Config.Leveling.fossilize.
	Passiv-Effekte der Hybride sind in den Werten NICHT enthalten; die wertet die Engine aus.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function requireChild(parent: Instance, name: string): any
	return (require :: any)(parent:WaitForChild(name))
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = requireChild(Shared, "Config")
local GameData = requireChild(Shared, "Data")
local BattleShared = requireChild(Shared, "Battle")

local Rules = BattleShared.Rules
local Balance = GameData.Balance
-- 12.12.2026: 48 Kreaturen als Trainer-Gegner (Shared/Data/CreatureStats.luau)
local CreatureStats = requireChild(Shared:WaitForChild("Data"), "CreatureStats")

local Fighters = {}

export type Stats = { hp: number, attack: number, defense: number, speed: number }

export type FighterSpec = {
	--- uid im Profil des Spielers (nil bei Bots und beim Boss).
	uid: string?,
	dinoId: string,
	variant: string,
	level: number,
	isHybrid: boolean,
	fossilized: boolean,
	rarity: string,
	stats: Stats,
	special: { id: string, name: string, power: number, type: string, params: { [string]: any } },
	passive: { id: string, params: { [string]: any } }?,
	tags: { string },
	combo: { chargeSeconds: number, circles: number, lifetime: number, windowScale: number },
	--- Nur beim Event-Boss (Config.Battle.eventBosses): Attacken der Reihe nach, eigene Super.
	specials: { any }?,
	superSpecial: any?,
	--- Nur beim Event-Boss: Schaden als Anteil vom Leben des Ziels (Engine.percentHit).
	percentDamage: { normal: number, special: number }?,
	--- Nur im Event-Kampf: kleineres Team mit mehr HP je Dino, darum kleinerer Anteil je Treffer (levelParty).
	percentShare: number?,
	--- Nur beim Boss: Angaben für die Anzeige.
	boss: { id: string, displayName: string, modelDinoId: string, modelScale: number }?,
}

local function levelingService(): any
	local ok, service = pcall(function()
		return (require :: any)(script.Parent.Parent:FindFirstChild("LevelingService"))
	end)
	if ok and type(service) == "table" then
		return service
	end
	return nil
end

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function validStats(stats: any): boolean
	return type(stats) == "table"
		and isFiniteNumber(stats.hp)
		and stats.hp >= 1
		and isFiniteNumber(stats.attack)
		and stats.attack >= 1
		and isFiniteNumber(stats.defense)
		and stats.defense >= 0
		and isFiniteNumber(stats.speed)
		and stats.speed >= 1
end

--- Eigene Berechnung (Ersatz, falls LevelingService fehlt).
local function fallbackStats(dinoId: string, level: number, variant: string, fossilized: boolean, egg: string?): Stats?
	local stats = GameData.getStatsAtLevel(dinoId, level)
	if stats == nil then
		return nil
	end
	local factor = Balance.variantFactor(variant, GameData.getRarity(dinoId))
	-- mega fast-paced 08.12.2026: Etappen-Bonus wie Leveling.getStats
	if type(GameData.getDinoStatFactor) == "function" then
		factor *= GameData.getDinoStatFactor(dinoId, egg) -- 13.12.2026: mit Herkunfts-Ei
	elseif type(GameData.getStageStatFactor) == "function" then
		factor *= GameData.getStageStatFactor(dinoId)
	end
	if fossilized then
		local fossil = Config.Leveling.fossilize
		factor *= if fossil and type(fossil.statMultiplier) == "number" then fossil.statMultiplier else 1
	end
	return {
		hp = math.max(1, math.floor(stats.hp * factor + 0.5)),
		attack = math.max(1, math.floor(stats.attack * factor + 0.5)),
		defense = math.max(1, math.floor(stats.defense * factor + 0.5)),
		speed = stats.speed,
	}
end

--- Kampfwerte eines Dinos ohne Passiv.
function Fighters.getStats(dino: any): Stats?
	local dinoId: string = dino.dinoId
	local level: number = if isFiniteNumber(dino.level) then math.clamp(math.floor(dino.level), 1, Balance.Level.max) else 1
	local variant: string = if type(dino.variant) == "string" then dino.variant else "None"
	local fossilized = dino.fossilized == true
	local egg: string? = if type(dino.egg) == "string" then dino.egg else nil

	if GameData.getKind(dinoId) == nil then
		return nil
	end

	local service = levelingService()
	if service and type(service.getStats) == "function" then
		local ok, stats = pcall(service.getStats, {
			dinoId = dinoId,
			level = level,
			variant = variant,
			fossilized = fossilized,
			isHybrid = dino.isHybrid == true,
			egg = egg,
		})
		if ok and validStats(stats) then
			return { hp = stats.hp, attack = stats.attack, defense = stats.defense, speed = stats.speed }
		end
	end
	return fallbackStats(dinoId, level, variant, fossilized, egg)
end

--[[
	Kämpfer-Vorgabe aus einem Dino (Profil-Eintrag oder Bot-Vorgabe { dinoId, level, variant? … }).
	Rückgabe nil, wenn die Dino-ID unbekannt ist.
]]
function Fighters.fromDino(dino: any): FighterSpec?
	if type(dino) ~= "table" or type(dino.dinoId) ~= "string" then
		return nil
	end
	local dinoId: string = dino.dinoId
	local creature = CreatureStats.get(dinoId)
	if creature ~= nil then
		return Fighters.fromCreature(dino, creature)
	end
	local kind = GameData.getKind(dinoId)
	if kind == nil then
		return nil
	end
	local stats = Fighters.getStats(dino)
	local special = GameData.getSpecial(dinoId)
	local rarity = GameData.getRarity(dinoId)
	if stats == nil or special == nil or rarity == nil then
		return nil
	end
	local passive = GameData.getPassive(dinoId)

	return {
		uid = if type(dino.uid) == "string" then dino.uid else nil,
		dinoId = dinoId,
		variant = if type(dino.variant) == "string" then dino.variant else "None",
		level = if isFiniteNumber(dino.level) then math.clamp(math.floor(dino.level), 1, Balance.Level.max) else 1,
		isHybrid = kind == "Hybrid" or requireChild(Shared:WaitForChild("Config"), "Dragons").kindOf(dinoId) == "Hybrid", -- 22.12.2026: auch Hybrid-Drachen (Traits)
		fossilized = dino.fossilized == true,
		rarity = rarity,
		stats = stats,
		special = {
			id = special.id,
			name = special.name,
			power = special.power,
			type = special.type,
			params = special.params or {},
		},
		passive = if passive then { id = passive.id, params = passive.params or {} } else nil,
		tags = GameData.getTags(dinoId) or {},
		combo = Rules.getComboSpec(rarity),
		boss = nil,
	}
end

--[[
	Kämpfer-Vorgabe einer Kreatur (nur Trainer-Gegner, 12.12.2026). Werte, Seltenheit und Combo kommen vom Dino, dessen
	Platz sie im Team übernimmt (statsFrom): Stärke jedes Kampfs bleibt gleich. Die Spezial ist von attackFrom
	abgeschaut (CreatureStats.special). dinoId bleibt die Kreatur, damit der Client ihr Modell und ihren Namen zeigt.
]]
function Fighters.fromCreature(dino: any, creature: any): FighterSpec?
	local statsId: string = creature.statsFrom
	local stats = Fighters.getStats({
		dinoId = statsId,
		level = dino.level,
		variant = dino.variant,
		fossilized = dino.fossilized,
	})
	local special = CreatureStats.special(dino.dinoId, GameData.DinoStats, Balance)
	local rarity = GameData.getRarity(statsId)
	if stats == nil or special == nil or rarity == nil then
		return nil
	end
	return {
		uid = nil,
		dinoId = dino.dinoId,
		variant = if type(dino.variant) == "string" then dino.variant else "None",
		level = if isFiniteNumber(dino.level) then math.clamp(math.floor(dino.level), 1, Balance.Level.max) else 1,
		isHybrid = false,
		fossilized = dino.fossilized == true,
		rarity = rarity,
		stats = stats,
		special = {
			id = special.id,
			name = special.name,
			power = special.power,
			type = special.type,
			params = special.params or {},
		},
		passive = nil,
		tags = table.clone(creature.tags),
		combo = Rules.getComboSpec(rarity),
		boss = nil,
	}
end

--- Werte, mit denen ein Kämpfer wirklich antritt: mit Rebirth-Traits (spec.trait) und festem Passiv "StatBonus".
--- Rückgabe: { hp, attack, defense } und die Boni (Anteile).
local function effectiveStats(spec: any): ({ [string]: number }, { [string]: number })
	local trait = if type(spec.trait) == "table" then spec.trait else {}
	local passive = if spec.passive and spec.passive.id == "StatBonus" and type(spec.passive.params.stats) == "table"
		then spec.passive.params.stats
		else {}
	local values, bonuses = {}, {}
	for _, key in { "hp", "attack", "defense" } do
		local bonus = (tonumber(passive[key]) or 0) + math.max(tonumber(trait[key]) or 0, 0)
		bonuses[key] = math.max(bonus, -0.9)
		values[key] = spec.stats[key] * (1 + bonuses[key])
	end
	values.attack *= 1 + math.max(tonumber(trait.damagePct) or 0, 0) * 0.65 -- Schaden wächst mit Angriff^1,5
	return values, bonuses
end

--[[
	22.12.2026 (Wunsch des Nutzers: "die Bot-Gegner müssen gleich stark sein wie ich"): Ersatz-Bots bekommen die Kampfwerte
	des Spieler-Dinos am selben Platz × factor. Die Art darf nur wenig davon abweichen (zäh oder angriffslustig, bis
	LEAN: mehr HP heisst gleich viel weniger Angriff), dazu Tempo und Spezial-Stärke bis SPREAD. Nur für Bots der
	Gegnersuche, nie für Trainer, Boss oder Spieler.
]]
local LEAN = 1.06
local SPREAD = 0.07

function Fighters.matchTo(fighters: { any }, reference: { any }, factor: number)
	for index, spec in fighters do
		local ref = reference[index] or reference[#reference]
		if ref ~= nil then
			local goal = effectiveStats(ref)
			local own, bonuses = effectiveStats(spec)
			local lean = math.clamp(((own.hp / goal.hp) / (own.attack / goal.attack)) ^ 0.5, 1 / LEAN, LEAN)
			local wanted = { hp = goal.hp * factor * lean, attack = goal.attack * factor / lean, defense = goal.defense * factor }
			for key, value in wanted do
				spec.stats[key] = math.max(1, math.floor(value / (1 + bonuses[key]) + 0.5))
			end
			spec.stats.speed = math.clamp(spec.stats.speed, ref.stats.speed * (1 - SPREAD), ref.stats.speed * (1 + SPREAD))
			spec.special.power = math.clamp(spec.special.power, ref.special.power * (1 - SPREAD), ref.special.power * (1 + SPREAD))
		end
	end
end

--[[
	21.12.2026 Event-Boss: Alle in der Gruppe kämpfen so stark wie der Stärkste (Durchschnitt des Teams), damit Anfänger
	mithelfen können. Das Verhältnis der Dinos im eigenen Team bleibt. Nur die Vorgaben dieses Kampfs, nie der Spielstand.
	Teams mit weniger als `size` Dinos bekommen entsprechend mehr HP. Rückgabe: Vergleichswerte und
	geschätzter Schaden der Gruppe pro Sekunde, beides für Fighters.boss.
]]
function Fighters.levelParty(teams: { { any } }, size: number): ({ any }, number)
	local best = { hp = 1, attack = 1, defense = 1 }
	local means = {}
	for i, team in teams do
		local mean = { hp = 0, attack = 0, defense = 0 }
		for _, spec in team do
			for key in mean do
				mean[key] += spec.stats[key] / #team
			end
		end
		for key in mean do
			best[key] = math.max(best[key], mean[key])
		end
		means[i] = mean
	end
	local reference, dps = {}, 0
	local interval = tonumber(Config.Battle.autoAttackIntervalSeconds) or 1.5
	for i, team in teams do
		for _, spec in team do
			local stats = table.clone(spec.stats)
			for key, top in best do
				stats[key] = math.max(1, math.floor(stats[key] * top / math.max(means[i][key], 1) + 0.5))
			end
			table.insert(reference, { stats = table.clone(stats), level = spec.level })
			-- Geschätzter Schaden pro Sekunde (normale Treffer, Spezial und Super): daraus wird das Boss-Leben,
			-- damit der Kampf mit jedem Team etwa gleich lang dauert.
			local hit = Balance.normalHitDamage(stats.attack, best.defense) * 2.6
			local perSecond = 1 / Balance.attackInterval(stats.speed, interval)
				+ spec.special.power * 1.15 / (spec.combo.chargeSeconds + 2.5)
			-- Volle Teams machen mehr Schaden (frische Dinos nach jedem Wechsel; gemessen in der Simulation)
			dps += hit * perSecond / #team * (0.78 + 0.22 * #team)
			local more = math.max(1, size / #team) ^ 1.2
			stats.hp = math.floor(stats.hp * more + 0.5)
			-- Zuschlag für kleine Teams: ein einzelner Dino bekommt Flächen-Treffer nur einmal ab (22.12.2026)
			local small = Config.Battle.eventBosses.SantaClausRex.smallTeam
			spec.percentShare = (small and small[#team] or 1) / more
			spec.stats = stats
		end
	end
	return reference, dps
end

--[[
	Boss-Vorgabe. Die Werte richten sich nach dem Durchschnitt aller Spieler-Kämpfer:
	    HP          = Ø HP × hpFactor × (1 + (Spieler - 1) × hpPerExtraPlayer)
	    Angriff     = Ø Angriff × attackFactor × (1 + (Spieler - 2) × attackPerExtraPlayer)
	    Verteidigung = Ø Verteidigung × defenseFactor
]]
function Fighters.boss(bossDef: any, playerFighters: { FighterSpec }, playerCount: number, partyDps: number?): FighterSpec
	local sumHp, sumAttack, sumDefense, sumLevel = 0, 0, 0, 0
	local count = math.max(#playerFighters, 1)
	for _, fighter in playerFighters do
		sumHp += fighter.stats.hp
		sumAttack += fighter.stats.attack
		sumDefense += fighter.stats.defense
		sumLevel += fighter.level
	end
	if #playerFighters == 0 then
		sumHp, sumAttack, sumDefense, sumLevel = Balance.ReferenceHp, 100, 100, 1
	end

	local raid = Config.Battle.bossRaid
	local minPlayers = if bossDef.event == true then 1 else raid.minPlayers
	assert(playerCount >= minPlayers and playerCount <= raid.maxPlayers and playerCount % 1 == 0, "Invalid raid party size")
	local hpScale = 1 + (playerCount - 1) * raid.hpPerExtraPlayer
	local extra = math.max(0, playerCount - raid.minPlayers)
	local baseAttack = math.max(1, math.round(sumAttack / count * bossDef.attackFactor))
	-- Keep the increase visible even for an unusually low-stat starter team.
	local attackBonus = math.max(extra, math.round(baseAttack * extra * raid.attackPerExtraPlayer))
	local hp = sumHp / count * bossDef.hpFactor * hpScale
	if bossDef.event == true and partyDps ~= nil then
		hp = partyDps * bossDef.fightSeconds * (if bossDef.hpShare then bossDef.hpShare[playerCount] or 1 else 1)
	end
	local percent: { normal: number, special: number }? = nil
	if bossDef.percentNormal and bossDef.percentSpecial then
		percent = { normal = bossDef.percentNormal[playerCount], special = bossDef.percentSpecial[playerCount] }
	end
	if bossDef.event == true and playerCount == 1 then
		baseAttack = math.max(1, math.round(baseAttack * (bossDef.soloAttack or 1)))
	end
	local comboBase = Rules.getComboSpec("Legendary")

	return {
		-- 21.12.2026 Event-Boss: mehrere Attacken der Reihe nach und eigene Super (Engine.startCombo/startSuper)
		specials = bossDef.specials,
		superSpecial = bossDef.superSpecial,
		percentDamage = percent,
		uid = nil,
		dinoId = bossDef.modelDinoId,
		variant = "None",
		level = math.max(1, math.floor(sumLevel / count + 0.5)),
		isHybrid = false,
		fossilized = false,
		rarity = "Legendary",
		stats = {
			hp = math.max(1, math.floor(hp + 0.5)),
			attack = baseAttack + attackBonus,
			defense = math.max(1, math.floor(sumDefense / count * bossDef.defenseFactor + 0.5)),
			speed = bossDef.speed,
		},
		special = {
			id = bossDef.special.id,
			name = bossDef.special.name,
			power = bossDef.special.power,
			type = bossDef.special.type,
			params = bossDef.special.params or {},
		},
		passive = nil,
		tags = bossDef.tags or {},
		combo = {
			chargeSeconds = bossDef.chargeSeconds,
			circles = comboBase.circles,
			lifetime = comboBase.lifetime,
			windowScale = comboBase.windowScale,
		},
		boss = {
			id = bossDef.id,
			displayName = bossDef.displayName,
			modelDinoId = bossDef.modelDinoId,
			modelScale = bossDef.modelScale,
		},
	}
end

return Fighters
