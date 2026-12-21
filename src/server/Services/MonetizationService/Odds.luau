--!strict
--[[
	MonetizationService/Odds.luau – Chancen-Anzeige vor Robux-Käufen (Roblox-Regel:
	bei bezahlten Zufallsitems müssen die Chancen VOR dem Kauf sichtbar sein).

	Rechnet NICHT selbst: Seltenheits-Chancen kommen immer aus Luck.rarityProbabilities
	(Formel gehört dem Ziehen, Agent 15). Varianten-Chancen sind fest (Variants.luau),
	Glück verändert sie nie.

	Odds.build(key, effect, info) liefert die Tabelle, die der Client anzeigt:
	{
	    key, displayName, effect, note,
	    currentLuck,                 -- Gesamtglück des Spielers jetzt
	    base      = { RarityOdds },  -- reine Basis-Chancen (Glück 1, ohne jeden Bonus)
	    current   = { RarityOdds },  -- Chancen mit dem Glück des Spielers jetzt
	    withPurchase = { luck, rarities = { RarityOdds } }?   -- Chancen MIT dem gekauften Effekt
	    packs     = { { id, displayName, cardCount, priceCurrency, luckMultiplier, capMultiplier, currency, rarities,
	                    age, kind } }?
	                 Eier statt Packs 09.12.2026: die Eier gegen Fossilien (Fossil-Eier und Spezial-Eier aller Zeitalter;
	                 die Robux-Angebote mit Effekt "packs" und der Saison-Pass geben Fossilien bzw. Eier). Chancen pro Ei
	                 mit Packs.eggOdds (gleiche Formel wie DrawService, Pool aus Eggs.luau, effektiv nach dem Rückgriff).
	    variants  = { VariantOdds }, -- feste Varianten-Chancen pro Karte
	    lines     = { string }?,     -- Shop-Ausbau 08.12.2026: zusätzliche Textzeilen (z. B. Spielzeit-Dinos)
	}
	Shop-Ausbau 08.12.2026: `info.withLuck` (Gesamtglück MIT dem Kauf) rechnet MonetizationService mit
	Luck.compute (alle Faktoren multipliziert, innerhalb einer Art zählt die höchste Stufe).
	RarityOdds  = { id, displayName, probability (0..1), oneIn (1 zu N, 0 wenn unmöglich) }
	VariantOdds = { id, displayName, probability, oneIn }
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Rarities = require(ConfigFolder:WaitForChild("Rarities")) :: any
local Variants = require(ConfigFolder:WaitForChild("Variants")) :: any
local Luck = require(ConfigFolder:WaitForChild("Luck")) :: any
local Economy = require(ConfigFolder:WaitForChild("Economy")) :: any
-- Eier statt Packs 09.12.2026: Ei-Chancen (Packs.eggOdds), gleiche Formel wie DrawService
local Packs = require(ConfigFolder:WaitForChild("Packs")) :: any
-- Welle D 08.12.2026: Rebirth-Traits des Spielers (info.traitBonuses) ändern seine echten Chancen mit
local Traits = require(ConfigFolder:WaitForChild("Traits")) :: any

export type RarityOdds = { id: string, displayName: string, probability: number, oneIn: number }

export type OddsInfo = {
	displayName: string,
	currentLuck: number,
	--- Glück-Gamepass mit mindestens diesem Faktor wirkt schon (Shop-Ausbau 08.12.2026: ohne Zeit-Boost,
	--- der ist ein eigener Faktor).
	hasLuckGamepass: boolean?,
	--- fast-paced 07.12.2026 (veraltet seit Shop-Ausbau 08.12.2026, bleibt für alte Aufrufer).
	luckBoostOnly: boolean?,
	potionActive: boolean,
	--- Shop-Ausbau 08.12.2026 (alle optional):
	withLuck: number?, -- Gesamtglück MIT dem Kauf (Luck.compute)
	multiplier: number?, -- Faktor des Angebots
	minutes: number?, -- Wirkzeit
	alreadyActive: boolean?, -- dieselbe Wirkung läuft schon (Kauf verlängert nur)
	higherActive: boolean?, -- eine höhere Stufe derselben Art wirkt gerade
	afterglowMinutes: number?,
	trophyName: string?,
	lines: { string }?,
}

local Odds = {}

local function toOneIn(p: number): number
	if p <= 0 then
		return 0
	end
	return 1 / p
end

--- Seltenheits-Chancen als geordnete Liste (häufig -> selten). nil, wenn die Formel scheitert.
function Odds.rarityList(totalLuck: number, extraMultiplier: number?, traitBonuses: any?): { RarityOdds }?
	local ok, probabilities = pcall(Luck.rarityProbabilities, totalLuck, extraMultiplier)
	if not ok or type(probabilities) ~= "table" then
		warn(`[Monetization] Chancen konnten nicht berechnet werden: {tostring(probabilities)}`)
		return nil
	end
	probabilities = Traits.applyRarityChances(probabilities, traitBonuses)
	local result: { RarityOdds } = {}
	for _, rarity in Rarities.list do
		local p = probabilities[rarity.id]
		if type(p) ~= "number" or p ~= p then
			p = 0
		end
		table.insert(result, {
			id = rarity.id,
			displayName = rarity.displayName,
			probability = p,
			oneIn = toOneIn(p),
		})
	end
	return result
end

--- Feste Varianten-Chancen pro Karte. Der Server würfelt in Variants.rollOrder (selten zuerst),
--- die erste Variante, die trifft, gewinnt. Daraus ergibt sich die echte Chance je Variante.
function Odds.variantList(multipliers: { [string]: number }?): { RarityOdds }
	local result: { RarityOdds } = {}
	local remaining = 1
	local effective: { [string]: number } = {}
	for _, id in Variants.rollOrder do
		local def = Variants.byId[id]
		local oneIn = def and def.oneIn
		if type(oneIn) == "number" and oneIn > 0 then
			-- Welle D 08.12.2026: Rebirth-Trait-Faktor (Traits.variantMultipliers), sonst 1
			local factor = if multipliers and type(multipliers[id]) == "number" then multipliers[id] else 1
			local p = factor / oneIn
			effective[id] = remaining * p
			remaining *= (1 - p)
		end
	end
	effective.None = remaining
	for _, def in Variants.list do
		local p = effective[def.id] or 0
		table.insert(result, {
			id = def.id,
			displayName = def.displayName,
			probability = p,
			oneIn = toOneIn(p),
		})
	end
	return result
end

--- Chancen pro Ei (Packs.eggOdds: Glück × Ei-Faktor, Ei-Deckel, nur ziehbare Seltenheiten, Rebirth-Traits,
--- Rückgriff auf den Pool aus Eggs.luau). nil bei Fehlern.
local function packRarityList(currentLuck: number, pack: any, traitBonuses: any?): { RarityOdds }?
	local ok, probabilities = pcall(Packs.eggOdds, currentLuck, pack, nil, traitBonuses)
	if not ok or type(probabilities) ~= "table" then
		warn(`[Monetization] Ei-Chancen konnten nicht berechnet werden: {tostring(probabilities)}`)
		return nil
	end
	local result: { RarityOdds } = {}
	for _, rarity in Rarities.list do
		local p = probabilities[rarity.id]
		if type(p) ~= "number" or p ~= p then
			p = 0
		end
		table.insert(result, {
			id = rarity.id,
			displayName = rarity.displayName,
			probability = p,
			oneIn = toOneIn(p),
		})
	end
	return result
end

--- Eier statt Packs 09.12.2026: nur Eier gegen Fossilien (Fossil-Eier, Spezial-Eier; Robux-Angebote mit Effekt
--- "packs" und der Saison-Pass geben Fossilien bzw. Eier; Münzen-Eier kosten nur erspielte Münzen). Jedes Ei hat
--- einen festen Pool, die Chancen gelten pro Ei.
--- dragon (21.12.2026): Shop der Drachenwelt, dieselben Chancen mit den Namen der Drachen-Eier.
local function packList(currentLuck: number, traitBonuses: any?, onlyIds: { string }?, dragon: boolean?): { any }
	local result = {}
	for _, pack in Packs.list() do
		local wanted = if onlyIds then table.find(onlyIds, pack.id) ~= nil else pack.currency == "Fossils"
		if wanted and Packs.isValid(pack) then
			table.insert(result, {
				id = pack.id,
				displayName = if dragon
					then (require(ConfigFolder:WaitForChild("DragonEggs")) :: any).displayName("Tempel", pack.id) or pack.displayName
					else pack.displayName,
				cardCount = pack.cardCount,
				priceCurrency = Traits.discounted(pack.price, if traitBonuses then traitBonuses.packDiscount else 0),
				currency = pack.currency,
				luckMultiplier = pack.luckMultiplier,
				capMultiplier = pack.capMultiplier,
				rarities = packRarityList(currentLuck, pack, traitBonuses),
				age = pack.age,
				kind = pack.kind,
			})
		end
	end
	return result
end

--- Baut die Chancen-Anzeige für ein Angebot. `effect` aus Monetization.oddsEffects.
function Odds.build(key: string, effect: string, info: OddsInfo): { [string]: any }
	local currentLuck = info.currentLuck
	-- Welle D 08.12.2026: Rebirth-Traits des Spielers (nil = keine); "base" bleibt ohne jeden Bonus
	local traitBonuses = (info :: any).traitBonuses
	local result: { [string]: any } = {
		key = key,
		displayName = info.displayName,
		effect = effect,
		currentLuck = currentLuck,
		base = Odds.rarityList(1),
		current = Odds.rarityList(currentLuck, nil, traitBonuses),
		variants = Odds.variantList(Traits.variantMultipliers(traitBonuses)),
		portalNote = "Every egg has its own luck factor and pool (odds in the egg window). Variant odds are fixed and never changed by luck.",
	}

	local function withPurchase(luck: number?)
		if type(luck) == "number" and luck == luck and luck > 0 then
			result.withPurchase = { luck = luck, rarities = Odds.rarityList(luck, nil, traitBonuses) }
		else
			result.withPurchase = { luck = currentLuck, rarities = result.current }
		end
	end
	local multiplierText = Luck.formatMultiplier(info.multiplier or 1)
	local stackNote =
		"Luck is added together: rebirth, Luck Pass, all different potions, max luck and server luck. For the Luck Pass and server luck the higher value counts."

	if effect == "luckGamepass" then
		if info.alreadyActive or info.hasLuckGamepass then
			result.note = `You already have a Luck Pass with at least {multiplierText}. Your odds don't change with this purchase.`
		else
			result.note = `{info.displayName} permanently adds {multiplierText} to your luck (instead of a weaker Luck Pass). {stackNote} Your odds would now look like this:`
		end
		withPurchase(info.withLuck)
	elseif effect == "luckPotion" then
		local minutes = info.minutes or math.floor(Luck.potion.durationSeconds / 60)
		if info.higherActive then
			result.note = `A stronger potion is active right now. This potion ({multiplierText}, {minutes} min) runs at the same time and only counts when it is the strongest. Odds now:`
		elseif info.alreadyActive then
			result.note = `This potion is already active. Another one extends it by {minutes} minutes, the odds stay the same.`
		else
			result.note = `The potion adds {multiplierText} to your luck for {minutes} minutes. {stackNote} Your odds would now look like this:`
		end
		withPurchase(info.withLuck)
	elseif effect == "maxLuck" then
		local minutes = info.minutes or 10
		if info.alreadyActive then
			result.note = `Max luck is already active. Another purchase extends it by {minutes} minutes, the odds stay the same.`
		else
			result.note = `Max luck: for {minutes} minutes your luck from wins counts as full (cap of your rebirth level), plus {multiplierText}. {stackNote} Your odds would now look like this:`
		end
		withPurchase(info.withLuck)
	elseif effect == "serverLuck" then
		local minutes = info.minutes or 15
		if info.higherActive then
			result.note = `Stronger server luck is running right now. This one ({multiplierText}, {minutes} min) runs at the same time and only counts when it is the strongest. It only works on this server. Odds now:`
		else
			result.note = `Server luck {multiplierText}: for {minutes} minutes for EVERYONE on this server (you too). It only works on this server and ends when the server closes. {stackNote} Your odds would now look like this:`
		end
		withPurchase(info.withLuck)
	elseif effect == "meteorNuke" then
		result.note = `Meteor-Nuke: Du bekommst {info.minutes or 10} Minuten Max-Glück und die Trophäe "{info.trophyName or "Meteor"}". Alle anderen bekommen danach {multiplierText} Glück für {info.afterglowMinutes or 5} Minuten. Dinos werden nur kurz versteinert, niemand verliert etwas. So sähen deine Chancen mit Max-Glück aus:`
		withPurchase(info.withLuck)
	elseif effect == "moreDraws" then
		result.note = "This offer does not change the odds. You open eggs in threes, faster or automatically, with exactly the odds of the egg."
		result.withPurchase = { luck = currentLuck, rarities = result.current }
	elseif effect == "companions" then
		-- Die Tabelle zeigt ein konkretes Beispiel, da die Rate vom Ei abhängt.
		local Eggs = require(ConfigFolder:WaitForChild("Eggs"))
		local example = Eggs.list[1]
		result.note = `The coin rate depends on the egg it came from, rarity, level and variant. Example values for {example.displayName} at level 1 without a variant.`
		result.withPurchase = { luck = currentLuck, rarities = result.current }
		local Companions = require(ConfigFolder:WaitForChild("Companions")) :: any
		local petCoins = {}
		for _, rarity in Rarities.list do
			table.insert(petCoins, {
				id = rarity.id,
				displayName = rarity.displayName,
				coinsPerSecond = Companions.getPetIncome(rarity.id, "None", 1, false, example.id, nil),
			})
		end
		result.petCoins = petCoins
	elseif effect == "packs" then
		result.note = `With {Economy.currency.displayName} you buy Fossil Eggs and Special Eggs (1 dino each). These are the odds per egg with your luck now (only unlocked eggs can be bought):`
		result.packs = packList(currentLuck, traitBonuses)
	elseif effect == "robuxEggs" then
		-- Store 10.12.2026: Robux-Eier und Packs mit Eiern (Fossil-Ei 6 bzw. Spezial-Ei 7 des höchsten Zeitalters)
		local dragon = (info :: any).dragon == true
		result.note = if dragon
			then "You get your highest open dragon eggs (1 dragon per egg, they open by themselves after the purchase). Odds per egg with your luck now:"
			else "You get eggs of your highest open era (1 dino per egg, they open by themselves after the purchase). Odds per egg with your luck now:"
		local ids = (info :: any).eggIds
		result.packs = packList(currentLuck, traitBonuses, if type(ids) == "table" and #ids > 0 then ids else nil, dragon)
		result.withPurchase = { luck = currentLuck, rarities = result.current }
	elseif effect == "playtime" then
		-- Welle E 08.12.2026: keine Dino-Belohnungen mehr; Zufall nur im Gamepass der Sitzung
		result.note = "Playtime rewards ×2: coins, fossils and potion/boost time count double. The game pass after 60 min is random (all passes from the list you don't have yet, equally likely):"
		result.withPurchase = { luck = currentLuck, rarities = result.current }
	elseif effect == "playtimeSkip" then
		-- Welle E 08.12.2026: "Alle überspringen" (Spielzeit der Sitzung)
		result.note = "Skip all: All playtime rewards of this session are ready right away. The game pass after 60 min is random (all passes from the list you don't have yet, equally likely) and lasts until you leave the server. Your dino odds don't change directly:"
		result.withPurchase = { luck = currentLuck, rarities = result.current }
	elseif effect == "rebirthFill" then
		-- Welle E 08.12.2026: Überspringen (Glück bis zum Deckel)
		if info.alreadyActive then
			result.note = "Your luck is already at the cap. Skipping does not change your odds."
		else
			result.note = "Skipping fills the luck you earned up to the cap of your rebirth level right away (the zones open). The fossil price of the rebirth stays. Your odds would then look like this:"
		end
		withPurchase(info.withLuck)
	elseif effect == "traitReroll" then
		-- Welle E 08.12.2026: neues Trait-Angebot
		result.note = "Reroll: 3 new trait cards (without maxed traits). The chance per rarity for each card is shown below. Your dino odds don't change."
		result.withPurchase = { luck = currentLuck, rarities = result.current }
	elseif effect == "seasonPass" then
		-- 16.12.2026 (Wunsch des Nutzers): neue Pass-Eier
		result.note = "The season pass contains luck potions and eggs (Coin, Bone, Special, Hybrid and Premium Egg, always the highest open egg of that kind). Odds with an active luck potion and per egg:"
		if type(info.withLuck) == "number" then
			withPurchase(info.withLuck)
		else
			local luck = if info.potionActive then currentLuck else currentLuck * Luck.potion.multiplier
			result.withPurchase = { luck = luck, rarities = Odds.rarityList(luck, nil, traitBonuses) }
		end
		result.packs = packList(currentLuck, traitBonuses)
	end

	if type(info.lines) == "table" and #info.lines > 0 then
		result.lines = info.lines
	end

	return result
end

return Odds
