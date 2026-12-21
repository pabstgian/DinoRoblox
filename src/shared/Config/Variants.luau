--!strict
--[[
	Variants.luau – 6 Varianten + "None".

	WICHTIG: Die Varianten-Chancen sind FEST. Glück, Glück-Upgrades, Gamepasses,
	Tränke und Event-Multiplikatoren verändern sie NICHT. Glück wirkt nur auf die
	Seltenheit (siehe Luck.luau). Varianten gibt es nur durch Ziehen (kein Fuser).

	Varianten ändern nur Farbe und Material, nie die Form.

	Felder:
	- id            None, Gold, Diamond, Shadow, Neon, Galaxy, Rainbow
	- displayName   Anzeigename auf Deutsch/Englisch wie im Spiel (Diamond heisst im Spiel "Shiny")
	- order         0 = keine, 1 = häufigste, 6 = seltenste
	- oneIn         Chance "1 zu N" (OFFEN, Standard laut Prompt); nil bei None
	- color         Hauptfarbe für UI/Effekte
	- description   Aussehen / Material-Effekt (für Modell- und Effekt-Agenten)
	- unaffectedByLuck  immer true (Hinweis für Server/UI)

	Reihenfolge ab 09.12.2026 (häufig → selten): Gold, Shiny (Diamond), Rainbow, Shadow, Neon, Galaxy.
	Die Chancen-Plätze (10, 30, 100, 400, 1500, 6000) gelten pro Rang; Boni laufen mit (Economy, Balance, Companions, Leaderboards).
	Die id bleibt "Diamond", damit gespeicherte Profile gültig bleiben. Nur der Anzeigename ändert sich.
]]

export type VariantId = "None" | "Gold" | "Diamond" | "Shadow" | "Neon" | "Galaxy" | "Rainbow"

export type VariantDef = {
	id: VariantId,
	displayName: string,
	order: number,
	oneIn: number?,
	color: Color3,
	description: string,
	unaffectedByLuck: boolean,
}

local list: { VariantDef } = {
	{
		id = "None",
		displayName = "Normal",
		order = 0,
		oneIn = nil,
		color = Color3.fromRGB(255, 255, 255),
		description = "Normal dino colors.",
		unaffectedByLuck = true,
	},
	{
		id = "Gold",
		displayName = "Gold",
		order = 1,
		oneIn = 15, -- fast-paced 07.12.2026: vorher 25; 15.12.2026 (Wunsch des Nutzers: "ein wenig seltener"): 10 -> 15
		color = Color3.fromRGB(255, 200, 50),
		description = "Gold material, glitters.",
		unaffectedByLuck = true,
	},
	{
		id = "Diamond",
		displayName = "Shiny",
		order = 2,
		oneIn = 45, -- Rang 2 (Name Shiny ab 09.12.2026, id bleibt Diamond); 15.12.2026 (Wunsch des Nutzers): 30 -> 45
		color = Color3.fromRGB(150, 230, 255),
		description = "Sparkling, slightly see-through.",
		unaffectedByLuck = true,
	},
	{
		id = "Shadow",
		displayName = "Shadow",
		order = 4,
		oneIn = 400, -- Rang 4 ab 09.12.2026: vorher 100
		color = Color3.fromRGB(45, 35, 60),
		description = "Black with smoke.",
		unaffectedByLuck = true,
	},
	{
		id = "Neon",
		displayName = "Neon",
		order = 5,
		oneIn = 1500, -- Rang 5 ab 09.12.2026: vorher 400
		color = Color3.fromRGB(0, 255, 170),
		description = "Pulsing glow lines.",
		unaffectedByLuck = true,
	},
	{
		id = "Galaxy",
		displayName = "Galaxy",
		order = 6,
		oneIn = 6000, -- Rang 6 (seltenste) ab 09.12.2026: vorher 1'500
		color = Color3.fromRGB(110, 75, 230),
		description = "Stars inside the body.",
		unaffectedByLuck = true,
	},
	{
		id = "Rainbow",
		displayName = "Rainbow",
		order = 3,
		oneIn = 150, -- Rang 3 ab 09.12.2026: vorher 6'000; 15.12.2026 (Wunsch des Nutzers): 100 -> 150
		color = Color3.fromRGB(255, 255, 255), -- Anzeige als ständiger Farbwechsel
		description = "Constantly changing colors.",
		unaffectedByLuck = true,
	},
}

local byId: { [string]: VariantDef } = {}
for _, variant in list do
	byId[variant.id] = variant
end

local Variants = {}

Variants.list = list
Variants.byId = byId

--- Gilt für das ganze Modul: Glück verändert Varianten-Chancen nie.
Variants.affectedByLuck = false

--- Reihenfolge der Varianten von selten nach häufig (für den Wurf und die Anzeige).
Variants.rollOrder = { "Galaxy", "Neon", "Shadow", "Rainbow", "Diamond", "Gold" }

function Variants.get(id: string): VariantDef?
	return byId[id]
end

function Variants.isValidId(id: string): boolean
	return byId[id] ~= nil
end

--- Faktor einer Variante aus `multipliers` (Rebirth-Traits, Welle D 08.12.2026). 1 ohne Eintrag.
local function multiplierOf(multipliers: { [string]: number }?, id: string): number
	local value = if multipliers then multipliers[id] else nil
	if type(value) ~= "number" or value ~= value or value <= 0 then
		return 1
	end
	return math.min(value, 10)
end

--- Feste Chance jeder Variante (Summe = 1). Jede Variante hat GENAU 1/oneIn,
--- "None" ist der Rest. Kein Glück-Parameter: Glück wirkt nie auf Varianten.
--- Welle D 08.12.2026: `multipliers` (optional) = Rebirth-Traits (Traits.variantMultipliers), z. B. { Gold = 1.08 }.
--- Das ist KEIN Glück: ein fester, dauerhafter Faktor des Spielers.
function Variants.getProbabilities(multipliers: { [string]: number }?): { [string]: number }
	local result: { [string]: number } = {}
	local sum = 0
	for _, id in Variants.rollOrder do
		local def = byId[id]
		local oneIn = def and def.oneIn
		if oneIn and oneIn > 0 then
			local p = multiplierOf(multipliers, id) / oneIn
			result[id] = p
			sum += p
		end
	end
	result.None = math.max(1 - sum, 0)
	return result
end

--- Würfelt eine Variante mit EINEM Zufallswurf. `rand` liefert Zufallszahlen in [0, 1)
--- (zum Beispiel function() return rng:NextNumber() end).
--- Die Intervalle liegen von selten nach häufig hintereinander, darum ist jede
--- angezeigte "1 zu N"-Chance exakt. Es wird bewusst KEIN Glück-Parameter angenommen.
--- Welle D 08.12.2026: `multipliers` wie bei getProbabilities (Rebirth-Traits; nil = feste Chancen).
function Variants.pick(rand: () -> number, multipliers: { [string]: number }?): string
	local roll = rand()
	local acc = 0
	for _, id in Variants.rollOrder do
		local def = byId[id]
		local oneIn = def and def.oneIn
		if oneIn and oneIn > 0 then
			acc += multiplierOf(multipliers, id) / oneIn
			if roll < acc then
				return id
			end
		end
	end
	return "None"
end

return Variants
