--!strict
-- The render pass owns one small pool. No per-projectile tasks or physics.
local Draw = {}
local UP, RIGHT = Vector3.yAxis, Vector3.xAxis
local TAU = math.pi * 2
local rgb = Color3.fromRGB

function Draw.new(folder: Folder, lite: boolean, frame: CFrame, scale: number)
	local parts: { Part } = {}
	local count, last = 0, 0
	local limit = if lite then 72 else 144
	local draw = {}

	function draw.part(cf: CFrame, size: Vector3, color: Color3, fade: number, shape: Enum.PartType?, solid: any?)
		if fade >= 1 or count >= limit then
			return
		end
		count += 1
		local p = parts[count]
		if not p then
			p = Instance.new("Part")
			p.Name = "RaidSpark"
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			parts[count] = p
		end
		p.Shape = shape or Enum.PartType.Block
		-- 21.12.2026: `solid` darf auch direkt ein Material sein (SantaFx)
		p.Material = if typeof(solid) == "EnumItem" then solid elseif solid then Enum.Material.Slate else Enum.Material.Neon
		p.Size = size * scale
		p.CFrame = frame * (cf.Rotation + cf.Position * scale)
		p.Color = color
		p.Transparency = math.max(0, fade)
		if not p.Parent then
			p.Parent = folder
		end
	end

	function draw.line(a: Vector3, b: Vector3, width: number, color: Color3, fade: number)
		local v = b - a
		local length = v.Magnitude
		if length < 0.02 or width < 0.02 then
			return
		end
		local up = if math.abs(v.Y) > length * 0.99 then RIGHT else UP
		draw.part(CFrame.lookAt((a + b) * 0.5, b, up), Vector3.new(width, width, length + width * 0.25), color, fade)
	end

	function draw.orb(pos: Vector3, diameter: number, color: Color3, fade: number)
		if diameter > 0.04 then
			draw.part(CFrame.new(pos), Vector3.one * diameter, color, fade, Enum.PartType.Ball)
		end
	end

	function draw.ring(base: Vector3, rx: number, rz: number, width: number, color: Color3, fade: number, dashed: boolean?)
		if fade >= 1 or width < 0.05 then
			return
		end
		local n = if lite then 12 else 22
		local prev = base + RIGHT * rx
		for i = 1, n do
			local a = i * TAU / n
			local pos = base + Vector3.new(rx * math.cos(a), 0, rz * math.sin(a))
			if dashed then
				draw.line(prev:Lerp(pos, 0.13), prev:Lerp(pos, 0.87), width, color, fade)
			else
				draw.line(prev, pos, width, color, fade)
			end
			prev = pos
		end
	end

	-- Fan of fragments. Keep a few dark rocks in the spray to read against
	-- the bright core even when the player has bloom turned down.
	function draw.burst(pos: Vector3, t: number, color: Color3, scale: number, duration: number)
		if t < 0 or t >= duration then
			return
		end
		local u = t / duration
		local countRays = if lite then 9 else 16
		local size = scale * (12 + 17 * math.sin(math.pi * math.min(1, u * 2.7)))
		draw.orb(pos, size, rgb(255, 251, 213), u * 3.5)
		draw.orb(pos, size * 1.35, color, 0.58 + u * 0.95)
		for i = 1, countRays do
			local a = i * TAU / countRays
			local dir = Vector3.new(math.cos(a), 0.45 + 0.85 * math.sin(i * 4), math.sin(a))
			local r = (1 - (1 - u) ^ 2) * (21 + i * 7 % 15)
			local at = pos + (dir * r - UP * (u * u * 21)) * scale
			if i % 3 == 0 then
				draw.part(CFrame.new(at) * CFrame.Angles(9 * t, i, t * 8), Vector3.new(2, 3, 2.2) * scale,
					color:Lerp(rgb(50, 39, 40), 0.72), u ^ 4, nil, true)
			else
				draw.line(at, at + dir * (11 * scale * (1 - u)), scale * (1.8 - 1.6 * u), color, u ^ 2)
			end
		end
	end

	function draw.finish()
		for i = count + 1, last do
			parts[i].Transparency = 1
		end
		last, count = count, 0
	end

	return draw
end

return Draw
