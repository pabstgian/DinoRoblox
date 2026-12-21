--!strict
-- Client-only volcanic discharge. One fixed pool per visit, with no timers,
-- tweens, or render callbacks of its own. The air and thunder outlast the forks.
local Map = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Map") :: ModuleScript) :: any
local VolcanicLightning = {}

local ICE = ColorSequence.new(Color3.fromRGB(220, 235, 255))
local LILAC = ColorSequence.new(Color3.fromRGB(172, 181, 255))
local CORONA = ColorSequence.new(Color3.fromRGB(100, 105, 255))
local SOFT = "rbxasset://textures/particles/explosion01_implosion_main.dds"

local function pin(root: Part): Attachment
	local a = Instance.new("Attachment")
	a.Parent = root
	return a
end

local function segment(root: Part, name: string, a: Attachment, b: Attachment, color: ColorSequence, power: number, emission: number): Beam
	local line = Instance.new("Beam")
	line.Enabled = false
	line.Name = name
	line.Attachment0 = a
	line.Attachment1 = b
	line.Segments = 1
	line.FaceCamera = true
	line.LightInfluence = 0
	line.LightEmission = emission
	line.Brightness = power
	line.Color = color
	line.Parent = root
	return line
end

-- Insert the big bends first, then finer and finer changes of direction.
-- Descending knots keep adjacent segments from crossing through one another.
local function forkPath(rng: Random, knots: {Attachment}, first: number, last: number, side: Vector3, depth: Vector3)
	if last == first + 1 then return end
	local mid = math.floor((first + last) * 0.5)
	local a, b = knots[first].Position, knots[last].Position
	local kink = if rng:NextNumber() < 0.5 then 1 else -1
	local lateral = side * (kink * rng:NextNumber(0.45, 1)) + depth * rng:NextNumber(-0.45, 0.45)
	knots[mid].Position = a + (b - a) * rng:NextNumber(0.34, 0.66) + lateral
	forkPath(rng, knots, first, mid, side * 0.61, depth * 0.55)
	forkPath(rng, knots, mid, last, side * 0.61, depth * 0.55)
end

local function illuminate(lines: {Beam}, opacity: number)
	if opacity <= 0 then
		for _, line in lines do line.Enabled = false end
		return
	end
	local fade = NumberSequence.new(1 - opacity)
	for _, line in lines do
		line.Transparency = fade
		line.Enabled = true
	end
end

