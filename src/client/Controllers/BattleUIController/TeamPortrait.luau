--!nonstrict
-- One static camera per team. The lead rises above the two flanks, with the
-- arena's own avatar in front. All parts live under the VS screen.
local Util = require(script.Parent.Util)
local TrainerRig = require(script.Parent.TrainerRig)
local DinoBuilder = Util.loadShared("Modules", "DinoBuilder")

local TeamPortrait = {}
local FIELD = 12
local HEIGHT = 2 * math.tan(math.rad(FIELD / 2))
local VIEW = CFrame.Angles(math.rad(-9), 0, 0)
local INK = Color3.fromHex("161628")

local function disk(parent, center, radius, height, color, transparency)
	local part = Instance.new("Part")
	part.Name = "Plinth"
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(height, radius * 2, radius * 2)
	part.CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.pi / 2)
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.Transparency = transparency or 0
	part.Anchored = true
	part.CanCollide = false
	part.Parent = parent
end

-- Get the silhouette after turning the model. Using the rig's unrotated box
-- leaves large gaps for the long-tailed species and oversized accessories.
local function bounds(model)
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local cf, r = part.CFrame, part.Size * .5
			local extent = cf.RightVector:Abs() * r.X + cf.UpVector:Abs() * r.Y + cf.LookVector:Abs() * r.Z
			lo = lo:Min(cf.Position - extent)
			hi = hi:Max(cf.Position + extent)
		end
	end
	return Vector3.new((lo.X + hi.X) / 2, lo.Y, 0), hi - lo
end

-- A frozen character may be mid-stride or looking away. Pose the copy using
-- its own scaled rig attachments, keeping accessories relative to their body part.
local function stand(model, sign)
	if not model:FindFirstChild("UpperTorso") then return end
	local gear = {}
	for _, child in model:GetChildren() do
		if not child:IsA("Accessory") then continue end
		local handle = child:FindFirstChild("Handle")
		local weld = handle and handle:FindFirstChild("AccessoryWeld")
		local rigid = handle and handle:FindFirstChildWhichIsA("RigidConstraint")
		local body = weld and weld.Part1
		if rigid and rigid.Attachment0 and rigid.Attachment1 then
			body = if rigid.Attachment0.Parent == handle then rigid.Attachment1.Parent else rigid.Attachment0.Parent
		end
		if body and body:IsA("BasePart") then
			gear[handle] = {body, body.CFrame:ToObjectSpace(handle.CFrame)}
		end
	end
	local function joint(a, b, name, pitch, yaw, roll)
		local from, to = model:FindFirstChild(a), model:FindFirstChild(b)
		local first = from and from:FindFirstChild(name.."RigAttachment")
		local second = to and to:FindFirstChild(name.."RigAttachment")
		if not first or not second then return end
		to.CFrame = first.WorldCFrame * CFrame.Angles(math.rad(pitch),math.rad(yaw),math.rad(roll)) * second.CFrame:Inverse()
	end
	joint("HumanoidRootPart","LowerTorso","Root",0,0,0)
	joint("LowerTorso","UpperTorso","Waist",-3,-sign*6,0)
	joint("UpperTorso","Head","Neck",-2,sign*8,0)
	for _,side in {"Left","Right"} do
		local dir = if side == "Left" then -1 else 1
		local lead = dir == sign
		joint("LowerTorso",side.."UpperLeg",side.."Hip",0,0,dir*5)
		joint(side.."UpperLeg",side.."LowerLeg",side.."Knee",0,0,0)
		joint(side.."LowerLeg",side.."Foot",side.."Ankle",0,-dir*6,-dir*5)
		joint("UpperTorso",side.."UpperArm",side.."Shoulder",if lead then 12 else -9,0,dir*15)
		joint(side.."UpperArm",side.."LowerArm",side.."Elbow",if lead then 28 else 13,0,0)
		joint(side.."LowerArm",side.."Hand",side.."Wrist",0,0,0)
	end
	for handle, item in gear do handle.CFrame = item[1].CFrame * item[2] end
