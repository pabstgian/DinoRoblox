--!strict
--[[
	MonetizationService/Odds.luau – Chancen-Anzeige vor Robux-Käufen (Roblox-Regel: bei bezahlten Zufallsitems müssen
	die Chancen VOR dem Kauf sichtbar sein).

	Neubau 22.12.2026 (Wunsch des Nutzers: "nur ganz die wichtigsten Sachen"): je Ei ein Reiter mit den NORMALEN Chancen
	(Glück 1) und unten EIN Satz. Keine Varianten, keine Glücks-Faktoren, keine Spalten Basis/Jetzt/Danach. Die Varianten
	stehen im Ei-Fenster (Reiter "Odds").

	Rechnet NICHT selbst: Ei-Chancen kommen aus Packs.eggOdds (gleiche Formel wie DrawService).

	Odds.build(key, effect, info) liefert die Tabelle, die der Client anzeigt:
	{
	    key, displayName, effect,
	    eggs = { View },   -- Reiter
	    hint = string,     -- Satz unten
	    note = hint,       -- für den Ersatz-Dialog (PlaytimeController)
	}
	View = siehe Typ unten. eggId: Ei-Bild links (sonst icon); column / first: Titel der Spalten (sonst "Chance per egg" /
	    "Rarity"); hint ersetzt den Satz unten.
	info: displayName, dragon, views (fertige Reiter), eggIds (Reiter danach), multiplier, minutes, alreadyActive,
	    higherActive
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Rarities = require(ConfigFolder:WaitForChild("Rarities")) :: any
local Luck = require(ConfigFolder:WaitForChild("Luck")) :: any
local Eggs = require(ConfigFolder:WaitForChild("Eggs")) :: any
local Packs = require(ConfigFolder:WaitForChild("Packs")) :: any
local Traits = require(ConfigFolder:WaitForChild("Traits")) :: any
local DragonEggs = require(ConfigFolder:WaitForChild("DragonEggs")) :: any

export type Row = { id: string?, name: string, text: string }
export type View = {
	id: string,
	name: string,
	eggId: string?,
	dragon: boolean?,
	icon: string?,
	first: string?,
	column: string?,
	hint: string?,
	rows: { Row },
}

local HINT = "🍀 These are the normal odds. Your luck is added on top."

local Odds = {}

--- Chance (0..1) als Text: "70%", "6,2%", "0,25%".
function Odds.percent(p: number): string
	return (string.gsub(Luck.formatPercent(p), "%s", ""))
end

--- Zeilen aus { [Seltenheit] = Chance }, häufig zuerst, nur was wirklich vorkommt.
function Odds.rarityRows(chances: { [string]: number }): { Row }
	local rows: { Row } = {}
	for _, rarity in Rarities.list do
		local p = chances[rarity.id]
		if type(p) == "number" and p > 0 then
			table.insert(rows, { id = rarity.id, name = rarity.displayName, text = Odds.percent(p) })
		end
	end
	return rows
end

--- Reiter für ein Ei. Ohne chances: normale Chancen des Eis (Glück 1). Ohne name: Name des Eis.
function Odds.eggView(eggId: string, dragon: boolean?, chances: { [string]: number }?, name: string?): View?
	local egg = Eggs.get(eggId)
	if egg == nil then
		return nil
	end
	local result = chances
	if result == nil then
		local ok, odds = pcall(Packs.eggOdds, 1, egg, nil, nil)
		if not ok or type(odds) ~= "table" then
			warn(`[Monetization] Ei-Chancen konnten nicht berechnet werden: {tostring(odds)}`)
			return nil
		end
		result = odds
	end
	return {
		id = name or eggId,
		name = name or (if dragon then DragonEggs.displayName("Tempel", eggId) else nil) or egg.displayName,
		eggId = eggId,
		dragon = dragon == true,
		rows = Odds.rarityRows(result :: { [string]: number }),
	}
end

--- Reiter für ein Ei aus Paket oder Saison-Pass ("Coin" | "Fossil" | "Special" | "Premium" | "Hybrid"): das Ei, das der
--- Spieler jetzt bekäme (DrawService.passEggOdds).
function Odds.passView(draw: any, player: Player, kind: string, dragon: boolean?, name: string?): View?
	if type(draw) ~= "table" or type(draw.passEggOdds) ~= "function" then
		return nil
	end
	local ok, eggId, chances = pcall(draw.passEggOdds, player, kind, dragon)
	if not ok or type(eggId) ~= "string" then
		return nil
	end
	local view = Odds.eggView(eggId, dragon, chances, if kind == "Hybrid" then name or "Hybrid Egg" else name)
	if view and kind == "Hybrid" then
		view.eggId = nil
		view.icon = "eggRare"
		view.hint = "🍀 Always a hybrid. Your luck is added on top."
	end
	return view
end

--- Satz unten, je nach Angebot.
local function hintFor(effect: string, info: any): string
	local times = Luck.formatMultiplier(info.multiplier or 1)
	if effect == "luckGamepass" then
		return if info.alreadyActive
			then "You already have this luck. Your odds stay the same."
			else `🍀 This pass adds {times} luck on top of these odds.`
	elseif effect == "luckPotion" or effect == "serverLuck" then
		if info.alreadyActive then
			return `Already active. You get {info.minutes or 15} more minutes.`
		elseif info.higherActive then
			return "Stronger luck is active right now. Only the strongest counts."
		end
		return `🍀 Adds {times} luck on top of these odds for {info.minutes or 15} minutes.`
	elseif effect == "maxLuck" or effect == "meteorNuke" then
		return `🍀 Max luck is added on top of these odds for {info.minutes or 10} minutes.`
	elseif effect == "rebirthFill" then
		return if info.alreadyActive
			then "Your luck is already full. Your odds stay the same."
			else "🍀 Fills up your luck. It is added on top of these odds."
	elseif effect == "moreDraws" or effect == "companions" then
		return "This offer does not change the odds."
	end
	return HINT
end

--- Baut die Chancen-Anzeige für ein Angebot. `effect` aus Monetization.oddsEffects.
function Odds.build(key: string, effect: string, info: any): { [string]: any }
	local views: { View } = table.clone(info.views or {})
	for _, eggId in info.eggIds or {} do
		local view = Odds.eggView(eggId, info.dragon == true)
		if view then
			table.insert(views, view)
		end
	end
	if effect == "traitReroll" then
		local weights: { [string]: number } = if type(Traits.tierWeights) == "table" then Traits.tierWeights else {}
		local total = 0
		for _, weight in weights do
			total += math.max(weight, 0)
		end
		local rows: { Row } = {}
		for _, tier in Traits.tierOrder or {} do
			local weight = math.max(weights[tier] or 0, 0)
			if total > 0 and weight > 0 then
				table.insert(rows, { id = tier, name = Traits.tierName(tier), text = Odds.percent(weight / total) })
			end
		end
		table.insert(views, {
			id = "Traits",
			name = "3 new trait cards",
			column = "Chance per card",
			hint = "Luck does not change these odds.",
			rows = rows,
		})
	end
	local hint = hintFor(effect, info)
	return { key = key, displayName = info.displayName, effect = effect, eggs = views, hint = hint, note = hint }
end

return Odds
