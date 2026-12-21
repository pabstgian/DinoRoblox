--!strict
--[[
	SecretEggs – die 5 Secret-Eier (18.12.2026, Wunsch des Nutzers).

	Jedes Ei: 4 feste Dinos aus dem Gletscherkaiser-Ei (Eiszeit_7) + 1 eigener Secret-Dino.
	Feste Prozente (Wunsch des Nutzers 19.12.2026: Secret 5 % statt 0,4 %):
		Epic A 41 % | Epic B 30 % | Legendary 18 % | Mythic 6 % | Secret 5 % (= 1 zu 20)
	Vorher (18.12.2026): 45 / 31 / 17,6 / 6 / 0,4.
	Gekauftes Glück hebt NUR die Secret-Chance, höchstens auf 12,5 % (= 1 zu 8, wie vorher das 2,5-Fache). Der Zuwachs kommt vom
	ersten Epic (Epic A). Andere Glücksquellen (Siege, Rebirths, Pets) zählen hier nicht ("feste Chancen").

	Modell im Shop/Stand: Shared/Modules/SecretEgg.build(static, egg.model).
	kind = "Secret": Glücksbalken zählt 3 Punkte (Config/LuckBar pointsByKind), Secret wird nie garantiert.

	Kauf (Nutzer 18.12.2026): NUR Robux. 1 Ei 199, 3 Eier 549, 10 Eier 1699 (SecretEggs.products).
	Drei Dev-Products für alle 5 Eier: der Spieler wählt das Ei vorher, der Server merkt sich die Wahl.
	Produkt-IDs sind 0, bis der Nutzer die Produkte anlegen lässt. Namen nach Thema (displayName).
	Die 5 Secret-Dinos fehlen noch in Shared/Data; SecretEggs.validate() meldet das.
]]

local SecretEggs = {}

--- Basis-Chancen in Prozent, gleich für alle 5 Eier. Summe = 100.
SecretEggs.basePercent = {
	epicA = 41,
	epicB = 30,
	legendary = 18,
	mythic = 6,
	secret = 5,
}

--- Basis-Ei: Werte, Varianten und Ei-Faktor der gezogenen Dinos (die 4 festen Dinos stammen aus seinem Pool).
SecretEggs.baseEgg = "Eiszeit_7"

--- Höchste Secret-Chance mit gekauftem Glück (Prozent).
SecretEggs.maxSecretPercent = 12.5

--- Bei diesem gekauften Glücks-Faktor ist maxSecretPercent erreicht (dazwischen linear ab Faktor 1).
--- 30 = Config/Luck maxEggBoost.
SecretEggs.fullLuckFactor = 30

export type SecretEgg = {
	id: string,
	kind: string,
	model: string,
	displayName: string,
	secret: string,
	epicA: string,
	epicB: string,
	legendary: string,
	mythic: string,
}

SecretEggs.list = {
	{ id = "Secret_Schwarzloch", kind = "Secret", model = "Schwarzloch", displayName = "Black Hole Egg", secret = "Sternschwinge",
		epicA = "Cryolophosaurus", epicB = "Megalania", legendary = "Argentavis", mythic = "Sabertooth" },
	{ id = "Secret_Sonne", kind = "Secret", model = "Sonne", displayName = "Sun Egg", secret = "Solarphoenix",
		epicA = "Andrewsarchus", epicB = "Thylacoleo", legendary = "DireBear", mythic = "Sabertooth" },
	{ id = "Secret_Muschel", kind = "Secret", model = "Muschel", displayName = "Shell Egg", secret = "Korallviathan",
		epicA = "Elasmosaurus", epicB = "Megalania", legendary = "Paraceratherium", mythic = "Titanoboa" },
	{ id = "Secret_Sanduhr", kind = "Secret", model = "Sanduhr", displayName = "Hourglass Egg", secret = "Chronodon",
		epicA = "Megaloceros", epicB = "Andrewsarchus", legendary = "Paraceratherium", mythic = "Mammoth" },
	{ id = "Secret_Polarlicht", kind = "Secret", model = "Polarlicht", displayName = "Aurora Egg", secret = "Aurorasaurus",
		epicA = "WoollyRhino", epicB = "Megaloceros", legendary = "DireBear", mythic = "Mammoth" },
} :: { SecretEgg }

