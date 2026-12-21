--!nonstrict
--[[
	RideVeil – macht die Flug-Grenze sichtbar: ein sanfter Polarlicht-Vorhang mit Schneewirbel an der nächsten Stelle der
	Grenze, je näher, desto deutlicher (nur eigener Client). Werte: Config/RideBounds.veil.

	    local veil = RideVeil.new(parent, phone)
	    veil:update(area, pos, dt)      je Bild; area = RideBounds.areaAt(...) oder nil
	    veil:destroy()
]]

local Config = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("RideBounds"))
local Bounds = require(script.Parent:WaitForChild("RideBounds"))

local RideVeil = {}
RideVeil.__index = RideVeil

local hex = Color3.fromHex
--- unten Grün, in der Mitte Türkis, oben Violett
local COLOR = ColorSequence.new({
	ColorSequenceKeypoint.new(0, hex("#19E68C")), ColorSequenceKeypoint.new(0.4, hex("#1FC8FF")), ColorSequenceKeypoint.new(1, hex("#9A4DFF")),
})

local function fade(alpha)
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 1 - alpha), NumberSequenceKeypoint.new(0.5, 1 - alpha * 0.7), NumberSequenceKeypoint.new(1, 1),
	})
end

local function curtain(parent, phone)
	local V = Config.veil
	local part = Instance.new("Part")
	part.Name = "Veil"
	part.Size = Vector3.new(V.length * 0.8, V.height * 0.7, 1)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	-- senkrechte Lichtstreifen in Falten, zum Rand hin schwächer
	local ribbons = {}
	local count = if phone then V.ribbonsPhone else V.ribbons
	for i = 1, count do
		local t = (i - 0.5) / count * 2 - 1
		local x = t * V.length / 2
		local low, high = Instance.new("Attachment"), Instance.new("Attachment")
		low.Axis, high.Axis = Vector3.yAxis, Vector3.yAxis
		low.Parent, high.Parent = part, part
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = low, high
		beam.FaceCamera = true
		beam.Segments = 10
		local width = V.length / count
		beam.Width0, beam.Width1 = width * 1.15, width * 1.5
		beam.LightEmission = 0.35
		beam.LightInfluence = 0
		beam.Color = COLOR
		beam.Transparency = NumberSequence.new(1)
		beam.Enabled = false
		beam.Parent = part
		ribbons[i] = { beam = beam, low = low, high = high, x = x, edge = 1 - math.abs(t) ^ 2, tall = V.height * (0.72 + 0.28 * math.sin(i * 2.3) ^ 2), phase = i * 0.8 }
	end
	local snow = Instance.new("ParticleEmitter")
	snow.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	snow.Color = ColorSequence.new(hex("#FFFFFF"), hex("#BFEFFF"))
	snow.LightEmission = 0.5
	snow.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(1, 0) })
	snow.Lifetime = NumberRange.new(1.4, 2.4)
	snow.Speed = NumberRange.new(1, 3)
	snow.SpreadAngle = Vector2.new(180, 180)
	snow.RotSpeed = NumberRange.new(-120, 120)
	snow.Rate = 0
	snow.Parent = part
	part.Parent = parent
	return { part = part, ribbons = ribbons, snow = snow, strength = 0, shown = 0, next = 0 }
end

function RideVeil.new(parent, phone)
	local self = setmetatable({ curtains = {}, phone = phone, time = 0 }, RideVeil)
	-- zwei Vorhänge: in Ecken sieht man beide Grenzen
	for i = 1, 2 do
		self.curtains[i] = curtain(parent, phone)
	end
	return self
end

function RideVeil:update(area, pos, dt)
	local V = Config.veil
	self.time += dt
	local list = if area then Bounds.near(area, pos, V.distance) else {}
	-- jeder Vorhang behält seine Grenze, solange sie nah ist (kein Springen)
	local wanted = {}
	for i = 1, math.min(#list, 2) do
		wanted[list[i].name .. math.round(list[i].n.X * 8) .. "/" .. math.round(list[i].n.Z * 8)] = list[i]
	end
	for _, c in self.curtains do
		c.border = c.key and wanted[c.key] or nil
		if c.border then
			wanted[c.key] = nil
		end
	end
	for key, border in wanted do
		for _, c in self.curtains do
			if c.border == nil and c.strength < 0.03 then
				c.key, c.border = key, border
				break
			end
		end
	end
	for _, c in self.curtains do
		local goal = 0
		if c.border then
			local b = c.border
			goal = math.clamp(1 - b.d / V.distance, 0, 1) ^ 0.9 * 0.9
			local spot = pos - b.n * (b.d + 2)
			-- steht auf dem Boden, weiter oben steigt er mit
			local at = Vector3.new(spot.X, math.max(area.origin.Y + V.height / 2 - 1, pos.Y), spot.Z)
			c.part.CFrame = CFrame.lookAt(at, at + b.n)
		end
		c.strength += (goal - c.strength) * (1 - math.exp(-6 * dt))
		if c.strength < 0.015 then
			if c.shown ~= 0 then
				c.shown = 0
				c.snow.Rate = 0
				for _, r in c.ribbons do
					r.beam.Enabled = false
				end
			end
		elseif self.time >= c.next or c.shown == 0 then
			-- Streifen wogen und flackern sanft (rund 15-mal je Sekunde genügt)
			c.next = self.time + 0.066
			c.shown = c.strength
			c.snow.Rate = c.strength * (if self.phone then V.snowPhone else V.snow)
			for _, r in c.ribbons do
				local fold = math.sin(self.time * 0.8 + r.phase) * 1.6
				local glow = 0.62 + 0.38 * math.sin(self.time * 1.3 + r.phase * 2.1)
				r.low.Position = Vector3.new(r.x, -V.height / 2, fold)
				r.high.Position = Vector3.new(r.x + fold * 0.8, -V.height / 2 + r.tall, fold * 1.6)
				r.beam.Transparency = fade(c.strength * r.edge * glow)
				r.beam.Enabled = true
			end
		end
	end
end

function RideVeil:destroy()
	for _, c in self.curtains do
		c.part:Destroy()
	end
	self.curtains = {}
end

return RideVeil
