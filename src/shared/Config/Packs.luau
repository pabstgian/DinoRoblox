--!strict
--[[
	Packs.luau – Packs mit Zweitwährung (Agent 15). Laden mit:

	    local Packs = require(ReplicatedStorage.Shared.Config.Packs)

	(Bewusst NICHT in Config/init.luau eingetragen, siehe docs/SCHNITTSTELLEN.md.)

	Preis, Kartenzahl und Glücksfaktor kommen aus Economy.packs (Economy.luau ist die einzige
	Quelle für Preise). Hier stehen nur Ergänzungen für Anzeige und Ziehen.

	Regeln:
	- Bessere Packs = mehr Karten und/oder ein Glücksfaktor. Der Glücksfaktor wirkt NUR auf die
	  Seltenheit (wie mehr Glück, Luck.rarityProbabilities extraMultiplier), NIE auf Varianten.
	- Der Faktor multipliziert das eigene Gesamtglück des Spielers.
	- Der Kauf ist ein einziger unteilbarer Schritt (Data.exchange: Währung weg, Karten dazu).
	  Ist nicht genug Platz für ALLE Karten frei, wird nichts gekauft.
	- Die Chancen jedes Packs (mit dem eigenen Glück) zeigt der Server vor dem Kauf an
	  (Draw.GetOdds, Feld packs).
]]

local Economy = require(script.Parent.Economy)

export type PackInfo = {
	id: string,
	displayName: string,
	description: string,
	order: number,
	price: number,
	cardCount: number,
	luckMultiplier: number,
	portalChoice: boolean,
}

local Packs = {}

--- Beschreibung und Reihenfolge je Pack-ID (OFFEN, Standardwerte). Packs ohne Eintrag
--- erscheinen trotzdem (Reihenfolge wie in Economy.packs).
Packs.extra = {
	SmallPack = { order = 1, description = "3 Karten aus einem Portal deiner Wahl, Glück ×100." },
	BigPack = { order = 2, description = "5 Karten aus einem Portal deiner Wahl, Glück ×400." },
	MegaPack = { order = 3, description = "10 Karten aus einem Portal deiner Wahl, Glück ×1000." },
} :: { [string]: { order: number, description: string } }

--- Mindestabstand zwischen zwei Pack-Käufen eines Spielers (Sekunden).
Packs.purchaseCooldownSeconds = 1.5

--- Portal, wenn ein Pack keine Portalwahl hat (portalChoice = false): zufällig aus dieser Liste.
Packs.defaultPortals = { "Trias", "Jura", "Kreide", "Eiszeit" }

local function toInfo(def: Economy.PackDef, index: number): PackInfo
	local extra = Packs.extra[def.id]
	return {
		id = def.id,
		displayName = def.displayName,
		description = if extra then extra.description else "",
		order = if extra then extra.order else 100 + index,
		price = def.priceCurrency,
		cardCount = def.cardCount,
		luckMultiplier = def.luckMultiplier,
		portalChoice = def.portalChoice,
	}
end

--- Alle Packs, sortiert nach order. Liest Economy bei jedem Aufruf neu (Preise live änderbar).
function Packs.list(): { PackInfo }
	local result: { PackInfo } = {}
	for index, def in Economy.packs do
		table.insert(result, toInfo(def, index))
	end
	table.sort(result, function(a, b)
		return a.order < b.order
	end)
	return result
end

--- Ein Pack oder nil.
function Packs.get(id: string): PackInfo?
	if type(id) ~= "string" then
		return nil
	end
	for index, def in Economy.packs do
		if def.id == id then
			return toInfo(def, index)
		end
	end
	return nil
end

--- true, wenn die Pack-Werte gültig sind (ganzzahliger Preis >= 0, 1..50 Karten, Faktor >= 1).
function Packs.isValid(pack: PackInfo): boolean
	local price = pack.price
	local count = pack.cardCount
	local mult = pack.luckMultiplier
	return type(price) == "number"
		and price == price
		and price >= 0
		and price % 1 == 0
		and type(count) == "number"
		and count >= 1
		and count <= 50
		and count % 1 == 0
		and type(mult) == "number"
		and mult == mult
		and mult >= 1
		and mult < math.huge
end

return Packs
