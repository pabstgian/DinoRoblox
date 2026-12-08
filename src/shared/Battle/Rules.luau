--!strict
--[[
	Battle/Rules.luau – gemeinsame Kampfregeln für Server UND Client (Agent 16).

	Der SERVER entscheidet alles (Treffer, Schaden, Ergebnis). Der Client benutzt dieses Modul
	nur, um dasselbe anzuzeigen, was der Server rechnet: wann ein Kreis ideal getroffen ist,
	wie gross die Fenster sind, wann das Block-Fenster offen ist.

	    local BattleShared = require(ReplicatedStorage.Shared.Battle)
	    local Rules = BattleShared.Rules

	ZEIT
	- Alle Zeitstempel in Kampf-Nachrichten sind Server-Zeit: workspace:GetServerTimeNow().
	  Der Client liest dieselbe Uhr mit Rules.now() und meldet seine Eingaben in dieser Uhr.

	KREISE
	- Ein Kreis erscheint bei appearAt, der ideale Moment ist hitAt, er verfällt bei expireAt.
	  Sichtbar ist er genau `comboCircleLifetime` Sekunden (Config.Rarities):
	      hitAt    = appearAt + (lifetime - Gut-Fenster)
	      expireAt = hitAt + Gut-Fenster
	- Bewertung: Abstand |Tipp - hitAt| gegen die Fenster aus Config.Battle.ratings, jeweils
	  × windowScale (Seltenheit, ggf. × ComboAssist des Hybriden).
	- Die Kreise werden der Reihe nach getippt (1, 2, 3 …). Wer einen überspringt, hat ihn verpasst.
]]

local Config = require(script.Parent.Parent.Config)

local BattleConfig = Config.Battle
local Rarities = Config.Rarities

local Rules = {}

--- Index der Bewertungen in Config.Battle.ratings (1 = beste).
Rules.RATING_PERFECT = 1
Rules.RATING_GOOD = 2
Rules.RATING_MISSED = 3

--- Server-Zeit in Sekunden (auf Client und Server dieselbe Uhr).
function Rules.now(): number
	return workspace:GetServerTimeNow()
end

--- Sekunden pro Simulationsschritt des Servers.
function Rules.tickSeconds(): number
	return BattleConfig.tickSeconds
end

export type ComboSpec = {
	--- Ladezeit der Spezialfähigkeit in Sekunden.
	chargeSeconds: number,
	--- Anzahl Kreise.
	circles: number,
	--- Sekunden, die ein Kreis sichtbar ist.
	lifetime: number,
	--- Faktor auf die Trefferfenster (kleiner = schwerer).
	windowScale: number,
}

--- Kombo-Vorgaben einer Seltenheit (unbekannte ID: Werte von Common).
function Rules.getComboSpec(rarityId: string): ComboSpec
	local rarity = Rarities.byId[rarityId] or Rarities.list[1]
	return {
		chargeSeconds = rarity.specialChargeSeconds,
		circles = rarity.comboCircles,
		lifetime = rarity.comboCircleLifetime,
		windowScale = rarity.comboWindowScale,
	}
end

--- Halbe Breite des Fensters einer Bewertung in Sekunden (ratingIndex 1 = Perfekt, 2 = Gut).
function Rules.ratingWindow(ratingIndex: number, windowScale: number): number
	local rating = BattleConfig.ratings[ratingIndex]
	if rating == nil or rating.windowSeconds == math.huge then
		return math.huge
	end
	return rating.windowSeconds * windowScale
end

--- Halbe Breite des grössten Fensters, in dem ein Tipp noch zählt ("Gut").
function Rules.hitWindow(windowScale: number): number
	return Rules.ratingWindow(Rules.RATING_GOOD, windowScale)
end

--- Sekunden vom Erscheinen eines Kreises bis zum idealen Moment.
function Rules.approachSeconds(lifetime: number, windowScale: number): number
	return math.max(lifetime - Rules.hitWindow(windowScale), 0.3)
end

