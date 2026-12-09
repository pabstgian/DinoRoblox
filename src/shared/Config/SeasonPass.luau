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
	  Pack       -> packId, count. Eier statt Packs 09.12.2026: eine Ei-Belohnung. packId = alte Pack-ID
	                (SmallPack / BigPack / MegaPack = Fossil-Ei Platz 5 / Fossil-Ei Platz 6 / Spezial-Ei des
	                höchsten offenen Zeitalters, Eggs.fromLegacyPack mit dem Fortschritt des Spielers beim
	                Abholen) oder eine Ei-Id ("Jura_5"). Vergabe nach packRewardMode (unten). Der Typ heisst
	                weiter "Pack", damit gespeicherte Stände und der Client nicht brechen.
	  Trophy     -> trophyId, permanente Trophäe (Park/Lexikon). Mit trophyPerSeason bekommt die
	                ID die Saison angehängt ("SeasonFree_S1"), damit jede Saison eine eigene hat.
	  InventorySlots -> slots, dauerhaft zusätzliche Inventarplätze

	Saison-Wechsel: neue Saison = Pass-Fortschritt zurücksetzen (Logik: SeasonPassService).
	Saisons laufen automatisch nacheinander: Saison n beginnt bei
	    schedule.firstSeasonStartUnix + (n - 1) × seasonLengthDays Tage
	und hat die ID schedule.idPrefix .. n ("S1", "S2", ...). Die IDs stehen im Spielstand:
	firstSeasonStartUnix, seasonLengthDays und idPrefix nach dem Start NICHT mehr ändern
	(sonst springen alle Spieler in eine andere Saison).
]]

export type RewardType = "Currency" | "LuckPotion" | "Pack" | "Trophy" | "InventorySlots"

export type Reward = {
	type: RewardType,
	amount: number?,
	count: number?,
	packId: string?,
	trophyId: string?,
	slots: number?,
}

export type SeasonInfo = {
	index: number,
	id: string,
	displayName: string,
	startsAt: number, -- Server-Unixzeit (UTC)
	endsAt: number, -- Server-Unixzeit (UTC), exklusiv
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
	InventorySlots = "InventorySlots",
}

--- Saison-Kalender (OFFEN, Standard). Saison 1 beginnt am 01.12.2026 00:00 UTC.
SeasonPass.schedule = {
	firstSeasonStartUnix = 1796083200, -- 2026-12-01T00:00:00Z
	idPrefix = "S",
}

--- Optionale Anzeigenamen je Saison-Nummer. Ohne Eintrag: "Saison <n>".
SeasonPass.seasonDisplayNames = {} :: { [number]: string }

--- Ei-Belohnungen (Typ "Pack"), Eier statt Packs 09.12.2026:
---   "Egg"      = Ei(er) direkt öffnen (DrawService.grantPack, Ergebnis als Draw.Result mit source "PackReward").
---                Fehlt der Platz für alle Eier oder klappt das Öffnen nicht, gibt es ersatzweise den Preis des
---                Eis × count in seiner Währung (Fossilien). Beim automatischen Abholen am Saisonende immer Gutschrift.
---   "Currency" = immer Gutschrift des Ei-Preises × count (wie früher mit den Pack-Preisen).
--- OFFEN: Ei-Preise sind viel kleiner als die alten Pack-Preise (Trias-Fossil-Ei 20 statt Kleines Pack 250).
SeasonPass.packRewardMode = "Egg"

--- Anzeige der Ei-Belohnungen: Art des Eis (Packs.texts.kindNames) und Name, z. B. "1× Fossil-Ei: Bernstein-Ei".
SeasonPass.eggRewardTemplate = "{count}× {kind}: {name}"

--- Trophäen-IDs je Saison eindeutig machen ("<trophyId>_<seasonId>").
SeasonPass.trophyPerSeason = true

--- Beim Saisonwechsel erreichte, aber nicht abgeholte Belohnungen der alten Saison automatisch
--- gutschreiben (Spieler verlieren nichts, was sie schon verdient haben).
SeasonPass.autoClaimOnSeasonEnd = true

SeasonPass.tierCount = 50

--- Pass-XP pro Kampf (OFFEN, Standard).
SeasonPass.xpPerWin = 50
SeasonPass.xpPerLoss = 15

--- XP pro Stufe: baseXp + growth × (Stufe - 1).
--- Fehler-Runde 07.12.2026: growth 10 -> 4 (docs/balancing.md 13.2, Befund 7). Gesamt 17'250 -> 9'900 Pass-XP;
--- bei 10 erreichte ein Gelegenheitsspieler (30 Min./Tag) nur Stufe 38 von 50 und verpasste die Premium-Höhepunkte.
SeasonPass.xpPerTier = {
	baseXp = 100,
	growth = 4,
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
		-- Eier statt Packs 09.12.2026: SmallPack = Fossil-Ei (Platz 5), BigPack = Fossil-Ei (Platz 6),
		-- MegaPack = Spezial-Ei, jeweils im höchsten offenen Zeitalter des Spielers (Eggs.fromLegacyPack)
		[10] = { type = "Pack", packId = "SmallPack", count = 1 },
		[12] = { type = "InventorySlots", slots = 10 },
		[15] = { type = "LuckPotion", count = 2 },
		[20] = { type = "Pack", packId = "SmallPack", count = 2 },
		[24] = { type = "InventorySlots", slots = 10 },
		[25] = { type = "Pack", packId = "BigPack", count = 1 },
		[30] = { type = "LuckPotion", count = 3 },
		[35] = { type = "Pack", packId = "BigPack", count = 1 },
		[36] = { type = "InventorySlots", slots = 10 },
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

--- Saison-Nummer (1-basiert) zur Server-Unixzeit `now`. Vor dem Start von Saison 1 gilt Saison 1.
function SeasonPass.getSeasonIndex(now: number): number
	local length = SeasonPass.seasonLengthDays * 86400
	local elapsed = now - SeasonPass.schedule.firstSeasonStartUnix
	if elapsed < 0 then
		return 1
	end
	return math.floor(elapsed / length) + 1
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

--- Saison zu einer Saison-Nummer (Start, Ende, Name).
function SeasonPass.getSeasonByIndex(index: number): SeasonInfo
	local length = SeasonPass.seasonLengthDays * 86400
	local startsAt = SeasonPass.schedule.firstSeasonStartUnix + (index - 1) * length
	return {
		index = index,
		id = SeasonPass.getSeasonId(index),
		displayName = SeasonPass.seasonDisplayNames[index] or `Saison {index}`,
		startsAt = startsAt,
		endsAt = startsAt + length,
	}
end

--- Aktuelle Saison zur Server-Unixzeit `now`.
function SeasonPass.getSeason(now: number): SeasonInfo
	return SeasonPass.getSeasonByIndex(SeasonPass.getSeasonIndex(now))
end

--- Belohnung einer Stufe. `trackId` = "free" oder "premium". nil = keine Belohnung.
function SeasonPass.getReward(trackId: string, tier: number): Reward?
	local track: Track = if trackId == "premium" then SeasonPass.premium else SeasonPass.free
	return track.overrides[tier] or track.default
end

return SeasonPass
