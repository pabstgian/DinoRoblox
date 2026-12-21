--!strict
--[[
	SeaSuitService/Anzug – baut den Taucheranzug passend zur Grösse der Figur (R15 und R6).
	Neopren (Körperfarben), Weste, zwei Flaschen, Taucherbrille, Atemregler mit Schläuchen und Blasen, Schnorchel,
	Bleigurt, Handschuhe, Flossen. Kopf, Haare und Gesicht bleiben sichtbar.
	Alle Teile: ohne Masse, ohne Kollision, mit WeldConstraint an den Körperteilen, im Model "Taucheranzug".
]]

local Anzug = {}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local HALF = math.pi / 2
local WHITE = Color3.new(1, 1, 1)

--- Angezogene 3D-Kleidung und Sachen, die durch Weste und Flaschen stossen würden.
local HIDE: { [Enum.AccessoryType]: boolean } = {
	[Enum.AccessoryType.TShirt] = true, [Enum.AccessoryType.Shirt] = true, [Enum.AccessoryType.Pants] = true, [Enum.AccessoryType.Jacket] = true,
	[Enum.AccessoryType.Sweater] = true, [Enum.AccessoryType.Shorts] = true, [Enum.AccessoryType.LeftShoe] = true, [Enum.AccessoryType.RightShoe] = true,
	[Enum.AccessoryType.DressSkirt] = true, [Enum.AccessoryType.Face] = true, [Enum.AccessoryType.Neck] = true, [Enum.AccessoryType.Shoulder] = true,
	[Enum.AccessoryType.Front] = true, [Enum.AccessoryType.Back] = true, [Enum.AccessoryType.Waist] = true,
}

--- Körperteil als Kasten: Teil, Mitte (lokal), Grösse.
type Box = { part: BasePart, at: CFrame, size: Vector3 }

local function part(character: Model, name: string): BasePart?
	local p = character:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

--- R15: jedes Teil ganz. R6: Arme und Beine in Stücke geteilt.
local function boxes(character: Model): { [string]: Box }
	local out: { [string]: Box } = {}
	local function whole(key: string, name: string)
		local p = part(character, name)
		if p then
			out[key] = { part = p, at = CF(), size = p.Size }
		end
	end
	local function slice(key: string, name: string, y: number, h: number)
		local p = part(character, name)
		if p then
			out[key] = { part = p, at = CF(0, p.Size.Y * y, 0), size = V3(p.Size.X, p.Size.Y * h, p.Size.Z) }
		end
	end
	local head = part(character, "Head")
	if head then
		local mesh = head:FindFirstChildOfClass("SpecialMesh")
		local s = head.Size
		if mesh and mesh.MeshType == Enum.MeshType.Head then
			s = V3(s.Y * 1.2, s.Y * 1.2, s.Y * 1.2)
		end
		out.head = { part = head, at = CF(), size = s }
	end
	if part(character, "UpperTorso") then
		whole("chest", "UpperTorso")
		whole("hip", "LowerTorso")
		for _, side in { "Left", "Right" } do
			whole(side .. "UpperArm", side .. "UpperArm")
			whole(side .. "LowerArm", side .. "LowerArm")
			whole(side .. "Hand", side .. "Hand")
			whole(side .. "UpperLeg", side .. "UpperLeg")
			whole(side .. "LowerLeg", side .. "LowerLeg")
			whole(side .. "Foot", side .. "Foot")
		end
	else
		slice("chest", "Torso", 0.1, 0.8)
		slice("hip", "Torso", -0.42, 0.16)
		for _, side in { "Left", "Right" } do
			slice(side .. "UpperArm", side .. " Arm", 0.22, 0.42)
			slice(side .. "LowerArm", side .. " Arm", -0.17, 0.36)
			slice(side .. "Hand", side .. " Arm", -0.43, 0.14)
			slice(side .. "UpperLeg", side .. " Leg", 0.25, 0.42)
			slice(side .. "LowerLeg", side .. " Leg", -0.15, 0.4)
			slice(side .. "Foot", side .. " Leg", -0.43, 0.14)
		end
	end
	return out
end

local bubbleTexture: string? = nil
local function texture(): string
	if bubbleTexture == nil then
		local world = workspace:FindFirstChild("Unterwasserwelt")
		local e = world and world:FindFirstChild("Blasen", true)
		bubbleTexture = if e and e:IsA("ParticleEmitter") then e.Texture else "rbxasset://textures/particles/sparkles_main.dds"
	end
	return bubbleTexture :: string
end

