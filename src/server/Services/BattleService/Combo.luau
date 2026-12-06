--!strict
--[[
	BattleService/Combo.luau – Kreis-Muster erzeugen und Eingabe-Zeiten prüfen (nur Server).

	- generate(): zufälliges Muster (Positionen UND Abstände zufällig, damit niemand es auswendig
	  lernt oder ein Makro mit festen Abständen benutzt).
	- effectiveTime(): macht aus der vom Client gemeldeten Zeit die Zeit, die der Server gelten lässt.
	- Tracker: erkennt unmenschlich gleichmässige Serien (Makro-Schutz).

	Dieses Modul rechnet nur. Es kennt keine Spieler und schickt nichts.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function requireChild(parent: Instance, name: string): any
	return (require :: any)(parent:WaitForChild(name))
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = requireChild(Shared, "Config")
local BattleShared = requireChild(Shared, "Battle")

local BattleConfig = Config.Battle
local Rules = BattleShared.Rules

local Combo = {}

export type Circle = {
	x: number,
	y: number,
	appearAt: number,
	hitAt: number,
	expireAt: number,
}

export type Pattern = {
	circles: { Circle },
	impactAt: number,
	windowScale: number,
	lifetime: number,
}

--- Zufallsquelle: Roblox-Random oder etwas mit denselben Methoden.
export type Rng = {
	NextNumber: (self: any, min: number?, max: number?) -> number,
	NextInteger: (self: any, min: number, max: number) -> number,
}

local function round3(value: number): number
	return math.floor(value * 1000 + 0.5) / 1000
end

--[[
	Erzeugt ein Muster mit `count` Kreisen, das bei `now` (Server-Zeit) beginnt.
	lifetime = Sekunden, die ein Kreis sichtbar ist. windowScale = Faktor auf die Trefferfenster.
]]
function Combo.generate(rng: Rng, count: number, lifetime: number, windowScale: number, now: number): Pattern
	local cfg = BattleConfig.combo
	local hitWindow = Rules.hitWindow(windowScale)
	local approach = Rules.approachSeconds(lifetime, windowScale)

	local circles: { Circle } = {}
	local hitAt = now + cfg.leadInSeconds + approach
	local lastX: number? = nil
	local lastY: number? = nil

	for index = 1, math.max(1, count) do
		if index > 1 then
			hitAt += cfg.gapMinSeconds + rng:NextNumber() * (cfg.gapMaxSeconds - cfg.gapMinSeconds)
		end

		-- Position: zufällig im erlaubten Bereich, nicht zu nah und nicht zu weit vom vorigen Kreis.
		local x = cfg.areaMin.x + rng:NextNumber() * (cfg.areaMax.x - cfg.areaMin.x)
		local y = cfg.areaMin.y + rng:NextNumber() * (cfg.areaMax.y - cfg.areaMin.y)
		if lastX ~= nil and lastY ~= nil then
			for _ = 1, 8 do
				local dx = x - lastX
				local dy = y - lastY
				local distance = math.sqrt(dx * dx + dy * dy)
				if distance >= cfg.minDistance and distance <= cfg.maxDistance then
					break
				end
				x = cfg.areaMin.x + rng:NextNumber() * (cfg.areaMax.x - cfg.areaMin.x)
				y = cfg.areaMin.y + rng:NextNumber() * (cfg.areaMax.y - cfg.areaMin.y)
			end
		end
		lastX = x
		lastY = y

		circles[index] = {
			x = round3(x),
			y = round3(y),
			appearAt = hitAt - approach,
			hitAt = hitAt,
			expireAt = hitAt + hitWindow,
		}
	end

	return {
		circles = circles,
		impactAt = hitAt + cfg.impactDelaySeconds,
		windowScale = windowScale,
		lifetime = lifetime,
	}
end

--- Flache Liste { x1, y1, hitAt1, x2, … } für die Nachricht an den Client.
function Combo.flatten(pattern: Pattern): { number }
	local flat: { number } = {}
	for _, circle in pattern.circles do
		table.insert(flat, circle.x)
		table.insert(flat, circle.y)
		table.insert(flat, circle.hitAt)
	end
	return flat
end

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

--[[
	Welche Zeit lässt der Server für eine Eingabe gelten?

	claimed   = vom Client gemeldete Server-Zeit des Tipps (GetServerTimeNow auf dem Client)
	arrival   = Server-Zeit, zu der die Nachricht ankam
	pingSeconds = gemessene Laufzeit des Spielers (Player:GetNetworkPing), 0 wenn unbekannt

	Regeln:
	- Die Eingabe kann nicht NACH ihrer Ankunft passiert sein: später als arrival gilt arrival.
	- Sie kann höchstens (Ping + Toleranz, gedeckelt) VOR der Ankunft passiert sein. Wer eine ältere
	  Zeit meldet, bekommt die früheste erlaubte Zeit.
	Rückgabe: (Zeit, auffällig). auffällig = die gemeldete Zeit war unmöglich (kein Zahlwert, klar in
	der Zukunft oder weit vor dem erlaubten Bereich).
]]
function Combo.effectiveTime(claimed: any, arrival: number, pingSeconds: number): (number, boolean)
	if not isFiniteNumber(claimed) then
		return arrival, true
	end
	local net = BattleConfig.netcode
	local tolerance = BattleConfig.block.latencyToleranceSeconds
	local ping = if isFiniteNumber(pingSeconds) then math.max(pingSeconds, 0) else 0
	local maxBack = math.clamp(ping + tolerance, tolerance, net.maxBackdateSeconds)

	if claimed > arrival then
		return arrival, claimed > arrival + net.futureToleranceSeconds
	end
	if claimed < arrival - maxBack then
		return arrival - maxBack, claimed < arrival - net.maxBackdateSeconds - 1
	end
	return claimed, false
end

---------------------------------------------------------------------------
-- Makro-Schutz
---------------------------------------------------------------------------

export type Tracker = {
	samples: { number },
	nextSlot: number,
	size: number,
}

function Combo.newTracker(size: number): Tracker
	return { samples = {}, nextSlot = 1, size = math.max(2, size) }
end

--- Merkt sich einen Abstand (Sekunden) zwischen Eingabe und idealem Zeitpunkt.
function Combo.track(tracker: Tracker, offsetSeconds: number)
	tracker.samples[tracker.nextSlot] = offsetSeconds
	tracker.nextSlot = tracker.nextSlot % tracker.size + 1
end

function Combo.resetTracker(tracker: Tracker)
	table.clear(tracker.samples)
	tracker.nextSlot = 1
end

--- Standardabweichung der gemerkten Abstände und ihre Anzahl.
function Combo.spread(tracker: Tracker): (number, number)
	local count = #tracker.samples
	if count < 2 then
		return math.huge, count
	end
	local sum = 0
	for _, value in tracker.samples do
		sum += value
	end
	local mean = sum / count
	local variance = 0
	for _, value in tracker.samples do
		variance += (value - mean) * (value - mean)
	end
	return math.sqrt(variance / count), count
end

--- true, wenn die Serie gleichmässiger ist, als ein Mensch tippen kann.
function Combo.isInhuman(tracker: Tracker, minSamples: number, minStdDev: number): boolean
	local deviation, count = Combo.spread(tracker)
	return count >= minSamples and deviation < minStdDev
end

return Combo
