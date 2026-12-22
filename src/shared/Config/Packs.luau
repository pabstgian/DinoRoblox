--!strict
--[[
	Packs.luau – Adapter über die Eier (Neubau "Eier statt Packs", 09.12.2026). Laden mit:

	    local Packs = require(ReplicatedStorage.Shared.Config.Packs)

	(Bewusst NICHT in Config/init.luau eingetragen, siehe docs/SCHNITTSTELLEN.md.)

	Die 10 Packs (7 Münzen-Packs Stufe 1–7, 3 Spezial-Packs gegen Fossilien, Welle B 08.12.2026) sind entfallen.
	Quelle der Wahrheit sind die 28 Eier in Config/Eggs.luau (Preis, Währung, Pool, Glück- und Deckel-Faktor,
	Freischalt-Schritt, Varianten-Faktoren). Packs.luau bleibt als dünne Schicht:
	- Packs.list() / Packs.get(eggId) liefern die Eier als PackInfo (cardCount = 1), damit alte Leser weiterlaufen
	  (MapService liest Packs.get(id).displayName per pcall, MonetizationService/Odds die Fossil-Eier).
	- Hier steht die EINE Chancen-Formel der Eier für Server (DrawService würfelt damit) und Anzeige
	  (Draw.GetPacks / Draw.GetOdds, MonetizationService/Odds): Packs.eggOdds.
	Stufen-Pools der alten Münzen-Packs (getPoolStages, getPoolIds, poolText, hasTierPool) sind entfallen.

	Regeln (Entscheide des Nutzers 09.12.2026, docs/systeme/Draw.md):
	- 1 Ei = 1 Dino. Seltenheit: eigenes Gesamtglück × egg.luckMultiplier (wirkt NUR auf die Seltenheit, nie auf
	  Varianten), Deckel pro Karte (Luck.rarityMaxProbability) × egg.capMultiplier für Economy.packCapRarities.
	- Nur ziehbare Seltenheiten (Rarities.isDrawable: Feld `drawable`, Ungewöhnlich zieht nie). Seltenheiten mit
	  `specialOnly` (Secret) nur in Eiern mit `allowSecret` (Spezial-Ei). Der Rest ist Gewöhnlich.
	- Fehlt die gewürfelte Seltenheit im Ei: nächste vorhandene DARUNTER, sonst nächste DARÜBER (Packs.resolveRarity).
	  Packs.eggOdds rechnet das ehrlich ein (effektive Chancen); der Server würfelt genau mit diesen Chancen.
	- Rebirth-Traits heben Seltenheiten relativ an (Traits.applyRarityChances, nach dem Deckel, vor dem Rückgriff).
	- Varianten: feste Chancen (Variants), × Rebirth-Traits × egg.variantMultipliers (nur Spezial-Ei); Variants
	  deckelt jeden Faktor bei ×10.
	- Der Kauf ist ein einziger unteilbarer Schritt (Data.exchange: Währung weg, Dinos dazu). Ist nicht genug Platz
	  für ALLE Eier eines Kaufs frei (Triple Open = 3), wird nichts gekauft.
]]

local Economy = require(script.Parent.Economy)
local Eggs = require(script.Parent.Eggs)
local Luck = require(script.Parent.Luck)
local Rarities = require(script.Parent.Rarities)
local Traits = require(script.Parent.Traits)

export type PackInfo = {
	--- Ei-Id ("Trias_1" … "Eiszeit_7")
	id: string,
	displayName: string,
	description: string,
	--- Reihenfolge wie Eggs.list (Zeitalter, dann Platz)
	order: number,
	--- "Coins" | "Fossils"
	currency: string,
	--- Grundpreis für 1 Ei in `currency` (ohne Trait-Rabatt)
	price: number,
	--- immer 1 (1 Ei = 1 Dino)
	cardCount: number,
	luckMultiplier: number,
	capMultiplier: number,
	--- immer false (Eier haben einen festen Pool; veraltet, bleibt für alte Leser)
	portalChoice: boolean,
	--- Stufe der Tribüne (1 = Trias)
	tier: number?,
	--- veraltet, immer nil (alte Münzen-Packs)
	maxStage: string?,
	--- Ei-Felder (Config/Eggs.luau)
	age: string,
	slot: number,
	kind: string,
	unlockStep: number,
	allowSecret: boolean,
	pool: { string },
	variantMultipliers: { [string]: number },
}

--- Seltenheit -> Dino-IDs (Pool eines Eis je Seltenheit).
export type PoolByRarity = { [string]: { string } }