--- Bewertung (Index in Config.Battle.ratings) für den Abstand Tipp - idealer Moment.
function Rules.rateOffset(offsetSeconds: number, windowScale: number): number
	local off = math.abs(offsetSeconds)
	for index, rating in BattleConfig.ratings do
		if off <= rating.windowSeconds * windowScale then
			return index
		end
	end
	return #BattleConfig.ratings
end

--- Schadensanteil einer Bewertung (Perfekt 1.0, Gut 0.65, Verpasst 0.25).
function Rules.damageFactor(ratingIndex: number): number
	local rating = BattleConfig.ratings[ratingIndex] or BattleConfig.ratings[#BattleConfig.ratings]
	return rating.damageFactor
end

--- Punkte auf die Super-Leiste für eine Bewertung.
function Rules.superCharge(ratingIndex: number): number
	local rating = BattleConfig.ratings[ratingIndex] or BattleConfig.ratings[#BattleConfig.ratings]
	return rating.superCharge
end

--- Kombo-Faktor = Mittel der Schadensanteile aller Kreise (fehlende Kreise zählen als verpasst).
function Rules.comboFactor(ratingIndexes: { number }, circleCount: number): number
	if circleCount <= 0 then
		return 1
	end
	local sum = 0
	for index = 1, circleCount do
		sum += Rules.damageFactor(ratingIndexes[index] or Rules.RATING_MISSED)
	end
	return sum / circleCount
end

--[[
	Block-Fenster um einen Einschlag: Eingabe zählt zwischen `from` und `to` (Server-Zeit).
	bonusSeconds (Welle D 08.12.2026, Rebirth-Trait, optional): Fenster wird so viel länger, Anteil
	block.bonusShareBefore davor, der Rest danach. Server (Engine.block) und Client (Hud) rechnen gleich.
]]
function Rules.blockWindow(impactAt: number, bonusSeconds: number?): (number, number)
	local block = BattleConfig.block
	local bonus = 0
	if type(bonusSeconds) == "number" and bonusSeconds == bonusSeconds then
		bonus = math.clamp(bonusSeconds, 0, 1)
	end
	local share = math.clamp(tonumber(block.bonusShareBefore) or 0.75, 0, 1)
	return impactAt - block.windowBeforeSeconds - bonus * share, impactAt + block.windowAfterSeconds + bonus * (1 - share)
end

--[[
	Welle D 08.12.2026: Rebirth-Trait "Kombo-Fenster". bonusSeconds = Zugabe auf die GANZE Breite des
	Gut-Fensters (±0,30 s × windowScale). Rückgabe: (neuer windowScale, Zugabe auf die Lebensdauer der Kreise).
	Die Lebensdauer wächst um die halbe Zugabe: so bleibt die Anflugzeit (approachSeconds) gleich, der Kreis
	schrumpft gleich schnell, nur das Fenster ist breiter (Perfekt-Fenster wächst anteilig mit).
]]
function Rules.comboWindowBonus(windowScale: number, bonusSeconds: number?): (number, number)
	if type(bonusSeconds) ~= "number" or bonusSeconds ~= bonusSeconds or bonusSeconds <= 0 then
		return windowScale, 0
	end
	local good = BattleConfig.ratings[Rules.RATING_GOOD]
	local goodSeconds = if good and good.windowSeconds > 0 and good.windowSeconds < math.huge then good.windowSeconds else 0.3
	local half = math.clamp(bonusSeconds, 0, 1) / 2
	return windowScale + half / goodSeconds, half
end

--- Sekunden zwischen zwei normalen Angriffen bei einem Tempo-Wert.
function Rules.attackInterval(speed: number, minInterval: number, maxInterval: number): number
	local base = BattleConfig.autoAttackIntervalSeconds
	return math.clamp(base * 100 / math.max(speed, 1), minInterval, maxInterval)
end

--- Kreis-Layout für die Anzeige (Bildschirm-Anteile).
function Rules.getLayout(): { areaMin: { x: number, y: number }, areaMax: { x: number, y: number }, circleRadius: number }
	local combo = BattleConfig.combo
	return {
		areaMin = combo.areaMin,
		areaMax = combo.areaMax,
		circleRadius = combo.circleRadius,
	}
end

return Rules
