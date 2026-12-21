--!strict
--[[
	SeasonPass.luau – Saison-Pass mit Gratis-Spur (unten) und Premium-Spur (oben).

	Umbau 16.12.2026 (Wunsch des Nutzers):
	- 50 Stufen, jeden KALENDERMONAT (UTC) eine neue Saison. Saison 1 = Dezember 2026, Saison 2 = Januar 2027 ...
	  (Kalendermonat statt fester 30 Tage: Saisonstart immer am 1. um 00:00 UTC, Namen und Monat passen immer
	  zusammen, kein Wegdriften. Die alte ID "S1" (56-Tage-Plan, Start ebenfalls 01.12.2026) bleibt gültig.)
	- Pass-XP: Sieg = xpPerWin, Niederlage = lossXpShare (50 %) davon. Bot-Kämpfe zählen, Freundeskämpfe nicht
	  (Config.Battle.modes.Friendly gibt keine Belohnung). Raids wie bisher (Config.Battle.bossRaid.rewards.seasonPassXp).
	- Premium gilt für die laufende Saison: Kauf (Dev-Product "SeasonPassPremium", im Spielstand), VIP (Gamepass
	  "VipLounge", jede Saison) oder Spielzeit-Belohnung (Sitzungs-Pass "SeasonPassPremium", nur bis Sitzungsende;
	  Abgeholtes bleibt, offene Premium-Stufen sind danach wieder gesperrt).
	- Belohnungen pro Stufe in `rewards` (unten): [Stufe] = { free = Reward, premium = Reward }.

	Belohnungs-Typen (Reward.type):
	  Currency    -> amount Zweitwährung (Fossilien/Knochen)
	  LuckPotion  -> count Glückstränke ×2 in den Vorrat (Luck.potion, der Spieler trinkt selbst)
	  PotionTime  -> potionId, seconds: Trank sofort aktiv (z. B. LuckPotionX5 15 Min.; Luck.potionTiers)
	  PassEgg     -> eggKind ("Coin" | "Fossil" | "Special" | "Hybrid" | "Premium"), count: echtes Ei öffnen
	                 (DrawService.grantPassEgg, höchstes offenes Ei der Art, normale Enthüllung). Inventar voll:
	                 nichts vergeben, Stufe bleibt abholbar.
	  Pack / Trophy / InventorySlots -> alte Typen (bleiben lesbar, werden in der neuen Tabelle nicht benutzt)

	Saison-IDs stehen im Spielstand: schedule.firstYear/firstMonth und idPrefix NICHT mehr ändern.
]]

export type RewardType = "Currency" | "LuckPotion" | "PotionTime" | "PassEgg" | "Pack" | "Trophy" | "InventorySlots"

export type Reward = {
	type: RewardType,
	amount: number?,
	count: number?,
	packId: string?,
	trophyId: string?,
	slots: number?,
	eggKind: string?,
	potionId: string?,
	seconds: number?,
}

export type SeasonInfo = {
	index: number,
	id: string,
	displayName: string,
	monthName: string,
	startsAt: number, -- Server-Unixzeit (UTC)
	endsAt: number, -- Server-Unixzeit (UTC), exklusiv
}

export type Track = {
	displayName: string,
	default: Reward?,
	overrides: { [number]: Reward },
}

local SeasonPass = {}

SeasonPass.rewardTypes = {
	Currency = "Currency",
	LuckPotion = "LuckPotion",
	PotionTime = "PotionTime",
	PassEgg = "PassEgg",
	Pack = "Pack",
	Trophy = "Trophy",
	InventorySlots = "InventorySlots",
}

--- 16.12.2026 (Wunsch des Nutzers): Saison = Kalendermonat (UTC). Saison 1 = Dezember 2026.
SeasonPass.schedule = {
	mode = "calendarMonth",
	firstYear = 2026,
	firstMonth = 12,
	idPrefix = "S",
}

--- Nur noch für alte Leser (früher feste Länge). Ungefähre Monatslänge.
SeasonPass.seasonLengthDays = 30

--- 16.12.2026 (Wunsch des Nutzers): Anzeigenamen je Saison-Nummer. Ohne Eintrag: "Saison <n>".
SeasonPass.seasonDisplayNames = {
	[1] = "Season 1",
	[2] = "Season 2",
	[3] = "Season 3",
	[4] = "Season 4",
	[5] = "Season 5",
	[6] = "Season 6",
	[7] = "Season 7",
	[8] = "Season 8",
	[9] = "Season 9",
	[10] = "Season 10",
	[11] = "Season 11",
	[12] = "Season 12",
} :: { [number]: string }

