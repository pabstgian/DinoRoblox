--!strict
--[[
	LeaderboardService/Scores.luau – berechnet die drei Bestenlisten-Werte aus einem Profil.

	Reine Rechnung, ändert nichts. Alle Werte sind ganze Zahlen zwischen 0 und Leaderboards.maxValue.

	  Wins        profile.stats.rewardedWins (nur belohnte Siege, Fehler-Runde C; alter Spielstand: battle.wins)
	  Collection  Summe der Kartenwerte aller VERSCHIEDENEN Karten im Besitz (siehe unten)
	  Level       profile.stats.highestLevel

	Kartenwert = Rarities.rarityScore(Seltenheit des Dinos) × Leaderboards.collection.variantFactor(Variante)

	Fairness:
	- Jede Kombination (Dino-ID + Variante) zählt einmal. 50 Kopien desselben Gewöhnlichen bringen nichts.
	- Es gibt nur 124 Dinos × 7 Varianten + 50 Hybride × 1 (Hybride haben nie eine Variante, also 918
	  Kombinationen), die Summe ist also nach oben begrenzt, und alle
	  Gewöhnlich- und Ungewöhnlich-Dinos zusammen (alle Varianten) machen weniger als 1 % der Maximalsumme aus.
	- Es zählt der aktuelle Besitz (Inventar), nicht das Lexikon: Verkaufte oder fusionierte Karten zählen nicht mehr.
	- Optional (collection.topN > 0): nur die N wertvollsten verschiedenen Karten zählen.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function loadShared(...: string): any
	local node: Instance = ReplicatedStorage
	for _, name in { ... } do
		node = node:WaitForChild(name)
	end
	return (require :: any)(node)
end

local Rarities = loadShared("Shared", "Config", "Rarities")
local Settings = loadShared("Shared", "Config", "Leaderboards")
local GameData = loadShared("Shared", "Data")

local Scores = {}

local maxValue: number = Settings.maxValue
local variantFactor: { [string]: number } = Settings.collection.variantFactor
local defaultVariantFactor: number = Settings.collection.defaultVariantFactor
local topN: number = Settings.collection.topN
--- Fehler-Runde C: Zähler der belohnten Siege (Config/Leaderboards.wins.statKey).
local winsStatKey: string = (type(Settings.wins) == "table" and Settings.wins.statKey) or "rewardedWins"

--- Macht aus irgendeiner Zahl einen gültigen Bestenlisten-Wert (ganz, nicht negativ, endlich, begrenzt).
function Scores.sanitize(value: any): number
	if type(value) ~= "number" or value ~= value then
		return 0
	end
	if value <= 0 then
		return 0
	end
	return math.floor(math.min(value, maxValue) + 0.5)
end

--- Wert einer einzelnen Karte (0 bei unbekannter ID).
function Scores.cardValue(dinoId: string, variant: string): number
	local rarityId = GameData.getRarity(dinoId)
	local rarity = if rarityId then Rarities.byId[rarityId] else nil
	if not rarity then
		return 0
	end
	local factor = variantFactor[variant] or defaultVariantFactor
	return rarity.rarityScore * factor
end

--- Sammlungswert aus dem Inventar (profile.dinos).
function Scores.collectionValue(profile: any): number
	local dinos = profile.dinos
	if type(dinos) ~= "table" then
		return 0
	end
	local seen: { [string]: boolean } = {}
	local values: { number } = {}
	local sum = 0
	for _, dino in dinos do
		local dinoId = dino.dinoId
		local variant = dino.variant
		if type(dinoId) == "string" and type(variant) == "string" then
			local key = dinoId .. "|" .. variant
			if not seen[key] then
				seen[key] = true
				local value = Scores.cardValue(dinoId, variant)
				if topN > 0 then
					table.insert(values, value)
				else
					sum += value
				end
			end
		end
	end
	if topN > 0 then
		table.sort(values, function(a, b)
			return a > b
		end)
		for index = 1, math.min(topN, #values) do
			sum += values[index]
		end
	end
	return Scores.sanitize(sum)
end

--[[
	"Meiste Siege" (Fehler-Runde C): nur belohnte Siege, Zähler profile.stats[Leaderboards.wins.statKey]
	(BattleService). Alter Spielstand ohne Zähler: profile.battle.wins, bis BattleService den Zähler anlegt.
]]
function Scores.winsValue(profile: any): number
	local stats = profile.stats
	local counted = if type(stats) == "table" then stats[winsStatKey] else nil
	if type(counted) == "number" then
		return Scores.sanitize(counted)
	end
	local battle = profile.battle
	return Scores.sanitize(if type(battle) == "table" then battle.wins else 0)
end

--- Rebirth 07.12.2026: Anzahl Rebirths (profile.rebirth.count, Ersatz stats.rebirths).
function Scores.rebirthsValue(profile: any): number
	local record = profile.rebirth
	if type(record) == "table" and type(record.count) == "number" then
		return Scores.sanitize(record.count)
	end
	local stats = profile.stats
	return Scores.sanitize(if type(stats) == "table" then stats.rebirths else 0)
end

--- Alle Werte. Schlüssel = Bestenlisten-ID ("Wins", "Collection", "Level", "Rebirths").
--- Hinweis Rebirth: "Collection" fällt nach einem Rebirth (alle Dinos weg), "Level" bleibt (stats.highestLevel).
function Scores.compute(profile: any): { [string]: number }
	local stats = profile.stats
	return {
		Wins = Scores.winsValue(profile),
		Collection = Scores.collectionValue(profile),
		Level = Scores.sanitize(if type(stats) == "table" then stats.highestLevel else 0),
		Rebirths = Scores.rebirthsValue(profile),
	}
end

return Scores
