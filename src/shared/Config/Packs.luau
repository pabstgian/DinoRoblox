--!strict
--[[
	Packs.luau – Packs (Agent 15; Welle B 08.12.2026: 7 Münzen-Packs + 3 Spezial-Packs gegen Fossilien). Laden mit:

	    local Packs = require(ReplicatedStorage.Shared.Config.Packs)

	(Bewusst NICHT in Config/init.luau eingetragen, siehe docs/SCHNITTSTELLEN.md.)

	Preis, Währung, Kartenzahl, Glücksfaktor, Deckel-Faktor, Stufe und Pool kommen aus Economy.packs (Economy.luau
	ist die einzige Quelle für Preise und Pack-Werte). Hier stehen Anzeige-Ergänzungen, der Pool je Stufe und die
	Chancen-Formel der Pack-Karten (Client und Server gleich).

	Regeln:
	- Münzen-Packs (Stufe 1–7, currency "Coins"): fester Pool der Stufe = alle Arten der Etappen bis maxStage
	  (Worlds.stageOrder, inkl. geliehener Arten). Höhere Stufe = mehr Arten, mehr Glück, höhere Deckel, mehr Karten.
	  Etappen-Sperren gelten nicht (bewusste Abkürzung), ausser Packs.requireStageUnlocked = true.
	- Spezial-Packs (currency "Fossils"): der Spieler wählt eine offene Etappe (portalChoice).
	- Glücksfaktor multipliziert das eigene Gesamtglück des Spielers und wirkt NUR auf die Seltenheit, NIE auf
	  Varianten. Der Deckel-Faktor hebt den Deckel pro Karte (Luck.rarityMaxProbability) für
	  Economy.packCapRarities (Legendär, Mythisch, Secret).
	- Der Kauf ist ein einziger unteilbarer Schritt (Data.exchange: Währung weg, Karten dazu).
	  Ist nicht genug Platz für ALLE Karten frei, wird nichts gekauft.
	- Die Chancen jedes Packs (mit dem eigenen Glück) zeigt der Server vor dem Kauf an
	  (Draw.GetOdds Feld packs, Draw.GetPacks).
]]

local Economy = require(script.Parent.Economy)
local Luck = require(script.Parent.Luck)
local Rarities = require(script.Parent.Rarities)
local Worlds = require(script.Parent.Worlds)

export type PackInfo = {
	id: string,
	displayName: string,
	description: string,
	order: number,
	--- "Coins" | "Fossils"
	currency: string,
	--- Preis in `currency`
	price: number,
	cardCount: number,
	luckMultiplier: number,
	capMultiplier: number,
	portalChoice: boolean,
	--- Münzen-Packs: Stufe 1..7 (Spezial-Packs: nil)
	tier: number?,
	--- Münzen-Packs: letzte Etappe des Pools (Spezial-Packs: nil)
	maxStage: string?,
}

local Packs = {}

--- Beschreibung und Reihenfolge je Pack-ID (OFFEN, Standardwerte). Packs ohne Eintrag
--- erscheinen trotzdem (Reihenfolge wie in Economy.packs).
Packs.extra = {
	CoinPack1 = { order = 1, description = "Stufe 1: Dinos aus Trias I bis III. Glück ×3." },
	CoinPack2 = { order = 2, description = "Stufe 2: Dinos aus Trias und Jura I bis II. Glück ×5." },
	CoinPack3 = { order = 3, description = "Stufe 3: Dinos bis Kreide I. Glück ×8, höhere Höchstwerte (×1,5)." },
	CoinPack4 = { order = 4, description = "Stufe 4: Dinos bis Kreide III. Glück ×12, Höchstwerte ×2." },
	CoinPack5 = { order = 5, description = "Stufe 5: Dinos bis Eiszeit I. Glück ×20, Höchstwerte ×3." },
	CoinPack6 = { order = 6, description = "Stufe 6: Dinos bis Eiszeit II. Glück ×30, Höchstwerte ×4." },
	CoinPack7 = { order = 7, description = "Stufe 7: alle Dinos aller Welten. Glück ×50, Höchstwerte ×5." },
	SmallPack = { order = 11, description = "Spezial: 3 Karten aus einer offenen Etappe deiner Wahl, Glück ×100, Höchstwerte ×2." },
	BigPack = { order = 12, description = "Spezial: 5 Karten aus einer offenen Etappe deiner Wahl, Glück ×400, Höchstwerte ×3." },
	MegaPack = { order = 13, description = "Spezial: 10 Karten aus einer offenen Etappe deiner Wahl, Glück ×1000, Höchstwerte ×5." },
} :: { [string]: { order: number, description: string } }