local Packs = {}

--- Optionale Beschreibung/Reihenfolge je Ei-Id ({ order = n, description = "…" }). Leer = Standard.
Packs.extra = {} :: { [string]: { order: number?, description: string? } }

--- Mindestabstand zwischen zwei Ei-Käufen eines Spielers (Sekunden; gilt auch für Auto Open). OFFEN.
Packs.purchaseCooldownSeconds = 1 -- 22.12.2026 (Wunsch des Nutzers: "Open again" ohne lange Wartezeit): vorher 1.5

--- Fast Open (Gamepass oder Zeit-Boost): kürzerer Abstand zwischen zwei Ei-Käufen (Sekunden). OFFEN.
Packs.fastOpenCooldownSeconds = 0.5 -- 22.12.2026: vorher 0.75

--- Der Server akzeptiert einen Kauf minimal früher (Netzwerk-Schwankung, nicht stapelbar). Sekunden.
Packs.cooldownToleranceSeconds = 0.15

--- Höchstens so viele Eier auf einmal (Triple Open = 3; Geschenke wie Saison-Pass bis zu diesem Wert).
Packs.maxEggsPerOpen = 10

--- Anzeige der Währungen.
Packs.currencyNames = {
	Coins = Economy.coins.displayName,
	Fossils = Economy.currency.displayName,
} :: { [string]: string }

--- Texte für Spieler.
Packs.texts = {
	--- Art des Eis.
	kindNames = { Coins = "Egg", Fossils = "Fossil Egg", Special = "Special Egg" } :: { [string]: string },
	--- Standard-Beschreibung. {count} = Arten im Ei. (Feste Chancen 10.12.2026: kein Glück-Faktor mehr je Ei.)
	description = "{count} species. Fixed odds.",
	--- Zusatz für das Spezial-Ei.
	specialNote = "You only get this era's Secret here. Rare variants more often.",
	--- Hinweis unter dem Glück-Faktor. {cap} = "×1,5" (Luck.formatMultiplier).
	capNote = "Peak values {cap}: Legendary, Mythic and Secret can appear more often in this egg.",
	--- Gesperrt: Zeitalter noch zu. {prevAge} = Zeitalter davor.
	lockedAge = "Defeat the boss of {prevAge} first.",
	--- Gesperrt: Trainer fehlt. {step} = 1..3, {age} = Zeitalter.
	lockedTrainer = "Defeat trainer {step} in {age}.",
	--- Gesperrt: Boss fehlt.
	lockedBoss = "Defeat the boss of {age}.",
}

local function fill(template: string, values: { [string]: any }): string
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		local value = values[key]
		if key == "age" or key == "prev" then value = require(game:GetService("ReplicatedStorage").Shared.Config.AgeNames).of(value) end
		return if value == nil then "{" .. key .. "}" else tostring(value)
	end))
end

--- Text mit Platzhaltern {name} füllen (für Packs.texts).
Packs.fill = fill

local function positive(value: any, default: number): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value <= 0 then
		return default
	end
	return value
end

--- Kauf-Abstand mit oder ohne Fast Open.
function Packs.purchaseCooldown(hasFastOpen: boolean?): number
	if hasFastOpen then
		return positive(Packs.fastOpenCooldownSeconds, Packs.purchaseCooldownSeconds)
	end
	return positive(Packs.purchaseCooldownSeconds, 1.5)
end

local function toInfo(egg: Eggs.EggInfo, index: number): PackInfo
	local extra = Packs.extra[egg.id]
	local description = if extra and type(extra.description) == "string"
		then extra.description
		else fill(Packs.texts.description, {
			count = #egg.pool,
			luck = Luck.formatMultiplier(egg.luckMultiplier),
		})
	if egg.allowSecret and not (extra and type(extra.description) == "string") then
		description ..= " " .. Packs.texts.specialNote
	end
	return {
		id = egg.id,
		displayName = egg.displayName,
		description = description,
		order = if extra and type(extra.order) == "number" then extra.order else index,
		currency = egg.currency,
		price = egg.price,
		cardCount = 1,
		luckMultiplier = egg.luckMultiplier,
		capMultiplier = positive(egg.capMultiplier, 1),
		portalChoice = false,
		tier = egg.tier,
		maxStage = nil,
		age = egg.age,
		slot = egg.slot,
		kind = egg.kind,
		unlockStep = egg.unlockStep,
		allowSecret = egg.allowSecret == true,
		pool = table.clone(egg.pool),
		variantMultipliers = table.clone(egg.variantMultipliers),
	}
