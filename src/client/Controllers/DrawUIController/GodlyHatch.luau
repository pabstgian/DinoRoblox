-- Client-only. The reveal queue owns the card and the input lock.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Builder = require(game:GetService("ReplicatedStorage").Shared.Modules.DinoBuilder)
local Settings = require(script.Parent.Settings)
local Gui = require(script.Parent.Gui)
local player = Players.LocalPlayer
local Film = {}
local active = false
local STEP = "DinosaurrGodlyHatch"
local V, RGB = Vector3.new, Color3.fromRGB

-- Sound assets can become ready mid-shot. Seek to the correct beat or drop expired cues.
local function audio(parent, cues)
	local output = Instance.new("AudioDeviceOutput")
	output.Parent = parent
	local group = SoundService:FindFirstChild("GameSfxGroup")
	local tracks = {}
	for _, cue in cues do
		local id = Settings.sounds[cue[2]]
		if id and id ~= "" then
			local p = Instance.new("AudioPlayer")
			p.Name, p.Asset, p.Volume, p.PlaybackSpeed = cue[2], id, 0, cue[4]
			p.Parent = parent
			local wire = Instance.new("Wire")
			wire.SourceInstance, wire.TargetInstance, wire.Parent = p, output, p
			tracks[p] = {cue = cue, started = false}
		end
	end
	return function(t)
		local volume = Settings.soundVolume * (if group then group.Volume else 1)
		for p, track in tracks do
			local cue = track.cue
			local age = t - cue[1]
			if age >= cue[5] then
				p:Stop()
				tracks[p] = nil
			elseif age >= 0 then
				if not track.started and p.IsReady then
					p.TimePosition = age * cue[4]
					p:Play()
					track.started = true
				end
				p.Volume = volume * cue[3] * math.clamp((1-age/cue[5])*4,0,1)
			end
		end
	end
end

local function lighting(maid, sun)
	local changes = {}
	local function tune(inst, key, value)
		local prior = inst[key]
		table.insert(changes, {inst, key, prior, value})
		inst[key] = value
	end
	maid:give(function()
		for _, c in changes do
			if c[1].Parent and c[1][c[2]] == c[4] then c[1][c[2]] = c[3] end
		end
	end)
	for _, effect in Lighting:GetChildren() do
		if effect:IsA("PostEffect") then tune(effect,"Enabled",false)
		elseif effect:IsA("Atmosphere") then tune(effect,"Density",0) end
	end
	tune(Lighting,"ClockTime",if sun then 13 else 17)
	tune(Lighting,"Brightness",if sun then 1.5 else 1.25)
	tune(Lighting,"ExposureCompensation",if sun then -.48 else -.12)
	tune(Lighting,"ColorShift_Top",Color3.new())
	tune(Lighting,"ColorShift_Bottom",Color3.new())
	tune(Lighting,"Ambient",if sun then RGB(119,126,154) else RGB(104,67,87))
	tune(Lighting,"OutdoorAmbient",if sun then RGB(140,150,175) else RGB(122,82,103))
	-- Roblox can quantize lighting colors and time.
	for _, c in changes do c[4] = c[1][c[2]] end
	-- A biome or weather transition can finish during the reveal. Keep its latest state for the lobby.
	return function()
		for _, c in changes do
			if c[1].Parent then
				local current = c[1][c[2]]
				if current ~= c[4] then
					c[3] = current
					c[1][c[2]] = c[4]
				end
			end
		end
	end
end

local function takeCamera(ctx, maid, camera, gui)
	local wasVisible = ctx.root.Visible
	local cf, focus, fov, kind = camera.CFrame,camera.Focus,camera.FieldOfView,camera.CameraType
	local hidden = {}
	maid:give(function()
		if ctx.root.Parent then ctx.root.Visible = wasVisible end
		for _, v in hidden do if v.Parent then v.Enabled = true end end
		if workspace.CurrentCamera == camera and camera.CameraType == Enum.CameraType.Scriptable then
			camera.CFrame,camera.Focus,camera.FieldOfView = cf,focus,fov
			camera.CameraType = kind
		end
	end)
	local function hide(v)
		if v:IsA("ScreenGui") and v.Enabled and v.Name ~= "GodlyHatch" and v.Name ~= "BattleUI" then
			if v.Name == "MeteorAlert" or v.Name == "DevConsole" or v.Name == "DrawHud" or v.Name == "DrawOdds"
				or v.Name == "DrawAnnouncements" or v.Name == "TouchGui" or v.Name == "PortalGuide" or v.Name == "DinoToasts"
				or v.Name == "AttackLab" or v.Name == "DinoTutorial" or v.Name == "EggPreview" or v.Name:sub(1,8) == "UIStyle_" then
				table.insert(hidden,v)
				v.Enabled = false
			end
		end
	end
	for _, v in gui:GetChildren() do hide(v) end
	maid:give(gui.ChildAdded:Connect(hide))
	ctx.root.Visible = false
	camera.CameraType = Enum.CameraType.Scriptable
end

