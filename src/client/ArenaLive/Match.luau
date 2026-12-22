--!strict
-- Read the same local presentation as BattleUI, including its delayed contact
-- markers. No remote listeners, input, simulation, or changes to combat state.
local Workspace = game:GetService("Workspace")
local Boss = require(script.Parent.Parent.Raids.Boss)
local Match = {}

export type Sample = {
	arena: Instance, center: Vector3, seed: number,
	homeColor: Color3, awayColor: Color3, homeId: number, awayId: number,
	focus: Vector3, intensity: number, reaction: number, side: number, boss: boolean,
	cinematic: boolean, impactAt: number, impactPoint: Vector3, knockout: boolean,
	actors: {Model}, homeCount: number, hp: {number}, titles: {string},
	--- je Seite { Leben, volles Leben } und der vorderste Dino auf dem Feld (TerminalTv)
	health: {{number}}, leads: {[number]: Model},
}

local controller: any
local current: any
local lastContact = -math.huge
local seenKO: {[Model]: boolean} = {}
local beat, strength, cheerSide = -math.huge, 0, 0
local focalPoint = Vector3.zero
local knockout = false

local function selectView(): (any, any)
	-- PrivateArena is a cached backdrop that outlives its fight. Only the
	-- transient actor folders indicate there could be a match on screen.
	if not Workspace:FindFirstChild("BattleArena") and not Workspace:FindFirstChild("SpectateArena") then
		return nil, nil
	end
	if not controller then
		controller = require(script.Parent.Parent.Controllers.BattleUIController)
	end
	local own, spectated, colors = controller.crowdViews()
	if own and not own.arena.destroyed then
		return own, colors
	end
	local camera = Workspace.CurrentCamera
	local nearest, best = nil :: any, 600
	if camera then
		for _, view in spectated do
			local dist = (view.arena.origin - camera.CFrame.Position).Magnitude
			if not view.arena.destroyed and dist < best then
				nearest, best = view, dist
			end
		end
	end
	return nearest, colors
end

local function stageAt(origin: Vector3): Instance?
	-- A private clone shifts Parts but retains the original ArenaOrigin
	-- attribute. Inspect physical markers instead. Sky clones lack markers
	-- but have the same rear scoreboard within the arena footprint.
	local private = Workspace:FindFirstChild("PrivateArena")
	local clone = private and private:FindFirstChild("Arena")
	if clone then
		local marker = clone:FindFirstChild("Marker")
		local board = clone:FindFirstChild("Board")
		local point = (marker and marker:FindFirstChild("ArenaCenter")) or (board and board:FindFirstChild("ArenaScreen", true))
		if point and point:IsA("BasePart") and (point.Position - origin).Magnitude < 300 then
			return clone
		end
	end
	local map = Workspace:FindFirstChild("MapNeu")
	if map then
		for _, age in map:GetChildren() do
			local arena = age:FindFirstChild("Arena")
			local center = arena and arena:GetAttribute("ArenaOrigin")
			if typeof(center) == "Vector3" and (center - origin).Magnitude < 10 then
				return arena
			end
		end
	end
	return nil
end

local function readImpact(arena: any, now: number)
	-- Arena.contact runs on the animation marker. Spectator cameras leave
	-- kick populated, so consume each timestamp only once.
	local kick = arena.kick
	if kick and kick.at > lastContact then
		lastContact = kick.at
		if os.clock() - kick.at < 0.5 then
			beat = now - math.max(0, os.clock() - kick.at)
			knockout = false
			strength = math.clamp(0.25 + 0.18 * kick.power, 0, 1)
			cheerSide = -kick.sign
			focalPoint = arena.origin
			local latest = -math.huge
			for _, actor in arena.actors do
				local side = if actor.side == arena.yourSide then -1 else 1
				if side == kick.sign and actor.flashUntil > latest then
					latest = actor.flashUntil
					focalPoint = actor.root.Position + Vector3.new(-side * actor.size.Z * 0.28, actor.size.Y * 0.48, 0)
				end
			end
		end
	end
	for _, actor in arena.dyingActors do
		if not seenKO[actor.model] then
			seenKO[actor.model] = true
			beat, strength, knockout = now, 1, true
			cheerSide = if actor.side == arena.yourSide then 1 else -1
			focalPoint = actor.root.Position + Vector3.yAxis * actor.size.Y * 0.35
		end
	end
