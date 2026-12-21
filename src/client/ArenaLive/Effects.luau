--!strict
-- The same sampled geometry works in Workspace and in a ViewportFrame.
-- No simulation, random draws or tweens, so seeking straight to a hit is safe.
local Effects = {}
Effects.__index = Effects

local UP = Vector3.yAxis
local WHITE = Color3.fromRGB(255, 251, 211)
local GOLD = Color3.fromRGB(255, 175, 43)
local FIRE = Color3.fromRGB(250, 79, 20)
local STONE = Color3.fromRGB(128, 72, 46)
local TAU = math.pi * 2

local function part(folder: Folder, name: string, shape: Enum.PartType): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Transparency = 1
	p.Parent = folder
	return p
end

local function group(folder: Folder, name: string, shape: Enum.PartType, count: number): { Part }
	local parts = {}
	for i = 1, count do
		parts[i] = part(folder, name, shape)
	end
	return parts
end

function Effects.new(parent: Instance, isWorld: boolean, lite: boolean)
	local folder = Instance.new("Folder")
	folder.Name = "ArenaImpacts"
	local core = part(folder, "Ignition", Enum.PartType.Ball)
	local light: PointLight? = nil
	if isWorld and not lite then
		light = Instance.new("PointLight")
		light.Enabled = false
		light.Parent = core
	end
	local debris = group(folder, "Grit", Enum.PartType.Block, if lite then 4 else 8)
	for _, p in debris do
		p.Material = Enum.Material.Slate
	end
	local self = setmetatable({
		folder = folder,
		core = core,
		light = light,
		debris = debris,
		fire = group(folder, "Burst", Enum.PartType.Ball, if lite then 3 else 6),
		streaks = group(folder, "Spark", Enum.PartType.Wedge, if lite then 7 else 12),
		ring = group(folder, "Shockwave", Enum.PartType.Block, if lite then 10 else 18),
		active = false,
		charging = false,
		angle = 0,
		lift = 1,
	}, Effects)
	folder.Parent = parent
	return self
end

type Effect = typeof(Effects.new(Instance.new("Folder"), true, false))

local function draw(p: Part, cf: CFrame, size: Vector3, color: Color3, fade: number)
	if fade >= 1 then
		if p.Transparency ~= 1 then
			p.Transparency = 1
		end
		return
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Transparency = fade
end

local function hide(parts: { Part })
	for _, p in parts do
		p.Transparency = 1
	end
end

local function clear(self: Effect)
	if not self.active then
		return
	end
	self.active = false
	self.charging = false
	self.core.Transparency = 1
	if self.light then
		self.light.Enabled = false
	end
	hide(self.fire)
	hide(self.streaks)
	hide(self.debris)
	hide(self.ring)
end

-- Streaks converge on the striking side, then fan out through the contact
-- plane. A slight depth bias makes them visible from the stands at either end.
local function sparks(self: Effect, t: number, origin: Vector3, forward: Vector3, scale: number, accent: Color3, strong: boolean)
	local side = forward:Cross(UP)
	for i, p in self.streaks do
		local angle = i * TAU / #self.streaks + self.angle
		local ray = (forward * math.cos(angle) + UP * (self.lift * math.sin(angle)) + side * (0.5 * math.sin(i * 7)) + forward * 0.26).Unit
		local speed = 0.78 + (i * 7 % 11) * 0.04
		if t < 0 then
			local u = -t / 0.55
			local pos = origin + ray * ((3 + 20 * u * speed) * scale)
			local width = 0.58 * scale
			draw(p, CFrame.lookAt(pos, pos - ray), Vector3.new(width, width * 1.8, 6 * scale), accent, 0.18 + u ^ 2)
		else
			local u = math.min(1, t / (speed * (if strong then 0.48 else 0.32)))
			local distance = 5 + (1 - (1 - u) ^ 3) * 30 * speed
			local pos = origin + (ray * distance - UP * (7 * u ^ 2)) * scale
			local width = (1.4 - 1.2 * u) * scale
			local color = if i % 3 == 0 then accent else WHITE:Lerp(GOLD, u)
			draw(p, CFrame.lookAt(pos, pos + ray), Vector3.new(width, width * 2, (15 - 14 * u) * scale), color, u ^ 2)
		end
	end
end