SeasonPass.monthNames = {
	"Januar", "Februar", "March", "April", "Mai", "Juni",
	"Juli", "August", "September", "Oktober", "November", "Dezember",
}

--- Alte Ei-Belohnungen (Typ "Pack"): "Egg" = Ei öffnen, sonst Gutschrift. Neue Tabelle benutzt PassEgg.
SeasonPass.packRewardMode = "Egg"
SeasonPass.eggRewardTemplate = "{count}× {kind}: {name}"
SeasonPass.trophyPerSeason = true

--- Beim Saisonwechsel erreichte, nicht abgeholte Belohnungen der alten Saison automatisch gutschreiben.
--- 16.12.2026: Ei-Belohnungen (PassEgg) kommen dabei als Ei-Guthaben in extra.SeasonPass.pendingEggs und
--- öffnen sich mit "Alle abholen" in der neuen Saison (die Enthüllung braucht einen Spieler, der zuschaut).
SeasonPass.autoClaimOnSeasonEnd = true

SeasonPass.tierCount = 50

--- 16.12.2026 (Wunsch des Nutzers): Pass-XP pro Kampf. Niederlage = lossXpShare des Sieges (50 %).
SeasonPass.xpPerWin = 50
SeasonPass.lossXpShare = 0.5
SeasonPass.xpPerLoss = math.floor(SeasonPass.xpPerWin * SeasonPass.lossXpShare + 0.5)

--- XP pro Stufe: baseXp + growth × (Stufe - 1).
--- 16.12.2026: Monatssaison (30 statt 56 Tage) -> 75 + 2 × (n - 1), gesamt 6'200 Pass-XP (vorher 9'900),
--- also ca. 124 Siege oder 248 Niederlagen pro Monat bis Stufe 50.
--- 16.12.2026 (Wunsch des Nutzers "etwas günstiger", dann "Zwischending"): baseXp 75 -> 62, gesamt 5'550 Pass-XP
--- (-10 %), Stufe 1 nach 2 Siegen, Stufe 5 nach 7, Stufe 10 nach 15, Stufe 30 nach 55, Stufe 50 nach 111 Siegen.
SeasonPass.xpPerTier = {
	baseXp = 62,
	growth = 2,
}

--- 16.12.2026 (Wunsch des Nutzers): VIP (Gamepass "VipLounge", Config/Monetization) – Premium in jeder Saison
--- plus xpBonus auf jede Pass-XP-Gutschrift aus Kämpfen.
SeasonPass.vip = {
	passKey = "VipLounge",
	xpBonus = 0.25,
}

--- 16.12.2026 (Wunsch des Nutzers): Robux-Skip (Dev-Product "SeasonPassSkip", Platzhalter-ID 0): genau eine
--- Stufe weiter. Ist die letzte Stufe schon erreicht, wenn der Kauf ankommt: refundFossils als Ausgleich.
SeasonPass.skip = {
	productKey = "SeasonPassSkip",
	refundFossils = 1000,
}

--- Premium-Kauf (Dev-Product, pro Saison) und Spielzeit-Premium (Sitzungs-Pass, Config/PlaytimeRewards.sessionPass.pool).
SeasonPass.premiumKey = "SeasonPassPremium"

--- 16.12.2026: Ei-Arten der Pass-Eier (Vertrag DrawService.grantPassEgg / getPassEggPreview, EggModel.buildPassEgg).
--- name = Anzeige, falls der DrawService (noch) keine Vorschau liefert; icon = Ersatz-Bild (Config/UiIcons).
SeasonPass.eggKinds = {
	Coin = { name = "Coin Egg", icon = "eggBasic", color = "coins" },
	Fossil = { name = "Bone Egg", icon = "egg", color = "fossils" },
	Special = { name = "Special Egg", icon = "special", color = "accent" },
	Hybrid = { name = "Hybrid Egg", icon = "hybrid", color = "level" },
	Premium = { name = "Premium Egg", icon = "eggGolden", color = "level" },
} :: { [string]: { name: string, icon: string, color: string } }

--- Höchstens so viele Eier pro Stufe (Schutz; Inventar braucht so viele freie Plätze).
SeasonPass.maxEggsPerTier = 5

