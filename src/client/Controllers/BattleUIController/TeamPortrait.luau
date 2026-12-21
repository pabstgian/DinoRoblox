--!nonstrict
-- One static camera per team. The lead rises above the two flanks, with the
-- arena's own avatar in front. All parts live under the VS screen.
local Anim = require(script.Parent.Anim)
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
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

-- Use the same idle as the character's Animate script, on a private rig.
local function playerIdle(model, unit)
	local owner = unit.userId and Players:GetPlayerByUserId(unit.userId)
	local character = owner and owner.Character
	local animate = character and character:FindFirstChild("Animate")
	local idle = animate and animate:FindFirstChild("idle")
	local clip = idle and idle:FindFirstChildWhichIsA("Animation")
	local body = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not (clip and body and root) then return false end
	body.EvaluateStateMachine = false
	local animator = body:FindFirstChildOfClass("Animator") or Instance.new("Animator",body)
	local track = animator:LoadAnimation(clip)
	track.Looped = true
	track:Play(.12)
	for _,part in model:GetDescendants() do
		if part:IsA("BasePart") then part.Anchored = part == root end
	end
	return true
end

local function animate(view, step)
	local start = os.clock()
	local connection = RunService.PreRender:Connect(function()
		step(os.clock()-start)
	end)
	view.Destroying:Once(function() connection:Disconnect() end)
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
	local world = Instance.new("WorldModel")
	world.Name = "Team"
	world.Parent = view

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
		model.Parent = if avatar and unit.trainerId then view else world
		if avatar then
			local radius = span * math.min(.21, .29 * aspect)
			local dy = Vector3.yAxis * span
			disk(view, target - dy * .026, radius, span * .035, INK)
			disk(view, target - dy * .014, radius * 1.01, span * .011, accent)
			disk(view, target - dy * .005, radius * .98, span * .01, INK:Lerp(accent, .32))
			disk(view, target, radius * .86, span * .006, INK:Lerp(accent, .15))
			disk(view, target + dy * .004, radius * .48, span * .003, INK, .15)
		else
			Anim.play(model, "Idle", {fadeIn = .08})
		end
	end

	local function showAvatar()
		local record = arena and arena.avatars and arena.avatars[unit.ref]
		local copy = record and record.model:Clone()
		if not copy and unit.trainerId then copy = TrainerRig.build(unit.trainerId) end
		if not copy then return end
		place(copy, .5, .89, .49, .42, 46, 19, true)
		if unit.trainerId then
			local pose = TrainerRig.animator(copy, unit.trainerId)
			animate(view,function(t) pose(t,0,0) end)
		else
			local ok, playing = pcall(playerIdle,copy,unit)
			if not ok or not playing then
				-- Block avatars (bots or unavailable players) have no animation rig.
				local base = copy:GetPivot()
				local feet = CFrame.new(0,-copy:GetExtentsSize().Y*.5,0)
				animate(view,function(t)
					copy:PivotTo(base * feet * CFrame.Angles(.025*math.sin(t*3),.055*math.sin(t*2),0) * feet:Inverse())
				end)
			end
		end
	end

	if unit.trainerId then
		TrainerRig.whenReady(view, showAvatar, unit.trainerId)
	else
		showAvatar()
	end

	task.defer(function()
		local count = math.min(#unit.dinos, 3)
		for i = 1, count do
			if not view.Parent then return end
			local dino = unit.dinos[i]
			-- Raid- und Weihnachts-Bosse mit ihrem eigenen Aussehen statt dem gewöhnlichen Dino
			local bossId = type(dino.boss) == "table" and dino.boss.id
			local ok, model = false, nil
			if bossId then
				ok, model = pcall(function() return require(script.Parent.Parent.Parent.Raids.Boss).build(bossId, 10) end)
			end
			if not ok then
				ok, model = pcall(DinoBuilder.build, dino.id, {
					variant = dino.variant, fossil = dino.fossil, detail = "low",
					scale = 1, animated = true, anchored = true, castShadow = false,
				})
			end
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
