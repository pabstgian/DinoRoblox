--!strict
--[[
	TimeMachineMesh – Zeitmaschine aus Blender (19.12.2026, Wunsch des Nutzers: "richtig krasse 3D-Zeitmaschine, in die man
	hineinlaufen muss"). Nur Optik, keine Logik. Quelle: Blender-Skript ZeitMaschine.py, Modell in
	ReplicatedStorage.ZeitMaschineModell (MeshParts, Nullpunkt = Mitte der obersten Sockelplatte, Vorderseite -Z).

	    local model = TimeMachineMesh.build(age)   -- nil, wenn das Modell fehlt (dann nimmt der Aufrufer TimeMachineModel)

	Drehende Teile kommen in Unter-Models mit den Attributen Spin (Grad/s) und Axis (wie TimeMachineModel), Drehpunkt =
	WorldPivot. Unsichtbare Kollision: Laufsteg, Wände links und rechts des Tunnels, zwei Türme. Schnee und Eis nur in der
	Eiszeit. Licht und Funken baut dieses Modul dazu.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TimeMachineMesh = {}

local V3 = Vector3.new
local MODEL_NAME = "ZeitMaschineModell"
local CYAN, VIOLET, WARM = Color3.fromHex("2FD8FF"), Color3.fromHex("8E63FF"), Color3.fromHex("FF8A34")

--- Name -> Drehpunkt (lokal), Achse, Grad pro Sekunde. RadA/RadB und RadC/RadD greifen ineinander (22:8 und 16:7 Zähne).
local SPIN: { [string]: { any } } = {
	KranzV = { V3(0, 8.6, 0), "Z", 12 },
	KranzH = { V3(0, 8.6, 0), "Z", -12 },
	TurbineV = { V3(0, 8.6, 0), "Z", -38 },
	TurbineH = { V3(0, 8.6, 0), "Z", 38 },
	StrudelAV = { V3(0, 8.6, 0), "Z", 80 },
	StrudelAH = { V3(0, 8.6, 0), "Z", -80 },
	StrudelBV = { V3(0, 8.6, 0), "Z", -55 },
	StrudelBH = { V3(0, 8.6, 0), "Z", 55 },
	StundeV = { V3(0, 20.1, -9.7), "Z", 30 },
	StundeH = { V3(0, 20.1, 9.7), "Z", -30 },
	MinuteV = { V3(0, 20.1, -9.7), "Z", 240 },
	MinuteH = { V3(0, 20.1, 9.7), "Z", -240 },
	RadAV = { V3(-12.4, 18.9, -6.9), "Z", 20 },
	RadBV = { V3(-17.15, 15.7, -6.9), "Z", -55 },
	RadCV = { V3(12.6, 18.2, -6.9), "Z", -24 },
	RadDV = { V3(15.45, 21.6, -6.9), "Z", 54.9 },
	RadAH = { V3(12.4, 18.9, 6.9), "Z", -20 },
	RadBH = { V3(17.15, 15.7, 6.9), "Z", 55 },
	RadCH = { V3(-12.6, 18.2, 6.9), "Z", 24 },
	RadDH = { V3(-15.45, 21.6, 6.9), "Z", -54.9 },
	RingA = { V3(0, 32, 0), "X", 34 },
	RingB = { V3(0, 32, 0), "Y", -52 },
	RingC = { V3(0, 32, 0), "Z", 70 },
	Kristall = { V3(0, 32, 0), "Y", 40 },
}

local function block(parent: Instance, name: string, size: Vector3, cf: CFrame, collide: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = collide
	p.CanTouch = false
	p.CanQuery = collide
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function light(parent: Instance, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	-- Stark aufgehellt: reines Cyan färbt das Gold grün.
	l.Color, l.Range, l.Brightness = color:Lerp(Color3.new(1, 1, 1), 0.6), range, brightness
	l.Parent = parent
end

local function sparkle(parent: Instance, c0: Color3, c1: Color3, rate: number, size: number, inward: boolean, speed: number)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Sparkle"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(c0, c1)
	e.LightEmission = 0.8
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.25, size), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.8, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.9, 1.5)
	e.Speed = NumberRange.new(speed * 0.7, speed)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-120, 120)
	e.Rate = rate
	e.Shape = Enum.ParticleEmitterShape.Sphere
	e.ShapeInOut = if inward then Enum.ParticleEmitterShapeInOut.Inward else Enum.ParticleEmitterShapeInOut.Outward
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	e.Parent = parent
end

function TimeMachineMesh.source(): Model?
	local m = ReplicatedStorage:FindFirstChild(MODEL_NAME)
	return if m and m:IsA("Model") then m else nil
end

function TimeMachineMesh.build(age: string?): Model?
	local source = TimeMachineMesh.source()
	if source == nil then
		return nil
	end
	local root = Instance.new("Model")
	root.Name = "Time Machine"
	root.WorldPivot = CFrame.identity
	local base = source:GetPivot():Inverse()
	local frost = age == nil or age == "Eiszeit"

	local spinners: { [string]: Model } = {}
	for _, child in source:GetChildren() do
		if child:IsA("BasePart") and (frost or (child.Name ~= "Schnee" and child.Name ~= "Eis")) then
			local p = child:Clone()
			p.CFrame = base * child.CFrame
			local spin = SPIN[p.Name]
			if spin then
				local m = spinners[p.Name]
				if m == nil then
					m = Instance.new("Model")
					m.Name = p.Name
					m.WorldPivot = CFrame.new(spin[1] :: Vector3)
					m:SetAttribute("Axis", spin[2])
					m:SetAttribute("Spin", spin[3])
					m.Parent = root
					spinners[p.Name] = m
				end
				p.Parent = m
			else
				p.Parent = root
			end
		end
	end

	-- Kollision: Laufsteg durch den Tunnel, Wände, Türme
	block(root, "Laufsteg", V3(8.2, 0.7, 34.4), CFrame.new(0, 0.3, 0), true)
	for _, sx in { -1, 1 } do
		block(root, "Wand", V3(8.2, 18, 19), CFrame.new(sx * 8.9, 9, 0), true)
		block(root, "Turm", V3(8.6, 20, 8.6), CFrame.new(sx * 18.2, 7, 0), true)
		for _, sz in { -1, 1 } do
			block(root, "Zahn", V3(3.6, 14, 4), CFrame.new(sx * 13.4, 7, sz * 11.6), true)
		end
	end

	-- Licht und Funken: Strudel (vorn und hinten), Kristall, Turmkugeln
	for _, sz in { -1, 1 } do
		local mouth = block(root, "StrudelLicht", V3(15, 15, 15), CFrame.new(0, 8.6, sz * 5), false)
		light(mouth, CYAN, 22, 0.5)
		sparkle(mouth, CYAN, Color3.new(1, 1, 1), 26, 0.7, true, 7)
	end
	local heart = block(root, "KristallLicht", V3(7, 7, 7), CFrame.new(0, 32, 0), false)
	light(heart, CYAN, 22, 0.45)
	sparkle(heart, VIOLET, CYAN, 14, 0.6, false, 5)
	for _, sx in { -1, 1 } do
		local orb = block(root, "KugelLicht", V3(2.4, 2.4, 2.4), CFrame.new(sx * 18.2, 21.9, 0), false)
		light(orb, if sx > 0 then CYAN else VIOLET, 14, 0.5)
		sparkle(orb, Color3.new(1, 1, 1), CYAN, 6, 0.5, false, 4)
		light(block(root, "Lampe", V3(1, 1, 1), CFrame.new(sx * 14.5, 8, -13), false), WARM, 12, 0.5)
	end

	-- Energie-Strahl vom Sockel zum Kristall
	local beam = block(root, "Strahl", V3(6.4, 0.7, 0.7), CFrame.new(0, 24.4, 0) * CFrame.Angles(0, 0, math.pi / 2), false)
	beam.Shape = Enum.PartType.Cylinder
	beam.Material = Enum.Material.Neon
	beam.Color = Color3.fromHex("D9FCFF")
	beam.Transparency = 0.25
	return root
end

return TimeMachineMesh