---------------------------------------------------------------------------
-- 16.12.2026 (Wunsch des Nutzers): 50 Stufen. Gratis bewusst schwächer, Premium deutlich stärker.
-- Münz-Ei, Knochen-Ei (Fossil), Spezial-Ei, Hybrid-Ei (nur im Pass), Premium-Ei.
-- Glückstrank = ×2 30 Min. in den Vorrat; Trank ×5/×10 = sofort aktiv.
---------------------------------------------------------------------------
local function egg(kind: string, count: number): Reward
	return { type = "PassEgg", eggKind = kind, count = count }
end
local function bones(amount: number): Reward
	return { type = "Currency", amount = amount }
end
local function potions(count: number): Reward
	return { type = "LuckPotion", count = count }
end
local function boost(potionId: string, minutes: number): Reward
	return { type = "PotionTime", potionId = potionId, seconds = minutes * 60 }
end

SeasonPass.rewards = {
	[1] = { free = egg("Coin", 1), premium = egg("Coin", 2) },
	[2] = { free = bones(50), premium = bones(200) },
	[3] = { free = potions(1), premium = egg("Fossil", 1) },
	[4] = { free = egg("Coin", 1), premium = potions(2) },
	[5] = { free = egg("Fossil", 1), premium = egg("Premium", 1) },
	[6] = { free = bones(75), premium = egg("Coin", 3) },
	[7] = { free = egg("Coin", 1), premium = bones(300) },
	[8] = { free = potions(1), premium = egg("Special", 1) },
	[9] = { free = bones(100), premium = egg("Fossil", 2) },
	[10] = { free = egg("Fossil", 1), premium = egg("Hybrid", 1) },
	[11] = { free = egg("Coin", 1), premium = boost("LuckPotionX5", 15) },
	[12] = { free = bones(100), premium = egg("Coin", 3) },
	[13] = { free = potions(1), premium = bones(400) },
	[14] = { free = egg("Coin", 1), premium = egg("Fossil", 2) },
	[15] = { free = egg("Fossil", 1), premium = egg("Premium", 1) },
	[16] = { free = bones(125), premium = potions(3) },
	[17] = { free = egg("Coin", 1), premium = egg("Coin", 4) },
	[18] = { free = potions(1), premium = egg("Special", 1) },
	[19] = { free = bones(150), premium = bones(500) },
	[20] = { free = egg("Special", 1), premium = egg("Premium", 1) },
	[21] = { free = egg("Coin", 1), premium = egg("Fossil", 3) },
	[22] = { free = bones(150), premium = potions(3) },
	[23] = { free = potions(1), premium = egg("Coin", 4) },
	[24] = { free = egg("Coin", 2), premium = bones(600) },
	[25] = { free = egg("Fossil", 2), premium = egg("Hybrid", 1) },
	[26] = { free = bones(175), premium = boost("LuckPotionX5", 15) },
	[27] = { free = egg("Coin", 2), premium = egg("Fossil", 3) },
	[28] = { free = potions(1), premium = egg("Special", 2) },
	[29] = { free = bones(200), premium = egg("Coin", 5) },
	[30] = { free = egg("Fossil", 2), premium = egg("Premium", 1) },
	[31] = { free = egg("Coin", 2), premium = bones(700) },
	[32] = { free = bones(200), premium = potions(4) },
	[33] = { free = potions(2), premium = egg("Fossil", 3) },
	[34] = { free = egg("Coin", 2), premium = egg("Coin", 5) },
	[35] = { free = egg("Fossil", 2), premium = egg("Premium", 2) },
	[36] = { free = bones(250), premium = bones(800) },
	[37] = { free = egg("Coin", 2), premium = boost("LuckPotionX10", 15) },
	[38] = { free = potions(2), premium = egg("Special", 2) },
	[39] = { free = bones(250), premium = egg("Fossil", 4) },
	[40] = { free = egg("Special", 1), premium = egg("Hybrid", 1) },
	[41] = { free = egg("Coin", 3), premium = egg("Coin", 5) },
	[42] = { free = bones(300), premium = bones(1000) },
	[43] = { free = potions(2), premium = potions(5) },
	[44] = { free = egg("Fossil", 2), premium = egg("Fossil", 4) },
	[45] = { free = egg("Fossil", 3), premium = egg("Premium", 2) },
	[46] = { free = bones(300), premium = egg("Special", 3) },
	[47] = { free = egg("Coin", 3), premium = bones(1200) },
	[48] = { free = potions(3), premium = boost("LuckPotionX10", 30) },
	[49] = { free = bones(400), premium = egg("Premium", 3) },
	[50] = { free = egg("Hybrid", 1), premium = egg("Hybrid", 2) },
} :: { [number]: { free: Reward?, premium: Reward? } }