local function build(character: Model, suit: any, accent: Color3): Model
	local b = boxes(character)
	local model = Instance.new("Model")
	model.Name = "Taucheranzug"
	local rubber, metal = suit.rubber, suit.metal

	local function add(box: Box, name: string, size: Vector3, cf: CFrame, color: Color3, opts: any?): BasePart
		local o = opts or {}
		local p = Instance.new("Part")
		p.Name = name
		if o.shape then
			p.Shape = o.shape
		end
		p.Size = size
		p.Color = color
		p.Material = o.material or Enum.Material.SmoothPlastic
		p.Transparency = o.transparency or 0
		p.Reflectance = o.reflectance or 0
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
		p.CastShadow = o.shadow == true
		p.CFrame = box.part.CFrame * box.at * cf
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = box.part, p
		w.Parent = p
		p.Parent = model
		return p
	end
	--- Zylinder: axis "X", "Y" oder "Z", d Durchmesser, l Länge
	local function tube(box: Box, name: string, axis: string, d: number, l: number, pos: Vector3, color: Color3, opts: any?): BasePart
		local o = table.clone(opts or {})
		o.shape = Enum.PartType.Cylinder
		local turn = if axis == "Y" then ANG(0, 0, HALF) elseif axis == "Z" then ANG(0, HALF, 0) else CF()
		return add(box, name, V3(l, d, d), CF(pos) * turn, color, o)
	end
	local BALL = { shape = Enum.PartType.Ball }
	local function hook(p: BasePart, offset: CFrame): Attachment
		local a = Instance.new("Attachment")
		a.CFrame = offset
		a.Parent = p
		return a
	end
	local function hose(a0: Attachment, a1: Attachment, width: number, c0: number, c1: number, color: Color3)
		local beam = Instance.new("Beam")
		beam.Name = "Schlauch"
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Width0, beam.Width1 = width, width
		beam.CurveSize0, beam.CurveSize1 = c0, c1
		beam.FaceCamera = true
		beam.Segments = 14
		beam.Color = ColorSequence.new(color)
		beam.LightInfluence = 1
		beam.Transparency = NumberSequence.new(0)
		beam.Parent = a0.Parent
	end

	--- Achse eines Arms oder Beins (oben -> unten) aus den Rig-Punkten; schräge Arme bekommen runde Bänder.
	local function limb(box: Box, from: string, to: string): (CFrame, number, boolean)
		local a, c = box.part:FindFirstChild(from .. "RigAttachment"), box.part:FindFirstChild(to .. "RigAttachment")
		if a and c and a:IsA("Attachment") and c:IsA("Attachment") then
			local up = a.Position - c.Position
			if up.Magnitude > 0.05 then
				local y = up.Unit
				local x = (V3(1, 0, 0) - y * y.X).Unit
				return CFrame.fromMatrix((a.Position + c.Position) / 2, x, y), up.Magnitude, y.Y < 0.99
			end
		end
		return CF(), box.size.Y, false
	end
	--- Band um Arm oder Bein: frac -0.5 (unten) bis 0.5 (oben) entlang der Achse
	local function band(box: Box, name: string, from: string, to: string, frac: number, h: number, grow: number, color: Color3)
		local axis, len, tilted = limb(box, from, to)
		if tilted then
			local d = math.min(box.size.X, box.size.Z) * 0.94 * grow
			add(box, name, V3(h, d, d), axis * CF(0, frac * len, 0) * ANG(0, 0, HALF), color, { shape = Enum.PartType.Cylinder })
		else
			add(box, name, V3(box.size.X * grow, h, box.size.Z * grow), CF(0, frac * box.size.Y, 0), color)
		end
	end

	local valve: BasePart? = nil
	local chest = b.chest
	if chest then
		local s = chest.size
		local front, back = -s.Z / 2, s.Z / 2
		-- Weste
		for _, sx in { -1, 1 } do
			add(chest, "Weste", V3(s.X * 0.36, s.Y * 0.8, 0.16), CF(sx * s.X * 0.27, -s.Y * 0.04, front - 0.05), suit.vest, { shadow = true })
			add(chest, "WesteTasche", V3(s.X * 0.28, s.Y * 0.26, 0.1), CF(sx * s.X * 0.27, -s.Y * 0.26, front - 0.16), rubber)
			add(chest, "WesteStreifen", V3(s.X * 0.28, s.Y * 0.07, 0.06), CF(sx * s.X * 0.27, -s.Y * 0.09, front - 0.15), accent)
			add(chest, "Gurt", V3(s.X * 0.15, 0.1, s.Z + 0.24), CF(sx * s.X * 0.27, s.Y / 2 + 0.02, 0), rubber)
			add(chest, "Gurt", V3(s.X * 0.15, s.Y * 0.24, 0.1), CF(sx * s.X * 0.27, s.Y * 0.4, front - 0.09), rubber)
			add(chest, "WesteSeite", V3(0.1, s.Y * 0.36, s.Z + 0.12), CF(sx * (s.X / 2 + 0.02), -s.Y * 0.2, 0), suit.vest)
		end
		add(chest, "Reissverschluss", V3(0.09, s.Y * 0.92, 0.06), CF(0, 0, front - 0.03), accent)
		add(chest, "Brustgurt", V3(s.X * 0.34, 0.12, 0.08), CF(0, s.Y * 0.14, front - 0.14), rubber)
		add(chest, "Schnalle", V3(0.2, 0.2, 0.1), CF(0, s.Y * 0.14, front - 0.17), metal)
		-- Flaschen auf dem Rücken
		local d, h = math.min(s.X * 0.36, 0.78), s.Y * 1.1
		local z = back + 0.12 + d / 2
		add(chest, "Rueckenplatte", V3(s.X * 0.72, s.Y * 0.86, 0.16), CF(0, -s.Y * 0.03, back + 0.06), rubber)
		for _, sx in { -1, 1 } do
			local x = sx * d * 0.53
			tube(chest, "Flasche", "Y", d, h, V3(x, 0, z), accent, { shadow = true })
			add(chest, "FlascheKuppel", V3(d, d, d), CF(x, h / 2, z), accent, BALL)
			add(chest, "FlascheKuppel", V3(d, d, d) * 0.99, CF(x, -h / 2, z), rubber, BALL)
			tube(chest, "FlascheStreifen", "Y", d * 1.03, h * 0.12, V3(x, h * 0.27, z), WHITE)
			tube(chest, "FlascheBand", "Y", d * 1.05, h * 0.09, V3(x, -h * 0.16, z), rubber)
			tube(chest, "FlascheVentil", "Y", d * 0.26, d * 0.4, V3(x, h / 2 + d * 0.62, z), metal)
		end
		valve = tube(chest, "VentilRohr", "X", d * 0.2, d * 1.5, V3(0, h / 2 + d * 0.68, z), metal)
		-- Druckmesser an der Weste, mit Schlauch zu den Flaschen
		local gauge = tube(chest, "Druckmesser", "Z", 0.34, 0.12, V3(-s.X * 0.27, -s.Y * 0.26, front - 0.24), rubber)
		tube(chest, "DruckmesserGlas", "Z", 0.25, 0.06, V3(-s.X * 0.27, -s.Y * 0.26, front - 0.31), WHITE)
		add(chest, "DruckmesserZeiger", V3(0.03, 0.1, 0.03), CF(-s.X * 0.27, -s.Y * 0.26 + 0.03, front - 0.35) * ANG(0, 0, -0.6), Color3.fromRGB(230, 50, 50))
		if valve then
			local v = valve
			hose(hook(v, CF(d * 0.7, 0, 0) * ANG(0, 0, 0)), hook(gauge, CF(0, -0.16, 0) * ANG(0, 0, -HALF)), 0.09, 0.9, 0.6, rubber)
		end
	end

	local head = b.head
	if head then
		local s = head.size
		local front = -s.Z / 2
		local y = s.Y * 0.09
		--- liegende Pille (Kasten mit runden Enden)
		local function pill(name: string, w: number, h: number, depth: number, z: number, color: Color3, opts: any?)
			add(head, name, V3(w - h, h, depth), CF(0, y, z), color, opts)
			for _, sx in { -1, 1 } do
				tube(head, name, "Z", h, depth, V3(sx * (w - h) / 2, y, z), color, opts)
			end
		end
		pill("BrilleGummi", s.X * 0.92, s.Y * 0.48, 0.24, front + 0.02, rubber)
		pill("BrilleRahmen", s.X * 0.86, s.Y * 0.42, 0.12, front - 0.13, accent)
		pill("BrilleGlas", s.X * 0.72, s.Y * 0.29, 0.1, front - 0.17, suit.glass, { reflectance = 0.12 })
		add(head, "BrilleGlanz", V3(s.X * 0.06, s.Y * 0.2, 0.04), CF(-s.X * 0.18, y, front - 0.225) * ANG(0, 0, -0.5), WHITE)
		add(head, "BrilleGlanz", V3(s.X * 0.03, s.Y * 0.2, 0.04), CF(-s.X * 0.09, y, front - 0.225) * ANG(0, 0, -0.5), WHITE)
		add(head, "BrilleNase", V3(s.X * 0.2, s.Y * 0.16, 0.24), CF(0, y - s.Y * 0.23, front - 0.06), rubber)
		tube(head, "BrilleBand", "Y", math.max(s.X, s.Z) * 1.04, s.Y * 0.13, V3(0, y, 0), rubber)
		-- Atemregler mit Schläuchen zu den Flaschen
		local my = -s.Y * 0.27
		local reg = tube(head, "Atemregler", "Z", s.Y * 0.32, 0.26, V3(0, my, front - 0.12), rubber)
		tube(head, "AtemreglerDeckel", "Z", s.Y * 0.22, 0.08, V3(0, my, front - 0.27), accent)
		tube(head, "AtemreglerKnopf", "Z", s.Y * 0.1, 0.06, V3(0, my, front - 0.32), metal)
		add(head, "AtemreglerRohr", V3(s.X * 0.42, s.Y * 0.11, 0.14), CF(0, my, front - 0.1), rubber)
		if valve then
			for _, sx in { -1, 1 } do
				local a0 = hook(reg, (reg.CFrame:Inverse() * head.part.CFrame) * CF(sx * s.X * 0.2, my, front - 0.1) * ANG(0, if sx > 0 then 0 else math.pi, 0))
				local v = valve
				local a1 = hook(v, CF(sx * v.Size.X * 0.45, 0, 0) * ANG(0, if sx > 0 then math.pi else 0, 0))
				hose(a0, a1, 0.13, s.X * 0.5, s.X * 0.42, rubber)
			end
		end
		-- Schnorchel an der linken Seite
		local sx = -(s.X / 2 + 0.12)
		tube(head, "Schnorchel", "Y", 0.17, s.Y * 0.95, V3(sx, s.Y * 0.3, -s.Z * 0.1), rubber)
		tube(head, "SchnorchelSpitze", "Y", 0.21, s.Y * 0.2, V3(sx, s.Y * 0.84, -s.Z * 0.1), accent)
		add(head, "SchnorchelHalter", V3(0.2, s.Y * 0.16, 0.24), CF(sx + 0.05, y, -s.Z * 0.1), accent)
		-- Atemblasen
		local e = Instance.new("ParticleEmitter")
		e.Name = "Atemblasen"
		e.Texture = texture()
		e.Color = ColorSequence.new(WHITE)
		e.LightEmission = 0.4
		e.Rate = 5
		e.Speed = NumberRange.new(0.4, 1)
		e.Acceleration = V3(0, 5, 0)
		e.Lifetime = NumberRange.new(1.3, 2.2)
		e.SpreadAngle = Vector2.new(50, 50)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0.42) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.8, 0.35), NumberSequenceKeypoint.new(1, 1) })
		e.Parent = reg
	end

	local hip = b.hip
	if hip then
		local s = hip.size
		local h = math.max(s.Y * 0.5, 0.22)
		add(hip, "Bleigurt", V3(s.X * 1.05, h, s.Z * 1.08), CF(0, s.Y * 0.1, 0), rubber)
		add(hip, "BleigurtSchnalle", V3(0.34, h * 1.1, 0.12), CF(0, s.Y * 0.1, -s.Z * 0.54 - 0.03), metal)
		for _, sx in { -1, 1 } do
			add(hip, "Blei", V3(s.X * 0.17, h * 1.25, 0.18), CF(sx * s.X * 0.32, s.Y * 0.1, -s.Z * 0.54 - 0.04), metal:Lerp(Color3.new(), 0.35))
		end
	end

	for _, side in { "Left", "Right" } do
		local out = if side == "Left" then -1 else 1
		local ua, la, hand = b[side .. "UpperArm"], b[side .. "LowerArm"], b[side .. "Hand"]
		local ul, ll, foot = b[side .. "UpperLeg"], b[side .. "LowerLeg"], b[side .. "Foot"]
		if ul then
			local s = ul.size
			add(ul, "Seitenstreifen", V3(0.08, s.Y * 0.62, s.Z * 0.3), CF(out * s.X / 2, 0, 0), accent)
		end
		if ua then
			band(ua, "Armband", side .. "Shoulder", side .. "Elbow", -0.05, 0.16, 1.06, accent)
		end
		if la then
			band(la, "Aermelbund", side .. "Elbow", side .. "Wrist", -0.2, 0.2, 1.08, rubber)
			if side == "Left" then
				local axis, len, tilted = limb(la, "LeftElbow", "LeftWrist")
				local r = if tilted then math.min(la.size.X, la.size.Z) * 0.45 else la.size.X * 0.54
				local at = axis * CF(-r - 0.03, -0.2 * (if tilted then len else la.size.Y), 0)
				add(la, "Tauchuhr", V3(0.12, 0.36, 0.36), at, metal, { shape = Enum.PartType.Cylinder })
				add(la, "TauchuhrGlas", V3(0.06, 0.26, 0.26), at * CF(-0.06, 0, 0), suit.glass, { shape = Enum.PartType.Cylinder, material = Enum.Material.Neon })
			end
		end
		if hand and part(character, side .. "Hand") == nil then
			add(hand, "Handschuh", hand.size * V3(1.08, 1.04, 1.08), CF(), rubber) -- nur R6; bei R15 wird die Hand gefärbt
		end
		if ll then
			add(ll, "Knieschoner", V3(ll.size.X * 0.7, ll.size.Y * 0.26, 0.18), CF(0, ll.size.Y * 0.32, -ll.size.Z / 2 - 0.05), rubber)
			add(ll, "Beinbund", V3(ll.size.X * 1.06, ll.size.Y * 0.1, ll.size.Z * 1.06), CF(0, ll.size.Y * 0.08, 0), accent)
		end
		if foot then
			local s = foot.size
			local floor = -s.Y / 2
			local toe = -s.Z / 2
			add(foot, "FlosseSchuh", V3(s.X * 1.1, s.Y * 0.74, s.Z * 1.08), CF(0, -s.Y * 0.12, 0), rubber, { shadow = true })
			-- Blatt: drei Stücke, nach vorne breiter, leicht nach aussen gedreht
			local base = CF(0, floor + 0.1, toe) * ANG(0.05, -out * 0.14, 0)
			add(foot, "FlosseBlatt", V3(s.X * 1.15, 0.16, 0.5), base * CF(0, 0.03, -0.2), accent, { shadow = true })
			add(foot, "FlosseBlatt", V3(s.X * 1.32, 0.12, 0.5), base * CF(0, 0.01, -0.62), accent, { shadow = true })
			add(foot, "FlosseBlatt", V3(s.X * 1.5, 0.09, 0.42), base * CF(0, 0, -1.02), accent, { shadow = true })
			for _, x in { -0.5, 0, 0.5 } do
				add(foot, "FlosseRippe", V3(0.09, 0.2, 1.1), base * CF(x * s.X * 1.05, 0.03, -0.62) * ANG(0, -x * 0.22, 0), rubber)
			end
		end
	end
	model.Parent = character
	return model
