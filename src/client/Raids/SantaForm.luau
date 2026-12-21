--!strict
--[[
	SantaForm – Aussehen des Weihnachts-Bosses "Santa Claus Rex" (Christmas.boss).

	Wird von Raids/Boss.luau benutzt (forms.SantaClausRex). Alle Lagen stehen in Ruhe-Koordinaten des T-Rex
	(scale 1, Kopf nach -Z), Vorlage: docs/weihnachten/entwurf/entwurf.py, g_boss. Jedes Teil hängt an einem
	Gelenk-Teil des Modells und macht so alle Animationen mit. Am Handy fallen Kleinteile weg.
]]
local DeviceMode = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("DeviceMode") :: ModuleScript) :: any

local SantaForm = {}

local rgb = Color3.fromRGB
local v = Vector3.new
local cfn = CFrame.new
local rad = math.rad
local neon = Enum.Material.Neon
local metal = Enum.Material.Metal
local plain = Enum.Material.SmoothPlastic
local fabric = Enum.Material.SmoothPlastic

local GOLD = rgb(255, 196, 52)
local BLACK = rgb(24, 24, 34)
local FUR = rgb(244, 247, 250)
local HAT = rgb(196, 24, 36)
local HAT2 = rgb(158, 16, 28)
local ICE = rgb(150, 224, 255)
local ICE_LIT = rgb(222, 246, 255)
local GLOW_ICE = rgb(70, 184, 240)
local CYAN = rgb(53, 230, 255)
local LIGHTS = { rgb(255, 70, 70), rgb(255, 214, 60), rgb(66, 255, 122), rgb(66, 186, 255), rgb(255, 112, 232) }

local function Rx(deg: number): CFrame
	return CFrame.Angles(rad(deg), 0, 0)
end
local function Ry(deg: number): CFrame
	return CFrame.Angles(0, rad(deg), 0)
end
local function Rz(deg: number): CFrame
	return CFrame.Angles(0, 0, rad(deg))
end

--- Kopf und Kiefer schwarz statt rot (nach dem allgemeinen Anstrich von Boss.luau).
function SantaForm.paint(model: Model, scale: number)
	local lite = DeviceMode.isPhone()
	local origin = model:GetPivot()
	for _, p in model:GetChildren() do
		if not p:IsA("BasePart") or p:GetAttribute("FaceInk") then
			continue
		end
		local role = p:GetAttribute("Role")
		local name = tostring(p:GetAttribute("PartName") or p.Name)
		local at = origin:PointToObjectSpace(p.Position) / scale
		if name:match("^s%d+sc%d+$") or (lite and (name:match("^s%d+st%d+$") or name:match("^s%d+bp%d+$"))) then
			-- unter den Eiskristallen verborgen (kein Gelenk-Teil); am Handy auch die kleinen Schuppen
			p:Destroy()
		elseif name:match("^eye[LR]$") then
			p.Color = CYAN
			p.Material = neon
		elseif name:match("^claw") then
			p.Color = ICE
		elseif at.Z < -3.2 and at.Y > 3 then
			if role == "g" then
				p.Color = rgb(42, 47, 61)
			elseif role == "gl" then
				p.Color = rgb(62, 74, 98)
			elseif role == "gd" then
				p.Color = rgb(19, 21, 29)
			end
		end
	end
end