end

--- Alle Eier als PackInfo, Reihenfolge wie Eggs.list (Trias_1 … Eiszeit_7).
function Packs.list(): { PackInfo }
	local result: { PackInfo } = {}
	for index, egg in Eggs.list do
		table.insert(result, toInfo(egg, index))
	end
	table.sort(result, function(a, b)
		return a.order < b.order
	end)
	return result
end

--- Ein Ei als PackInfo oder nil (nur Ei-Ids; alte Pack-IDs übersetzt Eggs.fromLegacyPack).
function Packs.get(id: string): PackInfo?
	if type(id) ~= "string" then
		return nil
	end
	for index, egg in Eggs.list do
		if egg.id == id then
			return toInfo(egg, index)
		end
	end
	return nil
end

--- true, wenn die Ei-Werte gültig sind (Währung bekannt, ganzzahliger Preis >= 0, Faktoren >= 1, Pool nicht leer).
function Packs.isValid(pack: PackInfo): boolean
	local price = pack.price
	local mult = pack.luckMultiplier
	local cap = pack.capMultiplier
	local okCurrency = pack.currency == "Coins" or pack.currency == "Fossils"
	return okCurrency
		and type(price) == "number"
		and price == price
		and price >= 0
		and price % 1 == 0
		and price < 1e15
		and type(mult) == "number"
		and mult == mult
		and mult >= 1
		and mult < math.huge
		and type(cap) == "number"
		and cap == cap
		and cap >= 1
		and cap < 1000
		and type(pack.pool) == "table"
		and #pack.pool > 0
end

--- Name der Währung eines Eis ("Münzen" / "Fossilien").
function Packs.currencyName(pack: { currency: string }): string
	return Packs.currencyNames[pack.currency] or pack.currency
end

--- Text, warum ein Ei gesperrt ist, oder nil (offen). progress = profile.ageProgress (fehlt: nur Trias_1 offen).
function Packs.lockedText(eggId: string, progress: Eggs.Progress?): string?
	local egg = Eggs.get(eggId)
	if egg == nil or Eggs.isUnlockedIn(progress, eggId) then
		return nil
	end
	if not Eggs.isAgeOpen(progress, egg.age) then
		local index = Eggs.ageIndex(egg.age) or 1
		return fill(Packs.texts.lockedAge, { prevAge = Eggs.ageOrder[math.max(index - 1, 1)] })
	end
	if egg.unlockStep >= Eggs.BOSS_STEP then
		return fill(Packs.texts.lockedBoss, { age = egg.age })
	end
	return fill(Packs.texts.lockedTrainer, { step = egg.unlockStep, age = egg.age })
end

---------------------------------------------------------------------------
-- Seltenheiten im Ei
---------------------------------------------------------------------------

--- true, wenn die Seltenheit in diesem Ei gewürfelt werden kann (Common immer): Rarities.isDrawable mit
--- allowSecret des Eis (Felder `drawable`/`specialOnly`: Ungewöhnlich nie, Secret nur im Spezial-Ei).
function Packs.isRarityAllowed(rarityId: string, pack: { allowSecret: boolean }?): boolean
	if rarityId == "Common" then
		return true
	end
	return Rarities.isDrawable(rarityId, pack ~= nil and pack.allowSecret == true)
end