end

function Match.sample(now: number): Sample?
	local view, colors = selectView()
	if current ~= view then
		current = view
		knockout = false
		table.clear(seenKO)
		lastContact, beat, strength, cheerSide = -math.huge, -math.huge, 0, 0
	end
	if not view then return nil end
	local arena, state = view.arena, view.state
	local stage = stageAt(arena.origin)
	if not stage then return nil end

	local actors: {Model} = {}
	local ids, titles, hp = {0, 0}, {"", ""}, {0, 0}
	local amounts: {{number}}, leads: {[number]: Model} = {{0, 1}, {0, 1}}, {}
	local raid = state.mode == "BossRaid"
	local boss = raid or (state.trainer ~= nil and state.trainer.kind == "Boss")
	local cinematic = view.godlyScene ~= nil or arena.godlyScene ~= nil
	local awayColor = colors.enemy
	local bossName: string? = nil
	local total, homeCount = Vector3.zero, 0
	for i = 1, 2 do
		-- Arena:_slotCFrame places the local player's side on negative X.
		local team = if i == 1 then arena.yourSide else 3 - arena.yourSide
		local health, capacity = 0, 0
		for _, unit in state.order do
			if unit.side ~= team then continue end
			if titles[i] == "" or unit.isYou or unit.ref == state.you then
				titles[i] = unit.name or ""
				ids[i] = unit.userId or 0
			end
			local actor = arena.actors[unit.ref]
			local dino = unit.dinos[if actor then actor.dinoIndex else unit.active]
			if dino and type(dino.boss) == "table" then
				boss = true
				local id = dino.boss.id
				bossName = dino.boss.displayName
				if raid and (id == "CinderKing" or id == "Frostveil" or id == "Stormhorn") then
					local design = Boss.info(id)
					awayColor, bossName = design.color, design.name
				end
			end
			-- The raid bar represents the entire party, including reserves. Its
			-- denominator must stay fixed when a member falls or switches dinos.
			if raid then
				for _, member in unit.dinos do
					health += math.max(0, member.hp or 0)
					capacity += member.maxHp or 0
				end
			end
			if actor and actor.model.Parent then
				table.insert(actors, actor.model)
				if leads[i] == nil or unit.isYou or unit.ref == state.you then
					leads[i] = actor.model
				end
				total += actor.root.Position + Vector3.yAxis * actor.size.Y * 0.5
				if dino and not raid then
					health += math.max(0, dino.hp or 0)
					capacity += dino.maxHp or 0
				end
			end
		end
		-- Retain the original rig through its final fall and remove it only
		-- when the battle camera does. Do not count its health twice.
		for _, actor in arena.dyingActors do
			if actor.side == team and actor.model.Parent and not table.find(actors, actor.model) then
				table.insert(actors, actor.model)
				total += actor.root.Position + Vector3.yAxis * actor.size.Y * 0.5
			end
		end
		hp[i] = math.clamp(100 * health / math.max(1, capacity), 0, 100)
		amounts[i] = {health, capacity}
		if i == 1 then homeCount = #actors end
	end

	if raid then
		titles[1], titles[2] = "RAID PARTY", bossName or titles[2]
		ids[2] = 0 -- The boss supporters carry the claw crest.
	end
	readImpact(arena, now)
	local reaction = strength * math.clamp(1 - (now - beat) / (0.54 + 0.6 * strength), 0, 1)
	local focus = if #actors > 0 then total / #actors else arena.origin
	local intensity = (if boss then 0.55 else 0.29) + (if state.enrage then 0.2 else 0)
	intensity += 0.23 * (1 - math.min(hp[1], hp[2]) / 100) + 0.45 * reaction
	return {
		arena = stage, center = arena.origin, seed = view.battleId,
		homeColor = colors.ally, awayColor = awayColor, homeId = ids[1], awayId = ids[2],
		focus = focus:Lerp(focalPoint, reaction), intensity = math.min(1, intensity),
		cinematic = cinematic, impactAt = beat, impactPoint = focalPoint, knockout = knockout,
		reaction = if cinematic then 0 else reaction, side = if reaction > 0 then cheerSide else 0, boss = boss,
		actors = actors, homeCount = homeCount, hp = hp, titles = titles,
		health = amounts, leads = leads,
	}
end

return Match
