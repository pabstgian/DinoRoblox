--!strict
-- Server-owned raid simulation. Clients supply commands, never times, damage or targets.
local Engine = {}

local bosses = {
	CinderKing = {hp = 30, force = 1, light = "Magma Bite", heavy = "Caldera Burst", cycle = 5.0, period = 3},
	Frostveil = {hp = 34, force = 1.08, light = "Frost Claw", heavy = "Glacial Collapse", cycle = 4.8, period = 2},
	Stormhorn = {hp = 38, force = 1.15, light = "Thunder Charge", heavy = "Tempest Nova", cycle = 4.5, period = 2},
}
function Engine.validBoss(id: any): boolean
	return type(id) == "string" and bosses[id] ~= nil
end

-- Respect the equipped order. Only inspect the rest of the inventory for missing slots.
function Engine.roster(profile: any, getStats: (any) -> any): {any}
	local chosen, seen = {}, {}
	local function fighter(uid: string): any
		local d = profile.dinos[uid]
		if not d or seen[uid] or d.tradeId ~= nil then return nil end
		local stats = getStats(d)
		if not stats then return nil end
		seen[uid] = true
		return {
			uid = uid, id = d.dinoId, level = d.level or 1, variant = d.variant or "None",
			hp = stats.hp, attack = stats.attack, defense = stats.defense,
			score = stats.attack * 2 + stats.hp + stats.defense,
		}
	end
	for _, uid in profile.team or {} do
		local f = fighter(uid)
		if f then table.insert(chosen, f) end
		if #chosen == 3 then return chosen end
	end
	local best = {}
	for uid in profile.dinos do
		local f = fighter(uid)
		if f then
			local i = 1
			while best[i] and (best[i].score > f.score or (best[i].score == f.score and best[i].uid < uid)) do
				i += 1
			end
			if i <= 3 then
				table.insert(best, i, f)
				best[4] = nil
			end
		end
	end
	for _, f in best do
		if #chosen == 3 then break end
		table.insert(chosen, f)
	end
	return chosen
end

local function schedule(raid: any, at: number)
	local state, boss = raid.state, raid.boss
	raid.turn += 1
	raid.warned = false
	state.hitAt = at
	state.heavy = raid.turn % boss.period == 0 or (state.bossHp <= state.bossMax * .3 and raid.turn % 3 == 0)
	state.attackName = if state.heavy then boss.heavy else boss.light
end