--- Deckel pro Karte für dieses Ei (Luck.rarityMaxProbability, für Economy.packCapRarities × capMultiplier).
function Packs.getCaps(pack: { capMultiplier: number }?): { [string]: number }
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
	Wahrscheinlichkeit jeder Seltenheit (Summe = 1) für 1 Ei, VOR dem Rückgriff auf den Pool.
	Feste Chancen 10.12.2026 (Entscheid des Nutzers): Grundlage ist Eggs.fixedOdds[Platz]. Gratis-Glück (Siege, Serie,
	Rebirth, Pets, Spielzeit) gibt es nicht mehr. `totalLuck` ist nur noch GEKAUFTES Glück (Luck.compute: Pass ×
	Trank × Max-Glück × Server × Event, 1 = nichts gekauft, höchstens Luck.maxEggBoost).
	Gekauftes Glück ×B: Legendär und besser (Luck.boostFromRarity; die niedrigste Seltenheit des Eis nie) werden
	B ^ Luck.eggBoostExponent-mal so häufig (16.12.2026, abnehmender Ertrag; vorher B-mal), zusammen höchstens
	Luck.maxBoostedShare (sonst wirkt weniger, Anzeige "Höchstwert"). Die übrigen Seltenheiten teilen sich den Rest im alten Verhältnis. Summe immer 1.
	Nur erlaubte Seltenheiten (Packs.isRarityAllowed, sonst 0). pack = nil: Platz 1 ohne Secret.
	Zweiter Rückgabewert: { [rarityId] = true } für Seltenheiten am Glück-Deckel (Luck.maxEggBoost erreicht).
]]
function Packs.rarityProbabilities(totalLuck: number, pack: any?): ({ [string]: number }, { [string]: boolean })
	local slot = if type(pack) == "table" and type(pack.slot) == "number" then pack.slot else 1
	-- 16.12.2026: Zeitalter mitgeben (Eggs.fixedOddsByAge: Münz-Eier Trias/Jura/Kreide mit eigenen Grundchancen)
	local age = if type(pack) == "table" and type(pack.age) == "string" then pack.age else nil
	local base = Eggs.oddsForSlot(slot, age)
	local maxBoost = math.max(Luck.finite(Luck.maxEggBoost, 1), 1)
	local boost = math.clamp(Luck.finite(totalLuck, 1), 1, maxBoost)

	-- Grund-Chancen auf erlaubte Seltenheiten (Summe auf 1 bringen, falls die Tabelle nicht genau 1 ergibt)
	local probs: { [string]: number } = {}
	local total = 0
	for _, rarity in Rarities.list do
		local p = 0
		if Packs.isRarityAllowed(rarity.id, pack) then
			p = math.max(Luck.finite(base[rarity.id], 0), 0)
		end
		probs[rarity.id] = p
		total += p
	end
	if total <= 0 then
		probs.Common = 1
		total = 1
	end

	-- Verstärkt werden Legendär und besser (Luck.boostFromRarity), nie die niedrigste Seltenheit des Eis (Spezial-Ei:
	-- Mythisch und Secret). Alle verstärkten Seltenheiten × B, zusammen höchstens Luck.maxBoostedShare (sonst B
	-- kleiner). Die übrigen Seltenheiten teilen sich den Rest im gleichen Verhältnis wie vorher.
	local startRarity = Rarities.get(if type(Luck.boostFromRarity) == "string" then Luck.boostFromRarity else "Legendary")
	local startOrder = if startRarity then startRarity.order else #Rarities.list
	local lowestOrder = #Rarities.list
	for _, rarity in Rarities.list do
		if probs[rarity.id] > 0 then
			lowestOrder = math.min(lowestOrder, rarity.order)
		end
	end
	startOrder = math.max(startOrder, lowestOrder + 1)

	local boostedBase, restBase = 0, 0
	for _, rarity in Rarities.list do
		local p = probs[rarity.id] / total
		probs[rarity.id] = p
		if rarity.order >= startOrder then
			boostedBase += p
		else
			restBase += p
		end
	end
	local maxShare = math.clamp(Luck.finite(Luck.maxBoostedShare, 0.6), 0, 1)
	-- 16.12.2026 (Wunsch des Nutzers): abnehmender Ertrag, Glück ×B wirkt als B ^ Luck.eggBoostExponent (vorher linear ×B)
	local exponent = math.clamp(Luck.finite(Luck.eggBoostExponent, 1), 0, 1)
	local power = boost ^ exponent
	local effective = power
	if boostedBase > 0 and boostedBase * effective > maxShare then
		effective = math.max(maxShare / boostedBase, 1)
	end
	local boostedShare = math.min(boostedBase * effective, 1)
	local restScale = if restBase > 0 then (1 - boostedShare) / restBase else 0

	local result: { [string]: number } = {}
	for _, rarity in Rarities.list do
		local p = probs[rarity.id]
		result[rarity.id] = if rarity.order >= startOrder then p * effective else p * restScale
	end

	local capped: { [string]: boolean } = {}
	if effective < power - 1e-9 or (boost >= maxBoost and maxBoost > 1 and Luck.finite(totalLuck, 1) > maxBoost) then
		for _, rarity in Rarities.list do
			if rarity.order >= startOrder and result[rarity.id] > 0 then
				capped[rarity.id] = true
			end
		end
	end
	return result, capped
end