function VolcanicLightning.new(parent: Folder, phone: boolean, onStrike: (Vector3) -> ())
	local rng = Random.new()
	local root = Instance.new("Part")
	root.Name = "VolcanicBolt"
	root.Size = Vector3.one
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CastShadow = false
	root.Parent = parent

	local channel: {Beam} = {}
	local edges: {Beam} = {}
	local forks: {Beam} = {}
	local splits: {Beam} = {}
	local glow: {Beam} = {}
	local function stroke(first: Attachment, count: number, branches: {Beam}?): {Attachment}
		local path = { first }
		for i = 1, count do
			local a = path[i]
			local b = pin(root)
			path[i + 1] = b
			if not branches then
				table.insert(channel, segment(root, "Channel", a, b, ICE, 2.7, 0.48))
				table.insert(edges, segment(root, "Corona", a, b, CORONA, 1.4, 0.45))
			else
				local branch = segment(root, "Fork", a, b, LILAC, 2.1, 0.45)
				local width = if branches == splits then 1.05 elseif phone then 1.8 else 1.58
				branch.Width0 = width * (1 - (i - 1) / count) ^ 0.73
				branch.Width1 = width * (1 - i / count) ^ 0.73
				table.insert(branches, branch)
			end
		end
		return path
	end
	local main = stroke(pin(root), if phone then 8 else 20, nil)
	local spurs: {{Attachment}} = {}
	for i = 1, (if phone then 2 else 4) do
		local knot = if phone then i * 2 + 1 else i * 4
		table.insert(spurs, stroke(main[knot], if phone then 4 else 8, forks))
	end
	local twig = if phone then nil else stroke(pin(root), 5, splits)
	local cloud, veil = pin(root), pin(root)
	local function haze(a: Attachment, b: Attachment, width: number, power: number)
		local mist = segment(root, "CloudGlow", a, b, LILAC, power, 1)
		mist.Texture = SOFT
		mist.TextureMode = Enum.TextureMode.Stretch
		mist.TextureLength = 1
		mist.TextureSpeed = 0
		mist.Width0 = width
		mist.Width1 = width
		table.insert(glow, mist)
	end
	-- Centre the broader glow on the channel's source even when it leans.
	haze(cloud, veil, 400, 2.2)
	if not phone then
		for i = 1, #main - 5, 3 do haze(main[i], main[i + 5], 85, 1.45) end
	end

	local side = 1
	local splitIndex = 0
	local function strike(camera: Camera, focus: Vector3)
		-- Sample the bearing once. Intersect the view ray with a ring outside
		-- the whole arena so that no player sees a hit on the playing field.
		local world = workspace:FindFirstChild(Map.folderName)
		local center = Map.getAgeOrigin("Kreide", world ~= nil and world:GetAttribute("Mode") ~= "live") + Vector3.new(0, 0, 120)
		local p = Vector3.new(focus.X - center.X, 0, focus.Z - center.Z)
		local look = camera.CFrame.LookVector
		local angle = math.atan2(look.X, look.Z) + side * math.rad(rng:NextNumber(24, 29))
		side = -side
		local dir = Vector3.new(math.sin(angle), 0, math.cos(angle))
		local across = Vector3.new(-dir.Z, 0, dir.X)
		local along = dir.X * p.X + dir.Z * p.Z
		local radius = rng:NextNumber(440, 495)
		local distance = math.max(220, math.sqrt(math.max(0, radius ^ 2 - p.X ^ 2 - p.Z ^ 2 + along ^ 2)) - along)
		local foot = center + p + dir * distance
		root.Position = foot
		local height = math.clamp(distance * 0.75, 260, 480)
		main[1].Position = Vector3.yAxis * height + across * (height * rng:NextNumber(-0.16, 0.16))
		main[#main].Position = -Vector3.yAxis * 25
		cloud.Position = main[1].Position + Vector3.yAxis * 100
		veil.Position = main[1].Position - Vector3.yAxis * 110
		forkPath(rng, main, 1, #main, across * (height * 0.115), dir * (height * 0.15))

		local width = math.clamp(distance / 210, 1.6, 3.2) * (if phone then 1.25 else 1)
		local prev = 0
		for i, line in channel do
			local w = width * (1 - 0.42 * i / #channel) * rng:NextNumber(0.88, 1.12)
			line.Width0, line.Width1 = prev, w
			edges[i].Width0, edges[i].Width1 = prev * 3.25, w * 3.25
			prev = w
		end
		local sign = if rng:NextNumber() < 0.5 then -1 else 1
		-- One finer, more horizontal fork can break away from an upper spur.
		splitIndex = if twig then rng:NextInteger(0, 3) else 0
		for i, spur in spurs do
			local from = spur[1].Position
			local length = height * rng:NextNumber(0.13, 0.27)
			local drop = math.min(length * rng:NextNumber(0.65, 1.45), math.max(from.Y - 5, 2))
			spur[#spur].Position = from + across * (length * sign) - Vector3.yAxis * drop
			forkPath(rng, spur, 1, #spur, across * (length * 0.25), dir * (length * 0.38))
			if twig and i == splitIndex then
				local joint = spur[4].Position
				twig[1].Position = joint
				twig[#twig].Position = joint + across * (length * sign * 0.66) - Vector3.yAxis * (drop * 0.17)
				forkPath(rng, twig, 1, #twig, across * (length * 0.12), dir * (length * 0.16))
			end
			sign = -sign
		end
		return foot
	end

	local function fade(t: number)
		-- One pulse. The thin leaders die first, followed by the white-hot
		-- channel, then the blue light diffused through the ash.
		local core = math.clamp(1 - (t - 0.09) / 0.36, 0, 1)
		illuminate(channel, core * core)
		illuminate(edges, core * 0.53)
		illuminate(forks, math.clamp(1 - (t - 0.065) / 0.23, 0, 1) * 0.94)
		if splitIndex > 0 then illuminate(splits, math.clamp(1 - t / 0.24, 0, 1)) end
		illuminate(glow, math.max(0, 1 - t / 0.55) ^ 2 * 0.36)
	end

	local live = true
	local delay = 5
	local elapsed = 0
	local self = {}
	function self:step(dt: number, camera: Camera, focus: Vector3)
		if not live then return end
		if delay > 0 then
			delay -= dt
			if delay > 0 then return end
			elapsed = 0
			local target = strike(camera, focus)
			fade(0)
			onStrike(target)
		else
			elapsed += dt
			fade(elapsed)
			if elapsed >= 0.55 then delay = rng:NextNumber(15, 27) end
		end
	end
	function self:cancel()
		if not live then return end
		if delay > 0 then
			delay = math.max(5, delay)
			return
		end
		fade(0.55)
		delay = rng:NextNumber(15, 27)
	end
	function self:destroy()
		live = false
		root:Destroy()
	end
	return self
end

return VolcanicLightning