function SantaForm.sculpt(model: Model, scale: number, forceLite: boolean?)
	local lite = if forceLite ~= nil then forceLite else DeviceMode.isPhone()
	local origin = model:GetPivot()

	local function rest(joint: string): (CFrame, Vector3)
		local p = model:FindFirstChild(joint) :: BasePart
		local rel = origin:ToObjectSpace(p.CFrame)
		return rel.Rotation + rel.Position / scale, p.Size / scale
	end

	local function add(joint: string, name: string, p: any, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material?): BasePart
		local carrier = model:FindFirstChild(joint) :: BasePart
		p.Name = name
		p.Size = size * scale
		p.CFrame = origin * (cf.Rotation + cf.Position * scale)
		p.Material = material or plain
		p.Color = color
		p.Massless = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = material ~= neon and size.Magnitude > 1
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		local weld = Instance.new("Weld")
		weld.Part0 = carrier
		weld.Part1 = p
		weld.C0 = carrier.CFrame:ToObjectSpace(p.CFrame)
		weld.Parent = p
		p.Parent = model
		return p
	end

	local function box(joint: string, name: string, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material?): BasePart
		return add(joint, name, Instance.new("Part"), cf, size, color, material)
	end

	local function ball(joint: string, name: string, cf: CFrame, d: number, color: Color3, material: Enum.Material?): BasePart
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Ball
		return add(joint, name, p, cf, Vector3.one * d, color, material)
	end

	local function along(a: Vector3, b: Vector3): CFrame
		local up = if math.abs((b - a).Unit.Y) > 0.92 then Vector3.zAxis else Vector3.yAxis
		return CFrame.lookAt((a + b) / 2, b, up)
	end

	-- Zylinder von a nach b (liegt in Roblox entlang X)
	local function rod(joint: string, name: string, a: Vector3, b: Vector3, r: number, color: Color3, material: Enum.Material?): BasePart
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		return add(joint, name, p, along(a, b) * Ry(90), v((b - a).Magnitude, r * 2, r * 2), color, material)
	end

	-- Eiszacke: zwei Eck-Keile nebeneinander, echte Spitze bei b (Apex des Eck-Keils: +X, +Y, -Z).
	-- glow = leuchtet von innen
	local function shard(joint: string, name: string, a: Vector3, b: Vector3, r: number, lit: Color3?, dark: Color3?, glow: boolean?)
		local cf = along(a, b) * Rx(-90) * cfn(0, 0, -r * 0.4)
		local size = v(r, (b - a).Magnitude, r)
		for i = 0, 1 do
			local side = cf * Ry(i * 90) * cfn(-r / 2, 0, r / 2)
			add(joint, name, Instance.new("CornerWedgePart"), side, size, if i == 0 then lit or ICE_LIT else dark or ICE, if glow then neon else nil)
		end
	end

	-- Zuckerstangen-Dorn: rot-weisse Scheiben, die schmaler werden, mit Spitze
	local function candy(a: Vector3, b: Vector3, r: number)
		local n = if lite then 3 else 5
		for i = 0, n - 1 do
			local k = r * (1 - (i + 0.35) / (n + 1) * 0.8)
			rod("Body", "CandySpike", a:Lerp(b, i / (n + 1)), a:Lerp(b, (i + 1) / (n + 1)), k, if i % 2 == 0 then rgb(226, 28, 44) else FUR)
		end
		shard("Body", "CandySpike", a:Lerp(b, n / (n + 1)), b, r * 0.5, rgb(226, 28, 44), rgb(180, 18, 32))
	end

	local function present(joint: string, cf: CFrame, s: number, color: Color3)
		box(joint, "Gift", cf, Vector3.one * s, color)
		box(joint, "GiftRibbon", cf, v(s * 1.04, s * 1.03, s * 0.2), GOLD)
		if not lite then
			box(joint, "GiftRibbon", cf, v(s * 0.2, s * 1.02, s * 1.04), GOLD)
		end
		for _, k in { -1, 1 } do
			box(joint, "GiftBow", cf * cfn(k * s * 0.2, s * 0.6, 0) * Rz(k * 28), v(s * 0.36, s * 0.2, s * 0.2), GOLD)
		end
	end

	local headCf, headSize = rest("Head")
	local top = headCf * cfn(0, headSize.Y / 2 + 0.05, 0.2)

	-- Goldkrone mit Eiszacken
	box("Head", "CrownBand", top * cfn(0, 0.12, 0), v(2.14, 0.34, 1.94), GOLD, metal)
	box("Head", "CrownGem", top * cfn(0, 0.14, -0.98) * Rz(45), v(0.3, 0.3, 0.14), CYAN, neon)
	local spikes = if lite then 8 else 12
	for i = 0, spikes - 1 do
		local a = (i + 0.5) / spikes * math.pi * 2
		local p = top * v(math.cos(a) * 1.02, 0.22, math.sin(a) * 0.92)
		local q = top * v(math.cos(a) * 1.38, 1.05 + 0.4 * (i % 2), math.sin(a) * 1.22)
		shard("Head", "CrownIce", p, q, 0.24)
	end

	-- grosse Mütze mit Pelz, nach hinten geschwungen
	local w = 1.75
	box("Head", "HatFur", top * cfn(0, 0.42, 0.02), v(w * 1.04, 0.36, 1.62), FUR, fabric)
	local m = top * cfn(0, 0.56, 0)
	for i, k in { 0.94, 0.8, 0.64, 0.47, 0.31 } do
		local step = 0.3 * w
		m = m * Rx(13) * Rz(-13) * cfn(0, step * 0.5, 0)
		box("Head", "Hat", m, v(w * k, step * 1.4, 1.5 * k), if i % 2 == 1 then HAT else HAT2, fabric)
		m = m * cfn(0, step * 0.5, 0)
	end
	ball("Head", "HatBall", m * cfn(0, 0.16, 0), 0.82, FUR, fabric)

	-- Eis-Geweih mit leuchtendem Kern
	for _, k in { -1, 1 } do
		local pts = { v(k * 0.95, 5.9, -3.6), v(k * 1.9, 6.7, -3.2), v(k * 2.6, 7.8, -2.9), v(k * 2.4, 9.1, -2.8) }
		for i = 1, 3 do
			local width = 0.46 - 0.1 * (i - 1)
			local a, b = pts[i], pts[i + 1]
			if i < 3 then
				box("Head", "Antler", along(a, b), v(width, width, (b - a).Magnitude + 0.2), rgb(116, 208, 250))
				box("Head", "AntlerCore", along(a, b), v(width * 1.06, width * 0.3, (b - a).Magnitude * 0.8), CYAN, neon)
			else
				shard("Head", "Antler", a, b, width * 0.9, ICE, GLOW_ICE, true)
			end
		end
		for _, t in {
			{ 2, v(k * 1.1, 0.5, -0.5) }, { 2, v(k * 0.1, 1.1, -1.1) }, { 3, v(k * 1, 0.8, 0.1) }, { 3, v(-k * 0.1, 0.7, -0.9) },
		} :: { any } do
			shard("Head", "AntlerTine", pts[t[1]], pts[t[1]] + t[2], 0.22)
		end
	end

	-- Eisbart am Kiefer, Schnurrbart an der Schnauze
	local jaw = rest("Jaw")
	local rng = Random.new(8)
	local rows = if lite then 3 else 5
	for i = 0, rows - 1 do
		local z = -1.32 + i * (2.2 / (rows - 1))
		for _, x in (if i % 2 == 0 then { -0.6, 0, 0.6 } else { -0.52, -0.2, 0.2, 0.52 }) do
			local long = (2 - math.abs(x) * 1.15) * (1 - math.abs(z + 0.2) * 0.2) * rng:NextNumber(0.85, 1.08)
			local p = jaw * v(x, -0.1, z)
			shard("Jaw", "IceBeard", p, p + v(x * 0.25, -long, 0.12), 0.3, if (i + (if x > 0 then 1 else 0)) % 2 == 0 then ICE_LIT else rgb(191, 234, 255), ICE)
		end
	end
	for _, k in { -1, 1 } do
		for i = 0, 1 do
			local p = headCf * v(k * 0.4, -0.38, -1.78)
			shard("Head", "IceMoustache", p, p + v(k * (1.15 + i * 0.2), 0.12 - i * 0.42, 0.25), 0.22)
		end
	end

	-- Pelzkragen
	local neck = rest("Neck")
	box("Neck", "FurCollar", neck * cfn(0, -0.05, 0.05), v(1.98, 1.86, 0.62), FUR, fabric)
	box("Neck", "FurCollar", neck * cfn(0, -0.05, 0.05) * Rz(45), v(1.72, 1.72, 0.7), rgb(226, 238, 248), fabric)

	-- Schulterpanzer, Zuckerstangen-Dornen, Glocken
	for _, k in { -1, 1 } do
		for i, e in { { 4.55, -1.9, 1 }, { 3.9, -1.75, 0.85 } } do
			local y, z, s = e[1], e[2], e[3]
			local at = cfn(k * (1.2 + 0.1 * (i - 1)), y, z) * Rz(-k * (25 + 20 * (i - 1)))
			box("Body", "Pauldron", at, v(0.34, 0.95 * s, 1.4 * s), BLACK)
			for _, dz in { -0.42, 0.42 } do
				box("Body", "PauldronGold", at * cfn(k * 0.05, 0, dz * s), v(0.34, 1 * s, 0.17), GOLD, metal)
			end
		end
		for _, e in { { -2.3, 1.45 }, { -1.8, 1.95 }, { -1.3, 1.45 } } do
			local z, long = e[1], e[2]
			candy(v(k * 1.12, 4.7, z), v(k * (1.12 + long * 0.75), 4.7 + long, z - 0.25), 0.26)
		end
		ball("Body", "Bell", cfn(k * 1.7, 3.3, -1.95), 0.66, GOLD, metal)
		box("Body", "BellRim", cfn(k * 1.7, 3.24, -1.95), v(0.74, 0.1, 0.74), rgb(201, 138, 20), metal)
	end

	-- Gürtel mit Goldschnalle und Eisjuwel
	local body = rest("Body")
	local belt = body * cfn(0, -0.02, 1.0)
	box("Body", "Belt", belt, v(2.24, 2.4, 0.56), BLACK)
	box("Body", "BeltGold", belt, v(2.28, 2.44, 0.15), GOLD, metal)
	for _, k in { -1, 1 } do
		box("Body", "Buckle", belt * cfn(k * 1.18, 0.15, 0), v(0.16, 0.95, 0.95), GOLD, metal)
		ball("Body", "BuckleGem", belt * cfn(k * 1.24, 0.15, 0), 0.5, CYAN, neon)
	end

	-- Eiskristalle auf Rücken und Schwanz (Höhe wie im Entwurf)
	local crystals = {
		{ "Neck", v(0, 4.6, -2.34), 1.3 }, { "Body", v(0, 4.8, -2.1), 1.9 }, { "Body", v(0, 4.74, -1.05), 2.5 }, { "Body", v(0, 4.44, -0.05), 2.7 },
		{ "Tail1", v(0, 4.25, 0.88), 2.4 }, { "Tail1", v(0, 4.1, 1.83), 2 }, { "Tail2", v(0, 4.04, 2.79), 1.6 }, { "Tail2", v(0, 4.05, 3.75), 1.3 },
		{ "Tail3", v(0, 4.1, 4.72), 1 },
	} :: { any }
	for i, e in crystals do
		local joint: string, c: Vector3, long: number = e[1], e[2], e[3]
		shard(joint, "BackIce", c, c + v(0, long * 1.08, 0.55), 0.36 + 0.08 * long, rgb(52, 156, 214), rgb(38, 128, 190), true)
		if not lite or i % 2 == 1 then
			for _, k in { -1, 1 } do
				shard(joint, "BackIce", c, c + v(k * long * 0.5, long * 0.76, 0.5), 0.3 + 0.06 * long)
			end
		end
	end

	-- Geschenke an Goldketten
	for _, k in { -1, 1 } do
		for _, e in { { 2.72, 0.2, rgb(23, 115, 58) }, { 2.88, 1.22, rgb(82, 34, 140) } } :: { any } do
			local y: number, z: number, color: Color3 = e[1], e[2], e[3]
			local joint = if z > 1 then "Tail1" else "Body"
			present(joint, cfn(k * 1.42, y - 0.1, z) * Ry(15 * k), 0.82, color)
			for q = 0, (if lite then 1 else 3) do
				box(joint, "Chain", cfn(k * 1.36, y + 0.45 + q * 0.2, z) * Ry(90 * (q % 2)), v(0.08, 0.24, 0.17), GOLD, metal)
			end
		end
	end

	-- Lichterkette in Windungen um den Schwanz
	local tail = { v(0, 3.62, 1.7), v(0, 3.7, 2.9), v(0, 3.83, 3.9), v(0, 3.95, 4.8), v(0, 4.08, 5.8) }
	local joints = { "Tail1", "Tail2", "Tail2", "Tail3" }
	local bulbs = if lite then 9 else 18
	local prev: Vector3? = nil
	for i = 0, bulbs do
		local t = i / bulbs * 3.999
		local q = math.floor(t) + 1
		local c = tail[q]:Lerp(tail[q + 1], t - q + 1)
		local r = 0.82 * (1 - i / bulbs) + 0.24
		local a = i / bulbs * 4 * 2 * math.pi
		local p = c + v(math.cos(a) * r, math.sin(a) * r, 0)
		if prev and not lite then
			rod(joints[q], "LightWire", prev, p, 0.035, rgb(27, 74, 44))
		end
		ball(joints[q], "TailLight", cfn(p), 0.25, LIGHTS[i % 5 + 1], neon)
		prev = p
	end

	-- Christbaumkugel als Keule: rot, Goldreif, Eiszacken
	local e = v(0, 4.15, 6.85)
	local club = ball("Tail3", "BaubleClub", cfn(e), 1.75, rgb(226, 16, 38))
	club.Reflectance = 0.06
	rod("Tail3", "BaubleGold", e - v(0, 0, 0.14), e + v(0, 0, 0.14), 0.92, GOLD, metal)
	rod("Tail3", "BaubleGold", e - v(0, 0, 1.12), e - v(0, 0, 0.75), 0.36, GOLD, metal)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local d = v(math.cos(a), math.sin(a), 0)
		shard("Tail3", "BaubleIce", e + d * 0.78, e + d * (if i % 2 == 0 then 1.75 else 1.5), 0.34)
	end
	shard("Tail3", "BaubleIce", e + v(0, 0, 0.78), e + v(0, 0, 1.8), 0.36)

	-- Stiefel: Pelzrand und Eissporn
	for _, k in { -1, 1 } do
		local joint = if k < 0 then "LegLowerL" else "LegLowerR"
		local z, y = if k < 0 then -0.809 else 0.311, if k < 0 then 1.217 else 1.306
		box(joint, "BootFur", cfn(k * 0.876, y + 0.35, z), v(1.16, 0.42, 1.3), FUR, fabric)
		shard(joint, "BootIce", v(k * 1.4, y + 0.2, z), v(k * 2.15, y + 0.95, z + 0.1), 0.26)
	end

	SantaForm.aura(model, scale, lite)
