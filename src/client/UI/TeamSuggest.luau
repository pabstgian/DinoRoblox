--!strict
--[[
	UI/TeamSuggest.luau – Team-Vorschlag "stärkstes Team aus dem Inventar" (Fehler-Runde C).

	Gemeinsam benutzt von
	    TutorialController   Knopf "Vorschlag übernehmen" im Schritt "Team"
	    MenuController       Knopf "Vorschlag" im Team-Fenster (Windows/Team.luau)
	Vorher stand dieselbe Logik als Kopie im TutorialController (pickTeam).

	Nur Anzeige-Hilfe: der Client schlägt vor, gespeichert wird wie immer über Battle.SetTeam, und der Server
	prüft das Team (Besitz, Handel, Doppelte, Grösse).

	Reihenfolge (stärkster zuerst; Platz 1 kämpft zuerst):
	    0. höherer Kampfwert (12.12.2026, TeamSuggest.power)
	    1. höhere Seltenheit (rarityOrder aus dem Inventar-Schnappschuss Inventory.GetInventory / Update)
	    2. höheres Level
	    3. uid (fest, damit gleiche Dinos immer gleich gewählt werden)
	22.12.2026 (Wunsch des Nutzers): zuerst die Tiere der Welt, in der der Spieler steht (Drachenwelt: Drachen, sonst
	Dinos). Nur wenn das nicht für ein volles Team reicht, füllen die stärksten der anderen Welt auf.
	Dinos in einem laufenden Handel (inTrade = true) werden nicht gewählt.

	    local TeamSuggest = require(UIFolder:WaitForChild("TeamSuggest"))
	    local uids = TeamSuggest.pick(snapshot.dinos, 3)   -- { uid, ... }, höchstens 3, evtl. weniger
]]

local TeamSuggest = {}

--- Standard-Teamgrösse, falls der Aufrufer keine angibt (Config.Battle.teamSize).
TeamSuggest.defaultTeamSize = 3

--- true, wenn der Dino für einen Vorschlag in Frage kommt.
function TeamSuggest.isCandidate(dino: any): boolean
	return type(dino) == "table" and type(dino.uid) == "string" and dino.inTrade ~= true and dino.vault == nil
end

--[[
	12.12.2026: Seit dem Zeitalter-Faktor (Config/Eggs.luau ageStatBonus) ist ein Jura-Episch oft stärker als ein
	Trias-Legendär. Darum zuerst nach Kampfwert (Shared.Data.getCombatRating × getStageStatFactor³, wie im Kampf),
	erst bei Gleichstand nach Seltenheit, Level, uid. Ohne Shared.Data (Fehler): die alte Reihenfolge.
]]
local GameData: any = nil
local Dragons: any = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Dragons") :: ModuleScript)
do
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local dataModule = if shared then shared:FindFirstChild("Data") else nil
	if dataModule and dataModule:IsA("ModuleScript") then
		local ok, result = pcall(require, dataModule)
		if ok and type(result) == "table" then
			GameData = result
		end
	end
end

local powerCache: { [string]: number } = {}

--- Kampfwert eines Dinos aus dem Inventar-Schnappschuss (0 bei Fehlern).
function TeamSuggest.power(dino: any): number
	if GameData == nil or type(dino.dinoId) ~= "string" then
		return 0
	end
	local key = `{dino.dinoId}|{dino.level}|{dino.variant}|{dino.fossilized}|{dino.egg}`
	local cached = powerCache[key]
	if cached then
		return cached
	end
	local okRating, rating = pcall(GameData.getCombatRating, dino.dinoId, tonumber(dino.level) or 1, dino.variant, dino.fossilized == true)
	-- 13.12.2026: mit Herkunfts-Ei (GameData.getDinoStatFactor)
	local okFactor, factor = pcall(GameData.getDinoStatFactor or GameData.getStageStatFactor, dino.dinoId, dino.egg)
	local value = if okRating and type(rating) == "number" then rating else 0
	if okFactor and type(factor) == "number" and factor > 0 then
		value *= factor ^ 3
	end
	powerCache[key] = value
	return value
end

--- Vergleich "a ist stärker als b" (für table.sort).
function TeamSuggest.stronger(a: any, b: any): boolean
	local powerA, powerB = TeamSuggest.power(a), TeamSuggest.power(b)
	if powerA ~= powerB then
		return powerA > powerB
	end
	local rarityA, rarityB = tonumber(a.rarityOrder) or 0, tonumber(b.rarityOrder) or 0
	if rarityA ~= rarityB then
		return rarityA > rarityB
	end
	local levelA, levelB = tonumber(a.level) or 0, tonumber(b.level) or 0
	if levelA ~= levelB then
		return levelA > levelB
	end
	return a.uid < b.uid
end

--[[
	Die stärksten Dinos aus einer Dino-Liste (Inventar-Schnappschuss `dinos`, auch der ganze Schnappschuss
	mit Feld `dinos` geht). Rückgabe: uids, stärkster zuerst, höchstens `teamSize`.
	Weniger als `teamSize` heisst: zu wenige Dinos für ein volles Team.
	`dragonWorld`: Welt, für die gewählt wird (ohne Angabe: die des Spielers).
]]
function TeamSuggest.pick(dinos: any, teamSize: number?, dragonWorld: boolean?): { string }
	local picked: { string } = {}
	local list = dinos
	if type(list) == "table" and type(list.dinos) == "table" then
		list = list.dinos
	end
	if type(list) ~= "table" then
		return picked
	end
	local size = math.max(1, math.floor(tonumber(teamSize) or TeamSuggest.defaultTeamSize))
	local candidates: { any } = {}
	for _, dino in list do
		if TeamSuggest.isCandidate(dino) then
			table.insert(candidates, dino)
		end
	end
	local world: boolean = if dragonWorld ~= nil then dragonWorld else Dragons.isActive(game:GetService("Players").LocalPlayer)
	table.sort(candidates, function(a: any, b: any): boolean
		local homeA, homeB = Dragons.isDragon(a.dinoId) == world, Dragons.isDragon(b.dinoId) == world
		if homeA ~= homeB then
			return homeA
		end
		return TeamSuggest.stronger(a, b)
	end)
	for index = 1, math.min(size, #candidates) do
		table.insert(picked, candidates[index].uid)
	end
	return picked
end

--- true, wenn `current` (uids) schon genau der Vorschlag ist (gleiche Dinos in gleicher Reihenfolge).
function TeamSuggest.isSame(current: { string }?, suggestion: { string }): boolean
	if type(current) ~= "table" or #current ~= #suggestion then
		return false
	end
	for index, uid in suggestion do
		if current[index] ~= uid then
			return false
		end
	end
	return true
end

return TeamSuggest
