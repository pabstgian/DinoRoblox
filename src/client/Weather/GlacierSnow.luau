--!strict
-- Only the sources follow the view. Falling snow and spindrift stay in world space.
local Workspace = game:GetService("Workspace")

local GlacierSnow = {}
local FINE = "rbxasset://textures/ui/VR/circleWhite.png"
local CRYSTAL = "rbxasset://textures/particles/explosion01_implosion_main.dds"
local POWDER = "rbxasset://textures/particles/smoke_main.dds"
local ICE = Color3.fromRGB(185, 221, 255)
local WHITE = Color3.new(1, 1, 1)
local key = NumberSequenceKeypoint.new

local function volume(parent: Folder, name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	part.Parent = parent
	return part
end

local function particles(name: string, texture: string): ParticleEmitter
	local p = Instance.new("ParticleEmitter")
	p.Name = name
	p.Texture = texture
	p.Enabled = false
	p.LockedToPart = false
	p.VelocityInheritance = 0
	p.LightInfluence = 0.08
	p.LightEmission = 0.12
	p.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	p.Color = ColorSequence.new(WHITE, ICE)
	return p
end

local function falling(box: Part, close: boolean, phone: boolean): ParticleEmitter
	local snow = particles(if close then "TumblingIce" else "Snowfall", if close then CRYSTAL else FINE)
	snow.EmissionDirection = Enum.NormalId.Bottom
	snow.Lifetime = if close then NumberRange.new(2, 3) else NumberRange.new(3.2, 4.2)
	snow.Speed = if close then NumberRange.new(2.8, 4.5) else NumberRange.new(4.5, 7)
	snow.SpreadAngle = if close then Vector2.new(38, 38) else Vector2.new(26, 26)
	snow.Drag = 0.2
	snow.Rotation = NumberRange.new(-180, 180)
	snow.RotSpeed = NumberRange.new(-96, 96)
	-- The near texture is a feathered white spot. Only its middle third is opaque enough
	-- to read as a flake, so keep the effective size small even as it crosses the lens.
	local size = (if close then 0.34 else 0.145) * (if phone then 1.26 else 1)
	snow.Size = NumberSequence.new({
		key(0, size, size * 0.3),
		key(1, size, size * 0.3),
	})
	snow.Squash = if close then NumberSequence.new({
		key(0, 0.06, 0.1),
		key(0.32, -0.24, 0.12),
		key(0.6, 0.12, 0.1),
		key(0.86, -0.2, 0.1),
		key(1, 0),
	}) else NumberSequence.new(-0.12)
	snow.Transparency = NumberSequence.new({
		key(0, 1),
		key(0.12, 0.24, 0.13),
		key(0.34, if close then 0.31 else 0.22, 0.14),
		key(0.58, 0.09, 0.09),
		key(0.78, 0.27, 0.16),
		key(1, 1),
	})
	snow.Parent = box
	return snow
end

local function spindrift(strip: Part): (ParticleEmitter, ParticleEmitter)
	local powder = particles("Powder", POWDER)
	powder.Size = NumberSequence.new(1.5, 5.4)
	powder.Squash = NumberSequence.new(-1.35)
	powder.Transparency = NumberSequence.new({ key(0, 1), key(0.22, 0.49), key(0.55, 0.61), key(1, 1) })
	local grains = particles("ScuddingIce", FINE)
	grains.Size = NumberSequence.new(0.11, 0.055)
	grains.Squash = NumberSequence.new(-0.7)
	grains.Transparency = NumberSequence.new({ key(0, 1), key(0.14, 0.16), key(0.65, 0.38), key(1, 1) })
	for _, p in { powder, grains } do
		p.EmissionDirection = Enum.NormalId.Right
		p.Orientation = Enum.ParticleOrientation.VelocityParallel
		p.Speed = NumberRange.new(10, 15)
		p.SpreadAngle = Vector2.new(5, 4)
		p.Acceleration = Vector3.new(0, 0.42, 1.5)
		p.Lifetime = NumberRange.new(0.95, 1.35)
		p.Parent = strip
	end
	return powder, grains
end

function GlacierSnow.new(parent: Folder, phone: boolean)
	local wide = volume(parent, "SnowField", Vector3.new(108, 30, 108))
	local near = volume(parent, "SnowCrystals", Vector3.new(44, 15, 44))
	local strip = volume(parent, "SnowSweep", Vector3.new(3, 0.45, 4))
	local fine = falling(wide, false, phone)
	local crystals = falling(near, true, phone)
	local powder, grains = spindrift(strip)
	local floor = RaycastParams.new()
	floor.IgnoreWater = true
	floor.RespectCanCollide = true
	local rng = Random.new()
	local clock = rng:NextNumber(0, 100)
	local windTimer, sweepTimer = 0, 0.9
	local gust, lead = 0, Vector3.zero
	local previous: Vector3? = nil
	local stopped = false

	-- Verify both ends of the drift so powder doesn't travel over a ledge or on top of a pedestal.
	local function sweep(view: CFrame, focus: Vector3)
		local lane = view.Position + view.LookVector * rng:NextNumber(15, 30) + view.RightVector * rng:NextNumber(-13, 13)
		local origin = Vector3.new(lane.X - 8, focus.Y + 1, lane.Z)
		local down = Vector3.new(0, -13, 0)
		local start = Workspace:Raycast(origin, down, floor)
		if not start or start.Normal.Y < 0.94 or start.Position.Y > focus.Y - 1.4 then return end
		local finish = Workspace:Raycast(origin + Vector3.new(16, 0, 1), down, floor)
		if not finish or finish.Normal.Y < 0.94 or math.abs(finish.Position.Y - start.Position.Y) > 0.8 then return end
		strip.Position = start.Position + Vector3.new(0, 0.39, 0)
		powder:Emit(if phone then 2 else 4)
		grains:Emit(if phone then 4 else 10)
	end

	local function step(_self: any, dt: number, camera: Camera, focus: Vector3)
		if stopped or dt <= 0 then return end
		local view = camera.CFrame
		local eye, look = view.Position, view.LookVector
		clock += dt
		windTimer -= dt
		sweepTimer -= dt
		local last = previous
		previous = focus
		if last then
			local velocity = (focus - last) / dt
			-- Start snow ahead of a moving player. Ignore teleports and vertical avatar motion.
			if vector.magnitude(velocity) > 55 then velocity = Vector3.zero end
			lead += (Vector3.new(velocity.X, 0, velocity.Z) - lead) * math.min(1, dt * 4)
		end
		if windTimer <= 0 then
			windTimer = 0.12
			gust = (0.5 + 0.32 * math.sin(clock * 0.93) + 0.18 * math.sin(clock * 1.64)) ^ 2
			local wind = 1.2 + 3.3 * gust
			local curl = 0.5 + 1.4 * math.sin(clock * 1.27)
			fine.Acceleration = Vector3.new(wind, -0.95 + 0.42 * gust, curl)
			crystals.Acceleration = Vector3.new(1.65 * wind + math.sin(clock * 3), -1.1 + 0.7 * gust, 2.3 * curl)
			local rate = if phone then 0.35 else 1
			if vector.magnitude(eye - focus) > 65 then rate *= 0.48 end
			fine.Rate = (94 + 37 * gust) * rate
			crystals.Rate = (42 + 24 * gust) * rate
		end
		wide.Position = eye + lead * 1.4 + Vector3.new(look.X * 28 - 5, 6.6 + look.Y * 15, look.Z * 28)
		near.Position = eye + lead * 0.8 + Vector3.new(look.X * 11 - 3, 4.1 + look.Y * 8, look.Z * 11)
		if not last then
			fine.Enabled = true
			crystals.Enabled = true
			fine:Emit(math.floor(fine.Rate * 0.6))
			crystals:Emit(math.floor(crystals.Rate * 0.5))
		end
		if sweepTimer <= 0 then
			sweepTimer = (rng:NextNumber(1.6, 2.6) - 0.65 * gust) * (if phone then 1.4 else 1)
			if vector.magnitude(eye - focus) < 48 then sweep(view, focus) end
		end
	end

	local function destroy(_self: any)
		if stopped then return end
		stopped = true
		wide:Destroy()
		near:Destroy()
		strip:Destroy()
	end

	return { step = step, destroy = destroy }
end

return GlacierSnow
