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
	    packs     = { { id, displayName, cardCount, priceCurrency, luckMultiplier, rarities } }?
	    variants  = { VariantOdds }, -- feste Varianten-Chancen pro Karte
	}
	RarityOdds  = { id, displayName, probability (0..1), oneIn (1 zu N, 0 wenn unmöglich) }
	VariantOdds = { id, displayName, probability, oneIn }
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Rarities = require(ConfigFolder:WaitForChild("Rarities")) :: any
local Variants = require(ConfigFolder:WaitForChild("Variants")) :: any
local Luck = require(ConfigFolder:WaitForChild("Luck")) :: any
local Economy = require(ConfigFolder:WaitForChild("Economy")) :: any

export type RarityOdds = { id: string, displayName: string, probability: number, oneIn: number }

export type OddsInfo = {
	displayName: string,
	currentLuck: number,
	--- Gamepass "2× Glück" ODER Zeit-Boost aus den Spielzeit-Belohnungen (fast-paced 07.12.2026).
	hasLuckGamepass: boolean,
	--- fast-paced 07.12.2026: nur der Zeit-Boost wirkt, der Gamepass gehört dem Spieler nicht.
	luckBoostOnly: boolean?,
	potionActive: boolean,
}

local Odds = {}

local function toOneIn(p: number): number
	if p <= 0 then
		return 0
	end
	return 1 / p
end

--- Seltenheits-Chancen als geordnete Liste (häufig -> selten). nil, wenn die Formel scheitert.
function Odds.rarityList(totalLuck: number, extraMultiplier: number?): { RarityOdds }?
	local ok, probabilities = pcall(Luck.rarityProbabilities, totalLuck, extraMultiplier)
	if not ok or type(probabilities) ~= "table" then
		warn(`[Monetization] Chancen konnten nicht berechnet werden: {tostring(probabilities)}`)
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

--- Feste Varianten-Chancen pro Karte. Der Server würfelt in Variants.rollOrder (selten zuerst),
--- die erste Variante, die trifft, gewinnt. Daraus ergibt sich die echte Chance je Variante.
function Odds.variantList(): { RarityOdds }
	local result: { RarityOdds } = {}
	local remaining = 1
	local effective: { [string]: number } = {}
	for _, id in Variants.rollOrder do
		local def = Variants.byId[id]
		local oneIn = def and def.oneIn
		if type(oneIn) == "number" and oneIn > 0 then
			local p = 1 / oneIn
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

local function packList(currentLuck: number): { any }
	local result = {}
	for _, pack in Economy.packs do
		table.insert(result, {
			id = pack.id,
			displayName = pack.displayName,
			cardCount = pack.cardCount,
			priceCurrency = pack.priceCurrency,
			luckMultiplier = pack.luckMultiplier,
			rarities = Odds.rarityList(currentLuck, pack.luckMultiplier),
		})
	end
	return result
end

--- Baut die Chancen-Anzeige für ein Angebot. `effect` aus Monetization.oddsEffects.
function Odds.build(key: string, effect: string, info: OddsInfo): { [string]: any }
	local currentLuck = info.currentLuck
	local result: { [string]: any } = {
		key = key,
		displayName = info.displayName,
		effect = effect,
		currentLuck = currentLuck,
		base = Odds.rarityList(1),
		current = Odds.rarityList(currentLuck),
		variants = Odds.variantList(),
		portalNote = "Die Seltenheits-Chancen gelten in allen Portalen gleich. Varianten-Chancen sind fest und werden von Glück nie verändert.",
	}

	if effect == "luckGamepass" then
		if info.hasLuckGamepass then
			if info.luckBoostOnly then
				-- fast-paced 07.12.2026: Gratis-Zeit-Boost aktiv (kein Besitz). Glück enthält ihn schon.
				result.note = "Dein Gratis-Boost 2× Glück läuft gerade. Solange er wirkt, ändert ein Kauf deine Chancen nicht. Danach behältst du 2× Glück dauerhaft."
			else
				result.note = "Du besitzt 2× Glück bereits. Deine Chancen ändern sich durch einen weiteren Kauf nicht."
			end
			result.withPurchase = { luck = currentLuck, rarities = result.current }
		else
			local luck = currentLuck * Luck.gamepassMultiplier
			result.note = `2× Glück multipliziert dein Glück dauerhaft mit {Luck.gamepassMultiplier}. So sähen deine Chancen jetzt aus:`
			result.withPurchase = { luck = luck, rarities = Odds.rarityList(luck) }
		end
	elseif effect == "luckPotion" then
		local minutes = math.floor(Luck.potion.durationSeconds / 60)
		if info.potionActive then
			result.note = `Dein Glückstrank wirkt schon. Ein weiterer verlängert die Wirkung um {minutes} Minuten, die Chancen bleiben gleich.`
			result.withPurchase = { luck = currentLuck, rarities = result.current }
		else
			local luck = currentLuck * Luck.potion.multiplier
			result.note = `Der Glückstrank multipliziert dein Glück {minutes} Minuten lang mit {Luck.potion.multiplier}. So sähen deine Chancen jetzt aus:`
			result.withPurchase = { luck = luck, rarities = Odds.rarityList(luck) }
		end
	elseif effect == "moreDraws" then
		result.note = "Dieses Angebot ändert die Chancen nicht. Du bekommst mehr oder schnellere Züge mit genau diesen Chancen pro Karte."
		result.withPurchase = { luck = currentLuck, rarities = result.current }
	elseif effect == "companions" then
		result.note = "Mehr Begleiter-Slots ändern die Chancen erst, wenn du dort weitere Begleiter ausrüstest (jeder Begleiter gibt etwas Glück je nach Seltenheit)."
		result.withPurchase = { luck = currentLuck, rarities = result.current }
		local companionLuck = {}
		for _, rarity in Rarities.list do
			table.insert(companionLuck, {
				id = rarity.id,
				displayName = rarity.displayName,
				luck = Luck.companionLuck[rarity.id] or 0,
			})
		end
		result.companionLuck = companionLuck
	elseif effect == "packs" then
		result.note = `Mit {Economy.currency.displayName} kaufst du Packs. Das sind die Chancen pro Karte in jedem Pack mit deinem Glück jetzt:`
		result.packs = packList(currentLuck)
	elseif effect == "seasonPass" then
		result.note = "Die Premium-Spur enthält Glückstränke und Packs (als Fossilien-Gutschrift). Chancen mit aktivem Glückstrank und pro Pack:"
		local luck = if info.potionActive then currentLuck else currentLuck * Luck.potion.multiplier
		result.withPurchase = { luck = luck, rarities = Odds.rarityList(luck) }
		result.packs = packList(currentLuck)
	end

	return result
end

return Odds
