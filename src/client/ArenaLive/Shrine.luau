--!strict
-- Local landmark only. The raid menu attaches its prompt to Portal, and the
-- server independently checks membership and eligibility for every action.
local Shrine = {}

local v, cf, turn = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local ink = rgb(32, 27, 44)
local basalt = rgb(58, 48, 65)
local bronze = rgb(158, 77, 39)
local gold = rgb(246, 162, 57)
local bone = rgb(255, 223, 166)
local lava = rgb(255, 78, 17)
local amber = rgb(255, 186, 43)

local function lettering(board: Part)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "RaidSign"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(800, 270)
	gui.LightInfluence = 0
	gui.Brightness = 1.15
	gui.MaxDistance = 180
	gui.Parent = board

	local function line(name: string, value: string, top: number, height: number, color: Color3)
		local label = Instance.new("TextLabel")
		label.Name = name
		label.Text = value
		label.Position = UDim2.fromOffset(20, top)
		label.Size = UDim2.fromOffset(760, height)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.LuckiestGuy
		label.TextColor3 = color
		label.TextScaled = true
		label.TextStrokeColor3 = ink
		label.TextStrokeTransparency = 0
		label.Parent = gui
	end
	line("Title", "BOSS RAIDS", 12, 148, rgb(255, 246, 216))
	line("PartySize", "2–4 PLAYERS", 161, 95, amber)
end

local function embers(coals: Part)
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Embers"
	sparks.Texture = "rbxasset://textures/particles/SquareParticle.png"
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.Rate = 9
	sparks.Lifetime = NumberRange.new(.6, 1.45)
	sparks.Speed = NumberRange.new(1.2, 2.4)
	sparks.Acceleration = v(0, .6, 0)
	sparks.SpreadAngle = Vector2.new(15, 8)
	sparks.Size = NumberSequence.new(.14, .035)
	sparks.Color = ColorSequence.new(bone, lava)
	sparks.Rotation = NumberRange.new(0, 90)
	sparks.RotSpeed = NumberRange.new(-75, 75)
	sparks.LightEmission = .85
	sparks.Transparency = NumberSequence.new(.05, 1)
	sparks.Parent = coals
	local light = Instance.new("PointLight")
	light.Name = "Magma"
	light.Color = lava
	light.Brightness = 1.3
	light.Range = 6
	light.Shadows = false
	light.Parent = coals
end

function Shrine.new(terminal: BasePart): Model
	local model = Instance.new("Model")
	model.Name = "ArenaRaidShrine"
	-- In the clear strip between the canal and the first row of seats.
	local origin = terminal.CFrame * cf(13.48, -8.75, -17.25) * turn(0, math.rad(17), 0)
	local function block(name: string, where: CFrame, size: Vector3, tint: Color3, neon: boolean?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = origin * where
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.CastShadow = not neon
		p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Color = tint
		p.Parent = model
		return p
	end

	-- Stepped basalt dais with a hot seam, an inset mouth and gold lower jaw.
	block("Plinth", cf(0,.21,0), v(7.56,.52,4.4), ink)
	block("Seam", cf(0,.5,0), v(7.26,.12,4.14), lava, true)
	block("Jaw", cf(0,.77,0), v(7,.43,4), basalt)
	block("Gilt", cf(0,.82,-2), v(4.2,.16,.1), gold)
	block("Throat", cf(0,3.46,.92), v(5.5,5.28,1.32), rgb(72, 21, 32))
	block("Obsidian", cf(0,3.33,.18), v(4.17,4.56,.26), ink)
	embers(block("Coals", cf(0,1.04,-.91), v(3.62,.11,1.72), lava, true))

	-- A slashed, glowing mark recessed between the fangs.
	for n = -1, 1 do
		local h = if n == 0 then 2.62 else 1.91
		local slash = cf(n*.73,3.04,-.03)*turn(0,0,-.38)
		block("Claw", slash, v(.27,h,.18), lava, true)
		block("Core", slash*cf(-.04,.08,-.1), v(.09,h*.76,.04), amber, true)
	end

	-- A horned skull over the entrance. The angled brows and deep sockets
	-- keep the eyes readable even through the lobby's bright glass wall.
	block("Skull", cf(0,6.14,.05), v(5.54,2.38,3), basalt)
	block("Muzzle", cf(0,5.55,-1.34), v(3.62,1.14,1.3), bone)
	block("Bridge", cf(0,6.16,-1.37), v(1.24,.96,.9), bone)
	for _, side in {-1, 1} do
		local x = side*2.77
		block("Buttress", cf(x,3.42,0)*turn(0,0,side*.07), v(1.14,4.98,2.95), basalt)
		block("Vein", cf(side*2.28,3.06,-1.46)*turn(0,0,side*.07), v(.14,3.55,.15), lava, true)
		block("Cuff", cf(x,1.49,-.05), v(1.57,.86,3.37), ink)
		block("Gilt", cf(x,1.73,-.05), v(1.59,.14,3.4), gold)
		block("Cheek", cf(side*2.43,5.38,-.71)*turn(0,0,-side*.32), v(1.06,1.69,2.02), bone)
		block("Nostril", cf(side*.86,5.6,-2.02)*turn(0,0,side*.32), v(.35,.45,.09), ink)
		local eyes = cf(side*1.56,6.4,-1.53)*turn(0,0,side*.32)
		block("Socket", eyes, v(1.95,.91,.29), ink)
		block("Eye", eyes*cf(0,0,-.17), v(1.33,.33,.17), amber, true)
		block("Pupil", eyes*cf(0,0,-.27), v(.14,.31,.09), ink)
		block("Brow", eyes*cf(0,.47,-.08), v(2.12,.41,.66), bone)

		local function tooth(name: string, at: CFrame, width: number, height: number, down: boolean)
			local orientation = turn(0, side*math.pi/2, if down then math.pi else 0)
			local fang = block(name, at*orientation, v(.71,height,width), bone)
			fang.Shape = Enum.PartType.Wedge
		end
		tooth("Horn", cf(side*2.87,6.86,-.46)*turn(0,0,-side*.39), 1.06, 2.26, false)
		tooth("Fang", cf(side*1.56,4.33,-1.44)*turn(0,0,-side*.17), .65, 1.58, true)
		tooth("Tooth", cf(side*.54,4.7,-1.44), .49, .73, true)
		tooth("Tusk", cf(side*1.83,1.61,-1.47)*turn(0,0,side*.24), .62, 1.38, false)
	end

	block("SignBase", cf(0,7.58,.56), v(4.4,.82,1.28), bronze)
	block("SignTrim", cf(0,9.14,.14), v(7.86,2.86,.62), gold)
	local sign = block("Sign", cf(0,9.14,-.04), v(7.57,2.57,.52), ink)
	lettering(sign)
	local portal = block("Portal", CFrame.identity, Vector3.one, ink)
	-- Radius 5.7 here leaves a gap before the terminal's 14-stud prompt.
	portal.CFrame = terminal.CFrame * cf(14, -5.5, -21.4)
	portal.Transparency = 1
	portal.CastShadow = false
	model.PrimaryPart = portal
	model.Parent = workspace
	return model
end

return Shrine
