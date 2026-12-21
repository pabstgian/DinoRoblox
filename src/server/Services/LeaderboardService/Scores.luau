--!strict
--[[
	LeaderboardService/Scores.luau – berechnet die Bestenlisten-Werte aus einem Profil.

	Reine Rechnung, ändert nichts. Alle Werte sind ganze Zahlen zwischen 0 und Leaderboards.maxValue.

	  Wins        profile.stats.rewardedWins (nur belohnte Siege, Fehler-Runde C; alter Spielstand: battle.wins)
	  RarestDino  Höchstwert "Seltenster Dino" (stats.bestRarityScore oder bester Dino im Besitz), Welle B 08.12.2026
	  Coins       profile.stats.coinsEarned (alle je verdienten Münzen), Welle B 08.12.2026
	  WinRate     Promille Siege / Kämpfe, 0 unter winRate.minBattles, Welle B 08.12.2026
	              (Sicherheit C2: nur belohnte Siege, alle Niederlagen)
	  Battles     profile.stats.rewardedBattles (nur belohnte Kämpfe, Sicherheit C2 08.12.2026;
	              alter Spielstand: battle.wins + battle.losses), Welle B 08.12.2026
	  Packs       profile.stats.packsOpened, Welle B 08.12.2026
	  Collection  Summe der Kartenwerte aller VERSCHIEDENEN Karten im Besitz (siehe unten)
	  Level       profile.stats.highestLevel
	  Rebirths    profile.rebirth.count
	  Rank1v1     Rang 1 gegen 1 (20.12.2026): momentane Rangpunkte stats.rankPoints (Woche: "current")

	Kartenwert = Rarities.rarityScore(Seltenheit des Dinos) × Leaderboards.collection.variantFactor(Variante)

	Fairness:
	- Jede Kombination (Dino-ID + Variante) zählt einmal. 50 Kopien desselben Gewöhnlichen bringen nichts.
	- Es gibt nur 124 Dinos × 7 Varianten + 150 Hybride × 1 (Hybride haben nie eine Variante, also 1018
	  Kombinationen, seit 19.12.2026; vorher 100 Hybride, 968), die Summe ist also nach oben begrenzt, und alle
	  Gewöhnlich- und Ungewöhnlich-Dinos zusammen (alle Varianten) machen weniger als 1 % der Maximalsumme aus.
	- Es zählt der aktuelle Besitz (Inventar), nicht das Lexikon: Verkaufte oder fusionierte Karten zählen nicht mehr.
	- Optional (collection.topN > 0): nur die N wertvollsten verschiedenen Karten zählen.

	Wochen-Listen (Welle B 08.12.2026): Scores.snapshot liefert die Allzeit-Werte und die "aktuellen" Werte
	(bester Dino im Besitz, höchstes Level im Besitz, Siege und Kämpfe für die Quote). Scores.weeklyValues rechnet
	daraus mit dem Wochen-Eintrag des Profils (extra.LeaderboardWeek: Startwerte und Höchstwerte der Woche) die
	Wochenwerte. Scores.newWeek legt einen neuen Wochen-Eintrag an.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function loadShared(...: string): any
	local node: Instance = ReplicatedStorage
	for _, name in { ... } do
		node = node:WaitForChild(name)
	end
	return (require :: any)(node)
end

local Rarities = loadShared("Shared", "Config", "Rarities")
local Settings = loadShared("Shared", "Config", "Leaderboards")
local GameData = loadShared("Shared", "Data")
local ParkConfig = loadShared("Shared", "Config", "Park")
local ParkTycoon = loadShared("Shared", "Config", "ParkTycoon")
local ParkThemes = loadShared("Shared", "Config", "ParkThemes")

local Scores = {}

local maxValue: number = Settings.maxValue
local variantFactor: { [string]: number } = Settings.collection.variantFactor
local defaultVariantFactor: number = Settings.collection.defaultVariantFactor
local topN: number = Settings.collection.topN
--- Fehler-Runde C: Zähler der belohnten Siege (Config/Leaderboards.wins.statKey).
local winsStatKey: string = (type(Settings.wins) == "table" and Settings.wins.statKey) or "rewardedWins"
--- Sicherheit C2 08.12.2026: Zähler der belohnten Kämpfe (Config/Leaderboards.battles.statKey).
local battlesStatKey: string = (type(Settings.battles) == "table" and Settings.battles.statKey) or "rewardedBattles"

--- Macht aus irgendeiner Zahl einen gültigen Bestenlisten-Wert (ganz, nicht negativ, endlich, begrenzt).
function Scores.sanitize(value: any): number
	if type(value) ~= "number" or value ~= value then
		return 0
	end
	if value <= 0 then
		return 0
	end
	return math.floor(math.min(value, maxValue) + 0.5)
end

--- Wert einer einzelnen Karte (0 bei unbekannter ID).
function Scores.cardValue(dinoId: string, variant: string): number
	local rarityId = GameData.getRarity(dinoId)
	local rarity = if rarityId then Rarities.byId[rarityId] else nil
	if not rarity then
		return 0
	end
	local factor = variantFactor[variant] or defaultVariantFactor
	return rarity.rarityScore * factor
end

--- Sammlungswert aus dem Inventar (profile.dinos).
function Scores.collectionValue(profile: any): number
	local dinos = profile.dinos
	if type(dinos) ~= "table" then
		return 0
	end
	local seen: { [string]: boolean } = {}
	local values: { number } = {}
	local sum = 0
	for _, dino in dinos do
		local dinoId = dino.dinoId
		local variant = dino.variant
		if type(dinoId) == "string" and type(variant) == "string" then
			local key = dinoId .. "|" .. variant
			if not seen[key] then
				seen[key] = true
				local value = Scores.cardValue(dinoId, variant)
				if topN > 0 then
					table.insert(values, value)
				else
					sum += value
				end
			end
		end
	end
	if topN > 0 then
		table.sort(values, function(a, b)
			return a > b
		end)
		for index = 1, math.min(topN, #values) do
			sum += values[index]
		end
	end
	return Scores.sanitize(sum)
end

--[[
	"Meiste Siege" (Fehler-Runde C): nur belohnte Siege, Zähler profile.stats[Leaderboards.wins.statKey]
	(BattleService). Alter Spielstand ohne Zähler: profile.battle.wins, bis BattleService den Zähler anlegt.
]]
function Scores.winsValue(profile: any): number
	local stats = profile.stats
	local counted = if type(stats) == "table" then stats[winsStatKey] else nil
	if type(counted) == "number" then
		return Scores.sanitize(counted)
	end
	local battle = profile.battle
	return Scores.sanitize(if type(battle) == "table" then battle.wins else 0)
end

--- Rebirth 07.12.2026: Anzahl Rebirths (profile.rebirth.count, Ersatz stats.rebirths).
function Scores.rebirthsValue(profile: any): number
	local record = profile.rebirth
	if type(record) == "table" and type(record.count) == "number" then
		return Scores.sanitize(record.count)
	end
	local stats = profile.stats
	return Scores.sanitize(if type(stats) == "table" then stats.rebirths else 0)
end

--- Liest eine Zahl aus profile.stats (0, wenn sie fehlt).
local function statOf(profile: any, key: string): number
	local stats = profile.stats
	local value = if type(stats) == "table" then stats[key] else nil
	return if type(value) == "number" and value == value then value else 0
end

--[[
	Siege und Kämpfe für die Siegquote. Welle B 08.12.2026, Sicherheit C2 08.12.2026: Siege = nur belohnte Siege
	(Scores.winsValue), Niederlagen = alle (battle.losses; Aufgeben und Untätigkeit zählen als Niederlage, Aufgeben
	schützt die Quote also nicht). Kämpfe = Siege + Niederlagen. Vorher zählte jeder Sieg: ein Zweitkonto, das sofort
	aufgibt, brachte 1000 ‰ und damit den Wochen-Champion. Freundeskämpfe zählen nie.
]]
function Scores.battleCounts(profile: any): (number, number)
	local battle = profile.battle
	if type(battle) ~= "table" then
		return 0, 0
	end
	local wins = Scores.winsValue(profile)
	local losses = Scores.sanitize(battle.losses)
	return wins, wins + losses
end

--[[
	"Meiste Kämpfe" (Sicherheit C2 08.12.2026): nur belohnte Kämpfe, Sieg oder Niederlage (profile.stats[battles.statKey],
	BattleService). Unbelohnte (Aufgabe/AFK, Tagesgrenzen) zählen nicht, sonst füllen zwei Konten, die abwechselnd
	sofort aufgeben, die Wochen-Liste. Alter Spielstand ohne Zähler: battle.wins + battle.losses.
]]
function Scores.battlesValue(profile: any): number
	local stats = profile.stats
	local counted = if type(stats) == "table" then stats[battlesStatKey] else nil
	if type(counted) == "number" then
		return Scores.sanitize(counted)
	end
	local battle = profile.battle
	if type(battle) ~= "table" then
		return 0
	end
	return Scores.sanitize(Scores.sanitize(battle.wins) + Scores.sanitize(battle.losses))
end

--- Siegquote in Promille (floor), 0 unter `minBattles` Kämpfen. Welle B 08.12.2026.
function Scores.winRate(wins: number, battles: number, minBattles: number): number
	if battles <= 0 or battles < minBattles then
		return 0
	end
	return Scores.sanitize(math.floor(1000 * math.clamp(wins, 0, battles) / battles))
end

--- Bester Dino im Besitz ("Seltenster Dino") und höchstes Level im Besitz. Welle B 08.12.2026.
--- Sicherheit C2 08.12.2026: getauschte Dinos (dino.traded, ProfileOps.applyTrade) zählen nicht. Sonst kann eine
--- Gruppe einen Secret- oder Max-Level-Dino reihum tauschen: jeder hätte den Höchstwert, und bei Gleichstand gewinnen
--- alle (bis zu 10) den Wochen-Champion. Gezogen, Pack, Fusion, Geschenk und Abhol-Fach zählen weiter.
function Scores.ownedBest(profile: any): (number, number)
	local dinos = profile.dinos
	if type(dinos) ~= "table" then
		return 0, 0
	end
	local best = 0
	local level = 0
	for _, dino in dinos do
		if type(dino) == "table" and type(dino.dinoId) == "string" and dino.traded ~= true then
			local score = Settings.rarestScore(GameData.getRarity(dino.dinoId), dino.variant, dino.isHybrid == true, dino.dinoId, dino.egg)
			if score > best then
				best = score
			end
			if type(dino.level) == "number" and dino.level > level then
				level = dino.level
			end
		end
	end
	return Scores.sanitize(best), Scores.sanitize(level)
end

--- 21.12.2026: mit Drachen- und Unterwasser-Park zählt der beste der drei Parks.
--- 16.12.2026 "Bester Park": Summe der ausgestellten Dinos (21.12.2026: auch über der Kapazität, Park-Dinos überstehen den Rebirth).
function Scores.parkValue(profile: any): number
	local park = profile.park
	if type(park) ~= "table" or type(park.placements) ~= "table" or type(profile.dinos) ~= "table" then
		return 0
	end
	local sums: { [string]: number } = {}
	for slotKey, placement in park.placements do
		local theme = ParkThemes.themeOfKey(slotKey)
		local index = if theme then ParkConfig.slotIndex(ParkThemes.fromStore(theme, slotKey)) else nil
		local dino = if type(placement) == "table" then profile.dinos[placement.uid] else nil
		if index ~= nil and type(dino) == "table" then
			sums[theme] = (sums[theme] or 0) + Settings.parkDinoValue(ParkConfig.getRarityScore(dino.dinoId), dino.variant, dino.level)
		end
	end
	local best = 0
	for _, sum in sums do
		best = math.max(best, sum)
	end
	return Scores.sanitize(best)
end

export type Snapshot = {
	--- Allzeit-Werte, Schlüssel = Bestenlisten-ID.
	values: { [string]: number },
	--- "Aktuelle" Werte für die Wochen-Höchstwerte ("peak"): bester Dino / höchstes Level im Besitz.
	current: { [string]: number },
	--- Siege und Kämpfe mit Wertung (für die Wochen-Siegquote).
	rateWins: number,
	rateBattles: number,
}

--- Alle Allzeit-Werte und die Rohwerte für die Wochen-Listen. Welle B 08.12.2026.
function Scores.snapshot(profile: any): Snapshot
	local ownedRarest, ownedLevel = Scores.ownedBest(profile)
	local wins, battles = Scores.battleCounts(profile)
	local rarest = math.max(Scores.sanitize(Settings.upgradeRarest(statOf(profile, Settings.rarest.bestStatKey))), ownedRarest)
	return {
		values = {
			Wins = Scores.winsValue(profile),
			RarestDino = rarest,
			Coins = Scores.sanitize(statOf(profile, Settings.statKeys.coinsEarned)),
			-- 21.12.2026: aktive Sekunden über alle Tage (PlaytimeService, ohne AFK)
			Playtime = Scores.sanitize(if type(profile.playtime) == "table" then profile.playtime.total else 0),
			WinRate = Scores.winRate(wins, battles, Settings.winRate.minBattles),
			Battles = Scores.battlesValue(profile), -- Sicherheit C2 08.12.2026: nur belohnte Kämpfe
			Packs = Scores.sanitize(statOf(profile, Settings.statKeys.packsOpened)),
			Collection = Scores.collectionValue(profile),
			Level = Scores.sanitize(statOf(profile, "highestLevel")),
			Rebirths = Scores.rebirthsValue(profile),
			-- 20.12.2026: "Rang 1 gegen 1" (momentane Punkte) ersetzt "Bester Park" (Scores.parkValue bleibt ungenutzt)
			Rank1v1 = Scores.sanitize(statOf(profile, Settings.rank.statKey)),
		},
		current = {
			RarestDino = ownedRarest,
			Level = ownedLevel,
		},
		rateWins = wins,
		rateBattles = battles,
	}
end

--- Alle Allzeit-Werte. Schlüssel = Bestenlisten-ID (Config/Leaderboards.order).
--- Hinweis Rebirth: Welle E 08.12.2026: alle Dinos bleiben beim Rebirth, darum bleibt "Collection". "Level" ist
--- der höchste Level je erreicht (Profil), "RarestDino" und die Zähler bleiben ebenfalls.
function Scores.compute(profile: any): { [string]: number }
	return Scores.snapshot(profile).values
end

---------------------------------------------------------------------------
-- Wochen-Listen (Welle B 08.12.2026)
---------------------------------------------------------------------------

--[[
	Wochen-Eintrag im Profil (profile.extra.LeaderboardWeek), JSON-tauglich:
	  week     Wochennummer (Config/Leaderboards.weekOf)
	  base     Startwerte beim ersten Sehen in dieser Woche: [boardId] für "delta"-Listen, rateWins, rateBattles
	  peak     Höchstwerte der Woche für "peak"-Listen: [boardId]
	  written  Wert, der in der Wochen-Liste bestätigt steht: [boardId]
]]
export type WeekRecord = {
	week: number,
	base: { [string]: number },
	peak: { [string]: number },
	written: { [string]: number },
}

--- Neuer Wochen-Eintrag: alle Startwerte = aktuelle Werte (Wochenwert 0).
function Scores.newWeek(snap: Snapshot, week: number): WeekRecord
	local base: { [string]: number } = {}
	local peak: { [string]: number } = {}
	for _, def in Settings.list do
		if def.weekly == "delta" then
			base[def.id] = snap.values[def.id] or 0
		elseif def.weekly == "peak" then
			peak[def.id] = snap.current[def.id] or 0
		end
	end
	base.rateWins = snap.rateWins
	base.rateBattles = snap.rateBattles
	return { week = week, base = base, peak = peak, written = {} }
end

--- Liest einen Wochen-Eintrag aus dem Profil (nil, wenn er fehlt oder kaputt ist). Gibt eine KOPIE zurück.
function Scores.readWeek(raw: any): WeekRecord?
	if type(raw) ~= "table" or type(raw.week) ~= "number" or raw.week ~= raw.week then
		return nil
	end
	local function numbers(source: any): { [string]: number }
		local result: { [string]: number } = {}
		if type(source) == "table" then
			for key, value in source do
				if type(key) == "string" and type(value) == "number" and value == value then
					result[key] = value
				end
			end
		end
		return result
	end
	local peak = numbers(raw.peak)
	if peak.RarestDino then
		peak.RarestDino = Scores.sanitize(Settings.upgradeRarest(peak.RarestDino)) -- 19.12.2026: alte Punktzahl umrechnen
	end
	return { week = math.floor(raw.week), base = numbers(raw.base), peak = peak, written = numbers(raw.written) }
end

--[[
	Hebt die Höchstwerte ("peak") der Woche an und ergänzt fehlende Startwerte (neue Liste mitten in der Woche).
	Ändert `record`. Rückgabe: true, wenn sich etwas geändert hat (dann ins Profil schreiben).
]]
function Scores.updateWeek(record: WeekRecord, snap: Snapshot): boolean
	local changed = false
	for _, def in Settings.list do
		local id = def.id
		if def.weekly == "delta" and record.base[id] == nil then
			record.base[id] = snap.values[id] or 0
			changed = true
		elseif def.weekly == "peak" then
			local now = snap.current[id] or 0
			if record.peak[id] == nil or now > record.peak[id] then
				record.peak[id] = now
				changed = true
			end
		end
	end
	if record.base.rateWins == nil or record.base.rateBattles == nil then
		record.base.rateWins = snap.rateWins
		record.base.rateBattles = snap.rateBattles
		changed = true
	end
	return changed
end

--- Wochenwerte aus Momentaufnahme und Wochen-Eintrag. Schlüssel = Bestenlisten-ID.
function Scores.weeklyValues(snap: Snapshot, record: WeekRecord): { [string]: number }
	local result: { [string]: number } = {}
	for _, def in Settings.list do
		local id = def.id
		local mode = def.weekly
		local value = 0
		if mode == "delta" then
			value = (snap.values[id] or 0) - (record.base[id] or snap.values[id] or 0)
		elseif mode == "peak" then
			value = math.max(record.peak[id] or 0, snap.current[id] or 0)
		elseif mode == "rate" then
			local wins = snap.rateWins - (record.base.rateWins or snap.rateWins)
			local battles = snap.rateBattles - (record.base.rateBattles or snap.rateBattles)
			value = Scores.winRate(wins, battles, Settings.winRate.minBattlesWeekly)
		elseif mode == "current" then
			value = snap.values[id] or 0
		end
		result[id] = Scores.sanitize(value)
	end
	return result
end

return Scores