--- Robux-Pakete (Preise vom Nutzer 20.12.2026). Gelten für jedes der 5 Eier; id 0 = noch nicht angelegt.
SecretEggs.currency = "Robux"
SecretEggs.products = {
	{ key = "SecretEgg1", count = 1, priceRobux = 99, id = 0 },
	{ key = "SecretEgg3", count = 3, priceRobux = 299, id = 0 },
	{ key = "SecretEgg10", count = 10, priceRobux = 999, id = 0 },
}

SecretEggs.byId = {} :: { [string]: SecretEgg }
for _, egg in SecretEggs.list do
	SecretEggs.byId[egg.id] = egg
end

local SLOTS = { "epicA", "epicB", "legendary", "mythic", "secret" }
SecretEggs.slots = SLOTS
SecretEggs.rarityOfSlot = { epicA = "Epic", epicB = "Epic", legendary = "Legendary", mythic = "Mythic", secret = "Secret" }

--- Secret-Chance in Prozent für einen gekauften Glücks-Faktor (1 = kein gekauftes Glück).
function SecretEggs.secretPercent(boughtLuck: number?): number
	local luck = if type(boughtLuck) == "number" and boughtLuck == boughtLuck then boughtLuck else 1
	local t = math.clamp((luck - 1) / (SecretEggs.fullLuckFactor - 1), 0, 1)
	local base = SecretEggs.basePercent.secret
	return base + (SecretEggs.maxSecretPercent - base) * t
end

--- Secret-Chance im normalen Spezial-Ei (Platz 7, Config/Eggs) in Prozent, ohne Glücks-Bonus.
function SecretEggs.normalSecretPercent(): number
	local Eggs = require(script.Parent:WaitForChild("Eggs") :: ModuleScript) :: any
	return (Eggs.oddsForSlot(7).Secret or 0) * 100
end

--- So viel mal höher ist die Secret-Chance hier als im normalen Spezial-Ei (beide ohne Glücks-Bonus, abgerundet).
function SecretEggs.timesNormal(): number
	local normal = SecretEggs.normalSecretPercent()
	return if normal > 0 then math.floor(SecretEggs.basePercent.secret / normal + 1e-6) else 0
end

--- Chancen eines Eis: Liste { dinoId, rarity, percent } in fester Reihenfolge (Summe 100).
function SecretEggs.odds(eggId: string, boughtLuck: number?): { { dinoId: string, rarity: string, percent: number } }?
	local egg = SecretEggs.byId[eggId]
	if egg == nil then
		return nil
	end
	local secret = SecretEggs.secretPercent(boughtLuck)
	local extra = secret - SecretEggs.basePercent.secret
	local out = {}
	for _, slot in SLOTS do
		local percent = if slot == "secret" then secret elseif slot == "epicA" then SecretEggs.basePercent.epicA - extra else (SecretEggs.basePercent :: any)[slot]
		table.insert(out, { dinoId = (egg :: any)[slot], rarity = SecretEggs.rarityOfSlot[slot], percent = percent })
	end
	return out
end

--- Zieht einen Dino. roll = Zufallszahl in [0, 1). Gibt dinoId, rarity zurück.
function SecretEggs.roll(eggId: string, roll: number, boughtLuck: number?): (string?, string?)
	local odds = SecretEggs.odds(eggId, boughtLuck)
	if odds == nil then
		return nil, nil
	end
	local x = math.clamp(roll, 0, 0.999999) * 100
	local acc = 0
	-- Secret zuerst prüfen (kleinster Bereich ganz unten), dann der Rest
	for i = #odds, 1, -1 do
		acc += odds[i].percent
		if x < acc then
			return odds[i].dinoId, odds[i].rarity
		end
	end
	return odds[1].dinoId, odds[1].rarity
end

--- Prüft gegen Shared/Data: Art vorhanden und Seltenheit passt. Gibt Liste von Problemen zurück (leer = ok).
function SecretEggs.validate(Data: any): { string }
	local problems = {}
	for _, egg in SecretEggs.list do
		for _, slot in SLOTS do
			local id = (egg :: any)[slot]
			local ok, rarity = pcall(Data.getRarity, id)
			if not ok or rarity == nil then
				table.insert(problems, `{egg.id}: {id} fehlt in Data`)
			elseif rarity ~= SecretEggs.rarityOfSlot[slot] then
				table.insert(problems, `{egg.id}: {id} ist {rarity}, erwartet {SecretEggs.rarityOfSlot[slot]}`)
			end
		end
	end
	return problems
end

return SecretEggs