--- Mindestabstand zwischen zwei Pack-Käufen eines Spielers (Sekunden).
Packs.purchaseCooldownSeconds = 1.5

--- Portal, wenn ein Pack keine Portalwahl und keinen Stufen-Pool hat: zufällig aus dieser Liste.
Packs.defaultPortals = { "Trias", "Jura", "Kreide", "Eiszeit" }

--- Welle B 08.12.2026: true = ein Münzen-Pack ist erst kaufbar, wenn seine letzte Etappe (maxStage) im laufenden
--- Durchgang offen ist. Standard false: Packs sind die bewusste Abkürzung über die Etappen ("Geld kauft bessere
--- Packs"), gebremst über den Preis und den Münzen-Reset beim Rebirth (docs/balancing.md 19). OFFEN.
Packs.requireStageUnlocked = false

--- Anzeige der Währungen (Münzen-Packs / Spezial-Packs).
Packs.currencyNames = {
	Coins = Economy.coins.displayName,
	Fossils = Economy.currency.displayName,
} :: { [string]: string }

--- Texte für Spieler.
Packs.texts = {
	--- Pool einer Stufe: "Trias I bis Jura II (36 Arten)".
	poolRange = "{from} bis {to} ({count} Arten)",
	--- Spezial-Packs: Pool = gewählte Etappe.
	poolChoice = "Etappe deiner Wahl (nur offene)",
	--- Stufen-Name: "Stufe 3".
	tierName = "Stufe {tier}",
	--- Gruppen im Shop.
	coinGroup = "Packs gegen Münzen",
	fossilGroup = "Spezial-Packs gegen Fossilien",
	--- Hinweis unter dem Glück-Faktor.
	--- {cap} = "×1,5" (Luck.formatMultiplier).
	capNote = "Höchstwerte {cap}: Legendär, Mythisch und Secret können in diesem Pack öfter kommen als beim Ziehen.",
	--- Packs.requireStageUnlocked = true: Pack noch gesperrt. {stage} = "Kreide III".
	stageLocked = "Erst ab {stage} in diesem Durchgang.",
}

local function fill(template: string, values: { [string]: any }): string
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		local value = values[key]
		return if value == nil then "{" .. key .. "}" else tostring(value)
	end))
end

local function positive(value: any, default: number): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value <= 0 then
		return default
	end
	return value
end

