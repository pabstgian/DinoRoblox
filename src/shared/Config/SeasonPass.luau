--!strict
--[[
	SeasonPass.luau – Saison-Pass mit Gratis-Spur und Premium-Spur.

	Die Gratis-Spur ist BEWUSST SCHWACH. Die guten Belohnungen liegen in der
	Premium-Spur (gekauft über Monetization.products.SeasonPassPremium).

	Aufbau:
	- tierCount Stufen. Stufe n braucht xpForTier(n) Pass-XP:
	      xpForTier(n) = baseXp + growth × (n - 1)
	- Pass-XP gibt es pro Kampf (xpPerWin / xpPerLoss).
	- Jede Spur hat eine Standard-Belohnung (default, oder nil = nichts) und
	  Ausnahmen (overrides) für bestimmte Stufen. getReward(track, tier) liefert
	  die Belohnung der Stufe.

	Belohnungs-Typen (Reward.type):
	  Currency   -> amount Zweitwährung
	  LuckPotion -> count Glückstränke (je Luck.potion)
	  Pack       -> packId (Economy.packs), count
	  Trophy     -> trophyId, permanente Trophäe (Park/Lexikon)

	Saison-Wechsel: neue Saison = Pass-Fortschritt zurücksetzen (Logik: Agent "Robux/Saison-Pass").
]]

export type RewardType = "Currency" | "LuckPotion" | "Pack" | "Trophy"

export type Reward = {
	type: RewardType,
	amount: number?,
	count: number?,
	packId: string?,
	trophyId: string?,
}

export type Track = {
	displayName: string,
	default: Reward?,
	overrides: { [number]: Reward },
}

local SeasonPass = {}

--- Länge der Saison (OFFEN, Standard 8 Wochen).
SeasonPass.seasonLengthDays = 56

SeasonPass.rewardTypes = {
	Currency = "Currency",
	LuckPotion = "LuckPotion",
	Pack = "Pack",
	Trophy = "Trophy",
}

SeasonPass.tierCount = 50

--- Pass-XP pro Kampf (OFFEN, Standard).
SeasonPass.xpPerWin = 50
SeasonPass.xpPerLoss = 15

--- XP pro Stufe: baseXp + growth × (Stufe - 1).
SeasonPass.xpPerTier = {
	baseXp = 100,
	growth = 10,
}

--- Gratis-Spur: bewusst schwach (kleine Fossilien-Beträge alle 5 Stufen, ein Trank, eine Trophäe).
SeasonPass.free = {
	displayName = "Gratis",
	default = nil,
	overrides = {
		[5] = { type = "Currency", amount = 25 },
		[10] = { type = "Currency", amount = 40 },
		[15] = { type = "Currency", amount = 40 },
		[20] = { type = "Currency", amount = 60 },
		[25] = { type = "LuckPotion", count = 1 },
		[30] = { type = "Currency", amount = 60 },
		[35] = { type = "Currency", amount = 80 },
		[40] = { type = "Currency", amount = 80 },
		[45] = { type = "Currency", amount = 100 },
		[50] = { type = "Trophy", trophyId = "SeasonFree" },
	},
} :: Track

--- Premium-Spur: jede Stufe etwas, alle 5 Stufen ein Trank, grössere Preise bei Meilensteinen.
SeasonPass.premium = {
	displayName = "Premium",
	default = { type = "Currency", amount = 75 },
	overrides = {
		[5] = { type = "LuckPotion", count = 1 },
		[10] = { type = "Pack", packId = "SmallPack", count = 1 },
		[15] = { type = "LuckPotion", count = 2 },
		[20] = { type = "Pack", packId = "SmallPack", count = 2 },
		[25] = { type = "Pack", packId = "BigPack", count = 1 },
		[30] = { type = "LuckPotion", count = 3 },
		[35] = { type = "Pack", packId = "BigPack", count = 1 },
		[40] = { type = "Pack", packId = "BigPack", count = 2 },
		[45] = { type = "LuckPotion", count = 5 },
		[50] = { type = "Pack", packId = "MegaPack", count = 1 },
	},
} :: Track

--- Benötigte Pass-XP für Stufe `tier` (1-basiert).
function SeasonPass.xpForTier(tier: number): number
	local cfg = SeasonPass.xpPerTier
	return cfg.baseXp + cfg.growth * (math.max(tier, 1) - 1)
end

--- Gesamt-XP, um Stufe `tier` abzuschliessen.
function SeasonPass.totalXpForTier(tier: number): number
	local total = 0
	for t = 1, math.min(tier, SeasonPass.tierCount) do
		total += SeasonPass.xpForTier(t)
	end
	return total
end

--- Belohnung einer Stufe. `trackId` = "free" oder "premium". nil = keine Belohnung.
function SeasonPass.getReward(trackId: string, tier: number): Reward?
	local track: Track = if trackId == "premium" then SeasonPass.premium else SeasonPass.free
	return track.overrides[tier] or track.default
end

return SeasonPass
