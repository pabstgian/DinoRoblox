--!strict
-- The server builds two official Roblox R15 character templates. Only
-- clothes and team props use primitives. All seats animate the real rig.
local Storage = game:GetService("ReplicatedStorage")
local Fan = {}
Fan.__index = Fan

local V = Vector3.new
local cf = CFrame.new
local rotate = CFrame.Angles
local sin = math.sin
local ink = Color3.fromRGB(32, 33, 48)
local cream = Color3.fromRGB(255, 246, 207)
local gold = Color3.fromRGB(254, 183, 56)
local shapes = { Ball = Enum.PartType.Ball, Cylinder = Enum.PartType.Cylinder, Block = Enum.PartType.Block }

local function part(parent: Instance, name: string, at: CFrame, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = at
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.CastShadow = false
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.Massless = true
	p.Parent = parent
	return p
end

local function joint(name: string, a: BasePart, b: Part, offset: Vector3): AnimationConstraint
	local base = Instance.new("Attachment")
	base.Name = name .. "RigAttachment"
	base.Position = offset
	base.Parent = a
	local endPoint = Instance.new("Attachment")
	endPoint.Name = base.Name
	endPoint.Position = b.CFrame:PointToObjectSpace(a.CFrame * offset)
	endPoint.Parent = b
	local link = Instance.new("AnimationConstraint")
	link.Name = name
	link.Attachment0 = base
	link.Attachment1 = endPoint
	link.IsKinematic = true
	link.Parent = b
	return link
end

local function fixed(a: BasePart, name: string, offset: CFrame, size: Vector3, color: Color3): Part
	local b = part(a, name, a.CFrame * offset, size, color)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = a
	weld.Part1 = b
	weld.Parent = b
	return b
end

local function decal(p: Part, name: string, texture: string)
	local image = Instance.new("Decal")
	image.Name = name
	image.Face = Enum.NormalId.Front
	image.Texture = texture
	image.Parent = p
end

-- The club crest has a gold-edged diamond behind a square portrait or
-- three ivory claw marks. Both designs read without a floating UI.
local function supporterGear(hand: BasePart, kind: string, team: Color3, userId: number, s: number, lite: boolean, tint: {[BasePart]: string})
	local banner = kind == "Banner"
	local flag = kind == "Flag"
	local function pos(x: number, y: number, z: number)
		return cf(x*s, y*s, z*s)
	end
	local size = if banner then V(4.12, 1.48, .11) elseif flag then V(2.74, 1.88, .1) else V(1.72, 1.72, .13)
	local shift = if banner then V(-1.38, .66, -.26) elseif flag then V(-1.37, 2.26, 0) else V(0, .38, -.43)
	local cloth = part(hand, kind, hand.CFrame * cf(shift*s), size*s, team)
	tint[cloth] = "team"
	local grip = joint("Grip", hand, cloth, Vector3.zero)
	if flag then
		fixed(cloth, "Staff", pos(1.37, -.92, 0), V(.11, 4.08, .11)*s, ink)
		fixed(cloth, "Finial", pos(1.37, 1.16, 0), V(.22, .22, .22)*s, gold).Shape = Enum.PartType.Ball
	elseif banner then
		for _, side in {-1, 1} do
			fixed(cloth, "EndStripe", pos(side*1.76, 0, -.058), V(.21, 1.49, .04)*s, cream)
		end
	end
	for _, side in {-1, 1} do
		fixed(cloth, "Binding", pos(0, side*size.Y/2, 0), V(size.X, .095, .14)*s, gold)
	end
	local badge = if banner then 1.04 elseif flag then 1.28 else 1.18
	fixed(cloth, "ClubCrest", pos(0, 0, -.09) * rotate(0, 0, math.pi/4), V(badge,badge,.07)*s, ink)
	if userId > 0 then
		local photo = fixed(cloth, "Portrait", pos(0, 0, -.14), V(badge, badge, .05)*s, cream)
		decal(photo, "PlayerHeadshot", `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150`)
	else
		for i = -1, 1 do
			fixed(cloth, "Claw", pos(.27*i, 0, -.14) * rotate(0, 0, -.3), V(.14, badge*(if i == 0 then .94 else .6), .05)*s, cream)
		end
	end
	if flag and not lite then
		local flap = part(cloth, "Fly", cloth.CFrame * pos(-1.79, 0, 0), V(.85, 1.87, .09)*s, team)
		tint[flap] = "team"
		fixed(flap, "Edge", pos(-.32, 0, -.05), V(.14, 1.87, .045)*s, cream)
		return grip, joint("Flutter", cloth, flap, V(-1.37, 0, 0)*s)
	end
	return grip, nil
end

-- New and classic Roblox avatars expose the same anatomical joints via
-- AnimationConstraint and Motor6D respectively. Resolve by connected limb.
local hinges = {
	LowerTorso="Root", UpperTorso="Waist", Head="Neck",
	LeftUpperArm="LeftShoulder", LeftLowerArm="LeftElbow", LeftHand="LeftWrist",
	RightUpperArm="RightShoulder", RightLowerArm="RightElbow", RightHand="RightWrist",
	LeftUpperLeg="LeftHip", LeftLowerLeg="LeftKnee", LeftFoot="LeftAnkle",
	RightUpperLeg="RightHip", RightLowerLeg="RightKnee", RightFoot="RightAnkle",
} :: {[string]:string}
local function skeleton(model: Model): {[string]:any}?
	local joints: {[string]:any} = {}
	for _, part in model:GetDescendants() do
		local limb
		if part:IsA("Motor6D") then
			limb = part.Part1
		elseif part:IsA("AnimationConstraint") and part.Attachment1 then
			limb = part.Attachment1.Parent
		end
		if limb and hinges[limb.Name] then joints[hinges[limb.Name]] = part end
	end
	for name, key in hinges do
		local mesh = model:FindFirstChild(name)
		if not joints[key] or not mesh or not mesh:IsA("BasePart") then return nil end
		if mesh:IsA("MeshPart") then
			if mesh.MeshId == "" then return nil end
		elseif name == "Head" then
			local head = mesh:FindFirstChildOfClass("SpecialMesh")
			if not head or head.MeshId == "" or head.TextureId == "" then return nil end
		else
			return nil
		end
	end
	return joints
end

-- 22.12.2026 (Meldung des Nutzers: Kampf ruckelt): Aus 225 Objekten je Figur werden rund 60. Es bleiben Körperteile, Gelenke,
-- ihre Attachments und die Gesichtssteuerung. Humanoid, Skalierungs-Werte, Kleider-Hüllen und Zusatz-Gelenke braucht
-- ein Zuschauer nicht, er sieht ohne sie gleich aus.
local function strip(model: Model)
	local keep: {[Instance]: boolean} = {}
	for _, d in model:GetDescendants() do
		local ends: {Instance?} = {}
		if d:IsA("AnimationConstraint") then ends = {d.Attachment0 :: Instance?, d.Attachment1 :: Instance?} end
		for _, start in ends do
			local at: Instance? = start
			while at and at ~= model do
				keep[at] = true
				at = at.Parent
			end
		end
	end
	for _, d in model:GetDescendants() do
		if d.Parent and (d:IsA("ValueBase") or d:IsA("WrapTarget") or d:IsA("BallSocketConstraint")
			or d:IsA("NoCollisionConstraint") or d:IsA("Humanoid") or (d:IsA("Attachment") and not keep[d])) then
			d:Destroy()
		end
	end
end

-- Heights per unit of scale, measured once on the neutral pose of the template.
type Base = {model: Model, stand: number, sit: number, head: number}
local originals: {[string]:Base} = {}
local function sourceFor(female: boolean): Base?
	local name = if female then "Woman" else "Man"
	local ready = originals[name]
	if ready then return ready end
	local folder = Storage:FindFirstChild("ArenaSupporters")
	local rig = folder and folder:FindFirstChild(name)
	if rig and rig:IsA("Model") and rig:FindFirstChild("HumanoidRootPart") and rig:FindFirstChildOfClass("Humanoid") and skeleton(rig) then
		local model = rig:Clone()
		strip(model)
		local body = model :: any
		local unit = model:GetScale()
		local rootY = body.HumanoidRootPart.Position.Y
		local floorY = math.min(body.LeftFoot.Position.Y - body.LeftFoot.Size.Y/2, body.RightFoot.Position.Y - body.RightFoot.Size.Y/2)
		local hipY = body.LowerTorso.Position.Y - body.LowerTorso.Size.Y/2
		local made: Base = {
			model = model,
			stand = (rootY - floorY)/unit,
			sit = (rootY - hipY)/unit + .18,
			head = (body.Head.Position.Y - rootY)/unit,
		}
		originals[name] = made
		return made
	end
	return nil
end

-- Wardrobe was authored on neutral limb dimensions. Scaling each local
-- offset with its own carrier keeps the fitted Woman and Man silhouettes.
local sizes = {
	Head = V(1.46,1.26,1.28), UpperTorso = V(2,1.6,1),
	LeftUpperArm = V(.77,1.02,.88), RightUpperArm = V(.77,1.02,.88),
} :: {[string]:Vector3}

function Fan.new(parent: Instance, base: CFrame, scale: number, outfit: any, team: Color3, userId: number, gear: string, seed: number, lite: boolean?)
	local source = sourceFor(outfit.female)
	if not source then return nil end
	local model = source.model:Clone()
	local tint: {[BasePart]: string} = {}
	local body = model :: any
	local root: BasePart = body.HumanoidRootPart
	local joints = skeleton(model)
	if not joints then model:Destroy() return nil end
	model.Name = outfit.name
	model:SetAttribute("RigType", "R15")
	model:SetAttribute("Gear", gear)
	model.PrimaryPart = root
	model:ScaleTo(scale)
	local face = body.Head:FindFirstChildWhichIsA("FaceControls",true)
	local shirt = outfit.shirt:Lerp(team,.25)
	for limb in hinges do
		local b: BasePart = body[limb]
		if limb == "UpperTorso" or limb:find("UpperArm") then tint[b] = "shirt" end
		b.Color = if limb == "Head" or limb:find("Hand") or limb:find("LowerArm") then outfit.skin
			elseif limb == "UpperTorso" or limb:find("UpperArm") then shirt
			elseif limb:find("Foot") then ink else outfit.pants
	end
	for i, item in outfit.pieces do
		local target: BasePart = body[item[1]]
		if item[1]:find("UpperArm") or item[1]:find("LowerArm") then
			-- Use the actual curved sleeve instead of covering it with a cuboid.
			target.Color = if item[1]:find("UpperArm") then team else outfit.shirt
			tint[target] = if item[1]:find("UpperArm") then "team" else nil
			continue
		end
		if lite and i > 4 then continue end
		local fit = target.Size / sizes[item[1]]
		local offset, size = item[2], item[3]
		if item[1] == "UpperTorso" then
			if outfit.name:match("^Circuit") and (size.Y > 1 or math.abs(size.Z - .139) < .001) then
				offset = cf(offset.Position) * rotate(0,0,math.rad(if outfit.female then -27 else -34))
				if size.Y > 1 then
					local length = if size.Y > 1.8 then (if outfit.female then 1.46 else 1.7)
						else (if outfit.female then 1.10 else 1.22)
					size = V(size.X,length,size.Z)
				end
			elseif outfit.name:match("^Expedition") and offset.Position.Y > 0 then
				offset = cf(0,-.09,0) * offset
			end
		end
		local color = if item[4] == "team" then team elseif type(item[4]) == "string" then outfit[item[4]] else item[4]
		local piece = fixed(target, "Kit"..i, cf(offset.Position*fit)*offset.Rotation, size*fit, color)
		piece.Shape = shapes[item[5]] or Enum.PartType.Block
		if item[4] == "team" then tint[piece] = "team" end
	end
	if gear ~= "None" then
		local grip, flutter = supporterGear(body.RightHand, gear, team, userId, scale, lite == true, tint)
		joints.Grip = grip
		if flutter then joints.Flutter = flutter end
	end
	-- The two bundles have different elbow spacing. Turn the shoulders
	-- toward the midline far enough for the palms to meet on the beat.
	local left = body.LeftUpperArm:FindFirstChild("LeftElbowRigAttachment")
	local right = body.RightUpperArm:FindFirstChild("RightElbowRigAttachment")
	local span = if left and right then (right.WorldPosition-left.WorldPosition).Magnitude/(2*scale) else 1.25
	local self = setmetatable({
		clapTurn = math.clamp(.85*(span-1.25)+.30, .26, .53),
		model = model, base = base, scale = scale, joints = joints, gear = gear,
		seated = false, face = face, headY = 0, phase = 0, speed = 3.4, style = 0,
		source = source, tint = tint, shirt = outfit.shirt,
		portrait = model:FindFirstChild("PlayerHeadshot", true),
	}, Fan)
	self:place(base, scale, team, userId, seed)
	model.Parent = parent
	return self
end

-- 22.12.2026: Setzt eine fertige Figur auf einen (anderen) Platz, mit Teamfarbe, Bild, Grösse und Haltung. Beim Wechsel
-- Schaukampf <-> Kampf zieht das Publikum so nur um, statt gelöscht und neu gebaut zu werden (Crowd.destroy / Crowd.step).
function Fan:place(base: CFrame, scale: number, team: Color3, userId: number, seed: number)
	local model: Model, joints, source = self.model, self.joints, self.source
	local seated = self.gear == "None" and seed%3 ~= 0
	-- Skalieren ist das einzig Teure am Umziehen: ähnliche Grösse behalten, die Plätze sind ohnehin zufällig gross.
	local current = model:GetScale()
	if math.abs(current - scale) > .2 then model:ScaleTo(scale) else scale = current end
	local lift = (if seated then source.sit else source.stand)*scale
	model:PivotTo(base * cf(0, lift, if seated then -.25*scale else 0))
	for _, side in {"Right","Left"} do
		joints[side.."Hip"].Transform = if seated then rotate(math.pi*.49,0,0) else CFrame.identity
		joints[side.."Knee"].Transform = if seated then rotate(-math.pi*.48,0,0) else CFrame.identity
	end
	if self.team ~= team then
		self.team = team
		model:SetAttribute("TeamColor", team)
		local shirt = self.shirt:Lerp(team,.25)
		for piece, kind in self.tint do piece.Color = if kind == "team" then team else shirt end
	end
	if self.portrait and self.userId ~= userId then
		self.portrait.Texture = `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150`
	end
	self.userId = userId
	self.base, self.scale, self.seated = base, scale, seated
	self.headY = source.head*scale + lift
	self.phase = (seed*.618034 % 1)*math.pi*2
	self.speed = 3.4 + seed%11*.11
	self.style = seed%4
end

-- Sample all movement from the same clock as the exhibition. The grip
-- compensates for the wrist's rotation so the emblem stays right-side up.
function Fan:step(now: number, intensity: number, focus: Vector3, reaction: number, near: boolean?)
	local j = self.joints
	local t = now*self.speed + self.phase
	local sway = sin(t)
	local pulse = sin(t*1.62 + self.phase)
	local heat = math.clamp(intensity*.75 + reaction, 0, 1)
	local energy = heat*(.68 + .32*sin(t*.42))
	local jump = math.max(0, pulse)^2 * (.15*energy + .45*reaction)
	local rel = self.base:PointToObjectSpace(focus) - V(0, self.headY, 0)
	local yaw = math.clamp(math.atan2(-rel.X, -rel.Z), -.85, .85)
	local pitch = math.clamp(math.atan2(rel.Y, math.sqrt(rel.X^2+rel.Z^2)), -.43, .35)
	j.Root.Transform = cf(0, if self.seated then 0 else jump*self.scale, 0)
	if self.face and near ~= false then -- 22.12.2026: Mund nur in der Nähe, von weitem sieht man ihn nicht
		self.face.JawDrop = math.clamp(.07 + energy*(.44 + .28*pulse) + .3*reaction,0,1)
	end
	j.Waist.Transform = rotate(-.12 + .05*pulse + .12*reaction, yaw*.32, sway*(.035 + .08*heat))
	j.Neck.Transform = rotate(pitch + .1 + .075*pulse*heat, .68*yaw, -.04*sway)

	local banner = self.gear == "Banner"
	local clap = self.gear == "None" and self.style == 0
	for i, side in {"Left", "Right"} do
		local sign = i*2-3
		local carrying = i == 2 and self.gear ~= "None"
		local beat = sin(t*1.45 + sign*.56)
		local shoulder, elbow
		if clap then
			shoulder = rotate(0, sign*self.clapTurn, 0) * rotate(.98 + .2*energy, 0, 0)
			elbow = rotate(-.98-.2*energy, 0, 0)*rotate(0, sign*(.6 + .46*pulse), 0)*rotate(1.93, 0, 0)
		elseif banner then
			shoulder = rotate(2.18 + .28*heat + .16*sway, 0, 0)
			elbow = rotate(.45 + .11*sway, 0, 0)
		else
			-- Raise the flag clear of the face even during quiet passages.
			local lift = if self.gear == "Flag" and carrying then 1.86 + .27*energy
				elseif carrying then 1.03 + .63*energy
				elseif self.style == 1 and i == 1 then .32 + .39*heat
				else .22 + 1.86*energy
			shoulder = rotate(lift + .29*beat, 0, sign*(.18 + .25*heat))
			elbow = rotate(.66 + .34*beat + .26*heat, 0, 0)
		end
		j[side.."Shoulder"].Transform = shoulder
		j[side.."Elbow"].Transform = elbow
		if carrying then
			local wave = if banner then CFrame.identity else rotate(.04, .12*sway, (.12 + .26*heat)*sway)
			j.Grip.Transform = (shoulder*elbow):Inverse()*wave
			if j.Flutter then j.Flutter.Transform = rotate(0, sin(2*t)*(.38 + .32*heat), 0) end
		end
	end
end

function Fan:destroy()
	self.model:Destroy()
end

return Fan
