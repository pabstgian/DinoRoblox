--!strict
-- Gemeinsames Licht hinter Belohnungen, Karten und Funden. Der Aufrufer liefert
-- den Takt (sichtbare Menüs bzw. Zeitlupe beim Schlüpfen). Keine eigenen Verbindungen.
local Aura = {}

local center = Vector2.new(0.5, 0.5)
local scale = UDim2.fromScale
local white = Color3.new(1, 1, 1)
local falloff = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.27, 0.07),
	NumberSequenceKeypoint.new(0.48, 0.33),
	NumberSequenceKeypoint.new(0.68, 0.73),
	NumberSequenceKeypoint.new(0.86, 0.95),
	NumberSequenceKeypoint.new(1, 1),
})

export type Options = {
	color: Color3,
	zIndex: number?,
	strength: number?,
	rainbow: boolean?,
	stars: number?,
	-- Bei Varianten gibt die Zieh-Animation die Farben vor.
	tintAt: ((index: number, seconds: number) -> Color3)?,
}

local function layer(parent: GuiObject, name: string, z: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = center
	frame.Position = scale(0.5, 0.5)
	frame.Size = scale(1, 1)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.ZIndex = z
	frame.Parent = parent
	return frame
end

-- Elliptischer Verlauf bis zur vollständigen Transparenz, auch in breiten Kacheln.
function Aura.glow(parent: GuiObject, color: Color3, strength: number, z: number): Frame
	local light = layer(parent, "Glow", z)
	light.BackgroundColor3 = color
	light.BackgroundTransparency = 1 - strength
	local gradient = Instance.new("UIGradient")
	gradient.Type = Enum.GradientType.Elliptical
	gradient.Transparency = falloff
	gradient.Parent = light
	return light
end

-- Freie Flächen links und rechts vom Bild, oberhalb der Mengenangabe.
local points = {
	Vector3.new(0.201, 0.32, 0.19),
	Vector3.new(0.806, 0.64, 0.153),
	Vector3.new(0.77, 0.215, 0.114),
	Vector3.new(0.256, 0.757, 0.091),
	Vector3.new(0.128, 0.567, 0.066),
	Vector3.new(0.878, 0.43, 0.058),
}

-- Vier nach innen gerundete Ecken ergeben einen Stern, unabhängig von der Geräteschrift.
local curve = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.95, 1),
	NumberSequenceKeypoint.new(1, 0),
})
function Aura.glint(parent: GuiObject, point: Vector3, color: Color3, z: number): Frame
	local star = layer(parent, "Glint", z)
	star.Position = scale(point.X, point.Y)
	star.SizeConstraint = Enum.SizeConstraint.RelativeYY
	star.Size = scale(point.Z * 0.86, point.Z)
	local light = color:Lerp(white, 0.86)
	if point.Z < 0.1 then
		star.BackgroundColor3 = light
		star.BackgroundTransparency = 0.08
		star.Rotation = 45
		return star
	end
	for x = 0, 1 do
		for y = 0, 1 do
			local corner = layer(star, "Petal", z)
			corner.AnchorPoint = Vector2.new(x, y)
			corner.Position = scale(0.5, 0.5)
			corner.Size = scale(0.5, 0.5)
			corner.BackgroundColor3 = light
			corner.BackgroundTransparency = 0
			local g = Instance.new("UIGradient")
			g.Type = Enum.GradientType.Elliptical
			g.Offset = Vector2.new(0.5 - x, 0.5 - y)
			g.Scale = 2
			g.Transparency = curve
			g.Parent = corner
		end
	end
	return star
end

function Aura.build(parent: GuiObject, options: Options): (Frame, (number) -> ())
	local z = options.zIndex or 1
	local strength = options.strength or 0.65
	local color = options.color
	local rainbow = options.rainbow
	local holder = layer(parent, "Rays", z) -- Name für das Inventar-Layout beibehalten.
	local outer = Aura.glow(holder, if rainbow then Color3.fromHex("9966FF") else color, strength, z)
	local core = Aura.glow(holder, if rainbow then Color3.fromHex("FF87D7") else color:Lerp(white, 0.5), strength * 0.82, z)
	core.Size = scale(0.72, 0.74)
	local rim: Frame? = nil
	if rainbow or options.tintAt then
		core.Position = scale(0.375, 0.52)
		rim = Aura.glow(holder, Color3.fromHex("5EEBFF"), strength * 0.85, z)
		rim.Size = scale(0.7, 0.76)
		rim.Position = scale(0.632, 0.48)
	end

	local stars: { Frame } = {}
	for i = 1, math.min(options.stars or 2, #points) do
		local point = points[i]
		if point.Z > 0.1 then
			local bloom = Aura.glow(holder, color, 0.4, z)
			bloom.SizeConstraint = Enum.SizeConstraint.RelativeYY
			bloom.Size = scale(point.Z * 1.55, point.Z * 1.55)
			bloom.Position = scale(point.X, point.Y)
		end
		stars[i] = Aura.glint(holder, point, color, z)
	end

	local tint = options.tintAt
	local function update(seconds: number)
		local pulse = math.sin(seconds * 2.15)
		core.BackgroundTransparency = 1 - strength * (0.79 + 0.1 * pulse)
		-- Drei versetzte Farbstützpunkte für die wechselnden Neon-, Galaxy- und Regenbogenfarben.
		if tint and rim then
			outer.BackgroundColor3 = tint(1, seconds)
			core.BackgroundColor3 = tint(6, seconds)
			rim.BackgroundColor3 = tint(11, seconds)
		end
		for i, star in stars do
			local phase = seconds * (2.85 + i * 0.16) + i * 2.4
			local shine = (0.5 + 0.5 * math.sin(phase)) ^ 2
			local size = points[i].Z * (0.65 + 0.39 * shine)
			if points[i].Z < 0.1 then
				star.Size = scale(size * 0.44, size * 0.44)
				star.BackgroundTransparency = 0.46 - 0.42 * shine
			else
				star.Size = scale(size * 0.86, size)
			end
		end
	end
	update(0)
	return holder, update
end

return Aura
