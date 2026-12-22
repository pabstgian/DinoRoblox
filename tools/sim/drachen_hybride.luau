--[[
	Rechnet die Werte (boost) der Fusions-Hybride aus Config/DragonHybrids. In Studio im Edit-Modus ausführen
	(Befehlsleiste oder execute_luau). Ändert nichts: arbeitet mit Kopien von Config, Data und Types.

	Echter Kampfwert = Data.getCombatRating × (getDinoStatFactor × getPlayerBoost)^3, der Elternteil aus seinem Heim-Ei.
	Ziel: Hybrid = 1,56 bis 1,85 × stärkerer Elternteil (docs: Regel der Dino-Hybride, Median rund 1,71). Je ähnlicher
	stark die Eltern sind, desto höher (gleichmässig nach Rang verteilt). boost wirkt auf HP, Angriff und Verteidigung,
	im Kampfwert also hoch 3.
	Ausgabe: JSON { Name = { boost, Ziel, Kampfwert A, Kampfwert B, Kampfwert Hybrid } }
]]
local Shared = game:GetService("ReplicatedStorage").Shared
local box = Instance.new("Folder")
for _, name in { "Config", "Data", "Types", "Modules" } do
	local source = Shared:FindFirstChild(name)
	if source then
		source:Clone().Parent = box
	end
end
local Data = require(box.Data) :: any
local Dragons = require(box.Config.Dragons) :: any
local Eggs = require(box.Config.Eggs) :: any

local function real(id: string, egg: string?): number
	return Data.getCombatRating(id) * (Data.getDinoStatFactor(id, egg) * Data.getPlayerBoost(id)) ^ 3
end

local rows = {}
for _, def in require(box.Config.DragonHybrids) :: any do
	local a, b = "Dragon_" .. def.parents[1], "Dragon_" .. def.parents[2]
	local ra, rb = real(a, Eggs.homeEggOf(a)), real(b, Eggs.homeEggOf(b))
	-- Hybrid ohne boost: Vorlage wie ein Hybrid-Drache (ohne Ei)
	local base = real("Dragon_" .. def.dino, nil)
	assert(Data.getRarity(def.dino) == def.rarity, def.id .. ": Seltenheit der Vorlage")
	table.insert(rows, { name = def.name, a = ra, b = rb, top = math.max(ra, rb), ratio = math.min(ra, rb) / math.max(ra, rb), base = base })
end
table.sort(rows, function(x, y)
	return if x.ratio ~= y.ratio then x.ratio < y.ratio else x.name < y.name
end)
local result = {}
for rank, row in rows do
	local target = 1.56 + 0.29 * (rank - 1) / (#rows - 1)
	local boost = math.floor((target * row.top / row.base) ^ (1 / 3) * 1000 + 0.5) / 1000
	result[row.name] = { boost, target, row.a, row.b, row.base * boost ^ 3 }
end
box:Destroy()
return game:GetService("HttpService"):JSONEncode(result)