end

--- Zieht den Anzug an. Rückgabe: Funktion, die alles genau zurücksetzt.
function Anzug.wear(character: Model, suit: any, accent: Color3): () -> ()
	local undo: { () -> () } = {}
	local function set(inst: Instance, prop: string, value: any)
		local before = (inst :: any)[prop]
		if before ~= value then
			(inst :: any)[prop] = value
			table.insert(undo, function()
				if inst:IsDescendantOf(workspace) then
					(inst :: any)[prop] = before
				end
			end)
		end
	end
	local function remove()
		for i = #undo, 1, -1 do
			pcall(undo[i])
		end
		table.clear(undo)
	end

	local ok, err = pcall(function()
		for _, d in character:GetChildren() do
			if d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") then
				d.Parent = nil
				table.insert(undo, function()
					if character.Parent then
						d.Parent = character
					else
						d:Destroy()
					end
				end)
			elseif d:IsA("BodyColors") then
				for _, prop in { "TorsoColor3", "LeftArmColor3", "RightArmColor3", "LeftLegColor3", "RightLegColor3" } do
					set(d, prop, suit.body)
				end
			elseif d:IsA("Accessory") and HIDE[d.AccessoryType] then
				for _, p in d:GetDescendants() do
					if p:IsA("BasePart") then
						set(p, "Transparency", 1)
					elseif p:IsA("ParticleEmitter") or p:IsA("Trail") or p:IsA("Beam") or p:IsA("Light") then
						set(p, "Enabled", false)
					end
				end
			end
		end
		for _, p in character:GetChildren() do
			if p:IsA("BasePart") and p.Name ~= "Head" and p.Name ~= "HumanoidRootPart" then
				set(p, "Color", if string.sub(p.Name, -4) == "Hand" then suit.rubber else suit.body)
				if p:IsA("MeshPart") and p.TextureID ~= "" then
					set(p, "TextureID", "")
				end
			end
		end
		local model = build(character, suit, accent)
		table.insert(undo, function()
			model:Destroy()
		end)
	end)
	if not ok then
		warn(`[SeaSuit] Anzug nicht gebaut: {err}`)
		remove()
	end
	return remove
end

return Anzug
