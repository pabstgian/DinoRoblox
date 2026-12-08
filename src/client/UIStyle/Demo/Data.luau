--!strict
--[[
	UIStyle/Demo/Data.luau – Beispiel-Dinos für die Demo-Fenster (Kontrollpunkt Phase 1). Keine Spieldaten.
	Der Python-Nachbau (tools/uiview/neu/demo_data.py) liest genau diese Zeilen und rechnet Data.build gleich.
	Ein Eintrag pro Zeile.
]]

local Data = {}

--- Platz im Inventar (Anzeige "99/100").
Data.limit = 100

--- Grundliste: alle sieben Seltenheiten, alle Varianten, einige ausgerüstet.
Data.base = {
	{ dinoId = "TyrannosaurusRex", era = "Kreide", name = "T-Rex", rarity = "Secret", variant = "Rainbow", level = 25, damage = 5100, health = 41000, equipped = true },
	{ dinoId = "Spinosaurus", era = "Kreide", name = "Spinosaurus", rarity = "Mythic", variant = "Shadow", level = 18, damage = 2400, health = 19500, equipped = true },
	{ dinoId = "Giganotosaurus", era = "Kreide", name = "Giganotosaurus", rarity = "Mythic", variant = "None", level = 15, damage = 2100, health = 17200, equipped = false },
	{ dinoId = "Mosasaurus", era = "Kreide", name = "Mosasaurus", rarity = "Legendary", variant = "Gold", level = 14, damage = 1300, health = 10400, equipped = true },
	{ dinoId = "Quetzalcoatlus", era = "Kreide", name = "Quetzalcoatlus", rarity = "Legendary", variant = "None", level = 11, damage = 1150, health = 8800, equipped = false },
	{ dinoId = "Therizinosaurus", era = "Kreide", name = "Therizinosaurus", rarity = "Epic", variant = "Galaxy", level = 10, damage = 720, health = 5600, equipped = true },
	{ dinoId = "Carnotaurus", era = "Kreide", name = "Carnotaurus", rarity = "Epic", variant = "None", level = 9, damage = 650, health = 5100, equipped = false },
	{ dinoId = "Triceratops", era = "Kreide", name = "Triceratops", rarity = "Rare", variant = "Diamond", level = 8, damage = 380, health = 3900, equipped = true },
	{ dinoId = "Velociraptor", era = "Kreide", name = "Velociraptor", rarity = "Rare", variant = "None", level = 7, damage = 420, health = 2600, equipped = false },
	{ dinoId = "Allosaurus", era = "Jura", name = "Allosaurus", rarity = "Rare", variant = "Neon", level = 6, damage = 360, health = 2900, equipped = false },
	{ dinoId = "Stegosaurus", era = "Jura", name = "Stegosaurus", rarity = "Uncommon", variant = "None", level = 6, damage = 190, health = 2100, equipped = false },
	{ dinoId = "Dilophosaurus", era = "Jura", name = "Dilophosaurus", rarity = "Uncommon", variant = "Gold", level = 5, damage = 210, health = 1500, equipped = false },
	{ dinoId = "Ankylosaurus", era = "Kreide", name = "Ankylosaurus", rarity = "Uncommon", variant = "None", level = 4, damage = 120, health = 2400, equipped = false },
	{ dinoId = "Mammoth", era = "Eiszeit", name = "Mammut", rarity = "Common", variant = "None", level = 4, damage = 95, health = 1300, equipped = false },
	{ dinoId = "Coelophysis", era = "Trias", name = "Coelophysis", rarity = "Common", variant = "None", level = 3, damage = 80, health = 640, equipped = false },
	{ dinoId = "Compsognathus", era = "Jura", name = "Compsognathus", rarity = "Common", variant = "Shadow", level = 2, damage = 60, health = 420, equipped = false },
	{ dinoId = "Dodo", era = "Eiszeit", name = "Dodo", rarity = "Common", variant = "None", level = 1, damage = 25, health = 300, equipped = false },
	{ dinoId = "Pteranodon", era = "Kreide", name = "Pteranodon", rarity = "Uncommon", variant = "None", level = 3, damage = 140, health = 900, equipped = false },
}

--- Rang einer Seltenheit (für die Sortierung; gleiche Reihenfolge wie Theme.rarityOrder).
local ORDER: { [string]: number } =
	{ Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Secret = 7 }
local ERA: { [string]: number } = { Trias = 1, Jura = 2, Kreide = 3, Eiszeit = 4 }

--- `count` Beispiel-Dinos (wiederholt die Grundliste, Level und Werte steigen je Runde). Sortiert nach
--- Seltenheit, dann Level (absteigend), dann uid. Nur die erste Runde ist ausgerüstet.
function Data.build(count: number): { any }
	local out = {}
	local n = #Data.base
	for i = 1, count do
		local b = Data.base[(i - 1) % n + 1]
		local round = (i - 1) // n
		table.insert(out, {
			uid = tostring(i),
			dinoId = b.dinoId,
			name = b.name,
			rarity = b.rarity,
			variant = b.variant,
			era = b.era,
			level = b.level + round * 2,
			damage = b.damage + round * 15,
			health = b.health + round * 120,
			equipped = b.equipped and round == 0,
		})
	end
	Data.sort(out, "rarity")
	return out
end

--- Sortiert nach "rarity" (Standard), "level" oder "era" (Zeitalter Trias -> Eiszeit).
function Data.sort(list: { any }, mode: string)
	table.sort(list, function(a, b)
		if mode == "level" and a.level ~= b.level then
			return a.level > b.level
		end
		if mode == "era" and a.era ~= b.era then
			return (ERA[a.era] or 0) < (ERA[b.era] or 0)
		end
		local ra, rb = ORDER[a.rarity] or 0, ORDER[b.rarity] or 0
		if ra ~= rb then
			return ra > rb
		end
		if a.level ~= b.level then
			return a.level > b.level
		end
		return tonumber(a.uid) < tonumber(b.uid)
	end)
end

return Data
