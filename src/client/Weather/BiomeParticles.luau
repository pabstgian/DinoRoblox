--!strict
-- Ground and airborne layers share a breeze. Only the source volumes move with
-- the player. Released grains, leaves and embers stay in world space.
local BiomeParticles = {}
local GLOW = "rbxasset://textures/particles/explosion01_implosion_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FLAKE = "rbxasset://textures/particles/SquareParticle.png"
local rgb = Color3.fromRGB
local range = NumberRange.new
local key = NumberSequenceKeypoint.new
local vec = Vector3.new

local function part(parent: Folder, name: string, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	p.Parent = parent
	return p
end

local function grain(size: number, spread: number): NumberSequence
	return NumberSequence.new({key(0, size, spread), key(1, size, spread)})
end

-- Two triangular halves meet along the inclined edge of each wedge.
-- Folding them around this edge gives the leaves a bright and a shaded face.
local slope = math.rad(17)
local left = CFrame.Angles(0, 0, 1.86) * CFrame.Angles(slope, 0, 0)
local right = CFrame.Angles(0, 0, -1.86) * CFrame.Angles(slope, 0, 0)
local function makeLeaf(folder: Folder, rng: Random, index: number)
	local length = rng:NextNumber(0.72, 1.17)
	local size = vec(0.035, math.sin(slope) * length, math.cos(slope) * length)
	local green = rgb(115, 194, 39):Lerp(rgb(222, 235, 66), rng:NextNumber())
	local a = part(folder, "Leaf", size)
	a.Shape = Enum.PartType.Wedge
	a.Color = green
	a.Material = Enum.Material.SmoothPlastic
	local b = a:Clone()
	b.Color = green:Lerp(rgb(31, 126, 45), 0.57)
	b.Parent = folder
	return {a = a, b = b, age = -(index - 1) * 0.47, life = 0, start = Vector3.zero, seed = rng:NextNumber(0, 6.28)}
end

type Leaf = { a: Part, b: Part, age: number, life: number, start: Vector3, seed: number }

local function flutter(leaf: Leaf, dt: number, rng: Random, view: CFrame, floor: number)
	leaf.age += dt
	if leaf.age < 0 then return end
	if leaf.age >= leaf.life then
		leaf.life = rng:NextNumber(4.6, 7.2)
		leaf.age = 0
		local pos = view:PointToWorldSpace(vec(rng:NextNumber(-16, 11), 0, -rng:NextNumber(14, 38)))
		leaf.start = vec(pos.X, floor + rng:NextNumber(9, 16), pos.Z)
	end
	local t = leaf.age
	local u = t / leaf.life
	local spin = leaf.seed + t * 2.6
	local drift = vec(2.6 * t + math.sin(spin) * 1.4, -11.5 * u + 0.5 * math.sin(spin * 1.7), 2 * math.cos(spin * 0.68))
	local pos = leaf.start + drift
	local visibility = math.clamp(math.min(u * 6, (1 - u) * 5, (pos - view.Position).Magnitude / 4 - 1, pos.Y - floor), 0, 1)
	local frame = CFrame.new(pos) * CFrame.Angles(0.8 * math.sin(spin), spin * 0.7, spin)
	leaf.a.CFrame = frame * left
	leaf.b.CFrame = frame * right
	leaf.a.Transparency = 1 - visibility
	leaf.b.Transparency = 1 - visibility
end

function BiomeParticles.new(parent: Folder, phone: boolean, age: string)
	local group = Instance.new("Folder")
	group.Name = age .. "Breeze"
	local air = part(group, "Air", vec(55, 17, 55))
	local low = part(group, "Ground", vec(52, 1.6, 52))
	local rng = Random.new()
	local leaves: {Leaf} = {}
	local layers: {{emitter: ParticleEmitter, rate: number, force: Vector3, drift: number}} = {}

	local function layer(box: Part, name: string, texture: string, rate: number, life: NumberRange,
		size: NumberSequence, transparency: number, color: ColorSequence, glow: number,
		direction: Enum.NormalId, speed: NumberRange, spread: number, force: Vector3, drift: number): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Name = name
		e.Texture = texture
		e.Rate = rate * (if phone then 0.35 else 1)
		e.Lifetime = life
		e.Size = size
		e.Transparency = NumberSequence.new({
			key(0, 1), key(0.17, transparency), key(0.68, transparency), key(1, 1),
		})
		e.Color = color
		e.LightInfluence = if glow > 0.5 then 0 else 0.3
		e.LightEmission = glow
		e.EmissionDirection = direction
		e.Speed = speed
		e.SpreadAngle = Vector2.new(spread, spread)
		e.Rotation = range(0, 360)
		e.RotSpeed = range(-60, 60)
		e.Drag = 0.29
		e.Acceleration = force
		e.LockedToPart = false
		e.VelocityInheritance = 0
		e.Parent = box
		table.insert(layers, {emitter = e, rate = e.Rate, force = force, drift = drift})
		return e
	end

	local east, up, down = Enum.NormalId.Right, Enum.NormalId.Top, Enum.NormalId.Bottom
	if age == "Trias" then
		local sand = ColorSequence.new(rgb(255, 235, 152), rgb(250, 161, 65))
		layer(air, "SunDust", GLOW, 27, range(2.8, 5.2), grain(0.34, 0.16), 0.19, sand, 0.67,
			east, range(2, 4), 32, vec(0.55, -0.28, 0.35), 1.6)
		local grit = layer(low, "SandGrains", FLAKE, 18, range(1.1, 2.5), grain(0.114, 0.045), 0.27,
			sand, 0.18, east, range(5, 10), 11, vec(1.6, -0.4, 0.6), 2.3)
		grit.Squash = NumberSequence.new(-0.64)
		grit.Orientation = Enum.ParticleOrientation.VelocityParallel
		grit.Rotation = range(-5, 5)
		grit.RotSpeed = range(0)
		local veil = layer(low, "BlowingSand", SMOKE, 5, range(2.2, 3.6), NumberSequence.new(3.3, 6.9), 0.56,
			ColorSequence.new(rgb(255, 197, 113), rgb(237, 140, 72)), 0.12,
			east, range(6, 9), 4, vec(0.8, 0.08, 0.42), 1.8)
		veil.Squash = NumberSequence.new(-1.4)
		veil.Rotation = range(-6, 6)
		veil.RotSpeed = range(-3, 3)
	elseif age == "Jura" then
		local gold = layer(air, "Pollen", GLOW, 22, range(3.1, 5.6), grain(0.36, 0.16), 0.08,
			ColorSequence.new(rgb(255, 235, 95), rgb(244, 255, 181)), 0.74,
			east, range(0.6, 2), 80, vec(0.43, -0.18, 0.16), 0.84)
		gold.Brightness = 1.45
		layer(low, "RisingSeeds", GLOW, 8, range(2.8, 4.7), grain(0.49, 0.22), 0.14,
			ColorSequence.new(rgb(170, 244, 83), rgb(255, 250, 169)), 0.59,
			up, range(1.1, 2.2), 28, vec(0.68, 0.18, 0.11), 1.12)
		for i = 1, if phone then 2 else 6 do
			table.insert(leaves, makeLeaf(group, rng, i))
		end
	elseif age == "Kreide" then
		local ash = layer(air, "FallingAsh", FLAKE, 18, range(3, 5), grain(0.176, 0.084), 0.25,
			ColorSequence.new(rgb(46, 35, 45), rgb(143, 107, 99)), 0,
			down, range(1.3, 2.8), 26, vec(1.1, -0.64, 0.27), 1.82)
		ash.Squash = NumberSequence.new({key(0, -0.8), key(0.38, 0.26), key(0.66, -0.67), key(1, 0.48)})
		ash.RotSpeed = range(-152, 152)
		local fire = ColorSequence.new({
			ColorSequenceKeypoint.new(0, rgb(255, 224, 97)),
			ColorSequenceKeypoint.new(0.44, rgb(255, 103, 22)),
			ColorSequenceKeypoint.new(1, rgb(206, 29, 9)),
		})
		local cinders = layer(low, "HotCinders", GLOW, 15, range(2, 4.8), grain(0.47, 0.24), 0.04,
			fire, 0.89, up, range(2.1, 4.7), 32, vec(0.58, 0.78, 0.12), 2.2)
		cinders.Brightness = 2.85
		local sparks = layer(air, "EmberStreaks", GLOW, 9, range(1.5, 3.1), NumberSequence.new(0.33, 0.09),
			0.08, fire, 0.93, up, range(3.4, 6.8), 30, vec(1, 0.8, 0.25), 2.8)
		sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
		sparks.Squash = NumberSequence.new(-1.22)
		sparks.Rotation = range(0)
		sparks.RotSpeed = range(0)
		sparks.Brightness = 3.2
	end

	local elapsed, pulse = rng:NextNumber(0, 82), 0
	local previous: Vector3? = nil
	local lead = Vector3.zero
	local stopped = false
	local function step(_self: any, dt: number, camera: Camera, focus: Vector3)
		if stopped or dt <= 0 then return end
		local view = camera.CFrame
		-- Lead a moving player slightly so the grains have time to fade in.
		local last = previous
		previous = focus
		if last then
			local v = (focus - last) * (1 / dt)
			if v.Magnitude > 55 then v = Vector3.zero end
			lead += (vec(v.X, 0, v.Z) * 0.65 - lead) * math.min(dt * 5, 1)
		end
		local center = view.Position + view.LookVector * 32 + lead
		local floor = focus.Y - 3
		air.Position = vec(center.X - 5, floor + (if age == "Kreide" then 12 else 9.5), center.Z)
		low.Position = vec(center.X - (if age == "Trias" then 10 else 3), floor + 1.25, center.Z)
		if not last then group.Parent = parent end
		elapsed += dt
		pulse -= dt
		if pulse <= 0 then
			pulse = 0.16
			local surge = 0.68 * math.sin(elapsed * 1.23) + 0.32 * math.sin(elapsed * 2.87)
			local wind = vec(surge, math.cos(elapsed * 1.64) * 0.21, math.sin(elapsed * 0.93) * 0.89)
			for _, l in layers do
				l.emitter.Acceleration = l.force + wind * l.drift
				l.emitter.Rate = l.rate * (1 + surge * 0.34)
			end
		end
		for _, leaf in leaves do
			flutter(leaf, dt, rng, view, floor)
		end
	end
	local function destroy(_self: any)
		if stopped then return end
		stopped = true
		group:Destroy()
	end
	return {step = step, destroy = destroy}
end

return BiomeParticles