local function toInfo(def: Economy.PackDef, index: number): PackInfo
	local extra = Packs.extra[def.id]
	local raw = def :: any
	local currency = if raw.currency == "Coins" then "Coins" else "Fossils"
	local price = if currency == "Coins" then raw.priceCoins else raw.priceCurrency
	return {
		id = def.id,
		displayName = def.displayName,
		description = if extra then extra.description else "",
		order = if extra then extra.order else 100 + index,
		currency = currency,
		price = if type(price) == "number" then price else -1,
		cardCount = def.cardCount,
		luckMultiplier = def.luckMultiplier,
		capMultiplier = positive(raw.capMultiplier, 1),
		portalChoice = def.portalChoice == true,
		tier = if type(raw.tier) == "number" then raw.tier else nil,
		maxStage = if type(raw.maxStage) == "string" then raw.maxStage else nil,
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

--- true, wenn das Pack einen festen Stufen-Pool hat (Münzen-Packs).
function Packs.hasTierPool(pack: PackInfo): boolean
	return not pack.portalChoice and pack.maxStage ~= nil and Worlds.isStage(pack.maxStage)
end

--- true, wenn die Pack-Werte gültig sind (Währung bekannt, ganzzahliger Preis >= 0, 1..50 Karten, Faktoren >= 1,
--- Münzen-Packs mit gültiger Etappe maxStage).
function Packs.isValid(pack: PackInfo): boolean
	local price = pack.price
	local count = pack.cardCount
	local mult = pack.luckMultiplier
	local cap = pack.capMultiplier
	local okCurrency = pack.currency == "Coins" or pack.currency == "Fossils"
	local okPool = pack.portalChoice or pack.maxStage == nil or Worlds.isStage(pack.maxStage)
	return okCurrency
		and okPool
		and type(price) == "number"
		and price == price
		and price >= 0
		and price % 1 == 0
		and price < 1e15
		and type(count) == "number"
		and count >= 1
		and count <= 50
		and count % 1 == 0
		and type(mult) == "number"
		and mult == mult
		and mult >= 1
		and mult < math.huge
		and type(cap) == "number"
		and cap == cap
		and cap >= 1
		and cap < 1000
end

--- Etappen des Stufen-Pools in Freischalt-Reihenfolge (Worlds.stageOrder bis einschliesslich maxStage).
--- Leere Liste für Packs ohne Stufen-Pool.
function Packs.getPoolStages(pack: PackInfo): { string }
	local result: { string } = {}
	if not Packs.hasTierPool(pack) then
		return result
	end
	for _, stageId in Worlds.stageOrder do
		table.insert(result, stageId)
		if stageId == pack.maxStage then
			break
		end
	end
	return result
end

--- Arten im Stufen-Pool (Heim-Arten und geliehene der Etappen, ohne Doppelte, Reihenfolge wie Worlds).
--- Zeitlich limitierte Dinos filtert der Server (DrawService) selbst.
function Packs.getPoolIds(pack: PackInfo): { string }
	local result: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, stageId in Packs.getPoolStages(pack) do
		for _, dinoId in Worlds.getPool(stageId) do
			if not seen[dinoId] then
				seen[dinoId] = true
				table.insert(result, dinoId)
			end
		end
	end
	return result
end

--- Text zum Pool: "Trias I bis Jura II (36 Arten)" bzw. "Etappe deiner Wahl (nur offene)".
function Packs.poolText(pack: PackInfo): string
	local stages = Packs.getPoolStages(pack)
	if #stages == 0 then
		return Packs.texts.poolChoice
	end
	return fill(Packs.texts.poolRange, {
		from = Worlds.stageName(stages[1]),
		to = Worlds.stageName(stages[#stages]),
		count = #Packs.getPoolIds(pack),
	})
end

--- Name der Währung eines Packs ("Münzen" / "Fossilien").
function Packs.currencyName(pack: PackInfo): string
	return Packs.currencyNames[pack.currency] or pack.currency
end

--- Deckel pro Karte für dieses Pack (Luck.rarityMaxProbability, für Economy.packCapRarities × capMultiplier).
function Packs.getCaps(pack: PackInfo?): { [string]: number }
	local factor = if pack then positive(pack.capMultiplier, 1) else 1
	local raised: { [string]: boolean } = {}
	for _, id in Economy.packCapRarities do
		raised[id] = true
	end
	local caps: { [string]: number } = {}
	for _, rarity in Rarities.list do
		if rarity.id ~= "Common" then
			local base = math.clamp(Luck.finite(Luck.rarityMaxProbability[rarity.id], 1), 0, 1)
			caps[rarity.id] = if raised[rarity.id] then math.clamp(base * factor, 0, 1) else base
		end
	end
	return caps
end

--[[
	Wahrscheinlichkeit jeder Seltenheit (Summe = 1) für eine Pack-Karte: wie Luck.rarityProbabilities mit
	Glück × luckMultiplier, aber mit den Pack-Deckeln (Packs.getCaps). pack = nil: wie Luck.rarityProbabilities.
	Zweiter Rückgabewert: { [rarityId] = true } für Seltenheiten am (Pack-)Deckel (Anzeige "Höchstwert").
]]
function Packs.rarityProbabilities(totalLuck: number, pack: PackInfo?): ({ [string]: number }, { [string]: boolean })
	local extra = if pack then math.max(Luck.finite(pack.luckMultiplier, 1), 1) else 1
	local luck = Luck.finite(Luck.finite(totalLuck, 1) * extra, 1)
	-- Pack-Faktoren dürfen über maxTotalLuck hinaus wirken, aber nie ins Unendliche (wie Luck.rarityProbabilities).
	luck = math.clamp(luck, 1, Luck.maxTotalLuck * 100)
	local caps = Packs.getCaps(pack)

	local result: { [string]: number } = {}
	local capped: { [string]: boolean } = {}
	local sum = 0
	for _, rarity in Rarities.list do
		if rarity.id ~= "Common" then
			local exponent = Luck.finite(Luck.rarityExponent[rarity.id], 1)
			local cap = caps[rarity.id] or 1
			local raw = (1 / rarity.oneIn) * luck ^ exponent
			if raw >= cap then
				capped[rarity.id] = true
			end
			local p = math.max(Luck.finite(math.min(raw, cap), 0), 0)
			result[rarity.id] = p
			sum += p
		end
	end
	if sum > Luck.maxNonCommonShare then
		local scale = Luck.maxNonCommonShare / sum
		for id, p in result do
			result[id] = p * scale
		end
		sum = Luck.maxNonCommonShare
	end
	result.Common = math.max(1 - sum, 0)
	return result, capped
end

--- Text mit Platzhaltern {name} füllen (für Packs.texts).
Packs.fill = fill

--- Stufen-Name ("Stufe 3") oder nil für Spezial-Packs.
function Packs.tierName(pack: PackInfo): string?
	if pack.tier == nil then
		return nil
	end
	return fill(Packs.texts.tierName, { tier = pack.tier })
end

return Packs