end

--[[
	Eigene Aura: Schein hinter dem Leib, steigende Funken in Rot, Eisblau und Weiss, kalter Atem, Augenlicht.
	Nur Roblox-eigene Texturen und wenige Partikel; der doppelte Leucht-Ring am Boden kommt aus SantaFx.
]]
local GLOW = "rbxasset://textures/particles/explosion01_implosion_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local function seq(...: { number }): NumberSequence
	local points = {}
	for i, p in { ... } do
		points[i] = NumberSequenceKeypoint.new(p[1], p[2])
	end
	return NumberSequence.new(points)
end

function SantaForm.aura(model: Model, scale: number, lite: boolean)
	local rate = if lite then 0.5 else 1
	local function emitter(joint: string, props: { [string]: any })
		local host = model:FindFirstChild(joint)
		if not host then
			return
		end
		local em = Instance.new("ParticleEmitter")
		em.Name = "SantaAura"
		for key, value in props do
			(em :: any)[key] = value
		end
		em.Rate *= rate
		em.Parent = host
	end
	local u = scale
	local fade = seq({ 0, 1 }, { 0.15, 0.1 }, { 0.7, 0.3 }, { 1, 1 })
	emitter("Body", {
		Texture = GLOW, Color = ColorSequence.new(rgb(70, 190, 255)), Rate = 2, Lifetime = NumberRange.new(1.4, 1.8), Speed = NumberRange.new(0),
		Size = seq({ 0, 6 * u }, { 1, 8 * u }), Transparency = seq({ 0, 1 }, { 0.4, 0.8 }, { 1, 1 }), LockedToPart = true, ZOffset = -3 * u, LightEmission = 1,
	})
	for i, color in { rgb(255, 60, 74), rgb(120, 226, 255), rgb(255, 255, 255) } do
		emitter(if i == 2 then "Tail1" else "Body", {
			Texture = SPARK, Color = ColorSequence.new(color), Rate = 9, Lifetime = NumberRange.new(1.4, 2.4), Speed = NumberRange.new(1.4 * u, 3 * u),
			Size = seq({ 0, 0 }, { 0.25, 0.55 * u }, { 1, 0 }), Transparency = fade, SpreadAngle = Vector2.new(180, 180), Acceleration = v(0, 1.4 * u, 0),
			RotSpeed = NumberRange.new(-120, 120), Rotation = NumberRange.new(0, 360), LightEmission = 1, Drag = 0.4,
		})
	end
	emitter("Jaw", {
		Texture = SMOKE, Color = ColorSequence.new(rgb(214, 244, 255)), Rate = 7, Lifetime = NumberRange.new(0.7, 1.1), Speed = NumberRange.new(2.2 * u, 3.4 * u),
		Size = seq({ 0, 0.4 * u }, { 1, 1.7 * u }), Transparency = seq({ 0, 0.6 }, { 1, 1 }), EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(12, 12),
		Acceleration = v(0, -0.8 * u, 0), LightEmission = 0.6,
	})
	emitter("Tail3", {
		Texture = SPARK, Color = ColorSequence.new(rgb(200, 244, 255)), Rate = 6, Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(0.6 * u, 1.6 * u),
		Size = seq({ 0, 0 }, { 0.4, 0.7 * u }, { 1, 0 }), Transparency = fade, SpreadAngle = Vector2.new(180, 180), LightEmission = 1,
	})
	if not lite then
		local light = Instance.new("PointLight")
		light.Name = "SantaAura"
		light.Color = CYAN
		light.Brightness = 1.6
		light.Range = math.min(60, 9 * u)
		light.Shadows = false
		light.Parent = model:FindFirstChild("Head")
	end
end

return SantaForm