end

function TeamPortrait.mount(parent, unit, mirrored, arena, accent)
	local sign = if mirrored then -1 else 1
	local view = Instance.new("ViewportFrame")
	view.Name = "TeamPortrait"
	view.Size = UDim2.fromScale(1, 1)
	view.ZIndex = parent.ZIndex
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(165, 164, 180)
	view.LightColor = Color3.fromRGB(255, 239, 209)
	view.LightDirection = Vector3.new(-sign * .65, -1, -.8)
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD
	camera.CFrame = VIEW
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = parent

	local function place(model, x, floor, width, height, depth, angle, avatar)
		local turn = CFrame.Angles(0, math.rad(180 + sign * angle), 0)
		model:PivotTo(turn)
		local bottom, size = bounds(model)
		if size.Y <= 0 then model:Destroy() return end
		local pixels = view.AbsoluteSize
		local aspect = if pixels.X > 0 and pixels.Y > 0 then math.min(pixels.X / pixels.Y, 1.55) else 1
		local span = HEIGHT * depth
		local scale = span * math.min(width * aspect / size.X, height / (size.Y + size.Z * .08))
		local target = VIEW * Vector3.new(sign * (x - .5) * aspect * span, (.5 - floor) * span, -depth)
		model:ScaleTo(model:GetScale() * scale)
		model:PivotTo(CFrame.new(target - bottom * scale) * turn)
		model.Parent = view
		if avatar then
			local radius = span * math.min(.21, .29 * aspect)
			local dy = Vector3.yAxis * span
			disk(view, target - dy * .026, radius, span * .035, INK)
			disk(view, target - dy * .014, radius * 1.01, span * .011, accent)
			disk(view, target - dy * .005, radius * .98, span * .01, INK:Lerp(accent, .32))
			disk(view, target, radius * .86, span * .006, INK:Lerp(accent, .15))
			disk(view, target + dy * .004, radius * .48, span * .003, INK, .15)
		else
			disk(view, target, math.min(size.X * scale * .32, span * .22), .025, INK, .48)
		end
	end

	local function showAvatar()
		local record = arena and arena.avatars and arena.avatars[unit.ref]
		local copy = record and record.model:Clone()
		if not copy and unit.trainerId then copy = TrainerRig.build(unit.trainerId) end
		if not copy then return end
		if unit.trainerId then
			local pose = TrainerRig.animator(copy, unit.trainerId)
			pose(.35, .18, .28)
		elseif unit.userId then
			stand(copy,sign)
		end
		place(copy, .5, .89, .49, .42, 46, 19, true)
	end

	if unit.trainerId then
		TrainerRig.whenReady(view, showAvatar)
	else
		showAvatar()
	end

	task.defer(function()
		local count = math.min(#unit.dinos, 3)
		for i = 1, count do
			if not view.Parent then return end
			local dino = unit.dinos[i]
			local ok, model = pcall(DinoBuilder.build, dino.id, {
				variant = dino.variant, fossil = dino.fossil, detail = "low",
				scale = 1, animated = false, anchored = true, castShadow = false,
			})
			if ok then
				if not view.Parent then model:Destroy() return end
				model:RemoveTag(DinoBuilder.Settings.tag)
				if count == 1 then
					place(model, .49, .64, .91, .59, 85, 44)
				elseif count == 2 then
					if i == 1 then place(model, .35, .55, .69, .49, 100, 38)
					else place(model, .69, .69, .56, .44, 72, 24) end
				elseif i == 1 then
					place(model, .49, .46, .73, .43, 116, 40)
				elseif i == 2 then
					place(model, .27, .68, .53, .39, 89, 29)
				else
					place(model, .74, .71, .48, .38, 68, 20)
				end
			else
				warn("[TeamPortrait]", model)
			end
			if i < count then task.wait() end
		end
	end)
	return view
end

return TeamPortrait