function Engine.new(id: string, party: {any}, now: number): any
	assert(Engine.validBoss(id) and #party >= 2 and #party <= 4, "Invalid raid party")
	local starts = now + 3
	local state: any = {
		bossId = id, startedAt = starts, endsAt = starts + 105, players = {},
	}
	local raid: any = {
		state = state, boss = bosses[id], turn = 0, actors = {}, size = #party,
		force = bosses[id].force * (1 + .085 * (#party - 2)),
	}
	local power = 0
	for _, entry in party do
		assert(not raid.actors[entry.userId] and #entry.team >= 1 and #entry.team <= 3, "Invalid raid roster")
		local p = {
			userId = entry.userId, name = entry.name, team = {}, active = 1,
			attackAt = starts, specialAt = starts, guardAt = starts, guardUntil = 0, damage = 0,
		}
		local actor: any = {p = p, moves = {}, uids = {}}
		local best = 0
		for _, d in entry.team do
			-- Compress the large stat gaps across ages so even a new teammate
			-- can contribute. Actual inventory stats still determine the hits.
			local attack = math.round(40 + 19 * math.log(1 + d.attack))
			local hp = math.round(500 + 95 * math.log(1 + d.hp))
			local armor = 1 + math.min(.55, .04 * math.log(1 + d.defense))
			table.insert(p.team, {id = d.id, variant = d.variant, level = d.level, hp = hp, maxHp = hp})
			table.insert(actor.moves, {attack = attack, armor = armor})
			table.insert(actor.uids, d.uid)
			best = math.max(best, attack)
		end
		power += 35 + .7 * best
		table.insert(state.players, p)
		raid.actors[p.userId] = actor
	end
	state.bossMax = math.round(power * raid.boss.hp * (1 + .07 * (#party - 2)))
	state.bossHp = state.bossMax
	schedule(raid, starts + 5)
	return raid
end

function Engine.drop(raid: any, userId: number)
	local actor = raid.actors[userId]
	if not actor then return end
	raid.actors[userId] = nil
	table.remove(raid.state.players, table.find(raid.state.players, actor.p))
end

function Engine.input(raid: any, userId: number, kind: string, arg: any, now: number): any
	local s, actor = raid.state, raid.actors[userId]
	if not actor or #s.players < 2 or now < s.startedAt or now >= s.endsAt or s.bossHp <= 0 then return nil end
	local p = actor.p
	if p.team[p.active].hp <= 0 then return nil end
	local cue = {userId = userId, kind = kind, at = now, damage = 0, heavy = false}
	if kind == "Guard" then
		if now < p.guardAt or now >= s.hitAt then return nil end
		p.guardUntil, p.guardAt = now + 1.45, now + 3.2
	elseif kind == "Switch" then
		if type(arg) ~= "number" or arg % 1 ~= 0 or arg < 1 or arg > #p.team or arg == p.active then return nil end
		if now < p.attackAt or p.team[arg].hp <= 0 then return nil end
		p.active, p.attackAt = arg, now + .65
	elseif kind == "Attack" or kind == "Special" then
		local special = kind == "Special"
		if actor.pending or now < p.attackAt or (special and now < p.specialAt) then return nil end
		cue.heavy = special
		cue.at = now + (if special then .92 else .5)
		cue.damage = math.round(actor.moves[p.active].attack * (if special then 2.7 else 1))
		actor.pending = cue
		p.attackAt = now + 1.25
		if special then p.specialAt = now + 6 end
	else
		return nil
	end
	return cue
end

local function bossHit(raid: any)
	local s = raid.state
	for _, p in s.players do
		local d = p.team[p.active]
		if d.hp <= 0 then continue end
		local actor = raid.actors[p.userId]
		local guard = if p.guardUntil >= s.hitAt then .16 else 1
		local damage = (if s.heavy then 465 else 245) * raid.force / actor.moves[p.active].armor
		d.hp = math.max(0, d.hp - math.round(damage * guard))
		if d.hp == 0 then
			actor.pending = nil
			for index, other in p.team do
				if other.hp > 0 then
					p.active = index
					break
				end
			end
		end
	end
	schedule(raid, s.hitAt + raid.boss.cycle)
end

-- Resolve simultaneous hits in time order even after a slow frame.
function Engine.step(raid: any, now: number): (boolean, any?, string?)
	local state = raid.state
	if #state.players < 2 then return false, nil, "Two players are required to continue." end
	local changed = false
	local untilTime = math.min(now, state.endsAt)
	while true do
		local nextAt, actor = state.hitAt, nil :: any
		for _, p in state.players do
			local a = raid.actors[p.userId]
			if a.pending and a.pending.at <= nextAt then
				nextAt, actor = a.pending.at, a
			end
		end
		if nextAt > untilTime then break end
		changed = true
		if actor then
			local amount = math.min(state.bossHp, actor.pending.damage)
			actor.p.damage += amount
			state.bossHp -= amount
			actor.pending = nil
			if state.bossHp == 0 then return true, nil, "Victory" end
		else
			bossHit(raid)
		end
	end
	local alive = false
	for _, p in state.players do
		if p.team[p.active].hp > 0 then alive = true end
	end
	if not alive then return true, nil, "All dinosaurs were knocked out." end
	if now >= state.endsAt then return true, nil, "Time ran out." end
	if not raid.warned and now >= state.hitAt - 1.5 then
		raid.warned = true
		return changed, {kind = "Boss", userId = 0, at = state.hitAt, heavy = state.heavy, damage = 0}, nil
	end
	return changed, nil, nil
end

return Engine
