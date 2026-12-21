--!strict
--[[
	MatchmakingService/Strength.luau – versteckter Stärkewert (Agent 24). NUR SERVER.

	    Dino-Stärke = Balance.strengthValue(Seltenheit, Level, Hybrid, Variante, Hybrid-Faktor) × Fossil-Faktor
	                  × Etappen-Faktor (mega fast-paced 08.12.2026, GameData.getStageStatFactor)
	    Team-Stärke = Summe der Dino-Stärken

	Hybrid-Faktor seit 07.12.2026 pro Hybrid aus dem Kampfwert (Strength.hybridFactor), vorher fest 1.04.

	Formel und Begründung: Shared.Config.Matchmaking (Kopfkommentar), docs/systeme/Matchmaking.md.
	Kein Wert aus diesem Modul darf an einen Client gehen (kein Remote, kein Attribut).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function requireChild(parent: Instance, name: string): any
	return (require :: any)(parent:WaitForChild(name))
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = requireChild(Shared, "Config")
local GameData = requireChild(Shared, "Data")

local Balance = GameData.Balance

local Strength = {}

--- Minimale Form eines Dinos (Profil-Eintrag oder Bot-Vorgabe).
export type DinoLike = {
	dinoId: string,
	level: number?,
	variant: string?,
	fossilized: boolean?,
	egg: string?, -- 13.12.2026: Herkunfts-Ei (GameData.getDinoStatFactor)
}

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function sanitizeLevel(level: any): number
	if not isFiniteNumber(level) then
		return 1
	end
	return math.clamp(math.floor(level), 1, Balance.Level.max)
end

--- Faktor des Fossil-Bonus im Stärkewert (1, wenn nicht fossilisiert).
function Strength.fossilFactor(fossilized: boolean?): number
	if fossilized ~= true or not Config.Matchmaking.strength.includeFossil then
		return 1
	end
	local fossil = Config.Leveling.fossilize
	if type(fossil) ~= "table" or not isFiniteNumber(fossil.statMultiplier) or fossil.statMultiplier <= 0 then
		return 1
	end
	local multiplier: number = fossil.statMultiplier
	local factor = multiplier
	if fossil.affectsSpeed == true then
		factor *= multiplier ^ Config.Matchmaking.strength.speedExponent
	end
	return factor
end

--[[
	Hybrid-Faktor eines einzelnen Hybrids (seit 07.12.2026, Hybride sind ×1,5–2 stärker als ihre Eltern):
	    (Kampfwert des Hybrids / Median-Kampfwert der normalen Dinos seiner Seltenheit)^(1/3)
	aus Shared.Data (Balance.hybridStrengthFactor, gemerkt). Geht das nicht (Fehler, nil), gilt der Ersatz
	Balance.HybridStrengthFactor. Vorher fest 1.04 für alle Hybride.
]]
local warnedHybrid: { [string]: boolean } = {}

function Strength.hybridFactor(dinoId: string): number
	local ok, factor = pcall(Balance.hybridStrengthFactor, dinoId)
	if ok and isFiniteNumber(factor) and factor > 0 then
		return factor
	end
	-- STUDIO-TEST: Diese Warnung darf nie kommen (sonst findet Shared.Data.Balance die Config Rarities/Leveling nicht).
	if not ok and not warnedHybrid[tostring(dinoId)] then
		warnedHybrid[tostring(dinoId)] = true
		warn("[Matchmaking] Hybrid-Faktor für " .. tostring(dinoId) .. " nicht berechenbar: " .. tostring(factor))
	end
	return Balance.HybridStrengthFactor
end

local Dragons = (require :: any)(game:GetService("ReplicatedStorage").Shared.Config:WaitForChild("Dragons"))

--- Stärke eines Dinos auf Level 1 (alles ausser dem Level-Faktor). nil = unbekannte Dino-ID.
function Strength.baseOf(dinoId: string, variant: string?, fossilized: boolean?, egg: string?): number?
	if type(dinoId) ~= "string" then
		return nil
	end
	local kind = GameData.getKind(dinoId)
	local rarity = GameData.getRarity(dinoId)
	if kind == nil or rarity == nil then
		return nil
	end
	local variantId = if type(variant) == "string" then variant else "None"
	local isHybrid = kind == "Hybrid"
	-- mega fast-paced 08.12.2026: Etappen-Bonus (Werte-Faktor wie im Kampf, Leveling.getStats)
	local stageFactor = if type(GameData.getDinoStatFactor) == "function"
		then GameData.getDinoStatFactor(dinoId, egg)
		elseif type(GameData.getStageStatFactor) == "function" then GameData.getStageStatFactor(dinoId)
		else 1
	return Balance.strengthValue(rarity, 1, isHybrid, variantId, if isHybrid then Strength.hybridFactor(dinoId) else nil)
		* Strength.fossilFactor(fossilized)
		* stageFactor
		* Dragons.powerOf(dinoId) -- 20.12.2026: Drachen (Config/Dragons) sind um diesen Faktor stärker als ihre Dino-Art
end

--- Stärke eines Dinos. Unbekannte Dino-ID: 0 (zählt nicht; ein solches Team besteht die
--- Team-Prüfung ohnehin nicht).
function Strength.ofDino(dino: DinoLike): number
	if type(dino) ~= "table" then
		return 0
	end
	local base = Strength.baseOf(dino.dinoId, dino.variant, dino.fossilized, dino.egg)
	if base == nil then
		return 0
	end
	return base * Balance.levelMultiplier(sanitizeLevel(dino.level))
end

--- Team-Stärke = Summe der Dino-Stärken.
function Strength.ofTeam(dinos: { DinoLike }): number
	local total = 0
	for _, dino in dinos do
		total += Strength.ofDino(dino)
	end
	return total
end

--- Team-Dinos aus einem Profil (Reihenfolge = Team-Plätze). Fehlende Einträge werden übersprungen.
function Strength.teamDinos(profile: any): { DinoLike }
	local result: { DinoLike } = {}
	if type(profile) ~= "table" or type(profile.team) ~= "table" or type(profile.dinos) ~= "table" then
		return result
	end
	for _, uid in profile.team do
		local dino = if type(uid) == "string" then profile.dinos[uid] else nil
		if type(dino) == "table" and type(dino.dinoId) == "string" then
			table.insert(result, {
				dinoId = dino.dinoId,
				level = dino.level,
				variant = dino.variant,
				fossilized = dino.fossilized == true,
				egg = dino.egg,
			})
		end
	end
	return result
end

--[[
	Level, auf dem ein Dino (dinoId, Variante, Fossil) die Stärke `target` erreicht.
	Rückgabe: (Level, erreichte Stärke, true wenn das Ziel innerhalb von Level 1 … max liegt).
	nil bei unbekannter Dino-ID.
]]
function Strength.levelFor(dinoId: string, variant: string?, fossilized: boolean?, target: number): (number?, number, boolean)
	local base = Strength.baseOf(dinoId, variant, fossilized)
	if base == nil or base <= 0 or not isFiniteNumber(target) then
		return nil, 0, false
	end
	local perLevel: number = Balance.Level.perLevel
	local multiplier = target / base
	local exact = 1 + (multiplier - 1) / perLevel
	local level = math.floor(exact + 0.5)
	local inRange = level >= 1 and level <= Balance.Level.max
	level = math.clamp(level, 1, Balance.Level.max)
	return level, base * Balance.levelMultiplier(level), inRange
end

--- Relativer Unterschied zweier Stärken: |a − b| / max(a, b), 0 … 1.
function Strength.difference(a: number, b: number): number
	local high = math.max(a, b)
	if high <= 0 then
		return 0
	end
	return math.abs(a - b) / high
end

return Strength