local function shockwave(self: Effect, t: number, base: Vector3, scale: number, color: Color3, strong: boolean)
	local u = math.min(1, t / (if strong then 0.57 else 0.34))
	local radius = (5 + 51 * (1 - (1 - u) ^ 2)) * scale
	local chord = 2 * radius * math.tan(math.pi / #self.ring)
	local size = Vector3.new(chord, (1.4 - u) * scale, (3.4 - 3 * u) * scale)
	for i, p in self.ring do
		local cf = CFrame.new(base + UP * (0.8 + scale)) * CFrame.Angles(0, i * TAU / #self.ring, 0)
		draw(p, cf * CFrame.new(0, 0, radius), size, color, 0.16 + 0.84 * u ^ 1.6)
	end
	for i, p in self.debris do
		local angle = i * TAU / #self.debris + self.angle
		local life = (0.63 + (i * 5 % 9) * 0.05) * (if strong then 1 else 0.68)
		local age = math.min(1, t / life)
		local lift = 76 * life ^ 2 * age * (1 - age)
		local r = 6 + (22 + i * 2) * age
		local pos = base + Vector3.new(math.cos(angle) * r, lift + 1.2, math.sin(angle) * r) * scale
		local cf = CFrame.new(pos) * CFrame.Angles(angle + 9 * t, angle, -6 * t)
		local sizeFactor = 1.4 + i % 3 * 0.58
		draw(p, cf, Vector3.new(1, 0.66, 0.9) * (scale * sizeFactor), STONE:Lerp(GOLD, 0.17 * (i % 3)), age ^ 5)
	end
end

function Effects.step(self: Effect, t: number, contact: Vector3, floorY: number, direction: Vector3, scale: number, heavy: boolean, ko: boolean, color: Color3, index: number?)
	local strong = heavy or ko
	if t < (if strong then -0.55 else 0) or t >= (if strong then 1.1 else 0.72) then
		clear(self)
		return
	end
	local s = scale * (if ko then 1.27 elseif heavy then 1 else 0.64)
	-- Vary the blast from a horizontal spray to a tall plume. Both views
	-- sample the same strike index, with no per-hit emitter allocation.
	local beat = index or 0
	self.angle = 0.19 + beat * 2.4
	self.lift = if ko then 1.5 else 0.75 + (beat % 3) * 0.31
	local accent = color:Lerp(WHITE, 0.23)
	local origin = contact
	if t < 0 then
		if not self.charging then
			clear(self)
		end
		self.charging = true
		local u = 1 + t / 0.55
		origin -= direction * ((20 - 14 * u ^ 4) * s)
		draw(self.core, CFrame.new(origin), Vector3.one * ((2 + u * 7) * s), accent, 1 - u)
	else
		self.charging = false
		local u = math.min(1, t / (if strong then 0.29 else 0.19))
		local diameter = (10 + 15 * math.sin(math.pi * u)) * s
		draw(self.core, CFrame.new(origin), Vector3.one * diameter, WHITE:Lerp(GOLD, u), u ^ 1.6)
		local side = direction:Cross(UP)
		for i, p in self.fire do
			local a = TAU * i / #self.fire + self.angle
			local age = math.min(1, t / (if strong then 0.43 else 0.24))
			local axis = direction * math.cos(a) + UP * (self.lift * math.sin(a)) + side * (0.5 * math.cos(5 * i))
			local pos = origin + (axis * (4 + age * 11) + UP * (8 * age ^ 2)) * s
			local size = s * (4 + 10 * math.sin(math.pi * age)) * (if i % 2 == 0 then 1 else 0.76)
			local hot = if i % 3 == 1 then accent else GOLD:Lerp(FIRE, age)
			draw(p, CFrame.new(pos), Vector3.one * size, hot, 0.12 + 0.88 * age ^ 2)
		end
		shockwave(self, t, Vector3.new(contact.X, floorY, contact.Z), s, GOLD:Lerp(accent, 0.5), strong)
	end
	self.active = true
	sparks(self, t, origin, direction, s, accent, strong)
	local light = self.light
	if light then
		light.Enabled = t < 0.28
		light.Range = math.min(60, s * 49)
		light.Color = if t < 0 then accent else GOLD
		light.Brightness = if t < 0 then 1 + t / 0.55 else 3.5 * math.max(0, 1 - t / 0.28) ^ 2
	end
end

function Effects.destroy(self: Effect)
	self.folder:Destroy()
end

return Effects
