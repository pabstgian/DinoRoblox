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
	    1. höhere Seltenheit (rarityOrder aus dem Inventar-Schnappschuss Inventory.GetInventory / Update)
	    2. höheres Level
	    3. uid (fest, damit gleiche Dinos immer gleich gewählt werden)
	Dinos in einem laufenden Handel (inTrade = true) werden nicht gewählt.

	    local TeamSuggest = require(UIFolder:WaitForChild("TeamSuggest"))
	    local uids = TeamSuggest.pick(snapshot.dinos, 3)   -- { uid, ... }, höchstens 3, evtl. weniger
]]

local TeamSuggest = {}

--- Standard-Teamgrösse, falls der Aufrufer keine angibt (Config.Battle.teamSize).
TeamSuggest.defaultTeamSize = 3

--- true, wenn der Dino für einen Vorschlag in Frage kommt.
function TeamSuggest.isCandidate(dino: any): boolean
	return type(dino) == "table" and type(dino.uid) == "string" and dino.inTrade ~= true
end

--- Vergleich "a ist stärker als b" (für table.sort).
function TeamSuggest.stronger(a: any, b: any): boolean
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
]]
function TeamSuggest.pick(dinos: any, teamSize: number?): { string }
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
	table.sort(candidates, TeamSuggest.stronger)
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