--- Pool je Seltenheit aus der Eier-Liste (Seltenheit aus Eggs.rarityPlan). Für die Anzeige ohne Server-Pool
--- (MonetizationService/Odds). Der Server baut seinen Pool selbst (Seltenheit aus Shared.Data, Config/Limited).
--- Nur Seltenheiten, die im Ei ziehbar sind (Packs.isRarityAllowed: Secret nur mit allowSecret, Ungewöhnlich nie).
function Packs.defaultPool(pack: { pool: { string }, allowSecret: boolean }): PoolByRarity
	local byRarity: PoolByRarity = {}
	for _, rarity in Rarities.list do
		byRarity[rarity.id] = {}
	end
	local seen: { [string]: boolean } = {}
	for _, dinoId in pack.pool do
		local rarityId = Eggs.rarityPlan[dinoId]
		local list = if rarityId then byRarity[rarityId] else nil
		if list and rarityId and not seen[dinoId] and Packs.isRarityAllowed(rarityId, pack) then
			seen[dinoId] = true
			table.insert(list, dinoId)
		end
	end
	return byRarity
end

local function hasAny(pool: PoolByRarity?, rarityId: string): boolean
	local list = if pool then pool[rarityId] else nil
	return list ~= nil and #list > 0
end

--- Seltenheit, die im Ei wirklich kommt: die gewürfelte, sonst die nächste vorhandene DARUNTER, sonst die nächste
--- DARÜBER. nil, wenn der Pool leer ist.
function Packs.resolveRarity(pool: PoolByRarity?, rarityId: string): string?
	local rarity = Rarities.get(rarityId)
	if pool == nil or rarity == nil then
		return nil
	end
	for order = rarity.order, 1, -1 do
		local id = Rarities.list[order].id
		if hasAny(pool, id) then
			return id
		end
	end
	for order = rarity.order + 1, #Rarities.list do
		local id = Rarities.list[order].id
		if hasAny(pool, id) then
			return id
		end
	end
	return nil
end

--[[
	DIE Chancen-Formel der Eier (Server würfelt damit, Anzeige zeigt sie). Für 1 Ei:
	  1. Packs.rarityProbabilities (Glück × luckMultiplier, Deckel × capMultiplier, nur erlaubte Seltenheiten)
	  2. Rebirth-Traits (Traits.applyRarityChances; bonuses = Traits.forProfile(profile), nil = keine)
	  3. Rückgriff auf den Pool (Packs.resolveRarity: darunter, sonst darüber)
	poolByRarity = Server-Pool des Eis (nil: Packs.defaultPool). egg = EggInfo oder PackInfo.
	Rückgabe: (effektive Chancen { [rarityId] = p } für alle 7 Seltenheiten, Summe 1 bzw. 0 bei leerem Pool;
	{ [rarityId] = true } für Seltenheiten am Deckel, die im Ei vorkommen).
]]
function Packs.eggOdds(
	totalLuck: number,
	egg: any,
	poolByRarity: PoolByRarity?,
	bonuses: any?
): ({ [string]: number }, { [string]: boolean })
	local pool = poolByRarity or Packs.defaultPool(egg)
	local raw, cappedRaw = Packs.rarityProbabilities(totalLuck, egg)
	-- Feste Chancen 10.12.2026: Rebirth-Traits verschieben die Seltenheit NICHT mehr (Traits.rarityAffectsEggs).
	if Traits.rarityAffectsEggs == true then
		raw = Traits.applyRarityChances(raw, bonuses)
	end
	local effective: { [string]: number } = {}
	for _, rarity in Rarities.list do
		effective[rarity.id] = 0
	end
	for _, rarity in Rarities.list do
		local p = math.max(Luck.finite(raw[rarity.id], 0), 0)
		if p > 0 then
			local target = Packs.resolveRarity(pool, rarity.id)
			if target ~= nil then
				effective[target] += p
			end
		end
	end
	local capped: { [string]: boolean } = {}
	for id in cappedRaw do
		if hasAny(pool, id) then
			capped[id] = true
		end
	end
	return effective, capped
end

--- Varianten-Faktoren für 1 Ei: Rebirth-Traits (Traits.variantMultipliers) × egg.variantMultipliers (Spezial-Ei).
--- nil = feste Chancen. Variants deckelt jeden Faktor bei ×10.
function Packs.variantMultipliers(egg: any, traitFactors: { [string]: number }?): { [string]: number }?
	local own = if type(egg) == "table" and type(egg.variantMultipliers) == "table" then egg.variantMultipliers else nil
	if (own == nil or next(own) == nil) and traitFactors == nil then
		return nil
	end
	local result: { [string]: number } = {}
	if traitFactors then
		for id, value in traitFactors do
			result[id] = positive(value, 1)
		end
	end
	if own then
		for id, value in own do
			result[id] = (result[id] or 1) * positive(value, 1)
		end
	end
	return result
end

return Packs
