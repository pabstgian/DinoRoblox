--!strict
-- Exhibition only. Every spectator can seek to any moment using server time.
-- Keep all events in integer milliseconds so hitting a boundary changes both
-- the pose phase and the health display on the same sample.
local Timeline = {}

export type Frame = {
	phase: string,
	elapsed: number,
	duration: number,
	index: number,
	attacker: number,
	impact: number,
	heavy: boolean,
	ko: boolean,
	round: number,
	ids: {string},
	variants: {string},
	hp: {number},
	damage: number,
}

local intro, run, victory = 2000, 2400, 3200
local light, heavy, recover = 500, 920, 1180
local strikes = 9
-- Three big exchanges and a heavy finisher in each arrangement.
local accents = {
	{1, 4, 6, 9},
	{2, 3, 6, 9},
	{2, 5, 8, 9},
	{1, 4, 7, 9},
	{3, 6, 7, 9},
}
local variants = {"Gold", "Diamond", "Shadow", "Neon", "Galaxy", "Rainbow"}
local roundMs = intro + run + strikes * (light + recover) + #accents[1] * (heavy - light) + victory
Timeline.roundDuration = roundMs / 1000

type Beat = {startMs: number, frame: Frame}

local function plan(pool: {string}, seed: number, round: number): {Beat}
	-- A local Park–Miller sequence keeps the choices independent of the
	-- global random stream and any cosmetic draws made by the renderer.
	local state = (seed + round * 7919) % 2147483646 + 1
	local function pick(count: number): number
		state = state * 48271 % 2147483647
		return 1 + state % count
	end

	local left = pick(#pool)
	local right = pick(#pool - 1)
	if right >= left then
		right += 1
	end
	local ids = {pool[left], pool[right]}
	local skins = {"None", "None"}
	if pick(4) ~= 1 then
		skins[pick(2)] = variants[pick(#variants)]
	end

	local pattern = accents[pick(#accents)]
	local attacker = if pick(2) == 1 then -1 else 1
	local hp = {100, 100}
	local beats: {Beat} = {}
	local startMs = 0
	local function add(phase: string, durationMs: number, impactMs: number, ko: boolean)
		local before = hp
		local damage = 0
		if phase == "Strike" then
			local target = if attacker == -1 then 2 else 1
			-- Even three heavies and a light leave HP for the final hit.
			damage = if ko then hp[target] elseif impactMs == heavy then 21 + pick(4) else 13 + pick(5)
			hp = table.clone(before)
			hp[target] -= damage
		end
		local frame: Frame = {
			phase = phase, duration = durationMs / 1000, elapsed = 0,
			index = #beats + 1, round = round, attacker = attacker,
			impact = impactMs / 1000, heavy = impactMs == heavy, ko = ko,
			ids = ids, variants = skins, hp = before, damage = damage,
		}
		table.insert(beats, {startMs = startMs, frame = frame})
		startMs += durationMs
	end

	add("Intro", intro, 0, false)
	add("Run", run, 0, false)
	for i = 1, strikes do
		local impact = if table.find(pattern, i) then heavy else light
		add("Strike", impact + recover, impact, i == strikes)
		if i < strikes then
			attacker = -attacker
		end
	end
	add("Victory", victory, 0, false)
	return beats
end

function Timeline.new(pool: {string}, seed: number)
	assert(#pool >= 2, "ArenaLive requires at least two distinct species")
	local cachedRound: number? = nil
	local beats: {Beat} = {}
	local timeline = {}

	function timeline:sample(now: number): Frame
		local nowMs = math.round(now * 1000000) / 1000
		local round = math.floor(nowMs / roundMs)
		local offset = nowMs - round * roundMs
		if round ~= cachedRound then
			beats = plan(pool, seed, round)
			cachedRound = round
		end
		local i = #beats
		while i > 1 and beats[i].startMs > offset do
			i -= 1
		end
		local frame = table.clone(beats[i].frame)
		frame.elapsed = (offset - beats[i].startMs) / 1000
		if frame.phase == "Strike" and frame.elapsed >= frame.impact then
			frame.hp = beats[i + 1].frame.hp
		end
		return frame
	end

	return timeline
end

return Timeline
