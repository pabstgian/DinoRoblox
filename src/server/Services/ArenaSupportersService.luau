--!strict
-- Build two shared R15 bases once per server. Clients clone and dress them locally.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ArenaSupportersService = {}

-- Roblox's Man (238) and Woman (239) bundle bodies and dynamic heads.
local bundles = {
	Man = {
		outfit = 131929496, head = 10725826963, headMesh = "89297914626022", torso = 86500008,
		leftArm = 86500054, rightArm = 86500036, leftLeg = 86500064, rightLeg = 86500078,
	},
	Woman = {
		outfit = 131929497, head = 10725626210, headMesh = "99592323203414", torso = 86499666,
		leftArm = 86499716, rightArm = 86499698, leftLeg = 86499753, rightLeg = 86499793,
	},
}
type Body = typeof(bundles.Man)

-- Requiring each link prevents duplicate joints from hiding a disconnected limb.
local parents: { [string]: string } = {
	LowerTorso = "HumanoidRootPart", UpperTorso = "LowerTorso", Head = "UpperTorso",
	LeftUpperArm = "UpperTorso", LeftLowerArm = "LeftUpperArm", LeftHand = "LeftLowerArm",
	RightUpperArm = "UpperTorso", RightLowerArm = "RightUpperArm", RightHand = "RightLowerArm",
	LeftUpperLeg = "LowerTorso", LeftLowerLeg = "LeftUpperLeg", LeftFoot = "LeftLowerLeg",
	RightUpperLeg = "LowerTorso", RightLowerLeg = "RightUpperLeg", RightFoot = "RightLowerLeg",
}

local function prepare(model: Model, body: Body)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	assert(humanoid and humanoid.RigType == Enum.HumanoidRigType.R15, "Expected R15 Humanoid")
	assert(root and root:IsA("BasePart"), "Missing root")
	humanoid.EvaluateStateMachine = false
	humanoid.AutoRotate = false
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	model.PrimaryPart = root
	model.Archivable = true

	for _, item in model:GetDescendants() do
		if item:IsA("Accessory") or item:IsA("Accoutrement") or item:IsA("Clothing") or item:IsA("ShirtGraphic")
			or item:IsA("LuaSourceContainer") or item:IsA("BodyColors") or item:IsA("Animator")
			or item:IsA("HumanoidDescription") then
			item:Destroy()
		end
	end

	local links: { [string]: boolean } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = item == root
			item.CanCollide, item.CanTouch, item.CanQuery = false, false, false
			item.CastShadow = false
		elseif item:IsA("Motor6D") or item:IsA("AnimationConstraint") then
			local a: Instance?, b: Instance?
			if item:IsA("Motor6D") then
				a, b = item.Part0, item.Part1
			else
				local first, second = item.Attachment0, item.Attachment1
				a, b = first and first.Parent, second and second.Parent
			end
			if a and b and a.Parent == model and b.Parent == model then
				if parents[b.Name] == a.Name then links[b.Name] = true end
				if parents[a.Name] == b.Name then links[a.Name] = true end
			end
		end
	end
	for name in parents do
		local part = model:FindFirstChild(name)
		assert(part and part:IsA("BasePart"), `Missing R15 body part {name}`)
		assert(links[name], `Missing R15 joint for {name}`)
		if name == "Head" and not part:IsA("MeshPart") then
			-- Some versions of the official dynamic head use a textured SpecialMesh.
			local mesh = part:FindFirstChildOfClass("SpecialMesh")
			assert(mesh and mesh.MeshId:match("%d+$") == body.headMesh and mesh.TextureId ~= "",
				"Expected the original bundle head mesh and face")
		else
			assert(part:IsA("MeshPart") and part.MeshId ~= "", `Missing R15 mesh for {name}`)
			if name == "Head" then
				assert(part:FindFirstChildWhichIsA("FaceControls", true) or part.TextureID ~= ""
					or part:FindFirstChildWhichIsA("SurfaceAppearance"), "Missing dynamic face")
			end
		end
	end
end

local function build(body: Body, useOutfit: boolean): Model
	local description = if useOutfit then Players:GetHumanoidDescriptionFromOutfitIdAsync(body.outfit)
		else Instance.new("HumanoidDescription")
	local model: Model? = nil
	local ok, result = pcall(function()
		if useOutfit then
			description.Shirt, description.Pants, description.GraphicTShirt = 0, 0, 0
		else
			description.Head, description.Torso = body.head, body.torso
			description.LeftArm, description.RightArm = body.leftArm, body.rightArm
			description.LeftLeg, description.RightLeg = body.leftLeg, body.rightLeg
		end
		description:SetAccessories({}, true)
		description.UseAvatarSettings = false
		description.MoodAnimation = 0
		local rig = Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
		model = rig
		prepare(rig, body)
		return rig
	end)
	description:Destroy()
	if not ok then
		if model then model:Destroy() end
		error(result, 0)
	end
	return result
end

local function load(folder: Folder, name: string, body: Body)
	for attempt = 1, 5 do
		if folder.Parent ~= ReplicatedStorage then return end
		local ok, result = pcall(build, body, attempt % 2 == 0)
		if ok then
			if folder.Parent ~= ReplicatedStorage then result:Destroy() return end
			result.Name = name
			result.Parent = folder
			return
		end
		if attempt == 5 then
			warn(`[ArenaSupporters] Unable to build {name} after {attempt} attempts: {result}`)
		else
			task.wait(2 ^ (attempt - 1))
		end
	end
end

local templates: Folder? = nil
local started = false

function ArenaSupportersService:Init()
	if templates then return end
	workspace:SetAttribute("ArenaShowEpoch", workspace:GetServerTimeNow())
	local folder = Instance.new("Folder")
	folder.Name = "ArenaSupporters"
	folder.Parent = ReplicatedStorage
	templates = folder
end

function ArenaSupportersService:Start()
	if started then return end
	self:Init()
	started = true
	for name, body in bundles do
		task.spawn(load, templates :: Folder, name, body)
	end
end

return ArenaSupportersService
