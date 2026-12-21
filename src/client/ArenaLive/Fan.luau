--!strict
-- The crowd shares a single scheduler. Each R15 is an anchored, kinematic rig
-- with no Humanoid, Animator, physics contacts, connections or per-fan timers.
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

local function joint(name: string, a: Part, b: Part, offset: Vector3): AnimationConstraint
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

local function fixed(a: Part, name: string, offset: CFrame, size: Vector3, color: Color3): Part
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
local function supporterGear(hand: Part, kind: string, team: Color3, userId: number, s: number, lite: boolean)
	local banner = kind == "Banner"
	local flag = kind == "Flag"
	local function pos(x: number, y: number, z: number)
		return cf(x*s, y*s, z*s)
	end
	local size = if banner then V(4.12, 1.48, .11) elseif flag then V(2.74, 1.88, .1) else V(1.72, 1.72, .13)
	local shift = if banner then V(-1.38, .66, -.26) elseif flag then V(-1.37, 2.26, 0) else V(0, .38, -.43)
	local cloth = part(hand, kind, hand.CFrame * cf(shift*s), size*s, team)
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
		fixed(flap, "Edge", pos(-.32, 0, -.05), V(.14, 1.87, .045)*s, cream)
		return grip, joint("Flutter", cloth, flap, V(-1.37, 0, 0)*s)
	end
	return grip, nil
end

function Fan.new(parent: Instance, base: CFrame, scale: number, outfit: any, team: Color3, userId: number, gear: string, seed: number, lite: boolean?)
	local model = Instance.new("Model")
	model.Name = outfit.name
	model:SetAttribute("RigType", "R15")
	model:SetAttribute("Gear", gear)
	model:SetAttribute("TeamColor", team)
	local body: {[string]: Part} = {}
	local joints: {[string]: AnimationConstraint} = {}
	local function limb(name: string, at: Vector3, size: Vector3, color: Color3, from: string, hinge: string, pivot: Vector3)
		local b = part(model, name, base * cf(at*scale), size*scale, color)
		body[name] = b
		joints[hinge] = joint(hinge, body[from], b, pivot*scale)
	end

	local root = part(model, "HumanoidRootPart", base * cf(0, 2.715*scale, 0), V(1.8, 2, .85)*scale, ink)
	root.Anchored, root.Massless, root.Transparency = true, false, 1
	model.PrimaryPart = root
	body.HumanoidRootPart = root
	limb("LowerTorso", V(0,2.715,0), V(1.8,.55,.95), outfit.pants, "HumanoidRootPart", "Root", Vector3.zero)
	limb("UpperTorso", V(0,3.79,0), V(2,1.6,1), outfit.shirt, "LowerTorso", "Waist", V(0,.275,0))
	limb("Head", V(0,5.22,0), V(1.46,1.26,1.28), outfit.skin, "UpperTorso", "Neck", V(0,.8,0))
	decal(body.Head, "face", "rbxasset://textures/face.png")
	for i, side in {"Left", "Right"} do
		local sign = i*2-3
		local x = sign*1.38
		limb(side.."UpperArm", V(x,4.08,0), V(.77,1.02,.88), outfit.shirt, "UpperTorso", side.."Shoulder", V(x,.54,0))
		limb(side.."LowerArm", V(x,3.15,0), V(.73,.84,.8), outfit.skin, side.."UpperArm", side.."Elbow", V(0,-.51,0))
		limb(side.."Hand", V(x,2.505,0), V(.73,.45,.8), outfit.skin, side.."LowerArm", side.."Wrist", V(0,-.42,0))
		x = sign*.47
		limb(side.."UpperLeg", V(x,1.91,0), V(.88,1.06,.94), outfit.pants, "LowerTorso", side.."Hip", V(x,-.275,0))
		limb(side.."LowerLeg", V(x,.91,0), V(.84,.94,.9), outfit.pants, side.."UpperLeg", side.."Knee", V(0,-.53,0))
		limb(side.."Foot", V(x,.22,-.12), V(.9,.44,1.18), ink, side.."LowerLeg", side.."Ankle", V(0,-.47,0))
	end

	-- Blender objects are exported in each limb's local coordinates.
	for i, item in outfit.pieces do
		if lite and i > 4 then break end
		local localCF = item[2]
		local color = if item[4] == "team" then team elseif type(item[4]) == "string" then outfit[item[4]] else item[4]
		local piece = fixed(body[item[1]], "Kit"..i, cf(localCF.Position*scale)*localCF.Rotation, item[3]*scale, color)
		piece.Shape = shapes[item[5]] or Enum.PartType.Block
	end
	if gear ~= "None" then
		local grip, flutter = supporterGear(body.RightHand, gear, team, userId, scale, lite == true)
		joints.Grip = grip
		if flutter then joints.Flutter = flutter end
	end
	local self = setmetatable({
		model = model, base = base, scale = scale, joints = joints, gear = gear,
		phase = (seed*.618034 % 1)*math.pi*2,
		speed = 3.4 + seed%11*.11,
		style = seed%4,
	}, Fan)
	model.Parent = parent
	return self
end

-- Sample all movement from the same clock as the exhibition. The grip
-- compensates for the wrist's rotation so the emblem stays right-side up.
function Fan:step(now: number, intensity: number, focus: Vector3, reaction: number)
	local j = self.joints
	local t = now*self.speed + self.phase
	local sway = sin(t)
	local pulse = sin(t*1.62 + self.phase)
	local heat = math.clamp(intensity*.75 + reaction, 0, 1)
	local energy = heat*(.68 + .32*sin(t*.42))
	local jump = math.max(0, pulse)^2 * (.15*energy + .45*reaction)
	local rel = self.base:PointToObjectSpace(focus) - V(0, 5.22*self.scale, 0)
	local yaw = math.clamp(math.atan2(-rel.X, -rel.Z), -.85, .85)
	local pitch = math.clamp(math.atan2(rel.Y, math.sqrt(rel.X^2+rel.Z^2)), -.43, .35)
	j.Root.Transform = cf(0, jump*self.scale, 0)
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
			shoulder = rotate(.98 + .2*energy, sign*.1, 0)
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