--- Alte Spuren (nur noch Anzeigename; Belohnungen kommen aus `rewards`).
SeasonPass.free = { displayName = "Free", default = nil, overrides = {} } :: Track
SeasonPass.premium = { displayName = "Premium", default = nil, overrides = {} } :: Track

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

--- Höchste abgeschlossene Stufe für `xp` Pass-XP (0 = noch keine, höchstens tierCount).
function SeasonPass.tierForXp(xp: number): number
	local total = 0
	for t = 1, SeasonPass.tierCount do
		total += SeasonPass.xpForTier(t)
		if xp < total then
			return t - 1
		end
	end
	return SeasonPass.tierCount
end

--- Unixzeit (UTC) des 1. eines Monats 00:00 (ohne os.time: das rechnet in der Ortszeit des Rechners).
local function monthStartUnix(year: number, month: number): number
	local y = if month <= 2 then year - 1 else year
	local era = y // 400
	local yoe = y - era * 400
	local mp = (month + 9) % 12
	local doy = (153 * mp + 2) // 5
	local doe = yoe * 365 + yoe // 4 - yoe // 100 + doy
	local days = era * 146097 + doe - 719468
	return days * 86400
end
SeasonPass.monthStartUnix = monthStartUnix

--- Jahr und Monat der Saison `index` (1-basiert).
local function yearMonthOf(index: number): (number, number)
	local zero = (SeasonPass.schedule.firstMonth - 1) + (index - 1)
	return SeasonPass.schedule.firstYear + zero // 12, zero % 12 + 1
end

--- Saison-Nummer (1-basiert) zur Server-Unixzeit `now`. Vor dem Start von Saison 1 gilt Saison 1.
function SeasonPass.getSeasonIndex(now: number): number
	local t = os.date("!*t", math.floor(now)) :: any
	local index = (t.year - SeasonPass.schedule.firstYear) * 12 + (t.month - SeasonPass.schedule.firstMonth) + 1
	return math.max(index, 1)
end

--- Saison-ID zu einer Saison-Nummer ("S1", "S2", ...).
function SeasonPass.getSeasonId(index: number): string
	return SeasonPass.schedule.idPrefix .. tostring(index)
end

--- Saison-Nummer aus einer Saison-ID, oder nil (falsches Format).
function SeasonPass.parseSeasonIndex(seasonId: string): number?
	local prefix = SeasonPass.schedule.idPrefix
	if string.sub(seasonId, 1, #prefix) ~= prefix then
		return nil
	end
	local n = tonumber(string.sub(seasonId, #prefix + 1))
	if n == nil or n < 1 or n % 1 ~= 0 then
		return nil
	end
	return n
end

--- Saison zu einer Saison-Nummer (Start, Ende, Name, Monat).
function SeasonPass.getSeasonByIndex(index: number): SeasonInfo
	local year, month = yearMonthOf(index)
	local nextYear, nextMonth = yearMonthOf(index + 1)
	return {
		index = index,
		id = SeasonPass.getSeasonId(index),
		displayName = SeasonPass.seasonDisplayNames[index] or `Season {index}`,
		monthName = `{SeasonPass.monthNames[month]} {year}`,
		startsAt = monthStartUnix(year, month),
		endsAt = monthStartUnix(nextYear, nextMonth),
	}
end

--- Aktuelle Saison zur Server-Unixzeit `now`.
function SeasonPass.getSeason(now: number): SeasonInfo
	return SeasonPass.getSeasonByIndex(SeasonPass.getSeasonIndex(now))
end

--- Belohnung einer Stufe. `trackId` = "free" oder "premium". nil = keine Belohnung.
function SeasonPass.getReward(trackId: string, tier: number): Reward?
	local row = SeasonPass.rewards[tier]
	if row ~= nil then
		return if trackId == "premium" then row.premium else row.free
	end
	local track: Track = if trackId == "premium" then SeasonPass.premium else SeasonPass.free
	return track.overrides[tier] or track.default
end

return SeasonPass
