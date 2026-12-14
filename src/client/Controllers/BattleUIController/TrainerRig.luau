--!nonstrict
-- One Roblox-created R15 template per client. No catalog requests in the battle event loop.
local Players = game:GetService("Players")
local wardrobe = require(script.Parent.Wardrobe)
local rivals = require(script.Parent.Rivals)
local Rig = {}
local template
local ready = Instance.new("BindableEvent")
local loading = false

local function warm()
	if loading or template then return end
	loading = true
	task.spawn(function()
		local description = Instance.new("HumanoidDescription")
		local ok, model = pcall(function()
			return Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
		end)
		description:Destroy()
		loading = false
		if not ok then
			warn("Trainer R15:", model)
			return
		end
		model.Humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		model.Humanoid.EvaluateStateMachine = false
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") then
				item.Anchored = true
				item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
			elseif item:IsA("BaseScript") or item:IsA("BodyColors") then
				item:Destroy()
			end
		end
		template = model
		ready:Fire()
	end)
end

function Rig.whenReady(parent, callback)
	if template then callback() return end
	local conn = ready.Event:Once(function()
		if parent.Parent then callback() end
	end)
	parent.Destroying:Once(function() conn:Disconnect() end)
	warm()
end

local function bodyTone(name)
	if name == "Head" or name:find("Hand") then return "skin" end
	if name == "UpperTorso" or name:find("UpperArm") then return "coat" end
	if name:find("LowerArm") then return "accent" end
	return "dark"
end

function Rig.build(id)
	local style = rivals[id]
	if not template or not style then return nil end
	local model = template:Clone()
	model.Name = id
	for _, body in model:GetChildren() do
		if body:IsA("BasePart") then body.Color = style.colors[bodyTone(body.Name)] end
	end
	local controls = model.Head:FindFirstChildWhichIsA("FaceControls")
	if controls then
		controls.LeftBrowLowerer = .78
		controls.RightBrowLowerer = .54
		controls.LeftLipCornerPuller = .75
	end
	for _, layer in style.layers do
		for _, data in wardrobe[layer] do
			local part = Instance.new("Part")
			part.Name = layer
			part.Anchored = true
			part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
			part.Color = style.colors[data[2]]
			part.Material = if data[2] == "gem" then Enum.Material.Neon else Enum.Material.SmoothPlastic
			part.Size = Vector3.new(data[4],data[5],data[6])
			if data[3] == "round" then
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Parent = part
			end
			local body = model[data[1]]
			part.CFrame = body.CFrame * CFrame.new(table.unpack(data,7,18))
			part.Parent = body
		end
	end
	return model
end

-- Kinematic posing from the live rig's attachment centres. Works with both joint generations
-- and with frozen parts in a ViewportFrame, where there is no physics step.
local function link(a,b,joint)
	local attach = a:FindFirstChild(joint.."RigAttachment")
	local pivot = attach and attach.WorldCFrame or b.CFrame
	local from, to = a.CFrame:ToObjectSpace(pivot), pivot:ToObjectSpace(b.CFrame)
	local gear = {}
	for _, p in b:GetChildren() do
		if p:IsA("BasePart") then gear[p] = b.CFrame:ToObjectSpace(p.CFrame) end
	end
	return function(x,y,z)
		local cf = a.CFrame * from * CFrame.Angles(math.rad(x),math.rad(y),math.rad(z)) * to
		b.CFrame = cf
		for p, localCF in gear do p.CFrame = cf * localCF end
	end
end

function Rig.animator(m,id)
	local shot = rivals[id].shot
	local waist = link(m.LowerTorso,m.UpperTorso,"Waist")
	local neck = link(m.UpperTorso,m.Head,"Neck")
	local arms = {}
	for i, side in {"Left","Right"} do
		local up, low = m[side.."UpperArm"], m[side.."LowerArm"]
		arms[i] = {link(m.UpperTorso,up,side.."Shoulder"), link(up,low,side.."Elbow"), link(low,m[side.."Hand"],side.."Wrist")}
	end
	local face = m.Head:FindFirstChildWhichIsA("FaceControls")
	return function(t,wind,send)
		local breath = math.sin(t*3)
		local turn = shot[7]*(.26 - wind + send)
		waist(2*breath + 10*wind - 12*send,turn,3*wind)
		neck(-3*breath - 12*wind + 9*send,-turn*.77,-6+9*send)
		for i, chain in arms do
			local sign = i*2-3
			local main = (shot[1] < 0) == (i == 2)
			local lift = main and shot[4] or 24
			chain[1](8+breath*3+wind*(main and 37 or 56)+send*(lift-8),0,
				sign*(12+wind*16+send*(main and shot[5] or 23)))
			chain[2](19+wind*69+send*((main and shot[6] or 38)-19),0,0)
			chain[3](0,0,0)
		end
		if face then face.JawDrop = .52*send end
	end
end

function Rig.portrait(parent,id)
	local style = rivals[id]
	parent.BackgroundColor3 = style.colors.accent
	local viewport = Instance.new("ViewportFrame")
	viewport.Size = UDim2.fromScale(1,1)
	viewport.ZIndex = parent.ZIndex+1
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(202,193,201)
	viewport.LightDirection = Vector3.new(-1,-1,1)
	viewport.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1,0)
	corner.Parent = viewport
	Rig.whenReady(viewport,function()
		local m = Rig.build(id)
		m:PivotTo(CFrame.identity)
		m.Parent = viewport
		local camera = Instance.new("Camera")
		camera.FieldOfView = 32
		camera.CFrame = CFrame.lookAt(Vector3.new(-1,1.9,-4.35),m.Head.Position)
		camera.Parent = viewport
		viewport.CurrentCamera = camera
	end)
end

warm()
return Rig