function Film.play(ctx)
	local id = ctx.card.dinoId
	local sun = id == "Aureon"
	if not sun and id ~= "Malgrath" then return false end
	local scene = require(if sun then script.Parent.AureonHatch else script.Parent.MalgrathHatch)
	local camera = workspace.CurrentCamera
	if active or not camera or ctx.skipped or ctx.finalized or player:GetAttribute("InBattle") then return false end
	local maid = Gui.maid()
	local finished = false
	local function clean()
		if finished then return end
		finished = true
		maid:clean()
		active = false
	end
	ctx.maid:give(clean)
	active = true
	local ok, err = xpcall(function()
		local gui = player.PlayerGui
		local screen = maid:give(Instance.new("ScreenGui"))
		screen.Name,screen.ResetOnSpawn,screen.DisplayOrder = "GodlyHatch",false,3700
		screen.ScreenInsets = Enum.ScreenInsets.None
		screen.ClipToDeviceSafeArea = false
		screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		screen.Enabled = false
		screen.Parent = gui
		local world = maid:give(Instance.new("Folder"))
		world.Name = "GodlyHatchFX"
		world.Parent = workspace
		local model = maid:give(Builder.build(id,{detail="full",animated=true,variant="None",scale=1,castShadow=true,anchored=true,nameplate=false}))
		model:RemoveTag(Builder.Settings.tag)
		local origin = V(2000,1800,-50)
		local grade = maid:give(Instance.new("ColorCorrectionEffect"))
		local bloom = maid:give(Instance.new("BloomEffect"))
		bloom.Intensity,bloom.Size,bloom.Threshold = .28,32,1.1
		grade.Name,bloom.Name = "HatchGrade","HatchBloom"
		local render = scene.build({origin=origin,world=world,screen=screen,camera=camera,
			model=model,joints=Builder.getJoints(model),grade=grade,bloom=bloom})
		local playAudio = audio(screen,scene.cues)
		local fixture = Instance.new("Part")
		fixture.Name = "PortraitLight"
		fixture.Transparency,fixture.Anchored,fixture.CanCollide,fixture.CanTouch,fixture.CanQuery = 1,true,false,false,false
		fixture.Position = origin + V(-7,10,-10)
		fixture.Parent = world
		local light = Instance.new("PointLight")
		light.Range,light.Brightness,light.Color = 26,if sun then 1 else 2.3,if sun then RGB(255,245,222) else RGB(255,167,126)
		light.Parent = fixture
		local wash = Instance.new("Frame")
		wash.Name, wash.ZIndex, wash.BorderSizePixel = "Curtain",90,0
		wash.BackgroundColor3 = if sun then RGB(12,16,42) else RGB(12,3,15)
		wash.Size, wash.Active, wash.Parent = UDim2.fromScale(1,1),true,screen
		local leaving = false
		if ctx.preview then
			local close = Instance.new("TextButton")
			close.Name,close.Text,close.Font = "ClosePreview","Close  ×",Enum.Font.FredokaOne
			close.AnchorPoint,close.Position = Vector2.one, UDim2.new(1,-18,1,-22)
			close.Size,close.TextSize = UDim2.fromOffset(112,38),16
			close.TextColor3,close.BackgroundColor3,close.BackgroundTransparency = Color3.new(1,1,1),RGB(14,12,31),.25
			close.ZIndex,close.Parent = 95,screen
			Instance.new("UICorner",close).CornerRadius = UDim.new(.5,0)
			maid:give(close.Activated:Connect(function() leaving=true end))
		end
		takeCamera(ctx,maid,camera,gui)
		local maintainLight = lighting(maid,sun)
		grade.Parent,bloom.Parent = camera,camera
		camera.Focus = CFrame.new(origin+V(0,5,0))
		ctx.stopMusic()
		screen.Enabled = true
		local start = os.clock()
		local failure, done
		local function draw()
			local t = math.min(scene.duration,os.clock()-start)
			if camera.CameraType ~= Enum.CameraType.Scriptable then camera.CameraType = Enum.CameraType.Scriptable end
			maintainLight()
			render(t)
			playAudio(t)
			wash.BackgroundTransparency = math.clamp(math.min(t/.32,(scene.duration-t)/.35),0,1)
			if t >= scene.duration then done = true end
		end
		draw()
		RunService:BindToRenderStep(STEP,Enum.RenderPriority.Last.Value+4,function()
			if finished or done or leaving then return end
			if ctx.skipped or ctx.finalized or workspace.CurrentCamera ~= camera or player:GetAttribute("InBattle") then
				leaving = true
				return
			end
			local success, problem = pcall(draw)
			if not success then failure, done = problem, true end
		end)
		maid:give(function() RunService:UnbindFromRenderStep(STEP) end)
		while not (done or leaving or finished or ctx.skipped or ctx.finalized) do RunService.RenderStepped:Wait() end
		if failure then error(failure) end
		if ctx.view and not ctx.skipped and not ctx.finalized and not ctx.view.destroyed then
			ctx.view:finish()
			ctx.view:popLabels()
		end
	end,debug.traceback)
	clean()
	if not ok then warn("[GodlyHatch] "..tostring(err)) end
	return ok
end
return Film
